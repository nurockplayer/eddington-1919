#!/bin/bash
# Run via tachi-run --host --gpu. Capture the playable camera without taking focus.
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/ridge
out=$(mktemp -d "$PWD/build/ridge/metal-XXXXXX")
echo "$out"
touch "$out/stdout" "$out/stderr"
/usr/bin/open -n -g -j -W -a /Applications/Godot.app \
  --stdout "$out/stdout" --stderr "$out/stderr" \
  --env "EDD_RIDGE_CAPTURE=$out" --env EDD_TEST_DEADLINE=235 \
  --env "EDD_SETTINGS_PATH=$out/options.cfg" --env "EDD_EXPEDITION_SAVE=$out/save.dat" --env EDD_ROUTE="${1:-high}" \
  --args --path "$PWD" --resolution 1440x810 --disable-vsync --audio-driver Dummy \
  --fixed-fps 60 --script res://tools/ridge/crossing.gd
tail -18 "$out/stdout"
if grep -E 'ERROR:|leaked at exit|FAIL:' "$out"/{stderr,stdout}; then exit 1; fi
grep -q "Ridge PASS" "$out/stdout"
for scene in 01-approach 02-leap 03-stone 03-climb 04-fork 05-crossing 06-capstan 06-grip 07-run 08-sight 08-promise 08-delivery 09-observe 10-totality 11-prints; do
  test -s "$out/$scene.png" || { echo "Missing $scene"; exit 1; }
done
