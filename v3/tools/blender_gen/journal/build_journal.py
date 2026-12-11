"""Build the field journal mesh, laid paper and paper foley from a fixed seed."""

import math
from pathlib import Path
import struct
import sys
import tempfile
import wave
import zlib

import bpy
import numpy as np

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
HALF_WIDTH = 0.187
DEPTH = 0.262
HINGE = 0.033
rng = np.random.default_rng(1919)


def png(path, pixels):
    height, width = pixels.shape[:2]

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    scanlines = b"".join(b"\0" + row.tobytes() for row in pixels.clip(0, 255).astype(np.uint8))
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(scanlines, 6))
        + chunk(b"IEND", b"")
    )


def material(name, color, roughness, metallic=0.0, texture=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if texture:
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(texture))
        mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def empty(name, parent=None, z=0):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location.z = z
    return obj


def finish(obj, name, mat, parent):
    obj.name = name
    obj.parent = parent
    obj.data.materials.append(mat)
    return obj


def slab(name, xyz, size, mat, parent, bevel=0.002, angle=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=xyz)
    obj = bpy.context.object
    obj.scale = size
    obj.rotation_euler.z = angle
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    mod = obj.modifiers.new("Rounded board edges", "BEVEL")
    mod.width = bevel
    mod.segments = 6
    mod = obj.modifiers.new("Board face normals", "WEIGHTED_NORMAL")
    mod.keep_sharp = True
    return finish(obj, name, mat, parent)


def thread(name, xyz, radii, mat, parent):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=1, location=xyz)
    obj = bpy.context.object
    obj.scale = radii
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    finish(obj, name, mat, parent)


def mesh(name, verts, faces, mat, parent):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    return finish(obj, name, mat, parent)


def leaf(parent, mat):
    across, down = 64, 16
    verts = [
        (0.0025 + HALF_WIDTH * x / across, DEPTH * (0.5 - y / down), 0.032)
        for y in range(down + 1) for x in range(across + 1)
    ]
    faces = []
    for y in range(down):
        for x in range(across):
            i = y * (across + 1) + x
            faces.append((i, i + across + 1, i + across + 2, i + 1))
    obj = mesh("TurnLeaf", verts, faces, mat, parent)
    uv = obj.data.uv_layers.new()
    for loop in obj.data.loops:
        index = loop.vertex_index
        uv.data[loop.index].uv = (index % (across + 1) / across, 1 - index // (across + 1) / down)


def boards(side, parent, cloth, leather, brass, paper):
    offset = HINGE if side < 0 else 0
    for name, x, height, size, mat in (
        ("Cloth board", 0.105, -0.002, (0.185, 0.281, 0.011), cloth),
        ("Leather quarter", 0.027, -0.002, (0.052, 0.282, 0.012), leather),
        ("Leather fore edge", 0.195, -0.002, (0.009, 0.279, 0.011), leather),
        ("Board fillet", 0.174, -0.0077, (0.001, 0.237, 0.0009), leather),
    ):
        slab(name, (side * x, 0, height - offset), size, mat, parent)
    for ysign in (-1, 1):
        slab("Board fillet", (side * 0.107, ysign * 0.118, -0.0077 - offset),
             (0.134, 0.001, 0.0009), leather, parent, 0.0004)
        slab("Brass corner return", (side * 0.196, ysign * 0.128, -0.001 - offset),
             (0.008, 0.025, 0.014), brass, parent, 0.0015)
        slab("Brass corner return", (side * 0.185, ysign * 0.137, -0.001 - offset),
             (0.022, 0.008, 0.014), brass, parent, 0.0015)
        slab("Pressed corner border", (side * 0.191, ysign * 0.132, -0.0087 - offset),
             (0.017, 0.0013, 0.0012), brass, parent, 0.0005, -side * ysign * math.pi / 4)
        thread("Brass pin", (side * 0.192, ysign * 0.135, -0.0084 - offset),
               (0.0014, 0.0014, 0.0008), brass, parent)

    slab("Sewn signatures", (side * 0.095, 0, 0.016 - offset),
         (0.186, 0.262, 0.029), paper[0], parent, 0.0025)
    for index in range(15):
        slab("Fore edge leaves", (side * 0.095, 0.00035 * math.sin(index * 2), 0.006 + index * 0.00162 - offset),
             (0.188 + 0.00055 * math.sin(index), 0.2628, 0.00072),
             paper[index % len(paper)], parent, 0.00032)


def spine(parent, leather, linen):
    slab("Leather back", (0, 0, 0.006), (0.032, 0.283, 0.032), leather, parent, 0.009)
    for y in (-0.122, -0.082, -0.041, 0.041, 0.082, 0.122):
        slab("Raised binding cord", (0, y, 0.006), (0.034, 0.0036, 0.029), leather, parent, 0.0015)
    for row in range(34):
        y = (row - 16.5) * 0.0077
        for side in (-1, 1):
            thread("Linen stitch", (side * 0.010, y, 0.022),
                   (0.00083, 0.0026, 0.00063), linen, parent)


def ribbon(parent, mat):
    verts = []
    for i in range(33):
        t = i / 32
        x = 0.007 + 0.035 * t * t
        y = -0.106 - 0.087 * t
        z = 0.021 - 0.027 * t * t
        for side in (-1, 1):
            verts.append((x + side * 0.0048, y, z + side * t * 0.002))
    faces = [(i, i + 2, i + 3, i + 1) for i in range(0, 64, 2)]
    obj = mesh("Woven ribbon", verts, faces, mat, parent)
    obj.modifiers.new("Ribbon thickness", "SOLIDIFY").thickness = 0.0005


def bake_surfaces(temp):
    y, x = np.mgrid[:768, :768]
    grain = rng.normal(0, 1.5, x.shape)
    wear = 5 * np.exp(-np.minimum.reduce([x, y, 767 - x, 767 - y]) / 20)
    cloth = grain + wear + 2.6 * np.sin(x * 2.21) * np.sin(y * 2.09) + 1.8 * np.sin(y * 2.09)
    leather = grain + wear + 2 * np.sin(x * 0.17 + np.sin(y * 0.29)) * np.cos(y * 0.26)
    png(temp / "cloth.png", cloth[..., None] + [52, 42, 35])
    png(temp / "leather.png", leather[..., None] + [67, 47, 38])

    y, x = np.mgrid[:1088, :768]
    edge = np.minimum.reduce([x, y, 767 - x, 1087 - y])
    laid = 1.4 * np.cos(y * 1.66) + 1.5 * np.cos(x * 0.139) ** 12
    fiber = np.maximum(0, rng.normal(0, 1, x.shape) - 1.8)
    fiber = (fiber + np.roll(fiber, 1, axis=1) + np.roll(fiber, 2, axis=1)) * -2.4
    tone = laid + fiber + 1.2 * np.sin(x / 53 + y / 89) - 15 * np.exp(-edge / 13)
    png(OUT / "laid_paper.png", tone[..., None] + [236, 222, 190])


def build_model(temp):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cloth = material("Dark brown bookcloth", (0.05, 0.036, 0.027), 0.87, texture=temp / "cloth.png")
    leather = material("Worn brown leather", (0.07, 0.043, 0.03), 0.69, texture=temp / "leather.png")
    brass = material("Lacquered brass", (0.36, 0.28, 0.135), 0.37, 0.73)
    linen = material("Waxed linen", (0.26, 0.19, 0.11), 0.87)
    silk = material("Dried wine ribbon", (0.18, 0.037, 0.034), 0.76)
    paper = [material("Paper edge %d" % i, color, 0.88) for i, color in enumerate(
        [(0.67, 0.55, 0.38), (0.77, 0.67, 0.49), (0.82, 0.73, 0.57), (0.73, 0.63, 0.45)]
    )]

    binding = empty("Binding")
    left = empty("LeftHalf", binding, HINGE)
    boards(-1, left, cloth, leather, brass, paper)
    boards(1, binding, cloth, leather, brass, paper)
    spine(binding, leather, linen)
    ribbon(binding, silk)
    leaf(binding, paper[2])
    bpy.ops.export_scene.gltf(filepath=str(OUT / "expedition_journal.glb"), export_format="GLB",
                              export_materials="EXPORT", export_apply=True)


def foley():
    rate = 22050
    t = np.arange(int(rate * 0.64)) / rate
    noise = rng.normal(0, 1, t.size)
    air = np.convolve(noise, np.ones(5) / 5, mode="same")
    edge = np.diff(noise, prepend=0)
    sweep = 0.7 * np.exp(-((t - 0.24) / 0.108) ** 2) + 0.32 * np.exp(-((t - 0.48) / 0.033) ** 2)
    flutter = 0.63 + 0.37 * np.sin(2 * np.pi * (17 * t + 11 * t * t)) ** 2
    samples = (air * sweep * flutter * 0.15 + edge * sweep * 0.022) * 32767
    with wave.open(str(OUT / "paper_rustle.wav"), "wb") as audio:
        audio.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        audio.writeframes(samples.clip(-32768, 32767).astype("<i2").tobytes())


OUT.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(prefix="edd-journal-") as scratch:
    temp = Path(scratch)
    bake_surfaces(temp)
    build_model(temp)
    foley()
