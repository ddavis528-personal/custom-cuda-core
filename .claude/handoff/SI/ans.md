# SI: S16 syu_ans (SI-13, SI-14)

State: rtl/syu/syu_ans.sv (moved from sim/syu/rtl-wip/), built per SA's
ruling on SI-14 (SYU tab rev 118, "SI-14's amendments"), a check-cg and
check-ngd unit in test/syu/cg-units.json, budgets rtl/syu/syu_ans.ngd.json
(18 inputs at arrival 3, each measured <= 20.7 of the 22 SA allows), six
credit waivers in rtl/cg-waivers.json (module syu_ans). No feedback.json:
lint (L23) finds no loop to declare. Bench test/syu/ans_tb.cpp +
syu_ans_tb.sv (32 syu_ctx slices + ans), run by test/syu/run-rtl.sh after
syu_ctx: 67 --trace-ends traces, 2083 cycles, 66656 checks, 0 mismatches,
0 coverage missed; control `hold` must fail; mutants ANS_SELSWAP
ANS_FETSLICE ANS_CX0LATE ANS_KILLKEEP ANS_KILLPOP ANS_ACKSTAYS ANS_NOLAG
all caught.

Structure (rev 118):
- Ends: ccv_common_cr_cnt each (LATE_COUNT 1, thresholds 1/2/3); go =
  want & ok_q & ~stall into ans's valid flop vld (and kept copy vld_k for
  the ports), which spends the counter; ok_q is ans's own, from the
  thresholds, credit and spend (can = ok_q[2:0]).
- Payload registers on the valid flops: fet's own gate (37 flops, 78%);
  ooe's and rau's (5 each) share cru's gate with hold terms (47 flops,
  83%) -- separate 5-flop registers were CG-4, a shared ooe/rau gate CG-3
  (36%).
- cru FIFO: 9 slots, age matrix ao_q in AND-OR form; the data goes into the
  two lowest free slots every cycle; the pop's slot one-hot (ph_q).
- The kill's voids: a carry-save count into nk_q (the sum form mapped to
  a 16-NGD ripple), into cfree a cycle late (SI-14 (3); model kvoid_last_,
  control syu-no-void-lag, bin syu_kill_void_lag).
- cfree/cxok: eight sums from the flops (cfree_q + nk_q + j - 4) picked by
  a chain of 2:1 stages, one per term in arrival order (frsv, credit,
  xdec, mres, gcx, push0, push). The reservation count moved to the bench
  (ans needs only its changes).
- kq_q enters the kill logic last (qk, mv, xdec): its fanout was 358.

Measured (scratchpad/ans/measure.sh; cg.log, ngd.log):
- check-cg: 564 flops, 512 in 4 gates; allowance 11 of 11.3 (reset, kq,
  pl, vld 4, vld_k 4); credit waivers: ok_q 4, cfree_q 6, cfree_k 6,
  cxok_q 1, u_cnt.count_q 3x4, u_cnt.thr_q 3x4 (41 flops, SYU's 2%).
- check-ngd: flop-flop 23.0 (20.2 without the fanout term); inputs
  within; NGD-7 none.
- Scratch tools: scratchpad/tools/blifpath.py, groups.py (paths on the
  kept map_r.blif; CCV_KEEP_UNIT_BUILD=1).
