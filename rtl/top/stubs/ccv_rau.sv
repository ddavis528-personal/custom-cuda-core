// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// STUB for ccv_rau: never sends, never consumes, never stalls.
// That is protocol-legal on every channel -- no valid means no
// credit is owed -- so the top elaborates and simulates with every
// checker quiet. Common-port handshakes (kill, CSR) have no
// specified semantics yet, so outputs sit at their inactive value.
// It has its clock gate all the same, tied open, and clk_gated is
// that gate's own report (docs/clock-gate.md).
//
// Replaced at 4c by real RTL with the SAME module name, including
// the same generated port list; the swap is a file-list change.
`include "ccv_interfaces.svh"

// A stub reads none of its inputs, by definition.
/* verilator lint_off UNUSEDSIGNAL */
module ccv_rau (
  `include "ccv_rau_ports.svh"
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
  assign kill_valid = '0;
  assign kill_warp_mask = '0;
  assign kill_epoch = '0;
  assign rau_dcu_clr = '0;
  assign csr_rsp = '0;
  assign csr_credit = '0;
  assign rau_fet_launch_valid = '0;
  assign rau_fet_launch_payload = '0;
  assign rau_fet_launch_wake = '0;
`ifdef CCV_TRACE
  assign rau_fet_launch_tid = '0;
`endif
  assign rau_ooe_alloc_valid = '0;
  assign rau_ooe_alloc_payload = '0;
  assign rau_ooe_alloc_wake = '0;
`ifdef CCV_TRACE
  assign rau_ooe_alloc_tid = '0;
`endif
  assign ooe_rau_status_credit = '0;
  assign ooe_rau_status_stall = '0;
  assign rau_ooe_demote_valid = '0;
  assign rau_ooe_demote_payload = '0;
  assign rau_ooe_demote_wake = '0;
`ifdef CCV_TRACE
  assign rau_ooe_demote_tid = '0;
`endif
  assign ooe_rau_drained_credit = '0;
  assign ooe_rau_drained_stall = '0;
  assign rau_rcu_mig_valid = '0;
  assign rau_rcu_mig_payload = '0;
  assign rau_rcu_mig_wake = '0;
`ifdef CCV_TRACE
  assign rau_rcu_mig_tid = '0;
`endif
  assign rau_fet_mig_valid = '0;
  assign rau_fet_mig_payload = '0;
  assign rau_fet_mig_wake = '0;
`ifdef CCV_TRACE
  assign rau_fet_mig_tid = '0;
`endif
  assign pca_rau_mig_done_credit = '0;
  assign pca_rau_mig_done_stall = '0;
  assign rau_pca_mig_valid = '0;
  assign rau_pca_mig_payload = '0;
  assign rau_pca_mig_wake = '0;
`ifdef CCV_TRACE
  assign rau_pca_mig_tid = '0;
`endif
  assign miu_rau_ready_credit = '0;
  assign miu_rau_ready_stall = '0;
  assign rau_miu_cta_valid = '0;
  assign rau_miu_cta_payload = '0;
  assign rau_miu_cta_wake = '0;
`ifdef CCV_TRACE
  assign rau_miu_cta_tid = '0;
`endif
  assign syu_rau_ready_credit = '0;
  assign syu_rau_ready_stall = '0;
  assign rau_syu_alloc_valid = '0;
  assign rau_syu_alloc_payload = '0;
  assign rau_syu_alloc_wake = '0;
`ifdef CCV_TRACE
  assign rau_syu_alloc_tid = '0;
`endif
  assign cru_rau_cfg_credit = '0;
  assign cru_rau_cfg_stall = '0;
  assign cru_rau_grid_credit = '0;
  assign cru_rau_grid_stall = '0;
  assign rau_cru_grid_evt_valid = '0;
  assign rau_cru_grid_evt_payload = '0;
  assign rau_cru_grid_evt_wake = '0;
`ifdef CCV_TRACE
  assign rau_cru_grid_evt_tid = '0;
`endif
  assign rau_spm_zero_valid = '0;
  assign rau_spm_zero_payload = '0;
  assign rau_spm_zero_wake = '0;
`ifdef CCV_TRACE
  assign rau_spm_zero_tid = '0;
`endif
  assign spm_rau_zero_done_credit = '0;
  assign spm_rau_zero_done_stall = '0;
  assign miu_rau_drain_credit = '0;
  assign miu_rau_drain_stall = '0;
endmodule
/* verilator lint_on UNUSEDSIGNAL */
