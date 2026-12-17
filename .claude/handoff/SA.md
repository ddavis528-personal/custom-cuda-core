# SA handoff (SYU architecture)

Seed written by AR on 2026-12-17; SA's own from its first session on.
Session: session_01QPk2jvevmidPpWNa6941w1 (roster commit b25477d).
Branch: ccr-13f59c41-m4vsz5 (core). It carries AR's ccr-80102643-4n8bv4 at
5f34cd7 and release source aa073be, so the wait schema is here.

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

## Register state
- SA tab rev 2: SA-1 to SA-12 open (text in `SA/first-questions.md`).
  Notified: IS, CP, AR, MA, OA, OI, WA, TI, IN. FA has no roster session,
  so SA-8 waits for FA's own sweep; DA (SA-12) is told in the report.
- Bookmarks (first sweep): AR 535, OA 683, IS 226, TI 829, OI 594, CP 174,
  RA 217, RI 159, MA 585, MI 233, DI 300, WA 200, WI 143, PI 75, IN 66,
  SW 37, FA 30, SA 2, DA 151.
- Nothing in any tab had SA in Needs at the first sweep.

## Facts found at ramp (not in syu-arch.md)
- ISA v1.9 is on the compiler's ccr-ea1c4e17-tem30u, not in the local
  compiler checkout (v1.7, 2026-10-19). Read it with `gh api`.
- bar.init (Format E 00011) and bar.wait.phase (00100) are in ISA v1.9, and
  the compiler emits bar.init for nonzero counts (CCVBarrierInit), but
  ops.json has no row for either (SA-10). Counted barriers need a per-lane
  phase (SA-1); the tab's per-(context, id) phase-done bit is not enough.
- The stub fails on bar_kind 2, 4 and 5, and takes issue_mask, not
  issue & guard, as a wait's lanes. OOE's model does not send kinds 4/5 yet.
- One cru_twake sideband cannot be both early for RAU and on time for SYU
  (SA-5). CCV_TIER1_WARPS is 4, so most of a big CTA answers on rau_ready.
- The SYU tab is exported at rev 15 to the scratchpad only; not yet pinned.

## Open work, most urgent first
1. Answer what comes back on SA-1 to SA-12.
2. Reconcile the SYU tab's loose ends (docs/syu-arch.md, section 4 item 7)
   and pin a snapshot in docs/design-snapshots/.
3. Structure to model depth: answer queueing, the arrays' read port, NGD,
   area, clock gating.
4. Counted barriers and wait.phase, with IS and TI.
5. The rest: docs/syu-arch.md, section 4.
