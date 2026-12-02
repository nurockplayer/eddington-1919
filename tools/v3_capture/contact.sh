#!/bin/bash
# Run from the worktree root inside a windowed tachi-run slot.
set -euo pipefail
export TZ=Asia/Tokyo
baseline=${1:?Pass the seed-77 frame directory from 6f183762}
sha=$(rtk git rev-parse HEAD)
out="/Volumes/KIOXIA/eddington-1919-cache/director/accept/pr827/$sha"
test -d /Volumes/KIOXIA
mkdir -p "$out"
scratch=$(mktemp -d "$out/movie-XXXXXX")

# Movie Maker uses the project window override for its recording size.
(set -o noclobber
cat > override.cfg <<'CFG'
[display]
window/size/window_width_override=1920
window/size/window_height_override=1080

[editor]
movie_writer/video_quality=0.55
CFG
)
trap 'rm -f override.cfg "$scratch/raw.avi" "$scratch/settings.cfg" "$scratch/clip.mp4"; rmdir "$scratch"' EXIT
trap 'exit 143' TERM
cat > "$scratch/settings.cfg" <<'CFG'
[ui]
text_scale=1.0
reduced_motion=false
[gameplay]
slower_totality=false
CFG
attempt=$(~/.local/bin/python3 tools/windowed_capture.py --settings "$scratch/settings.cfg" \
  --wall-seconds 2100 --first-frame-seconds 120 --expect '40:*.png' --expect '12:cloud_*.png' \
  --expect '6:bead_*.png' --expect '9:bead-light_*.png' --expect '1:kneeling-vs-standing.png' --expect '1:movie-range' \
  --engine-arg=--resolution --engine-arg=1920x1080 --engine-arg=--language --engine-arg=zh_TW \
  --engine-arg=--write-movie --engine-arg="$scratch/raw.avi" \
  "$out" res://tools/v3_capture/contact.gd)
ring=$(~/.local/bin/python3 tools/v3_capture/check_ring.py "$attempt") || {
  printf '%s\n' "$ring" >&2
  exit 1
}
printf '%s\n' "$ring"
printf '| cloud-sun-grid-native.png | 1760×960 grid of native sky crops, clear/thin/thick by row | %s |\n' \
  "$(date '+%F %T %Z')" >> "$attempt/frames.md"
corona=$(~/.local/bin/python3 tools/v3_capture/check_corona.py "$attempt") || {
  printf '%s\n' "$corona" >&2
  exit 1
}
printf '%s\n' "$corona"
read -r first count < "$attempt/movie-range"
start=$(awk -v frames="$first" 'BEGIN {printf "%.9f", frames / 60}')
duration=$(awk -v frames="$count" 'BEGIN {printf "%.9f", frames / 60}')
ffmpeg -nostdin -hide_banner -loglevel error -i "$scratch/raw.avi" \
  -vf "trim=start_frame=$first:end_frame=$((first + count)),setpts=PTS-STARTPTS" \
  -af "atrim=start=$start:duration=$duration,asetpts=PTS-STARTPTS" \
  -c:v libx264 -threads 2 -preset veryfast \
  -crf 15 -pix_fmt yuv420p -c:a aac -movflags +faststart "$scratch/clip.mp4"
metadata=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,r_frame_rate,nb_frames \
  -of csv=p=0 "$scratch/clip.mp4")
test "$metadata" = "1920,1080,60/1,$count" || { printf 'Unexpected clip metadata %s\n' "$metadata" >&2; exit 1; }
mv "$scratch/clip.mp4" "$out/clip.mp4"

mkdir -p "$out/before"
for frame in 02_t-10 04_t0+3 05_work_mid 07_c3-1 08_c3+1 09_c3+3 10_receipt; do
  cp "$baseline/$frame.png" "$out/before/"
done
cp "$baseline/frames.md" "$out/before/"
after=${attempt##*/}
cat > "$out/index.md" <<EOF
# Sundy N1–N5

Seed 77. Full stills and clip are 1920×1080. The kneeling crop is 630×390 at native scale. Locale zh_TW, text scale 100%, reduced motion off.
Baseline 6f183762 from \`$baseline\`; candidate $sha.
Baseline command \`tools/v3_capture/capture.sh 77\`. Candidate command \`tachi-run --heavy --host --est 40m -- tools/v3_capture/contact.sh $baseline\`.
Frame states and JST timestamps are in [before](before/frames.md) and [after]($after/frames.md). The [launcher log]($after/render.log) records the Godot arguments.

| Issue | State | Before | After |
| --- | --- | --- | --- |
| N1 | Corona at C3−1 s | [PNG](before/07_c3-1.png) | [PNG]($after/07_c3-1.png) |
| N1 | Returning limb at C3+1 s | [PNG](before/08_c3+1.png) | [PNG]($after/08_c3+1.png) |
| N1 | Returning limb burst at C3+0.25 s | | [PNG]($after/11_c3+0.25.png) |
| N1 | Returning limb burst at C3+0.5 s | | [PNG]($after/14_c3+0.5.png) |
| N2 | Daylight return at C3+3 s | [PNG](before/09_c3+3.png) | [PNG]($after/09_c3+3.png) |
| N2 | Late tonal steps and full daylight | | [C3+8 s]($after/12_c3+8.png), [C3+10 s]($after/13_c3+10.png) |
| N3 | Left corona at T0+3 s, protected look-up | [PNG](before/04_t0+3.png) | [PNG]($after/04_t0+3.png) |
| N4 | Ground and figures at mid-totality in the work view | [PNG](before/05_work_mid.png) | [PNG]($after/05_work_mid.png) |
| Figures | Kneeling and standing neighbours at C3+3 s | | [Native crop]($after/kneeling-vs-standing.png) |
| N5 | Bottom edge at T−10 s | [PNG](before/02_t-10.png) | [PNG]($after/02_t-10.png) |
| N5 | Plate receipt | [PNG](before/10_receipt.png) | [PNG]($after/10_receipt.png) |

| Seed-77 cloud field | Totality (T0+3 s) | C3+0.25 s | C3+0.5 s | C3+1 s |
| --- | --- | --- | --- | --- |
| Clear | [PNG]($after/cloud_totality_clear.png) | [PNG]($after/cloud_c3_clear.png) | [PNG]($after/cloud_c3p05_clear.png) | [PNG]($after/cloud_c3p1_clear.png) |
| Thin | [PNG]($after/cloud_totality_thin.png) | [PNG]($after/cloud_c3_thin.png) | [PNG]($after/cloud_c3p05_thin.png) | [PNG]($after/cloud_c3p1_thin.png) |
| Thick | [PNG]($after/cloud_totality_thick.png) | [PNG]($after/cloud_c3_thick.png) | [PNG]($after/cloud_c3p05_thick.png) | [PNG]($after/cloud_c3p1_thick.png) |

[Native 1:1 sky grid]($after/cloud-sun-grid-native.png) has the same rows and columns as the cloud table.

| Returning bead, 4× | C3+0.25 s | C3+0.5 s | C3+1 s |
| --- | --- | --- | --- |
| Clear | [PNG]($after/bead_c3_clear.png) | [PNG]($after/bead_c3p05_clear.png) | [PNG]($after/bead_c3p1_clear.png) |
| Thin | [PNG]($after/bead_c3_thin.png) | [PNG]($after/bead_c3p05_thin.png) | [PNG]($after/bead_c3p1_thin.png) |

Core diameters use the vertical half-maximum span connected to the peak in each native bead light profile. Limb gaps measure the nearest edge of that contour against the lunar radius, rounded to native pixels. Brightness uses 8-bit luminance. The halo radius is where the outward median halo falls below the brightest corona ray within 150 px. Spike reach is measured from the core centre to the last pixel at least 12 levels above the halo and brighter than that ray.

$corona

\`\`\`
$ring
\`\`\`

[Clip](clip.mp4) at 60 fps, $count frames from T−30 s before second contact through C3+15 s.
EOF
printf 'CAPTURE verified %s\n' "$out/index.md"
