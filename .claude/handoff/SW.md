# SW handoff (sweep integrator)

Session session_01QPk2jvf6wULgurojSgKGjW, branch `ccr-b38c7f66-le34d0` (custom-cuda-core and custom-cuda-complier).

Role created by Daniel, 2026-12-02. The process is `docs/sweep-integrator.md`:
read it first, then CLAUDE.md. You are the one session that merges every
agent's pushed work, runs the full clean gate, cuts the release and tells
everyone to pull. You write no design, RTL, model, schema or params change.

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
   (plus `--skip=main` while State says so), then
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

## Rules

- Push only through `tools/daily-sweep.sh` (it gates first). Never push
  ungated, never force-push, never open a PR, never delete a branch.
- `make-release.sh --push` writes the `release` branch. If the remote refuses
  it, stop and tell Daniel; never push the snapshot another way.
- One heavy job per container (15 GB): no other gate, check-cg or kernel
  run beside the sweep. If check-cg runs out of memory, `CCV_JOBS=2` and
  tell IN which unit peaked (IN owns `tools/heavy-units.json`).
- Disk: clear only `build/` (the sweep does). Never delete other sessions'
  files under /tmp or the scratchpad; ask Daniel if space runs out.
- The gate's own tools are IN's (Daniel, 2026-12-06; TI's before). A sweep tool bug: a row to IN, and run the
  sweep by hand meanwhile only if the procedure stays the same.
- Commits end with the Co-Authored-By and Claude-Session lines of your
  session's attribution reminder. No model ids in commits or rows.
- No dates on rows or tasks (Daniel, 2026-11-16).
- After a usage-limit outage, run your next scheduled sweep as normal; do
  not run extra catch-up sweeps. If IN's tab holds a fallback claim newer
  than your last SWEEP-n, do not start: wait for IN's result
  (docs/sweep-integrator.md, "Cadence and fallbacks").

## Sessions (roster.json is the source; this is a convenience copy)

AR session_01FnGhxke3r33MeArLeQJRcD, OA session_01TbX2MyX6quhjarDR7J2bMR,
TI session_01J4Yp3xeV6DJtgCtcoqVsAq, OI session_01DMw4FtFbGoVboMGxWpLBuv,
RA session_01QPk2jzLmjd3MWXjayVUy9d, RI session_01QPk2jvvXPLs4m8ZQbSk1g6,
MA session_01QPk2jyUbWA7fW9YpUwqdxk, MI session_01QPk2jzH1Gd3DcxK4F4pwCC,
DI session_01QPk2jz5TVESyWMKVKjqqEA, WA session_01QPk2jwgezMjVsZNHdwoLwG,
WI session_01QPk2jzTVJ6n7VNnoinY5Md, PI session_01QPk2jwn2SMZaq2ZEqkeg8m,
IS session_01989HiTNh4Gx7XMSsdvdE7Z, CP session_019cSebQ45AT3pSnPU71torg
(CP works in custom-cuda-complier; it pulls the compiler pin, not release).

## State

- **Last: SWEEP-1** (12-04): release 1a74c7d9 from source 99914fa7, 11
  branches merged, none dropped, main skipped. First gate red: check-cg
  OOM-killed (14 GB cgroup, cg's python 7.25 GB beside ngd); resumed with
  `CCV_RESUME=1 CCV_JOBS=2`, RESUMED PASS (28 of 29 carried). The remote
  refuses tags; the snapshot tag stays local (expected, the commit is the
  identity). Notices to all 15 sessions sent by hand (SW-4).
- Merges are slow: seven of 11 branches hit the 300 s timeout and fell back to
  sweep-merge.sh (about 50 min merging). Whole sweep about 9 h with the gate.
- Open SW-3 (TI): find the unit that peaked in check-cg's OOM. Until TI
  answers, an OOM-killed check-cg gets a `CCV_RESUME=1 CCV_JOBS=2` rerun, not
  a skip (no branch is at fault), and it does not count as a design red.
- Open SW-4 (TI): notice.py's ID pattern `[A-Z]{2}-\d+` refuses SWEEP-n.
  Until fixed: compose with `--rows SW-<any>` and sed `rows=` to SWEEP-n.
  TI-736: fixed in f65752b2 (on gate-scratch/TI-ceon, lands with TI-735's
  gate). Once a sweep merges it, check `notice.py compose --rows SWEEP-2`
  works, then close SW-4 citing TI-736.
- `main` (71e141a8) is an ancestor of TI's landed branches since 12-04, so the
  `--skip=main` rule (TI-726) is over; the next sweep merges it through TI's.
- Daily task `trig_01Bvs9snaTufH7eTeS1PJdEu`, 01:13 Pacific. Bookmarks in
  `/home/user/sw-register-bookmarks.json` (SW tab at rev 7).
- Session home installed 12-03; the clone was unshallowed 12-03 (repeat per
  fresh container).
- Next sweep (SWEEP-2) takes everything pushed after SWEEP-1's first fetch:
  MI, PI, RH, TI (both), DI, RA, IS, WA, AR, OA, MA.

## Branch owners (from commits' Claude-Session trailers, 12-03)

RA ccr-126afa13-clcw9s, TI ccr-183cc441-doowtf, IS ccr-3868632d-p8esoz,
WA ccr-564baaef-1wyjsz, OI ccr-57eff422-5tdecg, MI ccr-58815650-0ch1hh,
DI ccr-5e4d6c70-n6402z, WI ccr-5f99894c-6m6fgl, AR ccr-80102643-4n8bv4,
RI ccr-888218a3-20cauz, OA ccr-9eb50716-lecnjf, RH ccr-c22116ce-1vzyjg,
PI ccr-d7928e6a-vw8cq0, MA claude/miu-dcu-microarch-spec-664pgr; the
default branch claude/custom-cuda-core-infra-6msg93 carries TI's commits.
Re-derive for a new branch: `git log --first-parent -15
--format='%(trailers:key=Claude-Session,valueonly)' <branch>` against the roster.
