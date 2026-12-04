"""Build the Príncipe rig in metres. Pass an output GLB and optional preview directory."""

import argparse
from math import cos, radians, sin, tan, tau
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
from geometry import bevel, block, disc, draw_bar, extrusion, group, lathe, merge, mesh, ring, rod
from surfaces import material, weathered


AXIS = (1, 0, 0)
TRANSVERSE = (0, 1, 0)
INCH = .0254
TILT = radians(2)
PLATE_HEIGHT = 1.20
FOCAL = 3.43
MIRROR_DISTANCE = 4.64
WOOD = "Rain-darkened packing timber"


def finish_group(parent, name):
    parts = [obj for obj in parent.children if obj.type == "MESH"]
    if parts:
        merged = merge(parts, parts[0])
        merged.name = name


def bolt(name, pos, radius, mat, parent, axis=(0, 0, 1), depth=None):
    return disc(name, pos, radius, depth if depth is not None else radius * .55,
                mat, parent, axis, sides=6)


def materials():
    return {
        "wood": weathered(WOOD, (.083, .045, .026), (.44, .27, .145), .39, 0, "wood"),
        "breech": weathered("Oiled breech hardwood", (.06, .030, .018), (.34, .17, .093), .30, 0, "wood"),
        "paint": weathered("Black olive japanned iron", (.046, .056, .050), (.25, .28, .241), .36, .26, "metal"),
        "iron": weathered("Blackened steel", (.075, .084, .094), (.27, .29, .31), .41, .73, "metal"),
        "brass": weathered("Tarnished brass", (.29, .19, .071), (.75, .53, .26), .31, .80, "metal"),
        "stone": weathered("Damp, dressed basalt", (.13, .136, .127), (.44, .43, .379), .61, 0, "stone"),
        "card": weathered("Wax-darkened cardboard", (.20, .12, .063), (.46, .32, .181), .72, 0, "card"),
        "mortar": material("Recessed dark mortar", (.055, .051, .044), .86),
        "felt": material("Light trap blackening", (.018, .017, .016), .85),
        "glass": material("Dark blue optical crown", (.082, .123, .15), .11, .60),
        "plate": material("Unexposed glass plate backing", (.079, .087, .079), .23, .18),
        "mirror": material("Silvered plane glass", (.86, .89, .94), .047, 1),
        "marks": material("Ivory scale marks", (.58, .48, .29), .54, .12),
        "cord": material("Waxed linen drive cord", (.22, .137, .068), .77),
    }


def octagon(half, corner):
    return [(-half + corner, -half), (half - corner, -half), (half, -half + corner),
            (half, half - corner), (half - corner, half), (-half + corner, half),
            (-half, half - corner), (-half, -half + corner)]


def octagonal_band(name, start, end, half, wall, corner, mat, parent):
    shapes = (octagon(half, corner), octagon(half - wall, corner * .76))
    verts = [(x, y, z) for shape in shapes for x in (start, end) for y, z in shape]
    faces = []
    for i in range(8):
        j = (i + 1) % 8
        faces += [(i, j, j + 8, i + 8), (i + 16, i + 24, j + 24, j + 16),
                  (i, i + 16, j + 16, j), (i + 8, j + 8, j + 24, i + 24)]
    return mesh(name, verts, faces, mat, parent)


def tube_shell(parent, m):
    # Two folded steel shells with their bolted transit joint midway along the tube.
    for index, (start, end) in enumerate(((.196, 1.76), (1.76, 3.408))):
        half = .191 if index == 0 else .199
        octagonal_band(f"Folded steel tube section {index + 1}", start, end, half, .007, .031,
                        m["paint"], parent)
        for y, z in ((-half - .001, -.132), (half + .001, .132)):
            block("Lapped longitudinal seam", ((start + end) / 2, y, z),
                  (end - start, .005, .035), m["iron"], parent, .001)
            for rivet in range(12):
                x = start + (end - start) * (rivet + .5) / 12
                disc("Round seam rivet", (x, y * 1.017, z), .0052, .0032, m["iron"], parent,
                     (0, 1 if y > 0 else -1, 0), sides=10)
    for x, half in ((.200, .220), (1.747, .217), (1.776, .222), (3.396, .230)):
        flange = octagonal_band("Steel transit flange", x - .01, x + .01, half, half - .179, .048,
                                m["paint"], parent)
        bevel(flange, .003)
        for y, z in ((.196, .146), (-.196, .146), (.196, -.146), (-.196, -.146)):
            bolt("Flange hex fastener", (x + .014, y, z), .011, m["iron"], parent, AXIS)
    # Round cells seat concentrically in the folded shell.
    ring("Objective tail collar", (3.417, 0, 0), .204, .153, .07, m["iron"], parent, AXIS)
    ring("13 inch objective cell", (FOCAL, 0, 0), .184, 13 * INCH / 2, .05, m["brass"], parent, AXIS)
    lathe("13 inch crown objective", (FOCAL, 0, 0),
          [(0, -.009), (13 * INCH / 2, -.009), (13 * INCH / 2, .009), (.110, .014), (0, .017)],
          m["glass"], parent, AXIS)
    ring("8 inch aperture stop in blackened brass", (3.467, 0, 0), .184, 8 * INCH / 2,
         .012, m["iron"], parent, AXIS)
    ring("Dew cap", (3.544, 0, 0), .186, .177, .159, m["paint"], parent, AXIS)
    ring("Rolled dew cap lip", (3.624, 0, 0), .188, .175, .010, m["iron"], parent, AXIS)


def plate_end(parent, m):
    body = group("Wooden breech", (.104, 0, 0), parent)
    box = octagonal_band("Hardwood breech box", -.063, .100, .198, .046, .012, m["breech"], body)
    bevel(box, .006)
    for y in (-.133, .133):
        block("Brass upright guide", (-.075, y, .004), (.038, .049, .365), m["brass"], body)
        block("Blackened carrier channel", (-.100, y * .72, .004), (.026, .026, .180), m["iron"], body, .002)
        for z in (-.145, .155):
            bolt("Countersunk guide screw", (-.097, y, z), .008, m["iron"], body, AXIS)
    for z in (-.173, .178):
        block("Brass breech crosspiece", (-.074, 0, z), (.039, .239, .026), m["brass"], body)
    for side in (-1, 1):
        block("Carrier seat upright", (-.067, side * .094, 0), (.013, .024, .203), m["felt"], body)
        block("Carrier seat crosspiece", (-.067, 0, side * .094), (.013, .164, .024), m["felt"], body)
    for y, z in ((-.109, -.104), (.109, -.104), (0, .106)):
        disc("Plate register screw", (-.082, y, z), .007, .013, m["brass"], body, AXIS, sides=16)
    for y in (-.188, .188):
        block("Focus rack guide", (.016, y, -.037), (.150, .034, .031), m["iron"], body)
        rod("Draw screw", (-.114, y, -.036), (.082, y, -.036), .009, m["brass"], body)
        disc("Focus thumbwheel", (-.117, y, -.036), .030, .019, m["brass"], body, AXIS)
        for i in range(32):
            theta = tau * i / 32
            knurl = Vector((-.117, y + .030 * cos(theta), -.036 + .030 * sin(theta)))
            rod("Straight thumbwheel knurl", knurl + Vector((-.006, 0, 0)),
                knurl + Vector((.006, 0, 0)), .0009, m["iron"], body, sides=6)
    block("Focus index brass strip", (.029, -.206, .015), (.108, .006, .027), m["brass"], body, .001)
    for i in range(19):
        block("Focus graduation", (-.019 + .0052 * i, -.2091, .016),
              (.0010, .0005, .018 if i % 5 == 0 else .009), m["felt"], body, .00015)
    block("Focus witness line", (.026, -.212, .035), (.002, .002, .012), m["marks"], body, .0003)
    finish_group(body, "Breech timber and focusing hardware")

    rails = [block("Carrier hardwood rail", (0, y, 0), (.023, .014, .16), m["breech"], parent)
             for y in (-.073, .073)]
    rails += [block("Carrier hardwood rail", (0, 0, z), (.023, .132, .014), m["breech"], parent)
              for z in (-.073, .073)]
    carrier = merge(rails, rails[0])
    carrier.name = "plate_carrier"
    # Restore the origin to the centre of the plate after joining from a side rail.
    for vertex in carrier.data.vertices:
        vertex.co.y -= .073
    carrier.location.y = 0
    block("16 cm glass plate", (.003, 0, 0), (.0028, .16, .16), m["plate"], carrier, .0005)
    block("Fixed rear dark shutter", (.008, 0, 0), (.0028, .145, .145), m["iron"], carrier, .001)
    rod("Second shutter pull", (.010, -.023, -.081), (.010, .023, -.081), .004, m["brass"], carrier)
    slide = group("dark_slide", (-.011, 0, .149), carrier)
    block("Half withdrawn blackened slide", (0, 0, -.075), (.0035, .143, .155), m["iron"], slide, .001)
    block("Slide grip header", (-.001, 0, -.002), (.011, .156, .013), m["brass"], slide, .002)
    draw_bar("Bow pull", [(-.003, -.039, 0), (-.012, -.037, .014),
                           (-.016, -.028, .023), (-.016, .028, .023),
                           (-.012, .037, .014), (-.003, .039, 0)], .0039, m["brass"], slide)
    finish_group(slide, "Dark slide and bow pull")


def packing_support(x, rear, root, m):
    pos = (x * cos(TILT), 0, 0)
    stand = group("Breech support" if rear else "Objective support", pos, root)
    seat = PLATE_HEIGHT - x * sin(TILT)
    width = .65 if rear else .58
    depth = .84 if rear else .77
    case_top = .818 if rear else .746
    for i in range(5):
        height = (case_top - .074) / 5
        z = .074 + height * (i + .5)
        suffix = str(i + 1)
        for side in (-1, 1):
            block("Long packing plank " + suffix, (0, side * (width / 2 - .015), z),
                  (depth, .030, height - .0027), m["wood"], stand, .004)
            block("End packing plank " + suffix, (side * (depth / 2 - .015), 0, z),
                  (.030, width - .062, height - .0033), m["wood"], stand, .0035)
    for side in (-1, 1):
        block("Case ground skid", (.02, side * (width / 2 - .073), .037),
              (depth + .063, .083, .074), m["wood"], stand, .009)
        block("Case face cleat", (side * (depth / 2 - .138), -width / 2 - .01, case_top * .54),
              (.073, .032, case_top - .044), m["wood"], stand, .005)
        block("Far face cleat", (side * (depth / 2 - .138), width / 2 + .01, case_top * .54),
              (.073, .032, case_top - .044), m["wood"], stand, .005)
        for z in (.12, case_top - .072):
            for y_sign in (-1, 1):
                bolt("Hand-forged case nail", (side * (depth / 2 - .138), y_sign * (width / 2 + .027), z),
                     .0065, m["iron"], stand, TRANSVERSE, .004)
    for i in range(5):
        board = width / 5
        block("Packing case lid plank", (0, (i - 2) * board, case_top + .014),
              (depth + .023, board - .002, .032), m["wood"], stand, .004)
    for end in (-1, 1):
        ax = end * (depth / 2 + .014)
        draw_bar("Forged carrying staple", [(ax, -.080, case_top - .161), (ax + end * .036, -.061, case_top - .183),
                                            (ax + end * .036, .061, case_top - .183), (ax, .080, case_top - .161)],
                 .008, m["iron"], stand)
    base = case_top + .032
    if rear:
        block("Breech lateral adjustment rail", (0, 0, base + .017),
              (.258, .535, .034), m["iron"], stand)
        rod("Breech transverse leadscrew", (-.103, -.312, base + .031),
            (-.103, .271, base + .031), .012, m["brass"], stand)
        disc("Traverse adjuster handwheel", (-.103, -.304, base + .031), .041, .017,
             m["iron"], stand, TRANSVERSE)
        base += .035
    y = .310 if rear else .276
    cradle = [(-y, base), (y, base), (y, seat - .097), (.199, seat - .145),
              (.161, seat - .194), (-.161, seat - .194), (-.199, seat - .145), (-y, seat - .097)]
    extrusion("Saw-cut oak V-block", cradle, (-.151, .151), m["wood"], stand, .007)
    for side in (-1, 1):
        bolt("V-block hold-down", (0, side * (y - .033), seat - .101), .012, m["iron"], stand)
    finish_group(stand, "V-block and packing case")


def gear(name, pos, radius, teeth, parent, m):
    thickness = .014
    inner = radius * .79
    verts = []
    for x in (-thickness / 2, thickness / 2):
        for inside in (False, True):
            for i in range(teeth * 4):
                theta = i * tau / (teeth * 4)
                r = inner if inside else radius * (.91 if i % 4 in (0, 3) else 1)
                verts.append((x, r * cos(theta), r * sin(theta)))
    n = teeth * 4
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces += [(i, j, j + 2*n, i + 2*n), (i+n, i+3*n, j+3*n, j+n),
                  (i, i+n, j+n, j), (i+2*n, j+2*n, j+3*n, i+3*n)]
    mesh(name + " toothed rim", verts, faces, m["brass"], parent, pos)
    x, y, z = pos
    for i in range(5):
        angle = i * tau / 5
        spoke = block(name + " spoke", (x, y + inner * .52 * cos(angle), z + inner * .52 * sin(angle)),
                      (thickness * .82, inner * 1.08, radius * .145), m["brass"], parent, .0014)
        spoke.rotation_euler.x = angle
    disc(name + " hub", pos, radius * .23, .023, m["brass"], parent, AXIS, sides=24)


def pier_and_drive(root, m, rng):
    x = MIRROR_DISTANCE
    assembly = group("Stone pier and coelostat", (x, 0, 0), root)
    mirror_z = PLATE_HEIGHT - MIRROR_DISTANCE * tan(TILT)
    block("Pier mortar core", (0, 0, .332), (.532, .544, .66), m["mortar"], assembly)
    block("Dressed footing", (.012, -.009, .079), (.666, .654, .156), m["stone"], assembly, .022)
    for i in range(3):
        z = .206 + .147 * i
        for j in range(2):
            for k in range(2):
                block(f"Pier basalt course {i + 1} block {j * 2 + k + 1}",
                      ((j - .5) * .283 + rng.uniform(-.012, .012),
                       (k - .5) * .286 + rng.uniform(-.010, .010), z + rng.uniform(-.008, .008)),
                      (.274, .279, .138), m["stone"], assembly, rng.uniform(.011, .020))
    block("Leveled stone cap", (-.005, .003, .607), (.638, .625, .113), m["stone"], assembly, .015)
    block("Coelostat cast iron bed", (.02, 0, .675), (.465, .358, .041), m["iron"], assembly, .008)
    for a in (-1, 1):
        for b in (-1, 1):
            bolt("Coelostat foundation bolt", (.02 + a * .196, b * .147, .701), .015, m["brass"], assembly)

    polar = Vector((cos(radians(68)), sin(radians(68)), tan(radians(1.67)))).normalized()
    pivot = Vector((.024, -.010, mirror_z))
    for sign in (-1, 1):
        end = pivot + sign * .246 * polar
        rod("Cast upright", (end.x + .061, end.y, .693), end, .037, m["paint"], assembly, sides=20)
        rod("Cast diagonal stiffener", (end.x - .084, end.y * .74, .695), end,
            .018, m["iron"], assembly)
        disc("Polar shaft bearing", end, .045, .023, m["brass"], assembly, polar, sides=32)
        disc("Polar shaft end cap", end + sign * .021 * polar, .023, .023,
             m["iron"], assembly, polar, sides=24)

    cell = group("mirror_cell", pivot, assembly)
    cell.rotation_mode = "QUATERNION"
    cell.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(polar)
    face_normal = Vector((cos(radians(201)) * cos(radians(25)),
                          -sin(radians(201)) * cos(radians(25)), sin(radians(25))))
    orient = cell.rotation_quaternion.inverted() @ face_normal
    mount = group("Mirror cradle orientation", (0, 0, 0), cell)
    mount.rotation_mode = "QUATERNION"
    mount.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(orient)
    disc("Recessed cast cell back", (0, 0, -.040), .224, .043, m["paint"], mount)
    ring("Cell retaining rim", (0, 0, -.015), .215, .2033, .043, m["iron"], mount)
    disc("mirror_glass", (0, 0, 0), 16 * INCH / 2, .012, m["mirror"], mount, sides=96)
    for i in range(3):
        angle = (.19 + i / 3) * tau
        clip = (.211 * cos(angle), .211 * sin(angle), .007)
        tab = block("Silvered glass retaining clip", clip, (.026, .016, .009), m["brass"], mount, .002)
        tab.rotation_euler.z = angle
        bolt("Retaining clip screw", (clip[0], clip[1], .014), .0045, m["iron"], mount)
    for side in (-1, 1):
        rod("Polar trunnion", (0, 0, side * .208), (0, 0, side * .246), .017, m["iron"], cell)

    block("Clock shelf off the pier", (.100, -.341, .722), (.196, .285, .035), m["iron"], assembly, .005)
    rod("Clock shelf stay", (.100, -.240, .668), (.100, -.465, .715), .014, m["iron"], assembly)
    clock = group("Weight-driven clockwork", (.098, -.338, .793), assembly)
    for xplate in (-.058, .058):
        for z in (-.052, .184):
            block("Clock bed and crown rail", (xplate, 0, z), (.017, .264, .022), m["iron"], clock)
        for y in (-.124, .124):
            block("Clock side frame", (xplate, y, .067), (.019, .023, .236), m["brass"], clock)
    for y in (-.124, .124):
        for z in (-.046, .176):
            rod("Clock brass distance pillar", (-.064, y, z), (.069, y, z), .009, m["brass"], clock)
    for pos, radius, teeth in [((-.071, -.019, .058), .089, 38),
                               ((-.075, .063, .140), .033, 17),
                               ((.001, -.079, .134), .028, 15)]:
        gear("Drive train gear", pos, radius, teeth, clock, m)
        rod("Clock gear arbor", (-.094, pos[1], pos[2]), (.086, pos[1], pos[2]), .0065, m["iron"], clock)
    disc("Weight line drum", (.036, -.019, .058), .044, .038, m["iron"], clock, AXIS, sides=32)
    for xx in (.014, .056):
        disc("Drum flange", (xx, -.019, .058), .048, .006, m["brass"], clock, AXIS, sides=32)
    rod("Drive transmission rod", (.027, .045, .141), (-.077, .157, .196), .008, m["iron"], clock)
    draw_bar("Winding crank", [(.081, -.019, .058), (.108, -.019, .058), (.108, -.077, .020),
                                (.145, -.077, .020)], .009, m["brass"], clock)
    disc("Winding knob", (.149, -.077, .020), .014, .029, m["wood"], clock, AXIS, sides=24)
    finish_group(clock, "Clockwork frame, gears and winding crank")

    pit_center = (x + .134, -.531)
    pit = group("Open weight pit", (*pit_center, 0), root)
    for coordinate, size in [
        ((0, -.174, -.288), (.326, .057, .595)), ((0, .174, -.288), (.326, .057, .595)),
        ((-.163, 0, -.288), (.055, .290, .595)), ((.163, 0, -.288), (.055, .290, .595)),
        ((0, 0, -.582), (.383, .397, .022)),
    ]:
        block("Below-grade pit lining", coordinate, size, m["mortar"], pit, .005)
    for i in range(4):
        for j in (-1, 1):
            block("Pit dressed coping stone", (.119 * (i - 1.5), j * .174, .008),
                  (.111, .055, .056), m["stone"], pit, .009)
    for j in (-1, 1):
        block("Pit end coping stone", (j * .186, 0, .011), (.058, .287, .059), m["stone"], pit, .009)
    finish_group(pit, "Below-grade shaft and stone coping")

    weight = group("drive_weight", (*pit_center, .168), root)
    weight_body = [(0, -.088), (.044, -.088), (.051, -.081), (.051, .079), (.044, .086), (0, .086)]
    lathe("Cast driving weight", (0, 0, 0), weight_body, m["iron"], weight, sides=36)
    ring("Weight hanging eye", (0, 0, .100), .020, .011, .010, m["brass"], weight, AXIS)
    rod("Pit fairlead bracket", (.134, -.459, .731), (.134, -.506, .835), .009, m["iron"], assembly)
    disc("Grooved pit fairlead", (.134, -.506, .835), .025, .015, m["brass"], assembly, AXIS, sides=32)
    draw_bar("Gravity drive linen line", [(x + .134, -.357, .895), (x + .134, -.502, .861),
                                            (x + .134, -.531, .835), (*pit_center, .268)],
             .0025, m["cord"], root)
    finish_group(assembly, "Stone pier, bearings and drive support")
    return pit_center


def exposure_and_metronome(root, tube, m):
    screen = group("exposure_screen", (3.73, -.345, .223), tube)
    screen.rotation_euler.z = radians(-34)
    block("Exposed cardboard shutter", (0, .026, -.182), (.006, .395, .405),
          m["card"], screen, .002)
    for y in (-.158, .209):
        block("Folded card edging", (-.001, y, -.182), (.009, .016, .401), m["card"], screen, .002)
    block("Card wooden finger grip", (.011, 0, -.002), (.018, .115, .034), m["wood"], screen, .004)
    draw_bar("Screen wire handle", [(.009, -.039, .004), (.019, -.030, .047),
                                      (.019, .030, .047), (.009, .039, .004)], .0037, m["iron"], screen)
    finish_group(screen, "Cardboard shield and grip")

    tick = group("Mechanical metronome", (.524, -.224, .851), root)
    block("Metronome moulded foot", (0, 0, .013), (.121, .126, .026), m["breech"], tick, .007)
    verts = [(-.051, -.053, .015), (.055, -.053, .015), (.055, .053, .015), (-.051, .053, .015),
             (-.018, -.014, .209), (.018, -.014, .209), (.018, .014, .209), (-.018, .014, .209)]
    sides = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)]
    mesh("Open pyramidal metronome cabinet", verts, sides, m["breech"], tick)
    scale = block("Beat scale", (-.034, 0, .110), (.005, .052, .151), m["felt"], tick, .0015)
    scale.rotation_euler.y = radians(9.6)
    for i in range(13):
        z = .052 + .0092 * i
        block("Metronome tempo mark", (-.048 + (.168 * (z - .028)), -.012, z),
              (.0016, .015 if i % 3 == 0 else .008, .0012), m["marks"], tick, .0003)
    bolt("Metronome winding arbor", (.006, -.058, .051), .012, m["brass"], tick, TRANSVERSE)
    block("Metronome key", (.006, -.065, .051), (.036, .009, .010), m["brass"], tick, .002)
    arm = group("metronome_arm", (-.059, 0, .038), tick)
    arm.rotation_euler.x = radians(15)
    rod("Pendulum arm", (0, 0, -.009), (.014, 0, .162), .0025, m["brass"], arm)
    block("Pendulum sliding bob", (.009, 0, .100), (.012, .020, .015), m["iron"], arm, .002)
    finish_group(arm, "Pendulum and bob")
    finish_group(tick, "Metronome body and tempo scale")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("glb", type=Path)
    parser.add_argument("--previews", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    root = group("Oxford astrograph at Roça Sundy")
    m = materials()
    tube = group("Fixed two-section astrograph", (0, 0, PLATE_HEIGHT), root)
    tube.rotation_euler.y = TILT
    shell = group("Optical tube", parent=tube)
    tube_shell(shell, m)
    finish_group(shell, "Riveted steel, stop and objective")
    plate_end(tube, m)
    for x, rear in ((.78, True), (2.88, False)):
        packing_support(x, rear, root, m)
    pit = pier_and_drive(root, m, random.Random(1919))
    exposure_and_metronome(root, tube, m)
    args.glb.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(args.glb), export_format="GLB", export_yup=True,
                              export_animations=False, export_tangents=True)
    if args.previews:
        from previews import render
        render(scene, args.previews, pit)


if __name__ == "__main__":
    main()
