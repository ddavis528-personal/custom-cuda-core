# Register skill: the route (SW, the last step of its sweep)

Daniel, 2026-12-12: a daily register read in every agent woke a dozen
sessions a day, each at its full context, mostly to find nothing. Now one
agent, SW, reads the register once, after its sweep gate, and rings only
the agents a row still needs. Every other agent has no daily timer: it
wakes for a notice (a peer's or the route's), or when Daniel starts it.

## What the route rings

Each writer still rings for its own rows (section 2). The route adds:

- **At once:** a row naming an agent in Needs whose writer cannot ring:
  Daniel's DA rows, CP's (no `send_message`), and any prefix with no
  session.
- **One route later:** any other row still unanswered at the route after
  the one that first saw it. Its writer's notice was lost, or the
  receiver's turn dropped it.
- **Never:** the writer itself, DA, SW and IN (both read the register
  daily on their own timers), a prefix with no session, a prefix with a
  session but no roster tab (RH, which reports to OI and TI by message: it
  cannot answer a row, so a ring would leave the row pending for ever;
  SW-13), or the same row twice for the same agent. A row still unanswered three routes on is
  reported to Daniel in SW's report (`stuck:`), not rung again.

A row is answered for an agent when that agent's tab has a row that cites
it, in any form, in its Re column or its text, or when the ring check finds
the agent acted on it or was asked nothing; it leaves the route when it closes. `Needs: ALL` means
every agent with a session.

## How SW runs it

1. After the SWEEP-n row, hand `register-reader` SW's route bookmarks with
   "route read" (`.claude/agents/register-reader.md`). It returns one JSON
   object a line, for every row since the bookmarks that names a prefix in
   Needs, answers a row (`re`) or closes one:
   `{"id": "TI-800", "by": "TI", "needs": ["OI", "IN"]}`,
   `{"id": "OI-90", "by": "OI", "re": "OA-17"}`,
   `{"id": "WA-5", "by": "WA", "needs": ["OI"], "open": false}`;
   a row with no ID comes as `"<TAB> rev N"`. Save those lines to a file.
   An answer in the same read clears its row before the row can ring, and
   a line without `by` takes its writer from its ID (SW-12, IN-45), so
   the replay of the last route's answers is no longer needed. A row
   whose Needs carries an FYI mark rings no one, and an answer that cites
   a thread's root (`re`) clears that thread's later rows for its writer
   (WA-37).
   `"re"` lists every row a line cites, in its Re column or its text, as
   written: the route reads every form of a citation ("AR 516", "WA rev
   169", "OA 664 (3)", "TI-795/796", "OA 664-666") as the one row it
   names, and an answer to a row that its own writer amended or replaced
   (TI-795 for TI-794) answers the earlier row too (IN-56).
2. `python3 .claude/skills/register/notice.py route --digest <file>`: a
   dry run, printing one notice per agent to ring (`from=SW tab=*`: each
   row's tab is its prefix's) and the stuck rows.
3. **The ring check** (Daniel, 2026-12-15; IN-56): hand the dry run's
   output to `register-reader` with "ring check". For each (agent, row)
   pair it reads the row and the agent's tab, and returns a line saying
   whether the agent already answered or acted on it, in any form, or
   whether the row asks nothing of it. Save the lines to a second file and
   run the dry run again with `--check <that file>`: a pair is dropped
   only on clear evidence, with its reason printed (`checked:`); a pair the
   check cannot settle still rings. One cheap read per route costs less
   than waking agents at their full context for nothing (route 3 rang 7
   agents for 49 rows, every one already answered).
4. Send each notice with `send_message` to the session it names,
   `priority: "later"`. Then run the same command, `--check` included,
   with `--write`, which keeps the state (`/home/user/sw-route.json`: the
   route count, the rows waiting, who was rung for which, and which rows
   replace which).
5. Report: who was rung for which rows, the pairs the check dropped, and
   the stuck rows.

The route is SW's whether or not the sweep released: a red gate or a
dropped branch does not skip it. **The fallback is IN** (as for the sweep,
`docs/sweep-integrator.md`): when no route has run for two days while IN
was active, IN runs it from its daily task with its own state file
(`--state /home/user/in-route.json`) and says so in its tab.

## What a woken agent does

A route notice is a notice (section 3): first `notice.py fresh --from SW`
and the merges it names (section 3, step 2), then `register-reader` reads the named
rows, each in its prefix's tab, and the agent answers in its own tab and
rings for what it wrote (section 2). Before it pushes, it merges the
newest SWEEP-n source if its branch lacks it (`release_check` refuses a
push that carries neither of the last two). It also runs the session-home
check (`tools/setup-session-home.py --check`) after a merge that touches
`.claude/`.
