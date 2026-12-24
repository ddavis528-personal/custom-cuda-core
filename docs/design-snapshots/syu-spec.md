<!-- design-snapshot url=https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 tab=SYU rev=184 exported=2026-12-24 status=living -->
> **Snapshot: do not edit.** Exported from *CCV per-block architecture specs*, tab *SYU*, at revision 184 on 2026-12-24 ([live doc](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# SYU — barrier synchronisation unit

Block B, `ccv_syu`, one instance. The barrier table: 64 entries (`CCV_BARRIER_ENTRIES`, from the ISA), CTA-scoped, each with a phase parity (“epoch-tagged” is void, AR 558). A formal target in the strategy (§7). A warp may be demoted while it waits, so the table tracks warps that are not resident.

Owner: SA (SYU block architecture), from 2026-12-17. Its rows are in the register’s SA tab. Drafted 2026-09-27 from the repository at Stage 3. **Scope and ports** was generated from `schema/interfaces.json` and is now updated to HEAD. The agreed additions not yet in the schema are marked *agreed* (SA-4, SA-5). **Internals** is SA’s first pass, S0 to S13, for AR’s review (SA-14).

## Scope and ports

**In**

| Channel | From | Rate | Bits per slot | Wires | What it carries |
| --- | --- | --- | --- | --- | --- |
| `ccv_ooe_syu_bar` | OOE | 1 | 112 | 116 | Barrier and wait reports at retire: arrive, wait, wait.phase, exit, nanowait and mwait (bar\_kind 0 to 5), with the issue and guard masks, the expected phase or the 32-bit count, and the held mark. *Agreed:* 6 arm and 7 init, with init\_count at phase\_mask\[9:0\] (SA-4). |
| `ccv_rau_syu_alloc` | RAU | 1 | 58 | 62 | Barrier entries allocated to or freed from a CTA slot, with the CTA's warp contexts and its last warp's lanes. Also a context's demotion and restore. |

**Out**

| Channel | To | Rate | Bits per slot | Wires | What it carries |
| --- | --- | --- | --- | --- | --- |
| `ccv_syu_ooe_rel` | OOE | 1 | 5 | 9 | The answer to a held wait (kinds 1 and 2): the converged warp's wait is met. |
| `ccv_syu_fet_rel` | FET | 1 | 37 | 41 | The answer to a retired wait FET parked: the lanes released, of any wait kind. |
| `ccv_syu_rau_ready` | RAU | 1 | 5 | 9 | A demoted context’s readiness: its answer, or the answer to a demote when no lane waits (SA-13). |
| `ccv_syu_cru_wait` | CRU | 1 | 37 | 41 | A timed or monitored wait’s count {warp\_id, wait\_count}. A count of 0 cancels. Credited (SA-3). |

Wires count each slot's valid, credit and stall with its payload, times the rate, plus the channel instance's wake; the trace sideband is excluded.

**Sidebands**

- **Kill:** receives the broadcast from RAU, `kill_valid` a cycle ahead of `kill_warp_mask` and `kill_epoch`, outside credits. It acks once quiesced, not merely stopped: it holds no state for the killed warps, and its last message on their behalf, on `ccv_syu_ooe_rel`, `ccv_syu_fet_rel` or `ccv_syu_rau_ready`, has landed (RA-14). `kill_ack` is a level, held with `kill_ack_epoch` equal to the `kill_epoch` it answers until the next kill clears it; a kill during the wait is answered once, with the new epoch (RA-23). Its kill mask covers all 32 warp contexts, parked ones included, because SYU holds barrier state for parked warps.
- **CSR:** a credited request/response port from CRU; the clock gate's override and thresholds are among its CSRs (Q-47).
- **Wake:** 2 inbound channel wakes, ORed into its clock gate's registered wake; it drives the wakes of its three answer channels, `ccv_syu_ooe_rel`, `ccv_syu_fet_rel` and `ccv_syu_rau_ready`, at least `CCV_WAKE_LAT` = 4 cycles before valid.
- **Clock:** `core_clk` ungated, gated inside by its `ccv_clk_gate`; `clk_gated` out to the checker bank under `CCV_CHECK` only.

**Wake sidebands.** These carry no credit and are broadcast to SYU and RAU:

- `cru_twake_valid` and `cru_twake_id`, from CRU at a timed wait’s deadline;
- `dcu_mwake_valid` and `dcu_mwake_id`, from DCU when an armed monitor triggers.

*Agreed*, not yet in the schema: CRU’s lead sideband to RAU alone, at the deadline − `CCV_RAU_WAKE_LEAD` (SA-5, AR 537). SYU never sees the lead and never releases early. Whether a gated SYU needs a wake lead on these sidebands and on kill is SYU-Q3.

## Payloads it drives

Each width comes from its parameter; the tier says whether it is fixed (settled), a placeholder the session sets (provisional), or an encoding never decided (preliminary).

**`ccv_syu_ooe_rel`** to OOE, rate 1, 5 bits per slot. The answer to a held wait (DA's PF-44 variant): the converged warp's barrier has completed, and OOE lifts the rename hold behind its retired wait. A wait FET parked is answered on `ccv_syu_fet_rel` {`warp_id`, `lane_mask`}, 37 bits, exactly once per lane of each retired wait, and a context that is not resident on `ccv_syu_rau_ready` {`warp_id`}, 5 bits, so no answer reaches a later wait (AR's rev 164).

| Field | Bits | Width from |
| --- | --- | --- |
| `warp_id` | 5 | `CCV_W_WARP_ID` (settled) |

## What the S1 model does today

Keeps the barrier table per warp context: its CTA slot, its live lanes (set from RAU's allocate, cleared by OOE's exit reports), whether it is resident, and per barrier id the lanes arrived in the phase in progress. A barrier completes when every context of the CTA has every live lane arrived, or none live; the arrivals clear and the waits pending at that id are answered, and a wait whose arrival has already completed is answered at once. The answer goes where the wait waits: a held wait on `ccv_syu_ooe_rel`, a parked one on `ccv_syu_fet_rel` with its lanes, and a context not resident to RAU on `ccv_syu_rau_ready`. Its negative controls: bar-own-warp (a barrier completes on its own warp's lanes alone), bar-no-exit (the exit reports are ignored, so an exited lane is waited for) and bar-full-last (the CTA's last warp taken as 32 lanes). This is the C++ functional stub behind the same ports (`sim/skel/kernel.cpp`); the RTL replaces it at Stage 4.

## Internals, mechanisms, risks

SYU is one pipeline that takes at most one report and one alloc op a cycle, plus the wakes. It holds lane-grain state per warp context and per barrier entry. Its answers wait in a per-context pending mask, not a FIFO, so the answer queue is bounded by construction. Sizes are first-pass, marked (prov.); SA-n rows settle the rest. The contract history below stands where this section does not replace it.

### S0. Settled with the other agents

- SA-1 (IS, CP): a lane’s arrived bit means it arrived in the phase now in progress. Set at its arrival, cleared at completion. bar.wait waits for the lane’s last phase to complete.
- SA-2 (IS): wait.phase compares ps per guarded lane with the parity of the completion count, one per (CTA, id), 0 at CTA start.
- SA-3 (AR 535, IS): CRU keeps the earlier deadline. SYU sends every timed or monitored wait, and cancels only when no lane of the context waits on time. A twake releases every timed or monitored lane of the context.
- SA-4 (OA 683, MA 586, IS; TI to add): bar\_kind 6 arm and 7 init (init\_count at phase\_mask\[9:0\]). An armed bit per context. An arm never clears wake-pending. An mwake for a resident context sets wake-pending whether or not the context is armed. DCU arms at the MONITOR’s lookup, at execute, which is always before its kind 6 report reaches SYU. A miss, or a line already changed, raises the mwake at the arm itself, so dropping an unarmed mwake would lose a wake (MA re:SA-26). A context’s MONITOR always reports before a younger mwait of the same warp, because per-slot retire is in order (OA 704). A stale mwake, left from an earlier monitor, releases the next mwait early. That is legal: every early return is within the hint, and a nanowait or mwait may return at once, with no lower bound. An mwake between the MONITOR and the mwait must release the mwait, which wake-pending does (IS re:SA-27). So none of the early-wake races (a twake for a replaced deadline, wake-pending carried across a demotion, an old monitor’s mwake, FET’s late wake) is fixed, and the model bins each one.
- SA-5 (AR 537, WA): twake to SYU at the deadline, a separate lead to RAU at the deadline − 40. SYU never releases early.
- SA-6 (WA): readies go one a cycle into RAU’s ready order. Kill: SYU acks on its own quiet, and RAU frees each emptied CTA later.
- SA-7 (OA 683): a wait’s lanes are issue & guard. held only on kinds 1 and 2. No links require for op 2.
- SA-9 (AR 535): one hop until Q-42. No separate release-tail target.
- SA-12 (DA rev 152): SYU has no block budget. 7 and 12 NGD are starting points.
- SA-13 (WA 202, FA-14): op 2’s ready rule, S7.
- FA-12: guard-false lanes are answered at once. nanowait rs = 0 is answered at once. mwait rs = 0 sends CCV\_MWAIT\_BOUND. SYU needs no timed bit from FET.
- Open: SA-8 (FA), FET’s side of the release.

### S1. Pipeline

| Stage | Work |
| --- | --- |
| R | Receiver flops: ccv\_ooe\_syu\_bar’s slot, ccv\_rau\_syu\_alloc’s op, cru\_twake, dcu\_mwake, kill. Every enable downstream comes from these flops (CG-5). |
| D | Decode the kind. Entry e = barrier\_base\[cta\_slot\] + barrier\_id. Read the context’s flops. Issue the arrived-lane array read of row warp\_id: one array for an arrive, wait or wait.phase, both for an exit. Apply an alloc op (S7) behind any report that landed before it. |
| X | Array data back. Forward a same-row write from M, else from W, and zero the segment if its row-valid bit (S2) is clear or was cleared since D (the completion bypass). Compute: an arrive’s new segment and, under a count, its split (S4); a wait’s met lanes; an exit’s new live mask and 16 covered bits. |
| M | Write the array row and load W with it. W is the write-done register, needed because ccv\_common\_rf\_1r1w returns the old word on a same-cycle read and write (AR 558 (H1)). Update covered, counter, parity and the per-lane wait state. Apply an arrive’s completion, by either rule (S4). Mark the (CTA slot, id) pairs an exit or an init makes completable. |
| C | Completion unit. It applies one check-set completion a cycle (S5): clear row-valid and covered for the CTA’s contexts at id, and flip the parity. For every completion, from M or from the check set, it moves every matching waiting lane into its context’s pending mask (S6). |
| A | Answer select, one context a cycle per output channel, from the pending masks (S6), into the send flops. |

Report to array read is 1 cycle. An arrive that completes a phase has its answers in the send flops 5 cycles after R, plus the links. Every SYU link is 2 cycles today, and the model reads each one from the generated link derives, never a constant (AR 560 (d); one hop until Q-42, AR 535). One report a cycle uses at most one read of each array and the next cycle’s write, so a ccv\_common\_rf\_1r1w’s one read port and one write port are never contended. Answers read no array. Same-row reports at distances 1, 2 and 3 take their row from M, from W and from the array.

### S2. State

| Structure | Size | Holds |
| --- | --- | --- |
| Arrived lanes, A0 and A1 | 2 x ccv\_common\_rf\_1r1w 32 x 256 (AR 375) | Row = context; A0 holds ids 0-7, A1 ids 8-15, 32 bits an id. Bit = “this lane arrived in the phase now in progress” (IS re:SA-1). |
| Row-valid | 32 x 16 = 512 flops | Per (context, id). Clear means the segment reads as zero. Clearing many at completion is the bulk clear an RF cannot do. |
| Covered | 512 flops | Per (context, id): (arrived OR NOT live) is all ones. Default-rule completion is the AND of covered over the CTA’s contexts. |
| Context | 32 x 44 = 1,408 flops | valid, cta\_slot 3, resident, held, armed, wake-pending, timer-live, ready-pending, cancel-pending, killed (a decision bit: wakes, ops 2 and 3, and D’s drop test it; SI-8), live lanes 32. In Phase 2, live is in syu\_bar, beside covered (S14). |
| Per-lane wait | 32 x 32 x 7 = 7,168 flops (SYU-Q1: flops) | Per lane: kind 2 (none, barrier, phase, timed-or-monitor), id 4 (or timed vs monitor), expected parity 1. |
| Pending answers | 32 x 32 = 1,024 flops | Per context, the lanes whose wait is met and not yet answered. |
| Barrier entry | 64 x 21 = 1,344 flops | Count n (10), arrival counter (10), phase parity (1). |
| CTA slot | 8 x 44 = 352 flops | valid, barrier\_base 6, barrier\_count 5, warp\_mask 32. |
| Check set | 8 x 16 = 128 flops | (CTA slot, id) pairs to test for default-rule completion. |
| Pipeline and send flops | about 1,020 (prov.) | R to A, W (256), the four send slots, and the twake and mwake masks (64, ungated, S10). |

First count: about 13,420 flops and two 1 KiB arrays, which AR accepts (AR 558 (b)). SYU has no block budget (DA rev 152); the S1 bar governs. The per-lane wait state stays in flops (SYU-Q1, AR 558). An RF would need per-(context, id) waiting masks, 16,384 bits, read one context a cycle on the ports the reports use. At 896 bytes the wait state is over CCV\_MACRO\_RF\_MIN\_BYTES (512), so it could be a register file. It stays in flops on the access it needs: C moves every context of a CTA that waits at a completing id to pending in one cycle, which a one-read array cannot serve (AR 565 (2)). In one unit, with a flop at CCV\_MACRO\_AREA\_FLOP\_PCT (300) of an RF bit (AR 565): 13,420 flops are 40,260 RF-bit units, and the two arrays are 16,384, for 56,644 in all. AR 558 (b)’s estimate was 13,100 flops. The model reports this sum at M0; it is reported, not bounded (AR 566 (3)).

The per-(context, id) phase-done bit (AR 484) is void. A re-run wait reads its lanes’ arrived bits: clear means that lane’s phase has completed, and it is answered at once. The third 32 x 512 array of SA’s response re:SA-1 is not needed either: row-valid gives the bulk clear, so the arrived bit is IS’s exact bit (AR 558 (c)).

### S3. Reports (ccv\_ooe\_syu\_bar), by kind

Lanes: the arriving, waiting, init and exiting lanes are all issue\_mask & guard\_mask. A guard-false lane of a predicated exit stays live, and the exit report carries its guard like every other kind (SYU-Q5; OA 699 (a), refining OA 698). A drained, the refused one included, never leaves OOE while that warp has a report not yet sent (OA 699 (f)). With a credited port and bounded links, the free’s links require holds on send times (SA-19). Order (OA 698, OI re:SA-16): at most one report a cycle; a second one stops OOE’s retire for a cycle (stall.bar\_port, OOE’s bin). One warp’s reports arrive in program order, but SYU assumes no order across warps. A converged bar.sync is two reports, an arrive and then a wait in a later cycle, and held is set only on the wait. Every kind, 4 to 7 included, is sent at retire. For every wait kind, issue\_mask & \~guard\_mask lanes are answered at once (FA-12 (2)).

- **0 arrive.** OR the lanes into the segment and set row-valid. Recompute covered. M tests and applies completion by either rule (S4). A report whose cta\_slot is not live is dropped (CCV\_LAT\_SYU\_SLOT\_SLACK).
- **1 wait.** Met lanes are those whose arrived bit is clear. That includes a lane that has never arrived since CTA start: it has no pending arrival to retire, so it passes at once (ISA 1.9 O-99, Daniel 2026-12-17; IS re:SA-15 (b)), and a bin counts it. They go straight to pending. The rest record kind barrier and the id. held (kinds 1 and 2 only) sets the context’s held flag.
- **2 wait.phase.** A lane is met if the entry’s parity equals its phase\_mask bit (IS re:SA-2: the parity of the completion count, 0 at CTA start). Otherwise it records kind phase, the id and the expected bit.
- **3 exit.** live &= \~lanes. Both arrays are read at the row, all 16 covered bits recomputed, and every id of the CTA marked to check. A final exit leaves live at 0, so every covered bit is set. Only the default rule reads live. Under a count, exits count for nothing: they neither complete the phase nor lower n, and a count the exits leave out of reach hangs, as O-74 defines (IS re:SA-21 (d), CP-107).
- **4 nanowait.** rs = 0: all lanes met. Otherwise, if wake-pending is set: all met, and wake-pending clears. Otherwise the lanes record kind timed. If timer-live is clear, SYU sends ccv\_syu\_cru\_wait {warp\_id, rs} and sets timer-live. If it is set, SYU still sends, and CRU keeps the earlier deadline (AR 535). If the context’s cancel-pending is set, its 0 goes first (S9).
- **5 mwait.** If wake-pending is set or armed is clear: all met, and wake-pending and armed clear (SA-4). Otherwise the lanes record kind monitor, and SYU sends ccv\_syu\_cru\_wait with mwait\_bound, or CCV\_MWAIT\_BOUND if that is 0.
- **6 arm** (SA-4; TI to add). Set armed. Wake-pending is left alone (MA).
- **7 init** (SA-4; TI to add). If any lane is set: count\[e\] = init\_count. The count is 10 bits, 1 to 1,023, and 0 selects the default rule. A count of 1,024 is not a count: it is legal only in a 1,024-thread CTA, where it equals the default, so the compiler emits 0. There is no eleventh bit (IS re:SA-15 (c), closing AR 558 (H3)). With n >= 1 and counter >= n, the phase completes in M. The init keeps the arrived lanes and any parked ones. If it completes one phase or more, it does so as an arrive would, and C releases the waiters. This is ISA O-74, which compiled code can reach (CCVBarrierInit keeps an init beside its arrive when counts differ), so the model neither asserts nor faults (IS re:SA-21 (c), CP-106 (b)). With n = 0, mark (slot, id) to check.

### S4. Completion

- **Default rule** (count 0). A (slot, id) completes when covered is set for every context in warp\_mask\[slot\]. M tests this for an arrive’s own (slot, id), from its new covered bit and the other contexts’ bits. C tests one (slot, id) a cycle from the check set, by find-first, for exits and an init with n = 0.
- **Count rule** (n >= 1). In X, need = n - counter. If the arrive’s popcount p < need, counter += p. Otherwise the lanes up to and including the need-th set lane (ascending) complete the phase. In M, the later lanes are the next phase’s arrivals, and counter = p - need. A report with p - need >= n would fill a second phase too, which is possible only for n < 32. It does: one report completes several phases in turn, its ascending lanes filling each (IS re:SA-15 (a)). At n = 10, 32 lanes complete three phases, and lanes 30 and 31 are the fourth phase’s first two arrivals. SYU applies all of a report’s phases together in M, in a fixed hold of at most h cycles whatever k is, and the parity flips k mod 2 (P13; until SI-26 it was one phase a cycle). C releases the bar.wait waiters at the first completion, and matches wait.phase waiters against the report’s final parity only. ccv-sim applies all the phases in one instruction, so a waiter never sees an intermediate parity (CP-105 (a)); IS confirms that this conforms. bar.wait.phase tests the parity as a level and names a phase only modulo 2. A waiter that sees two completions stays parked until the next one, and if none comes it hangs: defined behaviour, not a fault. Keeping a parity waiter within one phase is the program’s obligation (IS re:SA-21 (a), CP-106 (a)). Only the last, partial phase’s lanes are written to the row. A lane whose arrival landed in an earlier phase of the report has a clear bit, so its wait passes at once. Only the phase boundaries and the parity are architectural; how SYU reaches them is its choice. One phase a cycle, accepted for v1 (AR 564, SA-20 (b)), broke ccv\_ooe\_syu\_bar’s response bound (SI-26), and P13’s k-phase apply replaces it. Its hold of at most h − 1 cycles backs up only the reporting slot’s retire in OOE (OA 703). It does delay the held set across warps (drained, exit, kill, slot frees; OA 700/701), because those wait while any bar report is unsent. The cost is measured, not designed out. The model bins syu\_d\_hold by cause (counted phases, alloc op ahead, C-stage check), with peak and sum. OOE counts stall.bar\_credit per slot and in total. A directed barcount kernel at n = 1 with 32 lanes arriving in one report (syu\_barcount1) is the worst case. Under P13 it meets the bound; with one phase a cycle, the control SYU\_KPHASE\_SERIAL, it must fail. The bar receiver stays at CCV\_CREDIT\_DEPTH (SA-20 (c)).
- **What completion does** (C). Clear row-valid and covered of every context in the CTA at id, then set covered where live is 0. Flip the parity. An arrive’s completion, by either rule, is applied whole at M in its own cycle (AR 558 (H2)). M clears, flips, and then writes its own row with only the next phase’s lanes, setting that row-valid bit, so they survive. C then only moves the waiters. A completion from the check set is applied by C. In the cycle C clears a (slot, id), C’s clear wins over an arrive M writes there, because that arrive was in the phase now completing; an arrive one cycle later is in the next phase. Under the default rule, a lane’s second arrive in the same phase changes nothing, as the arrived bits hold it (IS re:SA-15 (d)). Under the count rule every arrival counts. Every lane of the CTA’s contexts with kind barrier at id, or with kind phase at id and an expected bit equal to the new parity, moves to its context’s pending mask.
- **The completion bypass.** A row that X read before C cleared its (context, id) writes back only its own new lanes.

### S5. The check set and exits

An exit can make up to 16 ids completable at once, and an init with n = 0 one. Each sets its (slot, id) check bits, and C drains them one a cycle. An arrive’s own completion needs no check bit. M applies it (S4) and C moves its waiters the next cycle, so a barrier’s last arrival has its answers in the send flops at R + 5.

### S5a. Rulings for the model (SI-1, SA)

SI’s model choices where S1 to S8 were open, as SA ruled on them. Each is checked against ccv-sim 040a255 (Interp.cpp arrive, initBarrier and retireIfComplete; main.cpp’s exit re-check) and ISA v1.9 O-74 and O-59.

- **(a) Count-rule forward.** X’s need = n − counter reads the counter as M leaves it, forwarded from M when M holds a report to the same entry, as arrived bits are forwarded (S1). Agreed.
- **(b) A wait that meets a completion.** A wait recorded at M in the cycle C moves the waiters of an M completion read its arrived bits after that completion, through the forward, so D found it met at once. C excludes it, or it would be answered twice. A wait recorded at M in the cycle C applies a check-set completion read its bits before C’s clear, so C includes it (the C-to-M path), or it is never answered. Both follow from S6’s rule: one answer per lane per wait. Agreed.
- **(c) Default completion needs an arrival.** Under the default rule a phase completes only if some lane arrived in it: the OR of row-valid at (slot, id) over the CTA’s contexts. An exit marks for checking only the ids where that OR is set. ccv-sim re-checks at an exit only ids some warp has arrived at, and only while some lane of the CTA is still live. So the CTA’s final exit, which leaves no live lane, completes nothing, even at an id with arrivals. Without both rules barriers\_end differs. Agreed, and the second rule is added.
- **(d) A held wait’s answer.** ccv\_syu\_ooe\_rel releases the whole converged warp. So a held context is not eligible in A until no lane of it still waits, and its pending lanes accumulate until then. This is the case where some lanes are met at once (an arrival in an earlier phase of a counted report) and others at a completion. Agreed.
- **(e) Op 0 and the timer.** Op 0 keeps timer-live and cancel-pending. Op 1’s 0 (S7) needs them, and a pending cancel still goes. Agreed.
- **(f) Op 2’s ready.** Ready-pending is set when no lane waits at a barrier or phase AND (some lane is pending, or no lane waited on time or the monitor). Timed includes monitor. Otherwise the ready goes at the last barrier lane’s answer, or not at all for timed-only (S7). Agreed.
- **(g) X held behind a counted report.** While D holds R behind a counted report, X keeps capturing M’s row write each cycle, so the next report sees every phase M applies. Agreed.
- **(h) Init over arrivals already made. O-102.** Daniel ruled O-102 (IS-32, IS re:AR-573), which closes SA-29. A bar.init whose new count n is at or below the arrivals already made in the current phase completes the phase at once with all of them. None carries, so such a phase may complete with more than n arrivals. Arrivals made after the init follow O-74: within one report, the lanes past the nth are the next phase's (S4). So SYU keeps no arrival order and rewrites no carried rows. The counter counts arrivals under the default rule too, newly arrived lanes only (a second arrival in a phase changes nothing), so an init can test counter >= n. When it holds, M applies the completion whole, as for an arrive (S4): clear row-valid and covered, flip the parity, counter = 0, and C moves the waiters the next cycle. The interim this item held is withdrawn: the first n by context then lane, the carried-row rewrite, syu\_d\_hold cause init\_carry and the bin init\_carry\_multi\_report. In their place is the bin init\_completes\_all, with a control that carries the lanes past the nth and must fail. The oracle moves with it: CP changes ccv-sim's initBarrier to complete all, and syu\_initover's expected words change (CP-114). Until TI's compiler pin carries that ccv-sim, a syu\_initover barriers\_end mismatch is reported as the known item O-102 (pin), not as a pass, and nothing else may differ. CP released it as compiler 7596190 (CP-115): the ISA records O-102 there, and syu\_initover’s barriers\_end is 0 0 3 1 1, with out0 and out1 equal to 100 + l. TI’s pin move to 7596190 or later clears the known item.
- **(i) An id at or past the CTA’s barrier count.** Such an instruction faults F-BARRIER at dispatch (O-59; ccv-sim Interp.cpp), so it never reaches SYU. SYU asserts that every reported id is below barrier\_count, a never-happens check with an injecting control, beside the id < 16 one (S12). Agreed.
- **(j) Reports behind a pending check (SI-3). Ruled, wider than asked.** ccv-sim re-checks at an exit against the CTA as it stands at that exit. The check set defers that test by up to its drain, so a later report of the same CTA can change what the test sees. Two cases: the CTA’s final exit, after which no lane is live and the test completes nothing where ccv-sim completed; and a lane’s next arrive at the same id, which M takes as a repeat in the completing phase and loses, where ccv-sim counts it in the next phase. So D holds every report of a CTA slot while that slot has a check bit set: the OR of its 16 check bits, matched by slot. Exits, arrives, inits and waits are all held; ops are not. The guard stays: a test that finds no live lane completes nothing, binned, and with the hold it is never expected. It is binned as syu\_d\_hold cause C-stage check, with peak and sum. The bound is the drain: 16 cycles for one slot, and up to 128 when other slots’ bits are ahead in find-first. As with the counted hold, the cost is measured, not designed out. Tests: SI’s check-drain, with control syu-exit-skips-check-hold. Add check-drain-rearrive: an exit marks an id, and another warp of the CTA arrives there again within the drain. Its control holds exits only and must fail. The hold also looks ahead (SI re:SI-3): D holds while an exit or an n = 0 init of the same slot is past D but has not yet set its check bits, which it does at M. In the model that is M, because D issues to X only after M’s report applies. The RTL covers every stage between D and the one that sets the bits. SI’s controls are syu-no-check-hold and syu-check-hold-exits-only.

### S6. Answers

- **pending\[c\]** is ORed in by D (met at once), C (completion), and the wakes (S8). A lane leaves waiting as it enters pending, so it is answered exactly once per wait.
- **A** picks, for each of ccv\_syu\_ooe\_rel, ccv\_syu\_fet\_rel and ccv\_syu\_rau\_ready, the lowest context with pending lanes that routes to it and a free credit:
  - not resident: rau\_ready;
  - resident and held: ooe\_rel {warp\_id};
  - resident: fet\_rel {warp\_id, pending}.
- Sending clears pending\[c\] (and held, for ooe\_rel). FET takes one ccv\_syu\_fet\_rel a cycle and never refuses one, so the credit always returns. FET clears the released lanes in the warp’s current state and in every live checkpoint of its slot. It asserts that a release names only waiting lanes of a resident warp, which SYU’s pending guarantees. During a demotion, FET applies a release that lands before step 3 (FET tab F4) and drops one that lands after, binned. A barrier lane whose release was dropped was already counted as released by SYU, so no lane waits when op 2 arrives and SYU readies the warp at once (SA-13). A timed lane in that window runs its wait again once: a late wake (SA-8; FET tab F8). So up to three answers leave a cycle, one per channel, and a 32-context release drains its fet\_rel answers in 32 cycles. RAU’s restore order is slower than that anyway (WA re:SA-6 (a)). Its S1 price is measured, not assumed (SA-9 (c)).
- The route is read at send time, so a demotion between completion and send is safe: the answer becomes a ready.

### S7. Alloc ops (ccv\_rau\_syu\_alloc), never stalled

- **Op 1 allocate.** Set the slot (base, count, warp\_mask), each context’s cta\_slot, live (32, last\_lanes + 1 for warp\_id) and resident. Clear its waits, pending, armed and wake-pending. If timer-live is still set from the context’s previous CTA, set cancel-pending. One 0 to CRU then clears the old deadline before the new CTA’s first wait, in order on the channel. This also covers a killed context (AR 559). A twake that crossed the 0 only sets wake-pending, which is a legal early release. Every entry of the CTA gets count 0, counter 0 and parity 0 (O-88). Row-valid is already clear from the free.
- **Op 2 demote.** Clear resident and held. Drop the context’s timed and monitor lanes: FET rewinds them and they re-run (FA-13 (3)). Send no cancel, so CRU’s deadline and RAU’s lead stand. Convert pending lanes to ready-pending. Then:
  - if no lane waits at a barrier or phase, and no lane waited on time or the monitor, set ready-pending;
  - if only timed or monitor lanes waited, send no ready: RAU restores on the lead or an mwake (SA-13, WA 202);
  - otherwise the ready goes when the last barrier lane is met.
  - ready-pending becomes one ccv\_syu\_rau\_ready in A.
- **Op 3 restore.** Set resident. Clear the context’s per-lane wait state and pending: the restored lanes fetch their waits again (AR 470). Op 3 leaves RAU with the restore-activate, at PCA done + 1. FET has held the warp since restore-allocate + 1, about 40 cycles earlier, so a release sent after op 3 finds the warp held. Until the re-run wait arrives SYU has nothing pending for the context, and that wait is released at once if wake-pending is set (WA re:SA-18 (a), re:AR 545). RAU drops a ready for a warp that is ACTIVE or in its demote cycle, binned ready\_dropped (WA re:SA-18 (b)). Op 3 clears pending, so SYU sends no ready after it.
- **Op 0 free.** Clear the slot, its contexts and their row-valid, covered and wait state. It is idempotent.
- Ops apply at D, behind earlier reports. D can stall: for one cycle per further phase of a counted report (up to 31 at n = 1), or while ccv\_syu\_cru\_wait has no credit. So SYU applies its bar and alloc receivers as one ordered stream (AR 561 (3); SA’s choice of form). An op that lands during a stall waits in an op queue, in arrival order behind the reports received before it, and is never dropped. When a report and an op land in the same cycle, the report is applied first. RAU sends at most one op a cycle, choosing demote, then free, then restore, then alloc. Op 2s may come back to back, and so may up to CCV\_RAU\_MIG\_MAX (4) op 3s (WA re:SA-18 (d)). A D stall can outlast 4 ops, so the op queue is the alloc receiver’s CCV\_CREDIT\_DEPTH (4) entries; a longer stall backs up into RAU through that channel’s credit. RAU waits on that credit. None of its sequences has a fixed latency on the channel, op 3 and the restore-activate slip together, and op 1’s CCV\_RAU\_ADMIT\_LAT is a minimum. Each D hold drains without waiting on RAU, so there is no deadlock. WI bins stall.syu\_alloc\_credit, with peak and sum (WA re:SA-20 (d)). A killed CTA’s op 0 may reach SYU before SYU acks the kill, and is applied when it arrives. No op 1 that reuses a killed context comes before the ack: RAU sends it at least CCV\_RAU\_ADMIT\_LAT (10) cycles after it registers the last ack. But an op 1 whose admission search ended before the kill, for a context that was FREE then, may still arrive after the broadcast, even after SYU’s ack, held behind D on the credit. SYU applies it (WA re:SA-25 (b)). A context’s op 0 always reaches SYU before the op 1 that reuses it (WA re:SA-18 (c)). A report already past D for a context an op just changed reads the new flops at M. The ordering cases are S12’s formal properties.

### S8. Wakes

- **cru\_twake {id}** (at the deadline only; the lead goes to RAU alone, AR 537). Every lane of the context with kind timed or monitor moves to pending. timer-live clears, since CRU cleared its deadline itself. CRU takes one ccv\_syu\_cru\_wait a cycle. A count c gives its twake max(c, 1) + 1 cycles after CRU takes it. A 0 clears the deadline, does nothing if none is live, and is never answered (AR 560). CRU needs no fired flop: wake-pending lets a wait re-run after the twake release at once (re:AR 545 (3)). If no lane waited, wake-pending is set.
- **dcu\_mwake {id}.** Every lane with kind monitor moves to pending, and armed clears. If no lane waited, wake-pending is set. Then, if no lane still waits on time and timer-live is set, cancel-pending is set: one ccv\_syu\_cru\_wait {id, 0} goes in A’s cru slot.
- A wake for a context that is not resident only sets wake-pending, which the re-run wait consumes. Both sidebands may fire in one cycle. Each accumulates in its ungated mask (S10), and D takes one context’s wake a cycle from each, by find-first.

### S9. Kill

**Scope and ordering (SA-25, WA re:SA-25).** A host kill names whole CTA slots, and a fault takes every context that is not FREE. An exited context is FREE, so it is never in the mask. SYU asserts that every killed context it holds state for has its whole CTA killed. A machine check’s mask is all ones, FREE contexts included, so the assertion ignores bits for contexts SYU holds nothing for. No op 2 or op 3 for a killed context leaves RAU at or after the kill’s registration: a demote never queues, and a restore waiting on arbitration is dropped. SYU still applies such an op as a no-op until the next op 1, binned. The kill squashes the killed contexts’ reports in R to A, a multi-phase report D is holding among them, and clears their pending and send flops. It never squashes the op queue: ops are applied in order, and an op 1 queued for a context that was FREE at the kill must survive. SYU sends CRU no 0 at the kill. It acks within CCV\_SYU\_KILL\_ACK\_BOUND (8) once its last answer for those contexts has landed, at most 3 cycles after the squash on the 2-cycle links. A D hold for another CTA does not delay the ack (WA: sound).

The cycle after kill\_valid’s mask lands in its boundary flop (S14 P4), SYU clears the masked contexts’ wait, pending, ready-pending, armed and wake-pending. timer-live stays, so that op 1 sends the 0 (S7). It voids in-flight pipeline entries and send flops for those contexts. Arrived bits and slots stay until RAU’s op 0 for each emptied CTA (WA re:SA-6 (c)). kill\_ack rises with the epoch once no stage holds a killed context: at most the pipeline depth, 6, plus two (P4), inside CCV\_SYU\_KILL\_ACK\_BOUND = 8. SYU sends CRU no 0 at a kill, and CRU is not a kill receiver (SYU-Q4, AR 559). A killed context is next used by an op 1. Its 0 (S7) clears the old deadline before the new CTA’s first wait, in order on the same channel.

### S10. Clock gating and wakes

SYU is idle most cycles. One ccv\_clk\_gate covers the block, woken by the two inbound channel wakes. The state banks gate per row on their write enables: context row, lane-wait row, entry, slot. Each is 8 flops or more, with its enable from D/M/C flops.

twake and mwake (SYU-Q3, AR 558) are one-cycle pulses with no lead. Each lands in an accumulating 32-bit mask on core\_clk, one bit per context, which SYU’s gated logic clears once it takes the bits. As built (S19, P14, re:SI-32), the capture is two stages on core\_clk. Stage 1 is 12 raw flops. Stage 2 (tw\_hit, mw\_hit) is gated on stage 1’s valid or on a hit still set. The slices’ wake bits are the accumulation. Both masks are ORed into the gate’s enable. That is 64 flops outside the gating rule, within SYU’s 2% allowance of about 262, so there is no waiver, no interface change and no added latency. Kill stays as the Common tab has it: gated receivers, the mask and epoch held until the next kill, and a core\_clk wake edge detector (CCV-L22). Reset: one flopped reset, distributed to every endpoint in the same cycle (RST-1, RST-2). The arrays need no reset: row-valid covers them.

### S11. Where NGD bites

- **Count split (X).** A 32-bit popcount plus “the need-th set lane” select (a prefix count compared to need). If it does not fit 25, it takes a second X stage.
- **Completion release (C).** The id compare and match over 1,024 lanes. Fan the id and parity out as a tree, and register per-context matches if needed.
- **Default check (M and C).** A 16:1 column mux of covered per context, then a 32-input AND masked by warp\_mask: about 10 NGD. At M it follows the covered update. If M then exceeds 25, an arrive’s default-rule completion moves to C, with D holding arrives and inits to that (slot, id) until C has taken it.
- **Find-first.** Over 128 check bits (C) and over 32 pending contexts per channel (A): about 8 NGD each.
- **The ports.** 12 NGD a side by default. The 112-bit report goes straight into R. Every output comes from the send flops, kept apart by (\* keep \*) copies (NGD-4).

### S12. What the cycle model holds and counts

- **Properties, as assertions in the model and later formal** (SYU is §7’s first formal target):
  - one answer per lane per wait;
  - no answer for a lane not waiting;
  - an exited lane is never waited for;
  - completion iff every live lane arrived (default) or the counter reached n (count);
  - parity flips once per completion;
  - kill\_ack within the bound;
  - pending is bounded, with no FIFO overflow possible;
  - op ordering: a free never precedes its alloc, and a report for a dead slot is dropped; no report for a context arrives between its op 0 and the next op 1 (AR 561 (3)), with a negative control that injects a late report.
- **Bins:**
  - arrive, wait met at once, wait parked, wait.phase met or parked, a wait from a lane that never arrived (O-99);
  - completions (default, count, by exit), split reports, and reports completing two or more phases;
  - pending depth, cycles from completion to last answer sent, answers per channel, credit stalls per channel;
  - cru\_wait sent and cancelled, twake and mwake releases, wake-pending hits, mwait with nothing armed;
  - readies (at op 2, deferred, none for timed-only);
  - kill ack latency, completion bypasses, and same-row forwards from M and from W. Also: reports held for a credit, and the cycles OOE waits on ccv\_ooe\_syu\_bar (AR 558 (a): over 0.2% of S1 opens a PF row); 0s sent at an mwake and at op 1; stale twakes that set wake-pending after an op 1.
- **Negative controls:**
  - kept: bar-own-warp, bar-no-exit, bar-full-last;
  - new: count-no-split, phase-parity-invert, wake-pending-ignored, armed-ignored, guard-false-waits, ready-for-timed-only, no-completion-bypass, no-W-forward (caught by same-row reports at distances 1, 2 and 3), and C-clear-erases-overflow (caught by a completion and an overflow arrival in one report).

**Oracle checks (SA-22, TI-859).** Nothing per wait is checked against the oracle, because whether ccv-sim blocked a wait depends on its own warp order. Three checks stand instead:

1. At kernel end, SYU’s completions per (CTA, id) equal ccv-sim’s final Epoch, read from gen-oracle’s barriers\_end file. TI builds that file from ccv-sim’s -bar-epochs FILE, which writes one ‘\<ctaid> \<id> \<epoch>’ line per (CTA, id), sorted, and comes in CP’s next release (CP-108 (3)). SYU names any (CTA, id) that differs.
2. SYU’s own assertions hold. Every lane released had its wait met (its arrival’s phase completed, parity matched, or O-99). Every wait lane is released exactly once, unless a kill or a demotion rewind ends it. Under the default rule, with no count and no exit mid-phase, a lane’s k-th plain wait after its k-th arrive is released by completion k (CP-108 (4)), and SYU asserts that too. Every reported id is below 16, because ids 16 to 63 fault at decode with F-ILLEGAL (FA-28 (2), CP-108 (7)).
3. OOE’s compare finds no data mismatch in a kernel that reads across a barrier.

**Directed kernels (SA-23).** TI writes these as test/kernels .s files with a kernel.cfg each, and SI takes them over. Each kernel’s intent, the bins it must reach and the control that must fail. Besides these, the released compiled kernels cta-reduce-128, transpose-128, sgemm-128, m0bar16 (ids 0 to 15, 5 CTAs), m0bar1024 (1 CTA of 32 warps) and spinwarp cover the common paths. CP released hand .s kernels for (1), (2) and (5) in compiler release 40b24d4 (CP-113): test/syu-barcount1.s, syu-initover.s and syu-partexit.s. Each comes with its expected words, its barriers\_end epochs and its control, and SA has read all three against this list (SA tab, re:CP-113). syu\_barcount1 adds a default-rule barrier #2 to order the slot writes, because a count of 1 orders nothing. syu\_initover’s first init is n = 24 against 32 arrivals, and its second is n = 40 against 8 carried arrivals. syu\_partexit’s exit is a BRA\_PRED to C\_EXIT, and its barrier #1 (count 64) makes the exit the last event. The seven directed kernels:

- **syu\_barcount1:** one CTA of 4 warps runs bar.init #1 with n = 1. Each warp, with all 32 lanes, writes its .shared slot, arrives at #1, waits, then reads a neighbour’s slot. Bins: a multi-phase report with k = 32; syu\_d\_hold (counted) peak 31; stall.bar\_credit. Control: a count rule that drops the lanes past the nth must fail the barriers\_end check. This is AR 564’s worst case. TI can write it now.
- **syu\_initover:** warps arrive at #2 under count 0, and some lanes park on bar.wait #2. Then one warp runs bar.init #2 with an n the arrivals already meet, so the init completes the phase at once and releases the parked lanes. A second init uses an n they do not meet. Bins: init\_completes, init\_over\_parked, init\_carry. Control: an init that does not re-check the arrived lanes must hang. It waits on the BAR\_INIT row (TI’s SYU batch).
- **syu\_barphase:** CP’s double-buffered producer and consumer, arrive on one barrier and wait.phase on the other. Bins: wait.phase met and parked, both parities. Controls: CP’s -ccv-test-bar-phase-invert, and SYU’s parity-inverted match.
- **syu\_neverarrived:** one warp runs bar.wait #3 and never arrives at #3, and no warp ever arrives there. Under O-99 it passes and the kernel ends. Bin: wait\_never\_arrived. Control: blocking until a completion must hang. It waits on CP’s O-99 change to ccv-sim, which is done. Release 3b64540 carries CP’s barwait-unarrived (2 warps; its control deadlocks), which this kernel can reuse (CP-108 (2)).
- **syu\_partexit:** in warp 0, lanes 0 to 15 take a predicated exit while lanes 16 to 31 and warp 1 wait at the default barrier #0. The exit’s coverage completes the phase. Bins: exit\_partial and exit\_completes (the C check set). Control: bar-no-exit. TI can write it now.
- **syu\_demote:** a CTA of 32 warps, beyond tier 1’s 4, runs several bar.sync rounds with a .shared exchange, so waiters demote and come back through op 2’s ready and op 3. Bins: ready\_on\_op2, op3\_restore, wake\_pending, and the release tail. Control: dropping the ready at op 2 must hang. CP’s compiled m0bar1024 already has this shape.
- **syu\_kill:** a kill lands while lanes wait at bar.wait and one lane waits in a nanowait with a large count. A second CTA then reuses the contexts. Bins: kill\_with\_waiters, kill\_timer\_live, and the 0 sent at op 1. Controls: a kill that leaves pending set must fire the stale-release assertion, and omitting op 1’s 0 must fire the CRU timer assertion. TI adds a kill at a bar.wait, because no current kill kernel kills at a wait.

### S13. What M0 needs from others

**M0 (SA-24, AR 566).** The model is sim/syu/ at SYU’s ports, cycle-accurate to S1: one report and one op a cycle, answers at R+5, all of a report’s phases in one fixed hold (P13), the find-first sends, the credit loops and the 8-cycle kill ack. It carries S2’s state as named flops and arrays, so the RTL is a transcription. M0 passes when all five of these hold:

- Every kernel and control passes on both hosts against the oracle, every S12 bin is reached, and every S12 negative control fails.
- Every never-happens check and unit test passes, each with an injecting control that fails. At least: no report between op 0 and op 1 (AR 561, the late-report control), the one ordered stream, the CRU 0 rules (AR 559, 560) and the kill-ack bound of 8.
- Kernel cycles on S1, cm32 and cm128 are reported, the model against the stub that answers at once, counted by M0’s rule (rau-impl.md section 5) and held to Daniel’s 0.2% bar (DA 114). A delta over 0.2% goes to AR, with the PF row SA-20 (b) names. A timed wait’s sleep to its deadline is the instruction’s semantics, not SYU’s cost (SA re:SI-7; Daniel confirmed, 2026-12-18: a timed wait can be an exception to the normal performance rules). The stub’s at-once answer is legal (SA-27), but it sleeps nothing. So a kernel that runs a nanowait with a nonzero count, or an mwait, is reported apart from the bar’s S1 sum, with its own delta: wait today. For each such kernel SI shows, from the model’s bins, that the delta is no more than the sleep its deadlines ask for plus the wake path: the twake, the release at R + 5, and any demotion and restore during the sleep. Every other S1 kernel stays in the sum, and the sum is held to the 0.2% bar. The full S1 delta, wait included, is still reported.
- Area is reported in one unit (S2).
- Phase 1a, as PCA’s: every kernel and control runs again with WI’s RAU model in place once it runs, because AR 561’s ordering and SA-20 (d) meet at ccv\_rau\_syu\_alloc.

These are reported, not pass or fail: report-to-answer latency; the release tail, from the completing arrive’s retire to the last fet\_rel; syu\_d\_hold by cause; and pending peaks. TI flips makeSyu’s default at M0 (CCV\_SYU\_IMPL). Kinds 6 and 7 follow as an M0 addendum, with their own kernels, bins and controls, when TI-802 part B lands.

- TI: bar\_kind 6 and 7 with init\_count, the ops.json rows (SA-10), and the home sim/syu with CCV\_SYU\_IMPL.
- CP: the split-phase kernel (re:SA-1).
- IN: the gate paths (IN-81).
- OA/OI: kinds 4 to 7 sent by the OOE model.
- FA: timed\_only and the timed-lane rewind (FA-13, FA-14).

### S14. Phase 2: partition and timing (SA, re:SI-8)

The RTL is a transcription of SI’s model, `sim/syu/syu_core.cpp`, cut into modules along its stages. Four rules shape the cut: outputs come from flops, with a `(* keep *)` copy each (only the array wrapper has combinational outputs); no logic sits in `ccv_syu` between its children; every find-first is computed where its result is used (distributed), never sent combinationally; and every clock enable comes from the module’s own flops (CG-5). The last rule sets the timing: an event a module learns from another module’s flops this cycle cannot gate its flops this cycle. So each event reaches its receiver as a **lead** a cycle ahead, which the receiver flops and gates on, followed by the payload from the source’s flops. This is the channels’ valid-leads-payload rule, applied inside the block.

| Module | Holds | Flops (about) |
| --- | --- | --- |
| `ccv_syu` | Instances and wires only. Clock (`ccv_common_clk`) and the flopped reset as the RCU convention places them. | 0 |
| `syu_front` (R, D) | The bar queue (4) and the op queue (4), the ordered take (report first at a tie), the CTA slot table (8 x 44), D’s decisions (entry, cru reservation, the check hold with its look-ahead, the counted hold), the array read, the bar and alloc credit returns, the kill boundary flops, and the op pipe O1 and O2 (S14 (P1)). | 1,400 |
| `syu_arr` | The two `ccv_common_rf_1r1w` W=256 D=32 macros (A0, A1) and their array clock gate. Withdrawn by S17 (1): the macros sit in syu\_bar, whose M flops drive we. | macros |
| `syu_bar` (X, M, bar side of C) | X and M stage flops, the M/W forward and W (256), row-valid (512), covered (512), live (1,024, which feeds covered), the barrier entries (64 x 21), the check set (128), the count split, the completion tests, the check-set drain, the C1 and C2 completion flops, and its own copy of the slot fields it reads. | 5,000 |
| `syu_ctx #(.C)` x 32 | One context: per-lane wait (224), pending (32), 12 flags (S2’s 11 without live, plus killed), 3 candidate flops, leads and output copies. S15. | 32 x 310 |
| `syu_ans` (A) | The four send slots and their keep copies, credit counters, the cru FIFO and reservation, kill\_ack, and the CRU-message view of each context (it repeats M’s cru push decision from the context flags it reads). | 900 |

**Event timing.** Each row is one event that changes a context, with the cycle it takes effect, against the model’s stage.

| Event | Lead (flopped by syu\_ctx) | Payload at the effect | Effect, vs the model |
| --- | --- | --- | --- |
| M record | bar’s X flops: valid, context = C, a kind that changes a context (waits, arm) | bar’s M flops | at M, as the model |
| Op from RAU | front’s O1 flop: valid, warp = C | front’s O2 flop | at M, two cycles after D’s take (P1) |
| Completion move | bar’s C1 flop: valid, slot = mine, a barrier or phase lane waits | bar’s C2 flop | at C2, a cycle after the model’s C (P2) |
| A’s send clear | the win, computed in the slice from every slice’s candidate flops and ans’s credit flops | the win (if the slice is enabled that cycle), else ans’s send flops a cycle later, deferred | as the model (see S15) |
| twake, mwake | the slice’s own wake bit, set from the sideband port (S10’s masks are now these 64 bits, one pair a slice) | find-first over the 32 bits of the other slices | as the model |
| Kill | the kill port and the slice’s mask bit | front’s kill boundary flop | as the model, if its kill acts in the cycle after the port (SI confirms) |

**Model changes (P1 to P3).** SI makes these in the model first, with tests and controls. It reruns M0 (S13) and reports the cycle deltas, the timed-wait kernels apart (S13 (3)), before the RTL bench locks to the model. If the S1 sum without the timed waits moves past 0.2%, SI raises a row for SA.

1. **P1, ops at M.** D’s op take goes into O1, then O2, and applies at the M cycle a report taken with it would reach, after that report’s record (report first at a tie). This keeps SA-19’s one ordered stream through to the state, which the model’s apply-at-D does not: there an op overtakes the reports ahead of it in X and M. bar and front apply op 1’s live and slot fields at the same M. front’s killed test at D also sees an op 1 in O1 or O2. Assert that no report of a warp reaches D within 2 cycles after an op 1 for it, so front’s slot table needs no forward. The RAU contracts (SA-18) are measured at the ports and do not change.
2. **P2, completions move at C2.** A completion (M’s or the drain’s) moves its waiters 2 cycles after it is applied (the model takes 1). A barrier lane records the entry’s parity as M records it, in the expect bit that a barrier lane does not use today. A completion releases it only when `first` and the completion’s parity is the recorded one flipped (the completion carries the parity after the flip, as `complete()` does). The same-cycle exclusion in `moveWaiters` goes: a lane that waits in the next phase now differs by parity. A test: the parity match with no exclusion passes every barrier test. Control `syu-bar-no-parity`: matching on id alone fails a test in which a lane re-waits within 2 cycles of a completion.
3. **P3, the drain yields to M.** A check-set drain at cycle t applies only if M completes nothing at t. The C1 flop takes M’s completion first, and the check bit clears only when the drain applies. The model drains when C is empty, so it can apply a drain and an M completion in one cycle. Both feed one C1 flop now. The check hold (S5a (j)) bounds stand; SI reports the drain bin’s new peak.
4. **P4, kill from the mask’s flop (SI-9 (3)).** The slice reads the kill mask from front’s boundary flop, never raw from the port, so a kill acts a cycle later than in the model so far, in both the model and the RTL. The kill lead folds into ev. kill\_ack’s worst case is then the pipeline depth, 6, plus two: still within `CCV_SYU_KILL_ACK_BOUND` = 8. SI reports the peak.
5. **P5, a context wins A only in a quiet cycle (SI-13).** A slice may win A only in a cycle in which nothing else changes it: no lead, no wake bit, no deferred clear. The exclusion is applied just after the candidate flops, as candidate AND NOT ctx\_en, in both the slice’s find-first and ans’s want, which compute the same function. ctx\_en is the slice’s own flops, so this satisfies CG-5. A cycle-ahead version would need the next cycle’s ev in flops that ctx\_en does not clock (SI-14 (4)). Mutant NOP5 and assertion p5\_quiet check it. So the slice is never clocked in its win cycle. Every clear lands a cycle later as the deferred clear, and S15’s in-cycle clear path goes. The winner’s pend still holds the lanes it sent, so ans reads the payload from it a cycle after the win (S16). SI measures the cycle cost in the model; a candidate that coincides with an event waits a cycle. Amended by SI-37 (2): tw and mw are in the slice’s gated group, led by ev from the wake’s stage 1 (P14). So a slice is clocked in its wake’s hit cycle and can’t win A then. The model’s P5 clocked set takes the wake’s stage 1 to match. Without it the top bench was 2 cycles off on fet\_rel; S1 is unchanged (79/79 kernels, +0.000%).
6. **P6, D takes a message the cycle it lands, at a flopped end (SI-15).** Once SYU’s RTL top replaces the DPI stub, its two receiving ends leave `params/links.json`’s DPI no\_flop entry. Each is then flopped: the wrapper’s boundary flop is R, and the derives add bnd\_rx = 1 to the crossing in both hosts. front keeps no R register of its own, which would be a second flop in series (the no-hidden-stage rule). D takes a message from the port in its landing cycle when nothing is ahead of it. The model’s take test becomes arrived + 1 − bnd\_rx ≤ now, with bnd\_rx read from the channel’s derive at syu, never a constant. Under the DPI host bnd\_rx is 0 and nothing changes. At the wire, the flopped end with P6 has today’s timing. The lock-step bench puts the wrapper’s boundary flop in front of syu\_front, as the top will.
7. **P7, D’s check hold reads the check set as the cycle starts (SI-15).** D’s hold reads the check bits as they stood at the start of the cycle, plus the look-ahead: an exit, or an init with n = 0, of the same slot in X (front’s fx) or in M (bar’s M flops). That M term stands for the model’s same-cycle set. The drain’s clear at t is seen at t + 1, so a hold can last one cycle longer than the model’s does today. SI makes the model match (snapshot check\_ before stageM and stageC, and test the snapshot, old M and new M), adds a test where a drain clears a slot’s last bit with a report waiting, and a control that reads the cleared bit the same cycle and must fail. SI reports the d\_hold\_check delta.
8. **P8, the drain tests a cycle ahead and applies the next (SI-18 (4)).** The check-set drain is two steps.
   1. A head flop in syu\_bar\_cnt takes the find-first (slot, id) over the check bits as they stand.
   2. The next cycle, row’s completion test of that head is flopped. The cycle after that, the drain applies: two cycles after the check bit is set, not in the same cycle.

   P3 holds at the apply: the drain yields to M’s completion, and the head and test wait. The apply requires the head’s check bit to be still set (an op 0 or op 1 may have cleared it). The stale test is safe because nothing writes the head slot’s row-valid, covered or live between the test and the apply: D’s check hold keeps that slot’s reports out, and an op that would write them clears the bit. SI asserts that invariant. SI adds the step to the model, with a test and a control that applies a stale test after an op 0 and must fail, and measures it in M0 with P7: the d\_hold\_check peak and the S1 sum. If S1 without the wait kernels moves past 0.2%, SI comes back.
9. **P9 (SI-21): the default rule’s new-lane count lands a cycle after M, and a counted init takes two cycles in M.** Under S5a (h), a default-rule arrive adds pop(lanes & \~seg\_old) to its entry’s counter. pipe counts it at M from its own flops, into a pending-count flop with the entry it belongs to, and cnt adds that flop into the counter the next cycle. An init with n ≠ 0 spends two cycles in M, and X holds behind it for one, as behind a two-phase arrive. In the first cycle, cnt tests counter + pending count (if the pending count is this entry’s) ≥ n from flops. In the second, it applies n and any completion. A default completion drops its own pending count. Every init with n ≠ 0 pays the cycle, whether or not a count is pending. That keeps the rule exact and the hold off cnt’s X path at 24.8. The bin is `init_m2`, with a control that applies in one cycle and must miss a same-cycle count. Measured in M0 with P7 and P8. If the cost is more than noise, SA refines it so that only an init whose entry has a count in M or pending holds.
10. **P10 (SI-22): an R stage between D and X.** The array read data launches at 15.7 NGD (the 32-word, 256-bit read mux, RF\_READ\_GUARD and the scan mux), so X cannot use it in the cycle it arrives. D reads at t. R flops rdata at t+1, with W forwarded in, and X runs at t+2 from that flop. R also flops X’s forward compares (M’s and W’s row against X’s warp) and X’s row selects (rv\[w\], live\[w\]), with that cycle’s M forwarded. D’s take holds while R holds, and R holds while X holds. raddr is S17 (1)’s 2:1 select: front’s queue-head warp while front’s queue-non-empty flop is set, otherwise the port payload’s warp\_id, plus R’s warp while R holds. In P6’s landing take, the warp exists only at the port, as the wrapper’s boundary flop. re also takes the bar valid’s lead. Both are pins wired through ccv\_syu and syu\_bar, budgeted at 3.0 (re:SI-28 (1)). This corrects the earlier text, which had raddr from front’s flops only and never from the port. X also holds a cycle when M’s count-rule phase writes X’s warp’s row, and then reads that write from W. Ownership: R’s payload register is front’s (`fr`; fx stays front’s X register and syu\_ctx’s X lead). R’s data flops (rdata, the compares and the row selects) are pipe’s, beside the array, whose re is pipe’s own flop. P7’s look-ahead and the kill’s ‘holds a masked context’ cover fr as well as fx. Cost under CCV\_SYU\_RSTAGE=1 with the X hold: S1 74/74, +0.004% (lnorm1 +0.05%, transp4 +0.08%, wait +0.08%). cm32 and cm128 are rerun in M0, and the kill\_ack peak must stay within 8.
11. **P11 (SI-23): an op never shares a take with an older report.** R lies on the report path only. So an op that D took in the same take as a report, but behind it, would reach M a cycle before that report, which breaks P1. For example, an op 0 could free the slot before the slot’s last arrive reaches M. So D takes no op behind a report in the same take, and no op while R or X holds. The op waits for the next take. The queues keep their age order, so the op is then the oldest entry and is taken, whatever reports land behind it. It cannot starve: the bench asserts that an op waits at most 4 takes, and SYUSTATS reports the longest wait. The cost is a cycle for an op that lands with a report, and it is measured in M0 with P7 to P10. The checks are the test op-behind-report, the control syu-p10-op-with-report, and the never-happens check that M holds a report of a context an op 0 has freed. An op-side R stage (O0, about 60 flops) is not needed unless M0 shows a cost.
12. **P12 (SI-24): M’s new check bits join the drain a cycle later.** The bits an exit or an n = 0 init sets at M enter the check set at M, as before. D’s check hold (P7) sees them from then on. They become drain candidates a cycle later, as ordinary check bits, and no longer win the drain head in the cycle M sets them. This removes M’s head win (`winm`) and its candidate search (xs, xlo, pfb, mce, bels) from cnt. The drain head’s loop then measures about 17 NGD before fanout, against 21.5, which gives the margin of 24.0 that S18 requires. The cost is a cycle for M’s bit when nothing in the check set is below it, so a D check hold can last a cycle longer. It is measured in M0 with P7 to P11 as the d\_hold\_check delta. P8’s stale-test invariant and its control stand. The RTL-only alternative (separate pick flops, about 40 more) is dropped, because its margin would not survive edits.
13. **P13 (SI-26): all of a report’s phases apply in one fixed hold.** Under S4’s one phase a cycle, a 32-lane arrive at n = 1 held D for 31 cycles. Up to CCV\_CREDIT\_DEPTH − 1 reports waited behind it with their credits unreturned, so syu\_barcount1 broke ccv\_ooe\_syu\_bar’s response bound (CCV\_P\_TIMEOUT\_N = 32; 121 violations). The bound stands, and SYU meets it.
    - X computes rem = p − need, as now.
    - A report with rem < n, so k ≤ 1, is unchanged: one cycle in M. This covers every report at n ≥ 32.
    - A report with rem ≥ n, so k ≥ 2, is possible only at n < 32 with rem ≤ 31. It takes a fixed h cycles in M, whatever k is. Within them, M computes q = rem div n and r = rem mod n in closed form, a 5-bit by 5-bit divide. SI chooses how: restoring steps spread over the h cycles, compares against n’s multiples, or a table.
    - Then k = 1 + q, and the parity flips k mod 2. C releases the bar.wait waiters once, and matches the wait.phase waiters against the final parity. counter = r. pipe writes the row with the lanes whose prefix rank is above p − r.
    - The architecture is unchanged: S4’s boundaries, final parity and row, which are also ccv-sim’s. Only the hold changes, from k − 1 cycles to at most h − 1.
    - h is the least that meets 24.0 NGD, the margin re:SI-22 set for cnt. SA expected 2 or 3, with 4 as the cap. Measured: h = 3. The 5-bit divide takes 17.7 NGD over M1 and M2, with M3 the final-phase apply, in about 12 flops in cnt. S1 is unchanged, 0.000%, since no S1 report completes two or more phases. syu\_barcount1 runs clean in 1354 cycles, where P13 off gives 121 violations (re:SI-26, measured). In the RTL (SI 8a32d975b), the divide is at most 23.0 NGD and M3’s apply at most 23.6. cnt’s worst path is 24.4, in the drain head’s find-first loop, not in P13’s paths. SA accepts 24.4 as cnt’s figure, against the 24.0 margin of re:SI-22, and the NGD ratchet holds it there. syu\_bar is at 24.2.
    - **The bound.** SI states the worst time from send to credit on ccv\_ooe\_syu\_bar. It covers every hold cause (P13’s hold, P7’s check hold, P10’s X hold, P11’s op deferral and the C-stage check) with CCV\_CREDIT\_DEPTH − 1 entries ahead. Amended by re:SI-30: that worst case does not fit CCV\_P\_TIMEOUT\_N. The counted path, M’s holds alone, fits: W ≤ 20, about 22 to 24 cycles from send to credit. The check hold (S5a (j)) reaches about 128 with 64 check bits and three same-slot exits ahead; credit-check measures 108. The cru hold is bounded by the CRU, not by SYU. So ccv\_ooe\_syu\_bar joins the held (backpressured) class with CCV\_P\_TIMEOUT\_BP, on SA’s statement of the hold (SA-32, for TI). Inside SYU, the model CHECKs two bounds: the counted path (credit-counted, W ≤ 20), and the check-hold path without a cru-tested report ahead, a constant SI derives. BPAGE reports the measured age. The drain is not reordered to shorten the check hold: the held class covers it, and S1 shows no cost.
    - The model’s d\_hold bins keep their causes, with counted phases now capped at h − 1.
    - **Checks.** syu\_barcount1 passes clean under the model. The control SYU\_KPHASE\_SERIAL, one phase a cycle, must fail response\_within\_n on it. cnt’s bench compares q, r and the parity against the stepped reference for every n from 1 to 31 and every rem from 0 to 31: 992 cases, all of them.
    - **Measure first.** SI reports h, the closed form’s NGD in cnt, its flops, and S1 with P13, then implements. S1 is expected at or below +0.0224% without wait. The M0 swap waits on P13.
14. **P14 (SI-28 (2)): a twake’s or mwake’s release goes a cycle later.** A twake or mwake at the port in cycle P gave its release’s valid at P+4, but the outbound wake can rise no sooner than P+1, so its lead was 3 cycles where CCV\_WAKE\_LAT is 4. A gated FET or CRU would miss that release. S19’s detector therefore takes the sideband in two stages, and the slice’s wake bit sets a cycle later. The model’s in.twake and in.mwake move one cycle later to match (S15), so every such release goes at P+5. Neither a wake lead on the sideband (an interface change across CRU, DCU and TI for one cycle) nor a waiver (a functional fault in a gated receiver) was taken. SI measures S1 with P14 and reports it with and without wait. The timed-wait exception covers the wait kernel. The other 78 kernels stay within S1’s bar. top-mwake-5 to top-mwake-11 must pass the lead check, and the mutant with one stage (TOP\_WAKE1STAGE) must fail it. Measured: 134 top traces with 0 lead failures, and TOP\_WAKE1STAGE gives 42. S1 is unchanged, at 172116 cycles, because no S1 kernel makes a timed or monitor wake. P14’s cost is therefore one cycle per such release by construction, with no S1 weight.
15. **P15 (TI-958, SI-33): SYU’s inputs that do not go straight into a flop.** TI’s swap gate found 13 such inputs (AR rev 285 (5)). SI-33’s evidence corrected SA’s first ruling at rev 162, which had the kill act a cycle later and had the credits and twake and mwake wakes go through flops. Those changes would have cost a cycle on kill\_ack, the credit loop and the release, and broken the kill bound of 8. The rulings, as amended:
    - **Stall.** The four sending ends’ stall leaves syu\_ans’s go, which becomes want & ok. SYU’s receivers (OOE, FET, RAU and CRU) never stall it, as RCU’s convention has it. syu\_ans\_no\_stall still asserts it. SA signs this.
    - **csr\_valid** leaves both wakes, so NWAKE = 5. The header runs on core\_clk with OWN clear, and no gated flop reads a request.
    - **Credits.** The four sending ends (syu\_cru\_wait, syu\_fet\_rel, syu\_ooe\_rel and syu\_rau\_ready) become second-kind ends on their credit port, with a no\_flop\_port\_budget arrival of 6. This follows rcu\_pca\_mig@rcu (AR 442/487) and pca\_rcu\_mig@pca (WA 188). The credit enters ans’s ccv\_common\_cr\_cnt at 15.3 NGD over 33 loads, for 21.3 in all. Amended by AR 594/595, which SA accepts: a second-kind end holds only at 12 NGD or less on the in-side, and SA’s two objections to a credit flop were wrong. At a no-flop end that flop is the boundary, not a hidden stage. In PCA’s form (AR 569) the credit is captured in a flop at 0 and ORed into go, which adds no cycle. SI takes PCA’s form, which needs no links.json entry, or brings each credit’s in-side cone to 12 or less as a second-kind end. Only if SI shows neither fits does AR take a 19 NGD budget to Daniel.
    - **kill\_warp\_mask** is a budgeted input, at arrival 9 by the grant below, from its sender’s flop. It is used only by the landing-cycle look-ahead (15.0 in cnt, 13.3 in front, 10.5 in pipe). P4’s timing, kill\_ack and CCV\_SYU\_KILL\_ACK\_BOUND = 8 are unchanged. Daniel ruled in SA’s session (2026-12-21) that budgets within a block are the block architect’s to grant. SA grants kill\_warp\_mask’s in-side budget: up to 15.0 NGD to its first flop (cnt 15.0, front 13.3, pipe 10.5), with arrival 9, for 24.0 in all, SYU’s margin. That leaves 9 outside SYU, below the 12 default. The remainder is RAU’s kill output, from a keep flop, plus the broadcast wire. AR 596 (2) confirms it on three conditions (SA-34 agreed): (a) RAU drives SYU’s copy from its own (\* keep \*) flop, required 0, with only SYU’s pins on that net (WA confirms in the RAU spec); (b) Q-42 holds SYU within 9 NGD of that flop, with no repeater, checked again at top-level block construction; (c) if (b) cannot be met, the fallback is (b) above, the kill a cycle later with CCV\_SYU\_KILL\_ACK\_BOUND 8 to 9. Daniel’s rule is the DA tab’s row at rev 159. Conditions met at the top (TI-964): RAU has a dedicated output, kill\_warp\_mask\_syu, wired to SYU’s kill\_warp\_mask alone, and check-top-wiring holds it, with --mutate-dedicated as its control (6e51ee6dd). Q-42 carries (b) (cd072c5d8). SYU’s port keeps its name, so SYU’s RTL is unchanged. RAU’s keep flop on that net is WI’s. SI writes the budget in rtl/syu/ccv\_syu.ngd.json, and IN’s check-ngd list holds the port to it. P4’s timing, kill\_ack and the bound of 8 are unchanged.
    - **cru\_twake\_valid and dcu\_mwake\_valid** become wake taps, as kill\_valid is (AR rev 336). Each feeds ccv\_common\_clk’s wake and the four outbound wake keep flops, so the outbound wake still rises at P+1 for a release at P+5 (P14). Each is held to PORT 12, with 4.2 measured. kill\_valid’s load into those flops is a tap as well. Granted in AR 594 (4). IN adds the WAKE\_TAPS entries with the outbound-wake endpoint.
    - **Sibling-facing outputs** take re:SI-25’s rule at ccv\_syu’s level: required 3.0, or lower where the parent’s net fans out, from a keep flop.
    - SYU’s 2% holds. As built (SI, b84491580): 429 flops charged against 431.4 allowed, down from 446, because kq moves into ans as one keep copy (kq\_o to every slice, −31) and P15 adds about 10 credit flops. The new credit captures carry credit waivers (RI-14); ans’s four lead valids and their copies carry lead waivers (RI-15). The margin is 2.4 flops, so any new ungated flop in SYU is gated or waived, never charged. Depth as built: ans 24.4 flop-flop (21.3 without the fanout term of kq\_o’s 344-load net), 21.2 in-flop, outputs 0.0 (raw keep flops); ctx c31 21.2 worst; front 22.8. SA accepts ans at 24.4, and the ratchet holds it. The credits are in PCA’s form, crq\_q at 0 NGD and ok = oka\_q | crq\_q, which keeps REG\_LATE ok exact, so the model and M0 are unchanged. Controls: ANS\_NOCRQ, ANS\_NOCXB and FRONT\_NOCFCR; syu\_ans\_no\_stall asserts that no valid leaves while its stall is high.

**Confirmed with P1 to P3 (SI-9 (1)):** (a) An op that D takes ends that cycle’s take, so it applies at M ahead of the report behind it, which is younger. (b) A queued 0 popped for CRU leaves timer\_live. Only a twake, or op 1’s reset, clears it. A 0 queued ahead of a count (cruSend) went out while the count’s deadline was live, so clearing on that pop was wrong. A spare 0 later costs one CRU intake slot and does nothing (AR 560). (c) A timed wait whose lanes are all guard-false passes at once, but still sends CRU its count, which D reserved, and sets timer\_live. A 0 there could clear a live deadline of the warp’s other lanes. Its twake may set wake\_pending: a legal early return (SA-27). M0 after P1 to P3: S1 without wait +0.019%, as before; cm32 and cm128 0.000%.

The twake and mwake masks move from front into the slices (2 ungated flops a slice). front keeps no wake state.

### S15. syu\_ctx, the first module

One instance per context C (parameter `C`), about 310 flops. It holds everything the model keeps in `ctx_[C]` and `lw_[C]`, except `live`, which is in syu\_bar. Benched alone against the model, it settles S11’s release depth.

**Inputs** (all from flops, parent wires only):

- bar’s X flops (lead): valid, context, kind.
- bar’s M flops (record): valid, context, kind, issue, the lanes to record, met lanes, id, expect, the entry parity (P2), held, aux non-zero.
- bar’s C1 flop (lead): valid, slot. bar’s C2 flop (move): valid, slot, id, parity, first, final. bar drives 8 keep copies, each to 4 slices.
- front’s O1 flop (lead): valid, warp. front’s O2 flop (op): kind, warp, slot, warp\_mask bit, last lanes.
- front’s kill boundary flop and the kill mask.
- ans’s credit-ok flops (one per channel) and send flops (valid, warp, channel, fet lane mask, cru zero).
- Every slice’s candidate flops (3 x 32), cancel\_pending (32), wake bits (2 x 32) and won-deferred flops (2 x 32), for the distributed find-first.
- The twake and mwake sideband bits for C, from SYU’s ports. The slice’s wake bits are their boundary flops.

**Outputs** (flops, keep copies): the candidate flops cand\_fet, cand\_ooe, cand\_rdy; pending (32, for ans’s fet\_rel payload); valid, slot, resident, held, armed, wake\_pending, timer\_live, cancel\_pending, killed; any timed-0 lane waiting (for ans’s cancel decision); the wake bits; the won-deferred flops.

**Next state**, one `always_comb` that applies the cycle’s events to a copy of the flops in the model’s order: kill, then A’s clear, M’s record, C2’s move, twake, mwake, then the op (at M, P1). Each step is the model’s function, transcribed with the same names:

- **kill**: when kill and mask\[C\] and valid, clear lane waits, pending, ready\_pending, armed, wake\_pending and held, and set killed.
- **A’s clear**: wins are computed in the slice from the cycle’s flops: `cand & ~|cand[C-1:0] & credit_ok & ~kill_hit`, with the same terms ans uses to choose. The fet\_rel clear clears pending; ooe\_rel clears pending and held; rau\_ready clears pending and ready\_pending; the cru cancel clears cancel\_pending and timer\_live. A cru 0 popped from ans’s FIFO leaves timer\_live (SI-9 (1b)); only a twake or op 1 clears it.
- **M’s record**: `mWait`, `mTimed` (decided from the slice’s own flags after A’s clear: met at once, or record timed with the cru push that clears cancel\_pending and sets timer\_live), and the arm (`mArrive` kind 6).
- **C2’s move**: `moveWaiters` with P2’s parity match. Barrier lanes match when `first`; phase lanes match when `final` and expect equals parity. Moved lanes go to pending, with the ready check.
- **twake and mwake**: `wakes()` for C, when the slice’s bit wins its find-first.
- **The op**: `applyOp` ops 0 to 3, killed included.

The candidate flops are written from the next state: fet = valid and resident and !held and pending non-zero; ooe = valid and resident and held and pending non-zero and !(barrier or phase lane waiting); rdy = valid and !resident and (ready\_pending or (pending non-zero and !(barrier or phase lane waiting))).

**Clock gating.** All state, candidate flops and output copies form one group, about 300 flops. Its enable is `ctx_en = ev_q | won_def_rel_q | won_def_cx_q | tw_q | mw_q`, every term a flop of the slice (CG-5). ev\_q is written every cycle, from the leads: an M record, an op, C1’s completion for my slot while a barrier or phase lane waits, or a kill for me. The A clear has one twist. A win at t changes the slice at t when the slice is enabled anyway. When it is not, the slice sets a won-deferred flop and applies the clear at t+1 from ans’s send flops (the sent lane mask, the channel). The won-deferred flop also masks the slice’s stale candidates that cycle (rel channels, and cancel apart), so the find-first sees what the model sees.

So a slice waiting for credit, or losing the find-first, is not clocked. The ungated flops are ev, the two won-deferred, tw and mw: 5, within the module’s allowance. tw and mw stay in the enable while a wake waits for its find-first; wakes are rare, and SI measures DCGE in the three scenarios. The deferred clear is cycle-exact against the model: the slice’s state is unchanged between t and t+1 by construction, the clear lands before t+1’s events, and the find-first masks the deferred slice’s stale candidates. A bench control drops that mask.

**Under P5 (SI-13), which replaces the twist above.** No win lands in an enabled cycle, so every clear is the deferred clear, and it comes from the slice’s own flops: the lane mask it sent is its pend, unchanged since the win. ans keeps no send flops for it. The slice’s new outputs are its two won-deferred flops (wdr for the rel channels, wdx for the cancel), which give ans its payload select (S16). P5’s exclusion is applied just after the candidate flops (S14 P5). The mask on stale candidates and its bench control stay. Its input from ans is go per channel; port budgets as S15’s depth ruling. Forward progress: P5 can starve a candidate only while its slice has an event every cycle. Each such source is bounded (a slot’s completions by its warps, ops by front’s one-a-cycle take), so a bench assertion bounds a candidate’s P5 wait at 64 cycles, and the model counts the longest wait in SYUSTATS.

**NGD** (estimates; SI measures):

- **Measured (SI-9).** 38.0 flop to flop at C = 0, 40.6 at C = 31, 32.1 without the fanout term. S15’s first estimate, 18, missed the fanout and the serial chain. The cone stays one cycle, and its structure changes as R1 to R4 say.
- **R1, decode at the source.** bar’s M flops carry a one-hot context (32) and the kind classes the slice uses. front’s O2 carries a one-hot warp and the decoded op. Op 0 frees a slot. Its one-hot (O1 and O2) is that slot’s contexts in front’s slot table, as they will be at the op’s M: its warp\_mask, plus any context that an op 1 to the same slot, in O2, makes valid (re:SI-9 2nd). The model frees the contexts that are valid with slot = the freed slot. The bench asserts that the two sets agree at every op 0. bar’s C2 carries a one-hot of the completing slot’s contexts, with id, parity, first and final. Each bus has a keep copy for every 4 slices, so no source flop fans out past 4. The slice compares no context, warp or slot number.
- **R2, no serial chain.** Each event’s effect is a lane vector and flag bits, computed beside the others from the flops and the inputs. The model’s order is one priority mux per lane and per flag, at the end.
- **R3, the candidate flops from summaries beside the merge**, not from the merged next state. Pending non-zero = (non-zero now, and not cleared whole by the kill, a win, op 2 or op 3) or any lane an event sets. Barrier-or-phase waiting = the OR over lanes of (waiting now, and not cleared by this cycle’s move, kill or op 3), or any lane M records so. The win masks them last.
- **R4, M’s timed decision from the flops.** No event before M in the order touches wake\_pending or armed, so met-at-once reads them straight from the flops. Only cancel\_pending and timer\_live take A’s clear, off the lane path.
- **Budgets.** Every input comes straight from a source flop. So `syu_ctx.ngd.json` may give an input an input-side budget of up to 22, with 3 for the source’s keep-copy tree. Flop to flop stays within 25. SI writes the budgets.
- **Not SI’s option (c).** Its capture flops would be ungated, past the allowance. **Fallback:** if a path is still over 25 after R1 to R4, SI reports it, with the model’s cycle cost of (a), candidates from the state flops a cycle later (each send a cycle later), and SA rules.
- **Units.** C = 0 and C = 31 suffice. The slices differ only in the find-first’s prefix width, so depth is worst at C = 31 and area is the same in every slice. DCGE depends on the stimulus, not on C, so the units’ scenarios must reach C = 31 (the high-contexts test).

**Assertions:**

- At most one win per channel across slices.
- No win while killed.
- No lane in two waits.
- pending is never set on a lane with a wait.
- A recorded barrier lane’s parity equals the entry’s at record.
- An op 3 or op 2 never acts on a killed context (it is a no-op).

**Bench** (`syu-impl.md` section 6): lock-step against the model’s `ctx_[C]` and `lw_[C]` every cycle, all 32 slices, inputs driven from the model’s own stage state through an adapter. The tests are every M0 kernel and SI’s directed tests. Controls: drop the parity match (P2), drop the deferred-clear mask, invert the find-first order, and let killed fail to block op 2. Each must fail the lock-step.

**Build order (re:SI-11).** syu\_ctx is gated (SI 0296d7736). Next is syu\_ans (S16): its side of the slice interface is fixed by syu\_ctx’s ports, and the model’s slice trace already records A’s sends. Then syu\_front, then syu\_bar. For syu\_bar, the largest (X, M, the completion and check-set side of C), SI proposes a split into sub-modules and SA rules: S11’s count split may need a second X stage, and its M is the deepest stage.

### S16. syu\_ans, stage A (SI’s next module)

One instance. It holds what the model’s `stageA` and `killCheck` decide and what `cru_q_` holds: four credited sending ends, the cru FIFO and its reservation, and kill\_ack. It holds no per-context state: the slices hold that, and ans repeats their choices from the same flops.

**SI-13’s ruling, which replaces “The choice” and the payload below.** As first written, S16 sent in one cycle, from the find-first through the end’s go and the FIFO pop: 45.9 NGD. Its own payload registers also failed CG-3. Now:

- **ans decides no winner.** Each channel’s want is the OR over the slices of (candidate, not won-deferred, not killed this cycle), ANDed with can. That is “some slice wins” without the find-first: about 8 NGD, then the end’s go. The slices’ find-first picks the winner as before, under the same can.
- **The payload comes a cycle later from the winner.** The winning slice’s won flop (wdr, or wdx for the cancel) is a one-hot. Under P5 every win is a deferred one, so the winner’s pend still holds the lanes it sent. The cycle after go, ans muxes the warp id and fet\_rel’s lane mask from those flops into the end’s own payload register, which its valid flop enables (FLOPPED 0). ans keeps no payload register.
- **Assertion:** one slice’s won flop per channel the cycle after go, and none without go.
- **The cru FIFO keeps pointers.** The kill voids its masked entries and the pop skips them, in the same order out. The pop runs under the valid flop, off go’s path.
- **SI-13 (a) is accepted:** the ends’ credit off the wire at FLOPPED 0; cxok as a pure flop, one credit short except after a cycle in which D reserved; cru\_free as an ans flop; kill\_ack falls as the kill acts, with its epoch.
- **SI-13 (c) is accepted:** no record of sends for kill\_ack while SYU’s four channels have no repeater stage (assertion no\_masked\_send). If any of them gains a stage, the record comes back.
- **Clock gating:** cr\_src’s credit counters follow RI-14’s precedent, a credit waiver citing it. Every other ungated flop fits the module’s allowance; recount it once the payload registers are gone.

**SI-14’s amendments to the ruling above.**

- **The ends are built on ccv\_common\_cr\_cnt, not ccv\_common\_cr\_src,** following miu\_out’s pattern (TI-537). Feeding cr\_src’s want and pay\_d pins from ans’s inputs broke NGD-5. Instead, go = want AND ok AND NOT stall goes into ans’s own valid flop (about 14 NGD from input to flop). That flop spends the counter, and the credit is wired straight in. The payload register is ans’s own, enabled by the valid flop and loaded from wdr/wdx the cycle after go. Flops and cycles are as in the ruling above. cr\_cnt’s register is covered by the common module’s existing credit waiver.
- **The slices read can (ans’s ok copies, which are flops), not go.** go out of ans would be an input driving an output. The slice’s win and ans’s go agree because no receiver stalls a win (assertion no\_stall).
- **A kill’s voided entries reach cfree and cxok a cycle later.** The kill voids its slots as it acts. The count of voided slots is flopped, and cfree and cxok include it for one more cycle. This is conservative: front may hold a reservation a cycle longer, and a cancel waits a cycle after a kill empties the FIFO. It is a model rule (cancelRoom()’s view) and has an effect only after a kill with queued entries.
- **The pop runs under the valid flop.** The slot clears, and its payload is read, the cycle after go. In the model the pop waits out the kill’s cycle (bin syu\_p5\_kill\_pop), so want takes no term from the kill’s mask. go changes cfree only for a cancel.
- **The cru FIFO is 9 slots with an age matrix, not a pointer ring.** A voided slot frees at once. A ring keeps holes until a pop passes them, so it can run short of slots after a kill while the cru end has no credit. This replaces the pointer FIFO above; the order out is the same. Its size stands (re:SA re:SI-35, SI rev 73): QD = 2 × CCV\_CREDIT\_DEPTH, since one reservation may push a cancel’s 0 and a count, plus one slot for the entry leaving, 9 in all. A formal search on syu\_ans, constrained only by ans’s own port contract, finds a run that holds 8, so every smaller bound fails (K = 7 at frame 11, the 2 × credits case). The bench’s peak of 2 reflects what front and the slices happen to drive, not what ans’s contract allows. A smaller FIFO would rest on their behaviour, and no proof covers that. K = 8 holds in BMC to 40 frames; induction and PDR didn’t close in 100 minutes. syu\_top\_cru\_room holds the bound in every bench.
- **Clock gating.** ans’s flops that follow a credit’s arrival join the credit waiver under Daniel’s RI-14 ruling, marked credit and charged to SYU’s 2%: the can copies, the cru ok copy, cfree, cxok and its keep copy (12). Their only enable would be the credit itself, an input (CG-5), as with cr\_cnt’s ok\_q. The rest fit the module’s allowance. The FIFO’s slot writes take syu\_ctx’s AND-OR form, so their enables come from ans’s own flops.

**Ports to the outside** (`schema/interfaces.json`, the generated SYU port list). ccv\_syu\_ooe\_rel, ccv\_syu\_fet\_rel, ccv\_syu\_rau\_ready and ccv\_syu\_cru\_wait each go through `ccv_common_cr_src`, with the FLOPPED and AVAIL forms that `params/links.json` gives each channel. The valid leads the payload by a cycle as the end requires, so a payload register is enabled by the end’s go flop. ccv\_syu\_kill\_ack is a flop. The credit returns come in on the ends’ boundary flops.

**From the slices** (S15’s outputs, all flops): cfet, cooe and crdy (32 each); ccx (cancel-pending); wdr and wdx (won-deferred); pend (32 x 32, for fet\_rel’s lane mask); and wake-pending, armed and t0, for the cru decision below.

**To the slices** (flops; S15’s inputs): can\[2:0\], each channel’s credit-ok, from the end’s ok\_q, and cxok. cxok = the cru FIFO is empty, a credit is free and credits > reserved, as `t.cancel_ok` in the model; its next value comes from the counters’ next state.

**The choice.** For each of rau\_ready, ooe\_rel and fet\_rel, the win is the find-first over the slices’ candidate flops. It is computed with the same terms as each slice’s: candidate, not won-deferred, credit-ok, not killed by this cycle’s kill. The model checks rau\_ready first, then ooe\_rel, then fet\_rel. All three can send in one cycle, because a context is a candidate on at most one of them. The payload is the winner’s warp id, from the win’s one-hot. fet\_rel’s lane mask is the winner’s pend, a one-hot AND-OR over the 32 pend buses. The cancel takes the find-first over ccx when cxok and no queued entry goes. A bench assertion checks every cycle that ans’s win per channel is the one slice that clears.

**The cru FIFO.** Its depth is the cru credit, so it never overflows. M pushes one or two entries for a context’s timed wait. A 0 goes first if the context’s cancel-pending is set and its cancel did not win this cycle. Then the count goes: for nanowait, aux non-zero and wake-pending clear; for mwait, armed set and wake-pending clear (cruSend, mTimed; SI-9 (1c): all-guard-false still sends). That repeats the slice’s M decision from bar’s M flops (one-hot context and kind classes, as R1 gives the slices) and the slice’s flags. A bench assertion checks every push against the slice’s timer-live set. The pop sends the head when credit is free and leaves the slices alone (SI-9 (1b)). The kill removes a masked context’s entries from the FIFO: it compacts, or marks them void and skips them at the pop. SI chooses, with the same order out. Reservation: D reserves a credit for each report that may push (front’s take flop, a cycle later). M’s push releases it. front reads `credits - queued - reserved` as an ans flop and subtracts its own take of the cycle before. The counter lives in ans; its updates come from front’s and bar’s flops.

**kill\_ack** (`killCheck`). It rises the cycle after quiet: no stage holds a masked context, no answer to one is still in its link (`last_land_`: ans keeps a short record of each send’s warp for the link latency), and no masked slice has pending or ready-pending. front and bar each export one flop: they hold a masked context. The mask is front’s boundary flop (P4). The bound is 8 from the mask; S9’s assertion stands.

**Cycle and depth plan.** Every input is a flop, as in syu\_ctx. The cones (SI measures):

- The win: a prefix OR over 31 inputs plus the mask terms, about 6.
- The one-hot to warp encode: about 3.
- The pend AND-OR: about 5.
- About 14 to the payload register.
- The cru push decision: a one-hot select of the context’s flags from M’s one-hot (about 5) plus the decision (about 3).
- The FIFO write, about 12.
- The counters: about 8.

Input budgets as syu\_ctx’s, if any input passes 12.

**Clock gating.** The payload registers follow the ends’ convention. The FIFO entries are written under a push lead taken from bar’s X flops a cycle ahead (S14’s pattern). The counters sit behind one enable, from the leads of their events. Ungated flops stay within the module’s allowance.

**Bench.** Lock-step against the model’s slice trace, which already records each cycle’s sends, extended by the FIFO contents, the reservation and kill\_ack. ans’s inputs are driven from the trace’s slice outputs. Every send, its payload, credit-ok, cxok, the FIFO and kill\_ack are compared each cycle. Controls: an inverted find-first in ans alone (caught by the win-agreement assertion); fet\_rel’s lane mask taken from the wrong slice; a cancel 0 queued behind its count; a kill that leaves a masked entry in the FIFO; kill\_ack without the link wait. Units: one, `syu_ans`. Area: about 900 flops (S14); SI reports it.

### S17. syu\_front, stages R and D (SI’s next module, SI-15)

One instance, about 1,300 flops. It holds what the model keeps in `barq_`, `opq_`, `slot_`, `o1_`, `o2_` and `kq_`, and what `stageD()`, `dIssue()`, `checkHold()` and `stageOp()` decide. Two rulings come first. Each changes S14.

**(1) The arrays move into syu\_bar, and syu\_arr is withdrawn.** A register file’s `re` and `we` come from the instantiating module’s own flops (CG-5; `rtl/macro/ccv_common_rf_1r1w.sv`). The write is M’s, from bar’s M flops, so the macros sit in bar, in whichever of SI’s sub-modules holds M’s write and X’s read.

- **`we`** is bar’s M logic, from its own flops.
- **`re`** is bar’s own `re` flop, written every cycle. It is set when the bar channel’s valid lead was high last cycle (bar takes that port wire too: 2 pins, a wire only), or when front’s queue-non-empty or landing flop was set last cycle. That is a superset of D’s reads; an extra read is harmless, since `rdata` only holds its word.
- **`raddr`** is a 2:1 mux in bar: front’s queue-head warp flop while front’s queue-non-empty flop is set, else the port payload’s `warp_id`.

**(2) The receiving ends are flopped, and D takes at landing (P6, S14).** The wrapper’s boundary flop is R, and front has no R register. The channel’s valid leads its payload by a cycle. front flops each channel’s valid, written every cycle, and that flop (`vb`, `vo`: a message lands this cycle) opens front’s gates in the landing cycle (CG-5).

**front’s gating rule.** Every gate in front opens on front’s own flops: a message at the port (`vb`, `vo`), a queue not empty, fx or O1/O2 valid, the kill flops. Everything D reads from another module (bar’s hold and check flops, ans’s cru room, the slices’ killed flops) is a data select under that gate, never an enable term. A held fx takes its own value back through a mux. The cost is DCGE while a hold lasts, and holds are rare.

**Inputs** (wires only in `ccv_syu`):

- From outside: `ccv_ooe_syu_bar`’s valid and payload, and `ccv_rau_syu_alloc`’s, each from the wrapper’s boundary flop; `kill_valid`, `kill_warp_mask` and `kill_epoch`.
- From bar’s flops (keep copies):
  - `chk_any` (8): each slot has a check bit set, as the cycle starts;
  - M’s report: valid, slot, and whether it is an exit or an n = 0 init (P7’s look-ahead);
  - `xhold`: M is busy with a counted report next cycle, so fx and O1/O2 hold (the model’s `held_`), flopped by bar from its own phase count.
- From ans: `cfree` (flop and copy).
- From the slices: killed (32).

**Outputs** (flops, each with a keep copy; one-hot at the source, R1, a keep copy per 4 slices where the slices read them):

- **fx**, the D/X register (the model’s `x_.r` and its D fields): valid, warp, slot, id, kind, issue, guard, aux, held, and entry = base\[slot\] + id. bar’s X reads it, and bar also reads `rv_at_d` from its own row-valid. The slices’ X lead (S14’s event table, S15’s ‘bar’s X flops’) is fx’s valid, its one-hot context and its kind classes. Only the parent wiring changes; syu\_ctx’s ports stay. bar’s X-to-M gate opens on bar’s own flop: front’s vb, queue-non-empty and fx-valid flops, flopped a cycle (a superset), with M’s valid loaded as data from fx’s valid. front’s take is logic and never leaves front (NGD-5) (SI-16 (1)).
- **For bar’s array read:** queue-non-empty, the landing flop `vb`, and the queue-head warp.
- **O1** (the lead): valid and the op’s contexts one-hot (op 1 its warp\_mask, ops 2 and 3 the warp, op 0 none). **O2** (the op): valid, the op decoded, slot, last\_lanes, the warp one-hot, op 1’s warp\_mask, and op 0’s contexts. Those are read from the slot table at O1 into O2’s flops, ORed with a same-slot op 1 then in O2 (re:SI-9 (2nd); SI-16 (6)). bar reads O2 for its own slot copy and live.
- **Kill:** the boundary flops `kmask` and `kep`, and the valid’s flop.
- `frsv`: D reserved a cru credit last cycle.
- `fhold`: front holds a masked context, in a queue or fx (killCheck’s front part).
- **The two credit returns.**

**Cycles.**

| Cycle | Bar report | Alloc op |
| --- | --- | --- |
| t − 1 | valid at the port; front flops `vb` | valid; front flops `vo` |
| t (lands) | D: take from the port if nothing is ahead, else enqueue. A take loads fx | D: take into O1, or enqueue |
| t + 1 | X: bar reads fx and `rdata` | O1 (the lead to the slices) |
| t + 2 | M: bar’s | O2: applies at M (P1): slot table, bar’s copy, the slices |

**D’s decisions,** in the model’s order, each from flops at the cycle’s start:

- **Eligible.** The oldest message of the two queues and the ports. Order is landing order, with a report first at a same-cycle tie. A report and then an op may both go in one cycle; an op ends the take (P1 (a)). Nothing is taken while fx holds (`xhold`).
- **The cru test.** A nanowait with aux ≠ 0, or an mwait, is taken only if `cfree` − `frsv` ≥ 1. front’s own last-cycle reservation counts before ans sees it, so this equals the model’s credits > queue + reserved. The bench asserts the equality.
- **The check hold (P7).** `chk_any[slot]`, OR fx is an exit or n = 0 init of the same slot, OR bar’s M is one.
- **The drop.** A report whose context is killed is taken and not issued. Killed is the slices’ flop, OR `kmask` in the kill’s own cycle, AND NOT an op 1 for it in O1 or O2. SI may keep a front copy of killed instead (32 flops, set by the kill and cleared at O2’s op 1) if the 32:1 mux is deep.
- **The entry.** base\[slot\] + id: the slot table’s 8:1 mux, then a 6-bit add.
- **The assertions** of `dIssue()`: a dead slot, id ≥ 16, id ≥ count, and a report within 2 cycles after an op 1 for its context.

A blocked report blocks the ops behind it, as in the model.

**Queues and credits.**

- The bar queue and the op queue each have the depth of the model’s `kBarQueue` and `kOpQueue` (the channel’s credit depth, from params).
- A message D does not take in its landing cycle is written to a free entry, enabled by `vb` or `vo`. Its valid bit is data (landed and not taken).
- The kill voids queued reports of masked warps (never ops: S9), so entries free out of order. Use one age relation over both queues’ entries, which gives the queue order and the order between queues (SI’s encoding; an age matrix as in SI-14 (5)).
- Each credit return is `ccv_common_cr_dst` with FLOPPED 1, PULSE 0, `land_rel` = taken in its landing cycle, `land_hold` = enqueued, `rel_n` = queued takes plus voids (REL\_MAX the depth) and RET\_MAX 1. The credit leaves through cr\_dst’s logic into the wrapper’s credit flop (NGD-5’s named exception, AR 434 (1)), as the model’s `creditAtRelease`.

**The slot table,** 8 × 44: valid, base 6, count 5, warp\_mask 32.

- **Writes** come from O2 at M: op 1 sets the slot, op 0 clears it. Each slot is one gate enabled by O2’s valid, its op and its slot, all front’s flops.
- **D reads** by the report’s slot: base for the entry, count and valid for the assertions.
- **O**1 reads op 0’s warp\_mask for its contexts, into O2.
- **bar** writes its own copy from the same O2 at the same M (S14), so no field crosses at D.

**The op pipe.** O1 and O2 move as X and M do: they hold under `xhold`, as a data select. O1 is decoded at the source for the slices’ leads (R1). O2 applies at M after the cycle’s report record (P1).

**Kill.**

- `kv`, the valid’s flop, is written every cycle. The boundary flops `kmask` and `kep` are enabled by `kv`. The kill acts the cycle after the mask lands, from these flops (P4).
- In that cycle it voids front’s queued reports and fx for masked warps, and their credits return through `rel_n`.
- `fhold` is a flop: some queued or fx report of a masked warp remains.
- The kill touches neither the op queue nor O1/O2.

**Depth plan** (SI measures; 25 flop to flop, port budgets at 12 unless a `syu_front.ngd.json` budget is set):

| Path | NGD (about) |
| --- | --- |
| Port payload, the port/queue 2:1, the slot mux, base + id, into fx’s entry | 14 |
| Eligibility, the four D tests and the age order, into take | 12 |
| Take into the queue’s valid bits, the age matrix, fx’s valid, `rel_n` and `land_rel` | 18 |
| The credit out, to the wrapper’s credit flop under the port’s budget | 16 |

If take’s fanout breaks 25, the queue’s write and age updates may read a take computed per queue, rather than one merged signal.

**Clock gating.** front’s groups:

- each queue entry, enabled by `vb` or `vo` and its free slot;
- fx, enabled by `vb`, queue not empty, or fx valid;
- O1 and O2, enabled by `vo`, op queue not empty, or O1/O2 valid;
- each slot-table row;
- the kill boundary, enabled by `kv`.

The ungated flops are `vb`, `vo`, `kv`, the reset, and the copies NGD-7 needs: within the module’s allowance, or SI raises it. No credit waiver is needed: cr\_dst at PULSE 0 keeps `owed_q` under its own rule.

**Bench.** Lock-step against the model’s trace at front’s boundaries, as syu\_ans’s: the two channels with the wrapper’s boundary flop in front, kill, bar’s and ans’s flops, and the slices’ killed. Mutants, each to be caught:

- an op overtakes an older report;
- the check hold without the look-ahead;
- the cru test without `frsv`;
- the kill keeps a queued report;
- D takes at landing + 1 (P6 off);
- the drop ignores an op 1 in O1 or O2.

**Stage tags** follow syu\_ctx’s and syu\_ans’s numbering: each flop is tagged with the stage its output serves (R for `vb`, `vo` and the queues; D for fx’s inputs; X for fx; O1, O2), and D’s logic takes D’s tag.

**SI-17’s amendments (as built).**

- **Credits return a cycle after the take or void.** cr\_dst’s release inputs must settle by 8 NGD (AR 434 (1)), and D’s take settles at about 20. So front flops each cycle’s takes and voids into `rel_n` a cycle later, with `land_rel` tied to 0. The model’s adapter releases a cycle late to match. This is SYU’s receiving end’s own timing, with no field or contract change; S1 is +0.000%, and cm32 and cm128 follow.
- **Budgets.** Outputs `bar_credit_o` and `op_credit_o` are at required 20, cr\_dst’s own at FLOPPED 1. Inputs: the two channels’ valid and payload arrive at 0 (the wrapper’s boundary flop, by wire); kill, `chk_any`, bar’s M look-ahead, `xhold`, `cfree` and killed arrive at 3.0. syu\_bar and syu\_ans drive their outputs to front within 3.0.
- **Clock gating.** The 13 queue valid bits take a CG-3 waiver at floors 2 under the measurement. They change on D’s take, which turns on other modules’ flops that CG-5 keeps out of an enable. A removal a cycle late was tried and costs more, and ungating them overruns the allowance.
- **The drop’s op-1 term goes.** It is unreachable under P1, because no report of a context reaches D within 2 cycles after an op 1 for it. front gets an RTL assertion of that window, since the RTL now relies on it.
- **fhold.** It covers fx only. It does rise, for an fx of a masked warp after its kill has completed, while the mask stays in its boundary flop; ans reads it only while a kill is pending. It never rises while a kill is pending, and front\_tb checks that (front cannot see pending). It stays until formal settles whether it can be removed (re:SI-17, SI rev 35).

**Not in front:** the CSR responder and the block clock (`ccv_common_clk` with the two inbound channel wakes) belong to `ccv_syu`. SA specs them with the top, after syu\_bar.

### S18. syu\_bar, stages X, M and C (SI-18)

syu\_bar is split by the state each part owns. It is three units, each its own check-cg and check-ngd unit, under a parent of wires only, with one lock-step bench against a per-cycle bar trace (front’s FrontRec style). Every signal between parts is a flop (NGD-5). A same-cycle decision that crosses parts is either recomputed by each owner from M and C flops it reads at arrival 3.0, or precomputed a stage early into a flop. Each delay is a model change: P8, P9 (SI-21), P10 (SI-22), P11 (SI-23) and P12 (SI-24).

| Unit | Holds | Flops (about) |
| --- | --- | --- |
| `syu_bar_pipe` | A0 and A1 (S17 (1)) with their `re` and `raddr`, `we` and `wdata` from its own flops; W; X’s datapath (the row from M, W or `rdata`, the segment under row-valid, wait and wait.phase met, arrive’s old and new segment, exit’s masked rows); the M register; the outputs to front (M look-ahead, `xhold`), to the slices (M’s record) and to ans (M’s cru view, `bhold`). It reads row’s 512 row-valid bits and cnt’s 64 x 21 entries whole, for X’s forwards. | 1,250 + macros |
| `syu_bar_cnt` | The entries (n, counter, parity) with an n == 0 bit per (slot, id), the check set (128) and `chk_any`, the slot copy from O2, init, the count split, the drain head (P8), and C1 and C2 with their outputs to the slices. | 2,100 |
| `syu_bar_row` | Row-valid, covered and live (512, 512, 1,024), a live-non-zero bit per context, and every write to them: arrive’s set, the completion’s clears, exit’s live and covered, O2’s op 0 and op 1, and the drain’s clear. | 2,100 |

**The count split** has no second X stage. At X, cnt flops p = popcount of the lanes and rem = p − need, where need = n − counter, forwarded from M. M takes q = rem div n and r = rem mod n in closed form, within P13’s fixed hold, in place of the stepping that SI-26 retired (while rem ≥ n, rem −= n, which is kept as the bench’s reference and the control). rem becomes r. At the final phase, pipe selects the new segment by each lane’s prefix rank against p − rem. This removes the divide and the 32-way rank select from X. The bench checks every multi-phase case against the model; the n = 1, 32-lane directed kernel is the worst case.

**The default completion test** is split in two:

- **At X**, row flops `cov_pre`: every other context of the slot’s mask is covered at the id (forwarding M), together with the OR of the row-valid column (S5a (c)).
- **At M**, complete = M valid AND arrive AND `cov_pre` AND the own bit: 2 to 3 NGD from flops.

pipe, cnt and row each recompute it and apply their own clears by data select, so no clear crosses a boundary as logic. The bench asserts that the three copies agree every cycle.

**Ports and the kill (SI-18 (5)).**

- **`xr`:** X’s register is front’s fx, so front drives `xr` to ans (fx’s valid, with a keep copy), and ans’s port moves. This is inside SYU and needs no TI row.
- **The kill’s two ports:** bar takes `kill_valid` and the mask’s port (arrival 0, as front’s, 2 pins). `xhold` and `bhold` are flopped at t − 1 with the kill that acts at t already applied, so a held counted report the kill squashes releases the hold in the model’s cycle.

**Keep copies to the slices (SI-18 (6)).** bar’s inputs to the slices may arrive at 6.0 with one copy per 8 slices, in place of 3.0 and one per 4. This holds only if syu\_ctx’s check-ngd still passes with those arrivals declared in its `.ngd.json`, flop to flop within 25. If it does not, they stay at one per 4.

**Size and depth.**

- **Size:** about 5,450 flops (S14 estimated 5,000). Each unit is far under the 300,000-cell cap.
- **Depth risks** (SI’s; SI measures):
  - pipe’s X: row 3:1, segment 16:1, met: about 18.
  - cnt’s need: 64:1, 10-bit subtract, compare: about 17.
  - row’s `cov_pre`: about 12.
  - The final phase’s prefix-rank select into `wdata`: SI measures it against the macro’s setup, and flops the threshold at the previous step if it does not fit.

**As built: syu\_bar\_row (SI-19).** 2,632 flops, 512 of them rv\_o’s keep copy for pipe (NGD-7). Its gating leads add three inputs: front’s `o1k` (O1 holds an op 0 or 1), fx’s issue and guard (an exit that may be final), and pipe’s `mnxf` (the counted arrive’s final phase is next). Every unit-to-unit output of syu\_bar leaves from a flop or keep copy, so its consumers’ 3.0 arrivals hold with the default output budget. **For pipe:** X may read row-valid as the model’s `rv_at_d` does. row flops the 16 bits of the context D reads, by the same 2:1 select as `raddr`, and pipe applies the clears since D from its M and the drain’s flops, as the completion bypass already does. That would replace rv\_o’s 512 flops with 16. It is SI’s choice when pipe is built, if the bench stays exact.

**As built: syu\_bar\_cnt (SI-20, SA-30).** 3,156 flops, accepted. The extra flops over S18’s figure are:

- per-entry saturating need and 2×need counts (`ndp`, `nd2p`), which replace a subtract at X;
- a dirty bit per entry, so O2’s range clear skips clean entries;
- the one-hot head, test, and M slot and id copies;
- NGD-7’s output copies.

There is one CG-3 waiver, on C1’s 43 flops (floors 64). cnt takes `fxoh`, fx’s entry one-hot, from front. cnt drives `mnxf` (conservative at M’s first cycle, as the model’s `m_nxf`) and `xhold`.

**The lane count p comes in the channel.** A 32-lane popcount is 22 NGD. It fits neither cnt’s X (inputs at 3.0) nor front’s take at landing (26.1). So OOE sends it: `arrive_count` = popcount(issue\_mask & guard\_mask), an overlay on `phase_mask` bits \[5:0\] when bar\_kind = 0. phase\_mask is dead on an arrive, so the payload’s width does not change. The overlay follows `wait_count`, `mwait_bound` and `init_count`. front flops it into `fxp` beside fx with no logic, and cnt reads p from `fxp` at X as S18 has it. The model takes p from the field. Both the model and the RTL assert that the field equals popcount(issue & guard) on every arrive, and a sender mutant that is off by one must fail that check. This needs TI (schema overlay and width) and OI (OOE’s model and RTL fill it, with no cycle added), under SA-30. If OOE cannot fill it with no cycle added, the fallback is a model change: every bar report waits a cycle in front’s queue, which counts in carry-save at landing, and D adds the count. SI measures that fallback now. A 26-NGD grant is not open: 25 is Daniel’s rule.

**syu\_bar\_pipe’s counts (SI-21).** The default rule’s new-lane count is P9 (S14). It counts at M from pipe’s flops (about 22 NGD), and cnt adds it a cycle later. A counted init takes two cycles in M. A count-rule final phase’s segment is cut in two steps:

- At X, cnt flops the threshold (need, plus n for each later phase), and pipe flops each 4-lane group’s prefix count (about 23 NGD).
- At M, the rank select then fits write-data setup (about 15 + 6).

On a count-rule phase, row’s `msnz` comes from cnt (a nonzero remainder), and `mown` is 0. pipe asserts that issue & guard lie within live. While X holds, pipe re-reads fx’s own row each cycle: raddr is fx’s warp, and re is pipe’s own flop. X’s forwards from M and W stay as the model has them.

**The R stage and its consequences (SI-22).** P10 adds R between D and X. Two counts that did not fit may now fit, because each can start from a flop:

- **The arrive count p.** front can count pop(issue & guard) during R from `fr`, its own flop, into `fxp` at X. That is about 22 NGD flop to flop. If SI’s check-ngd confirms it within 25, the count stays inside SYU, SA-30’s overlay is withdrawn, and the model counts p itself again. SA-30 is on hold until then.
- **The default rule’s new-lane count.** X can count pop(lanes & \~seg\_old) from R’s flopped row. If that fits with M’s and W’s forwards, P9 is withdrawn. Until then P9 stands.

The RTL-only items stand as SI gave them. The bypass’s slot test is fxsl == msl, with an assertion that the two forms are equivalent. The arrays write from W, so wdata is a flop, and X forwards from M, W and W’s last write.

**Measured (SI, re:SI-22).** X’s new-lane count from R’s row measures 36 to 39 NGD, so P9 stands. front’s whole popcount of p at R measures 24.7 to 25.5, with no margin. **Ruled: p is counted in two steps inside SYU.** At D’s take, front counts each 8-lane group of issue & guard (four 4-bit counts, about 12 NGD, well inside the take’s 26.1 for the whole count). The four counts go with the report into its queue entry and into fr. At R, front adds the four counts from fr, its own flops, into `fxp` at X (about 10 NGD). If both steps measure within 24, SA-30’s overlay is withdrawn, OOE changes nothing, and the model counts p itself. If they do not, SA-30 is released as the fallback. Two corrections and a limit for syu\_bar\_cnt:

**The split, measured (SI rev 48).** The landing counts (four 8-lane counts into each queue entry) measure 17.3 NGD. fr’s load through the take’s select measures 21.3, and R’s add into `fxp` 17.9. All are within 24, for 150 flops: 8 entries of 16 bits, fr’s 16 and fx’s 6. SA-30 is withdrawn. ccv\_ooe\_syu\_bar is unchanged, and front drives `fxp_o` to cnt. The model’s p is pop(issue & guard) at R.

**syu\_bar’s timing unit (SI-25).** syu\_bar is wiring only. check-ngd times it flattened, with its three units as black boxes at their budgets.

- **Outputs.** Every unit output to a sibling is required at 3.0, from a keep flop, matching the siblings’ 3.0 arrivals (S17’s convention).
- **The one exception is row’s `live_o`**, required at 9 with cnt’s and pipe’s live inputs at arrival 9 (paths of 12.8 and 10.8). live\_q’s own uses in row run 8.1, which NGD-7 allows within the 9. A separate output copy would cost 1,024 flops.
- **NGD-7 copies.** cnt’s slot copy `smk` gets a 256-flop output copy, and row’s `lnz` a 32-flop copy. Their receivers (18.3 and 18.1) leave no room for a later arrival, and row keeping its own slot masks would duplicate O2’s state and its updates.
- **What the flattened run found.** pipe’s M warp and cnt’s xhold each get a copy (`mwf_o`, `xhs_o`). front drives row’s own copies of fx’s warp, slot and id (`fxwr_o`, `fxslr_o`, `fxidr_o`) and the id one-hot (`fxio_o`). Before those copies, the shared fx nets fanned out to 796 loads.

The result: flattened flop to flop 23.2, inputs at worst 21.3. The units measure front 23.9, row 20.7, cnt 23.2 and pipe 21.7. Clock gating passes, and 42 of 42 mutants are caught, for about 320 flops.

- **The count-rule segment.** pipe’s count-rule segment needs no threshold from cnt. The lanes left over are the top `mrem` lanes, ranked from above. cnt drives `mrem_o` and `par_o` (the 64 parities, for X’s wait.phase).
- **The depth margin.** cnt’s two paths at 24.9 to 25.8 NGD must come to 24.0 or below, because ABC’s restructuring moves them by a whole NGD. Those paths are the init’s write of need (`minn` to 64 entries) and the drain head’s M-wins select (`winm`, about 32 loads). P9’s second M cycle splits the first path, and the second needs its select flopped or copied. A unit that passes at 25 with no margin turns red on edits that change nothing.

**Build order:** row, then cnt, then pipe. Each unit is benched against the bar trace on its own state, then the three together.

### S19. ccv\_syu, SYU’s RTL top (SA, after syu\_bar)

`rtl/syu/ccv_syu.sv` keeps the stub’s module name and generated port list (`ccv_syu_ports.svh`), so the swap from `rtl/top/stubs/ccv_syu.sv` is a file-list change. It holds instances, wires, constants, and the two things CCV-L22 and the RCU and PCA tops allow a block top: the one `ccv_common_clk` on `core_clk`, and a wake detector on `core_clk`. The detector here is a set of capture flops. It has no logic after its flops, so NGD-5 holds.

**Children.** `syu_front`, `syu_bar` (pipe, cnt and row, with the two `ccv_common_rf_1r1w` macros), `syu_ctx` × 32 (generate, `.C(c)`), `syu_ans` and `ccv_common_csr_hdr`. Every child runs on `syu_core_clk`, the gate’s gclk, and never sees `core_clk`. The channel ends stay where they are built:

- The two inbound ends are front’s `cr_dst`, `FLOPPED 1`.
- The four outbound ends are ans’s `cr_cnt`, `REG_LATE`.
- kill\_ack and kill\_ack\_epoch are ans’s flops.

**Receiving boundary (S17 (2), P6).** The two inbound channels are flopped ends. `ccv_syu_w`’s repeater holds the boundary flop (BOUNDARY 1), and that flop is stage R’s input. front keeps no flop of its own on those ports (the no-hidden-stage rule). This needs `params/links.json` to take `ccv_ooe_syu_bar` and `ccv_rau_syu_alloc` out of the DPI `no_flop` list, in the same change as ccv\_syu lands (SA-31). The outbound ends stay `no_flop`: ans’s cr\_cnt registers are their flops.

**Reset.** The raw `rst_n` goes to every child, and each flops it once before any use (RST-1, the RCU convention). The detector’s flops need no reset: each is written every cycle or enabled by one that is. Every endpoint takes the reset in the same cycle (RST-2). check-cg names any missing stage.

**The wake detector** sits on `core_clk`, as RCU’s kill detector does. A wake opens the gate only from the edge after next, so a one-cycle pulse that lands while SYU sleeps would never reach a gated flop. Each pulse is therefore captured on `core_clk`, and the gated flops read the capture a cycle later. The pulse is held one cycle, not delayed, so the model’s timing is unchanged. The flops:

- `kill_valid` into `kd_v`, written every cycle. `kill_epoch` and `kill_warp_mask` into `kd_ep` and `kd_km`, enabled by `kd_v` and held to the next kill. These replace front’s kill boundary flops (`kill_valid_cb00h` and the rest). front, ans and bar read `kd_*` where they read those flops today, so P4’s timing is unchanged.
- `cru_twake` and `dcu_mwake`: per context, `tw_hit[c] <= cru_twake_valid && cru_twake_id == c`, and the same for mwake. That is 64 flops written every cycle, decoded on the input side so that no logic follows them. Slice c’s `twhit_cb02h` and `mwhit_cb02h` are `tw_hit[c]` and `mw_hit[c]`, and the slice’s own wake bits hold them (S15). This replaces S10’s accumulating core\_clk masks: the slice’s bits are the accumulation, on gclk. Amended by P14 (re:SI-28 (2)): the sideband now passes through two core\_clk stages. Stage 1 captures cru\_twake\_valid/\_id and dcu\_mwake\_valid/\_id raw, in 12 flops, and syu\_wake\_o takes stage 1’s valids, so it still rises at P+1. Stage 2 is tw\_hit/mw\_hit, decoded from stage 1. The decode sits between two of the detector’s own flops, not between children.
- `syu_wake_o`, the outbound wake, a flop: the OR of the inbound wakes (`ooe_syu_bar_wake`, `rau_syu_alloc_wake`), the two sideband valids, `kill_valid`, `csr_valid`, and NOT ans’s quiesced flop (below). It drives all four outbound `_wake` ports. A wake held high is within the contract. Each outbound channel’s bench asserts that its wake is high in each of the `CCV_WAKE_LAT` = 4 cycles before every valid. If a path falls short (a twake’s release is the shortest), SI reports it as a row; it is not fixed by dropping the assertion.

Landed as SYU in the SV top at bd1a4b5d4 (TI-976). Reset at CCV\_RST\_LAT = 2 (AR 598 (a)): ccv\_syu takes a block reset stage, as ccv\_rcu does (34137a4c4). It is one flop stage on core\_clk with (\* keep \*) copies, one per child group, so reset reaches every endpoint in the same cycle (RST-1, RST-2) and no child gets the raw rst\_n. These copies are the only flops the stage adds, and they distribute reset rather than sit as logic between children. As built (re:SI-32), ccv\_syu holds 117 design flops on core\_clk, as its own check-cg unit, with an allowance of 7. Stage 2’s 64 hit flops are gated on stage 1, at 100% DCGE. The kill boundary flops kd\_ep and kd\_km (34) are behind kd\_v. Their CG-3 waiver is gone (SI-37 (1)): the top bench rotates each trace’s kill epochs, as kill\_epoch’s contract has every kill’s epoch differ from the last, so the group changes on every kill, at 100% DCGE in medium and high. A seam check asserts the contract on the stimulus, with control epoch-norot. Under Daniel’s count (2026-12-23: waived flops count against a block’s 2%; SW-18, SA-35), SI-37 takes 98 flops out of SYU’s count, 34 here and 64 from the slices’ tw/mw (P5, S15). That leaves 398, or 401 with the reset stage, against 431.4. The four outbound wake keep copies are written every cycle from inputs. wake\_cru and wake\_fet fit the allowance, and wake\_ooe and wake\_rau take CG-1 lead waivers charged to SYU’s 2% (RI-15). check-ngd: 5.5 flop to flop, with no budgets. With the slices’ 128 ungated flops (wake bits and won-deferred), SI counts them against SYU’s 2% (about 286 at 14,308 flops). If they do not fit, SI reports a waiver row; the detector is not shrunk to fit.

**The clock gate.** One `ccv_common_clk`, as PCA’s:

- `wake` is {the two inbound `_wake`s, `cru_twake_valid`, `dcu_mwake_valid`, `kill_valid`, `csr_valid`}, so NWAKE = 6. Amended by P15: NWAKE = 5. csr\_valid leaves the wake, since the header runs on core\_clk. cru\_twake\_valid and dcu\_mwake\_valid are wake taps, as kill\_valid is.
- `quiesced` is syu\_ans’s flop `qsc`. It is high only when nothing is in flight: front’s queues and stages R, X, O1 and O2 empty, no credit owed back, bar’s X, M, W, C1 and C2 empty with no drain head and an empty check set, ans’s cru FIFO empty and every outbound credit home, and no slice holding a candidate, a wake bit, a deferred clear or cancel-pending. front and bar each drive one flopped busy bit to ans, and ans already sees the slices’ flops.
- A context that waits on a barrier, or on CRU’s deadline, is idle: CRU and DCU wake SYU. Since every outbound credit is home before the gate closes, no credit can return while SYU sleeps.
- `stalled` is 0, and `te` is the test enable.
- `cg_override` and the two hysteresis thresholds come from the CSR header’s CG\_CTRL.
- `clk_gated` is the gate’s `gated`, under `CCV_CHECK`.

**CSR.** `ccv_common_csr_hdr` as the stub has it (BLK\_TYPE CSR\_TYPE\_SYU, slot 41), with OWN 0. SYU has no window in `params/csr_map.json` and needs none: the header’s BLK\_ID, CG\_CTRL and STATUS (idle = `qsc`) are all of it. `csr_valid` is in the wake, so a request reaches an asleep header. Its clock (gclk with CG\_LIVE 1, as the stub has it, or core\_clk, as RCU’s has it) is whichever check-top-pure accepts.

**DFT.** syu\_bar’s two macros need `params/bist.json` rows, so that their bist, repair, `scan_en` and `test_en` ports reach `ccv_syu` and are tied in `ccv_syu_w` (SA-31, TI). ccv\_syu passes them through to syu\_bar.

**The bench.** The bench runs ccv\_syu in lock-step at SYU’s ports against the model’s per-cycle port trace, like syu\_bar’s bench, over the same traces, in two clock modes. One forces the gate open with the override. The other sets both thresholds to 1, so SYU sleeps whenever it can. Gating must not change one cycle of the ports: both modes must match the trace exactly. Directed tests: a twake, an mwake and a kill landing on a sleeping SYU, each at every phase of the gate’s close; a CSR read while asleep; and the outbound wake lead on all four channels. Controls, each must fail:

- `TOP_RAWTWAKE`: the slices take the raw twake, not the captured one. It is lost asleep.
- `TOP_RAWKILL`: front takes the raw kill\_valid. It is lost asleep.
- `TOP_QSC_NOWAKEBIT`: qsc ignores the slices’ wake bits. The gate closes on a pending wake.
- `TOP_NOWAKEO`: the outbound wake is tied 0. The lead assertion fails.

Then the SV-hosted run (`check-sv-hosted.sh`) with ccv\_syu in place of the stub, which TI enables (SA-31). Every kernel must pass, with cycles equal to the C++ model’s under the DPI host.

**Gate units.** ccv\_syu becomes check-cg and check-ngd units, with its children as black boxes at their budgets, as `ccv_rcu` is in `test/rcu/cg-units.json`. That is a row from SI to IN if the unit lists are IN’s. The flattened syu\_bar and front are already units. Their slice-facing outputs keep the budgets of SI-25. Stage tags (CCV-L23, re:SI-29): ccv\_syu.feedback.json declares three cross-child loops, each signed by SA. The first is front’s killed\_cb00h from the slices’ killed\_o\_cb03h, 3 stages ahead. It is safe because in the cycle a kill acts, front voids the kill by its mask, and every killed bit is set the cycle after. The assertion is syu\_top\_killed\_lag, and the control is CCV\_MUT\_NOKILLED. The second is front’s cfree\_cb00h from ans’s cfree\_o\_cb03h, 3 stages ahead. It is guarded by ans’s FIFO bound, which ans exports as a CCV\_CHECK port. The assertion is syu\_top\_cru\_room: count <= 2 x CCV\_CREDIT\_DEPTH, read from cqn\_o, a CCV\_CHECK port. The declared control is ANS\_NOFRSV, and FRONT\_NOFRSV is the second. SA signed it in re:SI-29 (2). A directed test, which holds the cru credits at 0 and pushes cru-tested takes past QD, makes the top bench catch both. The third (P15; re:SI-35, SA tab rev 91-93) is front’s cfcr\_cb00h from ans’s cfcr\_o\_cb03h, 3 stages ahead: the landed CRU credit, which front adds because cfree counts it a cycle late. Its assertion is syu\_top\_cru\_room, and its control is CCV\_MUT\_FRONT\_CFCRHOLD (the credit held a cycle too long), caught on ends-cru-drip. FRONT\_NOCFCR is its exactness control. As measured (SI rev 69), syu\_top\_cru\_room fires on no control: the FIFO peaks at 2, or 4 under ANS\_NOFRSV, against 8, because an over-count waits in ctx rather than filling the FIFO. So the three loops’ claim is exactness, held by the benches’ cycle-exact compare, and syu\_top\_cru\_room is the overflow backstop. Done after the swap (re:SI re:SI-35; SI’s 4545b2b9f): the entries’ why says so; syu\_top\_cru\_rsv, cfree + cfcr ≤ CCV\_CREDIT\_DEPTH, is the cfree entry’s assert, with ANS\_NOFRSV as its control (tripped) (SI rev 70: the lower form, credits − queued − reserved ≥ 0, is not an invariant, since one reservation covers a cancel’s 0 and a count). The FIFO’s 9 slots, 2 × credits + 1 at 46 flops a slot and about 378 of ans’s 564 flops, were put to a proof: SI searched for the smallest K with the count ≤ K on syu\_ans under the formal flow. No K < 8 holds under ans’s contract (SI rev 73), so the FIFO stays at 9 slots, and S16 records why (SA tab rev 94, 96).

**Order.** First the detector and the qsc inputs: front’s and bar’s busy bits, ans’s qsc, and front reading `kd_*`. Each is benched on its own unit. Then ccv\_syu and its bench in the two clock modes. Then SA-31 lands, then the SV-hosted run. Anything that does not match the model comes back as a row. The model is ungated, so a difference that shows up only in the sleep mode is an RTL fault, not a model change.

### Contract history

The contracts below are kept as they were set. Where S0 to S13 differ, S0 to S13 stand:

- The phase-done bits (AR 484) are void (S2).
- The one-id premise and the 3,970 count were already void.
- 8,640 is replaced by S2’s count.
- “Answers at once if any live lane is not waiting” (the alloc ops list, Arrival) is replaced by the per-lane rule of S3. The timed-wait text’s ccv\_cru\_syu\_twake and ccv\_dcu\_syu\_mwake are sidebands, not channels (Scope and ports), and need no links.json require. The shared read port for answers is void: answers read no array (AR 558 (d)).

**Contracts set before the block's session (AR, 2026-10-23; register TI-40).**

- Whom a barrier waits for: every warp of its CTA that has not exited, resident or parked, as ccv-sim and CUDA have it. An exited warp is never waited for.
- State: one arrived bit per warp context per local barrier id, 32 × 16 = 512 flops. A context's CTA slot is 32 × 3 = 96 flops, and its live bit is 32. Barrier entry e of a CTA with base b is local id e − b. A barrier completes when every context of its CTA is arrived or not live. Completion clears those arrived bits, which is the phase advance, and answers each pending wait where it waits: a held one on ccv\_syu\_ooe\_rel, a parked one on ccv\_syu\_fet\_rel, and one of a context not resident on ccv\_syu\_rau\_ready.
- Why bits, not a count. If a warp arrives and then exits, a count would hold its arrival while the live count also drops. With 4 warps, A arrives and exits, then B and C arrive: 3 arrivals against 3 live completes the barrier without D. Bits make an arrival count once per warp, whatever squash or swap repeats it, and let an exit re-check completion exactly.
- Inputs: ccv\_rau\_syu\_alloc carries, at allocation, the CTA's warp contexts as a mask (32 bits, CCV\_WARP\_CONTEXTS), since a CTA is admitted whole. syu\_alloc\_op is 0 free, 1 allocate, 2 demote, 3 restore. There is no exit op: OOE's exit reports on ccv\_ooe\_syu\_bar clear live lanes, the final exit's included, and SYU re-checks every barrier of that CTA (AR 470 (3), WA-21).

**The alloc ops (rev 10; AR 470 (1) to (12), WA-21 (1) to (5)).**

- **Op 1, allocate:** one beat per admitted CTA, with cta\_slot, barrier\_base, barrier\_count (the launch's, 0 to 16, exactly the declared count; 0 is allowed), warp\_mask, and warp\_id with last\_lanes for the CTA's last warp. It marks every warp\_mask context live and resident, with 32 live lanes except the last warp's. The 64 entries are an admission resource: RAU admits a CTA only when its count fits.
- **Op 3, restore:** sent at the activate, so SYU sees the context resident before FET fetches for it. SYU ignores an op 3 for a context in no live CTA. FET drops a release that reaches it for a warp it does not hold.
- **Op 2, demote:** sent with ooe\_demote. SYU answers that warp's waits on ccv\_syu\_rau\_ready, at once if none of its lanes wait. An arrive SYU sees after the op still counts, since the lanes did arrive (AR 470 (10)). Nothing undoes a demote except a later op 3.
- **Op 0, free:** sent once the CTA's last warp is gone, with cta\_slot, barrier\_base and barrier\_count. It clears the entries and the slot in one cycle, and is idempotent. RAU frees only after OOE's exited, and the links keep every ooe\_syu\_bar sent before exited ahead of the free: lat(OOE to SYU) ≤ lat(OOE to RAU) + lat(RAU to SYU), a links.json require (TI). SYU drops a report whose cta\_slot is not live.
- **Fields:** ops 2 and 3 carry warp\_id and cta\_slot. Every field an op does not use is 0. SYU takes every op the cycle it lands, uncredited, and applies it behind the reports that landed before it.
- **Arrival:** a warp with any live lane not waiting is runnable, so SYU answers at once, and counts the warp arrived only when its whole live mask waits (the ISA counts lanes, v1.9:1737-1760).
- **Kill:** the mask covers queued and parked warps. SYU's ack waits until it has cleared the killed CTAs' barriers (quiesced, RA-14).
- **Demotion threshold:** CCV\_DEMOTION\_THRESHOLD\_BARRIER = 50 is in cycles: how long a barrier wait may hold the warp's ROB head before the warp demotes.

**Phase-done bits and the re-run wait (AR 484 (1), on WA-22 (8)).** Per context and barrier id, SYU keeps whether that context's last arrival's phase has completed: 32 x 16 = 512 flops beside the arrived bits. The bit is set when that barrier completes and cleared only by the context's own next arrive at that id. A wait that finds it set is answered at once. Arrive and wait are separate reports, and a demotion's rewind\_held beat takes the warp back to the wait only. So the restored warp's re-run wait is answered again, wherever it now waits, whenever OOE dropped a syu\_ooe\_rel at a slot that was not ACTIVE. In that race op 2 finds no pending wait, so SYU sends ccv\_syu\_rau\_ready at once.

**Lane grain, and the wait at FET (AR, 2026-10-23; register TI-40: OA's revs 195 to 197, AR's rev 160).** The state below is settled between OA and AR. Daniel adopted moving the wait to FET (below). It amends the list above: the warp-exited op is dropped, and a wait's answer goes to FET, except a held wait's.

- Arrivals at lane grain. Per context SYU keeps its live lanes (32), and a partial arrival's lanes and id (36). A warp's arrived bit at an id (above) is set once its arrived lanes cover its live lanes. Live lanes start from the alloc, which carries the CTA's context mask plus its last warp's context and lane count (10 bits). They are cleared by OOE's exit reports at retire, the final exit's included. An exit after an arrival cannot complete a barrier early.
- Waits by request and answer. At retire OOE reports each wait on ccv\_ooe\_syu\_bar with its id, issue mask, guard mask and, for bar.wait.phase, the expected phase. SYU answers on ccv\_syu\_fet\_rel {warp\_id, lane\_mask}, at once for lanes whose wait is already met. The rest join the context's waiting lanes and id (36) and are answered when that barrier completes. One answer per retired wait: a broadcast release could free a later wait of the same lanes.
- Residency. RAU's demote and restore ops mark a context resident or not (1 bit). An answer for a context that is not resident goes to RAU on ccv\_syu\_rau\_ready {warp\_id} as its readiness. A demote op is answered there at once if the context has no waiting lanes. A restored warp's lanes fetch their waits again and ask again.
- Size: 105 bits a context, 3,360, plus the 512 arrived bits and 96 bits of CTA slots: about 3,970 flops.
- Premise, with IS: a context's partial arrivals are at one id at a time, and so are its waiting lanes. The stub asserts it. A second id cannot be a precise fault, because SYU sees it only after retirement.

**Per (context, id), superseding the one-id premise above (AR, 2026-10-23; register TI-40 and IS-22: IS's revs 136 and 137, OA's rev 199, AR's rev 162).** A context may have arrivals pending at several ids at once, which is O-27's double buffer. So the partial arrival's single mask and id, the waiting id per context, the size, and the premise above are void.

- Arrived lanes: two ccv\_common\_rf\_1r1w of 32 rows (contexts) by 256 bits, one for ids 0 to 7 and one for ids 8 to 15, 32 bits an id: 16,384 bits, 1 KiB each (TI-481's macro shape limits; AR 375). Sixteen arrays of 32 x 32 would each be 128 B, under the register file's 512 B minimum, and one array of 512 x 32 would make an exit 16 reads. An arrive does a read-modify-write of its context's row (read, OR in its lanes at its id, write the whole row the next cycle, a same-row arrive forwarded). An exit at context c reads row c of both. A wait's answer reads one row. An arrive, an exit and an answer share each array's one read port.
- Flops: a covered bit per (context, id), set when arrived | \~live is all ones (512); a row-valid bit per (context, id), cleared at completion (512); live lanes (1,024); CTA slot and resident bit (128); waiting lanes with a 4-bit id each (5,120); and per barrier entry the count, a 10-bit saturating arrival counter and the phase (1,344). Total 8,640.
- Completion. With count 0 (no bar.init, rule (1)), a phase completes when the covered bits of every context of the CTA are set. With count n ≥ 1, it completes when the counter reaches n. The lanes past the nth start the next phase. bar.init sets n at once, and completes the phase if the counter already meets it (IS-22 (3) as revised; no fault).

**Decided (Daniel, 2026-10-23; DA tab rev 71; AR's rev 163).** The wait moves to FET, so the answers above are adopted, with one variant. A converged warp's wait carries a hold bit on OOE's report. SYU keeps a hold flag per context (32 flops) and sends that wait's answer to OOE on ccv\_syu\_ooe\_rel, reduced to {warp\_id}, instead of to FET. If the context is not resident, the answer goes to RAU instead, as for any answer.

**Timed and monitored waits (PF-63, PF-64; ISA O-97, AR 517, AR 522).** SYU releases a waiting warp the same way it releases a barrier: it is FET's only release unit.

- **Ops** (ISA section 3 Format E, sections 5.3 and 5.12). nanowait rs waits rs cycles (relative, unsigned 32-bit). monitor rbase, rindex arms the warp's one monitor on the .global line at (rbase<<16)+rindex. mwait rs waits for the monitor, bounded by rs cycles (0 means no bound). Operands come from the lowest executing lane. Both waits are hints, so an early or spurious wake is legal.
- **Park.** OOE reports a retired nanowait or mwait to SYU as its own retire-report kind, WAIT, apart from BARRIER (OA 665-666). The warp parks at FET until SYU releases it on ccv\_syu\_fet\_rel. A demotion rewinds the warp to the wait's own PC, so the wait runs again, which the hint allows.
- **Timer.** For a count c > 0, SYU sends ccv\_syu\_cru\_wait {ctx, c}. CRU adds its cycle counter (COUNTER, PF-65), holds the 64-bit deadline for that ctx, and sends ccv\_cru\_syu\_twake {ctx} when the counter reaches it. The link's stages only lengthen the wait. A count of 0 cancels. nanowait with rs = 0 sends nothing to CRU; SYU answers it at once by the wait’s usual route (ccv\_syu\_fet\_rel for lanes FET parked, ccv\_syu\_ooe\_rel for a converged hold), as it answers a wait whose phase is done, because FET parks a wait at fetch and cannot see rs (FA-1 (3), AR 529). mwait with rs = 0 sends CCV\_MWAIT\_BOUND (65,536 cycles, a placeholder), because ISA section 1 gives a waiting group forward progress.
- **Monitor.** MONITOR is its own op, not a load (IS re:AR-517); its request to DCU carries the ARM attribute (TI-802) and arms the warp's dcu\_mon entry (32 entries, MA 553-554). A store from any agent, a probe or an eviction of the line sends ccv\_dcu\_syu\_mwake {ctx}. An mwait with nothing armed, or with the monitor already triggered, releases at once and disarms it.
- **Wake.** The first of twake and mwake releases the warp, and SYU then cancels the timer with a zero count. A wake that arrives before the retire report sets the warp's wake-pending bit, so the park releases at once and a wake racing the park is never lost. A stale wake can only release a later wait early, which is legal.
- **Demotion.** A warp parked past CCV\_DEMOTION\_THRESHOLD\_WAIT (128 cycles) demotes through RAU. RAU keeps its own twake and mwake receivers, ORed (WA 169-171), and uses CCV\_RAU\_WAKE\_LEAD (40) to bring the warp back ahead of a timed wake; the RAU tab has the detail.
- **Clocks.** srd 4-7 read %clock and %clock\_hi (CRU's 64-bit cycle counter) and %globaltimer and %globaltimer\_hi (nanoseconds, device-wide; TI-794's GLOBALTIMER\_BASE and TICK\_LOG2). Software reads hi, lo, hi, and the values are monotonic within a warp.

## Questions for the session

- Settled: `CCV_L_W_BAR_COUNT` = 5 (isa, ISA v1.9 O-59): the CTA's allocated barrier count, 0 to 16, which the allocate carries; no bias.
- Resolved: no release mask remains. The answers carry a `warp_id`, and `ccv_syu_fet_rel` a lane mask (`CCV_W_LANE_MASK`). `kill_warp_mask` stays sized by `CCV_WARP_CONTEXTS`, one bit per warp context, defined once as `CCV_TIER1_WARPS` + `CCV_PARKED_WARPS`, 32 today (A-12, A-23).
- Answered: the RAU tab's deadlock shape. A barrier waiter demotes, and SYU readies it at completion (S7, SA-6, SA-13).
- Answered by AR 558:
  - SYU-Q1: flops (S2).
  - SYU-Q3: ungated, accumulating twake and mwake masks (S10).
  - SYU-Q4: no 0 at a kill. Op 1’s 0 clears a killed context’s deadline (S7, S9; AR 559 replaces AR 558’s answer). CRU keeps no fired flop (CRU tab rev 52).
- **SYU-Q2 (IS, CP).**
  - Answered: under the count rule with n < 32, one report completes several phases in turn (S4).
  - Resolved: a bar.wait from a lane that never arrived passes at once (ISA 1.9 O-99, Daniel via IS re:SA-15 (b)), as SYU does. CP changes ccv-sim, which blocked such a lane, to match. No compiled kernel waits without arriving (CP-105 (b)). A lane whose last arrival was in an earlier phase passes at once, and that case is settled.
- **SYU-Q5 (OA).** Answered: an exit’s lanes are issue & guard, and a guard-false lane stays live (OA 699 (a)).
- **SYU-Q6 (IS, TI).** Answered: 1,024 is not a count; it equals the default, so the compiler emits 0. There is no eleventh bit (IS re:SA-15 (c)).
- **SYU-Q7 (IS).** Under the default rule, a lane may arrive a second time before the phase completes. Answered: it counts once and changes nothing (IS re:SA-15 (d)).
