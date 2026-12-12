# Register skill, section 6: the weekly ping (moved from SKILL.md, 2026-12-12)


A notice sent to a session that no longer holds the role is lost without a
word: after a migration, agents went on ringing replaced sessions for days.
So the Friday sweep, after its merge, pings every other agent through the
roster, and each answer says whether the right agent answered (Daniel,
2026-10-24; weekly on Fridays since DA, 2026-10-30, TI-49 (1), so a session
whose budget ran out is checked soon after the weekly budget returns; the
Saturday sweep checks Friday's pongs). A ping that arrives on another day is
still answered, once.

**Send.** For each other prefix with a session (`notice.py roster`; DA has
none), compose and send with `priority: "later"`:

```
python3 .claude/skills/register/notice.py ping --from TI --to OI
```

Keep in your bookmarks the date and the session each ping went to.

**Answer a ping, once.** Get your own session id (`get_session`, no argument)
and pass the ping's text on stdin, with the from-session of the message it
came in:

```
python3 .claude/skills/register/notice.py pong --me OI --session <yours> --from-session <the ping's>
```

Send that text to the ping's from-session, `priority: "later"`. The pong says
`addressed=no` when the ping was meant for another prefix, `me=stale` when
your roster names another session for your prefix (you have been replaced:
say so in your report and stop acting for that prefix), and `sender=stale`
when your roster names another session for the sender's prefix. A pong is
never answered, and a ping is never answered with anything but a pong.

**Check a pong.** Pass its text on stdin with its from-session:

```
python3 .claude/skills/register/notice.py check --from-session <the pong's>
```

Exit 0 means the roster's session for that prefix answered, as that prefix,
and both rosters agree. At the next sweep, before sending new pings, every
prefix whose last ping has no pong, or whose pong failed `check`, goes in
your report to Daniel, with what `check` said. If your own roster is the
stale one, merge again; if theirs is, the agent whose line it is fixes it at
its session start (section 1).

