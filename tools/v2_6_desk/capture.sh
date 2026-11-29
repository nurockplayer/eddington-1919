#!/bin/bash
set -euo pipefail

size=$1
sha=$(git rev-parse HEAD)
out="/Volumes/KIOXIA/eddington-1919-cache/director/accept/v2-6-desk/$sha"
scratch=$(mktemp -d /tmp/v26-capture.XXXXXX)
trap 'rm -r "$scratch"' EXIT
cat > "$scratch/en.cfg" <<'CFG'
[ui]
language="en"
text_scale=1.0
reduced_motion=false

[video]
fullscreen=false
CFG

command=(env EDD_LOCALE=en "$HOME/.local/bin/python3" tools/windowed_capture.py
  --settings "$scratch/en.cfg" --wall-seconds 150 --first-frame-seconds 25
  --engine-arg=--resolution --engine-arg="$size" --engine-arg=--language --engine-arg=en
  --expect 1:33-darkroom-measurement.png --expect 1:33b-darkroom-zoom.png
  --expect 1:34-darkroom-reading.png --expect 1:35-darkroom-telegram.png
  --expect 1:36-darkroom-telegram-ready.png
  "$out/en-$size" res://tools/v2_6_desk/capture.gd -- "$size")
attempt=$("${command[@]}")
relative=${attempt#"$out/"}
if [ ! -f "$out/index.md" ]; then
  printf '# V2-6 measurement desk and telegram · %s\n' "$sha" > "$out/index.md"
fi
{
  printf '\n## %s\n\n' "$size"
  printf '[Windowed GPU render log](%s/render.log) · 60 fixed FPS · always on top\n\n' "$relative"
  printf '```sh\n'
  printf '%q ' "${command[@]}"
  printf '\n```\n\n'
  sed -E "s@^\\| ([^ ]+\\.png) \\|@| [\\1]($relative/\\1) |@" "$attempt/frames.md"
} >> "$out/index.md"
