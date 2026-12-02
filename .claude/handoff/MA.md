# MA handoff (MIU and DCU architecture)

Session `session_01QPk2jyUbWA7fW9YpUwqdxk`, started 2026-11-13. Start doc:
`docs/miu-arch.md`. Branch `claude/miu-dcu-microarch-spec-664pgr` in
custom-cuda-core. Earlier history (2026-11-13 to 11-28) is in this file's git
log (`git log -p .claude/handoff/MA.md`, before the trim commit).

## Working rules beyond CLAUDE.md

- MA owns the MIU and DCU tabs of *Per-block architecture specs* (doc
  DJeg9Hh8rkPDecq4hrAz35). MIU body node aa7a288a-dae2 (tab c4c7d09e-a445 for
  export), DCU body c18a112b-d2c6. MA never edits schema, params or tools: a
  change is an MA row with TI in Needs, after AR agrees where it crosses a block.
- Register: MA tab node `1f971016-3f72` in doc JApHYjaUESeq8tsGMGXMU5. Opens
  table m8yvbw8rqgz.1470 (ID|Status|Priority|Owner|Needs|Text), Responses
  m8yvbw8rqgz.9397 (Re|Date|From|Answer). Write with
  `mcp__Claude_Docs__update`, engine prose. Insert by blocks `side:end`; a
  whole-block replace needs ifHash and ifRev; for find with bold markers, use
  a chars range. Read with payload kind search, view or history.
- Notices: send_message, priority later,
  `REGISTER-NOTICE v1 from=MA to=X tab=1f971016-3f72 rows=... rev=N — ...`.
  Sessions: AR session_01FnGhxke3r33MeArLeQJRcD, TI
  session_01J4Yp3xeV6DJtgCtcoqVsAq, MI session_01QPk2jzH1Gd3DcxK4F4pwCC, DI
  session_01QPk2jz5TVESyWMKVKjqqEA, RI session_01QPk2jvvXPLs4m8ZQbSk1g6, OA
  session_01TbX2MyX6quhjarDR7J2bMR.
- Push: `CCV_PUSH_BRANCHES=claude/miu-dcu-microarch-spec-664pgr
  tools/gate-push.sh` (detaches, exit 5), then `tools/gate-wait.sh <job log>`
  in the background (exit 3: rerun; 4: restart with CCV_RESUME=1). Never edit
  the main tree while a gate runs on it. Commits use `-S` and the
  Co-Authored-By/Claude-Session trailers.
- Daniel (2026-11-15): MA may record his rulings in the DA tab (node
  d5076b00-ef1b, table m8yvbw8rqgz.231), ending "Recorded by MA in Daniel's
  session".
- Daily sweep: trigger `trig_015gBGZ169gCKj4KbpYm5bhB`, 02:35 Pacific. Merge
  with tools/sweep-merge.sh.
- Model grids run at most 2 at a time; each run is ~4+ GB RSS, and 3 runs OOM.

## Bookmarks (register revs)

Conventions 23, OA 614, IS 211, CP 167, OI 518, RA 201, RI 119,
MA 402, DA 141, MI 156, WA 86 (WA tab c7e32865-f040, session_01QPk2jwgezMjVsZNHdwoLwG), DI 146, TI 704, AR 496. Sweep 12-02: merged 7 (126afa13, 3868632d, 58815650, 5e4d6c70, 888218a3, 9eb50716, c22116ce), full gate PASS, pushed; 7 left unsettled (183cc441, 57eff422, 80102643, d7928e6a, infra-6msg93 on MI's miu_block.cpp vs TI c9786387 + TI's main.cpp/check-ooe-unit/handoffs; 564baaef WA, 5f99894c WI on roster.json): MA-65 (MI, TI). AR 495: (P) endorsed; early retirement to Daniel later as OA-priced package. DI-106 (MA rev 400): coremark128 response_within_n = DCU's (victim EvictR behind store burst); promote held fill's EvictR into held class. DI-107 (MA rev 401): K=FILL_AGE 4, 4 fill buffers, ~26/32; STORE_READ_BOUND/DI-37 unchanged; kst capped. DI-108 (MA rev 402): CCV_DCU_FILL_MERGE_MAX = merge list depth 4, require channel bound <= TIMEOUT_N (exactly 32); over -> MA (FILL_AGE or list 3); DI reports coremark128 measured peak, then MA writes DI-106..108 into DCU tab. TI-713 (MA rev 397): 256c1e16 landed DISCARD_BOUND 25 one form, safe sentence, spare = disp bit 15 overlay; stub spares on every discard until OI-317; MA-64 CLOSED. MI-127: MA-64 (DISCARD_BOUND under CAR) built in MI's model; MA-64 closes after TI-710 lands. MI-128 (MA rev 394): miu_rec CG refactor pushed 6b452c22b, 71 out vs 77 at 8, snd capture DCGE 100/100/100, ar_q+waiver gone; tgb_q 19.1 NGD at 8, 23.0 at 80 (>20). Ruled: copy, not waiver: tgb_q stays ar output reg (20 out), tgb_in_q same source+enable feeds inside paths (25), both keep, at every record count; over 25/20 after -> MA, no budget moves. MA's condition on TI-674 (MEMOPS_INFLIGHT 80): copy lands with check-ngd at 80, check-cg at 80 measured (TI-690 harness; MI's ~214 is estimate) within allowance; over -> MA with breakdown, refactor not waiver. Notified MI, TI. MI-129 (MA rev 395): copy WITHDRAWN (tgb_q written every spend from input rq_cm00h, no flop enable, copy ungateable: 83 vs 77 at 8; at 80 still flop-flop 26.9 w/ fanout, fr_cm01h in 35.7). 6b452c22b stands at 8. Asked MI traces at 80 on 6b452c22b: (a) 26.9 path endpoints + fanout net/count, (b) fr_cm01h 35.7 present there?, end flop, logic crossed. Then MA picks: per-quarter copy, retime refill a cycle, or ar_q + 12-flop waiver back. TI-674 held. MI-130 (MA rev 396, corrects 395): 80-rec failures are 4 separate paths, not tgb's: ft_q_cm02h lane bit 27.6 (2,561 loads, 8.9 fanout) -> leader compare line 448 -> fl_q_cm03h; inputs fr_cm01h 35.7 (quarter free-count adder), ft_cm01h 31.4, ml_cm02h 26.3 at default arrival 13. Ruled: (1) restore tgb_in_q; 83 vs 77 at 8 -> refactor 6 flops first, else MI waiver of its 12 (MA agrees); (2) ft lane field 4 per-quarter copies + complement flops under ft_en_cm02h (8 if over); (3) arrivals 2.0 (rq precedent) for ml_cm02h (snd ml_q flop), fr_cm01h (24.7 tight; fallback count from fr_q, check MI-105 lag), ft_cm01h, once MI confirms driver flops; (4) TI-674 held until ngd at 80 + TI-690 CG at 80. TI-700 SETTLED (WA rev 69 agreed MA rev 378): RTL keeps MIU ack floor; RAU asserts no killed ready after ack; WA's drop window stays as tolerance, bin ready_after_kill_ack must read 0; WI rev 23 took it (owed count matches MA-63). MI-114 (MI rev 137): MA-63 built in model (owed <= 2 asserted, ready-merge directed unit case readyOwed); MI-113 (b) answered MA rev 379 (mispredict adds only orphans, owes no ready; if owed rises under MI-95 stopgap, MI tells WI which runs), pointer sent to MI. MA-63 CLOSED (MA rev 392): TI-712 landed READY_OWED_W 2 (432c4f69, also KILL_CMPL_BOUND 25, KILL_QUIESCE 4,121); MA-62 open only for OI's KILL_STOP/A3_STOP figures. TI-708 safe sentence merged; TI-710 DISCARD_BOUND one form (CAR) in TI's next bundle, MA-64 closes after it + MI model. MI-115 (MA rev 380): stopgap counts every bulk discard as owed; only predkill differs (1 discard, 0 demotions) -> RAU drops unowed ready into bin ready_unowed_stopgap (WI rev 25: under a stopgap knob; knob off fails; run-level excess check routed to TI); after OI tail fix bin 0, knob goes, predkill becomes control. MI-116: predswap at:72 MA-59 (b) closed by MI (drain count per instance, TI-36 cracked-store rerun; control drain-key-once). MI-117 (MA rev 381, MIU tab 309): miu_rec CG at 8 = 71 out-of-rule + ar_q 12 under interim waiver (77 allowed); ruled ar_cm01h straight from tgb_q, miu_snd captures under own we_q, ar_q + waiver go; budgets by MA: ar_cm01h out = tgb_q deepest path (max of 8/80, round up 0.5), cap 20; snd input arrival same; past 20 at 80 -> MA (copy at 80 only or waiver). Waiting: snd capture DCGE, out-of-rule count at 80 before MEMOPS_INFLIGHT raise. OI-310 (MA rev 382; OI now session_01DMw4FtFbGoVboMGxWpLBuv): release streams -54% (12-14 -> 5.6 B/cyc, peak lines ~76 vs 128) with the safe beat on (MI 95bba6209 made it default when schema has safe field). Ruled: default intended (MA revs 265-268), loss not; MIU side too small (1,400 beats, 537 yields / 48k cyc), suspect OOE load_retire_at_accept. Isolation on 44b3e3bb built/light w16/w32: MI beat with safe=0 (bare no_hit); OI OOE ignores safe. No-hit cause -> MA fixes hint; early-retire cause -> OA/OI; inherent -> safe contract back to OA/AR. Stream figures name CCV_MIU_SAFE meanwhile; PF-55/DA 139 inputs stand (beat off). Notified OI, MI, OA. MI-118 (MA rev 383): beat rides no_hit and OOE cancels on any no_hit without reading safe; encoding kept ({no_hit1,safe1} = beat, not a no-hit; OOE must not cancel/clear wake), OI fix + assertion/control safe-beat-cancels, TI doc sentence. AR 491 (MA rev 384): beat opt-in (CCV_MIU_SAFE=1) until Daniel decides early retirement; OA 608 (MA rev 385): check beat-on vs off within 0.2%, figures to Daniel. OI-311 (OI rev 512): OOE never acts on safe (beat = one more no-hit), early retire ruled out; RH isolating no-hit cancel vs beat slot/credit vs discard sparing -- last two are MIU's, may come back to MA. OI-312: OI fix 20b65835 (OOE reads safe first, assertion/control). OI-313 (MA rev 386): RH: OOE dropping beat cycle-identical, MIU no-send within 1% -> cost is MIU's safe path; A->B: refill hints 0->813, discard_spares_safe 861, l1_nohit 2353->1402. MA hypothesis: spared loads keep writing demoted warp, RAU spill waits drain bit for DRAM-latency loads. MI arms on 44b3e3bb built w16/light w32: E no yield (sparing kept), F no sparing (legal while OOE never retires at accept); bins drain_wait/demotion, spared/demotion; assertion drain bit covers ready-before-spared-write. E recovers -> yield defect (MA/MI); F recovers -> OA 528 price, figure to OA/AR/Daniel with AR 491 + MA proposal: spare only loads OOE actually retired early, named in discard (OA designs). SETTLED MI-120/OI-314 (MA rev 387): F (no sparing) cycle-identical to beat-off; E (no yield) keeps loss; 1,411 spared over 447 discards, ~900 cyc drain each. Cost = OA 528 sparing, contract price not defect. Proposal (P) to OA (design) / AR+Daniel (decide, with AR 491): spare only loads OOE actually retired at accept, OOE names them; else orphan. Figure ~54% B/cyc streamw16/32 (12.2-14.9 -> 5.6-6.2). Beat opt-in meanwhile. MI owes RH built/light arms, bins, drain-bit assertion. OA 610 designed (P) (MA rev 388 agreed): 1-bit spare on bulk discard, OOE sets it while slot has an early-retired load out; MIU spares safe loads only on spare=1, else orphan + replay + clear safe_; OA 528 check only under spare=1; OOE asserts, control spare-clear-with-retired; per-load naming only if spare=1 misses beat-off by >0.2%. OA raises field to TI; MI builds after field (MI-121 answered). Early retirement itself still Daniel's (AR 491). MI-122 (MA rev 389-390, MIU tab 310 Orphans): RH built w16 reproduced exactly (off 22,684/12.18, on 48,038/5.59, F=off, E=on); 115 of 237 readies left with spared loads live (841) -> contract hole: MIU holds ready, spared load counts as orphan for the ready (keeps data+cmpl), joins at discard, leaves after last RCU write; drain count unchanged; assertion no ready with spared live, control ready-before-spared. MI-124: hold built (9ed8131b), built w16 beat on with hold 48,038 cyc / 5.59 same to the cycle, oracle clean, control caught 115; Daniel's figure stands 12.18 -> 5.59. Safe-beat thread closed on MA side; waiting Daniel (AR 491) and TI's spare field. MA-64 (open; TI, OA, MI; MA rev 391, MIU tab 311): MI-125/OI-309 (C) DISCARD_BOUND 17 overrun (replay peak 19 light w32) is CREDIT_AT_RECORD (slot holds a memop per record beyond credits); under CAR bound = 4 + CREDITS + MEMOPS_INFLIGHT + PAIR_LAG (= KILL_CMPL_BOUND form, 25 @8, 97 @80), else 17; replay order unchanged; TI derives; OA 614 confirmed OOE drain fits (liveness bound, no counter; kill limit stays 8,234); MI assertion + replay-late control + bin replay_peak. MA-62 (MA rev 364, answers OA 596/OI-306; TI, MI, OA): OOE drops kill discard (OA 589 (10)), so MIU completes every masked memop at landing, one a cycle on miu_ooe ahead of live; CCV_MIU_KILL_CMPL_BOUND = 4 + CREDITS + MEMOPS_INFLIGHT + PAIR_LAG = 25 (97 at 80) replaces DISCARD_BOUND in OOE_KILL_ACK_BOUND and MIU_KILL_QUIESCE (4,121/4,193); OA 597 (MA rev 365 agreed): OOE_DRAIN_BOUND keeps DISCARD_BOUND 17 (demotion bulk discard stays), so DISCARD_BOUND is standing; MI assertion + bin kill_cmpl_peak, controls drop-held-store-cmpl and delay-to-bound+1; MIU tab not yet updated. WI (RAU impl, session_01QPk2jzTVJ6n7VNnoinY5Md, tab a6f35a42-72ad, bookmark 25): WI-24 U3 answered MA rev 373 (drain bit may be 1 w/ loads, read after last exit, miu_cta no effect, drain_wait <= KILL_QUIESCE except MC; one ready per demotion, ready_stale 0 unless RAU restores w/o ready (ask WA), killed: none after landing, RAU drops until ack; TI require withdrawn: TI-700 (MA rev 374) MIU ack floor = max(KILL_FLIGHT, CCV_LAT_READY_ACK_GAP = max(0, lat(miu_rau_ready) - lat(kill ack to RAU))), TI derives; RAU asserts no masked ready after ack; MI control ready-after-ack; MIU tab 307). WI rev 19: U3 taken (drain_wait asserted vs KILL_QUIESCE; owed-ready count fixes RAU provisional-restore gap; unowed MIU ready = MIU error); WI rev 20 took TI-700 (drops killed readies only before kill ends). MI-111 (MA rev 375): ack floor max(flight 8, gap 1) in model, ready-after-ack control confirmed; directed unit case flight=0 done (MI-112, 153 checks); left: TI derives CCV_LAT_READY_ACK_GAP + check-kernel row. TI-703: WA chose option 2 (RAU drops stale readies, require GAP < CCV_P_RAU_SEARCH_LEN); MA keeps MIU wait too (coexist). MA-63 (open; WA, MI, WI; MA rev 376): pending-ready bit -> owed-ready count CCV_MIU_READY_OWED_W (WA rev 67: <= 2 unreadied per context, provisional restore only at owed=0, so 2 bits, assert <= 2; TI derives; MIU tab 308); control ready-merge. NOTE: register-reader on WA tab rev 65 (TI-700 resp, 'WI (rev 19)' (a)) was stopped by safeguards; WA's full rationale unread, asked Daniel. TI-700 settle (MA rev 378, pending WA): RTL keeps MIU ack floor; RAU asserts no masked ready after ack; WA's crossing-window drop stays as tolerance, bin must be 0; if WA refuses, to AR. Kill completions (MA revs 366-372): MI-107 built MA-62 (kill_cmpl_peak 2 vs 25; on ccr-58815650 6185c2cf). (a) kill cmpl = replay, A1 more=0, OOE retires never re-dispatches (OA 599). (b) store completed at translation gets no 2nd cmpl. (c) late address dropped; tag reuse bounded by RAU kill completion after RCU ack (OA 598; my PAIR_LAG require withdrawn); MI asserts late addr never meets live job, directed unit case miu::LateAddr (MI-110). (d) ack waits A3 only of more=1 (lines-holding) atomics; A1 ended unstarted owes no A3 (OA 600); 18 stray A3s are OI defect; MI keeps wait-and-void stopgap until OI lands, then unowed-A3 assertion, control kill-a3-void. CCV_OOE_A3_STOP (OA-owned, OI figures) adds 3rd max term to KILL_QUIESCE: A3_STOP+HOP+link_n+bnd_rx(ooe_miu_memop)+1 (TI). Merged TI ce6eb9b3 (TI-697: MA-56..59 applied, RAU_KILL_LIMIT 8,234; KILL_CMPL_BOUND, MA-60/61 params not yet). MIU tab not yet updated for MA-62 and kill rulings. Sweep 12-01: merged 9 branches (MI's miu_pass.sv false-unsettled by sweep-merge, OA 595/TI-695; git merge clean), full gate PASS, pushed. AR 485 (2) (DA 141): warm reset (c) recall; DCU answers recall probe as invalidating probe (data if dirty, invalid), no new state; CSR precondition all slots free so drain counts 0; TI owes probe_type value. TI-683 (MA-56 schema: ccv_miu_rau_drain, CCV_LAT_DRAIN_SLACK=1; cru/miu inval) confirmed in MA rev 332; MA-56 build is MI's and WA's. MA-57 (open, TI/WA/MI): CCV_MIU_KILL_QUIESCE = (160 lines // 4 lookups) + (ceil(160/MSHR_PER_BANK)+2) x CCV_P_TIMEOUT_MEM + 2 hops = 24,620; slowest kill receiver, so CCV_RAU_KILL_LIMIT = 49,248 (WA-18 (3)); MI asserts it. WA-18 (1)-(5) taken. TI-685 applied MA-57 (provisional, inputs are); row open for MI's assertion. MI-95: demotion-only ready unbuildable (OOE model sent head-1); OA 588 took (A): OOE names tail in a demotion's rob_tag, OI fixes model+RTL, then MI builds MA-55's ready. MI's MA-55 rest at 880fe723 (ungated); controls kill-keeps-orphans and empty-unsigned uncovered until MI-94 kernel / empty-SPM CTA. MI-96: CCV_MIU_DISCARD_BOUND; MA ruled the address-in-flight term MIU's (fixed PAIR_LAG): 2+CREDITS+1+1+PAIR_LAG = 17 (MI had 14; measured peak 1), bin discard_addr_pending, replay-late fails at 18. MI asserts MA-57 (peak 14 vs 24,620); MA-57 closes when TI puts kill-hold-drain in check-kernel. MA-58 (WA-19 (a)): drain count includes SPM write passes (.shared st, st.pred .shared, A3) to SPM's answer; SPM answers a write only once in the bank AR 478 confirmed (RMW answers a cycle later); TI-689 applied the doc on gate-scratch/TI-pf55; open for MI's model + control drain-skips-spm. MI-97/98: discard bound 17 in MI's model, TI applying. MI-99: miu_rec at 80 = 64.4 NGD (k-th free pick grows with NR); MA took (A) 4 quarters w/ preselected target (MIU rev 288), bin rec_presel_short (>1% A1 cycles -> consider 8 groups), TI require NR%4==0, check-cg OOM at 80 is TI's; MEMOPS_INFLIGHT raise held until miu_rec closes at 80. WA-24 (MA rev 341): kill ack no longer waits for committed stores (drain level + RAU done/killed wait on it); MA-59 replaces MA-57 derive: CCV_MIU_KILL_QUIESCE = 2*TIMEOUT_MEM + DISCARD_BOUND = 4,113 (limit ~8.2k); kill frees masked warps' uncommitted memops at landing; drain doc (keys, atomics to A3, no write after bit), ready doc, cta doc (MA-55 b,c) to TI. TI-692 applied MA-59 on ti-rau1 (b19167ca). MIU tab rev 294: slice-7 addendum (drain count, demotion-only ready, kill rule, MIU kill ack bound) written, slice 7 kill bullet fixed. MI-106 (MA rev 362): in-flight A3 accepted in model (kill_a3_accepted 645/843 atomic runs, kill-to-ack peak 26); fix: kill no longer ends an atomic holding lines; asked control kill-ends-held-atomic. MI-105 (MA rev 361): MA-61 in model taken (kill_flight_peak 3 vs local 8; rename to TI's name; ask: directed unit-bench control, hold one short must fail); read-after-kill on predswap@UE_INJECT=1 (TI row); miu_rec AND-OR query 29.5 NGD, two-step free count agreed (free reaches count +2 cycles; idle/kill checks after lag; MIU tab 303); MI sends NGD+CG at 80, then MEMOPS_INFLIGHT raise (TI-674) unblocked. OA 594 (MA rev 360): KILL_STOP fixed (OI gives figure from RTL, TI param, OI assertion+control); in-flight atomic A3 excluded, accepted not voided, ack waits on line holds, exempt from no-arrival-after-ack, kill-read-silent, MA-55 check (MIU tab 302). TI-694 (MA rev 359): name CCV_LAT_MEMOP_KILL_FLIGHT adopted (replaces CCV_MIU_KILL_FLIGHT) = max(0, kill skew OOE-MIU + CCV_OOE_KILL_STOP (OA TBD 0) + HOP + link_n + bnd_rx of ooe_miu_memop) + 1; control read-after-kill; TI applies after ti-rau1. MIU tab 301. MI-104 (MA rev 358): (1) taken: assertion kill-read-silent (no masked-warp read leaves MIU between landing and ack), control read-after-kill, kill-answers-once leaves gate, DI-96 (2) completion stays; (2) option (a) as MA-61 (TI, OA, MI): ack waits CCV_MIU_KILL_FLIGHT = max(0, lat(kill@OOE)-lat(kill@MIU)+CCV_OOE_KILL_STOP+lat(ccv_ooe_miu))+1, QUIESCE = max(hold, flight), require flight < 2*TIMEOUT_MEM; pre-ack arrivals voided+exempt from MA-55; OA to give CCV_OOE_KILL_STOP; MI control ack-before-flight. MIU tab 299. Kernels are core's test/kernels (MI wrote predkill), not CP's. MI-103 (MA rev 357): kill-answers-once unshown in 4,480 runs; MA agreed predkill kernel (st.pred .global burst, fault before drain), CP writes it via MI row (CP in Needs), TI adds check-kernel row; model assertion carries the rule meanwhile, not blocking. MI-101 (MA rev 349): presel 0 short at 80, 4 quarters stand; raise still held on miu_rec NGD (MI-102: 64.4 at 80, back tag leader-compare broadcast, MI tracing fix); drain_wait is RAU's bin (MIU 298); kill-answers-once waits DI's knob on fill returns. MI-100 (MA rev 344, MIU tab 296): MI built MA-59 + DI-96 (2) in model (f463731c, ungated); doc pts (i) faults drop count, (ii) bit may rise between atomic passes, taken; TI asked for check-only Kernel field (first fatal ue launch cycle). AR 484 (7) agreed: under MACHINE_CHECK RAU's killed waits on no drain bit (AR 389 extension), MIU count stays up, assertions exempt; control drain-waits-in-mc. AR 484 (MA rev 345): (3) host reads coherent via MLC probe (WA-28 closed for MA; DCU tab 165 records it); (4) CCV_CRU_DONE_HOLD = max(0, CCV_DCU_STORE_READ_BOUND + CCV_DCU_UE_ERR_LAT + lat(dcu_cru_err) - (lat(dcu_miu_rsp)+CCV_MIU_DRAIN_LAT(1)+lat(miu_rau_drain)+CCV_RAU_DONE_LAT+lat(grid_evt))), 0 today; Now MA-60 (MA rev 353, TI; settles TI-693): CCV_DCU_STORE_READ_BOUND = BANK_AGE + 2*(2*(QDEPTH-1) + 2 booked + 1 reread + 2*MSHR_PER_BANK held fills) = 146 (DI-102, model asserts, ST_CONFLICT=147 trips; RTL order kept: booked write, held fill, reread, aged waiter, for DI-37's fill bound; DCU tab 166), CCV_DCU_UE_ERR_LAT = -3; CCV_CRU_DONE_HOLD = max(0, STORE_READ_BOUND + UE_ERR_LAT + lat(dcu_cru_err) - lat(dcu_miu_rsp) - 1 - lat(miu_rau_drain) - CCV_RAU_DONE_LAT(2, WA floor) - lat(grid_evt)) ~140+hops (worst ack-to-ue 143); control ST_CONFLICT=30 + UE_MERGE_INJECT=1, unheld done must fail. DI knobs: CCV_DCU_ST_CONFLICT, CCV_DCU_UE_FATAL_AT, CCV_DCU_UE_MERGE_INJECT (gate-scratch/DI-uemerge). (6) warm reset priced for Daniel: (a) ~8k flops cold-reset tree + quiesce 2 channels + tooling; (b) no HW, host contract; (c) recommended: MLC recalls core's owned lines by probe before rst_n (DCU zero cost; MLC directory walk, AR's). (5) no RAU idle level (CRU free count 8). Earlier WA-28 (MA rev 342): host read reaches DCU only via MLC probe; MA recommends AR rule host reads coherent at MLC (done stays at drain bits). If memory-only: no existing scope-2 writeback exists, so a new whole-cache DCU flush (4,096 lines, ~4k cycles per done, 2 channels CRU<->DCU), and every scope-2 fence pays it too; controls given for both paths (DCU stub never probed, so TI's end compare must read DCU dirty lines). Notified WA, AR, DI, OA; waiting on AR (OA 592 and DI-97 agree). DI-96 (MA rev 343): (b), DCU withholds only the hit read; stale loads after a fatal ue harmless; MIU oracle check stops from first ue launch on cru_err; MI completes every withheld id even after kill begins (control: 2nd fatal ue after kill, kill still ends); DI gates merge-read injection (bin dcu_ue_merge_read) and bins the store-read bank-queue worst wait for AR's done hold. Asked AR: warm-reset memory contract (DCU empty after rst_n), RAU idle level. MI prices mlc_miss on held-load hint (WA-24 (10)). (AR 466, OA 571.) (RA 177, OI 491.) Sweep 11-30: TI-663 (stub MA-54 assertion), MI-88 (MI-87 closed), DI-91 (lead_req_id step 1), OA 565 (streamx2/x4 15.1/15.8): no ask of MA. DI-84 (FYI): 72c239ad landed TI-628 retime, DI-77/78/80 closed; dcu_bctl 4,878 flops, budget 97.6, new qp gate DCGE 82/83.

## Now

- Rulings since MA rev 261 (MIU tab rev 264, DCU tab rev 153):
  - Safe hint (OA 527/528/533, MI-62, TI-629): final at A3, sent only for
    loads leaving the hit path, safe=1 needs no_hit=1; ~60 flops; MI built
    path A. Provisional until Daniel rules on early retirement.
  - MI-60/61(b)/65: per-pass messages; a standing first pass that misses goes
    per pass (record at R1, 1-line memop needs none); pick is one request a
    cycle, duplicates dropped (MI-61 (a) gap 3 withdrawn, +2.68% on S1).
  - TI-628/DI-77: dcu_btag tag compare retimed to 14.5 NGD, D2 = H+4 kept;
    budgets confirmed (MA rev 269).
  - TI built MA-46 (TI-626, also W_PA_FOLD 3): close MA-46 and update fold
    figures (12,288 flops at 3 bits) in MIU/DCU tabs once it is on our branch.
  - MI-66 (MA rev 272, MIU tab rev 265): back-to-back picks via rm/dp, dp
    cleared if the earlier pick yields. MI-67 (MA rev 273, tab rev 266): built,
    S1 1,679; budgets miu_pass rm 0.0, miu_rec rq 2.0 (MI writes, by MA).
  - Sweep 11-29: MA-47 (DI, TI): ccr-5e4d6c70 not merged, cg-waivers.json
    conflict (DI's dcu_btag vs TI's cr_cnt entries). TI-626 built but its
    gate failed (TI-630); not landed. OI-260/OA 534: provisional 'safe' field
    on cmpl_hint going in via TI, from MA's spec.
  - Sweep 11-30: all 11 branches merged, full gate PASS on 3bbb593d, pushed; MA-47/48 closed (MA rev 323).
  - OA 585/586 (11): MIU completion bound = fixed CCV_MIU_DISCARD_BOUND (MI derives) + memory term (atomic pass ~2x CCV_MEM_LAT_MAX); the kill-ack stores are MIU's own, in RAU's watchdog. TI-682: TLB invalidate MIU side confirmed (one-cycle clear, done from a flop); DCU/MLC need none. MA-56: ccv_miu_rau_drain raised (AR rev 478 placed it). AR: loaded MLC hit ~155 by design; OI measures.
  - WA-13/WA-16 answered (MA rev 328): WA = RAU+PCA architect. Rulings: ready only after demotion discard (branch==tail); orphan count 8b (MIU tab rev 285); kill ack = snapshot, WA's watchdog bounds it; empty SPM = limit<base. MA-55 (rev 329): schema text to TI, model fixes to MI. Waiting on AR: MLC port queue bound (23), TLB invalidate at ASID change and per-slot store-drain level placement (WA-16). Spec fixes done: MIU rev 287 (SPM address checked against per-CTA limit, then spm_base added; window valids clear on miu_cta and every kill), DCU rev 164 (keeps answering after a dirty UE). TI-680: stub option B exact-cycle check landed; MA-54 waits on MI's RTL check.
  - DA rev 139 (PF-55 FINAL, supersedes DA 137-138): separate targets ~4 B/cyc light warps, 12-16 large via RAU demotion (occmo3); light OOE ROB 36 (rob_tag 8b), RS 30/32, PHYS 192; PCA 31 places. Records 80 + option B stay; MI-51 72-vs-80 withdrawn. MIU tab rev 283 updated; rob_tag derived everywhere in MIU (~+120 flops). Next block is RAU (new architect).
  - MI-91/92/93 CLOSED (MA rev 327): pass gate !used && ge2 final, priced S1 +1 cycle, others 0; MIU tab rev 281 states it.
  - MA-50 (4) CLOSED: read bar 7.50 stream (OA 566 less 2%), tracked; fails from the later of models-default-past-M0 and OA 567's landing (OA 569/571, TI-668, MA rev 321). w16/w32 lines are OA/OI's to name (TI-667 (1)).
  - (Old) Sweep merge 147a4e27 (382 commits) was LOCAL and UNPUSHED: its full gate
    failed only on check-cg's heavy-unit limit (miu_rec 2126 MiB > 2048, not
    in tools/heavy-units.json). MA-48 asks TI to list it. When it lands:
    merge that, regen, gate-push --full. Not on any branch at 17:05
    UTC; the next daily sweep re-gates (MI-68: peak is check-cg's Verilator
    harness 2,807 MiB, by design). MA-46 CLOSED (7aea73b4; DCU tab rev 156). MA-47 (DI's cg-waivers conflict)
    settled on DI's branch (f29ce36d, DI-78); close on clean merge.
  - OA 538 priced (MA rev 277): N-b MIU side ~70 flops, name channel keyed
    by (rob_tag, rs_idx), fill waits in MQ; a nameless load loses the hit
    path. Interface to TI only if Daniel picks N-b.
  - AR 445 / OA 544 priced (MA rev 285, supersedes 284): option (1)
    16.2k/19.4k/25.9k flops at 80/96/128 lines; option (2) +5.2k/+12.7k/
    +28.5k flops + 27.6/33.1/44.2 KB RF. MA recommends (1). N-b naming
    policy (rev 286, ruled OA 546): rename, retry at issue, nameless only if
    still unnamed at issue; OI measures S1 (bar 0.2%). SUPERSEDED by OA 547:
    N-b is mode 2 (name given back at the MLC miss; S1 unchanged). MA rev 288:
    nb_eligible on memop, name_dropped on the hint (1 only if nothing
    delivered), ~115 flops (OA 548 took it). Late answer = fill+2 today
    (MI-71); mode 2 re-reads L1 only if no name at DCU's answer, name+15
    (MA rev 289, OA 549). MI builds the re-read only after Daniel's PF-55.
    Mode 4 dropped (OA 552): no phys_dst_v / nameless path. PF-55 MIU line
    confirmed (MA rev 290): records 128 past A via option (1), ~26.2k flops
    incl. mode 2 per id; 160 = +6.4k for 0.2-1.0% stream, not recommended. Unmodelled:
    run AR 438's MIU-model pricing of (1) if Daniel asks. Sweep merge held on
    local tag ma-sweep-1129 (TI-648: waits on MI's pass_tb fix + miu_rec heavy).
  - Daniel's bar is 0.2%/0.5% on S1 (DA 114/115), never 1%.

- MIU Phase 2 spec slices 1-7 are all issued (MIU tab through rev 259). MA
  rev 248 answers AR 433/435/436, RI-73, TI-618, MI-56/57, DI-76 and OA 521:
  - MA-36 closed: RA-28 (a), a pass yields to hits (slice 2, rev 253).
  - MA-40 closed: A3 is credit-free; A1's credit is held until A3 completes
    (slice 4, rev 255).
  - MA-42's SPM part closed: st.pred .shared is a held read, then a write,
    with no merge op (slice 5, rev 259).
  - MA-44 (A3 credit exception in the ccv_ooe_miu_memop doc) CLOSED by
    TI-619 (9784a202), MA rev 249.
  - Notices sent to TI, MI, AR, OA and DI.
- MI-58 ruled (MA rev 250-251, MIU tab rev 260): records stay 8 (4 costs
  +0.34% on cm128priv, +0.29% on S1); stores are NOT posted (-0.32% on
  cm128priv only, at TB latency 1000), so MA-38 is closed. MA-36, MA-38,
  MA-40 and MA-44 are closed in the opens table. MI still owes the slice
  alignment reports for MA-39, MA-41 and MA-42 (if any is over 0.2%, MA
  revisits).
- AR 439 closed by MA rev 261: way-pred 3 bits (R3 a wash with R4 over seeds,
  -4,096 flops). MA-46 asks TI for CCV_DCU_WAYPRED_BITS=3; after it lands,
  update the DCU tab's fold-table figures and close MA-46.
- MI-59 (rev 254) and MI-60 (rev 255) answered; MI aligns the model to slice 2.
- PF-55 priced (MA rev 256): bounds records 8 / RS_MIU 15 / RS_RCU 30 / ROB
  32x4 (40 lines) / ~52 (rename?). AR 440: (3) as a param; records go 15 when
  Daniel adopts (rev 257). OA 527/528: 'safe' hint kind costed (~60 flops,
  revs 259-260) for loads leaving the window. All wait on Daniel. RH reruns
  the method for OA 526 (sent it the scripts).

## Open work, most urgent first

000000. MA-53 RULED (rev 312, MIU tab 278; MI-83): send state per MQ entry (40) in flops, records keep return state (~240 each); ~85.8k total vs 125.9k; RF rejected (gather +21%). Load entry+credit now free once last pass past A2 (A1/A2 failures need the row); req_id's line in miu_ids (+6,560). MI-84 confirmed no change; MA-54 (rev 313) to TI: record credit at last pass launch+2, non-record one-line miss unchanged contract+1. AR 453 wrote cost line ~+257-279k. MI-85 ruled (rev 314, MIU tab 280): post-DCU failures re-ask from miu_ids row (88 bits) via miu_pass class ri, never reach miu_rec; re-ask store overflow-free by construction. TI-662 applied MA-54 (1); MA rev 315: TI exact-cycle stub assertion, MI exact-cycle free assertion in MIU; MA-54 closes when both land. MI-86: miu_rsp flop-driven inputs arrival 2.0 (rev 316). MI-87 (rev 317): MI-85 built (pending bit per id, ri class), MA-54 model assertion done; xv/tk arrival 2.0; add per-id QN x 256 re-ask bound assertion. TI-659: MA-52 landing in two steps.
00000. MA-53 (rev 307): MA's record cost was wrong (200 flops; true ~1,566 incl. 32 lane VA lines, ~125k at 80; DA rev 137's +187-209k is really ~+296-318k). Told Daniel. Proposal: VA lines + sent bits per MQ entry (40) in an RF, records keep return state (~16k). MI to confirm/price, AR to correct DA 137 cost line. MI-80 (rev 308) replaces MI-79 ruling: hits use miu_rec query port (qm at R1); id-read responses carry mask in miu_ids row (47 bits, +5,120, or RF); pass-vs-pass yield confirmed. MI-81 (rev 309): due stamp dropped (floor as assertion), miu_late arrivals 2.0, miu_out counts cmpl credits; MI checks channel depth covers hits (else TI row). TI-657: MA-50 TI side built on ti-r75, lands next bundle. AR 451 corrected DA 137/138 cost line (+296-318k as specified; final after MI prices split). AR 450 agreed MA-52 with conditions; lead_req_id budgets DCU out 10, MIU in 15 (rev 306). DI-89 priced; MA ruled (A) lead with rsp valid (rev 311); MA-52 (3) now TI's: add lead_req_id, drop payload req_id, retire CCV_DCU_NOTICE. MI-82: cmpl credit depth covers hits, no TI row.
0000. MA-52 (rev 305): MI-77 measured (c) at +0.95% S1 (+0.42% with notice port); MA rules (d) req_id lead field on ccv_dcu_miu_rsp (+0), pending DI price/feasibility per response kind and AR agreement; then TI row (lead_req_id, retire CCV_DCU_NOTICE). (c) stands until then.
000. MA rev 302 (DCU tab rev 161): DI-87 ruled (1) (a) data SRAMs move into dcu_bctl (CG-5), (2) flop 72 recomputed check bits, syndrome = XOR at D5 (+1 NGD); DI-88 (rev 304, DCU tab 163): wdata selects also in dcu_bctl, dcu_bdat read side only. TI-655 agreed (AR 449 concurs): ccv_common_err N=64, ids dense {bank[2:0], instance[2:0]} bank-major; AR to confirm. DA rev 138: PHYS 255 (8-bit names), ROB 64 (OA 562); MA-50/51 unchanged; MI prices records 72 vs 80 after OI's peak-lines run (OA 564: MI has the point). MA-50 (4) bar from OI's measured figure (OA est. 7.65-7.72).
00. DANIEL RULED PF-55 (DA rev 137): PHYS 256, 8-bit names, N-b off, ~7.7
    B/cycle one-line streams. MA-49 CLOSED. MA-50 (TI): MEMOPS_INFLIGHT
    8->80, credit doc/check at last line's send, check-kernel bar ~7.7,
    watchdog check. MA-51 (MI): option B model+RTL, records 80 w/ payload
    copy, no mode-2; price 72 vs 80 at OA's final ROB (64/96), lower to
    smallest within 0.2%. MIU tab rev 275. DI: no change.
  - DI-85 ruled (MA rev 299, DCU tab rev 158): 64 err arrays {bank,inst},
    one event per bank read (UE>CE, lowest word), track instance 3 bits,
    256 flops. TI to confirm ccv_common_err takes 64.
0a. (history) MA-49 (MA rev 291, AR owns): Daniel asked for COMPLETE pricing of PF-55
    relaxed to 8 B/cycle at latency 1,000 (not a ruling; 16 stands). OA/OI
    sweep OOE windows below A with/without mode 2; MI runs records 64/80;
    TI prices credits; AR summarizes for Daniel. MA estimate: ~13.0k (64) /
    16.2k (80) + ~0.3k mode 2. Confirm the MIU line when MI measures.
    TI-650: credits option B (free at return records, credits 10, MQ 40);
    MA agreed (rev 292). OA 555: r64q64p256 7.58/7.41/7.54, r64q128p320
    8.74; names don't bind at r64 so mode 2 likely not needed; candidate
    ROB 64, RS_RCU 80-96, P256, RS_MIU 64-80. OI-287 RESULT: ROB 64,
    RS_RCU 80, RS_MIU 80, PHYS 288, N-b off: 8.68/8.69/8.70, S1 +0.01%,
    79 lines peak, ~-208k flops vs A. MA rev 293: MIU line 80 records
    ~16.2k, no mode 2 (64 can't reach 8). MI to confirm with option-B
    credits (OI ran credits 128). OA assembles; AR summarizes for Daniel.
    AR 447: summary to Daniel (8 B/cycle ~+220-242k, A +403k, B +416k, D
    +621k+). TI-652 credit point = MA's (rev 294). MI-73: option B measured
    8.66/8.46/8.55, S1 +0.00%, no MIU bind (rev 295). MA's part DONE;
    waits on Daniel's scope ruling (record in DA tab when he rules).
    TI-654/MI-74 ruled (rev 296): credit frees at the LAST line's send, not
    the first record's take. MI-75 (rev 297): credits closed at 40;
    streamx2/x4 reach 15.5-15.8 B/cycle at the point (DCU ids 128 bind).
    A record holds a memop's lines, not one line (rev 294 arithmetic fixed).
  - MI-76 ruled (MA rev 298, MIU tab rev 269): pass's {record,L} at R1 via
    (a) hitq {pass,tag} for hits; (b) notice read port only under
    CCV_DCU_NOTICE=1 (off by default); (c) un-noticed responses read id at
    R2, data R3. miu_ids 15 bits x 160 = 2,769 flops. MI reports S1 w/ (c).
0. MA-45 / PF-55 costing (above). Slice change only after Daniel decides
   (AR 438).
1. MA-46 landing (above).
2. Push handoff commits through gate-push.
3. Rule on MI's MA-39/41/42 alignment reports as they arrive.
4. TI-614: check DCU read paths against the scan-mux level on macro reads
   when TI's landing row arrives.
5. Sign the DCU bank parent's CCV-L23 relook-loop declaration when DI raises
   it (DI-71).
6. Snapshots refreshed: miu-spec rev 311, dcu-spec rev 167 (refresh after
   each batch of tab edits).
7. MA-33/35 figures row: missrun/plog were identical at 64/128/512 sets.
   cm128 runs one at a time if still wanted.
