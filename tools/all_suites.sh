#!/bin/bash
# Top-level and v3 headless Godot suites, one at a time, with a per-suite cap.
# Prints one line per suite; exits 1 if any suite fails. Run from the repo root through tachi-run --host.
godot --headless --path . --import || exit $?
export EDD_SETTINGS_PATH="$PWD/.godot/test-settings.cfg"
fail=0
suites=(tests/test_*.gd)
while IFS= read -r -d '' f; do
  case "$f" in
    # Reads back rendered dial pixels and requires a windowed Godot run.
    v3/tools/blender_gen/orrery_a/tests/test_orrery_a_dial_fade.gd) continue ;;
  esac
  suites+=("$f")
done < <(git ls-files -z -- ':(glob)v3/**/tests/test_*.gd' ':(glob)v3/tests/e2e/test_*.gd')

for f in "${suites[@]}"; do
  t0=$(date +%s)
  out=$(perl -e 'alarm shift; exec @ARGV' 900 godot --headless --path . --script "res://$f" 2>&1); code=$?
  line=$(printf '%s\n' "$out" | grep -E '[0-9]+ (checks|passed|failures)|(^|: )PASS' | tail -1)
  printf '%-34s exit=%-3s %4ss  %s\n' "$f" "$code" "$(( $(date +%s)-t0 ))" "$line"
  if [ "$code" != 0 ]; then fail=1; printf '%s\n' "$out" | grep -E 'FAIL|ERROR|SCRIPT ERROR' | head -8 | cut -c1-170; fi
done
rm -f "$EDD_SETTINGS_PATH"
echo "ALL DONE fail=$fail $(date '+%F %H:%M %Z')"
exit $fail
