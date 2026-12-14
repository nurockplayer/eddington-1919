#!/bin/sh
set -eu
cd "$(dirname "$0")/../../.."
showcase=res://v3/showcases/act2_storm_a/act2_storm_showcase.gd
godot --headless --path . --import
exec godot --path . --rendering-method forward_plus --resolution 1600x900 --max-fps 60 --script "$showcase" -- "$@"
