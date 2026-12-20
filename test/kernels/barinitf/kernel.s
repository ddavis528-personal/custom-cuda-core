# barinitf: F-BARRIER at dispatch from a bar.init (O-59; OI-454 (2), OA 733).
#
# One warp, a CTA of 2 barriers (launch.txt). The warp stores lane + 100 to
# out[l] (0x60000), so a record precedes the fault, then runs bar.init 2, 8:
# barrier 2 is at the CTA's count, so ccv-sim raises F-BARRIER at dispatch
# and the warp ends there. OOE takes the fault at dispatch with no kind-7
# report to SYU (OA 733), and RAU's bar-count-low check sees the id past
# the allocation. Nothing after the init runs: out1 (0x70000) stays 0.
        SRD            R0, 0                 # thread in the CTA
        ANDI           R1, R0, 31            # lane
        ADDI           R3, R1, 100
        MOVI           R10, 6
        ST_GLOBAL_IDX  R3, R10, R1, 1, 0     # out[l] = 100 + l
        BAR_INIT       2, 8                  # id 2 at the count of 2: F-BARRIER
        MOVI           R11, 7
        ST_GLOBAL_IDX  R3, R11, R1, 1, 0     # never runs
        C_EXIT         0
