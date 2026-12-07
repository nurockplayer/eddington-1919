"""Build the Burlington House joinery and optical lantern in metres."""
import math
from pathlib import Path
import sys

import bmesh
import bpy

ASSETS = Path(sys.argv[sys.argv.index("--") + 1]).resolve()


def material(name, color, roughness=.5, metal=0, image=None, emission=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Emission Color"].default_value = (*color, 1)
    shader.inputs["Emission Strength"].default_value = emission
    if image:
        texture = mat.node_tree.nodes.new("ShaderNodeTexImage")
        texture.image = bpy.data.images.load(str(ASSETS / image), check_existing=True)
        mat.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    return mat


def point(xyz):
    x, y, z = xyz
    return (x, -z, y)


def finish(obj, name, mat, bevel=0):
    obj.name = name
    obj.data.materials.append(mat)
    if bevel:
        edge = obj.modifiers.new("Worked edges", "BEVEL")
        edge.width = bevel
        edge.segments = 3
        obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL").keep_sharp = True
    return obj


def box(name, xyz, size, mat, bevel=0, tilt=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=point(xyz))
    obj = bpy.context.object
    obj.dimensions = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.x = tilt
    return finish(obj, name, mat, bevel)


def mesh_object(name, points, faces, mat, bevel=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([point(p) for p in points], [], faces)
    normals = bmesh.new()
    normals.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(normals, faces=list(normals.faces))
    normals.to_mesh(mesh)
    normals.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish(obj, name, mat, bevel)


def extrude(name, profile, low, high, mat, side=False, bevel=0):
    # Side profiles run along z with thickness in x. Front profiles are the reverse.
    points = [(depth, y, across) if side else (across, y, depth)
              for depth in (low, high) for across, y in profile]
    n = len(profile)
    faces = [tuple(range(n)), tuple(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return mesh_object(name, points, faces, mat, bevel)


def arch(cx, spring, radius):
    return [(cx + radius * math.cos(math.pi * i / 20),
             spring + radius * math.sin(math.pi * i / 20)) for i in range(21)]


def arch_trim(cx, spring, inner, outer, low, high, mat, side=False, joints=False):
    a, b = arch(cx, spring, inner), arch(cx, spring, outer)
    if joints:
        for i in range(len(a) - 1):
            extrude("Voussoir", [a[i], a[i + 1], b[i + 1], b[i]], low, high,
                    mat, side, bevel=.008)
    else:
        extrude("Arch moulding", a + list(reversed(b)), low, high, mat, side)


def export(name):
    # Batch by finish to keep the room and lantern to a few draws each.
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
    bpy.ops.object.convert(target="MESH")
    groups = {}
    for obj in bpy.context.selected_objects:
        groups.setdefault(obj.data.materials[0], []).append(obj)
    for mat, group in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in group:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = group[0]
        if len(group) > 1:
            bpy.ops.object.join()
        group[0].name = mat.name
    bpy.ops.export_scene.gltf(filepath=str(ASSETS / name), export_format="GLB")


def hall():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    oak = material("Fumed oak", (.20, .14, .09), .48, image="oak.jpg")
    trim = material("Ebony stain", (.048, .032, .023), .38)
    plaster = material("Cool plaster", (.40, .36, .31), .85)
    stone = material("Carved limestone", (.52, .47, .38), .72)
    recess = material("Coffer recesses", (.24, .29, .29), .90)
    gilt = material("Water gilding", (.48, .31, .095), .38, .58)
    glass = material("Cold November glass", (.47, .65, .80), .35, emission=.82)

    box("Board floor", (0, -.095, -.2), (14.4, .19, 18), oak)
    box("Dais", (0, .14, -7.75), (12.4, .28, 2.4), oak, .035)
    box("Dais nosing", (0, .18, -6.56), (12.4, .12, .16), trim, .022)
    for z in (-9.08, 8.66):
        box("End wall", (0, 4.84, z), (14.6, 9.8, .42), plaster)
    box("Opposite wall", (7.22, 4.84, -.2), (.42, 9.8, 18), plaster)
    box("Coffer backing", (0, 9.73, -.2), (14.65, .16, 18), recess)
    for x in (-7.01, 7.01):
        for y, height in ((.15, .26), (1.0, .11), (2.71, .24), (8.69, .19), (9.26, .29)):
            box("Side rail", (x, y, -.2), (.22, height, 17.9), trim, .025)
        for i in range(17):
            z = -8.4 + 1.04 * i
            box("Raised oak panel", (x, 1.74, z), (.12, 1.75, 1.04), oak, .022)
            box("Inset oak field", (x - math.copysign(.075, x), 1.74, z), (.065, 1.34, .76), oak, .029)
    for z in (-8.79, 8.32):
        for y in (.15, 2.70, 8.69, 9.26):
            box("Cross-wall rail", (0, y, z), (14, .22, .17), trim, .025)
        for x in range(-6, 7):
            box("End wall panelling", (x, 1.42, z), (.99, 2.50, .11), oak, .022)
    for x in (-5.8, -3.6, 3.6, 5.8):
        box("Front pilaster", (x, 5.09, -8.69), (.44, 7.13, .37), oak, .03)
        box("Pilaster capital", (x, 8.59, -8.68), (.76, .27, .51), gilt, .025)
        box("Recessed front field", (x * .9, 5.41, -8.83), (1.14, 4.88, .09), recess, .02)

    for y, height in ((1.35, 2.70), (8.87, 1.56)):
        box("West wall masonry", (-7.22, y, -.2), (.42, height, 18), plaster)
    for z, depth in ((-7.83, 2.74), (-3.30, 1.80), (.90, 1.80), (5.86, 3.32)):
        box("Window pier", (-7.22, 5.39, z), (.42, 5.38, depth), plaster)
    for z in (-5.4, -1.2, 3.0):
        spring, radius, sill = 6.24, 1.2, 2.71
        arc = arch(z, spring, radius)
        extrude("Masonry above arch", arc + [(z - radius, 8.10), (z + radius, 8.10)],
                -7.43, -7.01, plaster, side=True)
        extrude("Frosted arched glass", arc + [(z - radius, sill), (z + radius, sill)],
                -7.38, -7.35, glass, side=True)
        arch_trim(z, spring, 1.16, 1.49, -7.23, -6.90, stone, side=True, joints=True)
        arch_trim(z, spring, 1.105, 1.17, -7.22, -6.95, trim, side=True)
        box("Stone window sill", (-7.06, sill, z), (.65, .16, 2.97), stone, .027)
        for offset in (-1.29, 1.29):
            box("Stone jamb", (-7.05, (spring + sill) / 2, z + offset),
                (.40, spring - sill, .31), stone, .025)
        for offset in (-.57, 0, .57):
            top = spring + math.sqrt(radius * radius - offset * offset)
            box("Vertical mullion", (-7.30, (top + sill) / 2, z + offset),
                (.085, top - sill, .046), trim, .007)
        for y in (3.57, 4.48, 5.40, spring):
            box("Glazing bar", (-7.30, y, z), (.08, .05, 2.33), trim, .007)

    for x in (-7, -4.2, -1.4, 1.4, 4.2, 7):
        box("Long ceiling rib", (x, 9.39, -.2), (.23, .36, 17.75), oak, .028)
        box("Long ceiling fillet", (x, 9.195, -.2), (.30, .052, 17.75), gilt, .008)
    for z in (-8.85, -5.95, -3.05, -.15, 2.75, 5.65, 8.55):
        box("Cross ceiling rib", (0, 9.40, z), (14.2, .34, .30), oak, .028)
        box("Cross ceiling fillet", (0, 9.20, z), (14.2, .05, .37), gilt, .008)
    for x in (-5.6, -2.8, 0, 2.8, 5.6):
        for z in (-7.4, -4.5, -1.6, 1.3, 4.2, 7.1):
            for offset in (-1.07, 1.07):
                box("Coffer inset bead", (x + offset, 9.60, z), (.062, .09, 2.25), stone, .01)
                box("Coffer inset bead", (x, 9.60, z + offset), (2.20, .09, .061), stone, .01)
            box("Coffer boss", (x, 9.59, z), (.28, .15, .28), gilt, .031)

    for x in (-4.34, 4.34):
        for row, z in enumerate((-3.9, -1.56, .78, 3.12, 5.46, 7.80)):
            y = row * .145
            if row:
                box("Tier riser", (x, y / 2, z), (4.93, y, 2.34), oak, .018)
            box("Bench seat", (x, y + .48, z), (4.55, .10, .52), oak, .035)
            box("Backrest", (x, y + .84, z + .24), (4.55, .38, .11), oak, .029, .10)
            box("Back crest rail", (x, y + 1.05, z + .26), (4.61, .095, .14), trim, .022)
            for dx in (-2.12, -.71, .71, 2.12):
                box("Bench standard", (x + dx, y + .29, z + .16), (.10, .58, .37), trim, .024)
            for dx in (-2.24, 2.24):
                box("Carved end", (x + dx, y + .54, z + .04), (.16, .92, .56), oak, .05)

    box("Lectern top", (-.27, .996, 3.03), (1.65, .13, 1.12), oak, .036)
    box("Lectern edge", (-.27, .945, 3.03), (1.69, .039, 1.16), trim, .015)
    for x in (-.94, .40):
        box("Lectern leg", (x, .49, 3.01), (.16, .92, .77), oak, .024)
        box("Lectern foot", (x, .08, 3.01), (.26, .12, .89), trim, .024)
    box("Lectern panel", (-.27, .55, 2.74), (1.31, .71, .13), oak, .025)
    box("Screen backing", (0, 3.78, -8.52), (4.93, 4.32, .24), oak, .04)
    for y in (1.76, 5.80):
        box("Linen roller housing", (0, y, -8.27), (4.93, .13, .19), trim, .035)
    for x in (-2.36, 2.36):
        box("Screen side stile", (x, 3.78, -8.35), (.18, 4.10, .23), gilt, .025)
    alcove = arch(0, 7.80, 1.24)
    extrude("Portrait alcove", alcove + [(-1.24, 6.02), (1.24, 6.02)], -8.84, -8.77, recess)
    arch_trim(0, 7.80, 1.23, 1.40, -8.80, -8.54, gilt)
    for x in (-1.31, 1.31):
        box("Alcove pilaster", (x, 6.94, -8.68), (.16, 1.76, .26), gilt, .023)
    box("Alcove sill", (0, 6.07, -8.62), (2.85, .19, .42), oak, .032)
    for w, h, edge, z in ((1.74, 2.20, .11, -8.53), (1.59, 2.05, .052, -8.49)):
        for y in (7.30 - h / 2, 7.30 + h / 2):
            box("Gilt picture frame", (0, y, z), (w + edge, edge, .12), gilt, .019)
        for x in (-w / 2, w / 2):
            box("Gilt picture frame", (x, 7.30, z), (edge, h, .12), gilt, .019)
    export("burlington_joinery.glb")


def lathe(name, center, profile, mat, axis, segments=96):
    points = []
    for distance, radius in profile:
        for i in range(segments):
            a = radius * math.cos(math.tau * i / segments)
            b = radius * math.sin(math.tau * i / segments)
            offsets = {"z": (a, b, distance), "x": (distance, a, b), "y": (a, distance, b)}[axis]
            points.append(tuple(c + d for c, d in zip(center, offsets)))
    faces = []
    for ring in range(len(profile)):
        r0 = ring * segments
        r1 = (ring + 1) % len(profile) * segments
        for i in range(segments):
            j = (i + 1) % segments
            faces.append((r0 + i, r0 + j, r1 + j, r1 + i))
    obj = mesh_object(name, points, faces, mat)
    for face in obj.data.polygons:
        face.use_smooth = True


def lens_knob(name, center, mat, gear=False):
    width, radius, teeth = (.014, .030, 32) if gear else (.025, .020, 48)
    profile = [(-width / 2, radius - .002), (-width / 2, radius),
               (width / 2, radius), (width / 2, radius - .002), (0, .007)]
    lathe(name, center, profile, mat, "x")
    for i in range(teeth):
        angle = math.tau * i / teeth
        x, y, z = center
        box("Pinion tooth" if gear else "Knurl", (x, y + radius * math.cos(angle),
            z + radius * math.sin(angle)), (width * .86, .006 if gear else .0028, .003),
            mat, .00065, -angle)


def lantern():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mahogany = material("French-polished mahogany", (1, 1, 1), .32, image="mahogany.jpg")
    brass = material("Lacquered brass", (.53, .41, .20), .30, .82)
    iron = material("Japanned iron", (.027, .032, .037), .47, .59)
    steel = material("Blued screws", (.08, .115, .16), .31, .77)
    lens = material("Condenser glass", (.14, .24, .26), .115, .53)
    hot = material("Mantle behind vent", (.64, .17, .035), .55, emission=1.4)
    box("Mahogany base", (0, .026, 0), (.32, .044, .52), mahogany, .009)
    box("Base bead", (0, .047, 0), (.30, .012, .50), brass, .003)
    for x in (-.115, .115):
        for z in (-.197, .197):
            box("Foot", (x, .007, z), (.045, .014, .05), iron, .004)
    box("Lamp housing", (0, .164, .12), (.237, .23, .215), iron, .013)
    for x in (-.123, .123):
        box("Mahogany side", (x, .161, .126), (.018, .202, .19), mahogany, .006)
        box("Vent recess", (x * 1.087, .205, .153), (.006, .049, .09), iron, .003)
        for i in range(6):
            box("Light through vent", (x * 1.119, .205, .119 + i * .013), (.001, .024, .0026), hot, .0007)
    box("Service door", (0, .160, .235), (.188, .17, .024), mahogany, .008)
    box("Brass door latch", (.043, .155, .253), (.079, .021, .015), brass, .005)
    for x in (-.095, .095):
        for y in (.088, .244):
            lathe("Door fastener", (x, y, .242), [(-.006, .006), (.007, .006),
                  (.008, .003), (.008, .0002)], steel, "z", 24)
    lathe("Spun chimney hood", (0, .265, .13),
          [(0, .080), (.012, .085), (.019, .078), (.058, .046), (.107, .040),
           (.113, .054), (.126, .054), (.130, .047), (.130, .033), (.113, .033),
           (.099, .031), (.053, .035), (.013, .069)], brass, "y")
    lathe("Chimney cap", (0, .396, .13),
          [(-.003, .048), (.002, .052), (.036, .053), (.050, .043),
           (.056, .024), (.056, .001), (.041, .001), (.033, .040)], iron, "y")
    for x in (-.119, .119):
        box("Wooden slide carrier end", (x, .252, -.012), (.029, .134, .064), mahogany, .006)
        for y in (.197, .308):
            box("Carrier guide", (x * .92, y, -.012), (.053, .012, .056), brass, .003)
    for y in (.181, .319):
        box("Carrier cross rail", (0, y, -.017), (.267, .023, .039), mahogany, .004)
    lathe("Rear condenser cell", (0, .25, .022),
          [(-.018, .074), (-.016, .078), (.029, .078), (.035, .069),
           (.033, .055), (-.018, .055)], brass, "z")
    box("Lens bed", (0, .108, -.144), (.152, .117, .171), mahogany, .006)
    lathe("Condenser barrel", (0, .25, -.143),
          [(-.113, .060), (-.113, .073), (-.104, .077), (-.093, .077),
           (-.088, .067), (-.040, .067), (-.039, .070), (-.020, .070),
           (-.016, .062), (.074, .062), (.084, .072), (.096, .072),
           (.098, .059), (.093, .050), (-.102, .049)], brass, "z")
    lathe("Convex lens", (0, .25, -.247),
          [(-.015, .0001), (-.013, .016), (-.010, .031), (-.005, .044),
           (.002, .050), (.008, .050), (.013, .001)], lens, "z")
    box("Focusing rack", (.058, .174, -.152), (.023, .016, .126), iron, .002)
    for i in range(24):
        box("Rack tooth", (.058, .183, -.209 + i * .005), (.019, .004, .0027), brass, .0005)
    lathe("Focusing spindle", (0, .205, -.135),
          [(.055, .009), (.171, .009), (.175, .006), (.175, .001), (.055, .001)], steel, "x")
    lens_knob("Focus pinion", (.061, .205, -.135), brass, gear=True)
    lens_knob("Focusing knob", (.154, .205, -.135), brass)
    export("brass_lantern.glb")


hall()
lantern()
