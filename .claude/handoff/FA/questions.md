# FA's first questions (FA tab rev 2, 2026-12-17)

Raised as FA-1 to FA-7; notices sent to AR, OA, OI, WA, MA, TI, IS (all
delivered). DA is told in FA's report. What each row turns on, so an answer
can be read against it without the row:

- FA-1 (AR): (1) does AR 375 (checkpoints in flops) bind the 1,008-bit
  per-lane form; (2) floorplan and area for FET+DEC; (3) FET's side of
  nanowait/mwait. Conflict found: the SYU tab says nanowait rs=0 "sends
  nothing and retires without parking", but FET parks at fetch and cannot
  see rs, so its lanes need a release; idle mark on a wait?; (4) the
  invalidate (Q-60): scope, warps running, ack point; (5) array sizing,
  macros, ECC (FA proposes I-cache parity + refetch from MLC).
- FA-2 (OA, OI): wrong path (OOE drops stale epochs at the decode queue and
  returns credits; DEC takes no redirect); mispredict penalty (FA's working
  figure 2 FET cycles on a hit); A-18: pc 32 bits on both channels with the
  16 upper bits held per tier-1 slot in OOE, 448 wires fewer; rewind beats
  on a redirect for a cheaper checkpoint.
- FA-3 (WA): where PF-57 ends; a prefetch hint before fet_launch; restore
  fetch start; the rewind/restore/parked-bit contracts as written.
- FA-4 (MA): outstanding ITLB misses, walker priority and latency; the
  64-bit entry and the walk fault; the invalidate path; an L2 TLB.
- FA-5 (TI): sim/fet, sim/dec homes and the IMPL switches; predecode
  attributes in params/ops.json (one table for FET's count and DEC's
  crack); CCV_FET_MIG_WAIT_BOUND absent from params; a wrong-path stub
  mode first; TI's three stub gaps come as TI rows to FA (TI's answer to
  AR 528, TI tab rev 826).
- FA-6 (IS): a code-image span bound (2^24 gives 23-bit lane PCs, 776 bits a
  warp against 1,008); tag 1111 lengths past 48 bits; straddling a page or
  code_bounds; opcode width and class.
- FA-7 (DA): settled 2026-12-17: no block flop or area budget; not
  wasteful; meet every timing and power rule (DA tab rev 149).

Facts checked while drafting (so they need no question):
- ISA v1.9 (pinned compiler 040a255): length from bits [1:0] of the first
  halfword (00 32-bit, 01/10 16-bit, 11 48-bit); tag at [5:2] for every
  length. nanowait/mwait counts come from rs (unknown at fetch); both are
  hints, a no-op is legal.
- Schema: virtual_page is 48 bits (CCV_W_VA - CCV_L_PAGE_SHIFT 16); the FET
  tab's 52 is stale text. The DEC/FET tab's "decode queue of 13" is stale
  (CCV_P_DECQ 15). Fix both when FA takes the tabs.
- ccv-sim records (sim/skel/oracle.h Record) carry pc, mask, taken, target
  per instruction, so FA can measure groups per warp at each branch and the
  code footprint itself; no CP measurement ask.

TI's answers and rows (TI tab rev 828), FA's responses (FA tab rev 7):
- TI-836 (re FA-5): homes fine; ops.json gains slots (ONE, TWO, MASK_POP)
  and fet_kind (none, branch, jump, ret, bar_wait, timed_wait, exit,
  chwidth). TWO = every Format M atomic and the guarded arrive. jump =
  BRA, C_BRA, CALL (unguarded, predicted taken in FA's spec). timed_wait
  (NANOWAIT, MWAIT) always parks; bar_wait holds when converged.
  CCV_FET_MIG_WAIT_BOUND = CCV_OOE_DRAIN_BOUND + 2 x CCV_LAT_HOP, value
  waits on OI's drain bound (WA-29).
- TI-837: wrong-path stub mode with the stub's not-taken rule; bounded by
  credits and checkpoints; off-map fetches ride fetch_fault and are
  squashed.
- TI-838: provisional invalidate: clear whole I-cache and ITLB, poison
  outstanding fills, answer from a flop; no recall of fetched code
  (pending FA-1 (4)).
- TI-839: guarded arrive = C_FENCE then the arrive, two ROB entries, slots
  TWO, under CCV_BAR_RELEASE=1.
Found: ops.json marks NANOWAIT and MWAIT guardable. A guarded wait whose
lanes all have a false guard returns aux 0, so it is the same release gap
as FA-1 (3)'s rs=0. Raise it if AR's answer doesn't cover it.

Answers (2026-12-17; FA's responses at FA tab rev 24):
- AR 529 (FA-1): AR 375 does not bind the per-lane form; price a
  ccv_common_rf_1r1w and encodings. Any form restores bit for bit (PCs,
  live mask, waiting bits, fairness), reuses only after ckpt_free (V-46),
  keeps redirect-to-fetch latency or prices the loss, migrates whole, keeps
  V-56/57 and IS-17's bound. Neighbours: MLC, PCA, DEC abut; dec_ooe_uop
  runs over MIU. No area target: FA proposes one (Q-42). Five-beat
  migration live -> FA-8. nanowait rs=0: SYU answers at once (SYU tab rev
  15). No idle mark for waits (OOE times WAIT itself). Invalidate: whole
  arrays, launch closed, no squash; ack when no fill can install stale
  (TI-838 final). Sizing is FA's from the snapshot kernels; arrays at or
  over the macro minimum are SRAM; parity + refetch accepted (I-cache and
  ITLB).
- OA 677, OI-399 (FA-2): OOE drops stale epochs and returns credits; no
  fixed penalty (FA gave DEC 2 cycles); 32-bit pc accepted (TI-840); no
  rewind beats on a redirect: recovery is FET-local. OI's end-to-end squash
  proof waits on FA's models in lockstep.
- WA (FA-3): PF-57 ends at fet_launch landing; hint needs FA's figure and
  design (FA gave ~60 cycles cold); contracts unchanged.
- MA (FA-4): one ITLB miss outstanding; shared 8-deep walker FIFO, no
  priority; walk ~30 cycles (3 PTE reads), ~110 from MLC; no walk fault;
  no I-side L2 (MA can add a data-TLB lookup if FA asks); invalidate only
  via CRU. FA named the entry: ppn[31:0] + execute[32], 33 bits.
- IS (FA-6): plan 31-bit lane PCs (2^24 bound put to DA); nothing past 48
  bits; page straddle ordinary, past code_bounds F-FETCH at the PC; opcode
  width and class are TI's and DEC's.
- TI-840: FA confirmed (a) and (b); asked IS whether a relative target
  leaving the window is F-FETCH (then OOE flags the carry) or a wrap.
- FA-8 agreed, WA rev 199 (2026-12-17): five 212-bit beats, order 0-4, one credit each; warp_id + 3-bit beat index (checked, not steering); beat b = bits 212b+211:212b, last zero-padded; killed warp's beats drop with its rows (PI-31); demotion ack waits for all rows and beats; restore's last beat no later than the last of 17 RCU rows (PI checks v2c 80, ack 28). TI: beat-count param, require <= CCV_MIGRATION_CYCLES, then schema.
- TI-840 carry (2026-12-17): IS rev 226 says it is existing ISA text: OOE flags carry/borrow out of bit 31 on relative targets and fall-through; FET raises F-FETCH. AR 533 (IS-29): cap the image at one aligned 2^24 block (checked at launch, width a parameter); FET's 8-bit compare of target[31:24] then catches it, no flag. FA rev 29 confirmed: about 4 NGD in the cycle after the receiver flop, one compare per redirect address; the widest offset is ±2 MiB (Format E, 21 bits x 2), so a wrap never lands back in the PC's own block. FA also takes FET's own-add carry (bit 23 or 31) and the end-page code_bounds check. On a ruling: raise the image-width parameter to TI and write it into the FET tab.
- IS-29 approved by Daniel (AR 534, 2026-12-17): image <= 2^24 in one aligned block, width a parameter (TI: CCV_W_CODE_IMAGE); straddle against code_bounds is F-FETCH at the instruction's PC. OA 681 withdrew OA 680's redirect bit. FA rev 30: FET side taken; per warp 760 bits of PC (32x23+24), checkpoints 736 bits each (4,096 flops fewer over 16); migration 808 bits -> 4 beats if derived; on a wrapped relative target FET recovers the window (+-1, from block 0xFF<->0x00 and a per-checkpoint "relative" bit, 16 flops) and proposes the exact VA ride instr, copied by OOE to ccv_ooe_cru_fault.address.
- OA 682 / FA rev 31: F-FETCH VA path agreed: FET instr[15:0]=VA[47:32] (pc has [31:0]), DEC copies to imm[15:0], OOE joins, zero above bit 47 (ISA address 48 bits, O-17); a non-zero start_pc[63:48] is WA's launch check to refuse.

## Spec to cycle-model depth (2026-12-17): first pass, five grilling rounds, gap check

Daniel asked for a first pass of the FET and DEC tabs, AR's review, then at
least four grilling rounds with AR, ending at cycle-model depth. Done:
- First pass reviewed by AR 539 (FET F1-F12 rewritten: decoupled per-slot
  stream, MACRO-1 I-cache, 16x911 checkpoints in flops, per-warp epoch,
  timed bit). Rows: FA-10 TI, FA-11 OA (all agreed, OA 686), FA-12 WA+SA,
  FA-14 TI (timed idle route, TI-843), FA-15 OA/TI (immediate-target jumps
  take no checkpoint, branch=0).
- R1 FA-13 (AR 543): pick, pair rules, line buffer, jumps, ret stop.
- R2 FA-16 (AR 545): checkpoints, redirect, epochs. FA-17 (idle mark on a
  timed wait, OA 689), FA-18 (timed mask withdrawn; waits on SA), FA-19
  (kill-ack bound, TI).
- R3 FA-20 (AR 547, OA 690, TI-844): DEC cycle model, folded as D9; srd
  clock reads imm_kind 7 from an OOE COUNTER replica.
- R4 FA-22 (AR 549 (2)-(8), OA 692 (1)): same-cycle priority, M0 bar,
  knobs, sizing; FET F13, DEC D9 M0 bar. FA-21 (image-end straddle) closed
  by IS's page-granular ruling (O-98; CP-102/104; FET F7 already had it).
- Independent gap check (a model author's read of both tabs) found 15 gaps,
  4 of them contradictions (F9 freeing checkpoints at t+1; deduct at U vs a
  registered gate; epoch stamping; P+4). FA settled internals in FET F14
  and DEC D10, which win over older text. Lesson: run that check before
  claiming model depth; it caught what four rounds missed.
- R5 FA-23 (AR 553/554, OA 694/695, TI-847/849): kill clears at t+2,
  checkpoints held until OOE's epoch_only notice, counter set full there,
  no credit after it; deduct and stamp at D; DEC's link counter runs short
  routinely (4x7 > 15) so the D2 hold is a functional path (FA's reading
  was wrong); ops.json slots/fet_kind landed (59caf4841); kill-ack bounds
  FET 8, DEC 5, on OOE notice 5 (a2db0e312).
- Outcome: FET tab rev 105 (106 with re:SA-8), DEC tab rev 45, pinned as
  docs/design-snapshots/{fet,dec}-spec.md; docs/fet-impl.md and
  docs/dec-impl.md list every open row with its model default.
