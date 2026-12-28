"""Small metrical mesh primitives for the mount and optical assembly."""

from math import atan2, cos, pi, sin, tau
from pathlib import Path

import bpy
from mathutils import Vector


Z = Vector((0, 0, 1))
SERIF = Path(__file__).resolve().parents[4] / "slice3d/assets/ledger/IMFeENrm28P.ttf"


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


def turned(name, parent, at, profile, material, direction=Z, segments=64, scale=0.35, phase=0,
           sweep=tau):
    """Revolve a (radius, axial offset) section, starting at its lower face."""
    stride = segments if sweep == tau else segments + 1
    angles = [sweep * j / segments + phase for j in range(stride)]
    points = [(r * cos(a), r * sin(a), z) for r, z in profile for a in angles]
    faces, uvs, smooth = [], [], []
    circumference = tau * max(r for r, _ in profile)
    offset = len(bpy.data.objects) * 0.137
    for i, ((r0, z0), (r1, z1)) in enumerate(zip(profile, profile[1:])):
        for j in range(segments):
            k = (j + 1) % stride
            face = (i * stride + j, i * stride + k,
                    (i + 1) * stride + k, (i + 1) * stride + j)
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
    if sweep < tau:
        for end in (0, segments):
            face = tuple(i * stride + end for i in range(len(profile) - 1))
            faces.append(face if end == 0 else face[::-1])
            end_uv = [(r / scale + offset, z / scale + offset) for r, z in profile[:-1]]
            uvs.append(end_uv if end == 0 else end_uv[::-1])
            smooth.append(False)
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


def slotted_screw(parent, at, direction, radius, material):
    direction, at = Vector(direction), Vector(at)
    head = collar("Round slotted screw", parent, at, radius, 0, radius * .55,
                  material, direction, segments=24)
    slot = block("Screw slot cutter", parent, at + direction * radius * .29,
                 (radius * 2.1, radius * .27, radius * .38), material, 0, direction=direction)
    bpy.context.view_layer.objects.active = head
    cut = head.modifiers.new("Cut screwdriver slot", "BOOLEAN")
    cut.object = slot
    bpy.ops.object.modifier_apply(modifier=cut.name)
    bpy.data.objects.remove(slot, do_unlink=True)
    head.modifiers.new("Triangulate cut face for export", "TRIANGULATE")
    return head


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


def divisions(parent, name, at, direction, radius, count, labels, material, breadth, width,
              text_height, phase=pi / 2, step=None, flip_text=False, font=SERIF, text_up=None):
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

    letters = bpy.data.curves.new("Scale numerals", "FONT")
    letters.font = bpy.data.fonts.load(str(font), check_existing=True)
    letters.align_x = "CENTER"
    letters.resolution_u = 4
    engraving = bpy.data.objects.new("Engraving outline", letters)
    bpy.context.collection.objects.link(engraving)

    for i in range(count):
        a = phase - i * (tau / count if step is None else step)
        radial = Vector((cos(a), sin(a)))
        label = labels.get(i)
        length = breadth if label is not None else breadth * (0.72 if i % 5 == 0 else 0.45)
        stroke(radial * radius, radial * (radius - length), width * (1.3 if label else 1))
        if label is None:
            continue
        center = radial * (radius - breadth - text_height * 0.83)
        up = radial if (sin(a) >= 0) != flip_text else -radial
        if text_up is not None:
            up = Vector(text_up)
        across = Vector((up.y, -up.x))
        letters.body = label
        bpy.context.view_layer.update()
        layout = bpy.data.meshes.new_from_object(engraving.evaluated_get(
            bpy.context.evaluated_depsgraph_get()))
        ys = [v.co.y for v in layout.vertices]
        midpoint = (max(ys) + min(ys)) / 2
        scale = text_height / (max(ys) - min(ys))
        glyph = [center + scale * (across * v.co.x + up * (v.co.y - midpoint))
                 for v in layout.vertices]
        start = len(points)
        points.extend(Vector(at) + rotation @ Vector((*p, 0)) for p in glyph)
        for face in layout.polygons:
            faces.append(tuple(start + i for i in face.vertices))
            uvs.append([((glyph[i].x / radius + 1) / 2, (glyph[i].y / radius + 1) / 2)
                        for i in face.vertices])
        bpy.data.meshes.remove(layout)
    bpy.data.objects.remove(engraving, do_unlink=True)
    bpy.data.curves.remove(letters)
    return mesh(name, points, faces, uvs, material, parent)


def knurl(parent, name, at, radius, depth, material, direction=Z, teeth=72, *, groove=.001, root_material=None):
    # Fine straight milling on the edge of a period handwheel.
    rotation = Vector(direction).to_track_quat("Z", "Y")
    points, faces, uvs = [], [], []
    for i in range(teeth * 3):
        a = tau * i / (teeth * 3)
        r = radius - (groove if i % 3 == 0 else 0)
        x, y = r * cos(a), r * sin(a)
        points.extend(Vector(at) + rotation @ Vector((x, y, z)) for z in (-depth / 2, depth / 2))
    for i in range(teeth * 3):
        j = (i + 1) % (teeth * 3)
        faces.append((2 * i, 2 * j, 2 * j + 1, 2 * i + 1))
        a, b = i / (teeth * 3), (i + 1) / (teeth * 3)
        uvs.append(((a, 0), (b, 0), (b, 1), (a, 1)))
    wheel = mesh(name, points, faces, uvs, material, parent)
    if root_material is not None:
        wheel.data.materials.append(root_material)
        for face in wheel.data.polygons:
            face.material_index = int(face.index % 3 != 1)
    return wheel
