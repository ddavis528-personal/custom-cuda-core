//===-- reference_lgtop.sv - a cross-module loop closing through another block ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection, the outside
//       leg (MA 707 on MI-262; IN-180, IN-181)
//
// MIU's ids.qid in small (MI-262, MA 707): u_rd's input reads u_cap's id,
// 4 stages ahead, and the loop closes outside this module: u_rd's id goes
// out through u_snd on lq_payload.id, reference_lgblk answers with it on
// lb_payload.id, and u_cap brings it back. reference_lgtop.feedback.json
// names the leg, "outside", and lists reference_lgblk in "loop" where it lies
// (control conn-leg-dup).
// tools/check-1d.sh fails if ANY finding is reported here.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_lgtop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  output reference_lgq_t lq_payload,
  input  reference_lgb_t lb_payload,
  output logic [3:0] id_cy03h
);
  logic [3:0] snd_id_cy04h, cap_rid_cy06h;
  reference_lgrd u_rd (
    .reference_core_clk, .ref_rst_r00h, .q_cy02h(cap_rid_cy06h), .id_cy03h(id_cy03h));
  reference_lgsnd u_snd (
    .reference_core_clk, .ref_rst_r00h, .id_cy03h(id_cy03h), .id_cy04h(snd_id_cy04h));
  reference_lgcap u_cap (
    .reference_core_clk, .ref_rst_r00h, .rid_cy05h(lb_payload.id), .rid_cy06h(cap_rid_cy06h));
  assign lq_payload = {snd_id_cy04h, 8'd0};
  `CCV_ASSERT(conn_leg_fresh, !(id_cy03h == cap_rid_cy06h))
endmodule

`undef CCV_CLK
`undef CCV_RST
