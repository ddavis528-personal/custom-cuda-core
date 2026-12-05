#!/usr/bin/env bash
# WI's RAU RTL benches under Verilator, assertions on (docs/rau-impl.md; the
# RAU tab's RTL partition, WA-33): each module against its value model, at
# the parameters its unit uses. One PASS line each; any failure fails the run.
#   rau_kill: test/rau/kill_tb.cpp, the kill fabric, fault identity, CSRs and
#     kill counters against a value model of the Kill flow in the model's
#     terms; controls epoch (an ack of any epoch counts), watchdog (it never
#     fires), fidover (the fault identity latched at every fault) and merge
#     (a fault kill leaves the pending host kills), each of which must fail.
set -uo pipefail
cd "$(dirname "$0")/../.."
B=build/rau-rtl; mkdir -p "$B"
fail=0
say() { printf '  %-52s %s\n' "$1" "$2"; }
bench() {   # name, build command..., then the run's argv after --
  local name=$1; shift
  local build=() run=()
  while [ "$1" != -- ]; do build+=("$1"); shift; done; shift; run=("$@")
  if ! "${build[@]}" >"$B/$name.build.log" 2>&1; then
    say "$name" "FAIL (build; $B/$name.build.log)"; fail=1; return
  fi
  if "${run[@]}" >"$B/$name.log" 2>&1 && grep -q ": PASS$" "$B/$name.log"; then
    say "$name" "PASS ($(grep -o '[0-9]* checks' "$B/$name.log" | head -1))"
  else
    say "$name" "FAIL ($B/$name.log)"; tail -5 "$B/$name.log" | sed 's/^/    /'; fail=1
  fi
}
control() {   # unit, control: the bench must fail with mismatches
  local u=$1 c=$2
  if [ -x "$B/$u/tb" ] && ! "$B/$u/tb" --control "$c" >"$B/$u.$c.log" 2>&1 &&
     grep -q "control $c: .* [1-9][0-9]* mismatches, .*: FAIL$" "$B/$u.$c.log"; then
    say "$u control $c" "caught"
  else
    say "$u control $c" "NOT CAUGHT ($B/$u.$c.log)"; fail=1
  fi
}
bench rau_kill test/rau/cg-build.sh rau_kill "$B/rau_kill" -- "$B/rau_kill/tb"
control rau_kill epoch
control rau_kill watchdog
control rau_kill fidover
control rau_kill merge
exit $fail
