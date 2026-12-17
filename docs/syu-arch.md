# SYU architecture: handoff to the SYU architect session (SA)

Written by AR on 2026-12-17 for the session that starts here. That day
Daniel chose an architect of its own for the SYU, the barrier and wait
unit (DA tab, the row of 2026-12-17). Its implementation gets a separate
owner, `SI`, reserved and not created until SA's spec is at model depth.

There is no separate architecture doc. The architecture is the SYU tab of
*Per-block architecture specs* (https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35,
rev 15, body 1f8b4472-68c1), which AR has held. Its contracts are set and
layered (dated sub-blocks under "Internals, mechanisms, risks", whose
heading still says "Not drafted"); its structure is not. This file is the
session handoff. It does not repeat the tab.

**AR expects SA's first output to be questions, not a plan.** Section 6
says where each goes.

**Mind the branch.** The wait work (TI-802 part A: `ccv_syu_cru_wait`, the
`cru_twake_*` and `dcu_mwake_*` sidebands, `bar_kind` at 3 bits,
`CCV_MWAIT_BOUND`, `CCV_W_WAIT_COUNT`, `CCV_DEMOTION_THRESHOLD_WAIT`,
`CCV_RAU_WAKE_LEAD`) is on `origin/release` (1cad6fe9c), not on every
working branch yet. Read the schema and params there until your branch
carries it.

## 1. Who SA is, and what it owns

**SA, SYU architecture.** SA mints `SA-n` in its own register tab, which
AR made empty (section 7). It owns:

- the SYU's block architecture: barrier state per (context, id) as lane
  bits, arrive, wait, wait.phase and exit, completion and the answer
  routing to its three release channels, the alloc ops from RAU (free,
  allocate, demote, restore), the kill, and the timed and monitored waits
  (PF-63, PF-64);
- the SYU tab, which passes from AR to SA (section 8);
- the microarchitecture and internal budgets: the two arrived-lane arrays
  (2 `ccv_common_rf_1r1w` of 32 x 256, AR 375), the flops (8,640 counted
  before the hold, phase-done and wake-pending bits were added), NGD per
  stage, clock gating, per-port budgets;
- SYU's side of every channel: `ccv_ooe_syu_bar` (112 bits on release),
  `ccv_rau_syu_alloc` (58), `ccv_syu_ooe_rel` (5), `ccv_syu_fet_rel` (37),
  `ccv_syu_rau_ready` (5), `ccv_syu_cru_wait` (37), the `cru_twake_*` and
  `dcu_mwake_*` sidebands, the kill ports and the wake.

The other owners:

- **AR**: partitioning and floorplan (Q-42), cross-block contracts, the
  perf register, and the specs of blocks without an architect (SPM, CRU,
  MLC, EXB). CRU's side of the waits (the counter, the 64-bit deadline per
  context, twake) is in the CRU tab, AR's.
- **TI**: schema, params, `params/ops.json`, the stubs, SYU's included.
  **IN**: the gate, an SYU gate section.
- **OA/OI**: OOE's retire reports, the held mark, F-BARRIER, the WAIT
  demotion kind and its wait bit (OA 665-666), the `released` bit on the
  decode-queue credit.
- **FA**: FET's parking, the converged hold (PF-44), the idle mark, the
  demotion rewind (FA-1, AR 529).
- **WA**: RAU's admission against `CCV_BARRIER_ENTRIES` 64, the alloc ops,
  restore on ready, the kill, RAU's own twake and mwake receivers.
- **MA**: DCU's `dcu_mon` (32 entries) and `dcu_mwake`; MIU's ARM attribute
  and the arrive's release fence (O-95).
- **RA/RI**: RCU executes arrive, wait and the waits, returning guard lanes
  and rs. **IS/CP**: barrier semantics (O-59, IS-22), O-97, ccv-sim.
- **DA** decides, with his S1 bar in the DA tab, revs 114-115.

**SI, SYU implementation**, is reserved. SA writes docs/syu-impl.md,
SI's tab and roster entry when the spec is at model depth. When SI starts
is Daniel's, on SA's advice.

## 2. Sources of truth, in order of authority

1. `schema/interfaces.json` (on release for the waits).
2. `params/ccv_params.json`: `CCV_BARRIER_ENTRIES` 64, `CCV_W_BAR_ID` 4,
   `CCV_L_W_BAR_COUNT` 5, `CCV_DEMOTION_THRESHOLD_BARRIER` 50,
   `CCV_LAT_SYU_SLOT_SLACK` 2, `CCV_SYU_KILL_ACK_BOUND` 8, `CCV_P_HELD_AHEAD`
   2; on release `CCV_MWAIT_BOUND` 65,536 (preliminary),
   `CCV_DEMOTION_THRESHOLD_WAIT` 128, `CCV_RAU_WAKE_LEAD` 40.
   `CCV_BAR_RELEASE` is an env knob (default 1), not a parameter.
3. The SYU tab, rev 15; the CRU, FET, OOE, RAU and DCU tabs for the other
   ends.
4. The register: TI-40, TI-46, IS-16, IS-22, AR 470, 472 (2), 480 (24),
   484, 505, 517, 522, 529; WA-21, WA-22; TI-797, 802, 804, 815; OA 621,
   665-666; MA 553-555; WA 169-172.
5. `docs/perf-register.md`: PF-44 (adopted, not built), PF-61 (a cheaper
   arrive fence, open: the full drain costs +0.66% to +2.55% on barrier
   kernels), PF-63/64/65 (decided, building), PF-14, PF-67, PF-68
   (deferred). `docs/open-items.md`: Q-31 (closed), Q-59.
6. The stub, `class Syu` in `sim/skel/kernel.cpp` (about lines 8077-8225).
   **It is not the spec**: one pending wait per context, not per lane; no
   counted barriers; it fails on wait.phase and would on the wait kinds;
   no `ccv_syu_cru_wait`, twake, mwake or wake-pending; no kill handling
   (it acks when its queue empties); it fails on a report for a dead
   `cta_slot` where the spec drops it; it ignores barrier_base and count;
   its answer queue is unbounded; no array port contention. TI owns it,
   and TI's handoff lists "SYU wait model" as a next item.

## 3. What is decided

The tab's dated contracts: scope (every non-exited warp of the CTA,
resident or parked; 0-16 barriers a CTA, O-59; F-BARRIER at dispatch);
state as bits, not counts, and why; completion with count 0 or n, and its
answer to each waiting lane where it waits (held: `ooe_rel`; parked:
`fet_rel`; not resident: `rau_ready`), one answer per lane per wait, none
broadcast; the phase-done bit; the alloc ops and their ordering
(`CCV_LAT_SYU_SLOT_SLACK`); the kill and its level ack; the arrive as a
CTA-scope release fence (O-95) and DEC's guarded-arrive crack (AR 505);
the waits (AR 517, 522, 529): relative counts, CRU adds its counter, 0
cancels, nanowait with rs = 0 answered at once, mwait with rs = 0 sends
`CCV_MWAIT_BOUND`, MONITOR its own op with the ARM attribute, the first of
twake or mwake releases, a wake before the park sets wake-pending.

## 4. What is open

1. **Structure to model depth**: the pipeline; queueing the answers when
   one completion releases up to 32 contexts onto rate-1 channels; the
   arrays' one read port shared by arrive, exit and answer; NGD, area,
   clock gating.
2. **Counted barriers** (bar.init, IS-22): no opcode in `ops.json`, no
   schema field. With IS and TI.
3. **wait.phase** compare semantics.
4. **"An mwait with nothing armed releases at once"**: no channel tells
   SYU what DCU has armed. With MA.
5. **twake and the wake lead**: one broadcast sideband serves SYU and RAU,
   but `CCV_RAU_WAKE_LEAD` says RAU hears it 40 cycles early and SYU at the
   deadline. With AR (CRU) and WA.
6. **The kill-clear procedure** in detail; the RAU tab's deadlock question.
7. **The tab's loose ends**: port tables stale against release (no
   `ccv_syu_cru_wait`, sidebands, 111 bits); `ccv_cru_syu_twake` and
   `ccv_dcu_syu_mwake` named as channels where the schema has sidebands;
   the layered Internals (the 512-bit state and ~3,970-flop size are void);
   the flop total without the later bits; a "links.json require" that is a
   params `require`.
8. **PF-61**, the cheaper arrive fence, unpriced; OA 621, the S1 price of
   `CCV_BAR_RELEASE=0`.

## 5. A plan skeleton

SA's to fill: questions first; reconcile the tab (item 7) and pin a
snapshot; structure to model depth; docs/syu-impl.md; Daniel starts SI
on SA's advice; M0 (the model is the SYU in both hosts, the stub behind
`CCV_SYU_IMPL=stub`); M1 onward for RTL. No dates.

## 6. The questions AR expects, and where each goes

As rows in SA's tab with the answerer in Needs, notified.

- **To DA:** a cost the S1 bar sends him; when SI starts.
- **To AR:** CRU's side of the waits, floorplan, the array limits.
- **To OA/OI:** retire-report ordering, held, WAIT demotion, PF-61.
- **To FA:** parking, the converged hold, release in every checkpoint
  state, the rewind.
- **To WA:** the alloc ops, admission, restore, kill, the wake lead.
- **To MA:** the armed state, `dcu_mwake`, the arrive fence.
- **To IS/CP:** bar.init and counted barriers, wait.phase, O-97.
- **To TI:** every schema or parameter change, the stub, a home for the
  model (sim/syu, later rtl/syu). **To IN:** SYU's gate sections.

## 7. Getting the session set up (first hour)

1. **Roster.** Write your session id into `docs/register/roster.json`,
   entry `SA`, in a commit of its own. AR added it with `session: null`
   and your tab's node id. Until SW sweeps AR's branch, fetch
   `ccr-80102643-4n8bv4` and merge it to get this file and the entry.
2. **Session home.** Run the `session-home` skill; it writes into the home
   directory, so ask Daniel to approve first.
3. **Handoff.** Make `.claude/handoff/SA.md`, AR's seed, yours: a front
   page of a few kB, detail under `.claude/handoff/SA/`.
4. **Register.** Read the Conventions tab and the register skill; search
   every tab for `SA` in Needs; read rows through `register-reader`. No
   daily task: you wake on a notice, and SW's route rings you.
5. **Branch.** Merge each new SWEEP-n's source; merge commits only. Push
   with `tools/gate-push.sh`; a doc-only commit needs `tools/check-docs.sh`.
6. **CLAUDE.md** is written for TI. Your role is section 1 of this file.

## 8. The spec's ownership line

When you take the SYU tab, open it with an owner line naming SA; from then
AR stops editing it and sends cross-block text as a row in AR's tab with
SA in Needs. Pin a snapshot in `docs/design-snapshots/` and refresh it
when the tab changes.
