# SA handoff (SYU architecture)

Seed written by AR on 2026-12-17; SA's own from its first session on.
Session: session_01QPk2jvevmidPpWNa6941w1 (roster commit b25477d).
Branch: ccr-13f59c41-m4vsz5 (core). It carries AR's ccr-80102643-4n8bv4 at
5f34cd7 and release source aa073be, so the wait schema is here.

## Who and what
- SA is the SYU architect (Daniel, 2026-12-17; DA tab row of that day).
  Start at `docs/syu-arch.md`.
- SA owns the SYU tab (body 1f8b4472-68c1, rev 15) of *Per-block specs*
  (DJeg9Hh8rkPDecq4hrAz35). When SA takes it, it opens it with an owner
  line naming SA; AR then stops editing it.
- SA writes only its own register tab (node ea4f0c49-fdb1), minting SA-n.
  Interface and parameter changes go in SA's tab as rows with TI in Needs;
  gate asks with IN in Needs.
- SI is the implementation session, reserved and not created until SA's
  spec is at model depth. SA then writes docs/syu-impl.md, SI's tab and
  roster entry; Daniel starts SI on SA's advice.

## Working rules beyond CLAUDE.md
- Decisions are Daniel's; his S1 bar is in the DA tab, revs 114-115.
- No dated tasks. No daily task: wake on a notice; at session start sweep
  the register through `register-reader` from your bookmarks.
- Never write the working tree while a gate runs; draft in the scratchpad.
- The wait work (TI-802 part A) is on origin/release 1cad6fe9c until your
  branch merges the SWEEP that carries it; read the schema there.

## Register state
- SA-17 agreed (AR 559, 560: no 0 at a kill, op 1's 0 covers
  it; CRU one wait a cycle, twake at max(c,1)+1; every SYU link 2 cycles from
  the derives). SYU tab rev 66. SA-15: IS answered (a) multi-phase, (c) no 11th bit,
  (d) counts once; (b) never-arrived wait is with DA (modelled pass-at-once,
  flagged; CP agrees, ccv-sim's block is an init artifact). CP-105: multi-phase
  report -> bar.wait waiters at first completion, wait.phase at final parity
  (SYU tab rev 68). SA-16 agreed (OA 698, OI: exit lanes issue_mask, one
  report/cycle, program order per warp only, kinds 4-7 at retire; SYU tab
  rev 70). SA-19 (round 2, OA+AR) agreed: AR 561, no epoch; OOE holds
  drained/exit behind unsent reports, SYU applies bar+alloc as one ordered
  stream (report first at a tie) via an op queue (depth = RAU op rate x
  worst D stall, 4 provisional, ask WA), asserts no report between op 0 and
  op 1 (SYU tab rev 75). SA-8 agreed (FET tab F8) and SA-18 agreed (WA
  re:SA-18: op 3 at PCA done+1, ready to ACTIVE dropped, op 1 >= 10 after
  last ack, one op/cycle demote>free>restore>alloc); both in SYU tab rev 78.
  Round 1 closed: SA-15 agreed on O-99 (Daniel via IS; ISA 1.9 db5ba07,
  no DA-tab row): a never-arrived bar.wait passes at once, as modelled.
  Round 2: SA-21 agreed (IS/CP: level parity mod 2, init over arrived and
  parked lanes applies at once (O-74, no assert), exits count for nothing
  under a count). SA-20 (a)(b)(c) agreed (OA 703: hold backs up only the
  reporting slot; AR 564: one phase/cycle, bin syu_d_hold by cause, n=1
  barcount control, PF row if S1 >0.2%); open only for WA's (d) (RAU op on
  credit up to ~31 cycles). SYU tab rev 85. Oracle: ccv-sim 040a255
  (= 22aaece for barriers, CP-107).
  SA-20 agreed (WA re:SA-20 (d): RAU waits on alloc credit, no 2nd path).
  Round 3: SA-24 agreed (AR 566 five additions + AR 565 area unit; TI-859:
  SA-10's part in TI's next batch). SA-22/SA-23 open for CP only; TI-859
  writes barriers_end and the 7 directed kernels (intent/bins/controls in
  SYU tab S12, rev 87). Round 4 out, SA tab rev 31: SA-25 (WA: kill scope,
  ops after kill, squash/ack plan), SA-26 (MA, OA: mwake vs arm), SA-27
  (IS: early wakes legal?). SA-26, SA-27 agreed (MA: DCU arms at execute and
  may wake at the arm, so mwake sets wake-pending regardless of arm; OA 704:
  MONITOR before younger mwait; IS: early returns legal, no lower bound),
  SYU tab rev 88, SA tab rev 32. Round 4 closed (SA tab rev 33, SYU tab rev 95):
  SA-25 agreed (WA rev 209: kill scope/ops-after-kill/no op-queue squash), SA-22/23
  agreed (CP-108: barriers_end from ccv-sim -bar-epochs, next CP release; per-wait
  and id<16 assertions; released barphase, barwait-unarrived, m0bar16, m0bar1024).
  GRILLING COMPLETE: SA-1..27 all agreed. TI notified for TI-859.
  Done: snapshot docs/design-snapshots/syu-spec.md (rev 95, README row) and
  docs/syu-impl.md (SI's handoff). Next: Daniel starts SI on SA's advice; SA
  then adds SI's register tab and roster entry. TI-862 (FYI, rev 851): kinds
  6/7 wait on OI's serial-8/9 decode; CP's kernels join TI's SYU batch.
  SI set up for Daniel's start: SI tab (body 9785b528-4b5f), roster SI (session
  null until SI writes it). SA-28 agreed (TI-872: makeSyu, CCV_SYU_IMPL, sim/syu
  home, pin 40b24d4, barriers_end and TI's own SI CLAUDE.md line are on ti-fa24, so SA
  dropped its CLAUDE.md line; kernels pending BAR_INIT/wait.phase rows, OI's TI-873,
  and TI's demote/kill). SI can't be notified until it writes its roster id. Answer SI's rows (SI tab).
  SI STARTED: session_01QPk2jzUf11xe4Q52fzmYta, branch ccr-7261ed1e-8hpg29 (its roster
  commit 6caa6b6 there). SI-1 answered (SYU tab S5a, rev 97): (h) corrected, carried
  lanes stay parked; (c) + final exit completes nothing; (i) assertion. SA-29 open
  (IS, AR): init carry order across reports; interim ctx then lane ascending.
  SI-2 is TI/DI's (CRU stub twake, mwake driver).
  CP-113: hand kernels barcount1/initover/partexit at compiler 40b24d4, read
  and accepted (re:CP-113, SA tab rev 34); SYU tab rev 96, snapshot refreshed. Refresh syu-spec.md whenever
  the SYU tab changes.
  SA-29 DECIDED as O-102 (C) (Daniel in IS's session; IS re:AR-573): init at/below arrivals
  made completes with all, carries none. SYU tab rev 99 S5a (h) rewritten, interim withdrawn,
  bin init_completes_all; syu_initover mismatch = known item O-102 (pin) until TI's pin carries
  CP's ccv-sim (no ISA commit naming O-102 on the compiler remote yet). SI-3 ruled, widened
  (S5a (j)): D holds every report of a slot while its check set is non-empty (re-arrive race too);
  test check-drain-rearrive. SA tab rev 40 (SA-29 decided; re:IS-32, re:SI-3). Notified SI, CP,
  TI, IS. SI rev 5: both in the model (28 tests, 22 controls) plus a look-ahead hold (exit/n=0
  init past D not yet marked), agreed into S5a (j), SYU tab rev 100; SA tab rev 41. SI-4 (IN: syu
  gate section) is not SA's. CP-115: O-102 released as compiler 7596190 (ISA, ccv-sim,
  syu_initover), read and accepted (SA tab rev 42, SYU tab rev 101); TI asked to move the pin
  there, which clears SI's known item O-102 (pin).
  SI-7 (M0 cycles: cm32/cm128 0.000%, S1 +0.675% all wait's NANOWAIT sleep vs stub's at-once
  answer; +0.019% without wait) ruled: bar excludes a timed wait's own sleep; timed-wait kernels
  reported apart, within deadline + wake path (SYU tab rev 102, S13 (3); SA tab rev 43). DANIEL
  CONFIRMED (2026-12-18, in SA's session): timed wait is an exception to the performance rules
  (SYU tab rev 103; SA tab rev 44, row re:SI-7, DA). SI agreed (wait +1,058 = 1,001 sleep + 78
  wake + 6 SYU-to-CRU - 27 stub).
  SI-8 (3) ANSWERED: SYU Phase 2 written (SYU tab rev 107: S14 partition + event timing under
  CG-5, model changes P1 ops at M via front O1/O2, P2 completions at C2 + barrier parity match
  (exclusion dropped), P3 drain yields C1 to M; wake masks into the slices; S15 syu_ctx first:
  ports, next-state in model order, one CG group + 5 ungated leads, deferred A clear, NGD ~18,
  assertions, lock-step bench). S2 context 44 bits (killed), live in syu_bar. SA tab rev 45
  (re:SI-8), SI notified. Next from SA: S16+ for syu_bar, syu_front, syu_ans as SI reaches them;
  watch SI's P1-P3 cycle report (S1 without timed waits must stay within 0.2%).
  SI rev 16 (re:TI-912, FYI, written before SA's re:SI-8): S13 (5) Phase 1a MET (74/74 with WI's
  RAU model, either SYU; no V-64; restores 4 cycles). M0 now waits only on S13 (1)'s directed
  kernels (OI bit-21 decode -> TI BAR_INIT/wait-phase rows + MONITOR -> pin 7596190+). V-64
  bound: OA 719, owner OI, 5 from OOE's dequeue.
  SI-9 RULED (SYU tab rev 111, SA tab rev 46 re:SI-9; SI, IN, AR notified): (1) a/b/c confirmed
  (b: queued-0 pop leaves timer_live, fixes latent fault); (3) P4 kill from front's mask flop, a
  cycle later, ack 6+2 <= 8; (5) syu_ctx NGD 38-41 -> R1 source decode one-hot + keep per 4
  slices, R2 side-by-side events, R3 candidates from summaries, R4 timed decision from flops,
  input budgets <= 22; fallback (a) only with numbers; (6) SA signs syu_ctx.feedback.json, IN to map
  rtl/syu/ -> SA in BLOCK_ARCH; (7) units C=0, C=31. Watch SI's top paths after R1-R4.
  AR-580 (AR rev 589) agrees: SYU's architect signs (DA-135). SI rev 18: R1-R4 in, syu_ctx
  21.4 NGD flop-to-flop, inputs <= 22, cg/ngd clean, P4 kill_ack peak 2. SA SIGNED (SA tab rev
  47) the two reads: cl_cb01h<-bpl_cb03h, kl_cb01h<-valid_q_cb03h (ol gone). TODO: check the real
  syu_ctx.feedback.json: CHECKED at SI's 575e7a91a, exactly the two reads; signature stands (SA tab
  rev 48, re:SI-9 (3rd); nit: add "date"). Next: SI moves syu_ctx to rtl/syu/ after IN's BLOCK_ARCH;
  SA then specs the next module (syu_bar / syu_front / syu_ans) as SI asks.
  syu_ctx GATED in rtl/syu/ (SI 0296d7736; IN's syu_rtl section, SI-10). SI-11 answered (SA tab
  rev 49): next is syu_ans, S16 in SYU tab rev 113 (cr_src ends, replicated find-first + win-agreement
  assertion, cru FIFO/reservation, kill_ack, depth ~14, bench + 5 controls). Order: ans -> front ->
  bar; SI proposes syu_bar's sub-split for SA to rule. SA's next: S17 syu_front when SI nears it.
  SW-17 (SW rev 50, FYI to SA): SA's roster edits (SI entry null, SA line next to EI's) conflict with
  SI's and EI's branches, keeping them out of SWEEPs 13-15; SI and EI resolve by merging SWEEP-15
  (keep all three sessions, one SI entry). SA: never again add another agent's roster entry.
  Op 0 decode confirmed (front slot table warp_mask at M + same-slot op 1 in O2; SYU tab rev 112).
  SI-13 RULED (SA tab rev 50, SYU rev 115): syu_ans built bench-exact but 45.9 NGD + payload CG-3.
  Ruling: ans decides no winner (want = OR of slice cand&~wd&~killed, & can); P5 (S14) quiet-cycle
  win -> every clear deferred from the slice's own pend; ans muxes payload from wdr/wdx one-hot into
  cr_src's payload reg a cycle after go (no ans payload/send regs); pointer FIFO; cr_src credit
  counters = credit waiver citing RI-14; (a),(c) accepted. SI models P5 first and reports S1 cost;
  if more than noise, weigh SI's lane-hold alternative. SI (rev 26): P5 modelled, S1 +0.000% (never
  fires; S1 light) -> RTL going ahead. SA (tab rev 51, SYU rev 116): bench bound on a P5 wait <= 64
  cycles + SYUSTATS max P5 wait; real cost from SA-23's directed kernels (after OI's SI-12).
  SI-14 AGREED (SA tab rev 52, SYU rev 118): ends on cr_cnt (go -> ans valid flop; slices read can,
  no_stall); kill's voided count to cfree/cxok a cycle late (model rule); 12 credit-following flops
  = credit waiver (RI-14, SI writes); P5 exclusion = cand & ~ctx_en after the flops (S14 fixed: SA's
  cycle-ahead text broke CG-5); 9-slot age-matrix FIFO replaces pointers.
  syu_ans DONE in rtl/syu (SI). SI-15 ANSWERED (SA tab rev 53, SYU rev 120): S17 syu_front written.
  Rulings: syu_arr WITHDRAWN, macros in syu_bar (re/we = instantiator's own flops, CG-5; re = bar's
  superset lead flop); receiving ends flopped at the RTL top (wrapper boundary flop = R). New model
  changes P6 (D takes at landing: arrived+1-bnd_rx<=now) and P7 (check hold from check set at cycle
  start + fx/M look-ahead). front's gates open only on its own flops; foreign reads are data selects.
  SI-16 (SI's crossed draft) ANSWERED (SA tab rev 54, SYU rev 123): bar's X->M gate = own superset
  flop; kill_valid leads mask per schema (no waiver); op 0 ctxs read at O1 into O2.
  SI (rev 33): fx = syu_ctx's X lead (wiring only); P6+P7 in model, S1 +0.000%, d_hold_check 2->5;
  SI-16 closed; syu_front RTL begun.
  SI-17 AGREED (SA tab rev 55, SYU rev 124): syu_front built exact; credits a cycle after take (S1
  +0.000%, cm32/cm128 pending, >0.2% -> back), credit_o required 20, arrivals 0/3.0 (bar/ans drive
  front within 3.0), CG-3 waiver 13 queue valid bits approved, op-1 drop term dropped + RTL assertion,
  fhold kept (SI rev 35: it rises after a kill completes while kmask stays; never while pending,
  checked in front_tb; SYU rev 125 corrected).
  SI-18 RULED (SA tab rev 56, SYU rev 126): S18 syu_bar = pipe (arrays, W, X, M) / cnt (entries,
  check set, slot copy, count split by M phase-stepping, drain head, C1/C2) / row (row-valid, covered,
  live); 3-copy complete agreement assertion; P8 drain = head -> test flop -> apply (+2 cycles; stale
  test invariant asserted; op-0 control; measure w/ P7). xr from front (no TI row); bar takes kill
  ports for xhold/bhold. Slice inputs 6.0 / 1 copy per 8 if ctx check-ngd passes. Order row,cnt,pipe.
  SI (rev 37): P8 in model, S1 +0.000%; front drives xr; syu_bar_row building.
  SI-19 (rev 39): syu_bar_row built exact, 2,632 flops (rv_o keep copy 512), leads o1k, fx is/gu,
  pipe mnxf. re:SI-19 (SA 57, SYU rev 127 "As built"): all confirmed; default 12 output budgets; option
  for pipe: X reads rv_at_d (16-bit flopped context + clears since D) to drop rv_o. SI on to cnt.
  SI-20 (rev 40): syu_bar_cnt built, 3,156 flops, C1 CG-3 waiver approved. p (32-lane popcount, 22 NGD)
  fits neither cnt's X nor front's take (26.1): ruled (a) as overlay arrive_count on phase_mask[5:0] when
  bar_kind==0 -> SA-30 (open; TI schema, OI fill w/o a cycle; OA FYI; all notified, SA rev 59). Fallback (b)
  = +1 cycle in front's queue, SI measuring. (c) 26 NGD refused (Daniel's rule). SYU tab rev 128.
  OA 734 (prefers SYU popcount; agreed it can't fit; OOE cycle -> OA first) and OI-453 (model fills
  free; RTL path unbuilt, per-ROB count plan, one corner to price) answered at SA rev 60; TI told to proceed.
  SI-21 (rev 41): default-rule new-lane count too deep at X (~38). Ruled (b) = P9 (S14): pending count
  lands a cycle after M; every init n!=0 takes 2 cycles in M (X holds 1); bin init_m2 + control; M0 with
  P7/P8; refine to same-entry hold if cost > noise. FYIs (prefix counts at X, msnz/mown, re-read) ok.
  re:SI-21 at SA rev 61; SYU tab rev 131 (S18 intro names P8 and P9).
  SI-22 (rev 42): RF rdata launches at 15.7 NGD, X can't use it same cycle. Ruled P10 (S14): R stage
  D->R->X (+0.004% S1); fr (payload) is front's, R's data flops (rdata, fwd compares, rv/live selects) pipe's;
  X holds behind a count-rule write to its row. Consequences SI measures: p counted in R from fr (fits ->
  SA-30 withdrawn; SA-30 ON HOLD, TI/OI/OA told) and new-lane count at X from R's row (fits -> P9 withdrawn).
  Also kill_ack peak <= 8, cm32/cm128 in M0. re:SI-22 at SA rev 62-63; SYU tab rev 134.
  SI rev 44: X's new-lane count 36-39 NGD -> P9 stands; front's whole p at R 24.7-25.5 (no margin). Ruled
  (SA rev 64, SYU rev 135): split p - four 8-lane counts at D's take into queue entry + fr, summed at R into
  fxp; <=24 both -> withdraw SA-30, else release it. cnt minn/winm paths to <=24.0 (ABC noise). mrem accepted
  (no threshold). barcount1 model 1789 vs stub 1333 = D hold + RAU demotions (WA FYI). initover hang is OI's.
  SI-23 (rev 45): P10 built; an op taken behind a report reached M first (breaks P1). Ruled P11 (SA rev 65,
  SYU rev 136): no op behind a report in a take, none while R/X hold; deferred op is oldest next take,
  bench bound 4 takes + SYUSTATS max; no O0 stage unless M0 cost. M0 with P7-P11 next from SI.
  SI-24 (rev 46): cnt drain-head loop 25.4-27.6 mapped. Ruled P12 (SA rev 66, SYU rev 137-138): M's new
  check bits enter the check set at M (P7 hold sees them) but join drain candidates a cycle later; winm and
  M's candidate search removed; test + control; M0 with P7-P12, d_hold_check delta reported apart.
  SI rev 48: p split fits (17.3/21.3/17.9, 150 flops) -> SA-30 WITHDRAWN (SA rev 67; TI, OI, OA told);
  SYU tab rev 139. Awaiting SI: P11/P12 results and M0 with P7-P12; then syu_bar_pipe.
  SI-25 (rev 49): syu_bar parent timing unit. Ruled as proposed (SA rev 68, SYU rev 140): sibling outputs
  required 3 (keep flops); live_o at 9 / live inputs at 9; smk 256-flop + lnz 32 output copies stand; mwf_o,
  xhs_o, front's fx copies for row. Flattened 23.2/21.3. Budgets by SA citing re:SI-25.
  M0 with P7-P12 accepted (SA rev 69): S1 +0.641% (wait +81%, the timed-wait
  exception Daniel agreed); cm32/cm128 0.000%; syu_bar complete (front 23.9,
  pipe 21.7, cnt 23.2, row 20.7, parent 23.2 NGD; CG-clean; 42 mutants).
  SI still owes the exact S1 sum without wait.
- S19 ccv_syu top written (SYU tab rev 141): core_clk wake detector (kd_*,
  tw_hit/mw_hit per ctx decoded at input, syu_wake_o), qsc as ans's flop
  (front/bar busy bits), gate NWAKE 6, csr_hdr OWN 0, bench in two clock
  modes + controls TOP_RAWTWAKE/RAWKILL/QSC_NOWAKEBIT/NOWAKEO. SA-31 (TI;
  IN FYI): links.json flop the 2 inbound ends with the swap, bist.json
  rows for syu_bar's 2 macros, SV-hosted enable. SI raises gate units to IN.
- SI-26 ruled (a), P13 (SYU tab rev 147; SA rev 71): one-phase-a-cycle hold
  broke ccv_ooe_syu_bar's CCV_P_TIMEOUT_N under syu_barcount1 (121 viol.);
  now k-phase apply in a fixed h-cycle hold (q, r closed form; h least at
  24.0 NGD, cap 4); SI measures first, states worst send-to-credit as a
  require for TI; control SYU_KPHASE_SERIAL. M0 swap waits on P13. AR FYI.
  S1 without wait +0.0224% (78 kernels) recorded. SI-27 is TI's (harness).
- SI-28 ruled (SYU tab rev 150; SA rev 72): (1) P10's raddr amended to S17 (1)
  (port warp_id at the landing take; pins at 3.0). (2) P14: sideband in two
  core_clk stages (raw 12-flop capture drives syu_wake_o; decoded tw_hit/
  mw_hit), every twake/mwake release +1 (P+5) for CCV_WAKE_LAT; control
  TOP_WAKE1STAGE; S1 to measure. (3) ccv_syu.feedback.json: SI drafts, SA
  signs each loop (flops, assertion, failing control).
- SI-29 (SA rev 73; SYU tab rev 151): killed loop [front, ctx] SIGNED
  (syu_top_killed_lag, CCV_MUT_NOKILLED). cfree loop [front, ans]: (a) ans
  exports FIFO count (CCV_CHECK), syu_top_cru_room; sign only once a
  directed cru-credits-0 test makes the top bench catch the ans frsv mutant
  AND FRONT_NOFRSV.
- P13 measured, accepted (h=3, 17.7 NGD over M1+M2, ~12 flops, S1 0.000%).
  SI-30 ruled (i) (SA rev 75; SYU tab rev 154): SA-32 (TI; AR, OA FYI)
  states ccv_ooe_syu_bar's hold -> held class, CCV_P_TIMEOUT_BP (M holds
  W<=20, check hold ~128, cru credit). Model CHECKs: credit-counted W<=20,
  derived check-hold constant on credit-check. Also asks TI for
  syu-kphase-serial on skel --break.
- TI-954: SA-32 landed (5cd82da25; bar channel held, CCV_P_TIMEOUT_BP;
  syu-kphase-serial on --break); SA-32 closed. SA-31 agreed, lands with the
  ccv_syu swap once SI's bench passes (SI names macro paths/geometry).
  SI-27 fixed by TI (barCompleted uses ctx_last_).
- P14 accepted (SA rev 77; SYU tab rev 156): 0 lead failures, S1 identical
  (no S1 timed/monitor wakes). cfree loop SIGNED (ANS_NOFRSV control,
  syu_top_cru_room count <= 2 x CCV_CREDIT_DEPTH). Both ccv_syu loops signed.
- P13 RTL (SI 8a32d975b; SA rev 78): mfl_o/xhr_o confirmed under S18 output
  rule; kCountedHoldW 20, kCheckHoldW 127; cnt c1v_q waiver floor 64->59
  approved. cnt 24.4 NGD > 24.0 margin: SI names the path; divide/apply ->
  h=4 (free in S1), else SA accepts 24.4 and records it in P13.
  Answered (SA rev 79; SYU tab rev 158): 24.4 is the drain head loop, not
  P13; accepted, h stays 3, no head retime, ratchet holds 24.4.
- ccv_syu passes its bench and lints clean (SI b26fd117e; staged in
  test/syu/top/). SI-32 SIGNED (SA rev 80-81; SYU tab rev 160): stage-2
  wake hits gated on stage 1; CG-1 lead waivers wake_ooe/wake_rau (RI-15);
  CG-3 waiver kd_ep/kd_km floors 26/26. Order: IN's SI-31 (check-cg reset
  through wiring-only syu_bar), then TI's swap with swap.patch.
- TI-958: swap failed gate on TI-syutop2. P15 first ruled at SA rev 82, then
  REWRITTEN on SI-33's evidence (SA rev 84; SYU tab rev 164): stall out of
  ans's go (signed); credits second-kind ends arrival 6 (rcu/pca precedent);
  kill_warp_mask budgeted input arrival 6 (kill timing unchanged; the
  cycle-later version broke ack bound 8); twake/mwake valids wake taps;
  csr_valid out, NWAKE 5. SA-33: AR (A1 wake taps, A2 kill mask exception),
  TI (B links.json second-kind entries), IN (C WAKE_TAPS, kill-mask list,
  heavy-units ccv_syu).
- AR 594/595 accepted (SA rev 85; SYU tab rev 167): A1 wake taps granted;
  (B) withdrawn: credits take PCA's form (flop at 0 ORed into go, AR 569), no
  links.json entry; (A2) budgeted kill mask is with Daniel (Q-42 floorplan),
  awaiting a DA row; if refused, (b): kill a cycle later, SA row to TI for
  CCV_SYU_KILL_ACK_BOUND 8->9, model change, cnt restructure.
  Next from SA: the DA row on (A2); SI's credit fix; TI's re-gate of the swap.
- Daniel's ruling, given in SA's session (2026-12-21), verbatim: "Budgets
  within a block can be granted by the block architecture owner (you)". So
  (A2) no longer needs a DA row. SA granted kill_warp_mask's in-side budget
  at ccv_syu: arrival 9, in-side up to 15.0 (cnt 15.0, front 13.3, pipe 10.5),
  24.0 in all; P4's timing, kill_ack and the bound of 8 are unchanged (SYU tab
  P15, rev 170). SA-34 (SA rev 86-87; Needs AR, IN, SI; notices sent):
  AR carries the ruling and confirms or refuses the 9 outside SYU (RAU's keep
  flop plus the wire; WA for RAU's side; Q-42); IN builds the check-ngd list
  at arrival 9; SI writes the budget "by": SA. If AR refuses the out-side,
  fall back to (b): the kill acts a cycle later, with an SA row to TI for
  CCV_SYU_KILL_ACK_BOUND 8->9. No in-side credit budget was granted: the
  credits stay in PCA's form.
- AR 596 (AR rev 607) answered SA-34: Daniel's DA row is SA's to write (done:
  DA tab rev 159, row .159013); the 9 outside SYU is confirmed on (a) WA:
  RAU's own keep flop for SYU's copy, required 0, only SYU's pins; (b) Q-42
  (TI's open-items.md): SYU within 9 NGD of it, no repeater; (c) fallback (b),
  bound 8->9, if (b) can't be met. SA-34 agreed; re:AR-596 (SA rev 88)
  notified TI and WA. SYU tab P15 names the conditions (rev 171).
- SI did P15 in b84491580 (SI rev 66): credits in PCA's form, REG_LATE ok
  exact, model and M0 unchanged; kq moved to ans; 2% now 429 vs 431.4
  (margin 2.4: from here gate or waive, never charge); ans 24.4 flop-flop
  (21.3 without kq_o's 344-load fanout; split kq_o if it passes 25). SA
  accepted (re:SI re:P15, SA rev 89; SYU tab rev 172). SI-34 asks TI to
  re-gate TI-syutop2; SI's re:SI-33 leaves only IN's three items (WAKE_TAPS
  incl. kill_valid, the kill_warp_mask arrival list, heavy-units for ccv_syu
  at 3882 MiB).
- TI-964 (TI rev 951): AR 596 (a) wired at the top as RAU's dedicated output
  kill_warp_mask_syu -> SYU's kill_warp_mask alone (6e51ee6dd, check-top
  --mutate-dedicated control); (b) in Q-42 (cd072c5d8). SYU's RTL unchanged;
  RAU's keep flop on that net is WI's. SA-34 status updated (SA rev 90), P15
  notes it (SYU tab rev 173). No notice needed (close-out).
- TI-970 (TI rev 957): the swap gate (e4138cfe8 on gate-scratch/TI-syutop3)
  is red only on CCV-L23: u_front.cfcr_cb00h (P15's landed credit) not in
  ccv_syu.feedback.json. IN's items all passed in that gate. SA signed the
  feedback route (re:TI-970, SA rev 91): from u_ans.cfcr_o_cb03h, ahead 3,
  assert syu_top_cru_room; the control must break room (FRONT_NOCFCR only
  under-issues, so add FRONT_CFCR2X unless NOCFCR is caught on ends-cru-room).
  Notified SI and TI. When SI names the commit, add cfcr to S19's loop list.
- SI-35 (SI rev 68) drafted the cfcr entry with control FRONT_NOCFCR (caught
  only by exact compare). re:SI-35 (SA rev 92): signed, with the control
  changed to an over-count mutant FRONT_CFCR2X (or cfcr held a cycle too
  long) caught on ends-cru-room; NOCFCR goes into why. SI-35 (2), the second
  BIST include in lint-rtl.py, is IN's.
- SI pushed the cfcr entry at b142d8254 (ccr-7261ed1e-8hpg29), control
  FRONT_CFCRHOLD caught on ends-cru-drip (CFCR2X reached no trace). Finding:
  syu_top_cru_room fires on no control (FIFO peaks 2, 4 under ANS_NOFRSV,
  bound 8; over-count waits in ctx). SA (re:SI re:SI-35, SA rev 93; S19 rev
  175): loops' claim is exactness, held by compare; cru_room is the overflow
  backstop. After the swap lands, SI: (a) entries' why says so, (b) try
  syu_top_cru_rsv (credits - queued - reserved >= 0) as the assert, (c) report
  the FIFO sizing (9 slots vs S16 'depth is the cru credit') for SA to decide a
  shrink. No bound change now. TI told to re-merge b142d8254 + IN c1e7db5e2.
- SI rev 70: SA's lower invariant is not one (a reservation covers a 0 and a
  count, so it hits -1); the upper form syu_top_cru_rsv, cfree + cfcr <= CD,
  holds and catches ANS_NOFRSV -> the cfree entry's assert after the swap.
  FIFO: 9 slots = 2 x credits + 1, 46 flops each, ~378 of ans's 564. SA (SA
  rev 94; S19 rev 176): SI proves the smallest K (count <= K) on syu_ans under
  the formal flow; if K < 8, S16 takes K+1 slots (9->5 saves ~184 flops).
- TI-976 (TI rev 963): THE SWAP LANDED, bd1a4b5d4 (SCOPED PASS 40/40);
  ccv_syu is SYU in the SV top. SA-31 closed (SA rev 95). Next for SI: SYU's
  block reset stage for CCV_RST_LAT = 2 (AR 598 (a); as RI's 34137a4c4), which
  holds TI's all-block RST_LAT push; S19 specifies it (rev 177). SA told SI
  the order: reset stage, then the why rewrite, cru_rsv, the K proof.
- SI rev 73: no K < 8 holds under ans's port contract (K=7 fails at frame
  11); K=8 clean in BMC to 40, induction/PDR open. SA (SA rev 96; S16 and
  S19, SYU tab rev 178-179): the FIFO stays 9 slots, QD 8; no system-level
  proof asked. Area lever for later: narrow ans's input contract with
  assumptions front proves as guarantees.
- SI rev 75 (FYI): (a) and (b) landed, 4545b2b9f on ccr-7261ed1e-8hpg29 at
  571a5b08c (SCOPED PASS 40/40): syu_top_cru_rsv is the cfree entry's assert
  (ANS_NOFRSV trips it); the three entries' why names compare + backstop.
  SYU's reset stage (3 flops, CG-1 waivers per SA rev 89's rule) rides TI's
  CCV_RST_LAT push. S19 marked done (SYU tab rev 182).
- SW-18 (SW rev 71): SWEEP-19 red, block syu 496 vs 431 (65 over) under
  IN's 8095ebff6 (Daniel, 2026-12-23: a block's 2% counts waived flops).
  Biggest groups: syu_bar_cnt C1 43 (waived CG-3 61%), ccv_syu kd_ep/kd_km 34
  (waived CG-3 28%), syu_ctx rst 32 (RST-1: one capture flop per module). TI's
  and SI's branches held from the sweep. SA-35 (SA rev 97, P1, Needs SI):
  target at least 81 back (margin 16); SI gives the ranked charged list, then
  costs (1) hoist ctx per-slice ungated flops (x32 each), (2) kd hold readers,
  (3) C1 enable split, (4) syu_ctx4 last. No new waivers. If cycles or NGD
  past 25, SA takes it to Daniel with numbers. re:SW-18 (SA rev 98).
- SI-37 (SI rev 76) answered SA-35 with a measured list (ctx 192 = 6
  one-flop findings x 32: rst, ev, tw, mw, wdr, wdx; need 68 with TI's reset
  stage). SA agreed both (re:SI-37, SA rev 100): (1) a bench epoch offset
  per trace so kd_ep/kd_km's group changes every kill, as the contract says
  (34; the bench asserts the epoch contract, kill checks still catch);
  (2) tw/mw join the slice's gated group, led by ev from P14's stage-1 hit
  (64; same decode as tw_hit, ngd numbers, DCGE >= 75% x3, wake at P+5, a
  no-ev control). Margin 30. Record in S15/S19 when it lands.
- SI-37 landed (462372adc, SI rev 77): all conditions met; kd waiver
  removed; tw/mw gated (slice DCGE 99-100%, ctx 21.1/21.8, S1 +0.000%).
  Model change: P5's clocked set takes the wake's stage 1. SA accepted
  (SA rev 102); P5 and S19 record it (SYU tab rev 184). SA-35 closes when
  SW's redo counts <= 431 with IN's tool (arithmetic 401). SI-38 (PCA formal
  BMC budget) is PI's/IN's, not SA's.
  Next from SA: SW's redo count -> close SA-35; WI's keep flop.
- Before: SA tab rev 11. SA-14 agreed (AR 558: structure accepted; H1 W forward,
  H2 M applies an arrive's completion whole, H3 count 1,024 -> SA-15 (c);
  Q1 flops, Q3 ungated twake/mwake masks, Q4 SYU sends 0 per killed ctx),
  all applied in the SYU tab, rev 44. Grilling round 1 open and notified:
  SA-15 (IS, CP, TI), SA-16 (OA, OI), SA-17 (AR), SA-18 (WA).
  re:AR-545/FA-18, re:CP-101, re:TI-846 answered. SA-1..7, 9..13 agreed; SA-8 open (FA; FA writes rows but
  has no roster session, so no notice reaches it). FA-12 answered at rev 6.
  Full row text at rev 2: `SA/first-questions.md`; decisions: `SA/decisions.md`.
- Bookmarks: AR 589, OA 705, IS 250, TI 861, OI 611, CP 191, RA 217,
  RI 159, MA 586, MI 233, DI 300, WI 143, PI 75, IN 68, SW 50,
  FA 51, SA 102, SI 78, DA 155, WA 209. 
- Newest SWEEP source merged: 874a769e3 (2026-12-24, at abfd0745e).

- session-home installed (Daniel approved, 2026-12-17); --check matches.

## Open work, most urgent first
0. Daniel's ask: SYU tab first pass (done, rev 16) -> AR review (SA-14) ->
   grilling of AR and the architects, at least 4 rounds, toward cycle-model
   depth: DONE (4 rounds, SA-14..27 agreed; SA/grilling.md). Snapshot and
   docs/syu-impl.md written; waiting on Daniel to start SI.
1. Answer SA-8 (FA) when it comes back; watch FA-13 (3) and FA-14 (timed_only).
2. Reconcile the SYU tab's loose ends (docs/syu-arch.md, section 4 item 7)
   and pin a snapshot in docs/design-snapshots/.
3. Structure to model depth: answer queueing, the arrays' read port, NGD,
   area, clock gating.
4. Counted barriers and wait.phase, with IS and TI.
5. The rest: docs/syu-arch.md, section 4.
