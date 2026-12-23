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
- SI tab node 9785b528-4b5f, rev 76 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-37. SA tab rev 90 read, TI tab 952.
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
- Bookmarks: AR 610, OA 735, IS 250, TI 963, SA 99, IN 154, SW 71, OI 641, CP 191,
  RA 252, RI 179, MA 647, MI 256, DA 157, WA 233, WI 165, PI 99,
  FA 147, SI 70, SYU 172, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
0000. SI-37 (SW-18: SYU's 2% 65 over under Daniel's count, IN 8095ebff6,
   68 with TI's reset stage; holds TI's branch and mine). SA agreed (SA tab
   rev 99, replacing SA-35). (1) DONE eecc26bf4 + a41047b4c: top bench
   rotates each trace's kill epochs, kd_ep/kd_km DCGE 100%, waiver removed
   (-34); seam check + control epoch-norot caught. (2) DONE (committed after
   a41047b4c): tw_q/mw_q in syu_ctx's gate, ev led by ccv_syu's
   twake_dec/mwake_dec (the decode tw_hit/mw_hit load); -2 a slice, -64.
   Model: P5's clocked set takes the wake's stage 1 (p5Leads), or the top
   bench sees fet_rel 2 cycles off. Figures for SA: slice gate 319 flops,
   DCGE c0 99/99, c31 100/100 (idle: never enabled, as before); ctx
   flop-flop 19.8 -> 21.1 (c0), in-flop 20.5 -> 21.8, twl/mwl 2.9, tw_cb03h
   17.1 -> 17.3; ccv_syu 4.7 unchanged, 117 flops; S1 79/79 172778 -> 172778
   (+0.000%); NOWLEAD, TOP_WAKE1STAGE, TOP_QSC_NOWAKEBIT, epoch-norot caught.
   Total -98 against 68 needed. Next: gate-push, report to SA (re:SA rev 99),
   ring SA/SW/TI. Patch 0002 for TI must be regenerated on the new
   cg-waivers.json (kd_ep entry gone).
000. TI-976: SYU's block reset stage goes in TI's one CCV_RST_LAT push as
   three git-am patches, .claude/handoff/SI/rst-stage/ (0001 stage, 0002
   its three unmarked CG-1 waivers + comment, 0003 top bench's 2 reset
   ticks); they apply to gate-scratch/TI-rst2 76056d014, lint 0. My own
   gate of the stage went red: RST-2 ccv_syu_w (the wrapper's repeaters at
   cycle 1 until TI's stages) and CG-1 (the stage took the allowance of 7;
   SA rev 89: waive, never charge). So faadcbd6a/c458584bb are withdrawn,
   kept only on local branches si-rst-stage, si-rst-patch. SI tab rev 74-75.
   After TI's push lands: merge it, run test/syu/run-svh.sh.
   IN-171: L22 fixed (cef6227cf, merged at c8f5221cb).
   SA rev 96: (c) CLOSED (FIFO stays 9, QD 8). (a) and (b) committed
   4545b2b9f (syu_top_cru_rsv; entries' why). Harness for the K proof:
   scratchpad/fvans (fv_ans.sv, prove.sh), not in the repo.
00. AFTER TI's swap lands (TI-974: TI-syutop3 9a1f37c3a holds b142d8254
   and IN's c1e7db5e2, lint 0; it gates after TI's CCV_RST_LAT gate), ahead
   of other SYU work (SA rev 93, answered at SI rev 70): merge the swap,
   run test/syu/run-svh.sh, then in rtl/syu/ccv_syu.sv
   (a) add to the why of the three feedback entries: "the loop's claim is
       exactness, held by the compare; the assert is the overflow backstop";
   (b) add syu_top_cru_rsv (scratchpad/s19/rsv.diff: cfree + cfcr <=
       CCV_CREDIT_DEPTH; ANS_NOFRSV trips it, the unmutated design passes),
       and make it the cfree entry's assert: SA ACCEPTED (SA rev 94), with
       ANS_NOFRSV as its control.
   (c) SA rev 94: before SA sizes the FIFO, prove under the formal flow the
       smallest K with cqn <= K on syu_ans, assuming only ans's inputs;
       report K and the proof depth. If K < 8, S16 takes K+1 slots and SI
       shrinks the FIFO (QS); if the proof does not close, it stays at 9.
   A change to syu_front.sv or ans runs most of the gate, about 5 h at
   CCV_JOBS=2. gate-wait's 2 h limit counts from the job's start: watch
   the job log for CCV-JOB-EXIT instead.
0. PUSHED b8af43500. SA (rev 89) and AR 599 accept P15; nothing more asked.
   TI rebuilt the swap on it: b94fe229e, gate-scratch/TI-syutop3 (checked:
   SYU's files move unchanged). Its gate waits on IN's in-waketap push
   (WAKE_TAPS, the kill_warp_mask list) and rzr9cy (heavy-units). When the
   swap lands: merge it, run test/syu/run-svh.sh in main. Answered at SI
   rev 67 (re:IN-157, re:TI-965).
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
