<!-- design-snapshot url=https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 tab=PCA rev=90 exported=2026-12-02 status=living -->
> **Snapshot: do not edit.** Exported from *CCV per-block architecture specs*, tab *PCA*, at revision 90 on 2026-12-02 ([live doc](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# PCA — parked context array

Block P, ccv\_pca, one instance. The parked context array: banked 1r1w storage of CCV\_PCA\_PLACES = 31 places for at most 28 parked warps (CCV\_PARKED\_WARPS, settled; the three spares are DA rev 139's, after AR 431's one), plus a migration bus. Dumb storage: the policy that parks and restores warps is RAU's.

Arrays (AR 375, under TI-481's macro shape limits; places AR 431). The parked rows, CCV\_PCA\_PLACES = 31 places x 17 rows x 1,024 bits (67.5 KB), are ccv\_common\_sram\_1rw with SECDED, since this is state at rest: TI's macro from rtl/macro/, with no wrapper of PCA's own, a black box to check-cg and check-ngd with its read data registered at the macro's output (DA's macro pin timing), and the SECDED from rtl/common (TI-691 (13)). A migration moves a row a cycle at most (CCV\_MIGRATION\_CYCLES = 17), which a half-rate SRAM gives only from two banks by row parity: 16 instances (2 banks x 8 column slices of 128 data + 9 check bits), each 137 x 264, every row used (31 x 17 = 527 rows over the two banks; 247 at 29 places), 4.41 KiB each, over the SRAM's 4 KiB minimum (MACRO-1 allows any depth to 4,096). Up to 30 places fit the 256-row depth at no SRAM cost; the 31st adds 8 rows to each instance, about +2.1 KiB in all, +3% of PCA's arrays (AR 464; DA rev 139). A demotion's writes and a restore's reads each alternate banks row by row. RCU moves one demotion and one restore at a time (WA-12 (2)), and the two overlap at one row a cycle between them (Flows, Demotion against restore). The divergence state, 31 x 1,051 bits (the 1,056-bit message less its `warp_id`, which PCA never stores), is 5 ccv\_common\_rf\_1r1w of 31 x 212 (822 B each, 1,060 bits a place), one message a migration each way. Register files carry no ECC (coding style), so the parked PCs are outside the `ue` path: a flip goes unseen or ends as F-FETCH. AR, as owner of the machine-error system, accepts that for v1 (AR 480 (20), PF-48). PCA's one `ccv_common_err` therefore covers the 16 SRAM instances only, not the 21 arrays the schema doc still names (TI fixes the doc with task 118's batch, TI-691 (14)). The 29th to 31st places are spares: at most CCV\_PARKED\_WARPS = 28 warps are parked, and the spares let RAU demote at full occupancy while the restores they make room for free the next. With one spare, exchanges at 32 warps ran one at a time and w32 reached 9.47 B/cycle; with three, 14.51 (AR 461, AR 464).

**Owner: WA (RAU and PCA architect, DA tab revs 139-140), from rev 28.** PI implements it once Daniel starts PI; PI's handoff is `docs/pca-impl.md`. **Status: model depth (2026-11-30); round 2's answers folded, RI-85 included (2026-12-01); PI's questions folded (2026-12-02), from WA tab revs 72-83.** That fold is re:PI-2's spec gaps (A3, B1 to B3, B7, B8, C4, D2, E1 to E8, F4, G1, G2, H1, H2, I1 to I3), the SRAM frame of re:PI-6 (L2) (a row's valid at s + 3), re:PI-6's other spec gaps (K1, K4, K10, the event list of L4, M1 and M5), AR 494 on reduced-parameter proofs, the kill-ack bound of re:PI-9 (RA 196) and the dead-warp rule of re:PI-7 (WA rev 80; RA 198, AR 493, OA 609). Scope and ports were drafted from `schema/interfaces.json` and rechecked against it on 2026-11-04 (AR). The internals below are WA's. They are built on AR's contracts (1) to (5) and the answers to WA-12 and WA-17. Round 2's own fixes and its answers are folded in: WA-20 to WA-28, and RI-85 with RA 186 and RA 187. Text marked "proposed, WA-n (k)" holds until the owner it names answers. "WA-27 (n), on ti-rau1" marks a change TI-692 has applied on ti-rau1 (b19167ca), which main gets when ti-rau1 lands. Still open for PCA:

- WA-30, open only with TI: RI-85 measured the restore credit loop at 8 cycles, not 7, and RA 187 confirmed it. So `CCV_PCA_KILL_ACK_BOUND` becomes 28, and TI changes ti-rau1's 27. RI answered WA-23 (13) to (20) in RI-85, and RCU's two kill terms (RA 185 (2) and (3), as RA 186 corrects them) are on ri-wa12 until TI's combined gate. Still open there: the 3 × 2 restore table, which PI measures, and TI's gated SV-hosted wake run (RI-85 (20));
- IS-28: closed. Daniel agreed IS's round-2 text (WA tab rev 58), written in ISA v1.9 §5.10 (compiler 8d23f02) as O-88 to O-94; PCA's controls cite those numbers, no longer provisional;
- WA-27 (1) to (7) and (9), applied by TI-692 on ti-rau1 (b19167ca): the ue as a machine check (1), the row channels' class and link\_n require (5), and `CCV_PCA_KILL_ACK_BOUND`'s derive, 27 (6), which WA-30 makes 28; main gets them when ti-rau1 lands;
- TI's task 118, agreed in TI-691: the hooks, per-mask quiet, `CCV_PCA_ECC_INJECT` and the schema docs' fixes;
- the base: TI's branch ti-rau1, now b19167ca with TI-692; PI builds on its tip once it lands (TI-691 (2)).

Where this tab and the schema or params disagree, the schema and params win.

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
| `ccv_pca_rau_mig_done` | RAU | 1 | 7 | 11 | A migration has landed, either way: `direction` 0 a demotion, 1 a restore (A-3). `ue` marks a restore that lost the warp's state to a double-bit error. |
| `ccv_pca_cru_err` | CRU | 1 | 7 | 11 | PCA's machine-error report: `ue`, a pulse naming the lost warp by `warp_id`, and `ce_alert`, a level. |

`ue` on `ccv_pca_rau_mig_done` and the whole of `ccv_pca_cru_err` are TI-683's, on TI's branch ti-rau1, which PI builds on once it lands (TI-691 (2)). Main has the done at 6 bits and no error channel until then. Wires count each slot's valid, credit and stall with its payload, times the rate, plus the channel instance's wake; the trace sideband is excluded. A migration moves 17 rows, one per message (16 GPR rows and one predicate row, A-1), and one divergence-state message beside them: about 2.2 KB at 1024 bits a row each way. `CCV_MIGRATION_CYCLES` = 17 budgets it and is derived rather than chosen (A-22): 16 + ceil(`CCV_W_PRED_STATE` / `CCV_W_DATA`), where `CCV_W_PRED_STATE` = 128 is the four predicates of one bit per lane (A-50). If the predicate state grows past a row, `tools/gen-params.py` refuses the old count and names the new one, and `mig_row` (`CCV_W_MIG_ROW`) follows the count. At one swap per about 125 cycles, a demotion and a restore each, the single migration path is busy about 27 percent of the time.

**Sidebands**

- **Kill:** receives the broadcast from RAU and acks once quiesced, not merely stopped (RA-14): it stops sending rows for the killed warps, drops any partial context of theirs, parked or arriving, and acks once every row it sent on their behalf has its credit back. `kill_ack` is a level, held with `kill_ack_epoch` equal to the `kill_epoch` it answers until the next kill clears it (RA-23). Its kill mask covers all 32 warp contexts, parked ones included.
- **CSR:** a credited request/response port from CRU; the clock gate's override and thresholds are among its CSRs (Q-47). Its `ccv_common_err` holds CE\_COUNT, UE\_COUNT, ERR\_LOG, ERR\_ROW and ERR\_CTRL (the CE threshold and the inject). PCA's own counters count saves, restores, ce and ue: 32-bit, saturating, cleared by a write, in PCA's 256-byte window at its schema block index × 0x100, a table TI generates into the payload spec (AR 479 (11)). A save counts at each demotion done and a restore at each restore done, `ue` ones included, so good restores are restores less `ue` dones; a killed migration counts neither. ce and ue count per slice event, as `ccv_common_err` does (re:PI-2 (G2)). They and the error status reset on rst\_n until Q-59's fabric exists and are cold-only after it, and a host may read them at any time (AR 479 (10)).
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

**`ccv_pca_fet_mig`** to FET, rate 1, 1056 bits per slot. A restored warp's divergence state back to FET, in `ccv_fet_pca_mig`'s layout: per-lane PCs, the shared upper bits, the fairness pointer and counter, and the live lanes (IS-17, TI-27 (b)). FET resumes fetch from them. One beat in v1; five 212-bit beats, matching PCA's register files, stay an option under Q-42's floorplan (AR 480 (19)).

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| lane\_`pcs` | 992 | `CCV_``WARP_LANES × CCV_W_LANE_PC` (settled) |
| `pc_upper` | 16 | `CCV_``W_PC_UPPER` (settled) |
| `fair_ptr` | 5 | CCV\_W\_FAIR\_PTR (settled) |
| `fair_cnt` | 6 | CCV\_W\_FAIR\_CNT (provisional) |
| `live_mask` | 32 | CCV\_W\_LANE\_MASK (settled) |

**`ccv_pca_rau_mig_done`** to RAU, rate 1, 7 bits per slot (TI-683, on ti-rau1; 6 on main until it lands). A migration has landed, either way. `direction` 0: a demotion; PCA holds every row from RCU and the divergence state from FET for `warp_id`, and RAU may reallocate the warp's slot. `direction` 1: a restore; PCA has sent every row to RCU and every row's credit is back, so RCU has written it (TI-13), and the divergence state has gone to FET, so RAU may activate the warp. `ue` (restore only): a double-bit error lost the warp's state; PCA sent no row past the bad one (Flows, SECDED), and RAU runs the machine-check kill in place of the activate (WA-27 (1), on ti-rau1). One ack from the block that sees both halves, rather than one from each sender (A-3). The restore is commanded on `ccv_rau_pca_mig` with direction 1 (Q-39, closed).

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `direction` | 1 | literal |
| `ue` | 1 | literal |

**`ccv_pca_cru_err`** to CRU, rate 1, 7 bits per slot (TI-683, on ti-rau1). PCA's machine-error report, from its one `ccv_common_err` over the 16 SRAM instances. `ue`: a one-cycle pulse with the lost warp's `warp_id`, in the same cycle as the restore's done with `ue` = 1. It sets MACHINE\_CHECK in CRU, core-wide; its warp\_id goes only to the host's privileged log, and CRU writes no fault record (IS's answer to WA-25 (1), O-86; WA-27 (1), on ti-rau1). `ce_alert`: a level, the corrected count at or past ERR\_CTRL's threshold, status only. `warp_id` is 0 when `ue` is clear.

| Field | Bits | Width from |
| --- | --- | --- |
| `ue` | 1 | literal |
| `ce_alert` | 1 | literal |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |

## What the S1 model does today

Parks a demoted warp by place: its rows from RCU, its divergence state from FET and RAU's command, in any order, and acks once it holds all three; the rows are whole when the predicate row lands, which RCU sends last (TI-24 (4)). On a restore it sends the rows in ascending order, the predicate row last, and the divergence state to FET, and acks once every row's credit is home (TI-13). A kill drops every killed warp's context, parked or moving. This is the C++ functional stub behind the same ports (`sim/skel/kernel.cpp`); the RTL replaces it at Stage 4.

## Internals, mechanisms, risks

Contracts set before the block's session (AR, 2026-10-21):

1. **Places.** PCA holds `CCV_PCA_PLACES` = `CCV_PARKED_WARPS` + 3 = 31 places. AR 431 (2026-11-28) made one spare; DA rev 139 (2026-11-30) made three. RAU allocates the places and names each by `pca_place` on `ccv_rau_pca_mig`, which also starts a restore (TI-24 (1); Q-39). The banking is PCA's own.
2. **Row count.** On a demotion, the predicate row arrives last on `ccv_rcu_pca_mig` and closes the transfer. PCA records how many rows it holds, for the restore (TI-24 (4)). RCU always sends all 17 rows, a zero-mapped register as zeros, so the count is always 17: it is a check, not a size. PCA's RTL keeps no per-place count, and the model refuses a demotion that closes with fewer than 17 rows.
3. **Divergence state.** Per parked warp, PCA keeps FET's per-lane PCs (992 bits), the shared upper bits, the fairness pointer and counter, and the live mask: 1,051 bits, the 1,056-bit message less its `warp_id` (DA's response IS-17; the field table of `ccv_pca_fet_mig`). This replaces the four PC groups.

(4) Live lanes (AR, 2026-10-22; register TI-27 (b)). Each parked warp also holds FET's 32-bit live mask, received on ccv\_fet\_pca\_mig and returned on ccv\_pca\_fet\_mig: 31 × 32 = 992 bits, one mask a place. A warp demoted after some of its lanes exited comes back with those lanes still exited.

(5) Restore order and depth (AR, 2026-11-03, AR's rev 265; register RA-28 (b), (c), (d)). PCA sends each restore's 17 rows on `ccv_pca_rcu_mig` contiguously, `mig_row` 0 to 16 ascending. It finishes one warp's rows before it starts the next's, with its own assertion. RCU's restore FIFO launches only the warp at its head, so an interleaved row could wait on a pairing with no credit left. That FIFO is as deep as the channel's credit, `CCV_CREDIT_DEPTH` = 4 (Q-43). RA 183 (1) settled the rate to plan on: 4 rows a credit loop. RI-85 measured the loop at 8 cycles (RA 187), so the rate is about 1/2 row a cycle (Flows, Restore). At most `CCV_RAU_MIG_MAX` = 4 migrations are outstanding at once (RA-28), a bound RAU keeps.

### Structures

| Structure | Size | About |
| --- | --- | --- |
| Row arrays | 16 × `ccv_common_sram_1rw` 264 × 137, half rate, SECDED | 2 banks × 8 column slices; each slice is 128 data + 9 check bits. A row's linear index is L = place × 17 + `mig_row`. Its bank is L mod 2 and its address L / 2. So consecutive rows alternate banks, every place's 17 rows fill 8.5 rows of each bank, and 31 places use 527 of the 528 rows. The address is place × 16 + place + row, an add with no multiplier. |
| Divergence RF | 5 × `ccv_common_rf_1r1w` 31 × 212, no ECC | 1,060 bits a place, 1,051 used: the `ccv_fet_pca_mig` payload less `warp_id`. Written once per demotion, read once per restore. No SECDED, since register files carry none (Arrays). |
| Error unit | one `ccv_common_err`, N = 16 | The 16 SRAM instances' SECDED events, one array each; its registers on the CSR star. |
| Context map | 32 × (valid 1, dir 1, place 5, rows 5, div 1, cmd 1) = 448 flops | Per warp: the migration in progress. `rows` counts rows written (demotion) or sent (restore). `div` and `cmd` record that FET's state and RAU's command are in. |
| Receive buffer | `CCV_CREDIT_DEPTH` × 1,034 = 4,136 flops | `ccv_rcu_pca_mig`'s rows waiting for their command or a free bank, each holding its credit. Its depth is the channel's credit depth. With both PCA ends no\_flop and no link stage it is 4; a boundary flop or a repeater would make it 4 + 2(N + bnd\_rx) against RCU's fixed 4 (held at 4 by a require that link\_n is 0 on both row channels: RA 185 (4); WA-27 (5), on ti-rau1). |
| Divergence staging | 1,056 flops | `ccv_fet_pca_mig`'s message, held until its warp's command lands (Flows, Demotion). The channel's receive slot backs up behind it. |
| Restore skid | 2 × 1,034 flops | Corrected rows read ahead of their credits (Flows, Restore), so a row waits after SECDED rather than before its read. |
| Restore queue | 3 × 5-bit warp ids, FIFO | Restore commands waiting while one restore sends its rows (contract 5). The place comes from the context map. Three suffice at `CCV_RAU_MIG_MAX` = 4: one sending and three queued. A command past them waits in its receive slot on credit. |
| Restore tail | 5 + 3 bits | The restore whose rows are all sent but whose credits are not all home: its warp, and its rows still out. Its done goes when they reach 0, while the next restore sends. |
| Row credit | 3 bits | Credits of `ccv_pca_rcu_mig`, up to `CCV_CREDIT_DEPTH` = 4. |
| Bank busy | 2 bits | A half-rate bank accessed in cycle c is busy in c + 1. |
| Kill state | epoch 2, mask 32, dead mask 32, state 2 | See Kill. |

The per-place row count of contract 2 is gone (155 flops): it is a model check.

### Flows

**Demotion (direction 0).** RAU sends its command to RCU, FET and PCA in the same cycle (RAU tab, Output arbitration). So the command is always on its way when a row arrives, though contract-wise the three inputs may land in any order. PCA takes them as they come:

- A row on `ccv_rcu_pca_mig` whose warp already has its command is written at L(place, `mig_row`) when its bank is free, and its credit goes back. PCA credits at payload + 1 when the bank is free, which keeps RCU's demotion at full rate. That credit leaves PCA from a flop at 0 NGD (AR 442 (2), AR 487): PCA's cr\_dst on this channel is PULSE 1, or PULSE 0 at FLOPPED 0 with its credit\_q, never the from-logic FLOPPED 1 PULSE 0 form. RI's mig\_tb --fullrate holds the demotion's row gap at 1 for a credit at payload + 0 to + 2 at depth 4, and opens it to 2 at + 3 (RI-85 (19)). RI gave no figure for depth 6, and link\_n 0 keeps the depth at 4. That gap of 1 is the best case, not the contract. The contract is RA 202 (2)'s K form: with a credit in hand and PCA not stalled, RCU sends a demotion's next row within K = 4 cycles of the last. That is a gap of at most 3, all from R2 contention under OOE's idle-R rule (OA 590), and at most 1 when the R op does not hold R2; row 16 is never held by R2. PCA's assertion on the row stream takes the K form in place of a gap of at most 1, and a break of it is OOE's contract (RA 202; RI-88).
- A row whose warp has no command yet stays in the receive buffer, holding its credit, until the command lands. This cannot deadlock: the command was sent no later than RCU's. Its wait has no fixed bound, so both row channels are backpressured, `CCV_P_TIMEOUT_BP` rather than `CCV_P_TIMEOUT_N` (RA 185 (5); WA-27 (5), on ti-rau1).
- FET's divergence state is written to the RF by place the cycle it arrives if the command is in. Otherwise it waits in the staging register until the command lands, and the channel's receive slot backs up behind it.
- When the predicate row is written, the divergence state is in and the command is in, PCA frees the context's map entry and sends `ccv_pca_rau_mig_done` with direction 0.

Rows of different warps do not interleave: RCU has one demotion engine and sends each demotion's rows 0 to 16 before the next (WA-12 (2)). PCA still writes each row by its own warp's place, so it does not depend on that.

**Restore (direction 1).** A restore command joins the restore queue. The queue's head starts reading once the restore before it has read its row 16, so its rows follow that restore's back to back, throttled only by credits (RA 183 (12)); the earlier restore finishes in the restore tail. The one exception is a restore stopped by a ue (SECDED). A cycle below is the cycle a message's valid goes on, the `Stub::send` cycle; its payload follows a cycle later.

| Cycle | PCA |
| --- | --- |
| s | reads row 0 of the place, and the divergence RF: PCA decides the read and sets each `ce` in this cycle. The head restore reads row 0 and the RF only with a `ccv_pca_fet_mig` credit in hand, so the divergence state's valid is always at s + 1 (re:PI-2 (B3)). |
| s + 1 | RF data out, since the RF reads in one cycle. The divergence state's valid goes on `ccv_pca_fet_mig`, its payload from a flop at s + 2. The SRAM's word is not out yet: the macro reads in two cycles (re:PI-6 (L2)). |
| s + 2 | Row data on the SRAM's `rdata`. SECDED computes the syndrome, which flops at the end of the cycle (re:PI-6 (L2)). |
| s + 3 | SECDED's fix ends, and the corrected row flops at the end of the cycle. The row's valid goes on `ccv_pca_rcu_mig` now, its payload from a flop at s + 4, if it holds a reserved credit or a credit is free for it after every older row. A credit landing this cycle counts (COMB). Otherwise the row waits in the skid (re:PI-2 (B2); re:PI-6 (L2)). |
| c, row k | row k (k = 1 to 16, ascending, contract 5) is read when its bank is free and c + 2 > p + q. Here c is the credits not yet spent, reserved ones included, p the rows in the read pipe's three stages and q the rows in the skid. A read reserves a credit if c exceeds the rows already holding one; otherwise its row is bound for the skid. From c = 4 with the pipe and skid empty, this gives 6 reads back to back (re:PI-2 (B1); re:PI-6 (L2)). The skid holds 2 rows. With it, rows 6 and 7 of a restore's first 4-row burst go a cycle late; from row 8 on the loop holds at 8 (9 under REG\_LATE), and the done lands in the cycle a read-ahead of 3 and a skid of 3 would give (re:PI-11, WA rev 84). |
| a credit lands | the credit goes to the oldest row with no reservation. The skid's oldest row comes first: its valid goes on in the credit's own cycle (COMB at `ccv_pca_rcu_mig`'s PCA end; RA 185 (1)), its payload a cycle later. With the skid empty, the credit goes to the oldest pipe row with no reservation, which then sends at its s + 3 like a reserved row (re:PI-2 (B2)). |
| last credit home + 1 | `ccv_pca_rau_mig_done` with direction 1. The next restore's rows may already be going (Restore tail). |

**Credits bound the rate.** PCA sends at most `CCV_CREDIT_DEPTH` = 4 rows a credit loop. RI measured the loop on mig\_tb --e2e (RI-85 (13)), and RA 187 confirms it, correcting the 7 of RA 183 (1) and RA 185 (1).

- With no link stages, PCA's valid is at RCU at T − 1 and its payload at T.
- RCU holds the row in its FIFO at T + 1, decides it at T + 2 and writes it into RW at T + 4.
- RCU's credit flop drives the credit at T + 5.

So the loop, from row k's valid to row k + 4's, is 8 cycles when PCA spends a credit in the cycle it lands, with a corrected row waiting in the skid (COMB). REG\_LATE makes it 9, and a read only after the credit makes it 10. That is about 1/2 row a cycle. RCU puts 4 decision cycles, 3 of them empty, between one restore's row 16 and the next's row 0 (RA 185 (1), confirmed by RI-85). The model and the RTL both hold the 8-cycle loop, and lock-step allows no cycle on `ccv_pca_rcu_mig`. WA declares PCA's end COMB in links.json's `credit_form` (`pca_rcu_mig@pca`), and TI applies it with PCA's RTL top: a sending end with no entry defaults to REG\_LATE at RTL, which adds a credit RCU's FIFO of 4 does not have. Until the skeleton has TI's COMB sender mode, the model runs at the skeleton's loop, names it and reports both loops, and a miss of 28 there is the sender mode's (re:PI-2 (A1), (E8)). The SRAM's two-cycle read leaves the loop at 8, since a waiting row sends from the skid (re:PI-6 (L2)).

The restore is credit-limited. RI measures 35 cycles from RCU's launch to row 16 with the stub PCA (RI-85 (18)). From PCA's command to RAU's done with R idle, it takes about 41 cycles, counting the start and the done's crossing (WA-12 assumed 30, without them); the SRAM's two-cycle read adds one (re:PI-6 (L2)). The 72 counts from RCU's launch when R holds RCU's write port: 17 rows at 4 a loop, plus the wake (RA 183 (1)). PCA does not assert it, since RCU's launch is not at PCA's ports. A bound from PCA's command is larger than 72, not smaller: the command lands no later than RCU's launch, and the restore's wait for RCU's pairing is in it. Until TI-703's restore-done param lands, the model asserts no restore time. It logs command-to-done and first-valid-to-last-credit, median and worst, for the 3 × 2 table, and WA proposes the param from that table (re:PI-2 (A3)).

RI gave the loop but not WA-23 (13)'s 3 × 2 table: first valid to last credit, and command to RAU's done, at R idle and at idle-R worst (K = 4). PI measures it with its own model. RCU's side is specified in the [CCV RCU Architecture](https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB) doc, RCU's live spec (RA 183 (21)). A restore never interleaves with another (contract 5), and the model asserts it.

**Demotion against restore.** The two banks together give one access a cycle, so a demotion and a restore together get at most one row a cycle (WA-23 (d)). A demotion's write and a restore's read in the same cycle need opposite banks. When they need the same one, or the cycle's access is taken, the read goes first (RA's proposal, taken by WA). The restore is on the path to an idle tier-1 slot, while the write can wait in the receive buffer, which holds `CCV_CREDIT_DEPTH` rows on credit.

A restore reads at most 6 rows back to back (4 credits and 2 skid entries, by the read-ahead rule), at its start or at any later time, then about 4 in each 8-cycle loop. So a write waits at most 6 cycles, in steady state too. The model asserts it, counted from the cycle the head row is writable to its write. A burst that ends on the write's own bank keeps that bank busy one cycle more; if the model finds 7, WA corrects this tab, and PI does not loosen the assertion (re:PI-2 (D2)). A demotion that overlaps a restore gets about 1/2 row a cycle, about 35 to 40 cycles for its 17 rows. Alone it takes 20 cycles from launch to row 16 with R idle (RI-85 (18)), and up to about 68 at idle-R worst: 16 gaps of at most 4 cycles each (RA 202 (2)). It waits on credit (RCU's MIG\_WAIT reason 1), and on R2 only when an R op holds it, which the idle-R rule bounds. OOE keeps its idle-R rule on through those waits, from its map send to RAU's done (OA 590, RA 185 (6)). RAU's demotion watchdog takes that rate. RCU sends one demotion at a time (WA-12 (2)), so two demotions never share the write stream.

**SECDED.** Each 128-bit slice is checked on every restore read, across s + 2 (the syndrome, then a flop) and s + 3 (the fix) of that row's read, since the macro puts the word on `rdata` at s + 2 (Restore; re:PI-6 (L2)). A single-bit error is corrected and counted in PCA's `ccv_common_err`, one count per corrected slice, since each of the 16 instances reports its own events and CE\_COUNT adds a cycle's popcount. A slice counts at its check, whether or not its row is then sent. A ue counts per slice the same way, so one bad row can add more than one (re:PI-2 (G2)). Its threshold (ERR\_CTRL, reset 0: off) raises `ce_alert` on `ccv_pca_cru_err` (AR 469 (4)).

A double-bit error in any slice of a row means the warp's state is lost. PCA knows it at the end of the bad row's s + 3. A row that waited in the skid is checked before its valid, so PCA sends nothing from the bad row on. A row that went straight from its read has its valid on at s + 3, before the check ends. That valid is binding: the row's payload goes out as read and counts as sent, and PCA sends nothing after it; the channel has no dead bit and needs none (RA 185 (7) C). Once every sent row's credit is home, PCA sends the restore's done with `ue` = 1 and, in the same cycle, pulses `ue` with the warp's `warp_id` on `ccv_pca_cru_err`, which makes CRU set MACHINE\_CHECK. The dead mask does not take the warp, since none of its rows is then in flight. From the cycle after the bad row's s + 3 until the next `kill_valid`, PCA reads no row and sends no row of any restore. Rows in the read pipe or the skid are dropped, this restore's and the next one's if it has started reading behind row 16, and their reserved credits go back to the pool. What was already sent stays sent, the next restore's divergence state included if its valid went on at its s + 1, and those rows' credits count toward the kill's ack. Queued restores wait for the machine-check kill, whose all-ones mask drops them. A restore already in the tail still sends its done (re:PI-2 (F4)).

RAU then starts the machine-check kill in place of the activate: a parked row's ue is a core-wide F-MACHINE under ISA §12.3 (IS's answer to WA-25 (1), O-86), not the fault kill TI-683 applied. The kill's mask is all ones and RAU waits for its 7 acks, PCA's among them, then launches nothing until reset; CRU writes no fault record (WA-27 (1), on ti-rau1). The machine check preempts any running kill and bumps the epoch (AR 479 (2) and (20)), so PCA sees a new epoch with the all-ones mask and acks it once every sent row's credit is home. No scrubbing: a parked row lives about as long as a load miss. The divergence state has no ECC (Arrays).

**Reset.** The warm reset is `rst_n` itself (AR 474). From the cycle PCA's flopped `rst_n` is in, its credit and valid outputs and its receive valids are 0, and `kill_ack` is 0 with epoch 0, as RCU's are. Its credit counters reset together with RCU's and FET's ends (RA 183 (15); WA-17 (5)), and its last acked epoch with RAU's epoch. PCA and RCU flop `rst_n` in the same cycle, an RST-2 statement across the two blocks, so a credit pulse on the wire at reset cannot take RCU's count past its depth (RA 185 (9)). PCA's CSRs keep their values across `rst_n` only once Q-59's cold-only reset exists; until then `ccv_common_err`'s registers reset on `rst_n` with the rest, its CE threshold to 0 (off). The parked rows are not reset: every place is free at reset, and a place's rows are read only after a demotion has written them.

**Reset line** (re:PI-6 (K4); the form of `docs/reset-line-template.md`). Each un-reset field names the valid bit that guards it and the read enable that reads it. The names are the structures' (Structures) until PI's RTL names replace them.

| Payload field (not reset) | Guarding valid bit | Read enable | Written by |
| --- | --- | --- | --- |
| Parked rows (the 16 SRAM instances) | none inside PCA: RAU's "restore only a place you demoted to" guards them, a ghost bit per place in the formal harness under that assume | the restore's row read | a demotion's row write |
| Divergence RF (the 5 register files) | as the parked rows | the head restore's RF read | a demotion's state write |
| Receive buffer data | its slot's valid | the row's write or drop | `ccv_rcu_pca_mig` |
| Divergence staging data | the staging valid | the RF write or the drop | `ccv_fet_pca_mig` |
| Read pipe's row address, row and warp registers | their stage's valid | the next stage | the read decision |
| Skid data | its entry's valid | the skid's send | the read pipe at s + 3 |
| Restore queue's warp ids | the queue's count | the head's pop | a restore command |
| Restore tail's warp | the tail's valid | the done | a restore's row 16 send |
| Context map entry's dir, place, rows, div and cmd | the entry's valid | each lookup by warp | the warp's command, row or state |
| Output payload flops, each channel | that channel's valid | the payload cycle, valid + 1 | the send |

| Reset state | Why it must be reset |
| --- | --- |
| Every valid bit: the map entries, the receive buffer and staging slots, each read-pipe stage, the skid entries, the tail, the per-warp pending done bits | the guards themselves |
| Restore queue's pointers and count | the queue's guard; an un-reset pointer aliases a live entry |
| Restore tail's rows-out count | the done's condition |
| Credit counters | they reset with RCU's and FET's ends (RA 183 (15)) |
| Bank busy | the bank rule |
| Kill state: epoch, mask, dead mask, last acked epoch, its state | `kill_ack` at 0 with epoch 0, and no warp dead |
| The ue stop (Flows, SECDED) | a stale stop would hold every restore |
| The clock enable | the gate's own state |

In simulation PCA asserts no X on every valid, credit, `kill_valid`, mask and epoch input. The macro already flags an unknown `ce`, `we` or address. Under formal those X checks are vacuous (F-8, F-20), so the structural read-valid property is the proof, and the Icarus X-pass is the X check.

**Kill.** In `kill_valid`'s own cycle PCA starts no SRAM or RF read, sends nothing on `ccv_pca_fet_mig` and decides no done, since the mask lands a cycle later (WA-23 (b)). A row already read still goes out by the normal rule that cycle, even for a killed warp, since a reserved row has no skid entry set aside for it. RCU pops it dead, and its credit counts toward the ack. A surviving warp's done decided in that cycle waits a cycle (re:PI-2 (E1), (E7)). RAU's one forced direction-1 command for a killed warp can arrive with `kill_valid` (below). With the mask, it:

- drops each killed warp's map entry, its queued restore, its rows in the read pipe and skid, its staged divergence state and any receive-buffer rows, returning their credits. It sets the bit of every warp in the mask in a dead mask, migrating or not (re:PI-2 (E1), (E3)). So a demotion row or divergence state that RCU or FET had already put on the wire is dropped on landing, with its credit returned: RCU stops at a row boundary, but a row whose valid is out still sends its payload. The bit clears only when a direction-0 command for the warp lands. A direction-1 command for a dead warp is dropped whenever it lands, before or after PCA's ack: its credit goes back, with no read and no done. A command held in the receive slot counts against PCA's quiet until it is dropped, so the ack follows its credit return. After a kill the warp's context is free, so its next lifetime starts with a launch and a direction-0 command. RAU's one forced direction-1 command, sent with `kill_valid`, is therefore the killed lifetime's last (re:PI-7, WA rev 80; RA 198, AR 493, OA 609).

  RCU's ack covers a late row, in two ways:
  - A kill that stops a demotion holds RCU's ack, and the next demotion's launch, until its demotion credits are back at `CCV_CREDIT_DEPTH` (RA 185 (3), RA 186).
  - From K + 2 to its ack, RCU drops any map or command for a warp in that kill's own mask (kcur), returning the credit through its kill-drop count (RA 185 (2), RA 186).

  RI has implemented both on ri-wa12 (RI-85), which lands with TI's combined gate. Until then the clear is safe only by timing: the row lands about 4 cycles after K, inside RCU's KILL\_DRAIN of 15. PI asserts that no row of a killed warp lands after every ack;
- finishes no killed migration and sends no done for one;
- leaves the places of every warp in the mask, parked or migrating, as they are, since RAU frees them with no message; the model's place shadow drops them at the mask (re:PI-2 (E2)). PI's model follows this tab, not the stub, which erases a killed warp's places and acks without waiting for credits (WA-23 (a)).

PCA raises `kill_ack` with the epoch once every row it sent for a killed warp has its credit home (RA-14, RA-23). Credits on `ccv_pca_rcu_mig` return in landing order, a dead pop included. So PCA counts its sends up to the last killed-warp row sent before the mask, `kill_valid`'s own cycle included, and acks when that many credits are home. Dropped receive-buffer rows, staged states and held commands need only their credit returns sent; with no killed-warp row out, the ack goes once those are sent (re:PI-2 (E5)). A restore of a surviving warp goes on. A killed warp's rows in RCU's FIFO pop dead, one a cycle, without RW or pairing. Each credit returns at the next edge, and a dead pop yields one cycle to a live write's pop (RA 185 (8), RI-6 (c)). So the ack needs only PCA's rows in flight, at most 4, plus one loop. A killed row never waits behind an unlaunched restore: with 4 credits, restore B's row 0 is sent only once row 13 of the restore A before it has its credit home, and RCU pops A's row 13 only after A's launch (RA 196; re:PI-9, WA rev 78). A new `kill_valid` before the ack takes the union of the two masks: `kill_ack` falls, the old epoch is never acked, and the new one is acked once the union is quiet (re:PI-2 (E6)).

`CCV_PCA_KILL_ACK_BOUND` derives from the kill drain as 4 × `CCV_CREDIT_DEPTH` + 12, one 8-cycle loop plus 4, so 28 (RI-85's loop; RA 187 confirms the term; WA-30). It counts from `kill_valid`'s landing at PCA to `kill_ack` high with the new epoch, with no condition. Its terms are 24 for up to 4 killed-warp credits under the 8-cycle loop at COMB, RCU's dead pops inside it, and 4 for PCA's mask, the ack's decision and its flop (re:PI-2 (E8); re:PI-9, WA rev 78; RA 196). The model asserts it. In formal it is a safety property under RA's liveness assume on the credit: credits return, at most `CCV_CREDIT_DEPTH` out. It is one term of `CCV_RAU_KILL_LIMIT`'s maximum, which stays 8,234, since MIU's 4,113 is larger. ti-rau1 has 27 (WA-27 (6), TI-692) until TI applies WA-30, and main keeps 72, the restore's bound, until ti-rau1 lands.

**Clock gating.** Everything but the CSR flops sits behind one enable, kill flops included (AR 473; Common tab). The enable is off while the context map, restore queue, restore tail, receive buffer, staging register and skid are empty, no row's credit is out, no `ccv_pca_cru_err` message waits for CRU's credit and no kill is pending. The credit term keeps a gated PCA from missing the done's "last credit home + 1". The error term covers a `ce_alert` change, which no other term holds (re:PI-2 (H1)). That is the common case: at one swap per about 125 cycles, the migration path is idle about 73% of the time. The model asserts that nothing in its state changes in a cycle whose enable was off, except by an input landing that cycle (re:PI-2 (H1)). `kill_valid` ORs into PCA's registered wake. RAU holds the mask and epoch until every ack it waits for, so PCA still finds them when it wakes a cycle later. PCA takes a kill whose epoch differs from the last one it acked.

**Outbound wakes.** Each is a flop, written every cycle, never combinational (re:PI-2 (H2)). The wakes of `ccv_pca_rcu_mig` and `ccv_pca_fet_mig` take `ccv_rau_pca_mig`'s inbound wake OR a restore queued, sending or in the tail. The wakes of `ccv_pca_rau_mig_done` and `ccv_pca_cru_err` take a non-empty context map OR a pending `ccv_pca_cru_err` message. RAU's wake leads its command by `CCV_WAKE_LAT`, and one flop plus PCA's command-to-valid cycles keeps PCA's first valid inside that lead, so no cycle is added. The busy terms hold the wake for skid rows sent long after the command. `ccv_common_chk_wake` checks each lead at the RTL; until TI's gated SV-hosted run (RI-85 (20)), PI's bench checks it. The model carries no wake.

### Output arbitration

| Channel | Order |
| --- | --- |
| `ccv_pca_rau_mig_done` | One done a cycle. A restore's done goes before a demotion's; the loser waits a cycle in a per-warp pending bit. A done with `ue` waits until it can send on both this channel and `ccv_pca_cru_err`, and the two go out in one cycle. A `ue` done waiting only on `ccv_pca_cru_err`'s credit does not block a demotion's done (re:PI-2 (G1)). |
| `ccv_pca_rcu_mig`, `ccv_pca_fet_mig` | One restore sends its rows at a time, the next starting after the last one's row 16 (Flows, Restore), so there is nothing to arbitrate. |
| `ccv_pca_cru_err` | `ue` goes in the cycle of its restore's done with `ue` = 1, which the done's order sets. `ce_alert` is a level, sent as a message each time it changes. Each message carries `ce_alert`'s current level beside `ue`, so a change pending in the `ue`'s cycle merges into it (re:PI-2 (G1)). |

### What the model checks and shows

**Refusals (the model fails the run).**

- A row whose `mig_row` repeats or skips.
- A demotion that closes with fewer than 17 rows.
- A demotion command for a place another warp holds.
- A restore of a place with no rows.
- A second command for a warp with a migration in progress.
- A restore row sent out of order or interleaved.
- A row whose valid goes on after the cycle its restore's double-bit error is known (Flows, SECDED).
- A done before every credit is home, or a done for a killed migration.
- More than `CCV_RAU_MIG_MAX` migrations outstanding at PCA, counted from the command's landing to the done's send, demotions and restores alike. RAU's contract: RAU counts every migration from its demote send or restore-allocate, a superset of PCA's count (re:PI-2 (B7)).
- A demotion row or divergence state for a warp whose migration is a restore. RCU's and FET's contract, not RAU's. The dead mask is checked first, so a killed warp's late row or state is dropped, not refused (re:PI-2 (C4)).

These refusals are PCA's contract with RAU, which RAU's formal harness and check-rau-rand's responder assume (WA re WI-24 (2)), and with RCU and FET where an item says so. PI writes them as PCA RTL assertions too, in one checker module in test/pca/ (the pattern of test/rcu/rcu\_q53\_chk.sv with CCV\_ASSERT\_AT). Simulation binds it. The formal harness instantiates the same module directly, its role set to assume, never through bind, which Yosys drops (F-9; re:PI-6 (K2)). An out-of-contract input has no defined behaviour, and the RTL spends nothing on recovery. Three inputs only look out of contract, and need logic: a dead warp's late row or divergence state, dropped with its credit returned (re:PI-2 (E3), (E4)); a direction-1 command for a dead warp, dropped the same way whenever it lands (re:PI-7, WA rev 80); and a kill whose epoch differs from the last one acked (re:PI-2 (E6)). No param bounds a restore's done yet: once PI's measured 3 × 2 table is in (WA-23 (13)), WA proposes a restore-done bound to TI, derived like CCV\_PCA\_KILL\_ACK\_BOUND from CCV\_MIGRATION\_CYCLES, CCV\_CREDIT\_DEPTH and the 8-cycle loop (TI-703 agrees). Beside these, RCU's model always checks that each restored row equals what RCU last demoted for that warp: GPR rows whole, and row 16's predicate words. Its control `rt-corrupt` is caught (RI-85 (15)). That gives PCA's ECC, place and bank controls a catch that does not depend on the kernel.

**Validation conditions.** PI keeps the inventory of PCA's conditions in test/pca/, each mapped to where it is checked: the model, an RTL assertion, a bench or formal. This tab keeps the contract it maps: the refusals, the bounds and the reset line (re:PI-6 (K1)). Outstanding ≤ `CCV_RAU_MIG_MAX` is a refusal, an assume in formal, not a proof. The kill-ack bound of 28 is checked in the model, the RTL and formal.

**Coverage bins.** `row_before_cmd`, `div_before_rows`, `demote_restore_overlap`, `bank_stall`, `restore_queue_2`, `restore_back_to_back` (a restore's row 0 sent before the previous restore's done), `kill_mid_demote`, `kill_mid_restore`, `kill_queued_restore`, `dead_row`, `ecc_corrected`, `ecc_ue_restore`.

A bin counts for M0 when a kernel reaches it, or directed stimulus at PCA's ports in PI's unit harness once `check-pca-unit` runs it in the gate. A skeleton run is preferred where one exists. The kill bins can ride on WI's directed host-kill runs, and `ecc_ue_restore` on WI's `kill_pca_ue` run under `CCV_PCA_ECC_INJECT`. No source names a kernel that reaches `restore_queue_2` or `restore_back_to_back`, so PI reports at M0 which kernel hits each bin and reaches the rest by directed stimulus (re:PI-2 (I1)). Beside `bank_stall`, the model counts `restore_bank_turn`, a stat, not a bin: a cycle in which a restore's read waits because its bank was accessed the cycle before, as with back-to-back restores of places of the same parity. A demotion write to the other bank may take that cycle (re:PI-2 (B8)).

**Random bench.** PI builds it in Phase 1, in `check-pca-unit` with a fixed seed set. It reaches what kernels do not: `restore_queue_2`, `restore_back_to_back`, kills mid-migration, and RCU's write-port spacing of 1 to 4. It is not an M0 exit item beyond the bin rule above. The same stimulus drives the RTL bench at Phase 2, where it is an exit item (re:PI-6 (K10)).

**Events.** PCA logs seven kinds, load\_bearing and provisional; TI writes them and their class into schema/events.json (re:PI-2 (I3); re:PI-6 (L3), (L4)). Each is stamped in the cycle whose edge writes the change (re:PI-6 (L2)):

- `PCA_READ` (warp, row, place), at the read's `ce` cycle.
- `PCA_WRITE` (warp, row, place), at the write's `ce` cycle.
- `PCA_SKID`, a push at the cycle whose edge writes the entry (s + 3), and a pop at its send.
- `PCA_ECC` (warp, row, c = slice << 1 | ue), at s + 3, where the check ends and flops.
- `PCA_IDLE`, in RCU's form, at the cycle whose edge changes the enable. It is compared one-sided: the RTL's gate is closed only where the model is idle (re:PI-6 (K7)).
- `PCA_KILL_DROP`, one per dropped item, codes 0 to 5, at the mask cycle. A dead row or direction-1 command dropped on landing is its own event (code 3), at the cycle its payload is held, valid + 1 (re:PI-6 (L5)). Code 6, the place shadow, is model-only and not compared.
- `PCA_DIV`, one per divergence RF write, at its write enable, with b = 1 if the state came from staging and 0 if direct.

There is no `PCA_DONE` or `PCA_KILL_ACK`: the port compare holds both transfers (re:PI-6 (L4), (L6)).

**Negative controls (`CCV_BREAK`, each must fail).**

- `pca-interleave`: interleaves two restores' rows, with PCA's own assertion off. RCU's RA-28 (b) assertion must fire (WA-12 (17)). Its message fires before gpr\_mismatch and the round-trip check (RI-85 (16)), and TI makes check-kernel.sh match it. The control is not in the skeleton yet. RI's bench control for it, aff0a83f, is on ri-wa12, not yet on main.
- `pca-early-done`: sends the restore done at row 16's send, before its credits are home. RAU's restore-activate must race RCU's write, and the oracle must catch it. `Core::kill` now clears only the killed warps' unwritten rows (RI-85 (17)), so a surviving warp's pending map keeps its rows unwritten until they are written. The control's timing is PI's.
- `pca-ecc-off`: flips a parked bit with correction off. The oracle must catch the restored value.
- `pca-kill-early-ack`: acks the kill with a credit still out. It runs with PCA's own ack assertion off, as `pca-interleave` does. Its catcher is TI's skeleton kill-quiet check, pending: in the cycle RAU takes a kill's last ack, no message of a warp in the mask is in flight on any channel or held undropped by a receiver. Until TI adds it, the control is listed as pending, and PCA's assertion stays on in every other run (re:PI-2 (I2)). At Phase 2 the formal kill-ack proof is its block-level catcher (re:PI-6 (M4)).

**Formal (Phase 2).** PCA is a formal target, as strategy §6 and §7 require of a block with selective reset; its parked rows are the third target's largest case (re:PI-6 (M1)). The Phase 2 exit items are PI-6 (M1)'s (a) to (f) and (h), each proved, or BMC to a named depth where PDR does not converge, and M7's exhaustive SECDED proof at (137,128) (AR 494 (4)). (a) is the ghost-bit proof of the parked rows, plus the template's read-valid property for every flop row of the reset line. (e) is the bank-busy rule, from the macro's view if the proof can read it, else PCA's own assertion. (f) is write wait ≤ 6, tail ≤ 1 and the kill ack ≤ 28 from `kill_valid`'s landing, a safety property under RA's liveness assume on the credit. Outstanding ≤ `CCV_RAU_MIG_MAX` is an assume, not a proof. (g) and the gating miter of PI-6 (M5) are wanted and reported, not exit items (re:PI-6 (M1), (M5)).

Reduced-parameter proofs count as evidence where PCA's logic is uniform over the shrunk index (AR 494). They keep all 17 rows, `CCV_CREDIT_DEPTH` = 4, `CCV_RAU_MIG_MAX` = 4 and the 2-bit epoch, at least 4 places (2 of each parity) and 4 warps, and at least 2 slices: WA's list, adopted whole. Every require in params/ccv\_params.json that names a shrunk parameter holds at the reduced values, and the bench asserts it. Logic that depends on a count, rather than repeating over it, gets full-parameter evidence: place and warp pickers and encoders, counters and pointers sized from places, warps or slices, and wrap. That is shallow BMC at full parameters to at least 56 cycles, or PI names the logic and its simulation bin in the proof report. Each proof report names its parameter set (AR 494).

## Open items

| # | Item | Owner |
| --- | --- | --- |
| 1 | RCU moves one demotion and one restore at a time (WA-12 (2)). A restore is credit-bound at 4 rows an 8-cycle loop (RA 183 (1), RI-85), about 1/2 row a cycle, and a demotion overlapping it gets about 1/2. RA-28 lets RAU keep 4 migrations in flight; the rest wait in pairing.<br>RI's figures with the stub PCA (RI-85 (18)):<br>• a demotion takes 20 cycles and a restore 35, from launch to row 16;<br>• there is no MIG\_WAIT of either reason;<br>• the FIFO is full for one cycle per restore.<br>gtw32 and PF-55's w16 and w32 were not in RI's tree. So PF-56's sweep (the RAU tab's Q8) measures whether this costs the w16 and w32 targets. | WA |
| 2 | Settled: a double-bit error's path, `ccv_pca_cru_err` and the done's `ue` (WA-17 (1) and (2), AR 477), applied by TI (TI-683) on ti-rau1. Also settled: the ue is a core-wide machine check (IS's answer to WA-25 (1), O-86), which preempts any running kill (AR 479 (2) and (20)); TI turns TI-683's fault kill into it (WA-27 (1)). | WA, then IS, AR and TI |
| 3 | Error injection. In RTL, `ccv_common_err`'s ERR\_CTRL INJECT flips one or two bits of a chosen SRAM instance's next write. For the model and both hosts, `CCV_PCA_ECC_INJECT=<nth park>:<row>:<bit>[:<bit2>]` is agreed into TI's task 118, the stub warning and ignoring it (TI-691 (10)): one bit must raise ce with an exact result, two must give ue and the machine check. | WA, PI, TI |
| 4 | Decided by WA: a restore's read wins a bank tie against a demotion's write (Flows, Demotion against restore). The model counts the write's cost in `bank_stall`. | PI |
| 5 | Closed (TI-691 (13)): PCA's banks are `ccv_common_sram_1rw` from `rtl/macro/`, with no wrapper of PCA's own. check-cg and check-ngd treat the macro as a black box, its read data registered at the macro's output (DA's macro pin timing), within MACRO-1's and MACRO-2's limits; SECDED is in `rtl/common`. PI picks the bank shape within those limits. | TI |

Closed: Q-39 (TI-24 (1)). `ccv_rau_pca_mig` is the restore command, and `bank_select` and `CCV_L_W_PCA_BANK` are gone. `CCV_L_W_PRED_STATE` became `CCV_W_PRED_STATE` = 128 (A-50). `CCV_L_PC_GROUPS` is gone; per-lane PCs replaced PC groups (IS-17).
