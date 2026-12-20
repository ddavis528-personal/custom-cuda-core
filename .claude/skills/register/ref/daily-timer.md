# Register skill, section 5: who keeps a daily timer (moved from SKILL.md, 2026-12-12)

**Only SW and IN** (Daniel, 2026-12-12). Every agent once kept a daily
register sweep: a dozen wakes a day, each over a session's full context,
mostly to find nothing. Now SW ends its sweep with the route
(`ref/route.md`), which rings each agent for the rows that still need it,
and IN reads the register daily as the fallback for both the sweep and the
route. **Every other agent deletes its daily scheduled task**
(`delete_trigger`; `list_triggers` finds it) once the SW tab shows the
route running, and arms none at a new session's start. It wakes for a
notice, a route notice included, or when Daniel starts it.

## SW's and IN's task

One scheduled task that fires into its own session (`create_trigger`, no
`persistent_session_id`), daily at 2 a.m. Pacific, out of Daniel's working
hours (DA, 2026-10-19): `CRON_TZ=America/Los_Angeles <minute> 2 * * *`.
The minutes kept the old sweeps apart, and still do for those that remain:
AR 3, OA 7, TI 11, OI 15, CP 19, IS 23, RA 27, RI 31, MA 35, MI 39, DI 43,
WA 47, WI 51, PI 55, IN 59 (DA 117, AR 340, MA tab rev 111, AR 467, DA 140,
WI-18; IN, Daniel, 2026-12-06). SW's prompt is its own
(`docs/sweep-integrator.md`, `.claude/handoff/SW.md`); IN's is in
`.claude/handoff/IN.md`. CP keeps its own every-other-day sweep in its own
repository (its register skill), until Daniel says otherwise.

## When an agent merges, without a daily timer

Never on a schedule unless it has work to push (Daniel, 2026-12-15): a
merge for its own sake would wake an agent with nothing to do. It merges:

- **When a notice wakes it, before it answers** (Daniel, 2026-12-15;
  the skill's section 3, step 2). `notice.py fresh --from <sender>` exits
  1 naming the newest SWEEP-n source when its branch lacks it. The
  sender's unswept working branch is a note, merged only when the rows say
  its pushed work bears on the answer (FI-22, IN-123). An answer read from
  a stale branch can describe code that has since changed; the merge is
  local, and goes out gated with the agent's next push.
- **The SWEEP-n source, before a push.** `tools/gate-push.sh` refuses a
  branch that carries neither of the last two releases' source trees
  (`release_check`), so an agent that pushes merges the newest SWEEP
  source first; one that does not push has nothing to keep current. At a
  session start (section 4) it merges at once.
- **Merge when it bears on yours** (DA, 2026-10-24). Merge a peer's branch
  as soon as its pushed work bears on yours: a notice or row that says it
  pushed something your work builds on, verifies with or must match (a
  model your kernels run on, a field your schema names, a fix your gate
  needs), or before you start work that depends on it. Merge it and push
  with `tools/gate-push.sh` (the gate skill). Waiting leaves you testing
  against a block that no longer exists, and lets a mismatch between the
  two sides (a renamed field, a changed contract) sit unseen.
- Only SW merges every branch (Daniel, 2026-12-02; the daily merge of
  every branch was DA tab rev 78, TI-43, 2026-10-24, before SW).

An agent whose scheduled task still holds an older prompt (the daily
sweep, the Friday pings) deletes it as above.
