"""Build the Oxford expedition rig in metres, or render one grey-stage still."""

from math import cos, radians, sin, tau
from pathlib import Path
from random import Random
import sys

import bpy
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from geometry import beam, block, orient, pivot, prism, ring, shaft
from materials import material

X = Vector((1, 0, 0))
Y = Vector((0, 1, 0))
Z = Vector((0, 0, 1))
TILT = radians(2)
PLATE_Z = 1.18
MIRROR = Vector((4.22, 0, PLATE_Z - 4.22 * sin(TILT)))
FACE = Vector((-.846, .325, .423)).normalized()
NORTH = Vector((cos(radians(68)), sin(radians(68)), .029))
POLAR = (NORTH - FACE * NORTH.dot(FACE)).normalized()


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
        ring(name + ' head', radius, 0, .007, head, brass, parent, axis, bevel=.001, sides=32)
        slot = block(name + ' slot', (radius * 1.5, .0016, .0006), head + axis * .0036, black, parent, .00015)
        orient(slot, axis)
    else:
        ring(name + ' hex', radius, 0, .007, head, brass, parent, axis, bevel=.001, sides=6)


def barrel(root):
    tube = pivot('astrograph', (0, 0, PLATE_Z), root)
    tube.rotation_euler.y = TILT
    shell = pivot('painted_steel_tube', parent=tube)
    for start, end, radius in ((.176, 1.795, .175), (1.805, 3.402, .183)):
        ring('Rolled steel', radius, radius - .006, end - start, ((start + end) / 2, 0, 0), paint, shell, X)
        for angle in (radians(38), radians(218)):
            radial = Vector((0, cos(angle), sin(angle)))
            run = radial * radius
            beam('Lapped seam', X * (start + .05) + run, X * (end - .033) + run, .025, .006, paint, shell, .0012)
            for k in range(14):
                at = X * (start + .088 + k * .106) + run
                ring('Peened rivet', .005, 0, .004, at + radial * .001, iron, shell, radial, sides=12)
    for x, radius, width in ((.202, .188, .043), (1.774, .211, .035), (1.826, .211, .040),
                             (3.382, .205, .045), (3.443, .194, .054)):
        ring('Bolting flange', radius, radius - .039, width, (x, 0, 0), iron, shell, X)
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
    for y in (-.140, .140):
        side = block('Breech cheek', (.206, .052, .296), (.144, y, 0), oak, housing, .009)
        side.rotation_euler.z = -.055 if y < 0 else .055
    for z in (-.139, .139):
        block('Breech board', (.206, .256, .049), (.144, 0, z), oak, housing, .008)
    for y in (-.102, .102):
        for x in (-.021, .027):
            block('Vertical carrier guide', (.010, .020, .208), (x, y, .004), brass, housing, .002)
    block('Carrier seat', (.068, .224, .016), (.005, 0, -.101), iron, housing)
    for y, z in ((-.124, -.117), (.124, -.117), (.124, .117)):
        shaft('Plate register', (.008, y, z), (-.042, y, z), .0065, iron, housing)
        fittings('Register screw', (-.048, y, z), -X, housing, .014, True)
    for y in (-.168, .168):
        shaft('Focusing spindle', (.126, y * .94, .024), (.126, y * 1.23, .024), .010, iron, housing)
        axis = Y if y > 0 else -Y
        ring('Focusing thumbwheel', .032, 0, .018, (.126, y * 1.22, .024), brass, housing, axis)
        for k in range(30):
            a = tau * k / 30
            at = Vector((.126 + .0315 * cos(a), y * 1.22, .024 + .0315 * sin(a)))
            shaft('Thumbwheel knurl', at - .007 * Y, at + .007 * Y, .0016, brass, housing, sides=8)
        fittings('Focus lock', (.060, y, .081), axis, housing, .008, True)

    carrier = pivot('plate_carrier', parent=tube)
    glass = block('glass_plate', (.16, .16, .0025), (0, 0, 0), glass_mat, carrier, .0005)
    orient(glass, X)
    for y in (-.087, .087):
        block('Dark slide rebate', (.028, .012, .186), (0, y, 0), dark_oak, carrier)
    for z in (-.087, .087):
        block('Carrier end rail', (.028, .162, .012), (0, 0, z), dark_oak, carrier)
    block('Back shutter', (.004, .172, .174), (-.015, 0, 0), black, carrier, .001)
    block('Back panel brass grip', (.006, .069, .012), (-.019, .010, .062), brass, carrier, .002)
    for y in (-.019, .039):
        fittings('Grip pin', (-.022, y, .062), -X, carrier, .0026, True)
    beam('Carrier lifting bail', (-.005, -.046, .105), (-.005, .046, .105), .008, .009, brass, carrier)
    for y in (-.046, .046):
        beam('Bail foot', (-.005, y, .089), (-.005, y, .105), .011, .009, iron, carrier)

    dark = pivot('dark_slide', (.017, -.080, 0), carrier)
    block('Opaque withdrawal blade', (.004, .174, .169), (0, 0, 0), black, dark, .001)
    block('Ebonised slide grip', (.018, .023, .178), (0, -.088, 0), dark_oak, dark, .004)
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
            mat = oak if (i + (side > 0)) % 3 else pale_oak
            block('Long packing plank', (.696, .026, plank), (0, flank * side, z), mat, support, .003)
            block('End packing plank', (.026, flank * 2 - .025, plank), (side * .332, 0, z), mat, support, .003)
    for y in (-flank + .057, flank - .057):
        block('Ground runner', (.761, .083, .064), (0, y, .032), dark_oak, support, .007)
    for i in range(6):
        y = (i - 2.5) * (2 * flank + .03) / 6
        block('Lid plank', (.728, (2 * flank + .03) / 6 - .003, .028), (0, y, lid - .014),
              oak if i % 2 else pale_oak, support, .004)
    for x_side in (-.286, .286):
        for side in (-1, 1):
            y = flank * side
            block('Corner lash cleat', (.068, .035, lid - .071), (x_side, y + side * .017, lid / 2 + .013),
                  dark_oak, support, .006)
            for i in range(6):
                ring('Hand-driven nail', .004, 0, .0028, (x_side, y + side * .037, .12 + i * .107),
                     iron, support, side * Y, sides=10)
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
    saddle = prism('Sawed V-block', outline, .202, (0, 0, 0), oak, support, .008)
    orient(saddle, X)
    for y in (-.142, .142):
        block('Saddle wedge', (.254, .095, .020), (0, y, saddle_floor + .008), pale_oak, support)
    finish_assembly(support, 'Packing case and V-block')


def exposure(root):
    screen = pivot('exposure_screen', (3.042, -.513, .905), root)
    outline = [(-.234, -.157), (-.099, -.171), (.070, -.154), (.091, -.124), (.092, .125),
               (.058, .155), (-.210, .156), (-.247, .123)]
    sheet = prism('Cardboard paddle', outline, .005, (.007, .218, .003), card, screen, .0014)
    orient(sheet, X)
    block('Wooden handle', (.018, .199, .032), (0, 0, 0), oak, screen, .006)
    for y in (-.174, -.214):
        ring('Paddle fastener', .006, 0, .004, (-.010, y + .218, .003), iron, screen, X, sides=14)
    finish_assembly(screen, 'Cardboard with wooden handle')


def gear(name, center, radius, teeth, parent):
    wheel = []
    for i in range(teeth):
        for step, r in ((0, radius - .004), (.20, radius), (.60, radius), (.80, radius - .004)):
            angle = tau * (i + step) / teeth
            wheel.append((r * cos(angle), r * sin(angle)))
    # Extrude one annular tooth strip per tooth, leaving the spokes and hub open.
    for i in range(teeth):
        edge = wheel[i * 4:i * 4 + 4] + [wheel[((i + 1) * 4) % len(wheel)]]
        a, b = tau * i / teeth, tau * (i + 1) / teeth
        inner = radius - .010
        outline = [(inner * cos(a), inner * sin(a))] + edge + [(inner * cos(b), inner * sin(b))]
        tooth = prism(name + ' tooth', outline, .008, center, brass, parent, 0)
        orient(tooth, POLAR)
    hub = ring(name + ' hub', radius * .27, 0, .020, center, brass, parent, POLAR)
    for i in range(5):
        radial = hub.rotation_quaternion @ Vector((cos(tau * i / 5), sin(tau * i / 5), 0))
        shaft(name + ' spoke', center + radial * (radius * .19), center + radial * (radius - .008),
              .008 if radius > .06 else .004, brass, parent)
    ring(name + ' rim', radius - .006, radius - .014, .011, center, brass, parent, POLAR, bevel=.001)


def coelostat(root):
    pier = pivot('stone_pier', (4.24, .035, 0), root)
    rng = Random(1919)
    block('Stone core and joints', (.58, .58, .739), (0, 0, .3695), mortar, pier, .022)
    for row in range(5):
        z = .071 + row * .147
        breaks = (.29, .37) if row % 2 else (.38, .28)
        y = -.33
        for i, width in enumerate(breaks):
            x = rng.uniform(-.013, .013)
            stone_block = block('Dressed fieldstone', (.621 + rng.uniform(-.022, .022), width - .009, .144),
                                (x, y + width / 2, z + rng.uniform(-.004, .004)),
                                stone if (i + row) % 3 else mortar, pier, rng.uniform(.013, .024))
            stone_block.rotation_euler.z = rng.uniform(-.028, .028)
            y += width
    block('Coping slab', (.672, .716, .080), (-.008, -.009, .761), stone, pier, .021)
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
    turn.rotation_quaternion = Matrix((FACE, POLAR.cross(FACE), POLAR)).transposed().to_quaternion()
    ring('mirror_surface', .2032, 0, .015, (0, 0, 0), silver, turn, X, bevel=.00035, sides=96)
    ring('Mirror cell rim', .222, .204, .034, (-.009, 0, 0), iron, turn, X, sides=96)
    ring('Undercut brass bezel', .216, .2035, .005, (.009, 0, 0), brass, turn, X, bevel=.0006, sides=96)
    ring('Mirror backing plate', .211, 0, .010, (-.026, 0, 0), paint, turn, X)
    beam('Polar axle saddle', (-.035, 0, -.215), (-.035, 0, .215), .060, .033, iron, turn, .009)
    for side in (-1, 1):
        ring('Polar trunnion', .014, 0, .117, (0, 0, side * .257), iron, turn)
    for i in range(6):
        angle = tau * (i + .5) / 6
        at = (.011, .214 * cos(angle), .214 * sin(angle))
        fittings('Cell countersunk screw', at, X, turn, .005, True)

    main = MIRROR - .322 * POLAR
    partner = main + Vector((.013, .023, -.152))
    gear('Polar wheel', main, .120, 54, mount)
    gear('Drive pinion', partner, .043, 20, mount)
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

    cord_top = spool + X * .040 - .012 * POLAR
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
    finish_assembly(turn, 'Bezel and rotating axle')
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
        'plate-end': ((-.420, -.620, 1.660), (.230, -.200, 1.250), 29),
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

    warm = (3.38, -.91, 1.82) if path.stem == 'mirror' else (-.42, -.86, 1.86)
    light('Warm working lamp', warm, (warm[0] + .4, 0, 1.08), 92, (1.0, .63, .34), .23)
    cool = Vector((.80, 1.38, 4.05))
    power = 870
    if path.stem == 'mirror':
        toward_camera = (camera.location - MIRROR).normalized()
        cool = MIRROR + 3.5 * (2 * toward_camera.dot(FACE) * FACE - toward_camera) + Vector((.18, 0, 1.62))
        power = 370
    light('Cool sky source', cool, (2.45, 0, .76), power, (.64, .77, 1.0), 3.4)
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get('Background')
    background.inputs[0].default_value = (.11, .13, .18, 1)
    background.inputs[1].default_value = .16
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
    oak = material('Wet packing timber', (.210, .119, .056), 0, .34, 'wood', 7)
    pale_oak = material('Exposed damp endwood', (.274, .164, .087), 0, .41, 'wood', 14)
    dark_oak = material('Ebonised and stained timber', (.105, .063, .036), 0, .36, 'wood', 23)
    paint = material('Worn green-black tube paint', (.063, .098, .086), .34, .39, 'paint', 11)
    iron = material('Blackened cast iron', (.072, .079, .081), .72, .42, 'paint', 12)
    brass = material('Finger-worn brass', (.57, .348, .125), .83, .34, 'metal', 31)
    stone = material('Weathered grey volcanic stone', (.253, .242, .204), 0, .74, 'stone', 17)
    mortar = material('Dark stone joints', (.153, .146, .13), 0, .83, 'stone', 18)
    card = material('Rain-darkened cardboard', (.293, .207, .115), 0, .68, 'fiber', 19)
    black = material('Matt shutter and optical stop', (.035, .041, .040), .08, .58, 'fiber', 21)
    hemp = material('Hemp cord', (.225, .159, .080), 0, .75)
    leather = material('Leather pull tab', (.085, .050, .027), 0, .62)
    silver = material('Silvered flat glass', (.88, .91, .95), 1, .042)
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

    output = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.suffix == '.png':
        preview(output, pit)
    else:
        bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', export_apply=True)
