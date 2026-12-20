//===-- reference_pw.sv - a writer of reference_ptop.sv's per-writer loop: 04 in, 06 out ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (DI-274)
// tools/check-1d.sh fails if ANY finding is reported here.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_pw (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic ms_cy04h,
  output logic l0_cy06h
);
  logic q_cy05h;
  always_ff @(posedge reference_core_clk) begin
    q_cy05h  <= ms_cy04h;
    l0_cy06h <= q_cy05h;
  end
endmodule

`undef CCV_CLK
`undef CCV_RST
