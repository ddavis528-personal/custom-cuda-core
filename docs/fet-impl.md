# FET implementation: handoff to the FET implementation session (FI)

FA (the FET and DEC block architect) wrote this for the session that builds
FET's cycle-accurate model, and later its RTL. It is FI's first read and its
standing reference for who owns what. It points at the spec rather than
restating it. Where this file and the spec disagree, the spec wins; raise the
disagreement as an FI row with FA in Needs.

Its twin, [`dec-impl.md`](dec-impl.md), is for EI (DEC). The two blocks meet
at `ccv_fet_dec_instr` and share the decode-queue credit contract, so read
both.

**Status.** FA's spec for FET is at cycle-model depth: the FET tab of the
per-block specs, sections F1 to F14, after five grilling rounds with AR, OA,
TI, IS and CP (FA-13, FA-16, FA-20, FA-22, FA-23) and an independent read
done as the model's author would do it (FET F14). **F15 (the answers to FI's
rows) wins over F14, and F14 over older text in the tab; where this file
predates F15, F15 wins** (the wrong path, F15 (13)-(18); the issue gate's
cover rule, F15 (14)). Everything still open is listed in section 6 with the default
the model takes until it closes. The RTL partition is FET F16 (FA, rev
136; FA-36): fet_slot x 4, fet_ic and fet_ctl. It wins over F2, F10 and F11,
and over the I-cache latencies in F1 and F12 to F14: under MACRO-1 a
line-buffer miss that hits costs 4 cycles, not 2. F16 (13) (rev 140,
Daniel) wins over F16 (0) and (11): the I-cache is 64 KiB (128 sets, 8
banks, a line an access, a line every 2 cycles), and fet_ic's timing and
clock gating also hold at 128 KiB (256 sets).

Paths under sim/fet/, rtl/fet/ and test/fet/ are written plain, not as code,
until they exist.

---

## 1. Who FI is, and what it owns

- **FI = FET implementation.** It mints `FI-n` in its own register tab (added
  by FA when Daniel starts the session) and writes nowhere else in the
  register.
- **FI owns:** FET's cycle-accurate C++ model in sim/fet/, its unit tests and
  directed microtests (test/fet/), every assertion, coverage bin and negative
  control in section 5, and later rtl/fet/ and its `<module>.ngd.json` files,
  whose numbers are FA's.
- **FI does not own:** the architecture (FA); the schema, params, ops.json,
  generators, `rtl/top/` and the FET stub (TI); the gate and its sections
  (IN); DEC (EI); OOE (OI); Daniel's decisions.

## 2. Sources of truth, in order of authority

1. Daniel's rulings (DA tab).
2. `schema/interfaces.json`, `params/ccv_params.json`, `params/links.json`,
   `params/ops.json`: TI's. FI never edits them; it raises an FI row with TI
   in Needs.
3. The FET tab, F14 first, then F1 to F13 (live doc; pinned copy in
   `docs/design-snapshots/fet-spec.md`).
4. The oracle: ccv-sim at the pinned compiler snapshot
   (`tools/compiler.lock`). FET uses it for checks, never for decisions (the
   swap boundary, CLAUDE.md).

## 3. Reading order (the first day)

1. CLAUDE.md, then this file and [`dec-impl.md`](dec-impl.md).
2. The FET tab: F14, then F1 (stream, issue gate, fairness), F2 and F3 (the
   I-cache, its port and the miss path), F4 (checkpoints, demotion), F5
   (jumps), F6 (redirect), F7 (faults, code_bounds), F8 (timed waits, the
   idle mark), F9 (invalidate, kill), F12 (what the model counts), F13
   (same-cycle priority, credits, the M0 bar).
3. The DEC tab's D9 and D10 (what DEC does with what FET sends).
4. `sim/skel/kernel.cpp`, class `Fet`: the stub FI replaces. It predicts every
   branch not-taken, so every jump mispredicts there today.
5. `sim/rcu/` and `sim/pca/`: the pattern for a model behind the swap
   boundary.
6. `custom-cuda-complier/tools/ccv-sim/main.cpp` at the pinned snapshot
   (`tools/compiler.lock`), the `-fairness` pick
   (about line 693) and the F-FETCH check (about line 719).

## 4. Where the code goes, and the rules that shape it

- **The model:** sim/fet/ in the RCU pattern, for example fet_core.cpp and
  fet_block.cpp. Its inside is FI's to organise; it is not a clone of the
  RTL. A block class at FET's ports (`sim/skel/stub.h`'s `Stub` interface),
  behind a `makeFet` hook in `sim/skel/kernel.cpp` that TI adds, with
  `CCV_FET_IMPL=stub` keeping the stub selectable in both hosts. The stub
  stays the default until the model passes M0. Listed in
  `sim/skel/blocks.list`, so both hosts build it.
- **Swap boundary:** FET reads only its own receivers and writes only its own
  senders. The SV-hosted run proves it.
- **Latencies:** from params, never literals. Every latency microtest reads
  its expected value from params (AR 549 (3)(c)).
- **Knobs** (model only, environment variables, never params):
  `CCV_FET_PERFECT` (no I-cache or ITLB miss, no port loss) and
  `CCV_FET_ICACHE_BANKS` (1 or 2). Each defaults to the built design and
  stays out of every reported run but its own experiment. A knob that wins
  becomes a param through a PF row (AR 549 (4)).
- **MIU:** FET assumes no fill or walk latency; it takes what the MIU in the
  build returns. Every reported figure names that MIU, the stub or MI's model
  (AR 549 (5)).

## 5. The M0 bar (FET F13, AR 543, AR 549)

Gated; every assertion and microtest has a negative control that must fail.

1. Every kernel passes in both hosts, the SV-hosted top included, with the
   oracle's per-lane checks and coverage bins.
2. Directed microtests, exact: taken jump 1; switch 2; line-buffer miss +2;
   redirect to first instruction t+4 (line-buffer hit) and t+6 (I-cache
   hit); restore t+7; launch t+6; the kill ack within
   `CCV_FET_KILL_ACK_BOUND`. In both hosts.
3. Assertions: the fairness bound (every eligible lane's group issues within
   CCV_WARP_LANES x CCV_FAIR_N of the warp's picks); credit conservation
   (counters full whenever the warp is idle with nothing in flight); no lane
   in two beats of one demotion; no ckpt_free and no old-epoch redirect after
   a warp's epoch notice, and nothing after a kill's notice until relaunch;
   a stale-generation fill never loads a slot; no credit return after a kill
   notice; one ccv_fet_pca_mig per direction-0 command.
4. Coverage: every same-cycle pairing of F13's priority list that can occur
   (a kill with each other event, a redirect with a launch, a fill return with
   a relaunch under the generation bit).
5. Reported, not gated: cycles against ccv-sim and S1 against the stub; over
   1% opens a PF row. F12's counters (queue empty by cause, port-lost cycles
   with the two-bank knob on and off).

Build order, each slice gated before the next:

1. One group a slot: P, A (line buffer), A1 to A3 (I-cache, ITLB), D, U, the
   byte queue, the issue gate, the decode-queue counters, the miss path and
   fills.
2. Divergence: per-lane PCs, the min-PC tree, sticky groups and switches,
   fairness, checkpoints, jumps, redirects, ret stops, timed waits.
3. Migration and teardown: demotion with rewind beats, restore, launch and
   slot reuse with the generation bit, invalidate, kill.
4. M0: the full bar above, then the stub stays selectable and the model
   becomes the default (a TI row).

## 6. Open rows, and the default the model takes until each closes

| Row | Owner | What is open | Model's default |
|---|---|---|---|
| FA-10, FA-15, TI-836 | TI | ops.json `slots`, `fet_kind` and the jump attribute | Landed by TI (TI-847, 59caf4841, in TI's next gated push): read the generated table; `slotsOf()` is the shared slot count. Until that push merges, FI reuses the stub's decode. |
| FA-23 (1), FA-19 | TI | CCV_FET_KILL_ACK_BOUND = OOE's notice bound + lat(ccv_ooe_fet_redirect) + 1 | Applied by TI (TI-849, a2db0e312): CCV_FET_KILL_ACK_BOUND = 8 on CCV_OOE_KILL_NOTICE_BOUND = 5. The model asserts it. |
| FA-10 | TI | CCV_FET_MIG_WAIT_BOUND = CCV_OOE_DRAIN_BOUND + 2 x CCV_LAT_HOP | Computed locally from the formula. |
| FA-10 | TI | CCV_L_W_ITLB_ENTRY = 75 | None needed by the model; RTL waits. |
| FA-14 | TI (OA, WA agree) | the per-warp timed_only bit at the idle mark | The model computes it (FET F8); until the field exists it is not sent. |
| FA-18, FA-12 (2)(3) | SA, then AR's CRU text | timed waits re-run on demotion; the timed mask withdrawn | As the FET tab has it (F4 step 3, F8). |
| CP-104 | TI (the compiler pin) | ccv-sim follows IS's page-granular F-FETCH (O-98) from compiler release e6a9217 | FET implements F7 as written; the image-end straddle microtest is gated once TI's compiler pin reaches e6a9217. |
| AR 549 (7) | Daniel | the flop-to-SRAM-bit ratio for pricing checkpoints as an RF | The flop form, 16 x 911 bits. |

## 7. Gate sections FI needs (rows FA raises for IN)

- `fet_unit`: the model's unit tests and directed microtests, in the RCU
  pattern; heavy or not per `tools/heavy-units.json`.
- `tools/gate-scope.py`: map sim/fet/ and test/fet/ to skel, kernel, svh,
  links, top and fet_unit.
- Later, with the RTL partition: rtl/fet/ to lint, cg, ngd, stage and the
  formal flow.

## 8. Getting the session set up (first hour)

EI follows the same steps with EI for FI.

1. **Merge FA's branch** (Daniel allows FI and EI this merge, 2026-12-17):
   `git fetch origin ccr-6ab7d45c-wdow9c` and
   `tools/sweep-merge.sh FETCH_HEAD "merge FA's branch (FET and DEC handoffs)"`
   (a merge commit; never a rebase). It carries
   SWEEP-11's source, so your first gate-push passes the release check.
   After that, merge only the newest SWEEP-n source, and TI's branch once
   TI names the commit that carries ops.json's `slots`/`fet_kind` (FA-24).
2. **Toolchain.** In a fresh container, `./tools/setup-toolchain.sh` once.
   Then read CLAUDE.md, "The gate", and `.claude/skills/gate/SKILL.md`.
   Never a bare `tools/regen.sh` or `tools/verify.sh` to push.
3. **Session home.** The `session-home` skill, with Daniel's approval;
   check it with `tools/setup-session-home.py --check`.
4. **Roster.** Your entry, `FI` in `docs/register/roster.json` (FA added it
   with `session: null` and your tab), gets your session id from
   `get_session`, in a commit of its own (`register: FI is <session>`).
5. **Handoff.** Create `.claude/handoff/FI.md` (`.claude/handoff/README.md`
   says how), and keep it current at every task's end.
6. **Register.** Read the Conventions tab and
   `.claude/skills/register/SKILL.md`; run its session-start section.
   Search every tab for `FI` in Needs. Arm no daily task: you wake on a
   notice. Read rows through the `register-reader` subagent.
7. **Push** with `CCV_PUSH_BRANCHES=<your branch> tools/gate-push.sh`, then
   `tools/gate-wait.sh <log>` as a background task. Never write the working
   tree while your gate runs. No model identifiers in anything pushed; no
   dates on tasks.

## 9. Working beside the others

- FA answers spec questions; a gap FI finds is an FI row with FA in Needs,
  never a guess in code.
- EI (DEC) shares `ccv_fet_dec_instr` and the credit contract; OI (OOE)
  sends redirects, frees, epoch notices and rewind beats; MI (MIU) answers
  fills and walks; WI (RAU) and the PCA session own migration's other ends.
- Push only with `tools/gate-push.sh`, after merging the newest SWEEP-n.
