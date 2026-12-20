# atomhold: warp w adds 1 to word 2w of one line from every lane (32 passes
# apiece, one lane a pass: AR-21, V-72), then both load word 1 of that line,
# which no atomic writes. Each warp's own word keeps its old values
# independent of the warps' interleaving. A load waits while an atomic's pass holds its
# line (V-72, line granularity), so one warp's load reaches A2 under the
# other warp's passes and waits (atomic_hold_wait). Every stored value is
# independent of the warps' interleaving: each counter ends at 32, and each
# thread stores the word it loaded (77). Window 9 at 0x90000 the line;
# window 10 the loads, at +4 tid.
        SRD        R1, 0               # tid, 0..63
        MOVI       R0, 0
        MOVI       R9, 9
        MOVI       R10, 10
        MOVI       R2, 1
        SHRI       R5, R1, 5           # warp
        C_SHLI     R5, 1               # word 2 warp
        ATOM_ADD_G R3, R9, R5, 1, 0, R2 # [0x90000 + 8 warp] += 1
        LD_GLOBAL_IDX R4, R9, R0, 0, 4  # word 1 of the counter's line
        ST_GLOBAL_IDX R4, R10, R1, 1, 0
        C_EXIT     0
