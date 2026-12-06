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
2. `CCV_JOBS=1 CCV_PUSH_BRANCHES=<your branch> tools/daily-sweep.sh --integrator`
   (CCV_JOBS=1 per State's standing rulings until SW-7 is released), then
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

Standing rulings (Daniel; they override Rules where they differ, e.g. the
CCV_JOBS=2 line):

- **Reliability over speed (Daniel, 2026-12-05):** be conservative about
  parallel jobs on sweeps; serialize the jobs with a history of memory or
  disk trouble. Today that is check-cg and check-ngd, which must never run
  side by side (three OOMs together). Until the gate can serialize just those
  two, start every sweep, and every resume, with `CCV_JOBS=1`. TI's 52e67939
  (SW-7) keeps cg and ngd apart under CCV_HEAVY_SERIAL (heavy-units.json
  "sections", gate-apart.py fails an overlap); once a released SWEEP carries
  it, drop CCV_JOBS=1 and close SW-7 and SW-8.
  `CCV_JOBS=2` is not enough: with the light sections done, it runs cg and
  ngd together.
- **One sweep a day is enough; agents pull on their own schedule (Daniel,
  2026-12-05).** A sweep need only push within 24 hours: agents take it at
  their next scheduled pull. That is why sweeps can run serially. After a
  regular SWEEP-n, post it in the SW tab and send no notices. Agents read it
  in their daily register sweep, and interrupting them to pull at once costs
  more than a day's lag. Notify only for an exception Daniel or TI names, as
  SWEEP-3 was (key infrastructure the system needs). TI carried it into
  docs/sweep-integrator.md, the register skill and CLAUDE.md (52e67939, SW-8).

- **Last: SWEEP-3** (out of cycle, TI-756; notified everyone): release
  667b00b8 from source aee89824, RESUMED PASS 29 of 31. Merged TI (76; the
  infra default is the same tip), PI (1), MA (2). In it: 2a3a2069, c013a8d3,
  f352706b, f65752b2. Left out (conflicts against TI's 76): WI
  (rtl/cg-waivers.json), RI (.claude/handoff/RI.md), DI (rtl/cg-waivers.json;
  its f51b1a8d9, DI-163, came after the fetch). Pushed after the 18:57Z
  fetch, so in the next sweep: OI (11), MI (17), WA (2), OA (2), PI (3), DI.
- SWEEP-3's first gate lost cg and ngd to one OOM; the CCV_JOBS=1 resume ran
  ngd (~50 min) then cg (~70 min) alone and passed: serial cost little, since
  the synthesis cache held most units. A full serial gate from a cold cache
  is not yet measured; expect it near the old 6-9 h.
- **check-cg and check-ngd OOM together on every parallel full gate** (SW-3:
  SWEEP-1 7.25 GB, SWEEP-2 6.0 GB, SWEEP-3 cg 5.4 GB + ngd's yosys on
  u_ooe_wake, killed at the same instant; RI-97 7 GB; check-cg alone peaks
  near 7 GB). A section red with 'Killed' in its log, or an empty "yosys
  failed:", plus a memcg OOM in dmesg, is not a design red: let the other
  section finish, then `CCV_RESUME=1 CCV_JOBS=1` with the same --skip list.
- To redo a sweep after a design red: kill the job's session (`kill -TERM
  -- -<pid>`), `git reset --hard` to the pre-sweep commit (your own, unpushed
  merges only), then `--skip=<branch>` plus any branch carrying the same
  commits (`git branch -r --contains <sha>`).
- notice.py: keep --summary under ~250 characters or it is cut.
- Never commit on your branch while a sweep's gate runs: the release checks
  the gated commit and tree. Save edits as a patch and apply after the push.
- Open (TI): SW-3 (OOM), SW-6 (the release race), SW-7 and SW-8 (answered
  by TI-760, 52e67939 on TI's branches; close when a release carries it).
  TI's 52e67939 rolled this file's State back to a stale SWEEP-1 copy, which
  conflicts with SW's branch: SW asked TI (SW tab, re TI-760) to restore
  State on its branches; check `git merge-tree --write-tree HEAD
  origin/ccr-183cc441-doowtf` is clean before the sweep. Closed: SW-4 (f65752b2), SW-5 (f352706b), in SWEEP-3.
- Daily task `trig_01Bvs9snaTufH7eTeS1PJdEu`, 01:13 Pacific. Bookmarks in
  `/home/user/sw-register-bookmarks.json` (SW tab at rev 15, DI at 202).

## Branch owners (from commits' Claude-Session trailers, 12-03)

RA ccr-126afa13-clcw9s, TI ccr-183cc441-doowtf, IS ccr-3868632d-p8esoz,
WA ccr-564baaef-1wyjsz, OI ccr-57eff422-5tdecg, MI ccr-58815650-0ch1hh,
DI ccr-5e4d6c70-n6402z, WI ccr-5f99894c-6m6fgl, AR ccr-80102643-4n8bv4,
RI ccr-888218a3-20cauz, OA ccr-9eb50716-lecnjf, RH ccr-c22116ce-1vzyjg,
PI ccr-d7928e6a-vw8cq0, MA claude/miu-dcu-microarch-spec-664pgr; the
default branch claude/custom-cuda-core-infra-6msg93 carries TI's commits.
Re-derive for a new branch: `git log --first-parent -15
--format='%(trailers:key=Claude-Session,valueonly)' <branch>` against the roster.
