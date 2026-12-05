#!/bin/sh
set -eu
repo_root=$(CDPATH='' cd -- "$(dirname -- "$0")/../../.." && pwd)
exec godot --path "$repo_root" --rendering-method forward_plus --resolution 1920x1080 \
    res://v3/acts/act2_voyage/scenes/voyage_cabin.tscn "$@"
