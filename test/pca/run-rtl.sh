#!/usr/bin/env bash
# PI's PCA RTL benches under Verilator, assertions on (docs/pca-impl.md;
# docs/pca-rtl-partition.md). One PASS line each; any failure fails the run.
#   pca_eng: test/pca/eng_tb.cpp, built a step at a time (the partition's
#     section 6). Steps 1 and 2, the demotion's write side and the
#     restore's read side: the model's own runs under Config::rx
#     (pca-test --row-trace, demotions and restores, no kill), every SRAM
#     write and read (bank, address, the encoded word), every rcu_pca_mig
#     credit, every pca_rcu_mig row and pca_fet_mig state sent with its
#     payload, and every ECC event, each in its cycle. Bins: a row landing
#     in its command's cycle (with_cmd), a row and a state sent, a ce and
#     a ue, summed over the traces.
#     The divergence landing (C), inside pca_eng since PI-28 (WA's ruling
#     A), in FA-8's beats: each beat the model lands (its 220-bit payload
#     on fdp_cp01h a cycle after its lead: warp, beat index, a 212-bit
#     word) is written at G+1 to the RF its index names (its place and
#     its word) or dropped if its warp is dead, with the fet_pca_mig
#     credit at that release (R10); after a write state's last beat,
#     div_in at G+2 (R7) unless a kill took the warp first, and the open
#     set clear after it. A state FET cut at a kill's mask (no last beat)
#     writes its beats and sends no div_in. Bins: rf_writes and div_drops
#     (states), div_cuts and div_ins. Control ahead (--control ahead: a
#     state before its command, E14 broken) must trip eng_div_e14; E14's
#     beat form (no command after beat 0) is fv_div's.
#     - mutants CCV_MUT_ENG_NO_BUSY (a bank written the cycle after an
#       access), CCV_MUT_ENG_Q2_LATE (a row placed by Q2 written a cycle
#       late), CCV_MUT_ENG_Q2_EARLY (a row landing with its command written
#       in its landing cycle from the wire, WA re:PI-23 (2)),
#       CCV_MUT_ENG_CREDIT_AT_LAND (the credit as the row lands),
#       CCV_MUT_ENG_SYN_BANK (the syndrome from the word a stage on) and
#       CCV_MUT_ENG_ECC_FIX_LATE (the fix from the syndrome being formed),
#       CCV_MUT_ENG_ECC_BANK (an ECC event's flag on the other bank's
#       instance), CCV_MUT_ENG_ECC_ROW (its row from the read a stage
#       behind), CCV_MUT_ENG_CCR_RL (ccv_rau_pca_mig's credit lost
#       when a row lands the same cycle),
#       CCV_MUT_ENG_WAKE_LATE (RAU's wake dropped from PCA's own),
#       CCV_MUT_ENG_WAKE_NO_SKID (the skid's rows dropped from it),
#       CCV_MUT_ENG_DIV_LATE (div_in taken a cycle late),
#       CCV_MUT_ENG_DIV_NO_CLEAR (a write leaves its warp open),
#       CCV_MUT_ENG_DIV_DROP_KEEPS_CREDIT (a drop returns no credit) and
#       CCV_MUT_ENG_DONE_ORDER (demotions' dones ahead of restores'): the
#       bench must report a mismatch first, on some trace; with
#       CCV_MUT_ENG_ERR_NO_UE (a ue done's pca_cru_err without its ue bit)
#       CCV_MUT_ENG_ALERT_STALE (the level last sent, not ce_alert's),
#       CCV_MUT_ENG_ALERT_NO_HOLD (an alert-only change sent without its
#       hold), CCV_MUT_ENG_DWAKE_NO_MAP (the map's term dropped from the
#       dones' wake) and CCV_MUT_ENG_EWAKE_NO_ALERT (the alert's term
#       dropped from cru_err's; rr_csr changes ce_alert with PCA idle).
#     Step 3b-1, the done channel (pca_rau_done): each restore's and each
#     demotion's done, its warp, direction and cycle, against the model's
#     'O' records (Config::r11: a demotion closed in its row-16 write
#     cycle pends a cycle later), with RAU's done credit returned the
#     cycle after each valid. PASS needs a restore done and a demotion done.
#     The wakes: RAU's wake a level held from its lead through each
#     command, with lapses that bring no command (re:PI-24); each
#     outbound channel's receiver kept always quiesced, with
#     ccv_common_chk_wake's obligation: a valid while it is owed fails;
#     all four of PCA's outbound channels: rcu_mig, fet_mig, rau_mig_done
#     and cru_err.
#     The clock enable: pca_eng's quiesced level (qsc_cp03h) high through
#     each run the model idles (from 2 cycles in, but where RAU's wake was
#     up), every trace; and behind a mirror of ccv_common_clk (--gate 1),
#     its wakes the leads' and kill_valid's, its quiesced qsc: every trace
#     again, a kill_valid on a closed edge taken a cycle late through the
#     epoch (the model's ack moved with it), and no other input on a
#     closed edge; then again with the bench's credits back 6 cycles late
#     (--cr-lag 6), FET's at most 1 (its beats go a cycle apart only
#     with the credit back within a cycle; the model takes that). Mutants CCV_MUT_ENG_QSC_STUCK (ungated),
#     CCV_MUT_ENG_KILL_NO_EPOCH (gated) and CCV_MUT_ENG_QSC_NO_CREDIT
#     (gated, credits late) must each fail on some trace.
#     The kill (PI-26; its entry flops kvi, kei and kmi, WA's ruling on
#     PI-31): kill_ack and its epoch against the model's, and, from the
#     ports alone, no killed warp's row in flight on pca_rcu_mig (sent,
#     its credit not home) at its ack, nor sent after it until a
#     direction-0 command for the warp. Bins: kill_acks_checked (an ack
#     with a union) and killed_rows_home (a killed warp's row sent after
#     its mask and home before the ack: a row started at K lands before
#     the ack, the ack waiting for its credit) and kill_preempts (the
#     machine check's all-ones kill_valid, a new epoch, while a kill
#     pends: the kmc_* traces). Mutants
#     CCV_MUT_ENG_KILL_SENDS_DEAD, CCV_MUT_ENG_KILL_NO_RESTART and
#     CCV_MUT_ENG_KILL_LATE_STOP (sends stopped from K+2, kl, not from
#     kvi's K+1) must fail on some trace; CCV_MUT_ENG_KILL_EARLY_ACK (the
#     ack without its rows' credits) must trip the in-flight check.
#     The error injection (ccv_common_err's INJECT, ERR_CTRL [16]): the
#     model's rr_rinj_ce and rr_rinj_ue traces under --rtl-inj, their flips
#     (one slice's data bit 0, and bit 1 with two) made by pca_eng's own
#     pending set from inj_go two cycles ahead of the write, not put into
#     the macro's array: the write's data carry them, its check bits are
#     the clean word's, and the read's ce and ue follow. Mutants
#     CCV_MUT_ENG_INJ_HOLD (the pending bit never cleared: the instance's
#     next write flipped too) and CCV_MUT_ENG_INJ_ONE (inj_two ignored)
#     must each fail on one of them.
#   pca_csr: test/pca/csr_tb.cpp, random stimulus in its senders' forms
#     (the done and its direction a cycle on, ccv_common_err's ECC lead and
#     flags, u_err's CSR answer and the header's held own_req, pca_eng's
#     quiesced terms), held to a reference from the contract: each counter
#     every cycle (saturating, preloaded near the top now and then, a
#     write's clear and the event it loses), the own words' answer and any
#     other's passed up unchanged, and quiesced low the cycle after any
#     capture. Three mixes, 20,000 cycles each. Mutants CCV_MUT_CSR_NOSAT,
#     CCV_MUT_CSR_PASS, CCV_MUT_CSR_NO_CLEAR and CCV_MUT_CSR_QSC_LATE must
#     each fail.
set -uo pipefail
cd "$(dirname "$0")/../.."
B=build/pca-rtl; mkdir -p "$B"
fail=0
say() { printf '  %-52s %s\n' "$1" "$2"; }
ok() { grep -q ": PASS$" "$1"; }

# The model.
if ! g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/pca \
     sim/pca/pca_core.cpp sim/pca/pca_test.cpp -o "$B/pca-test" >"$B/pca-test.build.log" 2>&1; then
  say "pca-test" "FAIL (build; $B/pca-test.build.log)"; exit 1
fi
# ---- pca_eng ----------------------------------------------------------------
# The restore traces (no kill) and the kill traces (the random runs take
# kills, and the directed kills sweep the kill's cycle): both run.
R=$B/row-traces; RK=$B/row-traces-kill; rm -rf "$R" "$RK"; mkdir -p "$R" "$RK"
if "$B/pca-test" --row-trace "$R" 10 restore >"$B/pca-test.rtrace.log" 2>&1; then
  say "pca-test --row-trace restore" "$(ls "$R"/*.trace | wc -l) traces"
else
  say "pca-test --row-trace restore" "FAIL ($B/pca-test.rtrace.log)"; fail=1
fi
if "$B/pca-test" --row-trace "$RK" 10 kill >"$B/pca-test.ktrace.log" 2>&1; then
  say "pca-test --row-trace kill" "$(ls "$RK"/*.trace | wc -l) traces"
else
  say "pca-test --row-trace kill" "FAIL ($B/pca-test.ktrace.log)"; fail=1
fi
u=pca_eng
if ! test/pca/cg-build.sh $u "$B/$u" >"$B/$u.build.log" 2>&1; then
  say "$u" "FAIL (build; $B/$u.build.log)"; exit 1
fi
n=0 bad=0 checks=0 wc=0 ns=0 nf=0 nce=0 nue=0 nwk=0 nlp=0 ndn=0 ndr=0 ner=0 neu=0 nk=0 nak=0 ndp=0 nka=0 nkh=0 nkp=0 nrw=0 ndd=0 ndc=0 ndi=0
cnt() { grep -oE "(^| )$1 [0-9]+" "$2" | head -1 | awk '{print $NF}'; }
for f in "$R"/*.trace "$RK"/*.trace; do
  [ -e "$f" ] || continue
  n=$((n + 1)); l="$B/$u.$(basename "$(dirname "$f")").$(basename "$f" .trace).log"
  if "$B/$u/tb" --trace "$f" >"$l" 2>&1 && ok "$l"; then
    checks=$((checks + $(grep -o '[0-9]* checks' "$l" | head -1 | cut -d' ' -f1)))
    wc=$((wc + $(cnt with_cmd "$l"))); ns=$((ns + $(cnt sends "$l"))); nf=$((nf + $(cnt states "$l")))
    nce=$((nce + $(cnt ce "$l"))); nue=$((nue + $(cnt ue "$l"))); nwk=$((nwk + $(cnt wakes "$l"))); nlp=$((nlp + $(cnt lapses "$l")))
    ndn=$((ndn + $(cnt dones "$l"))); ndr=$((ndr + $(cnt restore_dones "$l")))
    ner=$((ner + $(cnt errs "$l"))); neu=$((neu + $(cnt ue_errs "$l")))
    nk=$((nk + $(cnt kills "$l"))); nak=$((nak + $(cnt acks "$l"))); ndp=$((ndp + $(cnt dropped "$l")))
    nka=$((nka + $(cnt kill_acks_checked "$l"))); nkh=$((nkh + $(cnt killed_rows_home "$l"))); nkp=$((nkp + $(cnt kill_preempts "$l")))
    nrw=$((nrw + $(cnt rf_writes "$l"))); ndd=$((ndd + $(cnt div_drops "$l"))); ndc=$((ndc + $(cnt div_cuts "$l"))); ndi=$((ndi + $(cnt div_ins "$l")))
  else
    bad=$((bad + 1)); say "$u trace $(basename "$f")" "FAIL ($l)"; fail=1
  fi
done
# The bins, each at least once over the traces.
nec=$((ner - neu))
bins="with_cmd $wc, sends $ns, states $nf, ce $nce, ue $nue, wakes $nwk, lapses $nlp, dones $ndn, restore_dones $ndr, ue_errs $neu, alert_errs $nec, kills $nk, acks $nak, dropped $ndp, kill_acks_checked $nka, killed_rows_home $nkh, kill_preempts $nkp, rf_writes $nrw, div_drops $ndd, div_cuts $ndc, div_ins $ndi"
if [ "$n" -ge 100 ] && [ "$bad" = 0 ] && [ "$wc" -ge 1 ] && [ "$ns" -ge 1 ] && [ "$nf" -ge 1 ] &&
   [ "$nce" -ge 1 ] && [ "$nue" -ge 1 ] && [ "$nwk" -ge 1 ] && [ "$nlp" -ge 1 ] &&
   [ "$ndn" -ge 1 ] && [ "$ndr" -ge 1 ] && [ "$neu" -ge 1 ] && [ "$nec" -ge 1 ] &&
   [ "$nk" -ge 1 ] && [ "$nak" -ge 1 ] && [ "$ndp" -ge 1 ] && [ "$nka" -ge 1 ] && [ "$nkh" -ge 1 ] && [ "$nkp" -ge 1 ] &&
   [ "$nrw" -ge 1 ] && [ "$ndd" -ge 1 ] && [ "$ndc" -ge 1 ] && [ "$ndi" -ge 1 ]; then
  say "$u traces" "PASS ($n traces, $checks checks; $bins)"
else
  say "$u traces" "FAIL ($bad of $n failed; at least 100 wanted; $bins)"; fail=1
fi
# E14 broken: a state landed before its warp's command must trip
# eng_div_e14 (the first restore trace is enough).
f=$(ls "$R"/*.trace 2>/dev/null | head -1) l="$B/$u.ahead.log"
if [ -n "$f" ] && ! "$B/$u/tb" --control ahead --trace "$f" >"$l" 2>&1 &&
   grep -q "Assertion failed in TOP.$u.eng_div_e14" "$l"; then
  say "$u control ahead" "caught (eng_div_e14)"
else
  say "$u control ahead" "NOT CAUGHT ($l)"; fail=1
fi
for m in CCV_MUT_ENG_NO_BUSY CCV_MUT_ENG_Q2_LATE CCV_MUT_ENG_Q2_EARLY CCV_MUT_ENG_CREDIT_AT_LAND \
         CCV_MUT_ENG_SYN_BANK CCV_MUT_ENG_ECC_FIX_LATE CCV_MUT_ENG_WAKE_LATE CCV_MUT_ENG_WAKE_NO_SKID \
         CCV_MUT_ENG_DIV_LATE CCV_MUT_ENG_DONE_ORDER CCV_MUT_ENG_ERR_NO_UE CCV_MUT_ENG_ALERT_STALE \
         CCV_MUT_ENG_KILL_LATE_STOP CCV_MUT_ENG_KILL_SENDS_DEAD CCV_MUT_ENG_KILL_NO_RESTART \
         CCV_MUT_ENG_DWAKE_NO_MAP CCV_MUT_ENG_EWAKE_NO_ALERT CCV_MUT_ENG_ALERT_NO_HOLD \
         CCV_MUT_ENG_ECC_BANK CCV_MUT_ENG_ECC_ROW CCV_MUT_ENG_CCR_RL \
         CCV_MUT_ENG_DIV_NO_CLEAR CCV_MUT_ENG_DIV_DROP_KEEPS_CREDIT; do
  caught=""
  if test/pca/cg-build.sh $u "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1; then
    for f in "$R"/*.trace "$RK"/*.trace; do
      l="$B/$u.$m.$(basename "$f" .trace).log"
      if ! "$B/$u.$m/tb" --trace "$f" >"$l" 2>&1 && head -1 "$l" | grep -qE "^$u: cycle [0-9]+ \(t [0-9]+\): "; then
        caught=$(basename "$f" .trace); break
      fi
    done
  fi
  if [ -n "$caught" ]; then say "$u mutant $m" "caught ($caught)"; else say "$u mutant $m" "NOT CAUGHT"; fail=1; fi
done
# Behind ccv_common_clk's gate, on pca_eng's quiesced level (qsc): at
# hysteresis 1, and at 1 with the bench's credits back 6 cycles late, so a
# credit is the last thing home. Every trace passes, with an edge closed
# and a kill taken late through the epoch somewhere.
for o in "--gate 1" "--gate 1 --cr-lag 6"; do
  n=0 bad=0 gc=0 gk=0 tag=$(echo "$o" | tr -d ' -')
  for f in "$R"/*.trace "$RK"/*.trace; do
    [ -e "$f" ] || continue
    n=$((n + 1)); l="$B/$u.$tag.$(basename "$(dirname "$f")").$(basename "$f" .trace).log"
    # shellcheck disable=SC2086
    if "$B/$u/tb" $o --trace "$f" >"$l" 2>&1 && ok "$l"; then
      gc=$((gc + $(grep -oE "gated [0-9]+ in" "$l" | head -1 | cut -d' ' -f2)))
      gk=$((gk + $(grep -oE "[0-9]+ kills late" "$l" | head -1 | cut -d' ' -f1)))
    else
      bad=$((bad + 1)); say "$u trace $(basename "$f"), $o" "FAIL ($l)"; fail=1
    fi
  done
  if [ "$n" -ge 100 ] && [ "$bad" = 0 ] && [ "$gc" -ge 1 ] && [ "$gk" -ge 1 ]; then
    say "$u traces, $o" "PASS ($n traces; $gc edges closed, $gk kills late)"
  else
    say "$u traces, $o" "FAIL ($bad of $n failed; $gc edges closed, $gk kills late)"; fail=1
  fi
done
# The clock enable's mutants, each on some trace: CCV_MUT_ENG_QSC_STUCK
# (qsc never high) by the quiesced-vs-idle check, ungated;
# CCV_MUT_ENG_KILL_NO_EPOCH (a kill_valid on a closed edge lost) gated;
# CCV_MUT_ENG_QSC_NO_CREDIT (qsc high with a credit out) gated with the
# credits late, a credit landing on a closed edge.
for mo in "CCV_MUT_ENG_QSC_STUCK||$u: t [0-9]+: not quiesced" \
          "CCV_MUT_ENG_KILL_EARLY_ACK||$u: cycle [0-9]+ \(t [0-9]+\): a row of killed warp [0-9]+ in flight at the ack" \
          "CCV_MUT_ENG_KILL_NO_EPOCH|--gate 1|$u: cycle [0-9]+ \(t [0-9]+\): " \
          "CCV_MUT_ENG_QSC_NO_CREDIT|--gate 1 --cr-lag 6|$u: cycle [0-9]+ \(t [0-9]+\): .* on a gated edge"; do
  IFS='|' read -r m o pat <<<"$mo"
  caught=""
  if test/pca/cg-build.sh $u "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1; then
    for f in "$R"/*.trace "$RK"/*.trace; do
      l="$B/$u.$m.$(basename "$f" .trace).log"
      # shellcheck disable=SC2086
      if ! "$B/$u.$m/tb" $o --trace "$f" >"$l" 2>&1 && head -1 "$l" | grep -qE "^$pat"; then
        caught=$(basename "$f" .trace); break
      fi
    done
  fi
  if [ -n "$caught" ]; then say "$u mutant $m${o:+, $o}" "caught ($caught)"
  else say "$u mutant $m${o:+, $o}" "NOT CAUGHT"; fail=1; fi
done
# The error injection through pca_eng (--rtl-inj): both traces pass, each
# with its injection checked; then its mutants, each caught on one.
n=0 bad=0 ni=0
for f in "$R"/rr_rinj_*.trace; do
  [ -e "$f" ] || continue
  n=$((n + 1)); l="$B/$u.rtlinj.$(basename "$f" .trace).log"
  if "$B/$u/tb" --rtl-inj --trace "$f" >"$l" 2>&1 && ok "$l"; then
    ni=$((ni + $(cnt "rtl inj" "$l")))
  else
    bad=$((bad + 1)); say "$u trace $(basename "$f"), --rtl-inj" "FAIL ($l)"; fail=1
  fi
done
if [ "$n" -ge 2 ] && [ "$bad" = 0 ] && [ "$ni" -ge 2 ]; then
  say "$u traces, --rtl-inj" "PASS ($n traces; $ni injections)"
else
  say "$u traces, --rtl-inj" "FAIL ($bad of $n failed; $ni injections)"; fail=1
fi
for m in CCV_MUT_ENG_INJ_HOLD CCV_MUT_ENG_INJ_ONE; do
  caught=""
  if test/pca/cg-build.sh $u "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1; then
    for f in "$R"/rr_rinj_*.trace; do
      l="$B/$u.$m.$(basename "$f" .trace).log"
      if ! "$B/$u.$m/tb" --rtl-inj --trace "$f" >"$l" 2>&1 && head -1 "$l" | grep -qE "^$u: cycle [0-9]+ \(t [0-9]+\): "; then
        caught=$(basename "$f" .trace); break
      fi
    done
  fi
  if [ -n "$caught" ]; then say "$u mutant $m, --rtl-inj" "caught ($caught)"
  else say "$u mutant $m, --rtl-inj" "NOT CAUGHT"; fail=1; fi
done
# ---- pca_csr ----------------------------------------------------------------
u=pca_csr
if ! test/pca/cg-build.sh $u "$B/$u" >"$B/$u.build.log" 2>&1; then
  say "$u" "FAIL (build; $B/$u.build.log)"; fail=1
else
  l="$B/$u.run.log"
  if "$B/$u/tb" --run 20000 >"$l" 2>&1; then
    say "$u random" "PASS ($(grep -c ' 0 failures' "$l") mixes; $(grep -o 'saturated [0-9]*' "$l" | awk '{s+=$2} END {print s}') saturations)"
  else
    say "$u random" "FAIL ($l)"; fail=1
  fi
  for m in CCV_MUT_CSR_NOSAT CCV_MUT_CSR_PASS CCV_MUT_CSR_NO_CLEAR CCV_MUT_CSR_QSC_LATE; do
    l="$B/$u.$m.log"
    if test/pca/cg-build.sh $u "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1 && \
       ! "$B/$u.$m/tb" --run 20000 >"$l" 2>&1 && head -1 "$l" | grep -qE "^$u: cycle [0-9]+: "; then
      say "$u mutant $m" "caught ($(head -1 "$l" | sed 's/^[^:]*: cycle [0-9]*: //; s/ [0-9a-f]*, want.*//'))"
    else
      say "$u mutant $m" "NOT CAUGHT"; fail=1
    fi
  done
fi
exit $fail
