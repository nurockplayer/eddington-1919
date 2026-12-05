#!/usr/bin/env bash
set -euo pipefail

repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)"
godot --headless --path "$repo" --import
exec godot --path "$repo" --rendering-method forward_plus --scene res://v3/acts/act4_darkroom/scenes/darkroom_room.tscn --windowed --resolution 1920x1080 "$@"
