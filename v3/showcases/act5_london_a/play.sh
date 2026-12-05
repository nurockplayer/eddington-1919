#!/bin/sh
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../../.." && pwd)
if [ "$#" -eq 2 ] && [ "$1" = --capture-dir ]; then
  case $2 in
    /*|res://*|user://*|'') ;;
    *) set -- "$1" "$PWD/$2" ;;
  esac
fi
exec godot --path "$root" --rendering-method forward_plus --resolution 1600x900 \
  --script res://v3/showcases/act5_london_a/launch.gd -- "$@"
