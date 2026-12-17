# rowshare: narrow registers that share a PRF row (RA 255 on RI-109, RA 237
# (d); AR 544 (d)). No OOE_CONFIG, so OOE packs: a narrow register takes its
# slice of a row, and a write must touch only its own sections. (a) R2 and
# R3, 16-bit, both live; an add writes R2 while R3 holds 0xbeef, then both
# are stored. (b) R4 to R7, 8-bit, each written once in turn and stored one
# byte each. (c) R8 and R9, 16-bit; R9 holds 0xffff, and R8's widening must
# read 0x00000042 alone, never its neighbour's bytes. Expected values are
# ccv-sim's. Data window 3 at 0x30000; results at +0 and up.
        MOVI48     R0, 3               # .global window 3: byte address 0x30000
        C_CHWIDTH  R2, 1               # (a) two 16-bit registers
        C_CHWIDTH  R3, 1
        MOVI       R2, 4660            # 0x1234
        MOVI       R3, 48879           # 0xbeef
        ADD        R2, R2, R2, R2      # 0x2468, R3 live beside it (rs2 unread)
        ST_GLOBAL  R2, R0, 0           # two bytes: 0x2468
        ST_GLOBAL  R3, R0, 2           # two bytes: 0xbeef
        C_CHWIDTH  R4, 2               # (b) four 8-bit registers
        C_CHWIDTH  R5, 2
        C_CHWIDTH  R6, 2
        C_CHWIDTH  R7, 2
        MOVI       R4, 17              # 0x11
        MOVI       R5, 34              # 0x22
        MOVI       R6, 51              # 0x33
        MOVI       R7, 68              # 0x44
        ST_GLOBAL  R4, R0, 4
        ST_GLOBAL  R5, R0, 5
        ST_GLOBAL  R6, R0, 6
        ST_GLOBAL  R7, R0, 7
        C_CHWIDTH  R8, 1               # (c) a widening beside a live 0xffff
        C_CHWIDTH  R9, 1
        MOVI       R9, 65535           # 0xffff
        MOVI       R8, 66              # 0x0042
        C_CHWIDTH  R8, 0               # widen: 0x00000042, nothing of R9's
        ST_GLOBAL  R8, R0, 8           # four bytes
        ST_GLOBAL  R9, R0, 12          # two bytes: 0xffff
        C_EXIT     0
