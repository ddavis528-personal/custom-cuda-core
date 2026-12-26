#!/usr/bin/env bash
# RI's RCU RTL benches under Verilator, assertions on (docs/rcu-impl.md,
# section 5, step 2): each module against its reference, at the sizes the
# units use and the FULL_ROW build's both settings. One PASS line each; any
# failure fails the run.
#   rcu_bank_slice: test/rcu/bank_slice_tb.cpp, 32 rows (FULL_ROW 1 and 0;
#                   section 1, and 3 for every owner slot), and its controls
#                   nowt (no MIU write-through), rfirst (migration's row on
#                   R2 beside the R op's), lown (the L rows on slot 0) and
#                   msrc (the M rows by port, not the memop's sources) and
#                   lsecK (the owner's lead_sec_mask without section K) and
#                   psecX (a P lead_sec_mask with an extra bit, RA 133), each
#                   of which must fail
#   rcu_xbar:       test/rcu/xbar_tb.cpp, 32 lanes
#   rcu_r:          test/rcu/r_tb.cpp, and its negative controls (noalign,
#                   retlow, pmovneg, noireg), each of which must fail, and twohot,
#                   which the one-hot select assertion must stop
#   rcu_pred:       test/rcu/pred_tb.cpp, and its negative controls (spbown, nofwd,
#                   nomerge, lgcorrupt, pcnone), each of which must fail
#   rcu_isd(_s):    test/rcu/isd_tb.cpp (each slot's class from its lead, RA-43,
#                   RI-25; _s: an S slot's lead copies too, RA 131 (1)), and
#                   its controls pcopy (the copy without its predicate-only
#                   form) and xfree (the copies not held off a valid), each
#                   of which must fail;
#   rcu_kill:       test/rcu/kill_tb.cpp, and its control drain (KILL_DRAIN
#                   - 1 in the value model), which must fail
#   ccv_rcu_killsleep: test/rcu/killsleep_tb.cpp, the whole block on its gate:
#                   a kill landing while asleep, and two a cycle apart across
#                   the wake (RA rev 127), and its controls drop1 and drop2
#                   (the kill detector's held kill dropped), each must fail
#   rcu_mig:        test/rcu/mig_tb.cpp (M5 and random traffic with kills), and
#                   its controls rlie (the R op's R2/RW use hidden), cred (a
#                   credit fewer at the receiver), wake (the wake a cycle
#                   early), interleave (PCA sends the next restore's row
#                   inside a restore, RA-28 (b): the RTL's mig_rs_warp
#                   assertion), nokq (built without quiet's pairing-credit
#                   term, RA 183 (10)), nold (a killed warp's late map or
#                   command kept, RA 185 (2)), nokd (a kill that stopped a
#                   demotion acked with its credits out, RA 185 (3)), each
#                   of which must fail
#   rcu_lanes:      test/rcu/lanes_tb.cpp, 4 copies (--full adds 32), SFU ops
#                   through SW and done slot 4 included, and its controls
#                   bypage (a forward's age one more), bypclass (each producer's
#                   slot from its own class's point, TI-1015's two-result rule), immpos (the immediate
#                   at position 0), pcrow (a PC row from every issue) and
#                   swlate (SW a cycle late), sfusec (an SFU result in
#                   sec_valid as well), dstout (a dst outside its footprint,
#                   lanes_dst_in_foot's), each of which must fail; and
#                   rcu_lanes_sm, 4 copies at FULL_ROW 0 (LW writes
#                   secmask(dst) alone, AR 544 (d)(i), RA-236)
#   rcu_mem:        test/rcu/mem_tb.cpp, 4 lanes (--full adds 32), and its
#                   controls align (operands not right-aligned), pstlane
#                   (a predicate store's word in lane 1) and addr-lead (the
#                   address on the issue slot, not the data's lowest pipe;
#                   RA-268) and nodata-p0 (a memop with no GPR data issued
#                   above P0, which mem_nodata_p0 stops; MA 653), each of
#                   which must fail
#   dec_check:      test/rcu/dec_check.cpp, a release arrive decodes as a
#                   fence (AR-505, RA 208-209), and its control norel
#   rcu_dec_pkg:    rtl/rcu/rcu_dec_pkg.sv is what test/rcu/gen_dec.cpp prints
#                   from the model's decode (sim/rcu/rcu_decode.h)
# Usage: test/rcu/run-rtl.sh [--full]   (--full adds the 192-row slice and the
#        32-copy lanes and mem)
set -uo pipefail
cd "$(dirname "$0")/../.."
B=build/rcu-rtl; mkdir -p "$B"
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
    say "$name" "PASS ($(grep -o '[0-9]* reads checked\|[0-9]* lanes checked\|[0-9]* values checked' "$B/$name.log" | head -1))"
  else
    say "$name" "FAIL ($B/$name.log)"; tail -5 "$B/$name.log" | sed 's/^/    /'; fail=1
  fi
}
# The op-class decode package is the model's decode written out (RI-21 (4)):
# rebuilt from sim/rcu/rcu_decode.h, it must match rtl/rcu/rcu_dec_pkg.sv.
if g++ -std=c++17 -O1 -Wall -Wextra -Werror -Isim/skel -Isim/generated -Isim/rcu -Isim/include \
     test/rcu/gen_dec.cpp -o "$B/gen_dec" >"$B/gen_dec.build.log" 2>&1 &&
   "$B/gen_dec" >"$B/rcu_dec_pkg.sv" && cmp -s "$B/rcu_dec_pkg.sv" rtl/rcu/rcu_dec_pkg.sv; then
  say "rcu_dec_pkg current with the model's decode" "PASS"
else
  say "rcu_dec_pkg current with the model's decode" "FAIL (run $B/gen_dec > rtl/rcu/rcu_dec_pkg.sv)"; fail=1
fi
# A release arrive decodes as a fence memop (AR-505, RA 208-209, TI-719),
# and its control (the row without `release`) must fail.
if g++ -std=c++17 -O1 -Wall -Wextra -Werror -Isim/skel -Isim/generated -Isim/rcu -Isim/include \
     test/rcu/dec_check.cpp -o "$B/dec_check" >"$B/dec_check.build.log" 2>&1 &&
   CCV_BAR_RELEASE=1 "$B/dec_check" >"$B/dec_check.log" 2>&1; then
  say "release arrive decodes as a fence" "PASS"
else
  say "release arrive decodes as a fence" "FAIL ($B/dec_check.log)"; fail=1
fi
if [ -x "$B/dec_check" ] && ! CCV_BAR_RELEASE=1 "$B/dec_check" --control norel >"$B/dec_check.norel.log" 2>&1 &&
   grep -q "control norel: .*FAIL ([1-9][0-9]* mismatches)$" "$B/dec_check.norel.log"; then
  say "release arrive control norel" "caught"
else
  say "release arrive control norel" "NOT CAUGHT ($B/dec_check.norel.log)"; fail=1
fi
units="rcu_bank_slice_r32 rcu_bank_slice_r32_sec rcu_bank_slice_r32_k3"
[ "${1:-}" = --full ] && units="$units rcu_bank_slice"
for u in $units; do
  bench "$u" test/rcu/cg-build.sh "$u" "$B/$u" -- "$B/$u/tb"
done
# psecX: the slice refuses the lead (p_lead_is_footprint, RA 133).
if [ -x "$B/rcu_bank_slice_r32/tb" ] && ! "$B/rcu_bank_slice_r32/tb" --control psecX >"$B/bs.psecX.log" 2>&1 &&
   grep -q "Assertion failed in .*p_lead_is_footprint" "$B/bs.psecX.log"; then
  say "rcu_bank_slice control psecX" "caught"
else
  say "rcu_bank_slice control psecX" "NOT CAUGHT ($B/bs.psecX.log)"; fail=1
fi
for c in nowt rfirst lown msrc lsecK; do
  if [ -x "$B/rcu_bank_slice_r32/tb" ] && ! "$B/rcu_bank_slice_r32/tb" --control "$c" >"$B/bs.$c.log" 2>&1 &&
     grep -q "control $c: .* [1-9][0-9]* mismatches: FAIL$" "$B/bs.$c.log"; then
    say "rcu_bank_slice control $c" "caught"
  else
    say "rcu_bank_slice control $c" "NOT CAUGHT ($B/bs.$c.log)"; fail=1
  fi
done
bench rcu_xbar verilator --cc --exe --build -j 0 -O2 -Wno-fatal --top-module rcu_xbar --Mdir "$B/xbar" -o tb \
  rtl/rcu/rcu_xbar.sv test/rcu/xbar_tb.cpp -- "$B/xbar/tb"
bench rcu_r test/rcu/cg-build.sh rcu_r "$B/rcu_r" -- "$B/rcu_r/tb"
for c in noalign retlow pmovneg noireg; do   # a control the bench does not catch is a failure
  if [ -x "$B/rcu_r/tb" ] && ! "$B/rcu_r/tb" --control "$c" >"$B/rcu_r.$c.log" 2>&1 &&
     grep -q "control $c: .* [1-9][0-9]* mismatches: FAIL$" "$B/rcu_r.$c.log"; then
    say "rcu_r control $c" "caught"
  else
    say "rcu_r control $c" "NOT CAUGHT ($B/rcu_r.$c.log)"; fail=1
  fi
done
# twohot: the crossbar selects forced two-hot; rcu_r's one-hot assertion must stop the run.
if [ -x "$B/rcu_r/tb" ] && ! "$B/rcu_r/tb" --control twohot >"$B/rcu_r.twohot.log" 2>&1 &&
   grep -q "CCV xbar_sel_onehot failed" "$B/rcu_r.twohot.log"; then
  say "rcu_r control twohot" "caught"
else
  say "rcu_r control twohot" "NOT CAUGHT ($B/rcu_r.twohot.log)"; fail=1
fi
bench rcu_pred test/rcu/cg-build.sh rcu_pred "$B/rcu_pred" -- "$B/rcu_pred/tb"
for c in nofwd nomerge spbown lgcorrupt pcnone; do
  if [ -x "$B/rcu_pred/tb" ] && ! "$B/rcu_pred/tb" --control "$c" >"$B/rcu_pred.$c.log" 2>&1 &&
     grep -q "control $c: .* [1-9][0-9]* mismatches: FAIL$" "$B/rcu_pred.$c.log"; then
    say "rcu_pred control $c" "caught"
  else
    say "rcu_pred control $c" "NOT CAUGHT ($B/rcu_pred.$c.log)"; fail=1
  fi
done
for u in rcu_isd rcu_isd_s; do
  bench $u test/rcu/cg-build.sh $u "$B/$u" -- "$B/$u/tb"
  for c in pcopy xfree; do
    if [ -x "$B/$u/tb" ] && ! "$B/$u/tb" --control $c >"$B/$u.$c.log" 2>&1 &&
       grep -q "control $c: .* [1-9][0-9]* mismatches: FAIL$" "$B/$u.$c.log"; then
      say "$u control $c" "caught"
    else
      say "$u control $c" "NOT CAUGHT ($B/$u.$c.log)"; fail=1
    fi
  done
done
bench rcu_kill test/rcu/cg-build.sh rcu_kill "$B/rcu_kill" -- "$B/rcu_kill/tb"
if [ -x "$B/rcu_kill/tb" ] && ! "$B/rcu_kill/tb" --control drain >"$B/rcu_kill.drain.log" 2>&1 &&
   grep -q "control drain: .* [1-9][0-9]* mismatches: FAIL$" "$B/rcu_kill.drain.log"; then
  say "rcu_kill control drain" "caught"
else
  say "rcu_kill control drain" "NOT CAUGHT ($B/rcu_kill.drain.log)"; fail=1
fi
# The whole block on its gate: a kill that lands while RCU sleeps (RA rev 127).
bench ccv_rcu_killsleep test/rcu/cg-build.sh ccv_rcu_killsleep "$B/killsleep" -- "$B/killsleep/tb"
for c in drop1 drop2; do
  if [ -x "$B/killsleep/tb" ] && ! "$B/killsleep/tb" --control "$c" >"$B/killsleep.$c.log" 2>&1 &&
     grep -q "control $c: .*: FAIL$" "$B/killsleep.$c.log"; then
    say "ccv_rcu_killsleep control $c" "caught"
  else
    say "ccv_rcu_killsleep control $c" "NOT CAUGHT ($B/killsleep.$c.log)"; fail=1
  fi
done
bench rcu_mig test/rcu/cg-build.sh rcu_mig "$B/rcu_mig" -- "$B/rcu_mig/tb"
grep -h "^mig M5\|^mig restore credit\|^mig full rate\|^mig kill coverage" "$B/rcu_mig.log" 2>/dev/null | sed 's/^/    /'
# The tight depth, one less than CCV_CREDIT_DEPTH (RA-163): COMB is full rate
# there too; credlate is its control, credlate2 CCV_CREDIT_DEPTH's.
bench rcu_mig_cd3 test/rcu/cg-build.sh rcu_mig_cd3 "$B/rcu_mig_cd3" -- "$B/rcu_mig_cd3/tb"
grep -h "^mig M5\|^mig full rate" "$B/rcu_mig_cd3.log" 2>/dev/null | sed 's/^/    /'
for uc in rcu_mig:rlie rcu_mig:cred rcu_mig:wake rcu_mig:stall2 rcu_mig:credlate2 rcu_mig:interleave rcu_mig_cd3:credlate; do
  u=${uc%%:*} c=${uc#*:}
  # interleave (RA-28 (b); WA-12 (17)) is caught by the RTL's own
  # mig_rs_warp assertion, which stops the run before it reports.
  want="control $c .* [1-9][0-9]* mismatches: FAIL$"
  [ "$c" = interleave ] && want="Assertion failed in TOP\.rcu_mig\.mig_rs_warp"
  if [ -x "$B/$u/tb" ] && ! "$B/$u/tb" --control "$c" >"$B/$u.$c.log" 2>&1 &&
     grep -q "$want" "$B/$u.$c.log"; then
    say "$u control $c" "caught"
  else
    say "$u control $c" "NOT CAUGHT ($B/$u.$c.log)"; fail=1
  fi
done
# The kill ack never precedes a pairing credit (RA 183 (10)): built without
# rcu_mig's credit term in quiet (KQ_CR 0), the bench must fail on it.
if test/rcu/cg-build.sh rcu_mig_nokq "$B/rcu_mig_nokq" >"$B/rcu_mig_nokq.build.log" 2>&1 &&
   ! "$B/rcu_mig_nokq/tb" >"$B/rcu_mig.nokq.log" 2>&1 &&
   grep -q "quiet rises with a pairing credit" "$B/rcu_mig.nokq.log"; then
  say "rcu_mig control nokq" "caught"
else
  say "rcu_mig control nokq" "NOT CAUGHT ($B/rcu_mig.nokq.log)"; fail=1
fi
# RA 185 (2): built keeping a killed warp's late map or command (LATE_DROP
# 0), the late map pairs and its dead demotion runs; (3): built acking a
# kill that stopped a demotion with its credits out (KQ_DM 0).
# RA 198: built keeping a killed warp's stale restore command (DIR1_DROP 0),
# it sits unpaired and holds the next kill's quiet.
# RA 202 (1): built without the credit term in busy (BUSY_DC 0), busy falls
# after row 16 with rcu_pca_mig credits still out.
for cw in "nold:demotion row of a warp with no demotion" "nokd:quiet rises with a killed demotion's credits out" \
          "nod1:quiet not risen after a kill" "nobc:busy low with demotion credits out"; do
  c=${cw%%:*}; want=${cw#*:}
  if test/rcu/cg-build.sh rcu_mig_$c "$B/rcu_mig_$c" >"$B/rcu_mig_$c.build.log" 2>&1 &&
     ! "$B/rcu_mig_$c/tb" >"$B/rcu_mig.$c.log" 2>&1 &&
     grep -q "$want" "$B/rcu_mig.$c.log"; then
    say "rcu_mig control $c" "caught"
  else
    say "rcu_mig control $c" "NOT CAUGHT ($B/rcu_mig.$c.log)"; fail=1
  fi
done
for m in lanes mem; do
  us="rcu_${m}_c4"; [ $m = lanes ] && us="$us rcu_lanes_sm"; [ "${1:-}" = --full ] && us="$us rcu_$m"
  for u in $us; do bench "$u" test/rcu/cg-build.sh "$u" "$B/$u" -- "$B/$u/tb"; done
  case $m in lanes) cs="bypage bypclass immpos pcrow swlate sfusec dstout" ;; mem) cs="align pstlane addr-lead nodata-p0" ;; esac
  for c in $cs; do
    # A control is caught by the bench's own compare, or, for sfusec, by the
    # RTL's lanes_lockstep assertion, which stops the run before it reports.
    want="control $c: .* [1-9][0-9]* mismatches: FAIL$"
    [ "$c" = sfusec ] && want="Assertion failed in TOP\.rcu_lanes\.lanes_lockstep"
    [ "$c" = dstout ] && want="Assertion failed in TOP\.rcu_lanes\.lanes_dst_in_foot"
    [ "$c" = nodata-p0 ] && want="Assertion failed in TOP\.rcu_mem\.mem_nodata_p0"
    if [ -x "$B/rcu_${m}_c4/tb" ] && ! "$B/rcu_${m}_c4/tb" --control "$c" >"$B/rcu_$m.$c.log" 2>&1 &&
       grep -q "$want" "$B/rcu_$m.$c.log"; then
      say "rcu_$m control $c" "caught"
    else
      say "rcu_$m control $c" "NOT CAUGHT ($B/rcu_$m.$c.log)"; fail=1
    fi
  done
done
exit $fail
