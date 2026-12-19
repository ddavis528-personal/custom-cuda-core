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
- SI tab node 9785b528-4b5f, rev 38 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-18 (SA: syu_bar split), ruled by S18
  (SYU tab rev 126; S18 condensed in SI/bar-brief.md and scratchpad
  bar/s18.md); re:SI-18 posted and rung (rev 37). re:SI-14 (close-out) and
  re:SI-4 (counts at be47da292, rung IN) posted at rev 38. SI-17 agreed (SA
  rev 55). SI-12 (OI; TI/SA FYI): SA-23's directed kernels stop at the first
  BAR_INIT in the OOE model, need OI-424's kind 7 sender; repro scratchpad/dk
  (run.sh; --cycles 80000, CCV_RAU_IMPL=model CCV_RAU_DEMOTE=mlc).
  Nit for IN: gate-scope.py's sim/syu/ comment predates rtl/syu/.
- Bookmarks: AR 589, OA 709, IS 248, TI 918, SA 56, IN 117, OI 639, CP 191,
  RA 240, RI 166, MA 595, MI 236, DA 155, WA 210, WI 146, PI 83, SW 50,
  FA 79, SI 38, SYU 126, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
-1. be47da292 pushed (SCOPED PASS). SWEEP 64be2e6ad merged in the main tree
   (e6dd60eb3) and p2 (f589c8f24). Next: commit si-p6's row work, merge
   si-p6 into the main tree, notice.py fresh, gate-push; then re:SI-4 counts
   to IN again (50 tests, 35 controls, census 58/58 + 22/22; units syu_ctx,
   syu_ans, syu_front, syu_bar_row) and a row for SA on syu_bar_row.
0. syu_bar (S18): three units, build order row, cnt, pipe. Row done on
   si-p6 (SI/bar-row.md): bench exact, 5 mutants, check-ngd and check-cg
   pass without waivers. Report to SA: the port design, 2,632 flops
   (512 rv_k copies for NGD-7, S18 estimated 2,100), leads, and new inputs
   (front's o1k, fxis/fxgu; pipe's mnxf). Then cnt, then pipe; one syu_bar
   bench asserting complete's three copies agree.
1. P8 is in the model; front drives xr (S18). cm32/cm128 under the model
   (cm128 ~7 GB, never beside check-cg); report to SA if either moves >0.2%.
2. Directed kernels (SA-23): wait on OI (SI-12). When rung, merge OI's tip,
   rerun the 3 kernels (scratchpad/dk/run.sh), report to SA and TI, with
   P5's waits (SYUSTATS p5_wait_*).
3. M0 still needs: the directed kernels; area (flops=, area_rf_bits= on the
   SYU summary line). S1 under the model +0.672% over the stub (wait's sleep).
4. Scratch (never merged or pushed): worktrees p2 (si-p6), ti-main, ti-cru,
   ti-twake under /tmp/claude-0/s/112701974709/scratchpad.

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
- SI/ans.md: syu_ans's structure, numbers and tools (S16, SI-14).
- SI/bar-brief.md: syu_bar's spec and model, condensed (for SI-18).
- SI/bar-row.md: syu_bar_row's structure, ports, leads, numbers (S18).
- SI/front.md: syu_front's structure, numbers and tools (S17, SI-17);
  SI/s17.md, S17 condensed.
- SI/rtl-checklist.md: the RTL rules as SI applies them.
