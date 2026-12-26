# RCU model: what it does beyond the spec, and its events

The RCU's cycle model is `sim/rcu/`. `rcu_core.{h,cpp}` holds the timing and
every structure. `rcu_block.cpp` holds the ports and oracle checks.
`rcu_test.cpp` holds the unit tests, which `sim/rcu/run-tests.sh` runs and the
gate's `rcu_unit` section runs. `CCV_RCU_IMPL=model` runs the model in both
hosts. The stub stays the default until RI reports M0 (`docs/rcu-impl.md`,
section 6). The spec is the RCU architecture doc (`docs/rcu-arch.md`, pinned
copies in `docs/design-snapshots/`). Owner: RI.

## Interims (each to be deleted when its cause lands)

| What | Why | Deleted when |
|---|---|---|
| `Config::full_row`, on in this build (`CCV_RCU_FULL_ROW=0` runs the spec's secmask) | AR-24's interim: SW, MW and RW write all four banks of the row, zero-extended above the element (RI-5, RA rev 64) | the footprint build, with the lanes' swizzle |
| call's link from ccv-sim's record (`rcu_block.cpp`, marked INTERIM) | RA-18 (imm_kind 6, OOE's pc + length) has not landed. This is the one oracle read that decides a value, and it mirrors the stub (CP-9, AR-22). | RA-18's TI/OI landing (RI-7) |

Choices the spec left open (RI-6, taken by RA rev 64):

- A kill that drops several pairing entries returns one credit a channel a cycle, from a pending count.
- A kill's drops are owed as rcu_mig's: an entry queued at the kill drops at K+1 (mq_kd/cq_kd), a map or command
  of a killed warp landing after it drops a cycle after it lands (mq_ld/cq_ld), and each is counted (mkc/ckc) and
  joins the release a cycle later, so a drop the model finds in cycle c is owed from c+2. A pair picked before the
  kill still launches in K (dlp/rlp), its credits as a launch's; only if it does not launch does it drop with the rest.
  Controls kd-early and kpick-drop (test/rcu/run-lockstep.sh) break each.
- A landing takes rcu_mig's entry, the lowest free of the cycle before's next valids; an entry a kill or late drop
  frees stays taken a cycle longer than the model's queue holds it. The demote pick takes the lowest map entry with a
  matching command, and its lowest command entry, not the oldest (OI-395); the restore pick stays by age; control pick-oldest
  (stream_at300_po, stream_at140) picks the demotion by age.
- The FIFO pops one entry a cycle, and a restore write's pop goes first.
- A PL write with merge_en = 0 takes 0 as the old value.

## Trace events (schema/events.json, ids 33-47)

`rcu_block.cpp` packs the core's four-field events (`rcu::Ev`, which the
unit tests read) into the schema's three fields. No RCU event names a single
instruction, so uid is 0. `CCV_RCU_EVLOG=<file>` writes the core's own form, one
event a line, and after each GPR_WRITE a `gpr_row` line: the row as that write
leaves it, every lane in hex, which no trace event carries. The RTL lock-step
(`test/rcu/run-lockstep.sh`) compares the log with the events `test/rcu/evmon.py`
derives from the RTL's state, the rows' values included.
`CCV_RCU_STATS=<file>` writes the core's counters as JSON at the end of a run
(as OOE's `CCV_OOE_STATS`): op counts, bypass selects, operand reads
forwarded from MW (`rsrc_fwd`), migration rows, waits and restore holds, and
the dones sent by done slot.

| id | event | a | b | c |
|---|---|---|---|---|
| 33 | GPR_WRITE | row | lane mask | port << 4 \| section mask (LW 0, SW 1, MW 2, RW 3, RS 4) |
| 34 | PRED_WRITE | predicate row | the row's value after the write | port (PL 0, PM 1, PR 2, PC 3, PG 4) |
| 35 | BRANCH | ROB tag | branch mask (taken is != 0) | aux, below |
| 36 | GUARD_FWD | issue slot reading the guard | MIU slot whose PM write it takes | predicate row |
| 37 | RSRC_FWD | R source (0, 1) | MIU slot whose MW write it takes | row |
| 38 | BYPASS_SEL | issue slot | source port (0, 1, 2) | select \| footprint << 8; select = 1 \| lead << 1 \| (age - 3) << 3 for every class (TI-1015); an integer producer forwards from age 3, any other from 4 (AR 636) |
| 39 | KILL_DRAIN | warp mask | epoch | KILL_DRAIN loaded |
| 40 | KILL_ACK | epoch | | |
| 41 | MIG_PAIR | warp | direction (0 demote, 1 restore) | |
| 42 | MIG_ROW_OUT | warp | migration row sent | |
| 43 | MIG_ROW_IN | warp | migration row written | |
| 44 | MIG_WAIT | warp | next row | 0 R holds R2 or RW; 1 no rcu_pca_mig credit or a stall |
| 45 | RESTORE_HOLD | warp | | |
| 46 | RESTORE_DONE | warp | | |
| 47 | IDLE | 1 idle, 0 busy | | |

**aux (BRANCH, c):** set only for ret. It is the lowest active lane's
return address (rs). The branch mask is then the active lanes whose rs
equals aux. For bra and call it is 0.

**nanowait and mwait (OI-386, TI-815):** RKind Wait, executed in R. The done
(slot 5) carries the lowest active lane's rs as aux, 0 when no lane is
active, as ret's. branch_mask is issue mask AND guard, as a guarded
barrier's (OI-387, TI-816), the lanes OOE parks; branch_taken 0, no write, no
BRANCH event. The lockstep's wait_aux and wait_bm controls
(CCV_RCU_BREAK=wait-aux-zero, wait-bm-zero) zero each and must diverge.

KILL_ACK is logged in the first cycle that `killQuiet()` holds after a kill:
the drain counter is 0 and no FIFO entry is dead or of a killed warp
(rcu_mig's hold_k). A FIFO row of a killed warp goes dead as rcu_mig's kd
marks it: from K+1, and never in the cycle it lands, so a row landing after
the kill pops a cycle after it entered the FIFO.

GUARD_FWD is RCU reading an MIU predicate write in the same cycle (MIU to RCU).
The schema's doc, "forwarded to an MIU slot", has the direction reversed.
RI asked TI to correct it.

## Negative controls in the unit tests

Each control prints `control <name> caught` when the model refuses its
hazard. There are eight: lane-missing, lane-early, byp-int-age2, byp-age3,
guard-hazard, v60, mig-row-order, restore-zero. byp-int-age2 issues an
integer producer's dependant at age 2, below CCV_LAT_LANE_INT_BYP, and
byp-age3 an FP producer's at age 3, below CCV_LAT_LANE_BYP: the forward
point is the producer's class's (bypass_group; AR 636, RA-285). (lead-rsrc-swap went with lead_r_src0/1:
R0 and R1 are read in A from the payload's phys_src, RA-39 as OA rev 336
took it.) The run ends in `rcu-test: PASS (0 failures)`.

## The kill drain at kernel level (M4)

`CCV_RCU_KILL_DRAIN_CUT=<n>` shortens the model's kill drain by n cycles
(`Config::kill_drain_cut`). The spec asks for the kill checker to run at
KILL_DRAIN − 1 and fail on some kernel whose kill lands with an SFU op in
flight. On 2026-11-05 no kernel could make it fail. At cut 1 and at cut 15
(drain 0), every kill kernel passed with no check failure: roconst, rolimit,
rolaunch, rogated, rokill, addrhigh, addrneg and divchw. Each kill follows a
memory fault, and RCU is already idle when it lands (the model's `idle` event
comes 6 to 13 cycles before `kill_drain`). The bound is therefore not
exercised at kernel level, and its margin is the whole drain (15 at these
links). Two things would close it: a kernel whose fault lands with an SFU op
in flight, and a checker that fails on any done or register write of a
killed warp after RCU's ack. Both are TI's (see the RI tab).
RTL holds the bound in `test/rcu/kill_tb.cpp` instead, where
`--control drain` (KILL_DRAIN − 1) must fail.
