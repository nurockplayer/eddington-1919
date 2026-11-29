#!/usr/bin/env python3
"""Capture the F9d survey and paired study draws under one heavy host reservation."""
from datetime import datetime
import json
from itertools import combinations
from math import atan2, degrees, hypot
import os
from pathlib import Path
import shutil
from statistics import median
import subprocess
import sys
from tempfile import TemporaryDirectory
from time import monotonic
from zoneinfo import ZoneInfo

from PIL import Image, ImageChops, ImageStat

TOOLS = Path(__file__).resolve().parents[1]
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))
from windowed_capture import GODOT, run_phase

CACHE = Path("/Volumes/KIOXIA/eddington-1919-cache/director/accept/f9d-cambridge")
SCRIPT = "res://tools/f9_survey/capture.gd"
JST = ZoneInfo("Asia/Tokyo")
CROPS = [
    ("lamp-pool", "Lamp pool", "cambridge-ashby-conversation", (786, 970, 144, 74), 0, 20),
    ("near-wall", "Nearest study wall (about 2.4 m)", "cambridge-ashby-wide", (876, 428, 48, 28), 0, 100),
    ("far-corner", "Far corner", "cambridge-ashby-wide", (480, 255, 100, 82), 75, 88),
    ("corridor-middle", "Corridor middle", "cambridge-corridor-wide", (1105, 313, 60, 47), 60, 85),
    ("corridor-far-end", "Corridor far end", "cambridge-corridor-wide", (1052, 261, 33, 51), 0, 100),
]
CORRIDOR_PLANES = [
    ("Left wall", "corridor-left-wall", (684, 469, 66, 56)),
    ("Right wall", "corridor-right-wall", (1105, 313, 60, 47)),
    ("Floor", "corridor-floor", (883, 863, 67, 54)),
]
DETAILS = [
    ("study-ceiling", "Study ceiling and rafters", "cambridge-ashby-wide", (720, 18, 620, 260)),
    ("kit", "Kit and the sash edge", "cambridge-ashby-wide", (1210, 440, 250, 490)),
    ("study-wall", "Study wall ruling", "cambridge-ashby-wide", (65, 265, 440, 220)),
    ("corridor-wall", "Corridor wall ruling", "cambridge-corridor-wide", (1090, 275, 405, 264)),
]
SETTINGS = """[ui]
language="en"
text_scale=1.0
reduced_motion=false
[video]
quality="standard"
fullscreen=false
[audio]
music_enabled=false
"""


def snapshot(sha, project):
    project.mkdir()
    paths = ["project.godot", "icon.svg", "icon.svg.import", "assets", "locale",
             "scenes", "scripts", "shaders", "art/palette.toml"]
    with subprocess.Popen(["git", "archive", sha, *paths], cwd=ROOT,
                          stdout=subprocess.PIPE) as archive:
        subprocess.run(["tar", "-x", "-C", project], stdin=archive.stdout, check=True)
        archive.stdout.close()
        if archive.wait():
            raise RuntimeError(f"git archive failed for {sha}")
    script = project / SCRIPT.removeprefix("res://")
    script.parent.mkdir(parents=True)
    shutil.copyfile(TOOLS / "f9_survey/capture.gd", script)


def survey(project, sha, pr, settings, scratch, output):
    command = [
        sys.executable, str(TOOLS / "windowed_capture.py"), "--project", str(project),
        "--settings", str(settings), "--wall-seconds", "225", "--first-frame-seconds", "80",
        "--engine-arg=--audio-driver", "--engine-arg=Dummy",
        "--engine-arg=--resolution", "--engine-arg=1920x1080",
        "--expect", "37:*.png", "--expect", "1:index.md",
        str(scratch / "surveys"), SCRIPT, "--", "--journey", sha,
    ]
    attempt = Path(subprocess.check_output(command, text=True).strip())
    output.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(attempt), str(output))
    (output / ".archive-pr").write_text(pr + "\n")
    return output


def performance(projects, shas, settings, scratch, log_path):
    pairs = []
    with log_path.open("w") as stream:
        def log(line):
            print(line, file=stream, flush=True)
            print(line, flush=True)

        for i in range(6):
            pair = {}
            order = ["main", "candidate"] if i % 2 == 0 else ["candidate", "main"]
            for label in order:
                folder = scratch / f"perf-{i + 1}-{label}"
                folder.mkdir()
                env = dict(os.environ, EDD_CAPTURE_DIR=str(folder), EDD_SETTINGS_PATH=str(settings),
                           TZ="Asia/Tokyo")
                command = [
                    GODOT, "--path", str(projects[label]), "--windowed", "--resolution", "1280x720",
                    "--fixed-fps", "60", "--always-on-top", "--audio-driver", "Dummy",
                    "--script", SCRIPT, "--", "--journey", shas[label], "--perf",
                ]
                log(f"Pair {i + 1} · {label} · {datetime.now(JST):%F %T %Z}")
                run_phase("windowed run", command, env, monotonic() + 90, 40, lambda: False, log)
                pair[label] = json.loads((folder / "perf.json").read_text())
            pairs.append(pair)
    return pairs


def engraving_check(project, settings, output, baseline):
    script = "res://tests/test_style_engraving.gd"
    tests = project / "tests"
    tests.mkdir()
    shutil.copyfile(ROOT / "tests/test_style_engraving.gd", tests / "test_style_engraving.gd")
    env = dict(os.environ, EDD_SETTINGS_PATH=str(settings), TZ="Asia/Tokyo")
    command = ["perl", "-e", "alarm shift; exec @ARGV", "1500",
               GODOT, "--headless", "--path", str(project)]
    subprocess.run([*command, "--check-only", "--script", script], env=env, check=True)
    run = subprocess.run([*command, "--script", script], env=env, text=True,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    name = "revert-check.log" if baseline else "test-style-engraving.log"
    (output / name).write_text(run.stdout)
    print(next(line for line in run.stdout.splitlines() if line.startswith("test_style_engraving:")), flush=True)
    if not baseline:
        assert run.returncode == 0, f"Engraving test exited {run.returncode}. See {output / name}"
        return
    assert run.returncode == 1, f"Expected the F9d checks to fail on main, got {run.returncode}"
    for chapter in ["cambridge", "departure", "epilogue"]:
        assert f"FAIL: {chapter} anchors Kit's rim to the sash and the staged figure" in run.stdout


def coverage(outputs):
    lines = [
        "## 1080p ink coverage", "",
        "Ink is Rec. 709 luma below 127.5 on the 8-bit PNG, as in F9b. Bounds are x, y, width and height.",
        "The lamp has no structural wall within 1 m. The near-wall sample is on the closest wall.",
        "", "| Crop | Source | Bounds (px) | Main ink | Candidate ink | Target |",
        "| --- | --- | --- | ---: | ---: | --- |",
    ]
    passed = True
    for slug, label, frame, bounds, minimum, maximum in CROPS:
        x, y, width, height = bounds
        inks = {}
        for variant, output in outputs.items():
            (output / "crops").mkdir(exist_ok=True)
            with Image.open(output / f"{frame}.png") as image:
                crop = image.convert("RGB").crop((x, y, x + width, y + height))
                crop.save(output / "crops" / f"{slug}.png")
                ink = sum(0.2126 * r + 0.7152 * g + 0.0722 * b < 127.5
                          for r, g, b in crop.getdata())
            inks[variant] = 100 * ink / (width * height)
        ok = minimum <= inks["candidate"] <= maximum
        passed &= ok
        target = f"{minimum}–{maximum}%" if minimum else f"≤ {maximum}%" if maximum < 100 else "Measure"
        if target != "Measure":
            target += " · PASS" if ok else " · FAIL"
        lines.append(f"| [{label}](crops/{slug}.png) | [{frame}]({frame}.png) | {x}, {y}, {width}, {height} "
                     f"| {inks['main']:.1f}% | {inks['candidate']:.1f}% | {target} |")
    return "\n".join(lines) + "\n", passed


def ruling_angles(outputs):
    lines = [
        "## Corridor ruling angles at 1080p", "",
        "Angles are clockwise from horizontal, modulo 180°. Central-difference luma gradients give "
        "the principal gradient axis, rotated 90° to report the ruling direction. "
        "The candidate must separate all three directions by at least 12°.", "",
        "| Plane | Bounds (px) | Main angle | Candidate angle |",
        "| --- | --- | ---: | ---: |",
    ]
    candidate_angles = []
    directional = True
    for label, slug, bounds in CORRIDOR_PLANES:
        x, y, width, height = bounds
        angles = {}
        for variant, output in outputs.items():
            with Image.open(output / "cambridge-corridor-wide.png") as image:
                crop = image.crop((x, y, x + width, y + height))
                crop.save(output / "crops" / f"{slug}.png")
            luma = crop.convert("L").load()
            xx, yy, xy = 0, 0, 0
            for row in range(1, height - 1):
                for col in range(1, width - 1):
                    dx = luma[col + 1, row] - luma[col - 1, row]
                    dy = luma[col, row + 1] - luma[col, row - 1]
                    xx += dx * dx
                    yy += dy * dy
                    xy += dx * dy
            angles[variant] = (degrees(atan2(2 * xy, xx - yy)) / 2 + 90) % 180
            if variant == "candidate":
                directional &= hypot(xx - yy, 2 * xy) > 0.20 * (xx + yy)
        candidate_angles.append(angles["candidate"])
        lines.append(f"| [{label}](crops/{slug}.png) | {x}, {y}, {width}, {height} "
                     f"| {angles['main']:.1f}° | {angles['candidate']:.1f}° |")
    separation = min(abs((a - b + 90) % 180 - 90) for a, b in combinations(candidate_angles, 2))
    passed = directional and separation >= 12
    lines.extend(["", f"Minimum separation **{separation:.1f}°** · {'PASS' if passed else 'FAIL'}"])
    return "\n".join(lines) + "\n", passed


def visual_crops(output):
    lines = [
        "## Ruling and figure crops", "",
        "| Detail | 1080p source | 1080p bounds (px) | 1080p crop | 720p crop |",
        "| --- | --- | --- | --- | --- |",
    ]
    for slug, label, frame, bounds in DETAILS:
        x, y, width, height = bounds
        for suffix, scale in [("", 1.0), ("-720p", 2 / 3)]:
            with Image.open(output / f"{frame}{suffix}.png") as image:
                box = tuple(round(v * scale) for v in (x, y, x + width, y + height))
                image.crop(box).save(output / "crops" / f"{slug}{suffix}.png")
        lines.append(f"| {label} | [{frame}]({frame}.png) | {x}, {y}, {width}, {height} "
                     f"| [1080p](crops/{slug}.png) | [720p](crops/{slug}-720p.png) |")
    return "\n".join(lines) + "\n"


def compare(outputs, shas, pairs):
    lines = [
        "# F9d paired Cambridge receipt",
        "",
        f"{datetime.now(JST):%F %T %Z} · English · text scale 1.0 · reduced motion off · standard quality",
        "",
        f"- [Main survey]({os.path.relpath(outputs['main'] / 'index.md', outputs['candidate'])}) · `{shas['main']}`",
        f"- [Candidate survey](index.md) · `{shas['candidate']}`",
        "- [Candidate engraving tests](test-style-engraving.log)",
        "- [Revert check](revert-check.log) · the three Kit rim assertions fail on main.",
        "",
        "## Príncipe regression check",
        "",
        "Mean absolute difference on 8-bit RGB channels. Each channel must be zero.",
        "",
        "| Frame | Red | Green | Blue | Gate |",
        "| --- | ---: | ---: | ---: | --- |",
    ]
    passed = True
    for frame in ["principe-day-arrival.png", "principe-totality.png"]:
        with Image.open(outputs["main"] / frame) as before, Image.open(outputs["candidate"] / frame) as after:
            rgb = ImageStat.Stat(ImageChops.difference(before.convert("RGB"), after.convert("RGB"))).mean
        ok = max(rgb) == 0.0
        passed &= ok
        lines.append(f"| {frame} | {rgb[0]:.6f} | {rgb[1]:.6f} | {rgb[2]:.6f} | {'PASS' if ok else 'FAIL'} |")

    lines.extend(["", "## Study render time", "",
                  "1280×720 · 240 forced draws per view and run · median of paired p95 differences ≤ +0.30 ms.",
                  "The two run orders alternate. The milliseconds measure unpaced force_draw(false) call time.",
                  "", "[Raw samples](paired.json) · [Exact performance commands and timestamps](perf.log)"])
    for view in ["wide", "desk"]:
        lines.extend(["", f"### {view.title()}", "",
                      "| Pair | Main p95 (ms) | Candidate p95 (ms) | Difference (ms) |",
                      "| ---: | ---: | ---: | ---: |"])
        deltas = []
        for i, pair in enumerate(pairs, 1):
            before = pair["main"][view]["p95_ms"]
            after = pair["candidate"][view]["p95_ms"]
            deltas.append(after - before)
            lines.append(f"| {i} | {before:.3f} | {after:.3f} | {deltas[-1]:+.3f} |")
        delta = median(deltas)
        ok = delta <= 0.30
        passed &= ok
        lines.extend(["", f"Median paired difference **{delta:+.3f} ms** · {'PASS' if ok else 'FAIL'}"])
    return "\n".join(lines) + "\n", passed


def main(base, head, pr):
    CACHE.mkdir(parents=True, exist_ok=True)
    shas = {"main": base, "candidate": head}
    destinations = {label: CACHE / sha for label, sha in shas.items()}
    if destinations["main"].exists():
        destinations["main"] /= f"pair-{head}"
    for destination in destinations.values():
        if destination.exists():
            raise FileExistsError(destination)
    with TemporaryDirectory(prefix=".edd-f9d-", dir=CACHE) as temp:
        scratch = Path(temp)
        settings = scratch / "settings.cfg"
        settings.write_text(SETTINGS)
        projects = {label: scratch / label for label in shas}
        outputs = {}
        for label, sha in shas.items():
            snapshot(sha, projects[label])
            subprocess.run([GODOT, "--headless", "--path", str(projects[label]),
                            "--single-threaded-scene", "--import"], check=True)
            outputs[label] = survey(projects[label], sha, pr, settings, scratch, destinations[label])
        table, crops_passed = coverage(outputs)
        angles, angles_passed = ruling_angles(outputs)
        for output in outputs.values():
            with (output / "index.md").open("a") as index:
                index.write("\n" + table + "\n" + angles + "\n" + visual_crops(output))
        print(table + "\n" + angles, flush=True)
        engraving_check(projects["candidate"], settings, outputs["candidate"], baseline=False)
        engraving_check(projects["main"], settings, outputs["candidate"], baseline=True)
        if not (crops_passed and angles_passed):
            raise SystemExit("F9d ink coverage or ruling-angle gate failed")
        pairs = performance(projects, shas, settings, scratch, outputs["candidate"] / "perf.log")
        receipt, passed = compare(outputs, shas, pairs)
        candidate = outputs["candidate"]
        (candidate / "paired.json").write_text(json.dumps(pairs) + "\n")
        (candidate / "paired.md").write_text(receipt)
        for output in outputs.values():
            link = os.path.relpath(candidate / "paired.md", output)
            with (output / "index.md").open("a") as index:
                index.write(f"\n[Paired Príncipe and performance receipt]({link})\n")
        print(receipt)
        if not passed:
            raise SystemExit("F9d paired gate failed")


if __name__ == "__main__":
    main(*sys.argv[1:])
