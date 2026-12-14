#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
exec godot --path "$project_root" res://v3/camera/scenes/camera_rig_demo.tscn "$@"
