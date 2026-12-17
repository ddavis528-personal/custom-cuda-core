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
- Routes: 1 to 3 ran 12-15 (state /home/user/sw-route.json, 71 rows waiting;
  bookmarks as of route 3).
- Daily task `trig_01Bvs9snaTufH7eTeS1PJdEu`, 01:13 Pacific. Bookmarks in
  `/home/user/sw-register-bookmarks.json`; route state in `/home/user/sw-route.json`.
- **Last: SWEEP-10** (regular, 12-15): release f8b483e25 from fe58036b0.
  Left out: TI x2 and RI (rtl/v95-ratchet.json); they merge origin/release.
- WI-69 settled (WI rev 124): WI's tip 55cca8f65 carries RI's fix
  157e4ecf1 (run-lockstep.sh dead-row grep) and fe58036b0; WI's SCOPED
  PASS 34/34 with rcu_ls. Merge WI normally in the next sweep; if rcu_ls
  goes red anyway, gate-triage and `--skip` as usual.
- Ring check (IN-56): procedure step 7, from the first route whose HEAD
  carries 7ad2bbf4b. Answered at SW rev 36. Bookmarks left at route 3.
- Compaction window 150k (Daniel, 12-15; installed, --check passes).

## Index

- `SW/procedure.md`: first-session setup, the daily sweep steps, the route, the pre-check. Read before every sweep.
- `SW/rules.md`: the rules in full, Daniel's standing rulings (reliability, one sweep a day), lessons (OOM resume, redo after a red, notice.py length, no commits mid-gate). Read when a sweep goes wrong.
- `SW/sessions.md`: session ids and branch owners. Read to notify or to name a dropped branch's owner.
- `SW/history.md`: every SWEEP-n so far. Grep when something old is asked.
