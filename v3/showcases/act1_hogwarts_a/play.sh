#!/usr/bin/env bash
set -euo pipefail

showcase=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
repo=$(cd -- "$showcase/../../.." && pwd -P)
scene=res://v3/showcases/act1_hogwarts_a/act1_hogwarts_showcase.tscn

shopt -s nullglob
for asset in "$showcase"/assets/*.glb; do
    cached=("$repo"/.godot/imported/"${asset##*/}"-*.scn)
    if (( ${#cached[@]} == 0 )) || [[ "$asset" -nt "${cached[0]}" ]]; then
        godot --headless --path "$repo" --import
        break
    fi
done

command=(godot --path "$repo" --rendering-method forward_plus --windowed --language en --scene "$scene" -- "$@")
if [[ -z "${EDD_CAPTURE_COMMAND:-}" ]]; then
    printf -v EDD_CAPTURE_COMMAND '%q ' "${command[@]}"
    export EDD_CAPTURE_COMMAND
fi
export EDD_CAPTURE_GODOT_COMMAND="$EDD_CAPTURE_COMMAND"
exec "${command[@]}"
