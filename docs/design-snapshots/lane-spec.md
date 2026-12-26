<!-- design-snapshot url=https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 tab=LANE rev=116 exported=2026-12-26 status=living -->
> **Snapshot: do not edit.** Exported from *CCV per-block architecture specs*, tab *LANE*, at revision 116 on 2026-12-26 ([live doc](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# LANE — execution lane

Owner: RA, the RCU architecture session, which also holds LANE's block architecture (DA tab rev 150; AR register row 530). AR wrote revs 1-24 and stops editing here. RA's handoff for the block is docs/lane-arch.md in custom-cuda-core; LI, the implementation session, is reserved until this tab reaches model depth. Open questions go as RA register rows; the stub (class Lane in sim/skel/kernel.cpp) is TI's and is not this spec. Block L, `ccv_lane`, 32 instances. A 32-bit lane of four 8-bit sections (CCV\_SECTIONS = 4), up to four ops a message, each in its own sections (OI-28); the SFU and conversions. The only multi-instance block; anything crossing lanes is RCU's, which holds the crossbar.

Status: first pass by RA, revised after AR’s review (AR 540), folding in RI-108, OI-401, IN-82, TI-842, CP-99 and AR 536. **Scope and ports** follows `schema/interfaces.json` and `docs/payload-spec.md`. Every cycle number here is a starting target (Daniel, RA 218): each is verified stage by stage as the microarchitecture is defined. LI, the implementation session, starts only when this tab cleanly enables the cycle-accurate model (Daniel, RA 218). The rows still open before that are under **Questions**.

## Scope and ports

**In**

| Channel | From | Rate | Bits per slot | Wires | What it carries |
| --- | --- | --- | --- | --- | --- |
| `ccv_rcu_lane_ops` | RCU | 1 | 344 | 348 per lane, 11,136 across all 32 | Operands and control to one lane, one message a cycle: four 8-bit sections, up to four ops each in its own sections; each section's opcode, owner, enable and predicates; the four operand ports (src0-src2 and merge\_data, the value an inactive lane returns); positions and widths on lead sections; and the lane-local bypass selects. |

**Out**

| Channel | To | Rate | Bits per slot | Wires | What it carries |
| --- | --- | --- | --- | --- | --- |
| `ccv_lane_rcu_res` | RCU | 1 | 73 | 77 per lane, 2,464 across all 32 | One lane's result, already steered to each destination's position, with per section `sec_valid` and `sec_pred_out` (`setp`'s compare, `add.pp`'s predicate, on the op's lead section); RCU writes it under per-lane write enables. Beside it, an SFU op’s 32-bit result with sfu\_valid, written through RCU’s SFU port. No fault rides here. |

Wires count each slot's valid, credit and stall with its payload, times the rate, plus the channel instance's wake; the trace sideband is excluded. Both lane channels are rate 1 and move in lockstep across all 32 instances: each cycle's valid and credit are the same on every lane and carry the same message, which `ccv_common_chk_lockstep` checks. Neither carries a tag: the lane latency is fixed, so RCU knows which op held which section. `section_en` and `sec_pred_bit` on `ccv_rcu_lane_ops` are lead fields: they arrive with valid, a cycle ahead of the operands, so a masked-off lane or an empty section never clocks its operand capture or its datapath (Q-40).

Both lane channels are also **fixed latency** (2026-10-02). The lane never stalls RCU's operands and RCU never stalls a result, so each credit returns within the prompt bound `ROUND_TRIP - 2*SRC_STAGES`. `ccv_common_chk_credit` with `FIXED_LAT` checks `fixed_latency_no_stall` and `fixed_latency_prompt` on every slot. Any interface flop on these channels (RI-11) is a plain pipeline register, enabled by valid or a lead and never by backpressure.

Timing (RI-108; starting targets, Daniel RA 218). A is the issue cycle at RCU. Both ends of both channels are zero-cycle: the lane's capture takes the port at 0 NGD, and RCU's write ports take the result straight from the port, about 10 NGD (wire 2 + bank 8; RA register rev 95, DA revs 114 and 115; TI f4ce0fd). This holds only while RCU and every lane abut with no repeater stage and RCU meets 12 NGD on the port; a miss on either goes to Daniel (DA rev 115).

| Cycle (a value is at the port or at a flop’s output; a flop loads at the end of the cycle before) | RCU to lane | Lane | Lane to RCU, and RCU |
| --- | --- | --- | --- |
| A+1 | valid and the lead fields, `section_en` and `sec_pred_bit` |  |  |
| A+2 | the payload: opcodes, owners, operands, `merge_data`, positions, widths, `operand_byp` | lead flops hold `section_en` and `sec_pred_bit` |  |
| A+3 |  | capture register holds the payload, which A+2’s receive stage loaded through the bypass mux, swizzle, extension (O-67) and Booth recode (A+2, walked; RA 289); E1 |  |
| A+4 |  | E2 |  |
| A+5 |  | E3; the result's valid flop drives the port | message valid at the port |
| A+6 |  | the result flop drives the port | `result`, `sec_valid`, `sec_pred_out` at the port; LW writes the PRF; done slots 0-3 valid |
| A+7 |  |  | lane result readable, A + `CCV_LAT_LANE` (7); done slots 0-3 payload |
| A+10 |  | the SFU result's valid flop drives the port | message valid for the SFU result at the port |
| A+11 |  | the SFU result flop drives the port | `sfu_valid` and `sfu_result` at the port; SW writes the PRF; done slot 4 valid |
| A+12 |  |  | SFU result readable, A + `CCV_LAT_SFU` (12); done slot 4 payload |

`CCV_LAT_LANE` is `CCV_LAT_LANE_BASE` 7 plus each lane link's repeater stages and bnd\_rx, all 0; `CCV_LAT_SFU` is base 12 plus the same terms. RCU's write enables stay its descriptor flops (CG-5), and RCU still registers the result's valid. Against a flopped end, the zero-cycle end recovers 1.04% of S1's cycles and 0.93% of cm32's; cm128 runs 0.15% more, accepted since S1 is the bar. The lane result and the SFU result may both be valid in one cycle on one lane, on separate write ports.

RI-108’s assumptions, which this tab adopts: valid and `sec_valid` are never clock enables; a lane reads only its opcode’s operands; and every byp select is zero for a section that is not forwarded.

**Lane-local bypass, per class (RA 288, RA 289, with Daniel; RCU architecture, Lane and memory paths, Bypass tracker).** A dependant issued at age a after its producer takes the result by forward from the class’s forward point to its latency − 2: integer at 3 to 5 (`CCV_LAT_LANE_INT_BYP`; AR 636), FP and every other lane op at 4 to 5 (`CCV_LAT_LANE_BYP`), dp2 at 5 to 6 (`CCV_LAT_LANE_DP2_BYP`, at latency 8). From the next age the dependant’s PRF read has the value. RCU decides what is forwarded: its tracker at stage I holds a 6-deep history with a class per entry and 16 compares of 10 bits. The bypass mux is in A+2’s receive stage (A+2, walked, below), before the swizzle. It takes one of three sources into a port’s section when that section’s `operand_byp` select has its forward bit set, and the select’s slot names the flop, the same for every class: 0 the E2/E3 cut flops (integer’s result, in its producer’s E3), 1 the result flop’s forward copy, 2 a 32-bit flop loaded from it a cycle later. The slot is the age − 3 for integer and FP and the age − 4 for dp2, so the mux decodes no class. dp2 comes out of the same result flop and copy as FP, a cycle later, because E2a puts its E3 at A+6. The forwarded flops have no ECC (AR 536; parity is PF-48, deferred). `CCV_P_W_LANE_BYP_AGE` stays 2 bits.

Wake (OI-401): a dependant wakes at `CCV_LAT_LANE_BYP` plus the bypass penalty of the producer-consumer pair (`CCV_LAT_BYP_PEN_*`, the cost of forwarding across bypass groups). The model reads only those totals. LANE itself imposes no penalty between integer and FP (RA 281): every class’s operands take the same bypass mux per port per section in A+2, before the swizzle, so a lane result forwards to a consumer of either class at the same age. That holds from 4 today and from 3 for an integer producer (the integer bypass at 3, adopted: AR 636): an FP consumer takes an integer result at the integer producer’s own age, and an integer consumer takes an FP result at 4. So the int↔FP penalty LANE needs is 0 in both cases (OA 787, for TI’s CCV\_LAT\_BYP\_PEN\_INT\_FP). The SFU is fully pipelined, one op a lane a cycle, with no iterative unit (OA 684). It has no bypass until PF-12, so an SFU producer wakes every consumer at `CCV_LAT_SFU`.

**Sidebands**

- **Kill:** not a recipient. A lane holds no warp-tagged state that survives RCU ceasing to send. RCU's `kill_ack` covers what is in the lanes: RCU's drain outlasts an SFU op's result, which RCU writes at A+11 and which is readable at A+12. CCV\_LAT\_RCU\_KILL\_DRAIN is 15 at the defaults (RA-14, RA-23).
- **CSR:** a credited request/response port from CRU; the clock gate's override and thresholds are among its CSRs (Q-47).
- **Wake:** 1 inbound channel wake, ORed into its clock gate's registered wake; it drives the wake of its result channel from the inbound wake, flopped, never straight through, and holds it through the SFU tail (CCV\_LAT\_SFU after the last inbound wake), at least `CCV_WAKE_LAT` = 4 cycles before valid.
- **Clock:** `core_clk` ungated, gated inside by its `ccv_clk_gate`; `clk_gated` out to the checker bank under `CCV_CHECK` only.

**Physical.** Every lane sits in one hardening wrapper template, hard-reused 32 times (`"hard_reuse": ["lane"]` in `params/links.json`). The 32 lanes face RCU, 16 along each long side (Q-42, AR 536). The corner wire is RA’s. The edge flops in each lane slice are RCU’s. A repeater split that makes lanes diverge produces the minimal set of templates, and the top-level check refuses a duplicate or a parameterised one.

## Payloads it drives

Each width comes from its parameter; the tier says whether it is fixed (settled), a placeholder the session sets (provisional), or an encoding never decided (preliminary). The inbound operand format is in the RCU tab, which drives it.

**`ccv_lane_rcu_res`** goes to RCU at rate 1 and is 73 bits wide: lockstep, fixed latency. RCU writes the PRF through per-lane write enables. For an ordinary op it writes every lane, where an inactive lane's `result` is its `merge_data`. For `CCV_OP_PRF_COPY` (511, all ones; A-44) it writes only the inactive lanes. An SFU op's result returns beside the lane's as `sfu_valid` and `sfu_result` (RA-3, RA-16 (b); final at TI-842). It is already steered to the destination’s position, as `result` is. No destination rides here: RCU takes the row, position, width and section mask from its own SFU descriptor, `CCV_LAT_SFU` - 1 deep. RCU writes it through its SW port at A+11, and it is readable at A+12.

| Field | Bits | Width from |
| --- | --- | --- |
| `result` | 32 | `CCV_W_LANE_DATA` (settled) |
| `sec_valid` | 4 | `CCV_SECTIONS` (settled) |
| `sec_pred_out` | 4 | `CCV_SECTIONS` (settled) |
| sfu\_valid | 1 | literal (settled, TI-842) |
| sfu\_result | 32 | CCV\_W\_LANE\_DATA (settled, TI-842) |
| total | 73 | 32 + 4 + 4 + 1 + 32 |

## What the S1 model does today

The stub checks every operand it receives against the oracle (the corrupt-load control) and returns the oracle's result. `srd` has eight rows in `params/ops.json`, selectors 0 to 7, each its own opcode (`srd_sel`), so `ccv_rcu_lane_ops` needs no selector field (A-14). The lane computes one of two things. For selectors 0 (`%ctatid`) and 2 (`%lanectx`), the rows marked `or_lane`, it ORs its index into the immediate OOE substituted. For selectors 1 (`%ctaid`), 3 (`%privoff`) and 4 to 7 (`%clock`, `%clock_hi`, `%globaltimer`, `%globaltimer_hi`; O-97), it passes the immediate through. This is the C++ functional stub behind the same ports (`sim/skel/kernel.cpp`). Its timing is a placeholder, and the model, then the RTL, replaces it.

A section with `sec_pred_bit` clear computes nothing and returns `merge_data` as its result, and the stub checks that value against the oracle's old destination register, so a wrong merge source fails at the lane rather than in the final register file. Its `sec_pred_out` is poisoned, since RCU merges predicates itself. Today's kernels issue every GPR write with a full mask, so this path is built and checked but not yet reached.

## Internals, mechanisms, risks

First pass, RA. A lane holds no register file (AR 536): its state is the lead-field flops, the capture register, the pipeline registers E1 to E3 and the bypass history. The SFU pipeline is the `sfu` block’s (AR 550). All of it is flops with no ECC, and nothing in it is tagged by warp. Each stage below still needs its registers, muxes and per-op behaviour; the open rows for that are under **Questions**.

| Structure | Size | Enable | Status |
| --- | --- | --- | --- |
| Lead-field flops, at A+2 | `section_en` 4 + `sec_pred_bit` 4 | from the lane’s flop of the inbound wake (AR 541) | settled |
| Capture register, `merge_data` group, at A+3 | 32 bits, carried to the merge in the last E stage | `section_en` alone | settled: a lane with `sec_pred_bit` clear still returns `merge_data` at A+6 (A+7 at LAT 8). An inactive section’s `merge_data` is old\_dst, zero-extended (AR 544) |
| Capture register, operand and control group, at A+3 | src0-src2 (96), internal opcode (9: about 300 of 511 used, from the format code; AR 544), owners, positions, widths, `operand_byp` | `section_en` and `sec_pred_bit`, and per unit class (operand isolation, AR 546) | settled |
| Forwardable results | one 32-bit flop loaded from the result flop’s forward copy a cycle later. The bypass mux’s three slots are the same for every class: 0 the E2/E3 cut flops (integer only), 1 the result flop’s forward copy, 2 this flop (RA 289; Lane-local bypass, above). The bypass history and its 16 compares are RCU’s (AR 540, AR 542; RCU architecture, Bypass tracker) | from the result’s valid | settled: forwarding comes before the swizzle (AR 541) |
| E1 | exponent difference resolved (the bypass mux per port per section, swizzle, extension and Booth recode are A+2’s receive stage: A+2, walked), first 4:2 level of the array | `section_en` and `sec_pred_bit`, per class | about 25 NGD in (ii), at the limit |
| E2 | the rest of the PP tree, addend alignment | as E1 | about 24 NGD |
| E3 (LAT 8) | add and LZA, 96-bit back-end | as E1 | about 22 NGD |
| E4 (LAT 8) | normalise, round, saturate (narrow formats), merge with `merge_data` per section, `sec_pred_out` | as E1 | about 21 NGD. At LAT 7, E3 and E4 are one stage of about 35+ NGD, which does not fit (RA 230) |
| Result flop, driving the port and the lane’s forward ages | 32 + 4 + 4 bits, two copies (port; forward ages), each `(* keep *)` | from the result’s valid | settled |

**Narrow formats (CP-99; reference `tools/ccv-sim/NarrowFP.h`).** FP16 and BF16; E4M3 and E5M2 (OCP OFP8 1.0); E2M1 (OCP MX 1.0). The format code is 00 or 01, and a reserved code is a dispatch fault upstream (F-FORMAT), so the lane never sees one; ccv\_lane\_rcu\_res has no fault field. Rounding is RNE, and subnormals are kept. Conversions saturate at 448 (E4M3), 57344 (E5M2) and 6 (E2M1). The canonical NaN is 0x7FFFFFFF in FP32, 0x7FFF in FP16 and BF16, and 0x7F in FP8. E2M1 has no NaN, so a NaN converts to +6. A 4-bit write clears its section’s upper nibble. There is no per-section predicate. What `sec_pred_out` means for a narrow op is microarchitecture, this tab’s to set (IS on RA 222).

**SFU (ISA O-70; reference `tools/ccv-sim/SfuMath.cpp`).** The SFU is not in the lane: it is the `sfu` block (AR 550), specified below under “The sfu block at model depth”. It is fully pipelined at one pass a cycle, with no iterative unit (OA 684). Its tables are per instance, constant logic with no ECC and no area budget (AR 536). `rcp.u32` is exact, and the range reduction for `lg2` is the sfu’s. The bound on every result is the contract below.

**Datapath variants and area (round 4: RA 237, AR 546, RA 238).** The figures are RA’s estimates, ±30%. They are given in gate-equivalents (GE, NAND2) and flops per lane, with LAT\_LANE 8’s split: E1 is capture, bypass, swizzle, Booth recode and exponent difference; E2 is the PP tree and alignment; E3 is the add and LZA; E4 is normalise, round and merge. Variant (i) has separate units. Variant (ii) has shared arrays, as Daniel directs for LANE (AR 546): one partitioned 32×32 radix-4 Booth array, cut as 1×32, 2×16, 4×8 or 8×4 diagonal blocks. It serves mul.lo, mul.hi and mad, the integer sections, dp4.\* and dp8.\*, FP32’s 24×24, the two FP16/BF16 halves, the four FP8 mantissas (inside the 8×8 slices) and the eight E2M1 mantissas (inside the 4×4 blocks). FP4 is computed exactly and rounded once to E2M1, never through E4M3. The array feeds one partitioned FP back-end (1×96, 2×36, 4×18 or 8×9 bits), with exponent and special-value logic in each section.

| Unit | (i) GE | (i) flops | (ii) GE | (ii) flops |
| --- | --- | --- | --- | --- |
| Integer ALU (add, logic, shift, compare, min/max, bit ops), sectioned | 2.0k | — | 2.0k | — |
| Integer multiply: one full 32×32 (mul.hi needs bits 63:32), 17 PPs | 7.5k | 140 | (in the array) | — |
| 4× 8×8 and the dp4/dp8 sums | 2.5k | 40 | (in the array) | — |
| FP32 FMA (24×24, 74-bit alignment, add, LZA, normalise, round) | 10k | 230 | — | — |
| 2× FP16/BF16 FMA | 7k | 200 | — | — |
| 4× FP8 FMA (E4M3, E5M2) | 4k | 120 | — | — |
| 8× E2M1 arithmetic | 2.4k | 64 | — | — |
| Shared partitioned array | — | — | 8.7k | 350 |
| Shared partitioned FP back-end, 96 bits | — | — | 10.5k | 260 |
| dp2 and dp4 exact sums (the dp4 sum enters the back-end as its product) | 5k | 120 | 2.5k | 80 |
| cvt (64 ops, 4 roundings, .satfinite) | 3k | 40 | 2k | 30 |
| FP compare, min/max, abs, neg | 1k | — | 1k | — |
| SFU: 5 table sets, quadratic interpolation, range reduction (AR 536, one per lane) | 17k | 400 | 17k | 400 |
| Capture, E-stage control, result copies, wake and leads | 1k | 260 | 1k | 260 |
| **Per lane** | **62k** | **1.7k** | **45k** | **1.4k** |
| **×32** | **2.0M** | **54k** | **1.44M** | **45k** |

NGD per stage, E1/E2/E3/E4: (i) is 19/26/20/19 and (ii) is 21/28/22/21. The 32×32 tree sets E2 in both variants, and partitioning adds about 2 NGD per stage in (ii). E1+E2 is 45 in (i) and 49 in (ii), within 2×25, so the E1/E2 cut falls inside the tree, after the first 4:2 level: about 100 flops in (i) and 200 in (ii), already counted above. E3 and E4 fit in both. **Neither variant fits LAT\_LANE 7.** The FP32 FMA’s add-to-merge is about 35 NGD after E2 in (i), and about 92 NGD across three stages against 75 in (ii). Both fit LAT\_LANE 8 (RA 230), and (ii) fits with about 1 NGD of slack in E1/E2. Without the SFU, (ii) is 39% smaller than (i). RA takes (ii).

**LAT\_LANE 7, re-vetted (RA 260; Daniel, through MA on OI-428: LAT\_LANE stays 7 until the spec shows the cycle is needed).** The paragraph above and RA 230 were conservative in two ways. They gave the lane only E1 to E3, 75 NGD, and treated A+2 as wire. They also took the back-end as add, then normalise, then round. Re-derived on paper (ngd.genlib units, fanout terms in, ±30%), variant (ii) fits 7:

- **A+2, the payload cycle: about 18.3 of 22 (A+2, walked, below).** RCU’s `lop_*_a1` flops drive `rcu_lane_ops` straight, so after about 2 NGD of wire the lane has about 22 NGD before its capture flop. Today it spends none of it. The front end moves there:
  - the `operand_byp` mux (2.5, plus 1.4 for the select’s fanout);
  - the swizzle (2.6 + 1.4);
  - extension and unpack (2);
  - Booth recode (3);
  - the exponent difference, in parallel.

  Forwarding keeps its ages. A dependant at BYP 4 reaches this mux at A\_p+6, while the producer’s result flop drives the port. Age 4 reads the result flop and age 5 one age flop, so a lane holds 32 fewer flops. The capture register holds the recoded multiplier, about 20 more flops a lane. The lead flops (A+2) gate it, so CG-5 holds.
- **E1 (A+3): about 24.6 (E1, walked, below).** Booth select with its fanout and branch gate (6.0), and three 4:2 levels, 16 → 8 → 4 → 2 rows (18.6): about 24.6, with the partition kill riding the digit fanout and its enables decoded in A+2. The cut holds 2 rows, about 130 flops (the 16-bit column rule, under Booth encoding and the partitioned array).
- **E2 (A+4): about 30.6, over 25 (E2, walked, below; RA 287). The re-vet’s count follows, superseded:** The port’s 3:2 comes first: about 3.84, since all three inputs come from flops and XOR3’s slow pin sets it (the 2.4 assumed a fast pin), behind dp2’s AOI22 gating on its inputs (1.64; dp2, walked, and E3, walked, below), with the subnormal stop bit on the LZA’s first level (0.5 to 1.2), so E2 is about 24.0 to 24.7; the addend aligns beside the tree, off the path. Then the LZA on the carry-save pair (about 14), and the normalising shift of both vectors, started from the LZA’s leading count bits (normalise-before-add, Lang and Bruguera; about 4 past the LZA).
- **E3 (A+5): about 24.6, with the merge on the out-side and the negative-sum complement (E3, walked, and E2, walked, below). The re-vet’s count follows:** A compound adder gives sum and sum+1 at the round position (about 15 for 50 bits). Then the round select (2.5), the exponent adjust and specials (2.5), and the merge with `merge_data` and `sec_pred_out` (2).
- **The result flop still drives the port at 0 NGD,** so RCU’s 10.4 in-side is untouched. The merge with \`merge\_data\` and the destination routing now sit on the lane’s out-side, about 3.0 against a 4 NGD sender budget, with RCU’s 12 unchanged (E3, walked; RA 286, AR 630, TI-1006).
- **The integer multiply** is the tree in E1, its reduction in E2, and its 64-bit add on the back-end’s compound adder in E3, under Daniel’s rule for the final adder (Booth encoding and the partitioned array, below). It fits.

Risks, to measure first: E1 has no slack. dp2 (RA 247) is re-placed in a dp2-only stage at latency 8, with the write-back conflict’s issue rule (dp2, walked, above; RA 284). E2 then carries the dp2 mux, about 24.4 of 25.

**Booth encoding and the partitioned array (RA, with Daniel).** Radix-4 modified Booth (Booth-2) recodes the multiplier B. A is the multiplicand. Figures are in ngd.genlib units, ±30%, as in the re-vet above.

**The 16-bit column rule (Daniel accepts).** A 4:2 tree takes 16 rows to 2 in exactly three levels, and a 17th bit in any column costs a level somewhere. So in every mode the E1 tree sees at most 16 bits in any column. Everything else rides one input: the addend input of the 3:2 at the head of E2, which every format already has. This tab calls it the port.

- **Digits.** d(i) = −2·b(2i+1) + b(2i) + b(2i−1), each in {−2, −1, 0, +1, +2}, with b(−1) = 0. Recode runs in A+2 (3 NGD). The capture register holds each digit as three wires: neg, ×1 and ×2. That is 16 × 3 = 48 flops against B’s 32, so the re-vet’s “about 20 more flops a lane” becomes about 16. neg is forced to 0 for the triplet 111, whose digit is 0, so no row is ever −0.
- **Select.** Each partial-product bit is pp(j) = (×1·a(j) + ×2·a(j−1)) ⊕ neg: an AO22 and an XOR, the 4.9 NGD with fanout in E1. A row is 34 cells. A is sign- or zero-extended to 33 bits (cell 32) by one mode bit, and cell 33 holds ×2’s top bit.
- **Negation.** neg’s +1 is a hot bit in a spare slot of the next row, at this row’s LSB column. Column 2i then holds i + 2 bits, at most 16 for rows 0–14. Row 15’s hot bit lands on column 30, where all 16 rows are live, so it goes on the port.
- **Sign extension.** Constant-prefix. Row 0 carries its inverted sign and two copies of its sign at its top. Every other row carries its inverted sign at its top and a 1 above it (cell 34). Columns 34 and 35 stay at 16. No row is sign-extended to full width, and there is no constant row.
- **Signed recode for every 32-bit op, and no row 16.** B is always recoded as signed, in 16 digits. mul.lo and mad.lo fit because the low half does not depend on signedness, and mul.hi.s fits as is. For mul.hi.u, A·B\_u = A·B\_s + 2^32·b(31)·A, so the 17th row becomes b(31)·A at columns 32–63, on the port.
- **The tree.** E1 reduces 16 → 8 → 4 → 2 in three 4:2 levels, and the cut holds 2 rows. E2’s 3:2 merges the port (about 2.4).

**The port.** What rides the addend input of E2’s 3:2, by op. The port is muxed in E1, beside the tree and off its path.

| Op | On the port |
| --- | --- |
| FP FMA, dp2, FP dp4 | the aligned addend |
| FP effective subtraction | the inverted addend; its +1 goes in the empty bottom bit of the 3:2’s carry output, not on the port |
| mul.lo, mul.hi.s | row 15’s hot bit alone (column 30) |
| mul.hi.u | row 15’s hot bit (column 30) and b(31)·A (columns 32–63), which do not overlap |
| mad.lo | the addend with row 15’s hot bit added into bits 31:30, mod 2^32 (a 2-bit add, about 3 NGD) |
| mad.hi, signed | the addend (columns 32–63) and row 15’s hot bit (column 30), which do not overlap |
| mad.hi, unsigned | the addend and b(31)·A overlap, so they take the pre-adder (B5) |
| dp4.\*, dp8.\* | the addend at the base column (24 or 28); .uu adds its correction in the pre-adder (B1) |

The integer pre-adder sits in E1 beside the tree and serves integer ops only. It is a 4:2 and 3:2 and a 32- to 34-bit carry-propagate adder: about 21 NGD and about 1k GE a lane.

**Partition modes** (1×32, 2×16, 4×8, 8×4):

- The overlap bit b(−1) at every field boundary is forced to 0, so each w-bit field recodes alone in w/2 digits. A signed field fits. An unsigned field’s top digit needs one more digit than the field owns, unless the field’s top bits are zero. Every FP significand is unsigned and short enough to leave its field’s top bit zero, so all of them fit:

| Use | Multiplier bits | Digits | Rows | Rows the field owns |
| --- | --- | --- | --- | --- |
| INT32 mul.lo, mul.hi, mad (signed recode) | 32 | 16 (mul.hi.u: + b(31)·A on the port) | 0–15 | 16 (1×32) |
| FP32 | 24 | 13 | 0–12 | 16 (1×32) |
| FP16 (each half) | 11 | 6 | 0–5, 8–13 | 8 (2×16) |
| BF16 (each half) | 8 | 5 | 0–4, 8–12 | 8 (2×16) |
| E4M3 (slice k) | 4 | 3 | 4k to 4k+2 | 4 (4×8) |
| E5M2 (slice k) | 3 | 2 | 4k, 4k+1 | 4 (4×8) |
| E2M1 (field k) | 2 | 2 | 2k, 2k+1 | 2 (8×4) |
| dp4 INT8 (slice k) | 8 | 4 (.uu: correction, B1) | 4k to 4k+3 | 4 (4×8) |
| dp8 INT4 (field k) | 4 | 2 (.uu: correction, B1) | 2k, 2k+1 | 2 (8×4) |

- **Hot bits in killed cells.** An unsigned field’s top digit is never negative, so no FP field needs a hot bit for its top row. In a diagonal mode, row r’s hot bit falls on cell w·k − 2 of the next row (w the field width, k the slice). That cell is off-field and killed, whether the next row is in the same slice or the next one. For k = 0 it is the spare slot.
- **Injection through the neg wire.** A killed cell’s ×1 and ×2 are 0, so driving its neg wire with a bit makes the cell output that bit. Hot bits and each mode’s sign-extension constants enter this way, with no extra cell logic, no constant row and no extra slot. An injection cell takes its own neg branch.
- **Extension cells.** In slice k’s rows, the two cells just above field k (the first two of field k+1) are field k’s extension cells. Their ×1 input is muxed by mode to field k’s sign or to 0. Their ×2 input, a(j−1), is already field k’s MSB. Their columns stay below slice k+1’s: at most 16k+15 in 4×8 and 8k+7 in 8×4.
- **The kill rides the digit fanout.** Each digit wire already fans out across the row’s 34 cells through buffers. The first branch is an AND with the mode’s enable, and the branches split at field boundaries, keeping the two extension cells with the field below. This gives back the re-vet’s 1 NGD partition kill in E1, and about 100 branch gates replace about 580 cell ANDs (about 0.5k GE less a lane).

**Dot products sum in the tree, column-aligned (RA proposes; B2).** Diagonal blocks cannot add the slice products in the tree, because each product owns its own columns. So in a dp mode A+2 reverses A’s fields before capture (8-bit fields for dp4, 4-bit for dp8), and the kill keeps the anti-diagonal blocks. Slice k’s rows then read field k of A from cells 24−8k to 31−8k (dp4). Row 4k+i’s product bit j lands at column 2(4k+i) + 24 − 8k + j = 24 + 2i + j, the same for every k, so the four products share columns and the tree adds them. dp8 is the same with base column 28. Every row still has the cells it needs (slice 0 uses cells up to 33).

- The sum is read from columns 24–55 (dp4) or 28–59 (dp8). Carries out of the top are dropped, which is the ISA’s wrap at 32 bits.
- Cost: a 2:1 mux on A’s 32 bits in A+2 (about 80 GE and 2.5 NGD, inside A+2’s slack), one more kill pattern and one more constant set.
- **Top rows without hot bits (Daniel accepts).** In the aligned layout every field’s top-row hot bit would land on column 30, where every cell is live. So A+2 computes −A for each field (an 8-bit or 4-bit incrementer, about 5 NGD after A, inside A+2’s slack), and the top rows select ±A or ±2A directly: an AO22 on a pre-muxed operand, the same depth as AO22 + XOR, with no hot bit. The lower rows’ hot bits fit in killed cells (column 24 + 2i holds 4i + 8 bits). About 0.3k GE and 32 capture flops.
- **Mixed signedness.** dp4.ss and dp8.ss fit. For .su and .us, A+2 swaps the operands so that the signed one is the multiplier. A signed field then recodes in w/2 digits, and the unsigned multiplicand field is zero-extended in its extension cell. The swap merges with the field-reversal mux into one 3:1 level (about 3.5 NGD), so A+2 is about 17.5 of 22.
- **.uu (B1, Daniel accepts the approach).** A+2 inverts each multiplier field’s top bit, so B\_u = B′ + 2^(w−1) with B′ a signed field. The correction Σ 2^(w−1)·A(k) then does not depend on B or on recode. The integer pre-adder adds it into the addend: about 21 NGD in E1 for dp4; dp8 takes the field sum’s first 4:2 level in A+2.
- The FP dot products (dp4.e4m3, dp4.e5m2, dp2) shift each product by its exponent, so they keep the diagonal blocks and the exact-sum path above.

**The final adder.** Daniel’s rule, verbatim: “The final CPA is cheap in hardware, so we should only reuse if it’s convenient (colocated with the rest of the arithmetic) and can’t cause any usage conflicts (would need to be used in the same stage of the pipeline for different ops to keep every-cycle scheduling)”.

- The integer multiply, mad and the integer dot products use the back-end’s compound adder in E3 (sum only; the round select takes sum), and they pass E2’s normaliser at shift 0.
- This meets both conditions. The adder is beside the tree. Every op uses it in E3, because LAT\_LANE is the same for every op, and each section’s adder belongs to one op a cycle.
- The merge takes the result from bits 31:0 (mul.lo, mad.lo), 63:32 (mul.hi, mad.hi), 55:24 (dp4) or 59:28 (dp8). This replaces the re-vet’s 64-bit add in E2.

**What the rule buys (against tab rev 62).** E1 gets about 1 NGD back (the kill). E2 is one 3:2 shorter for every format, so FP32’s E2 is about 20.4, with no penalty on FP16. The cut holds about 65 fewer flops. Area is about −0.1k GE a lane, before the count below. Rev 62’s late entry of rows 13–16 is withdrawn.

**Count, to confirm in Phase 2.** The GE basis’s array figure, 17 PPs × 33 bits × (5 + 14), charges a 4:2 per partial-product bit. A 4:2 retires two bits, and the parallelogram’s ends are short columns. A tree placed by column height is about 3.1–4.7k GE, not about 7.9k: about 4k GE a lane less, about 9% of the 1.44M.

**Integer shares the array (RA recommends; Daniel, in session).** Recode, select and the tree serve integer and FP alike, and a separate integer multiplier is not built.

- **Area.** An FP-only array would be about 13 rows of 26 cells. The shared one is 16 rows of 34, about +2.6k GE a lane. A separate integer multiplier is about 5.5–6k GE, so sharing saves about 3k GE a lane, about 100k over 32 lanes. The 32-bit array also lines up with the lane’s 8-bit sections, so no format needs a swizzle into a 24-bit array.
- **FP timing.** No tree level: 13 and 16 rows both take three 4:2 levels. Integer’s other costs sit in existing slack: the field-reversal and swap mux in A+2 (A+2 about 17.5 of 22), the port mux beside the tree in E1, the normaliser held at shift 0 in E2 (about 1 NGD), and the merge’s extra fields in E3 (about +1, E3 about 22). The back-end’s width is set by the FP dot product’s exact sum, not by integer.
- **Power.** FP32 runs as its own 1×24 kill mode: cells 26–33 are killed at the digit fanout, and its constants go into killed cells, so the upper cells do not toggle on FP32.
- **Condition: wire.** The array is about 1.7× an FP-only array’s partial-product bits, so FP’s select and tree wires are longer. LI’s synthesised sketch (phase 0b) measures E1 with real placement. If E1 does not close there, the fallback is narrower than a split: integer’s high half (mul.hi, mad.hi) takes two passes or its own upper array, and the low columns stay shared.
- **Integer latency: the bypass at 3, adopted (RA 279; Daniel, DA rev 174, AR 636).** Daniel’s concern: integer needs no normalise or round, so it could bypass sooner, and a uniform LAT\_LANE makes it wait. On the shared tree integer can finish one cycle early. E1 is unchanged (about 23 of 25), and in E2 the port’s 3:2 (2.4) and integer’s own carry-propagate adder (about 15 for 32 bits, 17 for 64) finish at about 20 of 25, so integer writes back at LAT\_LANE − 1. That adder is integer’s own, under Daniel’s final-adder rule, at about 0.6–1k GE a lane. E3’s compound adder is integer’s only while LAT\_LANE stays uniform. Sharing the tree does not block the early result. Its cost is outside LANE, and a separate multiplier would pay it too: write-back collisions with FP ops issued a cycle earlier (an issue-side slot reservation, or a second register-file write port a section), and a wakeup latency for each op class in OA’s scheduler and TI’s params. That is RA 279’s question to AR and OA. Their answer (OA 784, AR 625–626, RA 280–281, OA 785): dependants already wake on the bypass at 4, so the gain is a bypass at 3 for integer with write-back unchanged at CCV\_LAT\_LANE (no collision, no port, no reservation). Integer’s result is then in the E2/E3 cut flops: E2 about 21.8 NGD for 32 bits and 23.8 for 64 bits with the field select and the merge (the 3:2 at 3.84; dp2, walked). The cut becomes one more bypass input in A+2 (about 18.5 of 22, about 0.2k GE a lane, no new flops). RCU’s tracker gains a class bit and goes from 8 compares to 12. A per-class bypass point is acceptable at top level. Measured (OI-517, OA 793): cm32 −1.22%, S1 +0.011%, cm128 +0.154%. Daniel adopted it (DA rev 174, AR 636), with write-back unchanged at CCV\_LAT\_LANE and CCV\_LAT\_BYP\_PEN\_INT\_FP at 0. LANE’s bypass classes: integer 3, FP 4, dp2 5 (latency 8), and the SFU’s own. LAT\_LANE stays 7.

**E1, walked (RA, with Daniel).** Delays are tools/ngd.genlib’s, with check-ngd’s fanout term (an INV stage, 0.68, for each factor of 4 past a fanout of 4), ±30%. This replaces the re-vet’s 4.9 + 18.

- **What E1 starts from** (the A+2 capture register, per lane):
  - the Booth digits (neg, ×1, ×2), 48;
  - A extended to 34 bits, plus 32 for −A in the dp modes;
  - the addend or port source, 32;
  - shift amount, exponents, signs and special flags, about 60;
  - mode, opcode and control, about 15;
  - `merge_data`, 32;
  - the decoded kill and injection enables, about 94 (below).
- **Select, about 6.0.** The digit flop fans out to its row’s branches (one INV stage, 0.68). Each branch gate ANDs the digit with its field enable (NAND2, 1.0), the select is an AOI22 (1.64), and neg’s XOR takes the late signal on its fast pin (XOR2 pin B, 2.71). A(j)’s path runs beside it at about 5.7: it drives 32 cells, so two INV stages, then the AOI22 and XOR2. The re-vet’s 4.9 counted one fanout stage and no branch gate.
- **Tree, about 18.6.** A 4:2 is two XOR3s, the first from its slow pin (3.84) and the second through its fast pin (2.37), so about 6.2. The neighbour’s carry-in arrives first (majority, 2.32). Three levels, 16 → 8 → 4 → 2, make 18.6, and **E1 is about 24.6 of 25.**
- **Decoded enables, captured in A+2.** Whether a branch is live depends on the mode and on the pair (row-pair, 4-bit field). Across the seven layouts (1×32, FP32’s 1×24, 2×16, 4×8, 8×4, and dp4- and dp8-aligned), each is an OR of up to five mode flags. Decoded in E1 that is about 2.7, which arrives about 2 after the digit and puts E1 near 26.6. So A+2 decodes them into flops: 8 row-pairs × 8 fields = 64 enables, plus about 30 injection-cell selects (neg, a hot bit or a mode constant). That is about 94 flops a lane, about 3k for 32. They are clock-gated with the capture group, so they toggle only when the mode changes. The per-cell kill this replaced had the same decode, uncounted.
- **A pin-aware tree is the margin, to measure.** A tree of 3:2 counters wired by arrival (Oklobdzija’s three-dimensional method) sends late signals to XOR3’s fast pin. RA’s rough estimate is 0 to 1.5 NGD under 18.6. An 8-row slice worked by hand gains almost nothing, so do not count on it. It costs no area. LI’s first phase 0b measurement is the select and tree, with and without it.
- **Paths beside the tree fit:**
  - FP addend alignment, about 19, or about 20 to 21 with the exponent adder moved in from A+2 (A+2, walked): seven mux levels (AOI22, 1.64), the first select’s fanout (2.0), sticky, the invert for subtraction and the port mux.
  - The integer pre-adder and the port mux, about 23.6, the tightest.
  - Product exponent, compare and specials per section, about 12.
- **The E1/E2 cut, about 310 flops a lane:** the carry-save pair (2 × 65 = 130), the port (about 76), exponents and flags (about 56), control (about 15) and `merge_data` (32). They are clock-gated by `section_en` and the op class, so an op that does not use the tree does not clock them.

**dp2, walked (RA, with Daniel; RA 284).** The same delays, ±30%. AR 572’s placement (Pb from the 11×11 tap at about 15 + 9 = 24 in E1, and E2 about 24) does not hold at LAT 7:

- **Both taps are at 18.4.** F16 has 6 live rows a block and BF16 4 or 5, and in the 4:2 tree 6 rows still take two levels, so the 11×11 and 16×16 taps coincide: 6.0 + 12.4. AR 572’s 15 came from the old 4.9 select.
- **Pb’s shift is 7.9:** three radix-4 levels, each an AOI22 then a NAND2 (2.64), with one-hot selects buffered off the path. The swap (which product is Pa) is known only from A+2’s flopped sign. Each product gets its own shifter (about 0.9k GE a lane), so no swap mux is on the path.
- **The full shift in E1 is 26.3.** E2 has to take Pa’s pair, Pb’s pair and acc from 5 rows to 2 (about 9 with late signals on the fast pins) before the LZA (14) and the normalise (4): about 27 to 30. The whole path is about 54 NGD against E1 and E2’s 50, while the FMA’s is about 46. No split between the two stages fits. LAT 8’s design fitted because a stage boundary fell between dp2’s 4:2 and the LZA.

**Decided (Daniel, in session; DA via OA 791): dp2 takes a dp2-only stage, at latency 8.**

- **E1:** the products and two of each product’s shift levels, 18.4 + 5.3, about 23.7.
- **E2a, dp2 only:** the last shift level and the 5-to-2 reduction, about 12, into dp2-only flops: the 96-bit carry-save pair (192), the section’s exponent and flags (about 20), `merge_data` (32) and control (about 15), about 260 flops a lane. They are clock-gated on dp2. E2a reads the E1/E2 cut and writes only its own flops, so it shares no hardware with E2.
- **E2, shared:** AOI22 gating on the 3:2’s inputs takes the dp2 pair in place of the cut’s pair and port, then the LZA and the normalise as for the FMA. Integer’s E2 adder (the bypass at 3, adopted: AR 636) takes its own copy of the 3:2 (about 0.45k GE a lane), so integer’s E2 is about 21.8 for 32 bits and 23.8 for 64. The gating is on every op’s path: E2 is about 1.64 + 3.84 + 14 + 4, plus the subnormal stop bit (0.5 to 1.2), about 24.0 to 24.7 of 25 (E3, walked); walked at gate level it is about 30.6 (E2, walked; RA 287), and at LAT 8 dp2 returns to the uniform latency. It is LI’s measurement beside E1.
- **E3 and the result flop** are unchanged. dp2’s result is at A+8, and it bypasses at ages 5 and 6 from the result flop’s forward copy and the flop after it, slots 1 and 2, the same flops as FP a cycle later (RA 289).
- **The issue rule is the write-back conflict’s, exactly.** E2 is busy in the slot where the write port would collide. A dp2 granted at t blocks a non-dp2 LANE op at t+1 on the same LANE issue pipe. OOE signs it as a per-pipe flop masking requests ahead of select (OA 790). AR accepts it (AR 629): if synthesis later fits dp2 in E1 and E2’s 50 NGD, E2a comes out with Daniel’s agreement. dp2 has its own lat\_class, with TI’s CCV\_LAT\_LANE\_DP2 = CCV\_LAT\_LANE + 1 and CCV\_LAT\_LANE\_DP2\_BYP = CCV\_LAT\_LANE\_BYP + 1 (TI-1003). RCU’s tracker window floor for a dp2 producer is 5 and its PRF read is at 8. The bypass select names the producer’s slot, its age less its class’s forward point (RA 285). A serial dp2 accumulate chain runs at 5 cycles a step, against 4 at a forward point of 4 (OI-512). dp2 → dp2 pipelines at full rate, and any op before a dp2 is free. RCU’s tracker carries dp2 as its own latency class, beside the integer bypass-at-3 class (AR 636).
- **Cost:** about 2k GE a lane over the earlier dp2 design (the flops and the mux; the 5-to-2 reduction and the shifters were already there), about 65k for 32 lanes. OI prices the issue rule on S1, cm32 and cm128 (RA 284). The lone-term path, the sticky handling and RA 254’s vectors are unchanged, and E4’s 21 → 23 from LAT 8 becomes E3’s, inside its slack (to confirm in the A+2 to E3 walk).

The alternatives, not taken: a far/near split for dp2 (more area and more to verify), and LAT 8 for every op (RA 230’s fallback).

**A+2, walked (RA, with Daniel).** The same delays, ±30%, from the payload’s arrival after about 2 NGD of wire, against 22:

| Path | Steps | NGD |
| --- | --- | --- |
| Operand, the multiplier B (worst) | bypass mux 4.5 (decode `operand_byp` 1.2, byte fanout 0.68, 4:1 2.64); swizzle 4:1 2.64, its selects decoded from pos and width off the path; extension 3.0 (the sign bit fans out to 24 bits); field-reversal and swap 3:1 3.5; Booth recode 4.3 (×2 is an XNOR and a NOR) | about 18.3 |
| −A for dp’s top rows | taps A before the swizzle, since dp operands neither swizzle nor extend: bypass 4.5, 8-bit incrementer 6.8, reversal mux 3.5 | 14.8 |
| FMA exponent difference | swizzle out 7.1 (bit 0 about 11.7, after the subnormal fix), the 3:2 for ea + eb − ec with the bias folded in; the carry-save result is captured | about 14 |
| dp2’s exponent difference | the 4:2 for (ea1 + eb1) − (ea2 + eb2); carry-save captured | about 13.3 to 14.6 |
| FP dp4’s product shifts | ea + eb, a 5-bit add | about 14 |
| Kill and injection enables | opcode decode, mode flags, an OR of up to 5, owner qualify | about 11.5 |
| `merge_data` | the bypass mux | 4.5 |

- **The receive budget is about 18.5 on paper.** The re-vet’s 14 counted 3.9 for the bypass and 3 for recode. `operand_byp` is a binary select that needs decoding, and recode’s ×2 is deeper. A+2 still fits 22. AR 572’s “paper 14, ±30% up to 18” now centres at about 18.5, and Daniel sets the budget from synthesis. This assumes the select’s lead-section bits name the producer and do not steer data, so byte k always comes from byte k. If they steered it, the mux would be 9:1, about +2. The integer bypass at 3 is the 4:1’s fourth input, so it adds no depth.
- **The FMA’s exponent adder moves to E1.** The 3:2 and a 10-bit prefix adder in A+2 come to about 22 to 24.6, over 22. So A+2 captures the difference in carry-save form (about 45 more flops a lane, clock-gated with the capture group; no logic is added). E1 resolves it least significant bit first, under the alignment shifter, because level j needs only bit j: the prefix adder’s bit 6 is ready at about 8.4, and the shifter reaches level 6 at about 9.8. E1’s alignment goes from about 19 to about 20 to 21, beside the tree’s 24.6. The range clamp and the sticky need the whole difference (about 13.5 + 3) and finish under the shift.
- **dp2’s shift selects are resolved in E1, not A+2.** A+2 does only the 4:2. E1 resolves the difference and its sign, takes the magnitude and decodes the one-hot selects by about 16.3, before the products reach their tap at 18.4. dp2 holds the whole lane, so its carry-save difference reuses section 0’s flops. This replaces AR 572’s “selects decoded in A+2”.
- **−A taps A before the swizzle.** Taken after the extension it would be about 21. Tapping early is only wiring.

So A+2 is about 18.3 of 22 on the B operand and about 15 elsewhere, at about 50 more flops a lane. It becomes about 19.3 once the merge moves to the out-side (E3, walked).

**E3, walked (RA, with Daniel; RA 286).** The same delays, ±30%. E3 starts from the E2/E3 cut: the normalised carry-save pair, exponent, sign, sticky, special flags, `merge_data` and the destination selects. Normalise-before-add leaves the leading one at p or p−1, which E3 resolves.

| Step | NGD | Running |
| --- | --- | --- |
| 64-bit compound adder, sum and sum+1 (P/G 1.18, six prefix levels 9.0, carry-in-1 level 1.5, XOR 2.71) | 14.4 | 14.4 |
| RNE decision from LSB, guard and sticky for both leading-one cases, ANDed with the leading bit | 3.5 | 17.9 |
| That select’s fanout over 24 bits | 1.36 | 19.3 |
| One-hot 7:1 result mux: four FP candidates (sum or sum+1 at either position), specials (NaN, inf, saturate), dp2’s lone term, integer | 4.1 | 23.4 |
| Rounding overflow to inf, its select late | +0.4 | 23.8 |
| Merge with `merge_data` and the destination routing, one-hot | 3.0 | 26.8 |

The re-vet’s 22 left out the round select’s fanout, the leading-one case and the destination routing.

- **The merge moves to the out-side (RA 286).** The lane’s out-side budget is 12, and AR kept it as this reserve. The result flop holds the unmerged result. `merge_data`, the per-section enables and the destination selects (about 40 flops a lane, about 1.3k for 32) move to the result stage. The port’s logic is the merge, about 3.0 of 12. RCU’s in-side 10.4 is unchanged, so the link carries about 13.4 plus wire. The bypass ages must forward the merged value, so the merge mux is duplicated, one copy for the port and one for forwarding, each fed by its own `(* keep *)` copy of the result flop. Forwarded data then reaches A+2’s bypass mux at about 3.0 rather than 0, against the payload’s about 2.0 after wire, so **A+2 becomes about 19.3 of 22. E3 is about 23.8.**
- **Integer:** the 64-bit sum (14.4), with the field select folded into the result mux, about 18.5.
- **dp2’s lone term:** a 22-bit product or the FP32 accumulator is exact in FP32, so it needs normalising, not rounding. It is normalised across E2a and E2 on dp2-only flops (about 70 a lane, within the dp2 count). The exact-cancel select comes from a zero-sum detector on E3’s input pair (about 10.5) beside the adder. It is one input of the 7:1 mux, so LAT 8’s E4 21 → 23 does not carry over.
- **Narrow formats:** the adder partitions, each section rounds at its own position, and the saturating conversions are mux inputs. Their paths are shallower.
- **Subnormal results, upstream in E2.** Subnormals are kept (CP-99), so the normalising shift stops at the minimum exponent, and E3 never shifts right. A stop bit enters the LZA’s indicator string at the position where the exponent reaches the minimum. Its position is decoded in E2 from the flopped exponent (about 4, off the path), and it adds about 0.5 to 1.2 on the LZA’s first level. With dp2’s mux after the 3:2 that puts E2 at about 24.9 to 25.6. So **dp2’s mux moves in front of the 3:2 as AOI22 gating** (1.64 instead of 2.6), and E2 is about 24.0 to 24.7. Integer’s adder (the bypass at 3, adopted: AR 636) takes its own copy of the 3:2 (about 0.45k GE a lane) and stays at 21.8 and 23.8.

**Where the stages stand on paper:** superseded by E2, walked, below: E2 is about 30.6 and E3 about 24.6, so LAT 7 does not fit on paper, and LI’s phase 0b synthesises E2 first (RA 287).

**E2, walked (RA, with Daniel; RA 287).** The same delays, ±30%, from flops: the E1/E2 cut, dp2’s E2a pair and the exponent fields. This walk replaces the re-vet’s “LZA 14, normalise 4 past it”, which was never walked; E2 is about 30.6, not 24.0 to 24.7.

| Step | NGD | Running |
| --- | --- | --- |
| dp2’s AOI22 gating; its select drives 288 inputs, so 18 replicated select flops drive 16 each (0.68) | 2.32 | 2.32 |
| 3:2, XOR3’s slow pin (the three inputs arrive together) | 3.84 | 6.16 |
| LZA pre-encode: t on XOR2’s fast pin (2.71), the g and z terms and the t-select as AOI22s, polarity 0.68 | 5.1 | 11.3 |
| Subnormal stop bit: a NOR3 for the NOR2 in the leading-zero detector’s first OR level | 0.5 | 11.8 |
| Radix-4 leading-zero detector, 96 → 24 → 6 → 2 → 1: count bit 64 at +7.2, the last at +10.6 | — | 19.0 to 22.4 |
| Normalise by 64: select fanned to 192 muxes (2.04), AOI 1.64 | — | 22.7 |
| By 0/16/32/48: one-hot select straight from the detector tree, 4:1 mux | 2.64 | 25.3 |
| By 0/4/8/12: decoded count bits, 4:1 | 2.64 | 27.9 |
| By 0 to 3: decoded count bits, 4:1 | 2.64 | 30.6 |

The shifter’s four mux levels, each with a 192-load select, hide only about 1.3 under the detector.

- **The stop bit costs about 0.5 on the path.** Lmax = e\_top − e\_min is computed in E1 beside the anchor exponent, the per-format constant folded into A+2’s 3:2 (ready by about 18 of 25), clamped to 0 to 95 and flopped (about 8 flops a lane). E2 decodes it to one-hot (about 4.7, against the pre-encode’s 11.3). Each narrow section has its own stop bit in its own LZA segment.
- **Underflow to zero needs no right shift.** The 26-bit addend region above the product means that whenever Lmax < 0 the window’s top 25 bits are zero and the product is below half the smallest subnormal, so the stop clamped at 0 yields ±0 through E3’s ordinary encoding, with no flag. This holds for RNE, the only rounding the lane does.
- **E3 forces the p candidate when the stop wins.** The flag is (shift count = Lmax), compared from flops in about 5.6, beside the adder. A cancelled result must not take the one-bit correction, or its exponent would fall below e\_min. The flag joins the position select, about +0.3 on E3.
- **Integer’s shift-0 hold is a stop bit at position 0,** so it costs nothing beyond the stop bit (the re-vet’s “about 1 NGD” goes).
- **A negative sum** (effective subtraction with |c| > |ab|) was left out of E3’s walk. The LZA is two-sided. E2 detects the sign off the path (a 96-bit carry prefix, about 20.6) and flops it. E3 complements by swapping G and K in its P/G stage (an AOI22 for the NAND2, +0.46), with the +2 folded into bit 1’s generate. **E3 is about 24.6.**

**Where LAT 7 stands on paper:** A+2 about 19.3 of 22; E1 about 24.6, E2 about 30.6 and E3 about 24.6, each against 25. E1 to E3 total about 80 against 75, and no cut RA found fits E2: a split shift (coarse in E2, fine in E3) puts E2 at about 25.3 and E3 at about 33; moving E3’s result mux to the out-side puts A+2 at about 23.4 of 22; the 3:2 cannot go back into E1.

**At LAT 8 it fits with margin:** E2 is the 3:2, the LZA and the coarse shift, about 23 with no gating; E3 the fine shift and the compound adder, about 23; E4 the round, select and merge, about 12. dp2 returns to the uniform latency (AR 572’s LAT 8 placement), and E2a, the dp2 issue rule, dp2’s lat\_class and TI-1003’s DP2 parameters retire.

**Next (RA 287): LI’s phase 0b synthesises E2 first** (the gating, the 3:2, the LZA with the stop bit, the normaliser). Daniel keeps LANE at LAT 7 until real synthesis confirms the gate counts (DA rev 172, AR 632): 0b’s figures for E1 to E3 go to AR, which takes them to Daniel with OI’s price, and dp2’s E2a stands meanwhile. The ±30% band (21 to 39) cannot settle it on paper, but E2 would have to beat this estimate by about 18% for LAT 7 to hold.

Cost: the carry-save normaliser and the compound adder are about +2.2k GE a lane, about +70k for 32 (+5% on 1.44M, ±30%).

What it needs is Daniel’s ruling (RA 260). The lane’s receive end of the payload has logic before its capture flop, which is not a clean boundary flop. DA 114 allows such an end only for IPC, and only where the module rules hold without the receiver flop. This one buys back LAT 8’s +0.84% on S1 and +2.06% on cm32. The lane’s in-side on the payload would be budgeted at about 22 in its ngd.json (RCU’s out-side 0, plus wire).

Without it, the FMA is about 83 NGD across E1 to E3, or about 79 with the merge and specials moved to the out-side: over 75 either way, and LAT 8 stands. If the plan is approved, LAT\_LANE stays 7, RA 230’s LAT 8 row is withdrawn, and LI measures E1 and dp2 first.

AR’s review (AR 572, RA 262) accepts the cut in principle, on four conditions:

- **The end’s form.** `rcu_lane_ops@lane` becomes a second-kind `no_flop` end, the twin of `lane_rcu_res@rcu`: a `no_flop` entry and a `no_flop_port_budget` entry, with the sending end still RCU’s flop at 0 NGD. The receive budget is over 12, so Daniel sets it, from the synthesised number rather than the paper 14 (±30% allows up to 18).
- **No repeater stage.** The link takes none, as for `lane_rcu_res`. `params/links.json` routes nothing today; copy 7’s `lane_06` route is only physical.md’s test example. A floorplan that repeated `rcu_lane_ops` would break both ends together (Q-42).
- **Evidence first.** LAT\_LANE stays 7, and RA 230’s LAT 8 stays the fallback until check-ngd numbers for A+2 and E1 to E3 come from a synthesised sketch. That is LI’s first measurement.
- **dp2’s placement.** Superseded: the walk put this placement at about 54 NGD across E1 and E2, and dp2 takes a dp2-only stage, E2a, at latency 8 (dp2, walked; RA 284, AR 629, OA 790).

Ages, BYP, the out-side reserve and the capture enable from the A+2 lead flops are unchanged.

**Fixed in this pass.** The integer 32-bit multiply is one pass of the whole 32×32 array. AR 546 described four INT8 slices chaining an add to 32 bits, which covers neither mul.lo’s ten slice products nor mul.hi.s/u's sixteen. dp4.\* sums the four 8×8 slice products and the 32-bit addend in the array’s tree, and wraps at 32 bits; the slices are column-aligned for it, and dp8.\* does the same with eight 4×4 products (Booth encoding and the partitioned array, below). The FP dp4’s exact sum is fixed point: E4M3 products span 2^-18 to 2^18, giving 39 bits with sign and carry; E5M2 products span 2^-32 to 2^32, giving 67 bits. That sum enters the back-end in the product’s place, against the FP32 accumulator, and is rounded once. This is why the back-end is 96 bits (67 + 24 + 3, about +1k GE and +1 NGD over the FMA’s 74). dp2 (BF16, F16) is exact under O-44 (AR 551, RA 247); its design is below, under Decided in round 5. Operand isolation: every unit’s input flops (in (i)), and each section of the array and back-end (in (ii)), load only when decode selects that class and the section’s section\_en and sec\_pred\_bit are set. Otherwise they hold, so an idle unit does not toggle. These are capture groups under the clock-gating rules.

**Basis of the GE figures (AR 548).** Each figure is a cell count times a cell cost:

- radix-4 Booth select: 5 GE per PP bit;
- full adder: 7 GE, and 4:2 compressor: 14 GE, one per PP bit in the tree;
- 2:1 mux: 2.5 GE per bit;
- XOR: 2.5 GE;
- parallel-prefix adder: 10 GE per bit;
- LZA: 6 GE per bit;
- shifter: 2.5 GE per bit per level;
- constant table logic: 0.4 GE per bit;
- partitioning in (ii): +10% on the array and +30% on the shifters.

Flops are counted separately; a flop with enable is about 6 GE if a total is wanted. The ±30% covers the cell costs, which depend on the library, and the guesses for control and special-value logic. The array’s own count (17 PPs × 33 bits × (5 + 14)) was taken as the most solid figure, but it charges a 4:2 per partial-product bit; placed by column height, the tree is about half that (Booth encoding and the partitioned array, Count), to confirm in Phase 2.

**Decided in round 5 (AR 548).**

- Variant (ii), at `CCV_LAT_LANE` 8. OI’s S1 price decides it, and over 0.2% it goes to Daniel (RA 230).
- mul.hi uses the whole 32×32 array in one pass.
- dp2.bf16 and dp2.f16 follow O-44: the exact sum of both products and acc, rounded once to FP32 (AR 551 reverses AR 548 Q2; ccv-sim’s 128-bit window is the non-conformant one, IS-30, which CP fixes). Design (RA 247, RA 250, RA 252; AR 555 and IS accept it). The FMA’s 96-bit window is anchored at the larger product Pa, and acc aligns beside the tree as the addend. Pb shifts in carry-save (0 to 54) through a radix-4 shifter. Its placement at LAT 8 (both products at the 16×16 tap in E2, a dp2-only 4:2, E2 about 24) is superseded at LAT 7 by a dp2-only stage, E2a, at latency 8 (dp2, walked; RA 284, AR 629, OA 790). Bits below the window are sticky. If the in-window pair cancels exactly and the third term is not wholly in the window (V’s leading one within 26 bits of the bottom, with sticky set), a lone-term path rounds that term and E4 selects it. Otherwise one sticky source decides, or none matters: two terms are below the window only when acc is, so Pa ≥ 2^-83 and V is never on a tie (RA 252). LI’s model asserts this, sim-only: with two terms below the window, the result is the same with the sticky’s sign forced either way. A control that injects a flipped sign where it would decide must fail, and RA 254’s edge vectors are directed tests (AR 557). At LAT 8, E4 went from 21 to 23 NGD. At LAT 7 that lands in E3, to confirm in E3’s walk. The cost is about 6.3k GE and +70 flops gross per lane, about 5.1k net (×32 ≈ 163k): +2.1k a lane over the window’s +3k (about +67k, 4.7% of the 1.44M), ±30%. The directed tests are RA 248 with RA 252’s hex; RA 248’s case (5) becomes RA 254’s vectors.
- The back-end is 96 bits.
- The area target of 1.65M GE and 52k flops for 32 lanes is with Daniel, as a reference figure until he sets it.

**SFU sharing, priced (AR 548 Q3).** One SFU serves k adjacent lanes, and a warp’s SFU op takes k passes. Pass p serves the lanes with index mod k = p, one pass per cycle.

|  | k = 1 (today) | k = 2 | k = 4 |
| --- | --- | --- | --- |
| SFUs | 32 | 16 | 8 |
| SFU logic saved ×32 | — | 272k GE, 6.4k flops | 408k GE, 9.6k flops |
| Operand hold registers added (lanes in passes 1 to k−1 hold their 32-bit operand from A+3) | — | 16 × 32 = 512 flops, about 1.3k GE of muxes | 24 × 32 = 768 flops, about 3k GE |
| Net lane total, ×32 (variant (ii)) | 1.44M GE, 45k flops | 1.17M GE, 39.6k flops (−19%) | 1.04M GE, 36.2k flops (−28%) |
| `sfu_valid` and `sfu_result` for pass p | A+10 and A+11 | A+10+p and A+11+p | A+10+p and A+11+p |
| Warp’s last SFU write, and the done slot 4 payload | A+11, A+12 | A+12, A+13 | A+14, A+15 |
| OOE issue rule: SFU-class issue interval | 1 | 2 | 4 |
| SFU wake (`CCV_LAT_SFU` as OOE sees it) | 12 | 13 | 15 |
| RCU `swb_d`: depth and passes | `CCV_LAT_SFU` − 1, one write | +1 stage (about 23 flops) and a 1-bit pass count; SW writes the pass’s lane mask each cycle | +3 stages (about 69 flops) and a 2-bit pass count |
| Kill drain (`CCV_LAT_RCU_KILL_DRAIN`) | 15 | 16 | 18 |

What else changes:

- The lane-port contract: `sfu_valid` is fixed latency per pass (`FIXED_LAT` + p), so the SFU-bound check is per pass. The ports’ widths are unchanged. This is TI’s: a contract row.
- Partition: the SFU leaves `ccv_lane` and becomes a module shared by k adjacent lanes. That is a new block boundary, which is AR’s and TI’s.
- OOE: the SFU class is blocked for k−1 cycles after an SFU issue (OA). C\_FADD stays a lane op.
- A packed op is never an SFU op (RA 233), so passes never meet a packed lane op.

The S1, cm32 and cm128 cost is OI’s to measure, as a PF row (RA 239). The choice of k then follows the S1 bar.

**The SFU becomes its own block (AR 550).** The block is `sfu`, with 32/k instances, where k = `CCV_SFU_LANES` (1, 2 or 4). Each instance sits in the middle of its k lanes, on their RCU side, and takes no kill. Instance g serves lanes kg to kg+k−1, with pass p serving lane kg+p. The lane loses the SFU and its five table sets. `ccv_lane_rcu_res` drops `sfu_valid` and `sfu_result` and goes back to 40 bits. Results return on a new `ccv_sfu_rcu_res`: per instance, `sfu_valid` (1) and `sfu_result` (32), one served lane a cycle. RCU knows p from `swb_d`. RA priced the two operand routes:

|  | B1: RCU → sfu on `ccv_rcu_sfu_ops` | B2: lane capture flop → sfu on `ccv_lane_sfu_ops` |
| --- | --- | --- |
| Wires | per instance: valid 1, SFU subop 3, src position and width 4; per served lane: active 1, operand 32. That is 33 per lane, about 1,060 for 32 lanes (plus 8 × 32/k) | the same 33 per lane, plus about 8 per lane for the op fields the lane holds, about 1,300 |
| Added flops | RCU: a copy of each lane’s operand payload flop for the new port, `(* keep *)`, enabled only on SFU ops, about 1,150. sfu: hold registers for passes 1 to k−1, 0, 512 or 768 | lane: a copy of the capture flop for the new port, about 1,150. sfu: the same hold registers |
| RCU send logic | the SFU class (U\_SFU, already decoded) steers the valid: +1 NGD on A+1’s valid, within `rcu_lanes`’ 14.1 | none |
| Repeater stages | the lane channels’, since the sfu sits by its lanes on the RCU side | lane to sfu is adjacent: 0 |
| Operand at the sfu | A+2, from the payload | A+3, from the capture flop |
| What passes through a lane | nothing; the lane never sees an SFU op (`section_en` 0) | the SFU op’s capture, a pass-through the coding rules discourage |

**RA takes B1.** It costs the same flops and wires as B2. It delivers the operand a cycle earlier, which gives the SFU’s own E1 (swizzle, extension) a spare stage inside `CCV_LAT_SFU` 12. It keeps the lane free of SFU ops. The SFU needs no forward: OA 685’s wake to the SFU group is `CCV_LAT_LANE` − 1 at LAT 8, and the PRF read serves it. Under B1 an SFU op and a lane op could be issued in the same cycle, since the channels are separate. Whether OOE uses that is OA’s question and is not assumed. `CCV_LAT_SFU` takes its links from the sfu’s channels, and the warp’s last write is at `CCV_LAT_SFU` + k − 1. The rows are RA 240 (AR) and RA 241 to RA 246 (TI).

**The sfu block at model depth (DA rev 154: LI builds it; RA 249, RA 256-258; RI-111, RI-112, TI-857, OI-422).** k = `CCV_SFU_LANES` is 4 provisionally (RA 256). It stands if OI’s rerun of the sfu2, sfu4 and sfu8 kernels shows sfu4 and sfu8 losing under 5% against k = 1; otherwise it is 2. Instance g serves lanes kg to kg+k−1, and pass p serves lane kg+p. The schema gives the fields; this section gives what the block does with them. DA rev 152 set SFU 12 as a starting target, to be sanity-checked: it holds, with one stage of slack.

| Cycle (pass p) | sfu | Port |
| --- | --- | --- |
| A+1 | each served lane’s active bit and the lead arrive; the inbound wake is registered into the clock gate | `ccv_rcu_sfu_ops`, lead |
| A+2 | the subop (the SFU row index), the source’s position and width (port 0) and each served lane’s 32-bit operand arrive | `ccv_rcu_sfu_ops`, payload |
| A+3 | capture at 0 NGD. Pass 0’s lane enters the pipeline; lanes for passes 1 to k−1 load hold registers, enabled once. A pass counter’s k:1 mux feeds the pipeline from them on the next k−1 cycles | — |
| A+3+p → A+4+p | S1: extract at the source’s position and width, zero-extended (O-67); classify special values | — |
| → A+5+p | S2: range reduction (ex2’s integer and fraction split, lg2’s exponent split, sin and cos’s quadrant) | — |
| → A+6+p | S3: table read, constant logic (AR 536) | — |
| → A+7+p, → A+8+p | S4, S5: the two interpolation products | — |
| → A+9+p | S6: sum and normalise | — |
| → A+10+p | S7: round, special values, the pass-through select; the valid flop drives `sfu_valid` | `ccv_sfu_rcu_res` valid at A+10+p |
| → A+11+p | S8: the result flop, `(* keep *)`. Nearly empty: the slack stage, for LI’s NGD findings | `sfu_result` at A+11+p; RCU’s SW writes; readable at A+12+p |

- **Latencies.** `CCV_LAT_SFU` (12) is pass 0’s; the warp’s last result is readable at `CCV_LAT_SFU_LAST` = `CCV_LAT_SFU` + k − 1, which OOE’s wake follows (OI-422) and RCU’s kill drain covers.
- **Result alignment (RA 258).** `sfu_result` is right-aligned at the destination’s width. RCU’s slice steers it to the destination’s position. The lane’s `result` stays steered, as before.
- **Inactive lanes (RA 257).** For an inactive lane, RCU sends old\_dst’s element, right-aligned, as the operand. The sfu returns it unchanged in that lane’s pass: S7’s 2:1 select, steered by the lane’s active bit, which the pipeline carries. No special-value logic acts on it, and nothing is raised. RCU writes every lane from `sfu_result` with no merge. TI’s bin `sfu_inactive_pass` and control `sfu-poison-inactive` cover it.
- **One op at a time (RA 249).** OOE issues an SFU-class op at most once in k cycles. The sfu asserts that no lead arrives within k−1 cycles of the last one; its control issues two back to back. The done is RCU’s: one per op, at the last pass.
- **No kill.** An op in flight completes. RCU’s drain outlasts it.
- **What it computes.** It calls ccv-sim’s `SfuMath` functions at the pin from S1’s operand. It never looks up the oracle’s answer. It is a pure function of the operand, so every instance and every rerun gives the same value (O-70). The RTL is checked against the O-70 bound, never for equality. The ops today are the lat-class-4 rows in `params/ops.json`; sqrt, ex2, lg2, sin and cos join with the opcode rows in section 7 of docs/lane-impl.md.
- **Clock gating.** Each stage is enabled by its own valid flop (CG-5). An idle stage’s inputs are held (operand isolation). The tables are constant logic and hold no flops.
- **Area.** Each instance holds its own five table sets: 8 instances, so 40 sets, at k = 4 (RA 239’s table). S3 is the NGD risk; LI reports its depth from the first synthesis.

**Checks (IN-82; the template is `docs/pca-impl.md`).** Each check gives its script and PASS line, the named controls and what each prints, its inputs, and its kind. LI names the scripts in `docs/lane-impl.md`, and IN wraps them.

| Check | Kind | Inputs | Control, which must fail |
| --- | --- | --- | --- |
| SFU bound: each SFU result is within O-70’s limits of ccv-sim’s correctly rounded value | model-side, in LI’s harness | every SFU op in the kernels; ccv-sim run with `-sfu-error-ulps 2` must pass | a result moved one ulp past the bound |
| Arrival (Q-53): each lane and SFU result lands at its fixed cycle | assertion in LI’s model and RTL benches | every kernel | one completion delayed a cycle |
| Narrow and multi-op coverage | bins in TI’s `docs/coverage.md`, COVER pins in check-kernel | a kernel per bin | a kernel that misses its bin |
| Clock gating | check-cg units in `test/lane/cg-units.json`, each under 300k cells | idle, medium and high scenarios | the standard CG controls |
| Lockstep and fixed latency | `ccv_common_chk_lockstep`, `ccv_common_chk_credit` with `FIXED_LAT` | every kernel | the existing controls |
| Logic depth: 25 NGD between flops; the ccv\_lane\_rcu\_res port within 12 NGD at RCU; per-port budgets in the lane’s ngd.json | check-ngd, per module | the lane RTL | the standard NGD controls |

**Contracts set before the block's session (AR, 2026-10-23).**

- **SFU accuracy (ISA v1.9 O-70, 62516e6; register IS-12).** rcp.f32, rsqrt.f32, sqrt.f32 and ex2 are within 2 ulps. lg2 is within 2^-22 absolute on \[1/2, 2\], and 2 ulps elsewhere. sin and cos are within 2^-21 absolute on \[-pi, pi\], and only range-bounded to \[-1, 1\] beyond. Special values are exact, an ulp is measured at the exact result down to 2^-149, and nothing flushes. Any value within the bound is architecturally permitted. The lane's SFU is still a pure function of its operands, so all 32 hard-reused lanes, and every rerun, give the same answer. So the RTL's check of an SFU result against ccv-sim's correctly rounded value is a bound check at O-70's limits, never equality. The stub returns the oracle's value and does not test this; the RTL's comparator must.
- **Mixed-width operands (ISA v1.9 O-67; register IS-20).** The operand swizzle in the lane's first stage delivers a narrower source zero-extended and a wider one truncated to its low bits, at the destination's width. It zeros the bytes past the source's width, which the issue channel gives, so a neighbouring register's section never reaches the lane. That is about one gate a swizzle input bit, inside the swizzle's synthesis check (AR-14).

**atom.add.f32's add is LANE's (ISA v1.9 O-76, dc39053; Daniel, 2026-10-23, DA's response IS-14 item 1; AR's rev 166).** The atomic runs as A1 (MIU reads the old value T under the line hold), A2 and A3 (MIU writes), as integer RMWs do. A2 is LANE's existing 32-bit fadd of T and rs, rounded and canonicalised exactly as a fadd (O-66). Its result goes to A3 as the new value, and T is rd. No FP unit is added anywhere, which was Daniel's condition, and none sits at the memory-side RMW site. A2 has the fixed lane latency of every lane op, so the A1 to A3 line hold is as long as an integer RMW's. Same-address lanes never meet in one A2: a pass holds at most one lane per address, so their serial, ascending order costs passes, not an adder chain.

## Questions for the session

- Undecided encoding: `CCV_L_W_OPCODE` = 9 (preliminary, churn high), one encoding across all three hops (Q-34). `params/ops.json` has 153 rows today and `CCV_OP_PRF_COPY` is 511, all ones. Narrowing at the RCU-to-LANE hop needs the lane’s own census of datapath functions, which FA and RI must agree to (TI-842).
- Undecided encoding: `CCV_L_OPERANDS_PER_LANE` = 3 (preliminary, churn high). It changes if a lane receives several instructions’ operands, or if the destination is read back for accumulate.
- The narrow sections are resolved by OI-28's sectioned lanes. A lane is four 8-bit sections: `section_en` says which sections an op holds, `sec_owner` names each section's op, and positions and widths ride on the lead section.
- `CCV_LAT_LANE` 7 and `CCV_LAT_SFU` 12 are starting targets (DA rev 152). Sizing E1 to E3 (RA 230, the variants table) shows that an FP32 FMA does not fit 7 in either variant. RA 230 asks OI to price `CCV_LAT_LANE` 8 (wakes 4/6/7/8, `CCV_LAT_SFU` unchanged; OA 685: parameter-only). Over 0.2% goes to Daniel.
- Grilling of AR, rounds 1-4 closed (RA 229-238; AR 541, 542, 544, 546). Taken into this tab:
  - Decode reads `ccv_op_attr`. The format code maps to internal opcodes; TI rows are owed for the missing attributes and opcodes (sqrt, ex2, lg2, sin, cos, the cvt variants).
  - atom.add.f32’s A2 reuses the fadd opcode (IS confirmed, RA 231).
  - Forwarding comes before the swizzle.
  - Stage split as in the structure table.
  - There are five SFU table sets, and SFU operands pass E1’s swizzle.
  - Packed ops share one latency class, and SFU is never packed with lane ops (RA 233).
  - A narrow op’s `sec_pred_out` is its lead bit, and the merge is enabled per op for its lead section only. The predicate merges at A+LAT−1, with no forward.
  - The lane computes once at E1 from captured operands, with ccv-sim’s functions, never oracle lookups (AR 544).
  - FP8 and FP4 are arithmetic per section (O-56), and so are dp4 and cvt .satfinite.
  - No byte outside dst is ever written. Undefined dst bytes are zero, and `sec_valid` covers dst only (RA 236; RCU’s LW mask is fixed in the RCU doc’s Lane and memory paths tab).
  - Datapath variant (ii), shared arrays (AR 546).
  - LI’s M0 (AR 546 (c)): (1) results plus invariants, with cycles against ccv-sim reported and a PF row over 1%; (2) the mixed-width kernel (RI’s) and the narrow-FP kernels (LI’s first deliverable), each green with its control; (3) the O-38 asserts; (4) `CCV_LAT_SFU` read the same way as `CCV_LAT_LANE`.
- Open, round 5 (RA 238):
  - Q1: the full 32×32 array for mul.hi.
  - Q2: dp2’s sum. Closed: exact under O-44, in the shared form, with dp2 in a dp2-only stage E2a at latency 8 (RA 284, AR 629, OA 790) (AR 551, AR 555, RA 247, RA 248, RA 250).
  - Q3: sharing the SFU between lanes.
  - Q4: the area target for Daniel.
  - Q5: the 96-bit back-end.
- Open elsewhere: OI’s pricing of LAT 8 (RA 230) and RI’s answer on RA 236.
- Open, the Booth array (RA, for Daniel; Booth encoding and the partitioned array, under Internals). The 16-bit column rule, hot bits and constants in killed cells, the kill on the digit fanout, −A for the dp top rows and the .uu approach are accepted (Daniel, in session).
  - B1: dp4.uu and dp8.uu. Approach accepted: invert each multiplier field’s top bit, and the integer pre-adder adds Σ 2^(w−1)·A(k) into the addend. Open: the pre-adder’s depth for dp8 (the field sum’s first 4:2 in A+2), measured in the E1 walk.
  - B2: column-aligned dot products by field reversal of A, in place of diagonal blocks.
  - B3: withdrawn. The 16-bit column rule replaces rev 62’s late entry of rows 13–16.
  - B4: the ISA’s names. The spec’s dp4.s8 is the ISA’s dp4.ss. dp4.su, dp4.us, dp4.uu and dp8.ss, .su, .us, .uu (v1.9 points 48–51 and 56–59) are added here. params/ops.json has no dot-product rows yet; they join the TI rows owed for ccv\_op\_attr.
  - B5: mad.hi’s signedness (one ISA point, 6). Signed, its addend and row 15’s hot bit share the port without an add; unsigned, it takes the integer pre-adder (about 16 NGD for three terms, inside E1).
- IS answered RA 222 (IS tab rev 229). The FP8 formats and saturation are O-53, O-56 and O-66, and sections follow O-40. The SFU bound is O-70’s table, as ccv-sim gives it by default and under -sfu-error-ulps. The lg2 range reduction is the lane’s, and sin and cos need none past pi.
- Each preliminary parameter or field this tab settles goes to TI as one row (TI-842): name, value, status (arch, or isa with its ISA quote), derive and require, doc, and for a field its channel, widths and agreeing consumers. Stale text of TI’s to fix in that batch: `ccv_rcu_lane_ops`’s doc says srd is imm\_kind 2 to 5, `CCV_LAT_SFU`’s doc says 16 at the defaults (the value is 15), and `params/blocks.json` says 16-, 8- and 4-bit sections.
