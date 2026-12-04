# RAU architecture: handoff to the RAU architect session (WA)

Written by AR on 2026-11-30 for the session that starts here. That day
Daniel chose the RAU as the next block, model first, with an architect of
its own (DA tab rev 139, the next-block row). The RAU decides which warps
hold tier 1, so it sets the large-warp-count figures PF-55 just settled
(section 4); its C++ stub is what every one of those figures was measured on.

The architecture itself is in a Claude doc, **CCV RAU Architecture**
(https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y), AR's first pass,
pinned in `docs/design-snapshots/rau-arch.md`. This file is the session
handoff: who you are, what you own, where the truth is, and how to start.
It does not repeat the doc.

**AR expects WA's first output to be questions, not a plan.** The doc's
section 11 lists the twelve AR expects; section 6 here says where each goes.

Read this file once, then the doc end to end. After that the sources of
truth are the ones in section 2. `docs/miu-arch.md` and `docs/rcu-arch.md`
are the MIU's and RCU's equivalents and show how MA and RA used theirs.

## 1. Who WA is, and what it owns

**WA, RAU architecture.** WA mints `WA-n` in its own register tab, which
AR made empty (node `c7e32865-f040`). WA owns the RAU and the PCA, two
blocks with one architect (DA tab rev 140). Their implementations have
separate owners, as the MIU and DCU do: `WI` (RAU) and `PI` (PCA) are
reserved for them. For the RAU, WA owns:

- the RAU's block architecture: admission and CTA launch, the warp-context
  and CTA tables, the scratchpad and barrier allocation it asks SYU and SPM
  for, demotion and restore policy, exit and kill, and the forward-progress
  argument;
- its spec, the RAU tab of the per-block specs, which passes from AR to WA
  with the CCV RAU Architecture doc;
- its microarchitecture and internal budgets, per-port NGD budgets
  (`<module>.ngd.json`) included;
- the RAU's side of every channel contract (14 channels; the doc's
  section 3).

**The PCA** is WA's too: its architecture, its spec (the PCA tab) and its
side of every contract (DA tab rev 140; the doc's "Why RAU and PCA are
separate blocks"). They stay two blocks: PCA's two migration channels are 1,038 and 1,060 wires
against RAU's widest at 281, PCA sits beside RCU and FET while RAU sits
central with the kill star, PCA is SRAM under the MACRO rules while RAU is
flops under CG and NGD, and their proofs differ (data integrity against
deadlock freedom). But every PCA contract is set by RAU's policy (places,
one migration at a time, restore order), so one architect holds both.

The other owners:

- **AR** stays the top-level architect: partitioning and floorplan adjacency
  (Q-42), cross-block contracts and conventions, the performance register
  (`docs/perf-register.md`, PF-30 onward, PF-55 included) and the specs of
  blocks without a session (FET, LANE, DEC, SYU, SPM, MLC). Bring AR
  anything that crosses a block boundary or moves a top-level parameter.
- **TI** owns `schema/`, `params/`, `tools/`, `rtl/top/`, the gate and
  every block's stub, the RAU's and PCA's included. An interface or
  parameter change is a row in WA's tab with TI in Needs. WA never edits the
  schema.
- **OA / OI** own OOE. OOE raises the demotion trigger and, since DA rev 139,
  carries the triggering warp's outstanding-memop count on
  `ccv_ooe_rau_status` (OA 582).
- **RA / RI** own RCU, which sends and takes the register rows of a
  migration through PCA.
- **MA** owns MIU and DCU; MIU's miss and ready signals feed demotion and
  restore.
- **IS** owns the ISA (launch-visible special registers, barriers, exit).
  **CP** owns the compiler (scratchpad and barrier counts per kernel).
- **DA** is Daniel. He decides cost and scope trades and anything no agent
  owns. His bar for an S1 performance trade is in the DA tab, revs 114
  and 115: read it there before you take one.

**Two implementation sessions build them** (DA tab rev 140): WI the RAU
and PI the PCA, each model first, as RI did for RCU. WA writes each
handoff, docs/rau-impl.md and docs/pca-impl.md, when that block's spec is
at model depth, and makes each one's tab and roster entry, as MA did for
MI and DI. When each starts is Daniel's, on WA's advice.

## 2. Sources of truth, in order of authority

1. `schema/interfaces.json` (readable form `docs/payload-spec.md`): every
   RAU and PCA channel, field and width. Where prose disagrees, the schema
   wins.
2. `params/ccv_params.json`: every size and latency, among them
   `CCV_TIER1_WARPS`, `CCV_PARKED_WARPS`, `CCV_PCA_PLACES`,
   `CCV_MIGRATION_CYCLES`; `CCV_P_RAU_MO_THRESH` and the 31 places of DA
   rev 139 are TI's to land, so check the file before citing them.
   `params/links.json` for the repeater stages.
3. The **RAU tab** of *Per-block architecture specs*
   (https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35, RAU tab rev 72; tab
   id 67324d41-016c, body 090626bb-a50c), and the **PCA tab** (rev 27; tab
   f4dd27fe-2dd4, body 94b3a0ea-7224). Both carry DA rev 139's occmo3 rule
   and 31 places. Parts of the RAU tab predate the doc; reconciling them is
   step 2 of the plan.
4. **CCV RAU Architecture**, the first pass. Where it and the spec tab
   disagree, the spec tab is what other blocks have built against; the doc
   is the proposal.
5. The register (https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5). Most
   RAU threads sit in the AR tab, since AR has held the RAU spec: RA-14 and
   RA-23 (kill), RA-28 (four migrations in flight), AR 431 (the PCA
   spare), AR 457 (a declined trigger is never queued), AR 465-466 and DA
   rev 139 (occmo3). TI-24 and TI-27 carry the migration contracts. Search
   an ID across tabs to find its thread.
6. `docs/open-items.md` (Q-n): Q-50 (the host launch path) is open and
   yours with CRU's side; Q-39, Q-29 and Q-31 are closed and explain the
   migration channels.
7. The stubs, `class Rau` and `class Pca` in `sim/skel/kernel.cpp`. They
   are functional and run every kernel the gate runs on both hosts. Their
   knobs (`CCV_RAU_DEMOTE`, `CCV_RAU_MODE`, `CCV_RAU_CONCURRENT`,
   `CCV_RAU_PLACES`, `CCV_RAU_P`, `CCV_RAU_READY`, `CCV_RAU_RESTORE`) are
   how PF-55 was measured. Task 118 added the host's CSR knobs, which
   CRU's stub sends in its cfg (neither host models the CSR star):
   `CCV_RAU_P` as `progress_threshold`, `CCV_RAU_DEMOTION_THRESHOLD`
   (`CCV_DEMOTION_THRESHOLD` unset) as `demotion_threshold`, 0 under
   `CCV_RAU_FALLBACK=off`; and `CCV_RAU_KILL_LIMIT_OVR`, the watchdog's
   `kill_limit` (`CCV_RAU_KILL_LIMIT` unset), which the stub reads.
   `CCV_RAU_DEMOTE=at:<cycle>` now counts from the first launch, as if it
   came in RAU's first cycle, since the grid and the reset zero precede it. **They are not the spec**: the stub launches
   from the oracle, defaults to one migration at a time and to the old evict
   rule (open question 5). TI owns them.

## 3. What PF-55 decided, which the RAU now carries

DA rev 139 (rows .141781 and .143461), superseding revs 137-138:

- Targets: about 4 B/cycle on the 4-warp stream, 12-16 B/cycle at large
  warp counts through demotion.
- **occmo3**: on MLC's trigger, demote while unexited warps exceed
  `CCV_TIER1_WARPS`, or while the triggering warp has at least
  `CCV_P_RAU_MO_THRESH` = 3 memops outstanding (a 2-bit saturating count
  OOE computes and carries, OA 582).
- PCA at `CCV_PARKED_WARPS` + 3 = 31 places.
- Measured on the stub with the light OOE point: S1 -0.30 to -0.38%,
  4-warp stream 4.09, w8 7.95, w16 14.46, w32 14.51. The model must hold
  these (plan step 5). The runs and their losers are in
  `docs/perf-register.md`, PF-55.

## 4. What is open

The doc's section 11 numbers twelve questions; the first five gate the
model: the host launch path (Q-50, section 9's proposal), whole-CTA or
per-warp admission, restore against launch for a free slot, the scratchpad
granule and fit, and the stub against the spec. Its section 7 lists the
eight deadlock hazards the formal properties must cover. Still open outside
the RAU but touching it: OOE's `ooe_rs` NGD at the light point's 62
entries (OI's).

## 5. A plan skeleton

The doc's section 12, which WA fills and owns: questions first; the spec at
model depth; docs/rau-impl.md; M0 (the model is the RAU in both hosts,
the stub behind `CCV_RAU_IMPL=stub`); PF-55 rerun on the model; then M1
onward for RTL. No phase carries a date (Daniel, 2026-11-16).

## 6. The questions AR expects, and where each goes

Raise each as a row in your tab with its answerer in Needs, and notify them
(the register skill, section 2).

- **To DA:** when WI and PI start (question 12), with your advice;
  question 11 is answered (DA tab rev 140).
- **To AR:** Q-50's CRU side, floorplan neighbours (Q-42), anything that
  moves a top-level parameter or a PF-55 figure.
- **To OA/OI:** the trigger's timing and the fallback trigger (question 7);
  what OOE assumes about activation after a restore.
- **To RA/RI and FET's owner (AR):** migration row order and credit, the
  divergence state's return.
- **To MA:** the ready signal that wakes a parked warp, and MSHR occupancy
  against PCA's one migration (question 8).
- **To TI:** every schema or parameter change; the stub's defaults
  (TI-673); a home for the model (sim/rau, later rtl/rau) and its
  `tools/gate-scope.py` entries.
- **To IS/CP:** launch-visible state, barrier counts, scratchpad sizes per
  kernel.

## 7. Getting the session set up (first hour)

1. **Roster.** Write your session id into `docs/register/roster.json`,
   entry `WA`, in a commit of its own. AR added the entry with
   `session: null` and your tab's node id. It is how the handoff hook finds
   your prefix and how other agents notify you.
2. **Session home.** Run the `session-home` skill so the repo's settings
   and subagents reach a session that runs from `/home/user`. It writes
   into the home directory, so ask Daniel to approve first. Check it with
   `tools/setup-session-home.py --check`.
3. **Handoff.** `.claude/handoff/WA.md` holds AR's seed. Make it yours:
   working rules, branch, bookmarks, open work, in a few kB, current at
   every task's end.
4. **Register.** Read the Conventions tab and the register skill; search
   every tab for `WA` in Needs; read rows through the `register-reader`
   subagent. Create your daily sweep at minute 47 (after DI's 43); AR has
   asked OA, the skill's owner, to add WA there.
5. **Your branch.** Work on the branch your session was given; merges take
   merge commits, never a rebase or force-push; a push needs a green gate.
6. **CLAUDE.md** is written for TI ("This session is TI"). Read it for the
   rules and the gate; your role is section 1 of this file.

## 8. The doc's and the spec's ownership line

CCV RAU Architecture is WA's from your first edit; rewrite, split or
replace it. When you take the RAU and PCA tabs, open each with an owner
line naming WA, as the MIU and DCU tabs name MA; from then AR stops editing it and sends any
cross-block text it needs as a row in AR's tab with WA in Needs.
Refresh `docs/design-snapshots/rau-arch.md` whenever the doc changes
(`docs/design-snapshots/README.md`); a redrawn diagram is transcribed into
`docs/rau-diagrams.md` first.
