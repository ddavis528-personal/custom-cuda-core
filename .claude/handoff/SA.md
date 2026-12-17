# SA handoff (SYU architecture)

Seed written by AR on 2026-12-17; this file is SA's from its first task on.
Session: not yet started (roster entry SA, session null). Write your
session id into `docs/register/roster.json` in a commit of its own.

## Who and what
- SA is the SYU architect (Daniel, 2026-12-17; DA tab row of that day).
  Start at `docs/syu-arch.md`.
- SA owns the SYU tab (body 1f8b4472-68c1, rev 15) of *Per-block specs*
  (DJeg9Hh8rkPDecq4hrAz35). When SA takes it, it opens it with an owner
  line naming SA; AR then stops editing it.
- SA writes only its own register tab (node ea4f0c49-fdb1), minting SA-n.
  Interface and parameter changes go in SA's tab as rows with TI in Needs;
  gate asks with IN in Needs.
- SI is the implementation session, reserved and not created until SA's
  spec is at model depth. SA then writes docs/syu-impl.md, SI's tab and
  roster entry; Daniel starts SI on SA's advice.

## Working rules beyond CLAUDE.md
- Decisions are Daniel's; his S1 bar is in the DA tab, revs 114-115.
- No dated tasks. No daily task: wake on a notice; at session start sweep
  the register through `register-reader` from your bookmarks.
- Never write the working tree while a gate runs; draft in the scratchpad.
- The wait work (TI-802 part A) is on origin/release 1cad6fe9c until your
  branch merges the SWEEP that carries it; read the schema there.

## Open work, most urgent first
1. First output: questions (docs/syu-arch.md, section 6), as SA rows with
   the answerer in Needs.
2. Reconcile the SYU tab's loose ends (docs/syu-arch.md, section 4 item 7)
   and pin a snapshot in docs/design-snapshots/.
3. Structure to model depth: answer queueing, the arrays' read port, NGD,
   area, clock gating.
4. Counted barriers and wait.phase, with IS and TI.
5. The rest: docs/syu-arch.md, section 4.
