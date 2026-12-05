#!/bin/sh
set -eu

project=$(CDPATH='' cd -- "$(dirname "$0")/../../.." && pwd)
showcase=res://v3/showcases/act4_darkroom_b/act4_darkroom_b_showcase.tscn

godot --headless --path "$project" --import
exec godot --path "$project" --rendering-method forward_plus --resolution 1920x1080 "$showcase" -- "$@"
