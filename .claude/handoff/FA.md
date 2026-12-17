# FA handoff (FET and DEC architecture)

FA, the FET and DEC architect (Daniel, 2026-12-17). Session
session_01QPk2jxMKvAaEL9GZtTCYRW, in the roster. Branch
`ccr-6ab7d45c-wdow9c` (custom-cuda-core; the compiler repo has the same
name, unused). Start at `docs/frontend-arch.md`; this file is FA's own.

## Who and what
- FA owns the FET tab (file 7ce32955-b51e, body 75d75b94-1614, rev 105) and
  the DEC tab (file 81386e9d-b797, body 1d1fdcda-739e, rev 45) of
  *Per-block specs* (DJeg9Hh8rkPDecq4hrAz35). Both carry FA's owner line.
  **FET F14 and DEC D10 win over older text in their tabs.** Pinned copies:
  `docs/design-snapshots/fet-spec.md`, `dec-spec.md`; refresh both together
  with `tools/snapshot-doc.py` whenever either tab changes.
- FA writes only its register tab (node f114ad24-72d4), minting FA-n.
  Interface and parameter changes: rows with TI in Needs; gate asks: IN.
- FI (FET) and EI (DEC): started by Daniel (2026-12-17) on FA's advice,
  each allowed a merge of FA's branch. Register tabs made by FA: FI node
  71a5a4de-1ecf (file 1ae777ec-ea2f), EI node 91c71b6a-6a49 (file
  80eb71ed-2230); roster entries with session null, which they fill.
  Handoffs `docs/fet-impl.md`, `docs/dec-impl.md`; FA answers their rows.

## Working rules beyond CLAUDE.md
- No block flop or area budget; don't be wasteful; meet every timing and
  power rule (Daniel, DA tab 2026-12-17, re: FA-7).
- Decisions are Daniel's; his S1 bar (DA rows at revs 114-115): a gain of
  0.2% S1 or less the architect decides; 0.2-0.5% goes to Daniel; over
  0.5% the architect may approve if the NGD rules hold.
- No dated tasks, no daily task: wake on a notice; at session start sweep
  the register through `register-reader` from the bookmarks below.
- Never write the working tree while a gate runs; draft in the scratchpad.
  A scoped gate that a SWEEP merge widens runs about 4 hours (ngd, cg).
- Merge the newest SWEEP-n source before a push, and, woken by a notice,
  before answering it (`notice.py fresh`). Merge commits only.
- Before claiming a spec is at model depth, run an independent gap check
  (a general-purpose agent reading the tabs as the model's author).
- Docs edits: `update` engine "prose", ops replace/insert with find or
  blocks targets; ids in full (specs prefix m30rdwkg40n, register
  m8yvbw8rqgz). Notices: `notice.py compose`, send_message priority later.

## Register bookmarks (revs read 2026-12-17)
AR 564, OA 696, TI 838, IS 235, CP 180, WA 203, SA 7, FA 49. Others as
the first sweep left them: Conventions 24, OI 594, RA 216, RI 159, MA 585,
MI 233, DI 300, WI 142, PI 75, IN 66, SW 37, DA 149. Newest sweep:
SWEEP-11, source aa073be25.

## Runs in flight
- none at writing; the commit carrying the impl docs is gated next.

## Open work, most urgent first
1. FA-24 (TI): push 59caf4841 (ops.json slots/fet_kind) and a2db0e312
   (kill-ack bounds), now only on gate-scratch/TI-sfu2, so FI and EI can
   merge them. Then IN rows for the fet_unit/dec_unit sections and
   gate-scope once FI/EI have code. Check SA-8 (FA in Needs, open): FET's
   side of the SYU release; answer it if FA-12/FA-16 have not.
2. Waiting on others: SA on FA-12 (2)(3) and FA-18 (SA has no session);
   TI on the rest of FA-10, FA-14, FA-15; TI's compiler pin bump to
   e6a9217 (CP-104's page-granular F-FETCH; the straddle microtest waits).
3. Measure the S1 gain of predicting unguarded direct branches taken
   (CCV_FET_PERFECT bounds it), and the checkpoint delta.
4. Size the I-cache, ITLB and predictor, with ECC, against the S1 bar on
   S1, cm32, cm128 and a >32 KiB stress kernel.
5. Rows owed: the prefetch hint to WA after sizing; Q-42's area and wire
   target to AR.
6. The RTL partition of FET and DEC (FA's next phase); the rest of
   docs/frontend-arch.md, section 4.

## Index
- `FA/questions.md`: the first questions, every ruling since, and the
  five grilling rounds (FA-13, 16, 20, 22, 23) with what each settled.
