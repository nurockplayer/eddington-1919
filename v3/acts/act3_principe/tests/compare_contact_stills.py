"""Measure the v2 contact wides and compare the accepted #1025 frames."""

import argparse
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageStat


# The foreground pass clears to black. project.godot sets the viewport default to RGB8 (13, 15, 20).
CLEAR_COLORS = ((0, 0, 0), (13, 15, 20))


def rgb(path):
    return Image.open(path).convert("RGB")


def mean(frame, box):
    x, y, w, h = box
    return ImageStat.Stat(frame.crop((x, y, x + w, y + h))).mean


def levels(color):
    return " / ".join(f"{level:.1f}" for level in color)


def luma(color):
    return sum(level * weight for level, weight in zip(color, (0.2126, 0.7152, 0.0722)))


def within(actual, target, tolerance):
    return all(abs(level - goal) <= tolerance for level, goal in zip(actual, target))


def occupied(channel):
    return channel.point(lambda value: 255 if value else 0)


def max_channel_delta(first, second):
    red, green, blue = ImageChops.difference(first, second).split()
    return ImageChops.lighter(ImageChops.lighter(red, green), blue)


def protected_changes(before, after, old_mask, new_mask, revealed_reference, limit):
    if not before.size == after.size == old_mask.size == new_mask.size == revealed_reference.size:
        raise ValueError("Protected stills, foreground passes and reveal reference must have matching dimensions")
    delta = max_channel_delta(before, after)
    old_red, old_green, _ = old_mask.split()
    new_red, new_green, _ = new_mask.split()
    # Red identifies hardware in each pass. White scenery remains protected.
    installed = occupied(ImageChops.subtract(new_red, new_green))
    removed = ImageChops.subtract(occupied(ImageChops.subtract(old_red, old_green)), installed)
    revealed_clear = 0
    for color in CLEAR_COLORS:
        distance = max_channel_delta(after, Image.new("RGB", after.size, color))
        revealed_clear += distance.histogram(mask=removed)[0]
    revealed_delta = max_channel_delta(after, revealed_reference).histogram(mask=removed)
    inside_installed = delta.histogram(mask=installed)
    inside_removed = delta.histogram(mask=removed)
    outside = ImageChops.multiply(delta, ImageChops.invert(ImageChops.lighter(installed, removed)))
    counts = outside.histogram()
    return (sum(inside_installed[1:]), sum(inside_removed[1:]), sum(counts[1:]),
            sum(counts[limit + 1:]), outside.getextrema()[1], revealed_clear, sum(revealed_delta[limit + 1:]))


def foreground_mask(directory, name):
    return occupied(rgb(directory / f"{name}.png").getchannel("R"))


def check_foreground_visibility(old, new, checks):
    centres = {
        name: (int(x), int(y))
        for name, x, y in (line.split() for line in (new / "eclipse-centres.txt").read_text().splitlines())
    }
    wide_regions = (
        (320, 830, 1200, 910),  # Opening, lid, seam and peak region.
        (60, 850, 220, 909), (1150, 850, 1300, 902),  # Bank flanks.
        (60, 700, 220, 730), (800, 150, 1100, 350),  # Under deck and contact sky.
    )
    for frame in sorted(new.glob("*.png")):
        name = frame.stem
        baseline_name = name.replace("cloud-wide-thinnest", "cloud-wide-clear").replace(
            "cloud-glance-thinnest", "cloud-glance-clear"
        )
        added = ImageChops.subtract(foreground_mask(new, name), foreground_mask(old, baseline_name))
        if name not in centres:
            checks[f"{name} retains the sea outlook"] = added.getbbox() is None
            continue
        x, y = centres[name]
        regions = [(x - 48, y - 48, x + 49, y + 49)]
        if name.startswith("contacts-") or name == "totality-wide":
            regions.extend(wide_regions)
        checks[f"{name} retains visible eclipse and contact samples"] = all(
            added.crop(region).getbbox() is None for region in regions
        )


def check_c2_motion(attempt, checks, lines):
    sky = {}
    frames = []
    panel = []
    for number in range(480, 1141):
        frame = rgb(attempt / "c2-motion" / f"{number:04d}.png")
        sky[number] = sum(mean(frame, (800, 150, 300, 200))) / 3
        if number <= 720:
            frames.append(sum(ImageStat.Stat(frame).mean) / 3)
            panel.append(mean(frame, (1200, 100, 400, 150)))

    frame_step = max(abs(a - b) for a, b in zip(frames, frames[1:]))
    sky_step = max(abs(sky[n] - sky[n - 1]) for n in range(481, 721))
    panel_step = max(abs(a - b) for before, after in zip(panel, panel[1:]) for a, b in zip(before, after))
    minimum = min(sky, key=sky.get)
    seconds = [sky[n] for n in range(600, 1141, 60)]
    lines += ["", f"C2 motion at 60 fps · largest frame / sky / panel channel step: "
              f"{frame_step:.2f} / {sky_step:.2f} / {panel_step:.2f}.",
              f"Sky minimum {sky[minimum]:.2f} at C2{(minimum - 600) / 60:+.3f} s. "
              f"C2 through +9 s by second: {levels(seconds)}."]
    checks["C2 frame mean step ≤ 1.0 from −2 to +2 s"] = frame_step <= 1.0
    checks["C2 sky-box step ≤ 1.5 from −2 to +2 s"] = sky_step <= 1.5
    checks["C2 panel step ≤ 2 per channel from −2 to +2 s"] = panel_step <= 2
    checks["C2 sky minimum is 17–23 and within 0.25 s of contact"] = (
        17 <= sky[minimum] <= 23 and abs(minimum - 600) <= 15
    )
    if not checks["C2 sky minimum is 17–23 and within 0.25 s of contact"]:
        print(f"FAIL · C2 sky minimum {sky[minimum]:.2f} at c2-motion/{minimum:04d}.png")
    checks["C2 sky rises to 32 at +9 s at up to 3 levels per second"] = (
        round(seconds[-1]) == 32 and all(0 <= b - a <= 3 for a, b in zip(seconds, seconds[1:]))
    )
    drawdown_limit = 0.14
    # Allow a small bounce from the contact frame before the post-contact trough.
    # Once the sky rises from a later trough, keep it even for a small rise.
    rise_start = min(600, minimum)
    for number in range(rise_start + 1, minimum + 1):
        rise = sky[number] - sky[rise_start]
        if rise > drawdown_limit or (rise_start > 600 and rise > 0):
            break
        if rise < 0:
            rise_start = number

    peak = sky[rise_start]
    violation = ""
    allow_peak_reset = abs(sky[rise_start] - sky[600]) <= 0.01
    for number in range(rise_start + 1, 1141):
        step = sky[number] - sky[number - 1]
        # A second upswing ends the allowance for the initial contact bounce.
        if step > 0 and sky[number - 1] < peak:
            allow_peak_reset = False
        if (allow_peak_reset and number <= minimum and sky[number] < sky[rise_start]
                and peak - sky[rise_start] <= drawdown_limit):
            peak = sky[rise_start]
            allow_peak_reset = False
        peak = max(peak, sky[number])
        drop = peak - sky[number]
        # Time the recovery from the measured minimum, independently of drawdown.
        second_rise = sky[number] - sky[max(minimum, number - 60)] if number > minimum else 0
        if drop > drawdown_limit or step > 0.30 or second_rise > 3:
            violation = (f" at c2-motion/{number:04d}.png "
                         f"(drawdown {drop:.3f}, frame rise {step:.3f}, last second rise {second_rise:.3f})")
            break
    label = "C2 sky drawdown ≤ 0.14, frame rise ≤ 0.30 and rolling second rise ≤ 3"
    checks[label + violation] = not violation
    if violation:
        print(f"FAIL · {label}{violation}")


def check_c3_motion(attempt, checks, lines):
    motion = attempt / "c3-motion"
    centres = [tuple(map(int, line.split())) for line in (motion / "sun-centres.txt").read_text().splitlines()]
    frames, sky, panel, bank, bar = [], [], [], [], []
    for number in range(180, 601):
        frame = rgb(motion / f"{number:04d}.png")
        sun_mask = Image.new("L", frame.size, 255)
        x, y = centres[number]
        ImageDraw.Draw(sun_mask).ellipse((x - 40, y - 40, x + 40, y + 40), fill=0)
        sky_box = (800, 150, 1100, 350)
        sky.append(sum(ImageStat.Stat(frame.crop(sky_box), sun_mask.crop(sky_box)).mean) / 3)
        if number <= 480:
            frames.append(sum(ImageStat.Stat(frame, sun_mask).mean) / 3)
            panel.append(mean(frame, (1200, 100, 400, 150)))
        left = luma(mean(frame, (60, 850, 160, 40)))
        right = luma(mean(frame, (1150, 850, 150, 40)))
        bank.append((left, right))
        bar.append(max(left - luma(mean(frame, (340, 850, 400, 40))),
                       right - luma(mean(frame, (740, 850, 400, 40)))))

    frame_step = max(abs(a - b) for a, b in zip(frames, frames[1:]))
    sky_steps = [b - a for a, b in zip(sky, sky[1:])]
    sky_step = max(map(abs, sky_steps[:300]))
    peak_frame = max(range(121, len(sky)), key=lambda frame: sky_steps[frame - 1])
    tail_change = sum(map(abs, sky_steps[252:270]))
    panel_step = max(abs(a - b) for before, after in zip(panel, panel[1:]) for a, b in zip(before, after))
    overshoot = max(level - target for sides in bank for level, target in zip(sides, bank[240]))
    lines += ["", f"C3 motion at 60 fps · largest frame / sky / panel channel step: "
              f"{frame_step:.2f} / {sky_step:.2f} / {panel_step:.2f}.",
              f"Sky at C3−1 frame, C3, +1 s, +2 s and +2.5 s: "
              f"{levels([sky[119], sky[120], sky[180], sky[240], sky[270]])}.",
              f"Largest sky rise per frame at +{(peak_frame - 120) / 60:.3f} s. "
              f"Sky change over +2.2 to +2.5 s: {tail_change:.2f}. "
              f"Sky from +2.5 to +5 s: {min(sky[270:]):.2f}–{max(sky[270:]):.2f}.",
              f"Largest bank overshoot and opening-side darkening: {overshoot:.2f} / {max(bar):.2f}."]
    checks["C3 frame mean step ≤ 1.0 from −2 to +3 s"] = frame_step <= 1.0
    checks["C3 sky-box step ≤ 1.5 from −2 to +3 s"] = sky_step <= 1.5
    checks["C3 panel step ≤ 2 per channel from −2 to +3 s"] = panel_step <= 2
    checks["C3 sky within 1.5 at contact"] = abs(sky_steps[119]) <= 1.5
    checks["C3 sky 49–54 at +1 s, 68–73 at +2 s and 75 ±1 from +2.5 s on"] = (
        49 <= sky[180] <= 54 and 68 <= sky[240] <= 73 and all(74 <= level <= 76 for level in sky[270:])
    )
    checks["C3 largest sky rise per frame from +0.8 to +1.7 s"] = 168 <= peak_frame <= 222
    checks["C3 sky changes by less than 2 levels from +2.2 to +2.5 s"] = tail_change < 2
    checks["C3 far bank overshoot ≤ 5 against +2 s"] = overshoot <= 5
    checks["C3 bank around the opening darker than its flank by at most 6"] = max(bar) <= 6


def check_plate_changing(attempt, checks, receipt=""):
    for name in ("plate-changing", "plate-changing-totality"):
        path = attempt / f"{name}.png"
        if path.is_file():
            frame = rgb(path)
            panel = luma(mean(frame, (290, 600, 180, 280)))
            canvas = luma(mean(frame, (1600, 400, 300, 200)))
            checks[f"{name} panel luma {panel:.2f} ≥ canvas luma {canvas:.2f}"] = panel >= canvas
        elif f"{name}.png" in receipt:
            checks[f"{name}.png missing from capture"] = False


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("attempt", type=Path)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("receipt", type=Path)
    parser.add_argument("--foreground-masks", nargs=3, type=Path, metavar=("BEFORE", "AFTER", "REVEAL_REFERENCE"))
    args = parser.parse_args()
    attempt, baseline, receipt = args.attempt, args.baseline, args.receipt
    boxes = [(820, 884, 60, 14), (60, 860, 160, 30), (1150, 860, 150, 30), (60, 700, 160, 30)]
    lines = [
        "## Contact sky measurements",
        "",
        f"Baseline · `{baseline}`",
        "",
        "| Wide | Opening RGB | Left bank RGB | Right bank RGB | Under deck RGB |",
        "| --- | --- | --- | --- | --- |",
    ]
    means = {}
    opening_targets = {
        "c2--75": (157, 154, 146), "c2--20": (145, 143, 137),
        "c2--1": (46, 45, 43), "c3-+2.0": (98, 97, 93),
    }
    pale_rows = ["", "| Wide | Left side Δ RGB | Right side Δ RGB | Above opening Δ RGB | Strip peak |",
                 "| --- | --- | --- | --- | ---: |"]
    edge_rows = ["", "| Sunlit wide | Row 908 Δ luma from bank | Largest opening step (rows 901–909) |",
                 "| --- | ---: | ---: |"]
    checks = {}
    indices = (attempt / "index.md", receipt)
    receipt_text = "\n".join(index.read_text(encoding="utf-8") for index in indices if index.exists())
    check_plate_changing(attempt, checks, receipt_text)
    for time in ("c2--150", "c2--75", "c2--20", "c2--1", "c2-+1", "c2-+3", "c2-+9",
                 "c3--0.2", "c3-+0.2", "c3-+2.0"):
        frame = rgb(attempt / f"contacts-{time}.png")
        means[time] = [mean(frame, box) for box in boxes]
        lines.append("| " + " | ".join([time, *map(levels, means[time])]) + " |")
        if time in opening_targets or time == "c3-+0.2":
            # Measure the opening relative to the bank at the same height.
            # At C2−75 the bank itself steps down where the Atlantic begins.
            excess = [luma(mean(frame, (840, y, 41, 1))) - luma(mean(frame, (60, y, 160, 1)))
                      for y in range(901, 910)]
            last_row = abs(excess[-2])
            max_step = max(abs(a - b) for a, b in zip(excess, excess[1:]))
            edge_rows.append(f"| {time} | {last_row:.2f} | {max_step:.2f} |")
            checks[f"8 · {time} last sky row within 6 luma of bank and opening steps ≤ 8"] = (
                frame.size == (1920, 1080) and last_row <= 6 and max_step <= 8
            )
        if time in opening_targets:
            bank = mean(frame, (60, 888, 160, 14))
            left = [a - b for a, b in zip(mean(frame, (330, 888, 400, 14)), bank)]
            right = [a - b for a, b in zip(mean(frame, (1050, 888, 150, 14)), bank)]
            lid = [a - b for a, b in zip(mean(frame, (450, 856, 200, 12)), mean(frame, (60, 856, 160, 12)))]
            # Include the full projected strip footprint in the contact wide.
            peak = max(high for _, high in frame.crop((320, 830, 1200, 910)).getextrema())
            pale_rows.append(f"| {time} | {levels(left)} | {levels(right)} | {levels(lid)} | {peak} |")
            checks[f"1 · {time} sides within −2 to +6 RGB levels of bank"] = all(-2 <= d <= 6 for d in left + right)
            checks[f"2 · {time} above the opening within 3 RGB levels of bank"] = within(lid, (0, 0, 0), 3)
            checks[f"3 · {time} opening within 8 RGB levels and peak ≤ 235"] = (
                within(means[time][0], opening_targets[time], 8) and peak <= 235
            )

    lines += pale_rows + edge_rows
    ingress = [rgb(attempt / f"contacts-c2-{frame}.png") for frame in ("before", "at")]
    before, at = [luma(mean(frame, (840, 908, 41, 1))) - luma(mean(frame, (60, 908, 160, 1)))
                  for frame in ingress]
    jump = abs(at - before)
    lines += ["", f"C2 row 908 opening luma relative to the bank goes from {before:+.2f} to {at:+.2f} "
              f"in one 60 fps frame (step {jump:.2f})."]
    checks["C2 opening edge changes by at most 8 luma in one frame"] = jump <= 8

    targets = {
        "c2--1": [(27, 28, 32), (27, 28, 32), (16, 19, 22)],
        "c3-+2.0": [(64, 67, 74), (64, 67, 74), (44, 48, 54)],
    }
    for time, target in targets.items():
        checks[f"4 · {time} bank boxes within 8 RGB levels"] = all(
            within(actual, goal, 8) for actual, goal in zip(means[time][1:], target)
        )
    for egress in ("+0.2", "+2.0"):
        opening, left, right, _ = means[f"c3-{egress}"]
        contrast = luma(opening) - max(luma(left), luma(right))
        checks[f"C3{egress} opening at least 20 luma levels above both banks"] = contrast >= 20

    # Well below the horizon strip, the sea outlook samples open water.
    sea_box = (820, 590, 280, 80)
    before, centre, after = [
        mean(rgb(attempt / f"contacts-sea-c3-{frame:+d}.png"), sea_box) for frame in (-1, 0, 1)
    ]
    sea_jump = max(abs(level - other) for adjacent in (before, after) for level, other in zip(centre, adjacent))
    lines += ["", f"C3+1 sea RGB, one frame apart: {levels(before)} → {levels(centre)} → {levels(after)}."]
    checks[f"C3+1 sea jump at most 3 RGB levels per frame (measured {sea_jump:.2f})"] = sea_jump <= 3
    checks["C2−1 to C2+1 bank change at most 10 RGB levels"] = all(
        abs(before - after) <= 10
        for first, second in zip(means["c2--1"][1:3], means["c2-+1"][1:3])
        for before, after in zip(first, second)
    )
    reds = [means[time][0][0] for time in ("c2--1", "c2-+1", "c2-+3", "c2-+9")]
    checks["5 · C2−1 to +9 opening red rises at every step and ends within 146 ± 8"] = (
        all(a < b for a, b in zip(reds, reds[1:])) and abs(reds[-1] - 146) <= 8
    )

    lines += ["", "The sea outlook may differ by one level per channel. Overlap counts in the new-rig column.",
              "", "| Protected still | Inside new rig | Inside removed hardware only | Outside both | Outside over limit | Max outside RGB delta | Clear pixels revealed | Reveal mismatches |",
              "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"]
    accepted = ["storm-daylight-wide", "c2-wide-+9", "c2-plus-09", "c3-wide--0.2",
                "totality-wide", "totality-glance", "totality-late-wide", "totality-sea"]
    accepted += [f"cloud-{view}-{cloud}" for view in ("wide", "glance") for cloud in ("clear", "thin", "thick")]
    for name in accepted:
        capture_name = name.replace("cloud-wide-clear", "cloud-wide-thinnest").replace(
            "cloud-glance-clear", "cloud-glance-thinnest"
        )
        before, after = rgb(baseline / f"{name}.png"), rgb(attempt / f"{capture_name}.png")
        if args.foreground_masks:
            old_mask, new_mask, revealed_reference = (
                rgb(args.foreground_masks[0] / f"{name}.png"),
                rgb(args.foreground_masks[1] / f"{capture_name}.png"),
                rgb(args.foreground_masks[2] / f"{capture_name}.png"),
            )
        else:
            old_mask = new_mask = Image.new("RGB", before.size)
            revealed_reference = before
        limit = 1 if name == "totality-sea" else 0
        installed, removed, outside, excessive, max_delta, clear, reveal_mismatches = protected_changes(
            before, after, old_mask, new_mask, revealed_reference, limit
        )
        changed = max(installed + removed + outside, 1)
        lines.append(
            f"| {name} | {installed:,} ({installed / changed:.2%}) | {removed:,} ({removed / changed:.2%}) "
            f"| {outside:,} ({outside / changed:.2%}) | {excessive:,} | {max_delta} | {clear:,} | {reveal_mismatches:,} |"
        )
        checks[f"6 · {name} outside foreground maximum channel delta ≤ {limit}"] = excessive == 0
        if args.foreground_masks:
            checks[f"{name} reveals no clear-color pixels where old hardware was removed"] = clear == 0
            checks[f"{name} matches main scenery behind removed hardware"] = reveal_mismatches == 0
    if args.foreground_masks:
        check_foreground_visibility(*args.foreground_masks[:2], checks)

    for contact, check_motion in (("C2", check_c2_motion), ("C3", check_c3_motion)):
        motion_dir = f"{contact.lower()}-motion"
        if (attempt / motion_dir).exists():
            check_motion(attempt, checks, lines)
        elif any(line.startswith(f"Motion: {contact} ") for index in indices if index.exists()
                 for line in index.read_text(encoding="utf-8").splitlines()):
            label = f"capture receipt records completed {contact} motion but {motion_dir}/ is missing"
            checks[label] = False
            print(f"FAIL · {label}")
        else:
            message = f"{contact} motion: not captured."
            lines += ["", message]
            print(message)
    lines += ["", *(f"- {'PASS' if passed else 'FAIL'} · {label}" for label, passed in checks.items()),
              "- Check 7 requires a first-time viewer of the C2−20 s wide.", ""]
    for index in indices:
        with index.open("a", encoding="utf-8") as file:
            file.write("\n" + "\n".join(lines))
    print(f"Act 3 contact capture: {sum(checks.values())}/{len(checks)} checks passed")
    return 0 if all(checks.values()) else 1


if __name__ == "__main__":
    raise SystemExit(main())
