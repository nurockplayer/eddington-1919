"""Bake procedural instrument finishes into glTF-compatible image maps."""
import math
import struct
import zlib

import bpy
import numpy as np


# Single-stroke engraving alphabet. Each string is one continuous graver cut.
GLYPHS = {
    "0": ("105062675919070210",), "1": ("123039", "1959"),
    "2": ("0210506264060969",), "3": ("005062644434", "446668591909"),
    "4": ("400565", "4049"), "5": ("601004446567591909",),
    "6": ("5020020719596765541404",), "7": ("006029",),
    "8": ("3414021050625434", "34546668591908061434"),
    "9": ("6554140301105062675919",),
    "A": ("093069", "1555"), "D": ("09004062674909",),
    "E": ("60000969", "0454"), "G": ("6010020719696535",),
    "I": ("1050", "3039", "1959"), "L": ("000969",),
    "N": ("09006960",), "O": ("105062675919070210",),
    "P": ("090050625404",), "R": ("090050625404", "3469"),
    "S": ("6010021445675919",), "T": ("0060", "3039"),
    "W": ("0019355960",), "°": ("1040524333130210",),
}


def _image(directory, name, pixels, color_space="sRGB"):
    pixels = np.rint(np.clip(pixels, 0, 1) * 255).astype(np.uint8)
    height, width, _ = pixels.shape

    def chunk(kind, payload):
        return (struct.pack(">I", len(payload)) + kind + payload
                + struct.pack(">I", zlib.crc32(kind + payload)))

    path = directory / (name + ".png")
    raw = b"".join(b"\x00" + row.tobytes() for row in pixels[::-1])
    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
    image = bpy.data.images.load(str(path))
    image.colorspace_settings.name = color_space
    image.pack()
    return image


def _engraving():
    size = 2048
    metres = 0.55
    pixels_per_metre = size / metres
    axis = (np.arange(size, dtype=np.float32) + 0.5 - size / 2) / pixels_per_metre
    depth = np.zeros((size, size), dtype=np.float32)

    def cut(start, end, width):
        sx, sy = start
        ex, ey = end
        margin = width + 1 / pixels_per_metre
        x0, x1 = axis.searchsorted([min(sx, ex) - margin, max(sx, ex) + margin])
        y0, y1 = axis.searchsorted([min(sy, ey) - margin, max(sy, ey) + margin])
        x = axis[None, x0:x1] - sx
        y = axis[y0:y1, None] - sy
        dx, dy = ex - sx, ey - sy
        progress = np.clip((x * dx + y * dy) / (dx * dx + dy * dy), 0, 1)
        distance = np.hypot(x - dx * progress, y - dy * progress)
        groove = np.maximum(0, 1 - distance / (width / 2 + 0.00014))
        patch = depth[y0:y1, x0:x1]
        np.maximum(patch, groove, out=patch)

    def inscription(value, angle, radius, height, width):
        sin, cos = math.sin(angle), math.cos(angle)
        at_x, at_y = radius * sin, -radius * cos
        advance = height * 0.83
        left = -(advance * (len(value) - 1) + height * 0.6) / 2
        for index, glyph in enumerate(value):
            for stroke in GLYPHS[glyph]:
                points = []
                for i in range(0, len(stroke), 2):
                    x = left + index * advance + int(stroke[i]) * height / 10
                    y = (4.5 - int(stroke[i + 1])) * height / 10
                    points.append((at_x + x * cos - y * sin, at_y + x * sin + y * cos))
                for start, end in zip(points, points[1:]):
                    cut(start, end, width)

    for degree in range(360):
        angle = math.radians(degree)
        sin, cos = math.sin(angle), math.cos(angle)
        length = 0.012 if degree % 15 == 0 else 0.008 if degree % 5 == 0 else 0.004
        cut((0.223 * sin, -0.223 * cos),
            ((0.223 + length) * sin, -(0.223 + length) * cos),
            0.00105 if degree % 5 == 0 else 0.00062)
        if degree % 15 == 0:
            inscription(f"{degree}°", angle, 0.242, 0.010, 0.00105)

    inscription("NEWTON", 0, 0.257, 0.010, 0.00125)
    inscription("APSIS", math.radians(-35), 0.257, 0.009, 0.00105)
    inscription("DEGREES", math.radians(35), 0.257, 0.009, 0.00105)
    x, y = axis[None, :], axis[:, None]
    r, a = np.hypot(x, y), np.arctan2(y, x)
    radial = np.sin(r * 18000 + 2 * np.sin(a * 17))
    tone = (0.975 + 0.014 * radial + 0.013 * np.sin(r * 1820 + np.sin(a * 12)))
    patina = tone * (1 - 0.87 * np.minimum(depth * 1.4, 1))
    color = patina[:, :, None] * np.array((0.82, 0.81, 0.77))
    dy, dx = np.gradient(-depth * 0.00019, metres / size)
    length = np.sqrt(1 + dx * dx + dy * dy)
    normals = np.stack((-dx / length, -dy / length, 1 / length), axis=-1)
    return color, normals * 0.5 + 0.5


def _material(name, color, metallic, roughness, albedo=None, normal=None):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if albedo is not None:
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = albedo
        links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    if normal is not None:
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = normal
        bump = nodes.new("ShaderNodeNormalMap")
        links.new(texture.outputs["Color"], bump.inputs["Color"])
        links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return material


def make_finishes(directory):
    x = np.arange(1024, dtype=np.float32)[None, :] * (math.tau / 1024)
    y = x.T
    noise = np.random.default_rng(1919).random((1024, 1024), dtype=np.float32) - 0.5
    brush = (0.96 + 0.028 * np.sin(y * 151 + 1.8 * np.sin(x * 2))
             + 0.025 * np.sin(y * 81 + np.sin(x)) + noise * 0.025
             + 0.035 * np.sin(x * 5 + y * 7) * np.sin(x * 2 - y * 3))
    brass_map = _image(directory, "Lapped brass", brush[:, :, None] * (0.79, 0.61, 0.33))
    grain = y * 30 + 1.7 * np.sin(x * 2 + y) + 2.6 * np.sin(x - y * 2)
    pores = np.maximum(0, np.sin(grain * 4 + np.sin(y * 9))) ** 14
    walnut = (0.85 + 0.10 * np.sin(grain) + 0.13 * np.sin(grain / 3)
              + 0.045 * noise - 0.22 * pores)
    wood_map = _image(directory, "Shellacked walnut", walnut[:, :, None] * (0.38, 0.23, 0.14))
    dial, normal = _engraving()
    return {
        "brass": _material("Lapped brass", (0.57, 0.33, 0.09), 0.93, 0.31, brass_map),
        "gold": _material("Polished gilt", (0.79, 0.49, 0.16), 0.96, 0.22),
        "dark": _material("Oxidised brass", (0.30, 0.17, 0.056), 0.9, 0.39),
        "silver": _material("Turned silver", (0.66, 0.65, 0.60), 0.94, 0.3),
        "dial": _material("Silvered scale with incised graduations", (0.66, 0.65, 0.60), 0.9, 0.37,
                          _image(directory, "Silver dial engraving", dial),
                          _image(directory, "Graver cut normals", normal, "Non-Color")),
        "steel": _material("Heat-blued steel", (0.032, 0.062, 0.12), 0.86, 0.28),
        "wood": _material("Shellacked walnut", (0.16, 0.08, 0.035), 0.0, 0.32, wood_map),
    }
