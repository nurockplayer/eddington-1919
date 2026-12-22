#!/bin/sh
set -eu

repo=$(CDPATH='' cd -- "$(dirname -- "$0")/../../.." && pwd)
exec godot --path "$repo" res://v3/acts/sobral_archive/scenes/sobral_table.tscn "$@"
