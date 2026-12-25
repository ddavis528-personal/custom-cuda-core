//===-- reference_lgcap.sv - an outside leg's capture ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection, the outside
//       leg (MA 707 on MI-262; IN-180, IN-181)
//
// The capture: the response's id, a register on, back to the reader
// (reference_lgtop.sv).
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_lgcap (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic [3:0] rid_cy05h,
  output logic [3:0] rid_cy06h
);
  always_ff @(posedge reference_core_clk) rid_cy06h <= rid_cy05h;
endmodule

`undef CCV_CLK
`undef CCV_RST
