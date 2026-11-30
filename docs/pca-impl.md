# PCA implementation: handoff to the PCA implementation session (PI)

WA, the RAU and PCA architect, wrote this on 2026-11-30 for the session that
builds the PCA. WA was named by Daniel (DA tab revs 139-140). This file is
PI's first read and its standing reference for who owns what. It points at
the spec rather than restating it. Where the two disagree, the spec wins;
raise the disagreement as a row.

Its twin for the RAU is [`rau-impl.md`](rau-impl.md). Read section 5 there
too, since RAU commands every migration PCA carries.

**Status (2026-11-30).** The PCA tab of the per-block specs is at model
depth, rev 32. It covers:

- places and banking;
- the row and divergence arrays, with SECDED;
- the context map and restore queue;
- demotion, restore, and the overlap of the two;
- a double-bit error's path;
- reset, kill and clock gating;
- the refusals, bins and controls M0 holds the model to.

PCA is dumb storage: every policy is RAU's. Its contracts with RCU were
settled by RA (RA-28, RA 183, RA 184), and with RAU by WA. WA's Phase 2
(module partition, stage tables, port budgets) follows the model's first
figures, as for the RAU.

**The model comes first**, as for every block. It must cover every
important event, and it may evolve as the RTL uncovers timing limits.

Paths under sim/pca/, rtl/pca/ and test/pca/ are written plain, not as code,
until they exist.

---

## 1. Who PI is, and what it owns

- **PI = PCA implementation.** It mints `PI-n` in its own register tab and
  writes nowhere else in the register. The register is
  https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5, tab PI. AR reserved
  its Conventions row (DA tab rev 140). WA adds the tab, and the roster entry
  with its node id, when Daniel starts PI.
- **PI owns:**
  - the PCA's cycle-accurate C++ model, sim/pca/, behind the swap boundary,
    and its lock-step with the RTL;
  - the PCA's RTL, rtl/pca/, once WA's Phase 2 gives its partition;
  - its units, benches and fixtures, test/pca/;
  - the PCA-internal assertions. Restore rows never interleave (RA-28 (b)'s
    twin on PCA's side), and a done never comes before every credit is
    home;
  - every refusal, bin and control in the PCA tab's "What the model checks
    and shows";
  - its `<module>.ngd.json` files, whose numbers are WA's.
- **PI does not own:**
  - **The architecture**, which is WA's. A change is a `PI-n` row with WA in
    Needs.
  - **The schema, parameters, generators, gate, `rtl/top/` and the PCA
    stub**, which are TI's. A change is a `PI-n` row with TI in Needs.
  - **The RAU**, which WI implements.
  - **RCU's and FET's halves of a migration.** RA and RI own the pairing,
    the restore FIFO and its credits; AR owns FET.
  - **The SRAM and RF macros** (`ccv_common_sram_1rw`,
    `ccv_common_rf_1r1w`) and `ccv_common_err`. They are TI's common
    library; PCA instantiates them.

## 2. Sources of truth, in order of authority

| What | Where |
|---|---|
| Ports, fields, widths | [`schema/interfaces.json`](../schema/interfaces.json); [`payload-spec.md`](payload-spec.md) |
| Sizes and latencies | [`params/ccv_params.json`](../params/ccv_params.json): `CCV_PCA_PLACES` (31), `CCV_PARKED_WARPS` (28), `CCV_MIGRATION_CYCLES` (17), `CCV_CREDIT_DEPTH` (4), `CCV_PCA_KILL_ACK_BOUND` (72) |
| **The PCA spec** | *CCV per-block architecture specs*, PCA tab: https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 ([`design-snapshots/pca-spec.md`](design-snapshots/pca-spec.md)). The live doc wins |
| RAU, which commands every migration | the RAU tab ([`design-snapshots/rau-spec.md`](design-snapshots/rau-spec.md)): Flows, Drained, Restore and Kill |
| RCU's side: row order, the restore FIFO, credits, the kill drain | *CCV RCU Architecture* ([`design-snapshots/rcu-arch-migration.md`](design-snapshots/rcu-arch-migration.md) and [`design-snapshots/rcu-arch-done-kill-reset.md`](design-snapshots/rcu-arch-done-kill-reset.md)); RA-28, RA 183, RA 184 |
| Why each decision is what it is | the WA tab of the register (WA-12 for RCU, WA-17 for the error path), and Daniel's rulings in the DA tab |
| The kill and wake rule | the Common tab of the per-block specs |
| The memory macros and their shape limits | TI-481, AR 375, AR 464; `rtl/common/` |
| Coding rules | [`rtl-coding-style.md`](rtl-coding-style.md) and CLAUDE.md |
| The nearest precedent | `sim/rcu/`, whose migration engine is PCA's partner |

## 3. Reading order (the first day)

1. **This file**, then [`rau-impl.md`](rau-impl.md) sections 4 and 5.
2. **The PCA tab**, all of it: contracts (1) to (5), Structures, Flows (the
   demotion, the restore's cycle table, demotion against restore, SECDED,
   reset, kill and clock gating), Output arbitration, and "What the model
   checks and shows".
3. **RCU's migration engine**, in the RCU doc and in `sim/rcu/`: the order
   its rows are sent in, its restore FIFO of `CCV_CREDIT_DEPTH`, and the
   write port R can hold (RA 183 (1)).
4. **The PCA stub, `class Pca` in `sim/skel/kernel.cpp`.** It is your head
   start, and its timing is not the spec's.

## 4. Where the code goes

- **The model:** sim/pca/, behind a `makePca` hook in `sim/skel/kernel.cpp`
  that TI adds. `CCV_PCA_IMPL=stub` keeps the stub selectable in both hosts,
  and the stub stays the default until the model passes M0. Unit tests run
  in a `check-pca-unit` job TI wires. The model is listed in
  `sim/skel/blocks.list`, and TI maps sim/pca/ in `tools/gate-scope.py`.
- **RTL: none yet.** WA's Phase 2 gives the partition and port budgets. The
  rules are CLAUDE.md's and [`rtl-coding-style.md`](rtl-coding-style.md).
  Three things in PCA will bind first:
  - **The 1,024-bit row path:** SECDED over eight 128-bit slices, between
    the SRAM's output and `ccv_pca_rcu_mig`. It is one stage in the tab's
    table (s + 2).
  - **The row address,** place × 17 + `mig_row`, computed as place × 16 +
    place + row.
  - **The divergence RF read,** 1,056 bits onto `ccv_pca_fet_mig`.

  Report each one's depth from the model's structure as soon as you have
  it.
- **The arrays are macros,** never flop arrays: 16 ×
  `ccv_common_sram_1rw` (264 × 137, half rate) and 5 ×
  `ccv_common_rf_1r1w` (31 × 212). Model them by their ports and their
  half-rate busy cycle.

## 5. The model, and how the RTL is verified against it

**Cycle-accurate** in how it drives its interfaces and when the interesting
events happen. The model must get these right:

- **The restore's timing,** cycle by cycle:
  - the read at s;
  - the divergence state at s + 1;
  - row 0 at s + 2;
  - each later row when a credit and its bank are free;
  - the done one cycle after the last credit is home.

  It is about 30 cycles a restore, and up to about 72 when RCU's write port
  is held. The model asserts the 72: it is `CCV_PCA_KILL_ACK_BOUND`'s basis
  and a term of RAU's kill limit.
- **Demotion against restore:** two half-rate banks; the read wins a tie;
  `bank_stall` counts the write's cost.
- **A row before its command** waits in the receive slot holding its credit.
  The divergence state is staged one cycle.
- **The kill,** following the tab's Kill section:
  - stop starting rows at `kill_valid`;
  - at the mask, drop the killed warps' map entries, queued restores and
    receive-slot rows;
  - drop a dead warp's late row on landing;
  - ack with the epoch once every sent row's credit is home;
  - take a kill whose epoch differs from the last one acked.
- **SECDED:** a corrected error counted, with `ce_alert` at the threshold.
  A double-bit error stops the restore's rows and pulses `ue` with the warp
  on `ccv_pca_cru_err`, and the done carries `ue` = 1.
- **Idle:** the clock enable is off whenever the map, the queue and the
  receive slots are empty and no kill is pending, which is about 73% of the
  time at one swap per 125 cycles.

**Obligations beyond the stub:** the banking and its stalls; the restore
queue (4); the credit loop's rate; SECDED and the `ue` path; the dead mask;
the epoch; clock gating; and the refusals. Every one is in the tab.

**Bins and controls:** the tab's list. There are twelve bins, `row_before_cmd`
to `ecc_ue_restore`, and four controls: `pca-interleave`, `pca-early-done`,
`pca-ecc-off` and `pca-kill-early-ack`. Each bin is reached by a kernel or by
directed stimulus at M0, and each control must fail. The ECC bins need the
parked-bit inject (section 7). Never weaken a control to get green.

**Verification, in order:**

1. **The model at M0:** every kernel on both hosts against ccv-sim's oracle,
   with the RAU stub and then with WI's RAU model.
2. **Module benches.**
3. **Block lock-step** at the ports and events.
4. **SV-hosted equivalence.**

These follow [`rau-impl.md`](rau-impl.md) section 5 and `rcu-impl.md`.

## 6. Build order and exit criteria

| Phase | Build | Exit, and who reads the row |
|---|---|---|
| 0, setup | section 8 | roster, session home, handoff and sweep task; the first `PI-n` row (TI's hook, job and inject knob) |
| 1, the model (M0) | sim/pca/ at PCA's ports: the banking, restore queue, credit loop, kill, SECDED and clock gating | every kernel and control passes on both hosts, every bin is reached, and restore times are reported (median and worst, against the tab's 30 and 72). TI flips `makePca`'s default. **WA reads it** |
| 1a, with WI's model | both models in place | every kernel and control passes with both |
| 2 onward, the RTL | each module WA's Phase 2 lands | per module, a bench against the model, then check-cg and check-ngd at WA's budgets; then the block, lock-stepped in the SV top. **WA reads it** |

## 7. What PI waits on

| Item | Owner | Row | Default | Meanwhile |
|---|---|---|---|---|
| `ccv_pca_cru_err` (`ue` with `warp_id`, `ce_alert`), `ue` on `ccv_pca_rau_mig_done`, and `CCV_PCA_KILL_ACK_BOUND` | TI | WA-17 (1), (2), AR 477; TI-683, TI-686 | applied on TI's branch and on gate-scratch/TI-pf55 | build behind the named fields |
| The `makePca` hook, blocks.list, gate-scope.py, `check-pca-unit` | TI | your first `PI-n` row | — | unit tests |
| A parked-bit inject for the ECC bins, as `CCV_DCU_ECC_INJECT` is for DCU | WA raises it to TI | PCA tab, open item 3 | none | develop the error path under unit tests |
| Whether RCU's restore runs near 4/7 row a cycle in the kernels | PF-56's sweep | PCA tab, open item 1 | the tab's credit-loop rate | report the model's figure |
| WA's Phase 2 | WA | — | — | the model |

## 8. Getting the session set up (first hour)

The same steps as [`rau-impl.md`](rau-impl.md) section 8, with these
changes:

- the prefix is `PI`;
- the handoff is `.claude/handoff/PI.md`;
- the daily sweep runs at minute 55.

## 9. Working beside the others

- **WA** answers every architecture question and reviews each phase's exit
  row.
- **WI** builds the RAU beside you. Land the migration timing in an agreed
  order, so each model passes against the other's stub first.
- **RA and RI:** the pairing, the restore FIFO and the credits. Ask RA what
  RCU sends, and RI when its model sends it.
- **TI** applies schema, parameter, stub, macro and gate changes, and merges
  your named commits.
- **Daniel** starts this session and reads the DA-tagged rows.
