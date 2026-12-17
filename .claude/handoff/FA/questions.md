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
- FA-7 (DA): a flop or area budget for FET and DEC, or the S1 bar alone.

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
