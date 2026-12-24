//===-- bad_midx.sv - lint fixture: a write with two indices ---------===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 (stage tags)
//
// Every violation is intentional. tools/check-1d.sh fails if any stops
// firing here. DO NOT FIX THE VIOLATIONS IN THIS FILE.
//
// m_cy01h is written as "m_cy01h[i][j] = ...", over a stage-04 register,
// so its logic gives stage 04, not 01. The lint once read only a target
// with one index and saw no write here at all (EI-43 (1)).
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_midx (
  input  logic       reference_core_clk,
  input  logic       ref_rst_r00h,
  input  logic [3:0] a_in_cy00h,
  input  logic [3:0] b_in_cy03h,
  output logic       m_out_cy02h
);
  logic [3:0] a_cy01h;
  logic [3:0] b_cy04h;
  always_ff @(posedge reference_core_clk) begin
    a_cy01h <= a_in_cy00h;
    b_cy04h <= b_in_cy03h;
  end
  logic [3:0] m_cy01h [2];
  always_comb begin
    for (int i = 0; i < 2; i++)
      for (int j = 0; j < 4; j++) m_cy01h[i][j] = a_cy01h[j] & b_cy04h[j];
  end
  always_ff @(posedge reference_core_clk) m_out_cy02h <= |(m_cy01h[0] | m_cy01h[1]);
endmodule

`undef CCV_CLK
`undef CCV_RST
