# SI handoff (SYU implementation)

Session session_01QPk2jzUf11xe4Q52fzmYta. Branch `ccr-7261ed1e-8hpg29` (core;
merged SA's ccr-13f59c41-m4vsz5 at e31060c, merge commit 5d2ab64). Brief:
docs/syu-impl.md (SA); spec docs/design-snapshots/syu-spec.md (SYU tab rev 96;
the live doc wins). Started by Daniel 2026-12-17. Session home installed and
`--check` matches. Roster commit 6caa6b6.

## Every turn
- Own sim/syu/, test/syu/, later rtl/syu/, the SI tab only. Rows: SA
  (architecture, spec gaps), TI (schema, params, ops.json, stub, makeSyu,
  kernels), IN (gate paths, IN-81). Never pick an NGD budget.
- Push only via `CCV_PUSH_BRANCHES=ccr-7261ed1e-8hpg29 tools/gate-push.sh`,
  then `tools/gate-wait.sh <log>` in the background. Merge commits only;
  merge the newest SWEEP-n source before a push. Nothing merges gate-scratch.
- No daily task. Wake on notices; sweep from bookmarks at session start
  through `register-reader`. No dates on tasks.
- Never edit a tree a gate uses; draft in the scratchpad.

## Register
- SI tab node 9785b528-4b5f, rev 16. Last minted SI-8.
  SI-1, SI-3 agreed and in the model. SI-2 closed by TI-877.
  Open: SI-4 (IN-93's syu_unit, 808cc0adb, not yet pushed). re:SI-4 rev 9
  told IN 38 tests / 26 controls + census; now 27 controls, 20 checks (the
  k-th wait check): tell IN after the push.
  SI-5 (IN, FYI: push at CCV_JOBS=2). SI-6 (TI, WI): RAU-stub wake restore,
  closed by TI-888/TI-892/TI-899 (see below).
  re:TI-892 (rev 10): diagnosed the FET stub keeping timed lanes parked
  across a demotion; TI landed the fix (2eebfbd68). TI-899 asked: merge,
  CCV_SYU_CRU default 1, twake-no-restore in SI's check-kernel section.
  All three done in 37ad57769 + the section fix; answer TI-899 after push.
- Bookmarks (2026-12-17): AR 581, OA 709, IS 248, TI 887, SA 42, IN 79,
  OI 620, CP 191, RA 240, RI 166, MA 595, MI 236, DA 155, WA 210, WI 146,
  PI 83, SW 39, FA 79, SI 1, Conventions 24. Merged SWEEP source 782156840 (461402749) and SA's branch.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/ paths later, in an SI row with IN in Needs.

## Open work, most urgent first
-1. SA's Phase 2 (SYU tab rev 107; node 1f8b4472-68c1). P1-P3 in the model
   (pushed 74d39ed44). syu_ctx (S15) drafted, merged 8f94dde8c:
   sim/syu/rtl-wip/syu_ctx.sv (+ .feedback.json, unsigned: cl/ol/kl read
   valid/slot/bpl), test/syu/{syu_ctx_tb.sv, ctx_tb.cpp, cg-build.sh,
   run-rtl.sh, cg-units.wip.json}. Local runs: copy cg-units.wip.json to
   cg-units.json (untracked; never push it until SA rules NGD: the gate's
   check-cg/check-ngd measure every test/**/cg-units.json). Work tree
   scratchpad/p2 (si-p2). Bench: 52 traces (43 unit + 9 S1 kernel traces in
   p2's build/syu/s1trace, made with build/skel-tr), 0 mismatches, 16
   coverage points; 4 mutants caught. check-cg C=0/C=31: 317 of 324 flops in
   one gate, enable 2.8 NGD, DCGE 99%/100%; 7 single ungated (allowance).
   check-ngd: flop-flop 38.0 (C=0) / 40.6 (C=31), 32.1 without fanout; M
   payload worst (mkind 38.9/40.9, mctx, kmask, mv), C2 ~28, cands ~15.
   Over 25 inside S15's one-cycle structure: SA's ruling or budgets (SI-9).
   M0 after P1-P3: S1 +0.675% (wait out +0.019%), Phase 1a 74/74, cm32
   1,858,364 both, cm128 2,338,472 both. Then: answer SA's rulings on
   SI-9, restructure as ruled, move to rtl/syu/ with IN's unit.
0. SI-8 (rev 15; TI, OI, OA, SA, WI FYI; all rung 2026-12-18 on Daniel's
   ask to make dependencies prioritise): (1) TI/OI mutual wait on sched_attr
   bit 21 (TI-862 (9) waits on OI's decode; OI-424/425 wait on TI's batch):
   asked OI decode first, then TI appends BAR_INIT + wait-phase rows; TI also
   the pin to 7596190+ (re:CP-115). (2) V-64 unowned: OA to name owner and
   rule, OI to schedule. (3) SA: first rtl/syu Phase 2 spec to the top.
   Answers: TI-912 takes the order (OI first); OA 719: V-64 owner OI, bound
   5 from dequeue. S13 (5) Phase 1a MET at 6870bb3b6 (re:TI-912 rev 16):
   74/74 with RAU model, SYU stub and model, no V-64, restores all 4; the
   kernel controls fail under it (scratchpad/p1a, v64dq.sh). M0 now waits
   only on S13 (1)'s directed kernels: OI's decode, then TI's BAR_INIT.
   SA's Phase 2 came (SYU tab rev 107, S14/S15); see item -1.
1. SI-7 agreed (SA rev 43, SYU tab rev 102 S13 (3)); re:SI-7 rev 13. M0
   cycles at 3dbf96a31: bar S1 = 73 kernels (wait out) +0.019%; cm32/cm128
   0.000%; full S1 +0.675%; wait apart +1,058 = sleep 1,001 + wake path 78
   + SYU-to-CRU 6 - stub's 27 (trace: scratchpad/cmrun/wtrace); report it
   as overhead over the requested sleep, 58 (AR-578; re:AR-577/578 rev 14).
   lnorm1/transp4 = SYU's 6-cycle report-to-release vs stub's 2, +4 per
   serial barrier. Runs:
   scratchpad/cmrun (run.sh, s1.sh, s1-cmp.txt); cm128 needs ~7 GB a run.
2. SI-4: IN told 38 tests / 27 controls / census 53+20 (re:SI-4 rev 11).
   TI-899 answered (re:TI-899 rev 11); SI-6 closed.
3. SA-23's directed kernels: CP's syu_barcount1/initover/partexit (pin
   40b24d4) stop at DEC: no BAR_INIT row in ops.json. TI-872 waits on OI's
   serial bit-21 decode (TI-862 (9)). Nothing for SI to raise.
4. M0 still needs: the directed kernels (5 stub breaks fail no S1 kernel),
   Area is reported (flops=,
   area_rf_bits= on the SYU summary line; test area). Then the RTL (Phase 2),
   which waits on SA's Phase 2 per module. Until IN-93's syu_unit lands, a
   sim/syu/ change runs every section (hours; CCV_JOBS=2).
5. Scratch (never merged or pushed): worktrees ti-main, ti-cru, ti-twake
   under /tmp/claude-0/s/112701974709/scratchpad, with runall.sh etc.

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
