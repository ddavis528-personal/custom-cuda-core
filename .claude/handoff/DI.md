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
0. IN GATE (scoped): 40d885b44 CCV-L30 (IN-11: 34 rtl/dcu names moved) +
   SWEEP-4 merge edb90ef32. DI-176 (.326093, rev 219) to MI/OI/IN: cm128
   pair (a) clean at 13,012,784 on a25668564; 3 OI-80 CHECKs for OI.
   dcu_err (DI-75) blocked: ccv_common_err N=64 waits on MA/AR and TI.
0. PUSHED a25668564 (SCOPED PASS 31/31): rarb lim restructure, fcnt arrival 0
   (MA rev 486), spq enable narrowed, go CG-3 waiver floor 42 (DI-169 (a)).
   DI-175 closed (rev 218), MA notified. TI-767 (a5c23d196: DI-43/DI-98
   kernel controls) read, nothing asked; arrives with the sweep. TI tab
   bookmark rev 757. DI-174 (.322709) items open with their owners.
0. NOW: bundle on 003e6a5f5 = 621aa0e96 (DI-169/172 h=1 fill hold, model +
   RTL; its gate stopped red: kernel = my TI-763 check read cm128-bounded/o
   after line 1464 removed it; s1d = CCV-L23 on dcu_fill fpend (now cc04h)
   and rarb HOLD_ONE_MORE (moved to gok)) + those fixes. Next: check-kernel
   under dcu=model and the pair (job ckm, outs t29/ck-dcu.out, ck-pair.out)
   for OI-330: repin DI's IMPL_PINS rows, look at uncaught DCU-model
   controls (ue-answer-merge, miu-ignores-level, machine-check vadd6,
   ue_recover); then one scoped gate; answer OI-330 in the DI tab.
   DI-173 (.320994, rev 214): gemv-128 pair clean 26805 on DI trees (MI-164
   hang not reproduced; recipe: CTA 0 cfg from the pinned launch.txt);
   wait for MI's setup comparison.
0. IN GATE f45335ab0 (scoped): 7ca85a7c0 dcu_park late age + asserts
   (its first gate failed CG-4: per-entry 4-flop age gates) + 6d88acc2a
   (0/1-step counters, one 49-flop gate; cg/ngd unit clean) + 5a3fc1c61
   model per-slot fill hold (MA on DI-166). cm128 e=7 400k with it: 0 CHECK,
   rsp-stage max 29 (was breach >52 at 365k). Trace checks for MA: (a) level
   up on park age 11-14, new lookups only within 5 cycles of its rise (in
   flight); (b) promisedfill 0 throughout. Debug patch t29/dbg-diff3.patch.
   Next: DI-167 to MA (not TI first): (a), (b), rerun, R_f = 2 from the
   fill-buffer turnaround >= 9 (4 bufs x 4 merges / 9), drain term
   ceil(48/2)=24, bound 64 (beats-only gives R_f=4, fails require < LOOKUPS);
   RTL dcu_rarb also holds every go on a timed fill: needs a per-slot count.
   Keep CHECK at 52 until MA's value lands.
0. PUSHED 8fb947405 (SCOPED PASS 11/31): SWEEP-3 source aee89824 merged
   (f93f759b5) + DCU park fixes under ECC inject (DI-164): (a) clean re-read
   retires an unmerged CE entry (ce_drop), (b) CE merges into a stay/in-flight
   own entry. cm128 e=7 20M cycles: 1,148,844 retired, order ok, 0 mismatch,
   no MIU CHECK; but 122 rsCheck >52 (53-109) from CE stay entries aged from
   the original read (RTL dcu_park keeps the age too); asked MA to rule
   (reset age at stay, or bound term). 3 OOE OI-80 CHECKs reported to OI.
   DI-164 (.304317, rev 203) to MA/TI/OI/MI/SW, notices sent.
   Next: MA's ruling on DI-164 (3); TI on a cm128 ECC run in the gate.
   Earlier: f51b1a8d9 (DI-163 .302459, rev 202) MA closed DI-162.
   No DCU block 2% line exists in check-cg yet (only assembled blocks: rcu).
   Dirty worktrees kept (base2 headwt kA kB kC m0w ma33 npoff p1b rp rst t628
   t628b t637 tbw twl). Live worktree: scratchpad/sw2 (di-sw2, merged).
000000000. NOW (DI-158 RTL, worktree scratchpad/rarb, branch di-rarb, tip
   ba79f9934 + uncommitted; backup gate-scratch/DI-uemerge). 445398de5
   (DI-157 model bundle) SCOPED PASS and pushed. rarb's RTL since
   37faae7ae (DI-155/157/158) is UNGATED and must pass check-ngd and the
   CG budget for dcu_bctl before one bundled scoped gate:
   - NGD: flop-flop was 24.7 (fanout) before the ck1/vckw removal; the
     window's check key is now split (npk[0] slot's sp_q, npk[3] fsp_q,
     sn in the valids). Measure: scratchpad/meas.sh <tag> (bench seeds
     1-3 + flood, check-ngd --unit, cgbudget2). ABC times the unit to its
     no-fanout max (main 19.3, DI-157 20.2): above ~20, NGD-7 on mc
     (budget 20) and NGD-2 on ce (4) and sa (9) appear by relaxation.
   - NGD-3 fls_cc03h (arrival 13, the window's lead term): ask MA for an
     arrival-0 budget in the DI-159 row, or take the lead term out.
   - CG (allowance 100 of ~5014 flops, 98 auto-waived): open vs/vs2 (8,
     CG-3 1%: vs_en too wide), vck_q (6, CG-1, the lead slice: lead
     waiver?), yd_q (4, CG-4), qag (16, one gate now, DCGE 57-59%: the
     write term now only when the entry's flag is set; remeasure).
   - Then run-rtl.sh, commit, merge di-rarb into main, regen, gate-push
     (scoped), then DI-159 row to MA (RTL form, D1 shift + exm argument,
     sticky aged on a tick, pin-wait vs FILL_MERGE_MAX, fls budget,
     upgrade hold kept) and notify MA; run scratchpad/np-s1.sh (model S1
     price for DI-158) with no gate running.
00000000. DI-152 (rev 189, TI notified): scoped gates never hit build/synth-cache
   (gate-push clear_build drops build/.verilator; build-stamp.py then wipes
   build/ but compiler, compiler.git, oracle). Asked TI for the KEEP fix and
   release-cache inheritance (Daniel's intent). Once in: time a DCU-only
   scoped gate's cg/ngd warm and report it in DI-152.
00000000. NEXT BUNDLE ready (worktree 5334384c7, gate-scratch/DI-uemerge):
   dcu_park RTL + bench + waivers (DI-153: MA rev 460 ruled R=7, i=4;
   TI-750 applied READ_TO_SLOT 7 as 964ce518, NOT yet merged here: merge
   it, then the default park build is NE=6; recheck run-rtl's park lines),
   dcu_bdat ce2_cc09h (CE second answer, control ce2any). DI-154 (rev 192,
   MA notified): OR flop <= 18.2 NGD. DI-155 RULED (MA rev 461-462):
   (1) set on mshr's F+1 lead: fpa_cc05h already is (no mshr change);
   bctl presents vck_set as a flop at F+2, vpin at F+3 masks the pick.
   (2) cap stops tn, ta, tw (stopped lead = loser); not tr/tx/park.
   (3) no av on park re-read; entry in flight to D7, re-read CE on a
   non-ce entry -> ce, stays: DONE in dcu_park 03f59f379 (control rrce).
   MODEL OWES: CE second answer via park CE entries (not bq_ ce_fix),
   parkReread matching (3), control park-reread-ce-retires.
   (4) free = (L-6 grants for L-5) or (want AND queue (waiters, aged
   head) empty at L-6, then hold L-5's arbitration); no fill turning held
   by L-3. Mispredict at L-4 waits as a loser behind the go. Bins: holds,
   holds w/o go, delayed mispredicts; control park-hold-busy (model and
   RTL). Back to MA if S1 moves > 0.2%. Was: bctl hookup on DI-155
   (rev 193-194, MA notified): (1) victim pin cycle (propose set on
   mshr's F+1 lead), (2) which reads cap stops, (3) no av on park re-read,
   (4) bctl's free bit vs half-rate bank (L-4 must be idle; mispredict
   at L-4 waits as loser). Stores/probes (wpin users) not in bctl yet.
   Then wire dcu_park into dcu_bctl
   (requester, cap, pins, av lead fanout, a re-read's own read excluded
   from av/CE) and the model's CE entry at D7 + cap timing (DI-153 next).
0000000. GATING 86ae04c2f (main checkout): the bctl bundle + NGD-7 fix
   f69c05e7a (wn_q kept apart from aown_q) + the model's ownership_granted
   4b6a45604. Job log ~/ccv-logs/job-gate-push-20261205-015710-17531.log;
   cold cache (DI-152), ~4 h; rerun gate-wait on exit 3. c65cc5911 FAILED
   NGD-7 only. NEXT BUNDLE: worktree de155ffba (gate-scratch/DI-uemerge),
   MI's CE_SECOND flip fcd438528 + TI's READ_TO_SLOT 5, merged by hand
   (sim/dcu/dcu_block.cpp, dcu_core.h ce_second on; dcu_test.cpp ours);
   dcu-test passes. Merge it into main once 86ae04c2f pushes. dcu_park RTL
   is unblocked: live DCU tab's park rows being read (snapshot has none).
000000. (older) GATING the bctl bundle: main checkout c65cc5911 (merge of di-rarb
   a4cd77ead: dcu_bctl avl/aown/aoslot/aage leads for rarb (DI-149, MA rev
   457), dcu_test bounds from params (DI-143)). Job log
   ~/ccv-logs/job-gate-push-20261204-232412-11441.log (background gate-wait).
   The rarb bundle PASSED and is pushed (7722c9b6e). DI-150 written (rev
   187, row .270587) and MA notified: it asks MA where rev 457's "no
   exclusive request is answered" assertion belongs (fires as written).
   ALWAYS run whole-tree `tools/lint-rtl.py -q` before gating new RTL.
   On pass: price dcu_rsp_credit_short on S1 + coremark128 (never beside a
   gate; DI-148), then dcu_park once TI's READ_TO_SLOT 5 (e3ad85a30) lands.
   NEXT BUNDLE (worktree di-rarb, committed): 4b6a45604, the model's
   ownership_granted on an AtomRead answered owned + CHECK and control
   excl-answer-shared (MA rev 458; DI-151, rev 188, MA notified). RTL owes
   it when dcu_bctl takes btag's line state (owned-only AtomRead hit):
   the bit and the assertion go in bctl's carry to dcu_rslot.
   MI's CE_SECOND flip (mi-spare) merged DI's test fix df7641064
   (gate-scratch/DI-r2s5, on 9259cbac3) as fcd438528 and is regating;
   MI rings the pushed hash. Merge it at once when it lands.
0000000. TI-714 (DA decision): one sweep integrator, SW. From SW's first
   SWEEP-n row: DI runs no repo sweep of its own (disable the daily sweep
   task trig_012HeCB5PRdC5uQzvjzTtU7g then, keep the register read), merges
   the source the SWEEP-n names, and gate-push refuses a push lacking one of
   the last 2 release sources. Nothing changes until SWEEP-1. TI-715 (DA):
   only TI may ever run the integrator sweep in SW's place; DI never does,
   however long the gap (after an outage, wait for SW's next sweep).
00000. PUSHED 04475c237 (SCOPED PASS 29/29): MA-66 park, TI-718 params,
   slot_guar fabric, rs_check. PUSHED 504219380 (SCOPED PASS 29/29, regen of
   bd2ea6bc2); SWEEP-1 source 99914fa7 merged (f346008f8, SCOPED PASS 23/29,
   pushed). Sweeps are SW's now: merge each SWEEP-n source; daily task rewritten so.
   TI-735: TI checked its CE half with 9259cbac3; MI gates the three = the evr
   bundle + 12-04 sweep merge (11 branches, sweep-merge.sh; origin/main left
   out, TI's stray, TI-725). DI-138 closed (DI-141: cm128 16,128 vs 16,023). MI-156: MIU CHECK
   widened (f9b02cd3c, in MI's gate), clean with 9d55b61a6; merge on MI's hash.
   The bundle:
   rs_check on with either MIU (DI-132); CCV_DCU_UE_LINE (DI-133); CE second
   answer, knob CCV_DCU_CE_SECOND default OFF (2cbac2446, fb30e080f: order,
   pin, lqBound thrice = 215 under it); landing order b73d08f87 (MA rev 444,
   control dcu-order-by-d); set-compare pricing 08c3cab3b (MA 446: bin
   dcu_order_set_false, knob CCV_DCU_ORDER_SET; S1 53 blocks, -0.0013%;
   cm128 done, DI-138 closed); 9d55b61a6 (MA 447:
   a recovered UE's 2nd answer may be a refilled hit; UE'd load holds its
   line's order; control ue-refetch-unordered; CHECK keyed by req_id).
   CE_SECOND flip: DI's knob-on commit 9259cbac3 on gate-scratch/DI-ce-on
   (never overwrite it): TI merges it over gate-scratch/TI-ceon, MI merges
   both under 12dc67648, gates, pushes, rings the final hash (TI-730/731);
   DI then merges that. RTL landing-order: set compare + op bit, ~16 flops,
   +~7 NGD on D0 (MA 446 accepted), lands with bctl's stores (slice 2 part 3).
   TI-719 (ti-bar): merge when it lands. Waiting on TI: DI-103, DI-98.
   CCV_DCU_PARK_RESV stays a measured option. base2 is a throwaway: never push.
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
Sweep 12-10: MI 197, MA 491, AR 507, OA 627, TI 762, OI 536, DA 141, RA 210,
RI 130, WA 128, IS 215, CP 168, WI 88, PI 22, SW 18 (SWEEP-4 src cb08321a, merged edb90ef32), IN 10
(node a6dde2ca-33a6; roster has tab null), Conventions 24, DI 219.
MI-163 (answers DI-160: MIU holds as contracted, 2-cycle reaction = 8 lookups) to acknowledge in the next DI row; TI-740 checked: no hard-coded 32/215 in the model.
DI tab last DI-175 (m8yvbw8rqgz.324798, closed rev 218); DI-174 (.322709, rev 215); DI-173 (m8yvbw8rqgz.320994, rev 214); DI-172 (.320143, rev 213); DI-166 (.309728, rev 205); DI-164 (.304317, rev 203); DI-163 (.302459, rev 202); DI-160 (rev 199, after .292668); DI-159 .292668; DI-158 .289711. DI-155 (.281045, rev 194). DI-154 .279835. Older: DI-140 (.249455, rev 177; DI-139 ruled (a) by MA 447, done 9d55b61a6); DI-137 to TI (taken, TI-731), DI-138 S1 priced (coremark128 owed), DI-139 UE second-answer hit to MA. Pongs 12-04: all 15 answered. Pings 12-04 sent to AR OA IS TI OI CP RA RI MA RH MI WA WI PI SW
(roster sessions); check pongs next sweep.
Sweep task trig_012HeCB5PRdC5uQzvjzTtU7g, 02:43 Pacific.
