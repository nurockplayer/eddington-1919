"""Build the Northumberland Equatoreal from Airy's 1844 account, in metres."""

import argparse
from math import asin, atan2, cos, pi, radians, sin, tau
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

import bpy
from mathutils import Quaternion, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from finishes import Finishes
from geometry import block, beam, bolt, collar, combine, divisions, knurl, mesh, node, shaft, turned


LATITUDE = radians(52.2)
INCLINATION = LATITUDE - pi / 2
POLE = Vector((0, cos(LATITUDE), sin(LATITUDE)))
LOW = Vector((0, -2.12, 0.63))
PIVOT_HALF_SPAN = 3.49
CENTER = LOW + PIVOT_HALF_SPAN * POLE
HIGH = CENTER + PIVOT_HALF_SPAN * POLE
FRAME = 3.226
FOCUS_SEAT = -2.36
X = Vector((1, 0, 0))
Z = Vector((0, 0, 1))
BACK = -Z


def north_support(root, m):
    pieces = []
    for sign in (-1, 1):
        foot = Vector((sign * 2.06, 2.94, 0.43))
        shoulder = Vector((sign * 0.73, HIGH.y + 0.39, HIGH.z - 0.45))
        pieces.extend([
            block("Independent brick pier", root, (*foot.xy, 0.69), (0.90, 0.76, 1.38),
                  m.brick, 0.007, 1.05),
            block("Stone padstone", root, (*foot.xy, 1.418), (0.88, 0.75, 0.076),
                  m.stone, 0.004, 1.4),
            beam("North deal, set edge-on", root, foot, shoulder, 0.079, 0.280, m.timber),
            beam("Wrought-iron stay", root, foot + Vector((-sign * .31, .20, .90)),
                 shoulder + Vector((sign * .065, .045, -.10)), .024, .042, m.iron),
            beam("Head triangle side", root, shoulder, HIGH, .074, .148, m.iron),
            beam("Upper iron fishplate", root, shoulder.lerp(foot, .12), shoulder,
                 .101, .302, m.iron),
        ])
        for t in (.022, .049, .076, .103):
            point = shoulder.lerp(foot, t)
            for across in (-.034, .034):
                pieces.append(bolt(root, point + Vector((across, -.158, 0)), (0, -1, 0),
                                   .018, m.steel))
    pieces.extend([
        beam("Triangle cross-tie", root, (-.73, HIGH.y + .39, HIGH.z - .45),
             (.73, HIGH.y + .39, HIGH.z - .45), .067, .106, m.iron),
        collar("North bearing flange", root, HIGH + .06 * POLE, .162, .048, .080, m.iron, POLE),
        collar("Upper brass Y bearing", root, HIGH, .089, .048, .095, m.brass, POLE),
    ])
    combine(root, "North timber bearing and paired masonry piers", pieces)


def south_support(root, m):
    pieces = [
        block("South pier foot", root, (0, -2.27, .10), (1.18, .93, .20), m.stone, .009, 1.35),
        block("South dressed stone pier", root, (0, -2.31, .28), (.94, .72, .36), m.stone, .008, 1.3),
        block("Inclined bearing stone", root, LOW - .18 * POLE, (.70, .61, .28),
              m.stone, .006, 1.3, POLE),
        block("South adjusting plate", root, LOW - .065 * POLE, (.502, .502, .034),
              m.iron, .002, .42, POLE),
        collar("Lower brass bearing", root, LOW, .126, .048, .105, m.brass, POLE),
    ]
    for x in (-.205, .205):
        for t in (-.205, .205):
            across = Vector((0, POLE.z, -POLE.y))
            pieces.append(bolt(root, LOW - .038 * POLE + Vector((x, 0, 0)) + t * across,
                               POLE, .019, m.steel))
    combine(root, "South inclined stone pier and bearing", pieces)


def polar_frame(polar, m):
    pieces = []
    for sign in (-1, 1):
        outline = [(sign * 1.067, 0), (sign * .431, -.534), (sign * .431, .534)]
        bottom = [Vector((*p, -FRAME)) for p in outline]
        top = [Vector((*p, FRAME)) for p in outline]
        for a, b in zip(bottom, top):
            pieces.append(shaft("Tapered Norway fir pole", polar, a, b, .0698,
                                m.timber, 16, .66, .012))
        for i, j in ((0, 1), (0, 2), (1, 2)):
            a, b, c, d = bottom[i], bottom[j], top[i], top[j]
            if i == 0:
                middle = a.lerp(d, .5)
                pieces.extend([
                    beam("Three-inch fir thrust brace", polar, a.lerp(d, .025), middle,
                         .076, .076, m.timber),
                    beam("Three-inch fir thrust brace", polar, middle, a.lerp(d, .975),
                         .076, .076, m.timber),
                    beam("Crossed tension strap", polar, b, c, .038, .009, m.iron),
                    block("Brace and strap coupling", polar, middle, (.101, .095, .18), m.iron),
                ])
            else:
                # The inner faces leave the middle clear for the declination shaft.
                for start, end in ((a, d), (b, c)):
                    pieces.append(beam("Inner split tension strap", polar, start,
                                       start.lerp(end, .455), .038, .009, m.iron))
                    pieces.append(beam("Inner fir brace", polar, start.lerp(end, .545),
                                       end, .076, .076, m.timber))
        for ring_z in (-FRAME, FRAME):
            for i, a in enumerate(outline):
                b = outline[(i + 1) % len(outline)]
                at = Vector((*a, ring_z))
                pieces.extend([
                    beam("Hexagonal end polygon", polar, at, (*b, ring_z), .059, .105, m.iron),
                    beam("Radial arm of iron casting", polar, (0, 0, ring_z), at, .043, .136, m.iron),
                    collar("Pole socket", polar, at, .088, .056, .173, m.iron, segments=24),
                ])
                for s in (-1, 1):
                    pieces.append(bolt(polar, at + Vector((s * .080, 0, .055)), Z, .018, m.steel))
        for z in (-.155, .155):
            pieces.append(block("Declination saddle strap", polar, (sign * 1.067, 0, z),
                                (.178, .183, .065), m.iron))
        pieces.extend([
            block("Declination bearing casting", polar, (sign * 1.058, 0, 0),
                  (.154, .217, .253), m.iron),
            collar("Declination brass bearing cap", polar, (sign * 1.152, 0, 0),
                   .083, .037, .056, m.brass, sign * X),
        ])
        for y in (-.072, .072):
            for z in (-.084, .084):
                pieces.append(bolt(polar, (sign * 1.147, y, z), sign * X, .014, m.steel))
    for sign in (-1, 1):
        pieces.extend([
            collar("Polar end hub", polar, (0, 0, sign * FRAME), .177, 0, .195, m.iron),
            shaft("Polar journal", polar, (0, 0, sign * FRAME),
                  (0, 0, sign * 3.59), .0476, m.steel),
        ])
    combine(polar, "Two braced fir prisms and their iron end polygons", pieces)


def large_circle(parent, m, at, direction, radius, hour):
    at, direction = Vector(at), Vector(direction)
    depth = .036 if hour else .024
    ring_width = .108 if hour else .067
    inner = radius - ring_width
    face = at + direction * (depth / 2)
    pieces = [
        collar("Circle rim", parent, at, radius, inner, depth, m.brass, direction, 192),
        collar("Handled outer lip", parent, face, radius, radius - .008, .008,
               m.polished, direction, 192),
        collar("Silvered divided limb", parent, face, radius - .009, inner + .005, .003,
               m.silver, direction, 192),
        collar("Circle hub", parent, at, .114 if hour else .068, .048 if hour else .035,
               .076 if hour else .042, m.iron, direction),
    ]
    rotation = direction.to_track_quat("Z", "Y")
    for i in range(6 if hour else 4):
        angle = tau * i / (6 if hour else 4)
        radial = rotation @ Vector((cos(angle), sin(angle), 0))
        start = .105 if hour else .062
        pieces.append(beam("Thin circle spoke", parent, at + radial * start, at + radial * inner,
                           .031, .033, m.brass))
    if hour:
        pieces.append(knurl(parent, "Fine racked drive edge", at, radius + .002,
                            depth * .73, m.brass, direction, 288))
    count = 240 if hour else 360
    labels = {i: str(i // 10 if hour else min(i, 360 - i)) for i in range(0, count, 10)}
    pieces.append(divisions(parent, "Engraved and filled divisions", face + .00158 * direction,
                            direction, radius - .016, count, labels, m.cut,
                            .034 if hour else .021, .0019 if hour else .00115, .020 if hour else .010))
    combine(parent, "Equatoreal hour circle" if hour else "Declination circle", pieces)


def dec_cradle(dec, m):
    pieces = [shaft("Declination shaft", dec, (-1.205, 0, 0), (1.205, 0, 0), .0349, m.steel)]
    for s in (-1, 1):
        pieces.extend([
            beam("Trough cheek", dec, (s * .202, -.61, 0), (s * .202, .61, 0),
                 .049, .162, m.iron),
            beam("Cast transverse rib", dec, (s * .19, -.48, 0), (s * .92, 0, 0),
                 .031, .127, m.iron),
            beam("Cast transverse rib", dec, (s * .19, .48, 0), (s * .92, 0, 0),
                 .031, .127, m.iron),
        ])
        for y in (-.47, -.23, .23, .47):
            for z in (-.095, .095):
                pieces.append(bolt(dec, (s * .207, y, z), s * X, .014, m.steel))
    for y in (-.52, .52):
        pieces.append(collar("Trough cross collar", dec, (0, y, 0), .241, .205, .091,
                             m.iron, (0, -1, 0), 8, pi / 8))
    combine(dec, "Split four-foot iron declination cradle", pieces)


def tube_body(optic, m):
    sections = [(-2.36, .146, .060), (-1.36, .151, .035), (0, .17145, .019),
                (1.77, .166, .034), (3.39, .164, .093)]
    vertices = []
    for z, edge, cut in sections:
        b = edge - cut
        vertices.extend((x, y, z) for x, y in ((edge, b), (b, edge), (-b, edge), (-edge, b),
                      (-edge, -b), (-b, -edge), (b, -edge), (edge, -b)))
    faces, uvs = [], []
    for i, (start, end) in enumerate(zip(sections, sections[1:])):
        for j in range(8):
            k = (j + 1) % 8
            faces.append((8 * i + j, 8 * i + k, 8 * (i + 1) + k, 8 * (i + 1) + j))
            v0, v1 = (start[0] + 2.36) / 5.75, (end[0] + 2.36) / 5.75
            uvs.append(((j / 8, v0), ((j + 1) / 8, v0), ((j + 1) / 8, v1), (j / 8, v1)))
    mesh("Four plank wooden tube with chamfered ends", vertices, faces, uvs, m.tube, optic)
    rods = []
    for x, y in ((.122, .102), (-.122, .102), (.122, -.102)):
        rods.append(shaft("Remote objective adjuster", optic, (x, y, -2.38), (x, y, 3.40),
                          .006, m.steel, 12))
    for z in (-1.98, -.76, .84, 2.47):
        rods.append(collar("Adjustment rod keep", optic, (0, 0, z), .216, .197, .020,
                           m.iron, segments=8, phase=pi / 8))
    combine(optic, "Objective control rods and keeps", rods)


def lens(parent, name, at, radius, material, thickness):
    return turned(name, parent, at, [(0, -thickness), (radius * .62, -.69 * thickness),
                                    (radius, -.38 * thickness), (radius, 0),
                                    (radius * .69, .40 * thickness), (0, .57 * thickness)],
                  material, segments=96)


def objective(optic, m):
    pieces = [
        collar("Octagonal brass nose ring", optic, (0, 0, 3.38), .189, .151, .076,
               m.brass, segments=8, phase=pi / 8),
        collar("Adjustable objective cell", optic, (0, 0, 3.445), .173, .1475, .066, m.brass),
        collar("Crown retainer", optic, (0, 0, 3.484), .166, .1475, .021, m.steel),
        collar("Slip-on dew cap", optic, (0, 0, 3.616), .182, .174, .281, m.iron, segments=96),
        collar("Rolled dew-cap mouth", optic, (0, 0, 3.755), .184, .173, .011, m.iron, segments=96),
        lens(optic, "Crown glass, 295 mm clear", (0, 0, 3.474), .1475, m.glass, .017),
        lens(optic, "Flint glass", (0, 0, 3.438), .1475, m.glass, .015),
    ]
    for i in range(3):
        a = pi / 2 + tau * i / 3
        x, y = .177 * cos(a), .177 * sin(a)
        pieces.extend([
            block("Objective cell cock", optic, (x, y, 3.399), (.034, .033, .055), m.brass),
            bolt(optic, (x, y, 3.431), Z, .012, m.steel),
        ])
    combine(optic, "Cauchoix doublet, cell and dew cap", pieces)


def finder(optic, m):
    x, y = -.247, .133
    pieces = [
        collar("Finder barrel", optic, (x, y, -1.98), .045, .037, .711, m.iron),
        collar("Finder objective mounting", optic, (x, y, -1.624), .048, .035, .048, m.brass),
        lens(optic, "Finder object glass", (x, y, -1.609), .0349, m.glass, .006),
        collar("Finder drawtube", optic, (x, y, -2.367), .035, .022, .118, m.brass),
        collar("Finder eye cup", optic, (x, y, -2.435), .031, .017, .031, m.iron),
    ]
    for z in (-2.234, -1.747):
        pieces.extend([
            beam("Finder saddle", optic, (-.128, .082, z), (x, y, z), .041, .029, m.iron),
            collar("Finder support ring", optic, (x, y, z), .053, .043, .028, m.brass),
        ])
    combine(optic, "Finder and two adjustable saddles", pieces)


def readout(parent, m, at, hour):
    at = Vector(at)
    radius = .071
    face = at + .016 * BACK
    pieces = [
        collar("Reader body", parent, at, radius, 0, .033, m.brass, BACK),
        collar("Reader rim burnished by fingers", parent, face, radius, radius - .004,
               .006, m.polished, BACK),
        collar("Silvered reader scale", parent, face + .002 * BACK,
               radius - .004, .015, .002, m.silver, BACK),
    ]
    labels = ({i: str(i // 5) for i in range(0, 120, 15)} if hour else
              {0: "0", 10: "+10", 20: "+20", 30: "+30", 40: "40",
               50: "−30", 60: "−20", 70: "−10"})
    pieces.append(divisions(parent, "Dark filled cuts", face + .0031 * BACK, BACK,
                            radius - .007, 120 if hour else 80, labels, m.cut, .011, .00075, .0105))
    pieces.extend([
        collar("Index hub", parent, face + .005 * BACK, .018, 0, .012, m.polished, BACK),
        beam("Reader index", parent, face + .008 * BACK,
             face + Vector((-.015, .047, -.008)), .0035, .0022, m.steel, .0004),
    ])
    return pieces


def eye_end(optic, focus, m):
    pieces = [
        collar("Brass breech ring", optic, (0, 0, -2.330), .161, .059, .078,
               m.brass, segments=8, phase=pi / 8),
        collar("Fixed drawtube guide", optic, (0, 0, -2.385), .078, .052, .081, m.brass),
        collar("Wire micrometer position circle", optic, (0, 0, -2.432), .087, .047, .012, m.brass),
        divisions(optic, "Position circle divisions", (0, 0, -2.4382), BACK, .083, 180,
                  {0: "0", 45: "90", 90: "180", 135: "270"}, m.cut, .011, .0006, .008),
    ]
    for a in (pi / 4, 3 * pi / 4, 5 * pi / 4, 7 * pi / 4):
        pieces.append(bolt(optic, (.122 * cos(a), .122 * sin(a), -2.372), BACK, .012, m.steel))
    for x, y, hour in ((-.134, -.115, True), (.133, .117, False)):
        center = Vector((x, y, -2.397))
        pieces.append(beam("Reader brass mounting bridge", optic,
                           (x * .47, y * .44, -2.347), center, .031, .024, m.brass))
        pieces.extend(readout(optic, m, center, hour))
    for x, y, z in ((.205, .026, -2.308), (-.211, -.061, -2.383), (.086, -.133, -2.442)):
        origin = Vector((x, y, z))
        axis = X if x > 0 else -X
        pieces.extend([
            shaft("Slow-motion spindle", optic, (x * .45, y, z), origin, .011, m.steel),
            collar("Slow-motion brass handwheel", optic, origin, .027, 0, .019, m.brass, axis),
            knurl(optic, "Touch-polished handwheel milling", origin, .028, .016, m.polished, axis, 64),
            collar("Retaining screw", optic, origin + .011 * axis, .009, 0, .006, m.steel, axis),
        ])
    combine(optic, "Breech, divided readers and slow-motion controls", pieces)
    pieces = [
        collar("Rack focus drawtube", focus, (0, 0, -.085), .049, .035, .169, m.brass),
        collar("Ocular retaining body", focus, (0, 0, -.167), .058, .031, .043, m.iron),
        collar("Eyepiece threaded grip", focus, (0, 0, -.191), .055, .022, .028, m.brass),
        knurl(focus, "Burnished ocular grip", (0, 0, -.194), .056, .019, m.polished, teeth=96),
        collar("Blackened ocular cup", focus, (0, 0, -.218), .046, .021, .026, m.iron),
        lens(focus, "Eye lens", (0, 0, -.224), .0205, m.glass, .005),
    ]
    combine(focus, "Sliding drawtube and ocular", pieces)


def make_instrument(materials):
    bpy.context.scene.unit_settings.system = "METRIC"
    root = node("Northumberland equatorial")
    polar = node("polar_axis", root, CENTER, (INCLINATION, 0, 0))
    dec = node("dec_axis", polar)
    optic = node("Optical axis", dec, rotation=(pi / 2, 0, 0))
    focus = node("eyepiece_focus", optic, (0, 0, FOCUS_SEAT))
    north_support(root, materials)
    south_support(root, materials)
    polar_frame(polar, materials)
    large_circle(polar, materials, (0, 0, -3.365), Z, .8255, hour=True)
    dec_cradle(dec, materials)
    large_circle(dec, materials, (-.922, 0, 0), -X, .359, hour=False)
    tube_body(optic, materials)
    objective(optic, materials)
    finder(optic, materials)
    eye_end(optic, focus, materials)
    return polar, dec, optic


def point_at_hyades(polar, dec, optic):
    altitude, azimuth = radians(54.5), radians(174.4)
    target = Vector((cos(altitude) * sin(azimuth), cos(altitude) * cos(azimuth), sin(altitude)))
    tilt = Quaternion(X, INCLINATION)
    polar_space = tilt.inverted() @ target
    polar.rotation_mode = "QUATERNION"
    polar.rotation_quaternion = tilt @ Quaternion(Z, atan2(polar_space.x, -polar_space.y))
    dec.rotation_euler.x = -asin(polar_space.z)
    bpy.context.view_layer.update()
    pointing = optic.matrix_world.to_3x3() @ Z
    assert (pointing - target).length < 1e-5, "Hyades pose differs from the target vector"
    print(f"Hyades pose: {altitude * 180 / pi:.1f}° alt, {azimuth * 180 / pi:.1f}° az", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--previews", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    if args.output is None and args.previews is None:
        parser.error("provide --output or --previews")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with TemporaryDirectory(prefix="northumberland-") as scratch:
        polar, dec, optic = make_instrument(Finishes(Path(scratch)))
        if args.output is not None:
            bpy.ops.export_scene.gltf(filepath=str(args.output), export_format="GLB",
                                      export_cameras=False, export_lights=False,
                                      export_animations=False, export_tangents=True)
        if args.previews is not None:
            from preview import render_previews
            render_previews(args.previews, optic, lambda: point_at_hyades(polar, dec, optic))


if __name__ == "__main__":
    main()
