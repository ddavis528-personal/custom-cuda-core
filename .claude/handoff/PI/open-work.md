# PI open work in full (the front page points here)

The open-work text before step 3b is kept word for word in history.md,
"Open work before step 3b".

## Open work, most urgent first
00. fv_eng's kill on the write side (FV_KILL), task 33: kills free with
   their epochs; write_live, credit_exact, ack_quiet, ack_epoch, ack_falls,
   with helpers h_kill (kq_ok; seen2&~tvs&~sdm==0) and h_ack (kc==0,
   mcr at reset). Proved by k-induction in ~486 s (run-formal sets
   IND_T=900); controls KILL_HELD_LIVE, KILL_ACK_HELD and witnesses
   reach_drop/ack/kill_live/drop_held fail. Two RTL fixes: ku_en=kl alone
   (ku garbage after reset), Q2 marks only a live slot (ms ~sdk; pm left on
   a slot hd popped). Per-assertion induction triage: $S/diag1.sh (see
   rules.md). Pushed with the gate after this item.
0. TI-857, in /home/user/pca-top (uncommitted). TI merged gate-scratch/PI-pca
   (94f6d0bd5) and its gate failed: (a) CG-1 rstd_cr02h_n, kec_cp01h;
   (b) RST-2 (eng, pcsr at cycle 2, the rest at 1); (c) block budget 283 >
   276.4; (d) no_flop ends not straight into a flop; (e) check-kernel's
   pca-kill-keeps-late control no longer failing. Fixed:
   - (a, b) one reset stage rst_cr01h_n in pca_eng and pca_csr; kec is
     pca_eng's kept keo_cp01h. (c) dqh enable; div_coh a wire off div_cw:
     253 of 275.6 ($S/cgblk2.txt). (d) fdp/fv entry flops, fvo_cp01h a kept
     copy for pca_csr's fvc; qin = rv|cv|cw. The three credit ends (eocr
     8.7, focr 12.0, docr 9.5 NGD) can't take a flop (ccv_common_cr_* use a
     credit on arrival): ask TI for port-credit budgets (AR 487 precedent)
     or AR to drop them from no_flop. Block check with $S/links-ti857.json
     (TI's links minus sfu): $S/blk-ti857b.txt, only those three fail.
   - (e) was a real early ack: killQuiet() ignored the kill held in the
     new entry flop killd_, so the skeleton's killOut acked in the mask's
     cycle. Fixed in sim/pca/pca_core.h (killQuiet = !kill_pending_ &&
     !killd_). transp4 at CCV_DCU_UE_INJECT=2: clean passes (pca_kill_drop
     4), --break pca-kill-keeps-late gives "no ack at its epoch from pca".
   - Model tests 60, run-rtl, lint pass; check-kernel passes but for
     pca-top's own params/links.json (no_flop[1], TI's fix to land).
The text of items 1-2 for steps 3b-1 and 3b-2 (landed) is in history.md,
"Open work items 1-2 before the kill".

1. Landed, SCOPED PASS, pushed as a2acbe1b8; PI-27 closed (PI rev 66).
   The pca_eng kill (task 23), built in the scratch tree /home/user/pca-kill. Files: rtl/pca/pca_eng.sv, pca_eng.ngd.json; sim/pca/
   pca_core.cpp, pca_core.h, pca_test.cpp; test/pca/eng_tb.cpp, run-rtl.sh,
   run-formal.sh, fv_eng.sv; tools/check-pca-unit.sh (MIN 58);
   docs/pca-rtl-partition.md (Step 3b-3). The model half (lazy drop,
   quiet_q_, dead_pop_) went out as 0e55743d0.
   - RTL: lazy drop. A dead row is read and dropped at s+4 or in the skid.
     b1l counts live skid pops only; b1n adds dpp (a dead s+4 pop). The ack
     comes from kqa -> kqq -> kq -> kqf -> kfin -> ack_q, on the model's
     cycle. Mutants: KILL_EARLY_ACK, KILL_SENDS_DEAD, KILL_NO_RESTART.
   - The tail at the kill: a killed row's ue at K+1 loads B as a live one
     (ldb = ue_now & !d4, no kill on the path; NGD-1 was 27.6 through
     klm -> d4k -> uek_now -> ldb); its entry leaves at K+2 (tkd).
   - CG: pkh on |pd | |dqh | w16v | |trd; twl_en for twh/tu (eng_t_twl);
     w16h on hk & hr[WR-1]; dm on kl | (cl & |dm). 231 of 236.0.
   - NGD: 24.0 flop to flop; km 17.0, cp 17.4, mocr 13.3, kv 12.0 in, under
     WA's signed arrival 6.0 (re:PI-27, WA rev 188). km has 0.6 of slack
     at WA's 24.4; past 25 the pre-ruled remedy is to register the decoded
     mask and drop at K+3 (the worst ack, 14 of 28, absorbs it), then rerun
     the kill benches; the R4b bubble moves with it.
   - run-rtl: 112 traces (35 restore, 77 kill), bins kills 56, acks 55,
     dropped 154; all 18 mutants caught.
   - fv_eng assumes no kill (`assume (!kv)`), with h_nokill as the
     induction helper. Proving the kill is future work.
   - Model control pca-dead-clears-at-ack (WA re:PI-26 (4)); model tests
     58/58.
   - After the push: close PI-27 in the PI tab.
2. Landed, pushed as 8db136b0f; PI-26 closed (PI rev 66).
   PI-26 close-out (task 24), built in pca-kill. WA confirmed (ii) at
   re:PI-26 (2), WA rev 187: the dead bit clears at the warp's next
   direction-0 command. Done: the Bench's dead-lifetime assertion
   (deadLandCheck: lifetimes counted per warp's direction-0 command as
   demote() queues them; a killed lifetime's row or state landing once a
   later command is taken fails) and its control pca-dead-state-past-cmd
   (relaunchAfterKill's `late`: the killed state held at FET 3 cycles past
   the command); MIN 59. pca_div's dlead/dcap ports and their flops gone,
   with fv_div lead_exact, div_tb's dlead check and run-formal's entry;
   partition doc updated. pca_div: NGD clean, CG 15 of 27.4 auto-waived, 0
   open. Committed in main on the kill and gated with it; close PI-26 once
   pushed.
3. The done and cru_err wakes (0a873336e) and the clock enable (task 25),
   landed as 35f87747d, SCOPED PASS (the first run failed lint on a
   one-line always_ff in test/pca/fv_div.sv: lint test/pca too).
   - qsc_q_cp03h, pca_eng's quiesced flop to ccv_common_clk: the NOR of
     every work valid, the leads, the kill's pends and an epoch not taken,
     credits not home (qcr: no credit input carries a wake), the alert
     terms and pca_div's dbz. New ports: fv_cp00h, dbz_cp01h, ke_cp01h,
     qsc_cp03h (eng); ke_cp01h, dbz_cp03h (div). Kill epoch kme/kde.
   - Lesson: `if (rst) q <= 0; else q <= ...` split by `ifdef gave check-cg
     an open (non-budgetable) CG-1 "enable rst_r02h is not named _en";
     the mutant goes on a separate assign, the flop in begin/end.
   - eng_tb --gate H and --cr-lag N, the lost-input check on a closed
     edge; mutants QSC_STUCK, QSC_NO_CREDIT (needs --gate 1 --cr-lag 6),
     KILL_NO_EPOCH (gated); div_tb gated and DIV_KILL_NO_EPOCH.
   - CG: pca_eng 235 of 236.1 auto-waived (1.1 left: the next ungated flop
     needs a gate or a trade); pca_div 16 of 27.4. NGD 24.3 flop to flop.
   - Not yet: the block top rtl/pca/ccv_pca.sv with ccv_common_clk itself.
4. Watch IN: run-stats in the gate (re:IN-21), and the SECDED proof
   e93106e7 via a SWEEP (PI-8 (6)).
5. Remove the pca-di, pca-rx2, pca-rd and pca-kill worktrees, and delete
   build/pca-rtl/orig. The other scratch trees (pca-try, pca-m0, pca-a4,
   pca-dq, pca-comb, pca-rd) are never committed from.
6. Q3/Q9/Q15 scratch, for reuse: see history.md, "Open work before step
   3b", item 1.
