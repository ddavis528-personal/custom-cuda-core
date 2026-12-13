# WA handoff (RAU and PCA architecture)

Session session_01QPk2jwgezMjVsZNHdwoLwG (roster entry WA, 2026-11-30).
Branch `ccr-564baaef-1wyjsz` in both repos. AR's seed is in git history
(b641c409); this file is WA's from its first task on.

## Who and what
- WA is the RAU and PCA architect (DA tab revs 139-140). WA owns the
  *CCV RAU Architecture* doc (https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y,
  tab node 1df7a085-db52, rev 20), the RAU tab (body 090626bb-a50c, rev 122)
  and the PCA tab (body 94b3a0ea-7224, rev 79) of *Per-block specs*
  (DJeg9Hh8rkPDecq4hrAz35). Both tabs carry WA's owner line.
- WA writes only its own register tab (node c7e32865-f040; opens table
  m8yvbw8rqgz.815), minting WA-n. Interface and parameter changes go in
  WA's tab as rows with TI in Needs.
- WI (RAU) and PI (PCA) are the implementation sessions. WA writes their
  handoffs (docs/rau-impl.md, docs/pca-impl.md), tabs and roster entries.
  Daniel starts them, on WA's advice.

## Working rules beyond CLAUDE.md
- Merge another branch with `tools/sweep-merge.sh <ref> <msg>`, never plain
  `git merge`: git's recursive merge ran for minutes here without finishing.
- The core's compiler pin is on custom-cuda-complier `release`. CP-86
  (release afd83f6) adds `.ccv_kinfo` v1 (shared bytes, barrier count),
  F-SHARED in ccv-sim (`-shared-bytes`), the faulting warp in `-cta`'s
  record and `shared`/`barriers` lines in launch.txt. TI owes the pin bump.
- Schema beats the spec tab. `ooe_alloc` carries ctaid, warp_in_cta,
  barrier_count and cta_slot; `fet_launch` only warp_id, tier1_id,
  start_pc, code_bounds, asid, cta_slot, live_mask (210 bits).
- Docs edits: replace a block with `{"as":"markdown","from":{"kind":"inline",
  "content":...}}` guarded by ifHash; find blocks with a `search` payload.
- Never write the working tree while a gate runs; draft in the scratchpad.
- RAU Phase 2 (Daniel, 2026-12-05): when WI's module-split draft arrives
  (sim/rau/notes/, WI-43), grill WI on it with pointed questions in WA's tab
  (one numbered row, WI in Needs) until the plan is sound: ownership of each
  output channel, arbitration placement, depth per stage, CG enables, reset,
  kill/drain paths, model-to-RTL mapping. WA alone writes the result into the
  official spec (RAU tab, RAU arch doc); WI never edits them.
- Gate with `CCV_JOBS=2` on this 15 GB, 4-core container: at 4 jobs check-cg's
  Python grew to 6.4 GB beside check-ngd and the memory cgroup killed both.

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

## Bookmarks (tab revs read, 2026-12-13)
DA 144, AR 513, OA 648, IS 217, TI 781, OI 559, CP 169, RA 213, RI 139, MA 529, MI 215,
DI 245, Conventions 24, WA 165, WI 116, PI 40, SW 25 (tab 8e904ad0-1626), IN 25 (tab node
a6dde2ca-33a6, no roster entry). RAU tab 181, PCA tab 96. SWEEP-7 (4d27eadc) merged 12-12
(2f5a61bec; setup-toolchain run for the Yosys 0.71/read_slang switch, IN-28).
Friday pings 12-11: WA pinged 15, all 15 ponged with matching sessions; pongs sent to all
who pinged (IN's pong read sender=stale: IN has no roster session). Next ping Friday 12-18.
Last WA responses row: m8yvbw8rqgz.439208 (rev 165); last opens row WA-36 .415710 (withdrawn).
Sweep reader lesson: search rows' text for WA too, not only Needs (OI-320 (5) was missed).

## Open work, most urgent first
000. RAU option D timing and proofs (WA revs 158-165):
   - PI-19 amended (rev 158): MIG_MAX derives CCV_TIER1_WARPS, require PCA_RESTORE_QUEUE+1 >= MIG_MAX;
     TI-784 landed it (00efec2a), WI reads kRauMigMax.
   - rev 159-161: ifm_q registered; fallback first waiter = batch join order (32 senior flops),
     ord from V & ~ifm_q (77b: 32.4 NGD, contend 30030/32374/39310, stale-head bin 0);
     head_stable assertion, bind-under-kill bin + CCV_MUT_BIND_IN_KILL; fb_live block bound =
     drain + free credit + pick/lead (RAU tab, param row for TI later).
   - rev 162-163 (WI-67): (a) refused, (c) per-kind ifv/ifi/ifk landed (0cb1f93bf), (b) unused.
     Step 85 (census-pruned readers, ifp_*) accepted on condition: structural argument per reader
     + formal proof + mutant (a pruned reader takes a 2nd kind). loop 24.8, rau_ctx 27.2; over 25:
     dcq_q 26.8, hac_q 26.2, apend 26.0, rest 25.3-25.5.
   - rev 164 (WI-68): whole-unit proof infeasible (no SMT solver, Yosys OOM). Compositional
     method accepted: (A) unassumed decision lemmas (or proved invariants), (B) cut + PDR;
     every input contract also a bench assertion, listed with sender owner (WA then raises
     sender-side rows: RI for RCU, PI for migration); covers per kind and 2 kinds in flight;
     false-assumption control; formal-flow entries + memory via an IN row WI raises. NW-8 declined.
   - rev 165 (TI-791 (3)): all-ones grid tag REFUSED (grid_evt error, cause 3, no entry, run
     goes on, counted), not asserted. RAU tab rev 181 (.100312, .120423); rau-impl.md amended.
     WI's rev 116 (asserted, citing rau-impl.md's old list) crossed it. WI changes the model
     (rau_core.cpp:1425) and RTL; TI adds '100 grid 255 error 3' after.
   - TI-790/791 FYI: stub admits whole CTAs and reuses contexts/slots; WA-26 (4) keys and
     (6) CRU script landed; widebar3 stays in test/kernels-rau.
   - Next: rau_ctx <= 25 -> set input budgets pairwise (adm_m 26.7, kv 22.5 must drop) ->
     RAU tab D section (see item 1 list).
0000. PCA Phase 2 (PI-16 to PI-18), rulings 12-12 (WA revs 148-157):
   - Partition (docs/pca-rtl-partition.md, PI's branch): pca_eng (~11.4k flops under A),
     pca_div (one 1,056-flop FET landing capture), ccv_common_err. R1 rcu_pca_mig PCA in 19
     (RCU 0 / abutted). SECDED: rdata 23.7, so option A: rdata flop per instance s+2,
     syndrome s+3, fix s+4, valid s+4, skid 2 (B refused). Q12 bank busy carries the hold
     (stronger assertion + CCV_MUT_ECC_FIX_LATE). Q13 steady loop 8 (10 is fill): no
     RESTORE_LOOP param. R9 write guard (head waits 5 -> its bank's read yields; D2 6).
     R4b (no read in kv+1). FET (a): div RF read s+1, fet_mig at s+2. R5 waits on RI's
     idle-R control (PI-17, RI's). R7 +2, 0 measured. Q15 rdata DCGE high 75.0%: no skip,
     no waiver; zero-row skip is the pre-ruled remedy if under 75. Restore worst 80 = bound
     on 1000 seeds (958e5a34). Q9 tight ports: SRAM addr 23.9, ce ~22.9.
   - PI-18: (C) ruled: fet_pca_mig stays at CREDIT_DEPTH; capture written/dropped at L+1
     under E14. WA-36 (credits 1, AR 513 yes) withdrawn, unused. Open asks to PI: (i) what
     holds E14 in params (require via TI if none), (ii) kill at L / L+1 drops, ack waits,
     (iii) RF write port free every cycle, 1,056 onto 212-wide RF. Q8 two-way agreement
     accepted (CCV_MUT_DIV_NO_CLEAR; kQueue+1 = MIG_MAX as localparam + elab assert).
   - NEXT: PI builds pca_div then pca_eng (Q8, Q10, Q11); then WA writes the PCA tab's
     partition section after 'Formal (Phase 2)' (m30rdwkg40n.72027), with s+4, R9, R4b,
     FET s+2, (C), the DCGE margin note and RI-102's +13 against the demotion-done bound.
   - WI rev 105: CCV_MUT_PICK_NO_HOLD added to rau-impl.md (with the D RTL). occmo3 via
     lnorm1 under PICK_STAGES=2 (WI raises the TI row). bu registered at rau_ctx (CSR +1).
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
000. RAU Phase 2, WA's top task. Partition is in the RAU tab ('RTL partition
   (Phase 2)', revs 158-168): rau_intake, rau_admit, rau_ctx, rau_kill.
   WI builds module by module and asks per module; WA grills, rules in WA's
   responses table (revs 103-115), and writes the tab. Ruled: WI-44 (kill),
   WI-46 (order/head-shape/head-only counters in admit, ports 0/12 x2),
   WI-47 (adm_v and drain-readable 0/12, reserve at capture), WI-48 (grid_evt
   +1 cycle, payload 6/1, asid 15, kill_grid/kill_req intake 13), WI-49 (kph
   clears at free; rau_kill kill_grid 17/kill_req 14), WI-50 option (b) +
   start-may-come-next 0/12, WI-51 (acc_ld lead 3/1, sole internal lead),
   WI-52 (no search start the cycle after kill_req). WA-34 (TI-755) and WA-35
   (AR-507: CRU cfg from staging flops) closed.
   WI-53 ruled (WA revs 116-117, RAU tab 169): no commit cycle; counters a
   cycle late; head shape loads a cycle after a head change (hchg no-start);
   sctaid/slive stay at jl (test kill-at-admv); CCV_MUT_<name> RTL mutations
   allowed (listed in docs/rau-impl.md); acc_nz granted; rau_admit inputs
   from sibling flops and boundary cfg/status/mig fields in-side 14.
   WI-54 ruled (WA rev 118, RAU tab 170): CG-3 by C1 dirty-flop enables,
   C2 own one-hot narrower enables, C3 drain levels a cycle late only where
   the reader is intake's done/killed; rest in 2% or a waiver row.
   OPEN with WI: hchg/kpc no-start counts and the R7 entry-copy port's cost
   on S1/cm128/cm32 (<1% to move efc/ecc to intake), CG-3 remeasure after
   C1-C3, Qb2/Qb3, L1-L3. rau_admit 2,831 flops, flop-flop 23.6.
   Still to fold into the RAU/PCA tabs: WI-33 (d), (f) and controls
   fault-id-overwrite, victim-exited; WI-39 admit-per-warp text (round-robin
   per-warp contexts, widebar 3x12); DA's WI-41 ruling (M0 launch allowance
   kernels x 13, WA rev 97); TI-734 kill fixes (3273ca2f); grid_cause note
   (TI-713, 256c1e16); PCA tab: RA 210 restore-row credit L = 21, RA 204
   citations. WI-45 rau_rtl gate job waits on WI's test/rau/run-rtl.sh.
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
