//===-- reference_lgrd.sv - an outside leg's reader ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection, the outside
//       leg (MA 707 on MI-262; IN-180, IN-181)
//
// The reader: its input q_cy02h, the id the response brought back, steps the
// id it sends next (reference_lgtop.sv).
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_lgrd (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic [3:0] q_cy02h,
  output logic [3:0] id_cy03h
);
  logic [3:0] n_cy02h;
  assign n_cy02h = q_cy02h + 4'd1;
  always_ff @(posedge reference_core_clk) id_cy03h <= n_cy02h;
endmodule

`undef CCV_CLK
`undef CCV_RST
