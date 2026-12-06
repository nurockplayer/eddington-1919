"""Build the Oxford expedition rig in metres, or render one grey-stage still."""

from math import acos, cos, degrees, radians, sin, tau
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from geometry import beam, block, mesh, orient, pivot, prism, ring, shaft
from materials import material

X = Vector((1, 0, 0))
Y = Vector((0, 1, 0))
Z = Vector((0, 0, 1))
TILT = radians(2)
PLATE_Z = 1.18
MIRROR = Vector((4.22, 0, PLATE_Z - 4.22 * sin(TILT)))
LATITUDE, SOLAR_AZIMUTH, SOLAR_ALTITUDE = map(radians, (1.7, 299.1, 44.5))
SOLAR_POLE_COMPONENT = (cos(LATITUDE) * cos(SOLAR_ALTITUDE) * cos(SOLAR_AZIMUTH)
                        + sin(LATITUDE) * sin(SOLAR_ALTITUDE))
# Match the pole component in the two directions so the pole lies in the reflecting plane.
TUBE_AZIMUTH = acos((SOLAR_POLE_COMPONENT + sin(LATITUDE) * sin(TILT)) / (cos(LATITUDE) * cos(TILT)))
SUN = Vector((cos(SOLAR_AZIMUTH - TUBE_AZIMUTH) * cos(SOLAR_ALTITUDE),
              sin(TUBE_AZIMUTH - SOLAR_AZIMUTH) * cos(SOLAR_ALTITUDE), sin(SOLAR_ALTITUDE)))
POLAR = Vector((cos(TUBE_AZIMUTH) * cos(LATITUDE), sin(TUBE_AZIMUTH) * cos(LATITUDE), sin(LATITUDE)))
TUBE_FORWARD = Vector((cos(TILT), 0, -sin(TILT)))
FACE = (SUN - TUBE_FORWARD).normalized()
POLAR_FRAME = Matrix((FACE, POLAR.cross(FACE), POLAR)).transposed().to_quaternion()
SEAT = Vector((-.420, -.620, 1.660))
MIRROR_FACE_OFFSET = .0075


def finish_assembly(parent, name):
    """Group fixed details by assembly while retaining interaction and optical nodes."""
    objects = [obj for obj in parent.children if obj.type == 'MESH'
               and obj.name not in ('glass_plate', 'mirror_surface')]
    if not objects:
        return
    depsgraph = bpy.context.evaluated_depsgraph_get()
    beveled = [(obj, bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph)))
               for obj in objects if obj.modifiers]
    for obj, data in beveled:
        old = obj.data
        obj.data = data
        obj.modifiers.clear()
        bpy.data.meshes.remove(old)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = name


def fittings(name, at, axis, parent, radius=.010, turn=False):
    at, axis = Vector(at), Vector(axis)
    ring(name + ' washer', radius * 1.25, 0, .003, at, iron, parent, axis, bevel=.0005, sides=24)
    head = at + axis * .004
    if turn:
        ring(name + ' head', radius, 0, .007, head, handled_brass, parent, axis, bevel=.001, sides=32)
        slot = block(name + ' slot', (radius * 1.5, .0016, .0006), head + axis * .0036, black, parent, .00015)
        orient(slot, axis)
    else:
        ring(name + ' hex', radius, 0, .007, head, brass, parent, axis, bevel=.001, sides=6)


def board_block(name, size, at, mat, parent, grain, strip, bevel):
    board = block(name, size, at, mat, parent, bevel)
    uv = board.data.uv_layers.active.data
    for face in board.data.polygons:
        normal = max(range(3), key=lambda axis: abs(face.normal[axis]))
        axes = [axis for axis in range(3) if axis != normal]
        along = grain if grain in axes else max(axes, key=lambda axis: size[axis])
        across = next(axis for axis in axes if axis != along)
        for loop in face.loop_indices:
            point = board.data.vertices[board.data.loops[loop].vertex_index].co
            uv[loop].uv = (.5 + .96 * point[along] / size[along],
                           strip + .44 * point[across] / size[across])
    return board


def scan_faces(board, size, density, faces, end_grain=()):
    """Lay the matching 2K colour, normal and roughness atlases in millimetres."""
    uv = board.data.uv_layers.active.data
    for face in board.data.polygons:
        normal = 1 if face.index in end_grain else max(range(3), key=lambda axis: abs(face.normal[axis]))
        u, v, x, y = faces[normal]
        for loop in face.loop_indices:
            point = board.data.vertices[board.data.loops[loop].vertex_index].co
            uv[loop].uv = ((x + (point[u] + size[u] / 2) * density) / 2048,
                           1 - (y + (point[v] + size[v] / 2) * density) / 2048)


def tube_wear(name, x, angle, length, width, radius, parent):
    outline = [(-.5, -.09), (-.33, -.48), (.12, -.35), (.5, -.12),
               (.31, .25), (-.14, .47), (-.45, .24)]
    points = []
    for u, v in outline:
        phi = radians(angle) + v * width / radius
        points.append((x + u * length, radius * cos(phi), radius * sin(phi)))
    mesh(name, points, [tuple(reversed(range(len(points))))], worn_steel, (0, 0, 0), parent)


def barrel(root):
    tube = pivot('astrograph', (0, 0, PLATE_Z), root)
    tube.rotation_euler.y = TILT
    shell = pivot('painted_steel_tube', parent=tube)
    for start, end, radius in ((.176, 1.795, .175), (1.805, 3.402, .183)):
        ring('Rolled steel', radius, radius - .006, end - start, ((start + end) / 2, 0, 0), paint, shell, X)
        radial = Vector((0, cos(radians(128)), sin(radians(128))))
        run = radial * radius
        beam('Lapped seam', X * (start + .05) + run, X * (end - .033) + run, .016, .003, paint, shell, .0006)
        for k in range(14):
            at = X * (start + .088 + k * .106) + run
            ring('Peened rivet', .0035, 0, .002, at + radial * .001, iron, shell, radial, sides=12)
    for x, radius in ((.539, .175), (2.74, .183)):
        for contact_angle in (222, 318):
            points = [
                (end, (radius + .00012) * cos(radians(angle)), (radius + .00012) * sin(radians(angle)))
                for end in (x - .103, x + .103)
                for angle in range(contact_angle - 12, contact_angle + 13)
            ]
            faces = [(i, i + 1, i + 26, i + 25) for i in range(24)]
            wear = mesh('Steel burnished at saddle contact', points, faces, burnished, (0, 0, 0), shell)
            for face in wear.data.polygons:
                face.use_smooth = True
    for x, radius, width in ((.202, .188, .043), (1.774, .211, .035), (1.826, .211, .040),
                             (3.382, .205, .045), (3.443, .194, .054)):
        ring('Bolting flange', radius, radius - .039, width, (x, 0, 0), iron, shell, X)
    for dx, angle, length, width in ((-.012, 84, .010, .006), (-.009, 103, .007, .012),
                                     (-.008, 119, .014, .004), (-.012, 146, .006, .008)):
        tube_wear('Chip on the joining flange', 1.774 + dx, angle, length, width, .21116, shell)
    for x, angle, length, width in ((.268, 112, .030, .004), (.304, 143, .024, .006),
                                    (.356, 151, .040, .003)):
        tube_wear('Scuff by the plate carrier', x, angle, length, width, .17516, shell)
    for k in range(12):
        angle = tau * k / 12
        for x, radius in ((.171, .172), (1.850, .196), (3.417, .185)):
            fittings('Flange bolt', (x, radius * cos(angle), radius * sin(angle)), X, shell, .007)
    lens = pivot('objective_and_stop', (3.43, 0, 0), tube)
    ring('13 inch objective', .1651, 0, .012, (0, 0, 0), optical, lens, X)
    ring('Objective retaining ring', .179, .1651, .014, (.019, 0, 0), brass, lens, X)
    ring('8 inch aperture stop', .185, .1016, .005, (.052, 0, 0), black, lens, X, bevel=.00035)
    ring('Dew cap', .194, .188, .156, (.087, 0, 0), paint, lens, X)
    ring('Rolled dew lip', .197, .186, .013, (.169, 0, 0), iron, lens, X)
    finish_assembly(shell, 'Tube and rivets')
    finish_assembly(lens, 'Objective cell, stop and hood')
    return tube


def breech(tube):
    housing = pivot('wooden_breech', parent=tube)
    # Two tails on each end of the cap fit matching sockets through the cheeks.
    cap_edge = [(.128, .1145), (.128, .120), (.151, .117), (.151, .129), (.128, .126),
                (.128, .137), (.151, .134), (.151, .146), (.128, .143), (.128, .148)]
    left_edge = [(-y, z) for y, z in cap_edge]
    for y in (-.140, .140):
        outline = [(-.012, -.148), (.026, -.148), (.026, .148)]
        outline += [(side - .140, z) for side, z in reversed(cap_edge)]
        outline += [(-.026, .1145), (-.026, -.1145), (-.012, -.1145)]
        if y < 0:
            outline = [(-u, v) for u, v in reversed(outline)]
        cheek = prism('Through-dovetailed breech cheek', outline, .206, (.144, y, 0),
                      breech_oak, housing, .0012)
        for vertex in cheek.data.vertices:
            x, side, height = vertex.co.z, vertex.co.x, vertex.co.y
            vertex.co = (x, side, height)
        cheek.data.update()
        scan_faces(cheek, (.206, .052, .296), 4000,
                   ((2, 1, 12, 1420 if y < 0 else 1644), (0, 2, 1052, 12), (0, 1, 1204, 1678)))
    cap_outline = [(y - .0005, z - .139) for y, z in cap_edge]
    cap_outline += [(.128, .0245), (-.128, .0245)]
    cap_outline += [(y + .0005, z - .139) for y, z in reversed(left_edge)]
    cap = prism('Through-dovetailed breech cap', cap_outline, .206, (.144, 0, .139),
                breech_oak, housing, .0012)
    for vertex in cap.data.vertices:
        y, z, x = vertex.co
        vertex.co = (x, y, z)
    cap.data.update()
    shoulders = {face.index for face in cap.data.polygons if face.normal.y and face.normal.z}
    scan_faces(cap, (.206, .304, .049), 4000,
               ((1, 2, 12, 1208), (0, 2, 1204, 1450), (1, 0, -84, 12)), shoulders)
    floor = block('Seated breech bottom board', (.206, .256, .049), (.144, 0, -.139),
                  breech_oak, housing, .0022)
    scan_faces(floor, (.206, .256, .049), 4000,
               ((1, 2, 12, 856), (0, 2, 1204, 1450), (1, 0, 12, 12)))
    for y in (-.102, .102):
        for x in (-.021, .027):
            board_block('Vertical carrier guide', (.008, .012, .208), (x, y, .004),
                        guide_iron, housing, 2, .5, .0007)
    board_block('Carrier seat', (.068, .224, .016), (.005, 0, -.101),
                guide_iron, housing, 1, .5, .002)
    for y, z in ((-.124, -.117), (.124, -.117), (.124, .117)):
        shaft('Register screw sleeve', (.041, y, z), (-.027, y, z), .0075, iron, housing)
        fittings('Register screw', (-.029, y, z), -X, housing, .007, True)
    for y in (-.168, .168):
        shaft('Focusing spindle', (.126, y * .94, .024), (.126, y * 1.23, .024), .010, iron, housing)
        axis = Y if y > 0 else -Y
        ring('Focusing thumbwheel', .016, 0, .010, (.126, y * 1.22, .024),
             brass_recess, housing, axis, bevel=.00065)
        for k in range(36):
            a = tau * k / 36
            at = Vector((.126 + .0158 * cos(a), y * 1.22, .024 + .0158 * sin(a)))
            shaft('Thumbwheel knurl', at - .004 * Y, at + .004 * Y, .0006, handled_brass, housing, sides=8)
        fittings('Focus lock', (.060, y, .081), axis, housing, .0045, True)

    carrier = pivot('plate_carrier', parent=tube)
    glass = block('glass_plate', (.16, .16, .0025), (0, 0, 0), glass_mat, carrier, .0005)
    orient(glass, X)
    for y in (-.087, .087):
        block('Dark slide rebate', (.028, .012, .186), (0, y, 0), dark_oak, carrier)
    for z in (-.087, .087):
        board_block('Carrier end rail', (.028, .162, .012), (0, 0, z), frame_oak, carrier,
                    1, .69 if z < 0 else .24, .001)
    size = (.003, .145, .148)
    panel = block('Oak back panel', size, (-.0145, 0, 0), panel_oak, carrier, .0008)
    scan_faces(panel, size, 6000, ((1, 2, 12, 12), (0, 2, 44, 12), (1, 0, 12, 44)))
    for y in (-.080, .080):
        board_block('Holder stile', (.004, .012, .174), (-.015, y, 0), frame_oak, carrier,
                    2, .24 if y < 0 else .69, .0007)
    for z in (-.081, .081):
        board_block('Holder rail', (.004, .147, .012), (-.015, 0, z), frame_oak, carrier,
                    1, .69 if z < 0 else .24, .0007)
    block('Back panel brass grip', (.004, .038, .006), (-.019, .010, .062), handled_brass, carrier, .0006)
    for y in (-.004, .024):
        fittings('Grip pin', (-.021, y, .062), -X, carrier, .0015, True)
    beam('Carrier lifting bail', (-.005, -.025, .100), (-.005, .025, .100), .004, .005, handled_brass, carrier, .0006)
    for y in (-.025, .025):
        beam('Bail foot', (-.005, y, .092), (-.005, y, .100), .006, .005, iron, carrier, .0005)

    dark = pivot('dark_slide', (.017, -.080, 0), carrier)
    size = (.004, .174, .169)
    blade = block('Opaque oak withdrawal blade', size, (0, 0, 0), panel_oak, dark, .001)
    scan_faces(blade, size, 6000, ((2, 1, 1024, 12), (2, 0, 1024, 44), (0, 1, 1056, 12)))
    board_block('Oiled oak slide grip', (.018, .023, .178), (0, -.088, 0), frame_oak, dark,
                2, .69, .001)
    for z in (-.064, .064):
        fittings('Slide grip rivet', (-.010, -.088, z), -X, dark, .004, True)
    for a, b in zip([(.0, -.093, -.035), (.0, -.116, -.021), (.0, -.124, .021)],
                    [(.0, -.116, -.021), (.0, -.124, .021), (.0, -.093, .035)]):
        beam('Leather pull loop', a, b, .010, .003, leather, dark, .001)
    finish_assembly(housing, 'Breech housing and focusing fittings')
    finish_assembly(carrier, 'Plate cartridge')
    finish_assembly(dark, 'Drawn blade and grip')


def packing(root, x, rear):
    support = pivot('rear_packing_case' if rear else 'front_packing_case', (x, 0, 0), root)
    z_top = PLATE_Z - x * sin(TILT)
    lid = .789 if rear else .734
    radius = .175 if rear else .183
    flank = .365 if rear else .322
    for i in range(6):
        z = .070 + (lid - .104) * (i + .5) / 6
        plank = (lid - .104) / 6 - .003
        for side in (-1, 1):
            block('Long packing plank', (.696, .026, plank), (0, flank * side, z), pine, support, .001)
            block('End packing plank', (.026, flank * 2 - .025, plank), (side * .332, 0, z), pine, support, .001)
    for y in (-flank + .057, flank - .057):
        block('Ground runner', (.761, .083, .064), (0, y, .032), pine, support, .0015)
    for i in range(6):
        y = (i - 2.5) * (2 * flank + .03) / 6
        block('Lid plank', (.728, (2 * flank + .03) / 6 - .003, .028), (0, y, lid - .014),
              pine, support, .001)
    for x_side in (-.286, .286):
        for side in (-1, 1):
            y = flank * side
            block('Corner lash cleat', (.068, .035, lid - .071), (x_side, y + side * .017, lid / 2 + .013),
                  pine, support, .0015)
            for i in range(6):
                ring('Hand-driven nail', .004, 0, .0028, (x_side, y + side * .037, .12 + i * .107),
                     iron, support, side * Y, sides=10)
    for side in (-1, 1):
        y = side * flank
        for x in (-.073, .073):
            block('Iron handle plate', (.027, .006, .048), (x, y + side * .015, lid - .172), iron, support, .001)
            beam('Handle return', (x, y, lid - .172), (x, y + side * .033, lid - .199), .008, .007, iron, support, .001)
        shaft('Iron handle grip', (-.073, y + side * .033, lid - .199),
              (.073, y + side * .033, lid - .199), .005, iron, support, sides=12)
    saddle_floor = lid + (.030 if rear else 0)
    if rear:
        block('Lateral adjustment bed', (.365, .462, .030), (0, 0, lid + .015), iron, support)
        shaft('Lateral screw', (.05, -.277, lid + .017), (.05, .228, lid + .017), .008, brass, support)
        ring('Lateral handwheel', .037, .026, .013, (.05, -.26, lid + .017), brass, support, Y)
        beam('Lateral wheel crossbar', (.018, -.26, lid + .017), (.082, -.26, lid + .017),
             .008, .013, iron, support)
    bottom = z_top - radius * 1.414
    outline = [(-.233, saddle_floor), (.233, saddle_floor), (.233, bottom + .202),
               (.166, bottom + .166), (0, bottom), (-.166, bottom + .166), (-.233, bottom + .202)]
    saddle = prism('Sawed V-block', outline, .202, (0, 0, 0), oak, support, .0018)
    orient(saddle, X)
    for y in (-.142, .142):
        block('Saddle wedge', (.254, .095, .020), (0, y, saddle_floor + .008), oak, support, .001)
    finish_assembly(support, 'Packing case and V-block')


def exposure(root):
    screen = pivot('exposure_screen', (3.042, -.513, .905), root)
    outline = [(-.237, -.160), (.084, -.160), (.092, -.152), (.092, .147),
               (.085, .155), (-.238, .155), (-.247, .146), (-.247, -.151)]
    sheet = prism('Cardboard paddle', outline, .003, (.007, .218, .003), card, screen, .00048)
    orient(sheet, X)
    block('Wooden handle', (.012, .199, .025), (0, 0, 0), pine, screen, .0014)
    for y in (-.174, -.214):
        ring('Paddle fastener', .006, 0, .004, (-.010, y + .218, .003), iron, screen, X, sides=14)
    finish_assembly(screen, 'Cardboard with wooden handle')


def gear(name, radius, teeth, parent):
    wheel = []
    for i in range(teeth):
        for step, r in ((0, radius - .0028), (.22, radius), (.57, radius), (.80, radius - .0028)):
            angle = tau * (i + step) / teeth
            wheel.append((r * cos(angle), r * sin(angle)))
    # Extrude one annular tooth strip per tooth, leaving the spokes and hub open.
    for i in range(teeth):
        edge = wheel[i * 4:i * 4 + 4] + [wheel[((i + 1) * 4) % len(wheel)]]
        a, b = tau * i / teeth, tau * (i + 1) / teeth
        inner = radius - .006
        outline = [(inner * cos(a), inner * sin(a))] + edge + [(inner * cos(b), inner * sin(b))]
        prism(name + ' tooth', outline, .0045, (0, 0, 0), brass, parent, 0)
    ring(name + ' hub', radius * .20, 0, .014, (0, 0, 0), brass, parent, bevel=.0006)
    for i in range(5):
        radial = Vector((cos(tau * i / 5), sin(tau * i / 5), 0))
        beam(name + ' spoke', radial * (radius * .16), radial * (radius - .005),
             .004 if radius > .06 else .0026, .0045, brass, parent, .00045)
    ring(name + ' rim', radius - .004, radius - .009, .006, (0, 0, 0), brass, parent, bevel=.00055)
    finish_assembly(parent, name)


def coelostat(root):
    pier = pivot('stone_pier', (4.24, .035, 0), root)
    block('Recessed mortar core', (.587, .626, .739), (0, 0, .3695), mortar, pier, .002)
    for row, (joint_x, joint_y) in enumerate(((-.055, .067), (.093, -.058), (-.083, .043),
                                               (.065, -.083), (-.044, .081))):
        for x0, x1 in ((-.3105, joint_x - .005), (joint_x + .005, .3105)):
            for y0, y1 in ((-.330, joint_y - .005), (joint_y + .005, .330)):
                bevel = .003 + (row % 3) * .001 + (.001 if x0 > 0 else 0)
                block('Dressed stone block', (x1 - x0, y1 - y0, .138),
                      ((x0 + x1) / 2, (y0 + y1) / 2, .071 + row * .147), wall_stone, pier, bevel)
    block('Coping slab', (.672, .716, .080), (-.008, -.009, .761), stone, pier, .0035)
    finish_assembly(pier, 'Coursed stone and coping')

    mount = pivot('coelostat_clockwork', parent=root)
    base_z = .812
    for x in (3.995, 4.462):
        block('Anchor shoe', (.114, .49, .028), (x, 0, base_z), iron, mount, .008)
        for y in (-.190, .190):
            fittings('Pier anchor', (x, y, base_z + .014), Z, mount)
    for side in (-1, 1):
        bearing = MIRROR + side * .256 * POLAR
        foot = Vector((bearing.x + .082, bearing.y * .8, base_z))
        beam('Cast bearing standard', foot, bearing, .074, .073, iron, mount, .013)
        beam('Bearing diagonal stay', foot + Vector((-.14, 0, 0)), bearing, .025, .039, iron, mount, .005)
        ring('Polar bearing', .039, .015, .054, bearing, iron, mount, POLAR, bevel=.004)
        ring('Bearing oil cap', .010, 0, .017, bearing + Z * .042, brass, mount)

    turn = pivot('mirror_cell', MIRROR, root)
    turn.rotation_mode = 'QUATERNION'
    turn.rotation_quaternion = POLAR_FRAME
    ring('mirror_surface', .2032, 0, .0005, (MIRROR_FACE_OFFSET - .00025, 0, 0),
         silver, turn, X, bevel=0, sides=96)
    ring('Exposed glass edge', .2032, .197, .0145, (-.00025, 0, 0), glass_edge, turn, X, bevel=.00035, sides=96)
    ring('Black iron cell rim', .218, .204, .022, (-.012, 0, 0), iron, turn, X, sides=96)
    ring('Mirror backing plate', .211, 0, .010, (-.026, 0, 0), paint, turn, X)
    beam('Polar axle saddle', (-.035, 0, -.215), (-.035, 0, .215), .060, .033, iron, turn, .009)
    for side in (-1, 1):
        ring('Polar trunnion', .014, 0, .117, (0, 0, side * .257), iron, turn)
    for i in range(3):
        angle = tau * (i + .5) / 3
        radial = Vector((0, cos(angle), sin(angle)))
        beam('Iron retaining clip', X * .010 + radial * .193,
             X * .010 + radial * .216, .018, .006, iron, turn, .0009)
        ring('Clip screw', .0035, 0, .002, X * .014 + radial * .210, burnished, turn, X, sides=16)

    wheel = pivot('polar_gear', (0, 0, -.322), turn)
    gear('Polar wheel', .120, 90, wheel)
    main = MIRROR - .322 * POLAR
    toward_pinion = (-Z + POLAR * POLAR.dot(Z)).normalized()
    partner = main + .1601 * toward_pinion
    pinion = pivot('drive_pinion', partner, mount)
    pinion.rotation_mode = 'QUATERNION'
    pinion.rotation_quaternion = POLAR_FRAME
    gear('Drive pinion', .043, 32, pinion)
    shaft('Pinion spindle', partner + .070 * POLAR, partner - .153 * POLAR, .012, iron, mount)
    spool = partner - .115 * POLAR
    ring('Weight cord drum', .039, 0, .058, spool, iron, mount, POLAR)
    for side in (-1, 1):
        ring('Drum flange', .052, 0, .008, spool + side * .033 * POLAR, iron, mount, POLAR)
    for i in range(6):
        ring('Cord turn', .042, .038, .003, spool + (i - 2.5) * .0045 * POLAR,
             hemp, mount, POLAR, bevel=.0008)
    knob = partner - .072 * POLAR + X * .078
    beam('Winding crank', partner - .072 * POLAR, knob, .014, .011, iron, mount)
    shaft('Crank grip', knob, knob - .056 * POLAR, .013, dark_oak, mount)

    # Keep the original vertical cord, weight and pit line while the pinion follows the new axle.
    cord_top = Vector((4.10613, -.39362, spool.z + .00072))
    pit_x, pit_y = cord_top.x, cord_top.y - .044
    # The pit walls meet the staging floor at Z=0. The mouth is real geometry.
    pit = pivot('weight_pit', (pit_x, pit_y, 0), root)
    for side in (-1, 1):
        block('Pit plank lining', (.035, .30, .61), (side * .158, 0, -.301), dark_oak, pit, .005)
        block('Pit end lining', (.284, .035, .61), (0, side * .132, -.301), dark_oak, pit, .005)
        block('Pit mouth sleeper', (.064, .324, .043), (side * .162, 0, -.017), oak, pit, .007)
        block('Pit mouth crosspiece', (.274, .062, .043), (0, side * .145, -.017), oak, pit, .007)
    block('Pit bottom', (.322, .29, .041), (0, 0, -.620), mortar, pit)
    weight_at = Vector((cord_top.x, cord_top.y, .325))
    shaft('Descending hemp line', cord_top, weight_at + Z * .099, .0035, hemp, mount, sides=12)
    weight = pivot('drive_weight', weight_at, root)
    ring('Cast lead clock weight', .045, 0, .151, (0, 0, 0), iron, weight, bevel=.006)
    ring('Weight neck', .025, 0, .013, (0, 0, .077), iron, weight)
    ring('Weight eye', .015, .008, .008, (0, 0, .090), brass, weight, Y, sides=24)
    finish_assembly(turn, 'Black iron cell and rotating axle')
    finish_assembly(mount, 'Pier fittings, polar bearings and drive')
    finish_assembly(weight, 'Clock weight and eye')
    finish_assembly(pit, 'Open lined weight pit')
    return pit_x, pit_y


def metronome(root):
    case = pivot('metronome_case', (.405, -.301, .789), root)
    block('Metronome plinth', (.104, .112, .020), (0, 0, .010), dark_oak, case, .006)
    outline = [(-.051, .018), (.051, .018), (.017, .205), (-.017, .205)]
    rear = prism('Tapered timing case', outline, .077, (.009, 0, 0), oak, case, .007)
    orient(rear, X)
    for side in (-1, 1):
        beam('Metronome face moulding', (-.033, side * .049, .020), (-.033, side * .015, .203),
             .013, .012, dark_oak, case, .002)
    block('Metronome cap', (.096, .041, .018), (.005, 0, .208), dark_oak, case, .005)
    block('Escapement face', (.009, .054, .064), (-.037, 0, .054), black, case, .005)
    block('Tempo scale', (.003, .026, .097), (-.032, 0, .126), brass, case, .001)
    for i in range(14):
        block('Engraved scale mark', (.0005, .010 if i % 4 == 0 else .006, .00075),
              (-.0337, .005, .081 + i * .0068), black, case, .0001)
    arm = pivot('metronome_arm', (-.050, 0, .060), case)
    arm.rotation_euler.x = radians(-10)
    shaft('Pendulum arbor', (-.006, 0, 0), (.012, 0, 0), .0065, brass, arm, sides=20)
    shaft('Pendulum rod', (0, 0, -.019), (0, 0, .126), .00185, iron, arm, sides=12)
    block('Sliding tempo weight', (.011, .023, .015), (-.004, 0, .075), brass, arm, .002)
    ring('Pendulum bob', .008, 0, .008, (0, 0, -.020), brass, arm, X, sides=20)
    finish_assembly(case, 'Case and etched scale')
    finish_assembly(arm, 'Pendulum and bob')


def check_seat_ray():
    bpy.context.view_layer.update()
    center = MIRROR + MIRROR_FACE_OFFSET * FACE
    toward_sun_image = SUN.reflect(FACE)
    distance = (center - SEAT).dot(FACE) / toward_sun_image.dot(FACE)
    radius = (SEAT + distance * toward_sun_image - center).length
    view_ray = (center - SEAT).normalized()
    hit, _, _, _, obj, _ = bpy.context.scene.ray_cast(
        bpy.context.evaluated_depsgraph_get(), SEAT, view_ray, distance=(center - SEAT).length + .002)
    view_error = degrees(view_ray.reflect(FACE).angle(SUN))
    first_surface = obj.name if hit else 'none'
    print(f'Seat ray: eclipse intersects the mirror plane {radius:.3f} m from centre '
          f'(glass radius 0.203 m). Centre ray first hits {first_surface}, '
          f'and would reflect {view_error:.2f}° from the eclipse.', flush=True)


def preview(path, pit):
    scene = bpy.context.scene
    stage = pivot('Grey preview stage')
    neutral = material('Neutral grey stage', (.115, .115, .115), 0, .76)
    x, y = pit
    # Leave ground out of the pit aperture.
    for x0, x1, y0, y1 in ((-18, x - .12, -18, 18), (x + .12, 18, -18, 18),
                           (x - .12, x + .12, -18, y - .110), (x - .12, x + .12, y + .110, 18)):
        block('Ground', (x1 - x0, y1 - y0, .08), ((x1 + x0) / 2, (y1 + y0) / 2, -.041),
              neutral, stage, 0)
    views = {
        'wide': ((-2.12, -4.36, 2.34), (1.89, -.04, .71), 45),
        'plate-end': (SEAT, (.230, -.200, 1.250), 29),
        'mirror': ((2.73, -1.22, 1.72), (4.20, -.13, .61), 36),
    }
    at, target, lens = views[path.stem]
    camera = bpy.data.objects.new('Preview camera', bpy.data.cameras.new('Preview camera'))
    bpy.context.collection.objects.link(camera)
    camera.location = at
    camera.rotation_euler = (Vector(target) - camera.location).to_track_quat('-Z', 'Y').to_euler()
    camera.data.lens = lens
    scene.camera = camera

    def light(name, position, target, power, color, diameter):
        data = bpy.data.lights.new(name, 'AREA')
        data.energy, data.color, data.shape, data.size = power, color, 'DISK', diameter
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        obj.location = position
        obj.rotation_euler = (Vector(target) - obj.location).to_track_quat('-Z', 'Y').to_euler()

    light('Amber horizon spill', (-3.65, 2.65, 1.55), (1.90, 0, 1.08), 136, (1.0, .51, .23), 2.2)
    light('Cool veiled skylight', (-.55, -.97, 4.15), (1.8, 0, .76), 405, (.71, .81, 1.0), 4.5)
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get('Background')
    background.inputs[0].default_value = (.11, .13, .18, 1)
    background.inputs[1].default_value = .27
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 32
    scene.cycles.adaptive_threshold = .065
    scene.cycles.use_denoising = True
    scene.cycles.time_limit = 105
    scene.render.threads_mode = 'FIXED'
    scene.render.threads = 4
    scene.render.resolution_x, scene.render.resolution_y = 1440, 960
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=False)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    bpy.context.scene.unit_settings.system = 'METRIC'
    pine = material('Damp sawn pine', (.24, .17, .10), 0, .65, albedo='pine')
    oak = material('Dark hardwood', (.11, .074, .041), 0, .53, albedo='oak')
    breech_oak = material('Scanned oiled breech oak', (.04, .03, .025), 0, .86,
                          albedo='breech_oak', roughness='breech_oak_rough', normal='breech_oak_normal')
    panel_oak = material('Scanned holder and slide oak', (.08, .048, .04), 0, .86,
                          albedo='plate_oak', roughness='plate_oak_rough', normal='plate_oak_normal')
    frame_oak = material('Oiled holder frame oak', (.08, .048, .027), 0, .86, albedo='holder_frame_oak')
    dark_oak = material('Ebonised hardwood', (.049, .031, .020), 0, .57, albedo='ebonised_oak')
    paint = material('Smooth black painted sheet steel', (.019, .021, .023), .15, .41,
                     roughness='paint_roughness')
    iron = material('Blackened cast iron', (.049, .051, .053), .73, .45, roughness='iron_roughness')
    guide_iron = material('Chipped black paint on the carrier guides', (.042, .037, .032),
                          .41, .73, albedo='guide_iron')
    burnished = material('Locally burnished steel', (.080, .086, .090), .78, .38, roughness='paint_roughness')
    worn_steel = material('Exposed steel at paint wear', (.088, .090, .088), .63, .42)
    brass = material('Lacquered brass', (.50, .383, .220), .87, .34,
                     roughness='brass_roughness', coat=.18)
    handled_brass = material('Handle-worn brass', (.36, .235, .115), .79, .58)
    brass_recess = material('Tarnished brass between knurls', (.17, .106, .049), .69, .69)
    stone = material('Dressed stone', (.24, .22, .19), 0, .79,
                     albedo='stone', roughness='stone_roughness', normal='stone_normal')
    wall_stone = stone.copy()
    wall_stone.name = 'Dressed pier masonry'
    wall_stone.node_tree.nodes.get('Normal Map').inputs['Strength'].default_value = .40
    mortar = material('Dark mortar joints', (.027, .025, .022), 0, .94)
    card = material('Grey-brown cardboard', (.18, .15, .11), 0, .82, albedo='cardboard')
    black = material('Matt shutter and optical stop', (.021, .023, .024), .08, .61)
    hemp = material('Hemp cord', (.225, .159, .080), 0, .75)
    leather = material('Leather pull tab', (.085, .050, .027), 0, .62)
    silver = material('Silvered flat glass', (.94, .95, .97), 1, .018)
    glass_edge = material('Glass edge', (.145, .226, .212), .22, .20)
    optical = material('Objective glass', (.073, .123, .139), .35, .12)
    glass_mat = material('Dry photographic glass plate', (.136, .170, .154), .18, .19)

    root = pivot('Oxford expedition instrument')
    tube = barrel(root)
    breech(tube)
    packing(root, .539, True)
    packing(root, 2.74, False)
    exposure(root)
    pit = coelostat(root)
    metronome(root)
    check_seat_ray()

    output = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.suffix == '.png':
        preview(output, pit)
    else:
        bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', export_apply=True)
