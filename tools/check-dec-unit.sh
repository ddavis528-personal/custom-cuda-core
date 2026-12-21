#!/usr/bin/env bash
# The DEC model's unit tests and controls (sim/dec/run-tests.sh; FA-25,
# IN-88, EI-14). EI's runner holds its own minimums (DEC_MIN_TESTS and
# DEC_MIN_CONTROLS, which only rise) and prints its last line,
# 'dec-test: all passed', only when every test passes, every control is
# caught and both counts reach them. Held here, as check-rau-unit.sh holds
# RAU's: exit 0 and that exact last line; a run without it, with anything
# after it, or with a nonzero exit fails. The line before it is
# 'dec-test: T tests, C controls caught' (EI-14, ef60cf547), and IN holds
# its own floors on both, MIN_TESTS and MIN_CONTROLS (14 each when EI
# printed it, 18 and 19 at EI-17; they only rise).
# Until sim/dec/run-tests.sh exists the section passes, saying so.
#
#   tools/check-dec-unit.sh             run EI's runner and hold its line
#   tools/check-dec-unit.sh --selftest  the judge on canned logs: a good log
#                                       passes, each broken one must fail
set -uo pipefail
cd "$(dirname "$0")/.."
say() { printf '  %-52s %s\n' "$1" "$2"; }

# judge LOG RC: 0 when the harness exited 0 and its last line is exactly
# 'dec-test: all passed'; otherwise 1, with the reason on stdout.
MIN_TESTS=18
MIN_CONTROLS=19
judge() {
  local log=$1 rc=$2 last counts t c
  [ "$rc" = 0 ] || { echo "runner exit $rc"; return 1; }
  last=$(grep -v '^[[:space:]]*$' "$log" | tail -1)
  [ "$last" = "dec-test: all passed" ] || { echo "last line is not 'dec-test: all passed'"; return 1; }
  counts=$(grep -v '^[[:space:]]*$' "$log" | tail -2 | head -1)
  [[ "$counts" =~ ^dec-test:\ ([0-9]+)\ tests,\ ([0-9]+)\ controls\ caught$ ]] \
    || { echo "no 'dec-test: T tests, C controls caught' line before it"; return 1; }
  t=${BASH_REMATCH[1]}; c=${BASH_REMATCH[2]}
  [ "$t" -ge "$MIN_TESTS" ] || { echo "$t tests, under IN's floor of $MIN_TESTS"; return 1; }
  [ "$c" -ge "$MIN_CONTROLS" ] || { echo "$c controls, under IN's floor of $MIN_CONTROLS"; return 1; }
  echo "dec-test: all passed, $t tests, $c controls"
}

if [ "${1:-}" = "--selftest" ]; then
  d=$(mktemp -d); trap 'rm -rf "$d"' EXIT; bad=0
  # The canned counts sit at the floors, one under them for the controls.
  T=$MIN_TESTS C=$MIN_CONTROLS
  good() { printf 'ok   pair_wait\nok   kill_mid_crack\ncontrol pair-free: caught\ndec-test: %s tests, %s controls caught\ndec-test: all passed\n' "$T" "$C"; }
  good >"$d/ok"
  if r=$(judge "$d/ok" 0); then say "selftest: a good log" "PASS ($r)"
  else say "selftest: a good log" "FAIL ($r)"; bad=1; fi
  { good; echo; } >"$d/blank"
  if r=$(judge "$d/blank" 0); then say "selftest: a trailing blank line" "PASS ($r)"
  else say "selftest: a trailing blank line" "FAIL ($r)"; bad=1; fi
  good >"$d/rc"
  good | sed '$d' >"$d/nolast"
  { good; echo "FAIL epoch_change: late"; } >"$d/after"
  good | sed 's/^dec-test: all passed$/dec-test: FAILED ($((T - 1)) tests, minimum $T)/' >"$d/short"
  good | sed 's/^dec-test: all passed$/  dec-test: all passed (local loop)/' >"$d/loose"
  good | sed '/controls caught$/d' >"$d/nocount"
  good | sed "s/^dec-test: $T tests,/dec-test: $((T - 1)) tests,/" >"$d/fewtests"
  good | sed "s/ $C controls caught\$/ $((C - 1)) controls caught/" >"$d/fewctl"
  good | sed "s/^\\(dec-test: $T tests, $C controls caught\\)\$/\\1\\nok   one_more/" >"$d/apart"
  for cs in "rc:a nonzero runner exit" "nolast:no 'all passed' line" \
            "after:a line after 'all passed'" "short:the runner's FAILED line" \
            "loose:a line that only contains the words" \
            "nocount:no counts line" "fewtests:tests under the floor" \
            "fewctl:controls under the floor" "apart:the counts line not just before"; do
    f=${cs%%:*}; what=${cs#*:}; rc=0; [ "$f" = rc ] && rc=1
    if r=$(judge "$d/$f" "$rc" 2>/dev/null); then say "control: $what" "FAIL (passed: $r)"; bad=1
    elif [ -z "$r" ]; then say "control: $what" "FAIL (failed with no reason: the judge broke)"; bad=1
    else say "control: $what" "PASS (caught: $r)"; fi
  done
  exit $bad
fi

if [ ! -f sim/dec/run-tests.sh ]; then
  say "DEC unit tests" "PASS (no DEC model yet: sim/dec/run-tests.sh absent)"
  exit 0
fi
mkdir -p build/dec
log=build/dec/dec-test.log
CCV_BUILD=build bash sim/dec/run-tests.sh >"$log" 2>&1; rc=$?
if r=$(judge "$log" "$rc"); then
  say "DEC unit tests" "PASS ($r)"
else
  say "DEC unit tests" "FAIL ($r; see $log)"
  tail -20 "$log" | sed 's/^/    /'; exit 1
fi
