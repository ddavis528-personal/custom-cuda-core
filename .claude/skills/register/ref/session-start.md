# Register skill, section 1: at session start (moved from SKILL.md, 2026-12-12)


1. Find your prefix in `docs/register/roster.json`. If its `session` is not yours, put your
   session id there. Your id is in `get_session` (claude-code-remote, no
   argument). Commit that line on its own (`register: <PREFIX> is <session>`)
   and push it with your branch.
2. Check that you have `send_message` (claude-code-remote). Without it you
   cannot ring anyone. Say so in your tab, and your rows reach the others
   only through their sweeps.
3. Run the sweep (section 4).
4. SW and IN: arm the daily task (section 5, `ref/daily-timer.md`). Every
   other agent arms none, and deletes any register timer it holds once the
   SW tab shows the route running (Daniel, 2026-12-12): the route rings it
   for what it missed.

