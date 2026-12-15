# OI handoff (OOE model and RTL)

Trimmed 12-12 (Sat). The old 168 kB file is in git history (last commit touching
.claude/handoff/OI.md before this one) and in $S/OI-old-1212.md.
S=/tmp/claude-0/-home-user/f45e5bc5-a4af-595e-a4dd-e1d6ad6f715c/scratchpad

## Now (most urgent first)
-5. Split push retry: first gate on cd2ed3a3d red only on ooe_go NGD-3 run_cq01h now meeting the rule;
   entry removed (2491b2f74). gate-push job-gate-push-20261215-104649-13236. On green: send $S/oi383.json
   (already updated: sched caps settled by OA 667/IN 18eb991e5, TI-808 answered as item (8)).
-3.5 TI-808 (PF-63/64/65 part A, TI 2d8d7acc1 on ccr-183cc441-doowtf): OOE side is OI's: ccv_ooe_syu_bar
   bar_kind 3 bits (4 nanowait w/ wait_count overlay, 5 mwait w/ mwait_bound overlay), ccv_ooe_rau_status
   gains waiting (last). Model + RTL, after the oa655 merge (priority: top, ratchet, then this).
-4. SPLIT PUSH (the merged push went red): oi-ti786a (wt-ti786a) = ea87f65c5 (ti786 side: SWEEP-8, IN 0cc67f544,
   ooe_go caps 66e455fe2, step-back) + restore-rot hook moved to go_tb only (ooeTestRestoreRotHookedWith)
   + check-ooe-unit 103 controls (due-epoch-lost, pc-kept-lost-rst). Locally: ooe_unit, ooe_rtl, skel pass;
   MA-62 kill at 1940 still catches here. Gate-push it scoped (IN-18 rule).
   oi-ti786 (wt-ti786, ad223e111) keeps the oa655 merge, red on job-gate-push-20261215-023154-644
   (log verify-ad223e111-20261215-0231.d): uncommitted fixes there (control count 104 with free1, restore-rot
   hook, kill pin 1960: rs_free_lag moves it). Still to fix before it can push (task: oa655 merge):
   ren2 fill_cq02h 16+19.8=35.8 (payload build incl. pc+len incrementer from the fill; needs a pipeline
   change: ask OA); ren2 gname/gold/src 13+14.5..14.8 (ren1n helper depth unknown; budget or cut);
   rename cn/cy/fin 13+14.1 (senders ooe_rs cn_o/cy_o = ce_oc&~prod_oc, wake fin = fio flop: set both sides
   ~2.0/0.0, OI's); rename NGD-4 stale fpm/fpr budgets (drop); decq enq_v 5+20.0 (OA's budget);
   ren2 NGD-7 e_m->fl_palloc, e_r->fl_mem (copy regs); sched busy 25.82>25.8, wake 26.54>26.5 (ask OA/DA+IN);
   CG-1 ren2 s3_cq03h if/else (own always_ff), rename fq enable expr (name it); CG-3 ooe_rs miu_en 74%,
   pk_en idle 50%, ps_en 48%, sqfo_en 63%, vl_en idle 0%, lt_en 6%; rename fq 72%, pxn 11/23%, ur_en 75%;
   rcu_ls stream_at300 diverges (RI-87 ue rows) on the merge, not looked at. mrgm logs /root/ccv-logs/mrgm-*.
   OI-382 ($S/oi382.json) drafted, unsent: revise (split push) and send after the push.
-3. (SUPERSEDED by -4) GATE-PUSH RAN RED: job-gate-push-20261215-023154-644 (wt-ti786 71c50f11b = SWEEP-8 86671343e +
   IN 0cc67f544 + oi-oa655 (ooe_rs c5f5a08d2, sched SC 2) + sched interim caps). gate-wait bg b6qfvgmuo.
   Merge notes: declare-ratchet intersection (empty); ngd-ratchet dcu_rarb took SWEEP-8's; cg-build decq PF 131.
   After green: commit handoff in wt-ti786 (not before: gate reads it). IN-38 (SWEEP-8): daily register
   sweep task trig_01RHTzEomNoTP7mgfQxaNkmm DELETED (DA approved); SW's register route rings OI now. Was: PUSH BLOCKED ON IN (OI-379). IN re:OI-379/IN-44 (IN rev 37): neither (a) nor (b); DI's push converts
   dcu_bord/dcu_wb, IN drops the flag after merging DI's and OI's branches; HOLD caps until IN rings.
   OA-662 accepted grp_dep 8.0 (OI-380); push after IN. Was: (OI-379, rev 575, IN rung). IN-42: merge IN's branch (origin/ccr-3b6f25a5-rzr9cy,
   30ef5ac3f, has 8208b7a04 baselines) then push caps. Merging it into oi-ti786 goes lint-red: CCV-L31
   (2e7bb0618) on DI's dcu_bord 17 + dcu_wb 14, and the declare ratchet empties (intersection of both
   shrinks) so L30 wants --allow-use-before-declare out of tools/ccv_slang.py. Aborted. Asked IN: (a) IN
   fixes, or (b) OI applies tools/split-decl-init.py + drops flag. On IN's answer: merge into oi-ti786
   (66e455fe2) AND oi-oa655 (c5f5a08d2), add sched interim caps to oi-oa655's ratchet (block 27.4, wake
   26.5, busy 25.8; drop now-stale entries), lint, gate-push each (scoped, IN-18 rule).
   ooe_rs DONE (OI-380, rev 576, OA rung): c5f5a08d2 = stage-2 three parallel sums + GL 4/GC 8;
   grp_dep arrival 8.0 (rendep/rename required 8.0; OA said 8.85, asked if 8.0 ok). ff 26.6, no NGD-3/7,
   flow ooe_rs entries removed; CG rc 0; run-rtl PASS. TI-793 notice (REWIND schema) unread.
-2. OA 657 BUILT: $S/wt-oa650 oi-oa655 cfa8051ee (pick split: gsm/psm registered per m, req picks m;
   OR-encoded gnt index; pick_split assert + rank control). run-rtl PASS. rs ff 26.2 [27.05], req 23.7 ok,
   grp_dep 26.0 [25.85], sqf 26.2 [25] (late-count popcount / emp_nx, not the pick); 28013 flops, CG rc 0.
   OI-378 (rev 574) to OA, notified. Await OA on sqf/grp_dep options (a) budget (b) registered lf (c) emp mux.
-1. OA-655 BUILT: $S/wt-oa650 branch oi-oa655 949e65deb (OI-366 base + OA 650 pick + SC 2 select
   copies, ready copy inverted rdkn; select_copies assert + trio copy-drift control). run-rtl PASS.
   sched over only: block 27.4, wake 26.5, busy 25.8 new; rs ff 29.6, req 34.1, grp_dep 26.0, sqf 26.2.
   SC 4 no better. OI-377 (rev 573) to OA, notified. Await OA/DA. Never push until ruled.
   OA-656: ti786 push waits on DA's ooe_go caps (hv 29.2, px 28.6, take 21.3, unmet_g 25.6, unmet_p 25.9).
0. OI-374 (rev 570, OA 654 (C)) and OI-375 (rev 571, OA 651 measured) sent; OA notified. Await OA.
   (C) built on local oi-gorot 95dff8291 (ooe_go_rot child; ooe_go worse: recommend (A) in-place caps).
   oi-ti786 push waits on OA/DA (A). wt-oa640: 98e1846e9 rs_tb RS_CHECK guard (check-cg bench build);
   run-rtl stale-vel still caught. Possible: name the rqg enable (sched CG-1) and velf (rs CG-1/CG-2 8.1).
   OA 650 measured (wt-oa650 1178e2d8f = bench fix cherry-picked): rs ff 28.9, req_cq01h 34.1 into the
   registered pick; rename ff 23.1; CG rc 0. OI-376 (rev 572) to OA, notified. Await OA on 374/375/376.
1. pf55 DONE (pushed ecd7fe9bf). Was: first gate red only on check-ngd "dcu_rarb NGD-3 aslot_cc05h
   now meets the rule"; dropped in ecd7fe9bf; gate-push relaunched: job-gate-push-20261212-182150-9586.
   Then IN rows: check-ooe-unit list 98->101; IN-25 after depth.sh. Then ti786 push, then measure OA 651/650.
2a. OA 650 RTL benches all PASS at fb848f59f (rencred events fix 76f01c413, map seeds ce71ea69d,
   rename_tb live conf). OA 651 built cff58b68f (wt-oa640), run-rtl PASS; OA 650 built f20c519f9 ($S/wt-oa650, oi-oa650-wip):
   model PASS (free1 caught; cogrant/N-b controls pin rs_free_lag 0); run-rtl in flight (oa650rtl). Then
   measure both after the pf55 gate ($S/rqg2-meas.sh), report to OA (feedback edits: sched gmask loop,
   rename pool_en cone fqv).
2. oa640 ($S/wt-oa640, oi-oa640-wip): L1 done (9ea60ed10, a182b22d2). OA 646 (b): 7349580b5 (rs below()
   Kogge-Stone; sched g_fcp: fcpk_cq04h one reg per 8 RCU entries, feedback.json + trio no-force updated),
   f431fd326 (rs row clears via slots()), 3bae81c85 (rs slot_o inverted copy tso_n, NGD-7 tq gone).
   Full run-rtl PASS (controls caught), rs bench PASS, cg rc 0 rs+sched. NGD now: rs ff 29.9 (cap 27.05),
   grp_dep 26.0 (25.85), sqf 27.2; sched ff 27.0 ok, NGD-3 res 30.9/cidx 28.4/siss 28.4/sslot 28.7 over caps,
   vel 28.5 (target 25); select in-out 27.7 (target 26.7). OI-366 (rev 562) to OA, notified: asks
   direction: (A) registered rs pick (+1 free-to-allocate, rs_free_lag, RH prices) or DA budget;
   (B) select request copies / registered request. Do not push oa640 until under caps. Await OA.
   OA 649 (B) built: a59ef595c (rqg registered request, rqg_eq + drop-grant control caught with
   +verilator+error+limit+100). Select in-out 25.6 ok, but sched paths end at rqg: vel 29.8, res 31.9,
   cidx/siss 30.0, sslot 29.7, ff 28.2; +62 flops, CG-3 66%. OI-368 (rev 564) to OA, notified:
   options (1) gmask flop instead of grant in D, (2) register vel via rs vel_n, (3) budgets. Await OA.
   OA 649 (A): await RH's table; (ii) <=0.2% -> build rs_free_lag RTL + model assert + control.
   OA-648: L1 reprice (lag 1 vs 0, def+half) with RH on gate-scratch/OI 04aee8be3 (OI-367, rev 563);
   working-branch push waits for the price too. Note: model already has an rs_free_lag knob.
3. OI-363 written (rev 559) to OA, notified: (c) rename 23.8 carry-select, ren2 24.3, Rename flops
   2314; L1 priced; (b) sched 28.1 over caps -> asked budgets/direction. Await OA.
   Merged-tree numbers came from $S/wt-mb (oi-merged-b = pf55 + SWEEP-7 + oa640 + rau fix).
5. Then pieces (f), (i), (h), (j), (l), (m), (k), (e); then the ratchet.
6. OI-354 remaining; OA 640/641 BLOCKED on atomics in OOE RTL as a whole.
   Bookmarks: OA 663, IN 37, TI 784, AR 513, MA 550, DA 144, RA 214, MI 221, DI 271, WA 167, OI 576, WI 117, RI 143, SW 26, PI 50.
   Next OI id OI-382. OI tab rev 577.
8. OA 652 = OI-371 option (b), BUILT in $S/wt-ti786 (oi-ti786): 0ff3c04c2 + b894516dd + b24b4c9b9.
   Model: restore branch steps rr_rename_ back when share_reg_ nonzero (inject_no_rr_stepback control,
   settable by CCV_OOE_CONFIG); case testRestoreRotation (+control caught), also in go_tb's directed list.
   RTL ooe_go: rbusy_cq02h flop, sb_cq02h = first restore cycle & he nonzero -> prio* rotate back, dr held.
   go_tb 400 seeds PASS (stepbacks 4, 0 mismatches); no-stepback control 167 mismatches, all controls caught.
   Model suite PASS. RH PRICED (b24b4c9b9, 73 kernels): +0.000% def and half, 0 changed, 0 violations
   (restores on 4 kernels def / 3 half; skel doesn't print the step-back counter). TODO after the pf55
   gate: check-ngd + check-cg --unit ooe_go (caps pl 27.3, ha 28.1); then OI-372 to OA with price + NGD/CG.
   OA-653 signed it; c9343941e adds coverage event restore_stepback (block hits it). Measured on scratch
   $S/wt-sbcov (oi-sbcov, never push): streamw32 PF on 28/32 clean (control CHECK OI-80), provswap 1.
   OI-372 (rev 568) to TI, notified: declare bin + check-kernel rows.
   22909e19f: dr back under rotation gate (CG clean). NGD over ratchet (ABC noise, fits paths): hv 29.2,
   px 28.6, take 21.3, unmet_g 25.6, unmet_p 25.9. OI-373 (rev 569) to OA, notified: (A) caps / (B) fits
   rework. PUSH of ti786 WAITS on the ruling (+ DA if caps). pf55 PUSHED ecd7fe9bf (SCOPED PASS).
   streamw32 CHECK stays known-open until it lands.
7. OI-369 (rev 565, answers TI-786): DONE locally e9457018d ($S/wt-ti786, oi-ti786 off 73244d3fc;
   model PASS, both controls caught; the due-epoch control is caught by the case's epoch compare,
   not a model check: say so when it is pushed). Was: add ooe_test directed cases (a) due-epoch-lost home (mispredict
   due + demote before branch retires; squash.due_epoch_taken; control caught), (b) pcKept restore side
   (drained.pc_kept_restore, pc-kept-lost on it). Model-only; ride the next push.

## Working rules
- User is DA (Daniel). Continue OOE RTL until blocked; ask only at key decisions. Long perf runs
  -> RH (session_01QPk2jvfKM1V5rRfip8FC86). OA owns microarchitecture and budgets; DA waivers.
  Approvals in force: interim waivers ooe_rob_w CG; interim NGD caps ooe_go (pl 27.3, ha 28.1).
- PUSH (IN-18): commit in the worktree, then from it, output redirected, `< /dev/null`:
  `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-57eff422-5tdecg tools/gate-push.sh` (SCOPED; no --full).
  Exit 5 -> `tools/gate-wait.sh <job log> 2>&1 | tail -6` run_in_background, timeout 7200000;
  "waiting" -> rerun; exit 4 -> relaunch with CCV_RESUME=1; red -> gate-summary.py / gate-triage.
  Never regen + bare verify.sh; never verify.sh --changed by hand; never push manually or red;
  no PRs. gate-push refuses unless the branch carries one of the last 2 releases' source trees.
  `git merge origin/release` is refused (unrelated histories): never merge release.
- One gate or heavy job (check-ngd, check-cg, depth.sh) at a time; light benches beside it OK,
  never two runs sharing a build dir. Never edit a worktree a gate/bg-run reads.
  bg-run: `cd /home/user/custom-cuda-core && tools/bg-run.sh <name> <script> < /dev/null`
  (chmod +x; log /root/ccv-logs/<name>.log ends CCV-JOB-EXIT n). Waits: timeout 110 bash -c
  'until grep -q X log; do sleep 5; done' in a for loop. Never pgrep/pkill -f; never TaskStop
  bg-run or gate-wait.
- NGD tracing: $S/ngdpath.py <build/ngd/u_<unit>/map.blif> rr | in:<port>; DETAIL='<flop>' per
  gate; units kept with CCV_KEEP_UNIT_BUILD=1 (scripts $S/ngdp.sh family). A kept copy register
  with the same D and reset is merged back: invert it or change its reset.
- Ownership: TI schema/params/rtl/top/common/clk/macro, generators, check-kernel/skel/sv-hosted;
  IN rest of tools/ (verify, check-cg/ngd, heavy-units, lint, gate tools); OI sim/ooe, rtl/ooe,
  test/ooe. Schema change = TI row; gate request = IN row. ccv_ooe.tp.txt only shrinks. Ratchets
  and caps only fall. Never weaken a negative control.
- Handoff: edit only this mirror (custom-cuda-core), cp to a worktree to commit; never commit in
  /home/user/custom-cuda-core. No dates on rows or handoff items. Commits end with
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com> and the Claude-Session line; no model
  ids pushed. Run `python3 tools/lint-rtl.py -q` before any gate-push.
- Register: write only the OI tab: cells json [title, Re, summary ending "Needs: X", details] ->
  `python3 $S/row.py f.json > payload.json` -> mcp__Claude_Docs__update ref node 384bc26c-cef6,
  container project JApHYjaUESeq8tsGMGXMU5, engine prose. Notice via notice.py compose, send_message
  priority later, only for an ask. OA session_01TbX2MyX6quhjarDR7J2bMR (tab 4c6a3151-83eb).

## Daily sweep (scheduled task trig_01RHTzEomNoTP7mgfQxaNkmm)
Read tabs since bookmarks (register-reader), answer OI Needs, merge the newest SWEEP-n source,
gate-push + gate-wait; `python3 tools/setup-session-home.py --check`; pings Friday, pong check
Saturday. 12-12 (Sat): Friday's 15 pongs all checked ok. Sweep 12-12 done: no SWEEP-8; settings check ok;
TI-785 notes OOE V-64 restore-allocate 6-8 > 5 under CCV_RAU_CONCURRENT (OA 605 (4)), not gated: later.

## Register bookmarks
OA 658, TI 779, AR 513, MA 542, DA 144, RA 213, MI 217, DI 258, WA 162, OI 574, WI 113, RI 141,
SW 26, IN 31, PI 44 (IN tab a6dde2ca-33a6). IN-35: tier the handoff at the first sweep after a
SWEEP-n carries f60e924bb. IN-38: delete the daily register task once a SWEEP row says the route runs.
