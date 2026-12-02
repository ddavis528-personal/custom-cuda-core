# predkill: committed st.pred drains that outlast a kill (MI-103; MA re
# DI-96 (2)). One warp warms its frame's line, commits a burst of two-
# predicate stores to it (each cracked into two uops, TI-36, and each a
# read-merge-write in MIU), then faults F-RO on a .const store. The fault
# retires behind the burst, so its kill lands at MIU while committed merges
# still wait to issue; their reads leave MIU after the landing. Run with
# CCV_DCU_UE_FATAL_AT past the kill: MIU must answer the withheld read and
# end (control kill-answers-once hangs).
        SRD          R1, 0              # lane index
        MOVI48       R3, 9              # frame window 0x90000
        SETP_LT_NPI  P0, R14, R1, 8     # lanes 0-7
        SETP_LT_NPI  P1, R14, R1, 16    # lanes 0-15
        LD_PRED_G    3, R3, 0           # warm the frame's line
        ST_PRED_G    3, R3, 0
        ST_PRED_G    3, R3, 8
        ST_PRED_G    3, R3, 16
        ST_PRED_G    3, R3, 24
        ST_PRED_G    3, R3, 32
        ST_PRED_G    3, R3, 40
        ST_PRED_G    3, R3, 48
        ST_PRED_G    3, R3, 56
        ST_PRED_G    3, R3, 64
        ST_PRED_G    3, R3, 72
        ST_PRED_G    3, R3, 80
        ST_PRED_G    3, R3, 88
        ST_PRED_G    3, R3, 96
        ST_PRED_G    3, R3, 104
        ST_PRED_G    3, R3, 112
        ST_PRED_G    3, R3, 120
        MOVI48       R4, 5              # window 0x50000: .const
        MOVI         R7, 77
        ST_GLOBAL_IDX R7, R4, R1, 1, 0  # faults F-RO behind the burst
        C_EXIT       0
