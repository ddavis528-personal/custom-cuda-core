//===-- bad_conn12.sv - lint fixture for a hop's output the lint cannot read ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (OA-495)
//
// Every violation is intentional. tools/check-1d.sh fails if any stops
// firing here. DO NOT FIX THE VIOLATIONS IN THIS FILE.
//
// reference_urhp names a registered hop "u_d.a_cy02h>r_cy03h>y_cy03h"
// through reference_udc, whose y_cy03h is driven by an instance's port, not
// by an assignment, so the lint reads no dependency for it. Before OI-439
// (2), the hop check crashed on such an output (TypeError: tuple | set);
// it must refuse the hop, naming the output.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_ubuf (
  input  logic a,
  output logic y
);
  assign y = a;
endmodule

module reference_udc (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy02h,
  output logic y_cy03h
);
  logic r_cy03h;
  always_ff @(posedge reference_core_clk) r_cy03h <= a_cy02h;
  reference_ubuf u_b (.a(r_cy03h), .y(y_cy03h));
endmodule

module reference_urhp (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  output logic ue_cy02h
);
  logic uy_cy03h;
  logic um_cy04h;
  reference_pc u_c (.reference_core_clk, .ref_rst_r00h, .v_cy01h(um_cy04h), .e_cy02h(ue_cy02h));
  reference_udc u_d (.reference_core_clk, .ref_rst_r00h, .a_cy02h(ue_cy02h), .y_cy03h(uy_cy03h));
  always_ff @(posedge reference_core_clk) um_cy04h <= uy_cy03h;
  `CCV_ASSERT(conn_m_fresh, !(um_cy04h && ue_cy02h))
endmodule

`undef CCV_CLK
`undef CCV_RST
