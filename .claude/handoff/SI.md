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
- SI tab node 9785b528-4b5f, rev 80 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-38. SA tab rev 90 read, TI tab 952.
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
- Bookmarks: AR 610, OA 735, IS 250, TI 976, SA 102, IN 154, SW 76, OI 641, CP 191,
  RA 252, RI 179, MA 647, MI 256, DA 157, WA 233, WI 165, PI 106,
  FA 147, SI 70, SYU 172, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
00000. TI-976 CLOSED: TI's CCV_RST_LAT push 2765f5b60 (SWEEP source
   40eaa31b4) merged at f0e53c00c and pushed as aabfcac47 (SCOPED PASS
   40/40); run-svh on it PASS (79 runs, 0 divergences, controls msg,
   shadow late, flip caught); answered re:TI-989 at SI rev 80. The patches
   in .claude/handoff/SI/rst-stage/ are applied; local si-rst-stage and
   si-rst-patch are history only. Waiting: SWEEP-20 (SW), whose count with
   IN's 8095ebff6 closes SA-35 (expected 401 <= 431.4).
0000. SI-37 DONE, pushed 462372adc; SI-38 CLOSED (SI rev 79, 9b960d1b3
   with PI's 00f6d4c08). When 8095ebff6 reaches a SWEEP source, merge it
   and run check-cg's block count for SYU to confirm SW's figure.
   IN-171: L22 fixed (cef6227cf, merged at c8f5221cb).
   SA rev 96: (c) CLOSED (FIFO stays 9, QD 8). (a) and (b) committed
   4545b2b9f (syu_top_cru_rsv; entries' why). Harness for the K proof:
   scratchpad/fvans (fv_ans.sv, prove.sh), not in the repo.
00. DONE: TI's SYU swap landed (bd1a4b5d4, in SWEEP source 40eaa31b4);
   SA rev 93/94 items (a) entry whys and (b) syu_top_cru_rsv are 4545b2b9f;
   (c) closed at SA rev 96 (FIFO stays 9). P15 pushed b8af43500, accepted.
1. Standing rules from SA (rev 89): a new ungated flop is gated or waived,
   never charged (margin 2.4); ans past 25 -> split kq_o per group. AR 599:
   arrival 9 rests on WA-42; fallback (2c) flop kill_warp_mask, ACK_BOUND 9.
2. Measured with TI's swap in scratch p6: SYU 2% 429 / 431.4 allowed;
   check-ngd SYU findings only IN's four; run-svh 79 runs PASS, controls
   caught (only with the swap: before it the shim is the boundary register).
3. M0 with P13+P14 done (scratchpad/m1); P15 keeps the model unchanged.
4. Scratch (never merged or pushed): p6 = TI's e85d7eb5a + SI's files
   (other blocks' units *.off); p2, p3, p4, cgbase.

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
