#!/bin/bash
# Run once inside the tachi-run heavy host GPU job.
set -euo pipefail

output=$1
before_sha=$2
main_sha=$3
repo=$(git rev-parse --show-toplevel)
python="$HOME/.local/bin/python3"
script=v3/tools/capture_act3_moving.gd
mkdir -p "$output"
tmp=$(mktemp -d "$output/worktrees.XXXXXXXX")
cleanup() {
    local result=$?
    for build in pre-1318 main; do
        if [[ -d "$tmp/$build" ]]; then
            git worktree remove --force "$tmp/$build" || result=1
        fi
    done
    rmdir "$tmp" || result=1
    exit "$result"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

capture() {
    set -e
    local build=$1 sha=$2 width=$3 height=$4
    shift 4
    local -a capture_args=("$width" "$height" "$build")
    git worktree add --detach "$tmp/$build" "$sha" >&2
    cp "$repo/$script" "$tmp/$build/$script"
    "$python" "$repo/tools/windowed_capture.py" --project "$tmp/$build" \
        --wall-seconds 1200 --first-frame-seconds 180 \
        --expect '20:storm-scene-*.png' --expect '20:c2-minus-10-scene-*.png' \
        "$@" "$output/$build" "res://$script" -- "${capture_args[@]}"
}

before=$(capture pre-1318 "$before_sha" 480 270 \
    --expect '20:storm-sky-*.png' --expect '20:storm-clear-*.png' \
    --expect '20:c2-minus-10-sky-*.png' --expect '20:c2-minus-10-clear-*.png')
current=$(capture main "$main_sha" 240 135)
"$python" "$repo/v3/tools/measure_act3_moving.py" "$output" "$before" "$current" "$before_sha" "$main_sha"
