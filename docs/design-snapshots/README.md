# Design snapshots

Copies of the design docs that live outside this repository, as Claude docs
in the user's account. They are here so the design is pinned to the code
built against it, grep can reach it, and a session without access to those
docs still has it. **The live doc is the source; a snapshot is a record of
it.** Never edit one by hand: refresh it.

| Snapshot | Source | Status |
|---|---|---|
| [`ooe-microarchitecture.md`](ooe-microarchitecture.md) | [OOE microarchitecture — Stage 4 grill-me](https://claude.ai/artifact/7tpEyGaCvfdvYYWUQJvJSU) | **living**: still evolves with the OOE model |
| [`interface-review.md`](interface-review.md) | [Interface spec changes — OOE session](https://claude.ai/artifact/EcuSx6yXG4dCmkT2ky2Cb7), Review tab | **closed**: rows A-25 to A-75 |
| [`interface-changes.md`](interface-changes.md) | the same doc, Changes tab | **closed** |
| [`ooe-diagrams.md`](ooe-diagrams.md) | the OOE doc's four diagrams, as text | hand-transcribed; see below |
| [`ar-handoff.md`](ar-handoff.md) | [AR handoff — CCV top-level architecture](https://claude.ai/artifact/5vrJfQoctw1tnTcSVZCAvY) | **closed**: the top-level architect's handoff of 2026-10-18, kept as the state of the role at that date |
| `rcu-arch-*.md` (10 files, one per tab: [overview](rcu-arch-overview.md), [conventions](rcu-arch-conventions.md), [pipeline](rcu-arch-pipeline.md), [register file](rcu-arch-register-file.md), [predicate file](rcu-arch-predicate-file.md), [R unit](rcu-arch-r-unit.md), [lane and memory](rcu-arch-lane-memory.md), [migration](rcu-arch-migration.md), [done, kill and reset](rcu-arch-done-kill-reset.md), [partition](rcu-arch-partition.md)) | [CCV RCU Architecture](https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB) | **living**: the RCU block architect's (RA's) RTL-depth spec |
| [`miu-spec.md`](miu-spec.md), [`dcu-spec.md`](dcu-spec.md) | [CCV per-block architecture specs](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35), MIU and DCU tabs | **living**: the MIU and DCU architect's (MA's) spec, which MI and DI build against (`docs/miu-impl.md`, `docs/dcu-impl.md`) |
| [`rau-arch.md`](rau-arch.md) | [CCV RAU Architecture](https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y) | **living**: AR's first pass, the RAU architect's (WA's) from its first edit (`docs/rau-arch.md`); its diagram as text in [`docs/rau-diagrams.md`](../rau-diagrams.md) |
| [`rau-spec.md`](rau-spec.md), [`pca-spec.md`](pca-spec.md) | [CCV per-block architecture specs](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35), RAU and PCA tabs | **living**: the RAU and PCA architect's (WA's) spec, which WI and PI build against (`docs/rau-impl.md`, `docs/pca-impl.md`) |
| [`syu-spec.md`](syu-spec.md) | [CCV per-block architecture specs](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35), SYU tab | **living**: the SYU architect's (SA's) spec, which SI builds against (`docs/syu-impl.md`) |
| [`fet-spec.md`](fet-spec.md), [`dec-spec.md`](dec-spec.md) | [CCV per-block architecture specs](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35), FET and DEC tabs | **living**: the FET and DEC architect's (FA's) spec, which FI and EI build against (`docs/fet-impl.md`, `docs/dec-impl.md`) |
| [`lane-spec.md`](lane-spec.md) | [CCV per-block architecture specs](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35), LANE tab | **living**: the LANE block architect's (RA's) spec, which LI builds against (`docs/lane-impl.md`) |

Each snapshot starts with a header naming its source, tab, revision, export
date and status; `tools/check-docs.sh` refuses one without it.

**The Review conversation is closed** at A-75. Its rows still open moved to
the [CCV cross-agent register](https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5)
under the raiser's prefix (A-75 is TI-1, A-71 is TI-2), and new items are
raised there, never as A-n rows. The register is a live working record, not
a design source, so it is not snapshotted. The AR handoff is snapshotted although
it is not a design source either: it is a one-time orientation note, and the
snapshot keeps what the role looked like when it changed hands. It is never
refreshed; a later handoff is a new snapshot. Rows A-1 to A-24 are an earlier
round, kept on the *Arch opens* tab of the
[per-block specs doc](https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35) and
not snapshotted here.

## When to refresh

- **The OOE microarchitecture doc**, whenever it changes, in the same commit
  as the code or interface change that follows from it. The commit then
  carries both the design text and what was built from it.
- **The RCU architecture doc** (RA's), whenever a tab changes, all ten tabs
  together, so the copies share one export date. The RCU implementation is
  built against these copies.
- **The LANE tab** (RA's), whenever it changes, in the commit that carries what follows from it.
- **The MIU and DCU tabs** (MA's), whenever either changes, both together, in the commit that carries what follows from it.
- **The RAU architecture doc and the RAU and PCA tabs** (WA's), whenever one changes, in the commit that carries what follows from it.
- **The SYU tab** (SA's), whenever it changes, in the commit that carries what follows from it.
- **The FET and DEC tabs** (FA's), whenever either changes, both together, in the commit that carries what follows from it.
- **The Review tab** no longer changes. `tools/check-docs.sh` still holds: every A-n from A-25 onward that the repo cites
  must be in `interface-review.md`. The check needs no access to the live
  doc.

## How to refresh

The export needs the Claude Docs connector, so an agent session does it:

1. Export the tab as markdown (the Docs `export` call, format `markdown`),
   noting the revision it reports, and save the decoded markdown.
2. Wrap it:

   ```
   tools/snapshot-doc.py ooe-microarchitecture EXPORT.md \
       --url https://claude.ai/artifact/7tpEyGaCvfdvYYWUQJvJSU \
       --doc "OOE microarchitecture — Stage 4 grill-me" \
       --tab "OOE microarchitecture" --rev REV --status living \
       --diagrams docs/design-snapshots/ooe-diagrams.md
   ```

   Use `interface-review` / `interface-changes` with `--tab Review` /
   `--tab Changes` and `--status closed` for the other two.

For the RCU doc, each tab is wrapped the same way as `rcu-arch-<tab>`, with
`--doc "CCV RCU Architecture"`, the tab's name and the revision its export
reports. An inline export arrives as base64. To get the bytes without
passing them through the session, have the Docs `create` call write a blob
from the tab (`{"from": {"object": "file", "id": <tab>}, "format":
"markdown"}`), then save its asset with the Artifact tool's `read` and
`path`.

The export turns each drawn diagram into a one-line placeholder.
`snapshot-doc.py` replaces it with that diagram's section of
`ooe-diagrams.md`, matched by caption, and refuses a placeholder it has no
text for. A new or redrawn diagram must therefore be transcribed there first,
from the live doc. It is the one hand-written part.
