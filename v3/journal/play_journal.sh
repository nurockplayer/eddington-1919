#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."
exec nice -n 15 godot --path . --script res://v3/journal/standalone.gd "$@"
