//===-- reference_ptop.sv - several writers, a loop per writer ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (OA-630;
//       DI-274, MA 633)
//
// reference_mtop.sv's three writers, each reached through its own middle
// instance: u_rd -> u_m<n> -> u_w<n>, the DCU's u_fix -> u_bctl<n> ->
// u_bdat<n> shape. reference_ptop.feedback.json writes the loop once,
// ["u_rd", "u_m{i}", "u_w{i}"], {i} each writer's own number, and every hop
// of each writer's loop is verified (control conn-pl-dup).
// tools/check-1d.sh fails if ANY finding is reported here.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_ptop (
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

`undef CCV_CLK
`undef CCV_RST
