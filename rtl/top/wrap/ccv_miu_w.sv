// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// HARDENING WRAPPER ccv_miu_w: ccv_miu and the sequential repeaters of its
// channel ends -- the physical hierarchy (docs/physical.md, "Wrappers
// and links"). Nothing but instances and nets, like the top. Each end's
// repeater holds the block's boundary flop (BOUNDARY 1) and its link's
// stages; a no-flop end (params/links.json no_flop) whose link has no
// stages here is connected straight through.
// Each end's stages are a parameter the top sets from params/links.json;
// at 0 a no-flop end is wired straight through, with no repeater.
`include "ccv_interfaces.svh"

module ccv_miu_w #(
  parameter int RPT_RCU_MIU_ADDR = 0,
  parameter int RPT_MIU_RCU_DATA = 0,
  parameter int RPT_OOE_MIU_MEMOP = 0,
  parameter int RPT_MIU_OOE_CMPL = 0,
  parameter int RPT_OOE_MIU_RETIRE = 0,
  parameter int RPT_MIU_SPM_REQ = 0,
  parameter int RPT_SPM_MIU_RSP = 0,
  parameter int RPT_MIU_DCU_REQ = 0,
  parameter int RPT_DCU_MIU_RSP = 0,
  parameter int RPT_MIU_FET_ITLB = 0,
  parameter int RPT_FET_MIU_ITLB_REQ = 0,
  parameter int RPT_MIU_RAU_READY = 0,
  parameter int RPT_RAU_MIU_CTA = 0,
  parameter int RPT_MIU_RAU_DRAIN = 0,
  parameter int RPT_CRU_MIU_INVAL = 0,
  parameter int RPT_MIU_CRU_INVAL_DONE = 0,
  parameter int RPT_DCU_MIU_FILL_NTC = 0,
  parameter int RPT_DCU_MIU_CRED = 0,
  parameter int RPT_MIU_OOE_CMPL_HINT = 0
) (
  `include "ccv_miu_ports.svh"
);

  // Between the block and its repeaters: b_<port>, one net per port.
  logic b_rcu_miu_addr_s0_valid;
  ccv_rcu_miu_addr_t b_rcu_miu_addr_s0_payload;
  logic b_rcu_miu_addr_s0_credit;
  logic b_rcu_miu_addr_s0_stall;
  logic b_rcu_miu_addr_s1_valid;
  ccv_rcu_miu_addr_t b_rcu_miu_addr_s1_payload;
  logic b_rcu_miu_addr_s1_credit;
  logic b_rcu_miu_addr_s1_stall;
  logic b_rcu_miu_addr_s2_valid;
  ccv_rcu_miu_addr_t b_rcu_miu_addr_s2_payload;
  logic b_rcu_miu_addr_s2_credit;
  logic b_rcu_miu_addr_s2_stall;
  logic b_rcu_miu_addr_s3_valid;
  ccv_rcu_miu_addr_t b_rcu_miu_addr_s3_payload;
  logic b_rcu_miu_addr_s3_credit;
  logic b_rcu_miu_addr_s3_stall;
  logic b_rcu_miu_addr_wake;
  logic b_miu_rcu_data_s0_valid;
  ccv_miu_rcu_data_t b_miu_rcu_data_s0_payload;
  logic b_miu_rcu_data_s0_credit;
  logic b_miu_rcu_data_s0_stall;
  logic b_miu_rcu_data_s1_valid;
  ccv_miu_rcu_data_t b_miu_rcu_data_s1_payload;
  logic b_miu_rcu_data_s1_credit;
  logic b_miu_rcu_data_s1_stall;
  logic b_miu_rcu_data_s2_valid;
  ccv_miu_rcu_data_t b_miu_rcu_data_s2_payload;
  logic b_miu_rcu_data_s2_credit;
  logic b_miu_rcu_data_s2_stall;
  logic b_miu_rcu_data_s3_valid;
  ccv_miu_rcu_data_t b_miu_rcu_data_s3_payload;
  logic b_miu_rcu_data_s3_credit;
  logic b_miu_rcu_data_s3_stall;
  logic b_miu_rcu_data_wake;
  logic b_ooe_miu_memop_s0_valid;
  ccv_ooe_miu_memop_t b_ooe_miu_memop_s0_payload;
  logic b_ooe_miu_memop_s0_credit;
  logic b_ooe_miu_memop_s0_stall;
  logic b_ooe_miu_memop_s1_valid;
  ccv_ooe_miu_memop_t b_ooe_miu_memop_s1_payload;
  logic b_ooe_miu_memop_s1_credit;
  logic b_ooe_miu_memop_s1_stall;
  logic b_ooe_miu_memop_s2_valid;
  ccv_ooe_miu_memop_t b_ooe_miu_memop_s2_payload;
  logic b_ooe_miu_memop_s2_credit;
  logic b_ooe_miu_memop_s2_stall;
  logic b_ooe_miu_memop_s3_valid;
  ccv_ooe_miu_memop_t b_ooe_miu_memop_s3_payload;
  logic b_ooe_miu_memop_s3_credit;
  logic b_ooe_miu_memop_s3_stall;
  logic b_ooe_miu_memop_wake;
  logic b_miu_ooe_cmpl_s0_valid;
  ccv_miu_ooe_cmpl_t b_miu_ooe_cmpl_s0_payload;
  logic b_miu_ooe_cmpl_s0_credit;
  logic b_miu_ooe_cmpl_s0_stall;
  logic b_miu_ooe_cmpl_s1_valid;
  ccv_miu_ooe_cmpl_t b_miu_ooe_cmpl_s1_payload;
  logic b_miu_ooe_cmpl_s1_credit;
  logic b_miu_ooe_cmpl_s1_stall;
  logic b_miu_ooe_cmpl_s2_valid;
  ccv_miu_ooe_cmpl_t b_miu_ooe_cmpl_s2_payload;
  logic b_miu_ooe_cmpl_s2_credit;
  logic b_miu_ooe_cmpl_s2_stall;
  logic b_miu_ooe_cmpl_s3_valid;
  ccv_miu_ooe_cmpl_t b_miu_ooe_cmpl_s3_payload;
  logic b_miu_ooe_cmpl_s3_credit;
  logic b_miu_ooe_cmpl_s3_stall;
  logic b_miu_ooe_cmpl_wake;
  logic b_ooe_miu_retire_s0_valid;
  ccv_ooe_miu_retire_t b_ooe_miu_retire_s0_payload;
  logic b_ooe_miu_retire_s0_credit;
  logic b_ooe_miu_retire_s0_stall;
  logic b_ooe_miu_retire_s1_valid;
  ccv_ooe_miu_retire_t b_ooe_miu_retire_s1_payload;
  logic b_ooe_miu_retire_s1_credit;
  logic b_ooe_miu_retire_s1_stall;
  logic b_ooe_miu_retire_s2_valid;
  ccv_ooe_miu_retire_t b_ooe_miu_retire_s2_payload;
  logic b_ooe_miu_retire_s2_credit;
  logic b_ooe_miu_retire_s2_stall;
  logic b_ooe_miu_retire_s3_valid;
  ccv_ooe_miu_retire_t b_ooe_miu_retire_s3_payload;
  logic b_ooe_miu_retire_s3_credit;
  logic b_ooe_miu_retire_s3_stall;
  logic b_ooe_miu_retire_wake;
  logic b_miu_spm_req_s0_valid;
  ccv_miu_spm_req_t b_miu_spm_req_s0_payload;
  logic b_miu_spm_req_s0_credit;
  logic b_miu_spm_req_s0_stall;
  logic b_miu_spm_req_s1_valid;
  ccv_miu_spm_req_t b_miu_spm_req_s1_payload;
  logic b_miu_spm_req_s1_credit;
  logic b_miu_spm_req_s1_stall;
  logic b_miu_spm_req_s2_valid;
  ccv_miu_spm_req_t b_miu_spm_req_s2_payload;
  logic b_miu_spm_req_s2_credit;
  logic b_miu_spm_req_s2_stall;
  logic b_miu_spm_req_s3_valid;
  ccv_miu_spm_req_t b_miu_spm_req_s3_payload;
  logic b_miu_spm_req_s3_credit;
  logic b_miu_spm_req_s3_stall;
  logic b_miu_spm_req_wake;
  logic b_spm_miu_rsp_s0_valid;
  ccv_spm_miu_rsp_t b_spm_miu_rsp_s0_payload;
  logic b_spm_miu_rsp_s0_credit;
  logic b_spm_miu_rsp_s0_stall;
  logic b_spm_miu_rsp_s1_valid;
  ccv_spm_miu_rsp_t b_spm_miu_rsp_s1_payload;
  logic b_spm_miu_rsp_s1_credit;
  logic b_spm_miu_rsp_s1_stall;
  logic b_spm_miu_rsp_s2_valid;
  ccv_spm_miu_rsp_t b_spm_miu_rsp_s2_payload;
  logic b_spm_miu_rsp_s2_credit;
  logic b_spm_miu_rsp_s2_stall;
  logic b_spm_miu_rsp_s3_valid;
  ccv_spm_miu_rsp_t b_spm_miu_rsp_s3_payload;
  logic b_spm_miu_rsp_s3_credit;
  logic b_spm_miu_rsp_s3_stall;
  logic b_spm_miu_rsp_wake;
  logic b_miu_dcu_req_s0_valid;
  ccv_miu_dcu_req_t b_miu_dcu_req_s0_payload;
  logic b_miu_dcu_req_s0_credit;
  logic b_miu_dcu_req_s0_stall;
  logic b_miu_dcu_req_s1_valid;
  ccv_miu_dcu_req_t b_miu_dcu_req_s1_payload;
  logic b_miu_dcu_req_s1_credit;
  logic b_miu_dcu_req_s1_stall;
  logic b_miu_dcu_req_s2_valid;
  ccv_miu_dcu_req_t b_miu_dcu_req_s2_payload;
  logic b_miu_dcu_req_s2_credit;
  logic b_miu_dcu_req_s2_stall;
  logic b_miu_dcu_req_s3_valid;
  ccv_miu_dcu_req_t b_miu_dcu_req_s3_payload;
  logic b_miu_dcu_req_s3_credit;
  logic b_miu_dcu_req_s3_stall;
  logic b_miu_dcu_req_wake;
  logic b_dcu_miu_rsp_s0_valid;
  ccv_dcu_miu_rsp_t b_dcu_miu_rsp_s0_payload;
  logic b_dcu_miu_rsp_s0_credit;
  logic b_dcu_miu_rsp_s0_stall;
  logic b_dcu_miu_rsp_s1_valid;
  ccv_dcu_miu_rsp_t b_dcu_miu_rsp_s1_payload;
  logic b_dcu_miu_rsp_s1_credit;
  logic b_dcu_miu_rsp_s1_stall;
  logic b_dcu_miu_rsp_s2_valid;
  ccv_dcu_miu_rsp_t b_dcu_miu_rsp_s2_payload;
  logic b_dcu_miu_rsp_s2_credit;
  logic b_dcu_miu_rsp_s2_stall;
  logic b_dcu_miu_rsp_s3_valid;
  ccv_dcu_miu_rsp_t b_dcu_miu_rsp_s3_payload;
  logic b_dcu_miu_rsp_s3_credit;
  logic b_dcu_miu_rsp_s3_stall;
  logic b_dcu_miu_rsp_wake;
  logic b_miu_fet_itlb_valid;
  ccv_miu_fet_itlb_t b_miu_fet_itlb_payload;
  logic b_miu_fet_itlb_credit;
  logic b_miu_fet_itlb_stall;
  logic b_miu_fet_itlb_wake;
  logic b_fet_miu_itlb_req_valid;
  ccv_fet_miu_itlb_req_t b_fet_miu_itlb_req_payload;
  logic b_fet_miu_itlb_req_credit;
  logic b_fet_miu_itlb_req_stall;
  logic b_fet_miu_itlb_req_wake;
  logic b_miu_rau_ready_valid;
  ccv_miu_rau_ready_t b_miu_rau_ready_payload;
  logic b_miu_rau_ready_credit;
  logic b_miu_rau_ready_stall;
  logic b_miu_rau_ready_wake;
  logic b_rau_miu_cta_valid;
  ccv_rau_miu_cta_t b_rau_miu_cta_payload;
  logic b_rau_miu_cta_credit;
  logic b_rau_miu_cta_stall;
  logic b_rau_miu_cta_wake;
  logic b_miu_rau_drain_valid;
  ccv_miu_rau_drain_t b_miu_rau_drain_payload;
  logic b_miu_rau_drain_credit;
  logic b_miu_rau_drain_stall;
  logic b_miu_rau_drain_wake;
  logic b_cru_miu_inval_valid;
  ccv_cru_miu_inval_t b_cru_miu_inval_payload;
  logic b_cru_miu_inval_credit;
  logic b_cru_miu_inval_stall;
  logic b_cru_miu_inval_wake;
  logic b_miu_cru_inval_done_valid;
  ccv_miu_cru_inval_done_t b_miu_cru_inval_done_payload;
  logic b_miu_cru_inval_done_credit;
  logic b_miu_cru_inval_done_stall;
  logic b_miu_cru_inval_done_wake;
  logic b_dcu_miu_fill_ntc_s0_valid;
  ccv_dcu_miu_fill_ntc_t b_dcu_miu_fill_ntc_s0_payload;
  logic b_dcu_miu_fill_ntc_s0_credit;
  logic b_dcu_miu_fill_ntc_s0_stall;
  logic b_dcu_miu_fill_ntc_s1_valid;
  ccv_dcu_miu_fill_ntc_t b_dcu_miu_fill_ntc_s1_payload;
  logic b_dcu_miu_fill_ntc_s1_credit;
  logic b_dcu_miu_fill_ntc_s1_stall;
  logic b_dcu_miu_fill_ntc_s2_valid;
  ccv_dcu_miu_fill_ntc_t b_dcu_miu_fill_ntc_s2_payload;
  logic b_dcu_miu_fill_ntc_s2_credit;
  logic b_dcu_miu_fill_ntc_s2_stall;
  logic b_dcu_miu_fill_ntc_s3_valid;
  ccv_dcu_miu_fill_ntc_t b_dcu_miu_fill_ntc_s3_payload;
  logic b_dcu_miu_fill_ntc_s3_credit;
  logic b_dcu_miu_fill_ntc_s3_stall;
  logic b_dcu_miu_fill_ntc_wake;
  logic b_dcu_miu_cred_valid;
  ccv_dcu_miu_cred_t b_dcu_miu_cred_payload;
  logic b_dcu_miu_cred_credit;
  logic b_dcu_miu_cred_stall;
  logic b_dcu_miu_cred_wake;
  logic b_miu_ooe_cmpl_hint_s0_valid;
  ccv_miu_ooe_cmpl_hint_t b_miu_ooe_cmpl_hint_s0_payload;
  logic b_miu_ooe_cmpl_hint_s0_credit;
  logic b_miu_ooe_cmpl_hint_s0_stall;
  logic b_miu_ooe_cmpl_hint_s1_valid;
  ccv_miu_ooe_cmpl_hint_t b_miu_ooe_cmpl_hint_s1_payload;
  logic b_miu_ooe_cmpl_hint_s1_credit;
  logic b_miu_ooe_cmpl_hint_s1_stall;
  logic b_miu_ooe_cmpl_hint_s2_valid;
  ccv_miu_ooe_cmpl_hint_t b_miu_ooe_cmpl_hint_s2_payload;
  logic b_miu_ooe_cmpl_hint_s2_credit;
  logic b_miu_ooe_cmpl_hint_s2_stall;
  logic b_miu_ooe_cmpl_hint_s3_valid;
  ccv_miu_ooe_cmpl_hint_t b_miu_ooe_cmpl_hint_s3_payload;
  logic b_miu_ooe_cmpl_hint_s3_credit;
  logic b_miu_ooe_cmpl_hint_s3_stall;
  logic b_miu_ooe_cmpl_hint_wake;
`ifdef CCV_TRACE
  logic [63:0] b_rcu_miu_addr_s0_tid;
  logic [63:0] b_rcu_miu_addr_s1_tid;
  logic [63:0] b_rcu_miu_addr_s2_tid;
  logic [63:0] b_rcu_miu_addr_s3_tid;
  logic [63:0] b_miu_rcu_data_s0_tid;
  logic [63:0] b_miu_rcu_data_s1_tid;
  logic [63:0] b_miu_rcu_data_s2_tid;
  logic [63:0] b_miu_rcu_data_s3_tid;
  logic [63:0] b_ooe_miu_memop_s0_tid;
  logic [63:0] b_ooe_miu_memop_s1_tid;
  logic [63:0] b_ooe_miu_memop_s2_tid;
  logic [63:0] b_ooe_miu_memop_s3_tid;
  logic [63:0] b_miu_ooe_cmpl_s0_tid;
  logic [63:0] b_miu_ooe_cmpl_s1_tid;
  logic [63:0] b_miu_ooe_cmpl_s2_tid;
  logic [63:0] b_miu_ooe_cmpl_s3_tid;
  logic [63:0] b_ooe_miu_retire_s0_tid;
  logic [63:0] b_ooe_miu_retire_s1_tid;
  logic [63:0] b_ooe_miu_retire_s2_tid;
  logic [63:0] b_ooe_miu_retire_s3_tid;
  logic [63:0] b_miu_spm_req_s0_tid;
  logic [63:0] b_miu_spm_req_s1_tid;
  logic [63:0] b_miu_spm_req_s2_tid;
  logic [63:0] b_miu_spm_req_s3_tid;
  logic [63:0] b_spm_miu_rsp_s0_tid;
  logic [63:0] b_spm_miu_rsp_s1_tid;
  logic [63:0] b_spm_miu_rsp_s2_tid;
  logic [63:0] b_spm_miu_rsp_s3_tid;
  logic [63:0] b_miu_dcu_req_s0_tid;
  logic [63:0] b_miu_dcu_req_s1_tid;
  logic [63:0] b_miu_dcu_req_s2_tid;
  logic [63:0] b_miu_dcu_req_s3_tid;
  logic [63:0] b_dcu_miu_rsp_s0_tid;
  logic [63:0] b_dcu_miu_rsp_s1_tid;
  logic [63:0] b_dcu_miu_rsp_s2_tid;
  logic [63:0] b_dcu_miu_rsp_s3_tid;
  logic [63:0] b_miu_fet_itlb_tid;
  logic [63:0] b_fet_miu_itlb_req_tid;
  logic [63:0] b_miu_rau_ready_tid;
  logic [63:0] b_rau_miu_cta_tid;
  logic [63:0] b_miu_rau_drain_tid;
  logic [63:0] b_cru_miu_inval_tid;
  logic [63:0] b_miu_cru_inval_done_tid;
  logic [63:0] b_dcu_miu_fill_ntc_s0_tid;
  logic [63:0] b_dcu_miu_fill_ntc_s1_tid;
  logic [63:0] b_dcu_miu_fill_ntc_s2_tid;
  logic [63:0] b_dcu_miu_fill_ntc_s3_tid;
  logic [63:0] b_dcu_miu_cred_tid;
  logic [63:0] b_miu_ooe_cmpl_hint_s0_tid;
  logic [63:0] b_miu_ooe_cmpl_hint_s1_tid;
  logic [63:0] b_miu_ooe_cmpl_hint_s2_tid;
  logic [63:0] b_miu_ooe_cmpl_hint_s3_tid;
`endif

  ccv_miu u_blk (
    .core_clk(core_clk),
    .rst_n(rst_n),
    .kill_valid(kill_valid),
    .kill_warp_mask(kill_warp_mask),
    .kill_epoch(kill_epoch),
    .kill_ack(kill_ack),
    .kill_ack_epoch(kill_ack_epoch),
    .slot_guar(slot_guar),
    .csr_valid(csr_valid),
    .csr_req(csr_req),
    .csr_rsp(csr_rsp),
    .csr_credit(csr_credit),
    .rcu_miu_addr_s0_valid(b_rcu_miu_addr_s0_valid),
    .rcu_miu_addr_s0_payload(b_rcu_miu_addr_s0_payload),
    .rcu_miu_addr_s0_credit(b_rcu_miu_addr_s0_credit),
    .rcu_miu_addr_s0_stall(b_rcu_miu_addr_s0_stall),
    .rcu_miu_addr_s1_valid(b_rcu_miu_addr_s1_valid),
    .rcu_miu_addr_s1_payload(b_rcu_miu_addr_s1_payload),
    .rcu_miu_addr_s1_credit(b_rcu_miu_addr_s1_credit),
    .rcu_miu_addr_s1_stall(b_rcu_miu_addr_s1_stall),
    .rcu_miu_addr_s2_valid(b_rcu_miu_addr_s2_valid),
    .rcu_miu_addr_s2_payload(b_rcu_miu_addr_s2_payload),
    .rcu_miu_addr_s2_credit(b_rcu_miu_addr_s2_credit),
    .rcu_miu_addr_s2_stall(b_rcu_miu_addr_s2_stall),
    .rcu_miu_addr_s3_valid(b_rcu_miu_addr_s3_valid),
    .rcu_miu_addr_s3_payload(b_rcu_miu_addr_s3_payload),
    .rcu_miu_addr_s3_credit(b_rcu_miu_addr_s3_credit),
    .rcu_miu_addr_s3_stall(b_rcu_miu_addr_s3_stall),
    .rcu_miu_addr_wake(b_rcu_miu_addr_wake),
    .miu_rcu_data_s0_valid(b_miu_rcu_data_s0_valid),
    .miu_rcu_data_s0_payload(b_miu_rcu_data_s0_payload),
    .miu_rcu_data_s0_credit(b_miu_rcu_data_s0_credit),
    .miu_rcu_data_s0_stall(b_miu_rcu_data_s0_stall),
    .miu_rcu_data_s1_valid(b_miu_rcu_data_s1_valid),
    .miu_rcu_data_s1_payload(b_miu_rcu_data_s1_payload),
    .miu_rcu_data_s1_credit(b_miu_rcu_data_s1_credit),
    .miu_rcu_data_s1_stall(b_miu_rcu_data_s1_stall),
    .miu_rcu_data_s2_valid(b_miu_rcu_data_s2_valid),
    .miu_rcu_data_s2_payload(b_miu_rcu_data_s2_payload),
    .miu_rcu_data_s2_credit(b_miu_rcu_data_s2_credit),
    .miu_rcu_data_s2_stall(b_miu_rcu_data_s2_stall),
    .miu_rcu_data_s3_valid(b_miu_rcu_data_s3_valid),
    .miu_rcu_data_s3_payload(b_miu_rcu_data_s3_payload),
    .miu_rcu_data_s3_credit(b_miu_rcu_data_s3_credit),
    .miu_rcu_data_s3_stall(b_miu_rcu_data_s3_stall),
    .miu_rcu_data_wake(b_miu_rcu_data_wake),
    .ooe_miu_memop_s0_valid(b_ooe_miu_memop_s0_valid),
    .ooe_miu_memop_s0_payload(b_ooe_miu_memop_s0_payload),
    .ooe_miu_memop_s0_credit(b_ooe_miu_memop_s0_credit),
    .ooe_miu_memop_s0_stall(b_ooe_miu_memop_s0_stall),
    .ooe_miu_memop_s1_valid(b_ooe_miu_memop_s1_valid),
    .ooe_miu_memop_s1_payload(b_ooe_miu_memop_s1_payload),
    .ooe_miu_memop_s1_credit(b_ooe_miu_memop_s1_credit),
    .ooe_miu_memop_s1_stall(b_ooe_miu_memop_s1_stall),
    .ooe_miu_memop_s2_valid(b_ooe_miu_memop_s2_valid),
    .ooe_miu_memop_s2_payload(b_ooe_miu_memop_s2_payload),
    .ooe_miu_memop_s2_credit(b_ooe_miu_memop_s2_credit),
    .ooe_miu_memop_s2_stall(b_ooe_miu_memop_s2_stall),
    .ooe_miu_memop_s3_valid(b_ooe_miu_memop_s3_valid),
    .ooe_miu_memop_s3_payload(b_ooe_miu_memop_s3_payload),
    .ooe_miu_memop_s3_credit(b_ooe_miu_memop_s3_credit),
    .ooe_miu_memop_s3_stall(b_ooe_miu_memop_s3_stall),
    .ooe_miu_memop_wake(b_ooe_miu_memop_wake),
    .miu_ooe_cmpl_s0_valid(b_miu_ooe_cmpl_s0_valid),
    .miu_ooe_cmpl_s0_payload(b_miu_ooe_cmpl_s0_payload),
    .miu_ooe_cmpl_s0_credit(b_miu_ooe_cmpl_s0_credit),
    .miu_ooe_cmpl_s0_stall(b_miu_ooe_cmpl_s0_stall),
    .miu_ooe_cmpl_s1_valid(b_miu_ooe_cmpl_s1_valid),
    .miu_ooe_cmpl_s1_payload(b_miu_ooe_cmpl_s1_payload),
    .miu_ooe_cmpl_s1_credit(b_miu_ooe_cmpl_s1_credit),
    .miu_ooe_cmpl_s1_stall(b_miu_ooe_cmpl_s1_stall),
    .miu_ooe_cmpl_s2_valid(b_miu_ooe_cmpl_s2_valid),
    .miu_ooe_cmpl_s2_payload(b_miu_ooe_cmpl_s2_payload),
    .miu_ooe_cmpl_s2_credit(b_miu_ooe_cmpl_s2_credit),
    .miu_ooe_cmpl_s2_stall(b_miu_ooe_cmpl_s2_stall),
    .miu_ooe_cmpl_s3_valid(b_miu_ooe_cmpl_s3_valid),
    .miu_ooe_cmpl_s3_payload(b_miu_ooe_cmpl_s3_payload),
    .miu_ooe_cmpl_s3_credit(b_miu_ooe_cmpl_s3_credit),
    .miu_ooe_cmpl_s3_stall(b_miu_ooe_cmpl_s3_stall),
    .miu_ooe_cmpl_wake(b_miu_ooe_cmpl_wake),
    .ooe_miu_retire_s0_valid(b_ooe_miu_retire_s0_valid),
    .ooe_miu_retire_s0_payload(b_ooe_miu_retire_s0_payload),
    .ooe_miu_retire_s0_credit(b_ooe_miu_retire_s0_credit),
    .ooe_miu_retire_s0_stall(b_ooe_miu_retire_s0_stall),
    .ooe_miu_retire_s1_valid(b_ooe_miu_retire_s1_valid),
    .ooe_miu_retire_s1_payload(b_ooe_miu_retire_s1_payload),
    .ooe_miu_retire_s1_credit(b_ooe_miu_retire_s1_credit),
    .ooe_miu_retire_s1_stall(b_ooe_miu_retire_s1_stall),
    .ooe_miu_retire_s2_valid(b_ooe_miu_retire_s2_valid),
    .ooe_miu_retire_s2_payload(b_ooe_miu_retire_s2_payload),
    .ooe_miu_retire_s2_credit(b_ooe_miu_retire_s2_credit),
    .ooe_miu_retire_s2_stall(b_ooe_miu_retire_s2_stall),
    .ooe_miu_retire_s3_valid(b_ooe_miu_retire_s3_valid),
    .ooe_miu_retire_s3_payload(b_ooe_miu_retire_s3_payload),
    .ooe_miu_retire_s3_credit(b_ooe_miu_retire_s3_credit),
    .ooe_miu_retire_s3_stall(b_ooe_miu_retire_s3_stall),
    .ooe_miu_retire_wake(b_ooe_miu_retire_wake),
    .miu_spm_req_s0_valid(b_miu_spm_req_s0_valid),
    .miu_spm_req_s0_payload(b_miu_spm_req_s0_payload),
    .miu_spm_req_s0_credit(b_miu_spm_req_s0_credit),
    .miu_spm_req_s0_stall(b_miu_spm_req_s0_stall),
    .miu_spm_req_s1_valid(b_miu_spm_req_s1_valid),
    .miu_spm_req_s1_payload(b_miu_spm_req_s1_payload),
    .miu_spm_req_s1_credit(b_miu_spm_req_s1_credit),
    .miu_spm_req_s1_stall(b_miu_spm_req_s1_stall),
    .miu_spm_req_s2_valid(b_miu_spm_req_s2_valid),
    .miu_spm_req_s2_payload(b_miu_spm_req_s2_payload),
    .miu_spm_req_s2_credit(b_miu_spm_req_s2_credit),
    .miu_spm_req_s2_stall(b_miu_spm_req_s2_stall),
    .miu_spm_req_s3_valid(b_miu_spm_req_s3_valid),
    .miu_spm_req_s3_payload(b_miu_spm_req_s3_payload),
    .miu_spm_req_s3_credit(b_miu_spm_req_s3_credit),
    .miu_spm_req_s3_stall(b_miu_spm_req_s3_stall),
    .miu_spm_req_wake(b_miu_spm_req_wake),
    .spm_miu_rsp_s0_valid(b_spm_miu_rsp_s0_valid),
    .spm_miu_rsp_s0_payload(b_spm_miu_rsp_s0_payload),
    .spm_miu_rsp_s0_credit(b_spm_miu_rsp_s0_credit),
    .spm_miu_rsp_s0_stall(b_spm_miu_rsp_s0_stall),
    .spm_miu_rsp_s1_valid(b_spm_miu_rsp_s1_valid),
    .spm_miu_rsp_s1_payload(b_spm_miu_rsp_s1_payload),
    .spm_miu_rsp_s1_credit(b_spm_miu_rsp_s1_credit),
    .spm_miu_rsp_s1_stall(b_spm_miu_rsp_s1_stall),
    .spm_miu_rsp_s2_valid(b_spm_miu_rsp_s2_valid),
    .spm_miu_rsp_s2_payload(b_spm_miu_rsp_s2_payload),
    .spm_miu_rsp_s2_credit(b_spm_miu_rsp_s2_credit),
    .spm_miu_rsp_s2_stall(b_spm_miu_rsp_s2_stall),
    .spm_miu_rsp_s3_valid(b_spm_miu_rsp_s3_valid),
    .spm_miu_rsp_s3_payload(b_spm_miu_rsp_s3_payload),
    .spm_miu_rsp_s3_credit(b_spm_miu_rsp_s3_credit),
    .spm_miu_rsp_s3_stall(b_spm_miu_rsp_s3_stall),
    .spm_miu_rsp_wake(b_spm_miu_rsp_wake),
    .miu_dcu_req_s0_valid(b_miu_dcu_req_s0_valid),
    .miu_dcu_req_s0_payload(b_miu_dcu_req_s0_payload),
    .miu_dcu_req_s0_credit(b_miu_dcu_req_s0_credit),
    .miu_dcu_req_s0_stall(b_miu_dcu_req_s0_stall),
    .miu_dcu_req_s1_valid(b_miu_dcu_req_s1_valid),
    .miu_dcu_req_s1_payload(b_miu_dcu_req_s1_payload),
    .miu_dcu_req_s1_credit(b_miu_dcu_req_s1_credit),
    .miu_dcu_req_s1_stall(b_miu_dcu_req_s1_stall),
    .miu_dcu_req_s2_valid(b_miu_dcu_req_s2_valid),
    .miu_dcu_req_s2_payload(b_miu_dcu_req_s2_payload),
    .miu_dcu_req_s2_credit(b_miu_dcu_req_s2_credit),
    .miu_dcu_req_s2_stall(b_miu_dcu_req_s2_stall),
    .miu_dcu_req_s3_valid(b_miu_dcu_req_s3_valid),
    .miu_dcu_req_s3_payload(b_miu_dcu_req_s3_payload),
    .miu_dcu_req_s3_credit(b_miu_dcu_req_s3_credit),
    .miu_dcu_req_s3_stall(b_miu_dcu_req_s3_stall),
    .miu_dcu_req_wake(b_miu_dcu_req_wake),
    .dcu_miu_rsp_s0_valid(b_dcu_miu_rsp_s0_valid),
    .dcu_miu_rsp_s0_payload(b_dcu_miu_rsp_s0_payload),
    .dcu_miu_rsp_s0_credit(b_dcu_miu_rsp_s0_credit),
    .dcu_miu_rsp_s0_stall(b_dcu_miu_rsp_s0_stall),
    .dcu_miu_rsp_s1_valid(b_dcu_miu_rsp_s1_valid),
    .dcu_miu_rsp_s1_payload(b_dcu_miu_rsp_s1_payload),
    .dcu_miu_rsp_s1_credit(b_dcu_miu_rsp_s1_credit),
    .dcu_miu_rsp_s1_stall(b_dcu_miu_rsp_s1_stall),
    .dcu_miu_rsp_s2_valid(b_dcu_miu_rsp_s2_valid),
    .dcu_miu_rsp_s2_payload(b_dcu_miu_rsp_s2_payload),
    .dcu_miu_rsp_s2_credit(b_dcu_miu_rsp_s2_credit),
    .dcu_miu_rsp_s2_stall(b_dcu_miu_rsp_s2_stall),
    .dcu_miu_rsp_s3_valid(b_dcu_miu_rsp_s3_valid),
    .dcu_miu_rsp_s3_payload(b_dcu_miu_rsp_s3_payload),
    .dcu_miu_rsp_s3_credit(b_dcu_miu_rsp_s3_credit),
    .dcu_miu_rsp_s3_stall(b_dcu_miu_rsp_s3_stall),
    .dcu_miu_rsp_wake(b_dcu_miu_rsp_wake),
    .miu_fet_itlb_valid(b_miu_fet_itlb_valid),
    .miu_fet_itlb_payload(b_miu_fet_itlb_payload),
    .miu_fet_itlb_credit(b_miu_fet_itlb_credit),
    .miu_fet_itlb_stall(b_miu_fet_itlb_stall),
    .miu_fet_itlb_wake(b_miu_fet_itlb_wake),
    .fet_miu_itlb_req_valid(b_fet_miu_itlb_req_valid),
    .fet_miu_itlb_req_payload(b_fet_miu_itlb_req_payload),
    .fet_miu_itlb_req_credit(b_fet_miu_itlb_req_credit),
    .fet_miu_itlb_req_stall(b_fet_miu_itlb_req_stall),
    .fet_miu_itlb_req_wake(b_fet_miu_itlb_req_wake),
    .miu_rau_ready_valid(b_miu_rau_ready_valid),
    .miu_rau_ready_payload(b_miu_rau_ready_payload),
    .miu_rau_ready_credit(b_miu_rau_ready_credit),
    .miu_rau_ready_stall(b_miu_rau_ready_stall),
    .miu_rau_ready_wake(b_miu_rau_ready_wake),
    .rau_miu_cta_valid(b_rau_miu_cta_valid),
    .rau_miu_cta_payload(b_rau_miu_cta_payload),
    .rau_miu_cta_credit(b_rau_miu_cta_credit),
    .rau_miu_cta_stall(b_rau_miu_cta_stall),
    .rau_miu_cta_wake(b_rau_miu_cta_wake),
    .miu_rau_drain_valid(b_miu_rau_drain_valid),
    .miu_rau_drain_payload(b_miu_rau_drain_payload),
    .miu_rau_drain_credit(b_miu_rau_drain_credit),
    .miu_rau_drain_stall(b_miu_rau_drain_stall),
    .miu_rau_drain_wake(b_miu_rau_drain_wake),
    .cru_miu_inval_valid(b_cru_miu_inval_valid),
    .cru_miu_inval_payload(b_cru_miu_inval_payload),
    .cru_miu_inval_credit(b_cru_miu_inval_credit),
    .cru_miu_inval_stall(b_cru_miu_inval_stall),
    .cru_miu_inval_wake(b_cru_miu_inval_wake),
    .miu_cru_inval_done_valid(b_miu_cru_inval_done_valid),
    .miu_cru_inval_done_payload(b_miu_cru_inval_done_payload),
    .miu_cru_inval_done_credit(b_miu_cru_inval_done_credit),
    .miu_cru_inval_done_stall(b_miu_cru_inval_done_stall),
    .miu_cru_inval_done_wake(b_miu_cru_inval_done_wake),
    .dcu_miu_fill_ntc_s0_valid(b_dcu_miu_fill_ntc_s0_valid),
    .dcu_miu_fill_ntc_s0_payload(b_dcu_miu_fill_ntc_s0_payload),
    .dcu_miu_fill_ntc_s0_credit(b_dcu_miu_fill_ntc_s0_credit),
    .dcu_miu_fill_ntc_s0_stall(b_dcu_miu_fill_ntc_s0_stall),
    .dcu_miu_fill_ntc_s1_valid(b_dcu_miu_fill_ntc_s1_valid),
    .dcu_miu_fill_ntc_s1_payload(b_dcu_miu_fill_ntc_s1_payload),
    .dcu_miu_fill_ntc_s1_credit(b_dcu_miu_fill_ntc_s1_credit),
    .dcu_miu_fill_ntc_s1_stall(b_dcu_miu_fill_ntc_s1_stall),
    .dcu_miu_fill_ntc_s2_valid(b_dcu_miu_fill_ntc_s2_valid),
    .dcu_miu_fill_ntc_s2_payload(b_dcu_miu_fill_ntc_s2_payload),
    .dcu_miu_fill_ntc_s2_credit(b_dcu_miu_fill_ntc_s2_credit),
    .dcu_miu_fill_ntc_s2_stall(b_dcu_miu_fill_ntc_s2_stall),
    .dcu_miu_fill_ntc_s3_valid(b_dcu_miu_fill_ntc_s3_valid),
    .dcu_miu_fill_ntc_s3_payload(b_dcu_miu_fill_ntc_s3_payload),
    .dcu_miu_fill_ntc_s3_credit(b_dcu_miu_fill_ntc_s3_credit),
    .dcu_miu_fill_ntc_s3_stall(b_dcu_miu_fill_ntc_s3_stall),
    .dcu_miu_fill_ntc_wake(b_dcu_miu_fill_ntc_wake),
    .dcu_miu_cred_valid(b_dcu_miu_cred_valid),
    .dcu_miu_cred_payload(b_dcu_miu_cred_payload),
    .dcu_miu_cred_credit(b_dcu_miu_cred_credit),
    .dcu_miu_cred_stall(b_dcu_miu_cred_stall),
    .dcu_miu_cred_wake(b_dcu_miu_cred_wake),
    .miu_ooe_cmpl_hint_s0_valid(b_miu_ooe_cmpl_hint_s0_valid),
    .miu_ooe_cmpl_hint_s0_payload(b_miu_ooe_cmpl_hint_s0_payload),
    .miu_ooe_cmpl_hint_s0_credit(b_miu_ooe_cmpl_hint_s0_credit),
    .miu_ooe_cmpl_hint_s0_stall(b_miu_ooe_cmpl_hint_s0_stall),
    .miu_ooe_cmpl_hint_s1_valid(b_miu_ooe_cmpl_hint_s1_valid),
    .miu_ooe_cmpl_hint_s1_payload(b_miu_ooe_cmpl_hint_s1_payload),
    .miu_ooe_cmpl_hint_s1_credit(b_miu_ooe_cmpl_hint_s1_credit),
    .miu_ooe_cmpl_hint_s1_stall(b_miu_ooe_cmpl_hint_s1_stall),
    .miu_ooe_cmpl_hint_s2_valid(b_miu_ooe_cmpl_hint_s2_valid),
    .miu_ooe_cmpl_hint_s2_payload(b_miu_ooe_cmpl_hint_s2_payload),
    .miu_ooe_cmpl_hint_s2_credit(b_miu_ooe_cmpl_hint_s2_credit),
    .miu_ooe_cmpl_hint_s2_stall(b_miu_ooe_cmpl_hint_s2_stall),
    .miu_ooe_cmpl_hint_s3_valid(b_miu_ooe_cmpl_hint_s3_valid),
    .miu_ooe_cmpl_hint_s3_payload(b_miu_ooe_cmpl_hint_s3_payload),
    .miu_ooe_cmpl_hint_s3_credit(b_miu_ooe_cmpl_hint_s3_credit),
    .miu_ooe_cmpl_hint_s3_stall(b_miu_ooe_cmpl_hint_s3_stall),
    .miu_ooe_cmpl_hint_wake(b_miu_ooe_cmpl_hint_wake)
`ifdef CCV_CHECK
    , .clk_gated(clk_gated)
`endif
`ifdef CCV_TRACE
    , .rcu_miu_addr_s0_tid(b_rcu_miu_addr_s0_tid)
    , .rcu_miu_addr_s1_tid(b_rcu_miu_addr_s1_tid)
    , .rcu_miu_addr_s2_tid(b_rcu_miu_addr_s2_tid)
    , .rcu_miu_addr_s3_tid(b_rcu_miu_addr_s3_tid)
    , .miu_rcu_data_s0_tid(b_miu_rcu_data_s0_tid)
    , .miu_rcu_data_s1_tid(b_miu_rcu_data_s1_tid)
    , .miu_rcu_data_s2_tid(b_miu_rcu_data_s2_tid)
    , .miu_rcu_data_s3_tid(b_miu_rcu_data_s3_tid)
    , .ooe_miu_memop_s0_tid(b_ooe_miu_memop_s0_tid)
    , .ooe_miu_memop_s1_tid(b_ooe_miu_memop_s1_tid)
    , .ooe_miu_memop_s2_tid(b_ooe_miu_memop_s2_tid)
    , .ooe_miu_memop_s3_tid(b_ooe_miu_memop_s3_tid)
    , .miu_ooe_cmpl_s0_tid(b_miu_ooe_cmpl_s0_tid)
    , .miu_ooe_cmpl_s1_tid(b_miu_ooe_cmpl_s1_tid)
    , .miu_ooe_cmpl_s2_tid(b_miu_ooe_cmpl_s2_tid)
    , .miu_ooe_cmpl_s3_tid(b_miu_ooe_cmpl_s3_tid)
    , .ooe_miu_retire_s0_tid(b_ooe_miu_retire_s0_tid)
    , .ooe_miu_retire_s1_tid(b_ooe_miu_retire_s1_tid)
    , .ooe_miu_retire_s2_tid(b_ooe_miu_retire_s2_tid)
    , .ooe_miu_retire_s3_tid(b_ooe_miu_retire_s3_tid)
    , .miu_spm_req_s0_tid(b_miu_spm_req_s0_tid)
    , .miu_spm_req_s1_tid(b_miu_spm_req_s1_tid)
    , .miu_spm_req_s2_tid(b_miu_spm_req_s2_tid)
    , .miu_spm_req_s3_tid(b_miu_spm_req_s3_tid)
    , .spm_miu_rsp_s0_tid(b_spm_miu_rsp_s0_tid)
    , .spm_miu_rsp_s1_tid(b_spm_miu_rsp_s1_tid)
    , .spm_miu_rsp_s2_tid(b_spm_miu_rsp_s2_tid)
    , .spm_miu_rsp_s3_tid(b_spm_miu_rsp_s3_tid)
    , .miu_dcu_req_s0_tid(b_miu_dcu_req_s0_tid)
    , .miu_dcu_req_s1_tid(b_miu_dcu_req_s1_tid)
    , .miu_dcu_req_s2_tid(b_miu_dcu_req_s2_tid)
    , .miu_dcu_req_s3_tid(b_miu_dcu_req_s3_tid)
    , .dcu_miu_rsp_s0_tid(b_dcu_miu_rsp_s0_tid)
    , .dcu_miu_rsp_s1_tid(b_dcu_miu_rsp_s1_tid)
    , .dcu_miu_rsp_s2_tid(b_dcu_miu_rsp_s2_tid)
    , .dcu_miu_rsp_s3_tid(b_dcu_miu_rsp_s3_tid)
    , .miu_fet_itlb_tid(b_miu_fet_itlb_tid)
    , .fet_miu_itlb_req_tid(b_fet_miu_itlb_req_tid)
    , .miu_rau_ready_tid(b_miu_rau_ready_tid)
    , .rau_miu_cta_tid(b_rau_miu_cta_tid)
    , .miu_rau_drain_tid(b_miu_rau_drain_tid)
    , .cru_miu_inval_tid(b_cru_miu_inval_tid)
    , .miu_cru_inval_done_tid(b_miu_cru_inval_done_tid)
    , .dcu_miu_fill_ntc_s0_tid(b_dcu_miu_fill_ntc_s0_tid)
    , .dcu_miu_fill_ntc_s1_tid(b_dcu_miu_fill_ntc_s1_tid)
    , .dcu_miu_fill_ntc_s2_tid(b_dcu_miu_fill_ntc_s2_tid)
    , .dcu_miu_fill_ntc_s3_tid(b_dcu_miu_fill_ntc_s3_tid)
    , .dcu_miu_cred_tid(b_dcu_miu_cred_tid)
    , .miu_ooe_cmpl_hint_s0_tid(b_miu_ooe_cmpl_hint_s0_tid)
    , .miu_ooe_cmpl_hint_s1_tid(b_miu_ooe_cmpl_hint_s1_tid)
    , .miu_ooe_cmpl_hint_s2_tid(b_miu_ooe_cmpl_hint_s2_tid)
    , .miu_ooe_cmpl_hint_s3_tid(b_miu_ooe_cmpl_hint_s3_tid)
`endif
  );

  // ccv_rcu_miu_addr, destination end, no-flop (params/links.json no_flop)
  if (RPT_RCU_MIU_ADDR > 0) begin : g_rpt_rcu_miu_addr
    ccv_common_rpt #(.STAGES(RPT_RCU_MIU_ADDR), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(3112)) u_rpt_rcu_miu_addr (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({rcu_miu_addr_s3_valid, rcu_miu_addr_s2_valid, rcu_miu_addr_s1_valid, rcu_miu_addr_s0_valid}), .src_payload({rcu_miu_addr_s3_payload, rcu_miu_addr_s2_payload, rcu_miu_addr_s1_payload, rcu_miu_addr_s0_payload}),
      .src_wake(rcu_miu_addr_wake), .src_credit({rcu_miu_addr_s3_credit, rcu_miu_addr_s2_credit, rcu_miu_addr_s1_credit, rcu_miu_addr_s0_credit}), .src_stall({rcu_miu_addr_s3_stall, rcu_miu_addr_s2_stall, rcu_miu_addr_s1_stall, rcu_miu_addr_s0_stall}),
      .dst_valid({b_rcu_miu_addr_s3_valid, b_rcu_miu_addr_s2_valid, b_rcu_miu_addr_s1_valid, b_rcu_miu_addr_s0_valid}), .dst_payload({b_rcu_miu_addr_s3_payload, b_rcu_miu_addr_s2_payload, b_rcu_miu_addr_s1_payload, b_rcu_miu_addr_s0_payload}),
      .dst_wake(b_rcu_miu_addr_wake), .dst_credit({b_rcu_miu_addr_s3_credit, b_rcu_miu_addr_s2_credit, b_rcu_miu_addr_s1_credit, b_rcu_miu_addr_s0_credit}), .dst_stall({b_rcu_miu_addr_s3_stall, b_rcu_miu_addr_s2_stall, b_rcu_miu_addr_s1_stall, b_rcu_miu_addr_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({rcu_miu_addr_s3_tid, rcu_miu_addr_s2_tid, rcu_miu_addr_s1_tid, rcu_miu_addr_s0_tid}), .dst_tid({b_rcu_miu_addr_s3_tid, b_rcu_miu_addr_s2_tid, b_rcu_miu_addr_s1_tid, b_rcu_miu_addr_s0_tid})
`endif
    );
  end else begin : g_wire_rcu_miu_addr
    assign {b_rcu_miu_addr_s3_valid, b_rcu_miu_addr_s2_valid, b_rcu_miu_addr_s1_valid, b_rcu_miu_addr_s0_valid} = {rcu_miu_addr_s3_valid, rcu_miu_addr_s2_valid, rcu_miu_addr_s1_valid, rcu_miu_addr_s0_valid};
    assign {b_rcu_miu_addr_s3_payload, b_rcu_miu_addr_s2_payload, b_rcu_miu_addr_s1_payload, b_rcu_miu_addr_s0_payload} = {rcu_miu_addr_s3_payload, rcu_miu_addr_s2_payload, rcu_miu_addr_s1_payload, rcu_miu_addr_s0_payload};
    assign b_rcu_miu_addr_wake = rcu_miu_addr_wake;
    assign {rcu_miu_addr_s3_credit, rcu_miu_addr_s2_credit, rcu_miu_addr_s1_credit, rcu_miu_addr_s0_credit} = {b_rcu_miu_addr_s3_credit, b_rcu_miu_addr_s2_credit, b_rcu_miu_addr_s1_credit, b_rcu_miu_addr_s0_credit};
    assign {rcu_miu_addr_s3_stall, rcu_miu_addr_s2_stall, rcu_miu_addr_s1_stall, rcu_miu_addr_s0_stall} = {b_rcu_miu_addr_s3_stall, b_rcu_miu_addr_s2_stall, b_rcu_miu_addr_s1_stall, b_rcu_miu_addr_s0_stall};
`ifdef CCV_TRACE
    assign {b_rcu_miu_addr_s3_tid, b_rcu_miu_addr_s2_tid, b_rcu_miu_addr_s1_tid, b_rcu_miu_addr_s0_tid} = {rcu_miu_addr_s3_tid, rcu_miu_addr_s2_tid, rcu_miu_addr_s1_tid, rcu_miu_addr_s0_tid};
`endif
  end
  // ccv_miu_rcu_data, source end, no-flop (params/links.json no_flop)
  if (RPT_MIU_RCU_DATA > 0) begin : g_rpt_miu_rcu_data
    ccv_common_rpt #(.STAGES(RPT_MIU_RCU_DATA), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(1115), .LEAD_MASK(1115'h7fffffff800000007ffff0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000)) u_rpt_miu_rcu_data (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_miu_rcu_data_s3_valid, b_miu_rcu_data_s2_valid, b_miu_rcu_data_s1_valid, b_miu_rcu_data_s0_valid}), .src_payload({b_miu_rcu_data_s3_payload, b_miu_rcu_data_s2_payload, b_miu_rcu_data_s1_payload, b_miu_rcu_data_s0_payload}),
      .src_wake(b_miu_rcu_data_wake), .src_credit({b_miu_rcu_data_s3_credit, b_miu_rcu_data_s2_credit, b_miu_rcu_data_s1_credit, b_miu_rcu_data_s0_credit}), .src_stall({b_miu_rcu_data_s3_stall, b_miu_rcu_data_s2_stall, b_miu_rcu_data_s1_stall, b_miu_rcu_data_s0_stall}),
      .dst_valid({miu_rcu_data_s3_valid, miu_rcu_data_s2_valid, miu_rcu_data_s1_valid, miu_rcu_data_s0_valid}), .dst_payload({miu_rcu_data_s3_payload, miu_rcu_data_s2_payload, miu_rcu_data_s1_payload, miu_rcu_data_s0_payload}),
      .dst_wake(miu_rcu_data_wake), .dst_credit({miu_rcu_data_s3_credit, miu_rcu_data_s2_credit, miu_rcu_data_s1_credit, miu_rcu_data_s0_credit}), .dst_stall({miu_rcu_data_s3_stall, miu_rcu_data_s2_stall, miu_rcu_data_s1_stall, miu_rcu_data_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({b_miu_rcu_data_s3_tid, b_miu_rcu_data_s2_tid, b_miu_rcu_data_s1_tid, b_miu_rcu_data_s0_tid}), .dst_tid({miu_rcu_data_s3_tid, miu_rcu_data_s2_tid, miu_rcu_data_s1_tid, miu_rcu_data_s0_tid})
`endif
    );
  end else begin : g_wire_miu_rcu_data
    assign {miu_rcu_data_s3_valid, miu_rcu_data_s2_valid, miu_rcu_data_s1_valid, miu_rcu_data_s0_valid} = {b_miu_rcu_data_s3_valid, b_miu_rcu_data_s2_valid, b_miu_rcu_data_s1_valid, b_miu_rcu_data_s0_valid};
    assign {miu_rcu_data_s3_payload, miu_rcu_data_s2_payload, miu_rcu_data_s1_payload, miu_rcu_data_s0_payload} = {b_miu_rcu_data_s3_payload, b_miu_rcu_data_s2_payload, b_miu_rcu_data_s1_payload, b_miu_rcu_data_s0_payload};
    assign miu_rcu_data_wake = b_miu_rcu_data_wake;
    assign {b_miu_rcu_data_s3_credit, b_miu_rcu_data_s2_credit, b_miu_rcu_data_s1_credit, b_miu_rcu_data_s0_credit} = {miu_rcu_data_s3_credit, miu_rcu_data_s2_credit, miu_rcu_data_s1_credit, miu_rcu_data_s0_credit};
    assign {b_miu_rcu_data_s3_stall, b_miu_rcu_data_s2_stall, b_miu_rcu_data_s1_stall, b_miu_rcu_data_s0_stall} = {miu_rcu_data_s3_stall, miu_rcu_data_s2_stall, miu_rcu_data_s1_stall, miu_rcu_data_s0_stall};
`ifdef CCV_TRACE
    assign {miu_rcu_data_s3_tid, miu_rcu_data_s2_tid, miu_rcu_data_s1_tid, miu_rcu_data_s0_tid} = {b_miu_rcu_data_s3_tid, b_miu_rcu_data_s2_tid, b_miu_rcu_data_s1_tid, b_miu_rcu_data_s0_tid};
`endif
  end
  // ccv_ooe_miu_memop, destination end, no-flop (params/links.json no_flop)
  if (RPT_OOE_MIU_MEMOP > 0) begin : g_rpt_ooe_miu_memop
    ccv_common_rpt #(.STAGES(RPT_OOE_MIU_MEMOP), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(127)) u_rpt_ooe_miu_memop (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({ooe_miu_memop_s3_valid, ooe_miu_memop_s2_valid, ooe_miu_memop_s1_valid, ooe_miu_memop_s0_valid}), .src_payload({ooe_miu_memop_s3_payload, ooe_miu_memop_s2_payload, ooe_miu_memop_s1_payload, ooe_miu_memop_s0_payload}),
      .src_wake(ooe_miu_memop_wake), .src_credit({ooe_miu_memop_s3_credit, ooe_miu_memop_s2_credit, ooe_miu_memop_s1_credit, ooe_miu_memop_s0_credit}), .src_stall({ooe_miu_memop_s3_stall, ooe_miu_memop_s2_stall, ooe_miu_memop_s1_stall, ooe_miu_memop_s0_stall}),
      .dst_valid({b_ooe_miu_memop_s3_valid, b_ooe_miu_memop_s2_valid, b_ooe_miu_memop_s1_valid, b_ooe_miu_memop_s0_valid}), .dst_payload({b_ooe_miu_memop_s3_payload, b_ooe_miu_memop_s2_payload, b_ooe_miu_memop_s1_payload, b_ooe_miu_memop_s0_payload}),
      .dst_wake(b_ooe_miu_memop_wake), .dst_credit({b_ooe_miu_memop_s3_credit, b_ooe_miu_memop_s2_credit, b_ooe_miu_memop_s1_credit, b_ooe_miu_memop_s0_credit}), .dst_stall({b_ooe_miu_memop_s3_stall, b_ooe_miu_memop_s2_stall, b_ooe_miu_memop_s1_stall, b_ooe_miu_memop_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({ooe_miu_memop_s3_tid, ooe_miu_memop_s2_tid, ooe_miu_memop_s1_tid, ooe_miu_memop_s0_tid}), .dst_tid({b_ooe_miu_memop_s3_tid, b_ooe_miu_memop_s2_tid, b_ooe_miu_memop_s1_tid, b_ooe_miu_memop_s0_tid})
`endif
    );
  end else begin : g_wire_ooe_miu_memop
    assign {b_ooe_miu_memop_s3_valid, b_ooe_miu_memop_s2_valid, b_ooe_miu_memop_s1_valid, b_ooe_miu_memop_s0_valid} = {ooe_miu_memop_s3_valid, ooe_miu_memop_s2_valid, ooe_miu_memop_s1_valid, ooe_miu_memop_s0_valid};
    assign {b_ooe_miu_memop_s3_payload, b_ooe_miu_memop_s2_payload, b_ooe_miu_memop_s1_payload, b_ooe_miu_memop_s0_payload} = {ooe_miu_memop_s3_payload, ooe_miu_memop_s2_payload, ooe_miu_memop_s1_payload, ooe_miu_memop_s0_payload};
    assign b_ooe_miu_memop_wake = ooe_miu_memop_wake;
    assign {ooe_miu_memop_s3_credit, ooe_miu_memop_s2_credit, ooe_miu_memop_s1_credit, ooe_miu_memop_s0_credit} = {b_ooe_miu_memop_s3_credit, b_ooe_miu_memop_s2_credit, b_ooe_miu_memop_s1_credit, b_ooe_miu_memop_s0_credit};
    assign {ooe_miu_memop_s3_stall, ooe_miu_memop_s2_stall, ooe_miu_memop_s1_stall, ooe_miu_memop_s0_stall} = {b_ooe_miu_memop_s3_stall, b_ooe_miu_memop_s2_stall, b_ooe_miu_memop_s1_stall, b_ooe_miu_memop_s0_stall};
`ifdef CCV_TRACE
    assign {b_ooe_miu_memop_s3_tid, b_ooe_miu_memop_s2_tid, b_ooe_miu_memop_s1_tid, b_ooe_miu_memop_s0_tid} = {ooe_miu_memop_s3_tid, ooe_miu_memop_s2_tid, ooe_miu_memop_s1_tid, ooe_miu_memop_s0_tid};
`endif
  end
  // ccv_miu_ooe_cmpl, source end, no-flop (params/links.json no_flop)
  if (RPT_MIU_OOE_CMPL > 0) begin : g_rpt_miu_ooe_cmpl
    ccv_common_rpt #(.STAGES(RPT_MIU_OOE_CMPL), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(121), .LEAD_MASK(121'h1)) u_rpt_miu_ooe_cmpl (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_miu_ooe_cmpl_s3_valid, b_miu_ooe_cmpl_s2_valid, b_miu_ooe_cmpl_s1_valid, b_miu_ooe_cmpl_s0_valid}), .src_payload({b_miu_ooe_cmpl_s3_payload, b_miu_ooe_cmpl_s2_payload, b_miu_ooe_cmpl_s1_payload, b_miu_ooe_cmpl_s0_payload}),
      .src_wake(b_miu_ooe_cmpl_wake), .src_credit({b_miu_ooe_cmpl_s3_credit, b_miu_ooe_cmpl_s2_credit, b_miu_ooe_cmpl_s1_credit, b_miu_ooe_cmpl_s0_credit}), .src_stall({b_miu_ooe_cmpl_s3_stall, b_miu_ooe_cmpl_s2_stall, b_miu_ooe_cmpl_s1_stall, b_miu_ooe_cmpl_s0_stall}),
      .dst_valid({miu_ooe_cmpl_s3_valid, miu_ooe_cmpl_s2_valid, miu_ooe_cmpl_s1_valid, miu_ooe_cmpl_s0_valid}), .dst_payload({miu_ooe_cmpl_s3_payload, miu_ooe_cmpl_s2_payload, miu_ooe_cmpl_s1_payload, miu_ooe_cmpl_s0_payload}),
      .dst_wake(miu_ooe_cmpl_wake), .dst_credit({miu_ooe_cmpl_s3_credit, miu_ooe_cmpl_s2_credit, miu_ooe_cmpl_s1_credit, miu_ooe_cmpl_s0_credit}), .dst_stall({miu_ooe_cmpl_s3_stall, miu_ooe_cmpl_s2_stall, miu_ooe_cmpl_s1_stall, miu_ooe_cmpl_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({b_miu_ooe_cmpl_s3_tid, b_miu_ooe_cmpl_s2_tid, b_miu_ooe_cmpl_s1_tid, b_miu_ooe_cmpl_s0_tid}), .dst_tid({miu_ooe_cmpl_s3_tid, miu_ooe_cmpl_s2_tid, miu_ooe_cmpl_s1_tid, miu_ooe_cmpl_s0_tid})
`endif
    );
  end else begin : g_wire_miu_ooe_cmpl
    assign {miu_ooe_cmpl_s3_valid, miu_ooe_cmpl_s2_valid, miu_ooe_cmpl_s1_valid, miu_ooe_cmpl_s0_valid} = {b_miu_ooe_cmpl_s3_valid, b_miu_ooe_cmpl_s2_valid, b_miu_ooe_cmpl_s1_valid, b_miu_ooe_cmpl_s0_valid};
    assign {miu_ooe_cmpl_s3_payload, miu_ooe_cmpl_s2_payload, miu_ooe_cmpl_s1_payload, miu_ooe_cmpl_s0_payload} = {b_miu_ooe_cmpl_s3_payload, b_miu_ooe_cmpl_s2_payload, b_miu_ooe_cmpl_s1_payload, b_miu_ooe_cmpl_s0_payload};
    assign miu_ooe_cmpl_wake = b_miu_ooe_cmpl_wake;
    assign {b_miu_ooe_cmpl_s3_credit, b_miu_ooe_cmpl_s2_credit, b_miu_ooe_cmpl_s1_credit, b_miu_ooe_cmpl_s0_credit} = {miu_ooe_cmpl_s3_credit, miu_ooe_cmpl_s2_credit, miu_ooe_cmpl_s1_credit, miu_ooe_cmpl_s0_credit};
    assign {b_miu_ooe_cmpl_s3_stall, b_miu_ooe_cmpl_s2_stall, b_miu_ooe_cmpl_s1_stall, b_miu_ooe_cmpl_s0_stall} = {miu_ooe_cmpl_s3_stall, miu_ooe_cmpl_s2_stall, miu_ooe_cmpl_s1_stall, miu_ooe_cmpl_s0_stall};
`ifdef CCV_TRACE
    assign {miu_ooe_cmpl_s3_tid, miu_ooe_cmpl_s2_tid, miu_ooe_cmpl_s1_tid, miu_ooe_cmpl_s0_tid} = {b_miu_ooe_cmpl_s3_tid, b_miu_ooe_cmpl_s2_tid, b_miu_ooe_cmpl_s1_tid, b_miu_ooe_cmpl_s0_tid};
`endif
  end
  // ccv_ooe_miu_retire, destination end, no-flop (params/links.json no_flop)
  if (RPT_OOE_MIU_RETIRE > 0) begin : g_rpt_ooe_miu_retire
    ccv_common_rpt #(.STAGES(RPT_OOE_MIU_RETIRE), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(9)) u_rpt_ooe_miu_retire (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({ooe_miu_retire_s3_valid, ooe_miu_retire_s2_valid, ooe_miu_retire_s1_valid, ooe_miu_retire_s0_valid}), .src_payload({ooe_miu_retire_s3_payload, ooe_miu_retire_s2_payload, ooe_miu_retire_s1_payload, ooe_miu_retire_s0_payload}),
      .src_wake(ooe_miu_retire_wake), .src_credit({ooe_miu_retire_s3_credit, ooe_miu_retire_s2_credit, ooe_miu_retire_s1_credit, ooe_miu_retire_s0_credit}), .src_stall({ooe_miu_retire_s3_stall, ooe_miu_retire_s2_stall, ooe_miu_retire_s1_stall, ooe_miu_retire_s0_stall}),
      .dst_valid({b_ooe_miu_retire_s3_valid, b_ooe_miu_retire_s2_valid, b_ooe_miu_retire_s1_valid, b_ooe_miu_retire_s0_valid}), .dst_payload({b_ooe_miu_retire_s3_payload, b_ooe_miu_retire_s2_payload, b_ooe_miu_retire_s1_payload, b_ooe_miu_retire_s0_payload}),
      .dst_wake(b_ooe_miu_retire_wake), .dst_credit({b_ooe_miu_retire_s3_credit, b_ooe_miu_retire_s2_credit, b_ooe_miu_retire_s1_credit, b_ooe_miu_retire_s0_credit}), .dst_stall({b_ooe_miu_retire_s3_stall, b_ooe_miu_retire_s2_stall, b_ooe_miu_retire_s1_stall, b_ooe_miu_retire_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({ooe_miu_retire_s3_tid, ooe_miu_retire_s2_tid, ooe_miu_retire_s1_tid, ooe_miu_retire_s0_tid}), .dst_tid({b_ooe_miu_retire_s3_tid, b_ooe_miu_retire_s2_tid, b_ooe_miu_retire_s1_tid, b_ooe_miu_retire_s0_tid})
`endif
    );
  end else begin : g_wire_ooe_miu_retire
    assign {b_ooe_miu_retire_s3_valid, b_ooe_miu_retire_s2_valid, b_ooe_miu_retire_s1_valid, b_ooe_miu_retire_s0_valid} = {ooe_miu_retire_s3_valid, ooe_miu_retire_s2_valid, ooe_miu_retire_s1_valid, ooe_miu_retire_s0_valid};
    assign {b_ooe_miu_retire_s3_payload, b_ooe_miu_retire_s2_payload, b_ooe_miu_retire_s1_payload, b_ooe_miu_retire_s0_payload} = {ooe_miu_retire_s3_payload, ooe_miu_retire_s2_payload, ooe_miu_retire_s1_payload, ooe_miu_retire_s0_payload};
    assign b_ooe_miu_retire_wake = ooe_miu_retire_wake;
    assign {ooe_miu_retire_s3_credit, ooe_miu_retire_s2_credit, ooe_miu_retire_s1_credit, ooe_miu_retire_s0_credit} = {b_ooe_miu_retire_s3_credit, b_ooe_miu_retire_s2_credit, b_ooe_miu_retire_s1_credit, b_ooe_miu_retire_s0_credit};
    assign {ooe_miu_retire_s3_stall, ooe_miu_retire_s2_stall, ooe_miu_retire_s1_stall, ooe_miu_retire_s0_stall} = {b_ooe_miu_retire_s3_stall, b_ooe_miu_retire_s2_stall, b_ooe_miu_retire_s1_stall, b_ooe_miu_retire_s0_stall};
`ifdef CCV_TRACE
    assign {b_ooe_miu_retire_s3_tid, b_ooe_miu_retire_s2_tid, b_ooe_miu_retire_s1_tid, b_ooe_miu_retire_s0_tid} = {ooe_miu_retire_s3_tid, ooe_miu_retire_s2_tid, ooe_miu_retire_s1_tid, ooe_miu_retire_s0_tid};
`endif
  end
  // ccv_miu_spm_req, source end, no-flop (params/links.json no_flop)
  if (RPT_MIU_SPM_REQ > 0) begin : g_rpt_miu_spm_req
    ccv_common_rpt #(.STAGES(RPT_MIU_SPM_REQ), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(1479)) u_rpt_miu_spm_req (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_miu_spm_req_s3_valid, b_miu_spm_req_s2_valid, b_miu_spm_req_s1_valid, b_miu_spm_req_s0_valid}), .src_payload({b_miu_spm_req_s3_payload, b_miu_spm_req_s2_payload, b_miu_spm_req_s1_payload, b_miu_spm_req_s0_payload}),
      .src_wake(b_miu_spm_req_wake), .src_credit({b_miu_spm_req_s3_credit, b_miu_spm_req_s2_credit, b_miu_spm_req_s1_credit, b_miu_spm_req_s0_credit}), .src_stall({b_miu_spm_req_s3_stall, b_miu_spm_req_s2_stall, b_miu_spm_req_s1_stall, b_miu_spm_req_s0_stall}),
      .dst_valid({miu_spm_req_s3_valid, miu_spm_req_s2_valid, miu_spm_req_s1_valid, miu_spm_req_s0_valid}), .dst_payload({miu_spm_req_s3_payload, miu_spm_req_s2_payload, miu_spm_req_s1_payload, miu_spm_req_s0_payload}),
      .dst_wake(miu_spm_req_wake), .dst_credit({miu_spm_req_s3_credit, miu_spm_req_s2_credit, miu_spm_req_s1_credit, miu_spm_req_s0_credit}), .dst_stall({miu_spm_req_s3_stall, miu_spm_req_s2_stall, miu_spm_req_s1_stall, miu_spm_req_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({b_miu_spm_req_s3_tid, b_miu_spm_req_s2_tid, b_miu_spm_req_s1_tid, b_miu_spm_req_s0_tid}), .dst_tid({miu_spm_req_s3_tid, miu_spm_req_s2_tid, miu_spm_req_s1_tid, miu_spm_req_s0_tid})
`endif
    );
  end else begin : g_wire_miu_spm_req
    assign {miu_spm_req_s3_valid, miu_spm_req_s2_valid, miu_spm_req_s1_valid, miu_spm_req_s0_valid} = {b_miu_spm_req_s3_valid, b_miu_spm_req_s2_valid, b_miu_spm_req_s1_valid, b_miu_spm_req_s0_valid};
    assign {miu_spm_req_s3_payload, miu_spm_req_s2_payload, miu_spm_req_s1_payload, miu_spm_req_s0_payload} = {b_miu_spm_req_s3_payload, b_miu_spm_req_s2_payload, b_miu_spm_req_s1_payload, b_miu_spm_req_s0_payload};
    assign miu_spm_req_wake = b_miu_spm_req_wake;
    assign {b_miu_spm_req_s3_credit, b_miu_spm_req_s2_credit, b_miu_spm_req_s1_credit, b_miu_spm_req_s0_credit} = {miu_spm_req_s3_credit, miu_spm_req_s2_credit, miu_spm_req_s1_credit, miu_spm_req_s0_credit};
    assign {b_miu_spm_req_s3_stall, b_miu_spm_req_s2_stall, b_miu_spm_req_s1_stall, b_miu_spm_req_s0_stall} = {miu_spm_req_s3_stall, miu_spm_req_s2_stall, miu_spm_req_s1_stall, miu_spm_req_s0_stall};
`ifdef CCV_TRACE
    assign {miu_spm_req_s3_tid, miu_spm_req_s2_tid, miu_spm_req_s1_tid, miu_spm_req_s0_tid} = {b_miu_spm_req_s3_tid, b_miu_spm_req_s2_tid, b_miu_spm_req_s1_tid, b_miu_spm_req_s0_tid};
`endif
  end
  // ccv_spm_miu_rsp, destination end, no-flop (params/links.json no_flop)
  if (RPT_SPM_MIU_RSP > 0) begin : g_rpt_spm_miu_rsp
    ccv_common_rpt #(.STAGES(RPT_SPM_MIU_RSP), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(1035)) u_rpt_spm_miu_rsp (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({spm_miu_rsp_s3_valid, spm_miu_rsp_s2_valid, spm_miu_rsp_s1_valid, spm_miu_rsp_s0_valid}), .src_payload({spm_miu_rsp_s3_payload, spm_miu_rsp_s2_payload, spm_miu_rsp_s1_payload, spm_miu_rsp_s0_payload}),
      .src_wake(spm_miu_rsp_wake), .src_credit({spm_miu_rsp_s3_credit, spm_miu_rsp_s2_credit, spm_miu_rsp_s1_credit, spm_miu_rsp_s0_credit}), .src_stall({spm_miu_rsp_s3_stall, spm_miu_rsp_s2_stall, spm_miu_rsp_s1_stall, spm_miu_rsp_s0_stall}),
      .dst_valid({b_spm_miu_rsp_s3_valid, b_spm_miu_rsp_s2_valid, b_spm_miu_rsp_s1_valid, b_spm_miu_rsp_s0_valid}), .dst_payload({b_spm_miu_rsp_s3_payload, b_spm_miu_rsp_s2_payload, b_spm_miu_rsp_s1_payload, b_spm_miu_rsp_s0_payload}),
      .dst_wake(b_spm_miu_rsp_wake), .dst_credit({b_spm_miu_rsp_s3_credit, b_spm_miu_rsp_s2_credit, b_spm_miu_rsp_s1_credit, b_spm_miu_rsp_s0_credit}), .dst_stall({b_spm_miu_rsp_s3_stall, b_spm_miu_rsp_s2_stall, b_spm_miu_rsp_s1_stall, b_spm_miu_rsp_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({spm_miu_rsp_s3_tid, spm_miu_rsp_s2_tid, spm_miu_rsp_s1_tid, spm_miu_rsp_s0_tid}), .dst_tid({b_spm_miu_rsp_s3_tid, b_spm_miu_rsp_s2_tid, b_spm_miu_rsp_s1_tid, b_spm_miu_rsp_s0_tid})
`endif
    );
  end else begin : g_wire_spm_miu_rsp
    assign {b_spm_miu_rsp_s3_valid, b_spm_miu_rsp_s2_valid, b_spm_miu_rsp_s1_valid, b_spm_miu_rsp_s0_valid} = {spm_miu_rsp_s3_valid, spm_miu_rsp_s2_valid, spm_miu_rsp_s1_valid, spm_miu_rsp_s0_valid};
    assign {b_spm_miu_rsp_s3_payload, b_spm_miu_rsp_s2_payload, b_spm_miu_rsp_s1_payload, b_spm_miu_rsp_s0_payload} = {spm_miu_rsp_s3_payload, spm_miu_rsp_s2_payload, spm_miu_rsp_s1_payload, spm_miu_rsp_s0_payload};
    assign b_spm_miu_rsp_wake = spm_miu_rsp_wake;
    assign {spm_miu_rsp_s3_credit, spm_miu_rsp_s2_credit, spm_miu_rsp_s1_credit, spm_miu_rsp_s0_credit} = {b_spm_miu_rsp_s3_credit, b_spm_miu_rsp_s2_credit, b_spm_miu_rsp_s1_credit, b_spm_miu_rsp_s0_credit};
    assign {spm_miu_rsp_s3_stall, spm_miu_rsp_s2_stall, spm_miu_rsp_s1_stall, spm_miu_rsp_s0_stall} = {b_spm_miu_rsp_s3_stall, b_spm_miu_rsp_s2_stall, b_spm_miu_rsp_s1_stall, b_spm_miu_rsp_s0_stall};
`ifdef CCV_TRACE
    assign {b_spm_miu_rsp_s3_tid, b_spm_miu_rsp_s2_tid, b_spm_miu_rsp_s1_tid, b_spm_miu_rsp_s0_tid} = {spm_miu_rsp_s3_tid, spm_miu_rsp_s2_tid, spm_miu_rsp_s1_tid, spm_miu_rsp_s0_tid};
`endif
  end
  // ccv_miu_dcu_req, source end, no-flop (params/links.json no_flop)
  if (RPT_MIU_DCU_REQ > 0) begin : g_rpt_miu_dcu_req
    ccv_common_rpt #(.STAGES(RPT_MIU_DCU_REQ), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(1334), .LEAD_MASK(1334'h3fffffffffffffffffffe000ff)) u_rpt_miu_dcu_req (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_miu_dcu_req_s3_valid, b_miu_dcu_req_s2_valid, b_miu_dcu_req_s1_valid, b_miu_dcu_req_s0_valid}), .src_payload({b_miu_dcu_req_s3_payload, b_miu_dcu_req_s2_payload, b_miu_dcu_req_s1_payload, b_miu_dcu_req_s0_payload}),
      .src_wake(b_miu_dcu_req_wake), .src_credit({b_miu_dcu_req_s3_credit, b_miu_dcu_req_s2_credit, b_miu_dcu_req_s1_credit, b_miu_dcu_req_s0_credit}), .src_stall({b_miu_dcu_req_s3_stall, b_miu_dcu_req_s2_stall, b_miu_dcu_req_s1_stall, b_miu_dcu_req_s0_stall}),
      .dst_valid({miu_dcu_req_s3_valid, miu_dcu_req_s2_valid, miu_dcu_req_s1_valid, miu_dcu_req_s0_valid}), .dst_payload({miu_dcu_req_s3_payload, miu_dcu_req_s2_payload, miu_dcu_req_s1_payload, miu_dcu_req_s0_payload}),
      .dst_wake(miu_dcu_req_wake), .dst_credit({miu_dcu_req_s3_credit, miu_dcu_req_s2_credit, miu_dcu_req_s1_credit, miu_dcu_req_s0_credit}), .dst_stall({miu_dcu_req_s3_stall, miu_dcu_req_s2_stall, miu_dcu_req_s1_stall, miu_dcu_req_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({b_miu_dcu_req_s3_tid, b_miu_dcu_req_s2_tid, b_miu_dcu_req_s1_tid, b_miu_dcu_req_s0_tid}), .dst_tid({miu_dcu_req_s3_tid, miu_dcu_req_s2_tid, miu_dcu_req_s1_tid, miu_dcu_req_s0_tid})
`endif
    );
  end else begin : g_wire_miu_dcu_req
    assign {miu_dcu_req_s3_valid, miu_dcu_req_s2_valid, miu_dcu_req_s1_valid, miu_dcu_req_s0_valid} = {b_miu_dcu_req_s3_valid, b_miu_dcu_req_s2_valid, b_miu_dcu_req_s1_valid, b_miu_dcu_req_s0_valid};
    assign {miu_dcu_req_s3_payload, miu_dcu_req_s2_payload, miu_dcu_req_s1_payload, miu_dcu_req_s0_payload} = {b_miu_dcu_req_s3_payload, b_miu_dcu_req_s2_payload, b_miu_dcu_req_s1_payload, b_miu_dcu_req_s0_payload};
    assign miu_dcu_req_wake = b_miu_dcu_req_wake;
    assign {b_miu_dcu_req_s3_credit, b_miu_dcu_req_s2_credit, b_miu_dcu_req_s1_credit, b_miu_dcu_req_s0_credit} = {miu_dcu_req_s3_credit, miu_dcu_req_s2_credit, miu_dcu_req_s1_credit, miu_dcu_req_s0_credit};
    assign {b_miu_dcu_req_s3_stall, b_miu_dcu_req_s2_stall, b_miu_dcu_req_s1_stall, b_miu_dcu_req_s0_stall} = {miu_dcu_req_s3_stall, miu_dcu_req_s2_stall, miu_dcu_req_s1_stall, miu_dcu_req_s0_stall};
`ifdef CCV_TRACE
    assign {miu_dcu_req_s3_tid, miu_dcu_req_s2_tid, miu_dcu_req_s1_tid, miu_dcu_req_s0_tid} = {b_miu_dcu_req_s3_tid, b_miu_dcu_req_s2_tid, b_miu_dcu_req_s1_tid, b_miu_dcu_req_s0_tid};
`endif
  end
  // ccv_dcu_miu_rsp, destination end, no-flop (params/links.json no_flop)
  if (RPT_DCU_MIU_RSP > 0) begin : g_rpt_dcu_miu_rsp
    ccv_common_rpt #(.STAGES(RPT_DCU_MIU_RSP), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(1115), .LEAD_MASK(1115'hff)) u_rpt_dcu_miu_rsp (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({dcu_miu_rsp_s3_valid, dcu_miu_rsp_s2_valid, dcu_miu_rsp_s1_valid, dcu_miu_rsp_s0_valid}), .src_payload({dcu_miu_rsp_s3_payload, dcu_miu_rsp_s2_payload, dcu_miu_rsp_s1_payload, dcu_miu_rsp_s0_payload}),
      .src_wake(dcu_miu_rsp_wake), .src_credit({dcu_miu_rsp_s3_credit, dcu_miu_rsp_s2_credit, dcu_miu_rsp_s1_credit, dcu_miu_rsp_s0_credit}), .src_stall({dcu_miu_rsp_s3_stall, dcu_miu_rsp_s2_stall, dcu_miu_rsp_s1_stall, dcu_miu_rsp_s0_stall}),
      .dst_valid({b_dcu_miu_rsp_s3_valid, b_dcu_miu_rsp_s2_valid, b_dcu_miu_rsp_s1_valid, b_dcu_miu_rsp_s0_valid}), .dst_payload({b_dcu_miu_rsp_s3_payload, b_dcu_miu_rsp_s2_payload, b_dcu_miu_rsp_s1_payload, b_dcu_miu_rsp_s0_payload}),
      .dst_wake(b_dcu_miu_rsp_wake), .dst_credit({b_dcu_miu_rsp_s3_credit, b_dcu_miu_rsp_s2_credit, b_dcu_miu_rsp_s1_credit, b_dcu_miu_rsp_s0_credit}), .dst_stall({b_dcu_miu_rsp_s3_stall, b_dcu_miu_rsp_s2_stall, b_dcu_miu_rsp_s1_stall, b_dcu_miu_rsp_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({dcu_miu_rsp_s3_tid, dcu_miu_rsp_s2_tid, dcu_miu_rsp_s1_tid, dcu_miu_rsp_s0_tid}), .dst_tid({b_dcu_miu_rsp_s3_tid, b_dcu_miu_rsp_s2_tid, b_dcu_miu_rsp_s1_tid, b_dcu_miu_rsp_s0_tid})
`endif
    );
  end else begin : g_wire_dcu_miu_rsp
    assign {b_dcu_miu_rsp_s3_valid, b_dcu_miu_rsp_s2_valid, b_dcu_miu_rsp_s1_valid, b_dcu_miu_rsp_s0_valid} = {dcu_miu_rsp_s3_valid, dcu_miu_rsp_s2_valid, dcu_miu_rsp_s1_valid, dcu_miu_rsp_s0_valid};
    assign {b_dcu_miu_rsp_s3_payload, b_dcu_miu_rsp_s2_payload, b_dcu_miu_rsp_s1_payload, b_dcu_miu_rsp_s0_payload} = {dcu_miu_rsp_s3_payload, dcu_miu_rsp_s2_payload, dcu_miu_rsp_s1_payload, dcu_miu_rsp_s0_payload};
    assign b_dcu_miu_rsp_wake = dcu_miu_rsp_wake;
    assign {dcu_miu_rsp_s3_credit, dcu_miu_rsp_s2_credit, dcu_miu_rsp_s1_credit, dcu_miu_rsp_s0_credit} = {b_dcu_miu_rsp_s3_credit, b_dcu_miu_rsp_s2_credit, b_dcu_miu_rsp_s1_credit, b_dcu_miu_rsp_s0_credit};
    assign {dcu_miu_rsp_s3_stall, dcu_miu_rsp_s2_stall, dcu_miu_rsp_s1_stall, dcu_miu_rsp_s0_stall} = {b_dcu_miu_rsp_s3_stall, b_dcu_miu_rsp_s2_stall, b_dcu_miu_rsp_s1_stall, b_dcu_miu_rsp_s0_stall};
`ifdef CCV_TRACE
    assign {b_dcu_miu_rsp_s3_tid, b_dcu_miu_rsp_s2_tid, b_dcu_miu_rsp_s1_tid, b_dcu_miu_rsp_s0_tid} = {dcu_miu_rsp_s3_tid, dcu_miu_rsp_s2_tid, dcu_miu_rsp_s1_tid, dcu_miu_rsp_s0_tid};
`endif
  end
  // ccv_miu_fet_itlb, source end, no-flop (params/links.json no_flop)
  if (RPT_MIU_FET_ITLB > 0) begin : g_rpt_miu_fet_itlb
    ccv_common_rpt #(.STAGES(RPT_MIU_FET_ITLB), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(64)) u_rpt_miu_fet_itlb (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_miu_fet_itlb_valid}), .src_payload({b_miu_fet_itlb_payload}),
      .src_wake(b_miu_fet_itlb_wake), .src_credit({b_miu_fet_itlb_credit}), .src_stall({b_miu_fet_itlb_stall}),
      .dst_valid({miu_fet_itlb_valid}), .dst_payload({miu_fet_itlb_payload}),
      .dst_wake(miu_fet_itlb_wake), .dst_credit({miu_fet_itlb_credit}), .dst_stall({miu_fet_itlb_stall})
`ifdef CCV_TRACE
      , .src_tid({b_miu_fet_itlb_tid}), .dst_tid({miu_fet_itlb_tid})
`endif
    );
  end else begin : g_wire_miu_fet_itlb
    assign {miu_fet_itlb_valid} = {b_miu_fet_itlb_valid};
    assign {miu_fet_itlb_payload} = {b_miu_fet_itlb_payload};
    assign miu_fet_itlb_wake = b_miu_fet_itlb_wake;
    assign {b_miu_fet_itlb_credit} = {miu_fet_itlb_credit};
    assign {b_miu_fet_itlb_stall} = {miu_fet_itlb_stall};
`ifdef CCV_TRACE
    assign {miu_fet_itlb_tid} = {b_miu_fet_itlb_tid};
`endif
  end
  // ccv_fet_miu_itlb_req, destination end, no-flop (params/links.json no_flop)
  if (RPT_FET_MIU_ITLB_REQ > 0) begin : g_rpt_fet_miu_itlb_req
    ccv_common_rpt #(.STAGES(RPT_FET_MIU_ITLB_REQ), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(56)) u_rpt_fet_miu_itlb_req (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({fet_miu_itlb_req_valid}), .src_payload({fet_miu_itlb_req_payload}),
      .src_wake(fet_miu_itlb_req_wake), .src_credit({fet_miu_itlb_req_credit}), .src_stall({fet_miu_itlb_req_stall}),
      .dst_valid({b_fet_miu_itlb_req_valid}), .dst_payload({b_fet_miu_itlb_req_payload}),
      .dst_wake(b_fet_miu_itlb_req_wake), .dst_credit({b_fet_miu_itlb_req_credit}), .dst_stall({b_fet_miu_itlb_req_stall})
`ifdef CCV_TRACE
      , .src_tid({fet_miu_itlb_req_tid}), .dst_tid({b_fet_miu_itlb_req_tid})
`endif
    );
  end else begin : g_wire_fet_miu_itlb_req
    assign {b_fet_miu_itlb_req_valid} = {fet_miu_itlb_req_valid};
    assign {b_fet_miu_itlb_req_payload} = {fet_miu_itlb_req_payload};
    assign b_fet_miu_itlb_req_wake = fet_miu_itlb_req_wake;
    assign {fet_miu_itlb_req_credit} = {b_fet_miu_itlb_req_credit};
    assign {fet_miu_itlb_req_stall} = {b_fet_miu_itlb_req_stall};
`ifdef CCV_TRACE
    assign {b_fet_miu_itlb_req_tid} = {fet_miu_itlb_req_tid};
`endif
  end
  // ccv_miu_rau_ready, source end, no-flop (params/links.json no_flop)
  if (RPT_MIU_RAU_READY > 0) begin : g_rpt_miu_rau_ready
    ccv_common_rpt #(.STAGES(RPT_MIU_RAU_READY), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(5)) u_rpt_miu_rau_ready (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_miu_rau_ready_valid}), .src_payload({b_miu_rau_ready_payload}),
      .src_wake(b_miu_rau_ready_wake), .src_credit({b_miu_rau_ready_credit}), .src_stall({b_miu_rau_ready_stall}),
      .dst_valid({miu_rau_ready_valid}), .dst_payload({miu_rau_ready_payload}),
      .dst_wake(miu_rau_ready_wake), .dst_credit({miu_rau_ready_credit}), .dst_stall({miu_rau_ready_stall})
`ifdef CCV_TRACE
      , .src_tid({b_miu_rau_ready_tid}), .dst_tid({miu_rau_ready_tid})
`endif
    );
  end else begin : g_wire_miu_rau_ready
    assign {miu_rau_ready_valid} = {b_miu_rau_ready_valid};
    assign {miu_rau_ready_payload} = {b_miu_rau_ready_payload};
    assign miu_rau_ready_wake = b_miu_rau_ready_wake;
    assign {b_miu_rau_ready_credit} = {miu_rau_ready_credit};
    assign {b_miu_rau_ready_stall} = {miu_rau_ready_stall};
`ifdef CCV_TRACE
    assign {miu_rau_ready_tid} = {b_miu_rau_ready_tid};
`endif
  end
  // ccv_rau_miu_cta, destination end, no-flop (params/links.json no_flop)
  if (RPT_RAU_MIU_CTA > 0) begin : g_rpt_rau_miu_cta
    ccv_common_rpt #(.STAGES(RPT_RAU_MIU_CTA), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(277)) u_rpt_rau_miu_cta (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({rau_miu_cta_valid}), .src_payload({rau_miu_cta_payload}),
      .src_wake(rau_miu_cta_wake), .src_credit({rau_miu_cta_credit}), .src_stall({rau_miu_cta_stall}),
      .dst_valid({b_rau_miu_cta_valid}), .dst_payload({b_rau_miu_cta_payload}),
      .dst_wake(b_rau_miu_cta_wake), .dst_credit({b_rau_miu_cta_credit}), .dst_stall({b_rau_miu_cta_stall})
`ifdef CCV_TRACE
      , .src_tid({rau_miu_cta_tid}), .dst_tid({b_rau_miu_cta_tid})
`endif
    );
  end else begin : g_wire_rau_miu_cta
    assign {b_rau_miu_cta_valid} = {rau_miu_cta_valid};
    assign {b_rau_miu_cta_payload} = {rau_miu_cta_payload};
    assign b_rau_miu_cta_wake = rau_miu_cta_wake;
    assign {rau_miu_cta_credit} = {b_rau_miu_cta_credit};
    assign {rau_miu_cta_stall} = {b_rau_miu_cta_stall};
`ifdef CCV_TRACE
    assign {b_rau_miu_cta_tid} = {rau_miu_cta_tid};
`endif
  end
  // ccv_miu_rau_drain, source end, no-flop (params/links.json no_flop)
  if (RPT_MIU_RAU_DRAIN > 0) begin : g_rpt_miu_rau_drain
    ccv_common_rpt #(.STAGES(RPT_MIU_RAU_DRAIN), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(8)) u_rpt_miu_rau_drain (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_miu_rau_drain_valid}), .src_payload({b_miu_rau_drain_payload}),
      .src_wake(b_miu_rau_drain_wake), .src_credit({b_miu_rau_drain_credit}), .src_stall({b_miu_rau_drain_stall}),
      .dst_valid({miu_rau_drain_valid}), .dst_payload({miu_rau_drain_payload}),
      .dst_wake(miu_rau_drain_wake), .dst_credit({miu_rau_drain_credit}), .dst_stall({miu_rau_drain_stall})
`ifdef CCV_TRACE
      , .src_tid({b_miu_rau_drain_tid}), .dst_tid({miu_rau_drain_tid})
`endif
    );
  end else begin : g_wire_miu_rau_drain
    assign {miu_rau_drain_valid} = {b_miu_rau_drain_valid};
    assign {miu_rau_drain_payload} = {b_miu_rau_drain_payload};
    assign miu_rau_drain_wake = b_miu_rau_drain_wake;
    assign {b_miu_rau_drain_credit} = {miu_rau_drain_credit};
    assign {b_miu_rau_drain_stall} = {miu_rau_drain_stall};
`ifdef CCV_TRACE
    assign {miu_rau_drain_tid} = {b_miu_rau_drain_tid};
`endif
  end
  // ccv_cru_miu_inval, destination end, no-flop (params/links.json no_flop)
  if (RPT_CRU_MIU_INVAL > 0) begin : g_rpt_cru_miu_inval
    ccv_common_rpt #(.STAGES(RPT_CRU_MIU_INVAL), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(1)) u_rpt_cru_miu_inval (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({cru_miu_inval_valid}), .src_payload({cru_miu_inval_payload}),
      .src_wake(cru_miu_inval_wake), .src_credit({cru_miu_inval_credit}), .src_stall({cru_miu_inval_stall}),
      .dst_valid({b_cru_miu_inval_valid}), .dst_payload({b_cru_miu_inval_payload}),
      .dst_wake(b_cru_miu_inval_wake), .dst_credit({b_cru_miu_inval_credit}), .dst_stall({b_cru_miu_inval_stall})
`ifdef CCV_TRACE
      , .src_tid({cru_miu_inval_tid}), .dst_tid({b_cru_miu_inval_tid})
`endif
    );
  end else begin : g_wire_cru_miu_inval
    assign {b_cru_miu_inval_valid} = {cru_miu_inval_valid};
    assign {b_cru_miu_inval_payload} = {cru_miu_inval_payload};
    assign b_cru_miu_inval_wake = cru_miu_inval_wake;
    assign {cru_miu_inval_credit} = {b_cru_miu_inval_credit};
    assign {cru_miu_inval_stall} = {b_cru_miu_inval_stall};
`ifdef CCV_TRACE
    assign {b_cru_miu_inval_tid} = {cru_miu_inval_tid};
`endif
  end
  // ccv_miu_cru_inval_done, source end, no-flop (params/links.json no_flop)
  if (RPT_MIU_CRU_INVAL_DONE > 0) begin : g_rpt_miu_cru_inval_done
    ccv_common_rpt #(.STAGES(RPT_MIU_CRU_INVAL_DONE), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(1)) u_rpt_miu_cru_inval_done (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_miu_cru_inval_done_valid}), .src_payload({b_miu_cru_inval_done_payload}),
      .src_wake(b_miu_cru_inval_done_wake), .src_credit({b_miu_cru_inval_done_credit}), .src_stall({b_miu_cru_inval_done_stall}),
      .dst_valid({miu_cru_inval_done_valid}), .dst_payload({miu_cru_inval_done_payload}),
      .dst_wake(miu_cru_inval_done_wake), .dst_credit({miu_cru_inval_done_credit}), .dst_stall({miu_cru_inval_done_stall})
`ifdef CCV_TRACE
      , .src_tid({b_miu_cru_inval_done_tid}), .dst_tid({miu_cru_inval_done_tid})
`endif
    );
  end else begin : g_wire_miu_cru_inval_done
    assign {miu_cru_inval_done_valid} = {b_miu_cru_inval_done_valid};
    assign {miu_cru_inval_done_payload} = {b_miu_cru_inval_done_payload};
    assign miu_cru_inval_done_wake = b_miu_cru_inval_done_wake;
    assign {b_miu_cru_inval_done_credit} = {miu_cru_inval_done_credit};
    assign {b_miu_cru_inval_done_stall} = {miu_cru_inval_done_stall};
`ifdef CCV_TRACE
    assign {miu_cru_inval_done_tid} = {b_miu_cru_inval_done_tid};
`endif
  end
  // ccv_dcu_miu_fill_ntc, destination end, no-flop (params/links.json no_flop)
  if (RPT_DCU_MIU_FILL_NTC > 0) begin : g_rpt_dcu_miu_fill_ntc
    ccv_common_rpt #(.STAGES(RPT_DCU_MIU_FILL_NTC), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(8)) u_rpt_dcu_miu_fill_ntc (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({dcu_miu_fill_ntc_s3_valid, dcu_miu_fill_ntc_s2_valid, dcu_miu_fill_ntc_s1_valid, dcu_miu_fill_ntc_s0_valid}), .src_payload({dcu_miu_fill_ntc_s3_payload, dcu_miu_fill_ntc_s2_payload, dcu_miu_fill_ntc_s1_payload, dcu_miu_fill_ntc_s0_payload}),
      .src_wake(dcu_miu_fill_ntc_wake), .src_credit({dcu_miu_fill_ntc_s3_credit, dcu_miu_fill_ntc_s2_credit, dcu_miu_fill_ntc_s1_credit, dcu_miu_fill_ntc_s0_credit}), .src_stall({dcu_miu_fill_ntc_s3_stall, dcu_miu_fill_ntc_s2_stall, dcu_miu_fill_ntc_s1_stall, dcu_miu_fill_ntc_s0_stall}),
      .dst_valid({b_dcu_miu_fill_ntc_s3_valid, b_dcu_miu_fill_ntc_s2_valid, b_dcu_miu_fill_ntc_s1_valid, b_dcu_miu_fill_ntc_s0_valid}), .dst_payload({b_dcu_miu_fill_ntc_s3_payload, b_dcu_miu_fill_ntc_s2_payload, b_dcu_miu_fill_ntc_s1_payload, b_dcu_miu_fill_ntc_s0_payload}),
      .dst_wake(b_dcu_miu_fill_ntc_wake), .dst_credit({b_dcu_miu_fill_ntc_s3_credit, b_dcu_miu_fill_ntc_s2_credit, b_dcu_miu_fill_ntc_s1_credit, b_dcu_miu_fill_ntc_s0_credit}), .dst_stall({b_dcu_miu_fill_ntc_s3_stall, b_dcu_miu_fill_ntc_s2_stall, b_dcu_miu_fill_ntc_s1_stall, b_dcu_miu_fill_ntc_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({dcu_miu_fill_ntc_s3_tid, dcu_miu_fill_ntc_s2_tid, dcu_miu_fill_ntc_s1_tid, dcu_miu_fill_ntc_s0_tid}), .dst_tid({b_dcu_miu_fill_ntc_s3_tid, b_dcu_miu_fill_ntc_s2_tid, b_dcu_miu_fill_ntc_s1_tid, b_dcu_miu_fill_ntc_s0_tid})
`endif
    );
  end else begin : g_wire_dcu_miu_fill_ntc
    assign {b_dcu_miu_fill_ntc_s3_valid, b_dcu_miu_fill_ntc_s2_valid, b_dcu_miu_fill_ntc_s1_valid, b_dcu_miu_fill_ntc_s0_valid} = {dcu_miu_fill_ntc_s3_valid, dcu_miu_fill_ntc_s2_valid, dcu_miu_fill_ntc_s1_valid, dcu_miu_fill_ntc_s0_valid};
    assign {b_dcu_miu_fill_ntc_s3_payload, b_dcu_miu_fill_ntc_s2_payload, b_dcu_miu_fill_ntc_s1_payload, b_dcu_miu_fill_ntc_s0_payload} = {dcu_miu_fill_ntc_s3_payload, dcu_miu_fill_ntc_s2_payload, dcu_miu_fill_ntc_s1_payload, dcu_miu_fill_ntc_s0_payload};
    assign b_dcu_miu_fill_ntc_wake = dcu_miu_fill_ntc_wake;
    assign {dcu_miu_fill_ntc_s3_credit, dcu_miu_fill_ntc_s2_credit, dcu_miu_fill_ntc_s1_credit, dcu_miu_fill_ntc_s0_credit} = {b_dcu_miu_fill_ntc_s3_credit, b_dcu_miu_fill_ntc_s2_credit, b_dcu_miu_fill_ntc_s1_credit, b_dcu_miu_fill_ntc_s0_credit};
    assign {dcu_miu_fill_ntc_s3_stall, dcu_miu_fill_ntc_s2_stall, dcu_miu_fill_ntc_s1_stall, dcu_miu_fill_ntc_s0_stall} = {b_dcu_miu_fill_ntc_s3_stall, b_dcu_miu_fill_ntc_s2_stall, b_dcu_miu_fill_ntc_s1_stall, b_dcu_miu_fill_ntc_s0_stall};
`ifdef CCV_TRACE
    assign {b_dcu_miu_fill_ntc_s3_tid, b_dcu_miu_fill_ntc_s2_tid, b_dcu_miu_fill_ntc_s1_tid, b_dcu_miu_fill_ntc_s0_tid} = {dcu_miu_fill_ntc_s3_tid, dcu_miu_fill_ntc_s2_tid, dcu_miu_fill_ntc_s1_tid, dcu_miu_fill_ntc_s0_tid};
`endif
  end
  // ccv_dcu_miu_cred, destination end, no-flop (params/links.json no_flop)
  if (RPT_DCU_MIU_CRED > 0) begin : g_rpt_dcu_miu_cred
    ccv_common_rpt #(.STAGES(RPT_DCU_MIU_CRED), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(16)) u_rpt_dcu_miu_cred (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({dcu_miu_cred_valid}), .src_payload({dcu_miu_cred_payload}),
      .src_wake(dcu_miu_cred_wake), .src_credit({dcu_miu_cred_credit}), .src_stall({dcu_miu_cred_stall}),
      .dst_valid({b_dcu_miu_cred_valid}), .dst_payload({b_dcu_miu_cred_payload}),
      .dst_wake(b_dcu_miu_cred_wake), .dst_credit({b_dcu_miu_cred_credit}), .dst_stall({b_dcu_miu_cred_stall})
`ifdef CCV_TRACE
      , .src_tid({dcu_miu_cred_tid}), .dst_tid({b_dcu_miu_cred_tid})
`endif
    );
  end else begin : g_wire_dcu_miu_cred
    assign {b_dcu_miu_cred_valid} = {dcu_miu_cred_valid};
    assign {b_dcu_miu_cred_payload} = {dcu_miu_cred_payload};
    assign b_dcu_miu_cred_wake = dcu_miu_cred_wake;
    assign {dcu_miu_cred_credit} = {b_dcu_miu_cred_credit};
    assign {dcu_miu_cred_stall} = {b_dcu_miu_cred_stall};
`ifdef CCV_TRACE
    assign {b_dcu_miu_cred_tid} = {dcu_miu_cred_tid};
`endif
  end
  // ccv_miu_ooe_cmpl_hint, source end, no-flop (params/links.json no_flop)
  if (RPT_MIU_OOE_CMPL_HINT > 0) begin : g_rpt_miu_ooe_cmpl_hint
    ccv_common_rpt #(.STAGES(RPT_MIU_OOE_CMPL_HINT), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(4), .PAYLOAD_W(16)) u_rpt_miu_ooe_cmpl_hint (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_miu_ooe_cmpl_hint_s3_valid, b_miu_ooe_cmpl_hint_s2_valid, b_miu_ooe_cmpl_hint_s1_valid, b_miu_ooe_cmpl_hint_s0_valid}), .src_payload({b_miu_ooe_cmpl_hint_s3_payload, b_miu_ooe_cmpl_hint_s2_payload, b_miu_ooe_cmpl_hint_s1_payload, b_miu_ooe_cmpl_hint_s0_payload}),
      .src_wake(b_miu_ooe_cmpl_hint_wake), .src_credit({b_miu_ooe_cmpl_hint_s3_credit, b_miu_ooe_cmpl_hint_s2_credit, b_miu_ooe_cmpl_hint_s1_credit, b_miu_ooe_cmpl_hint_s0_credit}), .src_stall({b_miu_ooe_cmpl_hint_s3_stall, b_miu_ooe_cmpl_hint_s2_stall, b_miu_ooe_cmpl_hint_s1_stall, b_miu_ooe_cmpl_hint_s0_stall}),
      .dst_valid({miu_ooe_cmpl_hint_s3_valid, miu_ooe_cmpl_hint_s2_valid, miu_ooe_cmpl_hint_s1_valid, miu_ooe_cmpl_hint_s0_valid}), .dst_payload({miu_ooe_cmpl_hint_s3_payload, miu_ooe_cmpl_hint_s2_payload, miu_ooe_cmpl_hint_s1_payload, miu_ooe_cmpl_hint_s0_payload}),
      .dst_wake(miu_ooe_cmpl_hint_wake), .dst_credit({miu_ooe_cmpl_hint_s3_credit, miu_ooe_cmpl_hint_s2_credit, miu_ooe_cmpl_hint_s1_credit, miu_ooe_cmpl_hint_s0_credit}), .dst_stall({miu_ooe_cmpl_hint_s3_stall, miu_ooe_cmpl_hint_s2_stall, miu_ooe_cmpl_hint_s1_stall, miu_ooe_cmpl_hint_s0_stall})
`ifdef CCV_TRACE
      , .src_tid({b_miu_ooe_cmpl_hint_s3_tid, b_miu_ooe_cmpl_hint_s2_tid, b_miu_ooe_cmpl_hint_s1_tid, b_miu_ooe_cmpl_hint_s0_tid}), .dst_tid({miu_ooe_cmpl_hint_s3_tid, miu_ooe_cmpl_hint_s2_tid, miu_ooe_cmpl_hint_s1_tid, miu_ooe_cmpl_hint_s0_tid})
`endif
    );
  end else begin : g_wire_miu_ooe_cmpl_hint
    assign {miu_ooe_cmpl_hint_s3_valid, miu_ooe_cmpl_hint_s2_valid, miu_ooe_cmpl_hint_s1_valid, miu_ooe_cmpl_hint_s0_valid} = {b_miu_ooe_cmpl_hint_s3_valid, b_miu_ooe_cmpl_hint_s2_valid, b_miu_ooe_cmpl_hint_s1_valid, b_miu_ooe_cmpl_hint_s0_valid};
    assign {miu_ooe_cmpl_hint_s3_payload, miu_ooe_cmpl_hint_s2_payload, miu_ooe_cmpl_hint_s1_payload, miu_ooe_cmpl_hint_s0_payload} = {b_miu_ooe_cmpl_hint_s3_payload, b_miu_ooe_cmpl_hint_s2_payload, b_miu_ooe_cmpl_hint_s1_payload, b_miu_ooe_cmpl_hint_s0_payload};
    assign miu_ooe_cmpl_hint_wake = b_miu_ooe_cmpl_hint_wake;
    assign {b_miu_ooe_cmpl_hint_s3_credit, b_miu_ooe_cmpl_hint_s2_credit, b_miu_ooe_cmpl_hint_s1_credit, b_miu_ooe_cmpl_hint_s0_credit} = {miu_ooe_cmpl_hint_s3_credit, miu_ooe_cmpl_hint_s2_credit, miu_ooe_cmpl_hint_s1_credit, miu_ooe_cmpl_hint_s0_credit};
    assign {b_miu_ooe_cmpl_hint_s3_stall, b_miu_ooe_cmpl_hint_s2_stall, b_miu_ooe_cmpl_hint_s1_stall, b_miu_ooe_cmpl_hint_s0_stall} = {miu_ooe_cmpl_hint_s3_stall, miu_ooe_cmpl_hint_s2_stall, miu_ooe_cmpl_hint_s1_stall, miu_ooe_cmpl_hint_s0_stall};
`ifdef CCV_TRACE
    assign {miu_ooe_cmpl_hint_s3_tid, miu_ooe_cmpl_hint_s2_tid, miu_ooe_cmpl_hint_s1_tid, miu_ooe_cmpl_hint_s0_tid} = {b_miu_ooe_cmpl_hint_s3_tid, b_miu_ooe_cmpl_hint_s2_tid, b_miu_ooe_cmpl_hint_s1_tid, b_miu_ooe_cmpl_hint_s0_tid};
`endif
  end
endmodule
