"""Build the Madeira GLBs and two original whistle recordings in place."""

import math
from pathlib import Path
import random
import struct
import wave

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[4]
OUT = ROOT / "v3/acts/madeira_harbor/assets"
SCAN = ROOT / "slice3d/assets/wood"

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)


def material(name, color, roughness=0.5, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    return mat


def timber():
    mat = material("Weathered timber · scanned grain", (0.28, 0.20, 0.13))
    tree = mat.node_tree
    shader = tree.nodes.get("Principled BSDF")
    for suffix, socket in [("diff", "Base Color"), ("rough", "Roughness"), ("nor_gl", "Normal")]:
        image = tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(str(SCAN / f"wood_table_large_{suffix}_2k.jpg"))
        if suffix != "diff":
            image.image.colorspace_settings.name = "Non-Color"
        if suffix == "nor_gl":
            normal = tree.nodes.new("ShaderNodeNormalMap")
            normal.inputs["Strength"].default_value = 0.55
            tree.links.new(image.outputs["Color"], normal.inputs["Color"])
            tree.links.new(normal.outputs["Normal"], shader.inputs[socket])
        else:
            tree.links.new(image.outputs["Color"], shader.inputs[socket])
    return mat


wood = timber()
brass = material("Lacquered brass", (0.35, 0.24, 0.092), 0.31, 0.77)
screws = material("Japanned iron", (0.034, 0.036, 0.042), 0.46, 0.64)
steel = material("Blued steel", (0.075, 0.092, 0.12), 0.35, 0.77)
silver = material("Silvered scale", (0.47, 0.47, 0.41), 0.37, 0.62)
paper = material("Chart stock", (0.60, 0.52, 0.36), 0.87)
land = material("Stipple tint", (0.44, 0.40, 0.28), 0.85)
ink = material("Engraved chart lines", (0.064, 0.085, 0.079), 0.77)
grid = material("Graticule", (0.34, 0.33, 0.26), 0.81)
track = material("Umbra boundaries", (0.23, 0.063, 0.040), 0.73)
nameplate = material("Pale crate ticket", (0.53, 0.44, 0.30), 0.82)
glass = material("Clear storm glass", (0.76, 0.79, 0.76), 0.16)
glass.surface_render_method = "BLENDED"
glass.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value = 0.19
flame = material("Lantern wick flame", (0.82, 0.37, 0.085), 0.35)
flame.node_tree.nodes.get("Principled BSDF").inputs["Emission Color"].default_value = (1.0, 0.43, 0.12, 1)
flame.node_tree.nodes.get("Principled BSDF").inputs["Emission Strength"].default_value = 1.8


def bevel(obj, amount):
    if amount:
        modifier = obj.modifiers.new("Eased edge", "BEVEL")
        modifier.width = amount
        modifier.segments = 4
        modifier.harden_normals = True
        obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")


def box(name, at, size, mat, edge=0.002, grain=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if mat == wood:
        axes = sorted(range(3), key=lambda axis: size[axis], reverse=True)
        uv = obj.data.uv_layers.active.data
        for face in obj.data.polygons:
            normal_axis = max(range(3), key=lambda axis: abs(face.normal[axis]))
            u_axis, v_axis = (axis for axis in axes if axis != normal_axis)
            for loop in face.loop_indices:
                point = obj.data.vertices[obj.data.loops[loop].vertex_index].co
                uv[loop].uv = (grain + point[u_axis] * 0.65, grain * 0.61 + point[v_axis] * 0.74)
    bevel(obj, edge)
    return obj


def mesh(name, vertices, faces, mat):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(mat)
    return obj


def lathe(name, x, y, profile, mat):
    segments = 64
    vertices = [
        (x + radius * math.cos(i * math.tau / segments),
         y + radius * math.sin(i * math.tau / segments), height)
        for height, radius in profile for i in range(segments)
    ]
    faces = [
        (row * segments + i, row * segments + (i + 1) % segments,
         (row + 1) * segments + (i + 1) % segments, (row + 1) * segments + i)
        for row in range(len(profile) - 1) for i in range(segments)
    ]
    faces.extend([tuple(reversed(range(segments))), tuple(range(len(vertices) - segments, len(vertices)))])
    obj = mesh(name, vertices, faces, mat)
    for face in list(obj.data.polygons)[:-2]:
        face.use_smooth = True
    return obj


def rod(name, start, end, radius, mat):
    axis = Vector(end) - Vector(start)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=radius, depth=axis.length,
                                       location=Vector(start) + axis * 0.5)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(mat)
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    bevel(obj, radius * 0.22)
    return obj


def strip(name, a, b, width, depth, mat):
    axis = Vector(b) - Vector(a)
    obj = box(name, (Vector(a) + Vector(b)) * 0.5, (axis.length, width, depth), mat, depth * 0.25)
    obj.rotation_euler.z = math.atan2(axis.y, axis.x)
    return obj


def stencil(text, at, size):
    # Original ticket capitals on a 4 × 6 plotter grid. Breaks separate pen strokes.
    letters = {
        "A": "00 26 40 / 13 33", "B": "00 06 36 45 44 33 03 / 33 42 41 30 00",
        "C": "45 36 16 05 01 10 30 41", "D": "00 06 26 45 41 20 00",
        "E": "46 06 00 40 / 03 33", "F": "00 06 46 / 03 33",
        "I": "06 46 / 26 20 / 00 40", "Í": "06 46 / 26 20 / 00 40 / 27 38",
        "L": "06 00 40", "N": "00 06 40 46", "O": "16 36 45 41 30 10 01 05 16",
        "P": "00 06 36 45 44 33 03", "R": "00 06 36 45 44 33 03 / 23 40",
        "S": "45 36 16 05 04 13 33 42 41 30 10 01",
        "X": "00 46 / 06 40", "1": "14 26 20 / 10 30",
        "3": "06 36 45 44 33 23 / 33 42 41 30 00", "4": "34 04 26 30",
        "&": "40 04 06 26 25 01 10 20 43", "-": "13 33", " ": "",
    }
    vertices, faces = [], []
    for i, character in enumerate(text):
        origin = (i - (len(text) - 1) * 0.5) * size * 0.82 - size * 0.29
        for path in letters[character].split("/"):
            points = [Vector((origin + int(x) * size * 0.145, int(y) * size / 6, 0))
                      for x, y in path.split()]
            for a, b in zip(points, points[1:]):
                side = Vector((a.y - b.y, b.x - a.x, 0)).normalized() * (size * 0.053)
                start = len(vertices)
                vertices.extend((a + side, a - side, b - side, b + side))
                faces.append((start, start + 1, start + 2, start + 3))
    obj = mesh("Printed cargo stencil", vertices, faces, ink)
    obj.location = at
    return obj


def table():
    for i in range(7):
        y = (i - 3) * 0.167
        box("Sawn tabletop board", (0, y, 0.747), (2.31, 0.165, 0.049), wood, 0.004, i * 0.31)
        for x in (-1.045, 1.045):
            lathe("Set nail head", x, y, [(0.771, 0.005), (0.773, 0.004)], screws)
    for x in (-1.01, 1.01):
        for y in (-0.48, 0.48):
            box("Table leg", (x, y, 0.352), (0.105, 0.103, 0.704), wood, 0.006, x + y)
        box("End apron", (x, 0, 0.675), (0.071, 0.95, 0.098), wood, grain=x)
    for y in (-0.48, 0.48):
        box("Long apron", (0, y, 0.675), (2.02, 0.071, 0.098), wood, grain=y)
    box("Stretcher", (0, 0, 0.26), (2.00, 0.08, 0.09), wood, grain=0.73)


def lantern():
    lathe("Brass oil reservoir", 0, 0, [(0, 0.081), (0.006, 0.087), (0.015, 0.087),
                                        (0.027, 0.080), (0.052, 0.066), (0.057, 0.051)], brass)
    lathe("Burner and gallery", 0, 0, [(0.052, 0.035), (0.069, 0.032), (0.076, 0.056),
                                      (0.085, 0.056), (0.089, 0.047)], brass)
    globe = [(0.082 + i * 0.008, 0.044 + 0.017 * math.sin(i * math.pi / 19)) for i in range(20)]
    lathe("Glass globe", 0, 0, globe, glass)
    lathe("Vented chimney cap", 0, 0, [(0.228, 0.047), (0.237, 0.058), (0.245, 0.061),
                                      (0.251, 0.057), (0.264, 0.038), (0.275, 0.029),
                                      (0.283, 0.034), (0.289, 0.029)], brass)
    for i in range(12):
        angle = i * math.tau / 12
        x, y = 0.043 * math.cos(angle), 0.043 * math.sin(angle)
        rod("Chimney vent", (x, y, 0.251), (x * 0.88, y * 0.88, 0.263), 0.0035, screws)
    lathe("Wick and flame", 0, 0, [(0.077, 0.010), (0.086, 0.014), (0.099, 0.010),
                                  (0.120, 0.003), (0.129, 0.001)], flame)
    for side in (-1, 1):
        for heights, radii in [([0.03, 0.087, 0.168, 0.213, 0.245], [0.073, 0.089, 0.086, 0.071, 0.045]),
                               ([0.232, 0.280, 0.311, 0.324], [0.058, 0.079, 0.054, 0.0])]:
            points = [(side * radius, 0, z) for z, radius in zip(heights, radii)]
            for a, b in zip(points, points[1:]):
                rod("Guard or wire bail", a, b, 0.004, brass)
    rod("Wick adjuster stem", (0, -0.054, 0.048), (0, -0.094, 0.048), 0.003, screws)
    rod("Wick adjuster wheel", (0, -0.093, 0.048), (0, -0.101, 0.048), 0.010, brass)


def ruler():
    for y in (-0.031, 0.031):
        box("Lacquered straightedge", (0, y, 0.008), (0.47, 0.036, 0.014), brass, 0.003)
        box("Silvered rule edge", (0, y - 0.015, 0.0145), (0.452, 0.009, 0.001), silver, 0.0003)
        for i in range(45):
            length = 0.007 if i % 5 == 0 else 0.004
            box("Graduation", ((i - 22) * 0.010, y - 0.012, 0.0152), (0.0008, length, 0.0004), ink, 0)
        for x in (-0.178, 0.108):
            lathe("Pivot screw", x + (0.040 if y > 0 else 0), y, [(0.016, 0.009), (0.021, 0.008)], screws)
    for x in (-0.178, 0.108):
        strip("Articulated brass link", (x, -0.031, 0.017), (x + 0.040, 0.031, 0.017), 0.013, 0.006, brass)
    box("Ruler palm grip", (0, -0.033, 0.022), (0.086, 0.018, 0.014), brass, 0.005)


def dividers():
    for side in (-1, 1):
        knee = (side * 0.054, -0.029, 0.021)
        tip = (side * 0.093, -0.109, 0.006)
        strip("Divider leg", (0, 0.091, 0.021), knee, 0.015, 0.015, brass)
        rod("Blued steel point", knee, tip, 0.004, steel)
    lathe("Hinge and centre screw", 0, 0.091, [(0.009, 0.018), (0.034, 0.017), (0.039, 0.008)], brass)
    rod("Adjustment screw", (-0.047, 0.008, 0.025), (0.047, 0.008, 0.025), 0.003, steel)


def crate(title, kit):
    # An open miniature so the sheet-metal ends of its cargo stay in sight.
    box("Crate floor", (0, 0, 0.016), (0.320, 0.272, 0.032), wood, grain=0.84)
    for i in range(3):
        z = 0.042 + i * 0.023
        for y in (-0.127, 0.127):
            box("End board", (0, y, z), (0.320, 0.019, 0.022), wood, 0.0015, i * 0.42 + y)
        for x in (-0.150, 0.150):
            box("Side board", (x, 0, z), (0.019, 0.235, 0.022), wood, 0.0015, i * 0.33 + x)
    for x in (-0.127, 0.127):
        for y in (-0.149, 0.137):
            box("Batten", (x, y, 0.048), (0.024, 0.018, 0.095), wood, grain=0.35 + x)
            for z in (0.023, 0.074):
                rod("Crate nail", (x, y - 0.01, z), (x, y - 0.011, z), 0.003, screws)

    # Tilt the manifest ticket towards the seated player.
    ticket = bpy.data.objects.new("Titled shipping ticket", None)
    bpy.context.collection.objects.link(ticket)
    ticket.location = (0, -0.136, 0.093)
    ticket.rotation_euler.x = math.radians(48)
    objects = [box("Ticket stock", (0, 0, 0), (0.238, 0.059, 0.003), nameplate, 0.001)]
    for text, y, size in [(title, 0.001, 0.019), (kit, -0.021, 0.0145)]:
        objects.append(stencil(text, (0, y, 0.002), size))
    for obj in objects:
        obj.parent = ticket


def canister():
    lathe("Brass dry-plate tin", 0, 0, [(0, 0.024), (0.003, 0.027), (0.009, 0.027), (0.011, 0.025),
                                      (0.046, 0.025), (0.049, 0.027), (0.059, 0.027), (0.062, 0.024)], brass)
    lathe("Set-in tin lid", 0, 0, [(0.061, 0.018), (0.0625, 0.018)], silver)


def tag():
    lathe("Calibration tag", 0, 0, [(0, 0.020), (0.002, 0.023), (0.005, 0.023), (0.007, 0.020)], brass)
    lathe("Silvered tag face", 0, 0, [(0.0068, 0.016), (0.0074, 0.016)], silver)
    rod("Tag lug", (0, 0.019, 0.004), (0, 0.033, 0.004), 0.003, brass)
    for x in (-0.003, 0.003):
        box("Timestamp line", (x, 0, 0.0076), (0.0012, 0.015, 0.0005), ink, 0)


def chart():
    def point(coords, z):
        lon, lat = coords
        return ((lon + 22) * 0.0125, (lat + 4) * 0.0085 + 0.006, z)

    def stroke(name, coordinates, z, width, mat):
        vertices, faces = [], []
        for a, b in zip(coordinates, coordinates[1:]):
            a, b = Vector(point(a, z)), Vector(point(b, z))
            perpendicular = Vector((a.y - b.y, b.x - a.x, 0)).normalized() * (width * 0.5)
            i = len(vertices)
            vertices.extend((a + perpendicular, a - perpendicular, b - perpendicular, b + perpendicular))
            faces.append((i, i + 1, i + 2, i + 3))
        mesh(name, vertices, faces, mat)

    box("Chart paper", (0, 0, 0.002), (1.131, 0.670, 0.004), paper, 0.0017)
    box("Chart backing", (0, 0, -0.002), (1.147, 0.687, 0.005), nameplate, 0.0016)
    americas = [(-62, 12), (-60, 8), (-56, 5), (-52, 4), (-50, 0), (-47, -1), (-44, -2.5),
                (-41, -2.8), (-38.5, -3.7), (-35, -5.5), (-34.8, -8), (-37, -11),
                (-38, -14), (-39, -17), (-40, -20), (-42, -23), (-46, -24), (-49, -27),
                (-51, -30), (-62, -30)]
    africa = [(18, 22), (-16, 22), (-17.5, 15), (-16.5, 12), (-14, 10), (-13, 8.5),
              (-10, 6.5), (-7.5, 4.4), (-4, 5.1), (0, 5.7), (3.3, 6.3), (5, 5.7),
              (7, 4.5), (9.5, 4.0), (9.5, 1.1), (8.7, -0.6), (9.4, -2.5), (12, -6),
              (13, -10), (12, -14), (12.5, -18), (14, -22), (15, -26), (17, -30), (18, -30)]
    for coast in (americas, africa):
        outline = list(reversed(coast)) if coast is americas else coast
        mesh("Coast wash", [point(p, 0.0044) for p in outline], [tuple(range(len(coast)))], land)
        stroke("Coastal engraving", coast, 0.005, 0.0019, ink)
    for lon in range(-60, 19, 10):
        stroke("Meridian", [(lon, -30), (lon, 22)], 0.0054, 0.0006, grid)
    for lat in range(-30, 23, 10):
        stroke("Parallel", [(-62, lat), (18, lat)], 0.0054, 0.0006, grid)
    stroke("Neatline", [(-62, -30), (18, -30), (18, 22), (-62, 22), (-62, -30)], 0.0057, 0.0018, ink)
    # Central-line samples from Espenak's NASA path table, decimal degrees rounded for the working chart.
    umbra = [(-61.0, -13.6), (-50.1, -8.2), (-40.8, -3.75), (-32.4, 0.03), (-25.6, 2.5),
             (-19.3, 4.0), (-13.2, 4.6), (-7.0, 4.5), (-0.31, 3.42), (7.4, 1.7), (15.5, -1.0)]
    for offset in (-1.05, 0, 1.05):
        stroke("Totality track", [(lon, lat + offset) for lon, lat in umbra],
               0.006, 0.0015 if offset else 0.0029, track)
    for lon, lat in [(-40.35, -3.69), (7.40, 1.68)]:
        x, y, _ = point((lon, lat), 0)
        lathe("Observing station", x, y, [(0.006, 0.0068), (0.007, 0.0068)], ink)
        lathe("Station centre", x, y, [(0.007, 0.0032), (0.008, 0.0032)], paper)


def export(name, build):
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    build()
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_apply=True, export_yup=True)


def whistle(name, frequency, duration, seed):
    rate = 22050
    rng = random.Random(seed)
    breath = 0.0
    frames = bytearray()
    for sample in range(int(rate * duration)):
        time = sample / rate
        phase = math.tau * frequency * (time + 0.005 * math.sin(5 * time))
        env = min(1, time / 0.16) * min(1, (duration - time) / 0.38)
        breath = breath * 0.91 + rng.uniform(-0.09, 0.09)
        sound = (math.sin(phase) + 0.53 * math.sin(phase * 1.502) + 0.24 * math.sin(phase * 2.01)) * 0.28
        frames.extend(struct.pack("<h", int(28000 * env * (sound + breath * 0.35))))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as output:
        output.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        output.writeframes(frames)


for name, build in [
    ("chart_table", table), ("storm_lantern", lantern), ("parallel_ruler", ruler),
    ("dividers", dividers), ("sobral_crate", lambda: crate("SOBRAL", "4-IN & 13-IN")),
    ("principe_crate", lambda: crate("PRÍNCIPE", "13-IN OXFORD")),
    ("plate_canister", canister), ("chronometer_tag", tag), ("atlantic_chart", chart),
]:
    export(name, build)
whistle("anselm_whistle", 164, 1.48, 1)
whistle("portugal_whistle", 219, 1.55, 2)
