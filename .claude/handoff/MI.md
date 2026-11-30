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
MA 316, OA 565, AR 456, TI 656, DI 127, MI 109, IS 201, OI 490, CP 160, RA 168, RI 105, DA 138;
MIU spec tab rev 280.

## Open work, most urgent first
NOW. Slice 2 RTL in worktree /home/user/mi-rsp (branch mi-rsp off 5c5ac633; generated dirs
copied from mi-wt, never commit them). Ungated commits there (gate-scratch/MI holds up to fc4926d6):
0013a7bb model later free; 14d34d1d miu_ids line (pushed via 5c5ac633's line? no: 5c5ac633 is
the slice-2 pass bit/tag; the line is 14d34d1d, ungated); 65d1ffae miu_rsp two-level R1 read;
fc4926d6 model reask_q_hw; 0d938df1 miu_rsp.ngd.json (MA rev 316: arrival 2.0 on he/hd/hv/hp/hs/
a1/hi, in-flop 23.8 worst; NGD passes); e499e074 model MA-54 free-cycle assertion (control
free-early) + MI-85 re-ask progress (control reask-lose), 134 kernel runs clean; c5b9848a MI-85
RTL: miu_ids pending bit per req_id (rk keep, per-quarter round-robin offer xv/xi/xl/xt, xg/xc/
xd/xm handshake; asserts rk_live, rl_pend, pn_free, x_prog 256; controls lose, starve, norr) and
miu_pass class ri above rf (cr/ci on the candidate, xm on a TLB miss; controls xorder, xmask).
Uncommitted after c5b9848a: miu_ids NGD fix (one-hot reference ro_q + ab_q mask, row read a
cycle after the pick, output flops xvo/xio); first measure was flop-flop 28.4, flop-out 4.6.
- Measuring (b8i80c722): check-ngd/check-cg --unit miu_ids and miu_pass -> scratchpad
  ngd-ids/cg-ids/ngd-pass/cg-pass logs. Fix, commit, gate-scratch send.
- Then MI-87 row to MA: MA-54 model assertion + control done (RTL assertion lands with the free
  generator, miu_out); MI-85 built as pending bit per id (160 flops), per-quarter offer, bound:
  offer launched within 256 (x_prog), each id within QN x 256 by the round robin -- ask whether
  that bound suffices; model re-ask high-water 1 (rope, streams), 0 on coremark; 73 runs clean.
  The A2 end (held id instead of pid, no take, xc/xd per quarter) lands with the pass launch in
  miu_lead/miu_a2 (not wired yet). MI-86 budgets written. Ring MA.
- Then merge mi-rsp into mi-dev (merge commit; never the copied generated dirs), gate-push.
- miu_rec split (send state per MQ entry 40 with request stages; records proper + MA-51 payload
  copy; failure ports 12 -> 8, record needs no sent). Free past A2 in RTL with miu_out.
- MA-52 (A): TI-660 step 1 (gate-scratch/TI-leadreq f4bfca92) lands once DI drives it; then the
  model reads lead_req_id, miu_rsp's id read at R1; ring TI for step 2.
- MI-82: cmpl credit depth 4, zero-credit assertion in miu_out.
- Slice 2 still open: promise in miu_late (MI-77), miu_rsp id-read route, MI-51 records 72 vs 80.
- Keep CCV_MIU_FREE_AT_SEND until TI lands MA-54, then retire it (MA rev 314).
- Next sweep: merge TI 7aea73b4, DI 72c239ad + new; tools/sweep-merge.sh.
- Arms: P288 = scratchpad/params-p288.json (P255 cannot build). Throwaway worktrees only.
- Later: miu_ext, miu_ecc, miu_out, ccv_miu top; miu_grp lines + lost flag; model AR 403/405/390, M0.

## Pushed
- ccr-58815650-0ch1hh at 5c5ac633 (SCOPED PASS 11-30, miu_ids pass bit/tag); last full PASS d219a6c2.
