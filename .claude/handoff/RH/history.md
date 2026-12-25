# RH history (tier 3; moved word for word from RH.md, 2026-12-15)

## Jobs in flight (as of the move: all settled)
- CONTAINER RESET ~23:35Z 11-29: lost all rh-* worktrees, rh-jobs (bins, scripts, rcu1024.patch, kernels-untracked streamw16/w32), ~/ccv-logs, swap (recreated). All results through OA 547 mode 4 were already sent to OI. Lost in flight: OA 546 cm128 (M3-192 done = 2305867, CHECK 0; M3-320, OFF-192, OFF-320, A2zc not done) and P512-384 r192all R160/R128 streams (budget 384, 39/199, late_pass_rule=1, rh-oa547 base 9e1e6d7e + aa6db889 READ hunks). Asked OI for the RCU 1024 patch and streamw16/32, and whether to rerun. setup-toolchain started. Old 'keep until released' worktrees (rh-oi447*, rh-j11b-*, rh-oi504*, rh-ri18, OI-234.repro, rh-oa541/546/547) are gone.
- REBUILT after reset (local only; now pushed to gate-scratch/RH-exp, see below): /home/user/rh-jobs/oa526 has setp.py, fixp.py (applies gen-params 'set it to N'), buildlib.sh, one.sh, rcu1024.patch (rcu_block.cpp k.gpr/k.pred assign 256->1024), read-hunks.patch (e0bf42dc kernel.cpp/stub.h = old aa6db889), oracles orc/ bench/ orcs/ (stream only valid), bins n5_r128p{448,192,320} from /home/user/rh-oa546 = fcc36fa7 + rcu1024. Fresh container needs `apt-get install time`. RUNNING cm546r.sh: OA 546 cm128, M3-192 first must = 2305867 (stops on MISMATCH), then M3-320, OFF-192, OFF-320, A2zc; logs ~/ccv-logs/oa546. BLOCKED: P512-384 (OI) until OI picks a w16/w32 definition: old streamw16/32 unrecoverable (CTAS 16/32 refused by MAX_CTA 8; 4x64/8x32/4x128/8x64 iterations give 19399/20256/33406/37812, not 21177/40204); stream reproduces 6385.
- DONE (OI, MA-49 = OA 555 grid; replaces stage 1-3, stage 1 never ran): /home/user/rh-jobs/oa526/oa555.sh [runs file] (builds buildOA555.txt on rh-oa547; records 80 env; mode off; streams + S1; logs ~/ccv-logs/ma49; '== <runsfile> done'). (a) r64q64p256 (b) r64q80 (c) r64q96 (d) r96q80, all RS_MIU 128, floors 23/119. Pass = all 3 streams >= 8.00 B/cyc. (e) cheapest passing of b-d (a if a passes; if c vs d, run e on both) at RS_MIU 80 and 64. (f) OA 556: cheapest passing (e) at P224 mode off and on (mode 2 budget 96, 3/19; pool=B-68, floor=pool//8, ceil=pool-3*floor; budget >= 68); P256 only if P224 misses even with mode 2 (9-bit names, RA 171). Stop at cheapest clearing point. Report B/cyc, cycles, S1, tb_inflight peak, binding share counter (share.rs, share.names, rob_full, rec_full).
  - OA 555 (a)-(d) DONE and reported: none clears 8 (a 7.58/7.41/7.57 RS-bound; b-d ~7.7, names-bound, 72-73 lines). Proposed to OI: (f) on (b) at P224 off/mode2, P256 mode2 if needed; awaiting answer. tab555.py <armdirs> tabulates (run from ~/ccv-logs/ma49).
  - (f) on (b) DONE and reported: P224 off 6.27/6.50/6.68; mode 2 b96 2.4, b128 4.1 (P224 = P256: budget caps names); none clears. Proposed to OI: mode 2 with budget near PHYS (P224 b192/b224, P256 b224/b256) and mode off P288; awaiting answer. Runs files runsOA555{,f,g}.txt; ./oa555.sh <runsfile>.
  - FINAL reported: cheapest clearing = r64 q80 p288 RS_MIU 80 mode off, records 80: 8.68/8.69/8.70, S1 51760, 79 lines. Mode 2 at P224/256 with budget near PHYS = mode off (no gain). RS_MIU 64 misses. Bins n8_* in /home/user/rh-jobs/oa526/bin; logs ~/ccv-logs/ma49. Keep until OI releases.
- DONE (OI, OA 558 / OI-288): option B (optb.patch; early_ check moved before entries_ check after a 3221-CHECK first run, kept in ~/ccv-logs/oa558/OPTB-bug1) at r64 q80 RS_MIU80 P288 credits 40: OPTB 8.68/8.69/8.70 (= credits-128 run, no_credit 0), unset 4.85 (40 lines, credit-bound); S1 51760 both; CHECK 0. Reported vs MI-73 (8.66/8.46/8.55; mine +2.7%/+1.8% on w16/w32). Worktree rh-oa558, logs ~/ccv-logs/oa558.
- DONE (OI, DA rev 137 final point): P256 off 23/119, q80, RS_MIU 80, credits 40 optB, records 80, on rh-oa558: ROB64 7.68/7.69/7.69, ROB96 7.68/7.70/7.75 (cycle-identical to (b)/(d) at credits/RS_MIU 128), S1 51760, no_credit 0; reported. Logs ~/ccv-logs/oa558/FIN-R*. Note: after a container restart run `swapon /home/user/rh-swap` (disk may survive or not).
- DONE (OI, OA 562-564): OI's OA 564 free-list patch (/home/user/rh-jobs/oa526/oa564.patch) applied on rh-oa558; P256 patched == FIN-R64 exactly; P255 (23/122, ceil accepted) 7.66/7.69/7.70, S1 51760, CHECK 0; reported. streamx2/x4 exist nowhere (skipped). rh-oa558 now carries rcu1024 + read-hunks + optb + oa564 (all local).
- DONE (OI, OA 565): arms a-d + streamx2/x4 (MI's recipe: stream.s lines 15-16 -> MOVI R13,64|128; C_MOV R7,R1; C_SHLI R7,1|2; kernels in /home/user/rh-jobs/oa526/kernels-untracked/streamx{2,4}, oracles in orcs/) reported. streamx2 P255 15.19 vs P256 13.96; x4 15.84 all; lines cap at 128 (DCU MSHR). Offered P256 fl_banks 3/5 or pad test.
  - Follow-up DONE/reported: ceiling not the cause (e P256c122 = d, f P255c118 = a; ceil binds only below ~60). P256 fl_banks 3 recovers streamx2 (15.21), fb4/fb5 slow (13.96); all P255 fast. Offered debug print of free-list bank occupancy if OI wants mechanism.
  - Latency sweep (990-1010) DONE/reported: P255 vs P256 streamx2 gap flips (+7.9% at 995, -8.1% at 1000, 0 elsewhere) = phase chaos; no debug print needed. Logs ~/ccv-logs/oa558/latsweep.
- DONE (OI, OA 566 pricing, via OI after OA's notice): OI's patch (knobs rs_sel_extra_miu/_rcu, fl_refill_stage) on rh-oa558 (/home/user/rh-jobs/oa526/oa564_566.patch); bin n12_oa566_r64q80p255m80c10. Baseline = OA565-a exactly. (a) miu+1: w32 -1.39%, S1 +1.07%; (b) both: S1 +3.70%; (c) refill: <=0.18%, S1 -4 cyc. Reported. Logs ~/ccv-logs/oa566 (x2r = valid x2; x2/ is a quoting failure). Note: OA notices to RH: pong/route via OI, RH writes no rows.
- DONE (OI, AR 455): demotion-off answer (all prior runs unset); stage 1 RAU demote mlc thr75 (demote_mlc_miss+fallback), OPTB, rec80 on built OOE (a) 4.10/3.36/3.05 w8/16/32, (a') CONCURRENT 7.13/12.13/3.29, (b) final point 8.28/10.92/10.51; stage 2 cheapest >=4.0 on stream: ROB36 RS30/32 P192 4.15, S1 -0.03%. Bins n13_* (rh-oa558); streamw8 kernel in kernels-untracked; logs ~/ccv-logs/ar455.
- DONE (OI, AR 456/457): mlc75 only (fallback 50). (c) light+CONC 7.95/14.46/9.47; (d) final+CONC 10.25/13.51/11.91; (e) built+CONC w32 still 3.61: PCA places full (28 parked, demote_no_place 224), restores wait on MIU-ready; trace analysis via scratchpad tser.py + ~/ccv-logs/ar456/trace (--trace FILE, decode with tools/trace2perfetto.read_trace; ch 26/27 = mlc_exb req/rsp). S1 built: off 51841, mlc75 +1.63%, mlc50+fb75 +3.09%, mlc75+CONC +1.88%. CONCURRENT has no cap; bounded by 4 tier-1 slots.
- DONE (OI, OA 574 + OI-295): orphan_fill.mlc_miss/hit pbin in rh-oa558 miu_block.cpp orphan branch (print needs CCV_MIU_PBINS=1; parse keys with dots); bins n14_r32q30m15p192, n14_r36q30m32p192; thresholds 75/100/150/250 S1 +1.88/+1.47/+1.48/+1.33%; streams fall with threshold; all stream orphans are MLC misses (no false demotions). Logs ~/ccv-logs/oa574.
- DONE (OI, OA 576 + AR 459): (a/b/c) w32 7.3-7.6 place-bound; (f) trace: 20-26 ready-parked, 0.1 free slots; (g) PARKED_WARPS 31 (PCA_PLACES 32, WARP_CONTEXTS 35) -> w32 12.59/14.94/14.57. CCV_RAU_PLACES clamps to PCA_PLACES. Trace scripts rauf.py/tser.py in /home/user/rh-jobs/oa526. Logs ~/ccv-logs/oa576.
- DONE (OI, AR 460 (h) / OA 577): swap S1 -0.36%/-0.38% but streams lose (built w8 -49%, w16 -44%); evict S1 cost = no-waiter demotions (19 of 22, +974 cyc). Bins n16_*; logs ~/ccv-logs/ar460.
- DONE (OI, AR 461 (i)): places sweep w32: 31 places (PARKED_WARPS 30, WARP_CONTEXTS 34) removes place stall; (a) 15.11, light 14.51. Logs ~/ccv-logs/ar461.
- DONE (OI, AR 462 (j) + OA 579 + AR 463): occ = oversub; S1 -0.36/-0.38%, w8-w32 hold at evict, plain stream loses (built 3.59->1.81, light 4.09->3.64: AR 455 light point drops below 4). Split: S1 nw mostly not_oversub, slot_free nonzero. Bins n18_*; patch ar462patch.py; logs ~/ccv-logs/ar462.
- DONE (OI, OA 580 k0 + AR 465 k1/k2): split not clean in evict view (stream mostly nopool), clean in occ view; only 'share' reason fires; k2: S1 triggers have 1-2 memops outstanding, stream >=3 mostly (k=3 separates). k1: occ stream max 3.84 (ROB48/RS_MIU48), none >=4. (k) occpool NOT run, awaiting OI. Patches k0patch.py/k2patch.py (externs at file scope), bins n19_*; logs ~/ccv-logs/k0.
- DONE (OI, AR 465 k4): occmo3 (occ OR >=3 memops at MIU) = occ's S1 (-0.36/-0.38%) + evict's streams (3.59/4.09, w8-w32 = evict); mo3 S1 off but w32 -5/-10%; occpool weaker, share-only. Patch k4patch.py, bins n20_*; logs ~/ccv-logs/k4.
- DONE (OI, AR 466 (1)): light @31 places (n21_pw30): w32 14.51 in evict/occ/occmo3 (identical); S1 vs off@build 51801: evict +1.93%, occ/occmo3 -0.30%. Logs ~/ccv-logs/ar466.
- DONE (OI, WA-3 free-slot order): worktree /home/user/rh-wa3 = release 44b3e3bb (no patches); bins n22_* ; oracles regenerated at new pin (6536de5f) in /home/user/rh-jobs/wa3/{orc,orcs} (bin symlink to oa526/bin; run with G=/home/user/rh-jobs/wa3). Findings: memops_out never driven by OOE model -> occmo3 = occ; w8-w32 far below k4 (unbisected); MIU DISCARD_BOUND CHECKs (17 bound, 18-22). Order effect only on w16/w32, 1-3%; restore = age. RULE=evict needs CCV_RAU_DEMOTE=mlc too. Logs ~/ccv-logs/wa3.
  - WA-3 (B) follow-up DONE: pin cleared (w16 oracles identical across pins); option B off equal old/new (4.65/4.62); gap = my OPTB vs MI CREDIT_AT_RECORD (rec/due gating likely; FREE_AT_SEND no effect). Offered scratch port of OPTB onto 44b3e3bb. Logs ~/ccv-logs/wa3/bisect.
  - WA-3 (B) arms DONE, sent to OI: rh-wa3 now carries the optbport.py patch (RH_OPTB, RH_NO_RECDUE, RH_NO_CMPLSENT; uncommitted, scratch). Bins n23_r32q30m15p192 (built), n23_r36q30m32p192 (light). Off 4.62/3.88/4.66/4.69; OPTB and CAR are both about 5.6/5.6/6.1/6.2 (within 1%); no rec/due raises MA-54 CHECKs for no gain; no !cmpl_sent is a no-op; rec160 is a no-op. The STUB MIU (CCV_MIU_IMPL unset) reads about 12-14 B/cyc with peak 128, close to the old 12.13: offered to rerun the old OPTB tree with the model MIU set explicitly. Always export CCV_MIU_IMPL=model. Logs ~/ccv-logs/wa3/optb.
  - 12.13 settled, sent to OI: k4 ran on the MODEL. Old tree model 12.13/3.61/14.46/9.47, stub about 4.6. Release model about 5.6-6.2, stub 12-14 (it reversed). Release ignores k4's RAU knobs (CONC/demote give bit-identical results). Every PF-55 script exports model. Offered a bisect of the model's stream regression between 9e1e6d7e and 44b3e3bb; awaiting OI. Logs ~/ccv-logs/wa3/k4re-*, optb/k4cfg-*.
  - Stream regression lever FOUND, sent to OI: MI's 95bba6209 turns the sent-safe beat on by default whenever cmpl_hint has the safe field. Release with CCV_MIU_SAFE=0 and CAR: 12.18/12.29/14.49/14.93. Bisect via first-parent e474d1999..bf2a777, then a file swap, then sim/miu history (scripts in /home/user/rh-jobs/bis; worktree /home/user/rh-bis, detached). Many post-11-30 commits fail fixp (skipped). Logs ~/ccv-logs/wa3/bis, ~/ccv-logs/wa3/safe.
  - OI-310 isolation DONE, sent to OI: rh-wa3 also carries OI's knobs CCV_MIU_BEAT_NOSEND and CCV_OOE_DROP_SAFE (bins n24_*). Arms C (OOE drops safe) and D (no send) both equal B, so the cost is MIU-side (safe_ path or yield; D keeps the yield). The cmpl_hint bin is about 800 when safe is on, even with no send. Logs ~/ccv-logs/wa3/iso.
  - OI-311 fix (20b65835, worktree /home/user/rh-safe = 44b3e3bb + the fix with -n, bins n25_*): E equals B to the cycle, so it FAILS MA's check; F equals A. Only 3 or 4 beats per run were read as no-hits. The loss is MIU-side (no-hits suppressed: l1_nohit 2353 down to 1402). Sent to OI. Logs ~/ccv-logs/wa3/iso/table2.txt.
  - MI-119 repro details sent to OI: env, params, commands, CHECK line, diff. The likely differences are RH's untracked streamw16/w32 kernels (oa526/kernels-untracked) and CCV_MIU_SAFE now opt-in (AR 491). E built w16 with SAFE=1 explicit: 48038 cycles, same as B. Offered the kernel files (push only with Daniel's OK).
  - Daniel APPROVED gate-scratch/RH-exp. Pushed a3ba21a9 (44b3e3bb + stream kernels + rh-exp/ scripts and patches). Worktree /home/user/rh-exp. Future RH scripts may go there. Told OI/MI.
- DONE: OA 546 cm128 rerun reported (M3-192 2305867, M3-320 2297041, OFF-192 2290262, OFF-320 2315798, A2zc 2300800; all CHECK 0).
- DONE (OI): P512-384 R160/R128 (OI-283; 14.80/14.89/14.96 at 153 lines) and OA 553 arms a/b/c reported (names >> RS 192 > MSHR/credits ~ ROB). Bins n7_* in /home/user/rh-jobs/oa526/bin; logs ~/ccv-logs/oa547.
- MA-1 DONE and sent 19:41Z 11-17 (all clean): rh-jobs/ma1/ma1.sh at cc5f3f04, worktree dropped, ~/ccv-logs/ma1
  (KEEP: MA's reference for p1 deltas; rh-jobs/ma1/table.py writes s1-cycles.tsv and the table). Ways 8,
  defaults. No per-reason late bins at the stubs; the squeezed cm128 was dropped (AR 373).
- OI OA-428 QUEUED (#58, rx_lag=80 = E at 5e1f3789): rh-jobs/oi427/oi428.sh, uses rh-oi427b, ~/ccv-logs/oi428. A = OA-427's A0.
  Each lane waits for 427s. Table:
  `table.py A0 A0=~/ccv-logs/oi427 E=~/ccv-logs/oi428 --ctr=stall.decq,stall.decq_warp_max` (labels: A0 is OI's A).
  Ruling: S1 <= +0.5% -> OA, else DA. Do not drop rh-oi427b before 428 done.
- OA-427 S1 + cm32priv A0/A/B SENT 05:40Z (B S1 +0.002%; A0 == A exactly). OA-428 S1 SENT 05:55Z: E +0.946% (DA rules); stall.decq* 0.
  OA-427 cm128priv DONE + full table SENT 13:33Z (B +0.420%, C 0, D=B, A0==A). OA-428 cm128priv E +1.118% SENT 13:46Z. Both DONE; worktrees rh-oi427/rh-oi427b dropped 13:47Z; logs ~/ccv-logs/oi427,oi428 REMOVED 11-19 22:15Z. OA-427 cm32priv all SENT (C=0, D=B). OA-428 cm32priv E +3.575% SENT.
- MA-4 DONE and SENT 11:40Z (27/27 clean; control == MA-3 exactly; a.q8 cm128 -4.69% best, a.q16 +0.33% vs q8; ldf neutral).
  Table ~/ccv-logs/ma4/table.md. rh-ma4 dropped after MA-5; logs kept.
  Parser fix 11:50Z: p1_q09_15/p1_q16up were missed (a.q16 'max 8' wrong; corrected to MA). ma2-5 table.py fixed.
- OI OA-448 (2) bar_pend: final at c2adfe83 DONE+SENT 12:31Z (P1=P2 S1 +0.083%, kernels same as 31bf; bar_pend ~2x). 31bf run (logs oi448b-31bf) SENT 12:28Z (P1=P2: S1 +0.067%, layernorm -6.1%, sgemm -1.2%, cta-reduce +0.12%; P0=D0). Was: from 12:20Z: rh-jobs/oi448/oi448b.sh, worktree rh-oi448b at c2adfe83 (OI corrections: 42e8ee74 -> 31bf4b1e -> c2adfe83); P0 default (must = D0),
  P1 bar_pend=1, P2 bar_pend=1,bar_buf_depth=2; same set. Table python3 rh-jobs/oi448/table_b.py (bar_pend/bar_port/bar_buf). ~12:45Z.
- OI bar_buf_depth pricing DONE+SENT 12:16Z (D2/D3 = D0 exactly, bar_buf 0; depth 1 control binds). Was: from 12:12Z: rh-jobs/oi448/oi448.sh (resumable), worktree rh-oi448 at 71feef7e; D0/D2/D3
  (bar_buf_depth 0/2/3); S1 + CP-62 kernels transpose-128, layernorm-128, cta-reduce-128, sgemm-128 as CTA 0 of 4 warps (cfgs built
  from launch.txt into build/cp62). Table: python3 rh-jobs/oi448/table.py. Threshold 0.5% on any of the 4 -> depth 3. ~12:45Z.
- OI OA-504: stub seeds 1-3 SENT 00:43Z 11-28 (nothing beats 50; gtw32 PCA hang at m35 3/3 seeds AND m100 on s2/s3). Fix (b) DONE: the hang survives 669cfdde
  (stub s1 m35, s2/s3 m100). Fix gtw32 grid DONE+SENT 00:55Z: ARM 50 HANGS at s4 and s5 (base 57ca7d30 too; pre-existing), m75 clean 3/3, m35 3/3 hang, m100 hangs s2/s3.
  OI raised OI-234 (RA/RI); m75 s4-10 not needed. KEEP the s4/s5 m50 gtw32 logs (base + fix) and the rh-oi504 kernels; repro in ~/ccv-logs/oi504stub/OI-234.repro
- OA 526 DONE 01:44Z, reported to OI: best 9.95 B/cyc at r128q128p320, credits 64 bind at PHYS>=256/RS_RCU>=64; S1 flat. Found RCU model bug sim/rcu/rcu_block.cpp:52,55 gpr/pred assign(256) < PHYS_REGS/PHYS_ZERO (patched to 512 in rh-oa526 only, never commit). Keep rh-oa526 (local aa6db889), /home/user/rh-jobs/oa526 (bin/, orc/, scripts; report.py) and ~/ccv-logs/oa526 until OI releases. Note build.sh first=0 (first=1 wipes orc/).
- OA 529 (rh-oa529a) DONE 01:53Z, reported: credits 64/96/128 identical at r128q128p320 (corrected OA 526 claim); RS_WARP_CAP 45->90 +0.7..4.7%, ~10 B/cyc ceiling. Script build529.sh/points529.txt, logs ~/ccv-logs/oa529. HOLD: PHYS 384 corners (OA held), run 2 early retire at ROB 32 (OI sends when MI keying + load_retire_at_accept land).
- OA 530 (rh-oa530) DONE 02:07Z, reported: PHYS 384 +19% (12 B/cyc), rename/decq levers +-2%, fits_stale=1 fires OOE go_static ROB-room CHECK (N1 w32 x3, N1D30 w16 x1/w32 x6); credits never bind (r64q64p256 c96 = c64). Script oa530.sh, build530.txt, runs530.txt; logs ~/ccv-logs/oa530. Waiting: run 2 (early retire) and option B from OI.
- OA 531 (rh-oa531) DONE 02:14Z, reported: P448 12.5-14.1, P512 13.8-14.3 B/cyc, lines peak 128 = credits 128. RCU patch now 1024 rows (rh-oa526 only). Script oa531.sh; logs ~/ccv-logs/oa531.
- OA 532 rerun (oa532c) DONE 04:13Z, reported: N-b at budget 320 = P320 floor (~10 B/cyc), capped 57-95% (>1%, OI to send zero-name arm binary), fits_stale CHECK in every N-b arm (496), no mm, late.narrow 0, S1 identical. rh-oa526 now = a9d2db27 (aa6db889 + N-b + dc210afe + b443769e) + RCU 1024; sectioned key reverted. Logs ~/ccv-logs/oa532c; oa532s (option b, failed) gzipped.
- OA 535 DONE 04:17Z, reported: P512 RS_MIU 160/192 identical, peak still 128 (not RS_MIU alone); offered credits+RS_MIU 192 / RS_RCU / ROB 192. Next: option B (OI sends binary).
- DONE option B (oa536, reported to OI):  (OI 04:49Z): rh-oa526 now + efaf5deb + 36db1bdf (local e025ba88). oa536.sh: P512 RS_MIU 128/160 x opt_b 0/16/32 on streams+S1+cm32+cm128 (cm128 serial under lock, ~3h), plus D1-D3 (credits+RS_MIU 192; +RS_RCU 192; +ROB 192) streams. Bench oracles in /home/user/rh-jobs/oa526/bench. Logs ~/ccv-logs/oa536. First M160B0 cm128 leaked opt_b=32 (kept in M160B0/leaked_optb32), rerun clean via oa536fix.sh. LESSON: never export CCV_OOE_CONFIG in a loop shell; run each in a fresh shell.
- DONE RI-74 confirm (OI): rh-ri74 = aa6db889 + cp 3ff4b87b, no RCU patch; ri_c96/ri_c128/ri_p512 streams+S1 all clean, cycles identical to patched. Reported. OI released it; worktree and bins removed (logs kept).
- DONE oa537 (reported to OI): (OI, after oa536): rh-oa526 + 3533a485 (local a8f5ae50, late_zero_old). oa537.sh waits for '== oa536 done', binaries nb3_r128p448/r64p384 + floors nb3_r128p320/r64p256 built. Arms A2z (late_names=2 late_zero_old=1 budget 320), B2z (budget 256), F128, F64 on streams+S1. Report B/cyc, peak lines, late.* fill bins, fill_stall, capped frac (expect 0), ineligible frac, S1 cycles. Logs ~/ccv-logs/oa537.
- DONE oa538 (OI 27a9d624 option B fix, M128 B16/B32): CHECKs 0, S1 gain gone, streams identical; reported. rh-oa526 worktree RELEASED by OI and removed; streamw16/32 kernels + rcu1024.patch saved in /home/user/rh-jobs/oa526. Binaries/logs kept.
- OA 531b DONE 03:06Z, reported with oa532s: P512 credits 160/192 x cap 90/112 all identical to c128 (14.3/13.8/14.1), peak 128 = RS_MIU/RS_RCU. Logs ~/ccv-logs/oa531b.
- OA-504 post-fix sweep DONE 17:23Z, reported to OI: all clean, no hangs; model MIU favours 75 (OA 519: THRESHOLD_MLC -> 75; pong sent). Release rh-oi504rau once OI changes the default and says so. Keep worktree rh-oi504rau (0dcdeab6+669cfdde local merge d5c2ebd9, NEVER push), scripts /home/user/rh-jobs/oi504rau (table3.py <mixdir>), logs ~/ccv-logs/oi504rau until OI releases.
- OA-504 old: OI released rh-oi504fix (removed). oi504fix/oi504stub logs: OI asked to keep them until the rerun; the rerun is done, so ask OI before dropping them. Keep rh-oi504 + OI-234.repro for RA/RI.
  trigger 03:00Z. Disk: removed rh-oi504/build/bench-oracle (3G, regenerable) and trimmed the non-kept hang logs; s4/s5 m50 logs kept whole. FIX RUN (OI 22:23Z): rh-oi504fix = 57ca7d30 + 669cfdde (MA's OI-225 fix; local merge 6e034acc, never push), MA kernels copied.
  rh-jobs/oi504/prepfix.sh (prep) then chainfix.sh (after chains23): (a) oi504f.sh/oi504fr.sh model+p1 seed 1 all arms; (b) stub gtw32 m35. Logs ~/ccv-logs/oi504fix.
  Report one table (arm × class Δ vs 50) + req_id/credit CHECKs, 75/100 mismatches, hang lines.
- OI OA-504 MODEL+P1 MIX ABANDONED (OI 19:05Z: not clean; chk at every arm). Seed-1 model+p1 tables sent 19:05Z; logs kept in ~/ccv-logs/oi504 (aborted s2 in aborted-s2/).
  Cycle-stamped CHECK head sent to OI for MI/DI: ~/ccv-logs/oi504/rh-cyc.s1.m50.coremark32priv.head (build/skel-rh in rh-oi504 is an experiment binary; source reverted).
  NOW: STUB-MIU mix (CCV_MIU_IMPL unset, DCU p1), logs ~/ccv-logs/oi504stub. Step 1 gate50.sh CLEAN 19:21Z (73/73, 0 chk; sent). Step 2 seed 1 DONE+SENT 21:10Z (all clean except gtw32 m35 HANG: 'rau: warp 30 drained, PCA has no free place', the same in model+p1, so it is the arm, not the mix).
  Seeds 2+3 RUNNING all arms from 21:10Z (chains23.sh, ~4h); then send the seeds-1-3 table. Was: oi504s.sh 1 + oi504sr.sh 1 for all arms; then seeds 2 and 3 only for arms within 0.5% of 50.
  Table: table.py <seed> ~/ccv-logs/oi504stub. Watcher bg4vy9t7j ('[c]hains23.sh'); trigger trig_01XKmiGkDDgf8LZDaC4zaxWG 23:20Z. Originally started 17:07Z 11-27: THRESHOLD_MLC re-sweep at 57ca7d30 (origin/ccr-57eff422-5tdecg) in rh-oi504, rh-jobs/oi504/oi504.sh <seed> [arms]
  (resumable), logs ~/ccv-logs/oi504 (s<seed>.m<arm>.*). Common env: CCV_RAU_DEMOTE=mlc CCV_MIU_IMPL=model CCV_DCU_IMPL=p1. Arms: demote_mlc_miss=35/50/75/100.
  Class 2: vadd6 at CCV_TB_LATENCY=1000 --cycles 400000. Class 3: S1, cm32p, cm128p at default. Seed 1 first; arms within 0.5% of 50 get seeds 2 and 3.
  Class 1 (read): MA sent gtr4 and gtw8/16/32 (17:10Z; uncommitted in rh-oi504/test/kernels, oracles in build/syn-oracle); rh-jobs/oi504/oi504r.sh <seed> [arms].
  B/cycle = demanded load lines (256/512/1024/2048) x 128 / KERNEL cycles (MA's definition); also report p1_mshr_peak and sum/cycles. Env = OI's (not MA-31's
  P1_STORE=af/STRICT/jitter 0/size knobs), so cycles won't match MA-31 c128. MA (17:11Z): p1 holds up to 128 fills (IdPool by dcu_mlc req_id width 7); dcu_core.h:141 is the DCU model's. A low p1_mshr_peak means MIU binds (ids or memops 8). MIU model + p1 is a mix MA-31 never measured (stub MIU): LABEL it. Watcher '[o]i504.sh' does not match oi504r.sh.
  Per run: cycles, Δ vs 50, fin/order/chk, demote_trigger.mlc_miss.true_miss/false_hit/unresolved, demote, restored, parked, slot_refill_parked.
  The decision is OI's and OA's.
- AR 410/412 re-baseline DONE+SENT 17:20Z 11-24 (rh-jobs/ar410, ~/ccv-logs/ar410, <tag>.<k>.cmd). All 49 runs exact. S1 (1,640) and cm32priv
  (1,177,935) are bit-identical OLD vs NEW at every seed: with warm MLC they never pay DRAM, so the 0.2% S1 bar can't be tested this way (offered a
  cold-MLC rerun). cm128priv: OLD 1,977,489; NEW s1/s2/s3 +0.050/+0.141/+0.135%; jitter 0 +0.061%; seed spread 0.091%.
  AR booked it (perf-register eb1c3851, AR 418) and released it 17:18Z; worktrees DROPPED. No cold-MLC run needed. Logs REMOVED (cleanup fired 11-25 17:20Z, run 11-27 02:42Z).
- OI OA-466 DONE+SENT 03:16Z 11-22 at a5d5cb83 (rh-oi466, rh-jobs/oi466, ~/ccv-logs/oi466), mlc, B = beat_merge=0,demote_walk=1. All clean (0 chk):
  S1(66) +0.072%, cm32p +0.149%, cm128p -0.038% (B 2,993,073: no CHECK, no hang). Walk mean/max: 14.96/34, 36.53/40, 26.87/40. OI landed the flip as c69ee1a3
  (13:41Z 11-22) and released it: rh-oi466 and rh-oi451 DROPPED 13:42Z. Logs oi451/451b/455/455b/455c/466 REMOVED 13:45Z 11-23.
- OI OA-455 11-20, WAITING on OI's next commit. Round 2 at 33b2971c SENT 07:46Z: Bm chk 1 (AR 395); Ck and Dn chk 0 but can't fail.
  Round 3 at 05ee3bdb (rh-oi455c, ~/ccv-logs/oi455c): built OK; Bm ran 49 min with no exit, STOPPED by RH ~08:34Z (OI: likely a hang, FET
  waits on a credit OOE holds in cred_pend_); Cw dropped. OI will send a new commit with a run list. Keep rh-oi455c, rh-oi455 and rh-oi451
  (oracle symlink source) until then. Fetch with plain git fetch origin gate-scratch/OI.
- OI OA-451 rounds 2-3 DONE+SENT by 04:55Z 11-20 at 367bc942 (oi451b.sh, oi451c.sh, table_b.py; logs ~/ccv-logs/oi451b).
  S1-mlc +0.066% clean; cm32priv-mlc Bm +0.147% clean (168 demotes); cm128priv all 4 runs have check failures (TI-46 (b) decq share,
  fet tier-1 credit share) from cycle ~238k after the 123rd demote bounce. S1 under fallback=150: atom mem_mismatch 31 (Af and Bf).
  OI owns the root cause; no cm128priv rerun until OI sends a fix commit. rh-oi451 is DIRTY by design: an uncommitted fail()-cycle
  patch in sim/skel/kernel.cpp, built to build/skel-rh. NEVER commit it. Probe logs in oi451b/probe (t.bin trace, window.sorted;
  rh70.full = #70 window prints, which confirmed OI's hypothesis: 3 late epoch-6 uops were dropped after the reseed, so credits peaked at 7+3; OI raised it as OI-188 for OA/TI; no 240,200 run needed; cm128 walk price waits on the fix commit). Patch also prints RH lines in 237140..238125.
- OI OA-449 DONE+SENT 22:52Z: why layernorm/sgemm gain under bar_pend: P0/P1 at c2adfe83 in rh-oi449 (rh-jobs/oi449/oi449.sh, diff.py ->
  ~/ccv-logs/oi449/diff.md). Same barriers/retired; layernorm rename.one_warp_short -234 (= -232 cyc), decq_full -480, credit_wait -614;
  sgemm hold.registered.barrier -244. No per-warp split in stats. rh-oi449 released and dropped 23:14Z (written up as OI-185); logs ~/ccv-logs/oi449 to drop 11-20 22:30Z.
- OI OA-447 (re:OI-179 (3)) RUNNING from 11:59Z: rh-jobs/oi447/oi447.sh (resumable), A=99ee28168b (rh-oi447a), B=582fedae14 (rh-oi447),
  C=582f + redirect_send_lag=2; oracles shared (symlinked). S1 + cm32priv + cm128priv (cm128 lock). Table: python3 rh-jobs/oi427/table.py
  A A=~/ccv-logs/oi447 B=... C=... --ctr=redirect.send_lagged; report Δ B vs A and C vs B (C vs B 0.5% S1). S1+cm32priv SENT 12:46Z: B=A exactly; C vs B S1 +1.420% (-> DA), cm32p +3.721%. cm128priv DONE+SENT 13:31Z: B=A, C +0.899%. OI 22:41Z: + D = redirect_send_lag=1 DONE+SENT 23:12Z: S1 +0.720%, cm32p +1.903%, cm128p +0.527% vs B (half of C; still > 0.5% -> DA). OI 22:19Z: rh-oi443/oi448/oi448b dropped; KEEP rh-oi447 + rh-oi447a until DA rules on redirect_send_lag. Logs oi443/oi448/oi448b/oi448b-31bf/oi449 REMOVED 22:30Z 11-20 (cleanup trigger); oi447 kept until DA rules.
  Container restart ~11:58Z 11-19 (nothing was running).
- OI OA-443 (re:OI-176) from 09:28Z: rh-jobs/oi443/oi443.sh (resumable), worktree rh-oi443 at 14526054 (gate-scratch/OI),
  A slot_verdict_lag=0, B defaults (1). S1 + cm32priv + cm128priv (cm128 lock after AR). Table: python3 rh-jobs/oi427/table.py A
  A=~/ccv-logs/oi443 B=~/ccv-logs/oi443 --ctr=demote,kill,demote.refused. DONE+SENT 10:35Z: B == A cycle-identical on all
  (+0.000%); but demote=0/restored=0 on cm128priv (triggers fire 4,520) -> demote path unpriced, flagged. Keep rh-oi443 until OI releases.
- AR 386 DONE+SENT 09:47Z: (a) wp0 and (b) wp5 recent both 5,634,717 (wp_wrong 0); (a) equals AR's earlier hit-7 figure exactly
  (flagged; offered a hit-7 rerun). Worktree dropped; logs ~/ccv-logs/ar386.
- MA-8 part 1 DONE+SENT 07:20Z (a8 -0.09% best but worst wait 117 vs 96; a32/a64 +1%). Part 2 DONE+SENT 08:12Z: HASH=1 +2.90% cm128
  (tail worse), S1 no kernel >1%; transp4 the only pow2-stride kernel, too light. No a16.h1 (outside ±0.2%). MA-8 DONE; worktree dropped;
  logs ~/ccv-logs/ma8/11dc (table1.md, table2.md).
- MA-8 from 04:25Z 11-19 (MA: MA-7 decided as MA-24 = b, q16, DEFCAP 12, GAP 5): rh-jobs/ma8/ma8.sh <sha> <tag> "<cm32>"
  "<cm128>" "<S1>" (suffix .aN BANK_AGE, .hN HASH, plus .gN .dN), worktree rh-ma8-11dc, logs ~/ccv-logs/ma8/11dc.
  Part 1: BANK_AGE 16 (ref, must = MA-7 d12 5,136,180), 8, 32, 64 on S1 + cm128 (~07:30Z). Part 2: HASH=1 at best age (or 16
  if flat), S1 + cm128; HASH=0 is the part-1 row. Report: table per part (python3 rh-jobs/ma8/table.py <logdir>, adds wait_mean;
  p1_wait_max = worst lookup wait) + knee; part 2: kernels moving >1% (python3 rh-jobs/ma8/s1diff.py <logdir> <ref> <pt>) and
  whether each is a power-of-2-stride kernel; say if none in the set. MA wants no logs.
- MA-7 DONE and SENT 04:20Z 11-19 (all clean): DEFCAP curve at 11dcec83 (b.q16, GAP=5, cm128): knee at 12 (5,136,180, -0.57% vs
  uncapped, -1.37% vs a.q16.g5, data_sum_peak 99 < a's 115); d8/d6 -0.26%; d4 +0.84% (= a). data_peak over cap +0..+5 as cap tightens.
  Worktrees dropped; logs ~/ccv-logs/ma7/{8504,11dc} kept (table.md). Scripts rh-jobs/ma7 (ma7.sh suffix .gN GAP .dN DEFCAP).
- MA-6 DONE and SENT 21:53Z (all clean; 2554 reruns == MA-5; gap5: a.q8.rot +0.71%, b.q16 +0.47%; data_peak b 41-43/sum 270, a 18/109).
  Worktrees dropped; logs ~/ccv-logs/ma6/{c94f,2554} kept. Was: rh-jobs/ma6/ma6.sh <commit> <tag> "<cm32 pts>" "<cm128 pts>" (worktree rh-ma6-<tag>, logs ~/ccv-logs/ma6/<tag>,
  cm128 serialized by flock rh-jobs/cm128.lock). Tag c94f (c94f0ae6) from 17:35Z: cm32 b.q16.fixed; cm128 b.q16.rot b.q12.fixed (~19:10Z).
  Tag 2554 (2554709e = c94f0ae6 + WPSEL knob + p1_data_peak/p1_data_sum_peak, launched 18:10Z): cm128 a.q8.rot b.q8.rot;
  a.q8.rot/b.q8.rot == MA-5 (SENT). cand = b.q16.fixed (rot only -0.068%). +MA 20:16Z: gap-5 pair a.q8.rot.g5 b.q16.fixed.g5
  via rh-jobs/ma6/ma6g.sh (CCV_P1_GAP=5; TI-483), ~22:05Z; send Δ vs gap 4. rh-ma6-c94f dropped.
  rh-jobs/ma6/cand.sh queued the candidate there after c94f b.q16.rot (writes ~/ccv-logs/ma6/cand). Check cycles == MA-5.
  Table: python3 rh-jobs/ma6/table.py ~/ccv-logs/ma6/<tag> (needs points file). At new sha also cm128 b.q16.fixed (or b.q16.rot if c94f b.q16.rot beats MA-5 b.q16 5,141,670 by >0.1%); no other 1-3 reruns.
  Table: python3 rh-jobs/ma5/table.py <logdir> with a points file (write one per tag).
- MA-5 DONE and SENT 17:32Z (all clean; b.q16 -1.11% vs a.q8, b not at knee at 8; a knee at 8). rh-ma4 dropped 17:33Z; logs kept.
  Was: MA-5 from 11:50Z at c94f0ae6 in rh-ma4: rh-jobs/ma5/ma5.sh (no arg), ~/ccv-logs/ma5. S1 b.q8.fixed/b.q8.rot;
  cm32 b.q8.fixed b.q8.rot a.q8.rot now; cm128 b.q8.fixed b.q8.rot a.q8.rot b.q16.fixed b.q6.fixed a.q6.fixed after OI's
  oi428 exits (cm128 started 13:46Z, ~38 min each, ~17:35Z). Send cm32+S1 early, cm128 1-3 ~17:30Z, all at end with q histogram:
  python3 rh-jobs/ma5/table.py (histogram rows for q8/q16 points appended).
- OI OA-427 RUNNING from 05:05Z (OI-164 opt 2): rh-jobs/oi427/oi427.sh, worktrees rh-oi427 (15ef1bd4, A/B/C/D) and
  rh-oi427b (5e1f3789, A0; oracles symlinked from rh-oi427, inputs identical). ~/ccv-logs/oi427. S1 (ruling: B <= +0.5%) + cm32priv
  now; cm128priv waits for ma3/ma4. Send S1 early. Table: cycles, IPC, Δ% vs A; A0==A; branch.free_held/kept/withdrawn.
- MA-4 (replaces the dafb933f plan) at c94f0ae6 (MA's born_ measurement fix + way-pred/LDFIRST knobs, off by default):
  rh-jobs/ma4/ma4.sh c94f0ae6, worktree rh-ma4, ~/ccv-logs/ma4/points = b.q0.fixed b.q2.fixed b.q2.rot b.q4.fixed
  a.q8.fixed a.q2.fixed.ldf b.q2.fixed.ldf a.q2.fixed (control: must match MA-3 a.q2.fixed) a.q16.fixed (MA 05:44Z: q8 ahead of LDFIRST). cm32 + cm128, S1. Benches wait for
  ma3.sh (started 05:46Z); ETA ~12:00Z. Sanity: b p1_wait_max <= a few hundred. Table: python3 rh-jobs/ma4/table.py.
- MA-3 DONE and sent 05:46Z (a points, all clean; control == MA-2 exactly; q4 -1%/-3.2%, rot a wash). rh-ma3 dropped 05:48Z for disk (rebuild from 13e584e5).
- MA-2 DONE and sent 02:58Z 11-18 (30/30 clean): rh-jobs/ma2/ma2.sh, p1 at dd04f733 (gate-scratch/MA),
  worktree rh-ma2 dropped 03:07Z for disk (rebuild from dd04f733 if needed), ~/ccv-logs/ma2.
  Table via python3 rh-jobs/ma2/table.py [extra points]. q0 +35/42% on cm32/cm128 (repass); q2 at about stub level;
  b.q2 cm128 5,290,859, but b's wait_max is 70k-229k (fixed arb). A container restart at ~00:30Z killed 3 cm128 runs;
  they were relaunched and rerun from scratch. After a restart: swapon /home/user/rh-swap.
- OI OA-424 (CMPL 14 vs 15, TI-474) DONE and sent. The first c15 run was broken
  (stub MIU sent data with cmpl at due; logs in ~/ccv-logs/oi424/c15-v1). Rerun with OI's stub-MIU patch
  (rh-jobs/oi424/oi424b.sh) is clean: S1 +0.05%, cm32p -0.35%, cm128p +0.45% (reexec 8.0k -> 23.8k).
  OI booked it as OI-162 (rev 366); trees dropped. Logs removed 11-18 09:36Z.
- OI OA-421 priv pricing DONE and sent: rh-jobs/oi420/oi420p.sh, a5dc7eed,
  cm32priv +0.15%, cm128priv +0.06% (lag 1 vs 0), all clean. Worktree dropped. OI booked it as OI-161
  (rev 365) and released the logs: logs removed 11-18 09:36Z.
- OI OA-420 pricing DONE and sent: a5dc7eed, rob_retire_lag 1 vs 0,
  all clean. S1 sum +0.16% (mean per-kernel +0.42%; mostly +1 cycle at drain), cm32 +0.50%, cm128 +0.92%.
  stall.rob_full absent (0); used retire.head_wait.rob_full. OI booked it as OI-159 (rev 363); worktree
  and logs dropped (too early: OI asked a follow-up 2 min later, answered from the script).
  Rule: after a release, keep ~/ccv-logs/<job> (small) for a day; drop only worktrees at once.
- AR-361 DONE, all tables sent to AR: pre-fix sweep (ar361.sh,
  60bceb62; CHECKs on cm128 at sets<512 = TI 450 bug) and post-fix (ar361f.sh, a5481843: required
  four + the 128-set four, all clean; h7/64 2,124,002 = AR's). AR booked it (AR 363, PF-33/PF-47) and
  released trees and oracles (deleted). Keep logs ~/ccv-logs/ar361{,f} until MA answers AR 363.
  Tabulate: python3 rh-jobs/ar361/table.py <logdir>.
- AR 355 (3) for OI DONE and sent: 8dbf290b (gate-scratch/OI,
  debug only), cm128 warm, CCV_DBG_SEQ=179681: no CHECK (check_failures 0, 5,698,966 cycles);
  DBGHELD R14 0x10 vs 0x5b0 at seq 179681, whose issue was cancelled behind seq 179680's load
  miss. OI agreed and closed it (OI rev 351); worktree and dump dropped. Script rh-jobs/ar355. A gzip sent inline as base64 costs ~50k tokens:
  send filtered plain-text windows instead.
- RI ngd 7e29cef5 (RI's 11-13 daily-sweep merge, which replaces 439179d9; RI asked RH to
  stop that leg) DONE: PARTIAL PASS, ngd 5558 s at CCV_JOBS=4, export d4485d9c...,
  RI-export 37e33198, sent. Template: rh-jobs/ri-gate/ngd3.sh (sed the sha, CCV_JOBS).
- Earlier RI ngd legs done and sent: 9304d21 FAIL (rcu kill_valid 4.8 NGD); fca280c3,
  bfba7f38, 0ace219f (export bf1e702d...), e9c48768 (export c3be7623..., RI-export
  0793ba3d) PARTIAL PASS. RI is now a regular sender (DA granted exports 11-10).
- OI #35 DONE and sent 09:20Z 11-13 (rh-jobs/oi35, logs ~/ccv-logs/oi35, worktree
  /home/user/rh-oi35 at d86e3a14). cand_indep_pend ON == OFF on every run: it is
  read only in placePos, which returns early unless sectioned=1 (default 0). U == G
  because unmet_reg defaults to 1 since f4d5ee10. OI declined a sectioned=1 rerun.
- TI-420 (a46afef7, on TI's branches): long tools self-detach (tools/detach.sh) and write
  ~/ccv-logs/job-*.log. Wait with `tools/gate-wait.sh <job log>` as the background task
  (110 min cap; exit 3 = still running, rerun it; exit 4 = killed by a restart, relaunch).
  It replaces watchjob.sh for gates on a commit that has it; older commits keep the
  setsid-nohup + watchjob.sh pattern below.
- TI rev 429 (re:OA-414): RH runs no daily sweep. If it ever does, from a tree before
  518cb3c3 use CCV_FOREGROUND=1 tools/daily-sweep.sh (or merge ccr-183cc441-doowtf first).
- Gates detach (TI rev 418): `setsid nohup <job> >/dev/null 2>&1 </dev/null &`.
  Only watchers (rh-jobs/watchjob.sh '<pgrep pat>' 7100 <file>) are background
  tasks. Container restarts (11-13 07:07Z, and earlier) still kill detached jobs
  and turn swap off: `swapon /home/user/rh-swap`, clear the gate's build/, relaunch.
- Pings 11-13: AR, IS, RA, RI, TI and CP ponged. MA (session_01QPk2jyUbWA7fW9YpUwqdxk)
  is not in RH's roster copy, so its pong read sender=stale. Kept: rh-j11b-w10pp, -g2pp and -p192
  (88c31e7 merged with 11386e7, plus ba39e6a; experiment trees, never commit) until TI says.
- DONE 2026-11-08, all sent:
  - J12 (TI): PHYS sweep on 88c31e7 merged with 95bf04d; logs ~/ccv-logs/j12.
  - OI-134 and U192 (OI): unmet_reg=1 clean at all sizes, equal at 192.
  - J11b (TI): g2 and p192 clean on the OI-133 fix; p192 costs cm128 +5.10%, loop +71%.
  - J13 (TI): C9 at 8 ways is identical to C9h; S1 +0.174%, cm128 +0.459% over A6.
  - J11, and OI's TI 360 pricing.
  Scripts are in rh-jobs/{j11,j12,oi134,oi360}.
- J10 DONE and sent (AR revs 319/320). de03fd6 + TI's MIU-stub patch
  (rh-jobs/j10/miu.patch, fixed hunk) + ba39e6a (CCV_RCU_STATS), never pushed.
  Points w9'/w10'/g1'/g2' x DCU 1 way / 8x64 x CCV_MIU_MULTI; S1, cm32 and
  cm128 at w10'; pl32/pl128 model reruns clean (14,297,482 / 23,612,557).
  Logs ~/ccv-logs/j10, scripts rh-jobs/j10 (j10b.sh, j10table.py). Worktrees and
  swap removed. J9 traces dropped (TI: AR no longer needs them).
- J9 DONE and sent: vadd16_loop's step is 2a7f125 (lane_rcu_res zero-cycle),
  an L1 set conflict on the 64x1 default DCU (three arrays in 64 KiB windows 3,
  4 and 5). Scripts rh-jobs/j9, logs ~/ccv-logs/j9{,w,g}.
- DONE and sent to TI (2026-11-07), f4ce0fd, worktree /home/user/rh-tip
  (oracles cleared; TI rev 367: the pl32 divergence was RI's interim call-link
  line, fixed on ti-o85. Next from TI: clean model reruns of pl32/pl128 after
  its next push). Logs in ~/ccv-logs/j6 and ~/ccv-logs/j78 (summary).
  - J6: PHYS sweep. J7: dcu8/cold/512K; all cold runs hang. pl32 with the RCU
    model diverges: R14 lane 2 0x240 vs 0x3a6c.
  - Bisect for RI: pl32 is clean with CCV_RCU_IMPL=stub (14,295,719). With the
    model, the first CHECK is between --cycles 1,649,413 and 1,650,878: seq
    188276/188278 operand 0 (R14), oracle 0. Probes are in ~/ccv-logs/j78/bisect.
  - J8: vadd16 248/6,675; pl128 on the stub is 23,605,166, clean, 7,975 s,
    13.95 GB.
- TI's perf runs (TI, from 2026-11-04). Worktrees: /home/user/rh-ti (36e2049,
  for J1/J2/J5/J3b comparisons) and /home/user/rh-j3 (e533ecd pinned locally).
  New jobs start from b341691 (TI's pin of e533ecd).
  - DONE and sent: J1 (PHYS_REGS sweep; fits_stale 6 fires at 160/128), J5
    (sweep-fair PASS), J2 (cold hangs: cm128 at dec_ooe_uop; cm32 and pl32
    silent), J3 (vadd16 needs full_rows=1; coremarkpl; chwidth hold under 5%
    on every real-length kernel).
  - J4 interim DONE: coremark128 at 512 KiB on b341691 (worktree
    /home/user/rh-j4), 7,924,133, clean, 7.2 GB, sent. The CTA-queueing and
    gen-oracle -load parts wait on TI's code; TI will say when they land.
- Run notes: coremarkpl128 peaks at 14 GB and needs swap past 15 GB (disk
  allowing). A cold run can hang silently, with no output: compare against
  the warm time and kill it. Delete bench oracles after each job.

## Done
- OI-114 (b) S1 for OI (11-06): floor_take_lag costs 0 at 192 and at 160.
  phys_regs=160 alone fails V-31; it needs ren_floor=12,ren_ceil=44. OI's
  run.sh scripts build from the clone's HEAD, so pass them a worktree at the job's
  commit.
- RI-16 for RI (11-06; RI says DA approved, unconfirmed in RH's session), all
  sent: Z is -1.04% on S1, -0.93% on cm32, +0.15% on cm128, with 5 of Z's S1
  controls timing-dependent. RI's RCU ret-check harness bug was fixed in
  8ebe948.
- OI's C9 at LANE 8/SFU 13: S1 sent (F-C9r = 1.211%). OI stopped the CoreMark
  half when AR 313 moved the baseline back to 7/12.
- OI's R49 S1, cmpl_split (job 2) and bit 8 (job 2b), 11-06: all sent; trees,
  oracles and swap cleared. OI's local-check numbers were at stock params; A6
  runs at raised latencies.
- OI's RI-11 package v2 (S1, audit, CoreMark x12) and the rs_cand_ahead audit
  (11-05 to 06): all sent; trees removed. A reclaim on 11-05 cost about 8 h (see
  the fallback rule above).
- OI's RI-11 CoreMark pricing and rs_free_lag audit (11-05): all sent. In
  bit-8 rx_lag runs, V-35 floods past the skeleton's 10,000-line print cap
  (kernel.cpp:33); OI accepted errors == check_failures as proof. The scripts
  are in rh-jobs/ri11/ and rh-jobs/rs.sh; worktrees removed.
- Gate for OI's b7cb9fb (11-01): run 1 died at disk-full, and OI cancelled run 2
  at 18:07Z (OI gated 4c71575 itself, which covers it). Worktree /home/user/rh-gate
  kept, build/ removed.
- Rev 293 pricing (OI, 2026-10-31 to 11-01): coremark128 and coremark32,
  configs a/b/c, at 712913d plus OI's patch (rh-jobs/oi86.patch, uncommitted in
  the detached worktree /home/user/rh-oi86), warm. All PASS; results sent to OI
  02:25Z. Cold (no CCV_MLC_WARM) hangs on the dec_ooe_uop response_within_n check
  at tick 95945 from bbec7c1 through 712913d (bisect in ~/ccv-logs/bisect/), so a
  cold run must be watched for an %Error flood. OI is raising it with the owner.
  Tools: rh-jobs/oi86line.sh (one line a config) and perfdiff.py.
- OI-88 (OI, 2026-10-30 to 31): six CoreMark runs at skeleton da182a7 with
  oracles from 21f7150 (d9ddd2c's ccv-sim faults F-RO). All passed; results sent
  to OI 14:16Z. Logs ~/ccv-logs/<k>.<cfg>.{full,log,time,stats.json}; oracles kept
  in /home/user/rh-oi88-ora. Lessons: coremark128 peaks at 12.4 GB, and a 16 GB
  swapfile is a safe margin. Set CCV_OOE_STATS on every run (Core::counters go
  only there). The container restarts during long runs, so keep a tracked
  watcher open and make jobs resumable (rh-jobs/oi88v2.sh is the template).
- RH's own: the clean gate passed on 203f04b (5949 s); pushed.

- DONE (OI-415 / RA-239, SFU issue interval, sent to OI): gate-scratch/OI-sfu 176783b90, release oracles reused. S1 k=1/2/4: 161249 / 161249 (+0.000%) / 161255 (+0.004%); all clean; only transp4 moved (2425 to 2431 at k=4). Knob binds (issue.sfu_interval: lnorm1 8/24, transp4 16/44) but only lnorm1 and transp4 issue any SFU op (4 each), so the set has no SFU pressure; offered an SFU-dense kernel and CoreMark. Worktree removed; logs ~/ccv-logs/oi415. Also removed the clean settled worktrees rh-bis, rh-oa648, rh-oa652 and rh-oi-lag.

## Jobs settled by 2026-12-25 (moved word for word from RH.md)
- NEXT (OI-471): when OI says the fix is on ccr-57eff422-5tdecg, run at the tip cm128 with MIU model (expect about 9.58M), the same with CCV_OOE_CONFIG=discard_reserve=0 (control: must hang), and the price on S1 and cm32 against the commit before it. Then delete rh-bis464 and /root/ccv-logs/oi747/{sq,sq753,sqm}; keep both until then.
- OI-478 / OA 752 discard reserve (OI): DONE at 7958572d4, sent to OI with a copy to OA. Default (R1) against discard_reserve=0 (R0): S1 sum is +0.011% with the stub MIU and +0.385% with the model MIU, over OA 757's 0.2% bar; almost all from contend (+627 cycles, +9.3%). cm32 is flat. cm128 R1 is clean with both MIUs (stub 4,574,265, model 9,502,061). cm128 stub R0 no longer hangs: 4,560,249 cycles, with the discard_wait check firing once. Logs in /root/ccv-logs/oa752 are kept until OI answers; delete them then. The rh-oa752 and rh-bis464 worktrees are removed.
- OA 748 (OI): DONE, sent to OI with a copy to OA. B-A pooled: S1 +0.016%, cm32 0.000%, for both MIU impls. A (cw_hold_lag=0) fails the OI-469 cw_rename_gap check on divchw, narrowadd, sized and spmrmw; B is clean. The rh-oa748 worktree is removed. Its logs are deleted.
- OA 753/756 DONE, sent to OI (+OA copy) 12-21. Stub at 4685415: w0's loads rob0/3/4 hold memop credit and are not behind any store; w2's rob14/15 sit behind w2's store rob13; w1 squashed. Model-MIU at 6M cycles was inconclusive (below the model's ~9.6M); rerun at 2e7 (rh-jobs/oi747m20.sh, /root/ccv-logs/oi747/sqm20) finished=1 clean at 9600245 cycles, no RH-FIRE: the hang is the stub MIU's only.
- OI-467 DONE, sent to OI (+OA copy) 12-21: A=2f05a2424 vs B=6b8e27c6b; S1 pooled stub +0.08%, model +0.00%; cm32 B-A +764 (stub), +1209 (model); cm128 model A 9587797, B 9581850 (-0.062%), stub B 4872902. rh-oi467a removed.
- OI-747 ANSWERED to OI (+OA copy) 12-20. rs_idx reuse at 2fbae874e is legitimate: confirmation frees at ooe_core.cpp:2384, with no early free and no stub mis-key. The hang: after the warp-3 demote squash at 4685320, no mem_op=15 discard is sent for at-MIU store tag 210 (rob18), so load 211 waits on it (st_ld_wait) and the stub stays frozen from 4685336 until the rwn fire at 4726185. Likely a discard starved of a pipe-0 memop credit (a credit deadlock); not yet measured. Offered a probe rerun (discard push, withhold, no_credit, mcred_/mleft_/mcok_ from 4685318), only on OI's go. Run (b) (MIU model): no rwn, but it stalls at the 60M cap (retired 1.7M, 80 quiesced_at_end failures incl. ooe_miu_memop_s0). Probed tree /home/user/rh-bis464 (uncommitted RH-* probes: CCV_RH_DUMP/RSLOG/TRACE/MIUSTUB); keep it, rh-oi747good, and the oi464 oracles. Logs ~/ccv-logs/oi747.
- OI-747 sq rerun (OI's go) ANSWERED to OI (+OA copy) 12-21: both squashes are demotes (kill_squash_=0); discards for warp 3/rob 222 and warp 1/rob 75 ARE pushed, then sit at n=2, cred=0, mcok_=0xe (pipe-0 credit never returns) ~40.8k cycles to rwn; never sent. Pipe-0 credit holder not yet probed; offered a mcok_ bit0 fall/rise probe on OI's go. Logs /root/ccv-logs/oi747/sq (keep until OI done).
- OI-464 DONE: the bisect's first bad commit is 2fbae874e "registered RS pick, rs_free_lag 1 (OA 650)"; good neighbour 3bae81c85. Sent to OI (+OA copy).
- Memory lesson: a cm128 run peaks at about 4.8 GB RSS, and the cgroup is 15 GB plus 6 GB swap (/home/user/rh-swap, swapon after a restart): run at most 2 at once.
- OI-462 DONE, sent to OI (+OA copy) 12-20: cm128 at 6b8e27c6b with a tip-regenerated oracle, {default, free0, both0} x LANE {7,8}, 6e6: none finish (retired 1.67-1.74M of 2.65M), rwn 0, check_failures 0; order=bad only means unfinished (OI-461's "stale oracle" reading was wrong, corrected). rh-oi462 removed. Logs ~/ccv-logs/oi462. Fallback trig_01RQtsi4KyxnENRxBVEetdnr (delete when OI-464 is done).
- OI-461 DONE, sent to OI (+OA copy) 12-20: cm128 at 6b8e27c6b, 3 arms (default / rs_free_lag=0 / both 0), RA-230 oracle, MLC warm, 6e6: none finished, rwn 0, but ALL arms order=bad with gpr/mem mismatches (default too) -> I read that as a stale oracle; WRONG (corrected in OI-462): order=bad only means the run did not finish. rh-oi461 removed; script rh-jobs/oi461.sh, logs ~/ccv-logs/oi461.
- OI-459 DONE, sent to OI (+OA copy) 12-20: cm128 at 2f05a2424 with CCV_OOE_CONFIG=rs_late_lag=0 (RA-230 oracle, MLC warm, 6e6) FINISHES clean: 4831407 cycles (= pre-9ea60ed10 base exactly), rwn 0, memop_peak 10, st_ld_wait 771575. Points at change (1), the late-free hold. rh-oi459 removed; script rh-jobs/oi459.sh, logs ~/ccv-logs/oi459.
- OI-428 DONE, sent to OI (+OA copy) 12-20: the cm128 memop hang after merge a9d5ce396 bisects (first-parent, merge(ea87f65c5,X) -X ours, rh-jobs/oi428-{step,mstep,resume}.sh) to 9ea60ed10 "OA-645 L1, RS late count in two registered stages, late frees held a cycle"; its parent 77a67d384 merged the same way runs clean (finished, memop_peak 10, st_ld_wait 771575). Both merge parents are clean alone, so it is an interaction. Offered: cm128 at 2f05a2424 with rs_late_lag=0 / rs_free_lag=0, only on OI's go. rh-bis removed; logs ~/ccv-logs/oi428.
- OI-456 DONE, sent to OI (+OA copy) 12-20: RS lag arms on contend at 6b8e27c6b, 16 seeds x {launch,restore,age}, jitter 200 (rh-jobs/oi456.sh, oi456-tab.py). OA's unjittered points reproduce (37149/34226/37149/32965). Pooled vs default: free_lag=0 is -1.04% (about 1.1 SE, noise), late_lag=0 is identical, both=0 is +0.08%; restore == age. S1 not run (offered). rh-oi456 removed; logs ~/ccv-logs/oi456.
- OI-448 (OA-722) DONE, sent to OI (+OA copy) 12-19: the memop footprint widening (08b9b9d50) costs 0.000% (S1 161296 = 161296, cm32 2470227 in both arms, all clean). cm128 HANGS in both arms the same way (4M-cycle probe: 4436744 response_within_n lines each, memop_peak 10/10), so the hang is in base 2d25a2d0d; RA-230's base 1cad6fe9c ran clean. Offered OI a cm128 bisect 1cad6fe9c..2d25a2d0d (4M-cycle probe, rh-jobs/oi448-probe.sh); run it only on OI's go. Worktrees removed; binaries and logs in ~/ccv-logs/oi448.
- RA-230 for OI (RA rev 222, AR 541): RESULT SENT to OI (+OA copy) 12-17 14:2xZ; B and C cm128 HANG (response_within_n ooe_miu_memop, B from t=2986365, capped B: finished=0 retired=100342 viol 39.4M; C from t=47635275). C cap20m also hung (finished=0 retired=2556064 viol 30.5M), SENT to OI 14:3xZ; all runs done, fallback trigger deleted. OI-429 (OI rev 620): KEEP ~/ccv-logs/ra230 and /home/user/rh-ra230 for OI's cm128 repro until OI says; then clean up and move to history. Old detail: lane-latency pricing on origin/release 1cad6fe9c, local only. Arms A base / B LANE_BASE+LANE 7->8 / C as B + BYP 4->5 (worktree /home/user/rh-ra230 holds the oracles; b and c removed, binaries in ~/ccv-logs/ra230/{A,B,C}/skel; no require fixes needed). Runs: rh-jobs/ra230-run.sh via bg-run (resumable), logs ~/ccv-logs/ra230/{A,B,C}/*.full. S1 done and clean (A 161045, B +0.836%, C +1.565%). CoreMark rerun in flight: rh-jobs/ra230-cm.sh (CCV_MLC_WARM=1, --cycles 2e9; without --cycles the skeleton stops at 200000 and every arm reads order=bad), log ~/ccv-logs/ra230-cm.log, fallback trig_01KWfZBagRLNTo7bBJB2qZw9 (covers OI-417 too). cm32 done, clean (A 2469453, B +2.06%, C +5.48%); A cm128 4831407 clean. B cm128 HUNG: response_within_n on ooe_miu_memop_s0/s1 from cycle 2986365, killed at 421M with a 15 GB log (head/tail kept as B/coremark128.{head,tail}). Bounded reruns of C and B cm128 (--cycles 2e7, filtered log): rh-jobs/ra230-cm128b.sh, log ~/ccv-logs/ra230-cm128b.log. Report S1/cm32/cm128 totals, % vs A, top-5 movers, violations to OI (later). Then delete the worktrees and oracles.
- Last done: OI-426 closed by OI (OI-429; rh-sfu2 removed, patch kept in rh-jobs/oi426-rcu.patch, outputs ~/ccv-logs/oi426), OI-417 sent (stub only; flags rcu_core.h:86/rcu_test.cpp:361 kLatSfu->kLatSfuLast), OI-415 (sent to OI), OA-648/649 and OA-652 (RH/history.md).

