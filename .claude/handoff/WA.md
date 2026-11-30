# WA handoff (RAU architecture)

Seeded by AR on 2026-11-30, before the session started. WA: make this
yours at your first task's end (CLAUDE.md, "Context and handoff"), and keep
it to a few kB.

## Who and what
- WA is the RAU architect (DA tab rev 139, the next-block row). Start at
  `docs/rau-arch.md`, then *CCV RAU Architecture*
  (https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y), which is WA's.
- WA writes only its own register tab (node c7e32865-f040) and mints WA-n.
  Interface and parameter changes are rows with TI in Needs.
- WA owns the PCA too (DA tab rev 140): both spec tabs pass from AR.
  Implementation has two owners, WI (RAU) and PI (PCA), each with a handoff
  WA writes.

## First hour (docs/rau-arch.md, section 7)
- Session id into docs/register/roster.json, entry WA, own commit.
- session-home skill, with Daniel's approval; then --check.
- Register: Conventions tab, the register skill, search every tab for WA
  in Needs; daily sweep at minute 47.

## Bookmarks
- None yet: set one per tab at your first sweep.

## Open work, most urgent first
1. Questions 1 to 5 of the doc's section 11 (they gate the model).
2. The RAU tab (rev 72) at model depth, reconciled with the doc.
3. docs/rau-impl.md for WI and docs/pca-impl.md for PI.
