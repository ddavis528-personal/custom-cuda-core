# syu_front (S17), as built by SI

Spec: SYU tab rev 120, S17, condensed in SI/s17.md (the live doc wins).
Commit cfedcb5cf on si-p6 (scratch worktree p2). SI-17 asks SA to rule on its choices.

## Structure (rtl/syu/syu_front.sv, all at stage tag cb01h)
- Landing flops vb/vo (ungated, keep copies); queues 4 + 4 entries written at the
  lowest free entry on every landing (whether or not D takes it); valid bits bv/ov,
  kill bits kq, qne_k in one gate (qv_en) under a CG-3 waiver (5%).
- Age matrix ag_q (NE=8, 28 pairs, pix(a,b) set when a is older) plus yq, the
  youngest entry one-hot; gate opens only when the order changes.
- D: sd (data select without the port's void), tkr/tko flat, the cru test
  (cfree - frsv >= 1), check hold (chk, M look-ahead), drop read mux-first.
  qhw_n (bar's array address) formed beside the take.
- fx (fxd_en / fxc_en), kfx flop, hold and hold_d (a held copy for the data muxes).
- O1 / O2, O2's _i copies for internal readers; slot table 8 x (sv, sb, sc, sm),
  rows written AND-OR (synthesis keeps sl_en); op 0 to an empty slot skipped.
- kmask_q/kmask_k keep pair; kmn AND-OR.
- Credits: brel_q/orel_q flop the cycle's takes and voids, rel_n to cr_dst a cycle
  late (land_rel 0). The model's adapter (syu_block.cpp) releases a cycle late too.

## Numbers
check-ngd: flop-flop 22.3, in-flop 23.4 (inputs at 0 for the channels, 3.0 for kill and
bar/ans/ctx's), credit outputs required 20 (pending SA). 1523 flops, ~10k cells.
check-cg: pass; 18 of 30.5 allowance; one CG-3 waiver (bv_q, qv_en_cb01h, floors 3/3).
Bench: 52 traces, 1706 cycles, 19684 checks exact; 6 mutants caught.

## Tools
scratchpad/tools/ngdcrit.py <repo> build/ngd/u_syu_front/map.blif [N] [START]: critical
paths by endpoint (after CCV_KEEP_UNIT_BUILD=1 check-ngd). ngdpath.py is cruder.
Logs: scratchpad/p7run (cg*.log, ngd*.log, rtl2.log, tests2.log, s1-*).
- P9: output frc_o_cb01h, a (* keep *) frc_k flop in frd's gate (fr's
  kind 0, 3 or 7, held under rhold_d); assertion syu_front_frc (with
  frv_q). Pre-edit copy scratchpad/front.pre-frc.sv.

## P11 and the p split
- P11: opd_q (queue gate group), tko/rf take a deferred op first unless X
  holds; mutant FRONT_NOAGE; assertions syu_front_p11_first, p11_valid.
- p split (SA-30 withdrawn if it fits; it does): pl at landing (four 8-lane
  counts of issue & guard), pq per entry (16 flops), sp through the take's
  select into frp (16), R adds into fxp_q (6, held with fx), output fxp_o to
  cnt. Measured in p3: landing 17.3, fr 21.3, R 17.9. Mutant FRONT_PGRP
  (top group not counted); the bench checks fxp_o = pop(issue & guard).
