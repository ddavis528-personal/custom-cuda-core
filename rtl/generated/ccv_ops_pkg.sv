// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-ops.py from params/ops.json (RI-21 (4)).
// Edit the source and regenerate; tools/verify.sh fails if this file is stale.

`ifndef CCV_OPS_PKG_SV
`define CCV_OPS_PKG_SV

`include "ccv_params_pkg.sv"

// The opcode table's codes and the attributes an RTL module's own decode
// reads per opcode (RI-21 (4)). The table is a catalogue: no module uses
// every code, so the unused-parameter warning is off for this file only.
/* verilator lint_off UNUSEDPARAM */
package ccv_ops_pkg;

  // Widths as values, not ccv_prelim_pkg:: references, which Yosys does not
  // resolve inside a package; this file is regenerated when they change.
  localparam int W_OPCODE = 9;  // ccv_prelim_pkg::CCV_L_W_OPCODE
  localparam int N_OPS = 176;

  // Opcodes: a row's position in params/ops.json + 1; 0 is reserved and
  // ccv_prelim_pkg::CCV_OP_PRF_COPY, the all-ones code, is the copy-only op.
  localparam logic [W_OPCODE-1:0] OP_POR = 9'd1;
  localparam logic [W_OPCODE-1:0] OP_MOVI48 = 9'd2;
  localparam logic [W_OPCODE-1:0] OP_SRD_SEL0 = 9'd3;
  localparam logic [W_OPCODE-1:0] OP_LD_GLOBAL = 9'd4;
  localparam logic [W_OPCODE-1:0] OP_MADLO = 9'd5;
  localparam logic [W_OPCODE-1:0] OP_SETP_LT = 9'd6;
  localparam logic [W_OPCODE-1:0] OP_BRA_PRED = 9'd7;
  localparam logic [W_OPCODE-1:0] OP_LD_GLOBAL_IDX = 9'd8;
  localparam logic [W_OPCODE-1:0] OP_C_ADD = 9'd9;
  localparam logic [W_OPCODE-1:0] OP_ADD_P = 9'd10;
  localparam logic [W_OPCODE-1:0] OP_ST_GLOBAL_IDX = 9'd11;
  localparam logic [W_OPCODE-1:0] OP_SZ_GLOBAL_LD_U8 = 9'd12;
  localparam logic [W_OPCODE-1:0] OP_SZ_GLOBAL_LD_S8 = 9'd13;
  localparam logic [W_OPCODE-1:0] OP_SZ_GLOBAL_LD_U16 = 9'd14;
  localparam logic [W_OPCODE-1:0] OP_SZ_GLOBAL_LD_S16 = 9'd15;
  localparam logic [W_OPCODE-1:0] OP_SZ_GLOBAL_ST_8 = 9'd16;
  localparam logic [W_OPCODE-1:0] OP_SZ_GLOBAL_ST_16 = 9'd17;
  localparam logic [W_OPCODE-1:0] OP_C_EXIT = 9'd18;
  localparam logic [W_OPCODE-1:0] OP_MOVI = 9'd19;
  localparam logic [W_OPCODE-1:0] OP_SEL = 9'd20;
  localparam logic [W_OPCODE-1:0] OP_SRD_SEL1 = 9'd21;
  localparam logic [W_OPCODE-1:0] OP_SRD_SEL2 = 9'd22;
  localparam logic [W_OPCODE-1:0] OP_SRD_SEL3 = 9'd23;
  localparam logic [W_OPCODE-1:0] OP_LD_GLOBAL_P = 9'd24;
  localparam logic [W_OPCODE-1:0] OP_ADD = 9'd25;
  localparam logic [W_OPCODE-1:0] OP_MUL_LO = 9'd26;
  localparam logic [W_OPCODE-1:0] OP_C_MUL_LO = 9'd27;
  localparam logic [W_OPCODE-1:0] OP_C_MOV = 9'd28;
  localparam logic [W_OPCODE-1:0] OP_C_ADDI = 9'd29;
  localparam logic [W_OPCODE-1:0] OP_C_SHLI = 9'd30;
  localparam logic [W_OPCODE-1:0] OP_SHLI = 9'd31;
  localparam logic [W_OPCODE-1:0] OP_ADDI48 = 9'd32;
  localparam logic [W_OPCODE-1:0] OP_C_SHRI = 9'd33;
  localparam logic [W_OPCODE-1:0] OP_MADLO_P = 9'd34;
  localparam logic [W_OPCODE-1:0] OP_SETP_EQ_NP = 9'd35;
  localparam logic [W_OPCODE-1:0] OP_SETP_LE_U_NP = 9'd36;
  localparam logic [W_OPCODE-1:0] OP_SETP_LT_U_NP = 9'd37;
  localparam logic [W_OPCODE-1:0] OP_SETP_LT_NPI = 9'd38;
  localparam logic [W_OPCODE-1:0] OP_C_FMUL = 9'd39;
  localparam logic [W_OPCODE-1:0] OP_FNEG_F0 = 9'd40;
  localparam logic [W_OPCODE-1:0] OP_FFMA_F0 = 9'd41;
  localparam logic [W_OPCODE-1:0] OP_FFMA_ACC_F0 = 9'd42;
  localparam logic [W_OPCODE-1:0] OP_ST_GLOBAL = 9'd43;
  localparam logic [W_OPCODE-1:0] OP_C_BRA = 9'd44;
  localparam logic [W_OPCODE-1:0] OP_PMOV_IMM = 9'd45;
  localparam logic [W_OPCODE-1:0] OP_SHFL_IDX = 9'd46;
  localparam logic [W_OPCODE-1:0] OP_SHFL_IDX_R = 9'd47;
  localparam logic [W_OPCODE-1:0] OP_SHFL_UP = 9'd48;
  localparam logic [W_OPCODE-1:0] OP_SHFL_UP_R = 9'd49;
  localparam logic [W_OPCODE-1:0] OP_SHFL_DOWN = 9'd50;
  localparam logic [W_OPCODE-1:0] OP_SHFL_DOWN_R = 9'd51;
  localparam logic [W_OPCODE-1:0] OP_SHFL_BFLY = 9'd52;
  localparam logic [W_OPCODE-1:0] OP_SHFL_BFLY_R = 9'd53;
  localparam logic [W_OPCODE-1:0] OP_VOTE_ANY = 9'd54;
  localparam logic [W_OPCODE-1:0] OP_VOTE_ALL = 9'd55;
  localparam logic [W_OPCODE-1:0] OP_BALLOT = 9'd56;
  localparam logic [W_OPCODE-1:0] OP_UNBALLOT = 9'd57;
  localparam logic [W_OPCODE-1:0] OP_LD_GLOBAL_SLOT = 9'd58;
  localparam logic [W_OPCODE-1:0] OP_ST_GLOBAL_SLOT = 9'd59;
  localparam logic [W_OPCODE-1:0] OP_LD_PRED_G = 9'd60;
  localparam logic [W_OPCODE-1:0] OP_ST_PRED_G = 9'd61;
  localparam logic [W_OPCODE-1:0] OP_LD_LOCAL = 9'd62;
  localparam logic [W_OPCODE-1:0] OP_ST_LOCAL = 9'd63;
  localparam logic [W_OPCODE-1:0] OP_LD_PRED_LOCAL = 9'd64;
  localparam logic [W_OPCODE-1:0] OP_ST_PRED_LOCAL = 9'd65;
  localparam logic [W_OPCODE-1:0] OP_C_FENCE = 9'd66;
  localparam logic [W_OPCODE-1:0] OP_C_BAR_ARRIVE = 9'd67;
  localparam logic [W_OPCODE-1:0] OP_C_BAR_WAIT = 9'd68;
  localparam logic [W_OPCODE-1:0] OP_ADDI = 9'd69;
  localparam logic [W_OPCODE-1:0] OP_ANDI = 9'd70;
  localparam logic [W_OPCODE-1:0] OP_ORI = 9'd71;
  localparam logic [W_OPCODE-1:0] OP_MULI = 9'd72;
  localparam logic [W_OPCODE-1:0] OP_SHRI = 9'd73;
  localparam logic [W_OPCODE-1:0] OP_SRAI = 9'd74;
  localparam logic [W_OPCODE-1:0] OP_C_ANDI = 9'd75;
  localparam logic [W_OPCODE-1:0] OP_AND = 9'd76;
  localparam logic [W_OPCODE-1:0] OP_ANDN = 9'd77;
  localparam logic [W_OPCODE-1:0] OP_OR = 9'd78;
  localparam logic [W_OPCODE-1:0] OP_XOR = 9'd79;
  localparam logic [W_OPCODE-1:0] OP_SUB = 9'd80;
  localparam logic [W_OPCODE-1:0] OP_MUL_HI_U = 9'd81;
  localparam logic [W_OPCODE-1:0] OP_C_AND = 9'd82;
  localparam logic [W_OPCODE-1:0] OP_C_ANDN = 9'd83;
  localparam logic [W_OPCODE-1:0] OP_C_OR = 9'd84;
  localparam logic [W_OPCODE-1:0] OP_C_XOR = 9'd85;
  localparam logic [W_OPCODE-1:0] OP_C_SUB = 9'd86;
  localparam logic [W_OPCODE-1:0] OP_C_NEG = 9'd87;
  localparam logic [W_OPCODE-1:0] OP_C_NOT = 9'd88;
  localparam logic [W_OPCODE-1:0] OP_MAD_ACC = 9'd89;
  localparam logic [W_OPCODE-1:0] OP_CVT_SEXT = 9'd90;
  localparam logic [W_OPCODE-1:0] OP_ADDI_P = 9'd91;
  localparam logic [W_OPCODE-1:0] OP_MOV_P = 9'd92;
  localparam logic [W_OPCODE-1:0] OP_SETP_LT_NP = 9'd93;
  localparam logic [W_OPCODE-1:0] OP_SETP_NE_NP = 9'd94;
  localparam logic [W_OPCODE-1:0] OP_SETP_EQ_NPI = 9'd95;
  localparam logic [W_OPCODE-1:0] OP_SETP_NE_NPI = 9'd96;
  localparam logic [W_OPCODE-1:0] OP_SETP_LT_U_NPI = 9'd97;
  localparam logic [W_OPCODE-1:0] OP_PAND = 9'd98;
  localparam logic [W_OPCODE-1:0] OP_BRA = 9'd99;
  localparam logic [W_OPCODE-1:0] OP_CALL = 9'd100;
  localparam logic [W_OPCODE-1:0] OP_C_RET = 9'd101;
  localparam logic [W_OPCODE-1:0] OP_C_CHWIDTH = 9'd102;
  localparam logic [W_OPCODE-1:0] OP_CHWIDTH_MULTI = 9'd103;
  localparam logic [W_OPCODE-1:0] OP_LD_SHARED = 9'd104;
  localparam logic [W_OPCODE-1:0] OP_ATOM_ADD_G = 9'd105;
  localparam logic [W_OPCODE-1:0] OP_ATOM_MIN_S_G = 9'd106;
  localparam logic [W_OPCODE-1:0] OP_ATOM_MIN_U_G = 9'd107;
  localparam logic [W_OPCODE-1:0] OP_ATOM_MAX_S_G = 9'd108;
  localparam logic [W_OPCODE-1:0] OP_ATOM_MAX_U_G = 9'd109;
  localparam logic [W_OPCODE-1:0] OP_ATOM_AND_G = 9'd110;
  localparam logic [W_OPCODE-1:0] OP_ATOM_OR_G = 9'd111;
  localparam logic [W_OPCODE-1:0] OP_ATOM_XOR_G = 9'd112;
  localparam logic [W_OPCODE-1:0] OP_ATOM_EXCH_G = 9'd113;
  localparam logic [W_OPCODE-1:0] OP_ATOM_ADD_S = 9'd114;
  localparam logic [W_OPCODE-1:0] OP_ATOM_MIN_S_S = 9'd115;
  localparam logic [W_OPCODE-1:0] OP_ATOM_MIN_U_S = 9'd116;
  localparam logic [W_OPCODE-1:0] OP_ATOM_MAX_S_S = 9'd117;
  localparam logic [W_OPCODE-1:0] OP_ATOM_MAX_U_S = 9'd118;
  localparam logic [W_OPCODE-1:0] OP_ATOM_AND_S = 9'd119;
  localparam logic [W_OPCODE-1:0] OP_ATOM_OR_S = 9'd120;
  localparam logic [W_OPCODE-1:0] OP_ATOM_XOR_S = 9'd121;
  localparam logic [W_OPCODE-1:0] OP_ATOM_EXCH_S = 9'd122;
  localparam logic [W_OPCODE-1:0] OP_ATOM_ADD_F_G = 9'd123;
  localparam logic [W_OPCODE-1:0] OP_ATOM_ADD_F_S = 9'd124;
  localparam logic [W_OPCODE-1:0] OP_CAS_G = 9'd125;
  localparam logic [W_OPCODE-1:0] OP_CAS_S = 9'd126;
  localparam logic [W_OPCODE-1:0] OP_ST_SHARED = 9'd127;
  localparam logic [W_OPCODE-1:0] OP_LD_SHARED_IDX = 9'd128;
  localparam logic [W_OPCODE-1:0] OP_ST_SHARED_IDX = 9'd129;
  localparam logic [W_OPCODE-1:0] OP_C_LD_GLOBAL = 9'd130;
  localparam logic [W_OPCODE-1:0] OP_C_ST_GLOBAL = 9'd131;
  localparam logic [W_OPCODE-1:0] OP_C_ORI = 9'd132;
  localparam logic [W_OPCODE-1:0] OP_SUB_P = 9'd133;
  localparam logic [W_OPCODE-1:0] OP_MUL_HI_U_P = 9'd134;
  localparam logic [W_OPCODE-1:0] OP_OR_P = 9'd135;
  localparam logic [W_OPCODE-1:0] OP_SHLI_P = 9'd136;
  localparam logic [W_OPCODE-1:0] OP_SHRI_P = 9'd137;
  localparam logic [W_OPCODE-1:0] OP_C_FADD = 9'd138;
  localparam logic [W_OPCODE-1:0] OP_FSUB = 9'd139;
  localparam logic [W_OPCODE-1:0] OP_CVT_F32_S32_P = 9'd140;
  localparam logic [W_OPCODE-1:0] OP_RCP_U32 = 9'd141;
  localparam logic [W_OPCODE-1:0] OP_RSQRT_F32 = 9'd142;
  localparam logic [W_OPCODE-1:0] OP_RCP_F32_P = 9'd143;
  localparam logic [W_OPCODE-1:0] OP_PXOR = 9'd144;
  localparam logic [W_OPCODE-1:0] OP_C_RECONV = 9'd145;
  localparam logic [W_OPCODE-1:0] OP_PMOV = 9'd146;
  localparam logic [W_OPCODE-1:0] OP_NANOWAIT = 9'd147;
  localparam logic [W_OPCODE-1:0] OP_MONITOR = 9'd148;
  localparam logic [W_OPCODE-1:0] OP_MWAIT = 9'd149;
  localparam logic [W_OPCODE-1:0] OP_SRD_SEL4 = 9'd150;
  localparam logic [W_OPCODE-1:0] OP_SRD_SEL5 = 9'd151;
  localparam logic [W_OPCODE-1:0] OP_SRD_SEL6 = 9'd152;
  localparam logic [W_OPCODE-1:0] OP_SRD_SEL7 = 9'd153;
  localparam logic [W_OPCODE-1:0] OP_BAR_INIT = 9'd154;
  localparam logic [W_OPCODE-1:0] OP_BAR_WAIT_PHASE = 9'd155;
  localparam logic [W_OPCODE-1:0] OP_SHL = 9'd156;
  localparam logic [W_OPCODE-1:0] OP_SHR = 9'd157;
  localparam logic [W_OPCODE-1:0] OP_SRA = 9'd158;
  localparam logic [W_OPCODE-1:0] OP_C_SHL = 9'd159;
  localparam logic [W_OPCODE-1:0] OP_C_SHR = 9'd160;
  localparam logic [W_OPCODE-1:0] OP_C_SRAI = 9'd161;
  localparam logic [W_OPCODE-1:0] OP_SRAI_P = 9'd162;
  localparam logic [W_OPCODE-1:0] OP_XORI = 9'd163;
  localparam logic [W_OPCODE-1:0] OP_SETP_LE_NP = 9'd164;
  localparam logic [W_OPCODE-1:0] OP_SETP_LE_F_NP = 9'd165;
  localparam logic [W_OPCODE-1:0] OP_SETP_LT_F_NP = 9'd166;
  localparam logic [W_OPCODE-1:0] OP_SETP_EQ_F_NPI = 9'd167;
  localparam logic [W_OPCODE-1:0] OP_SETP_LT_F_NPI = 9'd168;
  localparam logic [W_OPCODE-1:0] OP_CVT_F32_S32 = 9'd169;
  localparam logic [W_OPCODE-1:0] OP_CVT_F32_U32 = 9'd170;
  localparam logic [W_OPCODE-1:0] OP_FABS_F0 = 9'd171;
  localparam logic [W_OPCODE-1:0] OP_RCP_F32 = 9'd172;
  localparam logic [W_OPCODE-1:0] OP_C_FMAX = 9'd173;
  localparam logic [W_OPCODE-1:0] OP_C_FMIN = 9'd174;
  localparam logic [W_OPCODE-1:0] OP_FMUL = 9'd175;
  localparam logic [W_OPCODE-1:0] OP_FMAX = 9'd176;

  // uop class (UopClass in sim/skel/stub.h).
  localparam int W_CLS = 4;
  localparam logic [W_CLS-1:0] CLS_ALU = 4'd0;
  localparam logic [W_CLS-1:0] CLS_LOAD = 4'd1;
  localparam logic [W_CLS-1:0] CLS_STORE = 4'd2;
  localparam logic [W_CLS-1:0] CLS_BRANCH = 4'd3;
  localparam logic [W_CLS-1:0] CLS_EXIT = 4'd4;
  localparam logic [W_CLS-1:0] CLS_PRED_LOGIC = 4'd5;
  localparam logic [W_CLS-1:0] CLS_IMM = 4'd6;
  localparam logic [W_CLS-1:0] CLS_FENCE = 4'd7;
  localparam logic [W_CLS-1:0] CLS_BAR_ARRIVE = 4'd8;
  localparam logic [W_CLS-1:0] CLS_BAR_WAIT = 4'd9;
  localparam logic [W_CLS-1:0] CLS_ATOMIC = 4'd10;
  localparam logic [W_CLS-1:0] CLS_NOP = 4'd11;
  localparam logic [W_CLS-1:0] CLS_TIMED_WAIT = 4'd12;
  localparam logic [W_CLS-1:0] CLS_MON_WAIT = 4'd13;
  localparam logic [W_CLS-1:0] CLS_BAR_INIT = 4'd14;
  localparam logic [W_CLS-1:0] CLS_MONITOR = 4'd15;

  // imm_kind (ccv_dec_ooe_uop; immKindOf in sim/skel/stub.h).
  localparam int W_IMM_KIND = 3;
  localparam logic [W_IMM_KIND-1:0] IMM_LITERAL = 3'd0;
  localparam logic [W_IMM_KIND-1:0] IMM_PRED_SRCS = 3'd1;
  localparam logic [W_IMM_KIND-1:0] IMM_WARP_BASE = 3'd2;
  localparam logic [W_IMM_KIND-1:0] IMM_CTAID = 3'd3;
  localparam logic [W_IMM_KIND-1:0] IMM_LANE_CTX = 3'd4;
  localparam logic [W_IMM_KIND-1:0] IMM_PRIV_OFF = 3'd5;
  localparam logic [W_IMM_KIND-1:0] IMM_CALL_LINK = 3'd6;

  // slots (FA-5, TI-836; kSlots* in sim/skel/stub.h).
  localparam logic [1:0] SLOTS_ONE = 2'd0;
  localparam logic [1:0] SLOTS_TWO = 2'd1;
  localparam logic [1:0] SLOTS_MASK_POP = 2'd2;
  localparam logic [1:0] SLOTS_TWO_IF_GUARDED = 2'd3;

  // fet_kind (FA-5, TI-836; kFet* in sim/skel/stub.h).
  localparam logic [2:0] FETK_NONE = 3'd0;
  localparam logic [2:0] FETK_BRANCH = 3'd1;
  localparam logic [2:0] FETK_JUMP = 3'd2;
  localparam logic [2:0] FETK_RET = 3'd3;
  localparam logic [2:0] FETK_BAR_WAIT = 3'd4;
  localparam logic [2:0] FETK_TIMED_WAIT = 3'd5;
  localparam logic [2:0] FETK_EXIT = 3'd6;
  localparam logic [2:0] FETK_CHWIDTH = 3'd7;

  localparam int W_SCHED_ATTR = 22;  // ccv_prelim_pkg::CCV_P_W_SCHED_ATTR

  // An opcode's attributes, MSB first. sched_attr is schedAttrOf()'s
  // value (its pair and commit_width bits, which DEC sets per slot, are
  // 0); imm_kind is immKindOf()'s. The rest are OpInfo's fields, cross
  // as cross_lane (cross is a keyword).
  typedef struct packed {
    logic [3:0] cls;
    logic [2:0] nsrc;
    logic gdst;
    logic pread;
    logic pwrite;
    logic guard;
    logic pdata;
    logic cross_lane;
    logic pxfer;
    logic ret;
    logic [1:0] chw;
    logic shared;
    logic [1:0] slots;
    logic [2:0] fet_kind;
    logic [21:0] sched_attr;
    logic [2:0] imm_kind;
  } ccv_op_attr_t;

  // Pure combinational; an opcode outside the table gives zeros. Each function
  // assigns its name, not return, so Yosys reads it as Verilator does.
  function automatic ccv_op_attr_t ccv_op_attr(input logic [W_OPCODE-1:0] opc);
    ccv_op_attr_t a;
    a = '0;
    case (opc)
      OP_POR: a = {4'd5, 3'd0, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h15200, 3'd1};
      OP_MOVI48: a = {4'd6, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h01400, 3'd0};
      OP_SRD_SEL0: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd2};
      OP_LD_GLOBAL: a = {4'd1, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_MADLO: a = {4'd0, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SETP_LT: a = {4'd0, 3'd2, 1'b0, 1'b1, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_BRA_PRED: a = {4'd3, 3'd0, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd1, 22'h01040, 3'd0};
      OP_LD_GLOBAL_IDX: a = {4'd1, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_C_ADD: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_ADD_P: a = {4'd0, 3'd2, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_ST_GLOBAL_IDX: a = {4'd2, 3'd3, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a083, 3'd0};
      OP_SZ_GLOBAL_LD_U8: a = {4'd1, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_SZ_GLOBAL_LD_S8: a = {4'd1, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_SZ_GLOBAL_LD_U16: a = {4'd1, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_SZ_GLOBAL_LD_S16: a = {4'd1, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_SZ_GLOBAL_ST_8: a = {4'd2, 3'd3, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a083, 3'd0};
      OP_SZ_GLOBAL_ST_16: a = {4'd2, 3'd3, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a083, 3'd0};
      OP_C_EXIT: a = {4'd4, 3'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd6, 22'h01018, 3'd0};
      OP_MOVI: a = {4'd6, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h01400, 3'd0};
      OP_SEL: a = {4'd0, 3'd2, 1'b1, 1'b1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SRD_SEL1: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd3};
      OP_SRD_SEL2: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd4};
      OP_SRD_SEL3: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd5};
      OP_LD_GLOBAL_P: a = {4'd1, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_ADD: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_MUL_LO: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_MUL_LO: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_MOV: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_ADDI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_SHLI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SHLI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_ADDI48: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_SHRI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_MADLO_P: a = {4'd0, 3'd3, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SETP_EQ_NP: a = {4'd0, 3'd2, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_SETP_LE_U_NP: a = {4'd0, 3'd2, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_SETP_LT_U_NP: a = {4'd0, 3'd2, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_SETP_LT_NPI: a = {4'd0, 3'd1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_C_FMUL: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_FNEG_F0: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_FFMA_F0: a = {4'd0, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_FFMA_ACC_F0: a = {4'd0, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_ST_GLOBAL: a = {4'd2, 3'd2, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a083, 3'd0};
      OP_C_BRA: a = {4'd3, 3'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd2, 22'h01040, 3'd0};
      OP_PMOV_IMM: a = {4'd6, 3'd0, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h01200, 3'd0};
      OP_SHFL_IDX: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11c05, 3'd0};
      OP_SHFL_IDX_R: a = {4'd0, 3'd2, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11c05, 3'd0};
      OP_SHFL_UP: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11c05, 3'd0};
      OP_SHFL_UP_R: a = {4'd0, 3'd2, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11c05, 3'd0};
      OP_SHFL_DOWN: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11c05, 3'd0};
      OP_SHFL_DOWN_R: a = {4'd0, 3'd2, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11c05, 3'd0};
      OP_SHFL_BFLY: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11c05, 3'd0};
      OP_SHFL_BFLY_R: a = {4'd0, 3'd2, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11c05, 3'd0};
      OP_VOTE_ANY: a = {4'd0, 3'd0, 1'b0, 1'b1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11a05, 3'd1};
      OP_VOTE_ALL: a = {4'd0, 3'd0, 1'b0, 1'b1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11a05, 3'd1};
      OP_BALLOT: a = {4'd0, 3'd0, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11c05, 3'd1};
      OP_UNBALLOT: a = {4'd0, 3'd1, 1'b0, 1'b1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h11a05, 3'd0};
      OP_LD_GLOBAL_SLOT: a = {4'd1, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_ST_GLOBAL_SLOT: a = {4'd2, 3'd2, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a083, 3'd0};
      OP_LD_PRED_G: a = {4'd1, 3'd1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b1, 1'b0, 2'd0, 1'b0, 2'd2, 3'd0, 22'h0a202, 3'd0};
      OP_ST_PRED_G: a = {4'd2, 3'd1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 2'd0, 1'b0, 2'd2, 3'd0, 22'h0a083, 3'd0};
      OP_LD_LOCAL: a = {4'd1, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_ST_LOCAL: a = {4'd2, 3'd1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a083, 3'd0};
      OP_LD_PRED_LOCAL: a = {4'd1, 3'd0, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b1, 1'b0, 2'd0, 1'b0, 2'd2, 3'd0, 22'h0a202, 3'd0};
      OP_ST_PRED_LOCAL: a = {4'd2, 3'd0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 2'd0, 1'b0, 2'd2, 3'd0, 22'h0a083, 3'd0};
      OP_C_FENCE: a = {4'd7, 3'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h02183, 3'd0};
      OP_C_BAR_ARRIVE: a = {4'd8, 3'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h021a3, 3'd0};
      OP_C_BAR_WAIT: a = {4'd9, 3'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd4, 22'h01010, 3'd0};
      OP_ADDI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_ANDI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_ORI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_MULI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SHRI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SRAI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_ANDI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_AND: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_ANDN: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_OR: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_XOR: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SUB: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_MUL_HI_U: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_AND: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_ANDN: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_OR: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_XOR: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_SUB: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_NEG: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_NOT: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_MAD_ACC: a = {4'd0, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_CVT_SEXT: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_ADDI_P: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_MOV_P: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SETP_LT_NP: a = {4'd0, 3'd2, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_SETP_NE_NP: a = {4'd0, 3'd2, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_SETP_EQ_NPI: a = {4'd0, 3'd1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_SETP_NE_NPI: a = {4'd0, 3'd1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_SETP_LT_U_NPI: a = {4'd0, 3'd1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_PAND: a = {4'd5, 3'd0, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h15200, 3'd1};
      OP_BRA: a = {4'd3, 3'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd2, 22'h01040, 3'd0};
      OP_CALL: a = {4'd3, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd2, 22'h01440, 3'd6};
      OP_C_RET: a = {4'd3, 3'd1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b1, 2'd0, 1'b0, 2'd0, 3'd3, 22'h81040, 3'd0};
      OP_C_CHWIDTH: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd1, 1'b0, 2'd0, 3'd7, 22'h00409, 3'd0};
      OP_CHWIDTH_MULTI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd2, 1'b0, 2'd2, 3'd7, 22'h00409, 3'd0};
      OP_LD_SHARED: a = {4'd1, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_ATOM_ADD_G: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_MIN_S_G: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_MIN_U_G: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_MAX_S_G: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_MAX_U_G: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_AND_G: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_OR_G: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_XOR_G: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_EXCH_G: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_ADD_S: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_MIN_S_S: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_MIN_U_S: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_MAX_S_S: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_MAX_U_S: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_AND_S: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_OR_S: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_XOR_S: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_EXCH_S: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_ADD_F_G: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_ATOM_ADD_F_S: a = {4'd10, 3'd3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a503, 3'd0};
      OP_CAS_G: a = {4'd10, 3'd4, 1'b1, 1'b1, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd1, 3'd0, 22'h0a703, 3'd0};
      OP_CAS_S: a = {4'd10, 3'd4, 1'b1, 1'b1, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd1, 3'd0, 22'h0a703, 3'd0};
      OP_ST_SHARED: a = {4'd2, 3'd2, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd0, 3'd0, 22'h0a083, 3'd0};
      OP_LD_SHARED_IDX: a = {4'd1, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_ST_SHARED_IDX: a = {4'd2, 3'd3, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b1, 2'd0, 3'd0, 22'h0a083, 3'd0};
      OP_C_LD_GLOBAL: a = {4'd1, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a402, 3'd0};
      OP_C_ST_GLOBAL: a = {4'd2, 3'd2, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0a083, 3'd0};
      OP_C_ORI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SUB_P: a = {4'd0, 3'd2, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_MUL_HI_U_P: a = {4'd0, 3'd2, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_OR_P: a = {4'd0, 3'd2, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SHLI_P: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SHRI_P: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_FADD: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_FSUB: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_CVT_F32_S32_P: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_RCP_U32: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0c404, 3'd0};
      OP_RSQRT_F32: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0c404, 3'd0};
      OP_RCP_F32_P: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0c404, 3'd0};
      OP_PXOR: a = {4'd5, 3'd0, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h15200, 3'd1};
      OP_C_RECONV: a = {4'd11, 3'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00028, 3'd0};
      OP_PMOV: a = {4'd5, 3'd0, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h15200, 3'd1};
      OP_NANOWAIT: a = {4'd12, 3'd1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd5, 22'h01030, 3'd0};
      OP_MONITOR: a = {4'd15, 3'd0, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h201000, 3'd0};
      OP_MWAIT: a = {4'd13, 3'd1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd5, 22'h01038, 3'd0};
      OP_SRD_SEL4: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SRD_SEL5: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SRD_SEL6: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SRD_SEL7: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_BAR_INIT: a = {4'd14, 3'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h201008, 3'd0};
      OP_BAR_WAIT_PHASE: a = {4'd9, 3'd0, 1'b0, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd4, 22'h01010, 3'd0};
      OP_SHL: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SHR: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SRA: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_SHL: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_SHR: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_C_SRAI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SRAI_P: a = {4'd0, 3'd1, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_XORI: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SETP_LE_NP: a = {4'd0, 3'd2, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00201, 3'd0};
      OP_SETP_LE_F_NP: a = {4'd0, 3'd2, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04201, 3'd0};
      OP_SETP_LT_F_NP: a = {4'd0, 3'd2, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04201, 3'd0};
      OP_SETP_EQ_F_NPI: a = {4'd0, 3'd1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04201, 3'd0};
      OP_SETP_LT_F_NPI: a = {4'd0, 3'd1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04201, 3'd0};
      OP_CVT_F32_S32: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_CVT_F32_U32: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_FABS_F0: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_RCP_F32: a = {4'd0, 3'd1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h0c404, 3'd0};
      OP_C_FMAX: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_C_FMIN: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_FMUL: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      OP_FMAX: a = {4'd0, 3'd2, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h04401, 3'd0};
      default: a = '0;
    endcase
    ccv_op_attr = a;
  endfunction

  // Encodings (TI-855), from the pinned compiler's TableGen records: a word
  // is the instruction's bytes, its first byte lowest. ENC_<KEY>_MASK and
  // _VALUE are the fixed bits; ENC_<KEY>_F_<FIELD> the bits a field sits in,
  // its bit 0 lowest (ccv_pext extracts it). A row's second and later records
  // are ENC_<KEY>__<RECORD>. No two match one word.
  localparam int W_INSN = 48;
  localparam int W_FMT = 6;
  localparam logic [W_FMT-1:0] FMT_A = 6'd0;
  localparam logic [W_FMT-1:0] FMT_AP = 6'd1;
  localparam logic [W_FMT-1:0] FMT_AP48 = 6'd2;
  localparam logic [W_FMT-1:0] FMT_B = 6'd3;
  localparam logic [W_FMT-1:0] FMT_B48 = 6'd4;
  localparam logic [W_FMT-1:0] FMT_BP = 6'd5;
  localparam logic [W_FMT-1:0] FMT_C = 6'd6;
  localparam logic [W_FMT-1:0] FMT_CU = 6'd7;
  localparam logic [W_FMT-1:0] FMT_D = 6'd8;
  localparam logic [W_FMT-1:0] FMT_DIDX = 6'd9;
  localparam logic [W_FMT-1:0] FMT_DLOCAL = 6'd10;
  localparam logic [W_FMT-1:0] FMT_DP = 6'd11;
  localparam logic [W_FMT-1:0] FMT_DSLOT = 6'd12;
  localparam logic [W_FMT-1:0] FMT_EBARINIT = 6'd13;
  localparam logic [W_FMT-1:0] FMT_EBARWAIT = 6'd14;
  localparam logic [W_FMT-1:0] FMT_EBRA = 6'd15;
  localparam logic [W_FMT-1:0] FMT_EBRAP = 6'd16;
  localparam logic [W_FMT-1:0] FMT_ECALL = 6'd17;
  localparam logic [W_FMT-1:0] FMT_EMON = 6'd18;
  localparam logic [W_FMT-1:0] FMT_EWAIT = 6'd19;
  localparam logic [W_FMT-1:0] FMT_F = 6'd20;
  localparam logic [W_FMT-1:0] FMT_F48 = 6'd21;
  localparam logic [W_FMT-1:0] FMT_GBALLOT = 6'd22;
  localparam logic [W_FMT-1:0] FMT_GSHFL = 6'd23;
  localparam logic [W_FMT-1:0] FMT_GSHFLR = 6'd24;
  localparam logic [W_FMT-1:0] FMT_GUNBALLOT = 6'd25;
  localparam logic [W_FMT-1:0] FMT_GVOTE = 6'd26;
  localparam logic [W_FMT-1:0] FMT_ICHW = 6'd27;
  localparam logic [W_FMT-1:0] FMT_IPMOV = 6'd28;
  localparam logic [W_FMT-1:0] FMT_J = 6'd29;
  localparam logic [W_FMT-1:0] FMT_KBRA = 6'd30;
  localparam logic [W_FMT-1:0] FMT_KCHW = 6'd31;
  localparam logic [W_FMT-1:0] FMT_KMEM = 6'd32;
  localparam logic [W_FMT-1:0] FMT_KPLOG = 6'd33;
  localparam logic [W_FMT-1:0] FMT_KRAW = 6'd34;
  localparam logic [W_FMT-1:0] FMT_KRI = 6'd35;
  localparam logic [W_FMT-1:0] FMT_KRR = 6'd36;
  localparam logic [W_FMT-1:0] FMT_KSRD = 6'd37;
  localparam logic [W_FMT-1:0] FMT_M = 6'd38;
  localparam logic [W_FMT-1:0] FMT_MP = 6'd39;
  // POR: POR, FormatKplog, 2 bytes
  localparam logic [W_INSN-1:0] ENC_POR_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_POR_VALUE = 48'h0000000000f6;
  localparam logic [W_INSN-1:0] ENC_POR_F_PD = 48'h000000000300;
  localparam logic [W_INSN-1:0] ENC_POR_F_PS0 = 48'h000000001c00;
  localparam logic [W_INSN-1:0] ENC_POR_F_PS1 = 48'h00000000e000;
  // MOVI48: MOVI48, FormatF48, 6 bytes
  localparam logic [W_INSN-1:0] ENC_MOVI48_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_MOVI48_VALUE = 48'h00000000002f;
  localparam logic [W_INSN-1:0] ENC_MOVI48_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MOVI48_F_IMM = 48'hffffffff8000;
  // SRD_SEL0: SRD, FormatKsrd, 2 bytes
  localparam logic [W_INSN-1:0] ENC_SRD_SEL0_MASK = 48'h00000000f0ff;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL0_VALUE = 48'h000000000072;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL0_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL0_F_SEL = 48'h00000000f000;
  // LD_GLOBAL: LD_GLOBAL, FormatD, 4 bytes
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_VALUE = 48'h000000000020;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_F_OFF = 48'h0000fff80000;
  // MADLO: MADLO, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_MADLO_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_MADLO_VALUE = 48'h000000000140;
  localparam logic [W_INSN-1:0] ENC_MADLO_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MADLO_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_MADLO_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_MADLO_F_RS2 = 48'h000007800000;
  // SETP_LT: SETP_LT, FormatC, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_LT_MASK = 48'h0000078007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_VALUE = 48'h000000000018;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_PQ = 48'h000038000000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_PD = 48'h0000c0000000;
  // BRA_PRED: BRA_PRED, FormatEbrap, 4 bytes
  localparam logic [W_INSN-1:0] ENC_BRA_PRED_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_BRA_PRED_VALUE = 48'h000000000068;
  localparam logic [W_INSN-1:0] ENC_BRA_PRED_F_OFF = 48'h0000c7fff800;
  localparam logic [W_INSN-1:0] ENC_BRA_PRED_F_PQ = 48'h000038000000;
  // LD_GLOBAL_IDX: LD_GLOBAL_IDX, FormatDidx, 4 bytes
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_IDX_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_IDX_VALUE = 48'h000000000120;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_IDX_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_IDX_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_IDX_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_IDX_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_IDX_F_DISP = 48'h0000ff000000;
  // C_ADD: C_ADD, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_ADD_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_ADD_VALUE = 48'h000000000002;
  localparam logic [W_INSN-1:0] ENC_C_ADD_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_ADD_F_RS = 48'h00000000f000;
  // ADD_P: ADD_P, FormatAp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ADD_P_MASK = 48'h0000c00007ff;
  localparam logic [W_INSN-1:0] ENC_ADD_P_VALUE = 48'h000000000004;
  localparam logic [W_INSN-1:0] ENC_ADD_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ADD_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ADD_P_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ADD_P_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ADD_P_F_PQ = 48'h000038000000;
  // ST_GLOBAL_IDX: ST_GLOBAL_IDX, FormatDidx, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_IDX_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_IDX_VALUE = 48'h000000000160;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_IDX_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_IDX_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_IDX_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_IDX_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_IDX_F_DISP = 48'h0000ff000000;
  // SZ_GLOBAL_LD_U8: SZ_GLOBAL_LD_U8, FormatDidx, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U8_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U8_VALUE = 48'h000000000520;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U8_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U8_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U8_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U8_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U8_F_DISP = 48'h0000ff000000;
  // SZ_GLOBAL_LD_S8: SZ_GLOBAL_LD_S8, FormatDidx, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S8_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S8_VALUE = 48'h000000000560;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S8_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S8_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S8_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S8_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S8_F_DISP = 48'h0000ff000000;
  // SZ_GLOBAL_LD_U16: SZ_GLOBAL_LD_U16, FormatDidx, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U16_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U16_VALUE = 48'h0000000005a0;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U16_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U16_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U16_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U16_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_U16_F_DISP = 48'h0000ff000000;
  // SZ_GLOBAL_LD_S16: SZ_GLOBAL_LD_S16, FormatDidx, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S16_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S16_VALUE = 48'h0000000005e0;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S16_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S16_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S16_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S16_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_LD_S16_F_DISP = 48'h0000ff000000;
  // SZ_GLOBAL_ST_8: SZ_GLOBAL_ST_8, FormatDidx, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_8_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_8_VALUE = 48'h000000000620;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_8_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_8_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_8_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_8_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_8_F_DISP = 48'h0000ff000000;
  // SZ_GLOBAL_ST_16: SZ_GLOBAL_ST_16, FormatDidx, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_16_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_16_VALUE = 48'h000000000660;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_16_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_16_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_16_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_16_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_SZ_GLOBAL_ST_16_F_DISP = 48'h0000ff000000;
  // C_EXIT: C_EXIT, FormatKraw, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_EXIT_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_EXIT_VALUE = 48'h0000000000da;
  localparam logic [W_INSN-1:0] ENC_C_EXIT_F_PAYLOAD = 48'h00000000ff00;
  // MOVI: MOVI, FormatF, 4 bytes
  localparam logic [W_INSN-1:0] ENC_MOVI_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_MOVI_VALUE = 48'h00000000002c;
  localparam logic [W_INSN-1:0] ENC_MOVI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MOVI_F_IMM = 48'h0000ffff8000;
  // SEL: SEL, FormatAp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SEL_MASK = 48'h0000c00007ff;
  localparam logic [W_INSN-1:0] ENC_SEL_VALUE = 48'h0000000004c4;
  localparam logic [W_INSN-1:0] ENC_SEL_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SEL_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SEL_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SEL_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_SEL_F_PQ = 48'h000038000000;
  // SRD_SEL1: SRD, FormatKsrd, 2 bytes
  localparam logic [W_INSN-1:0] ENC_SRD_SEL1_MASK = 48'h00000000f0ff;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL1_VALUE = 48'h000000001072;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL1_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL1_F_SEL = 48'h00000000f000;
  // SRD_SEL2: SRD, FormatKsrd, 2 bytes
  localparam logic [W_INSN-1:0] ENC_SRD_SEL2_MASK = 48'h00000000f0ff;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL2_VALUE = 48'h000000002072;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL2_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL2_F_SEL = 48'h00000000f000;
  // SRD_SEL3: SRD, FormatKsrd, 2 bytes
  localparam logic [W_INSN-1:0] ENC_SRD_SEL3_MASK = 48'h00000000f0ff;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL3_VALUE = 48'h000000003072;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL3_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL3_F_SEL = 48'h00000000f000;
  // LD_GLOBAL_P: LD_GLOBAL_P, FormatDp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_P_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_P_VALUE = 48'h000000000034;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_P_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_P_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_P_F_OFF = 48'h0000c7f80000;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_P_F_PQ = 48'h000038000000;
  // ADD: ADD, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ADD_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_ADD_VALUE = 48'h000000000000;
  localparam logic [W_INSN-1:0] ENC_ADD_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ADD_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ADD_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ADD_F_RS2 = 48'h000007800000;
  // MUL_LO: MUL_LO, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_MUL_LO_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_MUL_LO_VALUE = 48'h000000000080;
  localparam logic [W_INSN-1:0] ENC_MUL_LO_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MUL_LO_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_MUL_LO_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_MUL_LO_F_RS2 = 48'h000007800000;
  // C_MUL_LO: C_MUL_LO, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_MUL_LO_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_MUL_LO_VALUE = 48'h00000000000a;
  localparam logic [W_INSN-1:0] ENC_C_MUL_LO_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_MUL_LO_F_RS = 48'h00000000f000;
  // C_MOV: C_MOV, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_MOV_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_MOV_VALUE = 48'h00000000003a;
  localparam logic [W_INSN-1:0] ENC_C_MOV_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_MOV_F_RS = 48'h00000000f000;
  // C_ADDI: C_ADDI, FormatKri, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_ADDI_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_ADDI_VALUE = 48'h000000000082;
  localparam logic [W_INSN-1:0] ENC_C_ADDI_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_ADDI_F_IMM = 48'h00000000f000;
  // C_SHLI: C_SHLI, FormatKri, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_SHLI_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_SHLI_VALUE = 48'h000000000096;
  localparam logic [W_INSN-1:0] ENC_C_SHLI_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_SHLI_F_IMM = 48'h00000000f000;
  // SHLI: SHLI, FormatB, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHLI_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SHLI_VALUE = 48'h0000000002cc;
  localparam logic [W_INSN-1:0] ENC_SHLI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHLI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHLI_F_IMM = 48'h0000fff80000;
  // ADDI48: ADDI48, FormatB48, 6 bytes
  localparam logic [W_INSN-1:0] ENC_ADDI48_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ADDI48_VALUE = 48'h00000000000f;
  localparam logic [W_INSN-1:0] ENC_ADDI48_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ADDI48_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ADDI48_F_IMM = 48'hfffffff80000;
  // C_SHRI: C_SHRI, FormatKri, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_SHRI_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_SHRI_VALUE = 48'h00000000009a;
  localparam logic [W_INSN-1:0] ENC_C_SHRI_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_SHRI_F_IMM = 48'h00000000f000;
  // MADLO_P: MADLO_P, FormatAp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_MADLO_P_MASK = 48'h0000c00007ff;
  localparam logic [W_INSN-1:0] ENC_MADLO_P_VALUE = 48'h000000000144;
  localparam logic [W_INSN-1:0] ENC_MADLO_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MADLO_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_MADLO_P_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_MADLO_P_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_MADLO_P_F_PQ = 48'h000038000000;
  // SETP_EQ_NP: SETP_EQ_NP, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NP_MASK = 48'h00003f8007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NP_VALUE = 48'h0000000000bc;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NP_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NP_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NP_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NP_F_PD = 48'h0000c0000000;
  // SETP_LE_U_NP: SETP_LE_U_NP, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_LE_U_NP_MASK = 48'h00003f8007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_U_NP_VALUE = 48'h0000000001fc;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_U_NP_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_U_NP_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_U_NP_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_U_NP_F_PD = 48'h0000c0000000;
  // SETP_LT_U_NP: SETP_LT_U_NP, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NP_MASK = 48'h00003f8007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NP_VALUE = 48'h0000000001bc;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NP_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NP_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NP_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NP_F_PD = 48'h0000c0000000;
  // SETP_LT_NPI: SETP_LT_NPI, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NPI_MASK = 48'h0000380007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NPI_VALUE = 48'h00000800003c;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NPI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NPI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NPI_F_IMM = 48'h000007f80000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NPI_F_PD = 48'h0000c0000000;
  // C_FMUL: C_FMUL, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_FMUL_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_FMUL_VALUE = 48'h000000000052;
  localparam logic [W_INSN-1:0] ENC_C_FMUL_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_FMUL_F_RS = 48'h00000000f000;
  // FNEG_F0: FNEG_F0, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_FNEG_F0_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_FNEG_F0_VALUE = 48'h000008000180;
  localparam logic [W_INSN-1:0] ENC_FNEG_F0_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_FNEG_F0_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_FNEG_F0_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_FNEG_F0_F_RS2 = 48'h000007800000;
  // FFMA_F0: FFMA_F0, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_FFMA_F0_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_FFMA_F0_VALUE = 48'h0000080000c0;
  localparam logic [W_INSN-1:0] ENC_FFMA_F0_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_FFMA_F0_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_FFMA_F0_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_FFMA_F0_F_RS2 = 48'h000007800000;
  // FFMA_ACC_F0: FFMA_ACC_F0, FormatJ, 2 bytes
  localparam logic [W_INSN-1:0] ENC_FFMA_ACC_F0_MASK = 48'h00000000000f;
  localparam logic [W_INSN-1:0] ENC_FFMA_ACC_F0_VALUE = 48'h000000000001;
  localparam logic [W_INSN-1:0] ENC_FFMA_ACC_F0_F_RD = 48'h0000000000f0;
  localparam logic [W_INSN-1:0] ENC_FFMA_ACC_F0_F_RS0 = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_FFMA_ACC_F0_F_RS1 = 48'h00000000f000;
  // ST_GLOBAL: ST_GLOBAL, FormatD, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_VALUE = 48'h000000000060;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_F_OFF = 48'h0000fff80000;
  // C_BRA: C_BRA, FormatKbra, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_BRA_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_BRA_VALUE = 48'h0000000000c6;
  localparam logic [W_INSN-1:0] ENC_C_BRA_F_OFF = 48'h00000000ff00;
  // PMOV_IMM: PMOV_IMM, FormatIpmov, 6 bytes
  localparam logic [W_INSN-1:0] ENC_PMOV_IMM_MASK = 48'h00000000fcff;
  localparam logic [W_INSN-1:0] ENC_PMOV_IMM_VALUE = 48'h00000000007b;
  localparam logic [W_INSN-1:0] ENC_PMOV_IMM_F_PD = 48'h000000000300;
  localparam logic [W_INSN-1:0] ENC_PMOV_IMM_F_LANEMASK = 48'hffffffff0000;
  // SHFL_IDX: SHFL_IDX, FormatGshfl, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_MASK = 48'h0000c70007ff;
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_VALUE = 48'h000000000030;
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_F_LANE = 48'h000000f80000;
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_F_PQ = 48'h000038000000;
  // SHFL_IDX_R: SHFL_IDX_R, FormatGshflR, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_R_MASK = 48'h0000c78007ff;
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_R_VALUE = 48'h000000000430;
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_R_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_R_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_R_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SHFL_IDX_R_F_PQ = 48'h000038000000;
  // SHFL_UP: SHFL_UP, FormatGshfl, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_MASK = 48'h0000c70007ff;
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_VALUE = 48'h000000000070;
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_F_LANE = 48'h000000f80000;
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_F_PQ = 48'h000038000000;
  // SHFL_UP_R: SHFL_UP_R, FormatGshflR, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_R_MASK = 48'h0000c78007ff;
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_R_VALUE = 48'h000000000470;
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_R_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_R_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_R_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SHFL_UP_R_F_PQ = 48'h000038000000;
  // SHFL_DOWN: SHFL_DOWN, FormatGshfl, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_MASK = 48'h0000c70007ff;
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_VALUE = 48'h0000000000b0;
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_F_LANE = 48'h000000f80000;
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_F_PQ = 48'h000038000000;
  // SHFL_DOWN_R: SHFL_DOWN_R, FormatGshflR, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_R_MASK = 48'h0000c78007ff;
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_R_VALUE = 48'h0000000004b0;
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_R_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_R_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_R_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SHFL_DOWN_R_F_PQ = 48'h000038000000;
  // SHFL_BFLY: SHFL_BFLY, FormatGshfl, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_MASK = 48'h0000c70007ff;
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_VALUE = 48'h0000000000f0;
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_F_LANE = 48'h000000f80000;
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_F_PQ = 48'h000038000000;
  // SHFL_BFLY_R: SHFL_BFLY_R, FormatGshflR, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_R_MASK = 48'h0000c78007ff;
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_R_VALUE = 48'h0000000004f0;
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_R_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_R_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_R_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SHFL_BFLY_R_F_PQ = 48'h000038000000;
  // VOTE_ANY: VOTE_ANY, FormatGvote, 4 bytes
  localparam logic [W_INSN-1:0] ENC_VOTE_ANY_MASK = 48'h000007c7ffff;
  localparam logic [W_INSN-1:0] ENC_VOTE_ANY_VALUE = 48'h000000000130;
  localparam logic [W_INSN-1:0] ENC_VOTE_ANY_F_PS = 48'h000000380000;
  localparam logic [W_INSN-1:0] ENC_VOTE_ANY_F_PQ = 48'h000038000000;
  localparam logic [W_INSN-1:0] ENC_VOTE_ANY_F_PD = 48'h0000c0000000;
  // VOTE_ALL: VOTE_ALL, FormatGvote, 4 bytes
  localparam logic [W_INSN-1:0] ENC_VOTE_ALL_MASK = 48'h000007c7ffff;
  localparam logic [W_INSN-1:0] ENC_VOTE_ALL_VALUE = 48'h000000000170;
  localparam logic [W_INSN-1:0] ENC_VOTE_ALL_F_PS = 48'h000000380000;
  localparam logic [W_INSN-1:0] ENC_VOTE_ALL_F_PQ = 48'h000038000000;
  localparam logic [W_INSN-1:0] ENC_VOTE_ALL_F_PD = 48'h0000c0000000;
  // BALLOT: BALLOT, FormatGballot, 4 bytes
  localparam logic [W_INSN-1:0] ENC_BALLOT_MASK = 48'h0000c7c787ff;
  localparam logic [W_INSN-1:0] ENC_BALLOT_VALUE = 48'h000000000230;
  localparam logic [W_INSN-1:0] ENC_BALLOT_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_BALLOT_F_PS = 48'h000000380000;
  localparam logic [W_INSN-1:0] ENC_BALLOT_F_PQ = 48'h000038000000;
  // UNBALLOT: UNBALLOT, FormatGunballot, 4 bytes
  localparam logic [W_INSN-1:0] ENC_UNBALLOT_MASK = 48'h000007f87fff;
  localparam logic [W_INSN-1:0] ENC_UNBALLOT_VALUE = 48'h000000000270;
  localparam logic [W_INSN-1:0] ENC_UNBALLOT_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_UNBALLOT_F_PQ = 48'h000038000000;
  localparam logic [W_INSN-1:0] ENC_UNBALLOT_F_PD = 48'h0000c0000000;
  // LD_GLOBAL_SLOT: LD_GLOBAL_SLOT, FormatDslot, 4 bytes
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_SLOT_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_SLOT_VALUE = 48'h000000000320;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_SLOT_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_SLOT_F_SLOT = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_SLOT_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_SLOT_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_LD_GLOBAL_SLOT_F_DISP = 48'h0000ff000000;
  // ST_GLOBAL_SLOT: ST_GLOBAL_SLOT, FormatDslot, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_SLOT_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_SLOT_VALUE = 48'h000000000360;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_SLOT_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_SLOT_F_SLOT = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_SLOT_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_SLOT_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_ST_GLOBAL_SLOT_F_DISP = 48'h0000ff000000;
  // LD_PRED_G: LD_PRED_G, FormatD, 4 bytes
  localparam logic [W_INSN-1:0] ENC_LD_PRED_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_LD_PRED_G_VALUE = 48'h000000000220;
  localparam logic [W_INSN-1:0] ENC_LD_PRED_G_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_LD_PRED_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_LD_PRED_G_F_OFF = 48'h0000fff80000;
  // ST_PRED_G: ST_PRED_G, FormatD, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ST_PRED_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ST_PRED_G_VALUE = 48'h000000000260;
  localparam logic [W_INSN-1:0] ENC_ST_PRED_G_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ST_PRED_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ST_PRED_G_F_OFF = 48'h0000fff80000;
  // LD_LOCAL: LD_LOCAL, FormatDlocal, 4 bytes
  localparam logic [W_INSN-1:0] ENC_LD_LOCAL_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_LD_LOCAL_VALUE = 48'h000000000420;
  localparam logic [W_INSN-1:0] ENC_LD_LOCAL_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_LD_LOCAL_F_OFF = 48'h0000ffff8000;
  // ST_LOCAL: ST_LOCAL, FormatDlocal, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ST_LOCAL_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ST_LOCAL_VALUE = 48'h000000000460;
  localparam logic [W_INSN-1:0] ENC_ST_LOCAL_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ST_LOCAL_F_OFF = 48'h0000ffff8000;
  // LD_PRED_LOCAL: LD_PRED_LOCAL, FormatDlocal, 4 bytes
  localparam logic [W_INSN-1:0] ENC_LD_PRED_LOCAL_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_LD_PRED_LOCAL_VALUE = 48'h0000000004a0;
  localparam logic [W_INSN-1:0] ENC_LD_PRED_LOCAL_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_LD_PRED_LOCAL_F_OFF = 48'h0000ffff8000;
  // ST_PRED_LOCAL: ST_PRED_LOCAL, FormatDlocal, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ST_PRED_LOCAL_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ST_PRED_LOCAL_VALUE = 48'h0000000004e0;
  localparam logic [W_INSN-1:0] ENC_ST_PRED_LOCAL_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ST_PRED_LOCAL_F_OFF = 48'h0000ffff8000;
  // C_FENCE: C_FENCE, FormatKraw, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_FENCE_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_FENCE_VALUE = 48'h0000000000e2;
  localparam logic [W_INSN-1:0] ENC_C_FENCE_F_PAYLOAD = 48'h00000000ff00;
  // C_BAR_ARRIVE: C_BAR_ARRIVE, FormatKraw, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_BAR_ARRIVE_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_BAR_ARRIVE_VALUE = 48'h0000000000ce;
  localparam logic [W_INSN-1:0] ENC_C_BAR_ARRIVE_F_PAYLOAD = 48'h00000000ff00;
  // C_BAR_WAIT: C_BAR_WAIT, FormatKraw, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_BAR_WAIT_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_BAR_WAIT_VALUE = 48'h0000000000d2;
  localparam logic [W_INSN-1:0] ENC_C_BAR_WAIT_F_PAYLOAD = 48'h00000000ff00;
  // ADDI: ADDI, FormatB, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ADDI_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ADDI_VALUE = 48'h00000000000c;
  localparam logic [W_INSN-1:0] ENC_ADDI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ADDI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ADDI_F_IMM = 48'h0000fff80000;
  // ANDI: ANDI, FormatB, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ANDI_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ANDI_VALUE = 48'h0000000001cc;
  localparam logic [W_INSN-1:0] ENC_ANDI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ANDI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ANDI_F_IMM = 48'h0000fff80000;
  // ORI: ORI, FormatB, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ORI_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ORI_VALUE = 48'h00000000020c;
  localparam logic [W_INSN-1:0] ENC_ORI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ORI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ORI_F_IMM = 48'h0000fff80000;
  // MULI: MULI, FormatB, 4 bytes
  localparam logic [W_INSN-1:0] ENC_MULI_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_MULI_VALUE = 48'h00000000008c;
  localparam logic [W_INSN-1:0] ENC_MULI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MULI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_MULI_F_IMM = 48'h0000fff80000;
  // SHRI: SHRI, FormatB, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHRI_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SHRI_VALUE = 48'h00000000030c;
  localparam logic [W_INSN-1:0] ENC_SHRI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHRI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHRI_F_IMM = 48'h0000fff80000;
  // SRAI: SRAI, FormatB, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SRAI_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SRAI_VALUE = 48'h00000000034c;
  localparam logic [W_INSN-1:0] ENC_SRAI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SRAI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SRAI_F_IMM = 48'h0000fff80000;
  // C_ANDI: C_ANDI, FormatKri, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_ANDI_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_ANDI_VALUE = 48'h00000000008a;
  localparam logic [W_INSN-1:0] ENC_C_ANDI_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_ANDI_F_IMM = 48'h00000000f000;
  // AND: AND, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_AND_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_AND_VALUE = 48'h0000000001c0;
  localparam logic [W_INSN-1:0] ENC_AND_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_AND_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_AND_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_AND_F_RS2 = 48'h000007800000;
  // ANDN: ANDN, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ANDN_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_ANDN_VALUE = 48'h000000000280;
  localparam logic [W_INSN-1:0] ENC_ANDN_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ANDN_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ANDN_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ANDN_F_RS2 = 48'h000007800000;
  // OR: OR, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_OR_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_OR_VALUE = 48'h000000000200;
  localparam logic [W_INSN-1:0] ENC_OR_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_OR_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_OR_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_OR_F_RS2 = 48'h000007800000;
  // XOR: XOR, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_XOR_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_XOR_VALUE = 48'h000000000240;
  localparam logic [W_INSN-1:0] ENC_XOR_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_XOR_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_XOR_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_XOR_F_RS2 = 48'h000007800000;
  // SUB: SUB, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SUB_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_SUB_VALUE = 48'h000000000040;
  localparam logic [W_INSN-1:0] ENC_SUB_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SUB_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SUB_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SUB_F_RS2 = 48'h000007800000;
  // MUL_HI_U: MUL_HI_U, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_VALUE = 48'h000000000100;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_F_RS2 = 48'h000007800000;
  // C_AND: C_AND, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_AND_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_AND_VALUE = 48'h00000000000e;
  localparam logic [W_INSN-1:0] ENC_C_AND_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_AND_F_RS = 48'h00000000f000;
  // C_ANDN: C_ANDN, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_ANDN_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_ANDN_VALUE = 48'h00000000001a;
  localparam logic [W_INSN-1:0] ENC_C_ANDN_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_ANDN_F_RS = 48'h00000000f000;
  // C_OR: C_OR, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_OR_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_OR_VALUE = 48'h000000000012;
  localparam logic [W_INSN-1:0] ENC_C_OR_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_OR_F_RS = 48'h00000000f000;
  // C_XOR: C_XOR, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_XOR_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_XOR_VALUE = 48'h000000000016;
  localparam logic [W_INSN-1:0] ENC_C_XOR_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_XOR_F_RS = 48'h00000000f000;
  // C_SUB: C_SUB, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_SUB_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_SUB_VALUE = 48'h000000000006;
  localparam logic [W_INSN-1:0] ENC_C_SUB_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_SUB_F_RS = 48'h00000000f000;
  // C_NEG: C_NEG, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_NEG_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_NEG_VALUE = 48'h00000000003e;
  localparam logic [W_INSN-1:0] ENC_C_NEG_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_NEG_F_RS = 48'h00000000f000;
  // C_NOT: C_NOT, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_NOT_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_NOT_VALUE = 48'h000000000042;
  localparam logic [W_INSN-1:0] ENC_C_NOT_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_NOT_F_RS = 48'h00000000f000;
  // MAD_ACC: MAD_ACC, FormatJ, 2 bytes
  localparam logic [W_INSN-1:0] ENC_MAD_ACC_MASK = 48'h00000000000f;
  localparam logic [W_INSN-1:0] ENC_MAD_ACC_VALUE = 48'h00000000000d;
  localparam logic [W_INSN-1:0] ENC_MAD_ACC_F_RD = 48'h0000000000f0;
  localparam logic [W_INSN-1:0] ENC_MAD_ACC_F_RS0 = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_MAD_ACC_F_RS1 = 48'h00000000f000;
  // CVT_SEXT: CVT_SEXT, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_CVT_SEXT_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_CVT_SEXT_VALUE = 48'h000018000200;
  localparam logic [W_INSN-1:0] ENC_CVT_SEXT_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_CVT_SEXT_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_CVT_SEXT_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_CVT_SEXT_F_RS2 = 48'h000007800000;
  // ADDI_P: ADDI_P, FormatBp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ADDI_P_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ADDI_P_VALUE = 48'h000000000010;
  localparam logic [W_INSN-1:0] ENC_ADDI_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ADDI_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ADDI_P_F_IMM = 48'h0000c7f80000;
  localparam logic [W_INSN-1:0] ENC_ADDI_P_F_PQ = 48'h000038000000;
  // MOV_P: MOV_P, FormatAp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_MOV_P_MASK = 48'h0000c00007ff;
  localparam logic [W_INSN-1:0] ENC_MOV_P_VALUE = 48'h000000000484;
  localparam logic [W_INSN-1:0] ENC_MOV_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MOV_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_MOV_P_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_MOV_P_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_MOV_P_F_PQ = 48'h000038000000;
  // SETP_LT_NP: SETP_LT_NP, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NP_MASK = 48'h00003f8007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NP_VALUE = 48'h00000000003c;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NP_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NP_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NP_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_NP_F_PD = 48'h0000c0000000;
  // SETP_NE_NP: SETP_NE_NP, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NP_MASK = 48'h00003f8007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NP_VALUE = 48'h0000000000fc;
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NP_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NP_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NP_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NP_F_PD = 48'h0000c0000000;
  // SETP_EQ_NPI: SETP_EQ_NPI, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NPI_MASK = 48'h0000380007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NPI_VALUE = 48'h0000080000bc;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NPI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NPI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NPI_F_IMM = 48'h000007f80000;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_NPI_F_PD = 48'h0000c0000000;
  // SETP_NE_NPI: SETP_NE_NPI, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NPI_MASK = 48'h0000380007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NPI_VALUE = 48'h0000080000fc;
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NPI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NPI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NPI_F_IMM = 48'h000007f80000;
  localparam logic [W_INSN-1:0] ENC_SETP_NE_NPI_F_PD = 48'h0000c0000000;
  // SETP_LT_U_NPI: SETP_LT_U_NPI, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NPI_MASK = 48'h0000380007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NPI_VALUE = 48'h0000080001bc;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NPI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NPI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NPI_F_IMM = 48'h000007f80000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_U_NPI_F_PD = 48'h0000c0000000;
  // PAND: PAND, FormatKplog, 2 bytes
  localparam logic [W_INSN-1:0] ENC_PAND_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_PAND_VALUE = 48'h0000000000f2;
  localparam logic [W_INSN-1:0] ENC_PAND_F_PD = 48'h000000000300;
  localparam logic [W_INSN-1:0] ENC_PAND_F_PS0 = 48'h000000001c00;
  localparam logic [W_INSN-1:0] ENC_PAND_F_PS1 = 48'h00000000e000;
  // BRA: BRA, FormatEbra, 4 bytes
  localparam logic [W_INSN-1:0] ENC_BRA_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_BRA_VALUE = 48'h000000000028;
  localparam logic [W_INSN-1:0] ENC_BRA_F_OFF = 48'h0000fffff800;
  // CALL: CALL, FormatEcall, 4 bytes
  localparam logic [W_INSN-1:0] ENC_CALL_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_CALL_VALUE = 48'h0000000000a8;
  localparam logic [W_INSN-1:0] ENC_CALL_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_CALL_F_OFF = 48'h0000ffff8000;
  // C_RET: C_RET, FormatKraw, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_RET_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_RET_VALUE = 48'h0000000000d6;
  localparam logic [W_INSN-1:0] ENC_C_RET_F_PAYLOAD = 48'h00000000ff00;
  // C_CHWIDTH: C_CHWIDTH, FormatKchw, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_CHWIDTH_MASK = 48'h00000000c0ff;
  localparam logic [W_INSN-1:0] ENC_C_CHWIDTH_VALUE = 48'h0000000000c2;
  localparam logic [W_INSN-1:0] ENC_C_CHWIDTH_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_CHWIDTH_F_WIDTH = 48'h000000003000;
  // CHWIDTH_MULTI: CHWIDTH_MULTI, FormatIchw, 4 bytes
  localparam logic [W_INSN-1:0] ENC_CHWIDTH_MULTI_MASK = 48'h0000fc0000ff;
  localparam logic [W_INSN-1:0] ENC_CHWIDTH_MULTI_VALUE = 48'h000000000038;
  localparam logic [W_INSN-1:0] ENC_CHWIDTH_MULTI_F_REGMASK = 48'h000000ffff00;
  localparam logic [W_INSN-1:0] ENC_CHWIDTH_MULTI_F_WIDTH = 48'h000003000000;
  // LD_SHARED: LD_SHARED, FormatD, 4 bytes
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_VALUE = 48'h0000000000a0;
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_F_OFF = 48'h0000fff80000;
  // ATOM_ADD_G: ATOM_ADD_G, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_G_VALUE = 48'h000000000024;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_G_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_G_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_G_F_DISP = 48'h0000f0000000;
  // ATOM_MIN_S_G: ATOM_MIN_S_G, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_G_VALUE = 48'h000000000064;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_G_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_G_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_G_F_DISP = 48'h0000f0000000;
  // ATOM_MIN_U_G: ATOM_MIN_U_G, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_G_VALUE = 48'h0000000000a4;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_G_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_G_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_G_F_DISP = 48'h0000f0000000;
  // ATOM_MAX_S_G: ATOM_MAX_S_G, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_G_VALUE = 48'h0000000000e4;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_G_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_G_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_G_F_DISP = 48'h0000f0000000;
  // ATOM_MAX_U_G: ATOM_MAX_U_G, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_G_VALUE = 48'h000000000124;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_G_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_G_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_G_F_DISP = 48'h0000f0000000;
  // ATOM_AND_G: ATOM_AND_G, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_G_VALUE = 48'h000000000164;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_G_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_G_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_G_F_DISP = 48'h0000f0000000;
  // ATOM_OR_G: ATOM_OR_G, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_G_VALUE = 48'h0000000001a4;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_G_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_G_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_G_F_DISP = 48'h0000f0000000;
  // ATOM_XOR_G: ATOM_XOR_G, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_G_VALUE = 48'h0000000001e4;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_G_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_G_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_G_F_DISP = 48'h0000f0000000;
  // ATOM_EXCH_G: ATOM_EXCH_G, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_G_VALUE = 48'h000000000224;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_G_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_G_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_G_F_DISP = 48'h0000f0000000;
  // ATOM_ADD_S: ATOM_ADD_S, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_S_VALUE = 48'h000000000424;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_S_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_S_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_S_F_DISP = 48'h0000f0000000;
  // ATOM_MIN_S_S: ATOM_MIN_S_S, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_S_VALUE = 48'h000000000464;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_S_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_S_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_S_S_F_DISP = 48'h0000f0000000;
  // ATOM_MIN_U_S: ATOM_MIN_U_S, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_S_VALUE = 48'h0000000004a4;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_S_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_S_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MIN_U_S_F_DISP = 48'h0000f0000000;
  // ATOM_MAX_S_S: ATOM_MAX_S_S, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_S_VALUE = 48'h0000000004e4;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_S_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_S_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_S_S_F_DISP = 48'h0000f0000000;
  // ATOM_MAX_U_S: ATOM_MAX_U_S, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_S_VALUE = 48'h000000000524;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_S_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_S_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_MAX_U_S_F_DISP = 48'h0000f0000000;
  // ATOM_AND_S: ATOM_AND_S, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_S_VALUE = 48'h000000000564;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_S_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_S_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_AND_S_F_DISP = 48'h0000f0000000;
  // ATOM_OR_S: ATOM_OR_S, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_S_VALUE = 48'h0000000005a4;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_S_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_S_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_OR_S_F_DISP = 48'h0000f0000000;
  // ATOM_XOR_S: ATOM_XOR_S, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_S_VALUE = 48'h0000000005e4;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_S_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_S_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_XOR_S_F_DISP = 48'h0000f0000000;
  // ATOM_EXCH_S: ATOM_EXCH_S, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_S_VALUE = 48'h000000000624;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_S_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_S_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_EXCH_S_F_DISP = 48'h0000f0000000;
  // ATOM_ADD_F_G: ATOM_ADD_F_G, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_G_VALUE = 48'h000000000264;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_G_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_G_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_G_F_DISP = 48'h0000f0000000;
  // ATOM_ADD_F_S: ATOM_ADD_F_S, FormatM, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_S_VALUE = 48'h000000000664;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_S_F_RINDEX = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_S_F_SCALE = 48'h000008000000;
  localparam logic [W_INSN-1:0] ENC_ATOM_ADD_F_S_F_DISP = 48'h0000f0000000;
  // CAS_G: CAS_G, FormatMp, 6 bytes
  localparam logic [W_INSN-1:0] ENC_CAS_G_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_CAS_G_VALUE = 48'h000000000427;
  localparam logic [W_INSN-1:0] ENC_CAS_G_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_CAS_G_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_CAS_G_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_CAS_G_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_CAS_G_F_PQ = 48'h000038000000;
  localparam logic [W_INSN-1:0] ENC_CAS_G_F_PD = 48'h0000c0000000;
  localparam logic [W_INSN-1:0] ENC_CAS_G_F_RINDEX = 48'h000f00000000;
  localparam logic [W_INSN-1:0] ENC_CAS_G_F_SCALE = 48'h001000000000;
  localparam logic [W_INSN-1:0] ENC_CAS_G_F_DISP = 48'hffe000000000;
  // CAS_S: CAS_S, FormatMp, 6 bytes
  localparam logic [W_INSN-1:0] ENC_CAS_S_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_CAS_S_VALUE = 48'h000000000467;
  localparam logic [W_INSN-1:0] ENC_CAS_S_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_CAS_S_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_CAS_S_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_CAS_S_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_CAS_S_F_PQ = 48'h000038000000;
  localparam logic [W_INSN-1:0] ENC_CAS_S_F_PD = 48'h0000c0000000;
  localparam logic [W_INSN-1:0] ENC_CAS_S_F_RINDEX = 48'h000f00000000;
  localparam logic [W_INSN-1:0] ENC_CAS_S_F_SCALE = 48'h001000000000;
  localparam logic [W_INSN-1:0] ENC_CAS_S_F_DISP = 48'hffe000000000;
  // ST_SHARED: ST_SHARED, FormatD, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_VALUE = 48'h0000000000e0;
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_F_OFF = 48'h0000fff80000;
  // LD_SHARED_IDX: LD_SHARED_IDX, FormatDidx, 4 bytes
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_IDX_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_IDX_VALUE = 48'h0000000001a0;
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_IDX_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_IDX_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_IDX_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_IDX_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_LD_SHARED_IDX_F_DISP = 48'h0000ff000000;
  // ST_SHARED_IDX: ST_SHARED_IDX, FormatDidx, 4 bytes
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_IDX_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_IDX_VALUE = 48'h0000000001e0;
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_IDX_F_RDATA = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_IDX_F_RBASE = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_IDX_F_RINDEX = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_IDX_F_SCALE = 48'h000000800000;
  localparam logic [W_INSN-1:0] ENC_ST_SHARED_IDX_F_DISP = 48'h0000ff000000;
  // C_LD_GLOBAL: C_LD_GLOBAL, FormatKmem, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_LD_GLOBAL_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_LD_GLOBAL_VALUE = 48'h000000000062;
  localparam logic [W_INSN-1:0] ENC_C_LD_GLOBAL_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_LD_GLOBAL_F_RBASE = 48'h00000000f000;
  // C_ST_GLOBAL: C_ST_GLOBAL, FormatKmem, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_ST_GLOBAL_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_ST_GLOBAL_VALUE = 48'h000000000066;
  localparam logic [W_INSN-1:0] ENC_C_ST_GLOBAL_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_ST_GLOBAL_F_RBASE = 48'h00000000f000;
  // C_ORI: C_ORI, FormatKri, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_ORI_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_ORI_VALUE = 48'h00000000008e;
  localparam logic [W_INSN-1:0] ENC_C_ORI_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_ORI_F_IMM = 48'h00000000f000;
  // SUB_P: SUB_P, FormatAp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SUB_P_MASK = 48'h0000c00007ff;
  localparam logic [W_INSN-1:0] ENC_SUB_P_VALUE = 48'h000000000044;
  localparam logic [W_INSN-1:0] ENC_SUB_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SUB_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SUB_P_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SUB_P_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_SUB_P_F_PQ = 48'h000038000000;
  // MUL_HI_U_P: MUL_HI_U_P, FormatAp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_P_MASK = 48'h0000c00007ff;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_P_VALUE = 48'h000000000104;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_P_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_P_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_MUL_HI_U_P_F_PQ = 48'h000038000000;
  // OR_P: OR_P, FormatAp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_OR_P_MASK = 48'h0000c00007ff;
  localparam logic [W_INSN-1:0] ENC_OR_P_VALUE = 48'h000000000204;
  localparam logic [W_INSN-1:0] ENC_OR_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_OR_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_OR_P_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_OR_P_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_OR_P_F_PQ = 48'h000038000000;
  // SHLI_P: SHLI_P, FormatBp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHLI_P_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SHLI_P_VALUE = 48'h0000000002d0;
  localparam logic [W_INSN-1:0] ENC_SHLI_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHLI_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHLI_P_F_IMM = 48'h0000c7f80000;
  localparam logic [W_INSN-1:0] ENC_SHLI_P_F_PQ = 48'h000038000000;
  // SHRI_P: SHRI_P, FormatBp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHRI_P_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SHRI_P_VALUE = 48'h000000000310;
  localparam logic [W_INSN-1:0] ENC_SHRI_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHRI_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHRI_P_F_IMM = 48'h0000c7f80000;
  localparam logic [W_INSN-1:0] ENC_SHRI_P_F_PQ = 48'h000038000000;
  // C_FADD: C_FADD, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_FADD_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_FADD_VALUE = 48'h00000000004a;
  localparam logic [W_INSN-1:0] ENC_C_FADD_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_FADD_F_RS = 48'h00000000f000;
  // FSUB: FSUB, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_FSUB_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_FSUB_VALUE = 48'h000008000040;
  localparam logic [W_INSN-1:0] ENC_FSUB_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_FSUB_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_FSUB_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_FSUB_F_RS2 = 48'h000007800000;
  // CVT_F32_S32_P: CVT_F32_S32_P, FormatAp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_P_MASK = 48'h0000c00007ff;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_P_VALUE = 48'h000080000204;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_P_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_P_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_P_F_PQ = 48'h000038000000;
  // RCP_U32: RCP_U32, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_RCP_U32_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_RCP_U32_VALUE = 48'h0000400001c0;
  localparam logic [W_INSN-1:0] ENC_RCP_U32_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_RCP_U32_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_RCP_U32_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_RCP_U32_F_RS2 = 48'h000007800000;
  // RSQRT_F32: RSQRT_F32, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_RSQRT_F32_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_RSQRT_F32_VALUE = 48'h000040000040;
  localparam logic [W_INSN-1:0] ENC_RSQRT_F32_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_RSQRT_F32_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_RSQRT_F32_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_RSQRT_F32_F_RS2 = 48'h000007800000;
  // RCP_F32_P: RCP_F32_P, FormatAp48, 6 bytes
  localparam logic [W_INSN-1:0] ENC_RCP_F32_P_MASK = 48'hffffc00007ff;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_P_VALUE = 48'h000200000007;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_P_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_P_F_RS2 = 48'h000007800000;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_P_F_PQ = 48'h000038000000;
  // PXOR: PXOR, FormatKplog, 2 bytes
  localparam logic [W_INSN-1:0] ENC_PXOR_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_PXOR_VALUE = 48'h0000000000fa;
  localparam logic [W_INSN-1:0] ENC_PXOR_F_PD = 48'h000000000300;
  localparam logic [W_INSN-1:0] ENC_PXOR_F_PS0 = 48'h000000001c00;
  localparam logic [W_INSN-1:0] ENC_PXOR_F_PS1 = 48'h00000000e000;
  // C_RECONV: C_RECONV, FormatKraw, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_RECONV_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_RECONV_VALUE = 48'h0000000000de;
  localparam logic [W_INSN-1:0] ENC_C_RECONV_F_PAYLOAD = 48'h00000000ff00;
  // PMOV: PMOV, FormatKplog, 2 bytes
  localparam logic [W_INSN-1:0] ENC_PMOV_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_PMOV_VALUE = 48'h0000000000fe;
  localparam logic [W_INSN-1:0] ENC_PMOV_F_PD = 48'h000000000300;
  localparam logic [W_INSN-1:0] ENC_PMOV_F_PS0 = 48'h000000001c00;
  localparam logic [W_INSN-1:0] ENC_PMOV_F_PS1 = 48'h00000000e000;
  // NANOWAIT: NANOWAIT, FormatEwait, 4 bytes
  localparam logic [W_INSN-1:0] ENC_NANOWAIT_MASK = 48'h0000c7ff87ff;
  localparam logic [W_INSN-1:0] ENC_NANOWAIT_VALUE = 48'h000000000168;
  localparam logic [W_INSN-1:0] ENC_NANOWAIT_F_RS = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_NANOWAIT_F_PQ = 48'h000038000000;
  // MONITOR: MONITOR, FormatEmon, 4 bytes
  localparam logic [W_INSN-1:0] ENC_MONITOR_MASK = 48'h0000c7f807ff;
  localparam logic [W_INSN-1:0] ENC_MONITOR_VALUE = 48'h0000000001a8;
  localparam logic [W_INSN-1:0] ENC_MONITOR_F_RBASE = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MONITOR_F_RINDEX = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_MONITOR_F_PQ = 48'h000038000000;
  // MWAIT: MWAIT, FormatEwait, 4 bytes
  localparam logic [W_INSN-1:0] ENC_MWAIT_MASK = 48'h0000c7ff87ff;
  localparam logic [W_INSN-1:0] ENC_MWAIT_VALUE = 48'h0000000001e8;
  localparam logic [W_INSN-1:0] ENC_MWAIT_F_RS = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_MWAIT_F_PQ = 48'h000038000000;
  // SRD_SEL4: SRD, FormatKsrd, 2 bytes
  localparam logic [W_INSN-1:0] ENC_SRD_SEL4_MASK = 48'h00000000f0ff;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL4_VALUE = 48'h000000004072;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL4_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL4_F_SEL = 48'h00000000f000;
  // SRD_SEL5: SRD, FormatKsrd, 2 bytes
  localparam logic [W_INSN-1:0] ENC_SRD_SEL5_MASK = 48'h00000000f0ff;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL5_VALUE = 48'h000000005072;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL5_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL5_F_SEL = 48'h00000000f000;
  // SRD_SEL6: SRD, FormatKsrd, 2 bytes
  localparam logic [W_INSN-1:0] ENC_SRD_SEL6_MASK = 48'h00000000f0ff;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL6_VALUE = 48'h000000006072;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL6_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL6_F_SEL = 48'h00000000f000;
  // SRD_SEL7: SRD, FormatKsrd, 2 bytes
  localparam logic [W_INSN-1:0] ENC_SRD_SEL7_MASK = 48'h00000000f0ff;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL7_VALUE = 48'h000000007072;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL7_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_SRD_SEL7_F_SEL = 48'h00000000f000;
  // BAR_INIT: BAR_INIT, FormatEbarinit, 4 bytes
  localparam logic [W_INSN-1:0] ENC_BAR_INIT_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_BAR_INIT_VALUE = 48'h0000000000e8;
  localparam logic [W_INSN-1:0] ENC_BAR_INIT_F_BARID = 48'h00000001f800;
  localparam logic [W_INSN-1:0] ENC_BAR_INIT_F_COUNT = 48'h000007fe0000;
  // BAR_WAIT_PHASE: BAR_WAIT_PHASE, FormatEbarwait, 4 bytes
  localparam logic [W_INSN-1:0] ENC_BAR_WAIT_PHASE_MASK = 48'h0000c7f807ff;
  localparam logic [W_INSN-1:0] ENC_BAR_WAIT_PHASE_VALUE = 48'h000000000128;
  localparam logic [W_INSN-1:0] ENC_BAR_WAIT_PHASE_F_BARID = 48'h00000001f800;
  localparam logic [W_INSN-1:0] ENC_BAR_WAIT_PHASE_F_PS = 48'h000000060000;
  localparam logic [W_INSN-1:0] ENC_BAR_WAIT_PHASE_F_PQ = 48'h000038000000;
  // SHL: SHL, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHL_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_SHL_VALUE = 48'h0000000002c0;
  localparam logic [W_INSN-1:0] ENC_SHL_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHL_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHL_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SHL_F_RS2 = 48'h000007800000;
  // SHR: SHR, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SHR_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_SHR_VALUE = 48'h000000000300;
  localparam logic [W_INSN-1:0] ENC_SHR_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SHR_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SHR_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SHR_F_RS2 = 48'h000007800000;
  // SRA: SRA, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SRA_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_SRA_VALUE = 48'h000000000340;
  localparam logic [W_INSN-1:0] ENC_SRA_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SRA_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SRA_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SRA_F_RS2 = 48'h000007800000;
  // C_SHL: C_SHL, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_SHL_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_SHL_VALUE = 48'h00000000001e;
  localparam logic [W_INSN-1:0] ENC_C_SHL_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_SHL_F_RS = 48'h00000000f000;
  // C_SHR: C_SHR, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_SHR_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_SHR_VALUE = 48'h000000000022;
  localparam logic [W_INSN-1:0] ENC_C_SHR_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_SHR_F_RS = 48'h00000000f000;
  // C_SRAI: C_SRAI, FormatKri, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_SRAI_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_SRAI_VALUE = 48'h00000000009e;
  localparam logic [W_INSN-1:0] ENC_C_SRAI_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_SRAI_F_IMM = 48'h00000000f000;
  // SRAI_P: SRAI_P, FormatBp, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SRAI_P_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_SRAI_P_VALUE = 48'h000000000350;
  localparam logic [W_INSN-1:0] ENC_SRAI_P_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SRAI_P_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SRAI_P_F_IMM = 48'h0000c7f80000;
  localparam logic [W_INSN-1:0] ENC_SRAI_P_F_PQ = 48'h000038000000;
  // XORI: XORI, FormatB, 4 bytes
  localparam logic [W_INSN-1:0] ENC_XORI_MASK = 48'h0000000007ff;
  localparam logic [W_INSN-1:0] ENC_XORI_VALUE = 48'h00000000024c;
  localparam logic [W_INSN-1:0] ENC_XORI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_XORI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_XORI_F_IMM = 48'h0000fff80000;
  // SETP_LE_NP: SETP_LE_NP, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_LE_NP_MASK = 48'h00003f8007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_NP_VALUE = 48'h00000000007c;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_NP_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_NP_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_NP_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_NP_F_PD = 48'h0000c0000000;
  // SETP_LE_F_NP: SETP_LE_F_NP, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_LE_F_NP_MASK = 48'h00003f8007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_F_NP_VALUE = 48'h0000000002fc;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_F_NP_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_F_NP_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_F_NP_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SETP_LE_F_NP_F_PD = 48'h0000c0000000;
  // SETP_LT_F_NP: SETP_LT_F_NP, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NP_MASK = 48'h00003f8007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NP_VALUE = 48'h0000000002bc;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NP_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NP_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NP_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NP_F_PD = 48'h0000c0000000;
  // SETP_EQ_F_NPI: SETP_EQ_F_NPI, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_F_NPI_MASK = 48'h0000380007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_F_NPI_VALUE = 48'h00000800033c;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_F_NPI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_F_NPI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_F_NPI_F_IMM = 48'h000007f80000;
  localparam logic [W_INSN-1:0] ENC_SETP_EQ_F_NPI_F_PD = 48'h0000c0000000;
  // SETP_LT_F_NPI: SETP_LT_F_NPI, FormatCu, 4 bytes
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NPI_MASK = 48'h0000380007ff;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NPI_VALUE = 48'h0000080002bc;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NPI_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NPI_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NPI_F_IMM = 48'h000007f80000;
  localparam logic [W_INSN-1:0] ENC_SETP_LT_F_NPI_F_PD = 48'h0000c0000000;
  // CVT_F32_S32: CVT_F32_S32, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_VALUE = 48'h000010000200;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_S32_F_RS2 = 48'h000007800000;
  // CVT_F32_U32: CVT_F32_U32, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_CVT_F32_U32_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_U32_VALUE = 48'h000010000300;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_U32_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_U32_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_U32_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_CVT_F32_U32_F_RS2 = 48'h000007800000;
  // FABS_F0: FABS_F0, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_FABS_F0_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_FABS_F0_VALUE = 48'h0000080001c0;
  localparam logic [W_INSN-1:0] ENC_FABS_F0_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_FABS_F0_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_FABS_F0_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_FABS_F0_F_RS2 = 48'h000007800000;
  // RCP_F32: RCP_F32, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_RCP_F32_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_VALUE = 48'h000040000000;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_RCP_F32_F_RS2 = 48'h000007800000;
  // C_FMAX: C_FMAX, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_FMAX_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_FMAX_VALUE = 48'h00000000005e;
  localparam logic [W_INSN-1:0] ENC_C_FMAX_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_FMAX_F_RS = 48'h00000000f000;
  // C_FMIN: C_FMIN, FormatKrr, 2 bytes
  localparam logic [W_INSN-1:0] ENC_C_FMIN_MASK = 48'h0000000000ff;
  localparam logic [W_INSN-1:0] ENC_C_FMIN_VALUE = 48'h00000000005a;
  localparam logic [W_INSN-1:0] ENC_C_FMIN_F_RD = 48'h000000000f00;
  localparam logic [W_INSN-1:0] ENC_C_FMIN_F_RS = 48'h00000000f000;
  // FMUL: FMUL, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_FMUL_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_FMUL_VALUE = 48'h000008000080;
  localparam logic [W_INSN-1:0] ENC_FMUL_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_FMUL_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_FMUL_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_FMUL_F_RS2 = 48'h000007800000;
  // FMAX: FMAX, FormatA, 4 bytes
  localparam logic [W_INSN-1:0] ENC_FMAX_MASK = 48'h0000f80007ff;
  localparam logic [W_INSN-1:0] ENC_FMAX_VALUE = 48'h000008000140;
  localparam logic [W_INSN-1:0] ENC_FMAX_F_RD = 48'h000000007800;
  localparam logic [W_INSN-1:0] ENC_FMAX_F_RS0 = 48'h000000078000;
  localparam logic [W_INSN-1:0] ENC_FMAX_F_RS1 = 48'h000000780000;
  localparam logic [W_INSN-1:0] ENC_FMAX_F_RS2 = 48'h000007800000;

  typedef struct packed {
    logic [2:0] bytes;
    logic [W_FMT-1:0] format;
    logic [W_INSN-1:0] mask;
    logic [W_INSN-1:0] value;
  } ccv_op_enc_t;

  // An opcode's encoding (its row's first record); zeros outside the table.
  function automatic ccv_op_enc_t ccv_op_enc(input logic [W_OPCODE-1:0] opc);
    ccv_op_enc_t e;
    e = '0;
    case (opc)
      OP_POR: e = {3'd2, FMT_KPLOG, ENC_POR_MASK, ENC_POR_VALUE};
      OP_MOVI48: e = {3'd6, FMT_F48, ENC_MOVI48_MASK, ENC_MOVI48_VALUE};
      OP_SRD_SEL0: e = {3'd2, FMT_KSRD, ENC_SRD_SEL0_MASK, ENC_SRD_SEL0_VALUE};
      OP_LD_GLOBAL: e = {3'd4, FMT_D, ENC_LD_GLOBAL_MASK, ENC_LD_GLOBAL_VALUE};
      OP_MADLO: e = {3'd4, FMT_A, ENC_MADLO_MASK, ENC_MADLO_VALUE};
      OP_SETP_LT: e = {3'd4, FMT_C, ENC_SETP_LT_MASK, ENC_SETP_LT_VALUE};
      OP_BRA_PRED: e = {3'd4, FMT_EBRAP, ENC_BRA_PRED_MASK, ENC_BRA_PRED_VALUE};
      OP_LD_GLOBAL_IDX: e = {3'd4, FMT_DIDX, ENC_LD_GLOBAL_IDX_MASK, ENC_LD_GLOBAL_IDX_VALUE};
      OP_C_ADD: e = {3'd2, FMT_KRR, ENC_C_ADD_MASK, ENC_C_ADD_VALUE};
      OP_ADD_P: e = {3'd4, FMT_AP, ENC_ADD_P_MASK, ENC_ADD_P_VALUE};
      OP_ST_GLOBAL_IDX: e = {3'd4, FMT_DIDX, ENC_ST_GLOBAL_IDX_MASK, ENC_ST_GLOBAL_IDX_VALUE};
      OP_SZ_GLOBAL_LD_U8: e = {3'd4, FMT_DIDX, ENC_SZ_GLOBAL_LD_U8_MASK, ENC_SZ_GLOBAL_LD_U8_VALUE};
      OP_SZ_GLOBAL_LD_S8: e = {3'd4, FMT_DIDX, ENC_SZ_GLOBAL_LD_S8_MASK, ENC_SZ_GLOBAL_LD_S8_VALUE};
      OP_SZ_GLOBAL_LD_U16: e = {3'd4, FMT_DIDX, ENC_SZ_GLOBAL_LD_U16_MASK, ENC_SZ_GLOBAL_LD_U16_VALUE};
      OP_SZ_GLOBAL_LD_S16: e = {3'd4, FMT_DIDX, ENC_SZ_GLOBAL_LD_S16_MASK, ENC_SZ_GLOBAL_LD_S16_VALUE};
      OP_SZ_GLOBAL_ST_8: e = {3'd4, FMT_DIDX, ENC_SZ_GLOBAL_ST_8_MASK, ENC_SZ_GLOBAL_ST_8_VALUE};
      OP_SZ_GLOBAL_ST_16: e = {3'd4, FMT_DIDX, ENC_SZ_GLOBAL_ST_16_MASK, ENC_SZ_GLOBAL_ST_16_VALUE};
      OP_C_EXIT: e = {3'd2, FMT_KRAW, ENC_C_EXIT_MASK, ENC_C_EXIT_VALUE};
      OP_MOVI: e = {3'd4, FMT_F, ENC_MOVI_MASK, ENC_MOVI_VALUE};
      OP_SEL: e = {3'd4, FMT_AP, ENC_SEL_MASK, ENC_SEL_VALUE};
      OP_SRD_SEL1: e = {3'd2, FMT_KSRD, ENC_SRD_SEL1_MASK, ENC_SRD_SEL1_VALUE};
      OP_SRD_SEL2: e = {3'd2, FMT_KSRD, ENC_SRD_SEL2_MASK, ENC_SRD_SEL2_VALUE};
      OP_SRD_SEL3: e = {3'd2, FMT_KSRD, ENC_SRD_SEL3_MASK, ENC_SRD_SEL3_VALUE};
      OP_LD_GLOBAL_P: e = {3'd4, FMT_DP, ENC_LD_GLOBAL_P_MASK, ENC_LD_GLOBAL_P_VALUE};
      OP_ADD: e = {3'd4, FMT_A, ENC_ADD_MASK, ENC_ADD_VALUE};
      OP_MUL_LO: e = {3'd4, FMT_A, ENC_MUL_LO_MASK, ENC_MUL_LO_VALUE};
      OP_C_MUL_LO: e = {3'd2, FMT_KRR, ENC_C_MUL_LO_MASK, ENC_C_MUL_LO_VALUE};
      OP_C_MOV: e = {3'd2, FMT_KRR, ENC_C_MOV_MASK, ENC_C_MOV_VALUE};
      OP_C_ADDI: e = {3'd2, FMT_KRI, ENC_C_ADDI_MASK, ENC_C_ADDI_VALUE};
      OP_C_SHLI: e = {3'd2, FMT_KRI, ENC_C_SHLI_MASK, ENC_C_SHLI_VALUE};
      OP_SHLI: e = {3'd4, FMT_B, ENC_SHLI_MASK, ENC_SHLI_VALUE};
      OP_ADDI48: e = {3'd6, FMT_B48, ENC_ADDI48_MASK, ENC_ADDI48_VALUE};
      OP_C_SHRI: e = {3'd2, FMT_KRI, ENC_C_SHRI_MASK, ENC_C_SHRI_VALUE};
      OP_MADLO_P: e = {3'd4, FMT_AP, ENC_MADLO_P_MASK, ENC_MADLO_P_VALUE};
      OP_SETP_EQ_NP: e = {3'd4, FMT_CU, ENC_SETP_EQ_NP_MASK, ENC_SETP_EQ_NP_VALUE};
      OP_SETP_LE_U_NP: e = {3'd4, FMT_CU, ENC_SETP_LE_U_NP_MASK, ENC_SETP_LE_U_NP_VALUE};
      OP_SETP_LT_U_NP: e = {3'd4, FMT_CU, ENC_SETP_LT_U_NP_MASK, ENC_SETP_LT_U_NP_VALUE};
      OP_SETP_LT_NPI: e = {3'd4, FMT_CU, ENC_SETP_LT_NPI_MASK, ENC_SETP_LT_NPI_VALUE};
      OP_C_FMUL: e = {3'd2, FMT_KRR, ENC_C_FMUL_MASK, ENC_C_FMUL_VALUE};
      OP_FNEG_F0: e = {3'd4, FMT_A, ENC_FNEG_F0_MASK, ENC_FNEG_F0_VALUE};
      OP_FFMA_F0: e = {3'd4, FMT_A, ENC_FFMA_F0_MASK, ENC_FFMA_F0_VALUE};
      OP_FFMA_ACC_F0: e = {3'd2, FMT_J, ENC_FFMA_ACC_F0_MASK, ENC_FFMA_ACC_F0_VALUE};
      OP_ST_GLOBAL: e = {3'd4, FMT_D, ENC_ST_GLOBAL_MASK, ENC_ST_GLOBAL_VALUE};
      OP_C_BRA: e = {3'd2, FMT_KBRA, ENC_C_BRA_MASK, ENC_C_BRA_VALUE};
      OP_PMOV_IMM: e = {3'd6, FMT_IPMOV, ENC_PMOV_IMM_MASK, ENC_PMOV_IMM_VALUE};
      OP_SHFL_IDX: e = {3'd4, FMT_GSHFL, ENC_SHFL_IDX_MASK, ENC_SHFL_IDX_VALUE};
      OP_SHFL_IDX_R: e = {3'd4, FMT_GSHFLR, ENC_SHFL_IDX_R_MASK, ENC_SHFL_IDX_R_VALUE};
      OP_SHFL_UP: e = {3'd4, FMT_GSHFL, ENC_SHFL_UP_MASK, ENC_SHFL_UP_VALUE};
      OP_SHFL_UP_R: e = {3'd4, FMT_GSHFLR, ENC_SHFL_UP_R_MASK, ENC_SHFL_UP_R_VALUE};
      OP_SHFL_DOWN: e = {3'd4, FMT_GSHFL, ENC_SHFL_DOWN_MASK, ENC_SHFL_DOWN_VALUE};
      OP_SHFL_DOWN_R: e = {3'd4, FMT_GSHFLR, ENC_SHFL_DOWN_R_MASK, ENC_SHFL_DOWN_R_VALUE};
      OP_SHFL_BFLY: e = {3'd4, FMT_GSHFL, ENC_SHFL_BFLY_MASK, ENC_SHFL_BFLY_VALUE};
      OP_SHFL_BFLY_R: e = {3'd4, FMT_GSHFLR, ENC_SHFL_BFLY_R_MASK, ENC_SHFL_BFLY_R_VALUE};
      OP_VOTE_ANY: e = {3'd4, FMT_GVOTE, ENC_VOTE_ANY_MASK, ENC_VOTE_ANY_VALUE};
      OP_VOTE_ALL: e = {3'd4, FMT_GVOTE, ENC_VOTE_ALL_MASK, ENC_VOTE_ALL_VALUE};
      OP_BALLOT: e = {3'd4, FMT_GBALLOT, ENC_BALLOT_MASK, ENC_BALLOT_VALUE};
      OP_UNBALLOT: e = {3'd4, FMT_GUNBALLOT, ENC_UNBALLOT_MASK, ENC_UNBALLOT_VALUE};
      OP_LD_GLOBAL_SLOT: e = {3'd4, FMT_DSLOT, ENC_LD_GLOBAL_SLOT_MASK, ENC_LD_GLOBAL_SLOT_VALUE};
      OP_ST_GLOBAL_SLOT: e = {3'd4, FMT_DSLOT, ENC_ST_GLOBAL_SLOT_MASK, ENC_ST_GLOBAL_SLOT_VALUE};
      OP_LD_PRED_G: e = {3'd4, FMT_D, ENC_LD_PRED_G_MASK, ENC_LD_PRED_G_VALUE};
      OP_ST_PRED_G: e = {3'd4, FMT_D, ENC_ST_PRED_G_MASK, ENC_ST_PRED_G_VALUE};
      OP_LD_LOCAL: e = {3'd4, FMT_DLOCAL, ENC_LD_LOCAL_MASK, ENC_LD_LOCAL_VALUE};
      OP_ST_LOCAL: e = {3'd4, FMT_DLOCAL, ENC_ST_LOCAL_MASK, ENC_ST_LOCAL_VALUE};
      OP_LD_PRED_LOCAL: e = {3'd4, FMT_DLOCAL, ENC_LD_PRED_LOCAL_MASK, ENC_LD_PRED_LOCAL_VALUE};
      OP_ST_PRED_LOCAL: e = {3'd4, FMT_DLOCAL, ENC_ST_PRED_LOCAL_MASK, ENC_ST_PRED_LOCAL_VALUE};
      OP_C_FENCE: e = {3'd2, FMT_KRAW, ENC_C_FENCE_MASK, ENC_C_FENCE_VALUE};
      OP_C_BAR_ARRIVE: e = {3'd2, FMT_KRAW, ENC_C_BAR_ARRIVE_MASK, ENC_C_BAR_ARRIVE_VALUE};
      OP_C_BAR_WAIT: e = {3'd2, FMT_KRAW, ENC_C_BAR_WAIT_MASK, ENC_C_BAR_WAIT_VALUE};
      OP_ADDI: e = {3'd4, FMT_B, ENC_ADDI_MASK, ENC_ADDI_VALUE};
      OP_ANDI: e = {3'd4, FMT_B, ENC_ANDI_MASK, ENC_ANDI_VALUE};
      OP_ORI: e = {3'd4, FMT_B, ENC_ORI_MASK, ENC_ORI_VALUE};
      OP_MULI: e = {3'd4, FMT_B, ENC_MULI_MASK, ENC_MULI_VALUE};
      OP_SHRI: e = {3'd4, FMT_B, ENC_SHRI_MASK, ENC_SHRI_VALUE};
      OP_SRAI: e = {3'd4, FMT_B, ENC_SRAI_MASK, ENC_SRAI_VALUE};
      OP_C_ANDI: e = {3'd2, FMT_KRI, ENC_C_ANDI_MASK, ENC_C_ANDI_VALUE};
      OP_AND: e = {3'd4, FMT_A, ENC_AND_MASK, ENC_AND_VALUE};
      OP_ANDN: e = {3'd4, FMT_A, ENC_ANDN_MASK, ENC_ANDN_VALUE};
      OP_OR: e = {3'd4, FMT_A, ENC_OR_MASK, ENC_OR_VALUE};
      OP_XOR: e = {3'd4, FMT_A, ENC_XOR_MASK, ENC_XOR_VALUE};
      OP_SUB: e = {3'd4, FMT_A, ENC_SUB_MASK, ENC_SUB_VALUE};
      OP_MUL_HI_U: e = {3'd4, FMT_A, ENC_MUL_HI_U_MASK, ENC_MUL_HI_U_VALUE};
      OP_C_AND: e = {3'd2, FMT_KRR, ENC_C_AND_MASK, ENC_C_AND_VALUE};
      OP_C_ANDN: e = {3'd2, FMT_KRR, ENC_C_ANDN_MASK, ENC_C_ANDN_VALUE};
      OP_C_OR: e = {3'd2, FMT_KRR, ENC_C_OR_MASK, ENC_C_OR_VALUE};
      OP_C_XOR: e = {3'd2, FMT_KRR, ENC_C_XOR_MASK, ENC_C_XOR_VALUE};
      OP_C_SUB: e = {3'd2, FMT_KRR, ENC_C_SUB_MASK, ENC_C_SUB_VALUE};
      OP_C_NEG: e = {3'd2, FMT_KRR, ENC_C_NEG_MASK, ENC_C_NEG_VALUE};
      OP_C_NOT: e = {3'd2, FMT_KRR, ENC_C_NOT_MASK, ENC_C_NOT_VALUE};
      OP_MAD_ACC: e = {3'd2, FMT_J, ENC_MAD_ACC_MASK, ENC_MAD_ACC_VALUE};
      OP_CVT_SEXT: e = {3'd4, FMT_A, ENC_CVT_SEXT_MASK, ENC_CVT_SEXT_VALUE};
      OP_ADDI_P: e = {3'd4, FMT_BP, ENC_ADDI_P_MASK, ENC_ADDI_P_VALUE};
      OP_MOV_P: e = {3'd4, FMT_AP, ENC_MOV_P_MASK, ENC_MOV_P_VALUE};
      OP_SETP_LT_NP: e = {3'd4, FMT_CU, ENC_SETP_LT_NP_MASK, ENC_SETP_LT_NP_VALUE};
      OP_SETP_NE_NP: e = {3'd4, FMT_CU, ENC_SETP_NE_NP_MASK, ENC_SETP_NE_NP_VALUE};
      OP_SETP_EQ_NPI: e = {3'd4, FMT_CU, ENC_SETP_EQ_NPI_MASK, ENC_SETP_EQ_NPI_VALUE};
      OP_SETP_NE_NPI: e = {3'd4, FMT_CU, ENC_SETP_NE_NPI_MASK, ENC_SETP_NE_NPI_VALUE};
      OP_SETP_LT_U_NPI: e = {3'd4, FMT_CU, ENC_SETP_LT_U_NPI_MASK, ENC_SETP_LT_U_NPI_VALUE};
      OP_PAND: e = {3'd2, FMT_KPLOG, ENC_PAND_MASK, ENC_PAND_VALUE};
      OP_BRA: e = {3'd4, FMT_EBRA, ENC_BRA_MASK, ENC_BRA_VALUE};
      OP_CALL: e = {3'd4, FMT_ECALL, ENC_CALL_MASK, ENC_CALL_VALUE};
      OP_C_RET: e = {3'd2, FMT_KRAW, ENC_C_RET_MASK, ENC_C_RET_VALUE};
      OP_C_CHWIDTH: e = {3'd2, FMT_KCHW, ENC_C_CHWIDTH_MASK, ENC_C_CHWIDTH_VALUE};
      OP_CHWIDTH_MULTI: e = {3'd4, FMT_ICHW, ENC_CHWIDTH_MULTI_MASK, ENC_CHWIDTH_MULTI_VALUE};
      OP_LD_SHARED: e = {3'd4, FMT_D, ENC_LD_SHARED_MASK, ENC_LD_SHARED_VALUE};
      OP_ATOM_ADD_G: e = {3'd4, FMT_M, ENC_ATOM_ADD_G_MASK, ENC_ATOM_ADD_G_VALUE};
      OP_ATOM_MIN_S_G: e = {3'd4, FMT_M, ENC_ATOM_MIN_S_G_MASK, ENC_ATOM_MIN_S_G_VALUE};
      OP_ATOM_MIN_U_G: e = {3'd4, FMT_M, ENC_ATOM_MIN_U_G_MASK, ENC_ATOM_MIN_U_G_VALUE};
      OP_ATOM_MAX_S_G: e = {3'd4, FMT_M, ENC_ATOM_MAX_S_G_MASK, ENC_ATOM_MAX_S_G_VALUE};
      OP_ATOM_MAX_U_G: e = {3'd4, FMT_M, ENC_ATOM_MAX_U_G_MASK, ENC_ATOM_MAX_U_G_VALUE};
      OP_ATOM_AND_G: e = {3'd4, FMT_M, ENC_ATOM_AND_G_MASK, ENC_ATOM_AND_G_VALUE};
      OP_ATOM_OR_G: e = {3'd4, FMT_M, ENC_ATOM_OR_G_MASK, ENC_ATOM_OR_G_VALUE};
      OP_ATOM_XOR_G: e = {3'd4, FMT_M, ENC_ATOM_XOR_G_MASK, ENC_ATOM_XOR_G_VALUE};
      OP_ATOM_EXCH_G: e = {3'd4, FMT_M, ENC_ATOM_EXCH_G_MASK, ENC_ATOM_EXCH_G_VALUE};
      OP_ATOM_ADD_S: e = {3'd4, FMT_M, ENC_ATOM_ADD_S_MASK, ENC_ATOM_ADD_S_VALUE};
      OP_ATOM_MIN_S_S: e = {3'd4, FMT_M, ENC_ATOM_MIN_S_S_MASK, ENC_ATOM_MIN_S_S_VALUE};
      OP_ATOM_MIN_U_S: e = {3'd4, FMT_M, ENC_ATOM_MIN_U_S_MASK, ENC_ATOM_MIN_U_S_VALUE};
      OP_ATOM_MAX_S_S: e = {3'd4, FMT_M, ENC_ATOM_MAX_S_S_MASK, ENC_ATOM_MAX_S_S_VALUE};
      OP_ATOM_MAX_U_S: e = {3'd4, FMT_M, ENC_ATOM_MAX_U_S_MASK, ENC_ATOM_MAX_U_S_VALUE};
      OP_ATOM_AND_S: e = {3'd4, FMT_M, ENC_ATOM_AND_S_MASK, ENC_ATOM_AND_S_VALUE};
      OP_ATOM_OR_S: e = {3'd4, FMT_M, ENC_ATOM_OR_S_MASK, ENC_ATOM_OR_S_VALUE};
      OP_ATOM_XOR_S: e = {3'd4, FMT_M, ENC_ATOM_XOR_S_MASK, ENC_ATOM_XOR_S_VALUE};
      OP_ATOM_EXCH_S: e = {3'd4, FMT_M, ENC_ATOM_EXCH_S_MASK, ENC_ATOM_EXCH_S_VALUE};
      OP_ATOM_ADD_F_G: e = {3'd4, FMT_M, ENC_ATOM_ADD_F_G_MASK, ENC_ATOM_ADD_F_G_VALUE};
      OP_ATOM_ADD_F_S: e = {3'd4, FMT_M, ENC_ATOM_ADD_F_S_MASK, ENC_ATOM_ADD_F_S_VALUE};
      OP_CAS_G: e = {3'd6, FMT_MP, ENC_CAS_G_MASK, ENC_CAS_G_VALUE};
      OP_CAS_S: e = {3'd6, FMT_MP, ENC_CAS_S_MASK, ENC_CAS_S_VALUE};
      OP_ST_SHARED: e = {3'd4, FMT_D, ENC_ST_SHARED_MASK, ENC_ST_SHARED_VALUE};
      OP_LD_SHARED_IDX: e = {3'd4, FMT_DIDX, ENC_LD_SHARED_IDX_MASK, ENC_LD_SHARED_IDX_VALUE};
      OP_ST_SHARED_IDX: e = {3'd4, FMT_DIDX, ENC_ST_SHARED_IDX_MASK, ENC_ST_SHARED_IDX_VALUE};
      OP_C_LD_GLOBAL: e = {3'd2, FMT_KMEM, ENC_C_LD_GLOBAL_MASK, ENC_C_LD_GLOBAL_VALUE};
      OP_C_ST_GLOBAL: e = {3'd2, FMT_KMEM, ENC_C_ST_GLOBAL_MASK, ENC_C_ST_GLOBAL_VALUE};
      OP_C_ORI: e = {3'd2, FMT_KRI, ENC_C_ORI_MASK, ENC_C_ORI_VALUE};
      OP_SUB_P: e = {3'd4, FMT_AP, ENC_SUB_P_MASK, ENC_SUB_P_VALUE};
      OP_MUL_HI_U_P: e = {3'd4, FMT_AP, ENC_MUL_HI_U_P_MASK, ENC_MUL_HI_U_P_VALUE};
      OP_OR_P: e = {3'd4, FMT_AP, ENC_OR_P_MASK, ENC_OR_P_VALUE};
      OP_SHLI_P: e = {3'd4, FMT_BP, ENC_SHLI_P_MASK, ENC_SHLI_P_VALUE};
      OP_SHRI_P: e = {3'd4, FMT_BP, ENC_SHRI_P_MASK, ENC_SHRI_P_VALUE};
      OP_C_FADD: e = {3'd2, FMT_KRR, ENC_C_FADD_MASK, ENC_C_FADD_VALUE};
      OP_FSUB: e = {3'd4, FMT_A, ENC_FSUB_MASK, ENC_FSUB_VALUE};
      OP_CVT_F32_S32_P: e = {3'd4, FMT_AP, ENC_CVT_F32_S32_P_MASK, ENC_CVT_F32_S32_P_VALUE};
      OP_RCP_U32: e = {3'd4, FMT_A, ENC_RCP_U32_MASK, ENC_RCP_U32_VALUE};
      OP_RSQRT_F32: e = {3'd4, FMT_A, ENC_RSQRT_F32_MASK, ENC_RSQRT_F32_VALUE};
      OP_RCP_F32_P: e = {3'd6, FMT_AP48, ENC_RCP_F32_P_MASK, ENC_RCP_F32_P_VALUE};
      OP_PXOR: e = {3'd2, FMT_KPLOG, ENC_PXOR_MASK, ENC_PXOR_VALUE};
      OP_C_RECONV: e = {3'd2, FMT_KRAW, ENC_C_RECONV_MASK, ENC_C_RECONV_VALUE};
      OP_PMOV: e = {3'd2, FMT_KPLOG, ENC_PMOV_MASK, ENC_PMOV_VALUE};
      OP_NANOWAIT: e = {3'd4, FMT_EWAIT, ENC_NANOWAIT_MASK, ENC_NANOWAIT_VALUE};
      OP_MONITOR: e = {3'd4, FMT_EMON, ENC_MONITOR_MASK, ENC_MONITOR_VALUE};
      OP_MWAIT: e = {3'd4, FMT_EWAIT, ENC_MWAIT_MASK, ENC_MWAIT_VALUE};
      OP_SRD_SEL4: e = {3'd2, FMT_KSRD, ENC_SRD_SEL4_MASK, ENC_SRD_SEL4_VALUE};
      OP_SRD_SEL5: e = {3'd2, FMT_KSRD, ENC_SRD_SEL5_MASK, ENC_SRD_SEL5_VALUE};
      OP_SRD_SEL6: e = {3'd2, FMT_KSRD, ENC_SRD_SEL6_MASK, ENC_SRD_SEL6_VALUE};
      OP_SRD_SEL7: e = {3'd2, FMT_KSRD, ENC_SRD_SEL7_MASK, ENC_SRD_SEL7_VALUE};
      OP_BAR_INIT: e = {3'd4, FMT_EBARINIT, ENC_BAR_INIT_MASK, ENC_BAR_INIT_VALUE};
      OP_BAR_WAIT_PHASE: e = {3'd4, FMT_EBARWAIT, ENC_BAR_WAIT_PHASE_MASK, ENC_BAR_WAIT_PHASE_VALUE};
      OP_SHL: e = {3'd4, FMT_A, ENC_SHL_MASK, ENC_SHL_VALUE};
      OP_SHR: e = {3'd4, FMT_A, ENC_SHR_MASK, ENC_SHR_VALUE};
      OP_SRA: e = {3'd4, FMT_A, ENC_SRA_MASK, ENC_SRA_VALUE};
      OP_C_SHL: e = {3'd2, FMT_KRR, ENC_C_SHL_MASK, ENC_C_SHL_VALUE};
      OP_C_SHR: e = {3'd2, FMT_KRR, ENC_C_SHR_MASK, ENC_C_SHR_VALUE};
      OP_C_SRAI: e = {3'd2, FMT_KRI, ENC_C_SRAI_MASK, ENC_C_SRAI_VALUE};
      OP_SRAI_P: e = {3'd4, FMT_BP, ENC_SRAI_P_MASK, ENC_SRAI_P_VALUE};
      OP_XORI: e = {3'd4, FMT_B, ENC_XORI_MASK, ENC_XORI_VALUE};
      OP_SETP_LE_NP: e = {3'd4, FMT_CU, ENC_SETP_LE_NP_MASK, ENC_SETP_LE_NP_VALUE};
      OP_SETP_LE_F_NP: e = {3'd4, FMT_CU, ENC_SETP_LE_F_NP_MASK, ENC_SETP_LE_F_NP_VALUE};
      OP_SETP_LT_F_NP: e = {3'd4, FMT_CU, ENC_SETP_LT_F_NP_MASK, ENC_SETP_LT_F_NP_VALUE};
      OP_SETP_EQ_F_NPI: e = {3'd4, FMT_CU, ENC_SETP_EQ_F_NPI_MASK, ENC_SETP_EQ_F_NPI_VALUE};
      OP_SETP_LT_F_NPI: e = {3'd4, FMT_CU, ENC_SETP_LT_F_NPI_MASK, ENC_SETP_LT_F_NPI_VALUE};
      OP_CVT_F32_S32: e = {3'd4, FMT_A, ENC_CVT_F32_S32_MASK, ENC_CVT_F32_S32_VALUE};
      OP_CVT_F32_U32: e = {3'd4, FMT_A, ENC_CVT_F32_U32_MASK, ENC_CVT_F32_U32_VALUE};
      OP_FABS_F0: e = {3'd4, FMT_A, ENC_FABS_F0_MASK, ENC_FABS_F0_VALUE};
      OP_RCP_F32: e = {3'd4, FMT_A, ENC_RCP_F32_MASK, ENC_RCP_F32_VALUE};
      OP_C_FMAX: e = {3'd2, FMT_KRR, ENC_C_FMAX_MASK, ENC_C_FMAX_VALUE};
      OP_C_FMIN: e = {3'd2, FMT_KRR, ENC_C_FMIN_MASK, ENC_C_FMIN_VALUE};
      OP_FMUL: e = {3'd4, FMT_A, ENC_FMUL_MASK, ENC_FMUL_VALUE};
      OP_FMAX: e = {3'd4, FMT_A, ENC_FMAX_MASK, ENC_FMAX_VALUE};
      default: e = '0;
    endcase
    ccv_op_enc = e;
  endfunction

  // The opcode whose fixed bits a fetched word matches; 0 for none.
  function automatic logic [W_OPCODE-1:0] ccv_op_of(input logic [W_INSN-1:0] w);
    logic [W_OPCODE-1:0] o;
    o = '0;
    if ((w & ENC_POR_MASK) == ENC_POR_VALUE) o = OP_POR;
    if ((w & ENC_MOVI48_MASK) == ENC_MOVI48_VALUE) o = OP_MOVI48;
    if ((w & ENC_SRD_SEL0_MASK) == ENC_SRD_SEL0_VALUE) o = OP_SRD_SEL0;
    if ((w & ENC_LD_GLOBAL_MASK) == ENC_LD_GLOBAL_VALUE) o = OP_LD_GLOBAL;
    if ((w & ENC_MADLO_MASK) == ENC_MADLO_VALUE) o = OP_MADLO;
    if ((w & ENC_SETP_LT_MASK) == ENC_SETP_LT_VALUE) o = OP_SETP_LT;
    if ((w & ENC_BRA_PRED_MASK) == ENC_BRA_PRED_VALUE) o = OP_BRA_PRED;
    if ((w & ENC_LD_GLOBAL_IDX_MASK) == ENC_LD_GLOBAL_IDX_VALUE) o = OP_LD_GLOBAL_IDX;
    if ((w & ENC_C_ADD_MASK) == ENC_C_ADD_VALUE) o = OP_C_ADD;
    if ((w & ENC_ADD_P_MASK) == ENC_ADD_P_VALUE) o = OP_ADD_P;
    if ((w & ENC_ST_GLOBAL_IDX_MASK) == ENC_ST_GLOBAL_IDX_VALUE) o = OP_ST_GLOBAL_IDX;
    if ((w & ENC_SZ_GLOBAL_LD_U8_MASK) == ENC_SZ_GLOBAL_LD_U8_VALUE) o = OP_SZ_GLOBAL_LD_U8;
    if ((w & ENC_SZ_GLOBAL_LD_S8_MASK) == ENC_SZ_GLOBAL_LD_S8_VALUE) o = OP_SZ_GLOBAL_LD_S8;
    if ((w & ENC_SZ_GLOBAL_LD_U16_MASK) == ENC_SZ_GLOBAL_LD_U16_VALUE) o = OP_SZ_GLOBAL_LD_U16;
    if ((w & ENC_SZ_GLOBAL_LD_S16_MASK) == ENC_SZ_GLOBAL_LD_S16_VALUE) o = OP_SZ_GLOBAL_LD_S16;
    if ((w & ENC_SZ_GLOBAL_ST_8_MASK) == ENC_SZ_GLOBAL_ST_8_VALUE) o = OP_SZ_GLOBAL_ST_8;
    if ((w & ENC_SZ_GLOBAL_ST_16_MASK) == ENC_SZ_GLOBAL_ST_16_VALUE) o = OP_SZ_GLOBAL_ST_16;
    if ((w & ENC_C_EXIT_MASK) == ENC_C_EXIT_VALUE) o = OP_C_EXIT;
    if ((w & ENC_MOVI_MASK) == ENC_MOVI_VALUE) o = OP_MOVI;
    if ((w & ENC_SEL_MASK) == ENC_SEL_VALUE) o = OP_SEL;
    if ((w & ENC_SRD_SEL1_MASK) == ENC_SRD_SEL1_VALUE) o = OP_SRD_SEL1;
    if ((w & ENC_SRD_SEL2_MASK) == ENC_SRD_SEL2_VALUE) o = OP_SRD_SEL2;
    if ((w & ENC_SRD_SEL3_MASK) == ENC_SRD_SEL3_VALUE) o = OP_SRD_SEL3;
    if ((w & ENC_LD_GLOBAL_P_MASK) == ENC_LD_GLOBAL_P_VALUE) o = OP_LD_GLOBAL_P;
    if ((w & ENC_ADD_MASK) == ENC_ADD_VALUE) o = OP_ADD;
    if ((w & ENC_MUL_LO_MASK) == ENC_MUL_LO_VALUE) o = OP_MUL_LO;
    if ((w & ENC_C_MUL_LO_MASK) == ENC_C_MUL_LO_VALUE) o = OP_C_MUL_LO;
    if ((w & ENC_C_MOV_MASK) == ENC_C_MOV_VALUE) o = OP_C_MOV;
    if ((w & ENC_C_ADDI_MASK) == ENC_C_ADDI_VALUE) o = OP_C_ADDI;
    if ((w & ENC_C_SHLI_MASK) == ENC_C_SHLI_VALUE) o = OP_C_SHLI;
    if ((w & ENC_SHLI_MASK) == ENC_SHLI_VALUE) o = OP_SHLI;
    if ((w & ENC_ADDI48_MASK) == ENC_ADDI48_VALUE) o = OP_ADDI48;
    if ((w & ENC_C_SHRI_MASK) == ENC_C_SHRI_VALUE) o = OP_C_SHRI;
    if ((w & ENC_MADLO_P_MASK) == ENC_MADLO_P_VALUE) o = OP_MADLO_P;
    if ((w & ENC_SETP_EQ_NP_MASK) == ENC_SETP_EQ_NP_VALUE) o = OP_SETP_EQ_NP;
    if ((w & ENC_SETP_LE_U_NP_MASK) == ENC_SETP_LE_U_NP_VALUE) o = OP_SETP_LE_U_NP;
    if ((w & ENC_SETP_LT_U_NP_MASK) == ENC_SETP_LT_U_NP_VALUE) o = OP_SETP_LT_U_NP;
    if ((w & ENC_SETP_LT_NPI_MASK) == ENC_SETP_LT_NPI_VALUE) o = OP_SETP_LT_NPI;
    if ((w & ENC_C_FMUL_MASK) == ENC_C_FMUL_VALUE) o = OP_C_FMUL;
    if ((w & ENC_FNEG_F0_MASK) == ENC_FNEG_F0_VALUE) o = OP_FNEG_F0;
    if ((w & ENC_FFMA_F0_MASK) == ENC_FFMA_F0_VALUE) o = OP_FFMA_F0;
    if ((w & ENC_FFMA_ACC_F0_MASK) == ENC_FFMA_ACC_F0_VALUE) o = OP_FFMA_ACC_F0;
    if ((w & ENC_ST_GLOBAL_MASK) == ENC_ST_GLOBAL_VALUE) o = OP_ST_GLOBAL;
    if ((w & ENC_C_BRA_MASK) == ENC_C_BRA_VALUE) o = OP_C_BRA;
    if ((w & ENC_PMOV_IMM_MASK) == ENC_PMOV_IMM_VALUE) o = OP_PMOV_IMM;
    if ((w & ENC_SHFL_IDX_MASK) == ENC_SHFL_IDX_VALUE) o = OP_SHFL_IDX;
    if ((w & ENC_SHFL_IDX_R_MASK) == ENC_SHFL_IDX_R_VALUE) o = OP_SHFL_IDX_R;
    if ((w & ENC_SHFL_UP_MASK) == ENC_SHFL_UP_VALUE) o = OP_SHFL_UP;
    if ((w & ENC_SHFL_UP_R_MASK) == ENC_SHFL_UP_R_VALUE) o = OP_SHFL_UP_R;
    if ((w & ENC_SHFL_DOWN_MASK) == ENC_SHFL_DOWN_VALUE) o = OP_SHFL_DOWN;
    if ((w & ENC_SHFL_DOWN_R_MASK) == ENC_SHFL_DOWN_R_VALUE) o = OP_SHFL_DOWN_R;
    if ((w & ENC_SHFL_BFLY_MASK) == ENC_SHFL_BFLY_VALUE) o = OP_SHFL_BFLY;
    if ((w & ENC_SHFL_BFLY_R_MASK) == ENC_SHFL_BFLY_R_VALUE) o = OP_SHFL_BFLY_R;
    if ((w & ENC_VOTE_ANY_MASK) == ENC_VOTE_ANY_VALUE) o = OP_VOTE_ANY;
    if ((w & ENC_VOTE_ALL_MASK) == ENC_VOTE_ALL_VALUE) o = OP_VOTE_ALL;
    if ((w & ENC_BALLOT_MASK) == ENC_BALLOT_VALUE) o = OP_BALLOT;
    if ((w & ENC_UNBALLOT_MASK) == ENC_UNBALLOT_VALUE) o = OP_UNBALLOT;
    if ((w & ENC_LD_GLOBAL_SLOT_MASK) == ENC_LD_GLOBAL_SLOT_VALUE) o = OP_LD_GLOBAL_SLOT;
    if ((w & ENC_ST_GLOBAL_SLOT_MASK) == ENC_ST_GLOBAL_SLOT_VALUE) o = OP_ST_GLOBAL_SLOT;
    if ((w & ENC_LD_PRED_G_MASK) == ENC_LD_PRED_G_VALUE) o = OP_LD_PRED_G;
    if ((w & ENC_ST_PRED_G_MASK) == ENC_ST_PRED_G_VALUE) o = OP_ST_PRED_G;
    if ((w & ENC_LD_LOCAL_MASK) == ENC_LD_LOCAL_VALUE) o = OP_LD_LOCAL;
    if ((w & ENC_ST_LOCAL_MASK) == ENC_ST_LOCAL_VALUE) o = OP_ST_LOCAL;
    if ((w & ENC_LD_PRED_LOCAL_MASK) == ENC_LD_PRED_LOCAL_VALUE) o = OP_LD_PRED_LOCAL;
    if ((w & ENC_ST_PRED_LOCAL_MASK) == ENC_ST_PRED_LOCAL_VALUE) o = OP_ST_PRED_LOCAL;
    if ((w & ENC_C_FENCE_MASK) == ENC_C_FENCE_VALUE) o = OP_C_FENCE;
    if ((w & ENC_C_BAR_ARRIVE_MASK) == ENC_C_BAR_ARRIVE_VALUE) o = OP_C_BAR_ARRIVE;
    if ((w & ENC_C_BAR_WAIT_MASK) == ENC_C_BAR_WAIT_VALUE) o = OP_C_BAR_WAIT;
    if ((w & ENC_ADDI_MASK) == ENC_ADDI_VALUE) o = OP_ADDI;
    if ((w & ENC_ANDI_MASK) == ENC_ANDI_VALUE) o = OP_ANDI;
    if ((w & ENC_ORI_MASK) == ENC_ORI_VALUE) o = OP_ORI;
    if ((w & ENC_MULI_MASK) == ENC_MULI_VALUE) o = OP_MULI;
    if ((w & ENC_SHRI_MASK) == ENC_SHRI_VALUE) o = OP_SHRI;
    if ((w & ENC_SRAI_MASK) == ENC_SRAI_VALUE) o = OP_SRAI;
    if ((w & ENC_C_ANDI_MASK) == ENC_C_ANDI_VALUE) o = OP_C_ANDI;
    if ((w & ENC_AND_MASK) == ENC_AND_VALUE) o = OP_AND;
    if ((w & ENC_ANDN_MASK) == ENC_ANDN_VALUE) o = OP_ANDN;
    if ((w & ENC_OR_MASK) == ENC_OR_VALUE) o = OP_OR;
    if ((w & ENC_XOR_MASK) == ENC_XOR_VALUE) o = OP_XOR;
    if ((w & ENC_SUB_MASK) == ENC_SUB_VALUE) o = OP_SUB;
    if ((w & ENC_MUL_HI_U_MASK) == ENC_MUL_HI_U_VALUE) o = OP_MUL_HI_U;
    if ((w & ENC_C_AND_MASK) == ENC_C_AND_VALUE) o = OP_C_AND;
    if ((w & ENC_C_ANDN_MASK) == ENC_C_ANDN_VALUE) o = OP_C_ANDN;
    if ((w & ENC_C_OR_MASK) == ENC_C_OR_VALUE) o = OP_C_OR;
    if ((w & ENC_C_XOR_MASK) == ENC_C_XOR_VALUE) o = OP_C_XOR;
    if ((w & ENC_C_SUB_MASK) == ENC_C_SUB_VALUE) o = OP_C_SUB;
    if ((w & ENC_C_NEG_MASK) == ENC_C_NEG_VALUE) o = OP_C_NEG;
    if ((w & ENC_C_NOT_MASK) == ENC_C_NOT_VALUE) o = OP_C_NOT;
    if ((w & ENC_MAD_ACC_MASK) == ENC_MAD_ACC_VALUE) o = OP_MAD_ACC;
    if ((w & ENC_CVT_SEXT_MASK) == ENC_CVT_SEXT_VALUE) o = OP_CVT_SEXT;
    if ((w & ENC_ADDI_P_MASK) == ENC_ADDI_P_VALUE) o = OP_ADDI_P;
    if ((w & ENC_MOV_P_MASK) == ENC_MOV_P_VALUE) o = OP_MOV_P;
    if ((w & ENC_SETP_LT_NP_MASK) == ENC_SETP_LT_NP_VALUE) o = OP_SETP_LT_NP;
    if ((w & ENC_SETP_NE_NP_MASK) == ENC_SETP_NE_NP_VALUE) o = OP_SETP_NE_NP;
    if ((w & ENC_SETP_EQ_NPI_MASK) == ENC_SETP_EQ_NPI_VALUE) o = OP_SETP_EQ_NPI;
    if ((w & ENC_SETP_NE_NPI_MASK) == ENC_SETP_NE_NPI_VALUE) o = OP_SETP_NE_NPI;
    if ((w & ENC_SETP_LT_U_NPI_MASK) == ENC_SETP_LT_U_NPI_VALUE) o = OP_SETP_LT_U_NPI;
    if ((w & ENC_PAND_MASK) == ENC_PAND_VALUE) o = OP_PAND;
    if ((w & ENC_BRA_MASK) == ENC_BRA_VALUE) o = OP_BRA;
    if ((w & ENC_CALL_MASK) == ENC_CALL_VALUE) o = OP_CALL;
    if ((w & ENC_C_RET_MASK) == ENC_C_RET_VALUE) o = OP_C_RET;
    if ((w & ENC_C_CHWIDTH_MASK) == ENC_C_CHWIDTH_VALUE) o = OP_C_CHWIDTH;
    if ((w & ENC_CHWIDTH_MULTI_MASK) == ENC_CHWIDTH_MULTI_VALUE) o = OP_CHWIDTH_MULTI;
    if ((w & ENC_LD_SHARED_MASK) == ENC_LD_SHARED_VALUE) o = OP_LD_SHARED;
    if ((w & ENC_ATOM_ADD_G_MASK) == ENC_ATOM_ADD_G_VALUE) o = OP_ATOM_ADD_G;
    if ((w & ENC_ATOM_MIN_S_G_MASK) == ENC_ATOM_MIN_S_G_VALUE) o = OP_ATOM_MIN_S_G;
    if ((w & ENC_ATOM_MIN_U_G_MASK) == ENC_ATOM_MIN_U_G_VALUE) o = OP_ATOM_MIN_U_G;
    if ((w & ENC_ATOM_MAX_S_G_MASK) == ENC_ATOM_MAX_S_G_VALUE) o = OP_ATOM_MAX_S_G;
    if ((w & ENC_ATOM_MAX_U_G_MASK) == ENC_ATOM_MAX_U_G_VALUE) o = OP_ATOM_MAX_U_G;
    if ((w & ENC_ATOM_AND_G_MASK) == ENC_ATOM_AND_G_VALUE) o = OP_ATOM_AND_G;
    if ((w & ENC_ATOM_OR_G_MASK) == ENC_ATOM_OR_G_VALUE) o = OP_ATOM_OR_G;
    if ((w & ENC_ATOM_XOR_G_MASK) == ENC_ATOM_XOR_G_VALUE) o = OP_ATOM_XOR_G;
    if ((w & ENC_ATOM_EXCH_G_MASK) == ENC_ATOM_EXCH_G_VALUE) o = OP_ATOM_EXCH_G;
    if ((w & ENC_ATOM_ADD_S_MASK) == ENC_ATOM_ADD_S_VALUE) o = OP_ATOM_ADD_S;
    if ((w & ENC_ATOM_MIN_S_S_MASK) == ENC_ATOM_MIN_S_S_VALUE) o = OP_ATOM_MIN_S_S;
    if ((w & ENC_ATOM_MIN_U_S_MASK) == ENC_ATOM_MIN_U_S_VALUE) o = OP_ATOM_MIN_U_S;
    if ((w & ENC_ATOM_MAX_S_S_MASK) == ENC_ATOM_MAX_S_S_VALUE) o = OP_ATOM_MAX_S_S;
    if ((w & ENC_ATOM_MAX_U_S_MASK) == ENC_ATOM_MAX_U_S_VALUE) o = OP_ATOM_MAX_U_S;
    if ((w & ENC_ATOM_AND_S_MASK) == ENC_ATOM_AND_S_VALUE) o = OP_ATOM_AND_S;
    if ((w & ENC_ATOM_OR_S_MASK) == ENC_ATOM_OR_S_VALUE) o = OP_ATOM_OR_S;
    if ((w & ENC_ATOM_XOR_S_MASK) == ENC_ATOM_XOR_S_VALUE) o = OP_ATOM_XOR_S;
    if ((w & ENC_ATOM_EXCH_S_MASK) == ENC_ATOM_EXCH_S_VALUE) o = OP_ATOM_EXCH_S;
    if ((w & ENC_ATOM_ADD_F_G_MASK) == ENC_ATOM_ADD_F_G_VALUE) o = OP_ATOM_ADD_F_G;
    if ((w & ENC_ATOM_ADD_F_S_MASK) == ENC_ATOM_ADD_F_S_VALUE) o = OP_ATOM_ADD_F_S;
    if ((w & ENC_CAS_G_MASK) == ENC_CAS_G_VALUE) o = OP_CAS_G;
    if ((w & ENC_CAS_S_MASK) == ENC_CAS_S_VALUE) o = OP_CAS_S;
    if ((w & ENC_ST_SHARED_MASK) == ENC_ST_SHARED_VALUE) o = OP_ST_SHARED;
    if ((w & ENC_LD_SHARED_IDX_MASK) == ENC_LD_SHARED_IDX_VALUE) o = OP_LD_SHARED_IDX;
    if ((w & ENC_ST_SHARED_IDX_MASK) == ENC_ST_SHARED_IDX_VALUE) o = OP_ST_SHARED_IDX;
    if ((w & ENC_C_LD_GLOBAL_MASK) == ENC_C_LD_GLOBAL_VALUE) o = OP_C_LD_GLOBAL;
    if ((w & ENC_C_ST_GLOBAL_MASK) == ENC_C_ST_GLOBAL_VALUE) o = OP_C_ST_GLOBAL;
    if ((w & ENC_C_ORI_MASK) == ENC_C_ORI_VALUE) o = OP_C_ORI;
    if ((w & ENC_SUB_P_MASK) == ENC_SUB_P_VALUE) o = OP_SUB_P;
    if ((w & ENC_MUL_HI_U_P_MASK) == ENC_MUL_HI_U_P_VALUE) o = OP_MUL_HI_U_P;
    if ((w & ENC_OR_P_MASK) == ENC_OR_P_VALUE) o = OP_OR_P;
    if ((w & ENC_SHLI_P_MASK) == ENC_SHLI_P_VALUE) o = OP_SHLI_P;
    if ((w & ENC_SHRI_P_MASK) == ENC_SHRI_P_VALUE) o = OP_SHRI_P;
    if ((w & ENC_C_FADD_MASK) == ENC_C_FADD_VALUE) o = OP_C_FADD;
    if ((w & ENC_FSUB_MASK) == ENC_FSUB_VALUE) o = OP_FSUB;
    if ((w & ENC_CVT_F32_S32_P_MASK) == ENC_CVT_F32_S32_P_VALUE) o = OP_CVT_F32_S32_P;
    if ((w & ENC_RCP_U32_MASK) == ENC_RCP_U32_VALUE) o = OP_RCP_U32;
    if ((w & ENC_RSQRT_F32_MASK) == ENC_RSQRT_F32_VALUE) o = OP_RSQRT_F32;
    if ((w & ENC_RCP_F32_P_MASK) == ENC_RCP_F32_P_VALUE) o = OP_RCP_F32_P;
    if ((w & ENC_PXOR_MASK) == ENC_PXOR_VALUE) o = OP_PXOR;
    if ((w & ENC_C_RECONV_MASK) == ENC_C_RECONV_VALUE) o = OP_C_RECONV;
    if ((w & ENC_PMOV_MASK) == ENC_PMOV_VALUE) o = OP_PMOV;
    if ((w & ENC_NANOWAIT_MASK) == ENC_NANOWAIT_VALUE) o = OP_NANOWAIT;
    if ((w & ENC_MONITOR_MASK) == ENC_MONITOR_VALUE) o = OP_MONITOR;
    if ((w & ENC_MWAIT_MASK) == ENC_MWAIT_VALUE) o = OP_MWAIT;
    if ((w & ENC_SRD_SEL4_MASK) == ENC_SRD_SEL4_VALUE) o = OP_SRD_SEL4;
    if ((w & ENC_SRD_SEL5_MASK) == ENC_SRD_SEL5_VALUE) o = OP_SRD_SEL5;
    if ((w & ENC_SRD_SEL6_MASK) == ENC_SRD_SEL6_VALUE) o = OP_SRD_SEL6;
    if ((w & ENC_SRD_SEL7_MASK) == ENC_SRD_SEL7_VALUE) o = OP_SRD_SEL7;
    if ((w & ENC_BAR_INIT_MASK) == ENC_BAR_INIT_VALUE) o = OP_BAR_INIT;
    if ((w & ENC_BAR_WAIT_PHASE_MASK) == ENC_BAR_WAIT_PHASE_VALUE) o = OP_BAR_WAIT_PHASE;
    if ((w & ENC_SHL_MASK) == ENC_SHL_VALUE) o = OP_SHL;
    if ((w & ENC_SHR_MASK) == ENC_SHR_VALUE) o = OP_SHR;
    if ((w & ENC_SRA_MASK) == ENC_SRA_VALUE) o = OP_SRA;
    if ((w & ENC_C_SHL_MASK) == ENC_C_SHL_VALUE) o = OP_C_SHL;
    if ((w & ENC_C_SHR_MASK) == ENC_C_SHR_VALUE) o = OP_C_SHR;
    if ((w & ENC_C_SRAI_MASK) == ENC_C_SRAI_VALUE) o = OP_C_SRAI;
    if ((w & ENC_SRAI_P_MASK) == ENC_SRAI_P_VALUE) o = OP_SRAI_P;
    if ((w & ENC_XORI_MASK) == ENC_XORI_VALUE) o = OP_XORI;
    if ((w & ENC_SETP_LE_NP_MASK) == ENC_SETP_LE_NP_VALUE) o = OP_SETP_LE_NP;
    if ((w & ENC_SETP_LE_F_NP_MASK) == ENC_SETP_LE_F_NP_VALUE) o = OP_SETP_LE_F_NP;
    if ((w & ENC_SETP_LT_F_NP_MASK) == ENC_SETP_LT_F_NP_VALUE) o = OP_SETP_LT_F_NP;
    if ((w & ENC_SETP_EQ_F_NPI_MASK) == ENC_SETP_EQ_F_NPI_VALUE) o = OP_SETP_EQ_F_NPI;
    if ((w & ENC_SETP_LT_F_NPI_MASK) == ENC_SETP_LT_F_NPI_VALUE) o = OP_SETP_LT_F_NPI;
    if ((w & ENC_CVT_F32_S32_MASK) == ENC_CVT_F32_S32_VALUE) o = OP_CVT_F32_S32;
    if ((w & ENC_CVT_F32_U32_MASK) == ENC_CVT_F32_U32_VALUE) o = OP_CVT_F32_U32;
    if ((w & ENC_FABS_F0_MASK) == ENC_FABS_F0_VALUE) o = OP_FABS_F0;
    if ((w & ENC_RCP_F32_MASK) == ENC_RCP_F32_VALUE) o = OP_RCP_F32;
    if ((w & ENC_C_FMAX_MASK) == ENC_C_FMAX_VALUE) o = OP_C_FMAX;
    if ((w & ENC_C_FMIN_MASK) == ENC_C_FMIN_VALUE) o = OP_C_FMIN;
    if ((w & ENC_FMUL_MASK) == ENC_FMUL_VALUE) o = OP_FMUL;
    if ((w & ENC_FMAX_MASK) == ENC_FMAX_VALUE) o = OP_FMAX;
    ccv_op_of = o;
  endfunction

  // 1 when a word matches one of the pinned compiler's 261 instruction
  // records no row stands for (D12 (10)); aliases of a row are left out.
  function automatic logic ccv_op_unclaimed(input logic [W_INSN-1:0] w);
    logic u;
    u = 1'b0;
    if ((w & 48'h0000f80007ff) == 48'h000000000500) u = 1'b1;  // ABS
    if ((w & 48'h0000000007ff) == 48'h000000000014) u = 1'b1;  // ADDI_PP
    if ((w & 48'h0000000007ff) == 48'h000000000008) u = 1'b1;  // ADD_PP
    if ((w & 48'h0000000007ff) == 48'h0000000001d0) u = 1'b1;  // ANDI_P
    if ((w & 48'h0000000007ff) == 48'h00000000028c) u = 1'b1;  // ANDNI
    if ((w & 48'h0000000007ff) == 48'h000000000290) u = 1'b1;  // ANDNI_P
    if ((w & 48'h0000c00007ff) == 48'h0000000001c4) u = 1'b1;  // AND_P
    if ((w & 48'h0000f80007ff) == 48'h000000000600) u = 1'b1;  // BREV
    if ((w & 48'h0000f80007ff) == 48'h0000000005c0) u = 1'b1;  // CLZ
    if ((w & 48'h0000f80007ff) == 48'h000040000180) u = 1'b1;  // COS_F32
    if ((w & 48'h0000f80007ff) == 48'h000010000000) u = 1'b1;  // CVT_D0_S0_R0
    if ((w & 48'h0000c00007ff) == 48'h000080000004) u = 1'b1;  // CVT_D0_S0_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000010000000) u = 1'b1;  // CVT_D0_S0_R0_W16_32
    if ((w & 48'h0000f80007ff) == 48'h000010000000) u = 1'b1;  // CVT_D0_S0_R0_W16_8
    if ((w & 48'h0000f80007ff) == 48'h000010000000) u = 1'b1;  // CVT_D0_S0_R0_W32_16
    if ((w & 48'h0000f80007ff) == 48'h000010000000) u = 1'b1;  // CVT_D0_S0_R0_W32_4
    if ((w & 48'h0000f80007ff) == 48'h000010000000) u = 1'b1;  // CVT_D0_S0_R0_W32_8
    if ((w & 48'h0000f80007ff) == 48'h000010000000) u = 1'b1;  // CVT_D0_S0_R0_W4_32
    if ((w & 48'h0000f80007ff) == 48'h000010000000) u = 1'b1;  // CVT_D0_S0_R0_W8_32
    if ((w & 48'h0000f80007ff) == 48'h000010000040) u = 1'b1;  // CVT_D0_S0_R1
    if ((w & 48'h0000c00007ff) == 48'h000080000044) u = 1'b1;  // CVT_D0_S0_R1_P
    if ((w & 48'h0000f80007ff) == 48'h000010000080) u = 1'b1;  // CVT_D0_S0_R2
    if ((w & 48'h0000c00007ff) == 48'h000080000084) u = 1'b1;  // CVT_D0_S0_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000100000c0) u = 1'b1;  // CVT_D0_S0_R3
    if ((w & 48'h0000c00007ff) == 48'h0000800000c4) u = 1'b1;  // CVT_D0_S0_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000010000100) u = 1'b1;  // CVT_D0_S1_R0
    if ((w & 48'h0000c00007ff) == 48'h000080000104) u = 1'b1;  // CVT_D0_S1_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000010000100) u = 1'b1;  // CVT_D0_S1_R0_W16_8
    if ((w & 48'h0000f80007ff) == 48'h000010000100) u = 1'b1;  // CVT_D0_S1_R0_W32_8
    if ((w & 48'h0000f80007ff) == 48'h000010000140) u = 1'b1;  // CVT_D0_S1_R1
    if ((w & 48'h0000c00007ff) == 48'h000080000144) u = 1'b1;  // CVT_D0_S1_R1_P
    if ((w & 48'h0000f80007ff) == 48'h000010000180) u = 1'b1;  // CVT_D0_S1_R2
    if ((w & 48'h0000c00007ff) == 48'h000080000184) u = 1'b1;  // CVT_D0_S1_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000100001c0) u = 1'b1;  // CVT_D0_S1_R3
    if ((w & 48'h0000c00007ff) == 48'h0000800001c4) u = 1'b1;  // CVT_D0_S1_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000010000240) u = 1'b1;  // CVT_D0_S2_R1
    if ((w & 48'h0000c00007ff) == 48'h000080000244) u = 1'b1;  // CVT_D0_S2_R1_P
    if ((w & 48'h0000f80007ff) == 48'h000010000280) u = 1'b1;  // CVT_D0_S2_R2
    if ((w & 48'h0000c00007ff) == 48'h000080000284) u = 1'b1;  // CVT_D0_S2_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000100002c0) u = 1'b1;  // CVT_D0_S2_R3
    if ((w & 48'h0000c00007ff) == 48'h0000800002c4) u = 1'b1;  // CVT_D0_S2_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000010000340) u = 1'b1;  // CVT_D0_S3_R1
    if ((w & 48'h0000c00007ff) == 48'h000080000344) u = 1'b1;  // CVT_D0_S3_R1_P
    if ((w & 48'h0000f80007ff) == 48'h000010000380) u = 1'b1;  // CVT_D0_S3_R2
    if ((w & 48'h0000c00007ff) == 48'h000080000384) u = 1'b1;  // CVT_D0_S3_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000100003c0) u = 1'b1;  // CVT_D0_S3_R3
    if ((w & 48'h0000c00007ff) == 48'h0000800003c4) u = 1'b1;  // CVT_D0_S3_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000010000400) u = 1'b1;  // CVT_D1_S0_R0
    if ((w & 48'h0000c00007ff) == 48'h000080000404) u = 1'b1;  // CVT_D1_S0_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000010000400) u = 1'b1;  // CVT_D1_S0_R0_W8_32
    if ((w & 48'h0000f80007ff) == 48'h000010000440) u = 1'b1;  // CVT_D1_S0_R1
    if ((w & 48'h0000c00007ff) == 48'h000080000444) u = 1'b1;  // CVT_D1_S0_R1_P
    if ((w & 48'h0000f80007ff) == 48'h000010000480) u = 1'b1;  // CVT_D1_S0_R2
    if ((w & 48'h0000c00007ff) == 48'h000080000484) u = 1'b1;  // CVT_D1_S0_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000100004c0) u = 1'b1;  // CVT_D1_S0_R3
    if ((w & 48'h0000c00007ff) == 48'h0000800004c4) u = 1'b1;  // CVT_D1_S0_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000010000500) u = 1'b1;  // CVT_D1_S1_R0
    if ((w & 48'h0000c00007ff) == 48'h000080000504) u = 1'b1;  // CVT_D1_S1_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000010000540) u = 1'b1;  // CVT_D1_S1_R1
    if ((w & 48'h0000c00007ff) == 48'h000080000544) u = 1'b1;  // CVT_D1_S1_R1_P
    if ((w & 48'h0000f80007ff) == 48'h000010000580) u = 1'b1;  // CVT_D1_S1_R2
    if ((w & 48'h0000c00007ff) == 48'h000080000584) u = 1'b1;  // CVT_D1_S1_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000100005c0) u = 1'b1;  // CVT_D1_S1_R3
    if ((w & 48'h0000c00007ff) == 48'h0000800005c4) u = 1'b1;  // CVT_D1_S1_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000010000600) u = 1'b1;  // CVT_D1_S2_R0
    if ((w & 48'h0000c00007ff) == 48'h000080000604) u = 1'b1;  // CVT_D1_S2_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000010000640) u = 1'b1;  // CVT_D1_S2_R1
    if ((w & 48'h0000c00007ff) == 48'h000080000644) u = 1'b1;  // CVT_D1_S2_R1_P
    if ((w & 48'h0000f80007ff) == 48'h000010000680) u = 1'b1;  // CVT_D1_S2_R2
    if ((w & 48'h0000c00007ff) == 48'h000080000684) u = 1'b1;  // CVT_D1_S2_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000100006c0) u = 1'b1;  // CVT_D1_S2_R3
    if ((w & 48'h0000c00007ff) == 48'h0000800006c4) u = 1'b1;  // CVT_D1_S2_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000010000700) u = 1'b1;  // CVT_D1_S3_R0
    if ((w & 48'h0000c00007ff) == 48'h000080000704) u = 1'b1;  // CVT_D1_S3_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000010000740) u = 1'b1;  // CVT_D1_S3_R1
    if ((w & 48'h0000c00007ff) == 48'h000080000744) u = 1'b1;  // CVT_D1_S3_R1_P
    if ((w & 48'h0000f80007ff) == 48'h000010000780) u = 1'b1;  // CVT_D1_S3_R2
    if ((w & 48'h0000c00007ff) == 48'h000080000784) u = 1'b1;  // CVT_D1_S3_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000100007c0) u = 1'b1;  // CVT_D1_S3_R3
    if ((w & 48'h0000c00007ff) == 48'h0000800007c4) u = 1'b1;  // CVT_D1_S3_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000018000000) u = 1'b1;  // CVT_D2_S0_R0
    if ((w & 48'h0000c00007ff) == 48'h0000c0000004) u = 1'b1;  // CVT_D2_S0_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000018000080) u = 1'b1;  // CVT_D2_S0_R2
    if ((w & 48'h0000c00007ff) == 48'h0000c0000084) u = 1'b1;  // CVT_D2_S0_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000180000c0) u = 1'b1;  // CVT_D2_S0_R3
    if ((w & 48'h0000c00007ff) == 48'h0000c00000c4) u = 1'b1;  // CVT_D2_S0_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000018000100) u = 1'b1;  // CVT_D2_S1_R0
    if ((w & 48'h0000c00007ff) == 48'h0000c0000104) u = 1'b1;  // CVT_D2_S1_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000018000140) u = 1'b1;  // CVT_D2_S1_R1
    if ((w & 48'h0000c00007ff) == 48'h0000c0000144) u = 1'b1;  // CVT_D2_S1_R1_P
    if ((w & 48'h0000f80007ff) == 48'h000018000180) u = 1'b1;  // CVT_D2_S1_R2
    if ((w & 48'h0000c00007ff) == 48'h0000c0000184) u = 1'b1;  // CVT_D2_S1_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000180001c0) u = 1'b1;  // CVT_D2_S1_R3
    if ((w & 48'h0000c00007ff) == 48'h0000c00001c4) u = 1'b1;  // CVT_D2_S1_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000018000300) u = 1'b1;  // CVT_D2_S3_R0
    if ((w & 48'h0000c00007ff) == 48'h0000c0000304) u = 1'b1;  // CVT_D2_S3_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000018000400) u = 1'b1;  // CVT_D3_S0_R0
    if ((w & 48'h0000c00007ff) == 48'h0000c0000404) u = 1'b1;  // CVT_D3_S0_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000018000480) u = 1'b1;  // CVT_D3_S0_R2
    if ((w & 48'h0000c00007ff) == 48'h0000c0000484) u = 1'b1;  // CVT_D3_S0_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000180004c0) u = 1'b1;  // CVT_D3_S0_R3
    if ((w & 48'h0000c00007ff) == 48'h0000c00004c4) u = 1'b1;  // CVT_D3_S0_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000018000500) u = 1'b1;  // CVT_D3_S1_R0
    if ((w & 48'h0000c00007ff) == 48'h0000c0000504) u = 1'b1;  // CVT_D3_S1_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000018000540) u = 1'b1;  // CVT_D3_S1_R1
    if ((w & 48'h0000c00007ff) == 48'h0000c0000544) u = 1'b1;  // CVT_D3_S1_R1_P
    if ((w & 48'h0000f80007ff) == 48'h000018000580) u = 1'b1;  // CVT_D3_S1_R2
    if ((w & 48'h0000c00007ff) == 48'h0000c0000584) u = 1'b1;  // CVT_D3_S1_R2_P
    if ((w & 48'h0000f80007ff) == 48'h0000180005c0) u = 1'b1;  // CVT_D3_S1_R3
    if ((w & 48'h0000c00007ff) == 48'h0000c00005c4) u = 1'b1;  // CVT_D3_S1_R3_P
    if ((w & 48'h0000f80007ff) == 48'h000018000600) u = 1'b1;  // CVT_D3_S2_R0
    if ((w & 48'h0000c00007ff) == 48'h0000c0000604) u = 1'b1;  // CVT_D3_S2_R0_P
    if ((w & 48'h0000f80007ff) == 48'h000018000700) u = 1'b1;  // CVT_D3_S3_R0
    if ((w & 48'h0000c00007ff) == 48'h0000c0000704) u = 1'b1;  // CVT_D3_S3_R0_P
    if ((w & 48'h0000c00007ff) == 48'h000080000304) u = 1'b1;  // CVT_F32_U32_P
    if ((w & 48'h0000f80007ff) == 48'h000018000040) u = 1'b1;  // CVT_S32_F32
    if ((w & 48'h0000c00007ff) == 48'h0000c0000044) u = 1'b1;  // CVT_S32_F32_P
    if ((w & 48'h0000f80007ff) == 48'h000018000440) u = 1'b1;  // CVT_U32_F32
    if ((w & 48'h0000c00007ff) == 48'h0000c0000444) u = 1'b1;  // CVT_U32_F32_P
    if ((w & 48'h0000000000ff) == 48'h000000000046) u = 1'b1;  // C_ABS
    if ((w & 48'h0000000008ff) == 48'h0000000000ee) u = 1'b1;  // C_BALLOT
    if ((w & 48'h0000000000ff) == 48'h0000000000ca) u = 1'b1;  // C_CALL
    if ((w & 48'h0000000000ff) == 48'h00000000004e) u = 1'b1;  // C_FADD_F1
    if ((w & 48'h0000000000ff) == 48'h000000000056) u = 1'b1;  // C_FMUL_F1
    if ((w & 48'h0000000000ff) == 48'h00000000006a) u = 1'b1;  // C_LD_SHARED
    if ((w & 48'h0000000000ff) == 48'h000000000032) u = 1'b1;  // C_MAX_S
    if ((w & 48'h0000000000ff) == 48'h0000000000a6) u = 1'b1;  // C_MAX_SI
    if ((w & 48'h0000000000ff) == 48'h000000000036) u = 1'b1;  // C_MAX_U
    if ((w & 48'h0000000000ff) == 48'h00000000002a) u = 1'b1;  // C_MIN_S
    if ((w & 48'h0000000000ff) == 48'h0000000000a2) u = 1'b1;  // C_MIN_SI
    if ((w & 48'h0000000000ff) == 48'h00000000002e) u = 1'b1;  // C_MIN_U
    if ((w & 48'h0000000000ff) == 48'h0000000000aa) u = 1'b1;  // C_MOVI
    if ((w & 48'h0000000000ff) == 48'h000000000026) u = 1'b1;  // C_SRA
    if ((w & 48'h0000000000ff) == 48'h00000000006e) u = 1'b1;  // C_ST_SHARED
    if ((w & 48'h0000000000ff) == 48'h000000000086) u = 1'b1;  // C_SUBI
    if ((w & 48'h00000000e0ff) == 48'h0000000000ea) u = 1'b1;  // C_VOTE_ALL
    if ((w & 48'h00000000e0ff) == 48'h0000000000e6) u = 1'b1;  // C_VOTE_ANY
    if ((w & 48'h0000000000ff) == 48'h000000000092) u = 1'b1;  // C_XORI
    if ((w & 48'h0000f80007ff) == 48'h000008000500) u = 1'b1;  // DP2_BF16
    if ((w & 48'h0000f80007ff) == 48'h000008000540) u = 1'b1;  // DP2_F16
    if ((w & 48'h00000000000f) == 48'h000000000009) u = 1'b1;  // DP4_ACC
    if ((w & 48'h0000f80007ff) == 48'h000008000580) u = 1'b1;  // DP4_E4M3
    if ((w & 48'h0000f80007ff) == 48'h0000080005c0) u = 1'b1;  // DP4_E5M2
    if ((w & 48'h0000f80007ff) == 48'h000008000400) u = 1'b1;  // DP4_SS
    if ((w & 48'h0000f80007ff) == 48'h0000400000c0) u = 1'b1;  // EX2_F32
    if ((w & 48'h0000f80007ff) == 48'h0000080003c0) u = 1'b1;  // FABS_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000000) u = 1'b1;  // FADD
    if ((w & 48'h0000f80007ff) == 48'h000008000200) u = 1'b1;  // FADD_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000200) u = 1'b1;  // FADD_F1_W8
    if ((w & 48'h0000c00007ff) == 48'h000040000004) u = 1'b1;  // FADD_P
    if ((w & 48'h0000f80007ff) == 48'h000008000000) u = 1'b1;  // FADD_W8
    if ((w & 48'h00000000000f) == 48'h000000000005) u = 1'b1;  // FFMA_ACC_F1
    if ((w & 48'h0000f80007ff) == 48'h0000080002c0) u = 1'b1;  // FFMA_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000340) u = 1'b1;  // FMAX_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000100) u = 1'b1;  // FMIN
    if ((w & 48'h0000f80007ff) == 48'h000008000300) u = 1'b1;  // FMIN_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000280) u = 1'b1;  // FMUL_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000280) u = 1'b1;  // FMUL_F1_W8
    if ((w & 48'h0000c00007ff) == 48'h000040000084) u = 1'b1;  // FMUL_P
    if ((w & 48'h0000f80007ff) == 48'h000008000380) u = 1'b1;  // FNEG_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000240) u = 1'b1;  // FSUB_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000240) u = 1'b1;  // FSUB_F1_W8
    if ((w & 48'h0000c00007ff) == 48'h000040000044) u = 1'b1;  // FSUB_P
    if ((w & 48'h0000000007ff) == 48'h0000000002a0) u = 1'b1;  // LD_PRED_S
    if ((w & 48'h0000f80007ff) == 48'h000040000100) u = 1'b1;  // LG2_F32
    if ((w & 48'h0000f80007ff) == 48'h000000000400) u = 1'b1;  // MAX_S
    if ((w & 48'h0000c00007ff) == 48'h000000000404) u = 1'b1;  // MAX_S_P
    if ((w & 48'h0000f80007ff) == 48'h000000000400) u = 1'b1;  // MAX_S_W16
    if ((w & 48'h0000f80007ff) == 48'h000000000440) u = 1'b1;  // MAX_U
    if ((w & 48'h0000c00007ff) == 48'h000000000444) u = 1'b1;  // MAX_U_P
    if ((w & 48'h0000f80007ff) == 48'h000000000380) u = 1'b1;  // MIN_S
    if ((w & 48'h0000c00007ff) == 48'h000000000384) u = 1'b1;  // MIN_S_P
    if ((w & 48'h0000f80007ff) == 48'h000000000380) u = 1'b1;  // MIN_S_W16
    if ((w & 48'h0000f80007ff) == 48'h0000000003c0) u = 1'b1;  // MIN_U
    if ((w & 48'h0000c00007ff) == 48'h0000000003c4) u = 1'b1;  // MIN_U_P
    if ((w & 48'h0000000007ff) == 48'h000000000090) u = 1'b1;  // MULI_P
    if ((w & 48'h0000f80007ff) == 48'h0000000000c0) u = 1'b1;  // MUL_HI_S
    if ((w & 48'h0000c00007ff) == 48'h0000000000c4) u = 1'b1;  // MUL_HI_S_P
    if ((w & 48'h0000f80007ff) == 48'h000000000540) u = 1'b1;  // NEG
    if ((w & 48'h0000000007ff) == 48'h000000000210) u = 1'b1;  // ORI_P
    if ((w & 48'h0000000007ff) == 48'h00000000050c) u = 1'b1;  // PACKI
    if ((w & 48'h0000000007ff) == 48'h00000000054c) u = 1'b1;  // PACKI_Z
    if ((w & 48'h0000f80007ff) == 48'h000000000580) u = 1'b1;  // POPC
    if ((w & 48'h0000078007ff) == 48'h000000000098) u = 1'b1;  // SETP_EQ
    if ((w & 48'h0000078007ff) == 48'h000000000318) u = 1'b1;  // SETP_EQ_F
    if ((w & 48'h0000078007ff) == 48'h000000800318) u = 1'b1;  // SETP_EQ_F1
    if ((w & 48'h00003f8007ff) == 48'h00000080033c) u = 1'b1;  // SETP_EQ_F1_NP
    if ((w & 48'h0000000007ff) == 48'h00000000031c) u = 1'b1;  // SETP_EQ_F_I
    if ((w & 48'h00003f8007ff) == 48'h00000000033c) u = 1'b1;  // SETP_EQ_F_NP
    if ((w & 48'h0000000007ff) == 48'h00000000009c) u = 1'b1;  // SETP_EQ_I
    if ((w & 48'h0000078007ff) == 48'h000000000158) u = 1'b1;  // SETP_GE
    if ((w & 48'h0000078007ff) == 48'h0000000003d8) u = 1'b1;  // SETP_GE_F
    if ((w & 48'h0000078007ff) == 48'h0000008003d8) u = 1'b1;  // SETP_GE_F1
    if ((w & 48'h00003f8007ff) == 48'h0000008003fc) u = 1'b1;  // SETP_GE_F1_NP
    if ((w & 48'h0000000007ff) == 48'h0000000003dc) u = 1'b1;  // SETP_GE_F_I
    if ((w & 48'h00003f8007ff) == 48'h0000000003fc) u = 1'b1;  // SETP_GE_F_NP
    if ((w & 48'h0000380007ff) == 48'h0000080003fc) u = 1'b1;  // SETP_GE_F_NPI
    if ((w & 48'h0000000007ff) == 48'h00000000015c) u = 1'b1;  // SETP_GE_I
    if ((w & 48'h00003f8007ff) == 48'h00000000017c) u = 1'b1;  // SETP_GE_NP
    if ((w & 48'h0000380007ff) == 48'h00000800017c) u = 1'b1;  // SETP_GE_NPI
    if ((w & 48'h0000078007ff) == 48'h000000000258) u = 1'b1;  // SETP_GE_U
    if ((w & 48'h0000000007ff) == 48'h00000000025c) u = 1'b1;  // SETP_GE_U_I
    if ((w & 48'h00003f8007ff) == 48'h00000000027c) u = 1'b1;  // SETP_GE_U_NP
    if ((w & 48'h0000380007ff) == 48'h00000800027c) u = 1'b1;  // SETP_GE_U_NPI
    if ((w & 48'h0000078007ff) == 48'h000000000118) u = 1'b1;  // SETP_GT
    if ((w & 48'h0000078007ff) == 48'h000000000398) u = 1'b1;  // SETP_GT_F
    if ((w & 48'h0000078007ff) == 48'h000000800398) u = 1'b1;  // SETP_GT_F1
    if ((w & 48'h00003f8007ff) == 48'h0000008003bc) u = 1'b1;  // SETP_GT_F1_NP
    if ((w & 48'h0000000007ff) == 48'h00000000039c) u = 1'b1;  // SETP_GT_F_I
    if ((w & 48'h00003f8007ff) == 48'h0000000003bc) u = 1'b1;  // SETP_GT_F_NP
    if ((w & 48'h0000380007ff) == 48'h0000080003bc) u = 1'b1;  // SETP_GT_F_NPI
    if ((w & 48'h0000000007ff) == 48'h00000000011c) u = 1'b1;  // SETP_GT_I
    if ((w & 48'h00003f8007ff) == 48'h00000000013c) u = 1'b1;  // SETP_GT_NP
    if ((w & 48'h0000380007ff) == 48'h00000800013c) u = 1'b1;  // SETP_GT_NPI
    if ((w & 48'h0000078007ff) == 48'h000000000218) u = 1'b1;  // SETP_GT_U
    if ((w & 48'h0000000007ff) == 48'h00000000021c) u = 1'b1;  // SETP_GT_U_I
    if ((w & 48'h00003f8007ff) == 48'h00000000023c) u = 1'b1;  // SETP_GT_U_NP
    if ((w & 48'h0000380007ff) == 48'h00000800023c) u = 1'b1;  // SETP_GT_U_NPI
    if ((w & 48'h0000078007ff) == 48'h000000000058) u = 1'b1;  // SETP_LE
    if ((w & 48'h0000078007ff) == 48'h0000000002d8) u = 1'b1;  // SETP_LE_F
    if ((w & 48'h0000078007ff) == 48'h0000008002d8) u = 1'b1;  // SETP_LE_F1
    if ((w & 48'h00003f8007ff) == 48'h0000008002fc) u = 1'b1;  // SETP_LE_F1_NP
    if ((w & 48'h0000000007ff) == 48'h0000000002dc) u = 1'b1;  // SETP_LE_F_I
    if ((w & 48'h0000380007ff) == 48'h0000080002fc) u = 1'b1;  // SETP_LE_F_NPI
    if ((w & 48'h0000000007ff) == 48'h00000000005c) u = 1'b1;  // SETP_LE_I
    if ((w & 48'h0000380007ff) == 48'h00000800007c) u = 1'b1;  // SETP_LE_NPI
    if ((w & 48'h0000078007ff) == 48'h0000000001d8) u = 1'b1;  // SETP_LE_U
    if ((w & 48'h0000000007ff) == 48'h0000000001dc) u = 1'b1;  // SETP_LE_U_I
    if ((w & 48'h0000380007ff) == 48'h0000080001fc) u = 1'b1;  // SETP_LE_U_NPI
    if ((w & 48'h0000078007ff) == 48'h000000000298) u = 1'b1;  // SETP_LT_F
    if ((w & 48'h0000078007ff) == 48'h000000800298) u = 1'b1;  // SETP_LT_F1
    if ((w & 48'h00003f8007ff) == 48'h0000008002bc) u = 1'b1;  // SETP_LT_F1_NP
    if ((w & 48'h0000000007ff) == 48'h00000000029c) u = 1'b1;  // SETP_LT_F_I
    if ((w & 48'h0000000007ff) == 48'h00000000001c) u = 1'b1;  // SETP_LT_I
    if ((w & 48'h0000078007ff) == 48'h000000000198) u = 1'b1;  // SETP_LT_U
    if ((w & 48'h0000000007ff) == 48'h00000000019c) u = 1'b1;  // SETP_LT_U_I
    if ((w & 48'h0000078007ff) == 48'h0000000000d8) u = 1'b1;  // SETP_NE
    if ((w & 48'h0000078007ff) == 48'h000000000358) u = 1'b1;  // SETP_NE_F
    if ((w & 48'h0000078007ff) == 48'h000000800358) u = 1'b1;  // SETP_NE_F1
    if ((w & 48'h00003f8007ff) == 48'h00000080037c) u = 1'b1;  // SETP_NE_F1_NP
    if ((w & 48'h0000000007ff) == 48'h00000000035c) u = 1'b1;  // SETP_NE_F_I
    if ((w & 48'h00003f8007ff) == 48'h00000000037c) u = 1'b1;  // SETP_NE_F_NP
    if ((w & 48'h0000380007ff) == 48'h00000800037c) u = 1'b1;  // SETP_NE_F_NPI
    if ((w & 48'h0000000007ff) == 48'h0000000000dc) u = 1'b1;  // SETP_NE_I
    if ((w & 48'h0000c00007ff) == 48'h0000000002c4) u = 1'b1;  // SHL_P
    if ((w & 48'h0000c00007ff) == 48'h000000000304) u = 1'b1;  // SHR_P
    if ((w & 48'h0000f80007ff) == 48'h000040000140) u = 1'b1;  // SIN_F32
    if ((w & 48'h0000f80007ff) == 48'h000040000080) u = 1'b1;  // SQRT_F32
    if ((w & 48'h0000c00007ff) == 48'h000000000344) u = 1'b1;  // SRA_P
    if ((w & 48'h0000000007ff) == 48'h0000000002e0) u = 1'b1;  // ST_PRED_S
    if ((w & 48'h0000000007ff) == 48'h00000000004c) u = 1'b1;  // SUBI
    if ((w & 48'h0000000007ff) == 48'h000000000050) u = 1'b1;  // SUBI_P
    if ((w & 48'h0000000007ff) == 48'h000000000760) u = 1'b1;  // SZ_SHARED_LD_S16
    if ((w & 48'h0000000007ff) == 48'h0000000006e0) u = 1'b1;  // SZ_SHARED_LD_S8
    if ((w & 48'h0000000007ff) == 48'h000000000720) u = 1'b1;  // SZ_SHARED_LD_U16
    if ((w & 48'h0000000007ff) == 48'h0000000006a0) u = 1'b1;  // SZ_SHARED_LD_U8
    if ((w & 48'h0000000007ff) == 48'h0000000007e0) u = 1'b1;  // SZ_SHARED_ST_16
    if ((w & 48'h0000000007ff) == 48'h0000000007a0) u = 1'b1;  // SZ_SHARED_ST_8
    if ((w & 48'h0000000007ff) == 48'h00000000058c) u = 1'b1;  // UNPACKI
    if ((w & 48'h0000000007ff) == 48'h000000000250) u = 1'b1;  // XORI_P
    if ((w & 48'h0000c00007ff) == 48'h000000000244) u = 1'b1;  // XOR_P
    ccv_op_unclaimed = u;
  endfunction

  // A field's value: w's bits under m, packed from bit 0.
  function automatic logic [W_INSN-1:0] ccv_pext(input logic [W_INSN-1:0] w,
                                                  input logic [W_INSN-1:0] m);
    logic [W_INSN-1:0] o;
    int k;
    o = '0;
    k = 0;
    for (int p = 0; p < W_INSN; p++)
      if (m[p]) begin
        o[k[5:0]] = w[p];
        k = k + 1;
      end
    ccv_pext = o;
  endfunction

  // ---- DEC's decode (FA-32; DEC D13 (3), D12 (3), (14)) ----------------
  // ccv_op_dec(instr): each record's fixed-mask match (hit), the opcode,
  // format, bytes and attributes formed from the hits in one AND-OR plane
  // (no opcode encode, then ccv_op_attr's case), each field at its record's
  // positions (zero-extended, raw: a signed one's extension is the reader's,
  // by its operand), and each operand_ranges check. legal = one hit and
  // every range of its row holds; otherwise the word is F-ILLEGAL. gen-ops
  // refuses two records one word could match, so 'a hit' is 'exactly one'
  // (onehot is checked, as hit_multi, which must stay 0). The unclaimed-record
  // guard (D12 (10)) is the model's alone: such a word has no hit here. Held
  // to C++'s encOfWord, encField and opRangeBad by gen-ops --crosscheck.
  localparam int N_ENC = 176;
  localparam int W_ATTR = 48;  // $bits(ccv_op_attr_t), a number for Yosys
  localparam int W_F_BARID = 6;
  localparam int W_F_COUNT = 10;
  localparam int W_F_DISP = 11;
  localparam int W_F_IMM = 33;
  localparam int W_F_LANE = 5;
  localparam int W_F_LANEMASK = 32;
  localparam int W_F_OFF = 21;
  localparam int W_F_PAYLOAD = 8;
  localparam int W_F_PD = 2;
  localparam int W_F_PQ = 3;
  localparam int W_F_PS = 3;
  localparam int W_F_PS0 = 3;
  localparam int W_F_PS1 = 3;
  localparam int W_F_RBASE = 4;
  localparam int W_F_RD = 4;
  localparam int W_F_RDATA = 4;
  localparam int W_F_REGMASK = 16;
  localparam int W_F_RINDEX = 4;
  localparam int W_F_RS = 4;
  localparam int W_F_RS0 = 4;
  localparam int W_F_RS1 = 4;
  localparam int W_F_RS2 = 4;
  localparam int W_F_SCALE = 1;
  localparam int W_F_SEL = 4;
  localparam int W_F_SLOT = 4;
  localparam int W_F_WIDTH = 2;
  localparam int W_INFO = 46;
  localparam int W_GDST = 4;
  localparam int N_GIN = 4;
  localparam int W_GIN = 4;
  localparam int N_IMM = 3;
  localparam int W_DIMM = 33;
  localparam int W_PDST = 2;
  localparam int N_QUAL = 2;
  localparam int W_QUAL = 4;

  // OpInfo that ccv_op_attr_t lacks (EI-19 (d), D13 (3) rev 66), with the facts
  // buildUops reads by name (EI-20: xfer as xfer_size codes it, xfer_signed,
  // cas, pmov). The int8
  // indices as 4-bit two's complement, -1 being 4'hf; local_frame and
  // release_fence are OpInfo's local and release (SV keywords).
  typedef struct packed {
    logic [3:0] base_src;
    logic [3:0] index_src;
    logic [3:0] data_src;
    logic [3:0] disp_imm;
    logic [3:0] scale_imm;
    logic [3:0] alu_imm;
    logic [3:0] imm_slot;
    logic [3:0] srd_sel;
    logic [3:0] slot_imm;
    logic or_lane;
    logic local_frame;
    logic old_dst_use;
    logic unread_fields;
    logic release_fence;
    logic [1:0] xfer;
    logic xfer_signed;
    logic cas;
    logic pmov;
  } ccv_op_info_t;

  typedef struct packed {
    logic legal;      // hit && range_ok
    logic hit;        // a record's fixed bits match
    logic hit_multi;  // more than one: never, by gen-ops
    logic range_ok;   // every operand_ranges check of the hit row holds
    logic [W_OPCODE-1:0] opcode;
    logic [W_FMT-1:0] format;
    logic [2:0] bytes;
    ccv_op_attr_t attr;
    ccv_op_info_t info;
    // The operands in decodeWord's role order (EI-19 (e), D13 (3) rev 63),
    // outs then ins, a tied input as its field; past a count, 0.
    logic [2:0] gin_n;
    logic [N_GIN-1:0][W_GIN-1:0] gin;      // GPRs read
    logic gdst_v;
    logic [W_GDST-1:0] gdst;               // GPR written
    logic pdst_v;
    logic [W_PDST-1:0] pdst;               // predicate written
    logic [1:0] qual_n;
    logic [N_QUAL-1:0][W_QUAL-1:0] qual;   // predicates read, qualifiers, masks
    logic [1:0] imm_n;
    logic [N_IMM-1:0][W_DIMM-1:0] imm;     // sign-extended where signed
    logic [W_F_BARID-1:0] f_barid;
    logic [W_F_COUNT-1:0] f_count;
    logic [W_F_DISP-1:0] f_disp;
    logic [W_F_IMM-1:0] f_imm;
    logic [W_F_LANE-1:0] f_lane;
    logic [W_F_LANEMASK-1:0] f_lanemask;
    logic [W_F_OFF-1:0] f_off;
    logic [W_F_PAYLOAD-1:0] f_payload;
    logic [W_F_PD-1:0] f_pd;
    logic [W_F_PQ-1:0] f_pq;
    logic [W_F_PS-1:0] f_ps;
    logic [W_F_PS0-1:0] f_ps0;
    logic [W_F_PS1-1:0] f_ps1;
    logic [W_F_RBASE-1:0] f_rbase;
    logic [W_F_RD-1:0] f_rd;
    logic [W_F_RDATA-1:0] f_rdata;
    logic [W_F_REGMASK-1:0] f_regmask;
    logic [W_F_RINDEX-1:0] f_rindex;
    logic [W_F_RS-1:0] f_rs;
    logic [W_F_RS0-1:0] f_rs0;
    logic [W_F_RS1-1:0] f_rs1;
    logic [W_F_RS2-1:0] f_rs2;
    logic [W_F_SCALE-1:0] f_scale;
    logic [W_F_SEL-1:0] f_sel;
    logic [W_F_SLOT-1:0] f_slot;
    logic [W_F_WIDTH-1:0] f_width;
  } ccv_op_dec_t;

  function automatic ccv_op_dec_t ccv_op_dec(input logic [W_INSN-1:0] w);
    ccv_op_dec_t d;
    logic [N_ENC-1:0] h;
    logic [N_ENC-1:0] rok;
    logic [175:0][W_OPCODE-1:0] t_opcode;
    logic [175:0][W_FMT-1:0] t_format;
    logic [175:0][3-1:0] t_bytes;
    logic [175:0][W_ATTR-1:0] t_attr;
    logic [175:0][W_INFO-1:0] t_info;
    logic [24:0] t_pdst_v;
    logic [24:0][W_PDST-1:0] t_pdst;
    logic [41:0][W_QUAL-1:0] t_qual0;
    logic [7:0][W_QUAL-1:0] t_qual1;
    logic [41:0][2-1:0] t_qual_n;
    logic [24:0][W_F_PD-1:0] t_f_pd;
    logic [3:0][W_F_PS0-1:0] t_f_ps0;
    logic [3:0][W_F_PS1-1:0] t_f_ps1;
    logic [138:0] t_gdst_v;
    logic [138:0][W_GDST-1:0] t_gdst;
    logic [98:0][W_DIMM-1:0] t_imm0;
    logic [98:0][2-1:0] t_imm_n;
    logic [129:0][W_F_RD-1:0] t_f_rd;
    logic [26:0][W_F_IMM-1:0] t_f_imm;
    logic [7:0][W_F_SEL-1:0] t_f_sel;
    logic [141:0][W_GIN-1:0] t_gin0;
    logic [141:0][3-1:0] t_gin_n;
    logic [22:0][W_F_RDATA-1:0] t_f_rdata;
    logic [41:0][W_F_RBASE-1:0] t_f_rbase;
    logic [14:0][W_F_OFF-1:0] t_f_off;
    logic [97:0][W_GIN-1:0] t_gin1;
    logic [60:0][W_GIN-1:0] t_gin2;
    logic [71:0][W_F_RS0-1:0] t_f_rs0;
    logic [69:0][W_F_RS1-1:0] t_f_rs1;
    logic [34:0][W_F_RS2-1:0] t_f_rs2;
    logic [33:0][W_F_PQ-1:0] t_f_pq;
    logic [35:0][W_DIMM-1:0] t_imm1;
    logic [34:0][W_F_RINDEX-1:0] t_f_rindex;
    logic [33:0][W_F_SCALE-1:0] t_f_scale;
    logic [33:0][W_F_DISP-1:0] t_f_disp;
    logic [17:0][W_F_RS-1:0] t_f_rs;
    logic [5:0][W_F_PAYLOAD-1:0] t_f_payload;
    logic [0:0][W_F_LANEMASK-1:0] t_f_lanemask;
    logic [3:0][W_F_LANE-1:0] t_f_lane;
    logic [3:0][W_F_PS-1:0] t_f_ps;
    logic [1:0][W_DIMM-1:0] t_imm2;
    logic [1:0][W_F_SLOT-1:0] t_f_slot;
    logic [2:0][W_GIN-1:0] t_gin3;
    logic [1:0][W_F_WIDTH-1:0] t_f_width;
    logic [0:0][W_F_REGMASK-1:0] t_f_regmask;
    logic [1:0][W_F_BARID-1:0] t_f_barid;
    logic [0:0][W_F_COUNT-1:0] t_f_count;
    d = '0;
    h[0] = (w & ENC_POR_MASK) == ENC_POR_VALUE;  // POR
    h[1] = (w & ENC_MOVI48_MASK) == ENC_MOVI48_VALUE;  // MOVI48
    h[2] = (w & ENC_SRD_SEL0_MASK) == ENC_SRD_SEL0_VALUE;  // SRD
    h[3] = (w & ENC_LD_GLOBAL_MASK) == ENC_LD_GLOBAL_VALUE;  // LD_GLOBAL
    h[4] = (w & ENC_MADLO_MASK) == ENC_MADLO_VALUE;  // MADLO
    h[5] = (w & ENC_SETP_LT_MASK) == ENC_SETP_LT_VALUE;  // SETP_LT
    h[6] = (w & ENC_BRA_PRED_MASK) == ENC_BRA_PRED_VALUE;  // BRA_PRED
    h[7] = (w & ENC_LD_GLOBAL_IDX_MASK) == ENC_LD_GLOBAL_IDX_VALUE;  // LD_GLOBAL_IDX
    h[8] = (w & ENC_C_ADD_MASK) == ENC_C_ADD_VALUE;  // C_ADD
    h[9] = (w & ENC_ADD_P_MASK) == ENC_ADD_P_VALUE;  // ADD_P
    h[10] = (w & ENC_ST_GLOBAL_IDX_MASK) == ENC_ST_GLOBAL_IDX_VALUE;  // ST_GLOBAL_IDX
    h[11] = (w & ENC_SZ_GLOBAL_LD_U8_MASK) == ENC_SZ_GLOBAL_LD_U8_VALUE;  // SZ_GLOBAL_LD_U8
    h[12] = (w & ENC_SZ_GLOBAL_LD_S8_MASK) == ENC_SZ_GLOBAL_LD_S8_VALUE;  // SZ_GLOBAL_LD_S8
    h[13] = (w & ENC_SZ_GLOBAL_LD_U16_MASK) == ENC_SZ_GLOBAL_LD_U16_VALUE;  // SZ_GLOBAL_LD_U16
    h[14] = (w & ENC_SZ_GLOBAL_LD_S16_MASK) == ENC_SZ_GLOBAL_LD_S16_VALUE;  // SZ_GLOBAL_LD_S16
    h[15] = (w & ENC_SZ_GLOBAL_ST_8_MASK) == ENC_SZ_GLOBAL_ST_8_VALUE;  // SZ_GLOBAL_ST_8
    h[16] = (w & ENC_SZ_GLOBAL_ST_16_MASK) == ENC_SZ_GLOBAL_ST_16_VALUE;  // SZ_GLOBAL_ST_16
    h[17] = (w & ENC_C_EXIT_MASK) == ENC_C_EXIT_VALUE;  // C_EXIT
    h[18] = (w & ENC_MOVI_MASK) == ENC_MOVI_VALUE;  // MOVI
    h[19] = (w & ENC_SEL_MASK) == ENC_SEL_VALUE;  // SEL
    h[20] = (w & ENC_SRD_SEL1_MASK) == ENC_SRD_SEL1_VALUE;  // SRD
    h[21] = (w & ENC_SRD_SEL2_MASK) == ENC_SRD_SEL2_VALUE;  // SRD
    h[22] = (w & ENC_SRD_SEL3_MASK) == ENC_SRD_SEL3_VALUE;  // SRD
    h[23] = (w & ENC_LD_GLOBAL_P_MASK) == ENC_LD_GLOBAL_P_VALUE;  // LD_GLOBAL_P
    h[24] = (w & ENC_ADD_MASK) == ENC_ADD_VALUE;  // ADD
    h[25] = (w & ENC_MUL_LO_MASK) == ENC_MUL_LO_VALUE;  // MUL_LO
    h[26] = (w & ENC_C_MUL_LO_MASK) == ENC_C_MUL_LO_VALUE;  // C_MUL_LO
    h[27] = (w & ENC_C_MOV_MASK) == ENC_C_MOV_VALUE;  // C_MOV
    h[28] = (w & ENC_C_ADDI_MASK) == ENC_C_ADDI_VALUE;  // C_ADDI
    h[29] = (w & ENC_C_SHLI_MASK) == ENC_C_SHLI_VALUE;  // C_SHLI
    h[30] = (w & ENC_SHLI_MASK) == ENC_SHLI_VALUE;  // SHLI
    h[31] = (w & ENC_ADDI48_MASK) == ENC_ADDI48_VALUE;  // ADDI48
    h[32] = (w & ENC_C_SHRI_MASK) == ENC_C_SHRI_VALUE;  // C_SHRI
    h[33] = (w & ENC_MADLO_P_MASK) == ENC_MADLO_P_VALUE;  // MADLO_P
    h[34] = (w & ENC_SETP_EQ_NP_MASK) == ENC_SETP_EQ_NP_VALUE;  // SETP_EQ_NP
    h[35] = (w & ENC_SETP_LE_U_NP_MASK) == ENC_SETP_LE_U_NP_VALUE;  // SETP_LE_U_NP
    h[36] = (w & ENC_SETP_LT_U_NP_MASK) == ENC_SETP_LT_U_NP_VALUE;  // SETP_LT_U_NP
    h[37] = (w & ENC_SETP_LT_NPI_MASK) == ENC_SETP_LT_NPI_VALUE;  // SETP_LT_NPI
    h[38] = (w & ENC_C_FMUL_MASK) == ENC_C_FMUL_VALUE;  // C_FMUL
    h[39] = (w & ENC_FNEG_F0_MASK) == ENC_FNEG_F0_VALUE;  // FNEG_F0
    h[40] = (w & ENC_FFMA_F0_MASK) == ENC_FFMA_F0_VALUE;  // FFMA_F0
    h[41] = (w & ENC_FFMA_ACC_F0_MASK) == ENC_FFMA_ACC_F0_VALUE;  // FFMA_ACC_F0
    h[42] = (w & ENC_ST_GLOBAL_MASK) == ENC_ST_GLOBAL_VALUE;  // ST_GLOBAL
    h[43] = (w & ENC_C_BRA_MASK) == ENC_C_BRA_VALUE;  // C_BRA
    h[44] = (w & ENC_PMOV_IMM_MASK) == ENC_PMOV_IMM_VALUE;  // PMOV_IMM
    h[45] = (w & ENC_SHFL_IDX_MASK) == ENC_SHFL_IDX_VALUE;  // SHFL_IDX
    h[46] = (w & ENC_SHFL_IDX_R_MASK) == ENC_SHFL_IDX_R_VALUE;  // SHFL_IDX_R
    h[47] = (w & ENC_SHFL_UP_MASK) == ENC_SHFL_UP_VALUE;  // SHFL_UP
    h[48] = (w & ENC_SHFL_UP_R_MASK) == ENC_SHFL_UP_R_VALUE;  // SHFL_UP_R
    h[49] = (w & ENC_SHFL_DOWN_MASK) == ENC_SHFL_DOWN_VALUE;  // SHFL_DOWN
    h[50] = (w & ENC_SHFL_DOWN_R_MASK) == ENC_SHFL_DOWN_R_VALUE;  // SHFL_DOWN_R
    h[51] = (w & ENC_SHFL_BFLY_MASK) == ENC_SHFL_BFLY_VALUE;  // SHFL_BFLY
    h[52] = (w & ENC_SHFL_BFLY_R_MASK) == ENC_SHFL_BFLY_R_VALUE;  // SHFL_BFLY_R
    h[53] = (w & ENC_VOTE_ANY_MASK) == ENC_VOTE_ANY_VALUE;  // VOTE_ANY
    h[54] = (w & ENC_VOTE_ALL_MASK) == ENC_VOTE_ALL_VALUE;  // VOTE_ALL
    h[55] = (w & ENC_BALLOT_MASK) == ENC_BALLOT_VALUE;  // BALLOT
    h[56] = (w & ENC_UNBALLOT_MASK) == ENC_UNBALLOT_VALUE;  // UNBALLOT
    h[57] = (w & ENC_LD_GLOBAL_SLOT_MASK) == ENC_LD_GLOBAL_SLOT_VALUE;  // LD_GLOBAL_SLOT
    h[58] = (w & ENC_ST_GLOBAL_SLOT_MASK) == ENC_ST_GLOBAL_SLOT_VALUE;  // ST_GLOBAL_SLOT
    h[59] = (w & ENC_LD_PRED_G_MASK) == ENC_LD_PRED_G_VALUE;  // LD_PRED_G
    h[60] = (w & ENC_ST_PRED_G_MASK) == ENC_ST_PRED_G_VALUE;  // ST_PRED_G
    h[61] = (w & ENC_LD_LOCAL_MASK) == ENC_LD_LOCAL_VALUE;  // LD_LOCAL
    h[62] = (w & ENC_ST_LOCAL_MASK) == ENC_ST_LOCAL_VALUE;  // ST_LOCAL
    h[63] = (w & ENC_LD_PRED_LOCAL_MASK) == ENC_LD_PRED_LOCAL_VALUE;  // LD_PRED_LOCAL
    h[64] = (w & ENC_ST_PRED_LOCAL_MASK) == ENC_ST_PRED_LOCAL_VALUE;  // ST_PRED_LOCAL
    h[65] = (w & ENC_C_FENCE_MASK) == ENC_C_FENCE_VALUE;  // C_FENCE
    h[66] = (w & ENC_C_BAR_ARRIVE_MASK) == ENC_C_BAR_ARRIVE_VALUE;  // C_BAR_ARRIVE
    h[67] = (w & ENC_C_BAR_WAIT_MASK) == ENC_C_BAR_WAIT_VALUE;  // C_BAR_WAIT
    h[68] = (w & ENC_ADDI_MASK) == ENC_ADDI_VALUE;  // ADDI
    h[69] = (w & ENC_ANDI_MASK) == ENC_ANDI_VALUE;  // ANDI
    h[70] = (w & ENC_ORI_MASK) == ENC_ORI_VALUE;  // ORI
    h[71] = (w & ENC_MULI_MASK) == ENC_MULI_VALUE;  // MULI
    h[72] = (w & ENC_SHRI_MASK) == ENC_SHRI_VALUE;  // SHRI
    h[73] = (w & ENC_SRAI_MASK) == ENC_SRAI_VALUE;  // SRAI
    h[74] = (w & ENC_C_ANDI_MASK) == ENC_C_ANDI_VALUE;  // C_ANDI
    h[75] = (w & ENC_AND_MASK) == ENC_AND_VALUE;  // AND
    h[76] = (w & ENC_ANDN_MASK) == ENC_ANDN_VALUE;  // ANDN
    h[77] = (w & ENC_OR_MASK) == ENC_OR_VALUE;  // OR
    h[78] = (w & ENC_XOR_MASK) == ENC_XOR_VALUE;  // XOR
    h[79] = (w & ENC_SUB_MASK) == ENC_SUB_VALUE;  // SUB
    h[80] = (w & ENC_MUL_HI_U_MASK) == ENC_MUL_HI_U_VALUE;  // MUL_HI_U
    h[81] = (w & ENC_C_AND_MASK) == ENC_C_AND_VALUE;  // C_AND
    h[82] = (w & ENC_C_ANDN_MASK) == ENC_C_ANDN_VALUE;  // C_ANDN
    h[83] = (w & ENC_C_OR_MASK) == ENC_C_OR_VALUE;  // C_OR
    h[84] = (w & ENC_C_XOR_MASK) == ENC_C_XOR_VALUE;  // C_XOR
    h[85] = (w & ENC_C_SUB_MASK) == ENC_C_SUB_VALUE;  // C_SUB
    h[86] = (w & ENC_C_NEG_MASK) == ENC_C_NEG_VALUE;  // C_NEG
    h[87] = (w & ENC_C_NOT_MASK) == ENC_C_NOT_VALUE;  // C_NOT
    h[88] = (w & ENC_MAD_ACC_MASK) == ENC_MAD_ACC_VALUE;  // MAD_ACC
    h[89] = (w & ENC_CVT_SEXT_MASK) == ENC_CVT_SEXT_VALUE;  // CVT_SEXT
    h[90] = (w & ENC_ADDI_P_MASK) == ENC_ADDI_P_VALUE;  // ADDI_P
    h[91] = (w & ENC_MOV_P_MASK) == ENC_MOV_P_VALUE;  // MOV_P
    h[92] = (w & ENC_SETP_LT_NP_MASK) == ENC_SETP_LT_NP_VALUE;  // SETP_LT_NP
    h[93] = (w & ENC_SETP_NE_NP_MASK) == ENC_SETP_NE_NP_VALUE;  // SETP_NE_NP
    h[94] = (w & ENC_SETP_EQ_NPI_MASK) == ENC_SETP_EQ_NPI_VALUE;  // SETP_EQ_NPI
    h[95] = (w & ENC_SETP_NE_NPI_MASK) == ENC_SETP_NE_NPI_VALUE;  // SETP_NE_NPI
    h[96] = (w & ENC_SETP_LT_U_NPI_MASK) == ENC_SETP_LT_U_NPI_VALUE;  // SETP_LT_U_NPI
    h[97] = (w & ENC_PAND_MASK) == ENC_PAND_VALUE;  // PAND
    h[98] = (w & ENC_BRA_MASK) == ENC_BRA_VALUE;  // BRA
    h[99] = (w & ENC_CALL_MASK) == ENC_CALL_VALUE;  // CALL
    h[100] = (w & ENC_C_RET_MASK) == ENC_C_RET_VALUE;  // C_RET
    h[101] = (w & ENC_C_CHWIDTH_MASK) == ENC_C_CHWIDTH_VALUE;  // C_CHWIDTH
    h[102] = (w & ENC_CHWIDTH_MULTI_MASK) == ENC_CHWIDTH_MULTI_VALUE;  // CHWIDTH_MULTI
    h[103] = (w & ENC_LD_SHARED_MASK) == ENC_LD_SHARED_VALUE;  // LD_SHARED
    h[104] = (w & ENC_ATOM_ADD_G_MASK) == ENC_ATOM_ADD_G_VALUE;  // ATOM_ADD_G
    h[105] = (w & ENC_ATOM_MIN_S_G_MASK) == ENC_ATOM_MIN_S_G_VALUE;  // ATOM_MIN_S_G
    h[106] = (w & ENC_ATOM_MIN_U_G_MASK) == ENC_ATOM_MIN_U_G_VALUE;  // ATOM_MIN_U_G
    h[107] = (w & ENC_ATOM_MAX_S_G_MASK) == ENC_ATOM_MAX_S_G_VALUE;  // ATOM_MAX_S_G
    h[108] = (w & ENC_ATOM_MAX_U_G_MASK) == ENC_ATOM_MAX_U_G_VALUE;  // ATOM_MAX_U_G
    h[109] = (w & ENC_ATOM_AND_G_MASK) == ENC_ATOM_AND_G_VALUE;  // ATOM_AND_G
    h[110] = (w & ENC_ATOM_OR_G_MASK) == ENC_ATOM_OR_G_VALUE;  // ATOM_OR_G
    h[111] = (w & ENC_ATOM_XOR_G_MASK) == ENC_ATOM_XOR_G_VALUE;  // ATOM_XOR_G
    h[112] = (w & ENC_ATOM_EXCH_G_MASK) == ENC_ATOM_EXCH_G_VALUE;  // ATOM_EXCH_G
    h[113] = (w & ENC_ATOM_ADD_S_MASK) == ENC_ATOM_ADD_S_VALUE;  // ATOM_ADD_S
    h[114] = (w & ENC_ATOM_MIN_S_S_MASK) == ENC_ATOM_MIN_S_S_VALUE;  // ATOM_MIN_S_S
    h[115] = (w & ENC_ATOM_MIN_U_S_MASK) == ENC_ATOM_MIN_U_S_VALUE;  // ATOM_MIN_U_S
    h[116] = (w & ENC_ATOM_MAX_S_S_MASK) == ENC_ATOM_MAX_S_S_VALUE;  // ATOM_MAX_S_S
    h[117] = (w & ENC_ATOM_MAX_U_S_MASK) == ENC_ATOM_MAX_U_S_VALUE;  // ATOM_MAX_U_S
    h[118] = (w & ENC_ATOM_AND_S_MASK) == ENC_ATOM_AND_S_VALUE;  // ATOM_AND_S
    h[119] = (w & ENC_ATOM_OR_S_MASK) == ENC_ATOM_OR_S_VALUE;  // ATOM_OR_S
    h[120] = (w & ENC_ATOM_XOR_S_MASK) == ENC_ATOM_XOR_S_VALUE;  // ATOM_XOR_S
    h[121] = (w & ENC_ATOM_EXCH_S_MASK) == ENC_ATOM_EXCH_S_VALUE;  // ATOM_EXCH_S
    h[122] = (w & ENC_ATOM_ADD_F_G_MASK) == ENC_ATOM_ADD_F_G_VALUE;  // ATOM_ADD_F_G
    h[123] = (w & ENC_ATOM_ADD_F_S_MASK) == ENC_ATOM_ADD_F_S_VALUE;  // ATOM_ADD_F_S
    h[124] = (w & ENC_CAS_G_MASK) == ENC_CAS_G_VALUE;  // CAS_G
    h[125] = (w & ENC_CAS_S_MASK) == ENC_CAS_S_VALUE;  // CAS_S
    h[126] = (w & ENC_ST_SHARED_MASK) == ENC_ST_SHARED_VALUE;  // ST_SHARED
    h[127] = (w & ENC_LD_SHARED_IDX_MASK) == ENC_LD_SHARED_IDX_VALUE;  // LD_SHARED_IDX
    h[128] = (w & ENC_ST_SHARED_IDX_MASK) == ENC_ST_SHARED_IDX_VALUE;  // ST_SHARED_IDX
    h[129] = (w & ENC_C_LD_GLOBAL_MASK) == ENC_C_LD_GLOBAL_VALUE;  // C_LD_GLOBAL
    h[130] = (w & ENC_C_ST_GLOBAL_MASK) == ENC_C_ST_GLOBAL_VALUE;  // C_ST_GLOBAL
    h[131] = (w & ENC_C_ORI_MASK) == ENC_C_ORI_VALUE;  // C_ORI
    h[132] = (w & ENC_SUB_P_MASK) == ENC_SUB_P_VALUE;  // SUB_P
    h[133] = (w & ENC_MUL_HI_U_P_MASK) == ENC_MUL_HI_U_P_VALUE;  // MUL_HI_U_P
    h[134] = (w & ENC_OR_P_MASK) == ENC_OR_P_VALUE;  // OR_P
    h[135] = (w & ENC_SHLI_P_MASK) == ENC_SHLI_P_VALUE;  // SHLI_P
    h[136] = (w & ENC_SHRI_P_MASK) == ENC_SHRI_P_VALUE;  // SHRI_P
    h[137] = (w & ENC_C_FADD_MASK) == ENC_C_FADD_VALUE;  // C_FADD
    h[138] = (w & ENC_FSUB_MASK) == ENC_FSUB_VALUE;  // FSUB
    h[139] = (w & ENC_CVT_F32_S32_P_MASK) == ENC_CVT_F32_S32_P_VALUE;  // CVT_F32_S32_P
    h[140] = (w & ENC_RCP_U32_MASK) == ENC_RCP_U32_VALUE;  // RCP_U32
    h[141] = (w & ENC_RSQRT_F32_MASK) == ENC_RSQRT_F32_VALUE;  // RSQRT_F32
    h[142] = (w & ENC_RCP_F32_P_MASK) == ENC_RCP_F32_P_VALUE;  // RCP_F32_P
    h[143] = (w & ENC_PXOR_MASK) == ENC_PXOR_VALUE;  // PXOR
    h[144] = (w & ENC_C_RECONV_MASK) == ENC_C_RECONV_VALUE;  // C_RECONV
    h[145] = (w & ENC_PMOV_MASK) == ENC_PMOV_VALUE;  // PMOV
    h[146] = (w & ENC_NANOWAIT_MASK) == ENC_NANOWAIT_VALUE;  // NANOWAIT
    h[147] = (w & ENC_MONITOR_MASK) == ENC_MONITOR_VALUE;  // MONITOR
    h[148] = (w & ENC_MWAIT_MASK) == ENC_MWAIT_VALUE;  // MWAIT
    h[149] = (w & ENC_SRD_SEL4_MASK) == ENC_SRD_SEL4_VALUE;  // SRD
    h[150] = (w & ENC_SRD_SEL5_MASK) == ENC_SRD_SEL5_VALUE;  // SRD
    h[151] = (w & ENC_SRD_SEL6_MASK) == ENC_SRD_SEL6_VALUE;  // SRD
    h[152] = (w & ENC_SRD_SEL7_MASK) == ENC_SRD_SEL7_VALUE;  // SRD
    h[153] = (w & ENC_BAR_INIT_MASK) == ENC_BAR_INIT_VALUE;  // BAR_INIT
    h[154] = (w & ENC_BAR_WAIT_PHASE_MASK) == ENC_BAR_WAIT_PHASE_VALUE;  // BAR_WAIT_PHASE
    h[155] = (w & ENC_SHL_MASK) == ENC_SHL_VALUE;  // SHL
    h[156] = (w & ENC_SHR_MASK) == ENC_SHR_VALUE;  // SHR
    h[157] = (w & ENC_SRA_MASK) == ENC_SRA_VALUE;  // SRA
    h[158] = (w & ENC_C_SHL_MASK) == ENC_C_SHL_VALUE;  // C_SHL
    h[159] = (w & ENC_C_SHR_MASK) == ENC_C_SHR_VALUE;  // C_SHR
    h[160] = (w & ENC_C_SRAI_MASK) == ENC_C_SRAI_VALUE;  // C_SRAI
    h[161] = (w & ENC_SRAI_P_MASK) == ENC_SRAI_P_VALUE;  // SRAI_P
    h[162] = (w & ENC_XORI_MASK) == ENC_XORI_VALUE;  // XORI
    h[163] = (w & ENC_SETP_LE_NP_MASK) == ENC_SETP_LE_NP_VALUE;  // SETP_LE_NP
    h[164] = (w & ENC_SETP_LE_F_NP_MASK) == ENC_SETP_LE_F_NP_VALUE;  // SETP_LE_F_NP
    h[165] = (w & ENC_SETP_LT_F_NP_MASK) == ENC_SETP_LT_F_NP_VALUE;  // SETP_LT_F_NP
    h[166] = (w & ENC_SETP_EQ_F_NPI_MASK) == ENC_SETP_EQ_F_NPI_VALUE;  // SETP_EQ_F_NPI
    h[167] = (w & ENC_SETP_LT_F_NPI_MASK) == ENC_SETP_LT_F_NPI_VALUE;  // SETP_LT_F_NPI
    h[168] = (w & ENC_CVT_F32_S32_MASK) == ENC_CVT_F32_S32_VALUE;  // CVT_F32_S32
    h[169] = (w & ENC_CVT_F32_U32_MASK) == ENC_CVT_F32_U32_VALUE;  // CVT_F32_U32
    h[170] = (w & ENC_FABS_F0_MASK) == ENC_FABS_F0_VALUE;  // FABS_F0
    h[171] = (w & ENC_RCP_F32_MASK) == ENC_RCP_F32_VALUE;  // RCP_F32
    h[172] = (w & ENC_C_FMAX_MASK) == ENC_C_FMAX_VALUE;  // C_FMAX
    h[173] = (w & ENC_C_FMIN_MASK) == ENC_C_FMIN_VALUE;  // C_FMIN
    h[174] = (w & ENC_FMUL_MASK) == ENC_FMUL_VALUE;  // FMUL
    h[175] = (w & ENC_FMAX_MASK) == ENC_FMAX_VALUE;  // FMAX
    rok[0] = 1'b1;
    rok[1] = 1'b1;
    rok[2] = 1'b1;
    rok[3] = 1'b1;
    rok[4] = 1'b1;
    rok[5] = 1'b1;
    rok[6] = 1'b1;
    rok[7] = 1'b1;
    rok[8] = 1'b1;
    rok[9] = 1'b1;
    rok[10] = 1'b1;
    rok[11] = 1'b1;
    rok[12] = 1'b1;
    rok[13] = 1'b1;
    rok[14] = 1'b1;
    rok[15] = 1'b1;
    rok[16] = 1'b1;
    rok[17] = 1'b1;
    rok[18] = 1'b1;
    rok[19] = 1'b1;
    rok[20] = 1'b1;
    rok[21] = 1'b1;
    rok[22] = 1'b1;
    rok[23] = 1'b1;
    rok[24] = 1'b1;
    rok[25] = 1'b1;
    rok[26] = 1'b1;
    rok[27] = 1'b1;
    rok[28] = 1'b1;
    rok[29] = 1'b1;
    rok[30] = 1'b1;
    rok[31] = 1'b1;
    rok[32] = 1'b1;
    rok[33] = 1'b1;
    rok[34] = 1'b1;
    rok[35] = 1'b1;
    rok[36] = 1'b1;
    rok[37] = 1'b1;
    rok[38] = 1'b1;
    rok[39] = 1'b1;
    rok[40] = 1'b1;
    rok[41] = 1'b1;
    rok[42] = 1'b1;
    rok[43] = 1'b1;
    rok[44] = 1'b1;
    rok[45] = 1'b1;
    rok[46] = 1'b1;
    rok[47] = 1'b1;
    rok[48] = 1'b1;
    rok[49] = 1'b1;
    rok[50] = 1'b1;
    rok[51] = 1'b1;
    rok[52] = 1'b1;
    rok[53] = 1'b1;
    rok[54] = 1'b1;
    rok[55] = 1'b1;
    rok[56] = 1'b1;
    rok[57] = 1'b1;
    rok[58] = 1'b1;
    rok[59] = 1'b1;
    rok[60] = 1'b1;
    rok[61] = 1'b1;
    rok[62] = 1'b1;
    rok[63] = 1'b1;
    rok[64] = 1'b1;
    rok[65] = (({w[10], w[9], w[8]} <= 3'd2));
    rok[66] = (({w[13], w[12], w[11], w[10], w[9], w[8]} <= 6'd15));
    rok[67] = (({w[13], w[12], w[11], w[10], w[9], w[8]} <= 6'd15)) && (({w[15], w[14]} <= 2'd0));
    rok[68] = 1'b1;
    rok[69] = 1'b1;
    rok[70] = 1'b1;
    rok[71] = 1'b1;
    rok[72] = 1'b1;
    rok[73] = 1'b1;
    rok[74] = 1'b1;
    rok[75] = 1'b1;
    rok[76] = 1'b1;
    rok[77] = 1'b1;
    rok[78] = 1'b1;
    rok[79] = 1'b1;
    rok[80] = 1'b1;
    rok[81] = 1'b1;
    rok[82] = 1'b1;
    rok[83] = 1'b1;
    rok[84] = 1'b1;
    rok[85] = 1'b1;
    rok[86] = 1'b1;
    rok[87] = 1'b1;
    rok[88] = 1'b1;
    rok[89] = 1'b1;
    rok[90] = 1'b1;
    rok[91] = 1'b1;
    rok[92] = 1'b1;
    rok[93] = 1'b1;
    rok[94] = 1'b1;
    rok[95] = 1'b1;
    rok[96] = 1'b1;
    rok[97] = 1'b1;
    rok[98] = 1'b1;
    rok[99] = 1'b1;
    rok[100] = 1'b1;
    rok[101] = 1'b1;
    rok[102] = 1'b1;
    rok[103] = 1'b1;
    rok[104] = 1'b1;
    rok[105] = 1'b1;
    rok[106] = 1'b1;
    rok[107] = 1'b1;
    rok[108] = 1'b1;
    rok[109] = 1'b1;
    rok[110] = 1'b1;
    rok[111] = 1'b1;
    rok[112] = 1'b1;
    rok[113] = 1'b1;
    rok[114] = 1'b1;
    rok[115] = 1'b1;
    rok[116] = 1'b1;
    rok[117] = 1'b1;
    rok[118] = 1'b1;
    rok[119] = 1'b1;
    rok[120] = 1'b1;
    rok[121] = 1'b1;
    rok[122] = 1'b1;
    rok[123] = 1'b1;
    rok[124] = 1'b1;
    rok[125] = 1'b1;
    rok[126] = 1'b1;
    rok[127] = 1'b1;
    rok[128] = 1'b1;
    rok[129] = 1'b1;
    rok[130] = 1'b1;
    rok[131] = 1'b1;
    rok[132] = 1'b1;
    rok[133] = 1'b1;
    rok[134] = 1'b1;
    rok[135] = 1'b1;
    rok[136] = 1'b1;
    rok[137] = 1'b1;
    rok[138] = 1'b1;
    rok[139] = 1'b1;
    rok[140] = 1'b1;
    rok[141] = 1'b1;
    rok[142] = 1'b1;
    rok[143] = 1'b1;
    rok[144] = 1'b1;
    rok[145] = 1'b1;
    rok[146] = 1'b1;
    rok[147] = 1'b1;
    rok[148] = 1'b1;
    rok[149] = 1'b1;
    rok[150] = 1'b1;
    rok[151] = 1'b1;
    rok[152] = 1'b1;
    rok[153] = 1'b1;
    rok[154] = 1'b1;
    rok[155] = 1'b1;
    rok[156] = 1'b1;
    rok[157] = 1'b1;
    rok[158] = 1'b1;
    rok[159] = 1'b1;
    rok[160] = 1'b1;
    rok[161] = 1'b1;
    rok[162] = 1'b1;
    rok[163] = 1'b1;
    rok[164] = 1'b1;
    rok[165] = 1'b1;
    rok[166] = 1'b1;
    rok[167] = 1'b1;
    rok[168] = 1'b1;
    rok[169] = 1'b1;
    rok[170] = 1'b1;
    rok[171] = 1'b1;
    rok[172] = 1'b1;
    rok[173] = 1'b1;
    rok[174] = 1'b1;
    rok[175] = 1'b1;
    d.hit = |h;
    d.hit_multi = (h & (h - 1'b1)) != '0;
    d.range_ok = &(rok | ~h);
    d.legal = d.hit && d.range_ok;
    // POR
    t_opcode[0] = ({W_OPCODE{h[0]}} & OP_POR);
    t_format[0] = ({W_FMT{h[0]}} & FMT_KPLOG);
    t_bytes[0] = ({3{h[0]}} & 3'd2);
    t_attr[0] = ({W_ATTR{h[0]}} & {4'h5, 3'h0, 1'h0, 1'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h15200, 3'h1});
    t_info[0] = ({W_INFO{h[0]}} & 46'h3ffffffffc00);
    t_pdst_v[0] = h[0];
    t_pdst[0] = ({W_PDST{h[0]}} & {w[9], w[8]});
    t_qual0[0] = ({W_QUAL{h[0]}} & {1'b0, w[12], w[11], w[10]});
    t_qual1[0] = ({W_QUAL{h[0]}} & {1'b0, w[15], w[14], w[13]});
    t_qual_n[0] = ({2{h[0]}} & 2'd2);
    t_f_pd[0] = ({W_F_PD{h[0]}} & {w[9], w[8]});
    t_f_ps0[0] = ({W_F_PS0{h[0]}} & {w[12], w[11], w[10]});
    t_f_ps1[0] = ({W_F_PS1{h[0]}} & {w[15], w[14], w[13]});
    // MOVI48
    t_opcode[1] = ({W_OPCODE{h[1]}} & OP_MOVI48);
    t_format[1] = ({W_FMT{h[1]}} & FMT_F48);
    t_bytes[1] = ({3{h[1]}} & 3'd6);
    t_attr[1] = ({W_ATTR{h[1]}} & {4'h6, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h1400, 3'h0});
    t_info[1] = ({W_INFO{h[1]}} & 46'h3ffffc03fc00);
    t_gdst_v[0] = h[1];
    t_gdst[0] = ({W_GDST{h[1]}} & {w[14], w[13], w[12], w[11]});
    t_imm0[0] = ({W_DIMM{h[1]}} & {w[47], w[46], w[45], w[44], w[43], w[42], w[41], w[40], w[39], w[38], w[37], w[36], w[35], w[34], w[33], w[32], w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    t_imm_n[0] = ({2{h[1]}} & 2'd1);
    t_f_rd[0] = ({W_F_RD{h[1]}} & {w[14], w[13], w[12], w[11]});
    t_f_imm[0] = ({W_F_IMM{h[1]}} & {w[47], w[46], w[45], w[44], w[43], w[42], w[41], w[40], w[39], w[38], w[37], w[36], w[35], w[34], w[33], w[32], w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    // SRD
    t_opcode[2] = ({W_OPCODE{h[2]}} & OP_SRD_SEL0);
    t_format[2] = ({W_FMT{h[2]}} & FMT_KSRD);
    t_bytes[2] = ({3{h[2]}} & 3'd2);
    t_attr[2] = ({W_ATTR{h[2]}} & {4'h0, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h2});
    t_info[2] = ({W_INFO{h[2]}} & 46'h3ffffc003e00);
    t_gdst_v[1] = h[2];
    t_gdst[1] = ({W_GDST{h[2]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[1] = ({W_DIMM{h[2]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_imm_n[1] = ({2{h[2]}} & 2'd1);
    t_f_rd[1] = ({W_F_RD{h[2]}} & {w[11], w[10], w[9], w[8]});
    t_f_sel[0] = ({W_F_SEL{h[2]}} & {w[15], w[14], w[13], w[12]});
    // LD_GLOBAL
    t_opcode[3] = ({W_OPCODE{h[3]}} & OP_LD_GLOBAL);
    t_format[3] = ({W_FMT{h[3]}} & FMT_D);
    t_bytes[3] = ({3{h[3]}} & 3'd4);
    t_attr[3] = ({W_ATTR{h[3]}} & {4'h1, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[3] = ({W_INFO{h[3]}} & 46'h3fc3ffffc00);
    t_gdst_v[2] = h[3];
    t_gdst[2] = ({W_GDST{h[3]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[0] = ({W_GIN{h[3]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[2] = ({W_DIMM{h[3]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[0] = ({3{h[3]}} & 3'd1);
    t_imm_n[2] = ({2{h[3]}} & 2'd1);
    t_f_rdata[0] = ({W_F_RDATA{h[3]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[0] = ({W_F_RBASE{h[3]}} & {w[18], w[17], w[16], w[15]});
    t_f_off[0] = ({W_F_OFF{h[3]}} & {8'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // MADLO
    t_opcode[4] = ({W_OPCODE{h[4]}} & OP_MADLO);
    t_format[4] = ({W_FMT{h[4]}} & FMT_A);
    t_bytes[4] = ({3{h[4]}} & 3'd4);
    t_attr[4] = ({W_ATTR{h[4]}} & {4'h0, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[4] = ({W_INFO{h[4]}} & 46'h3ffffffffc00);
    t_gdst_v[3] = h[4];
    t_gdst[3] = ({W_GDST{h[4]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[1] = ({W_GIN{h[4]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[0] = ({W_GIN{h[4]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[0] = ({W_GIN{h[4]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[1] = ({3{h[4]}} & 3'd3);
    t_f_rd[2] = ({W_F_RD{h[4]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[0] = ({W_F_RS0{h[4]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[0] = ({W_F_RS1{h[4]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[0] = ({W_F_RS2{h[4]}} & {w[26], w[25], w[24], w[23]});
    // SETP_LT
    t_opcode[5] = ({W_OPCODE{h[5]}} & OP_SETP_LT);
    t_format[5] = ({W_FMT{h[5]}} & FMT_C);
    t_bytes[5] = ({3{h[5]}} & 3'd4);
    t_attr[5] = ({W_ATTR{h[5]}} & {4'h0, 3'h2, 1'h0, 1'h1, 1'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[5] = ({W_INFO{h[5]}} & 46'h3ffffffffc00);
    t_pdst_v[1] = h[5];
    t_pdst[1] = ({W_PDST{h[5]}} & {w[31], w[30]});
    t_gdst_v[4] = h[5];
    t_gdst[4] = ({W_GDST{h[5]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[1] = ({W_QUAL{h[5]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[2] = ({W_GIN{h[5]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[1] = ({W_GIN{h[5]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[2] = ({3{h[5]}} & 3'd2);
    t_qual_n[1] = ({2{h[5]}} & 2'd1);
    t_f_rd[3] = ({W_F_RD{h[5]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[1] = ({W_F_RS0{h[5]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[1] = ({W_F_RS1{h[5]}} & {w[22], w[21], w[20], w[19]});
    t_f_pq[0] = ({W_F_PQ{h[5]}} & {w[29], w[28], w[27]});
    t_f_pd[1] = ({W_F_PD{h[5]}} & {w[31], w[30]});
    // BRA_PRED
    t_opcode[6] = ({W_OPCODE{h[6]}} & OP_BRA_PRED);
    t_format[6] = ({W_FMT{h[6]}} & FMT_EBRAP);
    t_bytes[6] = ({3{h[6]}} & 3'd4);
    t_attr[6] = ({W_ATTR{h[6]}} & {4'h3, 3'h0, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h1, 22'h1040, 3'h0});
    t_info[6] = ({W_INFO{h[6]}} & 46'h3ffffffffc00);
    t_qual0[2] = ({W_QUAL{h[6]}} & {1'b0, w[29], w[28], w[27]});
    t_imm0[3] = ({W_DIMM{h[6]}} & {{15{w[31]}}, {w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15], w[14], w[13], w[12], w[11]}});
    t_qual_n[2] = ({2{h[6]}} & 2'd1);
    t_imm_n[3] = ({2{h[6]}} & 2'd1);
    t_f_off[1] = ({W_F_OFF{h[6]}} & {3'b0, w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15], w[14], w[13], w[12], w[11]});
    t_f_pq[1] = ({W_F_PQ{h[6]}} & {w[29], w[28], w[27]});
    // LD_GLOBAL_IDX
    t_opcode[7] = ({W_OPCODE{h[7]}} & OP_LD_GLOBAL_IDX);
    t_format[7] = ({W_FMT{h[7]}} & FMT_DIDX);
    t_bytes[7] = ({3{h[7]}} & 3'd4);
    t_attr[7] = ({W_ATTR{h[7]}} & {4'h1, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[7] = ({W_INFO{h[7]}} & 46'h7c43fffc00);
    t_gdst_v[5] = h[7];
    t_gdst[5] = ({W_GDST{h[7]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[3] = ({W_GIN{h[7]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[2] = ({W_GIN{h[7]}} & {w[22], w[21], w[20], w[19]});
    t_imm0[4] = ({W_DIMM{h[7]}} & {32'b0, w[23]});
    t_imm1[0] = ({W_DIMM{h[7]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[3] = ({3{h[7]}} & 3'd2);
    t_imm_n[4] = ({2{h[7]}} & 2'd2);
    t_f_rdata[1] = ({W_F_RDATA{h[7]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[1] = ({W_F_RBASE{h[7]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[0] = ({W_F_RINDEX{h[7]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[0] = ({W_F_SCALE{h[7]}} & w[23]);
    t_f_disp[0] = ({W_F_DISP{h[7]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // C_ADD
    t_opcode[8] = ({W_OPCODE{h[8]}} & OP_C_ADD);
    t_format[8] = ({W_FMT{h[8]}} & FMT_KRR);
    t_bytes[8] = ({3{h[8]}} & 3'd2);
    t_attr[8] = ({W_ATTR{h[8]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[8] = ({W_INFO{h[8]}} & 46'h3ffffffffc00);
    t_gdst_v[6] = h[8];
    t_gdst[6] = ({W_GDST{h[8]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[4] = ({W_GIN{h[8]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[3] = ({W_GIN{h[8]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[4] = ({3{h[8]}} & 3'd2);
    t_f_rd[4] = ({W_F_RD{h[8]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[0] = ({W_F_RS{h[8]}} & {w[15], w[14], w[13], w[12]});
    // ADD_P
    t_opcode[9] = ({W_OPCODE{h[9]}} & OP_ADD_P);
    t_format[9] = ({W_FMT{h[9]}} & FMT_AP);
    t_bytes[9] = ({3{h[9]}} & 3'd4);
    t_attr[9] = ({W_ATTR{h[9]}} & {4'h0, 3'h2, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[9] = ({W_INFO{h[9]}} & 46'h3ffffffffc00);
    t_gdst_v[7] = h[9];
    t_gdst[7] = ({W_GDST{h[9]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[3] = ({W_QUAL{h[9]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[5] = ({W_GIN{h[9]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[4] = ({W_GIN{h[9]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[1] = ({W_GIN{h[9]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[5] = ({3{h[9]}} & 3'd3);
    t_qual_n[3] = ({2{h[9]}} & 2'd1);
    t_f_rd[5] = ({W_F_RD{h[9]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[2] = ({W_F_RS0{h[9]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[2] = ({W_F_RS1{h[9]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[1] = ({W_F_RS2{h[9]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[2] = ({W_F_PQ{h[9]}} & {w[29], w[28], w[27]});
    // ST_GLOBAL_IDX
    t_opcode[10] = ({W_OPCODE{h[10]}} & OP_ST_GLOBAL_IDX);
    t_format[10] = ({W_FMT{h[10]}} & FMT_DIDX);
    t_bytes[10] = ({3{h[10]}} & 3'd4);
    t_attr[10] = ({W_ATTR{h[10]}} & {4'h2, 3'h3, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha083, 3'h0});
    t_info[10] = ({W_INFO{h[10]}} & 46'h48043fffc00);
    t_gin0[6] = ({W_GIN{h[10]}} & {w[14], w[13], w[12], w[11]});
    t_gin1[5] = ({W_GIN{h[10]}} & {w[18], w[17], w[16], w[15]});
    t_gin2[2] = ({W_GIN{h[10]}} & {w[22], w[21], w[20], w[19]});
    t_imm0[5] = ({W_DIMM{h[10]}} & {32'b0, w[23]});
    t_imm1[1] = ({W_DIMM{h[10]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[6] = ({3{h[10]}} & 3'd3);
    t_imm_n[5] = ({2{h[10]}} & 2'd2);
    t_f_rdata[2] = ({W_F_RDATA{h[10]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[2] = ({W_F_RBASE{h[10]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[1] = ({W_F_RINDEX{h[10]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[1] = ({W_F_SCALE{h[10]}} & w[23]);
    t_f_disp[1] = ({W_F_DISP{h[10]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // SZ_GLOBAL_LD_U8
    t_opcode[11] = ({W_OPCODE{h[11]}} & OP_SZ_GLOBAL_LD_U8);
    t_format[11] = ({W_FMT{h[11]}} & FMT_DIDX);
    t_bytes[11] = ({3{h[11]}} & 3'd4);
    t_attr[11] = ({W_ATTR{h[11]}} & {4'h1, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[11] = ({W_INFO{h[11]}} & 46'h7c43fffc08);
    t_gdst_v[8] = h[11];
    t_gdst[8] = ({W_GDST{h[11]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[7] = ({W_GIN{h[11]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[6] = ({W_GIN{h[11]}} & {w[22], w[21], w[20], w[19]});
    t_imm0[6] = ({W_DIMM{h[11]}} & {32'b0, w[23]});
    t_imm1[2] = ({W_DIMM{h[11]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[7] = ({3{h[11]}} & 3'd2);
    t_imm_n[6] = ({2{h[11]}} & 2'd2);
    t_f_rdata[3] = ({W_F_RDATA{h[11]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[3] = ({W_F_RBASE{h[11]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[2] = ({W_F_RINDEX{h[11]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[2] = ({W_F_SCALE{h[11]}} & w[23]);
    t_f_disp[2] = ({W_F_DISP{h[11]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // SZ_GLOBAL_LD_S8
    t_opcode[12] = ({W_OPCODE{h[12]}} & OP_SZ_GLOBAL_LD_S8);
    t_format[12] = ({W_FMT{h[12]}} & FMT_DIDX);
    t_bytes[12] = ({3{h[12]}} & 3'd4);
    t_attr[12] = ({W_ATTR{h[12]}} & {4'h1, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[12] = ({W_INFO{h[12]}} & 46'h7c43fffc0c);
    t_gdst_v[9] = h[12];
    t_gdst[9] = ({W_GDST{h[12]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[8] = ({W_GIN{h[12]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[7] = ({W_GIN{h[12]}} & {w[22], w[21], w[20], w[19]});
    t_imm0[7] = ({W_DIMM{h[12]}} & {32'b0, w[23]});
    t_imm1[3] = ({W_DIMM{h[12]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[8] = ({3{h[12]}} & 3'd2);
    t_imm_n[7] = ({2{h[12]}} & 2'd2);
    t_f_rdata[4] = ({W_F_RDATA{h[12]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[4] = ({W_F_RBASE{h[12]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[3] = ({W_F_RINDEX{h[12]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[3] = ({W_F_SCALE{h[12]}} & w[23]);
    t_f_disp[3] = ({W_F_DISP{h[12]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // SZ_GLOBAL_LD_U16
    t_opcode[13] = ({W_OPCODE{h[13]}} & OP_SZ_GLOBAL_LD_U16);
    t_format[13] = ({W_FMT{h[13]}} & FMT_DIDX);
    t_bytes[13] = ({3{h[13]}} & 3'd4);
    t_attr[13] = ({W_ATTR{h[13]}} & {4'h1, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[13] = ({W_INFO{h[13]}} & 46'h7c43fffc10);
    t_gdst_v[10] = h[13];
    t_gdst[10] = ({W_GDST{h[13]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[9] = ({W_GIN{h[13]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[8] = ({W_GIN{h[13]}} & {w[22], w[21], w[20], w[19]});
    t_imm0[8] = ({W_DIMM{h[13]}} & {32'b0, w[23]});
    t_imm1[4] = ({W_DIMM{h[13]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[9] = ({3{h[13]}} & 3'd2);
    t_imm_n[8] = ({2{h[13]}} & 2'd2);
    t_f_rdata[5] = ({W_F_RDATA{h[13]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[5] = ({W_F_RBASE{h[13]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[4] = ({W_F_RINDEX{h[13]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[4] = ({W_F_SCALE{h[13]}} & w[23]);
    t_f_disp[4] = ({W_F_DISP{h[13]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // SZ_GLOBAL_LD_S16
    t_opcode[14] = ({W_OPCODE{h[14]}} & OP_SZ_GLOBAL_LD_S16);
    t_format[14] = ({W_FMT{h[14]}} & FMT_DIDX);
    t_bytes[14] = ({3{h[14]}} & 3'd4);
    t_attr[14] = ({W_ATTR{h[14]}} & {4'h1, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[14] = ({W_INFO{h[14]}} & 46'h7c43fffc14);
    t_gdst_v[11] = h[14];
    t_gdst[11] = ({W_GDST{h[14]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[10] = ({W_GIN{h[14]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[9] = ({W_GIN{h[14]}} & {w[22], w[21], w[20], w[19]});
    t_imm0[9] = ({W_DIMM{h[14]}} & {32'b0, w[23]});
    t_imm1[5] = ({W_DIMM{h[14]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[10] = ({3{h[14]}} & 3'd2);
    t_imm_n[9] = ({2{h[14]}} & 2'd2);
    t_f_rdata[6] = ({W_F_RDATA{h[14]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[6] = ({W_F_RBASE{h[14]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[5] = ({W_F_RINDEX{h[14]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[5] = ({W_F_SCALE{h[14]}} & w[23]);
    t_f_disp[5] = ({W_F_DISP{h[14]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // SZ_GLOBAL_ST_8
    t_opcode[15] = ({W_OPCODE{h[15]}} & OP_SZ_GLOBAL_ST_8);
    t_format[15] = ({W_FMT{h[15]}} & FMT_DIDX);
    t_bytes[15] = ({3{h[15]}} & 3'd4);
    t_attr[15] = ({W_ATTR{h[15]}} & {4'h2, 3'h3, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha083, 3'h0});
    t_info[15] = ({W_INFO{h[15]}} & 46'h48043fffc08);
    t_gin0[11] = ({W_GIN{h[15]}} & {w[14], w[13], w[12], w[11]});
    t_gin1[10] = ({W_GIN{h[15]}} & {w[18], w[17], w[16], w[15]});
    t_gin2[3] = ({W_GIN{h[15]}} & {w[22], w[21], w[20], w[19]});
    t_imm0[10] = ({W_DIMM{h[15]}} & {32'b0, w[23]});
    t_imm1[6] = ({W_DIMM{h[15]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[11] = ({3{h[15]}} & 3'd3);
    t_imm_n[10] = ({2{h[15]}} & 2'd2);
    t_f_rdata[7] = ({W_F_RDATA{h[15]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[7] = ({W_F_RBASE{h[15]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[6] = ({W_F_RINDEX{h[15]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[6] = ({W_F_SCALE{h[15]}} & w[23]);
    t_f_disp[6] = ({W_F_DISP{h[15]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // SZ_GLOBAL_ST_16
    t_opcode[16] = ({W_OPCODE{h[16]}} & OP_SZ_GLOBAL_ST_16);
    t_format[16] = ({W_FMT{h[16]}} & FMT_DIDX);
    t_bytes[16] = ({3{h[16]}} & 3'd4);
    t_attr[16] = ({W_ATTR{h[16]}} & {4'h2, 3'h3, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha083, 3'h0});
    t_info[16] = ({W_INFO{h[16]}} & 46'h48043fffc10);
    t_gin0[12] = ({W_GIN{h[16]}} & {w[14], w[13], w[12], w[11]});
    t_gin1[11] = ({W_GIN{h[16]}} & {w[18], w[17], w[16], w[15]});
    t_gin2[4] = ({W_GIN{h[16]}} & {w[22], w[21], w[20], w[19]});
    t_imm0[11] = ({W_DIMM{h[16]}} & {32'b0, w[23]});
    t_imm1[7] = ({W_DIMM{h[16]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[12] = ({3{h[16]}} & 3'd3);
    t_imm_n[11] = ({2{h[16]}} & 2'd2);
    t_f_rdata[8] = ({W_F_RDATA{h[16]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[8] = ({W_F_RBASE{h[16]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[7] = ({W_F_RINDEX{h[16]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[7] = ({W_F_SCALE{h[16]}} & w[23]);
    t_f_disp[7] = ({W_F_DISP{h[16]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // C_EXIT
    t_opcode[17] = ({W_OPCODE{h[17]}} & OP_C_EXIT);
    t_format[17] = ({W_FMT{h[17]}} & FMT_KRAW);
    t_bytes[17] = ({3{h[17]}} & 3'd2);
    t_attr[17] = ({W_ATTR{h[17]}} & {4'h4, 3'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h6, 22'h1018, 3'h0});
    t_info[17] = ({W_INFO{h[17]}} & 46'h3ffffffffc00);
    t_imm0[12] = ({W_DIMM{h[17]}} & {25'b0, w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    t_imm_n[12] = ({2{h[17]}} & 2'd1);
    t_f_payload[0] = ({W_F_PAYLOAD{h[17]}} & {w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    // MOVI
    t_opcode[18] = ({W_OPCODE{h[18]}} & OP_MOVI);
    t_format[18] = ({W_FMT{h[18]}} & FMT_F);
    t_bytes[18] = ({3{h[18]}} & 3'd4);
    t_attr[18] = ({W_ATTR{h[18]}} & {4'h6, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h1400, 3'h0});
    t_info[18] = ({W_INFO{h[18]}} & 46'h3ffffc03fc00);
    t_gdst_v[12] = h[18];
    t_gdst[12] = ({W_GDST{h[18]}} & {w[14], w[13], w[12], w[11]});
    t_imm0[13] = ({W_DIMM{h[18]}} & {16'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    t_imm_n[13] = ({2{h[18]}} & 2'd1);
    t_f_rd[6] = ({W_F_RD{h[18]}} & {w[14], w[13], w[12], w[11]});
    t_f_imm[1] = ({W_F_IMM{h[18]}} & {16'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    // SEL
    t_opcode[19] = ({W_OPCODE{h[19]}} & OP_SEL);
    t_format[19] = ({W_FMT{h[19]}} & FMT_AP);
    t_bytes[19] = ({3{h[19]}} & 3'd4);
    t_attr[19] = ({W_ATTR{h[19]}} & {4'h0, 3'h2, 1'h1, 1'h1, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[19] = ({W_INFO{h[19]}} & 46'h3ffffffffc00);
    t_gdst_v[13] = h[19];
    t_gdst[13] = ({W_GDST{h[19]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[4] = ({W_QUAL{h[19]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[13] = ({W_GIN{h[19]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[12] = ({W_GIN{h[19]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[5] = ({W_GIN{h[19]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[13] = ({3{h[19]}} & 3'd3);
    t_qual_n[4] = ({2{h[19]}} & 2'd1);
    t_f_rd[7] = ({W_F_RD{h[19]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[3] = ({W_F_RS0{h[19]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[3] = ({W_F_RS1{h[19]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[2] = ({W_F_RS2{h[19]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[3] = ({W_F_PQ{h[19]}} & {w[29], w[28], w[27]});
    // SRD
    t_opcode[20] = ({W_OPCODE{h[20]}} & OP_SRD_SEL1);
    t_format[20] = ({W_FMT{h[20]}} & FMT_KSRD);
    t_bytes[20] = ({3{h[20]}} & 3'd2);
    t_attr[20] = ({W_ATTR{h[20]}} & {4'h0, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h3});
    t_info[20] = ({W_INFO{h[20]}} & 46'h3ffffc007c00);
    t_gdst_v[14] = h[20];
    t_gdst[14] = ({W_GDST{h[20]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[14] = ({W_DIMM{h[20]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_imm_n[14] = ({2{h[20]}} & 2'd1);
    t_f_rd[8] = ({W_F_RD{h[20]}} & {w[11], w[10], w[9], w[8]});
    t_f_sel[1] = ({W_F_SEL{h[20]}} & {w[15], w[14], w[13], w[12]});
    // SRD
    t_opcode[21] = ({W_OPCODE{h[21]}} & OP_SRD_SEL2);
    t_format[21] = ({W_FMT{h[21]}} & FMT_KSRD);
    t_bytes[21] = ({3{h[21]}} & 3'd2);
    t_attr[21] = ({W_ATTR{h[21]}} & {4'h0, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h4});
    t_info[21] = ({W_INFO{h[21]}} & 46'h3ffffc00be00);
    t_gdst_v[15] = h[21];
    t_gdst[15] = ({W_GDST{h[21]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[15] = ({W_DIMM{h[21]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_imm_n[15] = ({2{h[21]}} & 2'd1);
    t_f_rd[9] = ({W_F_RD{h[21]}} & {w[11], w[10], w[9], w[8]});
    t_f_sel[2] = ({W_F_SEL{h[21]}} & {w[15], w[14], w[13], w[12]});
    // SRD
    t_opcode[22] = ({W_OPCODE{h[22]}} & OP_SRD_SEL3);
    t_format[22] = ({W_FMT{h[22]}} & FMT_KSRD);
    t_bytes[22] = ({3{h[22]}} & 3'd2);
    t_attr[22] = ({W_ATTR{h[22]}} & {4'h0, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h5});
    t_info[22] = ({W_INFO{h[22]}} & 46'h3ffffc00fc00);
    t_gdst_v[16] = h[22];
    t_gdst[16] = ({W_GDST{h[22]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[16] = ({W_DIMM{h[22]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_imm_n[16] = ({2{h[22]}} & 2'd1);
    t_f_rd[10] = ({W_F_RD{h[22]}} & {w[11], w[10], w[9], w[8]});
    t_f_sel[3] = ({W_F_SEL{h[22]}} & {w[15], w[14], w[13], w[12]});
    // LD_GLOBAL_P
    t_opcode[23] = ({W_OPCODE{h[23]}} & OP_LD_GLOBAL_P);
    t_format[23] = ({W_FMT{h[23]}} & FMT_DP);
    t_bytes[23] = ({3{h[23]}} & 3'd4);
    t_attr[23] = ({W_ATTR{h[23]}} & {4'h1, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[23] = ({W_INFO{h[23]}} & 46'h3fc3ffffc00);
    t_gdst_v[17] = h[23];
    t_gdst[17] = ({W_GDST{h[23]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[5] = ({W_QUAL{h[23]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[14] = ({W_GIN{h[23]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[17] = ({W_DIMM{h[23]}} & {{23{w[31]}}, {w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[14] = ({3{h[23]}} & 3'd1);
    t_qual_n[5] = ({2{h[23]}} & 2'd1);
    t_imm_n[17] = ({2{h[23]}} & 2'd1);
    t_f_rdata[9] = ({W_F_RDATA{h[23]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[9] = ({W_F_RBASE{h[23]}} & {w[18], w[17], w[16], w[15]});
    t_f_off[2] = ({W_F_OFF{h[23]}} & {11'b0, w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pq[4] = ({W_F_PQ{h[23]}} & {w[29], w[28], w[27]});
    // ADD
    t_opcode[24] = ({W_OPCODE{h[24]}} & OP_ADD);
    t_format[24] = ({W_FMT{h[24]}} & FMT_A);
    t_bytes[24] = ({3{h[24]}} & 3'd4);
    t_attr[24] = ({W_ATTR{h[24]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[24] = ({W_INFO{h[24]}} & 46'h3ffffffffc00);
    t_gdst_v[18] = h[24];
    t_gdst[18] = ({W_GDST{h[24]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[15] = ({W_GIN{h[24]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[13] = ({W_GIN{h[24]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[6] = ({W_GIN{h[24]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[15] = ({3{h[24]}} & 3'd3);
    t_f_rd[11] = ({W_F_RD{h[24]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[4] = ({W_F_RS0{h[24]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[4] = ({W_F_RS1{h[24]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[3] = ({W_F_RS2{h[24]}} & {w[26], w[25], w[24], w[23]});
    // MUL_LO
    t_opcode[25] = ({W_OPCODE{h[25]}} & OP_MUL_LO);
    t_format[25] = ({W_FMT{h[25]}} & FMT_A);
    t_bytes[25] = ({3{h[25]}} & 3'd4);
    t_attr[25] = ({W_ATTR{h[25]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[25] = ({W_INFO{h[25]}} & 46'h3ffffffffc00);
    t_gdst_v[19] = h[25];
    t_gdst[19] = ({W_GDST{h[25]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[16] = ({W_GIN{h[25]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[14] = ({W_GIN{h[25]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[7] = ({W_GIN{h[25]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[16] = ({3{h[25]}} & 3'd3);
    t_f_rd[12] = ({W_F_RD{h[25]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[5] = ({W_F_RS0{h[25]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[5] = ({W_F_RS1{h[25]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[4] = ({W_F_RS2{h[25]}} & {w[26], w[25], w[24], w[23]});
    // C_MUL_LO
    t_opcode[26] = ({W_OPCODE{h[26]}} & OP_C_MUL_LO);
    t_format[26] = ({W_FMT{h[26]}} & FMT_KRR);
    t_bytes[26] = ({3{h[26]}} & 3'd2);
    t_attr[26] = ({W_ATTR{h[26]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[26] = ({W_INFO{h[26]}} & 46'h3ffffffffc00);
    t_gdst_v[20] = h[26];
    t_gdst[20] = ({W_GDST{h[26]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[17] = ({W_GIN{h[26]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[15] = ({W_GIN{h[26]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[17] = ({3{h[26]}} & 3'd2);
    t_f_rd[13] = ({W_F_RD{h[26]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[1] = ({W_F_RS{h[26]}} & {w[15], w[14], w[13], w[12]});
    // C_MOV
    t_opcode[27] = ({W_OPCODE{h[27]}} & OP_C_MOV);
    t_format[27] = ({W_FMT{h[27]}} & FMT_KRR);
    t_bytes[27] = ({3{h[27]}} & 3'd2);
    t_attr[27] = ({W_ATTR{h[27]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[27] = ({W_INFO{h[27]}} & 46'h3ffffffffc00);
    t_gdst_v[21] = h[27];
    t_gdst[21] = ({W_GDST{h[27]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[18] = ({W_GIN{h[27]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[18] = ({3{h[27]}} & 3'd1);
    t_f_rd[14] = ({W_F_RD{h[27]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[2] = ({W_F_RS{h[27]}} & {w[15], w[14], w[13], w[12]});
    // C_ADDI
    t_opcode[28] = ({W_OPCODE{h[28]}} & OP_C_ADDI);
    t_format[28] = ({W_FMT{h[28]}} & FMT_KRI);
    t_bytes[28] = ({3{h[28]}} & 3'd2);
    t_attr[28] = ({W_ATTR{h[28]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[28] = ({W_INFO{h[28]}} & 46'h3ffffc07fc00);
    t_gdst_v[22] = h[28];
    t_gdst[22] = ({W_GDST{h[28]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[19] = ({W_GIN{h[28]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[18] = ({W_DIMM{h[28]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_gin_n[19] = ({3{h[28]}} & 3'd1);
    t_imm_n[18] = ({2{h[28]}} & 2'd1);
    t_f_rd[15] = ({W_F_RD{h[28]}} & {w[11], w[10], w[9], w[8]});
    t_f_imm[2] = ({W_F_IMM{h[28]}} & {29'b0, w[15], w[14], w[13], w[12]});
    // C_SHLI
    t_opcode[29] = ({W_OPCODE{h[29]}} & OP_C_SHLI);
    t_format[29] = ({W_FMT{h[29]}} & FMT_KRI);
    t_bytes[29] = ({3{h[29]}} & 3'd2);
    t_attr[29] = ({W_ATTR{h[29]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[29] = ({W_INFO{h[29]}} & 46'h3ffffc07fc00);
    t_gdst_v[23] = h[29];
    t_gdst[23] = ({W_GDST{h[29]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[20] = ({W_GIN{h[29]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[19] = ({W_DIMM{h[29]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_gin_n[20] = ({3{h[29]}} & 3'd1);
    t_imm_n[19] = ({2{h[29]}} & 2'd1);
    t_f_rd[16] = ({W_F_RD{h[29]}} & {w[11], w[10], w[9], w[8]});
    t_f_imm[3] = ({W_F_IMM{h[29]}} & {29'b0, w[15], w[14], w[13], w[12]});
    // SHLI
    t_opcode[30] = ({W_OPCODE{h[30]}} & OP_SHLI);
    t_format[30] = ({W_FMT{h[30]}} & FMT_B);
    t_bytes[30] = ({3{h[30]}} & 3'd4);
    t_attr[30] = ({W_ATTR{h[30]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[30] = ({W_INFO{h[30]}} & 46'h3ffffc07fc00);
    t_gdst_v[24] = h[30];
    t_gdst[24] = ({W_GDST{h[30]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[21] = ({W_GIN{h[30]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[20] = ({W_DIMM{h[30]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[21] = ({3{h[30]}} & 3'd1);
    t_imm_n[20] = ({2{h[30]}} & 2'd1);
    t_f_rd[17] = ({W_F_RD{h[30]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[6] = ({W_F_RS0{h[30]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[4] = ({W_F_IMM{h[30]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // ADDI48
    t_opcode[31] = ({W_OPCODE{h[31]}} & OP_ADDI48);
    t_format[31] = ({W_FMT{h[31]}} & FMT_B48);
    t_bytes[31] = ({3{h[31]}} & 3'd6);
    t_attr[31] = ({W_ATTR{h[31]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[31] = ({W_INFO{h[31]}} & 46'h3ffffc07fc00);
    t_gdst_v[25] = h[31];
    t_gdst[25] = ({W_GDST{h[31]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[22] = ({W_GIN{h[31]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[21] = ({W_DIMM{h[31]}} & {4'b0, w[47], w[46], w[45], w[44], w[43], w[42], w[41], w[40], w[39], w[38], w[37], w[36], w[35], w[34], w[33], w[32], w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[22] = ({3{h[31]}} & 3'd1);
    t_imm_n[21] = ({2{h[31]}} & 2'd1);
    t_f_rd[18] = ({W_F_RD{h[31]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[7] = ({W_F_RS0{h[31]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[5] = ({W_F_IMM{h[31]}} & {4'b0, w[47], w[46], w[45], w[44], w[43], w[42], w[41], w[40], w[39], w[38], w[37], w[36], w[35], w[34], w[33], w[32], w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // C_SHRI
    t_opcode[32] = ({W_OPCODE{h[32]}} & OP_C_SHRI);
    t_format[32] = ({W_FMT{h[32]}} & FMT_KRI);
    t_bytes[32] = ({3{h[32]}} & 3'd2);
    t_attr[32] = ({W_ATTR{h[32]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[32] = ({W_INFO{h[32]}} & 46'h3ffffc07fc00);
    t_gdst_v[26] = h[32];
    t_gdst[26] = ({W_GDST{h[32]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[23] = ({W_GIN{h[32]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[22] = ({W_DIMM{h[32]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_gin_n[23] = ({3{h[32]}} & 3'd1);
    t_imm_n[22] = ({2{h[32]}} & 2'd1);
    t_f_rd[19] = ({W_F_RD{h[32]}} & {w[11], w[10], w[9], w[8]});
    t_f_imm[6] = ({W_F_IMM{h[32]}} & {29'b0, w[15], w[14], w[13], w[12]});
    // MADLO_P
    t_opcode[33] = ({W_OPCODE{h[33]}} & OP_MADLO_P);
    t_format[33] = ({W_FMT{h[33]}} & FMT_AP);
    t_bytes[33] = ({3{h[33]}} & 3'd4);
    t_attr[33] = ({W_ATTR{h[33]}} & {4'h0, 3'h3, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[33] = ({W_INFO{h[33]}} & 46'h3ffffffffc00);
    t_gdst_v[27] = h[33];
    t_gdst[27] = ({W_GDST{h[33]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[6] = ({W_QUAL{h[33]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[24] = ({W_GIN{h[33]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[16] = ({W_GIN{h[33]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[8] = ({W_GIN{h[33]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[24] = ({3{h[33]}} & 3'd3);
    t_qual_n[6] = ({2{h[33]}} & 2'd1);
    t_f_rd[20] = ({W_F_RD{h[33]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[8] = ({W_F_RS0{h[33]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[6] = ({W_F_RS1{h[33]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[5] = ({W_F_RS2{h[33]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[5] = ({W_F_PQ{h[33]}} & {w[29], w[28], w[27]});
    // SETP_EQ_NP
    t_opcode[34] = ({W_OPCODE{h[34]}} & OP_SETP_EQ_NP);
    t_format[34] = ({W_FMT{h[34]}} & FMT_CU);
    t_bytes[34] = ({3{h[34]}} & 3'd4);
    t_attr[34] = ({W_ATTR{h[34]}} & {4'h0, 3'h2, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[34] = ({W_INFO{h[34]}} & 46'h3ffffffffc00);
    t_pdst_v[2] = h[34];
    t_pdst[2] = ({W_PDST{h[34]}} & {w[31], w[30]});
    t_gdst_v[28] = h[34];
    t_gdst[28] = ({W_GDST{h[34]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[25] = ({W_GIN{h[34]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[17] = ({W_GIN{h[34]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[25] = ({3{h[34]}} & 3'd2);
    t_f_rd[21] = ({W_F_RD{h[34]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[9] = ({W_F_RS0{h[34]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[7] = ({W_F_RS1{h[34]}} & {w[22], w[21], w[20], w[19]});
    t_f_pd[2] = ({W_F_PD{h[34]}} & {w[31], w[30]});
    // SETP_LE_U_NP
    t_opcode[35] = ({W_OPCODE{h[35]}} & OP_SETP_LE_U_NP);
    t_format[35] = ({W_FMT{h[35]}} & FMT_CU);
    t_bytes[35] = ({3{h[35]}} & 3'd4);
    t_attr[35] = ({W_ATTR{h[35]}} & {4'h0, 3'h2, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[35] = ({W_INFO{h[35]}} & 46'h3ffffffffc00);
    t_pdst_v[3] = h[35];
    t_pdst[3] = ({W_PDST{h[35]}} & {w[31], w[30]});
    t_gdst_v[29] = h[35];
    t_gdst[29] = ({W_GDST{h[35]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[26] = ({W_GIN{h[35]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[18] = ({W_GIN{h[35]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[26] = ({3{h[35]}} & 3'd2);
    t_f_rd[22] = ({W_F_RD{h[35]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[10] = ({W_F_RS0{h[35]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[8] = ({W_F_RS1{h[35]}} & {w[22], w[21], w[20], w[19]});
    t_f_pd[3] = ({W_F_PD{h[35]}} & {w[31], w[30]});
    // SETP_LT_U_NP
    t_opcode[36] = ({W_OPCODE{h[36]}} & OP_SETP_LT_U_NP);
    t_format[36] = ({W_FMT{h[36]}} & FMT_CU);
    t_bytes[36] = ({3{h[36]}} & 3'd4);
    t_attr[36] = ({W_ATTR{h[36]}} & {4'h0, 3'h2, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[36] = ({W_INFO{h[36]}} & 46'h3ffffffffc00);
    t_pdst_v[4] = h[36];
    t_pdst[4] = ({W_PDST{h[36]}} & {w[31], w[30]});
    t_gdst_v[30] = h[36];
    t_gdst[30] = ({W_GDST{h[36]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[27] = ({W_GIN{h[36]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[19] = ({W_GIN{h[36]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[27] = ({3{h[36]}} & 3'd2);
    t_f_rd[23] = ({W_F_RD{h[36]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[11] = ({W_F_RS0{h[36]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[9] = ({W_F_RS1{h[36]}} & {w[22], w[21], w[20], w[19]});
    t_f_pd[4] = ({W_F_PD{h[36]}} & {w[31], w[30]});
    // SETP_LT_NPI
    t_opcode[37] = ({W_OPCODE{h[37]}} & OP_SETP_LT_NPI);
    t_format[37] = ({W_FMT{h[37]}} & FMT_CU);
    t_bytes[37] = ({3{h[37]}} & 3'd4);
    t_attr[37] = ({W_ATTR{h[37]}} & {4'h0, 3'h1, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[37] = ({W_INFO{h[37]}} & 46'h3ffffc07fc00);
    t_pdst_v[5] = h[37];
    t_pdst[5] = ({W_PDST{h[37]}} & {w[31], w[30]});
    t_gdst_v[31] = h[37];
    t_gdst[31] = ({W_GDST{h[37]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[28] = ({W_GIN{h[37]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[23] = ({W_DIMM{h[37]}} & {{25{w[26]}}, {w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[28] = ({3{h[37]}} & 3'd1);
    t_imm_n[23] = ({2{h[37]}} & 2'd1);
    t_f_rd[24] = ({W_F_RD{h[37]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[12] = ({W_F_RS0{h[37]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[7] = ({W_F_IMM{h[37]}} & {25'b0, w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pd[5] = ({W_F_PD{h[37]}} & {w[31], w[30]});
    // C_FMUL
    t_opcode[38] = ({W_OPCODE{h[38]}} & OP_C_FMUL);
    t_format[38] = ({W_FMT{h[38]}} & FMT_KRR);
    t_bytes[38] = ({3{h[38]}} & 3'd2);
    t_attr[38] = ({W_ATTR{h[38]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[38] = ({W_INFO{h[38]}} & 46'h3ffffffffc00);
    t_gdst_v[32] = h[38];
    t_gdst[32] = ({W_GDST{h[38]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[29] = ({W_GIN{h[38]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[20] = ({W_GIN{h[38]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[29] = ({3{h[38]}} & 3'd2);
    t_f_rd[25] = ({W_F_RD{h[38]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[3] = ({W_F_RS{h[38]}} & {w[15], w[14], w[13], w[12]});
    // FNEG_F0
    t_opcode[39] = ({W_OPCODE{h[39]}} & OP_FNEG_F0);
    t_format[39] = ({W_FMT{h[39]}} & FMT_A);
    t_bytes[39] = ({3{h[39]}} & 3'd4);
    t_attr[39] = ({W_ATTR{h[39]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[39] = ({W_INFO{h[39]}} & 46'h3ffffffffc00);
    t_gdst_v[33] = h[39];
    t_gdst[33] = ({W_GDST{h[39]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[30] = ({W_GIN{h[39]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[21] = ({W_GIN{h[39]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[9] = ({W_GIN{h[39]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[30] = ({3{h[39]}} & 3'd3);
    t_f_rd[26] = ({W_F_RD{h[39]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[13] = ({W_F_RS0{h[39]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[10] = ({W_F_RS1{h[39]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[6] = ({W_F_RS2{h[39]}} & {w[26], w[25], w[24], w[23]});
    // FFMA_F0
    t_opcode[40] = ({W_OPCODE{h[40]}} & OP_FFMA_F0);
    t_format[40] = ({W_FMT{h[40]}} & FMT_A);
    t_bytes[40] = ({3{h[40]}} & 3'd4);
    t_attr[40] = ({W_ATTR{h[40]}} & {4'h0, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[40] = ({W_INFO{h[40]}} & 46'h3ffffffffc00);
    t_gdst_v[34] = h[40];
    t_gdst[34] = ({W_GDST{h[40]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[31] = ({W_GIN{h[40]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[22] = ({W_GIN{h[40]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[10] = ({W_GIN{h[40]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[31] = ({3{h[40]}} & 3'd3);
    t_f_rd[27] = ({W_F_RD{h[40]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[14] = ({W_F_RS0{h[40]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[11] = ({W_F_RS1{h[40]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[7] = ({W_F_RS2{h[40]}} & {w[26], w[25], w[24], w[23]});
    // FFMA_ACC_F0
    t_opcode[41] = ({W_OPCODE{h[41]}} & OP_FFMA_ACC_F0);
    t_format[41] = ({W_FMT{h[41]}} & FMT_J);
    t_bytes[41] = ({3{h[41]}} & 3'd2);
    t_attr[41] = ({W_ATTR{h[41]}} & {4'h0, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[41] = ({W_INFO{h[41]}} & 46'h3ffffffffc00);
    t_gdst_v[35] = h[41];
    t_gdst[35] = ({W_GDST{h[41]}} & {w[7], w[6], w[5], w[4]});
    t_gin0[32] = ({W_GIN{h[41]}} & {w[7], w[6], w[5], w[4]});
    t_gin1[23] = ({W_GIN{h[41]}} & {w[11], w[10], w[9], w[8]});
    t_gin2[11] = ({W_GIN{h[41]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[32] = ({3{h[41]}} & 3'd3);
    t_f_rd[28] = ({W_F_RD{h[41]}} & {w[7], w[6], w[5], w[4]});
    t_f_rs0[15] = ({W_F_RS0{h[41]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs1[12] = ({W_F_RS1{h[41]}} & {w[15], w[14], w[13], w[12]});
    // ST_GLOBAL
    t_opcode[42] = ({W_OPCODE{h[42]}} & OP_ST_GLOBAL);
    t_format[42] = ({W_FMT{h[42]}} & FMT_D);
    t_bytes[42] = ({3{h[42]}} & 3'd4);
    t_attr[42] = ({W_ATTR{h[42]}} & {4'h2, 3'h2, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha083, 3'h0});
    t_info[42] = ({W_INFO{h[42]}} & 46'h7c03ffffc00);
    t_gin0[33] = ({W_GIN{h[42]}} & {w[14], w[13], w[12], w[11]});
    t_gin1[24] = ({W_GIN{h[42]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[24] = ({W_DIMM{h[42]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[33] = ({3{h[42]}} & 3'd2);
    t_imm_n[24] = ({2{h[42]}} & 2'd1);
    t_f_rdata[10] = ({W_F_RDATA{h[42]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[10] = ({W_F_RBASE{h[42]}} & {w[18], w[17], w[16], w[15]});
    t_f_off[3] = ({W_F_OFF{h[42]}} & {8'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // C_BRA
    t_opcode[43] = ({W_OPCODE{h[43]}} & OP_C_BRA);
    t_format[43] = ({W_FMT{h[43]}} & FMT_KBRA);
    t_bytes[43] = ({3{h[43]}} & 3'd2);
    t_attr[43] = ({W_ATTR{h[43]}} & {4'h3, 3'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h2, 22'h1040, 3'h0});
    t_info[43] = ({W_INFO{h[43]}} & 46'h3ffffffffc00);
    t_imm0[25] = ({W_DIMM{h[43]}} & {{25{w[15]}}, {w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]}});
    t_imm_n[25] = ({2{h[43]}} & 2'd1);
    t_f_off[4] = ({W_F_OFF{h[43]}} & {13'b0, w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    // PMOV_IMM
    t_opcode[44] = ({W_OPCODE{h[44]}} & OP_PMOV_IMM);
    t_format[44] = ({W_FMT{h[44]}} & FMT_IPMOV);
    t_bytes[44] = ({3{h[44]}} & 3'd6);
    t_attr[44] = ({W_ATTR{h[44]}} & {4'h6, 3'h0, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h1200, 3'h0});
    t_info[44] = ({W_INFO{h[44]}} & 46'h3ffffc03fc00);
    t_pdst_v[6] = h[44];
    t_pdst[6] = ({W_PDST{h[44]}} & {w[9], w[8]});
    t_imm0[26] = ({W_DIMM{h[44]}} & {1'b0, w[47], w[46], w[45], w[44], w[43], w[42], w[41], w[40], w[39], w[38], w[37], w[36], w[35], w[34], w[33], w[32], w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16]});
    t_imm_n[26] = ({2{h[44]}} & 2'd1);
    t_f_pd[6] = ({W_F_PD{h[44]}} & {w[9], w[8]});
    t_f_lanemask[0] = ({W_F_LANEMASK{h[44]}} & {w[47], w[46], w[45], w[44], w[43], w[42], w[41], w[40], w[39], w[38], w[37], w[36], w[35], w[34], w[33], w[32], w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16]});
    // SHFL_IDX
    t_opcode[45] = ({W_OPCODE{h[45]}} & OP_SHFL_IDX);
    t_format[45] = ({W_FMT{h[45]}} & FMT_GSHFL);
    t_bytes[45] = ({3{h[45]}} & 3'd4);
    t_attr[45] = ({W_ATTR{h[45]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11c05, 3'h0});
    t_info[45] = ({W_INFO{h[45]}} & 46'h3ffffc3ffc00);
    t_gdst_v[36] = h[45];
    t_gdst[36] = ({W_GDST{h[45]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[7] = ({W_QUAL{h[45]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[34] = ({W_GIN{h[45]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[27] = ({W_DIMM{h[45]}} & {28'b0, w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[34] = ({3{h[45]}} & 3'd1);
    t_qual_n[7] = ({2{h[45]}} & 2'd1);
    t_imm_n[27] = ({2{h[45]}} & 2'd1);
    t_f_rd[29] = ({W_F_RD{h[45]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[16] = ({W_F_RS0{h[45]}} & {w[18], w[17], w[16], w[15]});
    t_f_lane[0] = ({W_F_LANE{h[45]}} & {w[23], w[22], w[21], w[20], w[19]});
    t_f_pq[6] = ({W_F_PQ{h[45]}} & {w[29], w[28], w[27]});
    // SHFL_IDX_R
    t_opcode[46] = ({W_OPCODE{h[46]}} & OP_SHFL_IDX_R);
    t_format[46] = ({W_FMT{h[46]}} & FMT_GSHFLR);
    t_bytes[46] = ({3{h[46]}} & 3'd4);
    t_attr[46] = ({W_ATTR{h[46]}} & {4'h0, 3'h2, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11c05, 3'h0});
    t_info[46] = ({W_INFO{h[46]}} & 46'h3ffffffffc00);
    t_gdst_v[37] = h[46];
    t_gdst[37] = ({W_GDST{h[46]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[8] = ({W_QUAL{h[46]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[35] = ({W_GIN{h[46]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[25] = ({W_GIN{h[46]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[35] = ({3{h[46]}} & 3'd2);
    t_qual_n[8] = ({2{h[46]}} & 2'd1);
    t_f_rd[30] = ({W_F_RD{h[46]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[17] = ({W_F_RS0{h[46]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[13] = ({W_F_RS1{h[46]}} & {w[22], w[21], w[20], w[19]});
    t_f_pq[7] = ({W_F_PQ{h[46]}} & {w[29], w[28], w[27]});
    // SHFL_UP
    t_opcode[47] = ({W_OPCODE{h[47]}} & OP_SHFL_UP);
    t_format[47] = ({W_FMT{h[47]}} & FMT_GSHFL);
    t_bytes[47] = ({3{h[47]}} & 3'd4);
    t_attr[47] = ({W_ATTR{h[47]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11c05, 3'h0});
    t_info[47] = ({W_INFO{h[47]}} & 46'h3ffffc3ffc00);
    t_gdst_v[38] = h[47];
    t_gdst[38] = ({W_GDST{h[47]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[9] = ({W_QUAL{h[47]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[36] = ({W_GIN{h[47]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[28] = ({W_DIMM{h[47]}} & {28'b0, w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[36] = ({3{h[47]}} & 3'd1);
    t_qual_n[9] = ({2{h[47]}} & 2'd1);
    t_imm_n[28] = ({2{h[47]}} & 2'd1);
    t_f_rd[31] = ({W_F_RD{h[47]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[18] = ({W_F_RS0{h[47]}} & {w[18], w[17], w[16], w[15]});
    t_f_lane[1] = ({W_F_LANE{h[47]}} & {w[23], w[22], w[21], w[20], w[19]});
    t_f_pq[8] = ({W_F_PQ{h[47]}} & {w[29], w[28], w[27]});
    // SHFL_UP_R
    t_opcode[48] = ({W_OPCODE{h[48]}} & OP_SHFL_UP_R);
    t_format[48] = ({W_FMT{h[48]}} & FMT_GSHFLR);
    t_bytes[48] = ({3{h[48]}} & 3'd4);
    t_attr[48] = ({W_ATTR{h[48]}} & {4'h0, 3'h2, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11c05, 3'h0});
    t_info[48] = ({W_INFO{h[48]}} & 46'h3ffffffffc00);
    t_gdst_v[39] = h[48];
    t_gdst[39] = ({W_GDST{h[48]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[10] = ({W_QUAL{h[48]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[37] = ({W_GIN{h[48]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[26] = ({W_GIN{h[48]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[37] = ({3{h[48]}} & 3'd2);
    t_qual_n[10] = ({2{h[48]}} & 2'd1);
    t_f_rd[32] = ({W_F_RD{h[48]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[19] = ({W_F_RS0{h[48]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[14] = ({W_F_RS1{h[48]}} & {w[22], w[21], w[20], w[19]});
    t_f_pq[9] = ({W_F_PQ{h[48]}} & {w[29], w[28], w[27]});
    // SHFL_DOWN
    t_opcode[49] = ({W_OPCODE{h[49]}} & OP_SHFL_DOWN);
    t_format[49] = ({W_FMT{h[49]}} & FMT_GSHFL);
    t_bytes[49] = ({3{h[49]}} & 3'd4);
    t_attr[49] = ({W_ATTR{h[49]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11c05, 3'h0});
    t_info[49] = ({W_INFO{h[49]}} & 46'h3ffffc3ffc00);
    t_gdst_v[40] = h[49];
    t_gdst[40] = ({W_GDST{h[49]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[11] = ({W_QUAL{h[49]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[38] = ({W_GIN{h[49]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[29] = ({W_DIMM{h[49]}} & {28'b0, w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[38] = ({3{h[49]}} & 3'd1);
    t_qual_n[11] = ({2{h[49]}} & 2'd1);
    t_imm_n[29] = ({2{h[49]}} & 2'd1);
    t_f_rd[33] = ({W_F_RD{h[49]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[20] = ({W_F_RS0{h[49]}} & {w[18], w[17], w[16], w[15]});
    t_f_lane[2] = ({W_F_LANE{h[49]}} & {w[23], w[22], w[21], w[20], w[19]});
    t_f_pq[10] = ({W_F_PQ{h[49]}} & {w[29], w[28], w[27]});
    // SHFL_DOWN_R
    t_opcode[50] = ({W_OPCODE{h[50]}} & OP_SHFL_DOWN_R);
    t_format[50] = ({W_FMT{h[50]}} & FMT_GSHFLR);
    t_bytes[50] = ({3{h[50]}} & 3'd4);
    t_attr[50] = ({W_ATTR{h[50]}} & {4'h0, 3'h2, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11c05, 3'h0});
    t_info[50] = ({W_INFO{h[50]}} & 46'h3ffffffffc00);
    t_gdst_v[41] = h[50];
    t_gdst[41] = ({W_GDST{h[50]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[12] = ({W_QUAL{h[50]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[39] = ({W_GIN{h[50]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[27] = ({W_GIN{h[50]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[39] = ({3{h[50]}} & 3'd2);
    t_qual_n[12] = ({2{h[50]}} & 2'd1);
    t_f_rd[34] = ({W_F_RD{h[50]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[21] = ({W_F_RS0{h[50]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[15] = ({W_F_RS1{h[50]}} & {w[22], w[21], w[20], w[19]});
    t_f_pq[11] = ({W_F_PQ{h[50]}} & {w[29], w[28], w[27]});
    // SHFL_BFLY
    t_opcode[51] = ({W_OPCODE{h[51]}} & OP_SHFL_BFLY);
    t_format[51] = ({W_FMT{h[51]}} & FMT_GSHFL);
    t_bytes[51] = ({3{h[51]}} & 3'd4);
    t_attr[51] = ({W_ATTR{h[51]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11c05, 3'h0});
    t_info[51] = ({W_INFO{h[51]}} & 46'h3ffffc3ffc00);
    t_gdst_v[42] = h[51];
    t_gdst[42] = ({W_GDST{h[51]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[13] = ({W_QUAL{h[51]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[40] = ({W_GIN{h[51]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[30] = ({W_DIMM{h[51]}} & {28'b0, w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[40] = ({3{h[51]}} & 3'd1);
    t_qual_n[13] = ({2{h[51]}} & 2'd1);
    t_imm_n[30] = ({2{h[51]}} & 2'd1);
    t_f_rd[35] = ({W_F_RD{h[51]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[22] = ({W_F_RS0{h[51]}} & {w[18], w[17], w[16], w[15]});
    t_f_lane[3] = ({W_F_LANE{h[51]}} & {w[23], w[22], w[21], w[20], w[19]});
    t_f_pq[12] = ({W_F_PQ{h[51]}} & {w[29], w[28], w[27]});
    // SHFL_BFLY_R
    t_opcode[52] = ({W_OPCODE{h[52]}} & OP_SHFL_BFLY_R);
    t_format[52] = ({W_FMT{h[52]}} & FMT_GSHFLR);
    t_bytes[52] = ({3{h[52]}} & 3'd4);
    t_attr[52] = ({W_ATTR{h[52]}} & {4'h0, 3'h2, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11c05, 3'h0});
    t_info[52] = ({W_INFO{h[52]}} & 46'h3ffffffffc00);
    t_gdst_v[43] = h[52];
    t_gdst[43] = ({W_GDST{h[52]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[14] = ({W_QUAL{h[52]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[41] = ({W_GIN{h[52]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[28] = ({W_GIN{h[52]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[41] = ({3{h[52]}} & 3'd2);
    t_qual_n[14] = ({2{h[52]}} & 2'd1);
    t_f_rd[36] = ({W_F_RD{h[52]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[23] = ({W_F_RS0{h[52]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[16] = ({W_F_RS1{h[52]}} & {w[22], w[21], w[20], w[19]});
    t_f_pq[13] = ({W_F_PQ{h[52]}} & {w[29], w[28], w[27]});
    // VOTE_ANY
    t_opcode[53] = ({W_OPCODE{h[53]}} & OP_VOTE_ANY);
    t_format[53] = ({W_FMT{h[53]}} & FMT_GVOTE);
    t_bytes[53] = ({3{h[53]}} & 3'd4);
    t_attr[53] = ({W_ATTR{h[53]}} & {4'h0, 3'h0, 1'h0, 1'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11a05, 3'h1});
    t_info[53] = ({W_INFO{h[53]}} & 46'h3ffffffffc00);
    t_pdst_v[7] = h[53];
    t_pdst[7] = ({W_PDST{h[53]}} & {w[31], w[30]});
    t_qual0[15] = ({W_QUAL{h[53]}} & {1'b0, w[29], w[28], w[27]});
    t_qual1[1] = ({W_QUAL{h[53]}} & {1'b0, w[21], w[20], w[19]});
    t_qual_n[15] = ({2{h[53]}} & 2'd2);
    t_f_ps[0] = ({W_F_PS{h[53]}} & {w[21], w[20], w[19]});
    t_f_pq[14] = ({W_F_PQ{h[53]}} & {w[29], w[28], w[27]});
    t_f_pd[7] = ({W_F_PD{h[53]}} & {w[31], w[30]});
    // VOTE_ALL
    t_opcode[54] = ({W_OPCODE{h[54]}} & OP_VOTE_ALL);
    t_format[54] = ({W_FMT{h[54]}} & FMT_GVOTE);
    t_bytes[54] = ({3{h[54]}} & 3'd4);
    t_attr[54] = ({W_ATTR{h[54]}} & {4'h0, 3'h0, 1'h0, 1'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11a05, 3'h1});
    t_info[54] = ({W_INFO{h[54]}} & 46'h3ffffffffc00);
    t_pdst_v[8] = h[54];
    t_pdst[8] = ({W_PDST{h[54]}} & {w[31], w[30]});
    t_qual0[16] = ({W_QUAL{h[54]}} & {1'b0, w[29], w[28], w[27]});
    t_qual1[2] = ({W_QUAL{h[54]}} & {1'b0, w[21], w[20], w[19]});
    t_qual_n[16] = ({2{h[54]}} & 2'd2);
    t_f_ps[1] = ({W_F_PS{h[54]}} & {w[21], w[20], w[19]});
    t_f_pq[15] = ({W_F_PQ{h[54]}} & {w[29], w[28], w[27]});
    t_f_pd[8] = ({W_F_PD{h[54]}} & {w[31], w[30]});
    // BALLOT
    t_opcode[55] = ({W_OPCODE{h[55]}} & OP_BALLOT);
    t_format[55] = ({W_FMT{h[55]}} & FMT_GBALLOT);
    t_bytes[55] = ({3{h[55]}} & 3'd4);
    t_attr[55] = ({W_ATTR{h[55]}} & {4'h0, 3'h0, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11c05, 3'h1});
    t_info[55] = ({W_INFO{h[55]}} & 46'h3ffffffffc00);
    t_gdst_v[44] = h[55];
    t_gdst[44] = ({W_GDST{h[55]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[17] = ({W_QUAL{h[55]}} & {1'b0, w[29], w[28], w[27]});
    t_qual1[3] = ({W_QUAL{h[55]}} & {1'b0, w[21], w[20], w[19]});
    t_qual_n[17] = ({2{h[55]}} & 2'd2);
    t_f_rd[37] = ({W_F_RD{h[55]}} & {w[14], w[13], w[12], w[11]});
    t_f_ps[2] = ({W_F_PS{h[55]}} & {w[21], w[20], w[19]});
    t_f_pq[16] = ({W_F_PQ{h[55]}} & {w[29], w[28], w[27]});
    // UNBALLOT
    t_opcode[56] = ({W_OPCODE{h[56]}} & OP_UNBALLOT);
    t_format[56] = ({W_FMT{h[56]}} & FMT_GUNBALLOT);
    t_bytes[56] = ({3{h[56]}} & 3'd4);
    t_attr[56] = ({W_ATTR{h[56]}} & {4'h0, 3'h1, 1'h0, 1'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h11a05, 3'h0});
    t_info[56] = ({W_INFO{h[56]}} & 46'h3ffffffffc00);
    t_pdst_v[9] = h[56];
    t_pdst[9] = ({W_PDST{h[56]}} & {w[31], w[30]});
    t_qual0[18] = ({W_QUAL{h[56]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[42] = ({W_GIN{h[56]}} & {w[18], w[17], w[16], w[15]});
    t_gin_n[42] = ({3{h[56]}} & 3'd1);
    t_qual_n[18] = ({2{h[56]}} & 2'd1);
    t_f_rs0[24] = ({W_F_RS0{h[56]}} & {w[18], w[17], w[16], w[15]});
    t_f_pq[17] = ({W_F_PQ{h[56]}} & {w[29], w[28], w[27]});
    t_f_pd[9] = ({W_F_PD{h[56]}} & {w[31], w[30]});
    // LD_GLOBAL_SLOT
    t_opcode[57] = ({W_OPCODE{h[57]}} & OP_LD_GLOBAL_SLOT);
    t_format[57] = ({W_FMT{h[57]}} & FMT_DSLOT);
    t_bytes[57] = ({3{h[57]}} & 3'd4);
    t_attr[57] = ({W_ATTR{h[57]}} & {4'h1, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[57] = ({W_INFO{h[57]}} & 46'h3c3c87ffc000);
    t_gdst_v[45] = h[57];
    t_gdst[45] = ({W_GDST{h[57]}} & {w[14], w[13], w[12], w[11]});
    t_imm0[31] = ({W_DIMM{h[57]}} & {29'b0, w[18], w[17], w[16], w[15]});
    t_gin0[43] = ({W_GIN{h[57]}} & {w[22], w[21], w[20], w[19]});
    t_imm1[8] = ({W_DIMM{h[57]}} & {32'b0, w[23]});
    t_imm2[0] = ({W_DIMM{h[57]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[43] = ({3{h[57]}} & 3'd1);
    t_imm_n[31] = ({2{h[57]}} & 2'd3);
    t_f_rdata[11] = ({W_F_RDATA{h[57]}} & {w[14], w[13], w[12], w[11]});
    t_f_slot[0] = ({W_F_SLOT{h[57]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[8] = ({W_F_RINDEX{h[57]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[8] = ({W_F_SCALE{h[57]}} & w[23]);
    t_f_disp[8] = ({W_F_DISP{h[57]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // ST_GLOBAL_SLOT
    t_opcode[58] = ({W_OPCODE{h[58]}} & OP_ST_GLOBAL_SLOT);
    t_format[58] = ({W_FMT{h[58]}} & FMT_DSLOT);
    t_bytes[58] = ({3{h[58]}} & 3'd4);
    t_attr[58] = ({W_ATTR{h[58]}} & {4'h2, 3'h2, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha083, 3'h0});
    t_info[58] = ({W_INFO{h[58]}} & 46'h3c4087ffc000);
    t_gin0[44] = ({W_GIN{h[58]}} & {w[14], w[13], w[12], w[11]});
    t_imm0[32] = ({W_DIMM{h[58]}} & {29'b0, w[18], w[17], w[16], w[15]});
    t_gin1[29] = ({W_GIN{h[58]}} & {w[22], w[21], w[20], w[19]});
    t_imm1[9] = ({W_DIMM{h[58]}} & {32'b0, w[23]});
    t_imm2[1] = ({W_DIMM{h[58]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[44] = ({3{h[58]}} & 3'd2);
    t_imm_n[32] = ({2{h[58]}} & 2'd3);
    t_f_rdata[12] = ({W_F_RDATA{h[58]}} & {w[14], w[13], w[12], w[11]});
    t_f_slot[1] = ({W_F_SLOT{h[58]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[9] = ({W_F_RINDEX{h[58]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[9] = ({W_F_SCALE{h[58]}} & w[23]);
    t_f_disp[9] = ({W_F_DISP{h[58]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // LD_PRED_G
    t_opcode[59] = ({W_OPCODE{h[59]}} & OP_LD_PRED_G);
    t_format[59] = ({W_FMT{h[59]}} & FMT_D);
    t_bytes[59] = ({3{h[59]}} & 3'd4);
    t_attr[59] = ({W_ATTR{h[59]}} & {4'h1, 3'h1, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h1, 1'h0, 2'h0, 1'h0, 2'h2, 3'h0, 22'ha202, 3'h0});
    t_info[59] = ({W_INFO{h[59]}} & 46'h3fc3ffffc00);
    t_qual0[19] = ({W_QUAL{h[59]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[45] = ({W_GIN{h[59]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[33] = ({W_DIMM{h[59]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[45] = ({3{h[59]}} & 3'd1);
    t_qual_n[19] = ({2{h[59]}} & 2'd1);
    t_imm_n[33] = ({2{h[59]}} & 2'd1);
    t_f_rdata[13] = ({W_F_RDATA{h[59]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[11] = ({W_F_RBASE{h[59]}} & {w[18], w[17], w[16], w[15]});
    t_f_off[5] = ({W_F_OFF{h[59]}} & {8'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // ST_PRED_G
    t_opcode[60] = ({W_OPCODE{h[60]}} & OP_ST_PRED_G);
    t_format[60] = ({W_FMT{h[60]}} & FMT_D);
    t_bytes[60] = ({3{h[60]}} & 3'd4);
    t_attr[60] = ({W_ATTR{h[60]}} & {4'h2, 3'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 2'h0, 1'h0, 2'h2, 3'h0, 22'ha083, 3'h0});
    t_info[60] = ({W_INFO{h[60]}} & 46'h3fc3ffffc00);
    t_qual0[20] = ({W_QUAL{h[60]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[46] = ({W_GIN{h[60]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[34] = ({W_DIMM{h[60]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[46] = ({3{h[60]}} & 3'd1);
    t_qual_n[20] = ({2{h[60]}} & 2'd1);
    t_imm_n[34] = ({2{h[60]}} & 2'd1);
    t_f_rdata[14] = ({W_F_RDATA{h[60]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[12] = ({W_F_RBASE{h[60]}} & {w[18], w[17], w[16], w[15]});
    t_f_off[6] = ({W_F_OFF{h[60]}} & {8'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // LD_LOCAL
    t_opcode[61] = ({W_OPCODE{h[61]}} & OP_LD_LOCAL);
    t_format[61] = ({W_FMT{h[61]}} & FMT_DLOCAL);
    t_bytes[61] = ({3{h[61]}} & 3'd4);
    t_attr[61] = ({W_ATTR{h[61]}} & {4'h1, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[61] = ({W_INFO{h[61]}} & 46'h3ffc3ffffd00);
    t_gdst_v[46] = h[61];
    t_gdst[46] = ({W_GDST{h[61]}} & {w[14], w[13], w[12], w[11]});
    t_imm0[35] = ({W_DIMM{h[61]}} & {16'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    t_imm_n[35] = ({2{h[61]}} & 2'd1);
    t_f_rdata[15] = ({W_F_RDATA{h[61]}} & {w[14], w[13], w[12], w[11]});
    t_f_off[7] = ({W_F_OFF{h[61]}} & {4'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    // ST_LOCAL
    t_opcode[62] = ({W_OPCODE{h[62]}} & OP_ST_LOCAL);
    t_format[62] = ({W_FMT{h[62]}} & FMT_DLOCAL);
    t_bytes[62] = ({3{h[62]}} & 3'd4);
    t_attr[62] = ({W_ATTR{h[62]}} & {4'h2, 3'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha083, 3'h0});
    t_info[62] = ({W_INFO{h[62]}} & 46'h3fc03ffffd00);
    t_gin0[47] = ({W_GIN{h[62]}} & {w[14], w[13], w[12], w[11]});
    t_imm0[36] = ({W_DIMM{h[62]}} & {16'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    t_gin_n[47] = ({3{h[62]}} & 3'd1);
    t_imm_n[36] = ({2{h[62]}} & 2'd1);
    t_f_rdata[16] = ({W_F_RDATA{h[62]}} & {w[14], w[13], w[12], w[11]});
    t_f_off[8] = ({W_F_OFF{h[62]}} & {4'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    // LD_PRED_LOCAL
    t_opcode[63] = ({W_OPCODE{h[63]}} & OP_LD_PRED_LOCAL);
    t_format[63] = ({W_FMT{h[63]}} & FMT_DLOCAL);
    t_bytes[63] = ({3{h[63]}} & 3'd4);
    t_attr[63] = ({W_ATTR{h[63]}} & {4'h1, 3'h0, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h1, 1'h0, 2'h0, 1'h0, 2'h2, 3'h0, 22'ha202, 3'h0});
    t_info[63] = ({W_INFO{h[63]}} & 46'h3ffc3ffffd00);
    t_qual0[21] = ({W_QUAL{h[63]}} & {w[14], w[13], w[12], w[11]});
    t_imm0[37] = ({W_DIMM{h[63]}} & {16'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    t_qual_n[21] = ({2{h[63]}} & 2'd1);
    t_imm_n[37] = ({2{h[63]}} & 2'd1);
    t_f_rdata[17] = ({W_F_RDATA{h[63]}} & {w[14], w[13], w[12], w[11]});
    t_f_off[9] = ({W_F_OFF{h[63]}} & {4'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    // ST_PRED_LOCAL
    t_opcode[64] = ({W_OPCODE{h[64]}} & OP_ST_PRED_LOCAL);
    t_format[64] = ({W_FMT{h[64]}} & FMT_DLOCAL);
    t_bytes[64] = ({3{h[64]}} & 3'd4);
    t_attr[64] = ({W_ATTR{h[64]}} & {4'h2, 3'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 2'h0, 1'h0, 2'h2, 3'h0, 22'ha083, 3'h0});
    t_info[64] = ({W_INFO{h[64]}} & 46'h3ffc3ffffd00);
    t_qual0[22] = ({W_QUAL{h[64]}} & {w[14], w[13], w[12], w[11]});
    t_imm0[38] = ({W_DIMM{h[64]}} & {16'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    t_qual_n[22] = ({2{h[64]}} & 2'd1);
    t_imm_n[38] = ({2{h[64]}} & 2'd1);
    t_f_rdata[18] = ({W_F_RDATA{h[64]}} & {w[14], w[13], w[12], w[11]});
    t_f_off[10] = ({W_F_OFF{h[64]}} & {4'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    // C_FENCE
    t_opcode[65] = ({W_OPCODE{h[65]}} & OP_C_FENCE);
    t_format[65] = ({W_FMT{h[65]}} & FMT_KRAW);
    t_bytes[65] = ({3{h[65]}} & 3'd2);
    t_attr[65] = ({W_ATTR{h[65]}} & {4'h7, 3'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h2183, 3'h0});
    t_info[65] = ({W_INFO{h[65]}} & 46'h3ffffffffc00);
    t_imm0[39] = ({W_DIMM{h[65]}} & {25'b0, w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    t_imm_n[39] = ({2{h[65]}} & 2'd1);
    t_f_payload[1] = ({W_F_PAYLOAD{h[65]}} & {w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    // C_BAR_ARRIVE
    t_opcode[66] = ({W_OPCODE{h[66]}} & OP_C_BAR_ARRIVE);
    t_format[66] = ({W_FMT{h[66]}} & FMT_KRAW);
    t_bytes[66] = ({3{h[66]}} & 3'd2);
    t_attr[66] = ({W_ATTR{h[66]}} & {4'h8, 3'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h21a3, 3'h0});
    t_info[66] = ({W_INFO{h[66]}} & 46'h3ffffffffc20);
    t_imm0[40] = ({W_DIMM{h[66]}} & {25'b0, w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    t_imm_n[40] = ({2{h[66]}} & 2'd1);
    t_f_payload[2] = ({W_F_PAYLOAD{h[66]}} & {w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    // C_BAR_WAIT
    t_opcode[67] = ({W_OPCODE{h[67]}} & OP_C_BAR_WAIT);
    t_format[67] = ({W_FMT{h[67]}} & FMT_KRAW);
    t_bytes[67] = ({3{h[67]}} & 3'd2);
    t_attr[67] = ({W_ATTR{h[67]}} & {4'h9, 3'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h4, 22'h1010, 3'h0});
    t_info[67] = ({W_INFO{h[67]}} & 46'h3ffffffffc00);
    t_imm0[41] = ({W_DIMM{h[67]}} & {25'b0, w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    t_imm_n[41] = ({2{h[67]}} & 2'd1);
    t_f_payload[3] = ({W_F_PAYLOAD{h[67]}} & {w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    // ADDI
    t_opcode[68] = ({W_OPCODE{h[68]}} & OP_ADDI);
    t_format[68] = ({W_FMT{h[68]}} & FMT_B);
    t_bytes[68] = ({3{h[68]}} & 3'd4);
    t_attr[68] = ({W_ATTR{h[68]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[68] = ({W_INFO{h[68]}} & 46'h3ffffc07fc00);
    t_gdst_v[47] = h[68];
    t_gdst[47] = ({W_GDST{h[68]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[48] = ({W_GIN{h[68]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[42] = ({W_DIMM{h[68]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[48] = ({3{h[68]}} & 3'd1);
    t_imm_n[42] = ({2{h[68]}} & 2'd1);
    t_f_rd[38] = ({W_F_RD{h[68]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[25] = ({W_F_RS0{h[68]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[8] = ({W_F_IMM{h[68]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // ANDI
    t_opcode[69] = ({W_OPCODE{h[69]}} & OP_ANDI);
    t_format[69] = ({W_FMT{h[69]}} & FMT_B);
    t_bytes[69] = ({3{h[69]}} & 3'd4);
    t_attr[69] = ({W_ATTR{h[69]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[69] = ({W_INFO{h[69]}} & 46'h3ffffc07fc00);
    t_gdst_v[48] = h[69];
    t_gdst[48] = ({W_GDST{h[69]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[49] = ({W_GIN{h[69]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[43] = ({W_DIMM{h[69]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[49] = ({3{h[69]}} & 3'd1);
    t_imm_n[43] = ({2{h[69]}} & 2'd1);
    t_f_rd[39] = ({W_F_RD{h[69]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[26] = ({W_F_RS0{h[69]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[9] = ({W_F_IMM{h[69]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // ORI
    t_opcode[70] = ({W_OPCODE{h[70]}} & OP_ORI);
    t_format[70] = ({W_FMT{h[70]}} & FMT_B);
    t_bytes[70] = ({3{h[70]}} & 3'd4);
    t_attr[70] = ({W_ATTR{h[70]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[70] = ({W_INFO{h[70]}} & 46'h3ffffc07fc00);
    t_gdst_v[49] = h[70];
    t_gdst[49] = ({W_GDST{h[70]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[50] = ({W_GIN{h[70]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[44] = ({W_DIMM{h[70]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[50] = ({3{h[70]}} & 3'd1);
    t_imm_n[44] = ({2{h[70]}} & 2'd1);
    t_f_rd[40] = ({W_F_RD{h[70]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[27] = ({W_F_RS0{h[70]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[10] = ({W_F_IMM{h[70]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // MULI
    t_opcode[71] = ({W_OPCODE{h[71]}} & OP_MULI);
    t_format[71] = ({W_FMT{h[71]}} & FMT_B);
    t_bytes[71] = ({3{h[71]}} & 3'd4);
    t_attr[71] = ({W_ATTR{h[71]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[71] = ({W_INFO{h[71]}} & 46'h3ffffc07fc00);
    t_gdst_v[50] = h[71];
    t_gdst[50] = ({W_GDST{h[71]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[51] = ({W_GIN{h[71]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[45] = ({W_DIMM{h[71]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[51] = ({3{h[71]}} & 3'd1);
    t_imm_n[45] = ({2{h[71]}} & 2'd1);
    t_f_rd[41] = ({W_F_RD{h[71]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[28] = ({W_F_RS0{h[71]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[11] = ({W_F_IMM{h[71]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // SHRI
    t_opcode[72] = ({W_OPCODE{h[72]}} & OP_SHRI);
    t_format[72] = ({W_FMT{h[72]}} & FMT_B);
    t_bytes[72] = ({3{h[72]}} & 3'd4);
    t_attr[72] = ({W_ATTR{h[72]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[72] = ({W_INFO{h[72]}} & 46'h3ffffc07fc00);
    t_gdst_v[51] = h[72];
    t_gdst[51] = ({W_GDST{h[72]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[52] = ({W_GIN{h[72]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[46] = ({W_DIMM{h[72]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[52] = ({3{h[72]}} & 3'd1);
    t_imm_n[46] = ({2{h[72]}} & 2'd1);
    t_f_rd[42] = ({W_F_RD{h[72]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[29] = ({W_F_RS0{h[72]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[12] = ({W_F_IMM{h[72]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // SRAI
    t_opcode[73] = ({W_OPCODE{h[73]}} & OP_SRAI);
    t_format[73] = ({W_FMT{h[73]}} & FMT_B);
    t_bytes[73] = ({3{h[73]}} & 3'd4);
    t_attr[73] = ({W_ATTR{h[73]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[73] = ({W_INFO{h[73]}} & 46'h3ffffc07fc00);
    t_gdst_v[52] = h[73];
    t_gdst[52] = ({W_GDST{h[73]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[53] = ({W_GIN{h[73]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[47] = ({W_DIMM{h[73]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[53] = ({3{h[73]}} & 3'd1);
    t_imm_n[47] = ({2{h[73]}} & 2'd1);
    t_f_rd[43] = ({W_F_RD{h[73]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[30] = ({W_F_RS0{h[73]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[13] = ({W_F_IMM{h[73]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // C_ANDI
    t_opcode[74] = ({W_OPCODE{h[74]}} & OP_C_ANDI);
    t_format[74] = ({W_FMT{h[74]}} & FMT_KRI);
    t_bytes[74] = ({3{h[74]}} & 3'd2);
    t_attr[74] = ({W_ATTR{h[74]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[74] = ({W_INFO{h[74]}} & 46'h3ffffc07fc00);
    t_gdst_v[53] = h[74];
    t_gdst[53] = ({W_GDST{h[74]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[54] = ({W_GIN{h[74]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[48] = ({W_DIMM{h[74]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_gin_n[54] = ({3{h[74]}} & 3'd1);
    t_imm_n[48] = ({2{h[74]}} & 2'd1);
    t_f_rd[44] = ({W_F_RD{h[74]}} & {w[11], w[10], w[9], w[8]});
    t_f_imm[14] = ({W_F_IMM{h[74]}} & {29'b0, w[15], w[14], w[13], w[12]});
    // AND
    t_opcode[75] = ({W_OPCODE{h[75]}} & OP_AND);
    t_format[75] = ({W_FMT{h[75]}} & FMT_A);
    t_bytes[75] = ({3{h[75]}} & 3'd4);
    t_attr[75] = ({W_ATTR{h[75]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[75] = ({W_INFO{h[75]}} & 46'h3ffffffffc00);
    t_gdst_v[54] = h[75];
    t_gdst[54] = ({W_GDST{h[75]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[55] = ({W_GIN{h[75]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[30] = ({W_GIN{h[75]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[12] = ({W_GIN{h[75]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[55] = ({3{h[75]}} & 3'd3);
    t_f_rd[45] = ({W_F_RD{h[75]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[31] = ({W_F_RS0{h[75]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[17] = ({W_F_RS1{h[75]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[8] = ({W_F_RS2{h[75]}} & {w[26], w[25], w[24], w[23]});
    // ANDN
    t_opcode[76] = ({W_OPCODE{h[76]}} & OP_ANDN);
    t_format[76] = ({W_FMT{h[76]}} & FMT_A);
    t_bytes[76] = ({3{h[76]}} & 3'd4);
    t_attr[76] = ({W_ATTR{h[76]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[76] = ({W_INFO{h[76]}} & 46'h3ffffffffc00);
    t_gdst_v[55] = h[76];
    t_gdst[55] = ({W_GDST{h[76]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[56] = ({W_GIN{h[76]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[31] = ({W_GIN{h[76]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[13] = ({W_GIN{h[76]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[56] = ({3{h[76]}} & 3'd3);
    t_f_rd[46] = ({W_F_RD{h[76]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[32] = ({W_F_RS0{h[76]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[18] = ({W_F_RS1{h[76]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[9] = ({W_F_RS2{h[76]}} & {w[26], w[25], w[24], w[23]});
    // OR
    t_opcode[77] = ({W_OPCODE{h[77]}} & OP_OR);
    t_format[77] = ({W_FMT{h[77]}} & FMT_A);
    t_bytes[77] = ({3{h[77]}} & 3'd4);
    t_attr[77] = ({W_ATTR{h[77]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[77] = ({W_INFO{h[77]}} & 46'h3ffffffffc00);
    t_gdst_v[56] = h[77];
    t_gdst[56] = ({W_GDST{h[77]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[57] = ({W_GIN{h[77]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[32] = ({W_GIN{h[77]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[14] = ({W_GIN{h[77]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[57] = ({3{h[77]}} & 3'd3);
    t_f_rd[47] = ({W_F_RD{h[77]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[33] = ({W_F_RS0{h[77]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[19] = ({W_F_RS1{h[77]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[10] = ({W_F_RS2{h[77]}} & {w[26], w[25], w[24], w[23]});
    // XOR
    t_opcode[78] = ({W_OPCODE{h[78]}} & OP_XOR);
    t_format[78] = ({W_FMT{h[78]}} & FMT_A);
    t_bytes[78] = ({3{h[78]}} & 3'd4);
    t_attr[78] = ({W_ATTR{h[78]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[78] = ({W_INFO{h[78]}} & 46'h3ffffffffc00);
    t_gdst_v[57] = h[78];
    t_gdst[57] = ({W_GDST{h[78]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[58] = ({W_GIN{h[78]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[33] = ({W_GIN{h[78]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[15] = ({W_GIN{h[78]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[58] = ({3{h[78]}} & 3'd3);
    t_f_rd[48] = ({W_F_RD{h[78]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[34] = ({W_F_RS0{h[78]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[20] = ({W_F_RS1{h[78]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[11] = ({W_F_RS2{h[78]}} & {w[26], w[25], w[24], w[23]});
    // SUB
    t_opcode[79] = ({W_OPCODE{h[79]}} & OP_SUB);
    t_format[79] = ({W_FMT{h[79]}} & FMT_A);
    t_bytes[79] = ({3{h[79]}} & 3'd4);
    t_attr[79] = ({W_ATTR{h[79]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[79] = ({W_INFO{h[79]}} & 46'h3ffffffffc00);
    t_gdst_v[58] = h[79];
    t_gdst[58] = ({W_GDST{h[79]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[59] = ({W_GIN{h[79]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[34] = ({W_GIN{h[79]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[16] = ({W_GIN{h[79]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[59] = ({3{h[79]}} & 3'd3);
    t_f_rd[49] = ({W_F_RD{h[79]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[35] = ({W_F_RS0{h[79]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[21] = ({W_F_RS1{h[79]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[12] = ({W_F_RS2{h[79]}} & {w[26], w[25], w[24], w[23]});
    // MUL_HI_U
    t_opcode[80] = ({W_OPCODE{h[80]}} & OP_MUL_HI_U);
    t_format[80] = ({W_FMT{h[80]}} & FMT_A);
    t_bytes[80] = ({3{h[80]}} & 3'd4);
    t_attr[80] = ({W_ATTR{h[80]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[80] = ({W_INFO{h[80]}} & 46'h3ffffffffc00);
    t_gdst_v[59] = h[80];
    t_gdst[59] = ({W_GDST{h[80]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[60] = ({W_GIN{h[80]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[35] = ({W_GIN{h[80]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[17] = ({W_GIN{h[80]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[60] = ({3{h[80]}} & 3'd3);
    t_f_rd[50] = ({W_F_RD{h[80]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[36] = ({W_F_RS0{h[80]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[22] = ({W_F_RS1{h[80]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[13] = ({W_F_RS2{h[80]}} & {w[26], w[25], w[24], w[23]});
    // C_AND
    t_opcode[81] = ({W_OPCODE{h[81]}} & OP_C_AND);
    t_format[81] = ({W_FMT{h[81]}} & FMT_KRR);
    t_bytes[81] = ({3{h[81]}} & 3'd2);
    t_attr[81] = ({W_ATTR{h[81]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[81] = ({W_INFO{h[81]}} & 46'h3ffffffffc00);
    t_gdst_v[60] = h[81];
    t_gdst[60] = ({W_GDST{h[81]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[61] = ({W_GIN{h[81]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[36] = ({W_GIN{h[81]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[61] = ({3{h[81]}} & 3'd2);
    t_f_rd[51] = ({W_F_RD{h[81]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[4] = ({W_F_RS{h[81]}} & {w[15], w[14], w[13], w[12]});
    // C_ANDN
    t_opcode[82] = ({W_OPCODE{h[82]}} & OP_C_ANDN);
    t_format[82] = ({W_FMT{h[82]}} & FMT_KRR);
    t_bytes[82] = ({3{h[82]}} & 3'd2);
    t_attr[82] = ({W_ATTR{h[82]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[82] = ({W_INFO{h[82]}} & 46'h3ffffffffc00);
    t_gdst_v[61] = h[82];
    t_gdst[61] = ({W_GDST{h[82]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[62] = ({W_GIN{h[82]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[37] = ({W_GIN{h[82]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[62] = ({3{h[82]}} & 3'd2);
    t_f_rd[52] = ({W_F_RD{h[82]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[5] = ({W_F_RS{h[82]}} & {w[15], w[14], w[13], w[12]});
    // C_OR
    t_opcode[83] = ({W_OPCODE{h[83]}} & OP_C_OR);
    t_format[83] = ({W_FMT{h[83]}} & FMT_KRR);
    t_bytes[83] = ({3{h[83]}} & 3'd2);
    t_attr[83] = ({W_ATTR{h[83]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[83] = ({W_INFO{h[83]}} & 46'h3ffffffffc00);
    t_gdst_v[62] = h[83];
    t_gdst[62] = ({W_GDST{h[83]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[63] = ({W_GIN{h[83]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[38] = ({W_GIN{h[83]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[63] = ({3{h[83]}} & 3'd2);
    t_f_rd[53] = ({W_F_RD{h[83]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[6] = ({W_F_RS{h[83]}} & {w[15], w[14], w[13], w[12]});
    // C_XOR
    t_opcode[84] = ({W_OPCODE{h[84]}} & OP_C_XOR);
    t_format[84] = ({W_FMT{h[84]}} & FMT_KRR);
    t_bytes[84] = ({3{h[84]}} & 3'd2);
    t_attr[84] = ({W_ATTR{h[84]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[84] = ({W_INFO{h[84]}} & 46'h3ffffffffc00);
    t_gdst_v[63] = h[84];
    t_gdst[63] = ({W_GDST{h[84]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[64] = ({W_GIN{h[84]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[39] = ({W_GIN{h[84]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[64] = ({3{h[84]}} & 3'd2);
    t_f_rd[54] = ({W_F_RD{h[84]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[7] = ({W_F_RS{h[84]}} & {w[15], w[14], w[13], w[12]});
    // C_SUB
    t_opcode[85] = ({W_OPCODE{h[85]}} & OP_C_SUB);
    t_format[85] = ({W_FMT{h[85]}} & FMT_KRR);
    t_bytes[85] = ({3{h[85]}} & 3'd2);
    t_attr[85] = ({W_ATTR{h[85]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[85] = ({W_INFO{h[85]}} & 46'h3ffffffffc00);
    t_gdst_v[64] = h[85];
    t_gdst[64] = ({W_GDST{h[85]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[65] = ({W_GIN{h[85]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[40] = ({W_GIN{h[85]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[65] = ({3{h[85]}} & 3'd2);
    t_f_rd[55] = ({W_F_RD{h[85]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[8] = ({W_F_RS{h[85]}} & {w[15], w[14], w[13], w[12]});
    // C_NEG
    t_opcode[86] = ({W_OPCODE{h[86]}} & OP_C_NEG);
    t_format[86] = ({W_FMT{h[86]}} & FMT_KRR);
    t_bytes[86] = ({3{h[86]}} & 3'd2);
    t_attr[86] = ({W_ATTR{h[86]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[86] = ({W_INFO{h[86]}} & 46'h3ffffffffc00);
    t_gdst_v[65] = h[86];
    t_gdst[65] = ({W_GDST{h[86]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[66] = ({W_GIN{h[86]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[66] = ({3{h[86]}} & 3'd1);
    t_f_rd[56] = ({W_F_RD{h[86]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[9] = ({W_F_RS{h[86]}} & {w[15], w[14], w[13], w[12]});
    // C_NOT
    t_opcode[87] = ({W_OPCODE{h[87]}} & OP_C_NOT);
    t_format[87] = ({W_FMT{h[87]}} & FMT_KRR);
    t_bytes[87] = ({3{h[87]}} & 3'd2);
    t_attr[87] = ({W_ATTR{h[87]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[87] = ({W_INFO{h[87]}} & 46'h3ffffffffc00);
    t_gdst_v[66] = h[87];
    t_gdst[66] = ({W_GDST{h[87]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[67] = ({W_GIN{h[87]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[67] = ({3{h[87]}} & 3'd1);
    t_f_rd[57] = ({W_F_RD{h[87]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[10] = ({W_F_RS{h[87]}} & {w[15], w[14], w[13], w[12]});
    // MAD_ACC
    t_opcode[88] = ({W_OPCODE{h[88]}} & OP_MAD_ACC);
    t_format[88] = ({W_FMT{h[88]}} & FMT_J);
    t_bytes[88] = ({3{h[88]}} & 3'd2);
    t_attr[88] = ({W_ATTR{h[88]}} & {4'h0, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[88] = ({W_INFO{h[88]}} & 46'h3ffffffffc00);
    t_gdst_v[67] = h[88];
    t_gdst[67] = ({W_GDST{h[88]}} & {w[7], w[6], w[5], w[4]});
    t_gin0[68] = ({W_GIN{h[88]}} & {w[7], w[6], w[5], w[4]});
    t_gin1[41] = ({W_GIN{h[88]}} & {w[11], w[10], w[9], w[8]});
    t_gin2[18] = ({W_GIN{h[88]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[68] = ({3{h[88]}} & 3'd3);
    t_f_rd[58] = ({W_F_RD{h[88]}} & {w[7], w[6], w[5], w[4]});
    t_f_rs0[37] = ({W_F_RS0{h[88]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs1[23] = ({W_F_RS1{h[88]}} & {w[15], w[14], w[13], w[12]});
    // CVT_SEXT
    t_opcode[89] = ({W_OPCODE{h[89]}} & OP_CVT_SEXT);
    t_format[89] = ({W_FMT{h[89]}} & FMT_A);
    t_bytes[89] = ({3{h[89]}} & 3'd4);
    t_attr[89] = ({W_ATTR{h[89]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[89] = ({W_INFO{h[89]}} & 46'h3ffffffffc40);
    t_gdst_v[68] = h[89];
    t_gdst[68] = ({W_GDST{h[89]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[69] = ({W_GIN{h[89]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[42] = ({W_GIN{h[89]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[19] = ({W_GIN{h[89]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[69] = ({3{h[89]}} & 3'd3);
    t_f_rd[59] = ({W_F_RD{h[89]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[38] = ({W_F_RS0{h[89]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[24] = ({W_F_RS1{h[89]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[14] = ({W_F_RS2{h[89]}} & {w[26], w[25], w[24], w[23]});
    // ADDI_P
    t_opcode[90] = ({W_OPCODE{h[90]}} & OP_ADDI_P);
    t_format[90] = ({W_FMT{h[90]}} & FMT_BP);
    t_bytes[90] = ({3{h[90]}} & 3'd4);
    t_attr[90] = ({W_ATTR{h[90]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[90] = ({W_INFO{h[90]}} & 46'h3ffffc07fc00);
    t_gdst_v[69] = h[90];
    t_gdst[69] = ({W_GDST{h[90]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[23] = ({W_QUAL{h[90]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[70] = ({W_GIN{h[90]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[49] = ({W_DIMM{h[90]}} & {{23{w[31]}}, {w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[70] = ({3{h[90]}} & 3'd1);
    t_qual_n[23] = ({2{h[90]}} & 2'd1);
    t_imm_n[49] = ({2{h[90]}} & 2'd1);
    t_f_rd[60] = ({W_F_RD{h[90]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[39] = ({W_F_RS0{h[90]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[15] = ({W_F_IMM{h[90]}} & {23'b0, w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pq[18] = ({W_F_PQ{h[90]}} & {w[29], w[28], w[27]});
    // MOV_P
    t_opcode[91] = ({W_OPCODE{h[91]}} & OP_MOV_P);
    t_format[91] = ({W_FMT{h[91]}} & FMT_AP);
    t_bytes[91] = ({3{h[91]}} & 3'd4);
    t_attr[91] = ({W_ATTR{h[91]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[91] = ({W_INFO{h[91]}} & 46'h3ffffffffc80);
    t_gdst_v[70] = h[91];
    t_gdst[70] = ({W_GDST{h[91]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[71] = ({W_GIN{h[91]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[24] = ({W_QUAL{h[91]}} & {1'b0, w[29], w[28], w[27]});
    t_gin1[43] = ({W_GIN{h[91]}} & {w[18], w[17], w[16], w[15]});
    t_gin2[20] = ({W_GIN{h[91]}} & {w[22], w[21], w[20], w[19]});
    t_gin3[0] = ({W_GIN{h[91]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[71] = ({3{h[91]}} & 3'd4);
    t_qual_n[24] = ({2{h[91]}} & 2'd1);
    t_f_rd[61] = ({W_F_RD{h[91]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[40] = ({W_F_RS0{h[91]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[25] = ({W_F_RS1{h[91]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[15] = ({W_F_RS2{h[91]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[19] = ({W_F_PQ{h[91]}} & {w[29], w[28], w[27]});
    // SETP_LT_NP
    t_opcode[92] = ({W_OPCODE{h[92]}} & OP_SETP_LT_NP);
    t_format[92] = ({W_FMT{h[92]}} & FMT_CU);
    t_bytes[92] = ({3{h[92]}} & 3'd4);
    t_attr[92] = ({W_ATTR{h[92]}} & {4'h0, 3'h2, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[92] = ({W_INFO{h[92]}} & 46'h3ffffffffc00);
    t_pdst_v[10] = h[92];
    t_pdst[10] = ({W_PDST{h[92]}} & {w[31], w[30]});
    t_gdst_v[71] = h[92];
    t_gdst[71] = ({W_GDST{h[92]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[72] = ({W_GIN{h[92]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[44] = ({W_GIN{h[92]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[72] = ({3{h[92]}} & 3'd2);
    t_f_rd[62] = ({W_F_RD{h[92]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[41] = ({W_F_RS0{h[92]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[26] = ({W_F_RS1{h[92]}} & {w[22], w[21], w[20], w[19]});
    t_f_pd[10] = ({W_F_PD{h[92]}} & {w[31], w[30]});
    // SETP_NE_NP
    t_opcode[93] = ({W_OPCODE{h[93]}} & OP_SETP_NE_NP);
    t_format[93] = ({W_FMT{h[93]}} & FMT_CU);
    t_bytes[93] = ({3{h[93]}} & 3'd4);
    t_attr[93] = ({W_ATTR{h[93]}} & {4'h0, 3'h2, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[93] = ({W_INFO{h[93]}} & 46'h3ffffffffc00);
    t_pdst_v[11] = h[93];
    t_pdst[11] = ({W_PDST{h[93]}} & {w[31], w[30]});
    t_gdst_v[72] = h[93];
    t_gdst[72] = ({W_GDST{h[93]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[73] = ({W_GIN{h[93]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[45] = ({W_GIN{h[93]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[73] = ({3{h[93]}} & 3'd2);
    t_f_rd[63] = ({W_F_RD{h[93]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[42] = ({W_F_RS0{h[93]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[27] = ({W_F_RS1{h[93]}} & {w[22], w[21], w[20], w[19]});
    t_f_pd[11] = ({W_F_PD{h[93]}} & {w[31], w[30]});
    // SETP_EQ_NPI
    t_opcode[94] = ({W_OPCODE{h[94]}} & OP_SETP_EQ_NPI);
    t_format[94] = ({W_FMT{h[94]}} & FMT_CU);
    t_bytes[94] = ({3{h[94]}} & 3'd4);
    t_attr[94] = ({W_ATTR{h[94]}} & {4'h0, 3'h1, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[94] = ({W_INFO{h[94]}} & 46'h3ffffc07fc00);
    t_pdst_v[12] = h[94];
    t_pdst[12] = ({W_PDST{h[94]}} & {w[31], w[30]});
    t_gdst_v[73] = h[94];
    t_gdst[73] = ({W_GDST{h[94]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[74] = ({W_GIN{h[94]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[50] = ({W_DIMM{h[94]}} & {{25{w[26]}}, {w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[74] = ({3{h[94]}} & 3'd1);
    t_imm_n[50] = ({2{h[94]}} & 2'd1);
    t_f_rd[64] = ({W_F_RD{h[94]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[43] = ({W_F_RS0{h[94]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[16] = ({W_F_IMM{h[94]}} & {25'b0, w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pd[12] = ({W_F_PD{h[94]}} & {w[31], w[30]});
    // SETP_NE_NPI
    t_opcode[95] = ({W_OPCODE{h[95]}} & OP_SETP_NE_NPI);
    t_format[95] = ({W_FMT{h[95]}} & FMT_CU);
    t_bytes[95] = ({3{h[95]}} & 3'd4);
    t_attr[95] = ({W_ATTR{h[95]}} & {4'h0, 3'h1, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[95] = ({W_INFO{h[95]}} & 46'h3ffffc07fc00);
    t_pdst_v[13] = h[95];
    t_pdst[13] = ({W_PDST{h[95]}} & {w[31], w[30]});
    t_gdst_v[74] = h[95];
    t_gdst[74] = ({W_GDST{h[95]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[75] = ({W_GIN{h[95]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[51] = ({W_DIMM{h[95]}} & {{25{w[26]}}, {w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[75] = ({3{h[95]}} & 3'd1);
    t_imm_n[51] = ({2{h[95]}} & 2'd1);
    t_f_rd[65] = ({W_F_RD{h[95]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[44] = ({W_F_RS0{h[95]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[17] = ({W_F_IMM{h[95]}} & {25'b0, w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pd[13] = ({W_F_PD{h[95]}} & {w[31], w[30]});
    // SETP_LT_U_NPI
    t_opcode[96] = ({W_OPCODE{h[96]}} & OP_SETP_LT_U_NPI);
    t_format[96] = ({W_FMT{h[96]}} & FMT_CU);
    t_bytes[96] = ({3{h[96]}} & 3'd4);
    t_attr[96] = ({W_ATTR{h[96]}} & {4'h0, 3'h1, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[96] = ({W_INFO{h[96]}} & 46'h3ffffc07fc00);
    t_pdst_v[14] = h[96];
    t_pdst[14] = ({W_PDST{h[96]}} & {w[31], w[30]});
    t_gdst_v[75] = h[96];
    t_gdst[75] = ({W_GDST{h[96]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[76] = ({W_GIN{h[96]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[52] = ({W_DIMM{h[96]}} & {{25{w[26]}}, {w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[76] = ({3{h[96]}} & 3'd1);
    t_imm_n[52] = ({2{h[96]}} & 2'd1);
    t_f_rd[66] = ({W_F_RD{h[96]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[45] = ({W_F_RS0{h[96]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[18] = ({W_F_IMM{h[96]}} & {25'b0, w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pd[14] = ({W_F_PD{h[96]}} & {w[31], w[30]});
    // PAND
    t_opcode[97] = ({W_OPCODE{h[97]}} & OP_PAND);
    t_format[97] = ({W_FMT{h[97]}} & FMT_KPLOG);
    t_bytes[97] = ({3{h[97]}} & 3'd2);
    t_attr[97] = ({W_ATTR{h[97]}} & {4'h5, 3'h0, 1'h0, 1'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h15200, 3'h1});
    t_info[97] = ({W_INFO{h[97]}} & 46'h3ffffffffc00);
    t_pdst_v[15] = h[97];
    t_pdst[15] = ({W_PDST{h[97]}} & {w[9], w[8]});
    t_qual0[25] = ({W_QUAL{h[97]}} & {1'b0, w[12], w[11], w[10]});
    t_qual1[4] = ({W_QUAL{h[97]}} & {1'b0, w[15], w[14], w[13]});
    t_qual_n[25] = ({2{h[97]}} & 2'd2);
    t_f_pd[15] = ({W_F_PD{h[97]}} & {w[9], w[8]});
    t_f_ps0[1] = ({W_F_PS0{h[97]}} & {w[12], w[11], w[10]});
    t_f_ps1[1] = ({W_F_PS1{h[97]}} & {w[15], w[14], w[13]});
    // BRA
    t_opcode[98] = ({W_OPCODE{h[98]}} & OP_BRA);
    t_format[98] = ({W_FMT{h[98]}} & FMT_EBRA);
    t_bytes[98] = ({3{h[98]}} & 3'd4);
    t_attr[98] = ({W_ATTR{h[98]}} & {4'h3, 3'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h2, 22'h1040, 3'h0});
    t_info[98] = ({W_INFO{h[98]}} & 46'h3ffffffffc00);
    t_imm0[53] = ({W_DIMM{h[98]}} & {{12{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15], w[14], w[13], w[12], w[11]}});
    t_imm_n[53] = ({2{h[98]}} & 2'd1);
    t_f_off[11] = ({W_F_OFF{h[98]}} & {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15], w[14], w[13], w[12], w[11]});
    // CALL
    t_opcode[99] = ({W_OPCODE{h[99]}} & OP_CALL);
    t_format[99] = ({W_FMT{h[99]}} & FMT_ECALL);
    t_bytes[99] = ({3{h[99]}} & 3'd4);
    t_attr[99] = ({W_ATTR{h[99]}} & {4'h3, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h2, 22'h1440, 3'h6});
    t_info[99] = ({W_INFO{h[99]}} & 46'h3ffffffffc00);
    t_gdst_v[76] = h[99];
    t_gdst[76] = ({W_GDST{h[99]}} & {w[14], w[13], w[12], w[11]});
    t_imm0[54] = ({W_DIMM{h[99]}} & {{16{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]}});
    t_imm_n[54] = ({2{h[99]}} & 2'd1);
    t_f_rd[67] = ({W_F_RD{h[99]}} & {w[14], w[13], w[12], w[11]});
    t_f_off[12] = ({W_F_OFF{h[99]}} & {4'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15]});
    // C_RET
    t_opcode[100] = ({W_OPCODE{h[100]}} & OP_C_RET);
    t_format[100] = ({W_FMT{h[100]}} & FMT_KRAW);
    t_bytes[100] = ({3{h[100]}} & 3'd2);
    t_attr[100] = ({W_ATTR{h[100]}} & {4'h3, 3'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h1, 2'h0, 1'h0, 2'h0, 3'h3, 22'h81040, 3'h0});
    t_info[100] = ({W_INFO{h[100]}} & 46'h3ffffffffc00);
    t_imm0[55] = ({W_DIMM{h[100]}} & {25'b0, w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    t_imm_n[55] = ({2{h[100]}} & 2'd1);
    t_f_payload[4] = ({W_F_PAYLOAD{h[100]}} & {w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    // C_CHWIDTH
    t_opcode[101] = ({W_OPCODE{h[101]}} & OP_C_CHWIDTH);
    t_format[101] = ({W_FMT{h[101]}} & FMT_KCHW);
    t_bytes[101] = ({3{h[101]}} & 3'd2);
    t_attr[101] = ({W_ATTR{h[101]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h1, 1'h0, 2'h0, 3'h7, 22'h409, 3'h0});
    t_info[101] = ({W_INFO{h[101]}} & 46'h3ffffffffc00);
    t_gin0[77] = ({W_GIN{h[101]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[56] = ({W_DIMM{h[101]}} & {31'b0, w[13], w[12]});
    t_gin_n[77] = ({3{h[101]}} & 3'd1);
    t_imm_n[56] = ({2{h[101]}} & 2'd1);
    t_f_rd[68] = ({W_F_RD{h[101]}} & {w[11], w[10], w[9], w[8]});
    t_f_width[0] = ({W_F_WIDTH{h[101]}} & {w[13], w[12]});
    // CHWIDTH_MULTI
    t_opcode[102] = ({W_OPCODE{h[102]}} & OP_CHWIDTH_MULTI);
    t_format[102] = ({W_FMT{h[102]}} & FMT_ICHW);
    t_bytes[102] = ({3{h[102]}} & 3'd4);
    t_attr[102] = ({W_ATTR{h[102]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h2, 1'h0, 2'h2, 3'h7, 22'h409, 3'h0});
    t_info[102] = ({W_INFO{h[102]}} & 46'h3ffffffffc00);
    t_imm0[57] = ({W_DIMM{h[102]}} & {17'b0, w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    t_imm1[10] = ({W_DIMM{h[102]}} & {31'b0, w[25], w[24]});
    t_imm_n[57] = ({2{h[102]}} & 2'd2);
    t_f_regmask[0] = ({W_F_REGMASK{h[102]}} & {w[23], w[22], w[21], w[20], w[19], w[18], w[17], w[16], w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    t_f_width[1] = ({W_F_WIDTH{h[102]}} & {w[25], w[24]});
    // LD_SHARED
    t_opcode[103] = ({W_OPCODE{h[103]}} & OP_LD_SHARED);
    t_format[103] = ({W_FMT{h[103]}} & FMT_D);
    t_bytes[103] = ({3{h[103]}} & 3'd4);
    t_attr[103] = ({W_ATTR{h[103]}} & {4'h1, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[103] = ({W_INFO{h[103]}} & 46'h3fc3ffffc00);
    t_gdst_v[77] = h[103];
    t_gdst[77] = ({W_GDST{h[103]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[78] = ({W_GIN{h[103]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[58] = ({W_DIMM{h[103]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[78] = ({3{h[103]}} & 3'd1);
    t_imm_n[58] = ({2{h[103]}} & 2'd1);
    t_f_rdata[19] = ({W_F_RDATA{h[103]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[13] = ({W_F_RBASE{h[103]}} & {w[18], w[17], w[16], w[15]});
    t_f_off[13] = ({W_F_OFF{h[103]}} & {8'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // ATOM_ADD_G
    t_opcode[104] = ({W_OPCODE{h[104]}} & OP_ATOM_ADD_G);
    t_format[104] = ({W_FMT{h[104]}} & FMT_M);
    t_bytes[104] = ({3{h[104]}} & 3'd4);
    t_attr[104] = ({W_ATTR{h[104]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[104] = ({W_INFO{h[104]}} & 46'h4843fffc00);
    t_gdst_v[78] = h[104];
    t_gdst[78] = ({W_GDST{h[104]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[79] = ({W_GIN{h[104]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[46] = ({W_GIN{h[104]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[59] = ({W_DIMM{h[104]}} & {32'b0, w[27]});
    t_imm1[11] = ({W_DIMM{h[104]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[21] = ({W_GIN{h[104]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[79] = ({3{h[104]}} & 3'd3);
    t_imm_n[59] = ({2{h[104]}} & 2'd2);
    t_f_rd[69] = ({W_F_RD{h[104]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[14] = ({W_F_RBASE{h[104]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[28] = ({W_F_RS1{h[104]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[10] = ({W_F_RINDEX{h[104]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[10] = ({W_F_SCALE{h[104]}} & w[27]);
    t_f_disp[10] = ({W_F_DISP{h[104]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_MIN_S_G
    t_opcode[105] = ({W_OPCODE{h[105]}} & OP_ATOM_MIN_S_G);
    t_format[105] = ({W_FMT{h[105]}} & FMT_M);
    t_bytes[105] = ({3{h[105]}} & 3'd4);
    t_attr[105] = ({W_ATTR{h[105]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[105] = ({W_INFO{h[105]}} & 46'h4843fffc00);
    t_gdst_v[79] = h[105];
    t_gdst[79] = ({W_GDST{h[105]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[80] = ({W_GIN{h[105]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[47] = ({W_GIN{h[105]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[60] = ({W_DIMM{h[105]}} & {32'b0, w[27]});
    t_imm1[12] = ({W_DIMM{h[105]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[22] = ({W_GIN{h[105]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[80] = ({3{h[105]}} & 3'd3);
    t_imm_n[60] = ({2{h[105]}} & 2'd2);
    t_f_rd[70] = ({W_F_RD{h[105]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[15] = ({W_F_RBASE{h[105]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[29] = ({W_F_RS1{h[105]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[11] = ({W_F_RINDEX{h[105]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[11] = ({W_F_SCALE{h[105]}} & w[27]);
    t_f_disp[11] = ({W_F_DISP{h[105]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_MIN_U_G
    t_opcode[106] = ({W_OPCODE{h[106]}} & OP_ATOM_MIN_U_G);
    t_format[106] = ({W_FMT{h[106]}} & FMT_M);
    t_bytes[106] = ({3{h[106]}} & 3'd4);
    t_attr[106] = ({W_ATTR{h[106]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[106] = ({W_INFO{h[106]}} & 46'h4843fffc00);
    t_gdst_v[80] = h[106];
    t_gdst[80] = ({W_GDST{h[106]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[81] = ({W_GIN{h[106]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[48] = ({W_GIN{h[106]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[61] = ({W_DIMM{h[106]}} & {32'b0, w[27]});
    t_imm1[13] = ({W_DIMM{h[106]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[23] = ({W_GIN{h[106]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[81] = ({3{h[106]}} & 3'd3);
    t_imm_n[61] = ({2{h[106]}} & 2'd2);
    t_f_rd[71] = ({W_F_RD{h[106]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[16] = ({W_F_RBASE{h[106]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[30] = ({W_F_RS1{h[106]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[12] = ({W_F_RINDEX{h[106]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[12] = ({W_F_SCALE{h[106]}} & w[27]);
    t_f_disp[12] = ({W_F_DISP{h[106]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_MAX_S_G
    t_opcode[107] = ({W_OPCODE{h[107]}} & OP_ATOM_MAX_S_G);
    t_format[107] = ({W_FMT{h[107]}} & FMT_M);
    t_bytes[107] = ({3{h[107]}} & 3'd4);
    t_attr[107] = ({W_ATTR{h[107]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[107] = ({W_INFO{h[107]}} & 46'h4843fffc00);
    t_gdst_v[81] = h[107];
    t_gdst[81] = ({W_GDST{h[107]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[82] = ({W_GIN{h[107]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[49] = ({W_GIN{h[107]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[62] = ({W_DIMM{h[107]}} & {32'b0, w[27]});
    t_imm1[14] = ({W_DIMM{h[107]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[24] = ({W_GIN{h[107]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[82] = ({3{h[107]}} & 3'd3);
    t_imm_n[62] = ({2{h[107]}} & 2'd2);
    t_f_rd[72] = ({W_F_RD{h[107]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[17] = ({W_F_RBASE{h[107]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[31] = ({W_F_RS1{h[107]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[13] = ({W_F_RINDEX{h[107]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[13] = ({W_F_SCALE{h[107]}} & w[27]);
    t_f_disp[13] = ({W_F_DISP{h[107]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_MAX_U_G
    t_opcode[108] = ({W_OPCODE{h[108]}} & OP_ATOM_MAX_U_G);
    t_format[108] = ({W_FMT{h[108]}} & FMT_M);
    t_bytes[108] = ({3{h[108]}} & 3'd4);
    t_attr[108] = ({W_ATTR{h[108]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[108] = ({W_INFO{h[108]}} & 46'h4843fffc00);
    t_gdst_v[82] = h[108];
    t_gdst[82] = ({W_GDST{h[108]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[83] = ({W_GIN{h[108]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[50] = ({W_GIN{h[108]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[63] = ({W_DIMM{h[108]}} & {32'b0, w[27]});
    t_imm1[15] = ({W_DIMM{h[108]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[25] = ({W_GIN{h[108]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[83] = ({3{h[108]}} & 3'd3);
    t_imm_n[63] = ({2{h[108]}} & 2'd2);
    t_f_rd[73] = ({W_F_RD{h[108]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[18] = ({W_F_RBASE{h[108]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[32] = ({W_F_RS1{h[108]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[14] = ({W_F_RINDEX{h[108]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[14] = ({W_F_SCALE{h[108]}} & w[27]);
    t_f_disp[14] = ({W_F_DISP{h[108]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_AND_G
    t_opcode[109] = ({W_OPCODE{h[109]}} & OP_ATOM_AND_G);
    t_format[109] = ({W_FMT{h[109]}} & FMT_M);
    t_bytes[109] = ({3{h[109]}} & 3'd4);
    t_attr[109] = ({W_ATTR{h[109]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[109] = ({W_INFO{h[109]}} & 46'h4843fffc00);
    t_gdst_v[83] = h[109];
    t_gdst[83] = ({W_GDST{h[109]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[84] = ({W_GIN{h[109]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[51] = ({W_GIN{h[109]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[64] = ({W_DIMM{h[109]}} & {32'b0, w[27]});
    t_imm1[16] = ({W_DIMM{h[109]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[26] = ({W_GIN{h[109]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[84] = ({3{h[109]}} & 3'd3);
    t_imm_n[64] = ({2{h[109]}} & 2'd2);
    t_f_rd[74] = ({W_F_RD{h[109]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[19] = ({W_F_RBASE{h[109]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[33] = ({W_F_RS1{h[109]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[15] = ({W_F_RINDEX{h[109]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[15] = ({W_F_SCALE{h[109]}} & w[27]);
    t_f_disp[15] = ({W_F_DISP{h[109]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_OR_G
    t_opcode[110] = ({W_OPCODE{h[110]}} & OP_ATOM_OR_G);
    t_format[110] = ({W_FMT{h[110]}} & FMT_M);
    t_bytes[110] = ({3{h[110]}} & 3'd4);
    t_attr[110] = ({W_ATTR{h[110]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[110] = ({W_INFO{h[110]}} & 46'h4843fffc00);
    t_gdst_v[84] = h[110];
    t_gdst[84] = ({W_GDST{h[110]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[85] = ({W_GIN{h[110]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[52] = ({W_GIN{h[110]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[65] = ({W_DIMM{h[110]}} & {32'b0, w[27]});
    t_imm1[17] = ({W_DIMM{h[110]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[27] = ({W_GIN{h[110]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[85] = ({3{h[110]}} & 3'd3);
    t_imm_n[65] = ({2{h[110]}} & 2'd2);
    t_f_rd[75] = ({W_F_RD{h[110]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[20] = ({W_F_RBASE{h[110]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[34] = ({W_F_RS1{h[110]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[16] = ({W_F_RINDEX{h[110]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[16] = ({W_F_SCALE{h[110]}} & w[27]);
    t_f_disp[16] = ({W_F_DISP{h[110]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_XOR_G
    t_opcode[111] = ({W_OPCODE{h[111]}} & OP_ATOM_XOR_G);
    t_format[111] = ({W_FMT{h[111]}} & FMT_M);
    t_bytes[111] = ({3{h[111]}} & 3'd4);
    t_attr[111] = ({W_ATTR{h[111]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[111] = ({W_INFO{h[111]}} & 46'h4843fffc00);
    t_gdst_v[85] = h[111];
    t_gdst[85] = ({W_GDST{h[111]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[86] = ({W_GIN{h[111]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[53] = ({W_GIN{h[111]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[66] = ({W_DIMM{h[111]}} & {32'b0, w[27]});
    t_imm1[18] = ({W_DIMM{h[111]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[28] = ({W_GIN{h[111]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[86] = ({3{h[111]}} & 3'd3);
    t_imm_n[66] = ({2{h[111]}} & 2'd2);
    t_f_rd[76] = ({W_F_RD{h[111]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[21] = ({W_F_RBASE{h[111]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[35] = ({W_F_RS1{h[111]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[17] = ({W_F_RINDEX{h[111]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[17] = ({W_F_SCALE{h[111]}} & w[27]);
    t_f_disp[17] = ({W_F_DISP{h[111]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_EXCH_G
    t_opcode[112] = ({W_OPCODE{h[112]}} & OP_ATOM_EXCH_G);
    t_format[112] = ({W_FMT{h[112]}} & FMT_M);
    t_bytes[112] = ({3{h[112]}} & 3'd4);
    t_attr[112] = ({W_ATTR{h[112]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[112] = ({W_INFO{h[112]}} & 46'h4843fffc00);
    t_gdst_v[86] = h[112];
    t_gdst[86] = ({W_GDST{h[112]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[87] = ({W_GIN{h[112]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[54] = ({W_GIN{h[112]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[67] = ({W_DIMM{h[112]}} & {32'b0, w[27]});
    t_imm1[19] = ({W_DIMM{h[112]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[29] = ({W_GIN{h[112]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[87] = ({3{h[112]}} & 3'd3);
    t_imm_n[67] = ({2{h[112]}} & 2'd2);
    t_f_rd[77] = ({W_F_RD{h[112]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[22] = ({W_F_RBASE{h[112]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[36] = ({W_F_RS1{h[112]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[18] = ({W_F_RINDEX{h[112]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[18] = ({W_F_SCALE{h[112]}} & w[27]);
    t_f_disp[18] = ({W_F_DISP{h[112]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_ADD_S
    t_opcode[113] = ({W_OPCODE{h[113]}} & OP_ATOM_ADD_S);
    t_format[113] = ({W_FMT{h[113]}} & FMT_M);
    t_bytes[113] = ({3{h[113]}} & 3'd4);
    t_attr[113] = ({W_ATTR{h[113]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[113] = ({W_INFO{h[113]}} & 46'h4843fffc00);
    t_gdst_v[87] = h[113];
    t_gdst[87] = ({W_GDST{h[113]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[88] = ({W_GIN{h[113]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[55] = ({W_GIN{h[113]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[68] = ({W_DIMM{h[113]}} & {32'b0, w[27]});
    t_imm1[20] = ({W_DIMM{h[113]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[30] = ({W_GIN{h[113]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[88] = ({3{h[113]}} & 3'd3);
    t_imm_n[68] = ({2{h[113]}} & 2'd2);
    t_f_rd[78] = ({W_F_RD{h[113]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[23] = ({W_F_RBASE{h[113]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[37] = ({W_F_RS1{h[113]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[19] = ({W_F_RINDEX{h[113]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[19] = ({W_F_SCALE{h[113]}} & w[27]);
    t_f_disp[19] = ({W_F_DISP{h[113]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_MIN_S_S
    t_opcode[114] = ({W_OPCODE{h[114]}} & OP_ATOM_MIN_S_S);
    t_format[114] = ({W_FMT{h[114]}} & FMT_M);
    t_bytes[114] = ({3{h[114]}} & 3'd4);
    t_attr[114] = ({W_ATTR{h[114]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[114] = ({W_INFO{h[114]}} & 46'h4843fffc00);
    t_gdst_v[88] = h[114];
    t_gdst[88] = ({W_GDST{h[114]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[89] = ({W_GIN{h[114]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[56] = ({W_GIN{h[114]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[69] = ({W_DIMM{h[114]}} & {32'b0, w[27]});
    t_imm1[21] = ({W_DIMM{h[114]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[31] = ({W_GIN{h[114]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[89] = ({3{h[114]}} & 3'd3);
    t_imm_n[69] = ({2{h[114]}} & 2'd2);
    t_f_rd[79] = ({W_F_RD{h[114]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[24] = ({W_F_RBASE{h[114]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[38] = ({W_F_RS1{h[114]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[20] = ({W_F_RINDEX{h[114]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[20] = ({W_F_SCALE{h[114]}} & w[27]);
    t_f_disp[20] = ({W_F_DISP{h[114]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_MIN_U_S
    t_opcode[115] = ({W_OPCODE{h[115]}} & OP_ATOM_MIN_U_S);
    t_format[115] = ({W_FMT{h[115]}} & FMT_M);
    t_bytes[115] = ({3{h[115]}} & 3'd4);
    t_attr[115] = ({W_ATTR{h[115]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[115] = ({W_INFO{h[115]}} & 46'h4843fffc00);
    t_gdst_v[89] = h[115];
    t_gdst[89] = ({W_GDST{h[115]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[90] = ({W_GIN{h[115]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[57] = ({W_GIN{h[115]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[70] = ({W_DIMM{h[115]}} & {32'b0, w[27]});
    t_imm1[22] = ({W_DIMM{h[115]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[32] = ({W_GIN{h[115]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[90] = ({3{h[115]}} & 3'd3);
    t_imm_n[70] = ({2{h[115]}} & 2'd2);
    t_f_rd[80] = ({W_F_RD{h[115]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[25] = ({W_F_RBASE{h[115]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[39] = ({W_F_RS1{h[115]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[21] = ({W_F_RINDEX{h[115]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[21] = ({W_F_SCALE{h[115]}} & w[27]);
    t_f_disp[21] = ({W_F_DISP{h[115]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_MAX_S_S
    t_opcode[116] = ({W_OPCODE{h[116]}} & OP_ATOM_MAX_S_S);
    t_format[116] = ({W_FMT{h[116]}} & FMT_M);
    t_bytes[116] = ({3{h[116]}} & 3'd4);
    t_attr[116] = ({W_ATTR{h[116]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[116] = ({W_INFO{h[116]}} & 46'h4843fffc00);
    t_gdst_v[90] = h[116];
    t_gdst[90] = ({W_GDST{h[116]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[91] = ({W_GIN{h[116]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[58] = ({W_GIN{h[116]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[71] = ({W_DIMM{h[116]}} & {32'b0, w[27]});
    t_imm1[23] = ({W_DIMM{h[116]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[33] = ({W_GIN{h[116]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[91] = ({3{h[116]}} & 3'd3);
    t_imm_n[71] = ({2{h[116]}} & 2'd2);
    t_f_rd[81] = ({W_F_RD{h[116]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[26] = ({W_F_RBASE{h[116]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[40] = ({W_F_RS1{h[116]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[22] = ({W_F_RINDEX{h[116]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[22] = ({W_F_SCALE{h[116]}} & w[27]);
    t_f_disp[22] = ({W_F_DISP{h[116]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_MAX_U_S
    t_opcode[117] = ({W_OPCODE{h[117]}} & OP_ATOM_MAX_U_S);
    t_format[117] = ({W_FMT{h[117]}} & FMT_M);
    t_bytes[117] = ({3{h[117]}} & 3'd4);
    t_attr[117] = ({W_ATTR{h[117]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[117] = ({W_INFO{h[117]}} & 46'h4843fffc00);
    t_gdst_v[91] = h[117];
    t_gdst[91] = ({W_GDST{h[117]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[92] = ({W_GIN{h[117]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[59] = ({W_GIN{h[117]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[72] = ({W_DIMM{h[117]}} & {32'b0, w[27]});
    t_imm1[24] = ({W_DIMM{h[117]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[34] = ({W_GIN{h[117]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[92] = ({3{h[117]}} & 3'd3);
    t_imm_n[72] = ({2{h[117]}} & 2'd2);
    t_f_rd[82] = ({W_F_RD{h[117]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[27] = ({W_F_RBASE{h[117]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[41] = ({W_F_RS1{h[117]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[23] = ({W_F_RINDEX{h[117]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[23] = ({W_F_SCALE{h[117]}} & w[27]);
    t_f_disp[23] = ({W_F_DISP{h[117]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_AND_S
    t_opcode[118] = ({W_OPCODE{h[118]}} & OP_ATOM_AND_S);
    t_format[118] = ({W_FMT{h[118]}} & FMT_M);
    t_bytes[118] = ({3{h[118]}} & 3'd4);
    t_attr[118] = ({W_ATTR{h[118]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[118] = ({W_INFO{h[118]}} & 46'h4843fffc00);
    t_gdst_v[92] = h[118];
    t_gdst[92] = ({W_GDST{h[118]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[93] = ({W_GIN{h[118]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[60] = ({W_GIN{h[118]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[73] = ({W_DIMM{h[118]}} & {32'b0, w[27]});
    t_imm1[25] = ({W_DIMM{h[118]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[35] = ({W_GIN{h[118]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[93] = ({3{h[118]}} & 3'd3);
    t_imm_n[73] = ({2{h[118]}} & 2'd2);
    t_f_rd[83] = ({W_F_RD{h[118]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[28] = ({W_F_RBASE{h[118]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[42] = ({W_F_RS1{h[118]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[24] = ({W_F_RINDEX{h[118]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[24] = ({W_F_SCALE{h[118]}} & w[27]);
    t_f_disp[24] = ({W_F_DISP{h[118]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_OR_S
    t_opcode[119] = ({W_OPCODE{h[119]}} & OP_ATOM_OR_S);
    t_format[119] = ({W_FMT{h[119]}} & FMT_M);
    t_bytes[119] = ({3{h[119]}} & 3'd4);
    t_attr[119] = ({W_ATTR{h[119]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[119] = ({W_INFO{h[119]}} & 46'h4843fffc00);
    t_gdst_v[93] = h[119];
    t_gdst[93] = ({W_GDST{h[119]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[94] = ({W_GIN{h[119]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[61] = ({W_GIN{h[119]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[74] = ({W_DIMM{h[119]}} & {32'b0, w[27]});
    t_imm1[26] = ({W_DIMM{h[119]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[36] = ({W_GIN{h[119]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[94] = ({3{h[119]}} & 3'd3);
    t_imm_n[74] = ({2{h[119]}} & 2'd2);
    t_f_rd[84] = ({W_F_RD{h[119]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[29] = ({W_F_RBASE{h[119]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[43] = ({W_F_RS1{h[119]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[25] = ({W_F_RINDEX{h[119]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[25] = ({W_F_SCALE{h[119]}} & w[27]);
    t_f_disp[25] = ({W_F_DISP{h[119]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_XOR_S
    t_opcode[120] = ({W_OPCODE{h[120]}} & OP_ATOM_XOR_S);
    t_format[120] = ({W_FMT{h[120]}} & FMT_M);
    t_bytes[120] = ({3{h[120]}} & 3'd4);
    t_attr[120] = ({W_ATTR{h[120]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[120] = ({W_INFO{h[120]}} & 46'h4843fffc00);
    t_gdst_v[94] = h[120];
    t_gdst[94] = ({W_GDST{h[120]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[95] = ({W_GIN{h[120]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[62] = ({W_GIN{h[120]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[75] = ({W_DIMM{h[120]}} & {32'b0, w[27]});
    t_imm1[27] = ({W_DIMM{h[120]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[37] = ({W_GIN{h[120]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[95] = ({3{h[120]}} & 3'd3);
    t_imm_n[75] = ({2{h[120]}} & 2'd2);
    t_f_rd[85] = ({W_F_RD{h[120]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[30] = ({W_F_RBASE{h[120]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[44] = ({W_F_RS1{h[120]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[26] = ({W_F_RINDEX{h[120]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[26] = ({W_F_SCALE{h[120]}} & w[27]);
    t_f_disp[26] = ({W_F_DISP{h[120]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_EXCH_S
    t_opcode[121] = ({W_OPCODE{h[121]}} & OP_ATOM_EXCH_S);
    t_format[121] = ({W_FMT{h[121]}} & FMT_M);
    t_bytes[121] = ({3{h[121]}} & 3'd4);
    t_attr[121] = ({W_ATTR{h[121]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[121] = ({W_INFO{h[121]}} & 46'h4843fffc00);
    t_gdst_v[95] = h[121];
    t_gdst[95] = ({W_GDST{h[121]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[96] = ({W_GIN{h[121]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[63] = ({W_GIN{h[121]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[76] = ({W_DIMM{h[121]}} & {32'b0, w[27]});
    t_imm1[28] = ({W_DIMM{h[121]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[38] = ({W_GIN{h[121]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[96] = ({3{h[121]}} & 3'd3);
    t_imm_n[76] = ({2{h[121]}} & 2'd2);
    t_f_rd[86] = ({W_F_RD{h[121]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[31] = ({W_F_RBASE{h[121]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[45] = ({W_F_RS1{h[121]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[27] = ({W_F_RINDEX{h[121]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[27] = ({W_F_SCALE{h[121]}} & w[27]);
    t_f_disp[27] = ({W_F_DISP{h[121]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_ADD_F_G
    t_opcode[122] = ({W_OPCODE{h[122]}} & OP_ATOM_ADD_F_G);
    t_format[122] = ({W_FMT{h[122]}} & FMT_M);
    t_bytes[122] = ({3{h[122]}} & 3'd4);
    t_attr[122] = ({W_ATTR{h[122]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[122] = ({W_INFO{h[122]}} & 46'h4843fffc00);
    t_gdst_v[96] = h[122];
    t_gdst[96] = ({W_GDST{h[122]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[97] = ({W_GIN{h[122]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[64] = ({W_GIN{h[122]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[77] = ({W_DIMM{h[122]}} & {32'b0, w[27]});
    t_imm1[29] = ({W_DIMM{h[122]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[39] = ({W_GIN{h[122]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[97] = ({3{h[122]}} & 3'd3);
    t_imm_n[77] = ({2{h[122]}} & 2'd2);
    t_f_rd[87] = ({W_F_RD{h[122]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[32] = ({W_F_RBASE{h[122]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[46] = ({W_F_RS1{h[122]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[28] = ({W_F_RINDEX{h[122]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[28] = ({W_F_SCALE{h[122]}} & w[27]);
    t_f_disp[28] = ({W_F_DISP{h[122]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // ATOM_ADD_F_S
    t_opcode[123] = ({W_OPCODE{h[123]}} & OP_ATOM_ADD_F_S);
    t_format[123] = ({W_FMT{h[123]}} & FMT_M);
    t_bytes[123] = ({3{h[123]}} & 3'd4);
    t_attr[123] = ({W_ATTR{h[123]}} & {4'ha, 3'h3, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha503, 3'h0});
    t_info[123] = ({W_INFO{h[123]}} & 46'h4843fffc00);
    t_gdst_v[97] = h[123];
    t_gdst[97] = ({W_GDST{h[123]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[98] = ({W_GIN{h[123]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[65] = ({W_GIN{h[123]}} & {w[26], w[25], w[24], w[23]});
    t_imm0[78] = ({W_DIMM{h[123]}} & {32'b0, w[27]});
    t_imm1[30] = ({W_DIMM{h[123]}} & {{29{w[31]}}, {w[31], w[30], w[29], w[28]}});
    t_gin2[40] = ({W_GIN{h[123]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[98] = ({3{h[123]}} & 3'd3);
    t_imm_n[78] = ({2{h[123]}} & 2'd2);
    t_f_rd[88] = ({W_F_RD{h[123]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[33] = ({W_F_RBASE{h[123]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[47] = ({W_F_RS1{h[123]}} & {w[22], w[21], w[20], w[19]});
    t_f_rindex[29] = ({W_F_RINDEX{h[123]}} & {w[26], w[25], w[24], w[23]});
    t_f_scale[29] = ({W_F_SCALE{h[123]}} & w[27]);
    t_f_disp[29] = ({W_F_DISP{h[123]}} & {7'b0, w[31], w[30], w[29], w[28]});
    // CAS_G
    t_opcode[124] = ({W_OPCODE{h[124]}} & OP_CAS_G);
    t_format[124] = ({W_FMT{h[124]}} & FMT_MP);
    t_bytes[124] = ({3{h[124]}} & 3'd6);
    t_attr[124] = ({W_ATTR{h[124]}} & {4'ha, 3'h4, 1'h1, 1'h1, 1'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h1, 3'h0, 22'ha703, 3'h0});
    t_info[124] = ({W_INFO{h[124]}} & 46'h7c43fffc02);
    t_gdst_v[98] = h[124];
    t_gdst[98] = ({W_GDST{h[124]}} & {w[14], w[13], w[12], w[11]});
    t_pdst_v[16] = h[124];
    t_pdst[16] = ({W_PDST{h[124]}} & {w[31], w[30]});
    t_qual0[26] = ({W_QUAL{h[124]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[99] = ({W_GIN{h[124]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[66] = ({W_GIN{h[124]}} & {w[35], w[34], w[33], w[32]});
    t_imm0[79] = ({W_DIMM{h[124]}} & {32'b0, w[36]});
    t_imm1[31] = ({W_DIMM{h[124]}} & {{22{w[47]}}, {w[47], w[46], w[45], w[44], w[43], w[42], w[41], w[40], w[39], w[38], w[37]}});
    t_gin2[41] = ({W_GIN{h[124]}} & {w[22], w[21], w[20], w[19]});
    t_gin3[1] = ({W_GIN{h[124]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[99] = ({3{h[124]}} & 3'd4);
    t_qual_n[26] = ({2{h[124]}} & 2'd1);
    t_imm_n[79] = ({2{h[124]}} & 2'd2);
    t_f_rd[89] = ({W_F_RD{h[124]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[34] = ({W_F_RBASE{h[124]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[48] = ({W_F_RS1{h[124]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[16] = ({W_F_RS2{h[124]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[20] = ({W_F_PQ{h[124]}} & {w[29], w[28], w[27]});
    t_f_pd[16] = ({W_F_PD{h[124]}} & {w[31], w[30]});
    t_f_rindex[30] = ({W_F_RINDEX{h[124]}} & {w[35], w[34], w[33], w[32]});
    t_f_scale[30] = ({W_F_SCALE{h[124]}} & w[36]);
    t_f_disp[30] = ({W_F_DISP{h[124]}} & {w[47], w[46], w[45], w[44], w[43], w[42], w[41], w[40], w[39], w[38], w[37]});
    // CAS_S
    t_opcode[125] = ({W_OPCODE{h[125]}} & OP_CAS_S);
    t_format[125] = ({W_FMT{h[125]}} & FMT_MP);
    t_bytes[125] = ({3{h[125]}} & 3'd6);
    t_attr[125] = ({W_ATTR{h[125]}} & {4'ha, 3'h4, 1'h1, 1'h1, 1'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h1, 3'h0, 22'ha703, 3'h0});
    t_info[125] = ({W_INFO{h[125]}} & 46'h7c43fffc02);
    t_gdst_v[99] = h[125];
    t_gdst[99] = ({W_GDST{h[125]}} & {w[14], w[13], w[12], w[11]});
    t_pdst_v[17] = h[125];
    t_pdst[17] = ({W_PDST{h[125]}} & {w[31], w[30]});
    t_qual0[27] = ({W_QUAL{h[125]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[100] = ({W_GIN{h[125]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[67] = ({W_GIN{h[125]}} & {w[35], w[34], w[33], w[32]});
    t_imm0[80] = ({W_DIMM{h[125]}} & {32'b0, w[36]});
    t_imm1[32] = ({W_DIMM{h[125]}} & {{22{w[47]}}, {w[47], w[46], w[45], w[44], w[43], w[42], w[41], w[40], w[39], w[38], w[37]}});
    t_gin2[42] = ({W_GIN{h[125]}} & {w[22], w[21], w[20], w[19]});
    t_gin3[2] = ({W_GIN{h[125]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[100] = ({3{h[125]}} & 3'd4);
    t_qual_n[27] = ({2{h[125]}} & 2'd1);
    t_imm_n[80] = ({2{h[125]}} & 2'd2);
    t_f_rd[90] = ({W_F_RD{h[125]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[35] = ({W_F_RBASE{h[125]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[49] = ({W_F_RS1{h[125]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[17] = ({W_F_RS2{h[125]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[21] = ({W_F_PQ{h[125]}} & {w[29], w[28], w[27]});
    t_f_pd[17] = ({W_F_PD{h[125]}} & {w[31], w[30]});
    t_f_rindex[31] = ({W_F_RINDEX{h[125]}} & {w[35], w[34], w[33], w[32]});
    t_f_scale[31] = ({W_F_SCALE{h[125]}} & w[36]);
    t_f_disp[31] = ({W_F_DISP{h[125]}} & {w[47], w[46], w[45], w[44], w[43], w[42], w[41], w[40], w[39], w[38], w[37]});
    // ST_SHARED
    t_opcode[126] = ({W_OPCODE{h[126]}} & OP_ST_SHARED);
    t_format[126] = ({W_FMT{h[126]}} & FMT_D);
    t_bytes[126] = ({3{h[126]}} & 3'd4);
    t_attr[126] = ({W_ATTR{h[126]}} & {4'h2, 3'h2, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h0, 3'h0, 22'ha083, 3'h0});
    t_info[126] = ({W_INFO{h[126]}} & 46'h7c03ffffc00);
    t_gin0[101] = ({W_GIN{h[126]}} & {w[14], w[13], w[12], w[11]});
    t_gin1[68] = ({W_GIN{h[126]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[81] = ({W_DIMM{h[126]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[101] = ({3{h[126]}} & 3'd2);
    t_imm_n[81] = ({2{h[126]}} & 2'd1);
    t_f_rdata[20] = ({W_F_RDATA{h[126]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[36] = ({W_F_RBASE{h[126]}} & {w[18], w[17], w[16], w[15]});
    t_f_off[14] = ({W_F_OFF{h[126]}} & {8'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // LD_SHARED_IDX
    t_opcode[127] = ({W_OPCODE{h[127]}} & OP_LD_SHARED_IDX);
    t_format[127] = ({W_FMT{h[127]}} & FMT_DIDX);
    t_bytes[127] = ({3{h[127]}} & 3'd4);
    t_attr[127] = ({W_ATTR{h[127]}} & {4'h1, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[127] = ({W_INFO{h[127]}} & 46'h7c43fffc00);
    t_gdst_v[100] = h[127];
    t_gdst[100] = ({W_GDST{h[127]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[102] = ({W_GIN{h[127]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[69] = ({W_GIN{h[127]}} & {w[22], w[21], w[20], w[19]});
    t_imm0[82] = ({W_DIMM{h[127]}} & {32'b0, w[23]});
    t_imm1[33] = ({W_DIMM{h[127]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[102] = ({3{h[127]}} & 3'd2);
    t_imm_n[82] = ({2{h[127]}} & 2'd2);
    t_f_rdata[21] = ({W_F_RDATA{h[127]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[37] = ({W_F_RBASE{h[127]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[32] = ({W_F_RINDEX{h[127]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[32] = ({W_F_SCALE{h[127]}} & w[23]);
    t_f_disp[32] = ({W_F_DISP{h[127]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // ST_SHARED_IDX
    t_opcode[128] = ({W_OPCODE{h[128]}} & OP_ST_SHARED_IDX);
    t_format[128] = ({W_FMT{h[128]}} & FMT_DIDX);
    t_bytes[128] = ({3{h[128]}} & 3'd4);
    t_attr[128] = ({W_ATTR{h[128]}} & {4'h2, 3'h3, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h1, 2'h0, 3'h0, 22'ha083, 3'h0});
    t_info[128] = ({W_INFO{h[128]}} & 46'h48043fffc00);
    t_gin0[103] = ({W_GIN{h[128]}} & {w[14], w[13], w[12], w[11]});
    t_gin1[70] = ({W_GIN{h[128]}} & {w[18], w[17], w[16], w[15]});
    t_gin2[43] = ({W_GIN{h[128]}} & {w[22], w[21], w[20], w[19]});
    t_imm0[83] = ({W_DIMM{h[128]}} & {32'b0, w[23]});
    t_imm1[34] = ({W_DIMM{h[128]}} & {{25{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]}});
    t_gin_n[103] = ({3{h[128]}} & 3'd3);
    t_imm_n[83] = ({2{h[128]}} & 2'd2);
    t_f_rdata[22] = ({W_F_RDATA{h[128]}} & {w[14], w[13], w[12], w[11]});
    t_f_rbase[38] = ({W_F_RBASE{h[128]}} & {w[18], w[17], w[16], w[15]});
    t_f_rindex[33] = ({W_F_RINDEX{h[128]}} & {w[22], w[21], w[20], w[19]});
    t_f_scale[33] = ({W_F_SCALE{h[128]}} & w[23]);
    t_f_disp[33] = ({W_F_DISP{h[128]}} & {3'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24]});
    // C_LD_GLOBAL
    t_opcode[129] = ({W_OPCODE{h[129]}} & OP_C_LD_GLOBAL);
    t_format[129] = ({W_FMT{h[129]}} & FMT_KMEM);
    t_bytes[129] = ({3{h[129]}} & 3'd2);
    t_attr[129] = ({W_ATTR{h[129]}} & {4'h1, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha402, 3'h0});
    t_info[129] = ({W_INFO{h[129]}} & 46'h3fffffffc00);
    t_gdst_v[101] = h[129];
    t_gdst[101] = ({W_GDST{h[129]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[104] = ({W_GIN{h[129]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[104] = ({3{h[129]}} & 3'd1);
    t_f_rd[91] = ({W_F_RD{h[129]}} & {w[11], w[10], w[9], w[8]});
    t_f_rbase[39] = ({W_F_RBASE{h[129]}} & {w[15], w[14], w[13], w[12]});
    // C_ST_GLOBAL
    t_opcode[130] = ({W_OPCODE{h[130]}} & OP_C_ST_GLOBAL);
    t_format[130] = ({W_FMT{h[130]}} & FMT_KMEM);
    t_bytes[130] = ({3{h[130]}} & 3'd2);
    t_attr[130] = ({W_ATTR{h[130]}} & {4'h2, 3'h2, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'ha083, 3'h0});
    t_info[130] = ({W_INFO{h[130]}} & 46'h7c3fffffc00);
    t_gin0[105] = ({W_GIN{h[130]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[71] = ({W_GIN{h[130]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[105] = ({3{h[130]}} & 3'd2);
    t_f_rd[92] = ({W_F_RD{h[130]}} & {w[11], w[10], w[9], w[8]});
    t_f_rbase[40] = ({W_F_RBASE{h[130]}} & {w[15], w[14], w[13], w[12]});
    // C_ORI
    t_opcode[131] = ({W_OPCODE{h[131]}} & OP_C_ORI);
    t_format[131] = ({W_FMT{h[131]}} & FMT_KRI);
    t_bytes[131] = ({3{h[131]}} & 3'd2);
    t_attr[131] = ({W_ATTR{h[131]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[131] = ({W_INFO{h[131]}} & 46'h3ffffc07fc00);
    t_gdst_v[102] = h[131];
    t_gdst[102] = ({W_GDST{h[131]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[106] = ({W_GIN{h[131]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[84] = ({W_DIMM{h[131]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_gin_n[106] = ({3{h[131]}} & 3'd1);
    t_imm_n[84] = ({2{h[131]}} & 2'd1);
    t_f_rd[93] = ({W_F_RD{h[131]}} & {w[11], w[10], w[9], w[8]});
    t_f_imm[19] = ({W_F_IMM{h[131]}} & {29'b0, w[15], w[14], w[13], w[12]});
    // SUB_P
    t_opcode[132] = ({W_OPCODE{h[132]}} & OP_SUB_P);
    t_format[132] = ({W_FMT{h[132]}} & FMT_AP);
    t_bytes[132] = ({3{h[132]}} & 3'd4);
    t_attr[132] = ({W_ATTR{h[132]}} & {4'h0, 3'h2, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[132] = ({W_INFO{h[132]}} & 46'h3ffffffffc00);
    t_gdst_v[103] = h[132];
    t_gdst[103] = ({W_GDST{h[132]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[28] = ({W_QUAL{h[132]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[107] = ({W_GIN{h[132]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[72] = ({W_GIN{h[132]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[44] = ({W_GIN{h[132]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[107] = ({3{h[132]}} & 3'd3);
    t_qual_n[28] = ({2{h[132]}} & 2'd1);
    t_f_rd[94] = ({W_F_RD{h[132]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[46] = ({W_F_RS0{h[132]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[50] = ({W_F_RS1{h[132]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[18] = ({W_F_RS2{h[132]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[22] = ({W_F_PQ{h[132]}} & {w[29], w[28], w[27]});
    // MUL_HI_U_P
    t_opcode[133] = ({W_OPCODE{h[133]}} & OP_MUL_HI_U_P);
    t_format[133] = ({W_FMT{h[133]}} & FMT_AP);
    t_bytes[133] = ({3{h[133]}} & 3'd4);
    t_attr[133] = ({W_ATTR{h[133]}} & {4'h0, 3'h2, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[133] = ({W_INFO{h[133]}} & 46'h3ffffffffc00);
    t_gdst_v[104] = h[133];
    t_gdst[104] = ({W_GDST{h[133]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[29] = ({W_QUAL{h[133]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[108] = ({W_GIN{h[133]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[73] = ({W_GIN{h[133]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[45] = ({W_GIN{h[133]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[108] = ({3{h[133]}} & 3'd3);
    t_qual_n[29] = ({2{h[133]}} & 2'd1);
    t_f_rd[95] = ({W_F_RD{h[133]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[47] = ({W_F_RS0{h[133]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[51] = ({W_F_RS1{h[133]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[19] = ({W_F_RS2{h[133]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[23] = ({W_F_PQ{h[133]}} & {w[29], w[28], w[27]});
    // OR_P
    t_opcode[134] = ({W_OPCODE{h[134]}} & OP_OR_P);
    t_format[134] = ({W_FMT{h[134]}} & FMT_AP);
    t_bytes[134] = ({3{h[134]}} & 3'd4);
    t_attr[134] = ({W_ATTR{h[134]}} & {4'h0, 3'h2, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[134] = ({W_INFO{h[134]}} & 46'h3ffffffffc00);
    t_gdst_v[105] = h[134];
    t_gdst[105] = ({W_GDST{h[134]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[30] = ({W_QUAL{h[134]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[109] = ({W_GIN{h[134]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[74] = ({W_GIN{h[134]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[46] = ({W_GIN{h[134]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[109] = ({3{h[134]}} & 3'd3);
    t_qual_n[30] = ({2{h[134]}} & 2'd1);
    t_f_rd[96] = ({W_F_RD{h[134]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[48] = ({W_F_RS0{h[134]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[52] = ({W_F_RS1{h[134]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[20] = ({W_F_RS2{h[134]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[24] = ({W_F_PQ{h[134]}} & {w[29], w[28], w[27]});
    // SHLI_P
    t_opcode[135] = ({W_OPCODE{h[135]}} & OP_SHLI_P);
    t_format[135] = ({W_FMT{h[135]}} & FMT_BP);
    t_bytes[135] = ({3{h[135]}} & 3'd4);
    t_attr[135] = ({W_ATTR{h[135]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[135] = ({W_INFO{h[135]}} & 46'h3ffffc07fc00);
    t_gdst_v[106] = h[135];
    t_gdst[106] = ({W_GDST{h[135]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[31] = ({W_QUAL{h[135]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[110] = ({W_GIN{h[135]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[85] = ({W_DIMM{h[135]}} & {23'b0, w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[110] = ({3{h[135]}} & 3'd1);
    t_qual_n[31] = ({2{h[135]}} & 2'd1);
    t_imm_n[85] = ({2{h[135]}} & 2'd1);
    t_f_rd[97] = ({W_F_RD{h[135]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[49] = ({W_F_RS0{h[135]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[20] = ({W_F_IMM{h[135]}} & {23'b0, w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pq[25] = ({W_F_PQ{h[135]}} & {w[29], w[28], w[27]});
    // SHRI_P
    t_opcode[136] = ({W_OPCODE{h[136]}} & OP_SHRI_P);
    t_format[136] = ({W_FMT{h[136]}} & FMT_BP);
    t_bytes[136] = ({3{h[136]}} & 3'd4);
    t_attr[136] = ({W_ATTR{h[136]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[136] = ({W_INFO{h[136]}} & 46'h3ffffc07fc00);
    t_gdst_v[107] = h[136];
    t_gdst[107] = ({W_GDST{h[136]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[32] = ({W_QUAL{h[136]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[111] = ({W_GIN{h[136]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[86] = ({W_DIMM{h[136]}} & {23'b0, w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[111] = ({3{h[136]}} & 3'd1);
    t_qual_n[32] = ({2{h[136]}} & 2'd1);
    t_imm_n[86] = ({2{h[136]}} & 2'd1);
    t_f_rd[98] = ({W_F_RD{h[136]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[50] = ({W_F_RS0{h[136]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[21] = ({W_F_IMM{h[136]}} & {23'b0, w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pq[26] = ({W_F_PQ{h[136]}} & {w[29], w[28], w[27]});
    // C_FADD
    t_opcode[137] = ({W_OPCODE{h[137]}} & OP_C_FADD);
    t_format[137] = ({W_FMT{h[137]}} & FMT_KRR);
    t_bytes[137] = ({3{h[137]}} & 3'd2);
    t_attr[137] = ({W_ATTR{h[137]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[137] = ({W_INFO{h[137]}} & 46'h3ffffffffc00);
    t_gdst_v[108] = h[137];
    t_gdst[108] = ({W_GDST{h[137]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[112] = ({W_GIN{h[137]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[75] = ({W_GIN{h[137]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[112] = ({3{h[137]}} & 3'd2);
    t_f_rd[99] = ({W_F_RD{h[137]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[11] = ({W_F_RS{h[137]}} & {w[15], w[14], w[13], w[12]});
    // FSUB
    t_opcode[138] = ({W_OPCODE{h[138]}} & OP_FSUB);
    t_format[138] = ({W_FMT{h[138]}} & FMT_A);
    t_bytes[138] = ({3{h[138]}} & 3'd4);
    t_attr[138] = ({W_ATTR{h[138]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[138] = ({W_INFO{h[138]}} & 46'h3ffffffffc00);
    t_gdst_v[109] = h[138];
    t_gdst[109] = ({W_GDST{h[138]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[113] = ({W_GIN{h[138]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[76] = ({W_GIN{h[138]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[47] = ({W_GIN{h[138]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[113] = ({3{h[138]}} & 3'd3);
    t_f_rd[100] = ({W_F_RD{h[138]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[51] = ({W_F_RS0{h[138]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[53] = ({W_F_RS1{h[138]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[21] = ({W_F_RS2{h[138]}} & {w[26], w[25], w[24], w[23]});
    // CVT_F32_S32_P
    t_opcode[139] = ({W_OPCODE{h[139]}} & OP_CVT_F32_S32_P);
    t_format[139] = ({W_FMT{h[139]}} & FMT_AP);
    t_bytes[139] = ({3{h[139]}} & 3'd4);
    t_attr[139] = ({W_ATTR{h[139]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[139] = ({W_INFO{h[139]}} & 46'h3ffffffffc00);
    t_gdst_v[110] = h[139];
    t_gdst[110] = ({W_GDST{h[139]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[33] = ({W_QUAL{h[139]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[114] = ({W_GIN{h[139]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[77] = ({W_GIN{h[139]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[48] = ({W_GIN{h[139]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[114] = ({3{h[139]}} & 3'd3);
    t_qual_n[33] = ({2{h[139]}} & 2'd1);
    t_f_rd[101] = ({W_F_RD{h[139]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[52] = ({W_F_RS0{h[139]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[54] = ({W_F_RS1{h[139]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[22] = ({W_F_RS2{h[139]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[27] = ({W_F_PQ{h[139]}} & {w[29], w[28], w[27]});
    // RCP_U32
    t_opcode[140] = ({W_OPCODE{h[140]}} & OP_RCP_U32);
    t_format[140] = ({W_FMT{h[140]}} & FMT_A);
    t_bytes[140] = ({3{h[140]}} & 3'd4);
    t_attr[140] = ({W_ATTR{h[140]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'hc404, 3'h0});
    t_info[140] = ({W_INFO{h[140]}} & 46'h3ffffffffc00);
    t_gdst_v[111] = h[140];
    t_gdst[111] = ({W_GDST{h[140]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[115] = ({W_GIN{h[140]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[78] = ({W_GIN{h[140]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[49] = ({W_GIN{h[140]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[115] = ({3{h[140]}} & 3'd3);
    t_f_rd[102] = ({W_F_RD{h[140]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[53] = ({W_F_RS0{h[140]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[55] = ({W_F_RS1{h[140]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[23] = ({W_F_RS2{h[140]}} & {w[26], w[25], w[24], w[23]});
    // RSQRT_F32
    t_opcode[141] = ({W_OPCODE{h[141]}} & OP_RSQRT_F32);
    t_format[141] = ({W_FMT{h[141]}} & FMT_A);
    t_bytes[141] = ({3{h[141]}} & 3'd4);
    t_attr[141] = ({W_ATTR{h[141]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'hc404, 3'h0});
    t_info[141] = ({W_INFO{h[141]}} & 46'h3ffffffffc00);
    t_gdst_v[112] = h[141];
    t_gdst[112] = ({W_GDST{h[141]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[116] = ({W_GIN{h[141]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[79] = ({W_GIN{h[141]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[50] = ({W_GIN{h[141]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[116] = ({3{h[141]}} & 3'd3);
    t_f_rd[103] = ({W_F_RD{h[141]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[54] = ({W_F_RS0{h[141]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[56] = ({W_F_RS1{h[141]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[24] = ({W_F_RS2{h[141]}} & {w[26], w[25], w[24], w[23]});
    // RCP_F32_P
    t_opcode[142] = ({W_OPCODE{h[142]}} & OP_RCP_F32_P);
    t_format[142] = ({W_FMT{h[142]}} & FMT_AP48);
    t_bytes[142] = ({3{h[142]}} & 3'd6);
    t_attr[142] = ({W_ATTR{h[142]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'hc404, 3'h0});
    t_info[142] = ({W_INFO{h[142]}} & 46'h3ffffffffc00);
    t_gdst_v[113] = h[142];
    t_gdst[113] = ({W_GDST{h[142]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[34] = ({W_QUAL{h[142]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[117] = ({W_GIN{h[142]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[80] = ({W_GIN{h[142]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[51] = ({W_GIN{h[142]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[117] = ({3{h[142]}} & 3'd3);
    t_qual_n[34] = ({2{h[142]}} & 2'd1);
    t_f_rd[104] = ({W_F_RD{h[142]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[55] = ({W_F_RS0{h[142]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[57] = ({W_F_RS1{h[142]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[25] = ({W_F_RS2{h[142]}} & {w[26], w[25], w[24], w[23]});
    t_f_pq[28] = ({W_F_PQ{h[142]}} & {w[29], w[28], w[27]});
    // PXOR
    t_opcode[143] = ({W_OPCODE{h[143]}} & OP_PXOR);
    t_format[143] = ({W_FMT{h[143]}} & FMT_KPLOG);
    t_bytes[143] = ({3{h[143]}} & 3'd2);
    t_attr[143] = ({W_ATTR{h[143]}} & {4'h5, 3'h0, 1'h0, 1'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h15200, 3'h1});
    t_info[143] = ({W_INFO{h[143]}} & 46'h3ffffffffc00);
    t_pdst_v[18] = h[143];
    t_pdst[18] = ({W_PDST{h[143]}} & {w[9], w[8]});
    t_qual0[35] = ({W_QUAL{h[143]}} & {1'b0, w[12], w[11], w[10]});
    t_qual1[5] = ({W_QUAL{h[143]}} & {1'b0, w[15], w[14], w[13]});
    t_qual_n[35] = ({2{h[143]}} & 2'd2);
    t_f_pd[18] = ({W_F_PD{h[143]}} & {w[9], w[8]});
    t_f_ps0[2] = ({W_F_PS0{h[143]}} & {w[12], w[11], w[10]});
    t_f_ps1[2] = ({W_F_PS1{h[143]}} & {w[15], w[14], w[13]});
    // C_RECONV
    t_opcode[144] = ({W_OPCODE{h[144]}} & OP_C_RECONV);
    t_format[144] = ({W_FMT{h[144]}} & FMT_KRAW);
    t_bytes[144] = ({3{h[144]}} & 3'd2);
    t_attr[144] = ({W_ATTR{h[144]}} & {4'hb, 3'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h28, 3'h0});
    t_info[144] = ({W_INFO{h[144]}} & 46'h3ffffffffc00);
    t_imm0[87] = ({W_DIMM{h[144]}} & {25'b0, w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    t_imm_n[87] = ({2{h[144]}} & 2'd1);
    t_f_payload[5] = ({W_F_PAYLOAD{h[144]}} & {w[15], w[14], w[13], w[12], w[11], w[10], w[9], w[8]});
    // PMOV
    t_opcode[145] = ({W_OPCODE{h[145]}} & OP_PMOV);
    t_format[145] = ({W_FMT{h[145]}} & FMT_KPLOG);
    t_bytes[145] = ({3{h[145]}} & 3'd2);
    t_attr[145] = ({W_ATTR{h[145]}} & {4'h5, 3'h0, 1'h0, 1'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h15200, 3'h1});
    t_info[145] = ({W_INFO{h[145]}} & 46'h3ffffffffc01);
    t_pdst_v[19] = h[145];
    t_pdst[19] = ({W_PDST{h[145]}} & {w[9], w[8]});
    t_qual0[36] = ({W_QUAL{h[145]}} & {1'b0, w[12], w[11], w[10]});
    t_qual1[6] = ({W_QUAL{h[145]}} & {1'b0, w[15], w[14], w[13]});
    t_qual_n[36] = ({2{h[145]}} & 2'd2);
    t_f_pd[19] = ({W_F_PD{h[145]}} & {w[9], w[8]});
    t_f_ps0[3] = ({W_F_PS0{h[145]}} & {w[12], w[11], w[10]});
    t_f_ps1[3] = ({W_F_PS1{h[145]}} & {w[15], w[14], w[13]});
    // NANOWAIT
    t_opcode[146] = ({W_OPCODE{h[146]}} & OP_NANOWAIT);
    t_format[146] = ({W_FMT{h[146]}} & FMT_EWAIT);
    t_bytes[146] = ({3{h[146]}} & 3'd4);
    t_attr[146] = ({W_ATTR{h[146]}} & {4'hc, 3'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h5, 22'h1030, 3'h0});
    t_info[146] = ({W_INFO{h[146]}} & 46'h3ffffffffc00);
    t_qual0[37] = ({W_QUAL{h[146]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[118] = ({W_GIN{h[146]}} & {w[14], w[13], w[12], w[11]});
    t_gin_n[118] = ({3{h[146]}} & 3'd1);
    t_qual_n[37] = ({2{h[146]}} & 2'd1);
    t_f_rs[12] = ({W_F_RS{h[146]}} & {w[14], w[13], w[12], w[11]});
    t_f_pq[29] = ({W_F_PQ{h[146]}} & {w[29], w[28], w[27]});
    // MONITOR
    t_opcode[147] = ({W_OPCODE{h[147]}} & OP_MONITOR);
    t_format[147] = ({W_FMT{h[147]}} & FMT_EMON);
    t_bytes[147] = ({3{h[147]}} & 3'd4);
    t_attr[147] = ({W_ATTR{h[147]}} & {4'hf, 3'h0, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201000, 3'h0});
    t_info[147] = ({W_INFO{h[147]}} & 46'h3ffffffffc40);
    t_qual0[38] = ({W_QUAL{h[147]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[119] = ({W_GIN{h[147]}} & {w[14], w[13], w[12], w[11]});
    t_gin1[81] = ({W_GIN{h[147]}} & {w[18], w[17], w[16], w[15]});
    t_gin_n[119] = ({3{h[147]}} & 3'd2);
    t_qual_n[38] = ({2{h[147]}} & 2'd1);
    t_f_rbase[41] = ({W_F_RBASE{h[147]}} & {w[14], w[13], w[12], w[11]});
    t_f_rindex[34] = ({W_F_RINDEX{h[147]}} & {w[18], w[17], w[16], w[15]});
    t_f_pq[30] = ({W_F_PQ{h[147]}} & {w[29], w[28], w[27]});
    // MWAIT
    t_opcode[148] = ({W_OPCODE{h[148]}} & OP_MWAIT);
    t_format[148] = ({W_FMT{h[148]}} & FMT_EWAIT);
    t_bytes[148] = ({3{h[148]}} & 3'd4);
    t_attr[148] = ({W_ATTR{h[148]}} & {4'hd, 3'h1, 1'h0, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h5, 22'h1038, 3'h0});
    t_info[148] = ({W_INFO{h[148]}} & 46'h3ffffffffc00);
    t_qual0[39] = ({W_QUAL{h[148]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[120] = ({W_GIN{h[148]}} & {w[14], w[13], w[12], w[11]});
    t_gin_n[120] = ({3{h[148]}} & 3'd1);
    t_qual_n[39] = ({2{h[148]}} & 2'd1);
    t_f_rs[13] = ({W_F_RS{h[148]}} & {w[14], w[13], w[12], w[11]});
    t_f_pq[31] = ({W_F_PQ{h[148]}} & {w[29], w[28], w[27]});
    // SRD
    t_opcode[149] = ({W_OPCODE{h[149]}} & OP_SRD_SEL4);
    t_format[149] = ({W_FMT{h[149]}} & FMT_KSRD);
    t_bytes[149] = ({3{h[149]}} & 3'd2);
    t_attr[149] = ({W_ATTR{h[149]}} & {4'h0, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[149] = ({W_INFO{h[149]}} & 46'h3ffffc013c00);
    t_gdst_v[114] = h[149];
    t_gdst[114] = ({W_GDST{h[149]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[88] = ({W_DIMM{h[149]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_imm_n[88] = ({2{h[149]}} & 2'd1);
    t_f_rd[105] = ({W_F_RD{h[149]}} & {w[11], w[10], w[9], w[8]});
    t_f_sel[4] = ({W_F_SEL{h[149]}} & {w[15], w[14], w[13], w[12]});
    // SRD
    t_opcode[150] = ({W_OPCODE{h[150]}} & OP_SRD_SEL5);
    t_format[150] = ({W_FMT{h[150]}} & FMT_KSRD);
    t_bytes[150] = ({3{h[150]}} & 3'd2);
    t_attr[150] = ({W_ATTR{h[150]}} & {4'h0, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[150] = ({W_INFO{h[150]}} & 46'h3ffffc017c00);
    t_gdst_v[115] = h[150];
    t_gdst[115] = ({W_GDST{h[150]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[89] = ({W_DIMM{h[150]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_imm_n[89] = ({2{h[150]}} & 2'd1);
    t_f_rd[106] = ({W_F_RD{h[150]}} & {w[11], w[10], w[9], w[8]});
    t_f_sel[5] = ({W_F_SEL{h[150]}} & {w[15], w[14], w[13], w[12]});
    // SRD
    t_opcode[151] = ({W_OPCODE{h[151]}} & OP_SRD_SEL6);
    t_format[151] = ({W_FMT{h[151]}} & FMT_KSRD);
    t_bytes[151] = ({3{h[151]}} & 3'd2);
    t_attr[151] = ({W_ATTR{h[151]}} & {4'h0, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[151] = ({W_INFO{h[151]}} & 46'h3ffffc01bc00);
    t_gdst_v[116] = h[151];
    t_gdst[116] = ({W_GDST{h[151]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[90] = ({W_DIMM{h[151]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_imm_n[90] = ({2{h[151]}} & 2'd1);
    t_f_rd[107] = ({W_F_RD{h[151]}} & {w[11], w[10], w[9], w[8]});
    t_f_sel[6] = ({W_F_SEL{h[151]}} & {w[15], w[14], w[13], w[12]});
    // SRD
    t_opcode[152] = ({W_OPCODE{h[152]}} & OP_SRD_SEL7);
    t_format[152] = ({W_FMT{h[152]}} & FMT_KSRD);
    t_bytes[152] = ({3{h[152]}} & 3'd2);
    t_attr[152] = ({W_ATTR{h[152]}} & {4'h0, 3'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[152] = ({W_INFO{h[152]}} & 46'h3ffffc01fc00);
    t_gdst_v[117] = h[152];
    t_gdst[117] = ({W_GDST{h[152]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[91] = ({W_DIMM{h[152]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_imm_n[91] = ({2{h[152]}} & 2'd1);
    t_f_rd[108] = ({W_F_RD{h[152]}} & {w[11], w[10], w[9], w[8]});
    t_f_sel[7] = ({W_F_SEL{h[152]}} & {w[15], w[14], w[13], w[12]});
    // BAR_INIT
    t_opcode[153] = ({W_OPCODE{h[153]}} & OP_BAR_INIT);
    t_format[153] = ({W_FMT{h[153]}} & FMT_EBARINIT);
    t_bytes[153] = ({3{h[153]}} & 3'd4);
    t_attr[153] = ({W_ATTR{h[153]}} & {4'he, 3'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201008, 3'h0});
    t_info[153] = ({W_INFO{h[153]}} & 46'h3ffffffffc00);
    t_imm0[92] = ({W_DIMM{h[153]}} & {27'b0, w[16], w[15], w[14], w[13], w[12], w[11]});
    t_imm1[35] = ({W_DIMM{h[153]}} & {23'b0, w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17]});
    t_imm_n[92] = ({2{h[153]}} & 2'd2);
    t_f_barid[0] = ({W_F_BARID{h[153]}} & {w[16], w[15], w[14], w[13], w[12], w[11]});
    t_f_count[0] = ({W_F_COUNT{h[153]}} & {w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19], w[18], w[17]});
    // BAR_WAIT_PHASE
    t_opcode[154] = ({W_OPCODE{h[154]}} & OP_BAR_WAIT_PHASE);
    t_format[154] = ({W_FMT{h[154]}} & FMT_EBARWAIT);
    t_bytes[154] = ({3{h[154]}} & 3'd4);
    t_attr[154] = ({W_ATTR{h[154]}} & {4'h9, 3'h0, 1'h0, 1'h1, 1'h0, 1'h1, 1'h1, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h4, 22'h1010, 3'h0});
    t_info[154] = ({W_INFO{h[154]}} & 46'h3ffffffffc00);
    t_qual0[40] = ({W_QUAL{h[154]}} & {1'b0, w[29], w[28], w[27]});
    t_imm0[93] = ({W_DIMM{h[154]}} & {27'b0, w[16], w[15], w[14], w[13], w[12], w[11]});
    t_qual1[7] = ({W_QUAL{h[154]}} & {2'b0, w[18], w[17]});
    t_qual_n[40] = ({2{h[154]}} & 2'd2);
    t_imm_n[93] = ({2{h[154]}} & 2'd1);
    t_f_barid[1] = ({W_F_BARID{h[154]}} & {w[16], w[15], w[14], w[13], w[12], w[11]});
    t_f_ps[3] = ({W_F_PS{h[154]}} & {1'b0, w[18], w[17]});
    t_f_pq[32] = ({W_F_PQ{h[154]}} & {w[29], w[28], w[27]});
    // SHL
    t_opcode[155] = ({W_OPCODE{h[155]}} & OP_SHL);
    t_format[155] = ({W_FMT{h[155]}} & FMT_A);
    t_bytes[155] = ({3{h[155]}} & 3'd4);
    t_attr[155] = ({W_ATTR{h[155]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[155] = ({W_INFO{h[155]}} & 46'h3ffffffffc00);
    t_gdst_v[118] = h[155];
    t_gdst[118] = ({W_GDST{h[155]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[121] = ({W_GIN{h[155]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[82] = ({W_GIN{h[155]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[52] = ({W_GIN{h[155]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[121] = ({3{h[155]}} & 3'd3);
    t_f_rd[109] = ({W_F_RD{h[155]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[56] = ({W_F_RS0{h[155]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[58] = ({W_F_RS1{h[155]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[26] = ({W_F_RS2{h[155]}} & {w[26], w[25], w[24], w[23]});
    // SHR
    t_opcode[156] = ({W_OPCODE{h[156]}} & OP_SHR);
    t_format[156] = ({W_FMT{h[156]}} & FMT_A);
    t_bytes[156] = ({3{h[156]}} & 3'd4);
    t_attr[156] = ({W_ATTR{h[156]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[156] = ({W_INFO{h[156]}} & 46'h3ffffffffc00);
    t_gdst_v[119] = h[156];
    t_gdst[119] = ({W_GDST{h[156]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[122] = ({W_GIN{h[156]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[83] = ({W_GIN{h[156]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[53] = ({W_GIN{h[156]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[122] = ({3{h[156]}} & 3'd3);
    t_f_rd[110] = ({W_F_RD{h[156]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[57] = ({W_F_RS0{h[156]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[59] = ({W_F_RS1{h[156]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[27] = ({W_F_RS2{h[156]}} & {w[26], w[25], w[24], w[23]});
    // SRA
    t_opcode[157] = ({W_OPCODE{h[157]}} & OP_SRA);
    t_format[157] = ({W_FMT{h[157]}} & FMT_A);
    t_bytes[157] = ({3{h[157]}} & 3'd4);
    t_attr[157] = ({W_ATTR{h[157]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[157] = ({W_INFO{h[157]}} & 46'h3ffffffffc00);
    t_gdst_v[120] = h[157];
    t_gdst[120] = ({W_GDST{h[157]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[123] = ({W_GIN{h[157]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[84] = ({W_GIN{h[157]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[54] = ({W_GIN{h[157]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[123] = ({3{h[157]}} & 3'd3);
    t_f_rd[111] = ({W_F_RD{h[157]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[58] = ({W_F_RS0{h[157]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[60] = ({W_F_RS1{h[157]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[28] = ({W_F_RS2{h[157]}} & {w[26], w[25], w[24], w[23]});
    // C_SHL
    t_opcode[158] = ({W_OPCODE{h[158]}} & OP_C_SHL);
    t_format[158] = ({W_FMT{h[158]}} & FMT_KRR);
    t_bytes[158] = ({3{h[158]}} & 3'd2);
    t_attr[158] = ({W_ATTR{h[158]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[158] = ({W_INFO{h[158]}} & 46'h3ffffffffc00);
    t_gdst_v[121] = h[158];
    t_gdst[121] = ({W_GDST{h[158]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[124] = ({W_GIN{h[158]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[85] = ({W_GIN{h[158]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[124] = ({3{h[158]}} & 3'd2);
    t_f_rd[112] = ({W_F_RD{h[158]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[14] = ({W_F_RS{h[158]}} & {w[15], w[14], w[13], w[12]});
    // C_SHR
    t_opcode[159] = ({W_OPCODE{h[159]}} & OP_C_SHR);
    t_format[159] = ({W_FMT{h[159]}} & FMT_KRR);
    t_bytes[159] = ({3{h[159]}} & 3'd2);
    t_attr[159] = ({W_ATTR{h[159]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[159] = ({W_INFO{h[159]}} & 46'h3ffffffffc00);
    t_gdst_v[122] = h[159];
    t_gdst[122] = ({W_GDST{h[159]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[125] = ({W_GIN{h[159]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[86] = ({W_GIN{h[159]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[125] = ({3{h[159]}} & 3'd2);
    t_f_rd[113] = ({W_F_RD{h[159]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[15] = ({W_F_RS{h[159]}} & {w[15], w[14], w[13], w[12]});
    // C_SRAI
    t_opcode[160] = ({W_OPCODE{h[160]}} & OP_C_SRAI);
    t_format[160] = ({W_FMT{h[160]}} & FMT_KRI);
    t_bytes[160] = ({3{h[160]}} & 3'd2);
    t_attr[160] = ({W_ATTR{h[160]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[160] = ({W_INFO{h[160]}} & 46'h3ffffc07fc00);
    t_gdst_v[123] = h[160];
    t_gdst[123] = ({W_GDST{h[160]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[126] = ({W_GIN{h[160]}} & {w[11], w[10], w[9], w[8]});
    t_imm0[94] = ({W_DIMM{h[160]}} & {29'b0, w[15], w[14], w[13], w[12]});
    t_gin_n[126] = ({3{h[160]}} & 3'd1);
    t_imm_n[94] = ({2{h[160]}} & 2'd1);
    t_f_rd[114] = ({W_F_RD{h[160]}} & {w[11], w[10], w[9], w[8]});
    t_f_imm[22] = ({W_F_IMM{h[160]}} & {29'b0, w[15], w[14], w[13], w[12]});
    // SRAI_P
    t_opcode[161] = ({W_OPCODE{h[161]}} & OP_SRAI_P);
    t_format[161] = ({W_FMT{h[161]}} & FMT_BP);
    t_bytes[161] = ({3{h[161]}} & 3'd4);
    t_attr[161] = ({W_ATTR{h[161]}} & {4'h0, 3'h1, 1'h1, 1'h1, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[161] = ({W_INFO{h[161]}} & 46'h3ffffc07fc00);
    t_gdst_v[124] = h[161];
    t_gdst[124] = ({W_GDST{h[161]}} & {w[14], w[13], w[12], w[11]});
    t_qual0[41] = ({W_QUAL{h[161]}} & {1'b0, w[29], w[28], w[27]});
    t_gin0[127] = ({W_GIN{h[161]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[95] = ({W_DIMM{h[161]}} & {23'b0, w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_gin_n[127] = ({3{h[161]}} & 3'd1);
    t_qual_n[41] = ({2{h[161]}} & 2'd1);
    t_imm_n[95] = ({2{h[161]}} & 2'd1);
    t_f_rd[115] = ({W_F_RD{h[161]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[59] = ({W_F_RS0{h[161]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[23] = ({W_F_IMM{h[161]}} & {23'b0, w[31], w[30], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pq[33] = ({W_F_PQ{h[161]}} & {w[29], w[28], w[27]});
    // XORI
    t_opcode[162] = ({W_OPCODE{h[162]}} & OP_XORI);
    t_format[162] = ({W_FMT{h[162]}} & FMT_B);
    t_bytes[162] = ({3{h[162]}} & 3'd4);
    t_attr[162] = ({W_ATTR{h[162]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h401, 3'h0});
    t_info[162] = ({W_INFO{h[162]}} & 46'h3ffffc07fc00);
    t_gdst_v[125] = h[162];
    t_gdst[125] = ({W_GDST{h[162]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[128] = ({W_GIN{h[162]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[96] = ({W_DIMM{h[162]}} & {{20{w[31]}}, {w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[128] = ({3{h[162]}} & 3'd1);
    t_imm_n[96] = ({2{h[162]}} & 2'd1);
    t_f_rd[116] = ({W_F_RD{h[162]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[60] = ({W_F_RS0{h[162]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[24] = ({W_F_IMM{h[162]}} & {20'b0, w[31], w[30], w[29], w[28], w[27], w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    // SETP_LE_NP
    t_opcode[163] = ({W_OPCODE{h[163]}} & OP_SETP_LE_NP);
    t_format[163] = ({W_FMT{h[163]}} & FMT_CU);
    t_bytes[163] = ({3{h[163]}} & 3'd4);
    t_attr[163] = ({W_ATTR{h[163]}} & {4'h0, 3'h2, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h201, 3'h0});
    t_info[163] = ({W_INFO{h[163]}} & 46'h3ffffffffc00);
    t_pdst_v[20] = h[163];
    t_pdst[20] = ({W_PDST{h[163]}} & {w[31], w[30]});
    t_gdst_v[126] = h[163];
    t_gdst[126] = ({W_GDST{h[163]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[129] = ({W_GIN{h[163]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[87] = ({W_GIN{h[163]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[129] = ({3{h[163]}} & 3'd2);
    t_f_rd[117] = ({W_F_RD{h[163]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[61] = ({W_F_RS0{h[163]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[61] = ({W_F_RS1{h[163]}} & {w[22], w[21], w[20], w[19]});
    t_f_pd[20] = ({W_F_PD{h[163]}} & {w[31], w[30]});
    // SETP_LE_F_NP
    t_opcode[164] = ({W_OPCODE{h[164]}} & OP_SETP_LE_F_NP);
    t_format[164] = ({W_FMT{h[164]}} & FMT_CU);
    t_bytes[164] = ({3{h[164]}} & 3'd4);
    t_attr[164] = ({W_ATTR{h[164]}} & {4'h0, 3'h2, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4201, 3'h0});
    t_info[164] = ({W_INFO{h[164]}} & 46'h3ffffffffc00);
    t_pdst_v[21] = h[164];
    t_pdst[21] = ({W_PDST{h[164]}} & {w[31], w[30]});
    t_gdst_v[127] = h[164];
    t_gdst[127] = ({W_GDST{h[164]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[130] = ({W_GIN{h[164]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[88] = ({W_GIN{h[164]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[130] = ({3{h[164]}} & 3'd2);
    t_f_rd[118] = ({W_F_RD{h[164]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[62] = ({W_F_RS0{h[164]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[62] = ({W_F_RS1{h[164]}} & {w[22], w[21], w[20], w[19]});
    t_f_pd[21] = ({W_F_PD{h[164]}} & {w[31], w[30]});
    // SETP_LT_F_NP
    t_opcode[165] = ({W_OPCODE{h[165]}} & OP_SETP_LT_F_NP);
    t_format[165] = ({W_FMT{h[165]}} & FMT_CU);
    t_bytes[165] = ({3{h[165]}} & 3'd4);
    t_attr[165] = ({W_ATTR{h[165]}} & {4'h0, 3'h2, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4201, 3'h0});
    t_info[165] = ({W_INFO{h[165]}} & 46'h3ffffffffc00);
    t_pdst_v[22] = h[165];
    t_pdst[22] = ({W_PDST{h[165]}} & {w[31], w[30]});
    t_gdst_v[128] = h[165];
    t_gdst[128] = ({W_GDST{h[165]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[131] = ({W_GIN{h[165]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[89] = ({W_GIN{h[165]}} & {w[22], w[21], w[20], w[19]});
    t_gin_n[131] = ({3{h[165]}} & 3'd2);
    t_f_rd[119] = ({W_F_RD{h[165]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[63] = ({W_F_RS0{h[165]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[63] = ({W_F_RS1{h[165]}} & {w[22], w[21], w[20], w[19]});
    t_f_pd[22] = ({W_F_PD{h[165]}} & {w[31], w[30]});
    // SETP_EQ_F_NPI
    t_opcode[166] = ({W_OPCODE{h[166]}} & OP_SETP_EQ_F_NPI);
    t_format[166] = ({W_FMT{h[166]}} & FMT_CU);
    t_bytes[166] = ({3{h[166]}} & 3'd4);
    t_attr[166] = ({W_ATTR{h[166]}} & {4'h0, 3'h1, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4201, 3'h0});
    t_info[166] = ({W_INFO{h[166]}} & 46'h3ffffc07fc00);
    t_pdst_v[23] = h[166];
    t_pdst[23] = ({W_PDST{h[166]}} & {w[31], w[30]});
    t_gdst_v[129] = h[166];
    t_gdst[129] = ({W_GDST{h[166]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[132] = ({W_GIN{h[166]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[97] = ({W_DIMM{h[166]}} & {{25{w[26]}}, {w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[132] = ({3{h[166]}} & 3'd1);
    t_imm_n[97] = ({2{h[166]}} & 2'd1);
    t_f_rd[120] = ({W_F_RD{h[166]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[64] = ({W_F_RS0{h[166]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[25] = ({W_F_IMM{h[166]}} & {25'b0, w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pd[23] = ({W_F_PD{h[166]}} & {w[31], w[30]});
    // SETP_LT_F_NPI
    t_opcode[167] = ({W_OPCODE{h[167]}} & OP_SETP_LT_F_NPI);
    t_format[167] = ({W_FMT{h[167]}} & FMT_CU);
    t_bytes[167] = ({3{h[167]}} & 3'd4);
    t_attr[167] = ({W_ATTR{h[167]}} & {4'h0, 3'h1, 1'h0, 1'h0, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4201, 3'h0});
    t_info[167] = ({W_INFO{h[167]}} & 46'h3ffffc07fc00);
    t_pdst_v[24] = h[167];
    t_pdst[24] = ({W_PDST{h[167]}} & {w[31], w[30]});
    t_gdst_v[130] = h[167];
    t_gdst[130] = ({W_GDST{h[167]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[133] = ({W_GIN{h[167]}} & {w[18], w[17], w[16], w[15]});
    t_imm0[98] = ({W_DIMM{h[167]}} & {{25{w[26]}}, {w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]}});
    t_gin_n[133] = ({3{h[167]}} & 3'd1);
    t_imm_n[98] = ({2{h[167]}} & 2'd1);
    t_f_rd[121] = ({W_F_RD{h[167]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[65] = ({W_F_RS0{h[167]}} & {w[18], w[17], w[16], w[15]});
    t_f_imm[26] = ({W_F_IMM{h[167]}} & {25'b0, w[26], w[25], w[24], w[23], w[22], w[21], w[20], w[19]});
    t_f_pd[24] = ({W_F_PD{h[167]}} & {w[31], w[30]});
    // CVT_F32_S32
    t_opcode[168] = ({W_OPCODE{h[168]}} & OP_CVT_F32_S32);
    t_format[168] = ({W_FMT{h[168]}} & FMT_A);
    t_bytes[168] = ({3{h[168]}} & 3'd4);
    t_attr[168] = ({W_ATTR{h[168]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[168] = ({W_INFO{h[168]}} & 46'h3ffffffffc00);
    t_gdst_v[131] = h[168];
    t_gdst[131] = ({W_GDST{h[168]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[134] = ({W_GIN{h[168]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[90] = ({W_GIN{h[168]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[55] = ({W_GIN{h[168]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[134] = ({3{h[168]}} & 3'd3);
    t_f_rd[122] = ({W_F_RD{h[168]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[66] = ({W_F_RS0{h[168]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[64] = ({W_F_RS1{h[168]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[29] = ({W_F_RS2{h[168]}} & {w[26], w[25], w[24], w[23]});
    // CVT_F32_U32
    t_opcode[169] = ({W_OPCODE{h[169]}} & OP_CVT_F32_U32);
    t_format[169] = ({W_FMT{h[169]}} & FMT_A);
    t_bytes[169] = ({3{h[169]}} & 3'd4);
    t_attr[169] = ({W_ATTR{h[169]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[169] = ({W_INFO{h[169]}} & 46'h3ffffffffc00);
    t_gdst_v[132] = h[169];
    t_gdst[132] = ({W_GDST{h[169]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[135] = ({W_GIN{h[169]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[91] = ({W_GIN{h[169]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[56] = ({W_GIN{h[169]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[135] = ({3{h[169]}} & 3'd3);
    t_f_rd[123] = ({W_F_RD{h[169]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[67] = ({W_F_RS0{h[169]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[65] = ({W_F_RS1{h[169]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[30] = ({W_F_RS2{h[169]}} & {w[26], w[25], w[24], w[23]});
    // FABS_F0
    t_opcode[170] = ({W_OPCODE{h[170]}} & OP_FABS_F0);
    t_format[170] = ({W_FMT{h[170]}} & FMT_A);
    t_bytes[170] = ({3{h[170]}} & 3'd4);
    t_attr[170] = ({W_ATTR{h[170]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[170] = ({W_INFO{h[170]}} & 46'h3ffffffffc00);
    t_gdst_v[133] = h[170];
    t_gdst[133] = ({W_GDST{h[170]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[136] = ({W_GIN{h[170]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[92] = ({W_GIN{h[170]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[57] = ({W_GIN{h[170]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[136] = ({3{h[170]}} & 3'd3);
    t_f_rd[124] = ({W_F_RD{h[170]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[68] = ({W_F_RS0{h[170]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[66] = ({W_F_RS1{h[170]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[31] = ({W_F_RS2{h[170]}} & {w[26], w[25], w[24], w[23]});
    // RCP_F32
    t_opcode[171] = ({W_OPCODE{h[171]}} & OP_RCP_F32);
    t_format[171] = ({W_FMT{h[171]}} & FMT_A);
    t_bytes[171] = ({3{h[171]}} & 3'd4);
    t_attr[171] = ({W_ATTR{h[171]}} & {4'h0, 3'h1, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'hc404, 3'h0});
    t_info[171] = ({W_INFO{h[171]}} & 46'h3ffffffffc00);
    t_gdst_v[134] = h[171];
    t_gdst[134] = ({W_GDST{h[171]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[137] = ({W_GIN{h[171]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[93] = ({W_GIN{h[171]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[58] = ({W_GIN{h[171]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[137] = ({3{h[171]}} & 3'd3);
    t_f_rd[125] = ({W_F_RD{h[171]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[69] = ({W_F_RS0{h[171]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[67] = ({W_F_RS1{h[171]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[32] = ({W_F_RS2{h[171]}} & {w[26], w[25], w[24], w[23]});
    // C_FMAX
    t_opcode[172] = ({W_OPCODE{h[172]}} & OP_C_FMAX);
    t_format[172] = ({W_FMT{h[172]}} & FMT_KRR);
    t_bytes[172] = ({3{h[172]}} & 3'd2);
    t_attr[172] = ({W_ATTR{h[172]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[172] = ({W_INFO{h[172]}} & 46'h3ffffffffc00);
    t_gdst_v[135] = h[172];
    t_gdst[135] = ({W_GDST{h[172]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[138] = ({W_GIN{h[172]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[94] = ({W_GIN{h[172]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[138] = ({3{h[172]}} & 3'd2);
    t_f_rd[126] = ({W_F_RD{h[172]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[16] = ({W_F_RS{h[172]}} & {w[15], w[14], w[13], w[12]});
    // C_FMIN
    t_opcode[173] = ({W_OPCODE{h[173]}} & OP_C_FMIN);
    t_format[173] = ({W_FMT{h[173]}} & FMT_KRR);
    t_bytes[173] = ({3{h[173]}} & 3'd2);
    t_attr[173] = ({W_ATTR{h[173]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[173] = ({W_INFO{h[173]}} & 46'h3ffffffffc00);
    t_gdst_v[136] = h[173];
    t_gdst[136] = ({W_GDST{h[173]}} & {w[11], w[10], w[9], w[8]});
    t_gin0[139] = ({W_GIN{h[173]}} & {w[11], w[10], w[9], w[8]});
    t_gin1[95] = ({W_GIN{h[173]}} & {w[15], w[14], w[13], w[12]});
    t_gin_n[139] = ({3{h[173]}} & 3'd2);
    t_f_rd[127] = ({W_F_RD{h[173]}} & {w[11], w[10], w[9], w[8]});
    t_f_rs[17] = ({W_F_RS{h[173]}} & {w[15], w[14], w[13], w[12]});
    // FMUL
    t_opcode[174] = ({W_OPCODE{h[174]}} & OP_FMUL);
    t_format[174] = ({W_FMT{h[174]}} & FMT_A);
    t_bytes[174] = ({3{h[174]}} & 3'd4);
    t_attr[174] = ({W_ATTR{h[174]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[174] = ({W_INFO{h[174]}} & 46'h3ffffffffc00);
    t_gdst_v[137] = h[174];
    t_gdst[137] = ({W_GDST{h[174]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[140] = ({W_GIN{h[174]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[96] = ({W_GIN{h[174]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[59] = ({W_GIN{h[174]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[140] = ({3{h[174]}} & 3'd3);
    t_f_rd[128] = ({W_F_RD{h[174]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[70] = ({W_F_RS0{h[174]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[68] = ({W_F_RS1{h[174]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[33] = ({W_F_RS2{h[174]}} & {w[26], w[25], w[24], w[23]});
    // FMAX
    t_opcode[175] = ({W_OPCODE{h[175]}} & OP_FMAX);
    t_format[175] = ({W_FMT{h[175]}} & FMT_A);
    t_bytes[175] = ({3{h[175]}} & 3'd4);
    t_attr[175] = ({W_ATTR{h[175]}} & {4'h0, 3'h2, 1'h1, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 1'h0, 2'h0, 1'h0, 2'h0, 3'h0, 22'h4401, 3'h0});
    t_info[175] = ({W_INFO{h[175]}} & 46'h3ffffffffc00);
    t_gdst_v[138] = h[175];
    t_gdst[138] = ({W_GDST{h[175]}} & {w[14], w[13], w[12], w[11]});
    t_gin0[141] = ({W_GIN{h[175]}} & {w[18], w[17], w[16], w[15]});
    t_gin1[97] = ({W_GIN{h[175]}} & {w[22], w[21], w[20], w[19]});
    t_gin2[60] = ({W_GIN{h[175]}} & {w[26], w[25], w[24], w[23]});
    t_gin_n[141] = ({3{h[175]}} & 3'd3);
    t_f_rd[129] = ({W_F_RD{h[175]}} & {w[14], w[13], w[12], w[11]});
    t_f_rs0[71] = ({W_F_RS0{h[175]}} & {w[18], w[17], w[16], w[15]});
    t_f_rs1[69] = ({W_F_RS1{h[175]}} & {w[22], w[21], w[20], w[19]});
    t_f_rs2[34] = ({W_F_RS2{h[175]}} & {w[26], w[25], w[24], w[23]});
    d.opcode = (((((((t_opcode[0] | t_opcode[1]) | (t_opcode[2] | (t_opcode[3] | t_opcode[4]))) | ((t_opcode[5] | (t_opcode[6] | t_opcode[7])) | (t_opcode[8] | (t_opcode[9] | t_opcode[10])))) | (((t_opcode[11] | t_opcode[12]) | (t_opcode[13] | (t_opcode[14] | t_opcode[15]))) | ((t_opcode[16] | (t_opcode[17] | t_opcode[18])) | (t_opcode[19] | (t_opcode[20] | t_opcode[21]))))) | ((((t_opcode[22] | t_opcode[23]) | (t_opcode[24] | (t_opcode[25] | t_opcode[26]))) | ((t_opcode[27] | (t_opcode[28] | t_opcode[29])) | (t_opcode[30] | (t_opcode[31] | t_opcode[32])))) | (((t_opcode[33] | t_opcode[34]) | (t_opcode[35] | (t_opcode[36] | t_opcode[37]))) | ((t_opcode[38] | (t_opcode[39] | t_opcode[40])) | (t_opcode[41] | (t_opcode[42] | t_opcode[43])))))) | (((((t_opcode[44] | t_opcode[45]) | (t_opcode[46] | (t_opcode[47] | t_opcode[48]))) | ((t_opcode[49] | (t_opcode[50] | t_opcode[51])) | (t_opcode[52] | (t_opcode[53] | t_opcode[54])))) | (((t_opcode[55] | t_opcode[56]) | (t_opcode[57] | (t_opcode[58] | t_opcode[59]))) | ((t_opcode[60] | (t_opcode[61] | t_opcode[62])) | (t_opcode[63] | (t_opcode[64] | t_opcode[65]))))) | ((((t_opcode[66] | t_opcode[67]) | (t_opcode[68] | (t_opcode[69] | t_opcode[70]))) | ((t_opcode[71] | (t_opcode[72] | t_opcode[73])) | (t_opcode[74] | (t_opcode[75] | t_opcode[76])))) | (((t_opcode[77] | t_opcode[78]) | (t_opcode[79] | (t_opcode[80] | t_opcode[81]))) | ((t_opcode[82] | (t_opcode[83] | t_opcode[84])) | (t_opcode[85] | (t_opcode[86] | t_opcode[87]))))))) | ((((((t_opcode[88] | t_opcode[89]) | (t_opcode[90] | (t_opcode[91] | t_opcode[92]))) | ((t_opcode[93] | (t_opcode[94] | t_opcode[95])) | (t_opcode[96] | (t_opcode[97] | t_opcode[98])))) | (((t_opcode[99] | t_opcode[100]) | (t_opcode[101] | (t_opcode[102] | t_opcode[103]))) | ((t_opcode[104] | (t_opcode[105] | t_opcode[106])) | (t_opcode[107] | (t_opcode[108] | t_opcode[109]))))) | ((((t_opcode[110] | t_opcode[111]) | (t_opcode[112] | (t_opcode[113] | t_opcode[114]))) | ((t_opcode[115] | (t_opcode[116] | t_opcode[117])) | (t_opcode[118] | (t_opcode[119] | t_opcode[120])))) | (((t_opcode[121] | t_opcode[122]) | (t_opcode[123] | (t_opcode[124] | t_opcode[125]))) | ((t_opcode[126] | (t_opcode[127] | t_opcode[128])) | (t_opcode[129] | (t_opcode[130] | t_opcode[131])))))) | (((((t_opcode[132] | t_opcode[133]) | (t_opcode[134] | (t_opcode[135] | t_opcode[136]))) | ((t_opcode[137] | (t_opcode[138] | t_opcode[139])) | (t_opcode[140] | (t_opcode[141] | t_opcode[142])))) | (((t_opcode[143] | t_opcode[144]) | (t_opcode[145] | (t_opcode[146] | t_opcode[147]))) | ((t_opcode[148] | (t_opcode[149] | t_opcode[150])) | (t_opcode[151] | (t_opcode[152] | t_opcode[153]))))) | ((((t_opcode[154] | t_opcode[155]) | (t_opcode[156] | (t_opcode[157] | t_opcode[158]))) | ((t_opcode[159] | (t_opcode[160] | t_opcode[161])) | (t_opcode[162] | (t_opcode[163] | t_opcode[164])))) | (((t_opcode[165] | t_opcode[166]) | (t_opcode[167] | (t_opcode[168] | t_opcode[169]))) | ((t_opcode[170] | (t_opcode[171] | t_opcode[172])) | (t_opcode[173] | (t_opcode[174] | t_opcode[175]))))))));
    d.format = (((((((t_format[0] | t_format[1]) | (t_format[2] | (t_format[3] | t_format[4]))) | ((t_format[5] | (t_format[6] | t_format[7])) | (t_format[8] | (t_format[9] | t_format[10])))) | (((t_format[11] | t_format[12]) | (t_format[13] | (t_format[14] | t_format[15]))) | ((t_format[16] | (t_format[17] | t_format[18])) | (t_format[19] | (t_format[20] | t_format[21]))))) | ((((t_format[22] | t_format[23]) | (t_format[24] | (t_format[25] | t_format[26]))) | ((t_format[27] | (t_format[28] | t_format[29])) | (t_format[30] | (t_format[31] | t_format[32])))) | (((t_format[33] | t_format[34]) | (t_format[35] | (t_format[36] | t_format[37]))) | ((t_format[38] | (t_format[39] | t_format[40])) | (t_format[41] | (t_format[42] | t_format[43])))))) | (((((t_format[44] | t_format[45]) | (t_format[46] | (t_format[47] | t_format[48]))) | ((t_format[49] | (t_format[50] | t_format[51])) | (t_format[52] | (t_format[53] | t_format[54])))) | (((t_format[55] | t_format[56]) | (t_format[57] | (t_format[58] | t_format[59]))) | ((t_format[60] | (t_format[61] | t_format[62])) | (t_format[63] | (t_format[64] | t_format[65]))))) | ((((t_format[66] | t_format[67]) | (t_format[68] | (t_format[69] | t_format[70]))) | ((t_format[71] | (t_format[72] | t_format[73])) | (t_format[74] | (t_format[75] | t_format[76])))) | (((t_format[77] | t_format[78]) | (t_format[79] | (t_format[80] | t_format[81]))) | ((t_format[82] | (t_format[83] | t_format[84])) | (t_format[85] | (t_format[86] | t_format[87]))))))) | ((((((t_format[88] | t_format[89]) | (t_format[90] | (t_format[91] | t_format[92]))) | ((t_format[93] | (t_format[94] | t_format[95])) | (t_format[96] | (t_format[97] | t_format[98])))) | (((t_format[99] | t_format[100]) | (t_format[101] | (t_format[102] | t_format[103]))) | ((t_format[104] | (t_format[105] | t_format[106])) | (t_format[107] | (t_format[108] | t_format[109]))))) | ((((t_format[110] | t_format[111]) | (t_format[112] | (t_format[113] | t_format[114]))) | ((t_format[115] | (t_format[116] | t_format[117])) | (t_format[118] | (t_format[119] | t_format[120])))) | (((t_format[121] | t_format[122]) | (t_format[123] | (t_format[124] | t_format[125]))) | ((t_format[126] | (t_format[127] | t_format[128])) | (t_format[129] | (t_format[130] | t_format[131])))))) | (((((t_format[132] | t_format[133]) | (t_format[134] | (t_format[135] | t_format[136]))) | ((t_format[137] | (t_format[138] | t_format[139])) | (t_format[140] | (t_format[141] | t_format[142])))) | (((t_format[143] | t_format[144]) | (t_format[145] | (t_format[146] | t_format[147]))) | ((t_format[148] | (t_format[149] | t_format[150])) | (t_format[151] | (t_format[152] | t_format[153]))))) | ((((t_format[154] | t_format[155]) | (t_format[156] | (t_format[157] | t_format[158]))) | ((t_format[159] | (t_format[160] | t_format[161])) | (t_format[162] | (t_format[163] | t_format[164])))) | (((t_format[165] | t_format[166]) | (t_format[167] | (t_format[168] | t_format[169]))) | ((t_format[170] | (t_format[171] | t_format[172])) | (t_format[173] | (t_format[174] | t_format[175]))))))));
    d.bytes = (((((((t_bytes[0] | t_bytes[1]) | (t_bytes[2] | (t_bytes[3] | t_bytes[4]))) | ((t_bytes[5] | (t_bytes[6] | t_bytes[7])) | (t_bytes[8] | (t_bytes[9] | t_bytes[10])))) | (((t_bytes[11] | t_bytes[12]) | (t_bytes[13] | (t_bytes[14] | t_bytes[15]))) | ((t_bytes[16] | (t_bytes[17] | t_bytes[18])) | (t_bytes[19] | (t_bytes[20] | t_bytes[21]))))) | ((((t_bytes[22] | t_bytes[23]) | (t_bytes[24] | (t_bytes[25] | t_bytes[26]))) | ((t_bytes[27] | (t_bytes[28] | t_bytes[29])) | (t_bytes[30] | (t_bytes[31] | t_bytes[32])))) | (((t_bytes[33] | t_bytes[34]) | (t_bytes[35] | (t_bytes[36] | t_bytes[37]))) | ((t_bytes[38] | (t_bytes[39] | t_bytes[40])) | (t_bytes[41] | (t_bytes[42] | t_bytes[43])))))) | (((((t_bytes[44] | t_bytes[45]) | (t_bytes[46] | (t_bytes[47] | t_bytes[48]))) | ((t_bytes[49] | (t_bytes[50] | t_bytes[51])) | (t_bytes[52] | (t_bytes[53] | t_bytes[54])))) | (((t_bytes[55] | t_bytes[56]) | (t_bytes[57] | (t_bytes[58] | t_bytes[59]))) | ((t_bytes[60] | (t_bytes[61] | t_bytes[62])) | (t_bytes[63] | (t_bytes[64] | t_bytes[65]))))) | ((((t_bytes[66] | t_bytes[67]) | (t_bytes[68] | (t_bytes[69] | t_bytes[70]))) | ((t_bytes[71] | (t_bytes[72] | t_bytes[73])) | (t_bytes[74] | (t_bytes[75] | t_bytes[76])))) | (((t_bytes[77] | t_bytes[78]) | (t_bytes[79] | (t_bytes[80] | t_bytes[81]))) | ((t_bytes[82] | (t_bytes[83] | t_bytes[84])) | (t_bytes[85] | (t_bytes[86] | t_bytes[87]))))))) | ((((((t_bytes[88] | t_bytes[89]) | (t_bytes[90] | (t_bytes[91] | t_bytes[92]))) | ((t_bytes[93] | (t_bytes[94] | t_bytes[95])) | (t_bytes[96] | (t_bytes[97] | t_bytes[98])))) | (((t_bytes[99] | t_bytes[100]) | (t_bytes[101] | (t_bytes[102] | t_bytes[103]))) | ((t_bytes[104] | (t_bytes[105] | t_bytes[106])) | (t_bytes[107] | (t_bytes[108] | t_bytes[109]))))) | ((((t_bytes[110] | t_bytes[111]) | (t_bytes[112] | (t_bytes[113] | t_bytes[114]))) | ((t_bytes[115] | (t_bytes[116] | t_bytes[117])) | (t_bytes[118] | (t_bytes[119] | t_bytes[120])))) | (((t_bytes[121] | t_bytes[122]) | (t_bytes[123] | (t_bytes[124] | t_bytes[125]))) | ((t_bytes[126] | (t_bytes[127] | t_bytes[128])) | (t_bytes[129] | (t_bytes[130] | t_bytes[131])))))) | (((((t_bytes[132] | t_bytes[133]) | (t_bytes[134] | (t_bytes[135] | t_bytes[136]))) | ((t_bytes[137] | (t_bytes[138] | t_bytes[139])) | (t_bytes[140] | (t_bytes[141] | t_bytes[142])))) | (((t_bytes[143] | t_bytes[144]) | (t_bytes[145] | (t_bytes[146] | t_bytes[147]))) | ((t_bytes[148] | (t_bytes[149] | t_bytes[150])) | (t_bytes[151] | (t_bytes[152] | t_bytes[153]))))) | ((((t_bytes[154] | t_bytes[155]) | (t_bytes[156] | (t_bytes[157] | t_bytes[158]))) | ((t_bytes[159] | (t_bytes[160] | t_bytes[161])) | (t_bytes[162] | (t_bytes[163] | t_bytes[164])))) | (((t_bytes[165] | t_bytes[166]) | (t_bytes[167] | (t_bytes[168] | t_bytes[169]))) | ((t_bytes[170] | (t_bytes[171] | t_bytes[172])) | (t_bytes[173] | (t_bytes[174] | t_bytes[175]))))))));
    d.attr = (((((((t_attr[0] | t_attr[1]) | (t_attr[2] | (t_attr[3] | t_attr[4]))) | ((t_attr[5] | (t_attr[6] | t_attr[7])) | (t_attr[8] | (t_attr[9] | t_attr[10])))) | (((t_attr[11] | t_attr[12]) | (t_attr[13] | (t_attr[14] | t_attr[15]))) | ((t_attr[16] | (t_attr[17] | t_attr[18])) | (t_attr[19] | (t_attr[20] | t_attr[21]))))) | ((((t_attr[22] | t_attr[23]) | (t_attr[24] | (t_attr[25] | t_attr[26]))) | ((t_attr[27] | (t_attr[28] | t_attr[29])) | (t_attr[30] | (t_attr[31] | t_attr[32])))) | (((t_attr[33] | t_attr[34]) | (t_attr[35] | (t_attr[36] | t_attr[37]))) | ((t_attr[38] | (t_attr[39] | t_attr[40])) | (t_attr[41] | (t_attr[42] | t_attr[43])))))) | (((((t_attr[44] | t_attr[45]) | (t_attr[46] | (t_attr[47] | t_attr[48]))) | ((t_attr[49] | (t_attr[50] | t_attr[51])) | (t_attr[52] | (t_attr[53] | t_attr[54])))) | (((t_attr[55] | t_attr[56]) | (t_attr[57] | (t_attr[58] | t_attr[59]))) | ((t_attr[60] | (t_attr[61] | t_attr[62])) | (t_attr[63] | (t_attr[64] | t_attr[65]))))) | ((((t_attr[66] | t_attr[67]) | (t_attr[68] | (t_attr[69] | t_attr[70]))) | ((t_attr[71] | (t_attr[72] | t_attr[73])) | (t_attr[74] | (t_attr[75] | t_attr[76])))) | (((t_attr[77] | t_attr[78]) | (t_attr[79] | (t_attr[80] | t_attr[81]))) | ((t_attr[82] | (t_attr[83] | t_attr[84])) | (t_attr[85] | (t_attr[86] | t_attr[87]))))))) | ((((((t_attr[88] | t_attr[89]) | (t_attr[90] | (t_attr[91] | t_attr[92]))) | ((t_attr[93] | (t_attr[94] | t_attr[95])) | (t_attr[96] | (t_attr[97] | t_attr[98])))) | (((t_attr[99] | t_attr[100]) | (t_attr[101] | (t_attr[102] | t_attr[103]))) | ((t_attr[104] | (t_attr[105] | t_attr[106])) | (t_attr[107] | (t_attr[108] | t_attr[109]))))) | ((((t_attr[110] | t_attr[111]) | (t_attr[112] | (t_attr[113] | t_attr[114]))) | ((t_attr[115] | (t_attr[116] | t_attr[117])) | (t_attr[118] | (t_attr[119] | t_attr[120])))) | (((t_attr[121] | t_attr[122]) | (t_attr[123] | (t_attr[124] | t_attr[125]))) | ((t_attr[126] | (t_attr[127] | t_attr[128])) | (t_attr[129] | (t_attr[130] | t_attr[131])))))) | (((((t_attr[132] | t_attr[133]) | (t_attr[134] | (t_attr[135] | t_attr[136]))) | ((t_attr[137] | (t_attr[138] | t_attr[139])) | (t_attr[140] | (t_attr[141] | t_attr[142])))) | (((t_attr[143] | t_attr[144]) | (t_attr[145] | (t_attr[146] | t_attr[147]))) | ((t_attr[148] | (t_attr[149] | t_attr[150])) | (t_attr[151] | (t_attr[152] | t_attr[153]))))) | ((((t_attr[154] | t_attr[155]) | (t_attr[156] | (t_attr[157] | t_attr[158]))) | ((t_attr[159] | (t_attr[160] | t_attr[161])) | (t_attr[162] | (t_attr[163] | t_attr[164])))) | (((t_attr[165] | t_attr[166]) | (t_attr[167] | (t_attr[168] | t_attr[169]))) | ((t_attr[170] | (t_attr[171] | t_attr[172])) | (t_attr[173] | (t_attr[174] | t_attr[175]))))))));
    d.info = (((((((t_info[0] | t_info[1]) | (t_info[2] | (t_info[3] | t_info[4]))) | ((t_info[5] | (t_info[6] | t_info[7])) | (t_info[8] | (t_info[9] | t_info[10])))) | (((t_info[11] | t_info[12]) | (t_info[13] | (t_info[14] | t_info[15]))) | ((t_info[16] | (t_info[17] | t_info[18])) | (t_info[19] | (t_info[20] | t_info[21]))))) | ((((t_info[22] | t_info[23]) | (t_info[24] | (t_info[25] | t_info[26]))) | ((t_info[27] | (t_info[28] | t_info[29])) | (t_info[30] | (t_info[31] | t_info[32])))) | (((t_info[33] | t_info[34]) | (t_info[35] | (t_info[36] | t_info[37]))) | ((t_info[38] | (t_info[39] | t_info[40])) | (t_info[41] | (t_info[42] | t_info[43])))))) | (((((t_info[44] | t_info[45]) | (t_info[46] | (t_info[47] | t_info[48]))) | ((t_info[49] | (t_info[50] | t_info[51])) | (t_info[52] | (t_info[53] | t_info[54])))) | (((t_info[55] | t_info[56]) | (t_info[57] | (t_info[58] | t_info[59]))) | ((t_info[60] | (t_info[61] | t_info[62])) | (t_info[63] | (t_info[64] | t_info[65]))))) | ((((t_info[66] | t_info[67]) | (t_info[68] | (t_info[69] | t_info[70]))) | ((t_info[71] | (t_info[72] | t_info[73])) | (t_info[74] | (t_info[75] | t_info[76])))) | (((t_info[77] | t_info[78]) | (t_info[79] | (t_info[80] | t_info[81]))) | ((t_info[82] | (t_info[83] | t_info[84])) | (t_info[85] | (t_info[86] | t_info[87]))))))) | ((((((t_info[88] | t_info[89]) | (t_info[90] | (t_info[91] | t_info[92]))) | ((t_info[93] | (t_info[94] | t_info[95])) | (t_info[96] | (t_info[97] | t_info[98])))) | (((t_info[99] | t_info[100]) | (t_info[101] | (t_info[102] | t_info[103]))) | ((t_info[104] | (t_info[105] | t_info[106])) | (t_info[107] | (t_info[108] | t_info[109]))))) | ((((t_info[110] | t_info[111]) | (t_info[112] | (t_info[113] | t_info[114]))) | ((t_info[115] | (t_info[116] | t_info[117])) | (t_info[118] | (t_info[119] | t_info[120])))) | (((t_info[121] | t_info[122]) | (t_info[123] | (t_info[124] | t_info[125]))) | ((t_info[126] | (t_info[127] | t_info[128])) | (t_info[129] | (t_info[130] | t_info[131])))))) | (((((t_info[132] | t_info[133]) | (t_info[134] | (t_info[135] | t_info[136]))) | ((t_info[137] | (t_info[138] | t_info[139])) | (t_info[140] | (t_info[141] | t_info[142])))) | (((t_info[143] | t_info[144]) | (t_info[145] | (t_info[146] | t_info[147]))) | ((t_info[148] | (t_info[149] | t_info[150])) | (t_info[151] | (t_info[152] | t_info[153]))))) | ((((t_info[154] | t_info[155]) | (t_info[156] | (t_info[157] | t_info[158]))) | ((t_info[159] | (t_info[160] | t_info[161])) | (t_info[162] | (t_info[163] | t_info[164])))) | (((t_info[165] | t_info[166]) | (t_info[167] | (t_info[168] | t_info[169]))) | ((t_info[170] | (t_info[171] | t_info[172])) | (t_info[173] | (t_info[174] | t_info[175]))))))));
    d.pdst_v = |t_pdst_v;
    d.pdst = ((((t_pdst[0] | (t_pdst[1] | t_pdst[2])) | (t_pdst[3] | (t_pdst[4] | t_pdst[5]))) | ((t_pdst[6] | (t_pdst[7] | t_pdst[8])) | (t_pdst[9] | (t_pdst[10] | t_pdst[11])))) | (((t_pdst[12] | (t_pdst[13] | t_pdst[14])) | (t_pdst[15] | (t_pdst[16] | t_pdst[17]))) | ((t_pdst[18] | (t_pdst[19] | t_pdst[20])) | ((t_pdst[21] | t_pdst[22]) | (t_pdst[23] | t_pdst[24])))));
    d.qual[0] = (((((t_qual0[0] | t_qual0[1]) | (t_qual0[2] | (t_qual0[3] | t_qual0[4]))) | ((t_qual0[5] | t_qual0[6]) | (t_qual0[7] | (t_qual0[8] | t_qual0[9])))) | (((t_qual0[10] | t_qual0[11]) | (t_qual0[12] | (t_qual0[13] | t_qual0[14]))) | ((t_qual0[15] | (t_qual0[16] | t_qual0[17])) | (t_qual0[18] | (t_qual0[19] | t_qual0[20]))))) | ((((t_qual0[21] | t_qual0[22]) | (t_qual0[23] | (t_qual0[24] | t_qual0[25]))) | ((t_qual0[26] | t_qual0[27]) | (t_qual0[28] | (t_qual0[29] | t_qual0[30])))) | (((t_qual0[31] | t_qual0[32]) | (t_qual0[33] | (t_qual0[34] | t_qual0[35]))) | ((t_qual0[36] | (t_qual0[37] | t_qual0[38])) | (t_qual0[39] | (t_qual0[40] | t_qual0[41]))))));
    d.qual[1] = (((t_qual1[0] | t_qual1[1]) | (t_qual1[2] | t_qual1[3])) | ((t_qual1[4] | t_qual1[5]) | (t_qual1[6] | t_qual1[7])));
    d.qual_n = (((((t_qual_n[0] | t_qual_n[1]) | (t_qual_n[2] | (t_qual_n[3] | t_qual_n[4]))) | ((t_qual_n[5] | t_qual_n[6]) | (t_qual_n[7] | (t_qual_n[8] | t_qual_n[9])))) | (((t_qual_n[10] | t_qual_n[11]) | (t_qual_n[12] | (t_qual_n[13] | t_qual_n[14]))) | ((t_qual_n[15] | (t_qual_n[16] | t_qual_n[17])) | (t_qual_n[18] | (t_qual_n[19] | t_qual_n[20]))))) | ((((t_qual_n[21] | t_qual_n[22]) | (t_qual_n[23] | (t_qual_n[24] | t_qual_n[25]))) | ((t_qual_n[26] | t_qual_n[27]) | (t_qual_n[28] | (t_qual_n[29] | t_qual_n[30])))) | (((t_qual_n[31] | t_qual_n[32]) | (t_qual_n[33] | (t_qual_n[34] | t_qual_n[35]))) | ((t_qual_n[36] | (t_qual_n[37] | t_qual_n[38])) | (t_qual_n[39] | (t_qual_n[40] | t_qual_n[41]))))));
    d.f_pd = ((((t_f_pd[0] | (t_f_pd[1] | t_f_pd[2])) | (t_f_pd[3] | (t_f_pd[4] | t_f_pd[5]))) | ((t_f_pd[6] | (t_f_pd[7] | t_f_pd[8])) | (t_f_pd[9] | (t_f_pd[10] | t_f_pd[11])))) | (((t_f_pd[12] | (t_f_pd[13] | t_f_pd[14])) | (t_f_pd[15] | (t_f_pd[16] | t_f_pd[17]))) | ((t_f_pd[18] | (t_f_pd[19] | t_f_pd[20])) | ((t_f_pd[21] | t_f_pd[22]) | (t_f_pd[23] | t_f_pd[24])))));
    d.f_ps0 = ((t_f_ps0[0] | t_f_ps0[1]) | (t_f_ps0[2] | t_f_ps0[3]));
    d.f_ps1 = ((t_f_ps1[0] | t_f_ps1[1]) | (t_f_ps1[2] | t_f_ps1[3]));
    d.gdst_v = |t_gdst_v;
    d.gdst = (((((((t_gdst[0] | t_gdst[1]) | (t_gdst[2] | t_gdst[3])) | ((t_gdst[4] | t_gdst[5]) | (t_gdst[6] | t_gdst[7]))) | (((t_gdst[8] | t_gdst[9]) | (t_gdst[10] | t_gdst[11])) | ((t_gdst[12] | t_gdst[13]) | (t_gdst[14] | (t_gdst[15] | t_gdst[16]))))) | ((((t_gdst[17] | t_gdst[18]) | (t_gdst[19] | t_gdst[20])) | ((t_gdst[21] | t_gdst[22]) | (t_gdst[23] | t_gdst[24]))) | (((t_gdst[25] | t_gdst[26]) | (t_gdst[27] | t_gdst[28])) | ((t_gdst[29] | t_gdst[30]) | (t_gdst[31] | (t_gdst[32] | t_gdst[33])))))) | (((((t_gdst[34] | t_gdst[35]) | (t_gdst[36] | t_gdst[37])) | ((t_gdst[38] | t_gdst[39]) | (t_gdst[40] | t_gdst[41]))) | (((t_gdst[42] | t_gdst[43]) | (t_gdst[44] | t_gdst[45])) | ((t_gdst[46] | t_gdst[47]) | (t_gdst[48] | (t_gdst[49] | t_gdst[50]))))) | ((((t_gdst[51] | t_gdst[52]) | (t_gdst[53] | t_gdst[54])) | ((t_gdst[55] | t_gdst[56]) | (t_gdst[57] | (t_gdst[58] | t_gdst[59])))) | (((t_gdst[60] | t_gdst[61]) | (t_gdst[62] | t_gdst[63])) | ((t_gdst[64] | t_gdst[65]) | (t_gdst[66] | (t_gdst[67] | t_gdst[68]))))))) | ((((((t_gdst[69] | t_gdst[70]) | (t_gdst[71] | t_gdst[72])) | ((t_gdst[73] | t_gdst[74]) | (t_gdst[75] | t_gdst[76]))) | (((t_gdst[77] | t_gdst[78]) | (t_gdst[79] | t_gdst[80])) | ((t_gdst[81] | t_gdst[82]) | (t_gdst[83] | (t_gdst[84] | t_gdst[85]))))) | ((((t_gdst[86] | t_gdst[87]) | (t_gdst[88] | t_gdst[89])) | ((t_gdst[90] | t_gdst[91]) | (t_gdst[92] | (t_gdst[93] | t_gdst[94])))) | (((t_gdst[95] | t_gdst[96]) | (t_gdst[97] | t_gdst[98])) | ((t_gdst[99] | t_gdst[100]) | (t_gdst[101] | (t_gdst[102] | t_gdst[103])))))) | (((((t_gdst[104] | t_gdst[105]) | (t_gdst[106] | t_gdst[107])) | ((t_gdst[108] | t_gdst[109]) | (t_gdst[110] | t_gdst[111]))) | (((t_gdst[112] | t_gdst[113]) | (t_gdst[114] | t_gdst[115])) | ((t_gdst[116] | t_gdst[117]) | (t_gdst[118] | (t_gdst[119] | t_gdst[120]))))) | ((((t_gdst[121] | t_gdst[122]) | (t_gdst[123] | t_gdst[124])) | ((t_gdst[125] | t_gdst[126]) | (t_gdst[127] | (t_gdst[128] | t_gdst[129])))) | (((t_gdst[130] | t_gdst[131]) | (t_gdst[132] | t_gdst[133])) | ((t_gdst[134] | t_gdst[135]) | (t_gdst[136] | (t_gdst[137] | t_gdst[138]))))))));
    d.imm[0] = ((((((t_imm0[0] | (t_imm0[1] | t_imm0[2])) | (t_imm0[3] | (t_imm0[4] | t_imm0[5]))) | ((t_imm0[6] | (t_imm0[7] | t_imm0[8])) | (t_imm0[9] | (t_imm0[10] | t_imm0[11])))) | (((t_imm0[12] | (t_imm0[13] | t_imm0[14])) | (t_imm0[15] | (t_imm0[16] | t_imm0[17]))) | ((t_imm0[18] | (t_imm0[19] | t_imm0[20])) | (t_imm0[21] | (t_imm0[22] | t_imm0[23]))))) | ((((t_imm0[24] | (t_imm0[25] | t_imm0[26])) | (t_imm0[27] | (t_imm0[28] | t_imm0[29]))) | ((t_imm0[30] | (t_imm0[31] | t_imm0[32])) | (t_imm0[33] | (t_imm0[34] | t_imm0[35])))) | (((t_imm0[36] | (t_imm0[37] | t_imm0[38])) | (t_imm0[39] | (t_imm0[40] | t_imm0[41]))) | ((t_imm0[42] | (t_imm0[43] | t_imm0[44])) | ((t_imm0[45] | t_imm0[46]) | (t_imm0[47] | t_imm0[48])))))) | (((((t_imm0[49] | (t_imm0[50] | t_imm0[51])) | (t_imm0[52] | (t_imm0[53] | t_imm0[54]))) | ((t_imm0[55] | (t_imm0[56] | t_imm0[57])) | (t_imm0[58] | (t_imm0[59] | t_imm0[60])))) | (((t_imm0[61] | (t_imm0[62] | t_imm0[63])) | (t_imm0[64] | (t_imm0[65] | t_imm0[66]))) | ((t_imm0[67] | (t_imm0[68] | t_imm0[69])) | ((t_imm0[70] | t_imm0[71]) | (t_imm0[72] | t_imm0[73]))))) | ((((t_imm0[74] | (t_imm0[75] | t_imm0[76])) | (t_imm0[77] | (t_imm0[78] | t_imm0[79]))) | ((t_imm0[80] | (t_imm0[81] | t_imm0[82])) | (t_imm0[83] | (t_imm0[84] | t_imm0[85])))) | (((t_imm0[86] | (t_imm0[87] | t_imm0[88])) | (t_imm0[89] | (t_imm0[90] | t_imm0[91]))) | ((t_imm0[92] | (t_imm0[93] | t_imm0[94])) | ((t_imm0[95] | t_imm0[96]) | (t_imm0[97] | t_imm0[98])))))));
    d.imm_n = ((((((t_imm_n[0] | (t_imm_n[1] | t_imm_n[2])) | (t_imm_n[3] | (t_imm_n[4] | t_imm_n[5]))) | ((t_imm_n[6] | (t_imm_n[7] | t_imm_n[8])) | (t_imm_n[9] | (t_imm_n[10] | t_imm_n[11])))) | (((t_imm_n[12] | (t_imm_n[13] | t_imm_n[14])) | (t_imm_n[15] | (t_imm_n[16] | t_imm_n[17]))) | ((t_imm_n[18] | (t_imm_n[19] | t_imm_n[20])) | (t_imm_n[21] | (t_imm_n[22] | t_imm_n[23]))))) | ((((t_imm_n[24] | (t_imm_n[25] | t_imm_n[26])) | (t_imm_n[27] | (t_imm_n[28] | t_imm_n[29]))) | ((t_imm_n[30] | (t_imm_n[31] | t_imm_n[32])) | (t_imm_n[33] | (t_imm_n[34] | t_imm_n[35])))) | (((t_imm_n[36] | (t_imm_n[37] | t_imm_n[38])) | (t_imm_n[39] | (t_imm_n[40] | t_imm_n[41]))) | ((t_imm_n[42] | (t_imm_n[43] | t_imm_n[44])) | ((t_imm_n[45] | t_imm_n[46]) | (t_imm_n[47] | t_imm_n[48])))))) | (((((t_imm_n[49] | (t_imm_n[50] | t_imm_n[51])) | (t_imm_n[52] | (t_imm_n[53] | t_imm_n[54]))) | ((t_imm_n[55] | (t_imm_n[56] | t_imm_n[57])) | (t_imm_n[58] | (t_imm_n[59] | t_imm_n[60])))) | (((t_imm_n[61] | (t_imm_n[62] | t_imm_n[63])) | (t_imm_n[64] | (t_imm_n[65] | t_imm_n[66]))) | ((t_imm_n[67] | (t_imm_n[68] | t_imm_n[69])) | ((t_imm_n[70] | t_imm_n[71]) | (t_imm_n[72] | t_imm_n[73]))))) | ((((t_imm_n[74] | (t_imm_n[75] | t_imm_n[76])) | (t_imm_n[77] | (t_imm_n[78] | t_imm_n[79]))) | ((t_imm_n[80] | (t_imm_n[81] | t_imm_n[82])) | (t_imm_n[83] | (t_imm_n[84] | t_imm_n[85])))) | (((t_imm_n[86] | (t_imm_n[87] | t_imm_n[88])) | (t_imm_n[89] | (t_imm_n[90] | t_imm_n[91]))) | ((t_imm_n[92] | (t_imm_n[93] | t_imm_n[94])) | ((t_imm_n[95] | t_imm_n[96]) | (t_imm_n[97] | t_imm_n[98])))))));
    d.f_rd = (((((((t_f_rd[0] | t_f_rd[1]) | (t_f_rd[2] | t_f_rd[3])) | ((t_f_rd[4] | t_f_rd[5]) | (t_f_rd[6] | t_f_rd[7]))) | (((t_f_rd[8] | t_f_rd[9]) | (t_f_rd[10] | t_f_rd[11])) | ((t_f_rd[12] | t_f_rd[13]) | (t_f_rd[14] | t_f_rd[15])))) | ((((t_f_rd[16] | t_f_rd[17]) | (t_f_rd[18] | t_f_rd[19])) | ((t_f_rd[20] | t_f_rd[21]) | (t_f_rd[22] | t_f_rd[23]))) | (((t_f_rd[24] | t_f_rd[25]) | (t_f_rd[26] | t_f_rd[27])) | ((t_f_rd[28] | t_f_rd[29]) | (t_f_rd[30] | t_f_rd[31]))))) | (((((t_f_rd[32] | t_f_rd[33]) | (t_f_rd[34] | t_f_rd[35])) | ((t_f_rd[36] | t_f_rd[37]) | (t_f_rd[38] | t_f_rd[39]))) | (((t_f_rd[40] | t_f_rd[41]) | (t_f_rd[42] | t_f_rd[43])) | ((t_f_rd[44] | t_f_rd[45]) | (t_f_rd[46] | t_f_rd[47])))) | ((((t_f_rd[48] | t_f_rd[49]) | (t_f_rd[50] | t_f_rd[51])) | ((t_f_rd[52] | t_f_rd[53]) | (t_f_rd[54] | t_f_rd[55]))) | (((t_f_rd[56] | t_f_rd[57]) | (t_f_rd[58] | t_f_rd[59])) | ((t_f_rd[60] | t_f_rd[61]) | (t_f_rd[62] | (t_f_rd[63] | t_f_rd[64]))))))) | ((((((t_f_rd[65] | t_f_rd[66]) | (t_f_rd[67] | t_f_rd[68])) | ((t_f_rd[69] | t_f_rd[70]) | (t_f_rd[71] | t_f_rd[72]))) | (((t_f_rd[73] | t_f_rd[74]) | (t_f_rd[75] | t_f_rd[76])) | ((t_f_rd[77] | t_f_rd[78]) | (t_f_rd[79] | t_f_rd[80])))) | ((((t_f_rd[81] | t_f_rd[82]) | (t_f_rd[83] | t_f_rd[84])) | ((t_f_rd[85] | t_f_rd[86]) | (t_f_rd[87] | t_f_rd[88]))) | (((t_f_rd[89] | t_f_rd[90]) | (t_f_rd[91] | t_f_rd[92])) | ((t_f_rd[93] | t_f_rd[94]) | (t_f_rd[95] | t_f_rd[96]))))) | (((((t_f_rd[97] | t_f_rd[98]) | (t_f_rd[99] | t_f_rd[100])) | ((t_f_rd[101] | t_f_rd[102]) | (t_f_rd[103] | t_f_rd[104]))) | (((t_f_rd[105] | t_f_rd[106]) | (t_f_rd[107] | t_f_rd[108])) | ((t_f_rd[109] | t_f_rd[110]) | (t_f_rd[111] | t_f_rd[112])))) | ((((t_f_rd[113] | t_f_rd[114]) | (t_f_rd[115] | t_f_rd[116])) | ((t_f_rd[117] | t_f_rd[118]) | (t_f_rd[119] | t_f_rd[120]))) | (((t_f_rd[121] | t_f_rd[122]) | (t_f_rd[123] | t_f_rd[124])) | ((t_f_rd[125] | t_f_rd[126]) | (t_f_rd[127] | (t_f_rd[128] | t_f_rd[129]))))))));
    d.f_imm = ((((t_f_imm[0] | (t_f_imm[1] | t_f_imm[2])) | (t_f_imm[3] | (t_f_imm[4] | t_f_imm[5]))) | ((t_f_imm[6] | (t_f_imm[7] | t_f_imm[8])) | ((t_f_imm[9] | t_f_imm[10]) | (t_f_imm[11] | t_f_imm[12])))) | (((t_f_imm[13] | (t_f_imm[14] | t_f_imm[15])) | ((t_f_imm[16] | t_f_imm[17]) | (t_f_imm[18] | t_f_imm[19]))) | ((t_f_imm[20] | (t_f_imm[21] | t_f_imm[22])) | ((t_f_imm[23] | t_f_imm[24]) | (t_f_imm[25] | t_f_imm[26])))));
    d.f_sel = (((t_f_sel[0] | t_f_sel[1]) | (t_f_sel[2] | t_f_sel[3])) | ((t_f_sel[4] | t_f_sel[5]) | (t_f_sel[6] | t_f_sel[7])));
    d.gin[0] = (((((((t_gin0[0] | t_gin0[1]) | (t_gin0[2] | t_gin0[3])) | ((t_gin0[4] | t_gin0[5]) | (t_gin0[6] | t_gin0[7]))) | (((t_gin0[8] | t_gin0[9]) | (t_gin0[10] | t_gin0[11])) | ((t_gin0[12] | t_gin0[13]) | (t_gin0[14] | (t_gin0[15] | t_gin0[16]))))) | ((((t_gin0[17] | t_gin0[18]) | (t_gin0[19] | t_gin0[20])) | ((t_gin0[21] | t_gin0[22]) | (t_gin0[23] | (t_gin0[24] | t_gin0[25])))) | (((t_gin0[26] | t_gin0[27]) | (t_gin0[28] | t_gin0[29])) | ((t_gin0[30] | t_gin0[31]) | (t_gin0[32] | (t_gin0[33] | t_gin0[34])))))) | (((((t_gin0[35] | t_gin0[36]) | (t_gin0[37] | t_gin0[38])) | ((t_gin0[39] | t_gin0[40]) | (t_gin0[41] | (t_gin0[42] | t_gin0[43])))) | (((t_gin0[44] | t_gin0[45]) | (t_gin0[46] | t_gin0[47])) | ((t_gin0[48] | t_gin0[49]) | (t_gin0[50] | (t_gin0[51] | t_gin0[52]))))) | ((((t_gin0[53] | t_gin0[54]) | (t_gin0[55] | t_gin0[56])) | ((t_gin0[57] | t_gin0[58]) | (t_gin0[59] | (t_gin0[60] | t_gin0[61])))) | (((t_gin0[62] | t_gin0[63]) | (t_gin0[64] | t_gin0[65])) | ((t_gin0[66] | t_gin0[67]) | (t_gin0[68] | (t_gin0[69] | t_gin0[70]))))))) | ((((((t_gin0[71] | t_gin0[72]) | (t_gin0[73] | t_gin0[74])) | ((t_gin0[75] | t_gin0[76]) | (t_gin0[77] | t_gin0[78]))) | (((t_gin0[79] | t_gin0[80]) | (t_gin0[81] | t_gin0[82])) | ((t_gin0[83] | t_gin0[84]) | (t_gin0[85] | (t_gin0[86] | t_gin0[87]))))) | ((((t_gin0[88] | t_gin0[89]) | (t_gin0[90] | t_gin0[91])) | ((t_gin0[92] | t_gin0[93]) | (t_gin0[94] | (t_gin0[95] | t_gin0[96])))) | (((t_gin0[97] | t_gin0[98]) | (t_gin0[99] | t_gin0[100])) | ((t_gin0[101] | t_gin0[102]) | (t_gin0[103] | (t_gin0[104] | t_gin0[105])))))) | (((((t_gin0[106] | t_gin0[107]) | (t_gin0[108] | t_gin0[109])) | ((t_gin0[110] | t_gin0[111]) | (t_gin0[112] | (t_gin0[113] | t_gin0[114])))) | (((t_gin0[115] | t_gin0[116]) | (t_gin0[117] | t_gin0[118])) | ((t_gin0[119] | t_gin0[120]) | (t_gin0[121] | (t_gin0[122] | t_gin0[123]))))) | ((((t_gin0[124] | t_gin0[125]) | (t_gin0[126] | t_gin0[127])) | ((t_gin0[128] | t_gin0[129]) | (t_gin0[130] | (t_gin0[131] | t_gin0[132])))) | (((t_gin0[133] | t_gin0[134]) | (t_gin0[135] | t_gin0[136])) | ((t_gin0[137] | t_gin0[138]) | (t_gin0[139] | (t_gin0[140] | t_gin0[141]))))))));
    d.gin_n = (((((((t_gin_n[0] | t_gin_n[1]) | (t_gin_n[2] | t_gin_n[3])) | ((t_gin_n[4] | t_gin_n[5]) | (t_gin_n[6] | t_gin_n[7]))) | (((t_gin_n[8] | t_gin_n[9]) | (t_gin_n[10] | t_gin_n[11])) | ((t_gin_n[12] | t_gin_n[13]) | (t_gin_n[14] | (t_gin_n[15] | t_gin_n[16]))))) | ((((t_gin_n[17] | t_gin_n[18]) | (t_gin_n[19] | t_gin_n[20])) | ((t_gin_n[21] | t_gin_n[22]) | (t_gin_n[23] | (t_gin_n[24] | t_gin_n[25])))) | (((t_gin_n[26] | t_gin_n[27]) | (t_gin_n[28] | t_gin_n[29])) | ((t_gin_n[30] | t_gin_n[31]) | (t_gin_n[32] | (t_gin_n[33] | t_gin_n[34])))))) | (((((t_gin_n[35] | t_gin_n[36]) | (t_gin_n[37] | t_gin_n[38])) | ((t_gin_n[39] | t_gin_n[40]) | (t_gin_n[41] | (t_gin_n[42] | t_gin_n[43])))) | (((t_gin_n[44] | t_gin_n[45]) | (t_gin_n[46] | t_gin_n[47])) | ((t_gin_n[48] | t_gin_n[49]) | (t_gin_n[50] | (t_gin_n[51] | t_gin_n[52]))))) | ((((t_gin_n[53] | t_gin_n[54]) | (t_gin_n[55] | t_gin_n[56])) | ((t_gin_n[57] | t_gin_n[58]) | (t_gin_n[59] | (t_gin_n[60] | t_gin_n[61])))) | (((t_gin_n[62] | t_gin_n[63]) | (t_gin_n[64] | t_gin_n[65])) | ((t_gin_n[66] | t_gin_n[67]) | (t_gin_n[68] | (t_gin_n[69] | t_gin_n[70]))))))) | ((((((t_gin_n[71] | t_gin_n[72]) | (t_gin_n[73] | t_gin_n[74])) | ((t_gin_n[75] | t_gin_n[76]) | (t_gin_n[77] | t_gin_n[78]))) | (((t_gin_n[79] | t_gin_n[80]) | (t_gin_n[81] | t_gin_n[82])) | ((t_gin_n[83] | t_gin_n[84]) | (t_gin_n[85] | (t_gin_n[86] | t_gin_n[87]))))) | ((((t_gin_n[88] | t_gin_n[89]) | (t_gin_n[90] | t_gin_n[91])) | ((t_gin_n[92] | t_gin_n[93]) | (t_gin_n[94] | (t_gin_n[95] | t_gin_n[96])))) | (((t_gin_n[97] | t_gin_n[98]) | (t_gin_n[99] | t_gin_n[100])) | ((t_gin_n[101] | t_gin_n[102]) | (t_gin_n[103] | (t_gin_n[104] | t_gin_n[105])))))) | (((((t_gin_n[106] | t_gin_n[107]) | (t_gin_n[108] | t_gin_n[109])) | ((t_gin_n[110] | t_gin_n[111]) | (t_gin_n[112] | (t_gin_n[113] | t_gin_n[114])))) | (((t_gin_n[115] | t_gin_n[116]) | (t_gin_n[117] | t_gin_n[118])) | ((t_gin_n[119] | t_gin_n[120]) | (t_gin_n[121] | (t_gin_n[122] | t_gin_n[123]))))) | ((((t_gin_n[124] | t_gin_n[125]) | (t_gin_n[126] | t_gin_n[127])) | ((t_gin_n[128] | t_gin_n[129]) | (t_gin_n[130] | (t_gin_n[131] | t_gin_n[132])))) | (((t_gin_n[133] | t_gin_n[134]) | (t_gin_n[135] | t_gin_n[136])) | ((t_gin_n[137] | t_gin_n[138]) | (t_gin_n[139] | (t_gin_n[140] | t_gin_n[141]))))))));
    d.f_rdata = ((((t_f_rdata[0] | t_f_rdata[1]) | (t_f_rdata[2] | (t_f_rdata[3] | t_f_rdata[4]))) | ((t_f_rdata[5] | (t_f_rdata[6] | t_f_rdata[7])) | (t_f_rdata[8] | (t_f_rdata[9] | t_f_rdata[10])))) | (((t_f_rdata[11] | (t_f_rdata[12] | t_f_rdata[13])) | (t_f_rdata[14] | (t_f_rdata[15] | t_f_rdata[16]))) | ((t_f_rdata[17] | (t_f_rdata[18] | t_f_rdata[19])) | (t_f_rdata[20] | (t_f_rdata[21] | t_f_rdata[22])))));
    d.f_rbase = (((((t_f_rbase[0] | t_f_rbase[1]) | (t_f_rbase[2] | (t_f_rbase[3] | t_f_rbase[4]))) | ((t_f_rbase[5] | t_f_rbase[6]) | (t_f_rbase[7] | (t_f_rbase[8] | t_f_rbase[9])))) | (((t_f_rbase[10] | t_f_rbase[11]) | (t_f_rbase[12] | (t_f_rbase[13] | t_f_rbase[14]))) | ((t_f_rbase[15] | (t_f_rbase[16] | t_f_rbase[17])) | (t_f_rbase[18] | (t_f_rbase[19] | t_f_rbase[20]))))) | ((((t_f_rbase[21] | t_f_rbase[22]) | (t_f_rbase[23] | (t_f_rbase[24] | t_f_rbase[25]))) | ((t_f_rbase[26] | t_f_rbase[27]) | (t_f_rbase[28] | (t_f_rbase[29] | t_f_rbase[30])))) | (((t_f_rbase[31] | t_f_rbase[32]) | (t_f_rbase[33] | (t_f_rbase[34] | t_f_rbase[35]))) | ((t_f_rbase[36] | (t_f_rbase[37] | t_f_rbase[38])) | (t_f_rbase[39] | (t_f_rbase[40] | t_f_rbase[41]))))));
    d.f_off = (((t_f_off[0] | (t_f_off[1] | t_f_off[2])) | ((t_f_off[3] | t_f_off[4]) | (t_f_off[5] | t_f_off[6]))) | (((t_f_off[7] | t_f_off[8]) | (t_f_off[9] | t_f_off[10])) | ((t_f_off[11] | t_f_off[12]) | (t_f_off[13] | t_f_off[14]))));
    d.gin[1] = ((((((t_gin1[0] | (t_gin1[1] | t_gin1[2])) | (t_gin1[3] | (t_gin1[4] | t_gin1[5]))) | ((t_gin1[6] | (t_gin1[7] | t_gin1[8])) | (t_gin1[9] | (t_gin1[10] | t_gin1[11])))) | (((t_gin1[12] | (t_gin1[13] | t_gin1[14])) | (t_gin1[15] | (t_gin1[16] | t_gin1[17]))) | ((t_gin1[18] | (t_gin1[19] | t_gin1[20])) | (t_gin1[21] | (t_gin1[22] | t_gin1[23]))))) | ((((t_gin1[24] | (t_gin1[25] | t_gin1[26])) | (t_gin1[27] | (t_gin1[28] | t_gin1[29]))) | ((t_gin1[30] | (t_gin1[31] | t_gin1[32])) | (t_gin1[33] | (t_gin1[34] | t_gin1[35])))) | (((t_gin1[36] | (t_gin1[37] | t_gin1[38])) | (t_gin1[39] | (t_gin1[40] | t_gin1[41]))) | ((t_gin1[42] | (t_gin1[43] | t_gin1[44])) | ((t_gin1[45] | t_gin1[46]) | (t_gin1[47] | t_gin1[48])))))) | (((((t_gin1[49] | (t_gin1[50] | t_gin1[51])) | (t_gin1[52] | (t_gin1[53] | t_gin1[54]))) | ((t_gin1[55] | (t_gin1[56] | t_gin1[57])) | (t_gin1[58] | (t_gin1[59] | t_gin1[60])))) | (((t_gin1[61] | (t_gin1[62] | t_gin1[63])) | (t_gin1[64] | (t_gin1[65] | t_gin1[66]))) | ((t_gin1[67] | (t_gin1[68] | t_gin1[69])) | (t_gin1[70] | (t_gin1[71] | t_gin1[72]))))) | ((((t_gin1[73] | (t_gin1[74] | t_gin1[75])) | (t_gin1[76] | (t_gin1[77] | t_gin1[78]))) | ((t_gin1[79] | (t_gin1[80] | t_gin1[81])) | (t_gin1[82] | (t_gin1[83] | t_gin1[84])))) | (((t_gin1[85] | (t_gin1[86] | t_gin1[87])) | (t_gin1[88] | (t_gin1[89] | t_gin1[90]))) | ((t_gin1[91] | (t_gin1[92] | t_gin1[93])) | ((t_gin1[94] | t_gin1[95]) | (t_gin1[96] | t_gin1[97])))))));
    d.gin[2] = (((((t_gin2[0] | (t_gin2[1] | t_gin2[2])) | ((t_gin2[3] | t_gin2[4]) | (t_gin2[5] | t_gin2[6]))) | (((t_gin2[7] | t_gin2[8]) | (t_gin2[9] | t_gin2[10])) | ((t_gin2[11] | t_gin2[12]) | (t_gin2[13] | t_gin2[14])))) | (((t_gin2[15] | (t_gin2[16] | t_gin2[17])) | ((t_gin2[18] | t_gin2[19]) | (t_gin2[20] | t_gin2[21]))) | (((t_gin2[22] | t_gin2[23]) | (t_gin2[24] | t_gin2[25])) | ((t_gin2[26] | t_gin2[27]) | (t_gin2[28] | t_gin2[29]))))) | ((((t_gin2[30] | (t_gin2[31] | t_gin2[32])) | ((t_gin2[33] | t_gin2[34]) | (t_gin2[35] | t_gin2[36]))) | (((t_gin2[37] | t_gin2[38]) | (t_gin2[39] | t_gin2[40])) | ((t_gin2[41] | t_gin2[42]) | (t_gin2[43] | t_gin2[44])))) | ((((t_gin2[45] | t_gin2[46]) | (t_gin2[47] | t_gin2[48])) | ((t_gin2[49] | t_gin2[50]) | (t_gin2[51] | t_gin2[52]))) | (((t_gin2[53] | t_gin2[54]) | (t_gin2[55] | t_gin2[56])) | ((t_gin2[57] | t_gin2[58]) | (t_gin2[59] | t_gin2[60]))))));
    d.f_rs0 = ((((((t_f_rs0[0] | t_f_rs0[1]) | (t_f_rs0[2] | t_f_rs0[3])) | ((t_f_rs0[4] | t_f_rs0[5]) | (t_f_rs0[6] | (t_f_rs0[7] | t_f_rs0[8])))) | (((t_f_rs0[9] | t_f_rs0[10]) | (t_f_rs0[11] | t_f_rs0[12])) | ((t_f_rs0[13] | t_f_rs0[14]) | (t_f_rs0[15] | (t_f_rs0[16] | t_f_rs0[17]))))) | ((((t_f_rs0[18] | t_f_rs0[19]) | (t_f_rs0[20] | t_f_rs0[21])) | ((t_f_rs0[22] | t_f_rs0[23]) | (t_f_rs0[24] | (t_f_rs0[25] | t_f_rs0[26])))) | (((t_f_rs0[27] | t_f_rs0[28]) | (t_f_rs0[29] | t_f_rs0[30])) | ((t_f_rs0[31] | t_f_rs0[32]) | (t_f_rs0[33] | (t_f_rs0[34] | t_f_rs0[35])))))) | (((((t_f_rs0[36] | t_f_rs0[37]) | (t_f_rs0[38] | t_f_rs0[39])) | ((t_f_rs0[40] | t_f_rs0[41]) | (t_f_rs0[42] | (t_f_rs0[43] | t_f_rs0[44])))) | (((t_f_rs0[45] | t_f_rs0[46]) | (t_f_rs0[47] | t_f_rs0[48])) | ((t_f_rs0[49] | t_f_rs0[50]) | (t_f_rs0[51] | (t_f_rs0[52] | t_f_rs0[53]))))) | ((((t_f_rs0[54] | t_f_rs0[55]) | (t_f_rs0[56] | t_f_rs0[57])) | ((t_f_rs0[58] | t_f_rs0[59]) | (t_f_rs0[60] | (t_f_rs0[61] | t_f_rs0[62])))) | (((t_f_rs0[63] | t_f_rs0[64]) | (t_f_rs0[65] | t_f_rs0[66])) | ((t_f_rs0[67] | t_f_rs0[68]) | (t_f_rs0[69] | (t_f_rs0[70] | t_f_rs0[71])))))));
    d.f_rs1 = ((((((t_f_rs1[0] | t_f_rs1[1]) | (t_f_rs1[2] | t_f_rs1[3])) | ((t_f_rs1[4] | t_f_rs1[5]) | (t_f_rs1[6] | t_f_rs1[7]))) | (((t_f_rs1[8] | t_f_rs1[9]) | (t_f_rs1[10] | t_f_rs1[11])) | ((t_f_rs1[12] | t_f_rs1[13]) | (t_f_rs1[14] | (t_f_rs1[15] | t_f_rs1[16]))))) | ((((t_f_rs1[17] | t_f_rs1[18]) | (t_f_rs1[19] | t_f_rs1[20])) | ((t_f_rs1[21] | t_f_rs1[22]) | (t_f_rs1[23] | (t_f_rs1[24] | t_f_rs1[25])))) | (((t_f_rs1[26] | t_f_rs1[27]) | (t_f_rs1[28] | t_f_rs1[29])) | ((t_f_rs1[30] | t_f_rs1[31]) | (t_f_rs1[32] | (t_f_rs1[33] | t_f_rs1[34])))))) | (((((t_f_rs1[35] | t_f_rs1[36]) | (t_f_rs1[37] | t_f_rs1[38])) | ((t_f_rs1[39] | t_f_rs1[40]) | (t_f_rs1[41] | t_f_rs1[42]))) | (((t_f_rs1[43] | t_f_rs1[44]) | (t_f_rs1[45] | t_f_rs1[46])) | ((t_f_rs1[47] | t_f_rs1[48]) | (t_f_rs1[49] | (t_f_rs1[50] | t_f_rs1[51]))))) | ((((t_f_rs1[52] | t_f_rs1[53]) | (t_f_rs1[54] | t_f_rs1[55])) | ((t_f_rs1[56] | t_f_rs1[57]) | (t_f_rs1[58] | (t_f_rs1[59] | t_f_rs1[60])))) | (((t_f_rs1[61] | t_f_rs1[62]) | (t_f_rs1[63] | t_f_rs1[64])) | ((t_f_rs1[65] | t_f_rs1[66]) | (t_f_rs1[67] | (t_f_rs1[68] | t_f_rs1[69])))))));
    d.f_rs2 = (((((t_f_rs2[0] | t_f_rs2[1]) | (t_f_rs2[2] | t_f_rs2[3])) | ((t_f_rs2[4] | t_f_rs2[5]) | (t_f_rs2[6] | t_f_rs2[7]))) | (((t_f_rs2[8] | t_f_rs2[9]) | (t_f_rs2[10] | t_f_rs2[11])) | ((t_f_rs2[12] | t_f_rs2[13]) | (t_f_rs2[14] | (t_f_rs2[15] | t_f_rs2[16]))))) | ((((t_f_rs2[17] | t_f_rs2[18]) | (t_f_rs2[19] | t_f_rs2[20])) | ((t_f_rs2[21] | t_f_rs2[22]) | (t_f_rs2[23] | (t_f_rs2[24] | t_f_rs2[25])))) | (((t_f_rs2[26] | t_f_rs2[27]) | (t_f_rs2[28] | t_f_rs2[29])) | ((t_f_rs2[30] | t_f_rs2[31]) | (t_f_rs2[32] | (t_f_rs2[33] | t_f_rs2[34]))))));
    d.f_pq = (((((t_f_pq[0] | t_f_pq[1]) | (t_f_pq[2] | t_f_pq[3])) | ((t_f_pq[4] | t_f_pq[5]) | (t_f_pq[6] | t_f_pq[7]))) | (((t_f_pq[8] | t_f_pq[9]) | (t_f_pq[10] | t_f_pq[11])) | ((t_f_pq[12] | t_f_pq[13]) | (t_f_pq[14] | (t_f_pq[15] | t_f_pq[16]))))) | ((((t_f_pq[17] | t_f_pq[18]) | (t_f_pq[19] | t_f_pq[20])) | ((t_f_pq[21] | t_f_pq[22]) | (t_f_pq[23] | t_f_pq[24]))) | (((t_f_pq[25] | t_f_pq[26]) | (t_f_pq[27] | t_f_pq[28])) | ((t_f_pq[29] | t_f_pq[30]) | (t_f_pq[31] | (t_f_pq[32] | t_f_pq[33]))))));
    d.imm[1] = (((((t_imm1[0] | t_imm1[1]) | (t_imm1[2] | t_imm1[3])) | ((t_imm1[4] | t_imm1[5]) | (t_imm1[6] | (t_imm1[7] | t_imm1[8])))) | (((t_imm1[9] | t_imm1[10]) | (t_imm1[11] | t_imm1[12])) | ((t_imm1[13] | t_imm1[14]) | (t_imm1[15] | (t_imm1[16] | t_imm1[17]))))) | ((((t_imm1[18] | t_imm1[19]) | (t_imm1[20] | t_imm1[21])) | ((t_imm1[22] | t_imm1[23]) | (t_imm1[24] | (t_imm1[25] | t_imm1[26])))) | (((t_imm1[27] | t_imm1[28]) | (t_imm1[29] | t_imm1[30])) | ((t_imm1[31] | t_imm1[32]) | (t_imm1[33] | (t_imm1[34] | t_imm1[35]))))));
    d.f_rindex = (((((t_f_rindex[0] | t_f_rindex[1]) | (t_f_rindex[2] | t_f_rindex[3])) | ((t_f_rindex[4] | t_f_rindex[5]) | (t_f_rindex[6] | t_f_rindex[7]))) | (((t_f_rindex[8] | t_f_rindex[9]) | (t_f_rindex[10] | t_f_rindex[11])) | ((t_f_rindex[12] | t_f_rindex[13]) | (t_f_rindex[14] | (t_f_rindex[15] | t_f_rindex[16]))))) | ((((t_f_rindex[17] | t_f_rindex[18]) | (t_f_rindex[19] | t_f_rindex[20])) | ((t_f_rindex[21] | t_f_rindex[22]) | (t_f_rindex[23] | (t_f_rindex[24] | t_f_rindex[25])))) | (((t_f_rindex[26] | t_f_rindex[27]) | (t_f_rindex[28] | t_f_rindex[29])) | ((t_f_rindex[30] | t_f_rindex[31]) | (t_f_rindex[32] | (t_f_rindex[33] | t_f_rindex[34]))))));
    d.f_scale = (((((t_f_scale[0] | t_f_scale[1]) | (t_f_scale[2] | t_f_scale[3])) | ((t_f_scale[4] | t_f_scale[5]) | (t_f_scale[6] | t_f_scale[7]))) | (((t_f_scale[8] | t_f_scale[9]) | (t_f_scale[10] | t_f_scale[11])) | ((t_f_scale[12] | t_f_scale[13]) | (t_f_scale[14] | (t_f_scale[15] | t_f_scale[16]))))) | ((((t_f_scale[17] | t_f_scale[18]) | (t_f_scale[19] | t_f_scale[20])) | ((t_f_scale[21] | t_f_scale[22]) | (t_f_scale[23] | t_f_scale[24]))) | (((t_f_scale[25] | t_f_scale[26]) | (t_f_scale[27] | t_f_scale[28])) | ((t_f_scale[29] | t_f_scale[30]) | (t_f_scale[31] | (t_f_scale[32] | t_f_scale[33]))))));
    d.f_disp = (((((t_f_disp[0] | t_f_disp[1]) | (t_f_disp[2] | t_f_disp[3])) | ((t_f_disp[4] | t_f_disp[5]) | (t_f_disp[6] | t_f_disp[7]))) | (((t_f_disp[8] | t_f_disp[9]) | (t_f_disp[10] | t_f_disp[11])) | ((t_f_disp[12] | t_f_disp[13]) | (t_f_disp[14] | (t_f_disp[15] | t_f_disp[16]))))) | ((((t_f_disp[17] | t_f_disp[18]) | (t_f_disp[19] | t_f_disp[20])) | ((t_f_disp[21] | t_f_disp[22]) | (t_f_disp[23] | t_f_disp[24]))) | (((t_f_disp[25] | t_f_disp[26]) | (t_f_disp[27] | t_f_disp[28])) | ((t_f_disp[29] | t_f_disp[30]) | (t_f_disp[31] | (t_f_disp[32] | t_f_disp[33]))))));
    d.f_rs = ((((t_f_rs[0] | t_f_rs[1]) | (t_f_rs[2] | t_f_rs[3])) | ((t_f_rs[4] | t_f_rs[5]) | (t_f_rs[6] | (t_f_rs[7] | t_f_rs[8])))) | (((t_f_rs[9] | t_f_rs[10]) | (t_f_rs[11] | t_f_rs[12])) | ((t_f_rs[13] | t_f_rs[14]) | (t_f_rs[15] | (t_f_rs[16] | t_f_rs[17])))));
    d.f_payload = ((t_f_payload[0] | (t_f_payload[1] | t_f_payload[2])) | (t_f_payload[3] | (t_f_payload[4] | t_f_payload[5])));
    d.f_lanemask = t_f_lanemask[0];
    d.f_lane = ((t_f_lane[0] | t_f_lane[1]) | (t_f_lane[2] | t_f_lane[3]));
    d.f_ps = ((t_f_ps[0] | t_f_ps[1]) | (t_f_ps[2] | t_f_ps[3]));
    d.imm[2] = (t_imm2[0] | t_imm2[1]);
    d.f_slot = (t_f_slot[0] | t_f_slot[1]);
    d.gin[3] = (t_gin3[0] | (t_gin3[1] | t_gin3[2]));
    d.f_width = (t_f_width[0] | t_f_width[1]);
    d.f_regmask = t_f_regmask[0];
    d.f_barid = (t_f_barid[0] | t_f_barid[1]);
    d.f_count = t_f_count[0];
    ccv_op_dec = d;
  endfunction

  // ---- FET's predecode and dec_slot's x_new (FA-32; FET F15 (24), D12 (21)) --
  // ccv_op_slots(instr): slotsOfWord as logic. Each predecode entry is a
  // record's fixed bits within [10:0] (the opcode); its slots are its row's
  // rule, a kSlotsMaskPop row's the popcount of its mask field (1 when
  // empty), and fet_kind its row's. No entry: 1 slot, FETK_NONE. gen-ops
  // refuses two entries one word could match with different rules, so the
  // hits OR. Held to stub.h's slotsOfWord by gen-ops --crosscheck.
  localparam int W_NSLOTS = 5;

  typedef struct packed {
    logic hit;                     // a predecode entry matches
    logic [W_NSLOTS-1:0] slots;    // 1 to 16
    logic [2:0] fet_kind;
  } ccv_op_slots_t;

  // It reads the opcode and the mask fields alone: the rest of w goes unused.
  /* verilator lint_off UNUSEDSIGNAL */
  function automatic ccv_op_slots_t ccv_op_slots(input logic [W_INSN-1:0] w);
    ccv_op_slots_t s;
    logic [152:0] g;
    logic [152:0][W_NSLOTS-1:0] t_slots;
    logic [11:0][3-1:0] t_fet_kind;
    logic [W_NSLOTS-1:0] pc0;
    logic [W_NSLOTS-1:0] pc1;
    s = '0;
    pc0 = ((W_NSLOTS'(w[11]) + W_NSLOTS'(w[12])) + (W_NSLOTS'(w[13]) + W_NSLOTS'(w[14])));  // popcount of 48'h000000007800
    if (pc0 == '0) pc0 = W_NSLOTS'(1);
    pc1 = ((((W_NSLOTS'(w[8]) + W_NSLOTS'(w[9])) + (W_NSLOTS'(w[10]) + W_NSLOTS'(w[11]))) + ((W_NSLOTS'(w[12]) + W_NSLOTS'(w[13])) + (W_NSLOTS'(w[14]) + W_NSLOTS'(w[15])))) + (((W_NSLOTS'(w[16]) + W_NSLOTS'(w[17])) + (W_NSLOTS'(w[18]) + W_NSLOTS'(w[19]))) + ((W_NSLOTS'(w[20]) + W_NSLOTS'(w[21])) + (W_NSLOTS'(w[22]) + W_NSLOTS'(w[23])))));  // popcount of 48'h000000ffff00
    if (pc1 == '0) pc1 = W_NSLOTS'(1);
    g[0] = (w[10:0] & 11'h0ff) == 11'h0f6;  // POR
    g[1] = (w[10:0] & 11'h7ff) == 11'h02f;  // MOVI48
    g[2] = (w[10:0] & 11'h0ff) == 11'h072;  // SRD
    g[3] = (w[10:0] & 11'h7ff) == 11'h020;  // LD_GLOBAL
    g[4] = (w[10:0] & 11'h7ff) == 11'h140;  // MADLO
    g[5] = (w[10:0] & 11'h7ff) == 11'h018;  // SETP_LT
    g[6] = (w[10:0] & 11'h7ff) == 11'h068;  // BRA_PRED
    g[7] = (w[10:0] & 11'h7ff) == 11'h120;  // LD_GLOBAL_IDX
    g[8] = (w[10:0] & 11'h0ff) == 11'h002;  // C_ADD
    g[9] = (w[10:0] & 11'h7ff) == 11'h004;  // ADD_P
    g[10] = (w[10:0] & 11'h7ff) == 11'h160;  // ST_GLOBAL_IDX
    g[11] = (w[10:0] & 11'h7ff) == 11'h520;  // SZ_GLOBAL_LD_U8
    g[12] = (w[10:0] & 11'h7ff) == 11'h560;  // SZ_GLOBAL_LD_S8
    g[13] = (w[10:0] & 11'h7ff) == 11'h5a0;  // SZ_GLOBAL_LD_U16
    g[14] = (w[10:0] & 11'h7ff) == 11'h5e0;  // SZ_GLOBAL_LD_S16
    g[15] = (w[10:0] & 11'h7ff) == 11'h620;  // SZ_GLOBAL_ST_8
    g[16] = (w[10:0] & 11'h7ff) == 11'h660;  // SZ_GLOBAL_ST_16
    g[17] = (w[10:0] & 11'h0ff) == 11'h0da;  // C_EXIT
    g[18] = (w[10:0] & 11'h7ff) == 11'h02c;  // MOVI
    g[19] = (w[10:0] & 11'h7ff) == 11'h4c4;  // SEL
    g[20] = (w[10:0] & 11'h7ff) == 11'h034;  // LD_GLOBAL_P
    g[21] = (w[10:0] & 11'h7ff) == 11'h000;  // ADD
    g[22] = (w[10:0] & 11'h7ff) == 11'h080;  // MUL_LO
    g[23] = (w[10:0] & 11'h0ff) == 11'h00a;  // C_MUL_LO
    g[24] = (w[10:0] & 11'h0ff) == 11'h03a;  // C_MOV
    g[25] = (w[10:0] & 11'h0ff) == 11'h082;  // C_ADDI
    g[26] = (w[10:0] & 11'h0ff) == 11'h096;  // C_SHLI
    g[27] = (w[10:0] & 11'h7ff) == 11'h2cc;  // SHLI
    g[28] = (w[10:0] & 11'h7ff) == 11'h00f;  // ADDI48
    g[29] = (w[10:0] & 11'h0ff) == 11'h09a;  // C_SHRI
    g[30] = (w[10:0] & 11'h7ff) == 11'h144;  // MADLO_P
    g[31] = (w[10:0] & 11'h7ff) == 11'h0bc;  // SETP_EQ_NP
    g[32] = (w[10:0] & 11'h7ff) == 11'h1fc;  // SETP_LE_U_NP
    g[33] = (w[10:0] & 11'h7ff) == 11'h1bc;  // SETP_LT_U_NP
    g[34] = (w[10:0] & 11'h7ff) == 11'h03c;  // SETP_LT_NPI
    g[35] = (w[10:0] & 11'h0ff) == 11'h052;  // C_FMUL
    g[36] = (w[10:0] & 11'h7ff) == 11'h180;  // FNEG_F0
    g[37] = (w[10:0] & 11'h7ff) == 11'h0c0;  // FFMA_F0
    g[38] = (w[10:0] & 11'h00f) == 11'h001;  // FFMA_ACC_F0
    g[39] = (w[10:0] & 11'h7ff) == 11'h060;  // ST_GLOBAL
    g[40] = (w[10:0] & 11'h0ff) == 11'h0c6;  // C_BRA
    g[41] = (w[10:0] & 11'h4ff) == 11'h07b;  // PMOV_IMM
    g[42] = (w[10:0] & 11'h7ff) == 11'h030;  // SHFL_IDX
    g[43] = (w[10:0] & 11'h7ff) == 11'h430;  // SHFL_IDX_R
    g[44] = (w[10:0] & 11'h7ff) == 11'h070;  // SHFL_UP
    g[45] = (w[10:0] & 11'h7ff) == 11'h470;  // SHFL_UP_R
    g[46] = (w[10:0] & 11'h7ff) == 11'h0b0;  // SHFL_DOWN
    g[47] = (w[10:0] & 11'h7ff) == 11'h4b0;  // SHFL_DOWN_R
    g[48] = (w[10:0] & 11'h7ff) == 11'h0f0;  // SHFL_BFLY
    g[49] = (w[10:0] & 11'h7ff) == 11'h4f0;  // SHFL_BFLY_R
    g[50] = (w[10:0] & 11'h7ff) == 11'h130;  // VOTE_ANY
    g[51] = (w[10:0] & 11'h7ff) == 11'h170;  // VOTE_ALL
    g[52] = (w[10:0] & 11'h7ff) == 11'h230;  // BALLOT
    g[53] = (w[10:0] & 11'h7ff) == 11'h270;  // UNBALLOT
    g[54] = (w[10:0] & 11'h7ff) == 11'h320;  // LD_GLOBAL_SLOT
    g[55] = (w[10:0] & 11'h7ff) == 11'h360;  // ST_GLOBAL_SLOT
    g[56] = (w[10:0] & 11'h7ff) == 11'h220;  // LD_PRED_G
    g[57] = (w[10:0] & 11'h7ff) == 11'h260;  // ST_PRED_G
    g[58] = (w[10:0] & 11'h7ff) == 11'h420;  // LD_LOCAL
    g[59] = (w[10:0] & 11'h7ff) == 11'h460;  // ST_LOCAL
    g[60] = (w[10:0] & 11'h7ff) == 11'h4a0;  // LD_PRED_LOCAL
    g[61] = (w[10:0] & 11'h7ff) == 11'h4e0;  // ST_PRED_LOCAL
    g[62] = (w[10:0] & 11'h0ff) == 11'h0e2;  // C_FENCE
    g[63] = (w[10:0] & 11'h0ff) == 11'h0ce;  // C_BAR_ARRIVE
    g[64] = (w[10:0] & 11'h0ff) == 11'h0d2;  // C_BAR_WAIT
    g[65] = (w[10:0] & 11'h7ff) == 11'h00c;  // ADDI
    g[66] = (w[10:0] & 11'h7ff) == 11'h1cc;  // ANDI
    g[67] = (w[10:0] & 11'h7ff) == 11'h20c;  // ORI
    g[68] = (w[10:0] & 11'h7ff) == 11'h08c;  // MULI
    g[69] = (w[10:0] & 11'h7ff) == 11'h30c;  // SHRI
    g[70] = (w[10:0] & 11'h7ff) == 11'h34c;  // SRAI
    g[71] = (w[10:0] & 11'h0ff) == 11'h08a;  // C_ANDI
    g[72] = (w[10:0] & 11'h7ff) == 11'h1c0;  // AND
    g[73] = (w[10:0] & 11'h7ff) == 11'h280;  // ANDN
    g[74] = (w[10:0] & 11'h7ff) == 11'h200;  // OR
    g[75] = (w[10:0] & 11'h7ff) == 11'h240;  // XOR
    g[76] = (w[10:0] & 11'h7ff) == 11'h040;  // SUB
    g[77] = (w[10:0] & 11'h7ff) == 11'h100;  // MUL_HI_U
    g[78] = (w[10:0] & 11'h0ff) == 11'h00e;  // C_AND
    g[79] = (w[10:0] & 11'h0ff) == 11'h01a;  // C_ANDN
    g[80] = (w[10:0] & 11'h0ff) == 11'h012;  // C_OR
    g[81] = (w[10:0] & 11'h0ff) == 11'h016;  // C_XOR
    g[82] = (w[10:0] & 11'h0ff) == 11'h006;  // C_SUB
    g[83] = (w[10:0] & 11'h0ff) == 11'h03e;  // C_NEG
    g[84] = (w[10:0] & 11'h0ff) == 11'h042;  // C_NOT
    g[85] = (w[10:0] & 11'h00f) == 11'h00d;  // MAD_ACC
    g[86] = (w[10:0] & 11'h7ff) == 11'h010;  // ADDI_P
    g[87] = (w[10:0] & 11'h7ff) == 11'h484;  // MOV_P
    g[88] = (w[10:0] & 11'h7ff) == 11'h0fc;  // SETP_NE_NP
    g[89] = (w[10:0] & 11'h0ff) == 11'h0f2;  // PAND
    g[90] = (w[10:0] & 11'h7ff) == 11'h028;  // BRA
    g[91] = (w[10:0] & 11'h7ff) == 11'h0a8;  // CALL
    g[92] = (w[10:0] & 11'h0ff) == 11'h0d6;  // C_RET
    g[93] = (w[10:0] & 11'h0ff) == 11'h0c2;  // C_CHWIDTH
    g[94] = (w[10:0] & 11'h0ff) == 11'h038;  // CHWIDTH_MULTI
    g[95] = (w[10:0] & 11'h7ff) == 11'h0a0;  // LD_SHARED
    g[96] = (w[10:0] & 11'h7ff) == 11'h024;  // ATOM_ADD_G
    g[97] = (w[10:0] & 11'h7ff) == 11'h064;  // ATOM_MIN_S_G
    g[98] = (w[10:0] & 11'h7ff) == 11'h0a4;  // ATOM_MIN_U_G
    g[99] = (w[10:0] & 11'h7ff) == 11'h0e4;  // ATOM_MAX_S_G
    g[100] = (w[10:0] & 11'h7ff) == 11'h124;  // ATOM_MAX_U_G
    g[101] = (w[10:0] & 11'h7ff) == 11'h164;  // ATOM_AND_G
    g[102] = (w[10:0] & 11'h7ff) == 11'h1a4;  // ATOM_OR_G
    g[103] = (w[10:0] & 11'h7ff) == 11'h1e4;  // ATOM_XOR_G
    g[104] = (w[10:0] & 11'h7ff) == 11'h224;  // ATOM_EXCH_G
    g[105] = (w[10:0] & 11'h7ff) == 11'h424;  // ATOM_ADD_S
    g[106] = (w[10:0] & 11'h7ff) == 11'h464;  // ATOM_MIN_S_S
    g[107] = (w[10:0] & 11'h7ff) == 11'h4a4;  // ATOM_MIN_U_S
    g[108] = (w[10:0] & 11'h7ff) == 11'h4e4;  // ATOM_MAX_S_S
    g[109] = (w[10:0] & 11'h7ff) == 11'h524;  // ATOM_MAX_U_S
    g[110] = (w[10:0] & 11'h7ff) == 11'h564;  // ATOM_AND_S
    g[111] = (w[10:0] & 11'h7ff) == 11'h5a4;  // ATOM_OR_S
    g[112] = (w[10:0] & 11'h7ff) == 11'h5e4;  // ATOM_XOR_S
    g[113] = (w[10:0] & 11'h7ff) == 11'h624;  // ATOM_EXCH_S
    g[114] = (w[10:0] & 11'h7ff) == 11'h264;  // ATOM_ADD_F_G
    g[115] = (w[10:0] & 11'h7ff) == 11'h664;  // ATOM_ADD_F_S
    g[116] = (w[10:0] & 11'h7ff) == 11'h427;  // CAS_G
    g[117] = (w[10:0] & 11'h7ff) == 11'h467;  // CAS_S
    g[118] = (w[10:0] & 11'h7ff) == 11'h0e0;  // ST_SHARED
    g[119] = (w[10:0] & 11'h7ff) == 11'h1a0;  // LD_SHARED_IDX
    g[120] = (w[10:0] & 11'h7ff) == 11'h1e0;  // ST_SHARED_IDX
    g[121] = (w[10:0] & 11'h0ff) == 11'h062;  // C_LD_GLOBAL
    g[122] = (w[10:0] & 11'h0ff) == 11'h066;  // C_ST_GLOBAL
    g[123] = (w[10:0] & 11'h0ff) == 11'h08e;  // C_ORI
    g[124] = (w[10:0] & 11'h7ff) == 11'h044;  // SUB_P
    g[125] = (w[10:0] & 11'h7ff) == 11'h104;  // MUL_HI_U_P
    g[126] = (w[10:0] & 11'h7ff) == 11'h204;  // OR_P
    g[127] = (w[10:0] & 11'h7ff) == 11'h2d0;  // SHLI_P
    g[128] = (w[10:0] & 11'h7ff) == 11'h310;  // SHRI_P
    g[129] = (w[10:0] & 11'h0ff) == 11'h04a;  // C_FADD
    g[130] = (w[10:0] & 11'h7ff) == 11'h007;  // RCP_F32_P
    g[131] = (w[10:0] & 11'h0ff) == 11'h0fa;  // PXOR
    g[132] = (w[10:0] & 11'h0ff) == 11'h0de;  // C_RECONV
    g[133] = (w[10:0] & 11'h0ff) == 11'h0fe;  // PMOV
    g[134] = (w[10:0] & 11'h7ff) == 11'h168;  // NANOWAIT
    g[135] = (w[10:0] & 11'h7ff) == 11'h1a8;  // MONITOR
    g[136] = (w[10:0] & 11'h7ff) == 11'h1e8;  // MWAIT
    g[137] = (w[10:0] & 11'h7ff) == 11'h0e8;  // BAR_INIT
    g[138] = (w[10:0] & 11'h7ff) == 11'h128;  // BAR_WAIT_PHASE
    g[139] = (w[10:0] & 11'h7ff) == 11'h2c0;  // SHL
    g[140] = (w[10:0] & 11'h7ff) == 11'h300;  // SHR
    g[141] = (w[10:0] & 11'h7ff) == 11'h340;  // SRA
    g[142] = (w[10:0] & 11'h0ff) == 11'h01e;  // C_SHL
    g[143] = (w[10:0] & 11'h0ff) == 11'h022;  // C_SHR
    g[144] = (w[10:0] & 11'h0ff) == 11'h09e;  // C_SRAI
    g[145] = (w[10:0] & 11'h7ff) == 11'h350;  // SRAI_P
    g[146] = (w[10:0] & 11'h7ff) == 11'h24c;  // XORI
    g[147] = (w[10:0] & 11'h7ff) == 11'h07c;  // SETP_LE_NP
    g[148] = (w[10:0] & 11'h7ff) == 11'h2fc;  // SETP_LE_F_NP
    g[149] = (w[10:0] & 11'h7ff) == 11'h2bc;  // SETP_LT_F_NP
    g[150] = (w[10:0] & 11'h7ff) == 11'h33c;  // SETP_EQ_F_NPI
    g[151] = (w[10:0] & 11'h0ff) == 11'h05e;  // C_FMAX
    g[152] = (w[10:0] & 11'h0ff) == 11'h05a;  // C_FMIN
    t_slots[0] = ({W_NSLOTS{g[0]}} & W_NSLOTS'(1));
    t_slots[1] = ({W_NSLOTS{g[1]}} & W_NSLOTS'(1));
    t_slots[2] = ({W_NSLOTS{g[2]}} & W_NSLOTS'(1));
    t_slots[3] = ({W_NSLOTS{g[3]}} & W_NSLOTS'(1));
    t_slots[4] = ({W_NSLOTS{g[4]}} & W_NSLOTS'(1));
    t_slots[5] = ({W_NSLOTS{g[5]}} & W_NSLOTS'(1));
    t_slots[6] = ({W_NSLOTS{g[6]}} & W_NSLOTS'(1));
    t_fet_kind[0] = ({3{g[6]}} & 3'd1);
    t_slots[7] = ({W_NSLOTS{g[7]}} & W_NSLOTS'(1));
    t_slots[8] = ({W_NSLOTS{g[8]}} & W_NSLOTS'(1));
    t_slots[9] = ({W_NSLOTS{g[9]}} & W_NSLOTS'(1));
    t_slots[10] = ({W_NSLOTS{g[10]}} & W_NSLOTS'(1));
    t_slots[11] = ({W_NSLOTS{g[11]}} & W_NSLOTS'(1));
    t_slots[12] = ({W_NSLOTS{g[12]}} & W_NSLOTS'(1));
    t_slots[13] = ({W_NSLOTS{g[13]}} & W_NSLOTS'(1));
    t_slots[14] = ({W_NSLOTS{g[14]}} & W_NSLOTS'(1));
    t_slots[15] = ({W_NSLOTS{g[15]}} & W_NSLOTS'(1));
    t_slots[16] = ({W_NSLOTS{g[16]}} & W_NSLOTS'(1));
    t_slots[17] = ({W_NSLOTS{g[17]}} & W_NSLOTS'(1));
    t_fet_kind[1] = ({3{g[17]}} & 3'd6);
    t_slots[18] = ({W_NSLOTS{g[18]}} & W_NSLOTS'(1));
    t_slots[19] = ({W_NSLOTS{g[19]}} & W_NSLOTS'(1));
    t_slots[20] = ({W_NSLOTS{g[20]}} & W_NSLOTS'(1));
    t_slots[21] = ({W_NSLOTS{g[21]}} & W_NSLOTS'(1));
    t_slots[22] = ({W_NSLOTS{g[22]}} & W_NSLOTS'(1));
    t_slots[23] = ({W_NSLOTS{g[23]}} & W_NSLOTS'(1));
    t_slots[24] = ({W_NSLOTS{g[24]}} & W_NSLOTS'(1));
    t_slots[25] = ({W_NSLOTS{g[25]}} & W_NSLOTS'(1));
    t_slots[26] = ({W_NSLOTS{g[26]}} & W_NSLOTS'(1));
    t_slots[27] = ({W_NSLOTS{g[27]}} & W_NSLOTS'(1));
    t_slots[28] = ({W_NSLOTS{g[28]}} & W_NSLOTS'(1));
    t_slots[29] = ({W_NSLOTS{g[29]}} & W_NSLOTS'(1));
    t_slots[30] = ({W_NSLOTS{g[30]}} & W_NSLOTS'(1));
    t_slots[31] = ({W_NSLOTS{g[31]}} & W_NSLOTS'(1));
    t_slots[32] = ({W_NSLOTS{g[32]}} & W_NSLOTS'(1));
    t_slots[33] = ({W_NSLOTS{g[33]}} & W_NSLOTS'(1));
    t_slots[34] = ({W_NSLOTS{g[34]}} & W_NSLOTS'(1));
    t_slots[35] = ({W_NSLOTS{g[35]}} & W_NSLOTS'(1));
    t_slots[36] = ({W_NSLOTS{g[36]}} & W_NSLOTS'(1));
    t_slots[37] = ({W_NSLOTS{g[37]}} & W_NSLOTS'(1));
    t_slots[38] = ({W_NSLOTS{g[38]}} & W_NSLOTS'(1));
    t_slots[39] = ({W_NSLOTS{g[39]}} & W_NSLOTS'(1));
    t_slots[40] = ({W_NSLOTS{g[40]}} & W_NSLOTS'(1));
    t_fet_kind[2] = ({3{g[40]}} & 3'd2);
    t_slots[41] = ({W_NSLOTS{g[41]}} & W_NSLOTS'(1));
    t_slots[42] = ({W_NSLOTS{g[42]}} & W_NSLOTS'(1));
    t_slots[43] = ({W_NSLOTS{g[43]}} & W_NSLOTS'(1));
    t_slots[44] = ({W_NSLOTS{g[44]}} & W_NSLOTS'(1));
    t_slots[45] = ({W_NSLOTS{g[45]}} & W_NSLOTS'(1));
    t_slots[46] = ({W_NSLOTS{g[46]}} & W_NSLOTS'(1));
    t_slots[47] = ({W_NSLOTS{g[47]}} & W_NSLOTS'(1));
    t_slots[48] = ({W_NSLOTS{g[48]}} & W_NSLOTS'(1));
    t_slots[49] = ({W_NSLOTS{g[49]}} & W_NSLOTS'(1));
    t_slots[50] = ({W_NSLOTS{g[50]}} & W_NSLOTS'(1));
    t_slots[51] = ({W_NSLOTS{g[51]}} & W_NSLOTS'(1));
    t_slots[52] = ({W_NSLOTS{g[52]}} & W_NSLOTS'(1));
    t_slots[53] = ({W_NSLOTS{g[53]}} & W_NSLOTS'(1));
    t_slots[54] = ({W_NSLOTS{g[54]}} & W_NSLOTS'(1));
    t_slots[55] = ({W_NSLOTS{g[55]}} & W_NSLOTS'(1));
    t_slots[56] = ({W_NSLOTS{g[56]}} & pc0);
    t_slots[57] = ({W_NSLOTS{g[57]}} & pc0);
    t_slots[58] = ({W_NSLOTS{g[58]}} & W_NSLOTS'(1));
    t_slots[59] = ({W_NSLOTS{g[59]}} & W_NSLOTS'(1));
    t_slots[60] = ({W_NSLOTS{g[60]}} & pc0);
    t_slots[61] = ({W_NSLOTS{g[61]}} & pc0);
    t_slots[62] = ({W_NSLOTS{g[62]}} & W_NSLOTS'(1));
    t_slots[63] = ({W_NSLOTS{g[63]}} & W_NSLOTS'(1));
    t_slots[64] = ({W_NSLOTS{g[64]}} & W_NSLOTS'(1));
    t_fet_kind[3] = ({3{g[64]}} & 3'd4);
    t_slots[65] = ({W_NSLOTS{g[65]}} & W_NSLOTS'(1));
    t_slots[66] = ({W_NSLOTS{g[66]}} & W_NSLOTS'(1));
    t_slots[67] = ({W_NSLOTS{g[67]}} & W_NSLOTS'(1));
    t_slots[68] = ({W_NSLOTS{g[68]}} & W_NSLOTS'(1));
    t_slots[69] = ({W_NSLOTS{g[69]}} & W_NSLOTS'(1));
    t_slots[70] = ({W_NSLOTS{g[70]}} & W_NSLOTS'(1));
    t_slots[71] = ({W_NSLOTS{g[71]}} & W_NSLOTS'(1));
    t_slots[72] = ({W_NSLOTS{g[72]}} & W_NSLOTS'(1));
    t_slots[73] = ({W_NSLOTS{g[73]}} & W_NSLOTS'(1));
    t_slots[74] = ({W_NSLOTS{g[74]}} & W_NSLOTS'(1));
    t_slots[75] = ({W_NSLOTS{g[75]}} & W_NSLOTS'(1));
    t_slots[76] = ({W_NSLOTS{g[76]}} & W_NSLOTS'(1));
    t_slots[77] = ({W_NSLOTS{g[77]}} & W_NSLOTS'(1));
    t_slots[78] = ({W_NSLOTS{g[78]}} & W_NSLOTS'(1));
    t_slots[79] = ({W_NSLOTS{g[79]}} & W_NSLOTS'(1));
    t_slots[80] = ({W_NSLOTS{g[80]}} & W_NSLOTS'(1));
    t_slots[81] = ({W_NSLOTS{g[81]}} & W_NSLOTS'(1));
    t_slots[82] = ({W_NSLOTS{g[82]}} & W_NSLOTS'(1));
    t_slots[83] = ({W_NSLOTS{g[83]}} & W_NSLOTS'(1));
    t_slots[84] = ({W_NSLOTS{g[84]}} & W_NSLOTS'(1));
    t_slots[85] = ({W_NSLOTS{g[85]}} & W_NSLOTS'(1));
    t_slots[86] = ({W_NSLOTS{g[86]}} & W_NSLOTS'(1));
    t_slots[87] = ({W_NSLOTS{g[87]}} & W_NSLOTS'(1));
    t_slots[88] = ({W_NSLOTS{g[88]}} & W_NSLOTS'(1));
    t_slots[89] = ({W_NSLOTS{g[89]}} & W_NSLOTS'(1));
    t_slots[90] = ({W_NSLOTS{g[90]}} & W_NSLOTS'(1));
    t_fet_kind[4] = ({3{g[90]}} & 3'd2);
    t_slots[91] = ({W_NSLOTS{g[91]}} & W_NSLOTS'(1));
    t_fet_kind[5] = ({3{g[91]}} & 3'd2);
    t_slots[92] = ({W_NSLOTS{g[92]}} & W_NSLOTS'(1));
    t_fet_kind[6] = ({3{g[92]}} & 3'd3);
    t_slots[93] = ({W_NSLOTS{g[93]}} & W_NSLOTS'(1));
    t_fet_kind[7] = ({3{g[93]}} & 3'd7);
    t_slots[94] = ({W_NSLOTS{g[94]}} & pc1);
    t_fet_kind[8] = ({3{g[94]}} & 3'd7);
    t_slots[95] = ({W_NSLOTS{g[95]}} & W_NSLOTS'(1));
    t_slots[96] = ({W_NSLOTS{g[96]}} & W_NSLOTS'(2));
    t_slots[97] = ({W_NSLOTS{g[97]}} & W_NSLOTS'(2));
    t_slots[98] = ({W_NSLOTS{g[98]}} & W_NSLOTS'(2));
    t_slots[99] = ({W_NSLOTS{g[99]}} & W_NSLOTS'(2));
    t_slots[100] = ({W_NSLOTS{g[100]}} & W_NSLOTS'(2));
    t_slots[101] = ({W_NSLOTS{g[101]}} & W_NSLOTS'(2));
    t_slots[102] = ({W_NSLOTS{g[102]}} & W_NSLOTS'(2));
    t_slots[103] = ({W_NSLOTS{g[103]}} & W_NSLOTS'(2));
    t_slots[104] = ({W_NSLOTS{g[104]}} & W_NSLOTS'(2));
    t_slots[105] = ({W_NSLOTS{g[105]}} & W_NSLOTS'(2));
    t_slots[106] = ({W_NSLOTS{g[106]}} & W_NSLOTS'(2));
    t_slots[107] = ({W_NSLOTS{g[107]}} & W_NSLOTS'(2));
    t_slots[108] = ({W_NSLOTS{g[108]}} & W_NSLOTS'(2));
    t_slots[109] = ({W_NSLOTS{g[109]}} & W_NSLOTS'(2));
    t_slots[110] = ({W_NSLOTS{g[110]}} & W_NSLOTS'(2));
    t_slots[111] = ({W_NSLOTS{g[111]}} & W_NSLOTS'(2));
    t_slots[112] = ({W_NSLOTS{g[112]}} & W_NSLOTS'(2));
    t_slots[113] = ({W_NSLOTS{g[113]}} & W_NSLOTS'(2));
    t_slots[114] = ({W_NSLOTS{g[114]}} & W_NSLOTS'(2));
    t_slots[115] = ({W_NSLOTS{g[115]}} & W_NSLOTS'(2));
    t_slots[116] = ({W_NSLOTS{g[116]}} & W_NSLOTS'(2));
    t_slots[117] = ({W_NSLOTS{g[117]}} & W_NSLOTS'(2));
    t_slots[118] = ({W_NSLOTS{g[118]}} & W_NSLOTS'(1));
    t_slots[119] = ({W_NSLOTS{g[119]}} & W_NSLOTS'(1));
    t_slots[120] = ({W_NSLOTS{g[120]}} & W_NSLOTS'(1));
    t_slots[121] = ({W_NSLOTS{g[121]}} & W_NSLOTS'(1));
    t_slots[122] = ({W_NSLOTS{g[122]}} & W_NSLOTS'(1));
    t_slots[123] = ({W_NSLOTS{g[123]}} & W_NSLOTS'(1));
    t_slots[124] = ({W_NSLOTS{g[124]}} & W_NSLOTS'(1));
    t_slots[125] = ({W_NSLOTS{g[125]}} & W_NSLOTS'(1));
    t_slots[126] = ({W_NSLOTS{g[126]}} & W_NSLOTS'(1));
    t_slots[127] = ({W_NSLOTS{g[127]}} & W_NSLOTS'(1));
    t_slots[128] = ({W_NSLOTS{g[128]}} & W_NSLOTS'(1));
    t_slots[129] = ({W_NSLOTS{g[129]}} & W_NSLOTS'(1));
    t_slots[130] = ({W_NSLOTS{g[130]}} & W_NSLOTS'(1));
    t_slots[131] = ({W_NSLOTS{g[131]}} & W_NSLOTS'(1));
    t_slots[132] = ({W_NSLOTS{g[132]}} & W_NSLOTS'(1));
    t_slots[133] = ({W_NSLOTS{g[133]}} & W_NSLOTS'(1));
    t_slots[134] = ({W_NSLOTS{g[134]}} & W_NSLOTS'(1));
    t_fet_kind[9] = ({3{g[134]}} & 3'd5);
    t_slots[135] = ({W_NSLOTS{g[135]}} & W_NSLOTS'(1));
    t_slots[136] = ({W_NSLOTS{g[136]}} & W_NSLOTS'(1));
    t_fet_kind[10] = ({3{g[136]}} & 3'd5);
    t_slots[137] = ({W_NSLOTS{g[137]}} & W_NSLOTS'(1));
    t_slots[138] = ({W_NSLOTS{g[138]}} & W_NSLOTS'(1));
    t_fet_kind[11] = ({3{g[138]}} & 3'd4);
    t_slots[139] = ({W_NSLOTS{g[139]}} & W_NSLOTS'(1));
    t_slots[140] = ({W_NSLOTS{g[140]}} & W_NSLOTS'(1));
    t_slots[141] = ({W_NSLOTS{g[141]}} & W_NSLOTS'(1));
    t_slots[142] = ({W_NSLOTS{g[142]}} & W_NSLOTS'(1));
    t_slots[143] = ({W_NSLOTS{g[143]}} & W_NSLOTS'(1));
    t_slots[144] = ({W_NSLOTS{g[144]}} & W_NSLOTS'(1));
    t_slots[145] = ({W_NSLOTS{g[145]}} & W_NSLOTS'(1));
    t_slots[146] = ({W_NSLOTS{g[146]}} & W_NSLOTS'(1));
    t_slots[147] = ({W_NSLOTS{g[147]}} & W_NSLOTS'(1));
    t_slots[148] = ({W_NSLOTS{g[148]}} & W_NSLOTS'(1));
    t_slots[149] = ({W_NSLOTS{g[149]}} & W_NSLOTS'(1));
    t_slots[150] = ({W_NSLOTS{g[150]}} & W_NSLOTS'(1));
    t_slots[151] = ({W_NSLOTS{g[151]}} & W_NSLOTS'(1));
    t_slots[152] = ({W_NSLOTS{g[152]}} & W_NSLOTS'(1));
    s.slots = (((((((t_slots[0] | t_slots[1]) | (t_slots[2] | t_slots[3])) | ((t_slots[4] | t_slots[5]) | (t_slots[6] | (t_slots[7] | t_slots[8])))) | (((t_slots[9] | t_slots[10]) | (t_slots[11] | (t_slots[12] | t_slots[13]))) | ((t_slots[14] | t_slots[15]) | (t_slots[16] | (t_slots[17] | t_slots[18]))))) | ((((t_slots[19] | t_slots[20]) | (t_slots[21] | t_slots[22])) | ((t_slots[23] | t_slots[24]) | (t_slots[25] | (t_slots[26] | t_slots[27])))) | (((t_slots[28] | t_slots[29]) | (t_slots[30] | (t_slots[31] | t_slots[32]))) | ((t_slots[33] | t_slots[34]) | (t_slots[35] | (t_slots[36] | t_slots[37])))))) | (((((t_slots[38] | t_slots[39]) | (t_slots[40] | t_slots[41])) | ((t_slots[42] | t_slots[43]) | (t_slots[44] | (t_slots[45] | t_slots[46])))) | (((t_slots[47] | t_slots[48]) | (t_slots[49] | (t_slots[50] | t_slots[51]))) | ((t_slots[52] | t_slots[53]) | (t_slots[54] | (t_slots[55] | t_slots[56]))))) | ((((t_slots[57] | t_slots[58]) | (t_slots[59] | t_slots[60])) | ((t_slots[61] | t_slots[62]) | (t_slots[63] | (t_slots[64] | t_slots[65])))) | (((t_slots[66] | t_slots[67]) | (t_slots[68] | (t_slots[69] | t_slots[70]))) | ((t_slots[71] | t_slots[72]) | (t_slots[73] | (t_slots[74] | t_slots[75]))))))) | ((((((t_slots[76] | t_slots[77]) | (t_slots[78] | t_slots[79])) | ((t_slots[80] | t_slots[81]) | (t_slots[82] | (t_slots[83] | t_slots[84])))) | (((t_slots[85] | t_slots[86]) | (t_slots[87] | (t_slots[88] | t_slots[89]))) | ((t_slots[90] | t_slots[91]) | (t_slots[92] | (t_slots[93] | t_slots[94]))))) | ((((t_slots[95] | t_slots[96]) | (t_slots[97] | t_slots[98])) | ((t_slots[99] | t_slots[100]) | (t_slots[101] | (t_slots[102] | t_slots[103])))) | (((t_slots[104] | t_slots[105]) | (t_slots[106] | (t_slots[107] | t_slots[108]))) | ((t_slots[109] | t_slots[110]) | (t_slots[111] | (t_slots[112] | t_slots[113])))))) | (((((t_slots[114] | t_slots[115]) | (t_slots[116] | t_slots[117])) | ((t_slots[118] | t_slots[119]) | (t_slots[120] | (t_slots[121] | t_slots[122])))) | (((t_slots[123] | t_slots[124]) | (t_slots[125] | (t_slots[126] | t_slots[127]))) | ((t_slots[128] | t_slots[129]) | (t_slots[130] | (t_slots[131] | t_slots[132]))))) | ((((t_slots[133] | t_slots[134]) | (t_slots[135] | (t_slots[136] | t_slots[137]))) | ((t_slots[138] | t_slots[139]) | (t_slots[140] | (t_slots[141] | t_slots[142])))) | (((t_slots[143] | t_slots[144]) | (t_slots[145] | (t_slots[146] | t_slots[147]))) | ((t_slots[148] | t_slots[149]) | (t_slots[150] | (t_slots[151] | t_slots[152]))))))));
    s.fet_kind = (((t_fet_kind[0] | (t_fet_kind[1] | t_fet_kind[2])) | (t_fet_kind[3] | (t_fet_kind[4] | t_fet_kind[5]))) | ((t_fet_kind[6] | (t_fet_kind[7] | t_fet_kind[8])) | (t_fet_kind[9] | (t_fet_kind[10] | t_fet_kind[11]))));
    s.hit = |g;
    if (!s.hit) s.slots = W_NSLOTS'(1);
    ccv_op_slots = s;
  endfunction
  /* verilator lint_on UNUSEDSIGNAL */

endpackage
/* verilator lint_on UNUSEDPARAM */

`endif  // CCV_OPS_PKG_SV
