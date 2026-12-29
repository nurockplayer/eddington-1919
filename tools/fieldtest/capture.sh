#!/bin/bash
# Run inside a GPU window. Snapshot the entire imported project before launching.
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build
out=$(mktemp -d "$PWD/build/fieldtest-$(date +%Y%m%d-%H%M%S)-XXXXXX")
echo "$out"
mkdir "$out/game"
cp -cR .godot addons assets icon.svg icon.svg.import locale project.godot scenes scripts shaders slice3d tools v3 "$out/game/"
cd "$out/game"
export EDD_SETTINGS_PATH="$out/options.cfg" EDD_TEST_DEADLINE=90
godot --headless --path . --check-only --script res://v3/campaign/test_campaign.gd
godot --headless --path . --script res://v3/campaign/test_prints.gd >"$out/preflight.log" 2>&1 || { tail -40 "$out/preflight.log"; exit 1; }
grep '19 images, 0 failures' "$out/preflight.log"
touch "$out/stdout" "$out/stderr"
/usr/bin/open -n -g -j -W -a /Applications/Godot.app \
  --stdout "$out/stdout" --stderr "$out/stderr" \
  --env "EDD_CAPTURE_DIR=$out" --env EDD_TEST_DEADLINE=390 --env "EDD_SETTINGS_PATH=$out/render.cfg" \
  --args --path "$PWD" --resolution 1600x900 --disable-vsync --audio-driver Dummy --script res://v3/campaign/test_campaign.gd
tail -14 "$out/stdout"
grep 'wide frame interval' "$out/stdout"
grep -q 'Campaign story: 0 failures' "$out/stdout"
if grep -E 'SCRIPT ERROR|ERROR:|SHADER ERROR|FAIL:|leaked at exit' "$out"/{preflight.log,stdout,stderr};then exit 1;fi
for scene in 01-dome college-enlarged invitation-0 invitation-1 pencil-choice one-notch shore-1 test-lamp 07-corona 08-wide kit-six wind-in-the-lens last-seconds first-light voyage-6-lamp-3 voyage-6-lamp-7 rain-1 rain-1-empty hearing-7-projected-2 hearth-1 18-finale; do
  test -s "$out/$scene.png" || { echo "Missing $scene"; exit 1; }
done
grep 'WARNING:' "$out/stderr" || true
frames=$(find "$out" -maxdepth 1 -name '*.png' -size +10k | wc -l)
echo "Metal frames: $frames"
test "$frames" -ge 101
/bin/bash tools/keep_runs.sh "$out"
