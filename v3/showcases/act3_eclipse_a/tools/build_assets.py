"""Build the original CC0 geometry and 2048² material maps with Blender 5.3."""
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random
import struct
import tempfile
import zlib

import bpy
import numpy as np
from mathutils import Vector

OUT = Path(__file__).resolve().parents[1] / "assets"
RNG = Random(19190529)
SIZE = 2048


def png(path, rgb):
    """Write an RGB tile with the PNG Sub filter."""
    pixels = np.ascontiguousarray(np.clip(rgb * 255 + 0.5, 0, 255), dtype=np.uint8)
    filtered = np.empty((SIZE, SIZE * 3 + 1), dtype=np.uint8)
    filtered[:, 0] = 1
    filtered[:, 1:4] = pixels[:, 0]
    filtered[:, 4:] = (pixels[:, 1:] - pixels[:, :-1]).reshape(SIZE, -1)

    def chunk(name, data):
        return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))

    header = struct.pack(">2I5B", SIZE, SIZE, 8, 2, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                     + chunk(b"IDAT", zlib.compress(filtered.tobytes(), 5)) + chunk(b"IEND", b""))


def material(name, base, roughness, metallic, pattern, scratch, ao_group):
    # Bake the periodic height field into tangent-space normals and local cavity AO.
    # The RGB packed tile follows glTF's occlusion / roughness / metallic channels.
    u = np.arange(SIZE, dtype=np.float32)[None, :] * (tau / SIZE)
    v = np.arange(SIZE, dtype=np.float32)[:, None] * (tau / SIZE)
    mottling = 0.52 * np.sin(u * 3 + np.sin(v * 4)) * np.cos(v * 5 - u * 2)
    mottling += 0.25 * np.sin(u * 13 + v * 7) * np.cos(v * 17 - u * 21)
    if pattern == "wood":
        grain = v * 45 + np.sin(u * 2 + np.sin(v * 3)) * 2.2 + mottling * 4.5
        relief = 0.4 * np.sin(grain) + 0.17 * np.sin(3 * grain) + mottling
        relief -= 0.42 * np.power(np.maximum(np.cos(grain * 2), 0), 10)
    elif pattern == "canvas":
        relief = 0.26 * np.sin(u * 152) * np.cos(v * 152) + mottling
    elif pattern == "stone":
        relief = mottling + 0.34 * np.sin(v * 14 + mottling * 3.5)
        relief += 0.12 * np.sin(u * 41 - v * 29) * np.cos(v * 69 + u * 23)
    elif pattern == "leaf":
        relief = mottling * 0.55 + 0.4 * np.cos(v * 40 + u * 3)
    else:
        relief = mottling + 0.14 * np.sin(v * 144 + np.sin(u * 2) * 0.8)

    albedo = np.asarray(base, dtype=np.float32) * (1.0 + 0.37 * relief[..., None])
    normal = np.stack(((np.roll(relief, 1, 1) - np.roll(relief, -1, 1)) * 1.8,
                       (np.roll(relief, -1, 0) - np.roll(relief, 1, 0)) * 1.8,
                       np.ones_like(relief)), axis=-1)
    normal = 0.5 + 0.5 * normal / np.linalg.norm(normal, axis=-1, keepdims=True)
    packed = np.stack((1 - 0.31 * np.maximum(-relief, 0),
                       roughness + 0.21 * relief,
                       np.full_like(relief, metallic)), axis=-1)

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*base, 1.0)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    for suffix, data in (("BaseColor", albedo), ("Normal", normal), ("ORM", packed)):
        path = scratch / f"{name}_{suffix}.png"
        png(path, data)
        node = nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(path))
        if suffix != "BaseColor":
            node.image.colorspace_settings.name = "Non-Color"
        if suffix == "BaseColor":
            links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
        elif suffix == "Normal":
            tangent = nodes.new("ShaderNodeNormalMap")
            tangent.inputs["Strength"].default_value = 0.42
            links.new(node.outputs["Color"], tangent.inputs["Color"])
            links.new(tangent.outputs["Normal"], bsdf.inputs["Normal"])
        else:
            channels = nodes.new("ShaderNodeSeparateColor")
            links.new(node.outputs["Color"], channels.inputs["Color"])
            links.new(channels.outputs["Green"], bsdf.inputs["Roughness"])
            links.new(channels.outputs["Blue"], bsdf.inputs["Metallic"])
            output = nodes.new("ShaderNodeGroup")
            output.node_tree = ao_group
            links.new(channels.outputs["Red"], output.inputs["Occlusion"])
    return mat


def solid(name, color, roughness, metallic=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*color, 1)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def finish(obj, name, mat, bevel=0, curved=False):
    obj.name = name
    obj.data.materials.append(mat)
    if bevel:
        rounding = obj.modifiers.new("Worn edges", "BEVEL")
        rounding.width = bevel
        rounding.segments = 3
        normals = obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        normals.keep_sharp = True
    if curved:
        for polygon in obj.data.polygons:
            polygon.use_smooth = True
    return obj


def box(name, location, dimensions, mat, bevel=0.008):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, name, mat, bevel)


def lathe(name, location, profile, mat, axis=(0, 0, 1), sides=96):
    """Revolve a closed section of (height, radius) about a local axis."""
    vertices = [(r * cos(tau * i / sides), r * sin(tau * i / sides), h)
                for h, r in profile for i in range(sides)]
    faces = []
    for j in range(len(profile)):
        start, end = j * sides, ((j + 1) % len(profile)) * sides
        for i in range(sides):
            k = (i + 1) % sides
            faces.append((start + i, start + k, end + k, end + i))
    obj = mesh(name, vertices, faces, mat, curved=True)
    # Keep continuous UVs around the inside and outside of a collar.
    for face in obj.data.polygons:
        j, i = divmod(face.index, sides)
        coords = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
        for loop, (s, t) in zip(face.loop_indices, coords):
            obj.data.uv_layers[0].data[loop].uv = (s / sides, t / len(profile))
    obj.location = location
    obj.rotation_euler = Vector(axis).to_track_quat("Z", "Y").to_euler()
    return obj


def ring(name, location, radius, bore, length, mat, axis=(0, 0, 1), sides=96):
    b = min(length * 0.19, (radius - bore) * 0.26)
    return lathe(name, location, [
        (-length / 2, bore + b), (-length / 2, radius - b),
        (-length / 2 + b, radius), (length / 2 - b, radius),
        (length / 2, radius - b), (length / 2, bore + b),
        (length / 2 - b, bore), (-length / 2 + b, bore),
    ], mat, axis, sides)


def beam(name, a, b, width, depth, mat):
    av, bv = Vector(a), Vector(b)
    obj = box(name, (av + bv) / 2, (width, depth, (bv - av).length), mat)
    obj.rotation_euler = (bv - av).to_track_quat("Z", "Y").to_euler()
    return obj


def mesh(name, vertices, faces, mat, curved=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    uv = data.uv_layers.new()
    for face in data.polygons:
        for loop in face.loop_indices:
            point = data.vertices[data.loops[loop].vertex_index].co
            uv.data[loop].uv = (point.x * 0.41 + point.z * 0.14, point.y * 0.41 + point.z * 0.32)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    return finish(obj, name, mat, curved=curved)


def pivot(name, position):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = position
    return obj


def crate(x, y, w, d, h):
    for i in range(7):
        box("Crate lid board", (x, y - d / 2 + d * (i + 0.5) / 7, h),
            (w, d / 7 - 0.007, 0.05), wood)
    for i in range(5):
        z = h * (i + 0.5) / 5
        for side in (-1, 1):
            box("Crate side board", (x + side * w / 2, y, z), (0.048, d, h / 5 - 0.006), wood)
            box("Crate end board", (x, y + side * d / 2, z), (w, 0.048, h / 5 - 0.006), wood)
    for dx in (-0.38, 0.38):
        box("Crate lid cleat", (x + dx * w, y, h + 0.036), (0.065, d + 0.02, 0.044), dark_wood)
        box("Crate iron strap", (x + dx * w, y - d / 2 - 0.028, h / 2), (0.043, 0.011, h), iron)


def optics():
    horizontal = (0, 1, 0)
    x, height = -0.70, 1.40
    lathe("Tapered lapped steel tube", (x, 0, height), [
        (-1.48, 0.11), (-1.48, 0.13), (-1.46, 0.14), (0.94, 0.177),
        (1.02, 0.177), (1.02, 0.159), (0.94, 0.159), (-1.46, 0.11),
    ], iron, horizontal)
    for y, radius, length in ((-1.40, .179, .13), (-.97, .149, .025), (-.24, .168, .067),
                               (.43, .183, .064), (.87, .193, .044), (1.12, .201, .33)):
        ring("Turned brass flange", (x, y, height), radius, radius - .023, length, brass, horizontal)
        for i in range(12):
            a = tau * i / 12
            ring("Slotted flange fastener", (x + (radius - .012) * cos(a), y - length / 2 - .006,
                 height + (radius - .012) * sin(a)), .008, .002, .008, gunmetal, horizontal, 12)
    ring("13 inch objective", (x, 1.12, height), .1651, .0001, .021, glass, horizontal)
    box("Overlapped seam", (x + .149, -.29, height + .044), (.013, 2.28, .026), gunmetal, .003)
    for i in range(20):
        y = -1.35 + i * .112
        ring("Seam rivet", (x + .159 + .013 * (y + .29), y, height + .044),
             .006, .001, .005, brass, (1, 0, 0), 12)
    for y in (-.24, .43, 2.04):
        base_radius = .20 if y < 1 else .27
        lathe("Fluted cast iron pedestal", (x, y, 0), [
            (.02, .04), (.02, base_radius), (.05, base_radius), (.09, base_radius * .94),
            (.12, .129), (.22, .108), (1.16, .095), (1.21, .12), (1.24, .14), (1.24, .04),
        ], iron, sides=48)
        for dx in (-.15, .15):
            for dy in (-.15, .15):
                ring("Anchor bolt", (x + dx, y + dy, .057), .026, .007, .022, brass, sides=12)
    box("Fine focus slide", (x + .14, -1.15, height - .09), (.055, .61, .047), brass)
    for i in range(30):
        box("Rack tooth", (x + .172, -1.44 + i * .02, height - .069),
            (.02, .009, .036), brass, .0018)
    ring("Knurled focus handwheel", (x + .21, -1.20, height - .07), .065, .043, .024, brass, (1, 0, 0))
    for i in range(32):
        a = tau * i / 32
        box("Knurl", (x + .211, -1.20 + .064 * cos(a), height - .07 + .064 * sin(a)),
            (.024, .007, .007), brass, .002)

    # n bisects the upward sightline and the direction back down the tube.
    mirror = Vector((x, 2.04, height))
    sun = Vector((.155, .696, .700)).normalized()
    normal = (sun + Vector((0, -1, 0))).normalized()
    ring("Coelostat brass cell", mirror, .235, .183, .065, brass, normal)
    ring("16 inch silvered mirror", mirror + normal * .020, .2032, .0001, .017, silver, normal)
    for dx in (-.27, .27):
        beam("Mirror yoke", (x + dx, 2.01, 1.17), (x + dx, 2.04, 1.55), .051, .079, iron)
        ring("Trunnion cap", (x + 1.06 * dx, 2.04, height), .067, .004, .052, brass, (1, 0, 0))
    ring("Clock drive main wheel", (x + .299, 2.04, 1.26), .159, .122, .051, brass, (1, 0, 0))
    ring("Clock barrel", (x + .16, 2.04, 1.14), .119, .022, .19, iron, (1, 0, 0))
    for i in range(62):
        a = tau * i / 62
        tooth = box("Worm wheel tooth", (x + .30, 2.04 + .160 * cos(a), 1.26 + .160 * sin(a)),
                    (.056, .018, .012), brass, .0023)
        tooth.rotation_euler.x = a
    ring("Worm shaft", (x + .30, 1.87, 1.07), .027, .009, .26, gunmetal, horizontal)
    for i in range(19):
        ring("Worm thread", (x + .30, 1.75 + i * .013, 1.07), .037, .024, .009, brass, horizontal, 24)

    box("Mahogany breech", (x, -1.57, height), (.425, .18, .408), dark_wood, .017)
    gasket = ring("Breech receiver", (x, -1.673, height), .167, .119, .035, brass, horizontal)
    gasket.name = "Breech receiver"
    shutter = pivot("Shutter", (x + .107, -1.699, height + .10))
    leaf = ring("Pivoted brass shutter blade", (-.105, 0, -.10), .123, .002, .012, brass, horizontal)
    leaf.parent = shutter
    box("Shutter thumb tab", (-.197, -.015, -.10), (.084, .02, .04), brass).parent = shutter
    holder = pivot("PlateHolder", (x, -1.726, height))
    for dx in (-.089, .089):
        box("Plate frame rail", (dx, 0, 0), (.024, .027, .208), brass).parent = holder
    for dz in (-.093, .093):
        box("Plate frame lip", (0, 0, dz), (.193, .027, .025), brass).parent = holder
    box("Dry glass photographic plate", (0, .003, 0), (.162, .009, .166), glass, .002).parent = holder
    box("Pull handle", (.158, -.009, 0), (.116, .045, .059), brass, .01).parent = holder
    crate(-2.57, -.73, .86, .61, .46)
    crate(-2.90, .43, .73, .54, .36)


def shelter():
    for i in range(40):
        x = -4.55 + i * .147
        box("Wet deck plank", (x, -.38 + RNG.uniform(-.035, .035), -.06 + RNG.uniform(-.007, .007)),
            (.140, 5.62, .12), wood, .006)
        for y in (-2.99, 2.23):
            ring("Recessed deck nail", (x, y, .004), .006, .001, .003, gunmetal, sides=10)
    for y in (-2.8, -.8, 1.45, 2.35):
        box("Floor joist", (-1.67, y, -.17), (6.15, .15, .19), dark_wood)
    for x in (-4.43, .39):
        for y in (-2.68, -.20, 2.34):
            beam("Hardwood upright", (x, y, -.17), (x, y, 2.74), .156, .16, wood)
            side = 1 if x < 0 else -1
            beam("Knee brace", (x, y, 2.19), (x + side * .57, y, 2.75), .09, .08, dark_wood)
            for z in (.13, 2.65):
                ring("Timber peg", (x, y, z), .031, .006, .184, gunmetal, (1, 0, 0), 16)
        beam("Eave beam", (x, -2.98, 2.73), (x, 2.73, 2.73), .13, .16, dark_wood)
    for i in range(14):
        y = -2.89 + i * .427
        beam("West rafter", (-4.66, y, 2.72), (-2.04, y, 3.32), .074, .096, wood)
        beam("East rafter", (-2.04, y, 3.32), (.58, y, 2.72), .074, .096, wood)
    beam("Ridge", (-2.04, -2.99, 3.29), (-2.04, 2.86, 3.29), .14, .12, dark_wood)

    def roof(u, v):
        x, y = -4.80 + 5.57 * u, -3.05 + 5.91 * v
        z = 2.78 + .60 * (1 - abs(u * 2 - 1)) - .065 * sin(pi * (v * 13 % 1))
        z += .023 * sin(tau * u * 3 + v * 3) * sin(pi * v) - .105 * abs(u * 2 - 1) ** 16
        return x, y, z

    vertices = [roof(i / 64, j / 112) for j in range(113) for i in range(65)]
    faces = [(j * 65 + i, j * 65 + i + 1, (j + 1) * 65 + i + 1, (j + 1) * 65 + i)
             for j in range(112) for i in range(64)]
    awning = mesh("Tensioned canvas", vertices, faces, canvas, curved=True)
    thickness = awning.modifiers.new("Canvas hems", "SOLIDIFY")
    thickness.thickness = .006
    for j in (0, 28, 56, 84, 112):
        for i in range(0, 64, 4):
            beam("Bound seam", roof(i / 64, j / 112), roof((i + 4) / 64, j / 112), .015, .018, hems)
    for i in range(13):
        x = RNG.uniform(-4.1, .28)
        y = RNG.uniform(-2.5, 1.9)
        verts = [(x, y, .009)]
        for j in range(44):
            a = tau * j / 44
            r = .65 + .11 * sin(3 * a + i) + .06 * cos(7 * a)
            verts.append((x + .14 * r * cos(a), y + .43 * r * sin(a), .009))
        mesh("Rain puddle", verts, [(0, j + 1, 1 + (j + 1) % 44) for j in range(44)], wet)


def cliff():
    segments, levels = 144, 42
    vertices = []
    for j in range(levels + 1):
        depth = j / levels
        for i in range(segments):
            a = tau * i / segments
            lip = 1 + .11 * sin(3 * a) + .07 * cos(8 * a) + .035 * sin(19 * a + depth * 3)
            ledge = 1 + .022 * sin(j * 1.25 + sin(a * 7)) + .04 * sin(j * .39 + a * 4)
            spread = (1 + .32 * depth + .046 * sin(j * .77 + a * 3)) * lip * ledge
            x = .6 + 10.1 * spread * cos(a)
            y = -.6 + 8.4 * spread * sin(a)
            z = -.31 - 151.4 * depth + .17 * sin(a * 9 - j * .5) + RNG.uniform(-.15, .15) * depth
            vertices.append((x, y, z))
    faces = [(j * segments + i, (j + 1) * segments + i,
              (j + 1) * segments + (i + 1) % segments, j * segments + (i + 1) % segments)
             for j in range(levels) for i in range(segments)]
    faces.append(tuple(range(segments)))
    mesh("Jointed basalt headland", vertices, faces, stone)
    for i in range(49):
        a = RNG.uniform(-pi, pi)
        x, y = .6 + 8.0 * cos(a), -.6 + 6.4 * sin(a)
        radius = RNG.uniform(.18, .71)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=radius, location=(x, y, -.37))
        obj = finish(bpy.context.object, "Basalt boulder", stone)
        obj.scale = (1.6, .91, .61)
    for i, (x, y, height, bend) in enumerate((
            (-5.8, 3.4, 5.9, 1.24), (-3.9, 6.25, 5.0, .91), (5.1, 5.12, 6.4, -.88),
            (7.0, 3.0, 5.35, -1.14), (8.2, -1.5, 5.6, -.46), (-7.1, -1.9, 6.7, 1.31),
            (-6.1, 6.2, 3.6, .62))):
        palm(i, x, y, height, bend)


def palm(index, x, y, height, bend):
    sides, sections = 24, 57
    vertices = []
    for j in range(sections):
        t = j / (sections - 1)
        radius = (.22 - .087 * t) * (1 + .064 * sin(j * 2.45)) + .089 * (1 - t) ** 13
        for i in range(sides):
            a = tau * i / sides
            vertices.append((x + bend * t * t + radius * cos(a), y + .29 * t * t + radius * sin(a),
                             -.46 + height * t + .017 * sin(3 * a + j)))
    faces = [(j * sides + i, j * sides + (i + 1) % sides,
              (j + 1) * sides + (i + 1) % sides, (j + 1) * sides + i)
             for j in range(sections - 1) for i in range(sides)]
    mesh("Banded palm trunk", vertices, faces, dark_wood, curved=True)
    crown = pivot(f"PalmCrown{index}", (x + bend, y + .29, height - .50))
    for i in range(13):
        angle = tau * i / 13 + RNG.uniform(-.19, .19)
        length = RNG.uniform(1.42, 2.58)
        droop = RNG.uniform(.47, 1.30)
        rise = .72 if i < 8 else 1.34

        def spine(t):
            return Vector((length * t * cos(angle), length * t * sin(angle),
                           rise * sin(pi * t * .76) - droop * t * t))

        frond_verts, frond_faces = [], []
        across = Vector((-sin(angle), cos(angle), 0))
        for j in range(16):
            t = (j + 1) / 18
            base = spine(t)
            beam_length = .67 * sin(pi * t) ** .64
            for side in (-1, 1):
                tip = spine(min(t + .16, 1)) + across * beam_length * side
                tip.z -= .34 * beam_length
                first = len(frond_verts)
                for k in range(4):
                    a = k / 3
                    center = base.lerp(tip, a)
                    center.z += .09 * sin(pi * a)
                    width = .067 * sin(pi * (a * .92 + .06))
                    frond_verts.extend((center - Vector((cos(angle), sin(angle), 0)) * width,
                                        center + Vector((0, 0, .024 * sin(pi * a))),
                                        center + Vector((cos(angle), sin(angle), 0)) * width))
                for k in range(3):
                    p = first + k * 3
                    frond_faces.extend(((p, p + 1, p + 4, p + 3), (p + 1, p + 2, p + 5, p + 4)))
        mesh("Palm leaflets", frond_verts, frond_faces, leaves, curved=True).parent = crown
        for j in range(8):
            beam("Frond midrib", spine(j / 8), spine((j + 1) / 8), .027, .024, stems).parent = crown


def instruments():
    x, y, z = .18, -1.22, .97
    beam("Portable oak stand top", (x - .31, y, z), (x + .40, y, z), .45, .08, dark_wood)
    for dx in (-.255, .345):
        for dy in (-.155, .155):
            beam("Stand leg", (x + dx * 1.12, y + dy * 1.15, .014), (x + dx, y + dy, .98),
                 .058, .058, wood)
    box("Metronome plinth", (x - .12, y, 1.035), (.28, .225, .076), dark_wood)
    for dx in (-.112, .112):
        beam("Metronome tapered casing", (x - .12 + dx, y, 1.04), (x - .12 + dx * .40, y, 1.442),
             .048, .16, wood)
    box("Metronome dial", (x - .12, y + .031, 1.254), (.127, .065, .331), gunmetal)
    for i in range(28):
        box("Etched tempo marker", (x - .12, y - .012, 1.117 + .010 * i),
            (.089 if i % 4 == 0 else .054, .006, .002), brass, .0005)
    box("Metronome hood", (x - .12, y, 1.439), (.127, .165, .043), brass)
    arm = pivot("Pendulum", (x - .12, y - .115, 1.124))
    ring("Pendulum bearing", (0, 0, 0), .031, .004, .027, brass, (0, 1, 0), 64).parent = arm
    beam("Nickel pendulum rod", (0, 0, .02), (0, 0, .317), .010, .010, silver).parent = arm
    box("Brass sliding poise", (0, -.009, .235), (.060, .044, .057), brass, .009).parent = arm
    rack_x = x + .205
    box("Plate rack base", (rack_x, y, 1.015), (.277, .347, .053), wood)
    for dy in (-.150, .150):
        box("Plate rack comb", (rack_x, y + dy, 1.096), (.277, .040, .145), dark_wood)
        for i in range(10):
            box("Rack brass tooth", (rack_x - .121 + i * .027, y + dy, 1.182),
                (.012, .04, .037), brass, .003)
    for i in range(7):
        px = rack_x - .101 + i * .029
        h = 1.219 + (.036 if i % 3 == 0 else 0)
        box("Stored emulsion plate", (px, y, h - .093), (.013, .296, .219), glass, .003)
        box("Plate edge grip", (px, y, h + .029), (.021, .310, .022), brass, .003)
        for dy in (-.157, .157):
            ring("Rack retaining stud", (px, y + dy, h + .029), .019, .002, .017, brass, (0, 1, 0), 48)


def export(name, build):
    build()
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    tris = 0
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            evaluated = obj.evaluated_get(graph)
            data = evaluated.to_mesh()
            data.calc_loop_triangles()
            tris += len(data.loop_triangles)
            evaluated.to_mesh_clear()
    assert tris > 15000, f"{name} only has {tris} triangles"
    path = OUT / f"{name}.glb"
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_apply=True,
                             export_image_format="WEBP", export_image_quality=88, export_animations=False)
    print(f"{name}: {tris:,} triangles, {path.stat().st_size:,} bytes", flush=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for data in list(bpy.data.meshes):
        if data.users == 0:
            bpy.data.meshes.remove(data)
    return path.stat().st_size


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    OUT.mkdir(exist_ok=True)
    ao = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    ao.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    with tempfile.TemporaryDirectory(prefix="material-bake-", dir=OUT.parent) as directory:
        scratch = Path(directory)
        brass = material("Burnished brass", (.69, .49, .25), .32, .89, "metal", scratch, ao)
        iron = material("Blackened iron", (.15, .17, .18), .47, .61, "metal", scratch, ao)
        wood = material("Rain-soaked hardwood", (.31, .191, .104), .36, .0, "wood", scratch, ao)
        dark_wood = material("Oiled mahogany", (.23, .124, .066), .45, .0, "wood", scratch, ao)
        canvas = material("Oiled sailcloth", (.69, .61, .46), .83, .0, "canvas", scratch, ao)
        stone = material("Volcanic basalt", (.24, .245, .239), .82, .0, "stone", scratch, ao)
        leaves = material("Palm green", (.16, .24, .13), .46, .0, "leaf", scratch, ao)
        leaves.use_backface_culling = False
        stems = solid("Frond stems", (.082, .068, .027), .65)
        hems = solid("Canvas binding", (.29, .22, .135), .84)
        gunmetal = solid("Blued hardware", (.085, .092, .105), .31, .66)
        glass = solid("Glass and dark emulsion", (.022, .057, .068), .105, .66)
        silver = solid("Silvered optical surface", (.70, .77, .79), .05, .98)
        wet = solid("Standing water", (.045, .051, .046), .055, .36)
        total = sum(export(name, build) for name, build in (
            ("astrograph_coelostat", optics), ("sundy_shelter", shelter),
            ("basalt_palms", cliff), ("metronome_plate_rack", instruments)))
        assert total <= 35_000_000, f"{total:,} bytes exceeds the 35 MB budget"
