#!/usr/bin/env bash
# RI's block lock-step (docs/rcu-impl.md, section 5, step 3): every kernel
# the oracles hold, run on the skeleton with the RCU model in place and its
# ports dumped (ccv-skel --port-dump rcu=), each dump replayed into
# rtl/rcu/ccv_rcu.sv under Verilator, assertions on, and every output
# compared every cycle (test/rcu/lockstep.py says what counts on each
# channel), and every event the RTL's monitor derives (test/rcu/evmon.py)
# against the model's log (CCV_RCU_EVLOG), the clock gate closed only where
# the model is idle. One line a kernel; any divergence or assertion fails
# the run.
# Then its negative controls, on vadd, each of which must diverge:
#   init  the RTL's register file left unmatched to the model's power-up
#   opnd  one operand bit a lane consumes flipped in the dump
#   ev    the model's first compared event dropped from its log
#   gate  the model's first idle dropped: the clock gate's first sleep
#         must find the model busy
#   row   one bit of the model's first written row value flipped
#   lead  the RTL's credits held a cycle ahead of the model's (RI-36): the
#         model credits issue and lane results the cycle they land, so the
#         strict compare must see the old one-cycle lead
#   arrival, pair, rzero, pzero, rdup, iso  a fault forced into the block that the
#         Q-53 checker of that name (test/rcu/rcu_q53_chk.sv, bound into
#         every replay) must report
#   dm, dmgap, rcr, dead  the same on swap_demote's dump: a demotion row
#         misnumbered, the engine idle 5 cycles mid-demotion (under
#         +q53_idle_r=4), a restore credit withheld, a credit before any
#         write
# Migration: stall, vadd4, swap and provswap again under CCV_RAU_DEMOTE=mlc
# (<k>_demote), as tools/check-sv-hosted.sh runs them, so demotion, restore
# and the A-45 pairing checker see real traffic, with OOE's idle-R rule on
# (CCV_OOE_CONFIG=idle_r_k=4, OI-328), so the K form and L are asserted
# there (+q53_idle_r=4 beside each dump; CCV_RCU_IDLE_R_K=4 in the model).
# Overlapping migrations (WI-36), under RAU's model (CCV_RAU_IMPL=model):
# stall_raum and stream_raum, the runs WI-36 found the model's two faults on.
# Since RAU's model took no victim with its exit's free pending (SWEEP-2),
# neither queues demotions or pairs a restore early any more, so each fault's
# control runs where the stub RAU's stimulus CCV_RAU_DEMOTE=at:<cycle>
# demotes every resident warp at once:
#   stream_at300    demotions queue one behind another, so a launch waits
#                   out the one before it to the edge after its row 16's
#                   valid; control dm-end-early (the model frees the engine
#                   a cycle early) must diverge
#   provswap_at1000 a restore paired before its first row arrives launches
#                   once the row is in the FIFO, not from the capture flops;
#                   control rs-head-now (the model launches from them) must
#                   diverge
#   stream_at300_po the same run, and stream_at140: a map landing in an
#   stream_at140    entry a launch freed is picked before older maps in
#                   higher entries once its command arrives (rcu_mig takes
#                   the lowest entry, OI-395); control pick-oldest (the
#                   model picks by age) must diverge in at least one (where
#                   a freed entry is taken depends on the tree: at 300 on
#                   OI's e794b01d4, at 140 on RI's)
# A kill mid-restore (RI-87 (b)): atomkill under RAU's model with DCU's
# injected error (CCV_DCU_UE_INJECT=1), whose machine check kills a warp
# while its restore runs, so rows decided in K and K+1 still write and the
# rest go dead and pop without a write (atomkill_kill; its dump must hold a
# dead row), and its twin under PCA's stub (atomkill_kill_ps). Both carry
# control kill-k-stop (the model stops its engines in K, not at K+1's
# edge), which must diverge in at least one: whichever PCA's kill finds
# rows decided in K and K+1 depends on PCA's restore timing (under PI's
# option A the model's finds none, the stub's does; before it, the
# reverse), so the pair keeps the control live across that change (PI-17).
# Under RAU's A' + B2d timing neither does, so atomkill_at280 places a
# demotion that does (WI-135); the two natural runs stay for the dead-row check.
# A kill's pairing credits (the dm1530 finding): the same kill with a
# demotion of the killed warp placed by CCV_RAU_DEMOTE. atomkill_at488 has
# the pair's map queued at the kill (dropped at K+1, mq_kd), atomkill_at490
# lands the map after it (dropped a cycle on, mq_ld): each drop is counted
# (mkc) and released a cycle later; control kd-early (the model owes them a
# cycle early, as it did) must diverge. atomkill_at516 has the pair picked
# before the kill, so it launches in K (dlp) and returns its credits as a
# launch; control kpick-drop (the kill drops the pick in K) must diverge.
# It runs under MIU's stub, where at:516 is tuned (514 before WI-135): the MIU model (the
# default since the makeMiu flip, MA-75) moves the UE and the kill, so the
# pair is no longer picked at K and the control went uncaught there.
# (CCV_RCU_BREAK: a break of the RCU model alone.)
# The model's idle-R check (CCV_RCU_IDLE_R_K, q53_dmgap and q53_rcr's model
# half): swap with every warp demoted at cycle 40 (CCV_RAU_DEMOTE=at:40),
# whose OOE runs no idle-R rule, has R hold R2 or RW 3 decisions running
# under PCA's stub, its model and its model with R5 (CCV_PCA_R5=1), so the
# check at K = 3 must fail there, run under all three (PI-17).
# Needs build/skel/ccv-skel (tools/check-skel.sh) and build/oracle/
# (tools/check-kernel.sh).
# Usage: test/rcu/run-lockstep.sh [KERNEL...]   (default: every oracle)
set -uo pipefail
cd "$(dirname "$0")/../.."
B=build/rcu-ls; D=$B/k; mkdir -p "$D"
SKEL=build/skel/ccv-skel
fail=0
say() { printf '  %-52s %s\n' "$1" "$2"; }
if [ ! -x "$SKEL" ] || [ ! -d build/oracle ]; then
  say "RCU block lock-step" "FAIL (needs $SKEL and build/oracle: check-skel, check-kernel)"; exit 1
fi
if [ $# -gt 0 ]; then ks=("$@"); else
  ks=(); for o in build/oracle/*/oracle.jsonl; do ks+=("$(basename "$(dirname "$o")")"); done
fi
# The model's ports, a kernel at a time on the jobs the gate gives.
printf '%s\n' "${ks[@]}" | xargs -P "${CCV_JOBS:-4}" -I{} sh -c \
  'env -u CCV_RCU_IMPL CCV_RCU_EVLOG="$3/$2.ev" "$1" --kernel "build/oracle/$2/oracle.jsonl" --port-dump "rcu=$3/$2.vcd" >"$3/$2.skel.log" 2>&1 ||
   echo "skel $2 failed" >"$3/$2.skel.fail"' _ "$SKEL" {} "$D"
# Migration runs (only for the default kernel set): the SV-hosted swap's.
mig=()
if [ $# -eq 0 ]; then
  for k in stall vadd4 swap provswap; do
    [ -f "build/oracle/$k/oracle.jsonl" ] || continue
    cfg=idle_r_k=4; rdy=1
    [ "$k" = provswap ] && cfg=$cfg,demote_mlc_miss=150,demote_fallback=150 rdy=0
    echo "+q53_idle_r=4" >"$D/${k}_demote.plus"
    if env -u CCV_RCU_IMPL CCV_RAU_READY=$rdy CCV_OOE_CONFIG=$cfg CCV_RCU_IDLE_R_K=4 CCV_RAU_DEMOTE=mlc CCV_RCU_EVLOG="$D/${k}_demote.ev" \
         "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --port-dump "rcu=$D/${k}_demote.vcd" >"$D/${k}_demote.skel.log" 2>&1; then
      mig+=("${k}_demote")
    else
      say "lockstep ${k}_demote" "FAIL (skeleton run; $D/${k}_demote.skel.log)"; fail=1
    fi
  done
fi
# Overlapping migrations (WI-36), and each control's dump. wait_aux is the
# wait kernel's nanowait/mwait aux (OI-386, TI-815), its control aux 0;
# wait_bm its branch_mask (OI-387), the control's 0.
# Each: the dump's
# name, its kernel, the control's break (none: no control), the run's own
# environment, comma-separated.
raum_ctl=(stall_raum:stall::CCV_RAU_IMPL=model stream_raum:stream::CCV_RAU_IMPL=model
  stream_at300:stream:dm-end-early:CCV_RAU_DEMOTE=at:300
  stream_at300_po:stream:pick-oldest:CCV_RAU_DEMOTE=at:300 stream_at140:stream:pick-oldest:CCV_RAU_DEMOTE=at:140
  provswap_at1000:provswap:rs-head-now:CCV_RAU_DEMOTE=at:1000
  atomkill_kill:atomkill:kill-k-stop:CCV_RAU_IMPL=model,CCV_DCU_UE_INJECT=1
  atomkill_kill_ps:atomkill:kill-k-stop:CCV_RAU_IMPL=model,CCV_DCU_UE_INJECT=1,CCV_PCA_IMPL=stub
  # kill-k-stop placed (WI-135, RI-135): RAU's A' + B2d timing moved the natural
  # kill off rows decided in K and K+1 in both runs above; a demotion at 280
  # puts them there under PCA's model (its stub's twin at 280 does not).
  # CCV_RAU_DEMOTE=at: counts from the first launch (cycle 1040 under RAU's
  # model; WI-138, re:PI-38), as the stub's does: these five were 1320, 1484,
  # 1528, 1530 and 1556 when the model counted from reset.
  atomkill_at280:atomkill:kill-k-stop:CCV_RAU_IMPL=model,CCV_DCU_UE_INJECT=1,CCV_RAU_DEMOTE=at:280
  # kpick-drop under MIU's model, the default since the makeMiu flip (SW-16,
  # RI-121): the kill lands at 1577 with a restore pair picked before it,
  # which launches in K; atomkill_at516 finds no pick there (442 and 514
  # before RAU's A' + B2d timing, WI-135).
  atomkill_at444:atomkill:kpick-drop:CCV_RAU_IMPL=model,CCV_DCU_UE_INJECT=1,CCV_RAU_DEMOTE=at:444
  atomkill_at488:atomkill:kd-early:CCV_RAU_IMPL=model,CCV_DCU_UE_INJECT=1,CCV_RAU_DEMOTE=at:488
  atomkill_at490:atomkill:kd-early:CCV_RAU_IMPL=model,CCV_DCU_UE_INJECT=1,CCV_RAU_DEMOTE=at:490
  atomkill_at516:atomkill:kpick-drop:CCV_RAU_IMPL=model,CCV_DCU_UE_INJECT=1,CCV_MIU_IMPL=stub,CCV_RAU_DEMOTE=at:516

  wait_aux:wait:wait-aux-zero: wait_bm:wait:wait-bm-zero:)
if [ $# -eq 0 ]; then
  for nc in "${raum_ctl[@]}"; do
    n=${nc%%:*}; r=${nc#*:}; k=${r%%:*}; r=${r#*:}; c=${r%%:*}; e=${r#*:}
    [ -f "build/oracle/$k/oracle.jsonl" ] || { say "lockstep $n" "FAIL (no oracle)"; fail=1; continue; }
    IFS=, read -r -a ev <<<"$e"
    vs=("$n"); [ -n "$c" ] && vs+=("${n}_ctl")
    for v in "${vs[@]}"; do
      brk=""; [ "$v" = "${n}_ctl" ] && brk=$c
      if env -u CCV_RCU_IMPL "${ev[@]}" CCV_RCU_BREAK=$brk CCV_RCU_EVLOG="$D/$v.ev" \
           "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --port-dump "rcu=$D/$v.vcd" >"$D/$v.skel.log" 2>&1; then
        [ "$v" = "$n" ] && mig+=("$n")
      else
        say "lockstep $v" "FAIL (skeleton run; $D/$v.skel.log)"; fail=1
      fi
    done
  done
fi
ks+=("${mig[@]}")
dumps=()
for k in "${ks[@]}"; do
  if [ -f "$D/$k.skel.fail" ] || [ ! -s "$D/$k.vcd" ]; then
    say "lockstep $k" "FAIL (skeleton run; $D/$k.skel.log)"; fail=1; rm -f "$D/$k.skel.fail"
  else
    dumps+=("$D/$k.vcd")
  fi
done
python3 test/rcu/lockstep.py --build "$B" --triage "${dumps[@]}" >"$B/lockstep.log" 2>&1
for d in "${dumps[@]}"; do
  k=$(basename "$d" .vcd)
  r=$(grep -m1 "^$d: " "$B/lockstep.log" | sed "s|^$d: ||")
  case "$r" in
    IDENTICAL*) say "lockstep $k" "PASS (${r#IDENTICAL, })" ;;
    *) say "lockstep $k" "FAIL (${r:-no result}; $B/lockstep.log)"; fail=1 ;;
  esac
done
[ -s "$D/vadd.vcd" ] ||
  env -u CCV_RCU_IMPL CCV_RCU_EVLOG="$D/vadd.ev" "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --port-dump "rcu=$D/vadd.vcd" >"$D/vadd.skel.log" 2>&1
# The kill mid-restore must pop a dead row (the checker's count) in at
# least one of the pair: which run's kill finds restore rows still queued
# depends on PCA's restore timing, as for the control above (under RAU's
# wake lead, WI-69, the model's pairs before its rows and finds none; the
# stub's still finds them).
if [ $# -eq 0 ] && ! grep -qE "^$D/atomkill_kill(_ps)?.vcd \(q53\): rcr .* [1-9][0-9]* dead" "$B/lockstep.log"; then
  say "lockstep atomkill_kill: a dead row popped" "FAIL (none in atomkill_kill or atomkill_kill_ps; $B/lockstep.log)"; fail=1
fi
# A control carried by several runs is caught if any of them diverges,
# on its ports (DIVERGES) or its events (EVENTS DIVERGE; PI-22).
declare -A cgot=() cwhy=()
for nc in "${raum_ctl[@]}"; do
  [ $# -eq 0 ] || break
  n=${nc%%:*}; r=${nc#*:}; r=${r#*:}; c=${r%%:*}; [ -n "$c" ] || continue; d="$D/${n}_ctl.vcd"
  : "${cgot[$c]:=0}"
  if [ ! -s "$d" ]; then
    cwhy[$c]+=" no dump $d;"
  elif python3 test/rcu/lockstep.py --build "$B" "$d" >"$B/control.$c.$n.log" 2>&1; then
    cwhy[$c]+=" $B/control.$c.$n.log;"
  elif grep -qE "(DIVERGES|EVENTS DIVERGE) at cycle" "$B/control.$c.$n.log"; then
    cgot[$c]=1
  else
    cwhy[$c]+=" no divergence $B/control.$c.$n.log;"
  fi
done
for c in "${!cgot[@]}"; do
  if [ "${cgot[$c]}" = 1 ]; then say "lockstep control $c" "caught"
  else say "lockstep control $c" "NOT CAUGHT (${cwhy[$c]% ;})"; fail=1; fi
done
for c in init opnd ev gate row lead arrival pair rzero pzero rdup iso dm dmgap rcr dead; do
  d="$D/vadd.vcd"
  case $c in dm|dmgap|rcr|dead) d="$D/swap_demote.vcd"; [ $# -eq 0 ] || continue ;; esac
  if python3 test/rcu/lockstep.py --build "$B" --control "$c" "$d" >"$B/control.$c.log" 2>&1; then
    say "lockstep control $c" "caught"
  else
    say "lockstep control $c" "NOT CAUGHT ($B/control.$c.log)"; fail=1
  fi
done
# The model's idle-R check on swap, every warp demoted at cycle 40, at K = 3
# (PI-17): R holds R2 or RW 3 decisions running there under PCA's stub, its
# model and its model with R5 (CCV_PCA_R5=1, no row-0 read in a restore's
# landing cycle). R5 leaves no run of 4 on any kernel at any one demotion
# cycle (20 to 600), so K = 4 cannot bite under it; the check is the same at
# any K. The run must fail, naming it, under all three.
if [ $# -eq 0 ]; then
  for pc in stub model model_r5; do
    pi=${pc%_r5}; r5=0; [ "$pc" = model_r5 ] && r5=1
    env -u CCV_RCU_IMPL CCV_PCA_IMPL=$pi CCV_PCA_R5=$r5 CCV_RAU_DEMOTE=at:40 CCV_RCU_IDLE_R_K=3 "$SKEL" \
      --kernel build/oracle/swap/oracle.jsonl >"$D/swap_idler_$pc.skel.log" 2>&1
    if grep -qE "q53_(dmgap|rcr): R held" "$D/swap_idler_$pc.skel.log"; then
      say "model idle-R check at K = 3, swap demoted at 40, PCA $pc" "caught"
    else
      say "model idle-R check at K = 3, swap demoted at 40, PCA $pc" "NOT CAUGHT ($D/swap_idler_$pc.skel.log)"; fail=1
    fi
  done
fi
# OOE's idle-R rule on (OI-328, idle_r_k=4) in the migration runs: the model
# must never see R held K decisions running there (its q53_dmgap and q53_rcr
# half; the RTL's half asserts under each dump's +q53_idle_r=4).
for k in stall vadd4 swap provswap; do
  [ $# -eq 0 ] && [ -f "$D/${k}_demote.skel.log" ] || continue
  if grep -qE "q53_(dmgap|rcr): R held" "$D/${k}_demote.skel.log"; then
    say "model idle-R check at K = 4, ${k}_demote" "FAIL ($D/${k}_demote.skel.log)"; fail=1
  fi
done
# A restore row PCA sent with an uncorrectable error (RI-87): PCA's model
# marks it (Kernel::Parked::ue_rows, PI's 7d7086cc), and the model's round
# trip skips it. stream under PCA's model, one ue injected in the first
# park's row 6: the round trip holds every other row and none fails;
# control ue-noskip (the row held anyway) must fail it. The park is pinned
# with the stub RAU's stimulus CCV_RAU_DEMOTE=at:300, as stream_at300's is:
# under RAU's own policy whether stream parks at all moves with OOE's timing
# (OI-395: no demotion, so no round trip and the control unseen).
if [ $# -eq 0 ]; then
  for b in "" ue-noskip; do
    rm -f "$D/ue$b.json"
    env -u CCV_RCU_IMPL -u CCV_RAU_IMPL CCV_RAU_DEMOTE=at:300 CCV_PCA_IMPL=model CCV_PCA_ECC_INJECT=0:6:130:131 CCV_RCU_BREAK=$b \
      CCV_RCU_STATS="$D/ue$b.json" "$SKEL" --kernel build/oracle/stream/oracle.jsonl >"$D/ue$b.skel.log" 2>&1
  done
  n=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["counters"]["rt_ue_rows"])' "$D/ue.json" 2>/dev/null)
  if [ "${n:-0}" -ge 1 ] && ! grep -q "(round trip)" "$D/ue.skel.log"; then
    say "round trip skips a ue row (RI-87), stream" "PASS ($n ue row)"
  else
    say "round trip skips a ue row (RI-87), stream" "FAIL (ue rows ${n:-none}; $D/ue.skel.log)"; fail=1
  fi
  if grep -q "(round trip)" "$D/ueue-noskip.skel.log"; then
    say "lockstep control ue-noskip" "caught"
  else
    say "lockstep control ue-noskip" "NOT CAUGHT ($D/ueue-noskip.skel.log)"; fail=1
  fi
fi
exit $fail
