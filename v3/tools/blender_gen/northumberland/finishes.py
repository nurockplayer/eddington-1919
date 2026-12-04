"""Prepare glTF-ready PBR maps from the local CC0 scans."""

from math import cos, pi, sin
from pathlib import Path
import struct
import zlib

import bpy
import numpy as np


MAPS = Path(__file__).with_name("maps")
BENCH_BRASS = (190, 150, 85)
BREECH_SCREWS = tuple((.122 * cos(a), .122 * sin(a))
                     for a in (pi / 4, 3 * pi / 4, 5 * pi / 4, 7 * pi / 4))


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
        image = load_image(MAPS / (path + ".jpg"), "Non-Color") if isinstance(path, str) else path
        connect(image, node.inputs["Color"])
        link(node.outputs["Normal"], shader.inputs["Normal"])
    return mat


def breech_wear(brass, metal, size=512):
    """Register scanned abrasion and oxidation on the breech-face UVs."""
    row, col = np.indices((size, size))
    x, y = .322 * (col / (size - 1) - .5), .322 * (row / (size - 1) - .5)
    grain = brass[row % brass.shape[0], col % brass.shape[1]]
    radius = np.hypot(x, y)
    tarnish = .29 * np.exp(-((radius - .077) / .009) ** 2)
    for sx, sy in BREECH_SCREWS:
        tarnish += .32 * np.exp(-((x - sx) ** 2 + (y - sy) ** 2) / .014 ** 2)
    tarnish *= np.clip(.86 - 3 * grain, .45, 1)

    # Eight narrow abrasions sampled from different patches of the Metal Plate scan.
    wipe = np.zeros_like(x)
    locations = ((52, 166), (79, 237), (180, 204), (208, 180), (226, 253),
                 (254, 307), (310, 219), (350, 106))
    height, width = metal.shape
    for i, (sx, sy) in enumerate(locations):
        angle = 2 * pi * (i + .26) / len(locations)
        r = (.103, .124, .112)[i % 3]
        dx, dy = x - r * cos(angle), y - r * sin(angle)
        tilt = angle + .64 + .13 * (i % 3)
        u = (dx * cos(tilt) + dy * sin(tilt)) / (.016 + .002 * (i % 3))
        v = (dy * cos(tilt) - dx * sin(tilt)) / (.0012 + .0002 * (i % 2))
        mask = (abs(u) < 1) & (abs(v) < 1)
        source_x = (sx * width / 400 + u[mask] * 29).astype(int)
        source_y = ((400 - sy) * height / 400 + v[mask] * 7).astype(int)
        abrasion = np.clip((metal[source_y, source_x] - .25) * 1.6, .08, .72)
        wipe[mask] += abrasion * (1 - u[mask] ** 2) * (1 - v[mask] ** 2)
    return grain, tarnish, wipe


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
        for x, y, width, height in ((0.18, 0.24, 0.059, 0.044), (0.68, 0.265, 0.049, 0.036)):
            falloff = ((u / cols - x) / width) ** 2 + ((v / rows - y) / height) ** 2
            contact += np.exp(-2.8 * falloff) * np.clip(0.64 + 0.45 * wood[..., 0], 0, 1)
        self.tube = scanned("Amber varnished fir", (124, 88, 59), 0.54 * (wood - 1), rough_wood,
                            0.40, contact=contact, normal=wood_normal)

        iron = read_scan("metal_plate_02_diff")[..., :1][::2, ::2]
        iron -= iron.mean()
        rough_iron = read_scan("metal_plate_02_rough")[::2, ::2, 0]
        rough_iron = 0.11 * (rough_iron - rough_iron.mean())
        self.iron = scanned("Black japanned iron", (49, 50, 48), 0.16 * iron, rough_iron, 0.41, 0.13)
        self.blackened = scanned("Blackened eye cup", (28, 28, 27), .16 * iron, rough_iron, .37, .12)
        self.steel = scanned("Blued and turned steel", (100, 111, 117), 0.26 * iron, rough_iron, 0.38, 1)
        self.cut = scanned("Dark fill in engravings", (39, 35, 28), 0.16 * iron, rough_iron, 0.68)

        brass = read_scan("brass_pan_01_crop").mean(axis=2)
        brass -= brass.mean()
        self.brass = scanned("Lacquered brass", BENCH_BRASS, 0.45 * brass[..., None],
                             -0.24 * brass, 0.43, 1)
        self.polished = scanned("Brass polished by handling", (198, 164, 103), 0.48 * brass[..., None],
                                -0.29 * brass, 0.33, 1)
        self.tarnished = scanned("Tarnish in brass recesses", (144, 107, 59), 0.8 * brass[..., None],
                                 -0.22 * brass, 0.52, 1)
        edge = np.linspace(-1, 1, brass.shape[0])[:, None] ** 4
        self.silver = scanned("Silvered scale limb", (172, 173, 170),
                              (.26 * brass - .16 * edge)[..., None],
                              -.18 * brass + .13 * edge, .32, 1)
        grain, tarnish, wipe = breech_wear(brass, iron[..., 0] + .35)
        self.breech = scanned("Lacquered breech with scan wear", BENCH_BRASS,
                              (.45 * grain - tarnish + .19 * wipe)[..., None],
                              -.24 * grain + .27 * tarnish - .24 * wipe, .43, 1)

        self.stone = material("Dressed stone", load_image(MAPS / "rock_01_diff.jpg", "sRGB"),
                              load_image(MAPS / "rock_01_rough.jpg", "Non-Color"),
                              normal=("rock_01_nor_gl", 0.50))
        def brick_faces(channel):
            scan = read_scan("dark_brick_wall_" + channel + "_1k")
            # Three individual brick faces. The scan's dark finish and joints are excluded.
            return np.concatenate([scan[-74:-20, x:x + 192] for x in (112, 345, 648)], axis=1)

        brick = brick_faces("diff").mean(axis=2)
        tones = np.repeat((-.058, -.012, .035), brick.shape[1] // 3)
        brick_grain = .11 * (brick - brick.mean()) + tones
        grain_atlas = np.concatenate([brick_grain - .09 * i / 7 for i in range(8)], axis=0)
        brick_normal = bake("Gault brick surface", np.tile(brick_faces("nor_gl"), (8, 1, 1)),
                            directory, "Non-Color")
        brick_rough = brick_faces("rough").mean(axis=2)
        rough_atlas = np.tile(.11 * (brick_rough - brick_rough.mean()), (8, 1))
        self.brick = scanned("Pale buff Gault brick", (193, 180, 157), grain_atlas[..., None],
                             rough_atlas, .73,
                             normal=(brick_normal, .20))
        mortar = tuple(((channel / 255 + .055) / 1.055) ** 2.4 for channel in (185, 172, 150))
        self.mortar = material("Recessed Roman cement", mortar, .79)
        glass_rough = bake("Polished_optics_roughness", np.repeat(
            (0.071 + 0.07 * brass)[..., None], 3, axis=-1), directory, "Non-Color")
        self.glass = material("Crown and flint optical glass", (0.74, 0.84, 0.81),
                              glass_rough, transmission=1)
        self.eye_glass = material("Eye lens glass", (.012, .019, .017), .14, transmission=.12)
