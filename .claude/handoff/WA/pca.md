# PCA open work: Phase 2 (tier 2)

Read before answering PI or writing the PCA tab.

0000. PCA Phase 2 (PI-16 to PI-18), rulings 12-12 (WA revs 148-157):
   - Partition (docs/pca-rtl-partition.md, PI's branch): pca_eng (~11.4k flops under A),
     pca_div (one 1,056-flop FET landing capture), ccv_common_err. R1 rcu_pca_mig PCA in 19
     (RCU 0 / abutted). SECDED: rdata 23.7, so option A: rdata flop per instance s+2,
     syndrome s+3, fix s+4, valid s+4, skid 2 (B refused). Q12 bank busy carries the hold
     (stronger assertion + CCV_MUT_ECC_FIX_LATE). Q13 steady loop 8 (10 is fill): no
     RESTORE_LOOP param. R9 write guard (head waits 5 -> its bank's read yields; D2 6).
     R4b (no read in kv+1). FET (a): div RF read s+1, fet_mig at s+2. R5 waits on RI's
     idle-R control (PI-17, RI's). R7 +2, 0 measured. Q15 rdata DCGE high 75.0%: no skip,
     no waiver; zero-row skip is the pre-ruled remedy if under 75. Restore worst 80 = bound
     on 1000 seeds (958e5a34). Q9 tight ports: SRAM addr 23.9, ce ~22.9.
   - PI-18: (C) ruled: fet_pca_mig stays at CREDIT_DEPTH; capture written/dropped at L+1
     under E14. WA-36 (credits 1, AR 513 yes) withdrawn, unused. Open asks to PI: (i) what
     holds E14 in params (require via TI if none), (ii) kill at L / L+1 drops, ack waits,
     (iii) RF write port free every cycle, 1,056 onto 212-wide RF. Q8 two-way agreement
     accepted (CCV_MUT_DIV_NO_CLEAR; kQueue+1 = MIG_MAX as localparam + elab assert).
   - NEXT: PI builds pca_div then pca_eng (Q8, Q10, Q11); then WA writes the PCA tab's
     partition section after 'Formal (Phase 2)' (m30rdwkg40n.72027), with s+4, R9, R4b,
     FET s+2, (C), the DCGE margin note and RI-102's +13 against the demotion-done bound.
   - WI rev 105: CCV_MUT_PICK_NO_HOLD added to rau-impl.md (with the D RTL). occmo3 via
     lnorm1 under PICK_STAGES=2 (WI raises the TI row). bu registered at rau_ctx (CSR +1).

PI-23 (pca_eng step 1), closed 12-13 (WA revs 166-167; PCA tab revs 97-98):
   receive stage on (write P+1, credit P+2; 7c753387), worsts unchanged
   (restore 80, last row to done 25, write wait 6, kill ack 11); Q2 same-cycle
   row written at C+1 (fv_eng k-induction, CCV_MUT_ENG_Q2_EARLY); adder-free
   row address + ERR_ROW decode in Row arrays. RI-102 sets no demotion-done bound.
