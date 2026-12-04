"""Mesh construction in metres, with a 0.5 m material repeat."""

from math import cos, pi, sin

import bpy
from mathutils import Vector


def group(name, position=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent, obj.location = parent, position
    return obj


def mesh(name, verts, faces, mat, parent, position=(0, 0, 0), uvs=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent, obj.location = parent, position
    data.materials.append(mat)
    uv = data.uv_layers.new(name="UVMap")
    # Small offsets vary the portion of the same grain tile used on each part.
    offset = sum((i + 1) * ord(c) for i, c in enumerate(name)) % 101 / 101
    for face in data.polygons:
        drop = max(range(3), key=lambda axis: abs(face.normal[axis]))
        axes = [axis for axis in range(3) if axis != drop]
        axes.sort(key=lambda axis: -sum(data.vertices[i].co[axis] ** 2 for i in face.vertices))
        for i, loop in enumerate(face.loop_indices):
            v = data.vertices[data.loops[loop].vertex_index].co
            u, w = uvs[face.index][i] if uvs else (v[axes[0]], v[axes[1]])
            uv.data[loop].uv = (u * 2 + offset, w * 2 + offset * .61)
    return obj


def bevel(obj, width):
    mod = obj.modifiers.new("Machined or worn edges", "BEVEL")
    mod.width, mod.segments = width, 2
    mod = obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    mod.keep_sharp = True
    return obj


def block(name, pos, size, mat, parent, edge=.003):
    x, y, z = (side / 2 for side in size)
    verts = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
             (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    faces = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
             (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return bevel(mesh(name, verts, faces, mat, parent, pos), edge)


def lathe(name, pos, contour, mat, parent, axis=(0, 0, 1), sides=64, smooth=True):
    """Contour progresses around the cross-section as (radius, axial distance)."""
    verts, faces, uvs, smooth_faces = [], [], [], []
    for radius, z in contour:
        verts.extend((radius * cos(2 * pi * i / sides), radius * sin(2 * pi * i / sides), z)
                     for i in range(sides))
    for index, (r0, z0) in enumerate(contour):
        nxt = (index + 1) % len(contour)
        r1, z1 = contour[nxt]
        for i in range(sides):
            j = (i + 1) % sides
            face = (index * sides + i, index * sides + j, nxt * sides + j, nxt * sides + i)
            if r0 == r1 == 0:
                continue
            if z0 == z1:
                coords = [(verts[v][0], verts[v][1]) for v in face]
            else:
                run = pi * (r0 + r1) / sides
                coords = [(run * i, z0), (run * (i + 1), z0), (run * (i + 1), z1), (run * i, z1)]
            if r0 == 0 or r1 == 0:
                picks = (0, 2, 3) if r0 == 0 else (0, 1, 2)
                face, coords = tuple(face[k] for k in picks), [coords[k] for k in picks]
            faces.append(face)
            uvs.append(coords)
            smooth_faces.append(smooth and z0 != z1)
    obj = mesh(name, verts, faces, mat, parent, pos, uvs)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized())
    for poly, smoothing in zip(obj.data.polygons, smooth_faces):
        poly.use_smooth = smoothing
    return obj


def disc(name, pos, radius, depth, mat, parent, axis=(0, 0, 1), sides=64):
    edge = min(depth * .22, radius * .14, .002)
    h = depth / 2
    profile = [(0, -h), (radius - edge, -h), (radius, -h + edge),
               (radius, h - edge), (radius - edge, h), (0, h)]
    return lathe(name, pos, profile, mat, parent, axis, sides, sides > 8)


def ring(name, pos, outer, inner, depth, mat, parent, axis=(0, 0, 1)):
    edge = min((outer - inner) * .23, depth * .23, .002)
    h = depth / 2
    contour = [(inner + edge, -h), (outer - edge, -h), (outer, -h + edge),
               (outer, h - edge), (outer - edge, h), (inner + edge, h),
               (inner, h - edge), (inner, -h + edge)]
    return lathe(name, pos, contour, mat, parent, axis)


def rod(name, a, b, radius, mat, parent, sides=12):
    a, b = Vector(a), Vector(b)
    return disc(name, (a + b) / 2, radius, (b - a).length, mat, parent, b - a, sides)


def draw_bar(name, points, radius, mat, parent):
    for index, (a, b) in enumerate(zip(points, points[1:])):
        rod(f"{name} {index + 1}", a, b, radius, mat, parent)


def extrusion(name, section, extent, mat, parent, edge):
    # Section runs counterclockwise in the Y/Z plane, with faces normal to X.
    n = len(section)
    verts = [(x, y, z) for x in extent for y, z in section]
    faces = [tuple(reversed(range(n))), tuple(range(n, n * 2))]
    faces.extend((i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n))
    return bevel(mesh(name, verts, faces, mat, parent), edge)


def merge(objects, active):
    """One mesh per rigid assembly, retaining material slots and UVs."""
    for obj in objects:
        if obj.modifiers:
            bpy.context.view_layer.objects.active = obj
            for mod in list(obj.modifiers):
                bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = active
    bpy.ops.object.join()
    return active
