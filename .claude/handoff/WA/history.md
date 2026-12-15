# WA history (tier 3: search only; append, never edit)

## Moved 2026-12-15 from the front page

## State at 2026-11-30
The history is in the register (WA tab, revs 1-34) and the tabs' own text;
this is only what is live.
- Session-home installed. Daily sweep trigger (minute 47,
  `CRON_TZ=America/Los_Angeles 47 2 * * *`) not created: create_trigger
  was refused by the permission check, needs Daniel's approval.
- Rows: WA-1..19 all answered. RAU tab rev 122 and PCA tab rev 79 fold every
  answer (status line, open items, bins and controls, deadlock table, M0
  kernels list with CP-88's tools). WA-19 (drain counts SPM writes) settled
  by MA-58 and AR-478 (SPM answers a write pass only once in its bank, a
  partial-word RMW a cycle later; TI adds the doc and stub change).
- Applied by TI on its branch, not yet on main: WA-17 whole (TI-683:
  ccv_pca_cru_err, ue on pca_rau_mig_done, grid_cause, drain channel with
  CCV_LAT_DRAIN_SLACK 1), WA-18 (1)-(3) (TI-684), the kill-limit derive
  49,248 and CCV_PCA_KILL_ACK_BOUND 72 (TI-686). WA-18 (4)'s stub items go
  with WA-5 (c), TI task 118, after the DA rev 139 gate.
- Still owed to WA: OI's OOE _FIXED terms (OA 587's OOE kill and drain
  bounds); OI's fallback run at 50 and 2,048 (sets demotion_threshold's
  reset); TI's pin bump to 6536de5 (CP-88) and landing of TI-675/679/683/
  684/686; PF-56 (free-slot order); IS-28 agreed 12-01; O-n from IS owed.
- Drafts in the scratchpad, path-checked: rau-impl.md (WI), pca-impl.md
  (PI), this file, exports (RAU rev 122, PCA rev 79, arch rev 20) and
  land.sh. CP-88 waits on rau-impl.md naming the M0 kernels' owners. The WI
  and PI Conventions rows are AR's (reserved); WA adds their tabs and roster
  entries when Daniel starts them (MA's precedent).
- PCA open item 3 (a parked-bit ECC inject, like CCV_DCU_ECC_INJECT): WA
  raises it to TI when PI starts.

- Sweep integrator (DA via TI-714, TI rev 705): from SW's first SWEEP-n notice, WA runs no
  repo sweep. Then: update trigger trig_0148BRWsAU2FSh9ZW2Rfx3Ks's prompt to the register read
  only; after each SWEEP-n, merge the source commit it names (not release) with sweep-merge.sh;
  push as now via gate-push (it refuses a branch lacking one of the last 2 release sources).
  A conflict SW names in a WA branch is WA's to settle. No release for 36 h: only TI may run the
  integrator sweep, never right after a usage-limit outage; WA never sweeps (TI-715). Process: docs/sweep-integrator.md. Until SWEEP-1, as now.


0000. Rulings this period (12-11):
   - WI-65 rau_ctx: option D ruled (WA revs 137-144). Rows write-through, eligibility
     and candidates as flops, kinds read flops + in-flight masks (n = 1 between kinds,
     n = 2 apply->eligibility pre-approved), sends leave from event registers +1 cycle,
     credit counted at the decision. Cross-kind exclusion = one-level static grant:
     G_X = W_X & ~OR(W_Y, Y ranked above X sharing a channel or count); rank K, FN, DT,
     FB, then rau-spec 359/361 orders, FN dir-1 > MG (rev 143). Cap taken only at DT/FB
     and PK restore-allocate; places reserved at demotion (rev 139). contend +4.1% mean
     accepted as D's price (rev 144). kend >= kv + 3 contract in rau_kill (kend_min_gap,
     mutant). Budgets (WA sets while RAU top unmeasured): rau_kill kill outs 3 / rau_ctx
     in 22; adm_wk 3 / 12; ao/sy pay_d 23 iff cr_src in <= 2 (WI to confirm); bu 23.9 asked.
     Fallback order: n = 2, then two-stage decisions, then module split. Status: model
     65ba77da4 (CCV_RAU_GRANT_STATIC), RTL prototype f2f 31.5 at n = 2, 3,829 flops at
     conc0. NEXT: when WI's D RTL bench is at 0 mismatches and check-ngd passes, write
     the RAU tab (timing rule, static grant + rank, send stage, kend gap, budgets, flop
     table itemized, contend price per migration). V-64 is OOE's (TI-769).
   - PI-14 closed (R as order, 2-cycle). PI-13: TI-777 landed CCV_OOE_IDLE_R_K = 4 and
     CCV_PCA_RESTORE_BOUND = 80 (7e7f3da5): TI-703 done.
   - PI-15 closed: pca_rcu_mig@pca COMB landed (TI-781, 0691569a); PCA M0 at COMB accepted.
   - RI-102 (fyi): PCA credit waits add <= 13 cyc to a demotion, 3 to a restore: check
     against the demotion-done bound at the PCA tab fold.
   - TI-776 / RI-104: PCA model default waits on the skeleton Sender honouring COMB.

00. SWEEP-n: merge the source commit SW names (sweep-merge), gate-push,
   gate-wait. SWEEP-1 46c5a7bc1; SWEEP-2 source e3c927a5 merged b72166ed6
   (pushed 95e1e83fd); SWEEP-3 source aee89824 merged ddd269790.
0. 12-02, all folded. TI-712 confirmed (WA rev 85; kill limit 8,250, quiesce 4,121); grid_cause 2 for every mc kill (WA rev 86, TI asked). RAU tab rev 157, PCA tab rev 90 (RA 202 K form; WA rev 87). Sweep 12-02 pushed be9826a4. PI-2, PI-6, PI-7 (3), PI-9, OI-309/310, WI-26..28, RA 196-200,
   AR 492-494 and OA 605-609 answered (WA tab revs 72-83), and PI-11 at rev 84 (read-ahead 2,
   skid 2 confirmed). The dead-warp direction-1 rule is closed in every block. RAU tab rev 149
   (WI round 2, first_ctaid, WI-27/28, TI-700 layers, AR 488/MA-63 provisional restore,
   forced dir-1 at a kill); PCA tab rev 89 (PI-2/6/7/9 fold, SRAM row valid s+3, 7 events,
   formal exits with AR 494, kill ack 28 from kill_valid's landing, PI-11). Logs fold2/*.log.
   Snapshots and impl status lines committed 12-02 and pushed via gate-push (check gate-wait).
   Possibly stale: RA quoted MIU quiesce 24,620; params say 4,113 (MA-59, kill limit 8,234).
   PI's K1 inventory is test/pca/test-plan.md on PI's branch: cite it in the PCA tab once landed.
   PI: session_01QPk2jwn2SMZaq2ZEqkeg8m, PI tab a7a89d54-1290. Bookmarks PI 12, RA 200, AR 494,
   OA 609, OI 511, WI 29. A1 (credit_form pca_rcu_mig@pca COMB) asked of TI.
000. WI round 2 (WI-20..25, plus WI's rev-19 row and TI-700, TI-699) answered 12-01,
   WA tab rev 63-65 (drafts wi-r2/ans-*.md, rows built by wi-r2/mkrows.py). WI, TI, MA rung.
   DONE (RAU tab rev 149; AR 442 (2) and re:AR 487 at PCA rev 81): folded the "WA decides" rulings (lists under "## For WA" in both drafts:
   property 1 and the Place map, T2 list, events set, V1-V4, owed-ready sentence, restore-
   allocate checks direction-1 credits, new bins; provisional restore = MIU ready missing only, per AR 488, WA rev 66; cap: provisional restore only at owed = 0, MA-63 answered WA rev 67; TI-700 settled in layers WA rev 68: MIU ack gap (MA 374) is the contract, RAU drop the defence; MA agreed rev 378, WA rev 69: assert no killed ready after ack, bin ready_after_kill_ack must read 0) into the RAU tab; add AR 442 (2) to the PCA
   tab (rcu_pca_mig credit from a flop at 0 NGD, near the row-path credit line) and then write
   the re:AR 487 row (its text is in mkrows.py, rev number to fix). OA 604 (FYI): OOE slot release after a demotion may lag up to CCV_P_SLOTS-1 cycles (map waits), a kill drops the pending map; check it is inside CCV_OOE_DRAIN_BOUND when OI lands the fixed terms (WA-29). Owed to WA: MA on readies'
   order; TI on the params (find cycle, search length, PCA restore-done bound later).
00. WI round 1 (WI-2..17, ~126 questions) answered 12-01 in WA tab rev 59-62
   (rows re:WI-2..17, re:TI-698 with asks (a)-(f) to TI); WI and TI rung.
   Folded 12-01: RAU tab rev 137 (two agents; logs wi-r1/fold-agent*.log),
   rau-impl.md status names it. TI's asks (a)-(f) wait (Open items 15).
0. WI started 12-01 (session_01QPk2jzTVJ6n7VNnoinY5Md); WA made its register tab
   (tab c74a4a78-5606, body a6f35a42-72ad, order a61) and roster line (5183a325).
   PI: tab made 12-02 (tab 1e314b33-f203, body a7a89d54-1290, order a62), roster line with
   session null (PI fills it at start); PCA tab rev 83 (AR 487 credit rule, WI-24 (2) answer);
   pca-impl.md status names rev 83. When PI's session id is known, check the roster has it.
1. Gate procedure: `CCV_JOBS=2 tools/gate-push.sh`, then tools/gate-wait.sh
   as a background task (exit 3: run it again; exit 4 = killed by a
   restart: rerun with CCV_RESUME=1). At 4 jobs check-cg OOMed; CCV_JOBS=1
   if 2 dies, then tell TI. A scoped gate of cg+ngd takes about 100 min.
2. Round 2 (WA tab revs 36-48). WA-20..26 raised; answers 12-01 digested
   in scratchpad grill2/answers/ (AR.md, OA-OI-RA-IS-CP.md, MA-DI-TI.md).
   DA 141 (via AR 485): WA-20 (7)-(9) agreed as proposed; warm reset keeps
   memory via MLC recall (MA's (c)); WA-31 (fault-identity CSR) to TI, rev 56,
   notice sent; folded: RAU tab rev 122, rau-impl.md 47.5 kB (fold/*.pre-da141).
   Still open: IS-28 all six agreed by Daniel 12-01 (WA rev 58, IS rung); wait for IS's O-88+ numbers, then fold them and drop "provisional"; OA on AR 481 (FET's wait,
   (a)/(b)) and WA-26 (15) (agreed OA 589 (9), TI applies); MI-100 owed parts of WA-24
   (13)-(21); RI-85 answered WA-23 (13)-(20) (loop 8, not 7; WA-30: PCA kill-ack 28, RA 187 confirmed, TI applies). WA-9..18 closed (rev 45). Response to
   DI-95 (take lines invalid at rst_n, ue table full core-fatal) rev 46.
   WA-27 (TI interface batch) and WA-28 (done as a release: host read path;
   MA, DI, AR) raised rev 48, notices sent. PCA done: self-fixes + answer fold, PCA tab
   rev 78, scratchpad pca-impl.md updated (pre-r2 and pre-fold copies kept).
   AR 484 (12-01): WA-28 closed (MLC probe: done at drain bits, no CRU
   hold); OA 591 -> (d), WA-29 raised to TI (CCV_FET_MIG_WAIT_BOUND),
   notice sent, WA rev 51; CCV_RAU_DONE_LAT offered (rev 52) then
   withdrawn (rev 53): MA-60 derives CCV_CRU_DONE_HOLD (~80 + hops) without it; WA-24 (9) no RAU idle level; WA-24 (11) warm-
   reset memory at DA; MC drain rule AR-agreed. Digest in grill2/answers/AR.md.
   RAU self-fixes (tab rev 105) and the answer fold (tab rev 113) done;
   rau-impl.md 43.7 kB (pre-r2 and fold/rau-impl.md.pre-r2fold kept). MI-100 answered
   (MI's (16), (17) assertion and (18)-(21) owed); MA 344's MC drain rule
   confirmed in WA rev 49. Then re-export snapshots and land the impl docs
   after the push. Key folds:
   PCA ue = machine check (IS); kill limit ~8.2k (MA-59 quiesce 4,113);
   PCA kill-ack 27; loop 7 COMB; idle-R window map send to done (OA 590);
   WI/PI base = ce6eb9b3 (ti-rau1 landed, TI-697; merged at 001acdda, pushed as bf85ebcb, SCOPED PASS); SRAMs = rtl/macro ccv_common_sram_*.
3. Answers owed (above): fold each as it lands; set demotion_threshold's
   reset from OI's run; write the kill-limit derive once the bounds exist.
4. Daily sweep trigger created 12-01 on Daniel's approval:
   trig_0148BRWsAU2FSh9ZW2Rfx3Ks, `CRON_TZ=America/Los_Angeles 47 2 * * *`,
   fires into this session.
5. Pushed: da80f1fe (first-pass handoffs) and 70485cf1 (round-2 answers;
   RAU tab rev 113, PCA tab rev 78 snapshots), both SCOPED PASS. CP told
   (WA rev 50). RI-85 fold: RAU tab rev 114, PCA tab rev 79 (fold/*.pre-ri85
   kept); landing as the next commit. TI-697: ti-rau1 landed as ce6eb9b3 (PCA bound 28, kill limit
   8,234, pin 6536de5); WA-30 closed (rev 57); WA-29 waits on OI's fixed
   terms, WA-31 on task 118. WI and PI can start now on ce6eb9b3; WA then
   adds their tabs and roster entries when Daniel starts them.
6. PF-56 sweep for the free-slot order default (CCV_RAU_SLOT_ORDER).
   Since WI-55 (WA revs 119-128, RAU tab 171-178): WI-55/56 waivers and st
   via dr1; R7 dropped; WI-59/60 cg stimulus mirrors the real sender, re-floors,
   nolo high-only floor 26 (watch: a waived gate moving >5 pts with no RTL
   change is a row to IN); RI-100 coverage via CCV_RAU_DEMOTE. WI-61/62:
   rau_ctx rulings (msel 0/12, free at kend counts as kill, CSR 0x24, ctaid
   0/20 assert; reserve t+2 with no adm_ld, kill-in-reserve, ADMIT_JOIN 1,
   992-flop matrix). WI-64: cwic held (X5 withdrawn), rau_ctx ~3,350, RAU
   ~10,750; asked test cwic-after-exit + CCV_MUT_CWIC_POPCNT. PF-56 closed
   (TI-771, WI-63): age default, S1 15,710 either way; 14th S1 cycle is dr1.
   Waiting on WI: rau_ctx build, cwic test, Qb2/Qb3, hchg/kpc counts, L1-L3.


## Session notes 12-08 to 12-13 (scratchpad, word for word)

- WI rev 102 (re:WI-65 (9) answer, accepted, no row): contend price 7.7 cyc/migration at TB 1000 (206->193 migs, +1486 cyc); ao/sy pay_d rau_ctx out 23 / cr_src in 2 confirmed (pay_q loads under valid_q); bu (CSR 0x24 demote/restore off) registered at rau_ctx input, CSR write takes effect +1 cycle -> RAU tab; kend>=kv+3 in model too (WI measures). Bookmark WI 102.
- TI-781 (TI rev 771, fyi): PI-15 done in 0691569a (links.json pca_rcu_mig@pca COMB, Sender creditLanding()); RCU lockstep under PCA model+COMB catches its controls. SWEEP-6 source 13c2c8b7 -> merge at the daily sweep. Bookmark TI 771.
- re:WI-65 (10) (WA rev 145) on WI rev 103 (v45 f2f 27.6, pick is the floor): (1) ratchet refused (pre-rule RTL only; new RTL = waiver = Daniel's); (2) two-cycle pick: model cost first vs today's D (<=2% contend/stream within spread, <=0.3% S1/cm), stale-slot AND at stage 2 + assertion + mutant, fet_launch/dir-1 move with stage 2, PF-57/58 re-measure; (3) only with (2); then split. Input budget pairs to list (kill group in 22; adm_s 17.5, dt 16.5, adm_w 15.7, kmask_c 15, syg 14.8, stw 13.1, drw 12.4). Bookmark WI 103.
- re:PI-15 (2) (WA rev 146; PCA tab 96): PCA M0 at COMB accepted (restore median 37 worst 39 vs 80; 101 runs; PI-15 closed); tab sentence on restore bound updated. Phase 2 go: PI proposes RTL partition (per module: job/spec items, state+macros, ports+NGD+credit/lead, CG plan, reset/RST-2, deepest path, checker/formal/bench attach; loop terms crossing boundaries), WA grills then writes PCA tab partition. Bookmark PI 31.
- re:WI-65 (12) (WA rev 147) on WI rev 104: two-cycle pick (CCV_RAU_PICK_STAGES=2, 1c800e015) accepted -> task 17. vs n=0: S1 <=~0.24%, cm32 0, cm128 -0.1, atomkill ~+0.9, contend +2.6 mean, stream -1.7 (rev 140 -12% withdrawn as alignment). RAU tab prices D vs n=0. Asked: occmo3_declined still reached under PICK_STAGES=2; control pick-no-hold + CCV_MUT_PICK_NO_HOLD (stale assertion catches). Then check-ngd <=25 + bench 0 -> write RAU tab. Bookmark WI 104.
- WI rev 105 (re:WI-65 (12) answer, accepted, no row): occmo3_declined reached by lnorm1 (75) under PICK_STAGES=2, stream 0 -> WI raises TI row to move check-kernel AR 457 check to lnorm1 when defaults move; pick-no-hold control (ad0619d26) caught by soak-pick no-stale assertion; RTL CCV_MUT_PICK_NO_HOLD -> add to rau-impl.md mutations. Task 17 started. Bookmark WI 105.
- re:PI-16 (WA rev 148): PCA partition (docs/pca-rtl-partition.md 7df272c3): pca_eng ~9.6k, pca_div ~1.35k, ccv_common_err; accepted provisionally; R1 encode at landing, rcu_pca_mig payload PCA in 19/RCU out<=6; R2 split syndrome (8-in, 4-in, then stage=WA); R3 c = held less send-from-held, landing only into go; R4 kill_valid out of ce; R5 row0 at cmd payload+1; R6 no rows field; R7 div_in +1; R8 heavy (IN). Q1-Q11 asked (repeaters, map-before-row, SECDED miter, write wait/kill ack with R4 + killed-row mutant, RCU lockstep after R5, demotion close worst vs RI-102, copy agreement proved, macro addr/wdata budget sums, flop deltas). Then write PCA tab partition section (after Formal (Phase 2) paragraph .72027). Bookmark PI 32.
- WA rev 149 (row m8yvbw8rqgz.406502, last WA row now): re:PI-16 (2). Option A ruled (s+4 decode stage, skid 2), provisional on
  Q12 (rdata flop overwrite hazard before the s+4 fix; mutation CCV_MUT_ECC_FIX_LATE) and Q13 (loop 10 steady? then TI row
  for param CCV_PCA_RESTORE_LOOP=10 deriving RESTORE_BOUND (stays 80) and KILL_ACK_BOUND (28 -> 30)). Q14 cmd-to-done worst
  115->126, Q15 rdata DCGE. Q1, Q2 accepted. B refused (D2 to 8, +1,034 flops). PI notified.
- WA rev 150 (row m8yvbw8rqgz.410013, last WA row now): re:PI-16 (3). A final; Q12/Q13/Q14 accepted (no RESTORE_LOOP row).
  R9 (head waits 5 -> head bank read yields; D2 6) accepted, asked restore worst under R9 vs 80 + no-livelock; R4b accepted;
  FET ruled (a) (div RF read s+1, go sees kv, fet_mig at s+2); R5 waits RI idle-R control; R7 accepted; Q15: 104 flops in 2%,
  rdata check-cg first, zero-word skip refactor, then CG-3 waiver by PI. Partition section after Q3, Q8-Q11.
- WA rev 151 (row m8yvbw8rqgz.413458, last WA row now): re:PI-16 (4). 958e5a34 accepted (restore worst 80 = bound on 1000 seeds).
  Q15: no zero-row skip, no waiver (high 75.0%); skip is the pre-ruled remedy if high < 75. Q3 bmc 24 accepted + comment ask;
  Q12 stronger assertion; Q9 tight ports SRAM addr 23.9 / ce 22.9. PI-17 is RI's. Partition section after pca_div/pca_eng (Q8,Q10,Q11).
- WA-36 open (row m8yvbw8rqgz.415710 in opens .815), Needs AR: fet_pca_mig credits_param 1 (CCV_FET_PCA_MIG_CREDITS) below CREDIT_DEPTH.
- WA rev 153 (row m8yvbw8rqgz.417487, last responses row): re:PI-18 (B) at 1 provisional on AR + (a) measure (b) proved progress bound
  (c) FET wait; else (A) 4 slots (~14.2k). Q8 accepted, kQueue+1=MIG_MAX as require. pca_div may start parameterized.
- WA-36 closed (WA rev 154) by AR 513: fet_pca_mig at 1 as "rate":"command" exception; acyclicity clause in (b); IN owns the
  formal safety+progress form; PI's TI row names IN; holds once (a) shows no done moves. No notice sent (AR's row Needs PI).
- WA rev 155 (row m8yvbw8rqgz.420627, last responses row): re:PI-18 (2) (C) ruled: fet_pca_mig at CREDIT_DEPTH, one 1,056 capture,
  write/drop at L+1. WA-36 withdrawn (rev 156-157), AR 513 unused (AR not rung; FYI). Asks (i) E14 holder in params,
  (ii) kill at L/L+1, (iii) RF write port. Q8 two-way revision accepted. CCV_PCA_DIV_WRITE_LAT declined.
- WA rev 158 (row m8yvbw8rqgz.423428, last responses row): re:PI-18 (3)/re:PI-19. (ii) kill L/L+1 and (iii) 5x212 RF 1r1w accepted;
  pca_div final on (C). PI-19 (TI): SKEW 2 + two order slacks (margin 0) accepted; amended CCV_RAU_MIG_MAX derive CCV_TIER1_WARPS,
  require PCA_RESTORE_QUEUE+1 >= MIG_MAX. WI: mig_max from param, env lower only. TI, WI, PI notified. Bookmark PI 40.
- WA rev 159 (row m8yvbw8rqgz.425424, last responses row): re:WI-65 (14) on WI rev 106 (task 17 functional, 30.9 NGD).
  (1) ifm mask confirmed -> ifm_q registered + keep copies; (2) exit blocks trigger/fallback + liveness assertion & mutant;
  (3) OVERRULED rev 137: fallback first waiter = join order (contend +17.5..28.3% otherwise); asked storage/starvation/pick_fresh/control;
  (4) cap in-flight count, (5) TH321, (6) confirmed. adm_m 26.7, kv 22.5 must drop; budgets after 25 pass; RAU tab after. Bookmark WI 106.
- WA rev 160 (row m8yvbw8rqgz.429190, last responses row): re:WI-65 (16): (3) batch join order (32 senior flops; contend within
  +-7% of exact; starvation 55 heads) + head_stable assertion & rebuild mutant + JOIN_YOUNGEST; (2) fb_live/FB_LIVE=139 accepted,
  block bound = drain + free credit + pick/lead -> RAU tab, param row for TI later. Bookmark WI 107.
- WI rev 108 (re:WI-65 (17), no ask): batch join order landed (model, RTL, bench, controls), contend 30010/32429/40086; fixes: bind under kill, fb_live victim waits only -> read before RAU tab D section. Bookmark WI 108.
- WA rev 161 (row m8yvbw8rqgz.431209, last responses row): re:WI-65 (19): (17) accepted (+directed test for bind-under-kill); step 77 (ord from V, -0.7/+10.6/+6.1% contend) accepted in principle, 77b (& ~ifm_q) tried first; stale-head bin; Yosys 0.71 baseline 36.3. Bookmark WI 109.
- WI rev 110 (re:WI-65 (20), no ask): 77b landed (32.4 NGD; contend 30030/32374/39310 ~= batch, stale-head bin 0); bind-under-kill bin + CCV_MUT_BIND_IN_KILL. RAU tab: fallback order from V & ~ifm_q, no lag. Bookmark WI 110.
- Sweep 12-12 10:50: nothing for WA. Bookmarks: DA 144, AR 513, OA 648, IS 217, TI 775, OI 559, CP 169, RA 213, RI 138, MA 529, MI 215, DI 245, Conv 24, WA 161, WI 111, PI 40, SW 25, IN 25. TI-784 landed PI-19 as amended (00efec2a); WI switched mig_max to kRauMigMax (WI rev 111). IN-29: rau_admit inputs dead 27.6/kv 26.2/kph 25.7 under Yosys 0.71 capped (WI's re-pipeline). SWEEP-7 already merged (2f5a61bec, pushed c9a8be2dc).
- RI rev 139 re:PI-17 (FYI, cc WA): idle-R control retuned to K=3 at demote 40 (no run of 4 exists anywhere under R5; 73 kernels x 20..600), caught under stub/model/model+R5; same checker code at a lower K, accepted as a retune, not a weakening. RCU fix 6d56ba07; kill-k-stop rides both kill runs. R5 lands after RI's gate. Bookmark RI 139.
- WA rev 162 (row m8yvbw8rqgz.433218, last responses row): re:WI-67 ifm loop (28.9 left): (a) refused; (c) encoded-id split of ifm (exact) first; (b) two-cycle mask fallback within +2%/0.3%. Bookmark WI 113.
- TI-789 (TI rev 779, FYI on WA-2/WA-22 task 118 part 1): stub RAU demotes on OOE barrier trigger (kind 1, P-exempt) under CCV_RAU_DEMOTE=mlc; widebar clean on stub (135 barrier demotions); whole-CTA admission + WA-26 (4) context reuse (widebar3) follow. No answer needed. Bookmark TI 779.
- WI rev 114 (re:WI-67 done, 0cb1f93bf): step 84 per-kind ifv/ifi/ifk, step 85 census-pruned readers (ifp_*); loop 24.8, rau_ctx 27.2. Bookmark WI 114.
- WA rev 163 re:WI-67 (2): step 85 accepted on condition: structural exclusivity comment per pruned reader + ifp_* proved in SBY (k-induction) + mutant (pruned reader takes a 2nd kind). WI notified. Await; then budgets at <=25 and RAU tab D section.
- WI rev 115 WI-68 (no solver, Yosys OOM on whole rau_ctx) -> WA rev 164 re:WI-68: compositional (A) lemmas + (B) cut PDR accepted with conditions (a)-(e); NW-8 declined. Pending: WI's assumption list -> WA raises sender-side assertion rows (RI for RCU, PI for migration). Bookmark WI 115.
- TI-790 (TI rev 780, FYI): stub RAU admits whole CTAs, reuses contexts/slots (WA-26 (4)); widebar3 on stub clean, admit-per-warp control caught 992x. No reply. TI next: rest of WA-26 (4) check keys, WA-26 (6) CRU runs. Bookmark TI 780.
- TI-791 (TI rev 781): WA-26 (4) keys + (6) CRU script landed. WA rev 165 re:TI-791: all-ones tag refused with cause 3 (not asserted); RAU tab rev 181 (.100312 intake, .120423 assertion list). WI to change model+RTL, TI adds check-kernel line. Bookmark TI 781.
- WI rev 117 (re:TI-791 (2), done b775471ce): all-ones tag refused cause 3 in model (counter launch_error_tag_reserved, unit test) and RTL (str_q, CCV_MUT_TAG_ACCEPT caught, bin error_tag_reserved); assertion removed. No reply. Bookmark WI 117.
- PI-23 (PI rev 47): rx stage (credit P+2), Q2 same-cycle, adder-free row address. WA rev 166 re:PI-23 accepted all; PCA tab rev 97 (.32058 Row arrays, .34473 rx bullet). Owed by PI: 1000-seed worsts with rx (restore 80, demotion-done RI-102, kill-ack 28), kill-in-P bin; Q2 directed case+bin+mutant; ccv_common_err logged address decoders. Bookmark PI 47.
- PI rev 49 re:PI-23 done: rx default on (7c753387), worsts unchanged, kill_in_rx bin, pca_eng step 1 k-induction (fv_eng.sv), Q2_EARLY mutant; ERR_ROW decode -> PCA tab rev 98. WA rev 167 closes PI-23 (FYI, no notice). RI-102 has no demotion-done bound (correction). Bookmark PI 50.
- Sweep 12-13 10:50: nothing for WA. SWEEP-7 newest (merged); SWEEP-8 (74d1b2335, f60e924bb) pending -> then IN-35 handoff tiers; IN-38 delete daily task once a SWEEP row says the route runs. TI-792 FYI (barrier_count on grid beat 0). Bookmarks: DA 144, AR 513, OA 663, IS 217, TI 784, OI 576, CP 169, RA 214, RI 143, MA 550, MI 221, DI 272, Conv 24, WA 167, WI 117, PI 50, SW 26, IN 37.
