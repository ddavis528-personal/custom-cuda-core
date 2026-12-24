#!/usr/bin/env bash
# The OOE model's unit tests (sim/ooe/run-tests.sh): squash, deferred free,
# L1 cancel and replay, bypass groups, predicate renaming, several warps,
# demotion, kill, restore, faults and barriers -- the paths no S1 kernel
# reaches yet. The harness carries its own negative controls, each an
# injected bug that must fail it; a missed control fails the run. This
# check also holds the set of controls by name, so one dropped from the
# harness fails here rather than passing unnoticed.
set -uo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/ooe
log=build/ooe/ooe-test.log
say() { printf '  %-52s %s\n' "$1" "$2"; }
fail=0

if sim/ooe/run-tests.sh >"$log" 2>&1 && grep -q "^ooe-test: PASS (0 failures)" "$log"; then
  say "OOE unit tests" "PASS"
else
  say "OOE unit tests" "FAIL (see $log)"; tail -20 "$log" | sed 's/^/    /'; fail=1
fi

for c in free-new shallow-cancel early-wake cmpl-wake-delay-ignored \
         bypass-faster-than-contract complete-before-rs-free narrow-footprint memop-data-foot no-alloc-lead late-event \
         no-bar-fault fa-youngest no-width-fault no-format-fault \
         atom-off-head atom-early-wake atom-demote-mid rewind-order drain-early \
         no-refuse park-layout-lost final-exit-early cta-slot-zero discard-head kill-discard pred-copy-lost none-row-zero local-base width-from-dec fallback-report mlc-no-rearm count-uops launch-count-zero no-ceil-term \
         a1-base-only cas-split bar-no-hold beat-unheld sibling-uncommitted \
         no-sized-fault no-converged-fault pair-split partial-taken no-first-need in-group-follows pair-rounds \
         row-no-hold retire-unresolved no-ret-hold no-idle-r split-r-class pq-no-dep keep-released-uops no-call-link cas-no-pd no-cogrant reconv-issues \
         mcred-sectioned mcred-unsectioned ignore-nohit ignore-nohit-base5 \
         nohit-wake-1 nohit-wake-1-base5 free-held-kept kill-free-kept send-free-late bar-pend-overwrite \
         walk-take-held no-straggler-walk straggler-early-credit mlc-split-all-miss pc-kept-lost row-early cru-fault-stale a3-credit-hang \
         lra-no-trigger retire-before-safe safe-then-replay safe-beat-cancels discard-spare-off lra-rs-take \
         late-no-reserve late-nonhead late-uncapped late-reserve-seen late-room-no-floor late-unfilled-now \
         late-zero-old late-nonhead-zold optb-unmarked optb-mem late-narrow-old late-masked \
          late-fill-cap late-ret-cap late-steal late-issue-overdraw free-pad mo-zero \
          ath-late dp-no-exempt sq-gap-1 due-epoch-lost free1 pc-kept-lost-rst wait-count-zero wait-bit-stuck \
          wait-guard-drop cause-stray old-redirect sfu-interval-off kill-keep-queue bar-credit-skip restore-count-extra v64-from-accept parked-idle-hold pxfer-narrow monitor-reorder \
          cw-hold-0 no-reserve-sectioned no-reserve-unsectioned reserve-cond-off-sectioned reserve-cond-off-unsectioned \
          reserve-cond-narrow-sectioned reserve-cond-narrow-unsectioned leak-p0-free-sectioned leak-p0-free-unsectioned; do
  if grep -q "^  control $c  *caught$" "$log"; then
    say "control $c" "caught"
  else
    say "control $c" "MISSING OR MISSED"; fail=1
  fi
done
n=$(grep -c "^  control " "$log")
if [ "$n" != 127 ]; then
  say "control count" "$n, want 127 (add a new one to this list)"; fail=1
fi
exit $fail
