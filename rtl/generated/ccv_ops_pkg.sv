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
  localparam int N_OPS = 153;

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
      OP_MONITOR: a = {4'd11, 3'd0, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00028, 3'd0};
      OP_MWAIT: a = {4'd13, 3'd1, 1'b0, 1'b1, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd5, 22'h01038, 3'd0};
      OP_SRD_SEL4: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SRD_SEL5: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SRD_SEL6: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
      OP_SRD_SEL7: a = {4'd0, 3'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 1'b0, 2'd0, 3'd0, 22'h00401, 3'd0};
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
  localparam logic [W_FMT-1:0] FMT_EBRA = 6'd13;
  localparam logic [W_FMT-1:0] FMT_EBRAP = 6'd14;
  localparam logic [W_FMT-1:0] FMT_ECALL = 6'd15;
  localparam logic [W_FMT-1:0] FMT_EMON = 6'd16;
  localparam logic [W_FMT-1:0] FMT_EWAIT = 6'd17;
  localparam logic [W_FMT-1:0] FMT_F = 6'd18;
  localparam logic [W_FMT-1:0] FMT_F48 = 6'd19;
  localparam logic [W_FMT-1:0] FMT_GBALLOT = 6'd20;
  localparam logic [W_FMT-1:0] FMT_GSHFL = 6'd21;
  localparam logic [W_FMT-1:0] FMT_GSHFLR = 6'd22;
  localparam logic [W_FMT-1:0] FMT_GUNBALLOT = 6'd23;
  localparam logic [W_FMT-1:0] FMT_GVOTE = 6'd24;
  localparam logic [W_FMT-1:0] FMT_ICHW = 6'd25;
  localparam logic [W_FMT-1:0] FMT_IPMOV = 6'd26;
  localparam logic [W_FMT-1:0] FMT_J = 6'd27;
  localparam logic [W_FMT-1:0] FMT_KBRA = 6'd28;
  localparam logic [W_FMT-1:0] FMT_KCHW = 6'd29;
  localparam logic [W_FMT-1:0] FMT_KMEM = 6'd30;
  localparam logic [W_FMT-1:0] FMT_KPLOG = 6'd31;
  localparam logic [W_FMT-1:0] FMT_KRAW = 6'd32;
  localparam logic [W_FMT-1:0] FMT_KRI = 6'd33;
  localparam logic [W_FMT-1:0] FMT_KRR = 6'd34;
  localparam logic [W_FMT-1:0] FMT_KSRD = 6'd35;
  localparam logic [W_FMT-1:0] FMT_M = 6'd36;
  localparam logic [W_FMT-1:0] FMT_MP = 6'd37;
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
    ccv_op_of = o;
  endfunction

  // 1 when a word matches one of the pinned compiler's 285 instruction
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
    if ((w & 48'h0000f80007ff) == 48'h0000000000e8) u = 1'b1;  // BAR_INIT
    if ((w & 48'h0000c7f807ff) == 48'h000000000128) u = 1'b1;  // BAR_WAIT_PHASE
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
    if ((w & 48'h0000f80007ff) == 48'h000010000200) u = 1'b1;  // CVT_F32_S32
    if ((w & 48'h0000f80007ff) == 48'h000010000300) u = 1'b1;  // CVT_F32_U32
    if ((w & 48'h0000c00007ff) == 48'h000080000304) u = 1'b1;  // CVT_F32_U32_P
    if ((w & 48'h0000f80007ff) == 48'h000018000040) u = 1'b1;  // CVT_S32_F32
    if ((w & 48'h0000c00007ff) == 48'h0000c0000044) u = 1'b1;  // CVT_S32_F32_P
    if ((w & 48'h0000f80007ff) == 48'h000018000440) u = 1'b1;  // CVT_U32_F32
    if ((w & 48'h0000c00007ff) == 48'h0000c0000444) u = 1'b1;  // CVT_U32_F32_P
    if ((w & 48'h0000000000ff) == 48'h000000000046) u = 1'b1;  // C_ABS
    if ((w & 48'h0000000008ff) == 48'h0000000000ee) u = 1'b1;  // C_BALLOT
    if ((w & 48'h0000000000ff) == 48'h0000000000ca) u = 1'b1;  // C_CALL
    if ((w & 48'h0000000000ff) == 48'h00000000004e) u = 1'b1;  // C_FADD_F1
    if ((w & 48'h0000000000ff) == 48'h00000000005e) u = 1'b1;  // C_FMAX
    if ((w & 48'h0000000000ff) == 48'h00000000005a) u = 1'b1;  // C_FMIN
    if ((w & 48'h0000000000ff) == 48'h000000000056) u = 1'b1;  // C_FMUL_F1
    if ((w & 48'h0000000000ff) == 48'h00000000006a) u = 1'b1;  // C_LD_SHARED
    if ((w & 48'h0000000000ff) == 48'h000000000032) u = 1'b1;  // C_MAX_S
    if ((w & 48'h0000000000ff) == 48'h0000000000a6) u = 1'b1;  // C_MAX_SI
    if ((w & 48'h0000000000ff) == 48'h000000000036) u = 1'b1;  // C_MAX_U
    if ((w & 48'h0000000000ff) == 48'h00000000002a) u = 1'b1;  // C_MIN_S
    if ((w & 48'h0000000000ff) == 48'h0000000000a2) u = 1'b1;  // C_MIN_SI
    if ((w & 48'h0000000000ff) == 48'h00000000002e) u = 1'b1;  // C_MIN_U
    if ((w & 48'h0000000000ff) == 48'h0000000000aa) u = 1'b1;  // C_MOVI
    if ((w & 48'h0000000000ff) == 48'h00000000001e) u = 1'b1;  // C_SHL
    if ((w & 48'h0000000000ff) == 48'h000000000022) u = 1'b1;  // C_SHR
    if ((w & 48'h0000000000ff) == 48'h000000000026) u = 1'b1;  // C_SRA
    if ((w & 48'h0000000000ff) == 48'h00000000009e) u = 1'b1;  // C_SRAI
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
    if ((w & 48'h0000f80007ff) == 48'h0000080001c0) u = 1'b1;  // FABS_F0
    if ((w & 48'h0000f80007ff) == 48'h0000080003c0) u = 1'b1;  // FABS_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000000) u = 1'b1;  // FADD
    if ((w & 48'h0000f80007ff) == 48'h000008000200) u = 1'b1;  // FADD_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000200) u = 1'b1;  // FADD_F1_W8
    if ((w & 48'h0000c00007ff) == 48'h000040000004) u = 1'b1;  // FADD_P
    if ((w & 48'h0000f80007ff) == 48'h000008000000) u = 1'b1;  // FADD_W8
    if ((w & 48'h00000000000f) == 48'h000000000005) u = 1'b1;  // FFMA_ACC_F1
    if ((w & 48'h0000f80007ff) == 48'h0000080002c0) u = 1'b1;  // FFMA_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000140) u = 1'b1;  // FMAX
    if ((w & 48'h0000f80007ff) == 48'h000008000340) u = 1'b1;  // FMAX_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000100) u = 1'b1;  // FMIN
    if ((w & 48'h0000f80007ff) == 48'h000008000300) u = 1'b1;  // FMIN_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000080) u = 1'b1;  // FMUL
    if ((w & 48'h0000f80007ff) == 48'h000008000280) u = 1'b1;  // FMUL_F1
    if ((w & 48'h0000f80007ff) == 48'h000008000280) u = 1'b1;  // FMUL_F1_W8
    if ((w & 48'h0000c00007ff) == 48'h000040000084) u = 1'b1;  // FMUL_P
    if ((w & 48'h0000f80007ff) == 48'h000008000080) u = 1'b1;  // FMUL_W8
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
    if ((w & 48'h0000f80007ff) == 48'h000040000000) u = 1'b1;  // RCP_F32
    if ((w & 48'h0000078007ff) == 48'h000000000098) u = 1'b1;  // SETP_EQ
    if ((w & 48'h0000078007ff) == 48'h000000000318) u = 1'b1;  // SETP_EQ_F
    if ((w & 48'h0000078007ff) == 48'h000000800318) u = 1'b1;  // SETP_EQ_F1
    if ((w & 48'h00003f8007ff) == 48'h00000080033c) u = 1'b1;  // SETP_EQ_F1_NP
    if ((w & 48'h0000000007ff) == 48'h00000000031c) u = 1'b1;  // SETP_EQ_F_I
    if ((w & 48'h00003f8007ff) == 48'h00000000033c) u = 1'b1;  // SETP_EQ_F_NP
    if ((w & 48'h0000380007ff) == 48'h00000800033c) u = 1'b1;  // SETP_EQ_F_NPI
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
    if ((w & 48'h00003f8007ff) == 48'h0000000002fc) u = 1'b1;  // SETP_LE_F_NP
    if ((w & 48'h0000380007ff) == 48'h0000080002fc) u = 1'b1;  // SETP_LE_F_NPI
    if ((w & 48'h0000000007ff) == 48'h00000000005c) u = 1'b1;  // SETP_LE_I
    if ((w & 48'h00003f8007ff) == 48'h00000000007c) u = 1'b1;  // SETP_LE_NP
    if ((w & 48'h0000380007ff) == 48'h00000800007c) u = 1'b1;  // SETP_LE_NPI
    if ((w & 48'h0000078007ff) == 48'h0000000001d8) u = 1'b1;  // SETP_LE_U
    if ((w & 48'h0000000007ff) == 48'h0000000001dc) u = 1'b1;  // SETP_LE_U_I
    if ((w & 48'h0000380007ff) == 48'h0000080001fc) u = 1'b1;  // SETP_LE_U_NPI
    if ((w & 48'h0000078007ff) == 48'h000000000298) u = 1'b1;  // SETP_LT_F
    if ((w & 48'h0000078007ff) == 48'h000000800298) u = 1'b1;  // SETP_LT_F1
    if ((w & 48'h00003f8007ff) == 48'h0000008002bc) u = 1'b1;  // SETP_LT_F1_NP
    if ((w & 48'h0000000007ff) == 48'h00000000029c) u = 1'b1;  // SETP_LT_F_I
    if ((w & 48'h00003f8007ff) == 48'h0000000002bc) u = 1'b1;  // SETP_LT_F_NP
    if ((w & 48'h0000380007ff) == 48'h0000080002bc) u = 1'b1;  // SETP_LT_F_NPI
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
    if ((w & 48'h0000f80007ff) == 48'h0000000002c0) u = 1'b1;  // SHL
    if ((w & 48'h0000c00007ff) == 48'h0000000002c4) u = 1'b1;  // SHL_P
    if ((w & 48'h0000f80007ff) == 48'h000000000300) u = 1'b1;  // SHR
    if ((w & 48'h0000c00007ff) == 48'h000000000304) u = 1'b1;  // SHR_P
    if ((w & 48'h0000f80007ff) == 48'h000040000140) u = 1'b1;  // SIN_F32
    if ((w & 48'h0000f80007ff) == 48'h000040000080) u = 1'b1;  // SQRT_F32
    if ((w & 48'h0000f80007ff) == 48'h000000000340) u = 1'b1;  // SRA
    if ((w & 48'h0000000007ff) == 48'h000000000350) u = 1'b1;  // SRAI_P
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
    if ((w & 48'h0000000007ff) == 48'h00000000024c) u = 1'b1;  // XORI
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

endpackage
/* verilator lint_on UNUSEDPARAM */

`endif  // CCV_OPS_PKG_SV
