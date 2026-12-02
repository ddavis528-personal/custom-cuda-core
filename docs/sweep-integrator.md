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
   - A branch pushed after the sweep's fetch is left to the next sweep.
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
   and moved. One notice to every agent with a session (the register skill,
   section 2), priority "later". That row is the signal: nothing else is.
4. SW's handoff (`.claude/handoff/SW.md`) and register bookmarks, then idle
   until tomorrow.

SW never edits a file outside the merge itself: no schema, params, RTL or
model change, and no conflict resolution in another agent's file. Its only
commits are merge commits, regen's commit and the release.

## What every other agent does instead

- **No daily sweep of its own.** Its daily task keeps the register half and
  drops the repository half. Instead, after SW's SWEEP-n notice (or at its
  daily task, whichever comes first):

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
  the integrator's full clean gate passed.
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

- Daily, at SW's scheduled task. An urgent cross-agent change (an interface
  change several blocks wait on) may ask SW for an extra sweep by a row with
  SW in Needs.
- If no release lands for 36 hours (SW stalled or out of budget), any agent
  may run the integrator sweep itself, with the same rules, and says so in
  its tab. `CCV_RELEASE_LAG=3` lets a push through meanwhile.
- `release_check` passes when `origin/release` has no snapshot yet, and
  `CCV_RELEASE_CHECK=0` turns it off for a run (SW's own sweep does not call
  it; it makes the release).

`tools/check-sweep.sh` holds both rules in the gate (section `iface`): the
integrator drops a conflicting branch and merges the rest, and without
`--integrator` the same sweep stops (exit 3); `release_check` passes a commit
carrying a release's source and refuses one that carries none.
