#!/bin/bash
set -euo pipefail
REPO="$(cd "$(dirname "$0")/../../.." && pwd)"
SCENE=res://v3/showcases/epilogue_museum/epilogue_museum_showcase.gd

if [[ ${1:-} == --capture-dir ]]; then
    exec godot --path "$REPO" --rendering-method forward_plus --resolution 1920x1080 \
        --script "$SCENE" -- "$@"
fi
exec godot --path "$REPO" --rendering-method forward_plus --script "$SCENE" "$@"
