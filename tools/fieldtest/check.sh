#!/bin/bash
# Short local checks, run from an imported checkout. Every player gets a private log.
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build
out=$(mktemp -d "$PWD/build/fieldtest-check-XXXXXX")
echo "$out"
export EDD_SETTINGS_PATH="$out/options.cfg" EDD_TEST_DEADLINE=90

check_script() {
  local script=$1 marker=$2 log="$out/${1##*/}.log"
  shift 2
  if ! godot --headless --path . "$@" --script "res://$script.gd" >"$log" 2>&1 ||
      grep -Eq 'ERROR:|FAIL:|leaked at exit' "$log" ||
      { [[ -n $marker ]] && ! grep -Fq "$marker" "$log"; }; then
    tail -35 "$log"
    return 1
  fi
  if [[ -n $marker ]]; then grep -F "$marker" "$log"; fi
}
check_script tools/fieldtest/archive '' --check-only
check_script v3/campaign/test_campaign '' --check-only
check_script v3/campaign/test_resume '' --check-only
check_script tools/fieldtest/replay '0 layout warnings, 0 failures'
check_script v3/campaign/test_modules 'Campaign activities: 0 failures'
check_script v3/campaign/test_optics 'Campaign optics: 0 failures'
check_script v3/campaign/test_totality 'Six seconds: 0 failures'
check_script v3/campaign/test_prints '19 images, 0 failures'
