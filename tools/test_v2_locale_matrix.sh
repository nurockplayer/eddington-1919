#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
unset EDD_LOCALE EDD_PSEUDO_JSON

run_godot() {
  perl -e 'alarm shift; exec @ARGV' 1500 godot --headless --path . --fixed-fps 60 "$@"
}

run_godot --import
run_godot --check-only --script tests/test_v2_settings_widgets.gd
EDD_LOCALE=en EDD_SETTINGS_PATH="$scratch/widgets.cfg" run_godot --script tests/test_v2_settings_widgets.gd

run_godot --check-only --script tools/v2_locales/primary_serif.gd
python3 -I tools/locale_characters.py > "$scratch/characters.json"
run_godot --script tools/v2_locales/primary_serif.gd -- "$scratch/characters.json"
run_godot --check-only --script tools/v2_locales/matrix.gd
for locale in en ja zh_TW ko; do
  mkdir "$scratch/$locale"
  export EDD_SETTINGS_PATH="$scratch/$locale/settings.cfg"
  # Start in a different locale so the selector must change and save it.
  initial=en
  if [ "$locale" = en ]; then initial=zh_TW; fi
  EDD_LOCALE="$initial" run_godot --main-loop V2LocaleMatrix res://scenes/v2/game_root.tscn -- select "$locale"
  run_godot --main-loop V2LocaleMatrix res://scenes/v2/game_root.tscn -- usable "$locale"
  run_godot --main-loop V2LocaleMatrix res://scenes/v2/game_root.tscn -- no-results "$locale"
done
echo 'v2 locale route matrix: 4 selections, 8 relaunched routes passed'
