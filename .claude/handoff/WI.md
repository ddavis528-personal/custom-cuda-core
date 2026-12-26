# WI handoff (RAU implementation)

Session session_01QPk2jzTVJ6n7VNnoinY5Md ("WI RAU block implementation"). Branch `ccr-5f99894c-6m6fgl` in both repos. Brief: docs/rau-impl.md (WA).
Started by Daniel 2026-12-01. Session home installed (Daniel approved).
No daily task: trig_01XsWJno7bTUzH42yUUW3P2x deleted 2026-12-15 (IN-38, Daniel
approved). Wake only on notices or Daniel.

## Every turn (full rules: WI/rules.md, read it before pushing or merging)
- Push only via `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-5f99894c-6m6fgl tools/gate-push.sh`,
  then `tools/gate-wait.sh` in the background (timeout 7200000). Never ungated.
- Never edit a tree a gate or run-rtl.sh uses (worktrees). Nothing heavy
  beside a gate; formal under `ulimit -v 9000000`.
- Own sim/rau/, test/rau/, rtl/rau/, the WI tab only. Rows: TI (schema,
  params, stubs), IN (gate, lint, formal flow, ratchets), WA (architecture,
  budgets). Never pick an NGD budget. No dates on tasks.
- Merge only a SWEEP-n source commit, or a peer's pushed branch that bears
  on WI's work, with a merge commit. Newest: SWEEP-12 a1c70b703; TI's
  430a88182 (ccr-183cc441-doowtf, TI-880/883/884/887 with WI-87's patch).
- WI-97 (WI tab rev 159; WA+TI notified): credit_form REG for RAU's ten
  sending ends (parent's REG vs REG_LATE). WI-96 GRANTED (WA rev 222):
  cclr_v budgets 0.0 applied (c6471ed34); waivers_ctx.py writes cco's CG-5.
  The re:WI-95 grill answer is the next row, WI-98.
- WI-98 (WI tab rev 160, WA notified): re:WI-95 answered. Step 171 worse
  (time2 25.1 -> 27.2; kept hacd copy 26.5), reverted ebf64e835; (a) costs 0
  cycles at delay 1-3. Waiting on WA: (a) registered decision + gap mask +
  fb_gap_held, or step 170 + fbvok copies. Then the rau_ctx move.
- TI-928 (TI rev 915): WI-97 landed (links.json credit_form REG, all ten
  RAU AVAIL now "REG") and SW-16's lockstep fix, both in 07f555c36, merged
  into w2 (03e41d41d); acknowledge in WI-98's batch. TI bookmark 915.
- SW-16 (SW rev 46, Needs TI+RI, not WI): SWEEP-14 skipped our branch for
  TI's MIU-model flip 024b0215a (run-lockstep atomkill_at1554 kpick-drop
  control dead). When TI/RI land the fix, merge it; our ececd059d gate may go
  red on the same control.
- WA re:WI-117 (WA rev 252, bookmark WA 252) RULED, do before push:
  (1a) drop+refund accepted; answer: (i) count <= DEPTH when refund meets
  return (assertion + double-count mutant); (ii) receiver never sees a
  dropped valid; (iii) MIG_IN_KILL covers go in kill_valid's own cycle?;
  (iv) 2-cycle credit hole never starves the forced trio? (1b) arrival
  budgets kph/kv/kwait/ue in rau_admit.ngd.json, matching required budgets
  on rau_kill outputs; report drivers' depths. (3a) pf_q own enable; reset
  copies into RST-1 chain; gate stc/sendc on valids or hold in allowance;
  waive only the rest. (3b) slr row 0 floor 64; why did row 0 drop? (3c)
  fsel floors high 64 medium 68; can it gate only on restore picks?
- NOW: origin ccr-5f99894c-6m6fgl = b1631fb20 (RESUMED SCOPED PASS). It carries the cid_q cut
  (503c08818), the per-slot head load enable (7e8b2f3b0, form C), u_ao THR_OUT (a6435c1f9; the
  gate on 7e8b2f3b0 found u_ao.thr_q at 25.5 via aocr_q) and PI-38 (7f4f5f253 model at: from the
  first launch; 0ab58d26b RI's atomkill lines, RI-138 grant). WI tab rev 201, next WI-140:
  WI-138 (PI-38 answer), WI-139 (WA rev 279 answer; a2 waits (b)); WA, PI, RI notified.
  Bookmarks: WA 279, IN 137, TI 991 (TI-991 FYI: kill_tb reads kRauKillLimit on TI's branch,
  arrives by sweep), RA 257, RI 190, PI 107, OI 666, OA 733, SW 60.
  NEXT: re-measure without a2 on b1631fb20 and commit + gate: counter-4 split, scp/scs waiver,
  crl variant A (budget 3.3 + <=1, fanout, crd_led, CCV_MUT_CRL_NOFREE); measured in t11 on a2.
  Disk: the 2026-12-25 resume needed ccache -C to pass the preflight (wk/build ~18 GB).
  Older state below.
  - WA-42 BUILT in w2 (unverified): merged TI 6e51ee6dd (kill_warp_mask_syu, WI-122 kernel.h
    bins), rau_kill NMC 3 + kmask_s_ca02h required 0, parent wired, kill_tb check. TODO after
    the t10/t11 agents: run-rtl.sh + check-cg/ngd rau_kill in w2, then gate-push w2.
  - PUSHED 213b4419e (gate on c9ae173f0 passed). It carries WA-42, the drain work and its fix, model
    A' + B2d, TI's pin, the lockstep re-pin and SWEEP 3bed903cf. WI-136 (rev 198) tells WA that
    WA-42 closes; WA, TI and RI are notified.
  - WA rev 279 re:WI-137 RULED: no a2 budget (25 on the netlist as built). Take (a): cut the
    t1h trunk, then land a2 with wsfr/wsf. BEFORE the RTL, a row answering: (i) does the cut add
    a cycle to any sy/ao decision or change an RAU-tab stage row; (ii) flops added, in which >=8
    enable groups (allowance 1.1 left, bit 0 takes 1); (iii) worst flop-flop, cut and cut+a2,
    under map AND map -r; (iv) eaov_q path at base and at 25.2, net by net; (v) cost of the
    1-cycle activate wait on S1, cm32, cm128. If cut+a2 > 24.5, a2 waits (b).
    crl variant A accepted: rau_ctx.ngd.json output budget for crl = 3.3 + <=1, state its
    fanout; keep crd_led + CCV_MUT_CRL_NOFREE. Counter-4 split and scp/scs waiver accepted.
    WA bookmark 279.
  - WI-137 (rev 199, WA notified): a2 measures 25.2 on 213b4419e (base 24.9; a2 alone 25.5).
    The fix that gets it to 25.2: the activate is blocked by wsfr (a free wanted). Saved in
    scratch at tA2-a2v2w-keep.diff (with keep on sylt/wsfr, no effect). eaov_q goes from 24.2
    to 25.2 on an unchanged cone, so it is synthesis noise. Asked WA for a ruling, and to rule
    on crl variant A (logic over own flops) vs B (crl_q). Meanwhile: option (a), cut the
    t1h picker trunk (t1h_q to ~18.5 before the decision) in tA2. t11 holds the counter
    split, the crl variant A and the scp waiver (uncommitted).
  - NEXT (was): the RTL commit in t11, on 213b4419e (WA rev 277 (ii)-(iii)): a2v2 ($S/t11-proto-a2v2.diff),
    counter 4 on a run bit from its own flop (else module waivers citing re:WI-133), crl from a
    rau_ctx flop, and led-by-crl as an assertion with its mutant. Then cm128 on the model at 9 GB. Disk was short: cleared old $S/b114,b117,wkb,
    bctx and trees' build/; ccache capped 8G.
  - w2 97c8fd12f: merged 449f75771 + TI's b3c59e987 (pin 1460, TI-968). Gate this after the
    running gate (ee38b2a7f) finishes.
  - MODEL COMMIT 449f75771 in t10 (A' + B2d default, 13 checks retuned, new b2d-pairing test,
    clr check): S1 15,629, cm32 1,858,318, run-tests + --controls pass. NOT pushable: check-kernel
    host pin kill-cmpl at=2090 misses -> WI-134 (rev 196) to TI to move it (scan $S/t10dbg/kc.txt).
    cm128 not measured (bad_alloc at 6 GB; rerun at 9 GB). Merge TI's pin commit, then gate.
  - WA rev 277 re:WI-133 RULED: A' accepted (S1 +54). a2 stands (12 late-op flops stay); try
    counter 4 gated on a run bit from its own flop within NGD, else counter 4 + scp/scs granted as
    module waivers citing re:WI-133 + rates (block residue, DA 218). crl acked: from a flop in
    rau_ctx; make ctx_tb's led-by-crl an assertion + mutant. aov/fet_launch/r3/row write keep
    cycles. Model -> B2d, retune 13 (agent in t10 now). WA-42 closes when 9e13678ad passes its gate:
    say so in next row. NEXT after gate: RTL commit a2v2 ($S/t11-proto-a2v2.diff) + counter-4 run
    bit + crl assertion/mutant (+ waivers if needed), in t11.
  - WI-133 POSTED (rev 195, WA notified): asks (i) accept A' S1 +54 w/ per-cycle reasons, (ii) a2v2's
    2 CG floors, (iii) ack crl, (iv) aov kill-drop (optional). Model v3 $S/t10-model-v3.diff (A'
    default, clr check in rau_block.cpp; TODO move pairing B2 -> B2d to match RTL a2; 13 rau-test
    checks in 7 tests to retune after WA accepts).
  - DONE in w2 (unverified by gate): WA-42 run-rtl all PASS (93); merged TI bc8a956ba (TI-967);
    dl_cr/dl_sl dropped, parent ties the drain credit/stall. Cherry-picked t11 51ed4a260 as 9e13678ad (drain
    capture gone, dpr_q enable, new crl lead ctx->admit, assertion admit_drain_gated, mutant
    CCV_MUT_DRAIN_NOLEAD). NEXT: gate-push w2 once the t10 model agent finishes (memory).
  - t11 results for WI-133: a2v2 cut syvo_q D = eskn[2]|eskn[0]|sylt: -r 25.0, default 28.9 (base
    default already 27.4), CG 2 waiver floors (cnt4 40%, scp/scs med 71%); +12 = late-op payload
    hold. aov: 28.0/24.8, CG short 0.2 flop; stage only for the kill drop (WA to rule); fet_launch
    keeps (intake payload). r3 = zpd_q/rdy_q pending flop: NGD-3/5 34.7, keeps. d2: adm_m 29.5,
    39 CG-3, fails. ifm_same@195: REAL hazard (ordm rows load end of admc cycle, bypass reads 0).
    Diffs $S/t11-proto-{a2v2,aov,r3,d2,d2-bypass}.diff.
  - WA rev 276 re:WI-132: (1) a2 ruled only at 25 both settings + CG clean; where's the cut, what
    are +12 flops. (2) admit drain capture GOES, fix st_en/nol_en, push CG clean. (3) proto aov send
    stage + third retire stage alone. (4) explain ifm_same@195, try rows on admc_q + had in D.
    (5) add clear-follows-ooe_alloc check. Agents: RTL t11 (commit for (2), $S/t11-proto-{a2v2,aov,
    r3,d2}.diff), model t10 ($S/t10-model-v3.diff). Then WI-133.
  - WI-132 POSTED (rev 194, WA notified): answers rev 273. Asks WA: (1) a2 pairing (syu waits),
    needs one more cut; (2) rau_admit retire stage goes (proto $S/t11-proto-r-dr1.diff, fix 2 CG-5
    st_en/nol_en); (3) per-cycle reasons for S1 +54. Model v2 $S/t10-model-v2.diff (13 rau-test
    fails to retune). TODO: model check that dcu_clr never precedes the free's ooe_alloc.
  - WA rev 273 re:WI-131 (not yet accepted): (a) syu ops 2/3 keep pair cycle (tab inv (f),
    WI-6 (6)); price pair-moves vs syu-waits; op 0 may lead. (b) join 2 stands, WI-62 recorded
    wrong. (c) bypass ADOPTED, price it. (d) is aev_q<=admc_q row write needed? (e) per
    free/retire stage NGD, which can go; S1 < 0.2% or a reason per cycle. Agents: model pricing
    in t10 ($S/t10-model-v2.diff), RTL protos in t11 ($S/t11-proto-*.diff). Then WI-132.
  - WI-131 (rev 193; WA): answers (1)-(4) + asks syu_alloc op order; cm128 TB4 2,336,827->834
    (+7). Waits on WA's launch/free ruling, then: model kill fix (TI-963), model/bench to the
    ruled table, gate-push w2 (e398ed9c0 + handoffs).
  - cr_src flop fix CHERRY-PICKED in w2 (e398ed9c0, from t11 bddd6ee91; unpushed): syvo_q/mcvo_q
    kept valid copies, payload from pdq_u_sy/mc; ctx flops 5518->5195, take 109->100 of 103.9,
    ff 24.9; run-rtl PASS, 85 mutants caught (P_ON_WAIT_OFF text moved). ASK WA: every syu_alloc
    op moved (op 0/2/3 now a cycle ahead of their paired ooe sends). Q2 bypass ($S/t11-bypass.diff):
    -1 launch cycle, bypass 22.4/20.5 NGD, endpoint +0.9 max; model/bench not realigned.
  - re:WI-130 Q1/Q3/Q4 DONE (t10 agent): admc +1 is WI-62's own (WI-62 priced join 1 = one early;
    join 2 was +1/kernel); row write +1 (880252f19, no approving row found); 2nd pick +1 (WA rev
    147); event flop +1 (WA rev 137/140/144). Free/retire stages: tab silent except dcu_clr with
    the free. Model on RTL table ($S/t10-model-rtl-timing.diff): S1 +74 (+0.47%, TB4 15,575->
    15,649), cm32 +7; cm128 rerun (b2akngtbe, $S/t10-cm128.sh, logs *-l4b.log). rau-test 15
    pinned-timing checks would need updating. Q2 (bypass NGD) + cr_src fix: agent in t11.
  - TI-963 (TI rev 950): hosts add no stage; the extra kill cycle is RAU's model (startPending's
    startKill runs after decideKill; rau_core.cpp ~422/520/2188). WI fixes the MODEL to the RTL
    (kill_valid at take+1) after the t10 agent's model work returns (same files).
  - WA rev 271 re:WI-130: RAU TAB is the reference (where silent, the model). miu_cta/syu_alloc
    the cycle after the search (ADMIT_LAT 10): drop the cr_src flop (agent in t11: Task A fix,
    Task B pick-bypass NGD). Before ruling launch/free WA asks (1) which of the 4 launch stages
    came after WI-62 and which row approved each, (2) bypass NGD, (3) spec stage for free
    +2/+3, (4) S1/cm32/cm128 with model on RTL table (agent in t10). (C) kill: RTL right,
    model aligns unless TI (b) says otherwise. Answer as WI-131.
  - WI-130 (rev 192; WA, TI): svh diagnostic (t9; $S/t9-diag/*.diff, uncommitted drain-credit
    patch in t9 rau_admit): admission +1 (u_mc/u_sy cr_src flop after mcv_q/esyv_q) and +4
    (ooe_alloc/fet_launch), free +2/+3, kill_valid RTL 1 early vs model. Asked WA (a) timing
    reference (WI proposes RTL's; then align model, re-price S1), TI (b) kill_valid convention.
    WI's own: build the parent per config (EVICT/CONCURRENT/MIG_MAX) in svh.py; contend untraced.
  - WA rev 269 (AR 597 (2)): drain valid-on-change, no credit; WI-129 (rev 191, TI): RTL/model
    already capture on valid; drop dl_cr/dl_sl + parent wiring when TI names the commit.
  - TI-962: correction - TI builds a level attribute for miu_rau_drain (no credit, no stall
    at either end). When it lands: rau_admit drops dl_cr/dl_sl ports, parent unwires them.
  - TI-961 (TI rev 948): reset unbalanced, Q-37 unbuilt, TI proposes CCV_RST_LAT (IN/AR);
    drain to be credit-free as fixed_latency on MA consent. Until both land, svh runs need
    --rst0 + drain mask (diagnostic only; never a pass).
  - WA rev 268 (re:WI-128): drain a credit-free level (TI schema form, else 1 credit flop in
    rau_admit); reset: WA prefers the SV top release every block at the deepest RTL depth. Wait TI.
  - TI-960 (TI rev 947): cr_src/clk can't be cut (CG-5, RST-1); csr_hdr ~5 maybe (one gate);
    ~17 residue. WA rev 267: block waiver for the residue on 14bbad6f0 after the 11 + TI's hdr
    gate, TI's per-flop reasons, WA signs; floors to Daniel. NB IN-155: no block-overage
    mechanism exists (a Daniel rule change) - the residue waiver needs DA's ruling first.
  - WA rev 266 (re:WI-127): split kept, no measurement; WA signs all 11 (DA 218, WA-33). WRITE
    the 11 reset-stage waivers as soon as IN's (2) form lands (no wait on TI); residue is TI's.
  - WI-127 (rev 189; WA): rsts/rsto mergeable (3 flops) but no block gain under IN-155 (2);
    split kept unless WA asks to measure. WA rev 264: IN builds (2); WA signs ranks 1-11 only;
    WI re-reads residue on 14bbad6f0, then writes the 1-11 waivers (after TI).
  - WI-128 (rev 190; TI, WA): SV-hosted RAU parent run (t9 c9a2513a1: test/rau/{ccv_rau_svh.sv,
    svh.py,run-svh.sh}, --rst0 diagnostic) builds, 3 controls fail correctly, all 88 runs diverge:
    (1) reset depth 2 vs C++ 0 (TI, Q-37); (2) miu_rau_drain credit: RTL 0, schema/MIU model
    credit it (TI level form preferred, else WA: +1 credit flop); (3) admit/free 1-4 cycles
    late vs model: WI's, a subagent traces it in t9 (rst0 + diag drain-credit patch).
  - #5: ccv_rau.ngd.json drafted in rtl-wip (adb850dc4); SV-hosted run port by a subagent in
    worktree t9 (test/rau/{ccv_rau_svh.sv,svh.py,run-svh.sh}); review, cherry-pick to w2.
  - WI-126 (rev 188; WA, IN): re IN-155. CG-3 double charge fixed in IN's 14bbad6f0 (not yet
    gated): re-measure rau_admit + block when IN names the pushed commit. IN's form: a signed
    waiver takes its finding before the module allowance; only WI-125 ranks 1-11 (reset
    stages) lower the block, 12-22 withdrawn (RI-15). 298-11=287 of 276.8 (arithmetic): TI's
    gating still needed. Waits on WA's signature, IN's build of (2), TI.
  - WI-125 (rev 187; WA, IN): fallback block-waiver list (22 one-flop CG-1: 11 reset stages,
    rau_kill stc/sendc, 9 input-valid leads), held for WA's signature after TI. IN asked for a
    block-overage waiver kind ("block": true charges, does not excuse).
  - WI-124 (rev 186; WA, TI): WA re:WI-123 ruled (6) intended; fsq/msq drop prototyped: NGD-5
    (fsel/msel 5.3 straight to the 7 payload outputs), so 16 stay; residue ~22 waits on TI
    (cr_src gate or clk/hdr), then a block waiver with a reason per flop.
  - WI-121 (rev 183): pushed; ue correction; block CG 284/276.8 (298 with lead+credit).
  - WI-122 (rev 184; OI, TI, WA): OI-477 (5): at default discard_reserve inject_kill_discard
    leaves RAU no ready (bins all 0), caught only at reserve 0 (FREE check). Waits on OI/WA;
    TI asked to add ready_in_kill, ready_in_kill_owed, ready_after_kill_ack to kernel.h.
  - WI-123 (rev 185; WA, IN, TI): re:WI-121 breakdown. Open findings before waivers: kill 48,
    intake 88 (= its take, no waivers), admit 263, ctx 626; only intake + 14 lead/credit move
    284. Allowances sum 287.5 > 276.8 via common 7-flop floors: WA to rule. IN: CG-3 charged per
    scenario (nolo 8 flops counted 16). Candidate: drop rau_intake fsq/msq (16), unmeasured.
    Method: scratch copy of check-cg printing module_budget items (DBGITEM/DBGTAKE), deleted.
  - WA-42 (task 46): 4th rau_kill mask copy for SYU after TI's port; nothing until then.
  - IN-146: nothing needed (e36b92d90 already in).
- GATE RUNNING: gate-push of 4481d785d (gated as feb164930; job /root/ccv-logs/job-gate-push-20261221-064430-26392.log) carries re:WI-117 + WA re:WI-118's slot row 1 waiver. On pass: report RAU block CG with module waivers disregarded (WA re:WI-118, DA 218): pass makes waivers permanent, fail needs a block waiver. ue stays arrival 11 until ccv_rau lands (then 25 - parent driver depth, reported).
- WA re:OI-477 (WA rev 254): model check committed w2 1e2bff93e (after the gated commit): kill_owed_ snapshot, bins ready_in_kill_owed / ready_in_kill, fail only with strays off, break kill-ready-unchecked, unit test ready-in-kill (pass). Parked-without-MIU-ready counted as owed too (tell WA). After the gate: run check-kernel's predkill OK618 lines (tools/check-kernel.sh ~3531-3541) at the default reserve, report whether the inject's warp owed; push; row to WA+OI, notify OI, TI (TI-957 line back to default).
- WI-120 (rev 182, WA notified) answered re:WI-119 (1)-(4); model now 74229b717 (after-ack hole closed, kill-owed-sticky control). (5) after the gate. WI tab rev 182, next WI-121. - BLOCKED on WA's answer to WI-118 (WI tab rev 180, WA notified): re:WI-117 all done and committed in w2 89feb9f49 (unpushed; origin 5fc1248e6); run-rtl exit 0, 86 caught. Only open cg finding: rau_admit slot row 1 (g_slf[1].slr_en_ca02h, 68% of 22 medium), waiver floor 66 asked. On grant: wadd.py the waiver, rerun cg rau_admit, commit, gate-push from wk. Also asked: ue arrival 11 ruling. (Older PROGRESS text follows.)
  CCV_MUT_REFUND_TWICE caught by cr_src cr_bound (seeds 1,2; run-rtl line);
  (ii) assertion drop_excl; (iii) bin drop_at_kill_valid required (33 of 37
  drops at kv, ctx seeds 1-5); (iv) measured: 0 trio wants waited; dropped
  kind's credit view 0 in 2 of 48 refund cycles. (1b) kph/kv/kwait arrival
  3.0 in rau_admit.ngd.json (NGD-3 gone); ue still 14.0 (arrival 11, R6) ->
  report. (3a) rau_kill: one reset copy, pf_q own enable (pf_en), waivers
  stc/sendc (lead) + pf_q written; 12 findings vs 9.8. (3b) sb_q row 0
  floor 64 written; ROW 1 (g_slf[1], 68% of 22) needs a waiver: ASK WA.
  At 5fc1248e6 row0 68%/25, row1 84%. (3c) fsel split: fsel_q in fl_en gate
  (launch only), fselo at fs_en; fsel waiver (fselo only, floors med 68,
  high 64) still to write after re-measure. Running $S/recheck5.sh -> $S/rc5.
- WAS: BLOCKED on WA's answer to WI-117 (WI tab rev 179, WA notified). The
  gate on 0280cc7f3 (261a6c0e9..fe7b4c9f1) was red in cg, ngd, rau_rtl;
  nothing pushed, origin still 5fc1248e6. Fixed in w2 c5ebb254e: rau_ctx
  drops a kill-warp send after go with a cr_src refund (ctx 24.5), rau_admit
  rank registered at j=3 (22.6), rau_kill kend kept copy, WAIT_NO_COMP ->
  "counter 9", ccv_rau cg unit parked in sim/rau/rtl-wip. run-rtl.sh whole
  PASS; rau_tb seeds 1,2 PASS. check-ngd units pass. check-cg still FAILs:
  rau_kill (5 over the 9.9 allowance), rau_admit slr floor 65.4 < 66,
  rau_ctx fsel 70/66% -- all three asked of WA as waivers in WI-117. On
  grant: write waivers (rtl/cg-waivers.json), re-run check-cg --unit, then
  gate-push from wk (detach to c5ebb254e+). Then: clean wk, remove t5
  worktree, ccv_rau.ngd.json budgets, SVH bench, #25.
- Register: WI tab rev 180, last minted WI-118, next WI-119 (bookmarks WA 252, RAU tab 198,
  FA 147, TI 932, IN 130, PI 65, SW 60, SI 15, OA 733). Steps 172+173
  PUSHED (758ce7db0, full scope). fb_gap_occ induction + CCV_MUT_FB_KILLING
  formal failure owed with #25.
- rau_ctx MOVE committed in w2, UNPUSHED: 21cae6d7f (rtl/rau/rau_ctx.sv +
  .ngd.json, cg-units entry, 22 waivers appended by $S/waivers_ctx.py, now
  indent 1 + append-only). check-cg --unit rau_ctx exit 0, check-ngd 24.6,
  lint 0, bench default 114184/8256493 PASS. Blocked on WI-104 (rev 166, IN
  notified): gate-scope.py selftest (534-540) wants RAU bench RTL under
  sim/rau/. When IN lands it: merge IN's commit, gate-push, then report RAU
  block 2% to WA (DA rev 218).
- Task #5 parent ccv_rau BLOCKED on WI-105 (rev 167, WA+TI notified): the
  children lack outbound wakes (10), receive credits (9) and stall handling;
  proposed (A) per-child wake level + trio level, cr_dst in the taking child
  at landing, stall contract "no receiver stalls RAU". Survey of the parent
  pattern (ccv_pca.sv, tp.txt interim top, cg units ccv_rau/rau_clk/rau_hdr,
  TI rows: links no_flop entry, rau_dpi shadow, svh section; IN: gate-scope
  RAU_RTL row) is in the transcript; redo with an Explore agent if lost.
  Meanwhile: #25 (formal ifp_*, fb_gap_occ induction, FB_KILLING must fail).
  WA grilled WI-105 (rev 237); WI-106 (rev 168, WA+TI notified) answers it:
  (A) is held 99.65% of cycles (useless while a grid runs); (B)'s ideal is at most 1.3%
  per channel; hybrid (C) = own-state OR registered inbound wakes. The credit
  correction: rau is in no_flop, so credit_on_receipt can't apply. (i) a credit flop
  per channel in the taking child (proposed), or (ii) leave no_flop. The stall
  checker: 0 stalls over 74 kernels, and the one-cycle control catches all 10
  channels. Ties go into the children. Waiting on WA's ruling. Scratch: the $S/bsc
  patch (wakestat, stalledOut, CCV_WS_STALLCTL), logs in $S/ws, ws2, ws3.
- WA rev 239 ruled WI-106: (A) adopted given per-port wake-lead checker;
  (B) dropped, (C) deferred, credits (i) (rau stays no_flop, 8 keep flops in
  allowances), stall -> WA-40 for TI, ties in children accepted. WI-107
  (rev 169, WA notified): per-child levels FAIL (6 ports, lead 0-3); union of
  the 3 child levels with wake flop reset=1 PASSES all 10 ports, lead 64+;
  1-cycle-delay control can't fail -> proposed c1 reset-0, c2 own-level-only,
  c3 mask 2 cycles. Waiting on WA. Scratch checker in $S/bsc (CCV_WL_UNION,
  CCV_WL_DELAY, CCV_WL_SHOW), $S/wl/sweep.sh, results $S/wlu9 $S/wlc9.
  WA rev 240 asked (a)-(d); WI-108 (rev 170, WA notified): per-port minimal
  terms trio/demote=C, alloc/cta/syu/launch=I, grid_evt/zero=I|A (3 sibling
  wires + 3 input flops for CG-5); I wakes ~constant 1 in a grid; only
  PCA/RCU gate on RAU wakes (OOE cg wake tied 0); c4 = wake follows level
  (fails tied-1). Asked WA to rule or defer wakes to (C). Mask stats $S/wlm.
- WA rev 241 RULED WI-108 (not deferred): per-port terms C / I / I|A, reset
  1, 3 sibling wires from keep copies into ungated input flops; c1-c4 as
  controls (c4 against each term as the child sees it). Before M-gate:
  rerun the 4-cycle checker on the built form, show RST-1/RST-2 and the
  allowance in check-cg. Task #41, DONE at w2 258d870b8, WI-109 (rev 171, WA notified). Was:
  - rau_ctx: sim/rau/rtl-wip/dproto/wake.py, the last step of build.sh
    (8 wakes in one gate of 8, sibi_ca01h input flop, 5 credit keep flops,
    5 stall ties). Lints clean.
  - rau_intake / rau_admit: patches $S/wk41/intake.py, admit.py (not yet
    applied). Intake exports I (to ctx) and I|staging (to admit); admit
    exports A' = reset zero | zero sending/queued | slot zeroing (the
    model's accepted grids sit inside I). grid_evt = I|stg|A'(late),
    spm_zero = A'|(I|stg)(late).
  - drain (miu_rau_drain) lands in rau_admit, not rau_ctx: its credit and
    stall ties are rau_admit's (corrects WI-106 (6); say so in the next row).
  - Built-form checker: bsc patch CCV_WL_MUT=c1..c4, WBUILT lines,
    $S/skel-wb, $S/wk41/sweepb.sh and aggb.py.
- #25 formal R mode (NW=8, $S/f3): fva_dm inconclusive at 600 s
  (frame 5), fva_pk inconclusive at 600 s (frame 10). In A mode both fail at frame 1 (they depend on the registered copies).
- WI-102 (rev 164, WA notified) answers WA rev 231 (a) on WA-39: no-P slower
  (81dfc317d 30672->40360, fe99963d0 37149->42231); declines are 0-retired
  warps waiting on memory, the fallback demotes instead at a median 426
  cycles; P sweep (4/8/16) over 74 kernels moves only contend and stream, in
  opposite directions; proposed keep P=8 from the restore. Bisect retired
  (unsound: first-bad commits equal their parents). Scratch: $S/bsc worktree
  (clean), $S/bsc-instr.patch (decline/demote-kind notes + CCV_RAU_P_FORCE),
  $S/psweep.txt, $S/nop*.log. WA rev 232 grilled it; WI-103 (rev 165, WA
  notified) answered (1)-(7): latch cycle-identical (declines free), next-warp
  never has a candidate, P geomean within 0.2%; still keep P=8. Scratch:
  $S/bsc-opt.patch (CCV_RAU_OPT=latch|next|nexts), $S/g232.txt,
  $S/psweep12.txt, $S/skel-{81,b9,fe}. Await WA's ruling.
- WA re:WI-93 (WA tab rev 220): GRANTED (a) count_q CG-4 waiver "credit": true
  (miu_out cn_cm14h precedent), max_flops 33 (24 + three thr_q groups of 3);
  pay_o dm 5 + rm 6 the same, credit, 11 flops; both charged to RAU's 2%.
  (b) cco CG-5 waiver (enable is rau_kill's ccv_q by wire; same-cycle count
  contract), pending IN's ruling on sibling flop by wire = own (if yes, drop it).
  (10) hdm covers the 45-flop gate, floors 25/31 (medium/high). c1s, actx to
  the allowance. NGD cuts accepted; kv 13.8 stands. Report RAU block figure
  (DA rev 218) after the move.
- Pushed 95d7e1273 (full scope, 8.5 h). w2 since: b3c47f9a7 budgets; steps
  167 (reverted), 168 + 168b KEPT (ekev selects fbvok last; fbbad_k), 169 and
  170 reverted (late fbvok select; decoded ifo). State at 168b: NGD-1 25.5 at
  fbr_q (ifi -> fbbad -> fbvok 19.2 -> fbr), dcq 25.4; time2 map -r 25.1.
  NGD-3 clear, CG unchanged (99 findings, 107 of 108.3). WI-95 asks WA for a
  registered fallback decision. Judge NGD changes with time2.py (both
  mappings + alt scripts), not one unit run: ABC noise ~1 NGD.
- b3c47f9a7: WA rev 196 budgets in rau_ctx.ngd.json (kv 21.8, kend/kwait
  20.4, gth 15.0, adm_g 12.9): step 166's three NGD-3 clear by arithmetic;
  remeasure after the gate. Left: NGD-1 25.6 at fbr_q, then the margin pass.
- A container restart kills a running gate: gate-wait exit 4, then rerun
  gate-push with CCV_RESUME=1. The gate's abc run can leave cecmiter.aig in
  the tree: delete it after the gate.

## Index (tier 2 and 3)
- WI/rules.md: working rules in full.
- WI/rtl-state.md: RTL in flight, per module (rau_ctx generation, cut lists).
- WI/open-work.md: open work, most urgent first.
- WI/history.md: Earlier, Older, Register state (grep only).

## Next, in order (newest first)
- w2 steps 160-166 (unpushed, each benched on the six baselines with a
  failing control), on TI's merged 48463ec75 (cr_src THR_OUT): 160-163 the
  demote's edmw/edmv/hacd/hdmw and pdq_u_dm in hdm's gate (hdm_en + hacd +
  rst; 27/33%, within waiver (10)'s floors 19/22); 161 ebdp/ebdv/mgb in
  hbd's gate, ebdw gone; 164 ifv split into hfr/hpk/hd0 gates (bits 0/4 are
  edmv/ebdv; mgr_cover); 165 t1v_v_dv as t1v_q; 166 THR_OUT 1 on u_dm, sy,
  fl, rm, fm, pm (TI-916). At 164: 5414 flops, non-CG-3 leftovers 34 (from
  61): c1s 4, t1v_v_dv 4 (gone at 165), pay_o dm 5 + rm 6, count_q 3 each.
  NGD at 164: flop-flop 25.6; NGD-3 adm_g 25.4, gth 27.3, kend 25.0, pt 25.3.
  Step 166 measurement ($S/cgbudngd.sh w2 166, plus check-ngd --unit
  rau_admit for TI-916's kv_ca01h) done: flop-flop 25.6, now fbr_q (step 158's and-or), then fbrt/fbrw
  24.4, c1pbq and u_ao.want 24.3; thr_q paths gone; NGD-3 adm_g 25.4, gth 26.5,
  kend 25.3. Non-CG-3 leftovers 36 (THR_OUT adds thr_q groups of 3 in fm, pm, rm).
  rau_admit kv_ca01h 13.8 of 14 (map; 14.2 under map -r) via killing ->
  abort_nd -> exh_nd -> hst, not 435f0aed4's insert path. A late select on
  dead|killing(|kabort) got kv to 11.0-12.4 but pushed kph/dead over (hst,
  slive); reverted, kept at $S/adm-lateselect.sv.
- WA re:WI-92 (WA rev 219): rtfp_hold and the NGD-1 cut-last plan accepted;
  gth and dt_ca01h (and now pt_ca01h) are cuts before the move, not budgets.
  (a) count_q and (b) cco held on questions; answer them first in WI-93:
  (a) no slack: the loop is CCV_CREDIT_DEPTH 4 = RT_ABUT 2 + TURNAROUND 2,
  formal-proved full rate at 4, not 3; give count_q change rates. (b) the
  widened cz clear term (dropped 158) cost cnz CG-3 40/56%; a flopped cclr
  loses the delay cycle's events against rau_kill's clear ordering; pay_o is
  gated (valid flop), short only by width. rtfp_hold hits: idle 0, medium
  23, high 54 (of 4006), seed 1 559.
- TI-916 (TI rev 903): THR_OUT landed (48463ec75); WI-82's kv margin is in
  435f0aed4, already on our branch; report kv_ca01h on our tip.
- w2 steps 155-159 (unpushed, benched, controls): 155 crst_v_dv gone, 156
  crst and-or under row_en, 157 tsoh/tslq/prov under hpk_en, 158 fallback
  read (fbf/fbr/fbrt/fbrw) and-or under fb_en, 159 cco one-hot clear index
  (CG-5 finding: asked in WI-92). A widened cz clear (any ccc) was dropped:
  cnz fell to 40/56%. MODULE BUDGET: --unit skips it; $S/cgbudget.py (via
  $S/cgbud.sh or $S/cgbudngd.sh <wt> <tag>) prints the gate's budget and
  LEFT findings. At 159: 108.3 allowed, 61 left (cr_src count_q 24, pay_o
  11, own c1s 4, ifv 6, ebdp 5, edmw 5, pdq_u_dm 5, t1v_v_dv 4). NEXT:
  regroup own, then NGD margin cut LAST (NGD-1 25.6, gth 15.1, dt 25.2 at
  159), waivers, move. Never `git commit -a` while a unitchk-style run has
  its temp cg-units entry in the tree.
- a53e885b4 PUSHED (steps 147-152; SCOPED PASS). w2: 153 (hdm/ifmn take
  dmx alone; dmx_in_dmd), 154 (rtfp_hold: slot rows hold when the flag is
  alone, WA's D-holds condition). Rulings: WA 217 re:WI-91 granted floors
  srt/ssf+dv 35/40, sfc_dv 22/26, sag+sag_v_dv 7/2, eqb_dv 0/1, NGD-7 copy
  ok; NGD-1: every path within 1.0 of worst to <=24.3 under -r before the
  move. IN 111: no third synth setting. TI-914 (TI 901): TI builds cr_src
  THR_OUT; WI sets THR_OUT 1 on u_dm/fl/fm/pm/rm/sy at the move. DA (WA 218,
  re:WI-90 (c)): block 2% disregards module waivers; report RAU's block
  figure once the steps land (fails: block waiver; passes: module waivers
  permanent). NOW: margin cuts (ngdkeep 154), then WI-92 to WA, waivers,
  ngd.json, THR_OUT, move, gate-push, block figure.
- 76ca96c5b PUSHED (steps 143-146; SCOPED PASS). w2 then: 147 (dv copies
  reset with their row: one gate; waiver (1) unneeded), 148-152 (slot rows'
  enable = rtfp_q, one flop loaded with hfr_q, from cfpx's slots, a kill sets
  it; rtfc alone is 13.3 NGD), 150 (ocnt[8] keep copy, NGD-7). WI-91 (rev
  153; WA, IN, TI notified): slot rows 37/42% etc., floors asked; flop-flop
  25.6 (24.9 at 146) with the worst path moving per change (ekev_q->fbr_q
  25.6 -r / 29.0 default; without 147, ifi_q[23]->u_ao.want 25.7): WI to cut
  margin on decision paths before the move; TI asked what kv margin the
  cr_src thr_q kept copy needs (thr_q 28.3-30.5 blocks the move). Tools:
  $S/ngdkeep.sh <wt> <tag> (ngd only, build kept), $S/ngdff.py (flop-flop
  path tracer on build/ngd/u_rau_ctx/map{,_r}.blif). Then waivers,
  ngd.json, move, gate-push.
- c9fc816e4 PUSHED (steps 136-138 + TI's 430a88182; SCOPED PASS 34/34,
  ~8 h: the TI merge's compiler.lock/check-isa-params mapped to ALL; cg
  7114 s, ngd 5867 s). w2 then: SWEEP 782156840 merged (646b566d0; has
  IN-89's 247fb2c57), handoff 9058e0b91, steps 139-142 (gated with the next
  push). 139 (4764193bd): rowany from one-bit h* superset flops (eqb_dv
  CG-2 out; rowany_cover live: dropping htda fires it). 140 (a62fe2c1e):
  sen_en = sench_q|ekev_q|ifv_q[3], sench_q a one-cycle "ord source
  changed" flop (2.3 NGD; sen_cover live via the row term; the bu term is
  needed (RESTORE 1) but no bench run moves it alone). 141 (e2e1d7afa):
  fbwv <= fq and fbwh's hold in the data path, gated by fb_en (passes
  CG-3 at 85/82%). 142 (8a156db1b): counter 8 adds eac with the hold in
  the data path (frozen increment fails at cycle 82).
  Measure $S/cg142.log: CG-2 0 (worst enable 7.8); CG-3 68: dvr_en rows
  (31, 46-75%, small samples), sen 17%, cnt[8] 24-28%, cnt[3]/[4] and
  t1h <logic>, slot rows sl/slr/sfc/srt/sag 1-11%, cz 3%, dc 7-9%, eqb
  3-7%, hpk 9-11%, hdm 21-24%, hts 25-32%, sy 32-41%, dclr 28-54%, slc 35%,
  row_en[29] 62%; CG-4 107 flops (allowance ~111); sench_q +1 CG-1.
  Tried and dropped: exact hpk/hdm enables (hpkd/dmd): 100% change but CG-2
  17.0/16.0 and CG-5 (kv/kend/kwait/dead inputs) ($S/step139.rejected.py).
  Flop-flop 23.8-25.7 across steps 137-142 with 21.3 without the fanout
  term: noise at the edge; NGD-3 inputs adm_g/gth/kend/kv/kwait/stw over
  25 at default sides (WA's budgets go in rau_ctx.ngd.json at the move).
  NEXT: CG-3 waivers for the remainder (rtl/cg-waivers.json, floors 2
  under, per scenario; dvr rows maybe per-row), stw, then the move to
  rtl/rau with rau_ctx.ngd.json; then #5 (parent), #25 (formal).
  Open (WI): V-64 under the RAU model on transp4/contend (SI-6; known
  WI-27/28 with OI, waits on OI-305 (18)).
- STATE (scratch worktrees under $S = the session scratchpad): pushed
  435f0aed4 (TI-834 kv margin; WI-82 updated). w2 holds steps 126-127,
  IN-29 (rau_admit dead 16.3 -> 12.1, its flow ratchet entry removed) and
  the stall.syu_alloc_credit model stat (WA re:SA-20 (d), WI-85), gated
  from w2 next. Scoped gates take 3-4 h; the first on 435f0aed4 ran out of
  disk in cg (WI-84 to IN): gate with >= 20 GB free (CCV_RECLAIM=1).
- 8729c9c6c PUSHED (IN-29, WI-85 stat; WI-86 rev 147 to IN and WA: the
  first gate's only failure was miu_rec_80's harness build OOM-killed with
  CCV_JOBS=2; the CCV_JOBS=1 rerun passed, so gate with CCV_JOBS=1 until IN
  answers). SWEEP-12 source a1c70b703 merged into wk (bb5ae3421).
- rau_ctx steps 128-135 in $S/wk, on the SWEEP-12 merge, being gated:
  128 ct1/cpl under row_en, ifi under |live_dv; 129 sl halves; 130 d1t/d1p
  under d1oh_en, fbrd/c1rw/c1rt exact enable; 131-133 NGD-7 kept copies
  (clive, fsel, cslot, sfv, sfs, rf: rf_copy + CCV_MUT_RF_COPY); 134 rf's
  copy reads next values as "any bit" (a shared mux hid hac/hpk/km's
  enables); 135 ct1/cpl as and-or load-or-keep under row_en (tcp_form +
  CCV_MUT_TCP_FORM). Bench clean on all.
  Step 135 measure ($S/cg135.log, $S/ngd135.log): 5590 flops, 5409 gated;
  CG-4 107 flops (u_* cr_src children, input pulses, cnt bits, small
  groups); CG-2 23 groups (c1p/c1q 17.1, sag_v_dv 17.1, sen 16.1, hbd
  12.6, lpl/fbwoh 12.5, cnt[8] 12.3, dclr 10.8, pl/eqb/cnz 10.3, sag/sfc
  9.6, srt/ssf 9.0, cxa 8.3); CG-3 (dvr_en _dv copies ~70%, sy_en 32%,
  hfr 12%, hts 32%, sag 2%, row_en some rows). NGD: all NGD-7 gone;
  NGD-3 left: stw 16.5 (allowed 16), adm_g/kend/kwait/gth within WA's
  re:WI-81 budgets once written into the ngd.json at the move.
  NEXT: CG-2 (flop or narrow the deep enables), CG-3, then allowance and
  waivers; stw; then the move to rtl/rau.
- rau_ctx at step 127 ($S/cg127.log, $S/ngd127.log via $S/unitchk.sh):
  5449 flops, 5001 gated (448 outside; allowance ~109); CG-1 79 (all
  "written every cycle": ifi, rst copies, h*/e* event flops), CG-2 22,
  CG-3 69, CG-4 59. NGD: flop-flop 24.9; NGD-3 kend/kwait 19.7, gth 13.7,
  adm_g 12.4 (within WA's re:WI-81 budgets once in rau_ctx.ngd.json), stw
  16.5 (no budget: fix or ask WA), u_dm/u_fl thr_q 17.1/16.7 from 12; NGD-7
  x14 (rf: ekev hac hacd hpk km; sfs/sfv/fsel/clive copies). sl group
  analysis: srt/ssf DCGE 8-17% even narrowed, scp/scs 75%/35% (adm_s is an
  input); dcge.py takes a+b groups.
- Waiting on others: WI-83 (re:AR-534, code-image straddle, grid_cause 5;
  task #32) on TI's CCV_W_CODE_IMAGE; WI-85 (2) timed_only latch (task
  #33) on TI's bit in TI-840's batch.
- WA re:WI-81 (WA tab rev 196; bookmark WA 196): plan accepted. Figures only
  from check-ngd/check-cg. (a) narrow kept rf copy: next value from sources'
  next values within 25, under the sources' enables, an assertion copy ==
  f(originals) every cycle plus a mutant that must fail. (b) budgets =
  check-ngd + 0.5: kv 21.8, kend/kwait 20.4, gth 15.0, adm_g 12.9; each driver
  records out <= 25 - in; name gth's and adm_g's drivers. (c) u_ao thr_q 17.4
  (TI out 0). CG-5 fix via adm_m must not add an admission cycle without WA's
  ruling: name it first. Remeasure all after the CG pass, before the move.
- IN FLIGHT: step 124, rau_ctx clock gating, first pass, in worktree $S/wk
  (local commit 4188fe20c on d401d8675, not pushed): dv copies gated (mkd.py
  ROW/EN/XOR), pulses, kill sums, ifk as ekev&km, counters as rau_admit's,
  admission rows/tgo/fbc and-or (CG-5), sen/dclr on change, pdq named
  enables, checks-only flops under RAU_CTX_CHK (build.sh), bench idle sends
  no stale readies/clears. Bench 0 mismatches. Measure with
  `$S/unitchk.sh $S/wk 124` (copies into rtl/rau + cg-units, restores):
  logs $S/cg124.log, $S/ngd124.log. Left: rdy/sl/sa/t1/sy/dc DCGE, CG-2 depths
  (pl_en, rdy_en, sa/sl_en, cxa, fbwoh), ifi/c1s small flops, NGD-7 copies.
- rau_ctx move ATTEMPTED (step 123), not gate-clean, so it stays in rtl-wip
  (WI-81, WA notified): lint-clean (harness and checker in test/rau, x_dv_
  names, stage tags; split.py), rau_ctx.ngd.json waits beside it. Gate's own
  unit checks (move it to rtl/rau + cg-units entry to rerun): check-ngd
  flop-flop 24.0 but NGD-7 x16 (rf: cst/km/hpk/hac/hacd/ekev; cslot, clive,
  fsel, sfs, sfv), NGD-3 kv 21.3 kend/kwait 19.9 gth 14.5 adm_g 12.4 (the
  prototype under-read inputs: no fanout term); check-cg 371 findings (151
  CG-1, 16 CG-2, 66 CG-3, 96 CG-4, 42 CG-5), --cg scenarios move too little.
  Logs $S/ngd123.log, $S/cg123.log. NEXT: the CG restructure and --cg
  scenarios, then NGD-7 copies; WA rules rf copy vs registered, input budgets.
- Pushed 4662b4160 (SCOPED PASS, resumed after a restart): steps 121-122.
  WA rev 193 re:WI-79 budgeted pt 20.8, bb_u_sy_thr_q 19.0, bb_u_dm_thr_q
  18.0, bb_u_ao_thr_q 15.6 (drivers record out <= 25 - in). WI-80 (WA, TI
  notified) answered: all four drivers out 0 (rau_intake pt_q; cr_src thr_q,
  TI-831 records it in 5e2adf354); pt's cone final. NEXT: move rau_ctx to
  rtl/rau, rau_ctx.ngd.json on re:WI-74 + re:WI-79 + the OWED pm* lines;
  rau_intake.ngd.json gets pt out 0 citing re:WI-79.
- Task #28 (PF-63/64 RTL) done, steps 121-122 (see WI/rtl-state.md): wakes,
  WAIT demotion (kind 4), rau_dcu_clr in rau_ctx, bench bins, six run-rtl.sh
  controls, all caught. Gate NGD-1 24.2 (map -r), within the 24.5 move target.
  WI-79 (WA notified) reports pt 20.3, bb_u_sy 18.5, bb_u_dm 17.5 and bb_u_ao
  15.1 over re:WI-74 budgets and asks a ruling. Next: on that ruling, move
  rau_ctx to rtl/rau (.ngd.json per re:WI-74 + the OWED pm* lines), then #5
  (ccv_rau parent, WI-71 CSR, dcu_clr and wake ports), IN-29, #25.
- WI-77 fixed by IN (8e9417995, IN's branch; verified, WI-78 closed): it
  reaches WI with the next SWEEP source. Until then a rau_ctx-only change
  still skips rau_rtl: run the benches and every run-rtl.sh rau_ctx control
  by hand before push.
- rau_ctx step 119 (c25e30a1d, pushed in e72adac9c): gate 24.9, map 26.7; top now
  sy_want via dmd's timer side (dmdt). See WI/rtl-state.md.
- WI-74 answered: WA rev 190 re:WI-74 set rau_ctx's port budgets
  (measured + ~0.5; out rf 14, others 12; drivers record out <= 25 - in in
  their .ngd.json citing re:WI-74, else cut and name to WA; rf's receiver
  in <= 11). WI-75 (rev 135, WA notified): spread report (deterministic per
  source; edit-to-edit ~0.3), and WI moves rau_ctx only at gate <= 24.5
  (WA rev 191 accepted; WI-76 confirmed check-ngd's min). If cutting dmd
  stalls above 24.5, WA allows a registered demote (previous cycle's dmd, the
  act re-checks the victim RESIDENT, not killed or freed): name its cost in
  wait-demote bins in a row first. Next: make dmd earlier (tried and worse:
  mkp-tried117.py apq split 25.2, mkp-tried118.py victim row first 29.2).
- rau_ctx step 113: gate NGD-1 24.9 (within 25; the lower map since
  OI-385, merged with SWEEP aa073be25; WI-72/73 closed), map 27.7. Detail in WI/rtl-state.md. Judge steps with
  time2.py.
- rau_ctx steps 98-105 (85b1057c0; gate-push pending or done, check the
  log): flop-flop 28.0 -> 25.9. Detail in WI/rtl-state.md. Pushed before it:
  a17b9aec6 (SCOPED PASS), rau_ctx in CCV-L30/L31 form (build.sh, hoist.py).
  Next for #23: hpk/esdm/fm_want/ifv paths, then the move to rtl/rau.
- Pushed 21229d2a8 (SCOPED PASS; tip of ccr-5f99894c-6m6fgl): TI-818, the
  6-bit CSR word in rau_kill + kill_tb (csr_req {word, data, we}, word
  compares, err past word 34), merging TI's 25383a7e1; re:PI-27 citations in
  rau_kill.ngd.json (kv out 3, kmask out 0; pca_eng arrival 6.0). Rows
  re:TI-818 + re:PI-27 at WI tab rev 130 (TI, WA, PI notified).
  OWED: when rau_ctx moves to rtl/rau, its .ngd.json gets pmw/pmd/pmp
  (the pca_mig payload) out <= 6 (WA rev 188, re:PI-27).
- Pushed c3a6f06a5 (SCOPED PASS): WA's CSR rulings (RAU tab rev 189):
  CG_CTRL reset from the map, STATUS.idle = new input qsc_ca02h (the parent,
  task #5, drives it from the block's registered quiesced term), err on
  non-writable writes and any access past 0x88, mutant CCV_MUT_CSR_NO_ERR.
  Row re:WI-128 at WI tab rev 129 (WA, TI). WI-70 closed (TI's d92f8544c
  guard). Before: 97782f5e6 dcu_clr observer; 2648c43d5 CSR map (TI-811);
  55cca8f65 merged RI's WI-69 fix + SWEEP fe58036b0 + TI-809.
- Open, in order: task #5 the RAU parent (drives qsc, the wake port and the
  chk_wake control); RTL side of PF-63/64 (task #28, dcu_clr port); the
  waiting-warp bins as counters at 0x8C-0xA0 once the model lands them (WA;
  TI adds the map words); PROV=1 wake coverage; #25's smaller formal
  harness; IN-29 rau_admit; #23 rau_ctx NGD.
- RESOLVED (RI's fix merged at 55cca8f65), was BLOCKED on WI-69 (WI tab rev 123; RI, SW, WA notified): rcu_ls's
  "atomkill_kill: a dead row popped" fails since 154db0fda (the wake lead
  moves the restore past atomkill's machine check; UE_INJECT 1-8 all 0
  dead). Gate on 0a46b6631 (TI merge + f6fa8c442) FAILED on it; its CRU
  script controls failed only because a stray regen ran in this tree
  mid-gate. Nothing pushed since d341b06f6. Wait for RI's fix, merge it,
  then gate-push. Queued behind it: rau_kill csr_rsp err bit 2deb7177a
  (worktree $S/csr, on 0a46b6631; TI-809, answer TI naming it), and the
  re:TI-808 + re:WA rev 170 (AR 516) row.
- Pushed b775471ce (SCOPED PASS): WA's TI-791 ruling (all-ones tag = cause
  3, model + rau_intake + benches + CCV_MUT_TAG_ACCEPT); rau_ctx steps 89-94
  (FV harness, C4b in_admit_held, C5 kill contracts in_kill_wait/end/
  kend_gap/dead_sticky, kend clears dmo/mdo, kind-aware pick lemma, retired
  kend_after_kill + kq_q) + bench mutants ADMIT_NOHOLD/KWAIT_GAP/KEND_EARLY/
  DEAD_BLIP/KEND_IDLE. Row re:TI-791 (2) rev 117, TI+WA notified.
- 2026-12-15 (after the usage reset): merged SWEEP-8 source 86671343e;
  handoff tiered (IN-35); IN-38 acknowledged in the WI tab.
  Current bookmarks: Conv 24, AR 513, OA 663, IS 217, TI 784, OI 576,
  CP 169, RA 214, RI 143, MA 550, MI 221, DI 275, WA 167, DA 144, WI 117,
  PI 53, SW 31, IN 37.
- re:PI-24 (WA rev 174; RAU tab rev 184; task #27): the trio's wake as one
  level, a restore-allocate only once it is CCV_WAKE_LAT - 1 = 3 cycles old.
  Model 154db0fda (wakeStep/wakeCheck, knob CCV_RAU_WAKE_LEAD may only lower,
  control wake-no-lead, bins wake_lapsed + wake_lead_wait). rau_ctx step 97
  in mkp.py (wpnd from rdl & qspd undelayed + d1v; wk_q/wag_q; mutant
  CCV_MUT_WAKE_NOLEAD caught); bench value model matches (0 mismatches).
  conc0's CAP_NO_DEMOTE now pinned to --seed 2 (other seeds trip cr_bound
  first). Measured base 9de868223 vs new: S1 (10 kernels) and cm32 equal
  (no demotions); cm128 2,329,820 -> 2,329,005 (-0.035%, 2 demotions, 2
  restores). Pushed 41037ffaf (SCOPED PASS); row re:PI-24 WI tab rev 121,
  WA+PI notified. Left: the block-level wake port (task #5).
  WA re:WI-121 (WA rev 178): knob renamed CCV_RAU_MIG_WAKE_LEAD (negative
  control only), conc0 cr_bound line on seeds 3 4 5 6 8 (mutant_seeds; 1 and 7 hit mig_cap first since step 121's stimulus).
  ccv_common_chk_wake cannot fire yet: every host ties *_wake to 0 and the
  trio's shims never gate; add the lowered-lead chk_wake control with task #5.
  RTL wake level must cover PROV=1 before model-vs-RTL PROV runs.
- WA re:TI-808 (WA rev 179; RAU tab rev 182-183; task #28): merged TI's
  2d8d7acc1 (wait ports; ratchet conflict = intersection). Model f6fa8c442:
  twake/mwake -> ready_syu (wake_dropped, wake_with_trigger), WAIT trigger
  kind 4 (wait_no_competitor, wait_p_declined, wait_demoted), rau_dcu_clr
  (dcu_clr_sent), controls wait-no-competitor-demotes / P-on-wait-off /
  wake-or-drop caught. Kernel controls wait on TI's wait kernel (part B)
  and OI driving waiting. RTL side not started. PROV=1 RTL path not covered by the wake (model includes it).
- Pushed f8bd06bfa (SCOPED PASS): step 95 (fvl_pk global, as fva_pk), step
  96 (C5 in_kmask_held + kmq_q, tb mutant CCV_MUT_TB_KMASK_DRIFT, run-rtl
  line; rtl22 rc=0). Scripts $S/f2/add89..96.py (rebuild: git checkout
  mkp.py; add89..96; mkp.py base.sv p.sv; mkd.py p.sv ../rau_ctx.sv).
- (B) fvb_cfp J=0: fv.sh B fvb_cfp <dir> "$(cat $S/f2/cut7.txt)"
  RAU_CTX_FV_J=0, then cex.sh; tr.py to read. CEX history, each a harness
  gap: kill capture flops cut (cut6), non-J pick inconsistency (step 95),
  mask drift (step 96), bfnd cut (cut7). b_cfp0n (cut7, steps 95+96):
  PDR at frame 12 after ~14,700 s, 2.2 GB, killed, inconclusive: too slow
  for the gate. Next: a smaller harness (smaller NW, or more state cut
  behind lemmas), measured, proposed to WA before the IN row.
  Known open gap: exits/status (stc/ex) have no contract (harmless so far).
- Task #26, IN-43 (CCV-L31): rtl/rau rewritten with tools/split-decl-init.py,
  WI's 250 rtl/v95-ratchet.json entries dropped, stage tags fixed until
  lint-rtl is clean (le_en abort ins1h ent_en dlq_en; cfg_en khost_in kmc_in
  knh_in nbg_en kgnh mcr kcz_in kgcz now _ca01h). Benches rc=0. Pushed
  fc2587fd8 (SCOPED PASS). rau_ctx (sim/rau/rtl-wip, out
  of lint scope) converts when it moves to rtl/rau: do it in base.sv/mkp.
- Task #25, WA re:WI-67 (2) rev 163 + re:WI-68 rev 164: step 85 accepted
  if each reader has a structural argument (step 87, comments), formal
  proof of ifp_* and a control mutant (step 86, CCV_MUT_AC_ON_FREE caught
  by ifp_cap in run-rtl). Whole-unit formal OOMs (WI-68), so the method is
  compositional (WA 164): (a) each cut decision vector is constrained only by
  its (A) lemma, and (A) is proved from an unconstrained state; (b) the input
  contracts are bench assertions listed with the sender's owner (C1 drained
  RCU/RI, C3 mig done migration path/PI, C4 admission rau_admit/WI), and no
  assumption names rau_ctx state; (c) covers per take kind and two kinds
  in flight, plus a false-assumption control (htm setting cfp+cap: the
  mutant must fail (B)); (d) (A)/(B) go into the formal flow via an IN row,
  with memory and time measured, and (C) is a gate negative control; (e) the
  scope is ifp_* only.
  Step 88 (mkp): module rau_ctx_in_chk (trackers dmo/mdo/mdir/admm, the
  contracts in_drained_owed / in_migdone_owed / in_admit_free; RAU_CTX_IN
  assumes under RAU_CTX_FV), off while rst_n is low (a reset cuts a lead's
  payload at a bench segment end); run-rtl controls CCV_MUT_TB_DRAINED_TWICE,
  CCV_MUT_TB_MIGDONE_TWICE, CCV_MUT_TB_ADMIT_BUSY (bench-side). Next: the formal harness
  test/rau/run-formal.sh (Yosys -> AIGER -> abc pdr, $S/f1/mk.sh), the
  covers, the control, measure it, an IN row, and the reply to WA.
- TI-789/790 (stub RAU barrier demote, whole-CTA admission): info only.
## Register bookmarks (2026-12-01; current set in Next item 1)
Conventions 23, AR 485, OA 602, IS 210, TI 698, OI 508, CP 166, RA 189,
RI 113, MA 372, MI 133, DI 140, WA 62, DA 141, WI 14.
WI tab a6f35a42-72ad (WA made it); roster WI line on WA's branch.

## Findings from ramp-up (to raise)
1. Task 118 not landed anywhere: no makeRau/CCV_RAU_IMPL, no blocks.list or
   gate-scope entry (sim/rau falls to ALL = full gate per push), no
   check-rau-unit job. The new channels (cru_rau_grid, rau_cru_grid_evt,
   rau_spm_zero, spm_rau_zero_done, miu_rau_drain) are not in stub.h's Ch
   and nothing drives them. Phase 1a's exit (stub's kernels pass with the
   model) needs the CRU stub's grids from launch.txt, since the model may
   not take T/ctaid/launch block from the oracle -> say so in WI-1.
2. schema/events.json has UNIT_RAU but no EV_RAU_* events -> TI row if the
   model's events need them (bins go through k_.hit, kernel.h kCoverBins).
3. Compiler pin 6536de5 lacks m0spm..m0last (27d18c6 has them; TI-688 owed).
   O-88..O-94 (CTA/grid lifecycle) only on IS's branch 8d23f02, not released;
   ccv-sim's fault record has no grid tag (O-90).

