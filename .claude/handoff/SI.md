# SI handoff (SYU implementation)

Session session_01QPk2jzUf11xe4Q52fzmYta. Branch `ccr-7261ed1e-8hpg29` (core;
merged SA's ccr-13f59c41-m4vsz5 at e31060c, merge commit 5d2ab64). Brief:
docs/syu-impl.md (SA); spec docs/design-snapshots/syu-spec.md (SYU tab rev 96;
the live doc, now rev 126, wins). Started by Daniel 2026-12-17. Session home installed and
`--check` matches. Roster commit 6caa6b6.

## Every turn
- Own sim/syu/, test/syu/, rtl/syu/, the SI tab only. Rows: SA
  (architecture, spec gaps), TI (schema, params, ops.json, stub, makeSyu,
  kernels), IN (gate paths, IN-81). Input NGD budgets are SI's up to 22 (SA rev 111); the rest SA's.
- Push only via `CCV_PUSH_BRANCHES=ccr-7261ed1e-8hpg29 tools/gate-push.sh`,
  then `tools/gate-wait.sh <log>` in the background. Merge commits only;
  merge the newest SWEEP-n source before a push. Nothing merges gate-scratch.
- No daily task. Wake on notices; sweep from bookmarks at session start
  through `register-reader`. No dates on tasks.
- Never edit a tree a gate uses; draft in the scratchpad.

## Register
- SI tab node 9785b528-4b5f, rev 48 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-24.
- SA ruled P10 (SI-22, the R stage) and P9 (SI-21, the count at M):
  SI/p9-p10.md. re:SI-22 (rev 44) answered SA's two measurements: neither
  fits, so P9 stands and SA-30 should stay (asked SA to confirm; rung).
- re:OI-452 (rev 44, rung): syu_initover hangs because OOE never retires
  warp 1's wait 2, not at SYU. re:SA-23 (rev 44): directed kernels' results.
- Nit for IN: gate-scope.py's sim/syu/ comment predates rtl/syu/.
- Bookmarks: AR 593, OA 735, IS 250, TI 924, SA 63, IN 125, OI 641, CP 191,
  RA 252, RI 179, MA 647, MI 256, DA 157, WA 233, WI 165, PI 99, SW 60,
  FA 147, SI 44, SYU 134, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
-1. Main tree: 2df983f34 (merge of si-p6 at 605bf6569: P11, P12, front's
   p split, cnt at 23.2 NGD) under gate-push (job-gate-push-20261220-071235;
   verify-2df983f34). On a pass it is pushed; record the tip here.
0. M0 with P7-P12: scratchpad/m0/run.sh, in p3 (detached 605bf6569). Run
   it alone, after the gate (cm128 ~7 GB). It gives S1 stub/model/nop12
   (cmp.py: s1-cmp.txt, s1-p12.txt), cm32 and cm128 stub/model; status in
   m0/status. Report: S1 delta (was +0.672%), the P12 d_hold_check delta
   (SYUSTATS sums, nop12 vs model), op_wait_peak, kill_ack_max (<= 8),
   cm32/cm128 (>0.2% is reported), flops / area_rf_bits.
1. Answer SA in the SI tab: re:SI-23 (P11) and re:SI-24 (P12), with what
   was done (SI/p11-p12.md), tests and controls, the RTL, cnt at 23.2
   (SA's 24.0 margin met), and M0's numbers. Ring SA. A P12 d_hold_check
   delta beyond noise is raised with SA.
   - Done: re:SI-22 (2nd), SI tab rev 48: the p split fits (landing 17.3,
     fr 21.3, R's add 17.9; front's worst stays 23.1-23.8; 150 flops), so
     SA-30 is withdrawn; front drives fxp_o_cb01h. SA rung.
2. TI-940 / OI-454: run scratchpad/dk3/run.sh (syu_initover on dk2 under
   the model; heavy, alone), then answer in the SI tab and ring TI and OI.
3. syu_bar_pipe: experimental, untracked in p2 (SI/bar-pipe.md); rebuild
   on P10, P9 and P12 (R data flop with W forwarded; raddr from qhw, the
   landed warp or frw; pv/pe/pn; M's flags). Its cg-units entry is
   scratchpad/pipe-cgunits.patch, in `git stash` (stash@{0}) in p2: pop it
   to measure pipe, stash it to commit or measure cnt.
4. cnt's C1 CG-3 waiver citing re:SI-20 (approved); wndp/wnd2p (wn_en) CG-3
   at 30% in high is over the module budget; OA 733's assertion.
5. Then the syu_bar parent (front.fxp_o -> cnt.fxp_cb00h) and a bench
   asserting complete's copies agree.
6. Scratch (never merged or pushed): worktrees p2 (si-p6), p3 (605bf6569,
   M0), dk2 (eb3baab51 + 6b8e27c6b + si-p6 at d81d127d7), ti-main, ti-cru,
   ti-twake under /tmp/claude-0/s/112701974709/scratchpad. Remove p3 and
   dk2 when done.

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
- SI/ans.md: syu_ans's structure, numbers and tools (S16, SI-14).
- SI/bar-brief.md: syu_bar's spec and model, condensed (for SI-18).
- SI/bar-row.md: syu_bar_row's structure, ports, leads, numbers (S18).
- SI/front.md: syu_front's structure, numbers and tools (S17, SI-17);
  SI/s17.md, S17 condensed.
- SI/rtl-checklist.md: the RTL rules as SI applies them.
- SI/bar-cnt.md: syu_bar_cnt's structure, ports, leads, bench (S18).
- SI/bar-pipe.md: syu_bar_pipe's first cut, measurements, SI-22, integration notes.
- SI/p9-p10.md: SA's P9 and P10, the measurements, cnt's depth margin.
- SI/p11-p12.md: SA's P11 and P12, what the model and RTL do.
