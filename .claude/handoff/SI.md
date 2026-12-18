# SI handoff (SYU implementation)

Session session_01QPk2jzUf11xe4Q52fzmYta. Branch `ccr-7261ed1e-8hpg29` (core;
merged SA's ccr-13f59c41-m4vsz5 at e31060c, merge commit 5d2ab64). Brief:
docs/syu-impl.md (SA); spec docs/design-snapshots/syu-spec.md (SYU tab rev 96;
the live doc wins). Started by Daniel 2026-12-17. Session home installed and
`--check` matches. Roster commit 6caa6b6.

## Every turn
- Own sim/syu/, test/syu/, later rtl/syu/, the SI tab only. Rows: SA
  (architecture, spec gaps), TI (schema, params, ops.json, stub, makeSyu,
  kernels), IN (gate paths, IN-81). Input NGD budgets are SI's up to 22 (SA rev 111); the rest SA's.
- Push only via `CCV_PUSH_BRANCHES=ccr-7261ed1e-8hpg29 tools/gate-push.sh`,
  then `tools/gate-wait.sh <log>` in the background. Merge commits only;
  merge the newest SWEEP-n source before a push. Nothing merges gate-scratch.
- No daily task. Wake on notices; sweep from bookmarks at session start
  through `register-reader`. No dates on tasks.
- Never edit a tree a gate uses; draft in the scratchpad.

## Register
- SI tab node 9785b528-4b5f, rev 19. Last minted SI-9 (agreed,
  implemented; re:SI-9 (2nd) at rev 19, SA not yet rung for it).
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
- Bookmarks: AR 589, OA 709, IS 248, TI 887, SA 47, IN 79,
  OI 620, CP 191, RA 240, RI 166, MA 595, MI 236, DA 155, WA 210, WI 146,
  PI 83, SW 39, FA 79, SI 19, SYU 112, Conventions 24. Merged SWEEP source 782156840 (461402749) and SA's branch.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/ paths later, in an SI row with IN in Needs.

## Open work, most urgent first
-1. SA's Phase 2 (SYU tab rev 107/111/112; node 1f8b4472-68c1). P1-P4 in
   the model (P4: the kill acts the cycle after its mask lands, kq_;
   45 tests, 30 controls, census 54/54 + 21/21; S1 74/74 +0.675%,
   kill_ack peak 2). syu_ctx (S15) at R1-R4 (SA rev 111), merged d41b798a0:
   sim/syu/rtl-wip/syu_ctx.{sv,ngd.json,feedback.json} (feedback cl<-bpl,
   kl<-valid, signed "by": "SA", SA tab rev 47), test/syu/{syu_ctx_tb.sv,
   ctx_tb.cpp (front's slot table, op 0 decode, SYU rev 112), cg-build.sh,
   run-rtl.sh (bench control stale-slot), cg-units.wip.json}. Bench 54
   traces, 0 mismatches; 4 mutants + stale-slot caught. check-ngd flop-flop
   21.4 (C31) / 21.1 (C0), inputs 21.8 worst (mkm), 0 findings with the
   budgets (local runs: untracked copies p2/rtl/syu/syu_ctx.ngd.json and
   test/syu/cg-units.json; never push them). check-cg 317/324, DCGE
   100%/99%. lint-rtl: 4 L23 findings until IN's BLOCK_ARCH maps rtl/syu/
   to SA (AR-580, AR rev 589). Next: ring SA for rev 19 (it checks the
   feedback file now that si-p2 landed); when BLOCK_ARCH lands, move to
   rtl/syu/ (cg-units.wip.json -> cg-units.json) with an IN row for the
   test/syu/ section (tell IN 45 tests / bench control). Then SA's next
   module spec.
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
