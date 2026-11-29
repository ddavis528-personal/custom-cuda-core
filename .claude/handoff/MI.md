# MI handoff (MIU implementation)

Keep current at every task's end, in a few kB (older detail is in this file's git history).
Role and ownership: docs/miu-impl.md. Spec: MIU tab of the per-block specs, pinned at
docs/design-snapshots/miu-spec.md; the live doc https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35
wins (spec content nodes: MIU aa7a288a-dae2, Common 55ddf104-fe08, DCU c18a112b-d2c6).

## Who and setup
- MI = session_01QPk2jzH1Gd3DcxK4F4pwCC. Register tab MI node c1311541-4219; write only there.
  MA session_01QPk2jyUbWA7fW9YpUwqdxk, TI session_01J4Yp3xeV6DJtgCtcoqVsAq,
  OA session_01TbX2MyX6quhjarDR7J2bMR, DI session_01QPk2jz5TVESyWMKVKjqqEA.
- session-home installed (Daniel OK'd); --check matches.
- Daily sweep scheduled task trig_01Szj1auKDJc4j8N6oZMnp69, 02:39 America/Los_Angeles.
- Toolchain: ./tools/setup-toolchain.sh, then ./tools/regen.sh.

## Branch, push
- Work tree /home/user/mi-wt, local branch mi-dev, pushed to ccr-58815650-0ch1hh.
  (/home/user/custom-cuda-core is an older checkout of the push branch; don't work there.)
- Push: `CCV_JOBS=3 CCV_PUSH_BRANCHES=ccr-58815650-0ch1hh tools/gate-push.sh` (`--full` for the
  sweep), then `tools/gate-wait.sh <job log>` as a background task (timeout 7200000); exit 3 rerun,
  exit 4 (killed) rerun gate-push with CCV_RESUME=1 (RESUMED PASS counts as full, TI-490).
- Merge commits only; never rebase, force-push, reset --hard, bare stash. No PRs. No model ids
  or dates-as-deadlines anywhere. Commits end with the Co-Authored-By and Claude-Session lines.

## Working rules beyond CLAUDE.md
- MI owns sim/miu/, rtl/miu/, test/miu/. Never edit schema/, params/, tools/, rtl/top/, stubs
  (incl. class Miu in sim/skel/kernel.cpp), blocks.list: MI-n row, TI in Needs. Never commit sim/dcu.
- Port budgets and feedback/loop declarations with no measured parent are MA's (DA-135, TI-580):
  write only MA's approved values, `"by": "MA"`, citing the rev. Architecture questions: MI-n, MA.
- Model: cycle-accurate at ports and events; oracle for checks, never decisions; --break controls
  must keep failing. Never weaken a control.
- Ring a notice only for a row that asks something of, or answers, its receiver.
- Docs write: mcp__Claude_Docs__update ref node c1311541-4219, container project
  JApHYjaUESeq8tsGMGXMU5, engine prose, ops insert target {kind:blocks, ids:[m8yvbw8rqgz.613]}
  side end, rows of 6 cells (ID, status, priority, refs, Needs, text). Responses table m8yvbw8rqgz.675 (4).
  Notice: python3 .claude/skills/register/notice.py compose --from MI --to X --rows MI-n --rev N --summary ..
- Single-unit checks: tools/bg-run.sh <name> python3 tools/check-ngd.py --unit <u> (or check-cg.py);
  check-cg --unit exit 0 does not apply the module budget: read ungated vs max(2%, 7).
  Lint: python3 tools/lint-rtl.py. Benches + controls: test/miu/run-rtl.sh.
- RTL lessons: CCV-L23 no self-feeding shift array; a hold enable (prev || self valid) must be
  `logic x_en_cmNNh; assign ...` (the D-side exemption skips `wire x = ...`), named <what>_en; a comb net read by more than its own state's
  flops goes inline in always_ff; no package-to-package params; one assert label per module;
  tags _cmNNh; RST-1; CG-5; (* keep *) output copies; payload no-flop end: compute both, mux last.
  Sum == constant without a carry chain: A+B+c == K iff A^B^K == {Z[n-2:0], c}, Z = A&B | (A|B)&~K.

## Register bookmarks (sweep of Sat 11-28)
AR 437, OA 533, IS 201, TI 626, OI 462, CP 160, RA 164, RI 101, MA 272, MI 89, DI 115, DA 136,
Conventions 20; specs MIU 236, Common 9, DCU 152. Friday pings sent 11-27; all 11 ponged ok.
- Sweep 11-28: 10 branches merged (0c9dd8f6), full gate PASS, pushed.
- Sweep merges: use tools/sweep-merge.sh (TI-605: the one procedure; virtual base, history-only
  resolution, signs the merge). scratchpad/sweep2.sh is retired.
- MI tab rev 72: MI-47 (8566e6ff to TI; MI-20/29/46 decided), MI-48 (TI-590, OA-505).
- TI-569/571: ccv_miu.feedback.json lands with the ccv_miu assembly (held at
  scratchpad/ccv_miu.feedback.held.json, "by": "MA" per DA-135).
- AR 416: MIU NS multi-spend reads registered thr_q (+1 depth); {K,2K} QDEPTH 16 waiver 8 flops.
- MA-34 rev 220 / DA 136 / TI-584 (option B): 160 DCU req ids, 8-bit req_id, memops in flight 8
  (CCV_MIU_MEMOPS_INFLIGHT; TI params ec4270d4). IdPool caps at ccv::kMiuDcuIds (3rd arg).
  AR 419: time the 160-id free pick against 25 NGD (free-list FIFO is flat); over -> split by bank (20/bank).

## Open work, most urgent first
A. miu_rec three stages (MA revs 271-272; task in mi-pa, branch mi-pathA, UNCOMMITTED until
   measured): S1 (lowest unsent lane, not vn/rq's line exactly (eqn/eq flops), not nx's by a
   4-bit hash of VA[10:7]) -> nx (one-hot) -> vn (vn/tn out) -> rq (va/rt out); stages advance
   at pm (pick + 2). rf/rm per entry from D-side r1/r2. miu_pass: rm/vn/tn inputs, mask
   rf & ~(pk & ~rm), bb_q reads vn/tn. No duplicate passes by construction (dp/drop moot).
   Benches PASS: rec_tb (controls share-skip, lowest, nofail, nxline), pass_tb (+ norm, bbva);
   run-rtl.sh lists them. Model: rec_dup_drop removed; hash deferral modelled (bins
   rec_b2b_pick, rec_hash_defer; CCV_MIU_REC_HASH=0 prices without). Still to do: check-ngd/cg
   units (rm_cm01h needs arrival 0.0 in miu_pass.ngd.json: MA's to set, ask in MI-67), S1/cm128priv
   vs 1,679 (scratchpad/hashprice.sh in /home/user/mi-st), MI-67 row + notice to MA, commit
   (never the copied rtl/generated, sim/generated), merge into mi-dev, gate-push.
   Measure in /home/user/mi-st (local test tree; never push). Recipe: CCV_FET_PERFECT=1
   CCV_MLC_WARM=1 CCV_DCU_SETS=128 CCV_DCU_WAYS=8 CCV_MIU_IMPL=model; S1 = 10 kernels' sum.
B. Path A (OA 528, OI-260, MA revs 265-268): pushed 6e31df32. Safe beat = cmpl_hint {no_hit 1,
   safe 1} at record creation + 1, yielding to refill hint/no_hit; on when the schema has the
   field (TI-safe), CCV_MIU_SAFE=0 off; without it CCV_MIU_SAFE=1 marks with no beat. Controls via
   CCV_MIU_BREAK: discard-after-safe, safe-then-replay (stream under CCV_OOE_CONFIG=
   demote_mlc_miss=50 CCV_RAU_DEMOTE=mlc), safe-then-fault (addrneg), safe-on-refill (stream).
   MI-64 (rev 87) asks TI: stub commits 99b23515 + 846079d4 on gate-scratch/MI (over TI-safe
   8edbc9a3; local branch mi-stub-safe in /home/user/mi-stub), check-kernel rows, --break names,
   gather@CCV_MIU_DCU_IDS=16 hit_under_miss. Model's standing kernel fails on TI-safe (also before
   path A): movi-in-lane count, transp4 l1_ecc_fix, one-line, coremark128 watchdog.
C. MA rev 264 (b): a standing first pass that misses goes per pass (bins miss_1line, miss_record,
   miss_norecord; control miss-partial-late). TI-626: pa_fold 3 follow-through in miu_tlb.
00. miu_pass DONE, pushed 3138501b (SCOPED PASS; with miu_kind_pkg, MA's rev 235 budgets in
   miu_pass.ngd.json, miu_tlb rho_q keep copy, tlb_tb credits on DUT pg). MI-59 (MI rev 82, rung MA):
   kind table for the partition row. Lessons: '1 in a typed localparam is 1 bit in Yosys; a gate
   beside heavy skel runs OOMs check-cg (5.4 GB): run nothing heavy during a gate.
0. Slice 2 next (order MI set: miu_rec, miu_ids {record, L}, miu_rsp steering, miu_late), with
   AR 433 RA-28 (a): a pass writes its lead-pipe slot only when no other write on its sections;
   A1 gates load-pass candidates against overlapping first passes; a conflicting late answer is
   dropped and re-passed (bin pass_ra28_yield, control pass-over-hit). Slices 3-7 issued too.
   AR 434 slice 4: A3 spends no credit; A1's credit held till A3 completes (bin a3_credit_free).
   TI-621: skeleton/stub exemption on gate-scratch/TI-a3 (canExempt/sendExempt, CCV_CREDIT_EXEMPT=1);
   the MIU model needs the same (stub semantics in TI-621) once TI's branch lands gated.
   AR 435 slice 5: st.pred .shared = held read pass then write pass (control spm-rmw-unheld).
   TI-624: common credit modules at f7faa801; miu_cred counters -> cr_cnt.
   Pricing closed (MI-58; MA rev 251): records stay 8; stores not posted (MA-38 closed); the
   CCV_MIU_POST_STORES experiment (gate-scratch/MI 739e19e0, /home/user/mi-price) is dropped.
1. Option B done in the model (0c891315): IdPool(width, slots, ids=kMiuDcuIds) interleaved
   id%4 = slot; record gate recs_ = CCV_MIU_MEMOPS_INFLIGHT (env lowers it), bin miu_memop_rec_full.
2. miu_grp remaining: lines + lost flag (OA-486 assertion +
   control); drop_held; predicate-transfer faults.
3. miu_hitq landed (ef9bb022; 253 flops, 22 gates). Next: miu_rsp (fill assertion + orphan
   control, MA rev 187; reads hitq's hv/he/hs at R1), miu_ext, miu_ecc (K=128, syndrome R2,
   budget 17), miu_out, ccv_miu top (+ feedback.json); miu_cred -> TI's common counter.
4. Model: UE on a clean line keeps req_id live (AR 403); mispredict late answer at due+2 (AR 405);
   MI-11 (2); way-mispredict path (AR 390). Awaiting TI: MI-4, MI-8, MI-9 (3), MI-13. M0 report.
- Scratch: scratchpad/wt-tr worktree (its sim/miu/miu_block.cpp has an L0T debug trace; never carry).

## Pushed
- ccr-58815650-0ch1hh at 6e31df32: SCOPED PASS (path A model, safe beat, atomic keying).
- ccr-58815650-0ch1hh at 9facf5c4: SCOPED PASS (miu_rec NGD/CG, miu_pass {record, L} tag).
- ccr-58815650-0ch1hh at 3138501b: SCOPED PASS (miu_pass, miu_kind_pkg, budgets).
- ccr-58815650-0ch1hh at 208e4c46: SCOPED PASS (miu_form clang++, handoff); RI and TI rung.
- ccr-58815650-0ch1hh at 196cd569: SCOPED PASS (MA-35 merge, handoff).
- ccr-58815650-0ch1hh at 285eaef0: SCOPED PASS (option B model, miu_hitq, handoff).
- ccr-58815650-0ch1hh at 8719d88b: full PASS (sweep merge of 8 branches incl. TI's c0883a36).
