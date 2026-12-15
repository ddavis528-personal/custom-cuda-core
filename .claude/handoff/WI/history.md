# WI history (tier 3; moved word for word from WI.md, 2026-12-15)

## Earlier (WI tab rev 113, WA rev 162)
- 0cb1f93bf: steps 80-85 (mkp.py) + bench bind aim. WI-67 raised the ifmn
  loop; WA re:WI-67 rev 162: (a) refused, (c) first, (b) fallback (price at
  TB 800/1000/1200 + S1/cm32/cm128/atomkill, +2%/0.3%). (c) done: step 84
  ifv_q[6]/ifi_q[6] 5-bit ids + ifk_q kill mask (ifm_same); step 85 prunes
  each reader to its one kind by an overlap census (ifp_* assertions;
  isa: dm+fr). Loop 24.8 (was 28.5); flop-flop 27.2. run-rtl identical to
  step 81 (rau_ctx 7798567, conc0 8550231 with the new bench). Steps 82
  (dmd copies 30.1) and 83 (flat fpn 29.5) tried and dropped.
  Answered WA in WI rev 113 ((b) not needed).
- NEXT rau_ctx to 25: dcq_q 26.8 (tgw_q -> fo32 ~dmdt), hac_q 26.2
  (cst_q -> act), apend 26.0, sfq/mcq/esyd 25.5, fbr 25.4, hdm 25.3, sy/fm/mc
  want ~25. Then rau_admit dead_ca01h (IN-29), CG fixes, parent rau.
- PUSHED fdc8d525d (SCOPED PASS 33/33, 2026-12-12): rau_admit NGD fix
  b405264b8 (hth per-copy select, 22.8; kph/kv caps left rtl/ngd-ratchet.json,
  re:IN-29 told IN, WI rev 112), steps 71-74, batch join, 78, 77, 77b
  (WA re:WI-65 (19)), TI merge 00efec2a, CCV_RAU_MIG_MAX cap (TI-784;
  CONCURRENT=1 refuses a raise, CONCURRENT=0 may raise for TI's runs).
- 77b: ord = view & ~ifm_q; model CCV_RAU_FB_VIEW=2 = step 77 (pricing only).
  77b+78 32.4 flop-flop (Yosys 0.71). contend 30030/32374/39310.
  Bins fb_head_stale (0), bind_low_in_kill (required); controls
  CCV_MUT_FB_VIEW77, CCV_MUT_BIND_IN_KILL.
- NEXT: rau_ctx timing to 25: ifmc_q <- cst_q (ifmn OR of all decisions,
  dmd -> act), c1pbq 29.1, wanted_D 28.1, kill counters, stage-2 pick.
  No ngd.json until 25; budgets from WA. Then rau_admit dead_ca01h
  re-pipeline (27.3, cap 27.65), CG fixes (96 ungated ifm_q copies), parent rau.
- 12-13 sweep bookmarks: Conv 24, AR 513, OA 663, IS 217, TI 784, OI 576,
  CP 169, RA 214, RI 143, MA 550, MI 221, DI 272, WA 167, DA 144, WI 117,
  PI 50, SW 26, IN 37. Newest SWEEP-7 (in branch); SWEEP-8 next (carries
  IN's 76fbb8098, the CCV-L31 ratchet: then task #26). Nothing for WI;
  TI-792 FYI (stub barriers; kernel line after our cause-3 model, done).
  Sunday: no pings.
- 12-12 sweep bookmarks: Conv 24, AR 513, OA 648, IS 217, TI 775, OI 559,
  CP 169, RA 213, RI 138, MA 529, MI 215, DI 245, WA 161, DA 144, WI 112,
  PI 40, SW 25, IN 25. Newest SWEEP-7 (exception, source 4d27eadc, in
  branch). Answered re:IN-29 (112), re:TI-784 (111), re:WI-65 (20) (110).
  No pongs owed; next pings Friday.

## Older (WI tab rev 96)
- WA re:WI-65 (14) rev 159 (task 17 accepted functionally). TO DO, in order:
  (a) ifm_q: one registered vector, next = OR of each in-flight flop's next,
  (* keep *) copies per picker group; pkon off ifm. (b) freshness per
  candidate apart from pkon. (c) fbvc from a per-slot ACTIVE flop. Then
  re-time. adm_m 26.7 and kv 22.5 must come down IN rau_ctx (flop where the
  decision allows a cycle, or move logic sender side); target <=22 on every
  input from rau_kill/rau_admit; no budget file until 25 flop-flop.
  (2) fallback liveness assertion: pending fallback fires within a bound
  (cycles, derived from free + migration lengths) + mutant re-picking an
  exiting victim forever, caught. (3) OVERRULED: fallback first waiter =
  oldest ready waiter in JOIN order (when it began waiting), reservation
  follows head only when served/stops waiting; SLOT_ORDER still picks w/o a
  reservation. BEFORE landing, report to WA: storage (age vector or FIFO,
  flops+depth, tens of flops), starvation argument, pick_fresh excuse
  (stale only if head served/stopped waiting); control = mutant serving the
  youngest waiter, fails a bench join-order check. Model: CCV_RAU_TMP_JOIN
  variant gave 28063/33625/39165 (reverted; redo properly).
- WAITS ON TI (WA re:PI-19 rev 158, no answer asked): once TI lands
  CCV_RAU_MIG_MAX (arch, derive CCV_TIER1_WARPS; 1 at CONC=0), the model's
  mig_max (rau_core.cpp step 2) takes it instead of kTier1; the env knob
  CCV_RAU_MIG_MAX may only lower it (refuse a raise at start); rau_ctx's
  cap takes the same param; keep control rau-mig-over-cap as it is.
- NOW (WI tab rev 105): WA rev 147 ACCEPTED the two-cycle pick; stream's
  +12.4% vs D withdrawn as D's alignment (RAU tab prices vs n=0). Done: model
  CCV_RAU_PICK_STAGES=2 (1c800e015), control pick-no-hold caught by soak-pick
  (0 stale asserted; ad0619d26); occmo3_declined still reached on lnorm1 (75)
  under P2, stream 0 -> raise TI row to move check-kernel's stream occmo3 check
  to lnorm1 when defaults move. Answered re:WI-65 (12).
  TASK 17 FUNCTIONAL DONE (5f1040f07, pushed 58b999753; step 70 3d2d9cc60):
  rau_ctx.sv generated from dproto/base.sv by mkp.py steps 1-70 + mkd.py
  (D:now lines; README). Random + conc0 0 mismatches; 6 controls (fbkill now
  aimed: kills timed at the fallback threshold, bin fb_count_held_kill),
  CWIC_INDEX, PCA_LATE, NO_RESERVE, PICK_NO_HOLD, CAP_NO_DEMOTE all caught.
  Model (cea72770a): pick_stages>=2 -> fallback waiter oldest in free-slot
  order, exiting victim waits; single-stage reserved pick only at <2.
  FINDINGS FOR WA (not yet posted, row draft re:WI-65 (13)):
  (a) TIMING d69: flop-flop 30.9 (fbvc_D from cst_q 30.9; hpk_q->ifm->
  pkon->pick/stale/wants ~30.5; c1pbq 29.5); probes (dd69) put pick 30.7,
  stale 31.8, fbvc 33.0, fbe 24.0, pkon 18.8, ifm 12.9, act0/afr0 15.1. rf_ca02h
  out 13.2. Inputs > 12: adm_m 26.7, pt 23.7, kwait/kend 23.0, kv 22.5, the
  rm/pm/fm thr 22.0, dead 21.1, kph 21.0, dt 20.5 ... (scratchpad t69.out).
  (b) COST: free-slot waiter order (rev 137) costs contend under P2 +17.5/
  +28.3/+22.1% at TB 1000/1200/800 (g16 vs g15); join order restores g15
  (g17); keeping the count across a head change is worse (g18: 69 fallbacks,
  35750/43152/50752). Others unchanged. WA's call; RTL is free-slot today.
  NEXT: post (a)+(b)+semantic rulings to WA (+TI row occmo3->lnorm1); then
  timing work (precompute per-candidate freshness, decouple pkon from ifm,
  fbvc from a per-slot ACTIVE flop) -- only after WA answers on the order.
  IN-29: rau_admit declarations moved + its ratchet entries removed (744ffe897
  after merging SWEEP-7 4d27eadc); dead_ca01h re-pipeline (0.71: 27.6) open.
  Toolchain 0.71 built by tools/setup-toolchain.sh (log ~/ccv-logs/toolchain-071.log).
  Bookmarks: WA 147, WI 105.
- WA rev 142/143 (re:WI-65 (7),(8); verbatim $S/wa142-143.txt; bookmark WA 143):
  TAKE (ii): one-level static-priority grants over wants (FR>AC>PK on ooe_alloc;
  DT/FB>SF>AC>AD on syu_alloc; FN dir-1 > MG). Conditions: (a) model same in
  both hosts, bench 0 mismatches, list in (e); (b) assertion no two grants share
  a channel/exceed a count + mutant dropping one NOT; (c) lost-cycle bin
  (grant_lost), rerun (c)'s non-V-64 kernels + rev 140 spread with (ii), n=1,
  send+1; >1% on any kernel: report first; (d) still >25: the pre-approved
  apply->eligibility cycle (rev 142 (1): rerun at n=2, assert in-flight mask not
  cleared a cycle early), then 2-stage decision split, then module split.
  Kill inputs: budgets rau_kill out 3 + rau_ctx in 22 (WI writes both files;
  kin as the last AND of each want). adm_m: WI picks -> cwic computed in
  rau_admit as a field (rev 142 (2)); give a budget pair. Rev 142 (3): event reg
  doubles as in-flight mask; keep only read eligibility; clive/cfree not twice.
  Rev 142 (4): pick ~21 before sy slot, kill-end counts from km_q ahead, ocnt
  registered increment; each moved cycle listed in (e) for the model.
  DONE (local commits 65ba77da4, 9021460b8, 3379ef8fc on the branch, NOT
  PUSHED yet: push after cm128 ends, never beside it): model knobs
  GRANT_STATIC/DECISION_LAT/SEND_LAT, grantCheck assertion, control
  grant-drop-not caught by soak-grant; stale trigger on a pending free (model
  bug at n=1); rau_kill.ngd.json out 3. g13 (c) results: G1S1 == D1S1 on every
  kernel; grant_lost 0 except contend 50/47/47 (0 cycles); contend vs n=0 +6.2/
  +4.6/+2.1% (n=1 latency), stream -12%. cm128 G1S1 rerunning (setsid from a
  shell that exits; $S/g13b.sh; waiter task waits on the rc file).
  Prototype mkp.py steps 15-20 + mkp2.py (n=2): 31.5 at n=2 (from 35.3);
  kill inputs <= 20.2. Draft answer row $S/b4.txt (fill CM128 figures; post
  as "re:WI-65 (8)" to WA). Also raise a row to IN: bg-run.sh's job dies with
  its waiting task (TaskStop / 30-min/2-h limit kill the tree: the job is
  bg-run's child despite setsid; fix: double-fork). Cost two cm128 runs.
  NEXT after posting: remaining classes (kill-end popcount 2-stage if WA
  confirms kend >= kv+3; hd0; fbc; mig/unx; ocnt), then the D RTL for real
  (task 4) and the bench (task 17), incl. rev 142 (1)'s n=2 conditions
  (rerun at n=2; early-clear mutant) and the (e) list: kin as last AND (a
  killed lowest candidate loses its kind the cycle), AC's NOT on FR's kin-free
  want, kill-end counts now exact (removed from (e)).
- D TIMING PROTOTYPE (task 16): tools and log in sim/rau/rtl-wip/dproto (D-plan.md).
- LESSON: never stop (TaskStop) or let time out a task whose tree holds a
  long job; launch long jobs with `setsid nohup cmd & disown` from a
  foreground call, then wait on a file in a separate background task.
- WA rev 137 ruled D PROVISIONAL (rows written through; eligibility/candidates
  as flops; each kind reads flops + other kinds' in-flight masks; arbiters same
  cycle; every send from its event reg a cycle after its decision, credit at
  the decision; keep old_q matrix in SLOT_ORD age, drop the ready order; FSM
  recode off approved). Conditions: (a) cross-kind list -- posted rev 95,
  accepted (WA rev 138) but DT/FB vs MG/FN on capx/plok -> answered rev 96
  (re:WI-65 (4): option (2) both counts; PK's rok already ANDs the demote;
  assertions mig_rows/mig_cap/rsv_rows/place_sum/bind_has_place, mutants
  CCV_MUT_CAP_NO_DEMOTE (conc0, mig_cap) and CCV_MUT_NO_RESERVE (rsv_rows),
  model control rau-cap-no-demote; pushed 587c32a1e SCOPED PASS; WA notified).
  (b) measured check-ngd of rau_ctx under D (<=25, outputs from flops, credit
  wants within cr_src's 7), flop total itemized; fallback order: dmx/bfnd/bw1
  candidates as flops, then a cycle between demotion and pick, then split.
  Plan $S/D-plan.md (steps 1-8); worktree $S/dd (detached 966e57979 + the
  cap patch, now in main). (c) run decision +1 and send +1 (S1, cm32, cm128,
  atomkill, stream, contend): $S/g4c.sh -> $S/g4c (running 12-11; logs
  <k>-<cfg>.log, cfgs D1S1, S1, D1S1P2; baselines n=0 in $S/g4bout, $S/g4out;
  $S/g4tab.py needs a variant for these names). Worktree $S/dl holds the
  uncommitted DECISION_LAT and SEND_LAT knobs. (d) paired sends kept, PCA_LAG 2
  clean, PF-57/58 re-measured, fsel from the launch event reg. (e) clive from
  flops, no extra cycle. (c)+(d) POSTED rev 97 (re:WI-65 (3) b; tabulate
  `python3 $S/g4ctab.py $S/g4c`; PF-57 22/PF-58 12 at decision +1 from unit
  tests in $S/pfx). NEXT: RTL D in $S/dd + model D timing, then (b), (e), fsel.
- WA rev 140 (re:WI-65 (6)): (c),(d) accepted. For 2b, not blocking: stream+contend at TB 800/1000/1200 (or 3 seeds), n=0 vs D (with model D timing), mean and spread of delta; noise if mean within spread and 2%, else migrations/kernel and cycles/migration. Verbatim $S/wa140.txt. Bookmark WA 140.
- re:PI-14 (2) (WA rev 133) done: pca_mig <= 2 cycles after rcu_mig/fet_mig,
  asserted in sim/rau/rau_block.cpp (knob CCV_RAU_PCA_LAG; atomkill mlc TB1000:
  lag 2 clean, lag 3 caught) and rau_ctx rtl-wip (pca_mig_order; mutant
  CCV_MUT_PCA_LATE caught by it in run-rtl.sh). Model control's check-kernel
  line asked of TI. WI-65's restructure must keep this order.
- (done) WI-65 part 2 posted (WI tab rev 94, re:WI-65 G1 G3 G5 G6, WA notified 12-11).
  FSM fix pushed 966e57979 (cst_q 96 flops, total 3,511, flop-flop 79.2). WI proposed D with 1 cycle between decision kinds
  (sends from event regs). Probes: $S/g3/pd.sv (pick from flops: WA form 9.4,
  minord 16.2, full 17-24), $S/g3/mkd.py -> d.sv (V+elig registered: flop-flop
  56.1, ready times $S/g3/d.txt). G6: old_q 1024 vs tab's 166 ranked list;
  cst FSM recode +240 ($abc fsm oldstate) -> fsm_encoding none (Q2, verify in
  check-cg). Next under Q2: WI-66 fallbackCount, the FSM fix, CG fixes.
- (done) WI-65 part 1 posted (WI tab rev 92, re:WI-65 G2 G4 G6, WA notified). Was: part 2
  = G1 (recurrences with spec citations), G3 (cost D vs B; age pick from flops;
  why C's veto was ~40), G5 (each output under each option: source flop or copy,
  reader, credit-want deps), G6 rest (the 417 over 3,350; what A/D remove).
  Data: $S/g2/result.txt (probe ready times, flop-flop 81.4); G4 runs in
  $S/g4out (cm128) and $S/g4bout (small set with lat bins), tabulate with
  `python3 $S/g4tab.py <dir>`. Worktree $S/dl (uncommitted: DECISION_LAT knob in
  sim/rau, contend kernel.cfg, TI's d2c45fa65 gen-oracle, lat bins in RAUSTATS;
  generated files made there by the gen-*.py steps). Branch pushed at 7ee24a402
  (SCOPED PASS, 2026-12-11).
- WAITING on WA for WI-65 (rev 89, notice delivered): rau_ctx v2 is committed
  at 880252f19, then parked back in sim/rau/rtl-wip (no cg-units entry) to push;
  restore rtl/rau + $S/cg-units.with-ctx.json once it passes. check-ngd flop-flop 79.5 NGD (apply view 23-30 + decisions
  ~50), check-cg 3,767 flops / 138 gates, worst enable 31.7, row groups 68-69%
  DCGE, CG-5 from synthesis folding AND-OR selects into enables. Logs
  ~/ccv-logs/ngd-ctx.log, cg-ctx.log. Asked A/B/C (lean B: 3-stage decisions,
  model reads state 2 cycles old, measure cost in sim/rau first). Default: WI
  measures B in sim/rau. Bench green: 0 mismatches, 6 controls + mutant caught,
  conc0 passes, lint 0.
- SWEEP-4 merged and pushed (21660dd37, RESUMED SCOPED PASS). SWEEP-5 (SW rev 20,
  release f3e630e4, source 7c186691; WI left out on rtl/cg-waivers.json) merged
  clean on 2026-12-11. Weekly pings from IS and DI answered (2026-12-11).
- IN-18 done: daily task prompt replaced (trig_01XsWJno7bTUzH42yUUW3P2x, Daniel
  approved), handoff fixed; WI tab re:IN-18 rev 90 (+ follow-up row).
- Next row (WI-66): fallbackCount from the start-of-cycle order (model
  alignment), measured S1/cm32/cm128.
- WA ruled re:WI-62 (WA rev 125, RAU tab 174): X2 (reserve at end of t+2 from rau_ctx's adm_v capture, no adm_ld);
    rau_admit mask copy t+1,t+2 (+33 flops, cfree 13.1); per-row enable = own adm_v capture & own cfree[c];
    test kill-in-reserve + control dropping the copy's second cycle; CCV_RAU_ADMIT_JOIN default 1 (model and RTL);
    keep matrix; cwic at payload time (popcount path in rau_ctx check-ngd); RAU ~10,590 flops.
    ASK: name the 14th S1 cycle per kernel at the next WI row (first_launch still 1038 = 1027+11, so the extra cycle is past the launch: completion/exit side).
- restore $S/cg-units.with-ctx.json only with the restructure.
- TI-769 (TI rev 759): WI-40 landed d2c45fa65 (not yet in a SWEEP for us): CTAS x WARPS oracles, test/kernels-rau/widebar3 (model+mlc clean 53,795 cyc; demote off deadlocks), --break admit-per-warp. Open for WI: stub RAU multi-warp admission + WA-26 (4) multi-CTA keys (WI-40/118). Concurrent migration trips OOE V-64 (OI's). Acknowledge in next WI row; move widebar into test/kernels once stub admits.
- re:TI-771 (WA rev 126, PF-56): model default CCV_RAU_SLOT_ORDER=age (stub unchanged); report S1 cycles under age and launch in the landing row (expected no move; if moved, DA decides vs 0.2%). contend: age 36,862 vs launch 42,151.

## Register state
WI tab a6f35a42-72ad (WA made it; table ids: Opens m8yvbw8rqgz.663, Responses
m8yvbw8rqgz.725). Write rows: Claude_Docs update, ref node a6f35a42-72ad,
container project JApHYjaUESeq8tsGMGXMU5, engine prose, op insert target
blocks [table id] side end, source as blocks inline [row of cells of
paragraphs]. Opens columns: ID|Decision|Severity|Impl|Needs|Description;
Responses: Re|Date|Needs|Response. notice.py prints tab=None until the
roster merge lands: replace it with tab=a6f35a42-72ad.
Written at WI rev 8: WI-1 (TI: task 118 pieces), WI-2..WI-17 (WA, grilling
round 1, groups A-P; TI items A3 H3 I1 I16 J3 N1 P5), WI-18 (OA: sweep
minutes; answered OA 602, WA 47/WI 51/PI 55 on OA's ccr-9eb50716-lecnjf; closed
agreed, Needs none, WI rev 9). Notices sent to WA, TI, OA (delivered).
TI-698 applied: Needs on WI-2/9/10/11/15/17 now WA only (rev 10); WI-1
closed agreed/none (rev 11). WI-19 to TI: coverage bin names for kCoverBins
(rev 12, notice delivered). WA answered round 1 (WA tab c7e32865-f040 rev 62; digest in scratchpad
sim/rau/notes/wa-answers-1.md;
49 agreed, 72 rulings, 5 routed TI; corrections A2 A5 G4 G6 I4 O2 P5).
WI-2..WI-17 closed agreed/none (rev 13). WI-19 updated (+decline_kill,
+kill_host_stale; EV_RAU_ADMIT the only M0 event, WA N2), TI notified (rev 14).
WA's asks of WI: report run-finder (C7) and context-pick (C13) depths, pick
search cycle k; per-structure depths for Phase 2 (O1); log rau.mig_done_max
and rau.drain_wait; F7 proxy logged, not binned; asserts F4/A6/I1/H6;
CCV_P_W_DRAIN_WAIT = 2 bits until TI's param.
Grilling round 2 (validation; Daniel asked): WI-20 Q events (WA, TI),
WI-21 R lock-step (WA, TI), WI-22 S directed cases (WA), WI-23 T formal
(WA, AR, TI), WI-24 U neighbours' contracts as assumes (OA, MA, RA, AR, WA),
WI-25 V model interpretations (WA). WI rev 17; notices delivered to WA, TI,
AR, OA, MA, RA. Draft: scratchpad grill/wi-grill-2.md. Watch for answers.
OA 603 answered U1 (asks of RAU 1-5); WI answered in Responses (rev 18), and
the model's condition 1 now declines while pend_fault_/pend_mc_ (I6 gap) and
fails on a stale demote send -- scratchpad rau/ has it.
TI-699, RA 190, MA 373 answered (WI rev 19, Needs WA: rcu_mig in cond 6,
other ready-skipping restores, R4 reset-stage param). Model: ready_owed_ per
context (provisional restore owes MIU's ready; dropped before later readies;
unowed MIU ready fails), drain_wait <= CCV_MIU_KILL_QUIESCE + 2 hops.
stale-ready test rebuilt on the provisional race. Bookmarks: OA 603, TI 696,
RA 190, MA 374, AR 488.
AR 486 answered (WI rev 20, Needs AR: SYU ready in flight past op 3). Model:
gapped-beats test (26 tests), ASID change with a grid live/staging fails.
Formal plan settled: reduced params as bench module params (unit file), bind
file rcu_q53_chk style ($assertoff), RAU alone under assumes, PDR-direct
(TI's flow/budget), state+valid reset, payloads free.
AR 488: op 3 needs SYU's ready latched -> provisional restore only for a warp
with ready_syu and without ready_miu (model changed, rev 21, Needs WA confirm).
WA rev 65 answered all of round 2 (digest: sim/rau/notes/wa-answers-2.md). Taken at WI rev 22 (Needs WA, MA: TI-700
has two answers, MA 374 vs WA option 2). Model: kKillRaceWindow 8 +
killed_until_, miu_strays knob (on until MI-95), watchdog compares before
counting, fault deferred to fault_now_ (dropped under a same-cycle mc), V3
no-broadcast kill keeps the search, cond-6 rcu_mig-alone assert, 8 new bins.
Tests: 28 (gapped-beats, kill-race, kill-edges new), controls 25.
Owed later: events row (WA's 7) to TI at Phase 3; WI-19 bin list grows by
the 8 bins; PF-57/58 max stats; Q6 counter/fault-id compare; T2 corrected
properties in the bind file.
WA 67/68, MA-63/378, TI-703 taken (WI rev 23): provisional restore only at
ready_owed_ 0 (>1 fails); post-kill MIU ready drops + fails unless miu_strays
(bin ready_after_kill_ack must read 0); kill-race test negative. After TI's
change: kFindCycle/kSearchCycles -> CCV_P_RAU_FIND_CYCLE/_SEARCH_LEN.
WA 69 (WI rev 24): ready_after_kill_ack its own bin (not ready_stale), must
read 0; its control (responder acking without MIU's floor) is check-rau-rand's.
MA 380 (WI rev 25, Needs TI): miu_strays on -> unowed MIU ready into bin
ready_unowed_stopgap (not ready_stale); off -> fail. Run-level excess check
(1 on predkill) is TI's kernel check. Knob off once OA 588/MI fix lands.
Edit a cell: replace target blocks [the cell's paragraph id] with ifHash (its h)
+ ifRev (the read's rev), with {as:markdown, from:{kind:inline, content}}. Draft source:
scratchpad grill/wi-grill-1.md.

