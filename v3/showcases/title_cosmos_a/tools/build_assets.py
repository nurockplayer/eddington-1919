"""Generate the original armillary and its packed glTF textures with Blender."""
from math import cos, pi, sin, tau
from pathlib import Path

import bpy
import numpy as np

OUTPUT = Path(__file__).resolve().parents[1] / "armillary.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)


def texture(name, pixels):
    side = pixels.shape[0]
    image = bpy.data.images.new(name, width=side, height=side, alpha=False)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(pixels.astype(np.float32).ravel())
    image.pack()
    return image


def metal(name, color, roughness, metallic):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return material


brass = metal("Brushed and oxidised brass", (0.61, 0.35, 0.13), 0.35, 1)
highlight = metal("Polished brass inlay", (0.82, 0.53, 0.24), 0.27, 0.88)
recess = metal("Oxidised grooves", (0.105, 0.052, 0.024), 0.48, 0.87)
mark = metal("Ivory scale inlay", (0.70, 0.55, 0.33), 0.48, 0.50)

side = 512
rng = np.random.default_rng(1919)
u, v = np.meshgrid(np.arange(side) / side, np.arange(side) / side)
alloy = np.sin(tau * (7 * u + 4 * v)) * np.cos(tau * (3 * u - 6 * v))
grain = rng.normal(0, 0.025, (side, 1)) + rng.normal(0, 0.007, (side, side))
height = grain + alloy * 0.012
nx = (np.roll(height, 1, 1) - np.roll(height, -1, 1)) * 2.5
ny = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) * 2.5
length = np.sqrt(1 + nx * nx + ny * ny)
normal = texture("Circular machining normal", np.stack(
    (0.5 + nx / length * 0.5, 0.5 + ny / length * 0.5, 0.5 + 0.5 / length, np.ones_like(u)), axis=-1))
orm = texture("Patina occlusion roughness metallic", np.stack(
    (0.86 + alloy * 0.10, 0.38 + alloy * 0.10 + grain, 0.92 + alloy * 0.06, np.ones_like(u)), axis=-1))

nodes, links = brass.node_tree.nodes, brass.node_tree.links
bsdf = nodes.get("Principled BSDF")
normal_map = nodes.new("ShaderNodeNormalMap")
normal_map.inputs["Strength"].default_value = 0.72
normal_image = nodes.new("ShaderNodeTexImage")
normal_image.image = normal
links.new(normal_image.outputs["Color"], normal_map.inputs["Color"])
links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
orm_image = nodes.new("ShaderNodeTexImage")
orm_image.image = orm
channels = nodes.new("ShaderNodeSeparateColor")
links.new(orm_image.outputs["Color"], channels.inputs["Color"])
links.new(channels.outputs["Green"], bsdf.inputs["Roughness"])
links.new(channels.outputs["Blue"], bsdf.inputs["Metallic"])
gltf_output = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
gltf_output.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
occlusion = nodes.new("ShaderNodeGroup")
occlusion.node_tree = gltf_output
links.new(channels.outputs["Red"], occlusion.inputs["Occlusion"])


def point(radius, angle, depth):
    # Blender XZ is the face of the instrument. glTF exports it as Godot XY.
    return (radius * cos(angle), -depth, radius * sin(angle))


def mesh(name, vertices, faces, materials, parent, indices=()):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for material in materials:
        data.materials.append(material)
    for polygon, index in zip(data.polygons, indices):
        polygon.material_index = index
        polygon.use_smooth = True
    return data


def band(parent, radius, width, relief):
    half = width * 0.5
    # Rounded shoulders, inset graduation bed, and a raised lip on each side.
    section = [
        (-half, 0.022, 0), (-half + .018, .058, 1), (-half + .037, .067, 1),
        (-half + .051, .041, 2), (-half + .062, .040, 0), (half - .062, .040, 0),
        (half - .051, .041, 2), (half - .037, .067, 1), (half - .018, .058, 1),
        (half, .022, 0), (half, -.022, 0), (half - .019, -.058, 1),
        (half - .038, -.064, 0), (-half + .038, -.064, 0),
        (-half + .019, -.058, 1), (-half, -.022, 0),
    ]
    steps = 256
    stride = len(section)
    vertices = [
        point(radius + offset, tau * i / steps, depth * relief)
        for i in range(steps) for offset, depth, _ in section
    ]
    faces, indices = [], []
    for i in range(steps):
        for j in range(stride):
            next_j = (j + 1) % stride
            after = (i + 1) % steps
            faces.append((i * stride + j, i * stride + next_j,
                          after * stride + next_j, after * stride + j))
            indices.append(section[j][2])
    data = mesh("Beveled annulus", vertices, faces, [brass, highlight, recess], parent, indices)
    uv = data.uv_layers.new()
    for polygon in data.polygons:
        i, j = divmod(polygon.index, stride)
        for loop, uv_point in zip(polygon.loop_indices, (
            (i / steps, j / stride), (i / steps, (j + 1) / stride),
            ((i + 1) / steps, (j + 1) / stride), ((i + 1) / steps, j / stride),
        )):
            uv.data[loop].uv = uv_point


def dial(parent, radius, width, divisions, relief, numbered):
    for side_sign in (1, -1):
        vertices, faces, indices = [], [], []
        for i in range(divisions):
            a = tau * i / divisions
            major = i % 5 == 0
            half = (.009 if major else .004) / radius
            r = radius + width * .18
            length = width * (.36 if major else .17)
            depth = side_sign * .042 * relief
            start = len(vertices)
            vertices.extend([point(r - length, a - half, depth), point(r, a - half, depth),
                             point(r, a + half, depth), point(r - length, a + half, depth)])
            face = tuple(range(start, start + 4))
            faces.append(face if side_sign > 0 else face[::-1])
            indices.append(1 if major else 0)
        mesh("Cut graduation marks", vertices, faces, [highlight, mark], parent, indices)
    if numbered:
        for degree in range(0, 360, 30):
            angle = degree * pi / 180
            text = bpy.data.curves.new("Angle legend", "FONT")
            text.body, text.align_x, text.align_y = str(degree), "CENTER", "CENTER"
            text.size, text.extrude = .072, .001
            text.materials.append(mark)
            obj = bpy.data.objects.new("Inlaid angle", text)
            bpy.context.collection.objects.link(obj)
            obj.parent = parent
            obj.location = point(radius - width * .20, angle, .044 * relief)
            obj.rotation_euler = (pi / 2, 0, angle + pi / 2)


def rivets(parent, radius, count, depth):
    vertices, faces = [], []
    for i in range(count):
        angle = tau * (i + 0.5) / count
        for sign in (1, -1):
            start = len(vertices)
            for z, size in ((0, .031), (.019, .025), (.027, .014)):
                for j in range(10):
                    phase = tau * j / 10
                    vertices.append(point(radius + size * cos(phase),
                                          angle + size * sin(phase) / radius, sign * (depth + z)))
            plate = []
            for ring in range(2):
                for j in range(10):
                    k = start + ring * 10
                    next_j = (j + 1) % 10
                    plate.append((k + j, k + next_j, k + 10 + next_j, k + 10 + j))
            plate.append(tuple(range(start + 20, start + 30)))
            faces.extend(plate if sign > 0 else [face[::-1] for face in plate])
    mesh("Domed rivet heads", vertices, faces, [highlight], parent, [0] * len(faces))


def needles(parent, radius):
    for a in (0, pi / 2, pi, 3 * pi / 2):
        silhouette = [(-.05, .10), (.05, .10), (.072, -.02),
                      (.023, -.10), (0, -.31), (-.023, -.10), (-.072, -.02)]
        vertices = [point(radius + radial, a + tangent / radius, depth)
                    for depth in (.084, .034) for tangent, radial in silhouette]
        n = len(silhouette)
        faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
        faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
        mesh("Index needle", vertices, faces, [highlight, recess], parent, [0, 1] + [1] * n)


for name, radius, width, relief, divisions in (
    ("Horizon", 2.61, .37, 1.36, 180),
    ("Meridian", 2.33, .29, 1.04, 150),
    ("Equatorial", 1.99, .28, 1.15, 120),
    ("Declination", 1.66, .20, .86, 90),
):
    ring = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(ring)
    band(ring, radius, width, relief)
    dial(ring, radius, width, divisions, relief, name in ("Horizon", "Meridian"))
    rivets(ring, radius + width * .37, 24 if name == "Horizon" else 16, .065 * relief)
    if name != "Declination":
        needles(ring, radius)

bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB")
print(f"Armillary packed: {OUTPUT.stat().st_size:,} bytes")
