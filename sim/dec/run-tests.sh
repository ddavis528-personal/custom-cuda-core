#!/usr/bin/env bash
# Build and run the DEC model's core tests (sim/dec/dec_test.cpp): DEC's
# cycles at the core's interface, each test with the negative controls that
# must make it fail (DEC D12 (19): M0's bench-only bins count once these run
# gated, with a minimum test and control count).
# The last line, 'dec-test: all passed', comes only when every test passes,
# every control fails, and the run has at least DEC_MIN_TESTS tests and
# DEC_MIN_CONTROLS controls, so a test or control deleted or filtered out
# cannot pass unseen. The line before it, 'dec-test: N tests, M controls
# caught', gives the counts, which IN's check-dec-unit holds as floors
# (IN-100), so lowering the minimums here cannot pass unseen either. The
# minimums and floors only rise (FA-25, EI-14).
# Usage: sim/dec/run-tests.sh           (CCV_BUILD names the build root, default build)
#        sim/dec/run-tests.sh <test>    one test and its controls, a local loop: no pass line
set -euo pipefail
cd "$(dirname "$0")/../.."
DEC_MIN_TESTS=14
DEC_MIN_CONTROLS=14
out="${CCV_BUILD:-build}/dec"
mkdir -p "$out"
g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/dec \
    sim/dec/dec_core.cpp sim/dec/dec_test.cpp -o "$out/dec-test"
if [ $# -gt 0 ]; then exec "$out/dec-test" "$@"; fi
"$out/dec-test" | tee "$out/dec-test.log"
last=$(tail -1 "$out/dec-test.log")
re='^dec-test: ([0-9]+) tests, ([0-9]+) controls, all pass, every control fails$'
if [[ ! $last =~ $re ]]; then echo "dec-test: FAILED ($last)"; exit 1; fi
if (( BASH_REMATCH[1] < DEC_MIN_TESTS || BASH_REMATCH[2] < DEC_MIN_CONTROLS )); then
  echo "dec-test: FAILED (${BASH_REMATCH[1]} tests, ${BASH_REMATCH[2]} controls; at least $DEC_MIN_TESTS and $DEC_MIN_CONTROLS)"
  exit 1
fi
# IN holds this line at its floors (IN-100, EI-14): EI raises them only.
echo "dec-test: ${BASH_REMATCH[1]} tests, ${BASH_REMATCH[2]} controls caught"
echo 'dec-test: all passed'
