#!/bin/sh
set -eu

cd -- "$(dirname -- "$0")/../../.."
exec godot --path . --scene res://v3/acts/act3_play/scenes/principe_play.tscn "$@"
