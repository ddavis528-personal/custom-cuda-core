//===-- bad_compound.sv - lint fixture for compound assignments ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 (stage tags)
//
// Every violation is intentional. tools/check-1d.sh fails if any stops
// firing here. DO NOT FIX THE VIOLATIONS IN THIS FILE.
//
// A compound assignment, "x |= y", reads both x and y. acc_cy01h ORs in a
// stage-04 register through "|=", so its logic gives stage 04, not 01; the
// lint once read no compound assignment at all and saw nothing here.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_cmpd (
  input  logic       reference_core_clk,
  input  logic       ref_rst_r00h,
  input  logic [3:0] a_in_cy00h,
  input  logic [3:0] b_in_cy03h,
  output logic       acc_out_cy02h
);
  logic [3:0] a_cy01h;
  logic [3:0] b_cy04h;
  always_ff @(posedge reference_core_clk) begin
    a_cy01h <= a_in_cy00h;
    b_cy04h <= b_in_cy03h;
  end
  logic acc_cy01h;
  always_comb begin
    acc_cy01h = 1'b0;
    for (int i = 0; i < 4; i++) acc_cy01h |= a_cy01h[i] & b_cy04h[i];
  end
  always_ff @(posedge reference_core_clk) acc_out_cy02h <= acc_cy01h;
endmodule

`undef CCV_CLK
`undef CCV_RST
