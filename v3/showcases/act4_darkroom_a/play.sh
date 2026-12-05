#!/bin/sh
set -eu
showcase=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
repo=$(CDPATH='' cd -- "$showcase/../../.." && pwd)
exec godot --path "$repo" --rendering-method forward_plus --resolution 1920x1080 \
  res://v3/showcases/act4_darkroom_a/act4_darkroom_showcase.tscn -- "$@"
