// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// SV-HOSTED C++ for ccv_rau: the C++ skeleton's functional stub, run through DPI-C
// by sim/skel/dpi_host.cpp. Same module name and port list as the
// stub in rtl/top/stubs/ and the real RTL to come, so any mix of the
// three is a file-list change; tools/check-sv-hosted.sh builds the top
// from these alone and requires the run the C++ skeleton produces.
//
// At each edge of its clock: sample every channel signal (2370 bits,
// first port at the LSB), let the C++ block run its cycle, register
// what it drove (1484 bits). Common-port outputs sit inactive, as in
// the stub. Simulation only, and only with the trace sideband: the
// C++ blocks carry trace identity on every message.
`include "ccv_interfaces.svh"

/* verilator lint_off UNUSEDSIGNAL */
module ccv_rau (
  `include "ccv_rau_ports.svh"
);
  // The block's clock gate: ctech ICG, sleep policy, wake path. Tied
  // never to close -- cg_override -- until the block has idle logic;
  // then these ties become its quiesced, stalled and wake. quiesced:
  // a C++ block's idleness is not visible here.
  // The thresholds and the override are CSRs (Q-47): tied to their
  // reset values until the block decodes its own.
  localparam int CG_HW = ccv_prov_pkg::CCV_CG_HYST_W;
  logic gclk, cg_gated;
  ccv_common_clk u_cg (
    .clk         (core_clk),
    .rst_n       (rst_n),
    .quiesced    (1'b0),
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
`ifndef CCV_TRACE
  // Refused at elaboration: without _tid there is no identity to carry.
  ccv_sv_hosted_needs_CCV_TRACE u_needs_trace ();
`else
  import "DPI-C" context function int ccv_dpi_register(input string path);
  import "DPI-C" function bit ccv_dpi_skew(input int h);
  import "DPI-C" context function void ccv_dpi_cycle_rau(
    input int h, input longint cyc, input bit rst,
    input bit [2369:0] sample, output bit [1483:0] drive);

  int h;
  bit skew;              // negative control: one extra register
  longint cyc;
  bit [1483:0] drv, q, q2;
  initial begin
    cyc = 0;
    h = ccv_dpi_register($sformatf("%m"));
    skew = ccv_dpi_skew(h);
  end
  // On the gate's clock, as a real block runs. No C++ block sleeps
  // yet (Q-33), so the gate is tied open and gclk is core_clk's
  // edges through the ctech ICG.
  always @(posedge gclk) begin
    ccv_dpi_cycle_rau(h, cyc, !rst_n, {
      miu_rau_drain_tid, miu_rau_drain_stall, miu_rau_drain_credit,
      miu_rau_drain_payload, miu_rau_drain_valid, spm_rau_zero_done_tid,
      spm_rau_zero_done_stall, spm_rau_zero_done_credit, spm_rau_zero_done_payload,
      spm_rau_zero_done_valid, rau_spm_zero_tid, rau_spm_zero_stall,
      rau_spm_zero_credit, rau_spm_zero_payload, rau_spm_zero_valid,
      rau_cru_grid_evt_tid, rau_cru_grid_evt_stall, rau_cru_grid_evt_credit,
      rau_cru_grid_evt_payload, rau_cru_grid_evt_valid, cru_rau_grid_tid,
      cru_rau_grid_stall, cru_rau_grid_credit, cru_rau_grid_payload,
      cru_rau_grid_valid, cru_rau_cfg_tid, cru_rau_cfg_stall,
      cru_rau_cfg_credit, cru_rau_cfg_payload, cru_rau_cfg_valid,
      rau_syu_alloc_tid, rau_syu_alloc_stall, rau_syu_alloc_credit,
      rau_syu_alloc_payload, rau_syu_alloc_valid, syu_rau_ready_tid,
      syu_rau_ready_stall, syu_rau_ready_credit, syu_rau_ready_payload,
      syu_rau_ready_valid, rau_miu_cta_tid, rau_miu_cta_stall,
      rau_miu_cta_credit, rau_miu_cta_payload, rau_miu_cta_valid,
      miu_rau_ready_tid, miu_rau_ready_stall, miu_rau_ready_credit,
      miu_rau_ready_payload, miu_rau_ready_valid, rau_pca_mig_tid,
      rau_pca_mig_stall, rau_pca_mig_credit, rau_pca_mig_payload,
      rau_pca_mig_valid, pca_rau_mig_done_tid, pca_rau_mig_done_stall,
      pca_rau_mig_done_credit, pca_rau_mig_done_payload, pca_rau_mig_done_valid,
      rau_fet_mig_tid, rau_fet_mig_stall, rau_fet_mig_credit,
      rau_fet_mig_payload, rau_fet_mig_valid, rau_rcu_mig_tid,
      rau_rcu_mig_stall, rau_rcu_mig_credit, rau_rcu_mig_payload,
      rau_rcu_mig_valid, ooe_rau_drained_tid, ooe_rau_drained_stall,
      ooe_rau_drained_credit, ooe_rau_drained_payload, ooe_rau_drained_valid,
      rau_ooe_demote_tid, rau_ooe_demote_stall, rau_ooe_demote_credit,
      rau_ooe_demote_payload, rau_ooe_demote_valid, ooe_rau_status_tid,
      ooe_rau_status_stall, ooe_rau_status_credit, ooe_rau_status_payload,
      ooe_rau_status_valid, rau_ooe_alloc_tid, rau_ooe_alloc_stall,
      rau_ooe_alloc_credit, rau_ooe_alloc_payload, rau_ooe_alloc_valid,
      rau_fet_launch_tid, rau_fet_launch_stall, rau_fet_launch_credit,
      rau_fet_launch_payload, rau_fet_launch_valid, rau_dcu_clr,
      cru_twake_id, cru_twake_valid, dcu_mwake_id,
      dcu_mwake_valid, kill_ack_epochs, kill_acks,
      kill_epoch, kill_warp_mask_syu, kill_warp_mask,
      kill_valid
    }, drv);
    q <= drv;
    q2 <= q;
    cyc <= cyc + 1;
  end
  assign {
    miu_rau_drain_stall, miu_rau_drain_credit, spm_rau_zero_done_stall,
    spm_rau_zero_done_credit, rau_spm_zero_tid, rau_spm_zero_payload,
    rau_spm_zero_valid, rau_cru_grid_evt_tid, rau_cru_grid_evt_payload,
    rau_cru_grid_evt_valid, cru_rau_grid_stall, cru_rau_grid_credit,
    cru_rau_cfg_stall, cru_rau_cfg_credit, rau_syu_alloc_tid,
    rau_syu_alloc_payload, rau_syu_alloc_valid, syu_rau_ready_stall,
    syu_rau_ready_credit, rau_miu_cta_tid, rau_miu_cta_payload,
    rau_miu_cta_valid, miu_rau_ready_stall, miu_rau_ready_credit,
    rau_pca_mig_tid, rau_pca_mig_payload, rau_pca_mig_valid,
    pca_rau_mig_done_stall, pca_rau_mig_done_credit, rau_fet_mig_tid,
    rau_fet_mig_payload, rau_fet_mig_valid, rau_rcu_mig_tid,
    rau_rcu_mig_payload, rau_rcu_mig_valid, ooe_rau_drained_stall,
    ooe_rau_drained_credit, rau_ooe_demote_tid, rau_ooe_demote_payload,
    rau_ooe_demote_valid, ooe_rau_status_stall, ooe_rau_status_credit,
    rau_ooe_alloc_tid, rau_ooe_alloc_payload, rau_ooe_alloc_valid,
    rau_fet_launch_tid, rau_fet_launch_payload, rau_fet_launch_valid,
    rau_dcu_clr, kill_epoch, kill_warp_mask_syu,
    kill_warp_mask, kill_valid
  } = skew ? q2 : q;
`endif
  assign csr_rsp = '0;
  assign csr_credit = '0;
  assign rau_fet_launch_wake = '0;
  assign rau_ooe_alloc_wake = '0;
  assign rau_ooe_demote_wake = '0;
  assign rau_rcu_mig_wake = '0;
  assign rau_fet_mig_wake = '0;
  assign rau_pca_mig_wake = '0;
  assign rau_miu_cta_wake = '0;
  assign rau_syu_alloc_wake = '0;
  assign rau_cru_grid_evt_wake = '0;
  assign rau_spm_zero_wake = '0;
endmodule
/* verilator lint_on UNUSEDSIGNAL */
