"""Bake scanned finishes and burin-cut lettering into glTF-ready maps."""

import math
import struct
import zlib
from pathlib import Path

import bpy
import numpy as np


FONT = Path(__file__).resolve().parents[4] / "slice3d/assets/ledger/IMFeENrm28P.ttf"
MAPS = Path(__file__).with_name("maps")
# Shared vertical extent of IM Fell English's old-style figures in Blender font units.
FIGURE_BOUNDS = (-0.197, 0.496)


def stroke(mask, start, end, width):
    ax, ay = start
    bx, by = end
    x0, x1 = max(0, int(min(ax, bx) - width - 2)), int(max(ax, bx) + width + 3)
    y0, y1 = max(0, int(min(ay, by) - width - 2)), int(max(ay, by) + width + 3)
    if min(x1, mask.shape[1]) <= x0 or min(y1, mask.shape[0]) <= y0:
        return
    y, x = np.ogrid[y0:min(y1, mask.shape[0]), x0:min(x1, mask.shape[1])]
    dx, dy = bx - ax, by - ay
    along = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
    cut = np.clip(width + 0.5 - np.hypot(x - ax - along * dx, y - ay - along * dy), 0, 1)
    section = mask[y0:y1, x0:x1]
    np.maximum(section, cut, out=section)


def engrave(mask, words, center, height, aspect, flipped=False, figure=False):
    """Bake filled vector glyphs into the same cut mask as the ticks."""
    curve = bpy.data.curves.new("Engraving outline", "FONT")
    curve.font = bpy.data.fonts.load(str(FONT), check_existing=True)
    curve.body = words
    curve.space_character = 1.06
    curve.resolution_u = 8
    text = bpy.data.objects.new(words, curve)
    bpy.context.collection.objects.link(text)
    bpy.context.view_layer.update()
    glyph = bpy.data.meshes.new_from_object(text.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    glyph.calc_loop_triangles()
    points = np.array([vertex.co[:2] for vertex in glyph.vertices])
    lower, upper = points.min(axis=0), points.max(axis=0)
    bottom, top = FIGURE_BOUNDS if figure else (lower[1], upper[1])
    points -= ((lower[0] + upper[0]) / 2, (bottom + top) / 2)
    scale = height / (top - bottom)
    points *= (aspect * scale, scale)
    points = points * (-1 if flipped else 1) + center

    for triangle in glyph.loop_triangles:
        corners = points[list(triangle.vertices)]
        x0, y0 = np.floor(corners.min(axis=0)).astype(int)
        x1, y1 = np.ceil(corners.max(axis=0)).astype(int)
        y, x = np.ogrid[y0:y1, x0:x1]
        edges = [(b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])
                 for a, b in zip(corners, np.roll(corners, -1, axis=0))]
        inside = np.all(np.array(edges) >= 0, axis=0) | np.all(np.array(edges) <= 0, axis=0)
        section = mask[y0:y1, np.arange(x0, x1) % mask.shape[1]]
        mask[y0:y1, np.arange(x0, x1) % mask.shape[1]] = np.maximum(section, inside)

    bpy.data.meshes.remove(glyph)
    bpy.data.objects.remove(text, do_unlink=True)
    bpy.data.curves.remove(curve)


def image(name, pixels, directory, color_space):
    height, width, _ = pixels.shape
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    path = Path(directory, name + ".png")
    rgb = np.uint8(np.round(np.clip(pixels, 0, 1) * 255))
    rows = b"".join(b"\0" + row.tobytes() for row in rgb[::-1])
    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(rows))
                     + chunk(b"IEND", b""))
    texture = bpy.data.images.load(str(path))
    texture.colorspace_settings.name = color_space
    texture.pack()
    return texture


def scan(filename):
    source = bpy.data.images.load(str(MAPS / filename))
    source.colorspace_settings.name = "Non-Color"
    width, height = source.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    source.pixels.foreach_get(pixels)
    bpy.data.images.remove(source)
    return pixels.reshape(height, width, 4)[..., :3]


def finish(name, rgb, metal, roughness, directory, kind="", size=(384, 384)):
    width, height = size
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*rgb, 1)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    link = material.node_tree.links.new
    shader = nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Roughness"].default_value = roughness
    if not kind:
        return material

    color = np.array(rgb) ** (1 / 2.2)
    normal = None
    if kind == "wood":
        grain = scan("dark-wood-diff.jpg").mean(axis=2)
        grain = np.clip(0.24 * (grain - grain.mean()), -8 / 255, 8 / 255)
        tint = color + grain[..., None]
        raw_rough = scan("dark-wood-rough.jpg")[..., 0]
        rough = roughness + 0.55 * (raw_rough - raw_rough.mean())
    elif kind in ("brass", "turned"):
        plate = scan("brass-pan-diff.png").mean(axis=2)
        grain = plate - plate.mean()
        if kind == "turned":
            v = np.linspace(0, 1, 512)
            profile = np.interp(v, np.linspace(0, 1, grain.shape[0]), grain.mean(axis=1))
            tool_marks = np.sin(math.tau * (61 * v + 0.5 * np.sin(math.tau * 2.5 * v)))
            grain = np.repeat((profile + 0.072 * tool_marks)[:, None], 8, axis=1)
            normal = relief(0.26 * grain)
        tint = color * (1 + 0.31 * grain[..., None])
        rough = roughness - 0.42 * grain
    else:
        if kind == "dial":
            width, height = 2 * width, 2 * height
        cut = np.zeros((height, width))
        if kind == "dial":
            for degree in range(360):
                x_mark = ((degree + 180) % 360) * width / 360
                length = 0.29 if degree % 15 == 0 else 0.20 if degree % 5 == 0 else 0.11
                for x_tick in (x_mark, x_mark + width):
                    stroke(cut, (x_tick, 0.94 * height), (x_tick, (0.94 - length) * height),
                           2.0 if degree % 5 == 0 else 0.9)
                if degree % 15 == 0:
                    engrave(cut, str(degree), (x_mark, 0.445 * height), 0.35 * height,
                            (width / height) / 34, flipped=90 < degree < 270, figure=True)
            engrave(cut, "NEWTON", (width / 2, 0.17 * height), 0.19 * height, (width / height) / 34)
            for line in (0.038, 0.966):
                stroke(cut, (0, height * line), (width, height * line), 1.1)
            cut = cut.reshape(height // 2, 2, width // 2, 2).mean(axis=(1, 3))
        else:
            aspect = (width / height) / 3.9
            engrave(cut, "MERCURY", (width / 2, 0.68 * height), 0.31 * height, aspect)
            engrave(cut, '43" PER CENTURY', (width / 2, 0.30 * height), 0.245 * height, aspect)
        tint = color * (1 - 0.96 * cut[..., None])
        rough = roughness + 0.24 * cut
        normal = relief(-0.11 * cut)

    for suffix, pixels, space, socket in (
        ("albedo", tint, "sRGB", "Base Color"),
        ("roughness", np.repeat(rough[..., None], 3, axis=2), "Non-Color", "Roughness"),
        ("normal", normal, "Non-Color", "Normal"),
    ):
        if pixels is None:
            continue
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = image(name + "-" + suffix, pixels, directory, space)
        if socket == "Normal":
            normal_map = nodes.new("ShaderNodeNormalMap")
            link(texture.outputs["Color"], normal_map.inputs["Color"])
            link(normal_map.outputs["Normal"], shader.inputs[socket])
        else:
            link(texture.outputs["Color"], shader.inputs[socket])
    return material


def relief(height):
    dy, dx = np.gradient(height)
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=-1)
    return 0.5 + 0.5 * normal / np.linalg.norm(normal, axis=-1, keepdims=True)
