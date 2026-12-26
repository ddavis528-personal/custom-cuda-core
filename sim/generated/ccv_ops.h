//===-- ccv_ops.h - the skeleton's opcode table ------------*- C++ -*-===//
//
// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-ops.py from params/ops.json (RI-21 (4)).
// Edit the source and regenerate; tools/verify.sh fails if this file is stale.
//
// kOps[]: an opcode is its row's position + 1. Included by
// sim/skel/stub.h where the table stood, inside namespace ccv::skel,
// after struct OpInfo, UopClass and the bypass groups: not a header
// of its own.
//===----------------------------------------------------------------------===//
#ifndef CCV_OPS_H
#define CCV_OPS_H

inline constexpr OpInfo kOps[] = {
  {"POR",             kPredLogic,  0, false, true, true, false, false, -1, -1, -1, -1, -1, -1, -1},  // 1
  {"MOVI48",          kImm,        0, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 0},  // 2
  // srd #0 (%ctatid): the immediate is warp_base, and the lane ORs its index.
  {"SRD",             kAlu,        0, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 0, 0, true},  // 3
  {"LD_GLOBAL",       kLoad,       1, true, false, false, false, false, 0, -1, -1, 0, -1, -1, -1},  // 4
  {"MADLO",           kAlu,        3, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 5
  {"SETP_LT",         kAlu,        2, false, true, true, true, false, -1, -1, -1, -1, -1, -1, -1},  // 6
  {"BRA_PRED",        kBranch,     0, false, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsOne, kFetBranch},  // 7
  {"LD_GLOBAL_IDX",   kLoad,       2, true, false, false, false, false, 0, 1, -1, 1, 0, -1, -1},  // 8
  {"C_ADD",           kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 9
  // add under a guard (Format Ap): the guard switches lanes off, and they
  // keep the destination's old value, carried as merge_data (A-33, A-44).
  {"ADD_P",           kAlu,        2, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1},  // 10
  {"ST_GLOBAL_IDX",   kStore,      3, false, false, false, false, false, 1, 2, 0, 1, 0, -1, -1},  // 11
  // O-80's sized forms (DA tab rev 90): the base + index layout, rdata's
  // width untouched; the transfer is the opcode's (xferOf).
  {"SZ_GLOBAL_LD_U8", kLoad,       2, true, false, false, false, false, 0, 1, -1, 1, 0, -1, -1},  // 12
  {"SZ_GLOBAL_LD_S8", kLoad,       2, true, false, false, false, false, 0, 1, -1, 1, 0, -1, -1},  // 13
  {"SZ_GLOBAL_LD_U16", kLoad,       2, true, false, false, false, false, 0, 1, -1, 1, 0, -1, -1},  // 14
  {"SZ_GLOBAL_LD_S16", kLoad,       2, true, false, false, false, false, 0, 1, -1, 1, 0, -1, -1},  // 15
  {"SZ_GLOBAL_ST_8",  kStore,      3, false, false, false, false, false, 1, 2, 0, 1, 0, -1, -1},  // 16
  {"SZ_GLOBAL_ST_16", kStore,      3, false, false, false, false, false, 1, 2, 0, 1, 0, -1, -1},  // 17
  {"C_EXIT",          kExit,       0, false, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsOne, kFetExit},  // 18
  {"MOVI",            kImm,        0, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 0},  // 19
  // sel's qualifier is DATA: every issue-mask lane writes rd, choosing rs0 or
  // rs1 by it. So no enable narrowing, and the predicate rides as pred_data.
  // (Format A always encodes rs2; the sel kernel names R2 for it, which the
  // oracle folds into the rs1 use.)
  {"SEL",             kAlu,        2, true, true, false, false, true, -1, -1, -1, -1, -1, -1, -1},  // 20
  // srd #1 (%ctaid): the immediate is the value; the lane passes it through.
  {"SRD",             kAlu,        0, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 0, 1},  // 21
  // srd #2 (%lanectx, O-64): the immediate is the hardware warp context << 5,
  // the core's index above it; the lane ORs its index, as for #0.
  {"SRD",             kAlu,        0, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 0, 2, true},  // 22
  // srd #3 (%privoff, O-83): the immediate is the private run's offset from
  // local_base in windows, 3 * CCV_LANE_CONTEXTS, the same on every lane,
  // warp and CTA of a device; the lane passes it through, as for #1.
  {"SRD",             kAlu,        0, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 0, 3},  // 23
  // A guarded load (Format Dp): MIU writes the active lanes, and the inactive
  // ones keep their old value through a copy-only op (A-33, A-38).
  {"LD_GLOBAL_P",     kLoad,       1, true, true, false, true, false, 0, -1, -1, 0, -1, -1, -1},  // 24
  // rope's (CP's release kernel, TI-30). The lanes return ccv-sim's results,
  // so a row is the operand shape and where the op runs.
  {"ADD",             kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 25
  {"MUL_LO",          kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 26
  {"C_MUL_LO",        kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 27
  {"C_MOV",           kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 28
  {"C_ADDI",          kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 29
  {"C_SHLI",          kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 30
  // The 32-bit forms with a separate destination (Format A's immediate
  // forms): rd = rs op imm, the immediate in operand slot 1.
  {"SHLI",            kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 31
  {"ADDI48",          kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 32
  {"C_SHRI",          kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 33
  // mad.lo under a guard: as add.p, the guard's off lanes keep the old value.
  {"MADLO_P",         kAlu,        3, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1},  // 34
  // Format C" compares (O-32): no qualifier, every issue-mask lane written.
  {"SETP_EQ_NP",      kAlu,        2, false, false, true, false, false, -1, -1, -1, -1, -1, -1, -1},  // 35
  {"SETP_LE_U_NP",    kAlu,        2, false, false, true, false, false, -1, -1, -1, -1, -1, -1, -1},  // 36
  {"SETP_LT_U_NP",    kAlu,        2, false, false, true, false, false, -1, -1, -1, -1, -1, -1, -1},  // 37
  {"SETP_LT_NPI",     kAlu,        1, false, false, true, false, false, -1, -1, -1, -1, -1, 0, 1},  // 38
  // FP: integer lanes' timing for now, FP's bypass group (OI-16).
  {"C_FMUL",          kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 39
  {"FNEG_F0",         kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 40
  {"FFMA_F0",         kAlu,        3, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 41
  {"FFMA_ACC_F0",     kAlu,        3, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 42
  {"ST_GLOBAL",       kStore,      2, false, false, false, false, false, 1, -1, 0, 0, -1, -1, -1},  // 43
  {"C_BRA",           kBranch,     0, false, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsOne, kFetJump},  // 44
  // pmov.imm: bit n of the immediate is lane n's predicate bit on the issue-
  // mask lanes, the rest kept from the old predicate (RA-19): an immediate
  // RCU writes and merges.
  {"PMOV_IMM",        kImm,        0, false, false, true, false, false, -1, -1, -1, -1, -1, 0, 0},  // 45
  // shfl.idx: each guarded issue lane takes the source register at one lane,
  // active or not (Format G): RCU, which holds every lane's register.
  {"SHFL_IDX",        kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, 0, -1, -1, false, true},  // 46
  // The rest of Format G's collectives (O-85, RA-20; DA tab rev 100, ISA v1.9
  // section 3, CP-76's opcode points). Each acts on its participating lanes,
  // issue mask AND guard, and writes only them. shfl.up/down/bfly read lane l
  // - c, l + c, l ^ c, a source outside 0..31 keeping the lane's own; the _R
  // forms take c per lane from the low 5 bits of the index register
  // ([22:19]), src_arch's second field. vote.any/all and ballot read one
  // predicate, which rides in imm as predicate logic's do (imm_kind 1);
  // unballot is diagonal: lane l's bit l of its own rs.
  {"SHFL_IDX_R",      kAlu,        2, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, true},  // 47
  {"SHFL_UP",         kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, 0, -1, -1, false, true},  // 48
  {"SHFL_UP_R",       kAlu,        2, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, true},  // 49
  {"SHFL_DOWN",       kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, 0, -1, -1, false, true},  // 50
  {"SHFL_DOWN_R",     kAlu,        2, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, true},  // 51
  {"SHFL_BFLY",       kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, 0, -1, -1, false, true},  // 52
  {"SHFL_BFLY_R",     kAlu,        2, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, true},  // 53
  {"VOTE_ANY",        kAlu,        0, false, true, true, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, true},  // 54
  {"VOTE_ALL",        kAlu,        0, false, true, true, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, true},  // 55
  {"BALLOT",          kAlu,        0, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, true},  // 56
  {"UNBALLOT",        kAlu,        1, false, true, true, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, true},  // 57
  // The launch-slot forms (O-45; TI-31): [slot, rindex, scale, disp], the
  // window from launch slot `slot`, so no base register (base -1).
  {"LD_GLOBAL_SLOT",  kLoad,       1, true, false, false, false, false, -1, 0, -1, 2, 1, -1, -1, -1, false, false, -1, 0},  // 58
  {"ST_GLOBAL_SLOT",  kStore,      2, false, false, false, false, false, -1, 1, 0, 2, 1, -1, -1, -1, false, false, -1, 0},  // 59
  // Predicate transfers (O-19, O-62, O-63; TI-36): [mask in quals, rbase,
  // disp]. ld.pred writes its predicate; st.pred reads it as data, renamed as
  // sel's selector is (pdata), never as a guard.
  {"LD_PRED_G",       kLoad,       1, false, false, true, false, false, 0, -1, -1, 0, -1, -1, -1, -1, false, false, -1, -1, true, false, false, false, 0, false, false, false, kSlotsMaskPop},  // 60
  {"ST_PRED_G",       kStore,      1, false, true, false, false, true, 0, -1, -1, 0, -1, -1, -1, -1, false, false, -1, -1, true, false, false, false, 0, false, false, false, kSlotsMaskPop},  // 61
  // The interleaved local forms (O-69; IS-19): [rdata, b] and [mask in quals,
  // b], no base register; the predicate forms crack as ld.pred's.
  {"LD_LOCAL",        kLoad,       0, true, false, false, false, false, -1, -1, -1, 0, -1, -1, -1, -1, false, false, -1, -1, false, true},  // 62
  {"ST_LOCAL",        kStore,      1, false, false, false, false, false, -1, -1, 0, 0, -1, -1, -1, -1, false, false, -1, -1, false, true},  // 63
  {"LD_PRED_LOCAL",   kLoad,       0, false, false, true, false, false, -1, -1, -1, 0, -1, -1, -1, -1, false, false, -1, -1, true, true, false, false, 0, false, false, false, kSlotsMaskPop},  // 64
  {"ST_PRED_LOCAL",   kStore,      0, false, true, false, false, true, -1, -1, -1, 0, -1, -1, -1, -1, false, false, -1, -1, true, true, false, false, 0, false, false, false, kSlotsMaskPop},  // 65
  // A fence (Format E, IS-11): its immediate is the ordering MIU takes. The
  // barriers (O-27): bar.arrive #id and bar.wait #id, the id their immediate.
  // bar.init and bar.wait.phase have their rows, BAR_INIT and BAR_WAIT_PHASE:
  // no kernel the compiler emits uses them (F-118), and DEC refuses what it
  // cannot decode.
  {"C_FENCE",         kFence,      0, false, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 66
  // bar.arrive is also a CTA-scope release fence (AR-505, MA-68 option A):
  // rs_miu with mem_kind fence beside serial arrive, out of the control
  // class, lat_class completion. DEC fills a fence's memop (0xE, global,
  // scope 0 CTA and ordering 2 release); OOE sends it to MIU, retires it on
  // MIU's completion and reports the arrive to SYU at retire. Its immediate
  // stays the barrier id. The skeleton's CCV_BAR_RELEASE=0 restores the
  // arrive with no fence.
  {"C_BAR_ARRIVE",    kBarArrive,  0, false, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, true},  // 67
  {"C_BAR_WAIT",      kBarWait,    0, false, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsOne, kFetBarWait},  // 68
  // CoreMark-derived's (AR-20, AR-24): the integer ALU forms, register and
  // immediate, 32-bit and compressed, as their siblings above.
  {"ADDI",            kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 69
  {"ANDI",            kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 70
  {"ORI",             kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 71
  {"MULI",            kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 72
  {"SHRI",            kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 73
  {"SRAI",            kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 74
  {"C_ANDI",          kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 75
  {"AND",             kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 76
  {"ANDN",            kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 77
  {"OR",              kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 78
  {"XOR",             kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 79
  {"SUB",             kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 80
  {"MUL_HI_U",        kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 81
  {"C_AND",           kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 82
  {"C_ANDN",          kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 83
  {"C_OR",            kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 84
  {"C_XOR",           kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 85
  {"C_SUB",           kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 86
  {"C_NEG",           kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 87
  {"C_NOT",           kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 88
  // mad.acc: rd = rs0 * rs1 + rd, the accumulator its third source.
  {"MAD_ACC",         kAlu,        3, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 89
  // cvt.sext reads rs0 only; the 32-bit form's other register fields are
  // listed by ccv-sim but unread.
  {"CVT_SEXT",        kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, true},  // 90
  // Guarded forms (Format Ap): off lanes keep the old destination (A-33).
  {"ADDI_P",          kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, 0, 1},  // 91
  {"MOV_P",           kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, true},  // 92
  // The compares not yet here: Format C" (no qualifier), register and
  // immediate.
  {"SETP_LT_NP",      kAlu,        2, false, false, true, false, false, -1, -1, -1, -1, -1, -1, -1},  // 93
  {"SETP_NE_NP",      kAlu,        2, false, false, true, false, false, -1, -1, -1, -1, -1, -1, -1},  // 94
  {"SETP_EQ_NPI",     kAlu,        1, false, false, true, false, false, -1, -1, -1, -1, -1, 0, 1},  // 95
  {"SETP_NE_NPI",     kAlu,        1, false, false, true, false, false, -1, -1, -1, -1, -1, 0, 1},  // 96
  {"SETP_LT_U_NPI",   kAlu,        1, false, false, true, false, false, -1, -1, -1, -1, -1, 0, 1},  // 97
  {"PAND",            kPredLogic,  0, false, true, true, false, false, -1, -1, -1, -1, -1, -1, -1},  // 98
  // Control flow. bra is c.bra's 32-bit form. call writes its link register
  // (rd, or R14 for call.short) with the next instruction's address, low 32
  // bits (CP-9, AR-22); RCU writes it, as it does movi. ret jumps each lane
  // to {PC[47:32], rs}: the link register is its source (AR-24 (b)).
  {"BRA",             kBranch,     0, false, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsOne, kFetJump},  // 99
  {"CALL",            kBranch,     0, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsOne, kFetJump},  // 100
  {"C_RET",           kBranch,     1, false, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, true, false, false, kSlotsOne, kFetRet},  // 101
  // chwidth (O-6): a register's element width, held by rename until it
  // retires. The uop reads the register and writes it: a widening clears the
  // bits it exposes, so the value may change (AR-24 (c)).
  {"C_CHWIDTH",       kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 1, false, false, false, kSlotsOne, kFetChwidth},  // 102
  {"CHWIDTH_MULTI",   kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 2, false, false, false, kSlotsMaskPop, kFetChwidth},  // 103
  // The four-warp corpus's (CP-62, AR-24). .shared, as .global's forms are
  // laid out: [rdata, rbase, disp] and [rdata, rbase, rindex, scale, disp]; a
  // store's data first among its sources.
  {"LD_SHARED",       kLoad,       1, true, false, false, false, false, 0, -1, -1, 0, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true},  // 104
  // Format M's simple RMW atomics (O-72, O-73; IS-21): rd the old value;
  // sources rbase, rindex, rs in that order (srcRegs reads them from the
  // encoding, since ccv-sim's record folds a repeated register); imms [scale-
  // enable, displacement]. DEC sends each as a pair of decode slots (OI-80
  // (d), DA tab rev 94): the first the address, the second rs and rd.
  {"ATOM_ADD_G",      kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 105
  {"ATOM_MIN_S_G",    kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 106
  {"ATOM_MIN_U_G",    kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 107
  {"ATOM_MAX_S_G",    kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 108
  {"ATOM_MAX_U_G",    kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 109
  {"ATOM_AND_G",      kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 110
  {"ATOM_OR_G",       kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 111
  {"ATOM_XOR_G",      kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 112
  {"ATOM_EXCH_G",     kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 113
  {"ATOM_ADD_S",      kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 114
  {"ATOM_MIN_S_S",    kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 115
  {"ATOM_MIN_U_S",    kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 116
  {"ATOM_MAX_S_S",    kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 117
  {"ATOM_MAX_U_S",    kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 118
  {"ATOM_AND_S",      kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 119
  {"ATOM_OR_S",       kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 120
  {"ATOM_XOR_S",      kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 121
  {"ATOM_EXCH_S",     kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 122
  {"ATOM_ADD_F_G",    kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 123
  {"ATOM_ADD_F_S",    kAtomic,     3, true, false, false, false, false, 0, 1, 2, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 124
  // CAS (Format M', 48 bits; O-72, O-73): rd the old word, pd the success
  // predicate, under the pred qualifier; sources rbase, rindex, rs_cmp,
  // rs_swap (srcRegs reads them from the encoding); imms [scale-enable,
  // displacement]. A pair like the RMW forms (TI-39), the second slot
  // carrying rs_cmp, rs_swap, rd and pd (OI-127, OA rev 380).
  {"CAS_G",           kAtomic,     4, true, true, true, true, false, 0, 1, -1, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsTwo},  // 125
  {"CAS_S",           kAtomic,     4, true, true, true, true, false, 0, 1, -1, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true, false, kSlotsTwo},  // 126
  {"ST_SHARED",       kStore,      2, false, false, false, false, false, 1, -1, 0, 0, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true},  // 127
  {"LD_SHARED_IDX",   kLoad,       2, true, false, false, false, false, 0, 1, -1, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true},  // 128
  {"ST_SHARED_IDX",   kStore,      3, false, false, false, false, false, 1, 2, 0, 1, 0, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, true},  // 129
  // c.ld.global: [rdata, rbase], no displacement.
  {"C_LD_GLOBAL",     kLoad,       1, true, false, false, false, false, 0, -1, -1, -1, -1, -1, -1},  // 130
  // Its store (Format K, coremark-derived-priv): st.global's row, no
  // displacement.
  {"C_ST_GLOBAL",     kStore,      2, false, false, false, false, false, 1, -1, 0, -1, -1, -1, -1},  // 131
  {"C_ORI",           kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 132
  // Guarded forms, as add.p and mad.lo.p: off lanes keep the destination.
  {"SUB_P",           kAlu,        2, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1},  // 133
  {"MUL_HI_U_P",      kAlu,        2, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1},  // 134
  // coremark-derived-priv's guarded forms (CP-63, compiler d9ddd2c): the
  // unguarded op's row with its guard read.
  {"OR_P",            kAlu,        2, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1},  // 135
  {"SHLI_P",          kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, 0, 1},  // 136
  {"SHRI_P",          kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, 0, 1},  // 137
  // FP and SFU: integer lanes' timing for now, as C_FMUL's (OI-16), in their
  // bypass groups.
  {"C_FADD",          kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 138
  {"FSUB",            kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 139
  {"CVT_F32_S32_P",   kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 140
  {"RCP_U32",         kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypSfu},  // 141
  {"RSQRT_F32",       kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypSfu},  // 142
  {"RCP_F32_P",       kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypSfu},  // 143
  // pxor (ISA v1.9 Format K, opcode 62; RA-16 (f)): PAND's row, RCU-only on
  // R, appended so no opcode moves.
  {"PXOR",            kPredLogic,  0, false, true, true, false, false, -1, -1, -1, -1, -1, -1, -1},  // 144
  // reconv.hint (C_RECONV, FormatKraw 55; RA-16 (f), OA's rev 393): a hint,
  // serial 5 and every other sched_attr bit 0; its 8-bit payload is ignored.
  // Appended so no opcode moves.
  {"C_RECONV",        kNop,        0, false, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 145
  // register pmov (Format K 63; OA's rev 396): predicate logic on R, pd = ps0
  // under its negate, merged on the issue mask; DEC sends ps0 as both
  // sources, so OOE renames it as por pd, ps0, ps0. Executed, never elided.
  // Appended so no opcode moves.
  {"PMOV",            kPredLogic,  0, false, true, true, false, false, -1, -1, -1, -1, -1, -1, -1},  // 146
  // nanowait rs (O-97, Format E 00101): serial 6, timed wait (OI-386,
  // TI-815). RCU executes it, writing nothing, and returns the lowest
  // executing lane's rs in aux (as a ret's; 0 when no lane executes); OOE
  // reports it at retire on ccv_ooe_syu_bar, kind 4, wait_count = aux. No
  // rename hold; FET parks it as a diverged wait. ISA section 5.12 allows it
  // as a hint.
  {"NANOWAIT",        kTimedWait,  1, false, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsOne, kFetTimedWait},  // 147
  // monitor rbase, rindex (O-97, Format E 00110): arms the line at (rbase <<
  // 16) + rindex from the lowest executing lane. Serial 8, control class
  // (kMonitor; OI-425, OA 704): OOE completes it and reports it at retire on
  // ccv_ooe_syu_bar as kind 6, barrier_id and phase_mask 0. Its operands stay
  // unread (CP-96: ccv-sim reads no data, mem []); they, the arm (mem_op 6 on
  // ccv_ooe_miu_memop, arm on ccv_miu_dcu_req) and its F-ADDR follow when MIU
  // takes mem_op 6 (TI-802).
  {"MONITOR",         kMonitor,    0, false, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, true},  // 148
  // mwait rs (O-97, Format E 00111): serial 7, monitored wait (OI-386,
  // TI-815). RCU executes it, writing nothing, and returns the lowest
  // executing lane's rs in aux (as a ret's; 0 when no lane executes); OOE
  // reports it at retire on ccv_ooe_syu_bar, kind 5, mwait_bound = aux. No
  // rename hold; FET parks it as a diverged wait. ISA section 5.12 allows it
  // as a hint.
  {"MWAIT",           kMonWait,    1, false, true, false, true, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsOne, kFetTimedWait},  // 149
  // srd #4 (%clock, O-97; PF-65): the immediate is the counter's word, which
  // OOE takes from CRU's counter; the lane passes it through, as for #1.
  // Until the counter is wired the stub's immediate is 0, as ccv-sim's
  // (CP-96).
  {"SRD",             kAlu,        0, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 0, 4},  // 150
  // srd #5 (%clock_hi, O-97; PF-65): the immediate is the counter's word,
  // which OOE takes from CRU's counter; the lane passes it through, as for
  // #1. Until the counter is wired the stub's immediate is 0, as ccv-sim's
  // (CP-96).
  {"SRD",             kAlu,        0, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 0, 5},  // 151
  // srd #6 (%globaltimer, O-97; PF-65): the immediate is the counter's word,
  // which OOE takes from CRU's counter; the lane passes it through, as for
  // #1. Until the counter is wired the stub's immediate is 0, as ccv-sim's
  // (CP-96).
  {"SRD",             kAlu,        0, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 0, 6},  // 152
  // srd #7 (%globaltimer_hi, O-97; PF-65): the immediate is the counter's
  // word, which OOE takes from CRU's counter; the lane passes it through, as
  // for #1. Until the counter is wired the stub's immediate is 0, as ccv-
  // sim's (CP-96).
  {"SRD",             kAlu,        0, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 0, 7},  // 153
  // bar.init #id, n (Format E 00011; O-74, IS-22; TI-862 (9), TI-872): serial
  // 9, the control class as a barrier's. A phase of id completes on the nth
  // arrival, n 1 to 1023; 0 restores the every-live-lane rule. DEC's imm is
  // the encoding's operand bits, id in [5:0] and n in [15:6]; OOE completes
  // it and reports it at retire on ccv_ooe_syu_bar, kind 7, n in the
  // init_count overlay (OI-425). No qualifier, no wait.
  {"BAR_INIT",        kBarInit,    0, false, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 154
  // @pq bar.wait.phase #id, ps (Format E 00100; O-27, O-74): serial 2, a
  // barrier wait whose phase is DATA. Its predicate source ps is each lane's
  // expected phase parity; OOE reads it at issue and reports the wait at
  // retire as kind 2 with phase_mask = ps's lanes, and SYU holds each guarded
  // lane until id's phase parity equals its bit. imm is the barrier id.
  {"BAR_WAIT_PHASE",  kBarWait,    0, false, true, false, true, true, -1, -1, -1, -1, -1, -1, -1, -1, false, false, -1, -1, false, false, false, false, 0, false, false, false, kSlotsOne, kFetBarWait},  // 155
  // F18's benches (FA-42): the ISA ops the release kernels frontend and
  // pathtrace* issue; attributes as the named template row's.
  {"SHL",             kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 156
  {"SHR",             kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 157
  {"SRA",             kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 158
  {"C_SHL",           kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 159
  {"C_SHR",           kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1},  // 160
  {"C_SRAI",          kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 161
  {"SRAI_P",          kAlu,        1, true, true, false, true, false, -1, -1, -1, -1, -1, 0, 1},  // 162
  {"XORI",            kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, 0, 1},  // 163
  {"SETP_LE_NP",      kAlu,        2, false, false, true, false, false, -1, -1, -1, -1, -1, -1, -1},  // 164
  {"SETP_LE_F_NP",    kAlu,        2, false, false, true, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 165
  {"SETP_LT_F_NP",    kAlu,        2, false, false, true, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 166
  {"SETP_EQ_F_NPI",   kAlu,        1, false, false, true, false, false, -1, -1, -1, -1, -1, 0, 1, -1, false, false, kBypFp},  // 167
  {"SETP_LT_F_NPI",   kAlu,        1, false, false, true, false, false, -1, -1, -1, -1, -1, 0, 1, -1, false, false, kBypFp},  // 168
  {"CVT_F32_S32",     kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 169
  {"CVT_F32_U32",     kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 170
  {"FABS_F0",         kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 171
  {"RCP_F32",         kAlu,        1, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypSfu},  // 172
  {"C_FMAX",          kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 173
  {"C_FMIN",          kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 174
  // Three-address twins of C_FMUL and C_FMAX (CP-124, f8e394b's -ccv-three-
  // addr: its optimized pathtrace and pathtrace-prod issue them; TI-994);
  // attributes as C_FMUL's.
  {"FMUL",            kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 175
  {"FMAX",            kAlu,        2, true, false, false, false, false, -1, -1, -1, -1, -1, -1, -1, -1, false, false, kBypFp},  // 176
};

// kOpEnc[]: each opcode's encoding (TI-855), derived by tools/gen-ops.py
// from the pinned compiler's TableGen records (CCV.json): one entry per
// record a row stands for (its name, or its isa list). mask and value are
// the fixed bits, an srd row's selector among them; a field's mask is the
// word bits that hold it, its bit 0 lowest. No two entries match one word.
struct OpEncField { const char *var; uint64_t mask; };
inline constexpr unsigned kOpEncFieldsMax = 9;
// An operand's role (EI-10 (1)), from the record's operand lists, outs
// then ins: its name, the field that holds it (a tied input's is its
// tie's: $rd = $rd_in), kind, written or read, signed, tied.
enum OpndKind : uint8_t { kOpndGpr, kOpndPred, kOpndPqual, kOpndPsrc, kOpndPmask4, kOpndImm, kOpndBrTarget, kOpndCallTarget, kOpndSrdSel, kOpndPidx };
struct OpEncOpnd { const char *name, *field; OpndKind kind; bool out, sign, tied; };
inline constexpr unsigned kOpEncOpndsMax = 9;
struct OpEnc {
  unsigned opcode; const char *rec, *format; unsigned bytes;
  uint64_t mask, value; unsigned nfields; OpEncField fields[kOpEncFieldsMax];
  unsigned nopnds; OpEncOpnd opnds[kOpEncOpndsMax];
};
inline constexpr OpEnc kOpEnc[] = {
  {1, "POR", "FormatKplog", 2, 0x0000000000ffull, 0x0000000000f6ull, 3, {{"pd", 0x000000000300ull}, {"ps0", 0x000000001c00ull}, {"ps1", 0x00000000e000ull}}, 3, {{"pd", "pd", kOpndPred, true, false, false}, {"ps0", "ps0", kOpndPsrc, false, false, false}, {"ps1", "ps1", kOpndPsrc, false, false, false}}},
  {2, "MOVI48", "FormatF48", 6, 0x0000000007ffull, 0x00000000002full, 2, {{"rd", 0x000000007800ull}, {"imm", 0xffffffff8000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"imm", "imm", kOpndImm, false, false, false}}},
  {3, "SRD", "FormatKsrd", 2, 0x00000000f0ffull, 0x000000000072ull, 2, {{"rd", 0x000000000f00ull}, {"sel", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"sel", "sel", kOpndSrdSel, false, false, false}}},
  {4, "LD_GLOBAL", "FormatD", 4, 0x0000000007ffull, 0x000000000020ull, 3, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"off", 0x0000fff80000ull}}, 3, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"off", "off", kOpndImm, false, true, false}}},
  {5, "MADLO", "FormatA", 4, 0x0000f80007ffull, 0x000000000140ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {6, "SETP_LT", "FormatC", 4, 0x0000078007ffull, 0x000000000018ull, 5, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pq", 0x000038000000ull}, {"pd", 0x0000c0000000ull}}, 5, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {7, "BRA_PRED", "FormatEbrap", 4, 0x0000000007ffull, 0x000000000068ull, 2, {{"off", 0x0000c7fff800ull}, {"pq", 0x000038000000ull}}, 2, {{"pq", "pq", kOpndPqual, false, false, false}, {"off", "off", kOpndBrTarget, false, true, false}}},
  {8, "LD_GLOBAL_IDX", "FormatDidx", 4, 0x0000000007ffull, 0x000000000120ull, 5, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {9, "C_ADD", "FormatKrr", 2, 0x0000000000ffull, 0x000000000002ull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {10, "ADD_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000004ull, 5, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}}, 5, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {11, "ST_GLOBAL_IDX", "FormatDidx", 4, 0x0000000007ffull, 0x000000000160ull, 5, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {12, "SZ_GLOBAL_LD_U8", "FormatDidx", 4, 0x0000000007ffull, 0x000000000520ull, 5, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {13, "SZ_GLOBAL_LD_S8", "FormatDidx", 4, 0x0000000007ffull, 0x000000000560ull, 5, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {14, "SZ_GLOBAL_LD_U16", "FormatDidx", 4, 0x0000000007ffull, 0x0000000005a0ull, 5, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {15, "SZ_GLOBAL_LD_S16", "FormatDidx", 4, 0x0000000007ffull, 0x0000000005e0ull, 5, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {16, "SZ_GLOBAL_ST_8", "FormatDidx", 4, 0x0000000007ffull, 0x000000000620ull, 5, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {17, "SZ_GLOBAL_ST_16", "FormatDidx", 4, 0x0000000007ffull, 0x000000000660ull, 5, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {18, "C_EXIT", "FormatKraw", 2, 0x0000000000ffull, 0x0000000000daull, 1, {{"payload", 0x00000000ff00ull}}, 1, {{"payload", "payload", kOpndImm, false, false, false}}},
  {19, "MOVI", "FormatF", 4, 0x0000000007ffull, 0x00000000002cull, 2, {{"rd", 0x000000007800ull}, {"imm", 0x0000ffff8000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"imm", "imm", kOpndImm, false, false, false}}},
  {20, "SEL", "FormatAp", 4, 0x0000c00007ffull, 0x0000000004c4ull, 5, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}}, 5, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {21, "SRD", "FormatKsrd", 2, 0x00000000f0ffull, 0x000000001072ull, 2, {{"rd", 0x000000000f00ull}, {"sel", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"sel", "sel", kOpndSrdSel, false, false, false}}},
  {22, "SRD", "FormatKsrd", 2, 0x00000000f0ffull, 0x000000002072ull, 2, {{"rd", 0x000000000f00ull}, {"sel", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"sel", "sel", kOpndSrdSel, false, false, false}}},
  {23, "SRD", "FormatKsrd", 2, 0x00000000f0ffull, 0x000000003072ull, 2, {{"rd", 0x000000000f00ull}, {"sel", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"sel", "sel", kOpndSrdSel, false, false, false}}},
  {24, "LD_GLOBAL_P", "FormatDp", 4, 0x0000000007ffull, 0x000000000034ull, 4, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"off", 0x0000c7f80000ull}, {"pq", 0x000038000000ull}}, 4, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"off", "off", kOpndImm, false, true, false}}},
  {25, "ADD", "FormatA", 4, 0x0000f80007ffull, 0x000000000000ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {26, "MUL_LO", "FormatA", 4, 0x0000f80007ffull, 0x000000000080ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {27, "C_MUL_LO", "FormatKrr", 2, 0x0000000000ffull, 0x00000000000aull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {28, "C_MOV", "FormatKrr", 2, 0x0000000000ffull, 0x00000000003aull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {29, "C_ADDI", "FormatKri", 2, 0x0000000000ffull, 0x000000000082ull, 2, {{"rd", 0x000000000f00ull}, {"imm", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"imm", "imm", kOpndImm, false, false, false}}},
  {30, "C_SHLI", "FormatKri", 2, 0x0000000000ffull, 0x000000000096ull, 2, {{"rd", 0x000000000f00ull}, {"imm", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"imm", "imm", kOpndImm, false, false, false}}},
  {31, "SHLI", "FormatB", 4, 0x0000000007ffull, 0x0000000002ccull, 3, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000fff80000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, false, false}}},
  {32, "ADDI48", "FormatB48", 6, 0x0000000007ffull, 0x00000000000full, 3, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0xfffffff80000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, false, false}}},
  {33, "C_SHRI", "FormatKri", 2, 0x0000000000ffull, 0x00000000009aull, 2, {{"rd", 0x000000000f00ull}, {"imm", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"imm", "imm", kOpndImm, false, false, false}}},
  {34, "MADLO_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000144ull, 5, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}}, 5, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {35, "SETP_EQ_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000000000bcull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {36, "SETP_LE_U_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000000001fcull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {37, "SETP_LT_U_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000000001bcull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {38, "SETP_LT_NPI", "FormatCu", 4, 0x0000380007ffull, 0x00000800003cull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x000007f80000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {39, "C_FMUL", "FormatKrr", 2, 0x0000000000ffull, 0x000000000052ull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {40, "FNEG_F0", "FormatA", 4, 0x0000f80007ffull, 0x000008000180ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {41, "FFMA_F0", "FormatA", 4, 0x0000f80007ffull, 0x0000080000c0ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {42, "FFMA_ACC_F0", "FormatJ", 2, 0x00000000000full, 0x000000000001ull, 3, {{"rd", 0x0000000000f0ull}, {"rs0", 0x000000000f00ull}, {"rs1", 0x00000000f000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {43, "ST_GLOBAL", "FormatD", 4, 0x0000000007ffull, 0x000000000060ull, 3, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"off", 0x0000fff80000ull}}, 3, {{"rdata", "rdata", kOpndGpr, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"off", "off", kOpndImm, false, true, false}}},
  {44, "C_BRA", "FormatKbra", 2, 0x0000000000ffull, 0x0000000000c6ull, 1, {{"off", 0x00000000ff00ull}}, 1, {{"off", "off", kOpndBrTarget, false, true, false}}},
  {45, "PMOV_IMM", "FormatIpmov", 6, 0x00000000fcffull, 0x00000000007bull, 2, {{"pd", 0x000000000300ull}, {"lanemask", 0xffffffff0000ull}}, 2, {{"pd", "pd", kOpndPred, true, false, false}, {"lanemask", "lanemask", kOpndImm, false, false, false}}},
  {46, "SHFL_IDX", "FormatGshfl", 4, 0x0000c70007ffull, 0x000000000030ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"lane", 0x000000f80000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"lane", "lane", kOpndImm, false, false, false}}},
  {47, "SHFL_IDX_R", "FormatGshflR", 4, 0x0000c78007ffull, 0x000000000430ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {48, "SHFL_UP", "FormatGshfl", 4, 0x0000c70007ffull, 0x000000000070ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"lane", 0x000000f80000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"lane", "lane", kOpndImm, false, false, false}}},
  {49, "SHFL_UP_R", "FormatGshflR", 4, 0x0000c78007ffull, 0x000000000470ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {50, "SHFL_DOWN", "FormatGshfl", 4, 0x0000c70007ffull, 0x0000000000b0ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"lane", 0x000000f80000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"lane", "lane", kOpndImm, false, false, false}}},
  {51, "SHFL_DOWN_R", "FormatGshflR", 4, 0x0000c78007ffull, 0x0000000004b0ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {52, "SHFL_BFLY", "FormatGshfl", 4, 0x0000c70007ffull, 0x0000000000f0ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"lane", 0x000000f80000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"lane", "lane", kOpndImm, false, false, false}}},
  {53, "SHFL_BFLY_R", "FormatGshflR", 4, 0x0000c78007ffull, 0x0000000004f0ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {54, "VOTE_ANY", "FormatGvote", 4, 0x000007c7ffffull, 0x000000000130ull, 3, {{"ps", 0x000000380000ull}, {"pq", 0x000038000000ull}, {"pd", 0x0000c0000000ull}}, 3, {{"pd", "pd", kOpndPred, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"ps", "ps", kOpndPsrc, false, false, false}}},
  {55, "VOTE_ALL", "FormatGvote", 4, 0x000007c7ffffull, 0x000000000170ull, 3, {{"ps", 0x000000380000ull}, {"pq", 0x000038000000ull}, {"pd", 0x0000c0000000ull}}, 3, {{"pd", "pd", kOpndPred, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"ps", "ps", kOpndPsrc, false, false, false}}},
  {56, "BALLOT", "FormatGballot", 4, 0x0000c7c787ffull, 0x000000000230ull, 3, {{"rd", 0x000000007800ull}, {"ps", 0x000000380000ull}, {"pq", 0x000038000000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"ps", "ps", kOpndPsrc, false, false, false}}},
  {57, "UNBALLOT", "FormatGunballot", 4, 0x000007f87fffull, 0x000000000270ull, 3, {{"rs0", 0x000000078000ull}, {"pq", 0x000038000000ull}, {"pd", 0x0000c0000000ull}}, 3, {{"pd", "pd", kOpndPred, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}}},
  {58, "LD_GLOBAL_SLOT", "FormatDslot", 4, 0x0000000007ffull, 0x000000000320ull, 5, {{"rdata", 0x000000007800ull}, {"slot", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"slot", "slot", kOpndImm, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {59, "ST_GLOBAL_SLOT", "FormatDslot", 4, 0x0000000007ffull, 0x000000000360ull, 5, {{"rdata", 0x000000007800ull}, {"slot", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, false, false, false}, {"slot", "slot", kOpndImm, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {60, "LD_PRED_G", "FormatD", 4, 0x0000000007ffull, 0x000000000220ull, 3, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"off", 0x0000fff80000ull}}, 3, {{"rdata", "rdata", kOpndPmask4, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"off", "off", kOpndImm, false, true, false}}},
  {61, "ST_PRED_G", "FormatD", 4, 0x0000000007ffull, 0x000000000260ull, 3, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"off", 0x0000fff80000ull}}, 3, {{"rdata", "rdata", kOpndPmask4, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"off", "off", kOpndImm, false, true, false}}},
  {62, "LD_LOCAL", "FormatDlocal", 4, 0x0000000007ffull, 0x000000000420ull, 2, {{"rdata", 0x000000007800ull}, {"off", 0x0000ffff8000ull}}, 2, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"off", "off", kOpndImm, false, false, false}}},
  {63, "ST_LOCAL", "FormatDlocal", 4, 0x0000000007ffull, 0x000000000460ull, 2, {{"rdata", 0x000000007800ull}, {"off", 0x0000ffff8000ull}}, 2, {{"rdata", "rdata", kOpndGpr, false, false, false}, {"off", "off", kOpndImm, false, false, false}}},
  {64, "LD_PRED_LOCAL", "FormatDlocal", 4, 0x0000000007ffull, 0x0000000004a0ull, 2, {{"rdata", 0x000000007800ull}, {"off", 0x0000ffff8000ull}}, 2, {{"rdata", "rdata", kOpndPmask4, false, false, false}, {"off", "off", kOpndImm, false, false, false}}},
  {65, "ST_PRED_LOCAL", "FormatDlocal", 4, 0x0000000007ffull, 0x0000000004e0ull, 2, {{"rdata", 0x000000007800ull}, {"off", 0x0000ffff8000ull}}, 2, {{"rdata", "rdata", kOpndPmask4, false, false, false}, {"off", "off", kOpndImm, false, false, false}}},
  {66, "C_FENCE", "FormatKraw", 2, 0x0000000000ffull, 0x0000000000e2ull, 1, {{"payload", 0x00000000ff00ull}}, 1, {{"payload", "payload", kOpndImm, false, false, false}}},
  {67, "C_BAR_ARRIVE", "FormatKraw", 2, 0x0000000000ffull, 0x0000000000ceull, 1, {{"payload", 0x00000000ff00ull}}, 1, {{"payload", "payload", kOpndImm, false, false, false}}},
  {68, "C_BAR_WAIT", "FormatKraw", 2, 0x0000000000ffull, 0x0000000000d2ull, 1, {{"payload", 0x00000000ff00ull}}, 1, {{"payload", "payload", kOpndImm, false, false, false}}},
  {69, "ADDI", "FormatB", 4, 0x0000000007ffull, 0x00000000000cull, 3, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000fff80000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {70, "ANDI", "FormatB", 4, 0x0000000007ffull, 0x0000000001ccull, 3, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000fff80000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {71, "ORI", "FormatB", 4, 0x0000000007ffull, 0x00000000020cull, 3, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000fff80000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {72, "MULI", "FormatB", 4, 0x0000000007ffull, 0x00000000008cull, 3, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000fff80000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {73, "SHRI", "FormatB", 4, 0x0000000007ffull, 0x00000000030cull, 3, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000fff80000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, false, false}}},
  {74, "SRAI", "FormatB", 4, 0x0000000007ffull, 0x00000000034cull, 3, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000fff80000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, false, false}}},
  {75, "C_ANDI", "FormatKri", 2, 0x0000000000ffull, 0x00000000008aull, 2, {{"rd", 0x000000000f00ull}, {"imm", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"imm", "imm", kOpndImm, false, false, false}}},
  {76, "AND", "FormatA", 4, 0x0000f80007ffull, 0x0000000001c0ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {77, "ANDN", "FormatA", 4, 0x0000f80007ffull, 0x000000000280ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {78, "OR", "FormatA", 4, 0x0000f80007ffull, 0x000000000200ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {79, "XOR", "FormatA", 4, 0x0000f80007ffull, 0x000000000240ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {80, "SUB", "FormatA", 4, 0x0000f80007ffull, 0x000000000040ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {81, "MUL_HI_U", "FormatA", 4, 0x0000f80007ffull, 0x000000000100ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {82, "C_AND", "FormatKrr", 2, 0x0000000000ffull, 0x00000000000eull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {83, "C_ANDN", "FormatKrr", 2, 0x0000000000ffull, 0x00000000001aull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {84, "C_OR", "FormatKrr", 2, 0x0000000000ffull, 0x000000000012ull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {85, "C_XOR", "FormatKrr", 2, 0x0000000000ffull, 0x000000000016ull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {86, "C_SUB", "FormatKrr", 2, 0x0000000000ffull, 0x000000000006ull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {87, "C_NEG", "FormatKrr", 2, 0x0000000000ffull, 0x00000000003eull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {88, "C_NOT", "FormatKrr", 2, 0x0000000000ffull, 0x000000000042ull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {89, "MAD_ACC", "FormatJ", 2, 0x00000000000full, 0x00000000000dull, 3, {{"rd", 0x0000000000f0ull}, {"rs0", 0x000000000f00ull}, {"rs1", 0x00000000f000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {90, "CVT_SEXT", "FormatA", 4, 0x0000f80007ffull, 0x000018000200ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {91, "ADDI_P", "FormatBp", 4, 0x0000000007ffull, 0x000000000010ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000c7f80000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {92, "MOV_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000484ull, 5, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"false", "rd", kOpndGpr, false, false, true}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {93, "SETP_LT_NP", "FormatCu", 4, 0x00003f8007ffull, 0x00000000003cull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {94, "SETP_NE_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000000000fcull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {95, "SETP_EQ_NPI", "FormatCu", 4, 0x0000380007ffull, 0x0000080000bcull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x000007f80000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {96, "SETP_NE_NPI", "FormatCu", 4, 0x0000380007ffull, 0x0000080000fcull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x000007f80000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {97, "SETP_LT_U_NPI", "FormatCu", 4, 0x0000380007ffull, 0x0000080001bcull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x000007f80000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {98, "PAND", "FormatKplog", 2, 0x0000000000ffull, 0x0000000000f2ull, 3, {{"pd", 0x000000000300ull}, {"ps0", 0x000000001c00ull}, {"ps1", 0x00000000e000ull}}, 3, {{"pd", "pd", kOpndPred, true, false, false}, {"ps0", "ps0", kOpndPsrc, false, false, false}, {"ps1", "ps1", kOpndPsrc, false, false, false}}},
  {99, "BRA", "FormatEbra", 4, 0x0000000007ffull, 0x000000000028ull, 1, {{"off", 0x0000fffff800ull}}, 1, {{"off", "off", kOpndBrTarget, false, true, false}}},
  {100, "CALL", "FormatEcall", 4, 0x0000000007ffull, 0x0000000000a8ull, 2, {{"rd", 0x000000007800ull}, {"off", 0x0000ffff8000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"off", "off", kOpndCallTarget, false, true, false}}},
  {101, "C_RET", "FormatKraw", 2, 0x0000000000ffull, 0x0000000000d6ull, 1, {{"payload", 0x00000000ff00ull}}, 1, {{"payload", "payload", kOpndImm, false, false, false}}},
  {102, "C_CHWIDTH", "FormatKchw", 2, 0x00000000c0ffull, 0x0000000000c2ull, 2, {{"rd", 0x000000000f00ull}, {"width", 0x000000003000ull}}, 2, {{"rd", "rd", kOpndGpr, false, false, false}, {"width", "width", kOpndImm, false, false, false}}},
  {103, "CHWIDTH_MULTI", "FormatIchw", 4, 0x0000fc0000ffull, 0x000000000038ull, 2, {{"regmask", 0x000000ffff00ull}, {"width", 0x000003000000ull}}, 2, {{"regmask", "regmask", kOpndImm, false, false, false}, {"width", "width", kOpndImm, false, false, false}}},
  {104, "LD_SHARED", "FormatD", 4, 0x0000000007ffull, 0x0000000000a0ull, 3, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"off", 0x0000fff80000ull}}, 3, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"off", "off", kOpndImm, false, true, false}}},
  {105, "ATOM_ADD_G", "FormatM", 4, 0x0000000007ffull, 0x000000000024ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {106, "ATOM_MIN_S_G", "FormatM", 4, 0x0000000007ffull, 0x000000000064ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {107, "ATOM_MIN_U_G", "FormatM", 4, 0x0000000007ffull, 0x0000000000a4ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {108, "ATOM_MAX_S_G", "FormatM", 4, 0x0000000007ffull, 0x0000000000e4ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {109, "ATOM_MAX_U_G", "FormatM", 4, 0x0000000007ffull, 0x000000000124ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {110, "ATOM_AND_G", "FormatM", 4, 0x0000000007ffull, 0x000000000164ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {111, "ATOM_OR_G", "FormatM", 4, 0x0000000007ffull, 0x0000000001a4ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {112, "ATOM_XOR_G", "FormatM", 4, 0x0000000007ffull, 0x0000000001e4ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {113, "ATOM_EXCH_G", "FormatM", 4, 0x0000000007ffull, 0x000000000224ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {114, "ATOM_ADD_S", "FormatM", 4, 0x0000000007ffull, 0x000000000424ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {115, "ATOM_MIN_S_S", "FormatM", 4, 0x0000000007ffull, 0x000000000464ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {116, "ATOM_MIN_U_S", "FormatM", 4, 0x0000000007ffull, 0x0000000004a4ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {117, "ATOM_MAX_S_S", "FormatM", 4, 0x0000000007ffull, 0x0000000004e4ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {118, "ATOM_MAX_U_S", "FormatM", 4, 0x0000000007ffull, 0x000000000524ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {119, "ATOM_AND_S", "FormatM", 4, 0x0000000007ffull, 0x000000000564ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {120, "ATOM_OR_S", "FormatM", 4, 0x0000000007ffull, 0x0000000005a4ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {121, "ATOM_XOR_S", "FormatM", 4, 0x0000000007ffull, 0x0000000005e4ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {122, "ATOM_EXCH_S", "FormatM", 4, 0x0000000007ffull, 0x000000000624ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {123, "ATOM_ADD_F_G", "FormatM", 4, 0x0000000007ffull, 0x000000000264ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {124, "ATOM_ADD_F_S", "FormatM", 4, 0x0000000007ffull, 0x000000000664ull, 6, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rindex", 0x000007800000ull}, {"scale", 0x000008000000ull}, {"disp", 0x0000f0000000ull}}, 6, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {125, "CAS_G", "FormatMp", 6, 0x0000000007ffull, 0x000000000427ull, 9, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}, {"pd", 0x0000c0000000ull}, {"rindex", 0x000f00000000ull}, {"scale", 0x001000000000ull}, {"disp", 0xffe000000000ull}}, 9, {{"rd", "rd", kOpndGpr, true, false, false}, {"pd", "pd", kOpndPred, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {126, "CAS_S", "FormatMp", 6, 0x0000000007ffull, 0x000000000467ull, 9, {{"rd", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}, {"pd", 0x0000c0000000ull}, {"rindex", 0x000f00000000ull}, {"scale", 0x001000000000ull}, {"disp", 0xffe000000000ull}}, 9, {{"rd", "rd", kOpndGpr, true, false, false}, {"pd", "pd", kOpndPred, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {127, "ST_SHARED", "FormatD", 4, 0x0000000007ffull, 0x0000000000e0ull, 3, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"off", 0x0000fff80000ull}}, 3, {{"rdata", "rdata", kOpndGpr, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"off", "off", kOpndImm, false, true, false}}},
  {128, "LD_SHARED_IDX", "FormatDidx", 4, 0x0000000007ffull, 0x0000000001a0ull, 5, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {129, "ST_SHARED_IDX", "FormatDidx", 4, 0x0000000007ffull, 0x0000000001e0ull, 5, {{"rdata", 0x000000007800ull}, {"rbase", 0x000000078000ull}, {"rindex", 0x000000780000ull}, {"scale", 0x000000800000ull}, {"disp", 0x0000ff000000ull}}, 5, {{"rdata", "rdata", kOpndGpr, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}, {"scale", "scale", kOpndImm, false, false, false}, {"disp", "disp", kOpndImm, false, true, false}}},
  {130, "C_LD_GLOBAL", "FormatKmem", 2, 0x0000000000ffull, 0x000000000062ull, 2, {{"rd", 0x000000000f00ull}, {"rbase", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}}},
  {131, "C_ST_GLOBAL", "FormatKmem", 2, 0x0000000000ffull, 0x000000000066ull, 2, {{"rd", 0x000000000f00ull}, {"rbase", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}}},
  {132, "C_ORI", "FormatKri", 2, 0x0000000000ffull, 0x00000000008eull, 2, {{"rd", 0x000000000f00ull}, {"imm", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"imm", "imm", kOpndImm, false, false, false}}},
  {133, "SUB_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000044ull, 5, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}}, 5, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {134, "MUL_HI_U_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000104ull, 5, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}}, 5, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {135, "OR_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000204ull, 5, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}}, 5, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {136, "SHLI_P", "FormatBp", 4, 0x0000000007ffull, 0x0000000002d0ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000c7f80000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, false, false}}},
  {137, "SHRI_P", "FormatBp", 4, 0x0000000007ffull, 0x000000000310ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000c7f80000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, false, false}}},
  {138, "C_FADD", "FormatKrr", 2, 0x0000000000ffull, 0x00000000004aull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {139, "FSUB", "FormatA", 4, 0x0000f80007ffull, 0x000008000040ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {140, "CVT_F32_S32_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000204ull, 5, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}}, 5, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {141, "RCP_U32", "FormatA", 4, 0x0000f80007ffull, 0x0000400001c0ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {142, "RSQRT_F32", "FormatA", 4, 0x0000f80007ffull, 0x000040000040ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {143, "RCP_F32_P", "FormatAp48", 6, 0xffffc00007ffull, 0x000200000007ull, 5, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}, {"pq", 0x000038000000ull}}, 5, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {144, "PXOR", "FormatKplog", 2, 0x0000000000ffull, 0x0000000000faull, 3, {{"pd", 0x000000000300ull}, {"ps0", 0x000000001c00ull}, {"ps1", 0x00000000e000ull}}, 3, {{"pd", "pd", kOpndPred, true, false, false}, {"ps0", "ps0", kOpndPsrc, false, false, false}, {"ps1", "ps1", kOpndPsrc, false, false, false}}},
  {145, "C_RECONV", "FormatKraw", 2, 0x0000000000ffull, 0x0000000000deull, 1, {{"payload", 0x00000000ff00ull}}, 1, {{"payload", "payload", kOpndImm, false, false, false}}},
  {146, "PMOV", "FormatKplog", 2, 0x0000000000ffull, 0x0000000000feull, 3, {{"pd", 0x000000000300ull}, {"ps0", 0x000000001c00ull}, {"ps1", 0x00000000e000ull}}, 3, {{"pd", "pd", kOpndPred, true, false, false}, {"ps0", "ps0", kOpndPsrc, false, false, false}, {"ps1", "ps1", kOpndPsrc, false, false, false}}},
  {147, "NANOWAIT", "FormatEwait", 4, 0x0000c7ff87ffull, 0x000000000168ull, 2, {{"rs", 0x000000007800ull}, {"pq", 0x000038000000ull}}, 2, {{"pq", "pq", kOpndPqual, false, false, false}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {148, "MONITOR", "FormatEmon", 4, 0x0000c7f807ffull, 0x0000000001a8ull, 3, {{"rbase", 0x000000007800ull}, {"rindex", 0x000000078000ull}, {"pq", 0x000038000000ull}}, 3, {{"pq", "pq", kOpndPqual, false, false, false}, {"rbase", "rbase", kOpndGpr, false, false, false}, {"rindex", "rindex", kOpndGpr, false, false, false}}},
  {149, "MWAIT", "FormatEwait", 4, 0x0000c7ff87ffull, 0x0000000001e8ull, 2, {{"rs", 0x000000007800ull}, {"pq", 0x000038000000ull}}, 2, {{"pq", "pq", kOpndPqual, false, false, false}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {150, "SRD", "FormatKsrd", 2, 0x00000000f0ffull, 0x000000004072ull, 2, {{"rd", 0x000000000f00ull}, {"sel", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"sel", "sel", kOpndSrdSel, false, false, false}}},
  {151, "SRD", "FormatKsrd", 2, 0x00000000f0ffull, 0x000000005072ull, 2, {{"rd", 0x000000000f00ull}, {"sel", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"sel", "sel", kOpndSrdSel, false, false, false}}},
  {152, "SRD", "FormatKsrd", 2, 0x00000000f0ffull, 0x000000006072ull, 2, {{"rd", 0x000000000f00ull}, {"sel", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"sel", "sel", kOpndSrdSel, false, false, false}}},
  {153, "SRD", "FormatKsrd", 2, 0x00000000f0ffull, 0x000000007072ull, 2, {{"rd", 0x000000000f00ull}, {"sel", 0x00000000f000ull}}, 2, {{"rd", "rd", kOpndGpr, true, false, false}, {"sel", "sel", kOpndSrdSel, false, false, false}}},
  {154, "BAR_INIT", "FormatEbarinit", 4, 0x0000f80007ffull, 0x0000000000e8ull, 2, {{"barid", 0x00000001f800ull}, {"count", 0x000007fe0000ull}}, 2, {{"barid", "barid", kOpndImm, false, false, false}, {"count", "count", kOpndImm, false, false, false}}},
  {155, "BAR_WAIT_PHASE", "FormatEbarwait", 4, 0x0000c7f807ffull, 0x000000000128ull, 3, {{"barid", 0x00000001f800ull}, {"ps", 0x000000060000ull}, {"pq", 0x000038000000ull}}, 3, {{"pq", "pq", kOpndPqual, false, false, false}, {"barid", "barid", kOpndImm, false, false, false}, {"ps", "ps", kOpndPidx, false, false, false}}},
  {156, "SHL", "FormatA", 4, 0x0000f80007ffull, 0x0000000002c0ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {157, "SHR", "FormatA", 4, 0x0000f80007ffull, 0x000000000300ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {158, "SRA", "FormatA", 4, 0x0000f80007ffull, 0x000000000340ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {159, "C_SHL", "FormatKrr", 2, 0x0000000000ffull, 0x00000000001eull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {160, "C_SHR", "FormatKrr", 2, 0x0000000000ffull, 0x000000000022ull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {161, "C_SRAI", "FormatKri", 2, 0x0000000000ffull, 0x00000000009eull, 2, {{"rd", 0x000000000f00ull}, {"imm", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"imm", "imm", kOpndImm, false, false, false}}},
  {162, "SRAI_P", "FormatBp", 4, 0x0000000007ffull, 0x000000000350ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000c7f80000ull}, {"pq", 0x000038000000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"pq", "pq", kOpndPqual, false, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, false, false}}},
  {163, "XORI", "FormatB", 4, 0x0000000007ffull, 0x00000000024cull, 3, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x0000fff80000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {164, "SETP_LE_NP", "FormatCu", 4, 0x00003f8007ffull, 0x00000000007cull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {165, "SETP_LE_F_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000000002fcull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {166, "SETP_LT_F_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000000002bcull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}}},
  {167, "SETP_EQ_F_NPI", "FormatCu", 4, 0x0000380007ffull, 0x00000800033cull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x000007f80000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {168, "SETP_LT_F_NPI", "FormatCu", 4, 0x0000380007ffull, 0x0000080002bcull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"imm", 0x000007f80000ull}, {"pd", 0x0000c0000000ull}}, 4, {{"pd", "pd", kOpndPred, true, false, false}, {"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"imm", "imm", kOpndImm, false, true, false}}},
  {169, "CVT_F32_S32", "FormatA", 4, 0x0000f80007ffull, 0x000010000200ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {170, "CVT_F32_U32", "FormatA", 4, 0x0000f80007ffull, 0x000010000300ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {171, "FABS_F0", "FormatA", 4, 0x0000f80007ffull, 0x0000080001c0ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {172, "RCP_F32", "FormatA", 4, 0x0000f80007ffull, 0x000040000000ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {173, "C_FMAX", "FormatKrr", 2, 0x0000000000ffull, 0x00000000005eull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {174, "C_FMIN", "FormatKrr", 2, 0x0000000000ffull, 0x00000000005aull, 2, {{"rd", 0x000000000f00ull}, {"rs", 0x00000000f000ull}}, 3, {{"rd", "rd", kOpndGpr, true, false, false}, {"rd_in", "rd", kOpndGpr, false, false, true}, {"rs", "rs", kOpndGpr, false, false, false}}},
  {175, "FMUL", "FormatA", 4, 0x0000f80007ffull, 0x000008000080ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
  {176, "FMAX", "FormatA", 4, 0x0000f80007ffull, 0x000008000140ull, 4, {{"rd", 0x000000007800ull}, {"rs0", 0x000000078000ull}, {"rs1", 0x000000780000ull}, {"rs2", 0x000007800000ull}}, 4, {{"rd", "rd", kOpndGpr, true, false, false}, {"rs0", "rs0", kOpndGpr, false, false, false}, {"rs1", "rs1", kOpndGpr, false, false, false}, {"rs2", "rs2", kOpndGpr, false, false, false}}},
};
/// The entry whose fixed bits a fetched word (its first byte lowest)
/// matches, or nullptr; bits past the instruction's length are ignored.
inline const OpEnc *encOfWord(uint64_t w) {
  for (const OpEnc &e : kOpEnc) if ((w & e.mask) == e.value) return &e;
  return nullptr;
}
/// The entry FET's predecode finds for a word: the first whose fixed bits
/// within kPredecodeBits, its opcode, the word matches (EI-16, FA rev 96);
/// its other fixed bits unread. The slot count is that entry's row's;
/// gen-ops refuses rows that could both match with different slot rules.
inline constexpr uint64_t kPredecodeBits = 0x7ff;
inline const OpEnc *predecodeOfWord(uint64_t w) {
  for (const OpEnc &e : kOpEnc)
    if ((w & e.mask & kPredecodeBits) == (e.value & kPredecodeBits)) return &e;
  return nullptr;
}
/// A field's value: the word's bits under its mask, packed from bit 0.
inline uint64_t encField(const OpEnc &e, const char *var, uint64_t w, bool *ok = nullptr) {
  for (unsigned i = 0; i != e.nfields; ++i) {
    if (std::string_view(e.fields[i].var) != var) continue;
    uint64_t out = 0; unsigned k = 0;
    for (unsigned p = 0; p != 48; ++p)
      if (e.fields[i].mask >> p & 1) out |= (w >> p & 1) << k++;
    if (ok) *ok = true;
    return out;
  }
  if (ok) *ok = false;
  return 0;
}

// kOpRanges[]: each row's allocated operand values (operand_ranges; TI-861,
// EI's draft), one interval an entry: a field, or its [hi:lo] slice, of
// that opcode's records. A value in none of its key's intervals is
// reserved (F-ILLEGAL, ISA v1.9 section 12), which opRangeBad() names.
struct OpRange { unsigned opcode; const char *field; unsigned hi, lo; uint32_t min, max; };
inline constexpr OpRange kOpRanges[] = {
  {3, "sel", 3, 0, 0u, 7u},
  {21, "sel", 3, 0, 0u, 7u},
  {22, "sel", 3, 0, 0u, 7u},
  {23, "sel", 3, 0, 0u, 7u},
  {66, "payload", 2, 0, 0u, 2u},
  {67, "payload", 5, 0, 0u, 15u},
  {68, "payload", 5, 0, 0u, 15u},
  {68, "payload", 7, 6, 0u, 0u},
  {150, "sel", 3, 0, 0u, 7u},
  {151, "sel", 3, 0, 0u, 7u},
  {152, "sel", 3, 0, 0u, 7u},
  {153, "sel", 3, 0, 0u, 7u},
};
/// The first range of a decoded word's opcode its value lies outside, or
/// nullptr when every one holds.
inline const OpRange *opRangeBad(const OpEnc &e, uint64_t w) {
  for (const OpRange &r : kOpRanges) {
    if (r.opcode != e.opcode) continue;
    const uint64_t v = encField(e, r.field, w) >> r.lo & ((uint64_t(2) << (r.hi - r.lo)) - 1);
    bool in = false;
    for (const OpRange &q : kOpRanges)
      if (q.opcode == r.opcode && q.hi == r.hi && q.lo == r.lo &&
          std::string_view(q.field) == r.field && v >= q.min && v <= q.max) in = true;
    if (!in) return &r;
  }
  return nullptr;
}

// kOpUnclaimed[]: the pinned compiler's instruction records no row stands
// for (FA re:TI-858, D12 (10)), 261 of them; the 30 that encode alike a row's
// (assembler aliases) are the row's words and are left out. DEC reads a
// word that matches one as no row (F-ILLEGAL); an oracle's never does.
struct OpUnclaimed { const char *rec, *format; unsigned bytes; uint64_t mask, value; };
inline constexpr OpUnclaimed kOpUnclaimed[] = {
  {"ABS", "FormatA", 4, 0x0000f80007ffull, 0x000000000500ull},
  {"ADDI_PP", "FormatBpp", 4, 0x0000000007ffull, 0x000000000014ull},
  {"ADD_PP", "FormatApp", 4, 0x0000000007ffull, 0x000000000008ull},
  {"ANDI_P", "FormatBp", 4, 0x0000000007ffull, 0x0000000001d0ull},
  {"ANDNI", "FormatB", 4, 0x0000000007ffull, 0x00000000028cull},
  {"ANDNI_P", "FormatBp", 4, 0x0000000007ffull, 0x000000000290ull},
  {"AND_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000000001c4ull},
  {"BREV", "FormatA", 4, 0x0000f80007ffull, 0x000000000600ull},
  {"CLZ", "FormatA", 4, 0x0000f80007ffull, 0x0000000005c0ull},
  {"COS_F32", "FormatA", 4, 0x0000f80007ffull, 0x000040000180ull},
  {"CVT_D0_S0_R0", "FormatA", 4, 0x0000f80007ffull, 0x000010000000ull},
  {"CVT_D0_S0_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000004ull},
  {"CVT_D0_S0_R0_W16_32", "FormatA", 4, 0x0000f80007ffull, 0x000010000000ull},
  {"CVT_D0_S0_R0_W16_8", "FormatA", 4, 0x0000f80007ffull, 0x000010000000ull},
  {"CVT_D0_S0_R0_W32_16", "FormatA", 4, 0x0000f80007ffull, 0x000010000000ull},
  {"CVT_D0_S0_R0_W32_4", "FormatA", 4, 0x0000f80007ffull, 0x000010000000ull},
  {"CVT_D0_S0_R0_W32_8", "FormatA", 4, 0x0000f80007ffull, 0x000010000000ull},
  {"CVT_D0_S0_R0_W4_32", "FormatA", 4, 0x0000f80007ffull, 0x000010000000ull},
  {"CVT_D0_S0_R0_W8_32", "FormatA", 4, 0x0000f80007ffull, 0x000010000000ull},
  {"CVT_D0_S0_R1", "FormatA", 4, 0x0000f80007ffull, 0x000010000040ull},
  {"CVT_D0_S0_R1_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000044ull},
  {"CVT_D0_S0_R2", "FormatA", 4, 0x0000f80007ffull, 0x000010000080ull},
  {"CVT_D0_S0_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000084ull},
  {"CVT_D0_S0_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000100000c0ull},
  {"CVT_D0_S0_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000800000c4ull},
  {"CVT_D0_S1_R0", "FormatA", 4, 0x0000f80007ffull, 0x000010000100ull},
  {"CVT_D0_S1_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000104ull},
  {"CVT_D0_S1_R0_W16_8", "FormatA", 4, 0x0000f80007ffull, 0x000010000100ull},
  {"CVT_D0_S1_R0_W32_8", "FormatA", 4, 0x0000f80007ffull, 0x000010000100ull},
  {"CVT_D0_S1_R1", "FormatA", 4, 0x0000f80007ffull, 0x000010000140ull},
  {"CVT_D0_S1_R1_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000144ull},
  {"CVT_D0_S1_R2", "FormatA", 4, 0x0000f80007ffull, 0x000010000180ull},
  {"CVT_D0_S1_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000184ull},
  {"CVT_D0_S1_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000100001c0ull},
  {"CVT_D0_S1_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000800001c4ull},
  {"CVT_D0_S2_R1", "FormatA", 4, 0x0000f80007ffull, 0x000010000240ull},
  {"CVT_D0_S2_R1_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000244ull},
  {"CVT_D0_S2_R2", "FormatA", 4, 0x0000f80007ffull, 0x000010000280ull},
  {"CVT_D0_S2_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000284ull},
  {"CVT_D0_S2_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000100002c0ull},
  {"CVT_D0_S2_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000800002c4ull},
  {"CVT_D0_S3_R1", "FormatA", 4, 0x0000f80007ffull, 0x000010000340ull},
  {"CVT_D0_S3_R1_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000344ull},
  {"CVT_D0_S3_R2", "FormatA", 4, 0x0000f80007ffull, 0x000010000380ull},
  {"CVT_D0_S3_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000384ull},
  {"CVT_D0_S3_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000100003c0ull},
  {"CVT_D0_S3_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000800003c4ull},
  {"CVT_D1_S0_R0", "FormatA", 4, 0x0000f80007ffull, 0x000010000400ull},
  {"CVT_D1_S0_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000404ull},
  {"CVT_D1_S0_R0_W8_32", "FormatA", 4, 0x0000f80007ffull, 0x000010000400ull},
  {"CVT_D1_S0_R1", "FormatA", 4, 0x0000f80007ffull, 0x000010000440ull},
  {"CVT_D1_S0_R1_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000444ull},
  {"CVT_D1_S0_R2", "FormatA", 4, 0x0000f80007ffull, 0x000010000480ull},
  {"CVT_D1_S0_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000484ull},
  {"CVT_D1_S0_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000100004c0ull},
  {"CVT_D1_S0_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000800004c4ull},
  {"CVT_D1_S1_R0", "FormatA", 4, 0x0000f80007ffull, 0x000010000500ull},
  {"CVT_D1_S1_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000504ull},
  {"CVT_D1_S1_R1", "FormatA", 4, 0x0000f80007ffull, 0x000010000540ull},
  {"CVT_D1_S1_R1_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000544ull},
  {"CVT_D1_S1_R2", "FormatA", 4, 0x0000f80007ffull, 0x000010000580ull},
  {"CVT_D1_S1_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000584ull},
  {"CVT_D1_S1_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000100005c0ull},
  {"CVT_D1_S1_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000800005c4ull},
  {"CVT_D1_S2_R0", "FormatA", 4, 0x0000f80007ffull, 0x000010000600ull},
  {"CVT_D1_S2_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000604ull},
  {"CVT_D1_S2_R1", "FormatA", 4, 0x0000f80007ffull, 0x000010000640ull},
  {"CVT_D1_S2_R1_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000644ull},
  {"CVT_D1_S2_R2", "FormatA", 4, 0x0000f80007ffull, 0x000010000680ull},
  {"CVT_D1_S2_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000684ull},
  {"CVT_D1_S2_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000100006c0ull},
  {"CVT_D1_S2_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000800006c4ull},
  {"CVT_D1_S3_R0", "FormatA", 4, 0x0000f80007ffull, 0x000010000700ull},
  {"CVT_D1_S3_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000704ull},
  {"CVT_D1_S3_R1", "FormatA", 4, 0x0000f80007ffull, 0x000010000740ull},
  {"CVT_D1_S3_R1_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000744ull},
  {"CVT_D1_S3_R2", "FormatA", 4, 0x0000f80007ffull, 0x000010000780ull},
  {"CVT_D1_S3_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000784ull},
  {"CVT_D1_S3_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000100007c0ull},
  {"CVT_D1_S3_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000800007c4ull},
  {"CVT_D2_S0_R0", "FormatA", 4, 0x0000f80007ffull, 0x000018000000ull},
  {"CVT_D2_S0_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000004ull},
  {"CVT_D2_S0_R2", "FormatA", 4, 0x0000f80007ffull, 0x000018000080ull},
  {"CVT_D2_S0_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000084ull},
  {"CVT_D2_S0_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000180000c0ull},
  {"CVT_D2_S0_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c00000c4ull},
  {"CVT_D2_S1_R0", "FormatA", 4, 0x0000f80007ffull, 0x000018000100ull},
  {"CVT_D2_S1_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000104ull},
  {"CVT_D2_S1_R1", "FormatA", 4, 0x0000f80007ffull, 0x000018000140ull},
  {"CVT_D2_S1_R1_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000144ull},
  {"CVT_D2_S1_R2", "FormatA", 4, 0x0000f80007ffull, 0x000018000180ull},
  {"CVT_D2_S1_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000184ull},
  {"CVT_D2_S1_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000180001c0ull},
  {"CVT_D2_S1_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c00001c4ull},
  {"CVT_D2_S3_R0", "FormatA", 4, 0x0000f80007ffull, 0x000018000300ull},
  {"CVT_D2_S3_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000304ull},
  {"CVT_D3_S0_R0", "FormatA", 4, 0x0000f80007ffull, 0x000018000400ull},
  {"CVT_D3_S0_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000404ull},
  {"CVT_D3_S0_R2", "FormatA", 4, 0x0000f80007ffull, 0x000018000480ull},
  {"CVT_D3_S0_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000484ull},
  {"CVT_D3_S0_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000180004c0ull},
  {"CVT_D3_S0_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c00004c4ull},
  {"CVT_D3_S1_R0", "FormatA", 4, 0x0000f80007ffull, 0x000018000500ull},
  {"CVT_D3_S1_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000504ull},
  {"CVT_D3_S1_R1", "FormatA", 4, 0x0000f80007ffull, 0x000018000540ull},
  {"CVT_D3_S1_R1_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000544ull},
  {"CVT_D3_S1_R2", "FormatA", 4, 0x0000f80007ffull, 0x000018000580ull},
  {"CVT_D3_S1_R2_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000584ull},
  {"CVT_D3_S1_R3", "FormatA", 4, 0x0000f80007ffull, 0x0000180005c0ull},
  {"CVT_D3_S1_R3_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c00005c4ull},
  {"CVT_D3_S2_R0", "FormatA", 4, 0x0000f80007ffull, 0x000018000600ull},
  {"CVT_D3_S2_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000604ull},
  {"CVT_D3_S3_R0", "FormatA", 4, 0x0000f80007ffull, 0x000018000700ull},
  {"CVT_D3_S3_R0_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000704ull},
  {"CVT_F32_U32_P", "FormatAp", 4, 0x0000c00007ffull, 0x000080000304ull},
  {"CVT_S32_F32", "FormatA", 4, 0x0000f80007ffull, 0x000018000040ull},
  {"CVT_S32_F32_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000044ull},
  {"CVT_U32_F32", "FormatA", 4, 0x0000f80007ffull, 0x000018000440ull},
  {"CVT_U32_F32_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000c0000444ull},
  {"C_ABS", "FormatKrr", 2, 0x0000000000ffull, 0x000000000046ull},
  {"C_BALLOT", "FormatKballot", 2, 0x0000000008ffull, 0x0000000000eeull},
  {"C_CALL", "FormatKbra", 2, 0x0000000000ffull, 0x0000000000caull},
  {"C_FADD_F1", "FormatKrr", 2, 0x0000000000ffull, 0x00000000004eull},
  {"C_FMUL_F1", "FormatKrr", 2, 0x0000000000ffull, 0x000000000056ull},
  {"C_LD_SHARED", "FormatKmem", 2, 0x0000000000ffull, 0x00000000006aull},
  {"C_MAX_S", "FormatKrr", 2, 0x0000000000ffull, 0x000000000032ull},
  {"C_MAX_SI", "FormatKri", 2, 0x0000000000ffull, 0x0000000000a6ull},
  {"C_MAX_U", "FormatKrr", 2, 0x0000000000ffull, 0x000000000036ull},
  {"C_MIN_S", "FormatKrr", 2, 0x0000000000ffull, 0x00000000002aull},
  {"C_MIN_SI", "FormatKri", 2, 0x0000000000ffull, 0x0000000000a2ull},
  {"C_MIN_U", "FormatKrr", 2, 0x0000000000ffull, 0x00000000002eull},
  {"C_MOVI", "FormatKri", 2, 0x0000000000ffull, 0x0000000000aaull},
  {"C_SRA", "FormatKrr", 2, 0x0000000000ffull, 0x000000000026ull},
  {"C_ST_SHARED", "FormatKmem", 2, 0x0000000000ffull, 0x00000000006eull},
  {"C_SUBI", "FormatKri", 2, 0x0000000000ffull, 0x000000000086ull},
  {"C_VOTE_ALL", "FormatKvote", 2, 0x00000000e0ffull, 0x0000000000eaull},
  {"C_VOTE_ANY", "FormatKvote", 2, 0x00000000e0ffull, 0x0000000000e6ull},
  {"C_XORI", "FormatKri", 2, 0x0000000000ffull, 0x000000000092ull},
  {"DP2_BF16", "FormatA", 4, 0x0000f80007ffull, 0x000008000500ull},
  {"DP2_F16", "FormatA", 4, 0x0000f80007ffull, 0x000008000540ull},
  {"DP4_ACC", "FormatJ", 2, 0x00000000000full, 0x000000000009ull},
  {"DP4_E4M3", "FormatA", 4, 0x0000f80007ffull, 0x000008000580ull},
  {"DP4_E5M2", "FormatA", 4, 0x0000f80007ffull, 0x0000080005c0ull},
  {"DP4_SS", "FormatA", 4, 0x0000f80007ffull, 0x000008000400ull},
  {"EX2_F32", "FormatA", 4, 0x0000f80007ffull, 0x0000400000c0ull},
  {"FABS_F1", "FormatA", 4, 0x0000f80007ffull, 0x0000080003c0ull},
  {"FADD", "FormatA", 4, 0x0000f80007ffull, 0x000008000000ull},
  {"FADD_F1", "FormatA", 4, 0x0000f80007ffull, 0x000008000200ull},
  {"FADD_F1_W8", "FormatA", 4, 0x0000f80007ffull, 0x000008000200ull},
  {"FADD_P", "FormatAp", 4, 0x0000c00007ffull, 0x000040000004ull},
  {"FADD_W8", "FormatA", 4, 0x0000f80007ffull, 0x000008000000ull},
  {"FFMA_ACC_F1", "FormatJ", 2, 0x00000000000full, 0x000000000005ull},
  {"FFMA_F1", "FormatA", 4, 0x0000f80007ffull, 0x0000080002c0ull},
  {"FMAX_F1", "FormatA", 4, 0x0000f80007ffull, 0x000008000340ull},
  {"FMIN", "FormatA", 4, 0x0000f80007ffull, 0x000008000100ull},
  {"FMIN_F1", "FormatA", 4, 0x0000f80007ffull, 0x000008000300ull},
  {"FMUL_F1", "FormatA", 4, 0x0000f80007ffull, 0x000008000280ull},
  {"FMUL_F1_W8", "FormatA", 4, 0x0000f80007ffull, 0x000008000280ull},
  {"FMUL_P", "FormatAp", 4, 0x0000c00007ffull, 0x000040000084ull},
  {"FNEG_F1", "FormatA", 4, 0x0000f80007ffull, 0x000008000380ull},
  {"FSUB_F1", "FormatA", 4, 0x0000f80007ffull, 0x000008000240ull},
  {"FSUB_F1_W8", "FormatA", 4, 0x0000f80007ffull, 0x000008000240ull},
  {"FSUB_P", "FormatAp", 4, 0x0000c00007ffull, 0x000040000044ull},
  {"LD_PRED_S", "FormatD", 4, 0x0000000007ffull, 0x0000000002a0ull},
  {"LG2_F32", "FormatA", 4, 0x0000f80007ffull, 0x000040000100ull},
  {"MAX_S", "FormatA", 4, 0x0000f80007ffull, 0x000000000400ull},
  {"MAX_S_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000404ull},
  {"MAX_S_W16", "FormatA", 4, 0x0000f80007ffull, 0x000000000400ull},
  {"MAX_U", "FormatA", 4, 0x0000f80007ffull, 0x000000000440ull},
  {"MAX_U_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000444ull},
  {"MIN_S", "FormatA", 4, 0x0000f80007ffull, 0x000000000380ull},
  {"MIN_S_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000384ull},
  {"MIN_S_W16", "FormatA", 4, 0x0000f80007ffull, 0x000000000380ull},
  {"MIN_U", "FormatA", 4, 0x0000f80007ffull, 0x0000000003c0ull},
  {"MIN_U_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000000003c4ull},
  {"MULI_P", "FormatBp", 4, 0x0000000007ffull, 0x000000000090ull},
  {"MUL_HI_S", "FormatA", 4, 0x0000f80007ffull, 0x0000000000c0ull},
  {"MUL_HI_S_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000000000c4ull},
  {"NEG", "FormatA", 4, 0x0000f80007ffull, 0x000000000540ull},
  {"ORI_P", "FormatBp", 4, 0x0000000007ffull, 0x000000000210ull},
  {"PACKI", "FormatB", 4, 0x0000000007ffull, 0x00000000050cull},
  {"PACKI_Z", "FormatB", 4, 0x0000000007ffull, 0x00000000054cull},
  {"POPC", "FormatA", 4, 0x0000f80007ffull, 0x000000000580ull},
  {"SETP_EQ", "FormatC", 4, 0x0000078007ffull, 0x000000000098ull},
  {"SETP_EQ_F", "FormatC", 4, 0x0000078007ffull, 0x000000000318ull},
  {"SETP_EQ_F1", "FormatC", 4, 0x0000078007ffull, 0x000000800318ull},
  {"SETP_EQ_F1_NP", "FormatCu", 4, 0x00003f8007ffull, 0x00000080033cull},
  {"SETP_EQ_F_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000031cull},
  {"SETP_EQ_F_NP", "FormatCu", 4, 0x00003f8007ffull, 0x00000000033cull},
  {"SETP_EQ_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000009cull},
  {"SETP_GE", "FormatC", 4, 0x0000078007ffull, 0x000000000158ull},
  {"SETP_GE_F", "FormatC", 4, 0x0000078007ffull, 0x0000000003d8ull},
  {"SETP_GE_F1", "FormatC", 4, 0x0000078007ffull, 0x0000008003d8ull},
  {"SETP_GE_F1_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000008003fcull},
  {"SETP_GE_F_I", "FormatCp", 4, 0x0000000007ffull, 0x0000000003dcull},
  {"SETP_GE_F_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000000003fcull},
  {"SETP_GE_F_NPI", "FormatCu", 4, 0x0000380007ffull, 0x0000080003fcull},
  {"SETP_GE_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000015cull},
  {"SETP_GE_NP", "FormatCu", 4, 0x00003f8007ffull, 0x00000000017cull},
  {"SETP_GE_NPI", "FormatCu", 4, 0x0000380007ffull, 0x00000800017cull},
  {"SETP_GE_U", "FormatC", 4, 0x0000078007ffull, 0x000000000258ull},
  {"SETP_GE_U_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000025cull},
  {"SETP_GE_U_NP", "FormatCu", 4, 0x00003f8007ffull, 0x00000000027cull},
  {"SETP_GE_U_NPI", "FormatCu", 4, 0x0000380007ffull, 0x00000800027cull},
  {"SETP_GT", "FormatC", 4, 0x0000078007ffull, 0x000000000118ull},
  {"SETP_GT_F", "FormatC", 4, 0x0000078007ffull, 0x000000000398ull},
  {"SETP_GT_F1", "FormatC", 4, 0x0000078007ffull, 0x000000800398ull},
  {"SETP_GT_F1_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000008003bcull},
  {"SETP_GT_F_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000039cull},
  {"SETP_GT_F_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000000003bcull},
  {"SETP_GT_F_NPI", "FormatCu", 4, 0x0000380007ffull, 0x0000080003bcull},
  {"SETP_GT_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000011cull},
  {"SETP_GT_NP", "FormatCu", 4, 0x00003f8007ffull, 0x00000000013cull},
  {"SETP_GT_NPI", "FormatCu", 4, 0x0000380007ffull, 0x00000800013cull},
  {"SETP_GT_U", "FormatC", 4, 0x0000078007ffull, 0x000000000218ull},
  {"SETP_GT_U_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000021cull},
  {"SETP_GT_U_NP", "FormatCu", 4, 0x00003f8007ffull, 0x00000000023cull},
  {"SETP_GT_U_NPI", "FormatCu", 4, 0x0000380007ffull, 0x00000800023cull},
  {"SETP_LE", "FormatC", 4, 0x0000078007ffull, 0x000000000058ull},
  {"SETP_LE_F", "FormatC", 4, 0x0000078007ffull, 0x0000000002d8ull},
  {"SETP_LE_F1", "FormatC", 4, 0x0000078007ffull, 0x0000008002d8ull},
  {"SETP_LE_F1_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000008002fcull},
  {"SETP_LE_F_I", "FormatCp", 4, 0x0000000007ffull, 0x0000000002dcull},
  {"SETP_LE_F_NPI", "FormatCu", 4, 0x0000380007ffull, 0x0000080002fcull},
  {"SETP_LE_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000005cull},
  {"SETP_LE_NPI", "FormatCu", 4, 0x0000380007ffull, 0x00000800007cull},
  {"SETP_LE_U", "FormatC", 4, 0x0000078007ffull, 0x0000000001d8ull},
  {"SETP_LE_U_I", "FormatCp", 4, 0x0000000007ffull, 0x0000000001dcull},
  {"SETP_LE_U_NPI", "FormatCu", 4, 0x0000380007ffull, 0x0000080001fcull},
  {"SETP_LT_F", "FormatC", 4, 0x0000078007ffull, 0x000000000298ull},
  {"SETP_LT_F1", "FormatC", 4, 0x0000078007ffull, 0x000000800298ull},
  {"SETP_LT_F1_NP", "FormatCu", 4, 0x00003f8007ffull, 0x0000008002bcull},
  {"SETP_LT_F_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000029cull},
  {"SETP_LT_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000001cull},
  {"SETP_LT_U", "FormatC", 4, 0x0000078007ffull, 0x000000000198ull},
  {"SETP_LT_U_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000019cull},
  {"SETP_NE", "FormatC", 4, 0x0000078007ffull, 0x0000000000d8ull},
  {"SETP_NE_F", "FormatC", 4, 0x0000078007ffull, 0x000000000358ull},
  {"SETP_NE_F1", "FormatC", 4, 0x0000078007ffull, 0x000000800358ull},
  {"SETP_NE_F1_NP", "FormatCu", 4, 0x00003f8007ffull, 0x00000080037cull},
  {"SETP_NE_F_I", "FormatCp", 4, 0x0000000007ffull, 0x00000000035cull},
  {"SETP_NE_F_NP", "FormatCu", 4, 0x00003f8007ffull, 0x00000000037cull},
  {"SETP_NE_F_NPI", "FormatCu", 4, 0x0000380007ffull, 0x00000800037cull},
  {"SETP_NE_I", "FormatCp", 4, 0x0000000007ffull, 0x0000000000dcull},
  {"SHL_P", "FormatAp", 4, 0x0000c00007ffull, 0x0000000002c4ull},
  {"SHR_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000304ull},
  {"SIN_F32", "FormatA", 4, 0x0000f80007ffull, 0x000040000140ull},
  {"SQRT_F32", "FormatA", 4, 0x0000f80007ffull, 0x000040000080ull},
  {"SRA_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000344ull},
  {"ST_PRED_S", "FormatD", 4, 0x0000000007ffull, 0x0000000002e0ull},
  {"SUBI", "FormatB", 4, 0x0000000007ffull, 0x00000000004cull},
  {"SUBI_P", "FormatBp", 4, 0x0000000007ffull, 0x000000000050ull},
  {"SZ_SHARED_LD_S16", "FormatDidx", 4, 0x0000000007ffull, 0x000000000760ull},
  {"SZ_SHARED_LD_S8", "FormatDidx", 4, 0x0000000007ffull, 0x0000000006e0ull},
  {"SZ_SHARED_LD_U16", "FormatDidx", 4, 0x0000000007ffull, 0x000000000720ull},
  {"SZ_SHARED_LD_U8", "FormatDidx", 4, 0x0000000007ffull, 0x0000000006a0ull},
  {"SZ_SHARED_ST_16", "FormatDidx", 4, 0x0000000007ffull, 0x0000000007e0ull},
  {"SZ_SHARED_ST_8", "FormatDidx", 4, 0x0000000007ffull, 0x0000000007a0ull},
  {"UNPACKI", "FormatB", 4, 0x0000000007ffull, 0x00000000058cull},
  {"XORI_P", "FormatBp", 4, 0x0000000007ffull, 0x000000000250ull},
  {"XOR_P", "FormatAp", 4, 0x0000c00007ffull, 0x000000000244ull},
};
/// The unclaimed record a word matches, or nullptr (never one a row matches).
inline const OpUnclaimed *unclaimedOfWord(uint64_t w) {
  for (const OpUnclaimed &u : kOpUnclaimed) if ((w & u.mask) == u.value) return &u;
  return nullptr;
}

#endif  // CCV_OPS_H
