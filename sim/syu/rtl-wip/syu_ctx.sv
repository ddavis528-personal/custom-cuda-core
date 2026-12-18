//===-- syu_ctx.sv - SYU: one warp context's wait state (a slice) ---------===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 107): S14 (partition and timing, P1 to P3) and
//       S15 (syu_ctx, the first module).
// Model: sim/syu/syu_core.cpp, ctx_[C] and lw_[C]: kill(), stageA()'s
//       clears, mWait(), mTimed(), stageM()'s arm, moveWaiters(), wakes(),
//       applyOp(), toPending(), readyCheck().
//
// One instance per context C. It holds the context's flags (valid, its CTA
// slot, resident, held, armed, wake-pending, timer-live, ready-pending,
// cancel-pending, killed), its pending lanes and each lane's wait (kind,
// id, expect), and three candidate flops for A's channels. live is
// syu_bar's.
//
// Next state applies the cycle's events in the model's order: the deferred
// clear of the cycle before, then the kill, A's clear, M's record, C2's
// move, twake, mwake and the op (at M, P1).
//
// Clock gating (S15): one group, enabled by ctx_en = ev | won-deferred
// (rel, cancel) | the two wake bits, all the slice's own flops (CG-5). ev
// is flopped from the leads, a cycle ahead of their payloads: bar's X
// flops (a report that changes a context), front's O1 (an op for C, or any
// op 0), bar's C1 (a completion for C's slot while a barrier or phase lane
// waits) and the kill's valid (the mask is on the port the cycle after,
// with the payloads). A win in a cycle the slice is not enabled sets a
// won-deferred flop and the clear lands as the next cycle starts; the
// flop masks the slice's stale candidates for every slice's find-first
// that cycle. The wake bits and the won-deferred flops are read inside
// only by ctx_en; the rest of the slice reads their copies on the
// all-slices inputs, so none needs a kept copy (NGD-7).
//
// Every other output is a kept copy of the flop the slice reads (NGD-7).
//
// Mutations (CCV_MUT_*, the bench's controls only): NOPARITY (a barrier
// lane moves on id and first alone), NODEFMASK (the won-deferred flops do
// not mask the candidates), FFINVERT (the find-first takes the highest
// context), KILLOP2 (killed does not block op 2).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK syu_core_clk
`define CCV_RST rst_r01h
module syu_ctx #(
  parameter int C = 0,                                     // the context, 0 to 31
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int NL = ccv_params_pkg::CCV_WARP_LANES,      // 32
  localparam int NS = ccv_prov_pkg::CCV_P_MAX_CTA,         // 8
  localparam int WW = $clog2(NW),                          // 5
  localparam int WS = $clog2(NS),                          // 3
  localparam int WI = ccv_params_pkg::CCV_W_BAR_ID         // 4
) (
  input  logic              syu_core_clk,
  input  logic              rst_n,
  // Leads, a cycle ahead of their payloads (other modules' flops, and the kill's valid).
  input  logic              xv_cb01h,       // bar's X: valid
  input  logic [WW-1:0]     xctx_cb01h,     //   its context
  input  logic [2:0]        xkind_cb01h,    //   its kind
  input  logic              o1v_cb01h,      // front's O1: valid
  input  logic [1:0]        o1op_cb01h,     //   the op
  input  logic [WW-1:0]     o1w_cb01h,      //   warp_id
  input  logic              o1mb_cb01h,     //   warp_mask[C]
  input  logic              c1v_cb01h,      // bar's C1: valid
  input  logic [WS-1:0]     c1sl_cb01h,     //   cta_slot
  input  logic              kv_cb01h,       // kill_valid
  // Payloads.
  input  logic              mv_cb02h,       // bar's M: a record that changes a context
  input  logic [WW-1:0]     mctx_cb02h,
  input  logic [2:0]        mkind_cb02h,
  input  logic [WI-1:0]     mid_cb02h,
  input  logic              mheld_cb02h,
  input  logic              mpar_cb02h,     //   the entry's parity, as X read it (P2)
  input  logic              maux_cb02h,     //   aux non-zero
  input  logic [NL-1:0]     missue_cb02h,
  input  logic [NL-1:0]     mguard_cb02h,
  input  logic [NL-1:0]     mmet_cb02h,
  input  logic [NL-1:0]     mexp_cb02h,     //   wait.phase's expected phase, a bit a lane
  input  logic              o2v_cb02h,      // front's O2: the op
  input  logic [1:0]        o2op_cb02h,
  input  logic [WW-1:0]     o2w_cb02h,
  input  logic [WS-1:0]     o2sl_cb02h,
  input  logic              o2mb_cb02h,     //   warp_mask[C]
  input  logic              c2v_cb02h,      // bar's C2: the completion that moves
  input  logic [WS-1:0]     c2sl_cb02h,
  input  logic [WI-1:0]     c2id_cb02h,
  input  logic              c2par_cb02h,    //   the parity after the flip
  input  logic              c2first_cb02h,
  input  logic              c2final_cb02h,
  input  logic [NW-1:0]     kmask_cb02h,    // kill_warp_mask, the cycle after kill_valid
  input  logic [2:0]        can_cb02h,      // ans: credit ok, [0] ooe_rel [1] fet_rel [2] rau_ready
  input  logic              cxok_cb02h,     // ans: a cancel may go this cycle
  input  logic              twv_cb02h,      // ccv_cru_syu_twake
  input  logic [WW-1:0]     twid_cb02h,
  input  logic              mwv_cb02h,      // ccv_dcu_syu_mwake
  input  logic [WW-1:0]     mwid_cb02h,
  // Every slice's flops, for the distributed find-first (C's own included).
  input  logic [NW-1:0]     cfet_cb03h,
  input  logic [NW-1:0]     cooe_cb03h,
  input  logic [NW-1:0]     crdy_cb03h,
  input  logic [NW-1:0]     ccx_cb03h,      // cancel-pending
  input  logic [NW-1:0]     wdr_cb03h,      // won-deferred, rel channels
  input  logic [NW-1:0]     wdx_cb03h,      // won-deferred, the cancel
  input  logic [NW-1:0]     tw_cb03h,       // twake bits
  input  logic [NW-1:0]     mw_cb03h,       // mwake bits
  // Outputs, each from a flop.
  output logic              cfet_o_cb03h,
  output logic              cooe_o_cb03h,
  output logic              crdy_o_cb03h,
  output logic [NL-1:0]     pend_o_cb03h,
  output logic              valid_o_cb03h,
  output logic [WS-1:0]     slot_o_cb03h,
  output logic              res_o_cb03h,
  output logic              held_o_cb03h,
  output logic              armed_o_cb03h,
  output logic              wp_o_cb03h,
  output logic              tl_o_cb03h,
  output logic              cp_o_cb03h,
  output logic              killed_o_cb03h,
  output logic              t0_o_cb03h,     // a lane waits on a timed wait (id 0)
  output logic              tw_o_cb03h,
  output logic              mw_o_cb03h,
  output logic              wdr_o_cb03h,
  output logic              wdx_o_cb03h
);

  localparam logic [2:0] K_WAIT = 3'd1, K_PHASE = 3'd2, K_NANO = 3'd4, K_MWAIT = 3'd5, K_ARM = 3'd6;
  localparam logic [1:0] W_NONE = 2'd0, W_BAR = 2'd1, W_PHASE = 2'd2, W_TIMED = 2'd3;
  localparam logic [1:0] OP_FREE = 2'd0, OP_ALLOC = 2'd1, OP_DEMOTE = 2'd2, OP_RESTORE = 2'd3;
  localparam logic [WW-1:0] ME = WW'(C);
  // The contexts below C, the find-first's prefix (FFINVERT: above).
`ifdef CCV_MUT_FFINVERT
  localparam logic [NW-1:0] LOWER = ~((NW'(2) << C) - NW'(1));
`else
  localparam logic [NW-1:0] LOWER = (NW'(1) << C) - NW'(1);
`endif

  // ---- Reset (RST-1) ----
  logic rst_cb01h_n;
  always_ff @(posedge syu_core_clk) rst_cb01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cb01h_n;

  // ---- State ----
  // The flags, slot and pending the slice reads, each (* keep *) beside
  // the copy that drives its output (NGD-7).
  (* keep *) logic   valid_q_cb03h, res_q_cb03h, held_q_cb03h, armed_q_cb03h, wp_q_cb03h;
  (* keep *) logic   tl_q_cb03h, cp_q_cb03h, killed_q_cb03h;
  logic              rp_q_cb03h;
  (* keep *) logic [WS-1:0] slot_q_cb03h;
  (* keep *) logic [NL-1:0] pend_q_cb03h;
  logic [2*NL-1:0]   lwk_q_cb03h;       // each lane's wait kind, lane l at [2l +: 2]
  logic [WI*NL-1:0]  lwi_q_cb03h;       // its barrier id, or 0 timed / 1 monitor, at [WI*l +: WI]
  logic [NL-1:0]     lwe_q_cb03h;       // its expect: the phase, or a barrier's recorded parity (P2)
  (* keep *) logic   cooe_q_cb03h, crdy_q_cb03h;

  // Each lane: a barrier or phase wait (kind 1 or 2), any wait, a timed
  // wait (kind 3), a timed wait on the monitor (id 1).
  logic [NL-1:0] bpl_cb03h, lwa_cb03h, tml_cb03h, tmb_cb03h;
  always_comb
    for (int l = 0; l < NL; l++) begin
      bpl_cb03h[l] = lwk_q_cb03h[2*l] ^ lwk_q_cb03h[2*l+1];
      lwa_cb03h[l] = lwk_q_cb03h[2*l] | lwk_q_cb03h[2*l+1];
      tml_cb03h[l] = lwk_q_cb03h[2*l] & lwk_q_cb03h[2*l+1];
      tmb_cb03h[l] = tml_cb03h[l] && lwi_q_cb03h[WI*l +: WI] == WI'(1);
    end

  logic tw_q_cb03h, mw_q_cb03h, wdr_q_cb03h, wdx_q_cb03h;
  logic ctx_en_cb02h;
  logic ev_q_cb02h, kq_cb02h;
  logic op1_cb02h;   // op 1 lands: the context becomes valid (applyOp at M, P1)
  assign op1_cb02h = o2v_cb02h && o2op_cb02h == OP_ALLOC && o2mb_cb02h;

  // ---- Leads: ev, a cycle ahead of the payloads ----
  logic xl_cb01h;
  assign xl_cb01h = xv_cb01h && xctx_cb01h == ME &&
                    (xkind_cb01h == K_WAIT || xkind_cb01h == K_PHASE || xkind_cb01h == K_NANO ||
                     xkind_cb01h == K_MWAIT || xkind_cb01h == K_ARM);
  // An op 0 and a kill act only on a valid context: their leads enable a
  // slice that is valid, or will be next cycle (op 1 lands this one), so the broadcasts leave every empty slice's gate shut (CG-3).
  // The read of valid is declared feedback, as cl's.
  logic ol_cb01h, kl_cb01h;
  assign ol_cb01h = o1v_cb01h && ((o1op_cb01h == OP_FREE && (valid_q_cb03h || op1_cb02h)) ||
                                  (o1op_cb01h == OP_ALLOC && o1mb_cb01h) ||
                                  ((o1op_cb01h == OP_DEMOTE || o1op_cb01h == OP_RESTORE) && o1w_cb01h == ME));
  assign kl_cb01h = kv_cb01h && (valid_q_cb03h || op1_cb02h);
  // A completion for C's slot while a barrier or phase lane waits (S15).
  // The read of the slice's state is the back edge of the loop ev ->
  // ctx_en -> state -> ev: declared feedback (syu_ctx.feedback.json).
  logic cl_cb01h;
  assign cl_cb01h = c1v_cb01h && valid_q_cb03h && slot_q_cb03h == c1sl_cb01h && (|bpl_cb03h);
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      ev_q_cb02h <= 1'b0;
      kq_cb02h   <= 1'b0;
    end else begin
      ev_q_cb02h <= xl_cb01h | ol_cb01h | cl_cb01h | kl_cb01h;
      kq_cb02h   <= kv_cb01h;
    end
  end

  // ---- A: the wins, from every slice's flops (S6, S15) ----
  logic [NW-1:0] kh_cb02h;           // the kill takes the context this cycle
  assign kh_cb02h = kq_cb02h ? kmask_cb02h : '0;
`ifdef CCV_MUT_NODEFMASK
  logic [NW-1:0] dm_cb03h, dx_cb03h;
  assign dm_cb03h = '0;
  assign dx_cb03h = '0;
`else
  logic [NW-1:0] dm_cb03h, dx_cb03h;
  assign dm_cb03h = wdr_cb03h;
  assign dx_cb03h = wdx_cb03h;
`endif
  logic [NW-1:0] efet_cb03h, eooe_cb03h, erdy_cb03h, ecx_cb03h;
  assign efet_cb03h = cfet_cb03h & ~dm_cb03h & ~kh_cb02h;
  assign eooe_cb03h = cooe_cb03h & ~dm_cb03h & ~kh_cb02h;
  assign erdy_cb03h = crdy_cb03h & ~dm_cb03h & ~kh_cb02h;
  assign ecx_cb03h  = ccx_cb03h & ~dx_cb03h;
  logic wfet_cb03h, wooe_cb03h, wrdy_cb03h, wcx_cb03h;   // at the state's stage: they read it
  assign wfet_cb03h = efet_cb03h[C] && !(|(efet_cb03h & LOWER)) && can_cb02h[1];
  assign wooe_cb03h = eooe_cb03h[C] && !(|(eooe_cb03h & LOWER)) && can_cb02h[0];
  assign wrdy_cb03h = erdy_cb03h[C] && !(|(erdy_cb03h & LOWER)) && can_cb02h[2];
  assign wcx_cb03h  = ecx_cb03h[C] && !(|(ecx_cb03h & LOWER)) && cxok_cb02h;
  // The wake find-firsts (S10: one context a cycle from each mask).
  logic twin_cb03h, mwin_cb03h;
  assign twin_cb03h = tw_cb03h[C] && !(|(tw_cb03h & LOWER));
  assign mwin_cb03h = mw_cb03h[C] && !(|(mw_cb03h & LOWER));

  // ---- The enable ----
  assign ctx_en_cb02h = ev_q_cb02h | wdr_q_cb03h | wdx_q_cb03h | tw_q_cb03h | mw_q_cb03h;

  // ---- Next state (S15) ----
  // Each event's effect is computed from the flops and this cycle's
  // payloads side by side; the model's order (the deferred clear, the
  // kill, A's clear, M's record, C2's move, twake, mwake, the op) lives
  // only in the merges, and each reduction over the lanes is taken once.

  // The kill (S9): whole CTAs; a context SYU holds nothing for is left.
  logic kil_cb03h, k1_cb03h;
  assign kil_cb03h = kh_cb02h[C] && valid_q_cb03h;
  assign k1_cb03h  = killed_q_cb03h || kil_cb03h;

  // M's record: mWait(), mTimed(), the arm. The kill squashes C's record.
  logic me_cb02h, mwk_cb02h, mtk_cb02h, mak_cb02h, mnano_cb02h, mmw_cb02h;
  assign me_cb02h    = mv_cb02h && mctx_cb02h == ME && !kh_cb02h[C];
  assign mwk_cb02h   = me_cb02h && (mkind_cb02h == K_WAIT || mkind_cb02h == K_PHASE);
  assign mnano_cb02h = me_cb02h && mkind_cb02h == K_NANO;
  assign mmw_cb02h   = me_cb02h && mkind_cb02h == K_MWAIT;
  assign mtk_cb02h   = mnano_cb02h || mmw_cb02h;
  assign mak_cb02h   = me_cb02h && mkind_cb02h == K_ARM;
  // A timed wait returns at once (nanowait 0, wake-pending, an unarmed
  // mwait), else it parks its guard-true lanes and sends CRU its count
  // (cruSend, whether or not a lane parks).
  logic mz_cb02h, mwph_cb03h, mimm_cb03h, mcru_cb03h;
  assign mz_cb02h   = mnano_cb02h && !maux_cb02h;
  assign mwph_cb03h = (mnano_cb02h && maux_cb02h && wp_q_cb03h) || (mmw_cb02h && (wp_q_cb03h || !armed_q_cb03h));
  assign mimm_cb03h = mz_cb02h || mwph_cb03h;
  assign mcru_cb03h = mtk_cb02h && !mimm_cb03h;
  logic [NL-1:0] mwl_cb02h, lm_cb03h, rec_cb03h;
  assign mwl_cb02h = missue_cb02h & mguard_cb02h;
  assign lm_cb03h  = mwk_cb02h ? ((missue_cb02h & ~mwl_cb02h) | mmet_cb02h) :
                     mtk_cb02h ? (mimm_cb03h ? missue_cb02h : (missue_cb02h & ~mwl_cb02h)) : '0;
  assign rec_cb03h = mwk_cb02h ? (mwl_cb02h & ~mmet_cb02h) : mcru_cb03h ? mwl_cb02h : '0;
  // The recorded wait: kind, id, expect (a barrier's the entry's parity, P2).
  logic [1:0]    rk_cb02h;
  logic [WI-1:0] ri_cb02h;
  logic [NL-1:0] re_cb02h;
  assign rk_cb02h = mkind_cb02h == K_WAIT ? W_BAR : mkind_cb02h == K_PHASE ? W_PHASE : W_TIMED;
  assign ri_cb02h = mwk_cb02h ? mid_cb02h : WI'(mmw_cb02h);
  assign re_cb02h = mkind_cb02h == K_WAIT ? {NL{mpar_cb02h}} : mkind_cb02h == K_PHASE ? mexp_cb02h : '0;

  // C2's move (moveWaiters, P2): a barrier lane at the first phase whose
  // completion flips the parity it recorded, a phase lane at the final
  // phase of its parity; matched against the lane as M leaves it.
  logic c2me_cb03h, c2rb_cb02h, c2rp_cb02h;
  assign c2me_cb03h = c2v_cb02h && valid_q_cb03h && slot_q_cb03h == c2sl_cb02h;
`ifdef CCV_MUT_NOPARITY
  assign c2rb_cb02h = c2first_cb02h && rk_cb02h == W_BAR && ri_cb02h == c2id_cb02h;
`else
  assign c2rb_cb02h = c2first_cb02h && rk_cb02h == W_BAR && ri_cb02h == c2id_cb02h && (mpar_cb02h ^ c2par_cb02h);
`endif
  assign c2rp_cb02h = c2final_cb02h && rk_cb02h == W_PHASE && ri_cb02h == c2id_cb02h;
  logic [NL-1:0] mol_cb03h, mvl_cb03h;
  always_comb
    for (int l = 0; l < NL; l++) begin
      mol_cb03h[l] = lwi_q_cb03h[WI*l +: WI] == c2id_cb02h &&
`ifdef CCV_MUT_NOPARITY
                     ((lwk_q_cb03h[2*l +: 2] == W_BAR && c2first_cb02h) ||
`else
                     ((lwk_q_cb03h[2*l +: 2] == W_BAR && c2first_cb02h && (lwe_q_cb03h[l] ^ c2par_cb02h)) ||
`endif
                      (lwk_q_cb03h[2*l +: 2] == W_PHASE && c2final_cb02h && lwe_q_cb03h[l] == c2par_cb02h));
      mvl_cb03h[l] = c2me_cb03h && (rec_cb03h[l] ? (c2rb_cb02h || (c2rp_cb02h && re_cb02h[l] == c2par_cb02h)) :
                                    (!lm_cb03h[l] && !kil_cb03h && mol_cb03h[l]));
    end

  // The lanes' kinds as each event leaves them: bp1/tm1/tb1 after M's
  // record (barrier or phase, timed, timed monitor); C2 moves only
  // barrier and phase lanes, so the timed ones stand after it.
  logic [NL-1:0] bp1_cb03h, tm1_cb03h, tb1_cb03h, bp2_cb03h;
  assign bp1_cb03h = ~lm_cb03h & ((rec_cb03h & {NL{mwk_cb02h}}) | (~rec_cb03h & bpl_cb03h & {NL{!kil_cb03h}}));
  assign tm1_cb03h = ~lm_cb03h & ((rec_cb03h & {NL{mtk_cb02h}}) | (~rec_cb03h & tml_cb03h & {NL{!kil_cb03h}}));
  assign tb1_cb03h = ~lm_cb03h & ((rec_cb03h & {NL{mmw_cb02h}}) | (~rec_cb03h & tmb_cb03h & {NL{!kil_cb03h}}));
  assign bp2_cb03h = bp1_cb03h & ~mvl_cb03h;
  // readyCheck after M's toPending (before its record) and after C2's.
  logic bpm_cb03h, bpc_cb03h, rpm_cb03h, rpc_cb03h;
  assign bpm_cb03h = |(bpl_cb03h & ~lm_cb03h);
  assign bpc_cb03h = |bp2_cb03h;
  assign rpm_cb03h = valid_q_cb03h && !res_q_cb03h && (|lm_cb03h) && !bpm_cb03h;
  assign rpc_cb03h = valid_q_cb03h && !res_q_cb03h && (|mvl_cb03h) && !bpc_cb03h;

  // wakes(): twake takes the timed lanes of a resident context, else
  // leaves wake-pending; then mwake takes the monitor's.
  logic twf_cb03h, twr_cb03h, mwf_cb03h, mwr_cb03h, anytm1_cb03h;
  logic [NL-1:0] tb2_cb03h, tm3_cb03h, tb3_cb03h;
  assign anytm1_cb03h = |tm1_cb03h;
  assign twf_cb03h = twin_cb03h && valid_q_cb03h && !k1_cb03h;
  assign twr_cb03h = twf_cb03h && res_q_cb03h && anytm1_cb03h;
  assign tb2_cb03h = twr_cb03h ? '0 : tb1_cb03h;
  assign mwf_cb03h = mwin_cb03h && valid_q_cb03h && !k1_cb03h;
  assign mwr_cb03h = mwf_cb03h && res_q_cb03h && (|tb2_cb03h);
  assign tm3_cb03h = twr_cb03h ? '0 : mwr_cb03h ? (tm1_cb03h & ~tb2_cb03h) : tm1_cb03h;
  assign tb3_cb03h = mwr_cb03h ? '0 : tb2_cb03h;

  // The lanes each event sends to pending (toPending).
  logic [NL-1:0] rel_cb03h;
  assign rel_cb03h = lm_cb03h | mvl_cb03h | (twr_cb03h ? tm1_cb03h : '0) | (mwr_cb03h ? tb2_cb03h : '0);

  // The flags before the op.
  logic clr_cb03h, h0_cb03h, rp0_cb03h, tla_cb03h, cpa_cb03h, tlm_cb03h, tlp_cb03h, cpp_cb03h;
  logic wpp_cb03h, ap_cb03h, mwcx_cb03h;
  assign clr_cb03h = wdr_cb03h[C] || kil_cb03h || wfet_cb03h || wooe_cb03h || wrdy_cb03h;
  assign h0_cb03h  = (held_q_cb03h && !(wdr_cb03h[C] && cooe_q_cb03h) && !kil_cb03h && !wooe_cb03h) ||
                     (mwk_cb02h && mheld_cb02h);
  assign rp0_cb03h = (rp_q_cb03h && !(wdr_cb03h[C] && crdy_q_cb03h) && !kil_cb03h && !wrdy_cb03h) ||
                     rpm_cb03h || rpc_cb03h;
  assign tla_cb03h = tl_q_cb03h && !wdx_cb03h[C] && !wcx_cb03h;
  assign cpa_cb03h = cp_q_cb03h && !wdx_cb03h[C] && !wcx_cb03h;
  assign tlm_cb03h = mcru_cb03h || tla_cb03h;
  assign tlp_cb03h = tlm_cb03h && !twf_cb03h;
  assign mwcx_cb03h = mwf_cb03h && res_q_cb03h && !(|tm3_cb03h) && tlp_cb03h;
  assign cpp_cb03h = (cpa_cb03h && !mcru_cb03h) || mwcx_cb03h;
  assign wpp_cb03h = !kil_cb03h && ((wp_q_cb03h && !(mtk_cb02h && mimm_cb03h && !mz_cb02h)) ||
                                    (twf_cb03h && !twr_cb03h) || (mwf_cb03h && !mwr_cb03h));
  assign ap_cb03h  = !kil_cb03h && !(mwf_cb03h && res_q_cb03h) &&
                     (mak_cb02h || (armed_q_cb03h && !(mmw_cb02h && mimm_cb03h)));

  // applyOp(), at M (P1): op 1 by the warp mask, op 0 by the slot, ops 2
  // and 3 by the warp, never on a killed context.
  logic op0_cb03h, op2_cb03h, op3_cb03h, opc_cb03h;
  assign op0_cb03h = o2v_cb02h && o2op_cb02h == OP_FREE && valid_q_cb03h && slot_q_cb03h == o2sl_cb02h;
`ifdef CCV_MUT_KILLOP2
  assign op2_cb03h = o2v_cb02h && o2op_cb02h == OP_DEMOTE && o2w_cb02h == ME && valid_q_cb03h;
`else
  assign op2_cb03h = o2v_cb02h && o2op_cb02h == OP_DEMOTE && o2w_cb02h == ME && valid_q_cb03h && !k1_cb03h;
`endif
  assign op3_cb03h = o2v_cb02h && o2op_cb02h == OP_RESTORE && o2w_cb02h == ME && valid_q_cb03h && !k1_cb03h;
  assign opc_cb03h = op1_cb02h || op0_cb03h || op3_cb03h;   // every lane cleared

  // pending: any before the op, and after it.
  logic anyp_cb03h, pz_cb03h;
  assign anyp_cb03h = (!clr_cb03h && (|pend_q_cb03h)) || (|rel_cb03h);
  assign pz_cb03h   = opc_cb03h || op2_cb03h;

  // The next state.
  logic              n_valid_cb02h, n_res_cb02h, n_held_cb02h, n_armed_cb02h, n_wp_cb02h;
  logic              n_tl_cb02h, n_rp_cb02h, n_cp_cb02h, n_killed_cb02h;
  logic [WS-1:0]     n_slot_cb02h;
  logic [NL-1:0]     n_pend_cb02h;
  logic [2*NL-1:0]   n_lwk_cb02h;
  logic [WI*NL-1:0]  n_lwi_cb02h;
  logic [NL-1:0]     n_lwe_cb02h;
  logic              n_cfet_cb02h, n_cooe_cb02h, n_crdy_cb02h, n_t0_cb02h;
  // The flags the candidates read, at the state's stage (they read it).
  logic v3_cb03h, r3_cb03h, h3_cb03h, rp3_cb03h, ap3_cb03h, bp3_cb03h;
  assign v3_cb03h  = op1_cb02h || (valid_q_cb03h && !op0_cb03h);
  assign r3_cb03h  = op1_cb02h || op3_cb03h || (res_q_cb03h && !op0_cb03h && !op2_cb03h);
  assign h3_cb03h  = h0_cb03h && !opc_cb03h && !op2_cb03h;
  // Op 2: ready unless a barrier or phase lane waits, or only timed lanes
  // waited with nothing pending (RAU restores on the twake, SA-13).
  assign rp3_cb03h = !opc_cb03h && (rp0_cb03h || (op2_cb03h && !bpc_cb03h && !((|tm3_cb03h) && !anyp_cb03h)));
  assign ap3_cb03h = !pz_cb03h && anyp_cb03h;
  assign bp3_cb03h = !opc_cb03h && bpc_cb03h;
  assign n_valid_cb02h  = v3_cb03h;
  assign n_res_cb02h    = r3_cb03h;
  assign n_held_cb02h   = h3_cb03h;
  assign n_armed_cb02h  = ap_cb03h && !op1_cb02h && !op0_cb03h;
  assign n_wp_cb02h     = wpp_cb03h && !op1_cb02h && !op0_cb03h;
  assign n_tl_cb02h     = tlp_cb03h;
  assign n_cp_cb02h     = op1_cb02h ? tlp_cb03h : cpp_cb03h;   // op 1: the old deadline's 0 goes first (S7)
  assign n_killed_cb02h = k1_cb03h && !op1_cb02h;
  assign n_slot_cb02h   = op1_cb02h ? o2sl_cb02h : op0_cb03h ? '0 : slot_q_cb03h;
  assign n_rp_cb02h     = rp3_cb03h;
  assign n_pend_cb02h   = pz_cb03h ? '0 : ((clr_cb03h ? '0 : pend_q_cb03h) | rel_cb03h);
  // Each lane is cleared, recorded or kept. The D is an AND-OR of the
  // three, not an if-else whose hold leg Yosys would fold into an enable of
  // the lane's own: every lane flop stays in the state group's one gate.
  logic [NL-1:0] lclr_cb03h, lkeep_cb03h, lset_cb03h;
  assign lclr_cb03h  = {NL{opc_cb03h}} | rel_cb03h | ({NL{op2_cb03h}} & tm3_cb03h) | (~rec_cb03h & {NL{kil_cb03h}});
  assign lkeep_cb03h = ~lclr_cb03h & ~rec_cb03h;
  assign lset_cb03h  = ~lclr_cb03h & rec_cb03h;
  always_comb
    for (int l = 0; l < NL; l++) begin
      n_lwk_cb02h[2*l +: 2]   = (lwk_q_cb03h[2*l +: 2] & {2{lkeep_cb03h[l]}}) | (rk_cb02h & {2{lset_cb03h[l]}});
      n_lwi_cb02h[WI*l +: WI] = (lwi_q_cb03h[WI*l +: WI] & {WI{lkeep_cb03h[l]}}) | (ri_cb02h & {WI{lset_cb03h[l]}});
      n_lwe_cb02h[l]          = (lwe_q_cb03h[l] & lkeep_cb03h[l]) | (re_cb02h[l] & lset_cb03h[l]);
    end
  // The candidate flops, from the next state (S15).
  assign n_cfet_cb02h = v3_cb03h && r3_cb03h && !h3_cb03h && ap3_cb03h;
  assign n_cooe_cb02h = v3_cb03h && r3_cb03h && h3_cb03h && ap3_cb03h && !bp3_cb03h;
  assign n_crdy_cb02h = v3_cb03h && !r3_cb03h && (rp3_cb03h || (ap3_cb03h && !bp3_cb03h));
  assign n_t0_cb02h   = !pz_cb03h && (|(tm3_cb03h & ~tb3_cb03h));

  // ---- The state group: one enable (S15) ----
  (* keep *) logic          cfet_k_cb03h, cooe_k_cb03h, crdy_k_cb03h;
  (* keep *) logic [NL-1:0] pend_k_cb03h;
  (* keep *) logic          valid_k_cb03h, res_k_cb03h, held_k_cb03h, armed_k_cb03h, wp_k_cb03h;
  (* keep *) logic          tl_k_cb03h, cp_k_cb03h, killed_k_cb03h;
  (* keep *) logic [WS-1:0] slot_k_cb03h;
  logic                     t0_q_cb03h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      valid_q_cb03h <= 1'b0; res_q_cb03h <= 1'b0; held_q_cb03h <= 1'b0; armed_q_cb03h <= 1'b0;
      wp_q_cb03h <= 1'b0; tl_q_cb03h <= 1'b0; rp_q_cb03h <= 1'b0; cp_q_cb03h <= 1'b0;
      killed_q_cb03h <= 1'b0; slot_q_cb03h <= '0; pend_q_cb03h <= '0;
      lwk_q_cb03h <= '0; lwi_q_cb03h <= '0; lwe_q_cb03h <= '0;
      cooe_q_cb03h <= 1'b0; crdy_q_cb03h <= 1'b0; t0_q_cb03h <= 1'b0;
      cfet_k_cb03h <= 1'b0; cooe_k_cb03h <= 1'b0; crdy_k_cb03h <= 1'b0; pend_k_cb03h <= '0;
      valid_k_cb03h <= 1'b0; res_k_cb03h <= 1'b0; held_k_cb03h <= 1'b0; armed_k_cb03h <= 1'b0;
      wp_k_cb03h <= 1'b0; tl_k_cb03h <= 1'b0; cp_k_cb03h <= 1'b0; killed_k_cb03h <= 1'b0;
      slot_k_cb03h <= '0;
    end else if (ctx_en_cb02h) begin
      valid_q_cb03h <= n_valid_cb02h; res_q_cb03h <= n_res_cb02h; held_q_cb03h <= n_held_cb02h;
      armed_q_cb03h <= n_armed_cb02h; wp_q_cb03h <= n_wp_cb02h; tl_q_cb03h <= n_tl_cb02h;
      rp_q_cb03h <= n_rp_cb02h; cp_q_cb03h <= n_cp_cb02h; killed_q_cb03h <= n_killed_cb02h;
      slot_q_cb03h <= n_slot_cb02h; pend_q_cb03h <= n_pend_cb02h;
      lwk_q_cb03h <= n_lwk_cb02h; lwi_q_cb03h <= n_lwi_cb02h; lwe_q_cb03h <= n_lwe_cb02h;
      cooe_q_cb03h <= n_cooe_cb02h; crdy_q_cb03h <= n_crdy_cb02h;
      t0_q_cb03h <= n_t0_cb02h;
      cfet_k_cb03h <= n_cfet_cb02h; cooe_k_cb03h <= n_cooe_cb02h; crdy_k_cb03h <= n_crdy_cb02h;
      pend_k_cb03h <= n_pend_cb02h;
      valid_k_cb03h <= n_valid_cb02h; res_k_cb03h <= n_res_cb02h; held_k_cb03h <= n_held_cb02h;
      armed_k_cb03h <= n_armed_cb02h; wp_k_cb03h <= n_wp_cb02h; tl_k_cb03h <= n_tl_cb02h;
      cp_k_cb03h <= n_cp_cb02h; killed_k_cb03h <= n_killed_cb02h; slot_k_cb03h <= n_slot_cb02h;
    end
  end

  // ---- The ungated flops: the wake bits and the won-deferred pair (S15) ----
  logic twset_cb02h, mwset_cb02h;
  assign twset_cb02h = twv_cb02h && twid_cb02h == ME;
  assign mwset_cb02h = mwv_cb02h && mwid_cb02h == ME;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      tw_q_cb03h  <= 1'b0;
      mw_q_cb03h  <= 1'b0;
      wdr_q_cb03h <= 1'b0;
      wdx_q_cb03h <= 1'b0;
    end else begin
      tw_q_cb03h  <= (tw_cb03h[C] && !twin_cb03h) || twset_cb02h;
      mw_q_cb03h  <= (mw_cb03h[C] && !mwin_cb03h) || mwset_cb02h;
      wdr_q_cb03h <= (wfet_cb03h | wooe_cb03h | wrdy_cb03h) && !ctx_en_cb02h;
      wdx_q_cb03h <= wcx_cb03h && !ctx_en_cb02h;
    end
  end

  assign cfet_o_cb03h = cfet_k_cb03h;
  assign cooe_o_cb03h = cooe_k_cb03h;
  assign crdy_o_cb03h = crdy_k_cb03h;
  assign pend_o_cb03h = pend_k_cb03h;
  assign valid_o_cb03h = valid_k_cb03h;
  assign slot_o_cb03h = slot_k_cb03h;
  assign res_o_cb03h = res_k_cb03h;
  assign held_o_cb03h = held_k_cb03h;
  assign armed_o_cb03h = armed_k_cb03h;
  assign wp_o_cb03h = wp_k_cb03h;
  assign tl_o_cb03h = tl_k_cb03h;
  assign cp_o_cb03h = cp_k_cb03h;
  assign killed_o_cb03h = killed_k_cb03h;
  assign t0_o_cb03h = t0_q_cb03h;
  assign tw_o_cb03h = tw_q_cb03h;
  assign mw_o_cb03h = mw_q_cb03h;
  assign wdr_o_cb03h = wdr_q_cb03h;
  assign wdx_o_cb03h = wdx_q_cb03h;

  // ---- Assertions (S15) ----
  // At most one win per channel across slices: this slice wins only as
  // the lowest eligible context (the find-first), checked by the bench
  // over all 32; here, no win while killed.
  `CCV_ASSERT(syu_ctx_no_win_killed, !((wfet_cb03h || wooe_cb03h || wrdy_cb03h) && killed_q_cb03h && !ev_q_cb02h))
  // pending is never set on a lane with a wait.
  `CCV_ASSERT(syu_ctx_pend_no_wait, !(|(pend_q_cb03h & lwa_cb03h)))
  // No lane records a wait while it already waits.
  `CCV_ASSERT(syu_ctx_one_wait, !(mv_cb02h && mctx_cb02h == ME && !kh_cb02h[C] &&
      (mkind_cb02h == K_WAIT || mkind_cb02h == K_PHASE) && |(missue_cb02h & mguard_cb02h & ~mmet_cb02h & lwa_cb03h)))
  // An op 2 or op 3 never acts on a killed context (the bench's KILLOP2
  // control breaks the RTL instead).
  `CCV_ASSERT_KNOWN(syu_ctx_kv_known, kv_cb01h)

endmodule
`undef CCV_CLK
`undef CCV_RST
