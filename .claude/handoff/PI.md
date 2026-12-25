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
- Never commit from scratch worktrees (pca-try, pca-m0, pca-dq, pca-comb,
  pca-rd, pca-base; list in PI/open-work.md); never restore rtl/top/g; never
  TaskStop a bg-run.sh task. cecmiter.aig is gate scratch: never commit it.
- RTL in CCV-L31 style: no wire/reg; `logic` then `assign`.
  tools/split-decl-init.py only from the tree's own tools/.
- Register: write only the PI tab; ring only for an ask; read via
  register-reader. Next new open PI-39.

## Runs in flight
- None. SW-19: 00f6d4c08 (eng_kill_all BMC_T=1800), pushed 023ecba55;
  answered rev 104, SW rung. TI-977: ff770e49a (pca_stats kill window
  [t_first, t_home - 1]; the model takes a kill at k+1), pushed ffe065027;
  answered rev 105, TI rung to merge it into the CCV_RST_LAT push.
  SI-38 (the same eng_kill_all timeout, on a branch at SWEEP 874a769e3):
  answered rev 106, SI rung to merge 00f6d4c08. SWEEP 874a769e3 merged,
  pushed e7f172df7. SWEEP-20 (40eaa31b4) merged, pushed c983bf8a1.
  TI-989 read: FYI only; TI's CCV_RST_LAT=2 (2765f5b60) comes in the next
  SWEEP (then check PCA's block cg budget, 241 of 242.6). Gates take ~3.5 h.
- Phase 1a (pca-impl.md section 6, PCA's model with WI's RAU model):
  check-kernel with CCV_RAU_IMPL=model CCV_PCA_IMPL=model fails 41 lines;
  the control (RAU model, PCA stub) fails the same 41 (+ pca-interleave,
  which needs PCA's model). PCA adds none; the RAU model is pre-M0 and many
  lines assume the stub. TI's two PCA lines (K9 bank stall, ECC flip) use
  CCV_RAU_DEMOTE=at:760, which the RAU model ignores in transp4 (at:1500
  demotes 4; both PCA checks pass there). PI-38 closed (PI rev 108): WI-138
  says a RAU model bug (at:<c> counted from reset, not the first launch),
  fixed in WI's 7f4f5f253 (held behind RI's atomkill cases); with it TI's two
  lines pass unchanged. Nothing for TI. Phase 1a closes when WI's model
  passes M0 and the default flips: then rerun check-kernel with both models.
- Earlier: 98d9da5a9 (SCOPED PASS), AR-598's reset stage
  (4d5b9b403): ccv_pca flops rst_n into two (* keep *) copies, one per
  child clock (core_rst_r01h_n for u_cg/u_hdr/u_err, pca_rst_r01h_n for
  u_eng/u_pcsr); each child flops once more = CCV_RST_LAT 2. Five per-child
  copies (WA's literal form) failed check-cg's BLOCK budget: 244 of 242.6
  (2% of 12,132). Now 241: PCA's block 2% has 1.6 flops left; any new
  ungated flop needs a gated group taken away. The unit check
  (check-cg --unit) does not test the block budget: only the full run does.
  Before that: OI-480's pca_stats fix (9a72712cb, pushed at 9660087a7).
- WA confirmed the two-copy form (WA rev 275; PCA tab rev 102: one copy
  per child CLOCK, margin spent only by gating pca_eng, never a waiver).
  WA's three checks answered at PI rev 102 (rung): reset NGD 0.0, fanout
  3/2; block RST-2 (check-cg block_reset) catches an imbalanced 3rd stage
  (mutant A) but not a balanced one (mutant B: global line report-only,
  Q-37; exact CCV_RST_LAT is IN's check). Driver $S/ar598/rst2ctl.py runs
  block_reset on the pca block alone (needs rtl/generated: run gen-params,
  gen-interfaces, gen-ops, gen-csr, gen-top first in a fresh worktree).
  TI-972 (TI rev 959): TI's half of CCV_RST_LAT=2 on gate-scratch/TI-rst2
  for one combined push; PI answered at PI rev 103 (rung): merge 98d9da5a9
  (0f7ce2053 + 4d5b9b403). If TI rings that pca's block budget is over
  242.6, gate pca_eng flops (never a waiver).
  Retired worktrees' diffs and tarballs saved on gate-scratch/PI-pca,
  archive/pi-wt-retired/ (44e9803dc); Daniel: such saves need no asking.
  Next: TI-840 (beats 5 -> 4) when it lands (PI/open-work.md item 1).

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
   ack_q), not the look-ahead's. PI-34 done by TI: the RAU stub holds
   the kill's mask and epoch (52ef82e0d), and gen-top's pca_dpi shadow
   with check-sv-hosted's CCV_PCA_RTL section (552ffd581) put the run in
   the gate; run-svh.sh stays as PI's local loop, every kernel on the
   stub. PI-35 closed at PI rev 90 (WA reworded it, PCA tab
   rev 99). FA-8 RTL DONE: rtl/pca on beats pushed to
   gate-scratch/PI-pca at 4a268f585 (one commit on TI-mig 63eb2a68a,
   PI files only; built in scratch worktree pca-mig). Run-rtl, formal
   (21 proved, 47 caught; new fv_eng helper h_beats), check-ngd 23.5,
   check-cg clean, lint 0, run-svh 80 runs 0 divergences. PI-37 (P1,
   Needs TI) and re:TI-921 at PI rev 95, TI rung. TI-926 (TI rev 913): TI's
   gate of FA-8 failed check-cg in pca_eng (CG-2 hp_en 9.9 NGD, CG-3
   div_dinh); fixed at 6e8eba06c on gate-scratch/PI-pca (rok a kept flop,
   div_in loads at beat 0 via div_b0h; worst enable 8.0, check-ngd 23.4,
   run-rtl, formal, svh all pass); re:TI-926 at PI rev 96, TI rung.
   Run the real check-cg --unit pca_eng before any scratch push:
   cgbudget.py misses CG-2 depth and CG-3. FA-8 LANDED: TI merged it
   with 6e8eba06c (TI-935, 3aa125f58); PI merged it at 4e63203aa. The
   beats are native in sim/pca's core since d92cba2e1 (pushed): DivMsg
   carries its beat, takeDiv works beat by beat in order, the output
   sends beat 0 then one beat per fet_can; TI's adapter in pca_block.cpp
   is retired, and fet_pca_mig's credit returns at the core's take (R10).
   PI-37 closed at PI rev 98-99 (no ring). pca-fa8 and pca-beat are
   retired scratch worktrees. Disk lesson: never run heavy checks in a
   scratch worktree while a gate runs (the first merge gate went red,
   "No space left on device").
2. PI-28 (WA ruling A): pca_div merged into pca_eng (13,075 flops; NGD
   24.3 after the t4wc kept copy). Closed at PI rev 78 with those
   figures (95b5e7be0's gate).
3. SW-14 done: pca_stats' killed_between is [t_first, t_home] (f507fda11,
   with RI's 8635e6990 merged), pushed at 6207ac242. re:SW-14 (rung),
   re:RI-116, re:IN-71, re:IN-75 and PI-29/PI-30 closed at PI rev 88.
4. Scratch worktrees: pca-comb, pca-dq, pca-m0, pca-try and pca-rd hold
   uncommitted edits: leave them (auto mode refused overwriting pca-rd);
   pca-base is the clean baseline (the rest retired: PI/open-work.md item
   2). Never commit from them. tools/check-ngd-bb.py in pca-base is a scratch
   copy of check-ngd with PI-29's blackbox patch: never commit it.
   Lessons: an output comes from a kept flop (NGD-7); the block check needs
   a unit at every instance's parameters; check-cg's harness needs every
   descendant blackboxed; ABC noise moves a thin path about 1 NGD; kill
   ports are held straight, not budgeted. Before every push:
   `python3 tools/lint-rtl.py rtl/pca/*.sv test/pca/*.sv` and
   `$S/cgbudget.py <unit>` for an `F open False` line.
5. Stray logs /rtl25.log, /rtl25b.log, /ngd25.log, /build.log in / (11 kB;
   Claude Code's rm safety check refuses them): left in place. Never ask
   Daniel to clean up PI's disks or files (Daniel, 2026-12-23).

## Register
- Bookmarks (12-15): Conventions 24, AR 513, OA 663, IS 217, TI 789,
  OI 576, CP 169, MA 550, MI 221, DI 278, DA 147, WA 188, RA 214, RI 146,
  WI 122, PI 66, SW 31, IN 47; RAU spec tab 184, PCA spec tab 98.
- PI-26 and PI-27 closed at PI rev 66 (pushed in 8db136b0f); no ring.
- PI-25 closed (rev 62), answered (re:PI-25, rev 61). PI-24 closed (rev 59); WI's re:PI-24
  needs nothing.
- PI's daily sweep task trig_01MmZit7vdodk53aSzPFTW9G deleted (Daniel
  approved in conversation; IN-38).
- SWEEP-13 (release e2c2d62f0, source 782156840) merged as db5587638.
  PI tab rev 92; bookmarks IN 105, RI 168, SW 44, PI 92, TI 904, WA 220, FA 122.
  Now PI tab rev 97 (PI-37, re:TI-921, re:TI-926, and a close-out of
  SW route rev 7's IN-91, TI-871, TI-889, TI-899, TI-902: all merged, no
  ring); bookmarks TI 915, IN 119. SWEEP-15 (release 36aa56a18,
  source 64be2e6ad) merged as e73023b48. PI tab rev 99 (PI-37 closed
  with a close-out row, no ring); bookmark TI 922 (TI-935).
- PI-36 (P1, Needs TI, rung at rev 90 on Daniel's ask): FA-8's beat
  params and schema ahead of TI-840. Correction at rev 91: TI-840 waits on
  no one (IS's ISA text is written, CP-115 done); nothing asked of IS or CP.
  TI answered with TI-917 (TI rev 904): TI takes FA-8 first on
  gate-scratch/TI-mig (CCV_W_MIG_BEAT 212, CCV_FET_MIG_BEATS derived, 5
  today, 3-bit beat index; state packed lane_pcs, pc_upper, fair_ptr,
  fair_cnt, live_mask), with a beat adapter in pca_block.cpp. re:TI-917 at
  PI rev 92 (rung): yes to the adapter, core unchanged; PI ports rtl/pca
  on a fetch of TI-mig once it has params and schema. PI may not push to
  gate-scratch/TI-mig; Daniel allowed the FA-8 RTL on gate-scratch/PI-pca
  (PI/rules.md): push it there and raise a row for TI to merge it.
- PI tab rev 103 (re:OI-480 at 100, AR-598 at 101, re:AR-598 checks at
  102, re:TI-972 at 103). Merged SWEEP source 3bed903cf (pushed 3a3f0c74f). Bookmarks AR 609, WA 275, PCA spec tab 102.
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
