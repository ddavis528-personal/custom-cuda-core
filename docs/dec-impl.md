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
FA-23) and an independent read done as the model's author would do it, then
D11 and D12, the answers to EI's, TI's and AR's rows. **D12 wins over D11,
D11 over D10, then D9; where this file predates D11 or D12, they win**
(refreshed on EI-11). **The RTL partition is D13** (FA, on EI-18): dec_slot
(four instances, one unit), dec_emit and dec_ctl; start at its item 11.
Its item 12 (FA, on EI-21, rev 67) wins over items 5 and 7: X splits into
X1 (the decoder) and X2 (dec_x and the write), take-to-send is 3,
warp_id is a lead field, and the heads are budgeted out 7 / in 12.
**D14 (FA, on EI-23, rev 71) wins over D7, D10 (2) and D13 items 6 and 7:**
two heads a tier-1 slot, the picks decoded in E, then (c2) if it closes
at 25 flop to flop, else (c1)'s maps a cycle early under its bypass,
remainder and conservative-credit rules. **D15 (FA, on EI-24, rev 72) wins
over D14 (2):** the 8 offered heads flopped in dec_emit at X2, the picked
entries at E, the sorted index list made across X1/X2, and a killed flop per
head in dec_emit for the kill at E.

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
   `docs/design-snapshots/dec-spec.md`): D12, D11, D10, D9, then D1 (pipeline), D2 (buffering, the emit-flop
   hold), D3 (cracking), D4 (faults), D5 (the O-97 serial codes), D6
   (structures), and the paragraph on flush, kill and ack.
3. The FET tab's F15, F14 and F13 (what FET sends, the credit contract, the
   wrong path).
4. `sim/skel/kernel.cpp`, class `Dec`: the stub EI replaces.
5. `params/ops.json` and the generated `sim/generated/ccv_ops.h`.

## 3. The model's rules that are easy to get wrong

- **Credits (D11 (4), D12 (7)).** Each of the six output slots of
  `ccv_dec_ooe_uop` has its own generated link counter; `CCV_P_DECQ` is
  OOE's queue behind them, not a DEC counter. DEC places the selected uops,
  in selection order, on the output slots that hold a credit, ascending,
  skipping a slot with none. X selects at t+1 against the credited slots E
  will have at t+2 (registered counters less E's sends at t+1), so E never
  holds: a uop without a credit waits in its slot's buffer, and every
  younger uop of its warp waits behind it (D11 (5); the old emit-flop hold
  is withdrawn).
- **Decoder's buffer credit (D11 (7)).** One entry per `ccv_fet_dec_instr`
  credit; an instruction's credit returns the cycle its last uop is loaded
  into E. Per-warp bound: max(`CCV_P_DECQ_WARP_MAX`, the largest held
  instruction's slots), with the stronger assert that past the cap every
  uop is one instruction's sibling (D11 (6), D12 (15)).
- **Selection.** Slot p sends whole instructions in order, as many as fit,
  then the next slots fill the rest. Any slot may send part of a crack. A
  pair is never split, and a waiting pair sets the pair-wait flag (D12 (5),
  (8)). The pointer advances every cycle.
- **Decode (D12 (1)-(4), (14), (17)).** TI's generated encoding table (one
  table for FET's predecode, DEC and the RTL; `encOfWord` over `kOpEnc` in
  the skeleton, `ccv_op_attr` in RTL): a word is legal when it matches
  exactly one row's fixed mask and value and every `operand_ranges` field
  holds an allocated value. Anything else is F-ILLEGAL, O-100's spare bits
  and unread register fields included. D12 (10)'s assert: no F-ILLEGAL word
  matches an unclaimed record.
- **Fault uops (D11 (9)).** Cause 1 (F-FETCH) or 2 (F-ILLEGAL); fetch beats
  illegal. DEC sends as many identical fault uops as FET counted slots for
  the instruction (an unknown opcode counts 1 on both sides). Kept:
  warp_id, fetch_epoch, pc, group_mask, ilen, cause, and on F-FETCH
  imm[15:0] = instr[15:0] (D12 (9)); every other field zero. An illegal
  guarded instruction faults whatever its guard. An empty chwidth.multi or
  ld.pred/st.pred mask is one sibling, not a fault (D12 (13)).
- **Wrong path (D12 (18), FET F15 (17)-(18)).** A wrong-class word whose row
  the stubs downstream refuse becomes one F-ILLEGAL uop that never retires.
  Under the model that conversion sits in the host wrapper (TI's
  `wrongPathRefused` hook), never in dec_core, and is removed at stage 4.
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
   their full share at once, so the output credits run out (AR 554), and its
   two-warp pair variant (D12 (6)); the kill ack within
   `CCV_DEC_KILL_ACK_BOUND`.
3. Assertions: the pointer slot sends when it has 2 credits; DEC's queue
   within FET's counters; FET's credit conservation (spans both blocks); the
   empty buffer at a new warp_id; the fault uop's zero fields (OI's, on
   OOE's side).
4. Coverage: a kill with a pair half-selected; a kill with a crack
   mid-cursor; DEC's stale-epoch proxy (D11 (10)); a ready head with no
   credited output slot; a wait beside another warp's send; a wait across a
   demotion's drain (D11 (5)); the pair-wait bins (D12 (6));
   dec_warp_borrow (D12 (15)); wrong_path_refused (D12 (18)).
5. Knob: `CCV_DEC_SEL` (`rr` or `oldest`), default rr, out of reported runs
   but its own experiment.

## 5. Open rows, and the default the model takes until each closes

This table is as FA first wrote it; the register is the record. FA-10's
columns and FA-23 (1)'s bound landed with FA-24 (TI-876, 849abef67).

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
- With the RTL partition (D13): rtl/dec/ to lint, cg, ngd, stage and the
  formal flow, raised as FA-33. X's logic depth is estimated at 18 of 25
  NGD (D9, D13 (3)). The generated decode functions are FA-32 (TI's).
