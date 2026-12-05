<!-- design-snapshot url=https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB tab=R_unit_and_crossbar rev=35 exported=2026-12-05 status=living -->
> **Snapshot: do not edit.** Exported from *CCV RCU Architecture*, tab *R unit and crossbar*, at revision 35 on 2026-12-05 ([live doc](https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# R unit and crossbar

The R unit, `rcu_r`, executes one op a cycle from issue slot 8 in three stages: predicates and the branch outcome in A, every compute in A+1, the write in A+2. Its two compute sources, R0 and R1, are read a cycle early, in A, into flops; R2, the merge source, is read in A+1 (Early R source read, below; RA-39, taken: OA rev 336). Collectives use the same stages, so a collective is readable at A+3, inside its contracted `CCV_LAT_COLLECTIVE` = 5, and the R pipeline needs one GPR write port, not two.

**The A+2 rule (RA-29 (a), agreed by AR, TI and OA).** Every R-pipe class writes the GPR and predicate files at exactly A+2: RCU-only ops, call's link and every collective mode. That is what lets R share one GPR write port (RW).

- A future mode that needs a second crossbar cycle breaks the rule. It needs a fifth port or an R hold, and comes back as a row.
- The stub asserts the rule. In `rcu_r` it holds by construction, with no assert: every `rres_a1`/`rpres_a1` load is followed by its write in the next cycle. `rcu_r` asserts `xbar_sel_onehot`, `r_kind_named` and `pred_write_has_we` (RA rev 140, phase 5).
- Collectives and RCU-only ops are one issue class at R: one op a cycle on slot 8, both counted in the idle-R run. Collectives keep their own latency class and done slot 6.

## Early R source read (RA-39, taken 2026-11-04: OA rev 336, option (2))

**Why.** The bank read measures 8.3 NGD from the select flops at 192 rows, 11.0 with the fanout term (Register file tab), against the 7 the Partition tab budgeted. check-ngd enforces the fanout term since 2026-11-04 (RA-33, TI rev 299). With read, alignment and compute all in A+1, `ret` comes to about 27 and the register-index shfl about 26 with the fanout term, both over 25.

**What.** R0 and R1 are read in A instead of A+1, from rcu\_r's `(* keep *)` capture of R's lead\_phys\_src, `rrow_cr02h`, which holds the rows in A and fans out to all 32 bank slices (the R payload's phys\_src and imm are zero; RA rev 140, phase 5). Each bank slice flops its own raw read of both into `rsrc`, at A's edge. Alignment and every compute are in A+1 in `rcu_r`, from flops. The write stays at A+2, so the A+2 rule, `CCV_LAT_RCU` = 3, the collective timing and both done slots are unchanged. The read lands in the slice, not in `r`, because a select on a port read out through the slice would be input to output through `rcu_bank_slice`, which the depth rules forbid.

| Cycle | R0, R1 | R2 |
| --- | --- | --- |
| A | rows from `rrow_cr02h`, fanned out to the 32 slices, decoded in each slice, read, MIU write-through, into the slice's `rsrc` (raw, unaligned) | rows from the payload, predecoded (as before) |
| A+1 | `r` aligns `rsrc` to the source's pos and width and computes | read, aligned, into `old` (as before) |
| A+2 | write (as before) | merge in the write (as before) |

**Why it is safe (OA checked it class by class, rev 328).** Every class's contracted latency is issue to readable: a write at W is readable from W+1 = A + LAT, and no bypass reaches an R-slot consumer (V-48), so R0 and R1 read the PRF in A\_c, a cycle earlier than the rest of the RCU reads. Lane, SFU, R and collective producers, the copies and completion-driven wakes all land before A\_c. **The one exception is an L1-hit load:** `CCV_LAT_L1_WAKE` puts the consumer's A in the very cycle T that MIU's payload lands, and MW writes in T. R0 and R1 therefore take an **MIU write-through** in A. OOE is unchanged and nothing waits.

**What it needs.**

- From OOE: since RA-43 the R slot's phys\_src and phys\_src2 come as lead\_phys\_src and lead\_phys\_src2 at A−1, and R's imm\[31:0\] as lead\_rpsrc, all moved from the payload, whose phys\_src and imm are zero. `rcu_r` captures lead\_phys\_src in a `(* keep *)` flop, `rrow_cr02h`, which holds it in A and fans out to the 32 slices (its output required at 0.0, arriving at the slice at 1.4); movi, the call link and every other imm use read the lead\_rpsrc capture (RA rev 108/109 and 114; OA-387, OA-390, TI 382; RA rev 140, phase 5). The lead fields `lead_r_src0/1` of the first form stay withdrawn (OI-115: muxed in select they put `ooe_sched` at 38.8 NGD against its 30.5).
- In each `rcu_bank_slice`: `rsrc`, R0 and R1 raw for its byte section of its 4 lanes, 2 × 4 × 8 = 64 flops (2,048 across the 32 slices, as before), enabled by the slice's R valid lead flop, rv\_cr02h (CG-5). `lead_src_used` is not used: a source the op does not read is read anyway, a small DCGE cost. R0 and R1 have no select flops (the RI-9 binary selects go: 16 ungated flops a slice, 512 in all).
- Migration is unchanged: it uses R2 and RW only.
- **The MIU write-through (RA-39, RA rev 70).** The slice compares the row from rrow\_cr02h with its own MW select flops (row, lane mask, section, valid; Register file tab, lead-loaded ports) and, on a match, substitutes per lane and section the MW write data already on its D inputs for the bank's read. That is the row as it will stand after T, so every source width and pos on it is right, and forwarding every MW write that lands in A is a correct superset of the L1-hit case. No compare of pos and no lead copies in `r`: the 180 MIU lead flops, 8 match flops and the \~10,000-cell post-alignment forward of the earlier form are gone.

Under SECDED's late cancel (OA 424, RA 153) that hit data is speculative until its completion L1\_ECC later: on a non-zero syndrome OOE gets no completion, cancels and replays the consumers that read it, and the corrected beat rewrites the row; RCU forwards and writes as before, with no state.

**Rejected: compute in A+2 and write in A+3.** It moves every R write a cycle later. Either `CCV_LAT_RCU` grows from 3 to 4, which slows every predicate and movi chain, or only collectives move, and their writes collide with the next cycle's RCU-only writes on RW. `ret`'s done payload would also move to A+3, colliding on slot 5 with a branch issued a cycle after it unless R holds for a cycle, which OOE's select would have to know.

## Per-stage registers

| Register | Loaded at | Contents | Enable |
| --- | --- | --- | --- |
| `r_a` | A's edge | r\_kind, rob\_tag, done\_row, issue\_mask, `active`, `imm` (from the lead\_rpsrc capture), dst row (binary `rw_row`, with `rw_v` and `rw_sec`), dst pos and width, src pos and width (R0, R1), old-destination pos, `phys_pred_dst` and old-destination row (binary). rcu\_r loads the whole payload under valid alone; its imm and `rrow` capture (48 flops) is enabled by the input valid wire under a CG-5 lead waiver (RI-15). No `r_wgpr` or `r_wpred`: the kind says which file is written (RA rev 140, phase 5). | `iss_v_q[8]` |
| `rpsrc_a` | A's edge | RA and RB values, negates applied, MIU forward applied (32 bits each) | `iss_v_q[8]` |
| `rlow_a` | A's edge | one-hot of the lowest set bit of `active` (32 bits); a flop of rcu\_pred, which computes active, read by rcu\_r (as built, RI; RA rev 73) | `iss_v_q[8]` |
| `rres_a1` | A+1's edge | GPR result `new[32][32]` right-aligned, old destination `old[32][32]` right-aligned, lane merge mask, dst row (binary, predecoded in each slice), pos, width | `r_v_a` (flop of `iss_v_q[8]`). A restore never enters rcu\_r: rcu\_mig drives it onto RW in the slice (Register file tab) |
| `rpres_a1` | A+1's edge | predicate result (32), merge mask (32), pd and old-destination predecode | `r_v_a` |
| done slot 5 or 6 payload | A+1's edge | rob\_tag, done\_row; slot 5 adds branch\_taken, branch\_mask, aux | `r_v_a` |
| rsrc | A's edge | in each bank slice, not r: R0 and R1 raw for its section and 4 lanes, MIU write-through applied, 64 flops (2,048 in all); r aligns them in A+1 (RA-39) | the slice's R valid lead flop, `rv_cr02h` |

In A+2 the RW port writes `steer(merge(new, old, mask), pos)` into the sections `secmask(width, pos)`, with `merge` per lane = mask ? new : old and `steer` the left shift by 8·pos. Merging in A+2 rather than A+1 keeps the merge off the crossbar path, at the cost of 1,024 flops for `old`.

As built (RA rev 140, phase 5): `old` loads only under merge, and old = 0 when merge\_en = 0.

## Ops

`v(R0)` is R0's read, aligned to its source's pos and width and zero-extended; `old` is R2's read aligned to the old destination's pos and width; `em` = elemmask(dst width). An op's merge mask is `active` unless the row says otherwise.

| Op | A | A+1 compute | Writes (A+2) | Done |
| --- | --- | --- | --- | --- |
| `bra`, `bra.short` | `active` = issue\_mask (unguarded); `lead_br_taken_a` = OR(active), `lead_br_mask_a` = active | none | none | slot 5: valid A+1 with lead; payload A+2 with branch\_taken = OR(active), branch\_mask = active, aux = 0 |
| `bra.pred` | `active` = issue\_mask & guard | none | none | as `bra` |
| `call`, `call.short` | as `bra`; R2 predecode for rd's old destination | new = link & em, link = `imm`: DEC marks the call with `imm_kind` 6 and OOE puts pc\[31:0\] + length there (RA-18, settled by AR and OA) | GPR rd | as `bra` |
| `ret` | `active`; `rlow_a` | `aux` = OR over l of (`rlow_a`\[l\] & v(R0)\[l\]); `same`\[l\] = `active`\[l\] & (v(R0)\[l\] == aux) | none | slot 5: valid A+1, lead fields 0 (don't-care); payload branch\_taken = OR(active) (taken whenever any lane is active, since the lowest active lane matches itself), branch\_mask = `same`, aux |
| `pand`, `por`, `pxor` | RA, RB into `rpsrc_a` | p = RA op RB | predicate pd, merge mask = issue\_mask | slot 5, payload A+2, branch fields 0 |
| `pmov pd, #mask` | none | p = `imm` | predicate pd, merge mask = issue\_mask (RA-19 settled: the ISA's invariant 10; ccv-sim merges since CP-75; the stub still writes all 32 lanes until TI aligns it) | slot 5 |
| `pmov pd, ps` (register form; ISA Format K opcode 63, skeleton op 146) | ps0 into rpsrc\_a from lead\_rpsrc; OOE sends ps1 = ps0 and neg1 = neg0 (OOE's model refuses otherwise, TI 388) | its own kind, `RK_PMOV`: p = rpa, ps0 with neg0 applied; ps1 is ignored (as built; RA rev 140, phase 5) | predicate pd, merge mask = issue\_mask (Format K is unguarded) (RA rev 119, OA-396; RA-16 closed, RA rev 121) | slot 5, payload A+2, branch fields 0 |
| `movi`, `movi48` | `active` = issue\_mask | new = `imm` & em, every lane | GPR rd | slot 5 |
| `shfl.idx` (immediate index) | `active` = issue\_mask & guard | new\[l\] = v(R0)\[`imm`\[4:0\]\] & em | GPR rd | slot 6: valid A+1, payload A+2 |
| `shfl.idx` (register index) | as above | idx\[l\] = v(R1)\[l\]\[4:0\]; new\[l\] = xbar(v(R0), idx)\[l\] & em | GPR rd | slot 6 |
| `shfl.up`, `.down`, `.bfly` | as above | idx\[l\] = l − c, l + c, l XOR c with c = `imm`\[4:0\] for the immediate forms and c\[l\] = v(R1)\[l\]\[4:0\] per lane for SHFL\_UP\_R, SHFL\_DOWN\_R and SHFL\_BFLY\_R (IREG class; RA rev 137, RI-39); out of 0..31 → idx\[l\] = l; no segment or clamp (\[26:24\] reserved) (O-85). The RTL forms `sel` directly and builds no idx. | GPR rd | slot 6 |
| `vote.any` | RA (ps) | r = OR over active lanes of ps; p = {32{r}} | predicate pd, merge mask = active | slot 6 |
| `vote.all` | RA (ps) | r = AND over active lanes of ps (1 when none active) | predicate pd, merge mask = active | slot 6 |
| `ballot` | RA (ps) | new\[l\] = ps & active (32 bits, truncated to rd's width by em); written on active lanes only | GPR rd | slot 6 |
| `unballot` | R0 (rs) | diagonal (O-85): p\[l\] = bit l of lane l's own aligned rs, a fixed wire per lane; 0 for l at or past rs's element width | predicate pd, merge mask = active | slot 6 |

The collective semantics are O-85: RA-20, adopted by Daniel. Normative text: ISA §3 Format G, "What the collectives compute", compiler a70f392.

- The participating lanes are `active` = issue mask AND guard, for every collective (Format K's unguarded vote and ballot have guard = true). Only participating lanes are written.
- A source lane is read whether or not it participates.
- The register-index form's index register is a renamed source read on R1. Its architectural number sits in \[22:19\], with \[23\] zero, which is DEC's concern.
- vote's and ballot's ps rides in `imm` in pand/por's first-source format (RA-29 (e)).

Unguarded barriers do not reach the RCU as barriers (TI-40, TI-42; RA-25 closed by TI and OA). Under release, an unguarded arrive reaches it only as a fence memop, and a guarded arrive as a C\_FENCE followed by the guarded arrive (MA-68 (A), AR 505, OA 617, RA 207, RA 209); see Done, kill and reset.

## Crossbar

`rcu_xbar` is a combinational inner helper of `rcu_r` (timed as its parent's logic, and held alone to 16 NGD until instantiated). It decodes nothing (RA rev 137, RI-39, 7e29cef5). Inputs: `src[32][32]` (v(R0)) and `sel[LANES*LANES]`, one-hot per output lane. Output: `out[l] = OR over s of (sel[l*LANES+s] & src[s])`, a 32:1 AND-OR of 32-bit words per lane (6 NGD), 32 × 32 × 32 AND-OR cells. `rcu_r` forms `sel` at cr03h from one-hot compares for every form at once (index `ixr`, up `iru`, down `ird`, butterfly `irb`, immediate `iim`), each qualified by its class flop taken under `ix_en_cr02h`. R measures 23.9 NGD flop to flop; the per-lane adder form (32.3) is withdrawn. Exactly one `sel` bit per output lane while any shuffle form is set, and none on any lane while no form is set: rcu\_r asserts it (xbar\_sel\_onehot), with a two-hot control in r\_tb (RA rev 140, phase 5). `ret` uses the one-hot `rlow_a` into the same kind of AND-OR, separately. `unballot` needs no crossbar: lane l takes bit l of its own rs.

## Depth (estimates, with the fanout term, for the implementation to measure)

| Stage | Path | Estimate (NGD) |
| --- | --- | --- |
| A | `rrow_cr02h` out of rcu\_r at 0.0, arrival at the slice 1.4, binary decode in the slice 2, R0 or R1 read 11.0 (measured, with fanout), MIU write-through mux 2, into the slice's `rsrc` | the slice's worst flop-to-flop path measured 19.0 (was 18.4), within 25 |
| A | the write-through match: row compare against the MW select flops 3, AND lane mask, section and valid 1, fanout to the 64 bits about 3, after the port's 4.5 | about 11.5, in parallel |
| A+1 | R2 read 11.0, align 2, into `old` | 13 |
| A+1 | register-index and register-amount shfl from `rsrc`: align 2, select fanout 1, one-hot compare into sel 3 (in `rcu_r` at cr03h), crossbar 6, em 1, fanout of the one-hots about 3; R measured 23.9 flop to flop (RI-39) | 16 |
| A+1 | `ret` from `rsrc`: align 3, pick 5 (`aux`), broadcast about 2, compare 5, AND 1, into `branch_mask` | 16 |
| A+1 | `unballot` from `rsrc`: align 3, bit select 0 (a wire), into `rpres_a1` | 4 |
| A+1 | `vote`: OR or AND over 32 from `rpsrc_a`, into `rpres_a1` | 6 |

rcu\_r's worst path measures 23.9, a margin of 1.1 (RI-39); the earlier "5 NGD or more of margin" is withdrawn. Port budgets (RA rev 140, phase 5, adopting RI's pending entries as written): `rrow_cr02h` out of rcu\_r at 0.0 (`rr_row_cr02h`), arriving at `rcu_bank_slice` at 1.4; `lrp_cr01h`/`lps_cr01h` arrival 1.4; `rcu_bank_slice` `rd_cr03h` (R2's bank out) 11.0 and `rs_cr04h` (`rsrc` out, from flops) 0.0; `rcu_r` `rw_v`/`rw_row`/`rw_sec` 11.0; `r` in 14. If OA cannot confirm RA-39's hazard condition for some class, the fallback is a late wake of R consumers by one cycle for that class, a bypass-table cell on OOE's side, not a change here.
