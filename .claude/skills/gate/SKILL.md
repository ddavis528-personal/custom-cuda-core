---
name: gate
description: How a CCV agent gates and pushes its working branch - tools/gate-push.sh (the scoped gate, seeded from CI's synthesis cache, with the release check), then tools/gate-wait.sh. Use before every push, after merging a SWEEP-n source or a peer's branch, and whenever you are about to run tools/regen.sh or tools/verify.sh yourself to push.
---

# Gating and pushing a working branch

One command pushes: `tools/gate-push.sh`. A bare `tools/verify.sh` is not the
way to push (Daniel, 2026-12-11; CLAUDE.md, The gate). This page is the
recipe; `ref/mechanics.md` beside it and `docs/sweep-integrator.md` hold the
reasons.

## 1. Before the gate: stand on a recent release

Before a push, and when a notice wakes you (the register skill, section 3,
step 2: `notice.py fresh`), find the newest SWEEP-n (the SW tab's Sweeps
table, or the newest release's "source tree at"). If your branch lacks its
source:

```
git fetch origin release
git merge <the source commit SWEEP-n names>   # not the release branch
```

gate-push refuses a push that carries none of the last `CCV_RELEASE_LAG` (2)
releases' source trees. That is what makes the scoped gate sound: what it
skips, you pulled from a commit the integrator's full clean gate passed.
Merge a peer's branch as well when its pushed work bears on yours, but never
sweep every branch yourself: only SW does (Daniel, 2026-12-02).

## 2. Push

```
CCV_PUSH_BRANCHES=<your working branch> tools/gate-push.sh
```

In one command it:

- runs `tools/regen.sh` and commits what changed;
- seeds `build/synth-cache` from the newest clean gate CI published on the
  GitHub release `synth-cache` (`tools/cache-fetch.py`), then caps it at
  `CCV_SYNTH_CACHE_MAX_GB` (6). So a unit your change does not touch is a
  cache hit, not a fresh synthesis, even in a new container;
- runs the scoped gate (`verify.sh --changed` against the newest commit your
  target branch already holds and the newest release source you carry): the
  sections `tools/gate-scope.py` maps both changes to, with those they wait
  on. A section whose inputs match either base's passed that base's gate, so
  merging a SWEEP source alone runs only the always-run sections (Daniel,
  2026-12-12);
- checks ancestry and the release (section 1), pushes, and clears `build/`
  but the synthesis cache.

Before it detaches, it checks that the disk holds the run
(`tools/disk-preflight.py`; Daniel, 2026-12-16). Refused, it exits 1 at
once with `disk: REFUSED`, the shortfall, and the other worktrees' `build/`
with their sizes, idle or in use. Clear what you can (an idle worktree's
`build/` is rebuilt by its next gate), or rerun with `CCV_RECLAIM=1`, which
clears the idle ones' `build/` but their compiler snapshot and never one in
use. Never set `CCV_DISK_NEED_GB` to get past a refusal: the run would only
fail later, as an unrelated section.

It detaches and returns at once with exit 5, a pid and a job log in
`$CCV_LOGDIR`. The result reads `SCOPED PASS`. A change under `schema/`,
`params/`, the gate's own tools or a path the map does not name runs every
section, still from the fetched cache.

## 3. Wait

Run `tools/gate-wait.sh` (the newest job log by default) as the session's
background task, timeout 7200000:

| exit | meaning | do |
|---|---|---|
| 0 | passed and pushed | report |
| 1 | red or refused, nothing pushed | `tools/gate-summary.py <log>`, or the `gate-triage` subagent; a `disk: OUT OF DISK` line under the result means the failures are the disk's (`disk: LOW`: they may be): free space, gate again |
| 3 | still running at 2 hours | run gate-wait again, at once |
| 4 | killed by a restart | rerun the same command with `CCV_RESUME=1` |

Never read a gate log whole, and never wait on the gate in the foreground.

Each gate leaves its record, and the next push commits it to
`docs/gate-times/<PREFIX>.jsonl` as its own `gate-times: gate records`
commit (Daniel, 2026-12-19; `ref/mechanics.md`, "Gate records"). Leave that
commit in; where the gate's time goes is
`python3 tools/gate-times.py report --records docs/gate-times`.

## What not to do

- **`tools/regen.sh` then `tools/verify.sh` to push.** A bare verify.sh is the
  full clean gate: it clears the synthesis cache and re-synthesises every
  unit, hours where the scoped gate takes minutes. Only SW's sweep, a
  release and CI take it.
- **`tools/verify.sh --changed <base>` by hand.** It skips the cache fetch,
  the release check and the push. gate-push does all three.
- **`--full` for an ordinary push.** gate-push already widens the scope
  where the change needs it.
- **Merging every remote branch at your daily task.** That was the old
  per-agent sweep. If your scheduled task's prompt still says so, update it
  (section 5 of the register skill has the current prompt).

## Between pushes

The quick loops in CLAUDE.md (`tools/check-skel.sh`, `tools/check-kernel.sh`,
your block's unit scripts), or one section with the cache kept:
`python3 tools/cache-fetch.py` once, then `tools/verify.sh --cached --only
<section>` (`CACHED PASS` and `PARTIAL PASS` never push). For a gate split
across containers, see CLAUDE.md (`--import`, `tools/gate-export.sh`).
