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
- A red gate: `gate-triage`, then `--skip=<branch>` plus an SW-n row. Two design reds in a day: release nothing, tell Daniel.
- Pre-check lint and pca_stats on the fetched tips right before launching (SW/procedure.md step 8).
- One heavy job per container; never commit on the branch while a sweep's gate runs.
- Regular sweeps send no notices; an exception named by Daniel, TI or IN notifies every agent with a session.
- The route runs after every sweep gate, released or not (SW/procedure.md step 7).
- No dates on rows or tasks, no model ids in commits or rows; commits carry the session's trailer lines.
- After a usage-limit outage, run the delivered trigger's sweep; no extra catch-up sweeps.

## Runs in flight

(none recorded; update when a sweep is launched)

## Open work

- Open SW rows: SW-13 (IN: notice.py route rings tab-less RH; drop RH
  from needs by hand until it lands). Closed: SW-3 to SW-12.
- Routes: 1 to 3 ran 12-15, route 4 on 12-16 after SWEEP-11 (state
  /home/user/sw-route.json, 52 rows waiting; bookmarks as of route 4).
  The ring check (IN-56) is in use from route 4: register-reader "ring
  check" on the dry run, saved as routeN-check.jsonl, then `--check`.
- Daily task `trig_01Bvs9snaTufH7eTeS1PJdEu`, 01:13 Pacific. Bookmarks in
  `/home/user/sw-register-bookmarks.json` (under `revs`); route state in
  `/home/user/sw-route.json`.
- **Last: SWEEP-11** (regular, 12-16): release 1cad6fe9c from aa073be25.
  Left out on conflicts: MI (rtl/v95-ratchet.json), DI (rtl/cg-waivers.json),
  RI (rcu RTL/model, v95-ratchet); each merges origin/release. Pushed
  during the gate, for SWEEP-12: TI, IN, OI, PI, MA, DI.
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
