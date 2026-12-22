// ccv_syu's bench top (test/syu/top_tb.cpp; S19): the block as the core
// instantiates it, its ports as plain vectors (each payload struct's bits),
// with the bench's two windows into it: the gate's quiesced (ans's qsc) and
// the absorbing state's check. The RTL has no debug port: the bench reads
// through hierarchical references.
//
// The absorbing state (S19): qsc is high only when front's and bar's work
// is done, every queue, stage and credit of theirs empty, and no slice
// holds a wake bit. Each unit asserts that its busy flop covers its state;
// this checks the chain through ans's qsc: a gate that closed on work in
// flight would lose it. A wake bit is an ungated flop whose release runs on
// the gated clock (S15), so a gate closed on one never releases it
// (CCV_MUT_TOP_QSC_NOWAKEBIT: with P14 no trace shows it as a mismatch,
// as the release's own terms keep qsc low by then; this window does). qsc
// is a flop of its terms, so a wake bit holds qsc low from the next cycle:
// the check reads last cycle's bits (wst_q).
module syu_top_tb (
  input  logic          core_clk,
  input  logic          rst_n,
  input  logic          kill_valid,
  input  logic [31:0]   kill_warp_mask,
  input  logic [1:0]    kill_epoch,
  output logic          kill_ack,
  output logic [1:0]    kill_ack_epoch,
  input  logic          dcu_mwake_valid,
  input  logic [4:0]    dcu_mwake_id,
  input  logic          cru_twake_valid,
  input  logic [4:0]    cru_twake_id,
  input  logic          csr_valid,
  input  logic [38:0]   csr_req,
  output logic [33:0]   csr_rsp,
  output logic          csr_credit,
  input  logic          ooe_syu_bar_valid,
  input  logic [111:0]  ooe_syu_bar_payload,
  output logic          ooe_syu_bar_credit,
  output logic          ooe_syu_bar_stall,
  input  logic          ooe_syu_bar_wake,
  output logic          syu_ooe_rel_valid,
  output logic [4:0]    syu_ooe_rel_payload,
  input  logic          syu_ooe_rel_credit,
  input  logic          syu_ooe_rel_stall,
  output logic          syu_ooe_rel_wake,
  output logic          syu_fet_rel_valid,
  output logic [36:0]   syu_fet_rel_payload,
  input  logic          syu_fet_rel_credit,
  input  logic          syu_fet_rel_stall,
  output logic          syu_fet_rel_wake,
  output logic          syu_rau_ready_valid,
  output logic [4:0]    syu_rau_ready_payload,
  input  logic          syu_rau_ready_credit,
  input  logic          syu_rau_ready_stall,
  output logic          syu_rau_ready_wake,
  output logic          syu_cru_wait_valid,
  output logic [36:0]   syu_cru_wait_payload,
  input  logic          syu_cru_wait_credit,
  input  logic          syu_cru_wait_stall,
  output logic          syu_cru_wait_wake,
  input  logic          rau_syu_alloc_valid,
  input  logic [57:0]   rau_syu_alloc_payload,
  output logic          rau_syu_alloc_credit,
  output logic          rau_syu_alloc_stall,
  input  logic          rau_syu_alloc_wake,
  // DFT (TI-958): the macros' BIST, repair and scan pins, held 0 by the bench.
  input  logic                 bist_g1_en,
  input  logic                 bist_g1_re,
  input  logic [5-1:0]         bist_g1_raddr,
  input  logic                 bist_g1_we,
  input  logic [5-1:0]         bist_g1_waddr,
  input  logic [256-1:0]       bist_g1_wdata,
  input  logic                 rep_bar_rf0_row_en,
  input  logic [5-1:0]         rep_bar_rf0_row,
  input  logic                 rep_bar_rf1_row_en,
  input  logic [5-1:0]         rep_bar_rf1_row,
  input  logic                 scan_en,
  input  logic                 test_en,
  output logic          clk_gated,
  output logic          qsc,
  output logic          absorb_bad
);
  ccv_syu u (.*);
  assign qsc = u.qsc_cb03h;
  logic fst, bst, wst, wst_q;
  assign fst = u.u_front.vb_q_cb01h || u.u_front.vo_q_cb01h || (|u.u_front.bv_q_cb01h) ||
               (|u.u_front.ov_q_cb01h) || u.u_front.frv_q_cb01h || u.u_front.fxv_q_cb01h ||
               u.u_front.o1v_q_cb01h || u.u_front.o2v_q_cb01h || u.u_front.kact_q_cb01h ||
               u.u_front.bar_credit_o_cb01h || u.u_front.op_credit_o_cb01h || (|u.u_front.brel_q_cb01h) ||
               u.u_front.orel_q_cb01h;
  assign bst = u.u_bar.u_cnt.mvd_q_cb01h || u.u_bar.u_cnt.pnv_q_cb01h || u.u_bar.u_cnt.c1v_q_cb01h ||
               u.u_bar.u_cnt.c2v_q_cb01h || u.u_bar.u_cnt.dhv_q_cb01h || u.u_bar.u_cnt.dtv_q_cb01h ||
               (|u.u_bar.u_cnt.chka_q_cb01h) || u.u_bar.u_pipe.mva_q_cb01h;
  assign wst = (|u.u_ans.tw_cb03h) || (|u.u_ans.mw_cb03h);
  always_ff @(posedge core_clk) wst_q <= rst_n && wst;
  assign absorb_bad = rst_n && qsc && (fst || bst || wst_q);
endmodule
