#!/usr/bin/env bash
# The SYU model's unit tests and controls (sim/syu/run-tests.sh; SI-4,
# IN-81). Three lines of SI's harness are held:
#   'syu-test: PASS N tests'                with N at least MIN_TESTS,
#   'syu-test --controls: all C caught'     with C at least MIN_CONTROLS,
#   'syu-test: all passed'                  as its last line, and exit 0.
# A run without any of them, with a failure, with fewer tests or controls
# than SI's count, or with a control not caught fails here. The minimums
# are floors: a larger count passes. SI raises them with its tests in its
# own commit (SI-4); a drop below one is a lost test or control.
# Until sim/syu/run-tests.sh exists the section passes, saying so.
#
#   tools/check-syu-unit.sh             run SI's harness and hold its lines
#   tools/check-syu-unit.sh --selftest  the judge on canned logs: a good log
#                                       passes, each broken one must fail
set -uo pipefail
cd "$(dirname "$0")/.."
MIN_TESTS=28
MIN_CONTROLS=22
say() { printf '  %-52s %s\n' "$1" "$2"; }

# judge LOG RC: 0 when the log holds all three lines at the minimums and the
# harness exited 0; otherwise 1, with the reason on stdout.
judge() {
  local log=$1 rc=$2 n c last
  [ "$rc" = 0 ] || { echo "harness exit $rc"; return 1; }
  n=$(sed -n 's/^syu-test: PASS \([0-9][0-9]*\) tests$/\1/p' "$log" | tail -1)
  [ -n "$n" ] || { echo "no 'syu-test: PASS N tests' line"; return 1; }
  [ "$n" -ge "$MIN_TESTS" ] || { echo "$n tests, fewer than $MIN_TESTS"; return 1; }
  c=$(sed -n 's/^syu-test --controls: all \([0-9][0-9]*\) caught$/\1/p' "$log" | tail -1)
  [ -n "$c" ] || { echo "no 'syu-test --controls: all C caught' line"; return 1; }
  [ "$c" -ge "$MIN_CONTROLS" ] || { echo "$c controls, fewer than $MIN_CONTROLS"; return 1; }
  last=$(grep -v '^[[:space:]]*$' "$log" | tail -1)
  [ "$last" = "syu-test: all passed" ] || { echo "last line is not 'syu-test: all passed'"; return 1; }
  echo "$n tests, $c controls caught"
}

if [ "${1:-}" = "--selftest" ]; then
  d=$(mktemp -d); trap 'rm -rf "$d"' EXIT; bad=0
  good() { printf 'build ok\nsyu-test: PASS %s tests\nsyu-test --controls: all %s caught\nsyu-test: all passed\n' "$1" "$2"; }
  T=$MIN_TESTS C=$MIN_CONTROLS
  good $T $C >"$d/ok"
  if r=$(judge "$d/ok" 0); then say "selftest: a good log" "PASS ($r)"
  else say "selftest: a good log" "FAIL ($r)"; bad=1; fi
  good $((T+13)) $((C+9)) >"$d/more"
  if r=$(judge "$d/more" 0); then say "selftest: more tests and controls" "PASS ($r)"
  else say "selftest: more tests and controls" "FAIL ($r)"; bad=1; fi
  # Each control must fail the judge.
  good $T $C >"$d/rc";                                       ctl_rc=1
  good $((T-1)) $C >"$d/fewt"
  good $T $((C-1)) >"$d/fewc"
  printf 'syu-test: PASS %s tests\nsyu-test --controls: %s of %s caught\nsyu-test: all passed\n' $T $((C-1)) $C >"$d/miss"
  printf 'syu-test: PASS %s tests\nsyu-test --controls: all %s caught\n' $T $C >"$d/nolast"
  printf 'syu-test: PASS %s tests\nsyu-test: all passed\n' $T >"$d/noctl"
  printf 'syu-test --controls: all %s caught\nsyu-test: all passed\n' $C >"$d/notest"
  { good $T $C; echo "syu-test: FAIL t_late"; } >"$d/after"
  for cs in "rc:a nonzero harness exit" "fewt:fewer tests than MIN_TESTS" \
            "fewc:fewer controls than MIN_CONTROLS" "miss:a control not caught" \
            "nolast:no final 'all passed'" "noctl:no controls line" \
            "notest:no PASS line" "after:a failure after the PASS lines"; do
    f=${cs%%:*}; what=${cs#*:}; rc=0; [ "$f" = rc ] && rc=$ctl_rc
    if r=$(judge "$d/$f" "$rc"); then say "control: $what" "FAIL (passed: $r)"; bad=1
    else say "control: $what" "PASS (caught: $r)"; fi
  done
  exit $bad
fi

if [ ! -f sim/syu/run-tests.sh ]; then
  say "SYU unit tests" "PASS (no SYU model yet: sim/syu/run-tests.sh absent)"
  exit 0
fi
mkdir -p build/syu
log=build/syu/syu-test.log
bash sim/syu/run-tests.sh >"$log" 2>&1; rc=$?
if r=$(judge "$log" "$rc"); then
  say "SYU unit tests" "PASS ($r)"
else
  say "SYU unit tests" "FAIL ($r; want 'syu-test: PASS N tests' N >= $MIN_TESTS, 'all C caught' C >= $MIN_CONTROLS, last 'syu-test: all passed'; see $log)"
  tail -20 "$log" | sed 's/^/    /'; exit 1
fi
