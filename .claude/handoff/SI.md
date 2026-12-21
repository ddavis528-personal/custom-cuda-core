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
- SI tab node 9785b528-4b5f, rev 56 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-30. SA tab rev 75 read.
- SA ruled SI-30 (rev 75): (i), SA-32 to TI (held class, the --break
  list). Answer re:SI-30 with P13's RTL (SI/p13.md) and the two output
  budgets taken under S18's rule.
- SA ruled SI-29 (rev 73): (1) killed loop signed (in p4's
  ccv_syu.feedback.json); (2) (a): ans CCV_CHECK count port, syu_top_cru_room,
  ANS_NOFRSV and FRONT_NOFRSV caught by ends-cru-room on the top bench (done
  in p4): bring the cfree entry back for SA's signature.
- SA ruled SI-28 (2) as P14 (SYU tab rev 154): done in p4 (model, top,
  TOP_WAKE1STAGE fails 42 lead checks); report S1 with and without.
- Waiting on TI: SI-27 (rev 52): barCompleted's ctaid when unbound
  (syu_initover's 2 WI-26 CHECKs). SA-32 (TI).
- Nit for IN: gate-scope.py's sim/syu/ comment predates rtl/syu/.
- Bookmarks: AR 593, OA 735, IS 250, TI 924, SA 75, IN 125, OI 641, CP 191,
  RA 252, RI 179, MA 647, MI 256, DA 157, WA 233, WI 165, PI 99, SW 60,
  FA 147, SI 56, SYU 154, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
0. P13 (SI/p13.md): verified in p2 (si-p6); commit, merge to main,
   gate-push. Then merge into p4 (local branch s19-top-wip).
1. P14 and the cfree loop in p4 (SI/s19.md, State): run-rtl in p4 after
   P13 is merged; M0 with P13+P14 (scratchpad/m1/run.sh; cm128 only with
   the gate idle); commit P14's model and the top once SA signs the
   cfree entry (lint's 43 back edges need it).
2. S19 remainder: top_tb --cg; ungated flops vs SYU's 2%; IN row for
   ccv_syu's cg/ngd units; check-sv-hosted after TI's SA-31 changes.
3. M0 with P7-P12 (934e41ce5; scratchpad/m0): S1 79/79, stub->model
   +0.641%; cm32/cm128 0.000%; flops 14308, area_rf_bits 59308.
4. Scratch (never merged or pushed): worktrees p2 (si-p6), p3, p4
   (s19-top-wip), cgbase under /tmp/claude-0/s/112701974709/scratchpad.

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
