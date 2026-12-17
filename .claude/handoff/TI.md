# TI handoff (top-level implementation)

Updated 2026-12-17. Front page (tier 1, .claude/handoff/README.md); detail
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
Main checkout ti-sw4 = ti-fa24's f36f218de (b6f680f93 + IN b49d6c9b3 merge
+ FA-24 three + TI-855 375d20ebc + FET F15 params d90c6b130 + AR-565);
gate-push job /root/ccv-logs/job-gate-push-20261217-114604-24588.log
(scope ALL), waited on in the background. On PASS: ls-remote both
branches, rm cecmiter.aig, back up gate-scratch/TI-main, tell EI and FA.
78eae0efd FAILED on PI's pca top RTL; kept as branch ti-sw4-pca; PI asked
(TI-857); AR-567: links_split.json's pca no_flop entry stays until PI
flops the ends.
Next push, ti-fa24 past f36f218de (backed up to gate-scratch/TI-main):
376a36f14 FET/DEC model hooks (FI-7 (3)); 859310205 wrong-path id class
(stage 1); f6e89c9e6 wrong path stage 2-3 (FET fetchWrong past a
mispredict, ALU/kImm rows only; DEC encRecord decode, F-ILLEGAL for a word
no row claims, checkEncDecode on every correct-path record; retire names a
wrong uop; controls wp-decode-swap, wrong-path-retire; CCV_WRONG_PATH=0);
5th: skeleton-slots.md regen. Every kernel clean on the model RCU (rowshare
known); lnorm1/ropediv/transp4/pmovdiv clean on the stub RCU. SV-hosted
check was running. Plan and later stages: TI/wrong-path.md.
ti-fa24 since: 7d8ee1060 EI-10 operand roles, 19b928e18 unclaimed
records, 90a1a8ecd sched_attr serial 4 bits (serial[3] at bit 21, W 22;
codes 8 monitor/9 bar init reserved, no row uses them until OI's
SchedAttr::decode reads bit 21), c7e6d3afd SYU stub (kind 1 waits issue &
guard, guard-false lanes answered at once; kinds 4/5 woken at once; breaks
syu-wait-ignores-guard/-never-wakes not yet wired: OOE model reports no
kind 4/5 yet, no kernel has a guarded wait).
ti-rs (branch ti-pca from PI's 55931b3d0): UNCOMMITTED AR 568 links.json
pca no_flop entry + three port budgets + links_split.json; check-links had
2 split FAILs (OOE-bypass kernels list, SV top cor-drop), in triage.
Then a777c8dbe operand_ranges (11 rows, kOpRanges/opRangeBad, ISA-4
once-only quotes + 3 controls, gen-ops 4 mutations; DEC enforcement is
EI's), 54e7828d7 pin 4612bc6 (carries b552bc9 + e6a9217; all kernels clean),
158b1a115 barriers_end (gen-oracle -bar-epochs; SYU stub counts by
(ctaid,id) via Kernel::barCompleted; control syu-bar-uncounted). TI-863
(rev 852) to FI (FI-9 (2) yes), EI, CP, FA. ti-rs dfdee7982 on
gate-scratch/TI-pca (+ split credit_form fix); check-links rerunning.
CCV_W_PC_WINDOW 24 (O-98) waits: it narrows lane_pcs on the pca mig
channels (PI's sim/rtl pca, OI's ooe_rob_w), so it rides FA-8/TI-840.
TI-862 (rev 851) answered RI-112/114, CP-108/109 (pin b552bc9, accept
CP's .s for SA-23 (1)(2)(5)), FA-24/28/29(2), EI-10, PI/AR 568, SA;
notified OI RI CP PI FA EI SA. OI asked to decode serial bit 21 + 8/9.
SA open: WAKE_LEAD (a)/(b)/(c) waits AR/WA; blocks.json:74 already fixed.
Rows: TI-856..861 (revs 845-850), all notified. TI-861 promised:
operand_ranges column (TI writes it from EI's draft; isa one quote or a
list; each quote exactly once in the ISA doc, FA-28), unclaimed records'
masks emitted (kUnclaimedEnc + SV, D12 (10)), serial 4 bits (8 monitor, 9
bar init) and SA's S12 seven kernels in the SYU batch.

## Worktrees
- /home/user/ti-ops (branch ti-ops; tip c0bb6c42b RA-258 sfu_rcu_res
  right-aligned + stub RCU slice-steers; RI's gate-scratch/RI-sfu merged,
  model RCU runs; narrowadd waits on AR 544 (e), RI's half), pushed as
  gate-scratch/TI-sfu2 (the old gate-scratch/TI-sfu is November's, kept):
  59caf4841 ops slots/fet_kind (tested: atom fet_slots_multi 22,
  slots-one caught), 870ec080f RA-253 require, a2db0e312 kill-ack bounds,
  e27cb85fe SFU block (TI-850), d1c3938fc RI-109 (1)-(3), 5d814d4ec lane
  stub any footprint + rowshare (TI-851), cd8022240 ratpos + MIU store
  position (TI-852). RI's RCU model aborts on this
  branch until RI's half (sfu channels + sec_valid secmask, (e)); RI
  merges it and gives back gate-scratch/RI-sfu; TI merges and gates both.
  Test with CCV_RCU_IMPL=stub meanwhile. wait kernel fails on the stub
  RCU (NANOWAIT): pre-existing.
- /home/user/ti-rs (branch ti-rs, on 78eae0efd): RI-109 work tested on
  RI's model (CCV_RCU_FULL_ROW=0/1; --break sec-valid-foot stands in for
  the old sec_valid). Scratch only; delete once ti-ops lands.

## Next, in order (session task list mirrors this)
1. Land: the main gate; then merge ti-ops + RI's gate-scratch/RI-sfu, gate.
   If RI is slow, the non-SFU commits (59caf, 870ec, a2db0) can gate alone.
2. rowshare (TI-852): ratPosOf line committed (86f7689ff, OI-413 consent).
   Waits on RI flipping CCV_RCU_FULL_ROW's default to 0 (packed rowshare
   fails at 1, by design) and OI's 176783b90 (row_shared; unpushed, rides
   OI's next push). Then kernel.cfg OOE_CONFIG=place=4,
   cand_home=0; check-kernel: rowshare row_shared>0, controls
   CCV_RCU_FULL_ROW=1 (gpr_mismatch), chw-row-as-read (miu store data),
   ratpos-ignored (FINAL). All verified locally in ti-rs.
3. SYU stub/schema (SA-10/4/5, OI-402, bar_kind 6 arm/7 init, ops rows,
   AR-537 twake lead; ooe_syu_bar links require vs SA-7(c) unsettled;
   SA-15 (c) moot: IS re SA-15 rules count 1024 is count 0, no 11th bit;
   counted n<32 arrive completes several phases; double arrival counts once).
4. Code image: pin compiler e6a9217 (CP-103; carries bc3e555, O-98),
   CCV_W_PC_WINDOW 24 isa, derives, RAU grid_cause 5 line.
5. TI-840 pc narrowing + timed_only; TI-844 imm_kind 7 clock (OOE COUNTER
   replica, config at idle, skel compare + late-start control), uop_class
   ops.json column + CCV_L_W_CLASS (with TI-842); OA-691 agreed.
6. TI-855 BUILT (0ffe5d1f9 on TI-sfu2; TI-856 rev 845 to EI): isa column,
   kOpEnc/ccv_op_of/ccv_op_enc/ccv_pext, DEC stub decode check, enc-word
   control. Ride it with the FA-24 three (cherry-pick onto ti-sw4). Pooled-
   credit channel form for dec_ooe_uop only if FA rules D10's shared counter.
7. TI-854 (FI-1/FI-3): FET params (I-cache size/ways/line, ITLB, 48-B
   byte queue) once FA gives F13 values; DEC stub sched_attr.branch=0 for
   fet_kind jump once OI confirms OA 688; MIG_WAIT_BOUND after OI's drain
   bound. FA-8 mig beats (4 of 212), FA-10 rest (fet_dec_instr doc, DEC guarded-
   arrive crack, MIG_WAIT_BOUND, ITLB 64->75, FA-17 all_waiting line),
   FET stub wrong-path + inval.
7. CRU: AR 526 BLK_ID OR; SYU parked lanes; monitor via MIU.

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
