"""Run the Cambridge captures and interleaved Forward+ samples in one admitted GPU job."""

import json
import os
from pathlib import Path
import shlex
from statistics import median
import subprocess
import sys
from tempfile import TemporaryDirectory


pr, head, base = sys.argv[1:]
repo = Path.cwd()
out = Path("/Volumes/KIOXIA/eddington-1919-cache/director/accept") / pr / head
out.mkdir(parents=True, exist_ok=True)
(out / ".archive-pr").write_text(pr + "\n")
script = repo / "tools/cambridge_vignette/capture.gd"
launcher = repo / "tools/windowed_capture.py"


def run(argv, **kwargs):
    return subprocess.run(argv, check=True, text=True, **kwargs)


def capture(project, parent, settings, mode, expected, variant="on", frames=None):
    ja = mode == "ja"
    width, height = (1280, 720) if ja else (1920, 1080)
    reduced = str(mode == "reduced").lower()
    settings.write_text(
        f"[video]\nwidth={width}\nheight={height}\nfullscreen=false\n"
        f"[ui]\ntext_scale={'1.2' if ja else '1.0'}\nreduced_motion={reduced}\n"
    )
    locale = "ja" if ja else "en"
    command = [
        sys.executable, str(launcher), "--project", str(project), "--settings", str(settings),
        "--wall-seconds", "480" if frames else "360", "--first-frame-seconds", "90",
        "--engine-arg=--resolution", f"--engine-arg={width}x{height}",
        "--engine-arg=--rendering-method", "--engine-arg=forward_plus", "--expect", "1:receipt.json",
    ]
    for pattern in expected:
        command += ["--expect", f"1:{pattern}"]
    command += [str(parent), str(script), "--", mode, variant]
    if frames:
        command.append(str(frames))
    attempt = Path(run(command, env=dict(os.environ, EDD_LOCALE=locale), stdout=subprocess.PIPE).stdout.strip())
    receipt = json.loads((attempt / "receipt.json").read_text())
    return attempt, receipt, f"EDD_LOCALE={locale} {shlex.join(command)}"


def sample(project, parent, settings, variant):
    stills = ["main-idle.png"] if variant == "baseline" else []
    attempt, receipt, command = capture(project, parent, settings, "perf", ["p95.json", *stills], variant)
    return json.loads((attempt / "p95.json").read_text()), attempt, receipt, command


def describe(index, item, state, receipt, command):
    width, height = receipt["pixels"]
    index.write(f"- [{item}]({item}) · {state} · {receipt['locale']} · "
                f"{receipt['text_scale']}× · reduced motion {receipt['reduced_motion']} · "
                f"{width}×{height} · {receipt['time']}\n\n  `{command}`\n\n")
    index.flush()


with TemporaryDirectory(dir=out, prefix="scratch-") as temporary:
    scratch = Path(temporary)
    settings = scratch / "settings.cfg"
    frames = scratch / "approach.rgb"
    with (out / "index.md").open("w") as index:
        index.write(f"# Cambridge benchmark vignette\n\nCandidate `{head}` · main `{base}` · Forward+\n\n")
        attempt, receipt, command = capture(repo, out, settings, "clip", ["clip-start.png"], frames=frames)
        assert frames.stat().st_size == 630 * 1920 * 1080 * 3
        encode = [
            "ffmpeg", "-nostdin", "-v", "error", "-f", "rawvideo", "-pixel_format", "rgb24",
            "-video_size", "1920x1080", "-framerate", "60", "-i", str(frames), "-an",
            "-c:v", "h264_videotoolbox", "-b:v", "16M", str(out / "approach.mp4"),
        ]
        run(encode)
        frames.unlink()
        probe = run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_streams",
                     "-of", "json", str(out / "approach.mp4")], stdout=subprocess.PIPE)
        stream = json.loads(probe.stdout)["streams"][0]
        assert (stream["width"], stream["height"], stream["avg_frame_rate"]) == (1920, 1080, "60/1")
        assert float(stream["duration"]) >= 10.0
        describe(index, "approach.mp4", "idle → focus → dolly → landing, 60 fps", receipt,
                 command + " && " + shlex.join(encode))
        for mode, stills in [("reduced", ["reduced-close.png"]), ("ja", ["ja-focus.png", "ja-close.png"])]:
            attempt, receipt, command = capture(repo, out, settings, mode, stills)
            for still in stills:
                describe(index, str((attempt / still).relative_to(out)), still.removesuffix(".png"), receipt, command)

        main = scratch / "main"
        main.mkdir()
        run(["rtk", "git", "archive", f"--output={scratch / 'main.tar'}", base])
        run(["tar", "-xf", str(scratch / "main.tar"), "-C", str(main)])
        index.write("## Forced-draw p95\n\nMain's dolly comparison uses the immediate desk destination. "
                    "Candidate samples the moving camera path. Each entry uses 180 draws.\n\n")

        def paired(label, first_project, second_project, second_variant):
            deltas = {view: [] for view in ("idle", "dolly", "loupe")}
            candidates = {view: [] for view in deltas}
            for pair in range(1, 4):
                load_before = os.getloadavg()[0]
                variant = "baseline" if label == "main/candidate" and pair == 1 else "on"
                first, attempt, receipt, command = sample(first_project, out, settings, variant)
                describe(index, str((attempt / "p95.json").relative_to(out)), f"{label} pair {pair} first", receipt, command)
                if variant == "baseline":
                    describe(index, str((attempt / "main-idle.png").relative_to(out)), "main idle", receipt, command)
                load_between = os.getloadavg()[0]
                second, attempt, receipt, command = sample(second_project, out, settings, second_variant)
                describe(index, str((attempt / "p95.json").relative_to(out)), f"{label} pair {pair} second", receipt, command)
                if abs(load_between - load_before) > 0.25 * load_before:
                    index.write(f"Dropped pair {pair} for load change {load_before:.2f} → {load_between:.2f}.\n\n")
                    continue
                index.write(f"| Pair {pair} | First p95 ms | Second p95 ms | Delta ms |\n"
                            "| --- | ---: | ---: | ---: |\n")
                for view in deltas:
                    delta = second[view] - first[view]
                    deltas[view].append(delta)
                    candidates[view].append(second[view])
                    index.write(f"| {view} | {first[view]:.3f} | {second[view]:.3f} | {delta:+.3f} |\n")
                index.write("\n")
            return deltas, candidates

        deltas, candidates = paired("main/candidate", main, repo, "on")
        assert all(deltas.values()), "No valid paired samples after the specified load filter"
        over = False
        for view, values in deltas.items():
            delta, p95 = median(values), max(candidates[view])
            index.write(f"- **{view}** median paired delta {delta:+.3f} ms · max candidate p95 {p95:.3f} ms\n")
            over |= delta > 2.0 or p95 > 16.7
        if over:
            index.write("\n### Local lamp attribution\n\n")
            shares, _ = paired("lamp on/off", repo, repo, "lamp-off")
            for view, values in shares.items():
                assert values, "No valid lamp attribution pairs after the specified load filter"
                index.write(f"- **{view}** local normal-mapped lamp share {-median(values):+.3f} ms\n")
        result = "OVER BUDGET" if over else "PASS"
        index.write(f"\n**Budget result** · {result}\n")
        print(f"Cambridge GPU budget: {result} · {out / 'index.md'}")
