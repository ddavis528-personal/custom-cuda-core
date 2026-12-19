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
- SI tab node 9785b528-4b5f, rev 28 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-14 (SA: syu_ans under SI-13's ruling).
  SA ruled it all at SYU tab rev 118 ("SI-14's amendments"; SA rev 52), and
  rev 116's P5 wait bound (SA rev 51). All built: si-p2 merged at 63e9c6ac0
  (detail SI/ans.md). Write re:SI-14 (close-out, not rung) with the push.
  SI-13 answered by SYU rev 114-116. SI-12 (OI; TI/SA FYI): SA-23's directed
  kernels stop at the first BAR_INIT in the OOE model (serial 9 on R via
  exec_rcu), need OI-424's kind 7 sender; repro scratchpad/dk (run.sh;
  --cycles 80000, CCV_RAU_IMPL=model CCV_RAU_DEMOTE=mlc). SI-11 (SA, TI):
  TI's SYU batch merged (07f555c36/97904555f). SI-10 done by IN (IN-133).
  SI-9, SI-7, SI-6, SI-3, SI-1 closed; SI-2 closed by TI-877.
  Open with IN: SI-4 counts -- tell IN 48 tests, 32 controls, census 57/57 +
  21/21 after this push. Nit for IN some time: gate-scope.py's sim/syu/
  comment (and its sim/syu/rtl-wip/syu_ctx.sv map) predate rtl/syu/.
- Bookmarks: AR 589, OA 709, IS 248, TI 918, SA 52, IN 117,
  OI 639, CP 191, RA 240, RI 166, MA 595, MI 236, DA 155, WA 210, WI 146,
  PI 83, SW 50, FA 79, SI 28, SYU 118, Conventions 24. Merged SWEEP source
  782156840 (current per notice.py fresh) and SA's branch at d8b9957e5.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
-1. Push 63e9c6ac0 (gate-push, CCV_JOBS=2), then re:SI-14 in the SI tab and
   re:SI-4 counts to IN (ring IN). syu_ans: rtl/syu/, unit syu_ans in
   test/syu/cg-units.json, check-ngd 23.0, check-cg pass (11 of 11.3,
   six credit waivers), bench 67 traces exact, 7 mutants. SI/ans.md.
0. Next Phase 2 module: syu_front, then propose syu_bar's split in a row for
   SA. Spec SYU tab (doc DJeg9Hh8rkPDecq4hrAz35, node 1f8b4472-68c1).
   front owes ans: kmask/kep from its kill boundary flop, frsv (take flop),
   fhold, each at arrival <= 3 (syu_ans.ngd.json); bar owes xr, mt, mkn,
   mkm, maux, bhold likewise.
1. Directed kernels (SA-23): wait on OI (SI-12). When rung, merge OI's tip,
   rerun the 3 kernels (scratchpad/dk/run.sh), report to SA and TI, with
   P5's waits (SYUSTATS p5_wait_*).
2. M0 still needs: the directed kernels; area reported (flops=,
   area_rf_bits= on the SYU summary line). M0 cycles: SI-7 (S1 bar
   +0.019%; wait reported apart, overhead 58 over the requested sleep;
   scratchpad/cmrun; cm128 needs ~7 GB a run, never beside check-cg).
3. Scratch (never merged or pushed): worktree p2 (branch si-p2, merged),
   ti-main, ti-cru, ti-twake under /tmp/claude-0/s/112701974709/scratchpad.

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
- SI/ans.md: syu_ans's structure, numbers and tools (S16, SI-14).
- SI/rtl-checklist.md: the RTL rules as SI applies them.
