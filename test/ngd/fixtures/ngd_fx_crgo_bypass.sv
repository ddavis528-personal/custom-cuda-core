// check-ngd fixture: the named exception to NGD-5 (AR 415 (5) option A).
// A control: channel a's credit reaches a's valid around cr_go too
// (a_valid = a_go | a_credit & x_q), so a_valid is not wired from go:
// NGD-5 a_credit>a_valid stands.
// tools/check-ngd.py --selftest.
module ngd_fx_crgo_bypass (
  input  logic clk,
  input  logic a_credit,
  input  logic a_stall,
  input  logic b_credit,
  input  logic b_stall,
  output logic a_valid,
  output logic b_valid
);
  // Each channel's want and count from this module's own flops.
  logic       aw_q, bw_q, x_q;
  logic [2:0] ac_q, bc_q;
  logic        a_go, b_go;
  logic        b_want;
  assign b_want = bw_q;
  always_ff @(posedge clk) begin
    aw_q <= ~aw_q ^ x_q;
    bw_q <= aw_q;
    x_q  <= bw_q;
    ac_q <= ac_q + {2'b0, a_credit} - {2'b0, a_go};
    bc_q <= bc_q + {2'b0, b_credit} - {2'b0, b_go};
  end
  ccv_common_cr_go #(.AVAIL("COMB"), .CW(3)) u_a (
    .want(aw_q), .stall(a_stall), .count_q(ac_q), .credit_in(a_credit), .ok_q(1'b0), .go(a_go));
  ccv_common_cr_go #(.AVAIL("COMB"), .CW(3)) u_b (
    .want(b_want), .stall(b_stall), .count_q(bc_q), .credit_in(b_credit), .ok_q(1'b0), .go(b_go));
  assign a_valid = a_go | (a_credit & x_q);
  assign b_valid = b_go;
endmodule
