<!-- design-snapshot url=https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 tab=MIU rev=311 exported=2026-12-02 status=living -->
> **Snapshot: do not edit.** Exported from *CCV per-block architecture specs*, tab *MIU*, at revision 311 on 2026-12-02 ([live doc](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# MIU — memory interface unit

**Owner: MA** (MIU and DCU architecture), from 2026-11-10, at Daniel's request (register, DA tab); MI implements the MIU from MA's handoff when the architecture is ready (DA tab, 2026-11-10, second row). AR wrote this tab until then; from MA's first edit, only MA edits it, and AR sends cross-block text as a row with MA in Needs. MA's handoff is `docs/miu-arch.md` in custom-cuda-core, whose section 5 listed what was stale against the schema; MA's Phase 0 (2026-11-13) reconciled it, and this tab is current as of 2026-11-15.

Block M, `ccv_miu`, one instance. Four address-generation pipes, the load and store buffers, disambiguation, the TLB and its walker, and every execute-stage memory fault.

## Scope and ports

**Owns:** four AGU pipes, the coalescer, load and store buffers, disambiguation, the TLB and page-table walker, exclusive-ownership requests for atomics, the scratchpad bounds check, and every execute-stage memory fault.

**Does not own:** the cache or scratchpad arrays, and no architectural register state. It holds transactions, not values.

| In | From | Rate |
| --- | --- | --- |
| `ccv_ooe_miu_memop` | OOE — op (or the bulk-discard command), space, ordering, `disp`, `issue_mask`, `phys_dst` | 4 |
| `ccv_rcu_miu_addr` | RCU — base, per-lane index, store data, `active_mask` | 4 |
| `ccv_ooe_miu_retire` | OOE — commit or discard | 4 |
| `ccv_spm_miu_rsp` | SPM | 4 |
| `ccv_dcu_miu_rsp` | DCU | 4 |
| `ccv_fet_miu_itlb_req` | FET | 1 |
| `ccv_rau_miu_cta` | RAU | 1 |
| `ccv_dcu_miu_fill_ntc` | DCU — refill notice | 4 |

| Out | To | Rate |
| --- | --- | --- |
| `ccv_miu_ooe_cmpl` | OOE — complete, replay, fault, MLC miss | 4 |
| `ccv_miu_rcu_data` | RCU — load data, `pred_result` | 4 |
| `ccv_miu_spm_req` | SPM | 4 |
| `ccv_miu_dcu_req` | DCU | 4 |
| `ccv_miu_fet_itlb` | FET — walker refill | 1 |
| `ccv_miu_ooe_cmpl_hint` | OOE — completion hint | 4 |
| `ccv_miu_rau_ready` | RAU — demoted warp ready | 1 |

Fifteen channels, eight in and seven out, and the widest by far: `ccv_rcu_miu_addr` alone is about 12,460 wires at rate 4 (3,111 bits a slot).

## Internals, mechanisms, risks

### Structures

| Structure | Size | Tier |
| --- | --- | --- |
| AGU pipes | 4, each 32 lanes wide | decided |
| Coalescer | per pipe, by lane group (MA-4, MA-7) | decided |
| TLB | an L0 of 6 entries per lookup slot in A2 (fully associative, round robin per slot, no broadcast; MA rev 206), and behind it a 32-entry fully associative TLB in A3 that refills the L0s (MA-8; MA rev 199). The 32-entry TLB has 1 port, with a round-robin refill grant (MA rev 203) | decided |
| Page-table walker | one, shared with FET's ITLB | decided (MA-8) |
| Load buffer | one 40-entry memop queue (MQ) holds loads and stores, a payload slot per entry (MA-5) | decided |
| Store buffer | one 40-entry memop queue (MQ) holds loads and stores, a payload slot per entry (MA-5) | decided |
| Disambiguation | none: a memop waits only behind its own warp's older memops to the same line (TI-27 (d), MA-11) | decided |
| `req_id` tables | per hop: SPM, DCU | prov |
| CTA bounds | `CCV_P_MAX_CTA` entries | prov |

### Mechanisms

- **Predicate gating**, the rule most likely to be got wrong: faults are raised only for lanes in `active_mask`, and MIU checks `active` is a subset of `issue`. Masked lanes routinely compute out-of-bounds addresses that must not fault.
- **Fault priority**, lowest lane with the highest-priority cause, reported with the lane mask and that lane's address.
- **Translation at 4 per cycle on the hit path**, assuming each instruction's 32 lanes fall in one page. A page-split access leaves the hit path and completes in passes (MA's Phase 1 architecture below).
- **Coalescing** to distinct pages for translation and to bank sets for the scratchpad. The 8-bit case must reach full bandwidth when byte ranges are bank-disjoint.
- **Exclusive ownership** for atomics, released on kill and on demotion.
- **Store commit at retire**, with retired stores draining even during teardown while pending loads are dropped.
- **Bulk discard** (A-41, A-53): on a mispredict OOE sends one `ccv_ooe_miu_memop` with `mem_op` 0xF, and MIU discards every uncommitted store and every uncommitted load of that warp whose ROB index lies in the circular range (branch, tail\] (loads by TI-21, each completed with status replay). Atomics (mem\_op 2 and 3) are exempt (OI-127): a mispredict's range never covers an issued A1, and a killed atomic finishes its pass. `rob_tag` names the branch; the tail rides the `discard_tail` overlay on `disp[4:0]` (`CCV_P_W_ROB_IDX` bits, emitted as `CCV_OOE_MIU_MEMOP_DISCARD_TAIL_LSB` / `_W`). The command gets no completion; each store it discards still completes individually.
- **L1-hit contract** (A-46, A-47): `ccv_miu_ooe_cmpl` and `ccv_miu_rcu_data` are fixed latency, and an L1 hit completes and lands its data at exactly `CCV_LAT_L1_HIT` = `CCV_LAT_L1_HIT_BASE` (7, tunable) plus the repeater stages on `ccv_miu_dcu_req` and `ccv_dcu_miu_rsp`. No completion at that cycle is the miss indication. Nothing past L1 is contracted; scratchpad loads and atomics never wake dependants speculatively.
- **Where the L1 contract starts** (A-61, A-63; custom-cuda-core `0cf039a`): `CCV_LAT_RCU_ADDR_BASE` = 1 (PF-47, adopted, AR 351; applied once OI's control passes, and reapplied as 1, not 2), so `CCV_LAT_L1_WAKE` = 13, `CCV_LAT_L1_CMPL` = 14 and `CCV_LAT_L1_HIT` = 7. `CCV_LAT_L1_HIT` runs from the cycle MIU holds both the memop and its address from RCU. 'Holds' means MIU's first registers hold both payloads (RI-11; AR rev 286). MIU's pairing and tag work start from those registers, so `CCV_LAT_L1_HIT` stays 7 with the interface flops built. The address path is usually the later one. RI-11's extra cycle is a link term, not a base (AR rev 300): a crossing costs `CCV_LAT_HOP` + its repeater stages + bnd\_rx, where bnd\_rx is 1 for a flopped receiving end and 0 for a no-flop one. miu\_rcu\_data is flopped at RCU (bnd\_rx 1; DA 116, 2026-11-09, kept). ooe\_rcu\_issue has been zero-cycle at RCU since RA-43 (bnd\_rx 0). rcu\_miu\_addr's end at MIU is no-flop (bnd\_rx 0): MIU's end of rcu\_miu\_addr stays at 0 NGD (A1 reads the capture registers), so neither contract grows. Measured from OOE's issue (history: at RCU's block-internal base of 5, before PF-47, `CCV_LAT_L1_WAKE` was 17, 16 before RI-11, and `CCV_LAT_L1_CMPL` 18):
  - start = max(memop crossing, issue crossing + `CCV_LAT_RCU_ADDR` + `ccv_rcu_miu_addr` crossing);
  - `CCV_LAT_L1_WAKE` = start + hit + data crossing − issue crossing = 13 at PF-47's base 1. The issue's bnd\_rx sits in both the start and the subtracted crossing, so it cancels while the address path binds; the extra cycle is miu\_rcu\_data's flopped end at RCU. History: 17 at base 5 (16 before RI-11);
  - `CCV_LAT_L1_CMPL` = start + hit + completion crossing = 14 at PF-47's base 1. The completion's end at OOE adds nothing. OOE takes `ccv_miu_ooe_cmpl` and `ccv_miu_ooe_cmpl_hint` both at no-flop ends of the first kind, capture registers enabled from OOE's own flops (OA rev 363, configuration C9: +0.444% S1, and OOE's ROB sees a memop's done a cycle later, inside OOE). So bnd\_rx(miu\_ooe\_cmpl) is 0, and `CCV_LAT_CMPL_HINT` 2, `CCV_LAT_FILL_NOTICE` 4 and `CCV_LAT_MLC_HIT_MAX` 39 stand. MIU and DCU change nothing for RI-11. The two channels must keep one end treatment: flopping either alone breaks the hint's lead, and TI asserts it. History: 18 at base 5 (19 between RI-11 and RA-43, when the issue's flopped end at RCU sat in the start).

  Each crossing is `CCV_LAT_HOP` (2) + its repeater stages, and both values assume no repeater stages.
- **One address message per memop** (RA-21, settled by AR). `ccv_rcu_miu_addr` is slot-bound, slot k to pipe Pk, and fixed-latency. Every memop OOE issues, a fence included, gets exactly one address message, `CCV_LAT_RCU_ADDR` after its issue. A fence's carries only `rob_tag` and `active_mask`, and every other field is don't-care. A bulk discard (mem\_op 0xF) goes from OOE to MIU alone and gets none. MIU returns each slot's credit in the cycle its message lands and has no stall path on this channel: nothing in MIU may refuse an address.
- **The sectioned footprint** (OI-33; RA-21). A memop's `pipes` field is its footprint over P0-P3 at its data position: four pipes at 32-bit `chwidth`, two at 16 and one at 8. Slot k of `ccv_rcu_miu_addr`, `ccv_miu_dcu_req`, `ccv_miu_spm_req` and `ccv_miu_rcu_data` is pipe Pk. `phys_dst` is a row, and `dst_pos` and `dst_width` the slice a load writes; `load_data` carries the slice right-aligned in each lane's 32 bits. The stub checks that `pipes` matches `chwidth` and `dst_pos`. How MIU uses the footprint's pipes beyond the address slot (lookup slots, data beats) is in MA's Phase 1 architecture below.
- **Orphaned responses dropped** on a validity check, since holding the entry would refill the buffer and stall again.
- **MLC miss notification**, which is the primary demotion trigger and rides the completion path.
- **Addressing**: `disp` sign-extended, `scale` derived from `chwidth`, or from xfer\_size for a sized transfer (O-80). A 4-bit memory access is F-WIDTH, raised by OOE at dispatch (O-80), never by MIU.

**Refill completion hint** (AR, 2026-10-21; register OA-23, OA's acceptance at its rev 140), a contract on MIU before its session:

- **The hint.** On DCU's refill notice (`ccv_dcu_miu_fill_ntc`, `CCV_LAT_FILL_NOTICE` ahead of the response), MIU sends a hint on ccv\_miu\_ooe\_cmpl\_hint, the fixed-latency notice channel beside `ccv_miu_ooe_cmpl`: a valid and the completing memop's RS identity as OOE sent it on `ccv_ooe_miu_memop`. Its completion's valid follows exactly CCV\_LAT\_CMPL\_HINT (2) cycles after the hint's fields land. A refill's completion valid follows its response valid by CCV\_LAT\_MIU\_FILL = 2, MIU's pass-through, confirmed by MA (TI-23). The hint is a promise. A completion that does not follow is a defect, not a cancelled wake.
- **How MIU keeps it: slot reservation.** MIU's L1-hit completions are fixed at `CCV_LAT_L1_HIT`, so MIU knows its completion slots that far ahead. It reserves the refill's slot when it sends the hint, and never displaces a contracted hit.
- **Stateless echo.** MIU stores the RS identity with the memop and echoes it on the hint and on the completion, as it echoes `phys_dst`. OOE decides whether a hint or completion is stale, never MIU (register OA-23: the identity's form is OA's).

**Committed stores carry no live tag** (AR, 2026-10-21; register TI-24). Once a store commits at retire, nothing matches it by `rob_tag` or `warp_id` again. Bulk discard and kill touch only uncommitted stores. A committed store drains by its store-buffer entry. So a tier-1 slot's ROB tags, or an exited warp's `warp_id` given to a new launch, may be reused while it drains.

**A demoted warp's loads are abandoned, not awaited** (AR, 2026-10-22; register TI-21, AR's rev 106, OA's rev 160, PF-23). A demotion's squash sends the bulk discard (`mem_op` 0xF) for the warp, with its uncommitted loads included. For each discarded load MIU:

- **sends its one completion now**, status replay (A-41), and marks the entry orphaned;
- **(a) writes no `ccv_miu_rcu_data` after that completion.** If the load's data beat has already started, MIU finishes the write first, and the completion may then carry its real status. This makes OOE's deferred free safe, because the freed register may go at once to another slot's warp;
- **(b) raises no hint for an orphan**, and ignores its `ccv_dcu_miu_fill_ntc`;
- **(c) sends exactly one completion** when a discard races a normal completion in the same cycle;
- **drops DCU's eventual answer**: no completion and no data. The line still fills DCU, so the restored warp's replayed load hits.

**The ready report.** MIU counts each warp context's orphans in flight (32 counters, at most 2^`CCV_P_W_REQ_MIU_DCU` each). After a demotion's discard (branch == tail), once the warp's count is zero, MIU sends `warp_id` on `ccv_miu_rau_ready` (rate 1, MIU to RAU). RAU marks the parked warp ready to restore. A mispredict's discard adds to the count but sends no report. A kill clears the warp's count and its pending report, and sends none (MA-55, MA-59 (c)). The cost: an orphan holds its entry and `req_id` until DCU answers, which is MIU's pressure and never the slot's.

**Read-only memory and F-RO (AR, 2026-10-22; register TI-26; ISA O-51, §5.2, §12.5).** MIU raises F-RO, cause 8, on any lane in active\_mask of a store or atomic whose effective address lies in either read-only region. Loads are never checked. The check is on the effective address, before MIU maps the launch window.

- The launch window. Address bits \[47:16\] equal LAUNCH\_WINDOW (LAUNCH\_BASE >> 16 = 2). The whole window is read-only, not just the block, so no per-CTA bound is needed. An address there past the block's end is unmapped, and F-ADDR wins, or it is read-only.
- The .const range. \[const\_base, const\_limit) from ccv\_rau\_miu\_cta, held per CTA slot (8 × 128 bits). Any byte of the access in the range faults (ISA v1.9 §12.3; §5.2 at 46bb17c, no padding). The limit may be at any byte, so a store can straddle it, but its first byte then lies below the limit. The base is 64 KiB-aligned, and every access is naturally aligned (O-58), so nothing straddles the base. So const\_base ≤ addr < const\_limit on each lane's first byte is exact: two compares. Every atomic faults, a failing cas included, and st.pred is a store. An empty range faults nothing.
- No effect. An instruction with an F-RO lane has no effect on any lane. A store puts nothing committable in the store buffer, and an atomic sends no exclusive request, so a read-only line is never exclusive or dirty in the core. Priority is last in §12.5, and the record takes the lowest such lane's address. A squashed path's store only marks its entry.
- Host writes. A host write to \_\_constant\_\_ data, or any host write, between launches reaches MIU's loads through the coherent boundary: MLC's probe invalidates DCU's copy (ccv\_mlc\_dcu\_probe). MIU holds no data across launches, so nothing of MIU's is stale. Its TLB is, if the host remaps: CRU invalidates the whole TLB while launch is closed (MA-10).

**A load behind an older store (AR, 2026-10-22; register TI-27 (d)).** MIU holds a load while any older store or atomic of its warp that overlaps one of the load's lines has not yet written DCU, committed or not. Nothing is forwarded from the store buffer. This is exact with no disambiguation, because OOE issues a warp's memops in program order (OI-15), so every older store is already in MIU. It cannot deadlock, because the store retires without the load. Line granularity is decided (MA-11); a byte-granular check is not built. Store-to-load forwarding is PF-42.

**A bit-masked st.pred (ISA v1.9 O-63, c685aee; register IS-18, AR's revs 132 and 133).** st.pred stores only the issuing group's bits, merged as one indivisible step. To OOE it is a store. Once it commits, MIU drains it as a read-merge-write of each word it names, up to four contiguous words in one 16-byte frame: new = (old & \~m) | (d & m). m is the entry's active\_mask, which equals the issue mask, since st.pred has no guard. d is the store data. That is 128 two-input muxes in the drain.

- Global: one line holds the frame. MIU takes it with exclusive ownership and holds it from the read to the write, as for an atomic, so no other agent's write lands in between.
- .shared: MIU reads the bank words and writes them back with no other access to those banks in between, using CCV\_L\_W\_SPM\_OP's read-modify code.
- It runs after commit, so it is never speculative. If m is empty, nothing is read or written. F-RO, F-ALIGN and F-SHARED are raised at execute, as for any store. A younger ld.pred waits for the write under the older-store rule above.

**Predicate transfers on the channels (AR, 2026-10-23; register TI-36).** ld.pred is mem\_op 4 and st.pred is mem\_op 5. DEC cracks a mask of N predicates into N uops, in ascending order, uop k at disp + 4k, one predicate each. MIU forms the address from lane 0's element of base\_per\_lane plus disp, whether or not lane 0 is active. st.pred's word rides in store\_data's lane 0 slot, and ld.pred's returns as pred\_result to the memop's phys\_pred, gated by active\_mask. A fault names active\_mask and the word's address. The cracked uops are separate ROB entries, so a demotion between them re-executes the earlier ones. That is sound because both forms are idempotent there: the slot is warp-private, and the predicate source is unchanged.

ld.pred's pred\_result lands on ccv\_miu\_rcu\_data at the cycle a GPR load's data would (OA's rev 180). On an L1 hit that is CCV\_LAT\_L1\_WAKE's fixed time, so OOE wakes a predicate consumer by the same rule as a GPR one, with no second latency class.

**Atomics' address (ISA v1.9 O-72, 530391d, adopted by DA; register IS-21, CP-26).** Every Format M form addresses as Format D's base+index does: (rbase << 16) + (rindex << scale) + disp for .global, and rbase + (rindex << scale) + disp for .shared, which is flat. A1 forms each lane's address in the AGU on that path, base\_per\_lane and index\_per\_lane, at no new cost. MIU keeps each lane's address from A1 to A3, as it already holds the line across that span, so A3 names no address sources. A further pass (more = 1) re-issues A1, which forms the addresses again from its own renamed sources.

Kill obligations (OA 436, final per OA 438 and AR 385, on TI-485 (5)(a); the OOE doc's Atomics "Demotion and kill" and V-70). MIU completes every outstanding memop of a killed warp, A1 included, and OOE's kill ack waits on them all. An atomic's pass in flight keeps its state, address and exclusive hold (or SPM bank entry) from A1 through its A3. OOE still issues that A3 after the kill, and MIU completes it with more = 0 and releases the hold. A kill starts no further pass. A DCU read withheld for an uncorrectable error (MA-19, TI-485) still completes to OOE, with no data. Under a machine check the values are moot, and the pass's A2 and A3 run as usual, so any hold is released. Dropping a memop without a completion would need a no-data completion OOE can tell apart, which is a row in OA's tab first.

**The .shared adder is 32 bits and drops its carry (ISA v1.9 §5.1, .shared is flat 32-bit; register CP-33, TI's rev 156).** Every .shared address, of a Format D memop or a Format M atomic, is rbase + (rindex << scale) + disp taken modulo 2^32. disp is sign-extended into that 32-bit sum. A carry out of bit 31 is discarded, so LLVM's base - 256 + t\*4 lands where ccv-sim puts it. F-SHARED's bound check is made on the wrapped 32-bit address. Only .global's sum, (rbase << 16) + (rindex << scale) + disp, is wider.

**atom.add.f32 (ISA v1.9 O-76, Format M 9 and 25; Daniel, 2026-10-23, DA's response IS-14 item 1; AR's rev 166).** MIU does no arithmetic for it. A1 and A3 are an integer RMW's: the read and the write under the line hold, and the address kept between them. The add is A2 in LANE's existing FP adder. There is no adder at the RMW site, which was Daniel's condition. One rule becomes observable here. Each pass takes, for every address, the lowest lane not yet done, so same-address lanes apply in ascending lane order as O-76 and the AR-21 rule require. A lane deferred because its line is unavailable cannot be overtaken by a higher lane at the same address, since that lane needs the same line. An integer add could not show the order. An FP add shows it in every result, and so does exch's old value. TI's chain check holds the order per address.

**A narrow address register contributes its element, zero-extended (ISA v1.9 O-79, 1891eb0, amending O-39; register AR-24, AR's rev 182).** base\_per\_lane and index\_per\_lane come from RCU's operand read of the register's section set, and a sliced register holds nothing above its element. So an 8- or 16-bit base or index enters the AGU's sum zero-extended to 32 bits, before the shift and the scale. This holds in every form: Format D, Format M, and the .local and predicate transfers. It is the only reading the core can give, and ccv-sim is to read a narrow address register the same way under O-79 (CP's change).

**Sized loads and stores (ISA v1.9 O-80, a468ba9; Daniel, 2026-10-24, DA's response IS-23; AR's rev 184).** The memop carries xfer\_size (0 = the data register's width, 1 = one byte, 2 = two bytes) and xfer\_signed, from DEC through OOE. MIU's changes are small, because it already moves 1- and 2-byte transfers.

- Size. A nonzero xfer\_size sets the transfer, and the byte mask with it. Zero keeps today's rule, the data register's width.
- Address. Scale-enable shifts rindex by the transfer size, 1 or 2 bytes, so the AGU's scale takes 0 or 1 from xfer\_size: a two-way mux before the adder. F-ALIGN checks the transfer size (O-58): a halfword must be 2-byte aligned. A byte is always aligned.
- Load fill. MIU extends each lane's byte or halfword to rdata's width before ccv\_miu\_rcu\_data: zero-filled for ld.u8 and ld.u16, sign-filled for ld.s8 and ld.s16. rdata stays at its committed width, usually 32. That is the whole datapath cost: per lane, a fill of 8 or 16 bits from the element's top bit or from zero, after the existing byte select. It adds about one mux level to the return path after the byte select. It fits the L1-hit contract's fixed latency without a stage: the fill sits in R2 after the lane extract (the L1-hit budget below).
- Store. st.8 and st.16 write rdata's low one or two bytes, which MIU takes from the store data RCU sends, with the byte mask at the transfer size. The partial-line store path (DCU's read-merge) is unchanged.
- Faults. O-80's F-WIDTH (a transfer wider than rdata's width, or rdata at 4 bits) is OOE's, at dispatch. MIU's execute faults (F-ALIGN, F-ADDR, F-SHARED, F-RO) apply per lane as for any memop.

**Slot-form addressing (ISA v1.9 O-45; AR, 2026-10-22; register TI-31).** A slot-form load or store names launch slot k (arg\_slot on ccv\_ooe\_miu\_memop, with slot\_form). Its window is the 32-bit word at launch\_block\_addr + 32 + 8k. MIU holds a window table per CTA slot: 16 windows × 32 bits × 8 slots = 4,096 flops, plus 128 valid bits. It reads the table, registered, when the memop arrives, CCV\_LAT\_RCU\_ADDR cycles before the index from RCU, so the AGU sees a flop. An invalid entry makes the access an L1 miss: MIU reads the window's line and fills every slot that line holds (slots 0 to 11 or 12 to 15), then performs the access. The valid bits clear on the slot's ccv\_rau\_miu\_cta, which overwrites the slot with no retire message, and on every kill (MA rev 328 (8)). Clearing all 128 on a kill needs no CTA map, and is always safe: an invalid window costs only a refill from the launch block, and a launch's windows are invariant. A window fill writes the table only for a live memop's response, never an orphan's, a killed warp's or a discarded load's; a live memop's fill lands before it completes, so before its warp's exit or kill ack and the slot's reuse (MI-22, MA rev 187). Assertion: no fill to a slot whose ccv\_rau\_miu\_cta is newer than the fill's request; control: an orphan's response that fills, across a slot reuse. Within a launch the windows are invariant (§5.2), and F-RO forbids writing them. Fault checks apply to the formed address.

**Interleaved local (ISA v1.9 O-69, 961eb60; DA's adoption of IS-19, 2026-10-23).** ld.local, st.local, ld.pred.local and st.pred.local name no base register. Lane l's byte b, an unsigned 17-bit offset, is at ((local\_base + CCV\_LANE\_CONTEXTS) << 16) + (ctx << 22) + 128 × ⌊b / 4⌋ + 4l + (b mod 4). ctx is the device-unique warp context, (core index << CCV\_W\_WARP\_ID) | warp\_id, which is the memop's warp\_id with the strapped core index wired above it. The predicate forms take lane term 0, so they are one word a warp, with O-63's merge on the store.

**Interleaved private window (IS-24 option W, adopted by DA 2026-10-26; PF-46; ISA O-83, §5.9, compiler 3424e9a).** Any .global access, of any form, is interleaved when the rbase of the lowest lane in its issue mask lies in the window, an aligned run of 2^k 64 KiB windows starting at W: rbase >> k equals W >> k, with k fixed by the device constant CCV\_PRIV\_WINDOWS. W is local\_base plus 3 × CCV\_LANE\_CONTEXTS, which MIU forms once a CTA from local\_base as ccv\_rau\_miu\_cta delivers it at the CTA's dispatch (TI-47 (a)), and holds beside it: about 32 flops a CTA slot. So W is valid before the CTA's first memop, and needs no launch-block fill: compiled code reads word 24 with an ordinary load, which never fills the table. The decision compares every lane's rbase high bits in parallel and takes the lowest issuing lane's result from a priority encode of the issue mask, about 1,000 to 1,500 gates, beside the address add, not after it. Lane l's logical offset is b = ((rbase − W) << 16) + (rindex << scale) + disp, exact; b outside \[0, L) raises F-ADDR. So does an access decided ordinary whose address lies in the run's own windows, a launch-slot form's included (§5.9; IS's rev 171): the run is reached only through an interleaved pointer. TI built both checks (5fe7177, gate kernel privwin). Its byte goes to R(ctx) + 128 × ⌊b / 4⌋ + 4l + (b mod 4), with R(ctx) the warp context's region, 32 × L bytes apart, wiring as O-69's ctx << 22. MIU forms it in the base + index form's own 3-input add: rindex rewired as {rindex\[31:2\], 11111, rindex\[1:0\]}, disp as {disp\[31:2\], 00000, disp\[1:0\]}, and rbase's k low bits, which are (rbase − W) since W is aligned, placed where b's bits \[16+k−1:16\] land after the same rewiring, at \[20+k:21\]; the region term is the fourth operand. The ones carry bit 1's carry straight to bit 7, and bits \[6:2\] of the sum are then replaced by l. AR's revs 211, 215, 218 and 219 put this in one sum, one more carry-save level per lane and no new adder. That does not fit (MI-21): the decision needs rbase, which lands at H, so a decision ahead of the carry-save level makes A1 about 32 NGD. So each lane forms two sums in parallel, ordinary and interleaved, and the decision picks between them after the adders (MA, MI-21 (a)). The interleaved sum is narrow. R(ctx) is aligned at 32 × L (ctx << 22), and 128 × ⌊b / 4⌋ + 4l + (b mod 4) lies below 32 × L, so the bits above that alignment are R(ctx)'s own wiring. Its adder spans only log2(32 × L) bits, after one carry-save level over the rewired index, disp and rbase's k low bits. The \[0, L) check on b runs from the same operands beside it, and F-ADDR takes it ANDed with the decision at the end. The decision is then about 8 NGD: the per-lane compares, and lane d's result taken by a one-hot select flopped at H-1 from the issue mask. The 32 × 48-bit operand fanout leaves its path, and the late select costs 1 NGD, so A1 stays within 25 with no extra cycle. miu\_lead's leaders do the same. Every access stays in its lane's 4-byte cell (F-ALIGN). Sized forms and atomics act per lane in the cell; ld.pred and st.pred take l = 0. A plain access into R(ctx) is an ordinary .global access (IS's rev 167); no check.

- local\_base is launch-block word 24, which RAU also sends on ccv\_rau\_miu\_cta at dispatch (TI-47 (a)), so neither O-69's local forms nor W wait on the window table's fill. The table keeps local\_base + CCV\_LANE\_CONTEXTS per CTA slot, added once at the CTA's arrival: 8 × 32 = 256 flops and 8 valid bits.
- The uniform part, the window term plus ctx << 22 plus 128 × ⌊b / 4⌋, is one 48-bit scalar add a memop. It is made in the cycles the memop leads RCU's operands, and feeds the AGU's displacement input. The 128 × ⌊b / 4⌋ term reaches at most bit 21, under ctx << 22, so those two never overlap.
- The per-lane base input is gated to zero, and the index input takes 4l, or 0 for the predicate forms. A word access is then one line and one page a warp. The memop's displacement is 17 bits for these forms.
- ctx needs no memop field (OA's rev 183). MIU forms it from warp\_id and CCV\_P\_CORE\_ID, and the stubs and RTL assert that it equals the value srd #2 gives the same warp.

### Risks

**Q-18 is closed** (2026-11-04; AR's responses RA-10 and RA-36): the AGUs and the coalescer stay in MIU, and `ccv_rcu_miu_addr`, about 12,460 wires, is a floorplan adjacency with RCU (Q-42), not a partitioning change. The block's defining risk is now the L1-hit budget: `CCV_LAT_L1_HIT_BASE` = 7 includes the MIU-DCU round trip, two crossings at `CCV_LAT_HOP` = 2, which leaves about three cycles for the AGU, translation, DCU's lookup and the return datapath (the L1-hit budget below).

**Four tag and TLB lookups per cycle** is the dominant NGD and area item. Decided: the TLB has 4 read ports, the tags are a register file banked with the data, and the data is 8 single-ported half-rate banks (DA rev 123, MA-16) whose conflicts resolve in slot order (MA-7, MA-8).

**Disambiguation is not built**: the own-warp line hold replaces it (MA-11).

### Questions for the session

- **Settled (Q-18, closed 2026-11-04): the AGUs and the coalescer stay in MIU**.
- Answered: TLB size, associativity, and whether the walker is shared with FET or duplicated: 32 entries, fully associative, walker shared with FET (MA-8).
- Answered: load and store buffer depths, which set the `req_id` widths: one 40-entry MQ; req\_id 6 bits toward DCU and 5 toward SPM (MA-5, MA-6, MA-15).
- Settled (ISA O-58): every access is naturally aligned at its transfer size, and F-ALIGN is a check of the low address bits against that size, per active lane, beside the AGU's sum.
- Settled (ISA O-51; register TI-26): .const is hardware-protected, and a store or atomic into it, or into the launch window, raises F-RO. See Mechanisms.
- Answered: page-split serialization, one lookup port or spread across four: it leaves the hit path and completes in passes.

## MA's Phase 1 architecture: resource model and L1-hit budget

**Status: decided.** MA's draft of 2026-11-13 was agreed by AR (rev 344) and, for MA-4, by OA (OA-408, OA-410). Daniel's rulings of 2026-11-15 (DA rev 121) build the L1 for 512 KiB, with 64 and 128 KiB as configured-down points at the same hit latency (PF-51 tracks a latency that follows the size), and keep MIU and DCU as separate blocks; a merge, tags inside MIU or a direct return to OOE is a Phase 2 decision (MA-9 closed). The hit path is budgeted at `CCV_LAT_L1_HIT` = 7 at 512 KiB with the set index sent as a lead field (B below); AR's PF-33/PF-47 sweeps at hit base 7, 8 and 9 price the fallback. AR agreed MA-1 to MA-8, MA-10, MA-11, MA-12 and MA-14 (AR revs 344 and 345), MA-5 as per-slot credits at 10 a slot (AR revs 345 and 347; OI-138 measured the select at 0 NGD), and DA answered MA-13. MA-15's parameter and schema changes are applied (TI 420, TI-420's a46afef7). The set-index lead (AR 362, MA rev 65) is TI's next (TI-449); until it lands, the schema and params win. AR's condition stands: `CCV_LAT_L1_HIT_BASE` = 7 holds only while `ccv_miu_dcu_req` and `ccv_dcu_miu_rsp` keep link\_n 0, so MIU and DCU abut (a floorplan constraint under Q-42).

**Also decided.** The memop watchdog is `CCV_P_TIMEOUT_MEMOP` = `CCV_MEMOP_CREDITS` × `CCV_P_TIMEOUT_MEM` = 20480 per slot (MA 51), since MIU holds a warp only behind its own memops. The performance baseline is coremark-derived-priv, the window form (AR 358). A gather of 25 to 32 lines leaves the L1-hit contract (MA-4's eligibility rule), and more L1 ports are ruled out as its fix: the fix is the layout (IS-24 option W, O-83).

### The L1-hit budget (MA-1, MA-2)

With abutted links, `CCV_LAT_L1_HIT_BASE` = 7 closes **with no slack**, and only if DCU reads its arrays and decides a hit in two cycles. The two crossings cost 4 of the 7 cycles. A set index sent as a lead field buys one cycle back, but only if a way fits in a page.

The convention (MA-1, agreed by AR rev 344):

- H is the cycle MIU's first registers hold both the memop and its address (A-61).
- A crossing launched at t has its valid held at t+1 and its payload held at t+2 (`CCV_LAT_HOP` = 2, valid a cycle ahead of payload).
- "Leaves at H+7" means the valids of `ccv_miu_ooe_cmpl` and `ccv_miu_rcu_data` launch at H+7, with RA-40's lead fields; `load_data` launches at H+8.

**Strawman A (not chosen): physically indexed, no new field.**

| Cycle | Where | Work | Budget |
| --- | --- | --- | --- |
| H | MIU A1 | AGU: per-lane 3-input sum (48 bits .global, 32 .shared), slot, local and window forms; F-ALIGN; lane-group leaders (resource model below) | 25 NGD |
| H+1 | MIU A2 | `miu_dcu_req` valid launches (known from the memop alone). TLB, 4 ports; F-ADDR, F-SHARED, F-RO; group check and dedupe; byte masks | 25 NGD |
| H+2 | link | the req payload launches (PA, size, mask, data) | – |
| H+3 | DCU D1 | payload held; tag and data arrays read on the index | one array access |
| H+4 | DCU D2 | tag compare over 8 ways, hit and way; rsp valid flopped | 25 NGD |
| H+5 | DCU D3 | rsp valid launches; 8:1 way select of 1,024 bits, flopped | 25 NGD |
| H+6 | MIU R1 | rsp valid held; completion valid and section schedule flopped; rsp payload launches | 25 NGD |
| H+7 | MIU R2 | completion and data valids launch, with the lead fields; `read_data` held; lane extract (up to 32:1 a lane) and O-80's sized fill | 25 NGD |
| H+8 | MIU out | `load_data` launches | – |

Nothing is left over, so under A the 512 KiB array, any second cycle of array access and any repeater stage on either link push the base to 8. Each cycle of L1 wake costs about 2% on single-thread code (AR-24). That is why B is chosen.

**Chosen, B: the set index as a lead field on `ccv_miu_dcu_req`.** MIU sends the set index, whose low 3 bits name the bank, with the request's valid, at H+1, and DCU starts its arrays at H+2 while MIU translates. That frees one cycle: margin for a 2-cycle array, or for the 512 KiB array at base 7. It needs the index bits inside the page offset, so a way must fit in a page. With 64 KiB pages (`CCV_L_PAGE_SHIFT` = 16; MA-2, MA-15) and the 512 KiB 8-way L1's 64 KiB way, the index bits \[15:7\] sit inside the page offset, so B holds at 512 KiB and at every configured-down size. The lead field is an interface change: an MA row asks AR and TI for it (MA rev 64). AR agreed (AR 362) on six conditions, all accepted (MA rev 65): (1) a params require, `CCV_DCU_SETS` × `CCV_P_LINE_BYTES` ≤ the page; (2) the index comes from the final formed address of the slot's position-chosen leader, and A1 still closes in 25 NGD; (3) the array read on the lead is speculative, and no state, LRU included, changes until the payload; (4) 9 bits a slot, no separate bank field (AR 364), held a cycle ahead of the payload; (5) DCU's 36 capture flops are a lead waiver (`"lead": true`) in DCU's 2%; (6) probes and fills do not change. B saves +0.57% on cm128priv against hit 8 at 512 KiB (AR 362). If the 512 KiB array needs more than B's margin, AR's base-8 runs price that.

**What the budget assumes, for check-ngd:**

- an SRAM read is one cycle from a registered index, outside the 25 NGD (MA-3 (b): hard SRAM macros, `rtl/macro/ccv_common_sram_*`, TI rev 409);
- MIU's end of `rcu_miu_addr` stays 0 NGD, and A1 reads the capture registers;
- `CCV_LAT_MIU_FILL` = 2 holds by the same R1 and R2 stages: a refill's rsp valid launched at t gives the completion valid at t+2. MA confirms 2 (TI-23).

O-80's sized fill and O-83's interleaved sum both fit: the fill in R2 after the lane extract, and the interleaved sum in A1 as a second, narrow adder per lane, selected after both adders (MI-21 (a)).

**Early no-hit (MA-4, OA-408 and OA-410, decided).** A load that loses the contract for a reason A2 knows (lane-group check, page split, TLB miss, bank conflict) sends a 1-bit no\_hit on `ccv_miu_ooe_cmpl_hint`, launched at H+2 (`CCV_LAT_MIU_NOHIT_A2` = 2), so `CCV_LAT_L1_NOHIT` = issue-to-H + 2 + `CCV_LAT_HOP` = 9 under PF-47, 4 cycles before the speculative wake at `CCV_LAT_L1_WAKE` = 13, and OOE wakes no dependant. It is advice, never a promise; a refill hint wins a slot collision. A tag miss keeps today's signal, the missing completion.

### Pipes, lane groups and lookup slots (MA-4, MA-7)

A memop's footprint is its lookup budget. A memop of footprint F pipes (4, 2 or 1 at 32-, 16- or 8-bit) owns lookup slots Pk of its footprint on `ccv_miu_dcu_req` in its first pass, as it owns those slots on `ccv_miu_rcu_data`. Co-issued footprints are disjoint (V-60), so a cycle's first passes never ask for more than `CCV_DCACHE_LOOKUPS` = 4 lookups, and no arbiter sits on the hit path.

- **AGU.** Four AGUs, each 32 lanes wide, one per address slot. A memop holds its AGU for one cycle, A1. Misses and later passes park in the queues, never in a pipe, unlike the stub, whose job holds its pipe to completion.
- **Coalescing by lane group, per pipe.** The memop's 32 lanes split into F groups of 32/F consecutive lanes, group g on the footprint's g-th slot. Each group's lookup is the line of its lowest active lane, its leader. All F leaders are found in parallel. A2 compares every active lane's line with its group's leader, and compares the leaders pairwise to drop duplicate lookups. That is two levels of compare and a priority encode, with no serial search. A shared coalescer that finds up to four distinct lines among 32 lanes needs four serial leader searches, about 60 NGD, so it does not fit A2.
- **What one pass covers.** Unit stride is one line at every width. A 32-bit stride of 2 or 4 words is two or four lines, one per group pair or group. So every footprint carries its width's natural access pattern in one pass.
- **Eligibility for the L1-hit contract.** A load completes at `CCV_LAT_L1_HIT` only if every active lane matches its group's leader, the access stays in one page, its lookups meet no bank conflict, and every lookup hits. Otherwise there is no completion at H+7, and OOE treats it as a miss. Its remaining lines go out in later passes from the load queue, on idle lookup slots, and it completes past L1.
- **Bank conflicts.** DCU's data array is 8 half-rate banks by line address bits \[9:7\] (DCU tab, Internals). A cycle's deduplicated lookups that collide on a bank go in slot order. The later one loses its first pass and its contract, never someone else's.
- DCU bank credits (MA-24, MA-25; AR 382). MIU keeps two credit counters per DCU bank, which reset full: 16 lookup entries (CCV\_DCU\_BANK\_QDEPTH) and 12 store-data entries (CCV\_DCU\_BANK\_STDATA). A lookup goes to DCU only with an entry credit for its bank, and a store only with both. DCU returns credits on two per-bank vectors, ccv\_dcu\_miu\_cred's ent\_ret and std\_ret (rate 1, CCV\_DCU\_BANKS bits each; landed under MA-25, TI-506). A request without its credit is held in MIU. A held load loses its L1 contract for a reason known at A2, beside a bank conflict, so the early no-hit covers it. A held store stays in the store buffer, where younger loads of its warp to its lines wait for it (nothing is forwarded), and blocks every younger store to its bank, including st.pred's drain and an atomic's exclusive request. Credits return within CCV\_DCU\_BANK\_AGE, so a held request's wait is bounded, and the oldest held store takes the next store-data credit.
- **SPM** takes the same group rule for its passes. Its contract is unchanged: SPM loads never wake dependants speculatively (A-46).

### Entries, credits and req\_ids (MA-5, MA-6)

MIU never refuses an address because it never accepts a memop it has no room for. Each credit it returns on `ccv_ooe_miu_memop` stands for a free entry in its memop queue. The address follows its memop at a fixed time, so it lands in an entry already held (OA-409 confirms that every memop OOE sends spends a credit). Credits stay per slot, `CCV_MEMOP_CREDITS` = 10 a slot over the 40 entries, a new per-channel param (TI rev 413; AR's ruling on MA-5, AR rev 345; no shared pool, no new credit class). OOE sends a memop on the first slot within its pipes that holds a credit, not always on the footprint's lowest pipe, so a 32-bit memop can use any slot's credits (40/18 = 2.2 a cycle) and a 16-bit one either slot of its pair. MIU's side: one physical 40-entry queue, not split by slot. Each entry records its arrival slot (2 bits) and returns its credit on that slot when it frees; a bulk discard returns its credit on take. Lookup slots come from the memop's pipes, never from its arrival slot. The address still arrives on the lead pipe's slot of ccv\_rcu\_miu\_addr, ctz(footprint), so MIU writes each entry's lead pipe at arrival and pairs the address by arrival cycle and lead pipe; co-issued footprints are disjoint (V-60), so lead pipes never collide (OA-412, confirmed by MA). A credit return is a 1-bit pulse a slot a cycle, and two entries of one arrival slot can free in the same cycle, so MIU keeps a 4-bit owed count per slot and returns one credit a cycle from it. OI measured the credit term in OOE's select at 0 NGD on its flop-to-flop paths (OI-138), so the shared-pool fallback is closed.

**Option B: a missed load frees its entry at its last line's send (DA rev 137; TI-650 (B), TI-652, TI-653; MA revs 292, 296).** A load that leaves the hit path copies the payload it needs into its record. Its MQ entry frees, and its memop credit returns on its arrival slot, once every one of its lines has been sent to DCU and each line still to answer is held in its record. A record does not hold the lanes or addresses of unsent lines, so the free waits for the last send. For a one-line miss that is its L1-contract cycle + 1. A hit, store, atomic, fence, walk or bulk discard frees at completion, as before. The records, not the credits, carry the latency to memory. CCV\_MEMOP\_CREDITS stays 10 a slot and the MQ stays 40, now covering a memop from arrival to its record. Measured on the MIU model at the 8 B/cycle point (MI-73, MI-75): the credits never bound (MQ peak 9-10 of 10 a slot), and two- and four-line memops reached 15.5-15.8 B/cycle, bound by DCU's 128 ids. Holding credits to completion gave 4.85 B/cycle there. TI's generated credit check keys a miss's return on its last line's send. Its negative control returns a credit one cycle before that.

- **One memop queue (MQ), 40 entries**, holding loads, stores, atomics' A1 and A3, fences and predicate transfers from arrival to completion. A store keeps its entry after completion until it drains, so committed stores throttle new memops through the same credit. An entry is about 90 bits of echoed memop state (`rob_tag`, `rs_idx`, `phys_dst`, `dst_pos`, `phys_pred`, warp, CTA slot, op), plus up to 4 line addresses and the lane-to-line map.
- **Payload slots.** Each entry has a 1,152-bit slot: a store's data and byte mask, or a multi-pass load's per-lane address state. A 40 × 1,152-bit array is about 46 Kbit, the largest structure in MIU, held in a register file (`ccv_common_rf_1r1w`, about 138 Kbit SRAM-equivalent). It is one instance of 5,760 B, or two of 2,880 B with entries steered by arrival if Phase 1 needs two writes a cycle. SRAM is out: two half-rate banks would be 2,880 B each, below TI-467's 4 KiB SRAM minimum. The window table's register file is 512 B, exactly at the register-file minimum (DA rev 123, MA-16, TI-467; MA-18).
- **Why 40.** An entry lives from the memop's arrival, about `CCV_LAT_RCU_ADDR` + 2 before H, to its completion at H+7 on a hit. With the credit's own crossing back, an entry's credit loop is about 14 cycles from OOE's issue under PF-47 (18 at base 5). Issue is bounded by footprints, 4 pipes a cycle. One memop a cycle at 32 bits needs 14 entries, 2 at 16 bits 28, and 4 at 8 bits 56 (18, 36 and 72 at base 5). So 40, 10 a slot, carries 16-bit full rate with 12 entries to spare for misses. It binds on sustained byte traffic above about 2.9 memops a cycle (2.2 at base 5; AR's MA-5 ask). The model counts the cycles OOE holds a ready memop for want of a credit.
- **`req_id` toward DCU: 8 bits, 160 ids** (MA-6, agreed; in params since MA-15). A lookup holds its id from launch (H+1) until its response is held (H+7): 6 cycles × 4 slots = 24 ids for hits at full rate, before any miss. At 4 bits, 16 ids would cap the hit rate at about 2.7 lookups a cycle. 64 ids gave room for 16 DCU misses with merged requests behind them. At Daniel's B for MA-31 (DA rev 136), DCU holds 128 misses, so MIU keeps 160 ids (a new count parameter, at most 2^8; MA-34): 128 for misses, the 24 a full hit rate holds, and 8 spare. The return state grows with them, 160 entries of about 200 bits (32 kbit).
- **Memops in flight: 80** (CCV\_MIU\_MEMOPS\_INFLIGHT, a new MIU parameter, at least CCV\_MIU\_PIPES; MA-31, Daniel's B, AR 419 (2); 80 since Daniel's ruling on PF-55, DA rev 137, MA-49, and kept at DA rev 139, which every run of that ruling used). A memop past A1 with lines still owed holds one of 80 in-flight records (its lanes' line map, the lines answered, its completion state, and the payload copied from its MQ entry) until its last line returns. At DA rev 139's point (the light OOE: ROB 36, RS\_MIU 32, PHYS 192, with RAU demotion under the occmo3 rule), the 4-warp stream reads about 4.1 B/cycle and w16 and w32 about 14.5 at latency 1,000; a multi-line memop holds several lines in one record. DA rev 137's PHYS 255 point is withdrawn, and with it the 72-against-80 pricing (MA rev 300), since DA rev 139 keeps 80. rob\_tag is 8 bits at ROB 36. Every MIU field that carries it is sized from CCV\_P\_W\_ROB\_TAG, so MIU takes it as derived: about +40 flops in the MQ's hold rows and +80 in the records. The pipes stay 4: a memop frees its pipe once its lookups have launched, and a record holds the rest. About 1,566 flops a record as specified, since it holds its 32 lanes' VA lines (41 bits) with leader and sent bits: about 125k at 80 (MI-79). MA revs 285 and 290 gave about 200, leaving the VA lines out; MA-53, ruled at MA rev 312 (MI-83): the VA lines and sent bits are held per MQ entry, 40, in flops (an RF was 53k flops smaller but put a 4-cycle request loop on each entry, gather +21%), the 80 records keep only their return state (leader, back, active, entry and control, about 240 flops each), and each req\_id's line rides in miu\_ids' row so a pass that fails after DCU answered is asked again from its id; about 85.8k flops in all. A load's MQ entry and credit free once its last pass is past A2, so an A1 or A2 failure still finds its row, each record behind its own enable. Bin: a memop held at A1 for want of a record.
- **`req_id` toward SPM: 5 bits, not 3.** SPM's round trip, about 2 × `CCV_LAT_HOP` + `CCV_LAT_SPM_BASE` + 1 = 7 cycles × 4 slots, is 28 ids at full rate; 3 bits gives 8.
- **Orphans** (TI-21) keep their entry and their ids until DCU answers. Their per-warp count is 32 counters of 8 bits.

### Ordering, the drain, translation and the miss path (MA-8, MA-10, MA-11, MA-12)

- **A held load blocks its own warp only.** TI-27 (d)'s rule stands: a load waits for every older overlapping store or atomic of its warp, at line granularity, with no forwarding. The check is a compare of the load's up to 4 lines against the MQ's undrained stores of the same warp. A store over more than 4 lines sets a wide bit, which holds every younger load of its warp until it drains: exact, coarse and rare. A held load holds only itself. A younger load of its warp that overlaps nothing goes ahead, keeps its contract and may complete first. One that overlaps the same line is held by the same store, so same-address order is kept. A fence not yet complete holds every younger memop of its warp, whatever its ordering bits say, until a measurement shows a narrower hold is worth it (MI-3, MA rev 123). Other warps never wait, which removes the stub's global head-of-line block.
- **The drain.** Committed stores drain in commit order per warp, on lookup slots no first pass uses that cycle. A drain that has waited `N_drain` = 16 cycles withholds one memop credit until it goes, so stores cannot starve under full-rate issue. st.pred's read-merge-write and atomics' A1-to-A3 hold use the same slots with exclusive ownership (DCU's write policy).
- **Translation.** Each lookup slot has its own L0 TLB of 6 entries (MA rev 206: rope's working set is 6 pages, and at 4 entries it costs 2.6%), fully associative, replaced round robin per slot, holding VPN, PPN, the PFN's fold and the permissions, looked up in A2 on the slot's leader page. The leader is fixed as the first lane of the slot's quarter. A slot whose first lane is inactive drops its first pass, and the memop finishes in passes (ropediv +2.1%, 0 on vadd, colwalk-p1k and cm32priv; MA rev 199). A leader page that misses its L0 drops the first pass (the no-hit path) and refills that L0 from a fully associative 32-entry TLB in A3, off the hit path. A miss at A2 gives a usable L0 entry 5 cycles later uncontended, and at most 9 cycles after the A2 compare. The 32-entry TLB has one port, granted round robin over the four slots and miu\_pass's queue (MI-55, MA rev 235), and the fold comes from the walker's fill. The faults that drop the first pass at A2 are the L0 miss, an inactive leader lane, F-ADDR on the ordinary leader, a bank's loser (a duplicate line included), the page split, drop\_line, F-ALIGN, the interleaved and window F-ADDR, and drop\_held; F-RO, F-SHARED and .const are found at A3 and reported in the completion (MA rev 203). The passes look up the 32-entry TLB too. The split, the 32-entry TLB's PPN select in A3 with the payload a cycle later, was rejected: it costs a cycle of CCV\_LAT\_L1\_HIT (MI-30, MA rev 198). A memop whose active lanes span two pages leaves the hit path and finishes in passes. With 64 KiB pages (MA-2), 32 entries reach 2 MiB. A miss goes to one page-table walker, shared with FET's ITLB (one walk at a time). Its reads are DCU lookups on a slot no first pass uses, never contract-timed, so the tables cache in L1 and stay coherent through the probe path (MA-8, agreed). An ITLB miss may wait behind a data-side walk. Q-60's invalidate (MA-10, agreed) is a CRU command, legal only while launch is closed (Q-59's idle rule), that clears every TLB entry and the walker's state; MIU acks once clear. No per-page invalidate and no ASID. The same command clears FET's ITLB and I-cache, FET's side. The channel waits on Q-50 (the host launch path, RAU and CRU's).
- **The miss path.** A lookup that misses parks in the MQ entry, never in a pipe. DCU's miss buffers (16, `CCV_P_W_REQ_DCU_MLC` = 4) merge requests to the same line, up to 4 a line. So DCU holds a request only when all 16 are in use or a line's merge list is full, which narrows TI-22's hold statement (MA-12). The refill sends its notice, MIU its hint 2 cycles before the completion, and the completion follows the response valid by `CCV_LAT_MIU_FILL` = 2.

### Events the model must cover (for MI's and DI's handoffs)

Each event is a coverage bin in the C++ model, reached by a gate kernel or by directed stimulus, with a negative control that must fail (DA 119). This is AR's floor in `docs/miu-arch.md` section 7, made specific to the architecture above. The existing stub controls carry over unchanged.

| Event | Bin counts | Negative control |
| --- | --- | --- |
| L1 hit on each pipe and each footprint (1, 2, 4) | hits at exactly H+7, per slot | `late-hit-data`, `early-hit` |
| One-pass multi-line (stride 2 and 4 words) | hits with 2 and 4 deduped lookups | a 1-lookup coalescer loses the contract |
| Lane outside its group's line | multi-pass loads | a model that hits anyway corrupts data |
| Bank conflict among a cycle's lookups | slot-order losers | both granted: two reads of one bank |
| Page-split access | 2-page passes | a single translation fails the oracle |
| TLB miss, walk, and a walk racing FET's | walks, shared-walker waits | a dropped ITLB refill hangs FET |
| L1 miss, refill notice, hint, completion | notices; hint-to-completion = 2 | `hint-wrong-tag`, `late-refill`, `notice-wrong-id` |
| Merged miss to a line in flight | secondary requests per line | `dcu-one-miss` |
| DCU holding a request | held cycles, all miss buffers in use | a hold with buffers free fails TI-22's check |
| Eviction writeback and probe with dirty data | writebacks, dirty probe acks | `drop-writeback`, `write-through` |
| Full MQ | cycles with no memop credit, per slot | a model that accepts past 40 refuses an address; a credit returned on a slot other than its entry's arrival slot fails the credit checker |
| Load behind an older overlapping store, same warp | held loads; cross-warp loads never held | `no-st-wait`; a global hold fails a cross-warp bin |
| Wide store (over 4 lines) holding its warp's loads | wide-bit holds | wide bit ignored: ordering failure |
| Drain starvation guard | withheld credits | guard off: a store never drains under full issue |
| Every execute fault (F-ALIGN, F-ADDR, F-SHARED, F-RO) | per cause, per lane priority | `no-ro`, `addr-wrap`, a fault on an inactive lane |
| Discard, replay and kill against an in-flight miss | orphans; ready reports | `drop-replay`, `replay-twice`, `early-ready`, `no-ready` |
| Atomic passes, st.pred drain, SPM passes | passes per op | `atom-one-pass`, `atom-descending`, `stpred-whole-word`, `spm-one-pass` |

**Statistics the models report** (AR's asks, AR rev 344), per kernel, beside the bins:

- L1-contracted loads that lost the contract, by reason: a lane off its group's line, a page split, a bank conflict, a tag miss (MA-4);
- cycles OOE held a ready memop for want of a memop credit, by width (MA-5, AR rev 345), and cycles a slot had credits owed past one a cycle;
- bank conflicts among lookups, and fill-lookup collisions counted apart (MA-7);
- walker occupancy, and ITLB misses waiting behind a data-side walk (MA-8);
- loads held by the wide bit, loads held behind an overlapping own-warp store (PF-42's signal), and drain-guard firings (MA-11).

## MA's Phase 2: microarchitecture and module partition

**Status: slice 1, the L1-hit path, MA's (2026-11-21, MI-15).** The miss and refill path, stores and the drain, atomics, SPM, the walker, faults, discard, replay and kill follow as further slices, each announced to MI by a notice. Slices 2 to 7 are below (MA, 2026-11-28): loads off the hit path, stores and the drain, atomics and st.pred, the scratchpad, the walker, and discard, kill and replay. Inside MIU the partition and its port budgets are MA's to decide. Two parts touch DCU's interface, and AR agreed both (AR 400, AR 401; MA rev 143); TI landed the fields (TI-513, 8ac4c441). MA-27 is the lookup drop bit. MA-28 is the hit's ECC check in MIU, option (c).

### Stages of an L1 hit at `CCV_LAT_L1_HIT` = 8 (way prediction on)

H is the cycle MIU's first registers hold both the memop and its address (A-61). Every MIU output launches from a flop, and both links are abutted (link\_n 0, bnd\_rx 0). Every MIU receiving end is no-flop at RTL, ooe\_miu\_memop included: MIU's own registers capture it at 0 NGD, enabled by MIU's flop of its valid (MI-18, MA rev 145). The address lands CCV\_LAT\_MIU\_PAIR\_LAG (3) cycles after the memop, the address path minus the memop path, required to be at least 1. miu\_pair loads the A1 memop fields from the MQ entry at H-1.

| Cycle | Stage | Work | Modules |
| --- | --- | --- | --- |
| H | A1 | Per lane, the AGU's 3-input sum with the window carry-save level; F-ALIGN. Each lookup slot's group leader, chosen by lane position, gets its own adder. The leader's set index and bank; the bank-credit gate (MA-27 (2)). Flops: the lane VAs, the leaders' lines and pages, and the req valid and `lead_set_index` (output copies `(* keep *)`) | miu\_cap, miu\_pair, miu\_agu8, miu\_lead, miu\_cred |
| H+1 | A2 | The req valid and lead launch. the L0 TLB of each lookup slot on its fixed leader's page (the quarter's first lane); the group and page check over every active lane; dedupe of the leaders and bank conflicts; F-ADDR, F-SHARED, F-RO; PA; drop (MA-27); req\_id from the preselected free ids. An L0 miss refills from the 32-entry TLB in A3, off the hit path. Flops: the req payload, the no-hit, and the MQ entry's lines and lane map | miu\_tlb, miu\_grp, miu\_a2, miu\_ids, miu\_mq |
| H+2 | link | The req payload launches; the no-hit launches on `ccv_miu_ooe_cmpl_hint` (`CCV_LAT_MIU_NOHIT_A2` = 2) | – |
| H+2 to H+6 | DCU | The lead held at H+2, the payload at H+3; the rsp valid launches at H+6 (the DCU tab's pipeline). A first-pass lookup's rsp valid at its contracted slot is its hit | – |
| H+7 | R1 | The rsp valid held (a no-flop end: capture enabled from MIU's own flops). The hit delay line names each slot's MQ entry. A memop's data is valid only if all F of its lookups are valid. The MQ entry's echo is read, with the per-lane line and word selects (7 bits a lane) and the byte offset. Flops: the data valid and `ccv_miu_rcu_data`'s lead fields (launch H+8), the selects, the completion state | miu\_hitq, miu\_rsp |
| H+8 | R2 | The data valid and leads launch. read\_data is held in the rsp capture. Per lane, a 128:1 word select (F lines of 32 words), the byte align and O-80's sized fill. The syndrome over each slot's line (MA-28 (c)). Flops: `load_data`, and the completion valid gated by the syndrome | miu\_rcap, miu\_ext, miu\_ecc, miu\_out |
| H+9 | out | `load_data` launches; the completion valid launches (`CCV_LAT_L1_ECC` = 1) | – |
| H+10 | out | The completion payload launches | – |

### Module partition (slice 1)

Modules live in rtl/miu/. Each size is a module parameter defaulting to `ccv_params_pkg`, and each module gets a reduced unit for loops and a full-size unit for its exit. No unit holds a whole slot's datapath: `ccv_rcu_miu_addr` is cut by lane octet. The flop counts are MA's estimates at full size; check-cg's figures replace them.

| Module | Instances | Stage | Contents | Flops each, about |
| --- | --- | --- | --- | --- |
| ccv\_miu | 1 | – | the top: `ccv_common_clk`, children and wires only; the generated stub's name and ports | 0 |
| miu\_cap | 4, one per address slot | H | `ccv_rcu_miu_addr`'s capture: active\_mask, base and index per lane (store\_data goes to slice 2's payload RF). Flops only, enabled from the pairing flop | 2,080 |
| miu\_pair | 1 | H−1 | pairs each arriving address with its MQ entry by arrival cycle and lead pipe; holds the 4 slots' A1 memop fields (form, scale, disp, W, chwidth, footprint, warp, entry) (disp copies drop to one per quarter, MA rev 203) | 754 |
| miu\_form | 1 | H−1 | the slot and local forms (MI-21, MI-22): the window table (8 CTA slots × 16 windows, a 32-bit word and a valid each), written from ccv\_rau\_miu\_cta's capture flops a cycle after they capture (clear the slot's 16 valids; local\_base + CCV\_LANE\_CONTEXTS, W >> k, W's k low bits), from miu\_rsp's window fill (a live memop's only); per address slot, its own 40:1 read of miu\_mq's issue\_mask by the paired entry, the issue mask's lowest lane d, and the 128:1 window read. Flops per slot at H: win, wv, fsel {slot, local, eligible}, wh, wl, rk {ctx, hi + 1, hi, lo8, bl}, dh, with win and fsel's slot bit as one (\* keep \*) copy per lane octet; per slot C for the local form; the H flops' enable is its own flop of miu\_pair's pen\_cm03h | 6,900 |
| miu\_agu8 | 16, slot s × lane octet u | A1 | 8 lanes: the ordinary 3-input sum with the window level and the slot form's base 2:1; the interleaved (O-83) and local (O-69) forms take no adder of their own (MI-25, MI-26, MA rev 195): an interleaved lane's field is the sum's low bits rearranged, and a local lane's address is miu\_form's per-slot C with 4l; F-ALIGN; flops 8 VAs (each the chosen form's field) and 8 align faults. On octets 0 and 2 (parameter LC = 1) also lc\_cm06h, a (\* keep \*) copy of the octet's first lane's VA\[47:7\] for miu\_grp's far lanes (MI-42, MA rev 211). Also, per lane, the window compare we (S\[47:16+k\] == W >> k, on the carry-save pair: A ^ B ^ K == {Z, c} with Z = A & B \| (A \| B) & \~K, so no carry chain beyond the low 16 + k bits) and ow (an ordinary .global access), flopped for miu\_a2's window and interleaved F-ADDR (MI-46, MA rev 217): 421 flops, 462 on octets 0 and 2, 24.8 NGD | 421 (462 on octets 0, 2) |
| miu\_lead | 1 | A1 | 16 leader adders (4 a slot) on operands muxed by lane position; routing to lookup slots by footprint; set index, bank, credit gate; the req valid and lead flops | 332 |
| miu\_cred | 1 | A1 | per-bank entry and store-data counters (MA-25), spent at the valid, returned from `ccv_dcu_miu_cred`; the per-bank gate flop (count after this cycle's spends ≥ `CCV_DCACHE_LOOKUPS`) | 120 |
| miu\_tlb | 1 | A2 | the L0 TLB of 6 entries per lookup slot (A2) and the 32-entry fully associative TLB behind it (A3, refills and passes; 1 port, round-robin grant, MA rev 203); each entry also keeps fold(PFN), CCV\_DCU\_WAYPRED\_BITS bits from the shared wayfold helper, written at the fill and read beside the ppn, which miu\_a2 sends as the req payload's pa\_fold at 0 NGD of fold logic (MA-30, AR 405, TI-518 landed; the line tag PA\[47:16\] is the PFN at CCV\_L\_PAGE\_SHIFT 16); the walker's fill port in slice 2; the L0s are 1,680 flops (24 × 70 bits; MI-40); the invalidate iv\_cm05h clears every entry, the last-write copy and the refill stages in one cycle (OA-484; tied 0 until Q-50); the L0 compare is in miu\_a2 | 4,259 |
| miu\_grp | 4, one per address slot | A2 | an inner helper declared in miu\_a2's file, timed as miu\_a2's logic (NGD-5; MA rev 209): each active lane's line against its group leader's line, and the page check. miu\_a2 takes every lane's sum (lv\_cm06h, 4 × 32 × 50) and active bit (am\_cm06h, 128) from miu\_agu8's flops; ge\_cm06h is gone | 0 |
| miu\_a2 | 1 | A2 | dedupe, bank conflict, faults, PA, drop (MA-27), req payload flops, no-hit flops, MQ writes | 355 |
| miu\_ids | 1 | A2, R2 (notice + 1 under CCV\_DCU\_NOTICE) | the 160 DCU req\_ids (MA-31): free list with 4 preselected ids flopped a cycle ahead; id table, a row of {entry, pass bit, tag}, 15 bits (MI-76), plus the pass's 32-bit lane mask and the req\_id's line VA\[47:7\], 88 bits, 14,741 flops (MI-80, MI-83, MI-85), read at R2 for a re-ask (MI-80, MA rev 308; a hitting pass takes its mask from miu\_rec's query port instead, qm at R1). The 160-way free pick splits into banks of 40 or fewer if it does not time in 25 NGD; MI times it | about 2,800 (2,769 at 160 x 15) |
| miu\_mq | 1 (sliced in slice 2) | all | the 40-entry memop queue: echo state, lines, lane map, lost flag; read by entry at R1 | 13,000 |
| miu\_hitq | 1 | H+2 to R1 | first-pass delay line: entry and slot a lookup slot a cycle | 150 |
| miu\_pass | 1 | H-1 (candidates); A3 (its TLB requests) | Every MQ-sourced lookup, picked and translated (MI-52, MA rev 224; MI-55, MA rev 235). Requesters, per MQ entry: three levels, rg (a drain whose N\_drain guard fired), rf (a window fill or a later pass) and rd (another drain), each from a flop. The entry's VA line and kind are held the cycle after the pick. pk/pe name the pick, and tx/te return a TLB miss. The walker comes in on wv/wpa/wf, skips the TLB, and is told wb while a candidate is staged. Order: the walker, then rg, then rf, then rd, oldest MQ entry first within a class, by an age matrix of NE(NE-1)/2 pair flops that miu\_mq's allocations write (same-cycle allocations ordered by slot). Translation: a 5th round-robin requester of miu\_tlb's one port, behind an NS-entry queue whose credits also reserve the candidate registers. Candidate k is offered to lookup slot k, taken when no first pass owns slot k and miu\_cred's A1 gate passes on its bank (miu\_lead's used: 2 credits if used, else 1). It loses bank and line to any first pass at A2, is dropped and refunded, and is requested again. Responses go by req\_id (miu\_ids). No fault check: every execute fault is decided on the memop's VAs at A2/A3, and a faulting memop puts nothing in the MQ. At most 4 picks per 5-cycle loop. Bins pass\_bank\_lost and pass\_slot\_busy; controls pass-wins-bank and pass-on-owned-slot, plus MI's young, order, owned, nogate and noroom. Kinds (MI-59, MA rev 254): one package, miu\_kind\_pkg, KIND\_W 3, read by every MIU module that carries a kind: 0 K\_LATER (a memop's later pass), 1 K\_FILL (a window fill), 2 K\_DRAIN (a store's drain), 3 K\_RMW (a st.pred drain's read-modify-write, both its read and its write; the phase is the store's held bit), 4 K\_ATOM1 (an atomic's A1), 5 K\_ATOM3 (an atomic's A3), 6 unused, 7 K\_WALK (the walker's read). A new kind takes code 6, and the slice that adds it says so. | 1,237 (NS 4, NE 40; 780 the age matrix) |
| miu\_rec | 1 | A2 on (requests at H-2) | Slice 2's records: CCV\_MIU\_MEMOPS\_INFLIGHT (80) loads off the hit path. Per lane, VA\[47:7\], sent, back and a leader. miu\_pass's load-pass requester. Passes are named by their leader lane, with {record, L} kept per req\_id in miu\_ids (MA rev 242). | 12,500 |
| miu\_late | 1 | R1 to out | Slice 2's completions: a record done when back equals the active mask, never before its last data, an inelig one at due + 1; the fill notice's promise (the hint at the notice + 2, reserving the steered address slot's rcu credit and the completion credit). miu\_rsp steers each pass response to a free address slot's R2 (MA rev 242). | 300 |
| miu\_pay | 1 | H (writes); pick and H (reads) | Slice 3's payload. Four data column RFs of 40 x 256 bits: column k holds pipe k's share, written at H from ccv\_rcu\_miu\_addr's no-flop end through a 3:1 mux by footprint, one write a column a cycle (V-60). A line RF of 40 x 232 bits: 4 lines' VA\[47:7\] with valid bits, and a 2-bit line index per lane, written by miu\_rec's finder. The line RF is read at miu\_pass's pick, the data RFs at the armed store's entry at H (MA rev 244). | 0 (6,280 B in 5 RFs) |
| miu\_stq | 1 | A2 (checks); pick (requests) | Slice 3's store state per MQ entry: store, committed, wide, 4 line signatures of VA\[18:7\] each with pending and launched bits, and the picked lines. The retire match (4 ports x 40 rob\_tag compares). Drain-ready by warp and age, the line check, and rd/rg to miu\_pass. The guard counter and the withheld credit. The load check at A2 (drop\_held: 640 12-bit compares). The arming of one store candidate (MA rev 244). | 2,600 |
| miu\_scat | 1 | H+1 | Slice 3's write data: from the data RFs' rdata, miu\_mq's lane map (a second 40:1 read) and the candidate's lane mask, each line byte takes the highest matching lane's byte, and the byte mask. Its flops drive every lookup slot's write\_data and byte\_mask (MA rev 244). | 1,152 |
| miu\_rsp | 1 | R1 | data valid, lead fields of `ccv_miu_rcu_data`, per-lane selects, completion state | 1,400 |
| miu\_rcap | 4, one per rsp slot | R2 | `ccv_dcu_miu_rsp`'s payload capture (read\_data, hit, req\_id, and MA-28's check bits) | 1,170 |
| miu\_ext | 16, data slot s × lane octet u | R2 | 8 lanes: word select over F lines, byte align, sized fill; flops 8 lanes of `load_data` | 260 |
| miu\_ecc | 4, one per rsp slot | R2 | (137,128) syndrome over the slot's line, 8 code words (MA-29), non-zero flag out (MA-28 (c), pending) | 0 |
| miu\_out | 1 | R2 | the completion valid (gated by the syndrome) and the completion payload flops | 500 |

### Slice 2: loads off the hit path (MA, 2026-11-28)

**Status:** issued with MA rev 242's notice to MI. MI-52 and MI-55 already cover miu\_pass. The rest of this section is this slice's. Stores and the drain, atomics, SPM, the walker, discard, replay and kill come later, and this slice leaves each a hook, named below. The reference is the MIU model (sim/miu/miu\_block.cpp: Job, advance, complete, notice).

**What leaves the hit path.** A load whose first pass does not stand: an A2 drop of any cause (the Translation bullet's list), a bank loser, the A1 hold, no req\_id, or a memop held at A2 (a TLB miss, a window miss). It takes a record when it leaves the hit path. With no record free it waits at A1, as the model's in-flight cap does (CCV\_MIU\_MEMOPS\_INFLIGHT, 80), and loses its contract.

**A first pass that stands, then misses (MI-61, MA rev 264).** It goes per pass, with no new lookup. The first pass owns its contract cycle, so its hit lines go there as one partial data message (active\_mask = their lanes; RA-28 (a) holds, since it is the hit's own cycle), and back is set on them. Its missed lines are passes already out, named by their slot's leader L, and miu\_ids keeps {record, L} for them. Each answer goes at its R1 plus the hit path's R1-to-launch delay, as any late pass does, and miu\_late completes the record when back equals the active mask. The record is taken at R1 of the contract cycle, when a line is found absent. A 1-line memop takes no record and completes as today: one message at its fill, its whole active mask, from miu\_ids' {entry}. With no record free, the memop falls back to MI-60 (2): its answers are dropped, it waits for a record and passes again. Bins miss\_1line, miss\_record and miss\_norecord; control miss-partial-late (a hit line's lanes sent after the contract cycle).

**Records (miu\_rec, 1 instance, CCV\_MIU\_MEMOPS\_INFLIGHT records).** Since MA-53 and MI-85 (MA revs 312 and 314), a memop's send state (its 32 lanes' VA lines, its sent bits, its request stages and rf) is held per MQ entry, 40, in flops, and lives as long as the entry: a load's entry frees once its last pass is past A2 (MA-54). Failures at A1 or A2 (TLB miss, A2 drop, bank loss) reach miu\_rec's failure ports (8) and clear sent there. Failures after DCU answered (no ccv\_miu\_rcu\_data credit, an RA-28 (a) yield) never reach miu\_rec: they keep their req\_id and are asked again from the miu\_ids row read at R2 ({line, lanes, tag, pass}, 88 bits a row) through miu\_pass's re-ask class ri, picked above rf; its pass carries the held id and takes none at A2. The re-ask store cannot overflow by construction (sized to the ids, or a pending bit per id), with assertions that no re-ask is lost and that ri makes progress within RA-28 (a)'s bound. The record proper below keeps only what a response needs once the entry may be gone. Allocation (MI-99 (A), MA rev 338): the records are 4 quarters of CCV\_MIU\_MEMOPS\_INFLIGHT / 4 (a require: divisible by 4). Each quarter keeps its next target in a flop, the lowest free record of the quarter other than the one already preselected, with a valid bit. The k-th spending slot in a cycle takes the k-th valid preselection, and miu\_rec\_full holds a spender that finds none. The chosen targets leave miu\_rec at cm01 straight from their flops (tgb\_q), and miu\_snd captures them at cm02 under its own enable, so the target reaches the spend in the same cycle as before and miu\_rec keeps no copy (MI-117, MA rev 381). The budgets: ar\_cm01h's output equals tgb\_q's deepest measured path at 8 or 80 records, capped at 20 NGD, and miu\_snd's input takes the rest of the 25. Past the cap, the choice comes to MA. So the target pick's depth no longer grows with the record count: it is a priority pick over NR/4 records into a flop, plus a 4-way rank. Costs: a freed record becomes a target 1 or 2 cycles after its free, and a cycle's spenders are capped at the number of quarters holding a free record. At most 4 slots spend a cycle anyway, one per pipe. Bin rec\_presel\_short counts a spender held while the free count would have covered it. The free count is summed in two flopped steps (MI-105, MA rev 361). Each quarter's frees are popcounted into a flop, and the four are added into the total a cycle later, so the count adds 4 operands. A free therefore reaches the count 2 cycles after miu\_late frees it. The lag only undercounts free records, so no spender can overspend. A check that every record is free (idle, and the kill ack) reads the count after the lag. Assertions: a preselected record is free and is targeted by at most one slot; the total reserved never exceeds the record count. Each record holds:

- its MQ entry;
- per lane: VA\[47:7\] (41 bits), sent, back, and a 5-bit leader;
- inelig, the due stamp, and the promise.

So a record is 32 × 48 + about 30 bits, and 8 records are about 12,500 flops. A register file is not legal at that shape: 8 × 1,536 bits splits into instances under 512 B (MACRO-1). The lane VAs come from miu\_agu8's A2 flops (lv), with miu\_mq's lane map supplying bits \[6:0\]. A slot-form memop whose window is invalid stores its lanes' sums without the window, and adds the window when the fill returns, 8 lanes a cycle through one octet's adder. That is the window fill's hook.

**A pass is named by its leader lane.**

- **Requesting.** The requester is miu\_rec. For each record with an unsent lane, it raises rf on the record's MQ entry with the lowest unsent lane's line, kind load-pass (miu\_pass's codes).
- **On the pick (pk/pe).** Every unsent lane whose VA line equals the leader's takes leader := L and sent. That is 32 compares of 41 bits, in one record, at most one pick a cycle. A record raises one request a cycle (MI-64, MA rev 270; 1 per 3, MI-61, cost +2.68% on S1, all gather, and is withdrawn). The search is two pipelined stages: the lowest lane not sent and not already found, by a priority tree into a binary lane (5 bits) and hash (4 bits) flop, then its line by a decode and an AND-OR (as built, MI-67, MA rev 273: NGD 24.3; budgets miu\_pass rm arrival 0.0, miu\_rec rq arrival 2.0) (one stage was 26.9 NGD). Stage 1 excludes found lanes, not their whole line, so a lane on a line already requested can be requested again; the pick drops a request whose leader lane is already sent, with no lookup, credit or id (bin rec\_dup\_drop). Decided (MI-65, MA rev 271): S1 1,678 cycles with duplicates against 1,679 without, cm32priv and cm128priv equal, rec\_dup\_drop 1 in all of S1 (unal). Back-to-back picks (MI-66, MA rev 272): miu\_pass masks the entry picked last cycle only when miu\_rec's rm level is low (mf = rf & \~(pk\_q & \~rm)), rm raised from flops while a further request stands behind the one up; without it a record gets one pass every second cycle (+0.83% on S1). The duplicate is marked when the request loads (dp, from flops) and dropped at the pick, but only against an earlier pick that stands: dp clears if that pick yields to a hit or replays (bins rec\_b2b\_pick, rec\_dp\_cleared; control dup-after-yield).
- **At the grant.** miu\_ids keeps {record, L} for the req\_id: 8 bits × 160 ids.
- **Failure.** A failed pass clears sent on the lanes whose leader is L, and they are picked again. A failed pass is a TLB miss (tx), an A2 drop, a lost bank or line at A2, or the no-credit case below.
- **Response.** A response marks back on those lanes.

There is no limit on a record's passes in flight, and no line list. A memop's lines are found in lane order, the model's first-touch order.

**Data per line, through a free address slot's R2.** A pass's response is captured by miu\_rcap like a hit's. miu\_rsp names the pass's {record, L} by one of three routes (MI-76, MA rev 298). (a) A pass that hits lands at its lookup's contract slot: miu\_hitq carries {pass, tag} per lookup slot beside {entry, address slot} (about 216 flops), so R1 names it with no id read, as it names a hit's entry. (b) With CCV\_DCU\_NOTICE = 1, a noticed refill's req\_id is read on its fill notice: miu\_ids's notice read port fills flops at notice + 1, and miu\_rsp carries them to the refill's R1 (about 180 flops), meeting CCV\_LAT\_MIU\_FILL. Build (b) only under CCV\_DCU\_NOTICE = 1 (off by default). (c) Every response with no notice, which by default is every refill, a mispredict's re-read and a UE's second answer, reads its id at R2 from miu\_rcap's capture, and its data leaves at R3. That is one cycle later than a hit's path, which no promise covers: no hint was sent, and OOE wakes on the completion itself. The record's MQ entry gives the lane map. Then:

- **Steering.** miu\_rsp steers the pass to its memop's lead-pipe slot a, under RA-28 (a) below: its miu\_ext lanes select from the pass's lookup slot for the lanes whose leader is L.
- **Sending.** miu\_out sends ccv\_miu\_rcu\_data on slot a, with active\_mask set to those lanes and phys\_dst, dst\_pos and dst\_width from the MQ entry.
- **RA-28 (a): a pass yields to hits (AR 433, RI-73; MA rev 248).** RCU writes one load write per section bank a cycle, so a pass's data message may go only in a cycle with no other GPR write on its memop's sections (its footprint). It goes on its lead pipe's slot. Co-issued hits have disjoint footprints, so hits never collide with one another. A pass is kept out of a hit's way at A1: miu\_pass may give a load-pass candidate its slot only in a cycle whose first passes have no footprint overlapping the pass memop's. A pass that hits in time then reaches R2 at the same offset as those first passes, so its data cycle is clear by construction. A late answer (a miss, a mispredict's re-read, an ECC second answer) arrives in any cycle. If a hit's data, or another pass's already chosen, covers its sections in that cycle, it is dropped as in the no-credit case: its lanes clear sent and it is requested again, and it will hit. Among passes in one cycle, the lowest req\_id wins. Bin pass\_ra28\_yield; control pass-over-hit (a pass written beside a hit on its sections), which RCU's RA-28 check must catch.
- **Cost.** No gather buffer and no new extractor.
- **No credit.** If slot a has no ccv\_miu\_rcu\_data credit, the response is dropped: its lanes clear sent, the id is released, and the line is requested again. It will hit, since the line is in L1 now.
- **Cross-block.** Several partial-mask writes for one memop change ccv\_miu\_rcu\_data's "active\_mask echoing rcu\_miu\_addr's". That is MA-36 (1), agreed by AR 433 under two conditions: RA-28 (a) above, and no data message of a memop after its completion, whatever its status (miu\_late's rule below). TI applied the field doc (TI-618).

**ECC on a pass (DI-75, MA rev 243).** DCU answers a correctable error once, with the line as read and its check bits, and MIU corrects it from its own capture in R2, as on the hit path. A pass does the same. The corrected data message is the one that sends the pass's lanes, and back is set with it. An uncorrectable error gets a second answer on the same req\_id, DCU's refetch fill (the model's ue\_first\_). On the first answer miu\_ecc's UE flag sends nothing for the pass, and its lanes stay sent, waiting for the second answer.

**Completion (miu\_late, 1 instance).** A record completes when back equals the memop's active mask. Its completion goes on ccv\_miu\_ooe\_cmpl, the cycle after its last data message at the earliest, and its data never goes after its completion. It carries mlc\_miss ORed over its responses and hit = 0. An inelig record waits until its due stamp + 1 (the model's held\_). The record and its MQ entry free with the completion.

**The promise.** On ccv\_dcu\_miu\_fill\_ntc for a pass whose record has every lane sent and only that leader's lanes owed, miu\_late sends the hint on ccv\_miu\_ooe\_cmpl\_hint at the notice + 2. It reserves the address slot miu\_rsp will steer: the notice comes 4 cycles ahead, and miu\_hitq's delay line already shows whether a hit covers the memop's sections then (RA-28 (a)). A promise is made only if none does, and it keeps other passes off those sections in that cycle. It also reserves that slot's ccv\_miu\_rcu\_data credit and the completion's ccv\_miu\_ooe\_cmpl credit. Without a spare credit, there is no hint; the notice is optional. A no-hit hint yields to a refill hint on the same slot and cycle, as in the model.

**Hooks for later slices.**

- **Kill and discard.** They mark records moot or orphaned through the id table's record field.
- **Stores.** They use miu\_pass's rg and rd classes, with their own requester.
- **The walker.** It uses wv, which skips miu\_rec.
- **Window fills.** They use miu\_pass's rf class with the window-fill kind. The fill's response writes miu\_form's table, as slice 1 says, and then adds the window to a waiting record.

**Bins:**

- miu\_rec\_full (a load waiting at A1 for a record);
- pass\_rcu\_nocredit;
- pass\_ecc\_retry;
- late\_promised;
- late\_promise\_refused;
- the passes a record takes (a histogram, 1 to 32).

**Controls:**

- **share-skip:** a pass that marks only the leader lane; it must be caught as extra passes against the model's line count;
- **steer-busy:** steering onto a hit's address slot;
- **promise-early:** a completion one cycle before the promise;
- **data-after:** a completion before its last data.

**Budgets:** MI proposes them from measurement, MA sets them.

### Slice 3: stores and the drain (MA, 2026-11-28)

**Status:** issued with MA rev 244's notice to MI. Covers global stores from execute to their last DCU answer: the payload, the line finder, the store's completion, commit and discard on ccv\_ooe\_miu\_retire, the drain and its guard, the ordering checks, and the write data. Slice 4 brings st.pred's read-merge-write and the atomics' exclusive hold (with atomics), SPM stores (with SPM), and the bulk discard and kill. Each has a hook below. The reference is the MIU model (sim/miu/miu\_block.cpp: stores\_, committed\_, start's drain, olderStore, inFlight). Where this slice differs from the model, the last part says so, and MI brings the model to it.

**The payload (miu\_pay, 1 instance).**

- **Data.** Four column register files, `ccv_common_rf_1r1w` of 40 × 256 bits (1,280 B each). Column k holds pipe k's share of a store's data: byte k of every lane for a 32-bit footprint, byte (k mod 2) of every lane for a 16-bit one, and byte 0 for an 8-bit one. Co-issued footprints are disjoint (V-60), so a column takes at most one write a cycle, and no second write port is needed (MA-5's two-instance fallback is not needed). The write is at H, the cycle the address and store\_data land. The entry and the footprint come from miu\_pair's flops at H−1, and wdata from ccv\_rcu\_miu\_addr's no-flop end through a 3:1 mux by footprint. miu\_cap still captures no store\_data.
- **Lines.** A fifth register file of 40 × 232 bits (1,160 B) holds the store's up to 4 lines, each VA\[47:7\] with a valid bit (168 bits), and each lane's 2-bit line index (64 bits). The line finder writes it once per store.
- **No byte mask is kept.** The drain makes it from the active mask, the transfer size and the lane map's bits \[1:0\].
- **Size.** 6,280 B in 5 instances, against MA-5's 5,760 B. Every instance is within 512 B to 8 KiB, with W ≤ 256 and D ≤ 1,024.

**At execute: the line finder (in miu\_rec).** A store launches nothing at A1: it has no contract and no first pass. It is not translated at execute either, since no execute fault needs the PA (MI-55); miu\_pass translates its lines when they drain. At A2 the store takes a record, as a load leaving the hit path does, and its lanes' VAs go in. miu\_rec then runs the finder on its own compare network, in cycles with no pass pick (a pick wins). Each step:

1. takes the lowest unassigned lane as the leader;
2. gives line index i (0 to 3) to every unassigned lane whose line equals the leader's;
3. stages line i's VA.

After at most 4 steps every active lane has an index. The line register file is written, the record frees and the store completes. A store with a fifth line is wide. It keeps its record until it is gone, and its lines are found again when it drains, by leader lane, as a load's passes are (slice 2). A store with no active lane finds nothing and completes.

- **Records for stores.** A store takes a record only while at least 2 are free, and only in its warp's issue order: a store waiting for a record holds its warp's younger stores. So wide stores hold at most CCV\_MIU\_MEMOPS\_INFLIGHT − 1 records, and one always cycles for loads and finders. A wide store waits only on its own warp's older memops, and those never wait on a wide store's record, so there is no deadlock. A store waiting for a record waits at A2 with no completion.
- **The completion.** It goes through miu\_late, the cycle after the finder's last step at the earliest. It carries the A3 faults (F-RO, F-SHARED, .const), hit 0 and no data. A store with a faulting lane puts nothing committable in the MQ, so its entry frees with the completion (F-RO's no-effect rule).

**Commit and discard (miu\_stq).** ccv\_ooe\_miu\_retire (rate 4) names a store by rob\_tag. miu\_stq compares each port's tag with every uncommitted store's rob\_tag in miu\_mq's echo: 40 × 4 compares of CCV\_P\_W\_ROB\_TAG bits. A commit sets committed, and a committed store never matches again (TI-24). A discard frees the entry and its credit. Assertion: every retire matches exactly one uncommitted store.

**The drain.**

- **Order.** A committed store is drain-ready when no older committed store of its warp still has a line not yet picked. That is miu\_pass's age-matrix row ANDed with a warp compare, over 40 entries. So a warp's stores go in commit order, and no other warp waits for them. A drain-ready store raises rd for its lowest unpicked line, or rg once the guard has fired.
- **The line check.** A line is raised only if no older entry holds the same line pending (not yet answered), and no entry of any warp holds it launched and unanswered (the model's kAnyWrite). Both checks use the signatures below.
- **The pick.** miu\_pass picks oldest first within a class. The pick reads the line register file by entry, so the line's VA is held the cycle after the pick, as miu\_pass's candidates need. The candidate carries the store's entry, the line index, and a lane mask. The mask is the lanes with that line index, or for a wide store the lanes with that leader, from miu\_rec.
- **Arming.** One store candidate is armed at a time: the oldest staged one, chosen from flops at H−1. At H the four data register files are read at its entry, and so is miu\_mq's lane map, through a second 40:1 read. Only the armed candidate may be taken at H. It needs no first pass on its slot and both of its bank's credits from miu\_cred. If it is not taken, the read repeats the next cycle. So stores reach DCU at one line a cycle at most, in pick order. A store held for want of a credit holds every younger store, which is the Phase 1 rule.
- **The write data (miu\_scat, H+1).** miu\_scat turns lane order into line order. For each byte of the line, the highest lane in the candidate's lane mask whose access covers that byte (lane map \[6:0\] and the transfer size) supplies the byte, and the byte mask is set where a lane matched. So the highest lane wins a byte that several lanes share, as in ccv-sim. Its flops are write\_data and byte\_mask, 1,152 bits. They drive every lookup slot's write\_data and byte\_mask, since only the armed slot's request is a store. The request's payload launches at H+2, as a pass's does.
- **The answer.** miu\_ids keeps {entry, line index} for a narrow store, or {record, L} for a wide one, per req\_id. DCU's answer clears the line's pending signature, and for a wide store sets back on the leader's lanes. When every line is answered the store is gone: its entry frees, and its credit returns or is withheld (below). A pass that fails (a TLB miss, an A2 drop, a lost bank) unpicks its line, which is raised again.
- **A wide store drains alone.** No other store's line launches while a wide store has a line in flight, and a wide store raises nothing while another store's line is in flight. Wide stores are rare, and the rule keeps the signatures exact without a 32-line table.

**The guard (N\_drain = 16).** One counter runs on the oldest committed store not yet gone. Once it has waited 16 cycles without a pick, its requests move to rg. miu\_mq then withholds the next memop credit it would return, and returns it once that store's last line is picked. So stores cannot starve under full-rate issue. The model counts each warp's head separately. One counter is enough for progress, since the oldest store always drains.

**Ordering: signatures (miu\_stq).** Per MQ entry: 4 line signatures of 12 bits (VA\[18:7\]), each with a pending bit (set by the finder, cleared at its answer) and a launched bit (set at the take, cleared at the answer); plus a wide bit. That is 40 × (4 × 14 + 1), about 2,300 flops.

- **A load at A2.** Each of its lookups' lines (the leaders' lines on the hit path, or a pass's line) is compared with every pending signature of an older store of its warp. A wide older store of its warp matches every line. A match is drop\_held: a first pass drops (MA-27), and a pass is refunded and raised again. That is 640 compares of 12 bits beside miu\_a2's other drops, from flops at A1 (the leaders' lines and the entry's age row).
- **Safe as a hash.** A match on a different line only holds a load or a drain longer, and never lets one through. Bin st\_sig\_alias, in the model (the full lines differ), sizes the 12 bits.
- **kOwnWrite.** A load also waits while a write of its warp to one of its lines is in flight. Launched implies pending, so the same compare covers it.

**Hooks for slice 4.**

- **st.pred.** Its drain is a read-merge-write under the exclusive hold, a store candidate of kind rmw.
- **Atomics.** The exclusive request is a store-class candidate, under the same arming and credit rules.
- **SPM stores.** They take no DCU line; their passes go to SPM.
- **Bulk discard and kill.** The discard frees the uncommitted stores in its range, using the same tag logic. A kill lets committed stores drain and frees the rest.
- **The TLB invalidate (MA-10).** It waits until every committed store is gone, because the drain translates.

**Where the model differs.** MI brings the model to this slice:

1. A narrow store's drain holds no record; the model's recFull counts drains. A store holds a record from A2 through its finder, and a wide one until it is gone. It takes one only with 2 free, in warp order.
2. At most one store line a cycle reaches DCU, in pick order. The model launches a store's lines together.
3. A wide store drains alone.
4. The guard is one counter, on the oldest committed store.
5. The 12-bit signature, with its alias bin.

MI reports cm128priv, cm32priv and vadd before and after each, under the model's knobs. MA revisits any change that costs over 0.2%.

**Bins:**

- st\_rec\_wait;
- st\_wide (stores past 4 lines);
- st\_finder\_steps (a histogram, 1 to 4);
- drain\_armed\_wait (armed but not taken, by slot busy or by credit);
- drain\_line\_wait (the line check held a raise);
- drain\_wide\_alone;
- the model's drain\_guard, drain\_guard\_withheld, st\_ld\_wait and st\_wide\_hold.

**Controls:**

- **scat-low-lane:** the lowest lane wins a shared byte. The oracle must catch it on a kernel with same-address lanes;
- **sig-skip-older:** a drain raises its line past an older pending store to the same line. It must be caught as a write-order failure;
- **wide-as-narrow:** the finder drops a fifth line. It must be caught as a missing write;
- **retire-any:** a retire matched against a committed store. The retire assertion must fire;
- the model's no-st-wait, drop-store and guard-off stay.

**MA-38 (closed, MI-58): stores are not posted.** A store that misses keeps its MQ entry, its record and its memop credit until DCU answers, as the model does. Freeing them at DCU's acceptance would keep a small table of line signatures and req\_ids until the answer. MI measured it at CCV\_TB\_LATENCY 1,000: -0.32% cycles on cm128priv, -0.003% on cm32priv, nothing on vadd, the table's peak 8. The freed records mostly refill with loads that then wait. That gain does not pay for the table and for a correctness argument resting on DCU's same-line order. Revisit only if a store-heavy workload at long latency shows over 1%. The same run priced memop records at 4 against 8: 4 costs +0.34% on cm128priv and +0.29% on S1, over the 0.1% bar, so the records stay 8 (MA-37 (c); 80 since DA rev 137).

**Budgets:** MI proposes them from measurement, and MA sets them.

### Slice 4: atomics and st.pred's read-merge-write (MA, 2026-11-28)

**Status:** issued with MA rev 245's notice to MI. Covers global atomics (A1 and A3, mem\_op 2 and 3) and st.pred's drain. .shared atomics and stores come with slice 5 (SPM), the walker with slice 6, and discard, kill and replay with slice 7. The reference is the MIU model (sim/miu/miu\_block.cpp: Atom, atomRead, atomWrite, atomDone, merge, held).

**A1, the read pass.** A1 issues only at its warp's ROB head (V-17), so at most one atomic per warp is in flight. It matches a record by rob\_tag, or takes one on its first pass (it may take a record whenever one is free, since it waits on nothing behind it). The record holds the lanes' VAs and, across passes, `left` (the lanes not yet done). A re-issued A1 forms its addresses again (Mechanisms, the atomics' address) and finds its record by rob\_tag (8 compares of CCV\_P\_W\_ROB\_TAG bits). The pass is formed by miu\_rec's finder, run over lines:

1. Take the lowest lane of `left` as the leader, and the lanes of `left` on its line.
2. Within that line, keep the lowest lane at each word. This is a 32 × 32 compare of the lane map's word bits \[6:2\], masked to the line: about 500 five-bit compares.
3. Stop after 4 lines.

So a pass covers at most 4 lines, and each address still takes its lowest lane left, as the ISA and AR-21 require. Every lane of one address is on one line, so the order is exact. Lanes on a fifth line wait for a later pass, which OOE runs because the completion carries more. The model takes every line in one pass; that is difference 1 below.

- **The read.** Each line is a store-class candidate of kind atomic-read, with exclusive\_req set, under slice 3's arming rule (it needs no write data, so it reads no data RF). The data comes back per line through a free address slot's R2, as slice 2's passes do: old values, at active\_mask the pass's lanes on that line. A1 completes through miu\_late when every line is back.
- **The hold.** The pass's lines are held from the read's take until the write's last answer. The record's 4 line signatures (slice 3's 12-bit VA\[18:7\]) go in a hold table: 8 records × 4. At A2, every lookup of every warp is compared with every held signature except its own record's: 4 slots × 32. A match drops the lookup or holds the pass (drop\_held), and slice 3's drain line check counts a held line as launched. That is the model's held(). It is safe as a hash, as in slice 3.
- **Older stores.** A1 waits on older committed stores of its warp to its lines, by slice 3's signature check. Its lines are not raised while one is pending.

**A3, the write pass.** A3 arrives with the new values in store\_data, which miu\_pay writes at H like a store's. Its MQ entry finds the record by rob\_tag. Each held line becomes a candidate of kind atomic-write. That class is above rg in miu\_pass, below only the walker, because the write must never wait behind what waits on its hold. It is armed ahead of any drain. miu\_scat builds the line from A3's data columns, with the lane mask of the pass's lanes on that line. On the last answer, the hold clears, `left` loses the pass, and A3 completes with more = (left ≠ 0) and the warp not killed. If more is 0, the record frees.

**st.pred's drain (O-63, IS-18).** A committed st.pred drains as a read-merge-write of its word. Its one line is a candidate of kind rmw-read, with exclusive\_req set, held like an atomic's line. The hold goes in the store's own signature, marked held (one bit an entry), and the hold check reads it. miu\_ext extracts lane 0's word from the response, as for ld.pred, but into miu\_scat's 32-bit merge flop instead of to RCU. The merge is new = (old & \~m) | (d & m), with m the issue mask from miu\_mq and d lane 0's 32 bits from the data columns. The line is then raised again as kind rmw-write, with byte\_mask on that word. The answer clears the hold, and the store is gone. If m is empty, nothing is read or written.

**ECC.** A1's and rmw-read's data follow slice 2's rule: a CE is corrected in R2, and a UE waits for the second answer, with the hold kept. A UE on a core-fatal path leaves the hold to MI-8's quiescence exemption.

**Where the model differs.** MI brings the model to this slice:

1. An atomic pass takes at most 4 lines.
2. Holds are compared by 12-bit signature.
3. A1's data returns per line, with a partial active\_mask (MA-36 (1)).

MI reports atomf, the gate's atomic kernels and cm128priv before and after.

**Bins:** atomic\_pass\_lines (a histogram, 1 to 4), atomic\_line\_cap (a pass that left lanes for the 4-line cap), hold\_drop (a lookup dropped on a hold, by own warp or other), rmw\_merge; plus the model's atomic, atomic\_repass, atomic\_write, atomic\_hold\_wait and pred\_merge.

**Controls:**

- **hold-skip:** a lookup of another warp passes a held line. A stress kernel's counter must come out wrong;
- **write-behind:** the atomic write placed in rg. It must deadlock and be caught by the timeout;
- **cap-reorder:** the 4-line cap taking the highest lanes first. atomf's rounding must catch it;
- the model's atom-one-pass, atom-descending, atom-no-more and stpred-whole-word stay.

**MA-40 (decided: OA 521, AR 436): A3 is credit-free. AR's conditions: A1's entry and its credit are held until A3 completes, then one credit goes back to A1's slot; a kill or discard between A1 and A3 returns it exactly once; conservation is asserted at both ends (MIU: credits returned equal entries freed, per slot; OOE: its own count). OOE grants A3 without a credit on any slot of its footprint and does not decrement. MIU finds A1's entry by rob\_tag. The problem it solves:** A held line makes every other lookup to it wait in the MQ, and so does a held load of any warp. Warps spinning on a lock line can fill all 40 entries while an atomic holds the line, and then A3 finds no memop credit and the hold never clears. The model has the same exposure. So A3 issues credit-free. MIU keeps A1's MQ entry from its arrival to A3's completion, without returning its credit, and A3 lands in that entry. One MQ entry per atomic in flight is already MIU's to hold, and A1 issues only at the ROB head, so at most one per warp. TI records the exception in ccv\_ooe\_miu\_memop's credit doc (TI asked at MA rev 248). Bin a3\_credit\_free; controls: A3 decrementing a credit (OOE's count drifts, caught by the conservation assertion), and a discard of A1's warp returning A1's credit twice.

**Budgets:** MI proposes them from measurement, and MA sets them.

### Slice 5: the scratchpad (MA, 2026-11-28)

**Status:** issued with MA rev 246's notice to MI. Covers .shared loads, stores, atomics and predicate transfers on ccv\_miu\_spm\_req and ccv\_spm\_miu\_rsp. The reference is the MIU model (formPasses; the SPM half of start() and of the response loop).

**An SPM address.** The 32-bit wrapped sum is an offset into the CTA's region, which RAU sends on ccv\_rau\_miu\_cta. MIU checks it byte for byte against that region before anything else: F-SHARED if any byte of the access lies past spm\_limit - spm\_base. The region's size is limit - base + 1, signed, so spm\_limit < spm\_base is an empty region in which every access faults; RAU encodes one as base 128, limit 0 (MA rev 328 (6), WA-13, MA-56). MIU enforces whatever limit RAU sends, granule-rounded or not. Only after the check does MIU add spm\_base. The sum is the SPM address, which CCV\_SPM\_BYTES (128 KiB) bounds to 17 bits. Bank = \[6:2\] (CCV\_SPM\_BANKS 32), and the word in the bank = \[16:7\] (10 bits). A record's lane VA\[47:7\] and miu\_mq's lane map \[6:0\] hold both. A .shared memop takes no lookup slot, no TLB and no DCU credit. It never wakes dependants speculatively (A-46), so it has no first pass. Every .shared memop takes a record at A2, as a load leaving the hit path does.

**The pass finder (miu\_rec, SPM mode).** A pass serves one word in each bank, and lanes that name one word share it. Lane l joins the pass unless a lower remaining lane names a different word in its bank. That is a pairwise compare over the record's remaining lanes: 496 pairs of 15 bits (bank, then word). The pass's lanes get leader := its lowest lane L, as in slice 2. One pass is formed a cycle, which matches SPM's resolver (one pass a cycle). For each bank, bank\_addr is the word of the pass's lanes in that bank, an AND-OR of 32 lanes by bank, 10 bits a bank (320 bits). These are the model's passes exactly.

- **Issue.** The pass goes on the lowest SPM slot with a credit, with a req\_id from the 32 SPM ids. miu\_ids keeps {record, L} per SPM id. Writes go through miu\_scat: SPM's write\_data is laid out by bank, bank b at bytes 4b to 4b+3, so it is line order with the lane map's \[6:0\], and the highest lane wins a shared word, as ccv-sim's does. byte\_mask is ANDed with active\_mask by construction, since only the pass's lanes feed it. That is MIU's A-20 assertion.
- **Response.** read\_data is laid out the same way, so it takes slice 2's path: a free address slot's R2, miu\_ext's word select by the lane map, a partial active\_mask for lanes with leader L, then back. A record completes as in slice 2, never inside the L1 contract. conflict\_serialization feeds a bin only.

**Stores.** A .shared store keeps slice 3's payload and finder, with lines meaning 128-byte SPM rows. A narrow store drains one row per pass. A row never conflicts with itself, since each of its words is in a different bank. bank\_addr is the row's word index in every bank whose bytes it writes. A wide .shared store drains through its record with the SPM pass finder. The model packs rows that do not conflict into one pass; this is difference 1 below. A .shared store's drain takes no DCU credit, no lookup slot and no signature launch, but its pending signatures still hold younger loads of its warp to its rows (slice 3).

**Atomics.** A1 takes the lowest lane left at each word (slice 4's rule, by bank and word), and its pass is then the SPM passes of those lanes. One .shared atomic is in flight at a time, with a hold of one word per bank: a 32 × (10 + 1)-bit register. Every other SPM pass compares its bank\_addr with the hold, bank by bank. The lanes in a held bank's other word leave the pass and go in a later one; the lanes on the held word of another memop wait. A second .shared atomic waits at A1 for the hold. A3's write is a pass from its record and payload, ahead of every other SPM pass. On its response the hold clears.

**st.pred .shared (O-63).** One word, as a held read pass and then a write pass (AR 435: MIU is SPM's only requester, so no merge op is added; spm\_op 2 and 3 stay spare). The word is held from the read's issue to the write's response in the per-bank word hold the .shared atomic uses, so no other SPM pass reaches it in between. The merge is miu\_scat's, as for a global st.pred. Control spm-rmw-unheld: another warp's write to the word lands between, which the oracle must catch.  ld.pred .shared is a one-lane load pass.

**Where the model differs.**

1. A narrow .shared store drains one row per pass.
2. One .shared atomic is in flight at a time.

MI reports the SPM kernels (GEMM's tiles, the reductions) before and after.

**Bins:**

- spm\_passes (a histogram, 1 to 32);
- spm\_atomic\_wait (a second atomic waiting for the hold);
- spm\_hold\_split (lanes deferred by the hold);
- the model's spm\_pass, spm\_conflict, spm\_wait and spm\_passes\_peak.

**Controls:**

- **spm-bank-dup:** two words in one bank in a pass. SPM's resolver must refuse it;
- **spm-mask-inactive:** an inactive lane's bytes enabled. The A-20 assertion must fire;
- the model's spm-one-pass stays.

**Budgets:** MI proposes them from measurement, and MA sets them.

### Slice 6: the page-table walker (MA, 2026-11-28)

**Status:** issued with MA rev 247's notice to MI. The reference is the MIU model (miu::Walker in sim/miu/miu\_res.h; walkDone, and the walk's read in start()).

**miu\_walk (1 instance).**

- **Requests.** A data-side miss comes from miu\_tlb's 32-entry TLB (an L0 refill's miss or a pass's tx), and an ITLB miss from ccv\_fet\_miu\_itlb\_req (rate 1). They wait in a queue of 8 VPNs, each with a 2-bit source (data, ITLB). A request for a VPN already queued or in walk adds its source and starts nothing (8 + 1 compares). FET has one ITLB miss outstanding at a time (an assertion). When the queue is full, a data-side miss is refused and its pass is refunded, as for any tx.
- **One walk at a time (MA-8).** Each level's PTE address is base + (node << CCV\_L\_PAGE\_SHIFT) + index × 8. node and index come from the VPN's level fields by the model's pteAddr layout, a few adds on constants. The read is a DCU lookup through miu\_pass's walker port (wv, wpa, wf), the top class, kind 7 (MI-55), with no record. The tables are physically addressed, so the read skips the TLB, and wf is the shared wayfold helper's fold of wpa's PFN.
- **The PTE.** The response takes slice 2's path: a free address slot's R2, with miu\_ecc's correction and miu\_ext selecting the PTE's two words as lanes 0 and 1. It lands in miu\_walk's 64-bit flop, not on ccv\_miu\_rcu\_data, as st.pred's old word does. A UE waits for the second answer. The next level starts after the level's extra wait (AR 391; 0 today).
- **The fill.** At the last level, a data-side walk writes the 32-entry TLB through miu\_tlb's walker port: VPN, PPN, permissions and fold(PFN), the fold from the shared helper, 32 bits to CCV\_DCU\_WAYPRED\_BITS. An ITLB walk sends ccv\_miu\_fet\_itlb. A walk asked for by both does both. miu\_walk then pulses fill, and every requester waiting on a tx raises again: a pass that missed waits for the next fill, not for a retry timer.
- **An invalid PTE.** ISA v1.9 has no page fault, and no kernel may touch an unmapped page. A CHECK fails on an invalid PTE, and the walk ends with nothing filled.
- **The invalidate (MA-10, Q-60).** It clears the queue and the walk. A read in flight is marked dropped in miu\_ids, so its answer is discarded. The ack waits for that answer and for every committed store to be gone (slice 3).

**Bins:** walks, walk\_busy\_cycles, walk\_merged (a request joining one queued or in walk), itlb\_behind\_data (MA-8's statistic), walk\_queue\_full.

**Controls:**

- **walk-level-bits:** a level's index taken from the wrong VPN field. The translation check must fail;
- **itlb-drop:** an ITLB refill never sent. FET must hang and be caught by the timeout;
- **walk-no-wake:** no fill pulse. A pass waiting on tx must hang and be caught.

### Slice 7: discard, kill and replay (MA, 2026-11-28)

**Status:** issued with MA rev 247's notice to MI. Covers A-41's bulk discard (mem\_op 0xF), TI-21's orphans and ready report, and OA 436's kill. The reference is the MIU model (discard, replay, onKill, ready).

**The bulk discard (miu\_dis, 1 instance).** The command names warp w, the branch's rob\_tag and the tail (discard\_tail on disp's low bits). On its arrival, every MQ entry is tested in one cycle: warp w, not an atomic (mem\_op 2 or 3), and rob\_tag in (branch, tail\] by the model's circular inRange. That is 40 compares of the warp and two of CCV\_P\_W\_ROB\_IDX bits, from miu\_mq's echo flops. Each hit:

- **An uncommitted store** is gone: its entry and credit free. If it has not completed, it completes once, as replay.
- **A load not yet at A1**, or a load waiting there, completes as replay, and its entry frees.
- **A load with a record** is orphaned. Its req\_ids still out are marked orphan, with w, in miu\_ids (1 + 5 bits an id, DCU's 160 and SPM's 32). The record and the MQ entry free when the replay completion goes. The orphan's ids no longer hold them, which changes the Phase 1 Orphans bullet: only the id is held. A record whose data beat has started finishes that write first, and its completion may then carry its real status (TI-21 (a)).
- **A load whose hint is out** (miu\_late's promise) completes as promised, not as replay: one completion either way (TI-21 (c)).

Replay completions queue in miu\_late behind the cycle's other completions, at most the channel's rate a cycle. miu\_late keeps a 40-bit owed vector, so a discard of many loads drains over cycles. A discarded entry raises no hint and ignores its fill notice (TI-21 (b)).

- **Orphans.** Each warp has an 8-bit count of its orphan ids (one warp can hold every id, DCU's 160 and SPM's 32; WA-13 (9), MA rev 328), incremented at the discard and decremented by each orphan answer, which is dropped with no data and no completion. Only a demotion's discard (rob\_tag == tail, OA 588) sends a ready. It increments the warp's owed-ready count (CCV\_MIU\_READY\_OWED\_W = 2 bits, values 0 to 2; MA-63). While the orphan count is 0 and the owed count is above 0, MIU sends warp\_id on ccv\_miu\_rau\_ready, one per owed demotion, and decrements the count, at once if the discard made no orphan. Warps with readies owed go round robin, one a cycle, with assertions that none is lost and that the owed count stays ≤ 2. A provisional restore can let a context be demoted twice before its first ready (WA bounds it at 2), and each demotion still gets its own ready, in order (control ready-merge). A mispredict's discard counts its orphans and sends nothing. A load a discard spares (sent safe, spare=1, OA 528 and OA 610) still writes its warp's registers, so it counts as an orphan for the ready, though it keeps its data and its completion. It joins the warp's orphan count at the discard and leaves it when its last data write to RCU has gone. The ready therefore never leaves while a spared load of that warp is live (MI-122, MA rev 389). The drain count does not cover a load's register write, and RAU and OOE are not asked to. Assertion: no ready for a warp with a spared load live. Control ready-before-spared must fail it. Exactly one ready per demotion (MA-55 (a), MA-59 (c)). A wide or narrow store's write is never orphaned, since only uncommitted stores are discarded and they have no write out.

**The kill (OA 436).** For each warp in the kill's mask:

- Every record of the warp is moot. Its lanes are all set back, with no data sent for the ones not yet answered, and its ids still out are marked kill-drop in miu\_ids, so their answers are dropped and counted nowhere. The record then completes on its own path: at its promise if it has one, otherwise as soon as miu\_late can.
- A memop of the warp not yet at A2 completes with no data, through the same queue.
- An atomic keeps its pass and its hold until A3, which OOE still issues. A3 completes with more = 0 (slice 4).
- Committed stores drain. Every uncommitted memop of the warp, store or load, frees in the cycle the kill lands, with its credit, and its slot's drain count falls (WA-24 (3), MA-59). A retire or discard that names one later, even one OOE sent before it saw the kill, is a no-op, exempt from the retire assertion. A killed grid's memory is undefined past the kill (IS, through WA-25), so a store retired just before the kill may be lost.
- The warp's orphan count and pending ready clear, and no ready report is sent. An orphan answer after the kill frees its id and touches no count.
- A window fill for a killed warp's memop writes no table entry (MI-22).

OOE's kill ack waits on every completion. MIU's own kill ack waits only for the masked warps' uncommitted memops to free, their pending readies and orphan counts to clear, and any killed atomic past A1 to end its pass. It does not wait for committed stores, whose drain RAU sees on ccv\_miu\_rau\_drain instead. Its bound is CCV\_MIU\_KILL\_QUIESCE = 2 × CCV\_P\_TIMEOUT\_MEM + CCV\_MIU\_KILL\_CMPL\_BOUND, 4,121 cycles today and 4,193 at 80 records, from kill\_valid at MIU to the ack (MA-59 (a), TI-692; MA-62 replaced CCV\_MIU\_DISCARD\_BOUND here), and MIU asserts it. The ack also waits CCV\_LAT\_MEMOP\_KILL\_FLIGHT cycles from kill\_valid at MIU, so that every memop OOE sent before it saw the kill has arrived (MA-61, MI-104 (2), TI-694). The bound is the largest of the three terms: the hold, the flight and the A3 wait below. Each term is required to stay under 2 × CCV\_P\_TIMEOUT\_MEM. A masked warp's memop that arrives before the ack is voided with a replay completion, and the CTA-slot check (MA-55) exempts it. No masked warp's memop arrives after the ack, and MIU asserts that. The ack's floor is max(CCV\_LAT\_MEMOP\_KILL\_FLIGHT, CCV\_LAT\_READY\_ACK\_GAP) after the landing, where CCV\_LAT\_READY\_ACK\_GAP = max(0, lat(ccv\_miu\_rau\_ready) − lat(the kill ack to RAU)). So a ready that MIU sent before the landing reaches RAU before the ack does, and RAU may assert that no ready for a masked warp arrives after the ack (TI-700, WI-24 U3; control ready-after-ack). No read of a masked warp leaves MIU between the landing and the ack (kill-read-silent, MI-104 (1); control read-after-kill). One arrival is exempt from all three checks: the A3 write of a masked warp's atomic pass already in flight at the kill. That A3 still comes from OOE, is not bounded by CCV\_OOE\_KILL\_STOP, and releases the line hold MIU keeps from A1. It is accepted, not voided, and the ack waits for it (OA 594, V-70). An A3 is owed only for an atomic whose A1 MIU answered with more=1, which holds lines. An A1 that the kill ended unstarted (more=0) owes none, and OOE sends none (OA 600). The wait is bounded by CCV\_OOE\_A3\_STOP + CCV\_LAT\_HOP + link\_n('ooe\_miu\_memop') + bnd\_rx('ooe\_miu\_memop') + 1 from that completion, the third term of CCV\_MIU\_KILL\_QUIESCE (OA 599; CCV\_OOE\_A3\_STOP is OA-owned). An A3 for an atomic not owed one is a failure, and MIU asserts that none arrives (control kill-a3-void). Every window's valid bits clear on any kill (rev 287).

Kill completions (MA-62, OA 596-600, MI-107 to MI-110). OOE does no bulk discard at a kill (OA 589 (10)), and its kill ack waits until the killed warps hold no ROB entry. So at the landing, MIU completes every memop of every masked warp, whatever its state: not yet sent to DCU, a store or atomic waiting on its retire, or a read outstanding at DCU (kill\_cmpl). The completion has status replay and no data, and an atomic's A1 gets more=0. It wakes no consumer, and OOE retires the entry on it and never re-dispatches it (OA 599). A store that already completed at translation and is waiting for retire gets no second completion, and the landing frees its job; MIU asserts one completion per memop. These completions go on ccv\_miu\_ooe at one a cycle, ahead of any live completion, each within CCV\_MIU\_KILL\_CMPL\_BOUND = 4 + CCV\_MEMOP\_CREDITS + CCV\_MIU\_MEMOPS\_INFLIGHT + CCV\_LAT\_MIU\_PAIR\_LAG of the landing (25 cycles today, 97 at 80 records; bin kill\_cmpl\_peak). The kill mask may hold every warp, so the bound counts a whole MIU's memops. CCV\_OOE\_KILL\_ACK\_BOUND carries this term. CCV\_OOE\_DRAIN\_BOUND keeps CCV\_MIU\_DISCARD\_BOUND, because a demotion still ends in OOE's discard (OA 597). That bound is 17 when a memop's credit returns at its free. Under CREDIT\_AT\_RECORD a slot holds a memop per record beyond its credits, and every one a discard ends gets its replay on the slot, one a cycle. So the bound takes KILL\_CMPL\_BOUND's form there: 4 + CCV\_MEMOP\_CREDITS + CCV\_MIU\_MEMOPS\_INFLIGHT + CCV\_LAT\_MIU\_PAIR\_LAG, 25 at 8 records and 97 at 80 (MA-64, MI-125). A killed memop's address, which comes from RCU and may arrive after its completion, is dropped, keyed by its sequence number (bin kill\_addr\_late). OOE reuses a rob\_tag only after RAU completes the kill, which waits on RCU's ack, so a late address never meets a live job (OA 598 (c)). MIU asserts this, with a directed unit case (miu::LateAddr). Controls: kill-cmpl-late (a completion delayed to the bound + 1), kill-drops-store-cmpl, and kill-waits-address, which is live once OOE drops its discard.

**Bins:** the model's bulk\_discard, replay, orphan and kill\_cmpl; discard\_owed\_peak (the owed vector's peak); orphan\_ids\_peak.

**Controls:** the model's drop-replay, replay-twice, early-ready and kill-drop-atomic stay. New:

- **orphan-answer-used:** an orphan's answer delivered as data. RCU's write check must fire;
- **kill-no-drop:** a killed record's late answer completes it a second time. The one-completion check must fire.

**Budgets:** MI proposes them from measurement, and MA sets them, for both slices.

**Slice 7 addendum: the drain count (MA-56, MA-58, MA-59 (b); WA-24; TI-692).** MIU tells RAU, per CTA slot, when no write of the slot remains unanswered. RAU's done, killed and spm\_zero wait on it.

- **The level.** ccv\_miu\_rau\_drain is CCV\_P\_MAX\_CTA bits, with no credit, straight from a flop at MIU's output. Bit s is (count\[s\] == 0), flopped.
- **The count (miu\_drain, or a group in miu\_mq).** It is 6 bits a slot, keyed only by the memop's own cta\_slot. It rises at a write-bearing memop's arrival at MIU, not at commit. Write-bearing memops are global, .shared and st.pred stores, and .global and .shared atomics. Loads and fences are not counted.
- **When a count falls.** It falls when the memop's last write is answered. For a global line that is DCU's answer, which means accepted: DCU orders every later access to the line after it (WA-24 (8)). For a .shared pass it is SPM's answer on ccv\_spm\_miu\_rsp, which comes once the write is in the bank, so a later spm\_zero cannot overtake it (AR 478). For an atomic it is A3's write answer. A count also falls when a discard or a kill frees the memop, and when a store or atomic faults, since neither ever writes. A wide store counts once and falls at its last line's answer. Each pass of an atomic counts from its read's arrival to A3's answer, so the bit may rise between passes. RAU reads it only after the last exit, so that does no harm (MI-100).
- **Assertions.** No write of slot s is issued while its bit is set. Once a CTA's last warp has exited, the bit only rises. A slot whose warps are all killed and which holds no committed store has a count of 0. An idle MIU, with no atomic between passes, has every count at 0. Both assertions are exempt once a fatal ue is up: a committed store whose read was withheld keeps its count, and RAU's killed then waits on no drain bit (MI-100, AR 484 (7): a machine-check kill waits on no drain bit, and rst\_n resets the counts).
- **Timing.** RAU reads bit s only after its CTA's last exit (CCV\_LAT\_DRAIN\_SLACK = 1, TI-683). The exit's path to RAU is no shorter than a store's arrival at MIU plus the flop.
- **Bins:** drain\_count\_peak. drain\_wait, the cycles from a slot's last exit to its bit, is RAU's bin, since MIU never sees the exit (MI-101).
- **Controls:** drain-early (the bit set while a store of the slot is in the MQ); drain-skips-spm (.shared writes not counted; WA-19's kernel must catch the nonzero word); write-after-drain (a write issued after the bit, so the assertion must fire); kill-hold-ack (the ack held 1 cycle past CCV\_MIU\_KILL\_QUIESCE, so the bound's assertion must fire); ready-after-mispredict (MA-55).

### Port NGD budgets (slice 1)

Arrival is the depth before the port, and the module's own share is what is left of 25. A port not listed keeps the default, 12 a side. MI transcribes these into `rtl/miu/<module>.ngd.json` with `"by": "MA"` and the tab's revision.

| Module and port | Side | Budget | Why |
| --- | --- | --- | --- |
| every input from `ccv_rcu_miu_addr`, `ccv_dcu_miu_rsp` and `ccv_dcu_miu_cred` | in | arrival 0 | interface capture flops; MIU's ends stay at 0 NGD (A-61, RI-11) |
| miu\_cap, miu\_pair, miu\_form, miu\_rcap, miu\_lead, miu\_a2, miu\_rsp, miu\_out, miu\_ids, miu\_hitq outputs, miu\_mq issue\_mask | out | 0 | straight from flops; a flop that also feeds logic inside has a `(* keep *)` copy for the port |
| miu\_agu8 inputs, miu\_lead inputs | in | arrival 0 | from miu\_cap and miu\_pair flops; the adders take the whole 25 (about 18 for the sum, 2 for the window level, 4 for the leader's operand mux) |
| miu\_form inputs from miu\_pair, miu\_mq and miu\_rsp | in | arrival 0 | from flops: miu\_pair's pe and pv from (\* keep \*) copies of its pairing flops, miu\_mq's A1 view and its new issue\_mask output (40 × 32 bits), miu\_rsp's window fill; miu\_form's 25 hold the 40:1 issue\_mask read (about 6), the lowest lane (about 5) and the 128:1 window read (about 8), fanout terms included |
| miu\_form inputs from ccv\_rau\_miu\_cta | in | arrival 0 | interface capture flops (A-61, RI-11); the table write and its add are the next cycle's logic, behind the captured valid |
| miu\_pair pen\_cm03h; miu\_form's pen\_cm03h input | out; in | 3; arrival 3 | the OR of the paired row's valid bits (about 3), from its own (\* keep \*) copies of the row-valid flops; lands straight in miu\_form's enable flop (CG-5) (MI-22, MA rev 187) |
| miu\_agu8 inputs from miu\_form | in | arrival 0 | win and fsel's slot bit from per-octet (\* keep \*) copies; the slot form's 2:1 base mux before the ordinary adder adds 1 to the adder's 25 (MI-22: 23.3 measured, about 24.3), fanout terms included |
| miu\_tlb hit, ppn, fold, perms | out | out 0 (flops) | miu\_tlb's outputs leave flops; the L0 compare is in miu\_a2, whose in-to-flop worst is 24.7 NGD from arrival 0 with the L0 of 6 (MI-37, MA rev 206) |
| miu\_a2 inputs from miu\_tlb | in | arrival 0 | the L0 compare, PA, pa\_fold, the A2 faults and the drop OR to the payload flops, 24.7 worst; from miu\_tlb's and miu\_lead's flops at out 0 (MA rev 203) |
| miu\_agu8 lv\_cm06h, am\_cm06h, lc\_cm06h, ow\_cm06h, we\_cm06h | out | required 0 | from flops. lc\_cm06h is the second (\* keep \*) copy of lanes 0 and 16's lines: each original drives its own half of the group's lanes and the page compares, the copy the other half (MA revs 209, 211); a third copy is pre-approved if miu\_a2 grows past 25 |
| miu\_a2 lv\_cm06h, am\_cm06h, lc\_cm06h (miu\_grp inside); fal, ilv, ow, we\_cm06h (16.9-18.7 to the drop flop; MA rev 217) | in | arrival 0 | the group and page compares, the OR tree, then the footprint select, to the drop flop: 25.6 without the copy (MI-40), 25.0 with it (lc 25.0, fm 24.9, lv 24.6, lq 23.5; MI-42), accepted at zero margin. Each lane is compared once with each leader it may have (lane 0, lane 16, its octet's), and F picks among three OR trees after the compares, with F derived from lq |
| miu\_ext read\_data inputs | in | arrival 1 | read\_data's fanout to 16 miu\_ext instances (one inverter stage) |
| miu\_ecc read\_data inputs | in | arrival 1 | the same fanout |
| miu\_ecc non-zero flag | out | 17 | 15.4 for the (137,128) syndrome tree (MA-29), 1 for the fanout term, 1 to spare |
| miu\_out inputs from miu\_ecc | in | arrival 17 | 8 left: OR over a memop's up to 4 slots, AND with R1's flop, the output flop's keep copy |

The slot form's base mux sits in miu\_agu8, before the ordinary adder, on miu\_form's per-octet win and select copies; not in miu\_cap, whose capture end stays at 0 NGD and which would need win a cycle before miu\_form has it (MI-22, MA rev 185).

R(ctx) is an add, not wiring (MI-23, MA rev 186). The ISA guarantees only that W is a multiple of CCV\_PRIV\_WINDOWS, and the natural alignments wiring would need for O-69 and O-83 cannot both hold with W = local\_base + 3·CCV\_LANE\_CONTEXTS. For either region, with narrow width n (22 for O-69, 21 + k for O-83) and region base B in bytes, R = ((B\_hi + ctx) << n) + B\_lo. B\_lo is the narrow carry-save level's fourth operand (+1 level, about 2 NGD). The upper part is B\_hi + ctx + c, with c the narrow adder's carry. miu\_form stores per CTA and region, at the table write, B\_lo, B\_hi's ctxw-bit field f, and the upper part U and U + 1. At H−1, beside the issue-mask chain, it adds f + ctx with carry-in 0 and 1, and each carry selects U or U + 1 (about 10 NGD). It flops both R\_hi candidates at H, and the AGU path selects on c. That is about 900 table flops more. Control: a local\_base not naturally aligned, which a wiring form fails. miu\_form flops rk {ctx, hi + 1, hi, lo8, bl} per slot, and the ctx add sits in miu\_agu8 beside the narrow sum: lo8 + ctx + c, carry-selected per lane on the narrow carry c, each carry choosing hi or hi + 1 (MI-22, MA rev 187).

The forms take no adder of their own (MI-25, MI-26, MA rev 195; MI-24's A2 select withdrawn). With S each lane's ordinary sum, kept exact, an interleaved lane's b is S − (W << 16); W is a multiple of 2^k, so F-ADDR is S >> (16 + k) ≠ W >> k (at A2, a fault only), and an in-range b is S's low 16 + k bits. Its address R(ctx) + {b >> 2, l, b\[1:0\]} is wiring below bit 16 (the page offset, line and set bits); only the leader's VPN takes a (5 + k)-bit add into R's field, carry-selected between R\_hi and R\_hi + 1. A local lane's address is C | (l << 2), C = ((local\_base + LC) << 16) + (ctx << 22) + 128·⌊disp/4⌋ + disp mod 4 per slot in miu\_form; O-69's offset is unsigned 17-bit, so 128·⌊b/4⌋ < 2^22 never reaches the ctx field. miu\_agu8 measured 24.5 NGD, 412 flops.

**The drop (MA-27; AR 400, DI-12).** A first-pass valid at H+1 is decided from A1 alone: a global load on that footprint slot whose bank has at least CCV\_DCACHE\_LOOKUPS entry credits after this cycle's spends. A bank below that holds the load at A1, which loses the contract through A2's no-hit. The gate (MI-17, MA rev 144): miu\_cred flops ge1\[b\] (count >= CCV\_DCACHE\_LOOKUPS) and ge2\[b\] (count >= 2 x CCV\_DCACHE\_LOOKUPS) from its count net of every spend already launched and every refund. miu\_lead's own flop used\[b\] marks a launch to bank b this cycle, which miu\_cred has not counted yet. A1 gates on used\[b\] ? ge2\[b\] : ge1\[b\], one mux on flops. A pass (MI-52's take) is decided at H-1 and launches at H+1, a cycle after the first passes decided with it, so neither A1's gate nor used sees it in time. miu\_pass therefore gates a pass on !used\[b\] && ge2\[b\] (MI-92, MA rev 325). Its worst case is 2 credits after H-2, 4 unseen first passes at H, then the pass, which ge2's 8 or more covers. miu\_lead's used stays launches only. miu\_cred's cred\_bound asserts count >= 0, and lead\_tb --credit with control passrule (rev 235's gate for passes) must take a count below 0. The valid spends its bank's entry credit. A2 sets drop on a TLB miss, a fault, a page split, a bank-conflict loser, a duplicate leader line (A1 has no line compare; MI-19 (3)), a lane off its leader's line (drop\_line, which drops all of the load's lookups) or an older-store overlap found at A2 (drop\_held; a hold A1 knows from flopped state, a fence, an atomic hold or a write in flight, launches no valid at all). miu\_cred then refunds that credit from miu\_a2's flopped drop, and DCU never returns it: ent\_ret returns only lookups that entered DCU's queue. A dropped lookup gets no req\_id and no response, and its line goes out again from the MQ in a later pass. Bins: a drop for each cause. Controls: dcu-drop-answers, and a DCU that keeps a dropped lookup's credit; both must fail. Price (MA rev 149): the A1 hold fires 0 times on S1, cm32priv and cm128priv at defaults, and the duplicate drops cost at most 0.008% against an ideal A1 dedupe, so A1 has no line compare.

**The hit's ECC check (MA-28 (c); AR 401).** ccv\_dcu\_miu\_rsp carries the stored (137,128) check bits of every code word in a slot's line, 72 bits a slot (MA-29, AR-404; MACRO-1's 137-bit word). miu\_ecc computes the syndrome in R2, and its flag is the OR over every code word the slot carries. A memop's completion is withheld if any of its slots' flags is set, so `CCV_LAT_L1_ECC` stays 1. On a CE MIU corrects the slot's data itself from the response and check bits it holds, and delivers the corrected data and the completion to the withheld slots as a refill delivery (MA rev 148, DI-18; TI-513 (2)). DCU sends nothing more: it computes the same syndrome over the same scope, counts the CE and rewrites the line, and its req\_id frees with its one response as usual. A UE follows AR 370. A recovered one (a clean line) is answered twice under the same req\_id: the first answer's flag withholds the completion and MIU keeps the id live, and DCU then refetches the line and sends a second answer from the fill, with hit = 0 and no new credit, which MIU takes as a refill and completes from (DCU tab, slice 2 part 4). On a core-fatal path no second answer comes, and MI-8's quiescence exemption (AR 389) covers the id. The models check that the withheld slots equal the slots DCU counts. Controls: ecc-err-ignored, and a narrowed scope on one side (it must hang or be caught). The injection is DCU's CCV\_DCU\_ECC\_INJECT, which flips a stored bit; MIU's knob goes.

## From the repository, as of Stage 3

Added 2026-09-27. Generated from `schema/interfaces.json`, the parameter packages, the S1 model and `docs/open-items.md`; the channel lists above match the schema exactly.

**Sidebands**

- **Kill:** receives the broadcast from RAU and acks with the epoch echoed once it holds no state for the killed warps and its last message on their behalf has landed (quiesced, not stopped; RA-23). Their pending loads are dropped as in a replay drain: nothing is written on ccv\_miu\_rcu\_data for them after the kill, except that a data beat already started finishes, and the ack waits for that last beat to land. Their retired stores still drain, and the ack waits for those too. kill\_ack is a level, held with its epoch until the next kill.
- **CSR:** a credited request/response port from CRU; the clock gate's override and thresholds are among its CSRs (Q-47).
- **Wake:** 8 inbound channel wakes (one per inbound channel, ccv\_dcu\_miu\_fill\_ntc's included; rtl/top/ports/ccv\_miu\_ports.svh), ORed into its clock gate's registered wake; it drives the wake of each channel it sends on, at least `CCV_WAKE_LAT` = 4 cycles before valid.
- **Clock:** `core_clk` ungated, gated inside by its `ccv_clk_gate`; `clk_gated` out to the checker bank under `CCV_CHECK` only.

### Payloads it drives

Each width comes from its parameter; the tier is the schema's: isa or arch (fixed; the tables' older label 'settled' means one of these), provisional (a placeholder a session sets), or preliminary (an encoding not yet decided). docs/payload-spec.md is the generated form and wins.

**`ccv_miu_rcu_data`** to RCU, rate 4, 1114 bits per slot (fixed latency). Load return data written into the register file. `active_mask` (echoing rcu\_miu\_addr's) gates the write: an inactive lane keeps its old value. `pred_result` carries a per-lane predicate the memory op produces (cas's success), for RCU's predicate file. `phys_dst` and `phys_pred` echo the memop's, so RCU writes back without state: `load_data` to `phys_dst`, `pred_result` to `phys_pred`. `pred_we`, set by MIU from the op (cas, not a load), says whether `pred_result` is written at all -- without it a stateless RCU would clobber the predicate `phys_pred` names on every load. An L1 hit's data lands at the contracted cycle, with its completion (A-47). A masked load's inactive lanes are written by its copy-only op through a lane, never by MIU, so this channel carries no merge fields (A-33).

**Its lead slice** (RA-4, agreed at AR rev 262; RA-40, built at b85595b). On each of the four slots, six of the payload's own fields lead: MIU drives them with the slot's valid, a cycle ahead of the rest of the payload. They are `phys_dst` (`CCV_P_W_PHYS_REG`, 8 bits), `dst_pos` (2), `dst_width` (2), `active_mask` (`CCV_W_LANE_MASK`, 32), `phys_pred` (6) and `pred_we` (1), 51 bits a slot. They are the fields themselves, not copies, so the channel adds no wires: 1,114 bits a slot and 4,469 wires, as before.

- **Where they come from.** Each is the memop's own value, from MIU's flops, which hold it from the memop long before the data. They are binding once sent and zero when the slot's valid is clear.
- **Why RCU needs them early.** MW writes the PRF in T, the cycle the payload lands. Its row predecode, bank enables, position shift, lane mask and predicate write enable must come from RCU's own flops (CG-5), so RCU flops these fields at T-1. The same flops select RCU's forward of hit-load data into an R op that reads in that cycle (RA-39 (i)).
- **What it costs.** No wires. Nothing moves on an L1 hit, since valid already leads the data by a cycle. MIU's cost is having 204 of its output bits (51 a slot) ready a cycle early, from flops it already holds, and the select depth behind them. A replay drain sends no write, so it is unaffected.
- **No copies.** The payload carries the six fields once, in the lead (TI's choice at b85595b, AR's preference at rev 278). RCU reads them only from the lead, at T-1.
- **No warp field.** The lead carries none, so a killed warp's late write lands and is credited as usual (AR rev 262).

**One GPR write per section per cycle** (AR, decided with RA's write-port count). Coincident slots on this channel write disjoint sections: no two slots in one cycle name the same section of any row, whichever rows they write. MIU guarantees it when it schedules data beats. RCU relies on it twice: MW needs only one write port per section bank, and the forward needs only one select per section. A top-level assertion checks it on the channel.

| Field | Bits | Width from |
| --- | --- | --- |
| `rob_tag` | 7 | `CCV_P_W_ROB_TAG` (provisional) |
| `active_mask` | 32 | `CCV_W_LANE_MASK` (isa), lead |
| `pred_result` | 32 | `CCV_W_LANE_MASK` (isa) |
| `phys_dst` | 8 | `CCV_P_W_PHYS_REG` (provisional), lead |
| `dst_pos` | 2 | `CCV_W_PHYS_POS` (arch), lead |
| `dst_width` | 2 | `CCV_W_CHWIDTH` (isa), lead |
| `phys_pred` | 6 | `CCV_P_W_PHYS_PRED` (provisional), lead |
| `pred_we` | 1 | literal, lead |
| `load_data` | 1024 | `CCV_W_DATA` (isa) |
| **total** | **1114** | 21 provisional; 51 lead bits (RA-40) |

**`ccv_miu_ooe_cmpl`** to OOE, rate 4, 120 bits per slot (ordering none, fixed latency). Completion, replay, fault and MLC miss. The miss indication is the primary demotion trigger, which is why it rides the completion path rather than its own channel. Every memop MIU accepts gets exactly one completion, including a store later bulk-discarded; the bulk-discard command itself gets none (A-41, A-53). An L1 hit completes at exactly `CCV_LAT_L1_HIT`; no completion at that cycle is the miss indication. Past L1 nothing is contracted, and scratchpad loads and atomics never wake dependants speculatively (A-46). Each completion echoes the 2-bit row index its memop carried on ccv\_ooe\_miu\_memop, so OOE's ROB sets that row's done bit (OA's rev 282, OI-85; RCU's dones carry the same field). MIU never discards or replays an atomic's A1 or A3: their completion status is 0 or 1, and a nonzero status on A1 is a fault (IS-21; OA's rev 380, OI-127, V-72; TI writes it into the schema text with an assertion). A miss on A1 only completes it later.

**lead\_fault on `ccv_miu_ooe_cmpl` (OA rev 376, OI-125; AR rev 314; schema row TI 5a2f4aa).** It is one bit per completion slot, a lead sent in the same cycle as that slot's valid, a cycle ahead of its payload, as RCU's `lead_br_taken` is. It is set exactly when the completion's `status` is 1 (fault), and never for 2 (replay) or 0 (complete). OOE gates its fault capture (the V-74 register and the per-entry cause) on it, which keeps that capture CG-clean. MIU drives it from its own flops. All of MIU's execute faults (F-ALIGN, F-ADDR, F-SHARED, F-RO) are decided by the address check, stages before any completion, so the bit is known in time. MIU settles a completion's status no later than the cycle it sends the valid, including a bulk discard racing a normal completion (A-41); a discard that arrives after the valid has gone does not change that completion. A faulting memop is never an L1 hit, so `ccv_miu_ooe_cmpl_hint` is unaffected. Asserted at OOE: `lead_fault` == (`status` == 1) on every slot.

| Field | Bits | Width from |
| --- | --- | --- |
| `rob_tag` | 7 | `CCV_P_W_ROB_TAG` (provisional) |
| `done_row` | 2 | literal (OI-85) |
| `rs_idx` | 6 | `CCV_P_W_RS_IDX` (provisional) |
| `status` | 2 | `CCV_W_STATUS` (arch) |
| `cause` | 4 | `CCV_W_FAULT_CAUSE` (arch) |
| `lane_mask` | 32 | `CCV_W_LANE_MASK` (isa) |
| `address` | 64 | `CCV_W_VA` (arch) |
| `mlc_miss` | 1 | literal |
| `more` | 1 | literal (AR-21: A3 with lanes left) |
| `lead_fault` | 1 | literal, a lead field (OI-125) |
| **total** | **120** | 13 provisional |

**`ccv_miu_spm_req`** to SPM, rate 4, 1479 bits per slot. Scratchpad access with a per-bank address set. Bank conflicts resolve inside SPM. `byte_mask` is already ANDed with the instruction's `active_mask`: a predicated-off lane's bytes are never enabled, so SPM needs no lane mask of its own. That is now a stated rule of the channel (A-20); it becomes an MIU assertion when MIU is RTL.

| Field | Bits | Width from |
| --- | --- | --- |
| `req_id` | 5 | `CCV_P_W_REQ_MIU_SPM` (provisional) |
| `bank_addr` | 320 | `CCV_SPM_BANKS` (settled), `CCV_W_SPM_WORD` (settled) |
| `write_data` | 1024 | `CCV_W_DATA` (settled) |
| `byte_mask` | 128 | `CCV_W_DATA` (settled) |
| `spm_op` | 2 | `CCV_L_W_SPM_OP` (preliminary) |

**`ccv_miu_dcu_req`** to DCU, rate 4, 1214 bits per slot. Cache access, physically addressed, with the exclusive-ownership request for atomics, and the store data with its byte mask.

| Field | Bits | Width from |
| --- | --- | --- |
| `req_id` | 6 | `CCV_P_W_REQ_MIU_DCU` (provisional) |
| `phys_addr` | 48 | `CCV_P_W_PA` (provisional) |
| `size` | 3 | `CCV_W_ACCESS_SIZE` (settled) |
| `coh_op` | 4 | `CCV_L_W_COH_OP` (preliminary) |
| `exclusive_req` | 1 | literal |
| `write_data` | 1024 | `CCV_W_DATA` (settled) |
| `byte_mask` | 128 | `CCV_W_DATA` (settled) |

The set-index lead (9 bits a slot, AR 362 and AR 364) joins this channel with TI-449; the schema wins until then.

**`ccv_miu_fet_itlb`** to FET, rate 1, 64 bits per slot. Walker returning an ITLB entry.

| Field | Bits | Width from |
| --- | --- | --- |
| `itlb_refill` | 64 | `CCV_L_W_ITLB_ENTRY` (preliminary) |

### Width and wires per channel

Wires count each slot's valid, credit and stall with its payload, times the rate, plus the channel instance's wake; the trace sideband is excluded. MIU terminates 21,691 inbound and 15,902 outbound wires (schema at 8dccb77; ccv\_miu\_ooe\_cmpl at 120 bits, 493 wires). RA-40's lead slice (b85595b) leaves both unchanged: it sends six of ccv\_miu\_rcu\_data's payload fields a cycle early and adds no wires.

| Channel | Dir | Peer | Rate | Bits per slot | Wires |
| --- | --- | --- | --- | --- | --- |
| `ccv_rcu_miu_addr` | in | RCU | 4 | 3111 | 12,457 |
| `ccv_ooe_miu_memop` | in | OOE | 4 | 126 | 517 |
| `ccv_ooe_miu_retire` | in | OOE | 4 | 8 | 45 |
| `ccv_spm_miu_rsp` | in | SPM | 4 | 1033 | 4,145 |
| `ccv_dcu_miu_rsp` | in | DCU | 4 | 1033 | 4,145 |
| `ccv_fet_miu_itlb_req` | in | FET | 1 | 60 | 64 |
| `ccv_rau_miu_cta` | in | RAU | 1 | 277 | 281 |
| `ccv_dcu_miu_fill_ntc` | in | DCU | 4 | 6 | 37 |
| `ccv_miu_rcu_data` | out | RCU | 4 | 1114 | 4,469 |
| `ccv_miu_ooe_cmpl` | out | OOE | 4 | 120 | 493 |
| `ccv_miu_spm_req` | out | SPM | 4 | 1479 | 5,929 |
| `ccv_miu_dcu_req` | out | DCU | 4 | 1214 | 4,869 |
| `ccv_miu_fet_itlb` | out | FET | 1 | 64 | 68 |
| `ccv_miu_ooe_cmpl_hint` | out | OOE | 4 | 13 | 65 |
| `ccv_miu_rau_ready` | out | RAU | 1 | 5 | 9 |

### What the S1 model does today

The AGU: window shift, scale and the sign-extended displacement applied to the base and per-lane index RCU sends, with the slot, local and private-window forms. One line request per 128-byte line to DCU. Up to four jobs in flight, but start() begins one a cycle, in the order committed stores, then an atomic's A3, then the head of one global order, so a held load blocks every memop behind it, every warp. A job holds its pipe from start to completion, misses included. No TLB (VA is PA), no coalescer, no sized buffers and no F-ALIGN check. It models faults, windows, SPM and atomic passes, the st.pred drain, hints, replay and orphans; touches only active lanes; echoes `phys_dst` and `phys_pred` back to RCU with the data. This is the C++ functional stub behind the same ports (`sim/skel/kernel.cpp`); its timing is a placeholder.

### Registered items touching this block

- **Q-18** (closed 2026-11-04): the AGUs stay in MIU; RCU→MIU is about 12,460 wires, a floorplan adjacency (Q-42).
- Undecided encoding: `CCV_L_W_MEM_OP` = 4 (preliminary, churn med): 0 load, 1 store, 2 atomic-read (A1), 3 atomic-write (A3), 4 ld.pred, 5 st.pred, 0xE fence, 0xF OOE's bulk discard; 6 to 0xD spare. The ISA has no prefetch, so there is no prefetch code (OA's response IS-11).
- Encoding: `CCV_L_PAGE_SHIFT` = 16 and `CCV_L_W_ITLB_ENTRY` = 64 (preliminary, churn low): 64 KiB pages (MA-2) and an ITLB entry of physical page number, permissions and valid, with no ASID (MA-10); the MMU session confirms both.
- Decided encoding: `CCV_L_W_SPACE` = 1 (isa, IS-11): .global or .shared. .const and .local are .global addresses (F-RO's range; O-69's local form).
- Decided encoding: `CCV_L_W_ORDERING` = 5 (isa, IS-11), non-zero only on a fence (`mem_op` 0xE).
- Undecided encoding: `CCV_L_W_SPM_OP` = 2 (preliminary, churn low): scratchpad bank access, read, write, and room for a read-modify variant.
