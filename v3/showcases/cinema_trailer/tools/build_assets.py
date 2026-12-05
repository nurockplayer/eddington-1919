"""Blender 5.3 background build. Coordinates below are in Godot space."""

import math
import random
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

TAU = math.tau
OUT = Path(__file__).resolve().parents[1] / "assets"
OUT.mkdir(exist_ok=True)
palette = {}


def world(point):
    x, y, z = point
    return Vector((x, -z, y))


def material(name, color, metal=0, roughness=0.6, emission=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Emission Color"].default_value = (*color, 1)
    bsdf.inputs["Emission Strength"].default_value = emission
    palette[name] = mat
    return mat


def image(name, rgb, srgb):
    size = 2048
    texture = bpy.data.images.new(name, width=size, height=size, alpha=False)
    texture.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[:, :, :3] = rgb
    texture.pixels.foreach_set(rgba.ravel())
    texture.pack()
    return texture


def baked_material(name, color, metal, roughness, grain, variation):
    mat = material(name, color, metal, roughness)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    albedo = nodes.new("ShaderNodeTexImage")
    albedo.image = image(name + " · sRGB albedo 2K", color * (1 + grain[:, :, None] * variation), True)
    links.new(albedo.outputs["Color"], bsdf.inputs["Base Color"])
    surfaces = np.ones((2048, 2048, 3), dtype=np.float32)
    surfaces[:, :, 1] = roughness + grain * variation * 0.14
    surfaces[:, :, 2] = metal
    finish = nodes.new("ShaderNodeTexImage")
    finish.image = image(name + " · linear metallic roughness 2K", surfaces, False)
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(finish.outputs["Color"], split.inputs["Color"])
    links.new(split.outputs["Green"], bsdf.inputs["Roughness"])
    links.new(split.outputs["Blue"], bsdf.inputs["Metallic"])
    return mat


def materials():
    u = np.arange(2048, dtype=np.float32)[None, :] * TAU / 2048
    v = u.T
    hardwood = np.sin(34 * v + 2 * np.sin(2 * u) + np.sin(3 * v)) * .55
    hardwood += .25 * np.sin(119 * v + np.sin(4 * u + v))
    hardwood += .20 * np.sin(13 * v + 2 * np.cos(u - 2 * v))
    brushed = .45 * np.sin(139 * v + .24 * np.sin(5 * u)) + .26 * np.sin(399 * v + .22 * np.cos(7 * u))
    brushed += .23 * np.sin(711 * v + .14 * np.sin(11 * u))
    baked_material("walnut", np.array([.27, .143, .092]), 0, .65, hardwood, .32)
    baked_material("brass", np.array([.74, .51, .24]), .76, .29, brushed, .18)
    material("bright_brass", (.77, .53, .24), .64, .27)
    material("dark_brass", (.26, .14, .043), .66, .41)
    material("ink", (.026, .020, .014), 0, .72)
    material("paint", (.019, .038, .049), .32, .71)
    material("steel", (.21, .25, .29), .62, .36)
    material("paper", (.69, .52, .34), 0, .82)
    material("edge", (.39, .24, .14), 0, .75)
    material("wax", (.27, .016, .018), 0, .37)
    material("ruby", (.56, .006, .013), 0, .31, .6)
    material("flame", (1, .38, .08), 0, .32, 3.2)
    material("glass", (.028, .13, .15), .68, .16)
    material("window", (.038, .12, .195), .34, .37, .18)
    material("lantern_glass", (1, .68, .29), 0, .35, 1.6)
    material("portrait", (.17, .074, .041), 0, .88)
    material("vellum", (.53, .35, .21), .03, .75)
    material("wig", (.38, .235, .137), .08, .71)


def finish(obj, name, mat, bevel=0):
    obj.name = name
    obj.data.materials.append(palette[mat])
    if bevel:
        bevel_mod = obj.modifiers.new("Machined edges", "BEVEL")
        bevel_mod.width = bevel
        bevel_mod.segments = 3
        normals = obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
        normals.keep_sharp = True
    return obj


def box(name, at, size, mat, bevel=.025):
    bpy.ops.mesh.primitive_cube_add(size=1, location=world(at))
    obj = bpy.context.object
    obj.scale = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, name, mat, bevel)


def tube(name, a, b, radius, mat, bevel=.015, sides=48):
    start, end = world(a), world(b)
    axis = end - start
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=sides, radius=radius, depth=axis.length, location=(start + end) / 2
    )
    obj = bpy.context.object
    obj.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    return finish(obj, name, mat, bevel)


def hoop(name, at, radius, rim, mat, normal=(0, 0, 1)):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=96, minor_segments=12, location=world(at), major_radius=radius, minor_radius=rim
    )
    obj = bpy.context.object
    obj.rotation_euler = world(normal).to_track_quat("Z", "Y").to_euler()
    for face in obj.data.polygons:
        face.use_smooth = True
    return finish(obj, name, mat)


def ellipsoid(name, at, size, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1, location=world(at))
    obj = bpy.context.object
    obj.scale = (size[0], size[2], size[1])
    for face in obj.data.polygons:
        face.use_smooth = True
    return finish(obj, name, mat)


def polygon(name, verts, mat):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([world(p) for p in verts], [], [tuple(range(len(verts)))])
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish(obj, name, mat)


def stroke(name, points, width, mat):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = width
    curve.bevel_resolution = 1
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for point, position in zip(spline.points, points):
        point.co = (*world(position), 1)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return finish(obj, name, mat)


def lettering(name, words, at, size, mat):
    # Single-stroke inscriptions on a four-by-six engraving grid.
    glyphs = {
        "A": "00 26 40/12 32", "B": "00 06 36 45 44 33 03/33 42 41 30 00",
        "C": "45 36 16 05 01 10 30 41", "E": "46 06 00 40/03 33",
        "H": "06 00/46 40/03 43", "I": "06 46/26 20/00 40",
        "L": "06 00 40", "N": "00 06 40 46", "O": "16 36 45 41 30 10 01 05 16",
        "R": "00 06 36 45 44 33 03/23 40", "S": "46 16 05 04 13 33 42 41 30 00",
        "T": "06 46/26 20", "U": "06 01 10 30 41 46", "W": "06 10 23 30 46",
        "1": "14 26 20/10 30", "3": "06 36 45 44 33 13/33 42 41 30 00",
        "5": "46 06 03 33 42 41 30 00", "6": "46 26 15 03 01 10 30 41 42 33 03",
        "9": "43 13 04 05 16 36 45 41 30 10", "/": "00 46",
        ".": "10 20", "″": "16 15 04/36 35 24",
    }
    x, y, z = at
    for index, letter in enumerate(words):
        if letter == " ":
            continue
        left = x + (5.6 * (index - (len(words) - 1) / 2) - 2) * size / 8
        for line in glyphs[letter].split("/"):
            points = [(left + int(p[0]) * size / 8, y + int(p[1]) * size / 8, z)
                      for p in line.split()]
            stroke(name, points, size * .042, mat)


def pivot(name, at):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = world(at)
    bpy.context.view_layer.update()
    return obj


def attach(obj, parent):
    bpy.context.view_layer.update()
    pose = obj.matrix_world.copy()
    obj.parent = parent
    obj.matrix_world = pose


def bolts(name, center, radius, number, cap=.045):
    x, y, z = center
    for i in range(number):
        theta = i * TAU / number
        px, py = x + radius * math.cos(theta), y + radius * math.sin(theta)
        tube(name, (px, py, z), (px, py, z + .041), cap, "bright_brass", .007, 12)


def table(width=8):
    box("Satin walnut bench", (0, 1.02, -.55), (width, .22, 2.65), "walnut", .065)
    box("Walnut apron", (0, .77, .7), (width - .18, .32, .12), "walnut")
    box("Fine brass inlay", (0, 1.014, .785), (width - .13, .018, .012), "dark_brass", .003)
    for x in [-width * .43, width * .43]:
        for z in [-1.62, .52]:
            box("Turned square leg", (x, .42, z), (.22, .91, .23), "walnut")


def cambridge():
    table()
    for x in [-5.45, 5.45]:
        box("Walnut side panelling", (x, 2.75, -3.7), (4.25, 5.5, .2), "walnut")
        box("Reeded column", (x * .64, 2.75, -3.57), (.18, 5.5, .28), "dark_brass")
    center = (-.38, 3.2, -3.82)
    hoop("Observatory window", center, 2.9, .096, "dark_brass")
    hoop("Lead window inner bead", center, 2.62, .022, "brass")
    tube("Blue observatory glass", (-.38, 3.2, -4.06), (-.38, 3.2, -4.01), 2.84, "window", .015, 96)
    for i in range(12):
        theta = i * TAU / 12
        x, y, z = center
        tube("Lead came", (x, y, z), (x + 2.83 * math.cos(theta), y + 2.83 * math.sin(theta), z),
             .026, "dark_brass", .003, 12)
    center = (-1.17, 2.36, -.29)
    tube("Orrery plinth", (-1.17, 1.13, -.29), (-1.17, 1.32, -.29), .57, "walnut")
    tube("Engraved armillary foot", (-1.17, 1.32, -.29), (-1.17, 1.44, -.29), .47, "brass")
    tube("Armillary spindle", (-1.17, 1.41, -.29), (-1.17, 2.36, -.29), .065, "dark_brass")
    moving = pivot("CambridgeGimbal", center)
    for radius, normal in [(1.01, (.18, .20, 1)), (.90, (.85, -.25, .35)), (.84, (-.2, .94, .35)), (.69, (.45, .59, .65))]:
        ring = hoop("Armillary graduated arc", center, radius, .034, "brass", normal)
        attach(ring, moving)
    for i in range(72):
        angle = TAU * i / 72
        at = (-1.17 + 1.015 * math.cos(angle), 2.36 + 1.015 * math.sin(angle), -.234 - .17 * math.cos(angle) - .20 * math.sin(angle))
        attach(ellipsoid("Graduation", at, (.013, .013, .012), "dark_brass"), moving)
    attach(ellipsoid("Central sun", center, (.20, .20, .20), "bright_brass"), moving)
    attach(ellipsoid("Planet", (-.62, 2.67, -.23), (.086, .086, .086), "glass"), moving)
    for lo, hi, radius in [(1.13, 1.28, .37), (1.28, 1.49, .29), (1.49, 1.81, .09), (1.81, 1.98, .23)]:
        tube("Turned oil lamp", (1.68, lo, -.66), (1.68, hi, -.66), radius, "brass")
    ellipsoid("Oil reservoir", (1.68, 1.46, -.66), (.32, .19, .29), "brass")
    ellipsoid("Lamp flame", (1.68, 2.18, -.66), (.105, .25, .105), "flame")
    for y, radius in [(1.97, .20), (2.21, .22), (2.52, .16)]:
        hoop("Lamp chimney guard", (1.68, y, -.66), radius, .014, "dark_brass", (0, 1, 0))
    for x in [1.47, 1.89]:
        stroke("Chimney strut", [(x, 1.97, -.66), (x, 2.27, -.66), (1.68 + .15 * math.copysign(1, x - 1.68), 2.52, -.66)], .012, "brass")
    box("Berlin envelope", (.84, 1.47, .43), (1.37, .68, .058), "paper", .021)
    polygon("Triangular envelope flap", [(.18, 1.77, .463), (.84, 1.42, .471), (1.50, 1.77, .463)], "edge")
    ellipsoid("Red wax seal", (.84, 1.45, .489), (.14, .12, .036), "wax")
    hoop("Wax monogram border", (.84, 1.45, .521), .079, .006, "wax")
    lettering("Wax monogram", "AE", (.84, 1.419, .53), .077, "wax")
    lettering("Envelope inscription", "BERLIN   /   1915", (.84, 1.23, .468), .080, "ink")


def atlantic():
    box("Pitch-dark deck", (0, .02, 1.72), (10, .21, 6.1), "walnut")
    box("Copper deck rim", (0, .14, -1.31), (10, .13, .12), "dark_brass")
    for i in range(-11, 12):
        box("Deck seam", (i * .41, .13, 1.55), (.014, .017, 5.4), "ink", .002)
    for x in [-3.9, 3.9]:
        box("Wheelhouse panel", (x, 2.3, -1.32), (3.1, 4.8, .35), "paint", .05)
        box("Frame upright", (x * .65, 2.3, -1.09), (.16, 4.8, .13), "dark_brass")
    box("Wheelhouse lintel", (0, 4.69, -1.32), (6.6, .32, .35), "paint", .05)
    for z, radius, rim in [(-1.02, 2.05, .19), (-.82, 2.19, .10), (-.71, 1.94, .073), (-.56, 2.05, .027)]:
        hoop("Brass storm porthole", (.72, 2.38, z), radius, rim, "brass")
    bolts("Porthole rivet", (.72, 2.38, -.60), 2.11, 24)
    for x in [-1.43, 2.89]:
        tube("Thumb screw hinge", (x, 2.2, -.51), (x, 2.61, -.51), .12, "bright_brass")
    for lo, hi, radius, mat in [(.13, .29, .62, "brass"), (.29, .49, .48, "dark_brass"), (.49, 1.78, .39, "walnut"), (1.78, 1.97, .55, "brass")]:
        tube("Ship binnacle", (-1.55, lo, .79), (-1.55, hi, .79), radius, mat)
    ellipsoid("Binnacle dome", (-1.55, 1.94, .79), (.55, .51, .55), "brass")
    tube("Compass face", (-1.55, 1.96, 1.17), (-1.55, 1.96, 1.34), .38, "ink")
    for radius, rim in [(.38, .042), (.31, .007), (.26, .006)]:
        hoop("Compass reticle", (-1.55, 1.96, 1.36), radius, rim, "bright_brass")
    for i in range(32):
        theta = i * TAU / 32
        inner = .27 if i % 4 else .23
        stroke("Compass graduation", [(-1.55 + r * math.cos(theta), 1.96 + r * math.sin(theta), 1.366) for r in [inner, .30]], .008, "vellum")
    polygon("Compass needle", [(-1.59, 1.94, 1.38), (-1.40, 2.14, 1.38), (-1.50, 1.89, 1.38), (-1.72, 1.80, 1.38)], "paper")
    lettering("Binnacle north point", "N", (-1.55, 2.15, 1.38), .065, "paper")
    for x, mat in [(-2.11, "wax"), (-.99, "window")]:
        ellipsoid("Compass corrector ball", (x, 1.61, .84), (.18, .18, .18), mat)
        tube("Corrector bracket", (-1.55, 1.57, .84), (x, 1.57, .84), .04, "dark_brass")


def principe():
    box("Field platform", (0, -.18, -.4), (12, .34, 6.7), "walnut")
    box("Telescope rail", (-.65, .11, -.1), (4.95, .28, 1.37), "walnut", .035)
    a = Vector((-2.77, 1.40, .58))
    b = Vector((1.87, 2.70, -.55))
    delta = b - a
    for t0, t1, radius, mat in [(0, 1, .34, "brass"), (.04, .16, .39, "dark_brass"), (.42, .49, .38, "dark_brass"),
                               (.80, .88, .41, "dark_brass"), (.93, 1.05, .46, "brass"), (1.05, 1.065, .36, "glass"),
                               (-.14, -.01, .17, "steel")]:
        tube("13-inch telescope tube", a + delta * t0, a + delta * t1, radius, mat)
    for t in [.17, .50, .88, 1.06]:
        hoop("Telescope retaining ring", a + delta * t, .37 if t < .88 else .46, .026, "bright_brass", delta)
    for offset in [Vector((0, .44, .15)), Vector((0, .47, .15))]:
        tube("Finder telescope", a + delta * .16 + offset, a + delta * .57 + offset, .089, "dark_brass")
    for x, y in [(-1.84, 1.73), (.89, 2.40)]:
        for z in [-.72, .56]:
            tube("Survey mount strut", (x, .25, z), (x, y, -.14), .072, "dark_brass")
            box("Mount brass shoe", (x, .22, z), (.39, .17, .23), "brass")
        tube("Polar axis hub", (x, y, -.93), (x, y, .55), .18, "brass")
        hoop("Handwheel", (x, y, .59), .36, .033, "brass")
        for i in range(6):
            angle = i * TAU / 6
            tube("Handwheel spoke", (x, y, .59), (x + .33 * math.cos(angle), y + .33 * math.sin(angle), .59), .022, "dark_brass", .004, 16)
    box("Instrument maker plate", (-1.36, .68, .68), (1.29, .25, .06), "bright_brass")
    lettering("Aperture plate", "13 INCH   /   1919", (-1.36, .64, .715), .111, "ink")
    for x, y, z in [(-4, .55, -.7), (3.95, .60, -1.25), (4.37, .44, .22)]:
        box("Survey expedition crate", (x, y, z), (.76, y * 2, .71), "walnut", .027)
        for dx in [-.255, .255]:
            box("Crate strap", (x + dx, y, z + .36), (.043, y * 2, .022), "dark_brass", .009)


def darkroom():
    table(8)
    box("Darkroom panelling", (0, 2.8, -3.15), (12.0, 5.6, .16), "paint")
    for x in range(-5, 6):
        box("Panel join", (float(x), 2.7, -3.04), (.023, 5.1, .023), "ink", .003)
    box("Ruby safelight housing", (-2.43, 3.18, -2.91), (.86, .52, .36), "paint")
    box("Ruby inspection glass", (-2.43, 3.18, -2.705), (.66, .29, .025), "ruby", .029)
    for x in [-2.63, -2.43, -2.23]:
        box("Safelight louvers", (x, 3.18, -2.680), (.019, .35, .027), "dark_brass", .006)
    box("Measuring carriage", (-1.06, 1.22, -.23), (2.72, .16, 1.22), "brass")
    box("Micrometer anvil", (-1.07, 1.45, -.26), (1.46, .32, .89), "steel")
    box("Glass plate tray", (-1.17, 1.65, .04), (1.1, .055, .74), "dark_brass")
    for x, y, z in [(-1.20, 1.689, .052), (-.99, 1.732, .17)]:
        box("Surviving glass negative", (x, y, z), (.86, .036, .58), "glass", .011)
        for i in range(6):
            u = x + .14 * math.sin(i * 3)
            w = z + .17 * math.cos(i * 7)
            ellipsoid("Exposed star on glass", (u, y + .021, w), (.017, .008, .017), "vellum")
    for x in [-2.13, -.10]:
        tube("Micrometer support", (x, 1.28, -.32), (x, 2.11, -.32), .114, "dark_brass")
    tube("Precision spindle", (-2.18, 1.99, -.32), (.06, 1.99, -.32), .083, "steel")
    tube("Calibrated thimble", (-.61, 1.99, -.32), (.26, 1.99, -.32), .156, "brass")
    tube("Thimble grip", (.20, 1.99, -.32), (.48, 1.99, -.32), .217, "brass")
    for i in range(36):
        theta = TAU * i / 36
        yy, zz = 1.99 + .219 * math.cos(theta), -.32 + .219 * math.sin(theta)
        stroke("Knurl", [(.23, yy, zz), (.45, yy, zz)], .009, "dark_brass")
    box("Telegraph base", (1.40, 1.26, .34), (1.68, .26, .99), "walnut")
    for x in [.81, 1.92]:
        tube("Binding post", (x, 1.39, -.01), (x, 1.65, -.01), .101, "brass")
        hoop("Binding post nut", (x, 1.60, -.01), .107, .019, "dark_brass", (0, 1, 0))
    center = (1.16, 1.63, .35)
    tube("Key fulcrum", (1.16, 1.39, .35), center, .14, "brass")
    lever = pivot("TelegraphLever", center)
    attach(box("Pivoting telegraph key", (1.45, 1.65, .35), (1.20, .10, .19), "brass"), lever)
    attach(ellipsoid("Bakelite telegraph knob", (1.99, 1.75, .35), (.226, .09, .22), "ink"), lever)
    lettering("Morse reading", "1.61″", (1.42, 1.19, .845), .14, "paper")
    stroke("Coiled telegraph wire", [(2.05 + i * .026, 1.39 + .05 * math.sin(i * .65), .03 + .08 * math.cos(i * .65)) for i in range(46)], .018, "ink")


def society():
    for x in [-3.0, 0, 3.0]:
        box("Royal Society wall panel", (x, 2.69, -2.98), (2.88, 5.35, .23), "walnut", .048)
        box("Gilded panel filet", (x - 1.414, 2.69, -2.84), (.042, 5.24, .026), "dark_brass")
    x, y, z = 1.16, 3.03, -2.66
    box("Portrait frame foundation", (x, y, z), (2.43, 2.94, .29), "walnut", .092)
    box("Dark ground of the portrait", (x, y, z + .16), (1.98, 2.47, .07), "portrait", .11)
    for dx in [-1.14, 1.14]:
        box("Gilded portrait frame stile", (x + dx, y, z + .20), (.145, 2.91, .18), "brass", .041)
    for dy in [-1.38, 1.38]:
        box("Gilded portrait frame rail", (x, y + dy, z + .20), (2.42, .145, .18), "brass", .041)
    for dx, dy in [(-1.13, -1.34), (1.13, -1.34), (-1.13, 1.34), (1.13, 1.34)]:
        ellipsoid("Gilded corner patera", (x + dx, y + dy, z + .32), (.14, .14, .045), "bright_brass")
    center = (x, y + .10, z + .216)
    stroke("Etched portrait cartouche", [(x + .93 * math.cos(i * TAU / 128), y + 1.16 * math.sin(i * TAU / 128), center[2]) for i in range(129)], .011, "vellum")
    plane = z + .239
    polygon("Newton's draped gown", [(x + dx, y + dy, plane) for dx, dy in [
        (-.70, -.81), (-.79, -.64), (-.68, -.33), (-.22, -.05), (.29, -.08), (.64, -.44), (.73, -.81), (.44, -.97), (-.42, -.98)]], "ink")
    ellipsoid("Newton's wig silhouette", (x - .14, y + .23, plane + .031), (.47, .68, .043), "wig")
    ellipsoid("Newton's face", (x + .047, y + .39, plane + .069), (.269, .383, .056), "vellum")
    polygon("Newton's nose profile", [(x + dx, y + dy, plane + .103) for dx, dy in [
        (.21, .52), (.38, .35), (.25, .30), (.17, .32)]], "vellum")
    stroke("Portrait eye", [(x + .099, y + .49, plane + .12), (x + .21, y + .463, plane + .118)], .014, "ink")
    stroke("Portrait mouth", [(x + .106, y + .217, plane + .118), (x + .222, y + .229, plane + .109)], .011, "ink")
    polygon("White cravat", [(x + dx, y + dy, plane + .07) for dx, dy in [
        (-.15, .14), (.18, .06), (.22, -.50), (-.20, -.35), (-.27, -.11)]], "paper")
    rng = random.Random(1919)
    for i in range(38):
        px = rng.uniform(-.52, .37)
        py = rng.uniform(-.18, .82)
        if px > -.22 and .10 < py < .70:
            continue
        stroke("Wig engraving curl", [(x + px + .059 * math.cos(j * .48), y + py + .09 * math.sin(j * .48), plane + .098) for j in range(12)], .008, "paper")
    for i in range(12):
        stroke("Engraved gown fold", [(x - .64 + i * .115, y - .83, plane + .063), (x - .35 + i * .059, y - .57, plane + .065), (x - .31 + i * .048, y - .29, plane + .067)], .009, "wig")
    box("Portrait brass inscription plate", (x, y - 1.16, z + .226), (1.11, .145, .028), "bright_brass", .011)
    lettering("Newton inscription", "ISAAC NEWTON", (x, y - 1.202, z + .246), .097, "ink")

    box("Lantern stand", (-2.49, .95, .74), (1.81, .17, 1.35), "walnut")
    for x in [-3.17, -1.89]:
        box("Lantern stand leg", (x, .41, .74), (.16, .92, .19), "walnut")
    box("Magic lantern house", (-2.59, 1.43, .72), (1.08, .84, .87), "paint", .055)
    tube("Lantern chimney", (-2.84, 1.83, .73), (-2.84, 2.12, .73), .21, "dark_brass")
    socket, lens = Vector((-2.25, 1.51, .58)), Vector((-1.75, 1.72, .34))
    tube("Magic lantern objective", socket, lens, .259, "brass")
    tube("Lantern hot front glass", lens, lens + (lens - socket) * .045, .205, "lantern_glass")
    hoop("Lantern fluted rim", lens, .242, .039, "bright_brass", lens - socket)
    for i in range(6):
        box("Lantern vent", (-2.96 + i * .126, 1.47, 1.165), (.038, .238, .021), "dark_brass", .007)


def title():
    center = (0, 2.50, -.72)
    for radius, normal, pivot_name in [
        (2.06, (.09, .14, 1), "TitleOuterGimbal"), (1.73, (.40, -.13, 1), "TitleInnerGimbal")
    ]:
        moving = pivot(pivot_name, center)
        for r, width in [(radius, .076), (radius - .109, .022), (radius + .081, .019)]:
            attach(hoop("Monumental armillary meridian", center, r, width, "brass", normal), moving)
        for i in range(96):
            theta = i * TAU / 96
            a, b = (math.cos(theta), math.sin(theta))
            marks = []
            for r in [radius - .035 if i % 4 else radius - .064, radius + .043]:
                px, py = r * a, r * b
                marks.append((px, center[1] + py, center[2] - px * normal[0] - py * normal[1] + .076))
            attach(stroke("Meridian graduation", marks, .008 if i % 4 else .015, "dark_brass"), moving)
        for i in range(4):
            theta = (i + .5) * TAU / 4
            x, y = radius * math.cos(theta), radius * math.sin(theta)
            z = center[2] - x * normal[0] - y * normal[1]
            attach(ellipsoid("Gimbal mount", (x, center[1] + y, z), (.16, .16, .098), "bright_brass"), moving)
    hoop("Equatorial armillary sweep", center, 2.31, .026, "dark_brass", (.25, .76, 1))
    for x in [-2.53, 2.53]:
        tube("Armillary upright", (x, .17, -.98), (x, 2.41, -.98), .07, "dark_brass")
        box("Monumental column base", (x, .22, -.98), (.59, .41, .67), "walnut", .067)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials()
    stages = [
        ("01_cambridge", cambridge), ("02_atlantic", atlantic), ("03_principe", principe),
        ("04_darkroom", darkroom), ("05_royal_society", society), ("06_einstein_ring", title),
    ]
    for name, make_stage in stages:
        make_stage()
        bpy.ops.export_scene.gltf(
            filepath=str(OUT / (name + ".glb")),
            export_format="GLB", export_apply=True,
        )
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete()
        print("Built", name, flush=True)


if __name__ == "__main__":
    build()
