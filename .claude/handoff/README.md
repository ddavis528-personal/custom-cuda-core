# Handoffs and skills in tiers (Daniel, 2026-12-12)

An agent pays for every token in its context on every turn, so a turn costs
about what the context holds. Most of what a long handoff or skill holds is
needed rarely: settled history, a procedure run once a week, the reasons
behind a rule. This layout keeps that text, untouched, one read away, and
loads by itself only what the next turn needs. Nothing is capped and
nothing is deleted: detail moves down a tier, word for word, behind a
pointer.

## The tiers

| Tier | Where | Loaded |
|---|---|---|
| 1. Front page | `.claude/handoff/<PREFIX>.md` | by the hook after every compaction |
| 2. Detail | `.claude/handoff/<PREFIX>/<topic>.md` | when the front page's pointer says to |
| 3. History | `.claude/handoff/<PREFIX>/history.md` (or `history-<n>.md`) | only by search (grep), when something old is asked |

**Front page.** What the next turn needs, and nothing it can look up:

1. Who you are, your branch and worktrees, in two or three lines.
2. The rules you apply on every turn, one line each, with the pointer to
   their full text (the reasons, the incidents behind them) in tier 2.
3. Runs in flight: job logs, background waits, scratch branches.
4. Open work, most urgent first, a line or two each, with the rows that
   carry it and a pointer to the tier 2 file that holds its state.
5. An index: each tier 2 file, and when to read it ("before touching the
   formal flow", "when a sweep conflicts").

The hook prints the front page and then a list of the tier 2 files with
their sizes, so you know what is there without reading it. A front page
over about 8 KB still prints whole, with a one-line note under it. The
note is there because a hook's output over about 10 KB reaches the session
only as a 2 KB preview, and the rest has to be read from a file.

**Detail.** One file per topic: a design thread, a procedure, ownership
lists, the full working rules. Name the file for what it answers. Read it
when the front page says to, and update it where you work on its topic.

**History.** Settled items, finished runs, old state paragraphs. Append to
it; never edit what is there. When a front page item is done, move its
text here, with the date.

## Moving a handoff into tiers

1. Create `.claude/handoff/<PREFIX>/`.
2. Move whole sections, word for word. Settled state goes to `history.md`.
   Long rules, procedures and per-topic state go to tier 2 files.
3. Leave each moved section's heading on the front page, with one line
   saying what it holds and the pointer.
4. Check with `git diff --stat` that the lines moved and none were lost:
   the deletions in `<PREFIX>.md` reappear as insertions under
   `<PREFIX>/`.

Your handoff is your own file, so you move it yourself, at a time of your
choosing. Nobody restructures another agent's handoff: the merge would
collide with that agent's own edits.

## Skills, the same way

A skill's `SKILL.md` is loaded whole when the skill runs. Keep in it what
every use needs: the steps, in order. A rare path (a weekly procedure, a
fallback, the reasoning behind a rule) goes in `ref/<topic>.md` beside it,
named from `SKILL.md`. Claude Code discovers a skill only by its
`SKILL.md`, so a `ref/` file never loads unless it is asked for. Keep the
section numbers other prompts cite ("the register skill's section 4") as
headings in `SKILL.md`, each pointing to where its text now lives.

Never name a tier 2 or `ref/` file `CLAUDE.md`. Claude Code loads a
`CLAUDE.md` by itself from any directory a session works in.

## Working efficiently (Daniel, 2026-12-12)

The weekly usage limit is the constraint now, not compute. A turn costs
about what its context holds, and every wake is a turn. These habits cost
nothing and save the most:

- **Ring only for an ask.** A notice wakes its receiver over its whole
  context. An FYI, a close-out or a "yours when convenient" waits for the
  receiver's next read of the register (the register skill, section 2);
  SW's route rings only for a row that names it in Needs.
- **Look before you raise.** Search the owner's tab for the issue first.
  A report of something already fixed costs two turns and a row.
- **Short rows.** About 100 words. Put the detail in the commit message
  or a repo file and cite it: every reader pays for every word of a row,
  and the doc's markup about doubles it.
- **Stay in one checkout.** Use absolute paths, or `git -C <dir>`, rather
  than `cd` between checkouts. Each move loads that checkout's CLAUDE.md
  into the context again.
- **Read through a subagent.** A register sweep, a gate failure or a run's
  logs go to `register-reader`, `gate-triage` or `run-tabulate`, which
  return a few lines. Read a log or a whole tab yourself only when the
  digest is not enough.
- **Summaries, not logs.** `tools/gate-summary.py <log>`, `tail`, `grep -c`.
  Never print a whole log or a whole generated file into the context.
- **Wait in the background.** A gate or a long run waits as a background
  task, which costs nothing until it ends. Never poll it.
- **Keep the front page current.** Each finished item moves to history.
  The front page is reloaded after every compaction, and a smaller window
  only helps if the front page is small.
