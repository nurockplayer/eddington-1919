#!/bin/sh
set -eu
cd "$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"
if [ ! -f .godot/editor/filesystem_cache10 ] || [ ! -f .godot/global_script_class_cache.cfg ]; then
    godot --headless --path . --import
fi
exec godot --path . --rendering-method forward_plus res://v3/masterpiece_hub.tscn "$@"
