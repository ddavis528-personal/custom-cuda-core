# FI: FET implementation (front page)

FI builds FET's cycle-accurate model in sim/fet/ (later rtl/fet/) against FA's
spec. Entry doc: `docs/fet-impl.md` (its section 3 is the reading order; the
FET tab's F14 wins over older text). Pinned spec: `docs/design-snapshots/fet-spec.md`
(FET tab rev 105). Checkout `/home/user/custom-cuda-core`, branch
`ccr-d8c9ccc9-oxwyls`; push only with
`CCV_PUSH_BRANCHES=ccr-d8c9ccc9-oxwyls tools/gate-push.sh`.

## Rules on every turn

- Write only the FI tab of the register (node `71a5a4de-1ecf`); mint FI-n.
  A spec gap is an FI row with FA in Needs, never a guess in code.
- Never edit schema/, params/, ops.json, generators, the FET stub (TI's) or
  the gate (IN's): raise a row.
- Merges: FA's branch was merged once (Daniel's leave). From now on, merge
  only the newest SWEEP-n source, plus TI's branch once TI names the commit
  carrying ops.json slots/fet_kind (FA-24). Merge commits only, via
  `tools/sweep-merge.sh`; never a rebase.
- Latencies in tests come from params, never literals. Knobs
  (`CCV_FET_PERFECT`, `CCV_FET_ICACHE_BANKS`) stay out of reported runs.
- No daily task: wake on a notice. Woken by one, run `notice.py fresh`
  (merge the newest SWEEP-n source) before answering. Read rows through
  `register-reader`.

## State

- Session-home installed and checked. Push with `CCV_JOBS=2
  CCV_PUSH_BRANCHES=ccr-d8c9ccc9-oxwyls tools/gate-push.sh` (FI-13, IN-92:
  at the default CCV_JOBS check-cg is OOM-killed) until IN's 582863147 is
  on a SWEEP source. A FET change maps to ALL sections until IN-88's
  fet_unit section lands: the scoped gate takes about two hours.
- Pushed: eb9573e1b (slices 1 and 2, SCOPED PASS 34 of 34). Merged on top,
  gating next: e6bb526c7 = `fi-slice3` (b6767a290 slice 3, 6b755625a
  F15 (22)). The worktrees fi-slice1/2/3 are merged and idle.
- `sim/fet/`: fet_predecode (ISA v1.9), fet_core (slices 1-3), fet_block
  (the skeleton wrapper with `makeFetModel`; not in blocks.list until TI's
  makeFet hook is on a pushed branch), fet_test + run-tests.sh: 32 tests,
  35 controls, `fet-test: all passed (67 tests)`. Tell IN the count for
  IN-88 (it only grows).
- Slice 3 as built: kill (mask t+1, clear t+2, ack flop bounded by
  Cfg::kill_ack_bound, held mask until relaunch), demotion (notice stops
  the stream before D, rewind beats, steps 3-7 once credits are full,
  ccv_fet_pca_mig queued), restore (direction 1, then pca_fet_mig, P at
  t+2), the generation flipped only at a launch or restore with
  fet_gen_wrap asserted, the late-kill-notice assertion, invalidate (unit
  tests only). F7 faults not built: a fetch out of the PC window fails
  ("F-FETCH waits on FA-31"). Restore's ASID and code_bounds come from a
  model-local per-warp table until FA-31 (1) lands.
- Scratch kernels (worktree `/home/user/fi-try2`, detached at
  gate-scratch/TI-wait cd75f5e7c, sim/fet copied in and listed in
  blocks.list, oracles in its build/oracle; never commit or push it or
  `/home/user/fi-try`). Scripts in the scratchpad: runall.sh (RAU pinned
  off), runall-dem.sh (RAU default), svh2.sh (SV host vs C++). Results
  try6-dem.txt, svh3.txt: 55 of 74 pass, all 55 identical in both hosts;
  atomkill, provswap, stream, swap demote and restore. The 19 left: 9
  FI-15 order departures (callret, div, divtail, divtail2, lnorm1,
  pmovdiv, retmiss, ropediv, spinwait) and 10 fault/kill kernels that
  finish in order with 3 checks each (a fetch past the last record:
  FI-9 (2), TI-863 (4)).

## Spec answers in force (detail: .claude/handoff/FI/spec-answers.md)

FI-1 to FI-6 are closed (FI tab rev 8): FET F15 (FET tab rev 111) and
TI-854 answer them. F15 wins over older text, as F14 does; the pinned
snapshot is rev 105, so read F15 in the live doc until FA refreshes it.

## Open work, most urgent first

1. Gate-push e6bb526c7 (with this handoff); then ring IN with the
   fet_unit count (67).
2. When TI's branch with the makeFet hook, ti-fa24 (encOfWord,
   wrongPathRow, slots/fet_kind) and TI-881 (per-lane identity) reaches a
   SWEEP or TI names it: merge it, append sim/fet/*.cpp to blocks.list,
   set CCV_FET_HOLD's default to 0, wire row_ok, stamp the wrong class
   past the cursor (TI-864), rerun every kernel in both hosts (oracles
   regenerate with TI-863's pin), counting fet_group_dependent and
   fet_merge. Then close FI-7 (2), (3) and FI-8 in the FI tab.
3. FA-31 (TI's 541f1f227 on gate-scratch/TI-wait, lands after WI's RAU
   and MI's MIU models take the forms): code_bounds = first VPN [31:0],
   last VPN [63:32] (VA[47:16]); asid and code_bounds on ccv_rau_fet_mig
   direction 1; itlb_refill = ppn [31:0], execute [32]. Then: drop the
   per-warp table, build F7 with an F-FETCH test per check (spec-answers
   22). TI-885 (h): the inval handle (CRU --inval-at); wire
   ccv_cru_fet_inval/ccv_fet_cru_inval_done in fet_block then.
4. FA-30 (agreed, OA 711): mark a parked idle wait all_waiting=1 with
   final_exit=1 (F15 (21) (a)) once TI's stub and OI land it.
5. FI-15 (TI per-lane identity; FA order and count) and FI-16 (TI-883
   fixes `wait`, on gate-scratch/TI-wait): apply as they land. Report
   lb_half_lost if over 1% of I-cache reads on any kernel (FI-8).
6. Waiting on others: FA-26 (1) (TI: I-cache, ITLB, byte-queue params),
   FA-26 (2) (OA, OI, EI: kill-notice contract), FA-10 (OI), EI-5 (D11:
   FI owns the cross-block redirect, demotion and credit checks).

## Register bookmarks

FI 33, FA 89, FET spec tab 132, TI 875, IN 81, EI 1, SA 8. Other tabs not
yet read since a bookmark. Older state: .claude/handoff/FI/history.md.
