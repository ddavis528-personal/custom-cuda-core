// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// SV-HOSTED C++ for ccv_miu: the C++ skeleton's functional stub, run through DPI-C
// by sim/skel/dpi_host.cpp. Same module name and port list as the
// stub in rtl/top/stubs/ and the real RTL to come, so any mix of the
// three is a file-list change; tools/check-sv-hosted.sh builds the top
// from these alone and requires the run the C++ skeleton produces.
//
// At each edge of its clock: sample every channel signal (41391 bits,
// first port at the LSB), let the C++ block run its cycle, register
// what it drove (17525 bits). Common-port outputs sit inactive, as in
// the stub. Simulation only, and only with the trace sideband: the
// C++ blocks carry trace identity on every message.
`include "ccv_interfaces.svh"

/* verilator lint_off UNUSEDSIGNAL */
module ccv_miu (
  `include "ccv_miu_ports.svh"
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
  import "DPI-C" context function void ccv_dpi_cycle_miu(
    input int h, input longint cyc, input bit rst,
    input bit [41390:0] sample, output bit [17524:0] drive);

  int h;
  bit skew;              // negative control: one extra register
  longint cyc;
  bit [17524:0] drv, q, q2;
  initial begin
    cyc = 0;
    h = ccv_dpi_register($sformatf("%m"));
    skew = ccv_dpi_skew(h);
  end
  // On the gate's clock, as a real block runs. No C++ block sleeps
  // yet (Q-33), so the gate is tied open and gclk is core_clk's
  // edges through the ctech ICG.
  always @(posedge gclk) begin
    ccv_dpi_cycle_miu(h, cyc, !rst_n, {
      miu_ooe_cmpl_hint_s3_tid, miu_ooe_cmpl_hint_s2_tid, miu_ooe_cmpl_hint_s1_tid,
      miu_ooe_cmpl_hint_s0_tid, miu_ooe_cmpl_hint_s3_stall, miu_ooe_cmpl_hint_s3_credit,
      miu_ooe_cmpl_hint_s3_payload, miu_ooe_cmpl_hint_s3_valid, miu_ooe_cmpl_hint_s2_stall,
      miu_ooe_cmpl_hint_s2_credit, miu_ooe_cmpl_hint_s2_payload, miu_ooe_cmpl_hint_s2_valid,
      miu_ooe_cmpl_hint_s1_stall, miu_ooe_cmpl_hint_s1_credit, miu_ooe_cmpl_hint_s1_payload,
      miu_ooe_cmpl_hint_s1_valid, miu_ooe_cmpl_hint_s0_stall, miu_ooe_cmpl_hint_s0_credit,
      miu_ooe_cmpl_hint_s0_payload, miu_ooe_cmpl_hint_s0_valid, dcu_miu_cred_tid,
      dcu_miu_cred_stall, dcu_miu_cred_credit, dcu_miu_cred_payload,
      dcu_miu_cred_valid, dcu_miu_fill_ntc_s3_tid, dcu_miu_fill_ntc_s2_tid,
      dcu_miu_fill_ntc_s1_tid, dcu_miu_fill_ntc_s0_tid, dcu_miu_fill_ntc_s3_stall,
      dcu_miu_fill_ntc_s3_credit, dcu_miu_fill_ntc_s3_payload, dcu_miu_fill_ntc_s3_valid,
      dcu_miu_fill_ntc_s2_stall, dcu_miu_fill_ntc_s2_credit, dcu_miu_fill_ntc_s2_payload,
      dcu_miu_fill_ntc_s2_valid, dcu_miu_fill_ntc_s1_stall, dcu_miu_fill_ntc_s1_credit,
      dcu_miu_fill_ntc_s1_payload, dcu_miu_fill_ntc_s1_valid, dcu_miu_fill_ntc_s0_stall,
      dcu_miu_fill_ntc_s0_credit, dcu_miu_fill_ntc_s0_payload, dcu_miu_fill_ntc_s0_valid,
      miu_cru_inval_done_tid, miu_cru_inval_done_stall, miu_cru_inval_done_credit,
      miu_cru_inval_done_payload, miu_cru_inval_done_valid, cru_miu_inval_tid,
      cru_miu_inval_stall, cru_miu_inval_credit, cru_miu_inval_payload,
      cru_miu_inval_valid, miu_rau_drain_tid, miu_rau_drain_stall,
      miu_rau_drain_credit, miu_rau_drain_payload, miu_rau_drain_valid,
      rau_miu_cta_tid, rau_miu_cta_stall, rau_miu_cta_credit,
      rau_miu_cta_payload, rau_miu_cta_valid, miu_rau_ready_tid,
      miu_rau_ready_stall, miu_rau_ready_credit, miu_rau_ready_payload,
      miu_rau_ready_valid, fet_miu_itlb_req_tid, fet_miu_itlb_req_stall,
      fet_miu_itlb_req_credit, fet_miu_itlb_req_payload, fet_miu_itlb_req_valid,
      miu_fet_itlb_tid, miu_fet_itlb_stall, miu_fet_itlb_credit,
      miu_fet_itlb_payload, miu_fet_itlb_valid, dcu_miu_rsp_s3_tid,
      dcu_miu_rsp_s2_tid, dcu_miu_rsp_s1_tid, dcu_miu_rsp_s0_tid,
      dcu_miu_rsp_s3_stall, dcu_miu_rsp_s3_credit, dcu_miu_rsp_s3_payload,
      dcu_miu_rsp_s3_valid, dcu_miu_rsp_s2_stall, dcu_miu_rsp_s2_credit,
      dcu_miu_rsp_s2_payload, dcu_miu_rsp_s2_valid, dcu_miu_rsp_s1_stall,
      dcu_miu_rsp_s1_credit, dcu_miu_rsp_s1_payload, dcu_miu_rsp_s1_valid,
      dcu_miu_rsp_s0_stall, dcu_miu_rsp_s0_credit, dcu_miu_rsp_s0_payload,
      dcu_miu_rsp_s0_valid, miu_dcu_req_s3_tid, miu_dcu_req_s2_tid,
      miu_dcu_req_s1_tid, miu_dcu_req_s0_tid, miu_dcu_req_s3_stall,
      miu_dcu_req_s3_credit, miu_dcu_req_s3_payload, miu_dcu_req_s3_valid,
      miu_dcu_req_s2_stall, miu_dcu_req_s2_credit, miu_dcu_req_s2_payload,
      miu_dcu_req_s2_valid, miu_dcu_req_s1_stall, miu_dcu_req_s1_credit,
      miu_dcu_req_s1_payload, miu_dcu_req_s1_valid, miu_dcu_req_s0_stall,
      miu_dcu_req_s0_credit, miu_dcu_req_s0_payload, miu_dcu_req_s0_valid,
      spm_miu_rsp_s3_tid, spm_miu_rsp_s2_tid, spm_miu_rsp_s1_tid,
      spm_miu_rsp_s0_tid, spm_miu_rsp_s3_stall, spm_miu_rsp_s3_credit,
      spm_miu_rsp_s3_payload, spm_miu_rsp_s3_valid, spm_miu_rsp_s2_stall,
      spm_miu_rsp_s2_credit, spm_miu_rsp_s2_payload, spm_miu_rsp_s2_valid,
      spm_miu_rsp_s1_stall, spm_miu_rsp_s1_credit, spm_miu_rsp_s1_payload,
      spm_miu_rsp_s1_valid, spm_miu_rsp_s0_stall, spm_miu_rsp_s0_credit,
      spm_miu_rsp_s0_payload, spm_miu_rsp_s0_valid, miu_spm_req_s3_tid,
      miu_spm_req_s2_tid, miu_spm_req_s1_tid, miu_spm_req_s0_tid,
      miu_spm_req_s3_stall, miu_spm_req_s3_credit, miu_spm_req_s3_payload,
      miu_spm_req_s3_valid, miu_spm_req_s2_stall, miu_spm_req_s2_credit,
      miu_spm_req_s2_payload, miu_spm_req_s2_valid, miu_spm_req_s1_stall,
      miu_spm_req_s1_credit, miu_spm_req_s1_payload, miu_spm_req_s1_valid,
      miu_spm_req_s0_stall, miu_spm_req_s0_credit, miu_spm_req_s0_payload,
      miu_spm_req_s0_valid, ooe_miu_retire_s3_tid, ooe_miu_retire_s2_tid,
      ooe_miu_retire_s1_tid, ooe_miu_retire_s0_tid, ooe_miu_retire_s3_stall,
      ooe_miu_retire_s3_credit, ooe_miu_retire_s3_payload, ooe_miu_retire_s3_valid,
      ooe_miu_retire_s2_stall, ooe_miu_retire_s2_credit, ooe_miu_retire_s2_payload,
      ooe_miu_retire_s2_valid, ooe_miu_retire_s1_stall, ooe_miu_retire_s1_credit,
      ooe_miu_retire_s1_payload, ooe_miu_retire_s1_valid, ooe_miu_retire_s0_stall,
      ooe_miu_retire_s0_credit, ooe_miu_retire_s0_payload, ooe_miu_retire_s0_valid,
      miu_ooe_cmpl_s3_tid, miu_ooe_cmpl_s2_tid, miu_ooe_cmpl_s1_tid,
      miu_ooe_cmpl_s0_tid, miu_ooe_cmpl_s3_stall, miu_ooe_cmpl_s3_credit,
      miu_ooe_cmpl_s3_payload, miu_ooe_cmpl_s3_valid, miu_ooe_cmpl_s2_stall,
      miu_ooe_cmpl_s2_credit, miu_ooe_cmpl_s2_payload, miu_ooe_cmpl_s2_valid,
      miu_ooe_cmpl_s1_stall, miu_ooe_cmpl_s1_credit, miu_ooe_cmpl_s1_payload,
      miu_ooe_cmpl_s1_valid, miu_ooe_cmpl_s0_stall, miu_ooe_cmpl_s0_credit,
      miu_ooe_cmpl_s0_payload, miu_ooe_cmpl_s0_valid, ooe_miu_memop_s3_tid,
      ooe_miu_memop_s2_tid, ooe_miu_memop_s1_tid, ooe_miu_memop_s0_tid,
      ooe_miu_memop_s3_stall, ooe_miu_memop_s3_credit, ooe_miu_memop_s3_payload,
      ooe_miu_memop_s3_valid, ooe_miu_memop_s2_stall, ooe_miu_memop_s2_credit,
      ooe_miu_memop_s2_payload, ooe_miu_memop_s2_valid, ooe_miu_memop_s1_stall,
      ooe_miu_memop_s1_credit, ooe_miu_memop_s1_payload, ooe_miu_memop_s1_valid,
      ooe_miu_memop_s0_stall, ooe_miu_memop_s0_credit, ooe_miu_memop_s0_payload,
      ooe_miu_memop_s0_valid, miu_rcu_data_s3_tid, miu_rcu_data_s2_tid,
      miu_rcu_data_s1_tid, miu_rcu_data_s0_tid, miu_rcu_data_s3_stall,
      miu_rcu_data_s3_credit, miu_rcu_data_s3_payload, miu_rcu_data_s3_valid,
      miu_rcu_data_s2_stall, miu_rcu_data_s2_credit, miu_rcu_data_s2_payload,
      miu_rcu_data_s2_valid, miu_rcu_data_s1_stall, miu_rcu_data_s1_credit,
      miu_rcu_data_s1_payload, miu_rcu_data_s1_valid, miu_rcu_data_s0_stall,
      miu_rcu_data_s0_credit, miu_rcu_data_s0_payload, miu_rcu_data_s0_valid,
      rcu_miu_addr_s3_tid, rcu_miu_addr_s2_tid, rcu_miu_addr_s1_tid,
      rcu_miu_addr_s0_tid, rcu_miu_addr_s3_stall, rcu_miu_addr_s3_credit,
      rcu_miu_addr_s3_payload, rcu_miu_addr_s3_valid, rcu_miu_addr_s2_stall,
      rcu_miu_addr_s2_credit, rcu_miu_addr_s2_payload, rcu_miu_addr_s2_valid,
      rcu_miu_addr_s1_stall, rcu_miu_addr_s1_credit, rcu_miu_addr_s1_payload,
      rcu_miu_addr_s1_valid, rcu_miu_addr_s0_stall, rcu_miu_addr_s0_credit,
      rcu_miu_addr_s0_payload, rcu_miu_addr_s0_valid, slot_guar,
      kill_ack_epoch, kill_ack, kill_epoch,
      kill_warp_mask, kill_valid
    }, drv);
    q <= drv;
    q2 <= q;
    cyc <= cyc + 1;
  end
  assign {
    miu_ooe_cmpl_hint_s3_tid, miu_ooe_cmpl_hint_s2_tid, miu_ooe_cmpl_hint_s1_tid,
    miu_ooe_cmpl_hint_s0_tid, miu_ooe_cmpl_hint_s3_payload, miu_ooe_cmpl_hint_s3_valid,
    miu_ooe_cmpl_hint_s2_payload, miu_ooe_cmpl_hint_s2_valid, miu_ooe_cmpl_hint_s1_payload,
    miu_ooe_cmpl_hint_s1_valid, miu_ooe_cmpl_hint_s0_payload, miu_ooe_cmpl_hint_s0_valid,
    dcu_miu_cred_stall, dcu_miu_cred_credit, dcu_miu_fill_ntc_s3_stall,
    dcu_miu_fill_ntc_s3_credit, dcu_miu_fill_ntc_s2_stall, dcu_miu_fill_ntc_s2_credit,
    dcu_miu_fill_ntc_s1_stall, dcu_miu_fill_ntc_s1_credit, dcu_miu_fill_ntc_s0_stall,
    dcu_miu_fill_ntc_s0_credit, miu_cru_inval_done_tid, miu_cru_inval_done_payload,
    miu_cru_inval_done_valid, cru_miu_inval_stall, cru_miu_inval_credit,
    miu_rau_drain_tid, miu_rau_drain_payload, miu_rau_drain_valid,
    rau_miu_cta_stall, rau_miu_cta_credit, miu_rau_ready_tid,
    miu_rau_ready_payload, miu_rau_ready_valid, fet_miu_itlb_req_stall,
    fet_miu_itlb_req_credit, miu_fet_itlb_tid, miu_fet_itlb_payload,
    miu_fet_itlb_valid, dcu_miu_rsp_s3_stall, dcu_miu_rsp_s3_credit,
    dcu_miu_rsp_s2_stall, dcu_miu_rsp_s2_credit, dcu_miu_rsp_s1_stall,
    dcu_miu_rsp_s1_credit, dcu_miu_rsp_s0_stall, dcu_miu_rsp_s0_credit,
    miu_dcu_req_s3_tid, miu_dcu_req_s2_tid, miu_dcu_req_s1_tid,
    miu_dcu_req_s0_tid, miu_dcu_req_s3_payload, miu_dcu_req_s3_valid,
    miu_dcu_req_s2_payload, miu_dcu_req_s2_valid, miu_dcu_req_s1_payload,
    miu_dcu_req_s1_valid, miu_dcu_req_s0_payload, miu_dcu_req_s0_valid,
    spm_miu_rsp_s3_stall, spm_miu_rsp_s3_credit, spm_miu_rsp_s2_stall,
    spm_miu_rsp_s2_credit, spm_miu_rsp_s1_stall, spm_miu_rsp_s1_credit,
    spm_miu_rsp_s0_stall, spm_miu_rsp_s0_credit, miu_spm_req_s3_tid,
    miu_spm_req_s2_tid, miu_spm_req_s1_tid, miu_spm_req_s0_tid,
    miu_spm_req_s3_payload, miu_spm_req_s3_valid, miu_spm_req_s2_payload,
    miu_spm_req_s2_valid, miu_spm_req_s1_payload, miu_spm_req_s1_valid,
    miu_spm_req_s0_payload, miu_spm_req_s0_valid, ooe_miu_retire_s3_stall,
    ooe_miu_retire_s3_credit, ooe_miu_retire_s2_stall, ooe_miu_retire_s2_credit,
    ooe_miu_retire_s1_stall, ooe_miu_retire_s1_credit, ooe_miu_retire_s0_stall,
    ooe_miu_retire_s0_credit, miu_ooe_cmpl_s3_tid, miu_ooe_cmpl_s2_tid,
    miu_ooe_cmpl_s1_tid, miu_ooe_cmpl_s0_tid, miu_ooe_cmpl_s3_payload,
    miu_ooe_cmpl_s3_valid, miu_ooe_cmpl_s2_payload, miu_ooe_cmpl_s2_valid,
    miu_ooe_cmpl_s1_payload, miu_ooe_cmpl_s1_valid, miu_ooe_cmpl_s0_payload,
    miu_ooe_cmpl_s0_valid, ooe_miu_memop_s3_stall, ooe_miu_memop_s3_credit,
    ooe_miu_memop_s2_stall, ooe_miu_memop_s2_credit, ooe_miu_memop_s1_stall,
    ooe_miu_memop_s1_credit, ooe_miu_memop_s0_stall, ooe_miu_memop_s0_credit,
    miu_rcu_data_s3_tid, miu_rcu_data_s2_tid, miu_rcu_data_s1_tid,
    miu_rcu_data_s0_tid, miu_rcu_data_s3_payload, miu_rcu_data_s3_valid,
    miu_rcu_data_s2_payload, miu_rcu_data_s2_valid, miu_rcu_data_s1_payload,
    miu_rcu_data_s1_valid, miu_rcu_data_s0_payload, miu_rcu_data_s0_valid,
    rcu_miu_addr_s3_stall, rcu_miu_addr_s3_credit, rcu_miu_addr_s2_stall,
    rcu_miu_addr_s2_credit, rcu_miu_addr_s1_stall, rcu_miu_addr_s1_credit,
    rcu_miu_addr_s0_stall, rcu_miu_addr_s0_credit, kill_ack_epoch,
    kill_ack
  } = skew ? q2 : q;
`endif
  assign csr_rsp = '0;
  assign csr_credit = '0;
  assign miu_rcu_data_wake = '0;
  assign miu_ooe_cmpl_wake = '0;
  assign miu_spm_req_wake = '0;
  assign miu_dcu_req_wake = '0;
  assign miu_fet_itlb_wake = '0;
  assign miu_rau_ready_wake = '0;
  assign miu_rau_drain_wake = '0;
  assign miu_cru_inval_done_wake = '0;
  assign miu_ooe_cmpl_hint_wake = '0;
endmodule
/* verilator lint_on UNUSEDSIGNAL */
