# RI handoff (RCU implementation)

Updated 2026-12-16. Front page (tier 1, `.claude/handoff/README.md`); detail in `.claude/handoff/RI/`.
Role and ownership: docs/rcu-impl.md (RA's handoff, section 1). Spec: docs/design-snapshots/rcu-arch-*.md
(live doc https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB wins).

## Who and setup
- RI = session_01QPk2jvvXPLs4m8ZQbSk1g6 (roster commit 187048a). Register tab RI node
  8e4547bc-c469; write only there. Daniel (DA) is a senior microprocessor design engineer.
- Branch ccr-888218a3-20cauz in /home/user/custom-cuda-core. Scratch worktree /home/user/ri-r5
  (16049adc + PI's 958e5a34) is disposable. Compiler repo read only.
- session-home installed (Daniel OK'd 2026-11-04, re-run 2026-11-06 after the merge: 350k window; re-installed 12-05 after the container change, hook verified);
  re-installed 12-15 after SWEEP-8 (Daniel OK'd): RI window 200k (compact-windows.json), hook verified; --check matches.
- No daily task: trig_01YVAyULgv3K9NymwVJXZybD deleted 12-15 with Daniel's grant (register skill section 5,
  Daniel 2026-12-12); RI wakes only on a notice or SW's route ring.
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
- Next: adopt rtl/common/ccv_common_csr_hdr in RCU (OWN=0, CG_LIVE=0; replaces rcu_kill's u_csr_cr responder and
  takes csr_valid, which the header flops at the port). Update test/rcu kill_tb (lines ~118-239 test the old responder).
  Wiring csr_valid straight into cr_dst failed check-ngd block crossing (1.7 NGD before a flop), so csr_v_cr00h is 1'b0 now.
- Done: TI's 14cf37c89 (waits TI-820, CSR split TI-806/809, csr_valid TI-823) merged c7fd4ea33 + e3d3dded4, pushed SCOPED PASS;
  re:TI-823 RI rev 155, TI notified.
- RI-85 (20): RA-214 agrees option (c) (RCU's gate on real wakes is the lock-step bench's) but keeps it open: close it with a gated SV-hosted run (RCU gate live) once PCA's RTL is in the SV top (option (b) then). re:TI-793 rev 143.
- Cleanup when convenient: remove scratch worktrees /home/user/ri-r5 and /home/user/ri-ak, /home/user/ri-mc and /home/user/ri-wait (all merged).
- Done: re:PI-27 (RI rev 153, WA notified): pca_rcu_mig_credit required 6.0 in ccv_rcu.ngd.json, pushed a4b2df95c (SCOPED PASS); out is 0 (credit flop).
- Done: WI-69 resolved (WI rev 126: 157e4ecf1 merged in bd86d8375).
- Done: dm1530 map-credit fix pushed fc4642d9e (SCOPED PASS; detail RI/history.md); no register row (model only, no interface change).
- Done: re:TI-810 (rcu_dec_pkg for ops 147..153, 31abfd07e on gate-scratch/RI-partb), RI rev 149; release merge pushed ea922b759 (SCOPED PASS).

## Register
Bookmarks (12-15): Conventions 24, AR 513, OA 663, IS 217, TI 823, OI 583, CP 169, DA 144, RA 214, RI 155, MA 550, MI 221, DI 277, WA 188, WI 126 (a6f35a42-72ad), PI 65 (a7a89d54-1290), SW 26 (8e904ad0-1626), IN 37 (a6dde2ca-33a6; session_01QPk2jw3NtEVZmPabxMgFrF). Newest merged: SWEEP-8 (source 86671343e on ccr-b38c7f66-le34d0).

## Index
- RI/rules.md: working rules beyond CLAUDE.md, rulings, DA's zero-cycle bar, dates, who to ask. Read before a split gate, a waiver, or a zero-cycle end.
- RI/history.md: every settled item and the push log, word for word. grep it when something old is asked.
