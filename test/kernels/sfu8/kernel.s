# sfu8: SFU density, one rcp or rsqrt per 8 instructions (RA-256: SFU
# sharing k, priced by OI at k = 1, 2 and 4). One CTA of 8 warps, 256
# threads; each lane runs 256 elements, 16 an iteration over 16 iterations.
# An element is its input stepped (C_ADD) and one SFU op, RCP_U32 and
# RSQRT_F32 in turn (lat class 4), 6 ALU op(s) beside it that consume the
# result; the loop's own three (count, compare, branch) close each
# iteration: 16 SFU ops in 131 instructions, one per 8.19. The
# results rotate over R8-R14; ccv-sim's final state is the check.
        POR        P0, 4, 0             # P0 = all ones
        SRD        R1, 0                # tid
        MOVI48     R2, 1065353216       # 0x3f800000: 1.0
        C_ADD      R1, R2               # x = 1.0 + tid ulps
        MOVI       R2, 4096             # step
        MOVI       R3, 0                # i
        MOVI       R4, 16               # iterations
        MOVI       R5, 1
        MOVI       R6, 0                # acc
        MOVI       R7, 0                # acc2
Lloop:
        C_ADD      R1, R2
        RCP_U32    R8, R1, R1, R1
        C_ADD      R6, R8
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R8
        C_ADD      R1, R2
        RSQRT_F32  R9, R1, R1, R1
        C_ADD      R6, R9
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R9
        C_ADD      R1, R2
        RCP_U32    R10, R1, R1, R1
        C_ADD      R6, R10
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R10
        C_ADD      R1, R2
        RSQRT_F32  R11, R1, R1, R1
        C_ADD      R6, R11
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R11
        C_ADD      R1, R2
        RCP_U32    R12, R1, R1, R1
        C_ADD      R6, R12
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R12
        C_ADD      R1, R2
        RSQRT_F32  R13, R1, R1, R1
        C_ADD      R6, R13
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R13
        C_ADD      R1, R2
        RCP_U32    R14, R1, R1, R1
        C_ADD      R6, R14
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R14
        C_ADD      R1, R2
        RSQRT_F32  R8, R1, R1, R1
        C_ADD      R6, R8
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R8
        C_ADD      R1, R2
        RCP_U32    R9, R1, R1, R1
        C_ADD      R6, R9
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R9
        C_ADD      R1, R2
        RSQRT_F32  R10, R1, R1, R1
        C_ADD      R6, R10
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R10
        C_ADD      R1, R2
        RCP_U32    R11, R1, R1, R1
        C_ADD      R6, R11
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R11
        C_ADD      R1, R2
        RSQRT_F32  R12, R1, R1, R1
        C_ADD      R6, R12
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R12
        C_ADD      R1, R2
        RCP_U32    R13, R1, R1, R1
        C_ADD      R6, R13
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R13
        C_ADD      R1, R2
        RSQRT_F32  R14, R1, R1, R1
        C_ADD      R6, R14
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R14
        C_ADD      R1, R2
        RCP_U32    R8, R1, R1, R1
        C_ADD      R6, R8
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R8
        C_ADD      R1, R2
        RSQRT_F32  R9, R1, R1, R1
        C_ADD      R6, R9
        C_XOR      R7, R1
        C_ADD      R7, R6
        C_XOR      R6, R2
        C_ADD      R6, R7
        C_XOR      R7, R9
        C_ADD      R3, R5               # i += 1
        SETP_LT    P1, R15, 0, R3, R4   # @P0 P1 = i < n
        BRA_PRED   1, Lloop             # @P1 bra Lloop
        C_EXIT     0
