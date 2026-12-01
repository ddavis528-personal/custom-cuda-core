// tools/check-skel.sh's credit-end lockstep (test/vl/vl_cr_tb.cpp): the
// common credit ends (rtl/common/ccv_common_cr_*) against sim/skel/channel.h's
// Sender and Receiver, cycle for cycle, in both FLOPPED modes.
//
//   s1, s0  ccv_common_cr_src in the REG form, the Sender's own (a credit is
//           usable the cycle after it arrives): s1 FLOPPED 1, valid = go
//           from logic, with a 4-bit lead (lead_d & go, AR 434 (2)); s0 FLOPPED 0, a no_flop end as rcu_pca_mig's
//           (rtl/top/ports/ccv_rcu_cr.svh, included: it compiles), its valid
//           its own flop of go
//   c1, l1  the COMB and REG_LATE forms, FLOPPED 1, which the controls
//           compare in s1's place (both must disagree with the Sender);
//           credited only under those controls (ctl_cr), whose runs turn
//           assertions off: credits for the Sender's sends would trip theirs
//   d1, d0  ccv_common_cr_dst PULSE 0, a credit per release (CreditAt::
//           Release, up to two a cycle, one credit a cycle, the rest owed):
//           d1 FLOPPED 1, from logic; d0 FLOPPED 0, its credit flop
//   p0      ccv_common_cr_dst PULSE 1, a flop of valid (CreditAt::Landing)
`include "ccv_params_pkg.sv"

module vl_cr_top #(
  parameter int D = 4
) (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       want,
  input  logic       stall,
  input  logic       credit,
  input  logic [1:0] rel_n,
  input  logic       pv,
  input  logic       ctl_cr,      // c1 and l1 take credits only under their controls
  input  logic [3:0] lead,
  output logic [3:0] lead_s1,
  output logic       go_s1, go_s0, valid_s0, go_c1, go_l1,
  output logic [2:0] cnt_s1, cnt_s0,
  output logic       cr_d1, cr_d0, cr_p0
);
  `include "ccv_rcu_cr.svh"

  ccv_common_cr_src #(.FLOPPED(1), .DEPTH(D), .AVAIL("REG"), .LEAD_W(4)) u_s1 (
    .clk(clk), .rst_n(rst_n), .want(want), .stall(stall), .credit_in(credit), .refund_n(1'b0),
    .lead_d(lead), .pay_d(1'b0), .go(go_s1), .valid_o(), .lead_o(lead_s1), .pay_o(), .count_q(cnt_s1),
    .thr_q()
  );
  // A no_flop REG end, rcu_pca_mig's today (its generated localparams,
  // included above, must compile; tools/check-links.sh runs this under link
  // files of its own, so their values are not this lockstep's to read).
  ccv_common_cr_src #(.FLOPPED(0), .DEPTH(D), .AVAIL("REG")) u_s0 (
    .clk(clk), .rst_n(rst_n), .want(want), .stall(stall), .credit_in(credit), .refund_n(1'b0),
    .lead_d(1'b0), .pay_d(1'b0), .go(go_s0), .valid_o(valid_s0), .lead_o(), .pay_o(),
    .count_q(cnt_s0), .thr_q()
  );
  ccv_common_cr_src #(.FLOPPED(1), .DEPTH(D), .AVAIL("COMB")) u_c1 (
    .clk(clk), .rst_n(rst_n), .want(want), .stall(stall), .credit_in(credit && ctl_cr), .refund_n(1'b0),
    .lead_d(1'b0), .pay_d(1'b0), .go(go_c1), .valid_o(), .lead_o(), .pay_o(), .count_q(),
    .thr_q()
  );
  ccv_common_cr_src #(.FLOPPED(1), .DEPTH(D), .AVAIL("REG_LATE")) u_l1 (
    .clk(clk), .rst_n(rst_n), .want(want), .stall(stall), .credit_in(credit && ctl_cr), .refund_n(1'b0),
    .lead_d(1'b0), .pay_d(1'b0), .go(go_l1), .valid_o(), .lead_o(), .pay_o(), .count_q(),
    .thr_q()
  );
  ccv_common_cr_dst #(.FLOPPED(1), .DEPTH(D), .REL_MAX(2)) u_d1 (
    .clk(clk), .rst_n(rst_n), .valid_in(1'b0), .land_rel(1'b0), .land_hold(1'b0),
    .rel_n(rel_n), .credit_o(cr_d1), .credit_n()
  );
  ccv_common_cr_dst #(.FLOPPED(0), .DEPTH(D), .REL_MAX(2)) u_d0 (
    .clk(clk), .rst_n(rst_n), .valid_in(1'b0), .land_rel(1'b0), .land_hold(1'b0),
    .rel_n(rel_n), .credit_o(cr_d0), .credit_n()
  );
  ccv_common_cr_dst #(.FLOPPED(0), .PULSE(1), .DEPTH(D)) u_p0 (
    .clk(clk), .rst_n(rst_n), .valid_in(pv), .land_rel(1'b0), .land_hold(1'b0),
    .rel_n(1'b0), .credit_o(cr_p0), .credit_n()
  );
endmodule
