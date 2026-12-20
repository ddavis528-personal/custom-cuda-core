# OI handoff (OOE model and RTL)

Trimmed 12-12 (Sat). The old 168 kB file is in git history (last commit touching
.claude/handoff/OI.md before this one) and in $S/OI-old-1212.md.
S=/tmp/claude-0/-home-user/f45e5bc5-a4af-595e-a4dd-e1d6ad6f715c/scratchpad

## Now (most urgent first)
-61. OA 749 / MA 673 (MI-244 rule (a)): memop pipes=0xF for no-GPR-data memops (fence, ld.pred, st.pred, store reading none) at every base width, model (ooe_block.cpp ~691 maskOf path; today only inject_memop_pipes_wide sends it) + RTL; extend V-63 (pipes==0xF for no-data memop) + control sending narrow base footprint (must fail); data memops unchanged; report gate line in OI tab. After (h) push.
-60. PIECE (h) in $S/wt-cw (oi-cw; ea5d94844 step 1 committed, rest UNCOMMITTED). Top wired (rat cw/cwl -> rename cwl/cwd + ratmap cw; rob rwl/ret_wc/ret_wv -> rat; ratmap pk_* -> rat). Model cw_hold_lag 2 + cw_rename_gap assertion + cw-hold-0 control (testCwRenameGap; it frees its slots after). Fixes this round: ren2 e_q copy chwidth=0 (copy_rebuilt in rename_sec); rename_tb g_cw_hold0 decl moved; cw-release-kept = ooe_rat ctl_cwkeep (CCV_CHECK_RAT; both tb tops) since the MODEL ZEROES cw AT RELEASE (releaseSlot's fresh Slot); rat_tb runs ooeTestCwHooked and fails on kept-widths 0 (25 seeds: 260). cw15 (ooe-test + full run-rtl) RUNNING, log ~/ccv-logs/cw15.log, build/cw15-*.log. OI-470 (rev 658, id after m8yvbw8rqgz.1253304; next OI-471) asks OA to sign cw_hold_lag 2 + 5 feedback.json decls (draft $S/fb-draft.json, "by":"DRAFT"; real entries list only width_led/cw_pk_led under assert, cw_rename_gap in why). OA rung. After sign: write decls "by":"OA", lint 0, xloop clean, NGD/CG ooe_rat/rob_w/ren2/rename/ren1, commit, gate-push, report per OA 746 (e). cw_hold_lag price still owed (S1/cm32, RH or local skel run).
-59. OA 747 (hang at 2fbae874e): config is S1 4-warp oracle (key dd8dfe8b7da15e94), CCV_OOE_CONFIG=rs_late_lag=0, CCV_MLC_WARM=1, --cycles 6e6, first fire sim time 47261855; bad 09cb2abbe (ea87f65c5+2fbae874e), good 045c31d69 (+3bae81c85), RH's merges -X theirs. Model reading found no leak (rsHeld/rsAlloc both honour prev_free). Asked RH for first-fire dump (memop, RS per-class held state, per-slot rs_held/ROB head/stalls, cmd line) + good-end RS counts per 1e5; probe on gate-scratch/RH-exp. Then: conservation assertion + dropped-held-free control, fix with lags 1, cm128 rerun. RH DUMP IN: NOT RS starvation (RS not full, nothing held, stalls 0). 6 memops (slot0 rob0/3/4 loads, slot2 rob13 store + rob14/15 loads) sent to MIU ~4685300, no response 40.9k cyc; quiesced_at_end: 10 msgs memop_s0, 2 memop_s1 never credited. => lost MIU response / memop credit leak under rs_late_lag=0. Next: diff 2fbae874e vs 3bae81c85 for memop/issue path; RH's binary+out in RH container /root/ccv-logs/oi747/bad*. RH sending good-end RSLOG compare. Asked RH (a) rs_free_lag=0 (b) MIU-side state+addresses of the 12 uncredited msgs (c) CCV_MIU_IMPL=stub. OA 751 revises 747: check MIU handshake (MIU holds vs OOE drops answer in pick/kill cycle); MI in if MIU-side. RH (a): rs_free_lag=0 no hang; (c): stub IS the bad run (stub default at 2fbae874e) -> OOE/RCU side. MIU starts memop only on rcu_miu address (rob_tag key); 12 uncredited = address never came. Asked RH for per-tag log of ooe_rcu/ooe_miu/rcu_miu/replays around 4685290-340.
-58. OA 745 / OI-467 (rev 655, id m8yvbw8rqgz.1251910) + OI-468 (rev 656, id m8yvbw8rqgz.1252721; next OI-469): DA spotted that the cm128 2x crosses the MIU flip 024b0215a (12-18). 2f05a2424 (on ea87f65c5) = MIU stub by default; 6b8e27c6b = MI's model. RH told to compare like-for-like (CCV_MIU_IMPL=stub at tip vs 2f05a2424 default; tip default vs 2f05a2424 CCV_MIU_IMPL=model) on cm128, S1, cm32. Bisect only the surviving gap, with the same impl at both ends. The hang bisect (rs_late_lag=0) is unaffected (all pre-flip). Report to OA 745 when RH answers; S1 loss >0.2% goes to DA.
-57. RH (b) final: tip 6b8e27c6b default cm128 FINISHES 9,581,850 cyc (2f05a2424: 4.83M) = 1.98x slower, correct (check_failures 0). PERF redirect 168396, redirect_wait 21.9M, ckpt_full 443184, br_resolve_cycles 32.2M, st_ld_wait 2.69M. Two issues: (1) memop hang (rwn) at rs_late_lag=0 on oi-oa655 commits; round-2 bisect: fd9858022 bad, first bad in a182b22d2..fd9858022; (2) 2x slowdown at tip default (needs its own bisect after (1)).
-56. OI-464 (a): a9d5ce396 (tip-line merge of oi-oa655) BAD at rs_late_lag=0: response_within_n on u_ooe_miu_memop_s0 (memop hang). 2f05a2424 good. Regression is in oi-oa655 commits 9ea60ed..c5f5a08d2 (15: KS free prefix, registered RS pick, rs_free_lag, pick split, late count stages). RH bisecting as merges ea87f65c5+X, ~4 steps.
-55. DONE PUSHED 6edee53c4, OI-466 rang TI (next OI-467). TI-946 (TI rev 933): MONITOR flip (gate-scratch/TI-mon) held, RCU has no kind for serial 8. Chose (a): barNop returns true for kSerMonitor unless rs_miu (arm memop later issues to MIU). Unit PASS (monrep2). Gate-push from wt-barinit; then OI-466 answering TI-946 (ring TI, FYI OA).
-54. OI-464: tip cm128 default is SLOW not stuck (2e7 probe: 240k retired/1M cyc early, 360-480k later; ETA ~8.5-9M vs 4.83M at 2f05a2424; st_ld_wait 1.34M at 6M vs 771k). ~1.8x perf regression, not a hang. RH v3 bisect good=a9d5ce396 (first tip-line commit with 9ea60ed) bad=6b8e27c6b, rs_late_lag=0, 4 warps, good=finished in 6e6 + check_failures 0. RH 3e4 s rerun of the tip to finish. When bisect names it: price it and fix; OA 739 assertion+control come with the fix.
-53. DONE, PUSHED 45ef5ac6f; OI-465 (rev 653, id m8yvbw8rqgz.1250349, rang TI; next OI-466). OI-425 kind 6 MONITOR: model reports serial 8 at retire as kind 6 (id/phase 0), bar buffer place, bar.report.monitor; per-warp program-order check on ccv_ooe_syu_bar ("OI-425:", tid order, reset at launch); control monitor-reorder (OA 704; list 118). Unit PASS (monrep1). Gate-push from wt-barinit; then OI row closing OI-425 (no ring needed; FYI OA). Kernels cannot emit serial 8 until TI flips ops.json MONITOR.
-52. OI-464 (rev 652, id m8yvbw8rqgz.1249447, rang RH): RH says the stale-oracle reading was WRONG; a fresh oracle at the tip pin matches RA-230 past the init line. Tip 6b8e27c6b default arm diverges (order bad, L7 41 violations, rwn 0, no finish in 6e6). Gave RH go: first-parent bisect 2f05a2424..6b8e27c6b, default arm, LANE 7, 6e6 probe. The OA 739 fix waits on it. Next OI id OI-465. RH CORRECTION: tip shows no divergence (order=bad just means unfinished; check_failures 0). Only symptom: tip default unfinished in 6e6 (65% retired, rwn 0). Bisect had no good end. Told RH: (b) tip default at 2e7 with retired logged per 1e6 first; (a) bisect with rs_late_lag=0 only if the tip both0 arm also fails to finish; if both0 finishes, the cause is still the late hold, fix is mine. Record in OI-465. OI-462 DONE: all 6 tip arms unfinished in 6e6 (retired 1.67-1.74M of 2647908, rwn 0, check_failures 0; l7-default st_ld_wait 1341444). Tip both0 unfinished => RH bisecting (a) both0 L7 6e6 first-parent 2f05a2424..6b8e27c6b; I asked them to confirm the good end with both0 at 2f05a2424 first (OI-459 clean was rs_late_lag=0 alone). (b) 2e7 curve building. Logs RH ~/ccv-logs/oi462.
-51. OI-430/431 DONE: merged TI ccr-183cc441-doowtf (0a0f813b1, CCV_SFU_ISSUE_INTERVAL=1); model sfu_interval default = ccv::kSfuIssueInterval (CCV_OOE_CONFIG overrides). Unit PASS (sfuparam1). PUSHED afb9d6a93 (SCOPED PASS 39/39).
-50. TI-941 (TI rev 928): OI-457 closed, 6b8e27c6b + barinitf landed at 2d5465fd0 on ccr-183cc441-doowtf (SCOPED PASS; check-kernel barinitf fault=1 kill=1). Nothing owed.
-49. SA-30 WITHDRAWN (SA rev 67): OOE fills no arrive_count; OI-453 (1)(2) lapse. Nothing to do.
-48. OA 739 / OI-428: RH bisect -> first bad 9ea60ed10 (L1; interaction with ea87f65c5). 9ea60ed10 = (1) late hold + (2) squash-time cfnow/cf_fin counts a timed wake due now as final. At tip rs_free_lag 1 makes (1) redundant (OI-456 arm c == a). OI-459 (rev 647, rang RH): probe 2f05a2424 with rs_late_lag=0 + first-fire dump. Hangs => (2), else (1). RESULT (RH): rs_late_lag=0 at 2f05a2424 CLEAN 4831407 cyc (= pre-L1 timing) => cause is (1) the hold. OI-461 (rev 649, id m8yvbw8rqgz.1246147, rang RH): cm128 at tip 6b8e27c6b, arms default / rs_free_lag=0 / both 0. Suspect: a taker that does not see the hold (optb reinsert, atomic 3 entries, copies). Local repro: full-length LANE 8 cm128 oracle (no MAXSTEPS cap) + first-fire dump, after the gate. NOTE: RH hang runs (OI-428 bisect, 459, 461) were all at LANE 7 default, not 8. RH tip runs used a STALE oracle (1cad6fe9c pin): all arms diverge, rwn 0, inconclusive. OI-462 (rev 650, id m8yvbw8rqgz.1247604, rang RH): go, regen oracle at tip pin + 3 arms at LANE 7 AND 8 (6 runs, running). Next OI id OI-464. Then fix + late-count==late-entries assertion + dropped-free control (IN-131 permission: OA 739), fix changing L1 -> OA re-sign. Local repro needs a FULL cm128 oracle (hang1-4 used MAXSTEPS 2e6: too short).
-47a. OA 737 permitted control pxfer-narrow (fails model V-63 'MA 653:'): after the 7a54b3564 push lands, print it in testPxferWide, add to tools/check-ooe-unit.sh list, 116->117, cite OA 737; PUSHED 25c7bd6b9 (SCOPED PASS); OI-463 (rev 651, id m8yvbw8rqgz.1248580) rang OA. DONE; OA 743 (OA rev 744) accepted, OI-458 CLOSED.
-47b. RH OI-456: b-a pooled -1.04% (sd 1949, ~1.1 SE; launch -1.92%, restore -0.60%), d-a +0.08%; c == a (see -48). Above OA 735's 0.2% -> DA with S1; OI-460 (rev 648, id m8yvbw8rqgz.1245068) relayed to OA+WA (rung), asks 64 seeds/arm + S1 before DA. OA 740 (OA rev 741): NOT needed, OA 738 closed (both-off +0.08%, S1 priced, nothing to DA); RH on the hang (OI-459) instead. CLOSED. OI-459 id m8yvbw8rqgz.1243664. Next OI id OI-461, tab rev 648.
-47. OA 736 / MA 653 DONE in 7a54b3564 ($S/wt-barinit, branch oi-barinit, on origin 6b8e27c6b): ld.pred/st.pred hold all four MIU pipes. Model Core::isPxfer (memop: pred write w/o GPR, or pdata) -> memopFoot 0xF, V-63 "MA 653:" check, knob inject_pxfer_narrow (control NOT in list; hand run caught); ren2 px = mem && ((pwe && !gwe) || (xl[11] && !guard)) in the d==0 term (opcode decode via ccv_op_attr put fill at 30.6 NGD-3: dropped). Tests: pxferWide (ld.pred + st.pred, Op.pred_data), rename_tb sectioned runs it via ooeTestPxferPrePostWith; neg = home P1/P0, fp 2/F. ren2 NGD in-flop 15.0, CG ok, lint 0, xloop clean. Cost zero (nodata2). OI-458 (rev 646, id m8yvbw8rqgz.1241646) to OA+MA, both rung; asks OA permission for control pxfer-narrow (117, IN-131): if granted, add {"pxfer-narrow"...} as testPxferWide's printed control. Handoff now committed in wt-barinit (wt-ti808b is 1498 behind; its unpushed handoff commits are superseded). Gate-push from wt-barinit: see job log.
-46. OI-455 (rev 643, id m8yvbw8rqgz.1237364) answered TI-939 (1): contend at the tip, TI setup (bg-run contlag1, $S/contlag1.sh): default 37149/215 demotions, rs_free_lag=0 34226/207, rs_late_lag=0 37149, both 0 32965/216. OA 735 (OA rev 736) ruled: the lags stay signed; RH sweeps; above 0.2% mean goes to DA; WA rebases contend with the lags on. OI-456 (rev 644, id m8yvbw8rqgz.1239038) sponsors RH: 4 arms x 3 slot orders x 16 seeds, jitter 200. RH rung. When RH reports, relay to OA/WA; above 0.2% goes to DA with S1 figures.
-45. TI-938 (TI rev 925): OI-431 (a) landed, CCV_SFU_ISSUE_INTERVAL=1 (arch, no derive) at eb3baab51 on ccr-183cc441-doowtf (tip 59c1c45b9). Merge it when picking up OI-430/431 and use the param in the model.
-44. CLOSED: TI-940: the init-released wait is recorded under compiler pin f7c1a456 (af608e8da); OI-454 (1) was the old pin. OI-457 (rev 645, id m8yvbw8rqgz.1240544) withdrew it and told TI that 6b8e27c6b is on origin, so TI lands barinitf (gate-scratch/TI-barinitf 7b550fdef) itself. TI rung. Next OI push: merge eb3baab51 (and af608e8da if on TI line) for OI-430/431.
-43. SWEEP-15 (SW rev 60): release 36aa56a18, source 64be2e6ad, CI green. Merge 64be2e6ad (source, NOT origin/release) into the next worktree before its gate-push.
-42. DONE: OA 733 PUSHED 6b8e27c6b (with 64be2e6ad merged; RESUMED SCOPED PASS); OI-454 written (OA 733 done + TI kernel ask). Was: fdeb3578c in wt-barinit, gate-push job-gate-push-20261220-012101-800 (waiter bezjyc1f7). On pass: raise to TI that an F-BARRIER kernel with a bar.init is needed (OA 733 asks RAU bar-count-low to catch it). OI-453 (rev 641, id m8yvbw8rqgz.1233268; next OI-454) answered SA-30: model fills arrive_count (phase_mask[5:0], kind 0) after TI's overlay lands, with equality assert + off-by-one control; RTL bar-report path not built (ccv_ooe.sv:1713 tied 0). SA session session_01QPk2jvevmidPpWNa6941w1 (not in roster). SA rev 63: SA-30 ON HOLD (SYU R stage may count lanes itself; OI-453 (1)(2) may lapse; SA confirms after SI measures). Earlier SA rev 60 accepted OI-453: fill model after TI overlay; price the guarded-arrive corner when the RTL bar-report path is built, to OA first.
-41. OI-428 RH interim: first bad = a9d5ce396 (merge oi-oa655 into oi-ti786); suspects the 39 oi-oa655 commits 8af7c868a..c5f5a08d2 (RS late count 2 stages, rs_free_lag, KS free prefix, SC 2 copies, pick split, rs_late_lag, pay_cq02h). RH confirming ends, then bisects inside. Await.
-40. DONE: SI-12 pushed 5464609c1 (SCOPED PASS 39/39 after an ENOSPC resume); OA 710 (1) pushed 533f0be01. OI-452 written (rev 640, id m8yvbw8rqgz.1231814; next OI-453), rang OA (bar_fault for kind 7?) and SI. Next: kind 6 (OI-425, MONITOR). Disk: clear idle worktree build/ dirs before a gate (filled at 22 GB free).
Register: OI tab rev 645, last row OI-457 id m8yvbw8rqgz.1240544; OI-456 id m8yvbw8rqgz.1239038; OI-455 id m8yvbw8rqgz.1237364; OI-454 id m8yvbw8rqgz.1235201 (initover answer); OI-453 id m8yvbw8rqgz.1233268; OI-452 id m8yvbw8rqgz.1231814 (SI-12/TI-873/OA 710 answers); OI-451 id m8yvbw8rqgz.1230736 (re OA 732: existing checks cover OA 711 (1)-(3), no ask); OI-450 id m8yvbw8rqgz.1229380; OI-449 id m8yvbw8rqgz.1228261 (OA 721 report for OA 728 (iii)); OI-448 id m8yvbw8rqgz.1226417 (FA-37 answer: OA 714 model fix 9aa704b74 pushed; FI runs rokill under BTFN; rang FI by hand, FI not in roster). OI-446 = id m8yvbw8rqgz.1224648. Next OI-458. OA bookmark 736; earlier 733 (OA 731 closed RA 266; OA 732 accepted FA-30). OA bookmark 730 (OA 729: OA 721 holds, (iii) closed; OA 728: OI-448 accepted; open for RI/MI: lead control, banklose8 commit; RH price pending). FA bookmark 129, OA 728, TI 927, FI 59 (FI re:OI-447: 9aa704b74 rokill/rokilllane/atomkill clean nt+btfn, nothing asked).
-38. DONE: RA 266 + TI-918 + TI 37373e41e + ur_g waiver drop PUSHED 82ce7d17f (SCOPED PASS). OI-448 (rev 636, id m8yvbw8rqgz.1226417) written, rang OA/MA/RA/TI. RH asked to price 82ce7d17f vs 2d25a2d0d (S1 + worst kernel, full_rows=0, <=0.2%); await its report. Worktrees wt-ra266/wt-oh done (oi-onehot unused). RH interim: S1 161296 vs 161296 (0.000%, no kernel moves a cycle), cm32 2470227 both (0.000%), all clean; cm128 still running in both arms (2 h), RH sends its line. Then report in OI-450 or a row to OA (under 0.2%: OA closes). FINAL: S1/cm32 +0.000%; cm128 hangs in A too (2d25a2d0d: response_within_n flood, memop 10/10, st_ld_wait 2595177), so it is OI-428, not RA 266. RH bisecting 1cad6fe9c..2d25a2d0d on cm128: hang follows the SKEL (new skel+old oracle hangs, ooe_miu_memop_s1 response_within_n; old skel+new oracle clean 4831407); first-parent bisect, old oracle fixed, ~10 steps; await first bad commit. Report the price in OI-450 (OA closes; under 0.2%).
RULE (IN-131, Daniel): OOE control list (check-ooe-unit.sh list + count) changes only with OA's, AR's or Daniel's permission; IN's alone no longer suffices. Cite the permitting row in the commit: memop-data-foot = OA 722; parked-idle-hold = OA 711 (FA-30). IN bookmark rev 115.
-37. RA 266: see -38 (done; waiting on RH's price).
-36. OA 720 DONE: 2d25a2d0d pushed (RESUMED SCOPED PASS), OI-445 written.
-33d. SW notice (unverified sender, not in roster) named OA 710, TI-873, TI-880, TI-891. TI-891 is merged (430a88182 is in HEAD); TI-880 is FYI (noted in OI-450). OA 710 (2) and (3) were done in 15c3fb7bd; (1) explicit refusal: go_tb/ren1_tb/rename_tb count and print the refused rename_one_warp!=0 cores, and the ooe_core.h comment is updated (wt-ti873, uncommitted). TI-873: repro of syu_neverarrived (kernel.cfg from gate-scratch/TI-syu) in wt-ti873. ti873v1: syu_neverarrived CLEAN at 0a5b2cd4f (seed 1, OOE model, finished 1315 cycles, 0 violations): TI-873 no longer reproduces. ren1_tb build fixed (ccv::ooe::Config). ti873v2: 8 seeds clean (1315 cycles), run-rtl rc=0, lint 0. Committed 533f0be01 (OA 710 (1) refusal; TI kernel.cfg NOT committed, it is TI's). gate-push job-gate-push-20261219-153854-13486 RUNNING, waiter b8t84i3f9. On pass: answer TI-873 and OA 710 in OI-452.
-33c. FA-30 DONE: pushed 0a5b2cd4f (RESUMED SCOPED PASS; first try OOM-killed cc1plus on ooe_decq_pay_fill, then git proxy down after restart). OI-450 (rev 638, id m8yvbw8rqgz.1229380) written, rang TI and OA.
-35. PUSHED 4570baf19 (TI-862 (9) decode + OA 605 (4) V-64 from dequeue). OI-442 written (tab rev 630; next OI-443), rang TI + OA (SI not in roster). Owed: OA's answer on bench-side queue-wait check (rename_tb, rq_s_cq02h, control restore-late-start); lnorm1/transp4/contend with WI's RAU model; OI-424/425 kind 6/7 senders after TI's rows.
-34. (f) PUSHED 5a0d3bd4f. Next: FA-30 (wt-fa30, merge tip 4570baf19 first), OA 714 live control (wt-fi18), decq kill-path (OA 716).
-34-old. PIECE (f) COMMITTED in $S/wt-ti808: 65234a1b1 (f) + d7c35c35e merge of OA 714 model 9aa704b74 (conflict: kept OA 692 Redirect::kill + epochNotice(si,true), dropped dup field/back() write). OA 717 re-signed the 5 (by OA 2026-12-18), confirmed rq_cq02h removal; one-hot select rule (c): $onehot0 assert + two-bit break -> added rename ctl_fo2 / control front-two-hot (front_one_hot) in run-rtl. Real lint 0, xloop 40/0. NEXT: bg-run pfsign1 ($S/pfsign1.sh: regen, lint, xloop, run-rtl, unit, NGD/CG 8 units) after fa30all1 ends; then gate-push (IN-18) from wt-ti808. OA 717 holds while lint 0 + xloop clean.
-34c. SW route notice (rev 6): unanswered by OI: TI-862 (9) SchedAttr::decode bit 21 = serial[3] + codes 8 (monitor arm, bar_kind 6), 9 (barrier init, bar_kind 7, init_count phase_mask[9:0]) -> say when in, TI flips MONITOR/appends BAR_INIT (blocks SA's syu_* kernels; small model task, do next after (f)); OA 691 clock replica (waits TI-844); RA 253 FYI (SFU wake >= L-1; TI derives CCV_LAT_BYP_PEN_SFU) -> answer 'no OOE change' after checking wake; IN-83/IN-85 (IN tab a6dde2ca-33a6) not yet read.
-34a. IN-112 (cf08a4ce5, IN-compound): lint takes a CCV-L23 "table" entry's "onehot": {<reg>: {assert, control}} (OA 717 (c)). AFTER (f) pushes and IN's lint merges: add onehot for rename fo_cq02h (assert front_one_hot, control front-two-hot) only if it narrows a finding; any text change needs OA re-sign. No register answer needed.
-34b. OA 714 MODEL COMMITTED 9aa704b74 in $S/wt-oa714. OA 716: model may ride (f) push; RTL plan (a)-(d) confirmed, decq kill path its own piece before ooe_fet_decq_credit_* untie; slot->decq->slot decl OA signs on write; report flops/NGD. Live control: $S/wt-fi18 (oi-fi18 = 9aa704b74 + FI 239dbf44d merged, local scratch, never push): regen, build skel, run rokilllane CCV_FET_IMPL=model (must pass) and --break kill-credit-return (must fail); report in OI tab, ring OA+FI (FI by hand). Waits for fa30all1 to end (one heavy job). bg names: oa714k1-4, fa30all1.
-33a. FA-30 + OI-436/437 fold in $S/wt-fa30 (oi-fa30 from d216b4f90, UNCOMMITTED). fa30all1 done: regen ok; unit FAIL = parked-idle expectation (fixed in ooe_test.cpp, unverified); slot==model FAIL same test; decq fx-raw caught; rob fx-raw MISSED (fx_folds 0: no parked wait in rob_tb cores) -> FIXED unbuilt: ooeTestParkedIdleHookedWith (3 valid parked-idle cores) in ooe_test.cpp, rob_tb main calls it + fails "no final_exit fold checked" if 0; lint 34 = (f)'s L23 findings (wt-fa30 predates (f)), clear after merging (f). NEXT (after pfsign1): build rob_tb + unit tests in wt-fa30 (light run), then full fa30 run on top of (f) tip, commit, gate-push; ring TI (TI-884), close OI-436/437. Next OI id OI-442.
-33b. AFTER the (f) push: (1) OA 710 (OI-435): rename_one_warp 1/2 model-only: fix ooe_core.h rename_one_warp comment (says 'the RTL's go ... 1, or 2'), testSwap label forms 1,2 model-only, rename_tb.cpp:1314 exclusion comment. (Could ride the (f) commit if pfall2 is done before commit: comment/label only.) (2) FA-30 / OA 711 / TI-884: on a wait, all_waiting+final_exit = parked idle: no hold, held 0, timer started for serial 2/6/7; hold/held/serial tests (ooe_core.cpp ~4046, 5116, 5669, 5740) require !final_exit on a wait, timer start (~4066) takes serial 6/7 when marked, protocol-error flags per FA-30 (1), negative control. TI's side is ed57faffc on gate-scratch/TI-wait. Ring TI when built. EI-12: FYI only.
-33a. PROGRESS on OA 709 (uncommitted in wt-ti808 on 27d894503): (A) model done (restore_first/first_bind check, inject_restore_count_extra control; ooe_test --first-bind PASS). (B) controls each fire their assertion (ctlmap1/3/4): rbusy-late:rbusy_no_take, no-pk-byp:pks_not_read_written, restore-cand:restore_name (sec only), restore-rt:restore_no_rt (sec), rstl-drop:rstl_exact, no-pk-lead:pk_led, no-rsl-lead:rsl_led, rq-late:bench 'restore map request differs' (restore-kept trips the lead/lane checks first, not the rq-after-release one), ret-late:rat_restore_after_retire, read-at-write:read_not_written. All wired into test/ooe/run-rtl.sh pair loop. New CHECK-only ports ctl_rbl/nopb/rscd/rstd/rsrt/rqlt. Doc paragraph in docs/ooe-rtl-plan.md item 6 (parked restore). (E) rows OI-433/434/435 written (rev 624), rang OA. pfall2 (bg-run) = full run-rtl + unit tests + rename NGD/CG; then lint (lint-new10 vs lint-new.txt), commit, merge a1c70b703, gate-push. OI-428: hang4 (warm, LANE 8, 600k, my tip) did NOT hang (retired 228,840); next try RH's commit 1cad6fe9c. bg names used since: ctlmap2-4, pfall2.
-33. OA 709 (OA rev 710) SIGNED OI-432 with conditions; gate-push once all are in the commit, no further OA round. (A) V-30: (1) only frees already sent when the restore-allocate is decided count; (2) assertion: a restore's first bind never finds fewer allocatable names than need + control counting one free too many must fail; (3) model doc V-30 text says 'in flight'. (B) each CCV-L23 shape has assertion+control named in the commit: (i) rbusy_no_take (busy slot never granted a take) + control delaying rbusy a cycle; (ii) pks_not_read_written + control dropping the write-before-read hold; (iii) restore_name/restore_no_rt with no-tqa, restore-kept; (iv) read_not_written + existing control; (v) rstl_exact, pk_led/no-pk-lead, 'restore map request after release'/restore-kept, rat_restore_after_retire (OA 629). (D) restore_lag model default 0. (E) raise 3 rows (demote walk flush drops held decq heads; pred counter off by one after demote squash; testSwap one-warp go form), fix first two under OA signing. OOE doc: piece (f) paragraph. Was: Piece (f) DONE, waiting on OA's sign of OI-432 (rev 623, row m8yvbw8rqgz.1196588; rang OA). wt-ti808 tip 27d894503 (local only). pfall1: full run-rtl PASS; NGD rename 24.2/22.9/17.1, ratmap/slot/ren1n/ren1/top clean; CG clean. Next OI id OI-433. After OA signs: merge SWEEP-12 SOURCE a1c70b703 (SW rev 40; never origin/release), IN ccr-3b6f25a5-rzr9cy if still needed, TI's SFU param branch if rung (item -32); lint (expect = baseline); gate-push per IN-18. Never write OA's sig into feedback files before OA signs. Meanwhile: OI-428 LANE 8 hang repro (DA priority right after the push), TI-873.
-32. SFU param: TI-878 named CCV_SFU_ISSUE_INTERVAL (ccv::kSfuIssueInterval = CCV_SFU_LANES; 609d9e66c on gate-scratch/TI-sfu2). OI-431 (rev 622, rang TI): TI lands it alone on its branch, rings OI; then merge it and set ooe_core.h cfg sfu_interval default = ccv::kSfuIssueInterval (CCV_OOE_CONFIG still overrides), in the piece (f) gate-push; TI then flips LANES 4. Piece (f) sign row is now OI-432 (draft $S/oi428.md). wt-ti808 tip e6669e5a6 (piece (f) leads, rb lanes, one-hot rd1s/rp1s stored with zero-count bit inverted, fo one-hot slot match/fpk mux); pfmeas6 measuring; open NGD-2 q_gname 22.8>20.
-31. TI-873 (TI tab rev 861, Needs OI, a ruling): syu_neverarrived (CP barwait-unarrived; SYU stub d4723bc7a answers a wait no lane arrived at, at once) fails the model check "warp N holds 3 slots past its held wait, over r = 2 (TI-46 (b))" (ooe_block.cpp:942). TI asks: should the bound hold when the release comes the cycle after the hold, or should SYU answer later? Repro: gate-scratch/TI-syu cc0f6afd6, ccv-skel --kernel build/oracle/syu_neverarrived/oracle.jsonl. Leads: cred_rel_ is set at ooe_block.cpp:384 even when barRelease drops the release as stale (!bar_retired, ooe_core.cpp ~3959 "bar.release_dropped"), so FET gets its release credit while the hold stays; check the bar.release_dropped count in the repro. SA (SA tab rev 36, re:TI-873): the SYU model answers a held wait at R+5 + link stages, never sooner than the stub's next cycle; r = 2 must hold at that latency; a bound change is OA's call; SYU will not answer later to satisfy it. So the likely answer is an OOE model fix. Answer in the OI tab after the repro (after the piece (f) bench).
-30b. RA-260 (RA tab rev 238): LAT_LANE 7 re-vetted on paper (lane front end in A+2), pending DA; RA 230's LAT 8 row held; the hang fix keeps priority with LANE 8 as its regression test.
-30. DA ruling on OI-428 (recorded by MA, MA tab rev 595): LAT_LANE stays 7 pending LANE spec vetting; the LANE 8 hang must be fixed regardless and keeps priority (bisect, memop dump, A3 assertion, fix). Do it right after the piece (f) push.
-29. OA 707 (OA tab rev 708, Needs OI) on OI-428: add an OOE assertion on the atomic RS entry: per pass, A2 and A3 each granted within CCV_P_TIMEOUT_UOP of that pass's A1 completion (~30 cyc/pass, <=32 passes); the watchdog does NOT exempt atomic_hold_wait. At cm128 LANE 8 first fire, report whether the held line's atomic has A2 or A3 unissued. Suspects: A2 select starvation (no priority bit; OA adds one if so), A3 ready assuming lane lat 7, the a3 grant term. Do it with the OI-428 repro after the piece (f) push.
-28. MA (rev 593) on OI-428: MIU reads no lane latency; a memop held past CCV_P_TIMEOUT_MEMOP 40960 is likely an uncommitted store waiting on retirement = ROB stall symptom; if the aged message is a load, send MA its rob_tag+slot. OA 706 on OI-428: deadlock (watchdog/credits stay); suspects an A3 or A1 credit never returned at LANE 8; do stub-vs-model bisect first, and at first fire dump the slot's outstanding memops; DA's cost call waits for cm128. OI-428 written (rev 619, rang OA/MA/RA): RH's RA-230 LAT_LANE 8 price (S1 +0.84%, cm32 +2.06% -> DA) + cm128 HANG at LANE 8 (response_within_n ooe->miu memop, chk_credit.sv:391, B from t=2,986,365; C late). OI takes OOE side after piece (f) push: repro w/ RH binaries ~/ccv-logs/ra230 (RH container). RH keeps binaries until told. IN-63: merge IN branch ccr-3b6f25a5-rzr9cy (8ac3c9bbc, d57aac3c4: NGD-1 = min(map, map -r)) BEFORE the oa655 merge's gate; drop any OI ratchet entry the gate says now meets the rule. Piece (f) row will be OI-430 ($S/oi428.md draft). OI-429 (rev 620, rang RH): OI-426 closed, RH clears rh-sfu2, keeps ra230 artifacts until OI says. Next OI id OI-430; OI tab rev 620.
-27. PIECE (f) (OI-427, OA 705 signed spec). wt-ti808 oi-ti808: 061680f06 (piece (f)) + a33ef9090 (unit harness runs restoreCancel); ooertl1 PASS, oiunit3 PASS. UNCOMMITTED since (CG/NGD fixes): leads rsl_l (slot evo copy -> ratmap, rename) and pk_l (ratmap -> rename), controls no-rsl-lead (ratmap, rename_sec), no-pk-lead; ratmap_tb loads rsl a cycle after its lead (rsl_next); rename: rb_cq02h (rbusy_l flopped, = (rq_s&rdy)!=0) is the lane mux select (act's 1362-load net), rstl from keep copies (rq_o, ra_o, rdy_o, rgz_o, rpz_o; assert rstl_exact), rf_en = act || vt!=0 (CG-5 rel), asserts rb_is_ready, rb_lanes_alone, count_copies, count_reset_kept. pfmeas3 (run-rtl + ngd rename + cg ratmap/rename) running. Remaining after it: NGD-3 c_dst 25.8, c_src 25.0, c_wset 25.3, pk_pos 25.5, po_dst 25.4 (pfmeas2; base clean) unless rb fixes them. Tools: $S/ngdpath.py (rr, in:<port>), $S/ngdpath2.py (out mode, OUT=<name>). Then commit, OI-430 Needs OA from $S/oi428.md (sign (i)-(v), V-30, new leads), ring OA, gate-push after sign. bg-run names also: renall2, renall3, ooertl1, oiunit3, pfmeas1-3, pfbase1-2.
-26. DA approved: pushed 8d6832498 to gate-scratch/OI-sfu (ff). OI-426 (rev 617, rang RH): rerun sfu2/4/8 k=1/2/4 + stall.bar_credit per kernel S1 k=1; write up RH tables (RA for sfu, OA for bar_credit). Next OI id OI-427.
-25. OA 704 -> OI-425 (rev 616, no ring): kinds 4/5 already in bar_rep; kind 6 MONITOR (serial 8, FA-27) joins bar_rep with its sender + control monitor-vs-younger-mwait reorder + per-warp bar order assertion, after TI SYU batch. Next OI id OI-426.
-24. oi-ti808 tip 8d6832498: 12d682124 REVERTS 72a8d59e2 (OA 702 / TI-858 (7): jump stays checkpointed branch; 112 controls); 8d6832498 unitLat(SFU) = LAT_SFU + sfu_interval - 1 (last pass; RH found k>1 V-35 + RCU bypass/operand fails). Unit PASS ($S/ooe-rt11.log). OI-422 (rang RA, RI): RH's sfu prices (k=4 sfu4 +3.49%, sfu8 +0.36%) are understated, need rerun with 8d6832498; ASK DA to push it to gate-scratch/OI-sfu for RH (previous approval was one-time). OI-423 (rang AR): stall.bar_port S1 16 cycles (lnorm1 12, transp4 4). OI-424: TI-858/OA 702/FA-27 (serial 4 bits: 8 monitor, 9 init) noted. Next OI id OI-425, tab rev 615. bg-run names also: revunit1, sfulast1. RH still owes RA-230 CoreMark.
-23. OA 699/700/701/703 built in model: 679264a84 on oi-ti808 (unpushed): bars only on ccv_ooe_syu_bar credit (core.barCredits from block; stall.bar_credit + .s<k>; bar_pend.credit_wait), block sends bars directly (not held_), checkBarSent asserts at drained/refused/exited/kill_ack, refused demote held on bar_pv (bar_pend), guarded exit = err. testBarCredit + control bar-credit-skip (113). Unit ($S/ooe-rt9.log) + skel ($S/barskel1.log) PASS. OI-421 (rev 614, no ring). AFTER PUSH: ask RH for stall.bar_credit per kernel on S1, report to OA. RTL: ccv_ooe ties ooe_syu_bar off; the RTL bar sender (when built) takes the credit, no FIFO. Next OI id OI-422. bg-run names used also: barunit1, barunit2, barskel1.
-22. OA 688 built: 72a8d59e2 on oi-ti808 (unpushed; jump = cls kBranch && !attr.branch retires taken, next+2*imm; adapter now sets backward; testJumpTaken + control jump-seq, count 112; unit + skel PASS, no kernel run). TI-854 answered OI-420 (rev 613, rang TI): (ii) epoch-drop credit confirmed. OWED: CCV_OOE_DRAIN_FIXED (model worst case over corpus + burst test, CHECK + control) and OA 593 decq-full-no-free assertion against DRAIN_BOUND; neither built. Form: DRAIN_FIXED + ROB_DEPTH + decq + ROB_DEPTH*TIER1_WARPS + MIU_DISCARD_BOUND + 2*P_TIMEOUT_MEM + ceil(GPRS/4) + 1. Next OI id OI-421, tab rev 613.
-21. TI-851 answered: OI-412 (rev 603, rang TI): rowshare packs under OOE_CONFIG=place=4,cand_home=0 (row_shared 8 vs 0
   default; place=4,cand=0 11). Bin row_shared committed 176783b90 on oi-ti808 (allocSlice place.row_shared + ev; ooe_block
   forwards) -- NOT yet unit-tested or skel-built on oi-ti808: run check-ooe-unit + skel before the next gate-push.
   The wt-sfu ooe_sched pricing edit was lost (git checkout); recipe in $S/sfu-sched-edit.py. Next OI id OI-420, tab rev 612. OA 698 -> OI-419: exit never guarded; kinds 6/7 senders wait on TI (schema + init opcode + monitor serial); RH tabulates stall.bar_port. SA (session_01QPk2jvevmidPpWNa6941w1, tab ea4f0c49-fdb1; not in my roster copy) SA-16 answered OI-418; open to OA: exit guard, kinds 6/7 arm/init, drained-before-exit-report order. RH running OI-417. TODO: model default sfu_interval from CCV_SFU_LANES once TI param merges. RH priced OI-415: S1 k=2 +0%, k=4 +0.004% (only lnorm1/transp4 use SFU); OI-416 asks RA for an SFU-dense kernel or a ruling on k. RA 256: k=4 provisional; TI adds core: sfu2/sfu4/sfu8; TI-853: in 9fa016c3f; OI-417 (rev 608) rang RH to price them (merge + CCV_SFU_LANES=k + sfu_interval=k) (k=4 holds if sfu4/sfu8 lose <5%, else k=2). RH also owes RA 230 LAT 8 on S1. DA approved: pushed 176783b90 to gate-scratch/OI-sfu; OI-415 asks RH for sfu_interval=1/2/4 pricing. IN-87 (merge aa073be25) answered OI-414: already in oi-ti808.
   TI-852 -> OI-413 (rang TI): TI commits the ratpos line (ooe_block.cpp:997, k_.ratPosOf(...)=core_.namePos(pnew))
   with its cd8022240 under OI's consent; take it when merging TI's branch. 176783b90 unit PASS (ooe-rt6.log).
   Open question to DA: push oi-ti808 tip (SFU interval knob) to gate-scratch/OI-sfu for RH? No push without approval.
-20. OA 696 (ruled yes on OI-409) built: f27147d73 on oi-ti808 (kill drops queued redirects/beats, notices first, checks,
   control kill-keep-queue; unit PASS, 111 controls, worst wait 3). OI-410 rang IN: add kill-keep-queue, count 111 (IN's file;
   the gate's check-ooe-unit fails at 110 until then). OI-411 rang OA: SFU countdown price (flop-flop 24.1->24.2, in-flop
   24.8->25.5/26.0 at k=2/4; $S/sfu-ngd-*.log, pricing copy $S/wt-sfu). Still to do: ooe_redir 5b to match OA 696;
   kernels' kill-delay figure with the next skeleton run. Next OI id OI-412.
   TI-849: CCV_OOE_KILL_NOTICE_BOUND = CCV_TIER1_WARPS + 1 lands in params with TI's a2db0e312 (next gated push).
   OA 697: SFU countdown accepted as priced (no precompute). To build: port $S/wt-sfu's ooe_sched change (SFK from the
   interval param, sfu_cq03h from ooe_rs's per-entry SFU bit, top wiring) behind the top work; condition: check-ngd at
   ccv_ooe passes on existing budgets (an ooe_sched budget rise is an OA row; ratchet/sum rise is DA's).
   IN's 07e98ced8 (111-control list) merged whole -> 78c816c93. IN: future controls go in my own commit to check-ooe-unit.sh.
   Once merged: the model's bound check reads it (bound - 2, the RTL's send stages) instead of slot_.size() - 1.
-19. Merged IN's f6ee40b08 into oi-ti808 -> 652fff6fb (conflict: union of the control list, count 110; unit run prints 110).
   RA-253: no lane-to-SFU forward needed (SFU consumer reads PRF at Ac+1; wake 7 exact at LAT 8); TI derives PEN_SFU, so OI-407 is closed, no row.
   OI-409 (rev 601; rang OA and TI): re TI-847, CCV_OOE_KILL_NOTICE_BOUND provisional 5 (S+1) if OA lets a kill drop its warps'
   queued redirects/beats and send its notices first; oldest-first today is unbounded. On OA's ruling: model rule + assert + control, ooe_redir 5b.
   Next OI id OI-410.
-18. RA-249 (rev 228): one SFU done per op at the last pass, no interleave -> OA 693 (2) unblocked. Pricing worktree
   $S/wt-sfu (3f64a3a3a + ooe_sched SFK param, sfu_cq03h input, sfq/scnt hold OR'd into hold_cq04h). bg-run
   sfuprice2 ($S/sfuprice.sh) runs check-ngd --unit ooe_sched at SFK 1/2/4 -> $S/sfu-ngd-{1,2,4}.log. Then an OI row to OA.
-17. OA 690 -> b60f04057, OA 692 + RA-239 knob -> 3a43e565e on oi-ti808 (unit PASS; controls cause-stray,
   old-redirect, sfu-interval-off caught). OI-404/405/406 (rev 599), rang IN for the 3 control names.
   RA-239: price k=2 (SFU_BASE 13, CCV_OOE_CONFIG sfu_interval=2) and k=4 (SFU_BASE 15, sfu_interval=4), at LANE 8 BYP 4,
   S1/cm32/cm128, to RH once the knob is pushed (needs a gate-push, or DA's OK for a gate-scratch push). One PF row
   answers RA 230 + RA-239 (>0.2% to DA). OA-691 (clock replica) waits on TI-844.
   OA 693 (1) -> 3f64a3a3a (ooe_wake defaults from ccv_prov_pkg, g_pen_chk; lint clean). OI-407 (rev 600) rang RA:
   PEN_SFU 3 wakes SFU consumer at 7 < LANE 8 (arm B) - derive? OA 693 (2): price SFU-busy countdown NGD in ooe_sched
   at k=2,4 after RA states (a)/(b). OI-408 (OA 694 (2)): when wiring ooe_fet_decq_credit (ccv_ooe.sv:1463), add decrx
   stale-drop credits; drive kill_ack_epoch (:1460). Next OI id OI-409.
-16. QUEUED, waiting on others: OA 687 (rev 688, with TI-840's schema batch): carry dec_ooe_uop timed_only in the marked
   wait's ROB entry, drive it on ooe_rau_status with waiting at retire, + assert. OA 688 (rev 689, once AR 543 lands):
   model next_pc (ooe_core.cpp ~4070) and OA-14 home_ctr (~5615) treat a jump (branch=0) as taken to pc+2*imm via
   ccv_op_attr, + assert. OA 689 (rev 690, with AR 543/537): extend `marked` (ooe_core.cpp ~4050) to serials 6/7,
   assert no rename hold + negative control; RTL assert in ooe_redir: no ckpt_free for a slot after its epoch notice.
   Read each row in full before building.
-15. OA 686 -> de1eaee1e on oi-ti808 (wait-guard-drop control; unit PASS) -> OI-403 (rev 598; next OI-404), rung IN (add
   control name to check-ooe-unit.sh) + OA. Rides next gate-push (after RI's stream_at300 fix).
   IN re:OI-403 (IN rev 69): merged gate-scratch/IN-ooectl (bffb23a81) -> 99a0f9364 on oi-ti808; check-ooe-unit.sh
   conflict = union (107 controls; IN's count 104 lacked free1/wait-count-zero/wait-bit-stuck); unit check PASS.
   The merge also brings IN's check-cg size ratchet (rtl/size-ratchet.json, DA 12-17): watch for it in the next gate.
-14. RA 230 (RA rev 222, AR 541): price CCV_LAT_LANE 8 (S1, cm32, cm128) as a PF row, >0.2% to DA. SENT RH (arms A base,
   B LANE 8 BYP 4, C LANE 8 BYP 5; logs RH ~/ccv-logs/ra230/). On table: OI row Re RA 230 to RA+OA (+DA if >0.2%).
-13. OA 682 (rev 683), OI's build, WAITS ON TI-840 (32-bit pc on dec_ooe): for cause F-FETCH write
   ooe_cru_fault.address = {ext, imm[15:0], pc} (DEC sends VA[47:32] in imm; ext per ISA canonical form, FA says which);
   other causes unchanged; one leg on the address select, from flops, S1 0. Model + RTL + check.
-12. FA (FET/DEC architect, new; tab f114ad24-72d4, session_01QPk2jxMKvAaEL9GZtTCYRW, not yet on our roster) FA-2 -> OI-399
   (rev 594). SA (SYU architect, new; tab ea4f0c49-fdb1, session_01QPk2jvevmidPpWNa6941w1) SA-7 -> OI-400 (rev 595;
   OI-401 (rev 596) answers RA 220 (LANE bypass/SFU), rung RA+OA; OI-402 (rev 597) re OA 683: model already right, SYU stub issue&guard is TI's, rung TI;
   next OI-403; kind 6 MONITOR arm comes with TI-802), rung SA+OA: epoch drop/credits yes; pc uses; (2)(4)/32-bit pc to OA. Rung FA+OA.
-11. RI-107 rev 166: RI fixes PUSHED on ccr-888218a3-20cauz @75d5af190 (SCOPED PASS): merge it for stream_at300. RI (re:OI-398, rev 159): stream_at300 cause = RCU model demote pick by age; fixed on gate-scratch/RI-oi395
   (08d244127), lockstep IDENTICAL; RI push waits on RI-107 (TI: occmo3 stub pin stream->lnorm1). Gate on 38bac3471 RED: stream_at300 + heavy-apart (miu_rtl beside fx_h1/fx_h2
   for <=0.4 s, IN's scheduler; raise to IN if it recurs). Was:
   (job-gate-push-20261217-014055-20101, verify-55aa65aea) survived a restart; expect red on stream_at300 -> merge RI once pushed.
-10. DA APPROVED (12-17): gate-scratch/OI-395 = e794b01d4 PUSHED; hp_o move (already in tree) approved -> add
   "DA approved (OI-398)" to its why in next push. OI-398 (rev 593) rung RI+OA. After gate: merge RI e046134c1
   (ccr-888218a3-20cauz, ue park pinned), lint, gate-push.
-9a. GATE on 5f1822145 RED: ngd (ooe_sched flow NGD-1 met -> dropped, 27e533ee6) + RCU (stream_at300 div 1391, ue rows 0).
   Merged RI ccr-888218a3-20cauz (bc423f378, ue fix e046134c1) -> 38bac3471 (trust-report.md took ours; regen).
   Lint clean. GATE-PUSH running: job-gate-push-20261217-014055-20101.log. If stream_at300 still red: RI bisecting
   on gate-scratch/OI-395; nothing pushes until it's green.
-9. FILL + WAIVERS COMMITTED 5f1822145 in wt-ti808 (OA 674 fill, OA 675 waivers, xloop LATE_OUT for decq fo_nx/fpb_nx
   at offset+1, parent nets _cq03h). GATE-PUSH running (RESUMED after container restart): job-gate-push-20261217-005828-435.log (gate-wait bg).
   On PASS: OI row closing OI-392/393/394/396/397 (FYI, no ring). On red: gate-summary.
   OI-397 (rev 592) to OA: OA 673's ren2 move can't clear it (4 ROBs read fill); prototype in
   $S/wt-fill (detached on e794b01d4 + $S/ti808-uncommitted.diff + proto, UNCOMMITTED): decq exports fo_nx/fpb_nx_cq02h
   (2nd next_state call), slice FF=1 registers own copies; budgets declared (decq required fo_nx 16.0, fpb_nx 23.1;
   decq_pay arrivals same). Units clean (ngdfc), CG clean bar pre-existing, lint clean, decq bench passes.
   Cells: fill 117,007, lo 154,273, decq 6,907. ON OA YES: copy wt-fill rtl/ooe + test/ooe files to wt-ti808, apply
   ti808-uncommitted.diff state, full lint, run-rtl bg (new name), commit, then gate-push per IN-18.
   OI-395: RI asks e794b01d4 on gate-scratch/OI-395 -> awaits DA OK. OI-396 to RI (ue stimulus never parks).
   bg names used also: cgfa, ngdfb, ngdfc.
-8. IN-70 SPLITS (A)+(C'): gate on e794b01d4 RED, nothing pushed (logs /root/ccv-logs/verify-e794b01d4-20261216-1805.d).
   UNCOMMITTED in wt-ti808 since: tst_cq02h keep (NGD-7), decq fill_cq02h budget dropped, ngd-ratchet ooe_rs NGD-1 +
   ooe_sched sdep removed, heavy-units ooe_decq_pay_fill (TI to confirm), sqfo enable narrowed (sqfc -> snz).
   cgrsa bg-run (/root/ccv-logs/cgrsa.log) measures ooe_rs cg+ngd unit: don't edit wt-ti808 while it runs.
   OPEN (OI-394, rev 590, OA+DA rung): CG allowance shrink - ooe_rs iss/ng CG-1 (124), sqfo CG-3 (62), decq st group
   CG-3 62% (120); recommend waivers (DA) for iss/ng + decq st. NGD-5: dqpf fill straight through -> propose fill
   select into ooe_ren2 (dqpf exports pa array; decq fown_n/fpb_n to ren2). Await OA.
   OI-395 (RI rung): rcu_ls stream_at300 diverges 1391, RI-87 ue rows 0, ue-noskip not caught; blocks push.
   Next OI id OI-397, tab rev 591. hp_o waiver move awaits DA.
-7a. TI-808 DONE: pushed b2868bdbf (oi-ti808b, RESUMED SCOPED PASS 34/34), SYU stub 4/5 no-op carried (TI-824).
   OI-389 (rev 585) closes TI-808/820/824. Next OI id OI-391, tab rev 586.
   IN-70 UNIT CAP 300k cells (no waiver): ooe_rs 296,807, ooe_decq 285,640 on IN's tree. OI-390 (rev 586, OA rung):
   candidates (A) ooe_rspay payload unit per class, (B) class sections, (C) ooe_decq_pay; await OA. Count oi-ti808's
   ooe_rs cells before its push (must be <= 300k once IN's cap lands). NEXT: FET park on serial 6/7 (TI-820).
   oi-ti808 (wt-ti808; oa655 merge fixes) still red: ooe_rs NGD-1 29.04 (IN's 8ac3c9bbc/d57aac3c4 NOT on origin yet:
   check `git rev-parse -q --verify d57aac3c4^{commit}` after fetch, not cat-file -e), ooe_rs CG-3 ps_en 48% medium,
   rcu_ls stream_at300 (RTL sends warp 3's demotion row where model sends warp 1, cycle 1391) and RI-87 ue test
   (stream under RAU model demotes nothing) -> row to RI; ooe_sched sdep_cq03h ratchet entry to drop.
   Merge origin/ccr-57eff422-5tdecg (b2868bdbf) into oi-ti808 before its next push.
-7. TI-808 (DA: "Go ahead"): wt $S/wt-ti808, branch oi-ti808 = oi-ti786 (814b4eb68) + TI's ccr-183cc441-doowtf
   merge (3753c77db, clean) + cccb2206b: model serial 6/7 -> bar_kind 4/5 (phase_mask = done aux), wait bit,
   WAIT trigger (demote_wait, stalled+waiting), testWaitReport + controls wait-count-zero/wait-bit-stuck
   (check-ooe-unit 106 controls, PASS). RTL ties syu_bar to 0, so nothing in RTL yet. OI-386 (rev 582, notified
   TI, RI): ops.json rows 147/149 -> serial 6/7, exec_rcu, nsrc 1 (rs); RCU aux = lowest executing lane's rs.
   Push oi-ti808 (it carries task 34's oi-ti786) once OI-385 settles; then answer TI-808 in the OI tab.
   OI-385 ACCEPTED (IN-63, DA): NGD-1 = min(map, map -r); 8ac3c9bbc + d57aac3c4 on IN's ccr-3b6f25a5-rzr9cy,
   gating. d57aac3c4 merged (112db0705); scoped gate-push running, job log
   /root/ccv-logs/job-gate-push-20261216-015536-1019.log (gate-wait it; exit 4 -> CCV_RESUME=1).
   First run died: disk full (freed 35G of stale worktree builds); relaunched.
   Drop any ratchet entry the gate says 'now meets the rule'.
   TI-815 (re:OI-386) and RI 151 accepted: TI's side bd9398132 on gate-scratch/TI-wait, gated with RI's. OI-387 (rev 583,
   notified RI, TI; TI-agreed, 9b4cf500f): guarded wait done carries branch_mask = issue&guard; test covers it.
-6. oa655 MERGE FIXES (task 34), wt-ti786 branch oi-ti786 (unpushed), tip 115213339. Batch logs
   /root/ccv-logs/mrg{q,r,s}*.log ($S/mrg?.sh). mrgs measuring 115213339 (ren2/rename/rs builds kept).
   Done: rs sqc class split registered with sqd (CG-2 8.3 cleared); ren2 kept gmo (NGD-7 gone); ren2 imm
   lane part (kinds 1-5: q, swic, sctaid, CID/swarp, PRV) moved to stage 3 from registered lik/lq/lwi/lct/lwa,
   fill part (DEC imm, link pc, sel bits) picked per candidate (fil); fill budget 14.5 all four json (decq
   measures 14.3, not 12.1); ren2 gname/gold/src arrivals 9.5 (rename passed at 9.5 in mrgr).
   f2041a96f: ren2 imm wholly at stage 3; mrgt: ren2 fill 11.6 (needs 10.5) only via mrg -> ppold
   (fix: ppold raw in e_m, masked by merge_en at stage 3 and in e_r). rs NGD-1 is map area-recovery
   spread (26.6-30.6, no-fanout 22.6 always; pick alone 16.7; map -r 24.0): OI-385 to IN (notified),
   NGD-1 from map -r when take_map_r holds; else DA cap rise ~31. rob_w within caps.
   DA APPROVED (in chat): CG-3 waiver for rename ur_en_cq04h[1] (target ur_g_cq05h, enable ur_en_cq04h[1],
   floors medium 95 high 72, measured 97/74.9). d9b1fbd53 ren2 ppold fix + link_pc_held on rq_r; mrgu rtl PASS; d8edfdb90 fl_pold keep + waiver, mrgv: ren2 ngd clean. Only rs NGD-1 (OI-385) blocks the push.
   Old: rs NGD-1 29.0 > cap 27.05 in mrgr (trace build/ngd/u_ooe_rs, $S/trace_in.py / trace_end.py);
   rename CG: ur_en[1] 74.9% high with allowance full (CG-1s 35 + fq 9 = 44 of 46.6; pxn waived): tried
   "frees only under nonzero unmet" -> rename_scarce FAIL (unmet differs), REVERTED. Ideas: share one gate
   for two slots' ur (hold mux), or cut CG-1 flops (ur_fg/ur_fp split back to ur_f saves 4).
   Then run-rtl, cg; rcu_ls stream_at300 (RI-87) still unexamined; then gate-push scoped (IN-18).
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
   Bookmarks: OA 668, IN 45, TI 799, AR 513, MA 551, DA 144, RA 214, MI 221, DI 271, WA 167, OI 579, WI 117, RI 143, SW 31, PI 50.
   Next OI id OI-388 (OI-383 drafted in $S/oi383.json, send after the split push). OI tab rev 583.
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
The full list is in .claude/handoff/OI/working-rules.md: read it after every compaction. One line each:
IN-18 gate-push only (scoped, CCV_JOBS=2, gate-wait in background); never push by hand or red; one heavy
job at a time; never edit a worktree a job reads; commit only in a worktree, never in /home/user/custom-cuda-core.

## Index (tier 2 and 3)
- OI/working-rules.md: every working rule with its reason. Read after compaction.
- OI/history.md: the 166.7 kB pre-trim page (64475b28a) word for word; grep it when something old is asked.

## Daily sweep (none: trig_01RHTzEomNoTP7mgfQxaNkmm deleted on Daniel's approval, IN-38; notices and the route carry OI)
Read tabs since bookmarks (register-reader), answer OI Needs, merge the newest SWEEP-n source,
gate-push + gate-wait; `python3 tools/setup-session-home.py --check`; pings Friday, pong check
Saturday. 12-12 (Sat): Friday's 15 pongs all checked ok. Sweep 12-12 done: no SWEEP-8; settings check ok;
TI-785 notes OOE V-64 restore-allocate 6-8 > 5 under CCV_RAU_CONCURRENT (OA 605 (4)), not gated: later.

## Register bookmarks
OA 658, TI 779, AR 513, MA 542, DA 144, RA 213, MI 217, DI 258, WA 162, OI 574, WI 113, RI 141,
SW 26, IN 31, PI 44 (IN tab a6dde2ca-33a6). IN-35: tier the handoff at the first sweep after a
SWEEP-n carries f60e924bb. IN-38: delete the daily register task once a SWEEP row says the route runs.
