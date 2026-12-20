//===-- bad_conn13.sv - per-writer loops refused (DI-274) ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (OA-630;
//       DI-274, MA 633)
//
// reference_ptop.sv's per-writer loop three ways wrong, each refused by
// tools/check-1d.sh: in reference_pbtop u_w1 takes u_m0's net, so u_w1's own
// loop (u_rd -> u_m1 -> u_w1) does not close; reference_petop's loop stops
// at u_m{i}, short of each writer; reference_pntop's writers' names end in
// no number while its loop reads {i}.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_pbtop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy01h,
  output logic ms_cy03h,
  output logic l0_cy06h
);
  logic m2_cy04h, m1_cy04h, m0_cy04h;
  logic w2_l0_cy06h, w1_l0_cy06h, w0_l0_cy06h;
  reference_mrd u_rd (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h),
    .l0_cy02h({w2_l0_cy06h, w1_l0_cy06h, w0_l0_cy06h}), .ms_cy03h(ms_cy03h));
  reference_pm u_m2 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .ms_cy04h(m2_cy04h));
  reference_pw u_w2 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy04h(m2_cy04h), .l0_cy06h(w2_l0_cy06h));
  reference_pm u_m1 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .ms_cy04h(m1_cy04h));
  reference_pw u_w1 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy04h(m0_cy04h), .l0_cy06h(w1_l0_cy06h));
  reference_pm u_m0 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .ms_cy04h(m0_cy04h));
  reference_pw u_w0 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy04h(m0_cy04h), .l0_cy06h(w0_l0_cy06h));
  assign l0_cy06h = w2_l0_cy06h | w1_l0_cy06h | w0_l0_cy06h;
  `CCV_ASSERT(conn_pl_fresh, !(ms_cy03h && l0_cy06h))
endmodule

module reference_petop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy01h,
  output logic ms_cy03h,
  output logic l0_cy06h
);
  logic m2_cy04h, m1_cy04h, m0_cy04h;
  logic w2_l0_cy06h, w1_l0_cy06h, w0_l0_cy06h;
  reference_mrd u_rd (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h),
    .l0_cy02h({w2_l0_cy06h, w1_l0_cy06h, w0_l0_cy06h}), .ms_cy03h(ms_cy03h));
  reference_pm u_m2 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .ms_cy04h(m2_cy04h));
  reference_pw u_w2 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy04h(m2_cy04h), .l0_cy06h(w2_l0_cy06h));
  reference_pm u_m1 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .ms_cy04h(m1_cy04h));
  reference_pw u_w1 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy04h(m1_cy04h), .l0_cy06h(w1_l0_cy06h));
  reference_pm u_m0 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .ms_cy04h(m0_cy04h));
  reference_pw u_w0 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy04h(m0_cy04h), .l0_cy06h(w0_l0_cy06h));
  assign l0_cy06h = w2_l0_cy06h | w1_l0_cy06h | w0_l0_cy06h;
  `CCV_ASSERT(conn_pl_fresh, !(ms_cy03h && l0_cy06h))
endmodule

module reference_pntop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy01h,
  output logic ms_cy03h,
  output logic l0_cy06h
);
  logic mc_cy04h, mb_cy04h, ma_cy04h;
  logic wc_l0_cy06h, wb_l0_cy06h, wa_l0_cy06h;
  reference_mrd u_rd (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h),
    .l0_cy02h({wc_l0_cy06h, wb_l0_cy06h, wa_l0_cy06h}), .ms_cy03h(ms_cy03h));
  reference_pm u_mc (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .ms_cy04h(mc_cy04h));
  reference_pw u_wc (
    .reference_core_clk, .ref_rst_r00h, .ms_cy04h(mc_cy04h), .l0_cy06h(wc_l0_cy06h));
  reference_pm u_mb (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .ms_cy04h(mb_cy04h));
  reference_pw u_wb (
    .reference_core_clk, .ref_rst_r00h, .ms_cy04h(mb_cy04h), .l0_cy06h(wb_l0_cy06h));
  reference_pm u_ma (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .ms_cy04h(ma_cy04h));
  reference_pw u_wa (
    .reference_core_clk, .ref_rst_r00h, .ms_cy04h(ma_cy04h), .l0_cy06h(wa_l0_cy06h));
  assign l0_cy06h = wc_l0_cy06h | wb_l0_cy06h | wa_l0_cy06h;
  `CCV_ASSERT(conn_pl_fresh, !(ms_cy03h && l0_cy06h))
endmodule

`undef CCV_CLK
`undef CCV_RST
