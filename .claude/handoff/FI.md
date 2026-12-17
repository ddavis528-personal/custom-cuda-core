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

## Open work, most urgent first

1. **FI-1 to FI-6** (FI tab rev 2), the first spec questions, notices sent
   to FA (all six) and TI (FI-1, FI-3). Wait for the answers before writing
   model code that depends on them:
   - FI-1: which ports and params to build to (the schema has no code-image
     cap, a 64-bit pc and one-beat migration; missing I-cache, ITLB, byte
     queue, kill and drain bounds).
   - FI-2: the oracle check is per lane only? Which fair_ptr encoding?
   - FI-3: are the DEC stub and OOE ready for jumps with no checkpoint
     (branch = 0) and for the wrong path (stale-epoch drop with credit)?
   - FI-4: what gates slice 1; are the IN rows (fet_unit, gate-scope) raised?
   - FI-5: three contradictions (a barrier waiter at a demotion, a "fired
     deadline", credit restore at a redirect).
   - FI-6: four gaps (kill notices, fault stop bit, merge timing, half-line
     validity in the line buffer).
   **TI-854 (TI tab rev 843) answers FI-1 and FI-3; FI builds to it now:**
   - FI-1 (1): build to today's ports, every width from params. The pc
     narrowing and the code-image cap (TI-840) arrive later as a params and
     schema change.
   - FI-1 (2): model-local provisional constants spelled exactly as the
     params will be, so the switch is a rename. CCV_OOE_KILL_NOTICE_BOUND 5,
     CCV_FET_KILL_ACK_BOUND 8 and CCV_DEC_KILL_ACK_BOUND 5 ride TI's next
     gated push, with ops.json slots/fet_kind. The I-cache, ITLB and byte
     queue params wait on FA's names and values (TI asked FA). Hold the
     migration-wait assertion until OI sets CCV_OOE_DRAIN_BOUND.
   - FI-3: predict jumps taken, but keep a checkpoint per kBranch until
     TI's DEC-stub change (branch = 0 on fet_kind jump) lands after OI
     confirms OA 688. OI's OOE already drops stale epochs (`epoch_drop`) with
     their credits; OI is asked to confirm under the stub DEC. Slice 1 does
     not wait.
   - Still open with FA: FI-1 (2)'s F13 values, FI-2, FI-4, FI-5, FI-6.
2. FA-24 (TI): 59caf4841 (slots/fet_kind) and a2db0e312 (the kill-ack
   bounds) are only on gate-scratch/TI-sfu2. Until TI names a pushed
   commit, FI reuses the stub's decode.
3. Slice 1 (fet-impl.md section 5): makeFet hook and `CCV_FET_IMPL`, one group
   per slot, line buffer, I-cache, ITLB, byte queue, issue gate, credits,
   miss path. FI-1 (1) and FI-3 are settled (TI-854); start once FI-4 is
   answered, or sooner on the model code the gate does not yet run.

## Register bookmarks

FI 2, FA 50, TI 843, EI 1, SA 8. Other tabs not yet read since a bookmark.
