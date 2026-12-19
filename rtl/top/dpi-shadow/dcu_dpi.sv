// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// SV-HOSTED C++ for dcu_dpi: the C++ skeleton's functional stub, run through DPI-C
// by sim/skel/dpi_host.cpp. Same module name and port list as the
// stub in rtl/top/stubs/ and the real RTL to come, so any mix of the
// three is a file-list change; tools/check-sv-hosted.sh builds the top
// from these alone and requires the run the C++ skeleton produces.
//
// At each edge of its clock: sample every channel signal (14076 bits,
// first port at the LSB), let the C++ block run its cycle, register
// what it drove (7520 bits). Common-port outputs sit inactive, as in
// the stub. Simulation only, and only with the trace sideband: the
// C++ blocks carry trace identity on every message.
`include "ccv_interfaces.svh"

/* verilator lint_off UNUSEDSIGNAL */
module dcu_dpi (
  `include "ccv_dcu_ports.svh"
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
  import "DPI-C" context function void ccv_dpi_cycle_dcu(
    input int h, input longint cyc, input bit rst,
    input bit [14075:0] sample, output bit [7519:0] drive);

  int h;
  // The wrapper's path: this instance's, its last name dropped.
  function automatic string parent_path(input string p);
    for (int i = p.len() - 1; i >= 0; i--) if (p[i] == ".") return p.substr(0, i - 1);
    return p;
  endfunction
  bit skew;              // negative control: one extra register
  longint cyc;
  bit [7519:0] drv, q, q2;
  initial begin
    cyc = 0;
    h = ccv_dpi_register(parent_path($sformatf("%m")));
    skew = ccv_dpi_skew(h);
  end
  // On the gate's clock, as a real block runs. No C++ block sleeps
  // yet (Q-33), so the gate is tied open and gclk is core_clk's
  // edges through the ctech ICG.
  always @(posedge gclk) begin
    ccv_dpi_cycle_dcu(h, cyc, !rst_n, {
      dcu_miu_cred_tid, dcu_miu_cred_stall, dcu_miu_cred_credit,
      dcu_miu_cred_payload, dcu_miu_cred_valid, dcu_miu_fill_ntc_s3_tid,
      dcu_miu_fill_ntc_s2_tid, dcu_miu_fill_ntc_s1_tid, dcu_miu_fill_ntc_s0_tid,
      dcu_miu_fill_ntc_s3_stall, dcu_miu_fill_ntc_s3_credit, dcu_miu_fill_ntc_s3_payload,
      dcu_miu_fill_ntc_s3_valid, dcu_miu_fill_ntc_s2_stall, dcu_miu_fill_ntc_s2_credit,
      dcu_miu_fill_ntc_s2_payload, dcu_miu_fill_ntc_s2_valid, dcu_miu_fill_ntc_s1_stall,
      dcu_miu_fill_ntc_s1_credit, dcu_miu_fill_ntc_s1_payload, dcu_miu_fill_ntc_s1_valid,
      dcu_miu_fill_ntc_s0_stall, dcu_miu_fill_ntc_s0_credit, dcu_miu_fill_ntc_s0_payload,
      dcu_miu_fill_ntc_s0_valid, dcu_cru_cfg_rsp_tid, dcu_cru_cfg_rsp_stall,
      dcu_cru_cfg_rsp_credit, dcu_cru_cfg_rsp_payload, dcu_cru_cfg_rsp_valid,
      cru_dcu_cfg_tid, cru_dcu_cfg_stall, cru_dcu_cfg_credit,
      cru_dcu_cfg_payload, cru_dcu_cfg_valid, dcu_cru_err_tid,
      dcu_cru_err_stall, dcu_cru_err_credit, dcu_cru_err_payload,
      dcu_cru_err_valid, dcu_mlc_probe_ack_tid, dcu_mlc_probe_ack_stall,
      dcu_mlc_probe_ack_credit, dcu_mlc_probe_ack_payload, dcu_mlc_probe_ack_valid,
      mlc_dcu_probe_tid, mlc_dcu_probe_stall, mlc_dcu_probe_credit,
      mlc_dcu_probe_payload, mlc_dcu_probe_valid, mlc_dcu_rsp_tid,
      mlc_dcu_rsp_stall, mlc_dcu_rsp_credit, mlc_dcu_rsp_payload,
      mlc_dcu_rsp_valid, dcu_mlc_req_tid, dcu_mlc_req_stall,
      dcu_mlc_req_credit, dcu_mlc_req_payload, dcu_mlc_req_valid,
      dcu_miu_rsp_s3_tid, dcu_miu_rsp_s2_tid, dcu_miu_rsp_s1_tid,
      dcu_miu_rsp_s0_tid, dcu_miu_rsp_s3_stall, dcu_miu_rsp_s3_credit,
      dcu_miu_rsp_s3_payload, dcu_miu_rsp_s3_valid, dcu_miu_rsp_s2_stall,
      dcu_miu_rsp_s2_credit, dcu_miu_rsp_s2_payload, dcu_miu_rsp_s2_valid,
      dcu_miu_rsp_s1_stall, dcu_miu_rsp_s1_credit, dcu_miu_rsp_s1_payload,
      dcu_miu_rsp_s1_valid, dcu_miu_rsp_s0_stall, dcu_miu_rsp_s0_credit,
      dcu_miu_rsp_s0_payload, dcu_miu_rsp_s0_valid, miu_dcu_req_s3_tid,
      miu_dcu_req_s2_tid, miu_dcu_req_s1_tid, miu_dcu_req_s0_tid,
      miu_dcu_req_s3_stall, miu_dcu_req_s3_credit, miu_dcu_req_s3_payload,
      miu_dcu_req_s3_valid, miu_dcu_req_s2_stall, miu_dcu_req_s2_credit,
      miu_dcu_req_s2_payload, miu_dcu_req_s2_valid, miu_dcu_req_s1_stall,
      miu_dcu_req_s1_credit, miu_dcu_req_s1_payload, miu_dcu_req_s1_valid,
      miu_dcu_req_s0_stall, miu_dcu_req_s0_credit, miu_dcu_req_s0_payload,
      miu_dcu_req_s0_valid, rau_dcu_clr, dcu_mwake_id,
      dcu_mwake_valid, slot_guar
    }, drv);
    q <= drv;
    q2 <= q;
    cyc <= cyc + 1;
  end
  assign {
    dcu_miu_cred_tid, dcu_miu_cred_payload, dcu_miu_cred_valid,
    dcu_miu_fill_ntc_s3_tid, dcu_miu_fill_ntc_s2_tid, dcu_miu_fill_ntc_s1_tid,
    dcu_miu_fill_ntc_s0_tid, dcu_miu_fill_ntc_s3_payload, dcu_miu_fill_ntc_s3_valid,
    dcu_miu_fill_ntc_s2_payload, dcu_miu_fill_ntc_s2_valid, dcu_miu_fill_ntc_s1_payload,
    dcu_miu_fill_ntc_s1_valid, dcu_miu_fill_ntc_s0_payload, dcu_miu_fill_ntc_s0_valid,
    dcu_cru_cfg_rsp_tid, dcu_cru_cfg_rsp_payload, dcu_cru_cfg_rsp_valid,
    cru_dcu_cfg_stall, cru_dcu_cfg_credit, dcu_cru_err_tid,
    dcu_cru_err_payload, dcu_cru_err_valid, dcu_mlc_probe_ack_tid,
    dcu_mlc_probe_ack_payload, dcu_mlc_probe_ack_valid, mlc_dcu_probe_stall,
    mlc_dcu_probe_credit, mlc_dcu_rsp_stall, mlc_dcu_rsp_credit,
    dcu_mlc_req_tid, dcu_mlc_req_payload, dcu_mlc_req_valid,
    dcu_miu_rsp_s3_tid, dcu_miu_rsp_s2_tid, dcu_miu_rsp_s1_tid,
    dcu_miu_rsp_s0_tid, dcu_miu_rsp_s3_payload, dcu_miu_rsp_s3_valid,
    dcu_miu_rsp_s2_payload, dcu_miu_rsp_s2_valid, dcu_miu_rsp_s1_payload,
    dcu_miu_rsp_s1_valid, dcu_miu_rsp_s0_payload, dcu_miu_rsp_s0_valid,
    miu_dcu_req_s3_stall, miu_dcu_req_s3_credit, miu_dcu_req_s2_stall,
    miu_dcu_req_s2_credit, miu_dcu_req_s1_stall, miu_dcu_req_s1_credit,
    miu_dcu_req_s0_stall, miu_dcu_req_s0_credit, dcu_mwake_id,
    dcu_mwake_valid, slot_guar
  } = skew ? q2 : q;
`endif
  assign csr_rsp = '0;
  assign csr_credit = '0;
  assign dcu_miu_rsp_wake = '0;
  assign dcu_mlc_req_wake = '0;
  assign dcu_mlc_probe_ack_wake = '0;
  assign dcu_cru_err_wake = '0;
  assign dcu_cru_cfg_rsp_wake = '0;
  assign dcu_miu_fill_ntc_wake = '0;
  assign dcu_miu_cred_wake = '0;
endmodule
/* verilator lint_on UNUSEDSIGNAL */
