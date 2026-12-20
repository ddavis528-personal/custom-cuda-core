# banklose8: four independent 8-bit loads, one pipe's footprint each, every
# lane one byte of lines 1 KiB apart, all on DCU bank 0 ([9:7]). Two of them
# in one cycle on disjoint pipes would put two first passes on one bank, and
# A2's later slot would lose (l1_bank_loser, drop_bank). Today OOE renames
# each narrow register at position 0 of a row, so every load holds pipe 0 and
# they go a cycle apart (V-60): l1_first_pass=4, l1_bank_loser=0 (MI-219).
# The registers are written full-width first (AR-24's interim, as narrowadd).
        MOVI48     R0, 3                # window 0x30000
        MOVI48     R2, 0
        MOVI48     R3, 0
        MOVI48     R4, 0
        MOVI48     R5, 0
        C_CHWIDTH  R2, 2
        C_CHWIDTH  R3, 2
        C_CHWIDTH  R4, 2
        C_CHWIDTH  R5, 2
        LD_GLOBAL  R2, R0, 0            # 0x30000
        LD_GLOBAL  R3, R0, 1024         # 0x30400
        LD_GLOBAL  R4, R0, 2048         # 0x30800
        LD_GLOBAL  R5, R0, 3072         # 0x30c00
        ST_GLOBAL  R2, R0, 16
        ST_GLOBAL  R3, R0, 17
        ST_GLOBAL  R4, R0, 18
        ST_GLOBAL  R5, R0, 19
        C_EXIT     0
