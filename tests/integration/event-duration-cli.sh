#!/usr/bin/env bash
set -euo pipefail

binary=$(cabal list-bin exe:blue-shell)
scratch=$(mktemp -d)
trap 'rm -f -- "$scratch/actual.csv" "$scratch/expected.csv" "$scratch/stdout" "$scratch/stderr"; rmdir -- "$scratch"' EXIT
header='start_low_s,start_high_s,end_low_s,end_high_s,duration_low_s,duration_high_s'

check_result() {
  local expected=$1
  shift
  "$binary" event-duration "$@" > "$scratch/actual.csv"
  printf '%s\n%s\n' "$header" "$expected" > "$scratch/expected.csv"
  cmp "$scratch/expected.csv" "$scratch/actual.csv"
}

check_result '1.0,1.125,1.5,1.75,0.375,0.75' 1 1.125 1.5 1.75
check_result '-2.0,-1.875,-1.5,-1.25,0.375,0.75' -2 -1.875 -1.5 -1.25
check_result '0.0,2.0,2.0,4.0,0.0,4.0' 0 2 2 4
check_result '2.0,2.0,2.0,2.0,0.0,0.0' 2 2 2 2

reject() {
  if "$binary" event-duration "$@" > "$scratch/stdout" 2> "$scratch/stderr"; then
    echo 'Expected invalid event windows to fail.' >&2
    exit 1
  fi
  test ! -s "$scratch/stdout"
  test -s "$scratch/stderr"
}

reject 1 2 1.5 3
reject 3 4 1 2
reject 2 1 3 4
reject 0 1 4 3
reject 0 1 2 1e999
reject -1e308 -1e308 1e308 1e308
reject invalid 1 2 3
reject 0 1 2
reject 0 1 2 3 extra

# Retain an arithmetic demonstration; no source observations are claimed.
destination=work/event-duration-demo
mkdir -p "$destination"
"$binary" event-duration 1 1.125 1.5 1.75 > "$destination/duration.csv"
cp docs/event_timing.md "$destination/example-and-diagram.md"
{
  printf 'Synthetic event-window arithmetic, not gameplay measurements.\n'
  printf 'Command: blue-shell event-duration 1 1.125 1.5 1.75 > duration.csv\n'
  printf 'Clock: invented source presentation seconds; no game-time mapping.\n'
  printf 'Source/segment: synthetic arithmetic fixture; no video or frame indices.\n'
  printf 'Revision: %s\n' "${GITHUB_SHA:-$(git rev-parse HEAD)}"
  "$binary" version
  ghc --version
} > "$destination/manifest.txt"
echo 'Event duration CLI integration checks passed.'
