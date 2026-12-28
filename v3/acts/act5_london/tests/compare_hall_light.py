"""Run under one queued GPU job and compare the Act 5 hall at two commits."""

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
PROTECTED = {"screen": (630, 270, 946, 527), "lantern": (410, 680, 480, 770),
             "ceiling away from fittings": (1280, 80, 1550, 195)}
ROW_COLORS = {(255, 0, 255): 0, (0, 255, 255): 1, (255, 255, 0): 2}
FIGURE_COLOR = (0, 255, 0)


def capture(revision, output, settings):
    output.mkdir(parents=True)
    with TemporaryDirectory(prefix="project-", dir=output) as project:
        with subprocess.Popen(["rtk", "proxy", "git", "archive", revision],
                              cwd=ROOT, stdout=subprocess.PIPE) as archive:
            subprocess.run(["tar", "-xf", "-", "-C", project], stdin=archive.stdout, check=True)
            if archive.wait():
                raise RuntimeError(f"git archive failed for {revision}")
        relative = (Path(__file__).resolve().parent.parent / "capture_hall_light.gd").relative_to(ROOT)
        (Path(project) / relative).write_bytes((ROOT / relative).read_bytes())
        command = [sys.executable, str(ROOT / "tools/windowed_capture.py"), "--project", project,
                   "--settings", str(settings), "--wall-seconds", "900", "--first-frame-seconds", "120",
                   "--engine-arg=--resolution", "--engine-arg=1920x1080"]
        for state in STATES:
            command.extend(("--expect", f"1:{state}.png", "--expect", f"1:{state}-mask.png"))
        command.extend((str(output), f"res://{relative}"))
        attempt = Path(subprocess.check_output(command, text=True).strip())
    return attempt, shlex.join(command)


def luma(rgb):
    r, g, b = rgb
    return (2126 * r + 7152 * g + 722 * b) / 10000


def measure(image, mask):
    counts = [0, 0, 0]
    sums = [0.0, 0.0, 0.0]
    peak = 0.0
    for pixel, color in zip(image.get_flattened_data(), mask.get_flattened_data()):
        row = ROW_COLORS.get(color)
        if row is not None or color == FIGURE_COLOR:
            peak = max(peak, luma(pixel))
        if row is not None:
            counts[row] += 1
            sums[row] += luma(pixel)
    backs = [f"{total / count:.2f} ({count} px)" if count else "occluded"
             for total, count in zip(sums, counts)]
    return backs, peak


def main():
    output, receipt = map(Path, sys.argv[1:3])
    settings = output / "capture-settings.cfg"
    output.mkdir(parents=True, exist_ok=True)
    (output / ".archive-pr").write_text("1257\n")
    settings.write_text('[ui]\nlanguage="en"\ntext_scale=1.0\nreduced_motion=false\n')
    receipt.parent.mkdir(parents=True, exist_ok=True)
    lines = ["# Act 5 · Screen light comparison", "", "1920×1080, fixed 60 fps, en, text scale 1.0, "
             "reduced motion off. Rows are counted from the screen. Row luma uses visible, rear-facing "
             "coat pixels. Figure peak luma uses fully covered visible figure pixels across all rows. "
             "Each mask matches the revision and slide state. Targets are 8–20 for each row mean and 60 for the figure peak.", ""]
    images = {}
    for label, revision in zip(("main", "candidate"), sys.argv[3:5]):
        attempt, command = capture(revision, output / label, settings)
        lines.extend((f"## {label} `{revision}`", "", f"Launcher `{command}`", "",
                      f"[Actual Godot command](<{attempt / 'render.log'}>)", ""))
        for state in STATES:
            still = attempt / f"{state}.png"
            image = Image.open(still).convert("RGB")
            images[label, state] = image
            mask_path = attempt / f"{state}-mask.png"
            backs, peak = measure(image, Image.open(mask_path).convert("RGB"))
            time = datetime.fromtimestamp(still.stat().st_mtime, ZoneInfo("Asia/Tokyo"))
            lines.append(f"- [{state}](<{still}>) · {image.width}×{image.height} · {time:%Y-%m-%d %H:%M %Z} "
                         f"· rows 1–3 mean luma {' / '.join(backs)} · figure max luma {peak:.2f} "
                         f"· [Figure mask](<{mask_path}>)")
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
