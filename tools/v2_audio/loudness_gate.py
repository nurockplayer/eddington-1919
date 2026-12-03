#!/usr/bin/env python3
"""Measure the seed-77 route's captured Master mix with FFmpeg (run from repo root)."""

import argparse
import array
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time


SCRIPT = "res://tools/v2_audio/loudness_capture.gd"
BASELINE = Path(__file__).with_name("loudness_baseline.json")
FPS = 60


def ffmpeg(pcm, rate, start, end, filters):
    # Seek and cut on sample boundaries in the interleaved stereo float32 capture.
    result = subprocess.run(
        [
            "ffmpeg", "-nostdin", "-hide_banner", "-f", "f32le", "-ar", str(rate),
            "-ac", "2", "-skip_initial_bytes", str(start * 8), "-i", str(pcm),
            "-af", f"atrim=end_sample={end - start},{filters}", "-f", "null", "-",
        ],
        check=True, capture_output=True, text=True,
    )
    return result.stderr


def fade_step(pcm, rate, at, duration):
    """Largest adjacent 100 ms RMS change across a fade, in dB."""
    window = rate // 10
    first = at - 2 * window
    count = round(duration * 10) + 4
    with pcm.open("rb") as f:
        f.seek(first * 8)
        samples = array.array("f")
        samples.fromfile(f, count * window * 2)
    levels = []
    for i in range(0, len(samples), window * 2):
        chunk = samples[i:i + window * 2]
        power = sum(sample * sample for sample in chunk) / len(chunk)
        levels.append(10 * math.log10(max(power, 1e-12)))
    return max(abs(a - b) for a, b in zip(levels, levels[1:]))


def measure(directory):
    pcm = directory / "master.f32"
    marks = json.loads((directory / "markers.json").read_text())
    rate = marks["sample_rate"]
    c2, totality, c3 = (marks[key] for key in ("c2", "totality", "c3"))
    lead_in = c2 - 10 * rate
    end = c3 + 5 * rate
    if pcm.stat().st_size < end * 8:
        raise ValueError("Master capture ended before the five-second C3 return")
    values = {}
    for beat, start, stop in (
        ("Lead-in", lead_in, c2), ("C2 hush", c2, totality),
        ("Totality", totality, c3), ("C3 return", c3, end),
    ):
        log = ffmpeg(pcm, rate, start, stop, "ebur128=framelog=verbose")
        values[f"{beat} LUFS"] = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", log)[-1])

    band = "firequalizer=gain_entry='entry(4650,-100);entry(4700,0);entry(5400,0);entry(5450,-100)'"
    log = ffmpeg(pcm, rate, lead_in, c2, f"{band}:delay=0.05:zero_phase=on,astats")
    values["Lead-in 4.7–5.4 kHz dBFS"] = float(re.findall(r"RMS level dB: (\S+)", log)[-1])
    values["Gramophone/departure step dB"] = fade_step(pcm, rate, marks["departure"], 1.6)
    values["C2 hush entry step dB"] = fade_step(pcm, rate, c2, 1.6)
    return values


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--measure", action="store_true", help="print measurements for baseline recording")
    args = parser.parse_args()
    start = time.monotonic()
    with tempfile.TemporaryDirectory(prefix="edd-loudness-") as tmp:
        subprocess.run(
            ["godot", "--headless", "--path", ".", "--fixed-fps", str(FPS),
             "--script", SCRIPT, "--", tmp],
            env={**os.environ, "EDD_SETTINGS_PATH": str(Path(tmp) / "settings.cfg")},
            check=True, timeout=300, stdout=sys.stderr,
        )
        values = measure(Path(tmp))

    if args.measure:
        print(json.dumps({key: round(value, 2) for key, value in values.items()}, indent=2))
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
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        sys.exit(f"FAIL loudness gate: {error}")
