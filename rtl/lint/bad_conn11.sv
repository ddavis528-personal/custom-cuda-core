//===-- bad_conn11.sv - several-writer loops refused (OA-630) ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (OA-630,
//       OI-344)
//
// reference_mtop.sv's shape three ways wrong, each refused by
// tools/check-1d.sh: reference_mdtop's declaration drops a writer,
// reference_mstop's swaps two, and reference_mltop's u_w0 writes a stage
// early (reference_wr5, at 05), off the entry's lag by one.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_wr5 (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic ms_cy03h,
  output logic l0_cy05h
);
  logic q_cy04h;
  always_ff @(posedge reference_core_clk) begin
    q_cy04h  <= ms_cy03h;
    l0_cy05h <= q_cy04h;
  end
endmodule

module reference_mdtop (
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

module reference_mstop (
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

module reference_mltop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic a_cy01h,
  output logic ms_cy03h,
  output logic w2_l0_cy06h,
  output logic w1_l0_cy06h,
  output logic w0_l0_cy05h
);
  reference_mrd u_rd (
    .reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h),
    .l0_cy02h({w2_l0_cy06h, w1_l0_cy06h, w0_l0_cy05h}), .ms_cy03h(ms_cy03h));
  reference_wr u_w2 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .l0_cy06h(w2_l0_cy06h));
  reference_wr u_w1 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .l0_cy06h(w1_l0_cy06h));
  reference_wr5 u_w0 (
    .reference_core_clk, .ref_rst_r00h, .ms_cy03h(ms_cy03h), .l0_cy05h(w0_l0_cy05h));
  `CCV_ASSERT(conn_l0m_fresh, !(ms_cy03h && (w2_l0_cy06h || w1_l0_cy06h || w0_l0_cy05h)))
endmodule

`undef CCV_CLK
`undef CCV_RST
