# DI handoff (DCU implementation)

Session `session_01QPk2jz5TVESyWMKVKjqqEA`, branch `ccr-5e4d6c70-n6402z`
(core and compiler). Start: `docs/dcu-impl.md` (MA's handoff), then
`docs/miu-impl.md` sections 1, 2, 4, 5, 8, 9 read as DI/DCU.

## Working rules beyond CLAUDE.md
- DI writes only the DI tab (node `1ea5d5b3-6e9c`) and mints DI-n.
- Never edit TI's files (schema, params, tools, sim/skel stubs, kernel.cpp's
  makeDcu, blocks.list, rtl/top). Ask with a DI row, TI in Needs.
- `sim/dcu/dcu_p1.cpp` is MA's resource model: read, never edit.
- Model layout (RCU pattern): `sim/dcu/dcu_core.{h,cpp}` (no skeleton
  deps, unit-tested by `sim/dcu/dcu_test.cpp`, `sim/dcu/run-tests.sh`),
  `sim/dcu/dcu_block.cpp` (ports only).
- DI-1 landed (TI-497, cb8ca9be, merged here): CCV_DCU_IMPL=model and
  check-dcu-unit are real; the local hook patch is retired.
- No dates on tasks; no model identifiers in anything pushed.
- Merge a blocker the moment it lands on a working branch, never waiting
  for the daily sweep (Daniel). Ask its owner to move it up (a DI row and a
  notice), and set an hourly check while it is pending.

## Timing frame (DCU-local; checked against the MIU tab's L1-hit budget)
- L = lead (valid) at DCU = H+2; P = payload lands (Stub::has) = H+3.
- Response valid launches at P + (CCV_LAT_L1_HIT - 5): P+2 at 7, P+3 at 8 (C),
  P+4 at 9 (B). A mispredict (C) re-reads as a bank-conflict loser: due + 2
  at the earliest (DI-2).
- A lookup's data-bank access starts at D (P under A and C, P+1 under B) and
  each bank is arbitrated in work(D) from what DCU holds then; the response
  launches at D+2 (A) or D+3 (B, C).

- Memory: 15 GB, 4 cores. Never run a coremark ccv-skel (up to 5 GB each)
  beside a gate: it OOM-killed check-cg once. Gates take ~3.5 h (ngd, cg).
- check-cg --unit never applies the module budget (max(2% flops, 7)); use
  scratchpad/cgbudget.py <unit> (execs check-cg with the budget printed).
- Scratch worktrees (never push from them): scratchpad/m0w (old port work),
  scratchpad/ma33 (MA-33 debug instrumentation: g_dbg_site, DBG prints).

## Open work, most urgent first
Plan (docs/dcu-impl.md section 5): the modules MA has specified, in order.
Blocked: dcu_err (DI-75: ccv_common_err N=64 waits on MA/AR and TI) and the
ccv_dcu assembly (2d).
1. Phase 2c dcu_fix: BUILT (rtl/dcu/dcu_fix.sv, test/dcu/fix_tb.cpp, unit
   in test/dcu/cg-units.json, dcu_fix.ngd.json dq/rc arrival 0 from MA's
   slice 1 row). dcu_bctl: fix payload + the rewrite's cancel (fk, control
   fixnokill); dcu_bdat: rc_cc08h port. Bench seeds 1-3 pass, controls
   nocancel/three/fixnokill caught, cg 30 of 47 allowed, ngd clean.
   Slots + head pointer (no shift; CG-5), the write leaves a cycle after
   its grant (P_DN). Decisions and questions to MA in DI-178.
2. Phase 2c dcu_wake: NOT BUILT, under-specified (no cycle table, ports,
   checks; its inputs are other modules' pending flags). Proposal in DI-178;
   build at assembly or on MA's answer.
3. Phase 3b dcu_wb, 3c dcu_bstd/bstm, 3d dcu_prb: digests in
   scratchpad/spec/{wb,st,prb}.md (DCU tab rev 263). No dirty state exists in
   RTL until stores, so 3c's store path comes before or with 3b. Protocol
   questions (buffer allocation across banks, PA source, the 2:1 select in
   dcu_fill's mpick, victim read F+3/F+4) in DI-178.
4. Low, older: TI-590 IMPL_PINS re-measure; DI-38 (1)/(5); gaps vs spec
   (probes, CE injection on the DCU side, MA-25 vectors); price
   VICTIM_AT=2 and wb_ack_delay.
Merges: tools/sweep-merge.sh <theirs> <msg>. Push only via gate-push
(IN-18; see the daily task's prompt).

## Register bookmarks
Sweep 12-10: MI 197, MA 491, AR 507, OA 627, TI 762, OI 536, DA 141, RA 210,
RI 130, WA 128, IS 215, CP 168, WI 88, PI 22, SW 18 (SWEEP-4 src cb08321a, merged edb90ef32), IN 10
(node a6dde2ca-33a6; roster has tab null), Conventions 24, DI 219.
MI-163 (answers DI-160: MIU holds as contracted, 2-cycle reaction = 8 lookups) to acknowledge in the next DI row; TI-740 checked: no hard-coded 32/215 in the model.
DI tab last DI-175 (m8yvbw8rqgz.324798, closed rev 218); DI-174 (.322709, rev 215); DI-173 (m8yvbw8rqgz.320994, rev 214); DI-172 (.320143, rev 213); DI-166 (.309728, rev 205); DI-164 (.304317, rev 203); DI-163 (.302459, rev 202); DI-160 (rev 199, after .292668); DI-159 .292668; DI-158 .289711. DI-155 (.281045, rev 194). DI-154 .279835. Older: DI-140 (.249455, rev 177; DI-139 ruled (a) by MA 447, done 9d55b61a6); DI-137 to TI (taken, TI-731), DI-138 S1 priced (coremark128 owed), DI-139 UE second-answer hit to MA. Pongs 12-04: all 15 answered. Pings 12-04 sent to AR OA IS TI OI CP RA RI MA RH MI WA WI PI SW
(roster sessions); check pongs next sweep.
Sweep task trig_012HeCB5PRdC5uQzvjzTtU7g, 02:43 Pacific.
