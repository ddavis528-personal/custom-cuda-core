#!/usr/bin/env bash
# Build and run the DEC model's tests, each with the negative controls that
# must make it fail: the core's (sim/dec/dec_test.cpp, DEC's cycles at the
# core's interface) and the decoder's (sim/dec/dec_decode_test.cpp, word by
# word against the generated kOpEnc: roles, ranges, unclaimed words, slots).
# DEC D12 (19): M0's bench-only bins count once these run gated, with a
# minimum test and control count. The decoder's test needs no skeleton build:
# it links dec_decode.cpp and the oracle record reader only.
# The last line, 'dec-test: all passed', comes only when every test of both
# passes, every control fails, and each has at least its minimum tests and
# controls (DEC_MIN_* for the core, DEC_MIN_DECODE_* for the decoder), so a
# test or control deleted or filtered out cannot pass unseen. The line before it, 'dec-test: N tests, M controls
# caught', gives the two together, which IN's check-dec-unit holds as floors
# (IN-100), so lowering the minimums here cannot pass unseen either. The
# minimums and floors only rise (FA-25, EI-14).
# Usage: sim/dec/run-tests.sh           (CCV_BUILD names the build root, default build)
#        sim/dec/run-tests.sh <test>    one core test and its controls, a local loop: no pass line
#        sim/dec/run-tests.sh --decode <test>   the same for one decoder test
set -euo pipefail
cd "$(dirname "$0")/../.."
DEC_MIN_TESTS=15
DEC_MIN_CONTROLS=16
DEC_MIN_DECODE_TESTS=4
DEC_MIN_DECODE_CONTROLS=5
out="${CCV_BUILD:-build}/dec"
mkdir -p "$out"
g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/dec \
    sim/dec/dec_core.cpp sim/dec/dec_test.cpp -o "$out/dec-test"
g++ -std=c++17 -O1 -Wall -Wextra -Werror -Isim/include -Isim/generated -Isim/skel -Isim/dec \
    sim/dec/dec_decode_test.cpp sim/dec/dec_decode.cpp sim/skel/oracle.cpp -o "$out/dec-decode-test"
if [ "${1:-}" = --decode ]; then shift; exec "$out/dec-decode-test" "$@"; fi
if [ $# -gt 0 ]; then exec "$out/dec-test" "$@"; fi
# check <name> <log> <min tests> <min controls>: sets T and C from its last line.
check() {
  local last re
  last=$(tail -1 "$2")
  re="^$1: ([0-9]+) tests, ([0-9]+) controls, all pass, every control fails\$"
  if [[ ! $last =~ $re ]]; then echo "dec-test: FAILED ($last)"; exit 1; fi
  T=${BASH_REMATCH[1]} C=${BASH_REMATCH[2]}
  if (( T < $3 || C < $4 )); then
    echo "dec-test: FAILED ($1: $T tests, $C controls; at least $3 and $4)"
    exit 1
  fi
}
"$out/dec-test" | tee "$out/dec-test.log"
check dec-test "$out/dec-test.log" $DEC_MIN_TESTS $DEC_MIN_CONTROLS
tests=$T controls=$C
"$out/dec-decode-test" | tee "$out/dec-decode-test.log"
check dec-decode-test "$out/dec-decode-test.log" $DEC_MIN_DECODE_TESTS $DEC_MIN_DECODE_CONTROLS
tests=$((tests + T)) controls=$((controls + C))
# IN holds this line at its floors (IN-100, EI-14): EI raises them only.
echo "dec-test: $tests tests, $controls controls caught"
echo 'dec-test: all passed'
