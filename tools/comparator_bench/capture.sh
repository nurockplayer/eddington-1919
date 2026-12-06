#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

out=$1
main=$2
head=$3
pr=$4
mkdir -p "$out"
printf '%s\n' "$pr" > "$out/.archive-pr"
scratch=$(mktemp -d)
trap 'unlink "$scratch/settings.cfg"; rmdir "$scratch"' EXIT
printf '[ui]\ntext_scale=1.0\nreduced_motion=false\n' > "$scratch/settings.cfg"

attempt=$(~/.local/bin/python3 tools/windowed_capture.py --settings "$scratch/settings.cfg" \
  --wall-seconds 1500 --first-frame-seconds 45 \
  --engine-arg=--rendering-method --engine-arg=forward_plus \
  --expect '720:frames/*.jpg' --expect '5:*.png' --expect '1:perf.tsv' \
  "$out" tools/comparator_bench/capture.gd)
ffmpeg -hide_banner -loglevel error -threads 1 -framerate 60 -start_number 0 \
  -i "$attempt/frames/%04d.jpg" -c:v libx264 -threads 2 -pix_fmt yuv420p -crf 17 "$attempt/comparator.mp4"
rm -r -- "$attempt/frames"

~/.local/bin/python3 - "$out" "$attempt" "$main" "$head" "$pr" <<'PY'
import csv
import statistics
import sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

out, attempt = map(Path, sys.argv[1:3])
main, head, pr = sys.argv[3:]
tokyo = ZoneInfo("Asia/Tokyo")
stamp = datetime.now(tokyo).strftime("%Y-%m-%d %H:%M JST")
lines = [
    "# Príncipe comparator benchmark",
    "",
    f"Captured {stamp} in Forward+. Candidate `{head}`. Main `{main}`.",
    "",
    f"`tachi-run --heavy --host -- bash tools/comparator_bench/capture.sh {out} {main} {head} {pr}`",
    "",
    "Art references are `assets/art/stages/principe_camp.jpg` and `assets/art/stages/london_press_desk.jpg`.",
    "",
    "| File | State | Locale | Text scale | Reduced motion | Size | Written at |",
    "| --- | --- | --- | --- | --- | --- | --- |",
]
files = [
    ("comparator.mp4", "Pickup, seat, Oxford, eclipse, wheel, pen entry", "en", "1.0", "off", "1920×1080 · 12 s · 60 fps"),
    ("recorded-en.png", "Completed notebook", "en", "1.0", "off", "1920×1080"),
    ("reduced-en.png", "Both views and completed notebook", "en", "1.0", "on", "1920×1080"),
    ("comparison-ja.png", "Oxford view", "ja", "1.2", "off", "1280×720"),
    ("recorded-ja.png", "Completed notebook", "ja", "1.2", "off", "1280×720"),
    ("main-recorded-en.png", "Main measurement desk with comparison inset and recorded reading", "en", "1.0", "off", "1920×1080"),
]
for name, state, locale, scale, reduced, size in files:
    written = datetime.fromtimestamp((attempt / name).stat().st_mtime, tokyo).strftime("%Y-%m-%d %H:%M JST")
    lines.append(f"| [{name}]({attempt.name}/{name}) | {state} | {locale} | {scale} | {reduced} | {size} | {written} |")

lines += [
    "",
    "## Forced draws",
    "",
    "1920×1080, en, 1.0×, reduced motion off, completed readings. Each half has 30 warm-up draws and 180 timed draws. Main's darkroom scene and its dependencies are shared with the rebased candidate.",
    "",
    f"[Raw timing summary]({attempt.name}/perf.tsv)",
    "",
    "| Pair | Main p95 (ms) | Candidate p95 (ms) | Δ (ms) | Load change |",
    "| --- | ---: | ---: | ---: | --- |",
]
deltas, candidates = [], []
with (attempt / "perf.tsv").open() as file:
    for row in csv.DictReader(file, delimiter="\t"):
        a, b = float(row["main_p95_ms"]), float(row["candidate_p95_ms"])
        main_load, candidate_load = float(row["main_load"]), float(row["candidate_load"])
        change = abs(candidate_load - main_load) / main_load
        accepted = change <= 0.25
        lines.append(f"| {row['pair']} | {a:.3f} | {b:.3f} | {b-a:+.3f} | {change:.1%}{'' if accepted else ' (dropped)'} |")
        if accepted:
            deltas.append(b - a)
            candidates.append(b)
if deltas:
    peak = max(candidates)
    lines += ["", f"Paired median delta {statistics.median(deltas):+.3f} ms. Highest retained candidate p95 {peak:.3f} ms (budget ≤ 16.7 ms)."]
else:
    lines += ["", "Every pair was dropped because the 1-minute host load changed by more than 25%."]
(out / "index.md").write_text("\n".join(lines) + "\n")
print(out / "index.md")
PY
