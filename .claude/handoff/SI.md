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
- SI tab node 9785b528-4b5f, rev 59 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-30. SA tab rev 79 read, TI tab 941.
- Closed with SA: P13 (re:SI-30, rev 58-59; SA rev 78-79: cnt stays 24.4
  NGD with h = 3, the ratchet holds it; raise a row before widening it).
  P14 accepted (SYU tab rev 156). cfree loop SIGNED (SA rev 77; in p4's
  ccv_syu.feedback.json, control ANS_NOFRSV).
- TI-954 (TI rev 941): SI-27 and SI-30/SA-32 landed (fcfa1f61f,
  5cd82da25). SA-31: TI's swap commit takes rtl/syu/ccv_syu.sv with
  links.json's boundary flops and params/bist.json rows; SI names syu_bar's
  two macros (u_bar.u_pipe.g_rf[0..1].u_rf, ccv_common_rf_1r1w, W 256,
  D 32, clock u_pipe.u_acg's gated rf_clk) once the bench passes. The top
  cannot be on SI's branch alone: gen-params and check-skel refuse an RTL
  top with links.json's no_flop "all" (AR rev 287 (1)).
- Nit for IN: gate-scope.py's sim/syu/ comment predates rtl/syu/.
- Bookmarks: AR 593, OA 735, IS 250, TI 941, SA 79, IN 125, OI 641, CP 191,
  RA 252, RI 179, MA 647, MI 256, DA 157, WA 233, WI 165, PI 99, SW 60,
  FA 147, SI 59, SYU 158, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
0. Pushed: P13 at 8a32d975b. S19's pieces without the top (P14 model,
   ans's cqn port and ANS_NOFRSV, renamed ports, top bench sources,
   run-rtl's top section guarded on ccv_syu.sv): branch si-s19 in p3.
1. Hand ccv_syu.sv and ccv_syu.feedback.json to TI (p4, s19-top-wip, the
   two files only on top of the pushed branch; gate-scratch/SI), answer
   TI-954 with the macros. After TI's swap: run-rtl's top section runs
   (bench passes in p4: 134 traces, 0 mismatches, all 9 top mutants
   caught); check-sv-hosted with the RTL top.
2. S19 remainder: top_tb --cg; ungated flops vs SYU's 2%; IN row for
   ccv_syu's cg/ngd units.
3. M0 with P13+P14 (scratchpad/m1): S1 79/79 under stub, model, P14 off,
   P13 off; stub->model +0.641%; P14 and P13 +0.000% (no S1 kernel makes
   a timed or monitor wake, none completes 2+ phases in a report); cm32
   1859788 both, 0 CHECKs. cm128 not rerun.
4. Scratch (never merged or pushed): worktrees p2 (si-p6), p3 (si-s19),
   p4 (s19-top-wip), cgbase under /tmp/claude-0/s/112701974709/scratchpad.
   p4 cannot regen or pass check-skel's port dump (ccv_syu.sv, above).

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
