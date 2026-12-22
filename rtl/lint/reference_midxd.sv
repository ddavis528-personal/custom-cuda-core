//===-- reference_midxd.sv - lint fixture: a D-side net, two indices -===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 and CCV-L29 (stage tags)
//
// Compliant. tools/check-1d.sh fails if the lint finds anything here.
//
// nx_cy01h is read only by the always_ff of q_cy02h, the register it
// feeds, so it is D-side and may read stage 02 (CCV-L29). It is written as
// "nx_cy01h[i][j] = ...": a target with any number of indices is no read
// of it, so the lines that build it keep it D-side (EI-43, DI-303).
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_midxd (
  input  logic       reference_core_clk,
  input  logic       ref_rst_r00h,
  input  logic [3:0] a_in_cy00h,
  input  logic [3:0] c_in_cy01h,
  output logic       q_out_cy03h
);
  logic [3:0] a_cy01h;
  logic [3:0] c_cy02h;
  always_ff @(posedge reference_core_clk) begin
    a_cy01h <= a_in_cy00h;
    c_cy02h <= c_in_cy01h;
  end
  logic [3:0] nx_cy01h [2];
  always_comb begin
    for (int i = 0; i < 2; i++)
      for (int j = 0; j < 4; j++) nx_cy01h[i][j] = a_cy01h[j] & c_cy02h[j];
  end
  logic [3:0] q_cy02h [2];
  always_ff @(posedge reference_core_clk) begin
    q_cy02h[0] <= nx_cy01h[0];
    q_cy02h[1] <= nx_cy01h[1];
  end
  always_ff @(posedge reference_core_clk) q_out_cy03h <= |(q_cy02h[0] | q_cy02h[1]);
endmodule

`undef CCV_CLK
`undef CCV_RST
