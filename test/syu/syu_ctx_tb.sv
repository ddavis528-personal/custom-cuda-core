// The syu_ctx bench's top (test/syu/ctx_tb.cpp): 32 slices on the buses
// syu_bar, syu_front and syu_ans would drive, each event decoded at its
// source to a bit a context (R1), each slice's all-slices
// inputs from every slice's flops, and the state the bench compares,
// read through hierarchical references (the bench only; the RTL has no
// debug port).
module syu_ctx_tb (
  input  logic              syu_core_clk,
  input  logic              rst_n,
  // Each event decoded at its source (R1): a bit a context.
  input  logic [31:0]       xhit, input logic [31:0] o1hit, input logic [31:0] c1hit,
  input  logic              kv,
  input  logic [31:0]       mhit, input logic [4:0] mk,   // mk: {arm, mwait, nanowait, phase, wait}
  input  logic [3:0]        mid, input logic mheld, input logic mpar, input logic maux,
  input  logic [31:0]       missue, input logic [31:0] mguard, input logic [31:0] mmet, input logic [31:0] mexp,
  input  logic [31:0]       o2hit, input logic [3:0] o2op,  // o2op: {restore, demote, alloc, free}
  input  logic [2:0]        o2sl,
  input  logic [31:0]       c2hit, input logic [3:0] c2id,
  input  logic              c2par, input logic c2first, input logic c2final,
  input  logic [31:0]       kmask,
  input  logic [2:0]        can, input logic cxok,
  input  logic [31:0]       twhit, input logic [31:0] mwhit,
  input  logic [31:0]       twl, input logic [31:0] mwl,   // their leads, a cycle ahead (SI-37)
  output logic [31:0]       cfet, output logic [31:0] cooe, output logic [31:0] crdy, output logic [31:0] ccx,
  output logic [31:0]       wdr, output logic [31:0] wdx, output logic [31:0] tw, output logic [31:0] mw, output logic [31:0] ev,
  output logic [31:0][15:0] flags,     // as the model's trace: valid..killed bits 0-8, slot 9-11
  output logic [31:0][31:0] pend,
  output logic [31:0][31:0][7:0] lw    // kind | id << 2 | expect << 6
);
  // ans's kill flop, kq (one for every slice).
  logic kq;
  always_ff @(posedge syu_core_clk) kq <= rst_n && kv;
  // ans's credit terms (P15): the trace's can and cxok, split by turns
  // between ok's register and a landed credit.
  logic sp;
  always_ff @(posedge syu_core_clk) sp <= rst_n && !sp;
  logic [2:0] cana, cancr;
  logic       cxa, cxb, cxcr;
  assign cana  = sp ? 3'b0 : can;
  assign cancr = sp ? can : 3'b0;
  assign cxa   = sp ? 1'b0 : cxok;
  assign cxcr  = sp;
  assign cxb   = sp ? cxok : 1'b1;
  for (genvar i = 0; i < 32; i++) begin : g
    logic [2:0] slot;
    syu_ctx #(.C(i)) u (
      .syu_core_clk, .rst_n,
      .xhit_cb01h(xhit[i]), .o1hit_cb01h(o1hit[i]), .c1hit_cb01h(c1hit[i]), .kv_cb01h(kv), .kq_cb02h(kq),
      .mhit_cb02h(mhit[i]), .mkw_cb02h(mk[0]), .mkp_cb02h(mk[1]), .mkn_cb02h(mk[2]), .mkm_cb02h(mk[3]),
      .mka_cb02h(mk[4]), .mid_cb02h(mid), .mheld_cb02h(mheld), .mpar_cb02h(mpar), .maux_cb02h(maux),
      .missue_cb02h(missue), .mguard_cb02h(mguard), .mmet_cb02h(mmet), .mexp_cb02h(mexp),
      .o2hit_cb02h(o2hit[i]), .o2f_cb02h(o2op[0]), .o2a_cb02h(o2op[1]), .o2d_cb02h(o2op[2]), .o2r_cb02h(o2op[3]),
      .o2sl_cb02h(o2sl),
      .c2hit_cb02h(c2hit[i]), .c2id_cb02h(c2id), .c2par_cb02h(c2par),
      .c2first_cb02h(c2first), .c2final_cb02h(c2final), .kmask_cb02h(kmask),
      .cana_cb02h(cana), .cancr_cb02h(cancr),
      .cxa_cb02h(cxa), .cxb_cb02h(cxb), .cxcr_cb02h(cxcr), .twhit_cb02h(twhit[i]), .mwhit_cb02h(mwhit[i]),
      .twl_cb01h(twl[i]), .mwl_cb01h(mwl[i]),
      .cfet_cb03h(cfet), .cooe_cb03h(cooe), .crdy_cb03h(crdy), .ccx_cb03h(ccx),
      .wdr_cb03h(wdr), .wdx_cb03h(wdx), .tw_cb03h(tw), .mw_cb03h(mw), .ev_cb02h(ev),
      .cfet_o_cb03h(cfet[i]), .cooe_o_cb03h(cooe[i]), .crdy_o_cb03h(crdy[i]), .pend_o_cb03h(pend[i]),
      .valid_o_cb03h(flags[i][0]), .slot_o_cb03h(slot), .res_o_cb03h(flags[i][1]), .held_o_cb03h(flags[i][2]),
      .armed_o_cb03h(flags[i][3]), .wp_o_cb03h(flags[i][4]), .tl_o_cb03h(flags[i][5]), .cp_o_cb03h(ccx[i]),
      .killed_o_cb03h(flags[i][8]), .t0_o_cb03h(), .tw_o_cb03h(tw[i]), .mw_o_cb03h(mw[i]),
      .wdr_o_cb03h(wdr[i]), .wdx_o_cb03h(wdx[i]), .ev_o_cb02h(ev[i])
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
