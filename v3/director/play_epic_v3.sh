#!/bin/sh
set -eu
repo_root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
exec godot --path "$repo_root" --rendering-method forward_plus \
    res://v3/director/scenes/title_cosmos.tscn "$@"
