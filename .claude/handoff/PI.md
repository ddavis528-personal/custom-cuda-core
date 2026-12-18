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
  register-reader. Next new open PI-36.

## Runs in flight
- The FV_KILL push (task 33; PI/open-work.md item 00), if its gate is
  still running: wait with tools/gate-wait.sh.

## Open work, most urgent first (full state: PI/open-work.md)
0. Block top done: ccv_pca (5 children, kill entry flops, rinj) is RTL on
   the working branch since 8e9f1b44c, with TI's three second-kind port
   budgets (rcu_pca_mig@pca, rau_pca_mig@pca, pca_rcu_mig@pca credit; TI-875)
   and IN's scope map (b49d6c9b3, SWEEP-12 source a1c70b703). PI-31, PI-32
   and PI-33 closed at PI rev 85 (no ring). PI-33: check-cg's selftest
   leaked fx_h1/fx_h2 into the real heavy-spans; IN-95 fixed it in
   b07e8ff56 (out with IN's next full gate). Until then a "heavy sections
   apart" failure naming only fx_h* units is not PI's: rerun the gate.
   AR 569 kept 5975249ea; re:AR-569 at PI rev 82.
1. svh harness (TI-827 (c)) in: test/pca/run-svh.sh, 80 runs, pca=rtl
   divergences=0, controls msg/shadow-late/flip caught (pushed 6f5e30ef8;
   pca_stats.py moved to the look-ahead's frame, run-stats' read-early
   control now moves every restore read). The skeleton's
   block runs its core a cycle ahead (look-ahead on a copy, idle skip;
   the outputs are on the RTL's wire cycle), R11 on in the block, cmds
   credited at landing; the kill ack is the real core's quiet (a flop, as
   ack_q), not the look-ahead's. Kernels that kill run under
   CCV_RAU_IMPL=model: the RAU stub drops kill mask/epoch after its kill
   (PI-34 (1) to TI, open; pca_eng's kd reads that as a gated-edge kill).
   PI-34 (2) asks TI for the dpi-shadow pca_dpi.sv and the
   check-sv-hosted CCV_PCA_RTL section; PI-35 asks WA to reword the
   spec's "valid goes on, the Stub::send cycle". When TI's stub fix
   lands, drop run-svh.sh's kills() switch. Next: FA-8 RTL once TI's
   params/schema land; pca-top's uncommitted copy is superseded.
2. PI-28 (WA ruling A): pca_div merged into pca_eng (13,075 flops; NGD
   24.3 after the t4wc kept copy). Closed at PI rev 78 with those
   figures (95b5e7be0's gate).
3. PI-29 (IN): answered by IN-71 with 6a6a7ba0a (see above). PI-30 (TI,
   IN): answered by TI-827 and IN-75/76.
4. Scratch worktrees: pca-comb, pca-dq, pca-m0, pca-try and pca-rd hold
   uncommitted edits: leave them (auto mode refused overwriting pca-rd);
   pca-base is the clean baseline; pca-top holds the block top. Never
   commit from them. tools/check-ngd-bb.py in pca-top/pca-base is a scratch
   copy of check-ngd with PI-29's blackbox patch: never commit it.
   Lessons: an output comes from a kept flop (NGD-7); the block check needs
   a unit at every instance's parameters; check-cg's harness needs every
   descendant blackboxed; ABC noise moves a thin path about 1 NGD; kill
   ports are held straight, not budgeted. Before every push:
   `python3 tools/lint-rtl.py rtl/pca/*.sv test/pca/*.sv` and
   `$S/cgbudget.py <unit>` for an `F open False` line.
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
- SWEEP-10 (source fe58036) merged as a5f23230a; release aa073be merged
  as 474e19521. PI tab rev 73; bookmarks WI 131, IN 64, TI 818, PI 73.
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
