# PCA RTL partition: PI's proposal (Phase 2)

This is PI's answer to WA's re:PI-15 (2) (WA rev 146): "PI proposes the PCA RTL
partition first, as WI did for RAU". WA reviews it and then writes the PCA
tab's RTL partition section. The RTL starts from that section, not from this
note. The format follows the RAU tab's section (rev 180).

Spec: the PCA tab, rev 96. Model: sim/pca/ at COMB, with the restore bound at
80. Depths are given as logic / with fanout, in NGD. They are PI's estimates
from the macro and helper figures in rtl/macro and rtl/common. check-ngd
measures each module's unit, and its numbers win.

## 0. What sets the split

Three rules decide the shape before anything else.

1. **CG-5 on the arrays.** An SRAM's `ce` and `we` must come from the parent's
   own flops (rtl/macro/ccv_common_sram_1rw.sv, line 42), and so must an RF's
   `we` and `re`. Every PCA SRAM is 1RW, and in one cycle the restore's read
   and the demotion's write compete for it. The read goes first.
   - The SRAMs themselves sit in that module too (MACRO-4, PI-28): a
     macro's clock is the gclk of a `ccv_common_array_cg` in the module
     that holds it, whose enable obeys CG-5 and CG-2 as a register's does.
   - So the read decision, the write decision and the bank-busy state must
     all sit in one module, and that module must hold every flop they read.
   - Every alternative crosses a module boundary inside a `ce` or `we` cone.
     That is either an input in an enable cone (CG-5), or a decision reading
     another module's decision in the same cycle (WI-65).
   - Registering the crossing costs a cycle on every write, or on every read.
2. **The 8-cycle loop.** In the landing credit's own cycle, the skid's oldest
   row sends (COMB).
   - The read-ahead rule `c + 2 > p + q` reads three things: the credits held
     (c), the read pipe (p) and the skid (q).
   - A read reserves a credit, so it consumes state.
   - So the credit count, the reservations, the read pipe, the skid and the
     `ccv_pca_rcu_mig` sender all sit where the read is decided. That is the
     module of rule 1.
3. **Data and its control together.** A data register's enable is its own
   module's flop. A wide register therefore lives with the valid bit that
   enables it.
   - The receive buffer's slots are written by the write decision, so they
     live in rule 1's module.
   - The skid and the two senders' payload registers are written by the read
     pipe, so they live there too.

So nearly all of PCA's flops sit in one engine module. The divergence
state's write side is the one flow that separates cleanly: the RF has its own
write port, and the flow touches no SRAM and no credit loop. RAU's four-way
split has no counterpart here, because RAU's flows do not share a 1RW array.
MIU's miu_rec (15.9k flops, one unit, listed heavy) is the precedent for a
large single unit.

## 1. Modules

| # | Module | Holds | Owns (output channels) | Receives (returns the credit) | Flops, approx. |
| --- | --- | --- | --- | --- | --- |
| 1 | pca_eng | receive buffer (4 slots, encoded at landing), the write decision, bank busy, context map, restore queue, next-restore register, restore tail, read decision, credit count and reservations, read pipe s+1..s+4, the SECDED decode (rdata flops at s+2, syndromes at s+3, the fix at s+4), skid, ue stop, kill state, dead mask, ack, done pends, the `ccv_pca_cru_err` sender, ECC event flops, clock enable, wakes; the divergence landing (C), which was pca_div: the beat capture (212 + 3 flops, FA-8), each beat's RF write or drop, `div_in`; the 16 SRAMs, behind two array clock gates, one a bank; the 5 RFs, behind one array gate | pca_rcu_mig, pca_fet_mig, pca_rau_mig_done, pca_cru_err, kill_ack, fet_pca_mig's credit | rcu_pca_mig, rau_pca_mig, fet_pca_mig, kill (valid, mask, epoch) | ~11,460 |
| 2 | pca_csr | PCA's own CSR words 9 to 12 (CNT_SAVES, CNT_RESTORES, CNT_CE, CNT_UE: 32-bit, saturating, cleared by a write; params/csr_map.json rev 2, TI-827), the answer to the header for every own word (u_err's but for its own four), and the block's quiesced flop: pca_eng's kept qsc flop (qs_cp03h), the inputs pca_eng's quiesced reads, taken from the ports, and its own CSR turn | the header's own_done, own_rdata, own_err; quiesced to ccv_common_clk and the header's STATUS | pca_eng's done and ECC event flops; u_err's answer | 216 |
| 3 | ccv_common_err (TI's, N = 16, BASE 4) | CE and UE counts, ERR_LOG, ERR_ROW, ERR_CTRL (words 4 to 8, 0x10 to 0x20), on core_clk | its answer to pca_csr, ce_alert to pca_eng | the header's own_v and own_req; the 16 instances' ce and ue events from pca_eng's flops | TI's unit, pca_err |
| 4 | ccv_common_csr_hdr (TI's, CSR_TYPE_PCA, INST 0, OWN 1) | BLK_ID, CG_CTRL, STATUS; every word from 4 on handed to u_err, on core_clk | csr_rsp, csr_credit | csr_valid, csr_req | TI's unit, pca_hdr |
| 5 | ccv_common_clk (TI's, NWAKE 6) | the block's one clock gate (CCV-L22): pca_eng and pca_csr run on its gclk | the gated clock | quiesced, the six wakes (below) | TI's unit, pca_clk |

The parent, ccv_pca (rtl/pca/ccv_pca.sv), wires these five children and holds one thing of its own: the wake detector CCV-L22 allows, two flops on core_clk that see a change of ce_alert, a level a host's CSR write can move while pca_eng sleeps. Its six wakes are the three inbound channels' (rcu_pca_mig, fet_pca_mig, rau_pca_mig), a CSR request for u_err (own_v), kill_valid in its own cycle and that change. The quiesced flop moved from pca_eng to pca_csr, which ANDs pca_eng's kept qsc flop with its own idle and the inputs pca_eng's term reads, so no output of pca_eng is logic (NGD-7) and the CSR turn holds the gate open. Before the CSR work, the parent only wired pca_eng and ccv_common_err. WA ruled on PI-28
(option A, WA rev 189): pca_div merged into pca_eng, one flat module that
holds the SRAMs, the RFs and the landing's write, so the RF's `we` and the
SRAM's pins come from pca_eng's own flops (MACRO-4). The landing reads
pca_eng's one direction-0 place table and one dead mask: the copies, and
the agreement that checked them (Q8), are gone. Nothing sits between the
children.

## 2. Rules between the modules

- **One owner per channel.**
  - pca_eng owns every output but the RF's write port.
  - A ue done and its `ccv_pca_cru_err` ue must leave in the same cycle.
    Both senders are therefore pca_eng's.
  - `rau_pca_mig`'s and `fet_pca_mig`'s credits are pca_eng's.
- **One table.** The landing reads pca_eng's direction-0 place table
  (tp, a place per warp, NONE when closed) and its dead mask; the RF's `we`
  is a flop (`div_we`, the capture's valid AND its warp open), so it stays
  off every input.
- **The release, a cycle late.** `div_in` (a flop: valid and warp) is raised
  the cycle after the RF write, and sets the map entry's `div`, as when it
  crossed from pca_div (R7 below).
- **Kill.** pca_eng captures `kill_valid` (1 flop, ungated) and the mask
  and epoch a cycle later, under its captured valid.
- **Reset.** CCV_RST_LAT is 2 (AR-598; PCA tab, Reset depth): ccv_pca
  flops `rst_n` once, on core_clk, in two plain (* keep *) copies, one per
  child clock: `core_rst_r01h_n` for u_cg, u_hdr and u_err (core_clk) and
  `pca_rst_r01h_n` for u_eng and u_pcsr (pca_core_clk), each a wire to its
  children. One copy per child took the block over its 2% of ungated flops
  (check-cg's block budget: 244 of 242.6); two leave it at 241. Each child flops it in exactly one more stage, as RCU's rcu_mig
  does, so every endpoint takes reset two cycles after the top's `rst_n`,
  and PCA's credit counters and RCU's ends come out of reset in the same
  cycle once RCU's second stage lands too (RA 185 (9); RST-2 across the two
  blocks). The children's stage is copied with (* keep *) per flop group
  where its fanout needs it.

## 3. Per module: the seven items

### pca_eng

Revised for option A and WA's rulings on PI-16 (WA revs 148-151), PI-18
and PI-19 (revs 153, 155, 158). Section 5 keeps the proposals as asked;
what WA ruled is at its head.

**(1) Job and the spec items it owns.**
- Rows: write, read, order (contract 5), and credits.
- Places and banks: bank = L mod 2 with L = place × 17 + row, as the tab
  has it; the address in the bank is PI's layout, asked of WA in PI-23:
  {place, row[3:1]} for rows 0 to 15, 248 + place / 2 for row 16. It is
  wiring, where L / 2 is an add on the landing's path (section 5).
- SECDED: the encode at landing (R1), and the decode over three stages
  (option A): rdata into a flop per instance at s+2, the syndrome flopped
  at s+3, the fix at s+4.
- The skid and the restore read-ahead (Flows, Restore), the read rule on
  the credits held (R3), and the write guard (R9).
- The kill: mask, dead mask, drops, union, ack and epoch. No read in
  kill_valid's next cycle, from an own flop of kill_valid (R4b).
- The dead logic for rows and commands.
- Commands, the context map and the queue. No row-0 read in a command's
  landing cycle (R5).
- The restore's divergence state to FET: the RF read at s+1 and the send
  at s+2 (FET (a)). The landing (below) writes the RFs.
- The dones and their order (Output arbitration).
- The `ccv_pca_cru_err` messages.
- The clock enable and the outbound wakes.

**(2) State** (about 11.5k flops; WA's estimate 11.4k).

| Structure | Flops | Notes |
| --- | --- | --- |
| Receive buffer | 4 × 1,120 = 4,480 | each slot holds 8 × 137 encoded, warp 5, row 5, its address 9 and bank 1, and valid, known, Q2's mark and Q2's bank. Encoded at landing (R1). A row before its command, or with it, holds its credit unplaced and is written from the command's capture the cycle after it lands (Q2) |
| rdata flops | 16 × 137 = 2,192 | one per SRAM instance, loaded at s+2 (rdata launches at 23.7). A bank's 8 instances share one enable: DCGE 75.0% high (204 of 272), 100% on random data (Q15) |
| Syndromes | 8 × 9 = 72 | at s+3, per slice, from the read bank's rdata flops |
| ECC events | 109 | ccv_common_err's form: a lead per bank at s+4 (el 2, and elo 2, its copy for the port, NGD-7); at s+5 each instance's flag (16), and per slice the ue (8) and syndrome (72) with the read's row (9). The lead and flags sit behind v3, a lead or a flag held; the rest behind a lead |
| Skid | 2 × 1,034 = 2,068 | corrected rows, warp and row |
| pca_rcu_mig cr_src | 1,034 + ~10 | FLOPPED 0, AVAIL COMB, as rcu_mig's u_dm_src. pay_d is the s+4 fix or the skid's oldest |
| pca_fet_mig cr_src | 220 + ~10 | FA-8's beats: beat b is RF b's rdata, its index and the warp; beat 0's go at s+1, valid at s+2 (FET (a)), the rest one a cycle while FET's credit allows |
| Read pipe | 4 × ~14 | per stage s+1 to s+4: valid, warp, row, bank, reserved, last |
| Context map | 32 × 9 = 288 | valid, dir, place, div, cmd. No per-warp `rows` (R6) |
| Restore queue and next-restore register | 3 × 5 + ptrs, 1 × (5 + 5 + 1) | the next register holds the head's warp and place |
| Read address counters | 2 × 9 | the restore's next address, per bank |
| Tail, credits, reservations, bank busy, write wait | 8 + 3 + 3 + 2 + 3 | bank busy carries the ECC hold with a cycle's margin (Q12); the write wait counts the head's cycles to kWriteGuard 5 (R9) |
| Kill | kill_valid's flop 1, mask and epoch 32 + 2, dead 32, union 32, the sent rows' warps 4 × 5, credits to home 3, pending and the quiet pipe (kp, kqq, kqf, kfq) 4, ack 2 (a keep copy), ack epoch 2 | lazy drop: a dead row is read and dropped at s+4 or the skid, never cancelled in place |
| Done pends, ue stop, cru_err pend | 32 + 1 + 2 | |
| Captures, the reset stage, the enable, wakes | ~20 | ungated lead captures |

Q10's delta against the s+3 plan (9.6k): +2,192 rdata flops, +72
syndromes, −~500 partials, +14 for the fourth pipe stage; the rest is
unchanged. The syndromes sit behind the s+3 valid and the ECC events as
above, so neither is in the 2% (WA had put 104 there). As built, pca_eng
has 11,920 flops and its 2% holds 238 of 238.4: the pipe valids,
counters, bank busy, the lead captures and the skid's enable flops
((4)).

The 16 SRAMs are pca_eng's own instances (PI-28; MACRO-4), and the
flop counts here leave out their bits. Each SRAM is
`ccv_common_sram_1rw` 264 × 137, with read data 2 cycles after `ce`; its
BIST, repair and scan pins are tied off until ccv_pca ports them up
(params/bist.json). There are no RF bits in pca_eng.
Each RF is `ccv_common_rf_1r1w` 31 × 212, with a 1-cycle read, in
pca_eng since PI-28's merge, behind one array gate (`u_rcg`, enabled by the
landing's capture or a read); the landing is its only writer (RF 4's top 4
bits tied 0).

**(3) Ports** (12 / 12 default; budget pairs only where noted).

| Port | Dir | Width | Credit / lead | Out / in |
| --- | --- | --- | --- | --- |
| rcu_pca_mig valid | in | 1 | lead (ungated capture) | 0 / 1 |
| rcu_pca_mig payload | in | 1,034 | the slot enable is the lead flop | **6 / 19** (R1, WA rev 149: 0 at RCU's flop) |
| rcu_pca_mig credit | out | 1 | credit, cr_dst PULSE 1 from a flop | 0 / 12 |
| pca_rcu_mig valid, payload | out | 1, 1,034 | flops | 0 / 12 |
| pca_rcu_mig credit | in | 1 | COMB: into cr_src's go, then the valid flop, and nowhere else (R3) | 0 / 7, cr_src's want-arrival |
| pca_rcu_mig wake, pca_fet_mig wake | out | 1, 1 | each its own flop (NGD-7), one OR of RAU's wake and the busy terms from the landing to the send (below) | 0 / 12 |
| rau_pca_mig wake | in | 1 | into the OR, as a level: RAU holds it from its lead through its command's valid and may let it lapse with no command (re:PI-24, WA rev 174); no armed bit | 0 / 12 |
| pca_fet_mig valid, payload | out | 1, 220 (a beat) | flops | 0 / 12 |
| pca_fet_mig credit | in | 1 | into a flop | 0 / 12 |
| rau_pca_mig valid, payload, credit | in, in, out | 1, cmd, 1 | lead capture; the map is behind it. The landing reads its direction-0 places from the same table. The credit is cr_dst PULSE 1 (every command is taken as it lands), whose one flop is also the lead capture, cl | 0 / 12 |
| pca_rau_mig_done, pca_cru_err | out | | flops | 0 / 12 |
| pca_rau_mig_done wake, pca_cru_err wake | out | 1, 1 | each its own flop (NGD-7): the restore's terms, a demotion captured or open, the tail, a done pending or picked, or ce_alert's level differing from the last sent | 0 / 12 |
| quiesced (qs_cp03h), to pca_csr | out | 1 | a kept flop (NGD-7), high only with no work and no credit out (below); pca_csr ANDs it with the inputs and its own idle into the block's quiesced flop | 0 / 12 |
| fet_pca_mig valid, payload, credit | in, in, out | 1, 220 (a beat), 1 | the landing's lead capture and the beat capture behind it (the word 212, its index 3); the credit is cr_dst PULSE 1 at G+1, its flop. The valid also feeds the quiesced term | 0 / 12 |
| kill_valid; mask, epoch | in | 1; 32, 2 | kill_valid captured ungated; mask and epoch behind it. A kill is taken when its epoch differs from the last taken (kme), so a kill_valid on a gated edge is taken an enabled cycle late | 0 / 12 |
| kill_ack, kill_ack_epoch | out | 1, 2 | flops | 0 / 12 |
| SRAM ce, we (×16) | internal | 1 | own flops through the read and write decisions (CG-5) | ~22.9 to the macro's pin (Q9) |
| SRAM addr (×16) | internal | 9 | per-bank counter flop or slot L, 2:1 by the read decision | ~23.9, the same (Q9) |
| SRAM wdata (×16) | internal | 137 | AND-OR of the 4 slots by a registered one-hot per bank, (* keep *) per 64 bits | ~4 + SRAM_DATA_SETUP 8 |
| SRAM rdata (×16) | internal | 137 | launches at 23.7 | straight into the instance's flop |
| RF re, raddr (×5) | out | 1, 5 | an own flop of the row-0 read decision, at s+1 | RF margin 4 |
| RF rdata (×5) | in | 212 | | into pca_fet_mig's payload flop |
| ce_alert from ccv_common_err | in | 1 | a level, into the cru_err go | 0 / 12 |
| ECC events to ccv_common_err | out | 2 + 16 + 8 + 9 + 72 | flops; the lead from elo, its own copy (NGD-7) | 0 / 12 |

WA asked for the measured SRAM addr, ce and wdata figures with pca_eng
(Q9).

**(4) Clock gating.**
- **Slots.** Each receive slot's 1,106 data, warp and row flops sit behind
  `sd_en` = the lead capture AND the write pointer (own flops); its address
  and bank behind the same OR Q2's mark.
- **rdata flops.** A bank's 8 instance flops sit behind that bank's s+2
  pipe valid (Q15: 75.0% high, the margin is nil; if a later gate measures
  under 75%, the remedy is WA's zero-row skip, a zero flag per place and
  row written at demotion, not a waiver and not per-instance gates).
- **Skid.** Each entry is enabled by the s+4 stage's valid AND the entry's
  pointer.
- **Senders.** The two senders' payloads are enabled by their valid flops,
  inside cr_src.
- **Map.** Behind the command's lead capture OR the registered row-16 and
  `div_in` events.
- **Kill.** Behind the kill_valid capture.
- **Pipe tags.** Behind the restore-active flop, not the read decision
  (about 10 deep, over the 8 an enable cone may have).
- **Skid.** Its entries' enables are flops (e0q, e1q, shq, each
  `(* keep *)`) loaded with the next cycle's value; eng_skid_en asserts
  they match the expression. As one combinational enable, about 1,000
  loads, ABC merged its cone into B1's read logic: 25.8 NGD.
- **Ungated.** The pipe valids, the credit and reservation counters, bank
  busy, the write-wait counter, the lead captures and the skid's enable
  flops: 238 of the 238.4 the 2% allows. The syndromes sit behind the s+3
  valid and the ECC events behind their lead.

Every big group is written once per row or per migration. The block
enable (AR 473) is ccv_common_clk's, driven by one flop of pca_eng's,
`qsc_q` (quiesced, the busy terms' NOR): every valid of work in flight,
the lead captures', each credit not home (no credit input carries a
wake, so a credit landing on a closed edge would be lost), the kill's
pends and an epoch not yet taken, a pending ce_alert change, the
landing's capture, write and div_in, and the leads themselves. An input reaches its D only,
which CG-5 allows. It rises two cycles after the model's idle.

- **Arrays** (MACRO-4, PI-28). Each bank's 8 SRAMs share one
  `ccv_common_array_cg`. With k 8 its DCGE floor is 50% a scenario
  (docs/rtl-coding-style.md, MACRO-4: 75 - 25 (k - 1) / 7 for k up to 8,
  `CCV_DCGE_ARRAY_MIN_PCT` from 8; DA, TI-615), and the gate clears 75%
  all the same. Bank b's enable is its busy flop OR a held receive slot
  whose bank is b OR the restore queue's head live (no ue stop) with its
  next row in b: own flops only, within 8 NGD. A write's ce comes from the
  head slot, which is held (`eng_mark_held`); a read's from the queue's
  head in its bank; bank busy holds the gate open on the edge after either,
  the read data's (DI-90). `eng_acg_ce` asserts that no ce sees a closed
  gate, and the unit bench's lock-step SRAM check fails on a read whose
  data edge was gated. Measured on the cg bench, per bank: never open in
  idle, 85% medium, 97% high, no access on a closed edge (the first form,
  any slot or the head in either bank, measured 67% medium).

**(5) Reset.**
- **Not reset.** The parked rows, the RF, the receive slots' data, the
  rdata flops, the syndromes, the skid data, the pipe tags, the queue
  entries, the map's dir, place and div, and both payload registers. Each
  is guarded per the tab's reset line.
- **Reset.** Every valid, the queue pointers and count, the tail's count,
  the credits, the reservations, bank busy, the write wait, the kill state,
  the ue stop, the pends and the enable.
- **Stage.** One stage, as in item 2's Reset rule, so the credit counters
  are at RCU's stage.

**(6) Deepest paths.**

| Stage | Depth (est.) | Condition |
| --- | --- | --- |
| s+2: rdata into the instance flop | 23.7 launch | no logic between: why option A takes the stage |
| s+3: rdata flop to syndrome flop | ~3 + 15.4 | the bank's 8 flops selected by the pipe's bank tag, then each check bit's full tree |
| s+4: syndrome and data flops to the corrected row, into cr_src's payload or the skid | ~3 + 10.7 + ~3 | the fix, then the 2:1 of fix or skid |
| s+4: syndrome flop to ue and ce (per slice) | ~10 | into the ECC event flops and the ue OR, read at s+5 as `ue_now` |
| s: read decision to SRAM addr | ~23.9 (Q9) | per-bank next-address counters, base L precomputed when the next-restore register loads |
| s: read decision to ce | ~22.9 (Q9) | c, p and q 3-bit flops; R3's "less one if a send from held credits is decided" from flops |
| landing: payload to slot (encode, L) | 19 in-side | R1 |
| credit in to cr_src go to valid flop | 7 + ~4 | COMB, as u_dm_src |

These follow WI-65's rule: decisions read flops, effects are seen at t+1,
and no decision reads another decision of the same cycle. The cross-cycle
cases are:
- The read reserves a credit. The reservation is a flop, and the next read
  sees it.
- The write yields to the read inside one decision block (one cone, never
  two); the read yields to the head once it has waited 5 (R9).
- A done reads the tail's count flop, not the credit landing.

**(7) Checker, formal and bench.**
- **pca_chk** is a checker module, never synthesized. It is bound to
  ccv_pca in the bench and in the formal harness, never in a cg, ngd or
  SV-hosted build. It holds:
  - the model's refusals;
  - A1 to A15 as SVA;
  - the per-warp `rows` count that the RTL drops (R6), with the repeat and
    skip refusals;
  - the ghost bit per row (A13, M1 (a));
  - the bank history (A12);
  - Q8's agreement is gone with the copy (PI-28's merge): the landing
    reads pca_eng's own table and dead mask;
  - Q12, in the word pipeline's form (task 18: the read's bank word is
    flopped once, w3 at s+2, and moves with its read to w4 at s+3, so no
    per-instance rdata flop waits for its fix): the word at s+4 is the one
    the macro returned for that read at s+2, its syndrome the one formed
    from it at s+3. fv_eng proves it (h_word_dec, h_syn_dec under
    FV_READ); it catches CCV_MUT_ENG_ECC_FIX_LATE and
    CCV_MUT_ENG_SYN_BANK.
- **Elaboration.** `CCV_PCA_RESTORE_QUEUE + 1 >= CCV_RAU_MIG_MAX` as an
  elaboration assertion, with the model's static_assert the same (WA rev
  158), once TI's parameters land.
- **Formal (test/pca/; IN's flow).**
  - The harness is pca_eng, with the macros as their behavioral
    models at reduced sizes: places 3 and rows 17. It assumes RAU's order
    (E6, re:PI-14 (2)), outstanding ≤ CCV_RAU_MIG_MAX, and RA's credit
    liveness; the reset as in fv_div's harness (IN-36).
  - Proved: (a) the ghost bits, plus the read-valid property per reset-line
    row; (b) A2 and A5; (c) A3; (d) A4; (e) A12; (f) write wait ≤ 6,
    tail ≤ 1 and kill ack ≤ 28 as safety under the liveness assume; (h)
    A11; and Q8's agreement.
  - M7 (IN's) proves SECDED at (137,128). PCA's own decode is the same
    function split over three flopped stages; its miter (Q3) is fv_eng's
    FV_READ run: against a shadow of each read seen at the SRAM ports, the
    fix, sec, ded, the ue stop and the ECC events at s+4 equal a one-stage
    decode of the word returned at s+2, for all time (k-induction, with
    restores and credits free), not bounded at 24 cycles. The stop's early
    term (a nonzero syndrome with the word's parity even, a stage ahead of
    the fix) implying the fix's ded is a fact of the code alone, proved
    for every word of a slice by test/pca/fv_ded.sv, combinationally.
- **Bench.** test/pca/ grows pca_eng's RTL unit harness. It reuses
  check-pca-unit's stimulus (the random runs, the controls and the injected
  ce and ue) on the Verilator RTL, in lock-step with the C++ model at its
  ports. RTL mutations are bench controls
  (`CCV_MUT_<name>`). It also checks what the SV-hosted top cannot (RI re
  TI-793): PCA raises its pca_rcu_mig and pca_fet_mig wakes at least
  CCV_WAKE_LAT ahead of each send. The bench drives RAU's wake as a level
  from 4 to 10 cycles ahead of each command through its valid, with lapses
  that bring no command, keeps each outbound channel's receiver always
  quiesced as ccv_common_clk would (gated with no wake in the 6 cycles
  before), and runs ccv_common_chk_wake's obligation on it bit for bit: a
  valid while it is owed fails. Mutants WAKE_LATE (RAU's wake dropped) and
  WAKE_NO_SKID (the skid's term dropped) must fail. The earliest
  pca_fet_mig valid is V+4 after the command's lead V, so PCA's own term
  from the lead (a wake at V+1) is too late: RAU's level, held from V-4
  at the latest through V, opens it (re:PI-24, WA rev 174: the trio's wake
  is one level, which may lapse; a receiver keeps no armed bit).
- **The clock enable in the bench.** Every trace runs again behind a
  mirror of ccv_common_clk (`--gate H`, hysteresis 1), quiesced on
  qsc: a closed edge skips the posedge, and any input but kill_valid on
  it fails ("on a gated edge"). qsc must be high from two cycles after
  each model idle (I records) to the next wake. `--cr-lag N` holds FET's,
  RAU's and CRU's credits back N cycles, so a credit is out when the
  gate could close. Mutants QSC_STUCK (never quiesced), KILL_NO_EPOCH
  (a kill on a gated edge lost; gated) and QSC_NO_CREDIT (the credit
  term dropped; gated, lag 6) must fail.
- **Style.** Written to CCV-L31 (IN-43): `logic` only, declare then assign.

### pca_eng's landing (was pca_div)

pca_div, as it was built, is in git history (rtl/pca/pca_div.sv before
PI-28's merge): 1,336 flops, its own place table and dead mask, 9 proofs.
Merged (WA's ruling A on PI-28), the landing is a section of pca_eng:

- **(1)** The capture of fet_pca_mig's beat (FA-8: a 212-bit word and its
  3-bit index, enabled by the lead flop), the write to the RF the beat
  count names (one-hot, the beat landing next) at the warp's place, or the
  drop of a dead warp's beat, at G+1; `fet_pca_mig`'s credit
  (ccv_common_cr_dst, PULSE 1) at G+1 for every beat; and `div_in` at G+2
  after a state's last beat. A kill resets the count, so a state FET cut
  at the kill's mask leaves no beat half counted.
- **(2)** The capture 212 + index 3 + warp 5 + one-hot 32, and the beat
  count's 5 one-hot; the open bits 32 (4
  groups of 8); the RF write's we and waddr, and div_in's 38. The place
  table and the dead mask are pca_eng's (no copy).
- **(3)** fet_pca_mig valid and payload in at 0 / 12, its credit out from a
  flop. The RFs' we, waddr and wdata from flops.
- **(4)** The capture and the open bits gate with their leads; the RFs sit
  behind one array gate, enabled by the capture's valid or a read.
  div_in's warp loads at beat 0 alone (a kept copy of the count's bit 0,
  div_b0h), since the later beats carry the same warp (CG-3, TI-926).
- **(5)** The capture's data is not reset; its valid, the open bits and
  div_in are.
- **(6)** The write's open term (the warp's table entry, a kill not yet
  in the dead mask, a command in the same cycle) is the deepest path.
- **(7)** pca_eng's assertions: eng_div_place, eng_div_e14,
  eng_div_cmd_on_open, eng_div_credit_at_release, eng_div_write_live,
  eng_din_hot, eng_div_once.

**As built:** the bench (eng_tb.cpp) lands a state a few dozen cycles after
each demotion, checks the RF write's place and data against the model's,
and counts rf_writes, div_drops and div_ins; its controls are `--control
ahead` (eng_div_e14) and the mutants CCV_MUT_ENG_DIV_NO_CLEAR,
CCV_MUT_ENG_DIV_DROP_KEEPS_CREDIT and CCV_MUT_ENG_DIV_LATE. Formal
(test/pca/fv_div.sv, now on pca_eng, rows, restores and senders held idle):
10 properties, a proof each, with 3 controls and 5 reach witnesses
(run-formal.sh's header). A write that leaves its warp open (NO_CLEAR)
cannot be seen at the ports, since E14 sends no second state, so
eng_div_cmd_on_open is the check.

## 4. The loop's terms, and where they cross

No term of the 8-cycle loop crosses a module boundary inside PCA.
- **Inside pca_eng.** The credit's landing, cr_src's go, the valid flop
  (T − 1 at RCU), the credit counter, the reservation, the read decision,
  `ce`, the read pipe, SECDED, the skid and the payload register are all in
  pca_eng.
- **Outside PCA.** The loop's other terms (T + 1 to T + 5) are RCU's.
- **The landing.** It is off the loop: `div_in` is a demotion's.

## 5. Rulings asked of WA

**Ruled** (WA revs 148-151 on PI-16; 153, 155, 158 on PI-18 and PI-19).
The items below stay as PI asked them.
- R1 accepted: 6 / 19 on rcu_pca_mig's payload, 0 at RCU's flop (Q1); a
  row before its command holds its credit, placed 0 (Q2).
- R2: option A, final. rdata into a flop per instance at s+2, the syndrome
  flopped at s+3, the fix at s+4; the row's valid at s+4 with skid 2. First
  valid to last credit +2 at the median (37 to 39); D2's 6 and the kill
  ack hold. Shape (b) and option B refused. Q12, Q13, Q14 accepted.
- R3 accepted: c is the credits held at the cycle's start, less one if a
  send from them is decided this cycle; the landing credit enters only
  cr_src's go.
- R4 settled as R4b: a read in kill_valid's cycle goes, none in the next,
  from an own flop of kill_valid; controls pca-read-after-kv and
  pca-kill-pipe-sends. The kill ack reaches 14 at most against 28.
- R5 accepted; landed in the model once RI's idle-R control caught it
  (RI-105, PI-21, PI-22; a82b55db).
- R6, R7 accepted. R8: IN's, once the first reading is in.
- R9 accepted: the head's bank yields after 5 cycles; D2 asserted at 6
  everywhere, control pca-write-guard-7. Worst first valid to last credit
  80 on 1000 seeds, against CCV_PCA_RESTORE_BOUND.
- R10 accepted (rev 153): the fet_pca_mig credit at the RF write or drop.
- FET (a): the RF read at s+1, the send at s+2; control pca-fet-early.
- Q3, Q8 (as revised, rev 155; >= per rev 158), Q9, Q15 closed. Q10 (the
  delta per structure) is in pca_eng's item (2). The busy port (dlead,
  dcap) is not needed (WA re:PI-26, rev 185): FET's ack follows its last
  masked send, and pca_div's dead mask holds until the warp's next
  direction-0 command, so a late state is still dropped (control
  pca-dead-clears-at-ack). pca_div's dlead and dcap outputs are gone
  (PI-26 closed, WA re:PI-26 (2), rev 187), with fv_div's lead_exact. The
  model's bench holds the rule that lets them go: no state of a killed
  lifetime lands at or after its warp's next direction-0 command, the
  command that clears the dead bit; control pca-dead-state-past-cmd (the
  killed state held at FET past the relaunch's command) must fire.

- **R1. Encode at landing.**
  - The SECDED encode moves to the receive slot's D, so the write path is a
    4:1 one-hot mux into wdata.
  - Otherwise wdata misses the SRAM's data setup: mux plus encode plus
    setup is about 26.5. The alternative is a per-bank write register,
    2 × 1,096 flops and a cycle on every write.
  - The slot's L comes from pca_eng's own place table, by the payload's
    warp and row: a 32:1 mux and a three-input 10-bit add.
  - Asked: the budget pair 6 / 19 on rcu_pca_mig's payload. RCU's side
    drives it from cr_src's pay_o flop, so 0 is expected there. This is a
    block boundary port, so the pair is WA's.
- **R2. The split syndrome.**
  - rdata at 16.3 plus a 15.4 syndrome does not fit s+2.
  - PI splits each check bit's XOR tree: 3 levels at s+2 into about 500
    partial flops, and the rest plus the fix at s+3. rdata is held by the
    macro through s+3.
  - The valid stays at s+3, so neither the model nor the frame moves.
  - If check-ngd on a one-slice unit puts s+2 over 25 at 8-input partials,
    PI tries 4-input partials (about 1,000 flops) before asking for a stage.
  - The fallback, a stage, moves the model and the tab's frame (s+4), and
    is WA's to take.
- **R3. The read decision reads only flops.**
  - The landing credit enters cr_src's go only.
  - The model's readRow today counts avail = held + landing (COMB). The
    RTL's c is the credits held at the cycle's start.
  - The RTL can compute what the read decision needs from flops: the
    credits held, less a send made from them in this cycle (the skid's or
    the s+3 row's, both decided from flops). That equals the model's avail
    whenever the landing credit is spent in its own cycle. It is one less
    only when the landing credit lands unspent, and then the read waits a
    cycle. In the model this is `readRow(min(avail, in.rcu_cred))`.
  - Measured (scratch, at COMB): 45/45 unit tests, and run-stats' 101 runs
    match with its 3 controls caught. Over 237 restores, first valid to
    last credit is median 37 and worst 39, and command to done is median 41
    and worst 115: identical to the model today. Write wait is at most 6,
    and the kill ack at most 7. An earlier trial that passed only the held
    credits, without the cycle's own send taken off, failed 17 of 45. That
    was the trial's error, not the rule's.
  - Asked: the tab's read rule reads "c the credits held at the cycle's
    start, less a send from them in that cycle", and the landing credit
    enters only the send.
- **R4. kill_valid stays out of `ce`.**
  - The model starts no read in kill_valid's cycle. The RTL's read decision
    cannot see kill_valid (an input), nor the mask the cycle after.
  - Proposal: reads in kill_valid's cycle and the next go ahead. A killed
    row is dropped from the read pipe or skid when the mask is known, and
    its reservation returns to the pool.
  - The FET send (a go, a D cone) and the done decision still read
    kill_valid. They are not enables.
  - PI tried this in the model: dropping only the kill_valid read gate
    failed 1 of 45 tests (kill_valid_cycle_starts_nothing, which tests the
    rule itself). The test changes to "no killed row sends" and keeps a
    control.
  - The ack bound of 28 keeps its 4 for PCA's mask, decision and flop, since
    a dropped pipe row has no credit out.
- **R5. Restore start, from the command.**
  - The model can read row 0 in the cycle the command is taken (takeCmd,
    then readRow).
  - In the RTL the command's warp, dir and place are payload, so they cannot
    reach `ce` in their own cycle. Row 0 reads at the command's payload + 1
    at the earliest.
  - The bound (first valid to last credit) does not move. Command to done
    moves by 1, which no bound covers (the tab's note). The model aligns.
- **R6. No per-warp `rows`.**
  - The map drops its 5-bit `rows` (160 flops). A demotion closes on row 16
    written, and the restore's count is the read counter.
  - The repeat/skip refusal moves to pca_chk, which keeps the count as a
    checker's state.
- **R7. `div_in` a cycle late.**
  - A demotion whose divergence state is its last piece closes a cycle
    later than the model has it today: the RF write is from staging, and
    `div_in` is a flop.
  - In the kernels, the state comes before the rows (the `div_before_rows`
    bin), so this is rare. The model aligns.
- **R8. pca_eng is a heavy unit.**
  - About 9.6k flops, most of them 1,034-bit-wide registers.
  - PI asks IN to list it in tools/heavy-units.json once its first cg/ngd
    reading is in, as MI did for miu_rec.

**Asked of WA in PI-23** (step 1's reading, below).
- **R1's receive stage.** Under R1 the RTL's earliest write of a row is the
  cycle after its payload lands (the encode and the place lookup fill the
  landing cycle), so its credit is at payload + 2, where the model had + 1.
  The model has it as Config::rx, on by default since WA accepted it
  (re:PI-23 (1); CCV_PCA_RX=0 turns it off); check-skel, check-kernel,
  run-rtl and the stats pass with it, and the 1,000 seeds' worst cases
  (pca-test --rx-worst) move no bound.
- **Q2, a row with its command.** A row that lands in its command's own
  cycle is taken as one before it: written the cycle after. WA accepted
  it (re:PI-23 (2)): run-rtl's with_cmd trace, the bins row_with_cmd
  (model) and with_cmd (eng_tb), and the mutant CCV_MUT_ENG_Q2_EARLY.
- **The address layout** above, accepted (re:PI-23 (3)). The bank is the
  tab's, so no timing moves. Nothing decodes the word as a place and row:
  ccv_common_err logs the physical word and array index (ERR_ROW); a host
  would read place and row from it as word >> 3 and {word[2:0], bank ^
  place[0]} below 248, row 16 and 2 x (word - 248) + bank from it.
  With L, pca_eng's first build read in-flop 24.5 (30.5 with rp's arrival
  of 6) and sad 14.7; with the layout and step 1's other changes, 18.1
  (24.1) and 9.9.

**Step 1 as built** (rtl/pca/pca_eng.sv; test/pca/eng_tb.cpp in lock-step
with the model's row traces, 24 of them, with 4 mutants each caught). Under
Config::rx. check-ngd: flop-flop 14.8, in-flop 18.1, flop-out 10.4; sce
and swe 10.4, sad 9.9, swd 6.0 (Q9's 12). check-cg: 4,681 flops, 4,650 in
14 gates, worst enable 7.6. The place table holds NONE (place 31, past the
last) for no demotion, so it has no valid bits.

## 6. The order PI builds it in

1. Model alignments: done (option A, R3, R4b, R5, R7, R9, R10, FET (a);
   R5 on by default since a82b55db).
2. pca_div: done (rtl/pca/pca_div.sv, its bench and 9 proofs), then
   merged into pca_eng (WA's ruling A on PI-28).
3. pca_eng, a step at a time, each into its unit bench in lock-step with
   the model: rx/write (the encode at landing, R1; step 1, done); then
   read/pipe/decode/skid/send (R3, R4b, R9, FET (a), the SECDED decode
   over its three stages, Q3's miter, the two senders' wakes); then map,
   queue, tail and dones (R5); then kill; then cru_err, enable and the
   other wakes (pca_rau_mig_done, pca_cru_err): all done (step 3b-4).
   The decode is not a module or a step of its own: its 104 ungated flops
   (72 syndromes, 32 ECC events) are in pca_eng's 2% by WA's ruling on
   Q15 (about 230 at 11.5k flops), and a module of about 2,300 flops
   would have 46; and in pca_eng it has no driver before the read
   decision. Its miter (Q3) and Q12's word assertions are in fv_eng (FV_READ),
   the stop's code check in fv_ded.
   Its first cg reading goes to IN for tools/heavy-units.json (R8), and its
   measured SRAM ports and flops to WA (Q9, Q10).
   Step 3b-1, the map, queue, tail and the non-ue dones, as built:
   - **R11** (the model's Config::r11, asked of WA in PI-25): a demotion
     closed by its row-16 write in cycle W pends its done at W+1, so the
     done reads the tail's done flop, never the write decision.
   - **div_in, CG-5.** pca_div sends div_in's warp one-hot as well
     (dinh_cp03h, loaded at each state capture, a write among them, on
     csh, a flop copy of cs, so its enable is 6.3 NGD at 32 loads; on the
     write enable it was 8.8). pca_eng captures it in an
     ungated one-hot flop (dqh) and the map takes it a cycle later; in its
     own cycle div_in reaches only the pick's D and the done credit's go.
   - **Tail.** Per entry a warp one-hot (twh), a thermometer count (tc,
     NS bits, shifted on each done credit) and its done bit, a flop (trd,
     held equal to valid and count 0 by eng_t_done). The tail's done and
     ue masks are an AND-OR over the entries.
   - **Pick.** One-hot throughout: restores first, then demotions, lowest
     warp first, each a prefix mask. The pick flop holds the warp one-hot
     (pkh), or a mark (pks) that div_in's warp, already in dqh, is the
     pick; the binary warp is an encode of that, for the payload only
     (eng_pk_hot). The done credit spends last cycle's go (below,
     step 3b-2).
   - Ungated: dqh (32), the pick (35), the done valid's keep copies.
   - Depth: about 22 NGD flop to flop. dinv 8.5 and docr 8.1 in; dinh
     13.1 in, its same-cycle 32-way AND-OR with the pick's late terms,
     which asks WA for an arrival budget on the din ports (PI-25), as
     rp_cp01h has.
   Step 3b-2, the ue done, pca_cru_err and ce_alert, as built:
   - **pca_cru_err.** One sender (eov, eop, credit eocr), COMB on its
     credit: a ue done sends Err{ue, alert, warp}, a change of the CE
     level Err{0, alert, 0}; both at once send the ue's, which carries the
     new level. The model's step runs alerts, then dones, then errs.
   - **ue gating.** A restore's ue done goes only with an err credit as
     well as a done credit (ue_go), from flops and the two credits, never
     div_in (eng_ue_err).
   - **Deferred spend.** All three COMB senders (pca_rcu_mig,
     pca_rau_mig_done, pca_cru_err) count a send the cycle after, from a
     (* keep *) copy of its valid (mgs, dgs, egs; eng_copies_gs): the
     credit is there while the count less that send is not 0, read as the
     counter's thr at 2, or its ok and no send, or a credit landing now.
     So no go reaches an adder, and the late inputs (div_in, ue_now, the
     credits) reach only the go. The rcu_mig count's readers (B1, the
     tail's thermometer) take the send off on their own side.
   - **The read's port copies (NGD-7).** The SRAM address and enable
     read the read decision from (* keep *) copies of its flops (qvo,
     ueso, b1oko, rzo, fpo, fvqo, fnzo; eng_copies_rd), and the head's
     address is chosen per slot before the bank's mux.
   - Depth: 23.5 NGD flop to flop, 11.8 flop to the SRAM ports, mocr
     10.4 and docr 9.5 in; dinh as in 3b-1 (PI-25).
   Step 3b-3, the kill (lazy drop), as built:
   - **Timing.** kv at K is the lead (a flop, kl, at K+1, when the mask
     km is on the wire: klm = kl & km). kmm and kmv capture it, and kdm,
     the mask at K+2, drops the map, the pends, the tail's entries and
     the FET state of its warps from the flops. The read, the write, the
     sends and the dones take a bubble at K..K+2 (kbb, and dkb_n for the
     dones), the model's killBubble (PI-26). Sends go on at K+1; a dead
     row is still read and drops at s+3/s+4 (d3k, d4k), its credit back.
   - **Tail at the kill.** A ue at s+4 loads B at K+1 whether its row is
     dead or not (no kill on that path, NGD-1); its entry leaves at K+2
     (tkd) with the rest of the warp's.
   - **Clock gating.** Each tail entry's warp and kind load on their own
     enable (twl_en), from flops: the load's candidates, a superset of the
     real loads (eng_t_twl). w16h loads on hk & hr[WR-1], pkh on any pend
     source (pd, dqh, w16v, trd): each is read only in the cycle after a
     real load, so a spurious load is harmless, and each enable is within
     8 NGD. dm loads on kl, or on a command landing (cl) while a warp is
     dead (CG-3). pca_eng's 2% holds 231 of its 236 flops.
   - **Port copies (NGD-7).** bzo, skro, wc5o and kbbo are (* keep *)
     copies for the SRAM ports; t3h and t4h hold the s+3 and s+4 warps
     one-hot for the kill's AND-OR.
   - **Depth.** 24.0 NGD flop to flop. km, cp, mocr and kv reach a flop
     17.0, 17.4, 13.3 and 12.0 after arrival, under arrival budgets of
     6.0 on those four ports (PI-27, signed by WA at re:PI-27, paired: each
     sender records out at most 6), as rp and the din ports have. km has
     the least slack; if a run puts it over 25, WA's pre-ruled remedy is
     to register the decoded mask here and drop at K+3, not K+2.
   Step 3b-4, the other wakes and the clock enable, as built:
   - **Wakes.** dowk and eowk, one term (wkd) of the restore's wake
     terms, a demotion captured (cmv) or open (tk), the tail (tv), a done
     pending (pd, pdu) or picked (pkv), and ce_alert against the last
     sent. Mutants DWAKE_NO_MAP and EWAKE_NO_ALERT.
   - **Quiesced.** qsc_q (above, (4)), from flops and the leads; the
     wake terms repeated unmutated, so the wake mutants leave it alone.
   - **Kill epoch.** pca_eng and pca_div keep the last epoch taken (kme,
     2 flops each) and take a kill when it differs, so the kill needs no
     wake (pca-spec, Clock gating).
   - pca_eng's 2% holds 235 of its 236.1 flops; pca_div's 16 of 27.4.
     Depth 24.3 NGD flop to flop.
   Step 3b-5, ahead of the block top, as built:
   - **ECC events** in ccv_common_err's form ((2), (3)): mutants ECC_BANK
     (a flag on the other bank's instances) and ECC_ROW (the row of the
     read a stage behind); the model's rr_ce_r1 and rr_ce_r3 traces put a
     ce on rows 1 and 3, where the row matters.
   - **The skid's enables** are flops ((4)).
   - **rau_pca_mig's credit** is a cr_dst, PULSE 1 (TI-537), u_ccr, whose
     flop is the command's lead capture cl, as RAU's CSR credit is its
     request's. A separate cl, kept, merged with the pulse flop all the
     same and left sce, swe and sad 15.6, 15.3 and 12.4 after their flops
     (the fanout term); one flop leaves them 11.9. Mutant CCR_RL (the
     credit lost when a row lands the same cycle).
   - pca_eng, with the SRAMs inside: 11,920 flops, 238 of 238.4 in the
     2%; 24.3 NGD flop to flop. The SRAMs' addr setup (13.1, so 11.9
     from the flops, NGD-8) took two changes: the head's address is one
     AND-OR over the one-hot hpa, and the mark's address one raddr on
     the head's row beside it (not one a slot); pbs drops its ~pm term
     (pm and skr exclusive, eng_pm_skr).
   - With the landing merged (PI-28): 13,075 flops, 242 of 261.5 in the
     2%; 24.0 NGD flop to flop, 18.7 in, 1.4 out. The address is muxed
     once a bank and kept (bad), so rdxo selects AW bits a bank, not a
     mux an instance: without it the select's 89 loads cost 1.8 NGD and
     left bank 1's addr at 12.8.
   - FA-8's beats (fet_pca_mig and pca_fet_mig, 212-bit words, 3-bit
     index): 11,459 flops, 229.2 allowed and 208 auto-waived in the 2%;
     23.5 NGD flop to flop, 18.7 in, 1.4 out. The port left the queue's
     kill compaction at 25.7 (map's noise on an unchanged path, t4wc's
     compare to qp): the ue's pop (qpu) fed entry 0's stay and so every
     prefix count. Entries 1 up now compact among themselves, and entry
     0's stay, the pop's AND, picks at the end whether they land a slot
     up behind it or from slot 0 (one 2:1 a bit). fv_eng's write side
     holds the beat counters idle (h_beats: no beat lands, no state goes,
     the next of each is beat 0); without it neither `all` nor `kill all`
     closes by induction, from the counters' unreachable values.
   The kill's write-side proof (fv_eng FV_KILL, test/pca/run-formal.sh):
   - kills are free, each with its own epoch (ke follows kv). The shadow
     keeps the dead mask, each held row's dead bit (the mask at its
     landing, or a kill while it waits), the union since the last ack
     and the epoch. Claims: a dead row is never written (write_live). It
     is dropped with its credit (credit_exact). The ack rises only with
     no union row held but the one landing now (ack_quiet). It carries
     the kill's epoch (ack_epoch), and is low behind a new kill
     (ack_falls). Controls KILL_HELD_LIVE and KILL_ACK_HELD. Witnesses:
     a drop, an ack, a killed warp's row written after its command, and
     a row held live and then killed.
   - Two RTL fixes came from it. The union (ku) took kfq's clear as its
     enable, so its first value after reset was garbage until the first
     ack. A mask landing with no kill pending now starts it afresh, and
     ku_en is kl alone. Q2's mark could land on a dead slot in the cycle
     it dropped unplaced, leaving pm on a free slot (eng_mark_held). Q2
     now marks a live slot only (ms takes ~sdk).
   - Three helpers close the induction. A dead row's warp was killed and
     a live row's warp is not dead (kq_ok). A warp commanded two cycles
     back that the table no longer holds is dead. With nothing sent the
     count of pca_rcu_mig credits stays at its reset value, so the kill's
     count (kc) is 0 when no kill is pending. Without them h_slots, h_map
     and h_ack each fail the induction step; with them every assertion
     holds at once, by k-induction (about 8 minutes, IND_T 900).
4. pca_chk and the two-module formal harness (IN's flow), as the modules
   land, with Q8's agreement and Q12's assertions.
