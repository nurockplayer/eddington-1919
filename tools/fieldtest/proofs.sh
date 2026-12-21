#!/bin/bash
# Rasterise the game's 2D drawing commands. The atmosphere still needs Metal.
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build
out=$(mktemp -d "$PWD/build/fieldtest-proofs-XXXXXX")
echo "$out"
export EDD_SETTINGS_PATH="$out/options.cfg" EDD_TEST_DEADLINE=90
if ! godot --headless --path . --script res://tools/fieldtest/lens.gd -- "$out" >"$out/log" 2>&1 ||
    grep -Eq 'ERROR:|FAIL:|leaked at exit' "$out/log" ||
    ! grep -q 'Eyepiece proofs: 0 layout warnings' "$out/log"; then
  tail -45 "$out/log"
  exit 1
fi
swiftc -o "$out/print" tools/fieldtest/render.swift
"$out/print" "$out"/*/
for shot in bead rim six cloud-plan notification gust saved-loupe beacon narrows reunion tide late-call sheet sheet-large trail-loupe trail-sheet print-at-home contact-302 rain-08-1 rain-24-1 rain-48-1 seen-catalogue seen-glass seen-interval cloud-glass cut-glass none-glass empty-shelter; do
  test -s "$out/$shot/frame.png"
done
tail -1 "$out/log"
