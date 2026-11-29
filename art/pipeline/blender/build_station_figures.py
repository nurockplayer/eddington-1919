"""Bake Príncipe figure strokes and solve the crank reach on the shipped MPFB rigs.

Run from the project root with Blender -b --python-exit-code 1 -P <this file>.
The script needs only the CC0 figures already shipped with the game.
"""
import json
import math
from pathlib import Path
import struct

import bpy
from mathutils import Quaternion, Vector
import numpy as np

MODELS = Path("assets/models")
SIZE = 1024


def crank_pose(path):
    # Solve in glTF coordinates so the offsets are in Godot's bone axes.
    with path.open("rb") as stream:
        stream.seek(12)
        size, _ = struct.unpack("<II", stream.read(8))
        asset = json.loads(stream.read(size))
        stream.read(8)
        binary = stream.read()
    nodes = asset["nodes"]
    by_name = {node["name"]: index for index, node in enumerate(nodes)}
    parent = {child: index for index, node in enumerate(nodes) for child in node.get("children", [])}
    idle = asset["animations"][0]
    rotations = {}
    for channel in idle["channels"]:
        if channel["target"]["path"] == "rotation":
            accessor = asset["accessors"][idle["samplers"][channel["sampler"]]["output"]]
            view = asset["bufferViews"][accessor["bufferView"]]
            x, y, z, w = struct.unpack_from("<4f", binary, view.get("byteOffset", 0) + accessor.get("byteOffset", 0))
            rotations[channel["target"]["node"]] = Quaternion((w, x, y, z))

    def frame(index):
        node = nodes[index]
        offset = Vector(node.get("translation", (0, 0, 0)))
        x, y, z, w = node.get("rotation", (0, 0, 0, 1))
        turn = rotations.get(index, Quaternion((w, x, y, z)))
        if index not in parent:
            return offset, turn
        origin, basis = frame(parent[index])
        return origin + basis @ offset, basis @ turn

    pose = {}
    def turn(bone, delta):
        index = by_name[bone]
        rotations[index] = rotations.get(index, Quaternion()) @ delta
        axis, angle = delta.to_axis_angle()
        pose[bone] = [round(v * math.degrees(angle), 2) for v in axis]

    def aim(bone, child, target):
        origin, basis = frame(by_name[bone])
        end, _ = frame(by_name[child])
        inverse = basis.inverted()
        turn(bone, (inverse @ (end - origin)).rotation_difference(inverse @ (target - origin)))

    turn("spine_01", Quaternion((1, 0, 0), math.radians(28)))
    turn("neck_01", Quaternion((1, 0, 0), math.radians(9)))
    yaw = Quaternion((0, 1, 0), math.radians(-126))
    wrist = yaw.inverted() @ (Vector((0.976, 0.942, -6.497)) - Vector((1.26, 0, -6.22)))
    shoulder, _ = frame(by_name["upperarm_r"])
    elbow, _ = frame(by_name["lowerarm_r"])
    rest_wrist, _ = frame(by_name["hand_r"])
    reach = wrist - shoulder
    axis = reach.normalized()
    upper = (elbow - shoulder).length
    lower = (rest_wrist - elbow).length
    along = (upper**2 - lower**2 + reach.length_squared) / (2 * reach.length)
    bend = Vector((-0.45, -1, 0))
    bend = (bend - axis * bend.dot(axis)).normalized()
    elbow = shoulder + axis * along + bend * math.sqrt(upper**2 - along**2)
    aim("upperarm_r", "lowerarm_r", elbow)
    aim("lowerarm_r", "hand_r", wrist)
    grip = yaw.inverted() @ (Vector((0.885, 0.838, -6.588)) - Vector((1.26, 0, -6.22)))
    aim("hand_r", "middle_01_r", grip)
    return pose


def strokes(x, y, z, skin):
    side = np.abs(x)
    if skin:
        # Across the palm and the finger bases. The head and neck carry zero ink.
        mask = side > 0.29
        phase = (z + 0.26 * y + 1.6 * (side - 0.40)**2) / 0.019
        return mask, np.abs(phase - np.rint(phase)) < 0.095

    # Short families of folds at the elbows, waist and knees. The shoulder
    # and chest strokes turn with the cut of the jacket.
    sleeve = side > 0.245 + np.maximum(z - 1.40, 0)
    phase = np.where(sleeve, (z + y * 0.58 + side * 0.14) / 0.035,
                     (z + y * 0.36 + 1.3 * x**2) / 0.046)
    ends = np.where(sleeve, (z > 1.08) & (z < 1.42),
                    ((z > 0.86) & (z < 1.19)) | ((z > 0.34) & (z < 0.65)))
    lapel = (z > 1.11) & (z < 1.50) & (y < -0.04) & (np.abs(side - 0.42 * (z - 1.09)) < 0.005)
    return np.ones_like(x, dtype=bool), (ends & (np.abs(phase - np.rint(phase)) < 0.073)) | lapel


def bake(who, part):
    obj = bpy.data.objects[f"{who}_{part}"]
    mesh = obj.data
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.uv
    # Red is the stroke and green is the hand mask, with padding for UV seams.
    rgba = np.zeros((SIZE, SIZE, 4), dtype=np.float32)
    rgba[:, :, 3] = 1
    for triangle in mesh.loop_triangles:
        a, b, c = np.array([tuple(uv[i].vector) for i in triangle.loops]) * SIZE - 0.5
        lo = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 2, 0)
        hi = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 3, SIZE)
        matrix = np.array([b - a, c - a]).T
        if abs(np.linalg.det(matrix)) < 0.0001:
            continue
        iy, ix = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
        u, v = np.linalg.inv(matrix) @ np.array([ix.ravel() - a[0], iy.ravel() - a[1]])
        w = 1 - u - v
        keep = (u > -0.035) & (v > -0.035) & (w > -0.035)
        points = np.array([tuple(obj.matrix_world @ mesh.vertices[i].co) for i in triangle.vertices])
        x, y, z = np.array([w[keep], u[keep], v[keep]]).T.dot(points).T
        mask, line = strokes(x, y, z, part == "body")
        rgba[iy.ravel()[keep], ix.ravel()[keep], :2] = np.column_stack((mask & line, mask))
    image = bpy.data.images.new(f"{who}_{part}_ink", SIZE, SIZE, is_data=True)
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(MODELS / f"{image.name}.png")
    image.save()


for person in ("eddington", "cottingham"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(MODELS / f"{person}.glb"))
    for mesh_part in ("body", "suit"):
        bake(person, mesh_part)
print("Cottingham crank bone rotations:", crank_pose(MODELS / "cottingham.glb"))
