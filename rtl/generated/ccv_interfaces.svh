// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-interfaces.py from schema/interfaces.json.
// Edit the source and regenerate; tools/verify.sh fails if this file is stale.

`ifndef CCV_INTERFACES_SVH
`define CCV_INTERFACES_SVH

// The payload structs below are sized from both parameter
// packages, so this header pulls them in rather than relying on a
// consumer having included them first.
`include "ccv_params_pkg.sv"

/* verilator lint_off UNUSEDPARAM */

// Every channel carries the same signals:
//   <name>_valid    Asserted ONE CYCLE AHEAD of the payload, on every interface without exception.
//   <name>_payload  The packed struct.
//   <name>_credit   Credit return.
//   <name>_stall    Stall-invalidate: temporarily invalidates outstanding credits.
//   <name>_wake     Wake request toward the receiver, asserted by the sender ahead of a send so a gated receiver can ungate.
//
// Common ports, on every block (fabric: how the top connects them):
//   core_clk         in   fan-in    The core clock, UNGATED -- the only clock a block receives.
//   rst_n            in   fan-in    Synchronous reset, ACTIVE LOW.
//   kill_valid       in   broadcast Grid teardown, one cycle ahead of the mask, broadcast by RAU to the eight blocks that own warp state (FET, DEC, OOE, RCU, MIU, SPM, SYU, PCA).
//   kill_warp_mask   in   broadcast Warps to discard, one bit per warp CONTEXT (CCV_WARP_CONTEXTS = 32: tier-1 and parked), driven by RAU.
//   kill_epoch       in   broadcast Epoch of the kill being broadcast.
//   kill_ack         out  gather    QUIESCED, not merely stopped: a block acks only when it holds no state for the killed warps AND has nothing in flight toward anyone else on their behalf.
//   kill_ack_epoch   out  gather    The kill_epoch this ack answers.
//   slot_guar        in   broadcast The slot-guarantee level, DCU to MIU, point to point (AR 497, MA rev 409-410, MA-67; named in TI-718, agreed MA rev 428, MI-141).
//   dcu_mwake_valid  in   broadcast PF-63/64 (AR 515-517, DA rev 145; TI-797, TI-798, TI-802; MA rev 555, OA 665): a monitored line's wake, DCU to SYU and RAU, one beat a cycle, no credit: DCU's dcu_mon holds a trig bit per warp context, set by a store, probe recall, eviction or a fill over the monitored way, or at once by an arm whose line already changed or that misses; a find-first over the trig bits sends one a cycle and clears it (MA rev 555).
//   dcu_mwake_id     in   broadcast PF-63/64 (AR 515-517, DA rev 145; TI-797, TI-798, TI-802; MA rev 555, OA 665): the warp context dcu_mwake_valid wakes, dcu_mon's entry index; don't-care while valid is low.
//   cru_twake_valid  in   broadcast PF-63/64 (AR 515-517, DA rev 145; TI-797, TI-798, TI-802; MA rev 555, OA 665): a timed wait's deadline reached, CRU to SYU and RAU, one beat a cycle, no credit.
//   cru_twake_id     in   broadcast PF-63/64 (AR 515-517, DA rev 145; TI-797, TI-798, TI-802; MA rev 555, OA 665): the warp context cru_twake_valid wakes; don't-care while valid is low.
//   rau_dcu_clr      in   broadcast PF-64 (TI-798, WA rev 172, MA rev 555): clears dcu_mon's entries of the masked warp contexts, one beat the cycle after they become FREE: an exit's bit, a kill's mask at the kill's end, all ones at a machine check's end.
//   host_irq         in   broadcast PF-66 (DA rev 146; TI-830, AR 527; CRU tab rev 44): the host completion interrupt, a pin of the core alone.
//   csr_valid        in   star      The CSR request's valid, from CRU, a cycle ahead of csr_req, as every channel's valid leads its payload (TI-821, AR 525; CRU spec tab rev 42).
//   csr_req          in   star      {word, write data, write enable}, from CRU, which owns the CSR fabric.
//   csr_rsp          out  star      {err, read data, done}: done in bit 0, the read data above it, err on top (TI-806; the CSR map, params/csr_map.
//   csr_credit       out  star      Credit return for the CSR channel.
//   clk_gated        out  observe   CCV_CHECK only: the block's clock gate is closed this cycle.

localparam int CCV_NUM_CHANNELS = 71;

// fet -> dec, 8/cycle
localparam int CCV_CH_FET_DEC_INSTR = 0;
// ooe -> fet, 4/cycle
localparam int CCV_CH_OOE_FET_DECQ_CREDIT = 1;
// dec -> ooe, 6/cycle
localparam int CCV_CH_DEC_OOE_UOP = 2;
// ooe -> rcu, 9/cycle
localparam int CCV_CH_OOE_RCU_ISSUE = 3;
// rcu -> lane, 1/cycle
localparam int CCV_CH_RCU_LANE_OPS = 4;
// lane -> rcu, 1/cycle
localparam int CCV_CH_LANE_RCU_RES = 5;
// rcu -> ooe, 7/cycle
localparam int CCV_CH_RCU_OOE_DONE = 6;
// rcu -> miu, 4/cycle
localparam int CCV_CH_RCU_MIU_ADDR = 7;
// miu -> rcu, 4/cycle
localparam int CCV_CH_MIU_RCU_DATA = 8;
// ooe -> miu, 4/cycle
localparam int CCV_CH_OOE_MIU_MEMOP = 9;
// miu -> ooe, 4/cycle
localparam int CCV_CH_MIU_OOE_CMPL = 10;
// ooe -> miu, 4/cycle
localparam int CCV_CH_OOE_MIU_RETIRE = 11;
// ooe -> fet, 1/cycle
localparam int CCV_CH_OOE_FET_REDIRECT = 12;
// ooe -> fet, 1/cycle
localparam int CCV_CH_OOE_FET_CKPT_FREE = 13;
// fet -> ooe, 4/cycle
localparam int CCV_CH_FET_OOE_PTGT = 14;
// miu -> spm, 4/cycle
localparam int CCV_CH_MIU_SPM_REQ = 15;
// spm -> miu, 4/cycle
localparam int CCV_CH_SPM_MIU_RSP = 16;
// miu -> dcu, 4/cycle
localparam int CCV_CH_MIU_DCU_REQ = 17;
// dcu -> miu, 4/cycle
localparam int CCV_CH_DCU_MIU_RSP = 18;
// dcu -> mlc, 1/cycle
localparam int CCV_CH_DCU_MLC_REQ = 19;
// mlc -> dcu, 1/cycle
localparam int CCV_CH_MLC_DCU_RSP = 20;
// mlc -> dcu, 1/cycle
localparam int CCV_CH_MLC_DCU_PROBE = 21;
// dcu -> mlc, 1/cycle
localparam int CCV_CH_DCU_MLC_PROBE_ACK = 22;
// fet -> mlc, 1/cycle
localparam int CCV_CH_FET_MLC_IFILL = 23;
// mlc -> fet, 1/cycle
localparam int CCV_CH_MLC_FET_IFILL_RSP = 24;
// miu -> fet, 1/cycle
localparam int CCV_CH_MIU_FET_ITLB = 25;
// fet -> miu, 1/cycle
localparam int CCV_CH_FET_MIU_ITLB_REQ = 26;
// mlc -> exb, 1/cycle
localparam int CCV_CH_MLC_EXB_REQ = 27;
// exb -> mlc, 1/cycle
localparam int CCV_CH_EXB_MLC_RSP = 28;
// exb -> EXTERNAL, 1/cycle
localparam int CCV_CH_EXB_EXT_OUT = 29;
// rau -> fet, 1/cycle
localparam int CCV_CH_RAU_FET_LAUNCH = 30;
// rau -> ooe, 1/cycle
localparam int CCV_CH_RAU_OOE_ALLOC = 31;
// ooe -> rau, 1/cycle
localparam int CCV_CH_OOE_RAU_STATUS = 32;
// rau -> ooe, 1/cycle
localparam int CCV_CH_RAU_OOE_DEMOTE = 33;
// ooe -> rau, 1/cycle
localparam int CCV_CH_OOE_RAU_DRAINED = 34;
// rau -> rcu, 1/cycle
localparam int CCV_CH_RAU_RCU_MIG = 35;
// ooe -> rcu, 1/cycle
localparam int CCV_CH_OOE_RCU_MAP = 36;
// rcu -> pca, 1/cycle
localparam int CCV_CH_RCU_PCA_MIG = 37;
// pca -> rcu, 1/cycle
localparam int CCV_CH_PCA_RCU_MIG = 38;
// fet -> pca, 1/cycle
localparam int CCV_CH_FET_PCA_MIG = 39;
// pca -> fet, 1/cycle
localparam int CCV_CH_PCA_FET_MIG = 40;
// rau -> fet, 1/cycle
localparam int CCV_CH_RAU_FET_MIG = 41;
// pca -> rau, 1/cycle
localparam int CCV_CH_PCA_RAU_MIG_DONE = 42;
// rau -> pca, 1/cycle
localparam int CCV_CH_RAU_PCA_MIG = 43;
// miu -> rau, 1/cycle
localparam int CCV_CH_MIU_RAU_READY = 44;
// rau -> miu, 1/cycle
localparam int CCV_CH_RAU_MIU_CTA = 45;
// ooe -> syu, 1/cycle
localparam int CCV_CH_OOE_SYU_BAR = 46;
// syu -> ooe, 1/cycle
localparam int CCV_CH_SYU_OOE_REL = 47;
// syu -> fet, 1/cycle
localparam int CCV_CH_SYU_FET_REL = 48;
// syu -> rau, 1/cycle
localparam int CCV_CH_SYU_RAU_READY = 49;
// syu -> cru, 1/cycle
localparam int CCV_CH_SYU_CRU_WAIT = 50;
// rau -> syu, 1/cycle
localparam int CCV_CH_RAU_SYU_ALLOC = 51;
// ooe -> cru, 1/cycle
localparam int CCV_CH_OOE_CRU_FAULT = 52;
// dcu -> cru, 1/cycle
localparam int CCV_CH_DCU_CRU_ERR = 53;
// cru -> dcu, 1/cycle
localparam int CCV_CH_CRU_DCU_CFG = 54;
// dcu -> cru, 1/cycle
localparam int CCV_CH_DCU_CRU_CFG_RSP = 55;
// pca -> cru, 1/cycle
localparam int CCV_CH_PCA_CRU_ERR = 56;
// cru -> rau, 1/cycle
localparam int CCV_CH_CRU_RAU_CFG = 57;
// cru -> rau, 1/cycle
localparam int CCV_CH_CRU_RAU_GRID = 58;
// rau -> cru, 1/cycle
localparam int CCV_CH_RAU_CRU_GRID_EVT = 59;
// rau -> spm, 1/cycle
localparam int CCV_CH_RAU_SPM_ZERO = 60;
// spm -> rau, 1/cycle
localparam int CCV_CH_SPM_RAU_ZERO_DONE = 61;
// miu -> rau, 1/cycle
localparam int CCV_CH_MIU_RAU_DRAIN = 62;
// cru -> fet, 1/cycle
localparam int CCV_CH_CRU_FET_INVAL = 63;
// fet -> cru, 1/cycle
localparam int CCV_CH_FET_CRU_INVAL_DONE = 64;
// cru -> miu, 1/cycle
localparam int CCV_CH_CRU_MIU_INVAL = 65;
// miu -> cru, 1/cycle
localparam int CCV_CH_MIU_CRU_INVAL_DONE = 66;
// EXTERNAL -> exb, 1/cycle
localparam int CCV_CH_EXT_EXB_IN = 67;
// dcu -> miu, 4/cycle
localparam int CCV_CH_DCU_MIU_FILL_NTC = 68;
// dcu -> miu, 1/cycle
localparam int CCV_CH_DCU_MIU_CRED = 69;
// miu -> ooe, 4/cycle
localparam int CCV_CH_MIU_OOE_CMPL_HINT = 70;

// Payload structs, for channels whose every field has a
// decided width. A channel missing one generates no struct --
// see the list at the end of this file.

// LEAD fields are driven with valid, one cycle ahead of the
// rest of the payload (schema lead_fields).
typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;  // LEAD
  logic [ccv_params_pkg::CCV_W_TIER1_ID-1:0]     tier1_id;
  logic [ccv_params_pkg::CCV_W_VA-1:0]           pc;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    group_mask;
  logic [ccv_prov_pkg::CCV_P_W_FETCH_EPOCH-1:0]  fetch_epoch;
  logic [ccv_params_pkg::CCV_W_INSTR-1:0]        instr;
  logic [ccv_params_pkg::CCV_W_ILEN-1:0]         length;
  logic [ccv_prov_pkg::CCV_P_W_CKPT_ID-1:0]      checkpoint_id;
  logic                                          pred_taken;
  logic                                          fetch_fault;
  logic                                          final_exit;
  logic                                          all_waiting;
} ccv_fet_dec_instr_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_TIER1_ID-1:0]     tier1_id;
  logic [ccv_prov_pkg::CCV_W_DECQ_CREDIT-1:0]    credit_count;
  logic                                          released;
} ccv_ooe_fet_decq_credit_t;

// LEAD fields are driven with valid, one cycle ahead of the
// rest of the payload (schema lead_fields).
typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;  // LEAD
  logic [ccv_params_pkg::CCV_W_VA-1:0]           pc;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    group_mask;
  logic [ccv_prov_pkg::CCV_P_W_FETCH_EPOCH-1:0]  fetch_epoch;  // LEAD
  logic [ccv_prelim_pkg::CCV_L_W_CLASS-1:0]      uop_class;
  logic [ccv_prelim_pkg::CCV_P_W_SCHED_ATTR-1:0] sched_attr;
  logic [ccv_prelim_pkg::CCV_L_W_MEM_OP-1:0]     mem_op;
  logic [ccv_params_pkg::CCV_L_W_SPACE-1:0]      space;
  logic [ccv_params_pkg::CCV_L_W_ORDERING-1:0]   ordering;
  logic [ccv_prelim_pkg::CCV_L_W_OPCODE-1:0]     opcode;
  logic [2*ccv_params_pkg::CCV_W_ARCH_REG-1:0]   src_arch;
  logic [ccv_params_pkg::CCV_W_ARCH_REG-1:0]     src2_arch;
  logic [ccv_params_pkg::CCV_W_ARCH_REG-1:0]     dst_arch;
  logic [ccv_params_pkg::CCV_W_ARCH_PRED-1:0]    pred_guard;
  logic                                          pred_neg;
  logic [ccv_params_pkg::CCV_W_ARCH_PRED-1:0]    pred_dst;
  logic                                          pred_we;
  logic [3-1:0]                                  src_valid;
  logic [2-1:0]                                  pred_use;
  logic [3-1:0]                                  imm_kind;
  logic [ccv_prov_pkg::CCV_P_W_IMM-1:0]          imm;
  logic [ccv_params_pkg::CCV_W_ILEN-1:0]         ilen;
  logic [ccv_prov_pkg::CCV_P_W_CKPT_ID-1:0]      checkpoint_id;
  logic                                          pred_taken;
  logic                                          scale_en;
  logic [ccv_params_pkg::CCV_W_FAULT_CAUSE-1:0]  cause;
  logic [2**ccv_params_pkg::CCV_W_CHWIDTH-1:0]   fmt_rsv;
  logic [2-1:0]                                  fmt_opnd;
  logic                                          final_exit;
  logic                                          all_waiting;
  logic                                          slot_form;
  logic [4-1:0]                                  arg_slot;
  logic                                          local_form;
  logic [2-1:0]                                  xfer_size;
  logic                                          xfer_signed;
} ccv_dec_ooe_uop_t;

// LEAD fields are driven with valid, one cycle ahead of the
// rest of the payload (schema lead_fields).
typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_ROB_TAG-1:0]      rob_tag;
  logic [2-1:0]                                  done_row;
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    issue_mask;
  logic [2*ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0]   phys_src;
  logic [ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0]     phys_src2;
  logic [ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0]     phys_dst;
  logic [ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0]     phys_old_dst;
  logic                                          pred_neg;
  logic [ccv_prov_pkg::CCV_P_W_PHYS_PRED-1:0]    phys_pred_dst;
  logic [ccv_prov_pkg::CCV_P_W_PHYS_PRED-1:0]    phys_pred_old_dst;
  logic                                          pred_we;
  logic                                          merge_en;
  logic                                          cont;
  logic [ccv_params_pkg::CCV_SECTIONS-1:0]       footprint;
  logic [ccv_prelim_pkg::CCV_P_W_BYP_GROUP-1:0]  bypass_group;
  logic [3*ccv_params_pkg::CCV_W_PHYS_POS-1:0]   src_pos;
  logic [3*ccv_params_pkg::CCV_W_CHWIDTH-1:0]    src_width;
  logic [ccv_params_pkg::CCV_W_PHYS_POS-1:0]     dst_pos;
  logic [ccv_params_pkg::CCV_W_PHYS_POS-1:0]     old_dst_pos;
  logic [ccv_params_pkg::CCV_W_CHWIDTH-1:0]      dst_width;
  logic [ccv_prelim_pkg::CCV_L_W_OPCODE-1:0]     opcode;
  logic [ccv_prov_pkg::CCV_P_W_IMM-1:0]          imm;
  logic [ccv_params_pkg::CCV_W_CHWIDTH-1:0]      chwidth;
  logic [ccv_params_pkg::CCV_SECTIONS-1:0]       lead_sec_mask;  // LEAD
  logic [3-1:0]                                  lead_src_used;  // LEAD
  logic                                          lead_imm_used;  // LEAD
  logic                                          lead_merge_used;  // LEAD
  logic                                          lead_guard_used;  // LEAD
  logic [ccv_prov_pkg::CCV_P_W_PHYS_PRED-1:0]    lead_guard_pred;  // LEAD
  logic [ccv_prelim_pkg::CCV_L_W_OPCODE-1:0]     lead_opcode;  // LEAD
  logic [ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0]     lead_phys_dst;  // LEAD
  logic [ccv_params_pkg::CCV_W_PHYS_POS-1:0]     lead_dst_pos;  // LEAD
  logic [ccv_params_pkg::CCV_W_CHWIDTH-1:0]      lead_dst_width;  // LEAD
  logic [2-1:0]                                  lead_done_row;  // LEAD
  logic                                          lead_pred_we;  // LEAD
  logic [ccv_prov_pkg::CCV_P_W_PHYS_PRED-1:0]    lead_phys_pred_dst;  // LEAD
  logic                                          lead_cont;  // LEAD
  logic                                          lead_pred_neg;  // LEAD
  logic [ccv_prov_pkg::CCV_P_W_IMM-1:0]          lead_rpsrc;  // LEAD
  logic [2*ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0]   lead_phys_src;  // LEAD
  logic [ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0]     lead_phys_src2;  // LEAD
  logic [ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0]     lead_phys_old_dst;  // LEAD
  logic [ccv_params_pkg::CCV_W_PHYS_POS-1:0]     lead_old_dst_pos;  // LEAD
  logic [3*ccv_params_pkg::CCV_W_PHYS_POS-1:0]   lead_src_pos;  // LEAD
} ccv_ooe_rcu_issue_t;

// LEAD fields are driven with valid, one cycle ahead of the
// rest of the payload (schema lead_fields).
typedef struct packed {
  logic [ccv_params_pkg::CCV_SECTIONS*ccv_prelim_pkg::CCV_L_W_OPCODE-1:0] sec_opcode;
  logic [ccv_prelim_pkg::CCV_L_OPERANDS_PER_LANE*ccv_params_pkg::CCV_W_LANE_DATA-1:0] operand;
  logic [ccv_params_pkg::CCV_W_LANE_DATA-1:0]    merge_data;
  logic [ccv_params_pkg::CCV_SECTIONS-1:0]       section_en;  // LEAD
  logic [ccv_params_pkg::CCV_SECTIONS*ccv_params_pkg::CCV_W_PHYS_POS-1:0] sec_owner;
  logic [ccv_params_pkg::CCV_SECTIONS-1:0]       sec_pred_bit;  // LEAD
  logic [ccv_params_pkg::CCV_SECTIONS-1:0]       sec_pred_data;
  logic [ccv_params_pkg::CCV_SECTIONS*(ccv_prelim_pkg::CCV_L_OPERANDS_PER_LANE+1)*ccv_params_pkg::CCV_W_PHYS_POS-1:0] sec_opnd_pos;
  logic [ccv_params_pkg::CCV_SECTIONS*(ccv_prelim_pkg::CCV_L_OPERANDS_PER_LANE+1)*ccv_params_pkg::CCV_W_CHWIDTH-1:0] sec_opnd_width;
  logic [ccv_params_pkg::CCV_SECTIONS*ccv_params_pkg::CCV_W_PHYS_POS-1:0] sec_dst_pos;
  logic [ccv_params_pkg::CCV_SECTIONS*ccv_params_pkg::CCV_W_CHWIDTH-1:0] sec_dst_width;
  logic [ccv_params_pkg::CCV_SECTIONS*(ccv_prelim_pkg::CCV_L_OPERANDS_PER_LANE+1)*ccv_prov_pkg::CCV_P_W_LANE_BYP_SEL-1:0] operand_byp;
} ccv_rcu_lane_ops_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_LANE_DATA-1:0]    result;
  logic [ccv_params_pkg::CCV_SECTIONS-1:0]       sec_valid;
  logic [ccv_params_pkg::CCV_SECTIONS-1:0]       sec_pred_out;
  logic                                          sfu_valid;
  logic [ccv_params_pkg::CCV_W_LANE_DATA-1:0]    sfu_result;
} ccv_lane_rcu_res_t;

// LEAD fields are driven with valid, one cycle ahead of the
// rest of the payload (schema lead_fields).
typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_ROB_TAG-1:0]      rob_tag;
  logic [2-1:0]                                  done_row;
  logic                                          branch_taken;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    branch_mask;
  logic [32-1:0]                                 aux;
  logic                                          lead_br_taken;  // LEAD
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    lead_br_mask;  // LEAD
} ccv_rcu_ooe_done_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_ROB_TAG-1:0]      rob_tag;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    active_mask;
  logic [ccv_params_pkg::CCV_W_DATA-1:0]         base_per_lane;
  logic [ccv_params_pkg::CCV_W_DATA-1:0]         index_per_lane;
  logic [ccv_params_pkg::CCV_W_DATA-1:0]         store_data;
} ccv_rcu_miu_addr_t;

// LEAD fields are driven with valid, one cycle ahead of the
// rest of the payload (schema lead_fields).
typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_ROB_TAG-1:0]      rob_tag;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    active_mask;  // LEAD
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    pred_result;
  logic [ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0]     phys_dst;  // LEAD
  logic [ccv_params_pkg::CCV_W_PHYS_POS-1:0]     dst_pos;  // LEAD
  logic [ccv_params_pkg::CCV_W_CHWIDTH-1:0]      dst_width;  // LEAD
  logic [ccv_prov_pkg::CCV_P_W_PHYS_PRED-1:0]    phys_pred;  // LEAD
  logic                                          pred_we;  // LEAD
  logic [ccv_params_pkg::CCV_W_DATA-1:0]         load_data;
} ccv_miu_rcu_data_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_ROB_TAG-1:0]      rob_tag;
  logic [2-1:0]                                  done_row;
  logic [ccv_prov_pkg::CCV_P_W_RS_IDX-1:0]       rs_idx;
  logic [ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0]     phys_dst;
  logic [ccv_params_pkg::CCV_W_PHYS_POS-1:0]     dst_pos;
  logic [ccv_prov_pkg::CCV_P_W_PHYS_PRED-1:0]    phys_pred;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    issue_mask;
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_prov_pkg::CCV_P_W_CTA_SLOT-1:0]     cta_slot;
  logic [ccv_prelim_pkg::CCV_L_W_MEM_OP-1:0]     mem_op;
  logic [ccv_params_pkg::CCV_W_CHWIDTH-1:0]      chwidth;
  logic [ccv_params_pkg::CCV_MIU_PIPES-1:0]      pipes;
  logic [ccv_params_pkg::CCV_W_DISP-1:0]         disp;
  logic                                          scale_en;
  logic [ccv_params_pkg::CCV_L_W_SPACE-1:0]      space;
  logic [ccv_params_pkg::CCV_L_W_ORDERING-1:0]   ordering;
  logic                                          slot_form;
  logic [4-1:0]                                  arg_slot;
  logic                                          local_form;
  logic [2-1:0]                                  xfer_size;
  logic                                          xfer_signed;
} ccv_ooe_miu_memop_t;
// OVERLAY discard_tail: disp[0 +: CCV_P_W_ROB_IDX], valid only when mem_op == 0xF.
localparam int CCV_OOE_MIU_MEMOP_DISCARD_TAIL_LSB = 0;
localparam int CCV_OOE_MIU_MEMOP_DISCARD_TAIL_W = ccv_prov_pkg::CCV_P_W_ROB_IDX;
// OVERLAY spare: disp[15 +: 1], valid only when mem_op == 0xF.
localparam int CCV_OOE_MIU_MEMOP_SPARE_LSB = 15;
localparam int CCV_OOE_MIU_MEMOP_SPARE_W = 1;

// LEAD fields are driven with valid, one cycle ahead of the
// rest of the payload (schema lead_fields).
typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_ROB_TAG-1:0]      rob_tag;
  logic [2-1:0]                                  done_row;
  logic [ccv_prov_pkg::CCV_P_W_RS_IDX-1:0]       rs_idx;
  logic [ccv_params_pkg::CCV_W_STATUS-1:0]       status;
  logic [ccv_params_pkg::CCV_W_FAULT_CAUSE-1:0]  cause;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    lane_mask;
  logic [ccv_params_pkg::CCV_W_VA-1:0]           address;
  logic                                          mlc_miss;
  logic                                          more;
  logic                                          lead_fault;  // LEAD
} ccv_miu_ooe_cmpl_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_ROB_TAG-1:0]      rob_tag;
  logic                                          commit_or_discard;
} ccv_ooe_miu_retire_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_TIER1_ID-1:0]     tier1_id;
  logic [ccv_prov_pkg::CCV_P_W_CKPT_ID-1:0]      checkpoint_id;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    taken_mask;
  logic [ccv_params_pkg::CCV_W_VA-1:0]           target_pc;
  logic [ccv_prov_pkg::CCV_P_W_FETCH_EPOCH-1:0]  fetch_epoch;
  logic                                          epoch_only;
  logic                                          rewind;
  logic                                          rewind_held;
  logic                                          held_long;
  logic                                          own_pc;
  logic                                          stay;
} ccv_ooe_fet_redirect_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_TIER1_WARPS*ccv_prov_pkg::CCV_P_BR_CKPTS-1:0] free_mask;
} ccv_ooe_fet_ckpt_free_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_TIER1_ID-1:0]     tier1_id;
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_prov_pkg::CCV_P_W_CKPT_ID-1:0]      checkpoint_id;
  logic [ccv_params_pkg::CCV_W_PC_WINDOW-1:0]    target;
} ccv_fet_ooe_ptgt_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_MIU_SPM-1:0]  req_id;
  logic [ccv_params_pkg::CCV_SPM_BANKS*ccv_params_pkg::CCV_W_SPM_WORD-1:0] bank_addr;
  logic [ccv_params_pkg::CCV_W_DATA-1:0]         write_data;
  logic [ccv_params_pkg::CCV_W_DATA/8-1:0]       byte_mask;
  logic [ccv_prelim_pkg::CCV_L_W_SPM_OP-1:0]     spm_op;
} ccv_miu_spm_req_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_MIU_SPM-1:0]  req_id;
  logic [ccv_params_pkg::CCV_W_DATA-1:0]         read_data;
  logic [ccv_params_pkg::CCV_W_CONFLICT_SER-1:0] conflict_serialization;
} ccv_spm_miu_rsp_t;

// LEAD fields are driven with valid, one cycle ahead of the
// rest of the payload (schema lead_fields).
typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU-1:0]  req_id;
  logic [ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU-1:0]  req_id_k1;
  logic [ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU-1:0]  req_id_k2;
  logic [ccv_prov_pkg::CCV_P_W_PA-1:0]           phys_addr;
  logic [ccv_params_pkg::CCV_W_ACCESS_SIZE-1:0]  size;
  logic [ccv_prelim_pkg::CCV_L_W_COH_OP-1:0]     coh_op;
  logic                                          exclusive_req;
  logic [ccv_params_pkg::CCV_W_DATA-1:0]         write_data;
  logic [ccv_params_pkg::CCV_W_DATA/8-1:0]       byte_mask;
  logic [ccv_prov_pkg::CCV_W_DCU_SET-1:0]        lead_set_index;  // LEAD
  logic [ccv_prov_pkg::CCV_W_DCU_SET-1:0]        lead_set_index_k1;  // LEAD
  logic [ccv_prov_pkg::CCV_W_DCU_SET-1:0]        lead_set_index_k2;  // LEAD
  logic [ccv_prov_pkg::CCV_W_DCU_SET-1:0]        lead_set_index_k3;  // LEAD
  logic [ccv_prov_pkg::CCV_W_DCU_SET-1:0]        lead_set_index_k4;  // LEAD
  logic [ccv_prov_pkg::CCV_W_DCU_SET-1:0]        lead_set_index_k5;  // LEAD
  logic [ccv_prov_pkg::CCV_W_DCU_SET-1:0]        lead_set_index_k6;  // LEAD
  logic [ccv_prov_pkg::CCV_W_DCU_SET-1:0]        lead_set_index_k7;  // LEAD
  logic [ccv_prov_pkg::CCV_W_DCU_SET-1:0]        lead_set_index_k8;  // LEAD
  logic                                          drop;
  logic                                          drop_k1;
  logic                                          drop_k2;
  logic [ccv_prov_pkg::CCV_W_PA_FOLD-1:0]        pa_fold;
  logic [ccv_prov_pkg::CCV_W_PA_FOLD-1:0]        pa_fold_k1;
  logic [ccv_prov_pkg::CCV_W_PA_FOLD-1:0]        pa_fold_k2;
  logic                                          arm;
  logic [1-1:0]                                  valid_k1;  // LEAD
  logic [1-1:0]                                  valid_k2;  // LEAD
  logic [1-1:0]                                  valid_k3;  // LEAD
  logic [1-1:0]                                  valid_k4;  // LEAD
  logic [1-1:0]                                  valid_k5;  // LEAD
  logic [1-1:0]                                  valid_k6;  // LEAD
  logic [1-1:0]                                  valid_k7;  // LEAD
  logic [1-1:0]                                  valid_k8;  // LEAD
} ccv_miu_dcu_req_t;
// OVERLAY arm_warp: write_data[0 +: CCV_W_WARP_ID], valid only when arm == 1.
localparam int CCV_MIU_DCU_REQ_ARM_WARP_LSB = 0;
localparam int CCV_MIU_DCU_REQ_ARM_WARP_W = ccv_params_pkg::CCV_W_WARP_ID;

// LEAD fields are driven with valid, one cycle ahead of the
// rest of the payload (schema lead_fields).
typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU-1:0]  req_id;
  logic [ccv_params_pkg::CCV_W_DATA-1:0]         read_data;
  logic                                          hit;
  logic                                          ownership_granted;
  logic                                          mlc_miss;
  logic [ccv_params_pkg::CCV_DCU_ECC_CHECK_W-1:0] check_bits;
  logic [ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU-1:0]  lead_req_id;  // LEAD
} ccv_dcu_miu_rsp_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_DCU_MLC-1:0]  req_id;
  logic [ccv_prov_pkg::CCV_P_W_PA-1:0]           phys_addr;
  logic [ccv_prelim_pkg::CCV_L_W_COH_OP-1:0]     coh_op;
  logic [ccv_params_pkg::CCV_W_CORE_ID-1:0]      core_id;
  logic [8*ccv_prov_pkg::CCV_P_LINE_BYTES-1:0]   writeback_data;
} ccv_dcu_mlc_req_t;

// LEAD fields are driven with valid, one cycle ahead of the
// rest of the payload (schema lead_fields).
typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_DCU_MLC-1:0]  req_id;
  logic [ccv_prov_pkg::CCV_P_W_REQ_DCU_MLC-1:0]  req_id_k1;
  logic [ccv_prov_pkg::CCV_P_W_REQ_DCU_MLC-1:0]  req_id_k2;
  logic [8*ccv_prov_pkg::CCV_P_LINE_BYTES-1:0]   line_data;
  logic                                          ownership;
  logic                                          miss;
  logic [1-1:0]                                  valid_k1;  // LEAD
  logic [1-1:0]                                  valid_k2;  // LEAD
} ccv_mlc_dcu_rsp_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_MLC_PROBE-1:0] req_id;
  logic [ccv_prov_pkg::CCV_P_W_PA-1:0]           phys_addr;
  logic                                          invalidate_or_downgrade;
} ccv_mlc_dcu_probe_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_MLC_PROBE-1:0] req_id;
  logic                                          ack;
  logic [8*ccv_prov_pkg::CCV_P_LINE_BYTES-1:0]   dirty_data;
} ccv_dcu_mlc_probe_ack_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_FET_MLC-1:0]  req_id;
  logic [ccv_prov_pkg::CCV_P_W_PA-1:0]           phys_addr;
} ccv_fet_mlc_ifill_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_FET_MLC-1:0]  req_id;
  logic [8*ccv_prov_pkg::CCV_P_LINE_BYTES-1:0]   line_data;
} ccv_mlc_fet_ifill_rsp_t;

typedef struct packed {
  logic [ccv_prelim_pkg::CCV_L_W_ITLB_ENTRY-1:0] itlb_refill;
} ccv_miu_fet_itlb_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_VA-ccv_params_pkg::CCV_L_PAGE_SHIFT-1:0] virtual_page;
  logic [ccv_params_pkg::CCV_W_ASID-1:0]         asid;
} ccv_fet_miu_itlb_req_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_MLC_EXB-1:0]  req_id;
  logic [ccv_prov_pkg::CCV_P_W_PA-1:0]           phys_addr;
  logic [ccv_params_pkg::CCV_W_ACCESS_SIZE-1:0]  size;
  logic [ccv_prelim_pkg::CCV_L_W_COH_OP-1:0]     coh_op;
  logic [ccv_prelim_pkg::CCV_L_W_OWNERSHIP-1:0]  ownership_class;
  logic [ccv_params_pkg::CCV_W_CORE_ID-1:0]      core_id;
  logic [8*ccv_prov_pkg::CCV_P_LINE_BYTES-1:0]   writeback_data;
} ccv_mlc_exb_req_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_MLC_EXB-1:0]  req_id;
  logic [ccv_prelim_pkg::CCV_L_W_PROBE_TYPE-1:0] probe_type;
  logic [ccv_prov_pkg::CCV_P_W_PA-1:0]           phys_addr;
  logic [8*ccv_prov_pkg::CCV_P_LINE_BYTES-1:0]   line_data;
  logic                                          ownership_grant;
  logic                                          miss;
} ccv_exb_mlc_rsp_t;

typedef struct packed {
  logic [ccv_prelim_pkg::CCV_L_W_TL_OUT-1:0]     tl_out;
} ccv_exb_ext_out_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_TIER1_ID-1:0]     tier1_id;
  logic [ccv_params_pkg::CCV_W_VA-1:0]           start_pc;
  logic [2*(ccv_params_pkg::CCV_ADDR_BITS-ccv_params_pkg::CCV_L_PAGE_SHIFT)-1:0] code_bounds;
  logic [ccv_params_pkg::CCV_W_ASID-1:0]         asid;
  logic [ccv_prov_pkg::CCV_P_W_CTA_SLOT-1:0]     cta_slot;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    live_mask;
} ccv_rau_fet_launch_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_TIER1_ID-1:0]     tier1_id;
  logic [2-1:0]                                  alloc_op;
  logic [ccv_params_pkg::CCV_W_CTAID-1:0]        ctaid;
  logic [ccv_params_pkg::CCV_W_WARP_IN_CTA-1:0]  warp_in_cta;
  logic [ccv_params_pkg::CCV_L_W_BAR_COUNT-1:0]  barrier_count;
  logic [ccv_prov_pkg::CCV_P_W_CTA_SLOT-1:0]     cta_slot;
} ccv_rau_ooe_alloc_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic                                          fault_taken;
  logic                                          stalled;
  logic                                          mlc_miss_seen;
  logic [ccv_params_pkg::CCV_W_RETIRED_CNT-1:0]  retired_since_restore;
  logic                                          exited;
  logic [ccv_prov_pkg::CCV_P_W_RAU_MO-1:0]       memops_out;
  logic                                          waiting;
} ccv_ooe_rau_status_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic                                          squash_to_retirement;
} ccv_rau_ooe_demote_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_VA-1:0]           resume_pc;
  logic                                          arch_state_ready;
  logic                                          refused;
  logic                                          pc_kept;
} ccv_ooe_rau_drained_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic                                          direction;
} ccv_rau_rcu_mig_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic                                          direction;
  logic [ccv_params_pkg::CCV_GPRS*ccv_prov_pkg::CCV_P_W_PHYS_REG-1:0] gpr_map;
  logic [ccv_params_pkg::CCV_GPRS*ccv_params_pkg::CCV_W_PHYS_POS-1:0] gpr_pos;
  logic [ccv_params_pkg::CCV_GPRS*ccv_params_pkg::CCV_W_CHWIDTH-1:0] gpr_width;
  logic [ccv_params_pkg::CCV_PREDS*ccv_prov_pkg::CCV_P_W_PHYS_PRED-1:0] pred_map;
} ccv_ooe_rcu_map_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_MIG_ROW-1:0]      mig_row;
  logic [ccv_params_pkg::CCV_W_DATA-1:0]         row_data;
} ccv_rcu_pca_mig_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_MIG_ROW-1:0]      mig_row;
  logic [ccv_params_pkg::CCV_W_DATA-1:0]         row_data;
} ccv_pca_rcu_mig_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_FET_MIG_BEAT_IDX-1:0] mig_beat_idx;
  logic [ccv_params_pkg::CCV_W_MIG_BEAT-1:0]     mig_beat;
} ccv_fet_pca_mig_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_FET_MIG_BEAT_IDX-1:0] mig_beat_idx;
  logic [ccv_params_pkg::CCV_W_MIG_BEAT-1:0]     mig_beat;
} ccv_pca_fet_mig_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_TIER1_ID-1:0]     tier1_id;
  logic                                          direction;
  logic [ccv_params_pkg::CCV_W_ASID-1:0]         asid;
  logic [2*(ccv_params_pkg::CCV_ADDR_BITS-ccv_params_pkg::CCV_L_PAGE_SHIFT)-1:0] code_bounds;
} ccv_rau_fet_mig_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic                                          direction;
  logic                                          ue;
} ccv_pca_rau_mig_done_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic                                          direction;
  logic [ccv_params_pkg::CCV_W_PCA_PLACE-1:0]    pca_place;
} ccv_rau_pca_mig_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
} ccv_miu_rau_ready_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_CTA_SLOT-1:0]     cta_slot;
  logic [ccv_params_pkg::CCV_W_SPM_ADDR-1:0]     spm_base;
  logic [ccv_params_pkg::CCV_W_SPM_ADDR-1:0]     spm_limit;
  logic [ccv_params_pkg::CCV_W_VA-1:0]           launch_block_addr;
  logic [ccv_params_pkg::CCV_W_VA-1:0]           const_base;
  logic [ccv_params_pkg::CCV_W_VA-1:0]           const_limit;
  logic [ccv_params_pkg::CCV_W_VA - 16-1:0]      local_base;
} ccv_rau_miu_cta_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_prov_pkg::CCV_P_W_CTA_SLOT-1:0]     cta_slot;
  logic [ccv_params_pkg::CCV_W_BAR_ID-1:0]       barrier_id;
  logic [3-1:0]                                  bar_kind;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    issue_mask;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    guard_mask;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    phase_mask;
  logic                                          held;
} ccv_ooe_syu_bar_t;
// OVERLAY wait_count: phase_mask[0 +: CCV_W_WAIT_COUNT], valid only when bar_kind == 4.
localparam int CCV_OOE_SYU_BAR_WAIT_COUNT_LSB = 0;
localparam int CCV_OOE_SYU_BAR_WAIT_COUNT_W = ccv_params_pkg::CCV_W_WAIT_COUNT;
// OVERLAY mwait_bound: phase_mask[0 +: CCV_W_WAIT_COUNT], valid only when bar_kind == 5.
localparam int CCV_OOE_SYU_BAR_MWAIT_BOUND_LSB = 0;
localparam int CCV_OOE_SYU_BAR_MWAIT_BOUND_W = ccv_params_pkg::CCV_W_WAIT_COUNT;
// OVERLAY init_count: phase_mask[0 +: CCV_W_BAR_INIT_COUNT], valid only when bar_kind == 7.
localparam int CCV_OOE_SYU_BAR_INIT_COUNT_LSB = 0;
localparam int CCV_OOE_SYU_BAR_INIT_COUNT_W = ccv_params_pkg::CCV_W_BAR_INIT_COUNT;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
} ccv_syu_ooe_rel_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    lane_mask;
} ccv_syu_fet_rel_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
} ccv_syu_rau_ready_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_WAIT_COUNT-1:0]   wait_count;
} ccv_syu_cru_wait_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_CTA_SLOT-1:0]     cta_slot;
  logic [ccv_params_pkg::CCV_W_BAR_ENTRY-1:0]    barrier_base;
  logic [ccv_params_pkg::CCV_L_W_BAR_COUNT-1:0]  barrier_count;
  logic [2-1:0]                                  syu_alloc_op;
  logic [ccv_params_pkg::CCV_WARP_CONTEXTS-1:0]  warp_mask;
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
  logic [ccv_params_pkg::CCV_W_LANE_IDX-1:0]     last_lanes;
} ccv_rau_syu_alloc_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_FAULT_CAUSE-1:0]  cause;
  logic [ccv_params_pkg::CCV_W_VA-1:0]           pc;
  logic [ccv_params_pkg::CCV_W_LANE_MASK-1:0]    lane_mask;
  logic [ccv_params_pkg::CCV_W_VA-1:0]           address;
  logic [ccv_prov_pkg::CCV_P_W_CTA_SLOT-1:0]     cta_slot;
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
} ccv_ooe_cru_fault_t;

typedef struct packed {
  logic                                          ue;
  logic                                          ce_alert;
} ccv_dcu_cru_err_t;

typedef struct packed {
  logic                                          cfg_op;
  logic [6-1:0]                                  cfg_addr;
  logic [32-1:0]                                 cfg_wdata;
} ccv_cru_dcu_cfg_t;

typedef struct packed {
  logic [32-1:0]                                 cfg_rdata;
} ccv_dcu_cru_cfg_rsp_t;

typedef struct packed {
  logic                                          ue;
  logic                                          ce_alert;
  logic [ccv_params_pkg::CCV_W_WARP_ID-1:0]      warp_id;
} ccv_pca_cru_err_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_W_DEMOTION_THRESHOLD-1:0] demotion_threshold;
  logic [ccv_params_pkg::CCV_W_RETIRED_CNT-1:0]  progress_threshold;
  logic                                          launch_enable;
  logic                                          kill_req;
  logic [ccv_prelim_pkg::CCV_L_W_GRID_SEL-1:0]   kill_grid;
  logic [ccv_params_pkg::CCV_W_ASID-1:0]         asid;
} ccv_cru_rau_cfg_t;

typedef struct packed {
  logic [4-1:0]                                  grid_beat_idx;
  logic                                          grid_beat_last;
  logic [64-1:0]                                 grid_beat_data;
} ccv_cru_rau_grid_t;

typedef struct packed {
  logic [2-1:0]                                  grid_evt;
  logic [ccv_prelim_pkg::CCV_L_W_GRID_SEL-1:0]   grid_tag;
  logic [3-1:0]                                  grid_cause;
} ccv_rau_cru_grid_evt_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_SPM_ADDR-1:0]     spm_base;
  logic [ccv_params_pkg::CCV_W_SPM_ADDR-1:0]     spm_limit;
} ccv_rau_spm_zero_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_W_SPM_ADDR-1:0]     spm_base;
} ccv_spm_rau_zero_done_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_MAX_CTA-1:0]        drained_slots;
} ccv_miu_rau_drain_t;

typedef struct packed {
  logic                                          inval_req;
} ccv_cru_fet_inval_t;

typedef struct packed {
  logic                                          inval_done;
} ccv_fet_cru_inval_done_t;

typedef struct packed {
  logic                                          inval_req;
} ccv_cru_miu_inval_t;

typedef struct packed {
  logic                                          inval_done;
} ccv_miu_cru_inval_done_t;

typedef struct packed {
  logic [ccv_prelim_pkg::CCV_L_W_TL_IN-1:0]      tl_in;
} ccv_ext_exb_in_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU-1:0]  req_id;
} ccv_dcu_miu_fill_ntc_t;

typedef struct packed {
  logic [ccv_params_pkg::CCV_DCU_BANKS-1:0]      ent_ret;
  logic [ccv_params_pkg::CCV_DCU_BANKS-1:0]      std_ret;
} ccv_dcu_miu_cred_t;

typedef struct packed {
  logic [ccv_prov_pkg::CCV_P_W_RS_IDX-1:0]       rs_idx;
  logic [ccv_prov_pkg::CCV_P_W_ROB_TAG-1:0]      rob_tag;
  logic                                          no_hit;
  logic                                          safe;
} ccv_miu_ooe_cmpl_hint_t;

// Ports per block, derived from the channel list.
localparam int CCV_PORTS_CRU = 13;  // 8 in, 5 out
localparam int CCV_PORTS_DCU = 11;  // 4 in, 7 out
localparam int CCV_PORTS_DEC = 2;  // 1 in, 1 out
localparam int CCV_PORTS_EXB = 4;  // 2 in, 2 out
localparam int CCV_PORTS_FET = 16;  // 10 in, 6 out
localparam int CCV_PORTS_LANE = 2;  // 1 in, 1 out
localparam int CCV_PORTS_MIU = 19;  // 10 in, 9 out
localparam int CCV_PORTS_MLC = 8;  // 4 in, 4 out
localparam int CCV_PORTS_OOE = 19;  // 8 in, 11 out
localparam int CCV_PORTS_PCA = 7;  // 3 in, 4 out
localparam int CCV_PORTS_RAU = 19;  // 9 in, 10 out
localparam int CCV_PORTS_RCU = 10;  // 6 in, 4 out
localparam int CCV_PORTS_SPM = 4;  // 2 in, 2 out
localparam int CCV_PORTS_SYU = 6;  // 2 in, 4 out

/* verilator lint_on UNUSEDPARAM */

`endif // CCV_INTERFACES_SVH
