# RCU block report: ccv_rcu (RI, second pass)

Measured at commit 16195bf3a on 2026-12-20, the first gate with the slice's strap form (IN-137, IN-144, RI-125): one rcu_bank_slice unit for all 32 slices, K the strap ksec_cr00h. These are figures from existing runs: nothing was synthesised again for this report but S-mem. Each figure names its source, and every figure that isn't available is listed in section 5. `docs/rcu-exit.md` holds the exit table; this report gives the block's figures behind it. The first pass (5516e643, per-K slice units) is in this file's history.

## Sources

| Tag | Source | What it is |
|---|---|---|
| G | `verify-16195bf3a-20261220-0722.log` (`$CCV_LOGDIR`) | The scoped gate at 16195bf3a: SCOPED PASS, 16 of 40 sections, with check-cg and check-ngd included (every RCU unit measured) |
| S-mem | RI's run of `tools/check-cg.py --unit rcu_mem` at 16195bf3a | rcu_mem's per-gate DCGE; its unit line matches G's exactly |
| U | `test/rcu/cg-units.json`, `rtl/top/rpt-units.json` | Units and their parameters |
| R | `rtl/rcu/ccv_rcu.sv` | Instance counts |
| W | `rtl/cg-waivers.json` | RCU waiver entries |

## Instances

G's budget line reads "248013 flops in 13 unit(s)". The units below, at R's instance counts, sum to exactly 248,013. G's depth line reads "4 level(s) ... 95 of 95 instance(s)".

| Unit | Module | Parameters | Instances |
|---|---|---|---|
| ccv_rcu | ccv_rcu | – | 1 (the top's own flops) |
| rcu_clk | ccv_common_clk | NWAKE 38 | 1 |
| csr_hdr_rcu | ccv_common_csr_hdr | BLK_TYPE 3, INST 0 (TI's) | 1 |
| rcu_isd_s | rcu_isd | LS 1 | 4 (slots S0 to S3) |
| rcu_isd | rcu_isd | LS 0 | 5 (P0 to P3, and R) |
| rcu_bank_slice | rcu_bank_slice | ROWS 192; K the strap ksec_cr00h, one unit for K 0 to 3 | 32 (NK 4 × NJ 8) |
| rcu_pred, rcu_r, rcu_lanes (COPIES 32), rcu_mem (COPIES 32), rcu_mig, rcu_kill | – | – | 1 each |
| rcu_xbar | – | – | inside rcu_r; no flops |
| cr_dst_rcu_mig_rel, cr_dst_rcu_mig_pca | ccv_common_cr_dst | TI's, at rcu_mig's parameters | inside rcu_mig (their 8 flops are in its count) |
| repeater, RPT_MIU_RCU_DATA | ccv_common_rpt | W 1115, SLOTS 4, STAGES 0 | 1 |

The strap form measures every slice at the one unit, whose K-dependent owner decode is kept for all four values. It counts 6,562 flops for each slice, the k3 unit's figure. The per-K units of the first pass counted 6,553 to 6,562 a slice: 8 × 26,230 = 209,840 for the 32 slices. The strap form's 209,984 is 144 flops more. It is an upper bound: a tied strap lets synthesis prune those flops in each instance.

## 1. Cells, flops and the clock-gating rules

Every figure comes from G's check-cg lines. Ungated means flops minus flops in gates. The allowance and the auto-waived flops come from G's module budget lines. Cells are G's: the unit's flattened generic netlist, as the unit-size rule counts it (at most 300,000, warned past 240,000; Daniel, 2026-12-16).

| Unit | Inst | Cells | Flops | In gates | Ungated | Gates (groups < 8) | Worst enable (NGD) | Allowance | Auto-waived (findings) |
|---|---|---|---|---|---|---|---|---|---|
| ccv_rcu | 1 | 85 | 36 | 34 | 2 | 1 (0) | 0.0 | 7.0 | 2 (2) |
| rcu_clk | 1 | 246 | 21 | 14 | 7 | 1 (0) | 4.8 | 7.0 | 7 (5) |
| csr_hdr_rcu | 1 | 159 | 115 | 111 | 4 | 2 (1) | 0.0 | 7.0 | 4 (5) |
| rcu_isd_s | 4 | 808 | 68 | 68 | 0 | 1 (0) | 0.0 | not printed | no line |
| rcu_isd | 5 | 768 | 28 | 28 | 0 | 1 (0) | 0.0 | not printed | no line |
| rcu_bank_slice | 32 | 208,781 | 6,562 | 6,519 | 43 | 199 (0) | 8.0 | 131.2 | 42 (19) |
| rcu_pred | 1 | 216,009 | 3,387 | 3,337 | 50 | 92 (0) | 5.9 | 67.7 | 50 (11) |
| rcu_r (with xbar) | 1 | 100,931 | 2,686 | 2,681 | 5 | 7 (0) | 5.0 | 53.7 | 5 (4) |
| rcu_lanes | 1 | 22,321 | 6,811 | 6,738 | 73 | 118 (5) | 7.2 | 136.2 | 97 (17) |
| rcu_mem | 1 | 64,643 | 12,576 | 12,558 | 18 | 20 (4) | 2.9 | 251.5 | 76 (9) |
| rcu_mig | 1 | 21,216 | 7,458 | 7,337 | 121 | 19 (14) | 7.2 | 149.2 | 121 (62) |
| rcu_kill | 1 | 139 | 53 | 0 | 53 | 0 (3) | 0.0 | 7.0 | 6 (6) |
| repeater | 1 | 4,474 | 4,474 | 4,256 | 218 | 4 (0) | 0.0 | 89.5 | 0 (1); its 218 control flops go to the block |

The two largest units are under the unit-size rule's 240,000 warning: rcu_pred at 216,009 and the slice at 208,781.

Block totals:

| Figure | Value | Source |
|---|---|---|
| Flops | **248,013** | G |
| Flops in gates | 246,086 (99.22%) | summed from G |
| Ungated flops | 1,927 | summed from G |
| Cells, every unit at its instance count | 7,118,287 | summed from G |
| Of them, the 32 slices | 6,680,992 (93.9%) | G |

rcu_kill has no clock gate by design; its waivers are in W.

Changes since the first pass:
- rcu_pred grew by 260 flops and 4 gates. Part of that is the value-aware predicate-copy merge mask (5dd2dff38), which took over from rcu_lanes' pcm_n gate.
- rcu_lanes lost 77 flops and gained 12 gates.
- rcu_mig grew by 75 flops.
- rcu_mem grew by 18 flops.
- csr_hdr_rcu is new.

## 2. DCGE

G prints only the lowest DCGE for each unit and scenario. A dash means no gate was enabled.

| Unit | Idle | Medium | High |
|---|---|---|---|
| ccv_rcu | - | 100 | 100 |
| rcu_clk | 100 | 100 | 100 |
| csr_hdr_rcu | - | 80 | 84 |
| rcu_isd_s | - | 100 | 100 |
| rcu_isd | - | 98 | 99 |
| rcu_bank_slice | 98 | 90 | 98 |
| rcu_pred | - | 94 | 95 |
| rcu_r | - | 99 | 99 |
| rcu_lanes | - | 88 | 88 |
| rcu_mem | - | **74** | **75** |
| rcu_mig | - | 91 | 91 |
| rcu_kill | - | - | - |
| repeater | - | 100 | 100 |

rcu_lanes' lowest gate is now 88%. The first pass's 55/69 was its waived CG-3 gate, pcm_n_cr04h. 5dd2dff38 removed that gate and its waiver, so no RCU gate stands on a CG-3 waiver.

rcu_mem's 74% is a CG-3 finding, auto-waived within its module's 2% (S-mem).
- **The gate.** It is out slot 3's address group, g_a1[3]: 29 flops of position, width, use, fence, pstore, tag and source.
- **The four slots.** S-mem measures the four out slots at 97, 80, 77 and 74% in medium, and 98, 79, 78 and 75% in high.
- **What changed.** Before RA-268 (4d9a15573, first gated at 0bf3358fc), a memop's address went out on its own issue slot. G's rcu_mem medium figure was 95% up to then and 73% from it.
- **Why the enable is wide.** The address now leaves on its data's lowest pipe, so out slot s can take a memop from any issue slot at or below it. Its enable is therefore `|v_cr02h[s:0]`.
- **Where the waste is.** When none of those slots routes to s, the group reloads zeros over zeros. Every reader of the group is qualified by mv_cr03h, so the reload does no work, but it is a clocked cycle that changes nothing.
- **The exact enable.** It is the routing select, sel_cr02h. That select decodes the class and position ports from rcu_isd and the lanes, which CG-5 forbids in an enable.
- **The CG-5-clean alternative.** rcu_mem would keep its own flopped copy of the lead's class and position: about 100 more flops, to save 29 flops' clock on about a quarter of their cycles. That costs more power than it saves.
- **Decision.** It stays on the module's 2%: 76 of 251.5.

For the block, each unit's lowest DCGE is weighted by its gated flops × instances. That makes it a lower bound:

| Scenario | Weighted lowest DCGE | Gated flops covered |
|---|---|---|
| Idle | ≥ 98.0% | 208,622 (only rcu_clk and the slices enable a gate in idle) |
| Medium | ≥ 89.5% | 246,086 |
| High | ≥ 96.3% | 246,086 |

The medium bound is below the first pass's 90.0%. rcu_mem's 12,558 gated flops are weighted at its worst gate's 74%. Every rcu_mem gate of 1,000 flops or more is at 100% (S-mem), so the true figure is higher.

## 3. The 2% budget

G reads: "4960.3 allowed, 2755 auto-waived in its modules (218 of them repeater control; 825 of them waived as lead, credit or block flops)".

| Part | Flops |
|---|---|
| The modules' auto-waived flops × instances (G): ccv_rcu 2, rcu_clk 7, csr_hdr_rcu 4, the slices 32 × 42 = 1,344, rcu_pred 50, rcu_r 5, rcu_kill 6, rcu_mig 121, rcu_lanes 97, rcu_mem 76 | 1,712 |
| Repeater control | 218 |
| Lead, credit or block waivers (G gives the total only) | 825 |
| **Total** | **2,755, which is 55.5% of 4,960.3** |

Every unit stays within its own allowance.

The slices' share rose from 1,328 to 1,344 flops. The strap form charges every slice the k3 unit's findings.

The RCU waivers in W are seven, none for CG-3:
- Lead (CG-5, Daniel's ruling, RA rev 87):
  - rcu_pred: m_am_cr02h, MIU's kept lead;
  - rcu_pred: hi_cr02h, each slot's guard lead;
  - rcu_r: imm_cr02h;
  - rcu_isd: cls_cr02h, the class word and its lead copies.
- Credit: rcu_kill CG-4, credit_o, 41 flops.
- Owner (RI-55, signed by Daniel):
  - rcu_kill CG-4, kd_cr02h, 4 flops;
  - rcu_kill CG-4, kaep_q_cr03h, 2 flops.

## 4. Logic depth (G)

Each cell gives the depth with the fanout term, then without it in brackets.

| Unit | Inst | Flop to flop | Input to flop | Flop to output | Input to output | Widest net |
|---|---|---|---|---|---|---|
| ccv_rcu | 1 | 0.0 | 0.0 | 0.0 | 0.0 | – |
| rcu_clk | 1 | 9.8 (8.8) | 8.8 (8.8) | 5.2 (4.2) | 3.0 | 8 |
| rcu_isd_s | 4 | 0.0 | 12.7 (9.3) | 0.0 | 0.0 | 31 |
| rcu_isd | 5 | 0.0 | 12.1 (9.1) | 0.0 | 0.0 | 31 |
| rcu_bank_slice | 32 | 16.4 (11.3) | 14.7 (12.0) | 11.0 (8.3) | 0.0 | 806 |
| rcu_pred | 1 | 21.7 (15.6) | 15.0 (12.9) | 8.3 (6.2) | 0.0 | 196 |
| rcu_r | 1 | **24.8 (17.3)** | 20.0 (17.3) | 8.9 (6.0) | 0.0 | 1,025 |
| rcu_xbar (an inner helper) | – | – | – | – | 6.8 | – |
| rcu_lanes | 1 | 14.7 (12.0) | 14.0 (12.0) | 10.3 (7.5) | 0.0 | 264 |
| rcu_mem | 1 | 13.2 (7.3) | 12.7 (9.8) | 2.8 (2.8) | 0.0 | 763 |
| rcu_mig | 1 | 21.2 (16.4) | 18.5 (16.4) | 10.8 (7.3) | 0.0 | 1,155 |
| rcu_kill | 1 | 7.0 (6.2) | 7.0 (6.3) | 0.0 | 0.0 | 46 |
| repeater | 1 | 2.4 (1.7) | 1.7 (1.7) | 0.0 | 0.0 | 13 |

For the block, G reports:
- 4 levels, each timed alone for convergence;
- 95 of 95 instances;
- the boundary held by its parts.

There is no RCU entry in the fanout ratchet.

Changes since the first pass:
- rcu_r's flop to flop rose from 23.9 to 24.8. It is the block's worst, 0.2 NGD under the 25 limit.
- The slice's fell from 19.0 to 16.4. The first pass took the worst of its four K units.
- rcu_mem's rose from 11.0 to 13.2.

## Cross-check against docs/rcu-exit.md

The exit table was measured at 7e10e72f, before this pass. It records:
- 247,473 flops, 4,949.5 allowed and 2,704 taken;
- the worst flop-to-flop depths 23.9, 21.7, 21.4, 19.0, 14.1 and 11.0;
- 2 levels and 49 of 49 instances.

At 16195bf3a, G gives:
- 248,013 flops, 4,960.3 allowed and 2,755 taken (825 lead, credit or block flops and 218 repeater control flops, as before);
- the worst flop-to-flop depths 24.8, 21.7, 21.2, 16.4, 14.7 and 13.2;
- 4 levels and 95 of 95 instances.

The slice's AND-OR is unchanged at 11.0 (8.3 without the fanout term).

## 5. Not available

| Figure | Where it would come from |
|---|---|
| ABC gate counts (the first pass's S-ngd) | S-ngd run again at the commit; G counts generic cells only |
| The endpoint-depth histogram (the first pass's S-ngd, at 5516e643) | S-ngd run again at the commit |
| Cells for each slice with its strap tied | A per-K synthesis, which the strap form replaced (an upper bound is in Instances) |
| Per-gate DCGE, and so a true weighted DCGE, for every unit but rcu_mem | `check-cg --unit`, or the gate's cg section log (cleared once it passes) |
| The 825 lead, credit and block flops by module | The block budget items in the cg section log |
| rcu_isd's and rcu_isd_s's budget lines (G prints none) | The cg section log, or `check-cg --unit` |
| Depths across unit boundaries | No flow: the block is a sum of parts, with no whole-block synthesis (Daniel, 2026-11-06) |
| Time and memory for the light units | `unit-times/`, which only a clean gate writes |
