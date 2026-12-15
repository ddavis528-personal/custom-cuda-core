# SW: the procedure (moved from SW.md word for word, 2026-12-15)

## First session (do once, in order)

1. `get_session` (claude-code-remote, no argument) for your session id and
   branch. Put both in `docs/register/roster.json` under `SW` (it has the
   entry with nulls) and in this file's header, one commit of its own
   (`register: SW is <session>`).
2. Session home: the session-home skill (`.claude/skills/session-home/`),
   so the handoff hook, the 350k compaction and the subagents reach you.
3. Toolchain: `./tools/setup-toolchain.sh` once.
4. Register tab: if the register has no SW tab, create one with the same
   layout as the TI tab (a responses table: ID, Re, text, Needs) with the
   docs tools, and record its node id under `SW.tab` in the roster.
   Read the Conventions tab first. You mint `SWEEP-n` (the daily go-ahead)
   and `SW-n` (anything else), and write only the SW tab.
5. One scheduled task into this session, daily at 01:13 Pacific
   (`CRON_TZ=America/Los_Angeles 13 1 * * *`), before the other agents'
   02:xx register tasks, with this prompt:
   > Daily integrator sweep (SW): follow docs/sweep-integrator.md "What SW
   > does, once a day" and .claude/handoff/SW.md; report in a few lines.
6. Bookmarks for your register reads in `/home/user/sw-register-bookmarks.json`
   (start them at each tab's current rev; you read only rows that name SW).


## The daily sweep (the whole job)

0. Fresh container? (`git rev-parse --is-shallow-repository` says true, or
   `verilator --version` fails): `git fetch --unshallow origin` and
   `./tools/setup-toolchain.sh` (about 20 min) before anything else.
1. Read rows naming SW since your bookmarks (`register-reader`): an extra
   sweep asked for, an owner saying a dropped branch is settled, a ruling.
2. `CCV_PUSH_BRANCHES=<your branch> tools/daily-sweep.sh --integrator`
   (CCV_HEAVY_SERIAL, on by default, keeps check-cg and check-ngd apart:
   SW-7, released in SWEEP-4; no CCV_JOBS=1 any more), then
   `tools/gate-wait.sh <job log>` as a background task (timeout 7200000).
   Exit 3 from the wait is its own 2-hour limit: wait again. Exit 4 (killed):
   rerun with `CCV_RESUME=1`. Nothing else runs in that container meanwhile.
3. Green: read `$CCV_LOGDIR/sweep-summary-<stamp>.txt` and write SWEEP-n:
   release commit, source commit (the one agents merge), merged branches
   with counts, dropped branches with owner and files, moved branches.
   A regular sweep sends no notices (Daniel, SW-8): agents find SWEEP-n in
   their daily read. Only a sweep Daniel, TI or IN names as carrying urgent
   infrastructure (as SWEEP-3, TI-756) gets a notice to every agent with a
   session (`.claude/skills/register/notice.py compose --from SW --to <X>
   --rows SWEEP-n --rev <rev>`, send_message priority "later"; read the
   roster at the release's source commit).
4. Red: hand the release log to `gate-triage`. It names the branch whose
   change broke the gate: rerun with `--skip=<branch>` (the synthesis cache
   keeps it short), and raise SW-n to that branch's owner with the failing
   check. A red gate never holds the release for everyone else; two reds in
   a day: release nothing, SWEEP-n says why, and Daniel is told.
5. A dropped branch is its owner's to settle (merge the release source into
   it, resolve, gate, push). Never resolve a conflict yourself, in any file.
6. Update this file (last SWEEP-n, release and source commits, dropped
   branches outstanding) and commit it on your branch; the next sweep pushes it.


## The route (IN-37, Daniel 2026-12-12; since SWEEP-8)

7. After every sweep gate, released or not, run the register route as the
   last step (docs/sweep-integrator.md step 4, register skill
   `ref/route.md`): `register-reader` with "route read" and the bookmarks,
   save its JSON lines, `python3 .claude/skills/register/notice.py route
   --digest <file>` (dry run), send each notice it prints (send_message,
   priority "later"), then the same command with `--write` (state in
   `/home/user/sw-route.json`). Report who was rung and the `stuck:` rows.
8. Pre-check right before launching (SWEEP-8's lesson): in a scratch
   worktree, merge the fetched tips the sweep will use, settle
   generated-only conflicts with ours as the sweep does, then
   `python3 tools/lint-rtl.py`, and for pca_stats `CCV_FOREGROUND=1
   ./tools/regen.sh`, `./tools/check-skel.sh`, `./tools/gen-oracle.sh`,
   `./tools/check-pca-stats.sh`. Re-fetch and compare the tips just before
   the launch; `git worktree remove --force` after.
9. Route workarounds until a release carries IN's SW-12 fix (81759a8ff,
   IN rev 38; expected in SWEEP-10), then drop the replay and "by": give every digest line a "by"
   (its tab's prefix), name id-less rows '<TAB> rev N' as before, and
   prepend the previous route's "re" lines to the digest (replay), so a row
   answered in the earlier read window clears. Digests are kept in the
   scratchpad as routeN.jsonl (route2b.jsonl is route 2 as sent). Drop
   prefixes with no tab (RH, roster "tab": null) from needs: they answer
   by message, not rows (RH, 12-15).
