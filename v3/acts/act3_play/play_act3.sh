#!/bin/sh
set -eu

cd -- "$(dirname -- "$0")/../../.."
godot --headless --path . --import
exec godot --path . --scene res://v3/acts/act3_play/scenes/principe_play.tscn "$@"
