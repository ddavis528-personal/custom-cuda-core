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

## Register bookmarks (sweep of Sun 11-29)
AR 447, OA 559, IS 201, TI 650, OI 490, CP 160, RA 168, RI 105, MA 296, MI 98, DI 123, DA 136,
Conventions 20; specs MIU 236, Common 9, DCU 152. Friday pings sent 11-27; all 11 ponged ok.
- MI-70 (rev 93): 703ba79b pushed (pass_tb kFW, heavy miu_rec) answers TI-647/648.
- MI-71 (rev 94, OA 547): late_pass_lat on stream = fill+1 (stub DCU, hinted), DCU answer+2
  (DCU model sends no refill notice on stream). Bins late_pass_lat/miss_fill_lat/ans_cmpl_lat
  (CCV_MIU_PBINS), pushed 0f64d2e9. OA 548/549, MA 289: N-b is now mode 2 (name dropped at the
  MLC-miss hint only if nothing delivered; ~115 MIU flops). Waits on DA's PF-55 ruling, then the
  interface row; then MI builds the name-late re-read (~15 from name) with bins fill_no_name,
  name_wait_relookup and a control (task #24). Don't start before the ruling.
- PF-55 option B (TI-650, MA revs 292-296): model knob CCV_MIU_CREDIT_AT_RECORD=1 (off by
  default, printed under CCV_MIU_PBINS): a missed load's MQ entry and credit free at its last
  line's send (MA rev 296); hits, stores, atomics, fences, walks at completion. Pushed 2600fd56
  (2021e59f/7aab9352 before it). MI-73 (rev 96): single-line at OI's point 8.66/8.46/8.55 vs held
  4.85; MI-74 (rev 97, OI-288): no RH patch, MQ 40 counts accept-to-record. MI-75 (rev 98, MA rev
  296): streamx2 15.54 vs held 9.62, streamx4 15.84 both; binds at DCU ids 128; S1 1679 +0.00%;
  notified MA/TI/OI. /home/user/mi-ma49 = OI's point (ROB 64 etc., params local, NEVER commit;
  runs add CCV_OOE_CONFIG=ren_floor=27,ren_ceil=139); kernels streamw16/w32/x2/x4 in
  scratchpad/kern, oracles scratchpad/orc49; logs /root/ccv-logs/ma49b.log. Regression done: dc79912c
  fixed a leak (atomic read/write share a tid); B=1 check-kernel fails only what B=0 fails with
  the model MIU (5, stub-tuned bins). Pushed. Wait for MA/TI on MI-75.
- MI-72 (rev 95, OA 550): name_kept_partial 0 on stream/w16/w32 (all one-line loads); unal 1/2.
  OA 552: mode 4 not adopted, no nameless-issue path needed. DI-84: baa7c2cd now on DI's
  ccr-5e4d6c70 (72c239ad); next sweep merges it (same content as 9703b652). Bins pushed 60bddc60. streamw16/32 rebuilt in scratchpad/kern (one CTA, window 32 + tid>>5).
- Sweep 11-29: 11 branches merged over 793504a5 (miu_rec lint fix; d91f8b75's gate was red on
  lint only, CCV-L04 reads `<=` in a for bound, CCV-L23 stage tags). DI's ccr-5e4d6c70 conflicted
  on rtl/cg-waivers.json: union by hand (DI's dcu_btag pair + TI's cr_cnt), merge 30c1f2d0 via
  scratchpad/sm.sh (sweep-merge with that blob preset). Full gate PASS, pushed d219a6c2.
- MI-68 (rev 91, answers MA-48/TI-642/OA 542/RI-79): miu_rec's check-cg peak cold is check-cg's
  netlist harness (verilator --binary of cg_tb) 2807 MiB; Yosys write 1986; bench 554. TI lists
  it heavy. Next sweep: merge TI's ti-safe tip 7aea73b4 (TI-645: pa_fold 3, stub path A).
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
0. MA-49 (MA rev 291; task #26): Daniel wants PF-55 fully priced at 8 B/cycle, TB latency 1000.
   Once OA/OI name the OOE window, run the MIU model at records 64 and 80 (CCV_MIU_RECORDS, option 1)
   with the memop credits that needs (CCV_MIU_MEMOPS_INFLIGHT; RS/ROB/rename are params, rebuilt
   per point as in perf-register's PF-55 table): B/cycle (tools/read-class.py) on stream/w16/w32
   (scratchpad/kern) and S1 cycles. Waiting on the window; don't start before it is named.
A. miu_rec three stages (MA revs 271-272), mi-pathA in /home/user/mi-pa, head 77b72522 (on
   gate-scratch/MI, ungated). Built and measured: NGD 24.3 flop-flop (nx 24.3, eqn 24.1, dn 24.1);
   CG 316 outside vs 318 allowed (298 ungated + two idle-failing nx/hn groups of 9): 2 flops of
   headroom, so add no ungated flop. nx = 5-bit lane + 4-bit hash from S1's priority tree (no
   prefix); rf = al&(vnv_d|!sel&rqv_d), rm = al&(na_d|!sel&vnv_d&rqv_d); rge by one-hot spend
   count; ft_q keep + ftl_q (fel). ABC strashes all comb logic: keep on comb nets does nothing;
   area recovery stretches paths to the ABC-critical one (trace with NOFO=1 in ngdtrace.py).
   Benches PASS, controls fail. MI-67 (MI tab rev 90) asks MA for budgets: miu_pass rm_cm01h
   arrival 0.0; miu_rec rq_cm00h arrival <=12.7 (in-flop 12.3, default 13 -> 25.3, NGD-3).
   Gate is red on those two until MA writes them. Then: merge mi-pathA into mi-dev (never the
   copied rtl/generated, sim/generated), gate-push, gate-wait.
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
