# widebar: a CTA of 8 warps, twice the tier-1 slots, looping on one barrier
# with fewer than 8 instructions between barriers (rau-impl.md section 5,
# the wide-CTA barrier case; WA's cta_wider_than_tier1). Every warp must reach
# the barrier each pass, so at most 4 run at once and the rest must be
# demoted at the barrier and restored: admit-per-warp (a CTA admitted warp
# by warp) and P-on-barrier must deadlock and hit the cycle cap.
        POR          P0, 4, 0             # P0 = all ones
        SRD          R1, 0                # tid
        MOVI         R2, 0                # i
        MOVI         R3, 20               # passes
        MOVI         R4, 1
        MOVI         R5, 0                # acc
Lloop:
        C_ADD        R5, R1               # acc += tid
        C_BAR_ARRIVE 0
        C_BAR_WAIT   0
        C_ADD        R2, R4               # i += 1
        SETP_LT      P1, R15, 0, R2, R3   # @P0 P1 = i < passes
        BRA_PRED     1, Lloop             # @P1 bra Lloop
        C_EXIT       0
