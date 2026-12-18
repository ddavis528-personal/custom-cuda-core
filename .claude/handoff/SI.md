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
- SI tab node 9785b528-4b5f, rev 10. Last minted SI-6.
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
  PI 83, SW 39, FA 79, SI 1, Conventions 24. Newest SWEEP-12 (a1c70b703).
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/ paths later, in an SI row with IN in Needs.

## Open work, most urgent first
1. Push (gate-push) 655fe4b47 (k-th check), 00dc452d9 (merge of TI's
   2eebfbd68: makeSyu, RAU wake restore, FET fix), 37ad57769 (model in
   blocks.list, CCV_SYU_CRU=1, check-kernel SYU section). Then: re:TI-899
   row + notice TI; counts to IN.
2. SA-23's directed kernels: CP's syu_barcount1/initover/partexit (pin
   40b24d4) stop at DEC: no BAR_INIT row in ops.json. TI-872 waits on OI's
   serial bit-21 decode (TI-862 (9)). Nothing for SI to raise.
3. M0 still needs: the directed kernels (5 stub breaks fail no S1 kernel),
   cm32/cm128 cycles (not in the tree), area in one unit, Phase 1a's
   contend (WI's V-64). Then the RTL (Phase 2). Until IN-93's syu_unit
   lands, a sim/syu/ change runs every section (hours; CCV_JOBS=2).
4. Scratch (never merged or pushed): worktrees ti-main, ti-cru, ti-twake
   under /tmp/claude-0/s/112701974709/scratchpad, with runall.sh etc.

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
