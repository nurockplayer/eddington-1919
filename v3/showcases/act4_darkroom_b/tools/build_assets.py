"""Build the showcase's original geometry and embedded 2048 px PBR maps."""
import math
from pathlib import Path
import random
import struct
import tempfile
import zlib

import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
TAU = math.tau
SIZE = 2048
RNG = random.Random(19190529)
PIXELS = np.random.default_rng(19190529)
CUBE_FACES = [(3, 2, 1, 0), (0, 1, 5, 4), (1, 2, 6, 5),
              (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)]


def png(path, array):
    channels = array.shape[2]
    filtered = array.copy()
    filtered[:, 1:] = array[:, 1:] - array[:, :-1]
    encoder = zlib.compressobj(level=5)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    height, width = array.shape[:2]
    data = b"".join(encoder.compress(b"\x01" + row.tobytes()) for row in filtered) + encoder.flush()
    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2 if channels == 3 else 0, 0, 0, 0))
                     + chunk(b"IDAT", data) + chunk(b"IEND", b""))


def noise(size, columns, rows):
    grid = PIXELS.random((rows, columns), dtype=np.float32) - 0.5
    u = np.arange(size, dtype=np.float32) * (columns / size)
    v = np.arange(size, dtype=np.float32) * (rows / size)
    i, j = u.astype(int), v.astype(int)
    u, v = u - i, v - j
    u, v = (u * u * (3 - 2 * u)).astype(np.float32), (v * v * (3 - 2 * v)).astype(np.float32)
    horizontal = grid[:, i] * (1 - u) + grid[:, (i + 1) % columns] * u
    return horizontal[j] * (1 - v[:, None]) + horizontal[(j + 1) % rows] * v[:, None]


def image_map(folder, name, values, space="sRGB"):
    path = folder / (name + ".png")
    png(path, np.clip(values, 0, 255).astype(np.uint8))
    image = bpy.data.images.load(str(path))
    image.colorspace_settings.name = space
    return image


def surface_maps(folder, name):
    coarse = noise(SIZE, 9, 9)
    if name == "teak":
        fibers = noise(SIZE, 10, 305)
        rings = np.sin(np.arange(SIZE, dtype=np.float32)[:, None] * (TAU * 39 / SIZE)
                       + 5 * noise(SIZE, 4, 23))
        height = 0.42 * coarse + 0.36 * fibers + 0.10 * rings + 0.09 * noise(SIZE, 40, 640)
        dye = (94, 53, 33)
        relief = 5
    else:
        chips = noise(SIZE, 91, 106)
        pores = np.square(np.maximum(0, noise(SIZE, 390, 407))) * 4
        height = coarse * 0.28 + noise(SIZE, 27, 31) * 0.23 + chips * 0.25 - pores * 0.18
        dye = (71, 65, 63)
        relief = 4
    color = np.stack([base + height * scale for base, scale in zip(dye, (106, 91, 78))], axis=-1)
    dx = (np.roll(height, 1, axis=1) - np.roll(height, -1, axis=1)) * relief
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * relief
    length = np.sqrt(1 + dx * dx + dy * dy)
    normal = np.stack((dx / length, dy / length, 1 / length), axis=-1)
    rough = np.zeros((SIZE, SIZE, 3), dtype=np.uint8)
    rough[:, :, 1] = np.clip(201 + height * 66, 157, 238)
    return (image_map(folder, name + "_color", color),
            image_map(folder, name + "_normal", 127.5 * (normal + 1), "Non-Color"),
            image_map(folder, name + "_roughness", rough, "Non-Color"))


def negative_atlas(folder):
    cell = SIZE // 4
    atlas = np.empty((SIZE, SIZE, 3), dtype=np.uint8)
    x = np.linspace(-1, 1, cell, dtype=np.float32)[None, :]
    y = np.linspace(-1, 1, cell, dtype=np.float32)[:, None]
    rim = np.clip((np.maximum(abs(x), abs(y)) - 0.86) / 0.14, 0, 1)
    dust = noise(cell, 245, 226)
    stars = [(-0.53, -0.43), (0.54, -0.33), (-0.62, 0.22), (0.47, 0.48), (-0.14, 0.62)]
    for plate in range(16):
        if plate in (13, 14):
            angle = np.arctan2(y + 0.04, x - 0.05)
            radius = np.hypot(x - 0.05, y + 0.04)
            limb = np.exp(-((radius - 0.235) / 0.023) ** 2)
            rays = np.clip(np.cos(angle * 7 + 1) + 0.55 * np.cos(angle * 17), 0, 2)
            corona = np.exp(-np.maximum(0, radius - 0.235) * (13 - 4 * rays)) * (radius > 0.232)
            field = 15 + 4 * dust + 30 * limb + 30 * corona
            for n, (sx, sy) in enumerate(stars):
                distance = (x - sx - (plate - 13) * 0.025) ** 2 + (y - sy) ** 2
                field += (214 - 15 * n) * np.exp(-distance / 0.00024) + 24 * np.exp(-distance / 0.0017)
            rgb = (field * 0.79 + 4, field * 0.91 + 6, field * 1.05 + 8)
        else:
            cloud = 0.90 * noise(cell, 3, 5) + 0.42 * noise(cell, 8, 13) + 0.18 * noise(cell, 25, 29)
            veil = np.clip(0.41 + cloud - 0.14 * np.cos(5 * y + 3 * x + plate), 0, 1)
            field = 28 + (102 + (plate % 5) * 8) * veil + 5 * dust
            rgb = (field * 1.04 + 14, field * 0.66 + 8, field * 0.43 + 7)
        stain = 1 - 0.62 * rim
        row, col = divmod(plate, 4)
        atlas[row * cell:(row + 1) * cell, col * cell:(col + 1) * cell] = np.clip(
            np.stack([channel * stain for channel in rgb], axis=-1), 0, 255)
    return image_map(folder, "sixteen_exposures", atlas)


def material(name, color, roughness, metallic=0, emission=0, maps=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Emission Color"].default_value = (*color, 1)
    shader.inputs["Emission Strength"].default_value = emission
    if maps:
        inputs = []
        for image in maps:
            texture = nodes.new("ShaderNodeTexImage")
            texture.image = image
            inputs.append(texture.outputs["Color"])
        links.new(inputs[0], shader.inputs["Base Color"])
        if emission:
            links.new(inputs[0], shader.inputs["Emission Color"])
        if len(inputs) == 3:
            normal = nodes.new("ShaderNodeNormalMap")
            links.new(inputs[1], normal.inputs["Color"])
            links.new(normal.outputs["Normal"], shader.inputs["Normal"])
            channels = nodes.new("ShaderNodeSeparateColor")
            links.new(inputs[2], channels.inputs["Color"])
            links.new(channels.outputs["Green"], shader.inputs["Roughness"])
    return mat


def mesh(name, vertices, faces, mat, bevel=0, mapping=None, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if mapping is not None:
        uv = data.uv_layers.new()
        for polygon in data.polygons:
            points = [data.vertices[data.loops[i].vertex_index].co for i in polygon.loop_indices]
            for index, coord in zip(polygon.loop_indices, mapping(polygon, points)):
                uv.data[index].uv = coord
    if smooth:
        for face in data.polygons:
            face.use_smooth = True
    if bevel:
        edge = obj.modifiers.new("Rounded tool edges", "BEVEL")
        edge.width, edge.segments = bevel, 2
        edge.affect = "EDGES"
        edge.harden_normals = True
        obj.modifiers.new("Planar face normals", "WEIGHTED_NORMAL")
    return obj


def projected(long_axis=None):
    u0, v0 = RNG.random(), RNG.random()

    def mapping(face, points):
        normal_axis = max(range(3), key=lambda axis: abs(face.normal[axis]))
        axes = [axis for axis in range(3) if axis != normal_axis]
        if long_axis == axes[1]:
            axes.reverse()
        u, v = axes
        return [(point[u] * 0.57 + u0, point[v] * 0.70 + v0) for point in points]
    return mapping


def cuboid(center, size, split=0):
    x, y, z = center
    a, b, c = (length / 2 for length in size)
    return [(x + sx * a + RNG.uniform(-split, split), y + sy * b + RNG.uniform(-split, split),
             z + sz * c + RNG.uniform(-split, split))
            for sz in (-1, 1) for sx, sy in [(-1, -1), (1, -1), (1, 1), (-1, 1)]]


def box(name, p, size, mat, edge=0.012, textured=False):
    obj = mesh(name, cuboid((0, 0, 0), size), CUBE_FACES, mat, edge,
               projected(max(range(3), key=lambda axis: size[axis])) if textured else None)
    obj.location = p
    return obj


def blocks(name, units, mat, bevel):
    vertices, faces = [], []
    for unit in units:
        faces.extend(tuple(i + len(vertices) for i in face) for face in CUBE_FACES)
        vertices.extend(unit)
    return mesh(name, vertices, faces, mat, bevel, projected())


def lathe(name, p, profile, mat, direction=(0, 0, 1), sides=40):
    vertices, faces = [], []
    for radius, height in profile:
        for n in range(sides):
            angle = n * TAU / sides
            vertices.append((radius * math.cos(angle), radius * math.sin(angle), height))
    faces.append(tuple(range(sides - 1, -1, -1)))
    for row in range(len(profile) - 1):
        a = row * sides
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((a + i, a + j, a + sides + j, a + sides + i))
    faces.append(tuple(range(len(vertices) - sides, len(vertices))))
    obj = mesh(name, vertices, faces, mat, smooth=True)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(direction))
    obj.location = p
    return obj


def rod(name, a, b, radius, mat, sides=16):
    delta = Vector(b) - Vector(a)
    length = delta.length
    return lathe(name, a, [(radius * 0.84, 0), (radius, 0.002),
                           (radius, length - 0.002), (radius * 0.84, length)], mat, delta, sides)


def lettering(name, text, p, size, mat, angle=math.pi / 2):
    data = bpy.data.curves.new(name, "FONT")
    data.body, data.size, data.align_x = text, size, "CENTER"
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = p
    obj.rotation_euler.x = angle
    return obj


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


def export(name):
    bpy.ops.export_scene.gltf(filepath=str(ROOT / "assets" / (name + ".glb")), export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False,
                              export_image_format="AUTO")


def room(stone, wood, iron, copper, ruby):
    # Elliptical barrel vault with irregular voussoirs and a true opening in the end wall.
    def arch(angle, depth, thickness):
        return ((5.42 + thickness) * math.cos(angle), depth,
                2.25 + (3.34 + thickness) * math.sin(angle))

    vault = []
    for bay in range(15):
        y = -6.25 + bay * 0.72
        for slot in range(26):
            a = (slot + 0.014 + (0.17 if bay % 2 else 0.0)) * math.pi / 26
            b = min(math.pi, a + 0.96 * math.pi / 26)
            vault.append([arch(angle, d, r + RNG.uniform(-0.019, 0.019))
                          for r in (0, 0.23) for angle, d in
                          [(b, y), (a, y), (a, y + 0.68), (b, y + 0.68)]])
    blocks("Barrel vault voussoirs", vault, stone, 0.027)

    walls = []
    for side in (-1, 1):
        for row in range(5):
            for slot in range(13):
                walls.append(cuboid((side * 5.52, -5.94 + slot * 0.83 + (row % 2) * 0.39,
                                      0.22 + row * 0.45), (0.36, 0.80, 0.43), 0.033))
    for row in range(13):
        z = 0.214 + row * 0.428
        half = 5.57
        if z > 2.25:
            half *= math.sqrt(max(0.03, 1 - ((z - 2.25) / 3.47) ** 2))
        spans = [(-half, half)]
        if 2.99 < z < 3.90:
            spans = [(-half, 2.86), (4.57, half)]
        for a, b in spans:
            if b <= a:
                continue
            count = max(1, round((b - a) / (0.72 + 0.15 * (row % 2))))
            width = (b - a) / count
            for slot in range(count):
                walls.append(cuboid((a + width * (slot + 0.5), 4.36, z), (width - 0.019, 0.42, 0.408), 0.018))
    blocks("Mortared basalt end and side courses", walls, stone, 0.032)
    box("Vault backing", (0, 4.56, 1.42), (11.0, 0.19, 2.90), stone, 0.025, True)
    paving = [cuboid((-5.14 + col * 0.735, -5.87 + row * 0.66, -0.085),
                       (0.715, 0.64, 0.18), 0.013) for col in range(15) for row in range(16)]
    blocks("Worn flagstones", paving, stone, 0.021)

    for y in (-4.7, -1.91, 0.96, 3.97):
        box("Adzed collar beam", (0, y, 4.33), (8.22, 0.24, 0.24), wood, 0.026, True)
        for side in (-1, 1):
            beam = box("Knee brace", (side * 4.62, y, 3.77), (1.79, 0.19, 0.21), wood, 0.026, True)
            beam.rotation_euler.y = side * 0.73
    for x in (-2.54, 0.0, 2.54):
        z = 2.25 + 3.34 * math.sqrt(1 - (x / 5.42) ** 2) - 0.18
        box("Longitudinal roof timber", (x, -0.92, z), (0.20, 10.45, 0.21), wood, 0.025, True)

    box("Vent sill", (3.71, 4.12, 3.02), (1.86, 0.66, 0.15), stone, 0.032, True)
    box("Vent lintel", (3.71, 4.18, 3.96), (1.83, 0.55, 0.15), stone, 0.027, True)
    for x in (2.87, 4.55):
        box("Vent jamb", (x, 4.17, 3.49), (0.16, 0.55, 1.02), stone, 0.024, True)
    for x in (3.06, 3.32, 3.58, 3.84, 4.10, 4.36):
        rod("Hand-forged storm bar", (x, 4.08, 3.07), (x, 4.08, 3.91), 0.024, iron)
    box("Bar stay", (3.71, 4.07, 3.45), (1.62, 0.05, 0.055), iron, 0.008)

    for row in range(5):
        box("Teak worktop plank", (-0.27, 1.23 + row * 0.30, 1.02), (8.22, 0.294, 0.15),
            wood, 0.024, True)
    for x in (-4.12, -0.33, 3.59):
        for y in (1.22, 2.45):
            box("Drawbored bench leg", (x, y, 0.48), (0.19, 0.19, 1.03), wood, 0.019, True)
        box("Bench stretcher", (x, 1.82, 0.31), (0.16, 1.32, 0.13), wood, 0.014, True)
    for y in (1.23, 2.41):
        box("Apron beam", (-0.27, y, 0.87), (8.02, 0.12, 0.19), wood, 0.015, True)

    x, y, z = -3.71, 1.94, 1.09
    lathe("Safelight reservoir", (x, y, z), [(0.226, 0), (0.25, 0.019), (0.233, 0.079),
          (0.16, 0.11), (0.144, 0.16), (0.20, 0.20), (0.20, 0.23)], copper)
    lathe("Ruby chimney", (x, y, z + 0.215), [(0.16, 0), (0.19, 0.06), (0.185, 0.28),
          (0.139, 0.37), (0.13, 0.39)], ruby)
    for i in range(7):
        a = i * TAU / 7
        rod("Blackened chimney cage", (x + 0.196 * math.cos(a), y + 0.196 * math.sin(a), z + 0.21),
            (x + 0.144 * math.cos(a), y + 0.144 * math.sin(a), z + 0.60), 0.011, iron)
    lathe("Safelight crown", (x, y, z + 0.59), [(0.17, 0), (0.21, 0.038), (0.20, 0.075),
          (0.115, 0.13), (0.07, 0.18), (0.07, 0.20)], copper)

    amber = material("Dark reagent bottle", (0.13, 0.038, 0.008), 0.27, 0.22)
    paper = material("Reagent paper labels", (0.57, 0.43, 0.24), 0.86)
    cork = material("Stopper cork", (0.21, 0.13, 0.074), 0.89)
    for i in range(3):
        x, y = 3.08 + 0.282 * i, 2.31 + 0.11 * (i % 2)
        height = 0.22 + 0.043 * i
        lathe("Amber reagent flask", (x, y, 1.10), [(0.116, 0), (0.126, 0.024), (0.126, height),
              (0.09, height + 0.046), (0.047, height + 0.062), (0.047, height + 0.12)], amber)
        lathe("Paper flask band", (x, y, 1.10), [(0.127, 0.061), (0.127, 0.161)], paper)
        lathe("Cork stopper", (x, y, 1.10 + height + 0.11), [(0.049, 0), (0.055, 0.054)], cork)
    export("cellar")


def rack(wood, brass, iron, cloud, stars):
    center, depth = -1.305, 3.80
    diffuser = material("Warm opal backlight", (1.0, 0.68, 0.38), 0.55, emission=1.55)
    tin = material("Black glass edges", (0.044, 0.027, 0.022), 0.26, 0.34)
    paint = material("Ivory lettering", (0.87, 0.70, 0.44), 0.65, emission=0.30)
    box("Teak lightbox carcass", (center, depth, 2.79), (6.65, 0.36, 2.50), wood, 0.041, True)
    box("Opal glass inside lightbox", (center, 3.597, 2.79), (6.36, 0.045, 2.24), diffuser)
    for z in (1.59, 2.71, 3.80, 4.02):
        box("Slotted teak cross rail", (center, 3.52, z), (6.65, 0.24, 0.15), wood, 0.022, True)
    for x in (center - 3.25, center + 3.25):
        box("Teak stile", (x, 3.51, 2.79), (0.16, 0.27, 2.55), wood, 0.023, True)
    box("Inspection rack nameplate", (center, 3.380, 3.96), (2.05, 0.081, 0.196), iron)
    lettering("Inspection rack title", "R O Ç A   S U N D Y   /   1 9 1 9", (center, 3.338, 3.935), 0.095, paint)

    for i in range(16):
        p = i + 1
        x, z = -4.035 + (i % 8) * 0.78, 3.333 - (i // 8) * 1.10
        box("Glass edge %02d" % p, (x, 3.487, z), (0.684, 0.048, 0.831), tin, 0.008)
        row, col = divmod(i, 4)
        uv = [((col + 0.008) / 4, 1 - (row + 0.992) / 4),
              ((col + 0.992) / 4, 1 - (row + 0.992) / 4),
              ((col + 0.992) / 4, 1 - (row + 0.008) / 4),
              ((col + 0.008) / 4, 1 - (row + 0.008) / 4)]
        negative = mesh("Negative_%02d" % p,
                        [(-0.326, 0, -0.397), (0.326, 0, -0.397),
                         (0.326, 0, 0.397), (-0.326, 0, 0.397)],
                        [(0, 1, 2, 3)], stars if p in (14, 15) else cloud,
                        mapping=lambda _face, _points: uv)
        negative.location = (x, 3.46, z)
        for dx in (-0.23, 0.23):
            box("Brass suspension clip", (x + dx, 3.447, z + 0.407), (0.068, 0.066, 0.10), brass, 0.009)
            box("Lower seat", (x + dx, 3.45, z - 0.404), (0.067, 0.077, 0.043), brass, 0.008)
        lathe("Turned clip fastener", (x - 0.23, 3.405, z + 0.42),
              [(0.021, 0), (0.023, 0.004), (0.022, 0.011), (0.018, 0.015)], brass, (0, -1, 0), 24)
        box("Plate number slip", (x, 3.395, z - 0.478), (0.218, 0.036, 0.104), iron, 0.007)
        lettering("Plate number %02d" % p, "%02d" % p, (x, 3.375, z - 0.510), 0.090, paint)
    export("inspection_rack")


def gear(name, p, radius, width, mat, teeth, direction=(0, 0, 1)):
    count = teeth * 4
    vertices = []
    for z in (0, width):
        for i in range(count):
            a = i * TAU / count
            r = radius if i % 4 in (1, 2) else radius * 0.87
            vertices.append((r * math.cos(a), r * math.sin(a), z))
    faces = [tuple(range(count - 1, -1, -1)), tuple(range(count, count * 2))]
    faces.extend((i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count))
    obj = mesh(name, vertices, faces, mat, 0.0025)
    obj.location = p
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(direction))
    return obj


def comparator(brass, iron, bronze):
    x, y, z = 1.83, 1.72, 1.10
    opal = material("Frosted measuring bed", (0.60, 0.43, 0.25), 0.6, emission=0.30)
    lens = material("Ocular glass", (0.045, 0.085, 0.084), 0.17, 0.55, 0.12)
    box("Comparator cast foot", (x, y, z + 0.074), (1.48, 0.98, 0.144), iron, 0.05)
    box("Beveled bed frame", (x, y, z + 0.208), (1.22, 0.80, 0.12), bronze, 0.025)
    box("Frosted glass bed", (x, y - 0.11, z + 0.278), (0.75, 0.49, 0.029), opal, 0.009)
    for dx in (-0.48, 0.48):
        lathe("Rack and pinion pillar", (x + dx, y + 0.30, z + 0.18),
              [(0.12, 0), (0.12, 0.05), (0.081, 0.075), (0.081, 0.55), (0.106, 0.573),
               (0.106, 0.64), (0.098, 0.655)], brass)
        rod("Bed guide rail", (x + dx, y - 0.40, z + 0.309), (x + dx, y + 0.20, z + 0.309),
            0.019, brass)
    box("Stereo carriage", (x, y + 0.24, z + 0.65), (1.11, 0.26, 0.114), iron, 0.022)
    for dx in (-0.235, 0.235):
        p = (x + dx, y + 0.04, z + 0.59)
        axis = Vector((0, -0.75, 0.66)).normalized()
        lathe("Turned brass ocular", p, [(0.15, 0), (0.163, 0.018), (0.163, 0.052),
              (0.118, 0.064), (0.118, 0.231), (0.14, 0.24), (0.14, 0.311), (0.124, 0.325),
              (0.124, 0.43), (0.148, 0.449), (0.148, 0.498), (0.138, 0.51)], brass, axis, 64)
        gear("Knurled ocular grip", Vector(p) + axis * 0.271, 0.154, 0.048, bronze, 42, axis)
        lathe("Inset eyepiece", Vector(p) + axis * 0.502, [(0.12, 0), (0.114, 0.02),
              (0.095, 0.033)], iron, axis, 64)
        lathe("Convex ocular lens", Vector(p) + axis * 0.526, [(0.084, 0), (0.071, 0.010),
              (0.043, 0.018), (0.008, 0.022)], lens, axis, 56)

    for i in range(23):
        box("Etched stage graduation", (x - 0.49 + i * 0.044, y - 0.361, z + 0.270),
            (0.003, 0.020 if i % 5 else 0.037, 0.004), brass, 0)
    gear("Micrometer stage wheel", (x + 0.675, y - 0.03, z + 0.25), 0.139, 0.061, brass, 34, (1, 0, 0))
    gear("Exposed pinion", (x + 0.63, y + 0.22, z + 0.36), 0.099, 0.048, bronze, 22, (1, 0, 0))
    lathe("Micrometer screw head", (x + 0.73, y - 0.03, z + 0.25),
          [(0.067, 0), (0.068, 0.048), (0.055, 0.063)], brass, (1, 0, 0))
    export("blink_comparator")


def telegraph(brass, iron, bronze):
    x, y, z = -1.94, 1.55, 1.10
    walnut = material("Oiled walnut bases", (0.10, 0.043, 0.023), 0.68)
    coil = material("Copper winding", (0.35, 0.105, 0.038), 0.39, 0.69)
    porcelain = material("Porcelain insulator", (0.55, 0.43, 0.28), 0.35)
    page = material("Telegram cream stock", (0.77, 0.59, 0.33), 0.87)
    ink = material("Iron gall ink", (0.052, 0.025, 0.024), 0.81)
    box("Key walnut plinth", (x, y, z + 0.055), (0.79, 0.56, 0.099), walnut, 0.031)
    box("Key brass plate", (x, y, z + 0.111), (0.64, 0.44, 0.026), bronze, 0.023)
    pivot = (x, y + 0.076, z + 0.232)
    for dx in (-0.104, 0.104):
        box("Key bearing block", (x + dx, pivot[1], z + 0.181), (0.075, 0.15, 0.116), brass, 0.018)
    rod("Armature hinge pin", (x - 0.16, pivot[1], pivot[2]), (x + 0.16, pivot[1], pivot[2]), 0.025, iron)
    lever = bpy.data.objects.new("MorseLever", None)
    bpy.context.collection.objects.link(lever)
    lever.location = pivot
    for part in (
        box("Spring arm", (0, -0.106, 0), (0.078, 0.386, 0.033), brass, 0.009),
        lathe("Bakelite key handle", (0, -0.27, 0.012), [(0.046, 0), (0.085, 0.021),
              (0.095, 0.050), (0.084, 0.073), (0.065, 0.079)], iron),
    ):
        part.parent = lever
    lathe("Key electrical contact", (x, y - 0.18, z + 0.123),
          [(0.044, 0), (0.043, 0.034), (0.035, 0.059)], porcelain)
    for dx in (-0.265, 0.265):
        lathe("Binding post screw", (x + dx, y + 0.14, z + 0.122),
              [(0.038, 0), (0.038, 0.026), (0.03, 0.034), (0.03, 0.074)], brass)

    sx, sy = x - 0.94, y + 0.50
    box("Sounder wooden base", (sx, sy, z + 0.06), (0.64, 0.43, 0.108), walnut, 0.026)
    for dx in (-0.132, 0.132):
        lathe("Sounder coil core", (sx + dx, sy, z + 0.112),
              [(0.092, 0), (0.092, 0.025), (0.069, 0.036), (0.069, 0.167),
               (0.091, 0.18), (0.091, 0.199)], iron)
        profile = [(0.069 if i % 2 else 0.083, 0.040 + i * 0.0024) for i in range(51)]
        lathe("Windings of the sounder", (sx + dx, sy, z + 0.112), profile, coil, sides=56)
    box("Sounder armature", (sx, sy, z + 0.358), (0.51, 0.081, 0.047), brass, 0.009)
    box("Armature support", (sx - 0.237, sy, z + 0.21), (0.064, 0.107, 0.247), bronze, 0.01)
    cable = [(x + 0.265, y + 0.14, z + 0.153), (x + 0.36, y + 0.30, z + 0.037),
             (x + 0.12, y + 0.49, z + 0.014), (sx + 0.39, sy + 0.21, z + 0.014),
             (sx + 0.27, sy + 0.11, z + 0.133)]
    for a, b in zip(cable, cable[1:]):
        rod("Cloth-wrapped wire", a, b, 0.013, iron)

    px, py = x + 0.86, y - 0.014
    box("Telegram tablet backing", (px, py, z + 0.021), (0.84, 0.66, 0.038), walnut)
    box("Scored telegram leaves", (px, py, z + 0.048), (0.80, 0.62, 0.020), page, 0.007)
    lettering("Telegram heading", "T E L E G R A M    /    P R Í N C I P E", (px, py + 0.224, z + 0.059),
              0.040, ink, 0)
    for i, text in enumerate(("THROUGH CLOUD", "HOPEFUL", "EDDINGTON")):
        row = py + 0.109 - i * 0.124
        box("Printed writing guide", (px, row - 0.027, z + 0.059), (0.676, 0.003, 0.002), brass, 0)
        words = lettering("Telegram handwriting", text, (px - 0.035 + 0.025 * i, row, z + 0.061),
                          0.069, ink, 0)
        words.data.shear = 0.31
        words.rotation_euler.z = 0.030 * (i - 1)
    rod("Cedar pencil", (px - 0.29, py - 0.248, z + 0.076), (px + 0.264, py - 0.20, z + 0.076),
        0.015, walnut, 6)
    export("telegraph")


def main():
    clear()
    with tempfile.TemporaryDirectory(dir=ROOT) as work:
        folder = Path(work)
        wood = material("Adzed teak", (0.11, 0.056, 0.033), 0.73, maps=surface_maps(folder, "teak"))
        stone = material("Weathered basalt", (0.12, 0.105, 0.10), 0.79, maps=surface_maps(folder, "basalt"))
        iron = material("Blackened iron", (0.047, 0.037, 0.035), 0.47, 0.61)
        brass = material("Polished amber brass", (0.55, 0.30, 0.096), 0.29, 0.78)
        bronze = material("Patinated bronze", (0.24, 0.105, 0.039), 0.45, 0.72)
        ruby = material("Ruby safelight lens", (0.77, 0.021, 0.005), 0.32, emission=3.3)
        atlas = negative_atlas(folder)
        cloud = material("Clouded emulsion", (0.3, 0.1, 0.05), 0.28, emission=1.08, maps=(atlas,))
        stars = material("Hyades emulsion", (0.2, 0.2, 0.3), 0.22, emission=1.85, maps=(atlas,))
        room(stone, wood, iron, bronze, ruby)
        clear()
        rack(wood, brass, iron, cloud, stars)
        clear()
        comparator(brass, iron, bronze)
        clear()
        telegraph(brass, iron, bronze)


if __name__ == "__main__":
    main()
