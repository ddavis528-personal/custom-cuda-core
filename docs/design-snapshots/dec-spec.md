<!-- design-snapshot url=https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 tab=DEC rev=101 exported=2026-12-26 status=living -->
> **Snapshot: do not edit.** Exported from *CCV per-block architecture specs*, tab *DEC*, at revision 101 on 2026-12-26 ([live doc](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# DEC — decode

**Owner: FA**, the FET and DEC block architect (Daniel, 2026-12-17). AR no longer edits this tab; a change comes to FA as a register row. FA’s first pass (2026-12-17) is under *Internals, mechanisms, risks*, for AR’s review. The port tables below still show today’s schema; the changes in flight are listed in D8.

Block D, `ccv_dec`, one instance. Format decode, 6-wide output, and two separate illegal-instruction obligations: reserved fields must be zero, and a legal field must not hold an unallocated value (`srd` selectors 4 to 15). The second is a range comparison, not a zero comparison, so allocating a selector later is a one-line change. Selector 2 (%lanectx, O-64) decodes to imm\_kind 4. Selector 3 (%privoff, ISA O-83, IS-24 option W, adopted by DA 2026-10-26) decodes to imm\_kind 5: a device constant, 3 × CCV\_LANE\_CONTEXTS, which OOE substitutes with no per-slot state (OA's rev 255). A call's link value decodes to imm\_kind 6, which OOE substitutes at rename with pc\[31:0\] + bytes(ilen) (RA-18, AR's rev 264); it waits on TI's schema row for imm\_kind 6.

Drafted 2026-09-27 from the repository at Stage 3. Everything under **Scope and ports** is generated from `schema/interfaces.json` and the parameter packages, so it is settled; **Internals** is not drafted and belongs to the block's Stage 4 session.

## Scope and ports

**In**

| Channel | From | Rate | Bits per slot | Wires | What it carries |
| --- | --- | --- | --- | --- | --- |
| `ccv_fet_dec_instr` | FET | 8 | 162 | 1,321 | Fetched, length-decoded, aligned instruction words, two per warp across all four tier-1 warps; on a branch, FET's checkpoint and predicted direction; the PC group's mask and fetch epoch, the final-exit and all-waiting marks, and the fetch fault. |

**Out**

| Channel | To | Rate | Bits per slot | Wires | What it carries |
| --- | --- | --- | --- | --- | --- |
| `ccv_dec_ooe_uop` | OOE | 6 | 236 | 1,435 | Format-decoded operations with architectural register names, the predicate guard and destination as separate fields, the immediate and scale enable, on a branch FET's checkpoint and prediction, and the decoded scheduling attributes OOE schedules on; six per cycle into the queue ahead of rename. |

Wires count each slot's valid, credit and stall with its payload, times the rate, plus the channel instance's wake; the trace sideband is excluded. Eight instructions in, six uops out: the decode width is `CCV_DECODE_WIDTH` = 6 (tunable), and the queue ahead of rename in OOE absorbs the difference. DEC's credit pool for that queue (ooe\_decq) is CCV\_P\_DECQ = 15 entries, shared across warps under OOE's per-warp maximum (CCV\_P\_DECQ\_WARP\_MAX, unchanged); 13 before (DA, 2026-11-04, answering OA rev 323; register OA rev 327). OOE frees an entry a cycle late (decq\_free\_lag 1), which DEC sees only as a credit returned a cycle later.

**Sidebands**

- **Kill:** receives the broadcast from RAU, `kill_valid` a cycle ahead of `kill_warp_mask` and `kill_epoch`, outside credits. It acks once quiesced, not merely stopped: it holds no state for the killed warps, and its last message on their behalf, on `ccv_dec_ooe_uop`, has landed (RA-14). `kill_ack` is a level, held with `kill_ack_epoch` equal to the `kill_epoch` it answers until the next kill clears it; a kill during the wait is answered once, with the new epoch (RA-23).
- **CSR:** a credited request/response port from CRU; the clock gate's override and thresholds are among its CSRs (Q-47).
- **Wake:** 1 inbound channel wake, ORed into its clock gate's registered wake; it drives the wake of the channel it sends on, at least `CCV_WAKE_LAT` = 4 cycles before valid.
- **Clock:** `core_clk` ungated, gated inside by its `ccv_clk_gate`; `clk_gated` out to the checker bank under `CCV_CHECK` only.

## Payloads it drives

Each width comes from its parameter; the tier says whether it is fixed (settled), a placeholder the session sets (provisional), or an encoding never decided (preliminary).

**`ccv_dec_ooe_uop`** to OOE, rate 6, 236 bits per slot (ordering by `warp_id`: ordered within a warp, free between warps). warp\_id and fetch\_epoch are lead fields: DEC drives each slot's pair with its valid, a cycle ahead of the rest of the payload, as the lane mask leads (AR 380 on OA 432; DA tab rev 127; schema lead\_fields in TI's 3eb6e8d0, TI-482). Both come with the fetch group on ccv\_fet\_dec\_instr, before decode, so DEC's last stage flops them a stage earlier and adds no cycle. `src_arch` holds two sources and `src2_arch` the third (Format A's rs2, such as `mad.lo`'s and `dp4`'s accumulator input); `dst_arch` is always the destination. The predicate guard and the predicate destination are separate fields (`pred_guard` with `pred_neg`, `pred_dst` with `pred_we`), as ISA Format C carries them, so `@P0 setp P1` is one instruction. `imm` is always the architectural immediate. A branch's is its encoded halfword offset from the next instruction, and `ilen` (the instruction length code, as on `ccv_fet_dec_instr`) rides beside it, so OOE computes the target as `pc` + bytes(`ilen`) + 2 · `imm`; DEC no longer folds the length in (A-8).

`checkpoint_id` and `pred_taken` pass through from FET on a branch (don't-care otherwise). OOE compares RCU's resolved outcome with `pred_taken` to detect a mispredict, then names the checkpoint on `ccv_ooe_fet_redirect` (A-42). That is DEC's whole part in branch recovery: it carries the two fields and interprets neither.

`sched_attr` (A-66, custom-cuda-core `1077054`) carries the scheduling attributes, decoded here so that OOE never decodes `opcode`, whose encoding is preliminary and expected to churn. It is 21 bits (`CCV_P_W_SCHED_ATTR`, preliminary, churn medium), MSB first:

- `commit_width`, `ret`, `pair_second`, `pair_first`: one bit each (a chwidth.multi sibling that commits its width at retire, AR-24 (c); a ret, whose target OOE takes from RCU's done, AR-24 (b); a pair's two decode slots under one ROB entry, TI-39);
- `bypass_group`\[3\]: the codes of `CCV_P_BYP_GROUPS`, 0 (don't-care) for an op that writes no result and reads no GPR (OI-16);
- `rs_miu`, `exec_rcu`, `cross_lane`, `writes_gpr`, `writes_pred`: one bit each;
- `mem_kind`\[2\]: load, store, atomic, fence;
- `branch`: one bit;
- `serial`\[3\]: 0 none, 1 chwidth, 2 barrier wait, 3 exit, 4 barrier arrive, 5 to 7 spare (TI-41; exit, TI-1);
- **Barrier release (AR 505 on MA-68; OA 617, RA 209; TI-719, behind CCV\_BAR\_RELEASE, default 1).** Every arrive carries CTA-scope release, so a barrier orders the arriving warp's older .shared and .global stores before any warp leaves its wait. An unguarded arrive (bar.arrive, or the arrive half of bar.sync's crack) is one uop: serial 4 (barrier arrive) and memory kind fence (mem\_op 0xE, scope CTA, ordering release). OOE reports it to SYU only on MIU's completion of the fence. A guarded arrive is cracked by DEC into a C\_FENCE (CTA, release) followed by the arrive, because its guard lanes return only on RCU's done; in-order retire then gives the same ordering. bar.wait needs no fence: it holds the warp at fetch until every arrive has completed. No interface field changes.
- `lat_class`\[3\]: 0 RCU, 1 lane, 2 L1-contracted load, 3 on completion, 4 SFU at `CCV_LAT_SFU`, 5 warp-collective at `CCV_LAT_COLLECTIVE`, 6 and 7 spare.

DEC owns the opcode-to-attribute table, fed by the LANE and RCU op-class list (A-62). `mem_kind` is don't-care unless `rs_miu` is set. DEC also decodes the memop's `mem_op`, `space` and `ordering` and delivers them on this channel (A-68). OOE copies them to `ccv_ooe_miu_memop` unexamined, so opcode decoding lives only here. DEC never emits `mem_op` 0xF, OOE's bulk discard (V-52); the stub refuses to.

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `pc` | 64 | `CCV_W_VA` (settled) |
| `group_mask` | 32 | `CCV_W_LANE_MASK` (settled) |
| `fetch_epoch` | 3 | `CCV_P_W_FETCH_EPOCH` (provisional) |
| `uop_class` | 3 | `CCV_L_W_CLASS` (preliminary) |
| `sched_attr` | 21 | `CCV_P_W_SCHED_ATTR` (preliminary) |
| `mem_op` | 4 | `CCV_L_W_MEM_OP` (preliminary) |
| `space` | 1 | `CCV_L_W_SPACE` (settled) |
| `ordering` | 5 | `CCV_L_W_ORDERING` (settled) |
| `opcode` | 9 | `CCV_L_W_OPCODE` (preliminary) |
| `src_arch` | 8 | `CCV_W_ARCH_REG` (settled) |
| `src2_arch` | 4 | `CCV_W_ARCH_REG` (settled) |
| `dst_arch` | 4 | `CCV_W_ARCH_REG` (settled) |
| `pred_guard` | 2 | `CCV_W_ARCH_PRED` (settled) |
| `pred_neg` | 1 | literal |
| `pred_dst` | 2 | `CCV_W_ARCH_PRED` (settled) |
| `pred_we` | 1 | literal |
| `src_valid` | 3 | literal |
| `pred_use` | 2 | literal |
| `imm_kind` | 3 | literal |
| `imm` | 32 | `CCV_P_W_IMM` (provisional) |
| `ilen` | 2 | `CCV_W_ILEN` (settled) |
| `checkpoint_id` | 2 | `CCV_P_W_CKPT_ID` (provisional) |
| `pred_taken` | 1 | literal |
| `scale_en` | 1 | literal |
| `cause` | 4 | `CCV_W_FAULT_CAUSE` (settled) |
| `fmt_rsv` | 4 | `2**CCV_W_CHWIDTH` (settled) |
| `fmt_opnd` | 2 | literal |
| `final_exit` | 1 | literal |
| `all_waiting` | 1 | literal |
| `slot_form` | 1 | literal |
| `arg_slot` | 4 | literal |
| `local_form` | 1 | literal |
| `xfer_size` | 2 | literal |
| `xfer_signed` | 1 | literal |

## What the S1 model does today

Decodes the bytes FET delivers, and checks them against the oracle's (the corrupt-fetch control). Produces the uop: a skeleton-local opcode table, sources in `src_arch` and `src2_arch`, the guard's index and negate, the predicate destination, the immediate or displacement with `scale_en`, and for a branch its architectural halfword offset with the length code beside it. This is the C++ functional stub behind the same ports (`sim/skel/kernel.cpp`); its timing is a placeholder, and the RTL replaces it at Stage 4.

## Internals, mechanisms, risks

**First pass, FA (2026-12-17), for AR’s review.** D1 to D8 are FA’s proposal except where a ruling is cited; *prov.* marks a placeholder FA sets. The contracts below them bind it unchanged.

### D1. Pipeline

Two stages after the receiver flop, so a fetch group that lands at cycle t can leave as uops at t+2 (the figure FA gave OA, FA-2 (2)).

| Stage | Work |
| --- | --- |
| R, receive | ccv\_fet\_dec\_instr’s eight slots land in receiver flops, two per tier-1 slot’s binding group. warp\_id and fetch\_epoch are held for the lead (AR 380). |
| X, decode | Per instruction (8 decoders): format from the tag \[5:2\] and the length; field extraction; the opcode’s row of ops.json’s generated table (TI, RI-21 (4)) gives sched\_attr, uop\_class, mem\_op, space, ordering, imm\_kind, slots and fet\_kind; the reserved-zero and unallocated-value checks give cause F-ILLEGAL. The crack count comes from slots. X also makes E’s selection and credit decision from registered credits, so E only muxes and drives (AR 539 (9)). |
| E, crack and emit | Each slot’s instructions expand into uops in order. Up to six leave on ccv\_dec\_ooe\_uop, in order within a warp and free between warps, under the per-slot generated credits of ccv\_dec\_ooe\_uop (D11 (4), D12 (7)). Selection, decided in X: oldest instruction first within a slot, slots taken round-robin from a pointer that moves each cycle *prov.* A pair’s two uops leave in one cycle, in consecutive slots, or neither does (TI-39). warp\_id and fetch\_epoch drive a cycle ahead of the rest, from X’s flops (AR 380, TI-482). |

### D2. Buffering

- Per tier-1 slot, an instruction buffer sized from the credit loop of its binding group of ccv\_fet\_dec\_instr (AR 539 (9)): one entry per link credit, CCV\_CREDIT\_DEPTH (4) on an abutting link plus 2(N + bnd\_rx) for a repeated one (params/links.json), each entry a fetch group of up to two instructions. A crack cursor on the head instruction lets a chwidth.multi of 16 siblings expand over several cycles without ever needing 16 buffered uops.
- DEC stalls ccv\_fet\_dec\_instr per binding group, by its link credits, when that slot’s buffer is full. FET’s decode-queue credits (7 a warp, the oversize borrow up to 16) already bound what one warp can send, so the buffer covers the hop’s round trip, not the queue.
- DEC holds no uop across a stalled ooe\_decq credit except in the emit flops of E: under backpressure the uop stays there and every younger one of its warp waits (AR 395’s conservation rule).

### D3. Cracking (TI-36, TI-839; O-72, OI-80 (d))

| slots | Instructions | uops, ROB entries |
| --- | --- | --- |
| ONE | everything else | 1, 1 |
| TWO, pair | CAS and simple RMW (Format M atomics) | 2, 1: first and second in sched\_attr (existing) |
| TWO, crack | a guarded bar.arrive, under CCV\_BAR\_RELEASE = 1 | 2, 2: C\_FENCE (CTA, release), then the arrive (AR 505, TI-839; OA 686 confirms release order holds) |
| MASK\_POP | chwidth.multi; ld.pred and st.pred | one per register named (commit\_width on each, AR-24 (c)); one per predicate in the mask, at most 4 |

The count DEC cracks must equal the count FET predecoded from the same table (TI-46); the model asserts it. The table is generated once, from params/ops.json, for both.

### D4. Faults and illegal encodings

- A fetch\_fault slot decodes to one uop with cause F-FETCH, imm\[15:0\] = instr\[15:0\] (the fault VA’s bits \[47:32\]) and pc as delivered; OOE joins the two into ccv\_ooe\_cru\_fault’s address (OA 682). Its instr bytes are not decoded.
- F-ILLEGAL: a reserved field not zero; an unallocated value; a 48-bit form with tag 1111 (nothing past 48 bits is allocated, IS on FA-6 (2)). The uop carries the cause; OOE raises it at retire.
- srd: PF-65 (decided; DA rev 145) makes selectors 4 to 7 read the clocks, so the unallocated range becomes 8 to 15. Open, FA’s to AR: their imm\_kind or source encoding.

### D5. The O-97 waits

nanowait (Format E 00101) and mwait (00111) decode to one uop each; monitor (00110) to one memory uop. FET has already parked the group (F8 in the FET tab), so the uop only has to retire and reach SYU. Settled in the schema (OI-386, TI-815): serial 6 (nanowait) and 7 (mwait), exec\_rcu with one GPR source and no destination, no rename hold; RCU returns the lowest executing lane’s rs in aux, and OOE reports the wait at retire on ccv\_ooe\_syu\_bar as kind 4 or 5. That report already carries guard\_mask for kinds 4 and 5 (OA 686), so SYU can release guard-false lanes at once (FET tab, F8; SA to confirm, FA-12).

### D6. Structures, first count

| Structure | Size | Form |
| --- | --- | --- |
| Receiver flops | 8 x 162 | flops |
| Instruction buffers | 4 x link credit depth (D2) x 2 x about 130 (decoded fields, not raw bytes) *prov.* | flops |
| Emit flops | 6 x 236 | flops |
| Decoders | 8, each with the ops.json table (153 rows at the newest release; AR 543) | logic |

### D7. Where NGD bites

- X: the tag and length select the format; the opcode table is a 9-bit lookup feeding about 40 bits of attributes, about 10 NGD; the checks run beside it.
- E: choosing six of up to eight heads with per-warp order and pairs kept whole is a prefix count over the slots, about 8 NGD, then a 6 x 8 select of 236 bits.

### D8. Interface changes in flight (TI’s schema)

- pc narrows to CCV\_W\_PC\_WINDOW (32) on both channels (TI-840, accepted by OOE).
- imm\_kind 6, a call’s link value (RA-18, RA-30), is already in the schema (ccv\_dec\_ooe\_uop’s doc); nothing waits.
- The F-FETCH address rides instr\[15:0\] in and imm\[15:0\] out (OA 682); no field changes.
- The opcode width (CCV\_L\_W\_OPCODE, 9, preliminary) and whether uop\_class derives from the opcode (CCV\_L\_W\_CLASS) are TI’s and DEC’s (IS on FA-6 (4)); FA proposes uop\_class as a column of the same generated table.

### D9. The cycle model (grilling round 3: FA-20, AR 547, OA 690, TI-844)

What DEC’s cycle model does, cycle by cycle. Each rule names its ruling.

- **Latency: 2 cycles from landing to send** (AR 547 (1)). A fetch group lands in DEC’s receiver flop at t. X decodes at t+1. E’s uops leave from flops at the end of t+2. The lead (`warp_id`, `fetch_epoch`) leaves from X’s flops a cycle ahead (AR 380). FET’s U to DEC’s receiver takes the link latency of `ccv_fet_dec_instr`.
- **X’s logic depth, estimated:** 18 NGD from the receiver flop to X’s flops, against the limit of 25. That is `ccv_op_attr(opcode)` 7 (a 2-level predecode, then the AND and OR planes), the field and format muxes 4, the crack cursor’s select 3, and the fanout into about 100 uop field bits counted as an inverter tree, 4. The receiver’s own side stays within the default 12. `check-ngd` measures the RTL; if X goes over 25, the format mux moves to the receiver side, which is a flop-to-flop move.
- **Selection: round-robin, no age** (AR 547 (2)). A pointer p moves one slot every cycle. Slot p is offered first and always sends at least its head instruction’s first uop, or a whole pair, since a pair needs at most 2 of the 6. Then slots p+1, p+2 and p+3 fill what is left, up to `CCV_DECODE_WIDTH` = 6 uops. Each slot sends in order. A cracked instruction may span cycles under its crack cursor. A pair’s two uops go in one cycle, in consecutive slots, or the pair waits. The order between slots carries no contract with OOE.
- **Assertion (model and formal):** in a cycle with at least 2 link credits, a slot at the pointer with a head instruction sends. So no slot waits more than 4 cycles for credits it already has. Oldest-fetch becomes a PF candidate only if the M0 model shows a DEC selection stall.
- **Credits: FET is the only owner of decode-queue accounting** (AR 547 (3)). E is gated only by the link credits of `ccv_dec_ooe_uop`, one per uop slot sent. DEC keeps no decq counter of its own and no flops for one: its only credit state is the link’s generated credit counter on ccv\_dec\_ooe\_uop, whose depth is OOE’s queue (D10 (3); AR 553 (3) confirms). The model and formal carry an assertion that DEC’s queue never holds more than FET’s counters allow: `CCV_P_DECQ` in all, and `CCV_P_DECQ_WARP_MAX` per warp plus the borrow (TI-46).
- **The fault uop** (AR 547 (4), OA 690). One uop with `cause` 1 (F-FETCH, from `fetch_fault`) or 2 (F-ILLEGAL, from DEC’s checks); fetch beats illegal (ISA 12.5). Every other field is zero: `sched_attr` 0, `src_valid` 0, no `dst`, `pred_we` 0, no memop. An illegal guarded instruction faults whatever its guard: decode does not depend on the predicate, and OOE never evaluates a cause uop’s guard. OOE treats a cause uop as a no-op that completes at allocation and faults at the ROB head, with the PC as its address. The zero fields are DEC’s promise, not OOE’s decision. OI asserts them, with a negative control that sets one.
- **F-FETCH’s record needs no address field.** ISA 12.6 gives the record an Address only for memory causes at execute; a fetch fault reports its PC. The image’s end is page-granular (IS on FA-21, O-98). FET checks each instruction’s start page and end page, start + bytes(ilen) − 1, against code\_bounds. Either page outside the bounds is F-FETCH at the PC, a straddle included (FET F7, AR 534 (2)). Bytes past the image’s end but within its last page decode normally. ccv-sim’s F-ILLEGAL on a 4-byte instruction that runs out of image bytes is the oracle’s bug: CP replaces it with the end-page check before decode (CP-102). DEC needs no new wire. An ITLB entry with execute = 0 is F-FETCH at the PC too (FET F7).
- **Clock reads** (AR 547 (5), TI-844). `srd` selectors 4 to 7 decode to `imm_kind` 7, “clock”, with the selector in `imm[1:0]`. OOE substitutes the value from its replica of CRU’s COUNTER: 64 flops, reset with CRU’s (RST-2), with GLOBALTIMER\_BASE and TICK\_LOG2 copied at idle over CRU’s broadcast. DEC reads no clock.
- **Widths** (AR 547 (6)). `uop_class` is a column of ops.json, and CCV\_L\_W\_CLASS derives from it; TI applies both with TI-842. DEC’s decode reads `ccv_op_attr`, so a class change touches no DEC logic.
- **Kill** (AR 547 (7)). `CCV_DEC_KILL_ACK_BOUND` = 2 × `CCV_LAT_HOP` + 4 stays provisional. The receiver, X and E clear in parallel the cycle after `kill_valid` lands, and the ack leaves from a flop, so +2 is the expected figure. M0 measures it, and the bound tightens if +2 holds. Nothing DEC holds is unbounded: its buffer is the link’s credit depth (D2).

**The M0 bar for EI** (FA-22 (3), AR 549 (3)). Every item is gated, and each assertion and microtest has a negative control that must fail.

1. Every kernel passes in both hosts, the SV-hosted top included, with the oracle’s per-lane checks and coverage bins.
2. Directed microtests check, exactly, landing to send = 2, a pair never split, and a crack spanning cycles. They also measure the kill ack against `CCV_DEC_KILL_ACK_BOUND`. Expected values come from params, and the tests run SV-hosted too.
3. The assertions:
   - the pointer slot sends when it has 2 credits;
   - DEC’s queue stays within FET’s counters;
   - FET’s credit conservation (FET F13), which spans both blocks;
   - the fault uop’s zero fields (OI’s, on OOE’s side).
4. Coverage bins: a kill landing with a pair half-selected; a kill with a crack mid-cursor; a stale-epoch group in flight while the redirect lands.

One knob, model only: CCV\_DEC\_SEL (`rr` or `oldest`). It defaults to rr, stays out of reported runs but its own experiment, and becomes a param through a PF row if it wins.

### D10. Cycle-model rules (FA’s gap check, FA-23)

Where earlier text disagrees, this section wins. Items marked *FA-23* are in round 5.

1. **Where the buffer sits, and selection timing.** The receiver flop holds what lands at t. X decodes it at t+1 and writes the decoded uops into the slot’s buffer at the end of t+1 (D6’s fields; the buffer holds decoded instructions). Also at t+1, X computes E’s selection for t+2. That selection covers the buffer heads as they will stand at t+2, plus the instruction in X itself when its slot’s buffer is empty after E’s send at t+1: a bypass, which keeps landing-to-send at 2. E’s output flops are loaded at the end of t+2 from the selection and the buffer, or the bypass.
2. **Selection extent.**
   - The pointer advances one slot every cycle, whether or not its slot has work.
   - Slot p sends whole instructions in order, as many as fit, up to `CCV_DECODE_WIDTH` uops. Each next slot does the same with what is left.
   - Any slot may send part of a cracked instruction under its cursor. Only a pair is never split.
   - A slot stops at the first instruction that does not fit, so order within a warp holds.
3. **Credits** (*FA-23 (3)*). E sends one uop per link credit of ccv\_dec\_ooe\_uop. Its depth is OOE’s decode queue, `CCV_P_DECQ`, and it is the generated link counter, not DEC’s own pool.
   - X decides at t+1 from the registered count, less E’s sends at t+1 (known from X’s registered selection). Returns landing at t+1 are not counted until t+2.
   - The link count runs short routinely. FET’s per-warp caps sum to 4 × CCV\_P\_DECQ\_WARP\_MAX = 28, more than CCV\_P\_DECQ = 15, before the borrow, so FET’s counters bound each warp but not the shared queue. The emit-flop hold (D2) is therefore a functional path. A uop without a credit stays in E’s flops, and every younger uop of its warp waits; other warps’ uops may still send if credits allow. It is live: DEC holds at most CCV\_DECODE\_WIDTH = 6 uops in E, fewer than 15, and OOE frees entries as rename proceeds. M0 covers it with bins for a hold, a hold beside another warp’s send, and a hold across a demotion’s drain, plus a directed microtest in which all four warps fill their full share at once, so the link counter runs out. There is no assertion that DEC never holds for a link credit (AR 553 (3), AR 554; OA 695 withdraws OA 694 (3)).
   - On ccv\_fet\_dec\_instr, a credit is one instruction, a channel slot. The fetch-group buffer is sized in instructions to that link’s credit depth, and each entry holds up to the crack’s maximum uops.
4. **No launch flush.** DEC’s only flush is the kill. The empty-buffer assertion runs on a new warp\_id per tier1\_id.
5. **Kill** (*FA-23 (1)*). kill\_valid lands at t and kill\_warp\_mask at t+1, both flopped. At t+2 DEC clears the killed warps’ entries in the receiver, X, the buffers and E, and returns each dropped instruction’s ccv\_fet\_dec\_instr credit to FET at once. Until its ack, DEC drops on landing any instruction for a warp in the held mask, with its credit. FET suppresses U for killed warps from t+2, so the last such arrival lands by t+2+lat(ccv\_fet\_dec\_instr). DEC’s ack is a flop set the cycle after that. CCV\_DEC\_KILL\_ACK\_BOUND becomes lat(ccv\_fet\_dec\_instr) + 3 past kill\_valid’s landing, plus the broadcast’s hops; TI is to publish it. The +4 is withdrawn.

### D11. Answers to EI’s first questions (EI-1 to EI-6; FA, 2026-12-17)

D11 wins over D10 and D9.

1. **Decode source** (*EI-1 (1)*). The model decodes instr’s bytes itself. ccv-sim’s record is read only to check (the swap boundary).
2. **The encoding map** (*EI-1 (2)*). Encoding columns in params/ops.json: format, opcode bits, operand field positions, and a match rule for the many-to-one rows. They are TI’s, generated into ccv\_op\_attr, and held to ISA v1.9 at the pinned compiler by a check like check-isa-params.py. One table serves FET’s predecode, DEC and the RTL. EI drafts the columns from ISA v1.9 as a patch for TI to land (FA-26), so EI’s decoder starts from the draft and TI’s landing changes no logic.
3. **F-ILLEGAL** (*EI-1 (3)*). An encoding the ISA defines as reserved or illegal is F-ILLEGAL (cause 2). A legal v1.9 instruction with no row is a model failure, because the table is incomplete; it is not a fault. Before the RTL the table covers all of v1.9. For M0 it needs every instruction a kernel at the pin emits, plus the illegal checks over the whole encoding space. Per-format reserved-zero masks live beside the encoding columns, in a format table in ops.json (TI’s).
4. **Credits on ccv\_dec\_ooe\_uop** (*EI-2 (1)*; replaces D9’s credit bullet and D10 (3)). The generated form stands, with no schema change. Each of the six output slots has its own link counter of the generated depth (CCV\_CREDIT\_DEPTH plus the repeater stages). CCV\_P\_DECQ is OOE’s queue behind them, not a DEC counter. OOE takes uops oldest first by (arrival, slot) and keeps each warp’s order (OOE’s takeUops). So in a cycle DEC places the selected uops, in selection order, on the output slots that hold a credit, in ascending slot order, skipping a slot that has none. A uop is bound to its output slot only for the cycle it is sent. A pair (O-72) needs two consecutive output slots, both with a credit, or it waits.
5. **Where uops wait** (*EI-2 (2)*). X selects at t+1 against the credited output slots E will have at t+2: the registered counters less E’s sends at t+1, with returns counted once registered. E is loaded only with uops it can send, so it never holds. A uop without a credit waits in its slot’s buffer, and every younger uop of its warp waits behind it. That buffer wait is the credit-short path AR 553 (3) and AR 554 require: bins for a ready head with no credited output slot, a wait beside another warp’s send, and a wait across a demotion’s drain (FI’s, item 10). The four-warp full-share microtest stays, and nothing asserts against waiting. The pointer assertion becomes: with at least 2 credited output slots, the slot at the pointer with a head sends.
6. **DEC’s queue assertion** (*EI-2 (3)*). Per warp only: the uops DEC holds for a warp (buffered instructions counted by their crack, plus E) stay within CCV\_P\_DECQ\_WARP\_MAX, or the borrowed count when FET borrowed. FET does not bound the total, and it is not asserted.
7. **The buffer and its credit** (*EI-3 (1), (2)*). One entry per credit of each ccv\_fet\_dec\_instr channel slot: a tier-1 slot’s buffer holds 2d instructions for its two channel slots of generated depth d. DEC returns an instruction’s credit when its entry frees, the cycle its last uop is loaded into E, not at landing. DEC asserts each channel slot’s occupancy within d.
8. **Landing to send** (*EI-3 (3)*). take() at t; the instruction’s first uop is sent at t+2 (valid and lead at t+2, payload at t+3, as the skeleton launches them). The microtest measures take to send = 2.
9. **The fault uop** (*EI-4*). Kept: warp\_id, fetch\_epoch, pc, group\_mask, ilen, cause, and on F-FETCH imm\[15:0\] (OA 682). Zero: everything else, checkpoint\_id, pred\_taken, final\_exit and all\_waiting included. DEC sends as many fault uops, all the same, as FET counted slots for the instruction, by the same predecode of the same bytes (ccv\_op\_attr slots; an unknown opcode counts 1 on both sides). So FET’s credit conservation holds on a wrong-path fault, and D3’s crack-count assertion exempts fault uops. A checkpoint FET took for a faulted branch needs no free: on the right path the fault retires and the kill’s notice clears the slot’s checkpoints; on a wrong path the older redirect frees it with the younger ones. FET does nothing new.
10. **M0 items DEC cannot see** (*EI-5 (1)*). Each is recorded by the block that sees the event. FI records credit conservation (F13), a stale-epoch group in flight as a redirect lands, and a demotion waiting on decode-queue credits. EI records its proxy: a group landing for warp w with an epoch other than that of the uops of w DEC still holds. No testbench sideband.
11. **Microtests** (*EI-5 (2)*). Port-exact tests (landing to send, a pair, a crack across cycles, the kill ack, waits) run on a dec\_unit bench at DEC’s ports. The four-warp full-share test and the both-hosts runs are kernels under test/kernels, run in the skeleton and SV-hosted. IN adds dec\_unit (FA-25).
12. **The guarded bar.arrive crack** (*EI-5 (3)*). Its ops.json row is TI’s (FA-10 (2)). Until then it is a dec\_unit bench case; a kernel follows if the pinned ccv-as and ccv-sim accept @P bar.arrive.
13. **Defaults** (*EI-6*). All four agreed: the kill bound read from the param; srd 4 to 7 in the stub’s form behind a switch until OOE’s imm\_kind 7 lands; CCV\_DEC\_SEL=oldest as the earliest landing across the slot heads, ties in pointer order; uop\_class from the stub’s decode until TI-842’s column.

### D12. Answers to TI-855, EI’s reply on D11, and AR 563 (FA, 2026-12-17)

D12 wins over D11, D10 and D9.

1. **The encoding table is TI’s generated one** (*TI-855; EI on EI-1 (2)*). gen-ops.py derives each row’s fixed mask and value, its operand fields’ positions and its format from the pinned snapshot’s CCV.json, through one hand column, `isa`, naming the TableGen record or records the row stands for. It refuses a row whose records disagree and a record no row claims, and a crosscheck holds the result to CCV.json at the pin. D11 (2)’s hand-drafted encoding columns, and FA-26 (1)’s request for them, are withdrawn. EI may draft the `isa` column for TI to land. One table serves FET’s predecode, DEC and the RTL; EI writes the decode against its shape (mask, value, fields), with the field names TI’s row gives.
2. **Reserved bits are the fixed-0 bits** (*TI-855; EI-1 (3)*). At the pin, every one of CCV.json’s 403 instruction records defines each of its bits as fixed or as an operand bit; none is left unset. So every reserved-zero bit is a fixed 0 in its record’s mask, and DEC needs no per-format mask: D11 (3)’s format table is withdrawn. gen-ops.py refuses a record with an unset bit, so a later `?` bit cannot become a silent don’t-care (TI’s).
3. **What is F-ILLEGAL** (*EI on EI-1 (3)*; replaces D11 (3)’s no-row rule). A word is legal when it matches exactly one row’s fixed mask and value, and every operand field that has reserved values holds an allocated one. Anything else is F-ILLEGAL, cause 2:
   - a word that matches no row: an unallocated opcode point, a reserved bit set, O-37’s long form with opcode\[9:7\] = 000, the 48-bit tag 1111;
   - a word that matches a row with an operand field holding a value the ISA reserves: srd’s `sel` 8 to 15 and fence scopes 3 to 7 (ISA v1.9, §12’s F-ILLEGAL paragraph: “reserved values in defined fields (\`srd\` selectors 8–15, \`fence\` scopes 3–7,”), a barrier ID 16 to 63 (Format K’s row 51: “\`\[13:8\]\` = 6-bit barrier ID; 0–15 valid, 16–63 reserved (O-59)”), and the like. Quotes are the document’s source text, backticks included (D12 (12)).

   D11 (3)’s model failure, a legal instruction with no row, becomes gen-ops.py’s build refusal of a record no row claims. Two rows matching one word is a build refusal too. A legal ISA instruction missing from CCV.json is the compiler snapshot’s bug, raised to CP with IS; DEC does not detect it. F-FORMAT, a format code reserved at the register’s width, depends on chwidth at execute and is not DEC’s.
4. **Allocated operand ranges are an ops.json column** (TI’s to land, EI’s to draft). For each row, every operand field whose values are not all allocated, with its allocated range and the ISA’s words for it, quoted verbatim as a param of status `isa` carries them (IS-11). TI’s crosscheck holds each quote to the ISA document at the pin, as check-isa-params.py does for params. EI drafts the list from ISA v1.9 §3 and §4: srd’s selector, barrier IDs, fence scope and ordering, and every other field a table marks partly reserved. The check is one compare per field, so allocating a value later changes the column, not the decoder.
5. **A waiting pair is never overtaken without bound** (*AR 563, on FA-26 (4)*). When the uop X would offer first (the oldest under CCV\_DEC\_SEL=oldest; slot p’s head under rr) is a pair’s first, and no two consecutive output slots both hold a credit, X sets a pair-wait flag on that decode slot. While a flag is set, X sends no other uop, single or pair: output credits only accumulate. The flagged pair sends in the first cycle two consecutive output slots hold credits; with two flags, the older flag goes first. OOE takes from each output slot’s queue independently, so the wait ends within OOE’s drain of two adjacent queues, and the hold costs throughput only while credits are short. The hold is a working path, never asserted against (AR 553 (3)); its liveness bound is asserted once CCV\_OOE\_DRAIN\_BOUND lands, as the migration wait is.
6. **Bins and the test** (*AR 563*). Two bins: cycles a pair waits for two consecutive credited slots, and cycles singles are held behind a flagged pair. The four-warp full-share microtest gains a two-warp variant: one warp in a CAS loop, one sending singles, with OOE’s takes throttled so credits run short. It checks that the pair sends, and that each warp’s order holds.
7. **Credits restated** (*TI-855; EI-2 (1)*). Per slot, as built. D11 (4) is the restatement of D9’s credit bullet and D10 (3); no pooled-credit channel form is needed. The stage table’s E row now points there. TI’s stub stops at the first output slot without a credit, where the model skips it; both keep OOE’s (arrival, slot) order, so the stub need not change.
8. **The pair’s send cycle** (*EI on D12 (5)*). The flag clears as the pair sends, and in that cycle X fills the output slots after the pair’s two by the usual selection (D11 (4)). Credited slots below the pair stay empty that cycle, which keeps D11 (4)’s ascending placement and each warp’s order. A jump carries branch = 1 (OA 702; FET F15 (5)).
9. **F-FETCH’s imm\[15:0\]** (*EI-8*). FET sets instr\[15:0\] = VA\[47:32\] on a fetch\_fault slot (FET F7), and DEC copies instr\[15:0\] into the fault uop’s imm\[15:0\]; OOE joins it to pc for ccv\_ooe\_cru\_fault’s address (OA 682). With today’s 64-bit pc the field repeats pc\[47:32\]; it carries the address alone once pc narrows to 32 bits (TI-840), so the form does not change then. A FET that leaves instr\[15:0\] at 0, as the stub may, still works while pc is 64 bits: OOE reads pc. DEC never reads it for anything else.
10. **Unclaimed records until the table is complete** (*TI-858 (4)*). TI’s order is agreed: gen-ops.py --complete refuses a record no row claims, and becomes the default when the table covers the ISA, at the latest before DEC’s RTL starts (D11 (3)). Until then a word no row matches is F-ILLEGAL, with one guard: gen-ops also emits the unclaimed records’ masks and values, and DEC’s model asserts that no word it marks F-ILLEGAL matches one. A hit is a model failure naming the record, never a fault, so an incomplete table cannot pass for an illegal instruction. The assertion is a check, so it covers only instructions with an oracle record: a wrong-path word (TI-860’s identity class) that matches an unclaimed record is F-ILLEGAL, one fault uop, as FET’s predecode counts an unknown opcode as one slot, and the epoch drop discards it. TI-858 (5)’s `ranges` shape and checks are agreed.
11. **monitor and barrier init get serial codes** (*OI-419*; TI’s schema row). `serial` widens from 3 to 4 bits: 8 is monitor (OOE reports kind 6, arm, at retire) and 9 is barrier init (kind 7, with the count in imm), 10 to 15 spare; 0 to 7 keep their meanings, and 5 stays spare. The cost is six wires and a bit a decode-queue entry; OOE then never reads the opcode (A-75). monitor keeps its memory uop (mem\_op 6) when MIU takes it (TI-802); the serial code does not depend on that. bar.init decodes from TI’s appended row (record BAR\_INIT), barrier ID and count from its operands, the ID range checked as D12 (4) says.
12. **The column’s quotes and the gaps EI found** (*EI-9 (3)-(5)*).
    - **Quotes.** Each quote in the `ranges` column is the ISA document’s source text, backticks included, and occurs in it exactly once; a phrase that occurs twice takes its whole table row (barrier IDs: row 51, “| 51 | \`bar.arrive #id\` | \`\[13:8\]\` = 6-bit barrier ID; 0–15 valid, 16–63 reserved (O-59) |”). FA asks TI’s crosscheck to refuse a quote that occurs more than once. The same F-ILLEGAL paragraph also names “the meaningless-rounding points of the conversion product”: EI checks whether they are rows’ fixed bits or need an entry.
    - **Bits the ISA neither allocates nor reserves** (C\_BAR\_ARRIVE payload\[7:6\], C\_FENCE payload\[7:5\], C\_RET payload\[3:0\], exit’s “unused” payload, register fields an instruction does not read). FA’s view is must-be-zero, by the ISA’s own principle (“Must-be-zero rather than ignored: an ignored field can never be given meaning”), and FA asks IS to mark each one reserved or don’t-care in the text (FA-28 (1)). Until IS answers, DEC follows the generated mask: a bit TableGen fixes is checked, and a bit inside an operand field is ignored, since the column can carry no entry without a quote. Once IS marks one reserved, its entry (allocated 0) makes it F-ILLEGAL.
    - **ccv-sim against the ISA.** O-59 makes barrier IDs 16 to 63 F-ILLEGAL at decode, leaving F-BARRIER at dispatch for an ID from 0 to 15 at or past the CTA’s count. ccv-sim raises F-BARRIER for every ID past the count, and nothing for fence scopes 3 to 7 or bar.wait’s \[15:14\]. DEC follows the ISA. FA raises it to CP through IS (FA-28 (2)). Until the corrected ccv-sim is pinned, these cases are tested at DEC’s ports on the dec\_unit bench, with the expected cause from the table, not from ccv-sim, and no kernel carries them.
13. **An empty mask cracks into one sibling** (*FI-8 (e)*; FET F15 (14)(e)).
    - **chwidth.multi with an empty register mask** is legal and is not a decode fault. The compiler never emits one, but the ISA does not forbid it.
    - DEC sends one uop that names no register and carries the converged mark like every chwidth sibling. So OOE raises F-WIDTH at dispatch in a diverged warp, as ccv-sim does with no width test. In a converged warp it retires and changes no width.
    - FET deducts 1 slot for it: slotsOf counts an empty kSlotsMaskPop mask as 1. DEC’s crack-equals-count assertion holds at 1.
    - **ld.pred or st.pred with an empty predicate mask** is also one sibling, naming no predicate, by the same slotsOf rule. What it does at execute follows the oracle’s record: EI checks that ccv-sim has one, and raises a row if it has none.
14. **O-100: the spare bits are reserved** (*IS re:FA-28*, IS rev 240; Daniel’s decision in IS’s session). This replaces (12)’s interim rule for bits the ISA neither allocated nor reserved.
    - **Which bits must be zero.** Every Format K \[15:8\] bit that a row leaves unallocated:
      - chwidth’s and bar.arrive’s \[15:14\];
      - ret’s \[11:8\];
      - all of exit’s \[15:8\];
      - fence’s \[15:13\];
      - vote.any’s and vote.all’s \[15:13\];
      - bar.wait’s two spare bits, which its row already reserved.
    - Also every register field the instruction neither reads nor writes, such as an rs2 with no second source and pmov’s ps1.
    - Any of these bits nonzero is F-ILLEGAL at decode, with no don’t-care exceptions. The compiler emits zeros, so no kernel changes.
    - **Where the check comes from.** A bit TableGen already fixes is checked through the generated mask, as before. A bit inside an operand field becomes an entry in TI’s operand\_ranges column, with allocated value 0 and O-100’s text as its quote.
    - **Until the quotes can be checked.** O-100’s text lands on IS’s compiler branch, not in the pinned ISA document. So those entries wait for the compiler pin that carries it, which TI’s crosscheck will hold to.
    - Until then EI tests each O-100 field on the dec\_unit bench, with F-ILLEGAL as the expected cause taken from this list. That is the same treatment as (12)’s ccv-sim cases.
    - **ccv-sim.** IS confirms (12)’s reading: barrier IDs 16 to 63, fence scopes 3 to 7 and a nonzero bar.wait \[15:14\] are F-ILLEGAL at decode. CP will make ccv-sim raise F-ILLEGAL for these and for the O-100 fields in its next release (CP-108 (7)). DEC follows the ISA, not ccv-sim, until that release is pinned.
15. **Two rules from EI’s first runs** (*EI-10 (4)*).
    - **Format A’s unread register fields.** Format A names rs1 and rs2 whether the op reads them or not. DEC renames only the first nsrc register fields, as srcRegs does for the record. Under O-100 (14), the fields it does not read must be zero, and nonzero is F-ILLEGAL. That check arrives with (14)’s operand\_ranges entries. Until then it runs on the bench only.
      - The pinned compiler predates O-100. EI counts the words in the 74 kernels whose unread register fields are nonzero.
      - If there are none, the check can run on kernels as soon as its entries land.
      - If there are some, the pinned ccv-as does not yet emit zeros. The check stays on the bench until the pin moves past CP’s fix, and FA raises it to CP.
    - **The per-warp bound under FET’s borrow** (D11 (6)). A warp’s uops in DEC’s buffer are at most the larger of CCV\_DECQ\_WARP\_MAX and the slots of the warp’s largest held instruction. This follows from F15 (14)(a): an oversize instruction issues only from full credits, which means nothing of that warp is in the queue. Its counter is then negative, and the warp issues nothing more until returns bring the counter back up to the next instruction’s count.
      - So DEC also asserts the stronger form. While a warp holds more than CCV\_DECQ\_WARP\_MAX uops, every one of them is a sibling of a single instruction.
      - Bin it as dec\_warp\_borrow.
16. **Take to send stays 2; the unread fields wait for the assembler** (*EI on D12 (13)-(15)*, EI rev 11).
    - **The redirect cost is the pipeline’s, and it stands.** Against the stub, which decodes and sends in one call (take to send 0), the model pays D9’s 2 cycles on each redirect refill:
      - atomkill +6.3% and loop +5.0%, at 1.9 and 2.0 cycles a redirect;
      - provswap +3.9% and rokilllane +2.8%, partly hidden;
      - stream −2.0%, from D11 (4)’s skip of an uncredited slot.
      - **S1 (vadd): +0.15%.** That is within the architect’s 0.2%, so FA decides it, and FA keeps 2.
    - Why not 1:
      - X is already about 18 NGD (D9). E’s mux and drive on top would put a one-stage DEC at or past 25 NGD with no margin.
      - X’s selection reads registered credits, which needs X and E to be separate stages (AR 539 (9)).
      - The stub’s 0 was never a design point.
    - A branchy kernel’s cost is cut by redirecting less, not by a shorter DEC. That is FET’s jump-prediction measurement (FA’s open work), which will count DEC’s 2 cycles in each redirect.
    - **Unread register fields at the pin.**
      - Of 1,587 distinct words in the 74 kernels, 82 in 14 kernels have a nonzero unread register field. In every one, the pinned assembler copied a source the op reads into the field: ADD 45, ADD\_P 10, MUL\_LO 6, FNEG\_F0 5, and 9 opcodes with 1 to 3 each.
      - So O-100’s check would fault all 14 kernels today. It stays on the dec\_unit bench until a pin whose assembler emits zeros (FA-29 to CP).
      - pmov’s ps1 and every Format K spare bit are already zero in every word.
    - **MONITOR’s row.** Its ops.json row is kNop with nsrc 0, yet monitor reads rbase and rindex. That is a row error for TI (FA-29 (2)), not a decode rule. DEC renames whatever the corrected row names.
    - **Empty predicate masks (D12 (13)).** ccv-sim retires an empty ld.pred or st.pred as a no-op with a record, no access and no fault. So DEC’s one sibling carries pred\_we 0 and pred\_use 0, and OOE makes no access.
17. **At the pin 4612bc6** (*TI-863*; it carries b552bc9 and e6a9217). The interim rules of (12), (14) and (16) end on the branch that carries this pin and TI’s operand\_ranges column:
    - O-100’s fields are operand\_ranges entries, allocated value 0, quoting O-100’s text. gen-ops refuses any quote that does not occur exactly once (FA-28 (3)).
    - The pinned assembler zeroes unread register fields (FA-29 (1)). So DEC’s O-100 check runs on every kernel, not only on the dec\_unit bench.
    - ccv-sim raises F-ILLEGAL at decode for:
      - barrier IDs 16 to 63;
      - a nonzero bar.wait \[15:14\];
      - fence scopes 3 to 7;
      - the O-100 fields.
    - So a kernel’s expected cause comes from the oracle’s record again. The bench cases stay as unit tests.
    - Until EI’s branch carries the pin, (12), (14) and (16) stand as written.
18. **Refused wrong-path rows under the DEC model** (*TI-864*; FET F15 (17)). TI’s DEC stub sends a wrong-class word whose row wrongPathRow refuses as one F-ILLEGAL fault uop, because the stubs downstream cannot carry that row yet.
    - The DEC model must give the same downstream view, but the wrong class comes from the oracle. So the conversion may not live in dec\_core’s logic: that would be the oracle deciding DEC’s output.
    - It lives in the model’s host wrapper, the hook TI provides. It is named on every figure, as the stub’s is, and is removed at stage 4.
    - dec\_core itself decodes the word as it decodes any word.
    - EI and TI agree where the hook sits. EI raises a row if the wrapper cannot do it without reaching into dec\_core.
19. **How M0 counts bins no kernel reaches** (*EI-13*; D9’s M0 bar, D11 (11)). Five bins are reached only by dec\_test’s core tests: pair\_wait, singles\_held, kill\_pair\_half, kill\_mid\_crack and epoch\_change.
    - **The rule.** For M0, a DEC bin counts when it is reached in either of two places. One is a kernel, in both hosts. The other is a directed test at DEC’s own ports that runs in a gated section and has a negative control that must fail. These five are cycle-exact corners: a kill landing on a half-selected pair or mid-crack, two consecutive output slots short of credit, an epoch change while DEC holds the warp. Kernels reach them only by chance, and D11 (11) already puts port-exact tests on the bench. So the bench is where M0 counts them.
    - **No directed kernels are owed for M0.** D12 (6)’s two-warp test (one warp in a CAS loop, one sending singles, takes throttled) is a bench test: throttling OOE’s takes is throttling the credits returned at DEC’s ports. It checks that the pair sends and each warp’s order holds, as D12 (6) says.
    - **Gated first.** dec\_test’s core tests count once they run in a gated section: dec\_unit (FA-25, IN’s), or the interim runner FET uses (FI-14’s sim/fet/run-tests.sh form) under the same rule, a minimum count of tests and controls. Until then the five stay open on M0’s list.
    - **Kernel reach is still reported.** M0’s report gives each bin’s kernel count beside its bench count, so a corner that real code never reaches is visible. epoch\_change in particular should appear on kernels once FI’s model fetches the wrong path freely (CCV\_FET\_HOLD=0, FET F15 (17)-(18)). EI reports its kernel count then, and FA rules again only if it stays at zero.
20. **A refused wrong-path word is padded like every fault uop** (*FI-18 (a)*; FET F15 (23)). (18)’s “one F-ILLEGAL fault uop” is corrected to (9)’s form: the host-wrapper hook sends as many fault uops, all the same, as FET counted slots for the word, by the same predecode. That keeps OOE’s per-entry credit return equal to FET’s charge. Otherwise a refused multi-slot word leaks a decode-queue credit, which FI’s model found in atomkill. dec\_core is unchanged.
21. **The fault uops’ count is FET’s predecode, by instr\[10:0\]** (*TI-896*, *EI-15 (4)*, *EI-16*; FET F15 (24)). (9)’s “same predecode of the same bytes” is TI’s generated slotsOfWord: it matches a row by its fixed bits within instr\[10:0\] and counts that row’s slots, a mask popcount included. A word no row matches counts 1. DEC’s full-mask match decides only legality and the cause, never the count. So a CHWIDTH\_MULTI word with wrong fixed upper bits is F-ILLEGAL, padded to its mask’s popcount.

### D13. RTL partition (EI-18; FA, 2026-12-18)

The partition EI builds rtl/dec/ from. D13 wins over D6’s first count; D9 to D12’s cycle model is unchanged. Depths are FA’s estimates in NGD; check-ngd measures each unit and its numbers win. The budgets below are FA’s as the architect, until a measured parent lets EI move them (*Who may move a budget*). EI may start with dec\_slot’s decode path (items 3 and 4) before the rest.

**What sets the split.**

1. **CG-5 on the queue.** A slot’s instruction queue advances when E takes its uops, and that decision is the selection. The selection reads all four slots and the output credits. If the selection lives in one module, every other module’s queue enable would be an input. So the selection function is duplicated (item 6): dec\_emit computes it for its mux, and each dec\_slot computes it for its own pop. Inputs reach only flop D sides, never an enable, and a checker asserts the copies agree. PCA’s duplicated place table is the precedent.
2. **Nothing straight through a module.** The new instruction’s uop count, from X’s predecode of the receiver flop, feeds the selection in the same cycle (D10 (1)). It leaves its own dec\_slot as a port from the receiver flop’s logic and ends in flops of the other modules. No path enters and leaves a module.
3. **Unit size.** Eight decoders, a 6-of-24 uop mux of 236 bits and 32 decoded entries would put one unit near the 240k-cell warning. Four dec\_slot instances of one unit, plus dec\_emit, keep each well under it (item 2).
4. **D10 (1)’s bypass needs no data path.** X writes the decoded instruction into the queue at the end of t+1, and the selection made at t+1 already counts it. So at t+2 E reads it from the queue like any entry. Landing to send stays 2 with no bypass mux.

**1. Modules.** The parent ccv\_dec only wires its children. kill and the CSR fan out as wires, and no logic sits between children.

| Module | Instances | Holds | Owns (outputs) | Flops, approx. |
| --- | --- | --- | --- | --- |
| dec\_slot | 4, one per tier-1 slot s (one unit) | ccv\_fet\_dec\_instr channel slots 2s and 2s+1 (ccv\_common\_cr\_dst, depth d); two decoders (X); the slot’s queue of 2d decoded instructions; read and write pointers, the head’s crack cursor; its copy of the selection (its pop and cursor step); the kill capture and held mask; the ack-time counter copy | the channel slots’ credit returns to FET; to dec\_emit: six head entries in order, head counts and pair bits, x\_new; to the other dec\_slots: x\_new; to dec\_ctl: nonempty | \~2,000 (queue 8 × \~200, receivers 2 × 162, control \~70) |
| dec\_emit | 1 | the six ccv\_dec\_ooe\_uop senders (ccv\_common\_cr\_src, FLOPPED, each with its link counter); the round-robin pointer; the pair-wait flags; the selection flops (per output slot: source dec\_slot, entry, sibling; and the lead); the sibling field formation; the kill capture | ccv\_dec\_ooe\_uop; to every dec\_slot: pointer, pair flags, the credited-slot vector for t+2 | \~1,600 (payload 6 × 236, lead and selection \~150, kill \~40) |
| dec\_ctl | 1 | ccv\_clk\_gate and its CSR registers (Q-47); the inbound wake flop; the outbound wake; the kill ack counter, kill\_ack and kill\_ack\_epoch | kill\_ack, kill\_ack\_epoch, the CSR response, the channel wake, clk\_gated | \~100 |

DEC totals about 9.7k flops. Each instance is a unit at its parameters, and the four dec\_slots share one unit.

**2. Sizes, against the 300k-cell cap.** dec\_slot is about 40k cells: two decoders at about 8k each, the queue with its write enables about 10k, the 6-head rotate (6 × 8:1 × \~200) about 10k, and the selection copy about 3k. dec\_emit is about 45k cells: the 6 × 24:1 × 236 mux about 34k, sibling formation and selection about 6k, and the senders. EI reports the measured sizes at the first unit run.

**3. The decoder (X) is the generated table, synthesized as logic.** dec\_slot’s decoders call functions TI generates into ccv\_ops\_pkg from params/ops.json (RI-21 (4); D12 (1)-(4)). DEC writes no hand field decode and holds no ROM. FA-32 asks TI for three functions:

- **ccv\_op\_dec(instr):** each row’s fixed-mask match; exactly-one-hit legality; the opcode; the attributes, formed straight from the row hits in one AND-OR plane rather than by encoding an opcode and then decoding it with ccv\_op\_attr; the operand fields at each row’s positions; and each operand\_ranges check. The result is F-ILLEGAL per D12 (3) and (14).
- **ccv\_op\_slots(instr):** slotsOfWord (D12 (21), FET F15 (24)), the instr\[10:0\] match giving slots, fet\_kind and the popcount. FET’s predecode and dec\_slot’s x\_new both call it.
- **ccv\_op\_attr(opcode):** stays, for whatever reads by opcode.
- **What ccv\_op\_dec returns, final (FA on TI-905; revs 63 to 66).** The rule: everything that varies by row comes out of the generated hit plane, and dec\_slot holds no per-opcode or per-record table. TI-903’s type stands (legal, hit, hit\_multi, range\_ok, opcode, format, bytes, attr, raw f\_\<field>). TI-905 adds, from the same hits: (a) **info** (ccv\_op\_info\_t, 41 bits): the OpInfo fields ccv\_op\_attr\_t lacks, which are base\_src, index\_src, data\_src, disp\_imm, scale\_imm, alu\_imm, imm\_slot, srd\_sel, slot\_imm, or\_lane, local\_frame, old\_dst\_use, unread\_fields and release\_fence. Release is the only barrier or fence flag; a fence’s ordering comes from attr’s cls and sched\_attr. (b) **the operands in decodeWord’s role order**, formed in the plane: gin\_n and gin\[4\], gdst\_v and gdst, pdst\_v and pdst, qual\_n and qual\[2\], and imm\_n and imm\[3\] of 33 bits each, sign-extended where the operand is signed. Anything past a count is 0. dec\_slot reads (a) and (b) as buildUops reads Decoded, and does not read the raw fields, which synthesis prunes. TI-904’s per-position descriptors and rev 64’s depth trigger are withdrawn: the values form is the one the trigger would have fallen back to. The function takes no length: dec\_slot compares bytes with FET’s length field and forms F-ILLEGAL’s cause in decodeWord’s order (no row, then length, then range). hit\_multi is an assertion, never a cause. The crosscheck holds every field to decodeWord’s operand loop and kOps on 4,682 probe words, each unclaimed record’s fixed bits included (no hit). Its controls are range, empty, info, role and sext. Yosys: ccv\_op\_dec with ccv\_op\_slots is 17 two-input levels and 2,795 cells. EI’s first unit run measures X against 23 NGD, keeping 2 NGD for the table’s growth (FA-34).
- **The unclaimed records and --complete (FA on TI-904, rev 64; revises D12 (10)’s “before DEC’s RTL starts”).** 285 of the pinned compiler’s records have no row (CVT 111, SETP 66, compressed forms 24, FADD/FMUL/MAX/MIN 20, SZ 6, DP4 4, and about 54 others). DEC’s RTL does not wait for them. Because X is generated from the table, a row added later changes ccv\_ops\_pkg, not dec\_slot’s logic, so the agreement’s reason (no hand decode written against an incomplete table) holds without the wait. Meanwhile an unclaimed word is F-ILLEGAL in the RTL, as in ccv\_op\_dec today, and the model’s D12 (10) guard fails any kernel that reaches one. **--complete becomes the default before DEC’s RTL is signed off** (its M-level completion, with FET’s predecode, which reads the same table), not before it starts: an ISA instruction decoded as F-ILLEGAL in silicon is a functional bug. TI owns the rows; their semantics go to IS and CP in TI’s order, the ones a compiler kernel can emit first. **Growth:** 153 rows to about 440 is one more 4-way level in the hit plane’s OR trees and roughly three times its cells (ccv\_op\_dec is 2,093 cells today). EI keeps 2 NGD of X’s 25 for it, and dec\_slot’s size margin (300,000 cells per unit) absorbs the cells four times over. EI re-measures X and the unit when the rows land.
- The unclaimed-record guard (D12 (10)) is model-only. --complete is the default before DEC’s RTL is signed off, not before it starts (rev 64, the unclaimed-records bullet above).
- **X’s depth:** receiver flop → row match about 5 → attribute plane about 5 → field and format mux 4 → fanout into the entry about 4. That is about 18, as D9 estimates, with the range checks beside it. If the measured unit goes past 25, the format mux moves to the receiver side (D9).

**4. What the queue holds.** Decoded fields, not raw bytes, so E needs no second decoder. Each entry holds:

- every ccv\_dec\_ooe\_uop field that is the same for all of an instruction’s uops;
- the crack kind and count (slots);
- the sibling source: the register mask or predicate mask the siblings name;
- cause (D11 (9));
- the instruction’s channel slot, for its credit return.

E forms the per-sibling fields from the entry and the sibling index:

- the register or predicate a MASK\_POP sibling names;
- the pair’s first or second bit and commit\_width;
- the guarded bar.arrive crack’s C\_FENCE then arrive (D3);
- the fault uop’s copies: the count FET charged, by ccv\_op\_slots (D12 (20), (21)).

The queue is a circular buffer: an entry is written once, at the end of X, and freed by its pointer. It is not a collapsing queue, so its enables stay off while instructions wait, which keeps item 7’s DCGE. dec\_slot rotates its six oldest entries into order for dec\_emit (about 4 NGD out). EI sets the entry’s exact width from the uop fields and reports it.

**5. Stages and tags (CCV-L29).**

| Stage | Tag | Flops |
| --- | --- | --- |
| R, landing at t | cd00h | the cr\_dst receivers, the kill\_valid capture |
| X, t+1 | cd01h | the queue entries’ writes, the pointers and cursor, both copies of the selection (dec\_slot’s pop, dec\_emit’s selection and lead), the kill mask capture |
| E, t+2 | cd02h | the senders’ payload flops (the payload leaves at t+3, as D11 (8)) |

A combinational net takes the stage CCV-L23 gives it. A queue entry is tagged at its write stage, cd01h, and read by E at cd02h through the selection’s cd01h flops.

**6. The selection, duplicated.** One SV function in a dec package, sel\_fn, is used by both copies, so they are identical by construction. Its inputs, at t+1:

- the pointer, the pair-wait flags and the credited output slots E will have at t+2: dec\_emit’s flops, sent as kept copies;
- each slot’s head counts, pair bits and cursor: dec\_slot’s flops;
- each slot’s x\_new: the new instructions’ counts and pair bits, ccv\_op\_slots on the receiver flops.

Its output is D9 to D12’s selection: the pointer slot first, whole instructions in order, a pair whole or waiting, and the pair-wait rule of D12 (5) and (8).

- dec\_emit flops all of it: per output slot the source, entry, sibling and lead, plus the new pair flags.
- Each dec\_slot flops only its own part: how many entries it pops and how far its cursor steps.
- At t+2, dec\_slot advances its read pointer and cursor from that flop, and returns each freed instruction’s credit to FET (D11 (7)).
- The checker asserts every cycle that each dec\_slot’s pop and step equal dec\_emit’s selection for that slot. It has a negative control that perturbs one copy.

**7. NGD budgets (FA’s, per side; the default 12 elsewhere).**

| Port | Out side | In side | Path |
| --- | --- | --- | --- |
| dec\_slot x\_new → dec\_slot, dec\_emit | 10 | 15 | receiver flop → ccv\_op\_slots (match 3, popcount of 16 about 6, fanout 1) → sel\_fn about 8 → pop or selection flops; 25 in all |
| dec\_emit sel state → dec\_slot | 1 | 16 | kept flop copies → sel\_fn → pop flop |
| dec\_slot head state → dec\_emit, dec\_slot | 2 | 16 | flops → sel\_fn |
| dec\_slot heads → dec\_emit | 4 | 12 | entry flops → 8:1 rotate → 24:1 select and sibling formation → payload flop |
| dec\_slot nonempty → dec\_ctl | 1 | 2 | flop → wake hold flop |

The X decode path, receiver to entry, stays inside dec\_slot at about 18 (item 3). A dec\_emit flop that drives a dec\_slot port, and also feeds dec\_emit’s own logic, is copied and (\* keep \*), one copy for the port.

**8. Clock-gate groups (CG-5, from each module’s own flops).**

| Module | Group | Flops | Enable (own flops) | DCGE |
| --- | --- | --- | --- | --- |
| dec\_slot | queue entry k (× 8) | \~200 each | X’s write to k: receiver valid flop × write pointer = k × not held | each entry is written once per instruction, at most 2 of 8 a cycle, so at least 75% even at full rate |
| dec\_slot | held mask | 32 | kill mask capture or the ack-time counter’s end | about 100% |
| dec\_slot | kill mask and epoch capture | 35 | kill\_valid’s flop (lead a cycle ahead) | about 100% |
| dec\_emit | sender payloads | 6 × 236 | cr\_src’s own form, from the selection flop’s per-slot go | as cr\_src |
| dec\_emit | selection and lead flops | \~150 | busy: any slot nonempty or any x\_new valid, from dec\_emit’s own captures | high at idle |
| dec\_ctl | CSR registers | per Q-47 | the CSR write decode | about 100% |

- Control flops are under the 2% allowance: pointers, cursor, pop, pair flags and the pointer, about 30 per module.
- kill\_valid’s capture is one ungated flop per module.
- The reset is flopped once per module before use (RST-1) and lands at every endpoint in the same cycle (RST-2). In ccv\_dec the clock gate (u\_cg) and the CSR header (u\_csr\_hdr) take the first reset stage, kill\_detect\_rst\_cd01h\_n, not the raw rst\_n, so they leave reset in the same cycle as every other flop in DEC; this adds no flop, and SYU’s and PCA’s tops wire it the same way (EI-51 (4), FA register rev 258).

**9. Kill, ack and wake.**

- Each module captures kill\_valid and, a cycle later, the mask and epoch itself (CG-5). From t+2 (D10 (5)):
  - dec\_slot clears its killed entries, returns their credits and drops held arrivals;
  - dec\_emit’s selection names no killed warp;
  - dec\_ctl counts to the ack.
- The ack time, lat(ccv\_fet\_dec\_instr) + 3 past kill\_valid’s landing, needs no slot state. So each dec\_slot keeps its own copy of the counter to release its held mask, and the checker asserts the copies agree.
- Outbound wake: dec\_ctl flops the inbound wake once and drives the ccv\_dec\_ooe\_uop wake from it, held while any dec\_slot is nonempty. The inbound wake leads FET’s valid by at least CCV\_WAKE\_LAT, and DEC adds 2 cycles before its own valid, so the outbound lead is at least CCV\_WAKE\_LAT + 1.

**Items 3, 8 and 9 amended (EI-44, FA rev 178; rev 92). This wins over items 3, 8 and 9 above.** The gate and the kill detector sit in ccv\_dec, because CCV-L22 lets only a block top gate or name core\_clk.

**Built, with two points fixed (EI-46, FA rev 180; rev 94).**

- *Quiesced:* DEC quiesces only when every queue is empty and every link credit it sends on has come home (dec\_emit’s ebz\_cd03h covers bz, bzq, want, and every sender whose count is below its depth). A credit returned while DEC is gated would otherwise be missed.
- *Kill ack:* set at kv + 3 + LAT (the model’s ack\_at), and cleared at the top’s kv\_q (kv + 1), a term in the ack’s next value, so the previous kill’s ack never stands high, even with its old epoch.
- *dec\_ctl:* one gate holds its own kill copy, the ack counter (asserted equal to dec\_slot’s), the ack and the epoch, each with its kept copy. That is 10 flops at DCGE 100%. dec\_ctl also holds the wake hold and quiesced.
- *dec\_emit:* its credit-view table ct is gated on a change of the credit view, an enable from its own flops.

**The ack moves to ccv\_dec; dec\_slot meets the margin (EI-47, FA rev 181; rev 96). This wins over the kill-ack and dec\_ctl bullets above, and over the items 3, 8 and 9 amendment where they differ.**

- *Kill ack, in ccv\_dec on core\_clk:* `ack <= !kill_valid && (ack || set)`, with a kept port copy. It drops at kv + 1, when the new kill arrives, and rises at kv + 3 + LAT, so there is no stale cycle. kill\_valid is the D input of an ungated flop, not an enable.
- *Ack counter and epoch copy:* these go in ccv\_dec’s mask and epoch gate (enable kv\_q | ka != 0, ccv\_dec’s own flops). The kill epoch is CCV\_P\_W\_KILL\_EPOCH bits (2) everywhere.
- *dec\_ctl:* keeps the wake hold and quiesced. quiesced stays low while ka != 0, reading ccv\_dec’s kept ka copy as data.
- *ccv\_dec’s flops outside a gate:* 6 of its 7 (2 reset stages, kv\_q, the wake flop, the ack and its copy).
- *dec\_slot:*
  - xhl has its own kept copy of each receiver’s word, 48 flops inside rp’s gate. It feeds its own ccv\_op\_slots and is held equal to rq.
  - The maps’ none-load select has its own copy of the reset’s second stage, so the reset still reaches every endpoint in the same cycle.
  - Result: 24.5 flop to flop, every ops-generated cone at 23.7 or less, sl\_sm at 25.0, on three runs. Rev 93’s 24.4 bar on ops cones is met.
  - Daniel’s waiver for sl\_sm stays dormant unless check-ngd reports it over 25.0.

**D11 (5) amended: the tier-1 pointer moves only on an occupied cycle (EI-48, FA rev 183; rev 98). This wins over D11 (5).**

- *The rule:* the round-robin pointer over tier-1 slots advances one slot on each cycle in which some tier-1 slot holds an instruction, and holds otherwise. It is the same in the model and the RTL. The test is each tier-1 slot’s held-entry flag (ne) at the cycle’s start: dec\_emit reads ne from every dec\_slot, and the model reads every buffer at the start of cycle(). That point alone matched the RTL bit for bit (EI-49, FA rev 184; rev 99). Built and measured: S1 0.0%, the 79 kernels -0.388%.
- *Why:* the pointer is on dec\_core\_clk and freezes while the gate is shut, while the old free-running model pointer kept moving, so the two diverged after the first sleep.
- *Why it is exact:* the gate shuts only when DEC is quiesced, and FET’s wake leads every instruction by WAKE\_LAT, so no tier-1 slot is occupied on a gated cycle. An assertion holds this, with a negative control.
- *Refused:* a free-running core\_clk phase counter in ccv\_dec (it toggles in sleep, CCV-L22 forbids it, and it would fill ccv\_dec’s allowance), and a model of the gate in the cycle model.
- *Cost:* the selection order moves slightly. The model’s M0 checks are rerun, and S1 or 74-kernel moves beyond 0.2% / 0.5% come back to FA.
- *ccv\_dec:* two gates (CCV-L25 forbids a held mux). One is enabled by kv\_q and holds the 32 × 5 kept mask copies and the 2 epoch bits. The other is enabled by reset, kv\_q or ka != 0 and holds ka, its kept copy and the ack’s epoch, 8 flops. 6 of 7 flops sit outside a gate.

* *ccv\_dec, on core\_clk:*
  - u\_cg and u\_csr\_hdr (CSR\_TYPE\_DEC, CG\_LIVE 1, OWN 0). The header’s cg\_override, hyst\_quiesce and hyst\_stall are item 8’s CSR group.
  - The inbound fet\_dec\_instr\_wake goes straight into u\_cg’s wake, and the wake flop sits beside it.
  - The kill detector, as ccv\_rcu’s (AR 336 (b), AR 338). kv\_q flops kill\_valid every cycle, and the kill’s epoch and warp mask are flopped under kv\_q and held to the next kill. kill\_valid is in u\_cg’s wake.
* *dec\_ctl, on dec\_core\_clk:*
  - the outbound wake hold, which is the wake flop ORed with any dec\_slot nonempty;
  - the kill-ack counter, with the kill\_ack and kill\_ack\_epoch kept copies;
  - the quiesced flop, which feeds u\_cg’s quiesced and the header’s idle and is held low while the counter runs.
* *CG-5, as written:* dec\_slot, dec\_emit and dec\_ctl each flop kv\_q into one flop of their own, written every cycle. That flop alone enables the kill’s clear, the held-mask drop and the ack counter. The top’s mask and epoch are data read under it.
* *Timing:* kv\_q stands where each module’s own kill\_valid capture stood, in the same cycle whether DEC is asleep or awake, so D10 (5) (valid at t, mask at t + 1, clear at t + 2) and CCV\_DEC\_KILL\_ACK\_BOUND are unchanged. The gate’s hold, T + CCV\_WAKE\_LAT + 2, and quiesced keep the clock running until the ack.
* *Copies:* each child gets its own kept copy of the top’s kill flops, with no logic between.
* *Control:* a kill that lands while DEC is gated, with FET sends for the killed warp in flight, is checked at ccv\_dec with the gate in place. Its negative control removes kill\_valid from the wake and must fail.

**10. Checker (CCV\_CHECK).**

- Selection copies equal (item 6) and ack-counter copies equal (item 9), each with a negative control.
- D9 to D12’s assertions carry over as properties at the ports: the pointer slot sends with 2 credited output slots; a pair is never split; the crack count equals ccv\_op\_slots; each channel slot’s occupancy is within d; the per-warp bound and its borrow form (D12 (15)); the empty queue at a new warp\_id.
- The formal flow takes the same properties once IN adds rtl/dec (FA-33).

**11. Order of work for EI.**

1. dec\_slot’s receiver, decoders and queue write against FA-32’s functions. If they have not landed, use a hand-written stand-in, named as such.
2. sel\_fn and dec\_slot’s pop.
3. dec\_emit.
4. dec\_ctl.
5. ccv\_dec, which replaces the DEC stub in the SV top behind CCV\_DEC\_IMPL, as the model did.

Each step lands with its units and its negative controls. The model stays the reference: the SV-hosted run of the RTL must equal the model’s cycle for cycle at DEC’s ports on every kernel.

**12. The first unit’s numbers, and what changes (FA on EI-21 and EI-22, rev 67; wins over items 5 and 7).** EI’s dec\_slot measures 49.6k cells and 2,465 flops, with DCGE of 97–100%, and its bench matches the model bit for bit. Three paths are over budget. This item settles them.

- **X is split into two stages: X1 decodes, and X2 forms and writes the entry.** X measured 38.9 NGD. Even with TI’s balanced reductions (EI-22 (1)) it would be about 17 for the decoder, 8 for dec\_x and 6 for the write, so about 31 against 25. One stage cannot hold it. The flop goes at the decoder’s output, EI-21’s option (a). X1 runs from the landed payload through ccv\_op\_dec and ccv\_op\_slots to a per-decoder register of the decoded struct, about 17 NGD plus up to 2 for FA-34’s growth. X2 runs from that register through dec\_x and the write into the queue, about 14 NGD. The register holds only what dec\_x reads: flags, opcode, bytes, attr, info and the role-ordered operands, about 230 bits each. It is enabled by the take, which comes from dec\_slot’s own flops (CG-5). That is about 1,850 flops across the 8 decoders, and DEC rises to about 11.5k flops. Option (b), expanding at the heads, was rejected. It would put dec\_x’s 8 NGD behind the heads, whose path to dec\_emit is already over (below), and it would buy no cycle.
- **Stages and the cost.** The stages are now cd00h R, cd01h X1, cd02h X2 and cd03h E, and the payload leaves at t+4. D10 (1)’s take-to-send goes from 2 to 3. That cycle is paid only when the queue is empty, which in practice is the refill after a redirect; a full queue hides it. On EI’s earlier numbers, where 2 cycles cost S1 (vadd) 2 cycles (+0.15%), the third should cost about 1 cycle, or +0.07%, and about one cycle per redirect on redirect-heavy kernels (atomkill +\~400). EI changes the model to 3 and reports S1 and the five redirect kernels. Up to 0.2% of S1 is FA’s to take; past that it goes to Daniel.
- **The credit and the kill are unchanged.** The receiver slot is released at X1’s take, as before. X1 reserves the queue entry it will write (the occupancy count includes X2’s in-flight entry), so the extra stage never holds a credit. A kill squashes X1’s and X2’s registers in the cycle it is captured, as it does the queue. The kill ack counter counts the extra stage. The ack still lands within CCV\_DEC\_KILL\_ACK\_BOUND, which is 5 in params, not the 8 this item first cited. EI measured kv+5: the clear at kv+2 takes rx, X1 and the queue. **Measured (EI, rev 46):** X1 is 23.5 and X2 is 23.5 NGD. X1’s figure is the unbalanced decoder; with FA-35 (3)’s balanced reductions its fields come to about 16–17. S1 (vadd) costs +0.07% (1353 to 1354). The 74 kernels together cost +0.99%. The redirect kernels cost: contend +8.81% (240 redirects), atomkill +3.27%, loop +2.40%, provswap +2.25%, divtail2 +1.96% and rokilllane +1.58%. **The entry’s slot count n is X1’s registered ccv\_op\_slots.slots** (rev 68). X2 does not recount the chwidth.multi mask. By D12 (21) and FET F15 (24), the uops DEC emits for a word, legal or faulting, equal the slots FET charged for it, so n = fetch\_fault ? 1 : ccv\_op\_slots.slots (rev 70). A fetch fault is charged 1 slot whatever its bytes, by D11 (9). Every other word is charged slotsOfWord: a mask row’s popcount (1 when the mask is empty), an F-ILLEGAL word’s pad, and 1 otherwise. With this, X2 measures 20.0 (EI, rev 50). Contend’s 1.5 extra cycles a redirect come from L1 timing: 207 of its hits arrive late. Neither the credits nor the drop cause them, and the other redirect kernels pay at most 1.05 cycles a redirect. FA counts it as the spec’s cost. The popcount and the fault/legal select leave X2, whose next pole is e.mask at 21.0. dec\_slot asserts that n equals the model’s uop count for every legal word. This does not tie DEC to the row’s encoding: the count is the generated function’s. **Remeasured (EI, rev 49; rev 69 here).** The lead warp\_id clears the drop: land\_rel and land\_hold meet 8, and the in-flop path falls from 20.3 to 10.7. X2 is 20.3. X1 is 22.5–23.6: TI-909’s balanced trees map no shallower in context than the chain did. X1 therefore keeps 1.4 NGD, not 2, for FA-34’s growth to about 440 rows. That growth adds less than one 4-way level to the OR trees, about 1–1.5 NGD, so FA accepts the margin. **Trigger:** EI remeasures X1 when FA-34’s rows land. If X1 passes 25, X1 registers the hit vector beside the operand fields, and X2 runs the attr and info OR planes. X2’s 4.7 NGD of slack takes them, because dec\_x reads attr and info after its operand path.
- **The drop: warp\_id becomes a lead field of ccv\_fet\_dec\_instr (EI-21 (2)(a), a TI change).** The kill-on-arrival test, lv && hm\[warp\_id\], is a 32-to-1 mux on the arriving payload, and it put fp’s path to cr\_dst’s release at 33 NGD. It takes ccv\_dec\_ooe\_uop’s precedent (OA 432, the stale-epoch drop): warp\_id is sent with valid, a cycle ahead of the rest, and is binding once sent. dec\_slot decides the drop in that lead cycle and flops the verdict as the payload lands. FET already holds warp\_id in the flop it sends from, so this needs no extra FET stage (FI confirms). Option (b), a per-slot warp flop, misdrops a warp killed before its first arrival. Option (c) is a model change for no gain once (a) exists.
- **The heads’ budget is now out 7 / in 12 (EI-21 (3)).** The heads were budgeted out 4 / in 12 (item 7) and measured 6.7. The path is an AND-OR over 8 entries, 3.3 NGD plus fanout. With dec\_emit’s 12 in, the sum is 19 of 25, so the margin is enough and the selection copy needs no new input. dec\_emit’s measured in-depth must stay at 12 or under.
- **Instruction bytes past length are zero (EI-22 (2)).** This is now part of the fet\_dec contract (FET F15 (25)). FET’s RTL zeroes them, and dec\_slot asserts it (dec\_slot\_instr\_len). ccv\_op\_slots relies on it for an illegal word’s slot count. TI states it in the schema’s contract.
- **TI emits balanced reductions (EI-22 (1)).** Every decoded field and ccv\_op\_slots becomes a balanced OR over the hit rows, not a sequential chain. X1’s 17 depends on it.

### D14. The selection’s depth (EI-23; FA, 2026-12-19)

D14 wins over D7’s estimate, D10 (2) and D13 items 6 and 7 where they differ. EI’s data (scratch branch ei-dec-emit, aa2c22e75): written in parallel form, sel\_fn is 46.2 NGD flop to flop in dec\_slot, or 35.0 without the fanout term. The cross-slot composition of the four tier-1 slots sets that depth. FA’s estimate of about 8 NGD (D7) counted a prefix count and missed the pair-wait rule, the per-lane credits and the crack cursor. D7’s figure is withdrawn.

1. **Two heads a tier-1 slot (EI-23 (a); approved).** Each slot offers selection its first two unselected instructions a cycle, not six. That matches the slot’s inflow, two channel slots a cycle. Measured over all 74 kernels, each clean: 6 heads 165,656 cycles, 2 heads 165,490 (−0.1%), 1 head 166,180 (+0.3%). The change is no cost, so it is FA’s to take. D10 (2) now reads “as many whole instructions as fit, up to two”. Every other rule stands: the pointer slot sends, a pair is never split, a slot stops at the first instruction that does not fit, and a crack may span cycles under its cursor. The count is a DEC constant in the dec package, as FET’s stage counts are (F13 (2)), not a param. The model’s Config::heads (CCV\_DEC\_HEADS) stays as an experiment knob defaulting to 2. EI reports S1 (vadd) at 2 heads beside the 74-kernel total.
2. **The picks move to E (EI-23 (b); approved).** The selection flops now hold each slot’s start lane, its pops, its cursor step and the pair flags, instead of a source, entry and sibling for each output lane. dec\_emit decodes which head feeds which lane in E, from those flops, which takes about 17 NGD out of sel\_fn. The duplication rule (D13 item 6) is unchanged. Only dec\_emit needs the picks, and the checker still compares each dec\_slot’s pop and step with dec\_emit’s. Conditions: E stays within 25 NGD flop to flop (start flops, then the pick decode, then the fanout into 236 bits, then the 8:1 AND-OR and sibling formation, then the payload flop). The heads port stays at out 7 / in 12. The lead (valid, warp\_id, fetch\_epoch a cycle ahead of the payload, AR 380) still leaves from flops: if the per-lane lead needs the picks a cycle earlier than E has them, EI says so with the number before building around it.
3. **What remains: 26.7 NGD before fanout (EI-23 (c)). FA’s order:**
   - **First, (c2).** If (b) plus restructuring brings sel\_fn to 25 NGD flop to flop, with the fanout term counted, the cycle model does not change, and that wins. Port budgets past 12 on sl\_cred, sl\_qs and sl\_xn are allowed for it, with dec\_emit’s side kept short, but only as bookkeeping: the flop-to-flop sum is the rule. EI measures it, as it proposed.
   - **Otherwise, (c1), the maps a cycle early, with these rules.** Each dec\_slot computes, a cycle ahead, its step map for each candidate of its own pop. The pop flop selects one, and the cross-slot composition runs from the selected maps (bound measured at 15.7).
     - **The bypass.** A slot offers the instruction X2 is writing in the cycle it is written only if X1’s registered count reaches the map in time. That count is ccv\_op\_slots, already flopped at X1’s output (D13 (12), rev 68). EI measures that path first. If it fits within 25, take-to-send stays 3. If it does not, the instruction is offered the cycle after its write, and take-to-send goes from 3 to 4. That is paid on a refill after a redirect, as D13 (12)’s third cycle was: S1 +0.07% and +0.99% over the 74 kernels, contend +8.81%. FA takes an S1 cost of 0.2% or less. Between 0.2% and 0.5% it goes to Daniel. EI reports S1 and the six redirect kernels of D13 (12).
     - **A crack’s remainder.** After a part placement, a cracked instruction is not offered the cycle after: its remainder waits one cycle. This is approved as the base rule. One relief is optional, if the cost warrants it: a remainder whose slot holds the pointer the cycle after is still offered, because its map starts at lane 0 and needs no composition. EI reports the cycles chwidth.multi and the multi-predicate ld.pred and st.pred lose, per kernel that has them.
     - **The credits.** The credits the next-cycle map reads are conservative. A lane counts as credited for the next cycle only if its counter covers a send in this cycle as well. A credit is never assumed to return. The emit-flop hold (D10 (3)) still makes an over-optimistic map safe, but it would block younger uops, so the conservative form is the rule. M0’s hold bins measure what it costs.
   - **(c3), a pipeline stage inside the selection, is rejected.** A pointer and pops a cycle late either halve a slot’s issue rate or need (c1)’s speculation anyway.
4. **Assertions and bins.**
   - D9’s assertion becomes: the pointer slot sends when it has 2 credited lanes for the next cycle, in (c1)’s conservative form.
   - New bins, each with its negative control: a bypass instruction offered (or deferred) in the cycle it is written; a crack remainder deferred a cycle; a lane withheld by the conservative credit.
   - The checker’s copy comparison (D13 item 6) covers the selected map, not the candidates.
5. **The cost limits.** (a) and (b) cost nothing measured. (c1)’s two deferrals together go through Daniel’s S1 bar, as stated in item 3. EI builds (a) and (b) now, measures (c2), and then builds (c1) only if (c2) fails.

### D15. E’s paths: heads flopped in dec\_emit, the index list, the kill (EI-24; FA, 2026-12-19)

D15 wins over D13 items 1, 4, 6, 7 and 9, and over D14 item 2. EI’s data: check-ngd --unit dec\_emit at ei-dec-emit f65081066, with the bench passing and every control caught.

0. **D14 (2) corrected.** ccv\_common\_cr\_src wants `want` within 7.25 NGD of the block’s own flops and lead\_d within 10. Picks made at E from the walk’s flops reach want at 11 to 20. So the picks’ (slot, head) one-hot is flopped at X2, and only the sibling index j moves to E. As built, want is 3.6 to 3.8 past its sources and lead\_d is 3.3.
1. **The heads are flopped in dec\_emit at X2 (EI-24 (a); approved).** At X2 each dec\_slot sends the entries of its two offered heads, queue heads or x\_new, as kept copies. dec\_emit flops all eight at the end of X2 (8 × 265 bits). At E, dec\_emit muxes lead\_d by the flopped one-hot (about 4 NGD) and flops the six picked entries (6 × 265). At t+4 it forms each uop from those flops into pay\_d. dec\_slot’s rdo and rdp read rotates go away. The three NGD-5 paths of EI-24 (2) become dec\_emit’s own flop-to-flop paths. The change adds about 3.7k flops, so DEC rises to about 15k, and dec\_slot loses its two read rotates. Daniel set no flop budget. FA takes the cost, because the alternatives either break NGD-5 or add a cycle. The conditions:
   - **Port timing unchanged.** Take-to-send stays 3, and valid, the lead and the payload leave on the same cycles as now. EI’s landing-to-send microtest proves it on both hosts.
   - **x\_new’s path.** An x\_new entry formed by X2’s dec\_x must reach dec\_emit’s head flop within 25 NGD flop to flop. The out-side budget it needs goes in dec\_slot.ngd.json with that sum. If it misses, EI reports the number before changing the bypass, and D14 (3)’s bypass rule then decides it.
   - **Clock gating.** Each head register and each picked-entry register is enabled from dec\_emit’s own flops (CG-5): the flopped pops and the captured arrival valids. EI runs check-cg on both groups in the idle, medium and high scenarios. A group under 75% DCGE comes back to FA with its number; it does not go to a waiver.
2. **The sorted index list (EI-24 (b); approved, made across X1 and X2).** A MASK\_POP entry carries the sorted indices of its mask’s set bits, 16 × 4 bits. E’s k-th-register search becomes a 16:1 mux: 6.6 NGD, and the whole formation 14.1 with the immediate’s add split. The list is not made in one X stage: the nth-set-bit search is 26.5 NGD, and neither X1 (23.5) nor X2 (20.0) has that room. It is split. X1 registers the mask’s nibble popcounts beside its decode, from the receiver’s raw mask field. That is a few NGD in parallel with ccv\_op\_dec, and X1 must keep its 1.4 NGD margin for FA-34. X2 finishes the list (choose the nibble, then the bit within it) in parallel with dec\_x, within 25. The list overlays entry fields a MASK\_POP row leaves zero (its immediates, for example) if that does not lengthen the formation’s mux. Otherwise it adds 64 bits to an entry, about 2k flops over the 32 entries. EI says which it built. ld.pred and st.pred use the same list over their predicate mask, at most 4 entries.
3. **The kill at E (EI-24 (d)): none of the three options; dec\_emit keeps a killed bit per head.** Each of the 8 flopped heads carries a killed flop, set on its D side from dec\_emit’s own kill capture (D13 (9)) and the head’s warp\_id:
   - At t+1 (kill\_warp\_mask on its wire, with the kill\_valid capture set), a head that will stand in the next cycle is marked if the mask names its warp\_id. That covers a head already held, from dec\_emit’s own flop, and a head arriving from a dec\_slot, from the input on the D side only.
   - From t+2 until the ack, a head loaded from a dec\_slot is marked if dec\_emit’s held mask names its warp.
   - At E, want and lead\_d AND in the one-hot-selected head’s not-killed bit, which is dec\_emit’s own flop, so nothing crosses from dec\_slot. The kill keeps D10 (5)’s timing exactly: no send of a killed warp from t+2.

   Why not EI’s options:
   - Sending a cycle late and having OOE drop by fetch\_epoch would change a contract with OOE.
   - Moving the kill a cycle later into DEC would lengthen CCV\_DEC\_KILL\_ACK\_BOUND.
   - A named NGD-5 exception is Daniel’s, and a local fix exists.

   New, each with its negative control:
   - a bin for a kill that marks a head arriving in the cycle the mask lands;
   - an assertion that no lane sends a warp in dec\_emit’s held mask from t+2 to the ack.
4. **pay\_d’s arrival budget (EI-24 (c)) is TI’s.** It is ccv\_common\_cr\_src’s port budget. FA supports 16, which covers item 2’s 14.1, because inside cr\_src pay\_d feeds only the payload register’s enable mux. TI answers EI-24 (c) directly.
5. **What D13 keeps.** The duplicated selection (D13 item 6) is unchanged. The X2 selection is still D14’s: EI measures (c2) and falls back to (c1) if needed. The checker compares each dec\_slot’s pop and step with dec\_emit’s, as before.

**Built and measured (EI-25; FA, 2026-12-19).** EI built D15 on scratch branch ei-dec-emit (bf332a678). The bench passes 3 seeds, and all 18 control lines are caught.

- **D15 (1).** dec\_slot sends its two offered heads’ entries at X2, with budget 20, and their warp ids separately, with budget 11. The path through the heads’ mux is 15.2.
- **D15 (2).** The list adds 64 bits to an entry (dec\_entry\_t.lst). No 64 bits of fields are zero for both a register-mask row and a predicate-mask row, so there is nothing to overlay. X1 registers the nibble popcounts (6.2 NGD), and X2 finishes the list (15.6). With the immediate’s add split, the formation measures 12.3 NGD, under pay\_d’s present 13. So the arrival budget of 16 (D15 (4)) is not needed for it, and TI decides TI-933 on its own merits.
- **D15 (3), one deviation, accepted.** A held head is marked killed by reloading every head at kill\_valid, with the killed bit beside the entry under the same gate (DCGE 87 to 88%). An own-flop mark pulse measured 40% DCGE, under CG-3. The timing is D10 (5)’s. It is checked by dec\_emit\_kill\_held (control killx) and the kmark bin.
- **Clock gating** is within each module’s allowance. dec\_slot has 26 flops outside the rules against an allowance of 75.6, and dec\_emit has 106 against 126.5. dec\_slot’s sl\_en at 74% in the medium scenario is reworked with (c1), which changes that gate’s inputs. It comes back to FA if it stays under 75%.
- **D14 (3): (c2) fails, so (c1) is built.**
  - With the fanout term, sel\_fn measures 38.1 NGD flop to flop, or 41.5 with dec\_ct in its path. The step map is 17.4 and the composition from flopped maps is 19.7. No restructuring reaches 25.
  - (c1)’s bypass path, from X1’s registered count through the slot’s map and the composition to the pop, is 39.8. So the instruction is offered the cycle after X2 writes it, and **take-to-send goes from 3 to 4**, under D14 (3)’s cost rule. EI models (c1)’s three rules first, then reports S1, D13 (12)’s six redirect kernels and the per-kernel remainder losses. If S1 costs more than 0.2%, it goes to Daniel before (c1) is built in the RTL.

**(c1)’s cost, accepted (EI-26; FA, 2026-12-19).** In the model, all 74 kernels are clean. S1 (vadd) costs +0.07%, the one cycle the bypass adds, which is inside FA’s 0.2%. The 74 together cost +0.68%: the bypass 0.52% and the conservative credit 0.21%, all of the credit’s cost from contend. The redirect kernels cost +1.4% to +3.5%. The remainder rule costs 2 cycles in one kernel, and the optional relief changes nothing, so it is not built. Take-to-send is 4. D11 (8)’s microtest and every latency quoted from it follow.

**(c1) in the RTL: the head state a cycle late (EI-27; FA, 2026-12-19).** The RTL passes the bench, but measures 41.8 NGD in dec\_slot. Alone, dec\_map is 24.6 and dec\_sel 26.8; EI-25’s probes were too low. EI’s fix (1), which changes no rule, composes from all four walk starts at once and selects at the end: dec\_sel is 18.4, or 22.7 with the picks.

- **Fix (2) is approved.** The pop’s effect on its own slot (the cursor, the head that stays, its rows) moves to the next cycle. The candidates are made from the older state, and the last pop’s flop chooses their rows: 19.8 behind the 3:1 mux.
- **The rule changes.** A crack placed in part offers its remainder two cycles later, not one. No other instruction changes timing.
- **The cost.** In the model (CCV\_DEC\_C1\_PARTS bit 8), all 74 kernels are clean, and the total (166,610) and S1 (1365) are unchanged from (c1). The kernels place a crack in part only twice, so they do not test the rule. Daniel’s rule is that general code sets the bar, not the kernels. FA therefore bounds the worst case directly. A chwidth.multi of n registers, placed alone, takes 3·ceil(n/L) − 2 cycles with L lanes free (L = 6 when all are free), against 2·ceil(n/L) − 1 under (c1). EI’s directed RTL run (EI-32) matches this exactly for L = 1 to 5. For 16 registers that is 7 cycles against 5 with all lanes free, and 46 against 31 in the worst case, with one lane free. One free lane needs OOE to hold the other five for the whole crack, which is rare, and an ld.pred or st.pred of 4 or fewer is rarely placed in part. That is a few cycles on a prologue or epilogue, so FA takes it.

  **The model’s default is the RTL’s form (EI-53; FA register rev 260).** The model defaults to (c1) with fix (2) (Config c1 = 1, c1\_parts = 15), so the skeleton, the SV-hosted run and the RTL share one timing: take-to-send 4, and a crack’s remainder two cycles later. c1 = 0, the X2 walk on the current cycle’s view, is kept only as an explicit setting for experiments. It is never the default and never a reported figure.
- **The condition.** EI adds a directed microtest: a loop of chwidth.multi at 16 registers, and of ld.pred over 4 predicates, each placed in part. Both run in both hosts and are checked exactly against the formula, with a negative control. EI also adds a bin for a remainder offered at the second cycle.
- **E’s payload (older than (c1)).** D15 (1) puts the head select in E, with the six picked entries flopped, so t+4 runs only the formation (12.3) into pay\_d. If the RTL selects the head at t+4, the fix is D15 (1)’s E flops, not a new pay\_d budget.
- **dec\_emit’s sm port (about 27).** EI tries copies of the pointer and the picks from each start, and comes back to FA only if those fail. The credit loop’s feedback file (cv, cc) goes to AR to sign when the RTL lands.

**The pop loop: a three-hop walk (EI-30; FA, 2026-12-19).** The selection’s recurrence (last cycle’s pop chooses the candidate, the candidates compose, and the composition gives this cycle’s pop) measures 28 to 32 NGD across the cycle. EI’s in-scope pieces leave it at about 26 to 27: finer pop copies, picks made at E, and the second hop precomputed by pairs. The term that stays is the walk’s third hop, to the slot three after the pointer. FA’s direction, on each of EI’s three options:

- **(a) A budget over 25: no.** A loop over 25 NGD is a waiver of Daniel’s rule, the last resort. FA does not ask for one while a rule change can close it.
- **(c) A cycle of latency in the selection: no.** The pop is the recurrence. Pipelining it halves a slot’s rate or needs the speculation (c1) already spends, so it is rejected again, as in D14 (3).
- **(b) Shorten the walk: yes, in this form.** The slot three after the pointer (p+3) is offered only when the other three slots offer nothing this cycle, and then it starts at lane 0. “Offer nothing” means each of their selected candidate maps is the identity. That is three bits after the candidate select, an AND in parallel with the walk rather than a third hop. p+3’s lane-0 map is its candidate’s own, precomputed. The walk then composes at most p, p+1 and p+2.
  - *Why this form, and not never offering p+3:* a lone busy warp keeps its full rate in every cycle, because when the others are empty it starts at lane 0. Never offering p+3 would cost a single-warp kernel a quarter of its slot’s cycles. That is the black eye Daniel’s rule rules out, since general code is often one warp per tier-1 slot.
  - *What it costs:* p+3 loses the leftover lanes when another slot offers fewer than 6 uops. The pointer still visits every slot every 4 cycles, and D9’s assertion (the pointer slot sends with 2 credited lanes) is unchanged.
- **EI measures before FA rules on the cost.** The model runs two arms: b2 (this form) and b1 (p+3 never offered), on S1, the 74 kernels, and the single-warp kernels listed separately. The RTL runs b2’s loop through check-ngd. FA takes b2 if the loop closes within 25 and S1 costs 0.2% or less. Between 0.2% and 0.5%, it goes to Daniel. b1 is measured only to price the difference, and is not adopted for the lone-warp reason above.
- **EI’s in-scope pieces stand.** One condition: if the picks’ one-hot is made at E from ep, cr\_src’s want must still meet its 7.25 from dec\_emit’s own flops (D15 (0)). If it does not, the one-hot stays flopped at X2.
- **New, each with its negative control:**
  - a bin for p+3 offered at lane 0, with the other three empty;
  - a bin for p+3 withheld while another slot has a partial fill;
  - an assertion that p+3 sends only when the other three send nothing.

**The pop loop, measured (EI-31; FA, 2026-12-20).** b2 is withdrawn. It fails both of rev 76’s tests. On cost, the 74 kernels rise +0.44% and contend +9.5%, where b2 is worse than b1. On depth, the loop is still about 32 NGD, because p+3’s start was already two composition levels deep, the same as p+2’s. The loop is the sender’s map select (9.3), then composition (12), then pop and its copies (11). The RTL keeps the full walk, and these steps replace rev 76’s direction:

- **(i) first: the receiver selects.** Each dec\_slot sends its four candidate maps, not the selected one. Each receiver selects with its own copy of the sender’s pop flops, so the port arrives straight from flops and the select falls to about 3 NGD at the receiver. Each copy is the receiver’s own flop, which satisfies CG-5. An assertion checks every copy against its source each cycle, as the sel\_fn checker does. sl\_sm becomes 4× wider, which is accepted: there is no area budget, and these are wires plus a few flops.
- **(ii) only if (i) misses 25: precompose a cycle early.** Adjacent slots’ candidate pairs are composed a cycle early (16 a pair) and selected by the two slots’ pop flops. It goes on top of (i), without b2, and leaves one composition level in the loop. Its cost is 16 maps a pair, so take it only if needed.
- **No change to the schedule.** Both cuts are structural, so cycles must not move. A change in any cycle count, in S1, the 74 kernels or the single-warp set, is a bug in the cut, not a cost to rule on.
- **Still no budget, waiver or added latency** (rev 76 (a) and (c) stand). If (i) and (ii) together do not reach 25, EI brings the number and FA takes it to AR before any of those.
- **Bins:** rev 76’s p+3 bins go with b2. Add a bin for a receiver selecting each of the four candidates, and the copy-equivalence assertion’s negative control (one copy forced wrong must fail).

**(i) measured; the loop goes to AR (EI-34; FA-38; FA, 2026-12-20).** (i) is built and correct: no cycle moved, and the copy checks and the four candidate bins pass. It takes the loop from about 32 NGD to 28.5 (dec\_slot) and 29.2 (dec\_emit) flop to flop. Without the fanout term those are 22.4 and 24.7, so what remains is mostly fanout. The loop is now the receiver’s select (5), two composition levels (8–9), the pop by the flags’ count (about 5), and the copies’ fanout. (ii) cannot be built as written. A pair’s candidates exist only at X1’s end, in two modules, and composing them at X2 is as deep as what it replaces. It is withdrawn.

- **Keep (i).** It lands on EI’s branch as the base for what follows.
- **The in-scope fixes, measured next:** smn’s fanout (about 200 through one inverter), the copies storing pop and flag apart, and per-group copies of the slot’s own none. EI estimates 1–2 NGD each. The fanout split (28.5 against 22.4) says to look hard at fanout first: replicate any high-fanout point whose cone is narrow.
- **Priced in the model, not built:** two cuts that move cycles, each of which removes a composition level. (α) m2 from a flop: p+2 and p+3 send against the previous cycle’s composition of p+1 and p+2, and hold a cycle when it is stale. (β) The walk capped at two slots a cycle. For each, EI reports S1, the 74 kernels, single-warp and multi-warp, and the loop’s NGD from the RTL estimate.
- **To AR now, as FA-38.** Rev 76 and 77 rule out a budget, a waiver and added latency at FA’s level, and both (α) and (β) add cycles. If the in-scope fixes do not reach 25, AR chooses among: (α) or (β) at their measured cost, under Daniel’s S1 bar; a declared exception for the residual over 25; or a structural option AR names. FA recommends the cheapest that holds the rules: a cut that costs S1 0.2% or less, otherwise the exception.

**AR’s structure first (AR 585, FA-38; FA, 2026-12-20).** These steps update rev 80’s order and who decides what.

- **(γ) first: Shannon-expand the back of the loop.** Every term after the composition that depends only on the composed result and on flopped state is computed per candidate, off the loop, from the sm flops and the slot’s own flops. That covers the flags’ count, the pointer and nf selects, and bz/none. Each candidate map arrives with its pop/pointer/nf outcome for each case of the composition, so the walk composes outcomes, not maps, and ends in an and-or select of precomputed one-hots (about 2–3 NGD where 5 stood). If the walk is rotated by the pointer p inside the loop, compute it per absolute start slot (4 copies) and select by p’s one-hot last. It is structural, so no cycle may move.
- **Fanout to 4 or less per leaf** for every copy, with copies per 4-bit group where CG allows (DCGE at least 75% holds; more flops are fine).
- **Order:** (γ) with the fanout fixes, then (α), then (β). EI builds (γ) and the fanout fixes. EI prices (α) and (β) in the model, reporting S1, the 74 kernels, single-warp and multi-warp, the loop’s NGD and the flop count.
- **Who decides:** (α) or (β) goes by Daniel’s bar on S1: up to 0.2% is FA’s, 0.2–0.5% is Daniel’s, with the 74 kernels and multi-warp reported beside it. An exception to 25 NGD on a flop-to-flop loop is Daniel’s alone, put to him by AR on FA’s numbers. This corrects rev 80’s last bullet.

**Fanout done, (β) priced (EI-35; FA, 2026-12-20).** The fanout work takes the loop to 27.2 NGD in both units, with the logic alone at 23.5 and 23.6. That work is: smn in 16 copies, pop and flag stored apart, 4-bit select groups, and fv from flops. The residual path is cf, then the select, then w1 and the second composition, then ptr, then pon/nfo/hold, then pop and its copies: about 2.2 over. dec\_slot passes CG, with its lowest DCGE 84% medium, under one shared ct\_en.

- **(α) withdrawn:** m2 is already composed beside w1, so a flopped m2 removes no level.
- **(β) recorded:** S1 0.0%, the 74 kernels +0.591%, single-warp +0.354%, multi-warp +2.978%, contend +6.23%, RTL 24.4/24.6. It is the fallback, not the choice, because +3% on multi-warp is a black eye that S1 does not show.
- **(γ) next:** the residual’s back half (ptr, pon/nfo/hold, pop) is what rev 81’s Shannon expansion removes. EI builds it on the fanout work. If it reaches 25, it lands with no cycle moved. If not, (γ)’s residual and (β)’s price go to AR for Daniel.

**(γ) built (EI-37; FA, 2026-12-20).** The Shannon-expanded back end is built and cycle-exact, and CG passes. dec\_slot’s selection loop and part placement are now under 25. Two flop-to-flop paths remain, both fanout:

- **dec\_slot at 26.0:** the candidate-map next state (a pop copy, then the rows past the pop, then dec\_map, then the cmi/cmp flops), whose row pair bits fan out 20–34 plus 22. ABC moves it by up to 1.6 between runs.
- **dec\_emit at 25.4:** the picks’ composition after the receiver select, where one selected em bit fans out to 60.

The fixes stay inside the rules, so nothing goes to AR or Daniel yet:

- **Copies of the em select in dec\_emit,** the fewest that leave margin, split by consumer. Up to about 800 flops is accepted.
- **Per-output-group pair bits in dec\_map** in dec\_slot, with each pair bit driving 16 or fewer.
- **The bar:** 24.5 or less flop to flop in both units, on two consecutive check-ngd runs, to absorb ABC’s variation.
- **Area:** dec\_emit’s cells grew by 47% with (γ). EI reports what grew and shares terms where it costs no depth.

(β) remains the recorded fallback. If the fixes miss, (γ)’s residual and (β)’s price go to AR for Daniel.

**Step 1 measured (EI-38; FA, 2026-12-20).**

- **dec\_emit is closed** at 23.1 flop to flop (inputs 23.7) on three runs, with no flops added. The picks’ second composition reads the composed pair (k2 = m2 ∘ k0), the flag’s mask goes on after the lookup, and pc\[2\]/pc\[3\] reuse w1. dec\_emit’s +28k generic cells are (γ)’s per-pointer-case compositions. They are accepted: sharing more costs about 4 NGD.
- **dec\_slot is at 25.0–25.5** on the candidate-map next state, which is outside the pop loop: the pop copy, then the row select (fanout 16), then the row bit (fanout 17), then dec\_map\_g, then the flops. (β) is not taken for it, because +3% on multi-warp for 0.5 NGD off the loop is the wrong trade.
- **Fixes inside the rules:** the row bit’s fanout to 16 or less, and retiming the row select across the pop copies (D computed from the pop’s next state, checked against the loop).
- **The bar is the rule:** 25.0 or less flop to flop and at inputs, on three consecutive check-ngd runs of the same source. This replaces rev 83’s 24.5.
- **If both fixes miss,** the residual goes to AR for Daniel, with FA recommending a declared exception over (β).

**(a) built; residual to AR (EI-39, FA-38; FA, 2026-12-20).** Flop to flop is closed in both units: dec\_slot is at 24.8 and dec\_emit at 23.1, and no cycle moved. (b) is withdrawn, because the pop’s next state lands at 23.9 and leaves no room. The residual is dec\_slot’s input path, 25.4 at sl\_sm. It is a cross-unit flop-to-flop path in the (γ) selection loop, ending in the receivers’ pop copies (fanout 11) and their enable.

- **One last try, (c).** Write the latest pop copies every cycle, with no enable on D, inside dec\_slot’s allowance of flops outside the rules.
- **If (c) misses,** FA recommends to AR, for Daniel, a declared exception of 0.5 NGD or less on that input path, over (β).
- **Landing.** (i), (γ), step 1 and (a) land once CG, lint and run-rtl pass and IN’s EI-36 fix is in a SWEEP. No budget or waiver is added before Daniel answers.

**Daniel’s ruling on the residual (DA tab rev 158, via AR 587 and FA-38; 2026-12-20).** “We can put in a ratchet NGD waiver for this case. We’ll revisit after top level block construction.” The waiver covers one path: dec\_slot’s sl\_sm/sl\_flag input, from the sender’s flag and v0 flops to the receivers’ cp pop copies. It is entered in rtl/ngd-ratchet.json only if (c) does not bring that path to 25.0 or less. Its cap is the worst of EI’s three or more variants, and it names the deferred v0v-split fix. (β) is not taken. The pop loop is otherwise closed: every other flop-to-flop path in dec\_slot and dec\_emit is 25 NGD or less, and no cycle moved.

**(c) does not fit; the entry stands (EI-40, FA rev 168).** dec\_slot has 24 flops left of its 2% outside the rules (99 of 123 used), and the receiver and own pop copies over 25.0 are 64 to 128 flops in each of four source-neutral variants, 170 in their union. So the ratchet entry is made: one named path, dec\_slot’s sl\_sm, sl\_smn and sl\_flag inputs, capped at the worst variant (25.4 today, lowered if EI’s rerun gives less, never raised), with Daniel’s ruling, AR 587, FA-38 and EI-40 cited and the v0v split named as the deferred fix. The v0v split builds the pop versions per v0 value with no mux after the selection; it nets 0 NGD today for about 80 mux gates, and is built when the selection’s pop bit passes 4 loads for another reason, or when a change frees 0.7 NGD at its output. The spread also showed two paths that are not the exception and are fixed inside the rules before landing: X1 decode’s x1dm (25.3 flop to flop in one variant: copies of its rp bits and an inverter split) and bz\_cd02h’s NGD-7 (13.4 against 12 in one variant: a kept copy of its driver for the port). dec\_slot’s flop to flop is held at 25.0 or less on every variant.

**dec\_slot meets the rule; the known margin (EI-41, FA rev 171).** This wins over the paragraph above. Keeping lv\_cd00h (`(* keep *)`, no logic change) stopped synthesis merging it with its port copy, which was the source of the NGD-7. dec\_slot is now 24.9 flop to flop and 24.9 from its inputs on three runs, with no findings. So nothing goes into rtl/ngd-ratchet.json at landing. The margin is 0.1, and source-neutral variants of the same RTL (reordered statements, renamed declarations) move a single endpoint by up to about 0.6. Each line gives flop to flop, then inputs:

| variant | EI-40 (eb3662a1a) | EI-41 (9e8d4a169) |
| --- | --- | --- |
| base | 24.8, 25.4 | 24.9, 24.9 |
| v1 | 25.0, 25.3 | 25.5, 25.1 |
| v2 | 25.3, 25.1 | 24.9, 24.9 |
| v3 | 24.9, 25.4 | 25.1, 25.0 |

Each miss is a single endpoint, and the paths differ from variant to variant: X1 decode (x1dm), the pop copies, and xhl (the uop’s one-hot length, through ccv\_op\_slots’ popcount). The rule is held on the source that lands, not on margin over variants. Before landing, EI makes xhl one-hot per slot kind, because its cone is generated from params/ops.json, so an ops append would otherwise be a fresh roll on dec\_slot. The X1 decode copies (about 200 flops) are not built. Daniel’s ruling stays ready for the named pop path. If a later change to dec\_slot puts that path alone over 25.0, it goes on the ratchet capped at 25.1 (AR 589: the worst variant on 9e8d4a169, never raised), with the v0v split as its deferred fix. Any other path a change puts over 25.0 is fixed inside the rules by whoever made the change. Every change to dec\_slot is held to the three-run bar. That bar (rev 84) is 25.0 or less on three consecutive check-ngd runs of the source that lands, not on every variant (FA rev 173, on AR 589). The variants measure the margin; they are not a pass condition.

**What lands, and who answers a re-roll (EI-42, FA rev 175).** This wins over the xhl sentence above. EI built the xhl one-hot (4a81c82e9, on ei-xhl-oh, run-rtl pass, no flops), and it takes xhl off the list. But as a source change it re-rolled dec\_slot to 25.2 flop to flop (slp\_cd02h, from crw3’s row bit at fanout 24) and 25.5 from its inputs (sl\_sm 25.5, sl\_flag 25.3) on three runs. So 9e8d4a169 lands without it, at 24.9 / 24.9, and the one-hot stays parked. If a later change puts the named path over 25.0, the ratchet keys are NGD-3 sl\_sm\_cd02h, NGD-3 sl\_smn\_cd02h and NGD-3 sl\_flag\_cd02h, each capped at 25.1. On 9e8d4a169’s variants their worst is 25.0, 25.0 and 25.1. EI answers a change to dec\_slot’s own RTL. A change elsewhere that re-rolls dec\_slot, above all an ops.json append through ccv\_op\_slots, also goes to EI, starting from ei-xhl-oh. A re-roll that puts the named path over 25.1, with no fix inside the rules, comes to FA and then AR. The cap is not raised in advance.

**Margin where the cone is generated (EI-45, FA rev 179). This wins over the X1 sentence two paragraphs above.** The first SWEEP after 9e8d4a169 changed ccv\_ops\_pkg (MONITOR’s cls in params/ops.json), and that alone re-rolled dec\_slot from 24.9 to 25.5 flop to flop on three runs. Appends to ops.json are routine, so a 0.1 margin on a cone that ops.json generates would turn the gate red at the next one. The new rule: every dec\_slot endpoint whose cone includes ccv\_op\_attr or ccv\_op\_slots (the X1 decode, xhl and the uop length) lands at 24.4 or less on three runs. That leaves the measured 0.6 of movement. Every other endpoint is held to rev 84’s 25.0. The xhl one-hot (ei-xhl-oh) comes first, then the X1 word copies (about 200 flops) if they are needed. If 24.4 is not reachable inside the rules at a sane cost, DEC lands at 25.0 and FA takes the margin to AR. Also in EI-45: the real check-cg on the merged tree fails both units. dec\_slot has ten CG-1 form findings, fixed by writing each flop every cycle. dec\_emit has 157 flops outside the rules against 141.8 allowed, from ct\_cd02h; the fix computes gp, gn and adj from ct.cr, not flopped. And under rev 92 the top’s mask copy is read only as data, never in an enable.

**Contracts set before the block's session (AR, 2026-10-23).**

- Cracking (register TI-36; partitioning spec, DEC). DEC may crack an instruction into uops with their own ROB entries only if re-executing the earlier uops is harmless. A demotion can retire part and refetch the whole. ld.pred and st.pred with a multi-predicate mask qualify. An atomic never does.
- A paired instruction, one ROB entry (ISA v1.9 O-72, 530391d, adopted by DA; register IS-21, CP-26; OA's rev 189). DEC emits CAS as two consecutive slots of one warp, marked first and second in sched\_attr. The first carries rbase, rindex \[35:32\], scale-enable \[36\] and the 11-bit displacement \[47:37\], and becomes A1. The second carries rs\_cmp and rs\_swap with the destination, and becomes A2. Rename gives the pair one ROB entry and no second checkpoint. The go takes both slots or neither. A pair whose second slot has not arrived waits. No uop then reads more than three GPR sources. Simple RMW is a pair too (OI-80 (d), DA tab rev 94). DEC emits it as two consecutive slots of one warp, marked first and second in sched\_attr bits 17 and 18, as for CAS. The first carries rbase, rindex \[26:23\], scale-enable \[27\] and the 4-bit displacement \[31:28\]; the second carries rs and the destination. Each slot carries at most one row of each RS class and at most one name, so decode-queue heads equal rename rows in every class. Which slot takes which row is OOE's split, one a slot (OI). Rename gives the pair one ROB entry, and the go takes both slots or neither, as above.

**Sized loads and stores (ISA v1.9 O-80, a468ba9; Daniel, 2026-10-24, DA's response IS-23; AR's rev 184).** DEC decodes Format D and D′ points 10100 to 11111 in the base + index layout (rindex, scale-enable, displacement), whatever opcode\[2\] is. They are ld.u8, ld.s8, ld.u16, ld.s16, st.8 and st.16 on .global (10100 to 11001) and .shared (11010 to 11111). Each is an ordinary load or store memop (mem\_op 0 or 1), with two fields DEC adds to ccv\_dec\_ooe\_uop: xfer\_size, 2 bits (0 = the data register's width, as every other memop; 1 = one byte; 2 = two bytes), and xfer\_signed, 1 bit (sign-extend a load). OOE passes both to MIU unexamined, as it does mem\_op. DEC cannot raise O-80's F-WIDTH, a transfer wider than rdata's width or rdata at 4 bits, because the committed width is OOE's. OOE raises it at dispatch from xfer\_size and the RAT's width. Every other Format D point decodes as before.

**Flush, kill and ack (AR 470 (29), AR 480 (23); revised on AR 539 (6)).** DEC flushes a tier-1 slot's fetch-group buffer only on a kill. DEC has no launch input, so the old trigger “a new launch into that slot” is withdrawn: a slot’s buffer is already empty when its warp leaves (a demotion drains, a kill flushes, and nothing follows a final exit), and DEC asserts it is empty when a new warp\_id first arrives for a tier1\_id (D10 (4)). On a demotion it drains: every instruction it holds for the demoting warp goes to OOE as uops under the conservation rule (FET tab, 'The order'), and OOE bounds that wait (AR 481). DEC drops nothing for a stale epoch, on a demotion or after a redirect: OOE drops a uop whose fetch\_epoch is not the warp’s current one and returns its credit, so conservation holds with no credit of DEC’s to account for. This settles the conflict AR 545 names (the schema’s “DEC and OOE drop” against conservation): OA agreed in OA 686, and TI corrects the schema text (FA-10 (1)). Fetch groups carry warp\_id and fetch\_epoch as lead fields, so DEC binds nothing to a slot across a restore (AR 473 (d)). At a kill (kill\_valid, or kill\_epoch differing from its last ack if its gate was closed), DEC also drops the killed warps' uops it holds for ccv\_dec\_ooe\_uop, without waiting for OOE's credit. Its ack then waits only for its own pipeline, within CCV\_DEC\_KILL\_ACK\_BOUND = 2 x CCV\_LAT\_HOP + 4 (provisional, AR 480 (24)).

## Questions for the session

- Undecided encoding: `CCV_L_W_CLASS` = 3 (preliminary, churn low): eight uop classes, integer, float, SFU and convert, memory, control, collective, predicate, spare. DEC decides whether class is derivable from opcode at all.
- Undecided encoding: `CCV_L_W_OPCODE` = 9 (preliminary, churn high): one encoding across all three hops, owned by the schema (Q-34); a block may narrow it locally only as a strict projection. The ISA opcode census sets it, and anything decoding this field will be rewritten.
