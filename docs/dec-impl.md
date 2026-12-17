# DEC implementation: handoff to the DEC implementation session (EI)

FA (the FET and DEC block architect) wrote this for the session that builds
DEC's cycle-accurate model, and later its RTL. It points at the spec rather
than restating it. Where this file and the spec disagree, the spec wins;
raise the disagreement as an EI row with FA in Needs.

Its twin, [`fet-impl.md`](fet-impl.md), is fuller. Its sections 1, 2, 4, 8
and 9 apply to EI as written, with FI read as EI, FET as DEC, sim/fet/ as
sim/dec/, `makeFet` as `makeDec` and `CCV_FET_IMPL` as `CCV_DEC_IMPL`. Read
it first. This file holds what differs.

**Status.** FA's spec for DEC is at cycle-model depth: the DEC tab of the
per-block specs, D1 to D10, after grilling rounds 3 to 5 (FA-20, FA-22,
FA-23) and an independent read done as the model's author would do it. **D10
wins over older text in the tab, then D9.** The RTL partition is FA's next
phase.

---

## 1. What DEC is, in one paragraph

Four tier-1 slots' instructions land on `ccv_fet_dec_instr`, up to 8 a cycle.
X decodes each through `ccv_op_attr(opcode)` (ops.json's generated table),
cracks it under a per-slot cursor, and writes decoded uops into the slot's
buffer. E sends up to `CCV_DECODE_WIDTH` = 6 uops a cycle on
`ccv_dec_ooe_uop`, chosen round-robin from a pointer that moves every cycle.
Landing to send is 2 cycles, with a bypass when the slot's buffer is empty.
DEC drains on a demotion, flushes only on a kill, and drops nothing for a
stale epoch: OOE drops it and returns the credit.

## 2. Reading order

1. CLAUDE.md, [`fet-impl.md`](fet-impl.md), then this file.
2. The DEC tab (live; pinned copy at
   `docs/design-snapshots/dec-spec.md`): D10, D9, then D1 (pipeline), D2 (buffering, the emit-flop
   hold), D3 (cracking), D4 (faults), D5 (the O-97 serial codes), D6
   (structures), and the paragraph on flush, kill and ack.
3. The FET tab's F13 and F14 (what FET sends, and the credit contract).
4. `sim/skel/kernel.cpp`, class `Dec`: the stub EI replaces.
5. `params/ops.json` and the generated `sim/generated/ccv_ops.h`.

## 3. The model's rules that are easy to get wrong

- **Credits.** DEC's only credit state is the generated link counter on
  `ccv_dec_ooe_uop`, whose depth is `CCV_P_DECQ` (15). It runs short
  routinely: the per-warp caps sum to 4 x 7 = 28 before the borrow. So the
  emit-flop hold (D2) is a functional path. A uop without a credit stays in
  E's flops, and every younger uop of its warp waits. It is live because DEC
  holds at most 6 uops (AR 553 (3), AR 554, OA 695). There is no
  assertion that DEC never holds for a link credit. X decides at t+1 from the registered
  count less E's sends at t+1; returns landing at t+1 count from t+2.
- **Selection.** Slot p sends whole instructions in order, as many as fit,
  then the next slots fill the rest. Any slot may send part of a crack. A
  pair is never split. The pointer advances every cycle.
- **Fault uop.** One uop with cause 1 (F-FETCH) or 2 (F-ILLEGAL); fetch beats
  illegal; every other field zero, `pred_we` included (OA 690). An illegal
  guarded instruction faults whatever its guard.
- **Clock reads.** `srd` selectors 4 to 7 decode to `imm_kind` 7 with the
  selector in `imm[1:0]` (TI-844); DEC reads no clock.
- **Kill.** kill_valid lands at t and the mask at t+1. DEC clears at t+2,
  returns each dropped instruction's credit to FET at once, and drops
  arrivals for a warp in the held mask until its ack.
- **No launch flush.** DEC has no launch input. It asserts a slot's buffer
  is empty when a new warp_id first arrives for a tier1_id.

## 4. The M0 bar (DEC D9, AR 549)

Gated; every assertion and microtest has a negative control that must fail.

1. Every kernel passes in both hosts, with the oracle's per-lane checks and
   coverage bins.
2. Directed microtests, exact, in both hosts and from params: landing to
   send = 2; a pair never split; a crack spanning cycles; all four warps at
   their full share at once, so the link counter runs out (AR 554); the kill
   ack within `CCV_DEC_KILL_ACK_BOUND`.
3. Assertions: the pointer slot sends when it has 2 credits; DEC's queue
   within FET's counters; FET's credit conservation (spans both blocks); the
   empty buffer at a new warp_id; the fault uop's zero fields (OI's, on
   OOE's side).
4. Coverage: a kill with a pair half-selected; a kill with a crack
   mid-cursor; a stale-epoch group in flight as a redirect lands; an
   emit-flop hold; a hold beside another warp's send; a hold across a
   demotion's drain.
5. Knob: `CCV_DEC_SEL` (`rr` or `oldest`), default rr, out of reported runs
   but its own experiment.

## 5. Open rows, and the default the model takes until each closes

| Row | Owner | What is open | Model's default |
|---|---|---|---|
| FA-10, TI-836 | TI | ops.json `slots` and `fet_kind` | Landed by TI (TI-847, 59caf4841, in TI's next gated push): read the generated table; `slotsOf()` is the shared slot count. Until that push merges, EI reuses the stub's decode. |
| TI-842 | TI | `uop_class` as an ops.json column; CCV_L_W_CLASS derived | The stub's class decode until it lands. |
| FA-23 (1) | TI | CCV_DEC_KILL_ACK_BOUND = lat(ccv_fet_dec_instr) + 3 past kill_valid's landing, (the broadcast lands the same cycle everywhere, H = 0) | Applied by TI (TI-849, a2db0e312): CCV_DEC_KILL_ACK_BOUND = 5; the old +4 is withdrawn. |
| FA-10 (2) | TI | the DEC stub's guarded-arrive crack and its control | The DEC tab's D3 as written (OA 686). |

## 6. Gate sections EI needs (rows FA raises for IN)

- `dec_unit`: the model's unit tests and microtests.
- `tools/gate-scope.py`: map sim/dec/ and test/dec/ to skel, kernel, svh,
  links, top and dec_unit.
- Later, with the RTL partition: rtl/dec/ to lint, cg, ngd, stage and the
  formal flow. X's logic depth is estimated at 18 of 25 NGD (D9).
