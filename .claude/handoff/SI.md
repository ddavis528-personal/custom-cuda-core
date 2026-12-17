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
- SI tab node 9785b528-4b5f, rev 3. Last minted SI-2. Open: SI-1 (Needs SA,
  gaps (a)-(i) of SI/model.md), SI-2 (Needs TI: CRU stub takes
  ccv_syu_cru_wait, drives cru_twake; a dcu_mwake driver). Answered TI-872
  (merge with its SWEEP). Notices sent to SA and TI.
- TI-877 (TI rev 865) answered SI-2's CRU half: gate-scratch/TI-cru 556f041d9,
  lands after ti-fa24. On that SWEEP: CCV_SYU_CRU default 1, run kernels.
  dcu_mwake is DI/MA's (stays 0). Agreed in re:TI-877 (SI rev 3).
- Bookmarks (2026-12-17): AR 581, OA 709, IS 248, TI 865, OI 620, CP 189,
  RA 240, RI 166, MA 595, MI 236, DA 155, WA 210, WI 146, PI 83, IN 77,
  SW 39, FA 79, SA 36, SI 1, Conventions 24. Newest SWEEP-12 (source a1c70b703;
  carried via SA's merge). SWEEP-13 is the early exception sweep.
- TI-872 (Needs SA, SI, CP): makeSyu/CCV_SYU_IMPL/barriers_end on TI's ti-fa24
  (backup gate-scratch/TI-main d4723bc7a), not yet in a SWEEP. Merge when it is.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS line
  with its test count; test/syu/run-rtl.sh, run-formal.sh, cg-units.json
  later. Once the paths exist, raise an SI row with IN in Needs.

## Open work, most urgent first
1. Phase 1 model (sim/syu/): core `syu_core.{h,cpp}` (pure C++, no skeleton
   deps, S1/S2 transcription) + unit tests `syu_test.cpp` + `run-tests.sh`;
   block adapter `syu_block.cpp` (makeSyuModel, k_.barCompleted) builds only
   against TI's batch: compile-check in a scratch worktree of
   gate-scratch/TI-main, list in blocks.list after the SWEEP lands.
   Done: core + 23 tests + 16 controls (e6645a2), adapter (348968a).
   Design notes and the gaps raised as SI-1: SI/model.md.
2. First push: wait for setup-toolchain.sh (yosys build), merge the newest
   SWEEP-n source, then gate-push. Commits e6645a2, 348968a unpushed.
3. Answers to SI-1/SI-2: fold into syu_core and SI/model.md. When TI-cru's
   SWEEP lands, the default CCV_SYU_CRU flips to 1.
4. Then IN row for sim/syu/run-tests.sh (IN's contract); bins; M0 cycles.

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
