<!-- design-snapshot url=https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 tab=FET rev=250 exported=2026-12-26 status=living -->
> **Snapshot: do not edit.** Exported from *CCV per-block architecture specs*, tab *FET*, at revision 250 on 2026-12-26 ([live doc](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# FET — fetch

**Owner: FA**, the FET and DEC block architect (Daniel, 2026-12-17). AR no longer edits this tab; a change comes to FA as a register row. FA’s first pass (2026-12-17) is under *Internals, mechanisms, risks*, for AR’s review. The interface changes it rests on (32-bit pc, TI-840; the 2^24 code-image cap, IS-29; four-beat migration, FA-8) wait on TI’s schema, so the port tables below still show today’s schema.

Block F, `ccv_fet`, one instance. Fetch, L1 I-cache, ITLB, length decode and align, and the core's **divergence manager**. FET owns all PC-group state for every warp and does four things with it:

- predicts branches (uniform-only first);
- holds 4 checkpoints of PC-group state per warp, one per unresolved branch;
- after a mispredict, rebuilds the groups from `checkpoint_id` plus `taken_mask` on the redirect;
- merges groups whose PCs coincide under min-PC scheduling, so reconvergence is FET's obligation (A-32, A-36).

Applied to the schema on 2026-10-02 (custom-cuda-core `3543276`): the port and payload tables below follow it, rechecked against the schema on 2026-11-04 (AR). One gap came out of applying it: a correctly predicted branch had no way to free its checkpoint, since FET heard only of mispredicts (Q-52, OOE review A-56). `ccv_ooe_fet_ckpt_free` closed it (A-56, A-58).

Drafted 2026-09-27 from the repository at Stage 3. Everything under **Scope and ports** is generated from `schema/interfaces.json` and the parameter packages, so it is settled; **Internals** is not drafted and belongs to the block's Stage 4 session.

## Scope and ports

**In**

| Channel | From | Rate | Bits per slot | Wires | What it carries |
| --- | --- | --- | --- | --- | --- |
| `ccv_ooe_fet_redirect` | OOE | 1 | 114 | 118 | A mispredicted branch: the warp, its tier-1 stream, the branch's checkpoint, the lanes that took it, the target PC, and a fetch epoch so FET can discard in-flight fetches from the wrong path. The same channel carries OOE's epoch-only notices and rewind beats, marked by six one-bit fields (`epoch_only`, `rewind`, `rewind_held`, `held_long`, `own_pc`, `stay`). Fixed latency: FET applies it the cycle it lands (A-58, A-60). |
| `ccv_ooe_fet_ckpt_free` | OOE | 1 | 16 | 20 | Checkpoints freed by a correct branch resolution, one bit per tier-1 slot per checkpoint (A-56). Latency-matched with the redirect, which FET applies first in the same cycle (A-58). |
| `ccv_mlc_fet_ifill_rsp` | MLC | 1 | 1026 | 1,030 | Instruction line fill. |
| `ccv_miu_fet_itlb` | MIU | 1 | 64 | 68 | Walker returning an ITLB entry. |
| `ccv_rau_fet_launch` | RAU | 1 | 210 | 214 | A warp becoming resident: where to start, what code it may touch, which address space, which CTA slot, which tier-1 slot RAU placed it in (A-65), and its live lanes, live\_mask (TI-27 (a)). |
| `ccv_pca_fet_mig` | PCA | 1 | 1056 | 1,060 | A restored warp's divergence state back to FET: per-lane PCs, the shared upper bits, the fairness pointer and counter, and the live lanes. FET resumes fetch from them. |
| `ccv_rau_fet_mig` | RAU | 1 | 8 | 12 | The migration command to FET, the same command `ccv_rau_rcu_mig` gives RCU: which warp, which direction, and the warp's tier-1 slot (A-65). |
| `ccv_ooe_fet_decq_credit` | OOE | 4 | 7 | 41 | Decode-queue credits back to FET per tier-1 warp: tier1\_id, credit\_count (the warp's slots that left the decode queue this cycle), and released, which clears held-ahead (TI-46). Slots bound by tier1\_id. |
| `ccv_syu_fet_rel` | SYU | 1 | 37 | 41 | SYU's answer to a retired wait FET parked: warp\_id and the lanes released, whose waiting bits FET clears in the current state and every live checkpoint (TI-40). |

**Out**

| Channel | To | Rate | Bits per slot | Wires | What it carries |
| --- | --- | --- | --- | --- | --- |
| `ccv_fet_dec_instr` | DEC | 8 | 162 | 1,321 | Fetched, length-decoded, aligned instruction words, two per warp across all four tier-1 warps. |
| `ccv_fet_mlc_ifill` | MLC | 1 | 50 | 54 | Instruction cache miss straight to MLC, bypassing the D-cache. |
| `ccv_fet_miu_itlb_req` | MIU | 1 | 60 | 64 | Fetch asking the walker for a translation on an ITLB miss: the virtual page number (`CCV_W_VA` − `CCV_L_PAGE_SHIFT` bits), so no meaningless low bits can disagree with the TLB tag (A-4). |
| `ccv_fet_pca_mig` | PCA | 1 | 1056 | 1,060 | A demoted warp's divergence state, out to the parked array: each lane's PC within the warp's window, the shared upper PC bits, the fairness pointer and counter, and the live mask, sent once OOE's rewind beats have set the PCs (TI-24 (3), TI-27). |

Wires count each slot's valid, credit and stall with its payload, times the rate, plus the channel instance's wake; the trace sideband is excluded.

**Sidebands**

- **Kill:** receives the broadcast from RAU, `kill_valid` a cycle ahead of `kill_warp_mask` and `kill_epoch`, outside credits. It acks once quiesced, not merely stopped: it holds no state for the killed warps, and its last message on their behalf, on `ccv_fet_dec_instr` or `ccv_fet_pca_mig`, has landed (RA-14). `kill_ack` is a level, held with `kill_ack_epoch` equal to the `kill_epoch` it answers until the next kill clears it; a kill during the wait is answered once, with the new epoch (RA-23).
- **CSR:** a credited request/response port from CRU; the clock gate's override and thresholds are among its CSRs (Q-47).
- **Wake:** 9 inbound channel wakes, ORed into its clock gate's registered wake; it drives the wake of each channel it sends on, at least `CCV_WAKE_LAT` = 4 cycles before valid.
- **Clock:** `core_clk` ungated, gated inside by its `ccv_clk_gate`; `clk_gated` out to the checker bank under `CCV_CHECK` only.

## Payloads it drives

Each width comes from its parameter; the tier says whether it is fixed (settled), a placeholder the session sets (provisional), or an encoding never decided (preliminary).

**`ccv_fet_dec_instr`** to DEC, rate 8, 162 bits per slot (slot binding bound, binding group 2, ordering slot\_group). Fetched, length-decoded, aligned instruction words, two per warp across all four tier-1 warps. Fetch faults ride here rather than a separate path. Each carries its PC group's lane mask (`group_mask`) and FET's `fetch_epoch`, and the `final_exit` and `all_waiting` marks. On a branch, `checkpoint_id` names the checkpoint FET took for it and `pred_taken` FET's predicted direction (uniform-only first; A-42); both are don't-care on other instructions. A predicted mask replaces `pred_taken` when divergent prediction lands.

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `tier1_id` | 2 | `CCV_W_TIER1_ID` (settled) |
| `pc` | 64 | `CCV_W_VA` (settled) |
| `group_mask` | 32 | `CCV_W_LANE_MASK` (settled) |
| `fetch_epoch` | 3 | `CCV_P_W_FETCH_EPOCH` (provisional) |
| `instr` | 48 | `CCV_W_INSTR` (settled) |
| `length` | 2 | `CCV_W_ILEN` (settled) |
| `checkpoint_id` | 2 | `CCV_P_W_CKPT_ID` (provisional) |
| `pred_taken` | 1 | literal |
| `fetch_fault` | 1 | literal |
| `final_exit` | 1 | literal |
| `all_waiting` | 1 | literal |

**`ccv_fet_mlc_ifill`** to MLC, rate 1, 50 bits per slot. Instruction cache miss straight to MLC, bypassing the D-cache. Physically addressed, so no ASID (A-5).

| Field | Bits | Width from |
| --- | --- | --- |
| `req_id` | 2 | `CCV_P_W_REQ_FET_MLC` (provisional) |
| `phys_addr` | 48 | `CCV_P_W_PA` (provisional) |

**`ccv_fet_miu_itlb_req`** to MIU, rate 1, 60 bits per slot. Fetch asking the walker for a translation on an ITLB miss: the virtual page number (`CCV_W_VA` − `CCV_L_PAGE_SHIFT` bits), so no meaningless low bits can disagree with the TLB tag (A-4).

| Field | Bits | Width from |
| --- | --- | --- |
| `virtual_page` | 48 | `CCV_W_VA` (settled), `CCV_L_PAGE_SHIFT` (preliminary) |
| `asid` | 8 | `CCV_W_ASID` (settled) |

**`ccv_fet_pca_mig`** to PCA, rate 1, 1056 bits per slot. A demoted warp's divergence state, out to the parked array: each lane's PC within the warp's window, the shared upper PC bits, the fairness pointer and counter, and the live mask, sent once OOE's rewind beats have set the PCs (IS-17, TI-24 (3), TI-27). FET owns the PCs and their update logic, so they migrate from FET directly, not through RCU, which would cross two blocks and hold state it has no other reason to touch. RAU sequences this and the RCU→PCA transfer; PCA acks both halves at once on `ccv_pca_rau_mig_done`. Checkpoints never migrate: demotion squashes to the retirement boundary, so a demoted warp has no unresolved branch.

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |
| `lane_pcs` | 992 | `CCV_WARP_LANES` × `CCV_W_LANE_PC` (settled) |
| `pc_upper` | 16 | `CCV_W_PC_UPPER` (settled) |
| `fair_ptr` | 5 | `CCV_W_FAIR_PTR` (settled) |
| `fair_cnt` | 6 | `CCV_W_FAIR_CNT` (provisional) |
| `live_mask` | 32 | `CCV_W_LANE_MASK` (settled) |

## What the S1 model does today

Trace-driven in what it fetches, not in its order: FET holds each lane's PC, the live lanes and the fairness pointer and counter, and picks by min-PC and the fairness rule; each pick is checked against ccv-sim's record, made by the same rule at `CCV_FAIR_N`. The oracle still decides whether FET mispredicts, and FET fetches no wrong path. The bytes are real: fetched through its ITLB and the ifill path through MLC. A warp fetches in the binding group of the tier-1 slot RAU names on `ccv_rau_fet_launch` (A-65). This is the C++ functional stub behind the same ports (`sim/skel/kernel.cpp`); its timing is a placeholder, and the RTL replaces it at Stage 4.

**Checkpoints** (custom-cuda-core `7e841d5`, A-56 and A-58). FET holds four real checkpoints for the warp's tier-1 slot, which RAU names on ccv\_rau\_fet\_launch (A-65), and stalls fetch when all four are live. A correct resolution frees one through `ccv_ooe_fet_ckpt_free`. A redirect frees the checkpoint it restores and every younger one, and FET applies the redirect before any free that lands in the same cycle. A free for a checkpoint that is not live is refused (V-46), with no exception. On a kill (OA 436, AR 384, on TI-485's ropediv race), FET stops fetching for the killed warps at RAU's kill\_valid but keeps their slots' checkpoints. It clears a slot's checkpoints (live, taken\_order and ckpt\_of) only when OOE's epoch\_only notice for that warp lands on ccv\_ooe\_fet\_redirect. A-58 and A-60's latency-matched pairing of that channel with ccv\_ooe\_fet\_ckpt\_free lands every free OOE sent earlier first, and each applies normally. OOE sends no free for the warp after the notice (ooe\_redir masks its bits from the notice's cycle). FET holds the slot's checkpoints until the notice, so its kill\_ack follows it. The control: a FET that clears on RAU's kill must fail on the late free; `--break stale-free` is the control. The stub has no wrong path to fetch, so after a branch it will mispredict it fetches nothing until the redirect arrives.

## Internals, mechanisms, risks

**First pass, FA (2026-12-17), for AR’s review.** F1 to F12 are FA’s proposal except where a ruling is cited; a figure marked *prov.* is a placeholder FA sets and may move once measured. The contracts set before the block’s session follow F12 unchanged and bind it. Cycles are core\_clk. A *slot* is a tier-1 slot (4); FET fetches a slot’s warp in that slot’s binding group of ccv\_fet\_dec\_instr (A-65), two instructions a cycle at most.

### F1. Pipeline: a decoupled stream per slot (revised on AR 539 (1))

Each slot runs a **stream**: the group FET is fetching for, its stream PC, and a byte queue of 48 bytes *prov.* (three 16-byte chunks). Fetch is decoupled from length decode, so no loop runs through more than one stage. The four slots work side by side and share the I-cache port, the ITLB, and the MLC and MIU request ports.

| Stage | Work |
| --- | --- |
| P, pick | Only to start a stream: after a redirect (F6), a launch or restore, or a switch. P chooses lane r’s group if the fairness counter has reached CCV\_FAIR\_N, else the registered min-PC group (IS-17). The group is every live lane that is not waiting and not stopped and whose PC equals the chosen PC. P loads the stream PC and the group mask. |
| A, access | Each cycle that the queue has room for a chunk (registered occupancy 32 bytes or fewer), A reads the stream’s next 16-byte aligned chunk from the slot’s line buffer. The next chunk is the last one + 16, so A never waits on a length. A line-buffer miss goes to the I-cache (F2). |
| D, length, predecode, issue | From the queue head, D takes up to two instructions. Bits \[1:0\] of each head halfword give the length (00 32-bit; 01, 10 16-bit; 11 48-bit). The second is taken only if the first is fet\_kind none. The head advances by their bytes in the same cycle; this is the only length loop. Predecode reads the generated ops table (slots, fet\_kind; TI-836). D also does the bounds checks (F7) and a jump’s target add (F5). **Issue gate, every term registered:** (1) the slot’s decode-queue credits, with a return landing this cycle added, cover the slots D would issue; an oversize instruction issues only from full credits and borrows (TI-46’s signed counter), and a held-ahead warp never borrows (F15 (14)(a), (b)); (2) a link credit is held for the slot’s binding group of ccv\_fet\_dec\_instr; (3) a checkpoint is free if D holds a branch (if none is, D issues up to the branch and holds it); (4) the stream is not held (F8). |
| U, update and send | The group’s lanes take the new stream PC, or the jump target. A branch writes its checkpoint (F4). U sets the marks: final\_exit; hold or idle; the converged chwidth; on a fault, the VA bits (F7). Credits were deducted at D, the issue cycle (F14 (2)). ccv\_fet\_dec\_instr leaves from flops at the end of U. |

**Sticky group.** A stream keeps running until one of these happens: (1) the registered min-PC lane, or the fairness override, names a lane outside the group (a forward jump past another group does this); (2) the group stops (ret, exit, a wait, a fault). **Merge:** D compares each instruction’s start PC with the registered *merge PC*, the minimum PC over live lanes outside the group, which comes from the same tree with the group’s lanes masked. D ends its issue at a match, and in the next cycle U widens the group mask to take those lanes. A stale merge PC can only miss a merge, which costs reconvergence, not correctness: the passed lanes become the min-PC group and catch up.

**Fairness (AR 543 (1); CCV\_FAIR\_N; ccv-sim’s -fairness at the pinned snapshot, which FET follows).**

- A *pick* is one issued instruction, so D’s pair is two picks.
- Lane r is the first lane at or after the pointer that is live, not waiting and not stopped.
- A pick whose group includes r restarts the counter (CCV\_W\_FAIR\_CNT), and the pointer (CCV\_W\_FAIR\_PTR) moves to r + 1, mod 32. r is recomputed at each pick as the first live, not-waiting, not-stopped lane at or after the pointer, which is IS-17’s “next live lane that is not waiting” and ccv-sim’s rule (F14 (6)). Any path counts: min-PC, a merge, a redirect pick or the override.
- Any other pick adds one to the counter. The pick that would bring the counter to CCV\_FAIR\_N is r’s group instead, and it restarts the counter: N − 1 picks without r, then r, as ccv-sim counts (F15 (19)).
- A switch never clears the counter. Otherwise min-PC switches among groups without r could starve r.
- D stops its pair after the first instruction when that instruction brings the counter to CCV\_FAIR\_N − 1, so the next pick can go to r’s group (F15 (19)).
- After the override, the min-PC lane lies outside r’s group, so the stream switches back, as ccv-sim returns to min-PC at the next pick.
- The counter and pointer migrate with the warp.
- **Assertion (M0, AR 543 (2)):** every eligible lane’s group issues within CCV\_WARP\_LANES x CCV\_FAIR\_N of the warp’s picks.

**Rates.** A stream issues every cycle in which its queue holds its next instructions. That is up to two instructions a cycle (CCV\_FETCH\_PER\_WARP), about 8 to 12 bytes, against A’s 16. Costs, all *prov.*:

- A switch costs two cycles (P and A) before the new group’s first D. When the trigger is registered a cycle early (the fairness count), FA overlaps P with the old stream’s last D, so that switch costs one.
- A taken jump costs one cycle: the target goes from D’s flop into A’s address the next cycle.
- A line-buffer miss that hits the I-cache costs two more (F2).
- A new stream’s first instruction leaves at the end of P + 3 on a line-buffer hit (A at P+1, D at P+2, U at P+3), and at the end of P + 5 on an I-cache hit (A1 to A3 at P+1 to P+3, D at P+4, U at P+5). A redirect’s P is t+1, a launch’s t+1 and a restore’s t+2, which gives F12’s t+4, t+6 and t+7 (F14 (4)).

**Port load (AR 543 (7)).** Measured on the 74 oracle kernels at the pinned snapshot (5,532 warp instructions):

- An instruction averages 3.25 bytes.
- 14.3% of instructions are taken jumps or branches, and only 4% of their targets leave the line (10% leave the half-line).

A slot streaming two instructions a cycle uses 6.5 bytes a cycle. That is a new line every 19.7 cycles in sequence, plus 0.011 lines a cycle for targets off the line: 0.062 lines a cycle. Four slots at two cycles a line hold the port 4 x 2 x 0.062 = **50%** at FET’s peak of 8 instructions a cycle. DEC emits at most 6 uops a cycle, which caps sustained fetch at 6 instructions a cycle and the port at about **37%**. FA’s 40% in FA-13 stands, but its “a line every 10 cycles” did not, and AR’s 80% assumes that figure. Fills add 2 cycles a miss, and a switch adds a line read when its group’s line is not the buffer’s.

The corpus is small kernels, so real code leaves the line more often. FET keeps one port in v1. The model counts port-lost cycles and carries a knob for two banks interleaved by line address, each 1RW, within MACRO-1. FA prices the knob against those stalls on the larger kernels before RTL.

### F2. I-cache, line buffers and fills (revised on AR 539 (2), within MACRO-1)

- **Array.** 16 KiB *prov.*, 4-way, 128-byte lines (the MLC fill’s 1,024 data bits), 32 sets. It is virtually indexed and physically tagged; the index, VA\[11:7\], lies inside the 64 KiB page offset, so there is no alias.
  - Data: four ccv\_common\_sram\_1rw instances of 4 KiB, each 256 words of 128 data bits plus 9 SECDED check bits (MACRO-1’s widest word, 137 bits), with one port each. A way’s line is eight 128-bit words, two in each bank, at word address {set 5, way 2, half 1}. Reading half a line takes all four banks: 512 bits.
  - Tags: 32 sets x 4 ways x (PA\[47:12\] 36, valid, parity) = 32 words of 152 bits, 608 B, in a ccv\_common\_rf\_1r1w *prov.* This is near MACRO-1’s 512 B minimum, so it carries the 20% size penalty; 4,864 flops are the alternative.
  - Tree pseudo-LRU: 3 bits a set, in flops.
  - SRAM carries SECDED, so the per-64-bit parity is dropped.
- **Read, tag then data, the ITLB beside the tags.**
  - A1: the slot’s line-buffer miss wins the port; the tag RF read and the ITLB lookup.
  - A2: tag compare and the hit way; the SRAM read of the half that holds the chunk, from flopped addresses; rdata is flopped at the end of A2 (style guide, SRAM pipeline).
  - A3: the chunk goes from the rdata flop into the byte queue, and the half into the line buffer, speculatively. The syndrome is computed beside this and flopped. The SRAM reads the other half.
  - A4: the second half enters the line buffer.
  - D runs the cycle after A3, so a line-buffer miss that hits the I-cache costs two cycles more than a line-buffer hit.
  - A nonzero syndrome, single or double, drops the line buffer and the queue bytes taken from it, rewinds the stream to that chunk, and invalidates the line, which is refetched from MLC as a miss. There is no correction in the read path. It is never a fault.
  - The SRAM is busy two cycles a request, so the port serves a line every two cycles; the next request’s A1 overlaps A3.
- **Arbitration, in order:** (1) a fill’s write; (2) a redirected slot’s first request; (3) round-robin over the slots. A read that loses the SRAM to a fill retries the next cycle.
- **Fill.** One fill is outstanding a slot (CCV\_P\_W\_REQ\_FET\_MLC; 4 in all) on ccv\_fet\_mlc\_ifill, carrying the line’s PA. A miss to a line already being filled for another slot waits for that fill; it is one compare against the four fill tags, with no second request.
  - The fill lands in a receiver flop at t. At t+1 it writes half 0 to all four banks and the tag RF; at t+2 it writes half 1. The SECDED encode runs from the receiver flop.
  - The requesting slot’s line buffer and queue load straight from the receiver flop at t+1, so the slot’s D is at t+2 (fill to use: 2 cycles).
  - The slot waits for its fill; the other slots go on. Generation (AR 545 (4)(i)): each slot has a generation bit that flips at every launch or restore into the slot, and FET’s fill and walk tracking flops hold the requesting slot and its generation, so no channel field is needed. A return with a stale generation still installs in the I-cache (physically tagged) or the ITLB (ASID-tagged), but it never loads the slot’s line buffer or queue.
- **Line buffer, per slot.** 1,024 data bits, the line’s VA tag (VA\[23:7\], 17 bits inside the warp’s image block) and a valid bit.
  - A hit needs no ITLB lookup: a line lies in one page, whose execute right was checked when the line loaded. code\_bounds is still checked per instruction (F7).
  - On a redirect the line buffer is kept, and the target hits if its line matches the tag.
  - On its slot’s fill it is overwritten from the fill.
  - On a launch, a restore or an invalidate it is cleared.
  - An instruction across a line end needs no straddle hold: the old line’s last chunk is already in the byte queue when the next line loads.
- **Prefetch.** No next-line prefetch in v1 *prov.*; FA measures miss stalls first.

### F3. ITLB (revised on AR 539 (9))

- 8 entries *prov.*, within the schema’s 4 to 8, fully associative.
  - Tag: {ASID 8, VPN VA\[47:16\] 32}.
  - Entry: {PPN 32, execute 1} (FA to MA, FA-4).
  - With valid and parity, 75 bits.
  - CCV\_L\_W\_ITLB\_ENTRY is 64 (preliminary); TI is asked in FA-10.
  - Under the cap an image spans at most 256 pages. FA sizes the ITLB from the kernels’ code footprints.
- The ITLB is looked up in A1, and only on a line-buffer miss.
- One walk is outstanding (MA, FA-4) on ccv\_fet\_miu\_itlb\_req. The slot that missed waits; others that hit go on. A walk takes about 30 cycles from the walker’s cache and about 110 from MLC (MA).
- execute = 0 is F-FETCH at the instruction’s PC (F7); MA’s walker returns no fault of its own.
- Replacement is round-robin *prov.* A parity error invalidates the entry and walks again.

### F4. Divergence state and checkpoints (revised on AR 539 (3), (4))

**Per slot, in flops:** 937 bits, 3,748 over four slots, plus the stream (F10):

- lane PCs: 32 x CCV\_W\_LANE\_PC (23 under the cap), 736
- the warp’s block: CCV\_W\_PC\_UPPER, 24
- live 32, waiting 32, long 32, timed 32 (F8), stopped 32 (F5)
- fairness: pointer 5 and counter 6
- held-ahead 1
- credit counter 5, signed

**Per warp\_id, in flops:**

- the fetch epoch, 3 bits (F6)
- the parked bit, 1

**Checkpoints.** 6 a slot, 24 in all, with 8 checkpoint ids a slot: ids 0 to 5 have storage and take branches and rets; ids 6 and 7 are jump ids with no storage (F15 (5); DA rev 172, AR 632, FA register rev 252). They are partitioned by slot (checkpoint\_id is per tier-1 slot, 3 bits, and ckpt\_free’s bit is tier1\_id x 8 + id), so no slot’s branches can take another slot’s (AR 545 (1)), in flops (AR 375’s baseline), restored bit for bit (AR 529 (1)).

- A checkpoint holds the slot’s state as of the branch’s fetch, before its group advances: 911 bits a checkpoint, 21,864 in all at 24 (14,576 at the earlier 16).
  - lane PCs 736, live 32, fairness 11, long 32, timed 32
  - **stopped 32 and held-ahead 1** (AR 539 (4))
  - the branch’s group mask 32, its ilen 2, and the relative bit 1 (F7)
- Its waiting bits (16 x 32) are flops apart from it, because a SYU release clears them in every live checkpoint at once.
- **Why not a register file.**
  - In one cycle each of the four slots’ D can issue a branch (one a slot: the second instruction follows only a fet\_kind none). A ccv\_common\_rf\_1r1w takes one write a cycle.
  - Per-slot register files (4 words) fall below MACRO-1’s 512 B minimum.
  - A 911-bit word is over the 256-bit limit, so it would take four instances anyway.
  - Flops restore a cycle sooner.
  - Each checkpoint is written as one unit under one enable, so its clock gate is wide and idle most cycles.
- A cheaper per-lane form, such as storing only what changed since the branch, is open: FA measures groups per warp at each branch first. That is a grilling question to AR.

**A redirect for checkpoint c with taken\_mask t:**

- lanes in c’s group and t go to target\_pc;
- lanes in the group and not t go to the branch’s PC + bytes(ilen), or to the branch’s own PC under stay (a ret, AR-24 (b));
- every other lane takes c’s PC.

live, fairness, long, timed, stopped and held-ahead come from c; waiting comes from c’s flops, as releases have cleared them since. The epoch is the redirect’s fetch\_epoch (F6). c and every younger checkpoint free (A-58).

A stopped bit set by a younger ret is lost with the wrong path, which is right because that ret was not on the path. One set by an older ret is kept, because its redirect is still to come.

**Demotion, in order (AR 545 (3), (4); the REWIND rules on ccv\_ooe\_fet\_redirect):**

1. On the demotion’s epoch notice, the slot’s stream stops. A and D empty. No credit is restored: A holds none, and what D issued leaves through U with the old epoch, and OOE walks or drops it (F14 (2), (3)).
2. Each rewind beat sets its lanes’ PCs. A rewind\_held lane takes its PC less held\_long’s length.
3. Once direction 0 of ccv\_rau\_fet\_mig has landed and the warp’s credits are full, FET moves every lane that waits on a nanowait or mwait back to its wait: the PC less 2 or 4, by its long bit. The restored lane then re-runs the wait, and CRU keeps the earlier deadline (AR 535). FET holds no deadline: a lane whose waiting bit ccv\_syu\_fet\_rel has already cleared is not moved back (F8, SYU’s release at FET; FI-5 (2)), and otherwise the re-run wait finds the fired deadline and is released at once (AR 545 (3), SA to confirm). A barrier waiter is left as it is, because RAU restores it only after SYU’s ready.
4. FET clears the warp’s stopped, held-ahead, waiting, long and timed bits. A stopped lane is live and still behind its ret, so its rewind beat brings it back to the ret, which is fetched again. An exited lane leaves through live, which is in the payload, so nothing is lost.
5. FET frees the slot’s four checkpoints. No ckpt\_free for the old warp may land after this (OA 689 confirms; FET asserts it, so no epoch field rides ckpt\_free).
6. FET sends ccv\_fet\_pca\_mig’s beats, one a cycle as credits allow. The payload holds lane\_pcs, pc\_upper, fair\_ptr, fair\_cnt and live\_mask, 808 bits in four beats; the timed mask of FA-12 is withdrawn (FA-18).
7. The slot then takes a launch, and its generation flips.

### F5. Prediction, v1

- jump (unguarded BRA, C\_BRA, CALL; TI-836): predicted taken at D. Target = PC + bytes(ilen) + 2 x offset in the lane-PC width; a carry out is F-FETCH at the target (F7). An unguarded jump cannot mispredict. Superseded by F15 (5) (OA 702) and F17 (7): every jump takes a checkpoint, with pred\_taken 1, and DEC sends it with sched\_attr.branch = 1, so OOE resolves it taken and frees the checkpoint. The older rule, that a jump with an immediate target (BRA, C\_BRA, CALL) took none, was AR 543 (4) (OA 688: OOE takes a jump as always taken, pc + 2 x imm, from its own ccv\_op\_attr decode, and CALL’s link is independent of it; TI makes the ops.json attribute, FA-15). A jump without a checkpoint comes back only through a PF row (F17 (7)). Nothing after a jump issues in its cycle, and the target reaches A the next cycle: a one-cycle bubble.
- branch (guarded direct): predicted not-taken, uniform (A-42). The group goes on at the fall-through, on the wrong path if the prediction is wrong.
- ret: pred\_taken 0, and the group’s lanes are marked *stopped*. They leave the pick until the redirect for that ret lands, so FET fetches nothing behind a ret; other groups go on.
- exit: the group’s lanes leave the live mask (existing).
- The stub predicts every branch not-taken, so each jump mispredicts there today. FA owes the S1 gain of F5 against the stub (CCV\_FET\_PERFECT bounds it).

### F6. Redirect, epochs and the wrong path (revised on AR 539 (5))

- **Epoch (A-70, A-74).** OOE alone advances a warp’s fetch epoch. FET keeps 3 bits per warp\_id (32 x 3 flops), which it:
  - takes from each redirect’s fetch\_epoch and from each epoch notice (epoch\_only = 1, sent on a demotion or a kill);
  - stamps on every instruction it fetches;
  - never resets, at a launch or anywhere else.

  An epoch notice changes only that flop: it restores nothing and frees nothing, because the demotion and kill paths do that.
- **Timeline.** ccv\_ooe\_fet\_redirect lands at cycle t in a receiver flop (fixed latency, at most one a cycle, A-6, A-58).
  - t+1: the 8-bit block compare on target\_pc (F7). Checkpoint c is read (a 4:1 mux of flops) and the new lane PCs are formed.
  - t+1, the redirect pick: the lower of target\_pc and the fall-through, of whichever sides have lanes (one 23-bit compare). The registered min-PC tree is two cycles stale here, so the pick does not use it.
  - t+2: the state is written; the stream starts at the picked PC (this cycle is P) and A reads the line buffer.
  - t+3: D. t+4: U.

  So the first corrected instruction leaves FET at the end of t+4 on a line-buffer hit, and at the end of t+6 on an I-cache hit *prov.* A ckpt\_free landing with the redirect applies after it (A-58).
- **The wrong path.** FET fetches past a guarded branch on the not-taken path.
  - At t+1 the redirect empties the slot’s queue and its A and D stages, and D does not issue at t+1. The instruction in U at t+1, issued at t under the old epoch, still leaves, and OOE drops it and returns its credit (F13). No counter is restored (F14 (2), (3)).
  - What U has already sent carries the old epoch; OOE drops it and returns its credits (OA 677).

### F7. Faults and bounds (IS-29 approved, AR 534; OA 681-682)

- **Image block.** PC\[47:CCV\_W\_CODE\_IMAGE\] is loaded from start\_pc at launch. Every address FET will fetch stays in it, checked two ways:
  - an 8-bit compare of a redirect address in the cycle after its receiver flop;
  - the carry out of the 23-bit lane-PC adder at D, for FET’s own adds.

  An address out of the block is F-FETCH at that address. OOE keeps no carry flag.
- **code\_bounds.** Each issued instruction’s start page and end page (start + bytes(ilen) - 1) are checked against its two VPNs, an 8-bit page-index compare each under the cap. Out of bounds is F-FETCH at the instruction’s PC, a straddle included (AR 534 (2)).
- **ITLB.** execute = 0 is F-FETCH.
- **How a fault travels.** The fault rides the slot: fetch\_fault set, pc = VA\[31:0\], instr\[15:0\] = VA\[47:32\], zero above bit 47. On a wrapped relative target, FET corrects the window by one from the checkpoint’s relative bit (OA 682). The group fetches nothing after its fault. The host reads the full address from the fault’s address field, CCV\_W\_VA wide (AR 539 (9)).

### F8. Waits (TI-40, TI-46, TI-836; AR 529 (3), AR 539 (8))

- **bar\_wait.**
  - A converged wait holds: the hold mark, held-ahead, r = 2.
  - A diverged one parks (existing).
- **timed\_wait (nanowait, mwait).**
  - It always parks and never holds. It sets waiting and **timed** for the group’s lanes.
  - It is released only by ccv\_syu\_fet\_rel. SYU answers a nanowait with rs = 0 at once. An mwait with rs = 0 waits up to CCV\_MWAIT\_BOUND, 65,536 cycles (AR 539 (8)).
- **The timed bit** is per lane. It is in the slot’s state and in the checkpoints. It is not in the migration payload: at a demotion FET moves timed waiters back to their wait instead, and the payload stays 808 bits (F4, Demotion; AR 545 (3); FA-18 withdraws FA-12’s mask). RAU keys its restore on a per-warp timed-only bit (no lane waits at a barrier) on the idle mark at demotion, which FET computes as waiting & \~timed = 0 over the live lanes, at the wait that leaves every live lane waiting (WA 202-203; SA-13). Set, RAU restores on CRU’s lead or an mwake alone; clear, on SYU’s ready. FA-14 asks TI for the field. A timed wait carries the idle mark like any wait; OOE starts the demotion timer at its retire, with no rename hold (OA 689, FA-17 (1)).
- **A guarded timed wait.** FET cannot see the guard, because predicates resolve in RCU, so it parks the whole group. SYU receives the retired wait with guard\_mask on ccv\_ooe\_syu\_bar, which already covers kinds 4 and 5 (OA 686), and releases the guard-false lanes at once; when the guard is false on every lane, that is the whole group. SA to confirm (FA-12).
- **The long bit** gives the demotion rewind a wait’s length (existing).
- **Direction 0’s credit wait** is bounded by CCV\_FET\_MIG\_WAIT\_BOUND, which belongs in params (FA-10 to TI).
- **SYU’s release at FET (re:SA-8, FA).**
  - *Several waits a warp.* Waiting is a bit per lane, so one warp may have diverged groups parked at different barrier ids, and at a barrier and a timed wait, at once. FET keeps no barrier id or wait kind beyond the timed bit (for the demotion rewind): those are SYU’s.
  - *Every cycle, never refused.* FET takes one ccv\_syu\_fet\_rel a cycle with no backpressure. From its receiver flop it clears the named lanes’ waiting bits in the current state of the slot holding warp\_id and in every live checkpoint of that slot (a checkpoint older than the wait already has them clear).
  - *No release before the park.* SYU answers only a retired wait, and FET set the waiting bit when it fetched that wait, so the park always precedes its release. A held (converged) wait is never parked and is answered on ccv\_syu\_ooe\_rel, not here. FET asserts that a release names only waiting lanes of a resident warp not in a demotion (the stub’s check, kernel.cpp class Fet).
  - *During a demotion.* FET applies a release that lands before step 3 of the demotion (F4), so a timed lane SYU has answered is not rewound. One that lands after step 3, or after the warp has left, is dropped and binned (rel\_after\_demotion). Nothing is lost: no waiting state migrates (step 4 clears it), a barrier waiter’s PC is already past its wait and RAU restores it only on SYU’s ready (op 2 on ccv\_syu\_rau\_ready, SA-13), and SYU has already counted a lane it released. The only cost is a timed lane answered in that window: it is rewound and re-runs its wait once, a late wake the ISA allows (SA-3).
  - *PF-44’s converged hold* is built in both hosts today: FET marks all\_waiting and fetches at most CCV\_P\_HELD\_AHEAD slots past it; OOE holds rename, reports the retired wait with held set on ccv\_ooe\_syu\_bar, and lifts the hold on ccv\_syu\_ooe\_rel. FI’s model keeps it from M0, so SYU sees held from its first model run.

### F9. Invalidate (Q-60; TI-838, final by AR 529 (4))

On ccv\_cru\_fet\_inval, with launch closed, FET:

- flash-clears every I-cache valid bit (the tag RF’s valid column, rewritten over 32 cycles *prov.*, or kept in flops) and every ITLB entry;
- clears the four line buffers and byte queues;
- poisons every fill and walk outstanding, whose responses are dropped on landing.

FET answers on ccv\_fet\_cru\_inval\_done, from a flop, once no fill or walk issued before the clear can install. Instructions already sent need not drain; nothing is squashed.

**Kill (AR 480; AR 545 (6), (7)).** kill\_valid lands in a receiver flop at t.

- kill\_valid lands at t and kill\_warp\_mask a cycle later, at t+1 (schema), and FET flops both before use. At t+1, on the kill\_valid flop alone, D issues nothing in any slot. At t+2, with the mask flopped, FET empties the killed warps’ streams (U suppressed for them), clears their parked bits, and flips the generation of each slot they held. Unkilled slots issue again at t+2. FET keeps a killed slot’s checkpoints until OOE’s epoch\_only notice for that warp lands, and clears them then (the Checkpoints contract: OA 436, AR 384, control stale-free). FA withdraws the earlier free at t+1 (F14 (1)).
- The ack leaves from a flop the cycle after both the stream clear (t+2) and every killed warp’s epoch notice have happened, so it follows OOE’s notice as the Checkpoints contract requires. FET’s bound is CCV\_FET\_KILL\_ACK\_BOUND, which TI publishes (FA-19); it joins CCV\_RAU\_KILL\_LIMIT’s maximum as OOE’s does.
- Fills and walks in flight finish after the ack. The generation bit keeps them out of any relaunched slot, so the ack never waits on a miss.

**Slot reuse after an exit (AR 545 (7)).** A launch names the slot only after RAU has seen the exit retire. FET asserts CCV\_LAT\_FET\_SLOT\_SLACK’s promise, that the old warp’s last ckpt\_free and credit have landed. The fairness counter and pointer take the launch’s values, and the per-warp\_id epoch is untouched (A-70).

### F10. Structures (no budget, FA-7)

| Structure | Size | Form |
| --- | --- | --- |
| Divergence state | 4 x 937 | flops |
| Stream: stream PC 23, group mask 32, merge PC 23, byte queue 48 B with head and count | 4 x about 470 | flops |
| Epoch and parked bit, per warp\_id | 32 x 4 | flops |
| Checkpoints | 16 x 911 | flops |
| Checkpoint waiting bits | 16 x 32 | flops |
| Line buffers | 4 x (1,024 + VA tag 17 + valid) | flops |
| Fill receiver | 1,024 + PA tag + slot | flops |
| I-cache data | 4 x 256 x 137 (4 KiB data each) | ccv\_common\_sram\_1rw |
| I-cache tags | 32 x 152 | ccv\_common\_rf\_1r1w *prov.* |
| Pseudo-LRU | 32 x 3 | flops |
| ITLB | 8 x 75 | flops (CAM) |
| Fill and walk tracking | 4 fills, 1 walk | flops |

### F11. Where NGD bites

- **Min-PC** over 32 lanes of 23 bits: about 40 NGD, registered over two stages (IS-17). The first stage takes the minimum of each 8 lanes, about 20 NGD. The second takes the last 4:1 and the argmin’s lane, about 20. The merge PC comes from the same tree, with the group’s lanes masked.
- **The group mask:** 32 equality compares of 23 bits, about 7 NGD, then a fanout of 32 (an inverter tree).
- **D:** the head’s 16:1 halfword select from the queue (about 5 NGD), two lengths (about 6) and the head advance (about 4): about 15 in all. The jump’s 23-bit target add runs beside the length logic, about 10 after the select. The issue gate is a few NGD of registered terms.
- **A1:** the ITLB CAM (8 entries) and the tag RF’s read data meet in the tag compare and way select, about 14 NGD *prov.*
- **A2:** the SRAM read alone, from flopped addresses to the rdata flop. That is under the style guide’s 18.1 NGD at 128 x 512, since these are 256-word arrays.
- **A3:** the SECDED syndrome on the rdata flop, 15.4 NGD, flopped; the chunk is used speculatively beside it.

### F12. What the cycle model counts

**Per slot, each cycle, one stall reason, the first that holds:**

1. kill or migration
2. redirect bubble
3. switch bubble
4. taken-jump bubble
5. no group (every live lane waiting, stopped or parked)
6. held-ahead
7. queue empty, by cause: I-cache port lost, I-cache read, I-cache miss with the fill outstanding, ITLB walk
8. decode-queue credits
9. link credits (DEC backpressure)
10. checkpoint full
11. fault stop

**Per kernel:**

- line-buffer hit rate; I-cache and ITLB miss rates
- mispredicts by fet\_kind
- instructions per issuing cycle
- stream length between switches; merges; fairness overrides
- **Restore to first instruction sent** (FET’s term of the restore path, AR 545 (5), not PF-57’s figure, which ends at a grid’s first launch): the last beat of ccv\_pca\_fet\_mig lands at t; the state is written at t+1; the restored counter is CCV\_FAIR\_N (ccv\_fet\_pca\_mig’s doc), so the first pick is lane r’s group and needs no tree, and P runs at t+2; the first instruction leaves at the end of t+7 on an I-cache hit *prov.*
- **Launch to first fetch** (PF-57): ccv\_rau\_fet\_launch lands at t; P runs at t+1, since every lane is at start\_pc and needs no tree; A1 to A3 run at t+2 to t+4; D at t+5; the first instruction leaves at the end of t+6 on an I-cache hit *prov.*

* miss-stall cycles in which another group of the slot’s warp could have issued: over 1% opens AR’s PF row for switch-on-miss (AR 543 (5))
* the kernel’s cycles against ccv-sim’s, reported but not gated: over 1% on any kernel is a PF row (AR 543 (2))
* I-cache port-lost cycles, with the two-bank knob on and off (AR 543 (7))

### F13. Same-cycle rules, credits and the M0 bar (grilling round 4: FA-22, AR 549)

**Same-cycle priority in a slot** (FA-22 (1), OA 692; the order is *prov.*, FA’s, until M0’s pairing tests confirm it): kill, then demotion, then redirect, then launch or restore, then fill return, then issue. A redirect in a kill’s cycle is dropped, since the kill bumps the epoch. After a demotion’s epoch notice OOE sends no redirect with the old epoch; the rewind beats, which carry the new epoch, do follow the notice. After a kill’s notice OOE sends nothing for the warp until it is relaunched (OA 692). FET asserts both.

**Credits at a redirect** (AR 549 (2)). A pair issued in the cycle a redirect lands carries the old epoch. OOE drops every stale uop **and returns its credit** (OA 686); a drop that returned none would leak a decode-queue entry for good. FET restores no counter at a redirect. Its counters move only on issue and on OOE’s credit return, and DEC returns nothing.

- **Credit conservation (assertion):** every warp’s counters are back at full whenever the warp is idle with nothing in flight. This is the same condition the demotion uses to send ccv\_fet\_pca\_mig (F4).

**The M0 bar for FI** (AR 543, AR 549 (3)). Every item is gated, and every assertion and microtest has a negative control that must fail.

1. Every kernel passes in both hosts, the SV-hosted top included, with the oracle’s per-lane checks and its coverage bins.
2. Directed microtests check each stated latency exactly, with the values corrected at rev 145 to F16 (3), (10) and (13) (FI-24): taken jump 1, switch 2, line-buffer miss that hits +4, redirect t+4 on a line-buffer hit and t+8 on an I-cache hit, launch t+8 and restore t+9 (t is the last beat, F16 (14)), and the kill ack against CCV\_FET\_KILL\_ACK\_BOUND. **These are FET’s own stage counts, not params** (FI-24, ruled at rev 145). They live in one named table in the model (fet\_core.h), which the unit tests and the live checks both read. Where a figure depends on CCV\_FET\_ICACHE\_LINE\_ACCESSES, the table derives it from that param. The kill ack’s bound is a param, and both the block and the tests read it. No LAT or HOP moves a stage count, because fet\_test drives FET’s ports directly. **FET checks each latency live, in every run in both hosts.** When an event’s first instruction leaves with nothing holding it back (no credit wait, no port loss, no miss, no other warp’s pick), FET checks the gap against the table and bins lat\_\<name>. The kernels in the SV-hosted top run the same checks, and the bins show which latencies each host reached. Each check has a negative control in fet\_test. In the RTL the same checks join F16 (8)’s checker, under CCV\_CHECK.
3. The assertions:
   - the fairness bound (F2);
   - credit conservation;
   - no lane in two beats of one demotion;
   - no ckpt\_free, and no old-epoch redirect, after a warp’s epoch notice, and nothing at all after a kill’s notice until relaunch;
   - a stale-generation fill never loads a slot.
4. Every pairing in the priority list that can share a cycle is hit by a directed test or a coverage bin: a kill with each of the others, a redirect with a launch, and a fill return with a relaunch under the generation bit.

Reported, not gated: cycles against ccv-sim, and S1 against the stub. Over 1% opens a PF row.

**Knobs and params** (AR 549 (4)).

- Model-only knobs, set by environment: CCV\_FET\_PERFECT (no I-cache or ITLB miss, no port loss) and CCV\_FET\_ICACHE\_BANKS (1 or 2). Each defaults to the built design and stays out of every reported run but its own experiment. A knob that wins becomes a param through a PF row; it never stays a knob.
- Params, TI’s: the I-cache’s size, ways and line; ITLB entries; checkpoints a slot (4); CCV\_FAIR\_N; the 48-byte byte queue.

**Latency from MIU** (AR 549 (5)). FET assumes no fill or walk latency. The model takes whatever its MIU returns. Every reported figure names that MIU, the stub or MI’s model, and sizing is redone on MI’s model once it passes M0.

**Sizing** (AR 549 (6)). There is no separate miss-rate target; the bar is the S1 bar (DA 114/115).

- Reported for S1, cm32 and cm128, with misses per kilo-instruction and port-lost cycles beside it.
- Run on the 74 oracle kernels, the GEMM sweep, S1 and both coremarks.
- One synthetic stress kernel, with a loop body over 32 KiB, shows the miss path’s behaviour. It does not size anything. Daniel wants the core credible for general-purpose code, whose footprints the GPU kernels never reach.

**Checkpoints** (AR 549 (7)). The full form, 16 × 911 = 14,576 bits in flops, stands for v1.

- FA measures, from ccv-sim records, how many lanes change between a checkpoint and its restore. A delta form goes to a PF row only if it saves over half those flops at no latency cost.
- FA also prices the same bits as an RF macro, once Daniel sets the flop-to-SRAM-bit ratio AR asked him for. Until then the flop form stands. Priced (AR 565: a flop is 3 register-file bits). Four per-slot register files do not fit MACRO-1: a slot’s 4 × 911 bits is 456 B, under the 512 B least, and the 256-bit width cap splits it four ways. The form that fits is one shared array of four ccv\_common\_rf\_1r1w instances, 16 words × 256 bits each, 512 B apiece, with 113 bits of padding a word: 16,384 register-file bits, against 14,576 flops, which are 43,728 at the ratio, about 37% of the flop form’s area. The read fits: the redirect’s checkpoint\_id, one redirect a cycle, addresses the file at t from its receiver flop, and the word is on rdata at t+1, where the flop form’s 4:1 mux delivers it, so no cycle is added if rdata’s path into the lane-PC write meets its NGD budget. The waiting bits stay in flops (SYU’s release clears them in every checkpoint at once). Access does not fit: the file has one write port, and each of the four slots may write a checkpoint at U in the same cycle, so arbitrating to one write a cycle stalls a losing branch at D. So the flop form stands for v1 until FA measures that stall on S1 with FI’s model (a model knob, one checkpoint write a cycle) against Daniel’s S1 bar. The register file goes to a PF row only if the loss is within the bar and rdata’s path meets the NGD rules.

### F14. Cycle-model rules (FA’s gap check, FA-23)

An independent read of this tab, as the model’s author would make it, found where a model would have to guess. FA settles the FET internals here. Items marked *FA-23* also touch another block and are in round 5 with AR, OA and TI. Where earlier text disagrees, this section wins.

1. **Kill** (*FA-23 (1)*). kill\_valid lands at t and kill\_warp\_mask at t+1.
   - t+1: on the kill\_valid flop, D issues in no slot.
   - t+2: on the mask flop, the killed warps’ streams empty and U is suppressed for them. Their parked bits clear and their slots’ generations flip. Unkilled slots issue again.
   - Checkpoints stay until OOE’s epoch\_only notice for the warp lands, as the Checkpoints contract (OA 436, AR 384) has it. A ckpt\_free that lands before the notice applies normally; it was sent earlier, and the channels are latency-matched.
   - At the notice FET clears the slot’s checkpoints, and sets the warp’s decode-queue counter to full. No credit returns for the warp after its kill notice (OA 694 confirms), and FET asserts it.
   - The ack is a flop, set the cycle after both the t+2 clear and the last killed warp’s notice. CCV\_FET\_KILL\_ACK\_BOUND becomes OOE’s notice bound + lat(ccv\_ooe\_fet\_redirect) + 1, replacing FA-19’s form (AR 553 (1)). OA 694 has asked TI to name the notice bound; TI publishes both.
   - FET tells a kill’s notice from a demotion’s by its held kill mask: a notice for a warp in the mask is the kill’s.
2. **Credits are deducted at D**, the issue cycle, into the counter flop, which D reads the next cycle. So D never sees a stale count. Nothing ahead of D holds credit, and everything D issued is sent: U is never squashed. No path restores a counter. Credits come back only on OOE’s return, and FET asserts conservation (F13).
3. **Epoch.** fetch\_epoch is stamped at D from the warp’s epoch flop, which a redirect or a notice writes the cycle it lands (t). An instruction D issued at t carries the old epoch, leaves from U at t+1, and OOE drops it and returns its credit. D issues nothing at t+1. A wrong-path instruction can never carry the new epoch. (*FA-23 (2)*: OA 694 confirms the one stale instruction per redirect against its model, and AR 553 has no objection.)
4. **Stages.** P is one cycle. Then A, a line-buffer read, takes one cycle, or A1 to A3 take three on an I-cache read. Then D, then U, which leaves from flops at its end.
   - A switch: the trigger is evaluated at D in cycle d, from flops. P runs at d+1, and the new stream’s D at d+3 on a line-buffer hit, so 2 cycles issue nothing.
   - A taken jump: D at d sends the target to A at d+1, and D at d+2 (1 bubble).
   - Rates are counted from D to D.
5. **Switch mechanics.**
   - The min-PC tree is combinational over the lane-PC flops of cycle c and registered at the end of c. P at c+1 uses it, so it misses D’s update at c. Round 1’s rule (AR 543 (1)) handles a stale minimum.
   - At P the old stream’s queue bytes and its in-flight A chunk are discarded, and the new stream starts empty.
   - With no eligible group, P re-evaluates every cycle. A SYU release or a ret’s stop clearing lands at t and is flopped at the end of t. The tree reads it at t+1, and P runs at t+2.
6. **Fairness against the redirect pick.** When the restored or running counter is at CCV\_FAIR\_N, the override wins: the pick is lane r’s group, whatever the redirect pick says. ccv-sim has no redirects, and its fairness pick there also precedes min-PC. The pointer rule is in F1 (r + 1; r is the first live, not-waiting, not-stopped lane at or after it).
7. **Checkpoints.**
   - A ckpt\_free landing at t clears its live bit at the end of t, so D can allocate that checkpoint at t+1. A redirect’s frees are written at the end of t+1.
   - Allocation takes the lowest-indexed free checkpoint of the slot.
   - taken\_order is a per-slot age matrix: 6 bits, one per pair of the 4 checkpoints, set on allocation. A redirect to c frees c and every checkpoint the matrix marks younger than c.
8. **Miss path.**
   - Hit or miss on the tags and the ITLB is known at the end of A1. ifill leaves from a flop at the end of A2. The fill-tracking entry records the slot, its generation and the line.
   - A fill landing at t loads every slot whose pending line matches, all from the receiver flop at t+1.
   - The victim is chosen when the fill lands. Pseudo-LRU updates on each A1 hit and on each fill.
   - An ITLB miss drops the slot’s A1 request. When the walk lands at t the entry is written at t+1, and the slot asks again at A1 with priority (2), beside a redirected slot’s first request.
   - The round-robin pointer moves to the slot after the one granted, and only on a grant.
   - A1 never grants a read whose A2 would meet a fill’s write. A granted read is never cancelled.
   - During a walk the other slots go on.
9. **Byte queue.**
   - A requests a chunk when the registered occupancy, plus 16 for each chunk in flight in A1 to A3, is at most 32. So the 48-byte queue never overflows.
   - A taken jump discards, at D, the bytes after the jump and A’s in-flight chunks. A starts at the target’s aligned chunk with a head offset of target\[3:0\].
   - **ECC timing.** The syndrome is computed in A3 from the rdata flop and registered with the data at the end of A3. D at the next cycle gates its issue on it. A nonzero syndrome blocks that issue and starts the replay (F2), so no instruction issues from a bad chunk. D’s issue condition gains one gate.

### F15. Answers to FI’s first questions (FI-1 to FI-6; FA, 2026-12-17)

F15 wins over older text, as F14 does.

1. **Ports and widths today** (*FI-1 (1)*). The model builds to the schema and params as they stand, every width from params: today’s 31-bit lane PC, 16-bit upper, 64-bit pc and target\_pc, one 1,056-bit migration beat. The window check is the carry out of the lane-PC add plus a compare of target\_pc’s bits above the lane PC on a redirect, and code\_bounds per instruction (F7). A fault’s VA rides pc as it is. The 2^24 cap, the 32-bit pc and FA-8’s four beats arrive with TI’s schema as a width and beat-count change; nothing in the model may hard-code 23, 24, 31 or 16.
2. **Sizes not yet in params** (*FI-1 (2)*). Model-local constants, marked provisional, with these values: I-cache 16 KiB, 4 ways, 128-byte lines, 32 sets; ITLB 8 entries; byte queue 48 B; CCV\_OOE\_KILL\_NOTICE\_BOUND 5, CCV\_FET\_KILL\_ACK\_BOUND 8 (TI-849). The kill-ack microtest reads the params once TI’s commit lands (FA-24). CCV\_OOE\_DRAIN\_BOUND has no value yet (FA-10): the migration-wait assertion waits for it, and its bin runs now.
3. **The oracle check is per lane** (*FI-2 (a)*). FET is trace-driven in what it fetches, not in its order (Scope). The model checks each lane’s fetched and retired sequence against ccv-sim’s; it never compares pick order or the fairness counter. Fairness is held by F13’s bound assertion. If another block’s oracle check assumes ccv-sim’s group order, FI raises it as a row to that block’s owner, with FA in Needs.
4. **The fairness pointer** (*FI-2 (b)*). F1 binds: the pointer moves to r + 1 mod 32. It picks the same r as ccv-sim’s next live lane after r, because the next pick searches from the pointer for the first live, not-waiting, not-stopped lane. Only fair\_ptr’s bits in the payload differ from ccv-sim’s, and nothing checks them against it.
5. **Jumps before DEC and OOE are ready** (*FI-3*). OOE drops stale-epoch uops and returns their credits today (schema, ccv\_ooe\_fet\_decq\_credit), so wrong-path fetch needs nothing more. A jump with branch = 0 needs DEC’s fet\_kind and OOE’s always-taken jump (FA-15, OA 688). Until both are confirmed, the model predicts a jump taken and still takes a checkpoint, with pred\_taken 1: OOE resolves it taken, frees the checkpoint and never redirects. One model-local switch drops the checkpoint once OI and EI confirm; FI’s slice 1 does not wait. Settled by OA 702: OOE has no always-taken jump path (its branch attribute is uop class kBranch), so a jump’s checkpoint with pred\_taken 1 is the contract. The switch stays off, DEC sets branch = 1 for a jump, and the DEC stub keeps doing so. A branch = 0 jump comes back only through a PF row, if FA’s checkpoint measurement shows a gain. Amended (DA rev 172, AR 632; FA register rev 252), storage-free jump ids: A direct unguarded jump (BRA, C\_BRA, CALL; OA 792) keeps branch = 1, pred\_taken 1 and a checkpoint\_id, but its id is one of the slot’s jump ids. Rets and register jumps take storage ids, as branches do. A demotion’s or kill’s reset frees the jump ids with the slot’s other checkpoints, and OOE’s assertions are in OA 792. The jump ids are (CCV\_P\_BR\_CKPTS to CCV\_P\_BR\_CKPT\_IDS − 1, today 6 and 7), which have no checkpoint storage in FET, and in OOE no RAT checkpoint and no branch record. A jump id is never restored, since a jump never mispredicts. It is live from D until its ckpt\_free lands, and only its live bit is kept. D allocates the lowest free jump id. With none free, D holds the jump and counts the cycle in ckpt\_ids\_full, a bin apart from ckpt\_full. Branches and rets take ids 0 to CCV\_P\_BR\_CKPTS − 1 as before, and ckpt\_full counts only those. A redirect never names a jump id, and FET asserts it. A redirect frees every younger id, jump ids included, by FET’s age order over all 8. On coremark32 at 33c866c, 24 checkpoints with storage-free jumps take 6.68% fewer cycles than 16 with jumps checkpointed. Jump ids ran out in 210 of 1.1M cycles (FI rev 89).
6. **The fault stop is the stopped bit** (*FI-6 (2)*). A faulting instruction sets stopped for its group’s lanes, which is in the state and the checkpoints, so a redirect to an older checkpoint undoes a wrong-path fault. At a demotion it clears with the rest (F4 step 4), and the rewind beat brings the lane back to the faulting instruction, which faults again.
7. **A merge** (*FI-6 (3)*). D does not issue the instruction at the merge PC: it ends its issue before it. U widens the group mask at d+1, and D issues that instruction under the widened mask at d+2. A merge costs one cycle; it is binned.
8. **The line buffer’s halves** (*FI-6 (4)*). The line buffer has a valid bit per half. On an I-cache hit the half holding the chunk is valid from A3+1 and the other half from A4+1. A chunk request into a half still loading waits for it: no second port request. A redirect, launch, restore, invalidate or fill clears or overwrites both halves as before.
9. **Kill notices** (*FI-6 (1)*). OOE sends an epoch\_only notice for each killed warp that holds an OOE slot, a warp mid-demotion included, and none for a parked warp (OOE’s model; OA to confirm as the contract, FA-26). FET’s ack waits, per killed warp holding a FET slot at t+2, for its notice, or for no live checkpoint and a full counter, whichever comes first. A notice for a warp FET no longer holds is ignored. A second kill before the ack ORs its mask into the held mask, restarts the bound from its kill\_valid, and the one ack carries the newest kill\_epoch. A migration message for a killed warp landing at t or t+1 is applied as usual, and t+2’s clear removes it; from t+2 until the ack FET drops any message for a warp in the held mask.
10. **Barrier waiters at a demotion** (*FI-5 (1)*). F4 binds over the older barrier-waits contract: the waiter keeps its PC past the wait, step 4 clears its waiting bit, and RAU restores it only on SYU’s ready. A ccv\_syu\_fet\_rel for the warp after it has left is the stray release F8 drops.
11. **Credits** (*FI-5 (3)*). The counter moves only on issue (deduct at D) and OOE’s returns. It is set at launch, at a direction-1 restore, and to full at a kill’s notice. The TI-46 sentence that FET restores a redirect’s discarded credits is withdrawn.
12. **Parameter names** (*TI-854 (b)*). FI’s model-local constants take these names now, so TI’s params are a rename. All are provisional, pending FA’s sizing (I-cache, ITLB and predictor against the S1 bar):
    - CCV\_FET\_ICACHE\_SETS 32 and CCV\_FET\_ICACHE\_WAYS 4, as CCV\_DCU\_SETS and CCV\_DCU\_WAYS are; the line is CCV\_P\_LINE\_BYTES (128), which must equal the MLC fill’s data width over 8. The 16 KiB is derived, never a param of its own: sets × ways × line.
    - CCV\_FET\_ITLB\_ENTRIES 8, required between 4 and 8 (F3).
    - CCV\_FET\_CHUNK\_BYTES 16 and CCV\_FET\_BYTEQ\_BYTES 48, with BYTEQ\_BYTES a multiple of CHUNK\_BYTES and at least 3 × CHUNK\_BYTES. A requests a chunk when the registered occupancy is BYTEQ\_BYTES − CHUNK\_BYTES or less (F1).
    - CCV\_L\_W\_ITLB\_ENTRY stays as it is: it is the refill channel’s width, MA’s, decided with the page-table format. F3’s 75 bits are FET’s stored entry (tag, PPN, execute, valid and parity), internal to FET and not a param. FA asks no change to it.
13. **Wrong-path fetch in the skeleton; an interim mode** (*FI-7 (2)*; corrects (5)). (5)’s “wrong-path fetch needs nothing more” is withdrawn. OOE’s epoch drop covers only uops that land after the redirect. A wrong-path uop sent before it carries the current epoch, renames, and may execute, and the stubs look each uop up by its oracle identity. So wrong-path fetch needs the stubs’ wrong-path identity class first (docs/coverage.md item 1; TI’s, FI-7 (1)). Until that lands, FA approves FI’s interim mode:
    - **What it does.** D issues nothing past an unresolved guarded branch of its stream until that branch’s ckpt\_free or redirect lands. A jump, which never mispredicts (OA 702), does not hold. The decision reads only FET’s state (the checkpoint’s live bit), never the oracle, so the swap boundary holds.
    - **Where.** A model-local switch, on by default only for kernel runs under CCV\_FET\_IMPL=model. FET’s core implements F6 as written, and the wrong-path microtests run at FET’s ports with the mode off.
    - **Its marks.** The model asserts, with the mode on, that no instruction issues past an unresolved guarded branch of its stream, with a negative control that issues one. A bin counts the cycles it holds. Every reported figure names the mode, and FA’s S1 measurements (jump prediction, checkpoint deltas, the checkpoint write stall) wait until it is off.
    - **Its end.** The kernels may show the model’s correctness with the mode on. The model becomes the default in either host only once (1) lands and the kernels pass with the mode off. The mode is then deleted.
14. **Slice 1’s readings** (*FI-8*). (a), (c) and (d) are confirmed as FI read them. (b) is corrected for credits, (e) is corrected, and (f) is redirected.
    - **(a) Issue gate.** Term (1) is the cover rule, not “positive”: D issues n slots only if n ≤ credits. An instruction over CCV\_DECQ\_WARP\_MAX issues only when credits are full. A held-ahead warp issues at most r slots past its wait and never borrows. This is the Decode-queue credits text; F1’s table is reworded to match.
    - **(b) Credit returns are counted in the cycle they land; ckpt\_free is not.**
      - A ccv\_ooe\_fet\_decq\_credit landing at t is counted by D at t. D’s cover test reads counter + credit\_count, both from flops, so the term stays registered. The 5-bit add runs beside length and predecode, which are deeper, so it is off D’s critical path. The released bit lifts held-ahead at t the same way.
      - So an instruction the return covers issues at t, and U sends it at t+1. This is what the stub does (“FET adds the return before it picks”). The share of 7 was set as the smallest that clears TI’s out-of-order floors on that loop, so a cycle more would put a lone warp at risk.
      - The counter itself is written at the end of t (return minus deduction).
      - ckpt\_free stays as item 7 of F14 says: its live bit clears at the end of t, and D can allocate that checkpoint from t+1. Four checkpoints rarely bind, and the free’s per-slot decode is not worth a bypass.
    - **(c) ITLB refill.** Confirmed. A walk landing at t writes the entry at t+1. A1 reads it from t+2, and the waiting slot’s retry is granted from t+2 at priority (2).
    - **(d) A fill write against A3’s other-half read.**
      - A fill’s two write cycles (t+1 and t+2 after it lands at t) always take the SRAM. The receiver flop is one deep, so a fill never waits.
      - A1 is not granted where its A2 read would meet a fill write. With the fill in the receiver flop at t, no A1 is granted at t or t+1.
      - Only A3’s other-half read can meet a write it did not see: an A1 granted at t−1 reaches A3 at t+1. That read is dropped. The chunk’s own half is already in hand. The other half’s valid bit stays clear, and a later chunk in it misses the line buffer and asks the port again as an ordinary I-cache read. Bin it as **lb\_half\_lost**.
      - FA prefers this to the two alternatives. Holding A1 for two free cycles costs every read for a rare event. A retry adds a request path for the same rare event. If lb\_half\_lost exceeds 1% of I-cache reads on any kernel, report it.
    - **(e) chwidth.multi with an empty register mask counts 1 slot, not 0.**
      - The ISA does not forbid an empty mask. The compiler never emits one: CCVInsertChwidth merges only runs of 2 or more.
      - ccv-sim gives it two behaviours, and both need a uop:
        - in a diverged warp it raises F-WIDTH, with no width test (Interp.cpp, O-81);
        - in a converged warp it retires, changing no width.
      - So FET predecodes max(popcount, 1). TI’s slotsOf already does this for every kSlotsMaskPop row: an empty mask counts 1, which covers ld.pred and st.pred too.
      - DEC cracks it into one sibling that names no register and carries the converged mark (DEC D12 (13)). It is not a decode fault.
    - **(f) FET’s predecode reads the generated table; FET owns no ISA field decode.**
      - FET’s own logic is the length from bits \[1:0\] of each halfword, and the bounds checks and target add.
      - Opcode, fet\_kind, slots and the mask operand come from TI’s generated encoding table, the one DEC and the RTL use (DEC D12 (1); TI-855). That is encOfWord and encField over kOpEnc in the skeleton, and ccv\_op\_attr in RTL.
      - So ops.json’s slots and fet\_kind columns are FET’s source, through gen-ops, not a reference to check against. One table cannot drift from itself; DEC’s assertion that its crack equals FET’s count stays as the control.
      - sim/fet/fet\_predecode.cpp is an interim until TI’s table reaches FI’s branch: it is on gate-scratch/TI-sfu2 now, and FA-24 asks TI to push it. Keep the wrapper’s check against the oracle’s opcode row until then. Once the table lands, replace the hand decode with the table’s lookup, and keep the check as a test of the table.
15. **A second interim mode: wrong path limited to the rows the stubs carry** (*FI-9 (1)*). This narrows (13) and is approved. FA’s S1 figures should not wait for TI’s wrong-path stage 4, and this mode is much closer to a real FET than (13)’s hold.
    - **What it does.** It is (13) with the hold narrowed to rows.
      - While the slot holds a live checkpoint of an unresolved guarded branch older than D’s head, D issues the head only if its row is one TI’s wrongPathRow admits. Today those are the ALU and immediate-move rows.
      - Any other row holds at D until every such checkpoint has freed or redirected.
      - A jump’s checkpoint does not count, since a jump never mispredicts (OA 702), as in (13).
    - **Swap boundary.** The decision reads only FET’s state (the live and guarded bits) and the row’s class from the generated table, never the oracle. So the model also holds correct-path rows behind an unresolved branch. That is the mode’s cost, and it is why the mode carries a name.
    - **I-cache misses on the speculative path** go to MLC as usual. If the MLC stub cannot serve an address, report it in a row; do not add a hold for it.
    - **Controls.**
      - An assertion that D never issues a refused row past a live older guarded checkpoint. Its --break control issues one, and the downstream stubs must then fail.
      - A bin, wp\_row\_hold, counting cycles held.
    - **Its name on every figure.** FA’s S1 measurements (jump prediction, the checkpoint-write stall, sizing) run in this mode and say so.
      - FA also reports S1 under (13) beside it, so the distortion’s trend shows.
      - The figures are re-run when stage 4 admits every row. The mode is retired then, with (13).
    - **Words past a faulting instruction** are TI’s (2). FET cannot know an execute fault in advance. If those words get the wrong-path class, this mode needs nothing more for them.
16. **Past a fault, the DEC stub ends the wrong path, not FET** (*FI-10*; TI-863 (4)). FI is right. Nothing in FET’s state marks an execute fault ahead of D, so a FET hold there would be the oracle deciding FET’s timing. FET stays as (15) says. Option (a) is adopted, as a stub rule for TI until stage 4:
    - **The drop.** The first wrong-class word whose row wrongPathRow refuses ends that warp’s wrong path at the DEC stub.
      - The stub drops that word and every later word of the warp until its epoch changes, by the fault’s kill or a redirect.
      - It returns each dropped word’s ccv\_fet\_dec\_instr credit as it lands, and bins each one as **wrong\_path\_dropped**.
      - Dropping the rest, not only the refused word, keeps the warp’s uop stream gap-free behind the drop.
    - **FET’s credits.** The dropped uops never reach OOE, so their decode-queue credits do not come back. The warp’s counter stays down until the kill’s notice sets it to full ((11), FI-5 (3)). The warp is dead by then, so this costs nothing.
      - FET’s credit-conservation check (F13) must accept that. It holds at the kill’s notice, as for any killed warp.
      - If the check fires before the notice, report it. Do not loosen it.
    - **Controls.**
      - The stub asserts that it drops only wrong-class words.
      - A --break control that drops a correct-path word must fail.
    - **Figures.** The 8 fault kernels (addrhigh, addrneg, predkill, roconst, rolaunch, rolimit, rokill, rokilllane) run with a short downstream stream after their fault, and say so. None is an S1 figure.
    - **When it retires.** The rule goes when stage 4 admits every row, with (13) and (15).
    - **(c) for FET’s own faults.** FET does stop where it can see the fault: an F-FETCH from its own bounds check (F7) ends the slot’s fetch there. That covers only FET-detected faults, not execute faults.
17. **TI-864 replaces (16), and (15) becomes a comparison mode.** TI’s DEC stub takes a wrong-class word whose row wrongPathRow refuses as one F-ILLEGAL fault uop, the same form DEC D12 (10) gives an unknown wrong-path word.
    - The uop flows to OOE like any other, so the warp’s stream has no gap and every credit comes back as usual.
    - It never retires. A squash ends it behind a mispredict, and the kill ends it past a fault, since an older instruction always resolves first.
    - So FET needs no stop, past a fault or past a mispredict. (16)’s drop is withdrawn, and with it the credit wait to the kill’s notice.
    - **FET fetches the wrong path freely.** CCV\_FET\_HOLD=rows ((15)) stays as an optional mode for comparison only. It is no longer the default for FA’s figures.
    - **FA’s S1 figures** (jump prediction, the checkpoint-write stall, sizing) run with free wrong-path fetch under TI-864’s conversion, and are named **wp-fault**. What that misses:
      - a refused wrong-path row does no work downstream: no memory request and no execute latency;
      - FET’s own wrong-path traffic (I-cache, ITLB, fills) is real.
      - The figures are re-run when stage 4 admits every row.
    - **Controls.** FI keeps (13)’s and (15)’s assertions under their modes. The stub’s conversion carries TI’s bin and control.
18. **The one DEC-stub rule is (17)’s conversion** (*FI-12*; TI-865 crossed with (17)). TI-865 built (16)’s drop (02334a711) before (17) withdrew it, and it shows why the drop is the worse rule:
    - Past a mispredict, a drop loses its decode-queue credits, since a redirect does not refill FET’s counter. So the hold would have to stay on mispredict paths.
    - The conversion has no such limit. Every word goes downstream as a uop, so every credit comes back, past a fault and past a mispredict alike.
    - TI already built and ran it in TI-864 (1): 23f4cc050, bin wrong\_path\_refused, with lnorm1, transp4, ropediv, pmovdiv and div clean.
    - **So the rule is TI-864 (1)’s conversion, and TI restores it in place of 02334a711’s drop.** TI’s equivalent of dec-drop-correct is a control that converts a correct-path word, which must fail.
    - TI’s FET-stub break wp-past-fault stays. It is how the fault kernels exercise fetch past a fault.
    - **FI’s model:** the default is CCV\_FET\_HOLD=0 once ti-fa24 lands, with no hold on mispredict paths. CCV\_FET\_HOLD=rows stays as a comparison mode only.
19. **FET’s pick order is its own, and the oracle follows lanes, not groups** (*FI-15*; FI-2 (a), (13)).
    - **Confirmed.** Nothing in F1 or F14 makes FET’s order ccv-sim’s, and no exact-order mode is wanted. FI’s slice 2 is built to F1, F14 (4)-(5), F5 and F8 as written: the sticky stream, the min-PC tree a cycle late, a ret’s lanes stopped until the redirect, and SYU’s releases. The ISA allows each of these. Reconvergence is opportunistic and never guaranteed (ISA v1.9, O-60 and O-33 as amended): only forward progress between groups is normative. An exact-order FET would need the oracle to decide when SYU releases a parked wait and where a ret goes before its redirect, which the swap boundary forbids.
    - **So a FET group need not be a ccv-sim record.** The check is per lane, as (13) and FI-2 (a) set it: each lane’s sequence against ccv-sim’s for that lane. How the skeleton names such a uop, and what the trace-driven DEC and OOE stubs do with it, is TI’s (FI-15’s ask to TI). FA’s one requirement is that order\_ok becomes per lane: each lane’s retire order equals its records’ order.
    - **Results that depend on the grouping.** Some instructions’ per-lane results depend on which lanes issue together. Under FET’s order such a result can legally differ from ccv-sim’s:
      - collectives (vote.any, vote.all, ballot, unballot, every shfl), whose participating lanes are the issue mask AND the guard (O-85);
      - chwidth and chwidth.multi, which raise F-WIDTH when the issue mask is short of every live lane (O-81);
      - a lane reading what another lane of its warp wrote, with no barrier between them.
    - After such a difference, ccv-sim’s trace no longer describes that lane, so the per-lane check cannot follow it. FA’s rule for the check (TI’s to build): a grouping-dependent instruction is checked against the group FET actually issued. If that group equals ccv-sim’s record group, the record’s result holds as usual. If it differs and the result differs, the run stops with a named diagnostic (bin fet\_group\_dependent: the warp, the pc, both masks). It is neither a pass nor a FET failure: the kernel depends on reconvergence that the ISA does not guarantee. FA raises any such kernel to CP and IS.
    - It is never fixed by making FET follow ccv-sim’s order. FI and TI report how many of the 74 kernels reach the diagnostic once slice 2 runs on kernels. If the number is not zero, FA rules then.
    - **The fairness count is ccv-sim’s** (*FI-15*; within the architect’s S1 bar). The override is the N-th pick counted since a pick last included lane r: the counter starts at 0 when r is served, adds 1 at each pick without r, and the pick that brings it to N goes to r’s group. That is N − 1 picks without r, then r. It is the rule CP measured CCV\_FAIR\_N = 48 under (ccv-sim -fairness), and the stub’s fair-late control (N + 1) assumes it. F1’s bullet ‘When the counter reaches CCV\_FAIR\_N, the next pick is r’s group’ now reads: the pick that would bring the counter to CCV\_FAIR\_N is r’s group instead, and it restarts the counter. D’s pair stops after the first instruction when that instruction brings the counter to CCV\_FAIR\_N − 1. The bound in CCV\_FAIR\_N’s doc (every eligible group issues within CCV\_WARP\_LANES × N picks) still holds. TI rewords that doc’s ‘once N picks have gone by without a pick including lane r’ to ‘at the N-th pick since one last included lane r’. The counter’s width, clog2(N) = 6 bits, is unchanged.
20. **FET can merge lanes that ccv-sim issued in separate records at one PC** (*TI-879*, on (19)). Splits are the common case, but merges happen too, so the skeleton’s uop must allow both.
    - **Splits** come from the stream being sticky and the tree a cycle late. FET issues a few instructions for part of what ccv-sim issued as one record.
    - **Merges** come from FET holding a lane back where ccv-sim moves it at once:
      - a ret’s lanes stopped until the redirect (F5);
      - a parked wait released on SYU’s answer, later than ccv-sim’s release (F8);
      - a fairness override that fires at another pick, because the picks before it differ.
    - While a lane is held back, another group can arrive at its PC, usually through a backward branch, and FET then issues them as one group. Example: lanes A return to 300 while lanes B run a loop at 350 whose back edge is 300. ccv-sim runs A from 300 at once and issues B at 300 later, in a second record. FET runs B while A’s redirect is in flight, and can issue A and B at 300 together.
    - FET cannot avoid this. Merging at a common PC is its reconvergence duty (A-32, A-36), and knowing ccv-sim’s records would be the oracle deciding.
    - **So the skeleton’s form** (TI’s): a uop is one PC and one issue mask, and each lane in the mask names its own next record. All those records are at the same PC, so they hold the same instruction word, and the DEC and OOE stubs may decode from any one of them. Each lane’s results and order are checked against its own records.
    - A group that spans records is also a different group from ccv-sim’s, so (19)’s fet\_group\_dependent check applies to it.
21. **Slice 2’s gaps** (*FI-16*). FI built each one as its row says. Rulings:
    - **(a) The idle mark on a diverged park.** A diverged wait whose park leaves every live lane waiting is idle. So is a timed wait that does the same (timed waits always park). Each must start OOE’s barrier-demotion timer, which F8 and the idle-mark text already intend. Without it, a warp whose lanes are all parked never leaves its slot.
      - It cannot be marked with all\_waiting alone. On a barrier wait, OOE reads all\_waiting as the converged hold: it holds rename, sends held to SYU, and waits for ccv\_syu\_ooe\_rel (ooe\_core, TI-40). A parked wait is answered on ccv\_syu\_fet\_rel instead, so a hold there would never lift.
      - **Proposed encoding** (FA-30, for TI and OA). The two mark bits on a wait carry the decided meanings, hold and idle (Daniel, 2026-10-23), without changing anything already built. all\_waiting = 1 with final\_exit = 0 stays the converged hold (and idle). all\_waiting = 1 with final\_exit = 1 means parked idle: every live lane is now waiting and this wait parked. OOE starts the timer and holds nothing. Exits and chwidth are unchanged.
      - **Until FA-30 lands, FI builds it unmarked,** as the stub does today. FI adds bin fet\_idle\_park\_unmarked, which counts the waits that would carry the mark. **Agreed by OA (OA 711).** Once TI’s stub and OI’s OOE carry it, FET marks a parked idle wait with all\_waiting = 1 and final\_exit = 1. FET then keeps OA’s protocol rule, which OOE flags as an error: on a wait, final\_exit = 1 never goes without all\_waiting = 1, and a timed wait (serial 6 or 7) never carries the converged pair. That second half already holds, since a timed wait always parks (F8). Held-ahead’s fetch limit applies only to the converged form; a parked idle wait is released per lane on ccv\_syu\_fet\_rel, as every parked wait is.
    - **(b) The stale minimum** (AR 543 (1); F14 (5)). Confirmed as built. P uses the registered tree. If the lane it names is no longer eligible (stopped, parked or waiting since the tree was registered), P waits one cycle and binds nothing, and the cycle goes to bin p\_stale. The next cycle’s tree is current. A ret at D in cycle d gives P at d+2 and the next group’s D at d+4, which matches (5)’s t+2 for a stop clearing.
    - **(c) Held-ahead is a count, not a bit.** F4’s held-ahead becomes the held flag plus the count of slots issued past the held wait. The count runs 0 to CCV\_P\_HELD\_AHEAD and takes clog2(CCV\_P\_HELD\_AHEAD + 1) = 2 bits. The issue gate reads it, as (14) (a) requires. A checkpoint keeps both as of the branch, with the branch’s own slots in the count: the branch has issued and is not refetched after a redirect, so its slots stay in the queue. A redirect restores both. The cost is 2 bits a slot and 2 a checkpoint, 40 flops in all.
    - **(d) OOE’s released bit clears every live checkpoint too.** Confirmed as built, for the same reason a SYU release clears waiting there. released answers a retired held wait. Every branch older than that wait has already resolved, so every live checkpoint is younger than the wait and holds the hold. Restoring one would bring back a hold that was already let go, and the warp would stall at r with no second release. released clears the flag and the count in the current state and in every live checkpoint of the slot.
    - **(e) A new stream issues before the min-PC trigger can end it.** Confirmed as built, and widened to every stream, not only the override’s. The trigger that ends a stream acts only in a cycle that stream’s D issues. So a stream started by P issues at least one D cycle (up to a pair) before the tree can take the warp back. Otherwise the override’s stream ends before its bytes arrive, lane r never issues, and F13’s bound fails (FI’s fair-off control shows it). It also keeps two groups from trading the stream on a stale tree with neither issuing. A redirect and a kill still end any stream at once. That the override’s group gets a pair where ccv-sim gives one pick is FET’s own order, under (19).
    - **(f) The merge’s bubble.** It falls out of the registered merge PC, as FI-6 (3) says. Nothing to rule.
22. **Slice 3’s gaps: restore, kill, demotion and invalidate** (*FI-17*; F4, F5, F7, F14 (1) and (9), the restore contract). Rulings:
    - **(a) A restore’s ASID and code\_bounds ride ccv\_rau\_fet\_mig.** FI is right: neither reaches FET on a restore, and the slot that held them was freed at the demotion. pc\_upper already rides ccv\_pca\_fet\_mig. Both fields are per grid, and RAU keeps the grid’s entry for every warp it parks, so carrying them on ccv\_rau\_fet\_mig, valid on direction 1, in the launch’s form, costs no storage. Carrying them on ccv\_pca\_fet\_mig would make PCA store them per place, and FET send them at the demotion. Raised to TI and WA as FA-31. Until it lands, FI’s 32-entry table per warp\_id, written at launch, is a model-local stand-in. It is named so in the code, is not priced, and is removed when the fields land.
    - **(b) The generation flips once per new occupant, when the warp enters the slot.** FI found a real hole. F5’s flip at a kill’s t+2 and the relaunch’s flip cancel, so a fill or walk the killed warp asked for matches the next warp in the slot. Ruled: the generation flips only at a launch or a restore into the slot (F3’s fill paragraph). The flip at a kill’s t+2 is withdrawn from F5 and F13. A demotion never flipped it (F4 step 7). Between a kill and the next launch the slot waits on nothing, because t+2 cleared its stream and its fill and walk waits. A return for it still installs in the I-cache or the ITLB and wakes nothing. FI’s build (the kill flips and the relaunch does not) behaves the same while the slot has an occupant, but it needs a flop per slot; take the cheaper form. One bit is enough only if a slot cannot take two new occupants while a fill or walk is out. FI’s model asserts this: a return whose slot has taken two launches or restores since its request fails, with bin fet\_gen\_wrap. If a kernel reaches it, FA widens the generation.
    - **(c) F7’s fields are TI’s, in FA-31.**
      - code\_bounds on ccv\_rau\_fet\_launch is today the stub’s base and length. F7 reads it as the first and last code page’s VPNs, CCV\_ADDR\_BITS − CCV\_L\_PAGE\_SHIFT bits each (48 − 16 = 32, the ITLB tag’s VA\[47:16\]; not CCV\_W\_VA, the 64-bit address-generation width, since the ISA’s address is 48 bits and F7 zeroes everything above bit 47; WA re FA-31, corrected at rev 132), which RAU forms from the grid descriptor’s low and high bounds (beats 3 and 4). That is the same 64 bits. FET keeps only each VPN’s page index under the cap.
      - ccv\_miu\_fet\_itlb’s itlb\_refill gets F3’s execute bit (FA-4), its layout settled with MA, whose width CCV\_L\_W\_ITLB\_ENTRY is.
      - The DEC stub takes fetch\_fault as D12’s padded fault uop and does not fail on it.
      - Until these land, FI’s interim stands: a fetch outside the PC window fails loudly. When they land, F7 is built as written, with an F-FETCH test for each check.
    - **(d) Confirmed.** An epoch-only demotion notice is second in F13’s same-cycle order, above issue. The warp’s stream stops in the cycle the notice lands, and D issues nothing for that warp then. Other slots issue.
    - **(e) Confirmed.** A timed waiter named in a rewind beat takes the beat’s PC, as every lane named in a beat does. Demotion step 3 moves back only a lane that is waiting, timed and in no beat. A lane is in at most one beat (F13 (3)).
    - **(f) Confirmed.** A warp\_id’s held kill bit lasts until a launch or restore names that warp\_id again, not only until the ack: the restore contract’s “even after its own ack”. A kill notice that lands after a quiet ack is the kill’s, and is dropped. FI’s model asserts that no kill notice lands for a warp\_id after the launch or restore that cleared its bit; if it fires, FA raises it to OA.
    - **(g) Confirmed, with the beat still taken.** When a warp is killed mid-restore, FET still takes ccv\_pca\_fet\_mig in its cycle and returns its credit at the fixed turnaround (AR 489). It drops the PCs, since the warp is in the held mask (bin pca\_drop\_killed). The warp has no live checkpoint and its counter is full, so F14 (9)’s quiet ack applies at once. The FET stub waits for a notice instead; F14 (9) allows both. The two hosts may differ in the ack’s cycle, never in what is fetched.
    - **(h) TI’s.** The skeleton handles for ccv\_cru\_fet\_inval and ccv\_fet\_cru\_inval\_done are TI’s (FA-31 notes it beside FI’s row). Until they land, FI’s invalidate stays a port-level test.
23. **Credits under wrong-path fetch** (*FI-18*; F14 (2), (17), DEC D11 (9), D12 (18)).
    - **(a) A refused word keeps its slot count.** The conversion of (17) and D12 (18) makes a refused wrong-path word fault uops in D11 (9)’s form: as many fault uops, all the same, as FET counted slots for the word, by the same predecode of the same bytes. (17)’s “one F-ILLEGAL fault uop” is corrected to that. It was never a separate rule: D11 (9) already sets the count for every fault uop. So FI’s option (i) is the rule, and OOE’s credit return is unchanged: each entry returns its own credit. Option (ii), a credit\_count wider than the uop, is not taken; it would put a second meaning on a field that conservation (OI-188) counts per entry.
      - TI: the DEC stub’s conversion emits the word’s slot count of fault uops. The FET stub’s fetchWrong charges the word’s predecode slots, as F14 (2) does, not one credit per word. Otherwise, once the conversion is fixed, the stub over-returns.
      - EI: the DEC model’s host-wrapper hook (D12 (18)) does the same. dec\_core is untouched, and its own fault path already pads by D11 (9).
      - FI: atomkill’s slot 0 must return to 7 of 7 after the wrong path, and the demotion must complete. Keep mig\_credit\_wait as the check that fails if not.
    - **(b) No credit returns for a warp after its kill notice: FET does not absorb a late one.** This is OI’s and OA’s to settle (FI-18 (b)). FA’s part is to say why FET cannot take the other option, dropping a return that lands within a bound after the notice. Once the notice lands, F14 (9) lets FET ack, and RAU may relaunch the slot. A return that lands after that is counted for the new occupant, and no bound FET could hold is shorter than the ack’s path. So the contract (F14, OA 694) stands: OOE sends every credit of the killed warp’s dropped uops no later than its notice. FET keeps the assertion. If OOE cannot meet it, OA raises a row to FA and the ack rule changes, not the credit counter.
24. **Predecode’s match is a row’s fixed bits within instr\[10:0\]** (*TI-896*, on EI-16; F14 (2), (14) (f), (23)). FET’s predecode identifies a word by the fixed bits its ops-table row has within instr\[10:0\], the length bits and the opcode, and by nothing above bit 10. From that row it reads slots and fet\_kind; a row whose slots is a mask popcount then reads that mask field, wherever it sits. gen-ops.py refuses two rows that a word could match on those bits and that differ in slots, in their popcount field, or in fet\_kind. A word no row matches counts 1 and is fet\_kind none. This is the one predecode for both blocks: TI’s generated slotsOfWord, which FET’s predecode and DEC’s fault-uop pad count (DEC D12 (21)) both call. Legality stays DEC’s full-mask match. It also keeps D’s predecode to an 11-bit match, beside the length bits.
25. **ccv\_fet\_dec\_instr: bytes past length are zero, and warp\_id leads (EI-21, EI-22; DEC D13 (12), rev 67).** (a) FET drives every instr byte past the word’s length as 0, on the right path and the wrong path alike. The C++ hosts already do (kernel.cpp builds the word from its size; the wrong path masks it). DEC asserts it, and ccv\_op\_slots relies on it to count an illegal word’s slots. (b) warp\_id becomes a lead field: it is sent with valid, a cycle ahead of the rest, and is binding once sent, as in ccv\_dec\_ooe\_uop. FET drives it straight from the flop it sends from, with no logic after the flop. DEC decides the kill-on-arrival drop in that lead cycle. TI makes the schema change. FI confirms that FET’s send stage holds warp\_id in a flop when valid rises.

### F16. RTL partition (FA, 2026-12-18)

The partition FI builds rtl/fet/ from, in DEC D13’s form. **F16 wins over F2, F10 and F11 where they differ, and over F1 and F12 to F14’s I-cache latencies.** Everything else in the cycle model is unchanged. Depths are FA’s estimates in NGD; check-ngd measures each unit and its numbers win. The budgets are FA’s as the architect until a measured parent lets FI move them. Sizes are at the 2^24 cap’s widths (23-bit lane PC); today’s 31-bit lane PC makes the lane-PC fields about a third larger.

**0. What MACRO-1 changes in F2 (FA’s correction).** F2 assumed an SRAM that returns its word in the cycle it is read, and read the two halves of a line in back-to-back cycles. ccv\_common\_sram\_1rw returns the word two cycles after the cycle that samples its address, and takes an access at most every other cycle (sram\_ce\_every\_other). That has three consequences.

- **The I-cache becomes 32 KiB: 64 sets, 4 ways, 128-byte lines, in 8 banks** (*prov.*). At 16 KiB the 4 KiB SRAM minimum allows only 4 banks, so a line takes two accesses and the port serves a line every 4 cycles. That puts F1’s port load at 100% at FET’s peak and about 74% at DEC’s cap. With 8 banks of 256 × 137 (4 KiB of data each), a way’s line is one 128-bit word in each bank, at word address {set 6, way 2}. A line is read or written in one access, and the port serves a line every 2 cycles, which is F1’s rate. The index is VA\[12:7\], inside the 64 KiB page offset, so there is still no alias. The tag is PA\[47:13\], 35 bits. CCV\_FET\_ICACHE\_SETS goes from 32 to 64 (FA-36 to TI). FA still owes the sizing against the S1 bar (F13). 16 KiB comes back only if its port-lost cycles are within that bar.
- **A line-buffer miss that hits the I-cache costs 4 cycles over a line-buffer hit, not 2.** Measured from A, the cycle a hit would read the line buffer:
  - c0: arbitration and the tag RF read.
  - c1: the tag compare, then the 8 banks’ read.
  - c3: rdata, flopped.
  - c4: the chunk enters the byte queue and the line the line buffer.
  - c5: D.

  So a redirect’s first instruction on an I-cache hit leaves at the end of t+8 (was t+6), a launch’s at t+8 (was t+6) and a restore’s at t+9 (was t+7). The line-buffer-hit figures (redirect t+4, taken jump 1, switch 2) are unchanged. FI’s model and its microtests (F13 (2)) take these figures, and FA reports S1 and the 74 kernels against the old ones. The cost is the macro’s, not a choice. Past 0.2% of S1, FA brings Daniel the options with their prices: next-line prefetch (F2, *Prefetch*) and a second line buffer.
- **A fill reaches D one cycle sooner.** The fill’s valid leads its payload, so a waiting slot loads its line buffer and queue from the landed payload at the end of t, and D runs at t+1 (was t+2). The I-cache write is at t+1 from fet\_ic’s fill flop.

Two rules keep sequential fetch off the miss path:

- **The next line is asked for early.** A slot asks for its next line as soon as A has taken the current line’s last chunk, not when the queue has room for the next chunk. The returned line loads the line buffer whether or not the queue has room, and A then reads it as a hit. The 48-byte queue holds about 7 cycles at 6.5 bytes a cycle, which covers the 4-cycle path.
- **The line buffer holds a whole line, with no half-valid bits.** F15 (8) is withdrawn.

**What sets the split.**

1. **The slots are independent.** A slot’s state, checkpoints, stream, queue, line buffer and senders touch no other slot’s. Only the I-cache, the ITLB, the MLC and MIU ports and the migration sender are shared. So each slot is one module, and DEC D13’s duplicated selection has no counterpart here.
2. **CG-5 on the shared inbound channels.** ccv\_ooe\_fet\_redirect, ccv\_ooe\_fet\_ckpt\_free, ccv\_syu\_fet\_rel, ccv\_rau\_fet\_launch, ccv\_rau\_fet\_mig and ccv\_pca\_fet\_mig are rate 1 and name a slot in their payload. Each fans out as wires to every module that uses it. Each such module flops the channel’s valid itself; the valid leads the payload by a cycle, and that flop is the enable for the module’s writes from the payload. The routing field (tier1\_id, warp\_id, or ckpt\_free’s bit position) selects on the D side only. A slot’s gate therefore opens on another slot’s message too. These channels are rare, so DCGE holds. Each channel’s credit return (ccv\_common\_cr\_dst) sits in fet\_ctl.
3. **CG-5 on the I-cache.** A macro’s ce, we and re come from the instantiating module’s own flops. So each slot drives a one-bit lead a cycle ahead of its request: the D side of its request flop, computed from A’s next address against the line buffer’s tag. fet\_ic flops the lead, and from that flop it arbitrates and drives the tag RF’s re (c0). Nothing in fet\_ic waits a cycle for a request.
4. **Unit size.** The checkpoints (14,576 flops) and the lane-PC logic dominate. Four instances of one fet\_slot unit keep each far under the 240k-cell warning (item 2).

**1. Modules.** The parent ccv\_fet only wires its children. kill, the CSR and the shared inbound channels fan out as wires, and no logic sits between children.

| Module | Instances | Holds | Owns (outputs) | Flops, approx. |
| --- | --- | --- | --- | --- |
| fet\_slot | 4, one per tier-1 slot s (one unit) | the slot’s divergence state (F4: lane PCs, the warp’s block, live, waiting, long, timed, stopped, fairness, held-ahead with its count, the signed credit counter); its 4 checkpoints, their waiting bits and age matrix; the stream (stream PC, group mask, merge PC); the 48-byte queue and its chunk error bits; the line buffer (1,024, VA tag, checked bit); the min-PC and merge-PC trees’ two registered stages; a copy of the epoch array (32 × 3); the warp’s warp\_id, ASID, pc\_upper and code-bounds pages; its fill and walk wait state; P, A, D and U; ccv\_ooe\_fet\_decq\_credit’s slot s (bound by tier1\_id); its own captures of the shared channels and of kill | ccv\_fet\_dec\_instr slots 2s and 2s+1 (cr\_src; valid leads; warp\_id a lead field, F15 (25)). To fet\_ic: the request lead, the request (line VA, ASID), and a bad chunk’s invalidate. To fet\_ctl: quiet (killed and either its notice seen, or no live checkpoint and a full counter), active (for the wake), and migration beat ready with the beat’s data | \~7,300 (checkpoints 3,772, line buffer 1,115, state 940, stream and queue 470, senders 324, trees 270, epochs 96, rest \~280) |
| fet\_ic | 1 | 8 ccv\_common\_sram\_1rw banks of 256 × 137 (32 KiB); the tag array, a ccv\_common\_rf\_1r1w\_be of 64 words × 160 bits (per way: PA\[47:13\], parity and 4 bits of padding, 5 bytes, so a fill writes its way’s bytes alone); the valid bits (256, in flops, for F9’s one-cycle clear); pseudo-LRU (64 × 3); the ITLB (8 × 75, flops, CAM); the request leads and arbitration; the c0 and c1 stage flops; the rdata flop (8 × 137); the fill flop (1,024, PA and id); fill tracking (4) and the walk (1); the SECDED encoders on the fill’s write | ccv\_fet\_mlc\_ifill and ccv\_fet\_miu\_itlb\_req (cr\_src). To each fet\_slot: grant; the result (hit with a data lead a cycle ahead, miss with the fill id it waits on, walk, or retry); the line bus (1,024) and the chunk bus (128 data and 9 check bits) from the rdata flop. To fet\_ctl: nothing outstanding can still install (F9) | \~3,700 |
| fet\_ctl | 1 | ccv\_clk\_gate and its CSR registers (Q-47); the inbound wake flop and the outbound wakes; the kill capture, the held kill mask and the ack; the parked bits (32); the shared channels’ credit returns; the ccv\_fet\_pca\_mig sender with its slot arbitration; ccv\_cru\_fet\_inval’s capture and inval\_done | kill\_ack and kill\_ack\_epoch, the CSR response, every outbound wake, clk\_gated, ccv\_fet\_pca\_mig, ccv\_fet\_cru\_inval\_done, the shared channels’ credits. To each fet\_slot: the migration grant | \~1,300 |

FET totals about 34k flops (about 40k at today’s widths), plus 32 KiB of SRAM and a 1,280-byte register file.

**2. Sizes, against the 300k-cell cap.** fet\_slot is about 45k cells:

- its flops with their enables, about 14k;
- the lane-PC next state, 32 × 23 bits from up to seven sources, about 5k;
- the min-PC and merge-PC trees, about 7k;
- the group and merge compares, about 2k;
- the checkpoint restore mux, 4:1 × 911, about 3k;
- the queue’s window select and the two lengths, about 4k;
- the rest (predecode, the syndrome, the line-buffer chunk select, the demotion’s back-moves, bounds), about 10k.

fet\_ic is about 20k cells: the encoders, the ITLB CAM, the tag compare, arbitration and its flops. fet\_ctl is under 10k cells, most of it the migration payload’s 4:1 slot mux. FI reports the measured sizes at the first unit run.

**3. The I-cache path in fet\_ic (item 0’s timeline).**

- **Before c0 (in the slot).** A’s next address is formed, compared with the line buffer’s tag on its D side, and on a miss the request flop is set. The request’s lead goes to fet\_ic in the same cycle, so the request and fet\_ic’s lead flop are both valid at c0, the cycle that would have been A.
- **c0.**
  - fet\_ic arbitrates over its own lead flops. The order is F2’s: a fill’s write, then a redirected or walk-returned slot’s first request, then round-robin.
  - It drives the tag RF’s re from those flops, and raddr from the granted slot’s set index.
  - It looks up the ITLB on the granted VA.
  - It flops the PPN, execute, the slot and the grant. The grant goes back to the slot, and fet\_ic masks that slot in the next cycle’s arbitration.
- **c1.**
  - The tags (rdata) are compared with the PPN and the valid bits.
  - All 8 banks are read: ce from fet\_ic’s c0 flop, the way’s bits in the address. The read is made on a miss too, and wasted.
  - The result goes to the slot: hit, miss, walk or retry.
  - On a miss the fill is tracked and ccv\_fet\_mlc\_ifill leaves as F14 (8) has it. A miss to a line already being filled waits on that fill’s id. A lookup that meets its own line’s fill in the cycle the fill lands retries.
  - An ITLB miss starts the walk. When the walk lands at t, the entry is written at t+1 and the slot asks again with priority.
- **c3.** rdata is flopped with the chunk select as its only logic. In the same cycle fet\_ic sends the data lead to the slot.
- **c4.** The slot loads its line buffer from the line bus and, if the queue has room, its queue from the chunk bus, under its own copy of the lead. In the same cycle the slot computes the chunk’s syndrome, ccv\_common\_secded\_syn at K = 128, and flops it.
- **c5.** D issues, gated on that flop, as F14 (9) has it.
- **Fills.**
  - The fill lands at t. fet\_ic flops it from its own valid flop. At t+1 it writes all 8 banks (the encode runs from the fill flop), the way’s tag bytes and the valid bit. It never grants a read whose ce falls at t or t+1.
  - Each waiting slot compares the landed req\_id with its own wait state and, on its own valid flop, loads its line buffer and queue at the end of t. A fill’s line is marked checked: its bytes come from MLC and carry no SRAM check bits.
- **The generation (F2, F15 (22) (b)) is built as the slot’s wait state.** A launch, a restore or a kill’s t+2 clears the slot’s fill and walk wait. A later return names an id the slot no longer waits on, and it installs but loads nothing. At FET’s ports this behaves exactly as the model’s generation bit, and it cannot wrap. A new occupant that misses on the same line waits on the same fill, as the model’s line match has it.
- **Every chunk is checked as it enters the queue**, whether it comes from the chunk bus or from the line buffer, by the slot’s one syndrome unit. A line read from the SRAM keeps its 8 × 9 check bits in the line buffer (72 flops a slot). A nonzero syndrome does F2’s replay: the slot drops its line buffer and the queue bytes taken from it, rewinds to that chunk, and asks fet\_ic to clear that line’s valid bit (fet\_ic sends the set and way with each hit). The line is then refetched as a miss.

**4. Stages and tags (CCV-L29).** FI numbers the tags cf00h upward in this order, and tags a flop that more than one flow writes by its stage in the steady fetch loop.

| Stage | Module | Flops |
| --- | --- | --- |
| R, landing | all | the shared channels’ valid flops and captures, the credit slot’s, kill\_valid and the mask capture |
| P | fet\_slot | stream PC, group mask, merge PC; the redirect’s formed state, written at the end of t+1 |
| A | fet\_slot | the request flop, the byte queue, the line buffer, the chunk error flop |
| c0, c1, c3 | fet\_ic | the lead flops and grant; the c0 stage (PPN, execute, slot); the c1 result and fill tracking; the rdata flop |
| D | fet\_slot | the credit counter (deducted at D), fairness, the held-ahead count, checkpoint allocation, the senders’ valid and warp\_id lead |
| U | fet\_slot | lane PCs and the divergence masks, the checkpoints, the senders’ payloads (they leave at the end of U) |
| M1, M2 | fet\_slot | the min-PC and merge-PC trees’ two registered stages, read by P |
| C | fet\_ctl | the ack, the parked bits, the migration payload, the CSRs |

**5. NGD budgets (FA’s, per side; the default 12 elsewhere).**

| Port | Out side | In side | Path |
| --- | --- | --- | --- |
| fet\_slot request lead → fet\_ic | 14 | 1 | A’s next address (redirect pick, jump target or last + 16) → line-buffer tag compare → fet\_ic’s lead flop |
| fet\_slot request → fet\_ic | 1 | 16 | request flop → 4:1 select by fet\_ic’s grant → ITLB CAM (8 × 40-bit equality) → PPN 8:1 → c0 flop; and → set index → the tag RF’s raddr |
| fet\_ic chunk bus → fet\_slot | 4 | 19 | rdata flop → 8:1 chunk select → syndrome (15.4) → error flop; and → queue write select → queue |
| fet\_ic line bus → fet\_slot | 2 | 4 | rdata flop → line-buffer load select → line buffer |
| fet\_ic grant, result and data lead → fet\_slot | 1 | 4 | flops → the slot’s wait state and lead copy |
| fet\_slot quiet, active, beat ready → fet\_ctl | 1 | 6 | flops → ack, wake and arbitration flops |
| fet\_slot beat data → fet\_ctl | 4 | 6 | lane-PC flops → 4:1 beat select → fet\_ctl’s 4:1 slot select → payload flop |
| fet\_ctl migration grant → fet\_slot | 1 | 2 | flop → the slot’s beat counter |

**Paths inside fet\_slot to watch.** The min-PC tree, about 40 NGD, is two registered stages (F11). The group-mask compare and its fanout of 32 run about 7 NGD plus the inverter tree. D’s window select, two lengths and head advance run about 15 NGD, with the jump add beside them. The redirect’s t+1 runs from the capture flops through the checkpoint’s 4:1, the fall-through add and the 23-bit pick compare to the lane-PC D pins, about 20 NGD. The ITLB and tag compare (F11’s A1, about 14 NGD) now span c0 and c1, so neither is near 25.

**6. Clock-gate groups (CG-5, from each module’s own flops).**

| Module | Group | Flops | Enable (own flops) | DCGE |
| --- | --- | --- | --- | --- |
| fet\_slot | lane PC i (× 32) | 23 each | U’s issue flop × group mask bit i, or a redirect, rewind, launch or restore write | written only when it changes |
| fet\_slot | divergence masks | \~160 | a park, release, exit, ret, fault, redirect, launch, restore or demotion event | rare |
| fet\_slot | checkpoint k (× 4) | 911 each | allocation of k at U | rare |
| fet\_slot | checkpoint waiting bits | 128 | ccv\_syu\_fet\_rel’s valid flop, or an allocation | rare |
| fet\_slot | queue chunk j (× 3) | 128 | A’s write to j: the slot’s lead copy or a line-buffer read, × the write pointer | one chunk in 3 a write |
| fet\_slot | line buffer | 1,115 | the slot’s data-lead copy, or the fill valid flop × its id match | once a line |
| fet\_slot | epoch array | 96 | the redirect channel’s valid flop | rare |
| fet\_slot | min-PC and merge-PC stages | \~270 | a lane PC or an eligibility bit changed last cycle | FI measures |
| fet\_slot | sender payloads | 2 × 162 | cr\_src’s own form, from D’s issue flop | as cr\_src |
| fet\_ic | rdata flop | 1,096 | the c1 stage’s read-valid flop, a cycle on | once a read |
| fet\_ic | fill flop | \~1,070 | ccv\_mlc\_fet\_ifill\_rsp’s valid flop | once a fill |
| fet\_ic | ITLB entry e (× 8) | 75 each | the walk’s valid flop × the victim pointer = e, or an invalidate | rare |
| fet\_ic | valid bits, pseudo-LRU | 256, 192 | per set group: a fill, an invalidate or a hit in the group | FI sets the grouping to meet 75% |
| fet\_ic | array clock gates | 8 banks, tag RF | ce, we and re from the c0 and fill flops (MACRO-4) | at least the fanout floor |
| fet\_ctl | migration payload | 1,056 | the grant flop | once a beat |
| fet\_ctl | CSR registers | per Q-47 | the CSR write decode | about 100% |

- Control flops are under the 2% allowance: the request and wait state, queue pointers, the beat counter, and the arbiter, about 40 a module.
- Each shared channel’s valid capture and kill\_valid’s capture is one ungated flop per module.
- The reset is flopped once per module before use (RST-1) and lands at every endpoint in the same cycle (RST-2).

**7. Kill, ack, invalidate and wake.**

- Each module captures kill\_valid and, a cycle later, the mask and epoch itself (CG-5). F14 (1) and F15 (9) then hold:
  - at t+1 no slot issues;
  - at t+2 each killed slot empties its stream, clears its fill and walk wait and holds its checkpoints until its notice, and fet\_ctl clears the parked bits;
  - at the notice the slot clears its checkpoints and sets its counter to full.
- fet\_ctl’s ack flop is set the cycle after every killed slot’s quiet flop is set. CCV\_FET\_KILL\_ACK\_BOUND is unchanged.
- Each slot keeps its own copy of the held kill mask, which drops messages for a killed warp until its relaunch (F15 (22) (f)). The checker asserts the copies agree with fet\_ctl’s.
- **Invalidate (F9).** fet\_ic clears its valid bits and the ITLB in one cycle and poisons the outstanding fills and the walk. Each slot clears its line buffer and queue. fet\_ctl answers from a flop once fet\_ic reports that nothing issued before the clear can install.
- **Wake.** fet\_ctl flops the inbound wakes once. It drives each outbound wake from the slots’ active flops and fet\_ic’s outstanding state, at least CCV\_WAKE\_LAT ahead: a launch’s first send is 8 cycles after it lands.

**8. Checker (CCV\_CHECK).**

- The four epoch-array copies are equal, and the kill-mask copies are equal. Each has a negative control that perturbs one copy.
- F13 (3)’s assertions carry over as properties at the ports:
  - the fairness bound;
  - credit conservation;
  - no lane in two beats;
  - no ckpt\_free and no old-epoch redirect after a warp’s notice, and nothing after a kill’s notice until relaunch;
  - a ckpt\_free names only a live checkpoint (V-46).
- Also asserted:
  - a fill or rdata loads a slot only while it waits on that id;
  - fet\_ic never grants a read that meets a fill’s write;
  - the queue never overflows;
  - instr bytes past length are 0, and warp\_id is 0 while valid is clear (F15 (25)).
- The formal flow takes the same properties once IN adds rtl/fet (a row FA raises with FI’s first unit).

**9. Order of work for FI.**

1. **The model first.** Item 0’s timeline:
   - c0 to c5, the 2-cycle port at 64 sets (a knob for 32 sets, a line every 4 cycles);
   - the early next-line request;
   - the fill’s D at t+1;
   - the microtests’ new figures.

   FI reports S1 and the 74 kernels against today’s, and FA rules on the cost.
2. fet\_ic against the macros, with its own bench: the request, hit, miss, fill and walk paths and the replay.
3. fet\_slot: A, the queue and the line buffer, D’s lengths and predecode (ccv\_op\_slots), U and the senders.
4. fet\_slot: the divergence state, the trees, P, the merge and fairness.
5. fet\_slot: the checkpoints, the redirect, ckpt\_free and the releases.
6. Launch, restore, demotion and fet\_ctl’s migration sender; then kill, the ack and the invalidate.
7. ccv\_fet, which replaces the FET stub in the SV top behind CCV\_FET\_IMPL, as the model did.

Each step lands with its units and its negative controls. The model stays the reference: the SV-hosted run of the RTL must equal the model’s cycle for cycle at FET’s ports on every kernel.

**10. FI-20’s seven cycles (FA, rev 137).** FI’s reading stands in each, except (2) and (7).

1. **A fill against a read.** fet\_ic grants no read at c0 = t or t+1 of a fill’s landing, so no read’s ce falls at t+1 or t+2. If a read granted at t−1 has its ce at t, the fill’s write moves to t+2, and a bin counts each moved write. The slots still load at the end of t. Taking the fill’s valid at t−1 onto the c0 flop’s D side would also meet CG-5, but the C++ host shows the fill at t, and FI’s form keeps the hosts alike.
2. **Fills a cycle apart: the older install is dropped, not buffered.** FET does not rely on MLC spacing its fills. fet\_ic’s fill flop holds the newest fill. A fill that lands before the previous one is written replaces it, and the older one is not installed. Its waiting slots loaded at its landing, so the only cost is a later miss on that line. The bin fill\_install\_dropped counts it, in place of FI’s assertion. A second fill flop (about 1,070 flops) is not worth a rare case.
3. **ccv\_fet\_mlc\_ifill and ccv\_fet\_miu\_itlb\_req leave at c2**, from c1’s flop, a cycle later than today on a miss. Confirmed.
4. **The early request applies to every line-buffer miss A meets.** Confirmed. Queue room gates only the chunk’s entry at c4 and A’s line-buffer reads.
5. **The 32-set knob.** Confirmed as FI reads it:
   - the chunk’s half is read at c1 and the other half at c3;
   - the chunk enters the queue at c4;
   - the line buffer takes the whole line at c6, and A reads it from c7;
   - the next grant is at c0 + 4.

   The knob is model-only and stays out of every reported run but its own.
6. **A slot that moves on between c0 and c4 clears its wait,** and c4 loads nothing into it. A miss found at c1 is still tracked, sent and installed. Confirmed.
7. **A fill after a jump: ruled as (6), not FI’s reading.** A slot waits on a line. When A’s next address leaves that line (a jump, a redirect, a switch or a kill), the wait clears. A later fill or hit for it then installs but loads nothing into the slot, its line buffer included; the slot’s own new request covers its new line. While the wait stands, the queue takes A’s next chunk from the fill’s line, at A’s current offset in it. Loading a chunk at a stale offset is the model bug FI fixes.

Also confirmed: the model takes the I-cache, ITLB, chunk and queue sizes from the generated params, and derives one access a line or two from CCV\_MACRO\_SRAM\_MIN\_BYTES (FA-36 (2)). Until TI’s FA-36 (1) lands, FI’s figures name the 64-set setting they ran under.

**11. Step 1’s cost, and the I-cache’s size (FA, rev 138; FI’s re:FA-36).** This item wins over F16 (0) and over every 32 KiB figure in F16.

- **The cost is accepted.** Step 1 (FI, 1a06f2a00) costs S1 10 cycles (+0.06%), within the architect’s 0.2%: no prefetch and no second line buffer. Across the 68 kernels that finish in every arm it is -0.03% at 32 sets and +0.13% at 64. stream’s +4.4% to +5.1% is its 60 redirects, each 2 cycles later (t+8 against t+6), which F16 (0) priced.
- **The I-cache stays 16 KiB: 32 sets, 4 ways, 128-byte lines, in 4 banks of 256 x 137, two accesses a line.** F16 (0)’s own rule brings it back: 16 KiB returns if its port-lost cycles are within the bar. On S1 they are none (16074 cycles at both sizes), and across the kernels the two sizes differ by less than the OOE timing noise between the arms. 32 KiB would double the SRAM for no measured gain. CCV\_FET\_ICACHE\_SETS stays 32; FA-36 (1) is withdrawn.
- **Geometry.** A way’s half line is one 128-bit word in each of the 4 banks, at word address {set 5, way 2, half 1}. The index is VA\[11:7\]; the tag is PA\[47:12\], 36 bits. The tag array stays a ccv\_common\_rf\_1r1w\_be, now 32 words x 160 bits (a way’s 36 tag bits, parity and 3 pad bits, 5 bytes; 640 B, over the 512 B minimum). Valid bits 128, pseudo-LRU 32 x 3, the rdata flop 4 x 137 (half a line). fet\_ic is about 2,900 flops; FET about 33k, plus 16 KiB of SRAM and a 640-byte register file.
- **Timeline: F16 (10) (5) is now the design.** c0 grants; c1 compares the tag and reads the chunk’s half (ce at c1); c3 reads the other half (ce at c3). The chunk enters the queue at c4, so a line-buffer miss that hits still costs 4, redirect and launch on a hit still leave at t+8, and restore at t+9. The line buffer holds the whole line from the end of c6 and A reads it from c7. The port’s next grant is at c0+4: a line every 4 cycles.
- **A fill writes two halves**, at the first two legal ce from t+1 (t+1 and t+3 when nothing moves them). The first write clears the victim way’s valid bit; the second writes its tag and sets valid. No read is granted whose ce falls next to either write (F16 (10) (1), now for both writes). A fill that lands before the previous fill’s second write drops the rest of the older install (F16 (10) (2)’s rule and its bin, fill\_install\_dropped). The dropped way stays invalid, and the slots the older fill fed loaded when it landed all the same.
- **What reopens the size is the port.** F1 puts its load at about 74% of a line every 4 cycles at DEC’s cap (37% at 64 sets). FI keeps a bin of the cycles a slot’s request waits for a grant (port\_wait) beside lb\_load\_wait. If any kernel in the suite, or F13’s 32 KiB stress kernel once it runs, loses more than 0.2% of its cycles to port\_wait or to capacity misses, FA re-prices 32 KiB against it and brings Daniel the figures.
- **FA-36 (2) becomes a derived count.** CCV\_FET\_ICACHE\_LINE\_ACCESSES is 1 when sets x ways x chunk bytes is at least CCV\_MACRO\_SRAM\_MIN\_BYTES, else 2. A require holds sets x ways x chunk bytes x accesses within CCV\_MACRO\_SRAM\_MIN\_BYTES and the macro’s maximum. FI derives it in the model now and reads the param once TI lands it.
- **FI-20 was ruled in F16 (10), rev 137.** FI’s build follows it except in two places. (2): it asserts that fills land at least 2 cycles apart; instead, the older install is dropped and binned, as above. (7): a fill whose slot has left the line loads nothing into it, because leaving cleared the wait.

**12. A slot that leaves its line while its own fill is out looks up the new line at once (FA, rev 139; FI-21).** It re-enters arbitration when its wait clears, as any slot does. A hit loads it at c4 as usual and needs no fill id. A miss takes the retry result that F16 already has, holds the miss in its wait state, and asks again at the first c0 after its own fill lands; the ifill then leaves at c2 of that request. It does not poll. This is not a rare case: the early request (F16 (0)) sends a miss for the next line whenever A takes a line’s last chunk, so a cold loop whose back edge sits in a line’s last chunk jumps back while that fill is out. Under FI’s reading it would wait out the whole MLC fill for a line that hits. fet\_ic gets no new path, only the existing retry. One fill a slot (F3) still holds. Bins: lookup\_during\_fill (hits and misses kept apart) and lookup\_retry. The microtest jump\_wait changes to show a hit loading at c4 while the fill is out, and a miss asking at the first c0 after the landing.

**13. The I-cache is 64 KiB, and its timing closes at 128 KiB (Daniel, 2026-12-18; FA, rev 140).** This item wins over F16 (0) and (11) and over every other I-cache size in this tab. Daniel’s ruling: “These sizes are too small. I don’t want any black eyes from programs that don’t fit in the cache - we should not assume that our kernels are representing the full space of possibility. Go to 64kB at least. It might be smart to converge timing at 128k to make sure that we have headroom.” The 74 kernels do not size the I-cache. Its size is set for general-purpose code, as F13 already said of its stress kernel.

- **Geometry at 64 KiB: 128 sets, 4 ways, 128-byte lines, in 8 banks of 512 x 137 (8 KiB of data each).** A way’s line is one 128-bit word in each bank, at word address {set 7, way 2}, so a line is one access and the port serves a line every 2 cycles: F16 (0)’s timeline, c0 to c5. The index is VA\[13:7\]; a way is 16 KiB, inside the 64 KiB page offset, so there is no alias. The tag is PA\[47:14\], 34 bits. The tag array is a ccv\_common\_rf\_1r1w\_be of 128 words x 160 bits (2,560 B; a way’s tag, parity and pad in 5 bytes). Valid bits are 512 flops (F9’s one-cycle clear); pseudo-LRU is 128 x 3 flops. fet\_ic is about 4,300 flops; FET about 35k, plus 64 KiB of SRAM and a 2,560-byte register file.
- **Timing closes at 128 KiB as well: 256 sets, 8 banks of 1024 x 137, index VA\[14:7\], tag PA\[47:15\], 1,024 valid flops and 256 x 3 of pseudo-LRU.** fet\_ic is written for CCV\_FET\_ICACHE\_SETS from 32 to 256. Its NGD budgets and clock-gate groups must hold at 256 sets as well as at the shipped 128. The paths that grow with sets are the valid-bit and pseudo-LRU reads (an 8-bit index mux at 256) and the fill’s victim choice. Each is flopped at c0 off fet\_ic’s own index lead, beside the tag RF read, so c1’s compare sees flops at either size. IN gets a row for a second fet\_ic configuration at 256 sets in check-ngd and check-cg once FI has fet\_ic’s first RTL.
- **What goes back.** F16 (11)’s 16 KiB, two accesses a line, the fill’s two-half write and its valid rule apply only when the derived count CCV\_FET\_ICACHE\_LINE\_ACCESSES is 2. FI keeps that path behind the knob; the shipped design has one access a line. F16 (11) (1)’s cost acceptance, (8)’s FI-20 fixes and F16 (12) stand at every size. The FI re:FA-36 bar of F16 (11) (6) is withdrawn: the size no longer rides on the kernels.
- **Knob values.** CCV\_FET\_ICACHE\_SETS is 128 by default; the model runs at 32, 64, 128 and 256 for comparison only. Reported figures name the setting they ran under.

**14. A restore’s t is its last beat (FA, rev 141; TI-917, FI’s re:TI-917).** Under TI-917 the migration state crosses ccv\_pca\_fet\_mig and ccv\_fet\_pca\_mig in beats of CCV\_W\_MIG\_BEAT bits: CCV\_FET\_MIG\_BEATS of them, 5 today, sent in order with one credit each. In every FET latency that a restore starts (F12 to F14, F16 (0), restore at t+9), t is the cycle the last beat lands. FET cannot act on a partial state: pc\_upper, the fairness fields and the live mask follow every lane PC in the packing, so the last beat carries fields that every lookup needs. A beat for a warp that a kill has dropped is dropped whole, as kill\_restoring drops the state today. On the send side, pca\_free holds only while a whole state can go. A kill that cancels a demotion cancels its queued beats too, at the same t+2 (pca\_mig\_cancel\_kill). The beats come in order with none missing, and FET checks that. Whether beats count against CCV\_MIGRATION\_CYCLES is WA’s (FA-8); TI-917’s require that beats <= CCV\_MIGRATION\_CYCLES holds them within it.

### F17. M0’s report, and backward-taken prediction (FA, rev 142; FI-23, FA-37)

1. **The +3.24% against the stub is accepted.** S1 with FET’s model is 16074 cycles, against 15570 with the stub (64 clean kernels: +2.37%). Both causes are this tab’s latencies, not slack in the model, and the M0 microtests hold them exactly. (a) A kernel’s cold start costs about 10 cycles: the ITLB walk, then the miss through F16’s c0 to c5 and the fill. The stub charges neither. (b) loop’s 99 mispredicts each cost F6’s t+4. The stub’s timing is a placeholder (“What the S1 model does today”), so a model slower than the stub is not a defect. The PF row F13 opens is FA-37, below.
2. **No cycles against ccv-sim.** Its oracle counts no cycles, so F13’s “cycles against ccv-sim” figure is dropped until a cycle source exists. FI reports S1 and the per-kernel table against the stub, plus one run under CCV\_FET\_PERFECT, which bounds what the cold path costs.
3. **Backward-taken, forward-not-taken (BTFN), measured as FA-37.** This is F5’s owed gain, and loop is where it shows. FI adds a model-only knob, CCV\_FET\_PRED=btfn. Under it, a guarded direct branch whose offset is negative is predicted taken at D. It forms the target on the jump’s adder and pays the jump’s one-cycle bubble (F5). It keeps its checkpoint, with pred\_taken 1, as a jump with a checkpoint does (F15 (5)). A forward branch stays not-taken. BTFN suits F1’s min-PC pick: a backward target is the lower PC, so after a divergent loop branch the redirect’s pick goes to the target side whichever way the guess fell. At D the cost is pred\_taken = jump OR (branch AND the offset’s sign bit), about 2 NGD, on a path that already selects the jump’s target. FI reports S1, the 74 kernels and the mispredict count against uniform not-taken. If S1 gains more than 0.5% and D’s NGD holds, FA approves it as v1’s predictor under Daniel’s bar, and TI makes the knob a param. Expected: loop’s 99 redirects fall to about 1, about 400 cycles, 2.5% of S1. A-42’s uniform not-taken would then be superseded; that is AR’s to record. OA confirmed it (OA 726; no OOE change): pred\_taken 1 is correct only when every lane of the group takes. Otherwise OOE redirects with taken\_mask and the target, and sends no fall-through PC. FET sends the group’s lanes that did not take to its own fall-through, formed from the checkpoint at t+1 (F6), just as for a not-taken branch that some lanes took. ret is unchanged. FA’s earlier wording, that OOE redirects the lanes that fell through to the fall-through PC, is corrected by OA 726 as above (FA-37).

4) **BTFN is approved as v1’s predictor (FA, rev 147; FA-37, on FI’s figures at FI rev 58).** It replaces F5’s uniform not-taken for guarded direct branches, and A-42 is superseded; AR records it.
   - **Figures** (C++ host, MIU stub, 32 sets). S1 falls from 16074 to 13611 cycles (-15.3%), all of it in loop: 4422 to 1959 cycles, and 99 mispredicts to 1. Over the 74 kernels, mispredicts fall from 1455 to 217. On the 63 kernels clean in both arms, cycles fall 4.14%. That is far past Daniel’s 0.5% bar. D’s added logic is one AND-OR on the offset’s sign beside the jump’s target select. F11’s D budget is re-checked on the RTL, and if it fails there, the approval comes back here.
   - **F17 (3)’s estimate was low.** A mispredict costs about 25 cycles, not t+4: F6’s t+4 starts when the redirect lands, and the branch waits about 28 cycles for OOE’s resolution before that. So prediction is worth more to this core than F5 assumed. A small history predictor is a later PF row, to be opened once a kernel’s mispredicts are mostly forward branches.
   - **When the default flips.** Under BTFN, rokill fails once. OOE returns a credit for a slot after its warp’s kill notice, which is FI-18 (b)’s class (OI’s open fix), reached on BTFN’s timing. So FI keeps the knob until OI’s fix lands and rokill is clean under BTFN. Then TI adds CCV\_FET\_PRED\_BTFN = 1 (0 is uniform not-taken, kept for comparison runs only), and the model and RTL read it.
5) **The cold path, under CCV\_FET\_PERFECT.** S1 is 15649, 425 cycles (-2.64%) below the model and 79 (+0.51%) over the stub. This confirms (1): the stub’s lead over the model is the cold path, and no more is owed here.
6) **Switch through the I-cache: d+7, confirmed** (FI-24). The trigger is evaluated at d; P runs at d+1 and A at d+2. On a line-buffer hit D comes at d+3 (F14). A miss that hits in the I-cache adds F16’s +4, so D comes at d+7. The figure goes in the lat table as a stated latency.

**7) Prediction counters, and the jump’s checkpoint (AR 603; FA rev 187; rev 150).**

- *Counters, in the model only (FI).* Under CCV\_FET\_BINS, per kernel:
  - **branch\_resolved:** guarded branches counted where OOE resolves them, at a ckpt\_free or a redirect for a branch’s checkpoint, not at D. So the wrong path drops out and the denominator is exact. A jump’s checkpoint is counted apart, as **jump\_resolved**, since it always resolves taken.
  - **mispredict\_fwd** and **mispredict\_bwd:** each branch redirect, split by the sign of the branch’s offset. The model keeps the sign beside each checkpoint; the RTL carries no such bit.
  - **mispredict\_div:** a branch redirect whose taken\_mask is neither empty nor the whole group mask the checkpoint saved.
  - **ind\_resolved** and **mispredict\_ind** (rev 152; FI rev 71, AR 604 (1)): ind\_resolved counts a ret’s or register jump’s checkpoint resolved, by the same rule as branch\_resolved. mispredict\_ind counts one of those resolutions whose target FET did not predict, or predicted wrong. Until F18’s return stack and indirect table exist, FET predicts no target, so every ret counts here, as AR 604 (1) has it (“a ret counts as one until it is predicted”); redirect\_ret stays its own bin. Predict-correct = 1 − (mispredict\_fwd + mispredict\_bwd + mispredict\_div + mispredict\_ind) / (branch\_resolved + ind\_resolved). jump\_resolved stays outside the measure: BRA, C\_BRA and CALL cannot mispredict.
  - **ckpt\_full\_jump:** the ckpt\_full cycles in which at least one live checkpoint is a jump’s. It bounds what a jump without a checkpoint could win back.
  - Each has a microtest with a negative control: swapping the branch kind or the offset’s sign must move its bin.
- *Signals.*
  - The dynamic-prediction row’s signal is mispredict\_fwd over branch\_resolved, once a clean kernel’s mispredicts are mostly forward (F17 (4)).
  - The predicted-mask row’s (which carries PF-24) is mispredict\_div.
  - PF-17’s is ckpt\_full with BTFN on.
  - Their PF numbers are as AR’s row settles them; MA’s PF-70 came first.
- *The jump’s checkpoint stands* (F15 (5), OA 702): OOE resolves a jump as a branch, so the checkpoint is the contract, and F5’s no-checkpoint sentence is superseded. A jump without one comes back only through a PF row, opened if ckpt\_full\_jump is a material share of ckpt\_full on clean kernels. It is a three-block change: OOE needs an always-taken jump path (OA), DEC needs sched\_attr.branch = 0 for it (EI), and FET drops the checkpoint.
- *loop under BTFN* holds all four checkpoints for 304 cycles (AR 603), about 15% of its 1,959. This is expected:
  - BTFN predicts loop’s branch right, so fetch runs ahead.
  - Each iteration’s checkpoint then waits about 28 cycles for OOE’s resolution (F17 (4)).
  - So four checkpoints cover about four iterations.
  - It is PF-17’s signal, real now where AR-24 found none behind PF-15’s hold.
  - PF-17 stays deferred for v1, because more checkpoints cost OOE’s RAT checkpoints (152 bits each) as well as FET’s 911-bit ones, and widen checkpoint\_id.
  - FA brings the ckpt\_full and ckpt\_full\_jump figures over the kernels to AR for PF-17. A count change needs OOE’s figures too.

**F17 (8), the warm region** (rev 151; AR 608, DA rev 164; FA register rev 194). The 97% floor binds performance workloads only: coremark32, coremark128, and each one added later. Each is scored on its warm region. Functional kernels are reported, but are not held to the floor.

- **Region.** A performance workload names a boundary PC. Each warp’s warm region starts at that warp’s first execution of the boundary PC on the correct path and runs to the warp’s exit. A resolution is warm when its branch comes after the warp’s boundary instruction in program order; the cycle it resolves in does not matter. The floor’s figure is predict-correct over the warm resolutions of all the workload’s warps. A resolution here is a guarded branch’s or a ret’s; an unguarded jump (BRA, C\_BRA, CALL) is left out, although it takes a checkpoint and counts in branch\_resolved, because it cannot mispredict (FA register rev 255, re:FI on CP-131). Every floor in F18 (1) was set by predsim on that count. Counting jumps would lift pathtrace on 78adcee from 62.62 to 70.56 with no prediction behind it. A ret is correct when FET’s predicted target equals its resolved target, whether OOE redirects it or not. Until OOE’s ptgt compare lands, every ret redirects; that is OOE’s interim cost, counted in cycles and in mispredict\_ind (FA register rev 256). A workload with no boundary counts every resolution as warm.
- **CoreMark.** The compiler peels the first iteration. Iterations 2 to N loop at L355c (kernel.s 0x355c, oracle pc 0x455c at today’s pin), which is the boundary. The kernel runs N ≥ 2, set by the iteration poke at word 0x20030.
- **Warm by difference, a fallback only (rev 156: CP-119 gives every workload a boundary PC, the tracer’s included, so no workload uses this form today)** (rev 153; CP-118, FA register rev 197). A workload may instead pair two exports of one image that differ only in pass count, with an identical first pass. Its warm counters are run(k) − run(1), each bin subtracted. That is exact on a one-warp shape, apart from a few exit-tail branches. On a multi-warp shape a fast warp’s pass 2 overlaps the others’ pass 1 and trains the shared tables, so such a shape names a boundary PC instead. The tracer uses this form: pathtrace (4 samples a pixel) less pathtrace-spp1 (1 sample), 16x16 on one warp of 32 threads, giving 54,658 warm resolutions. Its cfg names the base export (TI).
- **Size.** A workload’s warm region needs at least 20,000 resolutions. CoreMark at N = 2 gives 67,526 for coremark32 and 270,104 for coremark128.
- **Bins.** Every F17 (7) bin has a \_warm twin counted by this rule, and so does each F18 stall bin. The model may take the boundary from the oracle, since a model-only counter is a check: a branch is warm when its oracle seq is at least the seq of its warp’s first record at the boundary PC. CP’s launch.txt carries the boundary as \`warm \<record pc>\` (CP-119, from compiler 5d07cbb). CP’s export finds it as the first record pc where a one-pass and a multi-pass run of the image part, checks that the one-pass run never issues it, and fails below 20,000 warm control records. kernel.cfg’s WARM\_PC equals it (TI). The pc moves with every build, so it is read from launch.txt, never from this spec.
- **Measured** (predsim2, update delay 0, N = 2, warm region), as BTFN / TAGE / TAGE + local / large: coremark32 63.0 / 95.7 / 96.96 / 97.71; coremark128 63.0 / 96.0 / 97.5 / 97.99, flattered by its identical warps. F18 sizes against the warm figure and reports whole-run and cold-region figures beside it.
- **The tracer misses the floor at every rung** (rev 153; FA register rev 197, with AR for Daniel). Warm, by difference: BTFN 46.7 / TAGE 63.0 / TAGE + local 62.6 / large 62.5. 28.1% of its resolutions split the warp’s lanes. PF-72’s rungs lower it (53.5 to 59.9), and even a perfect split predictor would reach only 90.6%. Each lane scored as its own thread, a CPU’s view, gets 84.2%. The misses are BVH traversal’s stack-loop exit, leaf test, back edge and slab test. Until Daniel rules, F18 is sized against CoreMark, and the tracer is reported.

### F18. The predictor, v1 (FA, rev 157, a first draft for AR; AR 604, 607, 611, 613; DA revs 162, 166 to 168; FA register revs 191 to 205)

F18 replaces F5’s and F17 (3)’s prediction rules once FI’s model meets the floors in (1). Until then CCV\_FET\_PRED stays btfn. Everything sized here is *prov.*, and every size beyond the floors is tuning under Daniel’s S1 bar (AR 611, 613).

**1) Floors (AR 613, DA rev 168).** Each figure is warm predict-correct by F17 (7) and (8), with a lane split counted as a mispredict (DA rev 162; Daniel, 2026-12-25: a floor counts every resolution, whether the lanes agree or split, and where meeting it needs divergent prediction the spec shows that plainly, in the table after this one). F18’s design must meet every floor in FI’s model. All are provisional until block indexing and FI’s model re-base them (AR 616 (6), AR 617); “firm” marks a predsim figure FA does not expect to move. A larger table, a better chooser, PF-72’s per-lane prediction or any other rung goes by the S1 bar like any performance idea.

| Bench | Floor (rev 202) | Status | Basis: predsim7 runs (13) exactly (block indexing, fold hashes, same-tag rule, duplicate filter) on the design in (3), with updates delayed 16 branches, less 0.3 (FA register rev 215). The earlier basis, predsim6’s random hash, is in parentheses. |
| --- | --- | --- | --- |
| coremark32 (-priv, N = 2) | 98.6 | firm | 98.90 (97.20) |
| coremark128 (-priv, N = 2) | 98.4 | provisional | 98.68 (96.29; 94.15 without the filter and the same-tag rule) |
| front end (CP-120) | 91.7 | firm | 92.00 (90.31). What remains is the lexer’s and the symbol lookup’s data-dependent tests (FA register rev 202) |
| tracer (CP-118’s port) | 62.2 | firm | 62.53 (62.51). 28.1% of its resolutions are lane splits. Release 18788c3, warm 0x4ac6 |
| tracer, production forms (CP-121, compiler 885d950, warm 0x4d70) | pathtrace-prod 62.8, pathtrace-prod-mw 63.1 | firm | 63.12 and 63.39 (62.97, 63.22). 21.9% and 22.0% of their resolutions are lane splits |

The 0.3 covers the gap FA has seen between FI’s model and predsim (FI rev 73). The direction predictor’s storage against its warm rate on the four benches is in FA register rev 203: 9.8 KB to 176.5 KB. The design in (3) is the knee; 176 KB gains under a point.

**Where divergent prediction is needed (Daniel, 2026-12-25; FA register rev 243).** A predictor that gives a group one direction is wrong on every split. On a bench it cannot exceed 100 less the split share; call that the ceiling. Every figure here is at 24.7 KB, warm. The last column says whether F18, which predicts one direction per group, meets the floor. Where it cannot, only divergent prediction (PF-72) or a re-based floor closes the gap, and that is Daniel’s choice through AR. Lane-agreeing is predict-correct over the resolutions that did not split, reported beside the floor, never instead of it.

| Bench (build) | Split share | Ceiling | F18 (lane-agreeing) | Floor | Met without divergent prediction? |
| --- | --- | --- | --- | --- | --- |
| coremark32, coremark128 (885d950) | 0 | 100 | 98.95, 98.95 | 98.6, 98.4 | Yes |
| front end (548a464) | 0 | 100 | 92.03 | 91.7 | Yes |
| tracer (885d950) | 28.13 | 71.87 | 62.55 (87.03) | 62.2 | Yes |
| tracer (548a464) | 25.74 | 74.26 | 65.83 (88.65) | 62.2 | Yes |
| pathtrace-prod (885d950) | 21.87 | 78.13 | 63.27 (80.98) | 62.8 | Yes |
| pathtrace-prod-mw (885d950) | 22.0 | 78.0 | 63.36 | 63.1 | Yes |
| pathtrace-prod (548a464, the layout pass) | 40.81 | 59.19 | 48.58 (82.07) | 62.8 | **No: the ceiling is under the floor** |

The 97% goal (AR 604, before AR 613’s per-bench floors) is above every tracer’s ceiling, so no tracer reaches it without divergent prediction. On pathtrace-prod at 548a464, F18 predicts the lanes that agree better than on the base (82.07 against 80.98). The whole loss comes from splits. CP’s layout pass makes reconvergence work: issue groups fall from 3.67M to 1.41M (AR 623). More lanes then reach each branch together, so more of its resolutions split. That build is the one CP ships by default. Daniel chose (a) (DA rev 173, AR 633). pathtrace-prod’s floor, and -mw’s, which misses 63.1 at 12 KB on 885d950 (62.98), become each one’s warm rate in FI’s model less 0.3. That rate is taken on the release TI pins, at 12 KB and 24 checkpoints, once FI’s cycles confirm the layout’s gain. Until then, predsim gives pathtrace-prod 48.61 at 12 KB on 33c866c (548a464’s form), so a provisional floor of 48.3; -mw’s waits on its oracle. Divergent prediction stays a study. The two ways were: (a) re-base the floor on 548a464 once FI’s FA-44 cycles show the layout pass’s net gain; or (b) make divergent prediction (PF-72) a v1 rung, sized under the S1 bar. Today (b) does not close it. On pathtrace-prod at 548a464, warm, at 23 KB, every PF-72 rung scores below the base’s 48.51: last mask 44.98, group 39.60, per lane 39.31, lowest-n 47.54, trip 33.57. 176 KB moves each by under 0.4. Earlier builds gave the same result (AR 606/607). A perfect split predictor would reach 89.4, so the headroom is real, but no rung FA has measured reaches it: a divergent loop’s split changes its mask from one instance to the next. Until a rung beats the base, FA recommends (a). It also runs the layout pass’s tracer twin when CP releases it.

**2) Shape: a prediction stage B ahead of A, through a fetch-target queue.** This removes D’s taken bubble and the stop behind a ret, which AR 607 calls defects. AR accepted F18 at architecture in AR 617; what is owed is FI’s model, its floors, its penalty with B’s refill and S1’s IPC, and Daniel’s answer on the area in (12).

- **Blocks.** For each slot, B predicts *fetch blocks*. A block runs from the slot’s predict PC to the end of its 32-byte aligned window, or to the first control instruction predicted taken, whichever comes first. B writes each block to the slot’s fetch-target queue (FTQ, 4 entries). A block holds its start PC, its end, the next PC, and for each control it lists: the offset, the kind, pred\_taken and the predicted target.
- **A follows the FTQ.** Today A reads chunk + 16 (F1). Under F18, A reads the chunks of the FTQ’s head block in order, one a cycle under the same room rule, and goes from a block’s last chunk to the next block’s first chunk with no lost cycle. A waits only on an empty FTQ. D and U keep their rates and rules. For each control instruction, D takes pred\_taken and the predicted target from its block.
- **B’s pipe.** B1 indexes and reads the BTB, TAGE, base, chooser and local-history tables. B2 compares tags, reads the local table and the RAS. B3 selects, forms the next PC, updates the history and writes the FTQ. A slot’s next lookup starts the cycle after its B3: a 3-cycle loop per slot (CCV\_FET\_BP\_LOOP, 3; the model also runs 2, to price a faster loop). At up to 32 bytes per block, that is about 10.7 bytes a cycle a slot, against D’s 6.5 at two instructions a cycle.
- **Two lookups a cycle.** B runs two pipes shared by the four slots, which are picked round-robin among slots with FTQ room. Each structure is banked two ways by a window-address bit, and on a bank conflict the later lookup waits a cycle. L0 (rev 170; AR 616 (2)): each slot also has a 16-entry next-block predictor in flops, fully associative by block start PC and LRU. It holds the block’s end, its next PC and its taken control’s kind. In B0, the cycle before B1, an L0 hit gives the next block at once, so a slot alone gets a block a cycle. B3 confirms it, or overrides it and flushes the FTQ behind it. The L0 loop is one cycle: a 23-bit compare over 16 entries and a 16:1 select. On warm short blocks (4 instructions or fewer, which B’s 3-cycle loop would starve D on), 16 entries hit 71% on coremark32, 43% on the front end and 85% on pathtrace-prod (32 entries: 72%, 74%, 85%). An L0 miss on a short block is l0\_miss, capacity class, sized under the S1 bar as AR 611 has it for the BTB.
- **Restarts.** A redirect, switch, launch or restore starts the stream as today: F1’s and F6’s timings are unchanged, and A reads sequentially from the stream PC. B’s first lookup for the new PC starts at A’s first cycle. When that block lands, A follows it. If A has already read past a taken control in it, A’s later chunks leave the queue and A goes to the block’s next PC. D holds a control instruction until its block has landed (issue gate term (5)), so a control is never issued unpredicted. Each cycle D waits for that counts in bp\_late.

**3) Structures.** These are shared by the four slots unless marked per slot, and the RTL holds them in MACRO-1 forms; F16 places them.

| Structure | Size | Notes |
| --- | --- | --- |
| BTB | 1,024 windows of 32 B, 4-way, pseudo-LRU. Each entry has a tag of 10 bits, a half bit (a window takes up to two ways for its four lowest controls, (14); rev 227) and two control slots, each with offset 4, length 2 (2, 4, 6 or 8 bytes, for a call’s return address and a block’s end; FI-28 (8)), kind 3 and target 23 (a direct control’s target, or a ret’s or register jump’s last resolved target, (4)). About 9.5 KB | Kinds: branch, jump, call, ret, register jump |
| TAGE base | 4,096 x 2 bits | Indexed by PC |
| TAGE tagged tables | 5 x 2,048 x (tag 10, counter 3, useful 2) | Histories 4, 8, 16, 32 and 64, plus 16 bits of path |
| Local histories | per slot, 256 x 16 bits | Indexed by PC |
| Local table | 8,192 x 2 bits | Indexed by a hash of the PC and the local history |
| Chooser | 4,096 x 2 bits | Indexed by PC |
| RAS | per slot, 8 x 23 bits | flops |
| Global and path history | per slot, 64 + 16 bits | flops |
| FTQ | per slot, 4 blocks | flops |
| Checkpoint additions | 16 x 141 bits: history 80, RAS top-of-stack pointer 3, valid count 4 and top entry 23, local history 16 and its index 8, the lookup’s provider 3 and its predictions 4 (provider, alternate, TAGE, local) (rev 211; FI-28 (9), (10)) | flops, beside F4’s |

*The 12 KB rung* (AR 618) is v1’s size (DA rev 173, AR 633; FA register rev 253). The 24.7 KB sizes above stay a tuning step under the S1 bar, to be priced once S1 runs. FI’s model has coremark32 0.02% slower at 12 KB and coremark128, cold, 0.45% slower. The floors in (1) stand at 12 KB except pathtrace-prod and -mw, which are re-based as (1)’s divergence paragraph says. It keeps base and chooser at 4,096 x 2, and halves the rest:

- tagged tables: 5 x 1,024 x (tag 9, counter 3, useful 2);
- local histories: 128 x 16 per slot;
- local table: 4,096 x 2.

Under (13) each index loses a bit: r mod 2^9 and the tag folded to 9 bits; local histories 2·(win mod 64) + c; local table 2048·c + ((win ^ (win >> 11) ^ fold(lh, 16, 11)) mod 2048). The direction predictor is 12.0 KB, with arrays of 21.75 KiB in all against 33.75 (178,176 bits). predsim7 `--tbits 10 --tag 9 --lht 128 --lpht 12` runs it (FA register rev 215).

The direction predictor is 24.7 KB (FA register rev 204). Each table row serves both of a window’s control slots, indexed by the window and the history. predsim indexes by branch PC, so FA confirms the floors in this block-indexed form before F18 is final (open, (11)).

**4) Prediction rules.**

- **Branch** (guarded direct) listed in its window: direction from TAGE, the local table and the chooser. If taken, the next PC is the BTB target.
- **Jump and call** listed: taken. A call pushes its PC + bytes(ilen) onto the slot’s RAS. Overflow drops the oldest entry, and each mispredict that costs counts in ras\_over.
- **Ret** listed: B pops the RAS, and the next PC is the popped entry. Once OI-501 lands, the ret no longer stops its group (F5); until then (14)’s interim rule stops it. On an empty RAS, B predicts the target that the BTB’s control slot holds, which is the ret’s last target. That case counts in ret\_btb, and a wrong target is a mispredict (rev 170; AR 616 (3)). After OI-501 no ret stops its group under F18, so a RAS lost on demotion costs mispredicts, not stalls.
- **Register jump** listed: the ISA has none today (ops.json: C\_RET is the only register-target control; FI-26 (4)), so F18 has no indirect table (rev 191). If the ISA adds one, F18 is revisited. For a ret, the BTB’s target field holds the last resolved target, written on its redirect. On an empty RAS, B predicts that held target. When D allocates a ret, it writes the ret’s fall-through as a placeholder, which that ret’s own first resolution overwrites. A listed ret therefore always has a target, and needs no valid bit (FI-26 (5), AR 618).
- **A control the block did not list** is a BTB miss, and D finds it.
  - A jump or call: D redirects B and A to its target (the target add of F5). FTQ and queue are flushed, and the lost cycles count in btb\_miss.
  - A guarded branch: D predicts it by BTFN (F17 (4)), with a decode redirect if backward, also in btb\_miss.
  - A ret: D sends B its kind, B pops the RAS (or, on an empty RAS, D’s own fall-through stands as the target until the ret resolves), and the slot continues there, also in btb\_miss.
  - D allocates the window’s BTB entry for that control.
- **A listed control that D does not find** at its offset, or finds of another kind, is a false hit. D invalidates that control slot and redirects to the block’s fall-through, counted in btb\_false.

All BTB misses, a control’s first encounter included, are capacity stalls, measured and sized under the S1 bar (AR 611). A taken prediction is correct only if every active lane of the group took it, and for a ret or register jump only if branch\_target equals the predicted target (AR-24 (b)).

**5) Predicted targets to OOE.** A predicted ret’s or register jump’s target goes to OOE on ccv\_fet\_ooe\_ptgt, as TI-982 defines it. OOE compares it with RCU’s branch\_target, and a difference is a redirect with stay for a ret.

**6) Speculative history, repair and training.**

- **History.** B3 shifts each listed branch’s predicted direction into the slot’s global history, in block order, up to and including a taken one. Each listed guarded branch also shifts its PC bits 2:1 into the path history, taken or not ((13); rev 191).
- **Checkpoint.** A branch’s checkpoint (F4) also holds the slot’s history as of its prediction, and the RAS top-of-stack pointer and entry.
- **Redirect for checkpoint c.** The slot’s history becomes c’s, shifted by the outcome of the side the redirect picks (F6), and the RAS pointer and top entry come from c. The FTQ is flushed, and B restarts at the picked PC as in (2).
- **Demotion and restore.** These clear the slot’s history, RAS and FTQ. Nothing of the predictor migrates, so ccv\_fet\_pca\_mig is unchanged.
- **Training at resolution.** The ckpt\_free or redirect for a branch trains the tables by a read-modify-write. Each checkpoint keeps the branch’s PC and history for this; the PC is FET’s group PC at the checkpoint. A lane split trains nothing. An update queue of 8 a bank takes the writes in cycles when B does not read that bank. A full queue drops the update, counted in upd\_drop.
- **Allocation.** TAGE allocates on a mispredict, by its usual rule. An allocation that finds its own tag already in the target entry trains that entry instead of re-allocating it (FA register rev 205). Without that rule, coremark128’s sibling warps each re-allocate the same entry.
- **Local histories** are written at B3 with the predicted direction and repaired at a redirect (rev 170; AR 616 (4)). A branch’s checkpoint holds the local history it read (16 bits) and its entry index (8), and a redirect for it writes the entry back as that history shifted by the resolved direction. Training recomputes the local table’s index from those 16 bits and the PC, and the TAGE indices from the checkpoint’s global and path history. Left unrepaired, the speculative write costs coremark32 1.8 points (95.40 against 97.21 at delay 16) and coremark128 1.0 (95.31 against 96.29), so the repair is part of the base design. A duplicate filter drops a TAGE update whose (PC, global history, outcome) matches one of the last 16 applied ((13) has its key), so sibling warps do not train an entry four times (rev 170; AR 615; (12)). The chooser trains when the two halves disagree.

**7) Stall bins.** Each bin below has a \_warm twin (F17 (8)).

- *Target class, defects (AR 607).* By design these stay at zero apart from the cases named. FI reports them, and a figure above zero outside those cases is a defect against F18.
  - taken\_bubble: D lost an issue cycle at a predicted-taken control because the target’s bytes were not in the queue.
  - ret\_stop and ind\_wait: withdrawn (rev 170). Under (4) no ret stops its group. ret\_btb counts rets predicted from the BTB’s held target, and a wrong one is a mispredict. ind\_btb is dropped with the indirect table (AR 618).
  - taken\_bubble counts only where L0 hit or B’s block was already in the FTQ. A short block that L0 misses counts in l0\_miss, capacity class (rev 170; AR 616 (2)).
  - bp\_late: D waited for a block’s prediction on a restart. It is accepted as part of the mispredict penalty (AR 616 (5)), and FI reports that penalty with B’s refill included.
- *Capacity class, tuning (AR 607, 611):* btb\_miss, btb\_false, l0\_miss, ras\_over, bank\_conflict, upd\_steal, upd\_drop, l0\_stand and ckpt\_full; ret\_btb is counted beside them.

**8) Checkpoints.** ckpt\_full is about 9% of coremark32’s warm cycles under BTFN (FI rev 73). A better predictor lets fetch run further ahead, so ckpt\_full rises. F18 keeps 4 checkpoints a slot. FI reports ckpt\_full\_warm with F18 on, and FA brings it to AR for PF-17 under the S1 bar, with OOE’s RAT checkpoints priced beside FET’s.

**9) What F18 supersedes, once its model meets the floors.**

- F5’s ret rule: until OOE’s ptgt compare lands (OI-501), every ret stops its group, as (14)’s interim rule says. After that no ret stops its group, and on an empty RAS B predicts the BTB’s held target (ret\_btb) (FI-33, rev 237).
- F17 (3) and (4): BTFN at D becomes the BTB-miss fallback for a branch.
- F1’s A rule: A follows the FTQ, not chunk + 16.
- F1’s issue gate gains term (5): a control’s block has landed.

**10) Asks, raised once AR accepted F18 (AR 617).**

- TI: params for the sizes in (3) and (12), with the L0 and duplicate filter, CCV\_FET\_BP\_LOOP, and CCV\_FET\_PRED’s value f18.
- FI: the model of (2) to (8) and (12), with the bins and the microtests, each with a negative control; the floors’ table on the six benches; the mispredict penalty with B’s refill; and S1’s IPC against BTFN (AR 617).
- AR: done (AR 617). Daniel: the area, about 3.6% of the core (2 to 4%), in (12).
- OA: no OOE change beyond ptgt (TI-982).

**11) Open, FA’s.**

- (a) Confirm the floors in predsim with (3)’s block indexing and B3’s local-history write.
- (b) Price CCV\_FET\_BP\_LOOP 2 against 3, and FTQ depth, on the short-block kernels.
- (c) Size the BTB against the front end and CP’s larger kernels (AR 611).
- (d) Place B in F16’s partition, with its NGD per stage, before EI and FI write RTL.

**12) Late training, the full inventory and the S1 cost (rev 170; AR 614 to 616; FA register rev 207).**

*Late training across warps (AR 615).* coremark128’s four warps run the same code nearly in step. With updates landing at resolution, each warp mispredicts the same new pattern, and each sends the same update. Measured in predsim at an update delay of 4 / 16 branches (FA register revs 204 to 207), coremark128 gives:

| Remedy | coremark128 | KB | Effect elsewhere |
| --- | --- | --- | --- |
| none | 96.23 / 94.15 | 0 | none |
| same-tag rule | 95.52 / 96.03 | 0 (read-modify-write) | none |
| same-tag rule + bypass of 32 resolved outcomes, read with the tables | 95.52 / 96.03 | about 0.2 | none |
| same-tag rule + duplicate filter of 16 | **96.29 / 96.29** | 576 flops | none: coremark32 97.26 / 97.21, front end 90.32 / 90.32, tracer 62.65 / 62.55, pathtrace-prod-mw 63.28 / 63.22 |
| filter + bypass | 96.24 / 96.25 | about 0.3 | none |

- **The bypass does nothing,** and neither would a speculative update at predict. Both pass on information that does not yet exist when sibling warps run in step. When warp 1 predicts a branch, warp 2’s same branch comes a cycle or two later, long before either resolves. A speculative update would only write the shared prediction both warps already make.
- **What does help** is not training one entry four times with stale provider data. The filter keeps the last 16 applied updates’ (PC, global-history hash 12, outcome) and drops a repeat.
- **The base design takes the same-tag rule and the filter.** coremark128’s floor is 96.0, about a point under coremark32, which is the cost of four warps sharing 2K-entry tables.

*Inventory, every structure.*

| Structure | Bits | Form (MACRO-1) |
| --- | --- | --- |
| TAGE tagged tables, 5 x 2,048 x 15 | 153,600 | 10 RFs of 1,024 x 15, two banks a table |
| base, chooser (4,096 x 2 each), local table (8,192 x 2) | 32,768 | RFs, two banks each |
| local histories, 4 slots x 256 x 16 | 16,384 | 4 RFs of 512 B, one a slot, unbanked (AR 616 (4)) |
| BTB, 1,024 x 77 (tag 10, half 1, two control slots of 32, valid and LRU) | 78,848 | 2 SRAMs of 4.8 KiB |
| **arrays** | **281,600 (34.4 KiB): 9.6 KiB SRAM, 24.75 KiB RF (rev 227: no indirect table, BTB length and half bits)** |  |
| RAS 4 x (8 x 23 + 3) | 748 | flops |
| global and path history 4 x 80 | 320 | flops |
| FTQ 4 x 4 x 113 | 1,808 | flops |
| L0 4 x 16 x 54 | 3,456 | flops |
| checkpoint additions 16 x 141 | 2,256 | flops |
| B’s pipe registers, 2 pipes x 3 stages | about 1,800 | flops |
| update queues 2 banks x 8 x 120 | 1,920 | flops |
| duplicate filter 16 x 36 | 576 | flops |
| arbitration and counters | about 300 | flops |
| **flops** | **about 13,000** |  |

*S1 cost (AR 614 (2)), an estimate.* The repo has no area model, so FA counts in SRAM-bit equivalents: a flop is 3 RF bits (AR 565), and FA takes an RF bit as 2 SRAM bits and the logic as equal in area to the flops. These are assumptions for Daniel to correct. The core is about 0.75 MiB of SRAM (L1 512 KiB, SPM 128 KiB, I-cache 64 KiB, tags and ECC) and about 1M flops (RCU measured 247k of them), plus equal logic: about 18M units. The lanes’ datapaths beyond that are not counted, which makes the denominator low and this figure high.

- **F18 is about 0.66M units: about 3.6% of the core’s area, range 2 to 4%.**
  - The direction predictor is about 2.1%.
  - The no-target-stall machinery (BTB, L0, FTQ, RAS, checkpoint bits, B’s pipes; the indirect table, 1 KB, left F18 at rev 191) is about 1.5%.
- **Power:** about the same share, 2 to 4% of dynamic power. B reads its arrays on up to two lookups a cycle while any slot fetches, and trains by read-modify-write. It is unmeasured.
- **The gain** is FI’s model’s to give: S1 and the four benches against BTFN. Warm predict-correct rises from 63% to 97% on coremark32, and a mispredict costs about 25 cycles (F17 (4)).
- **This is over 0.2%, so it goes to Daniel through AR (AR 615 (3)).**
- **Cheaper rungs, for Daniel:**
  - TAGE 1K + local, 12 KB of direction predictor, saves about 1% of the core. Under (13)’s functions at delay 16 it gives coremark32 98.86, coremark128 98.52, the front end 91.89 and the tracer 62.55, all within 0.2 of the 24.7 KB design and within its floors. It loses 0.55 and 0.89 on pathtrace-prod (62.57) and pathtrace-prod-mw (62.50), below those two floors (FA register rev 215). FI’s S1 IPC prices the two sizes (rev 202).
  - Without a direction predictor, the no-target-stall machinery alone keeps BTFN’s direction: coremark32 63.0.

**13) The predictor’s functions, normative (FA register rev 212; FI-26 (1), (2)).** These are the functions FI’s model and the RTL use. predsim7.py (`BLK=1 HASH=fold FILT=1 DEDUP=16`) runs them, and its figures stand behind (1). Where predsim6 differs, this section wins.

*Notation.*

- `pcx` = PC >> 1.
- `win` = PC >> 5, the 32-byte window.
- `c` is 0 for the lowest-offset control its window's BTB entries list, and 1 for the others (rev 227). Controls 2 and 3 of a window share c = 1's entries with control 1. Their TAGE tags tell them apart. In predsim7e (SLOTRANK=1 NSLOT=4) this gives cm32 98.95, front end 91.93 and prod 63.27.
- `fold(x, L, n)` is the XOR of the successive n-bit pieces of x’s low L bits.
- `g` is the slot’s 64-bit global history, and `p` its 16-bit path history.
- `bank` = win & 1, for every structure. A hashed row index (r below, and the local table's) has its bit 0 replaced by win & 1, so a lookup knows its bank before it hashes.

*Block indexing (FI-26 (2)).* Every table row holds two entries, one for each control slot, and the slot picks the entry. Each entry keeps its own tag and counters. A lookup therefore reads one row per table and gets both of a window’s branches. Storage is unchanged.

| Table | Entry index | Tag or value |
| --- | --- | --- |
| tagged table i (i = 0..4; L = 4·2^i: 4, 8, 16, 32, 64; P = min(L, 16)) | 2·r + c, where r = (win ^ (win >> 10) ^ fold(g, L, 10) ^ (fold(p, P, 10) << 1) ^ 0x9e5·i) mod 2^10 | tag = (pcx ^ fold(g, L, 10) ^ (fold(g, L, 9) << 1)) mod 2^10; counter 3 bits signed (−4..3); useful 2 bits |
| base | 2·(win mod 2048) + c | 2 bits, agree form (below) |
| chooser | 2·(win mod 2048) + c | 2 bits; reset 1 |
| local histories (per slot) | 2·(win mod 128) + c | 16 bits, lh |
| local table | 4096·c + ((win ^ (win >> 12) ^ fold(lh, 16, 12)) mod 4096) | 2 bits, agree form |

With these indices, the block form costs under 0.1 point against branch-PC indexing (FA register rev 212).

*Histories.* At B3, each listed guarded branch, in block order up to and including a taken one, shifts into the slot’s histories:

- its predicted direction into g (1 = taken);
- pcx & 3 into p.

Calls, rets and jumps shift nothing into either. A redirect repairs both as (6) says.

*Prediction.*

- **Provider and alternate.** The provider is the longest-history table whose tag hits. The alternate is the next-longest hit, or the base if there is none.
- **TAGE’s prediction** is the provider’s counter ≥ 0. A weak new provider (counter 0 or −1 with useful 0) defers to the alternate.
- **Agree form.** The base and the local table hold agree counters. A value ≥ 2 predicts the branch’s BTFN direction (target < PC from its BTB target), and a value < 2 the other.
- **Chooser.** A value ≥ 2 picks the local table’s prediction, and a value < 2 picks TAGE’s.

*Training*, at resolution, for a branch that did not split (a split trains nothing):

- **Provider.** The provider is the one B’s lookup found: its table (3 bits) and the four predictions (provider, alternate, TAGE, local) ride the checkpoint (FI-28 (10)). Training re-reads that entry at the index the checkpoint’s histories give, and trains it only if its tag still matches. This is what predsim measured, and it is what makes the same-tag rule reachable: a sibling warp may have allocated a longer entry since the lookup. Its counter moves ±1 toward the outcome. If its prediction differed from the alternate’s, useful moves +1 when the provider was right and −1 when it was wrong.
- **Base.** It trains only when there was no provider.
- **Allocation.** When TAGE’s prediction was wrong, B walks the tables longer than the provider’s (all of them if there was none), shortest first:
  - an entry whose tag is already the branch’s is trained, and the walk stops (the same-tag rule);
  - otherwise the first entry with useful 0 is written as {tag, counter 0 if taken else −1, useful 0}.

  If neither happens, each candidate’s useful drops by 1.
- **Aging.** Every 2^18 TAGE updates, every useful field shifts right by 1. The model does this at once, and the RTL by a sweep F16 places.
- **Local table and chooser.** The local table moves ±1 toward agree or disagree. The chooser trains when the local table’s prediction and TAGE’s differ, toward the right one.
- **Duplicate filter.** A duplicate is dropped whole: no TAGE, base, local-table or chooser update (FI-29 (3); predsim7 with the filter at enqueue: whole drop cm128 98.90, TAGE-only drop 98.59, the filter at application 98.68; cm32, front end and prod equal at 98.90, 92.00 and 63.12). It checks at enqueue, against the last 16 updates enqueued, so a duplicate never takes a queue entry (predsim7 checks at application, and enqueue drops at least as many). When a bank’s update queue is full, the next update takes that bank’s read port from B for one cycle. B’s lookup in the bank waits, counted in upd\_steal (capacity class, beside upd\_drop), so a tight loop in one bank does not starve training (FI-28 (11)). A read in an earlier update’s write cycle sees the old value. A bank whose queue is full at the start of a cycle gives that cycle’s read port to its head update; an update that arrives at a full queue still drops (upd\_drop) (FI-29 (4)). The 12 KB rung’s 9-bit tag is (pcx ^ fold(g, L, 9) ^ fold(g, L, 8) << 1) mod 2^9 (FI-29 (5)). On an L0 miss, B1 runs in B0’s cycle, so the loop stays 3 cycles; an L0 hit’s lookup enters B1 the next cycle (FI-29 (1)). Once D has issued an L0 block’s end control, L0’s prediction for it stands: B3’s differing result does not redirect fetch, B goes on from L0’s next PC, L0 is rewritten with B3’s result, and the event counts in l0\_stand (capacity class). Before D issues it, B3 overrides as (14) has it (FI-29 (2)). Its key is (PC 23, fold(g, 64, 12), outcome).

*Reset.* The arrays start at: tagged entries {tag 0, counter 0, useful 0}, base and local 2 (weak agree, which is BTFN), chooser 1. The RTL writes these by a reset sweep, which F16 places. A tag-0 false hit after reset is weak and new, so it defers to the alternate.

*Ports (FI-26 (7)).* The tables are 1R1W RFs. B’s lookups use the read port. A training update reads in a cycle when B does not read that bank, and writes on the write port the next cycle, which needs no free cycle. The local histories are written by B3 and by repair on the write port. The BTB is a 1RW SRAM: its allocations, target writes and invalidations each take a cycle when B does not read that bank.

**14) B’s details for the model (FI-28; FA register rev 219).**

- **L0 and the pipes.**
  - An L0 hit at B0 writes its block to the FTQ at B0’s end, so A can follow it the next cycle.
  - Each L0 hit is paired with a full lookup of the same block, which enters B1 the next cycle in a pipe. A slot that gets no pipe that cycle does neither: B0 waits. So every block B3 confirms was looked up exactly once.
  - While L0 keeps hitting, a slot starts a lookup every cycle it holds a pipe. The 3-cycle loop binds only on an L0 miss or an override.
  - D takes the L0 block’s taken control at the block’s end from L0: taken, with the target being the next PC. Any other control in the block waits until B3’s block lands, and that wait counts in bp\_late.
  - L0 is written, LRU, by each B3 block whose start PC missed L0 or that B3 overrode. A confirm compares end, next PC and kind; a hit that confirms only touches LRU. Histories under L0 hits (FI-29 (6); rev 233). An L0 entry also keeps its block’s history record, as B3 made it: each guarded branch the block lists (at most 4) with its path bits (pcx & 3) and its local-history entry, and its direction (not taken, but the end control taken). An L0 hit at B0 applies the record to the slot’s global, path and local histories in that cycle, so the next lookup’s B1 reads them shifted, as predsim has it. A confirming B3 writes no history. A confirm also compares the record with B3’s own; one that differs (a record written before the BTB listed the block’s branches) is handled as an override of the histories. B restores them to the block’s start, applies B3’s record, rewrites the L0 entry and restarts the slot’s younger lookups. The FTQ block stands, since its end and next PC matched. Each counts in l0\_rec\_stale (FI-31 (c); rev 235). An overriding B3 restores the histories to the block’s start and applies its own block, and every younger lookup of the slot restarts, as at any override. An l0\_stand keeps L0’s record. So FI’s reading, that each lookup sees its predecessors’ shifts, is the design, exactly. The record is 43 bits: a count of 3, then per branch its path bits 2 and its local-history entry 8. Over the four slots’ 16 entries each, that is 2,752 flops, which (12)’s inventory does not yet count. FI may price a 2-branch record (23 bits) against it.
- **BTB.**
  - set = win mod 256; tag = (win >> 8) mod 2^10, which holds all of win; bank = win & 1.
  - A window lists its four lowest-offset controls in up to two ways of its set (rev 227; FI-30). Each entry has a half bit beside its tag. Half 0 lists the window’s two lowest controls, and half 1 the next two. Both are read in the same set access, since a set is one SRAM row. An allocation rewrites the row and keeps the window’s controls in offset order, so a new lower control moves the higher one into half 1. Each way ages by its own LRU; a window that loses half 0 keeps half 1’s controls listed. A fifth control is never listed; each encounter is btb\_miss, with D’s rules in (4). The two-per-window rule cost cm32 3.94 points and the front end 5.25 (predsim7e NSLOT=2: 94.96 and 86.79, against 98.90 and 92.04 at four; FI-30 measured 94.95). Three per window gives 96.76 and 90.22. The front end has one window with five controls (0.03% of resolutions).
- **FTQ.**
  - A block holds its entry until A has read its last chunk.
  - Lookups in flight count against the room.
  - D’s per-control predictions ride the byte queue with their bytes.
- **Bank conflict.** The later lookup in that cycle’s round-robin order waits a cycle and keeps its pipe; the round-robin pointer advances as usual.
- **Checkpoint.**
  - The RAS pointer and top are taken after the control’s own push or pop.
  - The histories are taken before a branch’s own shift; a redirect applies that shift by outcome.
- **Call.** A call is told by its opcode row’s gdst (the link write); ccv\_op\_attr gives the RTL the same attribute. No new kind is needed.
- **Rets until OOE’s ptgt compare lands (OI-501).** A listed ret ends its block and pops the RAS at B3, and B goes on at the popped PC. D stops the group as F5 does, so the redirect flushes what B fetched past the ret. ret\_ras\_ok counts a pop that equals the resolved target.

**Contracts set before the block's session**: the demotion rewind (AR, 2026-10-21; register TI-24 (3), OA's choice at its rev 150).

- **Why.** On a demotion FET's PC groups have run ahead of retirement. OOE's epoch notice changes no PC (A-74), so the groups FET would migrate are not the warp's architectural divergence state.
- **The order.** The demotion's stall drains the links first (`CCV_DRAIN_WAIT`). That does not empty DEC, which holds a uop under credit backpressure for as long as rename stalls (OA 455), so the rewind rests on conservation instead (AR 395): OOE's walk covers every uop FET sent the warp, and one that reaches OOE after the walk began is walked on arrival, then dropped with its credit; each walked uop's credit lands at FET no earlier than its beat. OOE sends rewind beats, at most one per ROB or decode-queue entry with new lanes (AR 393, OA 451, OI-186). Each beat is a lane mask and a PC: walking from the ROB head and then into the decode queue, the first entry that covers a lane names it, at that entry's PC. No lane is in two beats of one demotion, and FET asserts it. Two beats may name one PC (two groups a squashed branch split, both in flight there); FET writes each beat's PC into its lanes, so the lane-PC vector is the one a merged beat would give, and min-PC merges the groups. The beats stream, one a cycle at most, and FET applies each the cycle it lands. The last has landed when ccv\_rau\_fet\_mig has arrived and the warp's credit count is back to full (sent less returned is zero), so FET sends ccv\_fet\_pca\_mig, and decides anything for a lane named in no beat, only then, never on a beat (AR 395, amending AR 393). The beats go on the demotion's epoch notice, extended, or on a channel of their own (TI's choice).
- **What FET does.** For each beat, FET sets the PC of the lanes in its mask. A lane in no beat keeps FET's PC, which is exact because the drain left nothing of that lane in flight. Groups now at the same PC merge by FET's min-PC reconvergence, which undoes a split made by a squashed branch.
- **Then FET migrates** the rewound groups on `ccv_fet_pca_mig` as before. PCA and the restore are unchanged.
- **Restore, reuse and kill (AR 480, on WA-21 (13) to (21)).** A restore's fetch starts when ccv\_pca\_fet\_mig lands. FET takes it in that cycle, waiting on nothing, during a kill too, so its credit returns at the fixed turnaround and is never withheld, which FET asserts (AR 489). OOE holds the warp's rename until RAU's activate. RAU sends ccv\_rau\_fet\_mig and ccv\_rau\_pca\_mig in one cycle. params/links.json requires lat(rau\_fet\_mig) <= lat(rau\_pca\_mig) + PCA's turn + lat(pca\_fet\_mig), so the slot is named before the PCs land. A tier-1 slot that an exit frees may take a launch at once: CCV\_LAT\_FET\_SLOT\_SLACK >= 0, a params require with a gen-params mutation, says the old warp's last ooe\_fet\_ckpt\_free and decode-queue credit land before the new launch. FET takes ccv\_rau\_fet\_launch and ccv\_rau\_fet\_mig on landing, during a kill too, and orders a launch that lands with kill\_valid before the kill, so its ack waits for OOE's epoch notice for that warp. FET drops every migration message for a warp in the held kill mask, even after its own ack, a mask landing with kill\_valid applying to a message that lands in the same cycle. FET keeps a parked bit per warp context (32 flops): set when it takes a direction-0 ccv\_rau\_fet\_mig, cleared when it takes a direction-1 one, or when a kill mask names the warp. A direction-1 command for a warp without the bit, RAU's forced one for a killed warp included, returns its credit and does nothing, whenever it lands, before or after FET's ack and across a relaunch: no slot named, no fetch. A ccv\_pca\_fet\_mig for a warp with no direction-1 command taken and pending is dropped likewise, its credit returned on landing. Both directions share ccv\_rau\_fet\_mig, in order, so a stale direction-1 always lands before the warp's next direction-0, and the bit cannot take it as that demotion's restore (AR 492, AR 493). FET sends no ccv\_fet\_pca\_mig for such a warp, and its ack waits on none of them. FET sends exactly one ccv\_fet\_pca\_mig per direction-0 ccv\_rau\_fet\_mig, none for a warp whose kill mask lands first, and never one without that command. FET asserts both, the one-per-demotion and the credit taken on landing (AR 490, for PCA's formal assumes). FET drops a stray SYU release for lanes that are not waiting. Direction 0's wait for the warp's credits is bounded by OOE freeing one decode-queue entry for DEC's held uop: CCV\_FET\_MIG\_WAIT\_BOUND = CCV\_OOE\_DRAIN\_BOUND + 2 x CCV\_LAT\_HOP, an assertion bound, with WI's bin of waits over 64 cycles as the performance watch (AR 484 (2); OA confirms the term). DEC never drops a demoting warp's uop: it may carry the only beat for its lanes. The migration channels carry 212-bit beats, one credit each, in fixed order 0 up, each with warp\_id and a beat index, checked, not used to steer (FA-8, WA rev 199): ceil(payload / 212) beats, five at today’s 1,056 bits and four at 808 under the code-image cap (FA rev 30, TI to derive the count). This replaces the one-beat form; the old option was priced against Q-42's floorplan (AR 529 (2)). Parked PCs carry no ECC in v1 (PF-48): a flip goes unseen or ends as F-FETCH. code\_bounds is checked per issued instruction in its two-VPN form, and the FET stub gains that check in TI's task 118.
- **A replayable fault** (IS-4) uses the same beats, so one mechanism serves both.

**Forward progress between diverged lanes** (Daniel, 2026-10-21; DA's response IS-17, priced in AR's response IS-17). A contract on FET:

- **The guarantee.** Every diverged group of a warp that is not waiting on a barrier or a sleep eventually issues, as in CUDA since Volta. A kernel whose lanes spin on each other, a lock and its holder or a producer and its consumer, must not hang.
- **The divergence state: per-lane PCs.** Every PC of a warp lies in one aligned 2^32 window (ISA §3 Format E, F-FETCH), and bit 0 is always 0. So FET holds 32 lanes × 31 bits plus the shared upper bits: 1,008 bits a warp, against the 384 of four groups. Groups are the lanes with equal PCs, derived by comparison. A divergent branch never waits for a free group. This replaces `CCV_L_PC_GROUPS` and the reconvergence stack in `CCV_L_W_PRED_STATE`, which min-PC over per-lane PCs does not need.
- **The fairness rule.** A counter counts the warp's picks since the group holding lane r last issued. It resets whenever a pick includes lane r, and when it reaches N (CCV\_FAIR\_N = 48), the next pick goes to lane r's group. After lane r's group issues, by either path, r advances to the next live lane that is not waiting. So every eligible lane issues within 32 × N picks, and no override fires while lane r's group keeps issuing (register IS-17: AR's rev 121, CP's measurement at rev 65). The pointer (5 bits) and the counter (6 bits), with lane r's bit of the picked mask as the reset, migrate with the PCs, so a swap does not reset them.
- **Min-PC is a heuristic.** It chooses for reconvergence between fair picks, and it may be a cycle stale. The exact minimum over 32 low PCs, about 45 NGD, is registered over two stages.
- **Migration.** `ccv_fet_pca_mig` and `ccv_pca_fet_mig` carry the 1,008 bits, the pointer and the counter. The rewind beats below set the PCs of the lanes in each beat's mask, unchanged.

**Live lanes and the fairness state at a squash (AR, 2026-10-22; register TI-27).** Three pieces of divergence state are restored together: the PCs, the live mask, and the fairness pointer and counter.

- The live mask is 32 bits a warp. Launch loads it from ccv\_rau\_fet\_launch's live\_mask, RAU's lanes \[0, n), and a restore loads it from ccv\_pca\_fet\_mig. Fetching an exit clears its group's lanes. Every lane a rewind beat names is live.
- A mispredict restores the PCs, the live mask, and (pointer, counter) from the branch's checkpoint, since it squashes the warp's whole suffix of the ROB. That is 43 bits a checkpoint beyond the PCs, 688 flops over 16 checkpoints. So wrong-path picks are never counted, which O-60 needs: a squashed pick that included lane r would otherwise reset the counter without r's group having issued.
- A demotion: after the beats the live mask is exact, and FET migrates it with the PCs. FET keeps the pointer, moving it to the next live lane if its lane is not live. It sets the counter to N before migrating, so lane r's group takes the first pick after the restore. The state at the retirement boundary is not kept; that would cost 1,551 flops of per-entry state in OOE. So the pick order after a diverged warp's demotion differs from ccv-sim's, and checks there are per lane.
- The final exit (OA's choice at its rev 170). FET marks the exit whose fetch clears the warp's last live lanes, one bit a slot on ccv\_fet\_dec\_instr, which DEC passes on ccv\_dec\_ooe\_uop: 8 + 6 = 14 wires. OOE holds no live mask, and the warp is done when the marked uop retires. This is exact because exit is never predicated (ISA v1.9 §1, Format K), and because a squash takes back every younger fetch with the mark. FET and OI's model assert that when a marked exit retires, every lane of the warp has retired an exit.
- Open, FA's: with per-lane PCs a checkpoint holding every lane's PC is 1,008 bits, and 16,128 flops over 16 checkpoints, which is unpriced. AR 375 does not bind the per-lane form (AR 529): FA’s first pricing is F4 under Internals.

**Barrier waits, proposed (AR, 2026-10-23; register TI-40: OA's rev 195 as amended at AR's rev 160; DA to decide).** Under OOE's whole-warp rename hold, a diverged warp deadlocks at a barrier: the group that has not arrived sits behind the waiting group in the warp's one stream. So the wait moves to FET, per lane.

- Park at fetch. FET predecodes bar.wait and bar.wait.phase, whose barrier id is an immediate. Fetching one sets a waiting bit for each lane of the group and advances their PCs as usual. Waiting lanes leave the pick. The fairness rule already skips them.
- Release only by the answer. A lane's waiting bit clears only on ccv\_syu\_fet\_rel {warp\_id, lane\_mask}, SYU's answer to that lane's own retired wait. FET clears it in the current state and in every live checkpoint of the slot.
- Speculation. Each checkpoint holds the 32 waiting bits, so a mispredict undoes a wrong-path wait. A squashed wait never reaches SYU.
- Demotion (superseded for barrier waiters by F4, Demotion, in order, step 3: a barrier waiter keeps its PC past the wait and RAU restores it only after SYU’s ready; FI-5 (1)). After OOE's rewind beats (AR's rev 164), three cases. A waiting lane named in no beat has a retired wait and nothing younger, so FET sets its PC back by its wait's length, using a long bit per lane (2 or 4 bytes). A lane named in a beat takes the beat's PC, because its wait is unretired and the beat names the wait itself. A lane in a beat that OOE flags held, a converged warp held at rename, takes the beat's PC less the held wait's length. If that beat also carries own\_pc, OOE has no unretired uop of the warp to take a PC from, so FET sets those lanes to its own PC less the held wait's length and ignores target\_pc. This is exact: after the drain FET has fetched nothing past the wait, and FET asserts that the lanes form one group (AR's rev 176, OA's rev 226). FET clears the waiting bits in every case. No waiting state migrates. The restored lanes fetch the wait again, and it asks again. The invariant below, that a lane's PC moves only by a fetch or a rewind, still holds, because this is a rewind by the wait's length. The rewind leaves a waiting lane one wait behind the retirement boundary, which is exact, since a wait has no side effect.
- The idle mark. FET marks the instruction whose fetch leaves every live lane waiting: a wait, or an exit by the last group that is not waiting. It is a second bit beside the final exit's on ccv\_fet\_dec\_instr, 14 wires through DEC. OOE times barrier demotion from it, and only from a marked wait or exit. The same bit marks a converged chwidth (O-81), which must not start the timer (TI's rev 187, AR's rev 186).
- Cost: 2 bits a lane over 4 slots, 256 flops, and 32 bits a checkpoint, 512: 768 flops. A release refills fetch, decode and rename, about 10 cycles a barrier against the old hold (PF-44).

**Decided, with the converged hold (Daniel, 2026-10-23; DA tab rev 71; AR's rev 163).** The list above is adopted, with one variant. A wait whose group is every live lane of the warp, with no lane waiting, is converged. FET does not park it. FET marks it hold and fetches on past it, and OOE holds rename after it until SYU's answer, as before. On a wait, ccv\_fet\_dec\_instr's two mark bits mean hold and idle. On an exit they mean final and idle. A diverged wait parks as above. This is PF-44, adopted.

**Decode-queue credits, adopted (Daniel, 2026-10-26; DA tab rev 96; TI-46; AR's revs 229-235, OA's revs 262-268), with r = 2.** The decided text above said FET fetches on past a converged wait, and dropped PF-44's bound, "up to the warp's decode-queue share". Without it a held warp's uops fill its share and are refused, and a refused uop at a ccv\_dec\_ooe\_uop slot's head blocks every other warp behind it (TI-46). Under (b) the bound is flow control:

- **Counters.** FET holds a credit counter per tier-1 slot, in decode-queue slots, reset to CCV\_DECQ\_WARP\_MAX at launch and at a restore's ccv\_rau\_fet\_mig (direction 1) (AR 480 (14)). OOE returns {warp, count} as a warp's slots leave the decode queue at rename, and again for slots a flush or rewind drops (OA's rev 262). FET adds the return before it picks.
- **Exact counts, not a worst case.** A worst case cannot work: chwidth.multi cracks into one uop per register it names, up to 16, so two in one fetch would be 32 slots against a decode queue of 15. FET predecodes each fetched instruction's slot count: chwidth.multi's register-mask popcount, ld.pred or st.pred's predicate-mask popcount (at most 4), 2 for an atomic (OI-80 (d)), and 1 otherwise. (Withdrawn, F14 (2) and FI-5 (3): no path restores a counter. A redirect's discarded fetches either never issued, so never deducted, or left U under the old epoch and come back as OOE’s returns.) DEC asserts its crack equals FET's count, which is the control against the two tables drifting.
- **Pick gate.** FET picks a warp only if its credits cover the slots of what it would fetch this cycle. If two instructions do not fit, it fetches one. It deducts at D, the cycle it issues (F14 (2)). So ccv\_dec\_ooe\_uop never carries a uop OOE would refuse, which OA asserts (rule (1)).
- **Oversize instructions and held warps (OA's revs 263, 265):** one instruction must never need more than CCV\_DECQ\_WARP\_MAX slots, or its warp can never be picked. chwidth.multi naming more registers than the share breaks that. Ruled by OA (rev 263): chwidth.multi stays one sibling per register, since each widening is a lane op that writes its register (O-38's clear). Instead an oversize instruction borrows. FET may pick an instruction whose slot count exceeds CCV\_DECQ\_WARP\_MAX only when its warp's credits are full, with nothing of that warp in the decode queue. The counter then goes negative, by at most 16 − 7 = 9 at a share of 7, and the warp is not picked again until the returns bring it back above its next count. Each counter is 5 bits, signed. TI's negative control picks an oversize instruction from partial credits, and must fail. Per-warp credits alone are not enough (AR's rev 232): four warps' credits sum to 28 at a share of 7 against CCV\_P\_DECQ = 13, so held warps could fill the shared queue and the late warp's arrive would meet it full. So the held-ahead limit, ruled by OA (rev 265). FET sets a warp's held-ahead bit when it fetches a converged wait that it marks for OOE's hold. While the bit is set, the warp fetches at most r slots past the wait, counted in slots, and may not borrow. The bit clears on the released bit OOE sets on the warp's credit return in the cycle SYU's answer arrives. It also clears on a rewind beat that squashes the wait or demotes the warp, with the squashed slots returned as credits in the same cycle (on a demotion's first beat; later beats of that demotion find the bit clear and no slot left, so nothing is returned twice, AR 393); otherwise a demoted warp would stay held-ahead forever. The wait and everything older rename before the hold, so three held warps hold at most 3r slots, and liveness needs only that they cannot fill the queue: params requires CCV\_P\_DECQ > (warps − 1) × r (OA's rev 271), since the working warp needs one free slot and unheld warps clear a full queue on their own renames. The share is a performance term, not a liveness one. r = 2, adopted with (b): best or tied on all four barrier kernels (TI's rev 238), and 13 > 3 × 2. The share (CCV\_P\_DECQ\_WARP\_MAX, FET's credits) must cover the credit loop, slots in flight from FET to rename included. 6 does not, and drops a lone warp below the gate's out-of-order floors (TI's rev 240). It is 7 at CCV\_P\_DECQ = 13 (TI's rev 242, under OA's rev 274 rule). Every share from 7 to 10 passes the floors, with S1 within +0.05% of no credits (TI's rev 241). But TI-21's even-stall sweep grows with the share, as a stalled warp holds more of the queue: 901 cycles at 7, 921 at 8, 967 at 10. So 7, the smallest share that clears the floors, is also the largest within 0.5% on the sweep. Against 10 it costs S1 0.02% and mlp 3.3%, on the same hardware. The queue stayed at 13 then, since 16 bought nothing and cost vadd4 13.5%; it is 15 since DA-106 (OA's rev 327), with decq\_free\_lag 1 and two entries covering the late credit, and the liveness inequality still holds, 15 > 3 × 2 (AR 473). The mark applies to any hold released by another warp; today that is only the converged wait. TI's controls: a held warp past r (it must deadlock), and held-ahead not cleared on demotion (that warp never fetches again).
- **Cost.** Per tier-1 slot a 5-bit signed counter (20 flops), a 16-bit popcount in FET's predecode, and the return channel (TI's schema). It keeps PF-44's refill and removes the cross-warp stall whenever any warp sits at its cap, barrier or not.

**ret's target, and a divergent ret (AR, 2026-10-24; register AR-24 (b), AR's rev 172).** A ret's target comes from a register, so it is resolved in RCU. RCU reports the lowest active lane's rs as branch\_target on ccv\_rcu\_ooe\_done, and, as the taken lanes, every active lane whose rs equals it. Those lanes go to {PC\[47:32\] of the ret, branch\_target}. The redirect carries a stay bit for a ret. Under it, FET gives the not-taken lanes the ret's own PC, not the fall-through, so they fetch the ret again and peel the next target. Each pass returns at least the lowest lane, so a fully divergent ret ends in 32 passes. A return-address prediction (PF-36), when it exists, peels the same way. So does any branch FET predicts taken: the prediction is correct only if every active lane of the group took it and, for a ret, branch\_target equals the predicted target. A partial outcome, or another target, is a mispredict, redirected with stay for a ret (TI's rev 199, coremarkpl32; V-41 is OOE's to match).

**chwidth's converged mark, adopted (Daniel, 2026-10-24, DA tab rev 91; ISA v1.9 O-81, 51cfc17; register CP-42, F-197: AR's rev 179, OA's rev 232).** Width is per register per warp, and a register's lanes share one row. So a chwidth in a diverged warp either races with another group, or truncates the waiting lanes' values. FET marks a fetched chwidth converged when its group is every live lane and no lane is waiting, the same test as a converged wait. The mark rides ccv\_fet\_dec\_instr's first mark bit, unused on a chwidth. DEC copies it to every sibling of a cracked chwidth.multi. OOE raises F-WIDTH at dispatch on a chwidth whose mark is clear, and ccv-sim raises it under the same test. No wires are added.

**Two invariants the rewind rests on** (register TI-24 (3), IS's proof at its rev 81). FET asserts both:

- **Every live lane has a PC.** FET holds one per live lane, so any split fits (DA's response IS-17); there is no group bound to exceed.
- **A lane's PC moves only two ways.** By a fetch whose mask contains the lane, or by a rewind to a checkpoint, or to OOE's demotion beats.

Given both, the retirement boundary is a state FET itself held, and OOE's refusal of a demotion is unreachable (kept as an assertion).

## Questions for the session

- **Q-39** (closed 2026-10-21, TI-24 (1)): `ccv_rau_pca_mig` is RAU's restore command to PCA.
- Undecided encoding: `CCV_L_PAGE_SHIFT` = 16 (arch since MA-2 and MA-15: 64 KiB pages, so code\_bounds is two 48-bit virtual page numbers) and `CCV_L_W_ITLB_ENTRY` = 64 (preliminary, churn low): an ITLB entry of physical page number, permissions, ASID and valid; the MMU session confirms both.
- Settled: per-lane PCs replace PC groups (IS-17), so a migration carries `CCV_WARP_LANES` × `CCV_W_LANE_PC` + `CCV_W_PC_UPPER` = 1,008 bits of PCs; `CCV_L_PC_GROUPS` is gone.
- Divergence: per-lane PCs, groups derived by equal PCs, min-PC with the fairness rule (IS-17, TI-27). There are 4 checkpoints per tier-1 slot, each restoring the PCs, live mask and fairness state on a mispredict. This session sizes and builds it: checkpoint storage (its per-lane form is unpriced), the uniform-only predictor, and the pick logic.
