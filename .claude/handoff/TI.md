# TI handoff (top-level implementation)

Updated 2026-12-21. Front page (tier 1, .claude/handoff/README.md); detail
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

## Runs in flight (2026-12-21)
- Tip of ccr-183cc441-doowtf (and infra-6msg93): dd2435f7c. Landed since
  a455a74b8: 2b1b2b918 MONITOR flip on OI 6edee53c4 + pin b79c766 (TI-952);
  9c8c43a46 fanout_copies + DI-297 links ends + copy-drift control (TI-953);
  fcfa1f61f WA-41 require CCV_CG_HYST_QUIESCE > 3 + SI-27 barCompleted via
  ctx_last_; 5cd82da25 syu-kphase-serial break (SI-30) + ccv_ooe_syu_bar
  held / CCV_P_TIMEOUT_BP (SA-32). TI-954 answers all of these (rung SI SA WA).
- Landed dd2435f7c (pins default 2090, dcu=model 1160; OI 7958572d4, MI
  9e54e9490, SWEEP c9a0d266a); TI-959 re:OI-478/MI-247/OI-480 (rev 946).
  OI-480 (PCA b2b restore_bank_turn) did not reproduce there; OI reruns.
- In hand: ti-kwm (worktree /home/user/ti-kwm, gate-scratch/TI-kwm):
  WA-42 schema fabric `dedicated` (SYU's own kill_warp_mask net; gen-top
  port kill_warp_mask_syu; check-top-wiring --mutate-dedicated control),
  Q-42 floorplan line (SA re:AR-596), WI-122 bins. Test, gate, then answer
  WA-42, SA re:AR-596, WI-122; ring WA WI SA.
- Open: WA re:WI-124 RAU CG residue ~22: cr_src count_q/thr_q/pay_o (12)
  + clk/csr_hdr floors (14); measure per flop with check-cg; CG-5 likely
  forbids most (input captures, reset flop): answer with what's feasible.
- Parked: SA-31 swap on gate-scratch/TI-syutop2 (e85d7eb5a, worktree
  ti-fan branch ti-syu2); gate failed in block syu (cg heavy unit for IN;
  ngd budgets, non-flopped inputs, syu_ctx unit for SI/SA). TI-958 (rev 945)
  asked SI SA IN; BIST names proposed there, rows land with SI's port-up.
  SA-33 (B) withdrawn: no credit budgets for SYU (reverted 265103f01).
  Re-merge SI's ccr-7261ed1e-8hpg29 onto TI-syutop2 when SI rings; re-gate.
- SYU directed kernels (not in test/kernels): kernel.cfg dirs in the
  scratchpad, SOURCE=release/kernels/<k>/kernel.s with THREADS/WARPS from
  the pin's launch.txt; CCV_ORACLE_DIR=<o> tools/gen-oracle.sh <dirs>; then
  CCV_SYU_IMPL=stub|model build/skel/ccv-skel --kernel <o>/<k>/oracle.jsonl.
- MI-243 answered (TI-951): MIU-DCU lead_cross pending until MIU's RTL top.
- Queued: DI-276 (2); FA-34; ti-ops SFU batch (TI-845); ti-rs (PI-32);
  TI-840, TI-885, TI-881, TI-844, FA-10; AR 572.
- DI-301 lead-zero fix landed d9073e7c8 (TI-955, rung DI).
- Register: TI tab's last row TI-972 at rev 959. Next TI-973.
  TI-968 (WI-134: kill-cmpl DCU-stub pin 1460, gate-scratch/TI-kc1460
  b3c59e987, rides WI's gate), TI-969 (MI-253: consent, MI moves gather's
  row to IDS=8 in its flip), TI-970 (SYU swap red on CCV-L23 cfcr loop),
  TI-971 (DI-307: three DCU-model keys, gate-scratch/TI-dcupf 2312be1bf on
  b3c59e987, DI gates them), TI-972 (CCV_RST_LAT TI half built).
- Tip bc8a956ba (drain level landed).
- ti-syu3 (worktree /home/user/ti-fan, gate-scratch/TI-syutop3 e4138cfe8):
  gate FAILED only on lint: CCV-L23 u_front.cfcr_cb00h (44 lines; SA signed,
  SI pushes the feedback entry on TI-syutop3) and 12 BIST-port lines (lint
  reads only <top>_ports.svh; IN's fix, proposed, SI-35). Merge both, regate.
  check-top-pure has R2's BIST exception (b039f06a8) + controls.
- ti-rst (worktree /home/user/ti-rst, gate-scratch/TI-rst2 fc4c671c2):
  CCV_RST_LAT = 2, rpt RST_STAGES pipe, gen-top passes it, hosts hold to
  KernelEnd::kRelease, predswap pin 72 -> 74, check-phys raw-reset mutant.
  Local checks clean (kernel 529/531 before the pin move; full rerun at the
  gate). NOT pushed alone: IN's RST-2 global enforces once params holds it.
  Waits for RI's RCU stage (RI-rst), PI's PCA, DI's DCU, OOE's reset (OI or
  AR exemption, IN-164), and IN's check-cg run on TI-rst2. One push.
- ti-dcupf (worktree /home/user/ti-dcupf): DI-307 edits, DI verifies/gates.
- ti-drain worktree idle (build cleared by a reclaim).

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
