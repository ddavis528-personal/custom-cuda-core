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
  pca-comb, pca-rx2, pca-di, pca-rd, pca-kill); never restore rtl/top/g; never
  TaskStop a bg-run.sh task. cecmiter.aig is gate scratch: never commit it.
- RTL in CCV-L31 style: no wire/reg; `logic` then `assign`.
  tools/split-decl-init.py only from the tree's own tools/.
- Register: write only the PI tab; ring only for an ask; read via
  register-reader. Next new open PI-28.

## Runs in flight
- None. Origin at 35f87747d (the clock enable), SCOPED PASS.

## Open work, most urgent first (full state: PI/open-work.md)
1. Landed: the kill RTL and the PI-26 close-out (8db136b0f); PI-26 and
   PI-27 closed (PI tab rev 66). km has 0.6 NGD slack: past 25, the
   pre-ruled remedy is to register the decoded mask and drop at K+3.
   fv_eng still assumes no kill; proving the kill is future work.
2. Landed: the done and cru_err wakes and the clock enable, 35f87747d,
   SCOPED PASS (job-gate-push-20261216-085726-8805). CG headroom in
   pca_eng is 1.1 flops. Next: the block top rtl/pca/ccv_pca.sv with
   ccv_common_clk (PI/open-work.md item 3).
3. Watch IN: run-stats in the gate, and the SECDED proof e93106e7.
4. Scratch worktrees: pca-di, pca-rx2, pca-kill and build/pca-rtl/orig are
   gone. pca-comb, pca-dq, pca-m0, pca-try and pca-rd hold uncommitted
   edits: leave them; pca-base is clean, the baseline tree.
   Lesson: before every push, run `python3 tools/lint-rtl.py rtl/pca/*.sv test/pca/*.sv`
   and `$S/cgbudget.py <unit>` for an `F open False` line (a non-budgetable
   finding; a unit run's rc is 0 either way).
5. Stray files /rtl25.log, /rtl25b.log, /ngd25.log in / (a safety check
   refused PI's rm): the user deletes them.

## Register
- Bookmarks (12-15): Conventions 24, AR 513, OA 663, IS 217, TI 789,
  OI 576, CP 169, MA 550, MI 221, DI 278, DA 147, WA 188, RA 214, RI 146,
  WI 122, PI 66, SW 31, IN 47; RAU spec tab 184, PCA spec tab 98.
- PI-26 and PI-27 closed at PI rev 66 (pushed in 8db136b0f); no ring.
- PI-25 closed (rev 62), answered (re:PI-25, rev 61). PI-24 closed (rev 59); WI's re:PI-24
  needs nothing.
- PI's daily sweep task trig_01MmZit7vdodk53aSzPFTW9G deleted (Daniel
  approved in conversation; IN-38).
- SWEEP-10 (source fe58036) merged as a5f23230a.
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
