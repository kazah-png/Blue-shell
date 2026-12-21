#!/usr/bin/env bash
set -euo pipefail

binary=$(cabal list-bin exe:blue-shell)
scratch=$(mktemp -d)
trap 'rm -f -- "$scratch/stdout" "$scratch/stderr"; rmdir -- "$scratch"' EXIT

check_success() {
  local duration=$1 step=$2 samples=$3 elapsed=$4 distance=$5
  "$binary" simulate MK64 "$duration" "$step" > "$scratch/stdout" 2> "$scratch/stderr"
  test ! -s "$scratch/stderr"
  # Independent constant-acceleration expectations supplied by each case.
  awk -F '[,=]' -v samples="$samples" -v elapsed="$elapsed" -v distance="$distance" -v requested="$duration" '
    function abs(x) { return x < 0 ? -x : x }
    $1 == "samples" { seen_samples++; if ($2 != samples || abs($4 - distance) > 1e-8) exit 1 }
    $1 == "requested_time_s" { seen_time++; if ($2 != requested || abs($4 - elapsed) > 1e-10) exit 1 }
    END { if (seen_samples != 1 || seen_time != 1) exit 1 }
  ' "$scratch/stdout"
}

check_success 5 0.1 51 5 87.5
check_success 0 0.1 1 0 0
check_success 1 0.3 4 0.9 2.835
# Nearest-grid rounding is retained, including a half-step tie rounded to zero.
check_success 1 2 1 0 0

expect_failure() {
  local reason=$1
  shift
  if "$binary" "$@" > "$scratch/stdout" 2> "$scratch/stderr"; then
    echo 'Expected invalid simulation input to fail.' >&2
    exit 1
  fi
  test ! -s "$scratch/stdout"
  grep -q "$reason" "$scratch/stderr"
}

expect_failure nonnegative simulate MK64 -1 0.1
expect_failure 'finite and positive' simulate MK64 5 0
expect_failure 'finite and positive' simulate MK64 5 -0.1
expect_failure 'finite and positive' simulate MK64 5 1e999
expect_failure 'integration steps' simulate MK64 1 1e-320
expect_failure 'integration steps' simulate MK64 1000001 1
expect_failure 'integration steps' simulate MK64 18446744073709551616 1
expect_failure blue-shell simulate MK64 1.5 0.1
expect_failure blue-shell simulate MK64 invalid 0.1
expect_failure blue-shell simulate unknown 1 0.1
printf -v large_duration '1%0200d' 0
expect_failure non-finite simulate MK64 "$large_duration" 1e200

echo 'Simulation CLI checks passed: finite results, bounded work and explicit grid time.'
