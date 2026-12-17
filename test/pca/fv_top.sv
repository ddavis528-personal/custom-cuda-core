//===-- fv_top.sv - ccv_pca's formal harness: its wakes and its CSR turn -===//
//
// Spec: rtl/pca/ccv_pca.sv (WAKES, and u_pcsr's answer inside the wake's
//       hold); rtl/clk/ccv_common_clk.sv (WAKE: a wake in cycle T opens the
//       edges T + 2 through T + CCV_WAKE_LAT + 2); test/pca/run-formal.sh.
//
// What the top adds to its children is wiring: which wake opens the gate
// for which landing. pca_eng, pca_csr and the clock cell are blackboxes
// here (run-formal.sh's BBOX), so pca_csr's quiesced is free in every
// cycle: the gate may close whenever its hysteresis lets it, and every
// property below holds from the wakes alone. ccv_common_clk's own promise
// (wake_keeps_rx) and its edge (the edge delivered is !gated) are TI's,
// proved in tools/check-formal.sh; these are the top's uses of them:
//
//   top_rcu_lands, top_fet_lands, top_rau_lands: an inbound valid, whose
//     wake came CCV_WAKE_LAT cycles before it (Q-33's minimum, the latest
//     a sender may wake), meets an open edge, and so does its payload a
//     cycle on.
//   top_csr_turn: u_err's done, and the two cycles after it in which
//     u_pcsr takes it and answers, meet open edges: the CSR request's own
//     wake (own_v, three cycles before the done) holds the gate.
//   top_alert: a change of u_err's ce_alert meets an open edge two cycles
//     on, where pca_eng first sees it (the wake detector's two flops).
//
// Reset as fv_csr: every flop starts anywhere; rst_n low for cycles 0 and
// 1; no wake, valid or CSR request before cycle 5; each assertion counts
// from three cycles after that (warm).
//===----------------------------------------------------------------------===//
`include "ccv_interfaces.svh"
`include "ccv_assert.svh"
`define CCV_CLK core_clk
`define CCV_RST !up
module fv_top (
  `include "ccv_pca_ports.svh"
);
  ccv_pca dut (.*);

  localparam int L = ccv_params_pkg::CCV_WAKE_LAT;
  logic [2:0] boot = '0;
  always_ff @(posedge core_clk) begin
    if (boot != 3'd5) boot <= boot + 3'd1;
  end
  logic up;
  assign up = boot == 3'd5;
  always @(posedge core_clk) assume (rst_n == (boot >= 3'd2));
  always @(posedge core_clk) if (!up) assume (!rcu_pca_mig_wake && !fet_pca_mig_wake && !rau_pca_mig_wake && !csr_valid);

  logic [1:0] warm;
  always_ff @(posedge core_clk) begin
    if (!up) warm <= '0;
    else if (warm != 2'd3) warm <= warm + 2'd1;
  end

  // Each channel's wake, L cycles back; a valid only where it was set.
  logic [L-1:0] rw_h, fw_h, aw_h;
  logic rv_d, fv_d, av_d;
  always_ff @(posedge core_clk) begin
    rw_h <= {rw_h[L-2:0], rcu_pca_mig_wake};
    fw_h <= {fw_h[L-2:0], fet_pca_mig_wake};
    aw_h <= {aw_h[L-2:0], rau_pca_mig_wake};
    rv_d <= rcu_pca_mig_valid;
    fv_d <= fet_pca_mig_valid;
    av_d <= rau_pca_mig_valid;
  end
  always @(posedge core_clk) assume (!rcu_pca_mig_valid || (up && rw_h[L-1]));
  always @(posedge core_clk) assume (!fet_pca_mig_valid || (up && fw_h[L-1]));
  always @(posedge core_clk) assume (!rau_pca_mig_valid || (up && aw_h[L-1]));

  logic g;
  assign g = dut.cg_gated_cp03h;

  // u_err's done, one and two cycles back; ce_alert's change, two back.
  logic [1:0] ed;
  logic ca_d, ch1, ch2;
  always_ff @(posedge core_clk) begin
    ed  <= {ed[0], dut.err_rsp_cp02h[0]};
    ca_d <= dut.ce_alert_cp01h;
    ch1 <= dut.ce_alert_cp01h ^ ca_d;
    ch2 <= ch1;
  end

  logic w;
  assign w = warm == 2'd3;
  `CCV_ASSERT(top_rcu_lands, !(w && (rcu_pca_mig_valid || rv_d) && g))
  `CCV_ASSERT(top_fet_lands, !(w && (fet_pca_mig_valid || fv_d) && g))
  `CCV_ASSERT(top_rau_lands, !(w && (rau_pca_mig_valid || av_d) && g))
  `CCV_ASSERT(top_csr_turn, !(w && (dut.err_rsp_cp02h[0] || ed[0] || ed[1]) && g))
  `CCV_ASSERT(top_alert, !(w && ch2 && g))

`ifdef FV_REACH
  // Each must fail: the gate closed in the cycle each wake was raised, so
  // the property above held on that wake alone.
  logic [L+1:0] g_h;
  always_ff @(posedge core_clk) g_h <= {g_h[L:0], g};
  `CCV_ASSERT(reach_rcu_wake, !(w && rcu_pca_mig_valid && g_h[L-1]))
  `CCV_ASSERT(reach_fet_wake, !(w && fet_pca_mig_valid && g_h[L-1]))
  `CCV_ASSERT(reach_rau_wake, !(w && rau_pca_mig_valid && g_h[L-1]))
  `CCV_ASSERT(reach_csr_wake, !(w && dut.err_rsp_cp02h[0] && g_h[2]))
  `CCV_ASSERT(reach_alert_wake, !(w && ch2 && g_h[1]))
`endif
endmodule
`undef CCV_CLK
`undef CCV_RST
