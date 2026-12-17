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

- Session-home installed and checked (`tools/setup-session-home.py --check`
  matches).
- Pushed: `ccr-d8c9ccc9-oxwyls` at b1175e85b (SCOPED PASS, 34 of 34):
  SWEEP source a1c70b703 merged (2396caf3c; docs/design-snapshots/README.md
  settled by hand as the union of FA's FET/DEC row and the sweep's LANE row)
  and `fi-slice1` merged (6432a4457). The worktree `/home/user/fi-slice1`
  is merged and idle; work in the main checkout from now on.
  - `sim/fet/fet_predecode.*`: FET's own decode from ISA v1.9 (FI-8 (f)).
  - `sim/fet/fet_core.*`: the core at its ports, slice 1.
  - `sim/fet/fet_test.cpp` and `run-tests.sh` (first in 48302ba9f): 23
    tests and 22 controls since slice 2, `fet-test: all passed (45 tests)`.
    FI-14 rang IN for IN-88 (fet_unit section, minimum 29; the count only
    grows).
- Slice 2 (divergence) in e453aa121 (worktree `/home/user/fi-slice2`,
  merged by fast-forward): the registered tree and merge PC, sticky
  streams, the min-PC switch (2 empty) and the override's switch (1, P
  overlapped), merges (1 bubble), the redirect pick, full F4 checkpoints,
  ret stops, parked bar and timed waits, SYU releases (the wrapper takes
  ccv_syu_fet_rel), the F13 fairness bound. Fairness count is ccv-sim's
  (`Cfg::fair_ccv_sim`) until FA rules on FI-15 (2). FI-16's (a)-(e) are
  built as the row says, pending FA.
- Scratch kernels with slice 2 (fi-try, oracles regenerated in
  `/home/user/fi-try/build/oracle`; results in `scratchpad/try2.txt`):
  54 of 74 pass. 9 are FI-15 order departures, 10 fetch past their last
  record (FI-9 (2), TI-863 (4)), and `wait` hangs because the SYU stub
  answers no timed wait (FI-16, for TI).
  - `sim/fet/fet_block.cpp`: the skeleton wrapper, with `makeFetModel`
    for TI's hook. Not in blocks.list yet (waits on TI's hook reaching a
    pushed branch).
- Gate memory (FI-13, IN-92): until IN's 582863147 (gating as 5f17dde17;
  the four miu_rec_rg_80_g* units listed heavy) is on a SWEEP source, push
  with `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-d8c9ccc9-oxwyls tools/gate-push.sh`;
  at the default CCV_JOBS check-cg is OOM-killed after miu_a2.
- Scratch run (worktree `/home/user/fi-try`, detached, never pushed):
  fi-slice1 plus TI's 376a36f14 applied uncommitted plus sim/fet/*.cpp in
  blocks.list. C++ host, all 74 oracles, hold mode on: 51 pass under
  CCV_FET_IMPL=model (no violation, order ok, 0 check failures). 14 stop
  on "divergence is slice 2", 1 (wait) on "timed waits are slice 2", 8
  fault kernels (addrhigh, addrneg, predkill, roconst, rolaunch, rolimit,
  rokill, rokilllane) on "fetches past its last record" (FI-9 (2)). Model
  cycles run 0-13% over the stub's. Results: `/home/user/fi-try/build/try/`,
  script `/tmp/claude-0/s/764571917612/scratchpad/runall.sh`. SV host
  (`scratchpad/svh.sh`, binary `/home/user/fi-try/build/svh_vo/ccv-svh`):
  all 51 identical to the C++ host (KERNEL/UNUSED/XFER/COVER lines and
  event trace), with check-kernel's RAU pin (CCV_RAU_DEMOTE=off ...). Under
  RAU's default policy 4 of them (atomkill, provswap, stream, swap) demote
  and the model never answers rau_fet_mig in either host: migration is
  slice 3. So slice 1's two-host gate holds before TI pushes the hook.
- `sim/generated/` in the worktree was generated or copied there (gitignored).

## Spec answers in force (detail: .claude/handoff/FI/spec-answers.md)

FI-1 to FI-6 are closed (FI tab rev 8): FET F15 (FET tab rev 111) and
TI-854 answer them. F15 wins over older text, as F14 does; the pinned
snapshot is rev 105, so read F15 in the live doc until FA refreshes it.

## Open work, most urgent first

1. Done: slice 1 pushed (b1175e85b); FI-13 closed; FI-14 (IN-88) waits
   on IN's fet_unit section, nothing for FI to do.
2. FI-7: (2) approved as FET F15 (13) (FA rev 57; done in 76c1b32c8:
   assertion, control hold-skip, bin hold_branch_cycles, the mode named).
   The model becomes the default only after (1) lands and kernels pass with
   CCV_FET_HOLD=0; then the mode is deleted. (3) TI's 376a36f14 (makeFet,
   makeFetModel weak, CCV_FET_IMPL=stub|model) rides TI's next push: once
   it is on a SWEEP or TI's branch, FI appends sim/fet/*.cpp to blocks.list
   and runs the kernels that never diverge with CCV_FET_IMPL=model in both
   hosts. (1) TI-860: written on gate-scratch/TI-main (859310205 class
   wrong = 3, `wrongPath()`, rec() null; f6e89c9e6 FET stub wrong path,
   uid `makeUid(IdClass::kWrong, warpSeq(orc, wrong_seq++))`), not pushed.
   The stub's wrong path ends at a row wrongPathRow refuses: FI-9.
2a. FI-9 (FI tab rev 15): (1) closed, FET F15 (15) (spec-answers 15),
   in 372c2e2d4: Cfg::row_ok, bin wp_row_hold, control wp-row-skip,
   CCV_FET_HOLD=rows (refused until encOfWord and wrongPathRow reach a
   pushed branch; then the wrapper sets row_ok from them and the default
   moves from 1 to rows, once TI-860 lands). (2) TI-863 (4): words past a
   fault carry the wrong class; the wrapper may stamp it on every word its
   cursor has no record for. encOfWord and wrongPathRow land with TI's
   ti-fa24 push (TI rings FI). TI-863 (1) repins the compiler: every oracle
   regenerates, so rerun the scratch kernels after that merge.
2b. FI-10 (FI tab rev 17): TI-863 (4) also has the fetch
   past a fault stop at a refused row, but nothing in FET's state marks a
   fault, so that stop would be the oracle deciding. Closed: FA adopted
   (a) as F15 (16), then withdrew (16) for TI-864's form in F15 (17)
   (spec-answers 17): F13's credit check stays strict.
2c. FI-11 closed (FA rev 78, FET F15 (17); spec-answers 17): follow
   TI-864. When ti-fa24 lands on a pushed branch: merge it, set
   CCV_FET_HOLD's default to 0 in fet_block.cpp, wire row_ok from
   encOfWord + wrongPathRow for the rows comparison mode, rerun every
   kernel in both hosts (oracles regenerate with TI-863's pin).
2d. FI-12 closed (FA rev 79, F15 (18)): TI-864 (1)'s conversion is the one
   rule; item 2c's plan stands.
3. FI-8 answered (F15 (14), FET tab rev 118; applied in 76c1b32c8): credits
   counted at t, ckpt_free at t+1, an empty chwidth.multi is 1 slot,
   predecode moves to TI's encOfWord/encField over kOpEnc when FA-24's
   table lands (the oracle check stays as a test of it). Report
   lb_half_lost if it is over 1% of I-cache reads on any kernel. Close
   FI-7 (2), (3) and FI-8 in the FI tab.
4. Slice 2: built and pushed with this handoff. Its kernel gate waits on
   FI-15 (TI: per-lane identity; FA: order and the count) and FI-16 (FA:
   (a)-(e); TI: the SYU stub's timed-wait answer). Apply FA's rulings.
   Slice 3 (migration, kill, faults, invalidate) is next and unblocked in
   its core: start it in a new worktree from this branch.
5. Waiting on others, nothing for FI to do:
   - FA-24 (TI): slots/fet_kind (59caf4841) and the kill bounds
     (a2db0e312) are only on gate-scratch/TI-sfu2. The wrapper checks
     predecode against the oracle record instead.
   - FA-26 (1) (TI): I-cache, ITLB and byte-queue sizes as params (names
     in spec-answers 12).
   - FA-26 (2) (OA, OI, EI): the kill-notice contract.
   - FA-10 (OI): CCV_OOE_DRAIN_BOUND.
6. EI-5 (D11): FI owns the cross-block redirect, demotion and credit
   conservation checks; DEC records what it sees.

## Register bookmarks

FI 29, FA 79, FET spec tab 123, IN 81, TI 856, EI 1, SA 8. Other tabs not
yet read since a bookmark.
