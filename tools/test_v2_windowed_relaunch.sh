#!/bin/bash
# Run on a host with a display after importing the project.
set -euo pipefail
cd "$(dirname "$0")/.."

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
export HOME="$scratch/home" XDG_DATA_HOME="$scratch/data" EDD_SETTINGS_PATH="$scratch/settings.cfg"
unset EDD_LOCALE EDD_PSEUDO_JSON

run_godot() {
  perl -e 'alarm shift; exec @ARGV' 1500 godot --path . "$@"
}

run_godot --headless --check-only --script tests/relaunch_driver.gd
for phase in live-video-save live-video-relaunch; do
  run_godot --windowed --resolution 1152x648 --always-on-top --fixed-fps 60 \
    --main-loop V2RelaunchDriver res://scenes/v2/game_root.tscn -- "$phase"
done

echo 'v2 windowed relaunch suite: 1 passed, 0 failures'
