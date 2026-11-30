# RAU implementation: handoff to the RAU implementation session (WI)

WA, the RAU and PCA architect, wrote this on 2026-11-30 for the session that
builds the RAU. WA was named by Daniel (DA tab revs 139-140). This file is
WI's first read and its standing reference for who owns what. It points at
the spec rather than restating it, so the two cannot drift apart. Where they
disagree, the spec wins; raise the disagreement as a row.

Its twin for the PCA is [`pca-impl.md`](pca-impl.md). Read section 5 there
too, since the two models meet at every migration.

**Status (2026-11-30).** The RAU tab of the per-block specs is at model
depth, rev 96. WA-1 to WA-19 are answered and folded in:

- grid intake and the never-fit check;
- whole-CTA admission in order;
- the SPM and barrier fits;
- launch;
- the demotion triggers, the occmo3 rule, the residency guard and RAU's own
  fallback;
- drained, restore, exit and retire;
- the kill, its epoch and its watchdog;
- reset;
- output arbitration;
- the refusals, bins and controls M0 holds the model to.

WA-19 is settled by MA-58: MIU's drain bit now counts every write to SPM
too. AR-478 confirms that SPM answers a write only once it is in its bank
(a partial-word RMW a cycle later). Neither moves anything in RAU (section 7).

**WA's Phase 2 is not done.** There is no RTL partition, per-cycle stage
table or port NGD budget yet. That is WA's next work after the model's first
figures. So WI starts with the model, which needs only the tab, and the RTL
phases wait on Phase 2 (section 6).

**The model comes first**, as for the RCU, MIU and DCU. It must cover every
important event, and it may evolve as the RTL uncovers timing limits.

Paths under sim/rau/, rtl/rau/ and test/rau/ are written plain, not as code,
until they exist (the docs check holds every code path to the tree).

---

## 1. Who WI is, and what it owns

- **WI = RAU implementation.** It mints `WI-n` in its own register tab and
  writes nowhere else in the register.
  - Register: https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5, tab WI.
    AR reserved its Conventions row (DA tab rev 140). WA adds the tab, and
    the roster entry with its node id, when Daniel starts WI.
- **WI owns:**
  - the RAU's cycle-accurate C++ model, sim/rau/, behind the swap boundary,
    and its lock-step with the RTL. A change to either that changes what the
    other must do lands in both, in one commit;
  - the RAU's RTL, rtl/rau/, once WA's Phase 2 gives its partition;
  - its units, benches and fixtures, test/rau/;
  - the RAU-internal assertions, which the model flags as the same
    never-happens conditions;
  - every refusal, coverage bin and negative control in section 5. This
    includes three sets: the never-fit launches for each cause (CP-88 (D):
    the compiler and ccv-sim refuse only over-limit kernels and launches);
    the reuse-after-kill run (MI-94, WA's response); and RAU's half of the
    drain-bit controls (TI-683, WA-19);
  - the statistics the spec asks the model to report;
  - its `<module>.ngd.json` files, whose numbers are WA's (section 4).
- **WI does not own:**
  - **The architecture.** WA owns it. A change to a contract, a structure, a
    policy, a port budget, the partition or an exit criterion is a `WI-n`
    row with WA in Needs. Build what the spec says, even when it looks
    improvable, until WA answers. Where the model finds the spec silent, ask;
    WA folds the answer into the tab.
  - **The schema, parameters, generators, gate and `rtl/top/`, and every
    stub**, the RAU and CRU stubs included. TI owns them, and the RAU stub
    stays selectable for A/B runs. A change is a `WI-n` row with TI in
    Needs, never a direct edit (CLAUDE.md, "Sessions working side by side").
  - **The PCA.** PI implements it, from [`pca-impl.md`](pca-impl.md). WA
    owns the RAU-PCA contract. A question about what PCA sends goes to WA;
    one about when PI's model sends it goes to PI.
  - **The neighbours' sides of a contract.** OA and OI own OOE: the status,
    drained, demote, alloc and the kill ack. RA and RI own RCU: the
    migration pairing and its credits. MA and MI own MIU: `miu_cta`, ready,
    the drain bit and the kill quiesce. SPM, SYU, FET, DEC, CRU and every
    cross-block question go to AR; ISA questions go to IS.
  - **Decisions that are Daniel's:** cost, scope, waivers and the free-slot
    order's default (PF-56). WI states the measured figures; Daniel decides,
    and his answer goes in the DA tab.
- **CLAUDE.md** in this repo is written for TI ("This session is TI"). Read
  it for the gate and the coding rules, which bind WI exactly as they bind
  OI, RI and MI. Your role is this section's.

## 2. Sources of truth, in order of authority

| What | Where |
|---|---|
| Ports, fields, widths, channel contracts | [`schema/interfaces.json`](../schema/interfaces.json); per channel in [`payload-spec.md`](payload-spec.md) |
| Every size and latency | [`params/ccv_params.json`](../params/ccv_params.json), generated into `sim/generated/ccv_params.h` and `rtl/generated/ccv_params_pkg.sv`. Never hard-code a number that has a parameter |
| **The RAU spec**: everything inside the block | *CCV per-block architecture specs*, RAU tab: https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35. Pinned copy, which grep can reach: [`design-snapshots/rau-spec.md`](design-snapshots/rau-spec.md). The live doc wins |
| The PCA spec, RAU's partner on every migration | the same doc, PCA tab ([`design-snapshots/pca-spec.md`](design-snapshots/pca-spec.md)) |
| Why each decision is what it is | the WA tab of the register (WA-1 onward, and WA's responses table), with each answerer's response in their own tab; Daniel's rulings in the DA tab |
| How WA got here | *CCV RAU Architecture* (https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y; [`design-snapshots/rau-arch.md`](design-snapshots/rau-arch.md)), AR's seed. The tab supersedes it wherever they differ |
| OOE's side: status and its triggers, drained, refused, demote, alloc, the kill ack and its bounds | *OOE microarchitecture, Stage 4*: https://claude.ai/artifact/7tpEyGaCvfdvYYWUQJvJSU ([`design-snapshots/ooe-microarchitecture.md`](design-snapshots/ooe-microarchitecture.md)); OA 585 to 587 |
| RCU's side: the migration pairing, its credits, the kill drain | *CCV RCU Architecture* ([`design-snapshots/rcu-arch-migration.md`](design-snapshots/rcu-arch-migration.md) and [`design-snapshots/rcu-arch-done-kill-reset.md`](design-snapshots/rcu-arch-done-kill-reset.md)); RA 183, RA 184 |
| MIU's side: `miu_cta`, ready after the discard, the drain bit, the kill quiesce | the MIU tab ([`design-snapshots/miu-spec.md`](design-snapshots/miu-spec.md)); MA-56, MA-57 |
| The kill and wake rule every block follows | the Common tab of the per-block specs |
| Coding rules: NGD, clock gating, reset, stage tags, lint | [`rtl-coding-style.md`](rtl-coding-style.md) and CLAUDE.md |
| What is open repo-wide | [`open-items.md`](open-items.md) |
| The nearest precedents | [`miu-impl.md`](miu-impl.md) and [`rcu-impl.md`](rcu-impl.md) (the shape of this file); `sim/rcu/`, `sim/miu/` and `sim/ooe/` for how a block model sits behind the swap boundary |

## 3. Reading order (the first day)

1. **This file**, then [`pca-impl.md`](pca-impl.md) section 5.
2. **The RAU tab**, all of it. It is your work plan for the model:
   - Structures and States: the tables, and the three state machines;
   - Flows: grid intake, admission, launch, demotion, drained, restore, exit
     and retire, kill, and the watchdog and reset paragraphs under Kill;
   - Policy and knobs: the residency guard, the free-slot order, the
     fallback trigger, and the knob table;
   - Output arbitration;
   - **What the model checks and shows**: section 5's refusals, bins and
     controls;
   - Deadlock freedom: each row is an invariant the model checks.
3. **The PCA tab**: what PCA promises RAU, namely done on each migration,
   the save and restore times, the ue on a restore, and the kill ack.
4. **The WA tab of the register**, WA-1 to WA-19 and WA's responses. They
   hold why each rule is what it is, and the answers' row numbers that the
   tab cites.
5. **The RAU stub, `class Rau` in `sim/skel/kernel.cpp`.** This is the
   behaviour every kernel passes with today, and the model's head start
   (section 5). It has no grid intake or admission: every warp waits from
   cycle 0. Its timing is not the spec's. `class Pca` follows it.
6. **OOE's status and drained**, in the OOE doc and in `sim/ooe/`: how the
   triggers are raised (OA 585), and what refused means (TI-25 as ruled).
7. **The precedents:** [`miu-impl.md`](miu-impl.md) sections 4 and 5, and
   [`rcu-impl.md`](rcu-impl.md).

## 4. Where the code goes, and the rules that shape it

- **The model:** sim/rau/, in the RCU and MIU pattern:
  - Its inside is WI's to organise. It is not a clone of the RTL's modules
    and registers (Daniel, 2026-11-02, for the RCU; the same holds here).
  - A block class at RAU's ports (`sim/skel/stub.h`'s `Stub` interface),
    behind a `makeRau` hook in `sim/skel/kernel.cpp` that TI adds, beside
    `makeRcu` and `makeDcu`. `CCV_RAU_IMPL=stub` keeps the stub selectable
    in both hosts, and the stub stays the default until the model passes M0
    (section 6).
  - Unit tests beside it, run by a `check-rau-unit` job TI wires.
  - Listed in `sim/skel/blocks.list`, so both hosts build it.
  - `tools/gate-scope.py` does not map sim/rau/ yet; TI adds it with the
    hook.
- **CRU's side is a stub.** The grid beats, `launch_enable`, `kill_grid`,
  `kill_req`, the CSRs and the `grid_evt` counter are TI's CRU stub. The
  model's directed runs (a host kill at a cycle, a grid with a stale ASID,
  two grids in flight) need knobs on that stub. Each one is a row with TI in
  Needs.
- **RTL modules: none yet.** WA's Phase 2 gives rtl/rau/'s partition, each
  module's per-cycle stage table and its port budgets.
  - The rules that will bind it are CLAUDE.md's and
    [`rtl-coding-style.md`](rtl-coding-style.md): 25 NGD flop to flop with
    the fanout term; 12 per port side unless budgeted; local clock gating
    (CG-5, RST-1, DCGE ≥ 75%); stage tags; the Yosys shim; sizes as module
    parameters defaulting to `ccv_params_pkg`; reduced units for loops; and
    heavy units listed in `tools/heavy-units.json`.
  - Port budgets are WA's numbers. Transcribe them into
    `rtl/rau/<module>.ngd.json` with `"by": "WA"` and a `why` citing the tab
    and its revision. A port that needs a budget the table lacks is a `WI-n`
    row with WA in Needs. Never pick a number yourself.
- **Design for the gate from day one.** Three parts of RAU are the ones the
  gate will bind:
  - The admission search. Nine candidate bases, one per cycle, each against
    eight intervals, so the RTL must admit within `CCV_RAU_ADMIT_LAT` (10).
  - The kill mask's fan-out: 32 bits to eight receivers, held until every
    ack is in.
  - The grid payload: 8 × 448 bits, read once per launch. It is a register
    file candidate.

  Report each one's depth from the model's structure as soon as you have
  it, so Phase 2 can budget it.
- **Block boundaries:** every boundary has a flop on each side, built by the
  interface module (`ccv_common_rpt`). Each channel's payload cycle counts
  from RAU's interface flop. Build from the latency parameters, never from
  literals.

## 5. The model, and how the RTL is verified against it

**What "cycle-accurate" means here** (Daniel, 2026-11-02, for the RCU, and
2026-11-10 for the blocks after it): cycle-accurate in how the model drives
its interfaces and when the interesting events happen. It tracks and models
every hazard, stall, hold and idle period, but it does not clone the RTL's
structures.

The model must get these right, cycle by cycle:

- **Its interfaces.** Every RAU output goes on the cycle the tab gives it,
  with its payload:
  - `fet_launch` exactly one cycle after its `ooe_alloc` launch;
  - `miu_cta` at least one cycle before a CTA's first `fet_launch`;
  - the three migration commands in one cycle;
  - `syu_alloc` demote in the cycle of its `ooe_demote`;
  - the kill's mask and epoch one cycle after `kill_valid`.

  Every input is taken on its cycle. Losers of output arbitration hold their
  pending bit, as the tab's table orders them.
- **Its events**, each on its cycle, through the existing event mechanism
  (`emit`, `sim/skel/stub.h`): the bins below.
- **Its decisions, from registered state only.** Demotion reads the status
  registered at t and decides at t + 1. Admission runs a search of up to 10
  cycles. No decision reads ccv-sim's oracle (the swap boundary).
- **Sleep and idle:** every period in which the block, or a part of it, does
  nothing. The clock-gating scenarios depend on them.

**The stub as a head start.** Take its port handling, its migration
sequencing and cap, its place reservation, `isReady`, its demotion rules and
its controls' hooks. Leave its timing and its start-up, since every warp
waiting from cycle 0 is not admission. The stub stays TI's, and selectable
for A/B runs.

**The swap boundary binds the model.** It sees ports only, and uses the
oracle for checks, never for decisions (CLAUDE.md, "The swap boundary").
`tools/check-sv-hosted.sh` proves it. RAU keeps every count from its own
receivers: places, migrations, credits, acks and the drain bit.

### What the model must do beyond the stub (the obligations)

Each is in the tab; this list is where to find it.

| Obligation | Tab section, and the rows |
|---|---|
| Grid intake: nine beats into staging; the never-fit check in order (cause 0 T zero or over 1,024, 1 SPM, 2 barriers); a live or all-ones tag (cause 3); an ASID not the core's current one (cause 4); accepted, error, and a 0-CTA grid accepted then done | Flows, Grid intake; WA-6, WA-17 (4), WA-18 (1) and (2), AR 469, AR 475, AR 476 |
| Whole-CTA admission, in order and never past the head: contexts, a CTA slot, the SPM first fit of 9 candidates in 128 B granules, the first free barrier run. A RETIRING interval is dirty until its zero is done. Admission completes within `CCV_RAU_ADMIT_LAT` | Flows, Admission; WA-2, WA-4, WA-8, AR 468 |
| Launch: `ooe_alloc` with the dispatch state, `fet_launch` one cycle later with `live_mask` and `code_bounds`; `miu_cta` in inclusive bytes, with an empty interval as base 128 and limit 0 | Flows, Launch; WA-10 (16), AR 473 (b), MA rev 330 |
| Demotion: the trigger decode (MLC, re-sent every 75 cycles; barrier, once per timer start); the six conditions, each decline its own bin; occmo3 with `memops_out` read only on an MLC trigger; P = 8 on an MLC trigger or the fallback only; the place reserved at the demote send; the migration cap of 4 counted from the demote send | Flows, Demotion; Policy, Residency guard; OA 585, RA-28, DA rev 139 |
| The fallback trigger: the ready order, the count while every slot is held, `demotion_threshold`, the longest-resident eligible warp, and the freed slot to the first waiter | Policy, the fallback trigger; WA-16 (3), AR 471, O-60 |
| Drained, normal and refused; an `exited` held while DEMOTING; PARKING to PARKED at PCA's done | Flows, Drained; TI-25, WA-11 (6) |
| Restore: both ready bits; restore-allocate, direction 1, restore-activate; the provisional restore knob | Flows, Restore; MA rev 330, PF-41 |
| Exit and retire: the drain bit read after the CTA's last exit; `spm_zero`; `zero_done` matched to the oldest; barrier free; the grid's done | Flows, Exit and retire; AR 475, MA-56, TI-683, WA-19 |
| The kill: three kinds; `kill_valid`, then mask and epoch; held until every ack it waits for (8, or 7 on a machine check); acks counted by epoch; a kill covers only its contexts; the late `rau_rcu_mig` credit; `grid_evt` killed with its cause; the machine check's dead latch; preemption and queuing | Flows, Kill; AR 389, AR 469, AR 473, RA 184 |
| The watchdog: `kill_limit` from `CCV_RAU_KILL_LIMIT`, escalation to a machine check, cause 2, and the sticky status naming who is out | Kill, Watchdogs; WA-18 (3), MA-57, TI-686 |
| The demotion bound, asserted in the model only (migrations have no RTL watchdog): a demotion's PCA done comes within `CCV_OOE_DRAIN_BOUND` (OA 587), plus PCA's save of about 72 cycles, plus RCU's credit wait | Kill, Watchdogs; OA 586, OA 587 |
| Reset: `rst_n` is the warm reset; the whole-SPM zero before the first admission; `launch_enable` 0 from the cold reset; credit counters reset with their far ends; CSRs kept | Kill, Reset; AR 469 (6), (9), AR 474, RA 183 (15) |
| Output arbitration, channel by channel | Output arbitration |

### Refusals, coverage bins and controls

The tab's "What the model checks and shows" is the list; build from the live
tab, not a copy. In outline:

- **Refusals** fail the run. They cover:
  - an input about a context in a state that cannot take it;
  - a `zero_done` with nothing outstanding;
  - grid beats out of order;
  - a broken Deadlock-freedom invariant;
  - at the end of the run, anything still held.

  An ack of a past epoch is not a refusal.
- **Coverage bins.**
  - The stub's eleven are kept.
  - New for admission and grids: `admit_wait_*`, `launch_error_*` and
    `grid_done`.
  - New for demotion: `decline_*` for each declining condition, and the
    fallback's bins.
  - New for kills: `kill_host_partial`, `kill_mid_migration`,
    `kill_machine_check` and `kill_stale_ack`.
  - New for shape: `cta_wider_than_tier1`.

  Each must be hit at M0 by a kernel or by directed stimulus, with a control
  that must fail (DA 119).
- **Negative controls (`CCV_BREAK`).**
  - The stub's four are kept: `demote-no-place`, `ignore-refused`,
    `demote-unwanted` and `rau-mig-over-cap`. `tools/check-kernel.sh` runs
    them today.
  - New: `admit-per-warp`, `place-at-drained`, `no-P`, `admit-into-dirty`,
    `ignore-epoch`, `kill-free`, `fallback-to-order`, `P-on-barrier`,
    `ignore-drain` and `no-watchdog`.
  - One knob control: `spinwarp` under `CCV_RAU_DEMOTE=off` must hit the
    step limit.

  Never weaken a control to get green. A control that stops failing is a
  finding, and gets a row.

### The kernels M0 needs, and who writes each

CP exports the kernels it owns once this file names them (CP-88). TI's pin
bump to compiler 6536de5 brings the compiler's `ccv-grid.py`, `spinwarp`, ccv-sim's
`-all-faults` and its launch refusals.

| Kernel or run | Writes it | Note |
|---|---|---|
| Multi-CTA grids that fill SPM and barriers, past 8 CTAs | CP: the kernel and its `ccv-grid` spec | `admit_wait_spm`, `admit_wait_bar`, `admit_wait_cta` |
| A CTA wider than tier 1 with `bar.sync` | CP, unless an exported kernel already is one (WI checks the corpus first) | `cta_wider_than_tier1`; control `admit-per-warp` |
| Two grids in flight, with different T | CP: a `ccv-grid` manifest, as check-grid.sh's 12 CTAs of 96 threads and 10 of 64 | the head and `grid_done` order |
| A host kill of one of two grids | WI: a directed run on CP's two-grid manifest, through a CRU stub knob (TI) | `kill_host_partial`, `kill_mid_migration` |
| Back-to-back kills | WI: directed | `kill_stale_ack`; control `ignore-epoch` |
| A fault in warp 1 of a CTA | CP: the kernel, exported with `-all-faults` | the fault kill covers every live grid |
| A cross-warp spin-wait | CP: `spinwarp` (CP-88, done) | the fallback's bins. With `CCV_RAU_DEMOTE=off` it must hit the step limit |
| A never-fit launch for each cause, 0 to 4 | WI: directed launches of valid kernels | `launch_error_*`; one control each |
| SPM reuse by a CTA that reads `.shared` before writing it | CP: the kernel | control `admit-into-dirty` |
| The same reuse after a host kill | WI (MI-94, WA's response) | the kill path's retire and zero |
| A `.shared` store still in MIU at its CTA's last exit, then a CTA on the same interval | CP: the kernel. MI: the MIU side and its control `drain-skips-spm`. WI: the run and RAU's control `ignore-drain` | WA-19, MA-58 |
| The thrash check | WI: directed | control `no-P` |
| A machine check: one receiver never acks | WI: directed (a receiver held by `CCV_BREAK`) | `kill_machine_check`, the watchdog |

### Verification, in order (as `rcu-impl.md` section 5)

1. **The model (M0):** every kernel on both hosts against ccv-sim's oracle,
   with the PCA stub and then with PI's PCA model once it runs. Every
   control fails; every bin is reached; the unit tests and the never-happens
   checks pass. Report kernel cycles against the stub's on S1, cm32 and
   cm128. The deltas against the stub are checked against Daniel's 0.2% bar
   (DA 114).
2. **Module benches** (test/rau/), once Phase 2 gives the modules: directed
   tests from the tab's per-cycle tables, with outputs checked against the
   model's where they are block outputs or events.
3. **Block lock-step:** the RTL against the model at the ports and events,
   every cycle, driven by ccv-skel port traces recorded with the model in
   place.
4. **In the SV top:** `tools/check-sv-hosted.sh` with the RTL in place, every
   kernel and control, and no divergence from the C++ host.

**Lock-step is at the ports and the events, and it is permanent.** A change
that moves behaviour there changes the model and the RTL in one commit. When
the RTL finds a timing limit, the model changes with it, the tab changes by a
WA row when a contract moves, and the bins re-run.

## 6. Build order and exit criteria

Each phase ends in a row in WI's tab: the figures against the criteria, the
commit, WA in Needs, and DA where a decision is Daniel's. Use `run-tabulate`
for sweeps and `gate-triage` for a red gate.

| Phase | Build | Exit, and who reads the row |
|---|---|---|
| 0, setup | section 8 | roster, session home, handoff and sweep task in place; the first `WI-n` row (TI's hook, job and stub knobs) raised |
| 1a, the block at its ports | sim/rau/ with the stub's function: launch, demotion, migration, restore and exit, at the tab's timing | every kernel and control the stub passes still passes on both hosts, with the model in place |
| 1b, grids and admission | intake, the never-fit check, whole-CTA admission, the SPM and barrier fits, retire, zero and the drain bit | the grid kernels and never-fit runs; the admission bins and controls |
| 1c, the kill | the three kinds, the epoch, the hold, the watchdog and reset | the kill runs and controls |
| 1d, M0 | the fallback, occmo3 and P as specified; every refusal, bin and control; statistics | every kernel and control passes on both hosts, every bin is reached, and cycles are reported against the stub's. TI flips `makeRau`'s default. **WA reads it** and folds anything the tab failed to say into it |
| 1e, with PI's model | both models in place together | every kernel and control passes with both; the migration bins reached with PCA's real timing |
| 2 onward, the RTL | each module WA's Phase 2 lands | per module, a bench against the model, then check-cg and check-ngd at the tab's budgets. Then the whole block as a sum of parts, lock-stepped against the model in the SV top. **WA reads it** |

## 7. What WI waits on

Each item is a parameter or a field with the default the model builds with.
None blocks the model.

| Item | Owner | Row | Default, and what moves it | Meanwhile |
|---|---|---|---|---|
| The grid channels, `spm_zero` and `zero_done`, `memops_out`, `grid_cause` at 3 bits, `asid` on `ccv_cru_rau_cfg`, `ccv_miu_rau_drain` and `CCV_LAT_DRAIN_SLACK`, `CCV_RAU_KILL_LIMIT` and `CCV_PCA_KILL_ACK_BOUND` | TI | TI-675, TI-679, TI-683, TI-684, TI-686 | applied on TI's branch and gate-scratch/TI-pf55; they land with TI's next gate | build behind the named fields; merge TI's branch when its notice says it landed |
| The `makeRau` hook, sim/rau/ in blocks.list and gate-scope.py, the `check-rau-unit` job, the lock-step job, and the CRU stub's knobs (a host kill at a cycle, a stale ASID, two grids) | TI | your first `WI-n` row | — | develop the model under its unit tests |
| The stub's own catch-up (whole-CTA admission, the fallback's waiter, the barrier trigger's exemption, cause 4, the drain wait) | TI | WA-5 (c), WA-18 (4) | — | A/B against the stub only where it agrees |
| The compiler pin bump to 6536de5 | TI | WA-6, CP-86, CP-88 | — | hand-written grid manifests |
| `demotion_threshold`'s reset value | OI's run, then WA | AR 471, WA's response | 50 today; WA proposes 2,048 | build it as a CSR from `ccv_cru_rau_cfg`; run both |
| The free-slot order's default | PF-56's sweep, then Daniel | WA-3, AR 468 | `launch`; `age` after PF-56 | implement all three orders behind `CCV_RAU_SLOT_ORDER` |
| OOE's term in `CCV_RAU_KILL_LIMIT` | OI, then TI | OA 587 | 49,248, set by MIU's term | nothing waits |
| The drain bit's doc for SPM writes, and the SPM stub's RMW answer a cycle later (TI) | TI | WA-19, MA-58, AR-478 | settled: the bit counts `.shared` stores, st.pred `.shared` and A3 | build RAU's side as specified: zero only after the bit |
| Whether a barrier run may cross one of SYU's 16-entry groups | AR | RAU tab, open item 6 | first fit over the whole 64-entry map | keep the fit in one function |
| WA's Phase 2: the partition, stage tables and port budgets | WA | — | — | the model |

## 8. Getting the session set up (first hour)

1. **Roster.** Write your session id into `docs/register/roster.json`, entry
   `WI` (WA adds it, with your tab's node id, when Daniel starts you), in a
   commit of its own.
2. **Session home.** Run the `session-home` skill so `.claude/settings.json`
   and `.claude/agents/` reach a session that runs from `/home/user`. It
   writes into the home directory, so ask Daniel first. Check it with
   `tools/setup-session-home.py --check`.
3. **Handoff.** Create `.claude/handoff/WI.md`: your working rules, branch,
   bookmarks, runs in flight and open work, most urgent first, in a few kB.
   Keep it current at every task's end.
4. **Register:**
   - Read the Conventions tab and `.claude/skills/register/SKILL.md`.
   - Search every tab for `WI` in Needs.
   - Create your daily sweep task as the skill's section 5 says, at minute
     51. The series runs AR 3, OA 7, TI 11, OI 15, CP 19, IS 23, RA 27,
     RI 31, MA 35, MI 39, DI 43, WA 47; PI takes 55. Ask OA to add WA, WI
     and PI to the skill's series.
   - Your sweep's merge skips release and gate-scratch/*.
   - Read rows through the `register-reader` subagent. Ring a notice only
     for a row that asks something of its receiver.
5. **Toolchain.** In a fresh container, run `./tools/setup-toolchain.sh`, then
   `./tools/regen.sh`. Then read CLAUDE.md, "The gate".
6. **Branch.** Work on the branch your session was given, and never push to
   another agent's. Merges take merge commits, never a rebase or a
   force-push. Merge with `tools/sweep-merge.sh`: git's own recursive merge
   can run for minutes on this tree.
   - Push with `tools/gate-push.sh` (the scoped gate), with
     `CCV_PUSH_BRANCHES` set to your branch. It detaches, so follow it with
     `tools/gate-wait.sh`.
   - Name each commit you want merged in your tab.
7. **No model identifiers** in commits, code comments or anything pushed. No
   dates on tasks (Daniel, 2026-11-16): order work by priority.

## 9. Working beside the others

- **WA** answers every architecture question, in WA's responses table, and
  folds each answer into the tab and its snapshot. Expect WA to review each
  phase's exit row against the tab.
- **PI** builds the PCA model beside yours. Agree in your tabs the order in
  which you land migration timing, so each model passes against the other's
  stub first and against the other's model second.
- **TI** applies schema, parameter, stub, control and gate changes, and
  merges your named commits.
- **OA and OI, RA and RI, MA and MI** own the status and drained contract,
  the migration pairing, and `miu_cta`, ready and the drain bit. Ask the
  architect what a block sends, and the implementer when its model sends
  it.
- **CP** writes and exports the kernels section 5 gives it, and the grid
  tooling.
- **AR** owns the cross-block contracts, the top-level parameters, and SPM,
  SYU, FET, DEC and CRU.
- **RH**, Daniel's run helper, can take long runs. Ask Daniel first. RH has
  no register tab.
- **Daniel** starts this session and reads the DA-tagged rows.
