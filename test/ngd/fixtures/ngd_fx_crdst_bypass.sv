// check-ngd fixture: the receiving twin of the named exception (AR 434 (1)).
// A control: channel a's credit also reached around cr_dst
// (a_credit = a_cr | a_valid & x_q): NGD-5 a_valid>a_credit stands.
// tools/check-ngd.py --selftest.
module ngd_fx_crdst_bypass (
  input  logic clk,
  input  logic a_valid,
  input  logic b_valid,
  output logic a_credit,
  output logic b_credit
);
  // Each channel's release decision: its boundary valid through the block's
  // own logic, qualified by its own flops.
  logic aq_q, bq_q, x_q;
  logic  a_cr, b_cr;
  always_ff @(posedge clk) begin
    aq_q <= ~aq_q ^ x_q;
    bq_q <= aq_q;
    x_q  <= bq_q;
  end
  ccv_common_cr_dst #(.FLOPPED(1), .DEPTH(4), .REL_MAX(1)) u_a (
    .clk(clk), .rst_n(x_q), .valid_in(1'b0), .land_rel(a_valid & aq_q), .land_hold(1'b0),
    .rel_n(1'b0), .credit_o(a_cr), .credit_n());
  ccv_common_cr_dst #(.FLOPPED(1), .DEPTH(4), .REL_MAX(1)) u_b (
    .clk(clk), .rst_n(x_q), .valid_in(1'b0), .land_rel(b_valid & bq_q), .land_hold(1'b0),
    .rel_n(1'b0), .credit_o(b_cr), .credit_n());
  assign a_credit = a_cr | (a_valid & x_q);
  assign b_credit = b_cr;
endmodule
