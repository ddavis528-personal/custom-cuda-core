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
- SI tab node 9785b528-4b5f, rev 61 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-32. SA tab rev 79 read, TI tab 941.
- Closed with SA: P13 (re:SI-30, rev 58-59; SA rev 78-79: cnt stays 24.4
  NGD with h = 3, the ratchet holds it; raise a row before widening it).
  P14 accepted (SYU tab rev 156). cfree loop SIGNED (SA rev 77; in p4's
  ccv_syu.feedback.json, control ANS_NOFRSV).
- TI-954 (TI rev 941): SI-27 and SI-30/SA-32 landed. Answered at SI rev
  60 (staged top, bench, macros). An RTL top cannot sit in rtl/syu/ on
  SI's branch alone: gen-params and check-skel refuse it while links.json's
  no_flop is "all" (AR rev 287 (1)), hence test/syu/top/.
- SI-31 (IN, rev 61): check-cg's child_resets takes only cg units, so
  ccv_syu's unit fails RST-1 on u_bar's rst_n; probe (child_resets +
  syu_bar) passes. SI-32 (SA, rev 61): gating of ccv_syu (signs (2), (3)).
- Bookmarks: AR 593, OA 735, IS 250, TI 941, SA 79, IN 125, OI 641, CP 191,
  RA 252, RI 179, MA 647, MI 256, DA 157, WA 233, WI 165, PI 99, SW 60,
  FA 147, SI 61, SYU 158, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
0. Pushed: P13, S19 without the top, the top staged in test/syu/top/
   (syu_rtl benches it), and e8d13f485: tw/mw stage 2 gated on stage 1
   (no ungated masks) plus test/syu/top/swap.patch (ccv_syu's cg unit + 3
   waivers) for TI's swap commit to git apply. SI/s19.md, last section.
1. Waiting: IN's SI-31 (check-cg RST-1 through the wiring-only syu_bar;
   rung "next"), then TI's swap (re:TI-954 rev 60 + second, rev 61), SA's
   SI-32 signature (wake_ooe/rau lead waivers, kd CG-3 floors 26). Merge
   IN's branch when rung. After the swap: check-sv-hosted with the RTL top.
2. M0 with P13+P14 (scratchpad/m1): S1 79/79 under stub, model, P14 off,
   P13 off; stub->model +0.641%; P14 and P13 +0.000%; cm32 1859788 both,
   0 CHECKs. cm128 not rerun.
3. Scratch (never merged or pushed): worktrees p2 (si-p6), p3 (si-top),
   p4 (s19-top-wip + main + the swap simulated, uncommitted: top in
   rtl/syu, unit, waivers), cgbase under /tmp/claude-0/s/112701974709/scratchpad.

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
- SI/p13.md: P13 (k phases at once), the model, cnt/pipe, measurements.
- SI/p11-p12.md: SA's P11 and P12, what the model and RTL do.
