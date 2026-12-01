<!-- design-snapshot url=https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y tab=CCV_RAU_Architecture rev=20 exported=2026-11-30 status=living -->
> **Snapshot: do not edit.** Exported from *CCV RAU Architecture*, tab *CCV RAU Architecture*, at revision 20 on 2026-11-30 ([live doc](https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# CCV RAU Architecture

First pass by AR · Nov 30, 2026

## Status and how to use this doc

This is AR's first pass at RAU's block architecture, written for the RAU architect session before it starts (DA rev 139, 2026-11-30: RAU is the next block, model first, with an architect of its own). It gathers what is decided, sketches what is not, and lists the questions that session should answer first. Nothing here is decided unless it cites a register row, a DA row or the spec.

**Owner from its first session on: the RAU architect (prefix WA, proposed; Daniel may rename it).** WA rewrites, splits into tabs or replaces any of this. AR stays the top-level architect: cross-block contracts, the partition, the performance register (PF rows) and floorplan adjacency (Q-42).

**Sources of truth, in order:**

1. `schema/interfaces.json` (every channel, field and width) and `params/ccv_params.json` (every size and latency), in custom-cuda-core. Where this doc and they disagree, they win.
2. The RAU and PCA tabs of *Per-block architecture specs* ([link](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35)): RAU tab rev 72, PCA tab rev 27. They pass from AR to WA with this doc.
3. The register ([link](https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5)): TI-21, TI-24, TI-25, TI-40, TI-673, RA-28, AR 431, AR 455-466, OI-292 to OI-303, OA 576-582 and DA rev 139 carry RAU's recent decisions.
4. `class Rau` and `class Pca` in `sim/skel/kernel.cpp`: the functional stubs both hosts run today. Their timing and resource model are placeholders, and they differ from the spec in the places section 11 lists.
5. `docs/rau-arch.md` in custom-cuda-core: WA's session handoff, which points here.

## RAU in one page

RAU (block A, `ccv_rau`, one instance) owns every allocatable resource of the core and the policy that moves warps between the 4 tier-1 slots and PCA's parked places. It sits beside the pipeline, not in it: it never sees an instruction, and it allocates no physical registers (OOE's rename pool does, A-30).

**It owns:**

- the 32 warp contexts (`CCV_WARP_CONTEXTS`) and the 4 tier-1 slots (`CCV_TIER1_WARPS`);
- CTA slots (`CCV_P_MAX_CTA` = 8), scratchpad regions (128 KB) and barrier entries (64);
- CTA launch and admission, and the warp-to-CTA-to-grid tables;
- the demotion policy, the restore pick and the forward-progress guard;
- the migration sequencer, which commands RCU, FET and PCA for each demotion and restore;
- PCA's 31 places, as a free list with reservations;
- kill: grid to warp mask, the broadcast to eight blocks, the epoch and the ack gather;
- each warp's identity (`ctaid`, `warp_in_cta`), sent to OOE at every activation.

**It does not own:** the parked state itself (PCA), the warp's registers and their names (RCU and OOE), the divergence state (FET), barrier semantics (SYU), or the decision that a load has missed MLC (OOE raises that trigger).

### Why RAU and PCA are separate blocks

The partition (Stage 2) split control from storage, and the reasons still hold:

1. **Width.** PCA's data channels are 1,038 and 1,060 wires each way, to RCU and FET. RAU's widest channel is 281 wires, and most are 10 to 60. Merged, the block would carry about 4,200 wires of row data through the same module as the launch and kill logic.
2. **Floorplan.** PCA should sit beside RCU's register file and FET, where its rows go; RAU talks to eight blocks, including the kill star (Q-42), and wants the centre. One block cannot be in both places.
3. **Kind of logic.** PCA is 16 SRAM macros and 5 register files (about 67 KB plus the divergence state) under MACRO rules, idle about 73% of the time. RAU is a few thousand flops of tables and state machines under the clock-gating and NGD rules. Separate blocks keep each under its own rules, clock gate and units.
4. **Verification.** RAU's correctness is deadlock freedom and conservation of slots and places, which is a formal job and wants a small state space with no data arrays. PCA's is data integrity and row order, checked by SECDED and simulation.
5. **One ack that sees both halves.** PCA receives RCU's rows and FET's divergence state, so it alone can say a migration has landed (A-3). RAU then needs no knowledge of rows or credits.

The cost of the split is two narrow channels (`ccv_rau_pca_mig`, 15 wires, and `ccv_pca_rau_mig_done`, 10) and one hop on each migration's command and done, small against a 17-cycle transfer. **Decided (DA rev 140): separate blocks with one architect.** WA owns both specs; each block has its own implementation owner, as MIU and DCU do: WI builds the RAU and PI the PCA, each from a handoff WA writes.

## Interfaces

RAU has 14 channels, all rate 1 and all narrow (10 to 281 wires), plus the kill broadcast and the CSR port. The schema is the authority; this table is the RAU spec's (rev 72), with DA rev 139's count added.

| Channel | Dir | Peer | Bits | What it carries |
| --- | --- | --- | --- | --- |
| `ccv_ooe_rau_status` | in | OOE | 17 (+2) | stall, MLC miss seen (the demotion trigger), retired count, `fault_taken`, `exited`; DA rev 139 adds the triggering warp's memops outstanding, 2 bits saturating at 3 (OA 582; TI's row) |
| `ccv_ooe_rau_drained` | in | OOE | 71 | the demoted warp's state is ready, its resume PC, or `refused` (its exit had already retired) |
| `ccv_pca_rau_mig_done` | in | PCA | 6 | a migration landed: `direction` 0 demotion, 1 restore |
| `ccv_miu_rau_ready` | in | MIU | 5 | a miss-demoted warp's last abandoned load is answered: ready to restore (TI-21) |
| `ccv_syu_rau_ready` | in | SYU | 5 | a barrier-demoted warp's barrier answer: ready to restore (TI-40) |
| `ccv_cru_rau_cfg` | in | CRU | 74 | thresholds, launch enable, the host's `kill_grid` |
| `ccv_rau_fet_launch` | out | FET | 210 | a warp becoming resident: start PC, code bounds, ASID, CTA slot, `tier1_id`, `live_mask` |
| `ccv_rau_ooe_alloc` | out | OOE | 54 | `alloc_op` free, launch, restore-allocate or restore-activate; `tier1_id`; identity; `barrier_count`; `cta_slot` |
| `ccv_rau_ooe_demote` | out | OOE | 6 | squash this warp to its retirement boundary |
| `ccv_rau_rcu_mig` | out | RCU | 6 | migration command: `warp_id`, `direction` |
| `ccv_rau_fet_mig` | out | FET | 8 | the same command, with `tier1_id` |
| `ccv_rau_pca_mig` | out | PCA | 11 | the same command, with `pca_place`; `direction` 1 starts a restore |
| `ccv_rau_miu_cta` | out | MIU | 277 | a CTA's scratchpad bounds, launch block address, .const range, `local_base` |
| `ccv_rau_syu_alloc` | out | SYU | 58 | barrier entries and residency: free, allocate, demote, restore |

**Sidebands.** Kill: `kill_valid`, a 32-bit `kill_warp_mask` and a 2-bit `kill_epoch` to FET, DEC, OOE, RCU, MIU, SPM, SYU and PCA; each returns a `kill_ack` level with `kill_ack_epoch` (RA-14, RA-23). CSR: a credited request and response port from CRU (Q-47). Wake: 6 inbound channel wakes into RAU's clock gate, and RAU drives each outbound wake at least `CCV_WAKE_LAT` = 4 cycles before valid.

**Missing:** nothing delivers a grid descriptor to RAU (Q-50; section 9).

## State

RAU is small: about 4k flops of tables and state machines, plus about 4.8k more if the grid table is built as flops rather than a register file. All figures below are AR's first-pass estimates, not syntheses; the tier column follows the spec (decided, provisional, or new in this pass).

| Structure | Contents | Size | Flops (est.) | Tier |
| --- | --- | --- | --- | --- |
| Warp context table | state (free, waiting to launch, resident, demoting, parked, restoring), `tier1_id`, `cta_slot`, `pca_place`, ready bit, demotion kind | 32 x about 20 bits | 640 | decided (32 entries) |
| Restore age order | oldest-ready pick among parked warps | 32 x 31 / 2 age matrix, or a 6-bit sequence per warp | 190 to 500 | new |
| Tier-1 slot table | resident warp, a demote in flight, progress counter (8 bits, saturating) | 4 x about 16 bits | 64 | decided |
| CTA slot table | grid, scratchpad base and limit, barrier base and count, `ctaid`, warps and exits | 8 x about 120 bits | 960 | provisional (`CCV_P_MAX_CTA`) |
| Identity table | `ctaid` and `warp_in_cta` per warp | 37 x 32 = 1,184 bits | 1,184, or about 160 if `ctaid` is read from the CTA table | new |
| Grid table | per resident grid: entry PC, code bounds, ASID, .const range, launch block, `local_base`, dimensions, next CTA, needs | 8 x about 600 bits | about 4.8k as flops | new (section 9) |
| Scratchpad region free list | over 128 KB; granule open | 8 intervals, or a 128-bit map at 1 KB | 130 to 270 | decided (owner), granule open |
| Barrier entry free list | 64 entries, a CTA's run contiguous | 64-bit map | 64 | decided |
| Place free list | 31 places, free and reserved | 31-bit map + reservations | about 40 | decided (DA rev 139) |
| Migration sequencer | up to 4 in flight: warp, direction, place, slot, phase | 4 x about 17 bits | 70 | decided (RA-28) |
| Kill | epoch, mask, the eight acks with their epochs | about 70 bits | 70 | provisional (epoch 2 bits) |

The largest single item is the grid table. The identity table can almost vanish: `ctaid` is per CTA and already in the CTA slot table, so only 5 bits of `warp_in_cta` per warp need be kept.

## Flows

Every flow below is the spec's (RAU tab rev 72), except where it says first pass. The diagram after this section shows a warp context's states.

### Admission and launch

1. A grid arrives (today from the oracle; Q-50, section 9). RAU admits its next CTA only if a CTA slot, the CTA's scratchpad region, its barrier entries and a warp context for each of its warps all fit. Physical registers are not an admission resource (A-30, A-49).
2. RAU sends `ccv_rau_syu_alloc` allocate (the CTA admitted whole: barrier base and count, its warp mask, its last warp's live lanes) and `ccv_rau_miu_cta` (scratchpad bounds, launch block, .const range, `local_base`).
3. Each warp of the CTA waits for a free tier-1 slot. When it gets one, RAU sends `ccv_rau_ooe_alloc` launch (OOE maps its registers to the zero registers, so it may issue at once), then `ccv_rau_fet_launch` a cycle later.

### Demotion (miss)

1. OOE raises the trigger on `ccv_ooe_rau_status` when its ROB head is a load blocked past `CCV_DEMOTION_THRESHOLD_MLC` (75), with the warp's memops outstanding.
2. RAU decides (section 6). It declines, never queues, when 4 migrations are in flight, when no place is free beyond those reserved, or when the occmo3 rule says no. OOE reports again later while the head still waits.
3. Accepting, RAU reserves a place and sends `ccv_rau_ooe_demote`. It reaches OOE 2 x `CCV_LAT_HOP` + 1 = 5 cycles after the trigger.
4. OOE squashes to retirement and answers `ccv_ooe_rau_drained`. With `refused` = 1 (the warp's exit had already retired), RAU returns the place and cancels.
5. Otherwise RAU sends the three commands, `ccv_rau_rcu_mig`, `ccv_rau_fet_mig` and `ccv_rau_pca_mig`, direction 0. RCU streams 17 rows to PCA and FET its divergence state; the abandoned loads keep landing as orphan fills.
6. `ccv_pca_rau_mig_done` direction 0: RAU frees the slot to OOE (`alloc_op` free) and tells SYU (demote). The slot may now take a restore or a launch, but not the restore of its own demotee until this done.

A barrier demotion is the same, triggered by a barrier wait past `CCV_DEMOTION_THRESHOLD_BARRIER` (50); SYU answers when the barrier completes.

### Restore

1. A parked warp becomes ready when MIU reports its last abandoned load answered (`ccv_miu_rau_ready`) or SYU answers its barrier (`ccv_syu_rau_ready`).
2. With a free slot, RAU picks the oldest ready warp and sends `ccv_rau_ooe_alloc` restore-allocate; OOE takes 16 GPR and 4 predicate names from the slot's reservation and sends RCU the map. The pick reaches OOE `CCV_LAT_HOP` + 1 = 3 cycles after both conditions hold.
3. RAU sends the three commands, direction 1. PCA sends the 17 rows to RCU in order, one warp at a time, and the divergence state to FET.
4. `ccv_pca_rau_mig_done` direction 1 (every row's credit is back, so RCU has written it): RAU sends restore-activate, frees the place, tells SYU (restore) and starts the warp's progress count.

### Exit

On `exited` (the exit retired and nothing of the warp is left in flight), RAU frees the slot. On a CTA's last warp it also frees the CTA's scratchpad region, barrier entries (`ccv_rau_syu_alloc` free) and CTA slot. A demote that races an exit gets `refused` and is cancelled (TI-25).

### Kill

- **Host kill** (grid-scoped, from `kill_grid` on `ccv_cru_rau_cfg`): RAU maps the grid to a 32-bit warp mask from its tables, broadcasts it with a new epoch, counts only acks carrying that epoch, and relaunches once all eight hold.
- **Fatal fault** (`fault_taken`): RAU kills every warp of the context and launches nothing more for it (IS-2).
- **Machine check** (CRU, AR 370): RAU kills every valid context, waits for no ack, and launches nothing until the host resets the core (AR 389).

> **Figure, as text** (drawn in the live doc): a warp context's states in RAU · 7 states, every move a RAU command or a peer's answer
>
> *A warp context moves between tier 1 and PCA only on RAU commands.* Resident (tier 1) is the highlighted state.
>
> - **Free** → Waiting to launch: CTA admitted.
> - **Waiting to launch** → Resident (tier 1): slot free.
> - **Resident (tier 1)** → Demoting: trigger accepted, place reserved.
> - **Resident (tier 1)** → Free: exited, slot freed.
> - **Demoting** → Parked in PCA: done, direction 0.
> - **Parked in PCA** → Parked, ready: MIU or SYU ready.
> - **Parked, ready** → Restoring: slot free, oldest.
> - **Restoring** → Resident (tier 1): done, direction 1: activate.
> - Note: a drained with refused = 1 sends a demoting warp to exit; a kill returns any state to free.
A warp leaves tier 1 only through a demotion RAU accepts, and returns only into a free slot, oldest ready first.

## Policy

**The demotion rule is occmo3 (DA rev 139, 2026-11-30).** On the MLC trigger, RAU demotes while the core's unexited warps (resident, parked, and those waiting to launch) exceed `CCV_TIER1_WARPS`, or while the triggering warp has `CCV_P_RAU_MO_THRESH` = 3 or more memops outstanding at MIU. Otherwise it declines.

- The first term keeps the slot exchanges a full core needs: the replay drain returns the slot during the fill, so a waiting warp runs meanwhile.
- The second keeps what a stream gains with no waiter: a demoted warp's loads still land as orphan fills, and its reservation-station share goes to the three warps left, so more lines are in flight than the window alone holds.
- S1's demotions carry 1 or 2 memops at every trigger, and its costly ones were all in kernels with no more warps than slots (OI-298, OI-301). Neither term fires for them.

**Measured** (latency 1,000; light OOE point ROB 36, RS 30 / 32, PHYS 192; PCA 31 places; concurrent migrations; OI-302, OI-303):

| Rule | S1 vs demotion off | 4-warp stream | w8 | w16 | w32 |
| --- | --- | --- | --- | --- | --- |
| occmo3 (decided) | -0.30 to -0.38% | 4.09 | 7.95 | 14.46 | 14.51 |
| evict (the old rule) | +1.85% | 4.09 | 7.95 | 14.46 | 14.51 |
| occupancy alone | -0.38% | 3.64 | 7.95 | 14.46 | 14.51 |
| 3 memops alone | -0.08% | 4.09 | 7.79 | 13.73 | 8.57 at 29 places |

Bandwidth columns are B/cycle. w32 for the last row was measured at 29 places, before the spares; the others at 31.

**Restore pick.** The oldest ready parked warp goes into a free slot. Restoring a warp before it is ready, into a slot that would otherwise idle, is a knob, default off (it lost about 1%, PF-41).

**Residency.** A restored warp cannot demote again until it has retired P = 8 instructions (swept at 1, 8 and 32). Progress counts retirements, not cycles, because a warp that restores and misses at once has burned residency without progress.

**Fallback trigger.** `CCV_DEMOTION_THRESHOLD` (50 cycles) catches stalls that are not misses. It never fired in the PF-55 runs; whether to keep it is open (section 11).

**Knobs, kept as parameters, not structure** (the spec's main risk is policy churn): the two thresholds (CSR-programmable on `ccv_cru_rau_cfg`), P, `CCV_P_RAU_MO_THRESH`, the rule (occmo3, evict, swap), provisional restore, and the number of migrations in flight (up to 4).

## Deadlock and forward progress

**Deadlock, not logic, is RAU's real hazard** (the spec's own words): nothing here is hard to build, and everything is easy to get wrong in a way only a long run reveals. Each hazard below has a rule today; WA owns proving them.

| Hazard | How it happens | The rule that prevents it | Where |
| --- | --- | --- | --- |
| No place for a drained warp | 32 live warps fill 4 slots and 28 places; a drained warp finds no place, and the restore that would free one waits on its slot (gtw32) | A place is reserved when the demote is sent, never at drained; 3 spare places | AR 431, OI-234, DA rev 139 |
| Everything parked, nothing runs | Every resident warp demoted with no waiter | Every parked warp becomes ready in bounded time: its loads are answered, or its barrier completes; a free slot always takes the oldest ready warp | spec, TI-21 |
| A barrier larger than tier 1 | A CTA with more than 4 warps waits at `bar.sync` while its other warps cannot get a slot | Barrier waiters demote (threshold 50), so the rest launch and arrive; SYU answers when the barrier completes | TI-40 |
| Thrashing | A warp restores, misses at once, demotes again, never retires | P = 8 retirements before a restored warp may demote again | spec |
| A restore before its own demote lands | A slot's next occupant restores while its previous demote is still moving | A slot's restore waits for its own demote's done | RA-28 |
| An exit races a demote | The exit retires after the trigger, before the demote lands | Every demote gets exactly one drained; `refused` cancels with nothing moved | TI-25 |
| A kill mid-migration | A killed warp's rows are partly in PCA or RCU | PCA drops any partial context and acks only once its rows' credits are home; RAU counts only acks of the current epoch | RA-14, RA-23 |
| Interleaved restores | RCU's restore FIFO launches only its head warp; an interleaved row waits on a pairing with no credit left | PCA finishes one warp's 17 rows before the next | RA-28 (b)-(d) |

**Properties for formal** (a first list, WA's to complete). Safety: free + reserved + occupied places = 31; free + occupied slots = 4; at most 4 migrations in flight; each warp in exactly one state; no restore-activate before its done; no relaunch before all eight acks of the current epoch, except a machine check. Liveness, under bounded memory and barrier answers: every parked warp is eventually restored, every admitted CTA eventually exits or is killed.

## PCA

PCA (block P, `ccv_pca`, one instance) is dumb storage plus a migration bus: 31 places for at most 28 parked warps, stored by the place RAU names, with no table of its own (PCA tab rev 27).

**Arrays** (AR 375 under TI-481's macro limits; places DA rev 139):

- Parked rows: 31 places x 17 rows x 1,024 bits (67.5 KB), in `ccv_common_sram_1rw` with SECDED. A migration moves a row a cycle, which a half-rate SRAM gives only from two banks split by row parity: 16 instances (2 banks x 8 column slices of 128 data + 9 check bits), each 137 x 264, 4.41 KiB.
- Up to 30 places fit the 256-row depth at no cost; the 31st adds 8 rows per instance, about +2.1 KiB (+3% of PCA's arrays; AR 464).
- Divergence state: 31 x 1,056 bits, in 5 `ccv_common_rf_1r1w` of 31 x 212.

**Timing.** A migration is 17 rows (16 GPR rows, then the predicate row) plus one divergence-state message: `CCV_MIGRATION_CYCLES` = 17, derived (A-22). PCA moves one migration at a time; RAU may have up to 4 outstanding, which queue at PCA. At one swap per about 125 cycles the path is busy about 27% of the time.

**Contracts:**

- A demotion's rows arrive in any order against RAU's command and FET's state; the predicate row arrives last and closes the transfer (TI-24 (4)). PCA acks direction 0 once it holds all three.
- A restore sends `mig_row` 0 to 16 in order, one warp at a time, the divergence state to FET, and acks direction 1 only once every row's credit is back, so RCU has written it (TI-13).
- On a kill, PCA drops every killed warp's context, parked or moving, and acks once quiesced (RA-14).

**Open for WA:** whether one migration at a time at PCA now binds at 32 warps with 3 spares. The w32 figure (14.51) sits near the 128-MSHR wall (about 16.4 B/cycle), so the MSHRs probably bind first; a run with PCA at two migrations would show it.

## Grid table and the host launch path (Q-50)

**Nothing hands RAU a grid today** (Q-50, open): the stub launches every warp from the oracle, so no launch has been exercised. This section is AR's first-pass proposal, for WA to accept, change or replace; the channel is a TI row and CRU's side is AR's until CRU has an architect.

**What a descriptor must carry** (AR, 2026-10-22, TI-26 and TI-27): the entry PC, code bounds and ASID; the grid and CTA dimensions and the thread count T; the scratchpad and barrier needs; the per-CTA launch block address; the module's .const range; and the context's `local_base`.

**Proposal:**

1. **Delivery: a narrow, multi-beat channel from CRU.** The host writes the descriptor to CRU's CSRs and then a launch register; CRU sends it to RAU on a new channel `ccv_cru_rau_grid`, 64 bits of payload a beat plus a field index, about 75 wires. Launches are rare, so 10 beats cost nothing, against about 600 wires for a one-beat channel. RAU acks when the grid has a table entry, which gives the host back-pressure.
2. **Table size: 8 entries,** one per possible resident CTA (`CCV_P_MAX_CTA`): a grid holds an entry while it has CTAs resident or left to launch. Further grids wait in the host's queue, not in RAU.
3. **Kill selector: an 8-bit host grid id** stored in each entry and matched by the 8 entries (`CCV_L_W_GRID_SEL` = 8 stays, as a tag rather than an index). A `kill_grid` that matches no entry kills nothing, which answers Q-50's second question.
4. **Storage: a 1r1w register file** of 8 x about 600 bits for the fields read once a CTA (entry PC, code bounds, ASID, .const range, launch block, `local_base`, dimensions), plus flops for each entry's valid bit, tag, next CTA index and CTAs left (about 640 flops in all, against about 4.8k as flops).
5. **Per-CTA values** are formed at admission: `ctaid` from the next CTA index, the launch block address from the grid's base and a stride (field to add), live lanes from T (TI-27).

**Still open in it:** where the stride comes from; whether one context's grids share an ASID check; and TI-26's open part, that loading a new module needs the I-cache, ITLB and TLB invalidated while launch is closed, which is the host path's to issue.

## Physical, timing and verification

**Timing is not RAU's problem, with two exceptions.** Everything it decides is a few bits wide, and most of it can take a cycle more without cost: a demote already takes 5 cycles to reach OOE and a migration 17 cycles to move.

- **Admission's fit search** looks for a run of free scratchpad granules and a contiguous run of barrier entries. A run search over a 128-bit map in one cycle is deep (AR's guess: past 25 NGD with fanout). Admission is rare, so make it a multi-cycle search, or keep the regions as 8 sorted intervals.
- **The demotion decision** needs the count of unexited warps. Keep it as a counter updated at launch and exit, not a popcount of 32 states.
- The oldest-ready pick (32 entries) and the kill mask (a tag match over 8 grids, then a per-warp select) are shallow.

Every output comes straight from a flop (the block rule), and every enable from RAU's own flops (CG-5), so a trigger is acted on a cycle after it lands.

**Clock gating.** RAU is idle almost every cycle: its tables change only at launch, demotion, restore, exit and kill. Its registers should gate well past the 75% DCGE bar.

**Floorplan.** RAU wants the centre: it drives the kill broadcast to eight blocks and gathers their acks (the star Q-42 names), and talks to OOE, FET, RCU, MIU, SYU, PCA and CRU. PCA wants to sit by RCU and FET.

**Verification, model first** (DA 119, as for RCU, MIU and DCU):

- The model replaces `class Rau` (and, if WA so decides, `class Pca`) behind the same ports, in both hosts, and must read only its own receivers and write only its own senders (the swap boundary).
- What the stub already gives it: coverage bins `demote`, `demote_no_place`, `demote_spare` and `restored`; the negative control `--break demote-no-place`; the knobs `CCV_RAU_DEMOTE`, `CCV_RAU_MODE`, `CCV_RAU_CONCURRENT`, `CCV_RAU_PLACES`, `CCV_RAU_P`, `CCV_RAU_READY` and `CCV_RAU_RESTORE`.
- What it lacks: any kernel with more than one CTA, a real launch, an exit race, a kill during migration, a barrier larger than tier 1. Each needs a kernel or a control.
- Formal: section 7's properties on the RTL, under SymbiYosys through the gate's Yosys shim.

## Open questions for the RAU architect

Numbered so WA can cite them; each says where its answer goes. The first five gate the model.

| # | Question | Where it goes |
| --- | --- | --- |
| 1 | **The host launch path (Q-50).** Take, change or replace section 9's proposal: a multi-beat `ccv_cru_rau_grid`, 8 grid entries, an 8-bit tag for `kill_grid`, a register file for the fields | WA with AR (CRU's side); the channel to TI |
| 2 | **Admission.** Is a CTA admitted whole (scratchpad, barriers and all its warp contexts at once), as SYU's allocate op already assumes, or per warp? | WA; the spec |
| 3 | **A free slot's next occupant.** When a restore and a launch both wait, which goes first? The stub's order is not the spec | WA; a model sweep |
| 4 | **Scratchpad granule and fit.** 8 sorted intervals or a bitmap; granule size; first fit; fragmentation with 8 CTAs over 128 KB | WA |
| 5 | **The stub against the spec.** The stub runs one migration at a time by default (TI-673 makes 4 the default), launches from the oracle, takes evict as its default rule and holds 29 places. The model starts from the spec, and TI brings the stub along | WA, TI |
| 6 | **Residency.** P = 8 retirements stands; the spec still lists whether it should be cycles or retirements, and that is answered: retirements | WA closes it |
| 7 | **The fallback trigger.** `CCV_DEMOTION_THRESHOLD` never fired in PF-55's runs. Keep it, re-aim it, or drop it | WA; OA (OOE raises it) |
| 8 | **PCA's one migration at a time.** Does it bind at w32 with 3 spares, or do the 128 MSHRs bind first? | WA; an OI or RH run |
| 9 | **The identity table.** Keep 37 bits a warp, or read `ctaid` from the CTA table and keep 5 | WA |
| 10 | **Restore order.** Oldest ready, or a priority for barrier-ready warps and the CTAs nearest exit | WA; a model sweep |
| 11 | **The PCA spec.** Answered (DA rev 140): WA owns it with RAU's | Daniel |
| 12 | **Who builds it.** Answered in part (DA rev 140): two implementation sessions, WI for the RAU and PI for the PCA, each model first from WA's handoff; when each starts is Daniel's, on WA's advice | Daniel, on WA's advice |

## Plan skeleton

The order RCU and MIU followed, for WA to fill and own. No phase carries a date (Daniel, 2026-11-16).

1. **Questions first.** WA reads this doc, the RAU and PCA tabs and the stubs, then raises its questions as WA rows. Questions 1 to 5 of section 11 gate the model.
2. **The spec at model depth.** WA rewrites the RAU tab (and PCA's) from this doc: structures with sizes and tiers, every event the model must show, the timing of each flow, and the formal properties. The stale parts of the RAU tab go in the same pass.
3. **The implementation handoff.** WA writes `docs/rau-impl.md` for WI and docs/pca-impl.md for PI (DA rev 140: separate implementation owners), as RA wrote `docs/rcu-impl.md`, with its exit table.
4. **M0, the model.** The model is the RAU in both hosts, every kernel and negative control passing, with the stub kept behind `CCV_RAU_IMPL=stub`. Kernels that exercise launch, exit races, kill during migration and barriers wider than tier 1 come with it.
5. **PF-55 again, on the model.** OI or RH reruns the 4-warp stream, w8, w16 and w32 and S1 with the model in place of the stub. The decided targets (DA rev 139) must hold.
6. **M1 onward, the RTL.** WA defines them: units, clock gating and NGD met, formal properties proven, the SV-hosted run matching the model.
