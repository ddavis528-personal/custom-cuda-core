# winbank: a launch-slot load whose window fill meets an older load's first
# pass on the same DCU bank (MI, MA-75). The older load's address waits a
# cycle on MULI, so its first pass (H + 1) falls in the cycle the slot load
# reads its window line; both lines are on bank 0 (0x20000, 0x30000), and
# the fill yields (window_fill_bank_wait).
        SRD        R1, 0                # lane
        MOVI       R6, 3                # window 0x30000 ...
        MULI       R6, R6, 1            # ... a cycle late
        LD_GLOBAL  R2, R6, 0            # [0x30000]: first pass on bank 0
        LD_GLOBAL_SLOT R4, 0, R1, 1, 0  # [win(slot 0) + 4 lane]: fills line 0x20000
        C_ADD      R4, R2
        ST_GLOBAL_SLOT R4, 1, R1, 1, 0  # [win(slot 1) + 4 lane]
        C_EXIT     0
