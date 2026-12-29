#!/bin/bash
# Verify the signed app's actual PCK. No game sources are copied to the test directory.
set -euo pipefail
if [[ $# != 1 || ! -d $1/Contents ]]; then
  echo 'Usage: bash tools/fieldtest/archive.sh PATH/TO/Eddington1919.app' >&2
  exit 2
fi
app=$(cd "$1" && pwd)
# The shared lock lives as long as the open run directory, even across exec.
exec 9<"$(dirname "$app")"
perl -MFcntl=:flock -e 'flock(STDIN, LOCK_SH) or die "$!"' <&9
pck="$app/Contents/Resources/Eddington1919.pck"
test -s "$pck"
codesign --verify --deep --strict "$app"
cd "$(dirname "$0")/../.."
work=$(mktemp -d "$(dirname "$app")/validation-XXXXXX")
echo "$work"
cp tools/fieldtest/archive.gd "$work/start.gd"
zip -q "$work/inputs.zip" v3/cloudbreak/test_journey.gd v3/expedition/test_story.gd \
  v3/campaign/test_*.gd v3/campaign/solve_*.gd
mkdir "$work/empty"
cd "$work/empty"
export EDD_TEST_DEADLINE=420 EDD_SETTINGS_PATH="$work/settings.cfg" EDD_EXPEDITION_SAVE="$work/save.dat"
log="$work/story.log"
if ! perl -e 'alarm shift; exec @ARGV' 435 godot --headless --main-pack "$pck" \
    --script "$work/start.gd" -- "$work/inputs.zip" >"$log" 2>&1 ||
    ! grep -q 'Playing production archive Eddington1919-Campaign' "$log" ||
    ! grep -q 'Campaign story: 0 failures' "$log" ||
    grep -Eq 'ERROR:|FAIL:|leaked at exit' "$log"; then
  tail -40 "$log"
  exit 1
fi
grep -E 'Playing production archive|First opening, shared|Short crossing:|Two measured plates|Inputs in activities|Campaign story:' "$log"
