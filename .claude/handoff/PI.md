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
  register-reader. Next new open PI-33.

## Runs in flight
- None. Main is at f52d053f9 plus this handoff commit, unpushed: the gate
  of 41a060068 failed (PI-32). b789a4565 was the last push.

## Open work, most urgent first (full state: PI/open-work.md)
0. PI-32 (PI rev 83; TI, IN rung): the block top is merged in main,
   unpushed. 41a060068 merges TI's 2af160417; its four conflicts with
   4579a06b4 take TI's side, which already carries rinj. rtl/pca, test/pca
   and sim/pca equal 2af160417's. f52d053f9 is gate-push's regen on top.
   The gate went red, so nothing was pushed: (1) logic depth, ccv_pca's
   block check: rcu_pca_mig@pca, rau_pca_mig@pca and pca_rcu_mig@pca
   credit lack their no_flop_port_budget entries in params/links.json
   (WA 149/188, arrival 6; $S/links-ti857.json had them; re:TI-857 (2)'s
   "every end, no budget" was wrong for these). TI adds them.
   (2) gate-scope selftest: done by IN's b49d6c9b3, in SWEEP source
   a1c70b703, merged as ac686bc6a (re:PI-32 at IN rev 77); selftest passes.
   Next: merge TI's and IN's fixes (TI-871: TI gates ca154a05e =
   2af160417 + CSR map rev 3; merge that once pushed), gate-push, then
   close PI-31 (status .139784, ifHash 2348f998; Closed after .140305).
   AR 569 ruled 5975249ea kept; re:AR-569 at PI rev 82 gave the figures
   (kernel cycles unchanged by construction, done loop REG at 4+2N, +4
   flops); AR rung.
1. Block top in /home/user/pca-top (uncommitted, scratch worktree):
   rtl/pca/ccv_pca.sv (5 children: pca_eng, pca_csr, ccv_common_err as
   unit pca_err, ccv_common_csr_hdr as pca_hdr, ccv_common_clk NWAKE 6 as
   pca_clk; the ce_alert change detector), pca_csr.sv (counters, quiesced
   flop), ccv_pca.ngd.json (arrival 6 on rcu/rau_pca_mig_payload,
   pca_rcu_mig_credit, kill_warp_mask, kill_valid), the benches
   tb_cg_pca*.sv, csr_tb.cpp, fv_csr.sv, fv_top.sv, and units pca_cr_dst_rcr
   and pca_cr_dst_ccr (cr_dst at u_rcr's and u_ccr's parameters). run-rtl
   passes; lint 0; cgbudget clean. Block check ($S/blk.py with
   $S/links-pca.json, pca's no_flop entries): 8 of 8 instances timed, every
   channel end passes; only kill_valid 11.0, kill_warp_mask 17.0 and
   kill_epoch 8.0 fail "straight into a flop": check-ngd reads no
   ngd.json budget for a non-channel input. PI-31 (IN, TI) asks budget or
   flop-on-entry (the latter: drop at K+3, needs WA for kv and ke).
   TI-827: no interim top; push ccv_pca to gate-scratch/PI-pca (needs the
   user's go-ahead), TI writes the links entries on top. Answered at
   re:TI-827 (PI rev 73). The svh harness (TI-827 (c)) follows later.
   Then: apply $S/rinj.patch in main (error injection, cm-rinj.txt), and
   bring the ccv_pca work over in its own commit.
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
