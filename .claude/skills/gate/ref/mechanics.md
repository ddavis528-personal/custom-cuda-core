# The gate's mechanics, in full (moved from CLAUDE.md, The gate, 2026-12-12)

CLAUDE.md keeps the summary; this is the text it summarizes, word for word.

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
A heavy unit is a large one under the unit size cap (Daniel, 2026-12-16;
`docs/rtl-coding-style.md`, Unit size): no unit is over 300,000 cells but
those on `rtl/size-ratchet.json` (Daniel, 2026-12-17: miu_rec_80, measured
alone as before), and both checks stop at any other before its harness or
mapping, so it cannot take the container's memory while it fails.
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
path the map does not name run every section. Three of the gate's own tools
are scoped by what changed in them, against the base (Daniel, 2026-12-25:
tighten the scope wherever possible): a change inside verify.sh's
`job_<name>()` reaches that section alone, and one in its prelude or
dispatch every section; a change to lint-rtl.py reaches its runners (s1d,
ooe_rtl), and check-cg's, check-ngd's or ccv_slang's sections only when it
touches a definition the names they import reach; a change to gate-scope.py
is gated by iface and also by the base's own map, so a map change is never
gated by less than the map before it allowed. rtl/lint/ reaches s1d alone,
held there by the selftest's fixture guards. Without a base (`--paths`)
each stays ALL. Its result reads `SCOPED
PASS`, never `PASS`, and a push still never goes out red.
Its base is two (Daniel, 2026-12-12): the newest commit the target branches
hold and the newest release source the push carries (`release_source` in
`tools/push-lib.sh`), `--changed <tip>,<source>`. `tools/gate-scope.py`
runs a section only if both changes reach it (`meet`): one whose inputs
match either base's passed that base's gate, the push's own scoped gate or
the integrator's full clean one. So merging a SWEEP source is not gated
again. The meet is of sections, never of paths: a section reading one path
changed since each base sees a combination neither gate ran. The daily sweep's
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

## Disk: the preflight, the watch and the record (Daniel, 2026-12-16)

Gates ran out of disk partway, again and again, and each failure read as
whichever section hit it first ("likely memory or disk"). Nothing asked
before a run whether the disk held it: `cache-fetch.py` skips a fetch it has
no room for and `ccache_size()` keeps headroom when it raises ccache's
limit, but each protects only itself. On 2026-12-16 a push gate started
with 6.9 GB free beside 21 GB of stale worktrees' `build/`.

`tools/disk-preflight.py check --mode <full|scoped|synth|cached|partial>` runs
first in `verify.sh`, `gate-push.sh`, `daily-sweep.sh` and
`make-release.sh`, before each detaches, so a refusal reaches the caller
at once, exit 1; `verify.sh` checks again inside gate-push, after regen and
the cache fetch. Free space is statvfs's `f_bavail`, df's Avail: in a cloud
container the session's remaining allowance, whatever Used says. A run of a
mode needs the most any of its mode's last 10 recorded runs used, x 1.1,
never under half the mode's default, plus `CCV_DISK_MARGIN_GB` (2); with no
record, the default: full 25 GB (DA, 2026-11-09: a full gate's build/
peaked near 25 GB), else 16 (AR 575, IN-99: it was 20, and refused a
scoped gate seeded from CI's cache at 18.5 GB free, where seeded runs had
used at most 15.1 GB). `CCV_DISK_NEED_GB` sets it outright (the
fixtures' 0). A scoped push's preflight in gate-push adds the cache seed it
is about to fetch (`cache-fetch.py --plan`: the newest asset unpacked,
within the prune's cap; 0 when merged), so a seed that leaves too little
room is refused before it is fetched. ccache's limit (push-lib's
`ccache_size`) leaves the gate's own need free (`disk-preflight.py need`),
not a fixed 10 GB, so the cache never grows into the gate's room. Refused, it lists this repository's other worktrees' `build/`
(all but `compiler` and `compiler.git`) by size, each idle or in use (a
live process's cwd inside it); `CCV_RECLAIM=1` (`--reclaim`) clears the
idle ones and checks again. It never touches one in use, nor its own
worktree's `build/`. In CI it reports and passes.

A scoped run's mode is its scope's (WI-84, IN, 2026-12-17):
`disk-preflight.py mode` runs `gate-scope.py` against the base (verify.sh's
`--changed`, or in gate-push the merge-base of the target branches) and
says `synth` when the scope is ALL or holds cg or ngd, else `scoped`. WI's
scoped gate synthesised miu_rec_80 in cg, used 14.2 GB against a need of
12.9 GB that light scoped runs had set, and ran out with nothing to say so;
the two kinds now keep separate records (synth's default is 16 GB, as
scoped's).

After the detach, `verify.sh` starts `disk-preflight.py watch`, which samples
free space every 2 s (10 s until WI-84, which missed a short peak) until
the run's shell exits. Under the result line
(never on it: the parsers read the line after `== result ==`) the run prints
`disk: used N GB at peak, M GB free at the low point`, and `OUT OF DISK`
when the low point fell under 0.5 GB or a section's log says `No space left
on device` or check-cg's `disk nearly full when it failed`; `LOW` when the
run failed and its low point fell under 2 GB, since a failure with no
message of its own may be the disk's. check-cg's `run()` ends every failed
command's stderr with how it ended (exit, signal, SIGKILL, 124 for its time
limit) and the free disk, and the marker under 1 GB (WI-84: miu_rec_80's
write_verilog failed under `yosys -q` with an empty message). Then it appends the run to `$CCV_LOGDIR/disk-use.jsonl` (mode,
GB used, low point, result), which the next check reads. `gate-summary.py`
prints the disk line second, after the result, with "read the failures
below as the disk's first" when it ran out, and a note when it ran LOW. `disk-preflight.py --selftest`
(in the toolchain section) holds the refusal, the record, the reclaim (idle
only, compiler kept), the report, gate-summary's line and the four entry
points' wiring, each against a mutant that fails it.


A hang after the disk ran out held one gate for three hours (2026-12-16):
check-cg's selftest fixture bench waited on a futex, with nothing to end
it. So every check-cg simulation (a bench scenario, a harness replay, the
selftest fixture bench) runs under a wall-clock limit, `CCV_CG_SIM_LIMIT`
(1800 s by default), through `tools/rss-run.py --limit`: the command runs in
its own session; past the limit its whole group gets SIGTERM, then SIGKILL
5 s later, and it exits 124 with `still running after S s: killed`. A hang
is a failure with a name, not a stuck gate. check-cg's selftest holds it
(a command that ignores SIGTERM is ended within 20 s; one inside its limit
finishes), and fails if rss-run ignores the limit or check-cg passes none.

## Gate records: where the gate's time goes (Daniel, 2026-12-19)

Daniel deferred a third scope base (a peer's gated tip) until re-gating is
shown to cost a real share of the gate's time, and asked for a way to
measure that and every other runtime contribution. `tools/gate-times.py`
does it; it reports and never gates.

- **Recording (every agent, automatic).** After each gate it runs, green or
  red, `gate-push.sh` appends the gate's record (`gate-times.py record`) to
  `ccv-gate-times.jsonl` in the git common dir: commit, kind, result, wall
  seconds, each section's seconds, the scope and its bases, and the files
  under the first base with the sections each pulled in (200 kept, the rest
  counted per section set). The record names its agent: `CCV_PREFIX`, else
  the roster's prefix for the session, else `s-<session tail>`.
  `make-release.sh` records its own gate the same way, green or red (kind
  `full`), so a sweep's or a release's gate is counted with the pushes';
  the sweeper's next gate-push commits it. A split sweep gate (`--only` and
  `--skip` halves joined) is not recorded yet.
- **Committing.** A pushed commit is always the gated one, so a record
  cannot ride its own gate's push. The next push (`gate_times_flush`, before
  regen) appends the pending records to `docs/gate-times/<PREFIX>.jsonl`,
  commits them (`gate-times: gate records`), then gates and pushes that with
  the change. A record already in the file is skipped, so a refused commit
  leaves its records pending and a rerun adds nothing twice. It never fails
  the push. One file per agent, appended only by its agent, so merges never
  conflict there; `docs/gate-times/` maps to no section.
- **Checked.** `gate-times.py check` (iface, every gate) refuses a line that
  is not a v1 record or sits in another agent's file. The selftest holds
  parsing, charges, the cap, flush (once per record, each in its own file)
  and check, with five controls; six mutants each fail it.
- **Reading.** `python3 tools/gate-times.py report --records docs/gate-times`:
  per section (runs, seconds, share, mean), per agent (gates, section and wall
  seconds), per gate, and per changed path the section time it pulled in,
  shared equally among the files that pulled a section in. `regated
  --records docs/gate-times --repo .`: of each scoped gate's section time,
  how much re-gated work another agent had already gated (each file's
  commits since the first base are all another session's, by their
  Claude-Session trailer, and carried by another agent's origin branch).
  Without `--records` both read this container's own `$CCV_LOGDIR` logs.
- **First measure** (IN's 66 logs, 2026-12-19): cg 25%, ngd 17%, ooe_rtl
  15% of section time; 37 of 66 gates ran every section, a third of that
  time from gate-scope.py and verify.sh changes; re-gating peers' work was
  17% of scoped section time, all of it in six peer-merge gates.
