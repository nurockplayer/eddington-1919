#!/usr/bin/env python3
"""Measure the 1920×1080 A/B machine crops from a v3 capture attempt."""

import argparse
import json
import math
import statistics
from pathlib import Path

from PIL import Image

# Native frame A coordinates, inside the plinth face and the three brass parts.
BED_FACE = (805, 602, 862, 611)
BRASS_REGIONS = {
    "microscope": (964, 302, 1056, 426),
    "carriage": (839, 521, 984, 577),
    "drum": (1071, 517, 1123, 597),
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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("attempt", type=Path)
    parser.add_argument("--baseline", type=Path, help="T7 perf.json for the cadence comparison")
    args = parser.parse_args()
    a = Image.open(args.attempt / "bench-wide.png").convert("RGB")
    b = Image.open(args.attempt / "drum-plate.png").convert("L")
    if a.size != (1920, 1080) or b.size != a.size:
        parser.error("both frames must be native 1920×1080")

    rows = []
    deviation = statistics.pstdev(a.crop(BED_FACE).convert("L").tobytes())
    rows.append(("A · flat bed luma σ", f"{deviation:.2f} levels", "≤ 6", deviation <= 6))
    for part, box in BRASS_REGIONS.items():
        count = sum(120 <= r <= 230 and r > b_channel + 40
                    for r, _, b_channel in a.crop(box).get_flattened_data())
        rows.append((f"A · {part} brass", f"{count} pixels", "> 0", count > 0))
    index = line_width(b, 0.090, 55, 0.03455)
    rows.append(("B · fixed index line", f"{index:.2f} px", "≥ 3 px", index >= 3))
    # Eyepiece.INITIAL_STEPS seats frame B at −8 divisions on a 50-division drum.
    start_angle = 55 - 8 * 360 / 50
    for number in (0, 45, 40, 35):
        angle = start_angle + ((-number) % 50) * 360 / 50
        width = line_width(b, 0.101, angle, 0.03195)
        rows.append((f"B · {number:02d} long division", f"{width:.2f} px", "≥ 3 px", width >= 3))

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
