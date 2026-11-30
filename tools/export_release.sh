#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-macos}" in
    macos) preset="macOS"; platform="macOS" ;;
    windows) preset="Windows Desktop"; platform="Windows" ;;
    linux) preset="Linux"; platform="Linux" ;;
    *) echo 'Usage: export_release.sh [macos|windows|linux]' >&2; exit 1 ;;
esac

version=$(sed -n 's/^config\/version="\([^"]*\)"$/\1/p' project.godot)
[[ -n "$version" ]] || { echo 'Missing config/version in project.godot' >&2; exit 1; }
mkdir -p build
archive="build/Eddington1919-${version}-${platform}.zip"
scratch=$(mktemp -d "$PWD/build/release-check.XXXXXX")
stage=
trap 'rm -rf "$scratch" ${stage:+"$stage"}' EXIT

if [[ "$platform" == Linux ]]; then
    # Godot names the binary after the export path, so export to a staging dir
    # and pack a stable Eddington1919.x86_64 + Eddington1919.pck by hand.
    stage=$(mktemp -d "$PWD/build/linux-stage.XXXXXX")
    godot --headless --path . --export-release "$preset" "$stage/Eddington1919.x86_64"
    rm -f "$archive"
    python3 -I tools/release_zip.py pack "$archive" "$stage/Eddington1919.x86_64" "$stage/Eddington1919.pck"
else
    godot --headless --path . --export-release "$preset" "$archive"
fi

# The credits screen is not shipped in v2, so include the engine notices beside
# desktop binaries (inside Resources for macOS bundles).
notice_dir="$PWD/tools/godot-notices"
if [[ "$platform" == macOS ]]; then
    notice_prefix=$(python3 -I - "$archive" <<'PY'
import re
import sys
import zipfile

with zipfile.ZipFile(sys.argv[1]) as archive:
    apps = {match.group(1) for item in archive.namelist()
            if (match := re.match(r"(.+\.app)/Contents/Resources/[^/]+\.pck$", item))}
if len(apps) != 1:
    raise SystemExit("Expected one macOS app bundle in release ZIP")
print(next(iter(apps)) + "/Contents/Resources")
PY
    )
else
    notice_prefix=""
fi
python3 -I - "$archive" "$notice_prefix" "$notice_dir" "$PWD/THIRD_PARTY_NOTICES.md" <<'PY'
import os
import sys
import zipfile

archive, prefix, notice_dir, third_party = sys.argv[1:]
with zipfile.ZipFile(archive, "a", zipfile.ZIP_DEFLATED) as output:
    for name, source in (
        ("LICENSE.txt", os.path.join(notice_dir, "LICENSE.txt")),
        ("COPYRIGHT.txt", os.path.join(notice_dir, "COPYRIGHT.txt")),
        ("THIRD_PARTY_NOTICES.md", third_party),
    ):
        output.write(source, (prefix + "/" if prefix else "") + name)
PY
python3 -I tools/release_zip.py list "$archive"

# Locate the separate PCK in the release ZIP and parse its directory.
python3 -I tools/release_zip.py extract-pck "$archive" "$scratch/release.pck"
godot --headless --path "$scratch" --script "$PWD/tools/check_release_pack.gd" -- "$scratch/release.pck"
echo "Release package checked: $archive"
