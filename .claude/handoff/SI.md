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
- SI tab node 9785b528-4b5f, rev 4. Last minted SI-4.
  SI-1 agreed (SA's S5a, SYU tab rev 97: (c) final exit completes nothing,
  (h) CORRECTED carried lanes stay parked + default-rule counter, (i)
  assertion); in the model. SI-2 answered by TI-877 (agreed, re:TI-877).
  Open: SI-3 (Needs SA: the check-set race at the final exit; interim X
  hold), SI-4 (Needs IN: a syu gate section for sim/syu/run-tests.sh).
  SA-29 (IS, AR): init carry order over several reports; interim context,
  then lane, ascending.
- Bookmarks (2026-12-17): AR 581, OA 709, IS 248, TI 865, SA 37, OI 620, CP 189,
  RA 240, RI 166, MA 595, MI 236, DA 155, WA 210, WI 146, PI 83, IN 77,
  SW 39, FA 79, SI 1, Conventions 24. Newest SWEEP-12 (source a1c70b703;
  carried via SA's merge). SWEEP-13 is the early exception sweep.
- TI-872 (Needs SA, SI, CP): makeSyu/CCV_SYU_IMPL/barriers_end on TI's ti-fa24
  (backup gate-scratch/TI-main d4723bc7a), not yet in a SWEEP. Merge when it is.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS line
  with its test count; test/syu/run-rtl.sh, run-formal.sh, cg-units.json
  later. Once the paths exist, raise an SI row with IN in Needs.

## Open work, most urgent first
1. Push: the first gate-push (job-gate-push-20261217-180311-26539) ran the
   full gate (sim/syu/ maps to ALL until SI-4). S5a's rulings and the X
   check hold were drafted in the scratchpad worktree si-work and
   cherry-picked after that gate; push them with the next gate-push.
2. When the SWEEP with TI-872's batch (ti-fa24) lands: merge, append
   sim/syu/syu_core.cpp and syu_block.cpp to sim/skel/blocks.list, run the
   kernels with CCV_SYU_IMPL=model on both hosts. When TI-cru's lands:
   CCV_SYU_CRU default 1.
3. Answers to SI-3 (SA), SI-4 (IN), SA-29 (IS/AR): fold into the model.
4. Then bins against the spec's list, M0 cycles against the stub, Phase 1a.
   State: core + 27 tests + 21 controls; adapter compile-checked against
   gate-scratch/TI-main d4723bc7a. Notes: SI/model.md.

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
