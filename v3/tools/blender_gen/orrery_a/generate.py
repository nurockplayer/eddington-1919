"""Generate the Mercury orrery, in metres, with local origins on its driven axles."""

import argparse
import math
import sys
import tempfile
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from finishes import finish


TAU = math.tau
ZERO = -math.pi / 2
A = 0.131
E = 0.40
B = A * math.sqrt(1 - E * E)
AXLE = (0.1944, -0.0648)
START = math.radians(-63)


def polar(radius, angle, z):
    return radius * math.cos(angle), radius * math.sin(angle), z


def orbit(offset, anomaly, z):
    x = (A + offset) * math.cos(anomaly) - A * E
    y = (B + offset) * math.sin(anomaly)
    return y, -x, z


def pivot(name, location=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.empty_display_size = 0.01
    obj.parent = parent
    obj.location = location
    return obj


def mesh(name, vertices, faces, material, parent=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    data.materials.append(material)
    return obj


def bevel(obj, width, angle=0.45):
    rounding = obj.modifiers.new("Cut edges", "BEVEL")
    rounding.width = width
    rounding.segments = 2
    rounding.angle_limit = angle
    rounding.material = 0
    normals = obj.modifiers.new("Face-weighted normals", "WEIGHTED_NORMAL")
    normals.keep_sharp = True
    return obj


def turned(name, profile, material, parent=None, at=(0, 0, 0), *,
           sides=96, loop=False, curve=polar, start=0, dial_face=None):
    """Sweep a machined radial cross-section, with planar UVs on the end grain."""
    coords = [curve(r, start + TAU * i / sides, z)
              for r, z in profile for i in range(sides)]
    count = len(profile)
    strips = count if loop else count - 1
    faces = [(j * sides + i, j * sides + (i + 1) % sides,
              ((j + 1) % count) * sides + (i + 1) % sides, ((j + 1) % count) * sides + i)
             for j in range(strips) for i in range(sides)]
    if not loop:
        faces += [tuple(reversed(range(sides))), tuple(range((count - 1) * sides, count * sides))]
    obj = mesh(name, coords, faces, material, parent)
    obj.location = at
    uv = obj.data.uv_layers.new().data
    if dial_face:
        obj.data.materials.append(dial_face)
    distances = [0.0]
    if material == turned_brass:
        for i in range(strips):
            distances.append(distances[-1] + math.dist(profile[i], profile[(i + 1) % count]))
    radius = max(math.hypot(x, y) for x, y, _ in coords)
    for face in obj.data.polygons:
        j, i = divmod(face.index, sides)
        if j < strips:
            face.use_smooth = profile[j][1] != profile[(j + 1) % count][1]
        if dial_face and j == 4:
            face.material_index = 1
            for k, index in enumerate(face.loop_indices):
                uv[index].uv = ((i + (k in (1, 2))) / sides, int(k >= 2))
        elif j < strips and material == turned_brass:
            for k, index in enumerate(face.loop_indices):
                uv[index].uv = ((i + (k in (1, 2))) / sides, distances[j + int(k >= 2)] / distances[-1])
        elif j < strips and face.use_smooth:
            for k, index in enumerate(face.loop_indices):
                uv[index].uv = ((i + (k in (1, 2))) / sides, (j + int(k >= 2)) / strips)
        else:
            for index in face.loop_indices:
                x, y, _ = coords[obj.data.loops[index].vertex_index]
                uv[index].uv = (0.5 + x / (2 * radius), 0.5 + y / (2 * radius))
    return obj


def ring(name, inner, outer, bottom, top, edge, material, parent=None, **kwargs):
    profile = [(inner + edge, bottom), (outer - edge, bottom),
               (outer, bottom + edge), (outer, top - edge),
               (outer - edge, top), (inner + edge, top),
               (inner, top - edge), (inner, bottom + edge)]
    return turned(name, profile, material, parent, loop=True, **kwargs)


def cylinder(name, radius, bottom, top, material, parent=None, at=(0, 0), sides=48):
    edge = min(0.001, (top - bottom) / 5, radius / 5)
    return turned(name, [(radius - edge, bottom), (radius, bottom + edge),
                         (radius, top - edge), (radius - edge, top)],
                  material, parent, (*at, 0), sides=sides)


def block(name, location, size, material, parent=None, angle=0, edge=0.001):
    bpy.ops.mesh.primitive_cube_add(size=1)
    obj = bpy.context.object
    obj.name = name
    obj.parent = parent
    obj.location = location
    obj.rotation_euler.z = angle
    for vertex in obj.data.vertices:
        vertex.co = [axis * length for axis, length in zip(vertex.co, size)]
    obj.data.materials.append(material)
    return bevel(obj, edge)


def spoke(name, r0, r1, angle, z, width, depth, material, parent):
    return block(name, polar((r0 + r1) / 2, angle, z), (r1 - r0, width, depth),
                 material, parent, angle, edge=min(width, depth) / 5)


def pin(name, radius, location, material, parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=radius)
    obj = bpy.context.object
    obj.name = name
    obj.parent = parent
    obj.location = location
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def screw(name, at, z, radius, parent=None, angle=0):
    cylinder(name + " recessed slot", radius, z, z + 0.002, blue, parent, at, sides=32)
    # Two circular segments leave an open screwdriver slot across the head.
    slot = 0.17 * radius
    half_angle = math.acos(slot / radius)
    for half in (0, math.pi):
        arc = [polar(radius, half - half_angle + 2 * half_angle * i / 16, 0)
               for i in range(17)]
        outline = [(x * math.cos(angle) - y * math.sin(angle),
                    x * math.sin(angle) + y * math.cos(angle)) for x, y, _ in arc]
        prism(name, outline, z + 0.001, z + 0.0044, blue, parent, (*at, 0), 0.00048)


def prism(name, outline, bottom, top, material, parent, at=(0, 0, 0), edge=0.0006):
    count = len(outline)
    vertices = [(x, y, z) for z in (bottom, top) for x, y in outline]
    faces = [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)]
    faces += [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
    obj = mesh(name, vertices, faces, material, parent)
    obj.location = at
    uv = obj.data.uv_layers.new().data
    perimeter = [0.0]
    for i in range(count):
        perimeter.append(perimeter[-1] + math.dist(outline[i], outline[(i + 1) % count]))
    for face in obj.data.polygons:
        for k, index in enumerate(face.loop_indices):
            if face.index < count:
                uv[index].uv = (perimeter[face.index + (k in (1, 2))] / perimeter[-1], int(k >= 2))
            else:
                x, y, _ = vertices[obj.data.loops[index].vertex_index]
                uv[index].uv = (0.5 + 4 * x, 0.5 + 4 * y)
    return bevel(obj, edge, 0.32)


def gearwheel(name, teeth, module, z, parent, phase):
    pitch = module * teeth / 2
    root = pitch - 1.25 * module
    tip = pitch + module
    base = pitch * math.cos(math.radians(20))

    def involute(radius):
        roll = math.sqrt(max(0, (radius / base) ** 2 - 1))
        return roll - math.atan(roll)

    half_pitch = math.pi / (2 * teeth)
    flank = [(radius, half_pitch + involute(pitch) - involute(radius))
             for radius in (max(root, base), pitch, tip)]
    rim = [(root, -2 * half_pitch), (root, -flank[0][1] - 0.1 * half_pitch)]
    rim += [(radius, -angle) for radius, angle in flank]
    rim += list(reversed(flank))
    rim += [(root, flank[0][1] + 0.1 * half_pitch)]
    if teeth < 36:
        outline = [polar(r, phase + TAU * i / teeth + theta, 0)[:2]
                   for i in range(teeth) for r, theta in rim]
        prism(name, outline, z - 0.002, z + 0.002, brass, parent, edge=0.00023)
    else:
        # Open wheel with a toothed rim, a fitted hub and six milled spokes.
        inner = root - 0.0068
        angles = [phase + TAU * i / teeth + theta for i in range(teeth) for _, theta in rim]
        radii = [r for _ in range(teeth) for r, _ in rim]
        layers = [(inner, z - 0.002), (None, z - 0.002),
                  (None, z + 0.002), (inner, z + 0.002)]
        vertices = [polar(r if radius is None else radius, theta, level)
                    for radius, level in layers for r, theta in zip(radii, angles)]
        n = len(angles)
        faces = [(j * n + i, j * n + (i + 1) % n,
                  (j + 1) % 4 * n + (i + 1) % n, (j + 1) % 4 * n + i)
                 for j in range(4) for i in range(n)]
        obj = mesh(name + " cut rim", vertices, faces, brass, parent)
        uv = obj.data.uv_layers.new().data
        for face in obj.data.polygons:
            j, i = divmod(face.index, n)
            for k, index in enumerate(face.loop_indices):
                if j % 2 == 0:
                    x, y, _ = vertices[obj.data.loops[index].vertex_index]
                    uv[index].uv = (0.5 + x / (2 * tip), 0.5 + y / (2 * tip))
                else:
                    uv[index].uv = ((i + (k in (1, 2))) / n, int(k >= 2))
        bevel(obj, 0.00023, 0.32)
        for i in range(6):
            spoke(name + " spoke", 0.009, inner + 0.002, phase + i * TAU / 6,
                  z, 0.007, 0.0035, brass, parent)
    cylinder(name + " hub", min(0.015, root * 0.70), z - 0.0045, z + 0.0045, bright, parent)


def grip(parent):
    sides, rows = 64, 13
    vertices = []
    for j in range(rows):
        for i in range(sides):
            theta = TAU * (i + 0.5 * (j % 2)) / sides
            ridge = 0.00085 if (i + j // 2) % 2 == 0 and 0 < j < rows - 1 else 0
            x, y, z = polar(0.0118 + ridge, theta, 0.208 + j * 0.0021)
            vertices.append((x + 0.058, y, z))
    faces = []
    for j in range(rows - 1):
        for i in range(sides):
            a, b = j * sides + i, j * sides + (i + 1) % sides
            c, d = a + sides, b + sides
            faces += [(a, b, c), (b, d, c)] if j % 2 == 0 else [(a, b, d), (a, d, c)]
    obj = mesh("Diamond-cut finger grip", vertices, faces, brass, parent)
    uv = obj.data.uv_layers.new().data
    for face in obj.data.polygons:
        for index in face.loop_indices:
            j, i = divmod(obj.data.loops[index].vertex_index, sides)
            if face.index // 2 % sides == sides - 1 and i == 0:
                i = sides
            uv[index].uv = ((i + 0.5 * (j % 2)) / sides, j / (rows - 1))
    for bottom in (0.205, 0.233):
        cylinder("Grip collar", 0.0126, bottom, bottom + 0.004, bright, parent, (0.058, 0))
    screw("Grip retaining screw", (0.058, 0), 0.237, 0.005, parent, angle=0.7)


def build(dial, plaque):
    turned("Walnut plinth", [(0.246, 0.009), (0.255, 0.011), (0.259, 0.015),
           (0.259, 0.022), (0.267, 0.025), (0.270, 0.028), (0.270, 0.033),
           (0.264, 0.041), (0.259, 0.045)], wood, sides=192)
    ring("Drawn brass plinth bead", 0.260, 0.269, 0.029, 0.034, 0.001, brass, sides=192)
    ring("Brass bearing bed", 0.219, 0.256, 0.043, 0.047, 0.001, brass, sides=192)
    plate_width, plate_height = 0.138, 0.036
    plate = block("Mercury identification plate", (0, -0.273, 0.040), (plate_width, 0.013, plate_height),
                  brass, edge=0.002)
    plate.rotation_euler.x = math.radians(-58)
    plate.data.materials.append(plaque)
    for face in plate.data.polygons:
        if face.normal.y < -0.9:
            face.material_index = 1
            for index in face.loop_indices:
                v = plate.data.vertices[plate.data.loops[index].vertex_index].co
                plate.data.uv_layers.active.data[index].uv = (
                    v.x / plate_width + 0.5, v.z / plate_height + 0.5)

    for angle in map(math.radians, (-134, -62, 44, 138)):
        x, y, _ = polar(0.243, angle, 0)
        cylinder("Turned foot", 0.020, 0, 0.012, turned_brass, at=(x, y))
        cylinder("Pillar bottom flange", 0.016, 0.045, 0.057, bright, at=(x, y))
        turned("Shouldered ring pillar", [(0.010, 0.056), (0.010, 0.060), (0.007, 0.064),
               (0.007, 0.122), (0.010, 0.127), (0.010, 0.138)], turned_brass, at=(x, y, 0), sides=40)
        screw("Dial mounting screw", polar(0.249, angle, 0)[:2], 0.136, 0.0033, angle=angle)

    ring("Silvered degree dial", 0.210, 0.255, 0.133, 0.140, 0.0013, silver,
         sides=360, start=ZERO - math.pi, dial_face=dial)
    ring("Dial brass underplate", 0.212, 0.252, 0.126, 0.1335, 0.0015, turned_brass, sides=180)
    prism("Fixed Newton index", [(-0.004, -0.218), (0.004, -0.218), (0, -0.201)],
          0.135, 0.141, silver, None)

    for at, top in (((0, 0), 0.164), ((0.108, 0), 0.125), (AXLE, 0.198)):
        cylinder("Spindle bearing foot", 0.014, 0.045, 0.056, bright, at=at)
        cylinder("Stationary spindle", 0.005, 0.050, top, blue, at=at)
    cylinder("Sun pedestal", 0.008, 0.161, 0.179, bright)
    pin("Plain gilt Sun", 0.021, (0, 0, 0.196), bright)

    crank = pivot("crank", (*AXLE, 0))
    intermediate = pivot("gear", (0.108, 0, 0))
    fast = pivot("gear_orbit", (0, 0, 0))
    carrier = pivot("perihelion_ring", (0, 0, 0))
    mesh_angle = math.atan2(AXLE[1], AXLE[0] - 0.108)
    for node, phase in ((crank, 2 * mesh_angle), (intermediate, math.pi / 72), (fast, 0)):
        gearwheel("Equal-speed wheel", 72, 0.0015, 0.085, node, phase)
    gearwheel("Crank reduction pinion", 24, 0.00225, 0.106, crank, mesh_angle + math.pi / 24)
    gearwheel("First reduction wheel", 72, 0.00225, 0.106, intermediate, mesh_angle)
    gearwheel("Compound pinion", 24, 0.0018, 0.063, intermediate, math.pi / 24)
    gearwheel("Perihelion output wheel", 96, 0.0018, 0.063, carrier, 0)
    ring("Reduced output sleeve", 0.0053, 0.0087, 0.067, 0.153, 0.0008, turned_brass, carrier)
    ring("Orbit drive sleeve", 0.009, 0.011, 0.085, 0.151, 0.0005, bright, fast)
    cylinder("Crank arbor", 0.008, 0.088, 0.200, turned_brass, crank)
    # Set the handle's rest position without changing its pinions' mesh phase.
    handle = pivot("Crank handle", parent=crank)
    handle.rotation_euler.z = 0.17
    spoke("Radiused crank lever", 0, 0.061, 0, 0.198, 0.014, 0.010, brass, handle)
    cylinder("Crank lever boss", 0.012, 0.191, 0.204, bright, handle)
    screw("Crank boss screw", (0, 0), 0.203, 0.006, handle, angle=1)
    cylinder("Grip spindle", 0.0049, 0.198, 0.237, blue, handle, (0.058, 0))
    grip(handle)

    for edge in (-1, 1):
        ring("Slotted ellipse guide", edge * 0.003 - 0.0011, edge * 0.003 + 0.0011,
             0.154, 0.160, 0.0005, bright, carrier, sides=200, curve=orbit)
    spoke("Far apsidal rule", 0.013, A * (1 + E), ZERO + math.pi, 0.150, 0.0045, 0.004, brass, carrier)
    for at in (orbit(0, 0, 0), orbit(0, math.pi, 0)):
        block("Guide yoke", (at[0], at[1], 0.153), (0.009, 0.010, 0.008), brass, carrier)
    prism("Blued-steel perihelion hand",
          [(-0.0024, -0.022), (-0.0020, -0.175), (0, -0.220), (0.0020, -0.175), (0.0024, -0.022)],
          0.148, 0.152, blue, carrier, edge=0.0003)

    arm = pivot("mercury_arm", (0, 0, 0.142), carrier)
    for y in (-0.0035, 0.0035):
        block("Mercury slide rail", (0.097, y, 0), (0.18, 0.004, 0.003), brass, arm)
    cylinder("Arm journal", 0.012, -0.003, 0.003, bright, arm)
    slide = pivot("mercury_slide", parent=arm)
    block("Mercury follower shoe", (0, 0, 0.001), (0.018, 0.012, 0.006), brass, slide)
    cylinder("Guide follower pin", 0.0015, 0.004, 0.035, blue, slide, sides=24)
    pin("Mercury", 0.0135, (0, 0, 0.036), silver, slide)
    arm.rotation_euler.z = ZERO + START
    slide.location.x = A * (1 - E * E) / (1 + E * math.cos(START))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("glb", type=Path)
    parser.add_argument("--blend", type=Path, help="optional model-only Blender file for previews")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"

    global brass, turned_brass, bright, silver, blue, wood
    with tempfile.TemporaryDirectory(prefix="orrery-a-") as textures:
        brass = finish("Polished wheel brass", (0.66, 0.42, 0.150), 1, 0.24, textures, "brass")
        turned_brass = finish("Lathe-turned brass", (0.66, 0.42, 0.150), 1, 0.29, textures, "turned")
        bright = finish("Polished brass and gilt", (0.82, 0.49, 0.19), 1, 0.235, textures)
        silver = finish("Polished silver plate", (0.72, 0.70, 0.67), 1, 0.24, textures)
        blue = finish("Heat-blued steel", (0.065, 0.128, 0.251), 0.94, 0.30, textures)
        wood = finish("Polished dark hardwood", tuple((channel / 255) ** 2.2 for channel in (60, 50, 44)),
                      0, 0.32, textures, "wood")
        dial = finish("Burin-cut silver dial", (0.71, 0.69, 0.65), 0.94, 0.32, textures, "dial", (2048, 128))
        plaque = finish("Burin-cut brass plate", (0.67, 0.38, 0.135), 0.25, 0.33, textures, "plaque", (768, 192))
        build(dial, plaque)
        for obj in bpy.context.scene.objects:
            if obj.type == "MESH":
                obj.modifiers.new("Export triangulation", "TRIANGULATE").keep_custom_normals = True
        bpy.ops.export_scene.gltf(filepath=str(args.glb.resolve()), export_apply=True, export_tangents=True)
        if args.blend:
            bpy.ops.wm.save_as_mainfile(filepath=str(args.blend.resolve()))


if __name__ == "__main__":
    main()
