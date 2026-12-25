# RAU implementation: handoff to the RAU implementation session (WI)

WA, the RAU and PCA architect, wrote this on 2026-11-30 for the session that
builds the RAU. WA was named by Daniel (DA tab revs 139-140). This file is
WI's first read and its standing reference for who owns what. It points at
the spec rather than restating it, so the two cannot drift apart. Where they
disagree, the spec wins; raise the disagreement as a row.

Its twin for the PCA is [`pca-impl.md`](pca-impl.md). Read section 5 there
too, since the two models meet at every migration.

**Status (2026-12-02).** The RAU tab of the per-block specs is at model
depth, rev 157 (rev 157: RA 202 (2)'s demotion row gap, rows at most K = 4 cycles apart; revs 150-156: TI-712's kill figures, `CCV_MIU_KILL_QUIESCE` 4,121 and `CCV_RAU_KILL_LIMIT` 8,250, and `grid_cause` 2 for every machine-check kill, WA tab rev 86). Your rounds 1 and 2 (WI-2 to WI-28) are answered in the WA
tab (revs 59-83) and folded into the tab, which wins over this file where
they differ. Rev 149 adds round 2: `first_ctaid` honoured (TI-707), the
WI-27 barrier trigger, the bound of 20 from WI-28, TI-700's layers, AR 488's
and MA-63's provisional restore, the forced direction-1 command at a kill
(re:PI-7, RA 197-200), and the tiering, bins, events and formal list.
Round 1 brought the CTA age matrix, in-place grid staging, DEMOTING_EXITED, the
new bins `kill_host_stale` and `decline_kill`, and the stat
`rau.mig_done_max` among them. WA-1 to WA-28 are answered and folded in:

- grid intake and its checks;
- whole-CTA admission in order;
- the SPM and barrier fits;
- launch;
- the demotion triggers, the occmo3 rule, the residency guard and RAU's own
  fallback;
- drained, restore, exit and retire;
- the kill, its epoch, the machine check and the watchdog;
- reset;
- output arbitration;
- the refusals, bins and controls M0 holds the model to.

WA-19 is settled by MA-58: MIU's drain bit counts every write to SPM too.
AR-478 confirms that SPM answers a write only once it is in its bank (a
partial-word RMW a cycle later). Neither moves anything in RAU.

**Round 2 is answered.** AR (AR 479, 480 and 484), OA (OA 589 to 593), OI
(OI-305), RA (RA 185 to 187), RI (RI-85), MA (MA-59, MA-60 and MA's
responses), MI (MI-100, MI-101), DI (DI-95), IS, CP (CP-89, CP-90) and TI
(TI-691, TI-692) answered WA-20 to WA-28. The tab carries each answer beside its row.

**Daniel settled the rest in DA 141 (AR 485).**

- WA-20 (7): RAU latches a fault-identity register at the first fault
  kill's start, and the host and CRU's fault record read it as RAU's CSRs
  0x08 and 0x0C; `grid_evt` does not widen (section 5).
- WA-20 (8): how M0 counts a kernel's cycles (section 5, Verification).
- WA-20 (9): forward progress is promised only to warps of admitted CTAs,
  resident or parked. IS writes the ISA text, and you implement the bound
  (section 5).
- WA-24 (11): the warm reset keeps memory, by MLC's recall before `rst_n`
  (MA's (c); section 5, the Reset row).

Still open:

- MI's owed items (section 7).
- TI's WA-29 and WA-31 (section 7). WA-29 is `CCV_FET_MIG_WAIT_BOUND`,
  which joins once OI's fixed terms land. WA-31 adds the fault-identity
  CSRs to the block-window table with task 118. WA-30's
  `CCV_PCA_KILL_ACK_BOUND` of 28 (RI-85's 8-cycle loop, RA 187) is in
  ce6eb9b3 (TI-697).
- TI's task 118 and TI-691 (15) (section 7).

AR has nothing open beyond Daniel's.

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
    drain-bit controls (TI-683, WA-19). The `drain_wait` bin and the stat
    `rau.drain_wait` are yours, since only RAU sees a slot's last exit
    (MI-101);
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
| OOE's side: status and its triggers, drained, refused, demote, alloc, the kill ack and its bounds | *OOE microarchitecture, Stage 4*, the live doc: https://claude.ai/artifact/7tpEyGaCvfdvYYWUQJvJSU, with OA 585 to 593 and OI-305. Its snapshot, [`design-snapshots/ooe-microarchitecture.md`](design-snapshots/ooe-microarchitecture.md), is rev 238 and predates OA 585, so read the live doc (WA-22 (15)) |
| RCU's side: the migration pairing, its credits, the kill drain | *CCV RCU Architecture* ([`design-snapshots/rcu-arch-migration.md`](design-snapshots/rcu-arch-migration.md) and [`design-snapshots/rcu-arch-done-kill-reset.md`](design-snapshots/rcu-arch-done-kill-reset.md)); RA 183 to 185 |
| MIU's side: `miu_cta`, ready after the discard, the drain bit, the kill quiesce | the MIU tab, rev 294's slice-7 addendum ([`design-snapshots/miu-spec.md`](design-snapshots/miu-spec.md)); MA-56, MA-59, MA 344 |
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
4. **The WA tab of the register**, WA-1 to WA-28 and WA's responses. They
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
    (section 6). TI lands the hook, the blocks.list row, the gate-scope map
    and the unit job with task 118, so your first push runs in both hosts;
    check-skel builds the RAU model with the PCA stub and the PCA model with
    the RAU stub (WA-26 (3), TI-691 (3)).
  - Unit tests beside it, run by a `check-rau-unit` job TI wires.
  - Listed in `sim/skel/blocks.list`, so both hosts build it.
  - `tools/gate-scope.py` does not map sim/rau/ yet; TI adds it with the
    hook.
- **CRU's side is a stub.** The grid beats, `launch_enable`, `kill_grid`,
  `kill_req`, the CSRs and the `grid_evt` counter are TI's CRU stub. Today
  no stub drives the grid, zero or drain channels. TI adds CRU, SPM and
  drain stubs with task 118 (WA-26 (1), TI-691 (1)). The model's directed
  runs (a host kill at a cycle or a beat, a stale ASID, a live tag, each
  never-fit cause, a zero-CTA grid, two grids) go through one
  `CCV_CRU_SCRIPT=<file>` of timed CRU actions, not a knob each (WA-26 (6),
  TI-691 (6)). Until the SPM stub zeroes, the model answers its own zero
  behind `CCV_RAU_SELF_ZERO` (WA-21 (7), AR 480). Neither host models the
  CSR star yet: the knobs set `kill_limit` and the thresholds, and each
  block's stats go in the run's result file (TI-691 (12)).
- **RTL modules: none yet.** WA's Phase 2 gives rtl/rau/'s partition, each
  module's per-cycle stage table and its port budgets.
  - The rules that will bind it are CLAUDE.md's and
    [`rtl-coding-style.md`](rtl-coding-style.md): 25 NGD flop to flop with
    the fanout term; 12 per port side unless budgeted; local clock gating
    (CG-5, RST-1, DCGE ≥ 75%); stage tags; the Yosys shim; sizes as module
    parameters defaulting to `ccv_params_pkg`; reduced units for loops; and
    heavy units listed in `tools/heavy-units.json`.
  - Port budgets are WA's numbers. Transcribe them into
    `rtl/rau/budget/<module>.ngd.json` with `"by": "WA"` and a `why` citing the tab
    and its revision. A port that needs a budget the table lacks is a `WI-n`
    row with WA in Needs. Never pick a number yourself.
- **Design for the gate from day one.** Three parts of RAU are the ones the
  gate will bind:
  - The admission search. Nine candidate bases in a fixed order, one per
    cycle, each against eight intervals, for a fixed 9 cycles, so the RTL
    admits in `CCV_RAU_ADMIT_LAT` (10).
  - The kill mask's fan-out: 32 bits to eight receivers, held until every
    ack is in.
  - The grid payload: 8 × 448 bits, read once per launch. It is flops, not
    a register file, since 448 bits is past `ccv_common_rf_1r1w`'s 256-bit
    width (WA-20 (c)).

  RAU keeps no SRAM macro. A block that needs one uses
  `ccv_common_sram_1rw` or `ccv_common_sram_1r1w`: black boxes to check-cg
  and check-ngd, read data registered at the macro's output, within
  MACRO-1's and MACRO-2's size and shape limits, with SECDED from
  rtl/common (TI-691 (13)).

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
  - `miu_cta` and `syu_alloc` alloc together, the cycle after the search,
    and at least one cycle before the CTA's first `ooe_alloc` launch;
  - a restore-allocate's direction-1 commands one cycle after it;
  - the three migration commands in one cycle;
  - `syu_alloc` demote in the cycle of its `ooe_demote`;
  - the kill's mask and epoch one cycle after `kill_valid`.

  Every input is taken on its cycle, and every OOE message the cycle it
  lands, `ooe_drained` before status (WA-22 (b)). A cfg, always a full
  image, that lands in the same cycle as a grid beat applies before the
  beat (WA-20 (3), AR 479). Losers of output
  arbitration hold their pending bit, as the tab's table orders them.
- **Its events**, each on its cycle, through the existing event mechanism
  (`emit`, `sim/skel/stub.h`): the bins below.
- **Its decisions, from registered state only.** Demotion reads the status
  registered at t and decides at t + 1. Admission runs a fixed 9-cycle
  search and sends in the tenth. No decision reads ccv-sim's oracle (the swap boundary).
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
| Grid intake: nine beats into staging, a credit back per beat; the intake checks in order, cause 0 T (T = 0 included), 1 SPM, 2 barriers, 3 a live tag, 4 an ASID not cfg's; `first_ctaid` from beat 1 [63:32] and the stride from beat 0 [46:43]; the all-ones tag refused with cause 3, the run going on; accepted, error, and a 0-CTA grid accepted then done; CRU's count falls at beat 0; a kill during intake | Flows, Grid intake; WA-6, WA-17 (4), WA-18 (1) and (2), WA-20 (3) to (5), (e), WA-27, AR 469, AR 475, AR 476, AR 479 |
| Whole-CTA admission, in order and never past the head (the grid order FIFO): the lowest free contexts in `warp_in_cta` order, any free context being legal for %lanectx; a CTA slot, the SPM first fit of 9 candidates in a fixed order, the first free barrier run. A fixed 9-cycle search, re-checked in its last cycle, restarted only on a resource-free event. RETIRING and ZEROING intervals are dirty. PF-57: beat 0 to the first `fet_launch` in 40 cycles or fewer; PF-58: a retire to the next admission in 64 or fewer, zeroing excluded | Flows, Admission; WA-2, WA-4, WA-8, WA-25 (a), (6), AR 468, AR 479 (14) |
| Launch: credits on `ooe_alloc` and `fet_launch`, and on `miu_cta` and `syu_alloc` for a CTA's first warp; `ooe_alloc` with the dispatch state, `fet_launch` one cycle later even through a kill; `miu_cta` and `syu_alloc` alloc together, in inclusive bytes, with an empty region as base 128 and limit 0; the `CCV_LAT_FET_SLOT_SLACK` require | Flows, Launch; WA-10 (16), WA-21 (b), (c), (16), WA-24 (c), AR 473 (b), AR 480 |
| Demotion: the decode (`fault_taken` > `exited` > trigger; `stalled` = 1, MLC with `mlc_miss_seen`, barrier without it); a stale trigger dropped; the six conditions, each decline its own bin, the sixth the command credits; occmo3 with `memops_out`, which reads 0 until OI drives it; P on an MLC trigger only, with `restored` = 1; the place reserved at the demote send; the migration cap counted from the demote send | Flows, Demotion; Policy, Residency guard; OA 585, RA-28, DA rev 139, WA-21 (f), WA-22 (a) to (d), OI-305 |
| The fallback trigger: the ready order, same-cycle readies lowest context first; the count while every slot is held, held during a kill; `demotion_threshold`, 0 turning it off; the warp resident longest since its activate, with no P; once per first waiter, retried when declined; the victim's slot reserved for the first waiter. Its bound is what "live" promises: forward progress only to warps of admitted CTAs, resident or parked, and nothing to an unadmitted CTA or between grids. You implement the bound; IS writes the ISA text | Policy, the fallback trigger and what "live" promises; WA-16 (3), WA-20 (9), (12), WA-21 (26), WA-22 (a), AR 471, O-60, DA 141 |
| `ooe_drained`, normal and refused; `resume_pc` and `pc_kept` check-only, moving to the trace sideband (TI-691 (15)); an `exited` held while DEMOTING; refused and exited in one cycle; a refused demotion sends SYU no undo; PARKING to PARKED at PCA's done; FET's direction-0 wait bounded by `CCV_FET_MIG_WAIT_BOUND` | Flows, Drained; TI-25, WA-11 (6), WA-21 (3), WA-22 (6), (9), AR 480, AR 484 (d), OA 589 |
| Restore: both ready bits; stray readies dropped and binned (`ready_dropped`, `ready_stale`, `ready_on_parking`); SYU's ready for a parked warp whose barrier phase completed, from SYU's phase bit per context and barrier (WA-22 (8), AR 484); no ECC on parked PCs (PF-48); restore-allocate, direction 1 under the `rau_fet_mig` links require, restore-activate with `syu_alloc` restore; OOE's idle-R rule from its map send to the activate (OOE's); a done with `ue` to the machine check; the provisional restore knob | Flows, Restore; MA rev 330, PF-41, WA-21 (a), (1), WA-24 (b), (e), WA-27 (1), (4), OA 590, IS (O-86), MI-100 (18) |
| Exit and retire: one `exited` per exit; the CTA slot's four states; the drain bit read at the last exit + `CCV_LAT_HOP` + `CCV_LAT_DRAIN_SLACK` and latched once, none read under a machine check; `ctas_live` and the grid's done at the drain bit, never at `zero_done`; then `spm_zero` in bytes, both ends included, credited at the default depth, or none for an empty region; the zero FIFO; the barrier free. Done's host visibility is CRU's `CCV_CRU_DONE_HOLD` (MA-60, AR 484 (4)), and RAU adds nothing to it | States, A CTA slot; Flows, Exit and retire; AR 475, MA-56, MA-59 (b), TI-683, WA-19, WA-20 (a), WA-21 (d), WA-24 (c), (7), WA-27 (7), WA-28, AR 480 (8), AR 484 |
| The kill: three kinds (host by tag; fault; machine check by an all-ones `kill_grid`, the watchdog or a PCA `ue`); `kill_valid` a pulse, then mask and epoch, held to the next kill, a gated receiver seeing it by its epoch; all eight acks, or seven on a machine check; pairs already started complete, a launched valid counting as sent; RCU dropping a map or command of a warp in the pending kill's own mask (kcur) from K + 2 until its ack, and holding its ack and the next demotion's launch until a stopped demotion's credits are home (RA 186); `zero_done` and the drain level still taken; up to link\_n(`rau_rcu_mig`) late credits; host kills pending and merged; a fault inside the running kill dropped, one outside queued; the fault identity latched at a fault kill's start only while its valid bit is 0, and never on a machine check; machine-check preemption; `grid_evt` killed after the drain bits, except that a machine check waits on none and ends every grid entry killed, cause 2, with no scope-2 release; the dead latch, with no zero | Flows, Kill; AR 389, AR 469, AR 473, AR 479 (19), RA 184, RA 185 (2), (3), (7), RA 186, RI-85, WA-20 (a), (d), (f), (2), (7), (19), (20), WA-25 (b), WA-27 (1), MA 344, AR 484, DA 141 |
| The watchdog: fault and host kills only, once per kill, off during a machine check; `kill_limit`, 16 bits with no prescaler, from `CCV_RAU_KILL_LIMIT` = 8,250 (TI-712; it was 8,234), twice the largest receiver term (MIU's 4,121 (TI-712; 4,113 at MA-59) today; PCA's `CCV_PCA_KILL_ACK_BOUND` = 28, from RI-85's 8-cycle loop, RA 187, WA-30); escalation to a machine check, cause 2, and the sticky status naming who is out | Kill, Watchdogs; WA-18 (3), WA-20 (2), (16), (d), MA-59, AR 480 (24), RA 185 (8), RA 187, WA-30, TI-692 |
| The demotion bound, in the model only (migrations have no RTL watchdog): `CCV_OOE_DRAIN_BOUND` + `CCV_FET_MIG_WAIT_BOUND` + PCA's save (20 cycles from launch to row 16 alone, RI-85 (18); about 40 beside a restore, whose credits limit it to 4 rows in 8) + about 8 cycles of crossings. Until OOE's terms are params, log the maximum and assert nothing | Kill, Watchdogs; OA 589 (2), AR 484 (d), OA 593, OI-305, WA-23 (d) |
| Reset: `rst_n` is the warm reset, and it keeps memory. Before `rst_n`, MLC recalls every line the core owns with probes of type recall on `ccv_mlc_dcu_probe`, which DCU answers with data if dirty and then invalidates. CRU takes its reset-prepare CSR only with launch closed and its free count at 8, so RAU holds no grid entry at `rst_n`; the host polls CRU's recall-done bit, then pulses `rst_n`. RAU does nothing for the recall and waits on nothing new. Under MACHINE_CHECK the host may skip the recall, since memory is undefined. Then, as before: the whole-SPM zero, bytes 0 to 131,071, after `rst_n` and before the first admission, since SPM's contents are never kept; DCU empty at `rst_n`; BIST at the cold reset only; CRU's full cfg after every reset hold, its credit never withheld; `launch_enable` 0 from the cold reset; the drain level taken as all ones until the zero is done; credit counters reset with their far ends, CRU's free count as core state; CSRs on `rst_n` until Q-59 and cold-only after, read through a snapshot | Kill, Reset; AR 469 (6), (9), AR 474, AR 479 (10), (15), RA 183 (15), WA-20 (3), (10), WA-24 (11), WA-27 (2), DI-95 (24), DA 141, AR 484 (6), AR 485, MLC tab rev 6, CRU tab rev 18 |
| Output arbitration, channel by channel: one pending op per context, the lowest first in a class, and the slips that keep each pair together | Output arbitration |
| The CSRs: `kill_limit`, the sticky status (its machine-check origin 2 bits: CRU's kill, the watchdog or PCA's `ue`), the fault identity, the debug window, the bring-up bits, the clock gate's and the counters, 32-bit, saturating and cleared by a write, in RAU's window at its schema index × 0x100. The fault identity is 0x08, 19 bits, read and write to clear ([7:0] the grid tag, [12:8] `warp_in_cta`, [17:13] `warp_id`, [18] valid), and 0x0C, the 32-bit `ctaid`, read only. RAU latches both at the first fault kill's start, only while valid is 0, so the first record is sticky (ISA §12.6); a machine check latches nothing. The host and CRU's fault record read them, and `grid_evt` does not widen; CRU's stub reads RAU's copy until Q-59's fabric exists | CSR map; Flows, Kill; WA-20 (7), (10), (11), (12), (22), AR 479 (11), Q-47, DA 141, WA-31 |

### Refusals, coverage bins and controls

The tab's "What the model checks and shows" is the list; build from the live
tab, not a copy. In outline:

- **Refusals** fail the run. They cover:
  - an input about a context in a state that cannot take it, and a second
    `exited` for one exit;
  - a `zero_done` with nothing outstanding, or not the zero FIFO's head;
  - grid beats out of order;
  - a broken Deadlock-freedom invariant;
  - at the end of the run, anything still held.

  A descriptor with the all-ones tag does not fail the run. RAU refuses it
  at intake, `grid_evt` error with cause 3 and no entry, and counts it
  (re:TI-791, WA rev 165; RAU tab rev 181). An ack of a past epoch is not
  a refusal either. The tab's input-by-state table says which unexpected
  inputs are dropped, held or refused.
- **Coverage bins.**
  - The stub's 23 are kept.
  - New for admission and grids: `admit_wait_*`, `launch_error_*`,
    `grid_zero_cta`, `grid_done`, `drain_wait`, `zero_queued_2` and
    `syu_alloc_delayed`. `drain_wait` is yours, bin and stat both: the stat
    `rau.drain_wait` in the run's result file is the cycles from a slot's
    last exit to its drain bit. It is the bin MI-100 called
    `drain_wait_at_exit`; name it once, as RAU's (MI-101).
  - New for demotion: `decline_*` for each declining condition
    (`decline_cmd_credit` among them), `trigger_stale`, `barrier_exempt_P`
    the fallback's bins and `fet_mig_wait_64` (AR 480 (13), AR 484).
    `decline_exit_race` is gone: no status carries both a trigger and
    `exited`.
  - New for readies: `ready_dropped`, `ready_stale` and `ready_on_parking`
    (MI-100 (18)).
  - New for kills: `kill_host_partial`, `kill_mid_migration`,
    `kill_machine_check`, `kill_watchdog`, `kill_stale_ack`, `kill_pca_ue`,
    `mc_skips_drain` (MA 344) and `mc_after_drain` (DI-95 (23)).
  - New for shape: `cta_wider_than_tier1`.

  Each must be hit at M0 by a kernel or by directed stimulus, with a control
  that must fail (DA 119).
- **Negative controls (`CCV_BREAK`).**
  - The stub's thirteen are kept; the tab lists them. `tools/check-kernel.sh`
    runs `demote-no-place`, `ignore-refused`, `demote-unwanted` and
    `rau-mig-over-cap` today, among others.
  - New: `admit-per-warp`, `place-at-drained`, `no-P`, `admit-into-dirty`,
    `ignore-epoch`, `kill-free`, `fallback-to-order`, `P-on-barrier`,
    `ignore-drain`, `no-watchdog`, `latch-stale-ready`, `bar-count-low` and
    `gate-in-drain-wait` (WA-20 (6), AR 479), `drain-waits-in-mc` and
    `fault-id-overwrite` (WA-20 (7), DA 141).
    `kill-free` can fail only once OI's assertion on a free to a free slot
    lands (OI-305). `drain-waits-in-mc` makes a machine check's killed wait
    for the drain bits; MI's UE-kill kernel under `CCV_DCU_ECC_INJECT` must
    then hit the cycle cap (MA 344, AR 484). `fault-id-overwrite` latches
    the fault identity at every fault kill's start, whatever valid holds. A
    run with a second fault kill before the host clears 0x08 must then fail
    your check that a second fault while valid is 1 leaves the register
    unchanged.
  - One knob control: `spinwarp` under `CCV_RAU_DEMOTE=off` must hit the
    cycle cap. `CCV_RAU_FALLBACK=off` alone is no control, since at long
    latency an MLC demotion frees a slot too (WA-25 (13), CP-89 (13)). A
    run at its cycle cap counts as the expected hang (TI-691 (6)).
  - Another block's control that only your checks catch: MIU's
    `drain-skips-spm` passes MIU's model by design. Only WA-19's kernel,
    CP's (g) (a `.shared` store as a warp's last instruction, with the zero
    after it), catches it, against ccv-sim's oracle (MI-101).
  - RTL mutations (WI-53 R3, WA rev 117; RAU tab, WI-53). A control the
    model and stimulus cannot express is an `ifdef`'d change in the RTL,
    macro `CCV_MUT_<name>`. No cg, ngd or SV-hosted build defines one, and
    the module's RTL bench (WI's run-rtl script, WI-45) runs each as a control that
    must fail. Each is listed here:
    - `CCV_MUT_STAGE_LATE` (rau_admit): the entry copy's staging write is
      delayed a cycle. A head change right after a push must then read a
      stale shape and fail the bench (WI-53 (1), (3); M5).
    - `CCV_MUT_COPY1` (rau_admit): the admission mask copy covers t + 1
      only, so a context admitted at t still reads free at t + 2. Test
      admit_ctx_still_free catches it (re:WI-62, WI-64).
    - `CCV_MUT_CWIC_POPCNT` (rau_ctx): `warp_in_cta` is counted at payload
      time from the CTA's live contexts below the warp, not read from the
      held cwic. A warp launched or restored after a lower sibling exited
      must then carry a wrong `warp_in_cta`, which the test
      cwic-after-exit catches (re:WI-64, WA rev 128).
    - `CCV_MUT_PCA_LATE` (rau_ctx): `ccv_rau_pca_mig` valid is held 3
      cycles past the RCU and FET migration commands of the same migration,
      one past the 2-cycle order PI-14 set (R as an order, WA revs 133-134,
      RAU tab 180); the RTL assertion `pca_mig_order` catches it (b5a971992).
      The model's knob `CCV_RAU_PCA_LAG` is clean at 2 and caught at 3.
    - `CCV_MUT_CAP_NO_DEMOTE` (rau_ctx): PK's restore check rok ignores
      this cycle's demotion, so a demotion and a restore-allocate can both
      take the last migration-cap unit; assertion `mig_cap` catches it on the
      CONC = 0 bench (re:WI-65 (4)-(5), WA rev 139; 587c32a1e).
    - `CCV_MUT_NO_RESERVE` (rau_ctx): a demotion reserves no PCA place;
      assertion `rsv_rows` catches it (same rows).
    - `CCV_MUT_PICK_NO_HOLD` (rau_ctx, with the two-cycle pick,
      `CCV_RAU_PICK_STAGES` = 2): the pick's second stage does not hold
      its first stage's choice against an eligibility change between the
      two, so a stale pick sends. The stale-pick assertion catches it; the
      model's control pick-no-hold (WI, ad0619d26) is its model twin
      (re:WI-65 (12), WA rev 147). It lands with the option D RTL.

  Never weaken a control to get green. A control that stops failing is a
  finding, and gets a row.

### The kernels M0 needs, and who writes each

CP exported its M0 kernels, m0spm to m0last, as `ccv-grid` specs in
compiler release 27d18c6 (CP-90). That release's `ccv-grid.py` writes
`shared` and `barriers` lines and passes `-shared-bytes` for grids, refuses
grids whose images overlap with different contents, writes grids.json on
exit 3 too, and takes `expect: launch_error <cause>` (CP-89). TI owes the
pin bump to 27d18c6; ce6eb9b3 pins 6536de5. A kernel past 8 CTAs or 32 warps
also needs TI's task 118: the loader's CTA cap and FET's context check
lifted, and RAU's admission event on the trace sideband, by which the
harness keys each check by (grid tag, ctaid, warp\_in\_cta) (TI-691 (4)).
Until then, run your unit harness first (WA-26 (a)).

| Kernel or run | Writes it | Note |
|---|---|---|
| Multi-CTA grids that fill SPM and barriers, past 8 CTAs | CP: exported in 27d18c6 (CP-90; WA-25 (8)) | `admit_wait_spm`, `admit_wait_bar`, `admit_wait_cta`; task 118 |
| A CTA wider than tier 1 with `bar.sync`: 8 warps looping on `bar.sync`, fewer than 8 instructions between barriers | OI (OI-305) | `cta_wider_than_tier1`; controls `admit-per-warp`, `P-on-barrier` |
| F-BARRIER: barrier ids up to count − 1 against ccv-sim's `-barriers` | OI (OI-305) | control `bar-count-low` |
| Two grids in flight, with different T | CP: a `ccv-grid` spec, as check-grid.sh's 12 CTAs of 96 threads and 10 of 64. Each grid's launch block is backed separately, and ccv-grid refuses images that overlap with different contents (CP-89 (9)) | the head and `grid_done` order |
| A host kill of one of two grids | WI: a directed run on CP's two-grid spec, through `CCV_CRU_SCRIPT` (TI-691 (6)), placed by MI's orphan trace (MI-100 (16)) | `kill_host_partial`, `kill_mid_migration`. Checked against grids.json's per-warp prefixes by TI's checker (CP-89 (10)). Needs every stub quiet per masked warp (WA-26 (5), TI-691) |
| Back-to-back kills | WI: directed | `kill_stale_ack`; control `ignore-epoch` |
| A second fault kill before the host clears the fault identity | WI: directed | 0x08 and 0x0C keep the first fault's record; control `fault-id-overwrite` (WA-20 (7), DA 141) |
| A fault in warp 1 of a 4-warp CTA | CP: exported, with `-all-faults` (CP-90; WA-25 (11) (e)) | the fault kill covers every live grid |
| A cross-warp spin-wait | CP: `spinwarp` (CP-88, done; its launch.txt notes `CCV_RAU_DEMOTE=off`, CP-89 (13)) | the fallback's bins. With `CCV_RAU_DEMOTE=off` it must hit the cycle cap, and a run at its cap counts as the expected hang (WA-26 (6), TI-691 (6)) |
| A never-fit launch for each cause, 0 to 4 | WI: specs marked `expect: launch_error <cause>`, which skip ccv-sim (CP-89 (15)) | `launch_error_*`; one control each |
| SPM reuse by a CTA that reads `.shared` before writing it | CP: kernel (f) (CP-90). ccv-sim zeroes `.shared` per run (CP-89 (14)) | control `admit-into-dirty` |
| The same reuse after a host kill | WI (MI-94, WA's response) | the kill path's retire and zero |
| A `.shared` store still in MIU at its CTA's last exit, then a CTA on the same interval | CP: kernel (g), a `.shared` store as a warp's last instruction (CP-90). MI: the MIU side. WI: the run and RAU's control `ignore-drain` | WA-19, MA-58. The only catcher of MIU's control `drain-skips-spm`, which passes MIU's model by design (MI-101) |
| A `.global` and a `.shared` store held past the CTA's last exit | WI, with MIU's `CCV_MIU_HOLD_STORE` (WA-24 (14), MI-100 (14)) | RAU's `drain_wait` nonzero (MI-101) |
| A CTA with no `.shared` | WI, from any such kernel | MI's `empty-unsigned` (WA-24 (16)) |
| A host kill with orphans out, then the warp's reuse | WI; MI names the kill cycle (WA-24 (16)) | `orphan_kill` (MI-94) |
| The thrash check | WI: directed | control `no-P` |
| A machine check: one receiver never acks | WI: directed (a receiver held by `CCV_BREAK`) | `kill_machine_check`, `kill_watchdog` |
| A machine check after a DCU `ue`, with a store withheld | WI, on MI's UE-kill kernels under `CCV_DCU_ECC_INJECT` | `mc_skips_drain`, `mc_after_drain`; control `drain-waits-in-mc` |
| A PCA `ue` on a restore | WI, with `CCV_PCA_ECC_INJECT` once PI's model reads it (TI-691 (10)) | `kill_pca_ue` |

CP owns kernels (a) to (g), all exported in 27d18c6: SPM fill with a ninth
CTA waiting, a 128 KB CTA, barrier fill with a fifth CTA waiting, a
1024-thread CTA with `bar.sync`, a fault in warp 1 of a 4-warp CTA, a CTA
that reads `.shared` after another wrote that SPM, and a `.shared` store as
a warp's last instruction (CP-89 (11), CP-90). OI writes (h), the 8-warp
`bar.sync` kernel. WI owns the never-fit controls.

### Verification, in order (as `rcu-impl.md` section 5)

1. **The model (M0):** every kernel on both hosts against ccv-sim's oracle,
   with the PCA stub and then with PI's PCA model once it runs. Kernels past
   8 CTAs or 32 warps wait on task 118. Every
   control fails; every bin is reached; the unit tests and the never-happens
   checks pass. Report kernel cycles against the stub's on S1, cm32 and
   cm128, both counted by M0's rule. **How M0 counts cycles** (WA-20 (8),
   DA 141): a kernel's cycles count from the harness's first launch write
   after RAU's reset zero completes, and `demotion_threshold` is the param's
   value at M0's commit. Both hosts write that launch once RAU reports its
   zero done, and TI's harness counts this way (TI-691 (8)). The deltas
   against the stub are checked against Daniel's 0.2% bar (DA 114).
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
| 0, setup | section 8 | roster, session home, handoff and sweep task in place; the first `WI-n` row raised, naming what task 118 must still bring |
| 1a, the block at its ports | sim/rau/ with the stub's function: launch, demotion, migration, restore and exit, at the tab's timing | every kernel and control the stub passes still passes on both hosts, with the model in place |
| 1b, grids and admission | intake and its checks, whole-CTA admission, the SPM and barrier fits, retire, zero and the drain bit | the grid kernels and never-fit runs; the admission bins and controls |
| 1c, the kill | the three kinds, the epoch, the hold, the watchdog and reset | the kill runs and controls |
| 1d, M0 | the fallback, occmo3 and P as specified; every refusal, bin and control; statistics | every kernel and control passes on both hosts, every bin is reached, and cycles, counted by M0's rule (section 5), are reported against the stub's. TI flips `makeRau`'s default. **WA reads it** and folds anything the tab failed to say into it |
| 1e, with PI's model | both models in place together | every kernel and control passes with both; the migration bins reached with PCA's real timing |
| 2 onward, the RTL | each module WA's Phase 2 lands | per module, a bench against the model, then check-cg and check-ngd at the tab's budgets. Then the whole block as a sum of parts, lock-stepped against the model in the SV top. **WA reads it** |

## 7. What WI waits on

Each item is a parameter or a field with the default the model builds with.
None blocks the model.

**Your base** is ce6eb9b3 (TI-697), which ti-rau1 landed as. It is on
TI's working branches and on WA's (merged at 001acdda). It is DA rev 139
with OOE's sizes held at ROB 32, RS\_MIU 15 and WARP\_CAP 45 (ROB 36 and
RS 62 stay on ti-pf55 until OI's RTL is ready). It carries every RAU, PCA,
MIU and CRU interface row, the Q-50 launch channels, WA-27 (1) to (7) and
(9), the kill limit at 8,250 since TI-712 (8,234 then), `CCV_PCA_KILL_ACK_BOUND` at 28 (WA-30), the
6536de5 pin with `-shared-bytes` from launch.txt, and DI-93's fix. WA-27
(8) comes with task 118. Read its `schema/interfaces.json` and
`params/ccv_params.json`, not the brief's iface\_pf55.json.

The RAU stub's defaults changed there: concurrent migrations
(`CCV_RAU_MIG_MAX` 4) under the occmo3 rule, `memops_out` on
`ccv_ooe_rau_status` (`CCV_P_RAU_MO_THRESH` 3), and the knob
`CCV_RAU_SLOT_ORDER=launch|restore|age` (PF-56's sweep). `CCV_RAU_DEMOTE=off`
with `CCV_RAU_RULE=evict` gives the old serial evict policy, which
check-kernel and the SV-hosted swap loop pin on their existing lines; a
DA rev 139 block runs the new defaults. Your model's A/B runs against
the stub at both.

| Item | Owner | Row | Default, and what moves it | Meanwhile |
|---|---|---|---|---|
| The grid channels, `spm_zero` and `zero_done`, `memops_out`, `grid_cause` at 3 bits, `asid` on `ccv_cru_rau_cfg`, `ue` on `pca_rau_mig_done` as a machine check, `ccv_miu_rau_drain` and `CCV_LAT_DRAIN_SLACK`, `CCV_RAU_KILL_LIMIT` and `CCV_PCA_KILL_ACK_BOUND` | TI | TI-675, TI-679, TI-683, TI-684, TI-686, TI-692, WA-30 | in ce6eb9b3 (TI-697), with the PCA bound at 28 and the kill limit at 8,250 since TI-712 (8,234 then) | build from ce6eb9b3 |
| The compiler pin to 27d18c6, with CP's M0 kernels and ccv-grid's tools | TI | CP-90 | 6536de5 in ce6eb9b3 (TI-688, TI-697); 27d18c6 owed | the kernels 6536de5 already has |
| The drain bit's doc for SPM writes, and the SPM stub's RMW answer a cycle later | TI | TI-689, WA-19, MA-58, AR-478 | done, in ce6eb9b3 | build RAU's side as specified: zero only after the bit |
| The `makeRau` hook, sim/rau/ in blocks.list and gate-scope.py, the `check-rau-unit` job and the lock-step job | TI | WA-26 (3), TI-678, TI-691 (3) | with task 118; check-skel holds both mixed builds | develop the model under its unit tests |
| CRU, SPM and drain stubs: a full cfg at reset release and grids from launch.txt; zeroing a row a cycle with the floor, dones in order; a drain level at all ones. gen-oracle passing `-barriers` and `-shared-bytes` | TI | WA-26 (1), TI-691 (1), (9) | with task 118 | `CCV_RAU_SELF_ZERO`, and your unit harness |
| Task 118's first item: the CTA cap and FET's context check lifted; RAU's admission event on the trace sideband, keyed (grid tag, ctaid, warp\_in\_cta) | TI | WA-26 (4), TI-691 (4) | agreed | kernels within 8 CTAs and 32 warps |
| Every stub quiet once it holds nothing for the masked warps; MIU's model the same | TI, MI | WA-26 (5), TI-691, WA-24 (15), MI-100 (15) | agreed; MIU's done | the partial-kill runs cannot pass |
| How the schema and hosts wire a level, the drain level first | TI | WA-26 (7), TI-691 (7) | `"level": true` on `ccv_miu_rau_drain`, with task 118 | read it as a sampled 8-bit input |
| The directed-run script and knobs: `CCV_CRU_SCRIPT`, `CCV_RAU_KILL_LIMIT_OVR`, `CCV_RAU_DEMOTION_THRESHOLD`, `CCV_RAU_FALLBACK` | TI, WI | WA-26 (6), TI-691 (6) | with task 118 | the model's own knobs |
| The stub's own catch-up, in order: the barrier aliasing, then kinfo's counts with gen-oracle's `-barriers`, then the host kill, `ue` to the machine check and the machine check's preemption of a fault kill | TI | WA-5 (c), WA-18 (4), WA-26 (9), TI-691 (9) | agreed, with task 118 | A/B against the stub only where it agrees |
| OI's changes, in OI-305's order: oi-588 first (the branch == tail fix, 5a4153af); then oi-pf55, after TI pushes PF-55 (`memops_out`, da852afd and bf89187c); OA 585's (16), (19), (8) and (10) before your phase 1a, (2) and (9) before 1d; OI's own RTL `rau_status` before your RTL enters the SV top | OI | OI-305, WA-22 (17) to (32) | `demote_fallback` defaults off, and the MLC trigger re-arms every 75 cycles from the last report (bf89187c) | read `memops_out` as 0 and report the occupancy arm alone; run with `demote_fallback` off |
| MI's drain counter and demotion-only ready, and the commit to build on | MI | WA-24 (13), (e), MI-100 (13) | the model is on mi-rec f463731c, ungated; the counter comes in MI's next push, the demotion-only ready after OI sends branch == tail | read a missing drain level as all ones; drop stray readies (`ready_stale`) |
| MI's orphan trace for the host-kill run, and its cold-TLB kill kernel | MI | MI-100 (16), (21) | owed | place the host kill by hand |
| OOE's fixed terms, hence `CCV_OOE_DRAIN_BOUND`, `CCV_OOE_KILL_ACK_BOUND` and `CCV_FET_MIG_WAIT_BOUND` as params | OI, then TI | WA-22 (1), OA 589 (1), (2), OI-305, AR 484 (d), OA 593, WA-29 | `CCV_P_TIMEOUT_MEM` (2,048) stands for `CCV_MEM_LAT_MAX`; `CCV_FET_MIG_WAIT_BOUND` = `CCV_OOE_DRAIN_BOUND` + 2 × `CCV_LAT_HOP` | log the demotion-done maximum; assert nothing |
| `demotion_threshold`'s reset value | OI's run, then WA | AR 471, OI-305, WA-20 (8), DA 141 | 50 today; WA proposes 2,048. M0 takes the param's value at M0's commit (DA 141) | build it as a CSR from `ccv_cru_rau_cfg`; run both |
| P as cfg's `progress_threshold`, reset `CCV_PROGRESS_THRESHOLD` = 8 | TI | WA-20 (12), AR 479 | agreed; TI adds the param | `CCV_RAU_P` = 8 |
| The free-slot order's default | PF-56's sweep, then Daniel | WA-3, AR 468 | `launch`; `age` after PF-56 | implement all three orders behind `CCV_RAU_SLOT_ORDER` |
| The kill limit's OOE and FET terms, once OOE's bounds are params | OI, then TI | AR 480 (24), OA 589 | 8,250, set by MIU's term (TI-712; 8,234 at TI-692); FET's term may then pass it, and the derive takes the larger | nothing waits |
| The CSR fabric | AR, then TI | WA-20 (10), (11), AR 479, Q-59 | windows at the schema index × 0x100, in TI's generated table; neither host models the star yet (TI-691 (12)) | CSRs as core flops on `rst_n`; the knobs set them; stats in the run's result file |
| `CCV_PCA_ECC_INJECT` | TI, PI | TI-691 (10) | as proposed; the stub warns and ignores it | `kill_pca_ue` waits on PI's model |
| `resume_pc` and `pc_kept` to the trace sideband | TI | TI-691 (15), OA 589 (9) | agreed; TI applies | read them as today |
| The fault identity, the M0 count origin and "live" | Daniel: settled | WA-20 (7) to (9), DA 141, AR 485 | agreed as proposed: the fault-identity register, read as RAU's CSRs 0x08 and 0x0C; M0's count rule (section 5); forward progress for warps of admitted CTAs only | build them as section 5 says |
| The fault-identity CSRs, 0x08 and 0x0C, in the block-window table | TI | WA-31, DA 141 | raised (WA rev 56); CRU's stub reads RAU's copy until Q-59's fabric exists | CSRs as core flops on `rst_n`; check them in the model |
| The warm-reset memory contract | Daniel: settled | WA-24 (11), DA 141, AR 484 (6), AR 485 | MA's (c): `rst_n` keeps memory, by MLC's recall before it (MLC tab rev 6), and CRU's reset-prepare CSR and recall-done bit (CRU tab rev 18); DCU still comes up empty | nothing in RAU waits |
| IS-28's ISA text | Daniel: settled | IS-28, WA tab rev 58, IS rev 210 | ISA v1.9 §5.10 (compiler 8d23f02): O-88 `.shared` zero and barriers empty at a CTA's start; O-89 the 128 B-rounded allocation; O-90 the record's identity; O-91 host kill; O-92 lanes past the thread count; O-93 no `.shared` maximum; O-94 done and killed are scope-2 releases, visible to the host with no writeback | controls cite the O-n; the ISA text reaches the core at TI's next compiler pin |
| WA's Phase 2: the partition, stage tables and port budgets | WA | — | — | the model |

A barrier run may cross SYU's 16-entry groups (WA-21 (e)), so the first fit
runs over the whole 64-entry map.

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
