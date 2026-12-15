# PI handoff (PCA implementation)

Session session_01QPk2jwn2SMZaq2ZEqkeg8m. Branch `ccr-d7928e6a-vw8cq0` in
both repos (the compiler checkout's branch is an old CP commit, cc69326; PI
owns nothing there). Brief: docs/pca-impl.md (WA); spec: PCA tab of the
per-block specs (live rev 98; snapshot docs/design-snapshots/pca-spec.md).
Started by Daniel 2026-12-02. Session home installed (Daniel approved).
No daily task since SWEEP-8 (IN-38): SW's route rings PI for rows.
Tiered per IN-35 (.claude/handoff/README.md); detail under PI/.

## Rules on every turn (full text: PI/rules.md)
- Push only `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-d7928e6a-vw8cq0
  tools/gate-push.sh`, then `tools/gate-wait.sh <log>` in the background
  (timeout 7200000; exit 3 rerun, exit 4 CCV_RESUME=1). Never --full, never
  regen + bare verify.sh, never ungated, no PRs, no rebase/force.
- Merge the newest SWEEP-n source (never release) with tools/sweep-merge.sh
  before pushing; PI never sweeps. RI's critical fixes: Daniel lets PI merge
  them directly.
- Own: sim/pca, test/pca, rtl/pca, `<module>.ngd.json`, PI tab, this
  handoff. Rows to TI (schema/params/stubs/skel), IN (gate/lint/formal
  flow), WA (architecture, budgets, partition).
- Never commit from scratch worktrees (pca-try, pca-m0, pca-a4, pca-dq,
  pca-comb, pca-rx2, pca-di, pca-rd); never restore rtl/top/g; never
  TaskStop a bg-run.sh task. cecmiter.aig is gate scratch: never commit it.
- RTL in CCV-L31 style: no wire/reg; `logic` then `assign`.
  tools/split-decl-init.py only from the tree's own tools/.
- Register: write only the PI tab; ring only for an ask; read via
  register-reader. Next new open PI-26.

## Runs in flight
- None. Work in progress sits uncommitted in the scratch worktree
  /home/user/pca-rd (never commit there; copy into main, then gate-push).

## Open work, most urgent first (full state: PI/open-work.md)
1. Step 3b-1 of pca_eng (task 21): the map, queue, tail, pick and the
   non-ue dones under R5 and R11, uncommitted in pca-rd. run-rtl,
   run-formal (ind -F 8 via h_map), check-pca-unit (57) and check-cg all
   pass. The only finding is NGD-3 on dinh_cp01h (13.1 in); the RTL route
   is closed (open-work.md). Waits on PI-25 (WA: R11 and arrival 6.0 on
   dinv/dinw/dinh). Once signed: ngd.json both sides, copy the 13 files
   into main, commit, gate-push.
2. Step 3b-2: the ue done, cru_err's ue pulse, ce_alert, the kill, and
   the done/cru_err wakes (can start in pca-rd on top of 3b-1).
3. Watch IN: run-stats in the gate, the SECDED proof e93106e7.
4. Remove the pca-di and pca-rx2 worktrees; delete build/pca-rtl/orig.

## Register
- Bookmarks (12-15): Conventions 24, AR 513, OA 663, IS 217, TI 789,
  OI 576, CP 169, MA 550, MI 221, DI 278, DA 144, WA 174, RA 214, RI 146,
  WI 119, PI 60, SW 31, IN 37; RAU spec tab 184, PCA spec tab 98.
- PI-25 open (Needs WA, rev 58). PI-24 closed (rev 59). re:TI-784 and
  re:TI-785 posted (rev 60).
- Pending Daniel: approve deleting PI's daily sweep task
  trig_01MmZit7vdodk53aSzPFTW9G (IN-38); auto mode refused it.
- SWEEP-9 (source bd11672) merged as 3dff9ea4. Pushed 6a985123 and
  3a0b1731 (SCOPED PASS 34 of 34): TI-784's params, the wakes (task 12).
- Fridays: no pings (IN-38; IN runs notice.py reach; answer a stray ping
  with one pong).

## Index
- PI/rules.md: the working rules in full, with reasons and incidents.
  Read before changing how PI merges, gates or what it owns.
- PI/open-work.md: each open item's full state (pca_div as built, the
  read-step plan, Q3/Q9/Q15 scratch, TI-784). Read before working an item.
- PI/model-rules.md: round 1 and 2 rulings on the PCA model. Read before
  changing sim/pca or its tests.
- PI/history.md: settled sweeps, bookmarks, ramp-up findings. Grep only.
