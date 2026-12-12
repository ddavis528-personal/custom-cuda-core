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
| 1 | pca_eng | receive buffer (4 slots, encoded at landing), the write decision, bank busy, context map, restore queue, next-restore register, restore tail, read decision, credit count and reservations, read pipe s+1..s+3, the split SECDED, skid, ue stop, kill state, dead mask, ack, done pends, the `ccv_pca_cru_err` sender, ECC event flops, clock enable, wakes | pca_rcu_mig, pca_fet_mig, pca_rau_mig_done, pca_cru_err, kill_ack; every SRAM's ce, we, addr and wdata; every RF's re and raddr | rcu_pca_mig, rau_pca_mig, kill (valid, mask, epoch); div_in from pca_div | 9,600 |
| 2 | pca_div | divergence staging, a direction-0 place table (its own copy), a dead mask (its own copy), the RF write | every RF's we, waddr and wdata; div_in to pca_eng | fet_pca_mig; rau_pca_mig and kill by wire beside pca_eng | 1,350 |
| 3 | ccv_common_err (TI's, N = 16) | CE and UE counts, ERR_CTRL, the CSR star | csr_rsp, ce_alert to pca_eng | csr_req; the 16 instances' ce and ue events from pca_eng's flops | TI's unit |

The parent, ccv_pca, only wires these three children with the 16 SRAMs and
the 5 RFs. An input that two modules read (`rau_pca_mig`, the kill) fans out
as a wire, and nothing sits between the children. PCA totals about 11.0k
flops.

## 2. Rules between the modules

- **One owner per channel.**
  - pca_eng owns every output but the RF's write port.
  - A ue done and its `ccv_pca_cru_err` ue must leave in the same cycle.
    Both senders are therefore pca_eng's.
  - `rau_pca_mig`'s credit is pca_eng's. pca_div captures the same command
    by wire, with its own lead flop, and returns nothing.
- **Duplicated state, checked.** pca_div keeps its own direction-0 place per
  warp, and its own dead mask, from the same inputs pca_eng reads. This keeps
  the RF's `we` off any input.
  - The checker (item 7) asserts that the two copies agree every cycle.
  - The copies are 160 + 32 + 32 flops.
- **One crossing, a release a cycle late.** pca_div raises `div_in` (a flop:
  valid and warp) the cycle after its RF write. pca_eng sets the map entry's
  `div` from it. That is the model's one alignment from the split (R7 below).
- **Kill.** pca_eng and pca_div each capture `kill_valid` (1 flop, ungated)
  and the mask and epoch a cycle later, under their own captured valid. No
  decision reads another module's kill flop.
- **Reset.** `rst_n` reaches each child as a wire. Each child flops it in
  exactly one stage, as RCU's rcu_mig does (`rst_cr01h_n`), so that PCA's
  credit counters and RCU's ends come out of reset in the same cycle (RA 185
  (9); RST-2 across the two blocks). The stage is copied with (* keep *) per
  flop group where its fanout needs it.

## 3. Per module: the seven items

### pca_eng

**(1) Job and the spec items it owns.**
- Rows: write, read, order (contract 5), and credits.
- Places and banks: L = place × 17 + row, bank = L mod 2.
- SECDED decode, and the encode at landing.
- The skid and the restore read-ahead (Flows, Restore).
- The kill: mask, dead mask, drops, union, ack and epoch.
- The dead logic for rows and commands.
- Commands, the context map and the queue.
- The dones and their order (Output arbitration).
- The `ccv_pca_cru_err` messages.
- The clock enable and the outbound wakes.

**(2) State.**

| Structure | Flops | Notes |
| --- | --- | --- |
| Receive buffer | 4 × 1,120 = 4,480 | each slot holds 8 × 137 encoded, warp 5, row 5, L 10 and valid/placed. It is encoded at landing (R1) |
| Skid | 2 × 1,034 = 2,068 | corrected rows, warp and row |
| pca_rcu_mig cr_src | 1,034 + ~10 | FLOPPED 0, AVAIL COMB, the same form as rcu_mig's u_dm_src. pay_d is the s+3 fix output or the skid's oldest entry |
| pca_fet_mig cr_src | 1,056 + ~10 | pay_d is the RF's rdata at s+1. Its go is at s, so its valid is at s+1 and its payload at s+2 |
| Partial syndromes | ~500 | at s+2: 3 XOR levels of each check bit's tree, per slice (R2) |
| ECC events | 32 | per instance ce and ue, at s+3. They feed ccv_common_err and the per-slice ue OR at s+4 |
| Read pipe | 3 × ~14 | per stage: valid, warp, row, bank, reserved, last |
| Context map | 32 × 9 = 288 | valid, dir, place, div, cmd. The per-warp `rows` field is dropped (R6) |
| Restore queue and next-restore register | 3 × 5 + ptrs, 1 × (5 + 10 + 1) | the next register holds the head's warp and base L = place × 17 |
| Read address counters | 2 × 9 | the restore's next address, per bank |
| Tail, credits, reservations, bank busy | 8 + 3 + 3 + 2 | |
| Kill | epoch 2, mask 32, union 32, dead 32, last acked 2, state 2, send/home counts 2 × 6 | |
| Done pends, ue stop, cru_err pend | 32 + 1 + 2 | |
| Captures, the reset stage, the enable, wakes | ~20 | ungated lead captures; they count against the 2% |

There are no SRAM or RF bits in pca_eng. Each SRAM is
`ccv_common_sram_1rw` 264 × 137, and its read data comes 2 cycles after
`ce`. Each RF is `ccv_common_rf_1r1w` 31 × 212, with a 1-cycle read.

**(3) Ports** (12 / 12 default; budget pairs asked only where noted).

| Port | Dir | Width | Credit / lead | Out / in |
| --- | --- | --- | --- | --- |
| rcu_pca_mig valid | in | 1 | lead (ungated capture) | 0 / 1 |
| rcu_pca_mig payload | in | 1,034 | the slot enable is the lead flop | **6 / 19** (R1: encode 14.5 plus the L add from the place table, in parallel) |
| rcu_pca_mig credit | out | 1 | credit, cr_dst PULSE 1 from a flop | 0 / 12 |
| pca_rcu_mig valid, payload | out | 1, 1,034 | flops | 0 / 12 |
| pca_rcu_mig credit | in | 1 | COMB: into cr_src's go, then the valid flop, and nowhere else (R3) | 0 / 7, cr_src's want-arrival |
| pca_fet_mig valid, payload | out | 1, 1,056 | flops | 0 / 12 |
| pca_fet_mig credit | in | 1 | into a flop | 0 / 12 |
| rau_pca_mig valid, payload, credit | in, in, out | 1, cmd, 1 | lead capture; the map is behind it | 0 / 12 |
| pca_rau_mig_done, pca_cru_err | out | | flops | 0 / 12 |
| kill_valid; mask, epoch | in | 1; 32, 2 | kill_valid captured ungated; the mask and epoch are behind that capture | 0 / 12 |
| kill_ack, kill_ack_epoch | out | 1, 2 | flops | 0 / 12 |
| SRAM ce, we (×16) | out | 1 | from own flops through the read and write decisions (CG-5) | macro: decode + SRAM_ADDR_MARGIN (R4) |
| SRAM addr (×16) | out | 9 | per-bank counter flop or slot L, 2:1 by the read decision | about 9 + 2 + decode + 6, about 22 (R4) |
| SRAM wdata (×16) | out | 137 | AND-OR of the 4 slots by a registered one-hot per bank, (* keep *) per 64 bits | ~4 + SRAM_DATA_SETUP 8 |
| SRAM rdata (×16) | in | 137 | launches at about 16.3 | partials, 3 levels (R2) |
| RF re, raddr (×5) | out | 1, 5 | the read decision of row 0 | RF margin 4 |
| RF rdata (×5) | in | 212 | | into the FET payload flop |
| div_in from pca_div | in | 1 + 5 | a flop | 0 / 12 |
| ce_alert from ccv_common_err | in | 1 | a level, into the cru_err go | 0 / 12 |
| ECC events to ccv_common_err | out | 32 | flops | 0 / 12 |

**(4) Clock gating.**
- **Slots.** Each receive slot's 1,120 flops sit behind `slot<j>_en` = the
  lead capture AND the write pointer (own flops), plus the slot's placed bit
  for L.
- **Skid and partials.** Each skid entry is enabled by the s+3 stage's valid
  AND the entry's pointer. The partials are enabled by the s+2 valid.
- **Senders.** The two senders' payloads are enabled by their valid flops,
  inside cr_src.
- **Map.** The map sits behind the command's lead capture OR the registered
  row-16 and `div_in` events.
- **Kill.** The kill registers sit behind the kill_valid capture.
- **Pipe tags.** The pipe's tags sit behind the restore-active flop, not the
  read decision (about 10 deep, over the 8 an enable cone may have).
- **Ungated.** The pipe valids, the credit and reservation counters, bank
  busy and the lead captures are ungated, about 40 flops: under 2% of 9.6k
  (192).

Every big group is written once per row or per migration, so DCGE in idle,
vadd and swap should sit well over 75%. The 8-flop rule is met by every
gate but the counters, which are in the 2%. The block enable (AR 473) is one
flop, `pca_en_q`. Its D ORs the busy terms of the Clock gating paragraph
with the inbound wakes and pca_div's busy flop. Its enable cone is that
flop: an input reaches its D only, which CG-5 allows.

**(5) Reset.**
- **Not reset.** The parked rows, the RF, the receive slots' data, the skid
  data, the partials, the pipe tags, the queue entries, the map's dir, place
  and div, and both payload registers. Each is guarded per the tab's reset
  line.
- **Reset.** Every valid, the queue pointers and count, the tail's count,
  the credits, the reservations, bank busy, the kill state, the ue stop, the
  pends and the enable.
- **Stage.** One stage, as in item 2's Reset rule, so the credit counters
  are at RCU's stage.

**(6) Deepest paths, and what to do first.**

| Stage | Depth (est.) | Condition |
| --- | --- | --- |
| s+2: rdata to partial syndrome | 16.3 + 7.7 = 24.0 / ~25 | 8-input partials. Weight-5 columns fan rdata to 5 trees, so fanout costs about one level. **First thing measured**: a one-slice unit. Fallback: 4-input partials (16.3 + 5.1, about 1,000 flops), then R2's extra stage |
| s+3: partials to corrected row, into the cr_src payload or skid | 7.7 + 10.7 = 18.4; data → q 16.3 + 3.1 = 19.4 | rdata holds through s+3, because the same bank's next data is at s+4 |
| s+3: partials to ue (per slice) | 7.7 + 15.4 = 23.1 | per-slice ded flops. The 8-way OR is read at s+4 as `ue_now`. It is the model's "from the cycle after s+3" |
| s: read decision to SRAM addr | 9 + 2 + decode + 6 ≈ 22 | per-bank next-address counters, and base L precomputed when the next-restore register loads. No multiply or add on the path |
| s: read decision to ce | ~10 + margin | c, p and q are 3-bit flops. The compare is precomputed where it can be |
| landing: payload to slot (encode, L) | 19 in-side | R1 |
| credit in to cr_src go to valid flop | 7 + ~4 | COMB, as u_dm_src |

These follow WI-65's rule: decisions read flops, effects are seen at t+1,
and no decision reads another decision of the same cycle. The cross-cycle
cases are:
- The read reserves a credit. The reservation is a flop, and the next read
  sees it.
- The write yields to the read inside one decision block (one cone, never
  two).
- A done reads the tail's count flop, not the credit landing.

**(7) Checker, formal and bench.**
- **pca_chk** is a checker module, never synthesized. It is bound to
  ccv_pca in the bench and in the formal harness, never in a cg, ngd or
  SV-hosted build. It holds:
  - the model's refusals;
  - A1 to A15 as SVA;
  - the per-warp `rows` count that the RTL drops (R6);
  - the ghost bit per row (A13, M1 (a));
  - the bank history (A12);
  - the copy-agreement asserts for pca_div.
- **Formal (test/pca/formal/; IN's flow).**
  - The harness is pca_eng with pca_div, with the macros as their behavioral
    models at reduced sizes: places 3 and rows 17. It assumes RAU's order
    (E6, re:PI-14 (2)), outstanding ≤ CCV_RAU_MIG_MAX, and RA's credit
    liveness.
  - Proved: (a) the ghost bits, plus the read-valid property per reset-line
    row; (b) A2 and A5; (c) A3; (d) A4; (e) A12; (f) write wait ≤ 6,
    tail ≤ 1 and kill ack ≤ 28 as safety under the liveness assume; and
    (h) A11.
  - M7 (IN's) proves SECDED at (137,128). PCA's split decode then needs
    one more step: an equivalence of the partial-XOR plus combine against
    ccv_common_secded_syn and fix. That is a small miter, and PI writes it.
- **Bench.** test/pca/ grows an RTL unit harness. It reuses
  check-pca-unit's stimulus (the random runs, the controls and the
  injected ce and ue) on the Verilator RTL, in lock-step with the C++ model
  at its ports. RTL mutations are bench controls (`CCV_MUT_<name>`), as
  RAU's are.

### pca_div

**(1)** The divergence state's write side:
- staging;
- the RF write by place;
- the drop of a dead warp's state;
- `fet_pca_mig`'s credit;
- `div_in`.

**(2)**
- Staging: 1,056 flops.
- Place table: 32 × 6 = 192.
- Dead mask: 32.
- Kill capture: about 36.
- Captures: about 10.
- `div_in`: 6.

**(3)**
- fet_pca_mig: valid (lead) and payload in, at 0 / 12; credit out, from a
  flop.
- rau_pca_mig and kill by wire: 0 / 12.
- RF we, waddr and wdata (×5): wdata comes straight from the staging flops,
  plus the RF data setup of 6.
- div_in out: a flop.

**(4)** Staging sits behind the lead capture. The table and the dead mask
sit behind their channels' captures. All of it gates well. The ungated
captures are about 4 flops.

**(5)** The staging data is not reset; its valid, the table's valids and the
dead mask are. One stage.

**(6)** Shallow, under 12 everywhere. The RF write is from flops: `we` is
staging valid AND placed.

**(7)** The copy asserts (pca_chk); the RF read-before-write, as the macro
holds it. The formal harness includes it.

**As built** (rtl/pca/pca_div.sv; WA's (C), rev 157):
- 1,336 flops: the capture 1,088 (state, warp, one-hot), the place table and
  open bits 4 × 48 (a group of 8 warps a gate, its places AND-OR on D), the
  dead mask 32, the kill mask 32, the command 10; 14 ungated (leads, the
  reset's two stages, the credit, div_in). check-cg: 7 gates, enables at
  most 6.5 NGD, DCGE 99% or more in medium and high.
- check-ngd: flop to flop 13.6, in 9.0, out 11.4: the default 12 / 12, no
  budget file.
- The unit bench (test/pca/div_tb.cpp, test/pca/run-rtl.sh): random
  stimulus against a value model, with its coverage bins, and the PCA
  model's own runs replayed cycle by cycle (pca-test --div-trace). Controls:
  ahead (div_e14), and the mutants CCV_MUT_DIV_NO_CLEAR and
  CCV_MUT_DIV_DROP_KEEPS_CREDIT, which the bench catches before any
  assertion.
- Formal (test/pca/fv_div.sv, test/pca/run-formal.sh): 9 properties by
  PDR at full parameters, with 3 controls and 5 reach witnesses. The credit
  end, ccv_common_cr_dst at PULSE 1, has no assertion of its own (owed_bound
  and land_one are its PULSE 0 branch's); a target that names no assertion
  now fails the run rather than proving nothing. A write
  that leaves its warp open (NO_CLEAR) cannot be seen at pca_div's ports,
  since E14 sends no second state, so its own div_cmd_on_open is the check.
  Q8's two-way agreement waits for pca_eng's harness.
- Not in the gate yet: run-rtl.sh needs a section (a row to IN).

## 4. The loop's terms, and where they cross

No term of the 8-cycle loop crosses a module boundary inside PCA.
- **Inside pca_eng.** The credit's landing, cr_src's go, the valid flop
  (T − 1 at RCU), the credit counter, the reservation, the read decision,
  `ce`, the read pipe, SECDED, the skid and the payload register are all in
  pca_eng.
- **Outside PCA.** The loop's other terms (T + 1 to T + 5) are RCU's.
- **pca_div.** It is off the loop. Its one crossing, `div_in`, is a
  demotion's.

## 5. Rulings asked of WA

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

## 6. The order PI builds it in

1. Model alignments R4, R5 and R7 in sim/pca/ (R3 is measured), each measured (unit tests,
   kernels, stats, the M0 runs). WA's rulings first.
2. The one-slice SECDED unit: partials, combine and fix, check-ngd (R2).
3. pca_div, then pca_eng in the order: rx/write, then read/pipe/skid/send,
   then map, queue, tail and dones, then kill, then cru_err, enable and
   wakes. Each step goes into the unit bench in lock-step with the model.
4. pca_chk and the formal harness (IN's flow), as the modules land.
