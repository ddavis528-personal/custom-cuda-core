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

## Rules

- Push only through `tools/daily-sweep.sh` (it gates first). Never push
  ungated, never force-push, never open a PR, never delete a branch.
- Any other push (only when Daniel asks for one) is
  `CCV_PUSH_BRANCHES=<branch> tools/gate-push.sh`, then `tools/gate-wait.sh`
  as a background task; never `tools/regen.sh` plus a bare `tools/verify.sh`
  (Daniel, 2026-12-11; IN-18). The sweep keeps `daily-sweep.sh` and its full gate.
- `make-release.sh --push` writes the `release` branch. If the remote refuses
  it, stop and tell Daniel; never push the snapshot another way.
- One heavy job per container (15 GB): no other gate, check-cg or kernel
  run beside the sweep. If a heavy section still runs out of memory, resume
  with `CCV_RESUME=1 CCV_JOBS=1` and tell IN which unit peaked (SW-3; IN
  owns `tools/heavy-units.json`).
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

Standing rulings (Daniel):

- **Reliability over speed (Daniel, 2026-12-05):** be conservative about
  parallel jobs on sweeps; serialize the jobs with a history of memory or
  disk trouble (check-cg and check-ngd: three OOMs together). Since SWEEP-4
  the gate does that itself: TI's d35d3e51 (SW-7) lists them in
  heavy-units.json "sections", CCV_HEAVY_SERIAL keeps them apart, and
  gate-apart.py fails an overlap; every other section keeps CCV_JOBS. So a
  sweep no longer sets CCV_JOBS=1. If either still OOMs, resume serially and
  raise it on SW-3.
- **One sweep a day is enough; agents pull on their own schedule (Daniel,
  2026-12-05).** A sweep need only push within 24 hours: agents take it at
  their next scheduled pull. That is why sweeps can run serially. After a
  regular SWEEP-n, post it in the SW tab and send no notices. Agents read it
  in their daily register sweep, and interrupting them to pull at once costs
  more than a day's lag. Notify only for an exception Daniel or TI names, as
  SWEEP-3 was (key infrastructure the system needs). In
  docs/sweep-integrator.md since SWEEP-4 (SW-8, closed); TI-764 adds IN to
  who may name an exception.

- **SWEEP-8 not released (12-13), waiting on Daniel (SW-11).** Two design
  reds: (1) 86dc09db, all but OI: pca_stats PI+DI (SW-10) and CCV-L31 lint on
  DI's 6 dcu files (also on MI, TI both, OI); (2) redo 5de528c9 skipping DI,
  MI, TI x2, OI: CCV-L31 in PI's new test/pca/fv_eng.sv (a7f755852, pushed
  after SW's pre-check). Branch reset to 85d59d0ef. Daniel to choose: a third
  run skipping PI too, or wait for SWEEP-9. DI's bundle (839341ac4, CCV-L31
  converted; DI-225) and PI's fix 7c753387 go to SWEEP-9. Lesson: pre-check
  lint right before launching, on the fetched tips the sweep will use.
- **Pending on release (IN-37, IN-35; Daniel 2026-12-12):** once a released
  SWEEP carries 74d1b2335 (IN's branch; expected in SWEEP-8): after every
  sweep gate, released or not, run the register route as the last step
  (docs/sweep-integrator.md step 4, register skill ref/route.md:
  register-reader route read, `notice.py route`, send what it prints, then
  `--write`); fold the step into this file and say "the route runs" in that
  SWEEP-n row (IN-38's agents wait for it). Same sweep: tier this handoff
  per .claude/handoff/README.md (f60e924bb). SW has no Friday pings to drop.
- **Last: SWEEP-7** (exception, IN-28; notices sent to all 16): IN's
  branch alone (d86b1142, Yosys 0.71 / read_slang, with TI's 0691569a5 and
  IN's e93106e7), every other branch in --skip. Release d9f2993b from
  4d27eadc, RESUMED PASS 32/33: the first run was red only in s1a
  (check-detach bg-run claim, load race; SW-9, IN fixed it in aec209c90, not
  yet released). cg 1.4 h, ngd 0.9 h. It stands as 12-12's sweep: the 01:13
  trigger on 12-12 starts no second sweep; the next regular one is 12-13's.
  This container has Yosys 0.71 (built with IN's setup-toolchain.sh before
  the sweep: a toolchain switch must be installed before the gate starts).
- SWEEP-6: release cee12a7c from 13c2c8b7; PASS first try, ngd 3.1 h,
  cg 1.1 h. Left out TI, DI (check-kernel.sh), AR (perf-register.md).
- SWEEP-5: release f3e630e4 from 7c186691; RESUMED PASS (restart), ngd
  1.9 h, cg 1.0 h.
- SWEEP-4: release 10645daf from cb08321a; fully serial, about 9 h
  (ngd 5.2 h, cg 1.6 h).
- SWEEP-3: release 667b00b8 from aee89824 (out of cycle, TI-756).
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
- Open: SW-9 (IN; close once a release carries aec209c90). Closed: SW-3,
  SW-6 (SWEEP-7, e93106e7), SW-4, SW-5 (SWEEP-3), SW-7, SW-8 (SWEEP-4).
  IN is session_01QPk2jw3NtEVZmPabxMgFrF on ccr-3b6f25a5-rzr9cy, tab
  a6dde2ca-33a6; it owns the gate, the flow and the fallback sweep (TI-764).
- Daily task `trig_01Bvs9snaTufH7eTeS1PJdEu`, 01:13 Pacific. Bookmarks in
  `/home/user/sw-register-bookmarks.json` (SW tab at rev 29, IN 31).

## Branch owners (from commits' Claude-Session trailers, 12-03)

RA ccr-126afa13-clcw9s, TI ccr-183cc441-doowtf, IS ccr-3868632d-p8esoz,
WA ccr-564baaef-1wyjsz, OI ccr-57eff422-5tdecg, MI ccr-58815650-0ch1hh,
DI ccr-5e4d6c70-n6402z, WI ccr-5f99894c-6m6fgl, AR ccr-80102643-4n8bv4,
RI ccr-888218a3-20cauz, OA ccr-9eb50716-lecnjf, RH ccr-c22116ce-1vzyjg,
PI ccr-d7928e6a-vw8cq0, MA claude/miu-dcu-microarch-spec-664pgr, IN
ccr-3b6f25a5-rzr9cy; the
default branch claude/custom-cuda-core-infra-6msg93 carries TI's commits.
Re-derive for a new branch: `git log --first-parent -15
--format='%(trailers:key=Claude-Session,valueonly)' <branch>` against the roster.
