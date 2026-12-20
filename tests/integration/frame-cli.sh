#!/usr/bin/env bash
set -euo pipefail

# Run from the repository root after cabal build all.
binary=$(cabal list-bin exe:blue-shell)
scratch=$(mktemp -d)
trap 'rm -f -- "$scratch/plot.svg" "$scratch/manifest.svg" "$scratch/wrong.csv" "$scratch/stdout" "$scratch/stderr"; rmdir -- "$scratch"' EXIT
fixture=tests/fixtures/frame-observations.csv
manifest=tests/fixtures/frame-segment.csv

"$binary" plot-frames "$fixture" 640 480 1 > "$scratch/plot.svg"
grep -q '<svg ' "$scratch/plot.svg"
grep -q 'viewBox="0 0 640 480"' "$scratch/plot.svg"
grep -q 'cx="110.0" cy="210.0" r="4.0"' "$scratch/plot.svg"
"$binary" plot-frames "$fixture" "$manifest" > "$scratch/manifest.svg"
cmp "$scratch/plot.svg" "$scratch/manifest.svg"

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
expect_failure plot-frames "$fixture" README.md
expect_failure plot-frames "$fixture" "$scratch/missing.csv"
expect_failure plot-frames "$scratch/missing.csv" "$manifest"
for replacement in 's/synthetic-source/different-source/' 's/segment-a/segment-b/' 's/synthetic-smoke/other-experiment/' 's/,1.0$/,0.0/' 's/,640,480,/,100,480,/'; do
  sed "$replacement" "$manifest" > "$scratch/wrong.csv"
  expect_failure plot-frames "$fixture" "$scratch/wrong.csv"
done
expect_failure unknown-command
"$binary" help > "$scratch/stdout"
grep -q 'plot-frames' "$scratch/stdout"

# Retain a clearly labelled synthetic demonstration, including its inputs.
mkdir -p work/synthetic-frame-annotations
cp "$fixture" "$manifest" "$scratch/manifest.svg" work/synthetic-frame-annotations/
printf 'Synthetic regression annotations, not gameplay measurements.\nCommand: blue-shell plot-frames frame-observations.csv frame-segment.csv > manifest.svg\nRevision: %s\n' "${GITHUB_SHA:-$(git rev-parse HEAD)}" > work/synthetic-frame-annotations/README.txt
echo 'Frame annotation CLI integration checks passed.'
