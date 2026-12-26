# TI handoff (top-level implementation)

Updated 2026-12-26. Front page (tier 1, .claude/handoff/README.md); detail
in .claude/handoff/TI/. TI owns the interface (schema, params, rtl/top,
common, clk, macro, stubs, generators, interface/top/skel/kernel checks).
Main checkout /home/user/custom-cuda-core, branch ti-sw4; pushes to
ccr-183cc441-doowtf and claude/custom-cuda-core-infra-6msg93.

## Rules on every turn (full text: TI/rules.md)
- Push only via CCV_PUSH_BRANCHES=ccr-183cc441-doowtf,claude/custom-cuda-core-infra-6msg93
  tools/gate-push.sh, then tools/gate-wait.sh <log> in the background. No
  PRs, no force-push, never ungated; backup gate-scratch/TI only.
- No bare git stash; never edit a worktree while a gate/check runs; one
  heavy job at a time. Don't delete others' /tmp/tmp.*.
- Commit trailers from the attribution reminder; no model ids.
- Write only the TI tab; notices via notice.py, priority "later".
- No daily task (IN-38): SW's route rings TI for rows; merge each new
  SWEEP-n source before pushing.

## Runs in flight (2026-12-26)
- Tip of ccr-183cc441-doowtf: d28c10bb0, the 885d950 pin push (TI-1020).
- GATING: worktree /home/user/ti-ptgt branch ti-pin78 = pin 78adcee (AR 635;
  verify each FA/CP release is a fast-forward of the pin) + IN-189
  receive_budget + FMIN ops row (FI-36) + check-kernel retunes a9741df6d
  (TI-1025: ropediv bins, lnorm1 kept as 885d950's core kernel with its
  launch.txt, transp4 held-wait 874, cm128 discard wait >16/ctl 16 by
  OA 795). The first gate failed only check-kernel (code shape). On land:
  row re AR 635/CP-131/IN-189/FI-36, ring FA CP AR IN FI; FA rebases
  perf-register floors on 78adcee (AR 633).
- Streaming oracle (TI-1024, FA rev 257, FI rev 96), next after the pin:
  worktree ti-f18 branch ti-orcstream. Measured pathtrace-prod 1 warp:
  load 1.31 GB (1.70M recs, ~770 B/rec); 3M-cycle run peak 3.05 GB, so run
  state grows ~1.75 GB too. Plan: per-record index + parsed window dropped
  past every consumer; per-register snapshot at the window front for
  laneValue; trim per-seq run state. CCV_ORACLE_WINDOW=all equivalence and
  a drop control; FI's flat-RSS check cm128priv N=1 vs N=2.
- DEC model default (EI-52, TI-1027): FA rev 259 confirmed M0; waits on
  EI's remTwo microtest and FA's answer on EI-53 (which DEC form). Shape
  of 024b0215a + gate-scope sim/dec -> rcu_ls (name IN). Gate after pin.
- OI open: TI-1022/1023/MI-268 pathtrace-prod stale P1 (OI's); TI-1025's
  parked resume_pc 10ac vs 1088 under 78adcee layernorm at demote 352.
- Bypass (AR 636; RA-288; RA 289 Daniel: slot = age - INT_BYP - (class
  lat - LAT_LANE), dp2 age-4): TI's side gate-scratch/TI-ibyp-one 4e911fbc8,
  lands in OI's oi-ibyp with RI's b9e97359a (TI-1026). Then check-kernel:
  lnorm1 lat_lane_byp=3 refused, byp lat_lane_byp_int=3 passing.
- dp2 ops rows once O-44 is in a pinned release, with laneSlotOrigin's dp2
  branch and a dp2 bypass_group code named to RI (RI-147).
- CCV_LAT_BYP_PEN_INT_FP 2 -> 0 with the rendep CT literal, once OI says
  af729b43d landed (OI-511/521). gate-scratch/TI-ckpt 5e670c921 rides OI's
  push (OI-515/516); name its landing commit to FI.
- After a branch switch in a worktree, rerun every tools/gen-*.py and rm
  build/skel, build/portdump before check-skel (sim/generated is ignored).
- The main checkout (ti-sw4) is what the compaction hook prints: keep it
  fast-forwarded to the pushed tip.
- Register: TI tab's last row TI-1027 at rev 1014. Next TI-1028.
- Older in-flight notes: TI/history.md.

## Next, in order (session task list mirrors this)
1. CLAUDE.md start lines: LANE (RA, docs/lane-arch.md) and SYU (SA,
   docs/syu-arch.md); LI/SI reserved (DA rev 150); answer AR-531.
   blocks.json lines for lane (RA-223) and syu (SA-10 d).
2. TI-845 sfu block batch (RA-241..246): on gate-scratch/TI-sfu, RI's RCU
   SW-port change lands in the same push. gen-top parameter-count copies.
3. PCA landing (gate-scratch/PI-pca 94f6d0bd5 + IN b49d6c9b3; pca no_flop
   entries at arrival 6).
4. SYU stub/schema (SA-10/4/5, OI-402, bar_kind 6 arm/7 init, ops rows,
   AR-537 twake lead; ooe_syu_bar links require vs SA-7(c) unsettled).
5. Code image: pin compiler bc3e555 (CP-101 barphase; carries O-98),
   CCV_W_PC_WINDOW 24 isa, derives, RAU grid_cause 5 line.
6. TI-840 pc narrowing + timed_only; TI-844 imm_kind 7 clock (OOE COUNTER
   replica, config at idle, skel compare + late-start control), uop_class
   ops.json column + CCV_L_W_CLASS (with TI-842); OA-691 agreed.
7. FA-8 mig beats (4 of 212), ops.json slots/fet_kind (FA-15), FA-10 batch
   (incl. FA-17 all_waiting line, FA-19 KILL_ACK_BOUND), FET stub
   wrong-path + inval.
8. CRU: AR 526 BLK_ID OR; SYU parked lanes; monitor via MIU.

## PF-63/64/65/66 plan of record (TI-794..798; AR 515/516, DA rev 145)
- Wakes: two broadcast channels ccv_dcu_mwake and ccv_cru_twake (each to SYU
  and RAU): 5-bit context id + valid, find-first, 1/cycle, no credit.
- ccv_rau_dcu_clr: CCV_WARP_CONTEXTS mask, one beat the cycle after contexts
  go FREE (exit bit, kill mask, all ones at machine-check end). No disarm.
- ccv_syu_cru_wait {id, absolute deadline; 0 cancels}; SYU is FET's one
  release source (ccv_syu_fet_rel), with a wake-pending bit; OOE adds two
  retire-report kinds to SYU.
- ARM attribute in ops.json on ccv_miu_dcu_req; params
  CCV_DEMOTION_THRESHOLD_WAIT=128, CCV_RAU_WAKE_LEAD=40 (tunable); Q-59 CSRs
  COUNTER_LO/HI (snapshot on LO read), GLOBALTIMER_BASE, TICK_LOG2.
- PF-66: CRU <100 flops, raised at RAU grid done (MA rev 553).
- Agreed: OA 666, WA 170/172, MA 555. Waits on IS (op names, deadline form)
  and AR (no objection to "to SYU"). Lands as one TI change with gen-*
  outputs and stubs (no deadline fires, DCU stub never triggers, FET/RAU
  take and drop wakes).

## Open work
- IMPL_PINS: later lines win, so miu=model lines go before the
  dcu=model,miu=model pair lines. Scans need check-kernel's RAU exports
  (CCV_RAU_DEMOTE=off RULE=evict CONCURRENT=0 MIG_MAX=64).
- Disk: clear build/ of done worktrees first; scratchpad priv/ and
  ~/.cache/ccache untouched (ask Daniel). Keep ti-ecc/build/synth-cache.
- Pending, in order:
  1. DI e70523520 (PF default on) and 229f1071c (DCU takes PF settings
     only from ccv_cru_dcu_cfg; CCV_DCU_PF_ENV=1 the old read, DI-224 (1)):
     when they reach TI (sweep), rerun check-kernel; dcu=model IMPL_PINS
     may move. TI-788's question is answered; the DI-206 fallback (CRU's
     PF_CTRL write ahead of DCU's first lookup) is not needed.
  2. WI's PCA_LAG control once b5a971992 lands (atomkill RAU model
     TB_LATENCY=1000 DEMOTE=mlc: LAG=3 fails 'the bound is 2', LAG=2 clean).
  3. AR 513 heads-up: PI's fet_pca_mig 1-credit schema row (with IN).
  4. TI-786 (1),(2) to OI: due-epoch-lost, pc_kept_restore recipes.
  5. PI-1/4/8/12 closed out (TI rev 783). Kept: PI-10 RST-2 assertion and
     PI-8 (3) --port-dump u_pca, both once rtl/pca is in the top. caba9fca
     (comment fix) is committed, rides the next gated push.

## In flight / next (in this order)  (pruned 2026-12-12 against the code)
1. Task 118, two gated pushes (brief: scratchpad task118-brief.md, or
   re-run an Explore over sim/skel/kernel.cpp class Rau and sim/rau):
   a. DONE b3bf478f (pin 5979d07). Left: stub kBarriers from out/barriers.
   b. DONE 13a6c0a0 (TI-790): stub whole-CTA admission, context/CTA-slot
      reuse. DONE 46e9ff91 + 63597c1c (TI-791, to WA/WI): host keys
      allocations by EV_RAU_ADMIT (admit_keyed; control admit-evt-wrong-slot);
      CCV_CRU_SCRIPT 'grid <tag> [T= smem= bars= asid=] error <cause>' and
      'launch_enable 0|1', lines under both RAUs + 3 controls. widebar3 stays
      in test/kernels-rau (DEMOTE=off pins can't finish it).
      All-ones tag: WA ruled refused, cause 3 (re:TI-791, RAU tab rev 181);
      WI's model and RTL refuse it since b775471ce (WI rev 117). When that
      arrives with the sweep, add '100 grid 255 error 3' to the model CRU-script
      line (merge the stub-only tagff line into it).
      DONE 957a857e: launch barriers on the descriptor (bar-count-zero).
      Left: zero-CTA grid and two accepted
      grids (need the multi-grid harness, WI-40); spinwarp DEMOTE=off hits
      the cap (spinwarp not in test/kernels yet).
1b. SWEEP-8 merged (dc1a54c4f); CCV-L31 converted (IN-43, SW-10); handoff
   in tiers (IN-35); daily task disabled, not deleted (IN-38; trig_01A8r3ENUjnLyTaNUcc23ZbF, enabled=false). Answer in a TI row after
   the gated push. OA 654 / OI-372: restore_stepback is 0 on provswap,
   atomkill, stream, swap in TI's tree (needs OI c9343941e; streamw32 not
   in test/kernels yet).
3. Blocked, TI-793: AR 392 PT-base CSR waits on a CSR map (Q-47);
   RI-85 (20): RI's lock-step bench covers it now (RI, RA-214); RA wants
   the gated SV run (-DCCV_RCU_SVH_GATE, PCA RTL as RCU's neighbour) once
   rtl/pca is in the top, which closes it, with PI-10 and PI-8 (3);
   AR 371's RF instantiation waits on SPM RTL.
   Done: AR 393 REWIND text, RI-85 (16) pca-row-order (6ab2c74b), OI-187.
   Low: RA re:RI-46 (3) SFU kill variant; RA 148.

## Index
- TI/rules.md: the full working rules, register row payload, long runs.
- TI/history.md: landed work, the old daily task, dropped items (grep it).
- Bookmarks: /home/user/ti-register-bookmarks.json (outside the repo).
