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
`.claude/skills/gate/SKILL.md`; the reasons follow here.

Run `tools/regen.sh` and commit what it changes before every gate (DA,
2026-10-23); `tools/gate-push.sh` does it for you. `docs/walkthrough.md` is built from the gate's own runs, so the
gate can compare it whole only at its end; a stale one used to cost a whole
gate. Its inputs that move it most (the compiler pin, schema, params, the lint
rule count, the gate's sections) are fingerprinted into its last line, and the
gate checks that fingerprint in its first minute.

After the generators, the sections run as parallel jobs, `CCV_JOBS` at a
time (default every core; `CCV_JOBS=1` is serial), each section's log in
`build/verify/<job>.log` with its time. A job that reads another's build
products names it in `after` in `tools/verify.sh`; no two jobs that may run
together share a build directory. A section's own build directory (`owns`
there) is removed once it passes and every job that reads it is done, and
check-cg and check-ngd remove each unit's work directory once it is measured
(DA, 2026-11-09); a failed section keeps its own, and `CCV_KEEP_BUILD=1` and
`CCV_KEEP_UNIT_BUILD=1` keep them all. check-cg and check-ngd measure their
units `CCV_JOBS` at a time too, and share one Yosys netlist per unit through
`build/synth-cache`, ABC's maps too, keyed by everything a run reads. The
full gate clears it first; `tools/verify.sh --cached` keeps it for an
intermediate run, whose result reads `CACHED PASS`.
Under `CCV_HEAVY_SERIAL`, on by default in every gate, local and GitHub's
(DA, 2026-11-01 and 2026-11-02; `CCV_HEAVY_SERIAL=0` turns it off for a run),
check-cg and check-ngd measure each unit `tools/heavy-units.json` names
alone, with nothing else of either beside it, and fail a unit it does not
name whose one command peaks over its light limit. The same switch keeps
the sections that file lists under `sections` (check-cg and check-ngd)
from ever running side by side, every other section keeping `CCV_JOBS`
(SW-7; Daniel, for sweeps: serialize the jobs with a history of memory or
disk trouble); `tools/gate-apart.py` checks the gate's own spans after its
pool and fails it if two overlapped.
Both queue their heavy units first, then the rest slowest first by the last
clean gate's unit times (DA, 2026-11-03), a record in
`$CCV_LOGDIR/unit-times/` that only a clean gate writes.
GitHub's CI (`.github/workflows/ci.yml`, pinned to ubuntu-24.04) runs the full
gate only on a push to `release`, weekly and on dispatch (DA, 2026-11-05): a
working branch is gated where it is pushed from, never again on GitHub.
A push to a working branch takes the scoped gate (OI-95; DA, 2026-10-31):
`tools/verify.sh --changed <base>` keeps the cache and runs only the
sections `tools/gate-scope.py` maps the change to, with those they wait on;
the generators, the staleness check, the toolchain, lint and the interface
checks run every time, and schema/, params/, the gate's own tools and any
path the map does not name run every section. Its result reads `SCOPED
PASS`, never `PASS`, and a push still never goes out red. The daily sweep's
merge and every release take the full clean gate (Daniel, 2026-10-21, kept
there), which catches a gap in the map or the cache key within a day.
A scoped gate starts from CI's synthesis cache (DI-152; Daniel,
2026-12-05): GitHub's CI, after its clean gate on each push to `release`,
publishes that gate's `build/synth-cache` on the GitHub release
`synth-cache` (`tools/cache-publish.sh`; a session cannot write releases),
and `tools/gate-push.sh` merges the newest before a scoped gate
(`tools/cache-fetch.py`: a commit on `release`, its sha256, every member a
cache entry, never over a local one; `CCV_CACHE_FETCH=0` skips it). A cache
key names files relative to the repo root, so an entry made in CI hits in
any checkout. A unit the change does not touch is then a cache hit.
The cache only grows, so gate-push also caps it before a scoped gate
(`tools/cache-fetch.py --prune`: least recently used first, a hit refreshes
its entry; `CCV_SYNTH_CACHE_MAX_GB`, default 6).
One session sweeps (Daniel, 2026-12-02; `docs/sweep-integrator.md`): the
integrator, SW, merges every branch with `tools/daily-sweep.sh
--integrator`, leaving out (never resolving) a branch that conflicts outside
generated files, takes the full clean gate, releases, and announces SWEEP-n
in its register tab, once a day and without notices (Daniel, SW-8: a notice
only for a sweep carrying urgent infrastructure). No other agent runs a
sweep: each, at its own daily register read, merges the source commit the
newest SWEEP-n names, settles its own dropped branch, and pushes with the
scoped gate, which `tools/gate-push.sh` refuses unless the branch carries one
of the last `CCV_RELEASE_LAG` (2) releases' source trees (`release_check`):
what a scoped gate skips, it pulled from a commit the clean gate passed.
A gate may be split across containers (OI-101; DA, 2026-11-01): run part of
it in another one with `tools/verify.sh --only`/`--skip` (`PARTIAL PASS`),
pack it with `tools/gate-export.sh` (`--cache` adds the synthesis cache,
`--cache-only` sends that alone), and push with `tools/gate-push.sh
--import=<file>`, which skips the sections the file passed and joins the two
with `tools/gate-combine.py`: the same commit and tree, every needed section
passed exactly once. Its result reads `SPLIT PASS` or `SPLIT SCOPED PASS`.
The unverified commit and the export travel on scratch branches
(`tools/gate-scratch.sh`; OI-102, DA, 2026-11-01): `gate-scratch/<PREFIX>`
and `gate-scratch/<PREFIX>-export`, which nothing merges or gates. A
session cannot delete a branch (the proxy refuses it), so each send
overwrites the last. Every agent's sweep skips `gate-scratch/*`, and CI
ignores them.

Routine moves are one command each, printing a few lines with the logs in
`$CCV_LOGDIR` (default `~/ccv-logs`; DA, 2026-10-30): `tools/gate-push.sh`
(regen and commit, the scoped gate against what the target branches hold, or
the clean one with `--full`, an ancestry check and the release check, push to
`$CCV_PUSH_BRANCHES`, clear build but the synthesis cache) and, for SW alone, `tools/daily-sweep.sh` (merge every
remote branch but release and `gate-scratch/*`, regen, `tools/make-release.sh --push`, push,
clear; it stops, exit 3, on a conflict outside generated files; a merge
past 300 s falls back to `tools/sweep-merge.sh`, one merge base (several merged into a virtual one, RI-65) with each
conflict settled only where one side's history holds the other's exact
blob, the one procedure every agent's sweep uses (AR 425)). Read a
gate's result with `tools/gate-summary.py <log>`, not the log, and run any
other long job as `tools/bg-run.sh <name> <cmd...>`, which ends in one line.

A gate outlives a session's background task (killed at 2 hours) and an
idle container (reclaimed, with what it runs); both lost gates daily (DA,
2026-11-13). So `tools/verify.sh`, `gate-push.sh`, `daily-sweep.sh`,
`make-release.sh` and `bg-run.sh`'s command detach themselves
(`tools/detach.sh`: their own session, `setsid nohup`), print a pid and a
job log in `$CCV_LOGDIR`, and return at once with exit 5, never 0, so an
older caller reading it as the gate's stops (OA-414). Then run
`tools/gate-wait.sh [<job log>]` (default the newest) as the session's
background task: it ends with the job's result and exit status, or with
`waiting` (exit 3) before 2 hours, when you run it again at once, or
`killed` (exit 4) after a restart, when you start the job again with
`CCV_RESUME=1` (IS-27): verify.sh carries over the sections the killed run
passed on the same commit, tree and arguments (`tools/gate-resume.py`), a
full run keeps the synthesis cache only if its own clear began it, and the
result reads `RESUMED PASS` with the count, which counts as the full
clean gate for a push, the sweep and a release (Daniel, 2026-11-20); the sweep then leaves branches
that moved to the next sweep, as `--skip` would. While it
waits the session is active, so the container stays. Calls between these
tools, CI, and `CCV_FOREGROUND=1` run in place; `tools/check-detach.sh`
holds it, with controls.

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
work, most urgent first, in a few kB. Update it when a task ends, not only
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

The session compacts at 350k tokens (`autoCompactWindow` in
`.claude/settings.json`; DA, 2026-10-30, set at 400k once every agent had a
handoff; 350k since 2026-11-06, to keep the week's usage within its limit).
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
