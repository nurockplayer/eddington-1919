#!/bin/bash
# Reserve one slot for the successful run, even if its timestamp sorts earlier.
set -euo pipefail
export LC_ALL=C
current=$1
parent=${current%/*}
case "$parent" in
  */build/campaign)
    build=${parent%/*}
    pattern='^[0-9]{8}-[0-9]{6}$' ;;
  */build)
    build=$parent
    pattern='^fieldtest-[0-9]{8}-[0-9]{6}-[A-Za-z0-9]{6}$' ;;
  *) exit 1 ;;
esac
for path in "$build" "$parent"; do
  if [[ -L $path ]]; then
    echo "Skipping cleanup of $parent: $path is a symlink" >&2
    exit 0
  fi
done
[[ -d $current && ! -L $current && ${current##*/} =~ $pattern ]] || exit 0

keep=${EDD_KEEP_RUNS:-2}
if [[ $keep =~ ^0*([1-9][0-9]*)$ ]]; then
  keep=${BASH_REMATCH[1]}
else
  keep=2
fi

# C-locale glob order puts the oldest timestamps first.
count=0
for dir in "$parent"/*; do
  if [[ $dir != "$current" && -d $dir && ! -L $dir && ${dir##*/} =~ $pattern ]]; then
    runs[count]=$dir
    count=$((count + 1))
  fi
done
# Larger limits already cover every run. Avoid overflowing shell arithmetic.
if (( ${#keep} > ${#count} )); then exit 0; fi
for ((i=0; i<count+1-keep; i++)); do
  (
    # Keep the directory locked through removal. archive.sh holds a shared lock.
    exec 9<"${runs[i]}"
    perl -MFcntl=:flock -e 'flock(STDIN, LOCK_EX | LOCK_NB) or exit 1' <&9 || exit 0
    rm -rf "${runs[i]}"
    echo "Removed ${runs[i]}" >&2
  )
done
