"""Build the Sobral archive props into the supplied Godot assets directory."""

import math
import sys
from pathlib import Path

import bpy

ASSETS = Path(sys.argv[sys.argv.index("--") + 1]).resolve()


def material(name, color, roughness, metal=0.0):
    surface = bpy.data.materials.new(name)
    surface.use_nodes = True
    surface.diffuse_color = (*color, 1.0)
    shader = surface.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = surface.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    return surface


def scanned_wood():
    surface = material("Sawn mahogany", (0.17, 0.071, 0.040), 0.52)
    nodes = surface.node_tree.nodes
    links = surface.node_tree.links
    shader = nodes.get("Principled BSDF")
    for suffix, socket in (("diff", "Base Color"), ("rough", "Roughness"),
                           ("nor_gl", "Normal")):
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = bpy.data.images.load(str(ASSETS / f"dark_wood_{suffix}_1k.jpg"))
        if suffix == "diff":
            links.new(texture.outputs["Color"], shader.inputs[socket])
            continue
        texture.image.colorspace_settings.name = "Non-Color"
        if suffix == "nor_gl":
            normal = nodes.new("ShaderNodeNormalMap")
            normal.inputs["Strength"].default_value = 0.36
            links.new(texture.outputs["Color"], normal.inputs["Color"])
            links.new(normal.outputs["Normal"], shader.inputs[socket])
        else:
            links.new(texture.outputs["Color"], shader.inputs[socket])
    return surface


def finish(obj, name, surface, bevel):
    obj.name = name
    obj.data.materials.append(surface)
    if bevel:
        edge = obj.modifiers.new("Machined edges", "BEVEL")
        edge.width = bevel
        edge.segments = 4
        edge.harden_normals = True
        obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    return obj


def box(name, at, size, surface, bevel=0.004):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if surface == wood:
        uvs = obj.data.uv_layers.active.data
        for face in obj.data.polygons:
            axis = max(range(3), key=lambda i: abs(face.normal[i]))
            for index in face.loop_indices:
                x, y, z = obj.data.vertices[obj.data.loops[index].vertex_index].co
                u, v = ((y, z), (x, z), (x, y))[axis]
                uvs[index].uv = ((u + at[0] * 0.31) / 1.3 + 0.5,
                                 (v + at[1] * 0.63) / 1.3 + 0.5)
    return finish(obj, name, surface, bevel)


def cylinder(name, at, radius, depth, surface, bevel=0.002, vertices=96):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=depth, location=at)
    obj = bpy.context.object
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    return finish(obj, name, surface, bevel)


def turned_ring(name, at, profile, surface, sides=128):
    vertices = [(r * math.cos(a * math.tau / sides), r * math.sin(a * math.tau / sides), z)
                for r, z in profile for a in range(sides)]
    faces = []
    for row in range(len(profile)):
        next_row = (row + 1) % len(profile)
        for a in range(sides):
            b = (a + 1) % sides
            faces.append((row * sides + a, row * sides + b,
                          next_row * sides + b, next_row * sides + a))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = at
    for face in mesh.polygons:
        face.use_smooth = True
    return finish(obj, name, surface, 0.0)


def engraving(body, at, size, width, fill):
    curve = bpy.data.curves.new(body, "FONT")
    curve.body = body
    curve.font = font
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.size = size
    curve.resolution_u = 8
    obj = bpy.data.objects.new(body, curve)
    bpy.context.collection.objects.link(obj)
    obj.location = at
    bpy.context.view_layer.update()
    if obj.dimensions.x > width:
        obj.scale.x = width / obj.dimensions.x
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    finish(bpy.context.object, body, fill, 0.0)


def crate(width, depth, title, description, optics, key):
    for layer in range(3):
        box("Sawn case board", (0, 0, 0.042 + layer * 0.069),
            (width, depth, 0.067), wood)
    for column in range(5):
        x = (column - 2) * width / 5.0
        box("Lid plank", (x, 0, 0.233), (width / 5.0 - 0.001, depth, 0.028), wood, 0.002)
    for x in (-width / 2 + 0.038, width / 2 - 0.038):
        box("Lid batten", (x, 0, 0.254), (0.044, depth + 0.005, 0.016), wood, 0.002)
        box("Front strap", (x, -depth / 2 - 0.001, 0.128), (0.033, 0.009, 0.22), iron)
        for y in (-depth / 2 + 0.032, depth / 2 - 0.032):
            cylinder("Pin", (x, y, 0.263), 0.006, 0.004, iron, 0.0007, 24)
    box("Case label", (0, 0.015, 0.254), (width - 0.15, 0.178, 0.004), paper, 0.001)
    engraving(title, (0, 0.066, 0.257), 0.034, width - 0.17, ink)
    engraving(description, (0, 0.015, 0.257), 0.031, width - 0.17, ink)
    engraving(optics, (0, -0.038, 0.257), 0.025, width - 0.17, ink)
    engraving(key, (0, -0.120, 0.248), 0.031, 0.1, paper)


def loupe():
    turned_ring("Lacquered loupe rim", (0, 0, 0), [
        (0.268, 0.089), (0.276, 0.094), (0.276, 0.121), (0.271, 0.130),
        (0.253, 0.130), (0.250, 0.122), (0.250, 0.094), (0.255, 0.089),
    ], brass)
    turned_ring("Inner lens seat", (0, 0, 0), [
        (0.252, 0.100), (0.256, 0.100), (0.256, 0.111), (0.252, 0.111),
    ], iron)
    glass = material("Crown glass", (0.67, 0.83, 0.81), 0.095)
    glass.surface_render_method = "BLENDED"
    glass.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value = 0.10
    bpy.ops.mesh.primitive_uv_sphere_add(segments=128, ring_count=24, location=(0, 0, 0.110))
    lens = bpy.context.object
    lens.scale = (0.253, 0.253, 0.010)
    for face in lens.data.polygons:
        face.use_smooth = True
    finish(lens, "Convex crown lens", glass, 0.0)
    box("Handle ferrule", (0.285, 0, 0.107), (0.068, 0.056, 0.034), brass, 0.007)
    box("Mahogany grip", (0.395, 0, 0.107), (0.18, 0.068, 0.045), wood, 0.012)
    box("Brass heel", (0.483, 0, 0.107), (0.026, 0.071, 0.047), brass, 0.007)


def register():
    box("Cast register base", (0, 0, 0.023), (1.085, 0.240, 0.046), brass, 0.009)
    box("Silvered graduated scale", (0, 0.053, 0.049), (0.993, 0.110, 0.012), silver)
    box("Linear guide", (0, -0.058, 0.051), (0.987, 0.065, 0.017), iron)
    for index in range(21):
        x = -0.44 + index * 0.044
        major = index % 2 == 0
        box("Graduation cut", (x, 0.020, 0.0555),
            (0.0018, 0.026 if major else 0.013, 0.001), ink, 0.0)
        if major:
            engraving(f"{index / 20:.1f}", (x, 0.069, 0.056), 0.029, 0.074, ink)
    for x in (-0.51, 0.51):
        cylinder("Retaining screw", (x, 0.055, 0.048), 0.009, 0.004, iron, 0.0007, 32)
    engraving("ASTROGRAPHIC WEIGHT", (0, -0.102, 0.047), 0.022, 0.5, ink)


def weight():
    box("Sliding saddle", (0, -0.052, 0.074), (0.118, 0.096, 0.041), brass, 0.006)
    cylinder("Thumb grip", (0, -0.061, 0.107), 0.038, 0.031, brass)
    for index in range(32):
        angle = index * math.tau / 32
        rib = box("Grip flute", (0.037 * math.cos(angle), -0.061 + 0.037 * math.sin(angle),
                                0.108), (0.004, 0.003, 0.019), brass, 0.00055)
        rib.rotation_euler.z = angle
    box("Blued steel index", (0, 0.007, 0.068), (0.006, 0.044, 0.005), blue_steel, 0.001)


def furniture():
    box("Archive workbench", (0, 0, -0.061), (2.69, 1.56, 0.122), wood, 0.014)
    box("Brass bound front edge", (0, -0.777, -0.039), (2.67, 0.011, 0.034), brass)
    box("Bench apron", (0, -0.613, -0.163), (2.52, 0.067, 0.117), wood, 0.009)
    for x in (-1.13, 1.13):
        for y in (-0.60, 0.60):
            box("Bench leg", (x, y, -0.421), (0.115, 0.115, 0.66), wood, 0.009)
    # The wooden lightbox's frame supports the removable negatives and the loupe.
    box("Lightbox", (0.70, 0.36, 0.034), (0.657, 0.627, 0.068), wood, 0.009)
    box("Lightbox silver slip", (0.70, 0.36, 0.068), (0.588, 0.565, 0.010), silver)
    box("Plate holder", (0.70, 0.36, 0.077), (0.560, 0.544, 0.009), iron)
    for x in (0.424, 0.976):
        for y in (0.092, 0.628):
            cylinder("Plate register pin", (x, y, 0.084), 0.006, 0.011, brass, 0.001, 32)
    # Open clothbound ledger, with a gutter and ruled ink on the laid paper.
    box("Cloth ledger cover", (0.54, -0.362, 0.018), (1.27, 0.627, 0.036), iron, 0.009)
    for x in (0.231, 0.849):
        box("Ledger leaf edges", (x, -0.362, 0.035), (0.606, 0.603, 0.031), leaf_edges)
        box("Laid paper", (x, -0.362, 0.052), (0.604, 0.600, 0.007), paper, 0.002)
        for index in range(12):
            box("Printed ruling", (x, -0.122 - index * 0.043, 0.056),
                (0.545, 0.0009, 0.0005), ruling, 0.0)
    # The shade opens onto the bench and hides the bulb from the seated view.
    x, y = -0.16, 0.695
    cylinder("Lamp foot", (x, y, 0.025), 0.081, 0.050, brass)
    cylinder("Lamp stem", (x, y, 0.225), 0.013, 0.36, brass)
    turned_ring("Green enamel shade", (x, y, 0.416), [
        (0.161, 0), (0.164, 0.005), (0.156, 0.029), (0.137, 0.062),
        (0.102, 0.086), (0.057, 0.099), (0.012, 0.102), (0.012, 0.096),
        (0.056, 0.093), (0.099, 0.080), (0.133, 0.057), (0.152, 0.027),
        (0.158, 0.005), (0.157, 0),
    ], enamel)
    cylinder("Shade finial", (x, y, 0.523), 0.017, 0.027, brass)
    box("Archive floor", (0, 0, -0.77), (9, 8, 0.055), plaster)
    box("Archive wall", (0, 1.82, 0.61), (8, 0.16, 2.74), plaster)
    for x in (-2.4, -1.6, -0.8, 0, 0.8, 1.6, 2.4):
        box("Dado panel", (x, 1.723, -0.15), (0.78, 0.043, 1.20), wood, 0.009)
    box("Dado rail", (0, 1.69, 0.465), (5.6, 0.095, 0.075), wood, 0.009)


def export(stem, build, *args):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    build(*args)
    bpy.ops.export_scene.gltf(filepath=str(ASSETS / f"{stem}.glb"), export_format="GLB",
                              export_apply=True, export_image_format="AUTO")


wood = scanned_wood()
brass = material("Lacquered brass", (0.55, 0.38, 0.15), 0.34, 0.75)
iron = material("Japanned iron", (0.033, 0.031, 0.027), 0.40, 0.45)
blue_steel = material("Blued steel", (0.07, 0.135, 0.19), 0.34, 0.65)
silver = material("Silvered scale", (0.59, 0.56, 0.46), 0.39, 0.42)
ink = material("Lampblack", (0.033, 0.025, 0.019), 0.83)
paper = material("Laid paper", (0.66, 0.56, 0.38), 0.86)
leaf_edges = material("Leaf edges", (0.43, 0.335, 0.19), 0.88)
ruling = material("Faded ledger ruling", (0.47, 0.43, 0.34), 0.84)
enamel = material("Green enamel", (0.035, 0.101, 0.066), 0.24, 0.15)
plaster = material("Archive plaster", (0.115, 0.108, 0.097), 0.91)
font = bpy.data.fonts.load(str(ASSETS / "MFBOldstyle-Regular.otf"))

export("cortie_case", crate, 0.59, 0.425, "SOBRAL · 4-IN CORTIE",
       "7 SHARP PLATES", "19 FT FOCUS · CROMMELIN", "[1]")
export("astrograph_case", crate, 0.66, 0.455, "SOBRAL · 13-IN ASTROGRAPHIC",
       "18 DEFOCUSED PLATES", "11 FT FOCUS · DAVIDSON", "[2]")
export("loupe", loupe)
export("register", register)
export("weight", weight)
export("archive_furniture", furniture)
