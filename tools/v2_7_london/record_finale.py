#!/usr/bin/env python3
"""Record the London art receipt inside an admitted windowed tachi-run job."""

from datetime import datetime
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import tempfile
from zoneinfo import ZoneInfo

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "v2_audio"))
from record import integrated_lufs


def main(pr, sha):
    output = Path("/Volumes/KIOXIA/eddington-1919-cache/director/accept") / f"pr-{pr}" / sha
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="london-", dir=output) as scratch:
        work = Path(scratch)
        movie = work / "finale.avi"
        settings = work / "settings.cfg"
        settings.write_text('[video]\nwidth=1920\nheight=1080\n[ui]\ntext_scale=1.0\nreduced_motion=false\n')
        launcher = [
            sys.executable, "tools/windowed_capture.py", "--settings", str(settings),
            "--wall-seconds", "580", "--first-frame-seconds", "30",
            "--engine-arg=--resolution", "--engine-arg=1920x1080",
        ]
        capture_script = [str(work), "tools/v2_7_london/capture_finale.gd", "--"]
        movie_command = [
            *launcher, "--engine-arg=--disable-vsync",
            "--engine-arg=--write-movie", f"--engine-arg={movie}",
            "--expect", "1:timings.json", *capture_script, "en",
        ]
        still_command = [*launcher, "--expect", "2:ja-*.png", *capture_script, "ja"]
        result = subprocess.run(movie_command, text=True, stdout=subprocess.PIPE, check=True)
        movie_attempt = Path(result.stdout.strip().splitlines()[-1])
        result = subprocess.run(still_command, text=True, stdout=subprocess.PIPE, check=True)
        still_attempt = Path(result.stdout.strip().splitlines()[-1])
        timings = json.loads((movie_attempt / "timings.json").read_text())
        start, end = timings["telegram"], timings["end"]
        clip = work / "en-telegram-to-desk.mp4"
        subprocess.run([
            "ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error",
            "-ss", str(start), "-i", movie, "-t", str(end - start),
            "-c:v", "libx264", "-threads", "2",
            "-preset", "fast", "-crf", "17", "-pix_fmt", "yuv420p",
            "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", clip,
        ], check=True)
        streams = json.loads(subprocess.check_output([
            "ffprobe", "-v", "error", "-show_streams", "-of", "json", clip,
        ]))["streams"]
        video, sound = streams
        assert (video["width"], video["height"], video["avg_frame_rate"]) == (1920, 1080, "60/1")
        assert float(video["duration"]) >= 20 and sound["codec_type"] == "audio"
        murmur = float(integrated_lufs(clip, timings["hall"] + 5.1 - start, timings["headline"] + 0.6 - start))
        assert murmur <= -34.66, f"Hall murmur measured {murmur:.2f} LUFS-I (C3 branch reference −28.66)"

        timestamp = datetime.now(ZoneInfo("Asia/Tokyo")).strftime("%Y-%m-%d %H:%M %Z")
        rows = [
            ("en-telegram-to-desk.mp4", "Telegram, Burlington House, The Times, Ashby’s desk", "en", "1920×1080 at 60 fps"),
        ]
        for name, state in [("ja-hall.png", "Burlington House"), ("ja-newspaper.png", "The Times")]:
            still = still_attempt / name
            size = subprocess.check_output([
                "ffprobe", "-v", "error", "-show_entries", "stream=width,height",
                "-of", "csv=p=0:s=x", still,
            ], text=True).strip()
            shutil.copyfile(still, output / name)
            rows.append((name, state, "ja", size))
        shutil.copyfile(clip, output / clip.name)
        lines = [
            "# London finale art receipt", "", f"PR #{pr}, commit `{sha}`", "",
            "| File | State | Locale | Text scale | Reduced motion | Size | Time |",
            "| --- | --- | --- | --- | --- | --- | --- |",
            *[f"| [{file}]({file}) | {state} | {locale} | 1.0 | off | {size} | {timestamp} |"
              for file, state, locale, size in rows],
            "", f"Clip length {end - start:.2f} s. Hall begins at {timings['hall'] - start:.2f} s, "
            f"headline at {timings['headline'] - start:.2f} s and desk at {timings['desk'] - start:.2f} s.",
            "", f"Hall murmur measured {murmur:.2f} LUFS-I on the captured Master mix. "
            "The [C3 return reference](https://github.com/nurockplayer/eddington-1919/pull/854) is −28.66 LUFS-I.",
            "", "```sh", shlex.join(movie_command), shlex.join(still_command), "```", "",
        ]
        (output / "index.md").write_text("\n".join(lines), encoding="utf-8")
        (output / ".archive-pr").write_text(f"{pr}\n")
        shutil.copyfile(movie_attempt / "render.log", output / "render-en.log")
        shutil.copyfile(still_attempt / "render.log", output / "render-ja.log")
    print(output / "index.md")


if __name__ == "__main__":
    main(*sys.argv[1:])
