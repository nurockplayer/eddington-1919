#!/bin/sh
set -eu

folder=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
project=$(CDPATH='' cd -- "$folder/../../.." && pwd)
entry=res://v3/showcases/title_cosmos_b/title_cosmos_b_showcase.gd

exec godot --path "$project" --rendering-method forward_plus --windowed --script "$entry" -- "$@"
