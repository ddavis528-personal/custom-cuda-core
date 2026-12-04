<!-- design-snapshot url=https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 tab=RAU rev=157 exported=2026-12-02 status=living -->
> **Snapshot: do not edit.** Exported from *CCV per-block architecture specs*, tab *RAU*, at revision 157 on 2026-12-02 ([live doc](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# RAU — resource allocation unit

Block A, ccv\_rau, one instance. **Owner: WA (RAU and PCA architect, DA tab revs 139-140), from rev 73.** AR stops editing this tab and sends any cross-block text as a row with WA in Needs. The implementation owner is WI, once Daniel starts it. RAU owns every allocatable resource of the core and the policy that moves warps between tier 1 and PCA. It sits beside the pipeline, never sees an instruction and allocates no physical register (A-30).

**Status: model depth (2026-12-02).** It takes in AR's *CCV RAU Architecture* doc (rev 19) and the answers to WA-1 to WA-28, which are in the WA tab of the register and its responses table. Round 2 (WA-20 to WA-26) is answered, AR 484 settled WA-28, and DA 141 settled WA-20 (7) to (9) and WA-24 (11) (AR 485). MA-60, MI-101 and RI-85 are folded, with RA 186 and RA 187. WA-27 carried its interface and parameter changes to TI, who applied them on branch ti-rau1 (b19167ca; TI-692). Round 1 of WI's questions, WI-2 to WI-17, is answered (WA tab rev 62) and folded; TI's asks from it wait (Open items 15). Round 2 of WI's questions, WI-20 to WI-25, is answered and folded, with TI-700 and WI's rev-19 row. So are WA's later rulings: AR 488 and MA-63 on provisional restore, TI-700 in layers, re:WI-26 (2) (first\_ctaid), re:WI-27, re:WI-28, re:PI-7 (3) with RA 197, RA 198 and RA 200, and re:PI-2 (B7) (WA tab revs 63-83). TI carries the params and the require (TI-703) and the grid's schema text (TI-707). Still open:

- IS-28 is closed: Daniel agreed all six as written (WA tab rev 58), and IS wrote them in ISA v1.9 §5.10 (compiler 8d23f02) as O-88 (A, `.shared` zero and barriers empty at a CTA's start), O-89 (B, the 128 B-rounded allocation F-SHARED checks), O-90 (C, the record's identity), O-91 (D, host kill), O-92 (E, lanes past the thread count), O-93 (F, no `.shared` maximum) and O-94 (G, done and killed are scope-2 releases, visible to the host with no writeback). Controls cite these numbers, no longer provisional; they reach the core at TI's next compiler pin.
- TI's WA-29, WA-30 and WA-31. WA-29 is `CCV_FET_MIG_WAIT_BOUND`, from AR 484's ruling on OA 591; OA confirmed that `CCV_OOE_DRAIN_BOUND` covers FET's direction-0 wait (OA 593). WA-30 makes `CCV_PCA_KILL_ACK_BOUND` 28 on ti-rau1, since RI-85 measured PCA's restore credit loop at 8 cycles, not 7, and RA 187 confirmed it; the kill limit stays 8,250 since TI-712 (432c4f69). WA-31 adds the fault-identity CSRs, 0x08 and 0x0C, to the block-window table.
- MI's owed items in MI-100: the drain counter's push, the orphan trace (16) and the cold-TLB kill kernel (21).
- TI's task 118 and TI-691 (15), which OA agreed and TI applies.

This tab writes each answered proposal as fact and cites what settled it, and it marks what still waits as pending. Where this tab and `schema/interfaces.json` or `params/ccv_params.json` disagree, they win. WI and PI base on ti-rau1's tip once TI lands it (TI-691 (2)). Everything below is what WI's model implements and what M0 holds it to. WI's handoff is `docs/rau-impl.md`.

## Scope and ports

**Owns:** warp slots, scratchpad regions and barrier entries; CTA launch; the warp-to-CTA-to-grid tables; kill mask generation and the kill epoch; the migration sequencer; demotion policy and the forward-progress guard; the identity values every warp's `srd` reads.

**Does not own:** anything in the datapath. RAU is beside the pipeline, not in it. It never sees an instruction, and it allocates no physical registers: those are OOE's rename pool (A-30, closed 2026-10-02).

| In | From |
| --- | --- |
| `ccv_ooe_rau_status` | OOE — fault\_taken, exited, stall, MLC miss seen, retired count |
| `ccv_ooe_rau_drained` (`ooe_drained` below) | OOE — architectural state ready, refused. Its `resume_pc` and `pc_kept` are check-only: RAU's RTL never reads them (WA-22 (9)), and they move to the trace sideband (TI-691 (15), agreed by OA; TI applies) |
| `ccv_pca_rau_mig_done` | PCA — a migration landed, either direction |
| `ccv_miu_rau_ready` | MIU — a miss-demoted warp's last abandoned load is answered: ready to restore |
| `ccv_syu_rau_ready` | SYU — a barrier-demoted warp's barrier answer: ready to restore |
| `ccv_cru_rau_cfg` | CRU — a full image of its CSRs, which RAU latches whole: the two thresholds, launch enable, `asid`, and `kill_req` with `kill_grid`. A host kill names a grid's tag, and all ones is a machine check (WA-27 (2)) |
| kill acks | eight blocks, plus epoch echo |

| Out | To |
| --- | --- |
| `ccv_rau_fet_launch` | FET — start PC, code bounds, ASID, CTA slot |
| `ccv_rau_ooe_alloc` | OOE — free, launch, restore-allocate or restore-activate; tier-1 slot; identity |
| `ccv_rau_ooe_demote` | OOE — squash to retirement |
| `ccv_rau_rcu_mig` | RCU — migration command, paired with OOE's register map |
| `ccv_rau_fet_mig` | FET — the divergence-state half of the same command |
| `ccv_rau_pca_mig` | PCA — the same command, with the parked place |
| `ccv_rau_miu_cta` | MIU — scratchpad bounds, launch block address, .const range, local\_base; no ASID |
| `ccv_rau_syu_alloc` | SYU — barrier entries and residency: allocate, free, demote, restore |
| kill broadcast | eight blocks |

**Applied by TI on ti-rau1 (b19167ca), not yet on main, and not yet in the tables above:**

- TI-675, TI-679, TI-683, TI-684, TI-686, TI-688 and TI-689;
- TI-692, which applies WA-27 (1) to (7) and (9) with MA-59's quiesce and AR 480's bounds.

ti-rau1 gates after check-kernel, and TI rings when it lands. WI and PI base on its tip (TI-691 (2)). WA-27 (8) and TI-691's stub, hook and knob items go with task 118.

Two channel docs still lag:

- `ccv_miu_rau_ready` lacks MA-55 (a), the demotion-only ready;
- `ccv_rau_miu_cta` lacks MA-55 (b) and (c).

TI rewrites both with task 118's batch (TI-691 (14)). The MIU tab's slice 7 (rev 294) already states them.

| Channel | Direction | Fields | Used in |
| --- | --- | --- | --- |
| `ccv_cru_rau_grid` | in, from CRU | `grid_beat_idx` 4, `grid_beat_last` 1, `grid_beat_data` 64. Credited at 4. A credit goes back per beat, never held mid-grid (WA-20 (4), AR 479). first\_ctaid is beat 1 \[63:32\], the grid's first `ctaid`, which v1 honours. The stride (log2) is beat 0 \[46:43\], reserved and zero in v1 (re:WI-26 (2), TI-707) | Flows, Grid intake |
| `ccv_rau_cru_grid_evt` | out, to CRU | `grid_evt` 2, `grid_tag` 8, `grid_cause` 3 | Grid intake, Exit and retire, Kill |
| `ccv_rau_spm_zero` | out, to SPM | `spm_base` 17, `spm_limit` 17: bytes, both ends included, as on `miu_cta` (WA-21 (d)). Credited at the default depth (AR 480 (8), WA-27 (7)). This withdraws AR 470 (14)'s "uncredited" | Exit and retire, Reset |
| `ccv_spm_rau_zero_done` | in, from SPM | `spm_base` 17 | Exit and retire |
| `ccv_miu_rau_drain` | in, from MIU | `drained_slots` 8, one bit per CTA slot: a level with no credits, held current by `CCV_LAT_DRAIN_SLACK` = 1. Its SPM-write text is TI-689's. The schema marks it a level (`"level": true`) with task 118 (TI-691 (7)) | Exit and retire, Kill |
| `memops_out` on `ccv_ooe_rau_status` | in, from OOE | 2 bits, saturating. OI drives it in da852afd and bf89187c, which land after TI's PF-55 push (OI-305) | Demotion (occmo3) |
| `asid` on `ccv_cru_rau_cfg` | in, from CRU | `CCV_W_ASID`, the core's current ASID | Grid intake (cause 4) |
| `ue` on `ccv_pca_rau_mig_done` | in, from PCA | 1 bit: a restore's uncorrectable error, which is a core-wide machine check (IS, O-86; WA-27 (1), TI-692). Parked PCs and RFs carry no ECC in v1 (PF-48) | Restore, Kill |
| The compiler pin | — | 6536de5 on ti-rau1 (TI-688): `.ccv_kinfo` v1, F-SHARED, `ccv-grid.py`, `spinwarp`. Compiler release 27d18c6 adds ccv-grid's `shared` and `barriers` lines and the M0 kernels (CP-90). TI owes that pin bump | Kernels M0 needs |

The params are:

- `CCV_RAU_KILL_LIMIT` = 2 × (the largest receiver's kill-to-ack bound + 2 × `CCV_LAT_HOP`) = 8,250 (TI-712, 432c4f69; 8,234 on ti-rau1, TI-692), the receivers now including RCU's `CCV_LAT_RCU_KILL_DRAIN`. Its largest term is MIU's `CCV_MIU_KILL_QUIESCE` = 2 × `CCV_P_TIMEOUT_MEM` + `CCV_MIU_DISCARD_BOUND` = 4,121 (MA-62, TI-712; 4,113 at MA-59).
- `CCV_PCA_KILL_ACK_BOUND` = 4 × `CCV_CREDIT_DEPTH` + 12 = 28, from RI-85's 8-cycle loop (RA 187, WA-30). ti-rau1 has 27 until TI applies WA-30 (WA-27 (6), RA 185 (8)).

The other receivers' bounds are in Kill, Watchdogs.

## Structures

Everything RAU decides from is in these tables, written only from its own receivers (the swap boundary). Widths follow the params on ti-rau1. The flop counts are the model's state, not a floorplan. Every table is flops, the grid payload included (WA-20 (c)), so RAU instantiates no SRAM macro. PCA's banks use `ccv_common_sram_1rw` or `ccv_common_sram_1r1w` from rtl/macro (TI-691 (13)).

| Structure | Entries | Fields (bits) | Notes |
| --- | --- | --- | --- |
| Context table | 32 (`CCV_WARP_CONTEXTS`) | state 3, tier1\_id 2, cta\_slot 3, warp\_in\_cta 5, pca\_place 5, ready\_miu 1, ready\_syu 1, restored 1 | 21 × 32 = 672 flops. A warp's CTA index, grid and lane mask are read from its CTA slot, never copied (WA's Q9). So is its age: warps order by their CTA's row of the CTA age matrix, then by `warp_in_cta` (WI-4 (15)). The residency guard reads `restored`, and reads `retired_since_restore` from the registered last status, which is the trigger's own (WI-6 (1)). OOE counts from the restore. `restored` keeps the guard from relying on the count saturating at launch (WA-22 (c)). |
| Tier-1 map | 4 (`CCV_TIER1_WARPS`) | valid 1, ctx 5, rank 2; the fallback's reservation, tier1\_id 2 and valid 1 | 35 flops. The inverse of tier1\_id, so a free slot is found by a priority encoder. `rank` orders the resident warps by their launch or restore-activate, oldest first, for the fallback's victim (WA-22 (a)). Ranks stay packed 0 to n − 1. A warp takes rank n at its launch or restore-activate and loses it when its slot frees, and every rank above it falls by one (WI-5 (6)). The fallback's reservation is a tier-1 index plus a valid flop, set at the fallback's demote send (WI-12 (3), (4)). |
| CTA table | 8 (`CCV_P_MAX_CTA`) | state 2, grid 3, ctaid 32, spm\_base 10, spm\_limit 11, bar\_base 6, bar\_count 5, warps 6, warps\_left 6, drain\_wait 2 | 83 × 8 = 664 flops. The four states are in States, A CTA slot. SPM is counted in 128 B granules, 1024 of them, so F-SHARED sits at the granule end, as the oracle has it (WA-20 (b)). `spm_limit` is exclusive, so it takes 11 bits. On `miu_cta` and `spm_zero` RAU sends bytes, both ends included: base 128 × `spm_base`, limit 128 × `spm_limit` − 1 (WA-10 (16), WA-21 (d)). A CTA with no SPM gets base 128 and limit 0, empty under MIU's rule that limit < base is empty, and sends no `spm_zero` (WA-24 (c)); base 0 and limit −1 would wrap in 17 bits (MA rev 330). `miu_cta` and `syu_alloc` alloc leave together, the cycle after the search, and the CTA's first `ooe_alloc` launch comes at least a cycle after them (WA-21 (b)). `drain_wait` counts `CCV_LAT_HOP` + `CCV_LAT_DRAIN_SLACK` cycles from the last exit, before the drain bit is read (WA-24 (7), MA). A RETIRING or ZEROING slot's SPM interval counts as taken until its zero is done. |
| CTA age matrix | 8 × 8 (`CCV_P_MAX_CTA` slots) | older 1, per pair of CTA slots | 64 flops. A slot's row is set at admission: the new CTA is younger than every LIVE CTA. Warps order by their CTA's age, then by `warp_in_cta` (WI-4 (15)). A parked warp's CTA slot stays LIVE, so it keeps its age. The matrix replaces a 6-bit per-context `age`, which misorders a CTA that outlives 64 later admissions (WI-4 (15), (16)). |
| Grid table | 8 (`CCV_P_GRID_ENTRIES` = `CCV_P_MAX_CTA`) | state 2, tag 8, T 11, barrier\_count 5, granules 11, cta\_count 32, next\_ctaid 32, ctas\_live 4, and the seven 64-bit beats (entry PC, code\_bounds ×2, launch\_block\_addr, const\_base, const\_limit, local\_base) | Control: 105 × 8 = 840 flops. Payload: 448 × 8 = 3,584 flops. It is not a register file, since 448 bits is past `ccv_common_rf_1r1w`'s 256-bit width (WA-20 (c)). So admission's reads and a launch's never conflict. A grid stages in its entry (Grid staging). The payload's write enable comes from RAU's registered beat valid and `grid_beat_idx`, never the port's valid (CG-5, RST-1; WI-14 (4)). The entry keeps no ASID: intake checks the descriptor's against cfg's (cause 4). `ctas_live` counts the grid's slots whose drain bit has not been seen. |
| Grid staging | 1 | entry pointer 3, beat count 4, and the staged grid's pending host-kill bit (in Kill state) | Stages a grid in place, with no copy of its beats (WI-14 (3)). Each `ccv_cru_rau_grid` beat goes straight into a free grid entry. The entry stays FREE while it stages, so the live-tag check cannot match it. A free entry is always there at beat 0: CRU's count falls at beat 0, and RAU frees an entry in the cycle it sends done or killed. A beat 0 that finds no free entry is a refusal. The tag is known from beat 0, so a kill can name the grid while it stages. RAU returns a credit per beat as it stages it (WA-20 (4), AR 479). A cfg that lands in the same cycle as a beat applies first (AR 479 (3)). On `grid_beat_last` the entry becomes ACCEPTED if the grid passes the intake checks. If it fails, the entry stays FREE and RAU sends a launch-error event. |
| Grid order | 8 | grid 3 each, count 4 | 28 flops. The accepted grids with CTAs left, in accept order. It is a collapsing queue with no valid bits (WI-14 (1)). Its head is the admission head, and in-order admission never looks past it (WA-2). A grid of 0 CTAs never joins it. A grid leaves it in the cycle a kill naming it registers, a host kill pending behind a running kill included. A fault kill or a machine check empties it. |
| Place map | 31 (`CCV_PCA_PLACES`) | free bitmap 31, reserved count 5 | A demotion reserves a place when the demote is sent. It binds the lowest free place at drained, which lowers the reserved count, so a reserved place stays in the free bitmap until it is bound. A restore frees its place at restore-activate. Invariants: free + bound = places, and reserved ≤ free, where places is 31 or `CCV_RAU_PLACES` (WI-23 (1); the tab's old "free + reserved + bound" was an error). Demotion's condition 3 (free > reserved) needs the free bitmap's population count. The RTL computes it or keeps it as a count, as Phase 2's depth decides (WI-14 (2)). |
| Barrier map | 64 (`CCV_BARRIER_ENTRIES`) | free bitmap 64 | A CTA takes a contiguous run of `barrier_count` entries, first fit, and returns it at retire. A run may cross SYU's 16-entry groups (WA-21 (e)). |
| Migration count | 1 | 3 | Migrations in flight, at most 4 (RA-28). |
| Unexited count | 1 | 6 | Admitted warps not yet exited, QUEUED ones included, for occmo3. |
| Last status | 1 | `memops_out` 2, plus the rest of `ccv_ooe_rau_status` | Registered as it arrives. The demotion decision reads only registered state. `memops_out` reads 0 until OI drives it (OI-305). |
| Zero FIFO | 8 | slot 3 each, plus a reset-zero pending flop | 25 flops. The outstanding `spm_zero`s, in send order. A `zero_done` must match the head's `spm_base` (WA-21 (d)). |
| Ready order | 32 | ctx 5 each, count 6 | 166 flops. The ready QUEUED and PARKED warps, in the order they became ready. Its head is the fallback's first waiter. Readies that land in one cycle enter lowest context first (WA-21 (26), AR 480). |
| Kill state | 1 | state 2, epoch 2, mask 32, ack 8, kind 2, watchdog 16, sticky 8, dead 1, pending host kills 9, pending fault 1 | 81 flops. Pending host kills are a bit per grid entry and one for the staged grid (WA-20 (f)). See Flows, Kill. |
| Fault identity | 1 | tag 8, ctaid 32, warp\_in\_cta 5, warp\_id 5, valid 1 | 51 flops, latched at the first fault kill's start, and only while valid is 0, so the first record is sticky (ISA §12.6). The host and CRU's fault record read it as RAU's CSRs 0x08 and 0x0C, so `grid_evt` does not widen. Settled by DA 141 (WA-20 (7), AR 485). A machine check latches nothing: a PCA `ue` is one, and its `warp_id` goes only to the host's privileged log (WA-27 (1)). |

Control state totals about 2.7 k flops, staging included, plus the grid payload's 3,584 (WI-4 (15), WI-6 (1), WI-14 (3)). Every output channel is driven from its own flops (RST-1, CG-5). The tables sit behind `_en` enables written from RAU's own state, so a quiet core clock-gates almost all of it. The kill acks and the drain bits are levels with no wake, so RAU's enable also holds while a kill or a drain wait is pending (WA-20 (6), AR 479). The Common tab states the rule for every level.

## States

### A warp context (8 states, 3 bits)

| From | To | Cause | What RAU does |
| --- | --- | --- | --- |
| FREE | QUEUED | its CTA is admitted. Every admitted warp starts QUEUED (WI-5 (1)). | waits in the free-slot order (WA-3), by its CTA's age, then `warp_in_cta` (WI-4 (15)) |
| QUEUED | ACTIVE | it wins a free slot | sends `ooe_alloc` launch, then `fet_launch` a cycle later; takes rank n at the launch (WI-5 (6)) |
| ACTIVE | DEMOTING | RAU's demotion decision | sends `ooe_demote` and, in the same cycle, `syu_alloc` demote (WA-10 (1)); clears both ready bits, and a ready landing in that cycle is cleared too (WA-21 (a)); reserves a place, adds 1 to the migration count |
| DEMOTING | ACTIVE | `ooe_drained` with `refused` | unreserves the place and subtracts 1 from the migration count. It sends no `syu_alloc` restore: the undo is dropped (WA-21 (3), AR 480), since only an exit refuses (TI-25 as ruled) and the warp's `exited` frees it (Exit and retire). |
| DEMOTING | DEMOTING\_EXITED | status shows its `exited` | holds the exit in the state's spare 8th encoding. The state acts as DEMOTING for every rule: the migration count, the reserved place, `trigger_stale` and formal property 2 (WI-7 (3)). |
| DEMOTING\_EXITED | FREE | `ooe_drained` with `refused` | unreserves the place, subtracts 1 from the migration count, and takes the exit's actions, as ACTIVE to FREE. A normal `ooe_drained` in this state is a refusal (WI-7 (3)). |
| DEMOTING | PARKING | `ooe_drained`, normal | binds the place and sends the direction-0 commands to RCU, FET and PCA. The tier-1 slot stays held until the `ooe_alloc` free that follows PCA's done. |
| PARKING | PARKED | `ccv_pca_rau_mig_done, direction 0`; the state changes at the `ooe_alloc` free's send (WI-7 (6)) | sends `ooe_alloc` free (OOE holds the slot drained until then; WA-11 (5)). At that send the tier-1 slot frees, the warp loses its rank, and the migration count falls by 1 (WI-7 (6)). The warp keeps its CTA's age. The ready bits were cleared at the demote send. |
| PARKED | RESTORING | it wins a free slot with both ready bits set | sends `ooe_alloc` restore-allocate and the direction-1 commands; adds 1 to the migration count |
| RESTORING | ACTIVE | `ccv_pca_rau_mig_done, direction 1`, without `ue` | sends `ooe_alloc` restore-activate and `syu_alloc` restore, which slip together (WI-8 (5)). The warp is ACTIVE from the activate's send. At that send `restored` sets, the place frees, the migration count falls by 1 and the warp takes rank n. `syu_alloc` restore goes at the activate (WA-21 (1), AR 480; AR 470 (9) had it at the restore-allocate). |
| ACTIVE | FREE | exit on status | sends `ooe_alloc` free. At that send the context goes FREE, the tier-1 slot frees, and the unexited count and the CTA's `warps_left` fall by 1. A CTA whose `warps_left` reaches 0 retires then (WI-9 (1)). |
| any but FREE | FREE | a kill that covers it, once every ack of the epoch is in | releases what it held, sends no free (Flows, Kill) |

A QUEUED warp is a launch that has its CTA's resources but no slot; it never holds a place. The stub has no QUEUED state, because it launches a CTA warp by warp. Here the CTA is admitted whole and its warps queue (WA-2).

### A CTA slot (4 states, 2 bits)

FREE → LIVE at admission, when the whole CTA fits: a context for each warp, an SPM interval, a barrier run and a grid entry with CTAs left. Each context comes back at its own warp's exit (Exit and retire), not at retire. LIVE → RETIRING at its last warp's exit, or at a kill that covers it. RAU sends `syu_alloc` free, and the barrier run returns to the map at that send (WI-9 (4)). In RETIRING the slot waits for its drain bit. RAU reads the bit first at the last exit + `CCV_LAT_HOP` + `CCV_LAT_DRAIN_SLACK`, latches drained the first cycle it sees the bit set, and never reads it again (WA-24 (7), MA). Under a machine check it reads no drain bit (Kill). At the drain bit its grid's `ctas_live` falls by 1 (WA-20 (a)). The slot then goes to ZEROING with its zero-pending bit set, or straight to FREE for an empty region (WA-24 (c)). The zero FIFO takes the slot when its `spm_zero` is sent (WI-9 (5)). ZEROING → FREE on the `ccv_spm_rau_zero_done` that matches the head of the zero FIFO: SPM answers zeros in order (WA-10 (17), WA-21 (d)). The SPM interval comes back only at FREE.

### A grid entry (4 states, 2 bits)

| From | To | Cause | Event to CRU |
| --- | --- | --- | --- |
| FREE | ACCEPTED | staging passes the intake checks, with one CTA or more | accepted |
| FREE | DRAINING | staging passes with 0 CTAs. It never joins the grid order. | accepted, then done |
| ACCEPTED | LAUNCHING | it becomes the grid order's head, and the state is written in that cycle. It is stored for the debug window; the search keys on the order's head, not on it (WI-3 (11)). | none |
| LAUNCHING | DRAINING | its last CTA is admitted | none |
| DRAINING | FREE | every slot it held is drained (`ctas_live` = 0) | done (WA-20 (a)) |
| any | FREE | a host kill by its tag, or a fault kill: once the kill's acks are in and every slot the grid held is drained (WA-20 (a)). A machine check: once its seven acks are in, with no drain bit waited on (WA-20 (1); MA 344, AR 484). | killed, with its cause |

The entry frees in the cycle its done or killed is sent, and neither goes before the grid's accepted has been sent. An entry may be reused while slots it held are ZEROING: nothing reads a drained slot's grid field, and the model asserts it (WI-9 (6)). A staging grid that can never fit leaves its entry FREE: RAU sends a launch-error event with the cause and drops it (AR-468). A staged grid that a kill names, or one staged during a fault or machine-check kill, leaves its entry FREE too (WI-14 (3)). It ends as killed with that kill's cause at its last beat, with no accepted (WA-20 (4), AR 479).

`grid_evt` is 2 bits: accepted, done, error, and 3 killed (AR 469 (3)). `grid_cause` is 3 bits (WA-18 (1)).

- On an error, in priority order (WA-20 (e)): 0 T (zero, or over the limit), 1 SPM, 2 barriers, 3 a live tag (AR 469 (8)), 4 an ASID that is not the core's current one (AR 475).
- On killed: 0 host, 1 fault, 2 a machine check (WA-17 (4), AR 477). Cause 2 covers every origin: CRU's `kill_req`, RAU's watchdog or PCA's `ue`. The sticky kill status tells which (WA-20 (1), AR 479; WA-27 (1)). The schema's text, which names 2 for the watchdog only, and the RAU stub, which sends 0 for CRU's machine check, lag this; TI fixes both and has the CRU stub check a killed grid's cause (WI's re:TI-712, WA rev 86).

## Flows

Cycle t is the cycle RAU registers the input that starts a flow. `CCV_LAT_HOP` = 2 is the link between RAU and any block, so a message RAU sends at t is seen there at t + 2. That counts from RAU's valid flop high to the receiver holding the payload, as `CCV_LAT_HOP` defines it: the valid lands at t + 1 and the payload at t + 2 (WI-2 (1), (2)). The RTL builds each crossing from `CCV_LAT_HOP` + link\_n + bnd\_rx, never a literal.

Inputs that land in one cycle update state in a fixed order, WI's (WI-2 (4)). A cfg applies before a grid beat, and `ooe_drained` before status. A `fault_taken` beside a machine check in one cycle, from a PCA done with `ue`, CRU's all-ones kill or the watchdog's escalation, is dropped with no record: the machine check wins, and it latches no fault identity (re:WI-25 (4)).

### Grid intake

1. CRU sends a grid as nine beats on `ccv_cru_rau_grid` (`grid_beat_idx` 0-8, `grid_beat_last` on beat 8) straight into a free grid entry (TI-675; WI-14 (3)):
   - beat 0 holds tag, asid, T, barrier\_count and granules, and the stride (log2) at \[46:43\];
   - beat 1 holds the CTA count at \[31:0\], and first\_ctaid at \[63:32\];
   - beats 2-8 hold the seven 64-bit fields.

   v1 honours first\_ctaid (re:WI-26 (2)). At intake RAU's `next_ctaid` counter loads beat 1 \[63:32\], not 0. The grid's CTAs are first\_ctaid to first\_ctaid + count − 1. The stride stays reserved: the model asserts it zero, and the RTL ignores it. Neither is a cause. A first\_ctaid + count past 2^32 is CRU's contract breach, which RAU asserts; it is not a cause either. This replaces WA-20 (13)'s and WA-27's "first\_ctaid zero", and TI applied the schema text (TI-707). RAU returns a credit per beat as it stages it and never holds one mid-grid. CRU sends all nine beats of a grid it has started (WA-20 (4), AR 479). RAU accepts a gap between beats: staging writes by `grid_beat_idx` and holds no credit, so a gap costs nothing, and only order and completeness are assumed (re:WI-24 (5)). A beat out of order is a refusal in the model and an assertion only in the RTL, with no recovery logic (WI-3 (1)). A cfg that lands in the same cycle as a beat applies before the beat (AR 479 (3)).
2. On the last beat RAU runs the intake checks in one priority (WA-20 (e)): cause 0, T = 0 or ceil(T / 32) > `CCV_WARP_CONTEXTS`; 1, granules > 1024; 2, barrier\_count > 16 (per CTA; the pool of 64 is `CCV_BARRIER_ENTRIES`); 3, a tag equal to a live grid's; 4, an `asid` that is not cfg's. The cause is the first that fails. A grid that fails is dropped here, before accepted, and leaves its entry FREE (WA-9 (1)). RAU decides in one cycle: the entry and the event are written the cycle after beat 8's payload is held. Only causes 3 and 4 are read as of beat 8's cycle (WI-3 (2)).
3. If it passes, the entry it staged in becomes ACCEPTED, and RAU sends `grid_evt` accepted with the tag. If it fails, RAU sends `grid_evt` error with `grid_cause`, and the grid takes no entry (AR-468).
4. The all-ones tag is reserved: CRU never sends one, and the model refuses it (TI-675, WA-20 (e)). RAU holds the live tags, and CRU tracks none (AR 469 (8)). A grid of 0 CTAs is accepted, then done, strictly in that order (AR 469 (3), AR 476): it goes straight to DRAINING, never joins the grid order, and its done pends only once its accepted is sent. One ASID per core (WA-16 (1), AR 471, AR 475): the descriptor's `asid` is checked against `asid` on `ccv_cru_rau_cfg` (WA-18 (2)). The ASID changes only with the page-table base, a CRU CSR write that waits for all 8 grid entries to be free. RAU asserts that cfg's `asid` changes only while all 8 entries are FREE and nothing stages (re:WI-24 (5), AR 484 (9)). CRU sends the ITLB and TLB invalidates while launch is closed, so RAU neither switches nor holds anything for it.
5. A kill during intake (WA-20 (4), AR 479): a staged grid that a host kill names, or any grid staged during a fault or machine-check kill, ends as killed with that kill's cause at its last beat, with no accepted. A staged grid that a host kill does not name goes on after the kill. A host kill naming a tag that is neither live nor staging is ignored: no kill runs, no event goes, and RAU bins it `kill_host_stale` (WI-3 (8)). CRU never host-kills a tag whose beat 0 it has not sent (AR 479 (4)). RAU cannot tell such a kill from a stale one, so it only bins it (WI-3 (9)). `launch_enable` = 0 stops admission only: intake and accepted go on, and RAU still issues its reset zero (WA-20 (18), AR 479).

The channel has no ready. CRU sends a grid only when it knows an entry is free, by counting its events against `CCV_P_GRID_ENTRIES`. The count falls when CRU sends beat 0 and rises on done, killed or error. Accepted moves nothing, so a staged grid that is killed leaves it balanced (WA-20 (5), AR 479). CRU sends the next grid only after the last one's accepted or error (TI-679; AR 469 (15)), or after its killed if a kill took it in staging. So RAU may hold a grid in staging through a kill. A `links.json` require of lat(cfg) = lat(grid), with a mutation the gate must fail, keeps a kill from overtaking a grid sent before it, and a grid from overtaking a cfg sent before it (WA-20 (4), WA-27 (4)). CRU's count at 8 is also the core's idle test: RAU exports no idle level (WA-24 (9), AR 484).

### Admission (whole CTA, in order; WA-2)

While no kill runs, `launch_enable` is 1, the reset zero is done and no failed search waits for a resource-free event, RAU searches for the admission head's next CTA. The search starts the first cycle a head is registered (WI-4 (1)). A grid of 0 CTAs never joins the grid order. The CTA is admitted only when all of these hold in the search's last cycle, cycle 9:

- **Contexts:** ceil(T / 32) FREE contexts. The CTA takes the lowest free ones, in `warp_in_cta` order (WA-25 (a)). They are picked as registered at a fixed search cycle k and confirmed free in cycle 9 (WI-4 (13)). k = 1, WI's pick. It is the param `CCV_P_RAU_FIND_CYCLE`, provisional, so the model and the RTL's module parameter read one value. Only a WA row moves it, at Phase 2 if the finders' depth needs it, and a change moves the model and the RTL in one commit (re:WI-20 (5), TI-703). So timing sets a warp's context, and with it `%lanectx`. The oracle checks only §5.3's two properties: unique among live lanes, and constant for the warp's lifetime. RAU reuses a context without waiting for its last warp's private stores (IS re WA-25 (6)).
- **CTA slot:** the lowest FREE CTA slot as registered in cycle 9 (WI-4 (14)).
- **SPM:** if granules > 0, the first fit among 9 candidate bases, in a fixed order: 0, then the `spm_limit` of slots 0 to 7, skipping FREE slots and empty regions. A candidate fits if base + granules ≤ 1024 and the interval meets no LIVE, RETIRING or ZEROING interval: 9 × 8 interval tests (WA-4). An interval is dirty until its zero is done. Each interval test is two 11-bit compares, so a cycle takes 16 compares, plus an adder for base + granules, the ≤ 1024 bound and a 9:1 base mux (WI-16 (2)).
- **Barriers:** if barrier\_count > 0, the first run of that many free entries in the 64-bit map, as registered at the same search cycle k, confirmed free in cycle 9 (WI-4 (7)).

On success RAU takes all four, stamps `ctaid` = the grid's `next_ctaid` and adds 1 to it. The cycle after the search it sends `miu_cta` (the CTA's SPM interval in inclusive bytes, with the grid's launch block, `.const` range and `local_base`) and `syu_alloc` alloc (barrier run, warp mask and the last warp's lanes) together (WA-21 (b)). If either waits for a credit or loses `syu_alloc`'s arbitration, both slip (bin `syu_alloc_delayed`). The CTA's warps go to QUEUED in `warp_in_cta` order, all with their CTA's age, and join the ready order. When the grid's last CTA is admitted, the grid moves to DRAINING and leaves the grid order, whose next grid becomes the head. If any resource is short, the head waits, and nothing behind it is tried (no bypass; WA-2).

The search takes a fixed 9 cycles for every CTA, one without SPM included, pass or fail, with no early exit (WI-4 (6)). The length is the param `CCV_P_RAU_SEARCH_LEN` = 9 (TI-703). It checks one candidate a cycle against the 8 intervals as they stand in that cycle, so a fit it finds stays a fit (WA-4). The contexts, the CTA slot and the barrier run are checked again in the last cycle, and the CTA's messages go out the cycle after. So `CCV_RAU_ADMIT_LAT`, the knob WI's RTL must meet, is 10 cycles from the search's start to the send. CTA k + 1's search may start in CTA k's send cycle. Its success waits while CTA k's `miu_cta` and `syu_alloc` alloc pend (WI-4 (2)). A search that fails starts again only after a resource-free event, counting one during the failed search. The events are a context freed, a CTA slot going FREE, a barrier run returned, a kill ending, `launch_enable` rising and the reset zero done. Each sets one shared flop, which a search's start clears; set wins over clear (WI-4 (8)). A search may start the cycle after a kill ends, the first cycle registered state shows it over (re TI-700). A kill aborts a search, one registered in cycle 9 included (WI-4 (10); bin `admit_abort_kill`). `launch_enable` falling aborts it too (WI-4 (11); bin `admit_abort_enable`). Admission is rare, about one CTA per several hundred cycles, so the search's latency does not limit throughput. Two PF rows bound the turnover (AR 479 (14)). The model asserts each only where its preconditions hold, and logs each one's maximum as a stat. The RTL inherits both through cycle-exact lock-step, so they need no SVA (WI-22 (18)):

- PF-57: a grid's beat 0 to its first `fet_launch` within 40 cycles, when the grid is the order's head at its beat 0 with its resources free, `launch_enable` is high, no kill runs and the reset zero is done;
- PF-58: a retire to the next admission within 64 cycles, zeroing excluded, when the retire's freed resources make the head fit and no kill runs. A bounded-response proof of PF-58 is optional under Formal properties.

### Launch

When a tier-1 slot is free, the free-slot order (Policy) gives it to the best warp that can send this cycle: skip, never block (re:WI-25 (1)). The order skips a QUEUED warp whose CTA's `miu_cta` and `syu_alloc` alloc have not left (WA-21 (b)), a ready PARKED warp held by the migration cap (WI-2 (5)) or by a pending direction-0 send (WI-7 (1)), and a candidate whose own channel lacks a credit (`fet_launch` for a launch). The `ooe_alloc` credit is common to every candidate, so its lack holds them all. Blocking would hold a slot idle for up to a migration's length behind a capped restore, for no gain. The order has one key, the CTA's age, then `warp_in_cta`. `CCV_RAU_SLOT_ORDER` sets only the class priority: `launch` takes QUEUED warps first, then ready PARKED ones; `restore` takes ready PARKED first, then QUEUED; `age` merges both classes on the key. The fallback's reserved slot goes first under all three and only to its waiter, so the fallback's bound is unchanged (WI-5 (3), (5)). The priority encoder skips the reserved slot for every other warp (WI-5 (3)). The first launch comes at least a cycle after the CTA's `miu_cta` (WA-21 (b)). A require, `CCV_LAT_FET_SLOT_SLACK` ≥ 0, keeps a launch into a slot that an exit freed behind FET's own release of it. It times `ooe_rau_status` plus `rau_fet_launch` against the later of `ooe_fet_ckpt_free` and the decode-queue credit (WA-21 (16), AR 480; TI's). It is not in params yet, and WA has asked TI for it, re TI-698 (a) (WI-5 (4)). Once the `ooe_alloc` launch has left, its `fet_launch` goes at t + 1, even if a kill registers in between (WA-21 (c)):

| Cycle | RAU sends | Seen there |
| --- | --- | --- |
| t | `ooe_alloc` launch: warp\_id (the context), tier1\_id, and the dispatch state `ctaid`, `warp_in_cta`, `barrier_count` and `cta_slot` | OOE at t + 2 |
| t + 1 | `fet_launch` (210 bits): warp\_id, tier1\_id, start\_pc (the grid's entry PC), code\_bounds (two inclusive 48-bit VPNs of 64 KiB pages, 96 bits; FET checks each instruction it issues against them, AR 473 (b)), asid, cta\_slot, live\_mask. The launch block, `.const` range and `local_base` go to MIU on `miu_cta`; `ctaid` and `warp_in_cta` ride `ooe_alloc`. | FET at t + 3 |

`live_mask` is all ones, except in a CTA's last warp, which has T − 32 × warp\_in\_cta lanes. The launch block is per grid (ISA v1.9:2650-2660). `local_base` is beat 8 \[47:0\], the same for every CTA of the grid; MIU forms the per-context part itself (WI-5 (8)). The CTA index travels as dispatch state and is read back by `srd 0`/`srd 1`. The frame size F is host state and never reaches RAU.

### Demotion

OOE raises the MLC and barrier triggers on `ccv_ooe_rau_status` (OA 585 (1), (2)). RAU decodes a status `fault_taken` > `exited` > trigger (WA-22 (6), OA 589). A fault for a PARKING, PARKED or RESTORING warp is a refusal (WI-6 (2)). A trigger needs `stalled` = 1. With `mlc_miss_seen` it is the MLC trigger, re-sent every `CCV_DEMOTION_THRESHOLD_MLC` (75) cycles from the last report while the head stays stalled (OI-305). Without it, it is the barrier trigger. OOE re-sends that every `CCV_DEMOTION_THRESHOLD_BARRIER` cycles while the wait holds and the ROB is empty, so RAU keeps no pending bit (WA-22 (3), OA 589 (3)). OOE's own fallback report is off by default (OA 589 (18)), and M0 runs with it off. So RAU reads `stalled` with `mlc_miss_seen` 0 as the barrier trigger, and the status carries no trigger-kind bit (re:WI-27 (2), OA 605). OOE checks that `stalled` without `mlc_miss_seen` comes only from a barrier (OI-305). The fallback trigger is RAU's own (Policy). When an OOE trigger and the fallback meet in one cycle, the OOE trigger goes first and the fallback retries (WI-6 (3)). RAU takes every OOE message the cycle it lands, with no stall, and in one cycle it takes `ooe_drained` before status (WA-22 (b)). It registers the status at t, decides at t + 1 and sends `ooe_demote` at t + 1, which reaches OOE at t + 3. With up to 4 cycles of OOE's own arbitration, that is at most 9 cycles after OOE saw the trigger. A trigger for a warp that is not ACTIVE is dropped and binned `trigger_stale` (WA-22 (d)). RAU demotes the named warp only if all of these hold on registered state:

1. No kill runs, and the warp is ACTIVE. A trigger that lands during any kill is declined here and binned `decline_kill` (WI-6 (7)).
2. Migrations in flight < `CCV_RAU_MIG_MAX` (4; RA-28). A demotion counts from its demote send, a restore from its restore-allocate (WA's reading of RA-28, stricter than counting from drained). On the cap a demotion goes before a restore-allocate: a declined demotion is dropped, while a restore retries (WI-2 (5)). PCA refuses more than `CCV_RAU_MIG_MAX` migrations outstanding, demotions included, as part of its contract with RAU; RAU's count already covers it (re:PI-2 (B7)).
3. Free places > reserved places.
4. occmo3 (DA rev 139), on the MLC trigger only; no other trigger checks it (WI-6 (9)): unexited warps > `CCV_TIER1_WARPS`, or `memops_out` ≥ `CCV_P_RAU_MO_THRESH` (3). `memops_out` counts sends that get a completion (OA 585 (4)). It reads 0 until OI drives it (OI-305).
5. On an MLC trigger, if the warp is `restored`, its `retired_since_restore` ≥ P (8) (WA-22 (a), (c)). RAU reads the count from the registered last status, which is the trigger's own, and keeps no copy per context (WI-6 (1)). OOE saturates the count at launch and zeroes it at a restore's allocate (OI-305), so P holds back only a restored warp. The barrier trigger and the fallback are exempt (Residency guard).
6. A free credit on `ooe_demote` and on each of `syu_alloc`, `rcu_mig`, `fet_mig` and `pca_mig`, binned `decline_cmd_credit` (WI-6 (5)). The test on the three migration channels reserves nothing. It is a backstop, so `CCV_RAU_MIG_MAX` may exceed `CCV_CREDIT_DEPTH` (WA-21 (f)). `rcu_mig` stays in the test. While the count holds and the depths stay equal, it never declines there, and the model asserts that this condition never declines on `rcu_mig`'s credit alone. So `decline_cmd_credit` is reached through `ooe_demote`, `syu_alloc`, `fet_mig` or `pca_mig` (WI rev 19 (b), RA 190 (a)).

A declined demotion is dropped, never queued (AR 457). Each condition that declines it has its own coverage bin. The exit race needs no condition: no status carries both a trigger and `exited`, and a refused `ooe_drained` covers the real race. Take a load held on the warp's own pre-park store. If that store's line has an MLC miss outstanding, MIU reports the load's no-hit hint as an MLC miss, so the P-exempt barrier trigger cannot park the warp again into the same hold. Otherwise the loss is bounded, and MI bins it `demote_on_store_hold` (WA-24 (10), MA).

### Drained

`ooe_drained` for a DEMOTING warp comes back in one of two forms. The name is the per-warp message's, and "drain level" means only MIU's per-slot level (WA-24 (d)). Its `resume_pc` and `pc_kept` are check-only: the model checks them, and RAU's RTL never reads them (WA-22 (9)). They move to the trace sideband (TI-691 (15)). `arch_state_ready` is check-only too: the model asserts it equals `!refused`, and WA asks TI to move it to the trace sideband with them (WI-7 (4)).

- **`refused`:** the warp retired its exit before the demote took hold. TI-25 as ruled: only an exit refuses, and a kill overtakes the demote, so no `ooe_drained` comes. RAU drops the reservation and subtracts 1 from the migration count. It sends no undo to SYU (WA-21 (3), AR 480). The warp is ACTIVE until its `exited`, which may come before or after `refused` (WA-11 (6)). An `exited` seen while the warp is DEMOTING moves it to DEMOTING\_EXITED, and its `refused` then frees it (WI-7 (3)). A refused `ooe_drained` and the warp's `exited` may land in the same cycle, and RAU then frees the warp (WA-22 (6), OA 589).
- **Normal:** at t + 1 RAU binds the lowest free place. In that cycle it sends the direction-0 commands: `rcu_mig` with warp\_id and direction, `fet_mig` with warp\_id, tier1\_id and direction, and `pca_mig` with warp\_id, direction and pca\_place (WI-17 (2)). A direction-0 send that meets a forced direction-1 send slips one cycle and keeps its bound place. No restore-allocate is sent while a direction-0 send pends, so it slips at most once (WI-7 (1), WI-2 (6)). `pc_kept` is FET's to use; RAU keeps no PC (AR 406-408). The warp is PARKING until PCA reports done on `ccv_pca_rau_mig_done`. Then RAU sends `ooe_alloc` free. At that send the tier-1 slot frees, the migration count falls by 1 and the warp is PARKED (WI-7 (6)). Its ready bits were cleared at the demote send, so a ready that MIU or SYU sends during the drain counts. OOE holds its idle-R rule from its map send until that free, credit waits included (OA 590). FET's wait for a demoting warp's held uop is bounded by `CCV_FET_MIG_WAIT_BOUND` = `CCV_OOE_DRAIN_BOUND` + 2 × `CCV_LAT_HOP`, a TI param (AR 484, which rules OA 591's option (d): the held uop goes to OOE as now). The done reaches RAU in the cycle RAU registers it, and the demotion-done bound counts from the demote send (WI-7 (7)).
- A normal `ooe_drained` that lands in the same cycle as that warp's `fault_taken` is suppressed, though drained is taken before status: the fault kill covers the warp (WI-6 (2); WA-22 (6), (7), OA 589).

### Restore

MIU's ready and SYU's ready for the warp's latest demotion each set one ready bit. A ready for a warp that is not DEMOTING, PARKING or PARKED, or whose kill is pending, is dropped and binned: `ready_dropped` from SYU (WA-21 (a)), `ready_stale` from MIU (WA-24 (b)). "Pending" means while the kill runs, not while its mask is driven. The mask stays driven until the next `kill_valid`, and a drop by the driven mask would keep a recycled context's real ready out, so its new warp would stay parked. A ready that registers in the cycle of the kill's last ack is dropped, since its kill is pending or its context is FREE (TI-700). A ready whose bit is already set changes nothing. MIU sends one ready per demotion, once the warp's discard is done (branch == tail; MA rev 330, MA-55 (a)), so a restore never meets the demoted warp's old memops. That rests on OI's branch == tail fix (5a4153af, OI-305) and MI's demotion-only ready. Until both land, MIU readies on every discard, and RAU drops the strays (WA-24 (e)). So `ready_stale` is legal from two sources only: provisional restore's owed readies, and MIU's strays until MI-95 lands (WI rev 19 (a), MA rev 378). A PARKED warp with both bits set competes for a free tier-1 slot in the free-slot order. The fallback's waiter is the exception: it takes the slot the fallback frees. Under `CCV_RAU_RESTORE=0` a PARKED warp never counts as the fallback's first waiter (WI-8 (7)). RAU need not know why the warp was demoted (the stub's `isReady`).

**A MIU ready after a kill (TI-700, in layers).** A MIU ready sent before MIU's mask landed could reach RAU after MIU's kill ack. MIU's ack floor is the contract: MIU acks a kill only after a derived gap past its last ready for a masked warp (MA 374). RAU's drop above is the defence, with TI's require `CCV_LAT_HOP` + link\_n(`miu_rau_ready`) + bnd\_rx(`miu_rau_ready`) − 1 < `CCV_P_RAU_SEARCH_LEN`, which a mutation must fail. A recycled context holds a warp again no sooner than a search after the kill ends, and a ready for a QUEUED or ACTIVE warp is dropped too. RAU asserts that no MIU ready for a warp of a kill arrives after MIU's ack of that kill: in the model now, and in the RTL's bind file at Phase 2. The bin `ready_after_kill_ack` counts such a ready and must read 0. Its control is a responder that acks without the floor (WA tab revs 68-69, MA rev 378).

| Cycle | RAU sends |
| --- | --- |
| t | `ooe_alloc` restore-allocate: warp\_id, tier1\_id, and the same dispatch state as at launch (`ctaid`, `warp_in_cta`, `barrier_count`, `cta_slot`), read from the warp's CTA slot. It goes only when `rcu_mig`, `fet_mig` and `pca_mig` each hold a credit for the trio at t + 1. Like Demotion's condition 6, that test is a backstop that reserves nothing (WI rev 19 (b)). The migration count rises by 1. If it loses `ooe_alloc`'s arbitration, the direction-1 commands slip with it. |
| t + 1 | the direction-1 commands: `rcu_mig` with warp\_id and direction, `fet_mig` with warp\_id, tier1\_id and direction, and `pca_mig` with warp\_id, direction and pca\_place (WI-17 (2)). Once the restore-allocate has left, they go even if a kill registers in between. A kill that registers in the cycle the restore-allocate is decided still lets the trio go at t + 1, beside `kill_valid` (forced; WA-21 (c), (15)). RAU does not gate the send on the mask. It is the only direction-1 command RAU ever sends for a warp in a kill's mask. From the kill's registration RAU makes no restore-allocate, demotion or bind for a masked warp, and after the last ack the context is FREE, so the warp id's next command is a new lifetime's direction 0. Every receiver, PCA, RCU and FET, drops a direction-1 command for a killed warp whenever it lands, before or after its own ack. RAU ignores any done for a warp in the open kill. WI's model asserts the five guarantees of re:PI-7 (3), among them that each direction-1 send is for a RESTORING warp (control `mig-resend`) (re:PI-7 (3), PI re:PI-7 rev 10, RA 197, RA 198, RA 200). A `links.json` require, lat(`rau_fet_mig`) ≤ lat(`rau_pca_mig`) + 1 + lat(`pca_fet_mig`), names FET's slot before PCA's PCs land; the 1 is PCA's turn (WA-21 (15), AR 480; WA-27 (4)). |
| PCA done + 1 | `ooe_alloc` restore-activate, and `syu_alloc` restore (WA-21 (1), AR 480). The activate slips with its `syu_alloc` restore, so SYU has the warp resident first (WI-8 (5), WI-6 (6)). At the activate's send the place is freed, the migration count falls by 1, `restored` sets and the warp takes rank n. PCA's done comes about 40 cycles after its command with R idle (RA 185 (1)). OOE holds its idle-R rule from its map send until this activate (OA 590). A done with `ue` starts the machine check instead (Kill; IS, O-86; WA-27 (1)). A direction-0 done with `ue` is a refusal (WI-8 (6)). |

Provisional restore (AR's rev 115, PF-41) is a knob, `CCV_RAU_READY=0`, and is off by default. When it is on, a PARKED warp whose MIU ready has not come may be restored into a slot that would otherwise sit idle: one with no QUEUED warp and no ready PARKED warp to take it. Its SYU ready must be set: every restore needs SYU's ready latched, and only MIU's may be missing (AR 488). Under `CCV_RAU_READY=0`, RAU counts the MIU readies a context is owed for its provisional restores and drops each, as `ready_stale`, before a later ready counts; a kill's end clears the count (WI rev 19 (a)). RAU restores provisionally only while the count is 0, so the count is 0 or 1, and the model asserts it never passes 1. A context then has at most 2 demotions unreadied at MIU: demote, provisional restore, demote again. The warp then waits PARKED for a real ready. Under the defaults it has at most 1 (MA-63). The warp may be demoted again without waiting for P. Every other restore needs both ready bits: the free-slot order, the fallback's first waiter (the ready order's head) and every demotion knob alike (WI rev 19 (a)). The RTL implements no provisional restore, so no RTL structure follows from it.

OOE's restore-allocate bound V-64 counts from the cycle OOE starts the restore-allocate, its dequeue, not from its acceptance (re:WI-28, OA 605). RAU sends up to `CCV_RAU_MIG_MAX` restore-allocates concurrently (AR 457) and sees no OOE queue, so nothing in RAU times a restore-allocate to V-64. Any RAU bound on one from acceptance, such as a watchdog or TI-703's restore-done param, is `CCV_RAU_MIG_MAX` × V-64, that is `CCV_RAU_MIG_MAX` × (ceil(16 / width) + 1): 20 at today's width.

### Exit and retire

When status shows an ACTIVE warp's `exited`, one status per exit (WA-22 (5), OA 589), RAU sends `ooe_alloc` free. At that send the context goes FREE, the tier-1 slot frees, and the unexited count and the CTA's `warps_left` each fall by 1 (WI-9 (1)). An exit seen while the warp is DEMOTING moves it to DEMOTING\_EXITED, and its `refused` then frees it the same way (WI-7 (3)). When `warps_left` reaches 0 at that send, the CTA retires:

- `syu_alloc` free for its barrier run; its barrier entries return to the map at that free's send (WI-9 (4)).
- The slot is RETIRING until its bit of `ccv_miu_rau_drain` reads drained, meaning no store of the slot is unwritten in DCU or SPM. MIU keys each count by the memop's own `cta_slot`. The count holds `.global`, `.shared` and st.pred stores and atomics until DCU or SPM answers the last write, so a `.shared` atomic's A3 is included. Loads and fences are not counted, and no write of slot s issues after its bit is set (WA-19, MA-58; MA-59 (b), MIU tab rev 294). SPM answers a write pass only once every word it writes is in its bank, a partial-word RMW pass a cycle later than a whole-word one, and its passes issue in arrival order, so the zero cannot overtake it (MA-58, AR-478). RAU reads the bit at or after the last exit + `CCV_LAT_HOP` + `CCV_LAT_DRAIN_SLACK`, a kill's retire included (AR 475, MA-56; WA-24 (7), MA), and only once the slot's `syu_alloc` free has been sent. The free can lose arbitration to demotes, and the barrier run returns at that send, so no slot goes FREE while it holds a barrier run. A kill's retire works the same way, and its free still never leaves before its alloc (re:WI-25 (2); WI-10 (2)). The last exit is the cycle RAU registers the last warp's exit status, and `rau.drain_wait` counts from there (WI-9 (2)). TI applied the channel with `CCV_LAT_DRAIN_SLACK` (TI-683). Under a machine check RAU reads no drain bit (Kill).
- At the drain bit its grid's `ctas_live` falls by 1. A DRAINING grid at 0 sends `grid_evt` done and frees its entry. The done never waits for `zero_done` (WA-20 (a)).

  CRU holds each done about 80 cycles plus hops before host visibility (`CCV_CRU_DONE_HOLD`, MA-60, AR 484 (4)), and a `ue` in that window makes it a machine check. The hold is CRU's, derived without RAU's internal path, and RAU adds nothing to it. Done is a scope-2 release of what the grid wrote, visible to the host with no writeback (O-94). Host reads are coherent through MLC's probe of the owning DCU, so done needs no writeback and stays at the drain bits (WA-28, AR 484).
- Then, if the CTA had SPM, the slot goes ZEROING at its drain bit with its zero-pending bit set, and RAU sends `ccv_rau_spm_zero` with `spm_base` and `spm_limit` in bytes, both ends included (WA-21 (d)). The zero FIFO pushes at that send (WI-9 (5)). The slot is ZEROING until the `ccv_spm_rau_zero_done` that matches the zero FIFO's head. A CTA without SPM sends no zero and goes FREE at its drain bit (WA-24 (c)). SPM zeroes a row a cycle when no write pass wants the banks, at a floor of one row in 8, which the SPM tab states (AR 480 (6), (7)). A zero row under the floor never reorders write passes (AR 478).

Zeroing runs in the background, while other CTAs run. A dirty interval is never offered to admission (WA-8), so no CTA reads another's data, and no new CTA waits for zeroing unless SPM is short. A kill's retire zeroes too, except after a machine check, which sends no `spm_zero`. The reset zero goes in the first cycle after RAU's flopped reset releases (RST-1). The model takes that cycle as `rst_n` plus the RTL's reset-stage count (WI-9 (7)). That count is no param: it is a fact of the RTL's structure, which check-cg's RST-2 report measures. The bench reads it from the RTL, as a localparam or from that report, and hands it to the model, which never hard-codes it. Lock-step starts at `rst_n` (re:WI-21 (4), TI-699 R4).

### Kill

| Kind | Cause | Covers | Waits for acks |
| --- | --- | --- | --- |
| Fault | `fault_taken` on status (IS-2). A PCA `ue` is a machine check, not a fault (IS, O-86; WA-27 (1)). | every context not FREE, QUEUED included | all eight |
| Host | `kill_req` with `kill_grid` = a grid's tag, on `ccv_cru_rau_cfg` | the contexts of that grid's CTAs | all eight |
| Machine check | `kill_req` with `kill_grid` all ones, RAU's watchdog, or PCA's restore done with `ue` (WA-27 (1)) | all ones | seven, all but MIU's (WA-20 (d)) |

1. At t + 1 RAU sends `kill_valid`, a one-cycle pulse, to FET, DEC, OOE, RCU, MIU, SPM, SYU and PCA, and each ORs it into its registered wake. At t + 2 RAU sends the mask (32 contexts) and the next epoch (2 bits). Both hold their values from t + 2 until the next kill's `kill_valid`, and the model asserts it (WA-20 (19), AR 479; AR 473, Common tab; WI-10 (1)). The kill sideband is one flop each way, with no repeater stage (TI-698). The mask reads context state as registered at t (WI-10 (2)). A host mask takes two cycles (WI-16 (3)). From t to t + 1, RAU forms an 8-bit slot mask from the grid-entry vector: a tag match ORed with each entry's pending host-kill bit. From t + 1 to t + 2, each context takes its slot's bit by an 8:1 select on `cta_slot`, qualified by not FREE. A receiver sees a kill by `kill_valid`, or, if its gate was closed, by `kill_epoch` differing from the last epoch it acked (AR 479 (19), Common tab). Neither host gates a clock, so the model need not show that epoch path; each receiver's RTL bench covers it (WI-10 (1)). RAU's own kill flops sit on its gated clock like the rest, and its enable holds while the kill runs.
2. Each block raises its ack as a level carrying the epoch. RAU counts an ack only when its epoch matches the current one. RAU latches each ack as it arrives, in the Kill state's 8-bit `ack` field, cleared at each kill's start. A fall of a current-epoch ack is a never-happens check (WI-10 (9)). After `rst_n` the epoch, the driven mask and the ack latch are 0, so the first kill sends epoch 1 (WI-10 (8)).
3. Until every ack it waits for is in, RAU starts no admission, launch, demotion or restore. A search whose last cycle is t or later is aborted and takes nothing. A CTA admitted earlier is QUEUED at t, so it is in the mask. Its `miu_cta` and `syu_alloc` alloc still go if they pend at t, and its `syu_alloc` free never leaves before its alloc (WI-10 (2)). A host-killed grid leaves the grid order at the kill's registration (WI-10 (3)). RAU ignores every input about a killed context: `ooe_drained`, PCA done, exit and ready. An exit registered in t for a context in the mask is dropped with no free. A pending `ooe_alloc` exit free is dropped if its context is in the mask, since OOE frees that slot itself (`kill-free`), and goes if its context is outside it (WI-10 (4)). RAU still takes `zero_done` and the drain level, which are about slots, not contexts. A context the kill does not cover goes on, migrations included.
4. With the last ack, RAU frees each killed context, with its tier-1 slot and its bound or reserved place. It drops the killed contexts' migrations from the count. It sends no `ooe_alloc` free for them, since OOE has already dropped them. Each CTA they emptied retires as above: its drain bit, then its zero.

   On RCU's side (RA 185 (2) and (3), as RA 186 corrects them, implemented on ri-wa12, RI-85):
   - From K + 2 to its ack, RCU drops any map or command for a warp in the pending kill's own mask (kcur, not all of `mig_kmask`). It returns the credit through its kill-drop count. It clears a warp's kill-mask bit only for a map that lands after the ack (RA 186).
   - RCU's ack waits for every pairing credit (RA 184's 2a911eb2, which rides TI's credit migration; on main it holds by timing).
   - When the kill stopped a demotion, RCU's ack and the next demotion's launch both wait for `dm_cred` to be back at its depth (RA 186).

   So after RCU's ack, up to link\_n(`rau_rcu_mig`) credits may still reach RAU from link stages, and RAU's credit counter takes them as usual. `rau_rcu_mig` is 4 deep, so RAU never waits for a command credit. WI asserts that and builds no stall path (WA-23 (12), RA 185 (12)).
5. Each grid's killed goes at the end of the kill that took it, once every slot it held is drained (WA-20 (a), (f)). A host kill's is cause 0. A fault kill's is cause 1, for every live grid and the staging one: they are all lost with their contexts (AR 469 (3)). A fault's scope is its context (ISA §12.6). Every grid is that context's because v1 runs one context per core (one ASID, AR 475). A core that held two contexts at once would kill only the faulting context's grids (IS, WA-14). After a fault, CRU holds `launch_enable` low until the driver clears the record, and it sends no new grid. So a later grid is never seen, and every grid already accepted or staged ends as killed (WA-25 (3), IS). Killed, like done, is a scope-2 release of the stores that survived, except after a machine check (IS re WA-25 (5); MA 344, AR 484). A drain bit latched in the kill's registering cycle stands: a slot reads its bit only while RETIRING, and a RETIRING slot holds no context, so the mask leaves it alone. Its grid's `ctas_live` falls in that cycle, and the grid's killed waits only for the slots still undrained (WI-22 (8)). A host kill of a grid with no LIVE slot, its CTAs all RETIRING or ZEROING, sends no broadcast, but its killed still waits for their drain bits. A kill with no broadcast sends no `kill_valid`, keeps the epoch, starts no watchdog and holds no admission, launch, demotion or restore. Only the named entry's pending host-kill bit sets. A moved epoch with no `kill_valid` would show a gated receiver a phantom kill, by its epoch, with a stale mask (re:WI-25 (3), AR 479 (19)). A staged grid's killed goes at the later of its last beat and the kill's last ack. With no LIVE slot there are no acks, and it goes at its last beat (WI-10 (14)).

A pair already started completes through a kill, so the far ends never see half of it:

| Sent before the kill registers | Still goes |
| --- | --- |
| `ooe_alloc` launch | its `fet_launch`, at t + 1 |
| `ooe_alloc` restore-allocate | its direction-1 commands, at t + 1 |
| an admission whose search ended before t, its `syu_alloc` alloc still pending | the alloc and its `miu_cta`; the CTA's `syu_alloc` free goes only after them (WI-10 (2)) |

A machine check comes from CRU's all-ones `kill_req`, RAU's watchdog, or a PCA restore done with `ue`. A PCA `ue` is a core-wide F-MACHINE (IS, O-86; WA-27 (1)). CRU sets MACHINE\_CHECK from `ccv_pca_cru_err`, sends the lost warp's `warp_id` only to the host's privileged log, and writes no fault record. RAU starts the machine check on any done with `ue`, even for a context inside a running kill's mask, so RAU and CRU always agree (WA-20 (20)). A machine check runs like this:

- It sends `kill_valid`, then the all-ones mask with the next epoch, like any kill. It waits for the seven acks other than MIU's (AR 389, WA-20 (d)).
- It waits on no drain bit (MA 344, AR 484). After the seven acks RAU sends killed, cause 2, for every live and staged grid. That includes one whose CTAs had all finished and that waited only on drain bits for its done. A grid staging at the machine check is counted to its last beat, and its killed goes at the later of that beat and the seven acks (WI-10 (13); WI-3 (7)). A store that DCU withholds after a fatal `ue` would otherwise keep its slot's count up for ever. MIU keeps its counts up, and its leak assertion is exempt while MACHINE\_CHECK holds. Under a machine check killed is no scope-2 release, since memory is undefined until the host resets the core (§12.7).
- RAU then latches dead: no intake, admission, launch, demotion or restore until `rst_n`, which is the warm reset (AR 474). It sends no `spm_zero`, since MIU does not ack and the reset zero after the warm reset covers the whole SPM. While dead, the killed events still outstanding go, cause 2. Every other input is taken, its credit returned and the input dropped. A `zero_done` pops the zero FIFO and changes nothing else (WI-10 (13)).
- A machine check preempts any kill with a fresh epoch, and the 2-bit epoch covers exactly one preemption. A second machine check while one is pending or dead is ignored (WA-20 (2), AR 479).

Host kills that arrive during a kill pend, a bit per grid entry plus one for the staged grid, and merge into the next kill's mask (WA-20 (f)). A pending kill registers in the cycle after the current kill's last ack registers, with the current epoch + 1. It does not wait for the current kill's killed events (WI-10 (6)). A fault inside the running kill's mask is dropped without a record. One outside it writes the record if the record is empty, and queues as a fault kill after the current one (WA-25 (b); IS, under §12.6). A fault kill that starts with host kills pending is one kill, of the fault kind. Its mask covers their grids, the pending bits clear into it, and every grid ends killed, cause 1 (WI-10 (7)).

RAU's fault-identity register is that record (WA-20 (7), DA 141, AR 485). At a fault kill's start RAU latches the grid tag, `ctaid`, `warp_in_cta` and `warp_id`, but only while its valid bit is 0, so the first fault's identity stays until the host clears it (ISA §12.6). RAU reads them from its tables as they stand at t, and the register shows them from t + 1 (WI-10 (15)). A second fault while valid is 1 leaves it unchanged, and a machine check latches nothing. The host and CRU's fault record read it as RAU's CSRs 0x08 and 0x0C, so `grid_evt` does not widen. Until Q-59's fabric exists nothing cross-reads it: the model reports the identity in its result file (WI-10 (16), TI-698).

**Watchdogs.** A fault or host kill not fully acked within `kill_limit` cycles escalates to a machine check (AR 469 (18)). The watchdog starts at the `kill_valid` send, fires at most once per kill and is off during a machine check (WA-20 (2), AR 479). `kill_limit` is RAU's own 16-bit CSR, reset to `CCV_RAU_KILL_LIMIT`, with no prescaler (WA-18 (3); WA-20 (16), AR 484). `kill_limit` = 0 escalates every fault and host kill at once: the watchdog has no off value, and the count fires in the `kill_valid` send cycle, before any ack can exist (WI-10 (10)). With `kill_limit` = 1 it fires the cycle after `kill_valid`, before any ack can arrive (WI-22 (12)). An ack registered in the cycle the count reaches `kill_limit` counts first: the kill ends and does not escalate. This needs no bypass, since the ack latch and the count compare both read registered state (WI-22 (11)). The acks run in parallel, so TI derives the limit as 2 × the largest of the eight receivers' kill-to-ack terms (AR 480 (24)):

- MIU: `CCV_MIU_KILL_QUIESCE`, 4,121 (MA-62, TI-712; 4,113 at MA-59, MIU tab rev 294). MIU's ack no longer waits for committed stores of killed warps.
- OOE: `CCV_OOE_KILL_ACK_BOUND` (OA 587), with `CCV_P_TIMEOUT_MEM` standing for `CCV_MEM_LAT_MAX` (OA 589 (1)). OOE does no bulk discard (OA 589 (10)).
- FET: `CCV_OOE_DRAIN_BOUND` + 2 × `CCV_LAT_HOP`.
- DEC: 2 × `CCV_LAT_HOP` + 4. DEC drops a killed warp's held uops at the kill (AR 480 (23)).
- SPM: `CCV_CREDIT_DEPTH` × `CCV_SPM_BANKS` + `CCV_LAT_SPM_BASE` + 2 × `CCV_LAT_HOP`.
- SYU: 2 × `CCV_LAT_HOP` + 4.
- PCA: `CCV_PCA_KILL_ACK_BOUND` = 28, `CCV_CREDIT_DEPTH` × 4 + the 8-cycle loop + 4 (RI-85, RA 187, WA-30). A dead row pops without RW (RA 185 (8)).
- RCU: `CCV_LAT_RCU_KILL_DRAIN`, 15.

The FET, DEC, SPM and SYU bounds are provisional (AR 480 (24)). The limit is 8,250 (TI-712; 8,234 at TI-692) today (TI-692), set by MIU's term. Once `CCV_OOE_DRAIN_BOUND` is a param, the derive takes whichever term is larger. A require holds the limit below 2^16, and the CSR and RAU's counter widen if it grows past. A machine check does not wait for MIU, so MIU's term binds fault and host kills only (WA-20 (d)). On escalation RAU sets a sticky status bit naming the blocks still out and runs the machine check, cause 2, which CRU latches as MACHINE\_CHECK (WA-17 (4)).

Migrations have no RTL watchdog: a stuck one shows as a stuck kill once the host kills its grid. The model asserts that a demotion's direction-0 done reaches RAU, counted from its demote send (WI-7 (7)), within the sum of four terms:

- `CCV_OOE_DRAIN_BOUND` (OA 589 (2));
- `CCV_FET_MIG_WAIT_BOUND`, FET's direction-0 wait (AR 484 (d));
- PCA's save: 20 cycles from launch to row 16 alone with R idle (RI-85 (18)), up to about 68 at idle-R worst (rows at most K = 4 cycles apart, RA 202 (2)), about 40 beside a restore, whose credits limit it to 4 rows in 8 (WA-23 (d));
- about 8 cycles of crossings: RCU's command landing, the last row and the done.

Until OOE's terms are params, WI logs the maximum as the stat `rau.mig_done_max` and asserts nothing (OI-305; WI-15 (5)).

**Reset.** The warm reset is `rst_n` itself (AR 474).

- **The reset zero.** At `rst_n`, RAU marks the whole SPM dirty and sends one `spm_zero` over bytes 0 to 131,071 before its first admission (AR 469 (6), WA-21 (d)). That is 1,024 rows: 1,024 cycles at a row a cycle, up to 8,192 at SPM's floor of one row in 8, which the SPM tab states (AR 470 (13); AR 480 (6)), inside CRU's launch hold (AR 469 (23)). After a warm reset RAU admits nothing until that zero is done, whatever `launch_enable` holds.
- **BIST.** BIST runs at the cold reset only and leaves SPM all zeros. SPM queues a zero that arrives during BIST, so RAU needs no ready signal or cold-reset wire (AR 479 (15)).
- **cfg.** `launch_enable` is 0 out of the cold reset. CRU sets it after init, and clearing it stops the admission of new CTAs only (AR 469 (9)). After every reset hold CRU sends one full cfg, an image of all its CSRs, before its first grid beat. Until then RAU holds `launch_enable` 0, `asid` 0 and the thresholds at their reset params (WA-20 (3), AR 479; WA-27 (2)). RAU never withholds cfg's credit.
- **The drain level.** RAU takes MIU's drain level as all ones with no ready pending, and ignores the level until its own zero is done (WA-24 (11), MA).
- **Memory.** `rst_n` keeps memory: WA-24 (11) is settled as MA's (c) (DA 141, AR 484 (6), AR 485). Before `rst_n`, MLC recalls every line the core owns with probes of type recall on `ccv_mlc_dcu_probe`; DCU answers each with data if it is dirty, then invalidates it (MLC tab rev 6). CRU accepts its reset-prepare CSR only with launch closed and its free count at 8, so RAU holds no grid entry at `rst_n`. The host polls CRU's recall-done bit, then pulses `rst_n` (CRU tab rev 18). RAU does nothing for the recall and waits on nothing new. Its reset zero of SPM runs after `rst_n` as before, since SPM's contents are never kept, and DCU still comes up empty (MA, DI-95). Under MACHINE\_CHECK the host may skip the recall, since memory is undefined.
- **Core state.** `rst_n` clears the dead latch, and resets RAU's credit counters together with their far ends (RA 183 (15); WA-17 (5)). CRU's free-entry count is core state and resets on `rst_n` (AR 479 (10)).
- **CSRs.** MACHINE\_CHECK, the sticky kill and fault status, `kill_limit` and the counters are CSRs: cold-only once Q-59's fabric exists, on `rst_n` until then, so `kill_limit` resets at a warm reset too. The host reads them at any time through a core-side snapshot; Q-59's idle rule binds writes only (WA-20 (10), AR 479).
- **Cycle counts.** M0 counts a kernel's cycles from the harness's first launch write after RAU's reset zero completes, and `demotion_threshold` is the param's value at M0's commit (WA-20 (8), DA 141; TI-691 (8)). TI's harness counts this way.

**Reset line** (re:WI-23 (9); strategy 4a makes it WA's, and s6 and s7 make RAU a formal target). Reset: every state field; every valid bit; every count and pointer (grid order, zero FIFO, ready order, migration and unexited counts); the place and barrier free bitmaps, to all free; both ready bits; the whole Kill state, epoch and watchdog included; the fault identity's valid; the credit counters; and the CSRs at their CSR-map resets. Not reset: the grid payload (3,584 flops); the grid table's descriptor fields and tag, since the live-tag check is qualified by state; a CTA slot's `ctaid`, intervals, barrier run and counts, read only for non-FREE slots; a context's `tier1_id`, `cta_slot`, `warp_in_cta` and `pca_place`; the tier-1 map's `ctx` and `rank`; the age matrix; the FIFO and order entries; and the fault identity's fields. Each un-reset field is read only under a reset qualifier. The proof treats them as free variables at reset, and `$isunknown` checks go on every control net (strategy s6).

## Policy and knobs

**Demotion: occmo3 (AR 467, DA rev 139).** On OOE's MLC trigger for a warp, RAU demotes it while unexited warps outnumber the tier-1 slots, or while that warp has `CCV_P_RAU_MO_THRESH` (3) memops outstanding (`memops_out`, saturating). Until OI drives `memops_out`, it reads 0 and occmo3 is the count alone (OI-305). On the barrier trigger it demotes the waiting warp whenever the other conditions of Flows, Demotion, hold. That is how a CTA wider than tier 1 reaches its barrier. DA rev 139's targets: 4-warp stream 4.09, w8 7.95, w16 14.46 and w32 14.51 B/cycle, at an S1 cost of 0.30-0.38%.

**Evict, not swap (DA, 2026-10-22; TI-21).** RAU demotes the warp its trigger names whether or not another warp waits for the slot.

**Residency guard.** On an MLC trigger, a restored warp is not demoted again until it has retired P instructions since its restore (WA-22 (a), (c)). P is cfg's `progress_threshold`, reset to `CCV_PROGRESS_THRESHOLD` = 8, which TI adds, and 0 turns the guard off (WA-20 (12), AR 479). Until then the model's knob `CCV_RAU_P` = 8 is P. This stops a warp from bouncing, and the MLC trigger, re-sent every 75 cycles, asks again. A barrier trigger is exempt: it is sent once per timer start, so a declined one never returns, and a CTA wider than tier 1 whose resident warps wait at a barrier for parked ones could then deadlock (OA 585 (2), WA's response). The fallback is exempt too: it picks the warp resident longest, which needs no count (WA-22 (a)).

**The free-slot order (WA-3).** One age order over QUEUED launches and ready PARKED warps. Age is the CTA's admission sequence, and a parked warp keeps it. A CTA's warps share one age, and ties break by `warp_in_cta`. The model's knob keeps `launch` as its default, which PF-55's figures were measured with, until PF-56's sweep shows `age` within Daniel's bar (AR-468). Then the default moves to `age`, and this order is the RTL's.

**The fallback trigger** (WA-16 (3), AR 471) is RAU's own, for forward progress when no MLC or barrier trigger fires (IS's O-60). RAU keeps its ready QUEUED and PARKED warps in the ready order, the order they became ready. It counts the cycles in which the first of them waits while every tier-1 slot is held. The count is cumulative: a cycle with a free slot holds it rather than restarting it (WI-12 (2)). At `demotion_threshold` (`ccv_cru_rau_cfg`, a 16-bit CSR; WA-17 (3)), RAU demotes the ACTIVE warp resident longest since its launch or restore-activate, by the tier-1 map's rank, with no P (WA-22 (a)). RAU compares the count with the registered `demotion_threshold` each cycle, so a new value applies at once, and a cfg never resets the count (WI-11 (2)). It fires once per first waiter, and a declined fallback retries each cycle. The slot the victim frees is reserved for the first waiter, ahead of the free-slot order; a slot an exit frees goes by the order. The reservation names the victim's tier-1 slot, not the demotion, so it survives a refused or killed demotion: the slot still goes to the waiter when it frees. It drops when the waiter takes another slot or is killed, and the count then restarts (WI-12 (3), (4)). The count also restarts when the first waiter takes the reserved slot, and it holds during a kill. So once a ready warp is first, it waits at most `demotion_threshold` plus one demotion and one restore, whatever the order. `demotion_threshold` = 0 turns the fallback off (WA-20 (12), AR 479). The reset value is set from OI's fallback run (OI-305): WA proposes 2,048 cycles, since at 50 a CTA wider than tier 1 rotates every 50 cycles. M0 takes the param's value at M0's commit (WA-20 (8), DA 141).

**What "live" promises.** Forward progress is promised only to warps of admitted CTAs, resident or parked, and the fallback's bound above is that promise (WA-20 (9), DA 141, AR 485). Nothing is promised to a CTA not yet admitted, or between grids. IS writes the ISA text, and WI implements the bound.

| Knob | Default | Values |
| --- | --- | --- |
| `CCV_RAU_DEMOTE` | `occmo3` | `occmo3`; `mlc` (the trigger under `CCV_RAU_RULE`); `fallback`; `at:<cycle>`; `off` |
| `CCV_RAU_RULE` | `occmo3` | `evict`: demote on every trigger |
| `CCV_RAU_MODE` | `evict` | `swap`: demote only when a launch or ready parked warp waits |
| `CCV_RAU_RESTORE` | `1` | `0` keeps what it parks |
| `CCV_RAU_READY` | `1` | `0`: provisional restore (PF-41) |
| `CCV_RAU_P` | `8` | P, until cfg's `progress_threshold` carries it (WA-20 (12)) |
| `CCV_RAU_MIG_MAX` | `CCV_TIER1_WARPS` (4) | migrations in flight (RA-28); may exceed `CCV_CREDIT_DEPTH` (WA-21 (f)) |
| `CCV_RAU_CONCURRENT` | `1` | `0`: one demotion at a time (the environment's serial RAU) |
| `CCV_RAU_SLOT_ORDER` | `launch`, `age` after PF-56 | `launch`: QUEUED, then ready PARKED; `restore`: ready PARKED, then QUEUED; `age`: both merged. The knob sets only the class priority. Within a class one key orders the warps: the CTA's age, then `warp_in_cta`. The fallback's first waiter takes its reserved slot first under all three (WI-5 (5)). |
| `CCV_RAU_PLACES` | `CCV_PCA_PLACES` (31) | fewer places, for the demote\_no\_place controls |
| `CCV_RAU_ADMIT_LAT` | `10` | admission latency WI's RTL must meet (new, WA-5) |
| `CCV_RAU_KILL_LIMIT_OVR` | unset | `kill_limit`'s reset, for short watchdog runs (TI-691 (6)) |
| `CCV_RAU_DEMOTION_THRESHOLD` | the param | `demotion_threshold`'s reset (TI-691 (6)) |
| `CCV_RAU_FALLBACK` | `on` | `off`: no fallback (TI-691 (6)) |
| `CCV_RAU_SELF_ZERO` | `0` | `1`: the model sends nothing on `spm_zero` and keeps the zero FIFO and the zero's timing internally, a region's rows one a cycle (WI-11 (5)), until TI's SPM stub zeroes with task 118 (WA-21 (7), AR 480; TI-691 (1)) |

The knobs that exist today are on ti-rau1 (TI-691 (2)). `CCV_RAU_ADMIT_LAT` and the model's own knobs come with the model; TI adds `CCV_RAU_KILL_LIMIT_OVR`, `CCV_RAU_DEMOTION_THRESHOLD` and `CCV_RAU_FALLBACK` with task 118 (TI-691 (6)). CRU's directed runs (a host kill at a cycle or a beat, a stale asid, a live tag, each never-fit cause, a zero-CTA grid, two grids, `launch_enable` dropped mid-grid) go through one `CCV_CRU_SCRIPT=<file>` of timed CRU actions, not a knob each (WA-26 (6), TI-691 (6)). A run that hits its cycle cap counts as spinwarp's expected hang. Neither host models the CSR star yet, so the knobs set `kill_limit` and the thresholds, and each block's stats go in the run's result file, where check-kernel can assert on them (TI-691 (12)). The RTL implements only each knob's default; any other value is a model experiment.

## Output arbitration

Each output channel carries at most one message a cycle, from its own flops. Every field an op does not use is zero, on every message (WI-13 (1)). Where two flows want the same channel in the same cycle, this order decides, and within a class the lowest context, slot or entry wins. A context holds at most one pending op. The loser holds its pending bit and goes the next cycle. No flow depends on winning, so a loss only costs latency.

| Channel | Senders | Order |
| --- | --- | --- |
| `ooe_alloc` | free, restore-activate, restore-allocate, launch | free > restore-activate > restore-allocate > launch. A free releases what the others wait for. An activate ends a migration. A launch or restore-allocate that loses slips its `fet_launch` or direction-1 commands with it. A restore-activate carries `warp_id` and `tier1_id` only (WI-13 (3)), and it slips with its `syu_alloc` restore (WI-6 (6)). |
| `rcu_mig`, `fet_mig`, `pca_mig` | direction 0 (after `ooe_drained`), direction 1 (after restore-allocate) | Direction 0 first, except against a forced direction-1 send: that goes, and the direction-0 send slips a cycle, as Drained says (WI-7 (1)). A migration's three commands go out in the same cycle, so the three blocks see migrations in the same order. On a restore, a `links.json` require names FET's slot before PCA's PCs land (Restore; WA-27 (4)). |
| `syu_alloc` | demote (with `ooe_demote`), free (retire), restore (activate only), alloc (admission) | demote > free > restore > alloc. A demote never waits, so it leaves in the cycle of its `ooe_demote` (WA-10 (1)); the others wait a cycle. So a demote also delays a retire's free and an activate's restore, and the restore-activate on `ooe_alloc` slips with its restore (WI-6 (6)). A refused demotion sends nothing, so there is no undo to order (WA-21 (3), AR 480). An alloc that loses slips its `miu_cta` with it (`syu_alloc_delayed`). A free carries `cta_slot`, `barrier_base` and `barrier_count`; a demote and a restore carry `warp_id` and `cta_slot`. A CTA with 0 barriers still sends its alloc, with `barrier_base` 0 (WI-13 (2)). |
| `ccv_rau_spm_zero` | the reset zero; retire, one pending bit per CTA slot | the reset zero first, then the lowest slot. The zero FIFO records the send order, which the `zero_done`s follow. A kill may retire several CTAs at once. |
| `ccv_rau_cru_grid_evt` | intake (accepted, error, killed in staging); done and killed, one pending bit per grid entry and one for intake | done and killed before intake, then the lowest entry first. A grid's done or killed pends only once its accepted has been sent. CRU counts events and needs no order. |
| `ooe_demote`, `fet_launch`, `miu_cta` | one flow each | Nothing to arbitrate. `fet_launch` follows its `ooe_alloc` launch by exactly one cycle, and `miu_cta` leaves with its `syu_alloc` alloc. |
| kill | `kill_valid`, then mask and epoch | A kill wins every channel it uses. A message already in an output flop when the kill registers still goes out; each block orders it before the kill. |

## What the model checks and shows

**Refusals (the model fails the run).**

- Any input about a context in a state that cannot take it: `ooe_drained` for a warp that is not DEMOTING ("drained but never demoted"), PCA's done for a migration RAU did not start, or an exit while PARKING, PARKED or RESTORING. A second `exited` for one exit is a refusal, never a level to re-read (WA-22 (5)).
- A `ccv_spm_rau_zero_done` with no zero outstanding, or one whose `spm_base` is not the zero FIFO head's (WA-21 (d)).
- Grid beats out of order, a beat with no grid open, or the all-ones tag (WA-20 (e)).
- A fault for a PARKING, PARKED or RESTORING warp (WI-6 (2)); a direction-0 done with `ue` (WI-8 (6)); a normal `ooe_drained` for a warp in DEMOTING\_EXITED (WI-7 (3)); a grid beat 0 that finds no free grid entry (WI-14 (3)).
- A broken invariant of Deadlock freedom.
- At the end of the run: a context still held, a grid not done, a place or barrier not returned ("exits and holds no slot").

An ack of a past epoch counts nothing and is not a failure. What RAU does with an input the warp's state does not expect:

| Input | Warp's state | RAU |
| --- | --- | --- |
| status | any | decodes `fault_taken` > `exited` > trigger (WA-22 (6), OA 589) |
| a trigger | not ACTIVE | drops it, bin `trigger_stale` (WA-22 (d)) |
| SYU's ready | not DEMOTING, PARKING or PARKED, or its kill pending | drops it, bin `ready_dropped` (WA-21 (a)) |
| MIU's ready | the same | drops it, bin `ready_stale` (WA-24 (b)) |
| a ready | its bit already set | no change |
| exit | DEMOTING | goes DEMOTING\_EXITED until `refused`, which frees the warp (WI-7 (3)) |
| exit | PARKING, PARKED or RESTORING | refuses it: the run fails |
| `fault_taken` | PARKING, PARKED or RESTORING | refuses it: the run fails (WI-6 (2)) |
| any input | a killed context, during its kill | drops it |

**Coverage bins.** Each must be hit at M0, by a kernel or by directed stimulus in WI's unit harness, except the RTL sign-off bins marked so. Each has a control that fails (DA 119), so a bin is not free. Every bin is a function of what lock-step compares: ports, events and the end-of-dump state. WI's mapping in test/rau/ shows that for each bin, and the block's lock-step exit, Phase 2's table, requires it. A lock-stepped run that matches every cycle then hits on the RTL exactly the bins the model hits, so no separate RTL coverage is needed (re:WI-20 (3)).

- Kept from the stub: `demote`, `demote_no_place`, `demote_spare`, `restored`, `refused`, `kill`, `kill_lane`, `rau_mig_cap`, `slot_launch_first`, `slot_restore_first`, `slot_age_restore`, `occmo3_by_count`, `occmo3_by_occupancy`, `occmo3_declined`, `pc_kept_launch`, `pc_kept_restore`, `provisional`, `prov_demote`, `rau_mig_overlap`, `slot_refill_parked`, `parked`, `ready` and `syu_ready`.
- New, admission and grids: `admit_wait_ctx`, `admit_wait_cta`, `admit_wait_spm`, `admit_wait_bar`, `admit_wait_dirty` (no SPM fit while a RETIRING or ZEROING slot holds a nonempty interval, in the model and the RTL alike; WI-4 (9)), `launch_error_T`, `launch_error_spm`, `launch_error_bar`, `launch_error_tag`, `launch_error_asid`, `grid_zero_cta`, `grid_done`, `drain_wait` (a retire that waited for the drain bit), `zero_queued_2` (two zeros outstanding at once) and `syu_alloc_delayed`. `drain_wait` is WI's, bin and stat both: the stat `rau.drain_wait` in the run's result file is the cycles from a slot's last exit to its drain bit, which only RAU sees. It is the bin MI-100 named `drain_wait_at_exit` (MI-101, MIU tab rev 298; TI-691 (12)).
- New, demotion: `decline_occmo3`, `decline_P`, `decline_cmd_credit`, `decline_kill` (a trigger declined because a kill runs; WI-6 (7)), `trigger_stale`, `barrier_exempt_P` (a barrier demotion of a warp that P would have held), `fallback_fire`, `fallback_waiter_slot` (the first waiter took the slot the fallback freed) and `fet_mig_wait_64` (a FET direction-0 wait past 64 cycles, logged against `CCV_FET_MIG_WAIT_BOUND`; AR 480 (13), AR 484).
- New, readies: `ready_dropped` (SYU's), `ready_stale` (MIU's) and `ready_on_parking` (a MIU ready that lands while its warp is DEMOTING; MI-100 (18)).
- New, kills: `kill_host_partial`, `kill_mid_migration`, `kill_machine_check`, `kill_watchdog` (an escalation, cause 2), `kill_stale_ack`, `kill_host_stale` (a host kill naming a tag neither live nor staging, ignored with no event; WI-3 (8)), `kill_pca_ue` (a machine check from PCA's restore done with `ue`; WA-27 (1)), `mc_skips_drain` (a machine check that ends a grid whose CTAs waited only on drain bits; MA 344) and `mc_after_drain` (a DCU `ue` after a slot's drain bit; DI-95 (23)). DCU's `ue_fatal`, a full ue table, reaches RAU as CRU's all-ones kill (DI-95 (25)).
- New, shape: `cta_wider_than_tier1`.
- New, round 2 (WI-22), each an M0 unit-test bin unless marked: `admit_abort_kill` (a kill in cycle 9 aborts the search) and `admit_abort_enable` (`launch_enable` falling aborts it); `dir0_slip` (a direction-0 send that slips behind a forced direction-1 send); `launch_credit_wait`, `grid_evt_credit_wait` and `zero_credit_wait`, which check-rau-rand must also reach at sign-off; `admit_wait_bar_frag` (enough free barrier entries, but no run fits) and `admit_wait_spm_frag` (enough free granules, but in no gap at a candidate base); `occupancy_full` (32 contexts held and 8 CTA slots LIVE in one cycle), an RTL sign-off bin from check-rau-rand, not an M0 bin; and `ready_after_kill_ack` (a MIU ready for a warp of a kill after MIU's ack of it), which must read 0 (TI-700).

**Directed cases** (WI-22). Every same-cycle case WI listed is a unit test in WI's model at M0, with its `CCV_BREAK` as its control. At RTL sign-off (Phase 2, rau-impl.md section 6) each becomes a directed lock-step case in test/rau/, and check-rau-rand (TI-699 R5) must reach it too. WA adds seven:

- a normal `ooe_drained` and that warp's `fault_taken` in one cycle, where the drained is suppressed (WI-6 (2));
- an OOE trigger and the fallback in one cycle, where the trigger goes first (WI-6 (3));
- a restore-allocate held back while a direction-0 send pends (WI-7 (1));
- a pending exit free inside the mask, which is dropped, and one outside it, which goes (Kill, step 3);
- a pending host kill registering the cycle after the last ack, with epoch + 1 (WI-10 (6));
- a second machine check while dead, which is ignored, and a `zero_done` while dead, which pops only;
- the TI-700 race, a MIU ready after MIU's kill ack. It is the negative case: a responder that acks without MIU's floor must fail (WA tab rev 69).

**Result file.** At M0 the run's result file carries the 19 counters of CSRs 0x40-0x88, `rau.drain_wait`, `rau.mig_done_max`, the maxima of PF-57's and PF-58's spans (WI-22 (18)), the sticky kill status and the fault identity's fields, each named `rau.<name>` (WI-11 (4)). `rau.mig_done_max` is the most cycles from a demote send to its direction-0 done. It is logged, not asserted, until OOE's terms are params (WI-15 (5)).

**Events and lock-step.** M0 logs `EV_RAU_ADMIT` alone, one per warp in cycle 9, the search's last (WI-15 (2); re:WI-20 (7)). An event is for a state change or a decision that no port shows and that a check, a bin, a counter or the lock-step needs. A send, an input transfer, `grid_evt` and the kill sideband are already in the trace (re:WI-20 (1); TI-699 Q9). The RTL phase adds seven, which WI raises for TI as one row when the RTL starts (re:WI-20 (2)):

- `EV_RAU_CTX`, only for the two transitions no send shows: a refused `ooe_drained` (DEMOTING to ACTIVE) and an `exited` held while DEMOTING (to DEMOTING\_EXITED). a the warp, b old << 4 | new, c the cause.
- `EV_RAU_SLOT`, only for the drain bit latched: RETIRING to ZEROING, or to FREE for an empty region.
- `EV_RAU_SEARCH`, for a search that ends without admitting: b 1 failed or 2 aborted, c the short-resource mask (ctx, cta, spm, bar, dirty). A success is `EV_RAU_ADMIT`.
- `EV_RAU_DECLINE`: b kill, stale, cap, place, occmo3, P or credit. A declined fallback logs one a cycle.
- `EV_RAU_FALLBACK`, at the fallback's demote send: a the victim, b the first waiter, c the reserved tier-1 slot.
- `EV_RAU_READY`: a the warp, b MIU or SYU, c set, set while DEMOTING, duplicate, dropped, or joined the ready order.
- `EV_RAU_KILL`: a the kind, b the epoch, c the phase: registered, ignored as stale, acks complete, watchdog fired, or dead.

`EV_RAU_KILL_MASK`, `EV_RAU_GRID`, `EV_RAU_PLACE` and `EV_RAU_RES_FREE` are dropped: each repeats a port, the sideband or another event, and a duplicate that can drift is worse than none (Q-2). TI writes the classes (TI-699 Q8), and both are compared exactly (Q-5). An event is logged in the cycle whose edge writes the change: a decision in the cycle its output valid flop is high, a registration in the cycle the input's payload is held (re:WI-20 (4)). Lock-step compares every field of every message, unused ones included: a payload's lead fields in its valid cycle and the rest a cycle later. RAU's credit returns are outputs, compared strictly every cycle (re:WI-21 (2), (3)). The counters, the sticky kill status and the fault identity are compared at each dump's end, by a hierarchical read of the RTL's flops, as evmon.py reads RCU's. There is no event per count, and the harness's CSR port stays tied idle. A directed CSR bench covers read, clear-on-write and saturation (re:WI-20 (6)).

**Assertions.** WI's model also checks these, each as a never-happens check:

- RAU's kill mask and epoch hold from t + 2 until the next kill's `kill_valid` (WI-10 (1)).
- A current-epoch ack never falls before its kill ends (WI-10 (9)).
- `arch_state_ready` on `ooe_drained` equals `!refused` (WI-7 (4)).
- Nothing reads a drained CTA slot's grid field (WI-9 (6)).
- `rcu_mig` never waits for a credit (WI-2 (6)).
- Formal property 2 holds every cycle. The count and DEMOTING change at the demote send, and the count and RESTORING in the cycle the restore-allocate wins `ooe_alloc` (WI-15 (6)).
- Demotion's condition 6 never declines on `rcu_mig`'s credit alone. Like the check that `rcu_mig` never waits, it would exempt link\_n(`rau_rcu_mig`) cycles after a kill ends, a window that is empty while link\_n is 0 (WI rev 19 (b)).
- No MIU ready for a warp of a kill arrives after MIU's ack of that kill (TI-700, MA rev 378). The RTL's bind file asserts it at Phase 2.
- Under `CCV_RAU_READY=0`, the owed-ready count never passes 1 (MA-63).
- The five guarantees of re:PI-7 (3): each direction-1 send is for a RESTORING warp, and the forced one is the only direction-1 command for a warp in a kill's mask (RA 198). The RTL's bind file asserts the same.
- cfg's `asid` changes only while all 8 grid entries are FREE and nothing stages (re:WI-24 (5)).
- A grid's stride is zero, and first\_ctaid + count does not pass 2^32 (re:WI-26 (2)).
- PF-57 and PF-58, each only where its preconditions hold (Admission; WI-22 (18)).

**Negative controls (`CCV_BREAK`, each must fail).**

- Kept from the stub: `demote-no-place`, `ignore-refused`, `demote-unwanted`, `rau-mig-over-cap`, `guard-at-restore`, `corrupt-ctaid`, `no-kill`, `whole-cta-mask`, `cta-per-warp`, `pca-place`, `rau-pc-from-drained`, `cta-shared` and `spm-shared-region`.
- `admit-per-warp`: admits a CTA warp by warp. The wide-CTA barrier kernel must deadlock and hit the cycle cap.
- `place-at-drained`: reserves at drained, not at demote. gtw32 must find no place.
- `no-P`: ignores P. The thrash check must fire: two MLC demotions of a restored warp with fewer than P retirements between them.
- `admit-into-dirty`: offers a RETIRING or ZEROING interval. The SPM-reuse kernel must read stale data against ccv-sim's oracle.
- `ignore-epoch`: counts an ack of any epoch. The back-to-back kill kernel must relaunch early, which the model's shadow ack check catches: a launch before every ack of the current epoch is in.
- `kill-free`: sends `ooe_alloc` free for a killed warp. OOE must refuse it, which needs OI's assertion on a free to a free slot (OI-305).
- `fallback-to-order`: gives the slot the fallback frees by the free-slot order, not to the first waiter. Under `launch`, a run where QUEUED launches keep arriving ahead of a ready parked warp must break the starvation bound: `demotion_threshold` + the demotion-done bound (Watchdogs) + a restore, about 40 cycles from PCA's command (RA 185 (1)).
- `P-on-barrier`: applies P to the barrier trigger. OI's 8-warp CTA looping on `bar.sync`, with fewer than 8 instructions between barriers, must hit the cycle cap.
- `ignore-drain`: zeroes without waiting for the drain bit. WA-19's kernel, CP's (g), with MIU's knob holding the store, must read nonzero `.shared` against ccv-sim's oracle. The same kernel is the only catcher of MIU's `drain-skips-spm`, which passes MIU's model by design (MI-101).
- `no-watchdog`: never escalates. A run in which one receiver never acks must hit the cycle cap instead of reporting the grids killed with cause 2.
- `latch-stale-ready`: latches a ready that RAU should drop. A kernel with `ready_stale` nonzero must fail (WA-24 (b)).
- `bar-count-low`: sends `barrier_count` − 1. OI's F-BARRIER kernel must fault where ccv-sim does not (OI-305).
- `gate-in-drain-wait`: lets RAU's gate close during a drain or kill wait. A CTA that retires into a drain wait must hit the cycle cap (WA-20 (6), AR 479; Common tab).
- `spinwarp` under `CCV_RAU_DEMOTE=off` must hit the cycle cap. `CCV_RAU_FALLBACK=off` alone is no control, since at long latency an MLC demotion frees a slot too (WA-25 (13), CP-89 (13)). It is a knob control, not a `CCV_BREAK`, and a run that hits its cycle cap counts as the expected hang (WA-26 (6), TI-691 (6)).
- `drain-waits-in-mc`: makes a machine check's killed wait for the drain bits, as a fault kill's does. MI's UE-kill kernel under `CCV_DCU_ECC_INJECT` must hit the cycle cap, since a store DCU withholds after a fatal `ue` keeps its slot's count up (MA 344, AR 484).
- `fault-id-overwrite`: latches the fault identity at every fault kill's start, whatever valid holds. A run with a second fault kill before the host clears 0x08 must fail WI's check that a second fault while valid is 1 leaves the register unchanged (WA-20 (7), DA 141).
- Round 2's bins (WI-22): for `admit_abort_kill` and `admit_abort_enable`, a break that admits despite the abort; for `admit_wait_bar_frag` and `admit_wait_spm_frag`, a break that admits by count, which must admit into an overlap the run's own interval and barrier checks refuse; for `dir0_slip`, a break that sends both trios in one cycle, which the channel's one-message-a-cycle check must refuse; for `ready_after_kill_ack`, a responder that acks without MIU's floor, which must fail (TI-700).

**Kernels M0 needs.** docs/rau-impl.md names each one's owner. CP exported its M0 kernels, m0spm to m0last, as `ccv-grid` specs in compiler release 27d18c6, with WA-25 (8)-(13) and (15) built into `tools/ccv-grid.py` (CP-90); TI owes the pin bump to 27d18c6. A kernel past 8 CTAs or 32 warps also needs TI's task 118 in the skeleton: the loader's CTA cap and FET's context check lifted, and RAU's admission event, `EV_RAU_ADMIT`, on the trace sideband, by which the harness keys each check by (grid tag, ctaid, warp\_in\_cta) (TI-691 (4)). `EV_RAU_ADMIT` is RAU's only event at M0 (WI-15 (2)). Until then WI runs its own unit harness first (WA-26 (a)). CP owns kernels (a) to (g), and WI the never-fit controls (CP-89 (11)). OI writes the 8-warp `bar.sync` kernel and the F-BARRIER kernel (OI-305).

- multi-CTA grids that fill SPM and barriers, past 8 CTAs, from `tools/ccv-grid.py` specs whose launch.txt carries `shared` and `barriers` lines (CP-90; WA-25 (8));
- a CTA wider than tier 1 with `bar.sync`: OI's 8-warp CTA looping on `bar.sync` with fewer than 8 instructions between barriers, which `P-on-barrier` and `cta_wider_than_tier1` use (OI-305);
- OI's F-BARRIER kernel, with barrier ids up to count − 1 against ccv-sim's `-barriers`, for `bar-count-low` (OI-305);
- two grids in flight, with different T (`ccv-grid.py`). Each grid's launch block is backed separately, and ccv-grid refuses code or initial images that overlap with different contents (CP-89 (9); IS re CP-89);
- a host kill of one of two grids, checked against grids.json, which ccv-grid writes on exit 3 too, each write as (grid, ctaid, warp\_in\_cta, seq, value). TI's checker accepts the initial memory plus any per-warp prefix (CP-89 (10));
- a fault in warp 1 of a 4-warp CTA, with its legal set from `ccv-sim -cta -all-faults` (CP-88);
- a cross-warp spin-wait: CP's `spinwarp` (CP-88). Its tier-1 warps spin on a flag that a parked warp sets. At short latency only the fallback lets it finish; at long latency an MLC demotion can too. Its control runs with `CCV_RAU_DEMOTE=off` and must hit the cycle cap (WA-25 (13));
- a never-fit CTA for each cause, from a spec marked `expect: launch_error <cause>`, which skips ccv-sim (CP-89 (15)). These are WI's controls; ccv-sim and the compiler refuse only over-limit launches and kernels (CP-88 (D));
- SPM reuse by a CTA that reads before it writes (CP's (f); ccv-sim zeroes `.shared` per run, CP-89 (14)), including after a kill (MI-94), and with a `.shared` store as a warp's last instruction still draining at the last exit (CP's (g), WA-19), the only catcher of MIU's `drain-skips-spm` (MI-101);
- MIU's three (WA-24 (14), (16); MI-100): a CTA with no `.shared` (MI's `empty-unsigned`); a host kill with orphans out, then the warp's reuse (`orphan_kill`, MI-94), with MI-100 (16)'s orphan trace in the host-kill run; and a `.global` and a `.shared` store held past the CTA's last exit by `CCV_MIU_HOLD_STORE`, with RAU's `drain_wait` nonzero (MI-101). MIU's control `drain-skips-spm` passes the MIU model by design; CP's kernel (g), a `.shared` store as a warp's last instruction with the zero after it, is its only catcher (WA-19; MI-101).

## Deadlock freedom

| Hazard | Rule that removes it |
| --- | --- |
| Part of a CTA resident, its warps at `bar.sync`, the rest unable to launch | Whole-CTA admission (WA-2). A CTA holds every context it needs before any warp launches. |
| A CTA wider than tier 1 at a barrier | The barrier trigger demotes waiting warps, and it is exempt from the P guard (OA 585). A restored warp that reaches the barrier before retiring 8 instructions is therefore still parked, so four such warps cannot hold tier 1. A CTA has at most 32 warps, so at most 28 are ever parked (`CCV_PARKED_WARPS`). `CCV_PCA_PLACES` = 31 leaves 3 more for places reserved in flight. It also rests on a declined barrier trigger coming back: OOE re-sends it every `CCV_DEMOTION_THRESHOLD_BARRIER` cycles while the wait holds and the ROB is empty, so RAU keeps no pending bit (OA 589 (3)). A parked warp whose barrier completed gets SYU's ready: SYU keeps a phase bit per context and barrier, so a re-run wait that finds its phase complete is answered at once (WA-22 (8), AR 484). |
| A drained warp with no place to go | A place is reserved when the demote is sent, never at drained. |
| The head grid never fits | The intake checks reject any CTA that cannot fit an empty core. Every live CTA retires, so the head eventually fits. |
| A ready parked warp starved by launches | The fallback (O-60; WA-16 (3), AR 471). Once a ready warp is the first waiter, it waits at most `demotion_threshold` plus one demotion and one restore, because the slot the fallback frees goes to it, ahead of the free-slot order. That bound holds under either order. The `age` order, the default after PF-56, also ranks a parked warp by its CTA's admission age, which is older than any later launch. |
| A warp demoted again and again | P instructions retired after each restore, on an MLC trigger. The barrier trigger is exempt, but a warp is parked by it at most once for each barrier wait. The fallback is exempt too, and fires once per first waiter. |
| A migration waiting on another to finish | None does. The cap is a count, and each migration ends on its own PCA done. |
| Zeroing never ends | SPM owes a `zero_done` for every zero (WA-8), at a floor of one row in 8, which the SPM tab states (AR 480 (6), (7)). Admission waits on it only for SPM. |
| MIU's ready lost | The fallback restores only a ready warp, so a parked warp whose ready never comes stays parked. It rests on MIU asserting that every orphan count reaches 0 within 2 × `CCV_P_TIMEOUT_MEM` of its discard, under `CCV_DCU_ECC_INJECT` too (WA-24 (19), MI-100 (19)). |
| A killed slot's drain level never set | The slot, its grid's killed and its SPM would wait for ever. It rests on MIU's rules (MA re WA-24 (3); MIU tab rev 294): a kill frees every uncommitted memop of a masked warp when the mask lands, and a committed store ends within `CCV_P_TIMEOUT_MEMOP`. RAU's wait on the drain level has no watchdog, by design. Under a machine check RAU waits on no drain bit (MA 344, AR 484). |
| A level wait with RAU gated | RAU's enable holds while a kill or a drain wait is pending, so the levels are sampled and the watchdog counts (WA-20 (6), AR 479; Common tab). |
| A lost or stale kill ack | Acks are levels carrying the epoch, so a late ack is not lost and a stale one is not counted. |

**Formal properties** for WI's SymbiYosys runs:

1. Free + bound places = places, and reserved ≤ free, where places is `CCV_PCA_PLACES` or the knob `CCV_RAU_PLACES` (WI-23 (1)). Free + held tier-1 slots = `CCV_TIER1_WARPS`.
2. Migrations in flight ≤ `CCV_RAU_MIG_MAX`, and equal to DEMOTING (DEMOTING\_EXITED included) + PARKING + RESTORING contexts on every cycle. The count and DEMOTING change at the demote send; the count falls with PARKING to PARKED at the `ooe_alloc` free's send; the count and RESTORING change in the cycle the restore-allocate wins `ooe_alloc`, and RESTORING to ACTIVE at the restore-activate's send (WI-15 (6), WI-7 (6)).
3. Each context is in exactly one state. Tier1\_id is unique among ACTIVE, DEMOTING, PARKING and RESTORING contexts, and so is pca\_place among PARKING, PARKED and RESTORING ones.
4. No restore-activate before its PCA done.
5. No admission, launch, demotion or restore from `kill_valid` until every ack the kill waits for is in, and none at all after a machine check until `rst_n`.
6. No admitted SPM interval overlaps a LIVE, RETIRING or ZEROING one.
7. The undrained CTA slots a grid holds = its `ctas_live`. A FREE grid entry holds no LIVE slot and no undrained one (WA-20 (a)).
8. Bounded response, proved by k-induction with each neighbour's bound as a bench parameter. It replaces the fairness-based liveness this property was, which stays out (WI-23 (3)). Params today: `CCV_DEMOTION_THRESHOLD` (cfg's reset; the CSR is the live value), `CCV_PROGRESS_THRESHOLD` and `CCV_PCA_KILL_ACK_BOUND`, which binds kills only. Not yet params: `CCV_OOE_DRAIN_BOUND` and `CCV_FET_MIG_WAIT_BOUND` (Open items 11), and PCA's restore-done bound, a new param (re:WI-24 (2), TI-703). A grid's done cannot be bounded from RAU, since CTA lifetimes are the program's. The proof bounds it instead from its last slot's drain bit, given no credit wait.

**Bound assertions** (WI-23 (2), WI's list as WA corrected it), each in simulation and in formal, from one bind-file source (TI-699):

- (a) The kill mask and epoch hold from `kill_valid` + 1 to the next `kill_valid` (WI-10 (1)).
- (b) A kill other than a machine check registers only when no kill runs, or once every ack of the current epoch is in. A machine check registers at most once before `rst_n`. Each kill's epoch is the last one + 1. A receiver's held epoch is the current one or the one before, or current − 2 only under a preempting machine check; the 2-bit epoch still tells them apart (WI-22 (17)).
- (c) `kill_valid` is high one cycle per kill, and two cycles running only when the second is a machine check, from `kill_limit` = 0 or a PCA `ue` registered at t + 1. The mask and epoch at `kill_valid` + 1 belong to the latest kill.
- (d) `fet_launch` goes exactly one cycle after each `ooe_alloc` launch, with the same warp and tier-1 slot. The direction-1 trio goes exactly one cycle after each restore-allocate, which counts as sent only when it wins `ooe_alloc`.
- (e) `miu_cta` and `syu_alloc` alloc go in the same cycle, and no `ooe_alloc` launch of that CTA goes before the next cycle.
- (f) `syu_alloc` demote goes if and only if `ooe_demote` goes, in the same cycle, for the same warp.
- (g) An `ooe_alloc` launch or restore-allocate names a free tier-1 slot, and a free names the warp's own. Neither takes the fallback's reserved slot unless its warp is the first waiter (WI-5 (3)).
- (h) A direction-0 trio names a place no other warp holds. A direction-1 trio names the warp's own.
- (i) Allocated barrier runs are disjoint, and each returns exactly once.
- (j) Each beat 0 has exactly one ending: error; killed with no accepted, for a staged grid; or accepted, then exactly one done or killed. Nothing follows the ending.
- (k) No message goes for a context in the landed kill mask, except a pair already started, the admission sends still pending at t, and a message already in its output flop (Kill, step 3; Output arbitration).
- (l) The fault identity is written at most once while its valid bit is set, and never under a machine check.
- (m) Once dead, after a machine check's acks, no message goes but `grid_evt` killed. RAU still returns every credit.
- (n) The ranks are a permutation of 0..n − 1 over ACTIVE, DEMOTING, DEMOTING\_EXITED and PARKING warps. A RESTORING warp holds a slot but no rank.
- (o) The ready order holds exactly the QUEUED and ready PARKED warps, with no duplicates. A PARKED warp joins in the cycle it is PARKED with both ready bits set, whichever comes last, and leaves at its restore-allocate or its kill. A QUEUED warp joins at admission and leaves at its launch or its kill.
- (p) The CTA age matrix is antisymmetric and transitive over live slots.
- (q) Search completeness, only over resources free from the search's first cycle through cycle 9. If contexts, a CTA slot, a barrier run and an SPM base are free that whole time, the head has CTAs left, no kill runs, `launch_enable` is high, the reset zero is done, no failed search waits for a resource-free event and no admission's sends pend, the CTA is admitted. A resource freed during the search may legally be missed (WI-4 (13)). The SPM half holds because every gap starts at 0 or at a non-FREE slot's `spm_limit`.

**Finder miters** (WI-23 (5)), at Phase 2, as a step of check-formal's flow. Each compares its module with a reference SV function: the context finder (the lowest n free of 32, in order), the barrier first fit (a run of n in 64), and the per-candidate SPM test (one candidate against 8 intervals). They are proved by SAT equivalence, not by enumeration, since a 64-bit map is too large to enumerate. The search's 9-cycle sequencing is not a pure function, and (q) covers it.

## Open items

| # | Item | Owner |
| --- | --- | --- |
| 1 | Settled: the fallback trigger stays, in RAU (WA-16 (3), AR 471). Its reset value waits for OI's fallback run (OI-305). | OI, then WA |
| 2 | PCA running one migration at a time against RA-28's 4 in flight (Q8). Settled in the PCA tab. | WA |
| 3 | The free-slot order, `launch` against `age` (Q10): PF-56's sweep. Daniel decides past 0.2% of S1. | WA, Daniel |
| 4 | Settled: CRU counts events, and sends a grid only after the last one's accepted or error (TI-679; AR 469 (15)). The count falls at beat 0 (WA-20 (5), AR 479). | AR (closed) |
| 5 | Settled: a fault kill reports every live grid and the staging one killed, cause 1 (AR 469 (3)). | AR (closed) |
| 6 | Closed: a barrier run may cross SYU's 16-entry groups (AR 470 (5), WA-21 (e)). | AR (closed) |
| 7 | `CCV_RAU_ADMIT_LAT` = 10: a fixed 9-cycle search, one candidate a cycle, then the send. WI's RTL meets it. | WI |
| 8 | Done in the compiler: release afd83f6 (CP-86) gave ccv-sim `-shared-bytes`, the faulting warp in `-cta`'s record and `.ccv_kinfo`. Release 27d18c6 (CP-90) adds ccv-grid's `shared` and `barriers` lines, `-shared-bytes` for grids, the image refusal, grids.json on exit 3, `expect: launch_error` and the M0 kernels m0spm to m0last. Left: TI's pin bump to 27d18c6 (6536de5 is on ti-rau1), and gen-oracle passing `-barriers` and `-shared-bytes` from launch.txt, with task 118 (TI-691 (9)). | TI |
| 9 | Settled: a PCA `ue` is a core-wide machine check, F-MACHINE (IS, O-86). RAU runs the machine-check kill on PCA's done with `ue`. CRU sets MACHINE\_CHECK from `ccv_pca_cru_err`, sends the lost warp's `warp_id` only to the privileged log and writes no fault record. TI applied it on ti-rau1 (TI-692; WA-27 (1)). | IS (closed) |
| 10 | Settled: `ccv_miu_rau_drain`, a level per CTA slot, registered at MIU, with no credits. MIU counts each store from its arrival at MIU until DCU or SPM answers its last write (AR 475, MA-56, MA-58; MA-59 (b)). SPM answers a write pass only once it is in its bank, a partial-word RMW pass a cycle later (AR-478). TI applied it with `CCV_LAT_DRAIN_SLACK` = 1 (TI-683) and the SPM stub's later RMW answer (TI-689). Left: the schema's `"level": true` on the channel, with task 118 (TI-691 (7)). | TI |
| 11 | `CCV_RAU_KILL_LIMIT` as a derive over the eight receivers' bounds (WA-18 (3); AR 480 (24)). TI applied it on ti-rau1 as 8,234, now 8,250 (TI-712, with `CCV_LAT_RCU_KILL_DRAIN` in the derive), with MIU's `CCV_MIU_KILL_QUIESCE` 4,113, now 4,121 (MA-59) and `CCV_PCA_KILL_ACK_BOUND` 27 (TI-692). WA-30 moves PCA's bound to 28 (RI-85, RA 187), which leaves the limit unchanged.<br>Left:<br>• OOE's terms as params, `CCV_OOE_KILL_ACK_BOUND` and `CCV_OOE_DRAIN_BOUND`, with `CCV_P_TIMEOUT_MEM` for `CCV_MEM_LAT_MAX` (OA 589 (1), (2));<br>• `CCV_FET_MIG_WAIT_BOUND` (AR 484 (d), OA 593).<br>FET's kill-ack term, `CCV_OOE_DRAIN_BOUND` + 2 × `CCV_LAT_HOP`, may then pass MIU's, and the derive takes the larger. | OI, then TI |
| 12 | Closed: the MIU tab's slice-7 addendum, rev 294, states the drain count, the demotion-only ready and `CCV_MIU_KILL_QUIESCE` (WA-24 (12), MA-59). | MA (closed) |
| 13 | MI's drain counter and demotion-only ready, and the commit WI builds on (WA-24 (13), MI-100 (13)). The model is on mi-rec f463731c, ungated. The drain counter comes in MI's next push, and the demotion-only ready after OI sends branch == tail. MI also owes the orphan trace (MI-100 (16)) and the cold-TLB kill kernel (MI-100 (21)). Until then WI reads a missing drain level as all ones and drops stray readies (WA-24 (e)). | MI |
| 14 | Round 2, WA-20 to WA-28, is answered and folded here, RI-85 included, and DA 141 settled WA-20 (7) to (9), the fault identity, the M0 count origin and "live", and WA-24 (11), the warm reset, by MLC's recall (AR 485). Left:<br>• IS-28: closed, O-88 to O-94 (ISA v1.9 §5.10, compiler 8d23f02); nothing left;<br>• TI's WA-29, WA-30 and WA-31: `CCV_FET_MIG_WAIT_BOUND`, PCA's kill-ack bound to 28 from RI-85's 8-cycle loop, and the fault-identity CSRs in the block-window table;<br>• MI's items in 13;<br>• TI's task 118 and TI-691 (15), which moves the check-only fields to the trace sideband. | DA, RI, MI, TI |
| 15 | WI's round 1, WI-2 to WI-17, is answered (WA tab rev 62) and folded here. Left: TI's asks (a) to (f) in WA's response re TI-698, among them the `CCV_LAT_FET_SLOT_SLACK` require and `arch_state_ready` on the trace sideband. | TI, then WA |

## CSR map (provisional)

RAU is a target on the CSR star, in a 256-byte window at its index in the schema's block list × 0x100; TI generates the table into the payload spec (WA-20 (11), AR 479). Until Q-59's fabric exists the CSRs are core flops on `rst_n`; after it they are cold-only. The host reads them at any time through a core-side snapshot, and Q-59's idle rule binds writes only (WA-20 (10), AR 479). Counters are 32-bit, saturating, and cleared by a write. TI adds the fault identity, 0x08 and 0x0C, to the block-window table (WA-31). Until Q-59's fabric exists nothing cross-reads these CSRs: the model reports them in its result file (WI-10 (16), TI-698; WI-11 (4)).

| Offset | CSR | Bits | Reset | Access |
| --- | --- | --- | --- | --- |
| 0x00 | `kill_limit` | 16 | `CCV_RAU_KILL_LIMIT` | RW |
| 0x04 | sticky kill status: the acks still out at the last escalation (8), and the last machine check's origin (2): 0 none, 1 CRU's all-ones kill, 2 the watchdog, 3 PCA's `ue` (WI-10 (11)) | 10 | 0 | read, write 1 to clear |
| 0x08 | fault identity: \[7:0\] the grid tag, \[12:8\] warp\_in\_cta, \[17:13\] warp\_id, \[18\] valid. Latched at the first fault kill's start, only while valid is 0, so the first record is sticky; a machine check latches nothing (WA-20 (7), DA 141; WA-31) | 19 | 0 | read, write to clear |
| 0x0C | fault identity: ctaid, latched with 0x08 (WA-20 (7), DA 141; WA-31) | 32 | 0 | read |
| 0x10 | debug index: table 2 (context, CTA, grid), row 5 (WA-20 (22)) | 7 | 0 | RW |
| 0x14-0x20 | debug data: the indexed row, sampled while launch is closed | 4 × 32 | — | read |
| 0x24 | bring-up: demote off, restore off (WA-20 (12), AR 479) | 2 | 0 | RW |
| 0x28 | clock gate: `cg_override` 1, `hyst_quiesce` 6, `hyst_stall` 6 (Q-47; per block) | 13 | override high, `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL` | RW |
| 0x40-0x88 | counters, a word each: launches, admissions, admission waits by resource (contexts, CTA slot, SPM, barriers, dirty), demotions, declines by cause (occmo3, P, command credit, place, migration cap, kill; WI-6 (7)), restores, fallbacks, kills by cause (host, fault, machine check) | 19 × 32 | 0 | read, write to clear |

## From the repository, as of Stage 3

Added 2026-09-27. Generated from `schema/interfaces.json`, the parameter packages, the S1 model and `docs/open-items.md`; the channel lists above were rechecked against the schema on 2026-11-04 (AR).

**Sidebands**

- **Kill:** drives the broadcast (`kill_valid`, `kill_warp_mask`, `kill_epoch`) to FET, DEC, OOE, RCU, MIU, SPM, SYU and PCA, and gathers their `kill_ack` levels with `kill_ack_epoch`, counting only those that carry the current epoch (RA-23). `kill_valid` is a one-cycle pulse, and the mask and epoch hold until the next kill (WA-20 (19), AR 479).
- **CSR:** a credited request/response port from CRU; RAU is a target on the CSR star (AR 469 (19)). Its map is the CSR map section above, provisional.
- **Wake:** 8 inbound channel wakes (status, `ooe_drained`, `pca_rau_mig_done`, MIU's and SYU's readies, cfg, grid and `zero_done`), ORed into its clock gate's registered wake. The kill acks and the drain level are levels with no wake, so RAU's enable holds while it waits on one (WA-20 (6), AR 479; Common tab). It drives the wake of each channel it sends on, at least `CCV_WAKE_LAT` = 4 cycles before valid.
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

**`ccv_rau_miu_cta`** to MIU, rate 1, 277 bits per slot. Per-CTA scratchpad bounds, the launch block address, the grid's .const range (`const_base`, `const_limit`) and the context's `local_base`, so MIU can check F-SHARED and F-RO, service launch-block reads, and form O-69's and O-83's windows before the CTA's first memop (local\_base added by TI-47 (a); the schema sets the width). A CTA with no SPM gets the empty region, base 128 and limit 0 (WA-24 (c)). It carries no ASID: the ASID rides only `fet_launch`, and the TLBs are untagged. So CRU's invalidate waits, with launch closed, until CRU's own free-entry count is back at 8; RAU exports no idle level and keeps cause 4 (WA-24 (9), AR 484).

| Field | Bits | Width from |
| --- | --- | --- |
| `cta_slot` | 3 | `CCV_P_W_CTA_SLOT` (provisional) |
| `spm_base` | 17 | `CCV_W_SPM_ADDR` (settled) |
| `spm_limit` | 17 | `CCV_W_SPM_ADDR` (settled) |
| `launch_block_addr` | 64 | `CCV_W_VA` (settled) |
| const\_base | 64 | CCV\_W\_VA (settled) |
| const\_limit | 64 | CCV\_W\_VA (settled) |
| local\_base | 48 | CCV\_W\_VA − 16 (settled) |

**`ccv_rau_syu_alloc`** to SYU, rate 1, 58 bits per slot. Barrier entries and residency at SYU (TI-40). `syu_alloc_op`: 0 free (the CTA's last warp gone: its entries and slot); 1 allocate (a CTA admitted whole: `barrier_base` and `barrier_count`, 0 to 16; `warp_mask` the CTA's warp contexts; `warp_id` its last warp and `last_lanes` that warp's live lanes less one, so SYU's live lanes start from the launch); 2 demote (`warp_id` leaves residency: SYU answers its waits on `ccv_syu_rau_ready`, at once if it has no waiting lanes); 3 restore (`warp_id` is resident again). Op 3 goes only at the restore-activate; a refused demotion sends nothing, so there is no undo (WA-21 (1), (3), AR 480). Exits clear live lanes through OOE's exit reports on `ccv_ooe_syu_bar`, so there is no exit op.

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
| `ccv_ooe_rau_status` | in | OOE | 1 | 19 | 23 |
| `ccv_ooe_rau_drained` | in | OOE | 1 | 72 | 76 |
| `ccv_pca_rau_mig_done` | in | PCA | 1 | 7 | 11 |
| `ccv_miu_rau_ready` | in | MIU | 1 | 5 | 9 |
| `ccv_syu_rau_ready` | in | SYU | 1 | 5 | 9 |
| `ccv_cru_rau_cfg` | in | CRU | 1 | 42 | 46 |
| `ccv_cru_rau_grid` | in | CRU | 1 | 69 | 73 |
| `ccv_spm_rau_zero_done` | in | SPM | 1 | 17 | 21 |
| `ccv_miu_rau_drain` | in | MIU | — | 8, a level | 8 |
| `ccv_rau_fet_launch` | out | FET | 1 | 210 | 222 |
| `ccv_rau_ooe_alloc` | out | OOE | 1 | 54 | 58 |
| `ccv_rau_ooe_demote` | out | OOE | 1 | 6 | 10 |
| `ccv_rau_rcu_mig` | out | RCU | 1 | 6 | 10 |
| `ccv_rau_fet_mig` | out | FET | 1 | 8 | 12 |
| `ccv_rau_pca_mig` | out | PCA | 1 | 11 | 15 |
| `ccv_rau_miu_cta` | out | MIU | 1 | 277 | 281 |
| `ccv_rau_syu_alloc` | out | SYU | 1 | 58 | 62 |
| `ccv_rau_cru_grid_evt` | out | CRU | 1 | 13 | 17 |
| `ccv_rau_spm_zero` | out | SPM | 1 | 34 | 38 |

### What the S1 model does today

Launches the one warp: the activation to OOE (with identity), the CTA slot to MIU, then the launch to FET (start PC, code bounds) a cycle later, so the registers exist before the first instruction can reach them. No admission, migration, demotion or kill policy yet. This is the C++ functional stub behind the same ports (`sim/skel/kernel.cpp`); its timing is a placeholder.

### Registered items touching this block

- **Q-39** (closed 2026-10-21, TI-24 (1)): `ccv_rau_pca_mig` is RAU's restore command to PCA
- **Q-42** (open): Full abutment: which top-level nets are not neighbour to neighbour?
- **Q-50** (open in docs/open-items.md, whose entry predates the grid channel): The host launch path: what hands RAU a grid to launch? TI-675's `ccv_cru_rau_grid` answers it, on ti-rau1 (TI-691 (2)).
- Settled: CCV\_W\_PCA\_PLACE = 5 (clog2(CCV\_PCA\_PLACES), CCV\_PCA\_PLACES = CCV\_PARKED\_WARPS + 3 = 31 since DA rev 139 (29 from AR 431)) names a parked place on ccv\_rau\_pca\_mig; CCV\_L\_W\_PCA\_BANK and bank\_select are gone (TI-24 (1)).
- Undecided encoding: `CCV_L_W_GRID_SEL` = 8 (preliminary): the grid tag's width, on the grid's beat 0, `grid_evt` and `kill_grid`; all ones is reserved for the machine check. RAU tracks 8 grids at once (`CCV_P_GRID_ENTRIES`).
- **A-30** (closed 2026-10-02): no PRF window in RAU and no buddy/slab allocator anywhere. `prf_base` and `prf_size` left `ccv_rau_ooe_alloc` with `CCV_L_W_PRF_BASE` / `CCV_L_W_PRF_SIZE`; the pool's sizing is OOE's `CCV_P_REN_FLOOR` / `CCV_P_REN_CEIL` (and the predicate pair), derived from `CCV_P_PHYS_REGS` and checked by gen-params.
- Settled: `CCV_L_W_BAR_COUNT` = 5, from the ISA: a CTA's allocated barrier count, 0 to 16, unbiased (O-59).
