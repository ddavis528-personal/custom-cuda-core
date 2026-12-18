//===-- reference_cdc.sv - a child whose output comes from a concatenation ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (OA-495)
//
// reference_dc.sv, with y driven from a concatenated left-hand side,
// "{y, z} = ...", as ooe_freelist drives {alloc_v, alloc_idx} (OI-439 (2)),
// and y the last port before an `ifdef'd checker port, as ooe_rename's
// home_cq04h (OI-439 (3)): before OI-439, the port parser read y as no port.
// See reference_crhp.sv.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_cdc (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy02h,
  input  logic b_cy02h,
  output logic z_cy03h,
  output logic y_cy03h
`ifdef CCV_CHECK_REFERENCE
  ,
  output logic chk_r_cy03h
`endif
);
  logic r_cy03h;
  logic s_cy03h;
  always_ff @(posedge reference_core_clk) begin
    r_cy03h <= a_cy02h;
    s_cy03h <= b_cy02h;
  end
  always_comb {y_cy03h, z_cy03h} = {r_cy03h ^ s_cy03h, s_cy03h};
`ifdef CCV_CHECK_REFERENCE
  assign chk_r_cy03h = r_cy03h;
`endif
endmodule

`undef CCV_CLK
`undef CCV_RST
