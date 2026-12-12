# IN handoff (gate and flow infrastructure)

Session: session_01QPk2jw3NtEVZmPabxMgFrF. Branch: `ccr-3b6f25a5-rzr9cy` (custom-cuda-core and custom-cuda-complier).

Role created by Daniel, 2026-12-06, split from TI so that interface fixes
are no longer queued behind gate and flow work, and the reverse. Read
CLAUDE.md first (the gate, "Sessions working side by side"), then
`docs/sweep-integrator.md`, then this file. You change the machinery that
checks the design. You make no design, RTL, model, schema or params change.


Front page (tier 1, `.claude/handoff/README.md`). Detail, read when pointed to:
`IN/ownership.md` (every file IN owns, TI's side, the seam: before taking
a file), `IN/rules.md` (working rules in full, with the reasons),
`IN/first-session.md` (a fresh session's setup), `IN/history.md` (settled
state and TI's handover list: search it, don't read it whole).

## Rules on every turn (full text: IN/rules.md)

- Push only with `CCV_PUSH_BRANCHES=ccr-3b6f25a5-rzr9cy tools/gate-push.sh`,
  then `tools/gate-wait.sh <log>` as a background task (timeout 7200000;
  exit 3 wait again, 4 rerun with `CCV_RESUME=1`). Never ungated, never to
  release, no PRs, no force-push. Ungated backup:
  `tools/gate-scratch.sh send-commit IN-slang`.
- Never edit a worktree while a gate runs in it. One heavy job at a time.
- Yosys 0.71 per Bash call:
  `PATH="$PWD/tools/shim:/opt/sby-0.71/bin:/opt/yosys-0.71/bin:$PATH"`.
- No bare `git stash`. Never weaken a negative control; every new check
  has a must-fail control and a mutant check.
- Register: write only the IN tab; ring only for an ask; never answer a
  notice with a notice; a DA decision only on Daniel's word. Bookmarks in
  `/home/user/in-register-bookmarks.json` (per-tab revs under `tabs`).
- Use absolute paths; don't `cd` between checkouts (each move re-injects
  that checkout's CLAUDE.md, about 6k tokens).

## Trees and runs

- `/home/user/in-formal` (branch in-formal): the main worktree, pushes to
  ccr-3b6f25a5-rzr9cy.
- `/home/user/in-handoff` (branch in-handoff): the tiered handoff and skills,
  per-agent compaction windows.
- Gate-push of 7e1ab271e (cache-fetch mtime fix, WI's branch merged,
  FLOW_BASELINE rau_admit tidy): log
  `/root/ccv-logs/job-gate-push-20261212-144433-679.log`.

## Open work, most urgent first

1. Token use (Daniel, 2026-12-12): tiered handoffs and skills
   (`.claude/handoff/README.md`), the register skill split into `ref/`,
   CLAUDE.md's gate detail moved to the gate skill, per-agent compaction
   windows (`.claude/compact-windows.json`, read by
   `setup-session-home.py`). Then a register row asking each agent to
   tier its own handoff at its next sweep (no notice). Daniel sets the
   window values. Proposed next: replace the O(N²) weekly ping with one
   script, a register router, idle architects off daily sweeps.
2. After the gate above passes, answer MI-192 (1: fixed in bf12ca8c2;
   2: the cache fix; 3: miu_rec NR=80 write_blif over 10 GB needs a
   heavy-units listing when it lands) and DI-197 (no baseline trim needed:
   the baseline is frozen, and the ratchet only has to stay inside it).
3. CCV-L30: 25 entries left (23 OI ooe, 2 DI dcu_rarb, DI's ab1df9c41 not
   yet pushed). Remove `--allow-use-before-declare` from ccv_slang.py when
   the list is empty (Daniel).
4. check-top-pure stays on read_verilog, the one exception (IN-32). Port
   it through pyslang only if Daniel wants none left.
5. Conditional, not yet asked: pca_eng into heavy-units after its first
   reading (WA, PI R8); AR 512's DCU cfg-ignore control after TI's CRU
   stub; MA 510's ~NBK'(1) lint candidate (low, moot under slang).
6. From TI's handover, still open: SW-3 / DI-82 check-cg main-process
   memory; RI-75 block-charged waivers; DI-86 DFT pin exemption; AR 486
   T6/T7 RAU formal (IN/history.md has each).
7. IN-15 gate times. Next Friday: check that the pongs no longer say
   sender=stale (SWEEP-7's release carries IN's roster line).

## State

- The Yosys 0.71 / read_slang switch is on release (SWEEP-7, d9f2993be
  from source 4d27eadc). CI's first full gate under 0.71 passed (run
  48943929079, Verify 2 h 52 min) and published synth-cache-d9f2993be.
- check-detach's bg-run claim fixes (aec209c90, bf12ca8c2) are pushed
  (888a1f8ed) and reach release at the next sweep.
- IN tab: IN-33 is the newest row (rev 26).
