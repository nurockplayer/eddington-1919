"""Generate the metre-scale key and register for the Act 4 bench."""
import math
import sys
from collections import defaultdict
from pathlib import Path

import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system = 'METRIC'
parts = defaultdict(list)


def xyz(point):
    """Use the same axes in this drawing and the exported Godot scene."""
    x, y, z = point
    return Vector((x, -z, y))


def group(name, point):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = xyz(point)
    return obj


def finish(name, srgb, metallic, roughness, coat=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes['Principled BSDF']
    rgb = tuple(((channel / 255 + .055) / 1.055) ** 2.4 for channel in srgb)
    bsdf.inputs['Base Color'].default_value = (*rgb, 1)
    bsdf.inputs['Metallic'].default_value = metallic
    bsdf.inputs['Roughness'].default_value = roughness
    bsdf.inputs['Coat Weight'].default_value = coat
    bsdf.inputs['Coat Roughness'].default_value = .28
    return mat


def mount(obj, pos, mat, parent):
    obj.parent = parent
    obj.location = xyz(pos) - parent.location
    obj.data.materials.append(mat)
    parts[parent, mat].append(obj)
    return obj


def box(pos, size, edge, mat, parent):
    x, y, z = (s / 2 for s in size)
    verts = [xyz((i * x, j * y, k * z))
             for i, j, k in [(-1, -1, -1), (-1, -1, 1), (-1, 1, -1), (-1, 1, 1),
                             (1, -1, -1), (1, -1, 1), (1, 1, -1), (1, 1, 1)]]
    faces = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4),
             (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    obj = mesh(verts, [face[::-1] for face in faces], pos, mat, parent)
    bevel = obj.modifiers.new('Machined edges', 'BEVEL')
    bevel.width = edge
    bevel.segments = 4
    bevel.harden_normals = True
    obj.modifiers.new('Weighted normals', 'WEIGHTED_NORMAL')
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    bpy.ops.object.modifier_apply(modifier=obj.modifiers[0].name)
    return obj


def mesh(verts, faces, pos, mat, parent):
    data = bpy.data.meshes.new(mat.name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(mat.name, data)
    bpy.context.collection.objects.link(obj)
    return mount(obj, pos, mat, parent)


def turned(pos, profile, mat, parent, axis=(0, 1, 0), knurl=False):
    segments = 96
    verts = []
    for h, r in profile:
        for i in range(segments):
            angle = math.tau * i / segments
            radius = r * (.967 if knurl and i % 2 else 1)
            verts.append(Vector((radius * math.cos(angle), radius * math.sin(angle), h)))
    last = (len(profile) - 1) * segments
    faces = [tuple(reversed(range(segments))), tuple(range(last, last + segments))]
    for start in range(0, last, segments):
        for i in range(segments):
            a, b = start + i, start + (i + 1) % segments
            faces.append((a, b, b + segments, a + segments))
    obj = mesh(verts, faces, pos, mat, parent)
    obj.rotation_mode = 'QUATERNION'
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(xyz(axis))
    for face in list(obj.data.polygons)[2:]:
        face.use_smooth = True
    return obj


def ring(pos, radius, width, mat, parent, axis=(0, 1, 0), knurl=False):
    e = min(.00065, width * .20)
    return turned(pos, [(-width / 2, radius - e), (-width / 2 + e, radius),
                        (width / 2 - e, radius), (width / 2, radius - e)],
                  mat, parent, axis, knurl)


def screw(pos, size, parent):
    ring(pos, size, .0017, steel, parent)
    x, y, z = pos
    slot = box((x, y + .00086, z), (.001, .00018, size * 1.65), .00006, iron, parent)
    slot.rotation_euler.z = x * 71 + z * 42


def coil(parent):
    pos = (0, .018, .011)
    verts, faces = [], []
    turns, samples, sides = 7, 224, 12
    for i in range(samples + 1):
        t = i / samples
        angle = math.tau * turns * t
        for side in range(sides):
            phase = math.tau * side / sides
            radius = .0072 + .0009 * math.cos(phase)
            verts.append(xyz((radius * math.cos(angle), .035 * t + .0009 * math.sin(phase),
                              radius * math.sin(angle))))
            if i < samples:
                a, b = i * sides + side, i * sides + (side + 1) % sides
                faces.append((a, b, b + sides, a + sides))
    obj = mesh(verts, faces, pos, steel, parent)
    for face in obj.data.polygons:
        face.use_smooth = True


iron = finish('Japanned cast iron', (35, 35, 33), .22, .43, .15)
brass = finish('Lacquered brass', (190, 150, 85), .86, .34, .28)
steel = finish('Blued spring steel', (102, 112, 120), .81, .34)
silver = finish('Silver contacts', (203, 199, 185), .87, .23)
ebonite = finish('Ebonite', (29, 26, 22), .02, .33, .14)
paper = finish('Wound rag paper', (174, 150, 110), 0, .86)

bed = group('KeyBed', (0, 0, 0))
lever = group('Lever', (0, .061, -.031))
spring = group('Spring', (0, .018, .011))
register = group('Register', (.127, 0, 0))
reel = group('Reel', (.127, .063, -.036))

box((0, .009, 0), (.096, .016, .179), .006, iron, bed)
box((0, .017, -.002), (.083, .007, .164), .0028, iron, bed)
for x in (-.036, .036):
    for z in (-.071, .071):
        ring((x, .002, z), .009, .004, ebonite, bed)
        screw((x, .021, z), .0045, bed)
for x in (-.027, .027):
    box((x, .041, -.031), (.016, .041, .026), .003, brass, bed)
    ring((x * 1.39, .061, -.031), .007, .008, brass, bed, (1, 0, 0), True)
    ring((x, .026, -.069), .009, .011, ebonite, bed)
    ring((x, .038, -.069), .0038, .018, steel, bed)
    ring((x, .047, -.069), .007, .006, brass, bed, knurl=True)
    screw((x, .051, -.069), .0038, bed)
ring((0, .024, .026), .012, .007, ebonite, bed)
ring((0, .034, .026), .006, .014, brass, bed)
ring((0, .042, .026), .0046, .002, silver, bed)
ring((0, .020, .011), .009, .004, brass, bed)
coil(spring)

box((0, .061, .004), (.019, .012, .142), .0023, brass, lever)
ring((0, .061, -.031), .004, .065, steel, lever, (1, 0, 0))
ring((0, .052, .026), .003, .007, brass, lever)
ring((0, .048, .026), .0045, .002, silver, lever)
ring((0, .071, .074), .008, .011, brass, lever)
turned((0, .075, .074), [(0, .010), (.003, .012), (.006, .020), (.010, .023),
                         (.015, .023), (.018, .021), (.020, .017), (.021, .008)],
       ebonite, lever)

box((.127, .008, -.003), (.113, .015, .158), .004, iron, register)
box((.127, .020, .024), (.062, .016, .088), .003, brass, register)
box((.127, .028, .030), (.026, .003, .077), .001, steel, register)
for x in (.094, .160):
    box((x, .036, -.036), (.009, .049, .032), .002, brass, register)
    ring((x, .063, -.036), .009, .011, brass, register, (1, 0, 0))
    for z in (-.061, .055):
        screw((x, .018, z), .0045, register)
for z in (.008, .038):
    for x in (.104, .150):
        box((x, .035, z), (.009, .017, .015), .0016, brass, register)
    ring((.127, .037, z), .006, .052, steel, register, (1, 0, 0))
    ring((.127, .037, z), .0055, .020, ebonite, register, (1, 0, 0))

ring((.127, .063, -.036), .004, .082, steel, reel, (1, 0, 0))
ring((.127, .063, -.036), .030, .016, paper, reel, (1, 0, 0))
for x in (.114, .140):
    ring((x, .063, -.036), .033, .0028, brass, reel, (1, 0, 0))
    ring((x, .063, -.036), .013, .006, brass, reel, (1, 0, 0))
    for i in range(6):
        angle = math.tau * i / 6
        ring((x + (-.0015 if x < .127 else .0015), .063 + .023 * math.cos(angle),
              -.036 + .023 * math.sin(angle)), .0014, .001, steel, reel, (1, 0, 0))
ring((.086, .063, -.036), .006, .004, brass, reel, (1, 0, 0), True)

# Combine static detail into one mesh per finish and moving assembly.
for (parent, mat), objects in parts.items():
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    objects[0].name = f'{parent.name} {mat.name}'

output = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB')
