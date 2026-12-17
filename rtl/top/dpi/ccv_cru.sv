// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// SV-HOSTED C++ for ccv_cru: the C++ skeleton's functional stub, run through DPI-C
// by sim/skel/dpi_host.cpp. Same module name and port list as the
// stub in rtl/top/stubs/ and the real RTL to come, so any mix of the
// three is a file-list change; tools/check-sv-hosted.sh builds the top
// from these alone and requires the run the C++ skeleton produces.
//
// At each edge of its clock: sample every channel signal (1295 bits,
// first port at the LSB), let the C++ block run its cycle, register
// what it drove (500 bits). Common-port outputs sit inactive, as in
// the stub. Simulation only, and only with the trace sideband: the
// C++ blocks carry trace identity on every message.
`include "ccv_interfaces.svh"

/* verilator lint_off UNUSEDSIGNAL */
module ccv_cru (
  `include "ccv_cru_ports.svh"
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
  import "DPI-C" context function void ccv_dpi_cycle_cru(
    input int h, input longint cyc, input bit rst,
    input bit [1294:0] sample, output bit [499:0] drive);

  int h;
  bit skew;              // negative control: one extra register
  longint cyc;
  bit [499:0] drv, q, q2;
  initial begin
    cyc = 0;
    h = ccv_dpi_register($sformatf("%m"));
    skew = ccv_dpi_skew(h);
  end
  // On the gate's clock, as a real block runs. No C++ block sleeps
  // yet (Q-33), so the gate is tied open and gclk is core_clk's
  // edges through the ctech ICG.
  always @(posedge gclk) begin
    ccv_dpi_cycle_cru(h, cyc, !rst_n, {
      miu_cru_inval_done_tid, miu_cru_inval_done_stall, miu_cru_inval_done_credit,
      miu_cru_inval_done_payload, miu_cru_inval_done_valid, cru_miu_inval_tid,
      cru_miu_inval_stall, cru_miu_inval_credit, cru_miu_inval_payload,
      cru_miu_inval_valid, fet_cru_inval_done_tid, fet_cru_inval_done_stall,
      fet_cru_inval_done_credit, fet_cru_inval_done_payload, fet_cru_inval_done_valid,
      cru_fet_inval_tid, cru_fet_inval_stall, cru_fet_inval_credit,
      cru_fet_inval_payload, cru_fet_inval_valid, rau_cru_grid_evt_tid,
      rau_cru_grid_evt_stall, rau_cru_grid_evt_credit, rau_cru_grid_evt_payload,
      rau_cru_grid_evt_valid, cru_rau_grid_tid, cru_rau_grid_stall,
      cru_rau_grid_credit, cru_rau_grid_payload, cru_rau_grid_valid,
      cru_rau_cfg_tid, cru_rau_cfg_stall, cru_rau_cfg_credit,
      cru_rau_cfg_payload, cru_rau_cfg_valid, pca_cru_err_tid,
      pca_cru_err_stall, pca_cru_err_credit, pca_cru_err_payload,
      pca_cru_err_valid, dcu_cru_cfg_rsp_tid, dcu_cru_cfg_rsp_stall,
      dcu_cru_cfg_rsp_credit, dcu_cru_cfg_rsp_payload, dcu_cru_cfg_rsp_valid,
      cru_dcu_cfg_tid, cru_dcu_cfg_stall, cru_dcu_cfg_credit,
      cru_dcu_cfg_payload, cru_dcu_cfg_valid, dcu_cru_err_tid,
      dcu_cru_err_stall, dcu_cru_err_credit, dcu_cru_err_payload,
      dcu_cru_err_valid, ooe_cru_fault_tid, ooe_cru_fault_stall,
      ooe_cru_fault_credit, ooe_cru_fault_payload, ooe_cru_fault_valid,
      syu_cru_wait_tid, syu_cru_wait_stall, syu_cru_wait_credit,
      syu_cru_wait_payload, syu_cru_wait_valid, host_irq,
      cru_twake_id, cru_twake_valid
    }, drv);
    q <= drv;
    q2 <= q;
    cyc <= cyc + 1;
  end
  assign {
    miu_cru_inval_done_stall, miu_cru_inval_done_credit, cru_miu_inval_tid,
    cru_miu_inval_payload, cru_miu_inval_valid, fet_cru_inval_done_stall,
    fet_cru_inval_done_credit, cru_fet_inval_tid, cru_fet_inval_payload,
    cru_fet_inval_valid, rau_cru_grid_evt_stall, rau_cru_grid_evt_credit,
    cru_rau_grid_tid, cru_rau_grid_payload, cru_rau_grid_valid,
    cru_rau_cfg_tid, cru_rau_cfg_payload, cru_rau_cfg_valid,
    pca_cru_err_stall, pca_cru_err_credit, dcu_cru_cfg_rsp_stall,
    dcu_cru_cfg_rsp_credit, cru_dcu_cfg_tid, cru_dcu_cfg_payload,
    cru_dcu_cfg_valid, dcu_cru_err_stall, dcu_cru_err_credit,
    ooe_cru_fault_stall, ooe_cru_fault_credit, syu_cru_wait_stall,
    syu_cru_wait_credit, host_irq, cru_twake_id,
    cru_twake_valid
  } = skew ? q2 : q;
`endif
  assign csr_valids = '0;
  assign csr_reqs = '0;
  assign csr_rsp = '0;
  assign csr_credit = '0;
  assign cru_dcu_cfg_wake = '0;
  assign cru_rau_cfg_wake = '0;
  assign cru_rau_grid_wake = '0;
  assign cru_fet_inval_wake = '0;
  assign cru_miu_inval_wake = '0;
endmodule
/* verilator lint_on UNUSEDSIGNAL */
