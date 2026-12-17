# FI: the answers the model builds to (FET F15, FET tab rev 111; TI-854)

F15 wins over older text, as F14 does. The numbers below are F15's items.

1. Ports and widths (FI-1 (1)): build to today's schema and params, every
   width from params (31-bit lane PC, 16-bit upper, 64-bit pc and target_pc,
   one 1,056-bit migration beat). Window check: the carry out of the lane-PC
   add, plus a compare of target_pc's bits above the lane PC on a redirect,
   plus code_bounds per instruction (F7). A fault's VA rides pc as it is.
   Never hard-code 23, 24, 31 or 16: the cap, the 32-bit pc and four beats
   arrive as a width and beat-count change.
2. Sizes not in params (FI-1 (2)): model-local provisional constants, named
   exactly as the params will be (TI-854): I-cache 16 KiB, 4 ways, 128-byte
   lines, 32 sets; ITLB 8 entries; byte queue 48 B;
   CCV_OOE_KILL_NOTICE_BOUND 5; CCV_FET_KILL_ACK_BOUND 8. The kill-ack
   microtest reads params once TI's commit lands (FA-24). The migration-wait
   assertion waits for CCV_OOE_DRAIN_BOUND; its bin runs now.
3. Oracle check (FI-2 (a)): per lane, each lane's fetched and retired
   sequence against ccv-sim's; never pick order or the fairness counter.
   Fairness is held by F13's bound assertion. If another block's check
   assumes ccv-sim's group order, raise a row to its owner, with FA in Needs.
4. Fairness pointer (FI-2 (b)): F1 binds, r + 1 mod 32. fair_ptr's bits
   differ from ccv-sim's; nothing checks them.
5. Jumps (FI-3): wrong-path fetch needs nothing more (OOE drops stale epochs
   and returns their credits). Until OI and EI confirm branch = 0 jumps
   (FA-26 (3)), a jump is predicted taken and still takes a checkpoint, with
   pred_taken 1: OOE resolves it taken and frees the checkpoint. One
   model-local switch drops the checkpoint later.
6. Fault stop (FI-6 (2)): the stopped bit for the group's lanes, so a
   redirect undoes a wrong-path fault; at a demotion it clears in step 4, and
   the rewind brings the lane back to the faulting instruction.
7. Merge (FI-6 (3)): D ends its issue before the instruction at the merge
   PC; U widens the mask at d+1; D issues it at d+2. One cycle, binned.
8. Line buffer (FI-6 (4)): a valid bit per half. On an I-cache hit the
   chunk's half is valid from A3+1, the other from A4+1. A request into a
   loading half waits: no second port request. Redirect, launch, restore,
   invalidate and fill clear or overwrite both halves.
9. Kill notices (FI-6 (1); OA to confirm, FA-26 (2)): OOE notifies each
   killed warp holding an OOE slot (mid-demotion included), none for a parked
   one. The ack waits, per killed warp holding a FET slot at t+2, for its
   notice, or for no live checkpoint and a full counter, whichever comes
   first. A notice for a warp FET no longer holds is ignored. A second kill
   before the ack ORs its mask, restarts the bound from its kill_valid, and
   the one ack carries the newest kill_epoch. A migration message for a
   killed warp landing at t or t+1 applies as usual and t+2's clear removes
   it; from t+2 until the ack, drop any message for a warp in the held mask.
10. Barrier waiters at a demotion (FI-5 (1)): F4 binds; the waiter keeps its
    PC past the wait, step 4 clears waiting, RAU restores on SYU's ready. A
    ccv_syu_fet_rel after the warp has left is dropped.
11. Credits (FI-5 (3)): the counter moves only on issue (deduct at D) and on
    OOE's returns; it is set at launch, at a direction-1 restore, and to full
    at a kill's notice. TI-46's redirect-restore sentence is withdrawn.
12. Parameter names (F15 (12), FET tab rev 112; re TI-854 (b)). The model's
    provisional constants carry these names now: CCV_FET_ICACHE_SETS 32,
    CCV_FET_ICACHE_WAYS 4, line = CCV_P_LINE_BYTES (128; equals the MLC
    fill's data width / 8). 16 KiB is derived (sets x ways x line), never a
    param of its own. CCV_FET_ITLB_ENTRIES 8 (require 4..8),
    CCV_FET_CHUNK_BYTES 16, CCV_FET_BYTEQ_BYTES 48 (a multiple of CHUNK, at
    least 3 x CHUNK); A requests a chunk when registered occupancy is at most
    BYTEQ - CHUNK. CCV_L_W_ITLB_ENTRY stays (MA's refill width); the 75-bit
    stored entry is FET-internal.
13. Jumps (F15 (5) amended, FET tab rev 113, OA 702): a jump's checkpoint
    with pred_taken 1 IS the contract. OOE has no always-taken jump path,
    and DEC sets branch = 1 for a jump. The model keeps no drop-checkpoint
    switch. branch = 0 jumps come back only through a PF row, if FA's
    checkpoint measurement shows a gain.
14. IN-88 (IN tab rev 74), the fet_unit contract: FI provides
    sim/fet/run-tests.sh. It runs the unit tests and port-exact microtests,
    reports each named negative control as caught, exits nonzero on any
    failure, and ends with 'fet-test: all passed (N tests)'. IN adds
    tools/check-fet-unit.sh (that line, and a minimum N set at the first
    commit's count and never lowered) and the fet_unit job. Until then
    sim/fet/ falls under gate-scope's sim/ catch-all (ALL: correct, slow).
    FI rings IN (a row with IN in Needs, plus a notice) with the commit that
    first carries run-tests.sh, and again with the first RTL commit.

Also in the live tab since rev 105:
- F4 step 3 (FI-5 (2)): a lane whose waiting bit ccv_syu_fet_rel already
  cleared is not moved back; otherwise the re-run wait finds the fired
  deadline and is released at once.
- F8, SYU's release at FET (re SA-8): one ccv_syu_fet_rel a cycle, never
  refused, clearing waiting in the slot's state and every live checkpoint.
  Assert that a release names only waiting lanes of a resident warp not in a
  demotion. A release before demotion step 3 applies; after step 3, or after
  the warp left, it is dropped and binned (rel_after_demotion). PF-44's
  converged hold (all_waiting, at most CCV_P_HELD_AHEAD slots past it) stays
  in the model from M0.

15. F15 (15), FET tab rev 119 (FI-9 (1), FA rev 73): a second interim mode,
   narrower than (13). While a live checkpoint of an unresolved guarded
   branch is older than D's head, D issues the head only if TI's
   wrongPathRow admits its row (ALU and immediate-move rows today); any
   other row holds until every such checkpoint frees or redirects. Jumps do
   not count. The decision reads FET's state and the generated table, never
   the oracle, so correct-path rows behind a branch hold too: the mode's
   cost, and why it is named. Speculative I-cache misses go to MLC as usual;
   if the MLC stub cannot serve an address, a row, no hold. Assertion plus a
   --break control (wp-row-skip), bin wp_row_hold (cycles held). FA's S1
   figures run in this mode, with (13)'s beside them, and are re-run when
   TI's stage 4 admits every row; both modes retire then. FI-9 (2) (words
   past a faulting instruction) is TI's; if they get the class, this mode
   needs nothing more. F15 names no switch: FI's is CCV_FET_HOLD=rows
   (model-local), refused until encOfWord and wrongPathRow reach a pushed
   branch; the default stays 1 (F15 (13)) until then.

16. F15 (16), FET tab rev 121 (FI-10, FA rev 76): past an execute fault
   FET stays as (15) says (no hold, bin or assertion: nothing in FET's
   state marks the fault). TI's DEC stub ends the wrong path at the first
   wrong word wrongPathRow refuses and drops the warp's words until the
   epoch changes, returning each credit and binning wrong_path_dropped.
   For FI: dropped uops never reach OOE, so the warp's counter stays down
   until the kill's notice sets it full ((11), FI-5 (3)); FET's
   credit-conservation check (F13, slice 3) holds at the kill's notice and
   must accept that. If it fires before the notice, report it; never
   loosen it. FET still stops at its own F-FETCH (F7). The 8 fault kernels'
   figures say "short downstream past the fault"; none is an S1 figure.

17. F15 (17), FET tab rev 122 (re TI-864; FI-11, FA rev 78): (16) is
   withdrawn. The wrong path is fetched freely; TI's DEC stub turns each
   word whose row wrongPathRow refuses into one F-ILLEGAL uop with credits
   as normal, so F13's credit check takes no allowance at the kill's
   notice (strict). The model's default becomes CCV_FET_HOLD=0 once
   ti-fa24 (encOfWord, wrongPathRow, the conversion) is on a pushed branch;
   (13)'s hold stays the default until then. CCV_FET_HOLD=rows ((15)) is a
   comparison mode only. (13)'s and (15)'s assertions stay under their
   modes; nothing new for FET (the conversion carries TI's bin and
   control). FA's S1 figures run at HOLD=0 and are named wp-fault (a
   refused row does no downstream work; FET's own wrong-path traffic is
   real); re-run when stage 4 admits every row. The FETMODE line names it.
   DEC D12 (18) (the conversion in DEC's host wrapper) is EI's and TI's,
   not FET's wrapper.

18. F15 (18), FET tab rev 123 (FI-12, FA rev 79): TI-865's drop and
   F15 (17) crossed; settled for TI-864 (1)'s conversion (one F-ILLEGAL uop
   a refused wrong word, credits as normal) as the one rule. The default
   becomes CCV_FET_HOLD=0 once ti-fa24 lands, with no mispredict hold.
   Item 17 stands.

## F15 (22) (FI-17; FA rev 86, FET tab rev 132)

(a) A restore's asid and code_bounds ride ccv_rau_fet_mig direction 1 in
the launch's form (FA-31 (1)); FI's per-warp table is a named, unpriced
stand-in until then. (b) The generation flips only at a launch or restore;
assert fet_gen_wrap (two new occupants under one fill or walk); if a
kernel reaches it, FA widens the generation. (c) code_bounds is the first
and last code page's VPNs, 32 bits each (VA[47:16]); itlb_refill carries
execute at bit 32; the DEC stub takes fetch_fault as D12's fault uop; then
F7 is built as written, an F-FETCH test per check. (d) An epoch-only
notice stops the warp's stream the cycle it lands, before D. (e) A timed
waiter in a rewind beat takes the beat's PC; step 3 moves back only
waiting, timed lanes in no beat. (f) The held kill bit lasts until a launch
or restore names the warp_id; a notice after a quiet ack is the kill's;
assert none lands after the relaunch. (g) Killed mid-restore: take
pca_fet_mig, return its credit, drop the PCs (pca_drop_killed), ack quiet.
(h) The inval handles are TI's (TI-885).
