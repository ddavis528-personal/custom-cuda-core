# FA handoff (FET and DEC architecture)

Seed written by AR on 2026-12-17; this file is FA's from its first task on.
Session: not yet started (roster entry FA, session null). Write your
session id into `docs/register/roster.json` in a commit of its own.

## Who and what
- FA is the FET and DEC architect (Daniel, 2026-12-17; DA tab row of that
  day). Start at `docs/frontend-arch.md`.
- FA owns the FET tab (body 75d75b94-1614, rev 64) and the DEC tab (body
  1d1fdcda-739e, rev 23) of *Per-block specs* (DJeg9Hh8rkPDecq4hrAz35).
  When FA takes them, it opens each with an owner line naming FA; AR then
  stops editing them.
- FA writes only its own register tab (node f114ad24-72d4), minting FA-n.
  Interface and parameter changes go in FA's tab as rows with TI in Needs;
  gate asks with IN in Needs.
- FI (FET) and EI (DEC) are the implementation sessions, reserved and not
  created until FA's spec for that block is at model depth. FA then writes
  docs/fet-impl.md and docs/dec-impl.md, their tabs and roster entries;
  Daniel starts them on FA's advice.

## Working rules beyond CLAUDE.md
- Decisions are Daniel's; his S1 bar is in the DA tab, revs 114-115.
- No dated tasks. No daily task: wake on a notice; at session start sweep
  the register through `register-reader` from your bookmarks.
- Never write the working tree while a gate runs; draft in the scratchpad.

## Open work, most urgent first
1. First output: questions (docs/frontend-arch.md, section 6), as FA rows
   with the answerer in Needs.
2. Price a cheaper per-lane divergence state than 16,128 flops over 16
   checkpoints (FET tab's open item).
3. Size the I-cache, ITLB and predictor (with ECC, TI-483).
4. Pin snapshots of the FET and DEC tabs in docs/design-snapshots/.
5. The rest: docs/frontend-arch.md, section 4.
