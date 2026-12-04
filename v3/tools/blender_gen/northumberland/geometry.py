"""Small metrical mesh primitives for the mount and optical assembly."""

from math import atan2, cos, pi, sin, tau

import bpy
from mathutils import Vector


Z = Vector((0, 0, 1))


def node(name, parent=None, location=(0, 0, 0), rotation=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = location
    obj.rotation_euler = rotation
    return obj


def mesh(name, vertices, faces, uvs, material, parent, smooth=()):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.materials.append(material)
    layer = data.uv_layers.new()
    for index, polygon in enumerate(data.polygons):
        polygon.use_smooth = bool(smooth and smooth[index])
        for loop, uv in zip(polygon.loop_indices, uvs[index]):
            layer.data[loop].uv = uv
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    return obj


def block(name, parent, at, size, material, bevel=0.0015, scale=1, direction=Z):
    points = ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1),
              (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1))
    points = [Vector(tuple(sign * length / 2 for sign, length in zip(point, size)))
              for point in points]
    faces = ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
             (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7))
    offset = len(bpy.data.objects) * 0.187
    axes = ((0, 1), (0, 1), (0, 2), (1, 2), (0, 2), (1, 2))
    uvs = [[(points[i][u] / scale + offset, points[i][v] / scale + offset)
            for i in face] for face, (u, v) in zip(faces, axes)]
    obj = mesh(name, points, faces, uvs, material, parent)
    obj.location = at
    obj.rotation_euler = Vector(direction).to_track_quat("Z", "Y").to_euler()
    if bevel:
        modifier = obj.modifiers.new("Machined edge", "BEVEL")
        modifier.width = bevel
        modifier.segments = 2
    return obj


def beam(name, parent, start, end, width, depth, material, bevel=0.002, scale=0.7):
    start, end = Vector(start), Vector(end)
    return block(name, parent, (start + end) / 2, (width, depth, (end - start).length),
                 material, bevel, scale, end - start)


def turned(name, parent, at, profile, material, direction=Z, segments=64, scale=0.35, phase=0):
    """Revolve a (radius, axial offset) section, starting at its lower face."""
    angles = [tau * j / segments + phase for j in range(segments)]
    points = [(r * cos(a), r * sin(a), z) for r, z in profile for a in angles]
    faces, uvs, smooth = [], [], []
    circumference = tau * max(r for r, _ in profile)
    offset = len(bpy.data.objects) * 0.137
    for i, ((r0, z0), (r1, z1)) in enumerate(zip(profile, profile[1:])):
        for j in range(segments):
            k = (j + 1) % segments
            face = (i * segments + j, i * segments + k,
                    (i + 1) * segments + k, (i + 1) * segments + j)
            a, b = j / segments * circumference, (j + 1) / segments * circumference
            uv = [(a, z0), (b, z0), (b, z1), (a, z1)]
            if z0 == z1:
                uv = [points[v][:2] for v in face]
            if r0 == 0:
                face, uv = face[1:], uv[1:]
            if r1 == 0:
                face, uv = face[:3], uv[:3]
            faces.append(face)
            uvs.append([(u / scale + offset, v / scale + offset) for u, v in uv])
            smooth.append(segments > 12 and z0 != z1)
    obj = mesh(name, points, faces, uvs, material, parent, smooth)
    # Keep the drawing plane aligned with the instrument when turning around +Z.
    obj.location = at
    obj.rotation_euler = Vector(direction).to_track_quat("Z", "Y").to_euler()
    return obj


def collar(name, parent, at, outer, inner, depth, material, direction=Z, segments=64, phase=0):
    lip = min(0.002, depth / 4, (outer - inner) / 3) if inner else min(0.002, depth / 4)
    half = depth / 2
    profile = [(inner, -half), (outer - lip, -half), (outer, -half + lip),
               (outer, half - lip), (outer - lip, half), (inner, half)]
    if inner:
        profile.append((inner, -half))
    return turned(name, parent, at, profile, material, direction, segments, phase=phase)


def shaft(name, parent, start, end, radius, material, segments=24, scale=0.35, taper=0):
    start, end = Vector(start), Vector(end)
    length = (end - start).length
    return turned(name, parent, start, [(0, 0), (radius - taper, 0), (radius, length / 2),
                                       (radius - taper, length), (0, length)],
                  material, end - start, segments, scale)


def bolt(parent, at, direction, radius, material):
    return collar("Bolt head", parent, at, radius, 0, radius, material, direction, segments=6)


def combine(parent, name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        bpy.context.view_layer.objects.active = obj
        for modifier in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        obj.select_set(True)
    bpy.ops.object.join()
    combined = bpy.context.view_layer.objects.active
    combined.name = name
    assert combined.parent == parent
    return combined


# Single-stroke numerals and signs drawn for this instrument.
DIGITS = {
    "0": (((.5, 0), (.15, .12), (.05, .5), (.15, .88), (.5, 1),
           (.85, .88), (.95, .5), (.85, .12), (.5, 0)),),
    "1": (((.18, .76), (.5, 1), (.5, 0)), ((.15, 0), (.85, 0))),
    "2": (((.08, .74), (.22, .94), (.55, 1), (.83, .89), (.88, .67),
           (.66, .44), (.09, .02), (.93, .02)),),
    "3": (((.08, .89), (.35, 1), (.67, .98), (.87, .82), (.8, .63), (.48, .51),
           (.82, .42), (.93, .23), (.8, .06), (.48, 0), (.13, .09)),),
    "4": (((.69, 0), (.69, 1), (.06, .33), (.95, .33)),),
    "5": (((.91, .98), (.2, .98), (.13, .51), (.52, .59), (.81, .49),
           (.92, .26), (.79, .07), (.47, 0), (.1, .13)),),
    "6": (((.85, .92), (.58, 1), (.29, .9), (.1, .56), (.1, .24), (.25, .04),
           (.56, 0), (.82, .1), (.92, .31), (.79, .5), (.52, .55), (.13, .44)),),
    "7": (((.05, .98), (.92, .98), (.37, 0)),),
    "8": (((.5, .48), (.2, .58), (.09, .78), (.22, .94), (.5, 1), (.79, .94),
           (.91, .78), (.8, .58), (.5, .48), (.17, .39), (.07, .18), (.25, .03),
           (.5, 0), (.75, .03), (.93, .18), (.83, .39), (.5, .48)),),
    "9": (((.14, .08), (.42, 0), (.71, .1), (.9, .44), (.9, .76), (.75, .96),
           (.44, 1), (.18, .9), (.08, .69), (.21, .5), (.48, .45), (.87, .56)),),
    "+": (((.1, .5), (.9, .5)), ((.5, .26), (.5, .74))),
    "−": (((.1, .5), (.9, .5)),),
}


def divisions(parent, name, at, direction, radius, count, labels, material, breadth, width,
              text_height, phase=pi / 2):
    rotation = Vector(direction).to_track_quat("Z", "Y")
    points, faces, uvs = [], [], []

    def stroke(start, end, size):
        start, end = Vector(start), Vector(end)
        tangent = (end - start).normalized()
        side = Vector((-tangent.y, tangent.x)) * (size / 2)
        faces.append(tuple(range(len(points), len(points) + 4)))
        corners = (start - side, end - side, end + side, start + side)
        points.extend(Vector(at) + rotation @ Vector((*p, 0)) for p in corners)
        uvs.append([((p.x / radius + 1) / 2, (p.y / radius + 1) / 2) for p in corners])

    for i in range(count):
        a = phase - tau * i / count
        radial = Vector((cos(a), sin(a)))
        label = labels.get(i)
        length = breadth if label is not None else breadth * (0.72 if i % 5 == 0 else 0.45)
        stroke(radial * radius, radial * (radius - length), width * (1.3 if label else 1))
        if label is None:
            continue
        center = radial * (radius - breadth - text_height * 0.83)
        up = radial if sin(a) >= 0 else -radial
        across = Vector((up.y, -up.x))
        for j, digit in enumerate(label):
            for path in DIGITS[digit]:
                line = [center + across * (x + 1.25 * (j - (len(label) - 1) / 2) - .5)
                        * text_height * .54 + up * (y - .5) * text_height for x, y in path]
                for p, q in zip(line, line[1:]):
                    stroke(p, q, width * .91)
    return mesh(name, points, faces, uvs, material, parent)


def knurl(parent, name, at, radius, depth, material, direction=Z, teeth=72):
    # Fine straight milling on the edge of a period handwheel.
    rotation = Vector(direction).to_track_quat("Z", "Y")
    points, faces, uvs = [], [], []
    for i in range(teeth * 3):
        a = tau * i / (teeth * 3)
        r = radius - (0.001 if i % 3 == 0 else 0)
        x, y = r * cos(a), r * sin(a)
        points.extend(Vector(at) + rotation @ Vector((x, y, z)) for z in (-depth / 2, depth / 2))
    for i in range(teeth * 3):
        j = (i + 1) % (teeth * 3)
        faces.append((2 * i, 2 * j, 2 * j + 1, 2 * i + 1))
        a, b = i / (teeth * 3), (i + 1) / (teeth * 3)
        uvs.append(((a, 0), (b, 0), (b, 1), (a, 1)))
    return mesh(name, points, faces, uvs, material, parent)
