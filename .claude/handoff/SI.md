# SI handoff (SYU implementation)

Session session_01QPk2jzUf11xe4Q52fzmYta. Branch `ccr-7261ed1e-8hpg29` (core;
merged SA's ccr-13f59c41-m4vsz5 at e31060c, merge commit 5d2ab64). Brief:
docs/syu-impl.md (SA); spec docs/design-snapshots/syu-spec.md (SYU tab rev 96;
the live doc, now rev 118, wins). Started by Daniel 2026-12-17. Session home installed and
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
- SI tab node 9785b528-4b5f, rev 36 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-18 (SA: syu_bar split). SI-17 (SA, agreed at SA rev 55): syu_front's rulings
  (credits a cycle late, forced; credit outputs required 20; inputs 0/3.0;
  depth restructure; CG-3 waiver on the queue valid bits). SI-16 closed by
  S17. SI-14 ruled at SYU rev 118; write re:SI-14 (close-out, not rung) with
  the push. SI-12 (OI; TI/SA FYI): SA-23's directed kernels stop at the first
  BAR_INIT in the OOE model, need OI-424's kind 7 sender; repro scratchpad/dk
  (run.sh; --cycles 80000, CCV_RAU_IMPL=model CCV_RAU_DEMOTE=mlc).
  Open with IN: SI-4 counts -- after the push tell IN 49 tests (+3
  front-only), 34 controls, census 57/57 + 21/21, units syu_ctx, syu_ans,
  syu_front. Nit for IN: gate-scope.py's sim/syu/ comment predates rtl/syu/.
- Bookmarks: AR 589, OA 709, IS 248, TI 918, SA 55, IN 117, OI 639, CP 191,
  RA 240, RI 166, MA 595, MI 236, DA 155, WA 210, WI 146, PI 83, SW 50,
  FA 79, SI 36, SYU 124, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
-1. The main tree's gate-push of be47da292 (log
   /root/ccv-logs/job-gate-push-20261219-202051-26834.log): on pass, re:SI-14
   and re:SI-4 (ring IN). Then merge si-p6 (scratchpad p2, cfedcb5cf + the
   handoff) into the main tree, notice.py fresh, gate-push again.
0. syu_front done on si-p6 (SI/front.md); SA agreed SI-17 (SA rev 55;
   re:SI-17 rung). syu_bar's split is SI-18 (SI tab rev 36, rung next):
   wait for SA's ruling (brief SI/bar-brief.md). Then
   cm32/cm128 under the model for SI-17 (1) (cm128 ~7 GB, never beside
   check-cg). Next module: syu_bar, and its split proposal for SA; bar owes
   front chk/mla/mlsl/xhold and ans xr/mt/mkn/mkm/maux/bhold at arrival <= 3.
1. Directed kernels (SA-23): wait on OI (SI-12). When rung, merge OI's tip,
   rerun the 3 kernels (scratchpad/dk/run.sh), report to SA and TI, with
   P5's waits (SYUSTATS p5_wait_*).
2. M0 still needs: the directed kernels; area (flops=, area_rf_bits= on the
   SYU summary line). S1 under the model +0.672% over the stub (wait's sleep).
3. Scratch (never merged or pushed): worktrees p2 (si-p6), ti-main, ti-cru,
   ti-twake under /tmp/claude-0/s/112701974709/scratchpad.

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
- SI/ans.md: syu_ans's structure, numbers and tools (S16, SI-14).
- SI/bar-brief.md: syu_bar's spec and model, condensed (for SI-18).
- SI/front.md: syu_front's structure, numbers and tools (S17, SI-17);
  SI/s17.md, S17 condensed.
- SI/rtl-checklist.md: the RTL rules as SI applies them.
