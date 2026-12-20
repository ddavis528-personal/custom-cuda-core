//===-- reference_cmpdd.sv - lint fixture: a D-side net built by "|=" -===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 and CCV-L29 (stage tags)
//
// Compliant. tools/check-1d.sh fails if the lint finds anything here.
//
// fe_d_cy01h is read only by the always_ff of fe_q_cy02h, the register it
// feeds, so it is D-side and may read stage 02 (CCV-L29). It is built by
// "|=": the target of a compound assignment is no read of it, so the lines
// that build it keep it D-side (MI-225).
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_cmpdd (
  input  logic       reference_core_clk,
  input  logic       ref_rst_r00h,
  input  logic [3:0] a_in_cy00h,
  input  logic [3:0] c_in_cy01h,
  output logic       fe_out_cy03h
);
  logic [3:0] a_cy01h;
  logic [3:0] c_cy02h;
  always_ff @(posedge reference_core_clk) begin
    a_cy01h <= a_in_cy00h;
    c_cy02h <= c_in_cy01h;
  end
  logic fe_d_cy01h;
  always_comb begin
    fe_d_cy01h = 1'b0;
    for (int i = 0; i < 4; i++) fe_d_cy01h |= a_cy01h[i] & c_cy02h[i];
  end
  logic fe_q_cy02h;
  always_ff @(posedge reference_core_clk) fe_q_cy02h <= fe_d_cy01h;
  always_ff @(posedge reference_core_clk) fe_out_cy03h <= fe_q_cy02h;
endmodule

`undef CCV_CLK
`undef CCV_RST
