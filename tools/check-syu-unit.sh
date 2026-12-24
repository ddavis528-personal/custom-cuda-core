#!/usr/bin/env bash
# The SYU model's unit tests and controls (sim/syu/run-tests.sh; SI-4,
# IN-81). Four lines of SI's harness are held:
#   'syu-test: PASS N tests'                with N at least MIN_TESTS,
#   'syu-test --controls: all C caught'     with C at least MIN_CONTROLS,
#   'syu-test --census: R of B bins reached, I of K checks injected'
#                                           with R = B, I = K, B at least
#                                           MIN_BINS and K at least
#                                           MIN_CHECKS (SI rev 9, S13 (2)),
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
MIN_TESTS=51
MIN_CONTROLS=36
MIN_BINS=58
MIN_CHECKS=22
say() { printf '  %-52s %s\n' "$1" "$2"; }

# judge LOG RC: 0 when the log holds all three lines at the minimums and the
# harness exited 0; otherwise 1, with the reason on stdout.
judge() {
  local log=$1 rc=$2 n c last cen
  [ "$rc" = 0 ] || { echo "harness exit $rc"; return 1; }
  n=$(sed -n 's/^syu-test: PASS \([0-9][0-9]*\) tests$/\1/p' "$log" | tail -1)
  [ -n "$n" ] || { echo "no 'syu-test: PASS N tests' line"; return 1; }
  [ "$n" -ge "$MIN_TESTS" ] || { echo "$n tests, fewer than $MIN_TESTS"; return 1; }
  c=$(sed -n 's/^syu-test --controls: all \([0-9][0-9]*\) caught$/\1/p' "$log" | tail -1)
  [ -n "$c" ] || { echo "no 'syu-test --controls: all C caught' line"; return 1; }
  [ "$c" -ge "$MIN_CONTROLS" ] || { echo "$c controls, fewer than $MIN_CONTROLS"; return 1; }
  cen=$(grep '^syu-test --census: ' "$log" | tail -1)
  [[ "$cen" =~ ^syu-test\ --census:\ ([0-9]+)\ of\ ([0-9]+)\ bins\ reached,\ ([0-9]+)\ of\ ([0-9]+)\ checks\ injected$ ]] \
    || { echo "no 'syu-test --census: R of B bins reached, I of K checks injected' line"; return 1; }
  local br=${BASH_REMATCH[1]} bt=${BASH_REMATCH[2]} ci=${BASH_REMATCH[3]} ct=${BASH_REMATCH[4]}
  [ "$br" = "$bt" ] || { echo "$br of $bt bins reached"; return 1; }
  [ "$ci" = "$ct" ] || { echo "$ci of $ct checks injected"; return 1; }
  [ "$bt" -ge "$MIN_BINS" ] || { echo "$bt bins, fewer than $MIN_BINS"; return 1; }
  [ "$ct" -ge "$MIN_CHECKS" ] || { echo "$ct checks, fewer than $MIN_CHECKS"; return 1; }
  last=$(grep -v '^[[:space:]]*$' "$log" | tail -1)
  [ "$last" = "syu-test: all passed" ] || { echo "last line is not 'syu-test: all passed'"; return 1; }
  echo "$n tests, $c controls caught, $bt bins, $ct checks"
}

if [ "${1:-}" = "--selftest" ]; then
  d=$(mktemp -d); trap 'rm -rf "$d"' EXIT; bad=0
  B=$MIN_BINS K=$MIN_CHECKS
  cen() { printf 'syu-test --census: %s of %s bins reached, %s of %s checks injected\n' "$1" "$2" "$3" "$4"; }
  good() { printf 'build ok\nsyu-test: PASS %s tests\nsyu-test --controls: all %s caught\n' "$1" "$2"
           cen "${3:-$B}" "${3:-$B}" "${4:-$K}" "${4:-$K}"; echo 'syu-test: all passed'; }
  T=$MIN_TESTS C=$MIN_CONTROLS
  good $T $C >"$d/ok"
  if r=$(judge "$d/ok" 0); then say "selftest: a good log" "PASS ($r)"
  else say "selftest: a good log" "FAIL ($r)"; bad=1; fi
  good $((T+13)) $((C+9)) $((B+4)) $((K+2)) >"$d/more"
  if r=$(judge "$d/more" 0); then say "selftest: more tests and controls" "PASS ($r)"
  else say "selftest: more tests and controls" "FAIL ($r)"; bad=1; fi
  # Each control must fail the judge.
  good $T $C >"$d/rc";                                       ctl_rc=1
  good $((T-1)) $C >"$d/fewt"
  good $T $((C-1)) >"$d/fewc"
  printf 'syu-test: PASS %s tests\nsyu-test --controls: %s of %s caught\nsyu-test: all passed\n' $T $((C-1)) $C >"$d/miss"
  good $T $C | sed '$d' >"$d/nolast"
  printf 'syu-test: PASS %s tests\nsyu-test: all passed\n' $T >"$d/noctl"
  printf 'syu-test --controls: all %s caught\nsyu-test: all passed\n' $C >"$d/notest"
  { good $T $C; echo "syu-test: FAIL t_late"; } >"$d/after"
  good $T $C | grep -v -- '--census' >"$d/nocen"
  good $T $C | sed "s/^syu-test --census: $B of $B /syu-test --census: $((B-1)) of $B /" >"$d/bin"
  good $T $C | sed "s/, $K of $K checks/, $((K-1)) of $K checks/" >"$d/inj"
  good $T $C $((B-1)) >"$d/fewb"
  good $T $C $B $((K-1)) >"$d/fewk"
  for cs in "rc:a nonzero harness exit" "fewt:fewer tests than MIN_TESTS:tests, fewer than" \
            "fewc:fewer controls than MIN_CONTROLS:controls, fewer than" "miss:a control not caught" \
            "nolast:no final 'all passed'" "noctl:no controls line" \
            "notest:no PASS line" "after:a failure after the PASS lines" \
            "nocen:no census line" "bin:a bin not reached" "inj:a check not injected" \
            "fewb:fewer bins than MIN_BINS:bins, fewer than" "fewk:fewer checks than MIN_CHECKS:checks, fewer than"; do
    f=${cs%%:*}; what=${cs#*:}; want=""
    case $what in *:*) want=${what#*:}; what=${what%%:*};; esac
    rc=0; [ "$f" = rc ] && rc=$ctl_rc
    if r=$(judge "$d/$f" "$rc" 2>/dev/null); then say "control: $what" "FAIL (passed: $r)"; bad=1
    elif [ -z "$r" ]; then say "control: $what" "FAIL (failed with no reason: the judge broke)"; bad=1
    elif [ -n "$want" ] && [[ "$r" != *"$want"* ]]; then say "control: $what" "FAIL (failed for another reason: $r)"; bad=1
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
  say "SYU unit tests" "FAIL ($r; want 'syu-test: PASS N tests' N >= $MIN_TESTS, 'all C caught' C >= $MIN_CONTROLS, census every bin of >= $MIN_BINS reached and every check of >= $MIN_CHECKS injected, last 'syu-test: all passed'; see $log)"
  tail -20 "$log" | sed 's/^/    /'; exit 1
fi
