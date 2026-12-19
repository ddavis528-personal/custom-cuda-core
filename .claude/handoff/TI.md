# TI handoff (top-level implementation)

Updated 2026-12-19. Front page (tier 1, .claude/handoff/README.md); detail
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

## Runs in flight
- FA-8 (Daniel's priority via PI-36), ti-mig = /home/user/ti-mig, scratch
  gate-scratch/TI-mig 8807cc8db. Holds: 37b60bcf7 cr_src pay_o NGD 0 (WI-94;
  its json and message cite TI-919 by mistake: fix to the WI row at landing,
  write that row), FA-8 params/schema/migbeats.h/stubs/adapters in
  fet_block.cpp (FI's terms) and pca_block.cpp (PI's consent), control
  --break mig-beat-order, FA-37 CCV_FET_PRED_BTFN, FI's 8dcade8c3+2eb6bddca
  merged, FI-25 atEnd hook (8807cc8db, TI-922, control --break at-end).
  All checks green but check-sv-hosted's PCA RTL section (8 demotion
  kernels: pca_eng.sv still single-beat). FI ran term (4) clean (FI rev 61).
  WAITS ON PI's pca_eng.sv beat port on a scratch branch: merge, rerun
  check-sv-hosted, then one gate-push of all of it; rows TI-917..922.
- ti-syu (SYU batch, gate-scratch/TI-syubar) parked: waits on OI landing the
  ooe_rename one-hot decl (OA re-sign, OI-446); then regen rcu_dec_pkg.sv
  (build/rcu-rtl/gen_dec, as 31abfd07e) and re-gate (TI-918).
- LANDED 98b99aee3 (TI-911; rung FA EI MI IN DI): FA-32 ccv_op_dec (TI-905's
  role-ordered type, D13 (3) rev 66) + EI-20 info facts + ccv_op_slots +
  --complete (off; FA-34); the makeMiu flip (MIU model default, DA via MA-75;
  told Daniel it rests on MA's relay): check-kernel pca-kill-keeps-late miu
  pin 12->2, refill-no-exec under the stub, gate-scope sim/miu -> rcu_ls.
  Before it d15d7d4d5 (TI-907, MI-221 wrong-path imm sign).
- LANDED 63c12cc39 (TI-913 at rev 900; rung FA EI FI IN): ti-bal, EI-22,
  FA-35 (1)-(3), IN-119; told IN of check-cg's OOM in the miu_* units.
- ti-dec (scratch 4d9b9663a): SWEEP 782156840 merge (a1b6ccbe0; check-kernel
  conflict took the SWEEP's AR 436 block, untested under MIU model), FA-36 at FA rev 118 (84a34f0cf: SETS 128 = 64 KiB on Daniel's
  ruling via FA, no-alias require, LINE_ACCESSES derived = 1; fet_core.h's
  32 is FI's to change). Merged 63c12cc39 (0224100fc); now: build, run
  check-kernel + sv-hosted, gate-push ti-dec, answer FA-36, ring FA.
- LANDED 48463ec75 (TI-916 at rev 903, corrects TI-914; rung WI): cr_src THR_OUT (default 0; thr_q 0.0 NGD at 1; unit cr_src_throut). kv_ca01h 24.8 on this tip: only 0.2 margin until WI lands WI-82. 7980b1d23 LANDED earlier (TI-915, FA-36).
- Next pushes, in order (TI-912, SI-8): after ti-bal and ti-dec, the SYU
  rows (BAR_INIT + wait-phase rows, MONITOR flip; TI-862 (9), TI-872) once OI
  decodes sched_attr bit 21 (DONE: OI-442, 4570baf19; spec in TI/syu-batch.md); then the pin
  to 7596190+ (CP-115, SA; AR-534 rides it). Then ti-ops (SFU batch; OI-431, waits RI's half), ti-rs (PI-32),
  gate-scratch/TI-wait 541f1f227 (code_bounds; waits WI rau_block, MI
  miu_block), pin 7596190+ (SA, CP-115) then AR-534 CCV_W_CODE_IMAGE isa.
- FA-34: rows for the 285 unclaimed records (kernel-reachable first), then
  gen-ops --complete default, before DEC/FET RTL sign-off.
- Queued (low): MI-228, MIU stub wedges on unbounded coremark128 with the DCU
  stub at cycle 306,508 (memop response_within_n every cycle, retired 101631;
  a memop credit never returned); triage with CCV_MIU_IMPL=stub
  CCV_DCU_IMPL=stub ccv-skel --cycles 310000, answer MI-228.
- Queued: TI-885 DEC stub fetch_fault crack + CRU/FET invalidate handle;
  TI-884 controls once OI reads final_exit on waits; TI-881 FET merges.
- Register: TI tab's last row is TI-916 at rev 903 (re:WI-91, THR_OUT landed, TI-914 corrected; rung WI). TI-915 rev 902 (FA-36). EI re:TI-913 (EI rev 54) needs nothing. SW route (TI-910) answered.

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
