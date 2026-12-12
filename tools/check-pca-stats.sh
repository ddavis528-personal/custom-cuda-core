#!/usr/bin/env bash
# PCA's L7 statistics check (test/pca/run-stats.sh; WA rev 81, PI's re:IN-21):
# the model's counters against its own port dump and events on the M0 runs,
# back-to-back restores, a ce, a ue and a core-fatal kill sweep, then three
# controls that must mismatch. Run at STEP 7 (about a minute). Its line,
# 'pca-stats: N runs match, C controls caught', is held with N at least
# MIN_RUNS and C exactly CONTROLS: a run without it, with a failure, with
# fewer runs (a shrunk sweep, a dropped kernel) or a control gone fails here.
# PI owns the script and raises MIN_RUNS and CONTROLS with it; IN owns this
# section. Needs build/skel/ccv-skel and the oracles (the skel and kernel
# sections; verify.sh's `after`).
# Usage: tools/check-pca-stats.sh [--selftest]
set -uo pipefail
cd "$(dirname "$0")/.."
STEP=7
MIN_RUNS=48      # 7 runs plus the kill sweep's 41 (1780..2060 by 7)
CONTROLS=3       # write-late, send-late, read-early
say() { printf '  %-52s %s\n' "$1" "$2"; }

# held <exit status> <log>: 0 when the run passed and its line is held.
held() {
  local st=$1 log=$2 n c
  [ "$st" = 0 ] || return 1
  n=$(sed -n 's/^pca-stats: \([0-9][0-9]*\) runs match, \([0-9][0-9]*\) controls caught$/\1/p' "$log" | tail -1)
  c=$(sed -n 's/^pca-stats: \([0-9][0-9]*\) runs match, \([0-9][0-9]*\) controls caught$/\2/p' "$log" | tail -1)
  [ -n "$n" ] && [ -n "$c" ] && [ "$n" -ge "$MIN_RUNS" ] && [ "$c" = "$CONTROLS" ]
}

if [ "${1:-}" = --selftest ]; then
  # Controls: each canned run must be refused, the good one held.
  t=$(mktemp -d); fails=0
  chk() {   # want(0 held, 1 refused) status line name
    printf '%s\n' "$3" >"$t/log"
    if held "$2" "$t/log"; then got=0; else got=1; fi
    [ "$got" = "$1" ] || { echo "  check-pca-stats selftest: $4 $([ "$1" = 0 ] && echo refused || echo held)"; fails=$((fails + 1)); }
  }
  chk 0 0 "pca-stats: $MIN_RUNS runs match, $CONTROLS controls caught" "a full run"
  chk 1 1 "pca-stats: $MIN_RUNS runs match, $CONTROLS controls caught" "a nonzero exit"
  chk 1 0 "pca-stats: $((MIN_RUNS - 1)) runs match, $CONTROLS controls caught" "a run short"
  chk 1 0 "pca-stats: $MIN_RUNS runs match, $((CONTROLS - 1)) controls caught" "a control gone"
  chk 1 0 "pca-stats: FAIL: kill1780:run" "a failed run"
  chk 1 0 "" "no line"
  rm -rf "$t"
  [ "$fails" = 0 ] && { say "PCA stats selftest" "PASS (5 controls refused)"; exit 0; }
  say "PCA stats selftest" "FAIL"; exit 1
fi

mkdir -p build/pca
log=build/pca/pca-stats.log
bash test/pca/run-stats.sh "$STEP" >"$log" 2>&1; st=$?
if held "$st" "$log"; then
  say "PCA stats (L7, STEP $STEP)" "PASS ($(sed -n 's/^pca-stats: //p' "$log" | tail -1))"
else
  say "PCA stats (L7, STEP $STEP)" "FAIL (want 'pca-stats: N runs match, $CONTROLS controls caught', N >= $MIN_RUNS; see $log)"
  tail -20 "$log" | sed 's/^/    /'; exit 1
fi
