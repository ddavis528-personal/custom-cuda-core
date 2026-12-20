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
- SI tab node 9785b528-4b5f, rev 49 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-25 (syu_bar unit budgets; SA ruled as proposed, SA tab rev 68).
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
-1. Main tree: 2df983f34 pushed (P11, P12, the p split; full gate pass).
   The gate on 75cfee822 (si-p6 with the L23 renames, the kill at X, the
   syu_bar parent) failed only check-ngd: syu_bar had no timing unit. Fixed
   in si-p6 (SI/bar-pipe.md, "syu_bar's unit"): test/syu/ngd-units.json,
   rtl/syu/syu_bar.ngd.json; sibling outputs required 3 (SA ruled re:SI-25,
   SYU rev 140; live_o at 9, its receivers at 9); copies mwf (pipe), xhs (cnt),
   smk_k (cnt, 256 flops), lnz_k (row), min_q keep (pipe); front's fxio_o
   (id one-hot) and row's own fxwr/fxslr/fxidr copies. Flattened syu_bar
   23.2 / in 21.3, units clean. Then merge si-p6 to main, lint -q, gate-push.
   Run lint-rtl.py -q before every merge to main.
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
3. Done: syu_bar_pipe (1f1ee28e2; SI/bar-pipe.md): bench, 5 mutants, its
   units; pipe 21.7 NGD, cnt 23.2 (pending count as two halves), front
   23.8 (fxc); check-cg clean on all three (cnt's C1 under its waiver).
4. Done in p2 (si-p6, not yet merged to main): the kill at X
   (SI/bar-pipe.md, "Kill at X"). Front's fxa_o (fx valid after the kill
   landing now; FrontRec v3 xa_v; mutant FRONT_FXARAW) is cnt's, row's and
   pipe's fx valid in the parent; pipe's bhold leaves out a kill landing
   now (kmask is front's lagging flop), and its bench checks bhold and
   requires kill_x; tests kill-at-x-0..2. Front 23.9 NGD, pipe 21.7, both
   CG-clean; run-rtl all passed (38 mutants); run-tests all passed.
5. Done in p2: the syu_bar parent (rtl/syu/syu_bar.sv, wiring only) and
   its bench (test/syu/syu_bar_tb.sv, bartop_tb.cpp; cg-build.sh syu_bar):
   only front and the kill from the trace, every net between the units
   their own; complete's and default's three copies agree. 59 traces,
   689047 checks, 0 mismatches; controls BAR_OWNSWAP (parent wiring),
   ROW_NOTHERM, CNT_NOMORE, PIPE_NOW2 all caught. Not a check-cg unit
   (nothing instantiates it yet). Next: the SYU top (ccv_syu with front,
   bar, ctx, ans) when SA's S-n says so.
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
