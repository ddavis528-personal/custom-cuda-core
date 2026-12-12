# widebar3 (WI-40): widebar's loop as a grid of 3 CTAs of 12 warps, each CTA
# 384 threads on one barrier. RAU deals contexts by whole CTA (WA-2): two
# CTAs fit in 32 contexts and the third waits (admit_wait_ctx); dealt a warp
# at a time (admit-per-warp) they split 11/11/10 and none launches.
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
