// The syu_ans bench's top (test/syu/ans_tb.cpp): syu_ans closing the loop
// with 32 slices (S16): ans drives every slice's credit flops (can, cxok)
// and reads their candidate, won-deferred, wake and flag flops, as the
// block will wire them; the bench drives bar's and front's flops and the
// ends' credits from the model's trace. The state the bench compares is
// read through hierarchical references (the bench only; the RTL has no
// debug port).
module syu_ans_tb (
  input  logic              syu_core_clk,
  input  logic              rst_n,
  // Each event decoded at its source (R1): a bit a context.
  input  logic [31:0]       xhit, input logic [31:0] o1hit, input logic [31:0] c1hit,
  input  logic              kv,
  input  logic [31:0]       mhit, input logic [4:0] mk,   // mk: {arm, mwait, nanowait, phase, wait}
  input  logic [3:0]        mid, input logic mheld, input logic mpar, input logic [31:0] maux,
  input  logic [31:0]       missue, input logic [31:0] mguard, input logic [31:0] mmet, input logic [31:0] mexp,
  input  logic [31:0]       o2hit, input logic [3:0] o2op,  // o2op: {restore, demote, alloc, free}
  input  logic [2:0]        o2sl,
  input  logic [31:0]       c2hit, input logic [3:0] c2id,
  input  logic              c2par, input logic c2first, input logic c2final,
  input  logic [31:0]       kmask, input logic [1:0] kep,
  input  logic [31:0]       twhit, input logic [31:0] mwhit,
  input  logic [31:0]       twl, input logic [31:0] mwl,   // their leads, a cycle ahead (SI-37)
  // ans's other sources: bar's X and M, front's flops, the ends' credits.
  input  logic [31:0]       xr, input logic [31:0] mt,
  input  logic              frsv, input logic fhold, input logic bhold,
  input  logic              bv, input logic ov, input logic fbusy, input logic bbusy,   // qsc's (S19)
  input  logic [3:0]        credit, input logic [3:0] stall,
  // The slices' state, as syu_ctx_tb's.
  output logic [31:0]       cfet, output logic [31:0] cooe, output logic [31:0] crdy, output logic [31:0] ccx,
  output logic [31:0]       wdr, output logic [31:0] wdx, output logic [31:0] tw, output logic [31:0] mw, output logic [31:0] ev,
  output logic [31:0][15:0] flags,     // as the model's trace: valid..killed bits 0-8, slot 9-11
  output logic [31:0][31:0] pend,
  output logic [31:0][31:0][7:0] lw,   // kind | id << 2 | expect << 6
  // Each slice's wins this cycle: [0] ooe_rel [1] fet_rel [2] rau_ready [3] the cancel.
  output logic [3:0][31:0]  swin,
  // ans's ports and state.
  output logic [2:0]        can, output logic cxok, output logic signed [5:0] cfree,
  output logic [3:0]        pv, output logic [4:0] ooe_p, output logic [36:0] fet_p, output logic [4:0] rau_p,
  output logic [36:0]       cru_p,
  output logic              kill_ack, output logic [1:0] kill_ack_epoch,
  output logic [3:0]        go, output logic [3:0] ok, output logic [3:0][2:0] cnt,
  output logic [8:0]        qv, output logic [8:0][4:0] qw, output logic [8:0][31:0] qc, output logic [80:0] qa,
  output logic [2:0]        rsv, output logic push, output logic push0, output logic pop,
  output logic              px, output logic [3:0] pi,
  output logic              qsc, output logic kq, output logic kpend, output logic [3:0] vld
);
  logic [31:0] wp, armed;
  // P15: ans's cfree and counts are a credit behind (crq, the credit's
  // flop); the bench compares the credits held, the model's.
  logic signed [5:0] cfree_a;
  logic              cfcr;
  logic              kqc;   // ans's kq copy, every slice's
  assign cfree = cfree_a + 6'(cfcr);
  logic [2:0]        cana, cancr;   // can's terms, and cxok's (each slice's form)
  logic              cxa, cxb, cxcr;
  assign can  = cana | cancr;
  assign cxok = cxa || (cxcr && cxb);
  for (genvar i = 0; i < 32; i++) begin : g
    logic [2:0] slot;
    syu_ctx #(.C(i)) u (
      .syu_core_clk, .rst_n,
      .xhit_cb01h(xhit[i]), .o1hit_cb01h(o1hit[i]), .c1hit_cb01h(c1hit[i]), .kv_cb01h(kv), .kq_cb02h(kqc),
      .mhit_cb02h(mhit[i]), .mkw_cb02h(mk[0]), .mkp_cb02h(mk[1]), .mkn_cb02h(mk[2]), .mkm_cb02h(mk[3]),
      .mka_cb02h(mk[4]), .mid_cb02h(mid), .mheld_cb02h(mheld), .mpar_cb02h(mpar), .maux_cb02h(|maux),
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
      .armed_o_cb03h(armed[i]), .wp_o_cb03h(wp[i]), .tl_o_cb03h(flags[i][5]), .cp_o_cb03h(ccx[i]),
      .killed_o_cb03h(flags[i][8]), .t0_o_cb03h(), .tw_o_cb03h(tw[i]), .mw_o_cb03h(mw[i]),
      .wdr_o_cb03h(wdr[i]), .wdx_o_cb03h(wdx[i]), .ev_o_cb02h(ev[i])
    );
    assign flags[i][3] = armed[i];
    assign flags[i][4] = wp[i];
    assign flags[i][6] = u.rp_q_cb03h;
    assign flags[i][7] = ccx[i];
    assign flags[i][11:9] = slot;
    assign flags[i][15:12] = '0;
    assign swin[0][i] = u.wooe_cb03h;
    assign swin[1][i] = u.wfet_cb03h;
    assign swin[2][i] = u.wrdy_cb03h;
    assign swin[3][i] = u.wcx_cb03h;
    for (genvar l = 0; l < 32; l++) begin : gl
      assign lw[i][l] = {1'b0, u.lwe_q_cb03h[l], u.lwi_q_cb03h[4*l +: 4], u.lwk_q_cb03h[2*l +: 2]};
    end
  end
  syu_ans a (
    .syu_core_clk, .rst_n,
    .kv_cb01h(kv), .bv_cb01h(bv), .ov_cb01h(ov), .fbusy_cb02h(fbusy), .bbusy_cb02h(bbusy),
    .xr_cb02h(xr), .mt_cb02h(mt), .mkn_cb02h(mk[2]), .mkm_cb02h(mk[3]), .maux_cb02h(maux),
    .frsv_cb02h(frsv), .fhold_cb02h(fhold), .bhold_cb02h(bhold), .kmask_cb02h(kmask), .kep_cb02h(kep),
    .credit_cb02h(credit), .stall_cb02h(stall),
    .cfet_cb03h(cfet), .cooe_cb03h(cooe), .crdy_cb03h(crdy), .ccx_cb03h(ccx), .wdr_cb03h(wdr), .wdx_cb03h(wdx),
    .tw_cb03h(tw), .mw_cb03h(mw), .ev_cb02h(ev), .wp_cb03h(wp), .armed_cb03h(armed), .pend_cb03h(pend),
    .cana_o_cb03h(cana), .cancr_o_cb03h(cancr), .cxa_o_cb03h(cxa), .cxb_o_cb03h(cxb), .cxcr_o_cb03h(cxcr), .cfree_o_cb03h(cfree_a), .cfcr_o_cb03h(cfcr), .kq_o_cb02h(kqc),
    .ooe_v_o_cb03h(pv[0]), .ooe_p_o_cb04h(ooe_p), .fet_v_o_cb03h(pv[1]), .fet_p_o_cb04h(fet_p), .rau_v_o_cb03h(pv[2]), .rau_p_o_cb04h(rau_p),
    .cru_v_o_cb03h(pv[3]), .cru_p_o_cb04h(cru_p), .kill_ack_o_cb03h(kill_ack), .kill_ack_epoch_o_cb03h(kill_ack_epoch),
    .qsc_o_cb03h(qsc)
`ifdef CCV_CHECK
    , .cqn_o_cb03h()
`endif
  );
  assign kq = a.kq_q_cb02h;
  assign kpend = a.kpend_q_cb03h;
  assign vld = a.vld_cb03h;
  assign go = a.go_cb03h;
  assign ok = a.ok_cb03h;
  for (genvar k = 0; k < 4; k++) begin : gk
    assign cnt[k] = a.cnt_cb03h[3*k +: 3] + 3'(a.crq_q_cb03h[k]);
  end
  for (genvar i = 0; i < 9; i++) begin : gq
    assign qw[i] = a.qw_q_cb03h[5*i +: 5];
    assign qc[i] = a.qc_q_cb03h[32*i +: 32];
  end
  assign qv = a.qv_q_cb03h;
  assign qa = a.ao_q_cb03h;
  // The reservation, the bench's own count (no flop of ans's holds it: ans
  // reads only its changes, into cfree): D's take a cycle on, less M's
  // record D reserved for and a killed X's.
  logic [4:0] rsv_n;
  logic [2:0] rsv_r;
  assign rsv_n = 5'(rsv_r) + 5'(frsv) - 5'(a.mres_cb02h) - 5'(a.xdec_cb02h);
  always_ff @(posedge syu_core_clk)
    if (!rst_n) rsv_r <= '0;
    else begin
      if (rsv_n[4] || rsv_n > 5'(ccv_params_pkg::CCV_CREDIT_DEPTH))
        $fatal(1, "syu_ans_tb: the reservation %0d is out of range", $signed(rsv_n));
      rsv_r <= rsv_n[2:0];
    end
  assign rsv = rsv_r;
  assign push = a.push_cb03h;
  assign push0 = a.push0_cb03h;
  assign pop = a.gpop_cb03h;
  assign px = a.px_q_cb03h;
  always_comb begin
    pi = '0;
    for (int i = 0; i < 9; i++) if (a.ph_q_cb03h[i]) pi = 4'(i);
  end
endmodule
