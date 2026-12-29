#!/bin/bash
# Verify the released PCK in an empty directory with only an external input driver.
set -euo pipefail
cd "$(dirname "$0")/../.."
app=$(cd "$1" && pwd)
pck="$app/Contents/Resources/Eddington1919.pck"
if [[ -s v3/ridge/field_motion.tres ]]; then export EDD_REQUIRE_MOCAP=1; fi
codesign --verify --deep --strict "$app"
test -s "$pck"
work=$(mktemp -d "$PWD/build/ridge/verified-XXXXXX")
echo "$work"
cp tools/ridge/crossing.gd "$work/crossing.gd"
mkdir "$work/empty"
cd "$work/empty"
export EDD_TEST_DEADLINE=160 EDD_SETTINGS_PATH="$work/options.cfg"
for route in high low wet; do
  export EDD_ROUTE=$route EDD_EXPEDITION_SAVE="$work/$route.dat"
  log="$work/$route.log"
  # The packaging smoke test created a genuine Cambridge journal.
  # Try both a new player and one returning with a journal in progress.
  if [[ $route == wet && -s "$app/../smoke.dat" ]]; then
    cp "$app/../smoke.dat" "$EDD_EXPEDITION_SAVE"
  fi
  if ! perl -e 'alarm shift; exec @ARGV' 175 godot --headless --main-pack "$pck" --fixed-fps 60 --script "$work/crossing.gd" >"$log" 2>&1 ||
      ! grep -q "Ridge PASS $route checkpoints 7" "$log" ||
      grep -Eq 'ERROR:|FAIL:|leaked at exit' "$log"; then
    tail -35 "$log"
    exit 1
  fi
  if [[ $route == wet && -s "$app/../smoke.dat" ]]; then
    cmp "$app/../smoke.dat" "$EDD_EXPEDITION_SAVE"
    echo "Cambridge journal unchanged"
  else
    test ! -e "$EDD_EXPEDITION_SAVE"
  fi
  grep -E 'Ridge PASS|Observation ready' "$log"
done
