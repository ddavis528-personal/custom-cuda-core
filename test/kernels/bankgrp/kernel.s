# bankgrp: one load whose four lane groups each read one line, the four
# lines 1 KiB apart, so every group leader is on DCU bank 0 (bits [9:7]).
# Lane l reads 0x30000 + 1024 (l / 8) + 4 (l % 8). MIU's A2 eligibility
# drops its first pass (drop_bank) and the load goes by record.
        POR        P0, 4, 0             # P0 = all ones
        MOVI48     R0, 3                # window 0x30000
        SRD        R1, 0                # tid
        SHRI       R2, R1, 3            # tid / 8
        MULI       R3, R2, 248          # 248 (tid / 8)
        ADD        R4, R1, R3, R3       # word tid + 248 (tid / 8)
        LD_GLOBAL_IDX R5, R0, R4, 1, 0  # [0x30000 + 4 R4]
        C_ADD      R5, R1
        C_EXIT     0
