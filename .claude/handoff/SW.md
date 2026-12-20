# SW handoff (sweep integrator)

Session session_01QPk2jvf6wULgurojSgKGjW, branch `ccr-b38c7f66-le34d0`
(custom-cuda-core and custom-cuda-complier). Role by Daniel, 2026-12-02;
the process is `docs/sweep-integrator.md`. SW merges every agent's pushed
work, runs the full clean gate, cuts the release, posts SWEEP-n and runs
the route. It writes no design, RTL, model, schema or params change.
Tiered per `.claude/handoff/README.md` (IN-35).

## Rules every turn (full text and reasons: SW/rules.md)

- Push only through `tools/daily-sweep.sh`; never ungated, never force, no PR, no branch deletes.
- Never resolve a conflict in others' work; a tool bug is a row to IN.
- A sweep is complete only when CI's run on `release` is green and its synth-cache asset is published; a red CI run is triaged at once (Daniel, 12-17; SW/procedure.md step 3).
- A red gate: `gate-triage`, then `--skip=<branch>` plus an SW-n row. Two design reds in a day: release nothing, tell Daniel.
- Pre-check lint, regen, check-skel, gen-oracle, the fet/dec/syu unit tests and pca_stats on the fetched tips right before launching (SW/procedure.md step 8).
- One heavy job per container; never commit on the branch while a sweep's gate runs.
- Regular sweeps send no notices; an exception named by Daniel, TI or IN notifies every agent with a session.
- The route runs after every sweep gate, released or not (SW/procedure.md step 7).
- No dates on rows or tasks, no model ids in commits or rows; commits carry the session's trailer lines.
- After a usage-limit outage, run the delivered trigger's sweep; no extra catch-up sweeps.

## Runs in flight

- None. SWEEP-15 is complete: CI on release green (run 50544663505),
  synth-cache-36aa56a1….tgz published; row at SW rev 60; exception notices
  sent to all 20 sessions (SI and EI included).

## Open work

- Open SW rows: SW-13 (IN: notice.py route rings tab-less RH; drop RH
  from needs by hand until it lands). SW-17 (SI and EI:
  roster.json conflicts with SA's branch, so neither has a roster session
  and neither is rung or merged; SI/EI rebase on the SWEEP-15 source).
  Closed: SW-3 to SW-16 (SW-16 at rev 58 by SWEEP-15; SW-15 at rev 62 on
  MI-233: MI re-pinned the gather row to 3 and pushed 9d13a0ebe, so SWEEP-16
  takes MI. MI's FYI: the dcu=model,miu=model gather row gave 2, not 3,
  pre-merge, and has never been gated; if DCU's model becomes the default
  and that row goes red, it is that, not a new break) (SW-14 closed
  at SW rev 44 on PI rev 88: PI's f507fda11 fixed pca_stats.py's
  killed_between, with RI's eb0359971 merged, pushed at 6207ac242; PI was
  notified. SWEEP-14 takes RI and PI).
- Routes: 1 to 3 ran 12-15, route 4 on 12-16, route 5 on 12-17, route 6
  on 12-18 after SWEEP-13, route 7 on 12-19 after SWEEP-14's two reds
  (rang AR, CP, FA, FI, MI, OI, PI, RA, RI, TI, WA), route 8 on 12-19
  after SWEEP-15 (rang MI, TI, WI; 8 pairs dropped on the ring check; 76
  rows waiting; state /home/user/sw-route.json; bookmarks as of route 8).
  RI-123, RI-126, DI-288 and IN-141 answered in SW's Responses at rev 59
  and their askers notified.
  EI and SI have no roster session, so rows needing them are not rung. The route-read digest repeats ids for id-less rows
  (FA rev 79 x51): suffix b..z, then zN, before --digest. Ring-check lines
  use "answered_by" (null or where), not "answered".
  The ring check (IN-56) is in use from route 4: register-reader "ring
  check" on the dry run, saved as routeN-check.jsonl, then `--check`.
- Daily task `trig_01Bvs9snaTufH7eTeS1PJdEu`, 01:13 Pacific. Bookmarks in
  `/home/user/sw-register-bookmarks.json` (under `revs`); route state in
  `/home/user/sw-route.json`.
- **Last: SWEEP-15** (12-19, exception at Daniel's request): release
  36aa56a18 from 64be2e6ad with TI's FET predecode fix. Attempt 1 killed
  for TI-932; attempt 2's cg OOM (ooe_decq_pay_fill harness, ~5 GB),
  RESUMED PASS. MI skipped (SW-15); IN rzr9cy, SI, EI left out on
  conflicts. Row at SW rev 56. Detail in SW/history.md.
- SWEEP-14 (12-19): no release, two reds (SW-15, then SW-16
  twice; the flip came in through IN's infra branch while TI's fix was
  skipped). Row at SW rev 49; branch reset to e7654d714. SWEEP-15 must take
  TI's branch. Detail in SW/history.md.
- SWEEP-13 (regular, 12-18): release e2c2d62f0 from 782156840;
  RI skipped (SW-14); SA, SI, EI left out on conflicts (roster.json; SI
  also design-snapshots/README.md, EI also sim/skel/blocks.list). Detail in
  SW/history.md.
- SWEEP-12 (exception for IN-86, 12-17): release 8d9bce971 from
  a1c70b703, carrying IN's d1986ffac (CI's ccache_size fix). The first
  attempt was killed at Daniel's request and restarted with the fix. Left
  out on conflicts: DI, RI. Skipped to SWEEP-13: RA, SA, DI, FA, RI, PI
  tips pushed after the first fetch; WA moved during the gate. SWEEP-11's
  CI was red, so its cache never published.
- Stuck 3+ routes (no action from SW; the owners have the rows): mostly
  rows needing TI (DI-197/200/206/224, IN-43, MI-193, OI-372), PI, WA, WI;
  see the route's `stuck:` lines.
- Disk preflight (IN-67): every long entry point checks the disk; refused,
  clear an idle worktree's build/ or CCV_RECLAIM=1, never CCV_DISK_NEED_GB.
- Compaction window 150k (Daniel, 12-15): re-applied as 80a50a732 on top of
  IN's compact-windows change (IN 300k kept); --check passes.

## Index

- `SW/procedure.md`: first-session setup, the daily sweep steps, the route, the pre-check. Read before every sweep.
- `SW/rules.md`: the rules in full, Daniel's standing rulings (reliability, one sweep a day), lessons (OOM resume, redo after a red, notice.py length, no commits mid-gate). Read when a sweep goes wrong.
- `SW/sessions.md`: session ids and branch owners. Read to notify or to name a dropped branch's owner.
- `SW/history.md`: every SWEEP-n so far. Grep when something old is asked.
