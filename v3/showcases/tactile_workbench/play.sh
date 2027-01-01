#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
showcase="res://v3/showcases/tactile_workbench/tactile_workbench_showcase.gd"

for model in workbench instruments; do
    source="$root/v3/showcases/tactile_workbench/assets/$model.glb"
    imported=("$root/.godot/imported/$model.glb-"*.scn)
    if [[ ! -f "${imported[0]}" || "$source" -nt "${imported[0]}" ]]; then
        godot --headless --path "$root" --import
        break
    fi
done
exec godot --path "$root" --rendering-method forward_plus --resolution 1920x1080 --script "$showcase" -- "$@"
