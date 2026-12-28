"""Measure a windowed settings case capture and its same-camera ID masks."""

import json
import math
import argparse
import shutil
import sys
from collections import defaultdict
from pathlib import Path
from statistics import median

from PIL import Image


def part_id(rgb):
    channels = [round(channel / 64) for channel in rgb]
    if any(abs(channel - 64 * code) > 3 for channel, code in zip(rgb, channels)):
        return 0
    return channels[0] + 4 * channels[1] + 16 * channels[2]


def mask_parts(image):
    parts = defaultdict(list)
    for offset, rgb in enumerate(image.get_flattened_data()):
        if rgb != (0, 0, 0) and (part := part_id(rgb)):
            y, x = divmod(offset, image.width)
            parts[part].append((x, y))
    return parts


def bounds(points):
    x, y = zip(*points)
    return min(x), min(y), max(x), max(y)


def ink_gap(mask, ink, plate):
    left, top, right, bottom = bounds(ink)
    # Search beyond the art limit so misses on the high side stay visible.
    distances = (
        math.hypot(max(left - x, 0, x - right), max(top - y, 0, y - bottom))
        for y in range(max(0, top - 24), min(mask.height, bottom + 25))
        for x in range(max(0, left - 24), min(mask.width, right + 25))
        if (part := part_id(mask.getpixel((x, y)))) != plate and part < 26
    )
    return min(distances, default=math.inf)


def lever_ratio(points, axis):
    (x0, y0), (x1, y1) = axis
    u, v = x1 - x0, y1 - y0
    length, width = zip(*((x * u + y * v, -x * v + y * u) for x, y in points))
    # The scale of the projected axis cancels between the two spans.
    return (max(length) - min(length)) / (max(width) - min(width))


def knob_wall(cap, wall):
    outline = cap + wall
    if not outline:
        return None
    left, _, right, _ = bounds(outline)
    centre = (left + right) // 2
    full_columns = defaultdict(set)
    wall_columns = defaultdict(set)
    for x, y in outline:
        full_columns[x].add(y)
    for x, y in wall:
        wall_columns[x].add(y)
    ratios = [len(wall_columns[x]) / len(full_columns[x]) for x in range(centre - 2, centre + 3)
              if full_columns[x]]
    return 100 * median(ratios) if ratios else None


def brass_levels(image, pixels, strips):
    face = set(pixels)
    interior = {
        (x, y) for x, y in pixels
        if all((x + dx, y + dy) in face for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)])
    }
    lightest = image.getpixel
    if not interior:
        return None, None, None, None, ["plate interior", *[f"side strip {i}" for i in range(1, len(strips) + 1)]]
    values = sorted(max(lightest(pixel)) for pixel in interior)
    base = values[len(values) // 4]
    profile = []
    empty_windows = []
    for index, pair in enumerate(strips, 1):
        patch = []
        for x, y in pair:
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    pixel = (round(x) + dx, round(y) + dy)
                    if pixel in interior:
                        patch.append(max(lightest(pixel)))
        if patch:
            profile.append(median(patch))
        else:
            profile.append(None)
            empty_windows.append(f"side strip {index}")
    if empty_windows:
        return base, values[-1], values.count(255), None, empty_windows
    bright = [value >= base + (max(profile) - base) / 2 for value in profile]
    lobes = sum(lit and (i == 0 or not bright[i - 1]) for i, lit in enumerate(bright))
    return base, values[-1], values.count(255), lobes, []


def measurements(directory):
    rows = []
    unmeasurable = []

    def row(part, target, value):
        rows.append(f"| {part} | {target} | {value} |")

    yield "## Settings case measurements\n"
    yield (
        "Pillow reads each still and its part-ID PNG rendered from the same camera. "
        "Camera pitch comes from the capture metadata. Label gaps are from the ink bounds "
        "to the nearest plate edge, screw or control. Knob wall share uses the five central "
        "columns. Lever length and width are measured along and across the projected stem. "
        "Brass base is the lower quartile of the lightest RGB channel on the plate, "
        "peak and clipping use the plate interior, and soft bands are counted on the two side strips.\n"
    )
    for name, geometry in json.loads((directory / "geometry.json").read_text()).items():
        image = Image.open(directory / name).convert("RGB")
        mask_name = name.replace("settings-case-", "mask-")
        mask = Image.open(directory / mask_name).convert("RGB")
        if image.size != mask.size:
            raise ValueError(f"{name}: still and mask differ in size")
        parts = mask_parts(mask)
        rows.clear()
        row("PNG size", "1920×1080 or 2560×1080", f"{image.width}×{image.height}")
        row("Camera below level", "45–60°", f"{geometry['pitch']:.1f}°")
        plate_boxes = [bounds(parts[i]) for i in range(1, 7)]
        plate_height = max(box[3] for box in plate_boxes) - min(box[1] for box in plate_boxes) + 1
        _, top, _, bottom = bounds(parts[7])
        row("Six plates, vertical span", "40–60%", f"{100 * plate_height / image.height:.1f}%")
        row("Lid inside, vertical span", "15–35%", f"{100 * (bottom + 1 - top) / image.height:.1f}%")

        labels = {label: i + 26 for i, label in enumerate(geometry["label_order"])}
        for i, plate in enumerate(geometry["plates"]):
            title = plate["name"]
            left, top, right, bottom = plate_boxes[i]
            expected = bounds(plate["outline"])
            cropped = max(left - expected[0], top - expected[1], expected[2] - right, expected[3] - bottom)
            margin = min(left, top, image.width - 1 - right, image.height - 1 - bottom)
            row(f"{title} plate", "Whole", f"{'Whole' if cropped < 4 and margin > 0 else 'Clipped'}, {margin} px to frame")
            if i < 4:
                cap = 15 + 2 * i
                wall = knob_wall(parts[cap], parts[cap + 1])
                if wall is None:
                    unmeasurable.append(f"{title} knob wall (central columns)")
                    row(f"{title} knob wall", "15–35%", "Unmeasurable — central columns window is empty")
                else:
                    row(f"{title} knob wall", "15–35%", f"{wall:.1f}%")
            else:
                ratio = lever_ratio(parts[23 + i - 4], geometry["levers"][i - 4])
                row(f"{title} lever length ÷ width", "≥ 3×", f"{ratio:.2f}×")
            for label in plate["labels"]:
                ink = parts[labels[label]]
                gap = f"{ink_gap(mask, ink, i + 1):.1f} px" if ink else "Missing"
                row(f"{title} · {label}", "6–14 px", gap)
            base, peak, clipped, lobes, empty_windows = brass_levels(image, parts[i + 1], plate["strips"])
            if base is None:
                unmeasurable.append(f"{title} brass base / peak (plate interior)")
                row(f"{title} brass base / peak", "150–200 / 190–235", "Unmeasurable — plate interior window is empty")
            else:
                row(f"{title} brass base / peak", "150–200 / 190–235", f"{base} / {peak}")
            if empty_windows:
                unmeasurable.extend(f"{title} reflection ({window})" for window in empty_windows)
                reflection = f"Unmeasurable — {', '.join(empty_windows)} window is empty"
            else:
                reflection = str(lobes)
            clipping = "Unmeasurable — plate interior window is empty" if clipped is None else str(clipped)
            row(f"{title} reflection / pixels at 255", "1 band / 0 px", f"{reflection} / {clipping}")
        yield f"### {name}\n\n| Measure | Target | Measured |\n| --- | --- | --- |\n" + "\n".join(rows) + "\n"
    measurements.unmeasurable = unmeasurable


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--strict", action="store_true", help="exit non-zero if any measure is unmeasurable")
    parser.add_argument("attempt", type=Path)
    parser.add_argument("review", type=Path)
    args = parser.parse_args()
    attempt, review = args.attempt, args.review
    report = attempt / "measures.md"
    output = measurements(attempt)
    report.write_text("\n".join(output), encoding="utf-8")
    review.mkdir(parents=True, exist_ok=True)
    for path in [*attempt.glob("*.png"), attempt / "geometry.json", attempt / "index.md", report]:
        shutil.copy2(path, review / path.name)
    print(report)
    if args.strict and measurements.unmeasurable:
        sys.exit(1)
