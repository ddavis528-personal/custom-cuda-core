<!-- design-snapshot url=https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 tab=RAU rev=96 exported=2026-11-30 status=living -->
> **Snapshot: do not edit.** Exported from *CCV per-block architecture specs*, tab *RAU*, at revision 96 on 2026-11-30 ([live doc](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# RAU — resource allocation unit

Block A, ccv\_rau, one instance. **Owner: WA (RAU and PCA architect, DA tab revs 139-140), from rev 73.** AR stops editing this tab and sends any cross-block text as a row with WA in Needs. The implementation owner is WI, once Daniel starts it. RAU owns every allocatable resource of the core and the policy that moves warps between tier 1 and PCA. It sits beside the pipeline, never sees an instruction and allocates no physical register (A-30).

**Status: model depth (2026-11-30).** It takes in AR's *CCV RAU Architecture* doc (rev 19) and the answers to WA-1 to WA-19, which are in the WA tab of the register and its responses table. WA-19, whether MIU's drain bit covers `.shared` stores, is settled by MA-58, and AR-478 confirms SPM's side. Where this tab and `schema/interfaces.json` or `params/ccv_params.json` disagree, they win. TI's changes for these rows are listed under Scope and ports, and they land with TI's next gate. Everything below is what WI's model implements and what M0 holds it to. WI's handoff is `docs/rau-impl.md`.

## Scope and ports

**Owns:** warp slots, scratchpad regions and barrier entries; CTA launch; the warp-to-CTA-to-grid tables; kill mask generation and the kill epoch; the migration sequencer; demotion policy and the forward-progress guard; the identity values every warp's `srd` reads.

**Does not own:** anything in the datapath. RAU is beside the pipeline, not in it. It never sees an instruction, and it allocates no physical registers: those are OOE's rename pool (A-30, closed 2026-10-02).

| In | From |
| --- | --- |
| `ccv_ooe_rau_status` | OOE — stall, MLC miss seen, retired count, fault\_taken, exited |
| `ccv_ooe_rau_drained` | OOE — architectural state ready, resume PC, refused |
| `ccv_pca_rau_mig_done` | PCA — a migration landed, either direction |
| `ccv_miu_rau_ready` | MIU — a miss-demoted warp's last abandoned load is answered: ready to restore |
| `ccv_syu_rau_ready` | SYU — a barrier-demoted warp's barrier answer: ready to restore |
| `ccv_cru_rau_cfg` | CRU — thresholds, launch enable, host kill |
| kill acks | eight blocks, plus epoch echo |

| Out | To |
| --- | --- |
| `ccv_rau_fet_launch` | FET — start PC, code bounds, ASID, CTA slot |
| `ccv_rau_ooe_alloc` | OOE — free, launch, restore-allocate or restore-activate; tier-1 slot; identity |
| `ccv_rau_ooe_demote` | OOE — squash to retirement |
| `ccv_rau_rcu_mig` | RCU — migration command, paired with OOE's register map |
| `ccv_rau_fet_mig` | FET — the divergence-state half of the same command |
| `ccv_rau_pca_mig` | PCA — the same command, with the parked place |
| `ccv_rau_miu_cta` | MIU — scratchpad bounds, launch block address, .const range, local\_base |
| `ccv_rau_syu_alloc` | SYU — barrier entries and residency: allocate, free, demote, restore |
| kill broadcast | eight blocks |

**Applied by TI (TI-675, TI-679, TI-683, TI-684, TI-686) on its branch and on gate-scratch/TI-pf55, landing with TI's next gate; not yet in the tables above:**

| Channel | Direction | Fields | Used in |
| --- | --- | --- | --- |
| `ccv_cru_rau_grid` | in, from CRU | `grid_beat_idx` 4, `grid_beat_last` 1, `grid_beat_data` 64 | Flows, Grid intake |
| `ccv_rau_cru_grid_evt` | out, to CRU | `grid_evt` 2, `grid_tag` 8, `grid_cause` 3 | Grid intake, Exit and retire, Kill |
| `ccv_rau_spm_zero` | out, to SPM | `spm_base`, `spm_limit` | Exit and retire |
| `ccv_spm_rau_zero_done` | in, from SPM | `spm_base` | Exit and retire |
| `ccv_miu_rau_drain` | in, from MIU | `drained_slots`, one bit per CTA slot: a level with no credits, held current by `CCV_LAT_DRAIN_SLACK` | Exit and retire |
| `memops_out` on `ccv_ooe_rau_status` | in, from OOE | 2 bits, saturating | Demotion (occmo3) |
| `asid` on `ccv_cru_rau_cfg` | in, from CRU | `CCV_W_ASID`, the core's current ASID | Grid intake (cause 4) |

The params are `CCV_RAU_KILL_LIMIT` (a derive, 49,248 today) and `CCV_PCA_KILL_ACK_BOUND` (72).

## Structures

Everything RAU decides from is in these tables, written only from its own receivers (the swap boundary). Widths follow the params on gate-scratch/TI-pf55. The flop counts are the model's state, not a floorplan: WI may put the grid table's payload in a register file.

| Structure | Entries | Fields (bits) | Notes |
| --- | --- | --- | --- |
| Context table | 32 (`CCV_WARP_CONTEXTS`) | state 3, tier1\_id 2, cta\_slot 3, warp\_in\_cta 5, pca\_place 5, ready\_miu 1, ready\_syu 1, age 6, restored 1, since\_restore 8 | 35 × 32 = 1120 flops. A warp's CTA index, grid and lane mask are read from its CTA slot, never copied (WA's Q9). `age` is a wrapping sequence, stamped when the warp parks or its launch is queued; 6 bits order 32 contexts without ambiguity. `since_restore` registers OOE's `retired_since_restore` from status (`CCV_W_RETIRED_CNT` = 8, saturating). OOE counts from the restore. |
| Tier-1 map | 4 (`CCV_TIER1_WARPS`) | valid 1, ctx 5 | 24 flops. The inverse of tier1\_id, so a free slot is found by a priority encoder. |
| CTA table | 8 (`CCV_P_MAX_CTA`) | state 2, grid 3, ctaid 32, spm\_base 10, spm\_limit 11, bar\_base 6, bar\_count 5, warps 6, warps\_left 6 | 81 × 8 = 648 flops. SPM is counted in 128 B granules, 1024 of them. `spm_limit` is exclusive, so it takes 11 bits. On `miu_cta` RAU sends bytes, inclusive: base 128 × `spm_base`, limit 128 × `spm_limit` − 1 (WA-10 (16)). A CTA with no SPM gets base 128 and limit 0, empty under MIU's rule that limit < base is empty; base 0 and limit −1 would wrap in 17 bits (MA rev 330). `miu_cta` goes at least one cycle before the CTA's first `fet_launch`. A RETIRING slot's SPM interval counts as taken until its zero is done. |
| Grid table | 8 (`CCV_P_GRID_ENTRIES` = `CCV_P_MAX_CTA`) | state 3, tag 8, asid 8, T 11, barrier\_count 5, granules 11, cta\_count 32, next\_ctaid 32, ctas\_live 4, and the seven 64-bit beats (entry PC, code\_bounds ×2, launch\_block\_addr, const\_base, const\_limit, local\_base) | Control: 114 × 8 = 912 flops. Payload: 448 × 8 bits, read once per launch, a candidate for a register file. |
| Grid staging | 1 | beat count 4, the fields of beats 0-8 | Collects the `ccv_cru_rau_grid` beats. On `grid_beat_last` it becomes a table entry if it passes the never-fit check. If it fails, RAU drops it and sends a launch-error event. |
| Place map | 31 (`CCV_PCA_PLACES`) | free bitmap 31, reserved count 5 | A demotion reserves a place when the demote is sent. It binds the lowest free place at drained. A restore frees its place at restore-activate. Invariant: free + reserved + bound = 31. |
| Barrier map | 64 (`CCV_BARRIER_ENTRIES`) | free bitmap 64 | A CTA takes a contiguous run of `barrier_count` entries, first fit, and returns it at retire. |
| Migration count | 1 | 3 | Migrations in flight, at most 4 (RA-28). |
| Unexited count | 1 | 6 | Live warps not yet exited, for occmo3. |
| Last status | 1 | `memops_out` 2, plus the rest of `ccv_ooe_rau_status` | Registered as it arrives. The demotion decision reads only registered state. |
| Kill state | 1 | state 2, epoch 2, mask 32, ack 8, kind 2 | See Flows, Kill. |
| Admission head | 1 | grid 3, valid 1 | The oldest ACCEPTED or LAUNCHING grid with CTAs left. In-order admission never looks past it (WA-2). |

Control state totals about 3 k flops, plus the grid payload. Every output channel is driven from its own flops (RST-1, CG-5). The tables sit behind `_en` enables written from RAU's own state, so a quiet core clock-gates almost all of it.

## States

### A warp context (7 states, 3 bits)

| From | To | Cause | What RAU does |
| --- | --- | --- | --- |
| FREE | ACTIVE | its CTA is admitted and a tier-1 slot is free | sends `ooe_alloc` launch, then `fet_launch` a cycle later |
| FREE | QUEUED | its CTA is admitted and no tier-1 slot is free | waits in the free-slot order (WA-3), by its CTA's admission `age` |
| QUEUED | ACTIVE | it wins a free slot | as FREE to ACTIVE |
| ACTIVE | DEMOTING | RAU's demotion decision | sends `ooe_demote` and, in the same cycle, `syu_alloc` demote (WA-10 (1)); clears both ready bits; reserves a place, adds 1 to the migration count |
| DEMOTING | ACTIVE | `drained` with `refused` | unreserves the place, subtracts 1 from the migration count, sends `syu_alloc` restore to undo the demote op. TI-25 as ruled: only an exit refuses, and the warp's `exited` frees it (Exit and retire). |
| DEMOTING | PARKING | `drained`, normal | binds the place and sends the direction-0 commands to RCU, FET and PCA. The tier-1 slot stays held until PCA's done. |
| PARKING | PARKED | `ccv_pca_rau_mig_done, direction 0` | sends `ooe_alloc` free (OOE holds the slot drained until then; WA-11 (5)), frees the tier-1 slot, subtracts 1 from the migration count. `age` is kept. The ready bits were cleared at the demote send. |
| PARKED | RESTORING | it wins a free slot with both ready bits set | sends `ooe_alloc` restore-allocate and the direction-1 commands; adds 1 to the migration count |
| RESTORING | ACTIVE | `ccv_pca_rau_mig_done, direction 1` | sends `ooe_alloc` restore-activate and `syu_alloc` restore, frees the place, subtracts 1 from the migration count, sets `restored` |
| ACTIVE | FREE | exit on status | sends `ooe_alloc` free, frees the tier-1 slot. The last warp of a CTA retires it. |
| any but FREE | FREE | a kill that covers it, once every ack of the epoch is in | releases what it held, sends no free (Flows, Kill) |

A QUEUED warp is a launch that has its CTA's resources but no slot; it never holds a place. The stub has no QUEUED state, because it launches a CTA warp by warp. Here the CTA is admitted whole and its warps queue (WA-2).

### A CTA slot (3 states)

FREE → LIVE at admission, when the whole CTA fits: a context for each warp, an SPM interval, a barrier run and a grid entry with CTAs left. Each context comes back at its own warp's exit (Exit and retire), not at retire. LIVE → RETIRING when its last warp exits: RAU sends `syu_alloc` free for its barrier run, and `ccv_rau_spm_zero` for its interval. RETIRING → FREE on the `ccv_spm_rau_zero_done` that answers its zero: SPM answers zeros in order, so each `zero_done` belongs to the oldest zero outstanding (WA-10 (17)). The barrier run comes back at RETIRING; the SPM interval only at FREE. A kill moves a LIVE slot straight to RETIRING.

### A grid entry (5 states)

| From | To | Cause | Event to CRU |
| --- | --- | --- | --- |
| FREE | ACCEPTED | staging passes the never-fit check | accepted |
| ACCEPTED | LAUNCHING | it becomes the admission head | none |
| LAUNCHING | DRAINING | its last CTA is admitted | none |
| DRAINING | FREE | its last live CTA retires | done |
| any | FREE | a host kill by its tag, or a fault kill | done, with a kill cause |

A staging grid that can never fit takes no entry. RAU sends a launch-error event with the cause and drops it (AR-468). `grid_evt` is 2 bits: accepted, done, error, and 3 killed (AR 469 (3)). `grid_cause` is 3 bits (WA-18 (1)). On an error: 0 T (zero, or over the limit), 1 SPM, 2 barriers, 3 a live tag (AR 469 (8)), 4 an ASID that is not the core's current one (AR 475). On killed: 0 host, 1 fault, 2 a stuck kill escalated to a machine check (WA-17 (4), AR 477).

## Flows

Cycle t is the cycle RAU registers the input that starts a flow. `CCV_LAT_HOP` = 2 is the link between RAU and any block, so a message RAU sends at t is seen there at t + 2.

### Grid intake

1. CRU sends a grid as nine beats on `ccv_cru_rau_grid` (`grid_beat_idx` 0-8, `grid_beat_last` on beat 8) into the staging entry. Beat 0 holds tag, asid, T, barrier\_count and granules; beat 1 the CTA count; beats 2-8 the seven 64-bit fields (TI-675).
2. On the last beat RAU runs the never-fit check: ceil(T / 32) > `CCV_WARP_CONTEXTS`, granules > 1024, or barrier\_count > 16 (per CTA; the pool of 64 is `CCV_BARRIER_ENTRIES`). The cause is the first that fails, in that order. A never-fit grid is dropped here, before accepted, and holds no entry (WA-9 (1)).
3. If it fits, the staging entry moves to a free grid entry, which becomes ACCEPTED, and RAU sends `grid_evt` accepted with the tag. If it never fits, RAU sends `grid_evt` error with `grid_cause`, and the grid takes no entry (AR-468).
4. The all-ones tag is reserved and never accepted (TI-675). A tag equal to a live grid's is a launch error with cause 3 and takes no entry: RAU holds the live tags, and CRU tracks none (AR 469 (8)). A grid of 0 CTAs is accepted, then done, strictly in that order (AR 469 (3), AR 476). One ASID per core (WA-16 (1), AR 471, AR 475). A descriptor whose `asid` differs from the core's current one, `asid` on `ccv_cru_rau_cfg` (WA-18 (2)), is a launch error with cause 4 and takes no entry. The ASID changes only with the page-table base, a CRU CSR write that waits for all 8 grid entries to be free. CRU sends the ITLB and TLB invalidates while launch is closed, so RAU neither switches nor holds anything for it.

The channel has no ready. CRU sends a grid only when it knows an entry is free, by counting its accepted, done, error and killed events against `CCV_P_GRID_ENTRIES`. It sends the next grid only after the last one's accepted or error (TI-679; AR 469 (15)), so RAU may hold a grid in staging through a kill.

### Admission (whole CTA, in order; WA-2)

While no kill runs, RAU tries the admission head's next CTA. It is admitted only when all of these hold in the same cycle:

- **Contexts:** ceil(T / 32) FREE contexts.
- **CTA slot:** a FREE CTA slot.
- **SPM:** if granules > 0, the first fit of 9 candidate bases. The candidates are 0 and the `spm_limit` of each LIVE or RETIRING slot. A candidate fits if base + granules ≤ 1024 and the interval meets no LIVE or RETIRING interval: 9 × 8 comparisons (WA-4). A RETIRING interval is dirty until its zero is done.
- **Barriers:** if barrier\_count > 0, the first run of that many free entries in the 64-bit map.

On success RAU takes all four, stamps `ctaid` = the grid's `next_ctaid` and adds 1 to it. It sends `miu_cta` (the CTA's SPM interval in inclusive bytes, with the grid's launch block, `.const` range and `local_base`) and `syu_alloc` alloc (barrier run, warp mask and the last warp's lanes). Its warps go to QUEUED in `warp_in_cta` order, all with one `age`. When the grid's last CTA is admitted, the grid moves to DRAINING and the next ACCEPTED grid becomes the head. If any resource is short, the head waits, and nothing behind it is tried (no bypass; WA-2).

The SPM search tries the 9 candidate bases one per cycle, each against the 8 intervals in parallel (WA-4). The contexts, the CTA slot and the barrier run are checked in the same cycles. The CTA's messages go out the cycle after the search ends, so a CTA is admitted at most 10 cycles after the head's last needed resource frees. WI's RTL must meet the model's knob `CCV_RAU_ADMIT_LAT` (default 10). Admission is rare, about one CTA per several hundred cycles, so the search's latency does not limit throughput.

### Launch

When a tier-1 slot is free and the free-slot order (Policy) picks a QUEUED warp:

| Cycle | RAU sends | Seen there |
| --- | --- | --- |
| t | `ooe_alloc` launch: warp\_id (the context), tier1\_id, and the dispatch state `ctaid`, `warp_in_cta`, `barrier_count` and `cta_slot` | OOE at t + 2 |
| t + 1 | `fet_launch` (210 bits): warp\_id, tier1\_id, start\_pc (the grid's entry PC), code\_bounds (two inclusive 48-bit VPNs of 64 KiB pages, 96 bits; FET checks each instruction it issues against them, AR 473 (b)), asid, cta\_slot, live\_mask. The launch block, `.const` range and `local_base` go to MIU on `miu_cta`; `ctaid` and `warp_in_cta` ride `ooe_alloc`. | FET at t + 3 |

`live_mask` is all ones, except in a CTA's last warp, which has T − 32 × warp\_in\_cta lanes. The launch block is per grid (ISA v1.9:2650-2660). The CTA index travels as dispatch state and is read back by `srd 0`/`srd 1`. The frame size F is host state and never reaches RAU.

### Demotion

OOE raises the MLC and barrier triggers on `ccv_ooe_rau_status` (OA 585 (1), (2)). `stalled` with `mlc_miss_seen` is the MLC trigger, re-reported every 75 cycles while the head stays stalled. `stalled` without it is the barrier trigger, sent once per timer start. `stalled` = 0 is no trigger. OOE sends no fallback report. RAU registers the status at t, decides at t + 1 and sends `ooe_demote` at t + 1, which reaches OOE at t + 3. That is 2 × HOP + 1 = 5 cycles after OOE saw the trigger. The fallback trigger is RAU's own (Policy, the fallback trigger). RAU demotes the named warp only if all of these hold on registered state:

1. No kill runs, and the warp is ACTIVE.
2. Migrations in flight < 4 (RA-28). A demotion counts from its demote send, a restore from its restore-allocate (WA's reading of RA-28, stricter than counting from drained).
3. Free places > reserved places.
4. occmo3 (DA rev 139): unexited warps > `CCV_TIER1_WARPS`, or `memops_out` ≥ `CCV_P_RAU_MO_THRESH` (3). `memops_out` counts sends that get a completion, and RAU reads it only on an MLC trigger; on any other trigger it counts as 0 (OA 585 (4)).
5. On an MLC trigger or the fallback, the warp's `retired_since_restore` ≥ P (8). It saturates at launch and is 0 at a restore's allocate (OA 585 (16)), so P holds back only a restored warp. A barrier trigger is exempt (Residency guard).
6. The same status does not show the warp exiting. Exit wins a same-cycle race.

A declined demotion is dropped, never queued (AR 457). Each condition that declines it has its own coverage bin.

### Drained

`drained` for a DEMOTING warp comes back in one of two forms.

- **`refused`:** the warp retired its exit before the demote took hold (TI-25 as ruled: only an exit refuses; a kill overtakes the demote, and no `drained` comes). RAU drops the reservation, subtracts 1 from the migration count and sends `syu_alloc` restore to undo the demote op. The warp is ACTIVE until its `exited`, which may come before or after `refused` (WA-11 (6)); an `exited` seen while the warp is DEMOTING is held until then.
- **Normal:** at t + 1 RAU binds the lowest free place. In that cycle it sends the direction-0 commands on `rcu_mig`, `fet_mig` and `pca_mig`: tier1\_id, ctx and place. `pc_kept` is FET's to use; RAU keeps no PC (AR 406-408). The warp is PARKING until PCA reports done on `ccv_pca_rau_mig_done`. Then RAU sends `ooe_alloc` free, the tier-1 slot is free, and the warp is PARKED. Its ready bits were cleared at the demote send, so a ready that MIU or SYU sends during the drain counts.

### Restore

MIU's ready and SYU's ready for the warp's latest demotion each set one ready bit. MIU sends its ready only once the warp's discard is done (branch == tail; MA rev 330), so a restore never meets the demoted warp's old memops. A PARKED warp with both bits set competes for a free tier-1 slot in the free-slot order. The fallback's waiter is the exception: it takes the slot the fallback frees. RAU need not know why the warp was demoted (the stub's `isReady`).

| Cycle | RAU sends |
| --- | --- |
| t | `ooe_alloc` restore-allocate: warp\_id, tier1\_id, and the same dispatch state as at launch (`ctaid`, `warp_in_cta`, `barrier_count`, `cta_slot`), read from the warp's CTA slot. The migration count rises by 1. |
| t + 1 | the direction-1 commands on `rcu_mig`, `fet_mig` and `pca_mig`: tier1\_id, ctx, place |
| PCA done + 1 | `ooe_alloc` restore-activate, and `syu_alloc` restore. The place is freed, the migration count falls by 1 and `since_restore` goes to 0. |

Provisional restore (AR's rev 115, PF-41) is a knob, `CCV_RAU_READY=0`, and is off by default. When it is on, a PARKED warp that is not ready may be restored into a slot that would otherwise sit idle: one with no QUEUED warp and no ready PARKED warp to take it. The warp may be demoted again without waiting for P.

### Exit and retire

When status shows an ACTIVE warp exiting, RAU sends `ooe_alloc` free and frees the tier-1 slot and the context. An exit seen while the warp is DEMOTING waits for its `refused` and is then handled the same way. The unexited count and the CTA's `warps_left` each fall by 1. When `warps_left` reaches 0, the CTA retires:

- `syu_alloc` free for its barrier run; its barrier entries return to the map now.
- `ccv_rau_spm_zero` with `spm_base` and `spm_limit`, if the CTA had SPM. It goes once the slot's bit of `ccv_miu_rau_drain` reads drained, meaning no store of the slot is unwritten in DCU or SPM. The count holds each store until DCU or SPM answers its last write, so `.shared` stores, st.pred `.shared` and a `.shared` atomic's A3 are included (WA-19, MA-58). SPM answers a write pass only once every word it writes is in its bank, a partial-word RMW pass a cycle later than a whole-word one, and its passes issue in arrival order, so the zero cannot overtake it (MA-58, AR-478). RAU reads the bit only after the CTA's last exit, a kill's retire included (AR 475, MA-56). TI applied the channel with `CCV_LAT_DRAIN_SLACK` (TI-683). The slot is RETIRING until the `ccv_spm_rau_zero_done` that answers it, matched to the oldest zero outstanding. A CTA without SPM goes to FREE at its drain bit, and the grid's done waits for every CTA's.
- Its grid's `ctas_live` falls by 1. A DRAINING grid at 0 sends `grid_evt` done and frees its entry.

Zeroing runs in the background, while other CTAs run. A dirty interval is never offered to admission (WA-8), so no CTA reads another's data, and no new CTA waits for zeroing unless SPM is short.

### Kill

| Kind | Cause | Covers | Waits for acks |
| --- | --- | --- | --- |
| Fault | `fault_taken` on status (IS-2), or PCA's restore done with `ue` (WA-17 (2), AR 477) | every context | yes |
| Host | `kill_grid` on `ccv_cru_rau_cfg` | the contexts of that grid's CTAs | yes |
| Machine check | `kill_req` on `ccv_cru_rau_cfg` | every context | no (AR 389) |

1. At t + 1 RAU sends `kill_valid` to FET, DEC, OOE, RCU, MIU, SPM, SYU and PCA, and each ORs it into its registered wake. At t + 2 RAU sends the mask (32 contexts) and the next epoch (2 bits). It holds both until every ack it waits for is in (AR 473; Common tab), so a receiver whose gate was closed still sees the kill once its wake opens. RAU's own kill flops sit on its gated clock like the rest.
2. Each block raises its ack as a level carrying the epoch. RAU counts an ack only when its epoch matches the current one.
3. Until all eight are in, RAU starts no admission, launch, demotion or restore. It ignores every input about a killed context: drained, PCA done, exit and ready. A context the kill does not cover goes on, migrations included.
4. With the eighth ack, RAU frees each killed context, with its tier-1 slot and its bound or reserved place. It drops the killed contexts' migrations from the count. It sends no `ooe_alloc` free for them, since OOE has already dropped them. Each CTA they emptied retires as above, zero included. RCU's ack waits for every pairing credit (RA 184), so after it at most one `rau_rcu_mig` credit still reaches RAU: one already in a link stage, arriving within its link stages. RAU's credit counter takes that credit as usual.
5. A host kill frees the grid's entry with `grid_evt` killed, cause 0. A fault kill does the same, cause 1, for every live grid and the staging one: they are all lost with their contexts (AR 469 (3)). A fault's scope is its context (ISA §12.6). Every grid is that context's because v1 runs one context per core (one ASID, AR 475). A core that held two contexts at once would kill only the faulting context's grids (IS, WA-14).

A machine check sends `kill_valid`, then the all-ones mask with the next epoch, like any kill. It waits for the seven acks other than MIU's (AR 389), then latches dead: no intake, admission, launch, demotion or restore until `rst_n`, which is the warm reset (AR 474). A machine check during another kill preempts it with a fresh epoch (AR 469 (2)). A host or fault kill during another kill waits until the first's acks are in.

**Watchdogs.** A kill not fully acked within `kill_limit` cycles escalates to a machine check (AR 469 (18)). `kill_limit` is RAU's own 16-bit CSR, reset to `CCV_RAU_KILL_LIMIT` (WA-18 (3)). The acks run in parallel, so the limit is 2 × (the slowest receiver's kill-to-ack bound + 2 × `CCV_LAT_HOP`). The slowest is MIU's quiesce, `CCV_MIU_KILL_QUIESCE` (MA-57; 24,620 today): 40 committed stores of killed warps, 160 lines missing to one bank, then an atomic's pass. The other terms are OOE's `CCV_OOE_KILL_ACK_BOUND` (OA 587), PCA's `CCV_PCA_KILL_ACK_BOUND` (72) and RCU's `CCV_LAT_RCU_KILL_DRAIN`. The limit is 49,248 today, a deliberate worst case, since a false escalation costs a machine check. A require holds it below 2^16, and the CSR and RAU's counter widen if it grows past. On escalation RAU sets a sticky status bit naming the blocks still out, reports every live grid killed with cause 2, which CRU latches as MACHINE\_CHECK (WA-17 (4)), and rebroadcasts as above. Migrations have no RTL watchdog: a stuck one shows as a stuck kill once the host kills its grid. The model asserts that a demotion's done reaches RAU within `CCV_OOE_DRAIN_BOUND` (OA 587), plus 72 cycles and the cycles RCU waited on PCA's credit (RA 183 (7), idle-R on).

**Reset.** The warm reset is `rst_n` itself (AR 474). At `rst_n`, RAU marks the whole SPM dirty and sends one `spm_zero` over it before its first admission (AR 469 (6)). That is 1,024 rows: 1,024 cycles at a row a cycle, up to 8,192 at SPM's floor of one row in 8 (AR 470 (13)), inside CRU's launch hold (AR 469 (23)). `launch_enable` is 0 out of the cold reset. CRU sets it after init, and clearing it stops the admission of new CTAs only (AR 469 (9)). After a warm reset, RAU admits nothing until its reset zero is done, whatever `launch_enable` holds. `rst_n` clears the dead latch, and resets RAU's credit counters together with their far ends (RA 183 (15); WA-17 (5)). RAU's CSRs, `kill_limit` among them, keep their values across it on the CSR fabric's cold-only reset (Q-59).

## Policy and knobs

**Demotion: occmo3 (AR 467, DA rev 139).** On OOE's MLC trigger for a warp, RAU demotes it while unexited warps outnumber the tier-1 slots, or while that warp has `CCV_P_RAU_MO_THRESH` (3) memops outstanding (`memops_out`, saturating). On the barrier trigger it demotes the waiting warp whenever the other conditions of Flows, Demotion, hold. That is how a CTA wider than tier 1 reaches its barrier. DA rev 139's targets: 4-warp stream 4.09, w8 7.95, w16 14.46 and w32 14.51 B/cycle, at an S1 cost of 0.30-0.38%.

**Evict, not swap (DA, 2026-10-22; TI-21).** RAU demotes the warp its trigger names whether or not another warp waits for the slot.

**Residency guard.** On an MLC trigger or by the fallback, a restored warp is not demoted again until it has retired P = 8 instructions since its restore. This stops a warp from bouncing, and the MLC trigger, re-sent every 75 cycles, asks again. A barrier trigger is exempt: it is sent once per timer start, so a declined one never returns. A CTA wider than tier 1 whose resident warps wait at a barrier for parked ones could then deadlock (OA 585 (2), WA's response).

**The free-slot order (WA-3).** One age order over QUEUED launches and ready PARKED warps. Age is the CTA's admission sequence, and a parked warp keeps it. The model's knob keeps `launch` as its default, which PF-55's figures were measured with, until PF-56's sweep shows `age` within Daniel's bar (AR-468). Then the default moves to `age`, and this order is the RTL's.

**The fallback trigger** (WA-16 (3), AR 471) is RAU's own, for forward progress when no MLC or barrier trigger fires (IS's O-60). RAU keeps its ready QUEUED and PARKED warps in the order they became ready. It counts the cycles in which the first of them waits while every tier-1 slot is held, and the count restarts when that warp takes a slot. At `demotion_threshold` (`ccv_cru_rau_cfg`, a 16-bit CSR; WA-17 (3)), RAU demotes the ACTIVE warp resident longest whose residency guard is met, or waits for one. The slot that frees goes to that first waiter, ahead of the free-slot order. So once a ready warp is first, it waits at most `demotion_threshold` plus one demotion and one restore, whatever the order. The reset value is set from OI's run (WA's response to AR 471; proposed 2,048 cycles, since at 50 a CTA wider than tier 1 rotates every 50 cycles).

| Knob | Default | Values |
| --- | --- | --- |
| `CCV_RAU_DEMOTE` | `occmo3` | `occmo3`; `mlc` (the trigger under `CCV_RAU_RULE`); `fallback`; `at:<cycle>`; `off` |
| `CCV_RAU_RULE` | `occmo3` | `evict`: demote on every trigger |
| `CCV_RAU_MODE` | `evict` | `swap`: demote only when a launch or ready parked warp waits |
| `CCV_RAU_RESTORE` | `1` | `0` keeps what it parks |
| `CCV_RAU_READY` | `1` | `0`: provisional restore (PF-41) |
| `CCV_RAU_P` | `8` | instructions retired after a restore before another demotion |
| `CCV_RAU_MIG_MAX` | `CCV_TIER1_WARPS` (4) | migrations in flight (RA-28) |
| `CCV_RAU_CONCURRENT` | `1` | `0`: one demotion at a time (the environment's serial RAU) |
| `CCV_RAU_SLOT_ORDER` | `launch`, `age` after PF-56 | `launch`, `restore`, `age` |
| `CCV_RAU_PLACES` | `CCV_PCA_PLACES` (31) | fewer places, for the demote\_no\_place controls |
| `CCV_RAU_ADMIT_LAT` | `10` | admission latency WI's RTL must meet (new, WA-5) |

The knobs that exist today are on gate-scratch/TI-pf55. `CCV_RAU_ADMIT_LAT` comes with the model (WA-5). The RTL implements only each knob's default; any other value is a model experiment.

## Output arbitration

Each output channel carries at most one message a cycle, from its own flops. Where two flows want the same channel in the same cycle, this order decides. The loser holds its pending bit and goes the next cycle. No flow depends on winning, so a loss only costs latency.

| Channel | Senders | Order |
| --- | --- | --- |
| `ooe_alloc` | free, restore-activate, restore-allocate, launch | free > restore-activate > restore-allocate > launch. A free releases what the others wait for. An activate ends a migration. |
| `rcu_mig`, `fet_mig`, `pca_mig` | direction 0 (after drained), direction 1 (after restore-allocate) | Direction 0 first. A migration's three commands go out in the same cycle, so the three blocks see migrations in the same order. |
| `syu_alloc` | demote (with `ooe_demote`), free (retire), restore (activate, or undoing a refused demotion), alloc (admission) | demote > free > restore > alloc. A demote never waits, so it leaves in the cycle of its `ooe_demote` (WA-10 (1)); the others wait a cycle. |
| `ccv_rau_spm_zero` | retire, one pending bit per CTA slot | lowest slot first. A kill may retire several CTAs at once. |
| `ccv_rau_cru_grid_evt` | intake (accepted, error), done, one pending bit per grid entry and one for intake | done before intake, then the lowest entry first. CRU counts events and needs no order. |
| `ooe_demote`, `fet_launch`, `miu_cta` | one flow each | At most one decision, launch or admission a cycle, so there is nothing to arbitrate. `fet_launch` follows its `ooe_alloc` launch by exactly one cycle. When that launch loses `ooe_alloc`, its `fet_launch` slips with it. |
| kill | `kill_valid`, then mask and epoch | A kill wins every channel it uses. A message already in an output flop when the kill registers still goes out; each block orders it before the kill. |

## What the model checks and shows

**Refusals (the model fails the run).**

- Any input about a context in a state that cannot take it: `drained` for a warp that is not DEMOTING ("drained but never demoted"), PCA's done for a migration RAU did not start, or an exit for a warp that is not ACTIVE.
- A `ccv_spm_rau_zero_done` with no zero outstanding.
- Grid beats out of order, or a beat with no grid open.
- A broken invariant of Deadlock freedom.
- At the end of the run: a context still held, a grid not done, a place or barrier not returned ("exits and holds no slot").

An ack of a past epoch counts nothing and is not a failure.

**Coverage bins.** Each must be hit by some kernel at M0.

- Kept from the stub: `demote`, `demote_no_place`, `demote_spare`, `restored`, `refused`, `kill`, `kill_lane`, `rau_mig_cap`, `slot_launch_first`, `slot_restore_first`, `slot_age_restore`.
- New, admission and grids: `admit_wait_ctx`, `admit_wait_cta`, `admit_wait_spm`, `admit_wait_bar`, `admit_wait_dirty`, `launch_error_T`, `launch_error_spm`, `launch_error_bar`, `launch_error_tag`, `launch_error_asid`, `grid_zero_cta`, `grid_done`, and `drain_wait` (a retire that waited for the drain bit).
- New, demotion: `decline_occmo3`, `decline_P`, `decline_exit_race`, `barrier_exempt_P` (a barrier demotion of a warp that P would have held), `fallback_fire`, and `fallback_waiter_slot` (the first waiter took the slot the fallback freed).
- New, kills: `kill_host_partial`, `kill_mid_migration`, `kill_machine_check`, `kill_watchdog` (an escalation, cause 2), and `kill_stale_ack`.
- New, shape: `cta_wider_than_tier1`.

**Negative controls (`CCV_BREAK`, each must fail).**

- Kept from the stub: `demote-no-place`, `ignore-refused`, `demote-unwanted`, `rau-mig-over-cap`.
- `admit-per-warp`: admits a CTA warp by warp. The wide-CTA barrier kernel must deadlock and hit the cycle cap.
- `place-at-drained`: reserves at drained, not at demote. gtw32 must find no place.
- `no-P`: ignores P. The thrash check must fire.
- `admit-into-dirty`: offers a RETIRING interval. The SPM-reuse kernel must read stale data against ccv-sim's oracle.
- `ignore-epoch`: counts an ack of any epoch. The back-to-back kill kernel must relaunch early.
- `kill-free`: sends `ooe_alloc` free for a killed warp. OOE must refuse it.
- `fallback-to-order`: gives the slot the fallback frees by the free-slot order, not to the first waiter. Under `launch`, a run where QUEUED launches keep arriving ahead of a ready parked warp must break the starvation bound in Deadlock freedom.
- `P-on-barrier`: applies P to the barrier trigger. A CTA of more than four warps looping on `bar.sync`, with fewer than 8 instructions between barriers, must hit the cycle cap.
- `ignore-drain`: zeroes without waiting for the drain bit. WA-19's kernel, with MI's knob holding the store in the MQ, must read nonzero `.shared` against ccv-sim's oracle.
- `no-watchdog`: never escalates. A run in which one receiver never acks must hit the cycle cap instead of reporting the grids killed with cause 2.
- `spinwarp` under `CCV_RAU_DEMOTE=off` must hit the step limit. This is a knob control, not a `CCV_BREAK`.

**Kernels M0 needs** (docs/rau-impl.md names each one's owner. CP exports the ones it owns once that file names them, and TI's pin bump to compiler 6536de5 brings CP-88's tools):

- multi-CTA grids that fill SPM and barriers, past 8 CTAs, from `tools/ccv-grid.py` manifests (CP-88);
- a CTA wider than tier 1 with `bar.sync`;
- two grids in flight, with different T (`ccv-grid.py`);
- a host kill of one of two grids;
- a fault in warp 1 of a CTA, with its legal set from `ccv-sim -cta -all-faults` (CP-88);
- a cross-warp spin-wait: CP's `spinwarp` (CP-88). Its tier-1 warps spin on a flag that a parked warp sets, so only the fallback lets it finish. Its control runs with `CCV_RAU_DEMOTE=off` and must hit the step limit;
- a never-fit CTA for each cause. These are WI's controls; ccv-sim and the compiler refuse only over-limit launches and kernels (CP-88 (D));
- SPM reuse by a CTA that reads before it writes, including after a kill (MI-94) and with a `.shared` store still draining at the last exit (WA-19).

## Deadlock freedom

| Hazard | Rule that removes it |
| --- | --- |
| Part of a CTA resident, its warps at `bar.sync`, the rest unable to launch | Whole-CTA admission (WA-2). A CTA holds every context it needs before any warp launches. |
| A CTA wider than tier 1 at a barrier | The barrier trigger demotes waiting warps, and it is exempt from the P guard (OA 585). A restored warp that reaches the barrier before retiring 8 instructions is therefore still parked, so four such warps cannot hold tier 1. A CTA has at most 32 warps, so at most 28 are ever parked (`CCV_PARKED_WARPS`). `CCV_PCA_PLACES` = 31 leaves 3 more for places reserved in flight. |
| A drained warp with no place to go | A place is reserved when the demote is sent, never at drained. |
| The head grid never fits | The never-fit check rejects at intake any CTA that cannot fit an empty core. Every live CTA retires, so the head eventually fits. |
| A ready parked warp starved by launches | The fallback (O-60; WA-16 (3), AR 471). Once a ready warp is the first waiter, it waits at most `demotion_threshold` plus one demotion and one restore, because the slot the fallback frees goes to it, ahead of the free-slot order. That bound holds under either order. The `age` order, the default after PF-56, also ranks a parked warp by its CTA's admission age, which is older than any later launch. |
| A warp demoted again and again | P = 8 instructions retired after each restore, on an MLC trigger or the fallback. The barrier trigger is exempt, but it is sent once per timer start, so a warp is parked by it at most once for each barrier wait. |
| A migration waiting on another to finish | None does. The cap is a count, and each migration ends on its own PCA done. |
| Zeroing never ends | SPM owes a `zero_done` for every zero (WA-8). Admission waits on it only for SPM. |
| A lost or stale kill ack | Acks are levels carrying the epoch, so a late ack is not lost and a stale one is not counted. |

**Formal properties** for WI's SymbiYosys runs:

1. Free + reserved + bound places = `CCV_PCA_PLACES`. Free + held tier-1 slots = `CCV_TIER1_WARPS`.
2. Migrations in flight ≤ `CCV_RAU_MIG_MAX`, and equal to DEMOTING + PARKING + RESTORING contexts.
3. Each context is in exactly one state. Tier1\_id is unique among ACTIVE, DEMOTING, PARKING and RESTORING contexts, and so is pca\_place among PARKING, PARKED and RESTORING ones.
4. No restore-activate before its PCA done.
5. No admission, launch, demotion or restore from `kill_valid` until the eighth ack of the epoch, except after a machine check.
6. No admitted SPM interval overlaps a LIVE or RETIRING one.
7. The CTA slots a grid holds = its `ctas_live`. A FREE grid entry holds none.
8. Liveness, under fairness on the inputs: a QUEUED warp eventually goes ACTIVE, a ready PARKED warp eventually goes RESTORING, and an ACCEPTED grid eventually sends done.

## Open items

| # | Item | Owner |
| --- | --- | --- |
| 1 | Settled: the fallback trigger stays, in RAU (WA-16 (3), AR 471). Its reset value waits for OI's run. | OI, then WA |
| 2 | PCA running one migration at a time against RA-28's 4 in flight (Q8). Settled in the PCA tab. | WA |
| 3 | The free-slot order, `launch` against `age` (Q10): PF-56's sweep. Daniel decides past 0.2% of S1. | WA, Daniel |
| 4 | Settled: CRU counts events, and sends a grid only after the last one's accepted or error (TI-679; AR 469 (15)). | AR (closed) |
| 5 | Settled: a fault kill reports every live grid and the staging one killed, cause 1 (AR 469 (3)). | AR (closed) |
| 6 | Whether a barrier run may cross one of SYU's 16-entry groups. | AR, SYU's owner |
| 7 | `CCV_RAU_ADMIT_LAT` = 10 (9 SPM candidates, one per cycle, then the send) against the RTL's search. | WI |
| 8 | Done in compiler release afd83f6 (CP-86): ccv-sim -shared-bytes raises F-SHARED, the -cta fault record names the faulting warp, and .ccv\_kinfo gives shared bytes and barriers per kernel (CheckIR refuses register barrier ids). Left: TI's pin bump, and gen-oracle passing -shared-bytes from launch.txt. | CP |
| 9 | Settled: PCA's restore done carries ue = 1, and RAU starts the fault kill. `ccv_pca_cru_err` only feeds CRU's F-MACHINE record (WA-17 (2), AR 477). | AR (closed) |
| 10 | Settled: `ccv_miu_rau_drain`, a level per CTA slot, registered at MIU, with no credits. MIU counts each store from its arrival at MIU until DCU or SPM answers its last write (AR 475, MA-56, and MA-58 for SPM writes). SPM answers a write pass only once it is in its bank, a partial-word RMW pass a cycle later (AR-478). TI applied it with `CCV_LAT_DRAIN_SLACK` = 1 (TI-683). Left: TI's doc change for SPM writes on `ccv_miu_rau_drain` and `ccv_spm_miu_rsp`, and the SPM stub's RMW answer a cycle later (AR-478). | MA, then TI |
| 11 | `CCV_RAU_KILL_LIMIT` as a derive over the receivers' bounds (WA-18 (3)): applied by TI, 49,248 with MIU's term (MA-57), and `CCV_PCA_KILL_ACK_BOUND` 72 (TI-686). Left: OOE's term joins once OI's fixed terms land (OA 587). | OI, then TI |

## From the repository, as of Stage 3

Added 2026-09-27. Generated from `schema/interfaces.json`, the parameter packages, the S1 model and `docs/open-items.md`; the channel lists above were rechecked against the schema on 2026-11-04 (AR).

**Sidebands**

- **Kill:** drives the broadcast (`kill_valid`, `kill_warp_mask`, `kill_epoch`) to FET, DEC, OOE, RCU, MIU, SPM, SYU and PCA, and gathers their `kill_ack` levels with `kill_ack_epoch`, counting only those that carry the current epoch (RA-23).
- **CSR:** a credited request/response port from CRU; RAU is a target on the CSR star (AR 469 (19)). Its CSRs: the clock gate's override and thresholds (Q-47); `kill_limit` and the sticky kill-timeout status (AR 469 (18)); read-only debug windows into the context, grid and kill tables; and counters of demotions, declines by cause, admission waits by resource, migrations and restores. The full map comes with docs/rau-impl.md.
- **Wake:** 6 inbound channel wakes, ORed into its clock gate's registered wake; it drives the wake of each channel it sends on, at least `CCV_WAKE_LAT` = 4 cycles before valid.
- **Clock:** `core_clk` ungated, gated inside by its `ccv_clk_gate`; `clk_gated` out to the checker bank under `CCV_CHECK` only.

### Payloads it drives

Each width comes from its parameter; the tier says whether it is fixed (settled), a placeholder the session sets (provisional), or an encoding never decided (preliminary).

**`ccv_rau_fet_launch`** to FET, rate 1, 210 bits per slot. A warp becoming resident: where to start, what code it may touch, which address space, which CTA slot, and which lanes are live (`live_mask`; TI-27). `tier1_id` is the tier-1 slot RAU placed the warp in (A-65): FET fetches it in that slot's binding group on `ccv_fet_dec_instr` and indexes its checkpoints by it, as OOE does from `ccv_rau_ooe_alloc`.

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `tier1_id` | 2 | `CCV_W_TIER1_ID` (settled) |
| `start_pc` | 64 | `CCV_W_VA` (settled) |
| `code_bounds` | 96 | `CCV_W_VA` (settled), `CCV_L_PAGE_SHIFT` (preliminary) |
| `asid` | 8 | `CCV_W_ASID` (settled) |
| `cta_slot` | 3 | `CCV_P_W_CTA_SLOT` (provisional) |
| live\_mask | 32 | CCV\_W\_LANE\_MASK (settled) |

**`ccv_rau_ooe_alloc`** to OOE, rate 1, 54 bits per slot. What RAU tells OOE about a warp's residency (A-64, A-65). `alloc_op`: 0 free, 1 launch, 2 restore-allocate, 3 restore-activate. Launch: OOE maps the warp's 16 architectural GPRs and 4 predicates to the hardwired zero registers (`CCV_P_PHYS_ZERO`, `CCV_P_PRED_ZERO`), so no zeroing traffic is sent and the warp may issue at once. Restore-allocate, before the PCA transfer: OOE allocates 16 GPRs and 4 predicates from the slot's reservation, so it never waits, and sends `ccv_ooe_rcu_map` with direction 1. Restore-activate, after `ccv_pca_rau_mig_done`: only now may the warp rename and issue. A single activation message would deadlock, since PCA's rows need the map and the map would need the activation. Free: the warp's state is released. `tier1_id` is the tier-1 slot RAU placed the warp in; OOE keeps its warp-to-slot table from it, which indexes the ROB, `rob_tag`'s slot field, the per-slot reservations and the checkpoint-free bitmap, so `ccv_dec_ooe_uop` needs no slot field. Identity: `ctaid` and `warp_in_cta`, which OOE shadows so it can put srd's value in the immediate at issue (Q-38, A-25). `barrier_count` is the CTA's allocated barrier count, 0 to 16, which OOE holds per tier-1 slot to raise F-BARRIER at dispatch for an ID at or above it (O-59). `cta_slot` is the CTA slot RAU gave the warp's CTA, which OOE stamps onto its memops, barrier reports and fault records. RAU allocates no physical registers: OOE's global free lists do, from a reservation held per tier-1 slot whether occupied or not, so activation never waits and no credit is withheld (A-30, A-49). RAU's table is indexed by warp slot, which does not change while a warp parks, so identity stays out of the parked context by design.

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `tier1_id` | 2 | `CCV_W_TIER1_ID` (settled) |
| `alloc_op` | 2 | literal |
| `ctaid` | 32 | `CCV_W_CTAID` (settled) |
| `warp_in_cta` | 5 | `CCV_W_WARP_IN_CTA` (settled) |
| barrier\_count | 5 | CCV\_L\_W\_BAR\_COUNT (settled, ISA O-59) |
| cta\_slot | 3 | CCV\_P\_W\_CTA\_SLOT (provisional) |

**`ccv_rau_ooe_demote`** to OOE, rate 1, 6 bits per slot. The order to squash a warp to its retirement boundary and report where to resume.

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `squash_to_retirement` | 1 | literal |

**`ccv_rau_rcu_mig`** to RCU, rate 1, 6 bits per slot. Which warp and `direction` a migration moves. RCU pairs it with `ccv_ooe_rcu_map` (OOE's RAT: the warp's 16 physical GPR names and 4 physical predicate names, which replace the old `prf_base` + arch addressing) by `warp_id` and `direction`, and proceeds once both have arrived, in either order; at most one migration per warp is in flight (A-45).

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `direction` | 1 | literal |

**`ccv_rau_fet_mig`** to FET, rate 1, 8 bits per slot. The migration command to FET, the same command `ccv_rau_rcu_mig` gives RCU: which warp and which `direction`. On demotion FET sends the warp's divergence state (per-lane PCs, upper PC bits, fairness state, live mask) on `ccv_fet_pca_mig`. RAU sequences every part of a migration, so each part needs the command. `tier1_id` is the warp's tier-1 slot (A-65): on a restore, the slot RAU is placing it in, which FET needs before PCA's divergence state arrives; on a demotion, the slot being vacated.

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `tier1_id` | 2 | `CCV_W_TIER1_ID` (settled) |
| `direction` | 1 | literal |

ccv\_rau\_pca\_mig to PCA, rate 1, 11 bits per slot. The migration command to PCA, the third beside ccv\_rau\_rcu\_mig and ccv\_rau\_fet\_mig (TI-24 (1); Q-39 closed): which warp, which direction, and its parked place. RAU reserves pca\_place from a free list of CCV\_PCA\_PLACES = 31 when it sends the demote (AR 431) and names it both ways, so PCA stores by place and holds no table. Direction 1 starts PCA's restore transfer, and ccv\_pca\_rau\_mig\_done with direction 1 acks it once every row's credit is back (TI-13).

| Field | Bits | Width from |
| --- | --- | --- |
| warp\_id | 5 | CCV\_W\_WARP\_ID (settled) |
| direction | 1 | literal |
| pca\_place | 5 | CCV\_W\_PCA\_PLACE (settled) |

**`ccv_rau_miu_cta`** to MIU, rate 1, 277 bits per slot. Per-CTA scratchpad bounds, the launch block address, the grid's .const range (`const_base`, `const_limit`) and the context's `local_base`, so MIU can check F-SHARED and F-RO, service launch-block reads, and form O-69's and O-83's windows before the CTA's first memop (local\_base added by TI-47 (a); the schema sets the width).

| Field | Bits | Width from |
| --- | --- | --- |
| `cta_slot` | 3 | `CCV_P_W_CTA_SLOT` (provisional) |
| `spm_base` | 17 | `CCV_W_SPM_ADDR` (settled) |
| `spm_limit` | 17 | `CCV_W_SPM_ADDR` (settled) |
| `launch_block_addr` | 64 | `CCV_W_VA` (settled) |
| const\_base | 64 | CCV\_W\_VA (settled) |
| const\_limit | 64 | CCV\_W\_VA (settled) |
| local\_base | 48 | CCV\_W\_VA − 16 (settled) |

**`ccv_rau_syu_alloc`** to SYU, rate 1, 58 bits per slot. Barrier entries and residency at SYU (TI-40). `syu_alloc_op`: 0 free (the CTA's last warp gone: its entries and slot); 1 allocate (a CTA admitted whole: `barrier_base` and `barrier_count`, 0 to 16; `warp_mask` the CTA's warp contexts; `warp_id` its last warp and `last_lanes` that warp's live lanes less one, so SYU's live lanes start from the launch); 2 demote (`warp_id` leaves residency: SYU answers its waits on `ccv_syu_rau_ready`, at once if it has no waiting lanes); 3 restore (`warp_id` is resident again). Exits clear live lanes through OOE's exit reports on `ccv_ooe_syu_bar`, so there is no exit op.

| Field | Bits | Width from |
| --- | --- | --- |
| `cta_slot` | 3 | `CCV_P_W_CTA_SLOT` (provisional) |
| `barrier_base` | 6 | `CCV_W_BAR_ENTRY` (settled) |
| `barrier_count` | 5 | `CCV_L_W_BAR_COUNT` (settled, ISA O-59) |
| `syu_alloc_op` | 2 | literal |
| warp\_mask | 32 | CCV\_WARP\_CONTEXTS (settled) |
| warp\_id | 5 | CCV\_W\_WARP\_ID (settled) |
| last\_lanes | 5 | CCV\_W\_LANE\_IDX (settled) |

### Width and wires per channel

Wires count each slot's valid, credit and stall with its payload, times the rate, plus the channel instance's wake; the trace sideband is excluded.

| Channel | Dir | Peer | Rate | Bits per slot | Wires |
| --- | --- | --- | --- | --- | --- |
| `ccv_ooe_rau_status` | in | OOE | 1 | 17 | 21 |
| `ccv_ooe_rau_drained` | in | OOE | 1 | 71 | 75 |
| `ccv_pca_rau_mig_done` | in | PCA | 1 | 6 | 10 |
| `ccv_miu_rau_ready` | in | MIU | 1 | 5 | 9 |
| `ccv_syu_rau_ready` | in | SYU | 1 | 5 | 9 |
| `ccv_cru_rau_cfg` | in | CRU | 1 | 74 | 78 |
| `ccv_rau_fet_launch` | out | FET | 1 | 210 | 222 |
| `ccv_rau_ooe_alloc` | out | OOE | 1 | 54 | 58 |
| `ccv_rau_ooe_demote` | out | OOE | 1 | 6 | 10 |
| `ccv_rau_rcu_mig` | out | RCU | 1 | 6 | 10 |
| `ccv_rau_fet_mig` | out | FET | 1 | 8 | 12 |
| `ccv_rau_pca_mig` | out | PCA | 1 | 11 | 15 |
| `ccv_rau_miu_cta` | out | MIU | 1 | 277 | 281 |
| `ccv_rau_syu_alloc` | out | SYU | 1 | 58 | 62 |

### What the S1 model does today

Launches the one warp: the activation to OOE (with identity), the CTA slot to MIU, then the launch to FET (start PC, code bounds) a cycle later, so the registers exist before the first instruction can reach them. No admission, migration, demotion or kill policy yet. This is the C++ functional stub behind the same ports (`sim/skel/kernel.cpp`); its timing is a placeholder.

### Registered items touching this block

- **Q-39** (closed 2026-10-21, TI-24 (1)): `ccv_rau_pca_mig` is RAU's restore command to PCA
- **Q-42** (open): Full abutment: which top-level nets are not neighbour to neighbour?
- **Q-50** (open): The host launch path: what hands RAU a grid to launch?
- Settled: CCV\_W\_PCA\_PLACE = 5 (clog2(CCV\_PCA\_PLACES), CCV\_PCA\_PLACES = CCV\_PARKED\_WARPS + 3 = 31 since DA rev 139 (29 from AR 431)) names a parked place on ccv\_rau\_pca\_mig; CCV\_L\_W\_PCA\_BANK and bank\_select are gone (TI-24 (1)).
- Undecided encoding: `CCV_L_W_GRID_SEL` = 8 (preliminary, churn med): grid selector on the host's kill request; sized for 256 grid slots, and the real number is how many grids RAU tracks at once.
- **A-30** (closed 2026-10-02): no PRF window in RAU and no buddy/slab allocator anywhere. `prf_base` and `prf_size` left `ccv_rau_ooe_alloc` with `CCV_L_W_PRF_BASE` / `CCV_L_W_PRF_SIZE`; the pool's sizing is OOE's `CCV_P_REN_FLOOR` / `CCV_P_REN_CEIL` (and the predicate pair), derived from `CCV_P_PHYS_REGS` and checked by gen-params.
- Settled: `CCV_L_W_BAR_COUNT` = 5, from the ISA: a CTA's allocated barrier count, 0 to 16, unbiased (O-59).
