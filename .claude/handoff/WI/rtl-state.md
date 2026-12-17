# WI RTL in flight (tier 2; moved word for word from WI.md)

## RTL in flight (most urgent)
- rau_ctx steps 121-122 (PF-63/64, task #28). mkp.py step 121: ports wt
  (waiting), twv/tww (CRU wake), mwv/mww (MIU wake), out dclr_ca02h
  (rau_dcu_clr, registered dclr_q, a beat in the free's send cycle); wakes
  ORed into hty_q per bit with the kill per bit; tgwk (wake with the
  trigger, ids compared); trigger flops tk4_q/tpk_q/tgwk_q loaded each stc;
  twnc decline after tc0r; hdmw_q sets rs on a woken demote; htr_q/htm_q
  take their kill per bit (mrw 4.5, mdw 4.5); build.sh dead Shannon on dcsp.
  Step 122: tgo_q, the trigger warp one-hot (tgo_onehot assertion), removed
  the tgw decode (fbr_q 25.3 -> gone). Gate 24.2 map -r (map 27.2). Over
  budget, in WI-79: pt 20.3, bb_u_sy 18.5, bb_u_dm 17.5, bb_u_ao 15.1.
  Mutants: WAIT_NO_COMP, P_ON_WAIT_OFF, WAKE_OR_DROP, WOKEN_LOST,
  DCU_CLR_LATE, DCU_CLR_SKIP_KILL.
- rau_ctx timing (task #23), step 119: mcw Shannon-expanded on fbvok
  (build.sh; shannon.py takes SHANNON_TAG=v for a _v1/_v0 infix beside tad's
  _w1/_w0). Gate NGD-1 24.9 (map -r), map 28.6 -> 26.7, dch -f; map -r
  24.3. apend leaves the top; top now bb_u_sy_want 24.9 (esyv_q <= sy_w):
  its late input is dmd's timer side (dmdt: tgw, cprv_v_D, crst_v_D, pt,
  credits; ~20.2), not fbvok. Tried, no gain: sy_w on tad and fbvok too
  (step 120, 24.9, dch -f 26.1; reverted). Next: dmdt's own cone, else
  WA's registered demote (re:WI-75 (2): cost in wait-demote bins first).
- rau_ctx timing (task #23), steps 115-116 (d676d14fb): gate NGD-1 24.9
  (map -r; map 28.6). The act bit of ifv_q and hac_q (act1) hold act less
  dmd; readers take ifv = {.., ifv_q[2] & !ifv_q[0], ..} and
  hacm = hac_q & ~hacd_q (hacd_q: dmd's own flop, no reset, beside hac_q).
  The fbbad -> dmd -> act paths leave the top list; top now apend 24.9
  (apq_q <= .. & !mcw, mcw has !dmd), ao_want 24.2, dcq 24.0, fbr_q and
  c1pbq 23.9. Tried, worse: mkp-tried117.py (apq split the same way:
  bb_u_sy_want 25.2 map -r, 25.0 dch -f; map -r). dmd (t1h -> fbbad 13.2
  -> fbvok -> fbon2 -> ~20) is the common late term; each path ending on
  it surfaces in turn under ABC's noise.
- rau_ctx timing (task #23), step 113 (c4f9d2aaa): judge with time2.py
  (both gate mappings). map 27.7, map -r 24.9, "dch -f; map -r" 24.6.
  Daniel (2026-12-16): a pass is allowed if one setting meets the rule
  consistently; today's settings are map and map -r. The gate's NGD-1
  reads map only: WI-72 (IN, rev 132) asks IN whether NGD-1 takes either.
  Sweep over 6 steps: map -r <= map on every step, range 1.2 vs 2.1.
  113: fbbad's fps term reduced through t1h_q[u], the event flops after
  (assertions t1h_oh, fbbad_fps). Tried and kept aside: mkp-tried113-114.py
  (the same for tad: fbr_q 26.1 under map -r; 114 dmdf tad-last: nothing).
  map -r top at 113: ifv_q[2] (act; ifv_q packs {mgr,bfnd,hpkd,act,afr,dmd})
  24.9 (t1h -> fbbad 13.2 -> fbvok -> fbon2 17.9 -> dmdk 20.2 -> act 23.2 ->
  reset NOR), apend 24.7, c1pbq 24.3, fbr_q 24.0. Margin is thin: next, the
  fbbad -> dmdk -> act chain.
- rau_ctx timing (task #23), steps 108-112 (worktree commits on top of
  2ac4d2fc9, gated with the next push): flop-flop 26.0-26.5 by run (the
  noise), each step's target out of the top list. 108: icap = (tgv|fbpot)
  ? icpt : capn (hpk_q 25.9 -> 24.7). 109: hpkd Shannon on pkon and wpnd,
  reusing pick's copies (ifv_q[3], hpkd, out; 109's commit message
  called it ifv_q[2], which is act). 110: tad as |(tgsd & isa & ~fps)
  & !tgif (esk_q[2] 26.7 -> 25.5). 112: bfnd = |(bw1 & ~kin) (fm_want out).
  Tried, worse: mkp-tried111.py (low32 flat, fm_want 27.5).
  Top at 112: esk_q[2] 26.5 (tgw; the tad fanout to the Shannon muxes),
  lpl_q[2] 25.9 (ifv[4]: cbpx = cbp & ~imbd, low32, & kin; the same bfnd
  cone as fm_want), c1pbq 25.3, ifi_q[11] 25.2. Ideas not tried: tad's
  fanout split (a keep copy per Shannon group); bfnd with the in-flight
  bind's decode off the prefix (lowest and second-lowest of cbp & ~ifk).
  The noise now exceeds the margin: a multi-seed timing would judge 25.
- rau_ctx timing (task #23), at 85b1057c0 (steps 98-105): flop-flop 25.9
  under Yosys 0.71 (was 28.0 at a17b9aec6). ABC noise is about +-3 a step,
  so judge a step by whether its target path leaves the top list.
  Pipeline (build.sh): mkp.py (steps 1-105) -> mkd.py (D view) ->
  split-decl-init -> shannon.py (pick on pkon, then pick_w1 on wpnd; dcsp,
  act1, eskn on tad) -> hoist.py. shannon.py copies an output's cone with a
  var tied to 1/0 and muxes it last; logic-equivalent.
  fps (step 98) is an ACTIVE context's free-pending bit from rows and takes;
  fps_rows asserts fps == fpn for every ACTIVE context with nothing in flight
  (live: dropping cfp_q fires it at cycle 255). Its migrate-take term is
  never exercised (no migrate take meets such a context in the bench).
  fbw is held one-hot (fbwh_q, step 102; ctx_tb checks the set bit's index).
  Top now: hpk_q 25.9 (bb_u_dm_want), esdm_q 25.9 (tgw), bb_u_fm_want 25.5
  (ifv), ifv_q[2] 25.2 (etdr), c1pbq 25.1 (ifi), wanted_D 24.8.
  Inputs over 12: kph 23.2, kwait/kend 20.4, pt 20.0, kkind 19.9, kv 19.2,
  adm_s 18.8 (WA budgets these at the move). Output rf 13.6.
  Dropped: mkp-tried98.py (select-first view), mkp-tried106-107.py (sdm and
  ifv's next on tad: 27.2, 28.7).
  Time: `PATH=$PWD/tools/shim:$PATH python3 sim/rau/rtl-wip/dproto/time.py
  sim/rau/rtl-wip/rau_ctx.sv build/dproto`; trace.py / trace2.py as before.
- rau_ctx (task #4): design note sim/rau/notes/ctx-design.md. WA ruled
  re:WI-61 (WA tab c7e32865-f040 rev 124): Q2 msel from rau_admit, Q3(b)
  frees at kend's end (kend's cycle a kill), Q4 CSR 0x24 into RTL+model,
  Q5 ctaid from sctaid -- all DONE locally at b81e55c79 (model: ctxKill/
  endKillFree, kend-unmasked; bringup knob, test, ignore-bringup; bench
  nobu; conc0 build at PLACES=4 for decline_place). OPEN: Q1 (adm_ld vs
  reservation at t+2), Q3(a), Q6 -- answer X1-X5 with numbers:
  X1 ctx-table DCGE with adm_ld (narrow by adm_ld & own cfree per row);
  X2 depth of rau_admit's second mask term on cfree (C7: in 10 + 11.6 now);
  X3 S1/cm128/cm32 deltas: $S/x3.sh -> $S/x3 (stub/base/j0/j1/j2 via
  CCV_RAU_ADMIT_JOIN; base binary built in worktree $S/x3base; rerun the
  base runs that hit rc 127); X4 stamps vs matrix; X5 ctx table by field
  (928 + rdy 32) and payload flops (boundary flops, no stall).
  MEASURED, row drafted in $S/wi62.txt (WI-62, fill cm128 then write+notify
  WA): X2 cfree 11.6->13.1 (+33 flops, $S/x2-ngd.{base,var}.log); X3 S1
  stub/base/j0/j1/j2 15570/15710/15710/15710/15720, j2 +1/kernel
  (first_launch only), no bin change; cm128 rerun serially
  ($S/x3cm128.sh, order j1 j0 base stub).
  Measuring: cg-units.json has rau_ctx (UNCOMMITTED; gate goes red until
  budgets/restructure) -> $S/ctx-ngd.log, $S/ctx-cg.log. Yosys parse
  needs: no return in functions, no int'() casts, no localparam arrays
  ($S/yr.sh checks a parse).
  First cut measured (b81e55c79+): 3,436 flops, flop-flop 1,223 NGD (the
  procedural cycle chained; 1,045 without fanout), widest net 1,382 loads;
  CG: 1,017 flops in 48 gates, the rest ungated (counters, per-context
  bits, places). Logs $S/ctx-ngd.first.log, $S/ctx-cg.first.log. The
  restructure (registered picks, per-row enables, split stages) is the
  main work after X1-X5.
- rau_admit PUSHED at 5b67bfdaf (SCOPED PASS, 2026-12-06): WI-59/60 fixes,
  waivers per re:WI-59 (rev 122) and re:WI-60 (rev 123; nolo high-only 26).
  Local policy check: `python3 $S/cgpol.py [waivers.json]` (PATH with
  tools/shim) reproduces the gate's rau_admit budget/waivers exactly; keep
  it counting every finding (WA). If a waived gate moves >5 points with no
  RTL change, raise a row for IN on cg scenario length/seeds (re:WI-59).
- re:TI-767 (rev 84): spmlast hold 30 accepted.
- NEXT: rau_ctx (task #4), then the parent rau (task #5).
- 12-11 sweep bookmarks: Conv 24, AR 508, OA 634, IS 216, TI 766, OI 545,
  CP 169, RA 213, RI 136, MA 500, MI 206, DI 223, WA 136, DA 142, WI 93,
  PI 28, SW 20, IN 18. Newest SWEEP-5 (source 7c186691, in branch).
  Friday pings sent 12-11 to AR OA IS TI OI CP RA RI MA RH MI DI WA PI SW;
  check their pongs at the next sweep. Answered pongs to AR OA TI OI CP RA
  RI MA DI (and IS, DI earlier). WA rev 134: restores stay under the
  pca_mig check ("every migration"); no TI reply yet on the check-kernel line.
- (old) 12-06 sweep bookmarks: Conv 24, AR 507, OA 620, IS 212, TI 757, OI 525,
  CP 167, RA 210, RI 129, MA 477, MI 186, DI 212, WA 121, DA 141, WA 123, WI 84,
  PI 22, SW 17, IN 8 (IN tab a6dde2ca-33a6). No new SWEEP past SWEEP-3.
  WI-58/OI-327: rerun predkill (CCV_RAU_MIU_STRAYS=0) and widebar once
  47433bec is in a SWEEP. TI-764: gate/flow requests go to IN.
- rau_admit at b8908be92 (local, unpushed): WA re:WI-55 done. Drain a
  cycle late (dr1); a drained-to-FREE slot joins the pick a cycle later
  (dfq; sim/rau and bench `fresh`); spf as two registered candidates +
  succ bit (sps). NGD clean (23.5/13.6); worst enable 8.0 (syg, at limit);
  run-rtl, check-skel, check-kernel PASS; allowance 57/58. Answered as
  WI-56 (WI tab rev 79, WA notified): R7 dropped (+2 costs 12.6%/2.5%);
  asks waivers for exh 69/72, nolo 30/30, admo 74 medium, beside the granted
  cf1/gc 62/39, fbo 24/31, cne 47 med, fsb/fsl 62 med, slot row 0 68/72.
  Next: on WA's answer write rtl/cg-waivers.json (owner WI, floor 2 under,
  why citing re:WI-55/56), rerun $S/unitchk.sh, gate-push, gate-wait.
  admit_tb --r7 N is the R7 bench (model alone for N > 0).
  WI-57 (rev 80): high cg scenario lifetimes 60 (activity order); high now
  cf1/gc 49, fbo 47, cne 70, fsb/fsl 71, nolo 29 (c4652071e).
- Pushed at 8249b797a (SCOPED PASS): rau_kill (WI-49 budgets), rau_intake
  (CG-1 fix, acc_ld lead WI-51, nb_q+ald_q one 9-flop gate on gvc),
  SWEEP-2 and SWEEP-3 (aee89824) merges; cg-waivers.json kept ours (superset).
- rau_admit: local commits 970695f15..ca4123d11 (NOT pushed: CG unit
  check red; cg-units.json names it). WA's R1-R7 (re:WI-53) built except
  R7 (entry copies to intake, needs R2/R7 measures). Answered as WI-54
  (rev 77, WA notified). Unit now: 2,831 flops; check-ngd clean
  (flop-flop 23.6, in-flop 13.7). CG: 31 CG-3 groups (cf1/fbo, exh/nolo,
  slvo/zpd, bf, fct/frm, hs/in, syg, cne/fsb, sct, adm payload), CG-4 32,
  CG-1 27, CG-2 syg enable 8.2-8.4. WI-54 (3) asks WA to rule which
  events may move a cycle / waivers. WI's own: CG scenarios have high
  input activity < medium (admit_tb cg stimulus; quiet spells and aimed
  pushes already off under cgm).
  Release late (R4): the bench model applies the syu release a cycle
  later (relp); sim/rau must follow.
  Trace a path: DEFARR=-100 MAPF=map.blif TRACE=<flop q> python3
  $S/tools/ngdpaths.py rau_admit N (tool reads ~0.9 under check-ngd).
  Synthesis merges equal registers: (* keep *) on BOTH copies.
- WA rulings to answer in WI tab (WA notified after): WI-50 (b) Qb1 (kmay,
  abkreq, abft, abue caught), Qb2/Qb3 (measure); WI-51 L1-L3 (asserts
  intake_ld_before_v/admit_ld_before_v, nolead/phantom caught, acc_ld out
  0.0 from a flop); WI-52 ruled as proposed (RAU rev 168): K1 = removals
  admit doesn't originate (cfg kill_req: start hold !kqc + kabort, control
  kreqstart; fault/mc clear: !kfc in start; dead blocks start), with G5.
- Also answer: SW's SWEEP-3 row (merged aee89824, waivers ours superset);
  OI-327/325 (merge OI 47433bec, recheck predkill); RI-100 (demote coverage).
- Model: align sim/rau to WI-50 (b) abort and WI-52 start hold.
- Then rau_ctx, then parent rau.
- Measure one unit: export PATH="$PWD/tools/shim:$PATH" CCV_JOBS=2;
  check-cg.py/check-ngd.py --unit U (module budget line only in the gate).
  A kept copy needs (* keep *) on BOTH registers. Lint misparses 1'b0 in
  concatenations/calls: use '0 or casts.

