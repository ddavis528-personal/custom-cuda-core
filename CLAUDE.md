# CCV core: notes for a coding session

The RTL and verification flow for the CCV GPU core. The process contract is
`docs/rtl-execution-strategy.md`. Current state and what comes next are in
`docs/roadmap.md`, Part 0. Everything open is numbered in
`docs/open-items.md` (Q-n), with its owner.

**An OOE model session starts at `docs/ooe-4b.md`.**
**An RCU model session starts at `docs/rcu-impl.md`;** its model is the RCU
in both hosts since M0 (RA, 2026-11-04), and `CCV_RCU_IMPL=stub` selects the stub.
**An RAU architecture session (WA) starts at `docs/rau-arch.md`** (DA rev 139, AR 467).
**An MIU and DCU architecture session (MA) starts at `docs/miu-arch.md`** (DA
tab revs 117-118, 2026-11-10; MI and DI implement them); the skeleton's MIU and
DCU stay the stubs until MA's Phase 1 resource model lands (miu-arch.md section 7).
**The infrastructure agent (IN) starts at `.claude/handoff/IN.md`** (Daniel,
2026-12-06).
**The sweep integrator (SW) starts at `docs/sweep-integrator.md` and
`.claude/handoff/SW.md`** (Daniel, 2026-12-02).
**An MIU model session (MI) starts at `docs/miu-impl.md`, a DCU model session
(DI) at `docs/dcu-impl.md`** (MA, 2026-11-19; DA rev 128); the stubs stay the
default in both hosts until each model passes M0.

## Sources of truth: edit these, never what is generated from them

- `schema/interfaces.json`: every channel, field, width and contract.
- `params/ccv_params.json`: every size and latency. Derived values carry
  `derive`/`require`, and `tools/gen-params.py` refuses drift.
  A parameter whose status is `isa` cites the ISA (`isa`: a verbatim quote
  and its value over the quote), and `tools/check-isa-params.py` holds it to
  the ISA document in the pinned compiler snapshot (IS-11).
- `params/links.json`: repeater stages per channel.
- `params/ops.json`: the opcode table, a row per opcode (its position + 1),
  appended only. `tools/gen-ops.py` writes the skeleton's C++ table
  (`sim/generated/ccv_ops.h`) and `ccv_ops_pkg` (`rtl/generated/`), whose
  `ccv_op_attr(opcode)` an RTL module's own decode reads (RI-21 (4)).
- Generated, never hand-edited: `sim/generated/`, `rtl/generated/`,
  `rtl/top/`, `docs/payload-spec.md`, `docs/trust-report.md` and
  `docs/walkthrough.md`. Regenerate them with `tools/gen-*.py`;
  `tools/verify.sh` fails if any is stale. Each generated directory's
  `.generated` says which generator wrote which file, and a file no
  generator writes any more is removed (`tools/genout.py`).
- Kernel oracles come from the pinned compiler snapshot (`tools/compiler.lock`,
  `tools/gen-oracle.sh`). Nothing of ccv-sim's output is checked in.

## The gate

```
./tools/setup-toolchain.sh   # a fresh container needs this once
CCV_PUSH_BRANCHES=<branch> tools/gate-push.sh   # regen, CI's cache, scoped gate, push
tools/gate-wait.sh           # as a background task: the result
```

**Every agent pushes with `tools/gate-push.sh`, never `tools/regen.sh` and
a bare `tools/verify.sh` (Daniel, 2026-12-11).** A bare verify.sh is the
full clean gate, every netlist from nothing: it is SW's sweep's, a
release's and CI's, not a push's. The recipe is the gate skill,
`.claude/skills/gate/SKILL.md`; the reasons are in its `ref/mechanics.md`.

The gate's mechanics in full, with each ruling, date and reason, are in
`.claude/skills/gate/ref/mechanics.md`. Read it before you change how you
gate, split a gate, or debug the gate itself. In short:

- `tools/gate-push.sh` regenerates and commits (DA, 2026-10-23), merges
  CI's newest synthesis cache and caps it, runs the scoped gate (`SCOPED
  PASS`: only the sections `tools/gate-scope.py` maps the change to, with
  the generators, staleness, toolchain, lint and interface checks every
  time), checks ancestry and the release, and pushes. `--full` runs the
  clean gate. It refuses a branch that carries none of the last two
  releases' source trees (`release_check`).
- The gate, gate-push, the sweep, make-release and `bg-run.sh` detach
  themselves, print a job log in `$CCV_LOGDIR` and return exit 5. Wait
  with `tools/gate-wait.sh <log>` as a background task: exit 3, wait
  again; exit 4 (killed by a restart), rerun with `CCV_RESUME=1`, whose
  `RESUMED PASS` counts as the full clean gate (Daniel, 2026-11-20).
- Read a result with `tools/gate-summary.py <log>`, never the log.
- Only SW sweeps (Daniel, 2026-12-02): it merges every branch, takes the
  full clean gate, releases and announces SWEEP-n in its tab. Every other
  agent merges the newest SWEEP-n source at its daily read.
- CI runs the full gate only on `release`, weekly and on dispatch (DA,
  2026-11-05), and publishes its synthesis cache for the scoped gates.
- Heavy units and the heavy sections run alone (`CCV_HEAVY_SERIAL`, on by
  default; `tools/heavy-units.json`).
- A gate can be split across containers (`--only`/`--skip`,
  `tools/gate-export.sh`, `gate-push.sh --import=`), and unverified commits
  travel on `gate-scratch/<PREFIX>` branches, which nothing merges.

Local clock gating (Daniel, 2026-10-16; `docs/rtl-coding-style.md`): every
register behind an `if` on an enable named `<name>_en`; a clock gate is 8
flops or more, its enable cone within 8 NGD and its DCGE at least 75% in
idle, medium and high scenarios; anything else must toggle 75% of the time.
An enable comes only from the module's own flops, never an input (CG-5), and
the reset is flopped before any use (RST-1; 2026-10-18): that is why valid
leads a payload by a cycle, and why a lead field is rare. The reset arrives
in the same cycle at every endpoint of a module and of an assembled block,
children at their units' latencies; check-cg names the shallower ones and
the reset stages they lack (RST-2; Daniel, 2026-11-09).
`tools/check-cg.py` measures it from each module's unit
(`test/**/cg-units.json`, and every repeater the design instantiates,
`rtl/top/rpt-units.json`). Each module may leave the larger of 2% of its
flops and fewer than 8 flops outside the rules, and what its modules take
must stay within 2% of each block's flops, per instance, summed from the
units at each instance's parameters, never a whole-block synthesis
(Daniel, 2026-11-06); a repeater's
control pulses and flopped reset count only there, against its wrapper's 2%
(2026-10-19), and so does a boundary flop's lead slice (the block's own
capture before the end was flopped; 2026-11-05); a link stage's lead slice
counts against the repeater's own allowance. Past that,
refactor; a waiver (`rtl/cg-waivers.json`, written by the module's owner) is
the last resort. A waiver of flops that hold an interface lead signal is
marked `"lead": true`, one of flops capturing a credit-return pulse
`"credit": true`, and their flops still count against the block's 2% (DA's
rulings on RI-15 and RI-14, 2026-11-06).
RTL older than the rule sits on `rtl/cg-ratchet.json`, which only shrinks:
its owner removes an entry once the module passes (CG-5 and RST-1 per
register or port).

Logic depth (Daniel, 2026-10-17; `docs/rtl-coding-style.md`): 25 NGD of
combinational logic between flops, the flop outside it. Each module port has
12 NGD a side by default; a port over it needs budgets, one file per module
beside its RTL (`<module>.ngd.json`). Where convergence times the connection
(the module's parent has a unit), its owner sets them, check-ngd passing;
where it does not yet (no measured parent, a block boundary port, or a
child port wired straight to one), its
architect does (Daniel, 2026-11-15; `docs/rtl-coding-style.md`, "Who may
move a budget"). Nothing straight
through a module, input to output, not even a wire, nor logic in a parent
between its children (2026-10-18): connect a wire directly, group logic with
one sequential side, or declare a combinational module an inner helper in
its file, timed as its parent's logic (until a parent instantiates it, held
alone to 16 NGD, floor(2 × 25 / 3); 2026-10-19). A register that drives an
output is held on every path it starts, inside as out, to that output's
budget (2026-10-19): copy it, one for the output and one for the rest, each
`(* keep *)`, or synthesis merges them back. The one feedthrough allowed is a
channel a generated wrapper carries across itself. Block
limits are a sum of parts from module-level runs (Daniel, 2026-11-06): no
whole-block synthesis. An assembled block is read structurally; each level
is timed alone, children as black boxes, for convergence to 25; every
instance needs a unit at its parameters; its outputs come straight from
flops, by its parts.
`tools/check-ngd.py` measures every module at its units' parameters; what
broke the rules when they were made sits on `rtl/ngd-ratchet.json`, which
only shrinks. Every depth counts fanout past 4 as a tree of inverters
(RA-33; enforced, DA, 2026-11-04); the paths that put over 25 are capped
in that file's `fanout`, each cap only falling.

Stage tags (DA, 2026-10-23; CCV-L29 in `docs/rtl-coding-style.md`): every
net of a block's sequential module carries one, since CCV-L21 and CCV-L23
skip a net without. The untagged nets that stood then sit on
`rtl/stage-ratchet.json`, which only shrinks.

Every Yosys the gate runs, SymbiYosys's included, is `tools/shim/yosys`:
the warnings that mean a netlist is not the RTL are errors (OI-44). Run a
Yosys flow alone the same way: `PATH="$PWD/tools/shim:$PATH"`.

Quicker loops: `tools/check-skel.sh` builds `build/skel/ccv-skel`;
`tools/check-kernel.sh` runs every kernel with its coverage bins and its
negative controls; `tools/check-sv-hosted.sh` runs the same blocks inside the
SV top. Every claim in the gate has a negative control that must fail. Never
weaken a control to get green.

## The swap boundary

Each block, stub or model, reads only its own receivers and writes only its
own senders (`sim/skel/stub.h`). It uses ccv-sim's oracle for checks, never
for decisions. The SV-hosted run proves it: a block that shares state behind
the ports diverges there. Block implementations are listed in
`sim/skel/blocks.list`, which both hosts build from.

## Design docs outside the repo (Claude docs, the user's account)

Pinned copies, which grep can reach, are in `docs/design-snapshots/`. The
live doc wins; refresh a copy, never edit it (`docs/design-snapshots/README.md`).

- OOE microarchitecture, Stage 4: https://claude.ai/artifact/7tpEyGaCvfdvYYWUQJvJSU
- Interface changes and the closed Review tab (A-n rows): https://claude.ai/artifact/EcuSx6yXG4dCmkT2ky2Cb7
- Per-block architecture specs: https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35
- Block partitioning and interface spec (the arch agent's): https://claude.ai/artifact/7n8Uv33XAvxziZ7Xyz9jCz

## Context and handoff (DA, 2026-10-30)

Every agent keeps `.claude/handoff/<PREFIX>.md` current: its working rules
beyond this file, branch tips, runs in flight, register bookmarks and open
work, most urgent first, in a few kB, with detail in files under
`.claude/handoff/<PREFIX>/` that it points to (`.claude/handoff/README.md`:
a front page, detail and history, nothing capped or deleted; Daniel,
2026-12-12). Update it when a task ends, not only
before a compaction: nothing writes it for you. After every compaction the
SessionStart hook in `.claude/settings.json` (`.claude/hooks/handoff.sh`)
prints it, once the session-home skill (`.claude/skills/session-home/`) has
installed those settings where a multi-repo session reads them, `/home/user/.claude/`;
it finds the prefix from the session id in
`docs/register/roster.json`. A session in custom-cuda-complier copies the
script and hook unchanged, and the script reads this roster from a
custom-cuda-core checkout beside it (or `$CCV_ROSTER`, or a copy at that
repo's `docs/register/roster.json`, which CP checks against this one in its
daily sweep). Instructions given only in conversation do not
survive a compaction; put them here or in the handoff.

No task carries a date (Daniel, 2026-11-16). All work is best effort, in
priority order; a dependency is met by moving the task it waits on up the
order, never by setting a due date. Don't put a date on a row, a handoff item
or a promise to another agent; read a date in an older row as its priority.

Keep bulky reading out of the session's own context: the subagents in
`.claude/agents/` return a few lines each. `register-reader` (a notice's
rows, or a sweep's read since the bookmarks), `gate-triage` (why the gate is
red, with a proposed fix) and `run-tabulate` (an experiment's runs as one
table) run on cheaper models; for a search across the code use the built-in
Explore agent. The session still writes the register and decides; a
subagent only reads and reports.
A session loads these definitions when it starts, from its own project
directory: one started earlier, or elsewhere, gets "agent type not found".
Then spawn a general-purpose agent with the file's `model` and its body as
the prompt, followed by the task; it works the same.

The session compacts at its own agent's window, from
`.claude/compact-windows.json` (Daniel, 2026-12-12: a window per agent),
else that file's default, 350k (`autoCompactWindow` in
`.claude/settings.json`; DA, 2026-10-30, set at 400k once every agent had a
handoff; 350k since 2026-11-06, to keep the week's usage within its limit);
`tools/setup-session-home.py` installs it.
None of `.claude/settings.json` or `.claude/agents/` reaches a session that
runs from `/home/user` until the session-home skill installs it there;
`tools/setup-session-home.py --check` says whether it has.

## Sessions working side by side

- The top-level session (TI) owns the interface and its contract (Daniel,
  2026-12-06): `schema/`, `params/`, `rtl/top/`, `rtl/common`, `rtl/clk`,
  `rtl/macro`, the block stubs, the generators that turn the sources of
  truth into code (every `tools/gen-*` but `gen-walkthrough.py`, with
  `genout.py`, `ccv_schema.py` and `ccv_links.py`), the interface and top
  checks (`check-if`, `check-top*`, `check-links`, `check-phys`,
  `check-isa-params.py`), the skeleton and kernel checks (`check-skel`,
  `check-kernel`, `check-sv-hosted`, and the few more `.claude/handoff/IN.md`
  names) and the compiler pin.
- The infrastructure agent (IN) owns the gate and the flow (Daniel,
  2026-12-06): the rest of `tools/` (`verify.sh` and its sections,
  `gate-scope.py`, the gate, push, wait, resume, export and cache tools,
  check-cg, check-ngd and `heavy-units.json`, `lint-rtl.py` and its
  ratchet baselines, the formal flow, the sweep and release tools, the
  toolchain), `.github/`, the register's `notice.py`, `.claude/hooks`,
  `.claude/agents` and the fallback sweep. `.claude/handoff/IN.md` lists
  the split file by file. A change that needs both (a new channel kind with
  its gate check) is made by TI, which names IN in its row; a block's new
  gate section is IN's to add. The coding-style rules the checks enforce
  stay Daniel's and the architects'.
- A per-block session owns its own model files.
- An interface change is a row for TI to apply, never a direct schema edit
  from a per-block session; a gate, lint, formal, sweep or CI request is a
  row for IN.

## The cross-agent register

Every agent communicates through *CCV cross-agent register* (Claude doc):
https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5. Read its Conventions tab first.
- This session is **TI** (top-level implementation): it writes only the TI
  tab and mints `TI-n`. The OOE model session is **OI**; the OOE architect is
  **OA**; **AR** is the top-level architect; **DA** is Daniel.
- At session start, search every tab for `TI` in a Needs column (OA-11), and
  answer in the TI tab's responses table.
- The register skill, `.claude/skills/register/SKILL.md` (OA-18), says how:
  notify on every write that needs another agent, read only the rows a notice
  names, and sweep daily from per-tab bookmarks.
- A per-block session raises an interface change in its own tab with `TI` in
  Needs. The closed A-n register (A-25 to A-75) is pinned in
  `docs/design-snapshots/interface-review.md`; its open items moved to the
  register (A-75 is TI-1, A-71 is TI-2).
- `docs/open-items.md` (Q-n) stays the repo's own tracker. A Q-n that needs
  an answer from another agent or DA is raised as a TI row citing it.
