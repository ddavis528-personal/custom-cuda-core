# Register skill, section 6: reachability (moved from SKILL.md, 2026-12-12)

A notice sent to a session that no longer holds the role is lost without a
word: after a migration, agents went on ringing replaced sessions for days
(Daniel, 2026-10-24). Until 2026-12-12 every agent pinged every other on
Fridays and checked the pongs on Saturdays: 2 x N x (N - 1) wakes a week,
each at a session's full context. Now one agent, IN, checks it all in one
turn of its Friday task (Daniel, 2026-12-12), and no agent pings.

## The check (IN, Fridays)

Save `list_sessions` (claude-code-remote, `mine: true`, `limit: 100`) as
JSON, fetch both repositories, then:

```
python3 .claude/skills/register/notice.py reach --sessions <file> \
    --git /home/user/custom-cuda-core --git /home/user/custom-cuda-complier
```

From the account's own session list (a role session is titled
`<PREFIX>: ...`, a replaced one `(deprecated) ...`), it exits 1 and names
each way a notice would be lost:

- the roster's session for a prefix is gone, archived, replaced or not
  titled as that prefix;
- a live session titled `<PREFIX>:` is not the roster's (a new session
  that has not taken its line, section 1), or names a prefix the roster
  lacks;
- the branch an agent works from (its newest, by the newest Claude-Session
  trailer on the branch's first parents), or `release`, carries a roster
  line that names another session than the live one (what a pong's
  `sender=stale` said): that agent rings the wrong session until it merges
  the newest SWEEP source. It reads pushed branches, so an agent that
  merged but has not pushed shows here until it pushes.

A session quiet for over a week is a note, not a problem. IN reports each
problem to Daniel; one an agent must fix (its roster line, a merge) goes in
a row naming it, and a lost-notice risk to Daniel at once.

What it does not prove is that the session answers: a live, idle session
receives a notice when it next runs. A session whose turns fail shows in
`list_sessions` as `failed`, which IN reports too.

## A ping that still arrives

An agent whose scheduled task still holds the old Friday step may ping.
Answer it, once, as before, and tell it in your report nothing else:

```
python3 .claude/skills/register/notice.py pong --me OI --session <yours> --from-session <the ping's>
```

Send that text to the ping's from-session, `priority: "later"`. The pong
says `addressed=no` when the ping was meant for another prefix, `me=stale`
when your roster names another session for your prefix (you have been
replaced: say so in your report and stop acting for that prefix), and
`sender=stale` when your roster names another session for the sender's
prefix. A pong is never answered, and a ping is never answered with
anything but a pong. `notice.py check --from-session <the pong's>` still
reads a pong, for an agent that wants one checked.
