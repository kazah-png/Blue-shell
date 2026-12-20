#!/usr/bin/env bash
set -euo pipefail

# Run from the repository root after building the CLI.
binary=$(cabal list-bin exe:blue-shell)
destination=${1:-work/nominal-experiment}
mkdir -p -- "$destination"
"$binary" export > "$destination/mk64_nominal.csv"
"$binary" plot > "$destination/mk64_nominal.svg"
{
  printf 'Nominal MK64 model experiment; not extracted gameplay measurements.\n'
  printf 'Initial position and velocity: zero. Acceleration: 7 m/s^2 along x.\n'
  printf 'Duration: 5 s; step: 0.1 s; samples: 51.\n'
  printf 'Commands: blue-shell export; blue-shell plot\n'
  printf 'Revision: %s\n' "${GITHUB_SHA:-$(git rev-parse HEAD)}"
  "$binary" version
  ghc --version
  cabal --numeric-version
} > "$destination/manifest.txt"
