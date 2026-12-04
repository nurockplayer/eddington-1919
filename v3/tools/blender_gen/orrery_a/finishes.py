"""CC0 procedural finishes and burin-cut lettering, baked into glTF-ready maps."""

import math
import struct
import zlib
from pathlib import Path

import bpy
import numpy as np


# Coordinates are in the engraver's unit square, with the baseline at y=0.
GLYPHS = {
    "0": "20 00 02 22 20", "1": "01 12 10;00 20",
    "2": "02 22 21 00 20", "3": "02 22 11 21 20 00",
    "4": "02 01 21;22 20", "5": "22 02 01 21 20 00",
    "6": "22 02 00 20 21 01", "7": "02 22 10",
    "8": "01 02 22 21 01 00 20 21", "9": "00 20 22 02 01 21",
    "A": "00 12 20;01 21", "C": "22 02 00 20",
    "E": "22 02 00 20;01 11", "H": "00 02;20 22;01 21",
    "M": "00 02 11 22 20", "N": "00 02 20 22",
    "O": "01 02 22 20 00 01", "P": "00 02 22 21 01",
    "R": "00 02 22 21 01;11 20", "S": "22 02 01 21 20 00",
    "T": "02 22;12 10", "U": "02 00 20 22", "V": "02 10 22",
    "W": "02 00 11 20 22", "X": "02 20;00 22", "Y": "02 11 22;11 10",
    "°": "01 02 12 11 01", "″": "02 01;22 21",
}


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


def engrave(mask, words, x, y, height, aspect, width):
    letter_width = 0.55 * height * aspect
    advance = 1.45 * letter_width
    x -= ((len(words) - 1) * advance + letter_width) / 2
    for character in words:
        if character != " ":
            for chain in GLYPHS[character].split(";"):
                points = [(x + int(a) * letter_width / 2, y + int(b) * height / 2)
                          for a, b in chain.split()]
                for start, end in zip(points, points[1:]):
                    stroke(mask, start, end, width)
        x += advance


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

    rng = np.random.default_rng(1919)
    y, x = np.ogrid[0:height, 0:width]
    u, v = x / width, y / height
    grit = rng.normal(0, 1, (height, width))
    cut = np.zeros_like(grit)
    grain = 0.11 * np.sin(math.tau * (73 * v + 0.17 * np.sin(math.tau * u))) + 0.16 * grit
    if kind == "wood":
        warped = v + 0.034 * np.sin(math.tau * (u + 0.35 * v))
        grain = (0.34 * np.sin(math.tau * 13 * warped)
                 + 0.21 * np.sin(math.tau * 43 * warped)
                 + 0.14 * np.sin(math.tau * 101 * warped) + 0.09 * grit)
    elif kind == "dial":
        for degree in range(360):
            x_mark = ((degree + 180) % 360) * width / 360
            length = 0.35 if degree % 10 == 0 else 0.24 if degree % 5 == 0 else 0.14
            for x_tick in (x_mark, x_mark + width):
                stroke(cut, (x_tick, 0.935 * height), (x_tick, (1 - length) * height),
                       1.45 if degree % 5 == 0 else 0.68)
            if degree % 30 == 0:
                for x_label in (x_mark - width, x_mark, x_mark + width):
                    engrave(cut, f"{degree}°", x_label, 0.42 * height, 0.20 * height, 0.13, 1.6)
        engrave(cut, "NEWTON", width / 2, 0.13 * height, 0.19 * height, 0.13, 1.7)
        for line in (0.038, 0.966):
            stroke(cut, (0, height * line), (width, height * line), 1.1)
    elif kind == "plaque":
        engrave(cut, "MERCURY", width / 2, 0.59 * height, 0.28 * height, 1, 1.9)
        engrave(cut, "43″ PER CENTURY", width / 2, 0.17 * height, 0.20 * height, 1, 1.6)

    color = np.array(rgb) ** (1 / 2.2)
    tint = color * (1 + (0.23 if kind == "wood" else 0.10) * grain[..., None])
    tint *= 1 - 0.81 * cut[..., None]
    rough = np.repeat((roughness + 0.09 * grain + 0.24 * cut)[..., None], 3, axis=2)
    dy, dx = np.gradient(0.03 * grain - 0.24 * cut)
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=-1)
    normal = 0.5 + 0.5 * normal / np.linalg.norm(normal, axis=-1, keepdims=True)

    for suffix, pixels, space, socket in (
        ("albedo", tint, "sRGB", "Base Color"),
        ("roughness", rough, "Non-Color", "Roughness"),
        ("normal", normal, "Non-Color", "Normal"),
    ):
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = image(name + "-" + suffix, pixels, directory, space)
        if socket == "Normal":
            normal_map = nodes.new("ShaderNodeNormalMap")
            link(texture.outputs["Color"], normal_map.inputs["Color"])
            link(normal_map.outputs["Normal"], shader.inputs[socket])
        else:
            link(texture.outputs["Color"], shader.inputs[socket])
    return material
