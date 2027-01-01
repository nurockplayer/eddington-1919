"""Build the Cambridge tabletop in metres. Object coordinates are written Y-up."""
import math
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

TEXTURES = Path(__file__).resolve().parent / "textures"
bpy.ops.wm.read_factory_settings(use_empty=True)


def xyz(point):
    x, y, z = point
    return x, -z, y


def material(name, color, roughness, metal=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Alpha"].default_value = alpha
    if alpha < 1:
        mat.surface_render_method = "BLENDED"
    return mat


def map_image(mat, image, socket):
    nodes = mat.node_tree.nodes
    node = nodes.new("ShaderNodeTexImage")
    node.image = image
    mat.node_tree.links.new(node.outputs["Color"], nodes["Principled BSDF"].inputs[socket])


def scan(filename, data=False):
    image = bpy.data.images.load(str(TEXTURES / filename))
    if data:
        image.colorspace_settings.name = "Non-Color"
    return image


def empty(name, location, parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = xyz(location)
    return obj


def finish(obj, name, location, mat, parent, edge):
    obj.name = name
    obj.parent = parent
    obj.location = xyz(location)
    obj.data.materials.append(mat)
    if edge:
        bevel = obj.modifiers.new("Machined edges", "BEVEL")
        bevel.width = edge
        bevel.segments = 4
        bevel.harden_normals = True
    return obj


def box(name, location, size, mat, parent=None, edge=0.001, yaw=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1)
    obj = bpy.context.object
    obj.dimensions = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    # Keep the scan's grain along the length of the stock, including on the edges.
    for face in obj.data.polygons:
        for index in face.loop_indices:
            x, depth, height = obj.data.vertices[obj.data.loops[index].vertex_index].co
            u = depth if abs(face.normal.x) > 0.5 else x
            v = depth if abs(face.normal.z) > 0.5 else height
            obj.data.uv_layers.active.data[index].uv = (0.5 + u / 2.7, 0.5 + v / 1.5)
    obj.rotation_euler.z = yaw
    return finish(obj, name, location, mat, parent, edge)


def turning(name, start, end, radius, mat, parent=None, sides=64):
    axis = Vector(xyz(end)) - Vector(xyz(start))
    middle = tuple((a + b) / 2 for a, b in zip(start, end))
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=axis.length)
    obj = bpy.context.object
    obj.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    return finish(obj, name, middle, mat, parent, min(radius / 6, 0.001))


def mesh(name, vertices, faces, mat, parent=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata([xyz(vertex) for vertex in vertices], [], faces)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    data.materials.append(mat)
    return obj


def wire(name, points, radius, mat, parent):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 3
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for point, position in zip(spline.points, points):
        point.co = (*xyz(position), 1)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    curve.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")


brass = material("Lacquered brass", (0.59, 0.41, 0.19), 0.29, 0.82)
iron = material("Black japanned cast iron", (0.032, 0.037, 0.038), 0.38, 0.60)
silver = material("Satin silvered scale", (0.61, 0.59, 0.53), 0.34, 0.71)
glass = material("Clear plate glass", (0.78, 0.87, 0.82), 0.15, 0.0, 0.14)
wood = material("Dark mahogany", (0.13, 0.06, 0.03), 0.48)
map_image(wood, scan("dark_wood_color.jpg"), "Base Color")
map_image(wood, scan("dark_wood_roughness.jpg", data=True), "Roughness")
black = material("Blackened engraving", (0.031, 0.027, 0.020), 0.80)
enamel = material("Green vitreous enamel", (0.024, 0.096, 0.058), 0.28, 0.24)
cream = material("Ivory shade lining", (0.70, 0.61, 0.43), 0.35)
wax = material("Crimson sealing wax", (0.27, 0.019, 0.024), 0.34)
paper = material("Cream laid rag paper", (0.81, 0.73, 0.55), 0.88)

# Give the scanned paper the closely spaced laid lines and wider chain lines.
fiber = scan("paper_color.jpg")
width, height = fiber.size
pixels = np.empty(width * height * 4, dtype=np.float32)
fiber.pixels.foreach_get(pixels)
pixels = pixels.reshape(height, width, 4)
laid = (0.975 + 0.025 * np.cos(np.arange(height) * math.tau / 6))[:, None]
chain = (0.993 + 0.007 * np.cos(np.arange(width) * math.tau / 100))[None, :]
pixels[:, :, :3] *= (laid * chain)[:, :, None] * np.array([1.0, 0.94, 0.81])
laid_paper = bpy.data.images.new("Laid paper", width=width, height=height, alpha=False)
laid_paper.pixels.foreach_set(pixels.ravel())
laid_paper.pack()
map_image(paper, laid_paper, "Base Color")

box("Desk", (0, -0.047, 0), (2.8, 0.094, 1.35), wood, edge=0.008)
box("Panelled wall", (0, 0.50, -0.67), (3.0, 1.2, 0.06), wood, edge=0.004)
box("Dado rail", (0, 0.25, -0.625), (2.8, 0.067, 0.033), wood, edge=0.004)
for x in (-1.03, -0.51, 0.0, 0.51, 1.03):
    box("Wall stile", (x, 0.79, -0.63), (0.054, 1.00, 0.026), wood)

stand = empty("Apparatus", (-0.33, 0, 0.02))
box("Mahogany plinth", (0, 0.042, 0), (0.91, 0.068, 0.46), wood, stand, 0.007)
box("Plinth cap", (0, 0.080, 0), (0.88, 0.018, 0.428), wood, stand, 0.004)
for x in (-0.37, 0.37):
    for z in (-0.165, 0.165):
        turning("Japanned foot", (x, 0.002, z), (x, 0.019, z), 0.035, iron, stand)
    turning("Post socket", (x, 0.089, -0.081), (x, 0.137, -0.081), 0.029, iron, stand)
    turning("Brass guide rod", (x, 0.123, -0.081), (x, 0.751, -0.081), 0.010, brass, stand)
    turning("Cap nut", (x, 0.735, -0.081), (x, 0.763, -0.081), 0.018, brass, stand, sides=12)
box("Cast crosshead", (0, 0.735, -0.081), (0.784, 0.025, 0.039), iron, stand, 0.003)
box("Title plate", (0.075, 0.052, 0.232), (0.52, 0.052, 0.007), brass, stand)
for x in (-0.171, 0.321):
    turning("Title screw", (x, 0.053, 0.235), (x, 0.053, 0.239), 0.006, iron, stand)
    box("Screw slot", (x, 0.053, 0.240), (0.007, 0.001, 0.0008), silver, stand, 0)

lever = empty("Lever", (-0.345, 0.114, 0.163), stand)
box("Release pedestal", (-0.345, 0.099, 0.163), (0.072, 0.020, 0.053), iron, stand)
turning("Fulcrum", (0, 0, -0.024), (0, 0, 0.026), 0.017, iron, lever)
turning("Release arm", (0, 0, 0), (0.107, 0.088, 0), 0.008, brass, lever)
turning("Lever grip", (0.107, 0.088, -0.014), (0.107, 0.088, 0.038), 0.016, brass, lever)
for index in range(13):
    z = -0.010 + 0.0035 * index
    turning("Grip turning", (0.107, 0.088, z), (0.107, 0.088, z + 0.001), 0.0165, brass, lever)
wire("Release torsion spring", [
    (0.022 * math.cos(i * math.tau / 24), 0.022 * math.sin(i * math.tau / 24), -0.018 + 0.036 * i / 144)
    for i in range(145)
], 0.0025, brass, lever)

cabin = empty("Cabin", (0, 0.151, 0), stand)
for y in (0, 0.348):
    box("Cabin rail", (0, y, 0.012), (0.666, 0.021, 0.263), brass, cabin, 0.002)
    box("Japanned panel", (0, y + 0.011, 0.012), (0.633, 0.005, 0.231), iron, cabin)
for x in (-0.320, 0.320):
    for z in (-0.112, 0.136):
        box("Glazing bead", (x, 0.174, z), (0.016, 0.348, 0.015), brass, cabin)
    box("End glazing", (x, 0.176, 0.012), (0.003, 0.329, 0.243), glass, cabin)
for z in (-0.112, 0.136):
    box("Long glazing", (0, 0.174, z), (0.633, 0.328, 0.003), glass, cabin)
for x in (-0.37, 0.37):
    box("Carriage shoe", (x * 0.942, 0.307, -0.081), (0.061, 0.045, 0.046), iron, cabin, 0.002)
    turning("Sliding brass bushing", (x, 0.273, -0.081), (x, 0.341, -0.081), 0.020, brass, cabin)
    for y in (0.277, 0.331):
        turning("Bushing shoulder", (x, y, -0.081), (x, y + 0.006, -0.081), 0.021, brass, cabin)
box("Suspension yoke", (0, 0.361, -0.081), (0.63, 0.021, 0.032), iron, cabin)
turning("Collar on suspension rod", (0, 0.36, -0.081), (0, 0.411, -0.081), 0.010, brass, cabin)
turning("Suspension draw rod", (0, 0.510, -0.081), (0, 0.746, -0.081), 0.006, brass, stand)

turning("Lantern body", (-0.327, 0.19, 0.025), (-0.304, 0.19, 0.025), 0.034, iron, cabin)
turning("Lantern lens hood", (-0.311, 0.19, 0.025), (-0.295, 0.19, 0.025), 0.023, brass, cabin)
turning("Pinhole diaphragm", (-0.297, 0.19, 0.025), (-0.295, 0.19, 0.025), 0.015, black, cabin)
for y in (0.215, 0.224, 0.233):
    turning("Lantern chimney ring", (-0.313, y, 0.025), (-0.313, y + 0.006, 0.025),
            0.012 + (y - 0.215) / 5, brass, cabin, sides=32)

def scale_point(u, y, offset):
    return (0.300 + (u - offset) / math.sqrt(2), y, 0.025 + (u + offset) / math.sqrt(2))


box("Silver index plate", scale_point(0.018, 0.133, -0.003), (0.093, 0.176, 0.006),
    silver, cabin, 0.001, yaw=-math.pi / 4)
for index in range(10):
    y = 0.205 - index * 0.015
    length = 0.028 if index % 2 else 0.014
    box("Filled scale cut", scale_point(length / 2, y, 0.0003), (length, 0.0014, 0.0005),
        black, cabin, 0, yaw=-math.pi / 4)
for y in (0.055, 0.211):
    x, _, z = scale_point(0.055, y, 0.0005)
    turning("Scale pin", (x + 0.003, y, z - 0.003), (x, y, z), 0.003, iron, cabin)

lamp = empty("Enamel desk lamp", (-0.82, 0.0, -0.28))
turning("Lamp cast base", (0, 0, 0), (0, 0.025, 0), 0.097, iron, lamp)
turning("Lamp brass foot", (0, 0.025, 0), (0, 0.050, 0), 0.052, brass, lamp)
turning("Lamp stem", (0, 0.045, 0), (0, 0.572, 0), 0.012, brass, lamp)
turning("Lamp neck", (0, 0.52, 0), (0, 0.622, 0), 0.018, brass, lamp)
profile = [(0.022, 0.620), (0.045, 0.617), (0.081, 0.602), (0.109, 0.576),
           (0.127, 0.549), (0.134, 0.531), (0.132, 0.527), (0.127, 0.531),
           (0.122, 0.549), (0.105, 0.574), (0.078, 0.598), (0.044, 0.613), (0.022, 0.616)]
shade = mesh("Spun enamel dome", [
    (r * math.cos(i * math.tau / 96), y, r * math.sin(i * math.tau / 96))
    for r, y in profile for i in range(96)
], [
    (j * 96 + i, j * 96 + (i + 1) % 96, (j + 1) * 96 + (i + 1) % 96, (j + 1) * 96 + i)
    for j in range(len(profile) - 1) for i in range(96)
], enamel, lamp)
shade.data.materials.append(cream)
for face in shade.data.polygons:
    face.use_smooth = True
    face.material_index = int(face.index // 96 >= 6)
wire("Lamp rolled rim", [(0.132 * math.cos(i * math.tau / 96), 0.529,
                         0.132 * math.sin(i * math.tau / 96)) for i in range(97)], 0.0016, brass, lamp)

letter = empty("Letter", (0.533, 0.000, 0.060))
letter.rotation_euler.z = -0.09
fold = empty("Fold", (0, 0.009, -0.119), letter)


def leaf(name, start, parent):
    rows, columns = 24, 32
    vertices = []
    for row in range(rows + 1):
        v = row / rows
        for column in range(columns + 1):
            u = column / columns
            width = 0.453 - 0.002 * math.cos(v * math.tau * 2.0)
            crease = 0.0019 * math.exp(-abs(u - 0.65) * 65)
            vertices.append(((u - 0.5) * width, crease + 0.0007 * math.sin(u * 11 + v * 14),
                             start + 0.238 * v + 0.0008 * math.sin(u * 17)))
    stride = columns + 1
    faces = [(j, j + stride, j + stride + 1, j + 1)
             for row in range(rows) for j in range(row * stride, row * stride + columns)]
    obj = mesh(name, vertices, faces, paper, parent)
    uv = obj.data.uv_layers.new()
    for corner in obj.data.loops:
        row, column = divmod(corner.vertex_index, stride)
        uv.data[corner.index].uv = (column / columns, row / rows)
    obj.modifiers.new("Paper thickness", "SOLIDIFY").thickness = 0.0015


leaf("Lower leaf", -0.119, letter)
leaf("Turned leaf", 0, fold)

seam = [(0, -0.030), (-0.005, -0.014), (0.004, -0.004), (-0.003, 0.006),
        (0.003, 0.017), (0, 0.030)]
for side in (1, -1):
    name = "WaxRight" if side == 1 else "WaxLeft"
    half = empty(name, (side * 0.014, 0.013, 0.108), letter)
    angles = [-math.pi / 2 + math.pi * i / 24 for i in range(1, 24)]
    outline = [(side * 0.031 * math.cos(a) * (1.0 + 0.035 * math.cos(11 * a)),
                0.030 * math.sin(a)) for a in angles] + list(reversed(seam))
    points = [(x - side * 0.014, y, z) for y in (0, 0.0042) for x, z in outline]
    count = len(outline)
    faces = [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)]
    faces += [tuple(range(count - 1, -1, -1)), tuple(range(count, 2 * count))]
    if side == 1:
        faces = [tuple(reversed(face)) for face in faces]
    piece = mesh("Wax fracture half", points, faces, wax, half)
    bevel = piece.modifiers.new("Pressed wax lip", "BEVEL")
    bevel.width = 0.0008
    bevel.segments = 4
    for radius in (0.022, 0.025):
        wire("Seal impression rim", [
            (side * (radius * math.cos(a) - 0.014), 0.0042, radius * math.sin(a))
            for a in angles
        ], 0.00065, wax, half)

output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_apply=True)
