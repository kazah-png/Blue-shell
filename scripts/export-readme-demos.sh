#!/usr/bin/env bash
set -euo pipefail

binary=$(cabal list-bin exe:blue-shell)
destination=work/readme-annotation-demo
mkdir -p "$destination"
"$binary" plot-frames data/examples/synthetic-annotations.csv data/examples/synthetic-segment.csv > "$destination/frame-annotations.svg"
cp data/examples/synthetic-annotations.csv data/examples/synthetic-segment.csv "$destination/"
{
  printf 'Synthetic README illustration; not observed gameplay or a fitted trajectory.\n'
  printf 'Command: blue-shell plot-frames synthetic-annotations.csv synthetic-segment.csv > frame-annotations.svg\n'
  printf 'Revision: %s\n' "${GITHUB_SHA:-$(git rev-parse HEAD)}"
  "$binary" version
  ghc --version
} > "$destination/manifest.txt"
