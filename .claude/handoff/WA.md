# WA handoff (RAU and PCA architecture)

Session session_01QPk2jwgezMjVsZNHdwoLwG (roster entry WA, 2026-11-30).
Branch `ccr-564baaef-1wyjsz` in both repos. AR's seed is in git history
(b641c409); this file is WA's from its first task on.

## Who and what
- WA is the RAU and PCA architect (DA tab revs 139-140). WA owns the
  *CCV RAU Architecture* doc (https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y,
  tab node 1df7a085-db52, rev 20), the RAU tab (body 090626bb-a50c, rev 219)
  and the PCA tab (body 94b3a0ea-7224, rev 102) of *Per-block specs*
  (DJeg9Hh8rkPDecq4hrAz35). Both tabs carry WA's owner line.
- WA writes only its own register tab (node c7e32865-f040; opens table
  m8yvbw8rqgz.815), minting WA-n. Interface and parameter changes go in
  WA's tab as rows with TI in Needs.
- WI (RAU) and PI (PCA) are the implementation sessions. WA writes their
  handoffs (docs/rau-impl.md, docs/pca-impl.md), tabs and roster entries.
  Daniel starts them, on WA's advice.


## Working rules (full text: WA/rules.md)
- Merge only with `tools/sweep-merge.sh <ref> <msg>`, only the SWEEP-n source.
- Push only with `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-564baaef-1wyjsz tools/gate-push.sh
  --branches=ccr-564baaef-1wyjsz`; then `tools/gate-wait.sh <log>` in the background.
- Schema beats the spec tab. Docs edits: markdown replace guarded by ifHash.
- Never write the working tree while a gate runs. CCV_JOBS=2 (15 GB container).
- Grill every WI/PI proposal with pointed questions before ruling (Daniel);
  WA alone writes the RAU and PCA tabs.
- Rows short (~100 words); ring only for an ask; no daily task (SW's route rings).

## Runs in flight
- none (see the newest job log in ~/ccv-logs if a gate-push was started)

## Bookmarks (tab revs read)
See the last lines of WA/history.md or the newest sweep line below.
- WA-42 OPEN (WA rev 257; TI then WI): SYU's own kill_warp_mask net (per-destination broadcast in gen-top), then rau_kill NMC 3->4, keep copy at required 0. Then WA states AR 596 (2a) in the RAU tab kill section. re:AR-596 (WA 257, Needs AR) and re:SA re:AR-596 (WA 258, no ring): (2a) accepted, unmet today; SYU arrival-9 budget pending; fallback AR (2c) CCV_SYU_KILL_ACK_BOUND 8->9. Bookmarks: AR 607, SA 88, WA 258, WI 182.
- re:WI-121 (WA rev 259, rang WI): RAU block CG 298 vs 276.8 allowed; cuts first, block waiver only for the residue with a per-flop reason; asked WI for the per-group breakdown and gate candidates. Bookmarks: WA 259, WI 183.
- re:WI-122 (WA rev 260, rang TI): predkill inject_kill_discard control keeps discard_reserve=0 (the default has no RAU ready to catch); TI-957's revert withdrawn; grep stays on RAU's FREE-ready message. Bookmarks: WA 260, WI 184.
- RAU CG overage (re:WI-123..127, re:IN-155; WA revs 261-266): fsq_q/msq_q stay (NGD-5), WA-33 stands, RAU tab unchanged. IN-155: CG-3 double charge fixed in 14bbad6f0; (2) form = ordinary cg-waivers.json entries that policy() takes before the module allowance (IN builds it, with control and mutant); ranks 12-22 are lead captures, still charged (RI-15), withdrawn. WA signs WI-125 ranks 1-11 (the reset stages; rsts/rsto split kept, re:WI-127) citing DA 218 and WA-33; WI writes them once IN's form lands, not waiting for TI. 298 -> 287 after them, so TI's gating is still needed: TI-960: cr_src and clk cannot be cut (CG-5, RST-1, CCV-L22); WA declines a credit-loop cycle; csr_hdr partly (~5), TI tries one gate; ~17 left. re:TI-960 (WA rev 267): WI writes a block waiver for the residue (14bbad6f0, after the 11 and the hdr gate) citing TI's per-flop reasons, WA signs, unless Daniel rules a common module's floor is not charged to the block's 2% (asked in WA's report; record his answer as a DA row and tell WI/TI). Drain ccv_miu_rau_drain (WI-128, Q-37): re:WI-128 (WA rev 268) kept it credit-free; TI-962 (TI rev 949) adds a schema attribute `level` (no credit, no stall, flopped at both ends), so the credit-flop fallback is moot. AR 597 (AR rev 608): (1) CCV_RST_LAT agreed; (2) valid on a change also meets AR 475. re:AR-597 (WA rev 269, Needs TI, MA, WI): WA chose valid on change only, no credit; RAU's capture reg enabled by valid (helps CG); reset value = MIU's flop; no change before RAU is out of reset. MA 691 consented (MI names the reset value to TI; no reply). DONE: TI-967 (TI rev 954): `level` landed in bc8a956ba (no credit, no stall, sent on change; WI may drop rau_admit's drain ties, WI-129); WA updated the RAU tab drain row (rev 218, para .132168). No register write (FYI). AR 598 (AR rev 609): CCV_RST_LAT = 2, every RTL block top and repeater at 2; RAU unchanged (rau_admit flop + keep copies); PCA tab rev 101 'Reset depth (AR 598)' para m30rdwkg40n.83867 specifies PCA's second stage; re:AR-598 (WA rev 270, row .517087, Needs PI, PI rung). Bookmarks: WA 270, WI 190, IN 137, TI 949, AR 609, MA 686.
- WI-130 (WI rev 192): RAU parent vs model in SV top diverges at admission (miu_cta/syu_alloc +1 via cr_src flop; launch +4; exit free +2/+3; kill_valid model +1). re:WI-130 (WA rev 271, rang WI): the RAU tab is the reference; ADMIT_LAT 10 holds; no cr_src flop on miu_cta/syu_alloc (send as ooe_alloc). Asked WI: which launch stages came after WI-62 and which row approved them; a ready-bit bypass at what NGD; the spec reason for each free stage; the S1/cm32/cm128 cost. Then WA rules and writes the RAU tab (incl. join timing). TI-963 (TI rev 950): kill's extra cycle is in the model (decideKill before startKill); RTL meets Flows/Kill t+1/t+2; WI fixes the model, TI retunes rau_test and kill-cmpl pins on WI's word. re:TI-963 (WA rev 272, no ring). Bookmarks: WA 272, WI 192, IN 137, TI 950, AR 609, MA 686.
- WI-131 (WI rev 193): WI's timing proposal (miu_cta/syu_alloc a cycle after decision, rau_ctx 24.9 NGD, flops 5518->5195, CG 100/103.9; S1 +0.48%). re:WI-131 (WA rev 273, row .518817, rang WI): not yet accepted. Ops 2/3 must keep their pair's cycle (invariant (f), restore pairing WI-6 (6)): pair moves or syu op waits, priced; op 0 may lead. Join 2 stands (WI-62 'no cycle' wrong, +1/kernel). Pick-stage-1 bypass adopted, price it. Asked: is row write aev_q <= admc_q needed; what each free/retire stage (+2,+2,+3) buys. S1 under 0.2% or a reason per cycle; 15 rau-test checks retune after. Then WA writes the RAU tab timing. Bookmarks: WA 273, WI 193, IN 137, TI 950, AR 609, MA 686.
- WI-132 (WI rev 194): bypass S1 +64; a1/a2 both 25.4 (a2 proposed, cut not found); row write needed as built (removal saves 10, 26.0 NGD, ifm_same fails at 195 with bypass); rau_admit drain capture can go (saves 10); other free/retire stages over 25; S1 +54 with reasons, aov and third retire untried. re:WI-132 (WA rev 276, row .520201, rang WI): a2 direction, ruled at 25 + CG clean (where's the cut, why +12 flops); drain capture goes after st_en/nol_en CG fix; prototype aov send and third retire stage alone; try row-write fix after explaining ifm_same@195; add clear-after-ooe_alloc check. Then WA writes RAU tab timing. Bookmarks: WA 276, WI 194.
- WI-133 (WI rev 195, row .432459) RULED in re:WI-133 (WA rev 277, row .521174, WI rung): (i) A' default (S1 +54, every cycle's reason measured), WI moves model to B2d, retunes the 13 checks; (ii) a2 stands (12 late-op flops), WI tries counter-4 gate on own-flop run bit, else counter 4 and scp/scs get module waivers citing re:WI-133 (block residue per DA 218); (iii) crl acked, internal, from a flop, led-by-crl assertion + CCV_MUT_DRAIN_NOLEAD stay; (iv) aov, fet_launch, third retire stage and row write keep cycles; clear-after-free check (DCU_CLR_LAG=0 control) accepted. RAU tab rev 219 'Stage timing as built' (paras .264912-.266609). WA-42 closes when WI reports 9e13678ad passed its gate. Bookmarks: WA 277, WI 195.
- WI-137 (WI rev 199): ruled in re:WI-137 (WA rev 279). (5) no a2 NGD budget; take (a): cut the t1h trunk first, then a2 in (1)'s wsfr/wsf form; before RTL WI answers (i) sy/ao cycle or RAU stage-timing change, (ii) flops added and enable groups, (iii) worst flop-flop cut and cut+a2 under map and map -r, (iv) eaov_q path net by net at base and 25.2, (v) S1/cm32/cm128 cost of the activate wait; above 24.5 with a2, a2 waits (b). (4) crl variant A accepted (output budget 3.3 + <=1 in rau_ctx.ngd.json, fanout stated, crd_led and CCV_MUT_CRL_NOFREE kept); B rejected. (3) counter-4 split and scp/scs medium waiver accepted. RAU tab unchanged until the cut lands. Next from WI: (i)-(v), then cut RTL, then a2; then WA signs waivers and updates stage timing if it moves. Notice sent to WI. Bookmarks: WA 279, WI 199.
- WI-136 (WI rev 198, Info): WA-42 DONE: kmask_s_ca02h drives kill_warp_mask_syu alone, required 0.0, kill_tb checks it; WA-42 closed (WA rev 278). Drain fix 9e13678ad+201061005 gated (drg = rzd_q & dpr_q from flops; three stale waivers removed). Model A'+B2d in (449f75771). Next from WI: RTL for re:WI-133 (ii)-(iii) (a2v2 cut, counter-4 gate or waivers, crl from rau_ctx flop, led-by-crl assertion); then WA signs the 11, the block waiver and any a2 floors. Merged SWEEP source 3bed903cf (6c6d4b079), pushed 244415b7b. Bookmarks: WA 278, WI 198.
- TI-964 (TI rev 951): WA-42 net landed (kill_warp_mask_syu, 6e51ee6dd; Q-42 floorplan line). WA stated AR 596 (2a) in the RAU tab kill bullet (rev 217, para .264291). WA-42 now waits only on WI's fourth keep copy flop (rau_kill NMC 3->4); close WA-42 when WI reports it. No register write (TI-964 is an info row). Bookmarks: TI 951.
- re:AR-598 (PI tab rev 101, row .166221): PI built CCV_RST_LAT 2 with two kept reset copies, one per child clock (five per child took PCA to 244 of 242.6 block CG; two leave 241). WA confirmed (WA rev 275, row .519505, PI rung): top flop + per-clock copy = exact 2 stages; PCA tab Reset depth para rewritten (rev 102). Asked PI: (a) worst NGD of copy fanout, (b) which check shows RST-2 across both domains + a 3-stage negative control, (c) 1.6-flop margin paid only by gating pca_eng. CLOSED (PI rev 102, row .168306): copies 0.0 NGD, fanout 3 and 2; block RST-2 catches an imbalanced third stage (mutant A), not a balanced one (mutant B); exact-2 is IN's CCV_RST_LAT check (IN rev 141, row .143201), built, report-only until TI puts CCV_RST_LAT in params; margin rule agreed. No register write. Bookmarks: PI 102, IN 142, WA 275.
DA 145, AR 537, OA 739, IS 250,  OI 666, CP 169, RA 256, RI 184, MA 552, MI 221,
DI 275, Conv 24, WA 256, WI 182, PI 87, SW 60, IN 75, TI 932, FA 147, SA 64 (12-21). RAU tab 216, PCA tab 100.
WI-118 RULED at re:WI-118 (WA rev 253, row .505433; WI rung): accepted drop_excl + CCV_MUT_REFUND_TWICE, fsel_q/fselo_q split (fs_en = fnv | d1v_q, fsel_copy, CCV_MUT_FSEL_LAUNCH_ONLY), pf_en = stc | pf_q, one RST-1 copy; CG-3 waiver g_slf[1] (46 flops) floor medium 66, high must pass; ue keeps arrival 11 while DPI host, becomes 25 minus parent driver depth when ccv_rau lands. Await WI: push, RAU block-level CG with module waivers disregarded (DA 218: pass makes them permanent, fail needs block waiver). Folded RAU tab rev 214 (para .241526).
OI-477 grilled with WI: re:WI-119 (WA rev 255, WI rung) asked; WI-120 (WI rev 182) answered, built at 1e2bff93e/74229b717 (unpushed; rau-test, controls PASS, knobs kill-owed-sticky and kill-ready-unchecked caught). re:WI-120 (WA rev 256, no ring) confirmed: PARKED without ready is owed; snapshot at kill register cycle; ready_in_kill and new ready_after_kill_ack = 0 only with strays off. RAU tab rev 216 (para .262660). Await WI's (5): the inject_kill_discard warp's owed bit at the kill; if it owed, reshape control with OI.
OI-477 RULED at re:OI-477 (WA rev 254; RA-277 sent it to WA/WI; WI rung): during an open kill (kend incl.) RAU accepts only the MIU ready owed at kill start (bin ready_in_kill_owed); any other fails, bin ready_in_kill = 0 (takeReady today drops it as ready_stale). Control: OOE inject_kill_discard at default discard_reserve; then OI/TI revert TI-957 from discard_reserve=0. RAU tab rev 215 (para .262660). Await WI: model check + bins.
WI-117 RULED at re:WI-117 (WA rev 252, row .504519; WI rung): (1a) ungated want, drop after go when kin[w], refund next cycle (cr_src REFUND_W 1); (1b) arrival budgets kph/kv/kwait/ue in rau_admit.ngd.json + required on rau_kill outputs; (3a) pf_q own enable, reset copies into RST-1 chain, stc/sendc gated or in allowance, waive the rest (DA 218); (3b) slr row0 floor 64; (3c) fsel floor 64 high/68 medium. Await WI: DEPTH bound when refund meets return (assertion + double-count mutant), receiver never sees dropped valid, mutant covers go in kill_valid cycle, 2-cycle credit hole never starves trio, driver depths, why slr row0 dropped, restore-only fsel gate. Folded RAU tab rev 213 (paras .241526, .106706). WA-41 CLOSED (TI-954; WA rev 252).
WI-116 RULED at re:WI-116 (WA rev 251; WI rung): WI built re:WI-114 at w2 261a6c0e9 (unpushed; NWAKE 9, lag<=1, dropkeep control, mutants caught); told to push. Medium need not close parent rau_clk gate (block-quiesce, open while contexts live); WI runs check-cg on ccv_rau/rau_clk/rau_hdr and reports parent gate's direct flops + DCGE idle/medium/high; shortfall -> block 2% (DA 218) or CG-3 waiver 2 pts under. Folded RAU tab rev 211 (para .216223). Await WI's figures.
WI-114 RULED at re:WI-114 (WA rev 250; WI rung): own term removed (NWAKE 9), stretch removed, HOLD kept, lead unstretched (busy_q hold covers lag 1), reset term removed under require CCV_CG_HYST_QUIESCE > 3 (WA-41, TI rung), NO_C is legal stimulus via twake/mwake at a dead RAU, kill migration gated on kin[w] (assert mig_in_kill, mutant CCV_MUT_MIG_IN_KILL); mutants NO_I/A/C/K/CR/LEAD/HOLD. Folded RAU tab rev 210 (para .241526, cell .107014). WA-41 closed (WA rev 252; highest WA-n 41).
WI-113 RULED at re:WI-113 (WA rev 246, row m8yvbw8rqgz.501354; WI rung): mask depth 3 as localparam from crd/cfree lag (X2), csr_valid in wake (F1), rau_tb reset-only mask permanent + post-reset wake==B assertion (c1 still fails), RTL migration gate on kmask_c[w] in kwait|kend + mutant, directed cases for NO_C/NO_OWN/NO_STRETCH/NO_HOLD/NO_RST, one gate of 8. Folded RAU tab rev 202 (paras .241526, dir-1 cell .107014). Awaiting WI: which 10 wakes NWAKE counts, whether own stays. Earlier: WI-112 (Q1 built, WI w2 197327bbf, unpushed) RULED at re:WI-112 (WA rev 245, row m8yvbw8rqgz.500431; WI rung): R5 stretch/busy_q/qsc_q ungated in rau_kill allowance; CR folded into I/A (confirm NO_CR case + REG-credit assertion); wake-id capture in rau_ctx; back edges acc_ld/stend approved (WI writes ccv_rau.feedback.json); asid/code_bounds on rau_fet_mig is WI's. Asked WI: kmask_a's reader in rau_admit (or drop it), counter wiring vs CSR word order with a CSR bench case. RAU tab rev 200. Next: rau_tb and those answers. Earlier: WI-110/111 ruled at re:WI-111 (WA rev 244). TI part (TI-811) is TI's.
TI-943 ANSWERED at re:TI-943 (WA rev 242, row .498025; TI+WI rung): WA-40 landed by TI (c06dc86f8, no_stall on 10 outbound, bank NO_STALL, Sender::stalled(), --break nostall-stall). Adopted TI's tie: generated top ties sender stall input 0 on no_stall channels, check-top refuses untied; receiver stall still feeds bank; WI builds no stall logic (port declared, unread, lint-noted). Dropping the port = TI's call. Folded RAU tab rev 195 (para .249424). Wait on TI's check-top/top tie landing.
WI-108 RULED at re:WI-108 (WA rev 241, row m8yvbw8rqgz.497333; WI rung), not deferred: per-port wake terms (trio+demote C, ooe_alloc/miu_cta/syu_alloc/fet_launch I, grid_evt/spm_zero I|A), reset 1, 3 sibling wires (I->ctx, A->intake, I->admit) from (* keep *) copies into ungated input flops (CG-5 moot for RAU), controls c1-c4 (c4: wake low after a cycle its term was low). WI-109 (WI 171, info, no answer): built at w2 258d870b8 (unpushed, behind WI-104); built-form checker 0 fails on 10 ports (least lead 59 demote), c1-c4 fail (c2 no longer fails grid_evt: intake term holds staging), check-cg RST-2 + check-ngd pass. M-gate list still owes: per-module allowance figures (with WI-104 block 2% report), RST-1 stated, RTL wake checker in the parent's SV-hosted run (#5). Folded RAU tab rev 193 (para .247681). Receiver DCGE (PCA, RCU) stays (C). Earlier WI-107 grilled at re:WI-107 (WA rev 240). Before that: WI-106 ruled (re:WI-106, WA rev 239, row m8yvbw8rqgz.495920; WI+TI rung): (A) wake = each child's registered busy() level (ctx 8 wakes from 8 flops, one enable; intake grid_evt; admit spm_zero); WI builds a per-port wake-lead checker (each of 10 sends finds its port's wake held 4 cycles before; 74 kernels TB 1000/200; control wake delayed 1 cycle must fail) and reports rau_ctx enable cone CG-2/NGD. (B) dropped (input-caused sends lead only 2: _ca00h in, _ca02h out). (C) deferred to receiver RTL DCGE. Credits (i): rau no_flop, 8 ungated keep flops from landing valid (ctx 5, intake 2, admit 1) in module allowance; drain credit const 0. Ties = constant outputs of the child taking the channel. WA-40 OPEN (TI, row .495233): no-stall contract on 10 outbound channels + Sender::stalled() checker + break mode; rcu_mig BP (RI-3) unchanged. Folded RAU tab rev 192 (paras .247681, .249424). Wait on WI's checker and TI's WA-40. Previous: WI-105 (WI 167, row .351397): grilled at re:WI-105 (WA rev 237, row m8yvbw8rqgz.494428, WI rung): (1) landing-to-first-send vs CCV_WAKE_LAT 4 for (A), (2) wake-held fraction (A) measured / (B) estimated on contend, stream mlc, idle, with receiver DCGE, (3) channels where (B) lacks a 4-cycle state, hybrid?, (4) wake/credit flop count, enables, keep copies, CG fit, credit depth = param, (5) stall (a): schema has no no-stall contract but rcu_mig, stall-assert checker + negative control (and a TI row if (a) stands), (6) parent constant ties not logic. Rule on WI's answer; interim ccv_rau.tp.txt top fine. Docs row-insert form: as blocks, row/cell/paragraph/text, side after a row id.
DONE contend baseline: OA 738 (OA rev 739, FYI, no answer) closed RH's wait: 16 seeds x 3 orders, RS lags within seed noise (both off +0.08%); WA books nothing against OOE; judge RAU's contend regressions by a seed/order sweep, never one run. rebased at tip 908e6104c (RS lags on by default), identical to RI-128: TB 1000 37149/215 (pick-oldest 36363/182), TB 200 13435/134 (13181/120), 0 violations; re:OA 735 answered (WA rev 236, row .493781, no ring: WA books none of the 8-11% until RH sweep via OI); folded RAU tab rev 191 (para .247112). Earlier re:RI-128 (WA rev 235): +786/+33 is RCU DEMOTE pick eb0359971 (spec mig_dpick), not restore pick; RA rules mig_dpick by age. WA-39 CLOSED at re:TI-939 (WA rev 234, no ring): TI's bisect puts (b) on OI/OA (+2341, OA-645 L1 + OA 650 RS lag; they say if contend +7% is expected) and RI (+786, +33 demotions, RCU restore pick eb0359971/08d244127); sim/rau unchanged. (a) ruled at re:WI-103 (rev 233): P=8 from restore, no latch, no next-warp pick, P=12 tuning candidate; folded RAU tab rev 190. History: FA 147 split contend +21% (TB 1000, WI knobs, RAU model): (a) +10.9% FA-8 beats amplified by RAU's residency guard (decline_P 203->302, mig_overlap up) = RAU's; (b) +11% from 07f555c36 in ti-syu merge 15c1f0c45. re:FA re:WI-101 (WA rev 231, WI+TI rung): beats stay; WI measures default vs brk=no-P at 81dfc317d/fe99963d0 and proposes P counting/tuning (grill before ruling); TI names the part of 07f555c36 and routes it. Close WA-39 when (a) ruled and (b) owned; record contend baseline at TB 200/1000 in RAU tab. Earlier: WI-101 (WI 163): both 30672/37149 at TB 1000, same knobs, sim/rau unchanged; only skeleton pre/post 3aa125f58 differs (TB 200: 13269->13435). So NOT RAU; rev 229 reading (occmo3) withdrawn. re:WI-101 (WA rev 230, WI+FA rung): WI bisects the range at TB 1000 (name commit+block); FA to state its IMPL/knobs (its 6791 vs WI 13269) and rerun with WI knobs. Route result to the named block owner; record contend baseline at TB 200/1000 in RAU tab. Last WA responses row m8yvbw8rqgz.486682 (rev 227, re:WI-100, no ring): accepted step 173, closes WI-98/99; P2 deviation (dcfq_q, 4 flops, dc_en) right; P1 fbrc_q + CCV_RAU_FB_RESV_CLR_LAT=1; #25 induction proof still owed; fold fbgs_q, fb_gap_occ, fbrc_q, dcfq_q into the RAU tab. Before it: .485778 (rev 226, re:WI-99, WI rung): (ii) B, drop the gap mask, fb_gap_occ proven in formal #25 by induction, with a killing-guard mutant; P2 approved (dcf from fbgs_q); P1 approved pending Q1 (stale fbr hold blocks nothing?) and Q2 (set beats the delayed clear?); both need 0 cycles on contend, stream mlc and atomkill mlc, plus NGD for rau_ctx, fbr_q and dcq_q, before push; SI-6 goes to SW. Before it: .485423 (rev 225, re:WI-86, SW route ring): (2) stat taken, fold with WI-85; (1)(3) are IN's. Before it: .484771 (rev 224, re:WI-98, WI rung): ruled (a), reservation at N=1, on conditions (flops-only gap mask, fb_gap_held plus negative control, NGD/CG report, sim knob default 1); fold into RAU tab fill-buffer section. Before it: .484035 (rev 223, re:WI-97): credit_form REG declared for RAU's ten no_flop sending ends, applied by TI (TI-928, 07f555c36); fold into RAU tab credit section. Before it: .483450 (rev 222, re:WI-96, WI rung): cclr_v_ca01h arrival 0.0 in rau_ctx, cclr_v_ca02h required 0.0 in rau_kill (bare flop), so cco CG-5 enable_ngd 0. Before it: .482699 (rev 221, re:WI-95 grilled: 5 questions, WI to measure (a) vs precompute; no ruling yet). .481744 (rev 220, re:WI-93, Needs WI, IN; both rung): count_q CG-4 credit waiver granted (max_flops 33 incl. thr_q 9), pay_o credit 11 flops, cco CG-5 granted (IN asked: does a sibling's flop by wire through the parent count as own? yes => waiver goes), (10)=WI-91 item (10) hdm covers widened gate 45 flops floors 25/31, c1s/actx to allowance, NGD cuts accepted incl. f2f 25.6, kv 13.8/14 stands, WI to report block figure per DA 218. Before it: .480988 (rev 219, re:WI-92). .480506 (rev 218, DA ruling), .479868 (rev 217, re:WI-91).
SA FYI (re:SI-22 2nd, SA rev 64, no ask, no row): on directed syu_barcount1, SYU model holds barrier waits ~100 cycles longer than the stub; RAU demotes/restores six waiting warps, most of the 456-cycle delta. Barrier trigger is exempt from P by design; a directed kernel, not a perf target. Tuning candidate with P=12 (e.g. a minimum barrier-wait age before demotion), not a ruling.
(rev 181). SWEEP source 782156840 merged (23c8071a3); SW route "IS rev 245d" 12-18: no IS row needs WA. Friday pings 12-18: sent to all 18 (incl. FA, SA by session id); all 18 pongs ok. Next Friday 12-25
(notice.py ping, then check pongs).

## Open work, most urgent first
00. Threads (12-16), waiting on others:
   - re:SA-25 (WA 209, Needs —): kills are whole-CTA (machine check all ones: SYU ignores FREE bits); no op 2/3 for a killed
     context at or after t (a restore waiting at t is dropped: fold into RAU tab Kill); a pending op 1 may follow the broadcast
     and SYU's ack; op 0 after RAU's last ack. SA's (c) sound. SA-26/27 not WA's.
   - re:SA-13 (SA 6, Needs —): SA confirms mixed warp: ready only when no lane waits at a barrier; timed-only gets no SYU
     ready; op 2 drops timed/monitored lanes without cancel (CRU deadline, RAU lead stand), keeps armed/wake-pending. Fold.
   - re:FA-18 (WA 205, Needs —): FA withdrew the timed mask (AR 545 (3): timed lanes re-run their wait from the PC); fet_pca_mig stays
     808 bits. RAU needs only timed_only (TI-843) and the wake-pending latch. Fold into the RAU tab Waiting warps with SA-13/TI-843.
   - re:SA-18 (WA 206, Needs —): SA grilling round 1. op 3 with restore-activate at PCA done+1, no fet_rel delay; late SYU ready dropped; op 1 >= ADMIT_LAT (10) after the last kill ack, op 0 may precede the acks; one syu_alloc op a cycle, <= MIG_MAX 4 restoring.
   - re:SA-20 (d) (WA 207, Needs —; WI rung): RAU waits on the syu_alloc credit behind a SYU D hold (<=~31 cyc); no second SYU apply path; WI bins stall.syu_alloc_credit (peak, sum); reopen if launch latency suffers.
   - re:WI-85 (WA 208, Needs —): WI's stall.syu_alloc_credit definition agreed; timed_only latch waits on TI-840's batch.
   - TI-843 (WA 204, notice TI): agreed timed_only on fet_dec_instr/dec_ooe_uop/ooe_rau_status; RAU latches it
     at demote (set: lead/mwake; clear: SYU ready), clears at restore/free/kill. TI lands with TI-840 batch;
     WI builds latch + assertion/mutation; WA folds into RAU tab Waiting warps.
   - FA-12 (WA 203, notice FA): (1) accepted: 32-bit per-lane timed mask in the migration payload (808->840,
     still four 212-bit beats; FA-8 count stands); restored timed lanes re-run the wait. The payload goes to PCA,
     so RAU needs a per-warp timed-only bit on the idle mark, latched at demote: FA raises the TI row. (2)(3) SA's.
   - SA-13 (WA 202, notices SA, FA): accepted. Wait-kind demotion (idle-mark wait kind latched at demote) restores on
     CRU lead or mwake alone; barrier lanes need SYU ready (mixed warp: SYU ready alone); PCA done + tier-1 slot
     still; lead/mwake in flight latched as wake-pending. SA confirms mixed warp, FA the wait-kind bit to RAU.
     WA folds into RAU tab Waiting warps.
   - SA-5/SA-6 (WA 201, notices SA, AR): SA (SYU architect, session_01QPk2jvevmidPpWNa6941w1, tab ea4f0c49-fdb1,
     not in roster; send by id). SA-5: RAU needs (a) two twake sidebands (lead to RAU only); AR rules CRU's
     second compare, TI applies; never (c). SA-6 answered: restore order/cap, deadlock closed, op 0 at kill, no lost rel.
   - AR-534/IS-29 (WA 200; WI-83 accepted, waits on TI param; FA 30: beats 5->4 if derived, consistent with WA 199): 16 MiB code image; RAU intake check on code_bounds VPN bits
     [15:CCV_W_CODE_IMAGE-16] + first<=last, grid_evt error grid_cause 5, no admission cycle. TI param
     (16 <= W <= PC_WINDOW), schema doc, kernel line error 5; WI model/RTL + assertion/mutation.
     WA folds into RAU tab intake list (.99291) and grid_cause table.
   - FA-8 (WA 199, notices TI/PI/FA): accepted five 212-bit beats on ccv_fet_pca_mig/ccv_pca_fet_mig, fixed
     order + 3-bit beat index, one credit each; TI derived beat-count param (require <= MIGRATION_CYCLES) +
     schema; PI: beats overlap the 17 rows, restore v2c <= 80, ack <= 28 over 1000 seeds, else names cost.
   - TI-840 (WA 198, notice sent): (c) resume_pc stays CCV_W_VA (RAU keeps no PC, AR 407; restore PC via
     ccv_pca_fet_mig pc_upper); asked TI to apply TI-691 (15) (resume_pc/pc_kept/arch_state_ready to sideband).
   - FA-3 (WA 197, notice sent): FA is the new FET architect (session_01QPk2jxMKvAaEL9GZtTCYRW, tab
     f114ad24-72d4), not yet in WA's roster copy (send by session id). Ruled: PF-57 ends at fet_launch
     landing; a FET prefetch hint (PC, ASID) needs FA's cold-launch figure, channel/fields, kill and
     no-launch behaviour, ITLB-port use, then a TI row WA supports. No restore fetch-start term after
     ccv_pca_fet_mig. AR 480/484/489-493 unchanged. Add FA to Friday pings once in the roster.
   - WI-81 (WA 196, notice sent): rau_ctx not gate-clean (check-ngd 24.0 f2f; NGD-3 kv 21.3, kend/kwait 19.9,
     gth 14.5, adm_g 12.4; NGD-7 16 output regs late, rf worst cst_q 19.4 vs 14; check-cg 371 findings).
     Ruled: (a) rf narrow kept copy (not-free flag + km + ekev), equivalence assertion + mutation, same
     enables, next-state from sources' next state within 25; (b) budgets check-ngd + 0.5 (kv 21.8, kend/kwait
     20.4, gth 15.0, adm_g 12.9), drivers out <= 25 - in or cut, WI names gth/adm_g drivers; (c) u_ao thr_q
     17.4 (TI out 0). CG-5 adm_m enable fix must not add an admission cycle without WA. WI remeasures, then moves.
   - WI-80 (WA 194, accepted, no notice): drivers all out 0 (pt_q_ca02h in rau_intake; cr_src thr_q,
     TI records 0 in ccv_common_cr_src.ngd.json); no fallback, no CSR-lag note. WI moves rau_ctx to
     rtl/rau; then WA writes RAU tab option D.
   - WI-79 (WA 193, notice sent): rau_ctx 24.2 (map -r) meets 24.5; wakes, WAIT demote, dcu_clr taken.
     Inputs budgeted, not registered: pt 20.8, bb_u_sy_thr_q 19.0, bb_u_dm_thr_q 18.0, bb_u_ao_thr_q 15.6.
     WI to name each driver flop and its out (<= 25 - in) and confirm pt's cone final at step 122.
     Fallback: registered compare; one-cycle threshold-CSR lag OK -> note in RAU tab CSR section. Then move.
   - re:PI-31 (WA 195, notice sent): PI rev 74 met (1)(2), ack 16 vs 28; asked whether restore v2c 80
     (bound 80) was 80 before the change; if raised, PI names the gain and WA rules. Push after IN-71.
   - PI-31/TI-829 (WA 192, notice sent): kv/ke/km flopped on entry (straight, as RCU); bubble
     a cycle later, ack 11->12 vs bound 28. Conditions before PI pushes: (1) no-start rule at K+1,
     row started at K for a killed warp dropped or landed before ack, assertion + mutation (start
     only from K+2) that must fail; (2) epoch compare on flopped ke, keep machine-check preempt bin;
     (3) worst ack and restore over 1000 seeds. Drop kill_* budgets from ccv_pca.ngd.json.
     PCA tab partition section adds 'kill flopped on entry'. PI-30 (block top) asks TI/IN only.
   - WA-37 (IN): SW's route should skip FYI/answered rows. WA-38 (IN): gate-scope maps
     sim/rau to rcu_ls (WI-69; the failure itself fixed by RI 157e4ecf1).
   - WI-74 (WA 190, notice sent): rau_ctx port budgets (in = measured + ~0.5, out rf 14,
     others 12); drivers record out <= 25 - in, else cut and name to WA; WI reports the
     flop-to-flop spread (24.9) before the move to rtl/rau. Then write RAU tab option D.
     WI-75 (WA 191): spread is edit-to-edit ~0.3, none run to run; move at <=24.5 accepted.
     WI to confirm check-ngd takes min(map, map -r); fallback: registered dmd with victim re-check.
   - PI-28 (WA 189, MACRO-4): SRAMs in pca_eng OK, but DCGE 67% medium < 75: PI cites the
     50% floor or tightens en. RFs option A: pca_div merged into pca_eng, one flat module.
   - Closed: PI-24 (restore wake level, WI built, knob CCV_RAU_MIG_WAKE_LEAD), PI-25 (R11,
     div_in 6.0/6.0), PI-26 (lazy kill drop, WA 185/187), PI-27 (arrival 6.0 on km/cp/mocr/kv;
     remedy if km > 25: register mask, drop at K+3; WA 188), TI-808/811 waits (WI f6fa8c442,
     controls 97782f5e6; dcu_clr beat in the cycle contexts go FREE, RAU tab 189),
     CSR map (RAU tab 186-189; TI's csr_map.json, gen-csr.py). Later: check rau_kill errs
     on reads past 0x88.
0. AR 515/516 waits (PF-63/64): ruled AR 516; RAU tab rev 182 'Waiting warps' written
   (WA revs 168-170). Wake sources per owner (CRU deadline TI, DCU monitor MA, SYU), ORed in RAU.
   No disarm (TI-795 (c)). Params proposed: THRESHOLD_WAIT 128, WAKE_LEAD 40. WI model after
   TI channels + OA status kind. PF-68 (traps) later.
1. WI-67/68 (RAU, WA/rau.md): step 85's pruned readers need the structural
   argument, compositional proof (A lemmas + B cut PDR) with input contracts
   as bench assertions; WI lists contracts -> WA raises sender-side rows
   (RI for RCU, PI for migration). rau_ctx 27.2 NGD -> at 25 set input
   budgets pairwise, then write the RAU tab option D section.
2. TI-791: model and RTL refuse the all-ones tag (WI b775471ce); TI adds the
   '100 grid 255 error 3' kernel line. Nothing for WA.
3. PCA (WA/pca.md): partition section of the PCA tab once PI builds
   pca_div/pca_eng (Q8, Q10, Q11 answers), after paragraph m30rdwkg40n.72027.
4. Spec folds done (RAU tab 196: 11 paragraphs; PCA tab 100: RA 210/204
   credit L, PI-31 kill entry). Code-bounds paragraph waits on TI's param.

## Index
- WA/rules.md: the full working rules, with reasons. Read before changing how WA gates or edits docs.
- WA/rau.md: RAU option D and Phase 2 state, rulings by row. Read before any WI ruling.
- WA/pca.md: PCA Phase 2 rulings. Read before any PI ruling.
- WA/history.md: state at 11-30, rulings 12-11, rounds 1-2, older items, session notes. Search only.
