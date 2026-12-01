# atomkill: a kill landing while a killed warp's atomic is between its read
# and its write (OA 594, MA rev 362). Two CTAs, one warp each. CTA 0 runs
# a loop of .global loads of one line, so a fatal UE (CCV_DCU_UE_FATAL_AT)
# can land on its read while CTA 1 runs its atomics. CTA 1
# adds 1 from every lane to the word 0x90004, eight times:
# 32 passes an atomic, each a read and a write, so most kills find one
# holding lines. Without a UE the run ends with the word at 256. (One
# atomic warp only: OOE takes two warps' atomics at once as TI-39 pairs.)
        POR        P0, 4, 0             # P0 = all ones
        SRD        R1, 1                # ctaid
        MOVI       R2, 1
        SETP_LT    P1, R15, 0, R1, R2   # @P0 P1 = ctaid < 1
        MOVI       R9, 9                # window 0x90000
        MOVI       R3, 0                # i
        MOVI       R5, 1
        BRA_PRED   1, Lload             # @P1: CTA 0
        MOVI       R4, 8                # n
Latom:
        ATOM_ADD_G R6, R9, R1, 1, 0, R5 # [0x90000 + 4 ctaid] += 1, every lane
        C_ADD      R3, R5
        SETP_LT    P1, R15, 0, R3, R4   # @P0 P1 = i < n
        BRA_PRED   1, Latom
        C_EXIT     0
Lload:
        MOVI       R4, 400              # n
Lloop:
        LD_GLOBAL  R6, R9, 256          # [0x90100]: a hit after the first
        C_ADD      R3, R5
        SETP_LT    P1, R15, 0, R3, R4   # @P0 P1 = i < n
        BRA_PRED   1, Lloop
        C_EXIT     0
