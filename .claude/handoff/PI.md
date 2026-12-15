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
- gate-push of 71a943205 (step 3b) on SWEEP-10's source (fe58036, merged
  as a5f23230a); gate-wait in the background. On red: gate-summary.

## Open work, most urgent first (full state: PI/open-work.md)
1. Land step 3b (71a943205): the map, queue, tail, pick, non-ue dones
   under R5 and R11, the deferred-spend done and M credits (dgs, mgs) and
   the read port's kept copies (rdxo). Checked: run-rtl, check-pca-unit
   (57), check-cg (worst enable 8.0: the write go, at its limit; over it,
   the module budget or a flopped read term), check-ngd (pca_div required
   2.0, pca_eng arrival 6.0, WA rev 180), formal (dec needs the read
   port's copies in h_copies_dec). Then post re:PI-25 (draft:
   scratchpad re25.txt) and close PI-25; no ring.
2. Step 3b-2, the rest: the ue done, cru_err's ue pulse, ce_alert, the
   kill (WA's (a): a kill before the done drops it; the ack does not wait),
   and the done/cru_err wakes. pca-rd is a fine base once rebased by copy.
3. Watch IN: run-stats in the gate, the SECDED proof e93106e7.
4. Remove the pca-di and pca-rx2 worktrees; delete build/pca-rtl/orig.

## Register
- Bookmarks (12-15): Conventions 24, AR 513, OA 663, IS 217, TI 789,
  OI 576, CP 169, MA 550, MI 221, DI 278, DA 147, WA 180, RA 214, RI 146,
  WI 122, PI 60, SW 31, IN 47; RAU spec tab 184, PCA spec tab 98.
- PI-25 open (Needs WA, rev 58), answered by WA rev 180 (R11 and the
  budgets signed; (a)-(c) asked). PI-24 closed (rev 59); WI's re:PI-24
  needs nothing.
- Pending Daniel: approve deleting PI's daily sweep task
  trig_01MmZit7vdodk53aSzPFTW9G (IN-38); auto mode refused it. IN-52
  relays Daniel's approval, but no DA row says so: ask Daniel directly.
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
