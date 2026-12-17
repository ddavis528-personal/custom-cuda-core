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
- Branch: merged FA's bb07035 (`30c5c2e`); roster line `c62b9d2`
  (`register: FI is session_01QPk2jy4whnqUopUEDf9P7d`). Not pushed yet: the
  first push goes through gate-push once the toolchain is built.
- Toolchain: `./tools/setup-toolchain.sh` was running in this container
  (log in the session scratchpad); rerun it in a fresh container.

## Spec answers in force (detail: .claude/handoff/FI/spec-answers.md)

FI-1 to FI-6 are closed (FI tab rev 8): FET F15 (FET tab rev 111) and
TI-854 answer them. F15 wins over older text, as F14 does; the pinned
snapshot is rev 105, so read F15 in the live doc until FA refreshes it.

## Open work, most urgent first

1. Push the session's commits through gate-push once the toolchain is built.
2. Slice 1 (fet-impl.md section 5), unblocked: makeFet hook and
   `CCV_FET_IMPL`, one group a slot, line buffer (valid per half), I-cache,
   ITLB, byte queue, issue gate, credits, miss path. Its gate: the kernels
   that never diverge under `CCV_FET_IMPL=model` in both hosts, plus the
   latency microtests slice 1 covers (FI-4). Name in FA-25 the commit that
   first needs `fet_unit` and the gate-scope mapping (IN's).
3. Waiting on others, nothing for FI to do:
   - FA-24 (TI): slots/fet_kind (59caf4841) and the kill bounds
     (a2db0e312) are only on gate-scratch/TI-sfu2. Until TI names a pushed
     commit, FI reuses the stub's decode.
   - FA-26 (1) (TI): I-cache, ITLB and byte-queue sizes as params.
   - FA-26 (2), (3) (OA, OI, EI): the kill-notice contract; branch = 0
     jumps. Until then a jump takes a checkpoint with pred_taken 1, behind
     one model-local switch.
   - FA-10 (OI): CCV_OOE_DRAIN_BOUND; until then the migration-wait
     assertion waits, but its bin runs.
4. EI-5 (D11): FI owns the cross-block redirect, demotion and credit
   conservation checks; DEC records what it sees.

## Register bookmarks

FI 8, FA 51, TI 843, EI 1, SA 8. Other tabs not yet read since a bookmark.
