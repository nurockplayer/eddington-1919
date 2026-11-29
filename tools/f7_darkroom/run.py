#!/usr/bin/env python3
"""Record matched F7 views and alternating forced-draw pairs."""
import json
import os
from pathlib import Path
from statistics import median
import subprocess
import sys
import tempfile
from filecmp import cmp

from PIL import Image, ImageChops, ImageDraw, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "row8_survey"))
from run_darkroom import isolated_project
from run_faces import ROOT, SETTINGS, capture as capture_totality, stamp

CACHE = Path("/Volumes/KIOXIA/eddington-1919-cache/director/accept/f7-darkroom")
SCRIPT = "tools/f7_darkroom/capture.gd"
VIEWS = ("day", "night-entry", "night-bench", "night-safelight")
SIZES = ("1920x1080", "1280x720")


def capture(project, settings, folder, size, perf=False, plate_receipt=False):
    command = [
        sys.executable, str(ROOT / "tools/windowed_capture.py"),
        "--project", str(project), "--settings", str(settings),
        "--wall-seconds", "180", "--first-frame-seconds", "60",
        "--engine-arg=--audio-driver", "--engine-arg=Dummy",
        "--engine-arg=--resolution", f"--engine-arg={size}",
    ]
    patterns = ("1:night-bench.png", "1:perf.json") if perf else [
        f"1:{view}.png" for view in VIEWS
    ]
    for pattern in patterns:
        command.extend(("--expect", pattern))
    command.extend((str(folder), f"res://{SCRIPT}"))
    if perf:
        command.extend(("--", "--perf"))
    if plate_receipt:
        command.extend(("--", "--plate-receipt"))
    return Path(subprocess.check_output(command, text=True, env=dict(os.environ, EDD_LOCALE="en")).strip())


def link(root, file):
    return f"[{file.name}]({os.path.relpath(file, root)})"


def bench_brightness(attempt):
    regions = json.loads((attempt / "brightness-regions.json").read_text())
    with Image.open(attempt / "night-bench.png") as frame:
        luma = frame.convert("L")
    width, height = regions["logical_size"]
    scale_x, scale_y = luma.width / width, luma.height / height
    masks = {}
    for name in ("plate", "pane"):
        mask = Image.new("L", luma.size)
        ImageDraw.Draw(mask).polygon(
            [(x * scale_x, y * scale_y) for x, y in regions[name]], fill=255
        )
        masks[name] = mask
    plate = ImageChops.multiply(luma, masks["plate"]).getextrema()[1]
    pane = ImageChops.multiply(luma, masks["pane"]).getextrema()[1]
    rest = ImageChops.multiply(luma, ImageOps.invert(masks["plate"])).getextrema()[1]
    other_mask = ImageOps.invert(ImageChops.lighter(masks["plate"], masks["pane"]))
    other = ImageChops.multiply(luma, other_mask).getextrema()[1]
    return plate, pane, rest, other


def main(base, head=None, pr=None):
    out = CACHE / (head or base)
    lines = [
        "# F7 · Night development", "",
        f"Main `{base}`" + (f", candidate `{head}`." if head else "."), "",
        "Seed 7, locale en, text scale 1.0, reduced motion off, standard quality.", "",
        "| Build | State | Size | Time | Frame | Command log |",
        "|---|---|---|---|---|---|",
    ]
    with tempfile.TemporaryDirectory(prefix="edd-f7-") as temp:
        scratch = Path(temp)
        settings = scratch / "settings.cfg"
        settings.write_text(SETTINGS)
        projects = {}
        daylight = {}
        brightness = {}
        for label, sha in (("main", base), ("candidate", head)):
            if sha is None:
                continue
            project = isolated_project(scratch, label, sha)
            projects[label] = project
            script = project / SCRIPT
            script.parent.mkdir()
            script.write_bytes((ROOT / SCRIPT).read_bytes())
            for size in SIZES:
                folder = out / f"{label}-framed" / size
                attempt = capture(project, settings, folder, size, plate_receipt=(label == "candidate"))
                if label == "candidate":
                    brightness[size] = bench_brightness(attempt)
                daylight[label, size] = attempt / "day.png"
                for view in VIEWS:
                    frame = attempt / f"{view}.png"
                    with frame.open("rb") as png:
                        png.seek(16)
                        dimensions = "x".join(str(int.from_bytes(png.read(4), "big")) for _ in range(2))
                    if dimensions != size:
                        raise ValueError(f"{frame}: expected {size}, got {dimensions}")
                    lines.append(f"| {label} | {view} | {size} | {stamp(frame)} | "
                                 f"{link(out, frame)} | {link(out, attempt / 'render.log')} |")
        if head:
            for size in SIZES:
                same = cmp(daylight["main", size], daylight["candidate", size], shallow=False)
                lines.append(f"\nDay frame at {size} is {'PNG-identical' if same else 'different'} from main.")
                plate, pane, rest, other = brightness[size]
                lines.append(f"\nNight bench {size} peak luma (0–255): wet plate {plate}, "
                             f"lamp face {pane}, every pixel outside the plate {rest}, "
                             f"outside both {other}. {'PASS' if plate > rest and pane > other else 'FAIL'}.")
        (out / "index.md").write_text("\n".join(lines) + "\n")
        if head:
            (out / ".archive-pr").write_text(f"{pr}\n")
            revert(out, projects, settings)
            paired(out, projects, settings)
            if any(plate <= rest or pane <= other for plate, pane, rest, other in brightness.values()):
                raise SystemExit("The wet plate and lamp must rank first and second in both night-bench frames.")


def check_script(project, test, settings, receipt):
    command = ["perl", "-e", "alarm shift; exec @ARGV", "1500", "godot",
               "--headless", "--path", str(project)]
    script = ["--script", f"res://tests/{test}.gd"]
    env = dict(os.environ, EDD_SETTINGS_PATH=str(settings))
    subprocess.run([*command, "--check-only", *script], env=env, check=True)
    result = subprocess.run([*command, *script], env=env, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT)
    receipt.write_text(result.stdout)
    return result


def revert(out, projects, settings):
    candidate = projects["candidate"]
    baseline = projects["main"]
    tests = ("test_style_engraving", "test_principe_story", "test_darkroom_lantern")
    for test in tests:
        receipt = out / f"{test}.log"
        result = check_script(candidate, test, settings, receipt)
        print(result.stdout, end="", flush=True)
        result.check_returncode()
        with (out / "index.md").open("a") as index:
            index.write(f"\n{link(out, receipt)}\n")
    test = "test_principe_story"
    path = f"tests/{test}.gd"
    (baseline / path).write_bytes((candidate / path).read_bytes())
    receipt = out / "revert.log"
    result = check_script(baseline, test, settings, receipt)
    if result.returncode != 1 or "FAIL: the developing tray shows a plate only after an exposure" not in result.stdout:
        raise RuntimeError(f"Expected the new developing tray check to reject main. See {receipt}")
    with (out / "index.md").open("a") as index:
        index.write("\n[Revert check](revert.log)\n")


def paired(out, projects, settings):
    lines = [
        "# F7 · Paired forced-draw p95", "",
        "1280×720, seed 7, locale en, text scale 1.0, reduced motion off, standard quality.",
        "Fixed 60 fps, vsync disabled, 20 settle frames and 240 forced draws without swap.",
        "Six adjacent alternating pairs per view. Shelter totality uses cloud time 215.",
        "Gate is median candidate minus main ≤ +0.30 ms.", "",
        "| View | Pair | Main p95 (ms) | Candidate p95 (ms) | Delta (ms) | Receipts |",
        "|---|---:|---:|---:|---:|---|",
    ]
    failed = []
    for view, run in (("night-bench", capture), ("shelter-totality", capture_totality)):
        deltas = []
        for pair, order in enumerate((("main", "candidate"), ("candidate", "main")) * 3, 1):
            samples = {}
            receipts = []
            for label in order:
                attempt = run(projects[label], settings, out / label / f"perf-{view}-{pair}", SIZES[1], perf=True)
                perf = attempt / "perf.json"
                samples[label] = json.loads(perf.read_text())["p95_ms"]
                receipts.append(f"{label} {link(out, perf)}, {link(out, attempt / 'render.log')}")
            delta = samples["candidate"] - samples["main"]
            deltas.append(delta)
            lines.append(f"| {view} | {pair} | {samples['main']:.3f} | {samples['candidate']:.3f} | "
                         f"{delta:+.3f} | {' · '.join(receipts)} |")
        result = median(deltas)
        passed = result <= 0.30
        lines.append(f"| **{view} median** | | | | **{result:+.3f}** | {'PASS' if passed else 'FAIL'} |")
        if not passed:
            failed.append(view)
    (out / "paired-perf.md").write_text("\n".join(lines) + "\n")
    with (out / "index.md").open("a") as index:
        index.write("\n[Paired frame cost](paired-perf.md)\n")
    if failed:
        raise SystemExit(f"Median paired delta exceeds +0.30 ms: {', '.join(failed)}")


if __name__ == "__main__":
    main(*sys.argv[1:])
