#!/bin/sh
set -eu
repo_root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
export EDD_SETTINGS_PATH="${EDD_SETTINGS_PATH:-user://epic_v3.cfg}"
exec godot --path "$repo_root" --rendering-method forward_plus \
    res://v3/director/scenes/title_cosmos.tscn "$@"
