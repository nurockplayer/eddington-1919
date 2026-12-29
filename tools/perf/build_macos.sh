#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."

stamp=$(TZ=Asia/Tokyo date +%Y%m%d-%H%M)
builds=/Volumes/KIOXIA/eddington-1919-cache/builds
test -d /Volumes/KIOXIA/eddington-1919-cache
mkdir -p "$builds"
output="$builds/$stamp"
mkdir "$output"
app="$output/Eddington1919.app"
godot --headless --path . --export-release macOS "$app"
perl -e 'alarm shift; exec @ARGV' 1500 godot --headless --path . \
	--script tools/check_release_pack.gd -- "$app"/Contents/Resources/*.pck
executable=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")
EDD_SETTINGS_PATH="$output/smoke.cfg" EDD_EXPEDITION_SAVE="$output/smoke.dat" EDD_LOCALE=en \
	perl -e 'alarm shift; exec @ARGV' 1500 "$app/Contents/MacOS/$executable" --headless -- --package-smoke
printf 'Playable macOS app (JST timestamp): %s\n' "$app"
