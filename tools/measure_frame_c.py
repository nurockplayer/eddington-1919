#!/usr/bin/env python3
"""Measure frame C acceptance rows from a native capture attempt (Pillow)."""

import argparse
import json
import math
import re
from itertools import groupby
from pathlib import Path
from statistics import mean, pstdev

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageStat

SIZE = (1920, 1080)
FIELD_STOP_RADIUS = 0.35 * SIZE[1]
PLATE_RADIUS = 21
CAPTION_BANDS = ((680, 986, 1240, 1022), (680, 1027, 1240, 1074))
FIXTURE = Path(__file__).resolve().parents[1] / "slice3d/assets/plates/principe_oxford.json"


def load(path):
    with Image.open(path) as image:
        if image.size != SIZE:
            raise ValueError(f"{path.name} is {image.size}, expected {SIZE}")
        return image.convert("RGB")


def circle_mask(center, radius):
    x, y = center
    mask = Image.new("L", SIZE)
    ImageDraw.Draw(mask).ellipse((x - radius, y - radius, x + radius, y + radius), fill=255)
    return mask


def aperture(image):
    pixels = image.load()
    mx, my = SIZE[0] // 2, SIZE[1] // 2
    # Offset the chords so the reticle and central star do not define the boundary.
    def pale(x, y):
        red, green, blue = pixels[x, y]
        return abs(red - blue) < 12 and green >= 115

    def extent(test, start, limit):
        def end(step):
            for i in range(start, limit - 3 if step > 0 else 2, step):
                if not any(test(i + step * d) for d in range(3)):
                    return i - step
            raise ValueError("the optical field has no visible boundary")
        return end(-1), end(1)

    left, right = extent(lambda x: pale(x, my + 32), mx, SIZE[0])
    top, bottom = extent(lambda y: pale(mx + 32, y), my + 32, SIZE[1])
    center = ((left + right) * 0.5, (top + bottom) * 0.5)
    rx = math.hypot((right - left) * 0.5, my + 32 - center[1])
    ry = math.hypot((bottom - top) * 0.5, mx + 32 - center[0])
    radius = (rx + ry) * 0.5
    # Find the external lip by its drop in mean luminance around the circumference.
    gray = image.convert("L").load()
    profile = {
        r: mean(gray[round(center[0] + r * math.cos(a)), round(center[1] + r * math.sin(a))]
                for a in (i * math.tau / 96 for i in range(96)))
        for r in range(round(radius) + 12, min(round(radius * 1.43), round(center[1]) - 1))
    }
    outer = max((r for r in profile if r + 4 in profile), key=lambda r: profile[r] - profile[r + 4])
    return center, radius, outer + 2, abs(rx - ry)


def surround_stats(image, outside):
    w, h = SIZE
    pixels = image.convert("L").tobytes()
    mask = outside.tobytes()
    n = total = lap_total = lap_squared = 0
    for i in range(w + 1, w * (h - 1) - 1):
        if i % w in (0, w - 1) or not (mask[i] and mask[i - w] and mask[i + w]
                                       and mask[i - 1] and mask[i + 1]):
            continue
        value = pixels[i]
        lap = 4 * value - pixels[i - 1] - pixels[i + 1] - pixels[i - w] - pixels[i + w]
        n += 1
        total += value
        lap_total += lap
        lap_squared += lap * lap
    return total / n, lap_squared / n - (lap_total / n) ** 2


def glass_and_wire(image, center, radius):
    gray = image.convert("L")
    x, y = map(round, center)
    half = round(radius * 0.70)
    flanks = ((x - half, x - 36), (x + 36, x + half))
    rows = {
        j: [gray.crop((left, j, right, j + 1)) for left, right in flanks]
        for j in range(y - 29, y + 30)
    }
    profiles = {j: tuple(ImageStat.Stat(strip).mean[0] for strip in strips)
                for j, strips in rows.items()}
    baselines = [mean(side) for side in zip(*profiles.values())]
    wire_rows = [j for j, pair in profiles.items()
                 if all(value < baseline - 30 for value, baseline in zip(pair, baselines))]
    wires = [tuple(j for _, j in run) for _, run in groupby(
        enumerate(wire_rows), key=lambda row: row[1] - row[0])]
    # Recover the underlying glass for the existing star and texture measurements.
    clean = gray.copy()
    for wire in wires:
        top, bottom = wire[0] - 1, wire[-1] + 1
        above = gray.crop((0, top, SIZE[0], top + 1))
        below = gray.crop((0, bottom, SIZE[0], bottom + 1))
        for j in wire:
            clean.paste(Image.blend(above, below, (j - top) / (bottom - top)), (0, j))
    tones = [strip.getextrema() for j in wire_rows for strip in rows[j]]
    return clean, wires, min((lo for lo, _ in tones), default=0), max((hi for _, hi in tones), default=255)


def spot(gray, x, y):
    half = 31
    size = 2 * half + 1
    left, top = round(x) - half, round(y) - half
    stamp = gray.crop((left, top, left + size, top + size))
    points = [(i % size, i // size, value) for i, value in enumerate(stamp.tobytes())]
    field = mean(value for i, j, value in points if max(abs(i - half), abs(j - half)) == half)
    core = min(value for _, _, value in points)
    depth = field - core
    diameter = [2 * math.sqrt(sum(value <= field - fraction * depth for _, _, value in points)
                              / math.pi) for fraction in (0.10, 0.50, 0.90)]
    weights = [(j + top, field - value) for _, j, value in points if value < field - 0.3 * depth]
    centroid = sum(j * weight for j, weight in weights) / sum(weight for _, weight in weights)
    return core, diameter[1], (diameter[0] - diameter[2]) * 0.5, centroid


def star_points(center):
    data = json.loads(FIXTURE.read_text())
    points = data["eclipse_centroids_px"]
    x, y = points[data["star_a"]["index"]]
    return [(center[0] + (px - x) * FIELD_STOP_RADIUS / PLATE_RADIUS,
             center[1] + (py - y) * FIELD_STOP_RADIUS / PLATE_RADIUS)
            for px, py in points if math.hypot(px - x, py - y) < 0.88 * PLATE_RADIUS]


def texture(gray, center, radius, stars):
    x, y = center
    field = ImageStat.Stat(gray, circle_mask(center, radius * 0.97)).mean[0]
    smooth = gray.filter(ImageFilter.GaussianBlur(18)).load()
    slow = [smooth[round(x + 0.46 * radius * math.cos(a)), round(y + 0.46 * radius * math.sin(a))]
            for a in (i * math.tau / 32 for i in range(32))]
    # Stay on the glass side of the feathered field stop.
    rim_glass = gray.filter(ImageFilter.GaussianBlur(5)).load()
    rim = [rim_glass[round(x + 0.91 * radius * math.cos(a)), round(y + 0.91 * radius * math.sin(a))]
           for a in (i * math.tau / 32 for i in range(32))]
    # Keep the low-pass reference on clear glass beyond the magnified star.
    middle = smooth[round(x + 0.18 * radius), round(y)]
    falloff = 1.0 - mean(rim) / middle
    pixels = gray.load()
    sx, sy = round(x + 0.32 * radius), round(y + 0.20 * radius)
    grain = pstdev(pixels[i, j] - smooth[i, j]
                   for j in range(sy - 16, sy + 16) for i in range(sx - 16, sx + 16))
    residual = ImageChops.subtract(gray.filter(ImageFilter.GaussianBlur(6)), gray)
    dark = residual.point(lambda v: 255 if v >= 12 else 0)
    speck_area = circle_mask(center, radius * 0.87)
    for star in stars:
        speck_area = ImageChops.subtract(speck_area, circle_mask(star, 32))
    specks = ImageChops.multiply(dark, speck_area)
    bounds = speck_area.getbbox()
    left, top, right, _ = bounds
    points = {(left + i % (right - left), top + i // (right - left))
              for i, value in enumerate(specks.crop(bounds).tobytes()) if value}
    count = 0
    while points:
        pending = [points.pop()]
        size = 0
        while pending:
            i, j = pending.pop()
            size += 1
            for neighbor in ((i - 1, j), (i + 1, j), (i, j - 1), (i, j + 1)):
                if neighbor in points:
                    points.remove(neighbor)
                    pending.append(neighbor)
        count += 2 <= size <= 45
    return field, max(slow) - min(slow), grain, count, falloff


def ocular_rows(image, center, radius):
    pixels = image.load()

    def warm(rgb):
        red, _, blue = rgb
        return red >= 42 and red - blue >= 20

    def sample(origin, angle, r):
        return (round(origin[0] + r * math.cos(angle)), round(origin[1] + r * math.sin(angle)))

    def band(origin, angle):
        samples = ((r, pixels[sample(origin, angle, r)])
                   for r in range(round(0.95 * radius), round(1.40 * radius)))
        runs = (list(run) for is_warm, run in groupby(samples, key=lambda pair: warm(pair[1])) if is_warm)
        return max(runs, key=len, default=[])

    def lever_overlap(point):
        # Match the projected aligned arm and collar in focus_surround.gdshader.
        x, y = point
        if math.dist(point, (960, 540)) <= (0.393 + 0.023) * SIZE[1]:
            return False  # The collar is opaque here.
        dx, dy = 302, -132
        length = math.hypot(dx, dy)
        along = ((x - 268) * dx + (y - 935) * dy) / (length * length)
        along = min(max(along, 0), 1 + 32 / length)
        width = 31 * (0.44 - 0.12 * min(along, 1)) + 5
        return math.dist(point, (268 + along * dx, 935 + along * dy)) <= width

    def rim_edge(angle, start):
        last_warm = start
        for r in range(start + 1, round(1.40 * radius)):
            point = sample(outer, angle, r)
            if lever_overlap(point):
                continue
            if not warm(pixels[point]):
                return last_warm, r == last_warm + 1
            last_warm = r
        return last_warm, False

    x, y = center
    chords = [band(center, i * math.pi / 2) for i in range(4)]
    if any(not samples for samples in chords):
        return [("Concentricity", False, "an eye cup or rim edge is missing"),
                ("Brass highlight", False, "a complete brass rim is missing")]
    inner, outer = [
        (x + (right[edge][0] - left[edge][0]) / 2, y + (bottom[edge][0] - top[edge][0]) / 2)
        for edge in (0, -1) for right, bottom, left, top in [chords]
    ]
    offsets = [math.dist(inner, center), math.dist(outer, center), math.dist(inner, outer)]
    arcs = {i: band(outer, i * math.tau / 72) for i in range(72)}
    arcs = {i: points for i, points in arcs.items() if points}
    lit = {i: any(150 <= red <= 190 and 110 <= green <= 140 and 50 <= blue <= 75
                  for _, (red, green, blue) in points) for i, points in arcs.items()}
    peak = max((rgb for points in arcs.values() for _, rgb in points), key=lambda rgb: sum(rgb))
    lights = list(lit.values())
    runs = sum(on and not lights[i - 1] for i, on in enumerate(lights))
    inner_edges = [points[0][0] for points in arcs.values()]
    outer_edges = [rim_edge(i * math.tau / 72, points[0][0]) for i, points in arcs.items()]
    # Sample the exposed rim within the spoke where the arm hides the boundary.
    for i, (_, visible) in zip(arcs, outer_edges.copy()):
        if not visible:
            for offset in (-2, -1, 1, 2):
                angle = math.radians(5 * i + offset)
                points = band(outer, angle)
                if points:
                    outer_edges.append(rim_edge(angle, points[0][0]))
    inner_spread = max(inner_edges) - min(inner_edges)
    # A masked interval gives a lower bound on the edge, not a measured minimum.
    outer_spread = max(edge for edge, _ in outer_edges) - min(edge for edge, visible in outer_edges if visible)
    return [
        ("Concentricity", max(offsets) <= 0.03 * radius,
         f"field / cup / rim maximum centre offset {max(offsets):.1f} px ({max(offsets) / radius:.1%})"),
        ("Brass highlight", len(arcs) == 72 and runs == 1 and lit[36]
         and all(lo <= value <= hi for value, (lo, hi) in zip(peak, ((150, 190), (110, 140), (50, 75))))
         and max(inner_spread, outer_spread) <= 8,
         f"peak RGB {peak}, {runs} highlight arc(s), rim edge spreads {inner_spread}/{outer_spread} px"),
    ]


def before_cup(image):
    pixels = image.load()
    # Sample the tilted cup and collar to the left of the upright tube.
    rows = [y for y in range(360) if sum(
        pixels[x, y][0] >= 45 and pixels[x, y][0] - pixels[x, y][2] >= 25
        for x in range(790, 915)) >= 16]
    return ("Before-pull eye cup", bool(rows) and rows[0] > 0 and rows[-1] < 359,
            f"cup bounds y={rows[0]}–{rows[-1]} px" if rows else "no cup silhouette")


def lever_visibility(image):
    gray = image.convert("L")
    # At the left frame edge, sample across the projected thumb rest and its dark background.
    tip = ImageStat.Stat(gray.crop((254, 919, 280, 945))).mean[0]
    background = ImageStat.Stat(gray.crop((211, 890, 237, 916))).mean[0]
    return ("Blink lever", tip >= 27 and tip >= background + 12,
            f"thumb-rest luma {tip:.1f}, adjacent surround {background:.1f}")


def field_seam(image, center):
    x, y = center
    pixels = image.load()
    orange = 0
    for i in range(round(x) - 150, round(x) + 151):
        edge = y - math.sqrt(FIELD_STOP_RADIUS ** 2 - (i - x) ** 2)
        for j in range(round(edge) - 2, round(edge) + 3):
            red, green, blue = pixels[i, j]
            orange += red >= 45 and red - green >= 15 and red - blue >= 25
    return "Top field stop", orange == 0, f"{orange} orange pixels along the top seam"


def cup_finish(image, center):
    gray = image.convert("L").load()
    angles = [i * math.tau / 360 for i in range(360)]
    x, y = center

    def sample(radius, angle):
        return gray[round(x + radius * math.cos(angle)), round(y + radius * math.sin(angle))]

    wall = max(sample(r, a) for r in range(384, 407) for a in angles)
    highlight = [max(sample(r, a) for r in range(411, 424)) >= 48 for a in angles]
    fraction = mean(highlight)
    arcs = sum(lit and not highlight[i - 1] for i, lit in enumerate(highlight))
    # The caption is outside these chords. Compare the 90–10% widths of both edges.
    profile = [mean(sample(r, a) for a in angles) for r in range(468)]

    def edge_width(start, end):
        high, low = profile[start], profile[end]
        return sum(low + 0.1 * (high - low) < value < low + 0.9 * (high - low)
                   for value in profile[start:end])

    field_edge = edge_width(361, 380)
    cup_edge = edge_width(449, 467)
    return (wall <= 40 and 0.15 <= fraction <= 0.25 and arcs == 1 and highlight[203]
            and cup_edge > field_edge,
            f"wall {wall}, lamp arc {fraction:.1%} ({arcs} arc), edge widths {cup_edge}/{field_edge} px")


def lever_and_surround(image, center, thrown):
    gray = image.convert("L")
    pixels = gray.load()
    # Native-size projections of the model's head and arm at the two detents.
    x, y = (468 if thrown else 268), 935
    base = (570, 803)

    def half_diameter(angle):
        for r in range(1, 52):
            if pixels[round(x + r * math.cos(angle)), round(y + r * math.sin(angle))] <= 40:
                return r
        return 52

    diameters = [2 * min(half_diameter(a), half_diameter(a + math.pi))
                 for a in (i * math.pi / 8 for i in range(8))]
    aspect = max(diameters) / min(diameters)
    head = max(pixels[i, j] for i in range(x - 25, x + 26) for j in range(y - 25, y + 26)
               if math.hypot(i - x, j - y) <= 25)
    mid_x, mid_y = (x + base[0]) // 2, (y + base[1]) // 2
    arm = ImageStat.Stat(gray.crop((mid_x - 4, mid_y - 4, mid_x + 5, mid_y + 5))).mean[0]
    outside = ImageChops.invert(circle_mask(center, 467))
    lever = ImageDraw.Draw(outside)
    dx, dy = base[0] - x, base[1] - y
    extension = 32 / math.hypot(dx, dy)
    lever.line((x, y, base[0] + dx * extension, base[1] + dy * extension), fill=0, width=34)
    lever.ellipse((x - 31, y - 31, x + 31, y + 31), fill=0)
    # The Oxford instruction extends farther than the legacy caption sample.
    outside.paste(0, (0, CAPTION_BANDS[1][1], SIZE[0], CAPTION_BANDS[1][3]))
    peak = ImageChops.multiply(gray, outside).getextrema()[1]
    return pixels[x, y] > 40 and aspect <= 1.2 and 200 <= head <= 235 and 60 <= arm <= 110, peak, (
        f"head {aspect:.2f}:1, peak {head}, arm {arm:.1f}")


def frame_c_v15(image, center, thrown):
    gray = image.convert("L")
    x, y = (468 if thrown else 268), 935
    bx, by = 570, 803
    arm_length = math.hypot(bx - x, by - y)
    nx, ny = (by - y) / arm_length, (x - bx) / arm_length
    mx, my = (x + bx) / 2, (y + by) / 2
    upper = image.getpixel((round(mx + 7 * nx), round(my + 7 * ny)))
    upper_luma = gray.getpixel((round(mx + 7 * nx), round(my + 7 * ny)))
    lower_luma = gray.getpixel((round(mx - 7 * nx), round(my - 7 * ny)))
    ball = gray.crop((x - 33, y - 33, x + 34, y + 34))
    ball_mask = Image.new("L", ball.size)
    ImageDraw.Draw(ball_mask).ellipse((5, 5, 61, 61), fill=255)
    highlight = ImageChops.multiply(ball, ball_mask).point(lambda v: 255 if v >= 200 else 0)
    box = highlight.getbbox()
    glint = max(box[2] - box[0], box[3] - box[1]) if box else 0
    peak = ImageChops.multiply(ball, ball_mask).getextrema()[1]
    shadow = gray.getpixel((x + 4, y + 15))
    # The leftward chord avoids both the arm and the specular highlight.
    profile = [gray.getpixel((x - i, y)) for i in range(20, 37)]
    high, low = profile[0], profile[-1]
    edge = sum(low + 0.1 * (high - low) < v < low + 0.9 * (high - low) for v in profile)
    outside = ImageChops.invert(circle_mask(center, 475))
    mask = ImageDraw.Draw(outside)
    mask.line((x, y, bx, by), fill=0, width=42)
    mask.ellipse((x - 35, y - 35, x + 35, y + 35), fill=0)
    outside.paste(0, (0, 1027, SIZE[0], SIZE[1]))
    quarter = (0, SIZE[1] // 2, SIZE[0] // 2, 1027)
    surround = ImageChops.multiply(gray, outside).crop(quarter)
    hist = surround.histogram()
    shape = sum(hist[10:41])
    w, h = surround.size
    wide, tall = (0, 0, w - 1, h), (0, 0, w, h - 1)
    gx = ImageChops.difference(surround.crop(wide), surround.crop((1, 0, w, h)))
    gy = ImageChops.difference(surround.crop(tall), surround.crop((0, 1, w, h)))
    # Outline the mask separately, so its cuts cannot count as scene edges.
    interior = outside.crop(quarter).filter(ImageFilter.MinFilter(3))
    along_edge = (ImageChops.multiply(gx, interior.crop(wide)).transpose(Image.Transpose.TRANSPOSE),
                  ImageChops.multiply(gy, interior.crop(tall)))
    straight = max((len(list(run)) for im in along_edge for j in range(im.height) for bright, run in groupby(
        im.crop((0, j, im.width, j + 1)).tobytes(), key=lambda v: v >= 3) if bright), default=0)
    foot = gray.getpixel((round(bx + 17 * nx), round(by + 17 * ny)))
    return [
        ("Bench and machine surround", shape >= 10_000 and not any(hist[41:]) and straight < 64,
         f"{shape:,} px at luma 10–40, peak {surround.getextrema()[1]}, longest lit edge {straight} px"),
        ("Lever brass and arm", all(abs(a - b) <= 15 for a, b in zip(upper, (170, 119, 57)))
         and upper_luma - lower_luma >= 30,
         f"lit RGB {upper}, faces {upper_luma}/{lower_luma} luma"),
        ("Lever ball and foot", 200 <= peak <= 235 and 0 < glint <= 14 and 40 <= shadow <= 70
         and 6 <= edge <= 10 and 10 <= foot <= 40,
         f"peak {peak}, highlight {glint} px, shadow {shadow}, edge {edge} px, foot surround {foot}"),
    ]


def field_star_rows(center, frames):
    fixture = json.loads(FIXTURE.read_text())
    index = fixture["star_a"]["index"]
    axis_x, axis_y = fixture["star_a"]["radial_axis_xy"]
    for pose, gray, star_a, plate in frames:
        centroids = fixture[plate + "_centroids_px"]
        ax, ay = centroids[index]
        shift = star_a[3] - center[1]
        locations, profiles = [], []
        for i, (px, py) in enumerate(centroids):
            if i == index:
                continue
            dx = (px - ax) * FIELD_STOP_RADIUS / PLATE_RADIUS + shift * axis_x / axis_y
            dy = (py - ay) * FIELD_STOP_RADIUS / PLATE_RADIUS + shift
            radius = math.hypot(dx, dy)
            # The search covers the v15 displacement plus the profile's visible extent.
            if radius > FIELD_STOP_RADIUS + 50:
                continue
            x, y = center[0] + dx, center[1] + dy
            angle = math.atan2(dy, dx)
            samples = []
            # Compare to the same radius on either side to remove the stop's falloff.
            for j in range(round(y) - 48, round(y) + 49, 3):
                for k in range(round(x) - 48, round(x) + 49, 3):
                    r = math.dist(center, (k, j))
                    if r >= 0.982 * FIELD_STOP_RADIUS:
                        continue
                    flank = mean(gray.getpixel((round(center[0] + r * math.cos(t)),
                                                round(center[1] + r * math.sin(t))))
                                 for t in (angle - 0.18, angle + 0.18))
                    luma = gray.getpixel((k, j))
                    samples.append((k, j, luma, 1 - (luma / flank) ** 2))
            # Fit the visible part of the calibrated profile, including clipped stars.
            inner = (0.56 * FIELD_STOP_RADIUS) ** 2 * 0.00115
            edge = (0.56 * FIELD_STOP_RADIUS) ** 2 * 0.00492

            def score(cx, cy):
                fit = 0.0
                for k, j, _, contrast in samples:
                    d2 = (k - cx) ** 2 + (j - cy) ** 2
                    if d2 < edge:
                        t = max(0, (d2 - inner) / (edge - inner))
                        shape = 0.85 * (1 - t * t * (3 - 2 * t))
                        fit += shape * (2 * contrast - shape)
                return fit

            coarse = max((score(x + u, y + v), x + u, y + v)
                         for u in range(-32, 33, 4) for v in range(-32, 33, 4))
            strength, cx, cy = max((score(coarse[1] + u, coarse[2] + v), coarse[1] + u, coarse[2] + v)
                                   for u in range(-3, 4) for v in range(-3, 4))
            if strength < 1:
                if radius <= FIELD_STOP_RADIUS or (plate == "reference" and i == 7):
                    locations.append((False, f"star {i} missing at ({x:.1f}, {y:.1f})"))
                continue
            error = math.hypot(cx - x, cy - y)
            pulled_inside = radius > FIELD_STOP_RADIUS and math.dist(center, (cx, cy)) < FIELD_STOP_RADIUS
            locations.append((error <= 2 and not pulled_inside,
                              f"star {i} at ({cx:.1f}, {cy:.1f}), error {error:.2f} px"))
            if radius <= FIELD_STOP_RADIUS:
                core = [luma for k, j, luma, _ in samples if math.dist((k, j), (cx, cy)) <= 5]
                dark = sum(contrast >= 0.425 for k, j, _, contrast in samples
                           if math.dist((k, j), (cx, cy)) < math.sqrt(edge))
                width = 2 * math.sqrt(9 * dark / math.pi) / star_a[1]
                profiles.append((i, width, min(core) if core else None))
        yield (f"Secondary stars · {pose}",
               all(0 < width <= 0.60 and (core is None or core <= 90) for _, width, core in profiles),
               ", ".join(f"star {i}: diameter {width:.1%} of A, core "
                         f"{core if core is not None else 'behind stop'}" for i, width, core in profiles)
               or "no secondary core inside the stop")
        yield (f"Plate positions and field stop · {pose}", all(passed for passed, _ in locations),
               "; ".join(detail for _, detail in locations) or "no displaced star inside the stop")


def lever_to_ring(image, center, thrown):
    x, y = (468 if thrown else 268), 935
    length = math.hypot(570 - x, 803 - y)
    dx, dy = (570 - x) / length, (803 - y) / length
    gray = image.convert("L")
    # Just outside the collar's blend, the middle and lit side must still be brass.
    values = []
    for offset in (0, 4, 8):
        px, py = 570 + offset * dy, 803 - offset * dx
        while math.dist(center, (px, py)) < 471:
            px, py = px - dx, py - dy
        values.append(gray.getpixel((round(px), round(py))))
    return "Lever to ring", min(values) >= 55, f"arm luma at the collar {values}"


def drum_caption_row():
    path = FIXTURE.parents[2] / "scripts/caption.gd"
    hints = path.read_text().split("const SERIFS", 1)[0]
    control = {"en": "Turn the drum", "ja": "ドラムを回して", "zh": "轉動滾輪，", "ko": "드럼을 돌려"}
    midpoint = {"en": "halfway between the two fine lines.", "ja": "2本の細い線の真ん中に合わせる。",
                "zh": "移到兩條細線的正中間。", "ko": "두 가는 선의 정중앙으로 옮기세요."}
    passed = []
    for locale, prefix in control.items():
        captions = re.findall(r'"([^"]+)"', hints.split(f'"{locale}": [', 1)[1].split("]", 1)[0])
        if locale == "zh" and captions[4] != "轉動滾輪，把星A移到兩條細線的正中間。":
            continue
        if all(text.startswith(prefix) and text.endswith(midpoint[locale]) for text in (captions[4], captions[6])):
            passed.append(locale)
    return "Drum captions", len(passed) == 4, ", ".join(passed) or "drum instruction missing"


def measure(attempt):
    aligned = load(attempt / "eyepiece-star-a.png")
    before = load(attempt / "eyepiece-before-pull.png")
    off = load(attempt / "eyepiece-first-view.png")
    blink = load(attempt / "eyepiece-after-blink.png")
    two_px = load(attempt / "eyepiece-off-2px.png")
    center, radius, outer, roundness = aperture(aligned)
    diameter = 2 * radius / SIZE[1]
    outside = ImageChops.invert(circle_mask(center, outer))
    # Probe the same scene pixels in both poses. The CanvasLayer text is
    # measured separately and is outside the 3D focus effect.
    for box in CAPTION_BANDS:
        outside.paste(0, box)
    ring = ImageChops.subtract(circle_mask(center, outer - 3), circle_mask(center, radius + 3))
    red, _, blue = ImageStat.Stat(aligned, ring).mean
    light, detail = surround_stats(aligned, outside)
    old_light, old_detail = surround_stats(before, outside)
    light, detail = light / old_light, detail / old_detail
    glass, wires, low, high = glass_and_wire(aligned, center, radius)
    off_glass, off_wires, off_low, off_high = glass_and_wire(off, center, radius)
    blink_glass, blink_wires, blink_low, blink_high = glass_and_wire(blink, center, radius)
    two_px_glass, two_px_wires, _, _ = glass_and_wire(two_px, center, radius)
    positions = star_points(center)
    stars = [spot(glass, *point) for point in positions]
    x, y = positions[0]
    off_star = spot(off_glass, x, y + 14)
    blink_star = spot(blink_glass, x, y - 26)
    two_px_core, two_px_width, two_px_edge, two_px_y = spot(two_px_glass, x, y + 2)
    two_px_shift = two_px_y - stars[0][3]
    wire = mean(mean(band) for band in wires) if wires else center[1]
    on_offset = stars[0][3] - wire
    start_error = off_star[3] - stars[0][3]
    division = start_error / 8
    jump = stars[0][3] - blink_star[3]
    gap = wires[1][0] - wires[0][-1] - 1 if len(wires) == 2 else 0
    clearance = (gap - stars[0][1]) * 0.5
    clearances = (clearance + on_offset, clearance - on_offset)
    darkest, brightest = min(low, off_low, blink_low), max(high, off_high, blink_high)
    caption = aligned.convert("L").crop(CAPTION_BANDS[1]).getextrema()[1]
    field, slow, grain, specks, falloff = texture(glass, center, radius, positions)
    concentricity, brass = ocular_rows(aligned, center, radius)
    frame_c = [("first", off), ("aligned", aligned), ("after blink", blink)]
    cups = [(pose, *cup_finish(image, center)) for pose, image in frame_c]
    levers = [(pose, *lever_and_surround(image, center, pose == "after blink")) for pose, image in frame_c]
    return [
        ("Field / brass", 0.60 <= diameter <= 0.75 and red > blue + 25 and roundness <= 3,
         f"diameter {diameter:.1%}, R−B {red - blue:.1f}, radius mismatch {roundness:.1f} px"),
        ("Surround", light <= 0.35 and detail <= 0.30,
         f"luma {light:.1%}, Laplacian variance {detail:.1%} of before pull"),
        ("Star profiles", all(core <= 26 and 30 <= width <= 40 and 6 <= edge <= 9
                              for core, width, edge, _ in [*stars, off_star, blink_star]),
         "core / diameter / edge (px): " + ", ".join(
             f"{core} / {width:.2f} / {edge:.2f}" for core, width, edge, _ in [*stars, off_star, blink_star])),
        ("Alignment", abs(on_offset) <= 1 and 1.5 <= division <= 2 and 12 <= start_error <= 16 and 22 <= jump <= 30,
         f"on {on_offset:+.2f} px, one division {division:.2f} px, first-view error {start_error:.2f} px, "
         f"blink jump {jump:.2f} px"),
        ("Two-pixel probe", 1.5 <= two_px_shift <= 2.5 and two_px_wires == wires
         and two_px_core <= 26 and 30 <= two_px_width <= 40 and 6 <= two_px_edge <= 9,
         f"shift {two_px_shift:+.2f} px, core / diameter / edge "
         f"{two_px_core} / {two_px_width:.2f} / {two_px_edge:.2f}"),
        ("Texture", 185 <= field <= 205 and 3 <= slow <= 5 and grain >= 1
         and 1 <= specks <= 2 and 0.10 <= falloff <= 0.15,
         f"mean {field:.1f}, low-pass range {slow}, grain RMS {grain:.2f}, "
         f"specks {specks}, falloff {falloff:.1%}"),
        concentricity,
        ("Caption", caption >= 200, f"peak luma {caption}"),
        ("Paired reticle", len(wires) == 2 and off_wires == blink_wires == wires
         and all(1 <= len(band) <= 2 for band in wires) and 60 <= darkest <= brightest <= 80
         and all(4 <= side <= 6 for side in clearances) and abs(on_offset) <= 0.5,
         f"wire widths {[len(band) for band in wires]} px, gap {gap} px, gray {darkest}–{brightest}, "
         f"clearance {clearances[0]:.2f} / {clearances[1]:.2f} px"),
        brass,
        before_cup(before),
        lever_visibility(aligned),
        field_seam(aligned, center),
        ("Black eye cup", all(passed for _, passed, _ in cups),
         "; ".join(f"{pose}: {detail}" for pose, _, detail in cups)),
        ("Lever in both detents", all(passed for _, passed, _, _ in levers),
         "; ".join(f"{pose}: {detail}" for pose, _, _, detail in levers)),
        ("Surround luma ceiling", all(peak <= 40 for _, _, peak, _ in levers),
         ", ".join(f"{pose}: {peak}" for pose, _, peak, _ in levers)),
        *((f"{label} · {pose}", passed, detail) for pose, image in frame_c
          for label, passed, detail in [*frame_c_v15(image, center, pose == "after blink"),
                                       lever_to_ring(image, center, pose == "after blink")]),
        *field_star_rows(center, [("first", off_glass, off_star, "eclipse"),
                                 ("aligned", glass, stars[0], "eclipse"),
                                 ("after blink", blink_glass, blink_star, "reference")]),
        drum_caption_row(),
    ]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("attempt", type=Path)
    rows = measure(parser.parse_args().attempt)
    print("| Row | Result | Measurement |\n| --- | --- | --- |")
    for label, passed, detail in rows:
        print(f"| {label} | {'PASS' if passed else 'FAIL'} | {detail} |")
    return int(not all(passed for _, passed, _ in rows))


if __name__ == "__main__":
    raise SystemExit(main())
