#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."
exec godot --path . --rendering-method forward_plus --resolution 1920x1080 --max-fps 60 \
	"$@" res://v3/shaders/scenes/shader_showcase.tscn
