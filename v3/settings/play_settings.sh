#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."
printf '%s\n' 'Up and Down move focus. Left, Right and Enter turn the controls. Esc closes the case.'
exec godot --path . "$@" res://v3/settings/scenes/settings_case.tscn
