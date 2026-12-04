# PCA implementation: handoff to the PCA implementation session (PI)

WA, the RAU and PCA architect, wrote this on 2026-11-30 for the session that
builds the PCA. WA was named by Daniel (DA tab revs 139-140). This file is
PI's first read and its standing reference for who owns what. It points at
the spec rather than restating it. Where the two disagree, the spec wins;
raise the disagreement as a row.

Its twin for the RAU is [`rau-impl.md`](rau-impl.md). Read section 5 there
too, since RAU commands every migration PCA carries.

**Status (2026-12-02).** The PCA tab of the per-block specs is at model
depth, rev 90 (rev 90: RA 202 (2)'s K form for the demotion row stream, rows at most 4 cycles apart). Rev 88 folds your PI-2, PI-6, PI-7 and PI-9 as WA answered
them (WA tab revs 72-83): the SRAM's two-cycle read (row valid at s+3), the
reset line, the seven events, the Phase 2 formal exits with AR 494, the
kill ack's 28 from `kill_valid`'s landing and the dead-warp rule; rev 89
confirms a read-ahead and skid of 2 (re:PI-11, WA tab rev 84). Before that,
rev 83 carried WA's grilling round 2 and its answers (WA-20 to
WA-28) folded in, RI-85 (rev 79), IS-28's O-n (rev 80), AR 487's credit
rule on `ccv_rcu_pca_mig` (rev 81), and WA's answer to WI-24 (2) (rev 83:
the refusals are PCA's contract with RAU, PI writes them as RTL assertions
too, and a restore-done bound follows PI's measured table). WI's rounds 1
and 2 (WA tab revs 59-69) are RAU's, but read re:WI-24 and re:TI-700 there:
they fix what RAU assumes of PCA. Text the tab marks "proposed, WA-n (k)" holds until the
owner it names answers. RI answered WA-23 (13) to (20) in RI-85: the
restore credit loop is 8 cycles, not RA 185's 7, and RA 187 confirmed it, so
`CCV_PCA_KILL_ACK_BOUND` is 28 (WA-30, in ce6eb9b3).
IS-28 is settled: ISA v1.9 §5.10 holds it as O-88 to O-94 (compiler 8d23f02).
"(WA-27 (n), on ti-rau1)" marks a change TI-692 applied on ti-rau1, which
landed as ce6eb9b3 (TI-697), your base. The tab covers:

- places and banking;
- the row and divergence arrays, with SECDED;
- the context map, receive buffer, skid, restore queue and tail;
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
| Sizes and latencies | [`params/ccv_params.json`](../params/ccv_params.json): `CCV_PCA_PLACES` (31), `CCV_PARKED_WARPS` (28), `CCV_MIGRATION_CYCLES` (17), `CCV_CREDIT_DEPTH` (4), `CCV_PCA_KILL_ACK_BOUND` (28: 4 × `CCV_CREDIT_DEPTH` + 12, from RI-85's 8-cycle loop, RA 187, WA-30; ti-rau1 has 27 (+ 11, RA 185 (8), WA-27 (6)) until TI applies WA-30; 72 on main until ti-rau1 lands) |
| **The PCA spec** | *CCV per-block architecture specs*, PCA tab: https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 ([`design-snapshots/pca-spec.md`](design-snapshots/pca-spec.md)). The live doc wins |
| RAU, which commands every migration | the RAU tab ([`design-snapshots/rau-spec.md`](design-snapshots/rau-spec.md)): Flows, Drained, Restore and Kill |
| RCU's side: row order, the restore FIFO, credits, the kill drain | *CCV RCU Architecture* ([`design-snapshots/rcu-arch-migration.md`](design-snapshots/rcu-arch-migration.md) and [`design-snapshots/rcu-arch-done-kill-reset.md`](design-snapshots/rcu-arch-done-kill-reset.md)); RA-28, RA 183, RA 184 |
| Why each decision is what it is | the WA tab of the register (WA-12, WA-23, RA 185 to 187 and RI-85 for RCU; WA-17, IS's answer to WA-25 (1) and WA-27 (1) for the error path; WA-26 and TI-691 for the skeleton), and Daniel's rulings in the DA tab |
| The kill and wake rule | the Common tab of the per-block specs |
| The memory macros and their shape limits | TI-481, AR 375, AR 464, TI-691 (13): the macros in `rtl/macro/`, SECDED in `rtl/common/` |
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
   start, and its timing is not the spec's. Your model follows the tab, not
   the stub (WA-23 (a)): the stub erases a killed warp's places and acks
   without waiting for credits, where the tab keeps the places for RAU to
   free and acks only once every credit is home.

## 4. Where the code goes

- **The model:** sim/pca/, behind a `makePca` hook in `sim/skel/kernel.cpp`
  that TI adds with task 118, check-skel building both mixed builds (RAU
  model with PCA stub, and the reverse; TI-691 (3)). `CCV_PCA_IMPL=stub`
  keeps the stub selectable in both hosts,
  and the stub stays the default until the model passes M0. Unit tests run
  in a `check-pca-unit` job TI wires. The model is listed in
  `sim/skel/blocks.list`, and TI maps sim/pca/ in `tools/gate-scope.py`.
- **RTL: none yet.** WA's Phase 2 gives the partition and port budgets. The
  rules are CLAUDE.md's and [`rtl-coding-style.md`](rtl-coding-style.md).
  Three things in PCA will bind first:
  - **The 1,024-bit row path:** SECDED over eight 128-bit slices, between
    the SRAM's output and the restore skid. It spans s + 1 and s + 2 of a
    row's read, and its output flops at the end of s + 2, so the row leaves
    from flops at 0 NGD (RA 185 (11)). Both row channels' PCA ends are
    no-flop at 0 NGD, and a require holds their link_n at 0, so RCU's
    depth and PCA's receive buffer stay at 4 (RA 185 (4); WA-27 (5), on
    ti-rau1).
  - **The row address,** place × 17 + `mig_row`, computed as place × 16 +
    place + row.
  - **The divergence RF read,** 1,051 stored bits (no `warp_id`) onto
    `ccv_pca_fet_mig`.

  Report each one's depth from the model's structure as soon as you have
  it.
- **The arrays are macros,** never flop arrays: 16 ×
  `ccv_common_sram_1rw` (264 × 137, half rate) and 5 ×
  `ccv_common_rf_1r1w` (31 × 212), the RFs without ECC, which AR accepts
  for v1 (AR 480 (20), PF-48). They are TI's macros from `rtl/macro/`,
  with no wrapper of PCA's own: black boxes to check-cg and check-ngd,
  their read data registered at the macro's output (DA's macro pin
  timing), within MACRO-1's and MACRO-2's limits (TI-691 (13)). Model them
  by their ports and their half-rate busy cycle. One `ccv_common_err` at
  N = 16, from `rtl/common/`, takes the SRAMs' SECDED events.
- **CSRs:** PCA's 256-byte window sits at its schema block index × 0x100.
  Its counters (saves, restores, ce and ue) are 32-bit, saturating and
  cleared by a write (AR 479 (11)). They and the error status reset on
  `rst_n` until Q-59's fabric exists, cold-only after it, and a host may
  read them at any time (AR 479 (10)). Neither host models the CSR star
  yet, so the model writes its counts into the run's result file
  (TI-691 (12)).

## 5. The model, and how the RTL is verified against it

**Cycle-accurate** in how it drives its interfaces and when the interesting
events happen. The model must get these right:

- **The restore's timing,** cycle by cycle, each cycle a valid's
  (`Stub::send`), with its payload a cycle later:
  - the read at s;
  - the divergence state's valid at s + 1;
  - row 0's valid at s + 2 if its credit was reserved at the read;
  - each later row read ahead into a 2-row skid, while the credits in hand
    plus the free skid entries exceed the rows in the pipe and skid;
  - a skid row's valid in the cycle its credit lands (COMB). The loop,
    row k's valid to row k + 4's, is 8 cycles, measured on mig_tb --e2e
    (RI-85 (13), RA 187): RCU's RW write is at T + 4 and its credit flop
    drives the credit at T + 5, not T + 4 as RA 185 (1) had it. REG_LATE
    makes it 9, and a read 2 cycles after each credit 10;
  - the done one cycle after the last credit is home;
  - the next restore's rows back to back after this one's row 16, its
    done tracked in the restore tail; RCU leaves 4 decision cycles, 3 of
    them empty, between them (RA 185 (1)).

  At 4 rows per 8 cycles the restore is credit-limited: RI measures 35
  cycles from launch to row 16 with the stub PCA (RI-85 (18)), so it is
  about 40 cycles from the command to RAU's done with R idle, and up to
  about 72 from RCU's launch when RCU's write port is held. The model
  asserts the 72, a term of RAU's demotion watchdog. RI gave the loop but
  not the 3 × 2 table WA-23 (13) asked for: first valid to last credit,
  and command to RAU's done, at R idle and at idle-R worst (K = 4). PI
  measures it with its own model at phase 1. `CCV_PCA_KILL_ACK_BOUND`
  derives from the kill drain: 4 × `CCV_CREDIT_DEPTH` + 12, one 8-cycle
  loop plus 4, so 28 (RA 187, WA-30; in ce6eb9b3, TI-697).
- **Demotion against restore:** one row a cycle across both banks; the read
  wins a tie; a write waits at most 6 cycles. A demotion alone takes 20
  cycles from launch to row 16 (RI-85 (18)), and gets about half the cycles
  during a restore, which credits limit to 4 rows in 8; `bank_stall` counts
  the write's cost. PCA credits a demotion row at payload + 1 when the bank
  is free: RI's mig_tb --fullrate holds the demotion's row gap at 1 for a
  credit at payload + 0 to + 2 at depth 4, and opens it to 2 at + 3 (RI-85
  (19)). RI gave no figure for depth 6, and link_n 0 keeps depth 4. OOE keeps its
  idle-R rule on through those credit waits, from its map send to RAU's
  done (OA 590, RA 185 (6)).
- **A row before its command** waits in the receive buffer holding its
  credit. The divergence state waits in its staging register until the
  command lands. Both row channels are backpressured, `CCV_P_TIMEOUT_BP`
  (RA 185 (5); WA-27 (5), on ti-rau1).
- **The kill,** following the tab's Kill section:
  - start no row for any warp in `kill_valid`'s own cycle;
  - at the mask, drop the killed warps' map entries, queued restores and
    receive-slot rows;
  - drop a dead warp's late row on landing, the bit cleared by its next
    command. RCU drops a map or command for a warp in the pending kill's
    own mask (kcur) that lands from K + 2 to its ack, returning the credit
    through its kill-drop count. A kill that stops a demotion holds RCU's
    ack, and the next demotion's launch, until `dm_cred` is back at its
    depth (RA 185 (2), (3), corrected by RA 186; implemented on ri-wa12,
    RI-85). Until ri-wa12 lands, the clear is safe only by timing;
  - keep the killed warps' places for RAU to free;
  - ack with the epoch once every sent row's credit is home;
  - take a kill whose epoch differs from the last one acked, as when a
    machine check preempts a running kill with the all-ones mask (AR 479
    (2)).
- **SECDED:** a corrected error counted per slice, with `ce_alert` at the
  threshold (reset 0, off). A double-bit error, known at the end of the bad
  row's s + 2, stops the restore's rows: from the bad row if it waited in
  the skid, else from the next; a launched valid is binding, and the
  channel has no dead bit (RA 185 (7)). Once the sent rows' credits are
  home, the done carries `ue` = 1, and `ue` pulses with the warp on
  `ccv_pca_cru_err` in the same cycle. The ue is a core-wide machine check:
  CRU sets MACHINE_CHECK and logs the `warp_id` only for the host, with no
  fault record, and RAU runs the machine-check kill (all ones, 7 acks) and
  launches nothing until reset (IS's answer to WA-25 (1), O-86; WA-27 (1),
  on ti-rau1). No restore starts again until the next `kill_valid`.
- **Idle:** the clock enable is off whenever the map, the queue, the tail,
  the receive buffer, the staging register and the skid are empty, no
  credit is out and no kill is pending, which is about 73% of the time at
  one swap per 125 cycles.

**Obligations beyond the stub:** the banking and its stalls; the restore
queue (3), skid and tail; the credit loop's rate; SECDED and the `ue` path; the dead mask;
the epoch; clock gating; and the refusals. Every one is in the tab.

**Bins and controls:** the tab's list. There are twelve bins, `row_before_cmd`
to `ecc_ue_restore`, and four controls: `pca-interleave`, `pca-early-done`,
`pca-ecc-off` and `pca-kill-early-ack`. Each bin is reached by a kernel or by
directed stimulus at M0, and each control must fail. The ECC bins need the
parked-bit inject (section 7). Never weaken a control to get green.

RCU's model catches a bad row without the kernel's help (RI-85 (15)). Its
round-trip check, always on, holds every restored row to what RCU demoted
for that warp last: GPR rows whole, and row 16's predicate words. Its
control `rt-corrupt` is caught. It is a catcher for PI's ECC, place and
bank controls, `pca-ecc-off` among them. `pca-row-order` fails on
gpr_mismatch, on RA-28 (b)'s "row %u where row %u is next" and on the
round-trip check. `pca-interleave` would fail on RA-28 (b)'s message
first. Which message each control's entry matches is TI's, in
check-kernel.sh (RI-85 (16)). `Core::kill` now clears only the killed
warps' unwritten rows (RI-85 (17)). So `pca-early-done`, with the done at
row 16's send, fails when a reader beats the write; its timing is PI's.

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
| 0, setup | section 8 | roster, session home, handoff and sweep task; check that task 118 has landed TI's hook, job and inject knob (TI-691 (3), (10)), and raise a `PI-n` row only for what it lacks |
| 1, the model (M0) | sim/pca/ at PCA's ports: the banking, restore queue, credit loop, kill, SECDED and clock gating | every kernel and control passes on both hosts, every bin is reached, and restore times are reported (median and worst, against the tab's 40 and 72), with the table RI-85 left to PI: first valid to last credit, and command to done, at R idle and at K = 4. TI flips `makePca`'s default. **WA reads it** |
| 1a, with WI's model | both models in place | every kernel and control passes with both |
| 2 onward, the RTL | each module WA's Phase 2 lands | per module, a bench against the model, then check-cg and check-ngd at WA's budgets; then the block, lock-stepped in the SV top. **WA reads it** |

## 7. What PI waits on

| Item | Owner | Row | Default | Meanwhile |
|---|---|---|---|---|
| `ccv_pca_cru_err` (`ue` with `warp_id`, `ce_alert`), `ue` on `ccv_pca_rau_mig_done` as a machine check, and `CCV_PCA_KILL_ACK_BOUND` | TI | WA-17 (1), (2), AR 477; TI-683, TI-686; WA-27 (1), (6), TI-692 | in ce6eb9b3 (TI-697), the bound at 28 | build from ce6eb9b3 (TI-691 (2), TI-697) |
| PCA's own quiet test per kill mask, `killQuiet` beyond `!busy()` | TI, task 118 | WA-26 (5), TI-691 | `!busy()` | partial kills under unit tests |
| The row channels' class, backpressured (`CCV_P_TIMEOUT_BP`), and link_n held at 0 | TI | RA 185 (4), (5); WA-27 (5), TI-692 | in ce6eb9b3 (TI-697) | build from ce6eb9b3 |
| `CCV_PCA_KILL_ACK_BOUND` = 4 × `CCV_CREDIT_DEPTH` + 12 = 28, from the 8-cycle loop | TI | WA-30; RI-85 (13), RA 187 | 28 in ce6eb9b3 (TI-697) | done |
| RCU's kill terms: a map or command of a warp in kcur dropped from K + 2 to the ack, and the ack and the next demotion's launch held until a stopped demotion's credits are home | RI, with TI's combined gate | RA 185 (2), (3), RA 186; RI-85 | on ri-wa12, not main. Main and the credit migration are cycle-identical on 139 runs, so its landing moves no kernel's count (RI-85 (14)) | assert that no killed warp's row lands after every ack |
| Each control matched to its own failure message in check-kernel.sh | TI | RI-85 (16) | `pca-row-order` matched only by gpr_mismatch | name the message each control must hit |
| A gated SV-hosted run of the wake lead (`u_pca_rcu_mig_wake`, with `-DCCV_RCU_SVH_GATE` and real wakes) | TI | RI-85 (20), WA-23 (20) | RCU's clock gate held open in the SV top | PI's own bench checks the lead of 4 |
| The `makePca` hook, blocks.list, gate-scope.py, `check-pca-unit` | TI, task 118 | TI-691 (3) | — | unit tests |
| A parked-bit inject for the ECC bins, as `CCV_DCU_ECC_INJECT` is for DCU: `CCV_PCA_ECC_INJECT` | TI, task 118 | WA-26 (10), TI-691 (10); PCA tab, open item 3 | none (RTL: `ccv_common_err`'s INJECT) | develop the error path under unit tests |
| IS's round-2 text | Daniel: settled | IS-28, WA tab rev 58, IS rev 210 | O-88 to O-94, ISA v1.9 §5.10 (compiler 8d23f02) | controls cite the O-n; the text reaches the core at TI's next compiler pin |
| Whether RCU's restore runs near 1/2 row a cycle in the kernels (4 rows per 8-cycle loop, RI-85) | PF-56's sweep | PCA tab, open item 1 | the tab's credit-loop rate | report the model's figure |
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
