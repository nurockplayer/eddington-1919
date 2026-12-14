#!/bin/sh
set -eu

project=$(CDPATH='' cd -- "$(dirname -- "$0")/../../.." && pwd)
if [ "$#" -eq 2 ] && [ "$1" = "--capture-dir" ] && [ -n "$2" ]; then
    case "$2" in
        /*) ;;
        *) set -- "$1" "$PWD/$2" ;;
    esac
fi
exec godot --path "$project" --rendering-method forward_plus --resolution 1920x1080 \
    --script res://v3/showcases/act1_hogwarts_b/act1_hogwarts_b_showcase.gd -- "$@"
