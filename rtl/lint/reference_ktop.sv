//===-- reference_ktop.sv - a cross-module loop declared per kind ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (MA 631, MA 632;
//       DI-271)
//
// reference_top.sv's L0 refill loop, twice: u_rd0/u_wr0 and u_rd1/u_wr1, the
// DCU's per-bank shape (dcu_bctl #(.BANK(n)) u_bctlN). One per-kind key in
// reference_ktop.feedback.json, "reference_rd[*].l0_cy02h", stands for
// u_rd0.l0_cy02h and u_rd1.l0_cy02h, each verified as its own per-instance
// key would be, with {i} the instance's number in "from", "loop" and
// "assert" (conn_l0_fresh0, conn_l0_fresh1; control conn-l0-dup).
// tools/check-1d.sh fails if ANY finding is reported here.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_ktop (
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
  assign o_cy03h = ms0_cy03h ^ ms1_cy03h;
endmodule

`undef CCV_CLK
`undef CCV_RST
