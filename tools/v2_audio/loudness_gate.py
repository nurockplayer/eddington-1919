#!/usr/bin/env python3
"""Measure the seed-77 route's Movie Maker Master mix with FFmpeg."""

import argparse
import array
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import wave


SCRIPT = "res://tools/v2_audio/loudness_capture.gd"
BASELINE = Path(__file__).with_name("loudness_baseline.json")
FPS = 60


def capture(directory):
    movie = directory / "master.png"
    settings = directory / "settings.cfg"
    settings.touch()
    options = [
        "--rendering-method", "gl_compatibility", "--resolution", "64x64",
        "--disable-vsync", "--write-movie", str(movie),
    ]
    # Movie Maker uses the project dimensions independently of the window size.
    override = Path("override.cfg")
    with override.open("x") as f:
        f.write("[display]\nwindow/size/window_width_override=64\n"
                "window/size/window_height_override=64\n")
    try:
        if sys.platform == "darwin":
            command = [
                sys.executable, "-I", "tools/windowed_capture.py",
                "--settings", str(settings), "--wall-seconds", "150",
                "--first-frame-seconds", "20", "--expect", "1:markers.json",
                *(f"--engine-arg={arg}" for arg in options), str(directory), SCRIPT,
            ]
            result = subprocess.run(command, check=True, stdout=subprocess.PIPE, text=True)
            return Path(result.stdout.strip()) / "markers.json"
        subprocess.run(
            ["godot", "--path", ".", "--fixed-fps", str(FPS), *options, "--script", SCRIPT],
            env={**os.environ, "EDD_SETTINGS_PATH": str(settings), "EDD_CAPTURE_DIR": str(directory)},
            check=True, timeout=150, stdout=sys.stderr,
        )
        return directory / "markers.json"
    finally:
        override.unlink()


def ffmpeg(wav, start, end, filters):
    result = subprocess.run(
        [
            "ffmpeg", "-nostdin", "-hide_banner", "-i", str(wav),
            "-af", f"atrim=start_sample={start}:end_sample={end},asetpts=PTS-STARTPTS,{filters}",
            "-f", "null", "-",
        ],
        check=True, capture_output=True, text=True,
    )
    return result.stderr


def fade_step(wav, rate, at, duration):
    """Largest adjacent 100 ms RMS change across a fade, in dB."""
    window = rate // 10
    first = at - 2 * window
    count = round(duration * 10) + 4
    with wave.open(str(wav)) as f:
        f.setpos(first)
        samples = array.array("i", f.readframes(count * window))
    levels = []
    for i in range(0, len(samples), window * 2):
        chunk = samples[i:i + window * 2]
        power = sum(sample * sample for sample in chunk) / (len(chunk) * (1 << 62))
        levels.append(10 * math.log10(max(power, 1e-12)))
    return max(abs(a - b) for a, b in zip(levels, levels[1:]))


def measure(wav, markers):
    with wave.open(str(wav)) as f:
        rate = f.getframerate()
        length = f.getnframes()
    samples_per_frame = rate // FPS
    marks = {key: frame * samples_per_frame for key, frame in json.loads(markers.read_text()).items()}
    c2, totality, c3 = (marks[key] for key in ("c2", "totality", "c3"))
    lead_in = c2 - 10 * rate
    end = c3 + 5 * rate
    if length < end:
        raise ValueError("Master capture ended before the five-second C3 return")
    values = {}
    for beat, start, stop in (
        ("Lead-in", lead_in, c2), ("C2 hush", c2, totality),
        ("Totality", totality, c3), ("C3 return", c3, end),
    ):
        log = ffmpeg(wav, start, stop, "ebur128=framelog=verbose")
        values[f"{beat} LUFS"] = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", log)[-1])

    band = "firequalizer=gain_entry='entry(4650,-100);entry(4700,0);entry(5400,0);entry(5450,-100)'"
    log = ffmpeg(wav, lead_in, c2, f"{band}:delay=0.05:zero_phase=on,astats")
    values["Lead-in 4.7–5.4 kHz dBFS"] = float(re.findall(r"RMS level dB: (\S+)", log)[-1])
    values["Gramophone/departure step dB"] = fade_step(wav, rate, marks["departure"], 1.6)
    values["C2 hush entry step dB"] = fade_step(wav, rate, c2, 1.6)
    return values


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--measure", action="store_true", help="print measurements for baseline recording")
    parser.add_argument("--artifacts", type=Path, help="save the captured WAV and measurements")
    args = parser.parse_args()
    start = time.monotonic()
    with tempfile.TemporaryDirectory(prefix="edd-loudness-") as tmp:
        directory = Path(tmp)
        markers = capture(directory)
        wav = directory / "master.wav"
        if args.artifacts:
            args.artifacts.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(wav, args.artifacts / "master.wav")
            shutil.copyfile(markers, args.artifacts / "markers.json")
        values = measure(wav, markers)

    measurements = json.dumps({key: round(value, 2) for key, value in values.items()}, indent=2)
    if args.artifacts:
        (args.artifacts / "measurements.json").write_text(measurements + "\n")

    if args.measure:
        print(measurements)
        print(f"Measured {len(values)} checks in {time.monotonic() - start:.1f} s", file=sys.stderr)
        return 0

    baseline = json.loads(BASELINE.read_text())
    failures = 0
    for label, value in values.items():
        expected = baseline["measurements"][label]
        if isinstance(expected, dict):
            limit = expected["max"]
            passed = value <= limit
            target = f"at most {limit:.2f}"
        else:
            passed = abs(value - expected) <= baseline["tolerance"]
            target = f"{expected:.2f} ± {baseline['tolerance']:.2f}"
        print(f"{'PASS' if passed else 'FAIL'} {label}: {value:.2f} (baseline {target})")
        failures += not passed
    elapsed = time.monotonic() - start
    print(f"Loudness gate: {len(values) - failures}/{len(values)} checks passed in {elapsed:.1f} s"
          f" (baseline {baseline['measured_commit'][:12]})")
    return int(failures > 0)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except subprocess.CalledProcessError as error:
        print(f"FAIL loudness gate: {error}\n{error.stderr or ''}", file=sys.stderr)
        sys.exit(1)
    except (OSError, ValueError, wave.Error, subprocess.TimeoutExpired) as error:
        sys.exit(f"FAIL loudness gate: {error}")
