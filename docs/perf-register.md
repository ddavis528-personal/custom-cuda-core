# Performance-feature register

A first-pass choice that is simpler, and a known alternative that costs more
and is expected to perform better. Every entry is deferred, not rejected. It
names the measurement that says when it is worth building, so the decision
can come from data rather than memory.

IDs run PF-1 upward and are never reused, as in
[`open-items.md`](open-items.md). An entry moves to **adopted** with the
commit that builds it, or to **dropped** with its reason. It is never
deleted. Any block may add entries. Each counter named below is one the
block's model already reports (for OOE, `CCV_OOE_STATS`; see
[`ooe-model.md`](ooe-model.md)), or the entry says it is still to be added.

PF-1 to PF-29 are OOE's, from a scan of the Stage 4 decisions, the
model's decisions 1 to 11 ([`ooe-model.md`](ooe-model.md)) and the
interface review rows. From PF-30 the top-level architect (AR) adds
entries from the cross-agent register and the compiler's measurements. Each entry gives the current choice, the
alternative, what the alternative costs, and the signal that would justify
it.

## Testbench re-baseline (2026-11-24)

TI's b780f324 changed the stub memory behind MLC (AR 410, AR 412, DA
2026-11-23): the slow regions end at 1 MiB (from 4 GB), and the default
latency is 20 cycles drawn per request from 15 to 25 by a seeded generator
(`CCV_TB_SEED`, default 1; `CCV_TB_JITTER`, default 5), where it was a
fixed 10. RH re-ran this register's standard recipe (-priv, parameter
defaults, `CCV_FET_PERFECT=1 CCV_MLC_WARM=1 CCV_DCU_SETS=128
CCV_DCU_WAYS=8`, as AR rev 360's runs) at 4e3dda64 (before) and 77f7849e
(after). All 49 runs are exact.

| Workload | Before (fixed 10) | After, seed 1 | Seeds 1-3 | Jitter 0 (fixed 20) |
|---|---|---|---|---|
| S1 (sweep.sh's ten kernels) | 1,640 | 1,640 | 1,640 all | |
| coremark32 -priv | 1,177,935 | 1,177,935 | 1,177,935 all | |
| coremark128 -priv | 1,977,489 | 1,978,481 (+0.050%) | +0.050% to +0.141% | 1,978,700 (+0.061%) |

- **The figures in this register stand.** With MLC warm, S1 and
  coremark32 never pay the stub's latency, and coremark128 pays it only on
  the few accesses that miss MLC (page walks among them). So the slow
  region that reached 0xC0000 and above from 2026-11-13 did not touch the
  entries measured under this recipe (AR 411 (2) is corrected by AR 418).
  It did move default-run kernels, which start cold: localsp, privwin,
  slotform and waypred fall 80 to 89% (TI-553).
- **Seed noise:** coremark128's seed-to-seed spread is 0.091% of its
  cycles, the same size as the 10-to-20 mean shift. S1 does not move with
  the seed. A comparison takes both sides on the same seed, and a delta
  within 0.5% is confirmed on two more seeds (AR 412 (1)).
- **What this recipe cannot see:** DRAM latency and read-path depth. Those
  are the swap class (vadd6 at 1,000 cycles) and the read class (PF-54).

## Summary

| ID | Feature | Area | Status |
|---|---|---|---|
| PF-1 | Kill a squashed op's write-back in flight | recovery | deferred |
| PF-2 | Cancel squashed memops at MIU | recovery | deferred |
| PF-3 | Free a load's RS entry at issue | scheduler | deferred |
| PF-4 | Speculative memop issue on unconfirmed addresses | scheduler | deferred (Q22) |
| PF-5 | Split store address from store data | scheduler, MIU | deferred |
| PF-6 | Memory disambiguation: loads pass older stores | scheduler, MIU | deferred |
| PF-7 | Store-to-load forwarding | MIU | deferred |
| PF-8 | Early L1 hit/miss indication | MIU, scheduler | deferred (doc: performance item) |
| PF-9 | L1 hit/miss predictor gating speculative wake | scheduler | deferred |
| PF-10 | A second speculative wake at an MLC-hit contract | MIU, scheduler | deferred |
| PF-11 | Completion sent in time with the data, not before it | MIU | deferred |
| PF-12 | More bypass paths between groups | LANE, RCU, scheduler | deferred |
| PF-13 | Non-contiguous squash (stream tags) | recovery | deferred (doc: rejected for now) |
| PF-14 | Younger non-memory ops pass a barrier wait | rename | deferred (doc; converged waits only since TI-40) |
| PF-15 | `chwidth` without serialising rename | rename | deferred again (DA tab rev 93): the drain stays; trigger 5% `hold.chwidth` on converged narrow code |
| PF-16 | More than one redirect a cycle | recovery | deferred (A-6) |
| PF-17 | More branch checkpoints per warp | recovery, FET | deferred (AR-24: none at four warps; -4.2% at one warp, a single-thread trade for AR-20) |
| PF-18 | A masked load merged without a copy-only op | issue, RCU, MIU | deferred (A-38) |
| PF-19 | Criticality-aware select | scheduler | deferred |
| PF-20 | Rename in the cycle a uop arrives | front end | deferred |
| PF-21 | Dynamic per-warp RS and decode-queue limits | scheduler | deferred |
| PF-22 | Retire wider than two per ROB | retire | deferred (sweep: not worth it now) |
| PF-23 | Demotion abandons outstanding loads | demotion | deferred |
| PF-24 | Divergent branch prediction | FET | deferred (doc); carried by PF-72 |
| PF-25 | Predicate renaming in place of the fixed-window holds | rename | adopted (OI-3) |
| PF-26 | Co-issue lane ops whose lane masks are disjoint | scheduler, RCU | deferred |
| PF-27 | Fold section alignment into the producing op | rename, RCU, bypass | dropped (DA's revised OI-30) |
| PF-28 | Loads pass older loads | scheduler, MIU | deferred (DA's response OA-13) |
| PF-29 | Narrow co-issue within one warp | rename, compiler | deferred (DA's response OI-35; OA-19 (b)) |
| PF-30 | 4-bit work at 8x: nibble sub-sections | LANE, RCU, rename, scheduler | deferred (DA's response OI-29) |
| PF-31 | A warp-uniform register file and scalar datapath | ISA, RCU, rename, compiler | deferred (CP-7, compiler F-106) |
| PF-32 | Branch resolution fed by a lane compare at the bypass point | LANE, RCU, scheduler | deferred (S1 traces) |
| PF-33 | Fewer block crossings on the L1-hit path | MIU, DCU, RCU, partitioning | deferred (S1 traces; Q-18) |
| PF-34 | Same-address combining for atomics, built from lane adds | LANE, RCU, MIU, ISA | deferred (IS-14; DA's response AR-21) |
| PF-35 | A one-instruction warp reduction in RCU | ISA, RCU, compiler | deferred (IS-14) |
| PF-36 | Return-address prediction for `ret` | FET | decided by DA rev 160 unless FA removes ret's stop otherwise: no fetch stall for want of a target (AR 604) |
| PF-37 | Merge masked lanes at write-back in RCU | RCU, LANE, interfaces | deferred (OA's response IS-10) |
| PF-38 | The aligned-half fallback pick | scheduler | deferred (over the select stage) |
| PF-39 | An early MLC-miss notice for demotion | MLC, DCU, MIU, OOE, RAU | deferred (TI-24 (5)) |
| PF-40 | Pack a parked warp's rows: keep sharing, elide zero rows | OOE, RCU, PCA | deferred (TI-25, closed at OA's rev 165) |
| PF-41 | Restore a parked warp before it is ready, into an idle slot | RAU | deferred (TI-21; OI's rev 155) |
| PF-42 | Store-to-load forwarding within a warp | MIU | deferred (TI-27 (d); TI-36) |
| PF-43 | Carry a per-lane base in a field the memop does not use | RCU, MIU, OOE | deferred (measured: the field stays; TI-32) |
| PF-44 | Fetch past a converged barrier wait | FET, OOE | adopted by decision (DA, TI-40), bounded by credits and r = 2 (DA, TI-46), not yet built |
| PF-45 | Self-timed completion for done-free lane ops | OOE, RCU | deferred (measured: -1.0% single-thread; OA's rev 246) |
| PF-46 | Interleaved per-thread memory: a window MIU swizzles | ISA, MIU, OOE, compiler | adopted (DA, 2026-10-26: option W; 2026-10-30: IS-25), built in the skeleton (TI, 5fe7177) |
| PF-47 | RCU's issue-to-address time from 5 to 1 or 2 | RCU, MIU | adopted at 1 (RA-31, AR rev 266), still 1 under RI-11, whose cycle is a link term (AR rev 300); landed in bd1cc5a2 (TI rev 439, RA rev 145 confirming the RTL), re-booked on the stubs (AR rev 355); 2 if RCU's M1 misses |
| PF-48 | End-to-end parity on register state | RCU, LANE, MIU, PCA, OOE | deferred (DA, 2026-11-02) |
| PF-49 | A latch-based physical register file | RCU | deferred (DA, 2026-11-02) |
| PF-50 | Packed contiguous lanes for narrow ops | OOE, LANE, RCU, MIU, schema | deferred (DA, 2026-11-03) |
| PF-51 | L1 hit latency that follows the configured L1 size | DCU, MIU, OOE, params | deferred (DA, 2026-11-15) |
| PF-52 | An L1 hit at 7 by reading every way in parallel | DCU, MIU, params | deferred (DA rev 128, 2026-11-19); re-priced -1.5%, S1 -1.15% (MA revs 253, 261), back to Daniel (AR 441) |
| PF-53 | Rotating bank arbitration in the DCU | DCU | deferred (MA-24, 2026-11-19) |
| PF-54 | Read-path depth for a full read at the DRAM latency | MIU, DCU, MLC, params | decided: B, 128 lines (DA, 2026-11-24) |
| PF-55 | In-flight memops for a line-per-memop stream at the DRAM latency | MIU, params, RAU | decided (DA rev 139, superseding revs 137-138): the light point with ROB 36 (rob_tag 8 bits), RS_RCU 30, RS_MIU 32, PHYS 192, about +11-13k flops; occmo3 demotion (CCV_P_RAU_MO_THRESH 3, OA 582); 31 PCA places; about 4 B/cycle at 4 warps, 12-16 at large warp counts; open: ooe_rs NGD at 62 entries (OI). History: revs 137-138 had PHYS 255, 8-bit names, N-b off, about 7.7 B/cycle, about +257-279k flops with MA-53's split as flops (MA rev 312, AR 453); MI-89: no loss at the later free; OI-290 7.66-7.70, S1 unchanged; ooe_rs and free-list restructures with OA (AR 454); re-scope by warp count: under the spec's RAU the light point (ROB 36, RS_MIU 32, P192) gives 4.15 at 4 warps and 7.95 / 14.46 / 9.47 at w8 / w16 / w32, against P255's 10.25 / 13.51 / 11.91; occmo3 (occupancy or 3 memops outstanding): S1 -0.38%, 4-warp stream 4.09, w16 14.46, w32 14.51 at 31 PCA places; to Daniel with the light point in place of revs 137-138 (OI-302, AR 466) |
| PF-56 | A free slot's next occupant: launch-first, restore-first or one age order | RAU, stub | measured (OI-309, release 44b3e3bb): S1 0.00% under all three; stream and w8 unchanged; w16/w32 -2.9% to +2.0%; restore and age identical in the one-warp-a-CTA stub, so WA-3's age order is untested until WA-5 (c) admits real CTAs; open on that; AR 468 |
| PF-57 | Launch latency: beat 0 to the first fet_launch | RAU, CRU, FET | open: at most 40 cycles (WA estimates 30); WA-20 (14), AR 479 |
| PF-58 | Retire to the next admission, zeroing excluded | RAU, SPM | open: at most 64 cycles; back-to-back 128 KB CTAs logged here (WA-21 (12)); WA-20 (14), AR 479 |
| PF-59 | w8 to w32 stream bandwidth since k4 | MIU model, OOE | cause found (OI-310): MIU's safe beat, on by default since 95bba6209 though early retirement is undecided; CCV_MIU_SAFE=0 gives 12.18 / 12.29 built and 14.49 / 14.93 light at w16/w32, about 54% above the default; opt-in until Daniel picks early retirement, agreed by MA rev 384 and OA 606 (MI-118's OOE cancel is fixed; MI-120 and MA rev 387 put the whole cost on OA 528's sparing of safe loads through a demotion's discard, each holding RAU's spill one DRAM latency; AR 495 endorses MA's (P), sparing only loads OOE retired, for OA to design and price); closes when MI's default flips; DA 139 stands (its inputs ran beat off) |
| PF-60 | DCU late answers: a bounded park in place of holding the bank | DCU, MIU | decided (MA-67, AR 499-501, DI-125): park 32, fill age 4; coremark128 +0.10% against park 0 (16,565 vs 16,548); S1 0.00% (MI-137: 15,596 cycles in every arm; DI-126: the 71 kernels at W_f 4 park nothing, 0 CHECKs) |
| PF-61 | A barrier arrival's release: a fence that waits only for the CTA's own stores, at their bank | MIU, DCU, OOE | open, not priced: the full-drain fence costs barrier kernels +0.66% to +2.55%, S1 +0.00% (MA-68 (5)); Daniel accepted it and asked for this entry (IS re:AR-505, O-95); MA prices the cheaper fence when asked |
| PF-62 | A hardware prefetcher for MIU/DCU, with software-configurable knobs for post-silicon tuning | MIU, DCU, MLC, CRU | decided (DA rev 144): adopted, enabled at reset; MA-71 closed (MA rev 534): on MI's MIU fix S1 -2.18%, stream -37/-65/-68% at latency 20/300/1000, gemv-128 +1.4% at 1000 the one cost; signed off on the model, DI flips the model default, RTL is DI's next |
| PF-63 | A timed wait ("nanowait"): a warp parks at fetch until a deadline, a hint that may wake early | FET, SYU, OOE, CRU, RAU, DEC, ISA | decided (DA, 2026-12-15): build now; path settled (AR 517 on TI-797; OA 665-666: trigger WAIT, S1 0 structural); ISA O-97 (nanowait, Format E 00101, relative count; AR 522: CRU adds its counter, mwait rs=0 sends CCV_MWAIT_BOUND); spec text in the SYU tab; TI-802 builds |
| PF-64 | A monitored wait (MWAIT style): a warp arms a line, then parks until a store, probe or eviction touches it, or a deadline | DCU, MIU, SYU, FET, OOE, RAU, ISA | decided (DA, 2026-12-15): build now; MA placed and priced it (MA 553-554), AR 517 accepted; ISA O-97 (monitor 00110, mwait 00111); spec text in the SYU tab; TI-802 builds |
| PF-65 | A cycle counter: a free-running 64-bit count in CRU, read as `%clock`/`%clock64`/`%globaltimer` | CRU, DEC, OOE, ISA | decided (DA, 2026-12-15): build now, PF-63 needs it; CSRs in Q-59 (TI-794, settled AR 521: COUNTER_LO/HI 0x88/0x8C); ISA O-97 srd 4-7 %clock, %clock_hi, %globaltimer, %globaltimer_hi; TI-802 builds |
| PF-66 | A host completion interrupt: CRU raises a line on a grid event, with mask and pending CSRs | CRU, top | decided (DA rev 146, 2026-12-15): build, CRU only, about 24 flops, ungated allowed (a cg-waiver if over the allowance); TI builds (TI-794); mask and pending CSRs in Q-59 |
| PF-67 | Hardware spin-loop detection: fetch sees a tight backward loop whose loads see no new writes, and throttles or demotes the warp | FET, OOE, DCU, RAU | open, deferred (DA, 2026-12-15: on the register for general-purpose code) |
| PF-68 | CPU-style interrupts and traps: timer preemption and faults that trap to a handler, in place of kill and latch | OOE, RAU, FET, CRU, MLC, ISA | open, deferred (DA, 2026-12-15: on the register for general-purpose code) |
| PF-69 | A second lane issue port: full-width lane ops of different bypass groups co-issue | OOE, RCU, LANE, params | open, deferred (Daniel, 2026-12-16: gains small without new LANE logic) |
| PF-70 | MIU cap 2's slot binding: win back S1's +0.43% and the room's cm128 cost | MIU | open, high priority (Daniel, 2026-12-23): cap 2 taken at S1 +0.43% to move forward; fix with the other perf priorities once block construction is complete (MA 702) |
| PF-71 | Dynamic branch prediction past BTFN: direction tables, history, a loop predictor and indirect targets | FET, OOE | decided (Daniel, DA rev 160, 2026-12-24): build; each performance bench meets its own warm predict-correct floor, the best practical prediction reaches there (DA rev 168, replacing 97%; AR 613), and no fetch stall for want of a branch target (AR 604); gains past the floors are ordinary perf ideas |
| PF-72 | Prediction across the warp: a predicted taken mask, per lane or per lane group, in place of one direction per PC group | FET, DEC, OOE, schema | open (Daniel, 2026-12-24; carries PF-24): a lane split is a mispredict against each bench's floor; since DA rev 168 a rung past the floors, by the S1 bar (DA revs 160-162, 168; AR 606, 613) |
| PF-73 | Compiler optimizations across every benchmark: machine if-conversion of short branches first, then what a production -O2/-O3 compiler applies that ours does not | compiler (CP), ISA, FET | open (Daniel, DA rev 169, 2026-12-25): survey and build in order of expected cycles; floors re-base on each pin (AR 619) |
| PF-74 | Integer lane ops early: write-back at CCV_LAT_LANE - 1 and/or an integer forward point at 3, a latency per op class | LANE (RA), OOE (OA), RCU, TI | open (RA 279, Daniel's question in RA's session; AR 625): OI's upper bound first; under 0.2% S1 is dropped |

## Entries

### PF-1 Kill a squashed op's write-back in flight

- **Now:** a squashed op already issued to RCU keeps its destination
  registers and ROB slot until it lands: its done for an RCU op, its landing
  cycle for a copy-only op (model decision 6). Rename stalls if it reaches
  the held slot (`stall.rob_slot_held`). Up to `CCV_LAT_LANE` plus the done
  link, about 10 cycles at no repeaters.
- **Alternative:** a squash vector from OOE to RCU and the lanes that
  suppresses write-back and done for squashed `rob_tag`s in flight. The
  registers and slot are free in the squash cycle.
- **Cost:** a new interface, `rob_tag` matching in RCU's write-back stage
  and the lanes' result path, and a contract that a killed op produces no
  done.
- **Signal:** `squash.deferred` per mispredict, and `stall.rob_slot_held`.
  Worth it if held slots stall rename after a measurable share of
  mispredicts, or held registers press the floor (`stall.gpr_floor`).

### PF-2 Cancel squashed memops at MIU

- **Now:** a squashed load or store already at MIU holds its registers and
  `rob_tag` until MIU completes it (A-41, V-22). Recovery then depends on
  memory latency.
- **Alternative:** a cancel to MIU. A pending miss is dropped, or its
  completion answered at once without data.
- **Cost:** MIU must recall work in flight (DCU, MLC, a page walk). It must
  still give exactly one completion per accepted memop (V-43).
- **Signal:** `squash.deferred` on memops and the cycles they hold (to add:
  a histogram). The same cost reappears in demotion and kill drains
  (PF-23).

### PF-3 Free a load's RS entry at issue

- **Now:** an RS entry with a destination stays until its result confirms,
  because the matrix column is how dependants wake (decision 4). A missing
  load holds an MIU-class entry until its fill.
- **Alternative:** free it at issue, and wake its dependants from a small
  load-completion table that broadcasts the destination, or from per-register
  ready bits set at the fill.
- **Cost:** a second wake path into the ready logic, and a tag compare for
  late wakes. That is the CAM the matrix was chosen to avoid (Q31), here
  only for loads.
- **Signal:** `stall.rs_full.miu` under misses. In the synthetic sweep, MIU
  RS 15 → 8 costs 11%.

### PF-4 Speculative memop issue on unconfirmed addresses

- **Now:** a memop issues only when its sources are confirmed (Q22, V-17).
- **Alternative:** issue on woken sources, and recall from MIU on a cancel.
- **Cost:** a recall path into MIU for TLB walks, misses and faults on a
  garbage address.
- **Signal:** `memop.held_unconfirmed`, the counterfactual the doc defined.
  The doc also wants it recorded with whether the sources later confirmed
  without a cancel (to add).

### PF-5 Split store address from store data

- **Now:** a store is one memop entry. It waits for its data sources as
  well as its address sources, and holds every younger memop of its warp
  behind it (decision 2).
- **Alternative:** separate address and data issue (STA/STD). The address
  goes as soon as it confirms; the data joins at MIU before commit.
- **Cost:** two RS entries per store, a data channel or data-only message
  into MIU, and pairing in MIU.
- **Signal:** cycles a younger load waits behind a store whose address
  confirmed and data did not (to add).

### PF-6 Memory disambiguation: loads pass older stores

- **Now:** memops issue in program order per warp, load behind load as well
  as load behind store. MIU orders memory, and OOE does no disambiguation
  (decision 2). OA ratified this as a conservative first-build choice and
  asked for it here (OA's response to OI-15).
- **Alternative:** a younger load issues past older loads freely, and past
  an older store whose address is unknown with a violation check and
  replay, or a store-set style predictor.
- **Cost:** an address compare against older stores, an ordering-violation
  replay or squash, and a predictor.
- **Signal:** cycles ready loads wait on older unissued memops (to add:
  `hold.memop_order`).

### PF-7 Store-to-load forwarding

- **Now:** the S1 MIU refuses a load overlapping an uncommitted store, and
  nothing forwards.
- **Alternative:** forward committed-but-unwritten and retired store data to
  younger loads.
- **Cost:** MIU's store buffer becomes searchable.
- **Signal:** a corpus kernel with store-then-load to one line. None today.
  MIU's session owns it.

### PF-8 Early L1 hit/miss indication

- **Now:** the absence of a hit completion at `CCV_LAT_L1_CMPL` is the miss
  (A-46, A-54). The cancel shadow runs from `CCV_LAT_L1_WAKE` to
  `CCV_LAT_L1_CMPL`.
- **Alternative:** an early miss signal from DCU's tag compare, sent before
  the data. Fewer dependants issue in the shadow.
- **Cost:** a channel or field from MIU, and its own latency contract.
- **Signal:** `cancel.replay` per miss and `cancel_depth`. The doc named it
  as a performance item for the MIU session.

### PF-9 L1 hit/miss predictor gating speculative wake

- **Now:** every L1-contracted global load wakes its dependants
  speculatively.
- **Alternative:** a per-PC or per-warp predictor. A load predicted to miss
  wakes on its completion and spends no issue slots on replays.
- **Cost:** a small table indexed at rename, and a mispredicted hit becomes
  a missed early wake.
- **Signal:** `cancel.replay` against issue utilisation (`issue_per_cycle`).
  Worth it when replays take a measurable share of issue slots.

### PF-10 A second speculative wake at an MLC-hit contract

- **Now:** past L1, nothing is contracted, and dependants wake on the
  completion (A-46).
- **Alternative:** contract an MLC hit's latency too. A missed L1 load wakes
  its dependants again at the MLC-hit time, cancelling on an MLC miss.
- **Cost:** a second contract for MIU and MLC, and a second cancel shadow.
- **Signal:** the distribution of past-L1 completion latencies (to add) and
  `load.past_l1`. Worth it if most past-L1 loads hit the MLC at a tight
  latency.

### PF-11 Completion sent in time with the data, not before it

- **Now:** OOE wakes a past-L1 load's dependants `cmpl_wake_delay` cycles
  after its completion lands. That delay is how much later the data reaches
  RCU than the completion reaches OOE (decision 11).
- **Alternative:** MIU sends the completion with that lead already
  subtracted, or later, so the delay is zero. Or the data link is placed so
  it never trails.
- **Cost:** a floorplan or MIU timing choice, with no logic in OOE.
- **Signal:** a non-zero derived delay in the design's own `links.json`.

### PF-12 More bypass paths between groups

- **Now:** lane integer and FP results bypass inside the lane at
  `CCV_LAT_LANE_BYP` (A-59), with penalties set by bypass group: 0 within
  a group, 2 between integer and FP (DA's responses OA-4). SFU has no
  bypass point until a `CCV_LAT_SFU_BYP` exists (OA's response OI-16), so
  its dependants wait the full `CCV_LAT_SFU`. RCU-only, warp-collective,
  predicate and memop-address consumers take no bypass (V-48). See
  "Bypass groups" in [`ooe-model.md`](ooe-model.md). (Updated 2026-10-19
  by AR: this line said only ALU to ALU bypassed, which predates OA-4.)
- **Alternative:** bypass networks between more pairs: RCU-only results to
  the lanes, SFU to SFU, results to RCU's address path for memops.
- **Cost:** wires and muxes per pair, and one more wake vector per distinct
  offset in the scheduler. An SFU bypass point also widens the lane's
  bypass select: `CCV_P_W_LANE_BYP_AGE` is derived from the lane window
  alone, and must then take the widest window over producer groups, or
  RCU cannot name an SFU producer (AR's response TI-8).
- **Signal:** per pair, the dependants that waited a full latency where a
  bypass would have woken them earlier (to add: a counter per producer unit
  and consumer group).

### PF-13 Non-contiguous squash (stream tags)

- **Now:** squash is contiguous in ROB order. Correct work from other PC
  groups is squashed and refetched (A-31).
- **Alternative:** stream-tagged squash that kills only the mispredicted
  group's descendants.
- **Cost:** tag exhaustion and lineage tracking through merges (the doc's
  reasons). The doc rejected it for the first build.
- **Signal:** `squash.cross_group`, the doc's own event. It needs divergent
  kernels, which no S1 kernel has yet.

### PF-14 Younger non-memory ops pass a barrier wait

- **Now:** the barrier wait holds the warp's rename until release
  (`hold.barrier`). The doc deferred the relaxation.
- **Alternative:** younger non-memory ops rename and execute past the wait.
- **Cost:** memops must still hold, and demotion while waiting gets harder.
- **Signal:** `hold.barrier` on short waits. A long wait demotes anyway.
- **Since TI-40 (2026-10-23):** only a converged warp's wait holds rename.
  A diverged warp parks at fetch, per lane.

### PF-15 `chwidth` without serialising rename

- **Now:** a `chwidth` change holds the warp's younger uops at rename until
  it retires (`hold.chwidth`).
- **Alternative:** carry the speculative `chwidth` with each uop, or rename
  it like a register, and recover it on a squash.
- **Cost:** a speculative copy per checkpoint, and the dispatch-stage checks
  (F-WIDTH, F-FORMAT) must read speculative state.
- **Signal:** `hold.chwidth`. The doc expects these changes mostly at kernel
  entry, so it should stay small.
- **Design of record** (OA-16, deferred by DA's response of 2026-10-09):
  - the width lives in the RAT entry beside row and position: 2 bits per
    entry, 32 per checkpoint;
  - a narrowing `chwidth` renames in place: same row, the low section or
    half of the old set, the new width, with the vacated sections freed
    at retire;
  - every widening, 4 to 8 included, is a lane op that writes the
    zero-extended value, which is what keeps O-38's cleared bits true;
  - `chwidth.multi` becomes a multi-register rename, using rename
    bandwidth in proportion to its register count;
  - F-WIDTH and F-FORMAT move to rename and become speculative;
  - it needs invariant 2's mechanism clause struck (IS's response OA-16),
    and the fault model's stage table and the 4-bit decision's detection
    section rewritten.
- **Measured:** in the pinned compiler snapshot, only vadd16 and
  vadd16_loop carry `chwidth`, one `chwidth.multi` each at kernel entry,
  and none inside a loop. So the hold costs one drain per narrow kernel
  (OI's response OA-16).
- **Trigger:** a corpus kernel that widens inside a loop (asked of CP).
- **Trigger met (TI's rev 171 and OA's rev 222 on AR-24, 2026-10-24):** the
  CoreMark-derived workload at the core's pin (f99190e) issues 102,678
  `chwidth` and 5,508 `chwidth.multi` a warp at one iteration. Together
  they are 108,186 of 782,648 issue groups, 13.8%, from byte and halfword
  code inside its loops: 28% of its accesses are 1 or 2 bytes. Each one
  holds its warp's rename until it retires. Since OA's rev 222,
  `chwidth.multi` is cracked per register and holds once, after the last.
  The count makes the case; the cost does not yet. AR-24's timed run
  reports cycles held behind `chwidth` (`hold.chwidth`), and with that
  figure OA takes OA-16 back to DA.
- **Measured (AR-24, TI's rev 188, 2026-10-24):** on the same kernel at
  541a476 (767,049 issue groups, 106,359 `chwidth`), 1 lane, perfect fetch,
  cold memory, 8 checkpoints: rename is held behind a `chwidth` drain in
  5,805,773 of 6,808,297 cycles, 85.3%, about 55 cycles a `chwidth`. Without
  the hold the run is about 1.0M cycles, at most 0.77 issue groups a cycle
  against 0.11. Warm memory gives 3,728,507 cycles (0.21), because a drain
  waits for older loads too. This is the largest single loss measured on the
  core so far. O-80's sized forms and compiler F-196 remove up to about 74% of the
  `chwidth` first (TI's rev 180), so OA-16 goes to DA priced on what remains
  on CP's next export.
- **Decided (Daniel, 2026-10-24; DA's response OA-16, DA tab rev 92):**
  adopted, on OA's estimate of the residual after O-80 and compiler F-196
  (about 1.5M cycles held against about 1.0M without), ahead of the
  measured figure. The form is the design of record above. Each register's
  width lives in the RAT and its checkpoints. A narrowing renames in place,
  and a widening writes a new name on every lane (O-78), except 4 to 8.
  F-WIDTH and F-FORMAT move to rename. A `chwidth` ends its warp's rename
  group. `chwidth.multi`'s siblings lose the hold. Estimated cost: 640 to
  770 flops and about 20% more RAT read mux. OA reopens it with DA if TI's
  measured residual on CP's next export is under a quarter of the run. It
  moves to adopted with the commit that builds it.
- **Back on hold (Daniel, 2026-10-24; DA tab rev 93):** the drain stays,
  and the design of record above is kept. Compiler release 33849dd made
  `i16` illegal and every narrow access sized (O-80), so scalar code issues
  no `chwidth`. The per-lane-seed CoreMark-derived run issues 21 a warp,
  about 1,000 cycles of hold, far under the quarter-of-the-run reopen line.
  So the 1.5M-cycle residual the adoption rested on no longer exists (OA's
  rev 238, AR's rev 187). What still changes width is converged narrow
  code: 16-bit integer registers fixed at kernel entry (compiler F-200), and
  narrow FP.
- **Trigger, from now:** `hold.chwidth` reaching 5% of a run's cycles on
  converged narrow code, such as vadd16 at four warps on compiler F-200's export or
  a narrow-FP kernel. OA then brings the design back to DA with that figure.
- **Measured (AR-24, TI's rev 313, 2026-11-04):** vadd16 at four warps, one
  CTA, warm, on CP's export at e533ecd (CP-79), counted as
  `hold.registered.chwidth` (under go_static a refusal counts there, not in
  `hold.chwidth`). Both runs hold 72 warp-cycles: one `chwidth.multi` a
  warp at entry, about 18 cycles each. vadd16_loop (n = 12,288) runs 6,275
  cycles, so the hold is 0.29% of each warp's cycles (1.15% as warp-cycles
  over cycles). vadd16 (n = 128) runs 228 cycles, so it is 7.9% a warp
  (31.6% as warp-cycles over cycles). AR's reading (AR rev 283): the trigger
  is not met. The cost is a fixed 18 cycles a warp at launch, under 5% on any
  run past about 360 cycles, and OA-16's 640 to 770 flops would buy those 18
  cycles once a launch. Only the 228-cycle run crosses 5%, and only because
  it is short. With four warps the hold also bounds the cycle cost from
  above, since the other warps issue during one warp's drain. The share that
  matters is per warp, because a drain holds only its own warp's rename. The
  trigger's wording is DA's; the coremarkpl32 and coremark32 runs at one and
  four warps follow (TI, after J2).

### PF-16 More than one redirect a cycle

- **Now:** `ccv_ooe_fet_redirect` is rate 1. Simultaneous mispredicts queue
  (`stall.redirect_busy`), and epoch notices share the slot (A-6).
- **Alternative:** rate 2, or one per tier-1 slot.
- **Cost:** wires to FET, and FET applying several restores a cycle.
- **Signal:** `stall.redirect_busy` with several warps resident.

### PF-17 More branch checkpoints per warp

- **Now:** 4 per warp, in FET and in OOE's RAT checkpoints. Fetch stalls
  with all four live (`ckpt_full`, a FET counter).
- **Alternative:** more checkpoints, or checkpoints only on low-confidence
  branches with a ROB walk-back for the rest.
- **Cost:** 152 bits per RAT checkpoint plus FET's group state per
  checkpoint, and the 2-bit `checkpoint_id` grows.
- **Signal:** FET's `ckpt_full` cycles on grid-stride loops (the doc's
  sweep item).
- **Measured (AR-24, TI's rev 188, 2026-10-24):** CoreMark-derived at
  541a476, 1 lane, perfect fetch, cold memory: 6,832,792 cycles at 4
  checkpoints, 6,808,290 at 8 and 6,808,305 at 16. Fetch waits with every
  checkpoint live in about 94% of cycles at every size, and fetch-to-resolve
  per branch doubles with the count (358, 713, 1,425 cycles). The
  checkpoints are full because nothing behind them moves: rename is held
  behind `chwidth` (PF-15). No gain while that hold stands; re-measure after
  it goes.
- **Re-measured (AR-24, TI's rev 196, 2026-10-25):** at pin 7ef9292, where
  `hold.chwidth` is 0, CoreMark-derived, 1 lane, perfect fetch, warm
  memory, ROB 32: 8 checkpoints save 4.2% (1,856,696 against 1,938,449
  cycles), and 4.4% at ROB 48 or 64, while depth alone saves 0.2%. The
  three latency levers with it (L1 wake 13, lane bypass 3) add up: -15.4%
  together. Held for the 4-warp shape, since a checkpoint is FET's per-lane
  group state as well as the RAT's (OA's rev 243).
- **Four warps (AR-24, TI's rev 222, 2026-10-25):** coremark128 at 512 KiB,
  8 checkpoints take 9,133,639 cycles against 9,070,811 at 4 (+0.7%), with
  `ckpt_full` unchanged (35.0M and 35.2M warp-cycles): fetch waits behind
  the loads whatever the count. Closed at 4 for the design point (OA's rev
  258). One warp's -4.2% goes to AR-20's single-thread table.

### PF-18 A masked load merged without a copy-only op

- **Now:** a masked load issues a copy-only op beside it. That takes a
  second RCU issue slot, and the load's readers wake on the later of the
  two (A-38, `stall.copy_port`).
- **Alternative:** MIU carries the old value, or RCU merges at load
  write-back from `phys_old_dst`, as it does for predicates (A-43).
- **Cost:** a read port on the load write-back path, or 1024 bits more on
  the memop and data channels.
- **Signal:** the doc's masked-load copy-op event (`copy` coverage) and
  `stall.copy_port`.

### PF-19 Criticality-aware select

- **Now:** the MIU class first, then the RCU class. Each picks oldest
  first per warp, with a rotating warp tie-break (decision 1, Q-4).
- **Alternative:** priority for ops on a load's address chain, ops feeding
  an unresolved branch, or a warp at its RS cap.
- **Cost:** a criticality bit per RS entry, set at rename or learnt, and a
  wider select priority.
- **Signal:** `ready_not_selected` with full issue slots
  (`issue_per_cycle` at 4). There is nothing to gain while slots go unused.

### PF-20 Rename in the cycle a uop arrives

- **Now:** a uop is written into the decode queue the cycle it lands, then
  takes three rename stages and a payload stage before it is selectable
  (`rename_stages` = 3 in the model; [`ooe-model.md`](ooe-model.md)).
  (Updated 2026-10-19 by AR: this line said two cycles, which predates the
  three-stage rename.)
- **Measured (S1 traces, 2026-10-19):** on `loop`, every iteration ends in a
  redirect, and the refill from branch issue to the next issue is 15
  cycles. `rename_stages` = 1 takes the kernel from 2,736 to 2,536 cycles
  (7%). FET is a stub that predicts not-taken, so the mispredict rate is
  pessimistic, but the per-redirect cost is the model's.
- **Alternative:** bypass an empty decode queue straight into rename, and
  select an entry with no producers the cycle it renames.
- **Cost:** a longer rename path, and a select input from the rename
  stage.
- **Signal:** front-end-bound kernels, where the decode queue is often empty
  and `issue_per_cycle` low after redirects. Mispredict recovery pays the
  two cycles every time. Measured with slice 4's go (`take_young` 0,
  `fits_stale` 6; OA's response OI-45, rev 158): loop is 100 cycles longer
  over its 99 redirects (2,736 to 2,836, +3.7%), one cycle a redirect, while
  the synthetic sweep moves by about nothing.
- **Build:** the refill fast path: take a uop that arrives into an empty
  slot at once, and re-check its fits in Rename 1, a failing tail waiting
  in the skid (OA's (a2); `fits_stale` 2 models it).

### PF-21 Dynamic per-warp RS and decode-queue limits

- **Now:** static caps, a knob with no parameter yet (`rs_warp_cap`,
  `decq_warp_max`).
- **Alternative:** caps that adapt to stalls, tightening on a warp blocked
  on a miss and loosening when others idle.
- **Cost:** a small controller per warp.
- **Signal:** `stall.rs_warp_cap` with other warps idle. The sweep shows any
  static cap under the class size costs throughput when warps rarely stall.

### PF-22 Retire wider than two per ROB

- **Now:** 2 per ROB per cycle, 8 across the four ROBs.
- **Alternative:** 4 per ROB.
- **Signal:** `retire_per_cycle`. The synthetic sweep says 4 buys about 1%,
  so this is recorded only to keep the measurement.

### PF-23 Demotion abandons outstanding loads

- **Now:** demotion and kill wait for every outstanding memop of the warp
  before `drained` or `kill_ack` (V-26, V-28).
- **Alternative:** abandon pending loads (PF-2's cancel), so a warp demoted
  for a long MLC miss leaves at once. That is often exactly why it was
  demoted.
- **Cost:** PF-2's MIU recall.
- **Signal:** cycles from demote to drained (to add), on MLC-miss demotions.

### PF-24 Divergent branch prediction

- **Now:** FET predicts uniformly. A divergent outcome is a mispredict, and
  the whole warp redirects.
- **Alternative:** predict the taken mask (the doc's FET item).
- **Signal:** mispredicts whose outcome was divergent (to add, in FET or
  from `branch_mask` here).
- **Carried by PF-72** (2026-12-24), which opens it as a full entry.

### PF-25 Predicate renaming in place of the fixed-window holds

- **Now:** S1 mode only. Predicates sit at fixed windows, and OOE orders
  writes behind older readers and writers (`hold.pred_window`).
- **Alternative:** the design's own predicate renaming (Q-21, A-39), which
  the model already has.
- **Status:** adopted. TI-1 (A-75) brought the renamed predicate sources
  and OI-3 the predicate-map hook, so the kernels run renamed by default
  ([`ooe-model.md`](ooe-model.md), "S1 modes").

### PF-26 Co-issue lane ops whose lane masks are disjoint

- **Now:** each lane block has four operand ports, so lane ops share a
  cycle only by taking separate slices of them: narrow `chwidth` ops in
  different sections. Two full-width lane ops never co-issue, even when
  their issue masks are disjoint (Daniel, 2026-10-08).
- **Alternative:** also co-issue lane ops whose lane masks are disjoint,
  for example the divergent PC groups of one warp, or partial-warp ops of
  different warps. RCU steers each lane's ports to the op that owns that
  lane.
- **Cost:** a pairwise mask-disjointness check among one cycle's grants,
  which is the serial path banked select avoids (OA-1). A precomputed
  overlap bit per entry pair, set at rename like the age matrix, keeps it
  off the loop. RCU also needs per-lane port steering.
- **Signal:** cycles where a ready lane op waits behind another lane op
  whose mask is disjoint from it (to add, `ready_not_selected` split by
  that cause).

### PF-27 Fold section alignment into the producing op

- **Status:** dropped, 2026-10-08. DA's revised response OI-30 replaced
  forced alignment with the footprint rule: an op claims the union of its
  operands' sections, and the lane swizzles bytes within its own 32-bit
  word, so no section moves exist to fold. The entry is kept as the record
  of the alternative.

- **Now:** where a narrow op's operands sit in different sections, rename
  inserts an explicit move, executed in RCU on RCU's own grant (DA's
  responses OI-30 and AR-13, 2026-10-08). It costs no section throughput,
  but it takes an issue slot and a temporary slice, and it adds RCU's
  latency to the consumer.
- **Alternative:** the producing load or ALU op writes its result straight
  into the section its consumer needs, so no move exists.
- **Cost:** the producer's latency would then depend on its destination's
  slice position. That is variable latency into the bypass network and a
  new set of bypass cases, which is why it was rejected for now. A
  read-path byte rotate on one operand port is the other way to remove
  the moves (AR-13).
- **Signal:** inserted moves per narrow op on `vadd16` (to add, once slice
  placement exists: `rename.section_move`). Also the cycles a move waits
  because four narrow ops hold the four issue slots (AR-13's open point).

### PF-28 Loads pass older loads

- **Now:** memops issue in program order per warp, one a cycle (decision 2;
  DA's response OA-13, 2026-10-09). PF-6 is the store side.
- **Alternative:** a plain load issues past older unissued loads of its
  warp, never past a store, atomic or fence (OA-13). Read-read coherence
  still binds two loads to the same address, and the ISA has no
  per-access ordering qualifier, so every load must honour it (IS's
  response OA-13). The form of record is detect-and-squash: loads issue
  freely, and a younger load is squashed when an older load to the same
  address returns a different value. The squash uses IS-4's contiguous
  squash. If the replay rate proves material, the escalation is a
  per-access ordering qualifier on Format D.
- **Cost:** a same-address compare against in-flight loads, a second user
  of the CAM that store-to-load forwarding needs (PF-7), and the replay
  path.
- **Measured:** the OI-34 sweep's `loads_pass_loads` arm (a model with no
  addresses, so an upper bound): 0% on every loop but one, 6% on vadd8
  under slot + register placement. One iteration's loads become ready
  together.
- **Signal:** cycles ready loads wait on older unissued loads (to add, a
  split of `hold.memop_order` by the older memop's kind). Revisit when the
  corpus has gathers or pointer chasing, or if the sweep gain exceeds a
  few percent.

### PF-29 Narrow co-issue within one warp

- **Now:** a narrow destination with no narrow source takes the warp's home
  position, its tier-1 slot index (8-bit), or the index mod 2 (16-bit)
  (DA's response OI-35, 2026-10-09). Narrow ops co-issue across warps.
  One warp's narrow ops share a section, so a lone warp runs narrow code
  at the 32-bit rate (AR-16: the 2x and 4x rates are aggregate across
  warps).
- **Alternative:** `chwidth` declares a 2-bit preferred position per
  register, which rename takes as the home for a destination with no
  narrow source. The compiler spreads independent values across sections
  and gives each section with readers its own copy of a shared narrow
  operand, so each reader's footprint stays one section (OA's response
  OI-35). A wrong declaration costs co-issue only (AR-15).
- **Cost:** 2 bits per register in `chwidth` and `chwidth.multi` (IS's
  encoding to find), 2 bits per RAT entry, a CP placement pass, and the
  registers the copies take. Hardware replication was rejected: rename
  cannot tell which values will be shared.
- **Measured (OI-34):** home = slot + architectural register, a stand-in
  for a declared position, gives a lone warp 1.38x on eight independent
  accumulators (alu8-self). It costs 1.55x on four warps when every op
  reads one shared narrow operand, because that operand's section joins
  every footprint. That is the case the per-section copies exist for.
- **Signal:** `foot.*` against `spread.*` and `sections_idle` on one-warp
  narrow kernels. Revisit when a one-warp narrow kernel matters (asked of
  CP).
- **Four warps too (IS-9, OA-19 (b)):** under home = slot index each warp
  has one section at 8 bits, so 4x needs every warp to hold a ready narrow
  op every cycle. With select's section fallback the four-warp element
  rate is 2.40x at 8 bits and 1.59x at 16 over alu32 (`--sweep-sections`,
  element ops per cycle outside setp cycles), and DA's response OA-19 holds
  the first build to it. This is the lever for most of what remains, and
  is unmeasured: it needs a model arm with compiler-chosen positions
  before it is built (OA).

### PF-30 4-bit work at 8x: nibble sub-sections

- **Now:** a `chwidth` = 4 register takes a whole 8-bit section, and every
  write leaves bits [7:4] zero, masked at write-back in the lane (IS-6).
  4-bit work therefore retires at 4x, the 8-bit rate (DA's response OI-29;
  the OOE microarchitecture's "Narrow registers and lane sections").
- **Alternative:** split each section into two independently controlled
  4-bit halves, so eight 4-bit ops co-issue per lane. A register's
  position grows from 2 bits to 3, and the footprint mask from 4 bits to
  8. E2M1 FP then needs eight FP4 units per lane, beside the four FP8
  units DA's response IS-7 already builds.
- **Cost:** every per-section field on `ccv_rcu_lane_ops` doubles. Its
  warp-uniform control is 208 bits a lane today (AR-18), so about 400. The
  lane sections in select go from 4 to 8 (`CCV_ISSUE_RESOURCES` 9 to 13),
  each RAT entry gains a position bit, and IS-6's mask becomes a nibble
  write enable. Memory does not keep up: 4-bit data lives packed two to a
  byte and is reached through `unpacki`, so four MIU pipes supply 256
  elements a cycle (IS's response OI-33). That is level with an 8x ALU,
  with no headroom, and `unpacki` takes lane slots from the arithmetic it
  feeds.
- **Signal:** no kernel exercises it yet, because the compiler has no
  8-bit or 4-bit register class (CP-6). Revisit when an INT4 or FP4
  kernel runs. Measure the rate at which a 4-bit op is ready while all
  four lane sections are held (to add: a split of the section-busy hold by
  width), and `sections_idle` on that kernel. An upper bound comes cheaply
  from an OI-34 sweep arm with eight nibble resources.

### PF-31 A warp-uniform register file and scalar datapath

- **Now:** a warp-uniform value takes a full 1,024-bit GPR row, or the
  compiler re-reads it from the launch block through the slot form (O-45;
  CP-4's 8-byte stride reaches sixteen pointer arguments). Uniform
  arithmetic runs in all 32 lanes. The ISA has 16 GPRs (O-25), and no
  uniform namespace.
- **Alternative:** a small per-warp uniform register file with a scalar
  ALU in RCU, and a uniform-operand selector on vector instructions
  (the compiler's `proposals/warp-uniform.md`, option C; compiler F-106).
- **Cost:** ISA encoding space, with no free format tag left (compiler F-54); a
  second rename table and free list; a scalar datapath and its bypass in
  RCU; uniformity analysis in the compiler, which exists only as lane-0
  masking (O-33, whose reach CP-2 cut). On the hardware side it also pays
  back: every uniform value held in a GPR occupies a whole 192-entry PRF
  row, 31/32 of it redundant.
- **Measured (compiler side):** since CP-4 no shape in the fused corpus
  spills for uniform pressure (CP-7). The cost has moved into instruction
  count: launch-block re-reads are 20 to 27% of the stream on the loop
  rows (compiler F-152; the compiler's `benchmarks.md` §4). GEMM's spills are
  divergent accumulators, which no uniform mechanism reaches (CP-5).
- **Measured (lane side, OI's IS-9 figures):** a loop's back-edge compare
  is a 32-bit lane op, which takes all four lane sections for its cycle.
  At four warps it holds 19.2% of section-cycles at alu8 (21.7% with the
  section fallback) and 15.6% at alu16 (`select.lane_ctl_cycles`). A
  uniform compare on the scalar datapath frees them: at most
  1/(1 - 0.217) = 1.28x on the narrow kernels, so 8 bits reaches at most
  about 3.1x over alu32. Grid-stride loops compare a per-lane index, so
  none of those compares is uniform without CP's loop-uniformization
  transform (CP's correction, OA-19), which this entry's compiler cost
  then includes.
- **Signal:** the dynamic fraction of issued ops whose operands are all
  warp-uniform (to add: a ccv-sim counter), and the PRF rows that uniform
  values hold when rename stalls on an empty free list (to add, in the
  OOE model). Revisit when either is material on a real kernel. The ISA
  half is IS's (CP-7).

### PF-32 Branch resolution fed by a lane compare at the bypass point

- **Now:** `setp` executes in the lane and its predicate returns to RCU in
  `ccv_lane_rcu_res`'s `sec_pred_out`. The branch resolves in RCU, and
  predicate results take no bypass (DA's responses OA-4; V-48), so a
  branch waits the full `CCV_LAT_LANE` = 7 after its compare issues.
- **Measured (S1 traces, 2026-10-19):** on `loop`, compare to branch is 7 of
  each iteration's 27 cycles: fetch to first issue 8, add to compare 4,
  compare to branch 7, branch issue to redirect 5, redirect to FET 2, and
  a section conflict 1.
- **Why it matters beyond a stub:** IS-4 makes prediction uniform-only in
  the first build, so every divergent branch waits for resolution, as does
  every mispredict. Compare-to-branch latency is on the critical path of
  both.
- **Alternative:** deliver a lane compare's predicate to RCU's branch
  resolution at the lane's bypass point, `CCV_LAT_LANE_BYP` = 4, rather than
  at write-back. Branches that consume a lane compare get a wake offset of
  their own.
- **Cost:** the predicate already travels from lane to RCU; it would have to
  leave the lane earlier than the result, as an early field or a narrow
  lockstep channel of its own (32 bits a lane array, one per section).
  RCU's branch unit gains one bypass input, and the scheduler gains one
  offset.
- **Signal:** cycles from a compare's issue to its dependent branch's issue
  (to add), weighted by branches that resolved a divergence or a
  mispredict. Revisit when FET predicts and the corpus has divergent
  kernels, both on roadmap Part 0's next list.

### PF-33 Fewer block crossings on the L1-hit path

- **Now:** an L1-hit load's dependant wakes `CCV_LAT_L1_WAKE` = 16 cycles
  after the load issues. Of those, 5 are RCU's address read
  (`CCV_LAT_RCU_ADDR`, a placeholder) and 7 are the L1 hit
  (`CCV_LAT_L1_HIT`), which itself includes the MIU-to-DCU round trip. The
  rest are crossings at `CCV_LAT_HOP` = 2: issue to RCU, address to MIU, and
  data back to RCU, less the issue crossing the dependant pays too. So
  issue to data in RCU is 2 + 5 + 2 + 7 + 2 = 18 cycles, about 10 of them
  crossings once the MIU-DCU pair is counted. A load whose address comes
  from a load also waits for confirmation (PF-4) and for completion at
  `CCV_LAT_L1_CMPL` = 18.
- **Measured (S1 traces, 2026-10-19):** on `hit`, an L1-hit pointer chase is
  19 cycles from load to load. A miss is 34 cycles from issue to completion
  with a 10-cycle DRAM placeholder; about 20 of the 34 are ten crossings.
  The stubs run at contract latency, so these are the parameters' numbers,
  not the stubs'.
- **Alternative:** return L1-hit data from DCU straight to RCU, one crossing
  instead of two through MIU. Or fold DCU's lookup into MIU, which removes
  the MIU-DCU round trip. Either is a partitioning change. Co-locating the
  AGUs with RCU (Q-18) shrinks the widest interface but removes no crossing
  by itself.
- **Cost:** a block boundary moves, and a block boundary is a swap boundary.
  DCU would need a second data port, to RCU, and MIU would lose sight of
  hit data it now forwards, which matters for store-to-load forwarding
  (PF-7).
- **Signal:** load-to-load interval on address chains, and the share of
  `CCV_LAT_L1_WAKE` that is crossings, which follows from the parameters.
  Revisit with Q-18, before floorplan, and once the corpus has pointer
  chasing or indexed gathers whose index is loaded.

- **Measured (AR-24, TI's rev 196, 2026-10-25):** on CoreMark-derived
  (pin 7ef9292, 1 lane, perfect fetch, warm, ROB 32), each cycle off
  `CCV_LAT_L1_WAKE` saves 2.0% of cycles, linear from 16 to 10 (-5.9% at
  13, -9.9% at 11). 13 is `CCV_LAT_RCU_ADDR_BASE` back to 2, Daniel's
  placeholder (OA-5); 11 adds one crossing fewer, this entry.
- **L1 capacity and hit latency (AR rev 344, for MA's L1 baseline;
  AR's run, 2026-11-13, on 9167efab, stub MIU and DCU at 8 ways):** this
  ranks the configurations; it does not book them, since the stub MIU's
  cross-warp head-of-line block (MA-14) stands. Every run is clean.
  `CCV_LAT_L1_HIT` (through `CCV_LAT_L1_HIT_BASE`) was 5, 7 and 8 at
  64 sets (64 KiB) and 512 sets (512 KiB), with cycles counted from the
  first fetch:

  | `CCV_LAT_L1_HIT` | coremark32, 64 KiB | coremark32, 512 KiB | 512 against 64 |
  |---|---|---|---|
  | 5 | 3,026,228 | 2,829,989 | -6.48% |
  | 7 | 3,015,188 | 2,818,799 | -6.51% |
  | 8 | 3,015,301 | 2,819,010 | -6.51% |

  - Capacity: 512 KiB saves 6.5% on coremark32, the same at every hit
    latency. Misses fall from 1,284 to 507. That is in line with the 7.1%
    and 8.4% this entry's neighbours booked on coremark128 (PF-46).
  - S1 does not move: it is 3,918 cycles in all six configurations. No S1
    kernel takes a single L1 hit. `loop`, `brs` and `merge` make no DCU
    lookup, and the rest take only compulsory misses (`gather`'s 64 at
    most). S1 cannot price either axis.
  - Hit latency: going from 7 to 8 costs +0.004%. Going from 7 to 5 costs
    +0.37%, which is worse, not better.
    - At 5 the stub misses the contract cycle on most hits:

      | `CCV_LAT_L1_HIT` | `l1_late` | on time (`l1_hit`) | `reexec` |
      |---|---|---|---|
      | 7 | 45,113 | 34,248 | 73,919 |
      | 5 | 72,273 | 7,088 | 91,286 |

    - A late hit is taken as a miss (A-46).
    - Even at 7, more hits are late than on time.
    - So this axis measures the stubs' turnaround, not the L1's. It is
      re-run on MA's Phase 1 resource model.
  - coremark128 has no figures yet. AR's runs had not finished after 5
    hours, and AR took that for a defect (AR rev 349). TI found otherwise
    (TI rev 424): the memop credit watchdog, `CCV_P_TIMEOUT_BP` = 8192, no
    longer fit MA-5's entry-held credits behind the stub's slow store
    scatters (AR rev 350 took a per-slot `CCV_P_TIMEOUT_MEMOP` = 20480,
    and AR rev 352 put `ccv_dec_ooe_uop` on the same bound); the operand
    CHECKs AR saw were those held at the `--cycles` bound.
  - **Re-run on bd1cc5a2 (AR's runs, 2026-11-15, at
    `CCV_LAT_RCU_ADDR_BASE` 1 and `CCV_LAT_L1_HIT` 7; the 64 KiB
    coremark128 figure is TI's, rev 436, on 880f2d1c, which simulates the
    same: its coremark32 matches AR's to the cycle):** every run finishes
    clean.

    | | 64 KiB | 512 KiB | 512 against 64 |
    |---|---|---|---|
    | coremark32 | 2,776,587 | 2,580,427 | -7.06% |
    | coremark128 | 73,617,464 | 5,529,486 | -92.5% |

    coremark32 confirms the 6.5% above (misses 1,284 to 507). The
    hit-latency rows above are contract slack, not hit latency (TI rev
    440, AR rev 356; see PF-47).
    The longest credit holds at 512 KiB are `ccv_dec_ooe_uop` 8,253 and
    `ccv_ooe_miu_memop` 19,176 of 20,480.
  - **Withdrawn as an L1 figure (TI rev 443, AR rev 359):** both tables
    above ran plain coremark-derived (correctness only since AR rev 358)
    with no environment: a cold MLC, so every L1 miss went to memory, and
    real fetch. coremark128's 747,598 misses at about 100 cycles are the
    whole 73.6M run; there was no regression. PF-46's figures are at
    perfect fetch and a warm MLC. TI's set dump puts plain coremark128's
    hot set between 64 and 128 KiB (64 sets x 8 ways 726,773 misses,
    128 x 8 24,195, 512 KiB 4,065), and capacity misses, not aliasing:
    fully associative (896,370) and a hashed index (1,166,591) miss more
    under LRU, so the modulo index stays. -priv coalesces to 408k line
    accesses and takes about 63k misses at 64 KiB. L1's size is re-opened:
    AR re-runs this sweep on -priv at perfect fetch and a warm MLC.
  - **Re-run on -priv (AR rev 360; AR's runs, 2026-11-15, on 661cbe41,
    base 1, perfect fetch, warm MLC, 8 ways):** every run is exact, with
    0 violations.

    | -priv | 64 KiB | 128 KiB | 256 KiB | 512 KiB |
    |---|---|---|---|---|
    | coremark128 | 2,132,774 | 1,946,702 (-8.72%) | 1,927,810 (-9.61%) | 1,925,434 (-9.72%) |
    | L1 misses | 83,218 | 9,161 | 1,802 | 1,388 |
    | coremark32 | 1,142,050 | 1,140,115 (-0.17%) | 1,140,115 | 1,140,115 |

    S1 is 1,638 cycles at both 64 and 512 KiB. coremark128's hot set
    (4 warps of per-thread data) lies between 64 and 128 KiB, and 128 KiB
    takes 8.7 of 512 KiB's 9.7 points. The hot set grows with resident
    warps, so the size stays the corpus sweep's (DA tab rev 95). AR
    recommends 64 KiB stays Phase 1's baseline and 128 KiB is the first
    point MA's resource model prices; it is over 0.5%, so it is MA's to
    approve, with the area for Daniel. coremark128's operand CHECKs fall
    as L1 grows (21, 4, 0 and 1 uops), so they are on the miss path
    (TI's).
  - **Built at 512 KiB, configured down by sets (DA 121 (a)); hit
    latency priced (AR rev 363; AR's and RH's runs, 2026-11-15, on
    a5481843, -priv, base 1, perfect fetch, warm MLC, 8 ways):** every run
    is exact, with 0 CHECKs and 0 violations. a5481843 carries TI 450's
    stub-MIU fix: a late hit's completion no longer leaves ahead of its
    queued data. That fix was the operand CHECKs above, and it supersedes
    the pre-fix figures where they differ (cm128 hit 9 at 512 KiB was
    1,951,851; below 512 sets, the pre-fix hit 8 and 9 runs carried
    CHECKs). coremark32 and S1 did not move.

    | coremark128 -priv | hit 7 | hit 8 | hit 9 |
    |---|---|---|---|
    | 512 KiB | 1,924,529 | 1,936,319 (+0.61%) | 1,944,298 (+1.03%) |
    | 128 KiB | 1,946,773 | 1,958,293 (+0.59%) | 1,966,878 (+1.03%) |
    | 64 KiB | 2,124,002 | 2,148,171 (+1.14%) | not run |

    coremark32 -priv runs 1,140,115, 1,168,776 (+2.51%) and 1,196,408
    (+4.94%) at hits 7, 8 and 9 at both 512 and 128 KiB, and +2.50% and
    +4.91% at 64 KiB. S1 is 1,640 cycles at every hit latency, because no
    S1 load is an L1 hit (l1_hit 0 on all ten). So S1 cannot price the hit
    latency, and coremark32, a single warp that hides none of it, is the
    honest figure: about 2.5% a cycle, against 0.6% on coremark128's four
    warps. Each step is over 0.5%, so the latency is MA's to set as the
    owning architect, against the timing MI's and DI's model shows. AR's
    view: hit 8 is the most to take without a measured timing need. Under
    DA 121 (a), a configured-down L1 carries the 512 KiB latency. One
    cycle costs about the same at 128 KiB (+0.59%) and about twice as much
    at 64 KiB (+1.14%), where 9x the misses of 128 KiB keep more loads in replay.
    That bounds PF-51 (MA's): one hit cycle at the configured size. 128 KiB
    at hit 7 is +1.16% against 512 KiB, and 64 KiB is +10.36%.

### PF-34 Same-address combining for atomics, built from lane adds

- **Now:** every atomic's operation executes in the lanes, integer and FP,
  global and shared, because no FP arithmetic is built outside the LANE
  blocks (DA's response AR-21, 2026-10-19). MIU holds the line exclusive
  (SPM the bank entry) from the atomic's read to its write. Same-address
  lanes of one instruction go in passes of at most one lane per address,
  in ascending lane order, each pass a round trip (AR-21). So 32 lanes to
  one address cost 32 passes, with the line held throughout. Today
  `atomicAdd(float*)` is still a CAS loop, and `cas.global` is not yet
  selectable (IS-14). The FP32 adder IS-14 asked about costs nothing, since
  the lanes have it.
- **Alternative:** combine same-address lanes before the memory update, for
  the no-return `red` form only, since `atom`'s per-lane old values must
  form a serialisation, which a tree cannot produce in FP (AR's response to
  TI on IS-14). Under DA's ruling the tree must be built from cross-lane
  moves through RCU plus lane adds: five levels for 32 lanes, segmented by
  address. Rejected in its first form, an adder tree at DCU and SPM, by
  DA's response AR-21.
- **Cost:** five RCU-and-lane round trips per combined instruction, a
  segmented-reduction control (lanes grouped by address), and the order IS
  fixes for `red`. Verification is TI's chain check, extended to `red`'s
  tree (TI's response IS-14).
- **Signal:** passes per warp atomic and cycles a line is held exclusive, on
  CP's histogram and scatter-add kernels at low and high contention (IS-14),
  to add once `cas.global` and the atomics are lowered.

### PF-35 A one-instruction warp reduction in RCU

- **Now:** a warp reduction goes through shared memory, because `shfl.down`
  and `shfl.bfly` are specified but not built. A shuffle tree would be five
  `shfl` and five operations, each a warp-collective round trip through RCU
  at `CCV_LAT_COLLECTIVE` (IS-14).
- **Alternative:** `redux` (integer add, min, max, and, or, xor) as a Format G
  point, executed in RCU, which already sees all 32 lanes for every
  collective. PTX has `redux.sync`, so the compatibility target names it.
- **Cost:** a 32-input reduction tree in RCU's collective path, about five
  adder levels for add, so a pipelined unit with its own latency class. Its
  result is warp-uniform, so it also feeds PF-31's case if that returns.
- **Signal:** the shuffle and shared-memory share of the reduction kernels'
  issued instructions, once the shuffles are built (asked of CP in IS-14).

### PF-36 Return-address prediction for `ret`

- **Now:** `ret rs` sets each lane's PC from a register (compiler proposal
  `calling-convention.md`, CP-9). FET predicts uniform branches only (IS-4)
  and nothing names an indirect-target predictor, so every return waits
  for RCU to read `rs` and redirect FET. That costs about the 15-cycle
  refill the S1 traces measured from branch issue to the next issue
  (PF-32's measurement).
- **Alternative:** a per-warp return-address stack in FET, pushed when a
  call writes its link register and popped at `ret`. The prediction is
  checked at resolution like any branch. The convention makes it easy:
  `call` writes a fixed, ABI-named link register (R14 for `call.short`), and
  frames are static with no recursion (CP-9), so the stack's depth bounds
  the call depth that predicts correctly. Compiled code always calls on R14
  and returns with `ret r14`, while an indirect call's stub jumps with
  `ret rF` for some other register, so FET can tell a return from a jump by
  the register alone, and the stack is exact for everything the compiler
  emits (CP's response to AR on CP-9). A direct call's target is PC-relative
  and known at decode.
- **Cost:** a few entries of 32-bit code addresses per tier-1 warp. It must
  be checkpointed with the branch state, so a mispredict or a demotion
  restores it. The predicted target must reach OOE: 32 bits a slot on
  `ccv_fet_dec_instr` and `ccv_dec_ooe_uop`, which V-41 compares with
  RCU's `aux`. TI adds that field with the predictor, and a kernel whose
  prediction misses, not before (TI's rev 201). A divergent return, where
  lanes' `rs` differ, cannot be predicted by one stack entry: a ret
  predicted taken is correct only if every active lane returns to the
  predicted target (FET spec rev 28), so it is a mispredict and peels one
  target a pass (AR-24 (b)).
- **Signal:** returns per thousand instructions and cycles each waits for
  resolution, on CoreMark (AR-20), to add when FET models a predictor.

### PF-37 Merge masked lanes at write-back in RCU

- **Now:** a guarded or masked lane op carries the old destination's value
  to the lane as `merge_data`, the fourth operand port on `ccv_rcu_lane_ops`,
  and an inactive lane returns it as its result on `ccv_lane_rcu_res` (A-33,
  A-44, A-51). So the merge value crosses the lane both ways. ISA v1.8 §1a.1
  forbids only toggling the inactive lane's ALU and its operand registers;
  the buses still carry the value (IS-10).
- **Alternative:** RCU merges at write-back. It re-reads the old destination
  from the PRF, as A-43 already does for predicates, and writes only the
  active lanes' results over it. The old destination's producer has always
  written by then (OA's response IS-10). The lanes then never see the merge
  value.
- **Cost:** one 1,024-bit PRF read per GPR write port, eight more reads
  beside the 16 at issue, which is half as many again on a 192-row flop
  array. Against that: `merge_data` leaves `ccv_rcu_lane_ops`, 32 of its 344
  bits a lane and 1,024 of its 11,008 wires (AR-18), and masked-lane toggling
  stops on both lane buses.
- **Signal:** the share of lane ops issued with a partial mask or a guard,
  and the bus toggle energy in masked lanes, on O-33's own kernels (14% and
  21.5% lane-activation savings, ISA v1.8 §1a.1). To be settled by AR with the
  RCU session.

### PF-38 The aligned-half fallback pick

- **Now:** select's fallback is section-only (OA's response IS-9): a lane
  section whose winner does not issue grants its oldest requester naming
  that section alone. 16-bit ops, which name a half, take no fallback.
- **Alternative:** also an aligned-half pick: a half whose two sections
  both fall through grants its oldest half-footprint requester, if that is
  the oldest of the half's pair and single-section requesters
  (`pick_fallback=2`, `ooe_pick` FB 2, both built and checked).
- **Measured:** alu16 at four warps 710 cycles (1.90x) against 823 (1.59x)
  with section-only; alu8 unchanged at 589 (2.40x).
- **Cost:** depth. ooe_select measures 26.8 NGD with it, past the 25 of
  its stage, against 24.3 section-only and 19.5 with none. The half's
  pick is parallel; what it adds is behind "did this section's winner
  issue", a 30-wide reduction after the main pick.
- **Signal:** a select stage with room (a request vector registered a
  stage earlier, or a pick restructured so a section's fall-through is
  known before the issue AND), or 16-bit code that matters at four warps.

### PF-39 An early MLC-miss notice for demotion

- **Now:** OOE learns `mlc_miss` only from a load's completion, which comes
  with the data, when the load stops blocking (TI-24 (5)). So the first
  build's MLC-miss trigger is time-based: the head is a load that missed L1
  (no completion at `CCV_LAT_L1_CMPL`) and has blocked longer than
  `CCV_DEMOTION_THRESHOLD_MLC`, which gen-params requires to exceed
  `CCV_LAT_MLC_HIT_MAX`, MLC's worst hit latency at DCU's boundary: 28
  cycles since AR 413, whose queue term counts FET's ifills ahead of a DCU
  request at MLC's pick, not DCU's misses in flight, which are past the
  port.
- **Alternative:** MLC reports a miss at its tag lookup, and the notice
  travels DCU to MIU to OOE, mapped at each hop to the requests it serves.
  A head load whose notice has arrived demotes at once.
- **Cost:** three notice hops, each a `notice_of`-style channel or a field
  on one (TI-23's form). DCU's and MIU's request maps already exist for the
  refill notice (OA-23).
- **What it buys:** each DRAM miss demotes `CCV_DEMOTION_THRESHOLD_MLC`
  minus MLC's hit latency sooner, so the warp holds its RS room and its
  slot that much less, against a fill of about 1,000 cycles.
- **Signal:** OI's swap environment sweeps the threshold at 25, 50 and 100
  (OA's rev 131). If 25 beats 50 by more than 1% on the swap-on sweep, and
  MLC's hit latency keeps the threshold from going that low, the notice is
  worth building.
- **Measured (OI, TI-21, 2026-10-22):** on the 8-warp swap sweep, threshold
  25 is 8% slower than 50 under the decided go (the interleave), and 3%
  faster only under one warp a cycle. Earlier demotion does not pay under
  the go the design uses, so the notice stays deferred. Re-measure once the
  drain stops waiting for the demoting load (AR's response TI-21, OI's
  rev 154), since that changes what a demotion returns.
- **Re-measured (OI's rev 158, AR's response TI-21, 2026-10-22):** under
  evict with the replay drain, on the 48-seed sweep, 25 gives 0.624 of
  swap-off against 0.588 at 50, 6.1% slower. The notice stays deferred. The
  threshold stays at 50: 100 gives 0.603, 2.5% slower, and wins only S1's
  short MLC misses (gather and vadd4), which an earlier trigger would demote
  sooner, not later.

### PF-40 Pack a parked warp's rows: keep sharing, elide zero rows

- **Now:** a demotion moves one row per architectural register, 16 plus the
  predicate row, whatever the warp's rows hold (TI-25). Narrow registers that
  shared a row each take their own, and a register still mapped to the zero
  register moves a row of zeros. Restore gives each register its own row,
  with its position and committed width from OOE's 64-bit entry for the warp.
- **Alternative:** OOE also keeps each register's distinct-row index and a
  zero flag (148 bits a warp against 64). The demotion then moves only the
  distinct non-zero rows, and restore rebuilds the sharing, with zero-flagged
  registers mapped back to the zero register (A-64's launch state).
- **What it buys:** fewer migration cycles each way (up to 16 for a warp that
  never wrote its registers), and fewer PRF rows held after a restore by a
  warp whose narrow registers had been packed.
- **Cost:** 84 more bits a warp context in OOE (about 2.7 Kb), and
  restore-allocate taking a variable count from the slot's reservation.
- **Signal:** the migration cycles in the swap sweep under the replay drain
  (AR's response TI-21, OA's rev 160), and the PRF rows a restored warp holds
  when rename stalls on an empty free list. Revisit if migration is material
  there.

### PF-41 Restore a parked warp before it is ready, into an idle slot

- **Now:** RAU restores only a ready parked warp, one whose last abandoned
  load has been answered (`ccv_miu_rau_ready`, TI-21). A free slot with no
  ready warp idles.
- **Alternative:** restore the oldest not-ready warp into the idle slot,
  marked provisional, with its forward-progress guard starting at its ready
  report. Its replayed load merges at DCU into the fill in flight (AR's
  rev 115; built as a knob in the RAU stub, `CCV_RAU_READY=0`, and in OI's
  environment).
- **Measured:** TI's swap kernel, where the slot would otherwise idle: 605 to
  558 cycles (557 with no swap). OI's 48-seed swap sweep, with four parked
  warps ready from the start: 0.654 against 0.646, about 1% lost. When a
  ready warp appears, a provisional warp holds the slot until the trigger's
  threshold and a drain have passed (57 provisional restores, 521 declined
  demotes against 417).
- **The variant to try:** pre-empt a provisional warp the moment a ready warp
  appears, without waiting for the threshold. It is blocked behind the same
  fill anyway, so only the drain and a migration each way are lost.
- **Signal:** the pre-empting variant at or above the ready-only figure on
  the swap sweep, and still ahead on provswap. Then it becomes the default.
- **Measured under evict (OI, 2026-10-22):** evict alone 0.588 against
  swap-off; with the provisional restore 0.641; with the pre-empting variant
  too 0.627 (675 provisional restores, 28 pre-empted). Neither wins: a
  provisional warp is still blocked on its fill, so evict demotes it again.
  Both stay knobs, default off.

### PF-42 Store-to-load forwarding within a warp

- **Now:** MIU holds a load while any older store or atomic of its warp that
  overlaps one of its lines has not yet written DCU, committed or not, and
  forwards nothing (AR's response TI-27 (d)). It is exact with no
  disambiguation, because a warp's memops issue in program order (OI-15).
- **Alternative:** forward an older store's bytes from the store buffer to a
  younger load of the same warp that they fully cover. Narrow the hold to
  byte overlap, so a load that only shares a line with the store does not wait.
- **What it buys:** a load behind its own warp's store skips the store's
  retirement and the write into DCU. The common case is a `.local` fill after
  its spill, which 16 GPRs make frequent, and a spin-wait that reads a flag
  its own warp just wrote.
- **Cost:** a byte-mask compare of each load's lanes against the warp's
  store-buffer entries, a data mux from the store buffer onto the load's
  return path, and a second source for `ccv_miu_rcu_data`'s fixed-latency
  slot.
- **Signal:** cycles loads spend held behind an older store, per kernel, in
  OI's environment, and the spill and fill count from the compiler's
  register-pressure kernels. Worth building if the held cycles are over 2% of
  any kernel's cycles.
- **Data (CP's AR-20 sweep, 2026-10-22):** the CoreMark-derived workload at
  six callee-saved registers moves 44,125 frame transfers per thread in 2
  iterations, 2.9% of its 1,538,673 issue groups. That is about 92 a call,
  of which at most 12 are saves and restores, so spills and fills dominate.
  Held cycles come from the skeleton once TI times the kernel (AR-20, after
  the kill).
- **The predicate case (TI-36, 2026-10-23):** an ld.pred behind an older
  st.pred to the same word can take the store's word d without waiting for
  the merge, whenever the load's active_mask is a subset of the store's m.
  ld.pred writes only its active lanes (O-62), and those bits are d's. That
  covers a reload by the same group, or by a part of it after a split. It
  costs a word compare, a mask-subset test and a 32-bit path from the store
  buffer to pred_result. Not built: CoreMark-derived reloads a predicate 4
  times in a run. The skeleton's figure, about 960 cycles a reload in
  predswap, is a cold-memory bound with no L1 hit, not a typical cost.

### PF-43 Carry a per-lane base in a field the memop does not use

- **Now:** `ccv_rcu_miu_addr` carries `base_per_lane`, 32 bits a lane beside
  `index_per_lane` and `store_data`, so any Format D form may have a per-lane
  `rbase`, as §3 allows (AR's response TI-32). That is 960 bits more a pipe
  slot than the old 64-bit scalar, 3,840 wires on the design's widest channel.
- **Alternative:** drop the field. A load sends no store data, so its base
  rides `store_data`. A base+disp store has no index, so its base rides
  `index_per_lane`, and every spill is one of these. Only an indexed store
  with a register base needs three per-lane values. It takes a second address
  cycle, with OOE reserving its pipes for two cycles.
- **What it buys:** the 3,840 wires, about 46% of the channel.
- **Cost:** a two-cycle pipe reservation in OOE's select for one memop class
  (OA's), half the address bandwidth for that class, and MIU choosing the
  base's source by form.
- **Signal:** CP's dynamic count of register-base indexed stores as a share of
  memops across the corpus, and the floorplan cost of the RCU-MIU boundary
  once it is known. Worth it if the class is under 1% of memops, or the
  boundary does not close.
- **Measured (CP, release f1fd257, 2026-10-22):** register-base indexed
  stores are 18,157 of the CoreMark-derived workload's 108,170 memops
  (16.8%), from list walking through per-lane pointers. The GPU kernels
  have almost none: 1 of 7 in transpose, 1 of 93 in layernorm, 0 in the
  other ten. The signal fails on general-purpose code, the code AR-20
  exists to measure, so the field stays. Reopen only if the RCU-MIU
  boundary does not close in floorplan.

### PF-44 Fetch past a converged barrier wait

- **Now (proposed, TI-40; OA's rev 195 as AR amends it at AR's rev 160):**
  FET parks a waiting group's lanes at a fetched `bar.wait` or
  `bar.wait.phase`, and they fetch again when SYU's reply to the retired
  wait arrives. So the path from the release to the warp's next issue runs
  through fetch, decode, the decode queue and three rename stages. Under the
  old rename hold it was rename and payload only, with the younger uops
  already waiting in the decode queue.
- **Alternative:** when a wait leaves every live lane of the warp waiting
  (FET's idle mark), FET fetches past it, up to the warp's decode-queue
  share, and OOE holds those uops at rename until the release, as before. A
  diverged warp still parks at fetch, so the deadlock stays fixed.
- **What it buys:** most of the front end's depth, once per barrier per
  warp. PF-32's S1 traces measured 15 cycles from a branch's issue to the
  next issue on a redirect. A release costs most of that, against about 4
  under the hold, so the saving is about 10 cycles a barrier. That figure is
  an estimate, not a measurement.
- **Cost:** two mechanisms for one instruction. The rename hold and V-09 come
  back into OOE. The uops fetched past the wait are squashed when a demotion
  takes the warp.
- **Signal:** cycles from SYU's reply to the warp's next issue, times
  barriers, in the skeleton once barrier kernels run (TI-40). Worth building
  if it exceeds 1% of a barrier kernel's cycles, such as layernorm or a CTA
  reduction.
- **Decided (Daniel, 2026-10-23; DA's response TI-40, AR's rev 163):**
  adopted ahead of the measurement, with the wait moving to FET. FET tells
  the converged case apart at fetch: the wait's group is every live lane,
  and no lane is waiting. FET marks that wait hold. SYU routes its answer to
  OOE on `ccv_syu_ooe_rel`, reduced to `{warp_id}`. A demotion rewinds the
  warp to the wait. OOE flags its rewind beat held, keeps the wait's length
  (1 bit a slot), and FET takes the length off the beat's PC (AR's rev
  164). It moves to adopted with
  the commit that builds it. The measurement above still says whether the
  second path earns its verification.
- **Measured, and a liveness defect (TI-46; TI's revs 233-236,
  2026-10-26):** fetching on past a converged wait deadlocked four-warp
  barrier kernels. A held warp's uops filled its decode-queue share and were
  refused, and a refused uop at a `ccv_dec_ooe_uop` slot's head blocks every
  other warp, the late warp's arrive among them. Unbounded run-ahead is also
  slower, gemv +85% and sgemm +75%, because held warps take the channel from
  the warp the barrier waits on. Against parking at the wait, run-ahead
  bounded at two instructions saves 0.17% (gemv), 3.3% (sgemm), 1.6%
  (layernorm) and 0.4% (cta-reduce): 0.7 to 4.7 cycles a converged wait,
  not the 10 estimated above. At four or more instructions, three held
  warps overfill the 13-slot queue. OA's ruling (rev 265): per-warp
  decode-queue credits from OOE to FET, and a held-ahead limit of r slots
  past a converged wait, r <= 2 at four warps (FET spec rev 33).
- **Decided (Daniel, 2026-10-26; DA tab rev 96):** (b) at r = 2 adopted,
  in his words "Adopt (b) for TI-46 as recommended." With the credits and
  the held-ahead limit, against parking: layernorm -13.1%, cta-reduce
  -5.1%, gemv -0.05%, sgemm +0.6%; S1 -0.01% (TI's revs 237 and 238). Most
  of it is the credits removing the cross-warp stall, not the refill.
  What lost: parking with no interface change, and PF-44's unbounded
  fetch-on. FET spec rev 35 carries it.
- **Share set (TI's revs 242-243, OA's rev 275, 2026-10-26):**
  `CCV_P_DECQ_WARP_MAX` = 7 in the 13-entry queue, r = 2, under the
  liveness require `CCV_P_DECQ` > (warps - 1) x r. On the even-stall
  sweep a stalled warp costs more as its share grows: 901 cycles at 7,
  921 at 8, 967 at 10; 5 and 6 read lower but fail check-ooo's floors.
  Against 10, 7 costs S1 0.02%. Built and pushed at 231c29e; the built
  figures at 7 are owed to OA. FET spec rev 45 carries it.

### PF-45 Self-timed completion for done-free lane ops

- **Now:** every lane op completes on RCU's done on `ccv_rcu_ooe_done`,
  which lands 3 cycles after OOE confirms the op at its wake: issue link +
  `CCV_LAT_LANE` - 1 + done link, at `CCV_LAT_HOP` 2 each (V-35).
- **Alternative:** a confirmed, fixed-latency, non-branch lane op, which
  cannot fault (IS-16) and whose done tells OOE nothing, completes on OOE's
  own clock at the cycle its write lands in RCU's PRF. That is 2 of the 3
  cycles. Branches and RCU-executed ops keep the done (OA's rev 245).
- **Cost:** a restated V-35, two completion paths in OOE, and a per-warp
  count of retired-but-unlanded writes that every quiesce (demotion, kill,
  park) waits on. RCU adds nothing; it would only lose those dones, freeing
  `CCV_DONE_SLOTS`.
- **Measured (AR-24, TI's rev 200, 2026-10-25):** CoreMark-derived, pin
  7ef9292, 1 lane, perfect fetch, warm, ROB 32: 1,919,915 cycles against
  1,938,449, -0.96%. 276,238 completions were self-timed, each checked
  against its done, and a control a cycle early fails. The head state it
  removes, a confirmed lane op awaiting its done, was 34.8% of cycles, but
  the wait moved to the write's landing, to branches and to a full ROB.
  Not adopted (OA's rev 246): 1% does not pay for the cost.
- **Signal:** stages on the done link (`params/links.json`), which add to
  every lane op's completion, or the 4-warp shape showing done slots short.
  Re-run the bound then.

### PF-46 Interleaved per-thread memory: a window MIU swizzles

- **Now:** per-thread data that a pointer reaches lies in `.global` in
  contiguous blocks, one per thread. O-69 interleaves only the spill space,
  which no pointer reaches. So 32 lanes reading the same field read 32
  lines: CoreMark-derived's per-thread state is all pointer-reached (CP-55),
  and its load memops touch 27.9 lines each on coremark32 (TI's rev 208).
  More L1 lookups do not help: 4x the lookup rate saves 2.7% (TI's rev 214).
- **Alternative (IS-24 option W, ISA draft in the register):** a window of
  `.global` that MIU interleaves as O-69 does, chosen by address. An access
  is interleaved when the `rbase` of the lowest lane in its issue mask lies
  in `[W, W + L/64 KiB)`, an aligned run of 2^k windows (CP-59). Its logical
  offset `b = ((rbase - W) << 16) + (rindex << scale) + disp` faults F-ADDR
  outside `[0, L)`. Lane l's byte goes to `R(ctx) + 128*floor(b/4) + 4l +
  (b mod 4)`, with `R(ctx)` the warp context's own region, `32*L` apart. The
  kernel forms `W` once as launch-block word 24 plus `srd #3` (`%privoff`,
  3 x `CCV_LANE_CONTEXTS`). A pointer into the window names the same bytes
  only in the lane that uses it, as a CUDA local pointer does. A plain
  access into `R(ctx)` is an ordinary `.global` access (IS's rev 167). Every
  `.global` form works this way; no opcode is added. Option M, the same
  swizzle as two Format D opcodes, is kept for comparison.
- **What it buys (TI's exact bound, revs 210 and 220):** a scratch knob
  applies the layout below MIU with every oracle check unchanged. Pin
  13b4cfd, 64 KiB 8-way L1, warm MLC, perfect fetch, ROB 32, 4 checkpoints;
  every run exact.

  | Shape | Plain | Interleaved | Change |
  |---|---|---|---|
  | coremark32, one warp, uniform seed | 2,433,583 | 1,311,956 | -46.1% (-42.0% unaligned) |
  | coremark128, four warps, uniform seed | 10,164,145 | 2,838,912 | -72.1% |
  | coremarkpl32, one warp, a seed per lane | 8,566,857 | 7,961,653 | -7.1% |

  Uniform, 98.5% of memops become one line. Four warps then take 2.16x one
  warp's time for 4x the work, where plain they took 4.18x and hid nothing:
  the four-warp memory bound was the layout, not L1's size. Interleaved,
  even an 8 KiB direct-mapped L1 runs coremark128 in 3,340,054 cycles,
  3.0x faster than the plain layout at 64 KiB 8-way, and 8 KiB to 64 KiB
  buys only 15% more (TI's rev 225). Per thread,
  four interleaved warps take 22,179 cycles against one thread's 1,938,449.
  With a seed per lane only 55.5% of memops coalesce, since diverged lanes
  walk different nodes, so the gain falls to 7.1%.
- **Cost (W):** MIU compares each lane's `rbase` high bits with the window
  and takes the lowest issuing lane's result: about 1,000 to 1,500 gates,
  beside the address add. The swizzle is the base + index add with rewired
  operands and one more carry-save level per lane, about 2 NGD. That is
  AR's estimate; no MIU session has confirmed it fits without a cycle. MIU
  forms the window value once a CTA, about 32 flops a CTA slot. OOE
  substitutes `srd #3` as `imm_kind` 5, one constant on the existing mux
  (OA's rev 255). The compiler forms the base in three instructions a
  kernel (CP-61), and the source places per-thread state at the window,
  one line in CoreMark-derived. The ISA gains a lane-relative pointer,
  which is new to it though not to CUDA. No opcode points are spent.
- **Cost (M, for comparison):** Format D's last two points and a 3-bit size
  field, about one mux level in MIU, and a whole-module points-to analysis
  in the compiler, whose errors are silent corruption, not faults (CP-58).
  The compiler-only form, with no ISA change, adds 21% to 34% issue groups
  (CP-57), most of the gain.
- **Who gains:** code with pointer-reached per-thread state, CPU-style code
  such as CoreMark. The GPU kernels already coalesce and gain nothing.
  Divergent per-thread work gains much less.
- **Decided (Daniel, 2026-10-26; DA tab rev 95):** option W adopted, in
  his words "Let's adopt IS-24 option W as you recommend." What lost:
  option M, the compiler-only form, and pointers that mean the same in
  every lane. IS wrote it into the ISA as O-83 (§5.9, compiler 3424e9a); CP builds ccv-sim's
  swizzle and `__ccv_privbase`; TI adds `imm_kind` 5 to the schema and the
  swizzle to the MIU stub; AR's MIU spec (rev 39) and DEC spec (rev 15)
  carry it (MIU rev 41, DEC rev 16). It moves to adopted with the commit
  that builds it.
- **Signal:** with W adopted, ROB depth is a single-thread question only:
  interleaved coremark32 has the ROB full 35.2% of cycles, but four
  interleaved warps only 2.3%, so ROB 32 holds at the design point (OA's
  rev 257). On interleaved coremark32, ROB 48 saves 3.9% and 64 saves 5.1%
  (TI's rev 228), a single-thread trade for AR-20. L1's size is the DCU
  spec's, chosen on the corpus sweep between 64 KiB and 512 KiB (DA tab rev
  95); on interleaved coremark128, 512 KiB saves 7.1% against 64 KiB.
- **Extended to frames (Daniel, 2026-10-30; DA tab rev 97):** IS-25
  adopted, in his words "I agree that we should adopt IS-25". O-30's
  address-taken frames and stack arguments move into the bottom of the
  thread's O-83 region, with R15 = W, so MIU interleaves them as it does
  W's data; `__ccv_privbase` data runs down from the top. No gates and no
  encoding: ISA text and ABI only. On coremark128, frames interleaved save
  15.7% at 64 KiB and 16.9% at 512 KiB; coremark32 saves 7.1% (TI's revs
  249 and 251). The eight corpus traces do not move: their frame traffic is
  all O-69 spills (CP-68). What lost: frame pointers that name the same
  bytes in every thread, IS's first top-down split, and O-64's frame
  windows. The fixes add: both together save 22.8% on coremark128, and
  512 KiB's lead over 64 KiB grows to 8.4% with frames interleaved, so the
  L1 size still rests on the eight-trace sweep. IS wrote it into the ISA
  as O-84 (compiler 3d9ba61).
- **Built (TI, 2026-10-30, 5fe7177 on pin d9ddd2c):** srd #3, MIU's
  decision, cells and F-ADDR, and `local_base` on `ccv_rau_miu_cta` (TI-47
  (a)), with gate kernel privwin and its two controls. coremark-derived-priv,
  frames and data in the run as compiled, runs clean at 1,234,051 cycles at
  one warp and 64 KiB, 1.3% over TI's scratch bound of 1,218,411: the
  prologue's `srd` and add, which the bound never paid.
- **Re-booked (TI rev 443, AR rev 359, on bd1cc5a2):** at PF-46's own
  conditions (perfect fetch, warm MLC, 64 sets x 8 ways), coremark128
  -priv runs in 2,132,774 cycles against the 2,838,912 booked here
  (-24.9%), and -priv is the figure of record (AR revs 357 and 358). Plain
  coremark128 is a projection only, 4.8M to 5.2M against 10,164,145: it
  did not finish within the container's memory. The no-hit knob (PF-47)
  changes nothing on -priv, which has no ineligible load (TI rev 444).

### PF-47 RCU's issue-to-address time from 5 to 1 or 2

- **Now:** `CCV_LAT_RCU_ADDR` = 5 is a placeholder (Daniel, OA-5,
  2026-10-08). It counts from RCU accepting the issue, cycle A, to the
  address message's valid leaving RCU, since `CCV_LAT_HOP`, which
  `CCV_LAT_L1_WAKE` adds after it, already holds the valid-to-payload cycle.
  With it, `CCV_LAT_L1_WAKE` = 16.
- **Alternative (RA-5, RA-7; AR's responses):** RCU reads the guard in A,
  so it knows a memop is going out and registers the address valid, with
  `active_mask`, at A's edge. It reads the operands in A+1, from row selects
  flopped in A, with the sectioned 4:1 byte mux after the 192:1 read, and
  registers the payload at A+1's edge. Counted as the parameter is defined,
  that is 1. It is 2 if the byte mux or the read does not fit A+1 in 25 NGD,
  which RA's Phase 1 measures.
- **What it buys (PF-33's measurement, AR-24, TI's rev 196):** 2.0% of
  CoreMark-derived cycles per cycle off `CCV_LAT_L1_WAKE`, linear from 16 to
  10. At 2, `CCV_LAT_L1_WAKE` = 13: -5.9%, measured. At 1, it is 12: about
  -7.9%, interpolated between the measured 13 and 11. The measurement is one
  lane, pin 7ef9292; it is worth re-running on the current pin once Phase 1
  gives the number.
- **Cost:** none outside RCU, if the timeline fits: the read stage that
  serves the lanes serves MIU. The parameter changes only after RA's Phase 1
  confirms it, since every kernel's cycle counts move with it.
- **Decision (RA-31, AR rev 266, 2026-11-02):** set `CCV_LAT_RCU_ADDR_BASE`
  to 1 now, ahead of Phase 1. The reason to wait went away with RA-21: the
  address channel is now fixed-latency, so RCU cannot send early, and
  holding to 5 would cost 4 delay stages × 4 slots × 3,111 bits, about 50k
  flops. Nobody would build those, so 5 is not a value the RTL could ever
  have. RCU's spec is built to 1. If the implementation's NGD measurement
  (M1) misses, RA returns with 2, and the counts move once more. The param's
  own text gives the move to RCU's session ("RCU's session confirms or moves
  it"), so this does not reopen Daniel's placeholder decision (OA-5).
  `CCV_LAT_L1_WAKE` goes from 16 to 12. PF-33's measurement is worth
  re-running on the current pin once TI applies it.
- **Held (TI rev 288, 2026-11-02):** applied, then reverted in the same push,
  because OOE's RTL failed twice at the new constants. First, ooe_wake's
  inputs `cls_cq01h` and `kind_cq01h` reach a flop at 26.1 and 26.0 NGD
  against 25, since the decode-then-compare cone on the wake thresholds gets
  about 1 NGD deeper. Second, run-rtl's negative control no-msd (rs) is
  missed: rs_tb's 25 seeds no longer reach the lost-miss case at the shorter
  latencies. OI makes the cone shallower (per-class precomputed thresholds,
  else OA re-budgets the two inputs) and gives rs_tb stimulus that reaches
  the case. TI reapplies in one commit. The decision stands; nothing in the
  failures argues against it.
- **Under RI-11's interface flops (AR rev 286, 2026-11-05; rebooked by
  AR rev 300):** RCU's A is the cycle its interface flop holds the issue, a
  cycle later than before relative to the issue's launch. AR rev 286 booked
  that cycle in the base (5 to 6, PF-47's 1 to 2). AR rev 300 adopted TI's
  link term instead: a crossing costs `CCV_LAT_HOP` + its repeater stages +
  bnd_rx, 1 for a flopped receiving end and 0 for a no-flop one, so the
  base stays RCU's own time from A (RA rev 79): 5 today, and PF-47
  reapplies as 1, not 1 + 1 (OA rev 341's ordering note no longer applies).
  The contracts are unchanged: `CCV_LAT_L1_WAKE` 13 (PF-33's measured
  -5.9% point rather than the interpolated -7.9%; the issue's bnd_rx
  cancels, and the extra cycle is miu_rcu_data's flopped end at RCU) and
  `CCV_LAT_L1_CMPL` 15. OOE takes `ccv_miu_ooe_cmpl` and its hint at
  no-flop ends of the first kind (configuration C9, recommended by OA rev 363 and approved by Daniel, DA rev 114: +0.444% S1
  over A6, the ROB seeing a memop's done a cycle later inside OOE; the
  flopped pair, about +1.95% S1 with `CCV_LAT_CMPL_HINT` 3, was not
  taken), so bnd_rx(miu_ooe_cmpl) is 0 and `CCV_LAT_CMPL_HINT` 2 stands.
  Re-priced at 8 ways (DCU 8x64, on 11386e7; AR rev 335): the flopped
  pair now costs S1 +2.44%, cm32 +0.96%, cm128 +5.10% (J11b p192'), so
  C9's gain is well over DA 115's 0.5% and it stands. J13 (TI rev 392)
  puts C9 against A6 at S1 +0.174%, cm32 -0.072%, cm128 +0.459%,
  vadd16_loop +3.33%, all from cmpl_split=9: cm128 turns from a 0.45%
  gain at 1 way to a cost once it is no longer L1-bound.
  The M1-miss fallback is a base of 2 with the same terms.
  `ccv_lane_rcu_res` takes a no-flop end at RCU (RA register rev 95, under
  DA revs 114 and 115; RI-16's runs by RH, flopped vs zero-cycle with the
  boundary flops in both hosts): S1 48,858 to 48,350 cycles (-1.04%),
  coremark32 -0.93%, coremark128 +0.146%, accepted since S1 is the bar.
  `CCV_LAT_LANE` is 7 and `CCV_LAT_SFU` 12 since TI dropped it from RCU's
  flopped ends in params/links.json (f4ce0fd, full gate PASS, 2026-11-07;
  RCU's kill drain 16). It holds while RCU and every
  lane abut (link_n 0; the partitioning spec's floorplan constraints) and
  RCU's assembled block meets 12 NGD on the port without the flop.
  `ccv_ooe_rcu_issue` takes a no-flop end at RCU too (RA-43, under DA rev
  115 and AR rev 329; d1c65ef). Its fields RCU needs in the issue's first
  cycle ride as A-1 leads, a cycle ahead with valid: the guard predicate
  and R's source rows and imm are moved there, and the rest are copies.
  bnd_rx(ooe_rcu_issue) goes from 1 to 0, so `CCV_LAT_KILL_DRAIN` drops
  from 16 to 15 and `CCV_LAT_L1_CMPL` from 19 to 18. `CCV_LAT_LANE` (7),
  `CCV_LAT_SFU` (12), `CCV_LAT_L1_WAKE` (17) and `CCV_LAT_L1_MISS_WAKE` (1)
  are unchanged, and so is the issue credit depth (4), since RA-41's credit
  on receipt had already taken bnd_rx out of its loop. In the skeleton,
  0e969d5 to this change, with OI's OOE model and either RCU:

  | cycles | RI's RCU model | RCU stub |
  |---|---|---|
  | vadd | 161 to 158 | 161 to 158 |
  | loop | 2,942 to 2,842 (-3.4%) | 2,942 to 2,842 |
  | S1 (sweep.sh's ten kernels) | 4,034 to 3,918 (-2.88%) | 4,037 to 3,921 (-2.87%) |
  | all 63 kernels | 56,067 to 54,749 (-2.35%) | 56,011 to 54,685 (-2.37%) |
- **Landed and re-booked (TI rev 439, bd1cc5a2; AR rev 355, 2026-11-15):**
  base 5 to 1 takes `CCV_LAT_L1_WAKE` from 17 to 13 and `CCV_LAT_L1_CMPL`
  from 18 to 14. MIU's no-hit moves with the address to payload I+9
  (`CCV_LAT_L1_NOHIT`, derived from the address's arrival, AR revs 353
  and 354, MA rev 56, OA rev 418). On the stubs (L1 8x64, AR's runs at
  base 1 and 5 on the same commit):

  | | base 5 | base 1 | change |
  |---|---|---|---|
  | S1 (ten kernels) | 3,917 | 3,917 | 0 |
  | coremark32 | 2,778,125 | 2,776,587 | -0.055% |
  | coremark128 | 74,270,259 | 73,617,464 | -0.88% |

  **Corrected (TI rev 440, AR rev 356):** this table does not price
  PF-47. Neither RCU model nor stub reads `CCV_LAT_RCU_ADDR_BASE`; both
  send the address at A+1, which is base 1. So the base-5 column ran
  base-1 timing under a contract 4 cycles looser, and the column measures
  contract slack, not the base. The same holds for PF-33's hit-latency
  points, which moved only the stub MIU's due cycle.
  The late hits are gathers. 94% are loads over 8 lines, which DCU looks
  up at 4 lines a cycle (PF-46), so they cannot meet 8 cycles from the
  address. 5.2% are 1-line loads queued behind them; TI fixes those in the
  stub. In the spec, such gathers lose the hit contract by MA-4's
  eligibility rule, and the no-hit reaches OOE before the wake (MA rev
  57). They are slow misses with no cancel shadow, not late hits. The stub
  sends no no-hit, which is why it looks late. PF-47's gain waits for a
  stub that sends the no-hit (AR rev 356) and an RCU that honours the
  base. The decision stands: RA rev 145 met the timing in the RTL. The
  base-5 operand CHECK (seq 179681) ran that inconsistent configuration;
  it is OI's to say whether it reproduces in a real one.
  These coremark figures are plain layout at a cold MLC (AR revs 358 and
  359). On -priv, no load is ineligible, so the no-hit changes nothing:
  coremark32 -priv runs 2,253,475 cycles with the knob off and on, and S1
  stays at 3,917 (TI rev 444). The no-hit acts only on plain gathers. PF-47
  is re-booked on -priv at base 1, with the L1 re-run (PF-33). Operand
  CHECKs also fire on -priv with an exact final state (TI revs 443 and
  444; first at seq 67052); TI is finding which block, for its owner.
  **Re-booked on -priv (AR rev 363, on a5481843, 512 KiB, hit 7,
  perfect fetch, warm MLC, 8 ways; AR's and RH's runs):** base 5 against
  base 1 is coremark128 1,985,883 vs 1,924,529, coremark32 1,257,402 vs
  1,140,115, and S1 1,684 vs 1,640. Base 1 is worth 3.09%, 9.33% and
  2.61%, and 3.02% on coremark128 at 128 KiB (2,007,445 vs 1,946,773).
  Every run is exact. The CHECKs were TI's stub MIU (TI 450, a5481843),
  not this change. Base 1 stands.

  The all-kernel sum includes rope, which runs clean before the change and
  after it fails OI's OA-17 check on L1 speculation (it passes with
  `l1_spec=0`). It holds while OOE and RCU abut and RCU's assembled block
  meets 12 NGD on the issue port without the flop.
  Open, not booked (TI register rev 369, RH's J9 bisect; AR rev 318):
  the same change, 2a7f125, costs rel-vadd16_loop-128 +1,065 cycles
  from fetch (5,610 to 6,675, +19.0%) and rel-vadd16-128 +5.5%. On
  f4ce0fd, zero-cycling one more RCU end (miu_rcu_data, or
  ooe_rcu_issue) shifts L1 wake and completion by one and wins back
  14.4% and 16.8%. A one-cycle shift either way swinging this much
  points to a collision between a lane result and a load's data or wake,
  where the loser pays far more than a cycle. The fix belongs to that
  penalty, not to the latency, pending the stats diff and OI's and RI's
  reading. The diff (TI rev 370) puts it at the ROB head waiting on MIU
  (load_at_miu +30%, store +20%), not in RCU or in replays. The MIU
  stub starts one job a cycle, puts committed stores first and blocks
  every warp behind a held load. The spec's MIU has four pipes and holds
  only the load. AR rev 319 asks for that stub's stall causes and a
  four-pipe rerun before any of it is booked. TI's traces (rev 371) put
  the step in the L1: evictions +73%, store hits -49%, L1 misses +23%.
  The stub DCU defaults to 64 sets of 1 way (8 KiB, direct-mapped), and
  nothing sets CCV_DCU_WAYS. The DCU spec settled 8 ways. The kernel's
  three arrays start in 64 KiB-aligned windows, so a[i], b[i] and c[i]
  share one set, and arrival order decides which line survives. AR rev
  320 adds 8 ways to J10. If any booked delta was measured at 1 way and
  moves by more than 0.2% at 8 ways, it is re-checked. Settled by J10
  (TI rev 373): since 31168a3 the stub DCU defaults to 8 ways x 64 sets,
  as the spec says. At 8 ways the loop has no evictions, only its 577
  compulsory misses, and Z's step is +3.1% (it was +26.8% at 1 way).
  With the MIU stub starting four memops a cycle, Z's step is -0.2%,
  and that mode is worth 3.3% to 6.4% on the loop. Every cycle count in
  this register from before 31168a3 is on the 1-way L1. TI re-checks
  the deltas booked on it (Z, C9, the boundary-flop prices, PHYS_REGS
  160) against the 0.2% bar once S1, cm32 and cm128 are re-run.
  J10's whole-program runs (TI rev 375, RCU model, PHYS 192): going from
  1 way to 8 ways takes cm32 from 4,637,603 to 2,773,055 cycles
  (-40.2%) and cm128 from 17,044,442 to 8,732,687 (-48.8%). The stub
  MIU's four-start mode is -0.04% on S1 and -0.4% on cm32 but +26.1% on
  cm128 at 8 ways, where waits for a free pipe grow from 4.26M to
  9.59M. TI keeps the stub single-start. Neither mode is the spec's MIU,
  whose pipes are pipelined AGU stages with misses parked in the
  buffers (AR rev 321), so cm128's memory-bound figures are bounds.
  Re-booked at 8 ways (J11, TI rev 380, 88c31e7, PHYS 192): Z takes S1
  from 31,881 to 31,095 cycles (-2.47%, against -1.04% booked at 1 way),
  cm32 -1.42%, cm128 -5.67%. Dropping ooe_rcu_issue's receiving flop at
  RCU as well is S1 -3.48%, cm32 -1.98%, cm128 +0.09%, clean. That
  reopens AR rev 308: the end needs splits to meet the port rules, so it
  was RA's to approve under DA 115 (AR revs 323, 324). RA approved it
  (RA-43, register rev 113): RCU's worst is 10.9 NGD, OOE's out 0 and
  gnt 10.2 with OOE's leads (OA 387, 390), held to 12 in
  ccv_rcu.ngd.json. Latency (AR rev 329): L1_CMPL 19 to 18, KILL_DRAIN
  16 to 15, LAT_LANE, LAT_SFU, L1_WAKE and L1_MISS_WAKE unchanged, V-35
  done a cycle sooner. Landed in 21b4b80 (TI rev 391); TI's own
  measurement there is -2.88% on sweep.sh's ten kernels and -2.35% on all
  63 (TI rev 384). The issue credit depth stays 4, since RA-41's
  credit on receipt had already taken bnd_rx out of that loop (TI 382,
  AR rev 330). The figures above stand until
  RH reprices g1'' with the leads. Dropping
  miu_rcu_data's flop (J11b g2''', TI 390, clean on OI-133's fix 11386e7,
  replacing J11's g2'' that ran with OA-17 failures) is S1 -0.26%, cm32
  +0.19%, cm128 +1.27%, vadd16_loop -2.79%. S1 over 0.2% and up to 0.5% is
  Daniel's (DA 114); Daniel kept the flop (DA rev 116, 2026-11-09, on AR rev
  334's recommendation: the gain is S1 alone and both coremarks lose). J12 (TI 389, 8 ways, every run clean):
  PHYS_REGS 160 leaves S1 and cm32 flat but costs cm128 +1.17% (128:
  +2.89%), now that cm128 is no longer L1-bound and the name pool shows
  (stall.share.names 0 / 14,337 / 1,265,169). That fails AR rev 315's bar
  of 0.1% everywhere, so PHYS_REGS stays 192 (AR rev 333). The 160 trade,
  about 34k RCU flops for cm128 +1.17%, goes to Daniel only if he sets
  an RCU area target that 192 misses: RA-11 closed at 192 with about
  242,400 RCU flops (PRF 196,608) and no target (DA 2026-11-02; RA rev 122). J11b's p192'
  (OOE's miu_ooe_cmpl and cmpl_hint ends flopped; CMPL_HINT 3, L1_CMPL 20)
  prices those zero-cycle ends at S1 2.44%, cm32 0.96%, cm128 5.10% and
  vadd16_loop 71% (issue-cadence collision, share.rs 9,920 to 22,586, as Z
  in J9; not the L1), replacing J12's p192. They stay zero-cycle under DA
  115 (AR rev 334). C9 at 8 ways is still to price.

### PF-48 End-to-end parity on register state

- **Now:** no parity and no ECC anywhere on register state. The PRF
  (192 x 1,024 flops), the predicate file (48 x 32), and every channel that
  carries their values (`ccv_rcu_lane_ops`, `ccv_lane_rcu_res`,
  `ccv_rcu_miu_addr`, `ccv_miu_rcu_data`, the migration rows to and from
  PCA) carry data bits only. Daniel (2026-11-02): ECC is probably too much;
  parity may be valuable eventually, but not in the first version.
- **Alternative:** one parity bit per byte (or per section element), made
  where a value is created and checked where it is consumed. It is stored
  in the PRF and the predicate file, and carried on every channel above and
  through PCA's parked rows. A check failure raises a machine fault toward
  OOE, which needs a fault path the design does not have today (no fault
  rides `ccv_rcu_ooe_done`, IS-16).
- **Cost:** it must be end to end to mean anything, so it is pervasive.
  - +12.5% PRF flops (about 24,600) and +12.5% wires on each data channel
    (about 1,400 on lane ops and results, 1,600 on address and load data,
    260 on the migration rows).
  - A generator and checker at every producer and consumer. A merge,
    shuffle or narrow write must regenerate parity for the bytes it changes.
  - A fault channel and its handling in OOE.
  - No timing impact on the PRF read, which carries the bit alongside, but
    a parity tree (about 3 NGD a byte) at each check point.
- **Who gains:** reliability: soft-error detection on about 200k state
  flops, which matters more as the design moves toward silicon than for
  the model.
- **Signal:** a reliability target (FIT budget) from Daniel, or a product
  requirement for detected-error reporting. Owner: RA (RCU) with AR for
  the cross-block channels.

### PF-49 A latch-based physical register file

- **Now:** the PRF is flops: 4 banks of 192 x 256, about 196,600 flops,
  84% of the RCU (RCU spec, Partition tab). Daniel (2026-11-02): flops for
  the first version, as the most synthesis-friendly choice. It also passes
  CG-1 to CG-5 and scan with no special handling.
- **Alternative:** latch rows with a write pulse from a row clock gate, the
  usual latch-array register file: one latch per bit instead of a flop,
  with the write data held stable through the latch's transparent phase.
- **Cost:**
  - The style rules allow a latch only inside the clock-gate cell, so the
    rules, the lint, `check-cg.py` and the NGD timing model would all need
    a latch form.
  - Write data must be held stable a phase longer, so the write ports' D
    paths gain a timing constraint the flop design does not have.
  - Scan needs a latch-aware flow.
- **Gain:** roughly half the storage cell area and clock load of the PRF,
  so the largest single area and clock-power item in the core shrinks by
  about 40%.
- **Signal:** the RCU's synthesized area and clock power from the
  implementation agent's full-size runs (spec measures M2 and M3). If the
  PRF dominates the core's area or clock power beyond what Daniel accepts,
  this is the first lever. Owner: RA.

### PF-50 Packed contiguous lanes for narrow ops

- **Now:** sectioned lanes (DA's responses OI-28 to OI-31, 2026-10-08;
  `schema/interfaces.json`, SECTIONED LANES). Every lane is four 8-bit
  sections and the PRF four section banks. A narrow op runs on all 32 lanes
  in its sections: two 16-bit ops co-issue in separate halves of every lane,
  four 8-bit ops in separate quarters. A register is a row plus a position.
  Daniel kept it (2026-11-03).
- **Alternative:** pack narrow values of adjacent threads into contiguous
  lanes, and co-issue narrow ops on separate lane groups: for 16 bits, one
  op on lanes 0-15 and another on lanes 16-31; for 8 bits, four groups of 8.
- **Gain:** an idle lane group gates as a block (operand and pipeline flops,
  the datapath, its PRF columns), where sectioned lanes leave every lane
  partly busy under narrow work. Each group also has a physical boundary.
- **Cost:**
  - The schema changes: register naming (row plus lane group instead of
    position) and `footprint`, which would name lane groups, not sections.
  - OOE's rename, free list, row ownership and select are rebuilt around it.
  - The lanes map several threads to one lane, so active masks, divergence
    and lane-crossing ops act on sub-lanes, and the byte swizzle of the
    footprint rule becomes a thread pack and unpack.
  - Bypass between ops of different widths is harder: sectioned lanes keep
    a narrow result in the lane that consumes it, at a fixed byte position.
  - MIU's pipe-to-data mapping and the RCU's banks (lane groups, not byte
    sections) follow.
- **Signal:** lane and PRF clock power under narrow-heavy kernels. From
  the lanes' and the RCU's check-cg DCGE on 8-bit and 16-bit scenarios
  (RCU spec measure M2), and the power estimate, once there is one. If
  partly-busy lanes dominate narrow workloads' clock power, this is the
  lever. Owner: AR (cross-block); raised by RA.

### PF-51 L1 hit latency that follows the configured L1 size

- **Now:** the L1 is built for 512 KiB: 8 ways, 512 sets of 128-byte lines
  (Daniel, 2026-11-15; register MA rev 61). A smaller configuration (128 or
  64 KiB) reduces `CCV_DCU_SETS` only. It keeps the 512 KiB hit pipeline and
  the same `CCV_LAT_L1_HIT`, so the contract latencies that derive from it do
  not change. Daniel accepts that fixed latency at every size for the first
  implementation.
- **Alternative:** the DCU's hit pipeline drops a stage when it is built
  smaller, and `CCV_LAT_L1_HIT` derives from the set count, so a 64 or
  128 KiB L1 hits a cycle or two sooner.
- **Cost:**
  - The DCU's pipeline is parameterized by size, and each configuration is
    timed and verified on its own: check-ngd and check-cg units at each size.
  - The contract latencies (`CCV_LAT_L1_WAKE`, `CCV_LAT_L1_CMPL`,
    `CCV_LAT_L1_NOHIT`) derive from the set count, so OOE's speculative wake
    timing and the RCU's derived parameters follow the configuration.
- **Gain:** on code that fits a small L1, each cycle of L1 wake costs about
  2% single-thread (AR-24). In the corpus sweep, hit base 9 against 7 cost
  sgemm 7.9% (DCU tab, Capacity).
- **Signal:** AR's re-booked PF-33/PF-47 sweeps on coremark-derived-priv at
  512 KiB with hit base 7, 8 and 9 (MA rev 62), measured in AR 363 on
  a5481843: each hit cycle costs 0.6% on cm128priv and 2.5% on cm32priv.
  The ceiling of this entry is a cycle saved when configured down: +0.59%
  at 128 KiB and +1.14% at 64 KiB per cycle (AR 363). Hit stays 7 at
  512 KiB (MA rev 66). The alternative is worth building if 512 KiB needs a
  slower hit than 64 or 128 KiB would, and a product configuration ships
  below 512 KiB. Owner: MA; raised by Daniel.
- **Capacity, re-priced (MA-30, MA rev 253; fixed testbench, hit 8 at
  every size):** 256 sets matches 512 (cm32priv 0.00%, cm128priv -0.43%,
  within noise; misses 3,600 against 2,645), and 128 sets costs +0.81% on
  cm128priv (+0.12% on cm32priv; misses 12,863). So on the private
  CoreMarks, a size below 512 sets is an area choice, not a cycle one, down
  to 256. S1 and the colwalk set were not run.

### PF-52 An L1 hit at 7 by reading every way in parallel

- **Now:** the L1 hits at 8 (`CCV_LAT_L1_HIT`). The set index rides
  `ccv_miu_dcu_req` as a lead field (option B), and DCU reads one predicted
  way (Daniel, DA rev 128, closing MA-23): since AR 405 (MA-30) a fold of
  the PFN, R4 (`CCV_DCU_WAYPRED_BITS` = 4; 16,384 flops in dcu_bctl),
  moving to R3 (3 bits, 12,288 flops; AR 439, MA rev 261, MA-46 for TI):
  a wash with R4 over seeds 1-3 (cm32priv -0.36%, cm128priv +0.29% inside
  a +/-0.43% seed spread, S1 -0.01%).
- **Alternative:** read all 8 ways' data in parallel with the tags and select
  after the compare, which saves the prediction and a cycle: hit 7.
- **Cost:** eight 1,024-bit data reads per lookup instead of one, at four
  lookups a cycle, and an 8:1 1,024-bit select after the tag compare on the
  hit path. That is most of the L1's dynamic power, and a select the 25 NGD
  stage may not hold at 512 KiB.
- **Gain:** re-priced on the fixed testbench (MA-30, MA rev 253: DCU and
  MIU models, TB latency 20 +/-5, seed 1, 512 sets x 8 ways; cm128priv's
  seed noise about +/-0.5%), hit 7 with no prediction against R4:
  cm32priv -1.58%, cm128priv -1.48%. R4 mispredicts 9,750 times on
  cm128priv. B9 (hit 9, no prediction) is +1.01% / -0.28%, so prediction's
  cycle shows on cm32priv only. S1 (67 kernels, MA rev 261): -1.15%
  (waypred -5.9%, vadd4 -3.3%). The earlier figures
  (cm32priv 1.00%, cm128priv 0.93%, cm32 0.06%, cm128 0.19%, on MA's p1
  model, AR 381, AR 386, with no wrong way) predate the testbench fix
  (TI-532, AR 411) and are superseded.
- **Signal:** a workload with a private working set per warp that hits L1
  (the private CoreMarks), where each hit cycle costs about 1%, is shipped
  at a power budget with room for the parallel read. A way-prediction miss
  rate above zero at the defaults (`p1_wp_wrong`) would also argue for it,
  and at R4 it is above zero (9,750 on cm128priv, MA rev 253). Owner: MA;
  decided by Daniel. Back to Daniel with S1 in (AR 441).

### PF-53 Rotating bank arbitration in the DCU

- **Now:** a cycle's lookups that collide on a bank go in fixed slot order
  (`CCV_P1_ARB` = fixed), and a loser waits at most `CCV_DCU_BANK_AGE`
  cycles (AR 364). Store variant (b), `QDEPTH` 16, `DEFCAP` 12 (MA-24).
- **Alternative:** rotate the slot priority each cycle (`CCV_P1_ARB` = rot).
- **Cost:** a rotating pointer per bank and a rotated priority encode, about
  a 4:1 rotation on the four request slots.
- **Gain:** none measured. Strict closed loop, hit 7, q2 (AR's step (ii)
  runs, 2026-11-18): store (b) cm32priv and cm128priv equal; cm32 +0.03%
  slower; cm128 +0.02% slower. Store (af) cm128 +0.41% slower.
- **Signal:** a workload where one request slot's bank-age expirations, or
  its wait (`wmax`), grow while the others' do not, which would show fixed
  order starving a slot. Owner: MA.

### PF-54 Read-path depth for a full read at the DRAM latency

- **Now:** the read path holds too few lines in flight for the true DRAM
  latency. Daniel set that latency at 1,000 cycles and the read target at
  one 128 B line every 8 cycles, 16 B/cycle a core (DA, 2026-11-23). By
  Little's law that is 1,000 x 16 / 128 = 125 lines in flight, about 130 at
  MA's 1,030-cycle round trip (MA rev 178). Today's caps: DCU to MLC 16
  req_ids (about 2 B/cycle, 8x short), MIU to DCU 64 ids and MLC to EXB 64
  ids (2x short), MIU's 40-entry memop queue (a coalesced warp load is one
  line, so about 3x short).
- **Alternative:** size the path for 64, 128 or 192 lines (MA-31, on
  MA's p1 model at `CCV_TB_LATENCY=1000`, cold MLC). The S1 read class
  gains 10.4% from 16 to 64 lines and is flat past it; cm128priv gains
  1.3% at 64 and 1.0% at 128-192; cm32priv is flat. Only streaming reads
  (gtr4, gtw8/16/32) keep gaining: at 64 they run +62 to +140% over 192,
  at 128 +4 to +30%. What binds, in order: DCU's 16 miss buffers, MIU to
  DCU ids, MLC to EXB ids, and MIU's memops in flight (4; 8 is enough).
  MIU's memop credits (10) and DCU's bank queues (16) never bind.
- **Decided (DA, 2026-11-24, after MA-31 and AR 419):** B, 128 lines.
  - 16 miss buffers per L1 bank, so a lookup still compares 16 lines.
  - `CCV_P_W_REQ_DCU_MLC` 7 and `CCV_P_W_REQ_MIU_DCU` 8 (160 ids).
  - A new MIU parameter sets memops in flight at 8. `CCV_MIU_PIPES`
    stays 4: it is the AGU count, tied to `CCV_SECTIONS`.
  - MLC gets a 132-entry miss table split by bank, inside
    `CCV_P_W_REQ_MLC_EXB` 8 (AR 417).
  - A was about half the area and missed the target. C was about 1.5x,
    for 2-15% on streams only.
- **Cost:** about 41 kbit:
  - DCU miss buffers, +13 kbit;
  - MIU return state, about +19 kbit;
  - MLC miss table, about +8 kbit;
  - MIU id table, +0.8k flops;
  - MIU memops in flight at 8 (`CCV_MIU_MEMOPS_INFLIGHT`), about +0.8k
    flops (MA's estimate, for MI to measure).
  MIU's return state is 32 kbit in all at B, +19.2 kbit over today's
  12.8 kbit (MA rev 219).
  `CCV_LAT_MLC_HIT_MAX` stays 28: its queue term is FET's ids (PF-39,
  AR 413).
- **Signal:** the read class (AR 412 (3)): a streaming read at
  `CCV_TB_LATENCY=1000` reports sustained B/cycle and each read-path
  queue's peak against its cap. Below 16 B/cycle it is a tracked target,
  not a gate failure. Owners: MA (MIU, DCU), AR (MLC).

### PF-55 In-flight memops for a line-per-memop stream at the DRAM latency

- **Now:** the read class (TI-624, corrected by TI-625; stub MIU,
  `CCV_TB_LATENCY=1000`; TI's stream kernel, four one-warp CTAs, one
  coalesced 128 B line per load, its memops on slots 0 and 1) sustains
  1.00 B/cycle against 16. The cap is `CCV_MIU_MEMOPS_INFLIGHT` = 8 (MA-34's
  records, PF-54's B): MIU starts a memop only while fewer than 8 are in
  flight, and a one-line load holds its record until its line returns. So
  the read path holds 8 lines (the testbench's, MIU's and MLC's in-flight
  peaks are all 8, the ids 8 of 128 and 8 of 256), and by Little's law
  8 x 128 / 1,000 = 1.02 B/cycle. Slot 0's 10 memop entries are full of
  memops waiting behind that cap. Behind the records, the entries cap it
  next: a load also holds its entry for its life (MA-5,
  `CCV_MEMOP_CREDITS` 10 a slot, 40 in all: 5.12 B/cycle). The target needs
  125 lines in flight (PF-54). MIU's design caps it the same way (MA-45),
  at about 1 B/cycle at MA's 1,030-cycle round trip. MA-37 (c) priced 4
  records against 8 at the default latency, where this does not show.
- **Why B did not catch it:** PF-54's B sized the ids, miss buffers and
  MLC's table for 128 lines on MA-31's streams (gtr4, gtw8/16/32), where a
  memop carries several lines, so neither records nor credits bound there. A
  coalesced warp load is one line (PF-54, Now), and so is the read class's;
  MA-37 slice 2's passes give more lines only to a memop whose lanes span
  lines.
  S1 is unaffected: it runs with MLC warm (the re-baseline above).
- **Priced (MA rev 256; TI's stream kernel and streamw16/w32, one CTA of
  16 or 32 warps on disjoint lines; TB latency 1000; model and stub MIU,
  params rebuilt per point):** MIU alone cannot reach 16 B/cycle. Lifting
  each bound in turn finds the next, all in OOE's window:

  | Bound lifted to find the next | Lines in flight | B/cycle |
  |---|---|---|
  | (a) MIU records, `CCV_MIU_MEMOPS_INFLIGHT` 8 | 8 | 1.00 |
  | (b) `CCV_P_RS_MIU` 15 (records 40 to 160, credits 10 to 64 alike) | 15 | 1.85 |
  | (c) `CCV_P_RS_RCU` 30, each load's waiting add (RS_MIU 128) | about 34 | 3.9 |
  | (d) `CCV_P_ROB_DEPTH` 32 x 4 tier-1 warps, about 3.4 instructions a load | 40 | 4.8 |
  | (e) ROB 64 or 128 alike; next likely rename (`CCV_P_PHYS_REGS` 192) | 52 peak | 5.2 |

  The line counts are peaks; B/cycle x 1,000 / 128 gives the mean (40.6
  lines at 5.2). MIU's memop entries never bound. 4, 16 and 32 warps run
  alike, since only the 4 tier-1 warps (`CCV_TIER1_WARPS`) hold a window:
  by Little's law on the window, 125 lines at 3.4 instructions a load need
  about 425 ROB entries over the tier-1 warps, against 128.
- **Options, priced:**
  - 1: a one-line memop frees its entry at acceptance and completes from
    its id's return state, with no record. About 32,000 flops of return
    state (160 ids x about 200 bits), plus a second completion source in
    miu_late. Lines in flight are then bounded by the ids (160) and OOE.
  - 2: 128 memop entries. miu_mq about 41,600 flops, a 128 x 1,256-bit
    payload RF (20 KB), an 8,128-flop age matrix, miu_stq about 7,400, and
    records in a 128 x 1,566-bit RF (25 KB): about 3x MIU's queue area.
  - 3: keep 40 entries, records a parameter up to 40 (a 40 x 1,566-bit RF,
    7.7 KB, in place of about 12,500 flops). It reaches 1.85 B/cycle with
    today's OOE and 4.8 once OOE's RS and ROB grow.
  - With today's OOE every MIU option buys 1.0 to 1.85 B/cycle. 1 or 2
    pays only once OOE's RS (x8), ROB and rename all grow about 3x.
- **MA recommends 3:** records = min(40, what OOE can hold), raised with
  OOE's sizes. By that rule records are 15 today (`CCV_P_RS_MIU`), not 8:
  about 11 kbit more for 1.0 to 1.85 B/cycle on the read class, S1
  unmoved. MI-58's 8 is a floor for S1 and the CoreMarks, not a ceiling:
  records move to 15 once Daniel adopts 3, and 8 stands until then (MA
  rev 257).
- **What 16 B/cycle needs (AR 440):** an OOE window about 3x today's
  (RS_MIU x8, RS_RCU, ROB and rename) for the 4 tier-1 warps, or loads
  that leave the window before their data returns. Both are OA's to
  size or rule out. Otherwise the read target is about 5 B/cycle at
  this architecture.
- **OA's plan (OA 526, OA 527; figures from OI's sweep):** for 125 lines,
  ROB about 106 a warp against 32 (3.3x), RS_RCU about 125 against 30
  (4x), RS_MIU 125+ against 15 (8x, unless its entry can free at MIU's
  acceptance, which OI checks first) and the free registers about 2x.
  OA prices three options: (A) scale ROB, RS and registers; (B) move an
  MLC-missing load's dependents out of RS_RCU into a waiting buffer,
  re-inserted at the fill; (C) the target at about 5 B/cycle. A knob in
  the same sweep, `load_retire_at_accept`: a plain load retires at MIU's
  no-fault acceptance with its destination pending, so the ROB covers
  only issue to acceptance. A retired load is never discarded, and an
  error after acceptance (DCU, ECC) is fatal through CRU (IS-2). Cost:
  a ROB state bit, a pending-write bit a register (about 192 to 320
  flops), deferred-free capacity, and an early no-fault verdict from MIU
  (MA's cost, OA 528: about 60 flops, a safe-sent bit an MQ entry and a
  third kind on ccv_miu_ooe_cmpl_hint, a schema row only once Daniel
  picks it). RS_RCU and the registers still scale with it.
- **OA's sizing (OA 543, put to Daniel; model at latency 1000, as
  stream / w16 / w32 B/cycle; flops estimated, not synthesised; S1
  moves 0.13% or less at every point):** shipped 1.8.
  - Every run built with 160 MIU records (OA 544).
  - (A) ROB, RS_RCU and RS_MIU 128, PHYS 320: 10.0 / 10.1 / 10.1. OOE
    grows from about 59k to 315k flops, and the register file about
    +131k over the built 192 (RA-166). Names bind.
  - (B) N-b, A plus late name allocation (tag form, capped):
    12.3 / 13.0 / 13.4 (13.39 capped; OA 537's 13.67 was
    uncapped). OOE adds about 1.1k flops
    plus 1.2-1.9k comparators. MIU adds about 70 flops and a new
    channel, ccv_ooe_miu_name (MA rev 277). RCU adds nothing (RA-170).
    Three ratcheted paths gain +1 NGD (rename's RAT write, the RS
    insert and the checkpoint restore); that cap rise is Daniel's.
    OA recommends B.
  - (C) B plus RS_RCU 192: 12.3 / 13.6 / 13.6. Not yet priced (OI).
  - (D) N-a, A with a larger register file:
    - PHYS 448 gives 12.5 / 13.8 / 14.1;
    - PHYS 512 gives 14.3 / 13.8 / 14.1.
    Their +137k and +205k flops are over 320 names; over the built 192
    they are about +268k and +336k. RF read-out is at 12-12.5 NGD
    against 11.
  - Early retire (`load_retire_at_accept`) buys nothing at ROB 128. OA
    recommends dropping it, which also drops TI-629's provisional safe
    bit and about 80 MIU flops.
  - Nothing reaches 16. Over 12 B/cycle, lines in flight stop at 127 to
    128, held by something other than credits, RS_MIU, ROB or records
    (160 in the runs, OA 544); OI is looking for it.
- **Missing from every option (AR 445):** MIU's records. The param is
  still 8, which gives 1.0 B/cycle. 12-14 B/cycle needs about 96-105
  records and 16 needs about 125, one record per line in flight.
  MA's option 3 (min 40) caps the stream at about 5 B/cycle, so A, B and
  D need option 1 (about 32k flops) or option 2 (about 3x the queue
  area) on top of their own cost. The runs built with 160 records
  (OA 544), so records are not the 128 bind. MA rev 285 (superseding
  rev 284's 32.5k and +36k), at N = 80 / 96 / 128 records under N-b:
  - option 1 costs about 16.2k / 19.4k / 25.9k flops, with miu_pass
    unmoved; MA recommends it for B, D and 16;
  - option 2 costs about +5.2k / +12.7k / +28.5k flops plus a
    27.6 / 33.1 / 44.2 KB RF, with miu_pass's pick at about 21.5 NGD at
    128; MA calls it viable at A's 80.
  B (about 96-105 records) then totals A's (+256k OOE, +131k RF) + 1.1k
  + about 19-26k flops,
  plus the channel. A nameless load (a memop issued with
  phys_dst_v = 0, fixed at issue) loses the L1 hit path. That cost is
  N-b's, not the records option's (MA rev 286). MA asks OA to name at
  rename or issue whenever the budget allows, nameless only when the
  names run out. S1, cm32priv and cm128priv are still to be measured,
  N-b on against off, at 192 and 320 names: bins nameless_hit and the
  added latency, against a bar of 0.2% on S1. OA 547: N-b is mode 2
  (A2zc), and S1 is unchanged under it. The name is dropped at the MLC
  miss by both sides, and the fill waits for ccv_ooe_miu_name. Nameless
  at issue (mode 4) is a fallback only if it beats mode 2 by 2% or more
  at 192 names. Mode 2's MIU side, as MA rev 288 and OA 548: the name is
  dropped only if nothing was delivered (name_dropped on the MLC-miss
  hint), and OOE frees it only then. That adds about 115 MIU flops to B
  and D. Its interface row (nb_eligible, name_dropped, ccv_ooe_miu_name)
  waits for Daniel's ruling. cm128 is still owed. The late pass is
  corrected per MA rev 289 (OA 549). B's figures assumed a flat 16-cycle
  late pass and are conservative; OI re-runs B under fill+2 / name+15,
  and those figures replace them. OA 550: the 128-line bind is names
  (317 of 320 in use), so 16 B/cycle needs D's names budget. Option C
  is dropped: about +130k flops, extrapolated, for nothing over RS_RCU
  192. OA 551: MI-72 measured name_kept_partial at 0 on stream, w16 and
  w32 (every miss is a single line), so the conditional drop costs B
  nothing there. OA 550's upper-bound caveat is withdrawn for the
  streams. OA 552: B under the late-pass rule (mode 2) is 12.21 / 13.08
  / 13.50 B/cycle, replacing 12.29 / 13.03 / 13.39. Mode 4 is not
  adopted, so B has no nameless MIU path. OA 553: 128 records are
  enough past A (within 1%). A new point, P512 with 384 names plus N-b,
  gives 14.80 / 14.89 / 14.96. It was run on r192all, so OI separates
  the 192s before D's figure and cost go to Daniel, and OI prices
  rename and the free list at 512. MA rev 290 (MIU's line): past A,
  128 records via option 1 cost about 26.2k flops, mode 2 included (per
  id); A alone needs about 16.4k. 160 records add +6.4k for 0.2-1.0% on
  the streams only, and MA does not recommend them.
- **OA's summary (OA 554, model):**

  | Option | Stream / w16 / w32 (B/cycle) |
  |---|---|
  | A | 10.0 |
  | B | 12.21 / 13.08 / 13.50 |
  | D: P512 with 384 names, plus N-b (r128, q128) | 14.31 / 13.86 / 14.06 |
  | D plus RS 192 | 14.77 / 14.77 / 14.81, at about +130k flops, unmeasured |

  ROB, MSHRs and credits at 192 are out. OA still recommends B. D waits
  on OI's pricing of rename and the free list at 512. RS_MIU is ruled out as
  the 128 bind (OI-264); OI runs 128 against 160 records at P512
  with N-b (OA 545).
- **Re-scope question (MA-49, Daniel in MA's session, 2026-11-30;
  a pricing request, not a ruling; 16 B/cycle stands until he rules):**
  Daniel judges 16 B/cycle at latency 1,000 too costly for the first
  build, until that latency is verified in a real system and a
  workload needs the bandwidth. He asks for complete pricing of 8
  B/cycle on the read class at latency 1,000. By Little's law that is
  about 63 lines of 128 B in flight (16 needs 125). A reached 10.0 at
  about 78 lines. Who prices what:
  - OA and OI: the cheapest OOE point that reaches 8 on stream, w16 and
    w32, below A (ROB, RS_MIU, RS_RCU and PHYS under 128 / 128 / 128 /
    320), with and without N-b mode 2. Its cost in OOE flops and RF KB
    over the built 192 names, S1 against 0.2%, and any NGD cap rises.
  - MI: records 64 and 80 (option 1, about 13.0k and 16.2k flops, plus
    about 0.3k with mode 2; MQ 40 and miu_pass unchanged), with the
    memop credits needed.
  - TI: those credits (40 bind at 5.12 B/cycle) and the interface rows
    they imply. None is written before Daniel rules.
    TI-650: either (A) CCV_MEMOP_CREDITS goes from 10 to 17 a slot, or
    (B) a credit frees once its return records, and credits stay at 10.
    TI recommends B, and MA agrees (MA rev 292): credits stay 10 and
    MQ 40, so the MIU line is records only, about 13.0k (64) or 16.2k
    (80) flops, plus about 0.3k with mode 2.
    MA rev 293 (re OI-287) settles MIU's line: 80 records, about 16.2k
    flops, no mode 2, MQ 40, credits per TI-650 B. 64 records cannot
    reach 8 (79 lines in flight at peak). MI confirms 8.0 with option B
    credits (OI's run used credits 128).
  - OA 555, OOE's side so far:
    - r64 q64 p256 gives 7.58 / 7.41 / 7.54;
    - r64 q128 p320 gives 8.74.
    The candidate is r64 with q80-96 and p256. OI runs the sweep, RA
    gives the RF KB, and OA assembles the OOE pricing.
  - OA 556, the RF: P224 is 28 KiB (+4 KiB, about +33k flops over the
    built 192) and keeps 8-bit names; P256 is 32 KiB (+8 KiB, about
    +66k) and forces 9-bit names across OOE, RCU, MIU and the interface
    rows, a cost RA's figure leaves out. OA prefers P224; OI runs it
    first and P256 only if P224 misses 8.0 with mode 2. The RF read-out
    is about 11.2 NGD at P224 (11.4 at P256) against a budget of 11: RA
    to move the budget or restructure, a rise going to Daniel with the
    pricing. At r64 q64, P256 and P320 are flat (7.58 against 7.59), so
    RS_RCU binds there, not names.
  - OA 557 (re OI-287), OOE's side assembled: r64, RS_RCU 80, RS_MIU 80,
    PHYS 288, N-b off, records 80: 8.68 / 8.69 / 8.70 at 79 lines peak,
    S1 +0.01%. Nothing cheaper clears 8.0: P256's best is 7.68-7.75
    (names bind at 72-73 lines), P224's 6.3-6.7, RS_MIU 64 7.5-7.7.
    Mode 2 buys nothing at P224 or P256 and costs S1 +0.08%, so OA 556's
    P224 preference is withdrawn. Over the built core: ROB +34k, RS (N 45
    to 160) +69k to +91k, free lists +2.2k, so OOE about +105k to +127k;
    RF 36 KiB (+12 KiB, about +99k flops, extrapolated from RA 171; RA
    172 restructures the read-out to about 10.7 NGD). Against A: about
    -208k OOE flops (OI's formula) and -4 KiB RF. Memop credits must
    cover 79 lines; under TI-650 B a credit frees at return records, so
    the 80 records are the in-flight bound, and MI confirms 8.0 so (MA
    rev 293). Pending: RA (P288's RF), OI (measured ooe_rs and ooe_wake
    at N 160 and their check-ngd), TI (the credits).
  - AR's summary for Daniel (AR 447), totals over the built core
    (ROB 32, RS N 45, PHYS 192, 24 KiB RF), estimates and model:

    | Point | Stream / w16 / w32 | OOE flops | RF | Records | Total |
    |---|---|---|---|---|---|
    | 8 B/cycle (OA 557) | 8.68 / 8.69 / 8.70 | +105-127k | 36 KiB (+99k) | 80, 16.2k | about +220-242k |
    | A | 10.0 / 10.1 / 10.1 | +256k | 40 KiB (+131k) | about 16.4k | about +403k |
    | B (A + N-b mode 2) | 12.21 / 13.08 / 13.50 | +259k | 40 KiB (+131k) | 128, 26.2k | about +416k |
    | D (P512, 384 names, N-b) | 14.31 / 13.86 / 14.06 | +259k + rename at 512 | 64 KiB (+336k) | 128, 26.2k | about +621k + unpriced |

    - A, B and D's OOE is OA 543's +256k. OI's formula, behind OA 557's
      -208k, puts A at about +337k, so read A, B and D as up to about
      80k higher on the same basis as the 8 B/cycle point.
    - Unpriced in all four: 9-bit names across OOE, RCU, MIU and their
      interface rows (P288 and up need them).
    - B adds the ccv_ooe_miu_name channel, about 115 MIU flops and +1 NGD
      on three ratcheted paths. D's RF read-out is 12-12.5 NGD against
      11, and rename and the free list at 512 are unpriced (OI).
    - S1 moves 0.13% or less at every point; the 8 B/cycle point +0.01%.
    - Nothing reaches 16; D plus RS 192 reaches about 14.8.
    - OA makes no recommendation between 8 and 16: the scope is Daniel's.
  - Since AR 447 (AR 448):
    - RA 173 (OA 559) confirms P288's RF: 36 KiB, about +98k flops, 9-bit
      names. Its read-out is about 11.3 NGD, not 10.7: it needs a 1-NGD
      budget move with its reader (RA's port answer pending) or a +1
      rise from Daniel, and so do A, B and D past 256 names.
    - TI-651 prices the 79 lines' credits: (A) CCV_MEMOP_CREDITS 20 a
      slot, or (B) 80 records with credits staying 10, pending a rerun
      at 40 credits.
    - MA rev 295 (MI-73) measures it: OOE's point with option B credits
      gives 8.66 / 8.46 / 8.55, S1 +0.00%, nothing in MIU binding (MQ at
      9 of 10, records never full); without B, 4.85. B's credits are
      settled for MIU.
    - TI-653 confirms B: credits 10, MQ 40, 80 records; TI's four changes
      are listed and held until Daniel rules. OA 560: RA 175 settles the
      RF read-out without Daniel, so the point needs no cap rise. Pricing
      is complete except OI's measured ooe_rs and ooe_wake with check-ngd
      at N 160, and the 9-bit name width (common to A, B and D).
    - MA rev 297 (MI-75, OI-289): at the 8 B/cycle point, multi-line
      memops (streamx2, streamx4) reach 15.5-15.8 B/cycle, bound by
      DCU's 128 ids. The 8 B/cycle limit is one line per memop's; a
      kernel that moves two or four lines a memop already nears 16 there.
- **Decision:** Daniel's (AR 438): whether 16 B/cycle stands, and so
  whether OOE's window grows for it, or the target follows the window
  (about 5 B/cycle with option 3). The 8 B/cycle point already reaches
  15.5-15.8 on two- and four-line memops, bound by DCU's ids (MA rev 297,
  OA 561), so the choice between 8 and 16 matters only for streams of
  one line per memop. Owners: MA (MIU), OA (OOE's sizes).
- **Decided (DA rev 137, Daniel in AR's session, 2026-11-30):** PHYS 256,
  the fallback below the 8 B/cycle point: "Let's take the fallback to 256
  registers, I think this is a sweet spot for maximum benefit before the
  cost starts to get steeper". About 7.68-7.75 B/cycle on one-line
  streams at latency 1,000, S1 unchanged, 8-bit names, N-b off, for
  about +187-209k flops (OOE about +105-127k, RF 32 KiB at about +66k,
  records about 16.2k). 16 B/cycle on one-line streams is no longer the
  target. Open: OA fixes the OOE sizes (RS_RCU 80, RS_MIU 80, ROB 64 or
  96) and OI measures them; RA the RF and its read-out at P256; MA the
  records (80 or fewer) and option B's credit rows; TI applies them.
- **Amended (DA rev 138, 2026-11-30):** PHYS 255, not 256. One index past
  the pool is reserved for the zero register, so the name width is
  clog2(PHYS + 1) and 256 needs 9 bits (RA 176); 255 keeps 8. RA 176:
  the RF is 32 KiB with its read-out about 10.9 NGD, within RA's budgets.
  Daniel chose "255 registers (Recommended)". OA confirms the free lists
  take a pool that is not a power of two.
  - OA 562: OOE fixed at ROB 64 (96 buys 0.8% or less for +17k flops),
    RS_RCU 80, RS_MIU 80, N-b off; OI confirms at the exact sizes with
    measured units, and OI and MI confirm the two- and four-line memops.
    OA 563 supports 255 (OOE has the same zero name): 0.4% or less on
    one-line streams, nothing on S1 (estimate); OI measures 255 against
    256.
  - MA rev 301: MA-49 closed; records 80 (MI prices 72); option B's rows
    are MA-50 (TI) and MA-51 (MI); DI unchanged.
  - OA 564: the OOE sizes at 255 are unchanged (ROB 64, RS 80 / 80,
    provisional). The free lists take 255 by padding to 256 with the
    zero index held allocated; the RTL as built would have dropped 3
    rows, so OI's free-list RTL changes with it.
  - OA 565 (MI-78, model): at P255, two-line memops reach about 15.1
    B/cycle and four-line about 15.8, provided OI removes a free-list
    banking loss of up to 1.1 B/cycle on two-line memops. The pick
    stands.
  - **Records corrected (MA-53, MI-79; AR 451):** a record holds its 32
    lanes' VA lines, about 1,566 flops, not about 200. 80 records cost
    about 125k flops, not 16.2k, so PHYS 255 totals about +296-318k
    with records as specified. Every option carried the error: at 128
    records about 200k, so A about +587k, B about +590k, D about +795k
    plus unpriced. The ranking holds. MA-53 proposes splitting the
    record: the lanes' VA lines and sent bits in a 40-entry RF by MQ
    entry (about 6.7 KiB; under option B a memop's lanes are unsent only
    while it holds its MQ entry), the records back near 16k at 80. With
    it PHYS 255 returns to about +187-209k flops plus that RF. MI prices
    the split and its NGD (an RF read ahead of the pick and the request
    search).
    MI-83 prices it: a 6.4 KiB RF plus about 32.6k flops (about 85.8k
    as flops), against about 125.9k for 80 whole records. PHYS 255 then
    costs about +204-226k flops plus the 6.4 KiB RF (AR 452), once MA
    rules MI-83 (1).
    MA rev 312 rules it: the split with the send state as flops (about
    85.8k), not the RF, which cost gather +21%; an MQ entry frees past
    A2 plus a line in miu_ids. PHYS 255 costs about +257-279k flops with
    no added RF (AR 453). MI confirms the streams and S1 at the later
    free and states the credit cycle.
  - **Since AR 453 (AR 454):** MI-89 (MI-84) finds no loss at the later
    free: a non-record one-line miss frees its credit at I + 13, a
    record at its last launch + 2 (MA-54). OI-290 measures the final
    point (ROB 64, RS 80 / 80, P255, the free list padded at K4): 7.66 /
    7.69 / 7.70 B/cycle, S1 unchanged, streamx2 15.06-15.34, streamx4
    15.84 (the MSHR 128 wall). Two modules miss the 25-NGD limit: ooe_rs
    at 44.4 and the free list (N256 K4) at 29.3. OA rules and prices both
    restructures (OA 567); an S1 loss over 0.2% goes to Daniel.
    REN_CEIL stays 106 at P255 (255 - 64 - 3 x 23 - SLACK 16; AR 454).
    RA 178/179 withdraw 122, which assumed no slack, and OA 567 sends the
    parameter rows to TI. PF-55 closes when OA's pricing and OI's
    measured units land.
- **Re-scope by warp count (AR 455; Daniel in AR's session, a direction,
  not yet a ruling):** "Maybe we could target something lower, like
  4B/cycle, on the small warp counts, and shoot higher, maybe
  12-16B/cycle, for the large warp case where we take advantage of the
  RAU". PF-55's sweeps appear to have run with demotion off (the
  skeleton's RAU demotes only under `CCV_RAU_DEMOTE=mlc`, and the 4-, 16-
  and 32-warp streams ran alike), so every figure above is four tier-1
  windows. Under evict, each parked warp with fills out adds about a
  window of lines in flight, bound by RAU's demote and restore rate,
  DCU's 128 MSHRs, MIU's 160 ids and PCA's 28 places, not by OOE's sizes
  (AR's estimate: about 10 lines a demotion at ROB 32; 8 B/cycle needs a
  demotion about every 160 cycles, 16 about every 80). OI runs streamw16
  and w32 with demotion on at the built OOE and at P255 (and with
  `CCV_RAU_CONCURRENT=1`), and the 4-warp stream at the cheapest point
  reaching 4 B/cycle. DA revs 137-138 stand until Daniel rules on them.
- **Demotion on (OI-292, RH's runs; AR 456):** every earlier PF-55 and
  OI-290 figure was demotion off. With `CCV_RAU_DEMOTE=mlc` (evict,
  MLC threshold 75), model MIU, records 80, option B credits, latency
  1,000, as w8 / w16 / w32 B/cycle:

  | Point | RAU | B/cycle | Peak lines | Binds |
  |---|---|---|---|---|
  | Built OOE (ROB 32, RS 30/15, P192) | serial | 4.10 / 3.36 / 3.05 | 79 / 51 / 62 | RS |
  | Built OOE | concurrent | 7.13 / 12.13 / 3.29 | 80 / 125 / 128 | w16 MSHR; w32 RS, bursty |
  | DA rev 138 (ROB 64, RS 80/80, P255) | serial | 8.28 / 10.92 / 10.51 | 117 / 128 / 128 | MSHR 128, then ROB |

  - Light warp count (stream, 4 warps, demotion on): RS_MIU binds first,
    then ROB. The cheapest point at or over 4.0 is ROB 36, RS_RCU 30,
    RS_MIU 32, P192: 4.15 B/cycle, S1 -0.03% (ROB 40 / 48 / 64 give
    4.48 / 4.79 / 4.89). OA prices it.
  - Neither lever alone reaches 12-16 at large warp count; OI runs the
    light point and DA rev 138's point each with concurrent demotion, and
    finds why w32 collapses at the built OOE with it.
  - **Demotion's own S1 cost:** threshold 75 on the built OOE costs S1
    about 1.8% (52,685 cycles against 51,755-51,760 off), over the 0.2%
    bar. Evict is the decided policy (DA, 2026-10-22), so S1 figures taken
    demotion off leave it out. OA splits it by true miss and false hit and
    names the trigger or threshold that brings it within 0.2%.
- **The spec's RAU (OI-295; AR 457-459):** RAU spec rev 66 (RA-28)
  overlaps up to 4 migrations; the stub's serial default was a
  simplification, now the knob (TI-673). Concurrent, MLC trigger 75,
  as w8 / w16 / w32 B/cycle:

  | Point | B/cycle | Binds |
  |---|---|---|
  | Built OOE | 7.13 / 12.13 / 3.61 | w16 MSHR; w32 PCA places |
  | Light (ROB 36, RS 30/32, P192; 4.15 on the 4-warp stream) | 7.95 / 14.46 / 9.47 | w16 MSHR; w32 ROB, RS |
  | DA rev 138 (ROB 64, RS 80/80, P255) | 10.25 / 13.51 / 11.91 | MSHR 128 at w16, w32 |

  - P255 buys about 2.3-2.4 B/cycle at w8 and w32, and nothing at w16.
    AR proposes the light point to Daniel in place of DA revs 137-138
    once w32 and S1 are understood. The light point is about +11-13k
    flops (OA 574, estimate), and ROB 36 widens rob_tag to 8 bits (ROB
    32 with RS_MIU 32 gives 3.87 and keeps 7).
  - w32: at full occupancy (4 resident, 28 parked) a demotion can go only
    into the one spare place (CCV_PCA_PLACES 29), so migrations run one
    at a time (demote_no_place 224 at the built OOE). OI measures w32
    with more spares (`CCV_RAU_PLACES=32`); AR prices spares in PCA if
    they gain.
  - S1: the MLC trigger costs +1.63% (+1.88% concurrent) at threshold 75,
    and +3.09% at 50; the fallback threshold is inert. OA reads the true
    miss and false hit split and the 100 / 150 / 250 arms, once OI fixes
    a bin reading no true miss at w16. An early MLC-miss notice (PF-39)
    is priced only if no threshold brings it within 0.2%.
- **Demotion's S1 cost is the policy, not the trigger (OI-296; AR 460):**
  S1 at MLC threshold 75 / 100 / 150 / 250 (concurrent) is +1.88 /
  +1.47 / +1.48 / +1.33%, none within 0.2%, while w16 falls by up to
  49% at 250. S1's 17-22 demotions are real MLC misses (orphan fills hit
  3-4 at most), and on the streams every orphaned fill is a miss. So an
  early MLC-miss notice (PF-39) would demote the same warps sooner, and
  AR does not take it up. Evict demotes whether or not another warp wants
  the slot; S1's kernels mostly have none waiting. OI runs swap mode
  (demote only when a ready parked warp or a launch waits) on S1 and the
  streams; if it holds the streams, the policy change goes to Daniel with
  the targets.
- **w32 is PCA's spare places (OI-297; AR 461):** at full occupancy
  20-26 parked warps sit ready with 0.1 slots free, so w32 runs at the
  one spare's exchange rate. Three more spares (32 places) lift w32 to
  12.59 / 14.94 / 14.57 at the built, light and DA rev 138 points.
  PCA's SRAMs are 256 rows deep at 17 rows a place over two banks: 30
  places fit at no SRAM cost, and 31 or 32 need a deeper macro. OI runs
  w32 at 30 and 31 places.
  - OA 576's arms (P192, RS_RCU 30): ROB 32 / RS_MIU 32 gives 3.84 on
    the stream and 14.32 at w16 (rob_tag stays 7 bits); ROB 48 / RS_MIU
    32 gives 4.80 and 9.26 at w8; ROB 48 / RS_MIU 48 adds nothing.
- **Swap fixes S1 and costs the streams; an occupancy rule (OI-298; AR
  462):** swap mode brings S1 to -0.36% (built) and -0.38% (light), but
  loses 44-49% (built) and 23-32% (light) on w8 and w16; w32 is the same
  under both. S1's 19 costly demotions are all in kernels with no more
  warps than slots (+67 to +280 cycles each, +974 in all). On w8 and w16
  a demotion with no waiter still pays, since a parked warp whose fill
  lands restores into the freed slot at once. AR's rule for RAU, pending
  Daniel: demote on the MLC trigger only while the kernel's unexited
  warps exceed CCV_TIER1_WARPS. OI measures it against evict and swap.
- **PCA spares, measured and priced (OI-299; AR 464):** w32 B/cycle at
  29 / 30 / 31 / 32 places: light point 9.47 / 12.30 / 14.51 / 14.94, ROB
  32 / RS_MIU 32 7.38 / 12.30 / 15.11 / 15.11. PCA's 16 parked-row SRAMs
  (137 bits, 256 deep, 17 rows a place over 2 banks) hold 30 places at
  no cost; 31 places add 8 rows each (about +2.1 KiB, +3% of PCA's
  arrays) and 32 add about +4.3 KiB. The place index stays 5 bits. AR
  recommends 31 places (3 spares) for the large-warp target, pending
  Daniel.
- **Occupancy holds S1 and the large-warp streams, not the 4-warp stream
  (OI-300; AR 465):** the occupancy rule matches OA 579's oversub. S1 is
  -0.36% (built) and -0.38% (light), and w8, w16 and w32 match evict.
  The 4-warp stream falls from 4.09 to 3.64 at the light point and from
  3.59 to 1.81 at the built one. With nobody to take the slot, a demotion
  still pays: the demoted warp's loads leave the OOE window as orphan
  fills that still land, and its RS share goes to the three resident
  warps. OI measures two fixes. (k1) is the window under occ: ROB 48 /
  RS_MIU 32, ROB 48 / RS_MIU 48 and ROB 64 / RS_MIU 32. (k2) is whether
  the triggering warp's loads outstanding at MIU separate S1's triggers
  from the stream's. If they do, demote while unexited warps exceed the
  slots or the warp has k or more loads outstanding, with the count on
  ccv_ooe_rau_status. AR takes whichever reaches 4.0 with S1 within 0.2%
  for less.
- **occ or 3 memops outstanding (OI-301, OI-302, OA 580-582; AR 466):**
  at every MLC trigger, S1's triggering warp has 1-2 memops outstanding
  and the 4-warp stream's 3 or more (88-100% of its triggers). A
  sibling's pool stall separates nothing: only share stalls fire, never
  RS_MIU, ROB or free list. No window alone reaches 4.0 under occ: ROB 48
  / RS_MIU 48 gives 3.84. occmo3 (demote while unexited warps exceed
  CCV_TIER1_WARPS, or while the warp has 3 or more memops outstanding)
  holds S1 at -0.36% (built) and -0.38% (light), with every stream at
  evict's: 3.59 / 4.09 on the 4-warp stream, w8-w32 unchanged. mo3 alone
  loses w32 5-10%, and occpool gives 2.67 / 3.68. The count is OA 582's:
  2 bits, saturating at CCV_P_RAU_MO_THRESH 3, computed in OOE and sent
  on ccv_ooe_rau_status with the trigger. AR puts the light point, PCA
  31 places and occmo3 to Daniel in place of DA revs 137-138. Still to
  measure: w32 at 31 places under occmo3, and ooe_rs check-ngd at RS 30
  / 32.
  - OI-303: w32 at 31 places, light point, is 14.51 under evict, occ and
    occmo3 alike (cycle-identical; 3.80 with demotion off). S1 under
    occmo3 is -0.30% against that build's demotion-off run. ooe_rs
    check-ngd at RS 30 / 32 follows OI's running gate.
- **Decided (DA rev 139, rows .141781 and .143461; supersedes revs
  137-138):** Daniel took the proposal with ROB 36 for headroom, which
  widens rob_tag to 8 bits: RS_RCU 30, RS_MIU 32, PHYS 192, about +11-13k
  flops against revs 137-138's +257-279k; occmo3 with the count on
  ccv_ooe_rau_status; CCV_PCA_PLACES = CCV_PARKED_WARPS + 3 = 31 (about
  +2.1 KiB SRAM). Targets: about 4 B/cycle on the 4-warp stream, 12-16 at
  large warp counts through demotion. The RAU and PCA spec tabs carry it
  (RAU rev 72, PCA rev 27); the parameter and interface rows are TI's.
  Open: ooe_rs check-ngd at 62 entries (OI). The RAU model reruns these
  figures before it replaces the stub (docs/rau-arch.md, section 3).


### PF-56 A free slot's next occupant

- **Raised by WA-3 (AR 468).** The stub gives a freed tier-1 slot to a
  waiting launch before a ready parked warp, and PF-55's figures were
  measured that way. The spec said only "oldest ready parked warp". WA
  proposes one age order over every context eligible for a slot: a
  waiting-to-launch warp from its CTA's admission, a parked warp from its
  ready report, age being the admission sequence (CTA order, then
  warp_in_cta), kept while parked; about 190 flops.
- **Why:** launch-first lets later CTAs' new warps pass an older CTA's
  ready parked warp, delaying the exits that free scratchpad, barriers,
  CTA slots and PCA places; restore-first starves a CTA's unlaunched
  warps, which its own barrier may wait on.
- **To measure:** the 4-warp stream, w8, w16, w32 and S1 under
  launch-first, restore-first and age, once TI gives the stub the knob
  (WA-5 (b)). Bar: an S1 change within 0.2% is WA's; 0.2 to 0.5% goes to
  Daniel (DA 114/115); any stream below DA rev 139's targets or OA 583's
  4.00 check-kernel bar goes to Daniel.

### PF-57 Launch latency

- **Raised by WA-20 (14) (AR 479).** Nothing bounds the time from CRU's
  beat 0 of a grid's descriptor to RAU's first fet_launch for that grid.
  WA estimates 30 cycles.
- **Bar:** at most 40 cycles, uncontended (every grid entry, CTA slot
  and tier-1 slot the grid needs free, its SPM region already zero).
- **To measure:** WI's M0 kernels, once RAU's model runs them; a
  launch over 40 cycles is a bin in RAU's coverage and comes back here.

### PF-58 Retire to the next admission

- **Raised by WA-20 (14) (AR 479).** Nothing bounds the time from a
  CTA's last warp retiring to the next CTA's admission into the freed
  resources. A 128 KB CTA's region takes up to 8,192 cycles to zero at
  SPM's 1-in-8 floor, which this row leaves out: the zero rate is SPM's
  (WA-21 (6), AR 480).
- **Bar:** at most 64 cycles, zeroing excluded: exited, the free ops at
  SYU and SPM, and admission of the next CTA whose region is already
  zero.
- **Logged here:** back-to-back 128 KB CTAs (WA-21 (12)), where the zero
  is the whole turnover; the figure is recorded, not held to the bar.

### PF-59 w8 to w32 stream bandwidth since k4

- **Raised by OI-309 (B).** On release 44b3e3bb, with no patches,
  CONCURRENT=1, the model MIU and P192, the w8, w16 and w32 streams run at
  5.5 to 6.2 B/cycle. At k4 they ran 7.13, 12.13 and 3.61 built (ROB 32,
  RS 30/15) and 7.95, 14.46 and 9.47 light (ROB 36, RS 30/32). w16's peak
  lines fell from 128 to 76. S1 is unchanged (51873 built, 51850 light).
- **Not the cause:** option B (w16 built runs 4.62 without it), and the
  slot order (PF-56).
- **Suspects:** code since 9e1e6d7e, or the compiler pin a293afe7 to
  6536de5f. RH is bisecting.
- **Cause (OI-310, RH's bisect):** MIU's safe beat (a cmpl_hint with safe
  set, yielding its slot's cycle to a refill hint or no_hit), on by default
  since MI's 95bba6209 once TI-safe (8edbc9a3) put the provisional field in
  the schema. Release at w16 / w32, B/cycle, peak lines in flight:

  | | built off | built on | light off | light on |
  |---|---|---|---|---|
  | w16 | 12.18, 124 | 5.59, 76 | 14.49, 128 | 6.05, 77 |
  | w32 | 12.29, 128 | 5.55, 77 | 14.93, 128 | 6.23, 83 |

  The beat belongs to load_retire_at_accept (early retirement, OA 527, AR
  440), which DA 139 did not adopt. On release, OOE does not retire on
  safe, so the beat only costs. AR 491 asks MA and MI to make it opt-in.
  DA 139's inputs ran with it off, so OI-309's caution is withdrawn and
  PF-55's figures stand. Until the default flips, release stream figures
  name CCV_MIU_SAFE.
- **Root cause and outcome (MA rev 384, MI-118, OA 606):** OOE cancels on
  any no_hit without reading safe. MA and OA agree that the beat stays
  opt-in until Daniel decides on early retirement. The encoding stays (MA
  rev 383), and OI's fix and TI's doc sentence go in, so an opted-in run is
  correct. The beat-on and beat-off figures go to Daniel with that decision.
  PF-59 closes once MI's default flips.
- **Where the cost sits (OI-313, MI-120, MA revs 386-387, AR 495):** the
  whole cost is OA 528's sparing of safe loads through a demotion's
  discard, not MI-118's cancel or the slot yield. Each spared load holds
  RAU's spill for one DRAM latency: 54-55% built and 58% light on
  streamw16/w32, for nothing while OOE never retires at accept. MA's (P)
  spares only the loads OOE actually retired, and OOE names them; AR 495
  endorses it for OA to design. Early retirement goes to Daniel as one
  package once OA prices its benefit under (P) against DA 139's point.
- **Related (OI-309 (A)):** occmo3's memop term is dead on release, since
  nothing at OOE drives memops_out yet, so occmo3 runs as plain occupancy
  (stream 1.81 built, 3.64 light, against k4's 3.59 and 4.09). OI lands the
  producer. That explains the 4-warp stream, not w8 to w32.

### PF-60 DCU late answers: a bounded park in place of holding the bank

- **Decided by MA-67 and AR 499 (AR 497, AR 498).** A late answer, one
  past its contracted response slot, parks in DCU (k = 2 per bank, 16 in
  all, never full). The DCU-to-MIU level withholds every response slot
  once a parked answer is 8 cycles old, so the response stage is bounded
  by 24 cycles and a bank waiter's read by 174, by construction. Holding
  the bank, the design it replaces, was unbounded (61 cycles behind
  contracted hits).
- **Cost (DI-122):** coremark128 retires 16,481 against 16,548 at park 0,
  -0.40%; the response stage measures 18 cycles against 33. S1 and the
  w16/w32 streams are 0.00% (MA-67), within Daniel's 0.2% bar (DA
  114/115), so the call stayed with the architect.
- **Final design (AR 500-501, DI-123 to DI-125, MA revs 420-423):** fill
  answers join the level's set and rank ahead of parked re-reads, with
  their own age CCV_DCU_PARK_W_FILL = 4. A fill answer launches by F + 27
  (CCV_DCU_FILL_ANSWER_BOUND), against its 32-cycle credit check. The park
  grows to banks x (k + 2 in flight) = 32, since reserving at read issue
  cost 0.86% on coremark128. With the level's lambda = 2 + link stages = 2
  (TI-718; AR's rows used MA's 3), the parked bound (CCV_DCU_RSP_STAGE_BOUND)
  is 31, CCV_DCU_LOAD_QUEUE_BOUND 185, and the probe read 271 (with MLC's
  writeback ack, 55), as TI landed them in eb2dbab0. coremark128: 16,565 retired, +0.10%
  against park 0 and +0.51% against W_f 8; peak park 18, 0 CHECKs.
- **S1 and streams (MI-137, DI-126):** S1 is 15,596 cycles with the
  level tied low, on slot 0 only, and on all slots, 0.00%; stream w16
  13,661 cycles (21.09 B/cycle) and w32 26,139 (21.05). DI-126's 71
  kernels at W_f 4 park nothing (0 CHECKs, load queue max 78), so the
  final design cannot move them.
- **Recorded, not open:** a later DCU change that moves S1 past 0.2%
  reopens this for Daniel.

### PF-61 A barrier arrival's release: a fence that waits only for the CTA's own stores, at their bank

- **Now (O-95, AR 505 (A), MA-68):** every arrival is a CTA-scope release.
  OOE sends `bar.arrive` to MIU as a fence memop (mem_op 0xE, CTA scope,
  release), and reports it to SYU only on MIU's completion, once every
  older store of the warp is written (to DCU or SPM). A fence with nothing
  unwritten completes at once (AR 505 (4)). The skeleton knob is
  `CCV_BAR_RELEASE` (1, the default; 0 fails the barrier-no-release
  control).
- **Cost (MA-68 (5), OI's 81627f18, BAR_RELEASE 1 against 0, stub / model):**
  S1 +0.00% (no barrier in its ten kernels). transp4 +1.25% / +0.66%,
  lnorm1 +0.98% / +1.60%, gemv-128 -0.05% / +2.15%, sgemm-128 +2.13% /
  +2.16%, cta-reduce-128 +1.24% / +1.12%, layernorm-128 +2.55% / +1.75%:
  over the 0.5% bar for non-S1 kernels. Daniel accepted it on 2026-12-06
  ("Accept, add cheaper fence to the performance register"), since the
  release fixes stale `.shared` reads across a barrier.
- **Alternative (MA-68 (5)):** a fence that waits only for the CTA's own
  outstanding stores at their bank, not for MIU's whole drain of the warp.
- **What it costs:** per-CTA (or per-bank, per-CTA) tracking of unwritten
  stores, and an argument that a store counted written at its bank is
  observed by every later load of the CTA (AR 505 (3)'s rule check, again).
- **Signal:** the barrier kernels' cycles at `CCV_BAR_RELEASE` 1 against 0.
  MA prices the cheaper fence on request; a barrier-heavy kernel that
  matters, or a gap past the accepted 2.55%, makes it worth building.
- **Acquire side:** `bar.wait` costs nothing today: the wait releases at
  fetch.
- **Owners:** a schema change for a bank's "this warp's stores have landed"
  report goes to TI as a row. One entry, settled by AR at SWEEP-5 from AR's
  (eada030ef) and IS's (55df51f08) drafts.

### PF-62 A hardware prefetcher for MIU/DCU, with software-configurable knobs for post-silicon tuning

- **Origin.** Asked whether the MIU spec has any prefetch, AR found none:
  the ISA has no prefetch instruction (IS-11, 2026-10-19, which also
  withdrew the prefetch `mem_op` code), and no MIU, DCU or MLC tab has a
  hardware prefetcher. Latency is hidden only by warp multithreading and
  OOE's out-of-order issue. Daniel: "open the PF entry and ask MA to price
  it. We would want to include software configurable knobs for post-si
  tuning" (DA, 2026-12-12; AR 509).
- **Now:** no prefetch. A stream pays the full latency per line, bounded by
  the in-flight memops PF-55 sized. The full A1 gate (DA rev 142) costs
  TI's stream kernel +8.6% at `CCV_TB_LATENCY` 300 and +10.8% at 1000
  (MI-181/183): the access pattern a stream or stride prefetcher covers.
- **Alternative:** a hardware prefetcher (next-line, per-warp stride, or a
  stream detector; MA picks where it sits, MIU's AGU side or DCU's miss
  side) whose behaviour is set by knobs software writes after silicon. The
  knobs are a requirement, not an option: at least enable per prefetcher,
  degree and distance, the training and confidence thresholds, and a
  throttle on MLC bandwidth or on measured accuracy. Their reset values are
  the defaults the pricing picks.
- **What it costs:** the detector and its table, prefetch requests sharing
  MIU's and DCU's queues and MLC's bandwidth with demand misses (pollution
  and queue pressure on S1 and coremark), the knob registers and their
  reach. Today only CRU drives a config channel (`ccv_cru_rau_cfg`), so a
  knob set written by software needs a CRU config channel to MIU and/or
  DCU (a schema row for TI), a CSR range (IS's, if software names it), and
  counters to tune with (issued, useful, late, dropped). Each knob's
  register sits on flops, its fanout inside the 25 NGD rules.
- **Signal:** the stream kernels (stream, streamw16/w32) at
  `CCV_TB_LATENCY` 20, 300 and 1000, gemv-128, coremark128 and S1, each
  with the prefetcher off (must match today exactly), at its default, and
  at the knob settings that bracket it. S1 at the default against Daniel's
  bar (DA 114/115: up to 0.2% stays with the architect).
- **Design point (MA-70, agreed in AR 510):** one stream engine in DCU on
  the miss side, beside dcu_mshr, with next-line as a mode (stride 1,
  training 1). It has a 16-entry stream table (page and line, direction,
  stride 1 to 4 lines, 2-bit confidence, LRU) trained on cacheable demand
  misses and on first hits to prefetched lines, and never crosses a 64 KiB
  page. A prefetch waits in a 4-entry queue per bank and takes only an idle
  bank cycle for its tag check. It is dropped if the line is present or
  already in an MSHR, takes an MSHR only above a per-bank reserve, and is
  last in dcu_mlc_req's pick. Fills go in at LRU with a pf bit per line.
  There is no MIU change and no new MLC channel. About 2.5k flops plus a
  tag bit a line, none of it on a demand path. AR 510's conditions:
  - cacheable regions only;
  - coherence and warm reset treat a pf line like any other;
  - a write to MODE, STREAM_EN or STRIDE_MAX clears the table and queue;
  - CLEAR and FREEZE controls;
  - a sixth counter for table replacements.
- **Knobs (resets set by the price):** STREAM_EN, MODE, DEGREE (0-7),
  DISTANCE (1-31 lines), TRAIN, STRIDE_MAX, MSHR_RESERVE, PF_INFLIGHT,
  INSERT (LRU or MRU), THROTTLE_EN, and an accuracy throttle: over a
  4096-cycle epoch, below 25% DEGREE steps down and above 75% it steps up.
  Counters, 32-bit and saturating: issued, useful, late, dropped, evicted
  unused, table replacements.
- **Software reach (AR 510):** an indexed register file over two channels,
  `ccv_cru_dcu_cfg` (op, addr 6, wdata 32) and `ccv_dcu_cru_cfg_rsp`
  (rdata 32). One access is outstanding at a time, so no credits; both
  payloads come from flops. Software reaches it through an indirect pair of
  privileged CSRs (select, data), proposed for IS. **Superseded by ISA
  O-96** (compiler 7d1ca9e, ISA §5.11; Daniel in IS's session: "Host-only
  (Recommended)"): software reach is host-only. The pair is `dcu_pf_sel`
  and `dcu_pf_data`, two CRU registers on the core's configuration fabric
  (addresses in Q-59's register map, not the ISA). No instruction reaches
  them, since the counters count across contexts. A setting changes timing
  only, never a result.
- **Priced (MA's response to AR 509-510; model sim/dcu/dcu_pf.h, MA's
  dc591a4f8, hooked into DI's dcu_core by docs/ma-70/dcu-pf-hook.patch):**
  - Off matches the unmodified build exactly, in cycles and checks, at every
    latency, on all 72 S1 kernels, the stream family, the 128-thread kernels
    and coremark128priv.
  - At the defaults, cycles against off at latency 20 / 300 / 1000:

    | Kernel | 20 | 300 | 1000 |
    |---|---|---|---|
    | stream | -36% | -61% | -57% |
    | streamw16 | -34% | -23% | -28% |
    | streamw32 | -26% | -22% | -19% |
    | layernorm-128 | -2.5% | -22% | -25% |
    | sgemm-128 | -1.0% | -18.5% | -27.4% |
    | gemv-128 | -15.2% | -3.7% | +4.3% |
    | cta-reduce-128 | +0.05% | +0.04% | +0.03% |
    | coremark128priv (45k-cycle window) | 0 | 0 | 0 |

  - S1 at latency 20 is -1.378%. Four kernels lose: slotform +1.44%, late
    +0.44%, hit +0.42% and gather +0.27%, which is 6 to 25 cycles each.
  - gemv-128's +4.3% at latency 1000 carries 8 MIU forward-progress CHECKs
    that the off run does not (MA-71).
  - Two rules the price found: only load misses train (store training cost
    cta-reduce-128 +15% through ownership round trips), and a demand that
    merges into a queued prefetch promotes it to a miss.
- **Re-priced (MA rev 523, AR 511 (3)-(4)):**
  - A model leak is fixed: a prefetch a demand merged into never returned
    its bank's in-flight count, so rev 520's high-latency stream numbers
    were too low. Off is still bit-exact.
  - Stream family at latency 20 / 300 / 1000: stream -36 / -65 / -69%,
    streamw16 -34 / -59 / -57%, streamw32 -26 / -58 / -62%. S1 and the
    128-thread kernels are unchanged, gemv-128's +4.3% at latency 1000
    included.
  - RESERVE is the limit: the effective cap is min(INFLIGHT,
    16 - RESERVE - the bank's demand misses), which is 12 at the defaults.
    INFLIGHT 16 and 12 give the same cycles.
  - Counters at the defaults, with accuracy (useful + late) / issued and
    fills as the lines from MLC against off:

    | Kernel | Accuracy | Fills from MLC |
    |---|---|---|
    | stream | 89% | +12.5% |
    | sgemm-128 | 56-61% | +10% to +15% |
    | gemv-128 | 88-90% (every use late) | +1.5% to +1.9% |
    | S1 | 72% (814 issued) | +24% |

    Evicted-unused is 0 everywhere.
  - The extra lines are each stream's overshoot past the end of its array:
    up to DISTANCE lines, never past the page. On S1's short kernels that
    overshoot is large against the data touched: bandwidth and power on
    silicon, not cycles. DISTANCE and DEGREE trade it off, and the accuracy
    throttle catches a long useless stream but not a short tail. A lower
    reset DISTANCE is the lever if power turns out to matter more than the
    stream gains.
- **Defaults:**
  - Hardware: 32 streams, a queue of 4 per bank.
  - Knobs: DEGREE 4, DISTANCE 16, TRAIN 2, STRIDE_MAX 4, RESERVE 4,
    INFLIGHT 16, LRU insert, throttle on (epoch 4096, 25/75%), promote on,
    store training off.
  - Area: about 3.6k flops, plus a pf bit per tag and per miss buffer.
- **Register map (MA):**
  - 0x00 PF_CTRL: EN, NEXT_LINE, INSERT_LRU, THROTTLE, PROMOTE, TRAIN_ST,
    CLEAR and FREEZE.
  - 0x01 PF_SHAPE, 0x02 PF_LIMITS, 0x03 PF_THROTTLE.
  - 0x10-0x15: the six counters.
  - A write to 0x00-0x03 clears the table and the queues.
- **Decided (DA rev 144):** Daniel adopted it ("Adopt, MA-71 must close"),
  enabled at reset ("Enabled at reset"). MA raises the TI row (the
  parameters and the two cfg channels, MA-72) and the IS row (MA-73, now
  O-96: host-only). AR wrote the CRU side (CRU tab, "DCU config access"). The RTL
  default and sign-off wait on MA-71: if it is a latent MIU re-ask
  starvation, MIU is fixed; if the prefetcher causes it, dcu_pf changes and
  the defaults are re-priced. It moves to adopted with the commit that
  builds it.
- **MA-71 root-caused (MA rev 524, re:MI-189):** the prefetcher is not the
  cause. MIU's record hash defer yielded to lines that could not go, and the
  256-cycle re-ask bound counted cycles of DCU bank back-pressure. MI fixes
  MIU; the MIU RTL fix is owed. With it, gemv-128 at latency 1000 is -12%
  with the prefetcher on, not +4.3%. The DCU tab carries the prefetcher
  section (spec rev 277).
- **MIU fix landed (MI-190, 570866703; MA rev 529):** gemv-128 at latency
  1000 runs 31,049 cycles with the prefetcher against 35,338 without, with 0
  CHECKs. MA takes it and closes MA-71 on its re-price of the grid; then MA
  asks DI to turn the model's default on (MA rev 527), to match the RTL
  reset (PF_CTRL.EN 1).
- **MA-71 closed (MA rev 534): signed off on the model.** Re-priced on MI's
  86a66d777 (MI-189's defer and credit-counted re-ask bound) with DI's
  47dcc519c (the hook and cfg receiver), SWEEP-7 tree, defaults of MA rev
  523 with rev 526's demand-first rule. Cycles, prefetcher off to on, at
  latency 20 / 300 / 1000:

  | Kernel | 20 | 300 | 1000 |
  |---|---|---|---|
  | stream | -37.2% | -64.6% | -68.1% |
  | streamw16 | -25.9% | -54.1% | -65.2% |
  | streamw32 | -19.5% | -60.4% | -67.3% |
  | layernorm-128 | -3.3% | -10.5% | -21.6% |
  | sgemm-128 | -3.8% | -18.6% | -27.6% |
  | cta-reduce-128 | 0.0% | 0.0% | 0.0% |
  | gemv-128 | -0.6% | -7.3% | +1.4% |

  S1 164,457 to 160,871 cycles (-2.18%), 73/73 with 0 CHECKs; the S1
  kernels over +0.2% are as before (slotform +1.67, late +0.44, hit +0.42,
  gather +0.27); S1 accuracy 70%. gemv-128 at 1000 has 0 MIU CHECKs (was 8)
  and its +1.4% is lateness: every use arrives late on a 1000-cycle DRAM and
  the prefetch only holds an MSHR, at 88-90% accuracy, so the accuracy
  throttle does not trip. No mitigation is taken; a lateness term in the
  throttle (the late counter, 0x12) is the knob-level option if it matters
  post-silicon. DI flips the model default to on, matching PF_CTRL.EN 1 at
  reset; the CRU stub's knob writes landed (TI-788, d7ad4d91: written after reset, read back, with a probe control). MA-74 (OI's)
  is one OI-80 CHECK on streamw32 at latency 20 with the prefetcher on.
  PF-62 moves to adopted with the RTL commit that builds it (DI's next).

### PF-63 A timed wait ("nanowait")

- **Origin.** Daniel, 2026-12-15 (DA row of that date), on the power cost
  of spin-wait loops in out-of-order machines: "We should execute on these
  now (both nanowait and mwait style)." AR 515 asks IS, OA, WA and TI.
- **Now:** nothing in the ISA waits on time. A warp that waits for a flag
  spins: it fetches, issues and loads every cycle, and the clock gates,
  which are idle-only per block, never engage. ISA v1.7 reserves `%clock`
  and `%globaltimer` (special-register slots 2-15) but builds neither;
  params/ops.json has no wait or sleep opcode.
- **Alternative:** a `nanowait` opcode (IS names it) taking a cycle count
  or a deadline. Semantics as nanosleep: a hint, so waking early is legal
  (on a demotion, a kill, or the counter's wrap), and software that needs
  a bound re-checks. The warp parks at fetch exactly as a barrier wait does
  (ooe-microarchitecture.md, the barrier wait: FET parks each waiting
  lane): FET holds a per-warp deadline and compares it against PF-65's
  counter, or counts down on a coarse CRU tick strobe, and releases the
  lanes when it passes. OOE refuses nothing for it: the wait clears without
  any other warp's progress (OA rev 261's rule holds). A long wait should
  not hold a tier-1 slot: it is demotable as the barrier wait is, by an
  OOE trigger re-sent while the wait holds and the ROB is empty, and RAU
  restores the warp on the deadline (WA to say whether its own ready, a
  timer, or a re-armed park in FET). When every resident warp is parked,
  the blocks go idle and the per-block clock gates engage.
- **What it costs:** per warp, a deadline register (or a down-counter) in
  FET and its comparator, and a park bit beside the barrier's; a tick or
  counter input to FET from CRU (TI); one opcode with a DEC crack. Nothing
  in the datapath.
- **Signal:** a spin-on-flag kernel rewritten with `nanowait` (CP to add):
  fetched and issued uops per cycle while waiting, idle-gated cycles, and
  the wake latency against the spinning version. S1 is 0.00% with no
  `nanowait` in the stream.
- **Design point (AR, for OA, WA, IS):** parking at fetch, not in OOE,
  keeps the ROB and the scheduler empty while the warp waits, which is
  what lets the gates engage and the demotion trigger fire; the deadline
  form (compare against PF-65) needs no per-warp counter toggling, so it
  is the cheaper in power.
- **Settled (AR 517, 2026-12-15, on TI-797, OA 664, WA 169-171):** SYU
  is FET's one release unit (ccv_syu_fet_rel); FET need not hear a wake.
  OOE reports each retired timed or monitored wait to SYU as two new
  kinds on its retire report; the warp parks at FET, and a demotion
  rewinds to the wait. SYU sends ccv_syu_cru_wait {context id, absolute
  `%clock` deadline; 0 cancels}, which replaces ccv_ooe_cru_wait; CRU
  answers on ccv_cru_syu_twake (context id and notice kind, one a cycle),
  and SYU keeps a per-warp wake-pending bit for a wake that beats the
  park. RAU keeps its own receivers (ccv_cru_rau_twake beside SYU's ready),
  ORed inside RAU; the wait kind is on RAU's status (WA 171). Params:
  CCV_DEMOTION_THRESHOLD_WAIT 128 and CCV_RAU_WAKE_LEAD 40, both tunable.
  No disarm channel (WA 169). Open: IS's opcode and deadline form (width,
  `%clock` or `%globaltimer`).
- **OA (OA 665-666, 2026-12-15):** the demotion trigger is a new kind,
  WAIT, on OOE's demotion status, apart from BARRIER, so an uncontended
  sleeper is not demoted as a barrier. OOE keeps a wait bit a warp (1 flop)
  from the wait's retirement to the warp's next uop; the stall timer fires
  after CCV_DEMOTION_THRESHOLD_WAIT. The resume PC is the wait's own PC,
  re-executed: an absolute deadline makes that exact, and a monitored wait
  re-arms, with SYU's wake-pending bit returning it at once. S1: 0,
  structural, for kernels without waits. The price for waiting kernels,
  and a re-price of the 128, come from OI's model run over the snapshot's
  wait kernels once IS gives the opcodes and deadline form.
- **Later (AR 522, 529; TI-802, 804; IS O-97, 2026-12-15 to 12-17):** the
  wait is relative, not an absolute deadline: ISA O-97 gives `nanowait`
  (Format E 00101) a count in rs, and SYU sends ccv_syu_cru_wait
  {context id, relative count; 0 cancels}, to which CRU adds its own
  counter. The wakes are not channels but broadcast sidebands,
  `cru_twake_*` (and PF-64's `dcu_mwake_*`), heard by both SYU and RAU.
  `nanowait` with rs = 0 sends nothing to CRU; SYU answers it at once by
  the wait's usual route, since FET parks a wait at fetch and cannot see
  rs (FA-1 (3), AR 529). bar_kind is 3 bits (4 nanowait, 5 mwait);
  CCV_W_WAIT_COUNT 32. The SYU tab (rev 15) holds the current text; the
  Settled bullet above stands where this does not replace it.

### PF-64 A monitored wait (MWAIT style)

- **Origin.** Daniel, 2026-12-15, as PF-63: build now. AR 515 asks MA to
  place and price it, IS for the opcodes, OA for the park and wake, WA
  for its demotion, TI for the wake channel.
- **Now:** a warp that waits for another warp's store polls the line. Each
  poll is a load through DCU (PF-42 notes spin-wait flag reads as a
  forwarding case); the core never learns that nothing has changed.
- **Alternative:** two opcodes, as x86's MONITOR/MWAIT. `monitor addr`
  arms one line per warp; it is a memop, so it issues in program order
  with the warp's loads (OI-15), and the arm is ordered before the
  software check that follows it. `mwait [deadline]` parks the warp at
  fetch (as PF-63) unless the monitor has already triggered, in which case
  it falls through: the triggered bit latches from the arm, which closes
  the arm-then-check race. Wake sources: a store to the line from any
  warp (DCU sees it at the bank), the MLC's probe or invalidate of the
  line (the MLC-to-DCU probe exists), the line's eviction, PF-63's
  deadline, or a spurious wake, which is always legal; software re-checks
  after every wake. The monitor most likely sits in DCU beside the tags,
  one address and a triggered bit per warp, with a wake channel to FET
  (TI's). Demotion (WA, MA): either a demotion is a spurious wake (simple;
  the restored warp re-checks and re-arms, at the risk of bouncing), or the
  monitor stays armed keyed by context and its wake becomes RAU's ready
  for the demoted warp.
- **What it costs:** per warp in DCU, a line address and a triggered bit,
  and a compare on each store, probe and eviction (the store compare is
  the expensive one: MA to price it against the bank's store path); a
  wake channel DCU to FET; FET's park bit (shared with PF-63's); two
  opcodes.
- **Signal:** a producer/consumer kernel (CP to add) with the consumer on
  `monitor`/`mwait` against a spinning consumer: loads issued while
  waiting, idle-gated cycles, wake latency from the producer's store. S1
  is 0.00% with no monitor armed.
- **Settled (MA 553-554, accepted by AR 517, 2026-12-15):** dcu_mon sits
  beside DCU's tags: 32 entries, one per context, each a valid bit, set
  (9 bits), way (3 bits) and a triggered bit; 448 flops and about 3.5k
  XNOR with their AND trees, the compare gated on any entry armed; about
  9 NGD, +0 store latency, the triggered bit one cycle after the write.
  Tracking by set and way, a lost line (eviction, probe) wakes; every wake
  may be spurious. The arm is a load carrying the ARM op attribute on
  ccv_miu_dcu_req (TI-795 (b)). The entry survives a park and a demotion,
  and clears at exit or kill. DCU wakes on ccv_dcu_syu_mwake (context id,
  notice kind) to SYU, which releases FET as for PF-63, and on
  ccv_dcu_rau_mwake to RAU for a demoted warp. No disarm channel (MA 554).
  MWAIT may carry PF-63's deadline. Open: IS's two opcodes and the arming
  load.
- **Later (AR 522; TI-802, 804; IS O-97, 2026-12-15):** the arm is not a
  load: `monitor` (Format E 00110) is its own op, carrying the ARM op
  attribute to DCU, and `mwait` (00111) takes a relative bound in rs; with
  rs = 0 SYU sends CCV_MWAIT_BOUND (65,536, preliminary) to CRU, so no
  mwait sleeps forever. The wake is the broadcast sideband `dcu_mwake_*`,
  heard by SYU and RAU, not two channels; the first of a twake or an
  mwake releases. Open: what an mwait with nothing armed does, since no
  channel tells SYU what DCU has armed (SA's, docs/syu-arch.md).

### PF-65 A cycle counter (`%clock`, `%globaltimer`)

- **Origin.** Daniel, 2026-12-15: PF-63's deadline needs a time base, so
  it is built now with it. AR 515 asks IS (names, ISA slots) and TI (the
  counter's distribution and its CSRs, in Q-59).
- **Now:** ISA v1.7 reserves `%clock` and `%globaltimer` in the special
  registers' slots 2-15 ("if a workload forces them"); nothing builds them.
- **Alternative:** a free-running 64-bit cycle counter in CRU, reset to 0,
  read by `%clock` (low 32), `%clock64` and `%globaltimer` (the counter
  scaled to a time base). Distribution is TI's choice: local copies of the
  counter in the blocks that read it, started together at reset (cheap,
  exact if every copy sees the same reset edge, RST-2), or a read channel
  to CRU (one counter, a latency on the read). CSRs for Q-59: the counter
  (read, and write for a debugger), the globaltimer base and scale, and the
  tick divider PF-63's down-counter form would use.
- **What it costs:** a 64-bit counter (or a few copies) and a read path to
  the special-register read in DEC/OOE; three CSRs.
- **Signal:** none in performance; a directed test that two reads in one
  warp are monotonic and that a `nanowait` of N cycles wakes no earlier
  than N - the tick.
- **Settled (TI-794, AR 517, 2026-12-15):** the counter is CRU's; PF-63's
  deadline is compared there, so no block holds a copy for waits. Q-59
  gains COUNTER_LO and COUNTER_HI (read only; a LO read snapshots HI),
  GLOBALTIMER_BASE and TICK_LOG2 (both written at idle). Open: IS's
  names and slots, and how DEC/OOE read it.

### PF-66 A host completion interrupt

- **Origin.** Daniel's question, 2026-12-15 ("do we have any interrupt
  support today?"), and his decision to open the row. AR 515 asks TI to
  price it; low priority beside PF-63 to PF-65.
- **Now:** the host learns that a grid finished by polling
  ccv_rau_cru_grid_evt's state through CRU (schema/interfaces.json).
- **Alternative:** CRU drives one interrupt line out of the core on a grid
  event, with a mask CSR and a pending CSR (write 1 to clear), both in
  Q-59. A later version could add a per-cause vector (fault latched, grid
  done, a debug halt).
- **What it costs:** a line, two CSRs and the set/clear logic in CRU; a
  port at the top (TI).
- **Signal:** none inside the core; host-side, the poll loop goes.
- **Priced (TI-794, 2026-12-15):** CRU alone, about 24 flops (under 100);
  0 in MIU and DCU. The line rises at RAU's grid done, after
  ccv_miu_rau_drain, so a done means the grid's stores have drained; a
  machine-check cause promises nothing about stores.
- **Decided (DA rev 146, 2026-12-15):** build. Daniel: "24 flops is OK for
  the host completion interrupt, even if they must be ungated". The flops
  may sit outside the clock-gating rule; if they exceed CRU's allowance
  (the larger of 2% or fewer than 8 flops), IN takes a cg-waiver citing
  this decision (AR 519). TI builds it in CRU per TI-794; its mask and
  pending CSRs go into the CSR map (Q-59).

### PF-67 Hardware spin-loop detection

- **Origin.** Daniel, 2026-12-15: old out-of-order machines' "power black
  eyes" on unblocked loops that do nothing; put on the register even if
  not built now, since the core could serve general-purpose code.
- **Now:** nothing detects a spin. RAU's demotion catches a warp only
  through the MLC trigger (a miss outstanding past
  CCV_DEMOTION_THRESHOLD_MLC), the barrier trigger, or its fallback timer
  (rau-spec.md); a warp that spins on a hit line runs at full rate and
  holds its slot. CP's spinwarp kernel (CP-88) shows it: with demotion off
  it runs to the cycle cap (WA-25 (13)).
- **Alternative:** FET sees a short backward branch taken repeatedly (a
  loop detector, a few entries per warp), and DCU reports that no line the
  loop reads has been written since the loop began. Both together mark the
  warp as spinning: FET throttles its fetch (one fetch every N cycles,
  as a PAUSE), and past a threshold OOE sends a demotion trigger, as the
  barrier wait does.
- **What it costs:** a loop detector in FET, a "read set unchanged" signal
  from DCU (the PF-64 monitor's compare, reused), a throttle in FET's
  pick. The risk is a false positive on a loop that is making progress
  through registers only; the DCU condition guards it.
- **Signal:** spinwarp (CP-88) with demotion on and off; fetch and issue
  activity counters per warp. S1 must be 0.00% on every kernel that does
  not spin. Deferred: PF-63 and PF-64 cover cooperative code, which is
  what the ISA's users write today.

### PF-68 CPU-style interrupts and traps

- **Origin.** Daniel, 2026-12-15, as PF-67: on the register for
  general-purpose code, deferred.
- **Now:** a fault kills the warp and RAU latches the first fault's
  identity at CSRs 0x08/0x0C, sticky (ISA section 12.6, DA 141, WA-20 (7),
  AR 485). There is no timer interrupt, no preemption of a running warp
  other than RAU's demotion, and no handler.
- **Alternative:** two pieces, either alone useful. (1) Traps: a fault
  (a page miss with AR 392's page-table base, an illegal op, a debug
  break) redirects the warp to a handler instead of killing it. The base
  is there: the ROB retires in order, so the fault is precise, and RAU's
  demotion spills and restores a warp's context. A trap is a demotion
  whose restore starts at the handler's PC, with the faulting PC and cause
  in the saved context; a return-from-trap restores the original PC.
  (2) Timer preemption: a CRU timer (on PF-65) raises a per-context
  interrupt, taken at the next retire boundary as a trap, which gives
  time-slicing beyond RAU's own fallback. The ISA needs a trap vector CSR,
  cause and EPC registers, and a return opcode (IS); RAU and MLC need a
  handler context (WA).
- **What it costs:** a redirect path from retire to FET with a vector
  (small, beside the branch mispredict's), the cause/EPC state per warp,
  the CSRs; the larger cost is architectural: restartable faults in every
  memop path (MIU, DCU), which today assume a fault is final.
- **Signal:** a demand-paging kernel and a preemption test once the
  pieces exist. S1 is 0.00% with no trap taken. Deferred.

### PF-69 A second lane issue port, split by bypass group

- **Origin.** Daniel, 2026-12-16, before LANE's implementation starts: one
  RCU-to-LANE port means one full-width lane op a cycle, which looks
  over-constrained when the bypass groups (0 int, 1 FP, 3 SFU on the lane)
  already separate the execution hardware. The aim was to use the logic
  already built more fully, not to replicate it, which the 2026-10-08
  ruling refused (PF-26).
- **Now:** each lane block has four 32-bit operand ports in four 8-bit
  sections; a full-width lane op takes every section, so one issues a
  cycle (Daniel, 2026-10-08). Narrow ops co-issue in disjoint sections.
- **Alternative:** a second port, so two full-width lane ops of different
  bypass groups issue in one cycle (per-group sections in select). A lean
  variant: a second integer-capable port of about 2048 read bits, since
  general-purpose code is integer-heavy.
- **What it buys (AR's bound, not measured):** on lane-bound stretches at
  most (int + FP + SFU) / the largest group. Integer code (CoreMark, S1)
  about 0%; FP compute roughly 1.1-1.25x on its lane-bound stretches
  (Turing's 36 INT per 100 FP would cap it at 1.36x); SFU-heavy code up
  to the sum over the max.
- **What it costs:** the execution units exist, but operand delivery is
  the binding resource and must double. Lane PRF reads 4096 to 8192 bits a
  cycle (all PRF reads 10240 to 14336, +40%); GPR write ports 4 to 5 a
  bank; a second RCU-to-LANE operand bus (128 wires a lane, 32 lanes);
  per-group section resources in ooe_select, at 24.3 of 25 NGD today;
  separate operand flops and a second bypass history in LANE. It reverses
  the 2026-10-08 ruling.
- **Signal:** an OOE select switch (per-group, or any two lane ops) and a
  counter of lane ops blocked by another group's op; S1, coremark32 and
  coremark128 on the standard recipe, plus sgemm, igemm and saxpy; RA
  prices the ports. Deferred: the gain is small unless LANE gains logic,
  against the goal of using what is built.

### PF-70 MIU cap 2's slot binding

- **Origin.** Daniel, 2026-12-23 (MA 702), on MI-257: MIU's cap-2 flip
  (85ddd45d5) is taken at S1 +0.43% against cap 1, above the 0.2% bar
  (MA 628), so the work can move forward. The fix is a high-priority
  entry here, taken up with the other performance priorities once block
  construction is complete.
- **Now:** REC_CAP 2, PASS_REGS 7, S1_BYPASS 3, PASS_BIND 3. miu_pass
  holds 7 pass registers on 4 lookup slots; register r sits on slot
  r mod 4, and a slot offers its older loaded register (MA 696 (a)), so a
  loaded register waits behind its slot's elder. Against cap 1 it gives
  cm32 -14.9% (3,573,946 against 4,198,519) and cm128 -22.5% (9,038,425
  against 11,659,977), and S1 +0.43% (170,482 against 169,760 over 78
  kernels). The binding alone costs S1 +0.41%; the S1 bypass without it
  was +0.021% (MA 694).
- **Second cost:** the pick room (`oc + ni_q + pv_q < NS`) with the
  binding still costs cm128 1.28M cycles at 7 registers (14.2%):
  way 1 drops lines instead of holding them (16,045,584 way-1 drop events;
  with CCV_MIU_PASS_ROOM=0, 0 dropped and cm128 7,758,642). In the model
  the room's switch also lifts the binding, so the 1.28M is both together
  (MI-257).
- **Alternatives:** a slot offers whichever of its registers is ready, in
  place of the older; allocation that balances registers over the slots;
  a room that holds way 1's line rather than dropping it. Each is priced
  on S1, cm32 and cm128, with miu_pass (24.7 NGD today), miu_lead and
  miu_a2 (ppa_cm06h's 25.35 cap) within budget and no new stage.
- **Signal:** pass_slot_hold, pass_room_hold and the way-1 sent and drop
  counts (CCV_MIU stats); S1 back within 0.2% of cap 1 and cm128 within
  0.5% of the room-off figure close it.

### PF-71 Dynamic branch prediction past BTFN

- **Decided (Daniel, DA rev 160, 2026-12-24; AR 604).** "We need to
  target a much higher predict-correct rate: I would say 97 percent is a
  minimum. We need to implement what's necessary to get there. We also
  should not have any structural stalls related to branch target
  generation - we need to fill the gap with prediction of needed". So:
  (1) predict-correct is at least 97%, as 1 - mispredicts / resolutions
  (FET F17 (7)'s branch_resolved, wrong path excluded), over guarded
  branches, rets and register-target jumps, a divergent outcome counting
  as a mispredict, aggregated over the clean S1 kernels, coremark32 and
  coremark128 (AR's reading, open to Daniel's amendment). (2) No fetch
  stall for want of a branch target: D's taken bubble, the stop behind a
  ret (PF-36) and the wait on a register target go, by prediction where the
  target is not known in time. FA specifies and sizes it on FI's model; the
  S1 bar chooses only between designs that meet the floor. PF-72 is built
  if divergent mispredicts keep the rate under 97%.
- **The floor binds each kernel (Daniel, DA rev 161; AR 605).** "The 97
  percent should be a floor that each kernel should meet - most of our
  kernels are too easy for prediction and would unnaturally skew the ratio
  if we averaged." This replaces the aggregate above. Exemptions (kernels
  built to mispredict, kernels with too few resolutions) are Daniel's to
  grant. FA's early figures (FA .179508): coremark32 cold, one iteration,
  95.1% (TAGE), 96.2% (+local), 96.7% (large), and 97.7% warm. FA's
  levers, a warmer measurement window and if-conversion by CP, are with
  Daniel. New workloads proposed by Daniel and not yet decided: a
  branch-heavy single-thread compiler run and a Cinebench-like
  multithreaded middle case. CP is asked what porting each would take.
- **A lane split is a mispredict (Daniel, DA rev 162; AR 606).** "And a
  lane split should count as a mispredict (so long as we are always
  predicting that they stay converged). If this becomes significant, we
  will need to go after it with some level of per-lane prediction" (PF-72).
- **Capacity is tuning, not a stall (Daniel, DA rev 163; AR 607).** "The
  structural no-stall rule will not cover cases where the branch prediction
  logic itself runs out of entries - we will cover structure sizing there
  as normal performance tuning". ckpt_full (PF-17), return-stack depth and
  table capacity are sized under the S1 bar.
  "A miss in the btb is a sizing/tuning problem" (Daniel, DA rev 166; AR
  611), and that includes a branch's first encounter.
- **Workloads (CP-117).** A compiler run with chibicc or tcc is blocked by
  the compiler as it is: no recursion (no stack pointer), no varargs, libc
  or malloc, and calls reach only 128 KB. A cut-down front end written for
  CCV would work. A smallpt-class BVH path tracer fits now, with float for
  double, an LCG, an iterative path loop and a traversal stack, in a few
  days' work; CP picks it.
- **Performance workloads only, scored warm (Daniel, DA rev 164; AR 608).**
  "Agree that the 97 percent rule should only apply to performance
  workloads - this is one reason that we need to add a few beyond
  coremark. We can measure against the warm region of the test". The floor
  binds coremark32, coremark128 and each performance workload added; the
  functional test kernels are reported, not held to it. coremark32 is
  97.7% warm on FA's large rung. CP ports the BVH path tracer first and
  sizes the cut-down compiler front end. PF-72 waits on a real divergent
  workload.
- **The compiler workload too (Daniel, DA rev 165; AR 609).** "Have CP
  write the cut-down compiler front end too": a lexer, an iterative
  expression parser and a symbol hash table over a fixed input, run
  single-threaded with real calls and returns.
- **The tracer is ported (CP-118, release 9648d59).** It is smallpt-class:
  a 64-sphere BVH at 16x16, one thread per pixel, 17.2% SIMT efficiency on
  32 lanes, and bit-exact with the host. Its warm region is samples 2-4
  (2.26M of 3.0M issue groups). CoreMark's image already loops, so its warm
  form is iterations 2..k. CP sizes the front end at 1,500-2,500 lines and
  15-35 KB of code, 2-3x the tracer's effort.
- **Realistic workloads across the space (Daniel, DA rev 167; AR 612).**
  "The 97 percent should bind for realistic performance workloads across
  the space". FA found the tracer as first ported (CP-118) at 62.5% warm on
  the large rung, with 28% of resolutions splitting lanes; no PF-72 rung
  helps, and a perfect split predictor caps it at 90.6%. FA proposed a
  floor for scalar-class workloads only, and that is not adopted. CP brings
  the tracer to production form: a branch-free box test, a production
  traversal loop, if-conversion only where a production compiler would
  apply it, and a multi-warp shape. FA then measures it against 97%, with
  PF-72 back in play. If no design meets it, the figures go to Daniel.
- **Floors reset per bench (Daniel, DA rev 168; AR 613).** "Ok we can
  reset the floors to match the best that we think we can do with
  prediction on these benches. We will move forward from there treating
  prediction improvements along all other perf improvement ideas". This
  came after FA measured the compiler front end (FA rev 202): 91.2% warm on
  the large rung, flat with capacity, because the lexer's and the symbol
  lookup's tests depend on the input text. The 97% floor is replaced. Each
  bench's floor is the warm predict-correct rate of the best predictor FA
  judges practical for it (lane splits still count as mispredicts). F18
  meets every floor. Past them, predictor gains, PF-72 included, are perf
  ideas under the S1 bar.
- **The floors (FA rev 203, accepted by AR 614).** The design is TAGE 2K
  plus local (256 local histories, an 8K local table): 23.2 KB of direction
  predictor, at the knee. Each floor is its warm rate less 0.3 for the
  model's tolerance. Lane splits count as mispredicts. Warm predict-correct
  rates (%):

  | Design | KB | coremark32 | coremark128 | front end | tracer (CP-118) |
  |---|---|---|---|---|---|
  | TAGE 1K | 9.8 | 95.39 | 96.12 | 90.51 | 63.06 |
  | TAGE 1K+local | 12.0 | 96.83 | 97.42 | 89.94 | 62.64 |
  | **TAGE 2K+local (chosen)** | 23.2 | 97.26 | 97.73 | 90.27 | 62.66 |
  | TAGE 4K | 41.0 | 95.67 | 96.04 | 91.52 | 63.01 |
  | TAGE 4K+local | 43.2 | 96.96 | 97.54 | 90.94 | 62.56 |
  | TAGE 8K+local | 89.5 | 97.30 | 97.83 | 91.02 | 62.55 |
  | TAGE 16K+local | 176.5 | 97.71 | 97.99 | 91.17 | 62.46 |
  | **Floor** | | **96.9** | **96.0** | **89.9** | **62.2** |

  The tracer's floor waits on FA's measurement of CP-121's production forms
  (pathtrace-prod and pathtrace-prod-mw, compiler 885d950). The local
  chooser costs the front end about 1.2 points; a confidence-gated chooser
  is the first tuning rung. The base F18's S1 cost is asked of FA (AR 614).

  Corrected by FA rev 204 (AR 615). In FET a table update lands at
  resolution, about 28 cycles after fetch. FA reran the chosen design with
  updates landing 0, 4 and 16 branches late:

  | Delay | coremark32 | coremark128 | front end | tracer (CP-118) |
  |---|---|---|---|---|
  | 0 | 97.26 | 97.73 | 90.27 | 62.66 |
  | 4 | 97.25 | 96.23 | 90.32 | 62.65 |
  | 16 | 97.20 | 94.15 | 90.31 | 62.51 |

  coremark128's four identical warps each mispredict, and each allocates,
  before a sibling's update lands. With local histories kept per slot, the
  design is 24.7 KB. AR 615 holds that identical warps are the normal GPU
  case, so the base design remedies this, rather than the floor absorbing
  it. FA prices an allocation filter and an early-training remedy (a
  speculative update at predict, or a bypass of resolved outcomes) and then
  sets coremark128's floor. FI's cycle model re-bases it after that.

  FA rev 205 added a same-tag rule: an allocation that finds its own tag
  already in the target entry trains that entry instead of allocating
  again. It is free in a read-modify-write update and is now in the base
  design. With it, coremark128 is 95.52 at delay 4 and 96.03 at delay 16,
  so its provisional floor is 95.2. F18's first draft (FET rev 157, FA-39)
  was reviewed in AR 616. Every floor is re-based on block indexing and on
  FI's model.

  F18 at FET rev 182 (FA .222111, accepted at architecture by AR 617):
  - **Late training.** A 16-entry duplicate-update filter joins the
    same-tag rule, and coremark128 reaches 96.29 at delays 4 and 16.
  - **Floors, all provisional.** coremark32 96.9, coremark128 96.0, front
    end 89.9, tracer (CP-118) 62.2, pathtrace-prod 62.7, pathtrace-prod-mw
    62.9.
  - **The L0.** A 1-cycle L0 next-block predictor, 16 entries a slot in
    flops, fills B's 3-cycle gap. An L0 miss is capacity (DA revs 163 and
    166). taken_bubble on an L0 hit is a defect.
  - **Fallbacks.** An empty RAS or an indirect miss predicts from the BTB.
  - **Local history.** It is repaired from the checkpoint, which now holds
    130 bits.
  - **Inventory.** 34.7 KiB of arrays (9 KiB SRAM, 25.7 KiB RF) and about
    13k flops. FA estimates 2 to 4% of core area, an upper bound because
    lane datapaths are outside the denominator; Daniel decides it.
  - **Owed.** S1's IPC gain over BTFN and the full mispredict penalty, from
    FI's model.

  Re-based (FA .233799, F18 (13)'s own XOR-fold hashes and block indexing,
  replacing predsim's random hash; accepted, provisional, by AR 618). Warm
  rates at delay 16:

  | Bench | 24.7 KB (F18) | 12 KB (TAGE 1K+local) | Floor |
  |---|---|---|---|
  | coremark32 | 98.90 | 98.86 | 98.6 |
  | coremark128 | 98.68 | 98.52 | 98.4 |
  | front end | 92.00 | 91.89 | 91.7 |
  | tracer (CP-118) | 62.53 | 62.55 | 62.2 |
  | pathtrace-prod | 63.12 | 62.57 | 62.8 |
  | pathtrace-prod-mw | 63.39 | 62.50 | 63.1 |

  The indirect table is dropped, because the ISA has no register jump;
  arrays come to 33.75 KiB. Daniel's choice: F18 as written, at about 3.5%
  of core area, or 12 KB at about 2.5%. If he takes 12 KB, the floors are
  re-set from it.
- **Size waits for IPC** (Daniel, DA rev 170, 2026-12-25: "Wait for FI's
  IPC figure before deciding the predictor size"; AR 620). FA reports,
  with FI's model, S1 IPC at both rungs against BTFN, the same per
  performance bench, and the mispredict penalty with B's refill. FA
  designs to 24.7 KB meanwhile, and the floors above stay provisional.
  S1 can't separate the rungs (FA rev 224, FI rev 82): its ten kernels
  have too few branches to warm a predictor, so F18 and BTFN both run S1
  in 13,794 cycles. The choice rests on the six performance benches.
  Four of those six don't run in the skeleton yet (FA-42, TI to fix).
  Daniel, DA rev 171: "We can decide based on the benches that run now
  and then revisit when we have more to judge" (AR 622). The size is
  decided on coremark32 and coremark128 cycles, with predsim rates on all
  six. It is revisited when the other four run.
  Interim (FA rev 233, row .253320; predsim, FET rev 235, 16 checkpoints):

  | Bench | 24.7 KB | 12 KB |
  |---|---|---|
  | coremark32 | 98.95 | 98.93 |
  | coremark128 | 98.95 | 98.94 |
  | front end | 91.93 | 91.88 |
  | tracer | 62.55 | 62.55 |
  | pathtrace-prod | 63.27 | 63.19 |
  | pathtrace-prod-mw | 63.36 | 62.98 |

  FA recommends 12 KB, pending FI's coremark cycles (FA-43); a cycle gap
  over 0.5% would reverse it. FA would spend some of the saving on 24
  checkpoints (1,128 flops; coremark32 -5.2% cycles), if OA can take the
  wider ckpt_id. Coremark32 so far: 2,454,917 cycles at 24.7 KB against
  3,940,729 under BTFN.
- **Origin.** Daniel, 2026-12-24, after AR's summary of FET's prediction:
  open an entry for more complex and better prediction schemes.
- **Now:** FET predicts statically at D, with no table or history (FET
  F5, F17 (4); `CCV_FET_PRED_BTFN` = 1). A guarded direct branch is
  predicted taken when its offset is negative (backward-taken,
  forward-not-taken), one direction for its PC group. Unguarded BRA, C_BRA
  and CALL are taken and cannot mispredict. A ret or a register target is
  not predicted (ret's return stack is PF-36). Figures (FI's model, C++
  host, MIU stub; F17 (4)): BTFN against uniform not-taken took the 74
  kernels' mispredicts from 1,455 to 217 and S1 from 16,074 to 13,611
  cycles (-15.3%). A mispredict costs about 25 cycles, most of it the
  branch waiting for OOE's resolution, so each one avoided is worth more
  here than F5 assumed. The FET stub, still the default in both hosts
  until FI's M0, predicts everything not-taken.
  Predict-correct rate (AR 603, 2026-12-24; FET model, 79 kernels): BTFN
  89.4% (217 mispredicts in 2,052 guarded branches at D), 95.1% on the 70
  clean kernels; uniform not-taken 11.5%. The count at D includes the
  wrong path, so the rate is approximate until FET counts resolutions.
- **Alternative:** a ladder, each rung measured before the next.
  1. *Bimodal:* 2-bit counters indexed by PC. One table shared by every
     warp suits SIMT: the warps run one kernel's code, so they train each
     other's entries and aliasing between warps is mostly constructive.
  2. *History:* gshare, then a TAGE-class predictor. Global history is
     per warp (32 warp contexts), and it is snapshotted in each of the
     warp's `CCV_P_BR_CKPTS` checkpoints, so a redirect repairs it from the
     checkpoint it already names.
  3. *A loop predictor:* trip counts per PC. BTFN already gets a uniform
     loop right except its exit. This removes the exit's mispredict for
     loops whose trip count repeats.
  4. *Indirect targets:* a target table for register-target jumps, which
     take a checkpoint and wait for resolution today.
  5. *Earlier prediction:* a BTB in front of the I-cache (FET's P or A
     stage), which removes the one-cycle bubble a taken branch pays at D
     today.
  Training needs no new channel. FET holds each checkpoint's prediction,
  so a correct resolution's `ccv_ooe_fet_ckpt_free` and a mispredict's
  redirect, with its `taken_mask`, give the outcome. A divergent outcome
  has no single direction to train on: train on the majority, or leave it
  to PF-72.
- **What it costs:** the tables (flops or RF by Daniel's array-bit
  thresholds; RF at 3x less area a bit, with arrays' test overhead and
  their port limits), and the history snapshots (h bits x 4 checkpoints x
  4 tier-1 slots, and h bits a warp context if history survives demotion). D's NGD: a
  table read in front of the predicted direction, or a BTB in P/A, within
  F11's budgets. A predictor needs no ECC: a corrupted entry gives a
  mispredict, never a wrong result. Whether TI-483's ECC rule for arrays
  applies to one is FA's to settle with TI.
- **Signal:** mispredicts by kind and direction (forward or backward,
  divergent or uniform) after BTFN, over S1, coremark32 and coremark128
  on the standard recipe, plus a branchy general-purpose kernel. Warps
  switch, so a mispredict is partly hidden when another warp is ready; the
  gain is largest at low occupancy (one or two warps), the general-purpose
  case. Each rung must clear Daniel's S1 bar on its own. FA's note at
  F17 (4): open a history predictor once a kernel's mispredicts are mostly
  forward branches. PF-32 (an earlier resolution) shrinks the same cost
  from the other side, and the two are measured together.
- **FI's cycles at both rungs** (FA-43, FI rev 86; FA's AR 622 final, FA
  rev 244), 16 checkpoints: 12 KB costs +0.02% cycles on coremark32 and
  +0.45% on one cold coremark128 iteration (warm-up), against 24.7 KB.
  BTFN costs +60.5% and +31.5%. FA picks the 12 KB rung (TAGE 1K + local,
  21.75 KiB of arrays against 33.75) for v1. 24 checkpoints (6 a slot)
  against 16: -5.2% cycles on coremark32 (-5.1% at 12 KB), at about 8,700
  flops (8 x 1,084 bits: 911 slot state, 32 waiting, 141 predictor);
  checkpoint_id widens from 2 to 3 bits on `ccv_fet_dec_instr`. That is
  Daniel's call; FA recommends it. D's empty-issue cycles are 74%
  (coremark32) and 88% (coremark128) OOE back-pressure, then full
  checkpoints: FET is not the coremarks' limiter.
- **Decided** (DA rev 173, Daniel in AR's session; AR 633): v1 takes the
  12 KB rung, and 24 checkpoints with jump ids at about 12,150 flops (FET
  8,700, OOE 3,450: FA-47, OA 792). pathtrace-prod's floor is re-based to
  its warm predict-correct rate less 0.3 on the release TI pins, at 12 KB
  and 24 checkpoints, with splits counted (DA 162), once FI's cycles
  confirm the layout's gain. FA states it, and it is recorded here.
  Divergent prediction (PF-72) stays a study, not a v1 requirement.
  FA applies it (FA-48; FET rev 248 names 12 KB): the re-base covers
  pathtrace-prod and pathtrace-prod-mw, since -mw also misses its floor at
  12 KB (62.98 against 63.1). Provisional prod floor 48.3 (predsim 48.61 at
  12 KB on 33c866c); FA states the final figures from FI's cycles.
  On 78adcee (FA rev 254; FA asks TI to pin it, so FI measures the floors
  once), warm, splits counted, at 12 KB: pathtrace-prod 49.13 and -mw
  49.38. The provisional floors are 48.8 and 49.1. The predicated twins
  reach 55.58 and 56.21: mispredicts fall 46-47% (-38% warm resolutions),
  but the split share stays 36-37%, so predication does not reach 97%
  either. FI's cycles decide whether it pays (AR 628).

### PF-72 Prediction across the warp: a predicted taken mask

- **Origin.** Daniel, 2026-12-24, with PF-71: separate predictors across
  the warp. It carries PF-24 (divergent branch prediction), which was a
  stub.
- **Now:** FET predicts one direction for a branch's whole PC group
  (`pred_taken`, one bit, on `ccv_fet_dec_instr` and `ccv_dec_ooe_uop`).
  OOE compares it with RCU's outcome, and any outcome that splits the
  group is a mispredict, whichever direction was predicted. OOE redirects
  with `taken_mask`, and FET rebuilds the groups from the checkpoint. So a
  data-dependent if/else always mispredicts, and a loop whose lanes exit
  at different iterations mispredicts once for each iteration where some
  lanes leave. Each costs the ~25-cycle mispredict (PF-71). The schema
  already anticipates the change: "a predicted mask replaces pred_taken
  when divergent prediction lands" (`ccv_fet_dec_instr`'s doc).
- **Alternative:** FET predicts the taken mask and splits the group at D
  when the mask is mixed. The lanes predicted taken get the target PC, the
  rest the fall-through, and min-PC picks the side to fetch first, as after
  a redirect. OOE redirects only when the resolved mask differs from the
  predicted one. Forms, cheapest first:
  1. *Last mask:* per warp and PC, the mask the branch resolved with last
     time. Loops whose same lanes exit, and if/else on a lane-invariant
     pattern (lane-index tests, tiles' edges), repeat exactly.
  2. *Per lane group:* a direction for each of k groups of 32/k lanes
     (k = 4 is 4 bits a predicted branch), exact when divergence follows
     the group boundaries, as tile and section edges often do.
  3. *Per lane:* 32 counters an entry, the general form.
  Each form is indexed as PF-71's tables are, and can share their
  infrastructure. A predicted split also needs no checkpoint beyond the
  one the branch takes today.
- **What it costs:** an interface change (TI): `pred_taken` becomes a
  predicted mask, 32 bits a slot on `ccv_fet_dec_instr` (rate 8) and
  `ccv_dec_ooe_uop` (rate 6), about 250 wires on each channel, or 4 bits a
  slot per-group. OOE's mispredict test becomes a 32-bit compare with the
  group's mask, in place of one bit. The checkpoint keeps the predicted
  mask. FET's D stage forms two groups from one in the cycle it predicts,
  which its redirect logic already does at t+1. The table storage is
  32 times PF-71's per entry in the per-lane form.
- **Signal:** mispredicts whose resolved outcome split the group: a
  counter FET or OOE adds (a redirect whose `taken_mask` is neither empty
  nor the whole group), as a share of all mispredicts, over the same runs
  as PF-71 and kernels with data-dependent divergence. Whether a mask
  repeats: the last-mask form's hit rate, a model-only knob. Worth
  building only once divergent mispredicts are a material share of what
  PF-71 leaves.

### PF-73 Compiler optimizations across every benchmark

- **Origin.** Daniel, DA rev 169, 2026-12-25: "Yes we should also look at
  compiler optimizations in all of our benchmark tests". It answered CP-121
  (would AR want machine if-conversion?) and AR 619 opened it.
- **Now:** CCV's compiler (CP, clang -O2 front end, CCV back end) does no
  machine if-conversion. Only clang's own SimplifyCFG selects survive
  (CP-121). The benches' worst branches are short data-dependent tests:
  the lexer's character tests, the symbol lookup's name compare, and BVH
  traversal (PF-71; FA revs 202 and 203). Every mispredict costs about 25
  cycles, and a lane split counts as a mispredict (DA rev 162).
- **Alternative:**
  1. *Machine if-conversion* of short branches into selects or guarded
     ops, chosen by block size, predictability and divergence. A
     converted branch can neither mispredict nor split the warp.
  2. *A survey, per benchmark,* of the -O2/-O3 optimizations ours lacks:
     unrolling, scheduling for the warp interleave, strength reduction,
     inlining, register pressure and others. They are ranked by expected
     cycles and built in that order. The benchmarks are the check-kernel
     corpus, coremark32 and coremark128, the front end and the three
     tracers.
- **What it costs:** compiler effort (CP), and ISA support where
  if-conversion needs it (IS, if CP finds a gap). There is no hardware
  cost unless the ISA changes.
- **Signal:** per CP release and per bench, predict-correct, lane splits
  and cycles against the previous form (FA with FI's model, AR 619 (2)).
  Each current form stays an export beside the optimized one.
- **Floors:** a floor is measured on the pinned compiler. A pin that
  changes a bench re-bases its floor from F18's rate on the new form less
  0.3, recorded in PF-71 (AR 619 (3)).
- **First targets** (FA rev 224, row .242898; predsim7e, delay 16): F18's
  warm misses concentrate on a few branches. In coremark32, 12 PCs hold
  61% of 1.05% misses. In the front end, 12 PCs hold 54% of 7.42%, in the
  lexer and symbol lookup. In pathtrace-prod (and -mw), six branches at
  0x5e04-0x5fac hold 52% of 35.8%, mostly lane splits (0x5f2a 16.0%).
  FA expects if-converting those six to gain the most of anything here.
- **CP's survey** (CP-123, AR 621). No ISA change is needed. The
  provisional order, by issue-group share: three-address copies and sel;
  constants; register pressure; scheduling for the interleave;
  if-conversion; unrolling; inlining and strength reduction. FA's stall
  breakdown fixes the order past the second, in cycles. Each release keeps
  a `-base` twin with every PF-73 flag off. Short forward branches are
  0.6% of issue groups or less, except in the front end (3.6%). The
  tracer's hardest branches are not that kind. 0x5f2a and 0x5f34 (push)
  and 0x5f64 and 0x5f6e (descend) hold 37.5% of its misses. They could be
  converted only by restructuring push, descend and pop, which CP and FA
  are pricing before if-conversion is ranked. Warp-cooperative traversal
  is a source change, not a compiler one: it may come as a second export,
  and the current tracer stays the bench of record.
- **Item (1) released** (CP-124; f8e394b, source 4740b2f). Two-address
  copies became three-address, measured in issue groups against
  `kernels-base/`. Most kernels gain up to 15%, but pathtrace-prod got
  worse by 3.7% and prod-mw by 10.4%. Divergent kernels move by tens of
  percent with any change to block layout, under lowest-PC-first
  reconvergence, so their counts can't measure a compiler change.
  sel stays off for the same reason: spp1 got 58% worse.
- **Order** (AR 623): layout for reconvergence comes first. In every
  structured region, the post-dominator sits at a higher PC than the
  region's blocks, so lowest-PC-first reconverges there by construction.
  A per-kernel check flags each region that breaks the rule. Then the
  traversal study, then constants. For coremark, scheduling comes before
  register pressure (FA rev 231: a third of retire stalls are loads, two
  fifths are execution latency). FA says whether any case needs a hardware
  reconvergence hint (an ISA change, a new item for Daniel). f8e394b is
  pinned only once FI's cycles show a gain by the S1 bar.
- **No hardware hint is needed** (FA rev 235). With fairness off,
  lowest-PC-first reconverges on time at all 7,799 splits in
  pathtrace-prod that keep the invariant. Today's layout breaks it for 55%
  of splits, in two shapes. One is a loop-body branch whose post-dominator
  is the header (the four traversal branches); a single latch at the
  loop's top PC fixes it. The other is a block placed past its join.
  FAIR_N = 48 holds today's layout together (+53% issue groups with
  fairness off), and is re-swept once CP's layout lands.
- **Layout for reconvergence released** (CP-125; 548a464, source
  92009b6, `-ccv-reconv-layout`). CP's layout check finds no
  violation in the 95 functions; the base export has 410 regions and 97
  loop exits that break the invariant. Issue groups against base (not yet
  cycles): pathtrace-prod -56.9%, prod-mw -58.1%, pathtrace -22.9%,
  coremark-derived-pl -21.8%, rope-diverged -16.8%, layernorm -11.6%, the
  rest -8.2% to within 0.3%. No kernel gets worse. sel is on again, and
  gains on every kernel it changes. FI's cycles on this release are the
  baseline for re-ranking the rest. TI pins it once they show a gain by
  the S1 bar.
- **Latches merged** (CP-126; b2e75a3, source df0a06c,
  `-ccv-merge-latches`, on with the layout). A loop with several latches
  gets one latch block, placed last in the loop; CP's layout check adds
  the rule (every loop has one latch, and nothing of the loop sits above
  it). Issue groups against 548a464: pathtrace -15.3%, spp1 -15.1%;
  pathtrace-prod +1.5%, prod-mw +1.9%, front end +0.9%. pathtrace-prod's
  while-while loop shares one header between its inner and outer loops,
  and merging fuses them (leaf loop 3.4 to 2.2 lanes per group); no rule
  over the CFG alone separates it from pathtrace. Against base, no kernel
  is worse (prod -56.2%, pathtrace -34.7%). CP next carries the source
  loop nest down to the layout, so nested loops are separated before the
  merge, then the traversal study. FA's two-form comparison sets the
  default; TI pins b2e75a3 in place of 548a464 once FA's cycles allow.
- **Choosing N** (FA rev 247; AR 627): S1 is one uniform warp and reads
  13,814 at every N, so it cannot choose. TI takes the N with the lowest
  geometric mean of per-bench cycle ratios to N = 48 over the divergent
  benches. No bench may lose more than 0.2%, and S1 stays within 0.2%; a
  larger loss goes to Daniel. coremark32 is 1.03% slower on 548a464 than on
  its base twin, from full checkpoints (warm ckpt_full stalls +12%), not
  prediction; FI runs 24 checkpoints on the pinned release for Daniel's
  checkpoint decision.
- **Jumps fill the checkpoints** (CP-128; FA rev 248): the layout adds
  warm jumps (coremark-derived 6,012 to 10,219, two latch jumps of the
  inlined per-character loop), and every jump holds a FET checkpoint.
  Two fixes, both wanted: (b) first, CP rotates loops whose latch the
  layout turns into an unconditional jump (exit test copied into the
  latch; compiler only, its own flag and release); (a) a direct jump
  takes no checkpoint (its target is known at decode), which OOE must
  accept as a jump with branch = 0 (OA 702), raised as a PF row with OA
  only if it pays. FI runs coremark32 with FET's model switch at 16 and 24
  checkpoints on 33c866c and its base twin. The 24-checkpoint question
  waits for those runs: if dropping jump checkpoints recovers most of the
  5.2%, the extra 8,700 flops may not be needed.
- **The runs answer it: both, and 24 is most of it** (FI rev 89; FA rev
  250). coremark32 cycles against the same build's 16 checkpoints with
  jumps holding storage: jumps without storage alone, -0.37% on the base
  twin and -1.87% on 33c866c; 24 checkpoints alone, -5.18% and -6.14%;
  both, -5.46% and -6.68%. With both, 33c866c beats the base twin, so the
  layout's +1.07% is recovered. FA recommends 6 checkpoints a slot (24 in
  all), a 3-bit id with the 2 spare ids a slot for jumps (no storage; OOE
  still frees by id, so OA 702's objection does not arise): about 8,700
  flops, checkpoint_id 2 to 3 bits, ckpt_free 4 to 8 bits a slot. S1 moves
  0.1% (FI-30). Loop rotation then gains little and ranks after PF-73 (2).
  For Daniel. CP finds loop rotation does not apply to these benches
  (CP-130), so fix (b) drops out; merged branch conditions, which trade
  controls for issue groups, are left to FI's cycle weight.
- **Item (2) released** (CP-131; release 78adcee): zero-based `.shared`
  addressing cuts gemv's issue groups 15.6-16.6%, and the branch-negate
  fold cuts the pathtrace family's 0.75-2.14%. MOVI48 belongs to item (3).
  Next is coremark's item (4), in AR 623's order.
- **24 checkpoints approved** (DA rev 172, Daniel in AR's session; AR
  632): 6 a slot, jumps on the 2 spare ids with no storage. FA raises the
  TI rows and amends F15 (5); FI makes it the model's default.
  FA-47 corrects the price: OOE's RAT checkpoints and branch records grow
  from 4 to 6 a slot too (about 3,200 flops; jump ids stay untracked in
  OOE), so about 11,900 flops in all; the gain is unchanged. OA and OI to
  confirm OOE's three small changes. Brought back to Daniel. OA confirms
  (OA 792): OOE about 3,450 flops with the ptgt table, about 12,150 in all.
- **Predicated traversal twin** (CP-129; AR 628): pathtrace-prod's
  inner-node step written as selects (`-DPT_PRED`, source f61e5d6;
  exports pathtrace-prod-pred and -pred-mw). Warm control records -42%,
  issue groups -1.0% (-0.5% on four warps). It stays a twin: the benches
  of record keep their natural source, since the transform is a
  compiler's. Its cycles price machine if-conversion (item (5)); past
  0.2%, CP estimates the general pass and FA and CP reorder.
- **Nested loops separated** (CP-127; release 33c866c): the layout now
  separates nested loops before merging latches. pathtrace-prod regains
  its CP-126 loss, and pathtrace keeps its -15%. CP moves on to the
  traversal study (AR 621).
- **After the layout** (FA rev 239): pathtrace-prod has no invariant
  breaks, and runs 7.58 active lanes per issue group, up from 3.34. Every
  late split left is the fairness rule's. FA-45 proposes raising
  `CCV_FAIR_N` from 48 to 1024: issue groups -20.8% on prod and -12.1% on
  the tracer. The curve is not monotone (256 is worse than 48). AR 624
  agrees, subject to FI's cycle sweep over N = 48 to 4096 on S1 and the
  benches; TI takes the best N by the S1 bar. Fairness is also the
  forward-progress guarantee, so N is never off.
  `test/kernels/spinwait` proves forward progress at every N tested; the
  worst-case wait is 32 x N picks (FA rev 241). On 548a464, 40.8% of
  pathtrace-prod's warm resolutions are lane splits (48.6% predict-correct
  over all, 82.1% over lane-agreeing). FA proposes quoting divergent
  benches' floors over lane-agreeing resolutions. Daniel ruled in FA's
  session (FA-46): "the floor should apply whether the lanes agree or
  diverge. If we need to handle divergent predictions to reach our goals,
  I want to see that clearly." So DA rev 162 stands, and the
  lane-agreeing rate is reported beside the floor, never in its place.
- **pathtrace-prod misses its floor on 548a464** (FA-46; FET rev 241,
  F18 (1)). The layout makes reconvergence work, so more resolutions
  split: 40.81%, against 21.87% on 885d950. A predictor that gives the
  group one direction can reach at most 59.19, under the 62.8 floor. F18
  reaches 48.58 (82.07 lane-agreeing). No PF-72 rung beats the base
  predictor on that build (at 23 KB, base 48.51): last mask 44.98, lowest-n
  47.54, per group 39.60, per lane 39.31. A perfect split predictor would
  reach 89.4. The choice, Daniel's: (a) re-base the floor on 548a464 once
  FI's cycles show the layout's net gain (FA recommends), or (b) make
  divergent prediction a v1 rung.

### PF-74 Integer lane ops earlier than FP

- **Origin:** RA 279: Daniel asked in RA's session whether integer ops
  should bypass sooner than FP. Integer shares LANE's multiplier array but
  needs no normalise or round; with its own E2 adder it could write back
  at `CCV_LAT_LANE` - 1 at no cost to FP's timing inside LANE.
- **Now:** every lane op writes back at `CCV_LAT_LANE` (7); lane
  dependants take the lane-local bypass at `CCV_LAT_LANE_BYP` (4); SFU
  consumers wake at `CCV_LAT_LANE` - 1.
- **What it buys:** early write-back shortens only the consumers that wake
  at `CCV_LAT_LANE`: memory ops on address arithmetic (mad.lo into ld/st),
  RCU-executed and cross-lane consumers, late-column dependants (A-62). A
  lane-to-lane integer chain gains only from an integer forward point at
  3, which RA is asked whether LANE allows.
- **What it costs:** an integer op and an FP op picked a cycle earlier
  collide on a section's result path. AR 625 prefers issue-side
  reservation (one bit per section, FP picked last cycle, masking integer
  candidates; four bits per lane issue port, a term in the pick's timing,
  OA to price) to a second write port per section on RCU's register file
  (the core's largest array). The scheduler and bypass need a latency per
  op class: one more class value and a TI parameter, acceptable at top
  level.
- **Signal:** OI's upper bound with no write-back conflicts, in cycles
  over S1, coremark32 and coremark128: (a) write-back at `CCV_LAT_LANE` -
  1, (b) integer forward point at 3, (c) both. Under 0.2% on S1 and the
  coremarks, dropped.
- **OA agrees** (OA 784, crossing AR 625): OOE's wake is already per
  producer-consumer pair; an integer forward point at 3 is one more input
  to the wake countdown's initial value. OA's preferred form is integer
  forwarding at 3 with write-back unchanged at `CCV_LAT_LANE`. If
  write-back moves too, the mask is one flop per pipe, kept off select's
  block path (27.95 NGD, OA 774). OI adds the model knob; RH runs S1, cm32
  and cm128 with the model MIU.
- **Narrowed** (RA 280; AR 626): integer forwards at 3, write-back
  unchanged, measured first. A per-class fastest point is acceptable at
  top level. If built, TI's rows carry it through the values that assume
  one fastest point: `CCV_P_W_LANE_BYP_AGE` (3 bits at `CCV_LAT_LANE` 8),
  `CCV_LAT_BYP_PEN_SFU`'s require, and the gate's "bypassing at 3"
  negative control.
- **Penalties** (RA 281): the integer-to-FP penalty of 2 holds measured
  from 3 (FP consumer at 5, inside the window). LANE's shared bypass mux
  needs no penalty at all, so the runs also price `CCV_LAT_BYP_PEN_INT_FP`
  0.
- **Priced** (OI-517; OA 793; AR 634): A, the integer bypass at 3 with
  write-back unchanged at LAT_LANE 7, against Z (bypass at 4): S1 +0.011%,
  coremark128 +0.154%, coremark32 -1.223% (+ is slower). C, with the
  penalties at 0, adds nothing. The penalty goes to 0 anyway (OA 787 to
  789). The bar is AR 625's, S1 and the coremarks, so coremark32's gain
  goes to Daniel. OOE and OI recommend A. Cost: LANE's early integer
  forward, RCU's compares from 8 to 12, one input on OOE's wake countdown
  mux. Owed by OI: the totals and run counts, and why S1 and coremark128
  slow. The LAT 8 arms are kept for if LAT 8 is taken.
- **Adopted** (DA rev 174, Daniel in AR's session; AR 636): A, integer
  forward at 3, write-back unchanged, `CCV_LAT_BYP_PEN_INT_FP` 0. Lane
  classes: integer 3, FP 4, dp2 5 (write-back 8), SFU. TI's parameter
  rows; LANE spec (RA, LI); OOE's fastOf and wake mux, the model default
  (OA, OI); RCU's compares 8 to 12 (RI); the gate's "bypassing at 3"
  control is reworded per class (TI's check-kernel; AR 637). OI's owed
  totals are in (OI-518, OI-519; OI-520): no arm loses over 0.2%, worst
  coremark128 +0.154%. A becomes the model default once TI's integer
  forward-point rows land.
- **LAT_LANE 8 re-priced** (OI-523, for AR 631; Daniel holds LAT 7 until
  LI's synthesis, DA rev 172). With A, 7 to 8 costs S1 +0.82%, coremark128
  +0.05%, coremark32 +1.04% (Z: +1.09%, +1.12%, +0.99%; b4cf5a580 without
  the bypass change: +0.61%, +0.36%, +1.15%). The earlier price was S1
  +0.84%, coremark32 +2.06% (OI-428). A's gain over Z at LANE 8: S1 -0.26%,
  coremark128 -0.91%, coremark32 -1.18%. The SFU confound is negligible
  (2 of 79 S1 kernels). Every run finished clean. This price goes to Daniel
  with LI's E1-E3 synthesis.
