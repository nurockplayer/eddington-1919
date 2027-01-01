#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)"
godot --headless --path "$root" --import
exec godot --path "$root" --scene res://v3/acts/act1_enclosed_box/scenes/enclosed_box_demo.tscn "$@"
