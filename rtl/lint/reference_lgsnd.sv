//===-- reference_lgsnd.sv - an outside leg's sender ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection, the outside
//       leg (MA 707 on MI-262; IN-180, IN-181)
//
// The sender: the id, a register on, onto the request (reference_lgtop.sv).
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_lgsnd (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic [3:0] id_cy03h,
  output logic [3:0] id_cy04h
);
  always_ff @(posedge reference_core_clk) id_cy04h <= id_cy03h;
endmodule

`undef CCV_CLK
`undef CCV_RST
