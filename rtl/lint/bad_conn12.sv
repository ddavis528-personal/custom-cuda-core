//===-- bad_conn12.sv - per-kind cross-module loops refused (MA 632) ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (MA 631, MA 632;
//       DI-271)
//
// reference_ktop.sv's per-kind key four ways wrong, each refused by
// tools/check-1d.sh: reference_kmtop's u_rd1 is no loop, so the key holds for
// u_rd0 only (each covered instance is verified); reference_kntop's key names
// a child it has no instance of; reference_kdtop declares u_rd1 both per
// instance and per kind; reference_kitop's instances end in no number while
// its fields read {i}.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_kmtop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy01h,
  output logic o_cy03h
);
  logic ms0_cy03h, l00_cy06h;
  reference_rd u_rd0 (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h), .l0_cy02h(l00_cy06h),
    .ms_cy03h(ms0_cy03h));
  reference_wr u_wr0 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms0_cy03h), .l0_cy06h(l00_cy06h));
  `CCV_ASSERT(conn_l0_fresh0, !(ms0_cy03h && l00_cy06h))
  logic ms1_cy03h, l01_cy06h;
  reference_rd u_rd1 (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h), .l0_cy02h(a_cy01h),
    .ms_cy03h(ms1_cy03h));
  reference_wr u_wr1 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms1_cy03h), .l0_cy06h(l01_cy06h));
  `CCV_ASSERT(conn_l0_fresh1, !(ms1_cy03h && l01_cy06h))
  assign o_cy03h = ms0_cy03h;
endmodule

module reference_kntop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy01h,
  output logic o_cy03h
);
  logic ms0_cy03h, l00_cy06h;
  reference_rd u_rd0 (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h), .l0_cy02h(l00_cy06h),
    .ms_cy03h(ms0_cy03h));
  reference_wr u_wr0 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms0_cy03h), .l0_cy06h(l00_cy06h));
  `CCV_ASSERT(conn_l0_fresh0, !(ms0_cy03h && l00_cy06h))
  assign o_cy03h = ms0_cy03h;
endmodule

module reference_kdtop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy01h,
  output logic o_cy03h
);
  logic ms0_cy03h, l00_cy06h;
  reference_rd u_rd0 (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h), .l0_cy02h(l00_cy06h),
    .ms_cy03h(ms0_cy03h));
  reference_wr u_wr0 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms0_cy03h), .l0_cy06h(l00_cy06h));
  `CCV_ASSERT(conn_l0_fresh0, !(ms0_cy03h && l00_cy06h))
  logic ms1_cy03h, l01_cy06h;
  reference_rd u_rd1 (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h), .l0_cy02h(l01_cy06h),
    .ms_cy03h(ms1_cy03h));
  reference_wr u_wr1 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms1_cy03h), .l0_cy06h(l01_cy06h));
  `CCV_ASSERT(conn_l0_fresh1, !(ms1_cy03h && l01_cy06h))
  assign o_cy03h = ms0_cy03h;
endmodule

module reference_kitop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy01h,
  output logic o_cy03h
);
  logic ms0_cy03h, l00_cy06h;
  reference_rd u_rda (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h), .l0_cy02h(l00_cy06h),
    .ms_cy03h(ms0_cy03h));
  reference_wr u_wra (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms0_cy03h), .l0_cy06h(l00_cy06h));
  `CCV_ASSERT(conn_l0_fresh0, !(ms0_cy03h && l00_cy06h))
  assign o_cy03h = ms0_cy03h;
endmodule

`undef CCV_CLK
`undef CCV_RST
