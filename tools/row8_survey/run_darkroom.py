#!/usr/bin/env python3
"""Capture the Row 8h main and candidate under one heavy host reservation."""
import json
import os
from pathlib import Path
from statistics import median
import shutil
import struct
import subprocess
import sys
import tempfile

from run_faces import ROOT, SETTINGS, capture, stamp

CACHE = Path("/Volumes/KIOXIA/eddington-1919-cache/director/accept/row8h")
VIEWS = ("day-approach", "day-doorway", "day-bench", "safelight-bench")
SURVEY = "tools/row8_survey/darkroom_capture.gd"
FACE_SURVEY = "tools/row8_survey/face_capture.gd"
STYLE_TEST = "tests/test_style_engraving.gd"
STORY_TEST = "tests/test_principe_story.gd"


def isolated_project(scratch, label, sha):
    project = scratch / label
    project.mkdir()
    with subprocess.Popen(
        ["git", "archive", sha, "--", "project.godot", "icon.svg", "icon.svg.import",
         "assets", "locale", "scenes", "scripts", "shaders", "tests", "art/palette.toml"],
        cwd=ROOT, stdout=subprocess.PIPE,
    ) as archive:
        subprocess.run(["tar", "-x", "-C", project], stdin=archive.stdout, check=True)
        archive.stdout.close()
        if archive.wait():
            raise RuntimeError(f"git archive failed for {sha}")
    # The preliminary main capture already imported these unchanged assets.
    shutil.copytree(ROOT / ".godot", project / ".godot")
    for folder in ("assets", "locale"):
        for path in (project / folder).rglob("*"):
            if path.is_file():
                shutil.copystat(ROOT / path.relative_to(project), path)
    for name in ("icon.svg", "icon.svg.import"):
        shutil.copystat(ROOT / name, project / name)
    (project / SURVEY).parent.mkdir(parents=True)
    for script in (SURVEY, FACE_SURVEY):
        (project / script).write_bytes((ROOT / script).read_bytes())
    return project


def capture_darkroom(project, settings, folder, size, perf=False):
    command = [
        sys.executable, str(ROOT / "tools/windowed_capture.py"),
        "--project", str(project), "--settings", str(settings),
        "--wall-seconds", "180", "--first-frame-seconds", "60",
        "--engine-arg=--audio-driver", "--engine-arg=Dummy",
        "--engine-arg=--resolution", f"--engine-arg={size}",
    ]
    views = ("day-doorway",) if perf else VIEWS
    patterns = ("1:day-doorway.png", "1:perf.json") if perf else (
        "3:day-*.png", "1:safelight-bench.png",
    )
    for pattern in patterns:
        command.extend(["--expect", pattern])
    command.extend([str(folder), f"res://{SURVEY}"])
    if perf:
        command.extend(["--", "--perf"])
    attempt = Path(subprocess.check_output(command, env=dict(os.environ, EDD_LOCALE="en"),
                                           text=True).strip())
    for label in views:
        with (attempt / f"{label}.png").open("rb") as png:
            png.seek(16)
            width, height = struct.unpack(">II", png.read(8))
        if f"{width}x{height}" != size:
            raise ValueError(f"{label} has size {width}x{height}, expected {size}")
    return attempt


def main(base, head):
    out = CACHE / head
    lines = [
        "# Row 8h / F7 — daylight darkroom", "",
        f"Main `{base}`. Candidate `{head}`.", "",
        "Seed 7, locale en, text scale 1.0, reduced motion off, standard quality.",
        "Matched first-person poses. The approach is 3 m west of the doorway plane.", "",
        "| Build | State | Size | Capture time | Frame | Exact command |",
        "|---|---|---|---|---|---|",
    ]

    def link(path):
        return f"[{path.name}]({path.relative_to(out)})"

    failed_views = []
    with tempfile.TemporaryDirectory(prefix="edd-row8h-") as temp:
        scratch = Path(temp)
        settings = scratch / "settings.cfg"
        settings.write_text(SETTINGS)
        projects = {label: isolated_project(scratch, label, sha)
                    for label, sha in (("main", base), ("candidate", head))}
        for size in ("1920x1080", "1280x720"):
            for label, project in projects.items():
                attempt = capture_darkroom(project, settings, out / label / size, size)
                for state in VIEWS:
                    png = attempt / f"{state}.png"
                    lines.append(f"| {label} | {state} | {size} | {stamp(png)} | {link(png)} | "
                                 f"{link(attempt / 'render.log')} |")

        lines.extend([
            "", "## Paired frame cost", "",
            "1280×720, vsync off. Six adjacent pairs per view in alternating order, "
            "with 240 forced draws without present per run.",
        ])
        for view, benchmark in (("day-doorway", capture_darkroom), ("shelter-totality", capture)):
            lines.extend([
                "", f"### {view}", "",
                "| Pair | Main p95 | Candidate p95 | Delta | Main run | Candidate run |",
                "|---|---:|---:|---:|---|---|",
            ])
            deltas = []
            for rep, order in enumerate([("main", "candidate"), ("candidate", "main")] * 3, 1):
                samples = {}
                receipts = {}
                for label in order:
                    folder = out / label / f"perf-{view}-{rep}"
                    attempt = benchmark(projects[label], settings, folder, "1280x720", perf=True)
                    perf = attempt / "perf.json"
                    samples[label] = json.loads(perf.read_text())["p95_ms"]
                    frame = attempt / f"{view}.png"
                    receipts[label] = f"{link(perf)}, {link(frame)}, {stamp(frame)}, {link(attempt / 'render.log')}"
                delta = samples["candidate"] - samples["main"]
                deltas.append(delta)
                lines.append(f"| {rep} | {samples['main']:.2f} ms | {samples['candidate']:.2f} ms | "
                             f"{delta:+.2f} ms | {receipts['main']} | {receipts['candidate']} |")
            typical = median(deltas)
            passed = typical <= 0.30
            lines.extend(["", f"Median paired delta {typical:+.3f} ms "
                          f"({'PASS' if passed else 'FAIL'}, limit +0.30 ms). "
                          f"Worst paired delta {max(deltas):+.2f} ms."])
            if not passed:
                failed_views.append(view)

        env = dict(os.environ, EDD_SETTINGS_PATH=str(settings), EDD_LOCALE="en")
        def run_test(project, name):
            command = ["perl", "-e", "alarm shift; exec @ARGV", "1500",
                       "godot", "--headless", "--path", str(project)]
            script = ["--script", f"res://{name}"]
            subprocess.run([*command, "--check-only", *script], env=env, check=True)
            return subprocess.run([*command, *script], env=env, text=True,
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT)

        story = run_test(projects["candidate"], STORY_TEST)
        (out / "test_principe_story.log").write_text(story.stdout)
        print(story.stdout, end="")
        story.check_returncode()

        # The same new assertions must fail with the rendering and scene changes absent.
        baseline = projects["main"]
        (baseline / STYLE_TEST).write_bytes((projects["candidate"] / STYLE_TEST).read_bytes())
        reverted = run_test(baseline, STYLE_TEST)
        (out / "revert.log").write_text(reverted.stdout)
        if reverted.returncode != 1 or "FAIL: the glass plate is staged in the daylight darkroom" not in reverted.stdout:
            raise RuntimeError(f"Expected the daylight plate assertion to fail on main. See {out / 'revert.log'}")

    lines.extend(["", "The new daylight plate assertion fails against main. " + link(out / "revert.log"),
                  "", "Awaiting edd-art acceptance."])
    index = out / "index.md"
    index.write_text("\n".join(lines) + "\n")
    print(index)
    if failed_views:
        raise SystemExit(f"Median paired delta exceeds +0.30 ms: {', '.join(failed_views)}")
    (out / ".archive-pr").write_text("669\n")


if __name__ == "__main__":
    main(*sys.argv[1:])
