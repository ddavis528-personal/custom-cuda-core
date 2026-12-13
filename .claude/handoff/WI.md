# WI handoff (RAU implementation)

Session session_01QPk2jzTVJ6n7VNnoinY5Md ("WI RAU block implementation"). Branch `ccr-5f99894c-6m6fgl` in both repos. Brief: docs/rau-impl.md (WA).
Started by Daniel 2026-12-01. Session home installed (Daniel approved).
Daily sweep task trig_01XsWJno7bTUzH42yUUW3P2x, 02:51 PT.

## Working rules beyond CLAUDE.md
- Base is ce6eb9b3 (ti-rau1, TI-697), fast-forwarded to WA's bf85ebcb
  (handoff docs). IN-18 (Daniel, 2026-12-11): at the daily read, if the
  branch lacks the source commit the newest SWEEP-n (SW tab) names, git
  fetch origin release (or the source's branch) and merge THAT COMMIT with a
  merge commit, never rebase/force-push; never sweep every branch. Settle a
  conflict in WI's own files; another agent's file is theirs: abort, raise a
  row naming them. Merge a peer's branch only when its pushed work bears on WI's.
- Push only via `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-5f99894c-6m6fgl tools/gate-push.sh`,
  then `tools/gate-wait.sh` as a background task (timeout 7200000; exit 3 rerun,
  4 rerun the push with CCV_RESUME=1, 1 gate-triage). Never `tools/regen.sh` +
  `tools/verify.sh` by hand, never `verify.sh --changed` by hand, never
  `--full` for an ordinary push. Never ungated; the Stop hook's "unpushed
  commits" nag is not a reason to bypass the gate.
- 4 cores / 15 GB: gate with `CCV_JOBS=2` (WA: 4 jobs OOMed check-cg).
  Nothing heavy beside a gate. Toolchain not yet installed in this container.
- Own only sim/rau/, test/rau/, rtl/rau/, WI tab. Schema/params/tools/stubs/
  kernel.cpp make*/blocks.list/events.json = rows to TI. Architecture,
  budgets, partition = rows to WA. Never pick an NGD budget.
- Model decisions from registered state and own receivers only; oracle for
  checks only (the stub reads k_.orcs for identity -- the model must not).
- Read register rows via `register-reader`; red gates via `gate-triage`.
- Sweep minute 51 (rau-impl.md §8); ask OA to add WA/WI/PI to the series.

## Next, in order (newest first; WI tab rev 117, WA rev 165, IN rev 36)
- Pushed b775471ce (SCOPED PASS): WA's TI-791 ruling (all-ones tag = cause
  3, model + rau_intake + benches + CCV_MUT_TAG_ACCEPT); rau_ctx steps 89-94
  (FV harness, C4b in_admit_held, C5 kill contracts in_kill_wait/end/
  kend_gap/dead_sticky, kend clears dmo/mdo, kind-aware pick lemma, retired
  kend_after_kill + kq_q) + bench mutants ADMIT_NOHOLD/KWAIT_GAP/KEND_EARLY/
  DEAD_BLIP/KEND_IDLE. Row re:TI-791 (2) rev 117, TI+WA notified.
- Unpushed, in worktree $S/dh (detached 19a4ae8aa + b775471ce's diff +):
  step 95 (fvl_pk global, as fva_pk), step 96 (C5 in_kmask_held + kmq_q,
  tb mutant CCV_MUT_TB_KMASK_DRIFT, run-rtl line). Scripts $S/f2/add89..96.py
  (rebuild: git checkout mkp.py; add89..96; mkp.py base.sv p.sv; mkd.py p.sv
  ../rau_ctx.sv). Bench run $S/rtl22.log; then commit in the main checkout
  (git diff from $S/dh | git apply) and gate-push.
- (B) fvb_cfp J=0: fv.sh B fvb_cfp <dir> "$(cat $S/f2/cut7.txt)"
  RAU_CTX_FV_J=0, then cex.sh; tr.py to read. CEX history, each a harness
  gap: kill capture flops cut (cut6), non-J pick inconsistency (step 95),
  mask drift (step 96), bfnd cut (cut7). b_cfp0n (cut7, steps 95+96) running.
  Known open gap: exits/status (stc/ex) have no contract (harmless so far).
- Task #26, IN-43 (CCV-L31): tools/split-decl-init.py on rtl/rau (rau_ctx
  from base.sv/mkp source), stage tags on the split nets (rau_admit le_en
  abort ins1h ent_en dlq_en; rau_intake cfg_en khost_in kmc_in knh_in
  nbg_en, _ca02h), drop WI's 250 rtl/v95-ratchet.json entries. Needs
  76fbb8098 via the next SWEEP. No reply asked.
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

## RTL in flight (most urgent)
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

## Register bookmarks (2026-12-01)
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

## Open work, most urgent first
0. Pushed: c0af412d (first_ctaid, PCA guarantees; SCOPED PASS 28/28) on
   990e6337 (block layer). Next push: rau_block keyed per lifetime for TI's
   binding (256c1e16, TI-713): own ctx_orc_ map from admits (a parked warp's
   context is unbound at its PARKING free), parked/killed/resume-pc by
   oracle, snapshotFinal by context, the identity fail replaced by a
   twice-admitted fail, bin rau_ctx_reuse.
   JUDGE KERNEL RUNS BY THE KERNEL LINE: ccv-skel exits 0 on mismatches
   (scratchpad/verdict.sh). WI's "66/69" at revs 29/32 was 62/69, corrected
   at rev 33. On 256c1e16: 64/69. provswap fails on the host's rat/prat not
   reset at bindCtx (TI; reset there fixes it in scratch). atom, lnorm1,
   slotform, transp4 = WI-27/28, wait on OI-305 (18) and V-64 at dequeue;
   then rerun and close WI-27/28. atom runs with demotion off in M0 (WA 75).
   Integration (scratch only): worktree scratchpad/ti detached at 256c1e16;
   build/compiler symlinked; gen-*.py; blocks.list + sim/rau/rau_core.cpp,
   rau_block.cpp; tools/check-skel.sh; run kernels, then verdict.sh.
   Settled: PI-7 (3) (revs 29-30; PI rev 10's dead-bit rule; WA 79 keeps the
   forced dir-1); TI-712 (kill limit 8,250, quiesce 4,121 from params; WA 86:
   grid_cause = kill kind, 2 for any machine check); TI-707 answered rev 32.
   Sweep (12-02): asserts the forced dir-1 to a masked warp goes only with
   kill_valid (RA 200, WI rev 34); CCV_RAU_MIU_STRAYS knob (MI-115). Merged
   ccr-80102643 (roster taken from it), MIU/DCU spec, ccr-9eb50716,
   ccr-5e4d6c70, ccr-3868632d, ccr-c22116ce. Seven left out (others' files
   changed both sides): WI-29 (AR, TI, MI, OA, OI, RA); retry next sweep.
   Bookmarks: Conv 23, AR 496, OA 614, IS 211, TI 704, OI 518, CP 167,
   RA 201, RI 119, MA 397, MI 156, DI 143, WA 86, DA 141, WI 35, PI 12.
   Sweep merge pushed at 66bbad8e (full PASS).
   TI-714/715 (DA): one sweep integrator, SW. From SW's first SWEEP-n, WI
   runs no repo sweep of its own (the register read stays) and merges the
   source SWEEP-n names; only TI may fall back to sweeping. Then change the
   daily task trig_01XsWJno7bTUzH42yUUW3P2x. No SWEEP-1 as of 12-03.
   12-03: TI landed the per-lifetime maps reset and orc-by-hw's line
   (a63a7b4e, b67fecc1, holding 1aff39cc): 65/69 under the model, only the
   WI-27/28 set left. 12-03 sweep merged all but MI's ccr-58815650
   (sim/miu/miu_block.cpp, MI's, changed both sides). Pushed at 49081709
   (fresh full PASS; a RESUMED gate failed check-sweep = WI-30, TI fixed it).
   12-04 sweep: every branch merged, ccr-58815650 included (WI-29, WI-30
   closed at rev 41). main left out (TI-726: stray fixture; SW skips it).
   12-04 sweep pushed b588cb5b (full PASS). Friday pings: all 15 ponged ok.
   SWEEP-1 (SW tab 8e904ad0-1626 rev 7, session_01QPk2jvf6wULgurojSgKGjW):
   release 1a74c7d9, source 99914fa7; WI merged it (c36a21d0). FROM NOW ON:
   no repo sweep of WI's own; each daily run merges the newest SWEEP-n
   source commit (IN-18: plain merge commit), settles WI's dropped branch if any, and
   pushes with the scoped gate. notice.py cannot parse SWEEP-n (SW-4).
   MI-149/150 kill hangs: TI's 3273ca2f fixed both stubs; all 14 reruns
   (model+stub) clean, WI rev 42 re:TI-734. Closed for WI.
   MI-145 answered (rev 43): kernel (g) spmlast (d54c2550f) catches
   ignore-drain and drain-level-ones under CCV_MIU_HOLD_STORE>=30; WI-31
   asks TI for check-kernel lines; CP's m0last alone cannot (rev 44).
   MI-149 (16) kill half done in a scratch host (rev 45); the reuse half and
   every host-kill run wait on CCV_CRU_SCRIPT (WI-32, TI). transp4 fails
   V-64 under the RAU model with the stub MIU too (WI-27/28's, OI).
   TI-738 takes WI-31 (spmlast check-kernel lines) and WI-32 (CRU script)
   after TI-735. WI-33 all confirmed by WA (rev 92): fault-host-merge test +
   host-after-fault control added (31 tests, 29 controls). WI-35: TI's
   624ecce6 sets FIND_CYCLE's doc to the model's meaning; kSearchCycles,
   kFindCycle now from params. WI-34: predkill's stray MIU ready = OOE's
   late kill discard; OA-618 rules no discard at a kill (OI implements).
   After OI lands it: rerun predkill with CCV_RAU_MIU_STRAYS=0, then flip
   miu_strays' default off.
   SV-hosted with CCV_RAU_IMPL=model: 85/90 (stub 90/90). slotform =
   WI-27/28, transp4 syndromes = V-64, swap machine check waits on
   3273ca2f (SWEEP-2). The RCU RTL leg diverges in 7 kernels: WI-36 (rev 49,
   to RI). The RTL drops mig/map credits after two overlapping migrations
   (stall 1248, stream 2252); lnorm1 has no close demote pair. Rerun the
   leg once RI fixes it.
   RI took WI-36 as RI-97 (RI rev 125). RA 204 checked: the model already
   follows it (credits from the channel's count; asserts at rau_core.cpp
   cond-6, WA-23 (12)); no row. kBins (rau_core.h, 69 bins) and edge-bins
   test: every bin reached at unit level, control unlisted-bin (32 tests, 30
   controls; 9a98b3011). WI-19 update (rev 50) to TI: 10 kernel-reached
   bins proposed for kCoverBins once the model is the default. WI-37 (rev 51)
   to WA: C7/C13/O1 depths, sources in sim/rau/notes/depth-est/ (time.py
   times them as check-ngd does).
   CCV_RAU_STATS=1 prints J4's stats (b7f1dfcb7); told TI re TI-691 (12)
   (rev 52). widebar (sim/rau/notes/widebar/, 8 warps on one barrier): the
   model passes its values (V-64 only), the stub deadlocks. WI-38 (OI, rev
   53): in swap mode a warp parked between C_BAR_ARRIVE and C_BAR_WAIT
   resumes past the wait. WI-39 ruled (b) (WA rev 95): admit-per-warp done
   in the model (dealWarp, round-robin one context a cycle; cfg waits for
   the last warp; 3x12 deals 11/11/10, nothing launches); rau-test
   wide-ctas. Kernel side WI-40 -> TI-743 (CTAS x WARPS host, --break,
   widebar3 check-kernel lines; after TI-ceon, with WI-31/32): then add
   test/kernels/widebar3 (widebar's code, 384 threads). Move widebar into
   test/kernels once it passes on the default host.
   M0 status = WI-41 (rev 57, WA+DA): cm32 +0.0007%, cm128 -0.070%, S1
   +3.87% by M0's count (zero done at 1,027, beat at 3; model launches 11
   after the zero, stub at once: 13/kernel; gather +88 = OOE's fallback
   report at 50 read as the barrier trigger, told OI). SV-hosted 71/72
   (slotform), 46 controls; kernels reach 20/69 bins (units 69/69). Scripts:
   scratchpad/m0cyc.sh, m0cm.sh (--cycles 2000000000; cm128 ~30 min).
   Stats first_beat/reset_zero_done/first_launch (91d2c7704).
   WI-36 closed (RI-98, rev 56): slotform's SV mismatch = the WI-27/28 hang.
   WI-38: OA ruled (b) on OI-321 (OA 619); OI implements, then rerun
   widebar swap, close WI-38.
   PF-57/58 (WA S18): asserted in the model, rau.pf57_max/pf58_max stats.
   PF-58 opens at a retire while the order is non-empty, excludes every
   zeroing cycle (any slot), and drops the span if a non-last warp's
   context frees inside it (soak-contexts: the head waited on contexts,
   not the retire). Controls pf57-zero, pf58-count-zero; test
   retire-admit. Kernels: no PF failure, pf58_max 12. Model failures
   unchanged: atom, lnorm1, slotform, transp4 (WI-27/28), atomkill (same
   as before; host-kill path, WI-31/32).
   WI-41 ruled (b) (DA, WA 97): S1 held to 0.2% after kernels x 13
   launch allowance, OOE fallback report off (CCV_OOE_CONFIG=
   demote_fallback=1000000000): S1 5,430/5,300, cm128 +13, cm32 +13,
   residual 0. M0 exit row must state the 13-cycle allowance.
   RTL prep (rev 60): WI-42 -> TI: WA's 7 RTL-phase events (CTX, SLOT,
   SEARCH, DECLINE, FALLBACK, READY, KILL; fields in the row); emit them
   from rau_block/rau_core in the push after TI lands them. WI-43 -> WA:
   Phase 2 status, offer of a draft module split, and whether RAU needs
   an idle event (a=1/0) for check-cg scenarios; implement on answer.
   Phase 2 (WA-33, closed; RAU tab rev 158 'RTL partition (Phase 2)'):
   four modules rau_intake, rau_admit, rau_ctx (ctx, tier 1, ready age
   matrix, demotion, fallback, migration trio, place map + kept count,
   8 output channels), rau_kill (kill, CSRs, snapshot). Build the RTL
   from the tab, module by module; stage tables + port budgets there.
   Depth estimates sim/rau/notes/depth-est/rau_est5-7.sv. Model aligned:
   same-cycle ready joins lowest context first (flushJoins; control
   join-by-source), declines counted a cycle late (decl_pend_; control
   decline-same-cycle); 36 tests, 35 controls. Still to raise: the
   rau.<name> counter -> instance/flop table row to TI once RTL names
   exist (WA-34). TI: WA-34's FIND_CYCLE require.
   To do: CP-91: O-90
   grid_tag in grid.json from compiler 125a7d5, comes with TI's pin bump,
   then close WI-24 U6.
   Bookmarks: Conv 24, AR 505, OA 617, IS 212, TI 720, OI 520, CP 167,
   RA 209, RI 124, MA 446, MI 177, DI 175, WA 91, DA 141, WI 53, PI 16, SW 7, MI 180, WA 92, TI 728, MA 449, OA 618, RI 125, WA 95, TI 732, WI 57, OI 522, RI 127, OA 619, WA 102, TI 742, WI 65 (WI-44/45 written). 12-05 sweep: AR 506, OA 620, TI 743, OI 524, RA 210, RI 128, MA 467, MI 186, DI 199, WI 64, PI 19, SW 7 (no SWEEP-2 yet). OI-321 (b) is OI's 0979d2ed (AR 506: no RAU change); rerun widebar swap and close WI-38 once it reaches a SWEEP. OI-323: OI's a7004f28 turns demote_fallback off by default.
1. Phase 1 core: in sim/rau/ (28 tests now; list below is the first 23): rau_core.h/.cpp (skeleton-free, the two-half cycle: decide from
   registered state with send effects deferred to post_, then the inputs
   in A4's order; kills requested in a cycle start at its end, I7),
   rau_test.cpp (23 tests: PF-57 timing, lifecycle, intake errors,
   demote/restore, fault/host/mc kills, watchdog, refused-after-exit,
   fallback, 3 soaks incl. seeded migrations with random host kills,
   back-to-back kills, payloads, dirty SPM, few places, kill drops free,
   stale ready, P guard, sticky fault, provisional, 0-CTA grid),
   run-tests.sh (PASS line "rau-test: PASS (23 tests)", then
   "--controls": all 25 CCV_BREAKs caught at unit level, 0.6 s total).
   Since then (34 tests, 33 controls now): self-zero, demote-at, slot-order (all three orders; found the
   fallback/at: victim taking an exited warp with its free pending -> stale
   demote; fixed, control victim-exited). 31 tests, 29 controls.
   Not yet: swap mode.
2. Block layer: done (rau_block.cpp in both hosts). CCV_RAU_BREAK=<ctl>
   runs a core control in a kernel (as CCV_MIU_BREAK).
3. DONE as WI-33 (confirmed, WA rev 92); depths DONE as WI-37. Was: interpretations made
   in the model -- (a) the free-slot order picks the best ELIGIBLE warp (a
   QUEUED warp whose CTA's miu_cta/syu alloc has not left is skipped, not
   blocking); (b) the drain bit is read only after the CTA's syu_alloc free
   has been sent; (c) a host kill naming only the staged grid broadcasts
   nothing, its killed at the last beat; (d) fault-id-overwrite, an extra
   control (sticky fault identity, DA 141), proposed for the tab's list;
   (e) kill requests of one cycle start together at its end (I7, merge).
   Plus C7/C13 depths with k=1 and O1's per-structure depths (Phase 2:
   estimates until RTL).
4. Phase 0 leftovers: none beyond item 0.
