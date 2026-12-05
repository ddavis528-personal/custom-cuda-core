# RAU module split: WI's draft for WA (re:WI-43)

**Superseded.** WA's partition is in the RAU tab, "RTL partition (Phase 2)"
(rev 158, from WA-33 and its rulings): four modules, `rau_intake`,
`rau_admit`, `rau_ctx` (with demotion, the fallback and the migration
sequencer folded in) and `rau_kill` (with the CSRs). The RTL is built from
the tab. This draft stays as the review's record.

A draft for WA to correct, not a partition. WA writes the partition, the
per-module stage tables and the port budgets into the RAU tab (re:WI-43
(1)); the RTL starts from those, module by module. The state below is the
model's (`sim/rau/rau_core.h`) mapped onto the tab's Structures; flop counts
are the tab's where it gives one, otherwise WI's count from the model.

Drafted against WA's three constraints:

- **C-a.** No logic in the parent between children. Each shared output
  channel's arbitration sits in the one module that owns that channel's flops.
- **C-b.** Each output channel has exactly one owning module, and RAU drives
  it from that module's flops.
- **C-c.** C13's two-stage pick and C7's finder sit in the admission search,
  which reads only the maps' registered copies.

The CCV rules that shape it: nothing combinational from a module input to an
output (feedthrough), every enable from the module's own flops (CG-5), and
12 NGD a side per port unless a `<module>.ngd.json` says otherwise.

## 1. The modules

| # | Module | Holds (model state) | Owns (outputs) | Flops (approx.) |
|---|---|---|---|---|
| 1 | `rau_intake`: intake and grid table | grid table control and payload, grid staging, grid order, intake's pending event, cfg's latched image | `ccv_rau_cru_grid_evt`; the cfg and grid credits | 840 + 3,584 + 8 + 28 + ~80 |
| 2 | `rau_admit`: admission search and CTA table | CTA table, CTA age matrix, barrier map, zero FIFO, the search (cycle count, `res_free`, `search_failed`, found context mask, run, SPM base), per-slot pend bits (cfg, SYU free, zero, drained) | `ccv_rau_spm_zero`; `ccv_rau_miu_cta`? (see 3) | 664 + 64 + 64 + 25 + ~70 + ~40 |
| 3 | `rau_ctx`: context and tier-1 maps, ready order, ooe_alloc arbiter | context table, tier-1 map with rank and the fallback reservation, ready order, unexited count, per-context pend bits (free, activate, bind, dir0), the free-slot order | `ccv_rau_ooe_alloc`, `ccv_rau_fet_launch`, `ccv_rau_syu_alloc` (proposal B, section 3) | 672 + 35 + 166 + 6 + 128 |
| 4 | `rau_demote`: demotion and fallback | last status (the trigger), the fallback count, fired flag, first waiter and its reservation request, the forced-demotion set (knob only) | `ccv_rau_ooe_demote` | ~40 + 16 + 8 |
| 5 | `rau_mig`: migration sequencer | place map (free bitmap 31, reserved count 5), migration count 3, the direction-1 command staged for t + 1, the direction-0 pend per context (or in 3; see section 4), the A6 credit reservation | `ccv_rau_rcu_mig`, `ccv_rau_fet_mig`, `ccv_rau_pca_mig` (sent together) | 36 + 3 + ~15 + ~10 |
| 6 | `rau_kill`: kill fabric | kill state (81), fault identity (51), pending host kills and fault, watchdog | kill valid, mask and epoch | 132 |
| 7 | `rau_csr`: CSRs and counters | the 19 counters of 0x40-0x88 (32-bit, saturating), `kill_limit`, the sticky kill status (written by 6), the snapshot read path | nothing on a channel; the CSR port, which stays tied idle until Q-59 | 608 + 16 + 10 |

The parent (`rau`) only connects them. Each module returns the credits of
the channels it receives; RAU receives only from its own neighbours:

- **cfg and grid** go to 1.
- **status** goes to 4.
- **drained** goes to 5, which binds the place, and to 3, which handles
  the context state.
- **PCA done** goes to 5.
- **SYU and MIU readies** go to 3.
- **`zero_done` and the drain level** go to 2.
- **The kill acks** go to 6.

An input that two modules read fans out at the parent: a wire, which C-a
allows.

## 2. Depths from WI-37 (check-ngd's timing, fanout included)

| Structure | Module | Depth | Note |
|---|---|---|---|
| C7 run-finder (first fit, n of 64) | 2 | 23.2 | one search cycle |
| C13 context pick (lowest n of 32) | 2 | 14.8 + 23.3 | two search cycles, k and k + 1 (k + 2 <= search length) |
| Grid payload read | 1 → 3 | 4.6 | with the grid one-hot flopped a cycle ahead in 1; 29.8 without |
| SPM search (one candidate a cycle, 8 intervals) | 2 | 22.5 | |
| Kill mask | 6 | 19.4 | |

Timed since, the same way (`depth-est/rau_est5.sv`; logic / with fanout):

| Structure | Module | Depth | Note |
|---|---|---|---|
| ooe_alloc arbiter (4 classes, lowest of 32) | 3 | 10.3 / 12.9 | the free-slot order's picks as inputs |
| syu_alloc arbiter | 3 | 7.5 / 11.6 | |
| Free-slot order, pairwise warp_in_cta compare | 3 | 21.2 / 27.3 | over 25 |
| ... lowest context in the oldest slot | 3 | 18.8 / 22.2 | `est_slot_order3`: whole-CTA admission gives warp_in_cta in context order (`Core::admit`), so the lowest candidate context is the lowest warp_in_cta; slot membership from the CTA table's context masks |
| Demotion conditions, 31-bit place popcount | 4 | 27.9 / 28.4 | over 25 |
| ... with a kept free-place count | 4 | 9.5 / 9.5 | WI-14 (2)'s count; Phase 2 should keep it |
| Fallback count and fire compare | 4 | 9.1 / 11.7 | |
| Tier-1 rank update | 3 | 9.9 / 11.9 | |
| Ready order next state, count-compared | 3 | 29.5 / 41.1 | over 25 |
| ... with valid bits and a one-hot tail | 3 | 23.4 / 32.7 | still over 25 with fanout: the leave's 5-bit match and its any-hit drive all 32 entries (66 loads) |

**The ready order needs WA's choice.** The model reads it only at its head
(`firstWaiter`, the fallback's first waiter) and to check whether it is
empty, so a structure that yields only the oldest ready context will do.
The options:

- **(a)** a two-cycle leave: match in t, collapse in t + 1, with the head
  masked in between;
- **(b)** a 32 × 32 ready-age matrix: 1,024 flops, and the head is one AND
  per row;
- **(c)** the queue with the leave's match kept in registered copies,
  `(* keep *)`, to cut the fanout.

The two that should not move the model are (b), which is exact, and (a),
if the head is masked in the gap.

## 3. Who owns the shared channels (C-a, C-b): the coupled sends

The tab's Output arbitration couples channels across flows:

| Coupling | Rule |
|---|---|
| `ooe_alloc` launch → `fet_launch` | exactly one cycle later |
| `ooe_alloc` restore-allocate → the mig trio, direction 1 | one cycle later; A6 reserves the trio's credits for t + 1 |
| `ooe_alloc` restore-activate + `syu_alloc` restore | same cycle; they slip together (E6, G5, WI-6 (6)) |
| `ooe_demote` + `syu_alloc` demote | same cycle; a demote never waits (WA-10 (1)) |
| `syu_alloc` alloc + `miu_cta` | same cycle; slip together (WA-21 (b)) |

Two channels that must leave in the same cycle and slip together need one
arbiter that sees both, so either one module owns both, or a grant crosses
a port. A grant computed from another module's request and returned to it
is a feedthrough, which C-a forbids. So the same-cycle pairs go to one owner:

- **Proposal B (WI recommends):** 3 owns `ooe_alloc`, `fet_launch` and
  `syu_alloc`, and 2 owns `miu_cta`.
  - 3 already decides three of `ooe_alloc`'s four senders: free,
    restore-activate, and the free-slot order's launch and
    restore-allocate. It also decides `syu_alloc` restore.
  - The other `syu_alloc` senders come in as requests from their owners'
    flops: demote from 4, free from 2's retire, alloc from 2's admission.
  - The cost is the alloc/`miu_cta` pair. 3 grants the alloc only when
    2's registered "admission pending" is set and `miu_cta`'s credit is in.
    2 then drives `miu_cta` from its own flops in the cycle 3's
    `syu_alloc` goes, using the same registered conditions.
  - The condition is that 2 can compute the same grant from registered
    state alone. Today that's possible: the alloc loses only to demote,
    free and restore, and each is decided from registered state.
    Otherwise `miu_cta` also moves to 3, with the slot's SPM interval and
    the grid payload as data inputs.
- **Proposal A:** a dedicated output module owning `ooe_alloc`,
  `syu_alloc`, `miu_cta`, `fet_launch` and `ooe_demote`, with every
  decision as a registered request. It is cleaner but makes every pending
  bit a crossing, and it is the eighth module WA's list does not have.
- **`fet_launch`'s payload:** the 64-bit fields come from 1's payload
  through the one-hot 1 flops a cycle ahead (WI-37: 4.6 NGD). 3 names the
  launching slot's grid when it picks, so the one-hot crosses as a
  registered request. 1's output then runs from 1's own flops, with no
  feedthrough.

## 4. The question WA must rule on: send effects that land in another module

In the model, a send's side effects are applied at the send (`post_`), and
several land in state another module would hold. Across a port they can
arrive only from the sender's flops, so a cycle after the send, unless the
state moves with the sender. The send effects that cross modules:

| Send (owner) | Effect | Lands in | Tab's timing |
|---|---|---|---|
| `syu_alloc` free (3) | barrier run returns; resource-free event (C8) | 2 | at the free's send (H4) |
| `ooe_alloc` free of an exit (3) | context freed; resource-free | 3, 2 | at the send (H1, C8) |
| `ooe_alloc` free of PARKING (3) | tier-1 release, migration count falls, PARKED joins the ready order | 3, 5 | at the send (F6, G3) |
| restore-activate (3) | rank, place freed, migration count falls | 3, 5 | at the send |
| `ooe_demote` (4) | place reserved, migration count rises, the fallback's reservation set | 5, 3 | at the send (K4) |
| `syu_alloc` alloc (3, B) | slot's cfg sent | 2 | at the send |
| `spm_zero` (2) | zero FIFO entry | 2 | own |
| the kill's start (6) | grid order emptied or entries dropped, every flow stops | 1, 2, 3, 4, 5 | the cycle the kill registers (I7) |

So either:

- **(i)** each crossing effect arrives a cycle late, as the sender's flopped
  "sent" bit, and the tab names those timings (PF-58 and C8's resource-free
  wake move by a cycle); or
- **(ii)** the state that a send writes moves into the sender's module:
  - the barrier map and C8's flag into 3, which breaks C-c, since the
    search must read the barrier map's registered copy anyway;
  - the place map and migration count into 3 or 4;
  - and so on.

WI leans to (i) for barrier/SPM/resource-free (C-c already wants registered
copies in 2), and (ii) for the place map and the migration count. Under
(ii), 5 would hold only the trio, its staging and the direction-0 pend, and
the place map and count would sit in 3, whose free and activate write them.
Then 4's demote writes them through a request, which is one more crossing.
WA's call; the model takes whichever WA rules as a fixed one-cycle delay per
effect, and the cycle report reruns.

The kill: 6 broadcasts its registered state (kill running, kind, mask,
pending host kills by grid entry) to every module, and each module applies
its own part at the edge the kill registers. Everything 6 drives starts at
its flops, so there is no crossing problem beyond the 32-bit mask's fanout.

## 5. Clock gating and the check-cg units (WA re:WI-43 (2))

There is no block idle level or idle event. Each module's `cg-units.json`
bench is driven by port-trace windows:

- **idle:** a window with no grid open and no slot live;
- **medium:** vadd, steady and single-grid;
- **high:** swap under `CCV_RAU_DEMOTE=mlc`, migration-heavy.

The big gating candidates:

- 1's payload (3,584 flops, written per beat);
- 2's CTA table (per admission or retire);
- 3's context table (per state change);
- 7's counters (per event, saturating).

## 6. What WI does next

1. The ready order's structure, once WA picks (section 2).
2. Fold in WA's corrections, then start the RTL from WA's partition,
   module by module.
