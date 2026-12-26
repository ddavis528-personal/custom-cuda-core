// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// STUB for ccv_fet: never sends, never consumes, never stalls.
// That is protocol-legal on every channel -- no valid means no
// credit is owed -- so the top elaborates and simulates with every
// checker quiet. Common-port handshakes (kill, CSR) have no
// specified semantics yet, so outputs sit at their inactive value;
// the CSR slot alone is answered, by the common header (TI-823).
// It has its clock gate all the same, tied open, and clk_gated is
// that gate's own report (docs/clock-gate.md).
//
// Replaced at 4c by real RTL with the SAME module name, including
// the same generated port list; the swap is a file-list change.
`include "ccv_interfaces.svh"
`include "ccv_csr_pkg.sv"

// A stub reads none of its inputs, by definition.
/* verilator lint_off UNUSEDSIGNAL */
module ccv_fet (
  `include "ccv_fet_ports.svh"
);
  // The block's clock gate: ctech ICG, sleep policy, wake path. Tied
  // never to close -- cg_override -- until the block has idle logic;
  // then these ties become its quiesced, stalled and wake. quiesced:
  // a stub holds nothing, so it is always quiesced.
  // The thresholds and the override are CSRs (Q-47): tied to their
  // reset values until the block decodes its own.
  localparam int CG_HW = ccv_prov_pkg::CCV_CG_HYST_W;
  logic gclk, cg_gated;
  ccv_common_clk u_cg (
    .clk         (core_clk),
    .rst_n       (rst_n),
    .quiesced    (1'b1),
    .stalled     (1'b0),
    .hyst_quiesce(CG_HW'(ccv_prov_pkg::CCV_CG_HYST_QUIESCE)),
    .hyst_stall  (CG_HW'(ccv_prov_pkg::CCV_CG_HYST_STALL)),
    .wake        (1'b0),
    .cg_override (1'b1),
    .te          (1'b0),
    .gclk        (gclk),
    .gated       (cg_gated)
  );
`ifdef CCV_CHECK
  assign clk_gated = cg_gated;
`endif
  // The CSR header: words 0-3 of the slot, the rest an err (OWN = 0).
  localparam int HDR_HW = ccv_csr_pkg::CSR_HDR_CG_CTRL_HYST_QUIESCE_W;
  logic hdr_own_v, hdr_cg_override;
  logic [ccv_prelim_pkg::CCV_L_W_CSR_WORD+ccv_params_pkg::CCV_W_CSR:0] hdr_own_req;
  logic [HDR_HW-1:0] hdr_hyst_quiesce, hdr_hyst_stall;
  ccv_common_csr_hdr #(
    .BLK_TYPE(ccv_csr_pkg::CSR_TYPE_FET),
    .INST    (0),
    .CG_LIVE (1'b1),
    .OWN     (1'b0)
  ) u_csr_hdr (
    .clk         (gclk),
    .rst_n       (rst_n),
    .csr_valid   (csr_valid),
    .csr_req     (csr_req),
    .csr_rsp     (csr_rsp),
    .csr_credit  (csr_credit),
    .own_v       (hdr_own_v),
    .own_req     (hdr_own_req),
    .own_done    (1'b0),
    .own_rdata   ('0),
    .own_err     (1'b0),
    .idle        (1'b1),
    .cg_override (hdr_cg_override),
    .hyst_quiesce(hdr_hyst_quiesce),
    .hyst_stall  (hdr_hyst_stall)
  );
  assign kill_ack = '0;
  assign kill_ack_epoch = '0;
  assign fet_dec_instr_s0_valid = '0;
  assign fet_dec_instr_s0_payload = '0;
  assign fet_dec_instr_s1_valid = '0;
  assign fet_dec_instr_s1_payload = '0;
  assign fet_dec_instr_s2_valid = '0;
  assign fet_dec_instr_s2_payload = '0;
  assign fet_dec_instr_s3_valid = '0;
  assign fet_dec_instr_s3_payload = '0;
  assign fet_dec_instr_s4_valid = '0;
  assign fet_dec_instr_s4_payload = '0;
  assign fet_dec_instr_s5_valid = '0;
  assign fet_dec_instr_s5_payload = '0;
  assign fet_dec_instr_s6_valid = '0;
  assign fet_dec_instr_s6_payload = '0;
  assign fet_dec_instr_s7_valid = '0;
  assign fet_dec_instr_s7_payload = '0;
  assign fet_dec_instr_wake = '0;
`ifdef CCV_TRACE
  assign fet_dec_instr_s0_tid = '0;
`endif
`ifdef CCV_TRACE
  assign fet_dec_instr_s1_tid = '0;
`endif
`ifdef CCV_TRACE
  assign fet_dec_instr_s2_tid = '0;
`endif
`ifdef CCV_TRACE
  assign fet_dec_instr_s3_tid = '0;
`endif
`ifdef CCV_TRACE
  assign fet_dec_instr_s4_tid = '0;
`endif
`ifdef CCV_TRACE
  assign fet_dec_instr_s5_tid = '0;
`endif
`ifdef CCV_TRACE
  assign fet_dec_instr_s6_tid = '0;
`endif
`ifdef CCV_TRACE
  assign fet_dec_instr_s7_tid = '0;
`endif
  assign ooe_fet_decq_credit_s0_credit = '0;
  assign ooe_fet_decq_credit_s0_stall = '0;
  assign ooe_fet_decq_credit_s1_credit = '0;
  assign ooe_fet_decq_credit_s1_stall = '0;
  assign ooe_fet_decq_credit_s2_credit = '0;
  assign ooe_fet_decq_credit_s2_stall = '0;
  assign ooe_fet_decq_credit_s3_credit = '0;
  assign ooe_fet_decq_credit_s3_stall = '0;
  assign ooe_fet_redirect_credit = '0;
  assign ooe_fet_redirect_stall = '0;
  assign ooe_fet_ckpt_free_credit = '0;
  assign ooe_fet_ckpt_free_stall = '0;
  assign fet_ooe_ptgt_s0_valid = '0;
  assign fet_ooe_ptgt_s0_payload = '0;
  assign fet_ooe_ptgt_s1_valid = '0;
  assign fet_ooe_ptgt_s1_payload = '0;
  assign fet_ooe_ptgt_s2_valid = '0;
  assign fet_ooe_ptgt_s2_payload = '0;
  assign fet_ooe_ptgt_s3_valid = '0;
  assign fet_ooe_ptgt_s3_payload = '0;
  assign fet_ooe_ptgt_wake = '0;
`ifdef CCV_TRACE
  assign fet_ooe_ptgt_s0_tid = '0;
`endif
`ifdef CCV_TRACE
  assign fet_ooe_ptgt_s1_tid = '0;
`endif
`ifdef CCV_TRACE
  assign fet_ooe_ptgt_s2_tid = '0;
`endif
`ifdef CCV_TRACE
  assign fet_ooe_ptgt_s3_tid = '0;
`endif
  assign fet_mlc_ifill_valid = '0;
  assign fet_mlc_ifill_payload = '0;
  assign fet_mlc_ifill_wake = '0;
`ifdef CCV_TRACE
  assign fet_mlc_ifill_tid = '0;
`endif
  assign mlc_fet_ifill_rsp_credit = '0;
  assign mlc_fet_ifill_rsp_stall = '0;
  assign miu_fet_itlb_credit = '0;
  assign miu_fet_itlb_stall = '0;
  assign fet_miu_itlb_req_valid = '0;
  assign fet_miu_itlb_req_payload = '0;
  assign fet_miu_itlb_req_wake = '0;
`ifdef CCV_TRACE
  assign fet_miu_itlb_req_tid = '0;
`endif
  assign rau_fet_launch_credit = '0;
  assign rau_fet_launch_stall = '0;
  assign fet_pca_mig_valid = '0;
  assign fet_pca_mig_payload = '0;
  assign fet_pca_mig_wake = '0;
`ifdef CCV_TRACE
  assign fet_pca_mig_tid = '0;
`endif
  assign pca_fet_mig_credit = '0;
  assign pca_fet_mig_stall = '0;
  assign rau_fet_mig_credit = '0;
  assign rau_fet_mig_stall = '0;
  assign syu_fet_rel_credit = '0;
  assign syu_fet_rel_stall = '0;
  assign cru_fet_inval_credit = '0;
  assign cru_fet_inval_stall = '0;
  assign fet_cru_inval_done_valid = '0;
  assign fet_cru_inval_done_payload = '0;
  assign fet_cru_inval_done_wake = '0;
`ifdef CCV_TRACE
  assign fet_cru_inval_done_tid = '0;
`endif
endmodule
/* verilator lint_on UNUSEDSIGNAL */
