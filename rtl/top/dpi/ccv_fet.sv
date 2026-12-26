// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// SV-HOSTED C++ for ccv_fet: the C++ skeleton's functional stub, run through DPI-C
// by sim/skel/dpi_host.cpp. Same module name and port list as the
// stub in rtl/top/stubs/ and the real RTL to come, so any mix of the
// three is a file-list change; tools/check-sv-hosted.sh builds the top
// from these alone and requires the run the C++ skeleton produces.
//
// At each edge of its clock: sample every channel signal (5532 bits,
// first port at the LSB), let the C++ block run its cycle, register
// what it drove (2856 bits). Common-port outputs sit inactive, as in
// the stub. Simulation only, and only with the trace sideband: the
// C++ blocks carry trace identity on every message.
`include "ccv_interfaces.svh"

/* verilator lint_off UNUSEDSIGNAL */
module ccv_fet (
  `include "ccv_fet_ports.svh"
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
  import "DPI-C" context function void ccv_dpi_cycle_fet(
    input int h, input longint cyc, input bit rst,
    input bit [5531:0] sample, output bit [2855:0] drive);

  int h;
  bit skew;              // negative control: one extra register
  longint cyc;
  bit [2855:0] drv, q, q2;
  initial begin
    cyc = 0;
    h = ccv_dpi_register($sformatf("%m"));
    skew = ccv_dpi_skew(h);
  end
  // On the gate's clock, as a real block runs. No C++ block sleeps
  // yet (Q-33), so the gate is tied open and gclk is core_clk's
  // edges through the ctech ICG.
  always @(posedge gclk) begin
    ccv_dpi_cycle_fet(h, cyc, !rst_n, {
      fet_cru_inval_done_tid, fet_cru_inval_done_stall, fet_cru_inval_done_credit,
      fet_cru_inval_done_payload, fet_cru_inval_done_valid, cru_fet_inval_tid,
      cru_fet_inval_stall, cru_fet_inval_credit, cru_fet_inval_payload,
      cru_fet_inval_valid, syu_fet_rel_tid, syu_fet_rel_stall,
      syu_fet_rel_credit, syu_fet_rel_payload, syu_fet_rel_valid,
      rau_fet_mig_tid, rau_fet_mig_stall, rau_fet_mig_credit,
      rau_fet_mig_payload, rau_fet_mig_valid, pca_fet_mig_tid,
      pca_fet_mig_stall, pca_fet_mig_credit, pca_fet_mig_payload,
      pca_fet_mig_valid, fet_pca_mig_tid, fet_pca_mig_stall,
      fet_pca_mig_credit, fet_pca_mig_payload, fet_pca_mig_valid,
      rau_fet_launch_tid, rau_fet_launch_stall, rau_fet_launch_credit,
      rau_fet_launch_payload, rau_fet_launch_valid, fet_miu_itlb_req_tid,
      fet_miu_itlb_req_stall, fet_miu_itlb_req_credit, fet_miu_itlb_req_payload,
      fet_miu_itlb_req_valid, miu_fet_itlb_tid, miu_fet_itlb_stall,
      miu_fet_itlb_credit, miu_fet_itlb_payload, miu_fet_itlb_valid,
      mlc_fet_ifill_rsp_tid, mlc_fet_ifill_rsp_stall, mlc_fet_ifill_rsp_credit,
      mlc_fet_ifill_rsp_payload, mlc_fet_ifill_rsp_valid, fet_mlc_ifill_tid,
      fet_mlc_ifill_stall, fet_mlc_ifill_credit, fet_mlc_ifill_payload,
      fet_mlc_ifill_valid, fet_ooe_ptgt_s3_tid, fet_ooe_ptgt_s2_tid,
      fet_ooe_ptgt_s1_tid, fet_ooe_ptgt_s0_tid, fet_ooe_ptgt_s3_stall,
      fet_ooe_ptgt_s3_credit, fet_ooe_ptgt_s3_payload, fet_ooe_ptgt_s3_valid,
      fet_ooe_ptgt_s2_stall, fet_ooe_ptgt_s2_credit, fet_ooe_ptgt_s2_payload,
      fet_ooe_ptgt_s2_valid, fet_ooe_ptgt_s1_stall, fet_ooe_ptgt_s1_credit,
      fet_ooe_ptgt_s1_payload, fet_ooe_ptgt_s1_valid, fet_ooe_ptgt_s0_stall,
      fet_ooe_ptgt_s0_credit, fet_ooe_ptgt_s0_payload, fet_ooe_ptgt_s0_valid,
      ooe_fet_ckpt_free_tid, ooe_fet_ckpt_free_stall, ooe_fet_ckpt_free_credit,
      ooe_fet_ckpt_free_payload, ooe_fet_ckpt_free_valid, ooe_fet_redirect_tid,
      ooe_fet_redirect_stall, ooe_fet_redirect_credit, ooe_fet_redirect_payload,
      ooe_fet_redirect_valid, ooe_fet_decq_credit_s3_tid, ooe_fet_decq_credit_s2_tid,
      ooe_fet_decq_credit_s1_tid, ooe_fet_decq_credit_s0_tid, ooe_fet_decq_credit_s3_stall,
      ooe_fet_decq_credit_s3_credit, ooe_fet_decq_credit_s3_payload, ooe_fet_decq_credit_s3_valid,
      ooe_fet_decq_credit_s2_stall, ooe_fet_decq_credit_s2_credit, ooe_fet_decq_credit_s2_payload,
      ooe_fet_decq_credit_s2_valid, ooe_fet_decq_credit_s1_stall, ooe_fet_decq_credit_s1_credit,
      ooe_fet_decq_credit_s1_payload, ooe_fet_decq_credit_s1_valid, ooe_fet_decq_credit_s0_stall,
      ooe_fet_decq_credit_s0_credit, ooe_fet_decq_credit_s0_payload, ooe_fet_decq_credit_s0_valid,
      fet_dec_instr_s7_tid, fet_dec_instr_s6_tid, fet_dec_instr_s5_tid,
      fet_dec_instr_s4_tid, fet_dec_instr_s3_tid, fet_dec_instr_s2_tid,
      fet_dec_instr_s1_tid, fet_dec_instr_s0_tid, fet_dec_instr_s7_stall,
      fet_dec_instr_s7_credit, fet_dec_instr_s7_payload, fet_dec_instr_s7_valid,
      fet_dec_instr_s6_stall, fet_dec_instr_s6_credit, fet_dec_instr_s6_payload,
      fet_dec_instr_s6_valid, fet_dec_instr_s5_stall, fet_dec_instr_s5_credit,
      fet_dec_instr_s5_payload, fet_dec_instr_s5_valid, fet_dec_instr_s4_stall,
      fet_dec_instr_s4_credit, fet_dec_instr_s4_payload, fet_dec_instr_s4_valid,
      fet_dec_instr_s3_stall, fet_dec_instr_s3_credit, fet_dec_instr_s3_payload,
      fet_dec_instr_s3_valid, fet_dec_instr_s2_stall, fet_dec_instr_s2_credit,
      fet_dec_instr_s2_payload, fet_dec_instr_s2_valid, fet_dec_instr_s1_stall,
      fet_dec_instr_s1_credit, fet_dec_instr_s1_payload, fet_dec_instr_s1_valid,
      fet_dec_instr_s0_stall, fet_dec_instr_s0_credit, fet_dec_instr_s0_payload,
      fet_dec_instr_s0_valid, kill_ack_epoch, kill_ack,
      kill_epoch, kill_warp_mask, kill_valid
    }, drv);
    q <= drv;
    q2 <= q;
    cyc <= cyc + 1;
  end
  assign {
    fet_cru_inval_done_tid, fet_cru_inval_done_payload, fet_cru_inval_done_valid,
    cru_fet_inval_stall, cru_fet_inval_credit, syu_fet_rel_stall,
    syu_fet_rel_credit, rau_fet_mig_stall, rau_fet_mig_credit,
    pca_fet_mig_stall, pca_fet_mig_credit, fet_pca_mig_tid,
    fet_pca_mig_payload, fet_pca_mig_valid, rau_fet_launch_stall,
    rau_fet_launch_credit, fet_miu_itlb_req_tid, fet_miu_itlb_req_payload,
    fet_miu_itlb_req_valid, miu_fet_itlb_stall, miu_fet_itlb_credit,
    mlc_fet_ifill_rsp_stall, mlc_fet_ifill_rsp_credit, fet_mlc_ifill_tid,
    fet_mlc_ifill_payload, fet_mlc_ifill_valid, fet_ooe_ptgt_s3_tid,
    fet_ooe_ptgt_s2_tid, fet_ooe_ptgt_s1_tid, fet_ooe_ptgt_s0_tid,
    fet_ooe_ptgt_s3_payload, fet_ooe_ptgt_s3_valid, fet_ooe_ptgt_s2_payload,
    fet_ooe_ptgt_s2_valid, fet_ooe_ptgt_s1_payload, fet_ooe_ptgt_s1_valid,
    fet_ooe_ptgt_s0_payload, fet_ooe_ptgt_s0_valid, ooe_fet_ckpt_free_stall,
    ooe_fet_ckpt_free_credit, ooe_fet_redirect_stall, ooe_fet_redirect_credit,
    ooe_fet_decq_credit_s3_stall, ooe_fet_decq_credit_s3_credit, ooe_fet_decq_credit_s2_stall,
    ooe_fet_decq_credit_s2_credit, ooe_fet_decq_credit_s1_stall, ooe_fet_decq_credit_s1_credit,
    ooe_fet_decq_credit_s0_stall, ooe_fet_decq_credit_s0_credit, fet_dec_instr_s7_tid,
    fet_dec_instr_s6_tid, fet_dec_instr_s5_tid, fet_dec_instr_s4_tid,
    fet_dec_instr_s3_tid, fet_dec_instr_s2_tid, fet_dec_instr_s1_tid,
    fet_dec_instr_s0_tid, fet_dec_instr_s7_payload, fet_dec_instr_s7_valid,
    fet_dec_instr_s6_payload, fet_dec_instr_s6_valid, fet_dec_instr_s5_payload,
    fet_dec_instr_s5_valid, fet_dec_instr_s4_payload, fet_dec_instr_s4_valid,
    fet_dec_instr_s3_payload, fet_dec_instr_s3_valid, fet_dec_instr_s2_payload,
    fet_dec_instr_s2_valid, fet_dec_instr_s1_payload, fet_dec_instr_s1_valid,
    fet_dec_instr_s0_payload, fet_dec_instr_s0_valid, kill_ack_epoch,
    kill_ack
  } = skew ? q2 : q;
`endif
  assign csr_rsp = '0;
  assign csr_credit = '0;
  assign fet_dec_instr_wake = '0;
  assign fet_ooe_ptgt_wake = '0;
  assign fet_mlc_ifill_wake = '0;
  assign fet_miu_itlb_req_wake = '0;
  assign fet_pca_mig_wake = '0;
  assign fet_cru_inval_done_wake = '0;
endmodule
/* verilator lint_on UNUSEDSIGNAL */
