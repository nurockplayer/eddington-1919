#!/bin/sh
set -eu
private=$(mktemp -d)
trap 'rm -rf "$private"' EXIT
export EDD_SETTINGS_PATH="$private/settings.cfg" EDD_EXPEDITION_SAVE="$private/save.dat"
script=res://tools/ridge/reset.gd
godot --headless --path . --check-only --script "$script"
perl -e 'alarm shift; exec @ARGV' "${1:-60}" godot --headless --path . --fixed-fps 60 --script "$script"
