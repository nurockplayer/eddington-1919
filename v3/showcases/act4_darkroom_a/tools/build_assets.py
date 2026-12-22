"""Build the four original Act 4 models and embed a baked 2K PBR atlas in each."""
import math
import random
import struct
import subprocess
import tempfile
import zlib
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler

OUTPUT = Path(__file__).resolve().parents[1] / "assets"
SIZE = 2048
TAU = math.tau
RNG = random.Random(19190529)

# Tile, sRGB palette, relief, base roughness, metallic. Atlas rows start at the bottom.
SURFACES = {
    "plaster": ((108, 95, 86), 1.0, .79, 0),
    "basalt": ((60, 58, 57), 1.7, .64, 0),
    "timber": ((83, 53, 38), .85, .53, 0),
    "endgrain": ((104, 68, 43), .77, .63, 0),
    "brass": ((190, 137, 69), .35, .31, .86),
    "bright": ((225, 175, 102), .19, .24, .91),
    "iron": ((79, 83, 83), .43, .42, .64),
    "bakelite": ((41, 22, 18), .27, .30, 0),
    "porcelain": ((215, 209, 188), .28, .20, 0),
    "blueglaze": ((64, 99, 107), .24, .24, 0),
    "paper": ((221, 200, 153), .39, .70, 0),
    "copper": ((152, 74, 41), .24, .33, .79),
    "ceramic": ((137, 71, 49), .70, .43, 0),
    "sacking": ((126, 105, 70), .69, .89, 0),
    "oxide": ((90, 67, 46), .82, .51, .53),
    "mortar": ((63, 56, 53), 1.15, .93, 0),
}


def png(path, pixels):
    """Write RGB PNG without color conversion, including the linear data maps."""
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    diff = pixels.copy()
    diff[:, 1:] -= pixels[:, :-1]
    scanlines = np.full((SIZE, SIZE * 3 + 1), 1, dtype=np.uint8)
    scanlines[:, 1:] = diff.reshape((SIZE, SIZE * 3))
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(scanlines.tobytes(), 5))
        + chunk(b"IEND", b"")
    )


def bake(directory):
    """Rasterize procedural surface color, micro relief, AO, roughness and metal."""
    rng = np.random.default_rng(1919)
    edge = SIZE // 4
    v, u = np.mgrid[0:edge, 0:edge].astype(np.float32) / edge
    atlas = {name: np.empty((SIZE, SIZE, 3), dtype=np.uint8) for name in ("albedo", "normal", "orm")}

    def noise(nx, ny):
        grid = rng.uniform(-1, 1, (ny, nx)).astype(np.float32)
        sx, sy = u * nx, v * ny
        ix, iy = sx.astype(int), sy.astype(int)
        dx, dy = sx - ix, sy - iy
        dx, dy = dx * dx * (3 - 2 * dx), dy * dy * (3 - 2 * dy)
        ix1, iy1 = (ix + 1) % nx, (iy + 1) % ny
        top = grid[iy, ix] * (1 - dx) + grid[iy, ix1] * dx
        bottom = grid[iy1, ix] * (1 - dx) + grid[iy1, ix1] * dx
        return top * (1 - dy) + bottom * dy

    for i, (name, (palette, relief, roughness, metal)) in enumerate(SURFACES.items()):
        stain, pores, grain = noise(7, 7), noise(47, 61), noise(91, 3)
        cloud = noise(17, 20)
        height = .55 * stain + .22 * cloud + .13 * pores
        tint = stain * .12 + cloud * .07 + pores * .04
        if name in ("timber", "endgrain"):
            rings = np.sin(TAU * (u * 21 + stain * .62 + v * .35) + grain)
            height += rings * .18 + grain * .23
            tint += rings * .13 + grain * .17
        if name in ("brass", "bright", "copper", "oxide", "iron"):
            scratches = np.maximum(grain - .42, 0)
            height += scratches * .13
            tint += scratches * .22 - np.maximum(-stain - .10, 0) * .19
        if name == "sacking":
            weave = np.sin(TAU * u * 82) * np.sin(TAU * v * 82)
            height += .13 * weave
            tint += .09 * weave
        if name in ("plaster", "basalt", "mortar", "ceramic"):
            pits = np.maximum(-pores - .22, 0) ** 2
            height -= pits * .38
            tint -= pits * .16
        if name in ("porcelain", "blueglaze"):
            tint *= .40
            height *= .30
        gy, gx = np.gradient(height)
        nx, ny = -gx * 12 * relief, gy * 12 * relief
        length = np.sqrt(1 + nx * nx + ny * ny)
        normal = np.stack((nx / length, ny / length, 1 / length), axis=-1)
        color = np.array(palette)[None, None, :] * (1 + tint[:, :, None])
        occlusion = 1 - np.clip(-height, 0, 1) * (.35 if metal else .53)
        rough = np.clip(roughness + .12 * stain + .07 * pores, .08, .98)
        metallic = np.clip(metal + .12 * np.minimum(stain, 0), 0, 1)
        channels = np.stack((occlusion, rough, metallic), axis=-1)
        y = (3 - i // 4) * edge
        x = (i % 4) * edge
        tile = np.s_[y:y + edge, x:x + edge]
        atlas["albedo"][tile] = np.clip(color, 0, 255)
        atlas["normal"][tile] = np.clip(np.rint((normal * 127 + 128) / 5) * 5, 0, 255)
        atlas["orm"][tile] = (channels * 255).astype(np.uint8)

    for name, pixels in atlas.items():
        png(directory / f"act4_{name}.png", pixels)
    # Only color is lossy. Keep linear normal and packed data channels intact
    # after rasterization, since JPEG chroma subsampling would mix channels.
    subprocess.run(
        ["/usr/bin/sips", "-s", "format", "jpeg", "-s", "formatOptions", "90",
         str(directory / "act4_albedo.png"), "--out", str(directory / "act4_albedo.jpg")],
        check=True, stdout=subprocess.DEVNULL,
    )


def atlas_material(directory):
    material = bpy.data.materials.new("Roça Sundy · baked albedo, normal and ORM")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    link = material.node_tree.links.new
    bsdf = nodes.get("Principled BSDF")
    textures = {}
    for name in ("albedo", "normal", "orm"):
        node = nodes.new("ShaderNodeTexImage")
        suffix = "jpg" if name == "albedo" else "png"
        node.image = bpy.data.images.load(str(directory / f"act4_{name}.{suffix}"))
        if name != "albedo":
            node.image.colorspace_settings.name = "Non-Color"
        textures[name] = node
    normal_map = nodes.new("ShaderNodeNormalMap")
    separate = nodes.new("ShaderNodeSeparateColor")
    gltf = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    gltf.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    occlusion = nodes.new("ShaderNodeGroup")
    occlusion.node_tree = gltf
    link(textures["albedo"].outputs["Color"], bsdf.inputs["Base Color"])
    link(textures["normal"].outputs["Color"], normal_map.inputs["Color"])
    link(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
    link(textures["orm"].outputs["Color"], separate.inputs["Color"])
    link(separate.outputs["Red"], occlusion.inputs["Occlusion"])
    link(separate.outputs["Green"], bsdf.inputs["Roughness"])
    link(separate.outputs["Blue"], bsdf.inputs["Metallic"])
    return material


def finish(name, color, roughness, emission=0, alpha=1):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Emission Color"].default_value = (*color, 1)
    bsdf.inputs["Emission Strength"].default_value = emission
    bsdf.inputs["Alpha"].default_value = alpha
    return material


def xyz(p):
    return (p[0], -p[2], p[1])


def mesh(name, position, vertices, faces, material, parent=None, uv=None, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata([xyz(p) for p in vertices], [], faces)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = xyz(position)
    if isinstance(material, str):
        data.materials.append(ATLAS)
        tile = list(SURFACES).index(material)
        layer = data.uv_layers.new()
        for polygon in data.polygons:
            polygon.use_smooth = smooth
            for corner, loop in enumerate(polygon.loop_indices):
                u, v = uv[polygon.index][corner] if uv else ((0, 0), (1, 0), (1, 1), (0, 1))[corner]
                layer.data[loop].uv = ((tile % 4 + .016 + u * .968) / 4, (tile // 4 + .016 + v * .968) / 4)
    else:
        data.materials.append(material)
        for polygon in data.polygons:
            polygon.use_smooth = smooth
    return obj


def group(name, position):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = xyz(position)
    return obj


def box(name, p, size, material, bevel=.012, parent=None, roll=0):
    x, y, z = (axis / 2 for axis in size)
    points = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
              (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    faces = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
             (7, 6, 2, 3), (4, 7, 3, 0), (1, 2, 6, 5)]
    obj = mesh(name, p, points, faces, material, parent)
    obj.rotation_euler = Euler((roll, 0, 0))
    if bevel:
        modifier = obj.modifiers.new("Worn arris", "BEVEL")
        modifier.width = bevel
        modifier.segments = 3
        modifier.harden_normals = True
    return obj


def skin(name, p, rings, material, parent=None):
    rows, columns = len(rings), len(rings[0])
    faces, uv = [], []
    for i in range(rows - 1):
        for j in range(columns):
            next_j = (j + 1) % columns
            base = i * columns
            faces.append((base + j, base + columns + j, base + columns + next_j, base + next_j))
            left, right = j / columns, (j + 1) / columns
            low, high = i / (rows - 1), (i + 1) / (rows - 1)
            uv.append(((left, low), (left, high), (right, high), (right, low)))
    return mesh(name, p, [corner for ring in rings for corner in ring], faces, material, parent, uv, True)


def lathe(name, p, profile, material, axis="y", sides=64, parent=None, flutes=0):
    rings = []
    for radius, y in profile:
        ring = []
        for i in range(sides):
            theta = TAU * i / sides
            r = radius - (.0017 * (1 - math.cos(theta * flutes)) if flutes and radius > .018 else 0)
            x, z = r * math.cos(theta), r * math.sin(theta)
            ring.append((y, -x, z) if axis == "x" else ((x, -z, y) if axis == "z" else (x, y, z)))
        rings.append(ring)
    return skin(name, p, rings, material, parent)


def turned(name, p, radius, length, mat, axis="y", sides=64, parent=None, flutes=0):
    edge = min(radius * .15, length * .22, .012)
    h = length / 2
    profile = [(0, -h), (radius - edge, -h), (radius - .30 * edge, -h + .30 * edge),
               (radius, -h + edge), (radius, h - edge),
               (radius - .30 * edge, h - .30 * edge), (radius - edge, h), (0, h)]
    return lathe(name, p, profile, mat, axis, sides, parent, flutes)


def fastener(p, axis="y", parent=None, radius=.027):
    return turned("Slotted screw collar", p, radius, .012, "bright", axis, 32, parent)


def darkroom():
    box("Packed stone floor", (0, -.13, -.15), (7.8, .25, 7.0), "basalt")
    box("Ceiling", (0, 3.49, -.15), (7.8, .14, 7.0), "timber")
    box("Left plaster", (-3.92, 1.72, -.15), (.22, 3.44, 7.0), "plaster")
    box("Right plaster", (3.92, 1.72, -.15), (.22, 3.44, 7.0), "plaster")
    box("Back wall left", (-1.31, 1.70, -3.5), (5.18, 3.44, .23), "plaster")
    box("Back wall right", (3.29, 1.70, -3.5), (1.22, 3.44, .23), "plaster")
    box("Under shutter", (1.955, .65, -3.50), (1.35, 1.30, .23), "plaster")
    box("Over shutter", (1.955, 3.08, -3.50), (1.35, .68, .23), "plaster")
    for course in range(3):
        for i in range(15):
            x = (i - 7) * .51 + (course % 2) * .23
            block = box("Pitched basalt", (x, .17 + .29 * course, -3.35),
                        (RNG.uniform(.46, .50), RNG.uniform(.23, .29), RNG.uniform(.11, .21)), "basalt", .063)
            block.rotation_euler.z = RNG.uniform(-.09, .09)
        for side in (-1, 1):
            for i in range(11):
                z = -3.16 + .58 * i + .18 * (course % 2)
                box("Volcanic foundation", (side * 3.77, .17 + .29 * course, z),
                    (.18, RNG.uniform(.24, .29), RNG.uniform(.50, .57)), "basalt", .061)
    for i in range(8):
        box("Adzed ceiling beam", (0, 3.29, -3.36 + .86 * i), (7.74, .24, .19), "timber", .026)
    for x in (-3.67, -2.85, -1.1, .96, 2.73, 3.67):
        box("Wall upright", (x, 2.13, -3.27), (.145, 2.30, .17), "timber", .023)
    box("Back lintel", (0, 2.98, -3.23), (7.65, .18, .24), "timber", .024)

    for x in (1.28, 2.63):
        box("Shutter jamb", (x, 2.02, -3.40), (.11, 1.55, .24), "endgrain")
    for y in (1.29, 2.76):
        box("Shutter rail", (1.955, y, -3.37), (1.46, .13, .29), "endgrain")
    for row in range(11):
        y = 1.40 + row * .123
        box("Tilted louver", (1.955, y, -3.39), (1.25, .038, .195), "timber", .008, roll=.50)
    box("Night sky through the slats", (1.955, 2.02, -3.88), (1.49, 1.50, .02), NIGHT, 0)
    for x in (1.38, 2.54):
        for y in (1.53, 2.51):
            box("Strap hinge", (x, y, -3.249), (.145, .073, .026), "iron")
            fastener((x, y, -3.227), "z", radius=.015)

    for i in range(6):
        box("Bench-top plank", (0, .878, -2.91 + .265 * i), (7.38, .124, .259), "timber", .023)
    for x in (-3.48, -1.18, 1.14, 3.48):
        for z in (-2.91, -1.64):
            box("Bench leg", (x, .42, z), (.19, .84, .22), "endgrain", .025)
            fastener((x, .74, z + .123), "z")
        box("Trestle brace", (x, .28, -2.28), (.124, .14, 1.37), "timber")
    for z in (-2.93, -1.52):
        box("Apron", (0, .754, z), (7.27, .158, .13), "endgrain", .019)
    box("Darkroom shelf", (-2.05, 1.66, -3.00), (2.75, .09, .55), "timber")
    for x in (-3.27, -1.00):
        box("Shelf bracket", (x, 1.52, -3.19), (.083, .26, .27), "oxide", .018)
    for i, (x, radius, height) in enumerate([(-3.16, .13, .36), (-2.82, .10, .27),
                                            (-2.54, .11, .34), (-1.18, .083, .24)]):
        lathe("Stoneware reagent bottle", (x, 1.71, -2.94),
              [(0, 0), (radius * .94, 0), (radius, .022), (radius, height * .65),
               (radius * .93, height * .76), (radius * .45, height * .85), (radius * .42, height),
               (radius * .50, height + .008), (radius * .50, height + .027), (0, height + .027)],
              "blueglaze" if i == 1 else "ceramic", sides=80)
        turned("Cork stopper", (x, 1.75 + height, -2.94), radius * .44, .046, "sacking")
        box("Bottle paper label", (x, 1.80, -2.94 + radius), (radius * 1.29, .078, .012), "paper", .004)

    # Black waxed shutters and pale glass catch opposing colors above the wet bench.
    for i in range(20):
        midpoint = i / 19
        y = 2.77 - .42 * midpoint * (1 - midpoint)
        span = turned("Drying twine", (-3.39 + i * .143, y, -2.83), .007, .15, "sacking", "x", 12)
        span.rotation_euler.y = (midpoint - .5) * -.14
    for i, x in enumerate((-3.17, -2.60, -2.06, -1.49, -.90)):
        y = 2.67 - .067 * math.sin(i * .76)
        box("Wooden peg", (x, y + .04, -2.82), (.050, .16, .047), "endgrain", .006, roll=.10)
        plate = box("Drying eclipse glass", (x, y - .125, -2.81), (.34, .26, .013), GLASS, .004)
        plate.rotation_euler.y = i * .066 - .16
        box("Blackened plate margin", (x, y - .235, -2.798), (.30, .021, .008), "iron", .002)

    x, z = -1.23, -2.12
    turned("Lantern ceiling chain", (x, 3.08, z), .014, .70, "iron", sides=24)
    lathe("Safelight spun bonnet", (x, 2.74, z), [(0, -.056), (.23, -.056), (.24, -.033), (.14, .045),
          (.065, .073), (.057, .12), (0, .125)], "oxide", sides=96)
    turned("Ruby sleeve", (x, 2.54, z), .155, .26, RUBY, sides=96)
    turned("Safelight cage foot", (x, 2.38, z), .206, .074, "brass", sides=96)
    for y in (2.42, 2.60, 2.67):
        turned("Safelight girdle", (x, y, z), .170, .017, "oxide", sides=80)
    for i in range(10):
        theta = TAU * i / 10
        turned("Cage bar", (x + .173 * math.cos(theta), 2.54, z + .173 * math.sin(theta)),
               .012, .29, "bright", sides=24)

    x, z = 3.04, -2.46
    turned("Lamp cast foot", (x, 1.00, z), .191, .104, "bakelite", sides=80)
    turned("Lamp stand", (x, 1.30, z), .034, .60, "brass")
    lathe("Inspection lamp shade", (x, 1.62, z),
          [(.203, -.022), (.207, -.007), (.18, .065), (.118, .125), (.062, .154),
           (.050, .154), (.111, .11), (.168, .057), (.192, -.022), (.203, -.022)], "brass", sides=112)
    turned("Inspection lamp diffuser", (x, 1.595, z), .137, .025, AMBER, sides=72)
    for i in range(4):
        z = -.31 + (-1 if i % 2 else 1) * .18
        x = -2.16 + (-1 if i < 2 else 1) * .18
        box("Stool leg", (x, .30, z), (.077, .59, .081), "timber", .020)
    turned("Stool seat", (-2.16, .61, -.31), .309, .09, "endgrain", sides=84)


def rounded_loop(width, depth, y, radius):
    points = []
    for corner in range(4):
        angle = corner * math.pi / 2
        cx = math.copysign(width / 2 - radius, math.cos(angle + math.pi / 4))
        cz = math.copysign(depth / 2 - radius, math.sin(angle + math.pi / 4))
        for j in range(64):
            theta = angle + math.pi * j / 126
            points.append((cx + radius * math.cos(theta), y, cz + radius * math.sin(theta)))
    return points


def developer_tray():
    # The porcelain section travels from the underside up over the rolled rim
    # and down the inner wall. The last ring closes the floor under the bath.
    profile = [
        (.08, .06, .026, .022), (.62, .44, .026, .084), (1.06, .75, .029, .105),
        (1.12, .80, .039, .108), (1.14, .82, .060, .114), (1.18, .86, .120, .124),
        (1.21, .89, .163, .142), (1.25, .93, .180, .151), (1.26, .94, .196, .155),
        (1.25, .93, .210, .151), (1.22, .90, .218, .148), (1.18, .86, .219, .142),
        (1.15, .83, .208, .138), (1.14, .82, .190, .135), (1.112, .80, .158, .127),
        (1.08, .77, .127, .120), (1.02, .72, .075, .102), (.97, .67, .062, .093),
        (.90, .60, .058, .092), (.62, .40, .057, .081), (.08, .06, .057, .022)
    ]
    rings = []
    for i, first in enumerate(profile[:-1]):
        for j in range(2):
            rings.append(rounded_loop(*(a + (b - a) * j / 2 for a, b in zip(first, profile[i + 1]))))
    rings.append(rounded_loop(*profile[-1]))
    skin("Rolled glazed porcelain", (0, 0, 0), rings, "porcelain")
    skin("Cobalt rim pinstripe", (0, 0, 0), [rounded_loop(*p) for p in [
        (1.252, .933, .182, .151), (1.26, .94, .193, .155), (1.261, .941, .198, .155)
    ]], "blueglaze")
    box("Tray floor", (0, .038, 0), (.97, .04, .63), "porcelain")
    for x in (-.47, .47):
        for z in (-.33, .33):
            turned("Unglazed pad", (x, .025, z), .062, .049, "ceramic", sides=48)
    for z in (-.24, .01, .26):
        box("Glass rest rib", (0, .062, z), (.88, .020, .017), "porcelain", .007)


def comparator():
    box("Comparator foot", (0, .069, 0), (1.39, .138, .89), "bakelite", .063)
    box("Beveled brass bed", (0, .133, .012), (1.29, .076, .81), "brass", .038)
    for x in (-.52, .52):
        for z in (-.32, .32):
            fastener((x, .178, z))
    for x in (-.46, .46):
        turned("Column shoe", (x, .201, -.28), .103, .112, "oxide", sides=80)
        turned("Ground brass upright", (x, .491, -.28), .056, .58, "bright", sides=80)
        turned("Focusing collar", (x, .699, -.28), .081, .111, "brass", sides=96, flutes=24)
        turned("Column cap", (x, .798, -.28), .072, .06, "oxide", sides=64)
    box("Binocular bridge", (0, .755, -.273), (1.01, .12, .19), "brass", .042)
    box("Prism box", (0, .768, -.075), (.47, .245, .34), "oxide", .047)
    for x in (-.146, .146):
        barrel = group("Eyepiece housing", (x, .875, .099))
        barrel.rotation_euler.x = .47
        turned("Binocular tube", (0, 0, 0), .108, .38, "brass", "z", 96, barrel)
        turned("Focusing ring", (0, 0, .146), .117, .082, "bright", "z", 128, barrel, 32)
        lathe("Eye cup", (0, 0, .211), [(0, -.033), (.110, -.033), (.124, -.01), (.127, .025),
              (.118, .045), (.090, .045), (.080, .015), (0, .013)], "bakelite", "z", 104, barrel)
        turned("Objective glass", (0, 0, .234), .083, .011, LENS, "z", 72, barrel)
    turned("Objective hood", (0, .619, -.008), .129, .162, "brass", sides=100)
    turned("Optical iris", (0, .520, -.008), .105, .055, "oxide", sides=100, flutes=20)
    turned("Objective lens", (0, .488, -.008), .060, .016, LENS, sides=72)
    box("Cross-slide", (0, .219, .053), (1.03, .089, .60), "iron", .028)
    box("Raised stage rim", (0, .277, .074), (.86, .054, .55), "bright", .019)
    box("Frosted glass backlight", (0, .306, .074), (.73, .029, .48), FROST, .008)
    for x in (-.38, .38):
        box("Reversible plate clamp", (x, .329, .077), (.094, .033, .45), "brass", .012)
        fastener((x, .356, .22))
        box("Spring clamp toe", (x * .82, .35, .22), (.13, .028, .075), "bright", .010)
    turned("Micrometer sleeve", (.58, .242, .073), .080, .23, "oxide", "x", 80)
    drum = group("Micrometer", (.726, .242, .073))
    turned("Vernier drum", (0, 0, 0), .111, .212, "brass", "x", 160, drum, 40)
    turned("Polished vernier scale", (-.072, 0, 0), .113, .073, "bright", "x", 128, drum)
    turned("Vernier cap", (.111, 0, 0), .093, .04, "oxide", "x", 96, drum)
    for i in range(40):
        a = TAU * i / 40
        mark = box("Incised scale division", (-.081, .114 * math.cos(a), .114 * math.sin(a)),
                   (.043 if i % 5 == 0 else .020, .0016, .0025), "bakelite", 0, drum)
        mark.rotation_euler.x = -a
    turned("Fine focus", (-.535, .624, -.246), .103, .093, "oxide", "x", 100, flutes=25)
    box("Serial number plate", (.0, .123, .452), (.41, .067, .012), "bright", .011)


def telegraph():
    box("Ebonized register base", (0, .067, 0), (1.47, .13, .93), "bakelite", .052)
    box("Brass mounting bed", (0, .143, .0), (1.35, .039, .84), "brass", .018)
    for x in (-.60, .60):
        for z in (-.34, .34):
            fastener((x, .169, z))
    for x in (-.458, -.131):
        box("Fulcrum stanchion", (x, .228, -.035), (.086, .158, .145), "oxide", .026)
        turned("Lever pivot pin", (x, .287, -.035), .040, .116, "bright", "x", 56)
    for z in (-.279, .177):
        turned("Contact pedestal", (-.292, .185, z), .069, .063, "bakelite", sides=84)
        turned("Contact screw", (-.292, .227, z), .032, .041, "bright", sides=64)
    lever = group("Lever", (-.294, .287, -.035))
    box("Tapered key beam", (0, 0, .065), (.116, .053, .64), "brass", .022, lever)
    box("Lever spine", (0, .015, -.019), (.085, .052, .34), "bright", .023, lever)
    turned("Key locating nut", (0, .042, .342), .042, .080, "bright", parent=lever)
    lathe("Bakelite finger button", (0, .089, .342), [(0, -.030), (.077, -.030), (.091, -.014),
          (.100, .008), (.095, .030), (.077, .045), (.041, .049), (0, .049)],
          "bakelite", sides=112, parent=lever)
    turned("Back tension adjuster", (0, .048, -.222), .052, .093, "bright", sides=88, parent=lever, flutes=22)

    for x in (.092, .408):
        turned("Electromagnet core", (x, .232, -.155), .088, .147, "iron", "z", 72)
        for k in range(11):
            turned("Copper winding", (x, .232, -.214 + k * .013), .094, .015, "copper", "z", 52)
        for z in (-.236, -.071):
            turned("Brass coil cheek", (x, .232, z), .103, .024, "brass", "z", 80)
    for x in (.202, .564):
        box("Register spool pillar", (x, .292, -.245), (.058, .295, .11), "oxide", .018)
        box("Paper guide cheek", (x, .231, .148), (.046, .133, .34), "brass", .017)
    spool = group("Spool", (.384, .428, -.245))
    turned("Cream paper roll", (0, 0, 0), .131, .194, "paper", "x", 112, spool)
    for x in (-.112, .112):
        turned("Flanged spool cheek", (x, 0, 0), .139, .022, "brass", "x", 104, spool)
        turned("Spool hub", (x * 1.29, 0, 0), .045, .04, "bright", "x", 80, spool, 20)
    for z in (.052, .201):
        turned("Paper roller", (.384, .241, z), .026, .314, "iron", "x", 72)
        box("Polished guide bar", (.384, .269, z), (.314, .026, .039), "bright", .009)
    box("Register engraved plate", (.37, .148, .434), (.43, .071, .017), "bright", .011)


def export(name, build):
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    build()
    path = OUTPUT / (name + ".glb")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_apply=True,
                              export_animations=False, export_image_format="AUTO")
    print(f"{path.name}: {path.stat().st_size:,} bytes", flush=True)


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUTPUT) as scratch:
        directory = Path(scratch)
        bake(directory)
        ATLAS = atlas_material(directory)
        NIGHT = finish("Twilight under the shutters", (.082, .23, .37), .91, 1.1)
        RUBY = finish("Deep red safelight glass", (.63, .006, .021), .23, 2.8)
        AMBER = finish("Warm inspection diffuser", (1.0, .48, .09), .32, 2.0)
        LENS = finish("Blue-gray optical glass", (.065, .12, .16), .08)
        FROST = finish("Cold ground glass", (.46, .73, .85), .37, .55)
        GLASS = finish("Drying glass", (.23, .36, .40), .16, 0, .46)
        for model in (darkroom, comparator, developer_tray, telegraph):
            export(model.__name__, model)
    total = sum(path.stat().st_size for path in OUTPUT.glob("*.glb"))
    print(f"Act 4 asset budget: {total:,} / 35,000,000 bytes")
    if total > 35_000_000:
        raise RuntimeError("Act 4 GLBs exceed the 35 MB asset budget")
