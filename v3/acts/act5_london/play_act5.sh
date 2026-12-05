#!/bin/sh
set -eu

act_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo_dir=$(CDPATH= cd -- "$act_dir/../../.." && pwd)
exec godot --path "$repo_dir" --rendering-method forward_plus --resolution 1920x1080 --max-fps 60 \
    --scene res://v3/acts/act5_london/scenes/burlington_hall.tscn "$@"
