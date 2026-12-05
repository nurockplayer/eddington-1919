#!/bin/sh
set -eu

act_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$act_dir/../../.." && pwd)
cd "$root"
tachi-run --host -- godot --headless --path . --import
exec tachi-run --host -- godot --path . "$@" res://v3/acts/october_court/scenes/october_court.tscn -- --october-court
