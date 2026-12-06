#!/bin/sh
set -eu

root="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
exec godot --path "$root" "$@" res://v3/achievements/scenes/medal_drawer.tscn -- --medal-preview
