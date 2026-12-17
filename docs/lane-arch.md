# LANE architecture: handoff to the RCU architect (RA), now LANE's too

Written by AR on 2026-12-17. That day Daniel gave the LANE block's
architecture to RA: RCU is mostly done, and the two blocks are tightly
coupled (DA tab, the row of 2026-12-17). RA keeps the RCU; LANE is a second
block for the same architect, as WA holds the RAU and PCA and MA the MIU
and DCU. Its implementation gets its own owner, `LI`, reserved and not
created until RA's LANE spec is at model depth.

There is no separate architecture doc. The architecture is the LANE tab of
*Per-block architecture specs* (https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35,
rev 24, body ea1f36a7-0725), which AR has held. Its contracts are written;
its internals are not ("Internals is not drafted beyond the contracts
below"). This file says what passes to RA, where the truth is, what is
decided and what is open. It does not repeat the tab.

**AR expects RA's first output on LANE to be questions, not a plan.**
Section 6 says where each goes.

## 1. What RA takes, and the other owners

For LANE, RA owns:

- the block architecture of `ccv_lane`, 32 instances: a 32-bit lane of
  four 8-bit sections (`CCV_SECTIONS` 4), up to four ops a message each in
  its own sections (OI-28), the integer and FP datapaths, the SFU and the
  conversions, the lane-local bypass and the atomics' A2 (O-76);
- the LANE tab, which passes from AR to RA (section 8);
- the microarchitecture and internal budgets, per-port NGD budgets and the
  SFU's tables included;
- LANE's side of its two channels, `ccv_rcu_lane_ops` and
  `ccv_lane_rcu_res`, and of the CSR port and the wake.

Holding both ends of RCU to LANE is the point: the lane's capture, pipe
depth and result timing set RCU's `rcu_lanes`, bypass tracker and LW/SW
write-back, and the zero-cycle `lane_rcu_res` end at RCU (RA rev 95,
DA 114/115) holds only while RCU and every lane abut and RCU meets 12 NGD
on that port.

The other owners stay as they are: **AR** (partitioning and floorplan,
Q-42; cross-block contracts; the perf register; the specs of blocks without
an architect: SPM, CRU, MLC, EXB); **TI** (schema, params, `params/ops.json`,
the stubs, LANE's included); **IN** (the gate, a LANE gate section);
**OA/OI** (issue, the bypass groups and penalties, the latency classes);
**RI** (RCU's model and RTL); **IS/CP** (the ISA's op semantics and SFU
accuracy, ccv-sim); **DA** decides, with his S1 bar in the DA tab, revs
114-115.

**LI, LANE implementation**, is reserved. RA writes docs/lane-impl.md,
LI's tab and roster entry when the LANE spec is at model depth, as RA's
`docs/rcu-impl.md` did for RI. When LI starts is Daniel's, on RA's advice.

## 2. Sources of truth, in order of authority

1. `schema/interfaces.json`: `ccv_rcu_lane_ops` (344 bits, 348 wires a
   lane, 11,136 in all; 276 of the bits preliminary) and `ccv_lane_rcu_res`
   (73 bits: `result` 32, `sec_valid` 4, `sec_pred_out` 4, `sfu_valid` 1,
   `sfu_result` 32). Lockstep and fixed latency, no stall, no tag.
2. `params/ccv_params.json`: `CCV_LAT_LANE_BASE` 7 and `CCV_LAT_SFU_BASE`
   12 are placeholders "until LANE's session confirms" them;
   `CCV_LAT_LANE_BYP` 4; the bypass penalties (`_SAME` 0, `_INT_FP` 2,
   `_SFU` 3); the footprints (SFU 4, OA-15); `CCV_L_W_OPCODE` 9 and
   `CCV_L_OPERANDS_PER_LANE` 3 (both preliminary, high churn);
   `CCV_L_PRF_LANE_READ_BITS` 4096; `CCV_PRF_GPR_WRITE_PORTS` 4.
   `params/links.json` hard-reuses one lane wrapper 32 times; LANE needs
   its own end entry when its RTL top lands.
3. The LANE tab, rev 24; the RCU tab for the other end.
4. `params/ops.json`: what executes in a lane (60 integer rows, 7 FP, 3
   SFU, the atomics' A2, the copy op) and what stays in RCU (collectives,
   predicate logic, movi, branches).
5. The register and `docs/perf-register.md`: PF-26 and PF-69 (one
   full-width lane op a cycle: Daniel, 2026-10-08, reaffirmed 2026-12-16),
   PF-12, PF-30, PF-32, PF-34, PF-37, PF-48, PF-50 (all deferred).
6. `docs/open-items.md`: Q-42 (abutment, 16 lanes a long side), Q-53 (the
   arrival-cycle checker per fixed-latency channel, owed with the block),
   Q-57 (only A-71, a lane's unaligned word, the ISA track's).
7. The stub, `class Lane` in `sim/skel/kernel.cpp` (about lines 3466-3932).
   It checks operands against the oracle and returns the oracle's result,
   checks the bypass history against `operand_byp`, merges and predicates,
   and runs the atomics' A2. **It is not the spec**: it fails on anything
   but a full-width op in section 0, checks no SFU accuracy bound and has
   no real pipeline (a 2-cycle placeholder that still lands at A+7). It has
   no `CCV_LANE_IMPL` switch and no `blocks.list` entry. TI owns it.

## 3. What is decided

- Timing: valid and leads at A+1, payload at A+2; the lane captures at A+3
  at 0 NGD (no-flop end enabled by `section_en`), executes A+3 to A+5,
  result valid at A+5, readable at A+7 = `CCV_LAT_LANE`; SFU readable at
  A+12. A masked lane never clocks its capture or datapath (Q-40 leads).
- The lane-local bypass: ages 4-5 forwarded, the PRF from age 6; the age
  field 2 bits. The 5-deep {valid, row, pos} history and the 8-entry
  compare of 10-bit equalities are RCU's tracker (stage I); the lane holds
  only its two forwardable result ages and muxes on `operand_byp` (AR 540,
  correcting this file's first text).
- LANE is not a kill recipient: RCU's drain covers lane ops (RA-14,
  RA-23). One inbound wake, `CCV_WAKE_LAT` 4 ahead of valid. A credited CSR
  port from CRU (Q-47).
- SFU accuracy (O-70, IS-12): rcp, rsqrt, sqrt, ex2 within 2 ulp; lg2
  within 2^-22 absolute on [1/2, 2]; sin and cos within 2^-21 absolute on
  [-pi, pi]; no flush; deterministic; checked against ccv-sim as a bound,
  never equality. Mixed widths (O-67, IS-20). The fadd is the only FP adder
  in the core (O-76).

## 4. What is open

1. **Internals to model depth**: the section datapaths, the FP unit and
   its FP8 path (IS-7), the SFU and its tables (AR owed their size within
   the array limits), the conversions, NGD per stage, area.
2. **Confirm or move the two latencies**, `CCV_LAT_LANE_BASE` 7 and
   `CCV_LAT_SFU_BASE` 12: both are assumptions every figure since S1 sits
   on. A move is a TI row and, past 0.2% S1, Daniel's.
3. **The operand channel's preliminary bits**: `CCV_L_W_OPCODE` 9 and its
   narrowing at RCU to LANE (Q-34: a strict projection only), and the
   three operands a lane.
4. **Narrow and multi-op sections**: the stub never runs them; the model
   must, with coverage.
5. **ECC**: none. The lane holds no register file or array: bypass history
   is flops, the PRF slice is RCU's, and the SFU tables are constant logic
   (AR 536, correcting this file's first text, which named a "LANE RF").
6. **The tab's loose ends**: it still says `lane_rcu_res` is 40 bits and
   the SFU field waits on TI (the schema has 73); SFU write A+12 in one
   place, A+11 in two (RCU's spec: SW at A+11, readable A+12); LW at A+7
   (RCU: A+6, readable A+7); srd as "two opcodes" against the schema's
   `imm_kind` 2-5 and `ops.json`'s four rows; a kill drain of 16 against
   `CCV_LAT_RCU_KILL_DRAIN` 15; `blocks.json` still says 16/8/4-bit
   sections.
7. `CCV_LAT_SFU_BYP` (OA's proposal, for Daniel) and PF-12's SFU bypass.

## 5. A plan skeleton

RA's to fill: questions first; reconcile the LANE tab with the schema and
the RCU tab (section 4, item 6); internals to model depth; the two
latencies confirmed; docs/lane-impl.md; Daniel starts LI on RA's advice;
M0 (the model is LANE in both hosts, the stub behind `CCV_LANE_IMPL=stub`,
which TI adds with `blocks.list`); M1 onward for RTL. No dates.

## 6. The questions AR expects, and where each goes

As rows in RA's tab with the answerer in Needs, notified.

- **To DA:** a latency move past the S1 bar; when LI starts.
- **To AR:** Q-42 abutment and the 16-a-side floorplan, the SFU tables and
  arrays against the array limits, anything moving a top-level parameter.
- **To OA/OI:** the latency classes, bypass groups and penalties, the SFU
  footprint, `CCV_LAT_SFU_BYP`.
- **To RI:** what `rcu_lanes` assumes of the lane's capture and result.
- **To IS/CP:** op semantics, FP8, SFU accuracy, ccv-sim's bound check.
- **To TI:** the schema's preliminary bits, the stub and `CCV_LANE_IMPL`,
  `blocks.list`, a home for the model (sim/lane, later rtl/lane).
- **To IN:** LANE's gate sections and `tools/gate-scope.py` entries.

## 7. Setup

RA is already set up (roster, tab, session home, register). Add LANE to
RA's handoff: the LANE tab's node, this file, LI reserved. CLAUDE.md's
start line for LANE is TI's to add (AR's row).

## 8. The spec's ownership line

When RA takes the LANE tab, open it with an owner line naming RA, as the
RCU tab does; from then AR stops editing it and sends cross-block text as
a row in AR's tab with RA in Needs. Pin a snapshot in
`docs/design-snapshots/` and refresh it when the tab changes.
