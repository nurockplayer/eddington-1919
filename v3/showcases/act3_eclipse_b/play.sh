#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
entry=res://v3/showcases/act3_eclipse_b/act3_eclipse_b_showcase.gd

case "${1:-}" in
	--capture-dir)
		exec godot --path "$root" --rendering-method forward_plus --resolution 1920x1080 --script "$entry" -- "$@"
		;;
	*)
		exec godot --path "$root" --rendering-method forward_plus --resolution 1920x1080 --script "$entry" "$@"
		;;
esac
