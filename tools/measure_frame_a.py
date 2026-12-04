#!/usr/bin/env python3
"""Measure the native frame A against its capture-time scene projections."""

import argparse
import colorsys
import json
import math
from functools import reduce
from itertools import accumulate
from pathlib import Path
from statistics import fmean, median

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageStat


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


def plate_glow_width(gray, edge):
    (x, y), (right_x, right_y) = edge
    dx, dy = right_x - x, right_y - y
    length = math.hypot(dx, dy)
    pixels = gray.load()
    steps = round(length)

    def strip(distance):
        return median(pixels[round(x + dx * i / steps + distance * dy / length),
                             round(y + dy * i / steps - distance * dx / length)]
                      for i in range(steps + 1))

    background = strip(20)
    return max((distance for distance in range(1, 20) if strip(distance) >= background + 8),
               default=0)


def rectify(image, corners, size=(160, 160)):
    (x0, y0), (x1, y1), (x2, y2), (x3, y3) = corners
    u, v = (x1 - x2, y1 - y2), (x3 - x2, y3 - y2)
    dx, dy = x0 - x1 + x2 - x3, y0 - y1 + y2 - y3
    det = u[0] * v[1] - u[1] * v[0]
    g, h = (dx * v[1] - dy * v[0]) / det, (u[0] * dy - u[1] * dx) / det
    w, z = size
    return image.transform(size, Image.Transform.PERSPECTIVE, (
        (x1 - x0 + g * x1) / w, (x3 - x0 + h * x3) / z, x0,
        (y1 - y0 + g * y1) / w, (y3 - y0 + h * y3) / z, y0, g / w, h / z,
    ), Image.Resampling.BILINEAR)


def plate_finish(rgb, gray, regions):
    corners = regions["plate_top"]
    plate = rectify(gray, corners)
    color = rectify(rgb, corners)
    pixels = plate.load()
    center, disc = 79.5, 160 * 34 / 360

    def annulus(start, end):
        return [(x, y) for y in range(38, 122) for x in range(38, 122)
                if start <= math.hypot(x - center, y - center) / disc < end]

    limb = annulus(1.06, 1.16)
    corona = median(pixels[xy] for xy in limb)
    chroma = median(max(color.getpixel(xy)) - min(color.getpixel(xy)) for xy in limb)
    center_field = median(pixels[xy] for xy in annulus(2.6, 2.75))
    fade = next((step / 20 - 1 for step in range(24, 55)
                 if median(pixels[xy] for xy in annulus(step / 20, (step + 1) / 20))
                 >= center_field - 4), 1.75)
    left = median(plate.crop((8, 22, 15, 138)).getdata())
    right = median(plate.crop((145, 22, 152, 138)).getdata())
    far = median(plate.crop((22, 9, 138, 16)).getdata())
    near = median(plate.crop((22, 144, 138, 151)).getdata())
    gradient = math.hypot(right - left, near - far)
    residual = [pixels[x, y] - (left + (right - left) * (x - 11) / 138
                               + (near - far) * (y - center) / 135)
                for y in range(7, 153) for x in range(5, 155)
                if math.hypot(x - center, y - center) > 2.55 * disc]
    reflection_area = sum(value >= 3 for value in residual) / (160 * 160)
    reflection_peak = max(residual)

    rebate_profile = [median(pixels[x, y] for x in range(36, 124)) for y in range(140, 159)]
    rebate_delta = median(rebate_profile[-3:]) - near
    rebate_samples = sum(value >= near + 8 for value in rebate_profile)
    a, b, c, d = corners
    dx, dy = c[0] - d[0], c[1] - d[1]
    height = abs(dx * (d[1] - a[1]) - dy * (d[0] - a[0])) / math.hypot(dx, dy)
    rebate_width = rebate_samples * height / 160

    edge_corners = regions["plate_near_edge"]
    edge = rectify(gray, edge_corners, (160, 8))
    edge_rgb = rectify(rgb, edge_corners, (160, 8))
    edge_level = median(edge.crop((0, 3, 160, 5)).getdata())
    channels = tuple(median(channel.crop((0, 3, 160, 5)).getdata()) for channel in edge_rgb.split())
    edge_width = fmean(math.dist(edge_corners[i], edge_corners[3-i]) for i in range(2))
    glint = max(edge.crop((0, 3, 160, 5)).getdata()) - edge_level
    return (corona, chroma, fade, gradient, reflection_area, reflection_peak,
            rebate_width, rebate_delta, edge_level, edge_width, glint, channels)


def enamel_highlight(rgb, gray, mask):
    mask = mask.filter(ImageFilter.MinFilter(5))
    box = mask.getbbox()
    mask = mask.crop(box)
    green = Image.new("L", mask.size)
    green.putdata([255 if selected and g >= r * 1.15 and g >= b * 1.08 else 0
                   for (r, g, b), selected in zip(rgb.crop(box).getdata(), mask.getdata())])
    shade = gray.crop(box)
    histogram = shade.histogram(mask=green)
    total = sum(histogram)
    cdf = list(accumulate(histogram))
    base, highlight = (next(i for i, count in enumerate(cdf) if count >= total * p)
                       for p in (0.40, 0.95))
    ripple = ImageStat.Stat(ImageChops.difference(shade, shade.filter(ImageFilter.GaussianBlur(3))),
                            green.filter(ImageFilter.MinFilter(9))).mean[0]
    return highlight - base, ripple


def brass_levels(rgb, mask):
    box = mask.getbbox()
    levels = sorted(0.2126 * r + 0.7152 * g + 0.0722 * b
                    for (r, g, b), selected in zip(rgb.crop(box).getdata(), mask.crop(box).getdata())
                    if selected and r >= 24 and r >= 1.25 * b and g >= 1.15 * b)
    return (median(levels), levels[int(0.9 * len(levels))]) if levels else (0, 0)


def isolated_lights(gray):
    neighbors = reduce(ImageChops.lighter, (ImageChops.offset(gray, x, y)
                       for y in (-1, 0, 1) for x in (-1, 0, 1) if x or y))
    alone = ImageChops.multiply(neighbors.point([255] * 8 + [0] * 248),
                                gray.point([0] * 32 + [255] * 224))
    return alone.crop((1, 1, gray.width - 1, gray.height - 1)).histogram()[255]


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
    frame_dark = below_eight(gray)
    means = {name: ImageStat.Stat(rgb, mask).mean for name, mask in masks.items()}
    luma = {name: ImageStat.Stat(gray, mask).mean[0] for name, mask in masks.items()}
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
    level = ImageStat.Stat(gray, masks["lit_wood"]).mean[0]
    falloff = pool_falloff(gray, data["lamp_pool_edge"], level)
    opal = luma["opal_margin"]
    field = ImageStat.Stat(gray, masks["plate_field"]).median[0]
    moon = luma["moon"] - field
    corona, chroma, fade, field_gradient, reflection_area, reflection_peak, rebate_width, rebate_delta, \
        edge_level, edge_width, glint, edge_rgb = plate_finish(rgb, gray, data["regions"])
    highlight, ripple = enamel_highlight(rgb, gray, masks["lamp_enamel"])
    arm_shadow, arm_highlight = brass_levels(rgb, masks["lamp_arm"])
    bright_dust = isolated_lights(gray)
    tray = means["tray_bed"]
    bed = rectify(gray, data["regions"]["tray_bed"])
    tray_near, tray_far = (ImageStat.Stat(bed.crop(box)).median[0]
                          for box in ((0, 0, 27, 54), (133, 106, 160, 160)))
    tray_gradient = tray_near - tray_far
    tray_reflection = ImageStat.Stat(bed.crop((27, 12, 94, 96))).extrema[0][1] - tray_near
    glow = plate_glow_width(gray, data["opal_back_edge"])
    left_page, right_page = luma["left_page"], luma["right_page"]
    interactables = {label: luma[region] for label, region in (
        ("plate", "plate_field"), ("tray", "tray_bed"), ("drum", "drum"),
        ("lever", "lever"), ("ledger", "ledger_page"),
    )}
    lit_hue = 360 * colorsys.rgb_to_hsv(*wood)[0]
    dim_hue = 360 * colorsys.rgb_to_hsv(*means["falloff_wood"])[0]
    hue_delta = abs((dim_hue - lit_hue + 180) % 360 - 180)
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
        ("Lamp", highlight >= 10 and ripple <= 3 and 60 <= arm_shadow <= 110 and arm_highlight >= arm_shadow + 10,
         f"enamel highlight +{highlight}, ripple {ripple:.1f} levels, "
         f"arm luma {arm_shadow:.1f} / {arm_highlight:.1f}, stem RGB {channels(means['lamp_stem'])}, "
         f"foot RGB {channels(means['lamp_foot'])}"),
        ("Opal margin", 235 <= opal <= 250, f"luma {opal:.1f}"),
        ("Plate field", 190 <= field <= 220 and plate[2] >= plate[0] - 10 and field < opal,
         f"luma {field:.1f}, RGB {channels(plate)}"),
        ("Moon disc", 10 <= moon <= 20, f"{moon:+.1f} luma above the field"),
        ("Corona", 40 <= corona <= 80 and chroma <= 5 and 1 <= fade <= 1.5,
         f"limb {corona:.1f}, chroma {chroma:.1f}, fade {fade:.2f} disc radii"),
        ("Plate field variation", 195 <= field <= 210 and 10 <= field_gradient <= 20,
         f"median {field:.1f}, gradient {field_gradient:.1f} levels"),
        ("Plate rebate", 4 <= rebate_width <= 8 and 10 <= rebate_delta <= 20,
         f"{rebate_width:.1f} px, +{rebate_delta:.1f} luma"),
        ("Glass edge", 2 <= edge_width <= 3 and edge_level <= 100 and edge_rgb[1] > edge_rgb[0] and glint >= 10,
         f"{edge_width:.1f} px, RGB {channels(edge_rgb)}, glint +{glint:.1f}"),
        ("Plate reflection", 0.05 <= reflection_area <= 0.15 and 3 <= reflection_peak <= 15,
         f"{reflection_area:.1%} of plate, peak +{reflection_peak:.1f}"),
        ("Plate glow", glow <= 6, f"{glow} px past the back edge"),
        ("Ledger pages", all(150 <= value <= 190 for value in (left_page, right_page))
         and 150 <= max(page) <= 190 and page[0] > page[2],
         f"left luma {left_page:.1f}, right luma {right_page:.1f}, spread RGB {channels(page)}"),
        ("Empty tray", all(low <= value <= high for value, low, high in zip(tray, (150, 130, 100), (180, 155, 125)))
         and tray_gradient >= 25 and tray_reflection >= 3 and luma["tray_bed"] < luma["ledger_page"],
         f"bed RGB {channels(tray)}, gradient {tray_gradient:+.1f}, reflection +{tray_reflection:.1f}, "
         f"luma {luma['tray_bed']:.1f} / ledger {luma['ledger_page']:.1f}"),
        ("Dust", data["dust"] == 0 and bright_dust == 0,
         f"{bright_dust} isolated bright pixels, {data['dust']} dust emitters"),
        ("Oak falloff", hue_delta <= 6 and luma["falloff_wood"] < level,
         f"lit hue {lit_hue:.1f}°, dim hue {dim_hue:.1f}°, dim RGB {channels(means['falloff_wood'])}"),
        ("Interactables above black", all(value >= 8 for value in interactables.values()),
         ", ".join(f"{name} {value:.1f}" for name, value in interactables.items())),
        ("Frame darkness", 0.35 <= frame_dark <= 0.55, f"{frame_dark:.1%} of frame under 8"),
        ("Plate value order and contrast", contrast >= 12 and gap >= 30,
         f"RGB {channels(plate)}, luma SD {contrast:.1f}, gap {gap:.1f} to {rival}"),
        ("Lamp pool edge", falloff >= 150, f"{falloff:.1f} px from 90% to 10% of luma {level:.1f}"),
        ("Staging", 0.40 <= machine_width <= 0.55 and abs(centre) <= 0.10 and 25 <= pitch <= 35
         and black_band <= 0.20 and shade_in_frame and data["lamp_left_rear"],
         f"machine {machine_width:.1%} wide, centre {centre:+.1%}, pitch {pitch:.1f}°, "
         f"black band {black_band:.1%}, shade in frame {shade_in_frame}, left rear {data['lamp_left_rear']}"),
        ("Plate at rest", data["plate_at_rest"] and data["stage_empty"]
         and data["plate_box"][2] < width / 2 and data["plate_box"][3] > height / 2,
         f"in box {data['plate_at_rest']}, stage empty {data['stage_empty']}"),
    ]
    print("| Check | Result | Measured |\n| --- | --- | --- |")
    for label, passed, measured in rows:
        print(f"| {label} | {'PASS' if passed else 'FAIL'} | {measured} |")
    return 0 if all(passed for _, passed, _ in rows) else 1


if __name__ == "__main__":
    raise SystemExit(main())
