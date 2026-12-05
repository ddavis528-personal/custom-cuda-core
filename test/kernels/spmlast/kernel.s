# spmlast: kernel (g) (WA-19, WA-24 (14) H, MI-145): a .shared store as each
# warp's last instruction, the SPM zero after it. Each CTA first reads the
# word every lane will store (the zero it was admitted to: 0), then stores
# tid+1 there and exits. With the CTAs sharing one place (CCV_RAU_PLACES=1),
# CTA 1 reuses CTA 0's SPM: under CCV_MIU_HOLD_STORE CTA 0's store is
# written after its last exit, and RAU must hold the slot's free and zero
# until MIU's drain level shows it written. RAU's ignore-drain and MIU's
# drain-level-ones then let CTA 1 read CTA 0's value: both must fail.
        SRD        R1, 0                # tid
        C_MOV      R2, R1
        C_SHLI     R2, 2                # 4 tid: one pass
        LD_SHARED  R3, R2, 0            # 0: SPM as admitted
        C_MOV      R4, R1
        C_ADDI     R4, 1                # tid + 1, never 0
        ST_SHARED  R4, R2, 0            # the last instruction's store
        C_EXIT     0
