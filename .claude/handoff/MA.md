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
- Daily read: trigger `trig_015gBGZ169gCKj4KbpYm5bhB`, 02:35 Pacific; prompt
  carries IN-18's text (Daniel's go-ahead, MA 494): git fetch origin release,
  merge the newest SWEEP-n source commit (merge commit), a conflict in another
  agent's file is theirs (abort, raise a row); push only via gate-push.sh +
  gate-wait.sh, never regen.sh + bare verify.sh.
- Model grids run at most 2 at a time; each run is ~4+ GB RSS, and 3 runs OOM.

## Bookmarks (register revs)

Conventions 24, OA 663, IS 217, CP 169, OI 576, RA 214, RI 143, MA 550,
DA 144, MI 221, WA 167, DI 271, TI 784, AR 513, SW 26, IN 37 (2026-12-13 read: nothing for MA; DI-220 S1 +0.001% with the RTL-form defaults; MI-196 miu_rec_80 CG passes; SWEEP-7,
4d27eadc merged as 1668c154d; Yosys 0.71, setup-toolchain run). MA 528:
DI-196 clamp/reset confirmed. MA 529: MI-190 credit-blind-count = old
bound; leaders' CG-3 waiver accepted; miu_rec 26.4 NGD at 80 records to
trace (replicate the 2560-load flop). Disk: gate needs ~15 GB free; prune
synth-cache (CCV_SYNTH_CACHE_MAX_GB=4 tools/cache-fetch.py --prune). Pings 2026-12-11: all 15 ponged; IN pinged
from session_01QPk2jw3NtEVZmPabxMgFrF, which the roster does not name (pong
said sender=stale). DI-180 answered at MA rev 501 (fixed at 503): GAP 6 taken (S1 +0.000%,
cm128 noise); MA-69 to TI for CCV_DCU_GAP 6, the bounds +2 by derive
(params today 54/242/234; the DCU tab's DI-169 form 218/406/398, not yet in
params). DCU tab rev 272 carries gap 6. dcu_wake terms confirmed; UE-store
rule and the 1.43% CG sum taken. occmo3 26>25 was pre-TI-775: DI reruns on
SWEEP-5, else MI's. MI-185 (5) at MA 504: option 1; DI-181 (MA 505) built it, the GAP 6 bounds and dcu_wake (one shared flop), all taken; DI-182/183 (MA 506): pin asserted at the drop's retire cycle, control ce-drop-keeps-pin, done. DI moved the parked-CE unmerged-drop bin and its control into dcu_test.cpp (A1 gate leaves cm128 at 0). DI-184 (MA 507): told TI (b) for the cm128 parked-CE row (drop the unmerged bin, cite dcu_test.cpp); DI's sweep merge waits on TI. MI-187 (MA 508): ruled (a), the record copies the echo, A1 bits and lane map (VA[47:0]) at A2, 296 bits a record, with the mq-read-after-free control; MIU tab rev 331. DI-185 (MA 509): dcu_wb taken; select in dcu_fill mpick, victim pick F+3, victim UE withholds the fill write too (control wb-ue-writes-fill); DCU tab rev 276. DI-186 (MA 510): dcu_bord per bank; the cycle-old order mask is taken if it only over-blocks (control bord-stale-underblock), priced before a bound row; the upgrade stays in dcu_bctl. MI-188 (MA 511): MI-187 built; budgets at arrival 2.0 for miu_rsp hr/cp/ht and miu_rec ae signed (ae at 80 owed). DI-187 (MA 512): bord mask priced (S1 +0.0025%, cm128 noise), taken; CCV_DCU_ORDER_STALE default to 1 once dcu_bord RTL lands; DI gives the STORE_READ_BOUND term in its dcu_bord push row, then MA raises the TI row (fold into MA-69 if open). DI-188 (MA 513): store reads join dcu_bctl's in-order hit FIFO (ORDER_FIFO, priced zero), 120-pair mask dropped; DI owes next-head terms after a pop, a lead-bypass assertion and control, and the bound term. DI-189 (MA 514): lead compare in dcu_bctl at D0 (NGD to show), ORDER_FIFO 1 and ORDER_STALE 0 (no cycle-old mask; rev 512 (i) withdrawn), STORE_READ_BOUND 396 stands (idle-cycle argument holds, no TI row), store lead keeps its access (DI rev 234 correction, MA 515: the kept access answers nothing, ST_READY k=2 price charges the wasted cycle) (over the bar: MIU kind a cycle earlier), ack-only second lane in dcu_bctl (control ack-lane-collide). DI-190 (MA 516): D0 path 31 NGD; ruled (A) flop the compare (ORDER_LATE 1) with (C) flop bord's inputs (G+2 widening, under-block assertion and control); defaults with RTL ORDER_FIFO 1, ORDER_SET 1, ORDER_LATE 1, ORDER_STALE 0, ST_READY 2; worst S1 kernel +0.35% to watch. PF-62 (AR 509, DA rev 143: Daniel asks MA to price a HW prefetcher with SW knobs): MA-70 (MA 517) proposes a DCU miss-side stream prefetcher (next-line a mode), 16 streams, page-bounded, idle-cycle tag check, MSHR reserve, LRU insert, accuracy throttle, 5 counters, CRU config channel to DCU; MA to write sim/dcu/dcu_pf.cpp with a hook DI reviews; AR 510 agreed with 5 conditions (cacheable only; coherent and warm reset as any fill; knob write clears table and queues; CLEAR and FREEZE; 6th counter table replacements) and channel ccv_cru_dcu_cfg (op, addr 6, wdata 32) / ccv_dcu_cru_cfg_rsp (rdata 32), taken at MA 519; TI and IS rows wait on Daniel; MA gives the register map with the price; price grid per AR 509 once DI answers on the hook. DI-191: MA hosts dcu_pf, hook points fine (no state behind ports; off never calls it). PRICED at MA 520 (Re AR 509/510): dcu_pf.h + docs/ma-70/dcu-pf-hook.patch on this branch (dc591a4f8; DI applies the patch to its files); off bit-exact everywhere; defaults streams 32, queue 4, degree 4, distance 16, train 2, stride_max 4, reserve 4, inflight 16, LRU insert, throttle on, promote on, train_st off; S1 -1.378%, stream -36/-61/-57% at lat 20/300/1000, sgemm/layernorm-128 -27/-25% at 1000, coremark128priv 0; register map 0x00-0x03 + counters 0x10-0x15 in the row; AR 511 / DA rev 144: Daniel ADOPTED PF-62, PF_CTRL.EN resets to 1; RTL default and sign-off wait on MA-71. MA 523 answers AR 511: a model bug fixed (a late/merged prefetch never decremented pf_out_; the cap leaked), re-price stream -36/-65/-69%, streamw16/32 -57/-62% at 1000, S1 and 128s unchanged; RESERVE binds (cap min(INFLIGHT,16-RESERVE-demand)); counters: stream acc 89% fills +12.5%, S1 acc 72% fills +24% (array-end overshoot). MA-72 (TI: params STREAMS 32, QUEUE 4, cfg channel pair, reset values) and MA-73 (IS) raised at MA 522; IS closed MA-73 as O-96 (IS rev 217): host-only pair dcu_pf_sel/dcu_pf_data, no instruction. TI-781 (TI 771): MA-69 landed GAP 6, bounds 218/406/398 (0691569a, SWEEP-6). MI-189 (MA 524): MA-71 root cause = MIU record hash defer yielded to lines with no bank credit (MI fixes, control defer-blind, RTL owed) + 256-cycle re-ask bound now counts only cycles with a bank credit (control credit-blind-count; Option B refused); with MI's fix gemv-128 @1000 is -12% with pf. DI-192 (MA 525): DCU miss-wait credit hold legal, no DCU bound (amends 524 (3)); miu-impl.md credits row corrected; hook: pk_ comment, pf_out_ CHECK + control dcu-pf-late-keeps-count, nm_ comment. DI-193 withdrawn but its rule taken into the hook: no prefetch while the bank holds a MissW (S1 -1.370%; gemv @1000 +12.4% with 24 MIU CHECKs until MI's fix: re-price then). DCU tab prefetcher section written (spec rev 277). MA-71 to MI+DI: gemv-128 lat 1000 pf on trips RA-28(a)/MI-85 re-ask CHECKs (+4.3%). Scratch: /home/user/wt-pf (hooked), wt-pf0 (baseline), pfrun.sh in scratchpad; coremark oracle needs 2.4 GB, deleted. Open: TI on MA-72; DI (apply hook) on MA-70; MA re-prices the grid on MI's MI-189 push and closes MA-71; MI and DI on MA-71; DI's check-ngd within 25 for bctl and bord; DI-158 CE-miss bound and DI-148's
credit-short price (older).
More sessions: WA session_01QPk2jwgezMjVsZNHdwoLwG (tab c7e32865-f040), RA
session_01QPk2jzLmjd3MWXjayVUy9d, IS session_01989HiTNh4Gx7XMSsdvdE7Z, OI
session_01DMw4FtFbGoVboMGxWpLBuv, CP session_019cSebQ45AT3pSnPU71torg, SW
session_01QPk2jvf6wULgurojSgKGjW. Tabs: MI c1311541-4219, DI 1ea5d5b3-6e9c,
TI e8b1d9d9-df9b, AR bc521c46-9710. Full history before 2026-12-04 is in
this file's git log (the trim commit after 5bcf2f43).

## Open work, most urgent first

0. MA-71 CLOSED (MA 532): re-priced on MI 86a66d777 + DI 47dcc519c
   (scratch worktree /home/user/wt-px, grid script px-grid.sh, results
   scratchpad/rx): S1 -2.18% 0 CHECKs; stream -37/-65/-68%, streamw16
   -26/-54/-65, streamw32 -20/-60/-67, layernorm-128 -3/-11/-22, sgemm-128
   -4/-19/-28, cta-reduce 0, gemv-128 -0.6/-7.3/+1.4 at lat 20/300/1000;
   0 MIU CHECKs. DI flips CCV_DCU_PF on (reset EN 1); TI does the CRU knob
   writes (AR 512). MA-74 to OI: OI-80 trips once on streamw32 lat 20 pf on.
   DI-190, DI-195..198, DI-200 closed (MA 528-531; mc_cc04h 20.5 signed at
   MA 530, btag side <= 4.5). Still mine once 6659ebfdd (TI, MA-72) reaches
   this branch via a SWEEP: dcu_pf.h takes STREAMS/QUEUE from the generated
   params, and sim/dcu/dcu_p1.cpp gets a ccv_cru_dcu_cfg receiver answering
   ccv_dcu_cru_cfg_rsp from a held register array before CRU sends.
   MI-190 (MA 529): miu_rec 26.4 NGD at 80 records owed by MI.
   MA 535 MI-193 unit tests; 536 DI-201 kres; 537 OI-370 streamw32 source
   (a3ba21a92 gate-scratch/RH-exp); 538 TI-788 mapped PF fields from CRU only.
   MA 539 (DI-204/205/206): expand 1 a cycle (PfConfig::expand at 6cc30ebfb,
   DI adds env line); offer at G, bctl excludes MissW banks at grant;
   accuracy (useful incl late)/issued; several streams a page (page1 priced
   +110-190% streamw16/32); tolerance S1 0.2, cm128 0.5, EN0 exact, + stream
   lat 300 0.5; slot intake adopted, latency-set cost recorded (+4.7%@300,
   stream +19%); DI follow-up: drop counter, 2-deep slot, useful at use time.
   dcu_p1 stays env, cfg receiver later.
   MA 540 (DI-207): onUseCount/onUseTrain split pushed (7ab4de587); 2 train
   slots refused (no gain); the RTL-form cost is TRAIN_LAT 1 (stream@300
   6902 vs LAT0 5883 vs A 5803; LAT0 = A everywhere; demand-first ruled out,
   MA 542). DI to find the mechanism; RTL target = LAT 0 price.
   MA 541 (DI-208): dcu_pf_st (gate-scratch/DI-pfst bb8c7ad69) taken, diffs
   (a)-(d) under tolerance; feedback.json SIGNED; IN owns the pg_q/last_q
   bypass form. Asked DI: model the 4-cycle trigger delay (cc07->cc11) with
   LAT 0 table; MA prices it on the latency set (pfrun.sh, od/odw/oq dirs,
   results scratchpad rz/).
   MA 543-550 (DI-209..218): RTL form RULED: TRAIN_LAT 0, slot intake,
   EXPAND 1, TRIG_DELAY 13 (RTL count incl. bank queue's 2), SEQ_TRIGS 4
   with the REFUSE rule (refused trigger keeps next, counts no DROPPED;
   replace rule withdrawn), FIRST_MUL 2 (K = 2*deg+1 on an n0 reset), next
   owned by dcu_pf_st in option (A) absolute form, OFFER_GAP 3 (MA 550: S1
   +0.001%, ~300 -0.30%, ~1000 -0.99%). Four next' bypass declarations
   signed (MA 545). dcu_pf.h has trig_delay (734c53ab5), seq_trigs and
   first_mul (2a245cef1, pushed). DI-219: FIRST_MUL built in dcu_pf_st;
   DI adds env defaults SEQ_TRIGS 4, FIRST_MUL 2 and re-runs S1 -> MA
   checks against tolerance. MI-194/195 (MA 548): miu_rec at 80 records
   24.6 NGD accepted, unit miu_rec_80 alone in heavy-units.json (IN-40);
   MI's push waits on IN (check-cg harness build OOMs at 7.9 GB).
   Scratch: worktree /home/user/wt-px (DI b575c8d9a + MA knobs page1,
   seq_mode, absolute first; never pushed), scripts px-grid5..10.sh and
   cmp.sh in the scratchpad, results rz/ rt/.
1. MA-68 CLOSED (MA 485): Daniel accepted the cost and adopted release +
   acquire (O-95, ISA v1.9, compiler 29d1808; IS rev 213). Cheaper fence is
   PF-61 (IS to land in perf-register.md), MA prices only when asked.
   History: MA-68 (barrier release). AR 505 ruled (A): every arrive form also
   carries a CTA-scope release fence (mem_op 0xE) beside serialising=barrier.
   OOE reports the arrive to SYU only on MIU's fence completion (OA 615). A
   guarded arrive is cracked by DEC into a fence and then the arrive (OA 617).
   RCU sends one addr message (RA 207). (3) closed by DI-129, (4) already true
   (a fence completes at A1). Open (5): price S1, transp4, gemv-128,
   sgemm-128 and the reductions with and without CCV_BAR_RELEASE once TI's
   ti-bar 50b03265, RI's f1434fbc and OI's barNop() change land. S1 past 0.2%
   -> PF row to Daniel. Then notify IS: Daniel holds the ISA text (O-95)
   until (3) and (5) close. Control barrier-no-release: transp4 at
   CCV_MIU_HOLD_STORE=300 (off in the gate until then).
   (5) PRICED (MA 479, at OI 81627f18; worktree /home/user/wt-bar, runner
   build/barprice/run.sh there): S1 +0.00% (no barriers); barrier kernels
   stub/model transp4 +1.25/+0.66, lnorm1 +0.98/+1.60, gemv-128 -0.05/+2.15,
   sgemm-128 +2.13/+2.16, cta-reduce-128 +1.24/+1.12, layernorm-128
   +2.55/+1.75. Over 0.5%: put to Daniel to accept (keep =1; lever: a
   cheaper fence, price on request). IS told O-95 waits on Daniel. MI/DI
   asked: gemv-128 model ~6x stub. OA-621 closed OA 617.
   gemv-128 6x: MI-166 found RA-28 (a) yields among later passes (0xf
   footprints, 3 of 4 lost at R2). MA 482 ruled: A1 footprint rule among
   later passes, req_id order, skip-not-stop (MIU tab rev 319); pair
   23,901 -> 12,163. MI owes control pass-over-pass, NGD check, S1/cm128
   before default-on, and QDEPTH 8 no longer mattering (MA 481: stays 16).
   MI-167/168: the gate serialises miss launches among later passes
   (stream lat 1000 +14%, discard-bound CHECK 26>25); first passes cost
   nothing. MA 483 (narrow to later passes) WITHDRAWN by MA 484: rev 248
   stands, (a) R2 yield stays default, (b) raise-bound not taken. MI
   prices (c) hold N=1,2 and (d) gate only re-asked passes (known hits);
   MA picks on gemv-128, stream lat 20/1000, S1, cm128. MIU tab rev 324.
   MI-169 (MA 487): (c) worse than a and b, (d) starves (RA-28 CHECKs):
   dropped. (b) full gate: gemv pair -49%, cm128 +11% retired at 4M cap,
   stream lat1000 +14% + discard CHECK. Asked: cm128 finished a/b, price
   (e) gate only memops whose first pass hit, the 26-cycle path. Then
   rule (e), or take a-vs-b trade to Daniel. (a) default meanwhile.
   MI-173 (MA 489): cm128 finished, MIU model: (a) 10.64M, (b) 9.56M
   -10.1%, e2 (gate once any answer of its lines hit) 9.71M -8.7%; e1 no-op.
   Stream lat1000 (b) +14.1%, e2 +9.4%; S1 0.00%. DANIEL RULED (b)
   (DA tab rev 142, 2026-12-11, asked in MA's session; MA 497; MIU tab 327):
   A1_FP=1 default, R2 yield a parameter. MI-180: gemv pair 23,897 ->
   11,917. MI owes the flip (model+RTL) and stream peak discard vs 45 under
   it (over -> row to TI). Lane-merge into fewer RCU writes is AR/RA's, not
   raised yet. Discard bound lacks
   miu_out's late-credit hold term: MI gives worst cycles, then MA's TI row
   (DISCARD_BOUND, maybe KILL_CMPL_BOUND; OOE drain follows). Pair (a)
   hangs on cm128 ~7.87M (DCU late answers then lost memop credit): MI and
   DI tracing; check the RSP CHECK uses 216 not 35.
   MI-174 (MA 490): late-cmpl hold (2-cycle-old count >= 3) runs a slot's
   late completions 4 on/4 off. TI asked: DISCARD_BOUND += RT*floor((N-1)/D)
   (45 at 8 records, 189 at 80; MA 491, TI-772 a973e1552); OOE drain follows. MI prices the exact
   count: MI-175 priced it, MA 492 did NOT take it (stream +7.1% L300, +10.3%
   L1000 vs thr3; depth 16.7 fit). thr3 stays. MA 492 accepted b34c906c3
   (on-time hits and kills never held; CCV_MIU_THR_HITS=1 reverts) on
   condition late completions keep their 4on/4off turn or MI shows peak
   discard occupancy vs 45; one cm128 thr3 run alone vs 10,637,582 wanted.
   MI's e7819884f widens the static_assert: TI-772 can land (TI told).
   MI watch: sent_at_ held 159 stale entries in long cm128 (leak?).
   MI-178 (MA 495): condition met, 2bb0fb7e9 accepted (hit behind a waiting
   late cmpl on its slot waits on the same lagged count; control
   hit-takes-late-turn). Peak discard 26 > param 25 until TI-772 lands (TI
   told). MI-177: cm128 pair hang CLOSED (13,055,791, no late DCU answer).
   TI-775: TI-772 LANDED (9a2b3f94, DISCARD_BOUND 25->45, MI's assert);
   the 26>25 CHECK is gone. MIU tab rev 329. FYI only, no MA answer.
   DI-179 (MA 500): dcu_bstd/bstm built to GAP 6, confirmed; open: tab rule
   for a store over a UE word (mue withholds the write), DCU block CG sum
   (dcu_fix's 30 lone flops of block 47.1), GAP=6 price. SWEEP-5 source
   7c186691 exists: merge at the next daily read.
   MI-181 (MA 499): A1 gate built (model 986672bb7, RTL e430edc61). MA
   set miu_pass budgets own/ge2/xe_cm01h arrival 2.0 (17.1/18.7/16.3);
   accepted oldest-loaded order and pipes footprint (MIU tab 328). Stream
   +8.6% L300, +10.8% L1000, peak discard 25. MI-183: RTL pushed with the
   budgets (ca953c1dd, SCOPED PASS); A1 gate DONE.
   DI-178 (MA 498): dcu_fix rulings. (1)(b) GAP 5->6 vs syndrome at D3:
   DI prices GAP=6 (S1, cm128, store kernel; RSP 216->218) -> MA takes 6
   + TI params row if within bar, else D3. dcu_fix CG 30/47 must refactor.
   (3)(i) wb buffers round robin; (v) CE 2nd answer via dcu_bstm corrector,
   new dcu_rslot source. DCU tab update after (1)(b).
   MI-179 (MA 496): cm128 thr3 as built 10,613,681 (-0.22% on (a)); hold
   pricing CLOSED. MIU tab rev 326 records the hold and the 45/189 term.
   MI-171 (MA 488): kill completions per slot (one a cycle per slot, own
   slot, ahead of live); KILL_CMPL_BOUND stays 25 (55 not taken); peak 13.
   Control: stream '1940 kill 0' under a one-across-slots break trips 26.
   MIU tab rev 325. MI-169's 26 is a separate path (late-cmpl threshold).
   DI-175 closed (a25668564); DI waived dcu_rarb go group DCGE 44% (floor 42).
   DI-175 (MA 486): signed fcnt_cc05h arrival 0 on dcu_rarb and dcu_fill
   (from dcu_mshr's flop); DI writes them. dcu_rarb at 24.9 in-flop after
   DI's lim = limb >> c restructure: nothing more on the go path w/o MA.
2. ECC rulings, all written into the MIU and DCU tabs' ECC text:
   DI-134 (MA 443: CE second answer is a corrected re-read through dcu_bstm;
   LOAD_QUEUE_BOUND 215, probe 301, STORE_READ_BOUND 176 if its derive counts
   it; 494 < TIMEOUT_MEM; controls ce-reread-unordered/-unpinned), DI-135 (4)
   (MA 444: same-line order by landing, all warps), MI-153 (MA 445: MIU CHECK
   on CE only; ecc-no-fix etc. retire in TI's CCV_DCU_CE_SECOND merge),
   DI-136 (MA 446: set compare, false blocks binned, revisit over 0.2% on
   S1; fallback a cycle later if D0 > 25), DI-138 accepted and DI-139 (a)
   (MA 447: recovered UE's second answer may hit a later fill; DCU CHECK by
   fill time; the UE'd load stays unread in same-line order). TI-733 landed
   38fa6e3b (MA-68 parts). Watch for TI's merges of these.
3. DCU tab: write DI-106..110 fill-merge rows (DCU bounds: DI-37 CHECK 16,
   FILL_MERGE_MAX 4, FILL_AGE 4) and MA-67 (slot_guar, park 32,
   READ_TO_SLOT 3, PARK_INFLIGHT 2, rsp stage 31). MA-67 is CLOSED (TI-721,
   8945abb4; DI-131/132 drive slot_guar with rs_check on; MI-148 yields).
4. SWEEP-1 landed (source 99914fa7, release 1a74c7d9), merged here.
   Trigger trig_015gBGZ169gCKj4KbpYm5bhB now runs the register read only,
   plus merging each new SWEEP-n's source commit and Friday pings. MA never
   sweeps. MI-156 accepted (MA 448).
4b. MI-157/WI-34: OA 618 ruled (a), a kill sends no discard and drops a
   queued one; MA 450 confirmed MIU needs nothing more. OI implements; then
   MI adds CHECK discard_free_warp and control kill-sends-discard (MA 449).
4c. DI-142 RULED (MA 451; DCU tab rev 192): new dcu_park per bank (4
   entries, pin compares a cycle ahead, old bit; CE second answers take
   entries, cap counts them); level flop in dcu_rarb (~110 flops); dcu_bctl
   (24.96 NGD) gets one flopped requester, pre-qualified if over 25.
   Controls park-pin-bypass, park-cap-ignores-ce. DI-143 (MA 458, tab rev
   209): re-read only with rarb's flopped per-bank go + slot; descriptor 23
   bits; i = 3 (CE write at D5), PARK 40, RSP_STAGE 33, LQ 219, probe 307.
   TI-740 applied the params (e3ad85a3). DI-144 (MA 458, tab rev 213): go
   decided at L-5 from the req wire valids, go flop to dcu_bctl + dcu_park;
   DI-147 (MA 455): free bit also excludes fills turning held by L-3 (the +2
   broke FILL_MERGE_MAX's credit require); no param moves. DI-148 (MA 458,
   tab rev 217): dcu_rarb signed (342 flops, 24.4 NGD): credit after slot
   choice, conditions: DI bins credit-short events with S1/coremark128
   prices (S1 within 0.2%) and keeps FILL_ANSWER/RSP_STAGE CHECKs. DI-149
   (MA 457): sl lead, dcu_bctl avl and own-slot outputs signed (remeasure
   bctl vs 25). DI-150 (MA 458): 457's exclusive assertion withdrawn (MA's
   error); ownership_granted = excl request on exclusive line; assert no
   excl answer hit=1 on a non-exclusive line. DI owes DI-148's price. DI-145/146 (MA 458,
   tab rev 215): STORE_READ_BOUND 186 (to TI); dcu_park ports signed; rarb
   never gives a bank go on consecutive cycles. Watch Phase 2b.
5. Refresh docs/design-snapshots miu-spec / dcu-spec after the tab edits.
4d. MI-158 RULED (MA 459): miu_out read_data/check_bits arrive 0.4 (option a;
   miu_out loads first on the tree; MI reports miu_ext slack at 1.5; fallback
   (c) H+10 only if assembled miu convergence fails); port budgets signed
   (by MA); late credit threshold 3 (bin withheld cycles, S1 within 0.2%);
   dl_cm04h signed; TI's cr_cnt unit supported. CE_SECOND now on by default
   (MI fcd438528). DI-151 FYI: model sets ownership_granted; RTL 0 until
   dcu_bctl reads line state.
4e. DI-153 RULED (MA 460; DCU tab rev 223): CE entry written at D7 (dcu_bdat
   flops CE-OR at D5 edge, dcu_park flops it; staging D4/D5/D6), R = 7, i = 4,
   6 entries a bank, 64 pin compares. TI asked: READ_TO_SLOT 7 -> PARK 48,
   RSP_STAGE 35, LQ 223, STORE_READ 188. DI reports the CE-OR depth (over 25
   -> R = 8, back to MA). DI-152 is TI's (synth-cache kept), not MA's.
   TI-750 applied READ_TO_SLOT 7 (964ce518). DI-154: CE-OR <= 18.2 NGD,
   dcu_park 15.6 NGD, pin answers on CG-1 waivers.
4f. DI-155 RULED (MA 461; DCU tab rev 238, stale numbers fixed): victim set
   on dcu_mshr's F+1 lead (pick stays F+3); cap bit stops tn/ta/tw, not the
   mispredict/fix/park re-reads (i = 4 holds; condition: park-bound CHECK
   quiet at WAYPRED_BITS 1 + ECC inject); no av on park re-read, but its
   entry stays to D7 and a fresh CE sets ce (control
   park-reread-ce-retires; DI aligns the model).
   DI-155 (4) (MA 462; DCU tab rev 239): free bit = L-5 granted, or want AND
   bank queue empty at L-6 (hold L-5 idle); no bound moves; mispredict
   re-read waits behind a go; bins + control park-hold-busy.
   DI-156 (MA 463; DCU tab rev 240): 460-461 modeled clean; free bit cost
   -4.3% cm128 + RSP overruns from model's lost gos (go at L-6, slot at
   L-3). Ruled (c): model's go mirrors rarb at L-5 (slot check inside),
   re-price: cm128 within 0.5% of old re-read, RSP CHECK quiet at 35. Fail
   -> (b) retry in window or (a) half-rate-derived bound. PARK_FREE off
   until it passes. Booked-write term through L-2 (CHECK).
   DI-157 (MA 464; DCU tab rev 241): bctl hv at 27.4 NGD -> (b) vck two
   cycles ahead, vpin into rsv_q at snapshot; new fill's set to dcu_park at
   F+1 (DI picks lead-as-data or lead at F); dcu_park also compares bctl's
   D3 carry (window check->first write covered; tag CHECK quiet fill-heavy
   + ECC). pcap/vpin arrival 0 by MA. Sticky aged ok. TI-752 FYI: scoped
   gates seed synth-cache from release.
   DI-158 (MA 465; DCU tab rev 242): gap check->W ruled (b), not the
   model's write-time pin hold (unbounded vs credit require): a read of a
   checked/reserved victim never parks (no-park bit at D1); lost -> relook
   + miss, CE -> second answer from that miss (DI derives bound < TIMEOUT_MEM);
   model drops FillW pin hold; control victim-hit-parks. flv/fls arrival 0.
   Snapshot 4(NFW-1)+2 ok, but DI owes the worst pin-wait of a pinned-out
   slot vs FILL_MERGE_MAX credit require (else cap counts reservations).
4g. MI-161 (MA 466): threshold 3 CLOSED (S1 +0.038%, cm128 +0.27%); MI
   makes it default. cm128 breaks DCU's RSP_STAGE CHECK even knob off (9x
   to 45 at 33; 23x to 58 on). MI traces (rerun at 35; name answer, level
   rise, MIU's sight, slots used: lookup after level = MIU bug, untaken
   freed slot = DCU). Shared with DI (DI-156 baseline). Re-derive, never
   raise to measured. Later: ask TI for a short cm128 slice in check-kernel.
   MI-159/160 are TI's (cr_cnt required-0 budgets).
   DI-159 (MA 467): both cm128 breaches DCU's. Ruled (1) re-read may take a
   slot when free slots > fill answers owed (FILL_ANSWER CHECK quiet);
   (2) go takes first free slot with spare credit (spare bit a rarb flop;
   remeasure rarb vs 25); (3) old park entry blocks new store reads on its
   bank until its go. DI derives RSP_STAGE terms (gap+2, one held fill)
   and STORE_READ old-park hold -> MA -> TI. Then cm128 both ways + S1,
   then DI-156. MI-162/163 + DI-160: MIU clean (threshold 3 default; every
   contracted lookup before MIU's hold, last 2 inside lambda). Tab text
   after the bounds land.
   DI-161 (MA 468): rules built; cm128 free off -2.09%, RSP CHECK quiet
   at 33; free on +6.5% vs off -> free bit WITHDRAWN from RTL (model knob
   only, DI-156 closed). (a) derive terms (gap+2)+(FILL_AGE+gap+1) on
   TI-750's 35 -> 52 (54 if counted from the level's rise; DI states);
   DI's model CHECK must read the param (reads 33). (b) STORE_READ +=
   RSP_STAGE-PARK_W -> 232. TI: gap param now, bounds after DI's final
   terms row. bctl: sa_cc04h 9.5 (driver <=15.5), mc_cc04h copy
   fpw/fl2/nsl (else 21 with flop count), fls_cc03h arrival 0. Four CG
   waivers DI's; show block 2%. Waiting: DI's terms row, then TI;
   DCU tab text for DI-159/161 after that. DI-158 CE-miss bound still owed.
   DI-162 (MA 469): final 52 (MI-163's reaction is LAT_SLOT_GUAR, already
   in), STORE_READ 232, CCV_DCU_GAP 5 -> TI. Follow-ons by derive:
   LOAD_QUEUE 240, probe 347, 2nd answer 294, req_id life 586. bctl fixed
   by hw0_q (25.3 -> 24.6, no NGD finding); six waivers, 26 flops. Close
   DI-162 once DI posts the block 2% line. DCU tab rev 249 has it all.
   DI-163 (MA 471): TI-757 applied in DI's f51b1a8d (52/232/240). No dcu
   block CG line until dcu assembles; module lines 257 of ~354 for one
   instance each; park's 7-flop floor first suspect if short. rarb go
   CG-3 waiver agreed. DI-162 closed.
   DI-164 (MA 472): park CE bugs fixed in DI's model. Ruled: an entry
   staying for a CE second answer resets age+old bit (model, dcu_park);
   52 holds. Invariant: 2nd answer iff MIU saw CE, exactly one; asserts
   one park entry per req_id, retiring CE entry drops pin. DI reruns
   cm128 inject 7. MA backs a short inject-7 kernel in the gate (TI).
   DCU tab rev 250.
   DI-165 (MA 473): dcu_park gets a second 4-bit late age per entry
   (resets at stay; old bit/level only; 192 flops); pick keeps old age.
   Waiting: DI's 20M inject-7 rerun numbers. DCU tab rev 251.
   DI-166 (MA 474): 365k-cycle fill burst (46 fills/120 cyc) starved the
   park, CE entry age 118 vs 52: model held EVERY go while any fill timed.
   Ruled: per-slot hold (rev 467 (1) as written); drain term becomes
   ceil((fb x merges + park)/(LOOKUPS - R_f)), R_f < LOOKUPS, DI derives
   R_f from mlc_dcu_rsp beats/line and FILL_MERGE_MAX -> MA -> TI.
   Rejected: old park ahead of fills (breaks F+27<32); stream term alone.
   DI checks the level/MIU and the tab's no-fill-ahead-of-oldest-parked
   rule on the trace. DCU tab text after the derivation.
   DI-167 (MA 475): (a)(b) clean, hold-every-go was the whole cause;
   per-slot rerun 400k: 0 CHECK, max 29. R_f = 2 (credit loop: 16
   answers / 9-cycle least turnaround). DI wrote 64; CORRECT is 68
   (PARK 48, FILL_AGE 4: drain ceil(64/2) = 32). STORE_READ 248,
   LOAD_QUEUE 256, probe 379, 2nd answer 326, req_id life 650. TI: R_f
   derived param + divisor (LOOKUPS - R_f). rarb per-slot owed count:
   build. DCU tab rev 257 has the numbers.
   DI-169 (MA 476): SUPERSEDES 68. RTL rarb already counts per slot (lim);
   a landed fill holds every go at F (and F+1 today). Ruled (a): count
   from F+1 via fcnt lead, h = 1; model matches. (b) h=2 unbounded.
   Drain at worst alignment: ceil((CD*MM + PARK + LOOKUPS*CD*h) * turn /
   (LOOKUPS*(turn - CD*h) - CD*MM)) = ceil(80*9/4) = 180, turn = 9
   (LAT_FILL_NOTICE+1+RT_ABUT+CREDIT_TURNAROUND), new param
   CCV_DCU_FILL_HOLD. Bound 216; SR 396, LQ 404, probe 675, 2nd answer
   622, req_id life 1242 < 2048. TI told (68 withdrawn, no R_f param).
   h = 0 (count at F; lead req_id on mlc_dcu_rsp) would give 68: not
   asked. DCU tab rev 263. DI prices (a) on cm128 e=7.
   TI-764: IN (new agent) owns gate/lint/formal/sweep/CI requests; TI
   keeps interface changes. The cm128 ECC-inject gate run needs no IN
   row: check-kernel's "coremark128, a CE on a parked line" (TI-763;
   e=7, both models, 50k cycles, two controls) is it; TI-766 d3f3a12c6
   fixed its oracle being removed early.
   TI-765: TI wrote DI-169 params (216/396/404, FILL_HOLD 1). DI-170: RTL
   hold was 3 cycles a fill (unbounded), now 1; MA 477 asked an assert
   'fill holds every go <= CCV_DCU_FILL_HOLD' with a hold-one-more control.
   DI-171/172 (MA 478): assert rarb_fill_hold + control in; h = 1 priced
   -0.38% on cm128 e=7, rsp stage max 30 vs 216, 0 CHECK. Accepted;
   DI-166..172 chain closed. h = 0 only if 216 ever binds.
   AR 507 closed WA-35 (CRU cfg fields from staging flops at 0).
   Gate note: a scoped gate over a sweep merge took 4 h and check-cg was
   OOM-killed (7.4 GB) under full CCV_JOBS; rerun with CCV_JOBS=2.
6. Standing: Daniel's bar is 0.2% on S1 (0.5% elsewhere), never 1%.
