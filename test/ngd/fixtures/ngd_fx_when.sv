// check-ngd fixtures: parameter-keyed port budgets (RI-86, TI-702), the
// parents of ngd_fx_psrc (ngd_fx_psrc.sv). The selftest's budget for its y
// is a list: required 0 when F is 0 (a flop), 20 otherwise (the fallback).
//   ngd_fx_when_deep  a psrc at F 0 whose y is the LSB of a 16-bit add into
//                     the parent's flops: from 0 it converges; held to 20
//                     (the old single budget) it does not, the control
//   ngd_fx_when_wire  a psrc at its default F (1) wired straight into the
//                     parent's flop: the fallback's 20 converges
// tools/check-ngd.py --selftest.
module ngd_fx_when_deep (
  input  logic        clk,
  input  logic [15:0] a,
  input  logic [1:0]  d,
  output logic [15:0] o
);
  logic [15:0] a_q;
  logic [1:0]  d_q;
  logic        y;
  always_ff @(posedge clk) begin
    a_q <= a;
    d_q <= d;
  end
  ngd_fx_psrc #(.F(1'b0)) u_src (.clk(clk), .d(d_q), .y(y));
  always_ff @(posedge clk) o <= a_q + {15'd0, y};
endmodule

module ngd_fx_when_wire (
  input  logic       clk,
  input  logic [1:0] d,
  output logic       o
);
  logic [1:0] d_q;
  logic       y;
  always_ff @(posedge clk) d_q <= d;
  ngd_fx_psrc u_src (.clk(clk), .d(d_q), .y(y));
  always_ff @(posedge clk) o <= y;
endmodule
