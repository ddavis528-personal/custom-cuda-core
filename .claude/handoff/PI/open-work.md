# PI open work in full (moved word for word from PI.md, IN-35)

## Open work, most urgent first
0. Pushed bb86598b (push 3: Q2_EARLY, with_cmd, docs) after 7c753387
   (SCOPED PASS 33/33): dbffdb9b DI-223's fix alone
   (pca_stats counts a killed row's bank wait before its drop, under its
   own command; re:DI-223 rev 50, DI notified), a7f75585 pca_eng's formal
   proofs (test/pca/fv_eng.sv: shadow ring + 7 helpers h_*, all assertions
   at once; 4 warps; prove() now tries ABC `fold; orpos; strash; ind -F 8`
   and, if the step closes, `bmc3 -F 56` as the base, both or neither,
   then PDR; job 98 s), 7c753387 rx on by default (CCV_PCA_RX=0 off),
   bins kill_in_rx/row_with_cmd, MIN 57. re:PI-23 to WA (rev 49, notified):
   (4) the ERR_ROW decode, suggested for the tab. Under way: push 3 =
   scratchpad p-eng.patch + p-q2e-formal.patch (Q2_EARLY mutant, eng_tb
   with_cmd, run-rtl wc >= 1, partition doc, econtrol q2_early on
   write_after, caught at frame 6). Next: item 12 wake lead check
   (pca_rcu_mig), then step 2 (SECDED decode). Scratch worktrees pca-try,
   pca-m0, pca-a4, pca-dq, pca-comb, pca-rx2, pca-di: never commit there;
   remove pca-di and pca-rx2 once push 3 is out.
0a. NEXT: pca_eng's read step (task 18; partition doc section 6 re-planned
   in efd8b5ef, unpushed): read/pipe/decode/skid/send in pca_eng, not a
   module of its own (the decode's 104 ungated flops are pca_eng's 2%).
   Model to mirror: pca_core.cpp takeCmd (dir 1, queue kQueue 3), readRow
   (ue stop, R4b kv_late/kv_q, R5 t_cmd, FET gate on row 0, B1 read-ahead
   avail + read_ahead > pipe + skid, bank turn, R9 guard), sendRows/sendRow
   (skid head first, then s+4 row; a ue row as read if sent at once),
   check() (per-slice flips), the FET send at s+2 (fet_can). Plan:
   (1) pca-test --restore-trace: landings R/C plus credit returns (rcu
   cred, fet_can) and expected events (reads B, sends S, FET F, ECC E);
   no kill yet. (2) RTL: dir-1 capture into a queue of 3 + next-restore
   register (warp, place, next row), read decision from flops (c, p, q 3-bit
   counters, R3's less-one), per-bank next-address, pipe tags s+1..s+4,
   rdata flops per instance at s+2 (one enable per bank), syndrome flops at
   s+3, fix at s+4, ECC event flops, skid 2 x 1,034, cr_src for pca_rcu_mig
   (FLOPPED 0, AVAIL COMB as rcu_mig's u_dm_src) and pca_fet_mig (RF read
   at s+1, send s+2), ue stop. (3) eng_tb: behavioural SRAMs (rdata 2
   cycles after ce), flip injection, RF model; mutants ECC_FIX_LATE,
   SYN_BANK, a late-wake one (item 12) once the wake exists. (4) cg/ngd
   units, then fv_eng: Q3 miter (bounded 24) + Q12 hold assertions.
   Dones, the map's other half and the kill stay steps 4 and 5; the bench
   ignores the model's dones until then.
0b. IN-43 (IN rev 36, Daniel's CCV-L31: no wire/reg, declare then assign;
   benches and packages may keep initial values): on IN's 76fbb8098 only
   (origin/ccr-3b6f25a5-rzr9cy), not in a SWEEP yet. Once a SWEEP carries
   it: tools/split-decl-init.py on rtl/pca + test/pca (41 entries: 31 + 10),
   drop PI's rtl/v95-ratchet.json entries, fix CCV-L23 tags it flags,
   rerun run-rtl, run-formal, cg/ngd units, gate-push, answer IN-43. Write
   pca_eng in L31 style from the start. TI 783 closed PI-1/4/8/12 (PI rev 46).
1. pca_div (WA's (C), rev 157; WA-36 withdrawn): rtl/pca/pca_div.sv with
   test/pca/{div_tb.cpp, cg-build.sh, cg-units.json, run-rtl.sh, fv_div.sv,
   run-formal.sh}; docs/pca-rtl-partition.md "As built". run-rtl: random
   PASS with 8 bins, 32 model traces (pca-test --div-trace), control ahead,
   mutants NO_CLEAR and DROP_KEEPS_CREDIT. check-cg and check-ngd pass on the
   unit (13.6/9.0/11.2, Yosys 0.71). run-formal: 9 PDR proofs at full
   params, 3 controls, 5 reach witnesses, on Yosys 0.71/ccv_slang (free
   inputs are top ports, since slang ignores (* anyseq *) on a variable; a
   target must name an existing assertion; a constant-folded one goes to
   dprove; the reset flops start in reset by setattr init; the shadow
   decides in pca_div's stage, so the invariant is plain equality). Model: 55 tests (R10 kill tests, divOpen/deadMask/mapPlace,
   the trace writer). Next: PI-20 to IN (a gate section for run-rtl.sh;
   map rtl/pca and test/pca in gate-scope). Then pca_eng (Q10 flop deltas;
   Q12 assertions, mutant CCV_MUT_ECC_FIX_LATE; Q3's bmc-depth comment;
   Q8's two-way agreement in the harness holding both; the busy port
   dlead/dcap). WA rev 158 (re:PI-18, re:PI-19): pca_div final on (C);
   PI-19 amended: CCV_RAU_MIG_MAX derives CCV_TIER1_WARPS (1 at CONC = 0),
   CCV_PCA_RESTORE_QUEUE 3 with require QUEUE + 1 >= MIG_MAX (>=, not ==),
   the two ORDER_SLACKs derived, require >= 0. Once TI adds them: the
   model's static_assert (>=), kMigMax from the param, E14 check in the
   model; pca_eng's elaboration assertion (>=) when pca_eng lands. R5 on by default when RI's control lands. MIN in
   check-pca-unit 45 -> 55 on a push that runs ALL anyway.
   Q3/Q9/Q15 scratch (never commit; reuse for rtl/pca):
   - Q3: /home/user/pca-m0/scratch-q3 (pca_ecc_slice.sv, miter.sv, *.sby;
     PATH=tools/shim). Data miter: ABC bmc3 -F 24 on sby's
     model/design_aiger.aig (sby's abc-pdr wrapper crashes, KeyError
     'asserts', after writing it; run yosys-abc by hand: read_aiger; fold;
     strash; bmc3), -DENV_AS_GUARD. Hold assertion: cvc5 k-induction
     depth 8 with invariant pend0 == (v3&~b3)|(v4&~b4).
   - Q15: pca-m0 rtl/pca/pca_ecc_row.sv, test/pca/tb_cg_pca_ecc_row.sv,
     test/pca/cg-units.json, test/pca/q15/*.stim (scratchpad
     q15/extract.py). check-cg --unit pca_ecc_row: medium 87/93%, high
     75.0/75.0%, random 100%.
   - Q9: SRAM addr in-side 12.9, out-side 12.1 (estimate 11); RF addr 8.7,
     rdata launch 15.2.
2. COMB + restore-bound: done as 67b7c4e8 (in the same push as pca_div).
   pca_stats.py now counts restore_bank_turn for a restore a ue stops
   between two reads (the next row's waits up to the ue being known; the
   model counted it, the script saw only reads). check-pca-stats PASS
   (48 runs, 3 controls). pca-comb is scratch; remove when convenient.
3. TI-784 (TI rev 774): PI-19's params landed on TI's 00efec2a (not yet in
   a SWEEP): ccv::kRauMigMax (CCV_RAU_MIG_MAX, derives CCV_TIER1_WARPS = 4),
   ccv::kPcaRestoreQueue (3, require QUEUE + 1 >= MIG_MAX), the two
   ORDER_SLACKs (0, require >= 0), CCV_RAU_MIG_SKEW 2. Once a SWEEP carries
   it: pca_core.h's kMigMax/kQueue -> the generated names, static_assert >=,
   the E14 check in the model. TI-785 (rev 775): pca-interleave kernel
   control landed (98709252, check-kernel.sh; stream, RAU model, latency
   1000; --break prints RA-28 (b)'s CHECK). Answers PI-13; asks nothing.
4. Watch IN: run-stats.sh in the gate (re:IN-21), and the SECDED proof
   e93106e7 via a SWEEP (PI-8 (6)).
5. pca-try is never committed from. Kill ack worst 7 in stats, 14 in the
   unit tests at K=4, against 28.
