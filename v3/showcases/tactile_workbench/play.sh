#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
showcase="res://v3/showcases/tactile_workbench/tactile_workbench_showcase.gd"

if ! compgen -G "$root/.godot/imported/workbench.glb-*.scn" >/dev/null ||
   ! compgen -G "$root/.godot/imported/instruments.glb-*.scn" >/dev/null; then
    godot --headless --path "$root" --import
fi
exec godot --path "$root" --rendering-method forward_plus --resolution 1920x1080 --script "$showcase" -- "$@"
