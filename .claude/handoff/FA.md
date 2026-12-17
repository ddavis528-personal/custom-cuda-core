# FA handoff (FET and DEC architecture)

FA, the FET and DEC architect (Daniel, 2026-12-17). Session
session_01QPk2jxMKvAaEL9GZtTCYRW, in the roster. Branch
`ccr-6ab7d45c-wdow9c` (custom-cuda-core; the compiler repo has the same
name, unused). Start at `docs/frontend-arch.md`; this file is FA's own.

## Who and what
- FA owns the FET tab (body 75d75b94-1614, rev 64 read) and the DEC tab
  (body 1d1fdcda-739e, rev 23 read) of *Per-block specs*
  (DJeg9Hh8rkPDecq4hrAz35). Not yet taken: open each with an owner line
  naming FA; AR then stops editing them.
- FA writes only its register tab (node f114ad24-72d4), minting FA-n.
  Interface and parameter changes: rows with TI in Needs; gate asks: IN.
- FI (FET) and EI (DEC) are reserved, not created until FA's spec for that
  block is at model depth; FA then writes docs/fet-impl.md, docs/dec-impl.md,
  their tabs and roster entries; Daniel starts them on FA's advice.

## Working rules beyond CLAUDE.md
- No block flop or area budget; don't be wasteful; meet every timing and
  power rule (Daniel, DA tab 2026-12-17, re: FA-7).
- Decisions are Daniel's; his S1 bar (DA rows at revs 114-115, 2026-11-06):
  a gain of 0.2% S1 or less the architect decides; 0.2-0.5% goes to Daniel;
  over 0.5% the architect may approve if the NGD rules hold; a receiving
  end that misses 12 NGD a side without its receiver flop goes to Daniel.
- No dated tasks, no daily task: wake on a notice; at session start sweep
  the register through `register-reader` from the bookmarks below.
- Never write the working tree while a gate runs; draft in the scratchpad.
- Merge the newest SWEEP-n source before a push, and, woken by a notice,
  before answering it (`notice.py fresh`; Daniel, 2026-12-15). Merge
  commits only; `tools/sweep-merge.sh` for a criss-cross.
- Session home installed with Daniel's approval (2026-12-17); check it
  with `tools/setup-session-home.py --check` after a merge that touches
  .claude/.

## Register bookmarks (revs read 2026-12-17)
Conventions 24, AR 535, OA 683, IS 226, TI 829, OI 594, CP 174, RA 216,
RI 159, MA 585, MI 233, DI 300, WA 199, WI 142, PI 75, IN 66, SW 37, FA 31,
DA 149. Newest sweep: SWEEP-11, source aa073be25 (ccr-b38c7f66-le34d0).
Ten tabs' "FA" searches were truncated (substring hits); read IS, OI, CP,
RA, RI, MA, MI, DI, WI, PI by sinceRev at the next sweep.

## Runs in flight
- Toolchain install (fresh container), then the first gate-push of the
  roster, handoff and SWEEP-11 merge.

## Open work, most urgent first
1. Settled 2026-12-17 (detail and every ruling in `FA/questions.md`):
   FA-1..4, FA-6 agreed; FA-7 Daniel's; FA-5 responded (TI fills
   ops.json slots/fet_kind). Daniel approved the 2^24 image cap
   (AR 534; OA 681: no OOE flag). FA answered at FA rev 30: widths derive
   via CCV_W_LANE_PC = CODE_IMAGE-1 (23), CCV_W_PC_UPPER (24); migration
   808 bits, 4 beats if derived; F-FETCH exact VA: instr[15:0]=VA[47:32], DEC to imm[15:0], zero above
   47 (OA 682, FA rev 31).
   FA owes the FET tab text for all of it. FA-8 agreed (WA rev 199: five 212-bit beats, fixed
   order 0-4, warp_id and a 3-bit index a beat, one credit each; FET's spec
   takes this shape). FA owes: a
   prefetch-hint row to WA after sizing; the kill-case credit conservation
   in the FET tab (re OA 677); opcode width/class with TI; Q-42 area and
   wire target to AR.
2. Raise a row: predict unguarded direct branches (BRA, C_BRA, CALL) taken
   at predecode. The stub predicts every branch not-taken, so each jump is
   a mispredict today; measure the S1 gain first (CCV_FET_PERFECT bounds
   it).
3. Take the FET and DEC tabs: owner lines, fix the stale virtual_page 52
   (schema 48) and "decode queue of 13" (15); pin snapshots in
   docs/design-snapshots/. Write TI-839's crack into the DEC tab.
4. Price a cheaper per-lane divergence state than 16,128 flops over 16
   checkpoints; measure groups per warp at each branch from ccv-sim records
   (FA-1 (1), FA-2 (4), FA-6 (1)).
5. Size the I-cache, ITLB and predictor, with ECC (TI-483; FA-1 (5)).
6. The rest: docs/frontend-arch.md, section 4.

## Index
- `FA/questions.md`: the first questions, what each turns on, and the
  facts checked while drafting them. Read when an answer to FA-1..7 lands.
