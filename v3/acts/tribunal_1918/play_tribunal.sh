#!/bin/sh
set -eu
act_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
cd -- "$act_dir/../../.."
tachi-run --host -- godot --headless --path . --import
exec tachi-run --host -- godot --path . \
  res://v3/acts/tribunal_1918/scenes/tribunal_desk.tscn "$@"
