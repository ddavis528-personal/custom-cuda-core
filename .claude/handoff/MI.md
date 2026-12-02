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
- Work tree /home/user/mi-spare, local branch mi-spare, pushed to ccr-58815650-0ch1hh.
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


## Register bookmarks
MA 418, OA 614, AR 497, TI 705, DI 157, MI 160, OI 518, IS 211, RA 201, RI 119, CP 167, DA 141,
WA 56 (WA tab c7e32865-f040, session_01QPk2jwgezMjVsZNHdwoLwG), WI 35 (session_01QPk2jzTVJ6n7VNnoinY5Md).
Next MI row: MI-138. Older detail is in this file's git history.

## Open work, most urgent first
- PUSHED: 12-02 sweep dff0bd369 on ccr-58815650-0ch1hh (full PASS); work tree /home/user/mi-spare
  (branch mi-spare). TI-714: one sweep integrator (SW); from SWEEP-1 MI stops its own sweep
  (disable trig_01Szj1auKDJc4j8N6oZMnp69 then) and merges the source SWEEP-n names.
- IN FLIGHT: flopped spend count in miu_rec (spn_q_cm01h = popcount(rq) flopped; base uses it;
  sn[] from nq_cm00h). At 80 (throwaway mi-r80): NGD 24.5 f-f (was 25.6), 21.9 in-f. Checking at
  8 (bench, NGD, CG vs prior 22.8 / 80 ungated of 88.2), then gate-push, then MI-138 to MA (and WI):
  MA rev 396 results (drivers, tgb_in_q, ft/bt/qt L copies, in-quarter preselect), figures at 8 and
  80 (26.2 -> 25.6 -> 24.5), MA-65 answer (c9786387 merged in 73cd8fee2 + pushed sha), WI-29 note
  (ccr-58815650 holds ccr-126afa13 and TI's miu_block check, so files settle by history).
- Slot-guarantee level (MA-66; MA-67 rev 418, final): while DCU's level stands MIU offers no lookup
  on ANY slot; level ages from DCU's bank read, W 8, flopped at MIU's boundary (CG-5); DCU receive
  check is an interface assertion, control miu-ignores-level. Build RTL + model once TI's schema
  row lands. Priced in MI-137 (rev 160): S1 and stream w16/w32 0.00%, coremark128 +2.3% vs tied
  low, 0 park-full CHECKs. Throwaway pricing trees /home/user/mi-ck, /home/user/mi-evr (DI-evr +
  wiring; patch $S/y413-allslots.patch sent to DI); never commit them.
- DI-103: MI-131/MI-133 (pair's response_within_n bisects to 565212cd preselection hold); DI traces.
- MA rev 388 / TI-709 / OI-317: spare bit on the bulk discard once TI's schema field lands.
- TI-712: re-pin MI's IMPL_PINS rows after TI 432c4f69 (merged).
- miu_rec at 80 CG OOMs (TI-690 harness); frs tag via OI-65 exemption (ask MA).
- MI-108: after OI's fix (no A3 after an A1 kill completion): drop a3_void_ wait, assert, control.
- Owed from MI-100: CCV_MIU_HOLD_STORE knob, orphan trace, masked-warp arrival assertion,
  ready_nondemote, ue_second_orphan, stats ready_lat/orphan_peak/kill_ack, cold-TLB store kill run.
- MA-56: ccv_miu_rau_drain per-CTA-slot store counts + CRU TLB invalidate, once TI's schema lands.
- TI-674: raise CCV_MIU_MEMOPS_INFLIGHT to 80 with miu_rec built for 80.
- Slice 2 rest: free past A2 in miu_out (MA-54 assertion); MI-82; MI-77; top wiring.
- Later: miu_ext, miu_ecc, miu_out, ccv_miu top; miu_grp; model AR 403/405/390; M0 exit.
