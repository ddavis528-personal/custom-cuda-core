<!-- design-snapshot url=https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 tab=PCA rev=32 exported=2026-11-30 status=living -->
> **Snapshot: do not edit.** Exported from *CCV per-block architecture specs*, tab *PCA*, at revision 32 on 2026-11-30 ([live doc](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# PCA — parked context array

Block P, ccv\_pca, one instance. The parked context array: banked 1r1w storage of CCV\_PCA\_PLACES = 31 places for at most 28 parked warps (CCV\_PARKED\_WARPS, settled; the three spares are DA rev 139's, after AR 431's one), plus a migration bus. Dumb storage: the policy that parks and restores warps is RAU's.

Arrays (AR 375, under TI-481's macro shape limits; places AR 431). The parked rows, CCV\_PCA\_PLACES = 31 places x 17 rows x 1,024 bits (67.5 KB), are ccv\_common\_sram\_1rw with SECDED, since this is state at rest. A migration moves a row a cycle at most (CCV\_MIGRATION\_CYCLES = 17), which a half-rate SRAM gives only from two banks by row parity: 16 instances (2 banks x 8 column slices of 128 data + 9 check bits), each 137 x 264, every row used (31 x 17 = 527 rows over the two banks; 247 at 29 places), 4.41 KiB each, over the SRAM's 4 KiB minimum (MACRO-1 allows any depth to 4,096). Up to 30 places fit the 256-row depth at no SRAM cost; the 31st adds 8 rows to each instance, about +2.1 KiB in all, +3% of PCA's arrays (AR 464; DA rev 139). A demotion's writes and a restore's reads each alternate banks row by row. RCU moves one demotion and one restore at a time (WA-12 (2)), and the two overlap (Flows, Demotion against restore). The divergence state, 31 x 1,056 bits, is 5 ccv\_common\_rf\_1r1w of 31 x 212 (822 B each), one message a migration each way. The 29th to 31st places are spares: at most CCV\_PARKED\_WARPS = 28 warps are parked, and the spares let RAU demote at full occupancy while the restores they make room for free the next. With one spare, exchanges at 32 warps ran one at a time and w32 reached 9.47 B/cycle; with three, 14.51 (AR 461, AR 464).

**Owner: WA (RAU and PCA architect, DA tab revs 139-140), from rev 28.** PI implements it once Daniel starts PI; PI's handoff is `docs/pca-impl.md`. **Status: model depth (2026-11-30).** Scope and ports were drafted from `schema/interfaces.json` and rechecked against it on 2026-11-04 (AR). The internals below are WA's, built on AR's contracts (1) to (5) and the answers to WA-12 and WA-17. Where this tab and the schema or params disagree, the schema and params win.

## Scope and ports

**In**

| Channel | From | Rate | Bits per slot | Wires | What it carries |
| --- | --- | --- | --- | --- | --- |
| `ccv_rcu_pca_mig` | RCU | 1 | 1034 | 1,038 | Architectural state out to the parked array on demotion, one 1024-bit row per message: rows 0 to 15 GPRs, row 16 the predicate row, sent last. |
| `ccv_fet_pca_mig` | FET | 1 | 1056 | 1,060 | A demoted warp's divergence state, out to the parked array: each lane's PC within the warp's window, the shared upper PC bits, the fairness pointer and counter, and the live mask (IS-17, TI-27). |
| `ccv_rau_pca_mig` | RAU | 1 | 11 | 15 | The migration command: warp, direction and the parked place (pca\_place) RAU allocated. Direction 1 starts a restore (TI-24 (1)). |

**Out**

| Channel | To | Rate | Bits per slot | Wires | What it carries |
| --- | --- | --- | --- | --- | --- |
| `ccv_pca_rcu_mig` | RCU | 1 | 1034 | 1,038 | Architectural state back in on restore, in the same row numbering, addressed by `warp_id` and `mig_row` so RCU writes it without state. |
| `ccv_pca_fet_mig` | FET | 1 | 1056 | 1,060 | A restored warp's divergence state back to FET, in ccv\_fet\_pca\_mig's layout. FET resumes fetch from it. |
| `ccv_pca_rau_mig_done` | RAU | 1 | 6 | 10 | A migration has landed, either way: `direction` 0 a demotion, 1 a restore (A-3). |

Wires count each slot's valid, credit and stall with its payload, times the rate, plus the channel instance's wake; the trace sideband is excluded. A migration moves 17 rows, one per message (16 GPR rows and one predicate row, A-1), and one divergence-state message beside them: about 2.2 KB at 1024 bits a row each way. `CCV_MIGRATION_CYCLES` = 17 budgets it and is derived rather than chosen (A-22): 16 + ceil(`CCV_W_PRED_STATE` / `CCV_W_DATA`), where `CCV_W_PRED_STATE` = 128 is the four predicates of one bit per lane (A-50). If the predicate state grows past a row, `tools/gen-params.py` refuses the old count and names the new one, and `mig_row` (`CCV_W_MIG_ROW`) follows the count. At one swap per \~125 cycles, a demotion and a restore each, the single migration path is busy about 27 percent of the time.

**Sidebands**

- **Kill:** receives the broadcast from RAU and acks once quiesced, not merely stopped (RA-14): it stops sending rows for the killed warps, drops any partial context of theirs, parked or arriving, and acks once every row it sent on their behalf has its credit back. `kill_ack` is a level, held with `kill_ack_epoch` equal to the `kill_epoch` it answers until the next kill clears it (RA-23). Its kill mask covers all 32 warp contexts, parked ones included.
- **CSR:** a credited request/response port from CRU; the clock gate's override and thresholds are among its CSRs (Q-47).
- **Wake:** 3 inbound channel wakes, ORed into its clock gate's registered wake; it drives the wake of each channel it sends on, at least `CCV_WAKE_LAT` = 4 cycles before valid.
- **Clock:** `core_clk` ungated, gated inside by its `ccv_clk_gate`; `clk_gated` out to the checker bank under `CCV_CHECK` only.

## Payloads it drives

Each width comes from its parameter; the tier says whether it is fixed (settled), a placeholder the session sets (provisional), or an encoding never decided (preliminary).

**`ccv_pca_rcu_mig`** to RCU, rate 1, 1034 bits per slot. Architectural state back in on restore, one 1024-bit row per message in the same row numbering as `ccv_rcu_pca_mig` (0 to 15 GPRs, 16 the predicate row), addressed by `warp_id` and `mig_row` so RCU writes it without state. The divergence state returns to FET on `ccv_pca_fet_mig`.

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `mig_row` | 5 | `CCV_W_MIG_ROW` = clog2(`CCV_MIGRATION_CYCLES`) (settled) |
| `row_data` | 1024 | `CCV_W_DATA` (settled) |

**`ccv_pca_fet_mig`** to FET, rate 1, 1056 bits per slot. A restored warp's divergence state back to FET, in `ccv_fet_pca_mig`'s layout: per-lane PCs, the shared upper bits, the fairness pointer and counter, and the live lanes (IS-17, TI-27 (b)). FET resumes fetch from them.

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| lane\_`pcs` | 992 | `CCV_``WARP_LANES × CCV_W_LANE_PC` (settled) |
| `pc_upper` | 16 | `CCV_``W_PC_UPPER` (settled) |
| `fair_ptr` | 5 | CCV\_W\_FAIR\_PTR (settled) |
| `fair_cnt` | 6 | CCV\_W\_FAIR\_CNT (provisional) |
| `live_mask` | 32 | CCV\_W\_LANE\_MASK (settled) |

**`ccv_pca_rau_mig_done`** to RAU, rate 1, 6 bits per slot. A migration has landed, either way. `direction` 0: a demotion; PCA holds every row from RCU and the divergence state from FET for `warp_id`, and RAU may reallocate the warp's slot. `direction` 1: a restore; PCA has sent every row to RCU and every row's credit is back, so RCU has written it (TI-13), and the divergence state has gone to FET, so RAU may activate the warp. One ack from the block that sees both halves, rather than one from each sender (A-3). The restore is commanded on `ccv_rau_pca_mig` with direction 1 (Q-39, closed).

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `direction` | 1 | literal |

## What the S1 model does today

Parks a demoted warp by place: its rows from RCU, its divergence state from FET and RAU's command, in any order, and acks once it holds all three; the rows are whole when the predicate row lands, which RCU sends last (TI-24 (4)). On a restore it sends the rows in ascending order, the predicate row last, and the divergence state to FET, and acks once every row's credit is home (TI-13). A kill drops every killed warp's context, parked or moving. This is the C++ functional stub behind the same ports (`sim/skel/kernel.cpp`); the RTL replaces it at Stage 4.

## Internals, mechanisms, risks

Contracts set before the block's session (AR, 2026-10-21):

1. **Places.** PCA holds `CCV_PCA_PLACES` = `CCV_PARKED_WARPS` + 3 = 31 places. AR 431 (2026-11-28) made one spare; DA rev 139 (2026-11-30) made three. RAU allocates the places and names each by `pca_place` on `ccv_rau_pca_mig`, which also starts a restore (TI-24 (1); Q-39). The banking is PCA's own.
2. **Row count.** On a demotion, the predicate row arrives last on `ccv_rcu_pca_mig` and closes the transfer. PCA records how many rows it holds, for the restore (TI-24 (4)).
3. **Divergence state.** Per parked warp, PCA keeps FET's per-lane PCs (992 bits), the shared upper bits, the fairness pointer and counter, and the live mask: 1,056 bits in all (DA's response IS-17; the field table of `ccv_pca_fet_mig`). This replaces the four PC groups.

(4) Live lanes (AR, 2026-10-22; register TI-27 (b)). Each parked warp also holds FET's 32-bit live mask, received on ccv\_fet\_pca\_mig and returned on ccv\_pca\_fet\_mig: 28 × 32 = 896 bits. A warp demoted after some of its lanes exited comes back with those lanes still exited.

(5) Restore order and depth (AR, 2026-11-03, AR's rev 265; register RA-28 (b), (c), (d)). PCA sends each restore's 17 rows on `ccv_pca_rcu_mig` contiguously, `mig_row` 0 to 16 ascending, and finishes one warp before it starts the next, with its own assertion: RCU's restore FIFO launches only the warp at its head, so an interleaved row could wait on a pairing with no credit left. That FIFO is as deep as the channel's credit, `CCV_CREDIT_DEPTH` = 4 (Q-43). RCU's snapshot says a restore then runs near one row a cycle; WA computes about 4/7 row a cycle from the credit loop, and WA-12 (1) asks RA which to plan on. At most `CCV_RAU_MIG_MAX` = 4 migrations are outstanding at once (RA-28), a bound RAU keeps.

### Structures

| Structure | Size | About |
| --- | --- | --- |
| Row arrays | 16 × `ccv_common_sram_1rw` 264 × 137, half rate, SECDED | 2 banks × 8 column slices; each slice is 128 data + 9 check bits. A row's linear index is L = place × 17 + `mig_row`. Its bank is L mod 2 and its address L / 2. So consecutive rows alternate banks, every place's 17 rows fill 8.5 rows of each bank, and 31 places use 527 of the 528 rows. The address is place × 16 + place + row, an add with no multiplier. |
| Divergence RF | 5 × `ccv_common_rf_1r1w` 31 × 212 | 1,060 bits a place, 1,056 used. Written once per demotion, read once per restore. |
| Context map | 32 × (valid 1, dir 1, place 5, rows 5, div 1, cmd 1) = 448 flops | Per warp: the migration in progress. `rows` counts rows written (demotion) or sent (restore). `div` and `cmd` record that FET's state and RAU's command are in. |
| Place rows | 31 × 5 = 155 flops | The rows each place holds (contract 2). A restore sends exactly that many. |
| Restore queue | 4 × 5-bit warp ids, FIFO | Restore commands wait here while one restore runs (contract 5). Four is RA-28's bound. |
| Row credit | 3 bits | Credits of `ccv_pca_rcu_mig`, up to `CCV_CREDIT_DEPTH` = 4. |
| Bank busy | 2 bits | A half-rate bank accessed in cycle c is busy in c + 1. |
| Kill state | epoch 2, mask 32, state 2 | See Kill. |

### Flows

**Demotion (direction 0).** RAU sends its command to RCU, FET and PCA in the same cycle (RAU tab, Output arbitration). So the command is always on its way when a row arrives, though contract-wise the three inputs may land in any order. PCA takes them as they come:

- A row on `ccv_rcu_pca_mig` whose warp already has its command is written at L(place, `mig_row`) when its bank is free, and its credit goes back.
- A row whose warp has no command yet stays in the channel's receive slot, holding its credit, until the command lands. This cannot deadlock: the command was sent no later than RCU's.
- FET's divergence state is written to the RF by place the cycle it arrives, held one cycle in a staging register if the command is not yet in.
- When the predicate row is written, the divergence state is in and the command is in, PCA records the place's row count, frees the context's map entry and sends `ccv_pca_rau_mig_done` with direction 0.

Rows of different warps do not interleave: RCU has one demotion engine and sends each demotion's rows 0 to 16 before the next (WA-12 (2)). PCA still writes each row by its own warp's place, so it does not depend on that.

**Restore (direction 1).** A restore command joins the restore queue. The queue's head starts when no restore runs:

| Cycle | PCA |
| --- | --- |
| s | reads row 0 of the place, and the divergence RF |
| s + 1 | SRAM data out. The divergence state goes on `ccv_pca_fet_mig`. |
| s + 2 | SECDED corrects. Row 0 goes on `ccv_pca_rcu_mig` with `warp_id` and `mig_row`, using one credit. |
| s + k | row k is read when a credit is free and its bank is free, k = 1 to 16, ascending (contract 5) |
| last credit home + 1 | `ccv_pca_rau_mig_done` with direction 1. The next restore may start in the next cycle; its rows follow back to back, throttled only by credits. |

Credits bound the rate. RCU sends at most 4 rows a credit loop of about 7 cycles (a `CCV_LAT_HOP` each way, RCU's write at A + 2 and its credit at A + 3), about 4/7 row a cycle. So a restore's done reaches RAU about 30 cycles after it starts, and up to about 72 when R holds RCU's write port: 17 rows at 4 a loop, plus the wake (RA 183 (1)). RCU's side is specified in the [CCV RCU Architecture](https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB) doc, RCU's live spec (RA 183 (21)). A restore never interleaves with another (contract 5), and the model asserts it.

**Demotion against restore.** The two banks together give one access a cycle. A demotion's write and a restore's read in the same cycle need opposite banks. When they need the same one, the read goes first (RA's proposal, taken by WA): the restore is on the path to an idle tier-1 slot, while the write can wait in its receive slot, which holds `CCV_CREDIT_DEPTH` rows on credit. The write waits a cycle. Both streams alternate banks row by row, so after one such stall they fall into step and both run near full rate. This is how a demotion and a restore overlap. RCU sends one demotion at a time (WA-12 (2)), so two demotions never share the write stream.

**SECDED.** Each 128-bit slice is checked on every restore read. A single-bit error is corrected and counted in PCA's `ccv_common_err`, whose CE threshold raises `ce_alert` on `ccv_pca_cru_err` (AR 469 (4)). A double-bit error in any slice of a row means the warp's state is lost. PCA sends no row from the bad one on. It pulses `ue` with the warp's `warp_id` on `ccv_pca_cru_err`, for CRU's F-MACHINE record, and sends the restore's done with `ue` = 1. RAU then starts the fault kill instead of the activate (WA-17 (1) and (2), AR 477; TI-683 applied both). The kill returns the credits and frees the place. No scrubbing: a parked row lives about as long as a load miss.

**Reset.** The warm reset is `rst_n` itself (AR 474). At `rst_n`, PCA's credit counters reset together with RCU's and FET's ends (RA 183 (15); WA-17 (5)), and its last acked epoch resets with RAU's epoch. PCA's CSRs, its `ccv_common_err` counters and log, keep their values on the CSR fabric's cold-only reset (Q-59). The parked rows are not reset: every place is free at reset, and a place's rows are read only after a demotion has written them.

**Kill.** On `kill_valid` PCA stops starting rows for warps in the mask. With the mask, a cycle later, it:

- drops each killed warp's map entry, its queued restore and any receive-slot rows, returning their credits. It sets the warp's bit in a dead mask, so a demotion row RCU had already put on the wire is dropped on landing, with its credit returned (RCU stops at a row boundary, but a row whose valid is out still sends its payload). A new command for the warp clears the bit;
- finishes no killed migration and sends no done for one;
- leaves its places as they are, since RAU frees them.

PCA raises `kill_ack` with the epoch once every row it sent for a killed warp has its credit home (RA-14, RA-23). A restore of a surviving warp goes on.

**Clock gating.** Everything but the CSR flops sits behind one enable, kill flops included (AR 473; Common tab). The enable is off while the context map, restore queue and receive slots are empty and no kill is pending. That is the common case: at one swap per \~125 cycles, the migration path is idle about 73% of the time. `kill_valid` ORs into PCA's registered wake. RAU holds the mask and epoch until every ack it waits for, so PCA still finds them when it wakes a cycle later. PCA takes a kill whose epoch differs from the last one it acked.

### Output arbitration

| Channel | Order |
| --- | --- |
| `ccv_pca_rau_mig_done` | One done a cycle. A restore's done goes before a demotion's; the loser waits a cycle in a per-warp pending bit. |
| `ccv_pca_rcu_mig`, `ccv_pca_fet_mig` | One restore at a time, so there is nothing to arbitrate. |

### What the model checks and shows

**Refusals (the model fails the run).** A row whose `mig_row` repeats or skips. A demotion command for a place another warp holds. A restore of a place with no rows. A second command for a warp with a migration in progress. A restore row sent out of order or interleaved. A row sent after a double-bit error in its restore. A done before every credit is home.

**Coverage bins.** `row_before_cmd`, `div_before_rows`, `demote_restore_overlap`, `bank_stall`, `restore_queue_2`, `restore_back_to_back`, `kill_mid_demote`, `kill_mid_restore`, `kill_queued_restore`, `dead_row`, `ecc_corrected`, `ecc_ue_restore`.

**Negative controls (`CCV_BREAK`, each must fail).**

- `pca-interleave`: interleaves two restores' rows, with PCA's own assertion off. RCU's RA-28 (b) assertion must fire (WA-12 (17)).
- `pca-early-done`: sends the restore done before the last credit is home. RAU's restore-activate must race RCU's write, and the oracle must catch it.
- `pca-ecc-off`: flips a parked bit with correction off. The oracle must catch the restored value.
- `pca-kill-early-ack`: acks the kill with a credit still out.

## Open items

| # | Item | Owner |
| --- | --- | --- |
| 1 | RCU moves one demotion and one restore at a time (WA-12 (2)), each credit-bound near 4/7 row a cycle (WA-12 (1)), while RA-28 lets RAU keep 4 migrations in flight; the rest wait in pairing. The demotion and restore streams overlap row by row. Measure whether the queue costs the w16 and w32 targets, in PF-56's sweep (the RAU tab's Q8). | WA |
| 2 | Settled: a double-bit error's path, `ccv_pca_cru_err` and the done's `ue` (WA-17 (1) and (2), AR 477), applied by TI (TI-683). | WA, then TI and AR |
| 3 | Error injection: a CSR that flips a chosen parked bit, for the ECC bins and controls. | WA, PI |
| 4 | Decided by WA: a restore's read wins a bank tie against a demotion's write (Flows, Demotion against restore). The model counts the write's cost in `bank_stall`. | PI |

Closed: Q-39 (TI-24 (1)). `ccv_rau_pca_mig` is the restore command, and `bank_select` and `CCV_L_W_PCA_BANK` are gone. `CCV_L_W_PRED_STATE` became `CCV_W_PRED_STATE` = 128 (A-50). `CCV_L_PC_GROUPS` is gone; per-lane PCs replaced PC groups (IS-17).
