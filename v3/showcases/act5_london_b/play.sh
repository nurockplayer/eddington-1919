#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo=$(CDPATH= cd -- "$here/../../.." && pwd)
nice -n 15 godot --headless --path "$repo" --import
exec nice -n 15 godot --path "$repo" --rendering-method forward_plus --resolution 1920x1080 \
	--max-fps 60 --script res://v3/showcases/act5_london_b/act5_london_b_showcase.gd -- "$@"
