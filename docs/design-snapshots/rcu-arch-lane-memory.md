<!-- design-snapshot url=https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB tab=Lane_and_memory_paths rev=22 exported=2026-12-26 status=living -->
> **Snapshot: do not edit.** Exported from *CCV RCU Architecture*, tab *Lane_and_memory_paths*, at revision 22 on 2026-12-26 ([live doc](https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# Lane and memory paths

The lane path is owned per section: in A each bank k learns which S op owns it, and every per-section field of the lane message, every lane write and the bypass selects follow that owner. The memory path does the same per MIU pipe, with pipe k ≡ section k. Both modules are `rcu_lanes` and `rcu_mem`.

*Reconciled to the RTL as built, RA rev 140 (phase 5). Worst flop-to-flop paths measured: `rcu_lanes` 14.1 NGD, `rcu_mem` 11.0.*

## Lane message assembly

`own[k]` is the lead S slot that owns section k (Register file tab). Fields of every lane copy c\_l:

| Field | Loaded at | Value for section k (owner o = `own[k]`) |
| --- | --- | --- |
| `section_en`\[k\] (lead) | A's edge | o exists and is a lane, SFU or GPR-copy op (a predicate-only copy sends nothing) |
| `sec_pred_bit`\[k\] lane l (lead) | A's edge | `active`\[o\]\[l\] |
| valid | A's edge | OR of `section_en` |
| `sec_opcode`\[k\] | A+1's edge | o's `opcode` (9 bits, no narrowing in this build; `CCV_OP_PRF_COPY` for the copy) |
| `sec_owner`\[k\] | A+1's edge | o's lead section |
| `operand`\[i\] byte k, lane l (i = 0-2) | A+1's edge | Li's read, byte k; if o's `imm_slot` = i: `imm` byte (k − lead section) (the immediate placed at the op's lead section) |
| `merge_data` byte k, lane l | A+1's edge | L3's read, byte k; 0 when o's `merge_en` = 0 |
| `sec_opnd_pos`\[k\]\[i\], `sec_opnd_width`\[k\]\[i\] | A+1's edge | o's `src_pos`\[i\], `src_width`\[i\]; for the immediate port, pos = lead section; port 3: `old_dst_pos`, `dst_width` |
| `sec_dst_pos`\[k\], `sec_dst_width`\[k\] | A+1's edge | o's `dst_pos`, `dst_width` |
| `sec_pred_data`\[k\] lane l | A+1's edge | for a `pdata` op the guard port's negated value, lane l; else 0 |
| `operand_byp`\[k\]\[i\] | A+1's edge | the bypass select below |

Every per-section field is written for every section the op owns, not only its lead (the stub writes section 0 only because it models full-width ops). A field group no owner uses holds its last value (don't-care); only the bypass selects and MIU base/index are forced to 0. The GPR copy sends operands 0 and the old destination as `merge_data` (never the new one: stub control `copy-from-new`).

## Bypass tracker

A lane consumer issued in A reads the PRF in A+1, and LANE’s bypass mux, in the receive stage, runs in its A+2. A lane producer of class c issued in A\_p lands in A\_p + L\_c − 1, where L\_c is its write-back latency: `CCV_LAT_LANE` (7) for integer and FP, `CCV_LAT_LANE_DP2` (8) for dp2. So the lanes forward exactly when the age a = A − A\_p satisfies F\_c ≤ a ≤ L\_c − 2, where F\_c is the class’s forward point: `CCV_LAT_LANE_INT_BYP` (3) for integer, `CCV_LAT_LANE_BYP` (4) for FP and every other lane op, `CCV_LAT_LANE_DP2_BYP` (5) for dp2 (AR 636, RA 284). From a = L\_c − 1 the PRF read has the value. Per-class tracker: RA 288 and RA 289, with Daniel; it replaces RA rev 95’s single window.

| Class | Forward ages | PRF read from age | Slots |
| --- | --- | --- | --- |
| Integer (`bypass_group` 0) | 3, 4, 5 | 6 | 0, 1, 2 |
| FP and every other lane op | 4, 5 | 6 | 1, 2 |
| dp2 | 5, 6 | 7 | 1, 2 |

- **History:** a shift register, depth `CCV_LAT_LANE_DP2` − 2 (6), of per-section entries pushed in A for every lane-class op that writes a GPR: {valid, dst row, dst pos, class (integer, FP or dp2)}; the producer's lead section is implicit in the entry's position. Copies are not pushed. An SFU result reaches the PRF at A\_p + 11 and has no lane-local bypass; SFU ops are not pushed: the history takes lane ops that write a GPR only (RA rev 146).
- **Compare (stage I):** for each owner o, operand port i (0-3), the source's (row, pos) on the wire against every history entry at ages 3 to 6 (16 entries: four ages of four sections): a 10-bit equality, qualified by the entry's forwardable bit. That bit is set when the entry's class window covers its age; it is decoded from the entry's class and its place in the shift register, from flops, off the compare’s path. At most one qualified entry matches (single assignment; asserted). The RTL has 12 (ages 3 to 5; RI-143); dp2’s age 6 adds 4 with RI-141.
- **Select:** on a match, `operand_byp`\[k\]\[i\] = {slot (2 bits), producer's lead section (2), forward = 1}, LSB first; else 0. **The slot is a − `CCV_LAT_LANE_INT_BYP` − (L\_c − `CCV_LAT_LANE`)**: a − 3 for integer and FP, a − 4 for dp2. Each slot names one LANE flop for every class: 0 the E2/E3 cut flops (integer’s result, in its producer's E3), 1 the result flop’s forward copy, 2 the flop loaded from it a cycle later. LANE’s mux needs no class. Written for every k o owns. Flopped at A's edge (`byp_a`), moved into the payload at A+1's edge.
- **One producer per flop:** a dp2 issued at t and a non-dp2 issued at t+1 would both load the result flop at t+7; dp2’s issue rule already blocks that pair (OA 790, AR 629). Every other pair is a cycle apart in the result flop and its copy, so a slot never names two results.

## Lane write-back

At A each owned section pushes a descriptor into `lwb_d[k]`, depth `CCV_LAT_LANE` − 1. The descriptor is {valid; writes this bank (section k is in the op's write mask and the op writes a GPR: the Register file tab's LW enable); dst row (binary); lane mask (all ones; \~`active` for the GPR copy)}. The op's lead section adds {`pred_we`; pd and old-destination predicate rows (binary); rob\_tag; done\_row; unit}. `active` comes from `rcu_pred`'s `active_a` at A+1 into stage 2. **The write mask is `secmask(new dst width, dst_pos)`** (RA-236, AR 546), where the new dst width is the width the destination has after the op. It is **never the op's footprint**. The footprint is the union of the operands’ sections (widened to `CCV_FOOT_MIN`), and it exceeds dst for any op that narrows, such as a cvt to a narrower format, a mixed-width integer op, or dp at 8 bits. Writing the footprint would overwrite bytes outside dst, which breaks O-38. For chwidth's widening, `dst_width` names the old width (AR-24) while the new width covers the new upper sections, so the mask is taken at the new width and those sections are written (RI-4). In A+6 (`cr08h`), bank k's LW port writes `lane_rcu_res` c\_l `result`\[8k+7:8k\] under the descriptor (Register file tab), and PLk writes the predicate (Predicate file tab). The lanes' `sec_valid` is asserted equal to the write mask. It is never an enable (CG-5). A second assert checks that the write mask is contained in the sections the op owns (`ov|sov`). RI-n: the model’s bank enables, and the mixed-width kernel with its control (RA-236).

SFU ops push into `swb_d`, depth `CCV_LAT_SFU` − 1, and write the SFU result field (RA-3) through SW in A+11. Since RA rev 146 the three SFU ops decode U\_SFU and go through `swb_d`, SW at A+11 and done slot 4; C\_FADD stays a lane op.

All 32 lane copies must deliver a result in the same cycle (lockstep). There is no per-side valid flop: the descriptors drive the writes, and each copy's valid is asserted against them.

## Memop operands

| Item | Rule |
| --- | --- |
| Owner | lead P slot j whose footprint covers pipe k (V-60) |
| Operand rows | from the op-class table's operand map: base, index and data sources are each one of `phys_src`\[15:8\], \[7:0\], `phys_src2` or none, with their `src_pos`, `src_width` |
| Read | A+1, ports M0 (base), M1 (index), M2 (data) of every bank the memop owns |
| Assembly | lane word from the owned banks' bytes, then right-aligned and zero-extended by the operand's pos and width (2 NGD); a missing operand is 0 |
| `store_data` for a predicate store | lane 0 = the forwarded predicate row (`pst_a`: after the MIU forward, without the negate); other lanes 0 |
| `active_mask` | `active` (issue mask for predicate transfers, mem\_kind pred-load and pred-store) |
| Valid | `addr_v_a[j]` at A's edge for every lead memop, a fence included (RA-21, AR: MIU pairs every memop with exactly one address message). A fence's message carries only rob\_tag and active\_mask; RCU reads no operand for it and every other field is don't-care. The bulk discard (mem\_op 0xF) is never issued, so RCU never sees it |
| Slot | j = the memop's lead pipe (RA-21 settled: slot\_binding bound, slot k = MIU pipe Pk, fixed\_latency true) |

No memop gets a done from the RCU. Atomics' rows A1 and A3 are memops here and A2 a lane op, pending OA's answer to RA-22.

## Load write-back

In T−1 the RCU captures, per MIU slot j, from the lead on the wire: `mdat_v_q[j]`, the row predecode of `phys_dst` (28 bits), `secmask(dst_width, dst_pos)`, `dst_pos`, `dst_width`, `active_mask`, and the predicate predecode of `phys_pred` with `pred_we`. They sit where they are used: each bank slice captures its MW share (RI-9 (b)) and `rcu_pred` the predicate fields (RA-40); none is in `rcu_mem`. `rcu_pred` keeps 46 flops a slot (184), loaded under valid & `pred_we`, a lead signal: they are under the CG-5 lead waiver (RI-15) and count against the block's 2%.

In T: bank k's MW port takes the slot j with k in its secmask (one-hot from flops; two such slots is RA-28's breach). Lane l's data is `load_data`\[32l+31:32l\] & elemmask(dst\_width), shifted left by 8·pos, byte k; lanes written are `active_mask`. A predicate-only load (phys\_dst = zero register) selects no row. PMj writes `pred_result` under `active_mask` when `pred_we`. No state is kept (Q-25). Under SECDED's late cancel (OA 424, AR 368, RA 153) a hit's data is speculative until its completion L1\_ECC later; on a non-zero syndrome MIU sends corrected data later to the same phys\_dst through its miss-fill return path, and RCU writes it like any other beat (no state, no change).
