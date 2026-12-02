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
0000000. TI-714 (DA decision): one sweep integrator, SW. From SW's first
   SWEEP-n row: DI runs no repo sweep of its own (disable the daily sweep
   task trig_012HeCB5PRdC5uQzvjzTtU7g then, keep the register read), merges
   the source the SWEEP-n names, and gate-push refuses a push lacking one of
   the last 2 release sources. Nothing changes until SWEEP-1.
00000. PUSHED 7f5083dd5 (SCOPED PASS 11/29; park model N=1 era), before that ce4cc0b03: di-evr (DI-106 EvictR held,
   DI-108 model side, DI-37 CHECK corrected to 16 per MA rev 403-404,
   CCV_DCU_STATS bins/peaks). Open:
   - MA-66: DI-112 (.200676, rev 150) measured park N=1/2/4 + level W=16
     on coremark128 pair (scratchpad/cm-park.sh in base2): park peak = N
     always, bank holds 12465/6941/4293/2272, waits>=W 2831 unchanged (MIU
     doesn't yield yet), no perf change. Model 89894dc75 (CCV_DCU_PARK/_W
     env, controls dcu-no-park/no-yield) merged in main eaf058f58, gating.
     DI-113 (.202443, rev 151): TI the level channel + params, MI honors.
     MA rev 407: provisional W=16, N=1 (model default, evr 0ff0ead48, not
     yet in main). DI-114 (.203367, rev 152): full park breaks the 32 bound
     (51+lambda); descriptor park 16x38b priced. AFTER THE GATE: measure an
     unbounded park's peak (CCV_DCU_PARK=64) and the line-conflict rate.
     MA rev 408 RULED: descriptor park 16x38b, pin by check, fill bound 32,
     DI-37 exemption gone; per-set cap 7 is a reservation at bank-read issue.
     Model done: evr cb1ab04b7 (gate-scratch/DI-evr; base2 a098b450d has it +
     local main.cpp break modes). Cap only MEASURED (dcu_park_cap_defer):
     enforce next. AR 497 / MA rev 409: every late term is W + lambda + L_c + 1
     (L_c = MIU contract horizon from MI; lambda from links.json), in the
     store-read (146 + ...) and probe-answer bounds too; level from a DCU flop,
     reset 0; dcu-no-yield must fail past the bound (needs MIU to yield).
     MA rev 410: W = 8 final (evr commit after cb1ab04b7). DI-115 (.206104, rev 153)
     asks MI to push the MI-135 yield prototype to scratch.
     DI-116 (.207690, rev 154): re-measured with MI-136's yield patch (applied by
     hand in base2; scratchpad/cm-yield.sh): park 16 still fills (607 CHECKs),
     late max 133 vs ~20, unbounded peak 56, -3.1% retired. The 16-entry
     argument was wrong (request credit returns at entLeave). Options to MA:
     (a) credit held to launch, (b) wider yield, (c) bounded hold. WAIT for
     MA's pick; the descriptor park is NOT in main (evr b6b1fe7e7 only).
     MA rev 411 picked (a); DI-117 (.210130, rev 155): (a) in model (evr
     10ffccb0b, CCV_DCU_LATE_CREDIT) bounds owed at 128 (per-bank credits),
     late max still 135, -2.2%; S1/stream unchanged. Asked MA for (b) /
     an owed cap, MI for a (b) yield patch. Scripts: scratchpad/cm-yield.sh,
     s1-stream.sh (base2 = throwaway with MI-136 patch by hand).
     MA rev 413 (all-slots level + per-bank park cap k, evr be33fac7d):
     DI-118 (.212466, rev 156): k2 -0.15% vs park 0, 0 CHECKs, late max 59
     (k4 62/-1.7%, kinf 64/-1.9%, p0 61). Derived bound ~24 misses ~35:
     MA rev 414: k=2 picked + oldest-first rules (evr 35b5dd500,
     CCV_DCU_OLDEST_FIRST, off). DI-119 (.214775, rev 157): split (base2
     XWAIT instrumentation, scratchpad/cm-split3.sh): response stage max 14
     at k=2 (bound 24 ok), bank queue before the read max 60 = the tail;
     oldest-first -2.6%, 40 park-full CHECKs, propose drop.
     MA rev 416: drop (evr 3506f6bcd), level ages from read (Rsp::rd, evr
     64d532ee4), CCV_DCU_PARK_AGE tie-break (off). DI-120 (.216882, rev
     158): k=2 rs max 18 <= 24, 0 CHECKs, -0.40%; control 2789 CHECKs; bank
     queue worst 70 (2-cycle bank), derivation sent; tie-break off. WAIT MA:
     defaults + bank-queue ceiling. Scripts: scratchpad/cm-416.sh (B arms). Standing (MA rev 404):
     report dcu_fill_late_exempt + dcu_fill_wait_late_max with each run.
   - TI: CCV_DCU_FILL_MERGE_MAX = 4 + require (DI-108; then model merge and
     dcu_mshr LD read it + RTL assertion), two --break modes in
     sim/skel/main.cpp (DI-109). DI-103: IMPL_PINS 18e4c8c7 (DI-pins).
   - RTL of the EvictR promotion waits for slice 2 part 2.
0000. PUSHED 6e02945e (SCOPED PASS 24/28): the 12-01 sweep, 7 branches
   (RA 126afa13, 564baaef, MI 58815650, AR 80102643, OA 9eb50716, RH
   c22116ce, MA spec). sweep-merge left 2 unsettled; settled by hand on its
   own virtual base (scratchpad/manual-merge.sh <theirs> <msg> <file>
   ours|theirs): rtl/miu/miu_pass.sv ours (MI's newer blob), roster theirs.
   Before: 60ad3c37 (SPLIT SCOPED PASS 28/28) with TI fd0e65c3.
000. di-ue-merge (worktree scratchpad/uem, gate-scratch/DI-uemerge ac4f9055):
   CCV_DCU_UE_MERGE_INJECT (merge-read UE; MA ruling (b): only the merge read
   withheld), CCV_DCU_UE_FATAL_AT (MI-100; fires on fills too),
   CCV_DCU_ST_CONFLICT, store-read bound CHECK at 146 (MA rev 356; literal
   sum, switch to CCV_DCU_STORE_READ_BOUND once TI adds it). Merge into the
   next gate once TI lands: kCoverBins + check-kernel rows + stub oracle stop
   (DI-98), the bound param. Rows DI-95..DI-102 (last DI-102 .183094, rev 140).
00. Recall probe (AR 485 (2), MA rev 363, DA rev 141 warm reset): TI adds a
   recall probe_type to ccv_mlc_dcu_probe; map it to D::Probe.inval=true in
   dcu_block.cpp (data if dirty, line invalid). Still waiting on TI:
   ccv_common_err N=64 for dcu_err (DI-75), DI-82's structural fix, sweep-merge
   blobs_of fixes (TI-672, OA 595). OI 02ac5c15 (DI-81). PF-55: rob_tag 8 bits
   widens DCU ports by param (TI).
0. PUSHED 72c239ad (SPLIT SCOPED PASS 28/28; cg run alone and imported):
   TI-637 gate (32448de7), 11-29 sweep LESS OI's ccr-57eff422, TI-645 ti-safe
   (29a2954a; rtl/ngd-ratchet.json macro empty, DI-77/78/80 closed by DI-84),
   miu_pass bench kFW fix (baa7c2cd, MI-69 ok), and a dcu_bctl qp gate:
   qh/qhs/qha/qn under qp_en (pq_q | x4m | qn!=0 & bf & !hs_q & (aged_q |
   !fp_q & !lv)), DCGE 82/83, budget 83/97.6 (4878 flops since TI-645's
   common modules). Open:
   - DI-81: merge OI's ccr-57eff422 once OI's decrx fix (OI-278, 02ac5c15)
     is on it (at MLC 75 decrx had doubles=0). Earlier merge with it:
     gate-scratch/DI-withoi.
   - DI-82: check-cg's own process OOM (5.5 GB) in a full gate since TI-645.
     TI-649 owns it (trims on ti-r75 d61d617b; merge when it lands). Until
     then gate split: verify.sh --only cg; gate-export.sh <f>; gate-push.sh
     --import=<f> (regen first so both halves share a commit).
0. PUSHED ef04cbfb (SCOPED PASS 24/28): increment B (DI-70), DI-25 fill
   tag RMW split take (mc = bctl wf_en, mw = gfd_q; budgets mc 20 by MA rev
   241; hp rotates at W, wf hold-skip for CG-3), DI-76 model fix (control
   dcu-st-rsv-noorder). MA closed DI-73/74, MA-36, MA-38. Next: TI-614/615
   adopt ccv_common_array_cg in dcu_btag once TI lands it; rarb/rslot
   growth; bdat wdata select (with the DI-76 ordering rule and an assertion);
   CE/UE RTL path (DI-75 contract), which builds dcu_err on TI-624's
   ccv_common_err (rtl/common, steps in its header: N=16, ROW_W=9, SYN_W=9,
   CSR star, ce_alert to ccv_dcu_cru_err, inj_go/inj_two into each array's
   write path; unit test/cg/cg-units.json err). Merged TI-624 (f7faa801) as
   f29ce36d (cg-waivers settled by hand: ours plus TI's cr_cnt entry);
   ungated, backed up on gate-scratch/DI-m34. TI-624 also added macro
   BIST/repair ports (dcu_btag unchanged at defaults; style doc 'Array test
   and repair'). TI-614/615 (array_cg) not landed as of TI rev 620.
   MA-46 (MA rev 261, FYI): CCV_DCU_WAYPRED_BITS 4 -> 3 once TI lands it;
   every DCU RTL/model/bench reads the param (checked), so it needs only the
   gate's CG/NGD rerun. Merge TI's landing at once.
1. MA-34 RTL GATED AND PUSHED (69659b33, SCOPED PASS 24/28): per-bank
   dcu_mshr, g_mpick in dcu_fill (DI-67), H+6 (DI-66), budgets. DI-68 (DI
   rev 107) told MA. Merged MA's branch (27e67d25): DI-63 p1 fix 669cfdde
   and MA-35 two-field fold (f4952819; its sim/dcu edits reviewed: correct,
   one fold function at the run's sets). DI-63 verified (needs
   CCV_MIU_IMPL=model: vadd4 75 drops / rope 210, 0 CHECKs; control 150) and
   answered with MA-35 in DI-69 (rev 108, notice sent); merge pushed
   05185259. 11-28 sweep merged 8 branches (sweep-merge.sh), gating;
   that answers OA 508.
   Next gate (bundle): increment B, DI-25 btag fill write, rarb/rslot
   growth, bdat wdata select, TI-537 if landed. Later: lone-bank backlog
   report (dcu_mpick_pass, wait cycles, gtw and cm128) with the dcu_fill gtw
   recheck (MA rev 226 (1)).
2. TI-590 (TI rev 592), low: re-measure dcu=model IMPL_PINS rows on ti-rp's
   params (held-wait demote dcu=model 862, pair 876; UE rows); the vadd4-swap
   rows are gone. Answer in the DI tab.
3. DI-38 (1) fill-unheld kernel line; DI-38 (5) coremark128 pair watchdog
   (MI first, TI-547).
4. RTL slice 2 increment B: tag-stale marking in dcu_bctl; a relook that
   misses joins the miss-wait FIFO, retries on port 0 (DCU tab rev 127),
   (dcu-late-miss-port retired by MA rev 222). Then btag's fill tag RF
   write (DI-25), rarb/rslot growth, dcu_bdat wdata select.
5. TI-537: one common credit module (TI); dcu_mshr's cr_q_cc05h moves to it.
6. Later: price VICTIM_AT=2, wb_ack_delay, re-measure DI-23; watch DA rev
   134's TB read class (1000 cycles, 1 line per 8) for MA's fill sizing.
7. Gaps vs spec: probes (no MLC probe traffic), CE injection on DCU side,
   MA-25 vectors unwired.
8. Merges: use tools/sweep-merge.sh <theirs> <msg> (TI-605). Older:
   criss-cross history; ort can hang (timeout 60), resolve refuses
   >8 bases: then read-tree -m -u <newest base> HEAD <theirs>, merge-index,
   commit-tree with both parents. Session home installed; --check in sweep.

## Status
- Pushed 393d8275 (SCOPED PASS 11/28). DI-63 (p1 ignores MA-27 drop, OI-225):
  MA built the fix (588 -> 0), lands after MA's gate. DI-64 confirmed by MA
  rev 225 (DCU tab rev 150). Forced-model kernel diffs (transp4, vadd ue,
  privwin, no-resource-cap) come from TI's params (f1ef8080), told TI (DI-64).
- Pongs 11-27: OI and RH sender=stale; tell Daniel if still stale next Friday.

## Register bookmarks
Sweep 12-02: MI 157, MA 405, AR 496, OA 614, TI 704, OI 518, DA 141, RA 201,
RI 119, WA 86 (tab c7e32865-f040), IS 211. DI tab last DI-120 (.216882, rev 158); MA rev 416.
Sweep task trig_012HeCB5PRdC5uQzvjzTtU7g, 02:43 Pacific.
