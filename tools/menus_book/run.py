#!/usr/bin/env python3
"""Produce the before/after packet in one admitted windowed host job."""

import csv
import json
from collections import defaultdict
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "tools" / "row8_survey"))
from contrast import measure

BASE, HEAD, PR = sys.argv[1:]
OUT = Path("/Volumes/KIOXIA/eddington-1919-cache/director/accept/menus-book") / HEAD
SCRIPT = Path("tools/menus_book/capture.gd")


def capture(project, build, height, count):
    parent = OUT / build / height
    size = "1920x1080" if height == "1080" else "1280x720"
    command = [
        sys.executable, str(REPO / "tools/windowed_capture.py"), "--project", str(project),
        "--wall-seconds", "1100", "--first-frame-seconds", "90",
        "--engine-arg=--resolution", f"--engine-arg={size}",
        "--expect", f"{count * 2}:*.png", "--expect", "1:frames.json",
        str(parent), "res://" + str(SCRIPT), "--", build, height,
    ]
    attempt = Path(subprocess.check_output(command, cwd=REPO, text=True).strip())
    (attempt / "frames.json").replace(parent / "frames.json")
    frames = json.loads((parent / "frames.json").read_text())
    for file in attempt.glob("*.png"):
        file.replace(parent / file.name)
    (attempt / "render.log").replace(parent / "render.log")
    shutil.rmtree(attempt)
    return [(parent, frame, shlex.join(command)) for frame in frames]


def verify_revert(baseline):
    test = Path("tests/test_title_settings.gd")
    shutil.copyfile(REPO / test, baseline / test)
    command = ["godot", "--headless", "--path", str(baseline)]
    script = "res://" + str(test)
    with (OUT / "revert.log").open("w") as log:
        subprocess.run(command + ["--check-only", "--script", script], check=True, stdout=log, stderr=log)
        result = subprocess.run(
            ["perl", "-e", "alarm shift; exec @ARGV", "1500", *command, "--script", script],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
        )
        log.write(result.stdout)
    assert result.returncode == 1 and "FAIL: muted Music label keeps 4.5:1 contrast on paper" in result.stdout


def report(frames):
    minima = defaultdict(list)
    missing = []
    index = [
        "# Menus in the book", "", f"Main `{BASE}` · Candidate `{HEAD}` · PR #{PR}", "",
        "Contrast uses the row 8 survey sampler and WCAG formula on rendered glyphs and the same "
        "local pixels with the text hidden. Credits measure the visible folio. "
        "The sampler uses complete lines of rich text at scroll edges.", "",
    ]
    receipts = defaultdict(dict)
    fit = defaultdict(dict)
    with (OUT / "contrast.tsv").open("w", newline="") as file:
        writer = csv.writer(file, delimiter="\t")
        writer.writerow(["build", "frame", "state", "text", "ratio", "ink", "paper"])
        for parent, frame, command in frames:
            build = parent.parent.name
            name = frame["frame"]
            path = parent / f"{name}.png"
            relative = path.relative_to(OUT)
            paper_path = parent / f"{name}-paper.png"
            receipts[name][build] = (frame, relative, paper_path.relative_to(OUT))
            if name.startswith("720-") and name.endswith("-settings"):
                clipped = frame["fit_clipped"]
                checked = frame["fit_checked"]
                fit[name][build] = f"{checked - len(clipped)}/{checked} fit"
                if clipped:
                    fit[name][build] += " · " + "; ".join(" ".join(label.split()) for label in clipped)
                if build == "candidate":
                    assert checked and not clipped, (name, checked, clipped)
            with Image.open(path) as image, Image.open(paper_path) as paper:
                for item in frame["items"]:
                    bounds = item["rect"]
                    visible = list(image.crop(bounds).convert("RGB").get_flattened_data())
                    hidden = list(paper.crop(bounds).convert("RGB").get_flattened_data())
                    sample = measure(visible, hidden, visible, bounds[2] - bounds[0])
                    if sample is None:
                        missing.append((build, name, item["text"]))
                        continue
                    ratio, ink, stock, _, _ = sample
                    minima[build, item["state"]].append((ratio, relative))
                    writer.writerow([build, name, item["state"], item["text"], f"{ratio:.3f}", ink, stock])
    index += ["| Build | State | Minimum | Frame |", "|---|---|---:|---|"]
    for (build, state), samples in sorted(minima.items()):
        ratio, path = min(samples)
        index.append(f"| {build} | {state} | {ratio:.2f}:1 | [{path.stem}]({path}) |")
    index += ["", "[Per-item contrast and RGB pairs](contrast.tsv)", "", "## Settings fit at 1280×720", "",
              "A button or slider fits when its bounds are inside the visible scroll area.", "",
              "| Locale | Text scale | Main | Candidate |", "|---|---:|---|---|"]
    for name, builds in fit.items():
        frame = receipts[name]["candidate"][0]
        index.append(f"| {frame['locale']} | {frame['text_scale']} | {builds['main']} | {builds['candidate']} |")
    index += ["", "## Capture commands", ""]
    index += [f"- `{command}`" for command in dict.fromkeys(command for _, _, command in frames)]
    index += ["", "## Frames", "", "| Screen and state | Locale | Text scale | Size | Reduced motion | Main | Candidate |",
              "|---|---|---:|---|---|---|---|"]
    for name, builds in receipts.items():
        frame = builds["candidate"][0]
        links = []
        for build in ("main", "candidate"):
            receipt, relative, paper = builds[build]
            links.append(f"[Frame]({relative}) · [Paper]({paper}) · {receipt['time']}")
        size = "×".join(map(str, frame["size"]))
        index.append(f"| {name} | {frame['locale']} | {frame['text_scale']} | {size} | "
                     f"{frame['reduced_motion']} | {' | '.join(links)} |")
    index += ["", "[Main revert check](revert.log)", "", "## Items with no measurable glyphs", ""]
    index += [f"- {build} · {name} · {' '.join(label.split())}" for build, name, label in missing] or ["None."]
    (OUT / "index.md").write_text("\n".join(index) + "\n")
    failures = [(state, ratio, str(path)) for (build, state), values in minima.items()
                for ratio, path in [min(values)] if build == "candidate" and ratio < 4.5]
    assert not failures, failures
    assert {state for (build, state) in minima if build == "candidate"} >= {
        "normal", "muted", "disabled", "focused", "hover", "focused + hover"
    }
    (OUT / ".archive-pr").write_text(PR + "\n")
    print(f"{len(frames)} frames and contrast table at {OUT / 'index.md'}")


with tempfile.TemporaryDirectory(dir=REPO / ".godot", prefix="menus-main-") as scratch:
    baseline = Path(scratch) / "main"
    subprocess.run(["git", "worktree", "add", "--detach", str(baseline), BASE], cwd=REPO, check=True)
    try:
        (baseline / SCRIPT).parent.mkdir()
        shutil.copyfile(REPO / SCRIPT, baseline / SCRIPT)
        frames = []
        for project, build in [(REPO, "candidate"), (baseline, "main")]:
            frames.extend(capture(project, build, height, count) for height, count in [("720", 45), ("1080", 10)])
        verify_revert(baseline)
        report([item for batch in frames for item in batch])
    finally:
        subprocess.run(["git", "worktree", "remove", "--force", str(baseline)], cwd=REPO, check=True)
