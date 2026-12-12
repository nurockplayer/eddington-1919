#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."
exec nice -n 15 godot --path . res://v3/journal/scenes/standalone.tscn "$@"
