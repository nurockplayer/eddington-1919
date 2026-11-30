#!/bin/bash
# Windowed 1080p capture of the v3 Sundy scene: the spec's ten stills plus a
# continuous 1080p60 clip from T-90 to the receipt (Godot Movie Maker, then
# ffmpeg to H.264 if installed; the raw AVI is deleted afterwards).
#
# GPU work: run only when heavy-window allows it, from the worktree root:
#   job-run --id v3-capture -- tachi-run --heavy --host --gpu --est 15m -- tools/v3_capture/capture.sh [seed]
# Output: /Volumes/KIOXIA/eddington-1919-cache/v3-capture/<sha>/seed<seed>-<JST stamp>/
set -euo pipefail
seed=${1:-77}
export TZ=Asia/Tokyo
sha=$(git rev-parse --short HEAD)
root=/Volumes/KIOXIA/eddington-1919-cache/v3-capture
[ -d /Volumes/KIOXIA ] || root=/private/tmp/v3-capture
out="$root/$sha/seed$seed-$(date '+%Y%m%d-%H%M%S')"
mkdir -p "$out"
exec > >(tee "$out/run.log") 2>&1
printf 'START %s\n' "$(date '+%F %T %Z')"
godot=/Applications/Godot.app/Contents/MacOS/Godot
status=0
"$godot" --path . --resolution 1920x1080 --fixed-fps 60 --always-on-top \
  --log-file "$out/godot.log" --write-movie "$out/clip.avi" \
  --script res://tools/v3_capture/capture.gd -- --seed="$seed" --out="$out" || status=$?
if command -v ffmpeg >/dev/null 2>&1 && [ -f "$out/clip.avi" ]; then
  ffmpeg -nostdin -hide_banner -loglevel warning -i "$out/clip.avi" \
    -c:v libx264 -preset slow -crf 14 -pix_fmt yuv420p -c:a aac -movflags +faststart "$out/clip.mp4" \
    && rm -f "$out/clip.avi"
else
  echo 'ffmpeg not installed: clip.avi kept as written by Movie Maker'
fi
if grep -nE 'SHADER ERROR|SCRIPT ERROR|CAPTURE ERROR' "$out/godot.log"; then status=1; fi
printf 'END %s (exit %s)\nOUT %s\n' "$(date '+%F %T %Z')" "$status" "$out"
exit "$status"
