#!/bin/bash
# Run from this Godot project's root, after the first asset import.
# Stage a separate macOS game. No changes to the original entry point or saves.
set -euo pipefail
cd "$(dirname "$0")/../.."
dest="$PWD/build/campaign/$(date +%Y%m%d-%H%M%S)"
stage="$dest/stage"
mkdir -p "$stage"
echo "$dest"
cp -cR .godot THIRD_PARTY_NOTICES.md addons assets icon.svg icon.svg.import locale project.godot scenes scripts shaders slice3d tools v3 export_presets.cfg "$stage/"
sed -i '' -e 's@^config/name=.*@config/name="Eddington1919"@' \
  -e 's@^config/custom_user_dir_name=.*@config/custom_user_dir_name="Eddington1919-Campaign"@' \
  -e 's@^run/main_scene=.*@run/main_scene="res://v3/campaign/campaign.tscn"@' "$stage/project.godot"
if [[ ${EDD_RIDGE:-0} = 1 ]]; then
  sed -i '' 's@^run/main_scene=.*@run/main_scene="res://v3/ridge/trail.tscn"@' "$stage/project.godot"
fi
sed -i '' -e 's@^include_filter="@include_filter="v3/astronomy/data/hyades_1919.json, @' \
  -e 's@^exclude_filter="@exclude_filter="v3/campaign/test_*.gd, v3/campaign/solve_*.gd, v3/expedition/test_*.gd, v3/cloudbreak/test_*.gd, @' \
  -e 's@^application/bundle_identifier=.*@application/bundle_identifier="io.github.nurockplayer.eddington1919.campaign"@' "$stage/export_presets.cfg"

export EDD_SETTINGS_PATH="$dest/export-settings.cfg"
export EDD_EXPEDITION_SAVE="$dest/smoke.dat"
app="$dest/Eddington1919.app"
godot --headless --path "$stage" --export-release macOS "$app" >"$dest/export.log" 2>&1 || { tail -40 "$dest/export.log"; exit 1; }
codesign --verify --deep --strict "$app"
perl -e 'alarm shift; exec @ARGV' 170 "$app/Contents/MacOS/Eddington1919" --headless -- --package-smoke >"$dest/launch.log" 2>&1 || { tail -40 "$dest/launch.log"; exit 1; }
cat "$dest/launch.log"
if [[ ${EDD_RIDGE:-0} = 1 ]]; then grep -q 'PACKAGE_SMOKE ridge' "$dest/launch.log"; fi
grep -q 'PACKAGE_SMOKE campaign' "$dest/launch.log"
grep -q 'PACKAGE_SMOKE expedition' "$dest/launch.log"
if grep -E 'ERROR:|SCRIPT ERROR|leaked at exit' "$dest/launch.log" "$dest/export.log"; then exit 1; fi
/bin/bash tools/keep_runs.sh "$dest"
echo "Verified $app"
