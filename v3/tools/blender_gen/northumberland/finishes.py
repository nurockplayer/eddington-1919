"""Prepare glTF-ready PBR maps from the local CC0 scans."""

from pathlib import Path
import struct
import zlib

import bpy
import numpy as np


MAPS = Path(__file__).with_name("maps")


def load_image(path, space):
    image = bpy.data.images.load(str(path), check_existing=True)
    image.colorspace_settings.name = space
    return image


def read_scan(name):
    # Read the encoded values so the retint can stay in sRGB.
    image = load_image(MAPS / (name + ".jpg"), "Non-Color")
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(height, width, 4)[..., :3]


def bake(name, rgb, directory, space):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    height, width = rgb.shape[:2]
    pixels = np.round(np.clip(rgb, 0, 1) * 255).astype(np.uint8)
    rows = b"".join(b"\0" + row.tobytes() for row in pixels[::-1])
    path = directory / (name + ".png")
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(rows))
        + chunk(b"IEND", b"")
    )
    image = load_image(path, space)
    image.pack()
    return image


def material(name, color, rough, metallic=0, normal=None, transmission=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    shader = nodes.get("Principled BSDF")
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Transmission Weight"].default_value = transmission
    shader.inputs["IOR"].default_value = 1.52

    def connect(image, socket):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = image
        link(tex.outputs["Color"], socket)

    if isinstance(color, bpy.types.Image):
        connect(color, shader.inputs["Base Color"])
    else:
        shader.inputs["Base Color"].default_value = (*color, 1)
    if isinstance(rough, bpy.types.Image):
        connect(rough, shader.inputs["Roughness"])
    else:
        shader.inputs["Roughness"].default_value = rough
    if normal is not None:
        path, strength = normal
        node = nodes.new("ShaderNodeNormalMap")
        node.inputs["Strength"].default_value = strength
        connect(load_image(MAPS / (path + ".jpg"), "Non-Color"), node.inputs["Color"])
        link(node.outputs["Normal"], shader.inputs["Normal"])
    return mat


class Finishes:
    def __init__(self, directory):
        def scanned(name, tint, grain, rough, finish, metallic=0, contact=None, normal=None):
            color = np.array(tint) / 255
            albedo = color * (1 + grain)
            if contact is not None:
                albedo *= 1 + 0.23 * contact[..., None]
                finish = finish - 0.15 * contact
            color_map = bake(name + "_color", albedo, directory, "sRGB")
            micro = np.asarray(finish + rough)
            orm = np.repeat(micro[..., None], 3, axis=-1)
            rough_map = bake(name + "_roughness", orm, directory, "Non-Color")
            return material(name, color_map, rough_map, metallic, normal)

        wood = read_scan("fine_grained_wood_col")
        wood /= wood.mean(axis=(0, 1))
        rough_wood = read_scan("fine_grained_wood_rough")[..., 0]
        rough_wood = 0.16 * (rough_wood - rough_wood.mean())
        wood_normal = ("fine_grained_wood_nor_gl", 0.26)
        self.timber = scanned("Oiled fir", (87, 68, 49), 0.62 * (wood - 1), rough_wood, 0.49,
                              normal=wood_normal)
        rows, cols = wood.shape[:2]
        v, u = np.ogrid[:rows, :cols]
        contact = np.zeros((rows, cols), dtype=np.float32)
        # Two grip areas on the back half of the tube, one on either shoulder.
        for x, y, width, height in ((0.18, 0.10, 0.059, 0.044), (0.68, 0.125, 0.049, 0.036)):
            falloff = ((u / cols - x) / width) ** 2 + ((v / rows - y) / height) ** 2
            contact += np.exp(-2.8 * falloff) * np.clip(0.64 + 0.45 * wood[..., 0], 0, 1)
        self.tube = scanned("Black varnished timber", (51, 47, 40), 0.30 * (wood - 1), rough_wood,
                            0.42, contact=contact, normal=wood_normal)

        iron = read_scan("metal_plate_02_diff")[..., :1][::2, ::2]
        iron -= iron.mean()
        rough_iron = read_scan("metal_plate_02_rough")[::2, ::2, 0]
        rough_iron = 0.11 * (rough_iron - rough_iron.mean())
        self.iron = scanned("Black japanned iron", (49, 50, 48), 0.16 * iron, rough_iron, 0.41, 0.13)
        self.steel = scanned("Blued and turned steel", (100, 111, 117), 0.26 * iron, rough_iron, 0.38, 1)
        self.cut = scanned("Dark fill in engravings", (39, 35, 28), 0.16 * iron, rough_iron, 0.68)

        brass = read_scan("brass_pan_01_crop").mean(axis=2)
        brass -= brass.mean()
        self.brass = scanned("Lacquered brass", (190, 150, 85), 0.45 * brass[..., None],
                             -0.24 * brass, 0.43, 1)
        self.polished = scanned("Brass polished by handling", (198, 164, 103), 0.48 * brass[..., None],
                                -0.29 * brass, 0.33, 1)
        self.silver = scanned("Silvered scale limb", (178, 170, 150), 0.34 * brass[..., None],
                              -0.18 * brass, 0.53, 0.87)

        self.stone = material("Dressed stone", load_image(MAPS / "rock_01_diff.jpg", "sRGB"),
                              load_image(MAPS / "rock_01_rough.jpg", "Non-Color"),
                              normal=("rock_01_nor_gl", 0.50))
        self.brick = material("North pier brickwork", load_image(MAPS / "dark_brick_wall_diff_1k.jpg", "sRGB"),
                              load_image(MAPS / "dark_brick_wall_rough_1k.jpg", "Non-Color"),
                              normal=("dark_brick_wall_nor_gl_1k", 0.68))
        glass_rough = bake("Polished_optics_roughness", np.repeat(
            (0.071 + 0.07 * brass)[..., None], 3, axis=-1), directory, "Non-Color")
        self.glass = material("Crown and flint optical glass", (0.74, 0.84, 0.81),
                              glass_rough, transmission=1)
