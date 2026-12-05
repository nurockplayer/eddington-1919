#!/bin/sh
set -eu
project=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
exec godot --path "$project" --rendering-method forward_plus --windowed \
  --resolution 1280x720 --script res://v3/showcases/act3_eclipse_a/act3_eclipse_showcase.gd -- "$@"
