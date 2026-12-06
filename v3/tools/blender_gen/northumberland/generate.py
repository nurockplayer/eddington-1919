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

from finishes import BREECH_SCREWS, Finishes
from geometry import (block, beam, bolt, collar, combine, divisions, knurl, mesh, node,
                      shaft, slotted_screw, turned)


LATITUDE = radians(52.2)
INCLINATION = LATITUDE - pi / 2
POLE = Vector((0, cos(LATITUDE), sin(LATITUDE)))
LOW = Vector((0, -2.12, 0.63))
PIVOT_HALF_SPAN = 3.49
CENTER = LOW + PIVOT_HALF_SPAN * POLE
HIGH = CENTER + PIVOT_HALF_SPAN * POLE
FRAME = 3.226
FOCUS_SEAT = -2.36
HOUR_CENTER = Vector((0, 0, -3.365))
X = Vector((1, 0, 0))
Z = Vector((0, 0, 1))
BACK = -Z
HOUR_FONT = HERE.parents[3] / "assets/fonts/NotoSerifTC-Game.otf"


def brick_pier(root, m, base, width, depth, height, courses):
    vertices, faces, uvs = [], [], []
    joint, return_depth = .007, .105
    course = height / courses
    for row in range(courses):
        for axis, length, cross in ((0, width, depth), (1, depth, width)):
            # The headers alternate which face owns the corner; both faces share the same bed.
            full = (row + axis) % 2 == 0
            start = -length / 2 + (0 if full else return_depth + joint / 2)
            end = -start
            count = round((end - start) / .22)
            step = (end - start) / count
            for side in (-1, 1):
                for i in range(count):
                    lo = start + i * step + (0 if full and i == 0 else joint / 2)
                    hi = start + (i + 1) * step - (0 if full and i == count - 1 else joint / 2)
                    along = (lo + hi) / 2
                    middle = side * (cross - return_depth) / 2
                    xy = (along, middle) if axis == 0 else (middle, along)
                    w, d = (hi - lo, return_depth) if axis == 0 else (return_depth, hi - lo)
                    z = base[2] + (row + .5) * course
                    lower, upper = z - (course - joint) / 2, z + (course - joint) / 2
                    first = len(vertices)
                    vertices.extend((base[0] + xy[0] + dx * w, base[1] + xy[1] + dy * d, h)
                                    for h in (lower, upper)
                                    for dx, dy in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)))
                    tile = (row + 2 * i + axis + side) % 3
                    u0, u1 = (tile + .018) / 3, (tile + .982) / 3
                    # UV rows select the same scanned faces at progressively darker grime levels.
                    floor_grime = max(0, 1 - (z - base[2]) / (height * .48))
                    cap_grime = max(0, 1 - (base[2] + height - z) / (height * .23))
                    band = round(7 * max(floor_grime, .7 * cap_grime))
                    v0, v1 = (band + .025) / 8, (band + .975) / 8
                    for face in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
                                 (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
                        faces.append(tuple(first + index for index in face))
                        uvs.append(((u0, v0), (u1, v0), (u1, v1), (u0, v1)))
    return [
        mesh("Pale bricks with bonded corners", vertices, faces, uvs, m.brick, root),
        block("Recessed bedding mortar", root, (*base[:2], base[2] + height / 2),
              (width - .006, depth - .006, height), m.mortar, 0),
    ]


def north_support(root, m):
    pieces = []
    for sign in (-1, 1):
        # The eastern deal lands inside the Act 1 octagon with the tube on the slit.
        foot = Vector((-2.06, 2.94, 0.43) if sign < 0 else (1.26, 2.38, 0.43))
        shoulder = Vector((sign * 0.73, HIGH.y + 0.39, HIGH.z - 0.45))
        pieces.extend(brick_pier(root, m, (*foot.xy, 0), .90, .76, 1.38, 19))
        pieces.extend([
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
    pieces = brick_pier(root, m, (0, -2.27, 0), 1.18, .93, .20, 3)
    pieces.extend(brick_pier(root, m, (0, -2.31, .10), .94, .72, .36, 5))
    pieces.extend([
        block("Inclined bearing stone", root, LOW - .18 * POLE, (.70, .61, .28),
              m.stone, .006, 1.3, POLE),
        block("South adjusting plate", root, LOW - .065 * POLE, (.502, .502, .034),
              m.iron, .002, .42, POLE),
        collar("Lower brass bearing", root, LOW, .126, .048, .105, m.brass, POLE),
    ])
    for x in (-.205, .205):
        for t in (-.205, .205):
            across = Vector((0, POLE.z, -POLE.y))
            pieces.append(bolt(root, LOW - .038 * POLE + Vector((x, 0, 0)) + t * across,
                               POLE, .019, m.steel))
    combine(root, "South inclined stone pier and bearing", pieces)
    bracket = node("Hour index mount", root, CENTER + HOUR_CENTER.z * POLE,
                   (INCLINATION, 0, 0))
    tip = Vector((0, .8095, .01965))
    combine(bracket, "Bracket on the south bearing stone", [
        beam("Index bracket on the stone", bracket, (0, .13, -.18), (0, .86, -.18),
             .026, .025, m.iron),
        beam("Index bracket outside the rim", bracket, (0, .86, -.18), (0, .86, .021),
             .018, .020, m.iron),
        beam("Index seat", bracket, (0, .86, .021), (0, .834, .021), .018, .011, m.brass),
    ])
    pointer = mesh("Hour index", [(0, 0, 0), (.009, .028, 0), (-.009, .028, 0)],
                   [(0, 1, 2)], [((.5, 0), (1, 1), (0, 1))], m.steel, bracket)
    pointer.location = tip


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


def hour_circle(parent, m):
    radius, depth, inner = .8255, .036, .7175
    at = Vector((0, 0, 0))
    parent = node("Hour circle", parent, HOUR_CENTER)
    face = Z * (depth / 2)
    pieces = [
        collar("Equatoreal brass rim", parent, at, radius, inner, depth, m.brass, segments=192),
        collar("Handled outer lip", parent, face, radius, radius - .008, .008,
               m.polished, segments=192),
        collar("Lacquered brass hour limb", parent, face, radius - .009, inner + .005, .003,
               m.brass, segments=192),
        collar("Circle hub", parent, at, .114, .048, .076, m.iron),
    ]
    for i in range(6):
        angle = tau * i / 6
        radial = Vector((cos(angle), sin(angle), 0))
        pieces.append(beam("Thin circle spoke", parent, at + radial * .105, at + radial * inner,
                           .031, .033, m.brass))
    pieces.append(knurl(parent, "Fine racked drive edge", at, radius + .002,
                        depth * .73, m.brass, Z, 288))
    labels = {i: str((-i // 10) % 24) for i in range(0, 240, 10)}
    divisions(parent, "Hour divisions", face + .00158 * Z,
              Z, radius - .016, 240, labels, m.cut, .034, .0024, .028, font=HOUR_FONT)
    combine(parent, "Equatoreal hour circle", pieces)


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
    vertices, perimeter_u = [], []
    for z, edge, cut in sections:
        b = edge - cut
        corners = [Vector(p) for p in ((edge, b), (b, edge), (-b, edge), (-edge, b),
                   (-edge, -b), (-b, -edge), (b, -edge), (edge, -b))]
        perimeter_u = []
        for j, point in enumerate(corners):
            # The four plank seams follow one shoulder of each continuous chamfer.
            if j % 2 == 0:
                before = corners[j - 1] - point
                after = corners[(j + 1) % 8] - point
                vertices.extend((*p, z) for p in (point + before.normalized() * .0009,
                                                  point - point.normalized() * .00065,
                                                  point + after.normalized() * .0009))
                perimeter_u.extend(((j - .02) / 8, j / 8, (j + .02) / 8))
            else:
                vertices.append((*point, z))
                perimeter_u.append(j / 8)
    faces, uvs = [], []
    stride = len(perimeter_u)
    for i, (start, end) in enumerate(zip(sections, sections[1:])):
        for j in range(stride):
            k = (j + 1) % stride
            faces.append((stride * i + j, stride * i + k,
                          stride * (i + 1) + k, stride * (i + 1) + j))
            v0, v1 = ((section[0] + 2.36) / 5.75 + .14 for section in (start, end))
            u0, u1 = perimeter_u[j], perimeter_u[k] + int(k == 0)
            uvs.append(((u0, v0), (u1, v0), (u1, v1), (u0, v1)))
    mesh("Four plank wooden tube with chamfered ends", vertices, faces, uvs, m.tube, optic)
    rods = []
    for x, y in ((.122, .102), (-.122, .102), (.122, -.102)):
        rods.append(shaft("Remote objective adjuster", optic, (x, y, -2.38), (x, y, 3.40),
                          .006, m.steel, 12))
    for z in (-1.98, -.76, .84, 2.47):
        rods.append(collar("Adjustment rod keep", optic, (0, 0, z), .216, .197, .020,
                           m.brass, segments=8, phase=pi / 8))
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


def declination_arc(parent, m):
    center = Vector((.215, -.012, -2.404))
    phase, sweep = pi / 4, pi / 2
    radius = .157
    edge = [(radius - .039, -.005), (radius, -.005), (radius, .005),
            (radius - .039, .005), (radius - .039, -.005)]
    limb = [(r, z) for r, z in ((radius - .036, .005), (radius - .003, .005),
                                (radius - .003, .0065), (radius - .036, .0065),
                                (radius - .036, .005))]
    graduation_radius = radius - .007
    index_tip = center + Vector((0, -graduation_radius, -.00662))
    scale = node("Declination scale", parent, center)
    base = Vector((0, 0, 0))
    bound = turned("Bound brass declination sector", scale, base, edge, m.brass, BACK,
                   segments=48, phase=phase, sweep=sweep)
    silver = turned("Silvered declination limb", scale, base, limb, m.silver, BACK,
                    segments=48, phase=phase, sweep=sweep)
    for loop in silver.data.loops:
        vertex = silver.data.vertices[loop.vertex_index].co
        silver.data.uv_layers.active.data[loop.index].uv = (
            (atan2(vertex.y, vertex.x) - phase) / sweep,
            (vertex.xy.length - (radius - .036)) / .033 * .98 + .01)
    labels = {i: f"{i - 45:+d}" if i != 45 else "0" for i in range(5, 86, 10)}
    divisions(scale, "Declination divisions", .00657 * BACK, BACK,
              graduation_radius, 91, labels, m.cut, .011, .00078, .0105,
              phase=3 * pi / 4, step=radians(1), flip_text=True)
    combine(scale, "Bound silvered declination limb", [bound, silver])
    pointer = mesh("Declination index", [(0, 0, 0), (.004, -.018, 0), (-.004, -.018, 0)],
                   [(0, 1, 2)], [((.5, 0), (0, 1), (1, 1))], m.steel, parent)
    pointer.location = index_tip
    return [
        beam("Declination rod alongside the tube", parent, (.160, .055, -1.04),
             (.188, .086, -2.370), .014, .018, m.brass),
        beam("Bar carrying the divided declination arc", parent, (.187, .085, -2.365),
             center + Vector((0, .144, .008)), .022, .011, m.brass),
        beam("Index bridge fixed to the breech", parent, (.073, -.116, -2.356),
             index_tip + Vector((.008, -.023, .006)), .012, .014, m.brass),
    ]


def breech_ring(optic, m):
    ring = collar("Brass breech plate", optic, (0, 0, -2.330), .161, .059, .078,
                  m.brass, segments=96, phase=pi / 8)
    dents = ((9, 1.8, .0016), (36, 3.2, .0021), (67, 1.35, .0011))
    for vertex in ring.data.vertices:
        i = vertex.index % 96
        # Keep the octagonal outline and cut three shallow, differently sized edge dents.
        side = (i % 12) * tau / 96 - pi / 8
        facet = cos(pi / 8) / cos(side)
        inset = sum(depth * max(0, 1 - abs(i - center) / span) ** 2
                    for center, span, depth in dents)
        r = vertex.co.xy.length
        if r > .14:
            wear = max(0, 1 - (vertex.co.z + .039) / .018)
            vertex.co.xy *= facet - inset * wear / r
    ring.data.materials.append(m.breech)
    for face in ring.data.polygons[:96]:
        face.material_index = 1
        for vertex_index, loop in zip(face.vertices, face.loop_indices):
            x, y = ring.data.vertices[vertex_index].co.xy
            ring.data.uv_layers.active.data[loop].uv = (x / .322 + .5, y / .322 + .5)
    ring.data.update()
    return ring


def eye_end(optic, focus, m):
    pieces = [
        breech_ring(optic, m),
        collar("Fixed drawtube guide", optic, (0, 0, -2.385), .078, .052, .081, m.brass),
        collar("Tarnished drawtube seat", optic, (0, 0, -2.439), .060, .049, .006,
               m.tarnished),
        collar("Wire micrometer position circle", optic, (0, 0, -2.432), .087, .047, .012, m.brass),
        divisions(optic, "Position circle divisions", (0, 0, -2.4382), BACK, .083, 180,
                  {0: "0", 45: "90", 90: "180", 135: "270"}, m.cut, .011, .0006, .008,
                  text_up=(0, -1)),
    ]
    for x, y in BREECH_SCREWS:
        pieces.append(slotted_screw(optic, (x, y, -2.371), BACK, .0085, m.steel))
    pieces.extend(declination_arc(optic, m))
    for x, y, z in ((.205, .026, -2.308), (-.211, -.061, -2.383), (.086, -.133, -2.442)):
        origin = Vector((x, y, z))
        axis = X if x > 0 else -X
        pieces.extend([
            shaft("Slow-motion spindle", optic, (x * .45, y, z), origin, .011, m.steel),
            collar("Slow-motion brass handwheel", optic, origin, .027, 0, .019, m.brass, axis),
            knurl(optic, "Touch-polished handwheel milling", origin, .028, .016,
                  m.polished, axis, 176, groove=.00023, root_material=m.tarnished),
            slotted_screw(optic, origin + .011 * axis, axis, .007, m.steel),
        ])
    combine(optic, "Breech, declination arc and slow-motion controls", pieces)
    pieces = [
        collar("Rack focus drawtube", focus, (0, 0, -.085), .049, .035, .169, m.brass),
        collar("Brass ocular shoulder", focus, (0, 0, -.167), .041, .024, .043, m.brass),
        collar("Eyepiece threaded grip", focus, (0, 0, -.191), .045, .022, .028, m.brass),
        knurl(focus, "Burnished ocular grip", (0, 0, -.194), .046, .019, m.polished,
              teeth=288, groove=.00022, root_material=m.tarnished),
        collar("Rounded brass rim below the cup", focus, (0, 0, -.208), .033, .024, .012, m.brass),
        turned("Shallow blackened eye cup", focus, (0, 0, -.221),
               [(.012, -.010), (.022, -.010), (.023, -.004), (.027, .008),
                (.025, .010), (.022, .009), (.010, .001), (.010, -.010), (.012, -.010)],
               m.blackened, BACK),
        lens(focus, "20 mm eye lens", (0, 0, -.220), .010, m.eye_glass, .002),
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
    hour_circle(polar, materials)
    dec_cradle(dec, materials)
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
    bpy.data.objects["Declination scale"].rotation_euler.z = dec.rotation_euler.x
    bpy.context.view_layer.update()
    pointing = optic.matrix_world.to_3x3() @ Z
    assert (pointing - target).length < 1e-5, "Hyades pose differs from the target vector"
    print(f"Hyades pose: {altitude * 180 / pi:.1f}° alt, {azimuth * 180 / pi:.1f}° az", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--previews", type=Path)
    parser.add_argument("--hyades-eye-check", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    if args.output is None and args.previews is None and args.hyades_eye_check is None:
        parser.error("provide --output, --previews or --hyades-eye-check")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with TemporaryDirectory(prefix="northumberland-") as scratch:
        polar, dec, optic = make_instrument(Finishes(Path(scratch)))
        if args.output is not None:
            bpy.ops.export_scene.gltf(filepath=str(args.output), export_format="GLB",
                                      export_cameras=False, export_lights=False,
                                      export_animations=False, export_tangents=True)
        if args.previews is not None or args.hyades_eye_check is not None:
            from preview import render_previews
            bpy.context.view_layer.update()
            render_previews(args.hyades_eye_check or args.previews, optic,
                            polar.matrix_world @ HOUR_CENTER,
                            lambda: point_at_hyades(polar, dec, optic),
                            only_hyades_eye=args.hyades_eye_check is not None)


if __name__ == "__main__":
    main()
