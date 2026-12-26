# remtwo: two cracks wider than the credited lanes, on one warp, for DEC's
# remainder rule (D15 rev 75: the head state a cycle late, so a crack placed
# in part offers its remainder two cycles later). The chwidth.multi of
# sixteen registers is sixteen uops; the ld.pred over P0-P3 is four. Under
# CCV_DEC_LANES=L (lanes L and up uncredited, EI-28's withheld credits) each
# goes in k = ceil(n/L) placements over 3k - 2 cycles, which DEC's own
# end-of-run check holds it to (sim/dec/dec_block.cpp, atEnd).
        SRD          R1, 0              # lane index
        MOVI48       R3, 9              # predicate frame window, warp-uniform
        SETP_LT_NPI  P0, R14, R1, 8     # lanes 0-7
        SETP_LT_NPI  P1, R14, R1, 16    # lanes 0-15
        SETP_LT_NPI  P2, R14, R1, 24    # lanes 0-23
        SETP_LT_NPI  P3, R14, R1, 4     # lanes 0-3
        ST_PRED_G    15, R3, 0          # P0-P3 to the frame
        CHWIDTH_MULTI 65535, 0          # R0-R15 to 32 bits: sixteen uops
        LD_PRED_G    15, R3, 0          # P0-P3 back: four uops
        ST_PRED_G    15, R3, 16         # and out again, to compare
        C_EXIT       0
