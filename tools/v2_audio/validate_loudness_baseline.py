"""Record the CI baseline and verify both loudness regressions."""

import json
from pathlib import Path
import subprocess
import sys


artifacts = Path(sys.argv[1])
base = sys.argv[2]
gate = [sys.executable, "-I", "tools/v2_audio/loudness_gate.py"]
director = Path("scripts/v2/audio_director.gd")
station = Path("scripts/v2/desk_eclipse_station.gd")
chirp_parent = "3154aedc45b6e2469e1e35b2e70d8373d7e374c9^"


def expect_failure(variant, metric):
    result = subprocess.run(
        [*gate, "--artifacts", str(artifacts / variant)], stdout=subprocess.PIPE, text=True
    )
    print(result.stdout, end="", flush=True)
    if result.returncode != 1 or f"FAIL {metric}:" not in result.stdout:
        raise SystemExit(f"{variant}: expected exit 1 with a failed {metric} check")
    print(f"Rejected {variant} (exit {result.returncode})", flush=True)


result = subprocess.run(
    [*gate, "--measure", "--artifacts", str(artifacts / "baseline")],
    check=True, stdout=subprocess.PIPE, text=True,
)
print(result.stdout, end="", flush=True)
measurements = json.loads(result.stdout)
for label, level in measurements.items():
    if label.endswith("step dB"):
        measurements[label] = {"measured": level, "max": round(level + 2, 2)}
baseline = json.dumps(
    {"measured_commit": base, "tolerance": 1.0, "measurements": measurements},
    ensure_ascii=False, indent=2,
) + "\n"
(artifacts / "loudness_baseline.json").write_text(baseline)
Path("tools/v2_audio/loudness_baseline.json").write_text(baseline)

subprocess.run([*gate, "--artifacts", str(artifacts / "unchanged")], check=True)

original = {path: path.read_bytes() for path in (director, station)}
try:
    for path in original:
        path.write_bytes(subprocess.check_output(["git", "show", f"{chirp_parent}:{path}"]))
    expect_failure("revert-870", "Lead-in 4.7–5.4 kHz dBFS")
finally:
    for path, content in original.items():
        path.write_bytes(content)

marker = b"func _start_c3_presentation() -> void:\n"
assert original[station].count(marker) == 1
try:
    station.write_bytes(original[station].replace(
        marker, marker + b'\tAudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), -5.0)\n'
    ))
    expect_failure("c3-minus-5db", "C3 return LUFS")
finally:
    station.write_bytes(original[station])
