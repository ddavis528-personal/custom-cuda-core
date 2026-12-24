//===-- reference_pm.sv - a middle instance of reference_ptop.sv's per-writer loop: one register, 03 to 04 ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (DI-274)
// tools/check-1d.sh fails if ANY finding is reported here.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_pm (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic ms_cy03h,
  output logic ms_cy04h
);
  always_ff @(posedge reference_core_clk) ms_cy04h <= ms_cy03h;
endmodule

`undef CCV_CLK
`undef CCV_RST
