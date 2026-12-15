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
  pca-comb); never restore rtl/top/g; never TaskStop a bg-run.sh task.
- RTL in CCV-L31 style: no wire/reg; `logic` then `assign`.
  tools/split-decl-init.py only from the tree's own tools/.
- Register: write only the PI tab; ring only for an ask; read via
  register-reader. Next new open PI-24.

## Runs in flight
- None. Work in progress sits uncommitted in the scratch worktree
  /home/user/pca-rd (never commit there; copy into main, then gate-push).

## Open work, most urgent first (full state: PI/open-work.md)
1. pca_eng NGD/CG restructure (task 18), in pca-rd: word pipeline w3/w4,
   own credit sender from cr_nxt+cr_go (cr_src gone), NGD-7 output copies,
   sk = skr | pm (cp NGD-3 fixed). NGD clean, run-rtl PASS, formal PASS,
   check-cg PASS; cg bench now randomizes the RF word and flips one bit in
   8 writes. Next: copy pca_core.cpp/.h, pca_test.cpp, pca_eng.sv,
   pca_eng.ngd.json, eng_tb.cpp, cg-build.sh, cg-units.json, run-rtl.sh,
   fv_eng.sv, run-formal.sh into main, commit, gate-push; then a WA FYI
   row (own sender, word pipeline, sk/pm split); delete test/pca/.rf-eng.sh
   in pca-rd (never commit it).
2. The wake lead check (item 12) and the fv_eng step-2 read harness.
3. TI-784's params (kRauMigMax, kPcaRestoreQueue): use them in pca_core.h
   once a SWEEP carries them (PI/open-work.md item 3).
4. Watch IN: run-stats in the gate, the SECDED proof e93106e7.
5. Remove the pca-di and pca-rx2 worktrees.

## Register
- Bookmarks (12-15): Conventions 24, AR 513, OA 663, IS 217, TI 784,
  OI 576, CP 169, MA 550, MI 221, DI 275, DA 144, WA 167, RA 214, RI 144,
  WI 117, PI 55, SW 31, IN 37; PCA spec tab 98. PI-17 closed (rev 55).
- Pending Daniel: approve deleting PI's daily sweep task
  trig_01MmZit7vdodk53aSzPFTW9G (IN-38); auto mode refused it.
- SWEEP-8 (release 9958d298, source 86671343) merged as ec769237.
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
