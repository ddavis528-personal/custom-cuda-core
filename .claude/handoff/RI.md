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
- WI-69 (WI rev 123; Needs RI SW WA): under WI's wake lead (154db0fda) atomkill_kill (PCA model) pops 0 dead rows: the restore pairs (1570) before its rows (1573..1576), the kill lands at 1572, rows belong to an inflight restore and are written live. Tried on d341b06f6 (worktree /home/user/ri-ak, helper scratchpad ak.sh): DCU_ST_CONFLICT 1/2/4/8, RAU_DEMOTE at:1450/1500/1530/1550, UE_INJECT=2, RAU_SEND_LAT=1, RAU_DECISION_LAT=3: none dead. atomkill_kill_ps (PCA stub) still pops 2 dead (rcr 9, 4 live). Fix proposed: the dead-row check passes on either run of the pair (as the kill-k-stop control already does), test/rcu/run-lockstep.sh, on gate-scratch/RI-wi69.
- dm1530 finding (not yet raised): atomkill + RAU_DEMOTE=at:1530 under RAU model DIVERGES at 1580: ooe_rcu_map_credit rtl 0, model 1 (kill_drain 1576, kill_ack 1592). Model map_drops_ credit (rcu_core.cpp ~1163) vs RTL g_mcr_cr02h (ccv_rcu.sv ~1203). Investigate: a map credit across a kill drain.
- dm1530 narrowed: kill_valid at K (port cycle 1577), a map of the killed warp lands at K+1 (1578). The RTL returns its credit at 1582 (mrxv 1579, mjl/mq_ld 1580, mkc_cr03h 1581, credit_o 1582); the model returns it at 1581, a cycle early (the dump's ooe_rcu_map_credit). Both are RI's: find which one matches RA 185 (2) ("dropped a cycle on, its credit returned"; likely the model takes the K+1 map as an unpaired entry dropped by kill() rather than a late map), fix that side, and add atomkill RAU_DEMOTE=at:1530 as a lock-step scenario. Trace: build/rcu-ls/dm1530.rtl.vcd in /home/user/ri-ak; query script scratchpad/py/vq.py.
- TI-806/TI-809: RI's side 234e3cda2 (csr_rsp = {1'b0, data, done}) on gate-scratch/RI-csr atop TI's c0cbe0967; TI gates it with WI's rau_kill side in one push. When that lands, merge it here (conflict on ccv_rcu.sv csr_rsp line vs 8f72c2a1b: keep 234e3cda2's). re:TI-809 rev 148, TI notified.
- RI-85 (20): RA-214 agrees option (c) (RCU's gate on real wakes is the lock-step bench's) but keeps it open: close it with a gated SV-hosted run (RCU gate live) once PCA's RTL is in the SV top (option (b) then). re:TI-793 rev 143.
- Cleanup when convenient: remove scratch worktrees /home/user/ri-r5 and /home/user/ri-ak (keep ri-ak until the dm1530 fix uses its trace).
- Done: re:TI-810 (rcu_dec_pkg for ops 147..153, 31abfd07e on gate-scratch/RI-partb), RI rev 149; release merge pushed ea922b759 (SCOPED PASS).

## Register
Bookmarks (12-13): Conventions 24, AR 513, OA 663, IS 217, TI 784, OI 576, CP 169, DA 144, RA 214, RI 150, MA 550, MI 221, DI 277, WA 167, WI 123 (a6f35a42-72ad), PI 50 (a7a89d54-1290), SW 26 (8e904ad0-1626), IN 37 (a6dde2ca-33a6; session_01QPk2jw3NtEVZmPabxMgFrF). Newest merged: SWEEP-8 (source 86671343e on ccr-b38c7f66-le34d0).

## Index
- RI/rules.md: working rules beyond CLAUDE.md, rulings, DA's zero-cycle bar, dates, who to ask. Read before a split gate, a waiver, or a zero-cycle end.
- RI/history.md: every settled item and the push log, word for word. grep it when something old is asked.
