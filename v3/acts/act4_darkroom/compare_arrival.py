"""Capture the isolated Act IV comparison in one queued host GPU job."""

import csv
import json
import math
import shlex
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from compare_room import rgb_delta


ROOT = Path(__file__).resolve().parents[3]
CAPTURE = Path("v3/acts/act4_darkroom/capture_arrival.gd")
SIZE = (1920, 1080)
FRAMES = range(10, 41)


def capture(project, target, sha, settings):
    command = [sys.executable, str(ROOT / "tools/windowed_capture.py"),
               "--project", str(project), "--settings", str(settings),
               "--wall-seconds", "900", "--first-frame-seconds", "120",
               "--expect", "31:arrival-*.png", "--expect", "1:bench-entry.png",
               "--expect", "1:drum-plate.png", "--expect", "1:visibility.tsv",
               "--expect", "1:regions.json", "--expect", "1:index.md",
               str(target), f"res://{CAPTURE}", "--", sha]
    result = subprocess.check_output(command, text=True)
    return Path(result.strip().splitlines()[-1])


def frame_path(directory, frame):
    return directory / f"arrival-{frame:02}.png"


def strip(directory, path):
    width, height = 240, 135
    sheet = Image.new("RGB", (8 * width, 4 * (height + 16)))
    labels = ImageDraw.Draw(sheet)
    for index, frame in enumerate(FRAMES):
        x, y = (index % 8) * width, (index // 8) * (height + 16)
        with Image.open(frame_path(directory, frame)) as image:
            sheet.paste(image.resize((width, height), Image.Resampling.LANCZOS), (x, y))
        labels.text((x + 6, y + height), str(frame), fill="white")
    sheet.save(path)


def visibility(path, row, lever):
    with Image.open(path) as image:
        grey = image.convert("L")
    x, y, radius = lever
    glint_x, glint_y = round(x - 0.36 * radius), round(y - 0.45 * radius)
    glint = grey.crop((glint_x - 3, glint_y - 3, glint_x + 4, glint_y + 4)).getextrema()[1]
    pixels = grey.load()
    half = math.floor(math.sqrt((0.97 * 0.35 * 1080) ** 2 - 22 ** 2))
    spans = [sum((pixels[x, y - 1] + pixels[x, y + 1]) / 2 - pixels[x, y] >= 12
                 for x in range(960 - half, 961 + half)) for y in (518, 562)]
    return f"{float(row[3]):.3f} / {glint}", f"{float(row[4]):.3f}", f"{spans[0]} / {spans[1]}"


def protection(before, after, outlines):
    with Image.open(before) as main, Image.open(after) as candidate:
        delta = rgb_delta(main.convert("RGB"), candidate.convert("RGB"))
    if outlines:
        allowed = Image.new("L", SIZE)
        drawing = ImageDraw.Draw(allowed)
        for outline in outlines:
            drawing.polygon([tuple(point) for point in outline], fill=255)
        delta.paste(0, mask=allowed.filter(ImageFilter.MaxFilter(13)))
    return delta.getextrema()[1], sum(delta.histogram()[3:])


def main():
    base, head, scratch, acceptance = sys.argv[1:]
    scratch, acceptance = Path(scratch), Path(acceptance)
    if subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip() != head:
        raise RuntimeError("Act IV candidate checkout moved before capture")
    baseline = scratch / "main-checkout"
    settings = scratch / "settings.cfg"
    settings.write_text('[ui]\nlanguage="en"\ntext_scale=1.0\nreduced_motion=false\n', encoding="utf-8")
    git = ["git", "-C", str(ROOT), "worktree"]
    subprocess.run([*git, "add", "--detach", str(baseline), base], check=True, stdout=subprocess.DEVNULL)
    try:
        shutil.copyfile(ROOT / CAPTURE, baseline / CAPTURE)
        before = capture(baseline, scratch / "main", base, settings)
        after = capture(ROOT, scratch / "candidate", head, settings)
    finally:
        subprocess.run([*git, "remove", "--force", str(baseline)], check=True)

    regions = [json.loads((folder / "regions.json").read_text(encoding="utf-8")) for folder in (before, after)]
    return write_receipt(base, head, before, after, acceptance, regions, shlex.join([sys.executable, *sys.argv]))


def write_receipt(base, head, before, after, acceptance, regions, command):
    acceptance.mkdir(parents=True, exist_ok=True)
    strip(before, acceptance / "main-strip.png")
    strip(after, acceptance / "candidate-strip.png")
    shots = [(f"{shot}.png", [outline for run in regions for outlines in run[shot].values() for outline in outlines])
             for shot in ("bench-entry", "drum-plate")]
    shots.extend((f"arrival-{frame}.png", []) for frame in range(35, 41))
    now = datetime.now(ZoneInfo("Asia/Tokyo")).strftime("%Y-%m-%d %H:%M %Z")
    index = acceptance / "index.md"
    outliers = 0
    with index.open("w", encoding="utf-8") as receipt, \
            (before / "visibility.tsv").open() as main_rows, (after / "visibility.tsv").open() as candidate_rows:
        print(f"# Act IV · Eyepiece arrival and Oxford carrier\n\n{now}\n", file=receipt)
        print(f"`{command}`\n", file=receipt)
        print(f"Main `{base}` [native frames and command](<{before / 'index.md'}>) · [strip](main-strip.png)\n", file=receipt)
        print(f"Candidate `{head}` [native frames and command](<{after / 'index.md'}>) · [strip](candidate-strip.png)\n", file=receipt)
        print("en · native 1920×1080 · fixed 60 fps · text scale 1.0 · reduced motion off.\n", file=receipt)
        print("Lever columns show projection weight and glint luma. Caption columns show glyph opacity. "
              "Wire columns count pixels at least 12 luma levels below their vertical neighbours "
              "within the upper and lower wire spans (731 px each).\n", file=receipt)
        print("| Frame | Field main / candidate | Lever main | Lever candidate | Caption main / candidate | Wires main | Wires candidate |", file=receipt)
        print("|---:|---|---|---|---|---|---|", file=receipt)
        for a, b in zip(csv.reader(main_rows, delimiter="\t"), csv.reader(candidate_rows, delimiter="\t"), strict=True):
            frame = int(a[0])
            left = visibility(frame_path(before, frame), a, regions[0]["lever"])
            right = visibility(frame_path(after, frame), b, regions[1]["lever"])
            print(f"| {frame} | {float(a[2]):.3f} / {float(b[2]):.3f} | {left[0]} | {right[0]} | "
                  f"{left[1]} / {right[1]} | {left[2]} | {right[2]} |", file=receipt)
        print("\nProtected RGB comparison. Bench masks cover the projected carrier, engraving and their "
              "physical shadow footprints on the bench and bearing, with a 6 px margin. "
              "The settled comparison covers the whole frame.\n", file=receipt)
        print("| Still | Main | Candidate | Max Δ | Pixels above 2 |\n|---|---|---|---:|---:|", file=receipt)
        for shot, outlines in shots:
            maximum, changed = protection(before / shot, after / shot, outlines)
            outliers += changed
            print(f"| {shot} | [Main](<{before / shot}>) | [Candidate](<{after / shot}>) | {maximum} | {changed} |", file=receipt)
    print(f"{index} · {outliers} protected pixels exceeded 2 RGB levels")
    return int(outliers != 0)


if __name__ == "__main__":
    sys.exit(main())
