"""Build the original CC0 Sobral camp and bake its three 2048² PBR atlases."""
from collections import defaultdict
from math import cos, pi, sin
from pathlib import Path
import random

import bpy
from mathutils import Vector
import numpy as np

OUT = Path(__file__).resolve().parents[1] / "assets"
OUT.mkdir(exist_ok=True)
RNG = random.Random(1919)
# Blender axes: X across the camp, +Y toward the colonnade, Z up.
# Colors are sRGB. Bake roughness in green and metallic in blue for glTF.
SURFACES = {
    "Limewash": ((.92, .81, .64), .84, 0, .09),
    "Ochre trim": ((.73, .40, .16), .76, 0, .12),
    "Fired clay": ((.64, .25, .13), .77, 0, .14),
    "Sertao earth": ((.66, .32, .18), .99, 0, .21),
    "Limestone": ((.69, .56, .42), .86, 0, .16),
    "Dry foliage": ((.34, .40, .17), .79, 0, .12),
    "Bark": ((.39, .27, .16), .95, 0, .17),
    "Brass": ((.76, .55, .25), .27, .92, .11),
    "Timber": ((.50, .29, .15), .72, 0, .17),
    "Gunmetal": ((.19, .21, .20), .33, .81, .07),
    "Optical glass": ((.13, .29, .27), .15, .57, .01),
    "Canvas": ((.72, .62, .43), .96, 0, .09),
    "Leather": ((.22, .14, .10), .87, 0, .13),
    "Silvered glass": ((.63, .76, .81), .13, .94, .01),
    "Dry grass": ((.67, .54, .28), .89, 0, .12),
}
TILES = {name: index for index, name in enumerate(SURFACES)}
BATCH = {}


def atlas_image(name, data, linear=False):
    size = len(data)
    image = bpy.data.images.new(name, width=size, height=size, alpha=False)
    if linear:
        image.colorspace_settings.name = "Non-Color"
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[:, :, :3] = data
    image.pixels.foreach_set(rgba.ravel())
    image.pack()
    return image


def bake_materials(materials):
    size = 2048
    color, normal, packed = (np.zeros((size, size, 3), dtype=np.float32) for _ in range(3))
    y, x = np.mgrid[0:512, 0:512] / 512
    for name in materials:
        rgb, roughness, metal, relief = SURFACES[name]
        rng = np.random.default_rng(1919 + TILES[name])
        layers = np.zeros_like(x)
        for cells, weight in ((5, .55), (17, .27), (59, .12), (137, .06)):
            grid = rng.uniform(-1, 1, (cells, cells))
            iy, ix = (y * cells).astype(int), (x * cells).astype(int)
            fy, fx = y * cells - iy, x * cells - ix
            fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
            jy, jx = (iy + 1) % cells, (ix + 1) % cells
            layers += weight * (
                (grid[iy, ix] * (1 - fx) + grid[iy, jx] * fx) * (1 - fy)
                + (grid[jy, ix] * (1 - fx) + grid[jy, jx] * fx) * fy
            )
        if name in ("Timber", "Bark", "Brass", "Gunmetal"):
            layers += .13 * np.sin(2 * pi * (x * 33 + layers * 1.9))
        if name == "Canvas":
            layers += .12 * np.sin(2 * pi * x * 92) * np.sin(2 * pi * y * 92)
        if name == "Limewash":
            layers -= .19 * np.maximum(0, -layers) ** 2 * (1 + np.cos(x * 2 * pi))
        tile = TILES[name]
        slot = np.s_[512 * (tile // 4):512 * (tile // 4 + 1), 512 * (tile % 4):512 * (tile % 4 + 1)]
        color[slot] = np.clip(np.asarray(rgb)[None, None, :] * (1 + relief * 2 * layers[:, :, None]), 0, 1)
        dy, dx = np.gradient(layers, axis=(0, 1))
        xyz = np.stack((-dx * relief * 45, -dy * relief * 45, np.ones_like(x)), axis=-1)
        normal[slot] = .5 + .5 * xyz / np.linalg.norm(xyz, axis=-1, keepdims=True)
        packed[slot] = np.stack((np.ones_like(x), np.clip(roughness + layers * relief, 0, 1), np.full_like(x, metal)), axis=-1)

    atlases = (
        atlas_image("Sobral Base Color", color),
        atlas_image("Sobral Tangent Normal", normal, linear=True),
        atlas_image("Sobral Roughness Metallic", packed, linear=True),
    )
    for name in materials:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        links = mat.node_tree.links
        bsdf = nodes.get("Principled BSDF")
        maps = [nodes.new("ShaderNodeTexImage") for _ in atlases]
        for node, image in zip(maps, atlases):
            node.image = image
        normal_map = nodes.new("ShaderNodeNormalMap")
        channels = nodes.new("ShaderNodeSeparateColor")
        links.new(maps[0].outputs["Color"], bsdf.inputs["Base Color"])
        links.new(maps[1].outputs["Color"], normal_map.inputs["Color"])
        links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
        links.new(maps[2].outputs["Color"], channels.inputs["Color"])
        links.new(channels.outputs["Green"], bsdf.inputs["Roughness"])
        links.new(channels.outputs["Blue"], bsdf.inputs["Metallic"])


def geometry(material, points, faces, bevel=0.0, smooth=False):
    vertices, polygons = BATCH.setdefault((material, bevel, smooth), ([], []))
    base = len(vertices)
    vertices.extend(points)
    polygons.extend(tuple(base + index for index in face) for face in faces)


def box(material, center, size, bevel=.018, direction=None):
    frame = Vector(direction).to_track_quat("Z", "Y") if direction else None
    points = []
    for z in (-1, 1):
        for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            point = Vector((x * size[0], y * size[1], z * size[2])) * .5
            points.append(Vector(center) + (frame @ point if frame else point))
    geometry(material, points, [(3, 2, 1, 0), (4, 5, 6, 7)] + [
        (i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4) for i in range(4)
    ], bevel)


def beam(material, a, b, width, depth=None):
    a, b = Vector(a), Vector(b)
    box(material, (a + b) * .5, (width, depth or width, (b - a).length), min(width * .12, .018), b - a)


def rings(material, a, b, profile, sides=40):
    a, axis = Vector(a), Vector(b) - Vector(a)
    u = axis.normalized().cross(Vector((0, 0, 1)))
    if u.length < .001:
        u = Vector((1, 0, 0))
    u = u.normalized()
    v = axis.normalized().cross(u)
    points = [
        a + axis * distance + radius * (u * cos(2 * pi * i / sides) + v * sin(2 * pi * i / sides))
        for distance, radius in profile for i in range(sides)
    ]
    geometry(material, points, [
        (row * sides + i, row * sides + (i + 1) % sides,
         (row + 1) * sides + (i + 1) % sides, (row + 1) * sides + i)
        for row in range(len(profile) - 1) for i in range(sides)
    ], smooth=True)


def cylinder(material, a, b, radius, end_radius=None, sides=32):
    end = radius if end_radius is None else end_radius
    rings(material, a, b, [(0, radius * .88), (.08, radius), (.92, end), (1, end * .88)], sides)


def disc(material, center, direction, radius, depth, sides=0):
    a = Vector(center)
    b = a + Vector(direction).normalized() * depth
    sides = sides or (12 if radius < .04 else 48)
    rings(material, a, b, [(0, 0), (0, radius * .88), (.12, radius), (.86, radius), (1, radius * .88), (1, 0)], sides)


def arch(x, y):
    radius, spring = 1.49, 2.14
    for side in (-1, 1):
        dx = x + side * (radius + .19)
        box("Limewash", (dx, y, spring * .5), (.38, .64, spring))
        box("Ochre trim", (dx, y, .26), (.49, .79, .52))
        box("Ochre trim", (dx, y, spring), (.5, .8, .13))
    for i in range(19):
        a, b = i * pi / 19, (i + 1) * pi / 19
        for material, outer, width in (("Limewash", 1.88, .64), ("Ochre trim", 1.69, .76)):
            inner = radius if material == "Ochre trim" else 1.63
            points = [
                (x + r * cos(t), y + d, spring + r * sin(t))
                for d in (-width / 2, width / 2)
                for r, t in ((inner, a), (outer, a), (outer, b), (inner, b))
            ]
            geometry(material, points, [(0, 1, 2, 3), (7, 6, 5, 4), (4, 5, 1, 0),
                                         (5, 6, 2, 1), (6, 7, 3, 2), (7, 4, 0, 3)], .012)
        if abs(cos((a + b) * .5)) < .96:
            # Fill the spandrel above the curved masonry with plaster.
            points = [
                (x + 1.87 * cos(t), y + depth, z)
                for depth in (-.319, .319)
                for t, z in ((a, spring + 1.87 * sin(a)), (b, spring + 1.87 * sin(b)), (b, 4.18), (a, 4.18))
            ]
            geometry("Limewash", points, [(3, 2, 1, 0), (4, 5, 6, 7)])
    for side in (-1, 1):
        box("Limewash", (x + side * 1.80, y, 3.13), (.22, .63, 2.06))


def roof(front, left, right):
    length = 2.45
    for side in (-1, 1):
        for row in range(8):
            for column in range(round((right - left) / .29)):
                x = left + .14 + column * .29 + (row % 2) * .025
                y = front + side * (row * length / 8)
                z = 5.29 - (row * .105) + RNG.uniform(-.009, .009)
                points = [(x + .152 * cos(i * pi / 8), y + k * side * .355,
                           z + .078 * sin(i * pi / 8) - k * .112)
                          for k in (0, 1) for i in range(9)]
                geometry("Fired clay", points, [
                    (i, i + 1, i + 10, i + 9) if side == -1 else (i + 9, i + 10, i + 1, i)
                    for i in range(8)
                ], smooth=True)


def palm(x, y, height):
    def trunk(t):
        return Vector((x + t * t * .73, y + .32 * t, height * t))

    for i in range(24):
        t = i / 24
        cylinder("Bark", trunk(t), trunk(t + 1 / 24), .19 - .087 * t, sides=12)
    head = trunk(1)
    for j in range(11):
        angle = j * 2 * pi / 11 + RNG.uniform(-.2, .2)
        arm = Vector((cos(angle), sin(angle), 0))
        cross = Vector((-arm.y, arm.x, .1))
        size = RNG.uniform(1.52, 2.22)
        for i in range(12):
            t = i / 12
            s = (i + 1) / 12
            a = head + arm * size * t + Vector((0, 0, sin(t * pi) * .73 - t * t * .77))
            b = head + arm * size * s + Vector((0, 0, sin(s * pi) * .73 - s * s * .77))
            for sign in (-1, 1):
                blade = b + arm * .20 + cross * sign * (.37 * sin(pi * (t + .05)))
                blade.z -= .21
                geometry("Dry foliage", (a, b, blade, (a + blade) * .5 + cross * .07), [(0, 1, 2, 3)])


def acacia(x, y, height):
    a, b = Vector((x, y, 0)), Vector((x + .27, y - .21, height * .62))
    cylinder("Bark", a, b, .21, .12, 16)
    for i in range(8):
        angle = i * pi / 4
        direction = Vector((cos(angle), sin(angle), 0))
        end = b + direction * RNG.uniform(1.08, 2) + Vector((0, 0, height * .38))
        cylinder("Bark", b, end, .084, .032, 12)
        for j in range(7):
            center = end + direction * RNG.uniform(-.38, .52) + Vector((RNG.uniform(-.54, .54), RNG.uniform(-.54, .54), RNG.uniform(-.13, .24)))
            disc("Dry foliage", center, (0, 0, 1), RNG.uniform(.44, .79), RNG.uniform(.12, .27), sides=14)


def courtyard():
    # Raised porch, shade behind the arcade, and a clear limewashed banding wall.
    box("Sertao earth", (0, 4, -.26), (86, 84, .45), .07)
    box("Limestone", (-.8, 8.3, .07), (17.1, 4.9, .26))
    box("Fired clay", (-.8, 8.2, .22), (17.1, 4.9, .07))
    box("Limewash", (-.8, 10.8, 2.24), (17.1, .64, 4.5))
    for x in (-6.85, -2.9, 1.05):
        arch(x, 6.62)
    box("Limewash", (5.39, 6.61, 2.1), (4.94, .66, 4.2))
    box("Fired clay", (5.39, 6.22, .16), (4.94, .18, .32))
    for x in (-8.85, -4.87, -.93, 3.02, 7.84):
        box("Ochre trim", (x, 6.19, 2.13), (.22, .25, 4.21))
        box("Limestone", (x, 6.17, .32), (.39, .37, .55))
    box("Ochre trim", (-.5, 6.53, 4.26), (17.13, .85, .22))
    box("Limewash", (-.5, 6.5, 4.43), (17.25, .83, .14))
    box("Timber", (-.5, 6.59, 4.54), (17.3, .44, .12))
    roof(8.9, -9.37, 8.25)
    for i in range(44):
        x = RNG.uniform(-9, 7.5)
        box("Limestone", (x, RNG.uniform(4.97, 6.02), -.008),
            (RNG.uniform(.18, .52), RNG.uniform(.21, .48), .07), .021)
    for x, y, h in ((-10.4, 5.4, 6.6), (-12.0, 13, 7.9), (9.2, 9.5, 8.6), (11.9, 12.4, 6.8)):
        palm(x, y, h)
    for x, y, h in ((-14, 12, 5.0), (12.4, 5, 4.7), (-19, 22, 5.4), (19, 18, 5.1), (20, 26, 3.2)):
        acacia(x, y, h)
    for direction in (-1, 1):
        for i in range(8):
            x = direction * (9.2 + 1.41 * i)
            y = 1.2 + i * .63
            box("Timber", (x, y, .58), (.12, .15, 1.22))
            if i:
                for z in (.43, .92):
                    beam("Timber", (previous, y - .63, z), (x, y, z), .078)
            previous = x
    for _ in range(340):
        x, y = RNG.uniform(-23, 23), RNG.uniform(-12, 22)
        if -7.5 < x < 7.5 and -4.0 < y < 11.2:
            continue
        if RNG.random() < .27:
            size = RNG.uniform(.037, .153)
            box("Limestone", (x, y, .016), (size * 1.66, size, size * .64), .012)
        else:
            for _ in range(6):
                dx, dy = RNG.uniform(-.13, .13), RNG.uniform(-.13, .13)
                geometry("Dry grass", [(x + dx, y + dy, 0), (x + dx + .018, y + dy, 0),
                                       (x + dx * 2.9, y + dy * 2.9, RNG.uniform(.09, .27))], [(0, 1, 2)])


def trestle(x, y, z, span):
    box("Timber", (x, y, z), (span, .20, .19))
    for sign in (-1, 1):
        beam("Timber", (x + sign * span * .54, y, .03), (x + sign * span * .32, y, z), .125)
        disc("Gunmetal", (x + sign * span * .34, y - .117, z), (0, -1, 0), .034, .022)
    box("Timber", (x, y, z * .39), (span * .91, .12, .11))


def crate(x, y, width, height):
    for i in range(6):
        box("Timber", (x, y - .38 + i * .153, height * .5), (width, .146, height))
    for sign in (-1, 1):
        for y_offset in (-.36, .36):
            box("Timber", (x + sign * width * .45, y + y_offset, height * .49), (.08, .12, height * 1.03))
        box("Gunmetal", (x + sign * width * .31, y - .469, height * .88), (.11, .018, .09), .008)


def coelostat(x, y, height, aperture, width):
    box("Timber", (x, y, .24), (width * 1.23, width * 1.3, .44))
    box("Gunmetal", (x, y, .48), (width, width, .08))
    disc("Gunmetal", (x, y, .51), (0, 0, 1), width * .44, .19)
    disc("Brass", (x, y, .65), (0, 0, 1), width * .49, .052)
    for side in (-1, 1):
        support = x + side * aperture * .98
        beam("Gunmetal", (support, y + .09, .59), (support, y, height), .075)
        disc("Brass", (support, y, height), (side, 0, 0), .105, .045)
        for j in range(12):
            t = j * pi / 6
            disc("Gunmetal", (support, y + cos(t) * .07, height + sin(t) * .07), (side, 0, 0), .009, .012)
    # Face bisects the upward incident ray and outgoing horizontal ray.
    normal = Vector((0, -.75, .66))
    center = Vector((x, y, height))
    disc("Brass", center - normal * .045, normal, aperture * .61, .062)
    disc("Silvered glass", center + normal * .016, normal, aperture * .51, .022)
    box("Gunmetal", (x + width * .40, y - width * .29, .82), (.23, .29, .39))
    for j in range(24):
        t = j * pi / 12
        disc("Gunmetal", (x + cos(t) * width * .46, y + sin(t) * width * .46, .704), (0, 0, 1), .013, .015)


def telescope(cortie):
    x, y, z = (-2.22, -.28, 1.42) if cortie else (2.36, .32, 1.54)
    length = 5.7912 if cortie else 3.43
    radius = .082 if cortie else .233
    body = "Brass" if cortie else "Gunmetal"
    front, back = y + length * .5, y - length * .5
    rings(body, (x, back, z), (x, front, z),
          [(0, radius * .96), (.02, radius), (.98, radius), (1, radius * 1.11)], 80)
    for distance in (.03, .14, .35, .66, .89, .985):
        at = back + length * distance
        disc("Gunmetal" if cortie else "Brass", (x, at - .021, z), (0, 1, 0), radius * 1.14, .042)
        for j in range(18):
            angle = j * pi / 9
            radial = Vector((cos(angle), 0, sin(angle)))
            disc("Brass" if cortie else "Gunmetal",
                 Vector((x, at, z)) + radial * radius * 1.128, radial, .009 if cortie else .016, .011)
    hood = radius * (1.65 if cortie else 1.25)
    rings(body, (x, front - .13, z), (x, front + .29, z),
          [(0, radius), (.12, hood), (.92, hood), (1, hood * .94), (.99, hood * .79), (.31, hood * .79)], 80)
    disc("Optical glass", (x, front + .038, z), (0, 1, 0), .0508 if cortie else .1651, .039)
    box("Leather", (x, back - .18, z), (radius * 3.3, .35, radius * 3.1))
    disc("Brass", (x, back - .35, z), (0, -1, 0), radius * .60, .23)
    disc("Optical glass", (x, back - .57, z), (0, -1, 0), radius * .42, .025)
    for at in (back + length * .21, front - length * .21):
        trestle(x, at, z - radius - .087, .94 if cortie else 1.18)
    coelostat(x, front + .94, z, .2032 if cortie else .4064, .76 if cortie else 1.18)
    crate(x + (.94 if cortie else 1.06), back + .27, .72, .47)
    crate(x - (.92 if cortie else 1.09), front - .12, .66, .32)

    if not cortie:
        for side in (-1, 1):
            xx = x + side * 1.29
            for yy in (y - .87, y + 2.22):
                beam("Timber", (xx, yy, .05), (xx, yy, 2.59), .075)
                anchor = (xx + side * .91, yy - .18, .04)
                cylinder("Leather", (xx, yy, 2.56), anchor, .014, sides=8)
                cylinder("Timber", anchor, (anchor[0], anchor[1], .17), .036, sides=8)
        nx, ny = 32, 42
        points = []
        for row in range(ny + 1):
            v = row / ny
            for column in range(nx + 1):
                u = column / nx
                points.append((x + (u - .5) * 2.65, y - .90 + v * 3.14,
                               2.56 + .44 * sin(pi * u) - .24 * sin(pi * v)
                               + .046 * sin(v * 11 * pi + u * 4) * (1 - sin(pi * u))))
        geometry("Canvas", points, [
            (i, i + 1, i + nx + 2, i + nx + 1)
            for row in range(ny) for column in range(nx) for i in [row * (nx + 1) + column]
        ], smooth=True)


def export(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bake_materials(sorted({key[0] for key in BATCH}))
    for (material, bevel, smooth), (vertices, faces) in BATCH.items():
        mesh = bpy.data.meshes.new(material)
        mesh.from_pydata(vertices, [], faces)
        mesh.update()
        obj = bpy.data.objects.new(material, mesh)
        bpy.context.collection.objects.link(obj)
        mesh.materials.append(bpy.data.materials[material])
        if bevel:
            modifier = obj.modifiers.new("Machined or weathered edge", "BEVEL")
            modifier.width = bevel
            modifier.segments = 2
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        # Box projection into each material's atlas tile. Per-face bounds
        # keep adjacent islands away from tile borders through the mip chain.
        uv = mesh.uv_layers.new(name="Sobral PBR")
        tile = TILES[material]
        offset = ((tile % 4) * .25, (tile // 4) * .25)
        bounds = [(min(p[axis] for p in vertices), max(p[axis] for p in vertices)) for axis in range(3)]
        for polygon in mesh.polygons:
            polygon.use_smooth = smooth
            axis = max(range(3), key=lambda i: abs(polygon.normal[i]))
            axes = [(axis + 1) % 3, (axis + 2) % 3]
            for index in polygon.loop_indices:
                point = mesh.vertices[mesh.loops[index].vertex_index].co
                uv.data[index].uv = tuple(
                    offset[i] + .006 + .238 * (point[dim] - bounds[dim][0]) / max(.001, bounds[dim][1] - bounds[dim][0])
                    for i, dim in enumerate(axes)
                )
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_tangents=True,
    )
    BATCH.clear()


courtyard()
export("courtyard")
telescope(cortie=True)
export("cortie_4in")
telescope(cortie=False)
export("astrograph_13in")
