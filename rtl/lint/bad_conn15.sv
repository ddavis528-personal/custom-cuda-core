//===-- bad_conn15.sv - outside legs refused (MA 707) ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection, the outside
//       leg (MA 707 on MI-262; IN-180, IN-181)
//
// reference_lgtop.sv's loop through another block, eight ways wrong, each
// refused by tools/check-1d.sh: the other block drops the id
// (reference_lgblkz) or types its port otherwise (reference_lgblkt); the
// id leaves on another field; the capture reads another field back; the
// request is assigned whole, not one element per field; the leg is
// malformed; the loop omits the other block; {i} outside a per-writer loop.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

// reference_lztop: the other block drops the id.
module reference_lztop (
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

// reference_lttop: the other block's request port is of another type.
module reference_lttop (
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

// reference_lotop: the sender's id leaves on the address, not the id.
module reference_lotop (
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
  assign lq_payload = {4'd0, {4'd0, snd_id_cy04h}};
  `CCV_ASSERT(conn_leg_fresh, !(id_cy03h == cap_rid_cy06h))
endmodule

// reference_lbtop: the capture takes the response's data, not its id.
module reference_lbtop (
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
    .reference_core_clk, .ref_rst_r00h, .rid_cy05h(lb_payload.data[3:0]), .rid_cy06h(cap_rid_cy06h));
  assign lq_payload = {snd_id_cy04h, 8'd0};
  `CCV_ASSERT(conn_leg_fresh, !(id_cy03h == cap_rid_cy06h))
endmodule

// reference_lwtop: the request is assigned whole from three elements, not one per field.
module reference_lwtop (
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
  assign lq_payload = {snd_id_cy04h[3:2], snd_id_cy04h[1:0], 8'd0};
  `CCV_ASSERT(conn_leg_fresh, !(id_cy03h == cap_rid_cy06h))
endmodule

// reference_lmtop: the leg names no way back.
module reference_lmtop (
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

// reference_lstop: the loop does not list the other block.
module reference_lstop (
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

// reference_litop: a field reads {i} in a loop not written per writer.
module reference_litop (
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
