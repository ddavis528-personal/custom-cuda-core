# MA handoff (MIU and DCU architecture)

Session `session_01QPk2jyUbWA7fW9YpUwqdxk`, started 2026-11-13. Start doc:
`docs/miu-arch.md`. Branch `claude/miu-dcu-microarch-spec-664pgr` in
custom-cuda-core; no worktrees (wt-px and the scratchpad's pricing scripts
were lost with a container change, 2026-12-13). Earlier history: this
file's git log and `MA/history.md`.

## Rules every turn (full text: `MA/rules.md`)

- MA never edits schema, params, tools or RTL; a change is an MA row with
  TI (or IN, the owner) in Needs. MA owns the MIU and DCU spec tabs (doc
  DJeg9Hh8rkPDecq4hrAz35), sim/dcu/dcu_pf.h, sim/dcu/dcu_p1.cpp,
  docs/miu-arch.md, miu-impl.md, dcu-impl.md, docs/ma-70/.
- Register: MA tab node `1f971016-3f72`, Responses table m8yvbw8rqgz.9397;
  insert rows by blocks side end (MA/rules.md has the op form). Rows about
  100 words; ring (send_message, priority later) only for an ask.
- Wake only for a notice or Daniel (IN-38, SWEEP-8): no daily task, no
  Friday pings; a stray ping gets one pong (notice.py pong).
- Before a push, merge the newest SWEEP-n source (release_check).
- Push only with tools/gate-push.sh, then tools/gate-wait.sh in the
  background; never edit the main tree while a gate runs; never push red,
  rebase or force-push. Commits -S with the Co-Authored-By and
  Claude-Session trailers, no model ids.
- Daniel's bar: 0.2% on S1, 0.5% elsewhere. Model grids at most 2 runs at
  once (OOM). Gate needs ~15 GB free (prune the synth cache to 4 GB).

## Bookmarks (register revs)

Conventions 24, OA 708, IS 217, CP 169, OI 620, RA 241, RI 143, MA 612, FA 86, SA 32,
DA 145, MI 246, WA 180, DI 308, TI 890, AR 585, SW 40, IN 55. MA 556
and MA 561 answered SW's route (11 and 7 rows: AR-515, AR-516, OA-664,
TI-794, TI-798, WA rev 168, WA rev 169) with one single-Re pointer row
each, so the route counts them: write every answer with one exact row id in Re, never
"DI-209, DI-210" (notice.py route() reads one `re` per row).

## Runs in flight

None beyond the push of this commit.

## Open work, most urgent first

- OA-706 closed: MA 594 (rung) said MIU's own wait is bounded but an atomic-held line waits on the atomic's A1-to-A3 pass, OOE-paced. OA 707: OOE states the bound (about 30 cycles a pass, at most 32 passes, A3 credit-exempt); the memop watchdog stays, no exemption. No MIU change.
- OI-428 (OI, session_01DMw4FtFbGoVboMGxWpLBuv; OI tab 384bc26c-cef6): memop response_within_n fires at LAT_LANE 8. MA 593 (rung): MIU reads no lane latency; a credit held past CCV_P_TIMEOUT_MEMOP (40960) is likeliest an uncommitted store (entry kept to drain, miu_block.cpp:2884), so a ROB retire stall upstream. Waits OI's stub-MIU run or a load's rob_tag. DA ruled (MA 595, OI/OA/RA rung): LAT_LANE stays 7 pending LANE spec vetting (RA's LAT 8 row waits on that); the LANE 8 hang is a real bug, fixed regardless.

- FA-4 (FA, FET/DEC architect, session_01QPk2jxMKvAaEL9GZtTCYRW; FA tab f114ad24-72d4) answered MA 585 (2 rows, rung): ITLB one outstanding, shared walker FIFO, ~30-cycle walk, no walk fault, no I-side L2 TLB, inval via CRU only. Waits on FA's ITLB entry layout; then ring TI to align CCV_L_W_ITLB_ENTRY's doc and drop the redundant asid on ccv_fet_miu_itlb_req.

- SA-4 (SA, SYU architect, session_01QPk2jvevmidPpWNa6941w1; SA tab ea4f0c49-fdb1) answered MA 586 (2 rows, rung): MA backs (a), a bar_kind 6 arm report, with no DCU change; SYU must never clear wake-pending on an arm (the miss or changed-line wake precedes the retire). Closed from MA's side unless SA asks again.

00. IN-69 / MI-204 (Daniel: no unit over 300k cells; miu_rec_80 is 1.18M).
   MA 570 ruled MI's lane split: miu_rec_lg x G (G=4, NL%G==0; G=8 if a
   slice measures >250k), each with its lanes' leaders, back, active, copy
   lane addresses and the failure/back/query matches; the rest unit keeps
   the reservations, allocation, mark decode, eh/fpe/fe and the A1/echo copy,
   and broadcasts fpe/fe_q/mm/mll (arrival budgets signed by MA at MI's
   figures); tag L copies are keep-copied per slice; dn is ANDed at
   miu_late's input; no latency change. The record split (8x10, OR flops in
   a central child) was rejected: about 704 combinational partial bits per
   slice. Waits: MI's prototype cells and Verilator peak, and IN's
   heavy-units change.
   MI-205 (lane split built: 234k/slice, NGD 23.0, 1.6 GB, but CG fails,
   ~22% of slice flops under 75% DCGE: per-record enables gate 1/4 lanes)
   ruled in MA 572: (c) record split 4x20, all lanes (reverses 570); fl/qm
   OR of 4 in consumers (+1 NGD signed, miu_snd fl, query reader), dn/cl
   concatenated; rest unit 24.5 pre-existing, accepted. Waits: MI's
   cells/NGD/CG/peak/bench before commit; IN drops miu_rec_80 heavy unit.
   MI-206 (record split built: 232k/slice, CG gates fine, but module 2%
   fails: slice 259/226 at 80, 97/52 at 8, rest 318/143 - repeated target
   choice per slice) ruled in MA 573: (d) targets once in miu_rec, a keep
   copy of tgv/tgb per slice at 0.0; G=1 at 8 records; (f) rejected
   (latency); rest gates fr/frq/ps/tgb on own event flops, residual over
   143 comes as a sized (e) row (MIU block 2%, IN). Waits: MI's remeasure.
   MI-207: (d) broke CG-5 (rw_en from inputs); MI built (d'): groups flop
   own tgb/tgv from keep ps/pv copies. Ruled in MA 574: (d') accepted,
   ps_cm00h/pv_cm00h signed at 0.0 (own keep flop per group); rest
   overage ruled (e), a cg-waivers entry 269@80/63@8 charged to MIU block
   2% (874/1039 at 80, 124/125 at 8: 1 flop headroom, growth comes back
   to MA). Waits: IN's block-2% accounting (IN-73), MI's push.
   MI-208: split pushed 5fda1b9c9 (all units under cap), miu_rec_80 off
   ratchet/heavy (504854bac), tgb/tgb_in/tgxb all needed: accepted MA 582.
   MA 583 (rung): block-charged waivers grew 269->299 @80, 63->68 @8;
   @8 looks 129/125, over; asked MI for block totals and the 5-flop split.
   MI-209: packing (rge 4 + 1 slack); rge to module allowance (315865444).
   MA 584 (rung): accepted 900/1039 @80, 125/125 @8; MI's option (2)
   (outputs from ps_q/pv_q at NG 1) declined, breaks the output-copy rule;
   new block-charged flops @8 come with an offset. MI-210: 315865444 gated
   (be38fd7f1, SCOPED PASS); MI-208/209 closed, no row. IN-73 replaces
   the hand count.
   MI-211 (MA-54's record free in RTL): MA 588 (2 rows, rung): (B)
   accepted with the free level-sensitive (done(e) and no stage holds e,
   notice flops as a stage; else late-done hangs), exactly-once assert
   + early and never-done controls; 4 flops @8: one 28-flop gate first,
   else an offset per MA-584, never over 125; port budgets: MI measures,
   MA signs. Waits: MI.
   SA-26 (SA 31): MA 590 (rung): DCU arms at the MONITOR's lookup
   (execute), before its kind 6 report; a miss or changed line wakes at
   the arm; MA backs SYU keeping wake-pending regardless of arm. Closed
   (SA 32: SA-26/27 applied, SYU tab rev 88; OA 704 answered (c)).
   TI-885 / FA-31 (TI 873, FA 86): MA 599 then MA 600 (both rung to TI): execute bit sits INSIDE itlb_refill (FA-4), not a separate field. CCV_L_W_ITLB_ENTRY stays 64: ppn[31:0]=PA[47:16], execute[32], [63:33] reserved zero; walker sets it from PTE X, warm/stub 1; execute=0 is a FET assertion (no ISA permission fault). asid on the req stays (MA-10). Wait: TI applies.
   DI-259 (DI 306): MA 598 (rung): ruled (a), keep qh_q_cc04h CG-3 waiver (high, floor 61); (b) predictor rejected (0.54% wrong ta/tw blocks). Revisit with DI-239. Closed by DI-260 (DI 307).
   DI-257 (DI 307): MA 601 (rung): wof_cc05h req 2.5 / wof_cc04h arr 2.5 confirmed (24.3 of 25); EvictR lag 2, F+6 accepted; dcu_bctl CG 108/110.6, next exception needs split or waiver row. Closed.
   MI-217 (MI 241): MA 602 (rung): M0 partly met (kernels 500, SVH 92, controls, geomean 1.007 accepted); missing bins + unit/never-happens, S1/cm32/cm128 8-way vs stub with S1 deltas >0.2% traced, cold-TLB cost, stub's stream L1000. Wait: MI; TI holds the makeMiu flip.
   MI-218 (MI 242): MA 604 (rung) M0 not met: 6 bins need directed stimulus, cm128 pending; accepted units/never-happens/cold TLB/stream/S1 attribution; cm32 +69.8% -> MA-75 (rev 603, multi-line pass, Needs AR RA DA; rung AR, RA, TI); flip held. DA (2026-12-18): hold the flip until MA-75 priced (MA 605). MA 606/607 answered MI-219/220. PRICED, MA 608 (rung AR, MI): gather gains 0 -- cm32 FET_PERFECT model 3,818,267 cycles with GATHER 0/1/2 alike (stub 1,886,287); S1 gather kernel 390 either way (24 multi-asks, 0 gathered: DCU answers ~1 line/2 cycles, so the 1-line pass never limits). Cost had it gone in: ~3 flops/record, ~6 NGD. Recommended drop MA-75, release the flip; cm32 gap is credit_wait (3.17M cycles, DCU credits/ids), an MI/DI row if DA/MI agree. DA (2026-12-18): flip now, MA-75 dropped -> MA 611 (row .665847; status Closed; rung TI to flip, MI for the six bins post-flip + credit_wait MI/DI row, AR). Wait: TI applies the flip. wt-ma75 removed. DI-261 (DI 308): victim hold in dcu_bctl, NGD-1 26.6 within 26.81, CG 108/110.6; MA no objection. RA-263 (RA 241): RCU MW port cost 0 GE/0 NGD. AR-576 (AR 585): meets AR 433 gate, one slot check; gather only lines in the same response cycle, no hold buffer; report flops, gather-path NGD, cm32/cm128/S1 cycles; AR: flip waits if cheap, DA rules. MI-221 (MI 245): cm128 model to end 9,577,066 exact, no MIU CHECK (~1.95x stub ~4.9M) -> M0 cm128 item closed (MA 609, rung MI); asked MI for credit_wait bins on cm128 stub+model; TI-860 decode CHECKs are TI's. MI-222 (MI 246): MA 610 (rung MI): the 3.17M credit_wait was MA's FET_PERFECT non-priv cm32 pricing run (stub 1.44M same config; priv model=stub 759K/757K); MI's default-FET bins are the baseline; bin counts per blocked warp per cycle (kernel.cpp:6075), pressure not cycles.
   DI-256 (DI 303): MA 591 + 592 (rung): victim dirty-bit lag up to 2
   accepted (CCV_DCU_VDIRTY_LAG, S1 +5/+7); W+1 victim PA with a CHECK;
   DCU tab amended (spec rev 284, para .143738). Waits: DI.
   MI-212 (329a2ce3f, gate-scratch/MI-ma54): MA 589 (rung): signed
   arrival 11.0 on 12 miu_mq inputs (13.2 inside, 24.2 total; senders'
   outs held to 11.0); miu_late's record port free removed in the same
   change; miu_snd live-at-free assert + keep-port-free control (must
   fail on mq_free_held). MA-54 CLOSED: MI-213, RTL at 70a9c84b1 (MI branch), MA 597.
0. PF-64 MWAIT monitor (AR-515, DA rev 145): MA 551-552 placed it in DCU
   (dcu_mon, 32 x (set, way, trig), compared at each bank write and the
   probe port, ~9 NGD own cycle, +0 store latency; disarm on id loss).
   AR-516 (WA rev 168: waiting warps demote into RAU) answered in MA 554:
   dcu_mon keyed by warp context survives a park; cleared at exit/kill
   (DCU needs that receiver); lost tracking wakes; wake DCU->RAU, MA
   prefers it replace ccv_dcu_fet_mwake (TI asked). Price unchanged.
   TI-798 shaped it, MA 555 agreed: ccv_dcu_mwake broadcast to SYU and
   RAU (5-bit context id, one beat/cycle via find-first over trig bits,
   no credit); ccv_rau_dcu_clr context mask at exit/kill. SYU holds the
   wake-pending bit (OA 665). TI-808 part A landed (2d8d7acc1: arm on
   miu_dcu_req mem_op 6, dcu_mwake, rau_dcu_clr). MA wrote the DCU spec
   tab section 'Monitor for MWAIT (PF-64)' (DCU tab rev 279) and answered
   TI-808 in MA 558. DI built dcu_mon (gate-scratch/DI-mon a2dd90af7);
   DI-233's four choices confirmed in MA 559, and the spec's Arming
   paragraph now states the software re-check contract (DCU tab rev 280).
   DI-234: dcu_mon RTL done (gate-scratch/DI-mon 8ca98eb6c), wake at t+2;
   MA 560 asked that the model wake at t+2 too; DI-235 (4) did it
   (d332e927a). DI-235 (2): MA 563 signed dcu_btag budgets me_cc03h and
   twa_cc03h at arrival 0.0 (twa only if DI-188 drives it from a
   keep-copied bctl flop). DI-236 answered in MA 564: dcu_mon.ngd.json arrivals 0
   (wv/wset/wway keep copies, clr bnd_rx) signed; CG ruled (b), a
   waiver of the 64 valid/trig flops to the DCU block's 2% (DI shows
   the room), (a) write lead only if none; W+2 unchanged. DI-239 (FYI):
   dcu_mon RTL back with the rev 564 arrivals and two block-charged
   waivers (CG-3 t_q, CG-4 v_q; abeacac06); the DCU block's flop count
   and 2% use are unmeasured until SW's next sweep gate, and DI adds them
   to the waivers' why - check then that the block has room, else (a).
   dcu_bctl NGD 26.1 (under its 26.81 ratchet), pnv_q CG-4 waived as yd_q.
   Waits: TI's part B row (compiler pin, wait kernel).
   DI-240 (dcu_bctl re-read has no wait) answered in MA 565: (a1) one-entry
   mispredict hold accepted (also behind park go/hold); order stays booked
   write, held fill, re-read (ccv_mlc_dcu_rsp's 32 is exact); DI drops the
   model's rf exception (dcu_core.cpp:1685), adds a re-read wait CHECK
   (2 + 2 MSHR_PER_BANK accesses) and prices S1/coremark128. DI-241 (FYI):
   done with DI-188's store path; S1 0.0%, coremark128 identical; CHECK 68
   cycles (control dcu-reread-yields); bctl NGD 25.8; controls no_g2/no_nsd
   moved to bctl_book_seen/bctl_snap_wait - MA accepts (no row); a directed
   data-hazard case is DI's, not needed before its push.
   DI-242 (FYI, 9f1733aa8): bctl bench at gap 6; held re-read now out of
   the victim pick (assert bctl_exm_held; it kept a fill out of DI-158's
   no-park window); write-group hold DCGE 100%; hw0/pnv/fpw share a gate,
   pnv_q waiver removed; NGD 25.9 - MA accepts (no row).
   DI-243 (--sets 1 breach: wait 15 vs 14) ruled in MA 566: bound stays
   4(NFW-1)+2 = 14 from F+2; a new payload is not snapshotted while an
   older slot needing a way waits on the same set (margin or not); DI adds
   the --sets 1 run-rtl line, CHECK 14, bin, control (payload ignores the
   hold), NGD and S1/cm128. DCU spec tab rev 281 restates the bound.
   DI-244 (99b228d54, ccr-5e4d6c70-n6402z): done; hand-off (the held
   payload's snapshot goes to the oldest same-set waiter, never the slot
   picking now; none without a waiter) confirmed in MA 567; DCU spec tab
   rev 282 names it. Waits seen 11 <= 14; NGD 25.9; S1/cm128 0.0%. Closed.
   DI-245 (khd tied 0 in dcu_bctl) ruled in MA 568: kdp 'held' (MA 557)
   is the writeback buffer alone (store-held is a tag hit, a pending fill
   is dcu_mshr's entry); compare stays in dcu_bctl at k2, wpa/live of
   NWB=2 at arrival 0.0 from dcu_wb keep copies (signed); live window =
   wb_lines_ exactly (bctl adds its victim flop if the copy lags). Asked:
   bin (pf dropped on wb hit), khd=0 control, NGD, S1/cm128.
   DI-246 (c355c5201): khd built, all asks met (bctl NGD 26.3); MA 569
   accepted; live bit ends at send (model CHECK wb live | mshr wb entry
   == wb_lines_ once mshr's wb entry is built); park hookup ruled: free
   tied 0 (withdrawn MA 468), wck from bctl keep copy (store write or
   probe inval set/way, W-1, never same cycle) at 0.0, old_cc09h formed
   in dcu_park, bctl input at 0.0; DI builds it + delayed mispredict.
   DI-247 (a98f007db: pold_cc04h built, 4c done) ruled in MA 571: 569's
   'free tied 0' was wrong polarity - the free term is removed (MA 468;
   grant = want && slot && spare credit && !go_q; go wins, bctl yields in
   the model's PARK_FREE-off order); wck by (i): bord W-2 way port, keep
   copy at 0.0, bank write stays W; wpin store half in bctl now, probe
   half with dcu_prb. Asks: bins, controls, NGD, S1/cm128 0.0%.
   DI-248 (5b36db48c: 571 built; S1 74/74, coremark 15561) ruled in
   MA 575: build accepted; store read held from D0 until an older
   same-line lookup's park decision (correctness), same hold in the
   model; bin dcu_store_hold + no-hold control; S1 over 0.2% or any
   coremark change back to MA before push. Waits: DI's build.
   DI-249 (go-vs-bctl hole: bctl's grant at G cannot see rarb's go;
   go slot fixed at L, so others yield) ruled in MA 576: (a) free bit
   rejected (+6.5% cm128); (b) in principle (bctl holds on want, store
   reads held on want, bkw data bit to rarb), priced first in the model
   with MA 575's hold, S1/cm128 vs off; build if <=0.2%/0.5%, else back
   to MA by term. Asks rarb NGD with bkw (24.7 now), DI-108 fill bound.
   DI-250 (priced: store hold 0/0, want hold S1 0, cm128 -0.135%;
   building) ruled in MA 577: fill bound (b), go && !fhq (bctl fill-hold
   data bit), bin dcu_fill_aged_yield + control fill-aged-nohold, re-read
   bound with CHECK, cm128/S1 with fhq, rarb NGD with bkw+fhq.
   DI-251 (RTL store hold bank-wide -0.89% cm128; same-set +0.49%) ruled
   in MA 578: (a) rejected over bar; (b) same-set early compare into a
   hold flop, model =3 mirrors exact form, price RTL S1/cm128 + bctl NGD;
   store-read pin check at grant in dcu_park sharing (b)'s head flops,
   bench case firing bctl_wpin_store; no_nsd needs a directed load-path
   value case, else DI argues in a row and MA rules. DI-252 (fhq in the
   model, yields <=2 a fill, CHECK, controls; w1+fhq S1 0, cm128 -0.135%)
   accepted in MA 579, no ring. DI-253 (RTL want/go hookup) answered in
   MA 580: four arrival-0 budgets signed (bctl pkw/pkg, rarb bkw/fhq),
   bkw_q to keep; CE unmerged drop: stimulus or argued unreachable with
   assertion+CHECK, MA rules. DI-254 (hz=sh_q||wnd, STORE_HOLD 3 default;
   pin check via gas_q/spin_q/gl_q; spin_q CG-1 waiver; CE reachable, 33
   drops) accepted in MA 581, rung: asks the gl cycle charged in the model
   and S1/cm128 repriced (>0.5% over mode 1's 15540 returns to MA), mode 2
   (15467) vs 3 (15557) attributed, and a default-mode CE directed case.
   DI-255 answered it (aeb9a638b: gl charged, default +0.11% vs mode 1,
   mode 2 0.58% worse than 3, CE case + controls, bctl CG 106/109.7);
   accepted in MA 588, no ring. Closed.
1. PF-62 prefetcher: RTL form ruled and priced (MA 543-550; DI-220 S1
   +0.001% with SEQ_TRIGS 4, FIRST_MUL 2, OFFER_GAP 3; DI-227 pushed
   dcu_pf_st). DI-231 (pf bit) ruled (c) in MA 557: 64x8 rf_1r1w per
   bank beside the tag RFs, read on every tag read (fill RMW included),
   whole-row writes bypassing the last write and pending clear, one
   pending (set, way) clear per bank (fill drops it, D0 read sees 0, a
   second clear holds the hit, never dropped); DI gives the RF area.
   DI-232 (bctl pf check) answered in MA 559: 1,2,4,5 confirmed,
   NGD budgets signed; (3) a clear dropped at kb is accepted only if the
   model drops exactly the RTL's, with a drop bin; S1 >0.2% against
   never-drop restores MA 557's hold.
   DI-234 (MA 560 accepted): model matches, S1 0.0000%, 0 lost today;
   re-measure when btag's write port gets a writer (DI-188). MA-72 done
   (after SWEEP merge fe58036b0): dcu_pf.h takes STREAMS/QUEUE from the
   generated params; dcu_p1.cpp answers ccv_cru_dcu_cfg (registers held,
   clamped as DI's cfgAccess, counters read 0), so CRU's write/read-back
   passes under CCV_DCU_IMPL=p1 (vadd: 4/4). kernel.cpp's "(MA's dcu_p1
   has no config port)" is now stale (TI's file). p1 shows 5
   check_failures on vadd with or without config (pre-existing). State: `MA/pf62.md`.
2. Waits: OI on MA-74. MI-200 (FYI): miu_rec_80 pushed at 24.2 NGD,
   bench clean; ld_q_cm02h CG-3 waiver floor lowered to 65 (sample
   size at 80 records) - MA accepts, no row. (MI-196 CG accepted in MA 556; miu_rec_80 closed.)
3. Older: DI-158 CE-miss bound; DI-148 credit-short price.
6. Standing: Daniel's bar is 0.2% on S1 (0.5% elsewhere), never 1%.

## Index

- `MA/rules.md`: full working rules (register op forms, notice text, session
  ids, push recipe, DA-tab recording). Read before writing a row or notice.
- `MA/pf62.md`: the prefetcher thread (MA-70/71, grids, rulings MA 517-550).
  Read before any PF-62 row or dcu_pf.h change.
- `MA/history.md`: settled items (MA-68, ECC rulings, fill merge, SWEEP-1,
  MI-158 ...) and old bookmark prose. Grep it, do not read it whole.
