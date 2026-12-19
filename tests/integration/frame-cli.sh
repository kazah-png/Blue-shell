#!/usr/bin/env bash
set -euo pipefail

# Run from the repository root after cabal build all.
binary=$(cabal list-bin exe:blue-shell)
scratch=$(mktemp -d)
trap 'rm -f -- "$scratch/plot.svg" "$scratch/stdout" "$scratch/stderr"; rmdir -- "$scratch"' EXIT
fixture=tests/fixtures/frame-observations.csv

"$binary" plot-frames "$fixture" 640 480 1 > "$scratch/plot.svg"
grep -q '<svg ' "$scratch/plot.svg"
grep -q 'viewBox="0 0 640 480"' "$scratch/plot.svg"
grep -q 'cx="110.0" cy="210.0" r="4.0"' "$scratch/plot.svg"

expect_failure() {
  if "$binary" "$@" > "$scratch/stdout" 2> "$scratch/stderr"; then
    echo 'Expected a nonzero exit code for invalid input.' >&2
    exit 1
  fi
  test ! -s "$scratch/stdout"
  test -s "$scratch/stderr"
}

expect_failure plot-frames "$fixture" 0 480 1
expect_failure plot-frames "$fixture" 640 480 0
expect_failure plot-frames "$fixture" invalid 480 1
expect_failure plot-frames "$fixture" 640 480
expect_failure plot-frames "$scratch/missing.csv" 640 480 1
expect_failure plot-frames README.md 640 480 1
expect_failure unknown-command
"$binary" help > "$scratch/stdout"
grep -q 'plot-frames' "$scratch/stdout"
echo 'Frame annotation CLI integration checks passed.'
