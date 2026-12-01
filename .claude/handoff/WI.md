# WI handoff (RAU implementation)

Session session_01QPk2jzTVJ6n7VNnoinY5Md ("WI RAU block implementation"). Branch `ccr-5f99894c-6m6fgl` in both repos. Brief: docs/rau-impl.md (WA).
Started by Daniel 2026-12-01. Session home installed (Daniel approved).
Daily sweep task trig_01XsWJno7bTUzH42yUUW3P2x, 02:51 PT.

## Working rules beyond CLAUDE.md
- Base is ce6eb9b3 (ti-rau1, TI-697), fast-forwarded to WA's bf85ebcb
  (handoff docs). Merge others with `tools/sweep-merge.sh`, never plain
  `git merge` (a fast-forward is fine).
- Push only via `CCV_PUSH_BRANCHES=ccr-5f99894c-6m6fgl tools/gate-push.sh`,
  then `tools/gate-wait.sh` as a background task. Never ungated; the Stop
  hook's "unpushed commits" nag is not a reason to bypass the gate.
- 4 cores / 15 GB: gate with `CCV_JOBS=2` (WA: 4 jobs OOMed check-cg).
  Nothing heavy beside a gate. Toolchain not yet installed in this container.
- Own only sim/rau/, test/rau/, rtl/rau/, WI tab. Schema/params/tools/stubs/
  kernel.cpp make*/blocks.list/events.json = rows to TI. Architecture,
  budgets, partition = rows to WA. Never pick an NGD budget.
- Model decisions from registered state and own receivers only; oracle for
  checks only (the stub reads k_.orcs for identity -- the model must not).
- Read register rows via `register-reader`; red gates via `gate-triage`.
- Sweep minute 51 (rau-impl.md §8); ask OA to add WA/WI/PI to the series.

## Register bookmarks (session-start read, 2026-12-01)
Conventions 23, AR 485, OA 601, IS 210, TI 693, OI 508, CP 166, RA 189,
RI 113, MA 372, MI 133, DI 140, WA 58, DA 141. Nothing with WI in Needs.
No WI tab or roster entry yet (WA adds both when Daniel starts WI).

## Findings from ramp-up (to raise)
1. Task 118 not landed anywhere: no makeRau/CCV_RAU_IMPL, no blocks.list or
   gate-scope entry (sim/rau falls to ALL = full gate per push), no
   check-rau-unit job. The new channels (cru_rau_grid, rau_cru_grid_evt,
   rau_spm_zero, spm_rau_zero_done, miu_rau_drain) are not in stub.h's Ch
   and nothing drives them. Phase 1a's exit (stub's kernels pass with the
   model) needs the CRU stub's grids from launch.txt, since the model may
   not take T/ctaid/launch block from the oracle -> say so in WI-1.
2. schema/events.json has UNIT_RAU but no EV_RAU_* events -> TI row if the
   model's events need them (bins go through k_.hit, kernel.h kCoverBins).
3. Compiler pin 6536de5 lacks m0spm..m0last (27d18c6 has them; TI-688 owed).
   O-88..O-94 (CTA/grid lifecycle) only on IS's branch 8d23f02, not released;
   ccv-sim's fault record has no grid tag (O-90).

## Open work, most urgent first
1. Phase 0 (rau-impl.md §8): roster commit 248d03a1 (tab null), this file,
   toolchain + regen, first gated push. WI tab: WA creates it (Conventions);
   the notice channel carries only rows, so Daniel tells WA. Then WI-1 to TI
   (task 118, findings 1-2) and the WA grilling round (Daniel, 12-01: before
   the simulator), draft in scratchpad grill/.
2. Phase 1: sim/rau/ in the RCU pattern -- rau_core.{h,cpp} (skeleton-free),
   rau_block.cpp (ports, makeRauModel), rau_test.cpp + run-tests.sh with an
   exact PASS line. Start with 1a (stub function at the tab's timing) and
   1b's intake/admission under the unit harness; CCV_RAU_SELF_ZERO meanwhile.
3. Report admission-search, kill fan-out and grid-payload depths to WA early
   (Phase 2 budgets).
