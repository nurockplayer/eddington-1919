"""Generate the Príncipe interaction props and dry mechanical Foley."""
import math
from pathlib import Path
import random
import struct
import sys
import wave

import bpy

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
SRC = Path(__file__).resolve().parent


def position(x, y, z):
    """Use the same right/up/forward convention as the Godot scene."""
    return x, -z, y


def material(name, rgb, roughness, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_scan(mat, suffix, socket):
    nodes = mat.node_tree.nodes
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = bpy.data.images.load(str(SRC / f"dark_wood_{suffix}_1k.jpg"))
    if socket == "Roughness":
        texture.image.colorspace_settings.name = "Non-Color"
    mat.node_tree.links.new(texture.outputs["Color"], nodes.get("Principled BSDF").inputs[socket])


def finish(obj, name, mat, bevel, parent):
    obj.name = name
    obj.parent = parent
    obj.data.materials.append(mat)
    if bevel:
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        edge = obj.modifiers.new("Shaped edges", "BEVEL")
        edge.width = bevel
        edge.segments = 4
        bpy.ops.object.modifier_apply(modifier=edge.name)
        normals = obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        bpy.ops.object.modifier_apply(modifier=normals.name)
    return obj


def box(name, xyz, size, mat, bevel=0.002, parent=None, turn=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=position(*xyz))
    obj = bpy.context.object
    obj.scale = position(size[0], size[1], -size[2])
    if mat == wood:
        # Lay out each face along its board with a different origin for each cut.
        for face in obj.data.polygons:
            axes = sorted((i for i in range(3) if abs(face.normal[i]) < 0.5),
                          key=lambda i: obj.scale[i], reverse=True)
            for index in face.loop_indices:
                co = obj.data.vertices[obj.data.loops[index].vertex_index].co
                obj.data.uv_layers.active.uv[index].vector = (
                    xyz[0] * 0.37 + co[axes[0]] * obj.scale[axes[0]] * 0.95,
                    xyz[2] * 0.53 + co[axes[1]] * obj.scale[axes[1]] * 1.8,
                )
    obj.rotation_euler.z = turn
    return finish(obj, name, mat, bevel, parent)


def cylinder(name, xyz, radius, depth, mat, bevel=0.001, parent=None, upright=True, sides=96):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=depth,
                                        location=position(*xyz))
    obj = bpy.context.object
    if not upright:
        obj.rotation_euler.x = math.pi / 2
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    return finish(obj, name, mat, bevel, parent)


def ring(name, xyz, radius, thickness, mat):
    bpy.ops.mesh.primitive_torus_add(major_segments=96, minor_segments=16,
                                    location=position(*xyz), major_radius=radius,
                                    minor_radius=thickness)
    obj = bpy.context.object
    for face in obj.data.polygons:
        face.use_smooth = True
    return finish(obj, name, mat, 0, None)


def pivot(name, xyz=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = position(*xyz)
    return obj


def save(name):
    # Keep moving parts distinct and batch static pieces by material and parent.
    groups = {}
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            groups.setdefault((obj.parent, obj.active_material), []).append(obj)
    for (parent, mat), group in groups.items():
        if len(group) > 1:
            bpy.ops.object.select_all(action="DESELECT")
            for obj in group:
                obj.select_set(True)
            bpy.context.view_layer.objects.active = group[0]
            bpy.ops.object.join()
            group[0].name = (parent.name + " " if parent else "") + mat.name
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
OUT.mkdir(parents=True, exist_ok=True)

wood = material("Dark satin mahogany", (0.12, 0.048, 0.027), 0.34)
add_scan(wood, "diff", "Base Color")
add_scan(wood, "rough", "Roughness")
brass = material("Lacquered brass", (0.58, 0.42, 0.20), 0.31, 0.84)
iron = material("Japanned steel", (0.027, 0.032, 0.037), 0.32, 0.67)
silver = material("Silvered scale", (0.59, 0.62, 0.63), 0.39, 0.49)
ivory = material("Ivory enamel", (0.74, 0.66, 0.47), 0.43)
glass = material("Recessed glass plate", (0.11, 0.155, 0.16), 0.21, 0.22)
blue = material("Blued spring steel", (0.025, 0.065, 0.095), 0.28, 0.68)
stone = material("Dressed stone", (0.13, 0.126, 0.113), 0.89)
canvas = material("Unbleached canvas", (0.275, 0.245, 0.19), 0.94)

# A light-tight carrier with a fixed rear slide and a separately moving front slide.
for x in (-0.168, 0.168):
    box("Side", (x, 0, 0), (0.023, 0.352, 0.018), wood, 0.0014)
for y in (-0.164, 0.164):
    box("Rail", (0, y, 0), (0.32, 0.024, 0.018), wood, 0.0014)
box("Back dark slide", (0, 0, -0.006), (0.316, 0.304, 0.004), iron, 0.0006)
box("Glass plate", (0, 0, -0.001), (0.302, 0.300, 0.003), glass, 0.0005)
for x in (-0.168, 0.168):
    for y in (-0.16, 0.16):
        box("Corner clasp", (x, y, 0.01), (0.023, 0.025, 0.003), brass, 0.001)
        cylinder("Clasp pin", (x, y, 0.012), 0.0028, 0.001, iron, 0, upright=False, sides=16)
box("Numbered enamel tag blank", (-0.129, 0.164, 0.012), (0.043, 0.019, 0.004), ivory)
slide = pivot("DarkSlide")
box("Front dark slide", (0, 0, 0.005), (0.329, 0.313, 0.004), iron, 0.0007, slide)
box("Pull spine", (0.148, 0, 0.01), (0.020, 0.30, 0.007), wood, 0.001, slide)
box("Brass dark-slide pull", (0.184, 0, 0.009), (0.059, 0.045, 0.008), brass, 0.003, slide)
box("Folded lip", (0.211, 0, 0.015), (0.006, 0.044, 0.013), brass, 0.002, slide)
save("plate_holder")

# Level bench. The open hunter-case chronometer is inset into the near composition.
for strip in range(5):
    box("Bench plank", (-0.012, 0.895, -0.30 + strip * 0.145), (1.23, 0.045, 0.144), wood, 0.003)
for x in (-0.54, 0.52):
    box("Cross brace", (x, 0.835, 0), (0.07, 0.08, 0.65), wood, 0.003)
    for z in (-0.28, 0.28):
        box("Bench leg", (x, 0.41, z), (0.072, 0.83, 0.072), wood, 0.004)
        cylinder("Fastener", (x, 0.92, z), 0.005, 0.003, iron, 0.0004, sides=16)
box("Stretcher", (0, 0.28, -0.25), (1.09, 0.081, 0.053), wood, 0.002)

wx, wz = 0.02, 0.245
for name, y, radius, depth, mat in (
    ("Case", 0.932, 0.078, 0.025, brass),
    ("Case seam", 0.941, 0.079, 0.002, iron),
    ("Silvered dial", 0.947, 0.069, 0.005, silver),
    ("Hand arbor", 0.959, 0.004, 0.005, brass),
):
    cylinder(name, (wx, y, wz), radius, depth, mat)
ring("Turned bezel", (wx, 0.95, wz), 0.074, 0.004, brass)
ring("Seconds scale", (wx, 0.951, wz), 0.066, 0.0006, iron)
cylinder("Open lid", (wx, 0.925, wz - 0.157), 0.079, 0.011, brass)
ring("Lid inner moulding", (wx, 0.931, wz - 0.157), 0.067, 0.002, brass)
box("Hinge knuckle", (wx, 0.935, wz - 0.078), (0.034, 0.012, 0.009), brass)
for i in range(60):
    angle = math.tau * i / 60
    distance = 0.061
    box("Engraved division", (wx + distance * math.sin(angle), 0.951,
                              wz - distance * math.cos(angle)),
        (0.0013 if i % 5 == 0 else 0.00075, 0.0006, 0.008 if i % 5 == 0 else 0.004),
        iron, 0, turn=-angle)
box("Minute hand", (wx - 0.022, 0.953, wz), (0.054, 0.001, 0.0025), blue, 0.0004)
box("Hour hand", (wx + 0.009, 0.954, wz + 0.012), (0.004, 0.001, 0.037), blue, 0.0004,
    turn=0.62)
hand = pivot("Seconds", (wx, 0.957, wz))
box("Sweep hand", (0, 0, -0.019), (0.0016, 0.0014, 0.076), blue, 0.0003, hand)
cylinder("Counterpoise", (0, 0, 0.017), 0.003, 0.0014, blue, 0.0002, hand, sides=24)
scene = bpy.context.scene
scene.render.fps = 24
scene.frame_end = 1440
for quarter in range(5):
    hand.rotation_euler.z = -quarter * math.pi / 2
    hand.keyframe_insert(data_path="rotation_euler", frame=quarter * 360)
action = hand.animation_data.action
action.name = "Sweep"
for curve in action.layers[0].strips[0].channelbag(hand.animation_data.action_slot).fcurves:
    for key in curve.keyframe_points:
        key.interpolation = "LINEAR"
scene.frame_set(0)

# Two field boxes. Each fits sixteen upright 0.018 m carriers.
for x in (-0.32, 0.31):
    box("Crate bottom", (x, 0.929, -0.10), (0.53, 0.024, 0.40), wood)
    for z in (-0.298, 0.098):
        box("Crate end board", (x, 0.984, z), (0.532, 0.113, 0.021), wood, 0.003)
    for side in (-1, 1):
        box("Crate side board", (x + 0.255 * side, 0.984, -0.1), (0.021, 0.113, 0.38), wood)
        for slot in range(16):
            box("Rack divider", (x + 0.232 * side, 0.965, 0.064 - 0.022 * slot),
                (0.022, 0.06, 0.004), wood, 0.0006)
    box("Crate label", (x, 0.99, 0.111), (0.145, 0.039, 0.003), ivory, 0.002)
save("bench_chronometer")

# Receiver registration face and the standalone geometry continuing along its optical axis.
for y in (-0.185, 0.185):
    box("Guide", (0, y, -0.026), (0.426, 0.022, 0.064), wood, 0.002)
    box("Guide lip", (0, y, 0.017), (0.432, 0.016, 0.021), brass, 0.001)
for x, y in ((-0.169, -0.197), (0, 0.202), (0.169, -0.197)):
    cylinder("Register screw", (x, y, 0.031), 0.007, 0.008, brass, 0.0006, upright=False)
    box("Screw slot", (x, y, 0.0354), (0.009, 0.0013, 0.001), iron, 0)
box("Timber breech", (0, 0, -0.085), (0.427, 0.426, 0.092), wood, 0.004)
cylinder("Shutter bearing", (0.238, -0.11, 0.005), 0.017, 0.035, iron, upright=False)
release = pivot("ShutterRelease", (0.238, -0.11, 0.023))
cylinder("Shutter button", (0, 0, 0), 0.015, 0.024, brass, 0.002, release, upright=False)
for z in (-0.8, -2.12):
    cylinder("Black painted steel", (0, 0, z), 0.175, 1.32, iron, 0.002, upright=False)
    cylinder("Tube flange", (0, 0, z + 0.655), 0.202, 0.035, iron, 0.002, upright=False)
    for i in range(10):
        angle = math.tau * i / 10
        cylinder("Flange bolt", (0.19 * math.sin(angle), 0.19 * math.cos(angle), z + 0.679),
                 0.006, 0.011, iron, 0.0005, upright=False, sides=6)
    box("Packing case", (0, -0.723, z - 0.19), (0.63, 0.74, 0.52), wood, 0.004)
    for x in (-0.098, 0.098):
        block = box("Tube support", (x, -0.24, z - 0.19), (0.12, 0.22, 0.24), wood, 0.002)
        block.rotation_euler.y = math.copysign(math.pi / 5, x)
box("Coelostat pier", (0, -0.63, -3.25), (0.58, 0.91, 0.59), stone, 0.006)
for x in (-0.23, 0.23):
    box("Coelostat bearing post", (x, -0.066, -3.25), (0.045, 0.26, 0.063), iron)
for z in (-0.42, -2.95):
    for x in (-0.78, 0.82):
        box("Canvas hut upright", (x, -0.015, z), (0.055, 2.22, 0.055), wood, 0.002)
box("Canvas roof", (0.02, 1.095, -1.6), (1.71, 0.012, 2.59), canvas)
cell = cylinder("Mirror cell", (0, 0.005, -3.25), 0.215, 0.028, iron)
mirror = cylinder("16-inch silvered glass", (0, 0.017, -3.233), 0.2032, 0.012, silver)
cell.rotation_euler.x = mirror.rotation_euler.x = -0.87
save("breech_receiver")


def sound(name, length, modes, grit, strikes):
    rng = random.Random(name)
    rate = 24000
    samples = []
    for i in range(round(length * rate)):
        t = i / rate
        sample = 0.0
        for strike in strikes:
            age = t - strike
            if age >= 0:
                sample += sum(a * math.sin(math.tau * f * age) * math.exp(-age * d)
                              for f, a, d in modes)
                sample += rng.uniform(-1, 1) * grit * math.exp(-age * 86)
        sample *= min(1.0, i / 12, (length - t) * 150)
        samples.append(round(max(-1.0, min(1.0, sample)) * 32767))
    with wave.open(str(OUT / (name + ".wav")), "wb") as stream:
        stream.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        stream.writeframes(struct.pack(f"<{len(samples)}h", *samples))


sound("tick", 0.055, ((2850, 0.31, 210), (790, 0.21, 160)), 0.10, (0,))
sound("holder", 0.21, ((165, 0.40, 39), (460, 0.16, 55), (2950, 0.20, 150)), 0.18, (0, 0.064))
sound("slide", 0.22, ((910, 0.16, 42), (2410, 0.29, 130)), 0.26, (0, 0.021, 0.081))
sound("shutter", 0.08, ((1420, 0.29, 110), (3910, 0.18, 205)), 0.13, (0,))
