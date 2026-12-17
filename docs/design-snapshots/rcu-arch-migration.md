<!-- design-snapshot url=https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB tab=Migration rev=27 exported=2026-12-17 status=living -->
> **Snapshot: do not edit.** Exported from *CCV RCU Architecture*, tab *Migration*, at revision 27 on 2026-12-17 ([live doc](https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# Migration

Migration moves one warp's 16 GPR rows and 4 predicates between RCU and PCA, one 1,024-bit row per message: rows 0-15 are R0-R15 and row 16 is the predicate row. All of it lives in `rcu_mig`. It owns no PRF port (AR re:RA-6):

- A demotion reads GPR rows on **R2**, in A+1 of a cycle whose R op does not read R2. It reads the predicate row on the dedicated predicate ports **D0-D3**.
- A restore writes GPR rows on **RW**, in A+2 of a cycle whose R op writes no GPR. It writes the predicate row on the dedicated predicate ports **PG0-PG3**.

OOE's idle-R rule (K = 4, OOE's side) guarantees progress: from OOE's map send to RAU's done, credit waits included (OA 590), slot 8 issues nothing in at least one cycle of every 4. Such a cycle frees both R2 and RW, so 17 rows take at most 68 cycles each way, not counting cycles spent waiting for a credit.

## Channels and what RCU takes from them

| Channel | Dir | Fields RCU uses | Fields RCU drops |
| --- | --- | --- | --- |
| `ooe_rcu_map` (222 b) | in | `warp_id`, `direction`, `gpr_map` (16 × 8), `pred_map` (4 × 6) | `gpr_pos`, `gpr_width` (OOE keeps them) |
| `rau_rcu_mig` (6 b) | in | `warp_id`, `direction` | none |
| `rcu_pca_mig` (1034 b) | out | `warp_id`, `mig_row`, `row_data` | none |
| `pca_rcu_mig` (1034 b) | in | `warp_id`, `mig_row`, `row_data` | none |

None of these four channels is fixed-latency, so the stall rule applies (next section). All four are credited, `CCV_CREDIT_DEPTH` = 4. Every RCU end is no-flop (`params/links.json` `no_flop`), both PCA ends are no-flop too, and each link has `link_n` 0 (RA 185 (4)). RCU never asserts stall on the three inbound channels (`ooe_rcu_map`, `rau_rcu_mig`, `pca_rcu_mig`). It holds a message back by withholding its credit:

- **`pca_rcu_mig`.** The credit returns only once the row is written (TI-13), or once a dead row is popped (Credits).
- **`ooe_rcu_map`, `rau_rcu_mig`.** The credit is held until the pair launches: the pairing entry is the credit, and returning it at landing would let the sender overrun the queue (RI-3, intended).

Behind a busy engine that is up to `CCV_TIER1_WARPS` − 1 migrations of 17 rows each, every row paced by PCA's credits. With every warp parked, a third warp's pair therefore waits past `CCV_P_TIMEOUT_N`. A restore row waits for its warp's map before launch, with no RCU bound. All three inbound channels are therefore the backpressured class, held to `CCV_P_TIMEOUT_BP`: the map and command by RI-3, `pca_rcu_mig` by RA 185 (5). Marking `pca_rcu_mig` so in the schema is TI's row (RA 185 (5)).

## The stall-safe sender pattern (all of RCU's non-fixed-latency outputs)

A stall on the wire in cycle t forbids a valid in t+1. `ccv_common_chk_credit` checks the stall that is 1 cycle older than the valid. The valid flop that drives t+1 therefore has to see the raw stall input of cycle t. CG-5, however, forbids an input in any enable cone. So:

- `want` is computed in t from RCU's own flops, plus the slot-8 decode for the R2/RW test, which is data, not an enable.
- The valid flop is written every cycle, ungated, with `D = want & ~<ch>_stall`.
- Every state change that the send causes (row counter, payload register) is enabled by that flopped valid, one cycle later. The next cycle's `want` sees the advance through a combinational `+ valid_q` term on the flops. The credit count is not RCU's own any more. It belongs to the sending end, `ccv_common_cr_src` (`u_dm_src`: FLOPPED 0, AVAIL `"COMB"`, DEPTH `CCV_CREDIT_DEPTH`). The end writes its count every cycle (a returned credit is an input, so CG-5 allows no enable) and spends a credit in the cycle it arrives (RA 185 (1), RA-160/163, AR 429). Its `go` = `want` & a credit (held or arriving) & \~stall; its valid flop is the port's (`rcu_pca_mig_valid`). `params/links.json` declares this end COMB since TI's a63a7b4e (RA 202 (3), TI-716).

RCU's one non-fixed-latency output is `rcu_pca_mig` (`u_dm_src`). Its three held inbound credits are receiving ends, `ccv_common_cr_dst` (FLOPPED 0, PULSE 0): `u_map_cr`, `u_rau_cr` and `u_pca_cr`. Each keeps an owed count and drives its credit from its own flop (Credits, below).

## Credits

| Channel | RCU end | Depth | Held from | Returned at |
| --- | --- | --- | --- | --- |
| `rcu_pca_mig` | `u_dm_src`, sending (`ccv_common_cr_src`, FLOPPED 0, COMB) | `CCV_CREDIT_DEPTH` = 4 (`dm_cred`, `count_q`) | a row's go | spent the cycle it arrives (COMB) |
| `ooe_rcu_map` | `u_map_cr` (`ccv_common_cr_dst`, FLOPPED 0, PULSE 0, REL\_MAX 6) | 4 = the pairing queue | landing (`land_hold` = the flopped valid) | launch, or a kill or late drop, one a cycle (below) |
| `rau_rcu_mig` | `u_rau_cr` (as `u_map_cr`) | 4 = the pairing queue | landing | launch + 1 at the earliest, or a kill or late drop (RA 190) |
| `pca_rcu_mig` | `u_pca_cr` (`ccv_common_cr_dst`, FLOPPED 0, PULSE 0, `land_rel` = `rs_v_a2` or a dead pop) | 4 = the restore FIFO (`F` = `CCV_CREDIT_DEPTH`) | landing | the row's write (A+2) or its dead pop, the credit flop a cycle on |

- **Pairing credits.** A launch releases one credit on each of `ooe_rcu_map` and `rau_rcu_mig` in its own cycle (`mrel`, `crel` from `dlp`, `rlp`). A kill's drops and late drops are counted a cycle later in `mkc`/`ckc` (3 bits each) and join the release that cycle. Each end sends one credit a cycle and owes the rest (RI-6 (a)), so a launch's credit is on the wire the next cycle at the earliest. RAU's never-wait guarantee rests on its own count (at most 4 outstanding), not on an RCU bound (RA 190).
- **Restore credit contract (RA 193).** `pca_rcu_mig` credits return in the order the rows landed, at most one a cycle. A row landing at T (valid at T−1) is decided at T+2 at the earliest, once it is the FIFO head and its restore has launched, and is written at T+4. Its credit drives `pca_rcu_mig_credit` at T+5: for decision D, the write is at D+2 and the credit at D+3. A dead row (a killed warp's) pops without a write and its credit is on the wire at pop + 1. Behind a live row decided at D, a dead row pops at D+3 and its credit is at D+4, never beside a write's.
- **Restore credit bound (RA 195).** After its restore launches, a row's credit returns within L = 6 + (K-1) + (F-1)K cycles of its valid, F = CCV\_CREDIT\_DEPTH: 6 at best, up to K-1 waiting for its own RW-free cycle, and K for each of the F-1 rows ahead of it in the FIFO, since under the idle-R rule (OA 590) each row's write takes one RW-free cycle in K. A demotion beside it does not slow it (S = 1, RA 213): the demotion reads on R2, the restore writes on RW, and an idle-R cycle frees both. At K = 4, F = 4, L = 21 (mig\_tb measures 19); with R idle (K = 1), L = 9 (measured 7). RA 210 corrects RA 195, which counted the rows ahead at one a cycle; q53\_rcr checks it (RI-99). Before launch RCU gives no bound: the row waits for OOE's map. PCA's restore loop under COMB is 8 cycles (RI-85, RA 186).
- **Demotion credits (RA 193, RA 194, RA 202 (2)).** One demotion engine sends rows 0-16 in order. With `dm_cred` > 0 and PCA not stalled, RCU sends a demotion's next row within K = 4 cycles of the last (a gap of at most 3, all from R2 contention under OOE's idle-R rule, OA 590), and with a gap of at most 1 when the R op does not hold R2; row 16 uses D0-D3. The idle-R rule frees R2 one cycle in 4; it does not keep R idle. With `dm_cred` = 0, RCU waits only for PCA's credit, which it spends the cycle it arrives (COMB sender, RA 185 (1), AR 429). A kill ends a demotion between rows (Kill).

## Pairing (A-45)

A map and a command pair by (`warp_id`, `direction`) and may arrive in either order. Each pairing queue is `CCV_TIER1_WARPS` = 4 entries deep, a derived value, not a literal. The bound is safe for two reasons (RA-28 (d), AR):

- RAU holds at most `CCV_TIER1_WARPS` migrations between command and `ccv_pca_rau_mig_done`.
- OOE sends a map only for a migration RAU has started.

So neither queue ever holds more unpaired halves than it has entries, and the two queues can never fill with halves that do not match. A require ties each channel's credit depth to at least the queue depth.

| Register | Width × entries | Enable | Meaning |
| --- | --- | --- | --- |
| `mig_mq_v[i]` | 1 × 4 | qv\_en: land, possible launch, kill (`kact`), late drop (`kld` and an entry landed last cycle), stale restore command (`c1e`) | entry holds a map |
| `mig_mq[i]` | (5 + 1 + 128 + 24) × 4 = 632 | land into i | `{warp, dir, gpr_map, pred_map}` |
| `mig_cq_v[i]`, `mig_cq[i]` | (1 + 6) × 4 | `_v`: qv\_en (as `mig_mq_v`); payload: land into i | `{warp, dir}` |
| `mig_mq_free`, `mig_cq_free` | 4 one-hot each | qv\_en | the lowest free entry of the `_v` flops' next values (after this cycle's land, launch and kill drop), so lands on consecutive cycles take different entries (RI-6 (b)) |
| `mig_dpick`, `mig_rpick` | 1 + 4 + 4 each | every cycle | the flopped picks. Demote: the lowest map entry that has a matching command, and its command entry. Restore: the paired map and command of the restore FIFO head's warp. |

- **Landing.** The valid input is flopped in T−1 (`mig_mq_rxv`). The payload lands in T, into the entry that `mig_mq_free` names, with that entry's write enable driven by the flopped valid. Credits guarantee a free entry. Commands land the same way.
- **Match.** `m[i][j] = mq_v[i] & cq_v[j] & (mq[i].warp == cq[j].warp) & (mq[i].dir == cq[j].dir)` is about 5 NGD. The demote and restore priority picks (16 → one-hot) add about 6 NGD. Both are flopped. An entry that lands in T can be picked at the end of T+1.
- **Launch.**
  - A demotion launches at the edge that ends a cycle in which `mig_dpick.v & ~dm_busy` holds.
  - A restore launches when mig\_rpick.v & \~rs\_busy holds; mig\_rpick is the pair of the restore FIFO head's warp, so the head is valid and its warp is the picked warp (see Restore).
  - Launch copies `{warp, gpr_map, pred_map}` (157 b, a 4:1 one-hot AND-OR) into the engine and clears both entries. It releases one credit on each channel (`rel_n` of `u_map_cr`, `u_rau_cr`). The credits are on the wire the next cycle at the earliest, one a channel a cycle (Credits). A demotion launch also waits on `~dmk`: a demotion a kill stopped holds the next launch until its credits are home (RA 185 (3); Kill).
  - In cycles (RA rev 138, RI-45, 28cd347a): the launch is the edge that ends the flopped pick's cycle, c0, and demote and restore count from c1. A PCA row enters the restore FIFO the cycle after it lands, and from then it is the head a restore launch sees (option A, RI-22 (7)). The model matches the RTL here; the four \*\_demote block lock-step runs are the check.
- **Map checks** are assertions only, no logic:
  - A restore map names no row 255 and no predicate 63 (A-64).
  - No two registers of a restore map share a row (TI-25).

## Demotion engine

| Register | Width | Enable | Meaning |
| --- | --- | --- | --- |
| `dm_busy` | 1 | launch, last row sent, kill | engine owns a warp |
| `dm_warp`, `dm_gpr[16]`, `dm_pred[4]` | 5, 128, 24 | launch | the paired map |
| dm\_oh | 18 | `dm_v_q` or launch | next row to send, one-hot over rows 0..16 and done; row 16 is its own bit |
| `dm_wcnt` | 2 | launch or `dm_wcnt != 0` | wake lead counter, loaded with `CCV_WAKE_LAT` − 1 |
| `dm_cred` (`u_dm_src.count_q`) | 3 | every cycle (the end's own register; a credit is an input, CG-5) | `rcu_pca_mig` credits, reset `CCV_CREDIT_DEPTH`; COMB: a credit arriving in a cycle can be spent in it (RA 185 (1)) |
| `dm_v_q` | 1 + 1 | every cycle | `rcu_pca_mig_valid` = `u_dm_src`'s valid flop (`ov_cr03h`, D = `go`); the engine's own copy `dm_v_cr03h` (NGD-7) enables the row shift and the data register |
| `dm_r16_q` | 1 | every cycle | the row in flight is the predicate row |
| `dm_pay` | 1024 + 10 | `dm_v_q` | `rcu_pca_mig_payload`: `row_data` is the module's own register (`dm_pd_cr04h`); `{warp_id, mig_row}` ride `u_dm_src`'s payload register, loaded the cycle after `go` |
| `dm_wake_q` | 1 | every cycle | `rcu_pca_mig_wake` (the wire) = `dm_busy_next` |
| `dmk` | 1 | dm\_busy & kact, or dmk | a kill stopped this demotion. Set at that stop; clears once dm\_cred is back at CCV\_CREDIT\_DEPTH. Holds the kill's ack and the next demotion's launch (RA 185 (3)) |

Per cycle, with the demotion row's decision cycle A:

1. **A (stage I).**
   - Next row: dm\_oh, shifted one place by dm\_v\_q. Credits are the sending end's: `u_dm_src` sends when `dm_want` holds and it has a credit, held or arriving this cycle (COMB).
   - `dm_want = dm_busy & (dm_wcnt == 0) & (row <= 16) & (row == 16 | ~r2_busy)`, from the module's own flop copies (`dm_bw`, `dm_wz`, `dm_ow`; TI-638, RA-168). `r2_busy` = `rivq & rr2q`: the R op merges into a GPR, decoded from its lead a cycle ahead. The want carries no credit term. `u_dm_src`'s `go` = `dm_want` & (`dm_cred` != 0 or a credit arriving) & \~`stall_q`.
   - dm\_v\_q <= go, where stall\_q (ostq\_cr03h) is rcu\_pca\_mig\_stall flopped first, as CG-5 requires. At most one row follows a stall, and RESCUE\_DEPTH holds it (RA rev 110). The credit input reaches the valid flop through the COMB end at 9.1 NGD, held to ccv\_rcu's 10 NGD input budget (AR 487, RI-86 (d)).
   - For a GPR row, the R2 port's predecode flops (`sel_hi`/`sel_lo` of every bank's R2) load the predecode of `dm_gpr[row]`: a 16:1 mux on flops (about 4 NGD), then the predecode (3 NGD), then the 2:1 port mux against the R op's R2 source (2 NGD). When the R op owns R2 they load the op's source. When neither does, they load 0.
   - For the predicate row, D0-D3's predecode flops load dm\_pred\[p\]; their leads start from row 14 on.
   - dm\_r16\_q <= dm\_oh's row-16 bit.
2. **A+1 (stage R).** R2 reads the row in all 4 banks, and D0-D3 read the 4 predicates. `rcu_pca_mig_valid` = `dm_v_q` is on the wire. At the end of A+1, enabled by `dm_v_q`:
   - `dm_pay.row_data` = `dm_r16_q ? {896'b0, D3, D2, D1, D0} : {R2.b3, R2.b2, R2.b1, R2.b0}`. P\_p sits at \[32p+31:32p\], lane l at bit 32p+l.
   - dm\_pay.mig\_row = the row being read, encoded from dm\_oh; dm\_pay.warp\_id = dm\_warp.
   - dm\_oh advances. (`dm_cred` was spent by `go` in A.)
3. **A+2.** `rcu_pca_mig_payload` = `dm_pay` is on the wire.

**Zero registers need no logic.** Row 255 and predicate 63 predecode to no select, so their AND-OR reads return 0. That is what the demotion contract asks for: "a demotion map may name zero registers (RCU sends zeros)".

**Wake lead.** Launch at the edge ending c0 sets `dm_busy` and loads `dm_wcnt` = 3, and `dm_wake_q` goes high in c1. The first decision cycle can be c4, so its valid is in c5, which is wake + `CCV_WAKE_LAT`. Wake stays high while `dm_busy` holds. Each later valid therefore has a wake in its window.

**End.** At the edge where `dm_v_q` sends row 16, `dm_busy` clears and `dm_wake_q` drops. Its payload still goes out the next cycle, from `dm_pay`.

**Pace (RA 193, RA 194, RA 202 (2)).** Rows 0-16 go out in order from one engine. With `dm_cred` > 0 and PCA not stalled, RCU sends a demotion's next row within K = 4 cycles of the last (a gap of at most 3, all from R2 contention under OOE's idle-R rule, OA 590), and with a gap of at most 1 when the R op does not hold R2; row 16 uses D0-D3. The idle-R rule frees R2 one cycle in 4; it does not keep R idle. With `dm_cred` = 0, the engine waits only for PCA's credit and sends in the cycle it arrives (COMB sender, RA 185 (1), AR 429). A kill ends a demotion between rows (Kill). RI-88 adds the checks.

**Read order and stability.** Rows go out in order 0..16, one per sent cycle (the mig-row-order control stays failing). RCU reads the PRF live, with no snapshot. That is safe only if no write to the warp's 17 rows is in flight and none of them is reallocated until RAU's done (RA-24). The checker chk\_dm\_stable asserts that no GPR or predicate write port selects a row in dm\_gpr or dm\_pred while dm\_busy. It is in the model only (rcu\_core.cpp:266); the RTL is held to it through lock-step against the model.

**Timeline, no R-op conflict, credits available.**

| Cycle | c0 | c1 | c2 | c3 | c4 | c5 | c6 | c7 | ... | c20 | c21 | c22 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Event | pick, launch edge | wake=1 |  |  | decide row 0 | valid row 0; decide row 1; R2 reads row 0 | payload row 0 | payload row 1 | ... | decide row 16 (D0-D3) | valid row 16 | payload row 16; busy 0 |

## Restore engine

| Register | Width × entries | Enable | Meaning |
| --- | --- | --- | --- |
| `rs_busy` | 1 | launch, row 16 written, kill | engine owns a warp |
| `rs_warp`, `rs_gpr[16]`, `rs_pred[4]` | 5, 128, 24 | launch | the paired restore map |
| `rs_f_v[i]`, `rs_f_dead[i]` | 2 × 4 | land, pop, kill | FIFO entry holds a row; the row is a killed warp's |
| `rs_f[i]` | (5 + 17 + 1024) × 4 = 4,184 | land into i | `{warp, row one-hot (17, decoded at land), row_data}` |
| `rs_hd`, `rs_tl` | 4 one-hot each | pop, land | head and tail pointers |
| pwq, prowq, pdatq | 1,034 in all | the flopped pca\_rcu\_mig valid | the PCA capture: warp, mig\_row and row\_data of the row that lands; it enters the FIFO the next cycle |
| `rs_v_a1`, `rs_v_a2`, `rs_last_a1` | 1 each | every cycle | a restore write is in its A+1 / A+2; the A+1 write is row 16 |
| `rs_sel_a1`, `rs_sel_a2` | 4 one-hot each | every cycle | which entry the write reads |
| `rs_cr_q` (`u_pca_cr`) | 1 + owed | the end's own (ccv\_common\_cr\_dst, FLOPPED 0, PULSE 0) | `pca_rcu_mig_credit` (the wire): land\_rel = rs\_v\_a2 or a dead pop, so the flop is high the cycle after the write or the pop |

- **Landing.** A row's payload lands at T, its valid at T−1, into the PCA capture (`pwq`, `prowq`, `pdatq`; a no-flop end, AR rev 285 (5)). It enters the FIFO at `rs_tl` at T+1's edge (under `prxv2`), so it can be the head from T+2. The FIFO depth equals the channel's credit depth, `CCV_CREDIT_DEPTH` = 4 (`F`), and so does `u_pca_cr`'s. AR keeps it at 4 (RA-28 (c), Q-43): depth 2 measured half rate, and a restore runs near one row a cycle because R is idle most cycles.
- **Launch condition.** A restore launches only for the warp at the FIFO head: `rs_f_v[hd] & ~rs_f_dead[hd] & (rs_f[hd].warp == rpick.warp)`. PCA sends each restore's 17 rows contiguously, mig\_row 0 to 16 ascending, and finishes one warp before it starts the next (RA-28 (b), AR; a PCA spec rule with its own assertion). Without the assumption, a head row of warp Y could wait on a pairing behind warp X's rows, with no credit left for X.
- **Decision in A (stage I):**
  - `e = rs_hd` advanced by `rs_v_a1`, so a write already in A+1 is skipped. `row = rs_f[e].row`.
  - The row is a GPR row (rows 0-15): `rs_want = rs_busy & rs_f_v[e] & ~rs_f_dead[e] & (rs_f[e].warp == rs_warp) & ~rs_last_a1 & rw_free`, where `rs_last_a1` marks a row-16 write in flight, so no row of the next warp is decided before `rs_busy` clears, and `rw_free = ~(issue_s8_valid_q & (r_wgpr | collective))`.
  - The row is row 16: `rs_want` drops `rw_free`, because PG0-PG3 are dedicated. That decision sets `rs_last_a1`.
  - `rs_v_a1 <= rs_want`. `rs_sel_a1 <= e`.
  - The RW predecode flops load `predecode(rs_gpr[row])` (a 16:1 one-hot AND-OR, about 4 NGD, then 3 NGD), muxed against the R op's RW destination.
- **A+1.** `rs_v_a2 <= rs_v_a1`, `rs_sel_a2 <= rs_sel_a1`, and the head pointer advances (enable `rs_v_a1`). The RW predecode moves with the R pipe's A+1 → A+2 copy.
- **A+2 (the write).**
  - GPR row: RW writes `rs_f[rs_sel_a2].row_data` (a 4:1 one-hot AND-OR, 2 NGD) with all 32 lanes enabled, through RW's data mux (R result vs restore, 2 NGD).
  - Row 16: PG\_p writes `sel = rs_pred[p]`, `m = 32'hFFFF_FFFF`, `d = row_data[32p+31:32p]` for p = 0..3.
  - At the end of A+2, the entry's `rs_f_v` clears and `u_pca_cr`'s credit flop is set (`land_rel`).
  - For row 16, `rs_busy` clears as well (the predicate row closes the transfer; PCA sends it last).
- **A+3.** The credit is on the wire, and the row is readable. TI-13 holds: the credit returns only after the write. Credits return in landing order, at most one a cycle (RA 193, a contract; Credits).
- **The skeleton writes the predicate row's predicates only** (`pred[pred[p]]` = its slice). The same applies here: bits \[1023:128\] are ignored.

**Restore timeline** (row lands at T, its restore launched, R slot idle; RA 193):

| Cycle | T−1 | T | T+1 | T+2 | T+3 | T+4 | T+5 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Event | `pca_rcu_mig_valid` | payload into the PCA capture | enters the FIFO (`prxv2`) | head; decide (A = D) | A+1 | RW writes (A+2) | readable; credit on wire (D+3) |

A dead row at the head pops in a cycle with no write in A+1 or A+2, and its credit is on the wire a cycle later. Behind a live row decided at D, that pop is at D+3 and the credit at D+4. The first row of a restore that is not yet launched waits for the launch: the pick is made from the row landing in T+1, the launch is at T+2's edge, and the decision is at T+3 at the earliest. After launch, the credit is within L = 21 cycles of the valid at K = 4, and 9 with R idle (RA 195, RA 210).

## Kill

kill\_valid (cycle K−1, flopped: `kv` in K) and kill\_warp\_mask (cycle K, flopped in ccv\_rcu's kill detector: `kmn` in K+1, then OR-accumulated into mig\_kmask\[31:0\] at K+1's edge) act from K+1 (`kact`). rcu\_kill's `kpd` (a kill pending, K+1 to its ack) is flopped as `kpdq`, high from K+2 to the cycle of the ack. `kcur` is the pending kill's own mask, loaded at K+1. A kill that lands while one is pending joins it, as rcu\_kill sends one ack for both (RA 186 (2)).

- **Pairing entries at K+1.** Map and command entries of the kill's warps are dropped in K+1 (`mq_kd`, `cq_kd`) and their credits returned. A launch the kill blocks drops its entries as the kill's. A kill's drops are counted in `mkc`/`ckc` and join the end's release a cycle later. Each channel sends one credit a cycle and owes the rest (`u_map_cr`, `u_rau_cr`; RI-6 (a)).
- **Late maps and commands (RA 185 (2), RA 186 (2)).** From K+2 to the ack cycle (`kpdq`), a map or command that landed the cycle before is dropped (`mq_ld`, `cq_ld`), its credit returned, if it names a warp in `kcur`. It is one OOE or RAU sent before the kill reached it. Such a map clears nothing of `mig_kmask`. The test is `kcur`, never the whole mask: a warp an earlier kill left in the mask may relaunch meanwhile, and its first map must land and clear it. A map sent before the kill lands inside this window, with no epoch needed, while `ooe_rcu_map`'s stages stay well inside `KILL_DRAIN` (RA 199; `link_n` 0).
- **Stale restore commands (RA 198, RA 201).** A direction-1 command for a warp in `mig_kmask` is dropped a cycle after it lands, whenever it lands, before or after the ack (`c1k`, read against `kmq`, the mask as of the landing cycle). Its credit is returned and it never launches. A relaunched warp's first migration is a demotion, whose map clears the bit before any restore of it can come. Maps and direction-0 commands keep the `kcur`-only rule above.
- **`mig_kmask` clear.** A map landing at P for a warp in the mask clears its bit at P+2's edge, from flops (RI-19), unless it was a late drop or a kill of that warp acts in P+1 or P+2. For a warp in the pending kill's own mask (`kcur`), only a map that lands after the ack clears its bit. A warp left in the mask by an earlier kill is cleared by its first map, whenever that lands.
- **PCA rows.** A row of a warp in `mig_kmask` goes dead a cycle after it enters the FIFO, or at K+1 for rows already there.
- **Not by level.** Entries leave only by a launch, the kill event (K+1), a late drop or the RA 198 drop, never by kmask's level (`mig_q_drop`). A relaunched warp's command can land before its map, or during the clear's lag, and must pair.
- **Demotion of a killed warp.** It stops at a row boundary: `dm_busy` clears at K+1's edge. A row whose valid is already out still sends its payload, since valid is binding. The stop sets `dmk`, which holds the ack and the next demotion's launch until `dm_cred` is back at `CCV_CREDIT_DEPTH`, every credit of the killed rows home (RA 185 (3)). It is a flag, not a bare "credits full" term, which would tie the ack to a surviving warp's demotion.
- **Restore of a killed warp.** `rs_busy` clears at K+1's edge. Its FIFO rows are marked dead. A dead head entry is popped without a write, and its credit is on the wire the cycle after the pop, so PCA's in-flight rows drain. The FIFO pops at most one entry a cycle and never pops a dead head while a write is in A+1 or A+2 (RI-6 (c)). Credits therefore stay in landing order: behind a live row decided at D, a dead row's credit is at D+4 at the earliest (RA 193).
- **Quiesce contribution** (`quiet`, a flop, to rcu\_kill's ack-ready). It is the NOR of:
  - `dm_busy` for a warp in `mig_kmask`;
  - any FIFO entry that is dead, or live for a warp in the mask;
  - any map or command entry of a warp in the mask;
  - a pairing credit still owed: `u_map_cr`'s or `u_rau_cr`'s credit flop high, or `mkc`/`ckc` nonzero (RA 183 (10));
  - `dmk` (RA 185 (3)).

  The entry terms clear within 1 cycle of K+1. The FIFO's dead rows drain at one a cycle. The owed credits go out at one a cycle per channel. `dmk` clears with PCA's last credit.

## Flops and checks

Flops as built at b638c9d7: to re-measure (check-cg's rcu\_mig unit); RA rev 140 (phase 5) counted 7,383. Every flop is behind its land, launch or send enable, or is written every cycle: the free and valid registers are behind qv\_en, and `u_dm_src`'s count and the credit flops are the credit ends'. The large arrays are rs\_f (4,184 flops), the PCA capture pwq/prowq/pdatq (1,034), dm\_pay (1,024 data in rcu\_mig, plus 10 in `u_dm_src`) and mig\_mq (632). Small additions since then: `dmk`, `kpdq`, `kcur` (32), `kmq` (32), `kmc`, `mjl`/`cjl`/`kmh`, `mkc`/`ckc`.

Assertions in `rcu_mig`:

- `mig_map_room`, `mig_cmd_room`: no land into a full pairing queue.
- `mig_fifo_overrun`: no land into a full FIFO.
- `mig_q_drop`: an entry leaves only by a launch, the kill event, a late drop (RA 185 (2)) or the RA 198 drop.
- `mig_dm_row`: rows go out 0..16, then the engine is done.
- `mig_rs_warp`: a live row at the decision entry while busy is the engine's warp (RA-28 (b)).
- `mig_rs_oflops`: the output copies agree with `rs_can` and `e_16`.
- `mig_rs_last`: row 16 is the last row of each restore.
- `mig_pop_sel`: a write pops the entry it read.
- `mig_restore_map`: a restore map names no zero GPR row or zero predicate (A-64, RA rev 140 (7)) and no row twice (TI-25).
- `dm_cred` in \[0, `CCV_CREDIT_DEPTH`\], and the credit protocol: `u_dm_src`'s own checks and `ccv_common_chk_credit`.
- Model only, held through lock-step: `chk_dm_stable` (`rcu_core.cpp`).
- Pending (RI-88): the demotion row pace (RA 193, RA 194, RA 202 (2)) and the restore credit bound, L = 21 at K = 4 (RA 195, RA 210; checked by q53\_rcr, RI-99).

Closed (RA 202 (1), RI-93): rcu\_mig's busy term now holds until `dm_cred` is back at its depth, so a returning demotion credit cannot be lost to the clock gate (a893caac; a check with the late-credit case, and its control `nobc` caught). RI-88's row-gap check asserts the K form (RA 202 (2)).
