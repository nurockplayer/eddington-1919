#!/usr/bin/env python3
"""Measure the native opening and drum frames against their scene projections."""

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


def percentile(image, mask, fraction):
    counts = list(accumulate(image.histogram(mask=mask)))
    return next(level for level, count in enumerate(counts) if count >= fraction * counts[-1])


def inset_polygon(size, points, pixels):
    mask = polygon_mask(size, points)
    bounds = mask.getbbox()
    if bounds is not None:
        x0, y0, x1, y1 = bounds
        box = (x0 - pixels, y0 - pixels, x1 + pixels, y1 + pixels)
        inset = mask.crop(box).filter(ImageFilter.MinFilter(2 * pixels + 1))
        mask.paste(inset, box)
    return mask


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


def perspective(corners, size):
    (x0, y0), (x1, y1), (x2, y2), (x3, y3) = corners
    u, v = (x1 - x2, y1 - y2), (x3 - x2, y3 - y2)
    dx, dy = x0 - x1 + x2 - x3, y0 - y1 + y2 - y3
    det = u[0] * v[1] - u[1] * v[0]
    g, h = (dx * v[1] - dy * v[0]) / det, (u[0] * dy - u[1] * dx) / det
    w, z = size
    return (
        (x1 - x0 + g * x1) / w, (x3 - x0 + h * x3) / z, x0,
        (y1 - y0 + g * y1) / w, (y3 - y0 + h * y3) / z, y0, g / w, h / z,
    )


def rectify(image, corners, size=(160, 160)):
    return image.transform(size, Image.Transform.PERSPECTIVE, perspective(corners, size),
                           Image.Resampling.BILINEAR)


def drum_plate_projection(size, corners):
    # Recover the off-plane coordinates from the saved 160 mm square and the 45° drum camera.
    a, b, c, d, e, f, g, h = perspective(corners, (0.160, 0.160))
    cx, cy = (extent / 2 for extent in size)
    focal = cy / math.tan(math.radians(45 / 2))
    xx, xy, xz = (a - cx * g) / focal, (d - cy * g) / focal, g
    zx, zy, zz = (b - cx * h) / focal, (e - cy * h) / focal, h
    scale = math.hypot(xx, xy, xz)
    ux, uy, uz = ((zy * xz - zz * xy) / scale, (zz * xx - zx * xz) / scale,
                  (zx * xy - zy * xx) / scale)

    def project(x, z, y=0):
        # The saved corners lie on top of the slab. The opal touches its underside.
        x, z = x + 0.080, z + 0.080
        depth = g * x + h * z + uz * y + 1
        return ((a * x + b * z + c + (focal * ux + cx * uz) * y) / depth,
                (d * x + e * z + f + (focal * uy + cy * uz) * y) / depth)

    return project


def plate_finish(rgb, gray, corners):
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

    return corona, chroma, fade, gradient, reflection_area, reflection_peak, rebate_width, rebate_delta


def glass_edge(rgb, gray, edge_corners):
    edge = rectify(gray, edge_corners, (160, 8))
    edge_rgb = rectify(rgb, edge_corners, (160, 8))
    edge_level = median(edge.crop((0, 3, 160, 5)).getdata())
    channels = tuple(median(channel.crop((0, 3, 160, 5)).getdata()) for channel in edge_rgb.split())
    edge_width = fmean(math.dist(edge_corners[i], edge_corners[3-i]) for i in range(2))
    glint = max(edge.crop((0, 3, 160, 5)).getdata()) - edge_level
    return edge_level, edge_width, glint, channels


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


def cool_pixels(image, mask):
    # Blue highlights on the stage count as cool light. Green enamel is its own pigment.
    return sum(selected and blue > red + 5 and blue >= green and blue >= 110
               for (red, green, blue), selected in zip(image.getdata(), mask.getdata()))


def lamp_rows(gray, lamp, pose):
    if lamp is None:
        return []
    aperture = polygon_mask(gray.size, lamp["opening"]).filter(ImageFilter.MinFilter(5))
    aperture_draw = ImageDraw.Draw(aperture)
    for triangle in lamp["rim_mesh"]:
        aperture_draw.polygon([tuple(point) for point in triangle], fill=0)
    holder = polygon_mask(gray.size, lamp["holder"])
    if "bulb_outline" in lamp:
        bulb = polygon_mask(gray.size, lamp["bulb_outline"])
    else:
        bulb = Image.new("L", gray.size)
        ImageDraw.Draw(bulb).ellipse(tuple(lamp["bulb"]), fill=255)
    liner = ImageChops.subtract(aperture, ImageChops.lighter(holder, bulb.filter(ImageFilter.MaxFilter(7))))
    left, top, right, bottom = lamp["bulb"]
    x, y = (left + right) / 2, (top + bottom) / 2
    d = lamp["diameter"]
    halo = Image.new("L", gray.size)
    ImageDraw.Draw(halo).ellipse((x - d, y - d, x + d, y + d), fill=255)
    near = ImageStat.Stat(gray, ImageChops.multiply(liner, halo)).extrema[0][1]
    far = ImageStat.Stat(gray, ImageChops.subtract(liner, halo)).extrema[0][1]
    rim_band = ImageChops.subtract(liner, aperture.filter(ImageFilter.MinFilter(25)))
    rim = ImageStat.Stat(gray, rim_band).median[0]
    core = ImageStat.Stat(gray, bulb.filter(ImageFilter.MinFilter(5))).extrema[0][1]
    rows = [
        (f"{pose} · Liner falloff", 215 <= near <= 240 and 120 <= rim <= 160 and far <= 245,
         f"near peak {near}, rim median {rim}, peak beyond one diameter {far}"),
        (f"{pose} · Bulb", core >= 250, f"core {core}; inspect the halo and the seated holder"),
    ]
    if "holder_length_ratio" in lamp and pose == "B":
        exposed = ImageChops.subtract(inset_polygon(gray.size, lamp["holder"], 2), bulb)
        metal = percentile(gray, exposed, 0.75)
        ratio = lamp["holder_length_ratio"]
        rows.append(("B · Brass socket", 0 < ratio <= 1.2 and 60 <= metal <= 110,
                     f"{ratio:.2f}× bulb width, lit brass P75 luma {metal}; inspect the lower seam in the halo"))
    return rows


def opening_stage_rows(a, opening, diffuse_path=None):
    regions = opening["regions"]
    stage = rectify(a, regions["stage"])
    stage_gray = stage.convert("L", (0.2126, 0.7152, 0.0722, 0))
    stage_rgb = ImageStat.Stat(stage).median
    stage_luma = ImageStat.Stat(stage_gray).median[0]
    stage_near = ImageStat.Stat(stage_gray.crop((0, 0, 27, 54))).median[0]
    stage_reflection = ImageStat.Stat(stage_gray.crop((27, 12, 94, 96))).extrema[0][1] - stage_near
    stage_levels = sorted(stage_gray.getdata())
    gradient = stage_levels[int(len(stage_levels) * 0.95)] - stage_levels[int(len(stage_levels) * 0.05)]
    cold = rectify(a, regions["plate_top"])
    warm_field = cold.crop((24, 22, 136, 138))
    warm_rgb = ImageStat.Stat(warm_field).median
    field = ImageStat.Stat(warm_field.convert("L", (0.2126, 0.7152, 0.0722, 0))).median[0]
    page = ImageStat.Stat(a.convert("L", (0.2126, 0.7152, 0.0722, 0)),
                          polygon_mask(a.size, regions["ledger_page"])).median[0]
    corona, _, _, _, reflection, peak, *_ = plate_finish(
        a, a.convert("L", (0.2126, 0.7152, 0.0722, 0)), regions["plate_top"])
    cool_a = cool_pixels(a, Image.new("L", a.size, 255))
    wall, angle = opening["box_wall_cm"], opening["lid_degrees"]
    if "lid_outline" in opening:
        thickness = opening["lid_thickness_cm"]
        lid = opening["lid_outline"]
        # The projected lid panel in attempt-jpzo7mob occupied 121,399 px² in A.
        area = abs(sum(x * v - y * u for (x, y), (u, v) in zip(lid, lid[1:] + lid[:1]))) / 2
        box_rows = [
            ("A · Box", 2 <= wall <= 3 and angle == 180 and 1.5 <= thickness <= 2.5 and area <= 0.40 * 121399,
             f"{wall:.1f} cm side walls, {angle:.0f}° lid, {thickness:.1f} cm thick, "
             f"{area / 121399:.1%} of reference area"),
            ("A/B · Lid and labels", None,
             "inspect joints, hinges, the lamp foot in A and both labels in A and B"),
        ]
    else:
        box_rows = [("A · Box", 2 <= wall <= 3 and 100 <= angle <= 110,
                     f"{wall:.1f} cm side walls, {angle:.0f}° lid; inspect joints, hinges, label and lining in A")]

    stage_rows = []
    if "stage_edge" in regions:
        try:
            diffuse = load_companion(diffuse_path)
        except FileNotFoundError:
            stage_rows.append(("A · Stage reflection and glass edge", False, f"missing {diffuse_path.name}"))
        else:
            gray = a.convert("L", (0.2126, 0.7152, 0.0722, 0))
            stage_probe = rectify(diffuse.convert("L", (0.2126, 0.7152, 0.0722, 0)), regions["stage"])
            sheen = ImageChops.subtract(stage_gray, stage_probe).crop((3, 3, 157, 157))
            sheen_area = sum(sheen.histogram()[10:]) / (sheen.width * sheen.height)
            sheen_peak = sheen.getextrema()[1]
            edge, _, _, edge_rgb = glass_edge(a, gray, regions["stage_edge"])
            stage_rows.append(("A · Stage reflection and glass edge", 0.20 <= sheen_area <= 0.35
                               and 10 <= sheen_peak <= 20 and edge <= 100 and edge_rgb[1] > edge_rgb[0] > edge_rgb[2],
                               f"reflection {sheen_area:.1%}, peak +{sheen_peak}; edge RGB {channels(edge_rgb)}"))

    def projected_size(box):
        return f"{box[2] - box[0]:.0f}×{box[3] - box[1]:.0f} px"

    return [
        ("A · Dark stage", opening["stage_empty"] and gradient >= 25 and stage_reflection >= 3 and stage_luma < page
         and all(lo <= value <= hi for value, lo, hi in zip(stage_rgb, (150, 130, 100), (180, 155, 125))),
         f"RGB {tuple(stage_rgb)}, P95–P05 {gradient} levels, reflection {stage_reflection:+.0f}; "
         f"stage luma {stage_luma:.0f} / ledger {page:.0f}"),
        ("A · Warm lighting", cool_a == 0, f"{cool_a} cool highlight pixels"),
        ("A · Boxed negative", 110 <= field <= 150 and page - field >= 30 and corona <= 40
         and warm_rgb[0] > warm_rgb[1] > warm_rgb[2],
         f"luma {field:.0f}, RGB {tuple(warm_rgb)}, ledger gap {page - field:.0f}, corona {corona:.0f}; "
         f"reflection {reflection:.1%}, peak +{peak:.0f}"),
    ] + box_rows + stage_rows + [
        ("A · Oxford carrier", None, f"edge {projected_size(opening['oxford_edge'])}, "
         f"label {projected_size(opening['oxford_label'])}; inspect the slot and engraving in A"),
    ]


def broad_surface_values(gray, regions):
    minimum_area = gray.width * gray.height * 0.01
    values = {}
    for name, polygon in regions.items():
        mask = polygon_mask(gray.size, polygon)
        if mask.histogram()[255] > minimum_area:
            values[name] = ImageStat.Stat(gray, mask).median[0]
    return values


def broad_peak(gray, mask, minimum_area):
    total = 0
    for level, count in reversed(list(enumerate(gray.histogram(mask=mask)))):
        total += count
        if total > minimum_area:
            return level
    return None


def broad_light_row(gray, field, seated, excluded):
    filtered = gray.filter(ImageFilter.GaussianBlur(9))
    minimum_area = gray.width * gray.height * 0.01
    regions = seated["broad_surfaces"]
    masks = {name: inset_polygon(gray.size, points, 10) for name, points in regions.items()}
    for name, mask in masks.items():
        other = excluded
        if name == "bench top":
            for shape in seated["bench_occluders"]:
                other = ImageChops.lighter(other, polygon_mask(gray.size, shape))
        if name == "comparator bed":
            other = ImageChops.lighter(other, masks["comparator drum"])
        masks[name] = ImageChops.subtract(mask, other)
    values = {name: peak for name, mask in masks.items()
              if (peak := broad_peak(filtered, mask, minimum_area)) is not None}
    name, level = max(values.items(), key=lambda item: item[1])
    low = percentile(filtered, field, 0.10)
    gap = low - level
    return ("B · Low-pass broad hierarchy", gap >= 25,
            f"field P10 {low}, {name} {level}, gap {gap:+d} (≥25); " +
            ", ".join(f"{surface} {value}" for surface, value in values.items()))


def seated_stage_rows(b, seated, surfaces_path=None):
    plate = polygon_mask(b.size, seated["plate_top"])
    objective = polygon_mask(b.size, seated["objective"])
    unobscured = ImageChops.subtract(plate, objective)
    # Count the screen area against the full projected plate, including any offscreen portion.
    corners = seated["plate_top"]
    area = abs(sum(x * v - y * u for (x, y), (u, v) in zip(corners, corners[1:] + corners[:1]))) / 2
    visible = min(1, unobscured.histogram()[255] / area)
    inset = ImageChops.subtract(plate.filter(ImageFilter.MinFilter(9)), objective)
    gray_b = b.convert("L", (0.2126, 0.7152, 0.0722, 0))
    lit = ImageStat.Stat(gray_b, inset).median[0]
    margin_mask = polygon_mask(b.size, seated["opal_margin"])
    margin = ImageStat.Stat(gray_b, margin_mask).median[0]
    lit_rgb = ImageStat.Stat(b, inset).median
    lx, ly, rx, ry = seated["drum"]
    drum_whole = 0 <= lx < rx <= b.width and 0 <= ly < ry <= b.height
    objective_visible = objective.histogram()[255] > 0
    liner = polygon_mask(b.size, seated["liner"])
    x, y = seated["bulb"]
    diameter = seated["bulb_diameter"]
    liner_mask = ImageDraw.Draw(liner)
    liner_mask.ellipse((x - diameter, y - diameter, x + diameter, y + diameter), fill=0)
    if "bulb_outline" in seated.get("lamp_inside", {}):
        bulb = polygon_mask(b.size, seated["lamp_inside"]["bulb_outline"])
        liner = ImageChops.subtract(liner, bulb.filter(ImageFilter.MaxFilter(7)))
    rim = Image.new("L", b.size)
    rim_mask = ImageDraw.Draw(rim)
    for triangle in seated["rolled_rim"]:
        rim_mask.polygon([tuple(point) for point in triangle], fill=255)
    # Exclude antialiased rim pixels just outside the projected mesh.
    liner = ImageChops.subtract(liner, rim.filter(ImageFilter.MaxFilter(3)))
    liner_peak = ImageStat.Stat(gray_b, liner).extrema[0][1]
    hierarchy = ("B · Light hierarchy", False, "broad_surfaces unavailable")
    if "broad_surfaces" in seated:
        light_box = polygon_mask(b.size, seated["light_box"])
        excluded = ImageChops.lighter(plate, light_box).filter(ImageFilter.MaxFilter(13))
        drum_metal = polygon_mask(b.size, seated["broad_surfaces"]["comparator drum"])
        excluded = ImageChops.lighter(excluded, drum_metal)
        cool_outside = cool_pixels(b, ImageChops.invert(excluded))
        rendered = f"{cool_outside} cool highlight pixels outside the plate light box and drum metal"
        hierarchy = ("B · Light hierarchy", False if cool_outside else None,
                     f"{rendered}, light source colors unavailable")
        if "light_sources" in seated:
            cool_sources = [name for name, (r, g, blue) in seated["light_sources"].items()
                            if blue > r + 5 / 255 and blue >= g]
            hierarchy = ("B · Light hierarchy", lit_rgb[2] > lit_rgb[0] and cool_outside == 0 and not cool_sources,
                         f"{rendered}, other cool sources: {', '.join(cool_sources) if cool_sources else 'none'}")
    rows = [
        ("B · Framing", drum_whole and objective_visible and visible >= 0.60,
         f"whole drum {drum_whole}, objective in frame {objective_visible}, plate {visible:.1%} visible"),
        ("B · Lit negative", 195 <= lit <= 210 and 235 <= margin <= 250 and lit_rgb[2] > lit_rgb[0],
         f"field luma {lit:.0f}, RGB {tuple(lit_rgb)}, margin {margin:.0f}"),
        hierarchy,
        ("B · Liner", liner_peak <= 200, f"peak {liner_peak} beyond one bulb diameter ({diameter:.0f} px)"),
    ]
    if "box_lining" in seated:
        lining = polygon_mask(b.size, seated["box_lining"]).filter(ImageFilter.MinFilter(3))
        empty = ImageStat.Stat(gray_b, lining).median[0]
        lining_cdf = list(accumulate(gray_b.histogram(mask=lining)))
        lining_p95 = next(i for i, count in enumerate(lining_cdf) if count >= 0.95 * lining_cdf[-1])
        rows.append(("B · Empty box", lining_p95 <= 150 and lit - empty >= 50,
                     f"median {empty}, P95 {lining_p95}, {lit - empty:.0f} below field"))
    if "oxford_letter_height" in seated:
        letter_height = seated["oxford_letter_height"]
        rows.append(("B · Oxford engraving", 14 <= letter_height <= 18,
                     f"{letter_height:.1f} px; inspect the filled serif capitals"))
    if "slab_front" in seated:
        sides = [ImageStat.Stat(gray_b, polygon_mask(b.size, seated[key])).median[0]
                 for key in ("slab_front", "slab_right")]
        rows.append(("B · Iron slab sides", all(20 <= side <= 45 for side in sides),
                     f"front {sides[0]}, right {sides[1]} luma; margin {margin:.0f}"))
    return rows + lamp_rows(gray_b, seated.get("lamp_inside"), "B") + lit_plate_rows(
        b, gray_b, seated, objective, surfaces_path)


def channels(values):
    return ", ".join(f"{value:.1f}" for value in values)


def ledger_values(rgb, regions):
    gray = rgb.convert("L", (0.2126, 0.7152, 0.0722, 0))
    background = gray.filter(ImageFilter.GaussianBlur(3))
    ink = ImageChops.subtract(background, gray)
    levels = [band.filter(ImageFilter.GaussianBlur(5)) for band in (*rgb.split(), gray)]
    values = []
    for name in ("left_page", "right_page"):
        mask = inset_polygon(rgb.size, regions[name], 8)
        r, g, b, luma = (percentile(band, mask, 0.90) for band in levels)
        contrast = percentile(ink, mask, 0.95) / luma
        values.append((max(r, g, b), luma, contrast))
    return values


def ledger_row(rgb, regions, pose, reference):
    values = ledger_values(rgb, regions)
    lighting = all(150 <= channel <= 175 and 135 <= luma <= 160 for channel, luma, _ in values)
    detail = ", ".join(f"channel {channel}, luma {luma}" for channel, luma, _ in values)
    if reference is None:
        return (f"{pose} · Page substrate", lighting, detail)
    ratios = [current[2] / baseline[2] for current, baseline in zip(values, reference)]
    return (f"{pose} · Page substrate and ink", lighting and min(ratios) >= 0.90,
            f"{detail}; local ink contrast left/right {ratios[0]:.0%}/{ratios[1]:.0%} of v18")


def box_rows(gray, regions):
    detail = ImageChops.subtract(gray, gray.filter(ImageFilter.GaussianBlur(4)), offset=128)
    front, side, lid, joint = (inset_polygon(gray.size, regions[f"box_{name}"], inset)
                               for name, inset in (("front", 5), ("side", 2), ("lid", 5), ("joint", 1)))
    spreads = [percentile(detail, mask, 0.95) - percentile(detail, mask, 0.05)
               for mask in (front, side, lid)]
    front_level, joint_level = (ImageStat.Stat(gray, mask).median[0] for mask in (front, joint))
    corners = regions["box_front"]
    height = round((math.dist(corners[0], corners[3]) + math.dist(corners[1], corners[2])) / 2)
    face = rectify(gray, corners, (160, height))
    profile = [ImageStat.Stat(face.crop((24, y, 136, y + 1))).median[0] for y in range(height)]
    unworn = median(profile[-9:-5])
    wear = [level - unworn for level in reversed(profile[-4:])]
    width = next((index for index, gain in enumerate(wear) if gain < 10), len(wear))
    return [
        ("A · Box grain", all(8 <= spread <= 20 for spread in spreads),
         f"front / side / lid high-pass P95–P05 {spreads}; inspect grain direction"),
        ("A · Finger joint end grain", joint_level < front_level,
         f"joint {joint_level}, front face {front_level} luma"),
        ("A · Box edge wear", 2 <= width <= 3 and max(wear[:width]) <= 25,
         f"front edge {width} px, gains {wear} luma from the edge inward"),
    ]


def lit_plate_rows(rgb, gray, seated, objective, surfaces_path):
    corners = seated["plate_top"]
    project = drum_plate_projection(rgb.size, corners)

    def region(x0, z0, x1, z1, y=0):
        points = [project(x, z, y) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))]
        return ImageChops.subtract(polygon_mask(rgb.size, points), objective)

    field_mask = region(-0.079, -0.079, 0.079, 0.079)
    field_stat = ImageStat.Stat(gray, field_mask)
    field = field_stat.median[0]
    plate = ImageStat.Stat(rgb, field_mask).mean
    thickness = seated.get("plate_thickness", 0.00145)
    opal = ImageStat.Stat(gray, region(-0.060, 0.0807, 0.060, 0.0863, -thickness)).mean[0]
    moon = ImageStat.Stat(gray, region(-0.008, -0.008, 0.008, 0.008)).mean[0] - field
    corona, chroma, fade, field_gradient, reflection_area, reflection_peak, rebate_width, rebate_delta = \
        plate_finish(rgb, gray, corners)
    edge_corners = [project(x, 0.080, y) for x, y in
                    ((-0.071, -thickness), (0.071, -thickness), (0.071, 0), (-0.071, 0))]
    edge_level, edge_width, glint, edge_rgb = glass_edge(rgb, gray, edge_corners)
    glow = plate_glow_width(gray, [project(x, -0.087, -thickness) for x in (-0.040, 0.040)])
    contrast = field_stat.stddev[0]
    value_order = ("Plate value order and contrast", None if contrast >= 12 else False,
                   f"RGB {channels(plate)}, luma SD {contrast:.1f}, broad-surface projections unavailable")
    low_pass = []
    if "broad_surfaces" in seated:
        try:
            surfaces = load_companion(surfaces_path)
        except FileNotFoundError:
            value_order = ("Plate value order and contrast", False, f"missing {surfaces_path.name}")
        else:
            gray_surfaces = surfaces.convert("L", (0.2126, 0.7152, 0.0722, 0))
            values = broad_surface_values(gray_surfaces, seated["broad_surfaces"])
            name, rival_luma = max(values.items(), key=lambda item: item[1])
            coverage = field_mask.histogram()[255] / (gray.width * gray.height)
            gap = field - rival_luma
            value_order = ("Plate value order and contrast", contrast >= 12 and coverage > 0.01 and gap >= 25,
                           f"luma SD {contrast:.1f}, plate {coverage:.1%} of frame at {field:.0f}, "
                           f"{name} at {rival_luma:.0f}, gap {gap:+.1f} (≥25)")
            if "bench_occluders" in seated:
                low_field = ImageChops.subtract(
                    inset_polygon(gray.size, corners, 16), ImageChops.lighter(
                        objective, region(-0.022, -0.022, 0.022, 0.022)))
                light_box = polygon_mask(gray.size, seated["light_box"])
                low_pass.append(broad_light_row(gray_surfaces, low_field, seated, light_box))
    return [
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
        value_order,
    ] + low_pass


def opening_rows(rgb, data, diffuse_path):
    width, height = rgb.size
    # Display-referred Rec. 709 luma in the same 0–255 units as the capture.
    gray = rgb.convert("L", (0.2126, 0.7152, 0.0722, 0))
    masks = {name: polygon_mask(rgb.size, data["regions"][name]) for name in (
        "plate_field", "ledger_page", "lit_wood", "falloff_wood", "lamp_enamel", "lamp_arm",
        "lamp_stem", "lamp_foot", "left_page", "right_page", "drum", "lever",
    )}
    frame_dark = below_eight(gray)
    means = {name: ImageStat.Stat(rgb, mask).mean for name, mask in masks.items()}
    luma = {name: ImageStat.Stat(gray, mask).mean[0] for name, mask in masks.items()}
    page, wood = (means[name] for name in ("ledger_page", "lit_wood"))
    level = luma["lit_wood"]
    falloff = pool_falloff(gray, data["lamp_pool_edge"], level)
    highlight, ripple = enamel_highlight(rgb, gray, masks["lamp_enamel"])
    arm_shadow, arm_highlight = brass_levels(rgb, masks["lamp_arm"])
    bright_dust = isolated_lights(gray)
    left_page, right_page = luma["left_page"], luma["right_page"]
    interactables = {label: luma[region] for label, region in (
        ("plate", "plate_field"), ("drum", "drum"),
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

    rows = opening_stage_rows(rgb, data, diffuse_path) + lamp_rows(gray, data.get("lamp_inside"), "A") + [
        ("Lamp", highlight >= 10 and ripple <= 3 and 60 <= arm_shadow <= 110 and arm_highlight >= arm_shadow + 10,
         f"enamel highlight +{highlight}, ripple {ripple:.1f} levels, "
         f"arm luma {arm_shadow:.1f} / {arm_highlight:.1f}, stem RGB {channels(means['lamp_stem'])}, "
         f"foot RGB {channels(means['lamp_foot'])}"),
        ("Dust", data["dust"] == 0 and bright_dust == 0,
         f"{bright_dust} isolated bright pixels, {data['dust']} dust emitters"),
        ("Oak falloff", hue_delta <= 6 and luma["falloff_wood"] < level,
         f"lit hue {lit_hue:.1f}°, dim hue {dim_hue:.1f}°, dim RGB {channels(means['falloff_wood'])}"),
        ("Interactables above black", all(value >= 8 for value in interactables.values()),
         ", ".join(f"{name} {value:.1f}" for name, value in interactables.items())),
        ("Frame darkness", 0.35 <= frame_dark <= 0.55, f"{frame_dark:.1%} of frame under 8"),
        ("Lamp pool edge", falloff >= 150, f"{falloff:.1f} px from 90% to 10% of luma {level:.1f}"),
        ("Staging", 0.40 <= machine_width <= 0.55 and abs(centre) <= 0.10 and 25 <= pitch <= 35
         and black_band <= 0.20 and shade_in_frame and data["lamp_left_rear"],
         f"machine {machine_width:.1%} wide, centre {centre:+.1%}, pitch {pitch:.1f}°, "
         f"black band {black_band:.1%}, shade in frame {shade_in_frame}, left rear {data['lamp_left_rear']}"),
        ("Plate at rest", data["plate_at_rest"] and data["stage_empty"]
         and data["plate_box"][2] < width / 2 and data["plate_box"][3] > height / 2,
         f"in box {data['plate_at_rest']}, stage empty {data['stage_empty']}"),
    ]
    if "box_front" not in data["regions"]:
        rows.append(("Ledger pages", all(150 <= value <= 190 for value in (left_page, right_page))
                     and 150 <= max(page) <= 190 and page[0] > page[2],
                     f"left luma {left_page:.1f}, right luma {right_page:.1f}, spread RGB {channels(page)}"))
    return rows


def print_rows(rows):
    print("| Check | Result | Measured |\n| --- | --- | --- |")
    for label, passed, measured in rows:
        result = "VISUAL" if passed is None else "PASS" if passed else "FAIL"
        print(f"| {label} | {result} | {measured} |")
    return 0 if all(passed is not False for _, passed, _ in rows) else 1


def load_companion(path):
    with Image.open(path) as source:
        return source.convert("RGB")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path, nargs="?", help="measure the opening frame")
    parser.add_argument("regions", type=Path, nargs="?",
                        help="defaults to bench-wide.regions.json beside the image")
    parser.add_argument("--drum", type=Path, help="measure the seated plate in the drum frame")
    parser.add_argument("--reference", type=Path, help="v18 capture directory for ledger contrast")
    args = parser.parse_args()
    if not (args.image or args.drum):
        parser.error("provide an opening image, a --drum image, or both")

    def load_frame(path, sidecar, name):
        with Image.open(path) as source:
            rgb = source.convert("RGB")
        data = json.loads((sidecar or path.with_suffix(".regions.json")).read_text())
        if rgb.size != (1920, 1080) or list(rgb.size) != data["size"]:
            parser.error(f"frame {name} and its projections must both be 1920×1080")
        return rgb, data

    rows = []
    if args.image:
        rgb, data = load_frame(args.image, args.regions, "A")
        rows.extend(opening_rows(rgb, data, args.image.with_name("bench-stage-diffuse.png")))
        if "box_front" in data["regions"]:
            reference = None
            if args.reference:
                baseline, projection = load_frame(args.reference / "bench-wide.png", None, "v18 A")
                reference = ledger_values(baseline, projection["regions"])
            rows.append(ledger_row(rgb, data["regions"], "A", reference))
            gray = rgb.convert("L", (0.2126, 0.7152, 0.0722, 0))
            rows.extend(box_rows(gray, data["regions"]))
    if args.drum:
        rgb, data = load_frame(args.drum, None, "B")
        rows.extend(seated_stage_rows(rgb, data, args.drum.with_name("drum-surfaces.png")))
        if "left_page" in data:
            reference = None
            if args.reference:
                baseline, _ = load_frame(args.reference / "drum-plate.png", None, "v18 B")
                reference = ledger_values(baseline, data)
            rows.append(ledger_row(rgb, data, "B", reference))
    return print_rows(rows)


if __name__ == "__main__":
    raise SystemExit(main())
