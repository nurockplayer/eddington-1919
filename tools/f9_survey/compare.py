#!/usr/bin/env python3
"""Capture F9a's survey and paired study draws under one heavy host reservation."""
from datetime import datetime
import json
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

CACHE = Path("/Volumes/KIOXIA/eddington-1919-cache/director/accept/f9a-cambridge")
SCRIPT = "res://tools/f9_survey/capture.gd"
JST = ZoneInfo("Asia/Tokyo")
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
        "--expect", "33:*.png", "--expect", "1:index.md",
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
    print(next(line for line in run.stdout.splitlines() if line.startswith("test_style_engraving:")))
    if not baseline:
        assert run.returncode == 0, f"Engraving test exited {run.returncode}. See {output / name}"
        return
    assert run.returncode == 1, f"Expected the F9a checks to fail on main, got {run.returncode}"
    for chapter in ["cambridge", "departure", "epilogue"]:
        assert f"FAIL: {chapter} uses the study engraving pass" in run.stdout
        assert f"FAIL: {chapter} uses paper dialogue and portraits" in run.stdout
        assert f"FAIL: {chapter} hides the modelled eyes" in run.stdout


def compare(outputs, shas, pairs):
    lines = [
        "# F9a paired Cambridge receipt",
        "",
        f"{datetime.now(JST):%F %T %Z} · English · text scale 1.0 · reduced motion off · standard quality",
        "",
        f"- [Main survey]({os.path.relpath(outputs['main'] / 'index.md', outputs['candidate'])}) · `{shas['main']}`",
        f"- [Candidate survey](index.md) · `{shas['candidate']}`",
        "- [Candidate engraving tests](test-style-engraving.log)",
        "- [Revert check](revert-check.log) · the nine F9a assertions fail on main.",
        "",
        "## Príncipe regression check",
        "",
        "Mean absolute difference on 8-bit RGB channels. Each channel must be below 0.02.",
        "",
        "| Frame | Red | Green | Blue | Gate |",
        "| --- | ---: | ---: | ---: | --- |",
    ]
    passed = True
    for frame in ["principe-day-arrival.png", "principe-totality.png"]:
        with Image.open(outputs["main"] / frame) as before, Image.open(outputs["candidate"] / frame) as after:
            rgb = ImageStat.Stat(ImageChops.difference(before.convert("RGB"), after.convert("RGB"))).mean
        ok = max(rgb) < 0.02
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
    with TemporaryDirectory(prefix="edd-f9a-") as temp:
        scratch = Path(temp)
        settings = scratch / "settings.cfg"
        settings.write_text(SETTINGS)
        projects = {label: scratch / label for label in shas}
        outputs = {}
        for label, sha in shas.items():
            snapshot(sha, projects[label])
            outputs[label] = survey(projects[label], sha, pr, settings, scratch, destinations[label])
        engraving_check(projects["candidate"], settings, outputs["candidate"], baseline=False)
        engraving_check(projects["main"], settings, outputs["candidate"], baseline=True)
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
            raise SystemExit("F9a paired gate failed")


if __name__ == "__main__":
    main(*sys.argv[1:])
