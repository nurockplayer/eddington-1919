"""Build the Act 2 hero props with Blender's built-in glTF exporter."""

import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector


TAU = math.tau
OUTPUT = Path(sys.argv[sys.argv.index("--") + 1])


def metal(name, color, metallic, roughness, alpha=1.0):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    principled = material.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = (*color, 1.0)
    principled.inputs["Metallic"].default_value = metallic
    principled.inputs["Roughness"].default_value = roughness
    principled.inputs["Alpha"].default_value = alpha
    material.surface_render_method = 'DITHERED'
    return material


def mount(name, parent=None, at=(0, 0, 0)):
    joint = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(joint)
    joint.parent = parent
    joint.location = at
    return joint


def finish(obj, name, material, parent, at):
    obj.name = name
    obj.parent = parent
    obj.location = at
    obj.data.materials.append(material)
    return obj


def bevel(obj, width):
    edge = obj.modifiers.new("Machined edge", 'BEVEL')
    edge.width = width
    edge.segments = 3
    edge.harden_normals = True
    normals = obj.modifiers.new("Face normals", 'WEIGHTED_NORMAL')
    normals.keep_sharp = True


def block(name, at, size, material, parent=None, edge=0.002):
    bpy.ops.mesh.primitive_cube_add(size=1)
    obj = bpy.context.object
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bevel(obj, edge)
    return finish(obj, name, material, parent, at)


def turn(name, at, profile, material, parent=None, sides=96):
    """A closed turned profile with a continuous longitudinal UV seam."""
    points = [(radius * math.cos(TAU * i / sides), radius * math.sin(TAU * i / sides), z)
              for i in range(sides) for radius, z in profile]
    width = len(profile)
    faces = []
    for i in range(sides):
        for j in range(width):
            k = (j + 1) % width
            following = ((i + 1) % sides) * width
            faces.append((i * width + j, following + j, following + k, i * width + k))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    uv = mesh.uv_layers.new(name="Surface")
    for polygon in mesh.polygons:
        i, j = divmod(polygon.index, width)
        polygon.use_smooth = True
        corners = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
        for loop_index, (u, v) in zip(polygon.loop_indices, corners):
            uv.data[loop_index].uv = (u / sides, v / width)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish(obj, name, material, parent, at)


def ring(name, at, inner, outer, depth, material, parent=None):
    edge = min(0.002, (outer - inner) * 0.24, depth * 0.24)
    low, high = -depth / 2, depth / 2
    profile = [(inner + edge, low), (outer - edge, low), (outer, low + edge),
               (outer, high - edge), (outer - edge, high), (inner + edge, high),
               (inner, high - edge), (inner, low + edge)]
    return turn(name, at, profile, material, parent)


def pin(name, at, radius, depth, material, parent=None, sides=48):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=depth)
    obj = bpy.context.object
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    bevel(obj, min(radius, depth) * 0.15)
    return finish(obj, name, material, parent, at)


def rod(name, start, end, radius, material, parent=None):
    axis = Vector(end) - Vector(start)
    obj = pin(name, (Vector(start) + Vector(end)) / 2, radius, axis.length, material, parent)
    obj.rotation_euler = axis.to_track_quat('Z', 'Y').to_euler()
    return obj


def porthole(brass, edge, iron):
    root = mount("PortIronwork")
    ring("Bedding", (0, 0, -0.015), 0.314, 0.384, 0.031, iron, root)
    ring("Cast flange", (0, 0, 0.008), 0.316, 0.380, 0.028, brass, root)
    ring("Roll rim", (0, 0, 0.029), 0.309, 0.344, 0.032, edge, root)
    ring("Deep reveal", (0, 0, -0.045), 0.308, 0.324, 0.10, brass, root)
    ring("Gasket", (0, 0, 0.045), 0.307, 0.314, 0.006, iron, root)
    ring("Turned bead", (0, 0, 0.047), 0.315, 0.319, 0.004, edge, root)
    for i in range(16):
        angle = TAU * i / 16
        x, y = 0.362 * math.cos(angle), 0.362 * math.sin(angle)
        pin("Hex bolt", (x, y, 0.026), 0.009, 0.009, edge, root, sides=6)
    for angle in (0.74, 2.65, 4.89):
        hinge = mount("Swing bolt", root, (0.337 * math.cos(angle),
                                                 0.337 * math.sin(angle), 0.046))
        hinge.rotation_euler.z = angle
        pin("Threaded dog", (0, 0, 0.012), 0.008, 0.040, iron, hinge)
        pin("Wing nut boss", (0, 0, 0.027), 0.013, 0.012, brass, hinge)
        for side in (-1, 1):
            wing = block("Wing", (0, side * 0.016, 0.027), (0.014, 0.025, 0.008),
                         edge, hinge, 0.0038)
            wing.rotation_euler.x = side * 0.28


def cabin_lamp(brass, edge, iron, glass):
    block("Mounting plate", (0, 0.230, 0.003), (0.15, 0.025, 0.19), iron, edge=0.005)
    for side in (-1, 1):
        pin("Mount fastener", (0, 0.212, side * 0.066), 0.009, 0.010,
            edge, sides=8).rotation_euler.x = math.pi / 2
        rod("Bracket", (side * 0.114, 0.033, 0.006),
            (side * 0.055, 0.214, -0.040), 0.012, brass)
        rod("Trunnion", (side * 0.098, 0, 0), (side * 0.126, 0.036, 0.006), 0.011, edge)
    outer = mount("OuterGimbal")
    ring("Outer gimbal ring", (0, 0, 0), 0.102, 0.118, 0.012, brass, outer)
    inner = mount("InnerGimbal", outer)
    ring("Inner gimbal ring", (0, 0, 0), 0.084, 0.100, 0.010, edge, inner)
    for side in (-1, 1):
        rod("Inner trunnion", (0, side * 0.082, 0), (0, side * 0.116, 0), 0.007, iron, inner)
    turn("Spun oil reservoir", (0, 0, 0),
         [(0.001, -0.104), (0.053, -0.104), (0.064, -0.094), (0.071, -0.070),
          (0.073, -0.045), (0.068, -0.025), (0.043, -0.010), (0.001, -0.010)], brass, inner)
    ring("Burner collar", (0, 0, 0), 0.040, 0.084, 0.014, edge, inner)
    pin("Wick socket", (0, 0, 0.022), 0.021, 0.035, iron, inner)
    turn("Chimney", (0, 0, 0),
         [(0.033, 0.011), (0.049, 0.032), (0.050, 0.051), (0.043, 0.073),
          (0.030, 0.092), (0.028, 0.160), (0.025, 0.160), (0.026, 0.091),
          (0.045, 0.051), (0.044, 0.034), (0.030, 0.011)], glass, inner)
    turn("Vented cap", (0, 0, 0.167), [(0.023, -0.016), (0.068, -0.016),
         (0.070, -0.012), (0.053, -0.002), (0.036, 0.020), (0.025, 0.023)], brass, inner)
    for i in range(12):
        angle = TAU * i / 12
        vent = block("Vent", (0.052 * math.cos(angle), 0.052 * math.sin(angle), 0.168),
                     (0.014, 0.003, 0.002), iron, inner, 0.0005)
        vent.rotation_euler = (0, -0.55, angle)


def dividers(brass, edge, steel):
    hinge = (0, 0.065, 0.015)
    pin("Hinge", hinge, 0.018, 0.014, brass)
    pin("Pivot screw", (0, 0.065, 0.025), 0.008, 0.007, steel)
    block("Screw slot", (0, 0.065, 0.029), (0.012, 0.0015, 0.001), steel, edge=0.0002)
    for side in (-1, 1):
        leg = block("Tapered leg", (side * 0.023, 0.006, 0.014),
                    (0.012, 0.126, 0.010), brass, edge=0.003)
        leg.rotation_euler.z = side * 0.35
        turn("Steel point", (side * 0.052, -0.078, 0.014),
             [(0.0002, -0.026), (0.0044, 0.011), (0.004, 0.021), (0.0002, 0.021)],
             steel, sides=48).rotation_euler = (-math.pi / 2, side * 0.35, 0)
    rod("Adjustment screw", (-0.040, -0.035, 0.017), (0.040, -0.035, 0.017), 0.0032, steel)
    ring("Thumb wheel", (0, -0.035, 0.017), 0.0028, 0.010, 0.010,
         edge).rotation_euler.y = math.pi / 2
    for i in range(28):
        angle = TAU * i / 28
        rib = block("Thumb wheel knurl", (0, -0.035 + 0.010 * math.sin(angle),
                    0.017 + 0.010 * math.cos(angle)), (0.009, 0.001, 0.001), steel, edge=0.0003)
        rib.rotation_euler.x = -angle


def comparator(brass, edge, iron, glass):
    block("Japanned base", (0, 0, 0.023), (0.446, 0.470, 0.042), iron, edge=0.007)
    block("Brass plinth", (0, 0, 0.046), (0.426, 0.452, 0.013), brass)
    for x in (-0.178, 0.178):
        block("Plate edge", (x, 0, 0.062), (0.024, 0.376, 0.017), iron)
    for y in (-0.181, 0.181):
        block("Guide rail", (0, y, 0.069), (0.420, 0.016, 0.018), brass)
        rod("Rail crown", (-0.199, y, 0.078), (0.199, y, 0.078), 0.0022, edge)
        for x in (-0.194, 0.194):
            pin("Rail screw", (x, y, 0.079), 0.005, 0.004, iron, sides=8)
    block("Vernier track", (0, -0.209, 0.059), (0.387, 0.042, 0.012), edge)
    for i in range(-30, 31):
        tick = 0.009 if i % 5 == 0 else 0.0045
        block("Graduation", (i * 0.0055, -0.221 + tick / 2, 0.0653),
              (0.00085, tick, 0.0005), iron, edge=0.0001)
    carriage = mount("Carriage")
    for y in (-0.180, 0.180):
        block("Sliding shoe", (0, y, 0.085), (0.086, 0.029, 0.016), brass)
    ring("Lens cell", (0, 0, 0.078), 0.162, 0.178, 0.022, brass, carriage)
    ring("Retaining lip", (0, 0, 0.088), 0.162, 0.166, 0.004, edge, carriage)
    radius = 0.164
    steps = 20
    upper = [(radius * i / steps, 0.076 + 0.020 * (1.0 - (i / steps) ** 2))
             for i in range(steps, 0, -1)]
    profile = [(0.00001, 0.070), (radius, 0.070), *upper, (0.00001, 0.096)]
    turn("Glass", (0, 0, 0), profile, glass, carriage, sides=128)
    selector = mount("Selector")
    block("Vernier slide", (0, -0.196, 0.069), (0.056, 0.024, 0.008), brass, selector)
    for i in range(-4, 5):
        block("Vernier incision", (i * 0.0046, -0.205, 0.0732),
              (0.0008, 0.005, 0.0005), iron, selector, edge=0.00012)
    rod("Selector stem", (0, -0.199, 0.071), (0, -0.213, 0.111), 0.007, edge, selector)
    pin("Grip", (0, -0.218, 0.120), 0.016, 0.019, brass, selector)
    for i in range(32):
        angle = TAU * i / 32
        rib = block("Grip knurl", (0.0156 * math.cos(angle), -0.218 + 0.0156 * math.sin(angle),
                    0.120), (0.0016, 0.0011, 0.014), edge, selector, edge=0.00035)
        rib.rotation_euler.z = angle


def export(name, build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    brass = metal("Lacquered brass", (0.38, 0.27, 0.127), 0.74, 0.33)
    edge = metal("Turned brass", (0.49, 0.38, 0.206), 0.77, 0.25)
    iron = metal("Japanned iron", (0.031, 0.032, 0.033), 0.20, 0.44)
    steel = metal("Blued steel", (0.085, 0.10, 0.113), 0.82, 0.29)
    glass = metal("Clear optical glass", (0.70, 0.79, 0.80), 0.0, 0.13, 0.12)
    build(brass, edge, iron, steel, glass)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / f"{name}.glb"), export_format='GLB',
                              export_apply=True, export_cameras=False, export_lights=False)


OUTPUT.mkdir(parents=True, exist_ok=True)
export("porthole", lambda brass, edge, iron, _steel, _glass: porthole(brass, edge, iron))
export("cabin_lamp", lambda brass, edge, iron, _steel, glass: cabin_lamp(brass, edge, iron, glass))
export("dividers", lambda brass, edge, _iron, steel, _glass: dividers(brass, edge, steel))
export("comparator", lambda brass, edge, iron, _steel, glass: comparator(brass, edge, iron, glass))
