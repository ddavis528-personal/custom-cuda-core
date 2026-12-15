// check-ngd fixture: the sending exception over a channel's lead (AR 434 (2)).
// A control: channel b's lead input in channel a's lead_d, through logic,
// so it reaches a's lead through the instance: NGD-5 b_lead_in>a_lead.
// tools/check-ngd.py --selftest.
module ngd_fx_crlead_other (
  input  logic       clk,
  input  logic       a_credit,
  input  logic       a_stall,
  input  logic       b_credit,
  input  logic       b_stall,
  input  logic [3:0] b_lead_in,
  output logic       a_valid,
  output logic [3:0] a_lead,
  output logic       b_valid,
  output logic [3:0] b_lead
);
  // Each channel's want and lead from this module's own flops.
  logic       aw_q, bw_q, x_q;
  logic [3:0] al_q, bl_q;
  logic  [3:0] a_lo, b_lo;
  always_ff @(posedge clk) begin
    aw_q <= ~aw_q ^ x_q;
    bw_q <= aw_q;
    x_q  <= bw_q;
    al_q <= al_q + 4'd1;
    bl_q <= al_q;
  end
  ccv_common_cr_src #(.FLOPPED(1), .DEPTH(4), .AVAIL("COMB"), .LEAD_W(4)) u_a (
    .clk(clk), .rst_n(x_q), .want(aw_q), .stall(a_stall), .credit_in(a_credit), .refund_n(1'b0),
    .lead_d(al_q ^ b_lead_in), .pay_d(1'b0), .go(), .valid_o(a_valid), .lead_o(a_lo), .pay_o(), .count_q(),
    .thr_q());
  ccv_common_cr_src #(.FLOPPED(1), .DEPTH(4), .AVAIL("COMB"), .LEAD_W(4)) u_b (
    .clk(clk), .rst_n(x_q), .want(bw_q), .stall(b_stall), .credit_in(b_credit), .refund_n(1'b0),
    .lead_d(bl_q), .pay_d(1'b0), .go(), .valid_o(b_valid), .lead_o(b_lo), .pay_o(),
    .count_q(), .thr_q());
  assign a_lead = a_lo;
  assign b_lead = b_lo;
endmodule
