# RI handoff (RCU implementation)

Updated 2026-12-20 (after push 16195bf3a). Front page (tier 1, `.claude/handoff/README.md`); detail in `.claude/handoff/RI/`.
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
- Pushed 8d60adfe3 (SCOPED PASS 40/40): IN's ccr-3b6f25a5-rzr9cy 61c9bd524 (IN-144 strap tools) merged; the ksec_cr00h
  "strap" declaration is RESTORED in rcu_bank_slice.ngd.json and passes check-ngd.
- Pushed 16195bf3a (SCOPED PASS 16/40, kernel/rcu_ls/svh/cg/ngd): MA 653 (MA rev 649, answering OA 736; RI-129 was wrong,
  RI-130 corrected it). A memop with no GPR data (fence, ld.pred, st.pred, store with no data) puts its address on P0;
  model CHECK "MA 653 ... without P0" in checkIssues, RTL assert mem_nodata_p0 (rcu_mem), mem bench control nodata-p0
  (run-rtl.sh), skeleton-allowed break addr-nodata-base (base's lowest pipe, the pre-widening issue slot) for MI's addr_lead
  control. RI-131 (rev 183), MA, MI, OA notified. The CHECK fires until OI widens no-data footprints to all four pipes; no
  current kernel trips it. Worktree /home/user/ri-oi395 on ri-p0 (merged; disposable).
- RA-275 CLOSED: RA-276 (RA rev 254) keeps the spec's lowest-entry pick; no age matrix; baseline 37149/215 stands.
  OA 742 (rev 743) accepted RI-131; OI's all-four widening is 7a54b3564, so mem_nodata_p0 goes quiet once a SWEEP has both.
- Block report re-measured at 16195bf3a with the strap form (36e1afb5a, pushed with 6dca87f3f): 248,013 flops, 99.22% gated, budget 2,755 of
  4,960.3, worst depth rcu_r 24.8. rcu_mem DCGE 74/75 is g_a1[3] (out slot 3's address group, enable |v[s:0]) since RA-268
  (0bf3358fc): reloads zeros when nothing routes to s. Exact enable sel_cr02h is port-derived (CG-5); an own lead copy costs
  ~100 flops to save ~25% of 29 flops' clocks, so it stays on the module's 2% (76 of 251.5). No RTL change.
- AR 598 (CCV_RST_LAT 2) DONE: RCU's reset stage 34137a4c4 landed in TI's 2765f5b60 (SCOPED PASS 40/40) with the
  repeaters' second stage; merged as 25d16e34c (carries SWEEP source 40eaa31b4). RI-137 (rev 189) closed RI-133/134.
- RI-135 (rev 187): WI carries the run-lockstep.sh re-pin for RAU's 449f75771 kill timing (kpick-drop 1484/1556,
  kill-k-stop + at:1320; WI-135, RA-278). Reviewed at WI's 213b4419e and closed (RI-136, rev 188). Merged SWEEP source 3bed903cf (371693a13).
- RI-138 (rev 190): WI carries run-lockstep.sh's 1040 shift (WI-138/PI-38: RAU's DEMOTE now counts from the first
  launch; 1320/1484/1528/1530/1556 -> 280/444/488/490/516) with 7f4f5f253; reviewed at b1631fb20 and closed (RI-139, rev 191).
- AR 598 merge pushed as 7b3cc3d44 (gate passed).
- RI-140 (rev 192): OI may patch kBypLo (int bypass at 3, RA-282/OI-506) on a never-merged gate-scratch branch;
  byp-age3 control must fail there; a real change comes as a row (CCV_LAT_LANE_BYP is TI's).
- RI-141 (rev 193), WAITING: dp2 as its own RCU tracker class (RA-285, AR 629, OA 790): floor 5, PRF read at 8,
  operand_byp a slot = age - class forward point. Starts when TI's dp2 ops.json rows and RA's RCU-tab entry land;
  model + RTL together, with a control that fails if dp2 forwards before age 5.
- Work branch pushed at d181299a9 (SCOPED PASS 4/40, SWEEP 06245bab4).
- RI-143 (rev 195), OPEN, rides OI's oi-ibyp: AR 636 / TI-1013 int bypass at 3 DONE at 4d1a41a62 on
  gate-scratch/RI-ibyp (worktree /home/user/ri-ibyp, branch ri-ibyp, on TI's 29932e1f2 CCV_LAT_LANE_INT_BYP 3).
  Slot = age - class point (bypass_group 0 -> 3, else 4); 12 compares; rcu_lanes hint_cr03h + port bgrp_cr02h.
  Controls byp-int-age2 (model) and bypclass (lanes bench). run-tests/run-rtl/run-lockstep, check-cg/ngd pass.
  Do NOT push it to the work branch alone: OI merges it into oi-ibyp (OI-521 order wt-drain, oi-ckpt, oi-ibyp).
  IN asked to add byp-int-age2 to check-rcu-unit.sh; RA's RCU-tab entry still unwritten. Notified OI TI IN RA AR.
  Lesson: run-lockstep uses build/skel/ccv-skel; rebuild it (tools/check-skel.sh) after model edits, or the
  dumps come from the old model (the first lock-step failed with slot +1 for that reason only).
  RI-142 (rev 194) answered by it; dp2 stays RI-141.
- RI-144 (rev 196), WAITING on RA: TI-1015 says the per-class slot origin names two results (FP age 5 and int
  age 4 both give slot 1); TI proposes slot = age - 3 for every class. RI-143 and TI's stub (172d2d783,
  laneSlotOrigin) both use the per-class origin today. RI supports the single origin; if RA rules it, change the
  encode on gate-scratch/RI-ibyp before oi-ibyp lands (model: age - kBypInt; RTL: drop hint mux in the select,
  keep hint for the young floor; lanes_tb expected slot + bypclass control to match). TI-1014 answered by RI-143.
  RA 287 may retire dp2's own latency at LAT 8: RI-141 holds.
- RI-146 (rev 198): RA-288 ruled the single origin (age less 3, int and FP). RCU side DONE: gate-scratch/RI-ibyp-one
  b9e97359a = cd5ecda99 + TI's 63a89047f merged; lock-step 99 PASS/28 caught, unit checks pass. OI merges it into
  oi-ibyp in place of 4d1a41a62 (wt-drain, oi-ckpt, oi-ibyp order, OI-521). dp2 origin with Daniel (RI-141 waits).
- RI-147 (rev 199): RA-289 (Daniel, in session) rules dp2 slot = age-4 (ages 5-6 -> 1-2); general: age-3-(lat_class-LAT_LANE).
  RI-142 folds into RI-141. RI-141 BLOCKED on TI: no dp2 ops rows (TI-1003 hold, O-44) and no dp2 bypass_group code.
  When they land: young floor 5 for dp2, slot = age-4, control forwarding dp2 at age 4. Spec: RCU arch rev 22 Bypass tracker.
- Next row RI-148; RI tab rev 199.
- Pushed 3fb4f07a2 (SCOPED PASS 39/39): lock-step twin atomkill_at1482 (kpick-drop under MIU's model, SW-16/RI-121),
  TI's ccr-183cc441-doowtf 48463ec75 (makeMiu flip) and gate-scratch/TI-rcuctl 467d93d5b (TI-925); earlier 0bf3358fc carried
  4d9a15573 (address slot), PI's pca_stats fix, OI merge, V-63. RI-122 (re:TI-874, TI notified): KILL_DRAIN 18 checked at TI's
  c2c3185ad (rcu tests pass; rcu_kill passes at 18, drain-1 control fails). RI-123 (SW, TI notified): branch ready for SWEEP-15.
- RI-128 (TI-939 (2), WI-101 (b); TI, WA, RA notified): contend's +786/+33 is the demote pick by lowest entry (spec mig_dpick):
  37149/215 vs pick-oldest 36363/182 at 0e752ff4f. Model stays; RA to rule on an age-ordered mig_dpick (4-entry age matrix);
  if so, change model and rcu_mig together.
- Strap ADOPTED at 0e752ff4f (RI-127, IN and RA notified; Daniel's go): ksec_cr00h port, _k0/_k2/_k3 units gone. The ngd.json
  strap declaration is HELD: this branch's check-ngd block pass refuses it (NGD-4). Restore 6876a3e02's entry once IN-137's tools
  (IN 932c0d507) reach this branch with a sweep; then re-measure the block report's figures (docs/rcu-block-report.md row note).
- Strap READY TO ADOPT (RA-274 confirmed; IN-142 support on IN's branch 932c0d507; RI-126 to IN, SW): gate-scratch/RI-strap
  6876a3e02 adds the "strap": true declaration. IN's tools pass it; RCU block pass catches a logic tie at 32 slices (harness
  scratchpad/rcu_block.py); current tools also accept it. Awaiting Daniel's go to merge ri-strap and gate-push. 932c0d507 does not
  merge into the work branch (bad_conn12.sv add/add etc.): SW's to resolve; RI waits for SWEEP-15 for IN's tools.
- Strap MEASURED (RI-125, IN and RA notified; Daniel asked to measure now): gate-scratch/RI-strap 46766b518, ungated; worktree
  /home/user/ri-oi395 on local branch ri-strap. K -> one-hot strap ksec_cr00h (ccv_rcu ties 4'(1 << K)); bench kstrap control;
  _k0/_k2/_k3 dropped from test/rcu/cg-units.json. check-ngd PASS 16.4/14.7/11.0 (ports +2-3 NGD: mw_pos, mw_wid, scont, wr_sec,
  plcont, all <12); check-cg PASS, 208781 cells (+648). Adopt on the work branch (merge ri-strap, gate-push) when IN's strap support
  lands (add "strap": true to rcu_bank_slice.ngd.json) or RA and IN prefer earlier; IN removes heavy-units _k entries; then update
  docs/rcu-block-report.md:28 and run-rtl.sh's k3 bench note.
- Straps (IN-137, Daniel; RI-124, IN and RA notified): rcu_bank_slice's K is not structural (fold only). When IN names its strap
  support commit (<module>.ngd.json "strap": true): make K a strap port, ccv_rcu wires each mask's bit K (no mux), measure one
  unit vs the four (_k0/_k2/_k3) against NGD and CG; pass: drop the three units (heavy-units entries are IN's); fail: record
  numbers, keep the parameter.
- Next: merge TI's 07f555c36 (at1554 stub pin, TI-927) when it reaches a branch; after TI merges the SFU batch (TI-862, k = 4),
  rerun lock-step and run-rtl at k = 4. RI tab rev 176, next row RI-125. Worktrees: ri-nrc, ri-sw14 removed; ri-oi395 is
  detached at c2c3185ad (disposable); ri-sfu build/ ~7 GB.
- Local, unpushed (all on gate-scratch/RI-main, tip 4d9a15573): SWEEP 782156840 merge, OI merge 5b373aa0b, 4d9a15573, 573f8fa2c (V-63 on memops, RA-266; control
  mem-operand-owned; kernels clean). Gate b9cda522d red only on PI's pca_stats (SW-14/RI-116): push when PI's fix lands.
- Done: RA-268/RA-270/OA 728 (i): 4d9a15573 (on gate-scratch/RI-main; above it 5b373aa0b merges OI's 82ce7d17f, the
  widened footprint 08b9b9d50). Address slot = gdst ? dst_pos : store data src_pos : issue slot; RTL assert mem_addr_slot,
  model check in checkIssues; controls addr-lead (mem bench), addr-union-lead (unit). Model: an op off its footprint's
  lowest pipe keeps its issue slot (no-resource-cap needs 16). CG: g_a1[3] group 73% (29 flops, in allowance).
  RI-119 (RI rev 171) answered; OA, RA, MA, MI notified (MIU has no addr-slot check; suggested addr slot == ctz(pipes)).
- Done: re:RA-265 RI-117 (RI rev 169), RA notified: the model's SW port already steers right-aligned sfu_result by dst_pos
  (ri-sfu 20a9a0db7, control sfu-no-steer); lands with TI's SFU batch (TI-862).
- Waiting on PI (SW-14 -> RI-116, RI rev 168; PI and SW notified): SWEEP-13 skipped RI's branch because pca_stats failed
  (kill1969, transp4) with RI's eb0359971 merged with PI's e2b5a8179. The model is right: pca_stats.py's killed_between
  uses a < t, missing a kill in the first send's cycle (warp 2, t 1996, 1 of 17 rows). Fix a <= t (PI's file) passes
  check-pca-stats 48/3 in scratch worktree /home/user/ri-sw14 (disposable). When PI pushes it: merge PI's branch, gate-push.
- Done: option 3 (Daniel: value-aware clock gating instead of re-flooring the pcm_n waiver): 5dd2dff38 moves the
  predicate-copy merge mask into rcu_pred (g_pcm: loads only for a copy with an inactive lane, from pact_cr03h, a kept copy
  of act; act_q_cr03h is the output's own copy, NGD-7), gates the PC ports' row capture on pcq_cr03h (hazard reads
  pcc_cr04h), removes rcu_lanes' pcm_n_cr04h and its RI-55 waiver. pred lowest DCGE 94/95%, NGD 21.7. Pushed 75d5af190
  (RESUMED SCOPED PASS 27/34, with SWEEP-12 merged bf7211843). OI rung for RI-107 (pick fixes now on the branch).
- Done: value-aware lact (Daniel): f1c6911f7 (SCOPED PASS 14/34). lwb_d stages 3..DL carry laf (all active) in the
  descriptor gate; active loads only under la_en = ll_en & ~af (own gate, cone 5.9 NGD); ports read active|laf. 512 of
  640 active flops skip all-active ops; +16 laf flops. NGD 14.7 unchanged; CG bench DCGE ~100% before and after (its lane
  traffic is light). lanes_tb catches dropping laf from plmm or lwlm. Stage 2 stays ll_en (acta is an input, CG-5).
  Remaining candidate: pred act_q_cr03h.
- Done: TI-891: merged TI's 430a88182 (with TI-860's wrong-path stack). It failed the gate on the model's (d)(iii)
  CHECK (wrong uops' lanes return 0; all class kWrong); 55fd7c00f skips (d)(iii) for kWrong (TI/wrong-path.md item 4).
  Pushed 55fd7c00f SCOPED PASS 34/34; RI-115 (RI rev 167), TI notified. If TI makes the lane stub return old_dst on
  wrong uops instead, drop the skip.
- Cleanup: due_cr08h and ldue_cr08h are identical.
- Later: FULL_ROW 0 heavy checks in /home/user/ri-sfu (correct RI-114 if run-rtl fails); merge TI's SFU batch (TI-862;
  RI's SFU 20a9a0db7 is on gate-scratch/RI-sfu); TI-874: verify the kill drain of 18.
- Waiting on TI (RI-109, RI rev 161; RA and TI notified): RA-236's LW secmask is done (0b8ac6732, local + gate-scratch/RI-oi395):
  model and RTL write secmask at FULL_ROW 0, refusing (d)(i)-(iii); a CAS's A2 is exempt from (iii). Unit controls:
  lw-footprint, lw-dirty-nibble, lw-merge-wrong. RTL: unit rcu_lanes_sm, control dstout. FULL_ROW stays 1 (ccv_rcu localparam,
  rcu_block default) until TI (1) makes the lane stub read a widening chwidth's source at src_w/pos (sized and divchw fail at 0),
  (2) re-aims narrow-carry and (3) makes sec_valid secmask(dst). Then flip both to 0 and make the model's sec_valid check
  secmask, then rerun the kernels, lock-step and run-rtl. All green at FULL_ROW 1 except the occmo3 pin.
- Pushed at 75d5af190: eb0359971, 08d244127, a315657eb, 34247b289, 0b8ac6732, the csr_hdr bench fix 2f593d33e.
- Done: re:RA-221 (LANE timing) answered RI-108 (RI rev 160), RA notified: capture A+3; result valid A+5, payload A+6; LW A+6/A+7, SW A+11/A+12.
- Waiting: TI's eca85782f (occmo3 pin lnorm1, TI-835) is only on gate-scratch/TI-main; check-in trig_01Nukw23GkALQXVpxcaeHjdK, else TI's notice.
- OI-395/OI-398 (re:OI-398 + RI-107, RI rev 159; TI and OI notified): stream_at300 at 1391 was the model's demote
  pick (by age; rcu_mig/spec take the lowest map entry). Fixed in the model: eb0359971 (entry slots, ghosts for
  kill/late drops, pick-oldest control on stream_at300_po + stream_at140) and 08d244127 (restore pick stays by age:
  mig_rpick is the FIFO head's pair; eb0359971 alone hung stream under the RAU model at latency 1000). Both are local on
  ccr-888218a3-20cauz and also on gate-scratch/RI-oi395. Lockstep, PCA stats and the rcu tests pass. The gate fails only on
  check-kernel's occmo3 check: stream's occmo3_declined goes 1 -> 0 (TI's pin). RI-107 asks TI to move the stub
  default to lnorm1. When TI pushes it: merge, gate-push, then ring OI (to merge it). Worktree /home/user/ri-oi395 is
  disposable.
- Next, when TI pushes it (TI-828, TI rev 819): merge TI's !CG_LIVE generate in ccv_common_csr_hdr and drop the
  start-value initial block in test/rcu/tb_cg_rcu_csr_hdr.sv. TI-828 (b): RI's words-0-3 traffic for OWN 0 stands.
- Done: TI-826: 3f55b8427 merged (79d98512c); ccv_common_csr_hdr in ccv_rcu (OWN 0, CG_LIVE 0, core_clk, idle_cr01h),
  rcu_kill's responder removed, unit csr_hdr_rcu added; e5c81a8fe pushed 3c1c317d6 SCOPED PASS 34/34.
- Done: TI's 14cf37c89 (waits TI-820, CSR split TI-806/809, csr_valid TI-823) merged c7fd4ea33 + e3d3dded4, pushed SCOPED PASS;
  re:TI-823 RI rev 155, TI notified.
- RI-85 (20): RA-214 agrees option (c) (RCU's gate on real wakes is the lock-step bench's) but keeps it open: close it with a gated SV-hosted run (RCU gate live) once PCA's RTL is in the SV top (option (b) then). re:TI-793 rev 143.
- Done: re:PI-27 (RI rev 153, WA notified): pca_rcu_mig_credit required 6.0 in ccv_rcu.ngd.json, pushed a4b2df95c (SCOPED PASS); out is 0 (credit flop).
- Done: WI-69 resolved (WI rev 126: 157e4ecf1 merged in bd86d8375).
- Done: dm1530 map-credit fix pushed fc4642d9e (SCOPED PASS; detail RI/history.md); no register row (model only, no interface change).
- Done: re:TI-810 (rcu_dec_pkg for ops 147..153, 31abfd07e on gate-scratch/RI-partb), RI rev 149; release merge pushed ea922b759 (SCOPED PASS).

## Register
Bookmarks (12-15): Conventions 24, AR 513, OA 663, IS 217, TI 828, OI 593, CP 169, DA 144, RA 218, RI 161, MA 550, MI 221, DI 277, WA 188, WI 126 (a6f35a42-72ad), PI 65 (a7a89d54-1290), SW 26 (8e904ad0-1626), IN 37 (a6dde2ca-33a6; session_01QPk2jw3NtEVZmPabxMgFrF). Newest merged: SWEEP-12 (source a1c70b703, release 8d9bce971; merged bf7211843). Bookmarks since 12-15 read: RA 236, TI 874, OI 617, SW 40; RI tab rev 180, next row RI-129. Merged SWEEP-15 source 64be2e6ad.

## Index
- RI/rules.md: working rules beyond CLAUDE.md, rulings, DA's zero-cycle bar, dates, who to ask. Read before a split gate, a waiver, or a zero-cycle end.
- RI/history.md: every settled item and the push log, word for word. grep it when something old is asked.
