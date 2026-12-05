"""Build the settings instrument. Pass the destination .glb after --."""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

PI = math.pi
SOURCE = Path(__file__).resolve().parent

# Original single-line engraving paths. Coordinates run from 0 to 9, bottom to top.
GLYPHS = {
    "A": "00 29 49 60 / 14 54", "B": "00 09 49 68 66 45 05 / 45 64 62 40 00",
    "C": "68 49 29 07 02 20 40 61", "D": "00 09 39 67 62 30 00",
    "E": "69 09 00 60 / 05 55", "F": "00 09 69 / 05 55",
    "G": "68 49 29 07 02 20 60 64 34", "I": "09 69 / 39 30 / 00 60",
    "J": "69 39 32 20 10 01", "K": "00 09 / 04 69 / 25 60",
    "L": "09 00 60", "M": "00 09 34 69 60", "N": "00 09 60 69",
    "O": "20 02 07 29 49 67 62 40 20", "P": "00 09 49 68 66 45 05",
    "R": "00 09 49 68 66 45 05 / 35 60", "S": "68 49 19 07 06 15 55 64 62 40 10 01",
    "T": "09 69 / 39 30", "U": "09 02 20 40 62 69",
    "X": "09 60 / 00 69", "Y": "09 35 69 / 35 30",
    "0": "20 02 07 29 49 67 62 40 20", "1": "17 39 30 / 10 50",
    "2": "07 29 49 68 66 00 60", "3": "08 29 49 68 67 45 25 / 45 63 62 40 10 01",
    "4": "49 04 64 / 49 40", "5": "69 19 05 45 64 62 40 10 01",
    "6": "58 39 18 06 02 20 40 62 64 45 15 04", "7": "09 69 20",
    "8": "20 02 03 25 45 67 68 49 29 08 07 25 45 63 62 40 20",
    "9": "11 30 51 63 67 49 29 07 05 24 54 65",
    ".": "20 30", "×": "13 57 / 17 53", " ": "",
    "日": "20 29 79 70 20 / 25 75",
    "本": "39 30 / 07 87 / 36 22 01 / 36 52 81 / 13 63",
    "語": "09 39 / 08 38 / 06 36 / 05 35 / 00 03 33 30 00 / 49 99 / 68 56 / 47 87 85 / 45 95 / 50 53 93 90 50",
    "繁": "18 29 / 18 48 / 07 47 35 15 27 / 06 46 / 69 58 / 58 98 / 68 75 95 / 88 75 55 / 45 24 54 13 73 / 62 83 / 43 40 / 22 01 / 72 91",
    "中": "49 40 / 13 17 77 73 13",
    "한": "29 17 / 07 57 / 16 46 55 54 43 13 04 05 16 / 79 72 / 76 96 / 21 20 80",
    "국": "19 79 77 / 06 96 / 46 44 / 14 74 70",
    "어": "27 08 06 04 23 43 54 56 58 47 27 / 55 75 / 79 70",
}


def material(name, color, metallic, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    mat.diffuse_color = (*color, 1)
    return mat


def group(name, position, parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = position
    return obj


def mesh(name, origin, vertices, faces, mat, parent):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.materials.append(mat)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = origin
    return obj


def box(name, at, size, mat, parent, bevel=0.0015):
    bpy.ops.mesh.primitive_cube_add(size=1)
    obj = bpy.context.object
    obj.name = name
    obj.parent = parent
    obj.location = at
    for vertex in obj.data.vertices:
        vertex.co = Vector(a * b for a, b in zip(vertex.co, size))
    if mat == wood:
        uv = obj.data.uv_layers.active.data
        for face in obj.data.polygons:
            normal_axis = max(range(3), key=lambda axis: abs(face.normal[axis]))
            u, v = sorted((axis for axis in range(3) if axis != normal_axis),
                          key=lambda axis: -size[axis])
            for loop in face.loop_indices:
                co = obj.data.vertices[obj.data.loops[loop].vertex_index].co
                uv[loop].uv = (0.5 + (co[u] + at[u]) / 0.85, 0.5 + (co[v] + at[v]) / 0.85)
    obj.data.materials.append(mat)
    edge = obj.modifiers.new("Machined edges", "BEVEL")
    edge.width = bevel
    edge.segments = 3
    normals = obj.modifiers.new("Planar normals", "WEIGHTED_NORMAL")
    normals.keep_sharp = True
    return obj


def turned(name, at, rings, mat, parent, *, collar=False, sweep=PI * 2, knurl=False):
    segments = 120 if knurl else 96
    full = sweep == PI * 2
    stride = segments if full else segments + 1
    vertices = []
    for ring, (radius, height) in enumerate(rings):
        for tooth in range(stride):
            angle = PI / 2 - sweep / 2 + sweep * tooth / segments
            r = radius
            if knurl and 3 <= ring <= 7 and (tooth + ring) % 2:
                r -= 0.0011
            vertices.append((r * math.cos(angle), r * math.sin(angle), height))
    faces = []
    for ring in range(len(rings) if collar else len(rings) - 1):
        lower = ring * stride
        upper = ((ring + 1) % len(rings)) * stride
        for i in range(segments):
            j = (i + 1) % stride
            a, b, c, d = lower + i, lower + j, upper + j, upper + i
            if knurl and 2 <= ring <= 7:
                faces.extend(((a, b, c), (a, c, d)) if (i + ring) % 2 else ((a, b, d), (b, c, d)))
            else:
                faces.append((a, b, c, d))
    if not collar:
        faces.extend((tuple(reversed(range(stride))),
                      tuple(range(len(vertices) - stride, len(vertices)))))
    if not full:
        faces.append(tuple(reversed(range(0, len(vertices), stride))))
        faces.append(tuple(range(stride - 1, len(vertices), stride)))
    obj = mesh(name, at, vertices, faces, mat, parent)
    for face in obj.data.polygons:
        face.use_smooth = not knurl and len(face.vertices) == 4 and full
    return obj


def collar(name, at, inner, outer, mat, parent, sweep=PI * 2):
    return turned(name, at, [(inner, 0), (outer - .001, 0), (outer, .001),
                             (outer - .001, .003), (inner + .001, .003), (inner, .002)],
                  mat, parent, collar=True, sweep=sweep)


def incisions(name, origin, segments, width, mat, parent):
    vertices, faces = [], []
    for start, end in segments:
        a, b = Vector(start), Vector(end)
        tangent = (b - a).normalized()
        edge = Vector((-tangent.y, tangent.x)) * width / 2
        a -= tangent * width / 2
        b += tangent * width / 2
        corner = len(vertices)
        vertices.extend((*pos, 0) for pos in (a - edge, b - edge, b + edge, a + edge))
        faces.append(tuple(range(corner, corner + 4)))
    mesh(name, origin, vertices, faces, mat, parent)


def engrave(text, at, height, mat, parent):
    widths = [10 if ord(char) > 255 and char != "×" else 7 for char in text]
    unit = height / 9
    offset = -sum(widths) / 2
    segments = []
    for char, width in zip(text, widths):
        for path in GLYPHS[char].split("/"):
            points = [((int(p[0]) + offset) * unit, (int(p[1]) - 4.5) * unit) for p in path.split()]
            segments.extend(zip(points, points[1:]))
        offset += width
    incisions(text, at, segments, height * .09, mat, parent)


def screw(x, y, z, parent):
    turned("Blued slotted screw", (x, y, z), [(.003, 0), (.004, .001), (.0035, .002)],
           steel, parent)
    incisions("Screw slot", (x, y, z + .0021), [((-.0025, 0), (.0025, 0))], .0007, ink, parent)


def plate(name, x, y, depth, label_y):
    box(name + " escutcheon", (x, y, .074), (.183, depth, .008), brass, None)
    for dx in [-.085, .085]:
        for dy in [-depth / 2 + .009, depth / 2 - .009]:
            screw(x + dx, y + dy, .078, None)
    engrave(name.upper(), (x, label_y, .0781), .009, ink, None)


def volume(name, x):
    y = .088
    plate(name, x, .097, .221, .191)
    collar(name + "Rim", (x, y, .078), .033, .041, brass, None)
    collar("Silvered 270 degree scale", (x, y, .078), .044, .079, silver, None, math.radians(276))
    ticks = []
    for tick in range(11):
        angle = math.radians(135 - 27 * tick)
        dx, dy = -math.sin(angle), math.cos(angle)
        ticks.append(((dx * .046, dy * .046), (dx * .054, dy * .054)))
        engrave(str(tick), (x + dx * .066, y + dy * .066, .0811), .010, ink, None)
    incisions("Cut graduations", (x, y, .0811), ticks, .001, ink, None)
    shaft = group(name, (x, y, .081))
    turned("Diamond knurl", (0, 0, 0),
           [(.022, 0), (.029, .002), (.033, .005), (.033, .007), (.033, .009),
            (.033, .011), (.033, .013), (.033, .015), (.033, .018), (.030, .021),
            (.027, .022)], brass, shaft, knurl=True)
    incisions("Silvered index", (0, 0, .0221), [((0, .014), (0, .026))], .002, silver, shaft)


def language_selector():
    x, y = -.205, -.139
    plate("Language", x, y, .151, -.078)
    collar("LanguageRim", (x, y, .078), .021, .028, brass, None)
    for dx, dy, short, native in [
        (-.052, .032, "EN", ""), (.052, .032, "JA", "日本語"),
        (.052, -.039, "繁中", ""), (-.052, -.039, "KO", "한국어"),
    ]:
        engrave(short, (x + dx, y + dy, .0781), .009, ink, None)
        if native:
            engrave(native, (x + dx, y + dy - .012, .0781), .0075, ink, None)
    shaft = group("Language", (x, y, .080))
    turned("Selector spindle", (0, 0, 0), [(.019, 0), (.023, .004), (.022, .011), (.019, .013)],
           brass, shaft)
    box("Selector thumb grip", (0, .005, .017), (.011, .033, .012), brass, shaft)
    incisions("Selector index", (0, 0, .0231), [((0, .013), (0, .020))], .0018, silver, shaft)


def switches():
    y = -.139
    for name, caption, x in [("ReducedMotion", "Reduced Motion", 0), ("TextScale", "Caption Scale", .205)]:
        plate(caption, x, y, .151, -.078)
        collar(name + "Rim", (x, y, .078), .012, .023, brass, None)
        turned("Pivot bearing", (x, y, .080), [(.016, 0), (.016, .005), (.013, .010)], steel, None)
        lever = group(name, (x, y, .087))
        turned("Lever stem", (0, 0, 0), [(.005, 0), (.005, .039), (.003, .043)], brass, lever)
        if x == 0:
            box("Toggle grip", (0, 0, .041), (.013, .011, .013), brass, lever, .003)
            for dx, text in [(-.046, "OFF"), (.046, "ON")]:
                engrave(text, (x + dx, y - .020, .0781), .0085, ink, None)
        else:
            box("Captions lever grip", (0, 0, .047), (.018, .015, .015), brass, lever, .003)
            for dx, text in [(-.048, "1.0×"), (0, "1.1×"), (.048, "1.2×")]:
                engrave(text, (x + dx, y - .031, .0781), .0085, ink, None)


def cabinet():
    box("Mahogany base", (0, 0, .018), (.680, .460, .034), wood, None, .004)
    box("Velvet bed", (0, 0, .052), (.640, .420, .044), velvet, None, .003)
    for side in [-1, 1]:
        box("Long mahogany rail", (0, side * .222, .059), (.680, .024, .076), wood, None, .003)
        box("Short mahogany rail", (side * .328, 0, .059), (.024, .420, .076), wood, None, .003)
    lid = group("Hinged lid", (0, .230, .096))
    lid.rotation_euler.x = math.radians(68)
    box("Mahogany lid", (0, .228, -.013), (.680, .456, .026), wood, lid, .004)
    box("Lid velvet lining", (0, .227, .003), (.642, .414, .010), velvet, lid, .004)
    for x in [-.227, .227]:
        hinge = turned("Brass hinge pin", (x, .232, .099),
                       [(.005, -.028), (.007, -.026), (.007, .026), (.005, .028)], brass, None)
        hinge.rotation_euler.y = PI / 2
        box("Brass hinge leaf", (x, .208, .094), (.049, .035, .007), brass, None)
        box("Lid hinge leaf", (x, .020, .009), (.049, .037, .005), brass, lid)
        for dx in [-.017, .017]:
            screw(x + dx, .211, .098, None)
            screw(x + dx, .024, .012, lid)
    box("Clasp escutcheon", (0, -.236, .057), (.065, .006, .042), brass, None, .003)
    box("Spring catch", (0, -.242, .061), (.030, .011, .024), brass, None, .003)
    box("Catch recess", (0, -.249, .060), (.014, .003, .006), ink, None)


bpy.ops.wm.read_factory_settings(use_empty=True)
wood = material("Satin dark mahogany", (.080, .031, .018), 0, .43)
wood_shader = wood.node_tree.nodes.get("Principled BSDF")
for map_name, socket in [("dark_wood_diff_2k.jpg", "Base Color"), ("dark_wood_rough_1k.jpg", "Roughness")]:
    texture = wood.node_tree.nodes.new("ShaderNodeTexImage")
    texture.image = bpy.data.images.load(str(SOURCE / "wood" / map_name))
    if socket == "Roughness":
        texture.image.colorspace_settings.name = "Non-Color"
        wood.node_tree.links.new(texture.outputs["Color"], wood_shader.inputs[socket])
    else:
        wood.node_tree.links.new(texture.outputs["Color"], wood_shader.inputs[socket])
velvet = material("Dark bottle-green velvet", (.025, .040, .032), 0, .94)
brass = material("Lacquered pale brass", (.57, .43, .24), .68, .36)
silver = material("Silvered scale", (.65, .66, .66), .57, .38)
steel = material("Blued steel", (.025, .036, .049), .67, .35)
ink = material("Oxidized engraving fill", (.025, .021, .015), .12, .63)

cabinet()
for volume_name, center in [("Master", -.205), ("Ambience", 0), ("Foley", .205)]:
    volume(volume_name, center)
language_selector()
switches()

destination = sys.argv[sys.argv.index("--") + 1]
bpy.ops.export_scene.gltf(filepath=destination, export_format="GLB", export_apply=True)
