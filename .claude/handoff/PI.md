# PI handoff (PCA implementation)

Session session_01QPk2jwn2SMZaq2ZEqkeg8m. Branch `ccr-d7928e6a-vw8cq0` in
both repos (the compiler checkout's branch is an old CP commit, cc69326; PI
owns nothing there). Brief: docs/pca-impl.md (WA); spec: PCA tab of the
per-block specs (live rev 83; snapshot docs/design-snapshots/pca-spec.md).
Started by Daniel 2026-12-02. Session home installed (Daniel approved).
Daily sweep task trig_01MmZit7vdodk53aSzPFTW9G, 02:55 PT.

## Working rules beyond CLAUDE.md
- Base: main at bf2a7776 (ce6eb9b3, ti-rau1, is in it), merged with WA's
  56253097 (PI tab, roster line, pca-impl.md at tab rev 83). Merge others
  with `tools/sweep-merge.sh`; on "unsettled", a hand merge of only the
  named files, with git merge --no-commit under a timeout.
- Push only via `CCV_PUSH_BRANCHES=ccr-d7928e6a-vw8cq0 tools/gate-push.sh`,
  then `tools/gate-wait.sh` as a background task. Never ungated.
- 4 cores / 15 GB: gate with `CCV_JOBS=2` (4 jobs OOMed check-cg for WA).
  Toolchain installed in this container (Verilator 5.052, 2026-12-02).
- Own only sim/pca/, test/pca/, rtl/pca/ (once WA's Phase 2 lands), the PI
  tab, and `<module>.ngd.json` files (numbers are WA's). Schema, params,
  tools, stubs, kernel.cpp make*, blocks.list, events.json, check-kernel.sh
  = rows to TI. Architecture, budgets, partition, exit criteria = rows to WA.
- Model follows the PCA tab, not the stub (WA-23 (a)): keep a killed warp's
  places for RAU, ack only once every credit is home. Decisions from own
  receivers and registered state only; oracle for checks only.
- Refusals become RTL assertions in a bind file too (WA re WI-24 (2), tab
  rev 83). Row credit on ccv_rcu_pca_mig leaves PCA from a flop at 0 NGD
  (AR 487; never FLOPPED 1 PULSE 0).
- Read register rows via `register-reader`; red gates via `gate-triage`.
- Read the ISA from the pinned snapshot (tools/compiler.lock 6536de5 = v1.8
  era); v1.9 (O-88..O-94, IS-28) is on IS's compiler branch 8d23f02.

## Register bookmarks (session-start read, 2026-12-02)
Conventions 23, AR 489, OA 604, IS 211, TI 701 (TI-705), OI 509, CP 167,
RA 192, RI 114 (RI-86), MA 380, MI 139, DI 140, WA 71 (re:RA-192),
DA 141, PI 5 (PI-1; re:TI-704: bit2 = UE in one slice, PI pushes sim/pca on
its branch; PI-2 to PI-4, grilling round 1, rev 5). Nothing with PI in Needs. OA, IS, OI, CP, MA, MI, DI
were not read row by row at start (revs only).

## Findings from ramp-up
1. Task 118 (TI-691 (3), (5), (10)) not landed: no makePca/CCV_PCA_IMPL, no
   blocks.list or gate-scope entry (sim/pca falls to ALL = full gate per
   push), no check-pca-unit, no CCV_PCA_ECC_INJECT, no per-mask killQuiet,
   no mixed RAU/PCA check-skel builds. TI-698..TI-703 call it "next".
2. schema/events.json has no PCA events; lock-step will need them (TI).
3. None of the tab's four controls exists in the skeleton (pca-interleave,
   pca-early-done, pca-ecc-off, pca-kill-early-ack); stub has pca-row-order,
   early-restore-done, pca-place. check-kernel.sh ~2474 says places =
   PARKED + 1 (now + 3).
4. RCU's kill terms and RI's interleave bench control (aff0a83f) are on
   ri-wa12, not main: clearing the dead mask is safe only by timing.
5. CLAUDE.md has no start pointer for PI/WI; roadmap Part 0 predates RAU/PCA.

## Open work, most urgent first
0. Grilling round 1 out (PI tab rev 5; draft in the session scratchpad
   grill/pi-round1.md): PI-2 to WA (A-J, 42 questions), PI-3 to RI, RA, AR
   (5), PI-4 to TI (5). Notices delivered to all five. Fold answers into
   the model as they land; the sharpest: A1 (COMB vs the skeleton's sender:
   8- or 9-cycle loop), B1 (the read-ahead formula), E5 (kill-ack counting),
   F3 with PI-3 (1) (a ue row vs RCU's round-trip check), H2 (wake lead).
   Answers in: TI-705 (PI-4: no sender mode unless WA wants 8; counts as
   COVER bins pca_saves/restores/ce/ue; SV-top ERR_CTRL task for inject;
   CCV_PCA_CE_THRESHOLD with TI task 129; events with makePca's batch).
   AR 489 (PI-3 (5): FET depth 4 both ways, takes on landing, never
   withholds credit; no dir-0 send after its mask, in-flight one dropped by
   PCA's dead mask; B3, E4 agreed). RA 192 (PI-3 (3): no row-0/command order
   promised, row gaps bounded only by PCA's credits; (4) NOT agreed: credits
   are anonymous, a dead pop's credit can pass an earlier live row's, so the
   kill ack counts credits: snapshot those outstanding at the mask, ack once
   that many are home). WA re RA-192 (rev 71): row_before_cmd unreachable at
   today's links (command by s+3, row 0 at s+7+), reach it by a unit test.
   Still open: WA on PI-2, RI on PI-3 (1)-(3).
1. Phase 0: done: WA merge a416577a, roster 0bc6d11d, session home, sweep
   task, this file; PI-1 (task 118 and findings 1-3, 5) raised to TI at PI
   tab rev 2, notice delivered. Toolchain in; first gated push 06f2afa9
   (SCOPED PASS 4/28). Ask OA to add PI (minute 55) to the
   register skill's sweep series (rau-impl.md section 8) if WI has not.
2. Phase 1 (M0): sim/pca/ in the RCU pattern: pca_core.{h,cpp}
   (skeleton-free), pca_block.cpp (ports, makePcaModel), pca_test.cpp +
   run-tests.sh with an exact PASS line. Unit-test banking, restore pipe and
   skid, credit loop, demotion vs restore, kill/epoch/dead mask, SECDED/ue,
   clock-gate idle, every refusal.
3. Report depths early to WA (Phase 2): 1,024-bit SECDED row path, row
   address place*16+place+row, divergence RF read onto ccv_pca_fet_mig.
4. Measure the 3 x 2 restore table (first valid to last credit; command to
   done; R idle and K = 4) for WA and TI-703's restore-done bound.
