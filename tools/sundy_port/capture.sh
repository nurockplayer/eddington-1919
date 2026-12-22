#!/bin/bash
# Run from the candidate worktree. Only the windowed capture holds the GPU slot.
set -euo pipefail
export TZ=Asia/Tokyo
pr=${1:?Pass the draft PR number}
baseline=${2:?Pass the baseline main SHA}
sha=$(rtk git rev-parse HEAD)
out="/Volumes/KIOXIA/eddington-1919-cache/director/accept/pr-$pr/$sha"
mkdir -p "$out"
scratch=$(mktemp -d "$out/movie-XXXXXX")
(set -o noclobber
cat > override.cfg <<'CFG'
[display]
window/size/window_width_override=1920
window/size/window_height_override=1080

[editor]
movie_writer/video_quality=0.75
CFG
)
trap 'rm -f override.cfg "$scratch/raw.avi" "$scratch/settings.cfg" "$scratch/launcher.stdout"; rmdir "$scratch"' EXIT
trap 'exit 143' TERM
cat > "$scratch/settings.cfg" <<'CFG'
[ui]
text_scale=1.0
reduced_motion=false
[gameplay]
slower_totality=false
CFG
EDD_LOCALE=en tachi-run --heavy --host --est 25m -- ~/.local/bin/python3 tools/windowed_capture.py --settings "$scratch/settings.cfg" \
  --wall-seconds 1500 --first-frame-seconds 180 --expect '41:*.png' --expect '5:*.csv' --expect '1:movie-ranges' \
  --engine-arg=--resolution --engine-arg=1920x1080 --engine-arg=--language --engine-arg=en \
  --engine-arg=--write-movie --engine-arg="$scratch/raw.avi" "$out" res://tools/sundy_port/capture.gd | tee "$scratch/launcher.stdout"
attempt=$(sed -n '/^\/Volumes\/.*\/attempt-[^/]*$/p' "$scratch/launcher.stdout")
mv "$scratch/raw.avi" "$attempt/raw.avi"
after=${attempt##*/}
cat > "$out/index.md" <<EOF_INDEX
# Sundy finale capture matrix

Main baseline $baseline. Candidate $sha. Captured $(date '+%F %T %Z').

English, text scale 100%, reduced motion off, normal totality timing. The real v2 station follows each unforced gap and closes 0.5 game seconds after it ends. Seed 64 also carries the final open shutter to C3. Seed 7 holds Look Up from two real seconds before C3. Each clip begins before the final close and ends with Space revealing the first v2 debrief line. Stills and clips are native 1920×1080. Clips are 60 fps.

Command: bash tools/sundy_port/capture.sh $pr $baseline.

[First clip frame]($after/clip-start.png) · [Still states and JST timestamps]($after/frames.md) · [Engine command and log]($after/render.log) · [Settings]($after/settings.cfg)

| Seed / trace | Clip | Frame telemetry | Frames | Final close (game s) | C3 density |
| --- | --- | --- | ---: | ---: | ---: |
EOF_INDEX
while read -r tag first count closed density; do
  start=$(awk -v frames="$first" 'BEGIN {printf "%.9f", frames / 60}')
  duration=$(awk -v frames="$count" 'BEGIN {printf "%.9f", frames / 60}')
  clip="$attempt/$tag.mp4"
  nice -n 15 ffmpeg -nostdin -hide_banner -loglevel error -threads 2 -i "$attempt/raw.avi" \
    -filter_threads 1 -vf "trim=start_frame=$first:end_frame=$((first + count)),setpts=PTS-STARTPTS" \
    -af "atrim=start=$start:duration=$duration,asetpts=PTS-STARTPTS" \
    -c:v libx264 -threads 2 -preset veryfast -crf 15 -pix_fmt yuv420p -c:a aac -movflags +faststart "$clip"
  metadata=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,r_frame_rate,nb_frames -of csv=p=0 "$clip")
  test "$metadata" = "1920,1080,60/1,$count"
  printf '| %s | [MP4](%s/%s.mp4) | [CSV](%s/%s.csv) | %s | %s | %s |\n' \
    "$tag" "$after" "$tag" "$after" "$tag" "$count" "$closed" "$density" >> "$out/index.md"
done < "$attempt/movie-ranges"
printf '\nClips use area-downsampled 8-bit luma on every frame (128×72). A blank frame has a luma range below 4. Temporal change is the mean absolute pixel delta from C3−1 s through C3+10 s. Cloud edge change is the largest difference between adjacent sky-row means from C3 through +1 s.\n\nThe lock step compares consecutive native camera and solar positions. Stills use 8-bit luminance with 135 as the bright lunar-interior threshold. The thick-seed bead sample excludes the ordinary solar crescent. Limb gap measures the connected half-contrast contour around the brightest pixel near the returning limb.\n\n' >> "$out/index.md"
nice -n 15 ~/.local/bin/python3 tools/sundy_port/measure.py "$attempt" | tee -a "$out/index.md"
rm "$attempt/raw.avi"
printf 'CAPTURE verified %s\n' "$out/index.md"
