#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
if [[ $# -lt 2 || ! $1 =~ ^[a-zA-Z0-9_-]+$ || ! $2 =~ ^[a-z]+$ ]]; then
  echo 'Usage: bash tools/fieldtest/play.sh PLAYER CHAPTER [reset] [left right space tab t enter h ...]' >&2
  exit 2
fi
if [[ -z "${FIELDTEST_CHILD:-}" ]]; then
  rail=/Applications/Sheprd.app/Contents/MacOS/sheprd
  if [[ -x "$rail" ]]; then
    exec "$rail" chat rail run --name "試玩 $1 · $2" -- env FIELDTEST_CHILD=1 bash tools/fieldtest/play.sh "$@"
  fi
fi
if [[ "${FIELDTEST_CHILD:-}" != 2 ]] && command -v tachi-run >/dev/null; then
  exec tachi-run --host --cpu --memory 1300m -- env FIELDTEST_CHILD=2 bash tools/fieldtest/play.sh "$@"
fi
folder="$PWD/build/ink/$1"
mkdir -p "$folder"
export EDD_SETTINGS_PATH="$folder/settings.cfg" EDD_TEST_DEADLINE=45
bin="$PWD/build/ink/render"
if [[ ! -x $bin || tools/fieldtest/render.swift -nt $bin ]]; then
  swiftc -o "$bin-$$" tools/fieldtest/render.swift
  mv "$bin-$$" "$bin"
fi
shift
log="$folder/$1.log"
godot --headless --path . --script res://tools/fieldtest/record.gd -- "$folder" "$@" 2>&1 | tee "$log"
if grep -Eq 'ERROR:|FAIL:|leaked at exit' "$log" || ! grep -q "^$1 · " "$log"; then exit 1; fi
"$bin" "$folder"
echo "$folder/frame.png"
