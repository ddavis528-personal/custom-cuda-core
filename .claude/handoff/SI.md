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
- SI tab node 9785b528-4b5f, rev 9. Last minted SI-6.
  SI-1, SI-3 agreed and in the model (S5a (c), (h) = O-102, (i), (j); SYU
  tab rev 100). SI-2 closed by TI-877.
  Open: SI-4 (IN-93's syu_unit, 808cc0adb, not yet pushed); re:SI-4 (rev
  9, IN notified) gave 38 tests / 26 controls plus the census line; the
  k-th wait check makes it 27 controls, 20 checks (tell IN after its push).
  SI-5 (IN, FYI: CCV_JOBS=4 OOM-killed check-cg; push at CCV_JOBS=2).
  SI-6 (TI ask, WI FYI; notified): the RAU stub ignores cru_twake, so with
  CCV_SYU_CRU=1 kernel wait hangs (a demoted timed waiter is never
  restored); WI's RAU model passes. Also the S1 test drive results.
  TI-888 (TI rev 876) agrees: the RAU stub restores at cru_twake (control
  twake-no-restore), built after ti-fa24 lands; TI rings SI for the flip.
- Bookmarks (2026-12-17): AR 581, OA 709, IS 248, TI 865, SA 42, IN 79, OI 620, CP 189,
  RA 240, RI 166, MA 595, MI 236, DA 155, WA 210, WI 146, PI 83,
  SW 39, FA 79, SI 1, Conventions 24. Newest SWEEP-12 (source a1c70b703).
- TI-872 (makeSyu) is on TI's gate-scratch/TI-main (fff5181dc carries it and
  TI-cru's CRU stub), not yet in a SWEEP. Merge when it is.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS line
  with its test count; test/syu/ paths later, in an SI row with IN in Needs.

## Open work, most urgent first
1. When the SWEEP with TI-872 lands: merge, append sim/syu/syu_core.cpp and
   syu_block.cpp to sim/skel/blocks.list, run check-kernel and
   check-sv-hosted with CCV_SYU_IMPL=model (expected: all pass, as on the
   scratch drive, SI/model.md "Test drive"). CCV_SYU_CRU's default flips to
   1 once TI-888 lands (TI rings SI): rerun wait with CCV_SYU_CRU=1.
2. Until IN-93's syu_unit lands, a sim/syu/ change runs every section
   (hours); push with CCV_JOBS=2 (SI-5). Tell IN the counts after a change.
   Last pushes: bf4957c11 (census), 3b603d428 (handoff). Then the k-th
   wait check (S12 (2), SI/model.md).
3. M0 still needs: SA-23's directed SYU kernels (5 of the stub's SYU breaks
   fail no S1 kernel), cm32/cm128 cycles (not in the tree yet), area in one
   unit, Phase 1a's contend (WI's). Then the RTL (Phase 2).
4. Scratch: /tmp/claude-0/s/112701974709/scratchpad/ti-main (TI d4723bc7a)
   and ti-cru (TI fff5181dc), each with sim/syu copied in and blocks.list
   edited, oracles generated, skel and svh built at -j 2; runall.sh,
   svh-all.sh and cmp.py there. Never merged or pushed.

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
