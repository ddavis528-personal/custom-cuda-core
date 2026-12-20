#!/usr/bin/env bash
# EI's DEC RTL bench under Verilator, assertions on (DEC tab D13, item 11):
# four dec_slots and dec_emit (test/dec/dec_tbtop.sv) against the DEC model,
# test/dec/dec_tb.cpp: every uop on ccv_dec_ooe_uop, its slot, cycle and
# fields, every fet_dec credit and the pointer, cycle by cycle, three seeds.
# One PASS line each; any failure fails the run. Then its controls, each of
# which must fail: the model's breaks (skip-pointer, no-pair-wait,
# split-pair, no-cursor, kill-spares-buffer, no-held, late-release, and
# (c1)'s rules undone: c1-bypass, c1-rem, c1-rem1, c1-cred; b2's: b2-p3, b2-never) and the bench's (sext, crack, credit, lead) at the
# ports; killx (dec_emit's kill_valid hidden), which dec_emit_kill_held
# must stop and under which the kmark bin stays empty; copy, which the selection copies' checker (dec_sel_copy) must
# stop; upper (FET's bytes past the length nonzero), which
# dec_slot_instr_len must stop; and hdgate (a bit of each head dec_emit
# takes flipped), which dec_emit_hd, the gated heads' check, must stop;
# and lstx (list entry 0 of each head flipped), which dec_emit_lst must stop;
# and fullwalk (a build walking p to p+3), which dec_emit_p3 must stop.
set -uo pipefail
cd "$(dirname "$0")/../.."
B=build/dec-rtl; mkdir -p "$B"
fail=0
say() { printf '  %-52s %s\n' "$1" "$2"; }
if ! test/dec/cg-build.sh dec "$B/dec" >"$B/dec.build.log" 2>&1; then
  say dec "FAIL (build; $B/dec.build.log)"; exit 1
fi
tb=$B/dec/tb
for seed in 1 2 3; do
  if "$tb" --seed "$seed" --cycles 100000 >"$B/dec.$seed.log" 2>&1 &&
     grep -q ": PASS$" "$B/dec.$seed.log"; then
    say "dec seed $seed" "PASS ($(grep -o '[0-9]* uops sent' "$B/dec.$seed.log"))"
  else
    say "dec seed $seed" "FAIL ($B/dec.$seed.log)"; tail -5 "$B/dec.$seed.log" | sed 's/^/    /'; fail=1
  fi
done
# The port controls: caught only by a mismatch at the ports (exit 1), not
# by the model's own assertions alone (exit 3).
for c in skip-pointer no-pair-wait split-pair no-cursor kill-spares-buffer no-held \
         late-release c1-bypass c1-rem c1-rem1 c1-cred b2-p3 b2-never sext crack credit; do
  "$tb" --cycles 20000 --control "$c" >"$B/dec.$c.log" 2>&1
  if grep -q "^dec_tb: FAIL t=" "$B/dec.$c.log"; then
    say "dec control $c" "caught"
  else
    say "dec control $c" "NOT CAUGHT ($B/dec.$c.log)"; fail=1
  fi
done
for c in lead:dec_slot_rx_one_warp copy:dec_sel_copy upper:dec_slot_instr_len hdgate:dec_emit_hd \
         killx:dec_emit_kill_held lstx:dec_emit_lst; do
  n=${c%%:*} a=${c#*:}
  if ! "$tb" --cycles 20000 --control "$n" >"$B/dec.$n.log" 2>&1 &&
     grep -q "$a" "$B/dec.$n.log"; then
    say "dec control $n" "caught ($a)"
  else
    say "dec control $n" "NOT CAUGHT ($B/dec.$n.log)"; fail=1
  fi
done
# b2's assertion (EI-30): a build that walks in full (DEC_CTL_FULL_WALK),
# under which dec_emit_p3 must fire.
if DEC_VL_DEFINES=+define+DEC_CTL_FULL_WALK test/dec/cg-build.sh dec "$B/dec-fw" >"$B/dec-fw.build.log" 2>&1 &&
   ! "$B/dec-fw/tb" --cycles 20000 --control fullwalk >"$B/dec.fullwalk.log" 2>&1 && grep -q dec_emit_p3 "$B/dec.fullwalk.log"; then
  say "dec control fullwalk" "caught (dec_emit_p3)"
else
  say "dec control fullwalk" "NOT CAUGHT ($B/dec.fullwalk.log)"; fail=1
fi
# The marking bin's control: with dec_emit's kill hidden (killx), no head
# is marked, so the bin is empty (and the full run's coverage, which needs
# it, would fail).
if grep -q "kmark 0[ ;(]" "$B/dec.killx.log" || grep -q "kmark 0$" "$B/dec.killx.log"; then
  say "dec control killx (kmark bin)" "empty"
else
  say "dec control killx (kmark bin)" "NOT EMPTY ($B/dec.killx.log)"; fail=1
fi
exit $fail
