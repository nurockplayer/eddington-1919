"""Bake three MakeHuman hand poses into one mesh with relative shape keys."""
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector


SOURCE = Path(sys.argv[sys.argv.index("--") + 1])
OUTPUT = Path(__file__).resolve().parent
DIGITS = ("thumb", "index", "middle", "ring", "pinky")
# Each tuple gives spread at the base, then flexion at the three joints.
POSES = {
    "Rest": [(4, -9, 0, 0), (2, 3, 7, 0), (-1, 6, 9, 3), (-3, 10, 12, 3), (-4, 14, 14, 3)],
    "Dividers": [(-20, -6, 2, 6), (2, 24, 44, 20), (0, 30, 43, 20),
                 (-5, 47, 57, 27), (-7, 53, 60, 30)],
    "Slide": [(-33, -7, 4, 9), (9, 33, 51, 20), (-4, 48, 62, 30),
              (-6, 57, 68, 35), (-8, 62, 72, 38)],
}


def read_base():
    vertices, uvs, faces, joints = [], [], [], {}
    group = ""
    for line in (SOURCE / "data/3dobjs/base.obj").read_text().splitlines():
        fields = line.split()
        if not fields:
            continue
        kind, *values = fields
        if kind == "v":
            x, y, z = map(float, values)
            vertices.append(Vector((x, -z, y)) * 0.1)
        elif kind == "vt":
            uvs.append(tuple(map(float, values)))
        elif kind == "g":
            group = values[0]
        elif kind == "f" and (group == "body" or group.startswith("joint-r-")):
            face = [tuple(int(part) - 1 for part in entry.split("/")[:2]) for entry in values]
            if group == "body":
                faces.append(face)
            else:
                joints.setdefault(group, set()).update(i for i, _ in face)
    centers = {group: sum((vertices[i] for i in indices), Vector()) / len(indices)
               for group, indices in joints.items()}
    return vertices, uvs, faces, centers


def mesh_object(name, vertices, faces, uv_faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    uv_layer = mesh.uv_layers.new().data
    for poly, coords in zip(mesh.polygons, uv_faces):
        poly.use_smooth = True
        for loop, uv in zip(poly.loop_indices, coords):
            uv_layer[loop].uv = uv
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def deformed(positions, influences, joints, angles):
    matrices, tips = {}, []
    for name, chain, (spread, *flexions) in zip(DIGITS, joints, angles):
        parent = Matrix.Identity(4)
        for index, degrees in enumerate(flexions):
            head, tail = chain[index:index + 2]
            axis = (tail - head).cross(Vector((0, 0, -1))).normalized()
            bend = Quaternion(axis, math.radians(degrees))
            if index == 0:
                bend = Quaternion(Vector((0, 0, 1)), math.radians(spread)) @ bend
            parent = (parent @ Matrix.Translation(head) @ bend.to_matrix().to_4x4()
                      @ Matrix.Translation(-head))
            matrices[f"{name}_{index + 1:02}_r"] = parent
        tips.append(parent @ chain[-1])
    posed = [p + sum((weight * (matrices[bone] @ p - p) for bone, weight in weights), Vector())
             for p, weights in zip(positions, influences)]
    return posed, tips


def dorsal_tendons(position):
    x, forward, up = position
    if not 0.003 < forward < 0.088 or up < 0.002:
        return position
    along = (forward - 0.003) / 0.085
    relief = 0.0012 * math.sin(math.pi * along) * min(1.0, (up - 0.002) / 0.009)
    # Tendons fan out from the distal wrist toward the four knuckles.
    height = sum(math.exp(-((x - end * (0.36 + 0.64 * along)) / 0.0032) ** 2)
                 for end in (-0.021, 0.003, 0.021, 0.037))
    return position + Vector((0, 0, relief * height))


def subdivided(name, positions, faces, uvs):
    obj = mesh_object(name, positions, faces, uvs)
    obj.modifiers.new("Skin subdivision", "SUBSURF").levels = 1
    subdivided_mesh = bpy.data.meshes.new_from_object(
        obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(obj, do_unlink=True)
    return subdivided_mesh


def hand():
    source, uvs, source_faces, centers = read_base()
    wrist = centers["joint-r-hand"]
    forward = ((centers["joint-r-finger-2-1"] + centers["joint-r-finger-4-1"]) / 2 - wrist).normalized()
    across = centers["joint-r-finger-5-1"] - centers["joint-r-finger-2-1"]
    across = (across - forward * across.dot(forward)).normalized()
    frame = Matrix((across, forward, across.cross(forward)))
    local = [frame @ (position - wrist) for position in source]
    faces = [face for face in source_faces if all(source[i].x < -0.36 and local[i].y > -0.047
                                                 for i, _ in face)]
    indices = sorted({i for face in faces for i, _ in face})
    remap = {original: index for index, original in enumerate(indices)}
    loops = [[remap[i] for i, _ in face] for face in faces]
    uv_faces = [[uvs[j] for _, j in face] for face in faces]
    positions = [dorsal_tendons(local[i]) for i in indices]
    joints = [[frame @ (centers[f"joint-r-finger-{finger}-{joint}"] - wrist)
               for joint in range(1, 5)] for finger in range(1, 6)]
    weights = json.loads((SOURCE / "data/rigs/standard/weights.game_engine.json").read_text())["weights"]
    influences = [[] for _ in indices]
    for digit in DIGITS:
        for index in range(1, 4):
            bone = f"{digit}_{index:02}_r"
            for vertex, weight in weights[bone]:
                if vertex in remap:
                    influences[remap[vertex]].append((bone, weight))

    rested, _ = deformed(positions, influences, joints, POSES["Rest"])
    skin = bpy.data.objects.new("Skin", subdivided("Skin", rested, loops, uv_faces))
    bpy.context.collection.objects.link(skin)
    skin.shape_key_add(name="Rest")
    for name in ("Dividers", "Slide"):
        posed, tips = deformed(positions, influences, joints, POSES[name])
        posed_mesh = subdivided(name, posed, loops, uv_faces)
        shape = skin.shape_key_add(name=name)
        for point, vertex in zip(shape.data, posed_mesh.vertices):
            point.co = vertex.co
        bpy.data.meshes.remove(posed_mesh)
        contact = bpy.data.objects.new(name + "Contact", None)
        fingers = (tips[1] + tips[2]) * 0.5 if name == "Dividers" else tips[1]
        contact.location = (tips[0] + fingers) * 0.5
        bpy.context.collection.objects.link(contact)
        print(name, "thumb/index (mm)", [tuple(round(c * 1000, 1) for c in p) for p in tips[:2]])


def garment(name, sections):
    # Rings run from the turned inner lip to the upper arm, with the weave following the seam.
    count = 48
    vertices, uvs, faces = [], [], []
    distance = 0.0
    for index, (forward, up, width, depth, fold) in enumerate(sections):
        ring_start = distance * 8
        if index:
            previous = sections[index - 1]
            distance += math.hypot(forward - previous[0], width - previous[2])
        for i in range(count):
            angle = math.tau * i / count
            crease = fold * (0.62 * math.cos(3 * angle + forward * 18)
                             + 0.38 * math.cos(5 * angle - forward * 21))
            vertices.append(((width + crease) * math.cos(angle), forward,
                             up + (depth + crease) * math.sin(angle)))
        if index == 0:
            continue
        for i in range(count):
            j = (i + 1) % count
            start = (index - 1) * count
            faces.append((start + i, start + j, start + count + j, start + count + i))
            u0, u1 = 2.0 * i / count, 2.0 * (i + 1) / count
            v1 = distance * 8
            uvs.append(((u0, ring_start), (u1, ring_start), (u1, v1), (u0, v1)))
    return mesh_object(name, vertices, faces, uvs)


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
hand()
garment("ShirtCuff", [
    (-0.015, -0.005, 0.030, 0.020, 0.0005), (-0.011, -0.004, 0.032, 0.022, 0.0005),
    (-0.012, -0.004, 0.033, 0.023, 0.0005), (-0.020, -0.006, 0.034, 0.024, 0.0008),
    (-0.047, -0.010, 0.036, 0.026, 0.0010), (-0.056, -0.012, 0.036, 0.026, 0.0010),
])
garment("CoatSleeve", [
    (-0.040, -0.008, 0.035, 0.027, 0.0008), (-0.033, -0.007, 0.038, 0.029, 0.0011),
    (-0.035, -0.007, 0.040, 0.031, 0.0011), (-0.043, -0.008, 0.041, 0.031, 0.0014),
    (-0.075, -0.012, 0.042, 0.033, 0.0018), (-0.117, -0.014, 0.043, 0.035, 0.0020),
    (-0.164, -0.018, 0.046, 0.036, 0.0019), (-0.220, -0.026, 0.047, 0.039, 0.0025),
    (-0.275, -0.041, 0.052, 0.041, 0.0040), (-0.333, -0.054, 0.055, 0.044, 0.0037),
    (-0.409, -0.070, 0.057, 0.047, 0.0027), (-0.479, -0.082, 0.061, 0.049, 0.0026),
    (-0.525, -0.092, 0.063, 0.051, 0.0027),
    (-0.760, -0.120, 0.063, 0.051, 0.0027),
])
bpy.ops.export_scene.gltf(filepath=str(OUTPUT / "player_hand.glb"), export_format="GLB")
