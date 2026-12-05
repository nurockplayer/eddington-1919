"""Build the original CC0 eclipse props with Blender 5.3. Coordinates are metres."""

import math
import random
import tempfile
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
SIZE = 2048
TAU = math.tau
rng = random.Random(19190529)


def bake_image(name, values, folder, data=False):
    pixels = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    pixels[:, :, :3] = values
    image = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
    image.colorspace_settings.name = "Non-Color" if data else "sRGB"
    image.pixels.foreach_set(pixels.ravel())
    suffix, image.file_format = (".jpg", "JPEG") if name.endswith("_normal") else (".png", "PNG")
    image.filepath_raw = str(folder / (name + suffix))
    image.save()
    path = image.filepath_raw
    bpy.data.images.remove(image)
    image = bpy.data.images.load(path)
    image.colorspace_settings.name = "Non-Color" if data else "sRGB"
    return image


def material(name, color, roughness, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metal
    return mat


def baked_material(name, color, roughness, metal, folder):
    # Sample periodic surface fields into the glTF maps. The stretched field
    # is wood grain, the low amplitude bands are lathe marks on the brass.
    axis = np.arange(SIZE, dtype=np.float32) * (TAU / SIZE)
    u, v = axis[None, :], axis[:, None]
    sinusoid = np.sin
    mottling = (
        sinusoid(3 * u + 2 * v + 1.7 * sinusoid(4 * v))
        + 0.5 * sinusoid(9 * u - 12 * v)
        + 0.22 * sinusoid(31 * u + 27 * v)
        + 0.1 * sinusoid(103 * u - 149 * v)
    ) / 1.82
    if name == "Timber":
        veins = sinusoid(105 * v + 2 * sinusoid(2 * u) + 3 * mottling)
        height = 0.19 * mottling + 0.16 * veins + 0.05 * sinusoid(331 * v + 5 * u)
    elif name == "Machined Brass":
        height = 0.08 * mottling + 0.022 * sinusoid(405 * v + 2 * u)
    elif name == "Basalt":
        height = 0.25 * mottling + 0.11 * sinusoid(73 * u + 17 * v) * sinusoid(39 * v)
    else:
        height = 0.13 * mottling + 0.045 * sinusoid(251 * u) * sinusoid(239 * v)

    color_map = np.clip((1.0 + 1.1 * height[:, :, None]) * np.array(color), 0, 1)
    rough_map = np.clip(roughness + 0.42 * height, 0.08, 0.94)[:, :, None]
    dv, du = np.gradient(height)
    surface = np.stack((-7 * du, -7 * dv, np.ones_like(height)), axis=-1)
    normal_map = 0.5 + 0.5 * surface / np.linalg.norm(surface, axis=-1, keepdims=True)

    mat = material(name, color, roughness, metal)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    for label, values, slot, data in (
        ("color", color_map, "Base Color", False),
        ("rough", rough_map, "Roughness", True),
        ("normal", normal_map, "Normal", True),
    ):
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = bake_image(name.replace(" ", "_") + "_" + label, values, folder, data)
        if label == "normal":
            normal = nodes.new("ShaderNodeNormalMap")
            links.new(texture.outputs["Color"], normal.inputs["Color"])
            links.new(normal.outputs["Normal"], bsdf.inputs[slot])
        else:
            links.new(texture.outputs["Color"], bsdf.inputs[slot])
    return mat


def mesh(name, verts, faces, mat, uvs=None, smooth=False):
    geometry = bpy.data.meshes.new(name)
    geometry.from_pydata(verts, [], faces)
    geometry.update()
    obj = bpy.data.objects.new(name, geometry)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if uvs is not None:
        uv = geometry.uv_layers.new()
        for polygon in geometry.polygons:
            for i, loop in enumerate(polygon.loop_indices):
                uv.data[loop].uv = uvs[polygon.index][i]
    if smooth:
        for polygon in geometry.polygons:
            polygon.use_smooth = True
    return obj


def box(name, location, size, mat, width=0.025, segments=3):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    bevel = obj.modifiers.new("Rounded edges", "BEVEL")
    bevel.width, bevel.segments = width, segments
    return obj


def beam(name, start, end, size, mat):
    axis = Vector(end) - Vector(start)
    obj = box(name, (Vector(start) + Vector(end)) * 0.5, (*size, axis.length), mat)
    obj.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()
    return obj


def lathe(name, center, direction, profile, mat, sides=64):
    verts, faces, uv = [], [], []
    for z, radius in profile:
        for i in range(sides):
            theta = i * TAU / sides
            verts.append((radius * math.cos(theta), radius * math.sin(theta), z))
    for row in range(len(profile) - 1):
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((row * sides + i, row * sides + j,
                          (row + 1) * sides + j, (row + 1) * sides + i))
            uv.append(((i / sides, row / 4), ((i + 1) / sides, row / 4),
                       ((i + 1) / sides, (row + 1) / 4), (i / sides, (row + 1) / 4)))
    obj = mesh(name, verts, faces, mat, uv, smooth=True)
    obj.location = center
    obj.rotation_euler = Vector(direction).to_track_quat("Z", "Y").to_euler()
    return obj


def rod(name, start, end, radius, mat, sides=16, tip=None):
    axis = Vector(end) - Vector(start)
    length = axis.length
    tip = radius if tip is None else tip
    lip = min(radius * 0.22, length * 0.2)
    return lathe(name, start, axis, [(0, 0), (0, radius - lip), (lip, radius),
                 (length - lip, tip), (length, tip - lip), (length, 0)], mat, sides)


def cable(name, points, radius, mat):
    verts, faces = [], []
    sides = 8
    for i, origin in enumerate(points):
        direction = Vector(points[min(i + 1, len(points) - 1)]) - Vector(points[max(i - 1, 0)])
        basis = direction.to_track_quat("Z", "Y")
        for j in range(sides):
            angle = j * TAU / sides
            verts.append(Vector(origin) + basis @ Vector((radius * math.cos(angle), radius * math.sin(angle), 0)))
    for i in range(len(points) - 1):
        for j in range(sides):
            k = (j + 1) % sides
            faces.append((i * sides + j, i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j))
    return mesh(name, verts, faces, mat, smooth=True)


def gear(name, location, radius, teeth, mat):
    verts, faces = [], []
    count = 4 * teeth
    for height, hub in [(-0.025, True), (-0.025, False), (0.025, False), (0.025, True)]:
        for i in range(count):
            r = radius * (0.31 if hub else (1 if i % 4 in (1, 2) else 0.84))
            theta = TAU * i / count
            verts.append((r * math.cos(theta), r * math.sin(theta), height))
    for ring in range(4):
        after = (ring + 1) % 4
        for i in range(count):
            j = (i + 1) % count
            faces.append((ring * count + i, ring * count + j, after * count + j, after * count + i))
    obj = mesh(name, verts, faces, mat)
    obj.location = location
    obj.rotation_euler.x = math.pi * 0.5
    bevel = obj.modifiers.new("Cut tooth edges", "BEVEL")
    bevel.width, bevel.segments = 0.004, 2


def instrument(brass):
    iron = material("Cast iron | black enamel", (0.026, 0.035, 0.045), 0.27, 0.73)
    steel = material("Blued steel", (0.085, 0.13, 0.17), 0.23, 0.85)
    gold = material("Polished brass edges", (0.82, 0.46, 0.14), 0.17, 0.87)
    glass = material("Indigo optical glass", (0.025, 0.085, 0.13), 0.12, 0.70)
    silver = material("Silvered mirror", (0.58, 0.68, 0.74), 0.08, 0.92)
    leather = material("Black plate holder", (0.023, 0.017, 0.016), 0.46)

    center = Vector((-1.08, 0.35, 1.84))
    axis = Vector((0.12, 0.948, 0.297)).normalized()
    along = lambda distance: center + axis * distance
    radial = axis.to_track_quat("Z", "Y")
    lathe("Riveted astrographic barrel", center, axis,
          [(-1.65, 0), (-1.65, .19), (-1.62, .21), (1.27, .21), (1.33, .19), (1.33, 0)], steel, 96)
    lathe("Recessed brass dew shield", center, axis,
          [(1.15, .19), (1.15, .218), (1.18, .232), (1.76, .235), (1.8, .247),
           (1.85, .247), (1.88, .235), (1.88, .187), (1.82, .18), (1.32, .176)], brass, 128)
    lathe("13 inch objective", center, axis,
          [(1.32, .176), (1.355, .165), (1.36, .132), (1.37, 0)], glass, 128)
    for distance, radius, width in [(-1.58, .226, .10), (-1.28, .224, .06),
                                    (-.60, .245, .12), (.39, .245, .12), (1.15, .229, .075), (1.76, .248, .04)]:
        lathe("Turning ring", along(distance), axis,
              [(-width, .205), (-width, radius - .006), (-width + .007, radius),
               (width - .007, radius), (width, radius - .006), (width, .205)], brass, 96)
        for i in range(16):
            theta = TAU * i / 16
            normal = radial @ Vector((math.cos(theta), math.sin(theta), 0))
            rod("Rivet", along(distance) + normal * (radius - .004),
                along(distance) + normal * (radius + .016), .018, gold, 8)

    for i in range(40):
        theta = TAU * i / 40
        normal = radial @ Vector((math.cos(theta), math.sin(theta), 0))
        rod("Focusing vernier graduation", along(-1.41) + normal * .214,
            along(-1.41) + normal * (.231 if i % 5 == 0 else .224), .007, gold if i % 5 == 0 else brass, 6)
    for x in (-1.37, -.78):
        rod("Focus spindle", (x, -1.08, 1.49), (x, -1.08, 1.8), .035, brass)
        rod("Knurled focusing knob", (x, -1.08, 1.47), (x, -1.08, 1.56), .075, gold, 36)

    shoe = (-1.30, -1.09, 1.36)
    housing = box("Camera cassette housing", shoe, (.46, .20, .48), iron, .055)
    housing.rotation_euler.x = .29
    box("Cassette guide", (-1.29, -1.225, 1.36), (.5, .074, .42), brass)
    box("ExposurePlate", (-1.65, -1.288, 1.36), (.39, .052, .38), leather, .014)
    shutter = box("ShutterLever", (-1.00, -1.256, 1.38), (.051, .065, .24), gold, .018)
    shutter.rotation_euler.y = -.27

    pedestal = (-1.12, .29, 1.35)
    rod("Equatorial pivot", (-1.52, .27, 1.53), (-.72, .27, 1.53), .13, brass, 52)
    rod("Cast tripod crown", (-1.12, .29, 1.07), pedestal, .21, iron, 56)
    for foot in [(-2.17, -.63, .05), (-.10, -.55, .05), (-1.10, 1.63, .05)]:
        leg = beam("Cast iron tripod leg", foot, pedestal, (.16, .20), iron)
        rod("Leg tension rod", Vector(foot).lerp(Vector(pedestal), .25),
            Vector(pedestal) + Vector((0, 0, -.35)), .025, brass)
        box("Bolted tripod foot", foot, (.34, .26, .09), iron)

    mirror = Vector((1.33, 1.13, 1.14))
    normal = Vector((-.27, -.57, .77)).normalized()
    lathe("16 inch coelostat mirror cell", mirror, normal,
          [(-.11, 0), (-.11, .201), (-.08, .231), (.04, .231), (.06, .222), (.06, .203)], brass, 112)
    lathe("Silvered 16 inch mirror", mirror, normal, [(.053, .2032), (.052, 0)], silver, 112)
    box("Clockwork baseplate", (1.33, 1.13, .105), (.80, .63, .19), iron, .055)
    for x in (1.03, 1.63):
        beam("Mirror yoke cheek", (x, 1.15, .19), (x, 1.19, 1.12), (.09, .22), brass)
        rod("Mirror bearing", (x - .07, 1.15, 1.12), (x + .07, 1.15, 1.12), .10, gold, 40)
    for x, z, r, teeth in [(1.24, .69, .25, 38), (1.53, .58, .134, 22), (1.42, .42, .105, 17)]:
        gear("Exposed clockwork wheel", (x, .94, z), r, teeth, brass)
        rod("Clockwork axle", (x, .84, z), (x, 1.22, z), r * .14, gold)
        for i in range(5):
            theta = TAU * i / 5
            spoke = (x + math.cos(theta) * r * .80, .94, z + math.sin(theta) * r * .80)
            rod("Clockwork spoke", (x, .94, z), spoke, .015, brass, 10)
    for x, z in [(1.09, .26), (1.48, .33)]:
        cable("Weight suspension line", [(x, .81, .93), (x, .77, z + .12)], .009, steel)
        rod("Hanging drive weight", (x, .77, z - .1), (x, .77, z + .14), .055, gold, 36)


def platform(wood, canvas):
    fastener = material("Weathered iron nail heads", (.035, .043, .05), .31, .72)
    rope = material("Waterlogged hemp rope", (.18, .11, .056), .73)
    bm = bmesh.new()
    for row in range(41):
        width = rng.uniform(6.55, 6.80)
        y = -3.15 + row * .159
        half = rng.uniform(.072, .075)
        z = rng.uniform(-.015, .004)
        verts = [bm.verts.new((x, y + dy, z + dz)) for dz in (-.105, 0) for dy in (-half, half)
                 for x in (-width / 2, width / 2)]
        for face in [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)]:
            bm.faces.new([verts[i] for i in face])
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=.013, segments=4, affect="EDGES")
    uv = bm.loops.layers.uv.new()
    for face in bm.faces:
        for loop in face.loops:
            x, y, z = loop.vert.co
            loop[uv].uv = (x / 3.8, y * 3.7 + z)
    data = bpy.data.meshes.new("Beveled timber boards")
    bm.to_mesh(data)
    bm.free()
    deck = bpy.data.objects.new("Deck", data)
    bpy.context.collection.objects.link(deck)
    data.materials.append(wood)
    nails, nail_faces = [], []
    for row in range(41):
        for x in (-2.76, -.8, .8, 2.76):
            offset = len(nails)
            for z in (-.019, .008):
                nails.extend((x + .014 * math.cos(i * TAU / 10),
                              -3.15 + row * .159 + .014 * math.sin(i * TAU / 10), z) for i in range(10))
            nail_faces.append(tuple(offset + 10 + i for i in range(10)))
            for i in range(10):
                j = (i + 1) % 10
                nail_faces.append((offset + i, offset + j, offset + 10 + j, offset + 10 + i))
    mesh("Hand-driven deck nails", nails, nail_faces, fastener)
    posts = [(-3.03, -2.43, 3.16), (.15, -2.43, 3.44), (-3.03, -.35, 2.94), (.15, -.35, 3.25)]
    for x, y, z in posts:
        beam("Open shelter post", (x, y, -.24), (x, y, z), (.14, .14), wood)
        beam("Knee brace", (x, y, z - .63), (x + (.49 if x < 0 else -.49), y, z - .09), (.085, .085), wood)
        target = Vector((x + (-.38 if x < 0 else .60), y + (-.61 if y < -1 else .47), .05))
        origin = Vector((x, y, z - .11))
        points = [origin.lerp(target, i / 20) + Vector((0, 0, -.055 * math.sin(math.pi * i / 20))) for i in range(21)]
        cable("Hemp guy-line", points, .012, rope)
    for i, j in [(0, 1), (0, 2), (1, 3), (2, 3)]:
        beam("Canopy header", posts[i], posts[j], (.085, .105), wood)
    for x in (-2.75, 0.0, 2.75):
        beam("Under-deck joist", (x, -3.27, -.18), (x, 3.27, -.18), (.22, .25), wood)
        beam("Cliff-bound pier", (x, 1.3, -1.82), (x, 1.3, -.20), (.23, .23), wood)

    nx, ny = 84, 58
    verts, faces, uv = [], [], []
    for j in range(ny + 1):
        v = j / ny
        for i in range(nx + 1):
            u = i / nx
            arch = math.sin(math.pi * u)
            z = 3.16 + .28 * u - .22 * v + .26 * arch
            z += .11 * arch * math.cos(TAU * (v * .88 - u * .44)) + .055 * math.sin(TAU * (1.7 * u + v))
            verts.append((-3.23 + 3.61 * u, -2.62 + 2.51 * v, z))
    for j in range(ny):
        for i in range(nx):
            k = j * (nx + 1) + i
            faces.append((k, k + 1, k + nx + 2, k + nx + 1))
            uv.append(((i / nx, j / ny), ((i + 1) / nx, j / ny),
                       ((i + 1) / nx, (j + 1) / ny), (i / nx, (j + 1) / ny)))
    mesh("CanvasFly", verts, faces, canvas, uv, smooth=True)
    for i in (0, nx // 3, 2 * nx // 3, nx):
        cable("Raised fly seam", [Vector(verts[j * (nx + 1) + i]) + Vector((0, 0, .006))
                                  for j in range(ny + 1)], .008, rope)


def rock(name, center, spans, mat, sides, levels):
    verts, faces, uvs = [], [], []
    for row in range(levels):
        fraction = row / (levels - 1)
        radius = (1.28 - .32 * fraction) * (.76 if row == levels - 1 else 1.0)
        for i in range(sides):
            angle = TAU * i / sides
            edge = radius * rng.uniform(.83, 1.16)
            x = center[0] + math.cos(angle) * spans[0] * edge
            y = center[1] + math.sin(angle) * spans[1] * edge
            z = center[2] + spans[2] * (fraction + rng.uniform(-.045, .045))
            verts.append((x, y, z))
    verts.append((center[0], center[1], center[2] + spans[2] * 1.012))
    for row in range(levels - 1):
        for i in range(sides):
            k, j = row * sides, (i + 1) % sides
            faces.extend([(k + i, k + j, k + sides + i), (k + j, k + sides + j, k + sides + i)])
    for i in range(sides):
        faces.append(((levels - 1) * sides + i, (levels - 1) * sides + (i + 1) % sides, len(verts) - 1))
    for face in faces:
        uvs.append(tuple((verts[i][0] * .26 + verts[i][1] * .19, verts[i][2] * .37 + verts[i][1] * .18)
                         for i in face))
    mesh(name, verts, faces, mat, uvs)


def promontory(basalt):
    bark = material("Palm bark", (.125, .085, .053), .62)
    bark_ridge = material("Palm leaf scars", (.24, .16, .073), .54)
    leaves = [material("Palm leaflet %d" % i, c, .38) for i, c in enumerate(
        [(.038, .10, .046), (.070, .155, .064), (.12, .205, .079)])]
    rock("Main basalt headland", (0, -.45, -13.7), (5.1, 4.25, 13.25), basalt, 30, 10)
    for i in range(32):
        theta = i * TAU / 32 + rng.uniform(-.08, .08)
        x, y = 4.3 * math.cos(theta), 3.45 * math.sin(theta) - .32
        z = rng.uniform(-5.0, -1.1)
        rock("Jagged basalt buttress", (x, y, -13.45), (rng.uniform(.5, 1.5), rng.uniform(.58, 1.67), 13.2 + z),
             basalt, 8, 7)
    for i in range(19):
        x, y = rng.uniform(-6.1, 5.8), rng.uniform(-1.4, 5.3)
        if abs(x) < 3.2 and y < 3.4:
            continue
        z = -9.8 if y > 4.0 else -2.7
        rock("Wave-cut boulder", (x, y, z), (rng.uniform(.36, 1.1), rng.uniform(.36, 1.35), rng.uniform(.85, 1.7)),
             basalt, 7, 4)

    for x, y, z, h, lean in [(-4.21, -.3, -.7, 5.6, -1.54), (4.16, .1, -1.16, 5.6, 1.35),
                              (4.95, 1.73, -2.2, 4.5, 1.48), (-3.76, 2.16, -1.28, 3.9, -1.13)]:
        points = [Vector((x + lean * (i / 31) ** 1.7, y - .65 * (i / 31) ** 1.3,
                          z + h * i / 31)) for i in range(32)]
        for i in range(len(points) - 1):
            r = .18 - .077 * i / 31
            rod("Bent palm trunk", points[i], points[i + 1], r, bark, 12, r - .002)
            rod("Palm growth ring", points[i], points[i].lerp(points[i + 1], .20), r + .014, bark_ridge, 12)
        crown = points[-1]
        for n in range(9):
            theta = n * TAU / 9 + rng.uniform(-.23, .23)
            reach = Vector((math.cos(theta), math.sin(theta), 0)) * rng.uniform(1.30, 2.26)
            cross = Vector((-math.sin(theta), math.cos(theta), 0))
            stem = [crown + reach * t + Vector((abs(lean) * .24 * t * t * math.copysign(1, lean),
                      -.44 * t * t, (.44 + .32 * math.sin(n)) * math.sin(math.pi * t) - .77 * t * t))
                    for t in (i / 24 for i in range(25))]
            cable("Arching frond rib", stem, .017, bark_ridge)
            verts, faces = [], []
            for i in range(3, 24):
                t = i / 24
                span = .48 * math.sin(math.pi * t) ** .65
                forward = (stem[i + 1] - stem[i]).normalized()
                for side in (-1, 1):
                    base = stem[i]
                    end = base + side * span * cross + .24 * forward - Vector((0, 0, .20 + .12 * t))
                    mid = base.lerp(end, .52)
                    offset = len(verts)
                    verts.extend([base, mid - .052 * forward, mid + Vector((0, 0, .026)),
                                  mid + .048 * forward, end])
                    faces.extend([(offset, offset + 1, offset + 2), (offset, offset + 2, offset + 3),
                                  (offset + 1, offset + 4, offset + 2), (offset + 2, offset + 4, offset + 3)])
            leaf = mesh("Wind-torn palm leaflets", verts, faces, leaves[n % len(leaves)])
            leaf.active_material.use_backface_culling = False


def export(name, build, *materials):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    build(*materials)
    path = ROOT / "assets" / (name + ".glb")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_apply=True,
                             export_image_format="AUTO", export_yup=True)
    print(f"{path.name}: {path.stat().st_size:,} bytes", flush=True)


def main():
    bpy.context.scene.render.image_settings.quality = 87
    with tempfile.TemporaryDirectory(prefix="bake-", dir=ROOT / "tools") as temp:
        folder = Path(temp)
        brass = baked_material("Machined Brass", (.76, .48, .20), .235, .88, folder)
        wood = baked_material("Timber", (.25, .16, .116), .32, 0.0, folder)
        canvas = baked_material("Canvas", (.53, .44, .32), .78, 0.0, folder)
        basalt = baked_material("Basalt", (.16, .185, .218), .42, 0.04, folder)
        export("instrument", instrument, brass)
        export("platform", platform, wood, canvas)
        export("promontory", promontory, basalt)
    size = sum(path.stat().st_size for path in (ROOT / "assets").glob("*.glb"))
    if size > 35_000_000:
        raise RuntimeError(f"GLBs exceed 35 MB: {size:,} bytes")
    print(f"Total GLB size: {size:,} bytes")


if __name__ == "__main__":
    main()
