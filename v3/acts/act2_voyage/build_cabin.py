"""Rebuild assets/cabin.glb with Blender in background mode.

The dimensions below are in Godot coordinates, in metres. The export uses
Blender's Y-up glTF conversion. Named materials are replaced in the Godot scene.
"""
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
materials = {name: bpy.data.materials.new(name) for name in (
    "Paint", "Deck", "Varnish", "Steel", "CreamSteel", "Brass", "Shade",
    "Reflector", "Filament", "Wool", "Lining", "Paper", "Skin", "Nail",
)}


def xyz(p):
    x, y, z = p
    return Vector((x, -z, y))


def finish(name, mat, bevel=0):
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(materials[mat])
    for face in obj.data.polygons:
        face.use_smooth = True
    if bevel:
        edge = obj.modifiers.new("Rounded edges", "BEVEL")
        edge.width = bevel
        edge.segments = 3
        obj.modifiers.new("Face normals", "WEIGHTED_NORMAL").keep_sharp = True
    return obj


def box(name, mat, at, size, bevel=0.004):
    bpy.ops.mesh.primitive_cube_add(size=1, location=xyz(at))
    obj = bpy.context.object
    obj.scale = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    # Use the cube's face UV frame at a constant texel scale across each surface.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=1.8, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return finish(name, mat, bevel)


def rod(name, mat, a, b, radius, end_radius=None):
    a, b = xyz(a), xyz(b)
    axis = b - a
    bpy.ops.mesh.primitive_cone_add(
        vertices=24, radius1=radius, radius2=radius if end_radius is None else end_radius,
        depth=axis.length, location=(a+b)/2, rotation=axis.to_track_quat("Z", "Y").to_euler(),
    )
    return finish(name, mat, min(radius * 0.14, 0.002))


def oval(name, mat, at, size):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=1, location=xyz(at))
    obj = finish(name, mat)
    obj.scale = (size[0], size[2], size[1])
    return obj


def tube(name, mat, points, radius):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 3
    curve.use_fill_caps = True
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points)-1)
    for point, coordinate in zip(spline.bezier_points, points):
        point.co = xyz(coordinate)
        point.handle_left_type = point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return finish(name, mat)


def rivet(x, y, z, mat="CreamSteel"):
    oval("Rivet", mat, (x, y, z), (0.014, 0.014, 0.006))


def shell():
    box("Cabin sole", "Deck", (1.09, -0.065, -0.63), (3.90, 0.13, 3.53))
    box("Deck outside", "Deck", (3.07, -0.080, -3.34), (3.70, 0.14, 2.30))
    box("Ceiling", "Paint", (1.09, 2.80, -0.48), (3.94, 0.13, 3.68))
    for x in [-0.87, 3.05]:
        box("Side panelling", "Paint", (x, 1.375, -0.49), (0.14, 2.75, 3.6))
    box("Aft panelling", "Paint", (1.1, 1.375, 1.30), (4.04, 2.75, 0.13))
    box("Bulkhead", "Paint", (0.49, 1.375, -2.18), (2.72, 2.75, 0.14))
    box("Starboard return", "CreamSteel", (2.94, 1.375, -2.18), (0.31, 2.75, 0.17))
    box("Lintel above weather door", "CreamSteel", (2.32, 2.74, -2.18), (1.06, 0.17, 0.16))
    for x in [-0.71, 0.21, 1.09, 1.76]:
        box("Bulkhead upright", "CreamSteel", (x, 1.375, -2.088), (0.09, 2.75, 0.041))
        for i in range(14):
            rivet(x, 0.13 + i * 0.191, -2.063)
    for y in [0.13, 0.97, 2.61]:
        box("Bulkhead strap", "CreamSteel", (0.47, y, -2.09), (2.61, 0.077, 0.027))
        for i in range(14):
            rivet(-0.72 + i * 0.188, y, -2.070)
    for z in [-1.78, -0.95, 0.26]:
        box("Deckhead beam", "CreamSteel", (1.09, 2.70, z), (3.88, 0.15, 0.10))
    for y in [0.18, 1.02]:
        box("Side wall stringer", "CreamSteel", (-0.778, y, -0.69), (0.05, 0.09, 2.77))
        for i in range(15):
            oval("Side rivet", "CreamSteel", (-0.748, y, -1.98 + i * 0.18),
                 (0.006, 0.012, 0.012))


def weather_door():
    cabin_shell = set(bpy.context.scene.objects)
    for x in [1.829, 2.801]:
        box("Rounded door jamb", "Steel", (x, 1.04, -2.068), (0.115, 2.02, 0.15), 0.033)
        for i in range(12):
            rivet(x, 0.15 + i * 0.16, -1.984, "Steel")
    for y in [0.095, 1.995]:
        box("Rounded door sill" if y < 1 else "Rounded door head", "Steel",
            (2.315, y, -2.065), (1.03, 0.132, 0.17), 0.041)
        for i in range(7):
            rivet(1.94 + i * 0.125, y, -1.973, "Steel")

    # The door is hinged on the right and swung into the cabin.
    angle = math.radians(70)
    hinge_x, hinge_z = 2.82, -1.992

    def leaf(x, y, z):
        return (hinge_x + x*math.cos(angle) + z*math.sin(angle), y,
                hinge_z - x*math.sin(angle) + z*math.cos(angle))

    def plate(name, mat, at, size, bevel=0.008):
        obj = box(name, mat, leaf(*at), size, bevel)
        obj.rotation_euler.z = angle
        return obj

    plate("Open steel leaf", "Steel", (-0.454, 1.047, 0), (0.92, 1.86, 0.052), 0.041)
    for offset in [-0.85, -0.055]:
        plate("Leaf edge strap", "Steel", (offset, 1.042, -0.034), (0.045, 1.74, 0.019))
        for i in range(11):
            oval("Leaf rivet", "Steel", leaf(offset, 0.235 + i * 0.158, -0.047),
                 (0.009, 0.011, 0.009))
    for y in [0.245, 0.79, 1.824]:
        plate("Leaf bracing", "Steel", (-0.46, y, -0.033), (0.78, 0.042, 0.023))
    for y in [0.38, 1.63]:
        rod("Barrel hinge", "Steel", (hinge_x, y - 0.075, hinge_z),
            (hinge_x, y + 0.075, hinge_z), 0.026)
    rod("Weather latch", "Brass", leaf(-0.74, 0.97, -0.043), leaf(-0.74, 0.97, -0.108), 0.019)
    rod("Latch handle", "Brass", leaf(-0.79, 0.97, -0.108), leaf(-0.59, 0.97, -0.108), 0.013)

    # Keep the true Moon above the horizon and below the header throughout the roll.
    bpy.context.view_layer.update()
    door_height = Matrix.Diagonal((1, 1, 1.34, 1))
    for obj in set(bpy.context.scene.objects) - cabin_shell:
        obj.matrix_world = door_height @ obj.matrix_world

    box("Rail kick plate", "Steel", (3.09, 0.08, -4.39), (3.72, 0.16, 0.065))
    for x in [1.32, 2.03, 2.76, 3.57, 4.34]:
        box("Stanchion", "CreamSteel", (x, 0.44, -4.349), (0.043, 0.88, 0.046))
    for y, radius in [(0.45, 0.017), (0.91, 0.026)]:
        rod("Deck rail", "Steel", (1.23, y, -4.38), (4.95, y, -4.38), radius)


def furniture():
    box("Varnished chart table", "Varnish", (-0.05, 0.909, 0.068), (1.49, 0.068, 1.38), 0.013)
    for x in [-0.779, 0.679]:
        box("Raised table fiddle", "Varnish", (x, 0.953, 0.068), (0.032, 0.052, 1.40), 0.007)
        for z in [-0.54, -0.32, -0.09, 0.16, 0.41, 0.67]:
            oval("Brass fiddle screw", "Brass", (x, 0.981, z), (0.007, 0.0025, 0.007))
    box("Rear table fiddle", "Varnish", (-0.05, 0.953, -0.623), (1.48, 0.052, 0.036), 0.006)
    for x in [-0.72, 0.61]:
        for z in [-0.53, 0.66]:
            box("Table leg", "Varnish", (x, 0.44, z), (0.074, 0.88, 0.074))
    box("Table apron", "Varnish", (0.635, 0.807, 0.068), (0.051, 0.12, 1.32))
    box("Chart drawer", "Varnish", (-0.05, 0.80, 0.75), (1.30, 0.135, 0.044))
    tube("Chart drawer pull", "Brass", [(-0.13, 0.79, 0.78), (-0.11, 0.77, 0.81),
         (0.01, 0.77, 0.81), (0.03, 0.79, 0.78)], 0.008)
    box("Shelf", "Varnish", (-0.637, 1.73, -0.52), (0.35, 0.057, 1.65), 0.012)
    for z in [-1.23, 0.19]:
        rod("Shelf brace", "Brass", (-0.79, 1.55, z), (-0.484, 1.71, z), 0.012)
    rod("Shelf retaining bar", "Brass", (-0.478, 1.795, -1.312), (-0.478, 1.795, 0.272), 0.009)
    for i in range(6):
        z = -0.91 + i * 0.065
        h = [0.18, 0.23, 0.21][i % 3]
        box("Book binding", "Varnish", (-0.66, 1.758 + h/2, z), (0.23, h, 0.052), 0.006)
        box("Book fore edge", "Paper", (-0.565, 1.758 + h/2, z), (0.042, h-0.019, 0.039), 0.002)
    box("Closed logbook", "Varnish", (0.21, 0.964, -0.516), (0.28, 0.066, 0.177), 0.012)
    box("Logbook fore edge", "Paper", (0.218, 0.965, -0.444), (0.245, 0.039, 0.04), 0.006)
    sheet()

    x, z = 1.48, -1.49
    box("Sea chest", "Varnish", (x, 0.205, z), (0.65, 0.38, 0.73), 0.009)
    box("Sea chest lid", "Varnish", (x, 0.422, z), (0.671, 0.062, 0.751), 0.011)
    for side in [x-0.26, x+0.26]:
        box("Chest lid iron band", "Steel", (side, 0.453, z), (0.046, 0.012, 0.74))
        box("Chest end iron band", "Steel", (side, 0.239, z+0.368), (0.045, 0.405, 0.018))
        for j in range(3):
            rivet(side, 0.11 + j * 0.112, z+0.379, "Brass")
    box("Chest lock", "Brass", (x, 0.358, z+0.38), (0.068, 0.065, 0.015))
    tube("Chest handle", "Brass", [(x-0.082, 0.285, z+0.383), (x-0.069, 0.221, z+0.423),
         (x+0.069, 0.221, z+0.423), (x+0.082, 0.285, z+0.383)], 0.010)

    box("Hook board", "Varnish", (1.14, 1.71, -2.046), (0.96, 0.108, 0.044))
    for x in [0.76, 1.03, 1.30, 1.56]:
        tube("Coat hook", "Brass", [(x, 1.69, -2.023), (x, 1.676, -1.956),
             (x, 1.726, -1.92), (x, 1.781, -1.923)], 0.011)
        oval("Hook finial", "Brass", (x, 1.781, -1.923), (0.014, 0.014, 0.014))


def lamp():
    x, y, z = -0.504, 1.409, -0.20
    rod("Lamp wall boss", "Brass", (-0.793, 1.44, z), (-0.766, 1.44, z), 0.092)
    tube("Swan-neck lamp arm", "Brass", [(-0.774, 1.44, z), (-0.724, 1.472, z),
         (-0.687, 1.652, z), (-0.600, 1.692, z), (x, 1.708, z), (x, 1.640, z)], 0.017)
    rod("Shade socket", "Brass", (x, 1.604, z), (x, 1.658, z), 0.027)
    rings = [(y+0.006, 0.186), (y+0.027, 0.182), (y+0.060, 0.168),
             (y+0.097, 0.137), (y+0.127, 0.094), (y+0.143, 0.046),
             (y+0.145, 0.024)]
    shade = []
    for mat, inset in [("Shade", 0), ("Reflector", 0.004)]:
        shade_profile = [(y0-inset, radius-inset) for y0, radius in rings]
        shade.append(revolve("Lamp " + mat.lower(), mat, x, z, shade_profile, inward=bool(inset)))
    shade.append(revolve("Rolled brass lip", "Brass", x, z,
            [(y, 0.180), (y, 0.186), (y+0.004, 0.189), (y+0.010, 0.186),
             (y+0.008, 0.181), (y, 0.180)]))
    bpy.context.view_layer.update()
    brim = xyz((x, y, z))
    tilt = Matrix.Rotation(-0.31, 4, "X")
    aim = Matrix.Translation(brim + xyz((0, 0.076, 0))) @ tilt @ Matrix.Translation(-brim)
    for obj in shade:
        obj.matrix_world = aim @ obj.matrix_world
    oval("Lamp filament", "Filament", (x, 1.502, z), (0.019, 0.024, 0.019))


def surface(name, mat, vertices, faces, uvs):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([xyz(v) for v in vertices], [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    uv = mesh.uv_layers.new()
    for loop in mesh.loops:
        uv.data[loop.index].uv = uvs[loop.vertex_index]
    return finish(name, mat)


def revolve(name, mat, x, z, profile, inward=False):
    count = 64
    vertices, uvs, faces = [], [], []
    for j, (y, r) in enumerate(profile):
        for i in range(count+1):
            angle = i * math.tau / count
            vertices.append((x+r*math.cos(angle), y, z+r*math.sin(angle)))
            uvs.append((i/count, j/(len(profile)-1)))
    for j in range(len(profile)-1):
        for i in range(count):
            n = j*(count+1)+i
            face = (n, n+count+1, n+count+2, n+1)
            faces.append(face[::-1] if inward else face)
    return surface(name, mat, vertices, faces, uvs)


def wool_sleeve(name, sections):
    vertices, uv, faces = [], [], []
    axis = (Vector(sections[-1][0]) - Vector(sections[0][0])).normalized()
    across = axis.cross(Vector((0, 0, 1))).normalized()
    around = axis.cross(across)
    count = 24
    for j, (center, width, depth) in enumerate(sections):
        for i in range(count+1):
            theta = i * math.tau / count
            fold = 1 + 0.09*math.cos(5*theta + 0.58*j) + 0.04*math.sin(3*theta - 0.78*j)
            vertex = (Vector(center) + fold * (across * width * math.cos(theta)
                      + around * depth * math.sin(theta)))
            vertices.append(vertex)
            uv.append((i/count, j/(len(sections)-1)))
    for j in range(len(sections)-1):
        for i in range(count):
            n = j*(count+1)+i
            faces.append((n, n+1, n+count+2, n+count+1))
    sleeve = surface(name, "Wool", vertices, faces, uv)
    sleeve.modifiers.new("Sleeve drape", "SUBSURF").levels = 2
    sleeve.modifiers.new("Sleeve lining thickness", "SOLIDIFY").thickness = 0.004


def coat():
    # Pendulous folds narrow toward the hook. Keep the lapels and sleeves
    # separate from the body so that their seams take the lamp's grazing light.
    silhouette = [(1.715, 0.034, 0.022), (1.66, 0.100, 0.058), (1.54, 0.172, 0.074),
                  (1.41, 0.190, 0.066), (1.24, 0.177, 0.061), (1.05, 0.196, 0.064),
                  (0.855, 0.219, 0.072), (0.776, 0.226, 0.080)]
    vertices, uv, faces = [], [], []
    for j, (y, width, depth) in enumerate(silhouette):
        for i in range(49):
            t = i * math.tau / 48
            fold = (0.007*math.cos(9*t+0.14*j) + 0.011*math.sin(5*t)) * min(j/4, 1)
            vertices.append((1.28 + width*math.cos(t) + 0.004*j,
                             y + 0.021*math.cos(2*t)*min(j/6, 1),
                             -1.933 + (depth+fold)*math.sin(t) + 0.006*j))
            uv.append((i/48, j/7))
    for j in range(7):
        for i in range(48):
            n = j*49+i
            faces.append((n, n+1, n+50, n+49))
    body = surface("Hanging wool coat", "Wool", vertices, faces, uv)
    body.modifiers.new("Soft garment folds", "SUBSURF").levels = 2
    body.modifiers.new("Turned cloth hem", "SOLIDIFY").thickness = 0.004
    for side in [-1, 1]:
        def section(offset, y, z, width, depth):
            return ((1.29 + side*offset, y, z), width, depth)

        drop = 0.04 if side == 1 else 0.0
        wool_sleeve("Hanging sleeve", [
            section(0.095, 1.60, -1.928, 0.031, 0.026),
            section(0.153, 1.51, -1.910, 0.068, 0.048),
            section(0.203, 1.39, -1.887, 0.066, 0.044),
            section(0.223, 1.23, -1.874, 0.051, 0.043),
            section(0.220, 1.09-drop, -1.855, 0.057, 0.040),
            section(0.216, 1.04-drop, -1.849, 0.047, 0.036),
        ])
    tube("Left coat lapel", "Wool", [(1.239, 1.676, -1.903), (1.182, 1.539, -1.844),
         (1.235, 1.411, -1.818), (1.30, 1.233, -1.805)], 0.011)
    tube("Right coat lapel", "Wool", [(1.322, 1.676, -1.903), (1.400, 1.542, -1.847),
         (1.360, 1.408, -1.814), (1.30, 1.233, -1.803)], 0.011)
    for y in [1.17, 1.06, 0.95]:
        oval("Coat button", "Shade", (1.325, y, -1.798), (0.010, 0.010, 0.004))


def sheet():
    corners = [(-0.535, -0.403), (0.523, -0.419), (0.532, 0.421), (-0.522, 0.415)]
    vertices = [(0, 0.945, 0)]
    for (x1, z1), (x2, z2) in zip(corners, corners[1:] + corners[:1]):
        for i in range(24):
            t = i / 24
            serration = 0.0017 * math.sin(i * 13.71)
            vertices.append((x1+(x2-x1)*t+serration, 0.945,
                             z1+(z2-z1)*t+serration))
    faces = [(0, 1+(i+1)%96, 1+i) for i in range(96)]
    page = surface("Chart paper", "Paper", vertices, faces,
                   [(x+0.5, z+0.5) for x, _, z in vertices])
    for face in page.data.polygons:
        face.use_smooth = False
    page.modifiers.new("Edge thickness", "SOLIDIFY").thickness = 0.001


def grip():
    # Local origin is the knurled divider hinge. Only the hand and forearm are visible.
    palm = oval("Palm", "Skin", (-0.103, 0.006, 0.042), (0.057, 0.039, 0.038))
    palm.rotation_euler.z = 0.42
    skin = [palm, oval("Wrist", "Skin", (-0.158, -0.017, 0.072), (0.040, 0.030, 0.034))]
    for points, radii in [
        ([(-0.111, 0.028, 0.016), (-0.066, 0.056, 0.012), (-0.027, 0.046, 0.003),
          (-0.005, 0.029, 0.004), (0.003, 0.014, 0.008)], [0.014, 0.013, 0.011, 0.0095, 0.008]),
        ([(-0.112, 0.015, 0.013), (-0.074, 0.036, -0.008), (-0.039, 0.018, -0.016),
          (-0.027, -0.008, -0.005)], [0.014, 0.013, 0.011, 0.009]),
        ([(-0.124, 0.001, 0.015), (-0.088, 0.008, -0.007), (-0.061, -0.011, -0.007),
          (-0.065, -0.030, 0.010)], [0.013, 0.012, 0.010, 0.0085]),
        ([(-0.133, -0.015, 0.016), (-0.111, -0.017, -0.004), (-0.092, -0.031, 0.006),
          (-0.091, -0.044, 0.023)], [0.011, 0.010, 0.009, 0.0075]),
        ([(-0.123, -0.008, 0.065), (-0.075, -0.013, 0.070), (-0.038, -0.004, 0.044),
          (-0.008, 0.003, 0.026)], [0.020, 0.017, 0.013, 0.010]),
    ]:
        for p, q, r, s in zip(points, points[1:], radii, radii[1:]):
            skin.append(rod("Finger segment", "Skin", p, q, r, s))
        for p, r in zip(points, radii):
            skin.append(oval("Finger joint", "Skin", p, (r, r, r)))
    bpy.ops.object.select_all(action="DESELECT")
    for obj in skin:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = palm
    bpy.ops.object.join()
    palm.name = "Pinching hand"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    remesh = palm.modifiers.new("Continuous skin", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = 0.0015
    bpy.ops.object.modifier_apply(modifier=remesh.name)
    smooth = palm.modifiers.new("Smooth skin", "SMOOTH")
    smooth.factor = 0.8
    smooth.iterations = 14
    for face in palm.data.polygons:
        face.use_smooth = True
        face.material_index = 0
    oval("Thumbnail", "Nail", (-0.014, 0.005, 0.035), (0.012, 0.008, 0.0025))
    rod("Brass divider hinge", "Brass", (0, 0, -0.009), (0, 0, 0.019), 0.014)
    rod("Hinge screw head", "Brass", (0, 0, 0.018), (0, 0, 0.024), 0.0105)
    slot = box("Screw slot", "Shade", (0, 0, 0.024), (0.016, 0.0013, 0.001), 0.0002)
    slot.rotation_euler.y = 0.38
    wool_sleeve("Resting wool forearm", [
        ((-0.495, -0.128, 0.295), 0.069, 0.062),
        ((-0.388, -0.108, 0.244), 0.065, 0.061),
        ((-0.319, -0.086, 0.203), 0.052, 0.055),
        ((-0.269, -0.067, 0.166), 0.053, 0.050),
        ((-0.224, -0.044, 0.122), 0.046, 0.049),
        ((-0.177, -0.023, 0.085), 0.042, 0.040),
    ])
    rod("Turned wool cuff", "Wool", (-0.204, -0.034, 0.107), (-0.167, -0.021, 0.081), 0.048, 0.041)
    rod("Shirt cuff", "Lining", (-0.173, -0.023, 0.087), (-0.159, -0.017, 0.074), 0.038, 0.035)


def divider_leg():
    profile = [(-0.5, 0.0001), (-0.33, 0.0017), (-0.27, 0.0035),
               (0.31, 0.008), (0.46, 0.0084), (0.50, 0.006)]
    vertices = [(side*width, height, lip * min(0.0028, width))
                for height, width in profile for side, lip in
                [(-1, -1), (-1, 1), (1, 1), (1, -1)]]
    faces = [(3, 2, 1, 0)]
    for i in range(len(profile)-1):
        lo = 4*i
        for j in range(4):
            k = (j+1)%4
            faces.append((lo+j, lo+k, lo+k+4, lo+j+4))
    faces.append((20, 21, 22, 23))
    leg = surface("Tapered steel divider leg", "Steel", vertices, faces,
                  [(x*16 + 0.5, y*0.29+0.5) for x, y, _ in vertices])
    edge = leg.modifiers.new("Divider edge bevel", "BEVEL")
    edge.width = 0.0004
    edge.segments = 2
    leg.modifiers.new("Blade normals", "WEIGHTED_NORMAL")


def batch_by_material():
    """Apply mesh detail, then export one draw surface per cabin finish."""
    by_material = {}
    for obj in list(bpy.context.scene.objects):
        bpy.context.view_layer.objects.active = obj
        for modifier in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        by_material.setdefault(obj.data.materials[0].name, []).append(obj)
    for material, objects in by_material.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        objects[0].name = material


def export(name):
    bpy.ops.export_scene.gltf(
        filepath=str(Path(__file__).resolve().parent / "assets" / (name + ".glb")),
        export_format="GLB", export_yup=True, export_lights=False,
        export_apply=True, export_materials="EXPORT",
    )


shell()
weather_door()
furniture()
lamp()
coat()
batch_by_material()
export("cabin")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
grip()
export("grip")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
divider_leg()
export("divider_leg")
