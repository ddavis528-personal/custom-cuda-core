#!/usr/bin/env bash
# PI's PCA RTL benches under Verilator, assertions on (docs/pca-impl.md;
# docs/pca-rtl-partition.md). One PASS line each; any failure fails the run.
#   pca_div: test/pca/div_tb.cpp, the divergence landing (C): the 1,056-flop
#     capture, the write to the five RFs at L+1 or the drop of a dead warp's
#     state, the fet_pca_mig credit at that release (R10), div_in at L+2
#     (R7), and Q8's copy of pca_eng's open set and dead mask, against a
#     value model of the landing in the model's terms.
#     - random: 40 segments of generated commands, states, credits and kills
#       (E14-legal), with its coverage bins.
#     - traces: the PCA model's own runs (pca-test --div-trace), cycle by
#       cycle: every write, drop and open set the model made, the RTL makes.
#     - control ahead (a state before its command, E14 broken): must trip
#       div_e14.
#     - mutants CCV_MUT_DIV_NO_CLEAR (a write leaves its warp open) and
#       CCV_MUT_DIV_DROP_KEEPS_CREDIT (a drop returns no credit): the bench
#       must report a mismatch before any assertion.
#     - gated (--gate 1): the random run and the traces again behind a
#       mirror of ccv_common_clk at hysteresis 1, its quiescent term
#       pca_div's share of pca_eng's (dbz, the leads, the epoch), its wakes
#       the leads' 4 cycles ahead and kill_valid's own; a kill_valid on a
#       closed edge is taken through the epoch a cycle late, and the bench
#       moves the model's mask with it. Mutant CCV_MUT_DIV_KILL_NO_EPOCH
#       (the late kill lost) must be caught there.
#   pca_eng: test/pca/eng_tb.cpp, built a step at a time (the partition's
#     section 6). Steps 1 and 2, the demotion's write side and the
#     restore's read side: the model's own runs under Config::rx
#     (pca-test --row-trace, demotions and restores, no kill), every SRAM
#     write and read (bank, address, the encoded word), every rcu_pca_mig
#     credit, every pca_rcu_mig row and pca_fet_mig state sent with its
#     payload, and every ECC event, each in its cycle. Bins: a row landing
#     in its command's cycle (with_cmd), a row and a state sent, a ce and
#     a ue, summed over the traces.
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
#       CCV_MUT_ENG_DIV_LATE (pca_div's div_in taken a cycle late) and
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
#     cycle pends a cycle later), with pca_div's div_in driven as the
#     model saw it and RAU's done credit returned the cycle after each
#     valid. PASS needs a restore done and a demotion done.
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
#     (--cr-lag 6). Mutants CCV_MUT_ENG_QSC_STUCK (ungated),
#     CCV_MUT_ENG_KILL_NO_EPOCH (gated) and CCV_MUT_ENG_QSC_NO_CREDIT
#     (gated, credits late) must each fail on some trace.
set -uo pipefail
cd "$(dirname "$0")/../.."
B=build/pca-rtl; mkdir -p "$B"
fail=0
say() { printf '  %-52s %s\n' "$1" "$2"; }
ok() { grep -q ": PASS$" "$1"; }

# The model's traces.
T=$B/div-traces; rm -rf "$T"; mkdir -p "$T"
if g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/pca \
     sim/pca/pca_core.cpp sim/pca/pca_test.cpp -o "$B/pca-test" >"$B/pca-test.build.log" 2>&1 &&
   "$B/pca-test" --div-trace "$T" 10 >"$B/pca-test.trace.log" 2>&1; then
  say "pca-test --div-trace" "$(ls "$T"/*.trace | wc -l) traces"
else
  say "pca-test --div-trace" "FAIL ($B/pca-test.trace.log)"; fail=1
fi

u=pca_div
if ! test/pca/cg-build.sh $u "$B/$u" >"$B/$u.build.log" 2>&1; then
  say "$u" "FAIL (build; $B/$u.build.log)"; exit 1
fi
if "$B/$u/tb" >"$B/$u.log" 2>&1 && ok "$B/$u.log"; then
  say "$u random" "PASS ($(grep -o '[0-9]* checks' "$B/$u.log" | head -1))"
else
  say "$u random" "FAIL ($B/$u.log)"; tail -5 "$B/$u.log" | sed 's/^/    /'; fail=1
fi
# Behind ccv_common_clk's gate (hysteresis 1), the edges pca_div's own
# quiescent terms leave closed; a kill_valid on a closed edge is taken a
# cycle late through the epoch (the bench requires at least one).
l="$B/$u.gate.log"
if "$B/$u/tb" --gate 1 >"$l" 2>&1 && ok "$l"; then
  say "$u random, gated" "PASS ($(grep -o '[0-9]* edges closed, [0-9]* kills late' "$l"))"
else
  say "$u random, gated" "FAIL ($l)"; tail -5 "$l" | sed 's/^/    /'; fail=1
fi
for g in "" 1; do
  n=0 bad=0 checks=0
  for f in "$T"/*.trace; do
    [ -e "$f" ] || continue
    n=$((n + 1)); l="$B/$u.$(basename "$f" .trace)${g:+.gate}.log"
    if "$B/$u/tb" ${g:+--gate $g} --trace "$f" >"$l" 2>&1 && ok "$l"; then
      checks=$((checks + $(grep -o '[0-9]* checks' "$l" | head -1 | cut -d' ' -f1)))
    else
      bad=$((bad + 1)); say "$u trace $(basename "$f")${g:+, gated}" "FAIL ($l)"; fail=1
    fi
  done
  if [ "$n" -ge 30 ] && [ "$bad" = 0 ]; then
    say "$u traces${g:+, gated}" "PASS ($n traces, $checks checks)"
  else
    say "$u traces${g:+, gated}" "FAIL ($bad of $n failed; at least 30 wanted)"; fail=1
  fi
done
l="$B/$u.ahead.log"
if ! "$B/$u/tb" --control ahead >"$l" 2>&1 && grep -q "Assertion failed in TOP.$u.div_e14" "$l"; then
  say "$u control ahead" "caught (div_e14)"
else
  say "$u control ahead" "NOT CAUGHT ($l)"; fail=1
fi
for m in CCV_MUT_DIV_NO_CLEAR CCV_MUT_DIV_DROP_KEEPS_CREDIT; do
  l="$B/$u.$m.log"
  # The bench's own mismatch must come first: the first line is one.
  if test/pca/cg-build.sh $u "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1 &&
     ! "$B/$u.$m/tb" >"$l" 2>&1 && head -1 "$l" | grep -qE "^$u: cycle [0-9]+ \(t [0-9]+\): "; then
    say "$u mutant $m" "caught"
  else
    say "$u mutant $m" "NOT CAUGHT ($l)"; fail=1
  fi
done
# The epoch: without it a kill_valid on a closed edge is lost, so only the
# gated run can catch it.
m=CCV_MUT_DIV_KILL_NO_EPOCH l="$B/$u.$m.log"
if test/pca/cg-build.sh $u "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1 &&
   ! "$B/$u.$m/tb" --gate 1 >"$l" 2>&1 && head -1 "$l" | grep -qE "^$u: cycle [0-9]+ \(t [0-9]+\): "; then
  say "$u mutant $m, gated" "caught"
else
  say "$u mutant $m, gated" "NOT CAUGHT ($l)"; fail=1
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
n=0 bad=0 checks=0 wc=0 ns=0 nf=0 nce=0 nue=0 nwk=0 nlp=0 ndn=0 ndr=0 ner=0 neu=0 nk=0 nak=0 ndp=0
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
  else
    bad=$((bad + 1)); say "$u trace $(basename "$f")" "FAIL ($l)"; fail=1
  fi
done
# The bins, each at least once over the traces.
nec=$((ner - neu))
bins="with_cmd $wc, sends $ns, states $nf, ce $nce, ue $nue, wakes $nwk, lapses $nlp, dones $ndn, restore_dones $ndr, ue_errs $neu, alert_errs $nec, kills $nk, acks $nak, dropped $ndp"
if [ "$n" -ge 100 ] && [ "$bad" = 0 ] && [ "$wc" -ge 1 ] && [ "$ns" -ge 1 ] && [ "$nf" -ge 1 ] &&
   [ "$nce" -ge 1 ] && [ "$nue" -ge 1 ] && [ "$nwk" -ge 1 ] && [ "$nlp" -ge 1 ] &&
   [ "$ndn" -ge 1 ] && [ "$ndr" -ge 1 ] && [ "$neu" -ge 1 ] && [ "$nec" -ge 1 ] &&
   [ "$nk" -ge 1 ] && [ "$nak" -ge 1 ] && [ "$ndp" -ge 1 ]; then
  say "$u traces" "PASS ($n traces, $checks checks; $bins)"
else
  say "$u traces" "FAIL ($bad of $n failed; at least 100 wanted; $bins)"; fail=1
fi
for m in CCV_MUT_ENG_NO_BUSY CCV_MUT_ENG_Q2_LATE CCV_MUT_ENG_Q2_EARLY CCV_MUT_ENG_CREDIT_AT_LAND \
         CCV_MUT_ENG_SYN_BANK CCV_MUT_ENG_ECC_FIX_LATE CCV_MUT_ENG_WAKE_LATE CCV_MUT_ENG_WAKE_NO_SKID \
         CCV_MUT_ENG_DIV_LATE CCV_MUT_ENG_DONE_ORDER CCV_MUT_ENG_ERR_NO_UE CCV_MUT_ENG_ALERT_STALE \
         CCV_MUT_ENG_KILL_EARLY_ACK CCV_MUT_ENG_KILL_SENDS_DEAD CCV_MUT_ENG_KILL_NO_RESTART \
         CCV_MUT_ENG_DWAKE_NO_MAP CCV_MUT_ENG_EWAKE_NO_ALERT CCV_MUT_ENG_ALERT_NO_HOLD \
         CCV_MUT_ENG_ECC_BANK CCV_MUT_ENG_ECC_ROW CCV_MUT_ENG_CCR_RL; do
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
exit $fail
