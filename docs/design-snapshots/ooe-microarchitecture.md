<!-- design-snapshot url=https://claude.ai/artifact/7tpEyGaCvfdvYYWUQJvJSU tab=OOE_microarchitecture rev=410 exported=2026-12-01 status=living -->
> **Snapshot: do not edit.** Exported from *OOE microarchitecture — Stage 4 grill-me*, tab *OOE microarchitecture*, at revision 410 on 2026-12-01 ([live doc](https://claude.ai/artifact/7tpEyGaCvfdvYYWUQJvJSU)). The live doc is the source; it is a living document, so this copy is refreshed whenever it changes. This copy pins what the repo was built against; see [README.md](README.md).

# OOE microarchitecture — Stage 4 grill-me

Sep 28, 2026 · @Daniel Davis

## Summary

OOE is a latency-scheduled, dependency-matrix out-of-order engine for up to four tier-1 warps. It renames into a global physical pool with per-warp floors and ceilings, schedules everything itself because RCU and LANE latencies are a contract, and recovers by contiguous over-squash with branch checkpoints held in FET.

This is the output of the Stage 4 OOE grill-me. It replaces the Internals section of the OOE tab in the per-block spec. Interface consequences are in the companion doc, *Interface spec changes — OOE session*; the arch agent owns folding both into the high-level spec.

Every size here is provisional for the first build and has a sweep attached. Latencies are assumptions to be verified in the LANE, RCU and MIU sessions.

**Ruled point** (PF-55, closed; DA rev 139, 2026-11-30, superseding DA revs 137-138; AR 455-466, OI-292 to OI-303, OA 576-582): the light OOE point, chosen by Daniel with ROB 36 "to give us some headroom". ROB 36 per warp (rob\_tag widens to 8 bits); RS\_RCU 30 and RS\_MIU 32 (one ooe\_rs of 62 entries, replacing 45); PHYS 192 (8-bit names, unchanged). The RAU demotes under occmo3: on the MLC trigger while unexited warps exceed the tier-1 slots, or while the named warp has 3 or more memops outstanding (CCV\_P\_RAU\_MO\_THRESH 3). The OOE computes that count, a 2-bit saturating count of the named warp's memops issued to the MIU and not completed, and sends it on ccv\_ooe\_rau\_status (OA 582); with rob\_tag it is the only interface change. PCA places are CCV\_PARKED\_WARPS + 3 (31). The model reads 4.09 / 7.95 / 14.46 / 14.51 B/cycle on the 4-warp stream / w8 / w16 / w32 at latency 1,000, with S1 -0.30 to -0.38% against demotion off (model, OI-302 and OI-299). That is about +11-13k flops over the built core (OA 574, estimate). Still open: ooe\_rs check-ngd at 62 entries. DA rev 137's P255 point (ROB 64, RS 80/80, PHYS 255) is withdrawn, and with it OA 567's parameter rows. S1 losses over 0.2% go to DA (AR 454). The rest of this doc describes the built sizes (ROB 32, RS 45, PHYS 192) until the new sizes land.

**RAU interface contract** (OA 585-587, agreed by WA at WA-18; WA-11, WA-16 (3); this paragraph governs where the sections below differ, until each is refreshed).

- **Triggers.** Status carries stalled and mlc\_miss\_seen. Stalled with MLC is the MLC trigger, stalled without it the barrier trigger, and an unstalled status carries no trigger. OOE has no head-stall fallback report: RAU owns the fallback for waiting warps (CCV\_DEMOTION\_THRESHOLD). The MLC trigger re-arms every MLC-threshold period while the same head stays stalled, and on each new head. The barrier trigger fires once per timer start: the timer starts when a held converged wait retires, or a marked wait or exit retires with nothing younger, and fires when the ROB stays empty past CCV\_DEMOTION\_THRESHOLD\_BARRIER.
- **memops\_out.** +1 for each send on ccv\_ooe\_miu\_memop that gets a completion, an atomic's A1 and A3 separately; -1 at its completion, replay included. The bulk discard is not counted. Counted at full width; reported min(n, CCV\_P\_RAU\_MO\_THRESH), and only on the MLC-trigger status (zero on others). Zero at launch and at restore-allocate.
- **retired\_since\_restore.** Counts instructions, each at its last uop's retire. Saturated at launch, 0 at restore-allocate, sampled at the send.
- **Reports.** Sent on events only, never for an inactive slot: a pending bit per slot and kind, round robin over the slots, fault\_taken first, each within 4 cycles of its event. fault\_taken is one per faulting warp; the warp then retires nothing and holds its slot until the kill.
- **Demote.** OOE accepts any demote. refused answers a warp OOE does not hold, or one whose exit has retired, and exited follows at the quiesce. Otherwise exactly one drained, unless a kill takes the warp first. The slot is held parked until RAU's free.
- **Kill.** A kill overtakes a demote. From the cycle it lands, OOE sends nothing for a killed warp: no drained, refused, status or fault\_taken, and queued messages are dropped before kill\_ack. A demoting, draining or parked slot is released at the kill's quiesce, and a later free for it is an assertion. A kill naming nothing OOE holds is acked in one registered cycle.
- **Alloc.** An alloc may land the cycle after (or with) its free. Restore-allocates queue in OOE, one restore at a time, each holding rename for ceil(rows / 4) + 1 cycles. Restore-activate comes after mig\_done direction 1 and OOE's map (V-49).
- **exited.** A level, held until RAU's free; it may wait indefinitely while the first-fault register is valid (OA 520).
- **Bounds.** CCV\_OOE\_KILL\_ACK\_BOUND and CCV\_OOE\_DRAIN\_BOUND are each OOE's fixed term + CCV\_MIU\_DISCARD\_BOUND + 2 x CCV\_MEM\_LAT\_MAX; the drain bound adds ceil(CCV\_GPRS / 4) + 1. Committed stores draining in MIU are not in either (MIU's own kill quiesce).
- **Thresholds** (MLC 75, barrier 50) are CSRs from CRU on OOE's csr\_req, written only while OOE is idle; params until CRU implements it.
- **Formal.** A unit on ooe\_slot's RAU ports, once its status channel lands (OA 435 (9)), proves one answer per demote unless killed, nothing for a killed warp after kill\_ack, exited held until the free, no alloc into a held slot, and the ack bound.

Three choices shape most of the block:

- **Stream tags are gone.** The implicit old-destination source chains PC groups together through every masked write, so non-contiguous squash would need dependency tracking. Squash is contiguous in ROB order instead.
- **OOE owns all scheduling.** Fixed latency in RCU and LANE is a contract, so wakeup, register ports and write-back are all decided at select. Only memory is variable, and it cancels.
- **RAU allocates nothing.** Physical registers live wherever the RAT puts them, and demotion reads them through the RAT.

### Governing principles

- **Latency is a contract, not an expectation.** RCU and LANE never slip after accepting an issue. The scheduler must be correct at any reasonable latency, provided it is configured with the right one.
- **Latencies are derived, not typed.** Base pipeline plus repeater stages, generated from `params/links.json`, with an arrival checker per completion channel.
- **Variable-latency events cancel transitively.** A load miss is the only one today; any cancelled producer poisons everything woken from it.
- **Nothing leaves OOE speculatively that cannot be recalled.** Memops issue only once their address sources are confirmed.
- **Shared, with limits.** RS, decode queue and rename pool are shared across warps with per-warp limits; the rename pool also has a per-warp floor so no warp starves.
- **Every structural stall has an event.** Undersizing must show up in the first runs, not be inferred.
- **One cleanup path.** Fault cleanup goes through RAU's kill only; OOE never squashes a faulting warp itself.

## Pipeline and structures

Uops flow top to bottom: decode queue, rename, reservation stations, ROBs. Everything to the right is another block, reached only through channels.

> **Figure, as text** (drawn in the live doc): OOE internal structures and channels · 4 stages, 7 peers
>
> *OOE owns rename, scheduling and recovery; peers only execute.* Shaded boxes are other blocks; arrows are channels.
>
> - **Decode queue**: 12 entries shared across warps, per-warp maximum. ← DEC, uop ×6. → Rename, 4 per cycle.
> - **Rename**:
>   - GPR RAT ×4: 16 arch + 4 checkpoints.
>   - Predicate RAT ×4: 4 arch + 4 checkpoints.
>   - GPR free list · 192: floor 16, cap 64 per warp.
>   - Pred free list · 48: floor 4, cap 20 per warp.
>   - Masked or guarded writes add the old destination as a source.
>   - A chwidth change or barrier wait holds that warp's rename.
>   - → SYU: bar. ← SYU: release. → Reservation stations: dispatch.
> - **Reservation stations · 45**:
>   - RCU class · 30: issues up to 4 per cycle; held until sources confirm.
>   - MIU class · 15: issues after address sources are confirmed.
>   - Wakeup: 45 × 45 two-bit cells, early or late wake.
>   - Select: oldest first per class, rotating warp tie-break.
>   - Cancel spreads transitively through the matrix.
>   - → RCU: issue ×4. ← RCU: done. → MIU: memop ×4. ← MIU: cmpl, miss. → ROBs: done, cancel.
> - **ROB ×4 · 32 entries each**:
>   - Allocated at rename; retires up to 2 per warp per cycle.
>   - Squash kills everything younger, in ROB order.
>   - Branch uops carry a FET checkpoint ID, 4 per warp.
>   - Squashed memops keep their registers until MIU completes.
>   - Fault: stop retiring, report, and let RAU's kill clean up.
>   - Demote: squash to retirement, then send the RAT map to RCU.
>   - Drained waits for every outstanding memop.
>   - Commits stores to MIU at retire, bulk discard on squash.
>   - → MIU: retire. → FET: redirect. → RAU: status. ← RAU: demote. → CRU: fault.
> - Peers:
>   - DEC: 6 uops per cycle.
>   - SYU: barrier table.
>   - RCU: fixed-latency contract; gets RAT map on demote.
>   - MIU: variable latency, cancels; stores leave at retire.
>   - FET: PC groups, 4 checkpoints.
>   - RAU: demotion policy, kill.
>   - CRU: first fault record.
Rename and the ROBs are per warp; the free lists, RS and select are shared across all four tier-1 warps, each with a per-warp limit so one stalled warp cannot starve the others. The ROB is allocated at rename even though the drawing shows completion reaching it from below.

## Rename

Rename takes 4 uops per cycle from the decode queue and maps every GPR and predicate destination to a fresh physical register. Renaming is never skipped.

### Decode queue

13 entries (DA, OA-21, 2026-10-20; 12 before), built as per-warp FIFOs on a shared credit pool (DA's response OI-36). An entry freed in a cycle is held for that cycle's arrivals (DA's response OI-39, which amends decision 3's "same behaviour"). The queue is shared across warps, with a per-warp maximum of 6 (CCV\_P\_DECQ\_WARP\_MAX; OA, TI-21, 2026-10-22). Without it, a warp stalled at its head holds all 13 entries and the slots behind it starve. At 6 the S1 kernels take the same cycles as with no limit, while at 4 mlp is 3.3% slower. Rename takes from it interleaved uop by uop across warps, in the rotating warp priority select uses (OA-21, under Stage boundaries): each warp gives a prefix of its oldest uops, so a warp stalled at rename does not block the others. decq registers rename's take and pops it at the next edge, and its heads offer the uops behind those in transit; the 13th entry buys back that late pop. DEC sees a full queue as ordinary credit backpressure. The depth absorbs 6-wide decode bursts against 4-wide rename and refills quickly after a downstream stall.

### Register alias tables

One GPR RAT (16 entries) and one predicate RAT (4 entries) per tier-1 warp. The guard predicate (`pred_guard`) and the predicate destination (`pred_dst`) are renamed separately (Q-21). Three GPR sources are renamed (Q-20). `add.pp`, `addi.pp` and `cas` write a GPR and a predicate, allocated from the two free lists and tracked in one ROB entry.

Each warp also keeps **4 RAT checkpoints**, GPR and predicate together, one per unresolved branch and indexed by the same `checkpoint_id` as FET's branch checkpoints. A checkpoint is 16 × 8 + 4 × 6 = 152 bits, so 608 bits per warp. It is taken when the branch renames and restored in a single cycle on a mispredict. The alternative, walking back from the ROB tail, costs less area but makes recovery time grow with squash depth.

### Identity shadow

OOE keeps each warp's `warp_base` and `%ctaid`, 37 bits per warp, delivered on `ccv_rau_ooe_alloc` at activation (A-25). For an `srd` of an identity register, OOE substitutes the value into the existing 32-bit `imm` slot at issue, so `ccv_ooe_rcu_issue` does not grow and RCU needs no identity path of its own. A call's link takes the same slot (RA-18, AR's rev 264). DEC marks it imm\_kind 6, and rename writes pc\[31:0\] + bytes(ilen) into the RS entry's imm for R's issue. The call's offset moves to its branch record, where its redirect target is formed as for any branch (OA's rev 302).

### Free lists

One global GPR pool of 192 and one global predicate pool of 48. The predicate free list is a bit-vector with rotating-start allocation (OI-17), so a squash can return up to 32 registers in one cycle without a FIFO's write ports. The GPR free list is the same, at section granularity with an owner per row (see Narrow registers and lane sections). There are no per-warp partitions: a warp's architectural registers end up wherever the RAT puts them.

- **Floor.** Each tier-1 slot, occupied or not, reserves 16 rename registers above its 16 architectural registers (A-26, A-34). A floor, not a ceiling, is what prevents starvation. Both pools use one rule: floor = half the fair share of the rename pool, pool / (2 × warps), which is 128 / 8 = 16 for GPRs (A-40). The generator emits the floors from that expression, and an elaboration-time assertion checks ceiling + 3 × floor ≤ pool for both pools. For GPRs that is 112 against 128, 16 spare.
- **Ceiling.** No warp holds more than 64 rename registers beyond its architectural 16.
- **Restore admission.** Each tier-1 slot, occupied or not, keeps 16 architectural GPRs plus a floor of 16, and 4 architectural predicates plus a floor of 4, reserved. Restoring a parked warp into an empty slot therefore always finds its registers, and admission is immediate. Admission never waits and no credit is withheld on ccv\_rau\_ooe\_alloc (A-49). The invariant ceiling + 3 × floor ≤ 128 alone would not cover an empty slot.
- **Predicates.** 48 = 16 architectural + 32 rename. Each tier-1 slot reserves 4 rename predicates whether occupied or not, with a ceiling of 20 per warp, satisfying ceiling + 3 × floor ≤ 32 (A-39). The floor follows the same half-fair-share rule (32 / 8 = 4); the fit is exact, with no slack, and the elaboration-time assertion is what guards it (A-40). Predicate renaming is therefore as provably bounded as GPR renaming. Predicates are expected to need less rename space than GPRs, and the stall events will show if compare-heavy code hits this first.

### Merge semantics

A masked or predicated write leaves inactive lanes holding their old value, but a newly allocated physical register holds nothing useful. The previous mapping of the destination therefore becomes an **implicit source**.

- An RS entry tracks up to 6 producers as dependency-matrix bits: 3 GPR sources, the old GPR destination, the old predicate destination (A-43), and the guard predicate. Six is reached only by ops writing both a GPR and a predicate (`add.pp`, `cas`). There are no tag compares (A-37), so the count costs only rename-time bit setting.
- The implicit source is **elided** when the issue mask is full and the op is unguarded, since the merge is then dead. The guard's value is unknown at rename, so any guarded op keeps it.
- Narrow `chwidth` writes need no merge: widening zero-fills the upper portion of the row, so it is don't-care until then.
- The implicit source links PC groups together: group B's masked write of R3 reads group A's R3 result. This is why squash cannot be made non-contiguous without dependency tracking (see Retire, squash and recovery).

**How the merge happens: fourth source operand (A-33, revised 2026-10-02).** With `merge_en` set, the old destination is read at issue alongside the other sources and carried to the lane on `ccv_rcu_lane_ops`. The lane writes active lanes from the ALU result and inactive lanes from the carried value. Because it is an ordinary operand, the bypass network supplies it like any source. Copy-on-allocate was the first answer, but a register-to-register copy at issue cannot bypass, so every predicated write to a recently written register would have stalled for its producer's full latency.

A masked load gets a distinct copy-only op (`CCV_OP_PRF_COPY`, opcode 0x1FF) on `ccv_ooe_rcu_issue` when it issues to MIU. The copy op writes only the load's inactive lanes and the load data only the active lanes, so the two writes are disjoint and can land in either order. The load's dependants wake on the later of the two. The cost is one RCU issue slot per masked load.

**Masked-load structure (A-38).** At rename a masked load splits into a memop RS entry (MIU class) and a copy RS entry (RCU class). Both point at the load's single ROB entry and `rob_tag`, so no extra ROB entry or register is used. The copy produces no completion message: it is fixed-latency, so OOE knows when it lands. The ROB entry carries a copy-pending bit, cleared at the copy's scheduled landing cycle, and completes when the load has completed and that bit is clear. Dependants wake at the later of the two scheduled times.

**Predicate merge (A-43).** Predicates do not use the fourth operand. RCU merges them itself: at write-back it reads `phys_pred_old_dst` and read-modify-writes the 32-bit predicate row, which is cheap at that width. The old predicate's producer is a tracked dependency, so it has always written first. A masked `cas`'s copy op covers its predicate destination as well as its GPR.

**Write enables (A-44).** RCU writes the PRF through per-lane write enables. With `merge_en` set, a lane outputs `merge_data` (a separate field on `ccv_rcu_lane_ops`, A-51) for its inactive lanes. For a copy op, RCU enables only the inactive lanes, which the load does not own.

### Serialisation points

- **`chwidth` change.** When a `chwidth`-changing instruction renames, younger instructions from that warp hold until it retires (Q21's warp hold), and it updates the committed `chwidth` table at retire. Dispatch-stage checks (F-WIDTH, F-FORMAT) therefore read only committed state. Renaming chwidth instead (OA-16: width in the RAT and checkpoints, checks at rename, a group break per chwidth) was adopted and then put on hold the same day, kept on the performance features register (DA, 2026-10-24: "Ok I agree, let's put this on hold. It will stay on our performance features register"). O-80 and O-81 left CoreMark-derived about 21 chwidths a warp, about 0.03% of the run held. Revisit if hold.chwidth reaches 5% of a run on converged narrow code. `chwidth` changes were taken as rare, mostly at kernel entry; CoreMark-derived has them at 13% of its instructions, and at 541a476 rename waited behind them in 85.3% of its cycles (TI's rev 188, model-only), until sized accesses (O-80) removed nearly all of them. chwidth.multi is cracked by DEC into one uop per masked register; only the last carries the hold (serial chwidth), the others carry sched\_attr bit 20 (commit\_width), and each updates the committed table at its retire, so the multi form drains once (O-6; OA's response AR-24, 2026-10-24).
- **ret's target.** ret's target is a register, so RCU returns it on ccv\_rcu\_ooe\_done as aux (32 bits; renamed from branch\_aux, DA tab rev 89), the lowest active lane's rs, with branch\_mask the active lanes whose rs equals it. OOE redirects those lanes to {PC\[47:32\] of the ret, aux} (ISA §3's concatenation, from the PC the ROB entry keeps). The redirect carries stay = 1 for a ret, and FET then gives the ret's other active lanes the ret's own PC rather than its fall-through, so it re-issues for them: one pass per distinct target, at most 32, about 15 cycles each (the peel; AR's rev 172, FET spec rev 23). Other branches send stay = 0. OOE tells a ret by sched\_attr bit 19 (ret) from DEC's table, since it never decodes the opcode. OOE redirects every ret with a non-empty mask, since FET predicts no target (OA's responses AR-24, 2026-10-24).
- **Barrier wait.** After sending a wait on `ccv_ooe_syu_bar` (superseded: DA, 2026-10-23, TI-40). A barrier wait is enforced per group at fetch, with one exception. FET parks each waiting lane at fetch. OOE reports each retired arrive, wait and exit to SYU with its kind, id, lanes and, for wait.phase, the expected phase. SYU answers each retired wait per lane on ccv\_syu\_fet\_rel, so no answer reaches a later wait. A demotion rewinds waiting lanes to their wait. The exception, from PF-44: a wait FET marks as converged (its group is every live lane, none waiting) sets no waiting bits and is not parked. FET fetches on, at most r = 2 slots past it (held-ahead, below), and the warp's rename holds behind the wait until SYU's one answer arrives on ccv\_syu\_ooe\_rel, which saves 1 to 5 cycles of refill a wait (TI's rev 236; PF-44 estimated 10). OOE keeps a bit per slot, the held wait's length, and flags a held warp's rewind beat, so FET rewinds those lanes to the beat's PC less that length (AR's revs 163 and 164, FET spec rev 22). With the held warp's decode queue empty there is no younger uop to take the PC from; OOE still sends a beat for the wait's lanes, and since FET's own PC is then exactly past the wait, the beat carries own\_pc, and FET rewinds those lanes from its own PC less the wait's length, ignoring target\_pc, so OOE stores no PC; OOE sends own\_pc exactly when the held warp has no unretired uop, and FET asserts the lanes form one group (OA's rev 226, AR's rev 176, FET spec rev 24). In the first build unguarded arrive and wait complete in OOE without issue (TI-42, barNop), and DEC refuses guarded barriers and wait.phase (TI's rev 283). In the later form, guard lanes for arrive, wait and wait.phase come back on ccv\_rcu\_ooe\_done's branch\_mask (issue AND guard), and wait.phase's per-lane expected phase (ps) on the done's 32-bit aux. Design rule (OA's rev 261, TI-46): OOE may refuse a warp's uops only for a condition that clears without any other warp's progress. A held converged wait broke it under per-warp refusal: once the held warp reaches its decode-queue cap, its refused uops block the shared ccv\_dec\_ooe\_uop slots, and the arrive of a warp still on its way to the barrier never enters (CP-62's four-warp deadlock). The defect is wider than barriers: any per-warp refusal on a shared slot FIFO blocks other warps (AR's rev 229). Adopted (DA, 2026-10-26, DA tab rev 96: "Adopt (b) for TI-46 as recommended."), per-warp decode-queue credits (OA's revs 262 to 268): OOE never refuses a uop for a per-warp reason, and returns a credit for each decode-queue slot a warp frees at rename or loses to a squash; FET predecodes each instruction's exact slot count and picks a warp only while its credits cover it (AR's rev 231). An instruction needing more slots than the warp's share (a chwidth.multi of 7 or more registers, which stays one sibling per register since each widening is a lane op) is picked only from full credits and borrows, its counter going negative (OA's rev 263). Per-warp credits alone still let held warps fill the shared queue (AR's rev 232), so a warp FET marks held-ahead at a converged wait fetches at most r slots past it and never borrows, until OOE's released bit on the credit return (sent when SYU's answer arrives) or a rewind beat for the wait's squash or demotion; liveness requires only CCV\_P\_DECQ > (warps - 1) x r (OA's rev 271), with r = 2. The share, CCV\_P\_DECQ\_WARP\_MAX, counts every slot from FET to rename, so it must cover the credit loop: 6 failed the out-of-order floors (chains and mlp reorder depth), and 7 is the smallest that passes and the best of the passing shares on TI-21's even-stall sweep, where a larger share lets a stalled warp hold more of the queue (TI's revs 240 to 242, OA's revs 271 to 275). The queue stays 13; 16 bought nothing. OOE asserts that no uop is refused for a per-warp reason. Measured, model-only, built at share 7, on the four four-warp barrier kernels against parking at the wait: layernorm -6.3%, cta-reduce -5.0%, gemv 0.0%, sgemm +1.3%; S1 +0.04% against the core before credits (TI's rev 241). The scratch figures DA adopted on (layernorm -13.1%) modelled the credit loop with no channel latency. Parking at FET, with no interface change, lost because it left the cross-warp stall. FET's mark also starts the barrier-demotion timer when the marked uop retires. Formerly, the warp's rename held until `ccv_syu_ooe_rel`. Letting younger non-memory ops proceed would be legal, but a long wait gets demoted anyway, so the gain is limited to short waits and is deferred.

Both holds are warp-local and each has its own stall event.

### Narrow registers and lane sections

Each lane block has four 32-bit operand ports (three sources and merge), and each port is four 8-bit sections (DA's response OI-28). A full-width lane op takes every section, so one issues a cycle. Narrow ops co-issue only in separate sections: two 16-bit ops in separate halves, or four 8-bit ops in separate quarters. That is how obligation 4 (O-40) gets narrow work retiring at 2× and 4×.

**The PRF is four section banks.** Each bank is 192 rows × 256 bits (8 bits × 32 lanes) with its own row decode on every port, so ops in different sections read different rows. A register's physical name is row (8 bits) + position (2 bits). Its width comes from the committed chwidth table, which rename reads; a chwidth change serialises, so the table is stable at rename. A 32-bit register takes a whole row, a 16-bit one an aligned half (position 0 or 2), and an 8-bit one any quarter. A 4-bit register takes a quarter. Every write to it leaves bits \[7:4\] of its section zero, masked at write-back in the lane from the destination's 2-bit width code, so an overflowing add cannot leave a carry there (IS-6). Widening from 4 then needs no clear. 4-bit work therefore retires at 4×; 8× needs nibble sub-sections and is deferred to the perf register (DA's response OI-29). Predicates are unaffected: 32 bits at every width.

**Row ownership** (DA's response OI-29). While any section of a row is live, the row belongs to one tier-1 slot, so narrow registers share rows only within their warp. Floors, ceilings, restore admission and V-31 stay counted in rows, unchanged. Deadlock freedom holds as before, because a register never spans two rows. The free list keeps, per row, an owner (2 bits) and 4 section bits, and a row returns to the global pool when its last section frees. Free rows reach rename only through a candidate buffer of 8 rows, which is the single source for any allocation needing a fresh row (OI-38). A full-width destination takes from its head, up to 4 a cycle. The buffer is refilled by four interleaved banks of 48 rows (row mod 4). Each bank finds the first free row after its own rotating pointer, over the registered free bits minus rows already buffered (about 8 NGD), and appends at most one row a cycle. An empty bank contributes nothing, so no borrow rule is needed. The predicate free list uses the same structure. Restore-allocate draws through the same buffer (OI-41). While a restore is in progress it is the buffer's only consumer, taking up to 4 rows a cycle through rename's ports, and rename stalls for every warp. A side path would miss the rows sitting in the buffer, and A-49's floor guarantees only that the slot's rows are free in the pool, not that they are unbuffered. A whole-row restore of at most 16 GPR rows takes 4 cycles, with the 4 predicates in parallel from their own buffer. The RAT map is sent when both complete, and V-64 bounds it at ceil(rows / 4) + 1 cycles. A narrow one takes its warp's candidate row for the position it needs: an owned row with that position free, else a free row. A background find-first keeps one candidate per warp and position current, off the rename path. A second allocation in the same rename group that wants the same warp and position waits a cycle. V-62 checks ownership.

**Operands in any section: the footprint rule** (DA's response OI-30, revised 2026-10-08). The lanes route bytes within an op's footprint as part of executing it. The in-lane swizzle that wide-footprint ops need (OA-15) serves every lane op, so rename does not have to align operands.

- An op's lane footprint is the union of the sections of every GPR operand it touches (destination, sources and merge source), widened to its unit's aligned minimum (CCV\_FOOT\_MIN: integer 1 section, FP 1, SFU 4; AR-12). FP's minimum of 1 is DA's response IS-7: E4M3, E5M2 and E2M1 run per section at 4×, and FP16 spans two sections by width. Each operand's section widens to its own aligned group and the footprint is their union, so an FP op with operands in S0 and S2 claims all four. A footprint may be non-contiguous, such as {S0, S2}, which leaves S1 and S3 to co-issuers; select needs no change for this (AR-15). Zero-register sources add nothing. The op computes in its destination's sections, and the swizzle brings each source in. A source wider than the operating width contributes its low sections, which is truncation. A narrower one is zero-extended: the swizzle gates the bits above its width to zero, using the width code each operand carries on the issue channel, about 1 NGD on the swizzle's 2. It never passes the row's neighbouring sections, which hold another register (IS-20, AR's rev 149).
- Within its footprint, the op reads each operand from that operand's own section and steers its result to its destination's section. It owns every bank port in its footprint that cycle, so no co-issued op can conflict with it (V-60). The swizzle works within each lane's 32-bit word only. Moving data between lanes still takes an explicit instruction: the warp-collectives (shfl and the rest), which run in RCU (DA, 2026-10-08).
- Mixed-width ops (cvt across widths, mad.lo narrow to wide, packi, unpacki) and narrow SFU ops run full width, as before.
- Placement decides only how many sections an op claims, never correctness. No section moves are inserted. V-63 checks that every operand's sections lie inside the op's footprint.

**Condition.** Met (AR's response OI-30 revised). The swizzle is about 2 NGD, lands in the lane's first execution stage, and must sit after the bypass mux, so bypassed operands get the same byte selection. The path to check in synthesis is lane-local bypass at CCV\_LAT\_LANE\_BYP = 4. If it does not fit, the fallback is narrow: swizzle PRF-read operands only, and have rename mark a bypass-eligible pair whose positions differ as late, so it waits for the PRF read through V-48's late cell. Area is about 4,096 bit-level 4:1 muxes for input and about 1,024 for result steering.

**Placement.** A destination takes the position that keeps the footprint smallest. That is the narrow sources' common position, or the old destination's for a merged op; when the sources disagree, it is the first source's. A narrow destination with no narrow source, such as a load or a movi, takes the warp's **home position**. That is the tier-1 slot index for 8-bit, and the index mod 2 for 16-bit (decided, DA 2026-10-09; OI-34 measured 2.0× at 8 bits and 1.5× at 16 on four warps). A lone warp gets no narrow co-issue, which is accepted for the first build because the common case has several warps unstalled. A compiler-declared position per register is the deferred remedy (OI-35). A misaligned narrow op is still correct, but it claims more sections and so co-issues less. The OI-34 sweep measures how often that happens under each placement rule (OA-14). A destination never takes a third position when its sources disagree, since that widens the footprint for nothing (AR-15). If the chosen position has no candidate row, the destination takes another, which costs only co-issue. A compiler position hint is a safe optimisation under this rule: a wrong hint costs co-issue and nothing else (DA's response AR-15). That simplifies allocation: a rename-group conflict on one warp and position takes the next free position instead of waiting. In RTL (OI-81, OA's rev 252) a group's lanes place independently: a source written earlier in the same group, or by the group renamed the cycle before it (OI-137, #35: that group's names bind in Rename 2 too late for placement's compare inside 25 NGD; cand\_indep\_pend), is not followed, so placement takes the next source or the home position, and a lane whose candidate another lane of the group took goes to a fresh row, so no lane-order chain enters Rename 2. From older groups placement follows sources as above. Like every placement rule this costs co-issue only, never correctness. Candidates are registered, two per slot at its home position only (one section, two sections; 8 in all, OI-82), voided against the last cycles' allocations, and a destination wanting another position takes a fresh row (0.00% on the sweep at the decided placement; their 72 flops carry DA's CG-3 waiver, floors 4 / 9, with the valids clocked on the rows' enable, DA 2026-10-25), and every GPR writer takes a whole row as the go counts it, a narrow one that lands in a candidate returning that row a cycle later. On the OI-34 sweep at the decided placement the cycles are identical.

**chwidth and security at slice granularity.** The rule depends on the direction of the change (IS's response OA-16). A narrowing writes nothing. It renames in place, keeping the same row, the low section or half of the old set, and the new width. The vacated sections free at retire, as an old destination does, so a squash can restore the old mapping. Every widening is a lane op that writes the zero-extended value to every lane, whatever its issue mask: width is warp state, so it is full-mask and unguarded and its implicit source is elided (OA's response CP-42, 2026-10-24). Width is per register per warp and follows the warp's fetch order across PC groups, so a chwidth in a diverged warp is either a race on FET's schedule or a corruption of the waiting lanes' values, whose upper bits a narrow-and-widen destroys. Rule (O-81; DA tab rev 91, 2026-10-24; AR's rev 179, OA's rev 232): a chwidth executes only in a converged warp, and FET's converged mark on ccv\_fet\_dec\_instr (first mark bit, unused on a chwidth) clear raises F-WIDTH at dispatch, or at rename under OA-16. DEC copies the mark to every chwidth.multi sibling. If the new width needs more sections, it writes into a newly allocated slice set, with a footprint covering both, and the old set frees at retire. A widening from 4 to 8 stays in its section but still writes, because a narrowing to 4 bits leaves bits \[7:4\] untouched. The widening write is what clears them. So O-38's clear is that op's zero-extension, activation zeroing is the zero register (zero at every position, A-29), and merge-before-read (A-35) works per section. No section-move op exists.

**Owed elsewhere** (OI-28, OI-32, OI-33).

- Save and restore move whole rows, since rows are warp-private. The map carries, per architectural register, its saved-row index, position and width. Restore allocates the same number of rows and OOE rebuilds its RAT by mapping saved-row index to new row (A-64, A-65, TI-9). Repacking at restore is a PF item.
- The issue channel carries row + position for every register an op names, since operands no longer share one position, plus each operand's width. It has one slot per resource (S0–S3, R and P0–P3, nine in all) in place of four shared slots.
- Each lane needs the in-lane swizzle on every operand port, after the bypass mux, so a bypassed narrow result reaches any section in the footprint. Its cost sits on the lane's operand stage (see Condition above).
- RCU needs one read and one write port per bank for its own results. No move ports are needed.
- Memops need read ports of their own, because an address register is read at 32 bits (O-39). On shared lane ports memory would serialise with ALU work.
- Each bank needs one write port per fixed-latency pipe that can land in it: lane ALU and FP, SFU, load data and RCU. Without them, SFU and ALU results collide in a section, and select would need a write-reservation check.
- ccv\_rcu\_ooe\_done carries one done per fixed-latency pipe that can complete in a cycle: four lane sections at the 7-cycle class, SFU, RCU at 3 and warp-collectives at 5, so rate 7. It is generated as a sum over pipes, matching the bank write ports (TI-9). FP shares the 7-cycle lane class, so FP8 at a minimum of 1 adds no term; an FP latency class of its own would add four done slots and four bank write ports.
- Each operand's width travels as the 2-bit chwidth code (4, 8, 16, 32), from the RAT, so the lane can apply IS-6's 4-bit mask (TI-9).

**The narrow rate for a lone warp (OA-12 to OA-15).** Under the decided defaults, a warp running alone gets little narrow speedup. Its narrow values share one home position, and its memops issue one a cycle. A narrow op in one section also blocks a full-width op that cycle, so unpaired narrow ops cost as much as 32-bit ones.

- **OA-12, move bandwidth — withdrawn.** Under the footprint rule no section moves exist, so moves need no resource, no RCU bank ports and no issue slot. It returns only if AR's timing check sends pure narrow ops back to alignment.
- **OA-13, loads pass older loads (deferred to the perf register, DA 2026-10-09). IS shows that, with no per-access ordering qualifier, a plain load must honour read-read coherence. So same-address loads stay ordered, which needs a load-load check (a CAM over in-flight loads, plus replay), and the OI-34 sweep measured almost no gain. Memops stay in order per warp. As first proposed:** A ready load is blocked only by an older unissued store, fence, atomic or non-relaxed access in its warp. That is one registered bit per MIU entry, off the select loop. A lone warp's narrow loads in different sections can then fill P0–P3 in one cycle. Stores, atomics and fences stay in program order, and since a load never passes a store, no disambiguation is needed. IS confirms the memory model allows it; DA decides, since it loosens a first-build ordering choice.
- **OA-14, rotate the home position at each taken backward branch (withdrawn). The OI-34 sweep found rotation equal to whichever rule it starts from, because a loop-carried value follows its own source and never rotates. The default goes to DA as home = slot index, which gives 2.0× at 8 bits and 1.5× at 16 on four warps. Lone-warp rate is OI-35, where OA proposes a compiler-declared position per register, carried in chwidth. As first proposed:** Everything defined within one loop iteration shares a position, so its ops stay in one section. Successive iterations land in different sections and co-issue across iterations. Under the footprint rule a misplacement no longer costs a move, only a wider footprint, so OA-14 is purely a co-issue heuristic. The counter is a hint, not state (AR's response OA-14): a mispredicted branch costs co-issue and nothing else. It is not checkpointed, and squash, demotion and restore may leave it alone or reset it to 0.
- **OA-15, wide-footprint ops select their narrow operands by position — agreed, and subsumed by the footprint rule** (DA's response OA-15: "We can handle any in-lane move or broadcast as part of the instruction execution").

What these do not change: vadd16 is 14 full-width instructions out of 18, and each takes the whole lane datapath for a cycle. The obligation's own arithmetic, 14 + 4/2 = 16 cycles, is set by that full-width work. The proposals aim only to make a lone warp's four narrow instructions cost two cycles instead of four, as four resident warps already do. The OI-34 sweep decides the defaults: the three placement rules with OA-13 on and off, on vadd16 and AR-14's narrow-to-FP kernel, for one warp and for four, reporting cycles, footprint widening and idle sections.

## Scheduling

OOE owns all scheduling. Fixed latency in RCU and LANE is a contract, so OOE decides at select when every result lands, and RCU never slips after accepting an issue. Memory is the only variable-latency path, and it cancels.

> **Figure, as text** (drawn in the live doc): RS entry lifecycle · 4 states, 1 cancel loop
>
> *An RS entry lives until its sources are confirmed, not until issue.*
>
> - **Waiting**: matrix bits set at rename; up to 5 source producers; per-warp RS cap applies. → *woken* →
> - **Ready**: all producer bits clear; oldest first per class; rotating warp tie-break; memops: sources confirmed. → *selected* →
> - **Issued, speculative**: dependants woken at the producer's latency; entry stays allocated until sources confirm. → *confirmed* →
> - **Freed**: entry returns.
> - Cancel loop, Issued → Waiting: *cancel: a source missed its slot.* The cancel spreads to every dependant in the matrix.
An entry is freed only once every source is confirmed, so a cancelled instruction can reissue from where it sits. An entry with a destination is also held until its own result confirms, because dependants wake through its matrix column; freeing it earlier would hand the column to a new occupant (OI-12). The cost, about 11% at an MIU class of 8, is part of the RS sweep; freeing a load's entry at issue (PF-3) is the later alternative. The highlighted cancel path is the only way back.

### Latency contract

- **Latencies are parameters, never hardcoded.** The scheduler must be functionally correct at any reasonable latency, provided it is configured with the right one.
- **Derived, not hand-set.** Wake latency = base pipeline + repeater stages from `params/links.json` (N\_out + N\_back over the outbound and return links, A-48), generated into `ccv_params_pkg`. A floorplan change cannot silently break scheduling.

  **Declared on the channels.** `ccv_ooe_rcu_issue`, `ccv_rcu_lane_ops`, `ccv_lane_rcu_res`, `ccv_rcu_ooe_done`, `ccv_miu_ooe_cmpl` and `ccv_miu_rcu_data` carry a fixed-latency attribute: the receiver never stalls and returns credit every cycle, checked per channel (A-47). So do ccv\_ooe\_fet\_redirect and ccv\_ooe\_fet\_ckpt\_free, a latency-matched pair (A-58, A-60). Without it, the ordinary credit convention would let RCU slip, or delay L1-hit data past the cycle its dependants read it.
- **Checked.** Each completion channel gets a checker asserting that the actual arrival cycle equals the scheduled one.
- **Contracts** (DA's response OA-5, 2026-10-08): 3 cycles for RCU-only ops; 7 cycles for lane ops, with a 4-cycle lane-local bypass; 7 cycles for an L1 hit, from the cycle MIU holds both memop and address.
- **As applied** (custom-cuda-core `3543276`). The tunable bases are `CCV_LAT_RCU_BASE` = 3, `CCV_LAT_LANE_BASE` = 7 and `CCV_LAT_L1_HIT_BASE` = 7. gen-params derives the contracted values from them and refuses any value that disagrees. Since AR rev 300 (2026-11-05) a crossing costs CCV\_LAT\_HOP + link\_n + bnd\_rx, bnd\_rx 1 for a flopped receiving end, both taken from links.json; the bases stay block-internal, and every OOE wake, cmpl and done contract adds bnd\_rx for each crossing it names (at defaults L1\_WAKE 17, L1\_CMPL 19, done bound 8 with both issue and done ends flopped; today's defaults, after PF-47, RA-43, the zero-cycle cmpl end and AR 368's L1\_ECC, are L1\_WAKE 13 and L1\_CMPL 15, landed at 9682b03a, TI-478). Approved by DA (DA tab 114, 2026-11-06; zero-cycle ends only for performance, and the approval lapses if the LANE 8 / SFU 13 rerun puts the gain at 0.5% S1 or under): OOE's miu\_ooe\_cmpl and hint ends are first kind (C9: +0.444% S1 against about +1.95% flopped, model): OOE registers capture the payloads, enabled by cv and hv; the spec hit bypasses into ooe\_sched and ooe\_rs; the ROB's done lands an edge late; HINT 2 / FILL\_NOTICE 4 stand. The hint is captured raw with no bypass and acts a cycle late, at no S1 cost (C9h, OI-118). The RS bypass is kept, since dropping it costs +0.56% S1. The raw port drives only the capture register, the RS bypass and the wake bypass; the ROB reads the capture (OA 372). DA 114's rerun at LANE 8 / SFU 13 gave C9 +0.370% against +1.581% flopped, a gain of 1.21% over the bar, so the approval stands (model). RCU's lane\_rcu\_res end is zero-cycle too (RA, re:RI-16, 2026-11-06, under DA 114/115; S1 -1.04%), so LANE 7 / SFU 12 are the defaults again once TI applies it, the baseline C9 was priced at; DA 114's LANE 8 / SFU 13 rerun stands as DA wrote it. Every other OOE receiving end is flopped:
  - `CCV_LAT_RCU` = base, since RCU crosses no link.
  - `CCV_LAT_LANE` = base + the repeater stages on `ccv_rcu_lane_ops` and `ccv_lane_rcu_res`, counted from RCU accepting the issue.
  - `CCV_LAT_L1_HIT` = base + the stages on `ccv_miu_dcu_req` and `ccv_dcu_miu_rsp`, counted from MIU accepting the memop.
  - `CCV_LAT_LANE_BYP` = 4, set directly.

  The reference points are confirmed (A-57). OOE scheduling uses two derived load times, both generated so the scheduler never computes them:
  - `CCV_LAT_L1_WAKE` = start + `CCV_LAT_L1_HIT` + `ccv_miu_rcu_data` link − `ccv_ooe_rcu_issue` link. This is when hit data is readable by a dependant, and sets its wake.
  - `CCV_LAT_L1_CMPL` = start + `CCV_LAT_L1_HIT` + `CCV_LAT_L1_ECC` + `ccv_miu_ooe_cmpl` link. This is when OOE learns hit or miss, and sets the cancel shadow. (`CCV_LAT_L1_ECC`, 1, is the SECDED syndrome cycle: AR 368, OA 426.)

  **Start point (A-61, applied 2026-10-03 in custom-cuda-core 0cf039a).** MIU cannot start a load until both the memop and RCU's address on `ccv_rcu_miu_addr` have arrived, and the address path is normally the later one. Counted from OOE's issue, start = max(memop link, issue link + `CCV_LAT_RCU_ADDR` + `ccv_rcu_miu_addr` link). `CCV_LAT_RCU_ADDR` is RCU's issue-to-address time over a new `CCV_LAT_RCU_ADDR_BASE`, and `CCV_LAT_L1_HIT` is measured from the cycle MIU holds both. The parameter grammar gains `max`, so the generator picks the binding path as the floorplan moves. When the address path binds, the issue link cancels out of WAKE.

  **As generated** (A-63). Every link in these formulas is a whole crossing, `CCV_LAT_HOP` + its repeater stages, where `CCV_LAT_HOP` = 2: the valid crosses in half the round trip, and the payload lands a cycle after its valid. Linear latencies such as `CCV_LAT_LANE` fold the fixed part into their base. A max over one crossing and two cannot, and counting stages alone would wake L1-hit dependants 4 cycles early. As applied at custom-cuda-core 2d273c9a (TI-488, OA 439): `CCV_LAT_L1_HIT` = 8, so `CCV_LAT_L1_WAKE` = 14 and `CCV_LAT_L1_CMPL` = 16. Under DA 128, L1\_HIT follows the way-prediction parameter: 8 with it on, 9 with it off (MA-26). WAKE and CMPL follow by derivation, and ooe\_wake takes them from the generated package (OA 444). `CCV_LAT_RCU_ADDR_BASE` = 5 is a placeholder (DA's response OA-5; applied by TI in 3b6c859), which replaced the starting value of 2 and stays tunable for the RCU session.

  `CCV_LAT_LANE_BYP` is lane-local (A-59): the 4-cycle base with no link terms, measured from issue to dependent issue, so the floorplan cannot change it. It applies only to op classes flagged bypassable; dependants of cross-lane ops use the full `CCV_LAT_LANE`. The channel attribute is checked now (V-45). The arrival-cycle checker above needs the issuing block's schedule and is built with it (repo Q-53).

### Register ports

The PRF is a flop array with enough ports for peak issue: 16 reads at issue (4 × 3 sources plus old destination) and 8 writes (4 lane results, 4 load returns). A masked load's copy-only op uses a lane write slot. Select checks neither read ports nor write-back slots. This closes Q-51: there is no port grant on `ccv_ooe_rcu_issue`, and a later SRAM PRF would be an interface change (A-28). The area consequence is flagged for the RCU session, along with +128 wires per lane instance on `ccv_rcu_lane_ops` for the carried merge value.

### Reservation stations

45 entries, unified, split by class: 30 RCU-bound and 15 MIU-bound, shared across warps with a per-warp occupancy cap. The cap stops a warp stalled on a miss from filling the RS before demotion fires.

The starting point of 30 came from about 5 cycles of wait at 4 exec plus 2 AGU instructions per cycle, then ×1.5 because entries are now held until confirmation. A knee-finding sweep sets the final number.

The sweep has a hard ceiling to be checked against: a paper estimate of how many entries, with up to 6 producers each and 4 timed wakes per cycle, fit in 25 NGD including select. If the knee lands above that ceiling, the fix is a clustered scheduler, not a bigger RS.

### Scheduling attributes

OOE never decodes `opcode`, whose encoding is preliminary and expected to churn. DEC delivers each uop's scheduling attributes already decoded, in a `sched_attr` field on `ccv_dec_ooe_uop` beside `uop_class` (A-66). About 13 bits, provisional: RS class (1), executes in lane or RCU (1), cross-lane (1), writes GPR (1), writes predicate (1), memory kind load/store/atomic/fence (2), branch (1), serialising none/`chwidth`/barrier/spare (2), and latency class (3). These drive RS class, the early or late column, merge and rename decisions, serialisation and wake timing. DEC owns the opcode-to-attribute table, fed by the LANE and RCU op-class list.

The encoding is confirmed as applied, MSB first: `rs_miu`, `exec_rcu`, `cross_lane`, `writes_gpr`, `writes_pred`, `mem_kind`\[2\], `branch`, `serial`\[2\], `lat_class`\[3\]. `mem_kind` is don't-care unless `rs_miu` is set. `lat_class` codes are 0 RCU, 1 lane, 2 L1-contracted load and 3 on completion. Code 4 is SFU (CCV\_LAT\_SFU = 12) and 5 is warp-collective (CCV\_LAT\_COLLECTIVE = 5), both placeholders until a LANE or RCU session confirms them; 6 and 7 are spare. A further field, bypass\_group (3 bits), picks the row and column of the bypass table (OI-16).

The memop's `mem_op`, `space` and `ordering` also come from DEC, on `ccv_dec_ooe_uop` (A-68). OOE copies them to `ccv_ooe_miu_memop` unexamined, so opcode decoding lives only in DEC. The one exception is `mem_op` 0xF, which OOE generates itself for bulk discard; DEC never emits it. Credits (MA-5, AR rev 345 as OA 412 takes it, AR rev 347): each slot of ccv\_ooe\_miu\_memop holds 10 credits, each a share of MIU's one 40-entry memop queue, returned at the entry's completion; a bulk discard's returns on take. OOE sends a memop on the lowest slot of its footprint that holds a credit, not always its lead pipe's, so a 32-bit memop can use all 40 entries. Its lead, its RCU issue slot and its address on ccv\_rcu\_miu\_addr stay on the lead pipe, and MIU pairs the two by arrival cycle and lead pipe. The grant request gains (footprint & credit\_held) != 0, from OOE's own flops, and the slot is chosen in the payload cycle; ooe\_select's worst path is unchanged (OI-139, RTL: flop to flop 26.58, res 28.86). A memop with no credit in its footprint waits in its RS entry, as for a busy pipe. No deadlock: every queued memop completes without OOE (OA 409). Early no-hit (OA 410, MA): MIU flags on ccv\_miu\_ooe\_cmpl\_hint's no\_hit, with its payload at the memop's issue (I) + CCV\_LAT\_L1\_NOHIT, derived from the address's arrival at MIU (H) + A2 + the launch flop + the hint's crossing (AR 354, MA rev 56; 9 at PF-47's RCU\_ADDR\_BASE 1, 13 at base 5), and valid a cycle earlier, a global load that has lost the L1-hit contract on its address alone (lane-group rule, page split, TLB miss, bank conflict); OOE needs the payload by I + CCV\_LAT\_L1\_WAKE − 2 (require CCV\_LAT\_L1\_NOHIT + 2 <= CCV\_LAT\_L1\_WAKE; OA 416, measured in the model: at L1\_WAKE − 1 the dependants replay), so OOE's clear of its speculative wake lands before the wake at I + CCV\_LAT\_L1\_WAKE (13 at PF-47, 17 at base 5), and its dependants wait for the completion. It is advice, never a promise: a missing no-hit costs the 2-cycle cancel shadow, a wrong one a cycle of the dependants' wake. In RTL (OA 413, OI-144), each slot's counter is a stage-04 register, A = count − last cycle's departures + this cycle's returns, and the flag select reads beside ready is a stage-03 register set to A ≥ 2, or A = 1 with the flag clear, so the flag covers a grant made the same cycle that A does not yet count; departures OR rather than add, since co-issued memops have disjoint footprints (V-60) and a discard cycle keeps memops off P0. SECDED (DA rev 124, AR 368, OA 424 and 426): the data reaches RCU at L1\_HIT as before, and the completion follows CCV\_LAT\_L1\_ECC (1) cycles later, after the syndrome. A non-zero syndrome withholds the completion, so the load is a miss to OOE: its dependants, woken at L1\_WAKE, replay through the ordinary miss path, and the corrected data arrives later on the miss path. L1\_WAKE and L1\_NOHIT do not move.

### Wakeup: dependency matrix

A 45 × 45 matrix of three-bit cells (A-62, A-73, OI-16). Each cell holds a dependency bit and a 2-bit **wake select**, both set at rename, for up to 6 producers per uop. Every producer broadcasts four wake signals, and a cell is satisfied by the one its select names. An entry is ready when every cell in its row is satisfied, so wakeup is a 45-input AND with no tag compares.

- **Lane producers** raise their four wakes at the fastest bypass point, `CCV_LAT_LANE_BYP` (4), plus a penalty of 0, 2 or 3, and at the PRF read, `CCV_LAT_LANE` (7). Penalties are capped at the PRF read, so with today's values 4 + 3 lands on 7 and only three wakes are distinct. The hardware keeps four, since the penalties are tunable.
- **Single-time producers** (RCU-only ops, warp-collective ops, loads) raise all four together.
- **SFU producers** raise all four at `CCV_LAT_SFU` until an SFU fastest bypass point is defined (OA's response OI-16 proposes `CCV_LAT_SFU_BYP`).
- **Choosing the wake.** At rename, the select comes from `byp[producer group][consumer group]` in the table below, using each op's `bypass_group` from `sched_attr`. The late cases of V-48 always take the PRF read: a consumer that executes in RCU; a value RCU sends to MIU as an address or store data; a lane-produced predicate used as guard or `pred_data`; and any dependant of a cross-lane producer. A consumer that uses one producer in two ways takes the later wake.

Penalty in cycles after the producer's fastest bypass point (DA's responses OA-4, 2026-10-08). P is the PRF read; — marks single-time producers, which have one wake time.

| Producer \\ consumer | Integer | FP | SFU | Address calc | Warp-collective | Predicate |
| --- | --- | --- | --- | --- | --- | --- |
| Integer | 0 | 2 | 3 | P | P | P |
| FP | 2 | 0 | 3 | P | P | P |
| SFU | 3 | 3 | 0 | P | P | P |
| Address calc (loads) | — | — | — | — | — | — |
| Warp-collective | — | — | — | — | — | — |
| Predicate (RCU logic) | — | — | — | — | — | — |

The table is `CCV_P_BYP_GROUPS` (8) square, with two spare groups. `bypass_group` is 3 bits in `sched_attr`. Op-class membership is OI's mapping in DA's responses OA-4.

Bypass eligibility belongs to the pair, not the producer, because one producer often has both kinds of dependant: an `add` feeding another `add` and a store address is ordinary loop address arithmetic. Two columns per producer (a 90-input AND) would have added a logic level to the ready path, and a per-consumer hold would have delayed every predicate-guarded op by a fixed 3 cycles. A per-cell select avoids both: it folds into the gate that already combines dependency and wake, so the AND stays at 45 inputs. The cost is storage, about 6,100 flops at 3 bits a cell, and broadcasting four wake vectors. The timing is in the scheduler timing estimate below (OA-1).

A CAM would have needed 30 entries × 5 tags × 4 broadcasts, about 600 8-bit comparators for the RCU class alone, against a 25-NGD budget. The matrix also makes cancellation cheap: poison travels down the same columns.

### Select

Oldest first, one pick per resource (DA's response OI-31). Each RS entry carries a footprint. Its lane-section part is the union of its operands' sections, widened to its unit's aligned minimum (see Operands in any section). The unit minimum is CCV\_FOOT\_MIN\[bypass\_group\]: integer 1, FP 1 (DA's response IS-7), SFU 4 (AR-12). The lane-section part is all four sections for a mixed-width op, and none for RCU-only ops and memops. To that it adds R for an RCU-unit op (predicate logic, movi, branches, warp-collectives). A memop's footprint is instead the MIU pipes at its data position: all four at 32 bits, its half at 16, and its quarter at 8 (OI-33). Each resource (S0–S3, R, and the four MIU pipes P0–P3, nine resources in all) has its own one-grant pick over its class's age matrix: 30 × 30 for lane and RCU entries, 15 × 15 for MIU. The pick is the oldest ready entry whose footprint includes that resource. An entry issues only if it wins every resource in its footprint. Each resource has one winner, so co-issued footprints are disjoint by construction (V-60), and the oldest ready entry always issues (V-12). A section whose winner lost elsewhere does not idle (IS-9). In parallel with its main pick, each section picks its oldest ready op whose footprint is that section alone. When a section's main winner lost elsewhere, the section grants that fallback instead. The fallbacks never overlap one another, so V-60 holds, and the oldest ready entry still wins all its resources, so V-12 holds. ooe\_select synthesises at 24.3 NGD with it, against 19.5 without (OI, 2026-10-20). The cost is the 30-wide reduction of whether a section's winner issued, which sits after the issue AND. Measured at four warps: alu8 665 to 589 cycles (2.05× to 2.40×), and alu16 unchanged at 823 (1.59×). A per-half fallback, which would bring 16 bits to 1.90×, synthesises at 26.8 NGD and doesn't fit. It is PF-38, built and checked, and needs a section's fall-through known before the issue AND. Age across warps has no global meaning, so warps are peers and a per-cycle rotating warp priority breaks ties. This is the arbitration policy for Q-4. Across classes the order is bulk discard, then the MIU class, then RCU (OI-15). Memops issue in program order per warp, a conservative first-build choice. A memop requests pipes only while it is its warp's oldest unissued memop, so a warp issues at most one memop a cycle, and narrow memory co-issues across warps (OI-33). A masked load depends on its copy-only op and issues at least a cycle after it. The copy's latency + 1 ≤ CCV\_LAT\_L1\_WAKE (V-61), so its write lands first and consumers track only the load. An L1-hit load's data lands in RCU in its dependant's own arrival cycle A, so a consumer that reads the PRF in A needs a forward: since 2026-11-04 RCU's R unit reads R0/R1 in A straight from the payload's phys\_src0/1 (no lead fields; budgets RCU input 18, OOE output 7, OOE driving them from the issue register), with the MIU forward as a bank-level write-through, so R-slot consumers keep CCV\_LAT\_L1\_WAKE and OOE's wakes are unchanged (RA-39, OI-115; OA revs 328, 329, 336; RA's spec figures, about 19.5 NGD into the read flops). Issue's register timing (OA rev 343): the grant register G holds the grants at t. At t+1 the issue register I holds each slot's valid and its lead slice, read exactly from ooe\_rs's payload store through G. At t+2 a second register holds the rest of the payload, read through a one-cycle-late copy of G. The payload lands a cycle after its valid, as CCV\_LAT\_HOP and every wake formula already assume, so no wake moves, and no lead logic sits in select. Under DA's interface flop (RI-11, DA 2026-11-05), OOE's side of the channel is these registers, and no NGD is split across the boundary. The ooe\_rcu\_issue end is zero-cycle (J11; RA approved under DA 115 at RA rev 113; OA revs 387-391; TI's schema row to follow). RCU takes these fields at A-1 from the lead slice, read through the exact grant. Moved out of the payload: lead\_guard\_pred and lead\_guard\_used on every slot, with phys\_pred\_guard leaving the payload; R's phys\_src0/1; and lead\_rpsrc, all of R's imm (RA rev 114). Copied, with the payload kept: the opcode on every slot (never class bits, A-66); on every slot the destination and write fields, done\_row, cont and pred\_neg; and on S0-S3 phys\_old\_dst, old\_dst\_pos, src\_pos and phys\_src (32 bits). That is about 416 copy flops in the issue register, all gated on iss\_en. C\_RECONV, a hint with no effect, issues nowhere: DEC marks it serial 5 and OOE completes it at allocation, as it does exit and a dispatch fault (OA rev 393). Register-form pmov (Format K 63) is not elided at rename. It is renamed and issued on R as predicate logic (imm\_kind 1, ps1 = ps0), and RCU computes pd = ps0 ^ neg0, merged on the issue mask. Elision needs a reference count on physical predicates and is valid only for a full-mask, unguarded, unnegated move. The compiler emits none (it copies with por), so elision waits for a priced row (OA rev 396). No cycle is added and select is unchanged. Measured on the RTL ooe\_rs unit at lead widths up to 111: gnt\_cq01h in at most 10.2 of 12, flop-to-flop at most 27.4 under its 29.4 cap, out 0.

### Confirmation and transitive cancel

Every wake is speculative until the producer's result is confirmed. When a result misses its scheduled slot, OOE cancels that producer's dependants and everything woken behind them, transitively through the matrix. Cancelled entries return to Waiting.

**One level and one hop a cycle** (OI-42, as built in ooe\_confirm at 8.6 NGD).

- **Cancel.** Each cycle, every issued, unconfirmed entry that depends on a producer that is not issued, or that has missed and still awaits its refill, returns to Waiting (OI-50). The rule is a level, evaluated every cycle from flops: the issued bits, the dependency matrix, and msd, wake's missed flag. msd is set at the miss edge and cleared by the load's completion. There is no replay register. A replay reaches the next level only through the edge, so cancel still moves one level a cycle. The miss is wake's flop (FMISS), because it is cmpl's next state (A-54). So the first hop lands the cycle after the miss is found. The rule is a level, not a pulse, because select reads a registered ready: a dependant can be granted the cycle after its producer's lines drop, and a pulse that had already passed would never replay it (OA-17). Correctness therefore does not depend on the hop's phase. V-59 bounds wasted issue only.
- **Confirm.** An issued entry confirms when it has no dependency bit left and it either writes nothing or its timer's **fin** output says its result is final: issued, the full-latency wake raised, and no L1 check pending. A confirmed entry is freed and its column cleared, so a consumer of an entry confirmed this cycle confirms from the next. Confirmation never chains within a cycle. A cancelled producer never confirms, so its column bit stays set, and no consumer can confirm past it.
- **Cost.** No S1 kernel moves a cycle in either mode. The old model's chain never went past one level outside the negative controls.

**Miss detection (A-46).** The L1 outcome is the contract, and nothing beyond it. An L1 hit completes on `ccv_miu_ooe_cmpl` at exactly the contracted cycle, and its data lands on ccv\_miu\_rcu\_data at the contracted cycle too, since dependants woken at hit latency read it. No completion at that cycle is the miss indication, so a load still has exactly one completion. Past L1 (MLC and beyond) no latency is relied on: after a miss, dependants wake when the data is readable at RCU: the completion's arrival plus max(0, data crossing − completion crossing − issue crossing + 1), generated beside CCV\_LAT\_L1\_WAKE (OI-13). That wake is driven by the completion's arrival, not a timer, so it reaches the ready stage a cycle later than a timed wake. CCV\_LAT\_L1\_MISS\_WAKE is defined from completion arrival to the dependant's earliest select and includes that cycle, so the scheduler never adds it (OI-26). Scratchpad loads, with variable bank-conflict latency, and atomics never wake speculatively. The mechanism is general, so any future variable-latency source can cancel the same way.

> **Figure, as text** (drawn in the live doc): Load-miss cancel · transitive poison through the dependency matrix
>
> *A miss poisons everything woken from the load, transitively.*
>
> 1. Load issues to MIU.
> 2. Wake dependants at L1-hit latency.
> 3. Dependants issue speculatively.
> 4. MIU cmpl: miss?
>    - *No* → sources confirmed, RS entries freed.
>    - *Yes* → poison the load's column.
> 5. **Poisoned entries poison their columns**, repeating until there is no new poison.
> 6. Entries stay in RS until the fill, then *reissue* (back to step 3).
Direct-only replay was rejected because it is not correct: a grandchild of an RCU-only dependant can issue before the miss reaches OOE, and would read poisoned data. Because RS entries are held until their sources confirm, every poisoned instruction is still in the RS and simply returns to Waiting.

An early hit/miss indication from MIU is therefore not needed for correctness. It would still shrink the cancel shadow, so it is worth raising in the MIU session as a performance item.

### Memory operations

A memop issues only once its address sources are confirmed. A poisoned address would start work MIU cannot recall (a TLB walk, an MLC miss, a fault on a garbage address), so there is no cancel path into MIU. The cost is a few cycles on dependent address chains, which GPU code rarely has.

The cost is measured by a counterfactual event: a memop was ready except for an unconfirmed address source, *and* an MIU slot of its class went unused that cycle. At retire, the event records whether those sources confirmed without a cancel. A histogram of hold cycles per memop shows where the cost concentrates.

### Atomics: read, lane op, write (AR-21)

An atomic executes its operation in the lanes (DA's response AR-21: no FP arithmetic outside the LANE blocks). OOE splits it at rename into three RS entries under the ISA's single ROB entry and rob\_tag, and runs them as one pass per set of distinct addresses. MIU holds the line exclusive (SPM holds the bank entry, for shared memory) from each pass's read until that pass's write. atom.add.f32 (O-76, DA 2026-10-23) is a simple RMW like the integer ones. Its A2 is an FP add in LANE, so DEC gives A2 the FP add's class and latency, and its footprint is the full row of 32-bit data. Same-address lanes add in ascending lane order, each rounded separately, by MIU's one-lane-per-address passes. OOE examines nothing new. An indexed CAS (rbase, rindex, rs\_cmp, rs\_swap; O-72, adopted by DA under IS-21, 2026-10-23) reaches OOE as two decode-queue slots bound to one ROB entry. The go takes the pair as one admission unit, never split (OI-84 (a), OA's revs 264 and 276; built with no added register, take 11.3 NGD, ooe\_go 22.8 flop to flop, +360 flops of registered unit bits, 1,314 in all): its two slots take adjacent lanes, one candidate of weight two in the ranks, so no cut splits a pair and the rotation's first warp always gets its pair at ranks 0 and 1. OI-79 (b) (OA's revs 239 and 244), consecutive rounds with the take stopping before a pair the R cut would split, is withdrawn: the cut split earlier pairs, and with as many warps holding heads as lanes, warps whose heads were all pairs never took (OI's rev 222). Measured, model-only, on random atomics at four warps: (a) +0.7% cycles against single-slot RMWs; the fallback (b'), the rotation's first warp taking its prefix first, +2.8%, which would go to DA. A four-warp test with every warp's heads atomic pairs deadlocks under the withdrawn rounds form, its control. Rename's per-cycle ports hold across warps because a uop needing k rows of any RS class, or k names, occupies k decode-queue slots: DEC emits a single-slot RMW atomic as a pair too, each slot carrying at most one row per class and one name, so heads equal rows and ooe\_go's head-unit cut is exact (OI-80 (d), DA 2026-10-25: "I agree with both recommendations"; −0.02% on random atomics at four warps, +0.17 decode-queue entries a cycle). The first slot becomes A1 (rbase, rindex) and the second A2 (T, rs\_cmp, rs\_swap). A3 reuses A1's address, which MIU holds across the line hold, so it names no address source. The second slot allocates no ROB entry or checkpoint, and no RS entry holds more than three sources (AR's rev 156 and 157, OA's rev 189). st.pred does not take this path. O-63's bit-masked write (IS-18) is merged in MIU's post-commit store drain (AR's rev 132), so OOE issues st.pred as a plain store, speculatively, with its active mask on ccv\_ooe\_miu\_memop as for any store.

| Step | RS class | What it does | Wakes |
| --- | --- | --- | --- |
| A1, read | MIU | Exclusive read of the old values for this pass's lanes, into T. mem\_op is atomic-read, which OOE generates and DEC never emits | A2, on A1's completion, never speculatively (A-46) |
| A2, operate | lane | The RMW operation on T and the operands, into N. Its opcode comes from DEC's table for the atomic, and OOE passes it through unexamined. It computes on every active lane, and only the pass's lanes are stored | A3, at lane latency |
| A3, write | MIU | Writes N for the pass's lanes and releases the hold. mem\_op is atomic-write, generated by OOE. The address is the one MIU kept from A1. A3 is the one memop that takes no credit (OA 521, AR 436, MA-40). Without that exception, loads spinning on the held lock line could fill the MQ and deadlock the hold. Select's grant is req & (credit > 0 \| a3), where a3 is the RS entry's own atomic-write flop, and A3 does not decrement the counter. MIU lands A3 in A1's kept entry by rob\_tag and returns that one credit to A1's slot at A3's completion | the atomic's consumers, on the final pass's completion |

- **Registers.** T is rd's new physical register for atom and cas, which return the old value, and a temporary for red. N is always a temporary. Both are allocated at rename, so an atomic takes two rows, and both free by the usual rules: N at retire. A masked or guarded atomic that writes rd gets the existing copy-only op for T's inactive lanes (A-38).
- **Issue at the ROB head.** A1 issues only when the atomic is its warp's oldest unretired instruction and its sources are confirmed (V-17). So no older branch can squash an atomic that holds a line, and squash never meets a hold. Younger non-memory ops of the warp still issue around it. Its younger memops wait anyway, since memops stay in order per warp.
- **Passes.** MIU splits the active lanes into passes with at most one lane per address, in ascending lane order (AR-21 (3)), and keeps the lanes still to do. A pass spans several lines, so two passes could each hold one line and wait on the other's. A pass therefore never waits while holding (AR): a lane whose line is unavailable defers to a later pass, together with its address's later lanes, which keeps ascending order per address. A pass that can take no line waits holding nothing. Each pass completes at least one lane, so the bound stays at 32 passes. A3's completion carries a `more` bit. If it is set, OOE returns A1, A2 and A3 to Waiting and issues them again. Each pass writes only its own lanes of T, so after the last pass T holds every lane's old value, as the ascending-lane rule requires. Consumers of T name A3 as their producer, so they wake once, on the final completion.
- **Faults.** MIU checks every active lane's address (translation and permission) at the first pass's read, before it takes any hold or makes any write. A fault completes A1 with the fault, with no hold, and the ROB entry faults at the head as usual, so the instruction is restartable.
- **Demotion and kill.** No demotion trigger is taken while the head is an atomic in progress. The atomic runs to its last pass first, because a resumed atomic would apply its finished passes twice. A kill lets the pass in flight finish its A2 and A3, so the line is released, and starts no further pass. The kill is acknowledged after that A3's completion, under the existing rule that a kill waits for outstanding memops.
- **Cost.** One atomic in flight per warp, at the head. A pass is a read, a lane op and a write, about 30 cycles, so a 32-way same-address atomic takes about a thousand. CP's histogram kernel measures it (IS-14), with events for hold cycles and passes per atomic. A2 has no select priority. It is normally among the oldest entries of its class, because the atomic was allocated before everything behind its head. If the hold-cycle histogram shows contention, a priority bit is the remedy.
- **red.** red is the same three steps without a return value, under AR's proposed rule (red follows atom's serial order) once IS rules. A tree combine is PF-34's.

### Scheduler timing estimate (OA-1)

This is a paper estimate against the 25 NGD stage budget (TI-3). It counts one NGD as one fanout-of-4 gate stage, takes 3 NGD for flop clock-to-Q plus setup, and adds wire as NGD in proportion to the number of rows crossed. It is good to about ±15%. Synthesis by the OI track replaces it. **Revised 2026-10-08 for the sectioned select** (DA's response OI-31). The first version costed 4 full-width lane grants a cycle, which the lanes never take (DA's response OI-28).

The loop is split into three stages: **ready**, **select** and **payload read**. Splitting ready from select costs no IPC, because every wake is scheduled in advance. A producer's timer starts when it is granted and raises its wake one cycle early, so the dependant's ready bit is in a flop when its select cycle begins. The only true one-cycle loop is grant to "don't pick this entry again". That is one AND, with each entry's issued flop masking its ready bit at the select input. The split costs nothing on a rise, but a drop reaches select a cycle late (OI-51). After a stop or a miss, an entry can be granted on its producer's withdrawn wake. It issues once and is replayed the next cycle by the level rule (V-67, OA-17). The model selects on a registered ready too, so the sweep counts these grants and the benches stay cycle-exact.

| Stage | Contents (NGD) | Total | Margin |
| --- | --- | --- | --- |
| Ready, 45 rows | flop 3.0 · four-wake broadcast 3.0 · cell select and dependency gate 3.5 · 45-input AND 5.6 · row wire 1.0 | 16.1 | 8.9 |
| Select, one pick per resource, 30 entries (S0–S3, R) | flop 3.0 · request broadcast 3.0 · issued mask 1.0 · age AND 1.0 · OR of the 29 older requests 5.6 · win 1.0 · footprint AND 1.5 · grant out 1.5 | 17.6 | 7.4 |
| Select, one pick per MIU pipe, 15 entries (P0–P3) | flop 3.0 · request broadcast 2.5 · issued mask 1.0 · age AND 1.0 · OR of the 14 older requests 4.2 · win 1.0 · footprint AND 1.5 · grant out 1.5 | 15.7 | 9.3 |
| Payload read, 30 entries | flop 3.0 · grant fanout 3.0 · 30:1 mux 6.0 · wire 1.5 | 13.5 | 11.5 |
| Withdrawn: 30 entries, 4 shared grants | the same, with the count saturating at 4, 5 levels 15.0 | 26.0 | −1.0 |

**Findings**

- **Ready fits easily.** The four wake vectors and the 3-bit cells (A-62, A-73, OA-4) cost about 1 NGD over a single-wake matrix, because the 2-bit select decode runs in parallel with the broadcast. Wake generation is registered timers, off this path.
- **The per-resource pick fits with 7.4 NGD to spare.** It needs no count of older grants, only an OR of older requests, and the footprint check is one gate. It keeps oldest-first across warps.
- **Withdrawn: the 4-shared-grant select (26.0 NGD) and the banking that answered it** (DA's response OI-31). The lanes take one full-width op a cycle, or narrow ops in disjoint sections (OI-28), so four shared grants were never needed.
- **Cancel needs no single-cycle closure.** Transitive cancel moves one hop per cycle, after that cycle's misses, and confirmation moves one level per cycle (OI-42). A dependant issued at cycle t raises its own earliest wake at t + 2 (minimum latency 3, one cycle early), and its cancel lands by then. V-59 holds this as an elaboration check. Since OI-50 it bounds wasted issue, not correctness. ooe\_confirm measured 8.6 NGD in 6 levels at 45 entries.
- **The shortest wake still has its cycle.** With the 3-cycle RCU latency, a producer granted at t loads its timer at the end of t, counts in t + 1, drives its wake in t + 2, and its dependant is selected in t + 3. Any minimum latency of 2 or more works. A 1-cycle producer would need a direct grant-to-ready path, which this design does not build.

**Scaling and the RS ceiling for OA-7**

| Rows (total RS) | Ready (NGD) | Dependency storage (flops) |
| --- | --- | --- |
| 45 | 16.1 | 6,100 |
| 64 | 16.9 | 12,300 |
| 96 | 19.8 | 27,600 |
| 128 | 21.2 | 49,200 |

Neither ready nor select limits the size now: the per-resource pick is 18.7 NGD at 64 entries and 21.2 at 96. The RS sweep (OA-7) is to be redone against sectioned lanes, because the 30/15 split was sized for four full-width lane ops a cycle (OI-34). The total should stay at 96 rows or fewer, which keeps ready margin at 5 NGD or more and the matrix under about 28,000 flops. Past that, the next step is a clustered scheduler, which is an architecture change.

**Risk handed to the OI track: rename.** Rename makes 24 producer lookups per cycle (4 uops × up to 6 sources) into the physical-register-to-RS map, which is now indexed by row and position: 768 entries. It then overrides those lookups with dependencies inside the rename group, indexes the bypass table, and writes 45-row cell columns. Estimate: lookup mux 10.8 · fanout 3.0 · in-group override 1.5 · bypass table 2.5 · cell write decode 3.0 · flop 3.0, about 24 NGD. Rename also reads the chwidth table, places operands and computes each op's footprint (see Narrow registers and lane sections). So rename is three stages: RAT read with chwidth lookup and placement, producer lookup, and matrix write. The extra stages add front-end cycles, not wake-loop cycles.

**Producer lookup, as built (OI-66, 2026-10-21). **This replaces the physical-register-to-RS map above. ooe\_prodmap keeps, per RS entry, the GPR and predicate names its occupant produces, written a cycle after Rename 3 from ooe\_rs's registered grant. A source's producers are the valid entries naming it, found by comparing the name with all 45. That gives the row bits directly. It is exact on free and reuse by construction, so nothing is cleared and no enable comes from an input. Measured: 6.4 NGD for 16 GPR lookups and 5.5 for predicates, against 10.8 plus a decode, and about 900 flops instead of 11,700. Entries allocated at the last edge are masked, and that group's producers come from the grant. An assertion holds that no name matches two valid entries.

## Retire, squash and recovery

Four per-warp ROBs of 32 entries retire in order, up to 2 per warp per cycle. Every recovery — mispredict, demotion, and fault via RAU's kill — is contiguous in ROB order.

### Branch prediction boundary

Prediction lives in FET, next to the PC and its update logic, and starts uniform-only. Divergent prediction comes later. OOE's part is verification: compare RCU's resolved taken mask against the prediction, which arrives as a 1-bit pred\_taken per slot from FET through DEC (A-42) and, on a mismatch, squash and redirect. OOE redirects only on a mispredict, so `ccv_ooe_fet_redirect` at rate 1 is a deliberate serialisation (A-6). Resolution timing (OI-86/OI-88, DA 2026-10-31: "I agree with your recommendation for OI-86/88"). RCU drives a branch lead (lead\_br\_taken and lead\_br\_mask, 33 flops, RCU spec rev 20) on ccv\_rcu\_ooe\_done one cycle ahead of a branch's or call's done, untagged, paired with the next cycle's RCU-slot payload. Rets have no lead and resolve a cycle after their done, so a branch or call is held off the RCU the cycle after a ret is selected. The held op still requests; a grant the pick makes to it is cancelled after the pick, and its slot goes unused that cycle (OA rev 320, ret\_hold 2: 1.25 lost slots per kilo-op on a ret-heavy mix, none on the kernels, model-only). That keeps the hold out of the request cone, for ooe\_sched's fanout. No cycle carries two resolutions (OA's rev 293; taken in rev 294 at S1 +0.03%, coremark32 +0.01%, coremark128 -0.30%, model-only). While a squash leaves held entries, the ROB reads 0 room in the squash's cycle (squash\_held\_room\_lag 1, audit 0). Every op of R's CCV\_LAT\_RCU class completes on the fixed slot CCV\_DONE\_SLOT\_RCU (OI-93), so ooe\_rob resolves a branch or call at R with no resolve lag. The squash acts at R + 1 (squash\_act\_lag 1, audit +1.2%, model-only). The rejected form, resolve\_lag 1, cost S1 +0.8% and the audit +3.1% with squash\_act\_lag 1.

> **Figure, as text** (drawn in the live doc): Branch mispredict recovery · 1 decision, 5 effects
>
> *A mispredict squashes every younger entry, in ROB order.*
>
> - **Branch resolves**: RCU reports the taken mask. → *matches prediction?*
>   - *Yes* → **Continue**: no redirect.
>   - *No* → **Squash** every entry younger than the branch in that warp's ROB, with five effects:
>     - RAT and free lists: restore checkpoint, free regs.
>     - Reservation stations: remove younger entries.
>     - Outstanding memops: keep regs until MIU completes.
>     - FET (another block): restore checkpoint, apply mask.
>     - MIU (another block): bulk discard younger stores.
The two shaded effects are the only ones that leave OOE. FET owns the checkpoint, so OOE only names it.

### Why squash is contiguous

Stream-tagged squash was dropped. It would have had two problems:

- **Tag exhaustion.** Every split at a divergent branch mints new tags, a tag frees only when its last ROB entry retires, and a finite pool would have to stall fetch.
- **Lineage.** Squashing group A must also kill its split children and anything A merged into. A merged group has two parents, so the test becomes a graph query.

The implicit old-destination source makes it worse: every masked write reads the previous writer of that register, often from another PC group, so a partial squash would leave stale merge inputs behind. Over-squash in ROB order avoids all of it. Correct work from other PC groups is discarded and refetched; greedy min-PC switching keeps same-stream runs long, which limits that waste.

### Branch checkpoints

FET holds 4 checkpoints per warp, one per unresolved branch. Each captures every PC group's PC and lane mask at that branch. The branch uop carries its `checkpoint_id` from FET through DEC to OOE. On a mispredict, OOE sends the checkpoint ID, the true taken mask and the target PC; FET restores the checkpoint and applies the outcome. Running out of checkpoints stalls that warp's fetch and has its own event.

OOE restores its own RAT from the checkpoint with the same ID in the same cycle, so front-end and rename state recover together. Registers allocated by squashed entries return to the free lists, except those held for outstanding memops.

**Lane mask and fetch epoch arrive with the uop.** OOE learns a uop's PC-group mask from FET, through DEC, on `ccv_dec_ooe_uop` (A-69): it needs the mask at rename for merge elision and at issue for `issue_mask`, and FET knows it at fetch. Each uop also carries a 3-bit `fetch_epoch` (A-70). OOE keeps a current epoch per warp and advances it on every redirect, demotion and kill, then drops any arriving uop whose epoch does not match. That is how wrong-path uops still in the channels, in DEC or in the decode queue are discarded after a redirect. Three bits are needed because up to 4 out-of-order redirects plus a demotion or kill can land within one flight from FET to OOE. OOE owns the epoch (A-74): it tells FET of every change on ccv\_ooe\_fet\_redirect, with an epoch\_only bit for demotion and kill. Both sides keep it per warp\_id and never reset it at launch, and OOE acks a kill, or sends ccv\_ooe\_rau\_drained for a demotion, only once its notice has landed in FET, so neither a relaunch nor a restore can be fetched under the old epoch.

**Replayable faults need no stream tags (IS-4).** Each ROB entry keeps its PC and group mask. Replaying a faulted memory instruction is then a squash to it in ROB order, with each PC group resuming at its oldest unretired entry, the same mechanism as the demotion resume PC. Nothing younger has retired and stores commit only at retire, so re-executing other groups' unretired work is harmless.

**Checkpoint release (A-56, repo Q-52), resolved 2026-10-02.** Found while applying the change set: OOE told FET about resolutions only on a mispredict, so a correctly predicted branch never freed its checkpoint in FET. Branches resolve out of order, so FET cannot infer frees from a count. OOE now sends `ccv_ooe_fet_ckpt_free`, a rate-1, fixed-latency channel carrying a 16-bit bitmap each cycle (`CCV_P_TIER1` × `CCV_P_BR_CKPTS`), with a bit set for every checkpoint freed by a correct resolution that cycle. One message frees any number of checkpoints across all warps, so nothing queues. A checkpoint is freed exactly once: by this channel, or by FET itself when a redirect restores an older checkpoint or a demotion or kill resets the warp. OOE frees its matching RAT checkpoint in the same cycle. A non-redirecting mode on the rate-1 redirect was rejected: every branch would queue there in bursts, delaying frees.

**No stale frees (A-58).** A free that lands after FET has reallocated its checkpoint would release the new owner's checkpoint. Three rules prevent it. OOE never sends a free for a checkpoint the same cycle's redirect squashes, and drops resolutions of squashed branches as it drops late completions. `ccv_ooe_fet_redirect` and `ccv_ooe_fet_ckpt_free` are a latency-matched pair, with equal link stages checked at elaboration, so arrival order equals send order, and FET applies a redirect before frees in the same cycle. An assertion checks that every free bit names a checkpoint live in FET on arrival. Frees go out one cycle after the resolution (ckpt\_free\_lag 1; OA 427, re:OI-164; landed at b91632b4, OI-175): ooe\_rob\_w registers them. A redirect or squash in the held cycle withdraws the held free of a branch it squashes, since FET frees that one itself (the model's control is inject\_free\_held\_kept). A slot that resolves a mispredict keeps its older held frees one cycle more, so its redirect still lands first. OOE's own checkpoint is still released at the resolution; only the send to FET lags. Model cost: S1 +0.002%, cm32priv +0.087% (OI-167). A kill can land anywhere in a run (TI-485). A kill or demotion resets the warp's checkpoints in FET when OOE's epoch\_only notice lands, never on RAU's kill, because only the notice is ordered against the frees; FET's kill\_ack follows the notice (FET spec rev 49). From the cycle OOE sends that notice it sends no free for the warp and drops the warp's later resolutions (OA 436, OA 438). Likewise MIU completes every outstanding memop of a killed warp and keeps an atomic's pass and hold until its A3, which OOE still issues for the pass in flight (MIU tab rev 140).

**Applied** (custom-cuda-core `7e841d5`). The pair needed one tightening (A-60). Equal link stages fix the arrival order, but FET applies a message when it takes it, not when it lands. So `ccv_ooe_fet_redirect` is now fixed-latency as well, and FET never stalls it. The schema's `latency_match` refuses a pair unless both channels are fixed-latency. The S1 FET stub has no wrong path to fetch, so it stops after a branch it will mispredict; the redirect then frees only that branch's own checkpoint.

### Deferred free for outstanding memops

A load already at MIU can be squashed by an older mispredict. If its destination were freed at once, the late data on `ccv_miu_rcu_data` would clobber a reallocated register, and its completion could match a reused `rob_tag`. So a squashed entry with a memop outstanding keeps its destination registers and ROB slot until MIU completes it; the completion is then dropped. Squash recovery depends on memory latency only in that case, and every deferred free has an event. Squashed stores are dropped by one bulk discard (mem\_op 0xF) naming the circular range (branch, tail\] of ROB indices, since rob\_tag carries no age (A-41). The branch rides in rob\_tag and the tail in discard\_tail, a named overlay on displacement\[4:0\], which a discard never uses. MIU still completes every store it accepted, so deferred free and the outstanding-tag checker see one completion per tag.

**Deferred free covers every issued op (OI-10).** The same hazard exists for fixed-latency ops: a squashed op still in flight writes its destination at its scheduled cycle. So any squashed entry with an op in flight keeps its destinations and ROB slot until its done or scheduled landing, and rename stalls at a held slot. For fixed-latency ops the hold is bounded by the latency. Killing the write-back in flight (PF-1) is the faster later option. Uops already past the go when a squash acts (OI-94 (c), OA's rev 291, conditional on OI's price under 0.5%): the ROB allocates at the go and Rename 2 fills it two cycles later, so the squash's lead sets a squashed bit per lane on the slot's uops in Rename 1 and 2. Rename 2 gates their RS write and late RAT write on it but still fills the ROB, and the ROB holds each squashed unfilled entry until its fill lands, as one more op in flight. The entry then frees its new name through the held entries' release register (the old name was never displaced). There are no free-list return ports, and at most two cycles of fills are held.

**A ROB entry outlives its RS entries (OI-11).** A ROB entry completes only after every RS entry of its uop has confirmed and freed. A branch acts on its outcome only then, and a cancel voids a done that already arrived. Otherwise a slot could be reused under a live RS entry, which would then read the new occupant, and under L1 speculation a branch could squash on a cancelled resolution.

### Faults

Faults are taken at retirement. When a faulting instruction reaches the head, OOE stops retiring that warp, raises `fault_taken` on `ccv_ooe_rau_status`, and writes the first-fault record to CRU. A faulting memop's full 64-bit address (CCV\_W\_VA, so that a non-canonical address is reported whole) is held in one register per warp, for the oldest faulting entry, with its ROB index (IS-16). The oldest wins among out-of-order completions, and a squash, kill or replay that removes the entry clears it. One suffices, because squash is contiguous: whatever squashes the held entry squashes every younger one (V-74). OOE does not squash; RAU's kill does all the cleanup, so there is one cleanup path and nothing can be freed twice.

Execute-stage faults stay gated by issue mask intersected with predicate, since masked-off lanes routinely compute addresses that must not fault. Dispatch-stage faults (F-WIDTH, F-FORMAT, and F-BARRIER for a barrier ID at or above the CTA's allocation, O-59) are raised by OOE itself. They are predicate-independent. F-BARRIER checks against the barrier\_count that RAU sends on ccv\_rau\_ooe\_alloc at launch and at restore-allocate (IS-16), F-WIDTH is a memop whose rdata operand (the destination of a load, the data source of a store) is at width 4, or a sized load or store (O-80; DA, 2026-10-24) whose transfer is wider than rdata's width. DEC supplies the transfer size and sign as xfer\_size and xfer\_signed, since OOE never decodes the opcode, and OOE passes them to MIU unexamined except for this check (AR's rev 184) (OA's response IS-23). F-FORMAT is fmt\_rsv\[width(fmt\_opnd)\], two attributes DEC's table supplies on the uop, so OOE never decodes the format code (OI-57). Both read only the committed per-register `chwidth`.

### Demotion

Demotion triggers are evaluated at the ROB head, because only a warp that cannot retire is worth demoting. Each has a threshold on top of its other inputs:

1. The head is a load with `mlc_miss` set and has been blocked for longer than the threshold.
2. The warp is waiting at a barrier. SYU already tracks non-resident warps.
3. The fallback for causes nobody anticipated is RAU's, on waiting warps (OA 585 (1), WA-16 (3)); OOE no longer reports a head-stall timer.

On `ccv_rau_ooe_demote`, OOE squashes to retirement and sends MIU the bulk discard (mem\_op 0xF, loads included) for the warp. It does not wait for a demoted warp's loads (AR, TI-21, 2026-10-22). Each discarded load gets its one completion at once, status replay, and MIU orphans it: it drops DCU's later answer, with no data write and no hint, while the fill still lands in DCU. MIU never writes a load's data after its completion, so a squashed load's phys\_dst, held on the deferred-free list until that completion, is safe to free. Committed stores drain by entry and carry no live tag. So the drain waits only for these completions, a few cycles rather than the fill. Every demote gets exactly one drained. If the warp's final exit has already retired when a demote lands (RAU decides on a stale stall report), OOE refuses it: no squash, no map and no beats, and drained with refused = 1, while exited follows at the quiesce as usual. RAU then cancels the demotion (TI-25 (2); RAU spec rev 21). The demotion map moves one row per architectural register, 16, plus the predicate row, a fixed 17 with no merging of shared or zero rows, so the k-th row is register k's. OOE keeps each register's position and committed width per warp\_id, 16 × 4 = 64 bits, 2 Kb for 32 contexts. Restore-allocate gives each register its own row and sets its position and width from that entry, so sectioned registers (OI-29) and the committed width table (OI-57) survive a park. A zero-mapped register comes back as a row of zeros. Restoring row sharing and eliding zero rows are deferred (PF-40). (TI-25 (1), final per AR rev 112.) OOE holds no live mask (TI-27, OA rev 170). FET marks the exit whose fetch clears the warp's last live lanes as final, one bit on ccv\_dec\_ooe\_uop, and the warp is done when that uop retires. exit is never predicated, and a squash that removes an early wrong-path exit removes the later mark with it. The layout table sits behind a wrapper with a 1R1W array's ports, synthesized as flops for now and swappable for an array (DA, 2026-10-22). One write per demotion and one whole-entry read per restore-allocate, with at most one of each in flight, so more ports would gain nothing. A demote that lands before the exit retires is ordinary: the squash takes the exit with it. After an ordinary drain, OOE sends the warp's architectural RAT map (16 GPR and 4 predicate physical names) directly to RCU and reports the resume PC on `ccv_ooe_rau_drained`. The registers are freed only after migration completes. Restore reverses this in two steps (A-64): on restore-allocate OOE allocates, from the slot's reservation, 16 GPRs and 4 predicates and sends the map to RCU so PCA's rows land in the right place; on restore-activate, after the transfer completes, the warp may issue.

**Resume PCs per group, and the MLC trigger (TI-24, 2026-10-21). Q18's first trigger is a head load that missed L1 (OOE's miss check, the held miss) and has blocked the head longer than CCV\_DEMOTION\_THRESHOLD\_MLC, which is required to exceed CCV\_LAT\_MLC\_HIT\_MAX. OOE learns mlc\_miss only with the completion, so the trigger cannot wait for it. An early MLC-miss indication is deferred (PF-39). CCV\_LAT\_MLC\_HIT\_MAX is 28 (AR 413: the queue term is FET's 4 ifill ids). demote\_trigger.mlc\_miss splits true misses from hits that completed past the threshold (false demotions; OA 475, OI f1c58e7d). **The threshold is 75 (OA 519; model figures, OI-238/239). The full post-fix sweep was run at 35/50/75/100 against AR 412's 1000-cycle read and swap classes, with MA's read-path sizes on the model MIU. Against 50, 75 cuts S1 by 1.8%, gtr4 by 3.0% and gtw32 by 2.3%.** (AR's response TI-24 (5)). **FET owns the PC groups and migrates them, so they must be at the retirement boundary before it does. The demotion's stall drains FET to OOE first (CCV\_DRAIN\_WAIT), so every fetched uop of the warp is in the decode queue or the ROB. OOE then walks both, during the drain, for each group's oldest unretired uop: its PC and lane mask, which each ROB entry keeps (IS-4) and each decq entry carries. It sends FET the groups it found, (mask, PC) in FET's own representation, as rewind beats on ccv\_ooe\_fet\_redirect (rewind = 1, taken\_mask and target\_pc; TI's e95a6a8), with drained sent after the last beat lands. The walk streams (OA 451, OI-186; AR 393, FET tab rev 51): ooe\_rob\_w reads one ROB entry a cycle from the head, then the warp's decode-queue uops, which ooe\_decq presents one a cycle on a walk port from its own flops and does not flush until the walk passes. A 32-bit covered register gives each lane to the first entry holding it, and an entry with new lanes sends one beat, so no lane is in two beats but two beats may share a PC; FET writes each beat's PC into its lanes, so the lane-PC vector ends as with one beat per PC. The walk is off S1's path, since the drain already waits for every memop; its price is RH's to report. CCV\_DRAIN\_WAIT covers the links, not DEC, which can hold a warp's uops far longer (OI-188). So the drain is closed by conservation (OA 455, AR 395, OA 457): FET never reseeds a warp's credits, OOE returns one credit for every uop it consumes, and the walk stays open for stragglers, which are the warp's youngest since DEC keeps its order. A straggler is walked against the covered register, sends a beat if it has new lanes, and is dropped with its credit returned no earlier than its beat. FET migrates only on the drained sign with the warp's credits full, so every beat has landed first. The walk returns the lane-PC vector FET held just after the warp's youngest retired uop (IS's proof, TI-24 (3)). Since IS-17 (DA, 2026-10-21: "Yes, we must make a progress guarantee"), FET holds per-lane PCs, up to 32 distinct, so the result always fits. FET writes each beat's PC into the lanes of its mask. OOE adds no starvation between groups: rename is in fetch order, select oldest-first, and after a restore the head retires first. Progress between groups is FET's fairness rule. FET sets those lanes' PCs. Lanes in no beat keep FET's PC, which is exact once nothing is in flight. Groups a squashed branch had split meet at one PC and reconverge. FET then migrates. ccv\_ooe\_rau\_drained's resume\_pc is the oldest beat's PC. It also carries pc\_kept (AR 408, OA 470/471; TI-529): pc\_kept = 1 if and only if nothing of the warp has retired since the slot's launch or restore-allocate, and then RAU keeps its own PC. Exactness rests on the architectural PC moving only at retire. In RTL, ooe\_slot keeps one flop per slot, rsa, set by a retirement and cleared by the slot's load (launch or restore-allocate); pc\_kept = !rsa at the drain. The model asserts resume\_pc equals RAU's PC whenever pc\_kept = 1, and a control that breaks rsa's clear at restore must fail (pc-kept-lost; OI, 8e1762ce). A replayable fault (IS-4) uses the same gather and beats. When a warp exits, OOE raises exited on ccv\_ooe\_rau\_status at the kill's quiesce: the final exit retired, no ROB entry valid (deferred frees included) and no memop outstanding. It holds exited until RAU releases the slot (TI-24 (2)).

### Kill

OOE acks a kill once it holds no state for the killed warps, which includes waiting for every outstanding memop of those warps.

### Warp activation

RAU tells OOE what is happening with a 2-bit `op` on `ccv_rau_ooe_alloc`, and which tier-1 slot the warp occupies with `tier1_id` (A-64, A-65). OOE keeps its own warp-to-slot table from that, which indexes the ROB, the `rob_tag` slot field, the per-slot reservations and the checkpoint-free bitmap.

- **Launch.** OOE maps all 16 architectural GPRs and 4 predicates to the **zero registers**. Each file has one, hardwired and outside the pool: index 0xFF for GPRs and 63 for predicates, derived as the all-ones index of a width sized clog2(pool + 1) so it stays outside the pool under any sweep (A-67). It always reads zero and is never written, allocated or freed. Its name also means 'no GPR destination' on ccv\_ooe\_rcu\_issue and ccv\_ooe\_miu\_memop, for a uop with writes\_gpr = 0 and for a predicate-only load's copy-only op. Its index decodes to no PRF row, so RCU writes nothing for it, and a uop with writes\_gpr = 1 never carries it (TI-37). A first write renames to a fresh register as usual, and a masked first write merges from zeros. No zeroing traffic is sent, so the warp can issue at once. ccv\_rau\_ooe\_alloc also carries the warp's cta\_slot, at launch and at restore-allocate. OOE holds it per tier-1 slot, beside barrier\_count (4 × CCV\_P\_W\_CTA\_SLOT flops), and stamps it on ccv\_ooe\_miu\_memop, ccv\_ooe\_syu\_bar and ccv\_ooe\_cru\_fault (TI-34). Rename fills srd's selector immediates: selector 0 takes warp\_in\_cta << 5, and selector 2 (%lanectx, O-64) takes the hardware warp context << 5. That is warp\_id, with the core index above it from a per-instance constant, CCV\_P\_CORE\_ID. The lane ORs in its index. warp\_id is kept across a swap, so a thread's .local cells and its O-83 region never move. Since IS-25 (DA, 2026-10-30: "I agree that we should adopt IS-25"), O-30's address-taken frames and stack arguments sit in the bottom of that region with R15 = W, so MIU interleaves them with W's data; OOE is unchanged by it. Selector 3 (%privoff, IS-24 option W, DA 2026-10-26: "Let's adopt IS-24 option W as you recommend.") takes a device constant, 3 × CCV\_LANE\_CONTEXTS in 64 KiB units, as sched\_attr imm\_kind 5: one more constant on the same immediate mux, with no per-slot state. MIU, not OOE, interleaves the W window's accesses. The interleaved local forms (O-69: ld.local, st.local, ld.pred.local, st.pred.local) have no base register. Rename gives them the zero register as base, so they wait on nothing, and OOE passes their mode and 17-bit offset to MIU unexamined. MIU forms the address from its per-CTA local\_base and ctx, which is (core index, warp\_id) as srd #2 forms it, from the memop's warp\_id. The predicate forms follow ld.pred's and st.pred's path.
- **Restore, in two steps.** *Restore-allocate*: OOE allocates 16 GPRs and 4 predicates from the slot's reservation, so it never waits, and sends `ccv_ooe_rcu_map` with `direction` 1 so PCA's rows land in the right place. *Restore-activate*, after `ccv_pca_rau_mig_done`: only now may the warp rename and issue. A single activation message would deadlock, since PCA's rows need the map and the map would need the activation.
- **Free.** The warp's state is released.

Stale data from another context can never become visible. A launched warp reads only zero registers until it writes; renamed registers merge from the old destination or are fully overwritten; and widening zero-fills.

Because isolation rests on the merge path and the zero registers, a bug there is a cross-context leak rather than a wrong answer (A-35). Assertions guard it: every lane of a newly allocated physical register is written before any read; a launched warp's RAT maps entirely to the zero registers; and no write, allocation or free ever names a zero register.

## Stage boundaries and module ports

Three synthesis rules decided on 2026-10-16 to 18 set where OOE's flops go (DA tab; TI-14, TI-16, TI-17):

- **Depth:** 25 NGD of combinational logic between flops, with the flop itself outside the 25. Module ports are budgeted 12 NGD a side by default; anything else is listed in the module's `.ngd.json`.
- **No feedthrough:** no logic, nor even a wire, on a path from a module's input port to its output port. Combinational inner helpers are timed as part of their parent.
- **Clock enables:** every clock enable is sourced only from the module's own flops, never an input, and reset is flopped locally before any use.

OA-1's estimate counted 3.0 NGD of flop inside the 25, so every stage there gains 3.0 of slack.

**Rename's go decision (OA-21, OA-22, OI-65; 2026-10-21; replaces TI-19's go). **Rename interleaves warps uop by uop in the rotating order, each warp giving a prefix of its oldest uops (DA: "Go with (c) at 13 decode-queue entries"). The go reads only registered state, and no warp's admission depends on another's take in the same cycle. Each cycle, each shared credit (RS RCU, RS MIU, GPR names, predicate names) is split from rename's registered counters among the warps with a head. The first in rotation takes c − (k−1)·floor(c/k), read by table, and each other warp floor(c/k). Per warp s and per possible take k of its own (0 to R), rename registers fits\_s\[k\]: the admissible prefix of the heads past its first k uops, against its shares and its own credits less those k uops' needs. The admission conditions are warp active, no fault stop, no chwidth or barrier hold, the warp's ROB room (retirements through ret\_n, a cycle late), GPR and predicate names, and a checkpoint per branch. The go selects fits\_s\[take\_s(t−1)\] with a 5:1 mux and runs the round-robin take over the result. decq's output register shows 7 heads per slot (admission bits only past the fourth). A refill, uops arriving into a slot whose held heads do not fill the window, waits for the next cycle's registered fits (take\_young off), so Rename 1 never re-checks and has no skid. Rename 1 is the go's cycle. Each slot's R heads read their slot's RAT map from decq's output register, in parallel with the go and under the pending group. An in-group writer is returned as a one-hot over the slot's lower heads, and its name is substituted after names are assigned in lane order (OI-67). Depth: split and fits 24.3 NGD into the fits register (margin 0.7, to be confirmed in ooe\_rename's netlist; fallback one warp, +3.8%, back to DA). Take counts 14.0. CCV\_P\_RS\_WARP\_CAP must be at least the RS's entries, asserted, or the fits path is re-timed. Safe form (DA, 2026-10-21: "Go with the interleave and per-cycle shares"): each warp admits against an allowance split a cycle ahead, from the credit no allowance in force holds, less R, since a cycle takes at most R from any credit. An allowance lasts one cycle, and its unused part returns to the next split, so no take counts against two splits. The pool register is the counter less min(R, the allowances in force), with the go's take on its D. Measured (fits\_stale 6, OI-65): +6.7% against the model's exact on-time interleave (959), at decq 13 with the late take (48 seeds); two warps +6.8%; one warp +7.9%; stateful shares +14.5%. The credit counters are bench-held to the model. With the model's admission restricted to registered inputs (go\_static, OI's rev 161), the cost rises 1.2% more on the audit sweep (1,018 to 1,030 cycles), all of it from the registered ROB-room term. ooe\_go matches the model exactly (25 seeds, 101,393 takes) and meets 21.6 NGD flop to flop with no through paths: hold, rbusy and decq's flush arrive as leads at 11, flopped in ooe\_go; the interleave is a parallel rank, in which a decode-queue pair is one candidate of weight two on adjacent lanes (OI-84 (a), OA's revs 264 and 276; ooe\_go 22.8 flop to flop, take 11.3); fits are balanced trees. Its fits and held allowances carry DA's CG-3 waivers, floored 2 points under measurement (2026-10-23). The credit counters subtract names and RS classes a cycle late, from the Rename 1 register. RS classes are corrected exactly into the pool. The names' pool register is formed from last cycle's held, less the older registered take (tq), in the same carry-save sum, and the go's correction carries only last cycle's take, one-hot to R (OI-76, OA's rev 221; a 3R correction in the go measured 25.1). Held sees frees three edges late: the free list counts each slot's frees by row owner in groups of 12, registered, then compresses each slot's 16 group counts to a carry-save pair, registered, and rename adds the pair with the remainder and the take (the shared ccv\_common\_csa at DUAL = 0, single rail, DA 2026-10-24; 4 operands, two compressor levels and one add; the free list's 16 groups to a pair about 21 NGD). Both are conservative, never over-counting (OI-74, OI-75, OA's rev 216; OI-76, OA's rev 219, because rev 216's form measured 29.6 to 34.2 NGD). Cost: 0.00% on the audit sweep and S1, and +0.53% where names are scarce (144 rows, GPR ceiling 24; 888 against 883.4). Measured with the XOR cells (d0df670): ooe\_freelist 21.5 NGD (GPR) and 22.2 (predicate) flop to flop, ooe\_go 22.4, ooe\_rename 22.0. The names' pools carry DA's CG-3 waiver at 10 ungated flops, floors 10 / 22 (DA, 2026-10-24: "Yes we can approve the waiver at 10 ungated flops"). decq registers the take and pops it an edge late (its waiver, V-75). Since 2026-11-04 decq holds 15 entries, and a freed entry is reusable a cycle later, its free-entry candidates registered a cycle ahead (DA: "I agree with your recommendation for the decq at 15"; OA rev 323; -2.2% cycles against 13 with no lag, sectioned select, model).

| Stage | Launching flops | Logic, owner | Capturing flops |
| --- | --- | --- | --- |
| Decode-queue head | decq's entries | head select (19.6), inside ooe\_decq | decq's per-slot output register, the next rename group; rename's take is registered in decq and popped at the next edge, the heads reading past the uops in transit (22.6 NGD, OA-21) |
| Rename 1: RAT read | decq's output register, a credit channel to Rename 1 (OI-49); ooe\_rat's RAT flops, sent with no logic | RAT read (13.8), in ooe\_rename (OI-46 reopened); speculative RAT write, ooe\_rat; free-row take from the buffer heads, ooe\_freelist | ooe\_rename's Rename 1 register, enabled by Rename 1's go (its own flops) |
| Rename 2: producer lookup | ooe\_rat's output register | producer map and in-group override, ooe\_rename | rename's stage register |
| Rename 3: matrix write and allocation | rename's stage register (no skid since OA-21's registered take, OI-67); free counts from ooe\_rs, ooe\_wake and the ROB | go and hold mux (11), ooe\_rename; RS allocation and row write (18.2 to 20.2), ooe\_rs | RS rows and valid bits; registered grant (gnt\_idx, gnt\_v) |
| Ready | ooe\_wake's timers | ready AND (9.8), ooe\_ready, an inner helper of ooe\_sched | ooe\_sched's ready register |
| Select | ready register; RS issued and dependency flops | per-resource pick (19.5), ooe\_select and ooe\_pick, inner helpers of ooe\_sched | ooe\_sched's grant register |
| Payload read | grant register | 30:1 payload mux, ooe\_rs | issue register |
| Confirm and free (same-edge reuse) | RS matrix and issued flops; wake's miss | confirm (8.6), an inner helper of ooe\_rs, through free, allocation and row write (25.2, accepted, OI-43); the cancel's level rule runs in both ooe\_rs and ooe\_wake, from flops (OI-45, OI-50) | RS rows, valid bits and ooe\_rs's issued register; ooe\_wake's timers (V-65) |
| Wake start | grant register | timer load (15.2), ooe\_wake | wake timers |

**Port budgets for the `.ngd.json` files.** Each arrival is in NGD from the launching flop:

- **ooe\_sched:** `iss` and `dep` arrive by 5.
- **ooe\_sched inputs (OI-55, e4ea2ba):** older\_r and vel (ooe\_rs's valid and past-rename bit, read live) arrive by 4. ooe\_wake sends its post-edge lines and its issued and missed bits from flops, the per-line timer lead wtl (N × 4) and the event lead wml by 4. wml's completion term uses the completion valid a cycle ahead from OOE's boundary receive. ooe\_rs sends the allocation lead by 4. busy is 4 bits over MIU entries only. ooe\_sched is 19.9 NGD flop to flop, and its worst input is sdep at 24.5.
- **ooe\_rat (OI-46, 2026-10-20):** rat leaves the RAT flops at its budget of 4. Their path to the checkpoint capture (11.7) stays on the depth ratchet (OI-56 (c)) until OI-58's ooe\_rat redesign. Re-measured after the redesign: 12.0 NGD against rat's 4. DA chose a (\* keep \*) copy of the speculative maps, 736 flops, one copy for rat and one for the hold mux and the checkpoint capture (OA-20, 2026-10-21). The retire fields (ret\_gwe, ret\_dst, ret\_gname, ret\_pwe, ret\_pdst, ret\_pname) arrive by 3 from the ROB's retire flops. The RAT read is ooe\_ratread, an inner helper of ooe\_rename (13.3 NGD). Late RAT write (OI-83 (b), OA's revs 259 and 273): ooe\_rat captures rename's group (pw\_\*) with no logic in front and writes its maps and checkpoints from the capture an edge later; a whole-map event (restore, squash, release) drops its slot's captured writes at the edge they share. The capture leaves as po\_\* from flops, and ooe\_headrd and ooe\_ratread read it as the older of two pending groups, a same-warp bypass, so a checkpoint is RAT plus bypass by construction. Budgets: pw\_gname and pw\_pname arrive at 20; po\_\* leave at 2 and arrive at ooe\_rename at 2; ooe\_rename's q\_gname is required at 20. ooe\_rename meets 24.1 NGD flop to flop at NS 4 (name out 18.1), ooe\_rat 12.3; NS 4 becomes the default. The model does not see the late write, and the benches hold the RTL to it, so IPC is unchanged.
- **ooe\_sched select (OI-53):** sslot, res, busy, older\_m, cidx and the bulk discard arrive by 4, and sdep and siss by 5. The registered allocation grant from ooe\_rs, wake's line lead and warp active arrive by 4. Select's other request terms come from ooe\_sched's own request register. Past rename's term is "valid, or allocated at this edge", from the allocation grant, so it adds no cycle. Own flops to the grant register measure 19.7 NGD with the fallback.
- **ooe\_wake:** grant arrives by 2, from ooe\_sched's dedicated grant-register copy, under its CG-5 waiver (6.1 in all, V-75). kind and cls arrive by 9. A completion's channel valid and its RS index arrive by 2, from the boundary receive flops, and are registered in wake (OI-58).
- **ooe\_rs:** `req` arrives by 6; `grp_dep` by 9; `row_code` and `grp_code` by 10. All come from rename's stage flops.
- **ooe\_freelist:** alloc\_req arrives by 2, and free\_l, the ROB's retire decision, by 8. alloc\_idx, alloc\_v and avail are required by 20 (OI-60): rename takes them as data, so one registered request serves the outputs and the internal paths.
- **ooe\_decq:** enq\_v and enq\_slot arrive by 5, from DEC's boundary receive flops, and the channel's valid a cycle ahead (enq\_l) by 2. flush arrives by 8 and is registered. Rename's take counts arrive by 14 into decq's take register, and rename's "some warp takes" bit, the take register's enable, under its waiver (OA-21).
- ooe\_rat: rat leaves from the RAT flops with a budget of 4, and ooe\_rename takes it by 4 for Rename 1's read (OI-46 reopened). The uop fields (ren\_src, ren\_dst, ren\_gwe, ren\_pdst, ren\_pwe, ren\_pguard, ren\_pq, ren\_rst) arrive by 2 from decq's output register.

Rename's free counts (TI-19): ooe\_rs free\_th by 14, ooe\_wake ld\_conf\_th by 8 and the ROB's ret\_n by 12, leaving rename 11 for the go and hold mux.

The cancel path (OI-50): the miss is cmpl's next state, so it exists only as wake's flop, FMISS, which is held as a level (msd) until the refill completes. ooe\_rs and ooe\_wake both use the cancel's result in the same cycle: ooe\_rs clears its issued bits, and wake stops the replayed entries' timers. Each evaluates the level rule itself, from flops. ooe\_rs uses its issued register and dependency matrix, with msd as an input. Wake uses its issued flags (FISS) and msd, with dep as an input (by 5). V-65 checks that the two issued states agree. The estimates are about 17 NGD in wake. In ooe\_rs, the replay reaches only the issued clear, off the 25.2 free path.

**Clock enables (V-75; OI-58, 2026-10-20). **OI-58 found that every enable taken from an input missed CG-2's 8 NGD once the input's arrival was counted (14.5 to 20.8). Every gate's enable now comes from the module's own flops, by one of four means, in order of preference. (L1) A channel's valid, which leads its payload by a cycle. (L2) An earlier stage's valid: a stage that never stalls knows the next stage's valid a cycle ahead, as a flop output, so taking it is no through path. (L3) A lead the module forms from its own data inputs and flops, exact or a superset. A superset is allowed where the state holds with the event absent and DCGE stays at 75% or more. (L4) The event applied an edge late from a small registered copy, where no reader can see the gap. A producer never exports a next state formed from its own inputs. Where no lead exists, the enable takes a CG-5 waiver whose total is 8 NGD or less, measured as the latest named port's arrival plus the whole cone (check-cg, OI-59). There are two such waivers. ooe\_wake's grant comes from a dedicated copy of ooe\_sched's grant register, at 2 + 4.1 = 6.1 NGD. ooe\_decq's per-slot output groups are enabled by rename's deq\_sel\[s\] ("slot s may take at this edge", a superset of its take, from rename's flops), 2.0 + 2.2 = 4.2 NGD (OI-65). Both are same-cycle decisions on loops that cannot pay a cycle. This replaces TI-18's coarse enables, whose per-entry DCGE failed.

**The scheduler loop's frames (OI-45, landed 2026-10-21 at bea1c9a). **ooe\_rs and ooe\_wake take grants from ooe\_sched's grant register, an edge after ooe\_sched forms them, so they decide each cycle's confirmations, replays and frees a cycle behind it. Four leads close that so select sees what the model's select sees. (1) ooe\_wake's lines lead the model's wake by two, the ready and grant registers: each timed threshold is the latency less 2, at age 1 at the earliest, with every latency asserted at least 3. A miss completion's line comes from the completion hint two cycles ahead (OA-23: DCU's refill notice, then MIU's hint on ccv\_miu\_ooe\_cmpl\_hint, both guaranteed by slot reservation). (2) ooe\_sched reads Rename 3's rows as they are written (a bypass into the ready and request D, 23.3 NGD), so a new entry is selectable on the model's cycle. (3) ooe\_sched evaluates this cycle's replays and confirmations itself, from iss, dep, msd, wake's final bits and the prod bits, and treats a confirmed producer's column as clear. (4) Its stop lead predicts next cycle's replays as a superset. The assembled check (ooe\_rs, ooe\_wake and ooe\_sched wired as designed, the model only at the outer ports) is exact on grants and the request register over 100 seeds. Two ready-register bits differ, explained, neither changing a grant. The composed timing costs −0.04%. V-65 holds ooe\_sched's issued and confirmations equal to ooe\_rs's one edge on. RS same-edge reuse is off. With ooe\_decq's per-slot output register (OI-65), no OOE module remains on the CG or NGD ratchet.

**Built (gate green, OI): **ooe\_age (be9b7c4) is written from ooe\_rs's registered grant, an edge after the row write, which select cannot see. Its enable is its flop of Rename 3's valid. ooe\_freelist (7816bcc) clears a taken entry's free bit at the late edge, with the pop, and its frees are led by the ROB's retire decision (free\_l). ooe\_wake (8fa9f42) covers a stop with the age term: replays land before saturation, and an assertion holds it. It takes a prod bit at grant, a squash lead flop, and registered completion indices decoded from its own flops; wtl and wml are registers. ooe\_rs (cc18de0) has a per-entry confirmation lead, exact on the row after this edge. That is valid, not freed now, and every producer left in the row freed now; then a producer final at the next edge, or a non-producer issued. Its lowest DCGE is 78% in medium and 82% in high. Its squash frees are registered and applied an edge late, with select blocking the slot for that cycle. ooe\_decq has an arrival lead from DEC's channel valid, a registered flush applied an edge late (1.9% cycles, accepted), and a flopped reset. **To come: **ooe\_decq's registered take, with ooe\_rename. Then ooe\_rat: the speculative write an edge late from rename's stage register, with Rename 1 reading through the pending write. Its committed maps come from a registered retire stage, and its whole-map events apply an edge late. After that its NGD-7 is re-measured (OA-20, on hold).

Further placements, 2026-10-19 (OA's responses OI-46 to OI-49, TI-20):

- Rename 1's read moved to ooe\_rename, because a register enabled by decq's busy clocked through every rename stall and failed CG-3 (40% DCGE in medium). Rename 1's go is ooe\_rename's own flops, so the register clocks only when a group advances.
- decq to Rename 1 is decq's output register and the go's registered take (OA-21), which replaced the credit channel and the skid (OI-49, OI-67). decq's output registers are enabled by its flop of enq\_v, given a cycle ahead by OOE's boundary receive. ooe\_rename holds the Rename 1 register and both free lists. The free lists' request depends on decq's payload, so placing them outside would make a through path. head\_pay's next value is formed from the entry array, so head\_pay drives only its output; cnt, used and the head valids get (\* keep \*) copies (NGD-7).
- free\_th reads fin\_l, ooe\_rs's flop of wake's fin\_lx (fin's next state from wake's own timers, leaving by 4). A result made final by a done or a completion counts a cycle late in rename only. Measured (OI-47): none of 568,148 confirmation frees counted late, and the run took 963 cycles, the same as cap 4. A completion wakes through wake's timer a cycle later (CCV\_LAT\_L1\_MISS\_WAKE = 1), which fin\_lx covers. The rule would cost only if that delay went to 0, or if a unit woken by its done were defined. ooe\_rs's own confirm reads the real fin.
- ooe\_rs's row\_dep arrives by 10.
- ooe\_freelist's free, bptr and rot are under CCV\_CHECK; only its bench reads them.

### The ccv\_ooe hierarchy (OA 435, OI-171)

DA: every OOE module is built before ccv\_ooe is assembled, so the top is complete when it is first built. ccv\_ooe holds instances and wires only. Every merge, OR and arbiter between children belongs to a child that owns it. Status is as of OI-171 (oi-61p). Modules marked *new* are not yet written; the numbers are OI-171's pieces, in landing order.

| Module | Instances | Drives (channels and main internal outputs) | Status |
| --- | --- | --- | --- |
| ooe\_decrx | 1 | receives ccv\_dec\_ooe\_uop (lead fields warp\_id, fetch\_epoch); owns the slot table, the per-warp epochs and their advance (OA 428); drops stale-epoch and late-flush arrivals (OA 430) | landing (OI-170) |
| ooe\_decq | 1 | the decode queue and its output register to Rename 1; ccv\_ooe\_fet\_decq\_credit per tier-1 slot (4) | built; credit return to add |
| ooe\_slot | 1 | *new* (1): per-slot residency (state, ctaid, warp\_in\_cta, barrier\_count, cta\_slot) and the alloc\_op decode from ccv\_rau\_ooe\_alloc; sequences demote, drain, restore and kill; supplies each slot's warp and its demote and kill events to ooe\_rob\_w's barrier state (OA 448); ccv\_ooe\_rau\_status (9), ccv\_ooe\_rau\_drained and the kill ack; ccv\_ooe\_cru\_fault, merging each ROB's fault and adding cta\_slot and warp\_id (10). The sender is one first-fault register plus valid. The lowest slot wins a same-cycle tie, and a fault taken while the register is full is not reported, though its fault\_taken to RAU is unchanged. Exited is held while the register is valid, so no fault crosses a context end (OA 520). | built (OI-176; arrival-2.0 budgets OA 443; the extra verdict cycle absorbed, OA 445) |
| ooe\_redir | 1 | *new* (5a, 5b): ccv\_ooe\_fet\_redirect from each ROB's mispredict and ooe\_slot's epoch\_only requests, with decrx's flopped epoch-plus-one; oldest slot first, ties to the lowest slot. It does not raise decrx's advance: each ooe\_rob\_w's rd\_l is wired straight to decrx's advance, decq's flush and the RAT squash, with rd\_e as decrx's lead (OA 447, amending OA 435). The per-warp notice-landed pulse to ooe\_slot (A-74, V-57); ccv\_ooe\_fet\_ckpt\_free, the OR of each ROB's frees | new |
| ooe\_rename (with ooe\_ren1, ooe\_ren1n, ooe\_rendep, ooe\_prodmap, ooe\_rencred) | 1 | Rename 1 to 3, the go and hold | built |
| ooe\_rat | 1 | the speculative and committed RATs, checkpoints, restore and release; ccv\_ooe\_rcu\_map and the parked layout, at ooe\_slot's request (8) | built; map to add |
| ooe\_freelist | 1 | free rows; ORs every ROB's frees at its own inputs | built |
| ooe\_rs (with ooe\_confirm, ooe\_age) | 1 | the reservation stations, payload read, confirm and free | built |
| ooe\_sched (with ooe\_ready, ooe\_select, ooe\_pick, ooe\_go) | 1 | ready, select and grant; the memop credits | built |
| ooe\_wake | 1 | wake timers and the cancel | built |
| ooe\_rcupl | 1 | *new* (2): builds ccv\_ooe\_rcu\_issue's fields from the selected RS entry, from flops (OA 382 A2 row, OA 403 lead set) | built (OI-178) |
| ooe\_mempl | 1 | *new* (3): builds ccv\_ooe\_miu\_memop's fields | built (OI-178); its 21-flop valid gate, 67% in high, goes to DA for a waiver (OA 446) |
| ooe\_rob\_w (with ooe\_headrd) | one per warp | the ROB, retire, the mispredict and the checkpoint frees; rd\_l and rd\_e to decrx, decq and ooe\_rat (OA 447); ccv\_ooe\_miu\_retire; ft\_\*; slice 5, syu\_bar at a barrier's retire (6), with the per-slot barrier state (bar\_hold, bar\_retired, bar\_long, bar\_mask), the side buffer (2 deep unless priced over 0.5%), the release from ccv\_syu\_ooe\_rel and a hold lead into the go (OA 448); slice 6, the head-side demotion triggers and timers, squash to retirement, the atomic refusal, exit and kill (7) | slices 1 to 4 built |
| ooe\_cmcap | 1 | the completion and retire capture for MIU | built |

A clock gate and the wiring complete the top. The budgets for the new modules' boundary ports, and for their ports to unmeasured parents, are OA's (TI-445, DA rev 120) until ccv\_ooe has a unit. OI proposes each one in the piece's landing row.

## Reset line (Stage 4a)

Reset is synchronous and selective (strategy §6). The rule: un-reset state is payload, payload is read only when a valid bit says it was written, and every valid bit is reset. Each un-reset row below names its guard. The RTL carries one CCV\_ASSERT\_READ\_VALID per row (F-8), and the per-block X-pass at 4c is its witness. The list is OI's from OI-36, with OA's additions marked.

**Same-edge reuse is decided per structure, from measured serial depth** (DA's response OI-39). A structure holds a freed resource until the next cycle only when its synthesised depth needs that to fit the 25 NGD stage. The decode queue does (31.9 NGD with same-edge reuse, 23.1 without), and so does the free list, whose candidate buffer makes a freed row allocatable from t + 2 (OI-38). The RS and ROB keep same-edge reuse unless their RTL measures over the stage.

**Reset**

| State | Reset value |
| --- | --- |
| RS valid, issued and confirmed flags; copy-pending bits | 0 |
| ROB valid bits, per-warp heads and tails, deferred-free holds | 0 / empty |
| Decode queue: per-warp FIFO valid, heads and tails, shared credit pool | empty; 12 credits |
| RAT checkpoint valid bits | 0 |
| RAT and committed RAT | every GPR name the zero register, every predicate the zero predicate |
| Committed width per architectural register (Q21) | 32 bits (OA) |
| Per-warp chwidth hold, demotion timers, redirect and kill pending (OA) | 0 / idle |
| Fetch epochs | 0 |
| Warp-to-slot table valid | 0 |
| GPR row allocated bits; predicate free bit-vector | all free |
| Rotating start pointers (free lists) and rotating warp priority (OA) | 0. Any value is legal; reset is for run-to-run determinism only |
| Free-row candidate buffer valid bits (GPR and predicate); bank refill pointers (OI-38) | empty; pointers at any value |

**Un-reset payload**

| State | Guard |
| --- | --- |
| RS payload: uop fields, sched\_attr, operand names, positions and widths, footprint (OI-36 (4): payload lives in the RS) | the entry's RS valid |
| Dependency-matrix cells (dependency bit and line select) and age-matrix bits. Rename writes an entry's whole row and column at allocation, so a valid row holds no unwritten cell | the row's RS valid |
| Wake timers | the producer's issued flag |
| ROB payload: PC, group mask, lane mask, old destinations, fault record (OA) | the entry's ROB valid |
| RAT checkpoint contents | the checkpoint's valid |
| Decode-queue entries | the FIFO slot's valid |
| Row owner and live-section mask | the row's allocated bit |
| A name's width | its section's live bit |
| Identity shadow (warp\_base, %ctaid; OA) | the warp slot's valid, written at activation |
| Free-row candidate buffer entries (OI-38) | the buffer slot's valid |

The PRF's own rows are RCU's line, not OOE's. OOE's guarantee toward them is that activation maps the RAT to the zero register (A-29), so no physical row is read before it is written.

## Parameters

Every size is provisional for the first build, in `ccv_prov_pkg`, and gets a knee-finding sweep once the timing model is up. Latencies are assumptions until the LANE, RCU and MIU sessions confirm them.

**Values that become CSRs are configuration** (TI-15, Daniel 2026-10-17): the demotion thresholds, the per-slot floors and ceilings, the RS per-warp cap and the decode-queue per-warp maximum. OOE reads them as steady values, they change only while OOE is idle, and no OOE behaviour depends on when a write lands.

| Parameter | Value | How it was set | Sweep |
| --- | --- | --- | --- |
| `CCV_P_ROB_DEPTH` | 32 per warp | Q-35; demotion catches a long-blocked head | yes |
| `CCV_P_PHYS_REGS` | 192, global pool | 64 arch + 128 rename, which matches 4 × 32 ROB entries | yes |
| GPR rename floor / ceiling | 16 / 64 per warp | half the fair share; ceiling + 3 × floor ≤ 128, asserted at elaboration (A-34, A-40) | yes |
| `CCV_P_PRED_REGS` | 48 | 16 arch + 32 rename (A-21) | via stall events |
| `CCV_P_W_PHYS_PRED` | 6 bits | follows from 48 | — |
| RS entries | 45: 30 RCU, 15 MIU | about 5 cycles × 6 per cycle, ×1.5 for confirmation hold | yes |
| Per-warp RS cap | to be set by sweep | stops one stalled warp filling the RS | yes |
| Decode queue | 12, shared, per-warp maximum | 2 cycles of full decode | yes |
| Branch checkpoints (in FET) | 4 per warp | fills the 2-bit ID | via stall events |
| Dependency matrix | 45 × 45 cells, 3 bits each (dependency and a 2-bit wake select) | follows from RS size | — |
| Age matrices | 30 × 30 (lane and RCU class, one pick per resource) and 15 × 15 (MIU) | follows from RS split | — |
| RCU-only op latency | 3 cycles | assumption, RCU session | — |
| Lane op latency | 7 cycles, 4-cycle minimum bypass | assumption, LANE session | — |
| L1 hit latency | 7 cycles | assumption, MIU session | — |
| Demotion thresholds | CSR, one per trigger | to be set with RAU | yes |
| RAT checkpoints | 4 per warp, 152 bits each (608 per warp) | matches FET's 4 branch checkpoints, same ID | with branch checkpoints |
| Predicate rename floor / ceiling | 4 / 20 per warp | ceiling + 3 × floor ≤ 32, exact fit, asserted at elaboration (A-39, A-40) | yes |
| Bypass table | 8 × 8 groups; penalties 0, 2, 3 or PRF read | DA's responses OA-4 (OI-16) | values tunable |
| CCV\_LAT\_SFU, CCV\_LAT\_COLLECTIVE | 12 and 5 cycles | Placeholders, lat\_class 4 and 5 | until LANE or RCU confirm |
| CCV\_LAT\_RCU\_ADDR\_BASE | 5 cycles | Placeholder replacing 2 (DA's response OA-5) | until RCU confirms |

**Names in the repository** (`params/ccv_params.json`, `3543276`):

- ROB index width: `CCV_P_W_ROB_IDX` = 5.
- RS: `CCV_P_RS_RCU` = 30 and `CCV_P_RS_MIU` = 15.
- Decode queue: `CCV_P_DECQ` = 12.
- Branch checkpoints: `CCV_P_BR_CKPTS` = 4, with `CCV_P_W_CKPT_ID` = 2. The ID width is provisional, because a derived width may not be more settled than its input.
- GPR rename: `CCV_P_REN_FLOOR` = 16, `CCV_P_REN_CEIL` = 64 and `CCV_P_REN_SLACK` = 16.
- Predicate rename: `CCV_P_PRED_REN_FLOOR` = 4, `CCV_P_PRED_REN_CEIL` = 20 and `CCV_P_PRED_REN_SLACK` = 0.

The floors and ceilings are derived from the pools and refused when they stop fitting. `CCV_P_PHYS_REGS` and `CCV_P_PRED_REGS` must each exceed the resident warps' architectural contents.

The ROB retire asymmetry (4 ROBs × 2 retires = 8 peak against 4-wide issue) is deliberate headroom for an uneven mix, and is a measurement item in the same sweep.

### Sweeps required once the timing model is up

- [ ] RS total, class split and per-warp cap: find the knee on GEMM, reduction and elementwise kernels, and check it against the 25-NGD scheduler ceiling
- [ ] ROB depth, PRF size, and rename floor and ceiling
- [ ] Predicate file size against compare-heavy kernels
- [ ] Decode queue depth and per-warp maximum
- [ ] Retire width: whether 2 per ROB is needed
- [ ] Unresolved branch limit against grid-stride loops

## Events

Every OOE structural stall has its own event, so an undersized structure shows up in early tests rather than as an unexplained slowdown. All are arbitration-sensitive under Q-1 except where noted.

| Event | Fires when | Tells you |
| --- | --- | --- |
| GPR free list empty | rename blocks on a GPR, per warp | pool or ceiling too small |
| Rename floor or ceiling hit | a warp is held at its limit | floor/ceiling tuning |
| Predicate free list empty | rename blocks on a predicate | 48 too small |
| ROB full | a warp's ROB has no entry, per warp | ROB depth |
| RS full | a class has no entry, per class | RS size or split |
| RS per-warp cap hit | a warp is held at its RS cap | cap tuning |
| Decode queue full | DEC is backpressured | queue depth |
| Decode queue per-warp max | a warp is held at its maximum | per-warp limit |
| `chwidth` serialisation | rename held behind a `chwidth` change | cost of serialisation |
| Barrier hold | rename held on a barrier wait | whether to relax the hold later |
| Branch checkpoint exhausted | fetch stalls with 4 branches in flight | checkpoint count (FET event) |
| Redirect busy | a mispredict waits for the rate-1 redirect | A-6 serialisation cost |
| Memop held, would have issued | ready memop held on an unconfirmed address and an MIU slot was free; records later confirmation | what speculative memops would buy |
| Memop hold cycles | per memop, as a histogram | where memop hold cost concentrates |
| Deferred free | a squashed entry keeps registers for an outstanding memop | cost of option (a) |
| Select grant | per slot per cycle | issue utilisation |
| Ready but not selected | per warp per cycle | starvation, select fairness |
| Cancel and replay | per cancelled entry, with depth | shadow size, replay cost |
| Demotion trigger | per trigger type | which trigger dominates |
| `EV_RETIRE` | an instruction retires | retire timing; the per-warp retirement sequence is checked separately against ccv-sim (Q-41) |
| Cross-group squash | a mispredict squashes entries belonging to other PC groups | cost of contiguous over-squash (A-31) |
| Masked-load copy op | a masked load takes an RCU issue slot for its copy | issue bandwidth cost of the masked-load copy op (A-33, A-38) |

## Decision log

Every question the session closed, with where the answer lives above. Q-numbers are the repository register; A-numbers are Arch opens; session numbers are the grill-me rounds.

| Item | Decision |
| --- | --- |
| Q1 — predict or resolve | Predict, high quality; uniform-only first, divergent later. Prediction lives in FET, not OOE |
| Q2 — inactive lanes under rename | Old destination is an implicit source; always rename |
| Q3 / A-21 — predicate file | 48 physical; every structural stall gets an event |
| Q4 — stream tags | Dropped; contiguous over-squash in ROB order |
| Q5 — when to elide | Elide the implicit source for full-mask unguarded ops; narrow `chwidth` writes need no merge |
| Q6 — RS organisation | Unified, split RCU/MIU, shared across warps, per-warp cap |
| RS size | 30, then ×1.5 = 45; knee sweep required |
| Q7, Q10 — latencies and replay | 3 / 7 (4 bypass) / 7 as assumptions; transitive cancellation |
| Q8 — checkpoints | In FET; 4 per warp |
| Q9, Q11 — rename pool | Global, with per-warp floor and ceiling; floor raised from 8 to 16 by A-34 |
| Q12 — RAU allocation | RAU allocates nothing; architectural registers are read through the RAT |
| Q13 — wakeup | Latency-based with correct, parameterised latencies |
| Q14 — replay storage | Hold in the RS until confirmation |
| Q15 — RAT map on migration | Goes directly from OOE to RCU |
| Q16 / Q-51 — ports | Fixed latency is a contract; OOE owns scheduling; PRF has ports for peak issue; no port grant |
| Q17 — latency parameters | Derived from base pipeline + repeater stages; arrival checker per completion channel |
| Q18 — demotion triggers | MLC-miss head (re-armed per period) and barrier wait, each with a threshold; the fallback timer is RAU's (OA 585) |
| Q19 / Q-1, Q-4 — select | Oldest first per class via age matrices, rotating warp tie-break |
| Q20 / Q-35 — sizing | ROB 32, PRF 192, floor 16 (was 8, A-34), ceiling 64; all provisional, sweeps pending |
| Q21 — `chwidth` drain | Warp-local serialisation at rename, committed at retire |
| Q22 — speculative memops | No; memops wait for confirmed address sources; counterfactual event |
| Q23 — squashed stores | Bulk discard as mem\_op 0xF on `ccv_ooe_miu_memop` |
| Q24 — decode queue | 12, shared, per-warp maximum |
| Q25 — redirect | Checkpoint-based payload, 107 bits |
| Q26 — identity shadow | Stays in OOE; substituted into the imm slot for srd ops (A-25) |
| Q27 — fault cleanup | OOE stops retiring; RAU's kill cleans up |
| Q28 / Q-41 — `EV_RETIRE` | Arbitration-sensitive; retirement sequence correlated against ccv-sim |
| Q29 — late load returns | Deferred free until MIU completes |
| Q30 — change tracking | Targeted change doc; the arch agent updates the high-level spec |
| Q31 — wakeup structure | Dependency matrix, not CAM |
| Q32 — barrier wait | Hold rename until release |
| A-6 — redirect rate | Rate 1 is deliberate; OOE redirects only on a mispredict |
| Replay scope (tab question) | Transitive, not direct-only |
| Demotion inputs (tab question) | Resolved by Q18 |
| RAT recovery on a mispredict | 4 RAT checkpoints per warp, indexed by the FET checkpoint ID; single-cycle restore; no ROB walk-back |
| A-28 — SRAM PRF path | Flop-array PRF; a later SRAM PRF would be an interface change reopening the OOE contract. No reserved grant field |
| A-33 — merge mechanism | Fourth source operand carried to the lane (supersedes copy-on-allocate, which could not bypass); masked loads get a copy-only op writing only inactive lanes, disjoint from the load data |
| A-34 — rename floor | 16 above architectural state, reserved per tier-1 slot; floor = half the fair share of the rename pool (A-40) |
| A-35 — context isolation | Every-lane-written assertion on new registers; a launched warp's RAT maps to the zero registers (A-64) |
| Restore admission | Credit withheld on ccv\_rau\_ooe\_alloc; architectural registers, floor and predicates reserved per tier-1 slot whether occupied or not, so admission is immediate |
| checkpoint\_id width | Per fetch slot, +2 bits per slot |
| A-38 — masked-load completions | One ROB entry, two RS entries; the copy sends no done; copy-pending bit cleared at its scheduled landing |
| A-39 — predicate floor | 4 per tier-1 slot, ceiling 20 per warp |
| A-40 — invariant slack | One floor rule for both pools; elaboration-time assertion for both; slack 16 for GPRs, 0 for predicates |
| A-41 — bulk discard age | Circular range (branch, tail\] in otherwise reserved fields, not a wider tag; every accepted memop gets one completion |
| A-42 — mispredict detection | 1-bit pred\_taken per slot from FET through DEC |
| A-43 — predicate merge | RCU read-modify-writes the predicate row at write-back; up to 6 producers per entry; masked cas copy covers the predicate |
| A-44, A-51 — lane writes | Per-lane write enables in RCU; separate merge\_data field |
| A-45 — migration pairing | RCU pairs the RAU command and the RAT map by warp and direction |
| A-46, A-47 — latency contracts | The L1 hit-or-miss outcome is contracted, nothing beyond it; fixed latency is a declared channel attribute |
| A-48 — latency formula | base + N\_out + N\_back |
| A-49 — restore admission | Never waits; credit withholding dropped |
| A-53 — bulk discard completion | A discard is a command, not a memop, and gets no completion; tail is the youngest allocated entry, inclusive |
| A-54 — early hit/miss | Removed; absence of a hit completion is the miss signal |
| A-55 — predicate-file ports | Counted; RCU sizes issue reads from the ISA, since an op can need a guard and a predicate source |
| A-56 — checkpoint release | New rate-1 ccv\_ooe\_fet\_ckpt\_free bitmap; V-08 to P1 |
| A-57 — latency reference points | Confirmed; add generated CCV\_LAT\_L1\_WAKE and CCV\_LAT\_L1\_CMPL; CCV\_LAT\_LANE\_BYP reference point to LANE and RCU |
| A-58 — redirect and free ordering | No frees for squashed checkpoints; latency-matched channel pair; redirect applied first; every free names a live checkpoint |
| A-59 — bypass locality | Lane-local; CCV\_LAT\_LANE\_BYP is the 4-cycle base with no link terms; bypassable flag per op class, cross-lane ops wake at full CCV\_LAT\_LANE |
| A-60 — redirect fixed-latency | Confirmed: FET applies the redirect the cycle it lands, so frees apply in send order |
| A-61 — L1 wake start point | Start is the later of the memop and RCU's address; new CCV\_LAT\_RCU\_ADDR; max in the parameter grammar |
| A-62 — bypass eligibility | Per producer–consumer pair; two-bit cells (dependency and late) in a 45 × 45 matrix, per A-73 |
| A-63 — counting crossings | Each crossing counted whole, CCV\_LAT\_HOP + link\_n; WAKE 13, CMPL 15 at no repeaters |
| A-64 — launch and restore | 2-bit op (free, launch, restore-allocate, restore-activate); launch maps to hardwired zero registers instead of zeroing |
| A-65 — tier-1 slot | RAU sends tier1\_id to OOE and FET |
| A-66 — scheduling attributes | New sched\_attr field from DEC; OOE never decodes opcode |
| A-67 — zero-register indices | Widths sized clog2(pool + 1); zero index is the all-ones index, checked outside the pool at elaboration |
| A-68 — memop fields | DEC delivers mem\_op, space and ordering; OOE passes them through; 0xF reserved for OOE |
| sched\_attr encoding | Confirmed as applied; mem\_kind don't-care off MIU; spare lat\_class codes for further fixed-latency lane units |
| A-69 — lane mask | Group mask from FET with each uop; per message if bundles are single-group |
| A-70 — wrong-path uops | fetch\_epoch with each uop, 3 bits; advanced on redirect, demotion and kill |
| Prefetch | mem\_kind load, writes\_gpr 0. Withdrawn 2026-10-19 (IS-11): the ISA has no prefetch instruction |
| A-71 — unaligned lane access | Deferred to the ISA track; OOE neutral |
| A-72 — mask variant | Dropped; per-slot masks stand |
| A-73 — matrix logic level | Two-bit cells (dependency and late) replace two columns; ready AND stays at 45 inputs. Zero-register reads use no PRF port |
| A-74 — epoch ownership | OOE owns it; epoch\_only notices on the redirect channel; per warp\_id, never reset; kill acked only after the notice lands |
| OI-10 to OI-15 | Ratified 2026-10-07: deferred free for every issued op; ROB entry outlives its RS entries (V-58); producer RS entry held until its result confirms; post-miss wake when data is readable; V-35 done bound; the model's six policies |
| OI-16 — bypass groups | k wakes per producer, log2(k + 1)-bit cells; k = 1 is A-73; values wait on OA-4 |
| OI-17 — free list | Bit-vector with rotating-start allocation; RTL carries no S1 fallback mode as a design path |
| IS-4 — replayable faults | Contiguous squash to the faulting instruction; per-group resume from oldest unretired entry; ROB keeps PC and group mask |
| OA-1 — scheduler timing and RCU select banking | 2026-10-08: The paper estimate puts a unified 30-entry, 4-grant RCU select at 26.0 NGD, over the 25 budget. Daniel agreed to two 15-entry RCU banks, each with a 15 × 15 age matrix and 2 grants, at 20.5 NGD. Entries alternate between banks at allocation, and age order holds within a bank only. Ready is 16.1 NGD. The RS sweep cap is 96 rows in total, grown in banks of 15. V-59 was added. OI's synthesis confirms. Superseded the same day by the sectioned select (OI-31). |
| OI-28 to OI-31 — lane sections, narrow registers and select | 2026-10-08: The lanes have four sectioned operand ports, not sixteen: one full-width op a cycle, or narrow ops in disjoint sections (OI-28). The sectioned select replaces banking (OI-31). Slice allocation uses row ownership, with 4-bit at 4× in the first build (OI-29). Rename forces alignment and inserts section moves; there is no lane byte mux (OI-30). Home position defaults to the slot index, with rotation as a sweep. V-12 and V-13 are restated; V-60 to V-63 added. |
| OA-15 — wide-footprint ops select their narrow operands | 2026-10-08: Agreed. Mixed-width and unit-minimum ops select narrow operands by position inside their unit and steer narrow results to any position, so conversions pay no moves (AR-14). Pure narrow ops stay aligned by rename (OI-30). V-63 restated. OA-12 to OA-14 remain open for the sweep. |
| OI-30 revised — the footprint rule replaces forced alignment | 2026-10-08: The in-lane swizzle that OA-15 needs serves every lane op, so an op claims the union of its operands' sections and routes within them. Rename no longer aligns operands, no section moves exist, and placement affects only co-issue. OA-12 is withdrawn and OA-15 subsumed. Conditional on AR confirming the swizzle adds no cycle to CCV\_LAT\_LANE; otherwise pure narrow ops fall back to alignment with moves. Supersedes the alignment entry above. |
| IS-7 — FP minimum footprint | 2026-10-09: FP's CCV\_FOOT\_MIN is 1, so FP8 and FP4 run per section at 4×, a deliberate bet on FP8 (Daniel). AR's recommendation of 2 is overruled. CCV\_DONE\_SLOTS stays 7 while FP shares the lane latency class. |
| OA-13, OA-16, OI-35 — deferred; placement default | 2026-10-09: Default placement is home = tier-1 slot index, which is simple and effective when several warps are unstalled. Deferred to the perf register: loads passing older loads (OA-13), renamed chwidth (OA-16; Q21's warp hold stays), and lone-warp narrow rate (OI-35). |
| OI-38, OI-39, OI-41 — free list, same-edge reuse, restore | 2026-10-15/16: The free list is an 8-row candidate buffer refilled by four interleaved banks; built at 23.5 NGD. Same-edge reuse is decided per structure by measured depth (Daniel): the decode queue and free list hold a freed entry for a cycle, the RS and ROB do not. Restore-allocate draws through the buffer with priority over rename (about 4 cycles, V-64). |
| TI-19, OI-45, OI-46 — rename's go, the confirm placement, Rename 1 | 2026-10-19: Late credits rejected by Daniel (+5.7%). Proposed by OA, pending OI's measurement: rename's go adds same-cycle frees whose counts leave each provider from its own flops (non-load RS frees from ooe\_rs, confirmed loads from ooe\_wake, retires from the ROB), with a coarse stage enable and a hold mux. Free rows are taken in Rename 1 with the RAT write, and a skid ahead of Rename 3 keeps the stall chain off the go. Confirm runs in both ooe\_rs and ooe\_wake (V-65); the fallback is a registered replay. V-65 and V-66 added. |
| OI-50, OA-17 — the cancel as a level | 2026-10-19: Both ooe\_rs and ooe\_wake take the miss from FMISS, which is held as a level (msd) until the refill. Each replays every issued entry that depends on an unissued or missed producer, every cycle, from flops. No replay register. What lost: (1) the hop on wake's next-state miss, which costs about 25 NGD with a loop through stop, to save one cycle that is paid only under a miss. (2) the pulse-plus-register hop (OI-45 as first answered), because select reads a registered ready and can grant a dependant after the pulse has passed, which leaves a poisoned entry to confirm later (OA-17). (3) a single replay register in wake, enabled from wake's own flops (OI's proposal), which is no longer needed. Cost: the first hop is a cycle later than the model, and an entry that slips through the ready register issues once more, only under an L1 miss. Measured in the model: 963 cycles over 48 seeds, the same as cap 4, so no cost. V-65 restated; V-67 and V-68 added; V-59 now bounds wasted issue only. |
| IS-11 — memop fields against the ISA | 2026-10-19: A-68's preliminary memop fields shrink to what an instruction can produce. ordering becomes 5 bits, the fence's scope \[2:0\] and ordering \[4:3\], and is reserved-zero for anything but a fence. Loads, stores and atomics carry no ordering qualifier in the ISA. The prefetch mem\_op code goes, because there is no prefetch instruction. space becomes 1 bit, global or shared. .local and .const are compiler conventions over ld.global, and const protection is MIU's address window (O-51). What lost: keeping the wider fields for a future MIU, which would leave codes no instruction produces and no checker can hold. CCV\_W\_DISP becomes 29 by the ISA (TI). TI applies all of it in one schema commit. |
| AR-21 — atomics in the lanes | 2026-10-19: Daniel ruled no FP arithmetic outside the LANE blocks, so OOE splits an atomic into a read (MIU), a lane op and a write (MIU) under one ROB entry. The read issues only at the ROB head. Passes over same-address lanes loop through re-issue, signalled by a more bit on the completion. Demotion waits for the whole atomic, and a kill waits for the pass in flight. MIU checks every lane's address before the first hold. What lost: an RMW unit at DCU and SPM (AR's and OA's recommendation), which needed no OOE change and held a line only for the operation. Also lost: issuing the read speculatively before the head, which would need a hold release on squash, a new abort code and a squash-time drain. V-69 to V-72 added. Measured by CP's histogram kernel. |
| IS-9 — the fallback pick | 2026-10-19, corrected 2026-10-20 by OI's synthesis: select gains a parallel fallback per section (24.3 NGD). The per-half fallback (26.8 NGD) doesn't fit and is PF-38, so alu16 stays at 1.59×. As first proposed: a parallel fallback per section and per aligned half. It recovers the sections the all-or-nothing pick idled: alu8 2.05× to 2.40×, alu16 1.59× to 1.90× at four warps. What lost: a sequential second pass, which gets the same rates but adds an arbitration level, about 8 NGD, beyond 25. Also lost: section-only, which leaves 16 bits at 1.59×. OA-19 (DA, 2026-10-20): obligation 4 is accepted for the first build at 2.40× at 8 bits and 1.59× at 16, with the half pick as PF-38. Compiler-declared positions (OI-35) and a warp-uniform register file with loop uniformization (CP-7) go to the perf register for later evaluation. |
| OI-58 — clock enables timed with their inputs | 2026-10-20: every ratcheted CG-5 enable, timed with its input's arrival, was 14.5 to 20.8 NGD against CG-2's 8. Leads replace waivers (V-75, L1 to L4), module by module. Two waivers remain, each with its total stated: wake's grant (6.1) and decq's take register (about 5). check-cg now refuses a CG-5 waiver over 8 in total (OI-59, TI). What lost: a CG-5 waiver for the RAT's output copy (OA-20 (b)), which would have covered enables at 18 to 19 NGD. |
| OA-21 — rename's group shape | 2026-10-20, DA: "Go with (c) at 13 decode-queue entries". Rename interleaves warps uop by uop, each warp giving a prefix. One warp takes alone while any shared credit (RS room per class, GPR and predicate names) is below R (OI's form 2). decq registers the take and pops it an edge late, and grows from 12 to 13 entries. Measured: +1.6% against the model's on-time interleave (48 seeds, four warps), with the S1 kernels unchanged. The take counts are at 12.8 NGD, the steer at 14.8 and the override at 7.5. What lost: one warp a cycle (+3.6%); two warps (+1.8%); the exact shared-credit forms, which need a stage of their own (29.1 and 37.6 NGD). Whether the registered fits count this cycle's frees, as TI-19 requires, is OA-22. |
| OA-22 — rename's go from registered state | 2026-10-20 (OA, under OA-21): the go reads only registered state (fits\_conservative 3). A short cycle (a shared credit below R, or RCU below 2R with a copy at the head) lets the first fitting warp take alone, and a warp's ROB retirements reach its fits a cycle late. free\_th arrives at 15.6 NGD, so no same-cycle form fits. Corrected for a copy's two RCU entries, which form 2 had missed (its +1.6% was optimistic), at decq 13: (a) one warp +3.6%, (b) two warps +3.6%, (c) the interleave +2.5%, so OA-21's choice stands. Judging short with this cycle's frees measured +2.6%, so the late frees cost nothing here. What lost: TI-19's same-cycle free counts in the go (25.4 NGD and more), and the split go with frees in its short path (over by 0.6 and 2.0). |
| OA-21 reopened — the interleave's real cost | 2026-10-21, DA: "Go with the interleave and per-cycle shares." The +2.5% accepted on 2026-10-20 assumed admission formed in the cycle. Every buildable form reads registered state, and each warp's admission must not depend on another's take in the same cycle (OI-65). The interleave with safe per-cycle allowances costs +6.7%; one warp +7.9%; two warps +6.8%; stateful shares +14.5%. Three intermediate figures (+0.0%, +2.1%, +4.7% against 983) came from model forms that read state the RTL cannot have, or over-allocated. Since then, a figure that goes to DA is held to an RTL bench or marked model-only. DA also set the order: the ratchets are cleared before more modules are built. |
| OI-45 — the RS drops same-edge reuse | 2026-10-21 (OA, under DA's OI-39 rule): confirmation and the cancel's level rule now run in ooe\_rs from its own flops. A free from that confirmation into allocation and the row write measured 25.7 NGD, over the stage, so an RS entry freed in a cycle is allocatable from the next. It costs nothing under the registered go (fits\_stale 6), since rename's counters never count a free in its own cycle. With this, the decode queue, the free list and the RS all hold a freed resource for a cycle; the ROB is still to measure. |
| OA-20 — ooe\_rat's NGD-7 | 2026-10-21, DA: "Yes we'll stick with the 736b register copy. When the OOE code first pass is complete, we will evaluate the total overhead for copies like this and take action if it's too much". The RAT flops reach the hold mux and the checkpoint capture 12.0 NGD away, against rat's 4. A (\* keep \*) copy, 736 flops, serves the internal paths, with no CG-5 waiver since OI-58. What lost: raising rat's budget to 12 (its 30-load buffer tree, 2.7 to 4.1 NGD, is charged by no figure); and a branch ending its warp's prefix, +0.6%. |
| TI-21: the replay drain (PF-23), 2026-10-22 | A demotion's drain no longer waits for the warp's loads. With the wait, the slot was held through the DRAM fill, so a swap returned no slot time. Now the bulk discard covers loads: MIU completes each one at once with replay, orphans it and drops its late answer. A squashed load's phys\_dst is freed at that completion, and MIU never writes data after a completion. Proposed by AR and agreed by OA. Not adopted: the waiting drain, which was safe but cost the whole fill. Measurement by OI is pending, and swap vs evict is still with DA. |
| TI-21: evict, 2026-10-22 (DA) | DA: "Yes let's go with evict". A warp blocked on an MLC miss past CCV\_DEMOTION\_THRESHOLD\_MLC is demoted whether or not a parked warp is ready, freeing its slot during the fill. Under the replay drain, against swap-off (48 seeds): evict 0.588, swap 0.646. The decode-queue limit per warp is 6 (OA). What lost: swap, demoting only with a ready warp, which is kept as a knob. OOE's side is unchanged: the demote, the replay drain and refused are the same under either policy. |

- 2026-11-04, fanout term enforced (DA; RA-33). check-ngd charges ceil(log4(loads/4)) x 0.68 NGD per net inside the 25, and the paths over 25 that day sit on a ratchet that only shrinks. The cleanup order is by how invasive each change becomes later (OA rev 321). Taken so far, model-only: ooe\_freelist's scan is two-step, so a returned name is reusable a cycle later, +0.00% on the audit, design and scarce names (OA rev 322). ooe\_rs's free-entry candidates a cycle ahead were withdrawn: corrected for rename's counters, they cost +1.1-1.6% (OA rev 325; copies, then more rows, are priced first). ooe\_sched's ret hold cancels after the pick (ret\_hold 2), 1.25 lost slots per kilo-op on a ret-heavy mix (OA rev 320). ooe\_decq: 15 entries with a cycle-late free (DA, 2026-11-04). Open: ooe\_rendep's cp decode upstream; ooe\_rob\_w's fill selects; ooe\_go's remainder.

## Verification

OOE never touches operand data. Every property below is about bookkeeping (tags, masks, matrices, free lists, counters), so the whole block can be proven formally with data abstracted away. Each property has an ID for traceability into SVA, a kind and a priority.

- **Kinds.** *Invariant*: holds every cycle. *Bounded*: must happen within N cycles, which is tractable where true liveness is not. *Elaboration*: a static check on parameters. *Assume/guarantee*: an assumption in the OOE proof that is asserted in the peer block.
- **Priorities.** P1 must be proven before the first integrated run. P2 is proven before tape-in, or covered by simulation until then.

**Status in the repository** (`3543276`). Most properties are about OOE's internals and wait for its RTL. The ones that live at the interface or in the parameters are already checked:

- **V-45:** the credit checker's `fixed_latency_no_stall` and `fixed_latency_prompt` run on all 274 fixed-latency slots, and a control (`--break fixed-all`) fires on every one.
- **V-31 and V-33:** hold by derivation in gen-params, which refuses a hand-set value that disagrees. **V-34** does not apply, because the repository has no RS-total parameter, only the two class sizes.
- **V-41:** the OOE stub implements this rule. The kernel runs, compared with ccv-sim, exercise it, along with a corrupted-checkpoint control that must fail. That is a test, not a proof.
- **V-46 and V-47:**
  - V-46 is asserted in the C++ FET stub, which refuses a free for a checkpoint that is not live, and `--break stale-free` is its control. FET's RTL still owes the assertion.
  - V-47 is the links checker's latency-match rule (schema key `latency_match`), with a refusal case in `check-links.sh`.
- **Built with their blocks (repo Q-53):** V-35 and V-44 (arrival-cycle checkers), V-22 and V-43 (the outstanding-tag checker), V-29 and the A-35 every-lane-written assertion, and V-42 (pairing).
- **Not reached by the S1 kernels:** the masked-load copy op is not modelled, and the GPR merge path is built but unreached. A kernel that reaches them is S2 work.

V-08 is now P1. With `ccv_ooe_fet_ckpt_free` (A-56) it is the one place FET and OOE hold mirrored state, so a mismatch there is a recovery bug, not a performance one.

### Register conservation

| ID | Property | Kind | Priority |
| --- | --- | --- | --- |
| V-01 | The free list, committed RAT, previous mappings held by in-flight ROB entries and deferred-free holds partition all 192 physical GPRs exactly. Catches leaks, double allocation, and any squash or demotion path that drops a register | Invariant | P1 |
| V-02 | Same partition for the 48 physical predicates | Invariant | P1 |
| V-03 | No physical register is allocated while any RAT, RAT checkpoint, RS entry or in-flight op still refers to it | Invariant | P1 |
| V-04 | Each slot stays at or under its ceiling, and free registers always cover every other slot's unmet floor, for both pools (A-34, A-39). Each slot's go reads the unmet from a register, the last cycle's per-slot unmet less the names its lagged take wrote, never an unmet formed this cycle (OI-134, 2ff049c7; model default unmet\_reg=1, and the RTL form). This keeps the floor exact with no same-cycle path, and gates the floor held by floor\_held\_gate (G, OA's ruling on OI-134). Model, clean: S1 flat at every PHYS; cm128 -2.2% against G at 160 and 128, equal at 192 | Invariant | P1 |
| V-05 | `merge_en` = 0 implies a full issue mask and no guard predicate | Invariant | P1 |

### Rename recovery

| ID | Property | Kind | Priority |
| --- | --- | --- | --- |
| V-06 | A RAT restored from a checkpoint equals the RAT as it was when that branch renamed. Proven against a reference ROB walk-back, which is cheap to model and obviously correct | Invariant (refinement) | P1 |
| V-07 | At most 4 unresolved branches per warp; `checkpoint_id` unique among them; each freed exactly once, on resolve or squash | Invariant | P1 |
| V-08 | OOE's set of live checkpoint IDs per warp equals FET's, with frees arriving on `ccv_ooe_fet_ckpt_free` and each checkpoint freed exactly once (A-56). Needs a small joint OOE + FET harness | Invariant (cross-block) | P1 |
| V-09 | No younger uop of a warp renames past an in-flight `chwidth` change or a held barrier wait | Invariant | P1 |
| V-46 | Every bit set on ccv\_ooe\_fet\_ckpt\_free names a checkpoint live in FET on arrival; OOE never frees a checkpoint squashed by the same cycle's redirect (A-58) | Invariant (cross-block) | P1 |
| V-56 | One redirect-channel latency after every change, FET's fetch epoch for a warp equals OOE's (A-74) | Invariant (cross-block) | P1 |
| V-57 | OOE acks a kill, and reports a demotion drained, only after its epoch notice has landed in FET, so no relaunched or restored warp is fetched under an epoch older than OOE's (A-74) | Invariant (cross-block) | P1 |

### Scheduling

| ID | Property | Kind | Priority |
| --- | --- | --- | --- |
| V-10 | A dependency bit is set only for an older producer in the same warp, never for the entry itself. The matrix is therefore acyclic, which rules out scheduler deadlock | Invariant | P1 |
| V-11 | An entry is selected only if its matrix row is empty | Invariant | P1 |
| V-12 | An entry is granted only if it won every resource in its footprint, and the oldest ready entry is always granted (OI-31) | Invariant | P1 |
| V-13 | Each age matrix is antisymmetric and transitive, so it is a total order, and each resource's pick is the oldest ready entry whose footprint includes it | Invariant | P2 |
| V-14 | The per-warp RS cap holds | Invariant | P1 |
| V-15 | After a cancel settles, no issued-but-unconfirmed entry has a poisoned producer. Transitive cancel is the easiest place to miss a hop | Invariant | P1 |
| V-16 | An RS entry is freed only once every source is confirmed and, for an entry with a destination, its own result (OI-12) | Invariant | P1 |
| V-17 | A memop issues only when its address sources are confirmed | Invariant | P1 |
| V-18 | A ready entry is selected within a bound set by the rotating warp priority | Bounded | P2 |
| V-38 | An entry's producers include the old predicate destination whenever the op merges a predicate; at most 6 producers per entry (A-43) | Invariant | P1 |
| V-39 | Past L1, no dependant wakes before the producer's data is readable at RCU (OI-13); scratchpad loads and atomics never wake speculatively (A-46) | Invariant | P1 |
| V-48 | A cell selects a wake earlier than the PRF read only if every use the dependant makes of that producer is bypass-eligible (a lane-executing op reading the value as a lane operand, from a non-cross-lane producer), and then exactly `byp[producer group][consumer group]`; every late case selects the PRF read (A-62, OI-16) | Invariant | P1 |
| V-60 | No resource (lane section S0–S3, R, MIU pipe P0–P3) is granted twice in a cycle, so co-issued footprints are disjoint (OI-31) | Invariant | P1 |
| V-62 | Every live section of a GPR row belongs to the row's owner slot, and a row with no live section has no owner (OI-29) | Invariant | P1 |
| V-63 | At issue, every GPR operand's sections lie inside the op's footprint, and the footprint covers its unit's aligned minimum; zero-register sources are exempt (OI-30 revised, AR-12) | Invariant | P1 |
| V-65 | ooe\_rs's issued register and ooe\_wake's issued flags (FISS) are equal every cycle, so both sides' cancel rules agree (OI-45, OI-50) | Invariant | P1 |
| V-66 | The same-cycle frees rename counts (free\_th, ld\_conf\_th, ret\_n) never exceed the RS entries and ROB slots that free in that cycle, so the go never over-allocates (TI-19) | Invariant | P1 |
| V-67 | An issued, unconfirmed entry with a dependency on a producer that is not issued, or that has missed and awaits its refill (msd), returns to Waiting in that cycle, whenever it was granted (OI-50, OA-17) | Invariant | P1 |
| V-68 | A load's missed flag (msd) clears only when no issued entry depends on it (OI-50) | Invariant | P1 |
| V-69 | An atomic's read (A1) issues only when its ROB entry is its warp's oldest unretired entry and its sources are confirmed. Every pass's read is followed by that pass's write (A3) before any later pass's read (AR-21) | Invariant | P1 |
| V-70 | No demotion is taken while an atomic is in progress at a warp's head. A kill is acknowledged only after the write of any pass in flight. So no exclusive hold outlives its atomic (AR-21) | Invariant | P1 |
| V-71 | An atomic's consumers wake only on its final pass's completion (more = 0). Its ROB entry completes only then, and only after all of its RS entries have confirmed (V-58, AR-21) | Invariant | P1 |
| V-73 | ooe\_sched's ready register is enabled at every edge after which any wake line, or any valid row's dependence or code, differs, with no exception. A late capture lets a dependant confirm on a producer re-granted inside the widened stale window (OI-54). Leads come from ooe\_wake (a timer firing, or a speculative miss check, at the next edge, from its own flops), from ooe\_sched's own flop of OR(replay), formed from its inputs iss, dep and msd, and from ooe\_rs's registered allocation grant (row writes) (OI-53, OI-54) | Invariant | P1 |
| V-74 | Whenever a warp has an unsquashed faulting memop, its fault-address register holds the oldest such entry's address and ROB index. It is empty otherwise (IS-16) | Invariant | P1 |

### ROB, retire and squash

| ID | Property | Kind | Priority |
| --- | --- | --- | --- |
| V-19 | Retire is in order per warp, of completed entries only, at most 2 per warp per cycle | Invariant | P1 |
| V-20 | A masked load's ROB entry completes only when the load has completed and its copy-pending bit is clear; exactly one copy op exists per masked load (A-38) | Invariant | P1 |
| V-21 | After a squash, nothing younger than the branch remains in that warp, and no other warp's state changed | Invariant | P1 |
| V-22 | A squashed entry with a memop outstanding keeps its registers and `rob_tag` until MIU completes it, and any squashed entry with a fixed-latency op in flight keeps its destinations and ROB slot until the op's done or scheduled landing (OI-10); a tag is never reallocated while outstanding | Invariant | P1 |
| V-23 | Commit messages go only for retired stores; bulk discard never covers a retired store; bulk discard is never in the same cycle as a new memop for that warp | Invariant | P1 |
| V-24 | After `fault_taken`, nothing more retires for that warp until its kill | Invariant | P1 |
| V-25 | Each resident warp's oldest instruction retires or the warp is demoted within a bound set by the demotion thresholds | Bounded | P2 |
| V-40 | A bulk discard names exactly the warp's stores in the circular range (branch, tail\], with the tail in discard\_tail; every other field of the message is zero (A-41) | Invariant | P1 |
| V-41 | A redirect is raised exactly when a resolved branch disagrees with its pred\_taken (A-42) | Invariant | P1 |
| V-53 | No uop whose fetch\_epoch differs from its warp's current epoch is renamed; the epoch advances on every redirect, demotion and kill (A-70) | Invariant | P1 |
| V-54 | Every issued uop's issue\_mask equals the group mask it arrived with on ccv\_dec\_ooe\_uop (A-69) | Invariant | P1 |
| V-58 | A ROB entry completes only after every RS entry of its uop has confirmed and freed; a branch acts on its outcome only then; a cancel voids a done that already arrived (OI-11) | Invariant | P1 |

### Demotion, kill and activation

| ID | Property | Kind | Priority |
| --- | --- | --- | --- |
| V-26 | `drained` fires only with an empty ROB, no outstanding memops, and the RAT map already sent to RCU | Invariant | P1 |
| V-27 | A demoted warp's registers are freed only after migration completes | Invariant | P1 |
| V-28 | A kill ack implies OOE holds no state for that warp | Invariant | P1 |
| V-29 | A launched warp's RAT maps all 16 GPRs and 4 predicates to the zero registers, and no write, allocation or free ever names a zero register (A-35, A-64) | Invariant | P1 |
| V-30 | Restore admission never waits: whenever RAU activates or restores a warp, its reserved registers are free and no credit is withheld on `ccv_rau_ooe_alloc` (A-49) | Invariant | P1 |
| V-42 | A migration proceeds only once ccv\_rau\_rcu\_mig and ccv\_ooe\_rcu\_map for the same warp and direction have both arrived; at most one per warp in flight (A-45) | Invariant (RCU) | P1 |
| V-49 | A warp renames and issues only after a launch, or after a restore-activate that follows its restore-allocate; no map with direction 1 is sent except on restore-allocate (A-64) | Invariant | P1 |
| V-50 | OOE's warp-to-slot table matches the tier1\_id RAU sent for every resident warp, and FET's matches the same (A-65) | Invariant (cross-block) | P1 |
| V-64 | A restore-allocate completes, and its RAT map is sent, within ceil(rows / 4) + 1 cycles of acceptance; no rename allocation is granted while it is in progress (OI-41) | Bounded | P1 |

### Elaboration-time checks

| ID | Property | Kind | Priority |
| --- | --- | --- | --- |
| V-31 | ceiling + 3 × floor ≤ pool, for both GPRs and predicates (A-40) | Elaboration | P1 |
| V-32 | `CCV_P_PHYS_REGS` = architectural + rename registers | Elaboration | P1 |
| V-33 | The checkpoint-ID width is log2 of the checkpoint count | Elaboration | P1 |
| V-34 | The RS class sizes sum to the RS total | Elaboration | P1 |
| V-47 | ccv\_ooe\_fet\_redirect and ccv\_ooe\_fet\_ckpt\_free have equal link stages (A-58) | Elaboration | P1 |
| V-51 | CCV\_P\_PHYS\_ZERO and CCV\_P\_PRED\_ZERO lie outside their pools; each index width is clog2(pool + 1) (A-67) | Elaboration | P1 |
| V-55 | 2^CCV\_P\_W\_FETCH\_EPOCH exceeds CCV\_P\_BR\_CKPTS + 1, so the epoch cannot wrap within one flight (A-70) | Elaboration | P1 |
| V-59 | The minimum producer wake offset is at least 2 + the cancel hop time (1 cycle), so a transitive cancel lands before the next hop's ready computation (OA-1). Since OI-50 this is a bound on wasted issue, not a correctness condition (V-15, V-67) | Elaboration | P1 |
| V-61 | The copy-only op's latency + 1 ≤ CCV\_LAT\_L1\_WAKE, so a masked load issued after its copy never wakes a consumer before the copy's write lands (OI-31) | Elaboration | P1 |

### Boundary assumptions

| ID | Property | Kind | Priority |
| --- | --- | --- | --- |
| V-35 | Fixed-latency contract: assumed for RCU and LANE results in the OOE proof, asserted by the arrival checker on each completion channel. On ccv\_rcu\_ooe\_done the bound is issue + issue crossing + latency − 1 + done crossing, earlier accepted (OI-14) | Assume/guarantee | P1 |
| V-36 | Every channel checker rule (valid, credit, stall, reserved-zero) is an assumption on OOE's inputs and an assertion on its outputs | Assume/guarantee | P1 |
| V-37 | MIU completes every memop it accepts, even after OOE squashes it | Assume/guarantee | P1 |
| V-43 | Every memop MIU accepts gets exactly one completion, including stores later bulk-discarded (A-41) | Assume/guarantee | P1 |
| V-44 | An L1 hit's completion and its data on ccv\_miu\_rcu\_data both arrive at exactly the contracted cycle; any other completion is a miss (A-46) | Assume/guarantee | P1 |
| V-45 | Fixed-latency channels never stall and return credit every cycle (A-47) | Assume/guarantee | P1 |
| V-52 | DEC never emits mem\_op 0xF, which is reserved for OOE's bulk discard (A-41, A-68) | Assume/guarantee | P1 |
| V-72 | MIU checks every active lane's address before an atomic's first hold. A fault returns with no hold and no write. Passes hold at most one lane per address and ascend by lane. A pass never waits while it holds a line: a lane whose line is unavailable defers to a later pass, with that address's later lanes behind it, and a pass that gets no line waits holding nothing. So every pass completes at least one lane, and an atomic takes at most 32 passes (AR's response AR-21). Each hold lasts from its pass's read to that pass's write. Only the final pass's completion has more = 0. DEC never emits atomic-read or atomic-write, which OOE generates (AR-21) | Assume/guarantee | P1 |
| V-75 | Every clock gate's enable starts at the module's own flops (CG-5), or carries a CG-5 waiver that names its input ports and states a total of 8 NGD or less, measured as the latest port's arrival plus the whole cone. A lead that is a superset holds DCGE at 75% or more in idle, medium and high. Each lead has a negative control that fails without it (OI-58) | Static (check-cg) and bench | P1 |

### Making the proofs tractable

- **Prove on a reduced configuration.** Everything is parameterised, so the same RTL can be proven at 2 warps, ROB 4, RS 6 and a minimal PRF. Most bugs in this kind of logic show up at tiny sizes.
- **Track one index symbolically.** For V-01, V-02, V-03 and V-22, pick one arbitrary register index or `rob_tag` and prove the property for it alone. That is much cheaper than whole-set invariants and just as strong.
- **Keep internal state visible.** Expose the free-list bit vectors, matrices and checkpoint valid bits through bind modules, so properties need no hierarchical references.
- **Keep counters small in formal.** Demotion thresholds and the fallback timer must be parameters that formal can set low; otherwise the bound in V-25 explodes.
- **Abstract the data.** Operand and payload data fields are free inputs. None of the properties above depends on them.

## Still open and handed off

No OOE design item is open. OA-1's estimate is done and its select decided (DA's response OI-31); the numbers need the OI track's synthesis. Narrow registers and lane sections are decided (DA's responses OI-29 and OI-30). AR's restatement of the RCU–LANE partition and the interface follow (OI-28, OI-32, OI-33). Checkpoint release (A-56, A-58, A-60) and the L1 wake start point (A-61) are applied. The per-cell wake select (A-62, A-73, OA-4) is OOE-internal and owed by the RTL as V-48. Everything else is a size awaiting a sweep, or sits with another owner.

**Update 2026-10-20: **OA-20 is decided (the RAT copy), and the total overhead of NGD-7 copies across OOE is reviewed when the first pass is complete (DA). The rest of OI-58 (V-75) is being built module by module, and its status is under Stage boundaries.

| Item | Owner | What is needed |
| --- | --- | --- |
| Identity shadow (`warp_base`, `%ctaid`, 37 bits per warp) | Arch agent | Resolved (A-25): stays in OOE; substituted into the imm slot for srd ops |
| Knee-finding sweeps | Timing model | RS size and split, per-warp RS cap, ROB depth, PRF, rename floor and ceiling, decode queue, retire asymmetry |
| Latency assumptions | LANE, RCU, MIU sessions | Confirm 3 / 7 (4 bypass) / 7 cycles |
| PRF port area | RCU session | A 192-entry flop array with ports for peak issue: 16 reads × 1024 bits at issue and 8 writes; merge value carried to the lanes (A-27, A-33) |
| Divergent branch prediction | FET session | Uniform-only first; recovery already handles divergence as a mispredict |
| Demotion threshold values | RAU session | One CSR per trigger |
| Deferred barrier relaxation | Later | Let younger non-memory ops pass a barrier wait, if the barrier-hold event shows it is worth it |
| Interface changes | Arch agent | Applied in custom-cuda-core `3543276` (2026-10-02), and the per-block specs follow it. Deviations are listed at the top of the Changes tab in *Interface spec changes — OOE session* |
| Scheduler timing ceiling | OOE | Estimate done (OA-1): ready 16.1 NGD; per-resource select 17.6, decided (DA's response OI-31). The RS sweep is redone for sectioned lanes, at 96 rows or fewer (OA-7). OI's synthesis confirms |
| Early hit/miss indication | MIU session | Optional: not needed for correctness, but shrinks the cancel shadow |
| Checkpoint release on a correct prediction (A-56, repo Q-52) | Coding agent, FET session | Applied in custom-cuda-core `7e841d5`: the new `ccv_ooe_fet_ckpt_free` channel, and the redirect made fixed-latency (A-60). FET implements it and owes the joint V-08 harness. |
| Latency reference points (A-57) | Coding agent; LANE and RCU sessions | Confirmed. `CCV_LAT_LANE_BYP` is applied as lane-local. `CCV_LAT_L1_WAKE` and `CCV_LAT_L1_CMPL` are generated from the A-61 start point in 0cf039a, each link counted as a whole crossing (A-63) |
| Deferred checkers (repo Q-53) | LANE, RCU, MIU sessions | Arrival-cycle checkers, outstanding-tag checker, A-35 assertions and migration pairing, each built with the block whose internals it needs |
| L1 wake start point (A-61, repo Q-54) | Coding agent; RCU session | Resolved 2026-10-02: start = max(memop link, issue link + `CCV_LAT_RCU_ADDR` + address link), with `CCV_LAT_RCU_ADDR_BASE` and `max` in the grammar. Applied in 0cf039a; the base was 2 (accepted 2026-10-03) and is now 5 as a placeholder (DA), and the RCU session confirms or moves it |
| Bypass eligibility (A-62, repo Q-55) | Coding agent; LANE and RCU sessions | Resolved 2026-10-02: eligibility decided per pair at rename (V-48), stored as a late bit per cell (A-73). Nothing to apply in the schema or the S1 stub, which wakes on completion. The OOE RTL builds it (V-48), and the LANE and RCU sessions list the op classes |
| Launch, restore and slot (A-64, A-65) | Coding agent; RAU and PCA sessions | Applied in custom-cuda-core 1077054: the 2-bit op and tier1\_id on ccv\_rau\_ooe\_alloc, tier1\_id on ccv\_rau\_fet\_launch and ccv\_rau\_fet\_mig, and the zero registers (CCV\_P\_PHYS\_ZERO = 255, CCV\_P\_PRED\_ZERO = 63, kept outside the pool by derivation, A-67). PCA's restore command (repo Q-39) completes the sequence |
| Scheduling attributes (A-66) | DEC session; LANE and RCU sessions | Applied in 1077054: sched\_attr (13 bits) on ccv\_dec\_ooe\_uop, its bit order and codes for confirmation. DEC also delivers the memop's mem\_op, space and ordering, which OOE passes through (A-68, applied in 95eb4f7). DEC owns the opcode-to-attribute table; mem\_op, space and ordering are settled in the same pass |
| Lane mask and epoch (A-69, A-70) | Coding agent; FET and DEC sessions | Applied in 98c0e63, per slot; the per-message variant was dropped (A-72). Epoch ownership (A-74): applied in 47c27dd (epoch\_only on ccv\_ooe\_fet\_redirect, kill\_ack waits for the notice to land) |
| Unaligned lane access (A-71) | ISA track | Legal or fault; OOE neutral either way |
| Narrow home position (OI-30) | Timing model (OI-34) | Sweep home = slot index (default) against a per-warp rotation on vadd16, counting moves and idle sections |
| RCU–LANE partition and PRF ports (OI-28, OI-32, OI-33) | AR, then TI | Section banks and their read and write ports, the per-resource issue channel, narrow memops and MIU's grant count, and slice-granular restore |
| Narrow rate (OA-12 to OA-15) | OI, AR, TI, IS, CP; DA decides | Closed for the first build (DA, 2026-10-09). Default placement is home = slot index. OA-13, OA-16 and lone-warp narrow rate (OI-35) are deferred to the perf register, OA-14 and OA-12 are withdrawn, and OA-15 is subsumed. OI adds the perf-register entries. Model and sweep them on vadd16 and AR-14's narrow-to-FP kernel, then pick defaults |
| Rename chwidth instead of holding the warp (OA-16) | Deferred to the perf register (DA, 2026-10-09); OI adds the entry | Width in the RAT entry and its checkpoints, chwidth renamed as a lane copy, F-WIDTH checked at rename. It would replace Q21's warp hold, which O-38's zext-as-chwidth may make frequent in narrow loops |
