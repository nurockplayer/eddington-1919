"""Meter-scale turned, milled and cast parts for the orrery."""
import math

import bpy
from mathutils import Vector

TAU = math.tau


def mount(name, parent=None, at=(0, 0, 0)):
    pivot = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(pivot)
    pivot.parent = parent
    pivot.location = at
    return pivot


def eased(part, width):
    bevel = part.modifiers.new("Broken edges", "BEVEL")
    bevel.width = width
    bevel.segments = 2
    bevel.harden_normals = True
    return part


def mesh(name, vertices, faces, material, parent, at=(0, 0, 0)):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    part = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(part)
    part.parent = parent
    part.location = at
    data.materials.append(material)
    uv = data.uv_layers.new().data
    for polygon in data.polygons:
        axis = max(range(3), key=lambda i: abs(polygon.normal[i]))
        u, v = ((1, 2), (0, 2), (0, 1))[axis]
        for index in polygon.loop_indices:
            point = vertices[data.loops[index].vertex_index]
            uv[index].uv = (0.5 + point[u] / 0.55, 0.5 + point[v] / 0.55)
    return part


def press(name, outline, z, height, material, parent, at=(0, 0, 0), bevel=0.00065):
    n = len(outline)
    vertices = [(x, y, h) for h in (z, z + height) for x, y in outline]
    faces = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return eased(mesh(name, vertices, faces, material, parent, at), bevel)


def strip(name, contours, material, parent, at=(0, 0, 0), planar=(), smooth=True):
    n = len(contours[0])
    vertices = [point for contour in contours for point in contour]
    faces = []
    for row in range(len(contours)):
        lo, hi = row * n, ((row + 1) % len(contours)) * n
        faces.extend((lo + j, lo + (j + 1) % n, hi + (j + 1) % n, hi + j) for j in range(n))
    part = mesh(name, vertices, faces, material, parent, at)
    uv = part.data.uv_layers.active.data
    for polygon in part.data.polygons:
        row, segment = divmod(polygon.index, n)
        if row not in planar:
            u = segment / n
            next_u = (segment + 1) / n
            for index, coordinates in zip(polygon.loop_indices, ((u, 0), (next_u, 0), (next_u, 1), (u, 1))):
                uv[index].uv = coordinates
            polygon.use_smooth = smooth
    return part


def turned(name, profile, material, parent, at=(0, 0, 0), n=96):
    angles = [TAU * i / n for i in range(n)]
    contours = [[(r * math.cos(t), r * math.sin(t), z) for t in angles] for r, z in profile]
    planar = [i for i, (_, z) in enumerate(profile) if z == profile[(i + 1) % len(profile)][1]]
    return strip(name, contours, material, parent, at, planar)


def band(name, inner, outer, bottom, top, chamfer, material, parent, at=(0, 0, 0), n=96):
    c = chamfer
    return turned(name, [(inner+c, bottom), (outer-c, bottom), (outer, bottom+c),
                         (outer, top-c), (outer-c, top), (inner+c, top),
                         (inner, top-c), (inner, bottom+c)], material, parent, at, n)


def bar(name, start, end, width, z, height, material, parent):
    direction = Vector(end) - Vector(start)
    side = Vector((-direction.y, direction.x)).normalized() * width / 2
    return press(name, [start-side, end-side, end+side, start+side], z, height, material, parent)


def cylinder(name, radius, bottom, top, bevel, material, parent, at=(0, 0, 0), n=64):
    bpy.ops.mesh.primitive_cylinder_add(vertices=n, radius=radius, depth=top-bottom)
    part = bpy.context.object
    part.name = name
    part.parent = parent
    x, y, z = at
    part.location = (x, y, z + (top + bottom) / 2)
    part.data.materials.append(material)
    for polygon in part.data.polygons:
        polygon.use_smooth = len(polygon.vertices) == 4
    return eased(part, bevel)


def ball(name, radius, at, material, parent):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=radius)
    part = bpy.context.object
    part.name = name
    part.parent = parent
    part.location = at
    part.data.materials.append(material)
    for polygon in part.data.polygons:
        polygon.use_smooth = True
    return part


def screw(name, r, at, material, parent, angle=0):
    cylinder(name + " shoulder", r, -0.0015, 0.0008, 0.0003, material, parent, at, n=32)
    edge = math.asin(0.0007 / r)
    for side in (0, math.pi):
        angles = [angle+side+edge+(math.pi-2*edge)*j/14 for j in range(15)]
        cap = [(r * math.cos(t), r * math.sin(t)) for t in angles]
        press(name + " slotted head", cap, 0, 0.0019, material, parent, at, bevel=0.00032)


def gearwheel(name, teeth, z, material, parent, phase=0):
    module = 0.0027
    step = TAU / teeth
    pitch = teeth * module / 2
    root = pitch - 1.20 * module
    tip = pitch + module
    web = root - min(0.009, root * 0.37)
    # Approximate the working involute with three radii per tooth flank.
    flank = ((-0.5, root), (-0.34, root), (-0.25, pitch), (-0.15, tip),
             (0.15, tip), (0.25, pitch), (0.34, root))
    teeth_profile = [(phase + step*(i + t), r) for i in range(teeth) for t, r in flank]
    sections = ((-0.0031, web, 0), (-0.0031, 0, 0.00048), (-0.00262, 0, 0),
                (0.00262, 0, 0), (0.0031, 0, 0.00048), (0.0031, web, 0))
    contours = [[((fixed or r-inset)*math.cos(a), (fixed or r-inset)*math.sin(a), z+h)
                 for a, r in teeth_profile] for h, fixed, inset in sections]
    strip(name + " cut teeth", contours, material, parent, planar=(0, 4), smooth=False)
    hub = min(0.015, web * 0.68)
    cylinder(name + " hub", hub, z-0.006, z+0.006, 0.001, material, parent)
    for i in range(3 if teeth < 30 else 5):
        axis = Vector((math.cos(i * TAU / 5), math.sin(i * TAU / 5))) if teeth >= 30 else Vector((math.cos(i * TAU / 3), math.sin(i * TAU / 3)))
        bar(name + " spoke", axis * (hub-0.002), axis * (web+0.0025),
            min(0.009, hub), z-0.0024, 0.0048, material, parent)


def knurl(parent, x, y, z, material):
    count = 72
    heights = (0, 0.001, 0.004, 0.007, 0.010, 0.013, 0.016, 0.019, 0.020)
    vertices = []
    for row, height in enumerate(heights):
        for j in range(count):
            t = TAU * (j + (row % 2) * 0.5) / count
            radius = 0.0105 + (0.00065 if 0 < row < len(heights)-1 and j % 2 else 0)
            vertices.append((radius * math.cos(t), radius * math.sin(t), height))
    faces = []
    for row in range(len(heights)-1):
        for j in range(count):
            a, b = row*count+j, row*count+(j+1) % count
            c, d = a+count, b+count
            faces.extend(((a, b, c), (b, d, c)) if row % 2 == 0 else ((a, b, d), (a, d, c)))
    return mesh("Cross-cut crank grip", vertices, faces, material, parent, (x, y, z))
