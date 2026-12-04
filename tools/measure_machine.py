#!/usr/bin/env python3
"""Measure a v3 capture using the checked regions and observations in machine-review.json."""

import argparse
import json
import math
import statistics
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageStat

# Native frame A coordinates, inside the plinth face and the three brass parts.
BED_FACE = (801, 755, 885, 764)
BRASS_REGIONS = {
    "microscope": (1030, 299, 1100, 430),
    "carriage": (733, 625, 956, 694),
    "drum": (1225, 665, 1274, 780),
}
DRUM_CAMERA = (0.22, 0.24, 0.38)
CAMERA_RIGHT = (0.93790365, 0, -0.34689587)
CAMERA_UP = (-0.10221688, 0.95560158, -0.27636417)
CAMERA_BACK = (0.33149427, 0.29466158, 0.89626230)


def drum_pixel(x, angle, radius):
    """Project a surface point on the screw axis from the frame B camera."""
    a = math.radians(angle)
    point = (x - 0.015, 0.070 + radius * math.cos(a), 0.090 + radius * math.sin(a))
    offset = tuple(a - b for a, b in zip(point, DRUM_CAMERA))
    right, up, depth = (sum(a * b for a, b in zip(offset, axis))
                        for axis in (CAMERA_RIGHT, CAMERA_UP, CAMERA_BACK))
    focal_length = 540 / math.tan(math.radians(39 / 2))
    return 960 - focal_length * right / depth, 540 + focal_length * up / depth


def dark_width(image, centre, along):
    """Find the width between the half-contrast edges of a dark engraved line."""
    x, y = centre
    dx, dy = along[0] - x, along[1] - y
    length = math.hypot(dx, dy)
    nx, ny = -dy / length, dx / length
    # Sample at quarter pixels along the line's normal, with bilinear interpolation.
    values = []
    for quarter in range(-36, 37):
        px, py = x + nx * quarter / 4, y + ny * quarter / 4
        ix, iy = math.floor(px), math.floor(py)
        u, v = px - ix, py - iy
        top = image.getpixel((ix, iy)) * (1 - u) + image.getpixel((ix + 1, iy)) * u
        bottom = image.getpixel((ix, iy + 1)) * (1 - u) + image.getpixel((ix + 1, iy + 1)) * u
        values.append(top * (1 - v) + bottom * v)
    shoulder = min(max(values[:15]), max(values[-15:]))
    centre_bin = min(range(30, 43), key=values.__getitem__)
    shadow = values[centre_bin]
    if shoulder - shadow < 25:
        return 0.0
    threshold = (shadow + shoulder) / 2
    lo = hi = centre_bin
    while lo > 0 and values[lo - 1] < threshold:
        lo -= 1
    while hi < len(values) - 1 and values[hi + 1] < threshold:
        hi += 1
    return (hi - lo + 1) / 4 if lo > 0 and hi < len(values) - 1 else 0.0


def line_width(image, x, angle, radius):
    return dark_width(image, drum_pixel(x, angle, radius), drum_pixel(x + 0.001, angle, radius))


def region(image, polygon):
    """Use native-pixel outlines drawn around the visible part in the review."""
    mask = Image.new("L", image.size)
    ImageDraw.Draw(mask).polygon([tuple(point) for point in polygon], fill=255)
    return ImageStat.Stat(image, mask)


def finish_rows(a, b, review, arm_widths):
    """Measure the sampled regions and report the frame observations alongside them."""
    rows = []
    eye = review["eyepiece"]
    rows.append(("1 · Eyepiece", eye["note"], "Inclined tube and cup in A/B, whole before the pull",
                 all(eye[pose] for pose in ("a", "b", "before_pull"))))

    colour = review["silver"]
    polygons = (colour["scale_band"], colour["adjacent_brass"])
    red, _, blue = region(b, polygons[0]).mean
    b_luma = b.convert("L")
    silver_luma, brass_luma = (region(b_luma, polygon).mean[0] for polygon in polygons)
    neutral, lighter = red - blue, silver_luma - brass_luma
    rows.append(("2 · Silver", f"R−B {neutral:.1f}, Δ luma +{lighter:.1f}",
                 "R−B ≤ 30, Δ luma ≥ 40", neutral <= 30 and lighter >= 40))

    # Reject single-pixel peaks when assessing the two soft reflection bands.
    soft_b = b_luma.filter(ImageFilter.MedianFilter(3))
    brass = review["brass"]
    lifts = {name: region(soft_b, polygon).extrema[0][1] - region(b_luma, polygon).mean[0]
             for name, polygon in brass["parts"].items()}
    crest, groove = (region(b_luma, brass[name]).mean[0] for name in ("crest", "groove"))
    lift_text = ", ".join(f"{name} +{value:.1f}" for name, value in lifts.items())
    rows.append(("3 · Brass", f"{lift_text}, crest +{crest - groove:.1f}. {brass['note']}",
                 "Every sampled peak +60–100, brighter crests and visible relief",
                 all(60 <= value <= 100 for value in lifts.values()) and crest > groove and brass["relief"]))

    iron = review["iron"]
    soft_a = a.convert("L").filter(ImageFilter.MedianFilter(3))
    iron_image = soft_a if iron["frame"] == "a" else soft_b
    peaks = [region(iron_image, iron[part]).extrema[0][1] for part in ("arm", "bed_edge")]
    rows.append(("4 · Iron", f"Arm {peaks[0]}, bed edge {peaks[1]}. {iron['note']}",
                 "One soft highlight per part, peaking at 90–140",
                 all(90 <= peak <= 140 for peak in peaks) and iron["soft_bands"]))

    arm = review["arm"]
    foot, head = arm_widths
    rows.append(("5 · Arm section", f"{foot:.2f} D → {head:.2f} D. {arm['note']}",
                 "Ribbed flattened oval, 0.90 D to 0.45 D",
                 arm["rib_visible"] and math.isclose(foot, 0.90, abs_tol=0.0001)
                 and math.isclose(head, 0.45, abs_tol=0.0001)))

    drum = review["drum"]
    # Eyepiece.INITIAL_STEPS seats frame B at −8 divisions on a 50-division drum.
    start_angle = 55 - 8 * 360 / 50
    majors = [line_width(b_luma, 0.101, start_angle + ((-n) % 50) * 7.2, 0.03195)
              for n in (0, 45, 40, 35)]
    minors = [line_width(b_luma, 0.098, start_angle + ((-n) % 50) * 7.2, 0.03195)
              for n in (49, 44, 42, 39, 36)]
    fixed = line_width(b_luma, 0.092, 55, 0.03455)
    heights = [bottom - top + 1 for top, bottom in drum["numeral_bounds_y"]]
    long_text, short_text, height_text = (", ".join(f"{value:g}" for value in values)
                                           for values in (majors, minors, heights))
    rows.append(("6 · Drum", f"Long {long_text}, short {short_text}, index {fixed:.2f}, "
                 f"numerals {height_text} px. {drum['note']}",
                 "Long/index 3–4 px, short 2–3 px, numerals 28–36 px, square ends and shallow cap",
                 all(3 <= width <= 4 for width in [fixed, *majors])
                 and all(2 <= width <= 3 for width in minors)
                 and all(28 <= height <= 36 for height in heights)
                 and drum["square_ends"] and drum["light_numerals"] and drum["shallow_cap"]))

    edges = review["edges"]
    rows.append(("7 · Brass/steel edges", edges["note"], "No edge sparkles in A", edges["clean"]))
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("attempt", type=Path)
    parser.add_argument("--baseline", type=Path, help="T7 perf.json for the cadence comparison")
    args = parser.parse_args()
    a = Image.open(args.attempt / "bench-wide.png").convert("RGB")
    b = Image.open(args.attempt / "drum-plate.png").convert("RGB")
    before_pull = Image.open(args.attempt / "eyepiece-before-pull.png")
    if a.size != (1920, 1080) or b.size != a.size or before_pull.size != a.size:
        parser.error("all three frames must be native 1920×1080")
    review = json.loads((args.attempt / "machine-review.json").read_text())
    arm_widths = json.loads((args.attempt / "bench-wide.regions.json").read_text())["arm_width_d"]

    rows = finish_rows(a, b, review, arm_widths)
    deviation = statistics.pstdev(a.crop(BED_FACE).convert("L").tobytes())
    rows.append(("A · flat bed luma σ", f"{deviation:.2f} levels", "≤ 6", deviation <= 6))
    for part, box in BRASS_REGIONS.items():
        count = sum(120 <= r <= 230 and r > b_channel + 40
                    for r, _, b_channel in a.crop(box).get_flattened_data())
        rows.append((f"A · {part} brass", f"{count} pixels", "> 0", count > 0))
    if args.baseline:
        baseline = json.loads(args.baseline.read_text())["total"]
        actual = json.loads((args.attempt / "perf.json").read_text())["total"]
        cadence = actual["frame_interval_p95_ms"]
        rows.append(("Frame interval p95", f"{cadence:.3f} ms", "≤ 16.67 ms", cadence <= 16.67))
        key = "frame_setup_cpu_p95_ms"
        delta = actual[key] - baseline[key]
        rows.append(("Frame setup CPU p95", f"{actual[key]:.3f} ms ({delta:+.3f} vs T7)",
                     "T7 + ≤ 2 ms", delta <= 2))

    print("| Check | Measured | Required | Result |")
    print("| --- | ---: | ---: | --- |")
    for name, value, limit, passed in rows:
        print(f"| {name} | {value} | {limit} | {'PASS' if passed else 'FAIL'} |")
    return int(not all(row[-1] for row in rows))


if __name__ == "__main__":
    raise SystemExit(main())
