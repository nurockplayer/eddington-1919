"""Queue this driver under tachi-run --heavy --host for the Act IV stills."""

import json
import shlex
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageStat


LANE = Path("v3/acts/act4_darkroom")
CAPTURE = LANE / "capture_room.gd"
ROOT = Path(__file__).resolve().parents[3]
COLORS = ["#ceb068", "#5aaca9", "#905db5", "#a3735a", "#68a0ca"]


def capture(project, target, commit, settings):
    command = [
        sys.executable, str(ROOT / "tools/windowed_capture.py"),
        "--project", str(project), "--settings", str(settings),
        "--wall-seconds", "360", "--first-frame-seconds", "90",
        "--engine-arg=--resolution", "--engine-arg=1920x1080", "--engine-arg=--disable-vsync",
        "--expect", "2:*.png", "--expect", "1:regions.json", "--expect", "1:index.md",
        str(target), f"res://{CAPTURE}", "--", commit,
    ]
    result = subprocess.check_output(command, text=True)
    return Path(result.strip().splitlines()[-1])


def rgb_delta(before, after):
    red, green, blue = ImageChops.difference(before, after).split()
    return ImageChops.lighter(ImageChops.lighter(red, green), blue)


def measure(before, after, approved, shot, acceptance, polygons):
    size = (1920, 1080)
    main = Image.open(before / f"{shot}.png").convert("RGB")
    candidate = Image.open(after / f"{shot}.png").convert("RGB")
    prior = Image.open(approved / f"{shot}.png").convert("RGB")
    delta = rgb_delta(main, candidate)
    changed = delta.point(lambda value: 255 if value > 2 else 0)
    union = Image.new("L", size)
    regions = Image.new("RGB", size)
    masks = {}
    for (name, outlines), color in zip(polygons.items(), COLORS, strict=True):
        mask = Image.new("L", size)
        drawing = ImageDraw.Draw(mask)
        for outline in outlines:
            if outline:
                drawing.polygon([tuple(point) for point in outline], fill=255)
        mask = mask.filter(ImageFilter.MaxFilter(13))
        union = ImageChops.lighter(union, mask)
        regions.paste(color, (0, 0), mask)
        masks[name] = mask
    masks["Outside all regions"] = ImageChops.invert(union)
    rows = []
    for name, mask in masks.items():
        pixels = mask.histogram()[255]
        if pixels == 0:
            rows.append(f"| {name} | 0 | 0 | — | — | — |")
            continue
        maximum = ImageStat.Stat(delta, mask).extrema[0][1]
        count = ImageChops.multiply(changed, mask).histogram()[255]
        base_luma = ImageStat.Stat(main.convert("L"), mask).mean[0]
        new_luma = ImageStat.Stat(candidate.convert("L"), mask).mean[0]
        rows.append(f"| {name} | {pixels} | {count} | {maximum} | {base_luma:.1f} | {new_luma:.1f} |")
    changed.save(acceptance / f"{shot}-diff.png")
    regions.save(acceptance / f"{shot}-regions.png")
    prior_delta = rgb_delta(prior, candidate)
    if shot == "bench-entry":
        prior_delta = ImageChops.multiply(prior_delta, ImageChops.invert(masks["Bulb and filament"]))
    protected = prior_delta.point(lambda value: 255 if value > 2 else 0).histogram()[255]
    notes = [f"Against the accepted PR frame, max protected Δ {prior_delta.getextrema()[1]}, "
             f"{protected} protected pixels above two levels."]
    if shot == "bench-entry":
        patch = (255, 335, 321, 406)
        patch_delta = delta.crop(patch)
        patch_count = patch_delta.point(lambda value: 255 if value > 2 else 0).histogram()[255]
        lumas = [ImageStat.Stat(frame.crop(patch).convert("L")).mean[0]
                 for frame in (main, prior, candidate)]
        notes.append(f"Bulb patch x=255–320, y=335–405. Mean luma {lumas[0]:.1f} main, "
                     f"{lumas[1]:.1f} prior PR, {lumas[2]:.1f} candidate. "
                     f"Against main, max Δ {patch_delta.getextrema()[1]}, "
                     f"{patch_count} pixels above two levels.")
        protected += patch_count
    return rows, notes, protected + ImageChops.multiply(changed, masks["Outside all regions"]).histogram()[255]


def main():
    base, head, scratch, acceptance, approved = sys.argv[1:]
    scratch, acceptance, approved = Path(scratch), Path(acceptance), Path(approved)
    if subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip() != head:
        raise RuntimeError("Act IV candidate checkout moved before capture")
    baseline = scratch / "main-checkout"
    settings = scratch / "settings.cfg"
    settings.write_text("[ui]\n\nlanguage=\"en\"\n", encoding="utf-8")
    git = ["git", "-C", str(ROOT), "worktree"]
    subprocess.run([*git, "add", "--detach", str(baseline), base], check=True)
    try:
        shutil.copyfile(ROOT / CAPTURE, baseline / CAPTURE)
        before = capture(baseline, scratch / "main", base, settings)
        after = capture(ROOT, scratch / "candidate", head, settings)
    finally:
        subprocess.run([*git, "remove", "--force", str(baseline)], check=True)

    acceptance.mkdir(parents=True, exist_ok=True)
    now = datetime.now(ZoneInfo("Asia/Tokyo")).strftime("%Y-%m-%d %H:%M %Z")
    polygons = json.loads((before / "regions.json").read_text(encoding="utf-8"))
    outliers = 0
    with (acceptance / "index.md").open("w", encoding="utf-8") as receipt:
        print(f"# Act IV · Room comparison\n\n{now}\n", file=receipt)
        print(f"Comparison: `{shlex.join([sys.executable, *sys.argv])}`\n", file=receipt)
        print(f"Main `{base}` [capture receipt](<{before / 'index.md'}>)", file=receipt)
        print(f"Candidate `{head}` [capture receipt](<{after / 'index.md'}>)", file=receipt)
        print(f"Accepted prior PR [capture receipt](<{approved / 'index.md'}>)\n", file=receipt)
        print("1920×1080 · fixed 60 fps · en · text scale 1 · reduced motion off. "
              "Region masks come from projected prop bounds with a 6 px margin. "
              "White pixels in the diff exceeded 2 levels in at least one RGB channel.", file=receipt)
        print("\nRegion colours: " + ", ".join(f"{name} {color}" for name, color in
              zip(polygons["bench-entry"], COLORS, strict=True)), file=receipt)
        for shot in ("bench-entry", "ledger"):
            rows, notes, outside = measure(before, after, approved, shot, acceptance, polygons[shot])
            outliers += outside
            print(f"\n## {shot}\n\n[Main](<{before / (shot + '.png')}>) · "
                  f"[Candidate](<{after / (shot + '.png')}>) · [Diff]({shot}-diff.png) · "
                  f"[Regions]({shot}-regions.png)\n", file=receipt)
            print("| Region | Pixels | Δ > 2 | Max Δ | Main luma | Candidate luma |", file=receipt)
            print("| --- | ---: | ---: | ---: | ---: | ---: |", file=receipt)
            print(*rows, sep="\n", file=receipt)
            print("", *notes, sep="\n", file=receipt)
    print(f"{acceptance / 'index.md'} · {outliers} comparison outliers exceeded 2 RGB levels")
    return int(outliers != 0)


if __name__ == "__main__":
    sys.exit(main())
