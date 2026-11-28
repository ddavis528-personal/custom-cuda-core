# Clock gating: the ctech layer and the block clock gate

Every block runs on a clock it gates itself (CCV-L22), and every clock gate in
the design is one of two modules, whose gating element is one ctech cell,
`ccv_common_ctech_icg`: `ccv_common_clk`, the block's, and
`ccv_common_array_cg`, a hard macro's (Daniel, 2026-11-28; *Array clock
gates* below). This page covers both: the ctech mechanism, which forces
a real ICG in synthesis while simulating a behavioural model, and the gate's
sleep policy and wake guarantee.

| Where | What |
|---|---|
| `rtl/ctech/sim/` | simulation and formal view of every ctech cell: behavioural, latch included |
| `rtl/ctech/<library>/` | one view per process library: nothing but an instance of the library's cell |
| `tools/ccv_ctech.py` | picks a view's files; every build takes its view from here |
| `rtl/clk/ccv_common_clk.sv` | the block clock gate: sleep policy, wake path, the ICG |
| `rtl/clk/ccv_common_array_cg.sv` | an array's clock gate: the ICG alone (MACRO-4) |
| `tools/check-ctech.sh` | the views agree; synthesis gets the cell; simulation is glitch-free |
| `test/formal/fv_clk_gate.sv` | the gate's proofs, run by `tools/check-formal.sh` |

## The ctech layer

A **ctech cell** is a module with one fixed port list and one definition per
**view**. RTL instantiates the ctech module, never a library cell, so the
design is written once and the cell is a file-list choice.

- **The simulation view** (`rtl/ctech/sim/ccv_common_ctech_<cell>.sv`) models the
  cell's function. For the ICG that includes the latch: the enable is captured
  while `clk` is low and held while it is high, so an enable that moves during
  the high phase cannot chop the gated clock.
- **A library view** (`rtl/ctech/<library>/ccv_common_ctech_<cell>.sv`) is one
  instance of that library's cell, pins mapped, and nothing else. Its
  `lib_cells.v` declares the ports of the cells it uses, so the view elaborates
  in this repository's checks without the PDK; a synthesis file list leaves it
  out (`--synth`), since there the library supplies the cells.
- **Selection** is by file list only: `python3 tools/ccv_ctech.py [VIEW]`
  prints a view's files, with `VIEW` defaulting to `$CCV_CTECH`, then `sim`.
  The top-level checks, the SV-hosted run and the purity check all take their
  files from it.

**Rules that keep the swap sound:**

- **The simulation view refuses synthesis.** Under `SYNTHESIS` it instantiates
  a module that does not exist, `ccv_ctech_sim_view_in_synthesis`. A
  synthesised behavioural latch would work in every simulation and quietly
  give up the cell's clock-gating timing checks.
- **Only `rtl/ctech/` may hold a latch, a clock built from a clock, or a clock
  read as data.** CCV-L27 enforces it everywhere else. A ctech cell is named
  `ccv_common_ctech_<cell>` (CCV-L28), and that name is allowed in
  `rtl/ctech/<view>/` and nowhere else; the directory says which view.
- **Every view defines the same cells with the same ports.**
  `tools/check-ctech.sh` compares them on every run. Where the vendor's own
  model is vendored (sky130, under `test/ctech/vendor/`), `lib_cells.v` is
  checked against it too.

**Views today.** sky130 and ASAP7 are open libraries, used here because their
cells can be checked. The target library is Q-48.

| View | ICG cell | Pins (clock, enable, test, out) | Checked against |
|---|---|---|---|
| `sim` | behavioural | `clk`, `en`, `te`, `gclk` | the sky130 cell's model, sample for sample |
| `sky130_fd_sc_hd` | `sky130_fd_sc_hd__sdlclkp_1` | CLK, GATE, SCE, GCLK | the vendored cell model, in simulation |
| `asap7` | `ICGx1_ASAP7_75t_R` | CLK, ENA, SE, GCLK | its Liberty pin roles (structurally only) |

**Adding a library:** a directory `rtl/ctech/<library>/` holding a
`ccv_common_ctech_<cell>.sv` for every cell in `sim/`, plus `lib_cells.v`. The
consistency and synthesis checks pick it up with no edit.

**Adding a cell** (a metaflop is the next one): its simulation view in `sim/`,
one view per library, and a testbench under `test/ctech/` that the check runs,
with a mutant of the simulation view it must catch. Until every library has a
view of it, the consistency check fails, which is the point.

### What `tools/check-ctech.sh` checks

- **The views agree:** same cells and ports in every view, and sky130's
  `lib_cells.v` matches the vendor's cell.
- **Synthesis:** `ccv_common_clk` with each library view synthesises to exactly
  one library ICG, with `clk` on its clock pin and its output as `gclk`, both
  direct, and no latch. The simulation view is refused, by name.
- **Simulation:** `test/ctech/tb_ctech_icg.sv` moves `en` and `te` at random
  in either phase for 2000 cycles. Every gclk edge must be at a clk edge, and
  each clk rise must pass exactly when `en | te` was high just before it. It
  runs on Icarus and Verilator. The sky130 view also runs through the vendor's
  cell model, and the simulation view runs beside that model, which must agree
  at every sample.
- **Mutants:** the simulation view with no latch, and with its latch open in
  the high phase. Both simulators must fail each one.

## The block clock gate, `ccv_common_clk`

One per block, the block's first act. It takes `core_clk` ungated.

| Port | Dir | Meaning |
|---|---|---|
| `clk`, `rst_n` | in | `core_clk`, ungated; the reset |
| `quiesced` | in | from the block: nothing in flight, nothing owed |
| `stalled` | in | from the block: nothing can move until an input changes |
| `hyst_quiesce`, `hyst_stall` | in | the thresholds, `CCV_CG_HYST_W` = 6 bits: CSR fields (Q-47) |
| `wake[NWAKE]` | in | any one opens the edge after next; the block ORs its wake sources in |
| `cg_override` | in | force the clock on: a CSR, the chicken bit (Q-47) |
| `te` | in | scan test enable, to the cell's own test pin (Q-46) |
| `gclk` | out | the block's clock: everything sequential in the block runs on it |
| `gated` | out | 1: the coming edge will not reach the block. The block's `clk_gated` |

**Every input is flopped before use** (CG-5, RST-1; Daniel, 2026-10-18):
the reset, `quiesced`, `stalled` and `cg_override` each go through a flop on
the ungated clock first, so each acts a cycle after it arrives. The reset
contract (synchronous, the same cycle at every receiver, latency balanced
globally) and the CSR contract (no write-to-use latency) allow it, and the
hysteresis absorbs it. `wake` was already registered (Q-49).

**Sleep entry, with hysteresis.** The gate closes once `quiesced` has held
for `hyst_quiesce` consecutive cycles, or `stalled` for `hyst_stall`, counted
a cycle late, as the flopped reports arrive. The edge after the last counted
one is delivered, and the next one is not.
Both conditions come from the gated domain, so once the gate closes they hold
still and the block stays asleep until something outside it changes. The two
are separate because a stall usually ends by itself within a few cycles.

The thresholds are inputs, because they are CSRs (Q-47). Their reset values
are `CCV_CG_HYST_QUIESCE` = 8 and `CCV_CG_HYST_STALL` = 16, which are
placeholders ("tunable"; decided by power analysis). A block ties the inputs
to those values until it decodes its own CSRs. A threshold of 0 counts as 1:
0 would put the block's own combinational idle logic on the enable path.

**A threshold is promised from the start of a run it holds through.** CSRs
are written rarely, during reset and configuration flows, and only while the
blocks they control are idle; a CSR write may take a long and irregular time
to land (Daniel, 2026-10-17; Q-59). So the gate promises no
write-to-use latency. Wherever a threshold has held one value through the
current run of quiesced or stalled cycles, the gate closes exactly when that
value says. A value written mid-run takes effect at the counter's next step
or at the next run. That is what lets each counter's compare be registered,
a cycle ahead, off every enable path.

**Wake, registered (Q-49).** `wake` is registered inside the gate before it
reaches anything, so the one path from another block ends at a flop, never
at the ICG's enable. A wake high in cycle T opens the edge that ends cycle
T + 1. The gate then stays open through T + `CCV_WAKE_LAT` + 2, whatever
the block reports: `WAKE_HOLD` = `CCV_WAKE_LAT` + 1 more edges after the
register (AR rev 343, re:RI-38). A smaller `WAKE_HOLD` is refused at
elaboration. The wake register is the hold counter itself: a wake loads it
with every edge it opens, `WAKE_HOLD` + 1, and it counts down to 0.

The hold is what makes Q-33 work from the receiver's side. A sender may put
valid `CCV_WAKE_LAT` cycles after its wake, and the receiver must still be
running then, even with nothing to do in between. `ccv_common_chk_wake` states
that half as `wake_keeps_rx`. The register costs one of the 4 cycles
`CCV_WAKE_LAT` allows, so no sender changes.

**Why two cycles past `CCV_WAKE_LAT`** (AR rev 343, re:RI-38). Through
T + `CCV_WAKE_LAT` alone, a block could sleep before a payload lands:
- *The lead-valid payload.* A channel's payload lands a cycle after its
  valid (a lead valid; RST-1). A valid in the window's last cycle,
  T + `CCV_WAKE_LAT`, has its payload captured by the edge that ends
  T + `CCV_WAKE_LAT` + 1, so that edge must be delivered too.
- *The sleep path's lag.* The sleep decision sees `quiesced` two flops late:
  through the input flop, then the hysteresis counter's full flag. A block
  that captures in cycle C is busy from C + 1, but the gate reads it as
  quiesced through C + 2. One more open cycle covers it.

So the gate is open through T + `CCV_WAKE_LAT` + 2, and the rule for every
block is: **its `quiesced` must drop from the cycle after it captures
anything.** A capture makes the block busy the next cycle; a `quiesced` that
lags further would let the gate close on work in flight.

The common fix replaces a block's own detector for the case: RCU's local
4-flop wake detector (RI-38) can go, which is RI's change.

**What a block ORs into `wake`:** anything that must reach it while it sleeps.
- every inbound channel's `_wake`;
- any credit return or request it sleeps waiting for;
- for a condition that is a level, not a pulse (a stall that releases), an
  edge. Detecting that edge needs a flop on the ungated clock. That flop is
  the one thing besides this gate CCV-L22 lets a block clock on `core_clk`.

**Override, reset, test.**
- `cg_override` forces the gate open. It is a CSR (Q-47).
- So does reset: resets are synchronous, so a block in reset must be clocked
  or it never resets, and the gate's flopped reset opens it the cycle after
  `rst_n` falls. The block's own flopped reset is clocked by it from then.
- `te` goes to the cell's own test pin, as scan expects. It is not part of
  the functional enable. It joins the TAP and scan fabrics after Stage 4
  (Q-46).

**Where the gate's state lives.** The gate has two threshold counters of
`CCV_CG_HYST_W` bits, each with a full flag, the wake register (a hold
counter of 3 bits at the default `WAKE_HOLD`) and the four input flops: 21
flops at the defaults. They run on the ungated clock, because
they must see every cycle and a gate clocked by its own output is a loop that
timing analysis does not like. The counters and flags are one local clock
gate of 14 flops, clocked only when a counter moves (4.7 NGD, DCGE 100% in
every scenario; `tools/check-cg.py`); the wake register and the input
flops, 7, are within the module's allowance of fewer than 8. A separate wake
flop beside a hold counter of `WAKE_HOLD` would make 8, so the two are one.

**Timing.** Every input of the enable is a flop of the gate's own: the wake
register (the hold counter), the full flags, the flopped override and the
flopped reset (CG-5). The thresholds reach only the flags' D. So the enable path is
local, as a clock gate's must be, and shallow: 3.2 NGD. It sets up to the rising
edge at the root of the block's clock tree, earlier than the flops see it.

**Today.** Every stub and every SV-hosted DPI shim instantiates the gate tied
never to close: `cg_override` = 1, the thresholds at their reset values,
`wake` = 0, `te` = 0. Its `gated` is the block's `clk_gated`, so the checker
bank reads the gate's own decision. The shims clock on `gclk`, and the
SV-hosted run still matches the C++ skeleton cycle for cycle.
`check-top-pure.py` rule R7 requires every block to have exactly one
`ccv_common_clk`, clocked by its `core_clk` port, with `clk_gated` driven by
that gate's `gated`. It also allows the ICG nowhere else. Mutants `gatetie`
and `gateclk` must each be refused.

## Array clock gates, `ccv_common_array_cg`

Daniel, 2026-11-28: a hard macro's clock is not left to the macro's own
internal gating alone, and the ungated clock load must not grow one for one
with the number of arrays. So every macro's `clk` is the `gclk` of a
`ccv_common_array_cg` of the module that instantiates it (MACRO-4,
`docs/rtl-coding-style.md`); one gate may clock several macros.

| Port | Dir | Meaning |
|---|---|---|
| `clk` | in | the module's clock (its block's `gclk`) |
| `en` | in | from the module's own flops (CG-5), within 8 NGD (CG-2) |
| `test_en` | in | scan: the gate runs whatever `en` says. To the cell's own test pin; a DFT pin tied off at the block top |
| `gclk` | out | the macros' clock |

It is the ICG and nothing else, so it needs no proofs of its own:
`check-ctech.sh`'s glitch checks are the cell's. Its enable's DCGE, the
share of its delivered edges on which a macro it clocks has work, is held
in the idle, medium and high scenarios by `check-cg` to a floor by its
fanout k: 75 - 25 (k - 1) / 7 percent up to k = 8, `CCV_DCGE_ARRAY_MIN_PCT`
= 50 from there (DA 2026-11-28, TI-615; MACRO-4 in
`docs/rtl-coding-style.md`). `check-cg` also fails a gate closed on an edge a macro needs.

## Proved: the gate, as it switches

`tools/check-formal.sh` proves `ccv_common_clk`, with the simulation view of its
ICG, on Yosys's multiclock model. There `clk` is an input and each phase lasts
one global step or two (F-21), so the latch and the AND are modelled as they
switch. The cycle model runs with thresholds 3/5 and at the reset values 8/16.
The clean-clock and Q-33 proofs leave the thresholds free: any value, changing
at any time. The episode proof leaves them free as CSRs, moving as flops do,
and holds the gate to its promise wherever a threshold held through the run.
Every proof starts from arbitrary flop contents with the first cycle in reset.

| Property | Stimulus | Fails on |
|---|---|---|
| the gated clock is clean: high only while clk is, rising and falling only with it | every input free at every step | an ICG with no latch; a latch open in the high phase |
| `edge_decides`: the edge that ends a cycle reaches the block exactly when `gated` was low | inputs move as flops on clk | |
| `spec`: `gated` equals a model built from input histories (shift registers, not the gate's counters) | as above | hysteresis one short; the wake back on the enable path, unregistered |
| `wake_second_edge`, `wake_hold`, `override_opens`, `reset_opens`, `te_opens` | as above | the wake a cycle later still; reset left off the enable |
| `episode`: wherever each threshold held one value through the current run, `gated` is what that value gives, against a model of run lengths | thresholds free, as CSRs | a threshold sampled only in reset; a count that wraps at the largest threshold |
| `wake_keeps_rx`: running from `CCV_WAKE_LAT` through `CCV_WAKE_LAT` + 2 cycles after any wake (`RX_HOLD` 2) | `ccv_common_chk_wake`, the sender's half assumed | a wake hold one short (`CCV_WAKE_LAT`) |
| `q33_valid_meets_clock`: no contract-keeping valid arrives on a withheld edge | as above | |
| `q33_lead_payload`: a valid at T + `CCV_WAKE_LAT` has its payload, a cycle later, land on a delivered edge | as above | the old hold, `CCV_WAKE_LAT` − 1 |
| witnesses: the gate closes; a valid is captured right after a sleep | | |

## Decided, and open

- **Q-46** (scheduled after Stage 4): `te` joins the TAP and scan fabrics.
- **Q-47** (closed): override and thresholds are CSRs; the gate takes them as inputs.
- **Q-59** (scheduled): the CSR fabric. Written only while blocks are idle,
  on a divided clock, with no write-to-use latency promised.
- **Q-48** (scheduled after Stage 4): the process, and so the target library.
- **Q-49** (closed): the wake is registered inside the gate.
