# The sweep integrator (SW)

Daniel, 2026-12-02: one session merges, gates and releases for the project.
Before this, each of a dozen agents ran its own daily sweep: the same
branches merged a dozen times, a dozen full clean gates (5 to 6 hours of a
container each), and a dozen different merge commits whose differences fed
the next day's conflicts. Now the integrator, prefix **SW**, does it once,
and every other agent pulls its result.

## What SW does, once a day

1. `CCV_PUSH_BRANCHES=<SW's branch> tools/daily-sweep.sh --integrator`, as
   the background job every long tool is (`tools/gate-wait.sh`).
   - It merges every remote branch but `release` and `gate-scratch/*`,
     fewest merge bases first, as before.
   - A conflict in generated files only is taken ours and regenerated.
   - **Any other conflict is not resolved by SW.** The merge is undone, the
     branch left out, and the summary names it with its files.
   - A branch pushed after the sweep's fetch is left to the next sweep:
     make-release's own check of unmerged branches reads the tips the sweep
     fetched (`--fetched=`, SW-6), so a push during the gate no longer stops
     the release.
   - Then regen, `tools/make-release.sh --push` (the full clean gate on
     exactly the merged commit), push SW's branch, clear build.
   - It writes `$CCV_LOGDIR/sweep-summary-<stamp>.txt`: merged branches and
     their commit counts, dropped branches with their files, moved branches,
     and the release made (or why none).
2. A red gate: `gate-triage` on the release log names the breaking
   change. SW reruns with `--skip=<that branch>` (the synthesis cache keeps
   the rerun short) and raises a row to the branch's owner. A red gate
   never holds the day's release for everyone else.
3. The go-ahead: one row in the SW tab, **SWEEP-n**, quoting the summary:
   the release commit, its source commit, merged, dropped (owner and files)
   and moved. That row is the signal: nothing else is. **A regular sweep
   sends no notices** (Daniel, SW-8): every agent merges it before its
   next push, or when a notice next wakes it (`notice.py fresh`, the
   register skill section 3; Daniel, 2026-12-15), so taking the previous
   day's sweep is normal, and no agent is woken to pull.
   The exception is a sweep carrying infrastructure the system needs at
   once (SWEEP-3, TI-756): when Daniel, TI or IN names one, SW notifies every
   agent with a session (the register skill, section 2), priority "later".
4. **The route** (Daniel, 2026-12-12), whether or not the sweep released:
   SW reads the register once and rings each agent a row still needs that
   no one rang (the register skill, `ref/route.md`; `notice.py route`).
   Every other agent has no daily timer, so this is how a row its writer
   could not ring (Daniel's, CP's) or a lost notice reaches it.
5. SW's handoff (`.claude/handoff/SW.md`) and register bookmarks, then idle
   until tomorrow.

SW never edits a file outside the merge itself: no schema, params, RTL or
model change, and no conflict resolution in another agent's file. Its only
commits are merge commits, regen's commit and the release.

## What every other agent does instead

- **No daily sweep of its own, and no daily task** (Daniel, 2026-12-12:
  SW's route rings it for what it needs; the register skill, section 5).
  Before it pushes, it looks at the SW tab's Sweeps table for the newest
  SWEEP-n, and if its branch lacks that source (or on an exception sweep's
  notice, at once):

  ```
  git fetch origin release
  git merge <the release's source commit, named in SWEEP-n>
  ```

  The release commit's message names the same source tree
  ("the source tree at <sha>"). Merge that source commit, not the
  `release` branch: the branch holds the snapshot, not the source.
- Push as before: `tools/gate-push.sh`, the scoped gate. It now refuses a
  push that carries none of the last `CCV_RELEASE_LAG` releases' source
  trees (default 2; `release_check` in `tools/push-lib.sh`). That is what
  makes the scoped gate sound: what it does not run, it pulled from a commit
  the integrator's full clean gate passed. And it scopes the gate against
  that release source as well as the branch's last push (Daniel,
  2026-12-12): a section runs only if both changes reach it, so the merge
  of a SWEEP source is not gated again.
- **A branch SWEEP-n dropped:** its owner merges the release's source into
  the branch, settles the conflict there (the owner knows the code), gates
  and pushes; the next sweep merges it cleanly. A conflict in another
  agent's file is that agent's to settle: ask in the register, never edit it.

## Pooled compute: a split release gate (optional, OI-101's machinery)

check-cg and check-ngd are most of the full gate (about 3 h each on 4 cores).
When a helper session is available, SW can farm them out:

1. SW: merge and regen with `tools/daily-sweep.sh --integrator --no-push`
   stopped before the release (or merge by hand), commit, and send the commit
   on `gate-scratch/SW` (`tools/gate-scratch.sh`).
2. Helper, in its own container, on exactly that commit:
   `tools/verify.sh --only cg,ngd`, then `tools/gate-export.sh --cache`,
   sent on `gate-scratch/SW-export`.
3. SW: `tools/verify.sh --skip cg,ngd` and join the two with
   `tools/gate-combine.py` (same commit and tree, every section passed
   exactly once). Release only on SPLIT PASS.

A helper gates and exports; it never merges, pushes or releases. Until this
path has a `make-release.sh --import` of its own, the single-container sweep
is the default.

## Cadence and fallbacks

- Daily, at SW's scheduled task (Daniel, SW-8): one sweep a day, pushed
  within 24 hours of the last, reliability before speed (it may run its
  heavy sections serially, SW-7). Agents take it before their next push. An urgent cross-agent change (an interface
  change several blocks wait on) may ask SW for an extra sweep by a row with
  SW in Needs.
- **The fallback is one agent, IN, never everyone** (Daniel, 2026-12-02; moved from TI to IN, the infrastructure agent, by Daniel, 2026-12-06). A
  release can stop because SW stalled, or because every session hit its usage
  limit at once; after a shared outage, a dozen agents starting full sweeps
  the moment usage resets is exactly the cost this process removes. So:
  - Only IN may run the integrator sweep in SW's place. No other agent ever
    does, however long the gap.
  - IN does so only when SW has missed two of its own scheduled sweeps while
    IN itself was active in between (IN turns ran, so the gap was not a shared
    outage). If IN was out too, it waits: SW's next scheduled sweep after the
    reset comes first, and IN checks again after that.
  - Before it starts, IN writes a row in its tab claiming the sweep (no other
    sweep may be running: no SWEEP-n row newer than the claim, no SW row
    saying one is in flight), and notifies SW. SW, seeing a claim, does not
    start its own until IN's SWEEP result lands.
  - Meanwhile nobody is blocked: a usage outage cuts no new release, so the
    last two release sources stay the same and `release_check` keeps passing
    every agent's push. `CCV_RELEASE_LAG=3` is for a push that needs it
    while IN's fallback sweep runs.
- `release_check` passes when `origin/release` has no snapshot yet, and
  `CCV_RELEASE_CHECK=0` turns it off for a run (SW's own sweep does not call
  it; it makes the release).

`tools/check-sweep.sh` holds both rules in the gate (section `iface`): the
integrator drops a conflicting branch and merges the rest, and without
`--integrator` the same sweep stops (exit 3); `release_check` passes a commit
carrying a release's source and refuses one that carries none.
