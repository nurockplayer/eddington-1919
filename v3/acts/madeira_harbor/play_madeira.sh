#!/bin/sh
set -eu

cd "$(dirname "$0")/../../.."
exec godot --path . res://v3/acts/madeira_harbor/scenes/madeira_table.tscn "$@"
