#!/usr/bin/env bash
# EI's DEC RTL bench under Verilator, assertions on (DEC tab D13, item 11):
# ccv_dec (four dec_slots, dec_emit, dec_ctl, its gate, CSR header and kill;
# test/dec/dec_tbtop.sv) against the DEC model,
# test/dec/dec_tb.cpp: every uop on ccv_dec_ooe_uop, its slot, cycle and
# fields, every fet_dec credit and the pointer, cycle by cycle, three seeds.
# One PASS line each; any failure fails the run. Then its controls, each of
# which must fail: the model's breaks (skip-pointer, no-pair-wait,
# split-pair, no-cursor, kill-spares-buffer, no-held, late-release, and
# (c1)'s rules undone: c1-bypass, c1-rem, c1-rem1, c1-cred) and the bench's (sext, crack, credit, lead) at the
# ports; killx (dec_emit's kill_valid hidden), which dec_emit_kill_held
# must stop and under which the kmark bin stays empty; copy, which the selection copies' checker (dec_sel_copy) must
# stop; upper (FET's bytes past the length nonzero), which
# dec_slot_instr_len must stop; and hdgate (a bit of each head dec_emit
# takes flipped), which dec_emit_hd, the gated heads' check, must stop;
# and lstx (list entry 0 of each head flipped), which dec_emit_lst must stop;
# and copyx, a build (CCV_CTL_DEC_COPYX) with one receiver's copy of a
# slot's pop and flag wrong (DEC rev 77 (i)), which dec_rx_copy must stop;
# and qheld, a build (CCV_MUT_DEC_QUIESCE_HELD) whose gate shuts on a
# held entry, which dec_gated_empty must catch (DEC rev 98),
# and nokw, a build (CCV_MUT_DEC_NO_KILL_WAKE) with kill_valid out of
# ccv_dec's wake (DEC rev 92 (2)), which dec_kill_wake must stop.
# Then EI-28's directed run and its controls (no-hold, c1-rem1).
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
# EI-28's directed run: a crack on L < 6 credited lanes (OOE's returns
# withheld on the rest) goes over exactly 3*ceil(n/L) - 2 cycles at the
# ports; its controls no-hold (six lanes) and c1-rem1 (a cycle's wait)
# must fail it.
if "$tb" --directed >"$B/dec.directed.log" 2>&1; then
  say "dec directed (EI-28, L = 1 to 5)" "PASS"
else
  say "dec directed (EI-28, L = 1 to 5)" "FAIL ($B/dec.directed.log)"; fail=1
fi
for c in no-hold c1-rem1; do
  if ! "$tb" --directed --control "$c" >"$B/dec.directed.$c.log" 2>&1; then
    say "dec directed control $c" "caught"
  else
    say "dec directed control $c" "NOT CAUGHT ($B/dec.directed.$c.log)"; fail=1
  fi
done
# The port controls: caught only by a mismatch at the ports (exit 1), not
# by the model's own assertions alone (exit 3).
for c in skip-pointer no-pair-wait split-pair no-cursor kill-spares-buffer no-held \
         late-release c1-bypass c1-rem c1-rem1 c1-cred sext crack credit late-ack quietx; do
  "$tb" --cycles 20000 --control "$c" >"$B/dec.$c.log" 2>&1
  if grep -q "^dec_tb: FAIL t=" "$B/dec.$c.log"; then
    say "dec control $c" "caught"
  else
    say "dec control $c" "NOT CAUGHT ($B/dec.$c.log)"; fail=1
  fi
done
for c in lead:dec_slot_rx_one_warp copy:dec_sel_copy upper:dec_slot_instr_len hdgate:dec_emit_hd \
         killx:dec_emit_kill_held lstx:dec_emit_lst kax:dec_ctl_ka_copy; do
  n=${c%%:*} a=${c#*:}
  if ! "$tb" --cycles 20000 --control "$n" >"$B/dec.$n.log" 2>&1 &&
     grep -q "$a" "$B/dec.$n.log"; then
    say "dec control $n" "caught ($a)"
  else
    say "dec control $n" "NOT CAUGHT ($B/dec.$n.log)"; fail=1
  fi
done
# The receivers' copies' control (DEC rev 77 (i), EI-33): slot 2's copy
# of slot 1's flag inverted in one group, a build of its own.
if ! DEC_VL_DEFINES="${DEC_VL_DEFINES:-} +define+CCV_CTL_DEC_COPYX" \
     test/dec/cg-build.sh dec "$B/copyx" >"$B/copyx.build.log" 2>&1; then
  say "dec control copyx" "FAIL (build; $B/copyx.build.log)"; fail=1
elif ! "$B/copyx/tb" --cycles 20000 >"$B/dec.copyx.log" 2>&1 &&
     grep -q dec_rx_copy "$B/dec.copyx.log"; then
  say "dec control copyx" "caught (dec_rx_copy)"
else
  say "dec control copyx" "NOT CAUGHT ($B/dec.copyx.log)"; fail=1
fi
# The gated kill's control (DEC rev 92 (2)): kill_valid out of ccv_dec's
# wake, a build of its own; a kill that finds the gate shut (the gkill bin)
# leaves the edge that ends kvq's cycle undelivered.
if ! DEC_VL_DEFINES="${DEC_VL_DEFINES:-} +define+CCV_MUT_DEC_NO_KILL_WAKE" \
     test/dec/cg-build.sh dec "$B/nokw" >"$B/nokw.build.log" 2>&1; then
  say "dec control nokw" "FAIL (build; $B/nokw.build.log)"; fail=1
elif ! "$B/nokw/tb" --cycles 20000 >"$B/dec.nokw.log" 2>&1 &&
     grep -q dec_kill_wake "$B/dec.nokw.log"; then
  say "dec control nokw" "caught (dec_kill_wake)"
else
  say "dec control nokw" "NOT CAUGHT ($B/dec.nokw.log)"; fail=1
fi
# The pointer's control (DEC rev 98): quiesced ignores what the slots hold
# (CCV_MUT_DEC_QUIESCE_HELD), so the gate can shut on a held entry, where
# the pointer would freeze while the model's steps.
if ! DEC_VL_DEFINES="${DEC_VL_DEFINES:-} +define+CCV_MUT_DEC_QUIESCE_HELD" \
     test/dec/cg-build.sh dec "$B/qheld" >"$B/qheld.build.log" 2>&1; then
  say "dec control qheld" "FAIL (build; $B/qheld.build.log)"; fail=1
elif ! "$B/qheld/tb" --cycles 20000 >"$B/dec.qheld.log" 2>&1 &&
     grep -q dec_gated_empty "$B/dec.qheld.log"; then
  say "dec control qheld" "caught (dec_gated_empty)"
else
  say "dec control qheld" "NOT CAUGHT ($B/dec.qheld.log)"; fail=1
fi
# The marking bin's control: with dec_emit's kill hidden (killx), no head
# is marked, so the bin is empty (and the full run's coverage, which needs
# it, would fail).
if grep -q "kmark 0[ ;(,]" "$B/dec.killx.log" || grep -q "kmark 0$" "$B/dec.killx.log"; then
  say "dec control killx (kmark bin)" "empty"
else
  say "dec control killx (kmark bin)" "NOT EMPTY ($B/dec.killx.log)"; fail=1
fi
exit $fail
