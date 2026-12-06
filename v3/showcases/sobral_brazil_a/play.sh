#!/bin/sh
set -eu
showcase=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH='' cd -- "$showcase/../../.." && pwd)
exec godot --path "$root" --rendering-method forward_plus \
    --script res://v3/showcases/sobral_brazil_a/sobral_brazil_showcase.gd -- "$@"
