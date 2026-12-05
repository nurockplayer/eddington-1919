#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."
printf '%s\n' 'Esc opens or closes the case. Tab moves focus. Arrows and Enter turn the controls.'
exec godot --path . "$@" res://v3/settings/scenes/settings_case.tscn
