# RI handoff (RCU implementation)

Updated 2026-12-15. Front page (tier 1, `.claude/handoff/README.md`); detail in `.claude/handoff/RI/`.
Role and ownership: docs/rcu-impl.md (RA's handoff, section 1). Spec: docs/design-snapshots/rcu-arch-*.md
(live doc https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB wins).

## Who and setup
- RI = session_01QPk2jvvXPLs4m8ZQbSk1g6 (roster commit 187048a). Register tab RI node
  8e4547bc-c469; write only there. Daniel (DA) is a senior microprocessor design engineer.
- Branch ccr-888218a3-20cauz in /home/user/custom-cuda-core. Scratch worktree /home/user/ri-r5
  (16049adc + PI's 958e5a34) is disposable. Compiler repo read only.
- session-home installed (Daniel OK'd 2026-11-04, re-run 2026-11-06 after the merge: 350k window; re-installed 12-05 after the container change, hook verified);
  --check matches.
- Daily task trig_01YVAyULgv3K9NymwVJXZybD (02:31 America/Los_Angeles): the register skill (section 5,
  Daniel 2026-12-12) says delete it once the SW tab shows the route running; RI then wakes only on a notice.
- Toolchain: ./tools/setup-toolchain.sh (log ~/ccv-logs/setup-toolchain.log); Yosys 0.71 installed.

## Rules applied every turn (full text: RI/rules.md)
- Push only with tools/gate-push.sh (CCV_PUSH_BRANCHES=ccr-888218a3-20cauz CCV_JOBS=2), then tools/gate-wait.sh as a background task (timeout 7200000; exit 3 rerun, 4 push again with CCV_RESUME=1); never regen + bare verify.sh by hand, never a bare git push, never red (IN-18). Merge commits only; no PRs; no model ids in commits/code.
- Before a push, merge the newest SWEEP-n source if the branch lacks it; RI never sweeps.
- Never edit tracked files while a run that uses the tree is going.
- No dates on rows, handoff items or promises. IN owns gate/flow requests; TI owns interface changes.
- New RTL: no wire/reg, declare then assign (CCV-L31).

## Runs in flight
- (update when a gate is running: job log and background wait id)

## Open work, most urgent first
- CCV-L31 (IN-43, SW-10): SWEEP-8 source 86671343e merged 12-15; tools/split-decl-init.py run on RI's 11 files, its 198 entries dropped from rtl/v95-ratchet.json, lint 0 findings. Push with the gate, then tell IN (re:IN-43 acked rev 142).
- RI-85 (20): RA-214 agrees option (c) (RCU's gate on real wakes is the lock-step bench's) but keeps it open: close it with a gated SV-hosted run (RCU gate live) once PCA's RTL is in the SV top (option (b) then). re:TI-793 rev 143.
- Delete the daily task once the SW tab shows the route running (see Who and setup).

## Register
Bookmarks (12-13): Conventions 24, AR 513, OA 663, IS 217, TI 784, OI 576, CP 169, DA 144, RA 214, RI 143, MA 550, MI 221, DI 271, WA 167, WI 117 (a6f35a42-72ad), PI 50 (a7a89d54-1290), SW 26 (8e904ad0-1626), IN 37 (a6dde2ca-33a6; session_01QPk2jw3NtEVZmPabxMgFrF). Newest merged: SWEEP-8 (source 86671343e on ccr-b38c7f66-le34d0).

## Index
- RI/rules.md: working rules beyond CLAUDE.md, rulings, DA's zero-cycle bar, dates, who to ask. Read before a split gate, a waiver, or a zero-cycle end.
- RI/history.md: every settled item and the push log, word for word. grep it when something old is asked.
