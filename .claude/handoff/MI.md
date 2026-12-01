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
MA 323, OA 566, AR 458, TI 668, DI 130, MI 114, IS 201, OI 492, CP 160, RA 177, RI 108, DA 138;
MIU spec tab rev 280. Next MI row: MI-92.

## Open work, most urgent first
- MI-92 (rev 115, rung MA): MI-91's take waits on MA's yes to the strict pass gate
  (miu_pass !used && ge2; (a) dropped, NGD). 8a0c2acd on mi-dev and gate-scratch/MI, ungated;
  on yes: scoped gate-push. MA's rev 324 budgets are in that commit.
- miu_rec split WIP on local branch mi-rec (61504d18): miu_snd per MQ entry, miu_rec rewritten,
  lint clean; next test/miu/rec_top.sv, adapt rec_tb.cpp (NF 8, NE entries, mark lag), miu_snd
  units, MI row to MA.
- MI-91 (rev 114, rung to MA): MI-52's take built, bdc0c6cf on mi-dev and gate-scratch/MI, UNGATED.
  Waits on MA's budgets: miu_a2 pv/fmb/fmc arrival 0, miu_lead fmb/fmc required 0, miu_pass
  used_cm01h arrival 5.8. Once MA writes them (or rules otherwise): rerun check-ngd on miu_a2,
  then gate-push (scoped). Departures from rev 224 are in MI-91 (2): no 2:1 on lsi, ud decoded
  after flops, a2's pass as a 7th way, fm copies. miu_a2 nh was 25.00 pre-pass (mapper +-0.2).
  NGD path tracer: scratchpad ngdpath.py / ngdtrace.py (CCV_KEEP_UNIT_BUILD=1, build/ngd/u_<unit>).
- MI-90 (rev 113) answered RI-79 (miu_rec cold 1,986/1,966 MiB; TI's heavy-units entry 703ba79b
  is the fix), OI-291, OI-290; notices sent to OI and RI.
- MA-51 / MI-51: records 72 vs 80 at the final point (ROB 64, PHYS 255 with K4 padded to 256, top
  row held, RS 80/80, N-b off, option B, MSHR 128) once OA 564's b39bd663 reaches a branch; quote
  streamx2 as a range; answer OI-290, OA 566, MA rev 318.
- MA-52 (A) / TI-661: the model reads only lead_req_id (DI-91 drives it now); ring TI for step 2.
- Slice 2 remaining: re-ask A2 end (miu_lead/miu_a2 take miu_pass candidates); miu_rec split (send
  state per MQ entry, failure ports 12 -> 8); free past A2 in miu_out with the MA-54 RTL assertion;
  MI-82 cmpl credit depth 4; MI-77 miu_late promise.
- Retire CCV_MIU_FREE_AT_SEND once TI lands MA-54 (TI-662/663 in TI's branch).
- Next sweep: merge TI 8664d46a and anything new (tools/sweep-merge.sh).
- Arms: P288 = scratchpad/params-p288.json. Throwaway worktrees only.
- Later: miu_ext, miu_ecc, miu_out, ccv_miu top; miu_grp lines + lost flag; model AR 403/405/390, M0.

## Pushed
- ccr-58815650-0ch1hh at d2b74a41 (full PASS, daily sweep 11-30: slice 2 so far, MI-87 re-ask
  with x_wait, hitq c06 gated, 7 branches merged).
