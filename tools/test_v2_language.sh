#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
unset EDD_LOCALE EDD_PSEUDO_JSON

run_godot() {
  perl -e 'alarm shift; exec @ARGV' 1500 godot --headless --path . --fixed-fps 60 "$@"
}

for locale in en ja zh_TW ko; do
  case "$locale" in
    en) caption='Beyond the Clouds' ;;
    ja) caption='雲の向こう' ;;
    zh_TW) caption='雲層之後' ;;
    ko) caption='구름 너머' ;;
  esac
  mkdir "$scratch/$locale"
  export EDD_SETTINGS_PATH="$scratch/$locale/settings.cfg"
  run_godot --script tests/language_driver.gd -- "$locale"
  if ! run_godot res://scenes/v2/game_root.tscn -- --package-smoke >"$scratch/relaunch.log" 2>&1 ||
     ! grep -Fxq "locale=$locale" "$scratch/relaunch.log" ||
     ! grep -Fxq "PACKAGE_SMOKE title_caption=$caption" "$scratch/relaunch.log" ||
     ! grep -Fxq 'PACKAGE_SMOKE cambridge' "$scratch/relaunch.log"; then
    printf 'FAIL: relaunch expected locale=%s and title %s\n' "$locale" "$caption" >&2
    cat "$scratch/relaunch.log" >&2
    exit 1
  fi
  printf 'v2 language relaunch %s: %s\n' "$locale" "$caption"
done
echo 'v2 language suite: 4 UI selections and 4 relaunches passed'
