#!/usr/bin/env python3
"""Measure the native frame A against its capture-time scene projections."""

import argparse
import json
import math
from pathlib import Path
from statistics import fmean

from PIL import Image, ImageDraw, ImageStat


def polygon_mask(size, points):
    mask = Image.new("L", size)
    ImageDraw.Draw(mask).polygon([tuple(point) for point in points], fill=255)
    return mask


def below_eight(gray, mask=None):
    histogram = gray.histogram(mask=mask)
    return sum(histogram[:8]) / sum(histogram)


def pool_falloff(gray, edge, level):
    start, end = edge
    length = math.dist(start, end)
    steps = math.ceil(length)
    width, height = gray.size
    dx, dy = (end[0] - start[0]) / steps, (end[1] - start[1]) / steps
    pixels = gray.load()
    # Average across a narrow strip, suppressing pores and plank seams.
    samples = []
    for i in range(steps + 1):
        strip = []
        for j in range(-5, 6):
            x = round(start[0] + i * dx - j * dy)
            y = round(start[1] + i * dy + j * dx)
            if 0 <= x < width and 0 <= y < height:
                strip.append(pixels[x, y])
        if not strip:
            break
        samples.append(fmean(strip))
    smoothed = [fmean(samples[max(0, i - 9):i + 10]) for i in range(len(samples))]
    above = [i for i, value in enumerate(smoothed) if value >= 0.90 * level]
    if not above:
        return 0.0
    end = next((i for i in range(above[-1] + 1, len(smoothed))
                if smoothed[i] <= 0.10 * level), None)
    return (end - above[-1]) * length / steps if end is not None else 0.0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path)
    parser.add_argument("regions", type=Path, nargs="?",
                        help="defaults to bench-wide.regions.json beside the image")
    args = parser.parse_args()
    with Image.open(args.image) as source:
        rgb = source.convert("RGB")
    data = json.loads((args.regions or args.image.with_suffix(".regions.json")).read_text())
    if rgb.size != (1920, 1080) or list(rgb.size) != data["size"]:
        parser.error("frame A and its projections must both be 1920×1080")
    width, height = rgb.size
    # Display-referred Rec. 709 luma in the same 0–255 units as the capture.
    gray = rgb.convert("L", (0.2126, 0.7152, 0.0722, 0))
    masks = {name: polygon_mask(rgb.size, points) for name, points in data["regions"].items()}
    for box in data["bench_occluders"]:
        ImageDraw.Draw(masks["bench_top"]).rectangle(tuple(box), fill=0)
    bench_dark = below_eight(gray, masks["bench_top"])
    frame_dark = below_eight(gray)
    means = {name: ImageStat.Stat(rgb, mask).mean for name, mask in masks.items()}
    plate, page, wood = (means[name] for name in ("plate_field", "ledger_page", "lit_wood"))
    contrast = ImageStat.Stat(gray, masks["plate_field"]).stddev[0]
    others = {"ledger page": max(page), "lit wood": max(wood), "bench top": max(means["bench_top"])}
    props = {
        name: ImageStat.Stat(rgb.crop(tuple(round(v) for v in box))).mean
        for name, box in data["other_regions"].items()
    }
    others.update({name: max(mean) for name, mean in props.items()})
    rival = max(others, key=others.get)
    gap = max(plate) - others[rival]
    nonzero = all(min(mean) > 0 for mean in (*means.values(), *props.values()))
    level = ImageStat.Stat(gray, masks["lit_wood"]).mean[0]
    falloff = pool_falloff(gray, data["lamp_pool_edge"], level)
    left, _, right, _ = data["machine"]
    machine_width = (right - left) / width
    centre = ((left + right) * 0.5 - width * 0.5) / width
    sx0, sy0, sx1, sy1 = data["shade"]
    shade_in_frame = 0 <= sx0 < sx1 <= width and 0 <= sy0 < sy1 <= height
    shade_image = gray.crop((max(0, round(sx0)), max(0, round(sy0)),
                             min(width, round(sx1)), min(height, round(sy1))))
    first_lit = next((y for y in range(shade_image.height)
                      if shade_image.crop((0, y, shade_image.width, y + 1)).getextrema()[1] >= 8),
                     shade_image.height)
    black_band = (max(0, round(sy0)) + first_lit) / height
    pitch = data["pitch"]

    def channels(values):
        return ", ".join(f"{value:.1f}" for value in values)

    rows = [
        ("Bench / frame darkness", bench_dark <= 0.10 and 0.35 <= frame_dark <= 0.55,
         f"{bench_dark:.1%} bench, {frame_dark:.1%} frame under 8"),
        ("Plate field", sum(value >= 215 for value in plate) >= 2 and plate[2] >= plate[0] - 10
         and contrast >= 12 and gap >= 30,
         f"RGB {channels(plate)}, luma SD {contrast:.1f}, gap {gap:.1f} to {rival}"),
        ("Ledger page", 150 <= max(page) <= 190 and page[0] > page[2], f"RGB {channels(page)}"),
        ("Lit oak", 150 <= wood[0] <= 175 and 95 <= wood[1] <= 120 and 55 <= wood[2] <= 75 and nonzero,
         f"RGB {channels(wood)}, nonzero lit channels {nonzero}"),
        ("Lamp pool edge", falloff >= 150, f"{falloff:.1f} px from 90% to 10% of luma {level:.1f}"),
        ("Staging", 0.40 <= machine_width <= 0.55 and abs(centre) <= 0.10 and 25 <= pitch <= 35
         and black_band <= 0.20 and shade_in_frame and data["lamp_left_rear"],
         f"machine {machine_width:.1%} wide, centre {centre:+.1%}, pitch {pitch:.1f}°, "
         f"black band {black_band:.1%}, shade in frame {shade_in_frame}, left rear {data['lamp_left_rear']}"),
    ]
    print("| Check | Result | Measured |\n| --- | --- | --- |")
    for label, passed, measured in rows:
        print(f"| {label} | {'PASS' if passed else 'FAIL'} | {measured} |")
    return 0 if all(passed for _, passed, _ in rows) else 1


if __name__ == "__main__":
    raise SystemExit(main())
