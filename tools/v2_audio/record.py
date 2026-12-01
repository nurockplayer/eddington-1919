#!/usr/bin/env python3
"""Record AUDIO-01 under job-run and tachi-run --heavy --host --est 20m."""

from datetime import datetime
import json
import os
from pathlib import Path
import shlex
import subprocess
import sys
import tempfile
import wave
from zoneinfo import ZoneInfo


REPO = Path(__file__).resolve().parents[2]
CLIPS = Path("/Volumes/KIOXIA/eddington-1919-cache/clips")


def integrated_lufs(clip, start, end):
    result = subprocess.run(
        ["ffmpeg", "-nostdin", "-hide_banner", "-ss", f"{start:.6f}",
         "-t", f"{end - start:.6f}", "-i", clip, "-af", "loudnorm=print_format=json",
         "-f", "null", "-"],
        check=True, capture_output=True, text=True,
    )
    stats = json.JSONDecoder().raw_decode(result.stderr[result.stderr.rindex("{"):])[0]
    return stats["input_i"]


def main():
    sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=REPO, text=True).strip()
    CLIPS.mkdir(exist_ok=True)
    clip = CLIPS / f"v2-audio01-route-{sha}.m4a"
    report = clip.with_suffix(".md")

    with tempfile.TemporaryDirectory(prefix="audio01-", dir=CLIPS) as scratch:
        launch = subprocess.run(
            [sys.executable, "tools/windowed_capture.py", "--wall-seconds", "160",
             "--first-frame-seconds", "15", "--expect", "1:route.wav",
             "--expect", "1:sections.json", scratch, "tools/v2_audio/capture.gd"],
            cwd=REPO, env=dict(os.environ, EDD_LOCALE="en"),
            check=True, stdout=subprocess.PIPE, text=True,
        )
        attempt = Path(launch.stdout.strip().splitlines()[-1])
        recording = attempt / "route.wav"
        staged_clip = attempt / clip.name
        subprocess.run(
            ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-i", recording,
             "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", staged_clip],
            check=True,
        )
        with wave.open(str(recording), "rb") as wav:
            duration = wav.getnframes() / wav.getframerate()
        sections = json.loads((attempt / "sections.json").read_text())
        ends = [section["start"] for section in sections[1:]] + [duration]
        timestamp = datetime.now(ZoneInfo("Asia/Tokyo")).strftime("%Y-%m-%d %H:%M %Z")
        command = shlex.join(
            ["job-run", "--id", "audio01-route", "--", "tachi-run", "--heavy", "--host",
             "--est", "20m", "--", sys.executable, "tools/v2_audio/record.py"]
        )
        lines = [
            "# AUDIO-01 listening route", "",
            f"Commit `{sha}` · Captured {timestamp}", "",
            "Scripted v2 AudioDirector route with the default audio levels. "
            "Settings used English (en), text scale 1.0, reduced motion off.",
            "The clip is one Master-bus recording. FFmpeg measured integrated LUFS "
            "from the encoded clip without changing its gain.", "",
            "| Section | Audio range (s) | Integrated LUFS |",
            "| --- | ---: | ---: |",
        ]
        for section, end in zip(sections, ends, strict=True):
            start = section["start"]
            lufs = integrated_lufs(staged_clip, start, end)
            lines.append(f"| {section['label']} | {start:.2f}–{end:.2f} | {lufs} |")
        lines.extend([
            "", f"Clip `{clip.name}` ({staged_clip.stat().st_size:,} bytes)", "",
            "```sh", command, "```", "",
        ])
        staged_report = attempt / report.name
        staged_report.write_text("\n".join(lines), encoding="utf-8")
        staged_clip.replace(clip)
        staged_report.replace(report)

    print(clip)
    print(report)


if __name__ == "__main__":
    main()
