#!/bin/sh
set -eu

repo=$(CDPATH="" cd -- "$(dirname -- "$0")/../../.." && pwd)
exec godot --path "$repo" --rendering-method forward_plus \
  res://v3/showcases/cinema_trailer/cinema_trailer_showcase.tscn -- "$@"
