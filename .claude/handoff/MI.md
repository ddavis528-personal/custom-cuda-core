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


## Register bookmarks
MA 397, OA 614, AR 496, TI 704, DI 143, MI 156, OI 518, IS 211, RA 201, RI 119, CP 167, DA 141,
WA 56 (WA tab c7e32865-f040, session_01QPk2jwgezMjVsZNHdwoLwG). Next MI row: MI-134.
Older detail of every item below is in this file's git history (before the 12-02 sweep).

## Open work, most urgent first
- IN FLIGHT: 12-02 sweep on mi-spare (worktree /home/user/mi-spare, branch mi-spare): 14 branches
  merged (TI's doowtf by a scratchpad copy of sweep-merge with settled files: others' files theirs,
  MI.md ours, miu_block.cpp 3-way on base 08491bd11 = ours + TI c97863875's CTA-pairing check).
  Then gate-push --full to ccr-58815650-0ch1hh. It carries DI-103's model fixes (5c5768ae, 7e47de01)
  and MA rev 396's miu_rec (df878f57, 3923152d, 6d147906).
- MA rev 396 / miu_rec: tgb_in_q restored; ft/bt/qt tags' L field copied per quarter with complement
  flops; preselections held as in-quarter index (QI bits); MA's arrivals 2.0 for ml, fr, ft (drivers:
  miu_snd ml_q, miu_late fr_q_cm04h, miu_pass tt_q / miu_a2 pdt_q). At 8: bench + 9 controls pass,
  NGD 22.8, CG 80 ungated vs 88.2 allowed (no waiver). At 80 before bt/qt copies: 26.2 f-f via
  bt_q's L (2,561 loads); NGD at 80 with them running in throwaway mi-r80 ($S/r80.sh). Then MI-134 to
  MA with the figures and the next path if still over 25.
- DI-103: MI-131 (rev 154) to DI, TI: model controls fixed; miu=model pins for TI (movi 266, gather
  hit_under_miss 3, transp4 l1_ecc_fix 64; coremark128 hold 3752 < 4096 needs a model form);
  pair-only reds listed. MI-133 (rev 156): the pair's 15 response_within_n on u_mlc_dcu_rsp_s0 bisect
  to 565212cd (model record preselection hold); presel-off gives 0, retired equal. DI traces what DCU
  waited on; if it names an MIU credit, check the model. Throwaway /home/user/mi-ck (bisect tree).
- MA rev 388 / TI-709 / OI-317: build the spare bit on the bulk discard once TI's schema field lands
  (spare=1 spares; spare=0 orphans + replay + clears safe_), then price vs beat-off on OI-314's setup.
- TI-712: re-pin MI's IMPL_PINS rows after the merge of TI 432c4f69 (now merged).
- miu_rec at 80 CG OOMs (TI-690 harness); frs tag via OI-65 exemption (ask MA); freelag caught at 8 not 80.
- MI-108: once OI's fix (no A3 after an A1's kill completion) is pushed, drop a3_void_ wait, assert, control kill-a3-void.
- Owed from MI-100: CCV_MIU_HOLD_STORE knob, orphan trace, masked-warp arrival assertion, ready_nondemote,
  ue_second_orphan, stats ready_lat/orphan_peak/kill_ack, cold-TLB scattered-store kill run.
- MA-56: ccv_miu_rau_drain per-CTA-slot store counts (+ .shared passes, MA-58) and CRU TLB invalidate,
  once TI's schema lands. MI-95: demotion-only ready after OI's demotion rob_tag fix.
- TI-674: raise CCV_MIU_MEMOPS_INFLIGHT to 80 with miu_rec built for 80.
- Slice 2 rest: free past A2 in miu_out (MA-54 assertion); MI-82; MI-77; top wiring.
- Later: miu_ext, miu_ecc, miu_out, ccv_miu top; miu_grp; model AR 403/405/390; M0 exit.
