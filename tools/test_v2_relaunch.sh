#!/bin/bash
# Each phase starts and normally quits the v2 game.
set -euo pipefail
cd "$(dirname "$0")/.."

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir "$scratch/journey" "$scratch/video"

run_godot() {
  local series=$1
  shift
  # Godot uses HOME on macOS and XDG_DATA_HOME on Linux for user://.
  env -u EDD_LOCALE -u EDD_PSEUDO_JSON HOME="$scratch/$series/home" \
    XDG_DATA_HOME="$scratch/$series/data" EDD_SETTINGS_PATH="$scratch/$series/settings.cfg" \
    EDD_TEST_DEADLINE=30 perl -e 'alarm shift; exec @ARGV' 1500 \
    godot --headless --path . "$@"
}

run_phase() {
  local series=$1
  shift
  run_godot "$series" --fixed-fps 60 --main-loop V2RelaunchDriver res://scenes/v2/game_root.tscn -- "$@"
}

# Refresh Godot's global class cache so --main-loop can find V2RelaunchDriver.
run_godot journey --import
run_godot journey --check-only --script tests/relaunch_driver.gd

run_phase journey journey-save | tee "$scratch/journey.log"
checkpoint=$(sed -n 's/^RELAUNCH_CHECKPOINT //p' "$scratch/journey.log")
run_phase journey journey-continue "$checkpoint"
run_phase journey journey-archive-continue "$checkpoint"
run_phase journey journey-complete

run_phase video video-save
run_phase video video-fullscreen
run_phase video video-windowed

echo 'v2 relaunch suite: 2 passed, 0 failures'
