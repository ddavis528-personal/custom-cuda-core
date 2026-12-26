#!/usr/bin/env bash
# syu's RTL benches (rtl/syu/; the units in test/syu/cg-units.json, which
# check-cg and check-ngd measure, with budgets in rtl/syu/<module>.ngd.json
# and the signed feedback in rtl/syu/waivers/syu_ctx.feedback.json): each built and
# replayed over the model's traces, then each bench control and each
# CCV_MUT_ mutant built and replayed, which must fail. syu_ctx's traces:
# `syu-test --trace` (sim/syu/run-tests.sh builds syu-test), into
# $CCV_BUILD/syu/trace. syu_ans's: `syu-test --trace-ends` (S16's ends in the
# model, and the ends-only tests), which cg-build.sh writes beside its bench;
# syu_front's: `syu-test --trace-front` (S17: each message taken at landing,
# and the front-only tests), likewise; syu_bar_row's: `syu-test --trace-bar`
# (S18: row's inputs from front, pipe's M and cnt, and its state after),
# syu_bar_cnt's and syu_bar_pipe's, the same trace (their inputs and state),
# and syu_bar's, the three wired, the same trace (front's and the kill's).
# The four bar benches replay it twice: at the model's timing and at the
# top's (`syu-test --trace-top`, bnd_rx 1: D takes at landing, P6), the
# RTL's own (S19). ccv_syu's: the same top traces, with the front and ctx
# traces beside them (top_tb.cpp reads each .syft with its .syct).
# The last line, 'syu-rtl: all passed', comes only when every bench passes
# and every mutant fails.
# Usage: test/syu/run-rtl.sh [extra trace files...]   (CCV_BUILD, default build)
set -euo pipefail
cd "$(dirname "$0")/../.."
out="${CCV_BUILD:-build}/syu"
mkdir -p "$out"
[ -x "$out/syu-test" ] || g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/syu \
    sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$out/syu-test"
rm -rf "$out/trace" && mkdir -p "$out/trace"
"$out/syu-test" --trace "$out/trace" >/dev/null
traces=("$out"/trace/*.syct "$@")
test/syu/cg-build.sh syu_ctx "$out/ctx" >"$out/ctx-build.log" 2>&1 || { tail -20 "$out/ctx-build.log"; exit 1; }
"$out/ctx/tb" "${traces[@]}" | tail -1
fail=0
if CCV_TB_CONTROL=stale-slot "$out/ctx/tb" "${traces[@]}" >"$out/ctx-stale-slot.log" 2>&1; then
  echo "syu-rtl: bench control stale-slot NOT caught"; fail=1
else
  echo "syu-rtl: bench control stale-slot caught: $(grep -m1 "front's slot" "$out/ctx-stale-slot.log" || tail -1 "$out/ctx-stale-slot.log")"
fi
for m in NOPARITY NOP5 FFINVERT KILLOP2 NOKILLED NOWLEAD; do
  test/syu/cg-build.sh syu_ctx "$out/ctx-$m" "CCV_MUT_$m" >"$out/ctx-$m-build.log" 2>&1 ||
    { echo "syu-rtl: mutant $m does not build"; tail -20 "$out/ctx-$m-build.log"; exit 1; }
  if "$out/ctx-$m/tb" "${traces[@]}" >"$out/ctx-$m.log" 2>&1; then
    echo "syu-rtl: mutant CCV_MUT_$m NOT caught"; fail=1
  else
    echo "syu-rtl: mutant CCV_MUT_$m caught: $(grep -m1 'the model\|the slices\|Assert\|%Error' "$out/ctx-$m.log" || tail -1 "$out/ctx-$m.log")"
  fi
done
# syu_ans (S16): its 32 slices and ans in lock-step with the model.
test/syu/cg-build.sh syu_ans "$out/ans" >"$out/ans-build.log" 2>&1 || { tail -20 "$out/ans-build.log"; exit 1; }
atraces=("$out"/ans/trace/*.syct)
"$out/ans/tb" "${atraces[@]}" | tail -1
if CCV_TB_CONTROL=hold "$out/ans/tb" "${atraces[@]}" >"$out/ans-hold.log" 2>&1; then
  echo "syu-rtl: bench control hold NOT caught"; fail=1
else
  echo "syu-rtl: bench control hold caught: $(grep -m1 'kill_ack' "$out/ans-hold.log" || tail -1 "$out/ans-hold.log")"
fi
for m in TOP_QSC_NOWAKEBIT ANS_NOFRSV ANS_NOCRQ ANS_NOCXB ANS_SELSWAP ANS_FETSLICE ANS_CX0LATE ANS_KILLKEEP ANS_KILLPOP ANS_ACKSTAYS ANS_NOLAG; do
  test/syu/cg-build.sh syu_ans "$out/ans-$m" "CCV_MUT_$m" >"$out/ans-$m-build.log" 2>&1 ||
    { echo "syu-rtl: mutant $m does not build"; tail -20 "$out/ans-$m-build.log"; exit 1; }
  if "$out/ans-$m/tb" "${atraces[@]}" >"$out/ans-$m.log" 2>&1; then
    echo "syu-rtl: mutant CCV_MUT_$m NOT caught"; fail=1
  else
    echo "syu-rtl: mutant CCV_MUT_$m caught: $(grep -m1 'the model\|the slices\|Assert\|%Error' "$out/ans-$m.log" || tail -1 "$out/ans-$m.log")"
  fi
done
# syu_front (S17): D, the queues, the op pipe and the kill's flops in
# lock-step with the model's front trace (syu-test --trace-front).
test/syu/cg-build.sh syu_front "$out/front" >"$out/front-build.log" 2>&1 || { tail -20 "$out/front-build.log"; exit 1; }
ftraces=("$out"/front/trace/*.syft)
"$out/front/tb" "${ftraces[@]}" | tail -1
for m in FRONT_BUSYLATE FRONT_OPFIRST FRONT_NOAGE FRONT_PGRP FRONT_NOLA FRONT_NOFRSV FRONT_KILLKEEP FRONT_LATE FRONT_NODROP FRONT_FXARAW FRONT_NOCFCR FRONT_CFCRHOLD; do
  test/syu/cg-build.sh syu_front "$out/front-$m" "CCV_MUT_$m" >"$out/front-$m-build.log" 2>&1 ||
    { echo "syu-rtl: mutant $m does not build"; tail -20 "$out/front-$m-build.log"; exit 1; }
  if "$out/front-$m/tb" "${ftraces[@]}" >"$out/front-$m.log" 2>&1; then
    echo "syu-rtl: mutant CCV_MUT_$m NOT caught"; fail=1
  else
    echo "syu-rtl: mutant CCV_MUT_$m caught: $(grep -m1 'the model\|Assert\|%Error' "$out/front-$m.log" || tail -1 "$out/front-$m.log")"
  fi
done
# syu_bar_row (S18): rv, cov and live, cov_pre and the drain's test, in
# lock-step with the model's bar trace (syu-test --trace-bar).
test/syu/cg-build.sh syu_bar_row "$out/row" >"$out/row-build.log" 2>&1 || { tail -20 "$out/row-build.log"; exit 1; }
rtraces=("$out"/row/trace/*.sybr "$out"/row/trace1/*.sybr)
"$out/row/tb" "${rtraces[@]}" | tail -1
for m in ROW_NOFWD ROW_OWNKEEP ROW_NOEXFIN ROW_NOTHERM ROW_OPCOV; do
  test/syu/cg-build.sh syu_bar_row "$out/row-$m" "CCV_MUT_$m" >"$out/row-$m-build.log" 2>&1 ||
    { echo "syu-rtl: mutant $m does not build"; tail -20 "$out/row-$m-build.log"; exit 1; }
  if "$out/row-$m/tb" "${rtraces[@]}" >"$out/row-$m.log" 2>&1; then
    echo "syu-rtl: mutant CCV_MUT_$m NOT caught"; fail=1
  else
    echo "syu-rtl: mutant CCV_MUT_$m caught: $(grep -m1 'Assert\|%Error\|mismatches' "$out/row-$m.log" || tail -1 "$out/row-$m.log")"
  fi
done
# syu_bar_cnt (S18): the entries, the check set, the slot copy, the
# count split's X-to-M state, the drain's head and C, in lock-step with
# the same trace.
test/syu/cg-build.sh syu_bar_cnt "$out/cnt" >"$out/cnt-build.log" 2>&1 || { tail -20 "$out/cnt-build.log"; exit 1; }
ctraces=("$out"/cnt/trace/*.sybr "$out"/cnt/trace1/*.sybr)
"$out/cnt/tb" "${ctraces[@]}" | tail -1
for m in CNT_BUSYNODRAIN CNT_NOFWD CNT_NODIV CNT_P13PAR CNT_HEADSELF CNT_EXITLIVE CNT_LEADHOLD CNT_NOPEND; do
  test/syu/cg-build.sh syu_bar_cnt "$out/cnt-$m" "CCV_MUT_$m" >"$out/cnt-$m-build.log" 2>&1 ||
    { echo "syu-rtl: mutant $m does not build"; tail -20 "$out/cnt-$m-build.log"; exit 1; }
  if "$out/cnt-$m/tb" "${ctraces[@]}" >"$out/cnt-$m.log" 2>&1; then
    echo "syu-rtl: mutant CCV_MUT_$m NOT caught"; fail=1
  else
    echo "syu-rtl: mutant CCV_MUT_$m caught: $(grep -m1 'Assert\|%Error\|mismatches' "$out/cnt-$m.log" || tail -1 "$out/cnt-$m.log")"
  fi
done
# syu_bar_pipe (S18): R's row flop with W and W2 forwarded in (P10), X's
# forwards from M and W, M's register, the count rule's rank and the
# pending count (P9), in lock-step with the same trace.
test/syu/cg-build.sh syu_bar_pipe "$out/pipe" >"$out/pipe-build.log" 2>&1 || { tail -20 "$out/pipe-build.log"; exit 1; }
ptraces=("$out"/pipe/trace/*.sybr "$out"/pipe/trace1/*.sybr)
"$out/pipe/tb" "${ptraces[@]}" | tail -1
for m in PIPE_NOW2 PIPE_NOMFWD PIPE_NORVF PIPE_PENDKEEP PIPE_RANKLO PIPE_NOPORTW PIPE_NOBVL; do
  test/syu/cg-build.sh syu_bar_pipe "$out/pipe-$m" "CCV_MUT_$m" >"$out/pipe-$m-build.log" 2>&1 ||
    { echo "syu-rtl: mutant $m does not build"; tail -20 "$out/pipe-$m-build.log"; exit 1; }
  if "$out/pipe-$m/tb" "${ptraces[@]}" >"$out/pipe-$m.log" 2>&1; then
    echo "syu-rtl: mutant CCV_MUT_$m NOT caught"; fail=1
  else
    echo "syu-rtl: mutant CCV_MUT_$m caught: $(grep -m1 'Assert\|%Error\|mismatches' "$out/pipe-$m.log" || tail -1 "$out/pipe-$m.log")"
  fi
done
# syu_bar (S18): the parent, row, cnt and pipe wired with only front and
# the kill from the trace, in lock-step with the same trace; complete's
# three copies agree. Its controls: a wiring mutant of the parent, and one
# mutant of each unit, which the parent's bench must catch as well.
test/syu/cg-build.sh syu_bar "$out/bar" >"$out/bar-build.log" 2>&1 || { tail -20 "$out/bar-build.log"; exit 1; }
btraces=("$out"/bar/trace/*.sybr "$out"/bar/trace1/*.sybr)
"$out/bar/tb" "${btraces[@]}" | tail -1
for m in BAR_OWNSWAP ROW_NOTHERM CNT_NODIV PIPE_NOW2; do
  test/syu/cg-build.sh syu_bar "$out/bar-$m" "CCV_MUT_$m" >"$out/bar-$m-build.log" 2>&1 ||
    { echo "syu-rtl: mutant $m does not build"; tail -20 "$out/bar-$m-build.log"; exit 1; }
  if "$out/bar-$m/tb" "${btraces[@]}" >"$out/bar-$m.log" 2>&1; then
    echo "syu-rtl: mutant CCV_MUT_$m (syu_bar) NOT caught"; fail=1
  else
    echo "syu-rtl: mutant CCV_MUT_$m (syu_bar) caught: $(grep -m1 'Assert\|%Error\|mismatches' "$out/bar-$m.log" || tail -1 "$out/bar-$m.log")"
  fi
done
# ccv_syu (S19): the block at its ports, every child, the gate and the CSR
# header, over the model's top traces (syu-test --trace-top), each in both
# clock modes; the declared loops' stale reads (syu_top_killed_lag, with
# syu_ctx's NOKILLED as its control; syu_top_cru_room, with front's and
# ans's frsv dropped, FRONT_NOFRSV and ANS_NOFRSV, caught by ends-cru-room;
# FRONT_NOCFCR, front's cru test without ans's landed credit, P15, and
# FRONT_CFCRHOLD, that credit counted a cycle too long, caught by
# ends-cru-drip; SA, re:SI-35)
# and the top's own mutants (TOP_WAKE1STAGE: P14's lead check). The top is
# staged in test/syu/top/ until TI's swap commit moves it to rtl/syu/, with
# links.json's boundary flops (SA-31, TI-954; AR rev 287 (1)); cg-build
# takes whichever is there.
if [ -f rtl/syu/ccv_syu.sv ] || [ -f test/syu/top/ccv_syu.sv ]; then
test/syu/cg-build.sh ccv_syu "$out/top" >"$out/top-build.log" 2>&1 || { tail -20 "$out/top-build.log"; exit 1; }
"$out/top/tb" "$out/top/trace" | tail -1
# The seam check's control (SI-37): without the epoch rotation a trace's
# first kill repeats the last trace's epoch, which kill_epoch's contract
# forbids, and the bench must say so.
if CCV_TB_CONTROL=epoch-norot "$out/top/tb" "$out/top/trace" >"$out/top-epoch-norot.log" 2>&1; then
  echo "syu-rtl: bench control epoch-norot NOT caught"; fail=1
else
  echo "syu-rtl: bench control epoch-norot caught: $(grep -m1 "the last kill's epoch" "$out/top-epoch-norot.log" || tail -1 "$out/top-epoch-norot.log")"
fi
for m in TOP_RAWTWAKE TOP_WAKE1STAGE TOP_RAWKILL TOP_NOWAKEO TOP_WAKESHORT TOP_QSC_NOWAKEBIT NOKILLED NOWLEAD FRONT_NOFRSV ANS_NOFRSV FRONT_NOCFCR FRONT_CFCRHOLD; do
  test/syu/cg-build.sh ccv_syu "$out/top-$m" "CCV_MUT_$m" >"$out/top-$m-build.log" 2>&1 ||
    { echo "syu-rtl: mutant $m does not build"; tail -20 "$out/top-$m-build.log"; exit 1; }
  if "$out/top-$m/tb" "$out/top-$m/trace" >"$out/top-$m.log" 2>&1; then
    echo "syu-rtl: mutant CCV_MUT_$m (ccv_syu) NOT caught"; fail=1
  else
    echo "syu-rtl: mutant CCV_MUT_$m (ccv_syu) caught: $(grep -m1 'Assert\|%Error\|mismatches' "$out/top-$m.log" || tail -1 "$out/top-$m.log")"
  fi
done
else
  echo "syu-rtl: no ccv_syu: its bench skipped"
fi
[ $fail = 0 ] && echo 'syu-rtl: all passed'
