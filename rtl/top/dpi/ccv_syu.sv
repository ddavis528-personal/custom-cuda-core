// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// SV-HOSTED C++ for ccv_syu: the C++ skeleton's functional stub, run through DPI-C
// by sim/skel/dpi_host.cpp. Same module name and port list as the
// stub in rtl/top/stubs/ and the real RTL to come, so any mix of the
// three is a file-list change; tools/check-sv-hosted.sh builds the top
// from these alone and requires the run the C++ skeleton produces.
//
// At each edge of its clock: sample every channel signal (706 bits,
// first port at the LSB), let the C++ block run its cycle, register
// what it drove (351 bits). Common-port outputs sit inactive, as in
// the stub. Simulation only, and only with the trace sideband: the
// C++ blocks carry trace identity on every message.
`include "ccv_interfaces.svh"

/* verilator lint_off UNUSEDSIGNAL */
module ccv_syu (
  `include "ccv_syu_ports.svh"
  `include "ccv_syu_bist_ports.svh"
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
  import "DPI-C" context function void ccv_dpi_cycle_syu(
    input int h, input longint cyc, input bit rst,
    input bit [705:0] sample, output bit [350:0] drive);

  int h;
  bit skew;              // negative control: one extra register
  longint cyc;
  bit [350:0] drv, q, q2;
  initial begin
    cyc = 0;
    h = ccv_dpi_register($sformatf("%m"));
    skew = ccv_dpi_skew(h);
  end
  // On the gate's clock, as a real block runs. No C++ block sleeps
  // yet (Q-33), so the gate is tied open and gclk is core_clk's
  // edges through the ctech ICG.
  always @(posedge gclk) begin
    ccv_dpi_cycle_syu(h, cyc, !rst_n, {
      rau_syu_alloc_tid, rau_syu_alloc_stall, rau_syu_alloc_credit,
      rau_syu_alloc_payload, rau_syu_alloc_valid, syu_cru_wait_tid,
      syu_cru_wait_stall, syu_cru_wait_credit, syu_cru_wait_payload,
      syu_cru_wait_valid, syu_rau_ready_tid, syu_rau_ready_stall,
      syu_rau_ready_credit, syu_rau_ready_payload, syu_rau_ready_valid,
      syu_fet_rel_tid, syu_fet_rel_stall, syu_fet_rel_credit,
      syu_fet_rel_payload, syu_fet_rel_valid, syu_ooe_rel_tid,
      syu_ooe_rel_stall, syu_ooe_rel_credit, syu_ooe_rel_payload,
      syu_ooe_rel_valid, ooe_syu_bar_tid, ooe_syu_bar_stall,
      ooe_syu_bar_credit, ooe_syu_bar_payload, ooe_syu_bar_valid,
      cru_twake_id, cru_twake_valid, dcu_mwake_id,
      dcu_mwake_valid, kill_ack_epoch, kill_ack,
      kill_epoch, kill_warp_mask, kill_valid
    }, drv);
    q <= drv;
    q2 <= q;
    cyc <= cyc + 1;
  end
  assign {
    rau_syu_alloc_stall, rau_syu_alloc_credit, syu_cru_wait_tid,
    syu_cru_wait_payload, syu_cru_wait_valid, syu_rau_ready_tid,
    syu_rau_ready_payload, syu_rau_ready_valid, syu_fet_rel_tid,
    syu_fet_rel_payload, syu_fet_rel_valid, syu_ooe_rel_tid,
    syu_ooe_rel_payload, syu_ooe_rel_valid, ooe_syu_bar_stall,
    ooe_syu_bar_credit, kill_ack_epoch, kill_ack
  } = skew ? q2 : q;
`endif
  assign csr_rsp = '0;
  assign csr_credit = '0;
  assign syu_ooe_rel_wake = '0;
  assign syu_fet_rel_wake = '0;
  assign syu_rau_ready_wake = '0;
  assign syu_cru_wait_wake = '0;
endmodule
/* verilator lint_on UNUSEDSIGNAL */
