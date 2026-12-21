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
- SI tab node 9785b528-4b5f, rev 60 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-30. SA tab rev 79 read, TI tab 941.
- Closed with SA: P13 (re:SI-30, rev 58-59; SA rev 78-79: cnt stays 24.4
  NGD with h = 3, the ratchet holds it; raise a row before widening it).
  P14 accepted (SYU tab rev 156). cfree loop SIGNED (SA rev 77; in p4's
  ccv_syu.feedback.json, control ANS_NOFRSV).
- TI-954 (TI rev 941): SI-27 and SI-30/SA-32 landed. Answered at SI rev
  60 (staged top, bench, macros). An RTL top cannot sit in rtl/syu/ on
  SI's branch alone: gen-params and check-skel refuse it while links.json's
  no_flop is "all" (AR rev 287 (1)), hence test/syu/top/.
- Bookmarks: AR 593, OA 735, IS 250, TI 941, SA 79, IN 125, OI 641, CP 191,
  RA 252, RI 179, MA 647, MI 256, DA 157, WA 233, WI 165, PI 99, SW 60,
  FA 147, SI 60, SYU 158, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
0. Pushed (main b26fd117e): P13 (8a32d975b), S19 without the top
   (a3b62f3e8), and the top staged in test/syu/top/ (952222d69); syu_rtl
   runs the top bench from it. TI-954 answered (rev 60, rung "next"):
   TI's swap git-mv's the staged pair into rtl/syu/. SI/s19.md, last section.
1. Waiting on TI's swap. Then: check-sv-hosted with the RTL top; S19
   step 4 (ungated flops vs SYU's 2%); step 5 (IN row for ccv_syu's cg/ngd
   units); top_tb --cg.
2. M0 with P13+P14 (scratchpad/m1): S1 79/79 under stub, model, P14 off,
   P13 off; stub->model +0.641%; P14 and P13 +0.000% (no S1 kernel makes
   a timed or monitor wake); cm32 1859788 both, 0 CHECKs. cm128 not rerun.
3. Nit for IN: gate-scope.py's sim/syu/ comment predates rtl/syu/.
4. Scratch (never merged or pushed): worktrees p2 (si-p6), p3 (si-top),
   p4 (s19-top-wip), cgbase under /tmp/claude-0/s/112701974709/scratchpad.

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
