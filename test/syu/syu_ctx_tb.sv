// The syu_ctx bench's top (test/syu/ctx_tb.cpp): 32 slices on the buses
// syu_bar, syu_front and syu_ans would drive, each slice's all-slices
// inputs from every slice's flops, and the state the bench compares,
// read through hierarchical references (the bench only; the RTL has no
// debug port).
module syu_ctx_tb (
  input  logic              syu_core_clk,
  input  logic              rst_n,
  input  logic              xv, input logic [4:0] xctx, input logic [2:0] xkind,
  input  logic              o1v, input logic [1:0] o1op, input logic [4:0] o1w, input logic [31:0] o1mask,
  input  logic              c1v, input logic [2:0] c1sl,
  input  logic              kv,
  input  logic              mv, input logic [4:0] mctx, input logic [2:0] mkind, input logic [3:0] mid,
  input  logic              mheld, input logic mpar, input logic maux,
  input  logic [31:0]       missue, input logic [31:0] mguard, input logic [31:0] mmet, input logic [31:0] mexp,
  input  logic              o2v, input logic [1:0] o2op, input logic [4:0] o2w, input logic [2:0] o2sl,
  input  logic [31:0]       o2mask,
  input  logic              c2v, input logic [2:0] c2sl, input logic [3:0] c2id,
  input  logic              c2par, input logic c2first, input logic c2final,
  input  logic [31:0]       kmask,
  input  logic [2:0]        can, input logic cxok,
  input  logic              twv, input logic [4:0] twid, input logic mwv, input logic [4:0] mwid,
  output logic [31:0]       cfet, output logic [31:0] cooe, output logic [31:0] crdy, output logic [31:0] ccx,
  output logic [31:0]       wdr, output logic [31:0] wdx, output logic [31:0] tw, output logic [31:0] mw,
  output logic [31:0][15:0] flags,     // as the model's trace: valid..killed bits 0-8, slot 9-11
  output logic [31:0][31:0] pend,
  output logic [31:0][31:0][7:0] lw    // kind | id << 2 | expect << 6
);
  for (genvar i = 0; i < 32; i++) begin : g
    logic [2:0] slot;
    syu_ctx #(.C(i)) u (
      .syu_core_clk, .rst_n,
      .xv_cb01h(xv), .xctx_cb01h(xctx), .xkind_cb01h(xkind),
      .o1v_cb01h(o1v), .o1op_cb01h(o1op), .o1w_cb01h(o1w), .o1mb_cb01h(o1mask[i]),
      .c1v_cb01h(c1v), .c1sl_cb01h(c1sl), .kv_cb01h(kv),
      .mv_cb02h(mv), .mctx_cb02h(mctx), .mkind_cb02h(mkind), .mid_cb02h(mid), .mheld_cb02h(mheld),
      .mpar_cb02h(mpar), .maux_cb02h(maux), .missue_cb02h(missue), .mguard_cb02h(mguard),
      .mmet_cb02h(mmet), .mexp_cb02h(mexp),
      .o2v_cb02h(o2v), .o2op_cb02h(o2op), .o2w_cb02h(o2w), .o2sl_cb02h(o2sl), .o2mb_cb02h(o2mask[i]),
      .c2v_cb02h(c2v), .c2sl_cb02h(c2sl), .c2id_cb02h(c2id), .c2par_cb02h(c2par),
      .c2first_cb02h(c2first), .c2final_cb02h(c2final), .kmask_cb02h(kmask),
      .can_cb02h(can), .cxok_cb02h(cxok), .twv_cb02h(twv), .twid_cb02h(twid), .mwv_cb02h(mwv), .mwid_cb02h(mwid),
      .cfet_cb03h(cfet), .cooe_cb03h(cooe), .crdy_cb03h(crdy), .ccx_cb03h(ccx),
      .wdr_cb03h(wdr), .wdx_cb03h(wdx), .tw_cb03h(tw), .mw_cb03h(mw),
      .cfet_o_cb03h(cfet[i]), .cooe_o_cb03h(cooe[i]), .crdy_o_cb03h(crdy[i]), .pend_o_cb03h(pend[i]),
      .valid_o_cb03h(flags[i][0]), .slot_o_cb03h(slot), .res_o_cb03h(flags[i][1]), .held_o_cb03h(flags[i][2]),
      .armed_o_cb03h(flags[i][3]), .wp_o_cb03h(flags[i][4]), .tl_o_cb03h(flags[i][5]), .cp_o_cb03h(ccx[i]),
      .killed_o_cb03h(flags[i][8]), .t0_o_cb03h(), .tw_o_cb03h(tw[i]), .mw_o_cb03h(mw[i]),
      .wdr_o_cb03h(wdr[i]), .wdx_o_cb03h(wdx[i])
    );
    assign flags[i][6] = u.rp_q_cb03h;
    assign flags[i][7] = ccx[i];
    assign flags[i][11:9] = slot;
    assign flags[i][15:12] = '0;
    for (genvar l = 0; l < 32; l++) begin : gl
      assign lw[i][l] = {1'b0, u.lwe_q_cb03h[l], u.lwi_q_cb03h[4*l +: 4], u.lwk_q_cb03h[2*l +: 2]};
    end
  end
endmodule
