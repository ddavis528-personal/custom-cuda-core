# PI open work in full (the front page points here)

The open-work text before step 3b is kept word for word in history.md,
"Open work before step 3b".

## Open work, most urgent first
1. Step 3b-1 of pca_eng (task 21; partition doc section 6, "Step 3b-1 ...
   as built"), uncommitted in the scratch tree /home/user/pca-rd (never
   commit there). It covers the warp map, the restore queue, the tail
   (tc/twh/tu/tv/trd), the pick (pkh/pks/pkx/pko), u_dnxt1/u_dnxt0 with
   dcr/dcr_rst, and the non-ue dones under R5 and R11.
   - Files to copy into main: sim/pca/pca_core.h, pca_core.cpp,
     pca_block.cpp, pca_test.cpp; rtl/pca/pca_eng.sv, pca_div.sv;
     test/pca/eng_tb.cpp, div_tb.cpp, fv_div.sv, fv_eng.sv, run-rtl.sh,
     run-formal.sh; docs/pca-rtl-partition.md. Then commit and gate-push.
   - Model: Config::r11 (CCV_PCA_R11). A demotion closed by its row-16
     write in cycle W pends its done at W+1. The bins done_restore_first
     and done_two_demotions; kRandR11 32; 'O' records; the directed traces
     done_order, done_two and done_two_lo.
   - RTL: div_in ports dinv/dinw/dinh_cp01h from pca_div (dinh_cp03h, one
     hot, enabled by csh_cp02h, a (* keep *) flop copy of cs: CG-5 6.3 NGD
     where the write enable was 8.8). The mutants are DIV_LATE and
     DONE_ORDER.
   - Formal: run-formal does `setundef -anyseq` after `opt -full`.
     fv_eng assumes a warp's row 16 lands once (r16s), because with div_in
     low a demotion never closes. h_map is the induction helper (the map,
     tail and pick idle; each landed row 16 is in exactly one place: a
     queue slot, the write, or r16). pca_eng proves by ind -F 8 in about
     3 s.
   - Checks: check-ngd for pca_div is clean. pca_eng's only NGD-3 is
     dinh_cp01h (13.1 in, 26.1 total), and the budget for it is asked in
     PI-25. check-cg passes on both units. Run-rtl and formal ran again
     after the csh change (see the runs in PI.md).
   - RTL route tried and closed: the worst dinh endpoints are pks_cp02h
     and u_dnxt1's count (13.1 on map, 13.8 on map -r). ABC strashes the
     unit, so a (* keep *) on cv/sok is no cut. And ABC sees dinh (at 0)
     with slack against sok's pbl prefix-OR mask, so it buries dinh. Only a
     flop cuts, which would decide div_in's done a cycle late: a model
     change. pca_div drives dinh from a flop (0 NGD out), so the budget
     wastes nothing.
   - Waits on PI-25 (WA): R11, and arrival 6.0 on dinv/dinw/dinh plus
     required 6.0 on pca_div's outputs. Once WA signs, add both to the
     ngd.json files, recheck ngd, and land.
2. Step 3b-2 (task 22; partition doc section 6, "Step 3b-2 ... as
   built"), uncommitted in pca-rd on top of 3b-1: the ue done, the
   pca_cru_err sender (eov/eop out, eocr/cea in), ce_alert, ue gating
   (ue_go), the deferred spend on all three COMB credits (mgs/dgs/egs,
   eng_copies_gs) and the read's port copies (eng_copies_rd). Backups in
   the scratchpad: pca_eng.pre-keep.sv (3b-1 only), pre-hab, pre-dgs,
   pre-mgs. NGD: 23.5 flop-flop, 11.8 flop-out, only dinh (PI-25).
   run-rtl PASS (35 traces, 12 mutants). Next: formal, check-cg, then
   the kill and the done/cru_err wakes. ccv_pca_cru_err is already in
   the schema; pca_eng's ports reach no top until the PCA wrapper, so no
   TI row yet.
3. Watch IN: run-stats in the gate (re:IN-21), and the SECDED proof
   e93106e7 via a SWEEP (PI-8 (6)).
4. Remove the pca-di and pca-rx2 worktrees, and delete
   build/pca-rtl/orig. The other scratch trees (pca-try, pca-m0, pca-a4,
   pca-dq, pca-comb, pca-rd) are never committed from.
5. Q3/Q9/Q15 scratch, for reuse: see history.md, "Open work before step
   3b", item 1.
