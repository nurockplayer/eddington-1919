#!/bin/sh
set -eu
cd "$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"
godot --headless --path . --import
exec godot --path . --rendering-method forward_plus res://v3/masterpiece_hub.tscn "$@"
