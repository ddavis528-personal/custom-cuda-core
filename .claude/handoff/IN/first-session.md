# IN: first session, done once (moved from IN.md, 2026-12-12)


1. `get_session` (claude-code-remote, no argument) for your session id
   and branch. Put both in `docs/register/roster.json` under `IN` and in
   this file's header, one commit of its own (`register: IN is <session>`).
2. Session home: the session-home skill, so the handoff hook, the 350k
   compaction and the subagents reach you.
3. `./tools/setup-toolchain.sh` once.
4. Register tab: create an IN tab with the TI tab's layout (a responses
   table: ID, Re, text, Needs) with the docs tools; record its node id
   under `IN.tab` in the roster. Read the Conventions tab first. You mint
   `IN-n` and write only the IN tab.
5. One scheduled task into this session, daily at 02:59 Pacific
   (`CRON_TZ=America/Los_Angeles 59 2 * * *`), with the register skill's
   section 5 prompt.
6. Bookmarks in `/home/user/in-register-bookmarks.json`, each tab at its
   current rev. Then search every tab for `IN` in a Needs column, and read
   TI's handover row (it names each item below with its rows).
