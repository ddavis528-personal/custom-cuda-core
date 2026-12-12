//===-- reference_mtop.sv - a cross-module loop of several writers ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (OA-630,
//       OI-344)
//
// u_rat's retirement inputs' shape (OI-344): one reader input concatenates
// three writers' nets, most significant first, each written 4 stages past
// the reader's input tag. Declared in reference_mtop.feedback.json with
// "from" listing the writers in the concatenation's order; the stale-read
// assertion is conn_l0m_fresh and the bench control that breaks it is
// conn-l0m-dup. tools/check-1d.sh fails if ANY finding is reported here;
// bad_conn11.sv drops a writer, swaps two, and puts one a stage off.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_mtop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy01h,
  output logic ms_cy03h,
  output logic w2_l0_cy06h,
  output logic w1_l0_cy06h,
  output logic w0_l0_cy06h
);
  reference_mrd u_rd (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h),
    .l0_cy02h({w2_l0_cy06h, w1_l0_cy06h, w0_l0_cy06h}), .ms_cy03h(ms_cy03h));
  reference_wr u_w2 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .l0_cy06h(w2_l0_cy06h));
  reference_wr u_w1 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .l0_cy06h(w1_l0_cy06h));
  reference_wr u_w0 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .l0_cy06h(w0_l0_cy06h));
  `CCV_ASSERT(conn_l0m_fresh, !(ms_cy03h && (w2_l0_cy06h || w1_l0_cy06h || w0_l0_cy06h)))
endmodule

`undef CCV_CLK
`undef CCV_RST
