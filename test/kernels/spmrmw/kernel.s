# spmrmw: sub-word .shared stores through SPM's banks (AR 371). A bank is a
# ccv_common_rf_1r1w with no byte enables, so a pass that writes part of a
# word reads it on the read port and writes the merge on the write port the
# next cycle (a read-modify-write); a whole word goes straight through.
# Words 0-63 are filled first, 0x5A5A0000 + lane. Then one 16-bit store,
# its lanes' addresses from the table at 0x30000: lanes 0-15 write the low
# half of words 0-15 (pass 0: RMW in banks 0-15), lanes 16-31 two to a word
# all of words 32-39 (pass 1: whole words in banks 0-7, whose write ports
# pass 0's merges hold the cycle after pass 0). Then one byte store, byte 1
# of every word 0-31 (one pass, RMW in every bank). The loads read back
# the merges: the old bytes kept around the new.
        SRD        R1, 0                # tid
        MOVI48     R0, 3                # .global window 3: the lanes' addresses
        LD_GLOBAL_IDX R2, R0, R1, 1, 0  # R2 = lane's .shared address
        C_MOV      R3, R1
        C_SHLI     R3, 2                # 4 tid
        MOVI48     R5, 1515847680       # 0x5A5A0000
        C_ADD      R5, R1               # + tid
        ST_SHARED  R5, R3, 0            # words 0-31, whole
        ST_SHARED  R5, R3, 128          # words 32-63, whole
        C_CHWIDTH  R7, 1                # R7 is 16-bit
        MOVI       R7, 1234             # 0x04d2
        ST_SHARED  R7, R2, 0            # RMW pass, then whole-word pass
        C_CHWIDTH  R10, 2               # R10 is 8-bit
        MOVI       R10, 171             # 0xab
        ST_SHARED  R10, R3, 1           # byte 1 of words 0-31: RMW
        LD_SHARED  R8, R3, 0            # 0x5a5aabd2 (lanes 0-15), 0x5a5aab00 + tid
        LD_SHARED  R9, R3, 128          # 0x04d204d2 (lanes 0-7), 0x5a5a0000 + tid
        C_EXIT     0
