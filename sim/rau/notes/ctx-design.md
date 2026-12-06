# rau_ctx: WI's RTL design (working note)

The RAU tab's RTL partition (WA-33; RAU tab revs 158-172, module row 3) is
the contract; this note is how WI builds rau_ctx to it, and what waits on
WA (WI-61). Model references are sim/rau/rau_core.cpp's functions.

## Timing convention
As admit-design.md: the model's cycle t is one RTL next-state. State flops
hold M(t) during t; a decision is f(flops), a take is next-state logic. An
output the model sends at t is its valid flop high in t + 1 and its payload
flop in t + 2 (the lead convention). The payload therefore loads in t + 1,
from the decision's pick register and state that holds through t + 1.

## Ports
Boundary channels (lead valid _ca00h, payload _ca01h), each lead captured
ungated, the capture enabling the take's writes:
- status (warp, fault_taken, stalled, mlc_miss_seen, retired, exited,
  memops_out), drained (warp, refused, arch_state_ready, pc_kept),
  mig_done (warp, direction, ue), syu_ready (warp), miu_ready (warp).
- Credits of the eight owned channels, ccv_common_cr_src each (REG: a
  credit returned in t counts from t + 1; thr_q gives "2 or more" where
  A6 reserves a second).
Siblings (all from their flops):
- rau_admit: adm_v and slot (0 / 12), the payload (0 / 2: mask, grid,
  SPM base/limit, barrier base/count, warps), syg (the slots' age
  matrix, for the free-slot order), sctaid (0 / 20: each slot's ctaid,
  for ooe_alloc's payload; Q5).
- rau_intake: dt, pt, asid (the cfg image), gth (T per entry, for the last
  warp's lanes), fpc/fclo/fchi and the miu_cta fields (6 / 1).
- rau_kill: kv, kkind, kph, kwait, kend, dead, kpf, kmask_c (0 / 12);
  bu, CSR 0x24 (demote off, restore off; Q4).
Out, each a flop of its own:
- to rau_admit: cfree, sfv/sfs, rf (0 / 15); apend (0 / 14); sret, crd
  (0 / 12).
- to rau_intake: fsel, the fet_launch grid one-hot (0 / 1). msel is
  rau_admit's (Q2).
- to rau_kill: clive, cslot, cwic, sgrid, fw (0 / 20); ocnt 0, 7-15
  (0 / 6).

## State
- Context (32): state (8 states, 3 bits), tier1, cta slot, wic, place,
  ready_miu, ready_syu, restored, provisional, the pends (free, activate,
  bind, dir0), MIU's owed ready, the exit age (2 bits, saturating at
  kDrainRead = 3, from the exit's registration; 0 at a kill's end), and
  the candidate bits in two copies (launch: QUEUED with its CTA's
  cfg_sent; restore: PARKED and both ready bits).
- Ready order: ready[w] and older[w][j] (992 bits), row w written only at
  w's join; same-cycle joins enter lowest context first. head =
  ready & ~|(older & ready); the first waiter is the head of the ready
  order less PARKED warps under RESTORE = 0.
- Tier-1 (4): valid, context, rank (2 bits and a ranked bit: RESTORING is
  unranked). A launch ranks at the count of ranked slots; an activate the
  same; a release lowers every rank above it.
- Slot (8): grid, ctaid, barrier base/count, warps, the last warp's lanes,
  cfg_pend, cfg_sent, syu_free_pend, retiring (sret), the drain-readable
  level (crd) and its exit age. A slot retires when its last context frees
  (a 32-wide OR of its members), never a warps-left count.
- Places: a free map (31) and a kept free count (5), the reserved count
  (5), migs (3), unexited (6).
- Demotion: the registered status (the trigger, t + 1), the fallback count
  (16, saturating), fired, waiter (5 + valid), the reservation (tier-1
  slot, waiter).
- Pending sends: fet_next (warp, tier1), dir1_next (warp, tier1, place),
  apend (an admission's sends pend: adm_v or its flop).
- Counters (10): launches, demotions, the six declines (occmo3, P, command
  credit, place, migration cap, kill), restores, fallbacks; a decline
  counts a cycle after the decision from its registered cause.

## Decisions (one cycle, the model's decide order)
1. fet_next and dir1_next go (they go through a kill).
2. Demote: the trigger, else the fallback (DEMOTE = at is not built, Q4).
   The conditions in tryDemote's order; the stage table's 13.3 / 18.6 with
   the kept free-place count.
3. ooe_alloc: free (lowest free_pend) > restore-activate (with syu_alloc
   restore) > the free-slot pick.
4. syu_alloc: demote > free (lowest syu_free_pend, not cfg_pend) >
   restore > the admission (with miu_cta).
5. The pick (pick_arb): the fallback's reserved slot first; else the
   lowest free tier-1 slot not reserved, and per class the oldest CTA
   slot with a candidate (its "any" a 32-wide OR of replicated
   membership, the age from syg), then its lowest candidate context
   (lowest wic: wic follows context order within a CTA). The class by
   SLOT_ORDER. The global gates (kill, dead, the migration cap with this
   cycle's demote, no bind or dir0 pending, the credits, a free tier-1
   slot, the alloc not taken) only at the final AND-OR.
6. Migration: a bind_pend binds the lowest free place, and its direction-0
   trio goes if the three credits allow; else the lowest dir0_pend retries,
   behind a forced direction-1 trio.

## Payload timing
- ooe_alloc: valid in t + 1; the payload in t + 2 from the pick register
  (op, warp, tier1, slot) and the context and slot tables, which hold.
- fet_launch: the RAU tab's timeline. c0 the pick; c1 ooe_alloc valid, and
  the pick register drives fsel; c2 fet_launch valid, rau_intake's AND-OR
  into the payload flops; c3 the payload.
- syu_alloc and miu_cta: valid in t + 1, payload in t + 2 from the pick
  register and, for the admission, rau_admit's payload flops, which hold
  until the next adm_v (rau_admit holds its search while apend). See Q2
  for miu_cta's 64-bit fields.
- The trio: valid in t + 1, payload in t + 2.

## The kill (Q3)
- Start: kv's cycle (t + 1) masks the pends and the inputs of the kill's
  contexts with rau_ctx's own copy of the mask (kkind: fault every live
  context, machine check all; host: kph of each context's grid). From
  t + 2, kmask_c. The drops (free, activate, bind, dir0) land at the end
  of t + 2, enabled by the capture of kv.
- End: see Q3 (b).

## WA's rulings (re:WI-61, WA tab rev 124)
- Q2: rau_admit drives msel (8 flops, 0 / 12). Q5: ctaid from rau_admit's
  sctaid by the payload's slot; no per-slot ctaid here.
- Q3(b): frees at the end of kend's cycle, which counts as a kill for every
  decision and input here; the model does the same (endKillFree; control
  kend-unmasked).
- Q4: knobs as parameters; DEMOTE = at not built (the bench reaches forced
  demotion through the fallback and MLC); CSR 0x24 ANDed into every
  demotion and restore start, the fallback's included, in the model too
  (Knobs::bringup; control ignore-bringup; bench control nobu).
- Open, with numbers asked (X1-X5): Q1 (adm_ld, or the reservation at
  t + 2), Q3(a) (Knobs::admit_join measures both), Q6.

## Questions for WA (WI-61)
- Q1: the admission's write needs a lead (an own flop to enable at the end
  of adm_v's cycle).
- Q2: miu_cta's 64-bit fields cannot come from a rau_ctx request in time.
- Q3: two model alignments, the admission's context writes and the kill's
  end.
- Q4: the knobs as parameters; DEMOTE = at not built; CSR 0x24.
- Q5: the ctaid per slot (256 flops) or rau_admit's sctaid.
- Q6: the flop count, about 3,600, not 2,000.
