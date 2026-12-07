"""Build the resting right hand for Act IV with Blender's headless runner."""
import sys

import bpy
from mathutils import Vector


def blender_point(point):
    x, y, z = point
    return Vector((x, -z, y))


def oval(name, centre, radii, axis=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16,
                                        location=blender_point(centre))
    part = bpy.context.object
    part.name = name
    part.scale = (radii[0], radii[2], radii[1])
    if axis is not None:
        part.rotation_euler = axis.to_track_quat("Y", "Z").to_euler()
    return part


def finger(name, points, widths):
    parts = []
    for index, (start, end) in enumerate(zip(points, points[1:])):
        axis = blender_point(end) - blender_point(start)
        centre = tuple((a + b) * 0.5 for a, b in zip(start, end))
        width = widths[index]
        parts.append(oval(name, centre, (width, width * 0.86, axis.length * 0.5 + width * 0.78), axis))
    return parts


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
hand = oval("Resting right hand", (0.002, 0.002, -0.040), (0.038, 0.018, 0.051))
parts = [
    hand,
    oval("Wrist", (0.001, -0.001, 0.005), (0.025, 0.016, 0.031)),
    oval("Thumb pad", (-0.022, -0.002, -0.036), (0.022, 0.017, 0.035)),
    oval("Outer palm", (0.020, -0.004, -0.044), (0.018, 0.016, 0.035)),
]
digits = [
    ("Index", [(-0.023, 0.009, -0.075), (-0.025, 0.010, -0.102),
               (-0.026, 0.002, -0.125), (-0.025, -0.010, -0.140)], [0.011, 0.0095, 0.008]),
    ("Middle", [(-0.004, 0.011, -0.079), (-0.005, 0.012, -0.110),
                (-0.003, 0.004, -0.136), (-0.001, -0.011, -0.153)], [0.012, 0.010, 0.0088]),
    ("Ring", [(0.014, 0.008, -0.076), (0.016, 0.010, -0.106),
              (0.018, 0.001, -0.130), (0.021, -0.014, -0.144)], [0.0108, 0.0092, 0.0080]),
    ("Little", [(0.030, 0.003, -0.069), (0.034, 0.004, -0.094),
                (0.037, -0.003, -0.113), (0.040, -0.016, -0.126)], [0.0092, 0.0078, 0.0065]),
    ("Thumb", [(-0.021, -0.002, -0.025), (-0.038, -0.002, -0.045),
               (-0.054, -0.006, -0.061), (-0.060, -0.016, -0.080)], [0.0128, 0.0105, 0.0097]),
]
for name, points, widths in digits:
    parts.extend(finger(name, points, widths))

bpy.ops.object.select_all(action="DESELECT")
for part in parts:
    part.select_set(True)
bpy.context.view_layer.objects.active = hand
bpy.ops.object.join()
bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
hand.data.remesh_voxel_size = 0.0012
bpy.ops.object.voxel_remesh()
smoothing = hand.modifiers.new(name="Skin transitions", type="SMOOTH")
smoothing.factor = 0.72
smoothing.iterations = 5
bpy.ops.object.modifier_apply(modifier=smoothing.name)


def finish(name, color, roughness):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    return material


skin = finish("Skin", (0.36, 0.178, 0.103, 1.0), 0.55)
nail = finish("Nails", (0.39, 0.218, 0.162, 1.0), 0.51)
hand.data.materials.clear()
hand.data.materials.append(skin)
for face in hand.data.polygons:
    face.use_smooth = True

# Thin nails sit on the surface of the last phalanx, beneath the light.
for name, points, widths in digits:
    start, end = points[-2:]
    axis = blender_point(end) - blender_point(start)
    width = widths[-1]
    u = 0.73
    centre = [a + (b - a) * u for a, b in zip(start, end)]
    centre[1] += width * 0.73
    plate = oval(name + " nail", centre, (width * 0.62, 0.0013, width * 0.92), axis)
    plate.data.materials.append(nail)
    for face in plate.data.polygons:
        face.use_smooth = True

bpy.ops.export_scene.gltf(filepath=sys.argv[sys.argv.index("--") + 1], export_format="GLB")
