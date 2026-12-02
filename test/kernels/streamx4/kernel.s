# stream: the read class's kernel (AR 412 (3)): four one-warp CTAs, each
# reading its own 64 KiB window line after line, eight whole lines an
# iteration, 16 iterations: 128 lines a warp, 512 in all, at 2 MiB and up,
# clear of the testbench's slow regions, so every line pays CCV_TB_LATENCY.
# The loads are summed so each is consumed; the windows hold zeros.
        POR        P0, 4, 0             # P0 = all ones
        SRD        R1, 0                # tid
        SRD        R2, 1                # ctaid
        MOVI48     R0, 32
        C_ADD      R0, R2               # window 32 + ctaid
        MOVI       R3, 0                # i
        MOVI       R4, 16               # iterations
        MOVI       R5, 0                # acc
        MOVI       R6, 1
        MOVI       R13, 128              # 4 lines a load, in words
        C_MOV      R7, R1               # word index: tid x 4
        C_SHLI     R7, 2
Lloop:
        LD_GLOBAL_IDX R8, R0, R7, 1, 0
        C_ADD      R7, R13
        C_ADD      R5, R8
        LD_GLOBAL_IDX R9, R0, R7, 1, 0
        C_ADD      R7, R13
        C_ADD      R5, R9
        LD_GLOBAL_IDX R10, R0, R7, 1, 0
        C_ADD      R7, R13
        C_ADD      R5, R10
        LD_GLOBAL_IDX R11, R0, R7, 1, 0
        C_ADD      R7, R13
        C_ADD      R5, R11
        LD_GLOBAL_IDX R8, R0, R7, 1, 0
        C_ADD      R7, R13
        C_ADD      R5, R8
        LD_GLOBAL_IDX R9, R0, R7, 1, 0
        C_ADD      R7, R13
        C_ADD      R5, R9
        LD_GLOBAL_IDX R10, R0, R7, 1, 0
        C_ADD      R7, R13
        C_ADD      R5, R10
        LD_GLOBAL_IDX R11, R0, R7, 1, 0
        C_ADD      R7, R13
        C_ADD      R5, R11
        C_ADD      R3, R6               # i += 1
        SETP_LT    P1, R15, 0, R3, R4   # @P0 P1 = i < n
        BRA_PRED   1, Lloop             # @P1 bra Lloop
        C_EXIT     0
