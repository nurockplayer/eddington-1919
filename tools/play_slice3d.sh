#!/usr/bin/env bash
set -euo pipefail

repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
exec godot --path "$repo" --scene res://slice3d/scenes/bench.tscn --windowed --resolution 1920x1080 "$@"
