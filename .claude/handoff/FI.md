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
  CCV_PUSH_BRANCHES=ccr-d8c9ccc9-oxwyls tools/gate-push.sh` (FI-13, IN-92),
  then gate-wait in the background with timeout 7200000; exit 4 means
  rerun with `CCV_RESUME=1`. A FET change maps to ALL sections until
  IN-88's fet_unit section reaches a SWEEP (IN's c3b971703, minimum 67;
  not merged: IN's branch is not FI's to merge).
- Pushed: fc6fb5ee0 (slices 1-3, F15 (22), RESUMED SCOPED PASS). Since:
  f9828fc6e merges TI's 430a88182 (ccr-183cc441-doowtf: makeFet hook,
  ops.json slots/fet_kind, encOfWord, wrongPathRow, TI-880/883/884/887,
  SWEEP-12). On it: sim/fet/*.cpp in blocks.list (the model builds in both
  hosts; the stub stays the default until M0), F7, FA-30, the wrapper's
  F6 default.
- `sim/fet/`: fet_test + run-tests.sh: 37 tests, 39 controls,
  `fet-test: all passed (76 tests)`. Tell IN the count (it only grows).
- F7 as built: x.win = PC >> W at launch/restore; A fetches nothing out of
  the block; D faults at the carry (fall-through or jump target), at
  bytes that end on a no-execute page or the block's end, and at an
  instruction outside code_bounds (start or end page). issueFault: one
  slot, one credit, fault=1, pc = VA, instr = VA[47:32], group stopped,
  lane PCs = VA, stream ends. Bins f_fetch, f_fetch_{window,noexec,bounds}.
  Controls noexec-skip, bounds-skip, window-skip, fault-nostop.
- FA-30: an idle park carries all_waiting=1 final_exit=1 (bin
  fet_park_idle; control idle-unmarked).
- Wrapper: CCV_FET_HOLD=0 default; rows mode wires row_ok (encOfWord +
  wrongPathRow); the check side stamps IdClass::kWrong past a branch the
  record says mispredicts (until an instruction carries the redirect's
  epoch) and past a faulting last record; rau_fet_mig's asid and
  code_bounds; vpn_bits.
- Kernels (main checkout, build/oracle copied from fi-try2, same pin;
  scratchpad runall-main.sh, svh-main.sh; results main-f7b.txt,
  svh-main.txt): 63 of 74 in the C++ host (was 55), all 63 identical in
  the SV host. atomkill hangs: a refused 2-slot wrong-path word becomes one
  F-ILLEGAL uop, so one credit never returns and the demotion waits
  (FI-18 (a): TI, FA, EI). rokilllane: OI's OOE returns a credit the cycle
  after the kill notice (FI-18 (b): OI, OA; FA-26 (2)). The rest: FI-15
  order departures.
- Scratch worktrees fi-try, fi-try2: never commit or push.

## Spec answers in force (detail: .claude/handoff/FI/spec-answers.md)

FI-1 to FI-6 are closed (FI tab rev 8): FET F15 (FET tab rev 111) and
TI-854 answer them. F15 wins over older text, as F14 does; the pinned
snapshot is rev 105, so read F15 in the live doc until FA refreshes it.

## Open work, most urgent first

1. Gate-push f5ac8fb94 + this handoff (FI-18 written at FI rev 36,
   noticed to TI, FA, OI, OA; EI has no session). Then tell IN fet_unit's
   count is 76 (FI-14). Apply FI-18's rulings as they come.
2. TI-885 (c): the DEC stub's fault uop (today `dec: fetch fault` for a
   right-path F-FETCH; a wrong-path one decodes as F-ILLEGAL). TI-885 (h):
   the inval handle; wire ccv_cru_fet_inval/inval_done in fet_block then.
3. FI-15 (TI-881 per-lane identity; FA order and count) and FI-16: apply
   as they land. Report lb_half_lost if over 1% of I-cache reads (FI-8).
4. Waiting on others: FA-26 (1) (TI: I-cache, ITLB, byte-queue params),
   FA-26 (2) (OA, OI, EI: kill-notice contract), FA-10 (OI), EI-5.

## Register bookmarks

FI 36, FA 92, FET spec tab 132, TI 880, IN 95, EI 1, SA 8. Other tabs not
yet read since a bookmark. Older state: .claude/handoff/FI/history.md.
