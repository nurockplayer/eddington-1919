#!/bin/sh
set -eu

project="$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)"
showcase=res://v3/showcases/act2_storm_b/act2_storm_b_showcase.gd

godot --headless --path "$project" --import
exec godot --path "$project" --rendering-method forward_plus --resolution 1600x900 --script "$showcase" -- "$@"
