#!/bin/sh
set -eu

project=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
showcase="res://v3/showcases/title_cosmos_a"
if [ "${1:-}" = "--capture-dir" ]; then
    capture_dir=${2:?Pass --capture-dir with an output directory}
    case "$capture_dir" in
        /*) ;;
        *) capture_dir="$PWD/$capture_dir" ;;
    esac
    exec godot --path "$project" --rendering-method forward_plus --audio-driver Dummy \
        --script "$showcase/capture_showcase.gd" -- --capture-dir "$capture_dir"
fi
exec godot --path "$project" --rendering-method forward_plus --resolution 1600x900 \
    "$showcase/title_cosmos_showcase.tscn" "$@"
