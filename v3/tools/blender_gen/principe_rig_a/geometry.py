"""Metric mesh primitives, with UVs and geometric edge breaks."""

from math import cos, sin, tau

import bpy
from mathutils import Vector


def mesh(name, vertices, faces, mat, at, parent):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    data.materials.append(mat)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = at
    return obj


def prism(name, outline, depth, at, mat, parent, bevel=.002):
    """Extrude a counterclockwise local XY outline along Z."""
    count = len(outline)
    vertices = [(x, y, z) for z in (-depth / 2, depth / 2) for x, y in outline]
    faces = [tuple(reversed(range(count))), tuple(range(count, count * 2))]
    faces.extend((i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count))
    obj = mesh(name, vertices, faces, mat, at, parent)
    uv = obj.data.uv_layers.new()
    span = Vector(tuple(max(v[i] for v in vertices) - min(v[i] for v in vertices) for i in range(3)))
    offset = (sum(at) + len(bpy.data.objects) * .073) % 1
    for face in obj.data.polygons:
        across = max(range(3), key=lambda i: abs(face.normal[i]))
        u, v = sorted((i for i in range(3) if i != across), key=lambda i: -span[i])
        for loop in face.loop_indices:
            point = vertices[obj.data.loops[loop].vertex_index]
            uv.data[loop].uv = (point[u] * 2 + offset, point[v] * 2 + offset)
    if bevel:
        edges = obj.modifiers.new("Rounded edges", 'BEVEL')
        edges.width = bevel
        edges.segments = 3
    return obj


def block(name, size, at, mat, parent, bevel=.002):
    x, y, z = (value / 2 for value in size)
    return prism(name, [(-x, -y), (x, -y), (x, y), (-x, y)], z * 2, at, mat, parent, bevel)


def beam(name, a, b, width, depth, mat, parent, bevel=.002):
    a, b = Vector(a), Vector(b)
    obj = block(name, (width, depth, (b - a).length), (a + b) / 2, mat, parent, bevel)
    orient(obj, b - a)
    return obj


def orient(obj, axis):
    obj.rotation_mode = 'QUATERNION'
    obj.rotation_quaternion = Vector(axis).to_track_quat('Z', 'Y')


def lathe(name, profile, at, mat, parent, axis, sides):
    vertices = [(r * cos(tau * i / sides), r * sin(tau * i / sides), z)
                for r, z in profile for i in range(sides)]
    faces, strips = [], []
    for j, (radius, z) in enumerate(profile):
        next_j = (j + 1) % len(profile)
        next_radius, next_z = profile[next_j]
        if not (radius or next_radius):
            continue
        for i in range(sides):
            n = (i + 1) % sides
            corners = [j * sides + i, j * sides + n, next_j * sides + n, next_j * sides + i]
            if not radius:
                corners.pop(0)
            if not next_radius:
                corners.pop()
            faces.append(corners)
            strips.append((i, j, z != next_z))
    obj = mesh(name, vertices, faces, mat, at, parent)
    uv = obj.data.uv_layers.new()
    for face, (i, j, side) in zip(obj.data.polygons, strips):
        face.use_smooth = side
        for loop in face.loop_indices:
            row, col = divmod(obj.data.loops[loop].vertex_index, sides)
            x, y, z = vertices[row * sides + col]
            if side:
                u = (i if col == i else i + 1) * tau * max(profile[j][0], profile[(j + 1) % len(profile)][0]) / sides
                uv.data[loop].uv = (u * 2, z * 2)
            else:
                uv.data[loop].uv = (x * 2 + .5, y * 2 + .5)
    orient(obj, axis)
    return obj


def ring(name, outer, inner, depth, at, mat, parent, axis=(0, 0, 1), bevel=.002, sides=64):
    z = depth / 2
    b = min(bevel, z / 2, (outer - inner) / 3 if inner else outer / 3)
    profile = [(outer - b, -z), (outer, -z + b), (outer, z - b), (outer - b, z)]
    if inner:
        profile.extend([(inner + b, z), (inner, z - b), (inner, -z + b), (inner + b, -z)])
    else:
        profile.extend([(0, z), (0, -z)])
    return lathe(name, profile, at, mat, parent, axis, sides)


def shaft(name, a, b, radius, mat, parent, sides=24):
    a, b = Vector(a), Vector(b)
    return ring(name, radius, 0, (b - a).length, (a + b) / 2, mat, parent, b - a, sides=sides)


def pivot(name, at=(0, 0, 0), parent=None):
    node = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(node)
    node.parent = parent
    node.location = at
    return node
