"""Build the October desk props in metres. Blender +Z exports as Godot +Y."""
import math
import sys
from pathlib import Path

import bpy

OUT = Path(sys.argv[sys.argv.index("--") + 1])
OUT.mkdir(parents=True, exist_ok=True)


def material(name, hex_color, metallic=0, roughness=0.5):
    rgb = [int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    color = tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in rgb)
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return mat


brass = material("Lacquered brass", "B6A06D", 0.72, 0.33)
edge = material("Rubbed brass edges", "C7B688", 0.73, 0.29)
dark = material("Japanned iron", "292B2B", 0.58, 0.4)
steel = material("Silvered vernier", "B3B6AF", 0.68, 0.31)
walnut = material("Dark walnut", "392C23", 0, 0.48)
leather = material("Black grained leather", "34302B", 0, 0.73)
ivory = material("Card face", "CEBD96", 0.17, 0.55)
ink = material("Dark fill", "302720", 0.1, 0.72)
paper = material("Ivory rag paper", "D6C4A4", 0, 0.84)
cloth = material("Cloth paper scan", "D6C4A4", 0, 0.84)
paper_dir = Path(__file__).resolve().parents[4] / "slice3d/assets/ledger"
for file, socket in [("paper001_color.jpg", "Base Color"), ("paper001_roughness.jpg", "Roughness")]:
    texture = cloth.node_tree.nodes.new("ShaderNodeTexImage")
    texture.image = bpy.data.images.load(str(paper_dir / file))
    if socket == "Roughness":
        texture.image.colorspace_settings.name = "Non-Color"
    cloth.node_tree.links.new(texture.outputs["Color"], cloth.node_tree.nodes.get("Principled BSDF").inputs[socket])
manila = material("Greenwich buff stock", "B49B68", 0, 0.82)
wax = material("Oxblood sealing wax", "603031", 0, 0.39)
enamel = material("Deep green enamel", "2A463A", 0.2, 0.24)
opal = material("Opal underside", "D9C8A2", 0, 0.35)


def beveled(obj, mat, width):
    obj.data.materials.append(mat)
    bevel = obj.modifiers.new("Machined edges", "BEVEL")
    bevel.width = width
    bevel.segments = 5
    obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    return obj


def box(name, dims, at, mat, bevel=0.002):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    obj = bpy.context.object
    obj.name = name
    obj.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return beveled(obj, mat, bevel)


def profile(name, outline, at, mat, bevel=0.0006):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(outline, [], [tuple(range(len(outline)))])
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = at
    solid = obj.modifiers.new("Stock thickness", "SOLIDIFY")
    solid.thickness = bevel * 3
    return beveled(obj, mat, bevel)


def turned(name, cross_section, at, mat, horizontal=False):
    sides = 96
    rings = []
    for radius, height in cross_section:
        rings.extend((radius * math.cos(i * math.tau / sides),
                      radius * math.sin(i * math.tau / sides), height) for i in range(sides))
    faces = [tuple(reversed(range(sides)))]
    for row in range(len(cross_section) - 1):
        for i in range(sides):
            current = row * sides
            j = (i + 1) % sides
            faces.append((current + i, current + j, current + j + sides, current + i + sides))
    faces.append(tuple(range(len(rings) - sides, len(rings))))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(rings, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = at
    obj.data.materials.append(mat)
    for poly in mesh.polygons[1:-1]:
        poly.use_smooth = True
    if horizontal:
        obj.rotation_euler.y = math.pi / 2
    return obj


def trace(name, paths, radius, mat):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 3
    curve.use_fill_caps = True
    for path in paths:
        spline = curve.splines.new("POLY")
        spline.points.add(len(path) - 1)
        for point, coord in zip(spline.points, path):
            point.co = (*coord, 1)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def export(name):
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB", export_apply=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


# Original cut lettering. Coordinates are pen strokes on a five-by-seven grid.
GLYPHS = {
    "A": ["00 27 47 60", "14 54"], "B": ["00 07 47 66 65 44 04 44 63 61 40 00"],
    "C": ["66 47 27 06 01 20 40 61"], "E": ["67 07 00 60", "04 44"],
    "I": ["17 57", "37 30", "10 50"], "Í": ["17 57", "37 30", "10 50", "38 49"],
    "L": ["07 00 60"], "M": ["00 07 34 67 60"], "N": ["00 07 60 67"],
    "O": ["27 47 66 61 40 20 01 06 27"], "P": ["00 07 47 66 65 44 04"],
    "R": ["00 07 47 66 65 44 04", "34 60"], "S": ["66 47 27 06 05 24 44 63 61 40 20 01"],
    "U": ["07 01 20 40 61 67"], "Y": ["07 34 67", "34 30"],
    "1": ["16 37 30", "10 50"], "3": ["07 47 66 65 44 24", "44 63 61 40 20 01"],
    "4": ["47 03 63", "47 40"], "6": ["56 37 16 03 01 20 40 61 63 44 24 03"],
    "8": ["24 05 06 27 47 66 65 44 24 03 01 20 40 61 63 44"],
    "9": ["14 04 06 27 47 66 63 50 10", "04 24 44 64"],
    ".": ["30 31"], "″": ["25 37", "55 67"],
}


def engraving(text, y, step, z):
    start = -((len(text) - 1) * 8 + 6) * step / 2
    return [[(start + (index * 8 + int(point[0])) * step,
              y + int(point[1]) * step, z) for point in stroke.split()]
            for index, letter in enumerate(text) for stroke in GLYPHS[letter]]


def card(slug, name, value):
    box("Gilt card stock", (0.202, 0.121, 0.005), (0, 0, 0.0025), brass)
    face = box("Engraved face", (0.195, 0.114, 0.003), (0, 0, 0.005), ivory, 0.001)
    for label, y, size in [(name, 0.013, 0.0027), (value, -0.037, 0.0042)]:
        cutter = trace("Engraving toolpath", engraving(label, y, size, 0.00655), 0.0010, ivory)
        bpy.context.view_layer.objects.active = cutter
        cutter.select_set(True)
        face.select_set(False)
        bpy.ops.object.convert(target="MESH")
        groove = face.modifiers.new("Incised lettering", "BOOLEAN")
        groove.operation = "DIFFERENCE"
        groove.object = cutter
        groove.use_self = True
        bpy.context.view_layer.objects.active = face
        bpy.ops.object.modifier_apply(modifier=groove.name)
        bpy.data.objects.remove(cutter, do_unlink=True)
        trace("Darkened incisions", engraving(label, y, size, 0.00620), 0.00038, ink)
    export(slug)


def easel():
    box("Stepped plinth", (0.786, 0.175, 0.024), (0, 0, 0.012), walnut, 0.004)
    box("Brass foot trim", (0.775, 0.159, 0.005), (0, 0, 0.025), brass)
    board_angle = math.radians(78)
    for name, dims, at, mat in [
        ("Walnut proof board", (0.744, 0.335, 0.020), (0, 0.015, 0.201), walnut),
        ("Gilt plate surround", (0.714, 0.290, 0.007), (0, 0.003, 0.203), brass),
        ("Recessed leather mount", (0.700, 0.277, 0.006), (0, -0.003, 0.204), leather),
    ]:
        box(name, dims, at, mat, 0.003).rotation_euler.x = board_angle
    for x in (-0.350, 0.350):
        box("Stay", (0.013, 0.015, 0.327), (x, 0.063, 0.172), dark).rotation_euler.x = 0.19
        for z in (0.057, 0.308):
            screw = turned("Countersunk mount screw", [(0.006, 0), (0.006, 0.001), (0.005, 0.002)],
                           (x, -0.018 + (z - 0.2) * 0.212, z), edge)
            screw.rotation_euler.x = board_angle
    for x in (-0.235, 0.0, 0.235):
        box("Card rest", (0.220, 0.032, 0.012), (x, -0.025, 0.131), brass, 0.0018)
        for side in (-1, 1):
            box("Corner clip", (0.014, 0.006, 0.023), (x + side * 0.101, -0.041, 0.14), edge, 0.0012)
    export("easel")


def caliper():
    box("Graduated beam", (0.232, 0.019, 0.004), (0, 0, 0.006), steel, 0.0008)
    box("Brass slider", (0.054, 0.033, 0.009), (-0.029, 0, 0.007), brass, 0.0014)
    box("Vernier face", (0.044, 0.012, 0.002), (-0.03, -0.010, 0.012), edge, 0.0005)
    for x in (-0.113, -0.049):
        shape = [(0, -0.006, 0), (0.015, -0.006, 0), (0.008, 0.049, 0), (0.003, 0.065, 0)]
        profile("Measuring jaw", shape, (x, 0, 0.013), brass, 0.0022)
        profile("Inside jaw", [(0, 0, 0), (0.010, 0, 0), (0.005, -0.032, 0)],
                (x, -0.005, 0.012), steel, 0.0016)
    for i in range(38):
        x = -0.106 + i * 0.0058
        length = 0.006 if i % 5 == 0 else 0.003
        box("Rule division", (0.00065, length, 0.00022), (x, 0.009 - length / 2, 0.008), ink, 0.00005)
    for i in range(10):
        box("Vernier division", (0.00055, 0.004, 0.00022), (-0.049 + i * 0.004, -0.013, 0.013), ink, 0.00005)
    turned("Thumb screw", [(0.006, 0), (0.007, 0.001), (0.007, 0.006), (0.005, 0.007)],
           (-0.010, 0.008, 0.012), edge)
    export("caliper")


def pen():
    turned("Black ebonite body", [(0.003, -0.094), (0.008, -0.089), (0.010, -0.071),
                                (0.0105, 0.032), (0.009, 0.063), (0.006, 0.072)],
           (0, 0, 0.011), dark, horizontal=True)
    for x in (-0.074, 0.036):
        turned("Gold barrel band", [(0.0103, -0.0015), (0.0107, 0), (0.0103, 0.0015)],
               (x, 0, 0.011), brass, horizontal=True)
    profile("Split gold nib", [(0.059, -0.006, 0), (0.082, -0.005, 0), (0.106, 0, -0.0015),
                             (0.082, 0.005, 0), (0.059, 0.006, 0)], (0, 0, 0.014), edge)
    trace("Ink in nib slit", [[(0.085, 0, 0.014), (0.104, 0, 0.0127)]], 0.0007, ink)
    export("fountain_pen")


def envelope(name, mat):
    box("Envelope stock", (0.247, 0.161, 0.005), (0, 0, 0.003), mat, 0.0018)
    if name == "dyson_telegram":
        profile("Folded telegram corner", [(-0.12, 0.066, 0), (0, -0.022, 0),
                (0.12, 0.066, 0), (0.12, 0.079, 0), (-0.12, 0.079, 0)], (0, 0, 0.006), ivory)
    export(name)


def letter():
    envelope("kit_envelope", paper)
    profile("Gummed flap", [(-0.119, 0, 0), (-0.095, -0.037, 0), (0, -0.095, 0),
                           (0.095, -0.037, 0), (0.119, 0, 0)], (0, 0, 0), paper)
    turned("Sealing wax", [(0.011, 0), (0.013, 0.001), (0.0115, 0.002), (0.009, 0.0023)],
           (0, -0.086, 0.001), wax)
    export("kit_flap")
    box("Cloth paper half", (0.235, 0.097, 0.0028), (0, -0.049, 0.0014), cloth, 0.0012)
    export("kit_paper")
    turned("Letter knife handle", [(0.003, -0.114), (0.009, -0.110), (0.011, -0.091),
                                   (0.009, -0.043), (0.007, -0.026)],
           (0, 0, 0.012), brass, horizontal=True)
    turned("Handle collar", [(0.008, -0.004), (0.009, 0), (0.007, 0.004)],
           (-0.029, 0, 0.012), edge, horizontal=True)
    profile("Letter knife blade", [(-0.032, -0.006, 0), (0.073, -0.006, 0), (0.115, -0.001, 0),
                                   (0.087, 0.005, 0), (-0.032, 0.006, 0)], (0, 0, 0.011), brass, 0.0013)
    export("letter_opener")


def lamp():
    turned("Weighted brass foot", [(0.099, 0.001), (0.102, 0.004), (0.100, 0.012),
                                   (0.087, 0.020), (0.064, 0.023), (0.029, 0.036), (0.016, 0.047)],
           (0, 0, 0), brass)
    turned("Stem and shade finial", [(0.013, 0.038), (0.013, 0.062), (0.008, 0.067),
                                     (0.008, 0.351), (0.016, 0.357), (0.012, 0.369), (0.006, 0.375)],
           (0, 0, 0), brass)
    turned("Spun enamel dome", [(0.118, 0.284), (0.122, 0.288), (0.121, 0.294),
                                (0.107, 0.316), (0.084, 0.337), (0.047, 0.351),
                                (0.018, 0.357), (0.012, 0.357), (0.019, 0.352),
                                (0.046, 0.347), (0.081, 0.333), (0.104, 0.312), (0.117, 0.286)],
           (0, 0, 0), enamel)
    turned("Opal diffuser", [(0.102, 0.285), (0.109, 0.291), (0.104, 0.297)], (0, 0, 0), opal)
    export("lamp")


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
card("mercury", "MERCURY", "43″")
card("principe", "PRÍNCIPE", "1.61″")
card("sobral", "SOBRAL", "1.98″")
easel()
caliper()
pen()
envelope("dyson_telegram", manila)
letter()
lamp()
