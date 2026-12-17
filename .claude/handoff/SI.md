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
- SI tab node 9785b528-4b5f, rev 7. Last minted SI-5.
  SI-1 agreed, SI-3 agreed (SA's S5a (c), (h) = O-102, (i), (j); SYU tab
  rev 100, closed on SA's side, SA 42); both in the model. SI-2 closed by
  TI-877 (re:TI-877).
  Open: SI-4 (IN-93 wrote syu_unit, 808cc0adb, not yet pushed; told IN the
  counts are 29 tests / 22 controls). SI-5 (IN, FYI): a full-scope gate at
  CCV_JOBS=4 OOM-killed check-cg (15 GB container); reran at CCV_JOBS=2.
- Bookmarks (2026-12-17): AR 581, OA 709, IS 248, TI 865, SA 42, IN 79, OI 620, CP 189,
  RA 240, RI 166, MA 595, MI 236, DA 155, WA 210, WI 146, PI 83, 
  SW 39, FA 79, SI 1, Conventions 24. Newest SWEEP-12 (source a1c70b703;
  carried via SA's merge). SWEEP-13 is the early exception sweep.
- TI-872 (Needs SA, SI, CP): makeSyu/CCV_SYU_IMPL/barriers_end on TI's ti-fa24
  (backup gate-scratch/TI-main d4723bc7a), not yet in a SWEEP. Merge when it is.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS line
  with its test count; test/syu/run-rtl.sh, run-formal.sh, cg-units.json
  later. Once the paths exist, raise an SI row with IN in Needs.

## Open work, most urgent first
1. When the SWEEP with TI-872's batch (ti-fa24) lands: merge, append
   sim/syu/syu_core.cpp and syu_block.cpp to sim/skel/blocks.list, run the
   kernels with CCV_SYU_IMPL=model on both hosts (syu_initover passes once
   TI's pin reaches CP 7596190; until then known item O-102 (pin)). When
   TI-cru's lands: CCV_SYU_CRU default 1.
2. Until IN-93's syu_unit lands, a sim/syu/ change runs every section
   (hours); push with CCV_JOBS=2 (SI-5). Tell IN when test or control
   counts change.
3. Then bins against the spec's list, M0 cycles against the stub, Phase 1a.
   State: core + 29 tests + 22 controls (initover replays CP 7596190's
   syu_initover: barriers_end 0 0 3 1 1 matches); adapter compile-checked
   against gate-scratch/TI-main d4723bc7a. Notes: SI/model.md.
4. Pushed: 2057c23ec (SCOPED PASS 34/34).

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
