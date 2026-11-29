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


def crease(along, across, start, end, centre, slope, curve, width):
    t = (along - start) / (end - start)
    path = centre + t * (slope + curve * t)
    taper = np.maximum(0, 1 - np.abs(2 * t - 1)) ** 0.55
    return np.abs(across - path) < width * taper


def strokes(x, y, z, skin):
    side = np.abs(x)
    if skin:
        # Across the palm and the finger bases. The head and neck carry zero ink.
        mask = side > 0.29
        phase = (z + 0.26 * y + 1.6 * (side - 0.40)**2) / 0.019
        return mask, np.abs(phase - np.rint(phase)) < 0.095

    # Leave the broad panels clear. A second short cut sits on the shadow
    # side of a few folds, and the long trouser falls open toward the ankle.
    elbow_plane = z + 0.55 * y
    elbows = (crease(side, elbow_plane, .28, .43, 1.27, -.095, .02, .0038)
              | ((y > -.045) & crease(side, elbow_plane, .34, .42, 1.23, -.045, -.01, .0027)))
    underarm = (side < .31) & crease(z, side + .24 * y, 1.23, 1.46, .157, .127, -.021, .0035)
    waist = (y < -.03) & crease(side, z, .025, .225, 1.08, -.14, .045, .004)
    hem = (y > -.13) & crease(side, z + .14 * y, .04, .243, .90, .05, -.024, .0035)
    knee = (y > .035) & crease(side, z + .33 * y, .05, .19, .48, .068, -.01, .0035)
    fall = (crease(z, side + .29 * y, .17, .80, .119, -.006, .026, .0038)
            | ((y < -.035) & crease(z, side - .19 * y, .26, .59, .075, .021, -.009, .0026)))
    lapel = (y < -.04) & crease(z, side, 1.11, 1.50, .008, .175, -.018, .0035)
    return np.ones_like(x, dtype=bool), elbows | underarm | waist | hem | knee | fall | lapel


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
