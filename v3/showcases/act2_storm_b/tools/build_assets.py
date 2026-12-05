"""Build the four original RMS Anselm glTF assets with Blender 5.3."""
import math
import struct
import tempfile
import zlib
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

OUT = Path(__file__).resolve().parents[1] / "assets"
RES = 2048
TAU = math.tau


def point(xyz):
    x, y, z = xyz
    return Vector((x, -z, y))


def rgb(hex_color):
    srgb = [int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in srgb)


def material(name, color, roughness=0.45, metal=0, emission=0):
    mat = bpy.data.materials.new(name)
    shader = mat.node_tree.nodes.get("Principled BSDF")
    tint = (*rgb(color), 1)
    shader.inputs["Base Color"].default_value = tint
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Emission Color"].default_value = tint
    shader.inputs["Emission Strength"].default_value = emission
    return mat


def png(path, data):
    """Write baked RGB pixels as filtered PNG rows for embedding in GLB."""
    def chunk(kind, value):
        return struct.pack(">I", len(value)) + kind + value + struct.pack(">I", zlib.crc32(kind + value))

    pixels = np.ascontiguousarray(data)
    left = pixels.copy()
    left[:, 1:] -= pixels[:, :-1]
    scanlines = np.column_stack((np.ones(RES, np.uint8), left.reshape(RES, -1)))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     + chunk(b"IHDR", struct.pack(">IIBBBBB", RES, RES, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(scanlines, 6)) + chunk(b"IEND", b""))


def baked_material(folder, name, color, roughness, metal, wood):
    """Bake tileable albedo, packed roughness/metalness, and tangent normals."""
    u = np.linspace(0, TAU, RES, endpoint=False, dtype=np.float32)[None, :]
    v = u.T
    if wood:
        warped = v + .014 * np.sin(u * 3 + v * 2) + .009 * np.sin(u * 8 - v * 3)
        height = (.52 * np.sin(21 * warped + np.cos(v * 4) * 2)
                  + .24 * np.sin(57 * warped + np.sin(u * 4 + v * 9) * 1.5)
                  + .12 * np.sin(143 * warped) + .12 * np.cos(v * 7 + np.cos(u * 3)))
    else:
        height = (.48 * np.sin(v * 39 + .24 * np.sin(u * 3 + v * 5))
                  + .16 * np.sin(v * 163 + u * 2) + .25 * np.cos(u * 5 + v * 7)
                  + .11 * np.sin(u * 51 - v * 21))
    grain = np.rint(height * (9 if wood else 5)).astype(np.int16)

    mat = material(name, color, roughness, metal)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes.get("Principled BSDF")

    def texture(suffix, data, space):
        path = folder / f"{name}_{suffix}.png"
        png(path, data)
        image = bpy.data.images.load(str(path))
        image.colorspace_settings.name = space
        node = nodes.new("ShaderNodeTexImage")
        node.image = image
        return node.outputs["Color"]

    color_bytes = np.array([int(color[i:i+2], 16) for i in (0, 2, 4)])
    albedo = np.clip(color_bytes + grain[:, :, None], 0, 255).astype(np.uint8)
    links.new(texture("albedo", albedo, "sRGB"), shader.inputs["Base Color"])

    packed = np.empty((RES, RES, 3), np.uint8)
    packed[:, :, 0] = 255
    packed[:, :, 1] = (roughness * 255 + grain * 1.4).astype(np.uint8)
    packed[:, :, 2] = round(metal * 255)
    channels = nodes.new("ShaderNodeSeparateColor")
    links.new(texture("metal_rough", packed, "Non-Color"), channels.inputs[0])
    links.new(channels.outputs["Green"], shader.inputs["Roughness"])
    links.new(channels.outputs["Blue"], shader.inputs["Metallic"])

    normal = np.empty_like(packed)
    normal[:, :, 0] = np.rint(128 + (np.roll(height, 1, 1) - np.roll(height, -1, 1)) * 19)
    normal[:, :, 1] = np.rint(128 + (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * (31 if wood else 11))
    normal[:, :, 2] = 255
    mapping = nodes.new("ShaderNodeNormalMap")
    links.new(texture("normal", normal, "Non-Color"), mapping.inputs["Color"])
    links.new(mapping.outputs[0], shader.inputs["Normal"])
    return mat


def finish(obj, mat, bevel=0, smooth=False):
    obj.data.materials.append(mat)
    if smooth:
        for poly in obj.data.polygons:
            poly.use_smooth = True
    if bevel:
        edges = obj.modifiers.new("Machined edges", "BEVEL")
        edges.width, edges.segments = bevel, 3
        edges.harden_normals = True
    return obj


def box(center, dimensions, mat, bevel=.016, yaw=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=point(center))
    obj = bpy.context.object
    x, y, z = dimensions
    obj.dimensions = (x, z, y)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.z = yaw
    return finish(obj, mat, bevel)


def shaft(start, end, radius, mat, sides=20, bevel=.007, tip=None):
    start, end = point(start), point(end)
    axis = end - start
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=radius,
                                   radius2=radius if tip is None else tip,
                                   depth=axis.length, location=(start + end) / 2)
    obj = bpy.context.object
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = axis.to_track_quat("Z", "Y")
    finish(obj, mat, bevel, True)
    for face in obj.data.polygons:
        if len(face.vertices) > 4:
            face.use_smooth = False
    return obj


def line(points, diameter, mat, sides=12):
    for start, end in zip(points, points[1:]):
        shaft(start, end, diameter / 2, mat, sides, 0)


def ring(center, axis, radius, wire, mat, resolution=48):
    bpy.ops.mesh.primitive_torus_add(major_segments=resolution, minor_segments=10,
                                     location=point(center), major_radius=radius, minor_radius=wire)
    obj = bpy.context.object
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = point(axis).to_track_quat("Z", "Y")
    return finish(obj, mat, smooth=True)


def sphere(center, radius, mat, squash=1):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=radius, location=point(center))
    bpy.context.object.scale.z = squash
    return finish(bpy.context.object, mat, smooth=True)


def profile(name, center, rows, mat, start=0, span=TAU, sides=64):
    cx, cy, cz = center
    vertices = []
    for radius, height in rows:
        for i in range(sides + 1):
            angle = start + span * i / sides
            vertices.append(point((cx + radius * math.cos(angle), cy + height, cz + radius * math.sin(angle))))
    stride = sides + 1
    faces = []
    for row in range(len(rows) - 1):
        for i in range(sides):
            a = row * stride + i
            faces.append((a, a + stride, a + stride + 1, a + 1))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    uv = mesh.uv_layers.new()
    for loop in mesh.loops:
        row, col = divmod(loop.vertex_index, stride)
        uv.data[loop.index].uv = (col / sides, row / (len(rows) - 1))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish(obj, mat, smooth=True)


# Original 3 x 5 stroke stencil. Coordinates are read top to bottom.
GLYPHS = {
    "A": "010 101 111 101 101", "B": "110 101 110 101 110", "C": "011 100 100 100 011",
    "D": "110 101 101 101 110", "E": "111 100 110 100 111", "F": "111 100 110 100 100",
    "G": "011 100 101 101 011", "H": "101 101 111 101 101", "I": "111 010 010 010 111",
    "K": "101 101 110 101 101", "L": "100 100 100 100 111", "M": "101 111 111 101 101", "N": "101 111 111 111 101",
    "O": "010 101 101 101 010", "P": "110 101 110 100 100", "R": "110 101 110 101 101",
    "S": "011 100 010 001 110", "T": "111 010 010 010 010", "W": "101 101 111 111 101",
    "U": "101 101 101 101 111", "V": "101 101 101 101 010", "Y": "101 101 010 010 010", "1": "010 110 010 010 111",
    "9": "111 101 111 001 111", "·": "000 000 010 000 000",
}


def stencil(text, origin, right, up, pixels, mat):
    vertices, faces = [], []
    base, right, up = point(origin), point(right) * pixels, point(up) * pixels
    for index, char in enumerate(text):
        if char == " ":
            continue
        rows = GLYPHS["I" if char == "Í" else char].split()
        if char == "Í":
            rows = ["001"] + rows
        for row, dots in enumerate(reversed(rows)):
            for col, pixel in enumerate(dots):
                if pixel != "1":
                    continue
                p = base + right * (index * 4 + col) + up * row
                faces.append(tuple(range(len(vertices), len(vertices) + 4)))
                vertices.extend((p, p + right * .84, p + (right + up) * .84, p + up * .84))
    mesh = bpy.data.meshes.new(text)
    mesh.from_pydata(vertices, [], faces)
    obj = bpy.data.objects.new(text, mesh)
    bpy.context.collection.objects.link(obj)
    finish(obj, mat)


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = next(iter(bpy.context.selected_objects))
    # Keep a single mesh per asset, with one render surface per material.
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    obj.data.name = name
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB",
                              export_image_format="AUTO", export_yup=True, use_selection=True)
    bpy.ops.object.delete()


def promenade(m):
    teak, oak, brass, paint, iron = (m[k] for k in ("teak", "oak", "brass", "paint", "iron"))
    for row in range(27):
        z = -4.15 + row * .315
        breaks = [-24] + [x + (row % 4) * .95 for x in range(-22, 32, 5)] + [35]
        for left, right in zip(breaks, breaks[1:]):
            plank = box(((left + right) / 2, -.075, z), (right - left - .027, .15, .302), teak, .009)
            for loop in plank.data.loops:
                v = plank.data.vertices[loop.vertex_index].co
                plank.data.uv_layers.active.data[loop.index].uv = (
                    v.x / 4.9 + .5 + row * .27, (v.y + v.z) / .32 + .5 + row * .37)
    box((5.5, -.23, -.01), (59, .18, 8.66), iron)
    box((5.5, -3.4, 4.30), (59, 6.5, .32), iron, .08)
    box((5.5, .25, 4.05), (59, .5, .16), paint, .025)
    box((5.5, .51, 4.05), (59, .075, .22), brass)
    for height in (.78, 1.0):
        box((5.5, height, 4.05), (59, .036, .056), paint)
    box((5.5, 1.19, 4.05), (59, .12, .22), teak, .04)
    for x in np.arange(-23, 35, 1.25):
        shaft((x, .43, 4.05), (x, 1.17, 4.05), .029, paint, 12)
        for y in (.29, .43, .72, 1.0):
            sphere((x, y, 3.964 if y < .5 else 4.05), .038, brass if y > .5 else paint)

    box((2.0, 3.21, -1.29), (40.0, .28, 6.06), oak)
    box((2.0, 3.19, 1.76), (40.0, .33, .18), oak)
    box((2.0, 3.04, 1.85), (40.0, .035, .046), brass)
    for x in np.arange(-17.5, 22, 1.12):
        box((x, 3.035, -1.30), (.095, .15, 6.03), oak)
    for x in (-13, -1.0, 8.7, 19.0):
        shaft((x, .0, 1.72), (x, 3.09, 1.72), .085, oak, 16)
        for y in (.13, 2.87):
            shaft((x, y, 1.72), (x, y + .16, 1.72), .109, brass, 24)
    for x, width in [(-11.65, 12.7), (-3.60, 1.26), (7.00, 18.06), (19.8, 4.4)]:
        box((x, 1.55, -4.35), (width, 3.1, .32), oak)
    box((2.0, 2.88, -4.05), (40, .42, .38), oak)
    box((2.0, .53, -4.07), (40, .075, .13), oak)
    for center in (-12.8, -8.2, .05, 4.42, 8.79, 13.16, 18.02):
        box((center, 1.77, -4.135), (2.64, 1.63, .14), oak, .06)
        box((center, 1.78, -4.054), (2.22, 1.28, .025), m["window"], .045)
        box((center, 1.21, -4.032), (2.24, .14, .02), m["deep_glow"], .013)
        for dx in (-.77, 0, .77):
            box((center + dx, 1.78, -4.009), (.052, 1.34, .07), oak)
        box((center, 2.15, -4.005), (2.34, .057, .085), oak)
        box((center, 1.10, -3.98), (2.5, .083, .174), oak)
        for dx in (-.98, .98):
            box((center + dx, 1.80, -4.028), (.2, 1.15, .018), m["deep_glow"], .025)
        box((center + .48, 1.39, -4.027), (.52, .085, .016), m["silhouette"])
        shaft((center + .44, 1.43, -4.020), (center + .44, 1.73, -4.020), .023, m["silhouette"])
        shaft((center + .44, 1.67, -4.020), (center + .44, 1.81, -4.020),
              .118, m["deep_glow"], tip=.060)
    for x in (-15.24, -10.50, -5.48, 2.22, 6.64, 11.02, 15.45, 20.1):
        shaft((x, 1.75, -4.14), (x, 1.75, -4.035), .274, m["deep_glow"], 48)
        ring((x, 1.75, -3.984), (0, 0, 1), .276, .038, brass)
        for i in range(8):
            a = TAU * i / 8
            sphere((x + .276 * math.cos(a), 1.75 + .276 * math.sin(a), -3.944), .019, brass)
        box((x, 2.52, -4.04), (.23, .34, .13), brass)
        shaft((x, 2.50, -3.95), (x, 2.50, -3.71), .044, brass)
        shaft((x, 2.33, -3.69), (x, 2.70, -3.69), .094, m["lamp"], 24)
        for y in (2.34, 2.67, 2.70):
            ring((x, y, -3.69), (0, 1, 0), .096, .018, brass, 32)
        shaft((x, 2.7, -3.69), (x, 2.78, -3.69), .12, brass, tip=.031)
    # The recess and the hinged leaf both carry real depth.
    box((-2.53, 1.35, -4.98), (1.22, 2.70, .12), m["deep_glow"])
    box((-2.53, .04, -4.53), (1.23, .09, 1.11), oak)
    for x in (-3.00, -2.03):
        box((x, 1.38, -4.18), (.12, 2.72, .26), brass, .024)
    box((-2.52, 2.73, -4.18), (1.09, .12, .26), brass, .024)

    def leaf(dx, y, width, height, mat, depth=.085):
        box((-2.99 + dx * .64, y, -4.13 + dx * .768), (width, height, depth), mat, .019, -.876)

    for dx in (.04, .91):
        leaf(dx, 1.34, .10, 2.61, oak)
    for y, height in ((.63, 1.23), (1.27, .13), (1.95, .064), (2.57, .16)):
        leaf(.476, y, .91, height, oak)
    leaf(.476, 1.92, .77, 1.14, m["deep_glow"], .038)
    leaf(.80, 1.18, .10, .23, brass, .135)
    sphere((-2.415, 1.19, -3.47), .042, brass)
    stencil("ANSELM", (-2.88, 2.90, -3.85), (1, 0, 0), (0, 1, 0), .031, brass)

    for x in (12.75, 21.4, 30.0):
        box((x, .11, 3.2), (.61, .22, .55), iron, .04)
        arch = [(x, .14, 3.2), (x, 2.57, 3.2), (x + .07, 3.34, 3.28),
                (x + .25, 3.80, 3.63), (x + .51, 3.92, 4.22), (x + .59, 3.74, 4.71)]
        line(arch, .164, brass)
        for p in arch[1:]:
            sphere(p, .085, brass)
        shaft(arch[-1], (x + .59, .7, 4.71), .022, m["hemp"], 10)
        ring((x + .59, .68, 4.71), (1, 0, 0), .10, .021, iron, 28)
        for y in np.arange(.30, 2.27, .29):
            for dz in (-.085, .085):
                sphere((x - .077, y, 3.2 + dz), .033, brass)
    shaft((22, .0, -.6), (22, 11.6, -.6), .29, oak, 40, tip=.12)
    for y in (.3, 1.5, 3.0, 6.75, 9.44, 11.41):
        shaft((22, y, -.6), (22, y + .17, -.6), .31 - .013 * y, brass, 32)
    shaft((22, 8.9, -3.95), (22, 8.9, 2.75), .088, oak, 20)
    for x, z in ((9.1, 3.65), (33.8, 3.8), (34.2, -3.8), (11.8, -4.2)):
        shaft((22, 10.95, -.6), (x, 1.25, z), .035, m["hemp"], 10, 0)
    for y in np.arange(.7, 7.7, .36):
        shaft((21.70, y, -.9), (21.70, y, -.3), .019, brass, 12)
    shaft((22, 11.69, -.6), (22, 11.86, -.6), .15, m["lamp"], 28)
    export("promenade")


def binnacle(m):
    brass, oak, iron = m["brass"], m["oak"], m["iron"]
    shaft((0, 0.018, 0), (0, .105, 0), .435, brass, 64, .02)
    shaft((0, .10, 0), (0, .265, 0), .36, oak, 12, .025, tip=.31)
    profile("Varnished binnacle pedestal", (0, 0, 0),
            [( .31, .23), (.325, .31), (.274, .42), (.246, .59), (.25, 1.10),
             (.302, 1.28), (.369, 1.36), (.394, 1.49)], oak)
    for radius, y in ((.383, .15), (.321, .32), (.259, .57), (.258, 1.13), (.372, 1.37), (.423, 1.52)):
        ring((0, y, 0), (0, 1, 0), radius, .019, brass)
    shaft((0, 1.43, 0), (0, 1.56, 0), .414, brass, 64, .02)
    # The viewing port opens toward the promenade. A solid crown shields the rose.
    dome = [(.414, 1.55), (.417, 1.66), (.409, 1.78), (.372, 1.89), (.306, 1.99),
            (.225, 2.055), (.137, 2.097), (.048, 2.124), (.006, 2.125)]
    profile("Compass hood", (0, 0, 0), dome, brass, -1.81, 3.62)
    profile("Inner burnished hood", (0, 0, 0), [(r - .004, y - .005) for r, y in reversed(dome)],
            brass, -1.81, 3.62)
    for angle in (-1.81, 1.81):
        line([(r * math.cos(angle), y, r * math.sin(angle)) for r, y in dome[:-1]], .045, brass)
    ring((0, 2.11, 0), (0, 1, 0), .112, .018, brass)
    shaft((0, 2.115, 0), (0, 2.19, 0), .06, brass, 32, .013, tip=.038)
    sphere((0, 2.198, 0), .049, brass, .68)
    for side in (-1, 1):
        shaft((.035, 1.23, side * .25), (.035, 1.23, side * .69), .048, brass, 32)
        shaft((.035, 1.22, side * .59), (.035, 1.41, side * .59), .039, brass, 24)
        sphere((.035, 1.42, side * .606), .174, iron)
        ring((.035, 1.42, side * .606), (0, 1, 0), .173, .008, m["dark_brass"])
        for y in (1.54, 1.85):
            shaft((.18, y - .025, side * .33), (.18, y + .025, side * .33), .119, brass, 32)
        shaft((.18, 1.565, side * .33), (.18, 1.84, side * .33), .080, m["lamp"], 32)
        for i in range(6):
            a = TAU * i / 6
            x, z = .18 + .089 * math.cos(a), side * .33 + .089 * math.sin(a)
            shaft((x, 1.55, z), (x, 1.85, z), .009, brass, 12)
        sphere((.18, 1.87, side * .33), .086, brass, .45)
    box((-.251, .94, 0), (.043, .37, .272), brass, .027)
    box((-.277, .94, 0), (.012, .287, .207), m["dark_brass"], .018)
    stencil("KELVIN", (-.285, 1.020, -.087), (0, 0, 1), (0, 1, 0), .0075, m["ivory"])
    for z in (-.098, .098):
        for y in (.803, 1.075):
            shaft((-.282, y, z), (-.302, y, z), .013, brass, 12, .002)
    for i in range(12):
        angle = TAU * i / 12
        x, z = .404 * math.cos(angle), .404 * math.sin(angle)
        shaft((x, .092, z), (x, .132, z), .021, brass, 12)
    export("binnacle")

    for radius, y in ((.365, 0), (.331, .019), (.283, .029)):
        ring((0, y, 0), (0, 1, 0), radius, .014, brass)
    for z in (-.356, .356):
        shaft((0, -.021, z), (0, .023, z), .036, brass, 24)
    shaft((0, -.008, 0), (0, .020, 0), .296, m["rose"], 96, .003)
    for i in range(72):
        angle = TAU * i / 72
        x, z = math.cos(angle), math.sin(angle)
        length = .039 if i % 6 == 0 else .015
        line([(.27 * x, .024, .27 * z), ((.27 - length) * x, .024, (.27 - length) * z)],
             .0042, m["ivory"], 6)
    for i in range(8):
        a = TAU * i / 8
        size = .205 if i % 2 == 0 else .131
        line([(0, .026, 0), (size * math.cos(a), .028, size * math.sin(a))],
             .014 if i == 4 else .009, m["red"] if i == 4 else m["ivory"], 8)
    for letter, x, z in (("N", -.245, -.014), ("S", .21, -.014), ("E", -.02, .200), ("W", -.02, -.239)):
        stencil(letter, (x, .029, z), (0, 0, 1), (1, 0, 0), .009, m["ivory"])
    sphere((0, .027, 0), .023, brass, .65)
    export("compass_rose")


def cargo(m):
    brass, oak, iron = m["brass"], m["oak"], m["iron"]
    x, z = 0, 0
    shaft((x, .018, z), (x, .113, z), .283, brass, 64, .025)
    profile("Engine order stand", (x, 0, z),
            [(.228, .08), (.229, .16), (.159, .21), (.107, .30), (.086, .47),
             (.089, 1.14), (.137, 1.30), (.158, 1.39)], brass)
    for y, radius in ((.23, .168), (.49, .091), (1.12, .098), (1.30, .145)):
        ring((x, y, z), (0, 1, 0), radius, .012, brass)
    shaft((x - .14, 1.66, z), (x + .15, 1.66, z), .355, brass, 80, .033)
    shaft((x - .160, 1.66, z), (x - .135, 1.66, z), .299, m["dark_brass"], 80)
    ring((x - .170, 1.66, z), (1, 0, 0), .298, .016, brass)
    for i in range(24):
        a = TAU * i / 24
        line([(x - .18, 1.66 + .265 * math.cos(a), z + .265 * math.sin(a)),
              (x - .18, 1.66 + .237 * math.cos(a), z + .237 * math.sin(a))], .005, brass, 8)
    for label, y, offset in (("AHEAD", 1.806, -.095), ("STOP", 1.659, -.080), ("ASTERN", 1.48, -.11)):
        stencil(label, (x - .183, y, z + offset), (0, 0, 1), (0, 1, 0), .0095, m["ivory"])
    shaft((x - .235, 1.69, z), (x - .157, 1.69, z), .070, brass, 32)
    line([(x - .223, 1.69, z), (x - .275, 1.95, z - .175), (x - .31, 2.02, z - .23)], .046, brass, 24)
    shaft((x - .403, 2.02, z - .23), (x - .244, 2.02, z - .23), .067, oak, 32, .027)

    for cx, cy, cz, width, height, depth in [(8.2, .44, -.10, 1.2, .88, 1.53),
                                           (9.61, .37, .20, 1.45, .74, 1.27),
                                           (8.35, 1.18, -.02, .93, .59, 1.26)]:
        bottom = cy - height / 2
        for i in range(5):
            y = bottom + height * (i + .5) / 5
            box((cx, y, cz), (width, height / 5 - .014, depth), m["pine"][i % 3], .012)
        for dx in (-.42, .42):
            for dz in (-.5, .5):
                box((cx + dx * width, cy, cz + dz * depth), (.10, height + .028, .06), oak)
        for dz in (-.455, .455):
            for dx in (-.5, .5):
                box((cx + dx * width, cy, cz + dz * depth), (.060, height + .028, .111), oak)
                for dy in (-.35, .33):
                    shaft((cx + dx * (width + .058), cy + dy * height, cz + dz * depth),
                          (cx + dx * (width + .087), cy + dy * height, cz + dz * depth), .015, iron, 10, .003)
        for dz in (-.29, .29):
            # Three laid strands wrap the corners and catch narrow highlights.
            for strand in range(3):
                path = []
                for step in range(161):
                    t = step / 160 * TAU
                    c, s = math.cos(t), math.sin(t)
                    twist = t * 58 + TAU * strand / 3
                    radius = .0048 * math.cos(twist)
                    path.append((cx + math.copysign(abs(c) ** .14, c) * (width * .5 + .042 + radius),
                                 cy + math.copysign(abs(s) ** .14, s) * (height * .5 + .028 + radius),
                                 cz + dz * depth + .0055 * math.sin(twist)))
                curve = bpy.data.curves.new("Three-strand hemp lashing", "CURVE")
                curve.dimensions = "3D"
                curve.bevel_depth, curve.bevel_resolution = .008, 1
                spline = curve.splines.new("POLY")
                spline.points.add(len(path) - 1)
                for knot, coord in zip(spline.points, path):
                    knot.co = (*point(coord), 1)
                rope = bpy.data.objects.new("Three-strand hemp lashing", curve)
                bpy.context.collection.objects.link(rope)
                curve.materials.append(m["hemp"])
        box((cx - width / 2 - .016, cy, cz), (.029, height * .43, depth * .50), m["pine"][1])
        step = depth * .49 / (4 * len("CAMBRIDGE ·"))
        for label, dy in (("CAMBRIDGE ·", .025), ("PRÍNCIPE 1919", -.112)):
            start_z = cz - step * (4 * len(label) - 1) / 2
            stencil(label, (cx - width / 2 - .033, cy + dy, start_z),
                    (0, 0, 1), (0, 1, 0), step, m["ink"])
    export("cargo")


def build(folder):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    OUT.mkdir(exist_ok=True)
    mats = {
        "teak": baked_material(folder, "Rainwashed_teak", "805237", .29, 0, True),
        "oak": baked_material(folder, "Varnished_mahogany", "55311f", .31, 0, True),
        "brass": baked_material(folder, "Burnished_brass", "d9a45b", .27, .88, False),
        "paint": material("Salt white enamel", "aba79a", .34, .12),
        "iron": material("Japanned cast iron", "292c2c", .28, .55),
        "window": material("Amber curtained glazing", "d88338", .30, emission=2.4),
        "deep_glow": material("Low oil light", "a64c26", emission=1.55),
        "lamp": material("Oil flame glass", "ffba61", .25, emission=7.0),
        "silhouette": material("Stateroom silhouette", "4c2516", emission=.3),
        "rose": material("Compass enamel", "16342e", .31, .18, .18),
        "ivory": material("Painted ivory", "e8d2a2", .38, emission=.30),
        "red": material("North point carmine", "da5547", .34, emission=.45),
        "dark_brass": material("Engraved brass", "775033", .45, .7),
        "hemp": material("Tarred hemp", "927052", .83),
        "ink": material("Cambridge stencil pigment", "332c27", .68),
        "pine": [material("Crate pine " + color, color, .66) for color in ("876741", "9a774c", "8d6a43")],
    }
    promenade(mats)
    binnacle(mats)
    cargo(mats)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="anselm-pbr-") as folder:
        build(Path(folder))
