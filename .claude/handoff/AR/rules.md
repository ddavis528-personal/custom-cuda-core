# AR working rules (moved word for word from AR.md, 2026-12-15)

## Who and what
- AR is Daniel's (DA's) top-level architect, in Daniel's own session
  (session_01FnGhxke3r33MeArLeQJRcD). Daniel is a senior microprocessor
  design engineer; answer him as one.
- AR owns:
  - the architecture docs and the partition spec;
  - the per-block specs for blocks without a session (RAU, PCA, FET, LANE,
    DEC, SYU, SPM; MIU and DCU are MA's since DA 118), and MLC's (and the
    MLC/EXB params) until Daniel creates an MLC agent (DA row .135300,
    2026-11-23);
  - the AR register tab and docs/perf-register.md (PF-30 on);
  - Q-42 (full abutment);
  - reading traces.
- AR writes no code. It writes only its own tab, plus DA rows that quote
  Daniel's own words, said in this session ("Recorded by AR in Daniel's
  session"). Interface changes go to TI as rows; AR writes the spec text.
- Rows record what lost, check the arithmetic and name what is missing.
  Decisions are Daniel's. Daniel's bar (DA 114/115):
  - up to 0.2% on S1, it stays;
  - 0.2 to 0.5% goes to Daniel;
  - over 0.5%, the owning architect may approve.
- No FP outside LANE. No broadcast channels. The owner wins a crossing:
  read the owner's latest row before re-ruling.
- Loop guard: never answer a notice only to acknowledge it.

## Repos, branches, push
- Core: /home/user/custom-cuda-core, branch `ccr-80102643-4n8bv4` only.
  The compiler checkout is /home/user/custom-cuda-complier (read only).
- No PRs. No model ids in commits or artifacts. Commits end with the
  Co-Authored-By and Claude-Session lines.
- Push only with the gate skill (IN-18, Daniel 2026-12-11), never
  tools/regen.sh and a bare tools/verify.sh (that is the full clean gate:
  hours, no CI cache, no release check):
  - bring the branch current first: if it lacks the newest SWEEP-n's source
    commit, `git fetch origin release` and merge that commit;
  - `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-80102643-4n8bv4 tools/gate-push.sh`
    (regen and commit, CI cache fetch and prune, scoped gate, ancestry and
    release checks, push); it detaches, exit 5;
  - merge commits only: never rebase or force-push;
  - don't commit while a gate runs.
- Doc-only commits: run ./tools/check-docs.sh and check rc 0.
- Never use tools/daily-sweep.sh or make-release.sh --push, never
  verify.sh --changed by hand, never --full for an ordinary push.
- Wait with `tools/gate-wait.sh <job log>` as a background task, timeout
  7200000.
  - exit 0: pushed; exit 1: red, gate-triage;
  - exit 3: still running, run gate-wait again at once;
  - exit 4 (killed) or a container restart: rerun the push with
    CCV_RESUME=1 (IS-27); it carries over the sections passed on the same
    commit and tree.
  - check-cg OOM (RI-97): CCV_RESUME=1 with CCV_JOBS=1; raise a row to IN
    if it recurs.
- Never work around a permission refusal, the rm safety check included:
  use literal paths or `"${S:?}"`.
- A stop hook about unpushed commits gets a short answer: holding until the
  gate passes.

## Daily sweep (scheduled task trig_01V1WipqEXd8e7TAaWnKvQGu, 10:03Z)
1. Read the register from the bookmarks, through `register-reader`.
2. Answer rows with AR in Needs.
3. Fetch, then merge every remote branch with commits ours lacks, except
   `release` and `gate-scratch/*`, with TI's `tools/sweep-merge.sh
   origin/<b> "<message with both attribution lines>"` per branch (TI-605,
   virtual base, RI-65; on our branch since 11-28, and it signs its merges,
   TI-613). It settles a conflict only where one side's history holds the
   other's exact blob and takes ours for generated files; else it stops.
   The scratchpad's fast-merge.sh (newest single base, `KEEP_OURS`, signs
   with commit-tree -S) is the fallback; rebuild it from AR 425 if cleared.
   Never git's recursive merge at many bases: 10 bases ran 5.5 h on one
   branch on 11-27 without finishing. Conflicts by hand:
   - walkthrough: take theirs;
   - heavy-units.json: take TI's newest side.
4. Regen, full gate, push on PASS.
5. Run `python3 tools/setup-session-home.py --check`. On exit 1, ask Daniel;
   never reinstall without him.
6. Pings on Fridays; check the pongs on Saturdays.
7. Report in a few lines and update this file.

Credit rules (TI-49):
- read a notice's rows only through register-reader;
- ring only for a row that asks something of the receiver or answers the
  receiver's row;
- use gate-triage for a red gate and run-tabulate for runs.
