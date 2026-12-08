"""Run under one queued GPU job and compare the Act 5 hall at two commits."""

from collections import Counter
from datetime import datetime
from pathlib import Path
import shlex
import subprocess
import sys
from tempfile import TemporaryDirectory
from zoneinfo import ZoneInfo

from PIL import Image, ImageChops


ROOT = Path(__file__).resolve().parents[4]
STATES = ("before", "after")
CROPS = {"hair": (1790, 568, 1920, 727), "ceiling-fittings": (930, 0, 1225, 252)}
PROTECTED = {"screen": (630, 270, 946, 527), "lantern": (410, 680, 480, 770),
             "ceiling away from fittings": (1280, 80, 1550, 195)}
ROW_COLORS = {(255, 0, 255): 0, (0, 255, 255): 1, (255, 255, 0): 2}


def capture(revision, output, settings):
    output.mkdir(parents=True)
    with TemporaryDirectory(prefix="project-", dir=output) as project:
        with subprocess.Popen(["rtk", "proxy", "git", "archive", revision],
                              cwd=ROOT, stdout=subprocess.PIPE) as archive:
            subprocess.run(["tar", "-xf", "-", "-C", project], stdin=archive.stdout, check=True)
            if archive.wait():
                raise RuntimeError(f"git archive failed for {revision}")
        relative = Path(__file__).with_name("capture_hall_light.gd").relative_to(ROOT)
        (Path(project) / relative).write_bytes((ROOT / relative).read_bytes())
        command = [sys.executable, str(ROOT / "tools/windowed_capture.py"), "--project", project,
                   "--settings", str(settings), "--wall-seconds", "900", "--first-frame-seconds", "120",
                   "--engine-arg=--resolution", "--engine-arg=1920x1080"]
        for name in (*STATES, "row-mask"):
            command.extend(("--expect", f"1:{name}.png"))
        command.extend((str(output), f"res://{relative}"))
        attempt = Path(subprocess.check_output(command, text=True).strip())
    return attempt, shlex.join(command)


def luma(rgb):
    r, g, b = rgb
    return (2126 * r + 7152 * g + 722 * b) / 10000


def measure(image, mask):
    pixels = image.get_flattened_data()
    dark = sum(n for rgb, n in Counter(pixels).items() if luma(rgb) <= 8) / len(pixels)
    counts = [0, 0, 0]
    sums = [0.0, 0.0, 0.0]
    for pixel, color in zip(pixels, mask.get_flattened_data()):
        row = ROW_COLORS.get(color)
        if row is not None:
            counts[row] += 1
            sums[row] += luma(pixel)
    backs = [f"{total / count:.2f} ({count} px)" if count else "occluded"
             for total, count in zip(sums, counts)]
    return dark, backs


def main():
    output, receipt = map(Path, sys.argv[1:3])
    settings = output / "capture-settings.cfg"
    output.mkdir(parents=True, exist_ok=True)
    settings.write_text('[ui]\nlanguage="en"\ntext_scale=1.0\nreduced_motion=false\n')
    receipt.parent.mkdir(parents=True, exist_ok=True)
    lines = ["# Act 5 · Screen light comparison", "", "1920×1080, fixed 60 fps, en, text scale 1.0, "
             "reduced motion off. Rows are counted from the screen. Row luma uses visible, rear-facing "
             "coat pixels selected by the per-revision row mask. Target is ≤30% of the frame at luma ≤8.", ""]
    images = {}
    for label, revision in zip(("main", "candidate"), sys.argv[3:5]):
        attempt, command = capture(revision, output / label, settings)
        mask = Image.open(attempt / "row-mask.png").convert("RGB")
        lines.extend((f"## {label} `{revision}`", "", f"Launcher `{command}`", "",
                      f"[Actual Godot command](<{attempt / 'render.log'}>) · [Row mask](<{attempt / 'row-mask.png'}>)", ""))
        for state in STATES:
            still = attempt / f"{state}.png"
            image = Image.open(still).convert("RGB")
            images[label, state] = image
            dark, backs = measure(image, mask)
            time = datetime.fromtimestamp(still.stat().st_mtime, ZoneInfo("Asia/Tokyo"))
            lines.append(f"- [{state}](<{still}>) · {time:%Y-%m-%d %H:%M %Z} · luma ≤8 {dark:.2%} "
                         f"· rows 1–3 mean luma {' / '.join(backs)}")
            for name, box in CROPS.items():
                crop = attempt / f"{state}-{name}.png"
                image.crop(box).save(crop)
                lines.append(f"  - [{name}](<{crop}>)")
        lines.append("")

    lines.extend(("## Protected regions", "", "Maximum RGB channel difference, followed by pixels above 2.", ""))
    for state in STATES:
        diff = ImageChops.difference(images["main", state], images["candidate", state])
        for name, box in PROTECTED.items():
            deltas = [max(rgb) for rgb in diff.crop(box).get_flattened_data()]
            lines.append(f"- {state}, {name} · max {max(deltas)} · {sum(d > 2 for d in deltas)} px above 2")
    receipt.write_text("\n".join(lines) + "\n")
    print(receipt)


if __name__ == "__main__":
    main()
