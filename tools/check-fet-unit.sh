#!/usr/bin/env bash
# The FET model's unit tests and controls (sim/fet/run-tests.sh; FA-25,
# IN-88, FI-14). Three lines of FI's harness are held:
#   'fet-test: T tests passed'
#   'fet-test: C controls caught'
#   'fet-test: all passed (N tests)'   as its last line, and exit 0,
# with N = T + C, N at least MIN_TOTAL, C equal to the run's 'control X:
# caught' lines, and no control line that is not caught. The minimum is a
# floor: a larger count passes. FI raises it with its tests in its own
# commit; a drop below it is a lost test or control.
# Until sim/fet/run-tests.sh exists the section passes, saying so.
#
#   tools/check-fet-unit.sh             run FI's harness and hold its lines
#   tools/check-fet-unit.sh --selftest  the judge on canned logs: a good log
#                                       passes, each broken one must fail
set -uo pipefail
cd "$(dirname "$0")/.."
# The floor is the count the newest SWEEP source carries, never a count on
# FI's branch alone: IN's branch merges that source, and a floor above it
# fails there (77 on SWEEP-13's 76, 2026-12-18; IN-124). It rises once
# FI's commit at the new count is swept.
MIN_TOTAL=76
say() { printf '  %-52s %s\n' "$1" "$2"; }

# judge LOG RC: 0 when the log holds all three lines, consistent and at the
# minimum, and the harness exited 0; otherwise 1, with the reason on stdout.
judge() {
  local log=$1 rc=$2 t c n k last
  [ "$rc" = 0 ] || { echo "harness exit $rc"; return 1; }
  t=$(sed -n 's/^fet-test: \([0-9][0-9]*\) tests passed$/\1/p' "$log" | tail -1)
  [ -n "$t" ] || { echo "no 'fet-test: T tests passed' line"; return 1; }
  c=$(sed -n 's/^fet-test: \([0-9][0-9]*\) controls caught$/\1/p' "$log" | tail -1)
  [ -n "$c" ] || { echo "no 'fet-test: C controls caught' line"; return 1; }
  k=$(grep -c '^control [^:]*: caught by ' "$log")
  [ "$k" = "$c" ] || { echo "$k 'control X: caught' lines, but the count says $c"; return 1; }
  if grep -q '^control ' "$log" && grep '^control ' "$log" | grep -vq '^control [^:]*: caught by '; then
    echo "a control not caught: $(grep '^control ' "$log" | grep -v '^control [^:]*: caught by ' | head -1)"; return 1
  fi
  last=$(grep -v '^[[:space:]]*$' "$log" | tail -1)
  n=$(printf '%s\n' "$last" | sed -n 's/^fet-test: all passed (\([0-9][0-9]*\) tests)$/\1/p')
  [ -n "$n" ] || { echo "last line is not 'fet-test: all passed (N tests)'"; return 1; }
  [ "$n" = $((t + c)) ] || { echo "N $n is not $t tests + $c controls"; return 1; }
  [ "$n" -ge "$MIN_TOTAL" ] || { echo "$n tests and controls, fewer than $MIN_TOTAL"; return 1; }
  echo "$t tests, $c controls caught"
}

if [ "${1:-}" = "--selftest" ]; then
  d=$(mktemp -d); trap 'rm -rf "$d"' EXIT; bad=0
  # good T C: a log as FI's harness writes it, C controls each caught.
  good() {
    local i; printf 'ok   predecode\nfet-test: %s tests passed\n' "$1"
    for ((i = 1; i <= $2; i++)); do echo "control c$i: caught by t$i: detail"; done
    printf 'fet-test: %s controls caught\nfet-test: all passed (%s tests)\n' "$2" $(($1 + $2))
  }
  T=17 C=$((MIN_TOTAL - 17))
  good $T $C >"$d/ok"
  if r=$(judge "$d/ok" 0); then say "selftest: a good log" "PASS ($r)"
  else say "selftest: a good log" "FAIL ($r)"; bad=1; fi
  good $((T+13)) $((C+9)) >"$d/more"
  if r=$(judge "$d/more" 0); then say "selftest: more tests and controls" "PASS ($r)"
  else say "selftest: more tests and controls" "FAIL ($r)"; bad=1; fi
  # Each control must fail the judge.
  good $T $C >"$d/rc"
  good $((T-1)) $C >"$d/few"
  good $T $C | sed 's/^control c3: caught by .*/control c3: MISSED (no test failed)/' >"$d/miss"
  good $T $C | sed '/^control c3: /d' >"$d/lost"
  good $T $C | sed '$d' >"$d/nolast"
  good $T $C | sed '/controls caught$/d' >"$d/noctl"
  good $T $C | sed '/tests passed$/d' >"$d/notest"
  good $T $C | sed "s/^fet-test: all passed (.*/fet-test: all passed ($((T+C+1)) tests)/" >"$d/sum"
  { good $T $C; echo "FAIL straight: late"; } >"$d/after"
  for cs in "rc:a nonzero harness exit" "few:fewer than MIN_TOTAL" \
            "miss:a control not caught" "lost:a control line missing" \
            "nolast:no final 'all passed'" "noctl:no controls line" \
            "notest:no tests line" "sum:N not tests + controls" \
            "after:a failure after the final line"; do
    f=${cs%%:*}; what=${cs#*:}; rc=0; [ "$f" = rc ] && rc=1
    if r=$(judge "$d/$f" "$rc"); then say "control: $what" "FAIL (passed: $r)"; bad=1
    else say "control: $what" "PASS (caught: $r)"; fi
  done
  exit $bad
fi

if [ ! -f sim/fet/run-tests.sh ]; then
  say "FET unit tests" "PASS (no FET model yet: sim/fet/run-tests.sh absent)"
  exit 0
fi
mkdir -p build/fet
log=build/fet/fet-test.log
bash sim/fet/run-tests.sh >"$log" 2>&1; rc=$?
if r=$(judge "$log" "$rc"); then
  say "FET unit tests" "PASS ($r)"
else
  say "FET unit tests" "FAIL ($r; want 'T tests passed', 'C controls caught', last 'fet-test: all passed (N tests)', N = T + C >= $MIN_TOTAL; see $log)"
  tail -20 "$log" | sed 's/^/    /'; exit 1
fi
