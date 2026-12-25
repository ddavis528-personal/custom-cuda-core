//===-- syu_ctx.sv - SYU: one warp context's wait state (a slice) ---------===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 115): S14 (partition and timing, P1 to P5) and
//       S15 (syu_ctx, the first module; NGD's R1 to R4; under P5).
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
// Decode at the source (R1): every event arrives as C's own bit, decoded
// in the source's flops: bar's X and M a one-hot context, M's kind as its
// classes, front's O1 and O2 the op's contexts (op 1 its warp mask, op 0
// its slot's contexts, ops 2 and 3 a one-hot warp) and the op decoded,
// bar's C1 and C2 the completing slot's contexts, the twake and mwake
// sidebands C's bit. The slice compares no context, warp or slot number.
//
// Next state (R2, R3): each event's effect is a lane vector and flag bits
// beside the others, from the flops and the inputs; the model's order (the
// deferred clear, the kill, A's clear, M's record, C2's move, twake, mwake,
// the op) is one merge a lane and a flag at the end. Every OR over the
// lanes is taken from the flops and the inputs (the summaries), never
// from a merged vector, and the candidate flops are built from them. Two
// facts make the summaries exact: M's issue and met lanes hold no wait (a
// lane that issues is not parked; asserted), and the kill squashes C's
// record. M's timed decision reads wake-pending and armed straight from
// the flops (R4): no event before M touches them.
//
// Clock gating (S15): one group, enabled by ctx_en = ev | won-deferred
// (rel, cancel) | the two wake bits, all the slice's own flops (CG-5). ev
// is flopped from the leads, a cycle ahead of their payloads (the wake
// bits joined the group in SI-37: ev takes ccv_syu's twake and mwake hit
// decode, the cycle before the hit flops it loads): bar's X
// (a report that changes C), front's O1 (an op for C), bar's C1 (C's
// slot completes while a barrier or phase lane waits) and the kill's
// valid while C is valid (the mask, from front's boundary flop, is on the
// port the cycle after, with the payloads, and the kill acts then: P4).
// P5 (SI-13): a slice wins A only in a cycle it is not clocked, so every
// win sets a won-deferred flop (wdr for the rel channels, wdx for the
// cancel) and its clear lands as the next cycle starts, from the slice's
// own flops (pend still holds the lanes it sent); ans reads the payload
// from the same flops (S16). Every find-first masks the clocked slices
// (ev, wdr, wdx and the wake bits, from every slice). ev, the wake bits and
// the won-deferred flops are read inside only by ctx_en; the rest of the
// slice reads their copies on the all-slices inputs, so none needs a kept
// copy (NGD-7).
//
// Every other output is a kept copy of the flop the slice reads (NGD-7).
//
// Mutations (CCV_MUT_*, the bench's controls only): NOPARITY (a barrier
// lane moves on id and first alone), NOP5 (the clocked slices are not
// masked from the find-first), FFINVERT (the find-first takes the highest
// context), KILLOP2 (killed does not block op 2), NOKILLED (the kill
// never sets killed: ccv_syu's syu_top_killed_lag, the declared loop's
// control), NOWLEAD (ev drops the wake hits' lead, so a hit lands on a shut
// group: syu_ctx_wake_led; SI-37).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK syu_core_clk
`define CCV_RST rst_r01h
module syu_ctx #(
  parameter int C = 0,                                     // the context, 0 to 31
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int NL = ccv_params_pkg::CCV_WARP_LANES,      // 32
  localparam int NS = ccv_prov_pkg::CCV_P_MAX_CTA,         // 8
  localparam int WS = $clog2(NS),                          // 3
  localparam int WI = ccv_params_pkg::CCV_W_BAR_ID         // 4
) (
  input  logic              syu_core_clk,
  input  logic              rst_n,
  // Leads, a cycle ahead of their payloads (other modules' flops, and the kill's valid).
  input  logic              xhit_cb01h,     // bar's X: a report that changes C (wait, phase, nanowait, mwait, arm)
  input  logic              o1hit_cb01h,    // front's O1: an op for C
  input  logic              c1hit_cb01h,    // bar's C1: C's slot completes
  input  logic              kv_cb01h,       // kill_valid
  input  logic              kq_cb02h,       // the kill acts this cycle: kv's flop, ans's (one for every slice)
  // Payloads.
  input  logic              mhit_cb02h,     // bar's M: a record for C
  input  logic              mkw_cb02h,      //   its kind's classes, one-hot: wait (barrier)
  input  logic              mkp_cb02h,      //     wait.phase
  input  logic              mkn_cb02h,      //     nanowait
  input  logic              mkm_cb02h,      //     mwait
  input  logic              mka_cb02h,      //     arm
  input  logic [WI-1:0]     mid_cb02h,
  input  logic              mheld_cb02h,
  input  logic              mpar_cb02h,     //   the entry's parity, as X read it (P2)
  input  logic              maux_cb02h,     //   aux non-zero
  input  logic [NL-1:0]     missue_cb02h,
  input  logic [NL-1:0]     mguard_cb02h,
  input  logic [NL-1:0]     mmet_cb02h,
  input  logic [NL-1:0]     mexp_cb02h,     //   wait.phase's expected phase, a bit a lane
  input  logic              o2hit_cb02h,    // front's O2: the op is for C
  input  logic              o2f_cb02h,      //   op 0, free (one-hot op)
  input  logic              o2a_cb02h,      //   op 1, alloc
  input  logic              o2d_cb02h,      //   op 2, demote
  input  logic              o2r_cb02h,      //   op 3, restore
  input  logic [WS-1:0]     o2sl_cb02h,     //   cta_slot, written by op 1
  input  logic              c2hit_cb02h,    // bar's C2: the completion that moves is C's slot's
  input  logic [WI-1:0]     c2id_cb02h,
  input  logic              c2par_cb02h,    //   the parity after the flip
  input  logic              c2first_cb02h,
  input  logic              c2final_cb02h,
  input  logic [NW-1:0]     kmask_cb02h,    // kill_warp_mask, from front's boundary flop (P4)
  // ans's credit terms (P15: a credit lands in a flop, crq, and is free
  // the cycle after): can = cana | cancr, cxok = cxa | (cxcr & cxb).
  input  logic [2:0]        cana_cb02h,     // ans: ok but a landed credit, [0] ooe_rel [1] fet_rel [2] rau_ready
  input  logic [2:0]        cancr_cb02h,    // ans: a credit landed, the same ends
  input  logic              cxa_cb02h,      // ans: a cancel may go, but a landed credit
  input  logic              cxb_cb02h,      // ans: a cancel may go with one
  input  logic              cxcr_cb02h,     // ans: a cru_wait credit landed
  input  logic              twhit_cb02h,    // ccv_cru_syu_twake for C
  input  logic              mwhit_cb02h,    // ccv_dcu_syu_mwake for C
  // Their leads (SI-37): the decode ccv_syu loads its hit flops from, the
  // cycle before each hit, which ev takes so the wake bits sit in the group.
  input  logic              twl_cb01h,      // next cycle's twhit
  input  logic              mwl_cb01h,      // next cycle's mwhit
  // Every slice's flops, for the distributed find-first (C's own included).
  input  logic [NW-1:0]     cfet_cb03h,
  input  logic [NW-1:0]     cooe_cb03h,
  input  logic [NW-1:0]     crdy_cb03h,
  input  logic [NW-1:0]     ccx_cb03h,      // cancel-pending
  input  logic [NW-1:0]     wdr_cb03h,      // won-deferred, rel channels
  input  logic [NW-1:0]     wdx_cb03h,      // won-deferred, the cancel
  input  logic [NW-1:0]     ev_cb02h,       // ev, the leads' flop (P5)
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
  output logic              wdx_o_cb03h,
  output logic              ev_o_cb02h
);

  localparam logic [1:0] W_NONE = 2'd0, W_BAR = 2'd1, W_PHASE = 2'd2, W_TIMED = 2'd3;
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
  // wait (kind 3), a timed wait on the monitor (id 1), a timed wait on a
  // deadline (id 0).
  logic [NL-1:0] bpl_cb03h, lwa_cb03h, tml_cb03h, tmb_cb03h, tmn_cb03h;
  always_comb
    for (int l = 0; l < NL; l++) begin
      bpl_cb03h[l] = lwk_q_cb03h[2*l] ^ lwk_q_cb03h[2*l+1];
      lwa_cb03h[l] = lwk_q_cb03h[2*l] | lwk_q_cb03h[2*l+1];
      tml_cb03h[l] = lwk_q_cb03h[2*l] & lwk_q_cb03h[2*l+1];
      tmb_cb03h[l] = tml_cb03h[l] && lwi_q_cb03h[WI*l +: WI] == WI'(1);
      tmn_cb03h[l] = tml_cb03h[l] && lwi_q_cb03h[WI*l +: WI] != WI'(1);
    end

  logic tw_q_cb03h, mw_q_cb03h, wdr_q_cb03h, wdx_q_cb03h;
  logic ctx_en_cb03h;
  logic ev_q_cb02h;
  logic op1_cb02h;   // op 1 lands: the context becomes valid (applyOp at M, P1)
  assign op1_cb02h = o2hit_cb02h && o2a_cb02h;

  // ---- Leads: ev, a cycle ahead of the payloads ----
  // A completion enables the slice only while a barrier or phase lane
  // waits, and a kill only a valid slice (or one op 1 makes valid this
  // cycle): their broadcasts leave every other slice's gate shut (CG-3).
  // Each read of the slice's state is the back edge of the loop ev ->
  // ctx_en -> state -> ev: declared feedback (syu_ctx.feedback.json).
  logic cl_cb01h, kl_cb01h, wl_cb01h;
  assign cl_cb01h = c1hit_cb01h && (|bpl_cb03h);
  assign kl_cb01h = kv_cb01h && (valid_q_cb03h || op1_cb02h);
  // A twake or mwake for C: next cycle's hit sets its wake bit (SI-37;
  // CCV_MUT_NOWLEAD drops it, and syu_ctx_wake_led catches the hit that
  // lands on a shut group).
`ifdef CCV_MUT_NOWLEAD
  assign wl_cb01h = 1'b0;
`else
  assign wl_cb01h = twl_cb01h || mwl_cb01h;
`endif
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      ev_q_cb02h <= 1'b0;
    end else begin
      ev_q_cb02h <= xhit_cb01h | o1hit_cb01h | cl_cb01h | kl_cb01h | wl_cb01h;
    end
  end

  // ---- A: the wins, from every slice's flops (S6, S15) ----
  logic [NW-1:0] kh_cb02h;           // the kill takes the context this cycle
  assign kh_cb02h = kq_cb02h ? kmask_cb02h : '0;
  // P5 (SYU tab rev 115): a slice clocked this cycle is no candidate.
  // Its enable's terms are every slice's flops (ev, the won-deferred pair,
  // the wake bits), so the exclusion is taken here, beside the find-first,
  // and not folded into the candidate flops, which are gated and cannot see
  // the leads a cycle ahead (CG-5). A kill clocks every valid slice (kl),
  // so the kill's mask needs no term of its own (asserted).
  logic [NW-1:0] bz_cb03h;
`ifdef CCV_MUT_NOP5
  assign bz_cb03h = wdr_cb03h & '0;
`else
  assign bz_cb03h = ev_cb02h | wdr_cb03h | wdx_cb03h | tw_cb03h | mw_cb03h;
`endif
  logic [NW-1:0] efet_cb03h, eooe_cb03h, erdy_cb03h, ecx_cb03h;
  assign efet_cb03h = cfet_cb03h & ~bz_cb03h;
  assign eooe_cb03h = cooe_cb03h & ~bz_cb03h;
  assign erdy_cb03h = crdy_cb03h & ~bz_cb03h;
  assign ecx_cb03h  = ccx_cb03h & ~bz_cb03h;
  logic [2:0] can_cb02h;
  logic       cxok_cb02h;
  assign can_cb02h  = cana_cb02h | cancr_cb02h;
  assign cxok_cb02h = cxa_cb02h || (cxcr_cb02h && cxb_cb02h);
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
  assign ctx_en_cb03h = ev_q_cb02h | wdr_q_cb03h | wdx_q_cb03h | tw_q_cb03h | mw_q_cb03h;

  // ---- Each event's effect, side by side (R2) ----

  // The kill (S9): whole CTAs; a context SYU holds nothing for is left.
  // It squashes C's record.
`ifdef CCV_MUT_NOKILLED
  localparam bit M_NOKILLED = 1'b1;
`else
  localparam bit M_NOKILLED = 1'b0;
`endif
  logic kil_cb03h, k1_cb03h;
  assign kil_cb03h = kh_cb02h[C] && valid_q_cb03h && !M_NOKILLED;
  assign k1_cb03h  = killed_q_cb03h || kil_cb03h;

  // M's record: mWait(), mTimed(), the arm. The classes are decided from
  // the payload and the flops alone (R4), then gated by me.
  logic me_cb02h, mwc_cb02h, mtc_cb02h;
  assign me_cb02h  = mhit_cb02h && !kh_cb02h[C];
  assign mwc_cb02h = mkw_cb02h || mkp_cb02h;   // a barrier or phase wait
  assign mtc_cb02h = mkn_cb02h || mkm_cb02h;   // a timed wait
  // A timed wait returns at once (nanowait 0, wake-pending, an unarmed
  // mwait), else it parks its guard-true lanes and sends CRU its count
  // (cruSend, whether or not a lane parks).
  logic tz_cb02h, tph_cb03h, timm_cb03h, tcru_cb03h;
  assign tz_cb02h   = mkn_cb02h && !maux_cb02h;
  assign tph_cb03h  = (mkn_cb02h && maux_cb02h && wp_q_cb03h) || (mkm_cb02h && (wp_q_cb03h || !armed_q_cb03h));
  assign timm_cb03h = tz_cb02h || tph_cb03h;
  // Its complement, as one sum of products (R4: wake-pending and armed
  // straight from the flops): a nanowait with aux, an armed mwait, and no
  // wake pending.
  assign tcru_cb03h = !wp_q_cb03h && ((mkn_cb02h && maux_cb02h) || (mkm_cb02h && armed_q_cb03h));
  // The lanes M sends to pending (lm) and records (rec), before me.
  logic [NL-1:0] wl_cb02h, iu_cb02h, wn_cb02h, lm0_cb03h, rec0_cb03h, lm_cb03h, rec_cb03h;
  assign wl_cb02h   = missue_cb02h & mguard_cb02h;      // issued and guard true
  assign iu_cb02h   = missue_cb02h & ~mguard_cb02h;     // issued, guard false
  assign wn_cb02h   = wl_cb02h & ~mmet_cb02h;           // a barrier or phase wait parks these
  assign lm0_cb03h  = ({NL{mwc_cb02h}} & (iu_cb02h | mmet_cb02h)) |
                      ({NL{mtc_cb02h && timm_cb03h}} & missue_cb02h) | ({NL{tcru_cb03h}} & iu_cb02h);
  assign rec0_cb03h = ({NL{mwc_cb02h}} & wn_cb02h) | ({NL{tcru_cb03h}} & wl_cb02h);
  assign lm_cb03h   = {NL{me_cb02h}} & lm0_cb03h;
  assign rec_cb03h  = {NL{me_cb02h}} & rec0_cb03h;
  // The recorded wait: kind, id, expect (a barrier's the entry's parity, P2).
  logic [1:0]    rk_cb02h;
  logic [WI-1:0] ri_cb02h;
  logic [NL-1:0] re_cb02h;
  assign rk_cb02h = {mkp_cb02h || mtc_cb02h, mkw_cb02h || mtc_cb02h};
  assign ri_cb02h = mwc_cb02h ? mid_cb02h : WI'(mkm_cb02h);
  assign re_cb02h = ({NL{mkw_cb02h}} & {NL{mpar_cb02h}}) | ({NL{mkp_cb02h}} & mexp_cb02h);
  // M's summaries, each from the inputs.
  logic any_lm_cb03h, any_wl_cb02h;
  assign any_wl_cb02h = |wl_cb02h;
  assign any_lm_cb03h = me_cb02h && ((mwc_cb02h && (|(iu_cb02h | mmet_cb02h))) ||
                                     (mtc_cb02h && timm_cb03h && (|missue_cb02h)) ||
                                     (tcru_cb03h && (|iu_cb02h)));
  logic mtr_cb03h;   // M records a timed wait (on any lanes guard-true)
  assign mtr_cb03h = me_cb02h && tcru_cb03h;

  // C2's move (moveWaiters, P2): a barrier lane at the first phase whose
  // completion flips the parity it recorded, a phase lane at the final
  // phase of its parity. A lane M records this cycle is matched against
  // M's payload, a waiting lane against its flops.
  logic c2rb_cb02h, c2rp_cb02h;
`ifdef CCV_MUT_NOPARITY
  assign c2rb_cb02h = c2hit_cb02h && c2first_cb02h && mkw_cb02h && mid_cb02h == c2id_cb02h;
`else
  assign c2rb_cb02h = c2hit_cb02h && c2first_cb02h && mkw_cb02h && mid_cb02h == c2id_cb02h && (mpar_cb02h ^ c2par_cb02h);
`endif
  assign c2rp_cb02h = c2hit_cb02h && c2final_cb02h && mkp_cb02h && mid_cb02h == c2id_cb02h;
  logic [NL-1:0] mol_cb03h, mvw_cb03h, mvr_cb03h, mvl_cb03h, pm_cb02h;
  assign pm_cb02h = ~(mexp_cb02h ^ {NL{c2par_cb02h}});   // a phase lane's expect is the parity
  always_comb
    for (int l = 0; l < NL; l++)
      mol_cb03h[l] = lwi_q_cb03h[WI*l +: WI] == c2id_cb02h &&
`ifdef CCV_MUT_NOPARITY
                     ((lwk_q_cb03h[2*l +: 2] == W_BAR && c2first_cb02h) ||
`else
                     ((lwk_q_cb03h[2*l +: 2] == W_BAR && c2first_cb02h && (lwe_q_cb03h[l] ^ c2par_cb02h)) ||
`endif
                      (lwk_q_cb03h[2*l +: 2] == W_PHASE && c2final_cb02h && lwe_q_cb03h[l] == c2par_cb02h));
  logic c2w_cb03h;   // C2 moves this slice's waiting lanes (the kill clears them first)
  assign c2w_cb03h = c2hit_cb02h && !kil_cb03h;
  assign mvw_cb03h = {NL{c2w_cb03h}} & mol_cb03h;
  assign mvr_cb03h = rec_cb03h & ({NL{c2rb_cb02h}} | ({NL{c2rp_cb02h}} & pm_cb02h));
  assign mvl_cb03h = mvw_cb03h | mvr_cb03h;
  // Its summaries: any lane moves; a barrier or phase lane still waits after it.
  logic any_mol_cb03h, any_bpnm_cb03h, any_bpl_cb03h, any_mvl_cb03h, bpc_cb03h, any_wn_cb02h;
  logic any_wnpm_cb02h, any_wnpx_cb02h;
  assign any_mol_cb03h  = |mol_cb03h;
  assign any_bpnm_cb03h = |(bpl_cb03h & ~mol_cb03h);
  assign any_bpl_cb03h  = |bpl_cb03h;
  assign any_wn_cb02h   = |wn_cb02h;
  assign any_wnpm_cb02h = |(wn_cb02h & pm_cb02h);
  assign any_wnpx_cb02h = |(wn_cb02h & ~pm_cb02h);
  assign any_mvl_cb03h  = (c2w_cb03h && any_mol_cb03h) ||
                          (me_cb02h && mwc_cb02h && ((c2rb_cb02h && any_wn_cb02h) || (c2rp_cb02h && any_wnpm_cb02h)));
  assign bpc_cb03h = (!kil_cb03h && (c2w_cb03h ? any_bpnm_cb03h : any_bpl_cb03h)) ||
                     (me_cb02h && mwc_cb02h && !c2rb_cb02h && (c2rp_cb02h ? any_wnpx_cb02h : any_wn_cb02h));

  // The timed lanes after M (tm1), the monitor's (tb1), and their summaries.
  logic [NL-1:0] tm1_cb03h, tb1_cb03h;
  assign tm1_cb03h = ({NL{mtr_cb03h}} & wl_cb02h) | ({NL{!kil_cb03h}} & tml_cb03h);
  assign tb1_cb03h = ({NL{mtr_cb03h && mkm_cb02h}} & wl_cb02h) | ({NL{!kil_cb03h}} & tmb_cb03h);
  logic anytm1_cb03h, anytb1_cb03h, anytn1_cb03h;
  assign anytm1_cb03h = (mtr_cb03h && any_wl_cb02h) || (!kil_cb03h && (|tml_cb03h));
  assign anytb1_cb03h = (mtr_cb03h && mkm_cb02h && any_wl_cb02h) || (!kil_cb03h && (|tmb_cb03h));
  assign anytn1_cb03h = (mtr_cb03h && mkn_cb02h && any_wl_cb02h) || (!kil_cb03h && (|tmn_cb03h));

  // wakes(): twake takes the timed lanes of a resident context, else
  // leaves wake-pending; then mwake takes the monitor's.
  logic twf_cb03h, twr_cb03h, mwf_cb03h, mwr_cb03h;
  assign twf_cb03h = twin_cb03h && valid_q_cb03h && !k1_cb03h;
  assign twr_cb03h = twf_cb03h && res_q_cb03h && anytm1_cb03h;
  assign mwf_cb03h = mwin_cb03h && valid_q_cb03h && !k1_cb03h;
  // mwake takes nothing after a twake that took the timed lanes; the
  // monitor's are timed lanes, so 'twake took them' is 'twake won here'.
  assign mwr_cb03h = mwf_cb03h && !twf_cb03h && res_q_cb03h && anytb1_cb03h;
  // Any timed lane still waiting after the wakes, and any deadline's.
  logic any_tm3_cb03h, any_tn3_cb03h;
  assign any_tm3_cb03h = !twr_cb03h && ((mwr_cb03h && anytn1_cb03h) || (!mwr_cb03h && anytm1_cb03h));
  assign any_tn3_cb03h = !twr_cb03h && anytn1_cb03h;

  // The lanes each event sends to pending (toPending), and their summary.
  logic [NL-1:0] rel_cb03h;
  logic anyrel_cb03h;
  assign rel_cb03h    = lm_cb03h | mvl_cb03h | ({NL{twr_cb03h}} & tm1_cb03h) | ({NL{mwr_cb03h}} & tb1_cb03h);
  assign anyrel_cb03h = any_lm_cb03h | any_mvl_cb03h | twr_cb03h | mwr_cb03h;

  // readyCheck after M's toPending (before its record) and after C2's.
  logic rpm_cb03h, rpc_cb03h;
  assign rpm_cb03h = valid_q_cb03h && !res_q_cb03h && any_lm_cb03h && !any_bpl_cb03h;
  assign rpc_cb03h = valid_q_cb03h && !res_q_cb03h && any_mvl_cb03h && !bpc_cb03h;

  // The flags before the op.
  logic clr_cb03h, h0_cb03h, rp0_cb03h, tla_cb03h, cpa_cb03h, tlm_cb03h, tlp_cb03h, cpp_cb03h;
  logic wpp_cb03h, ap_cb03h, mwcx_cb03h;
  // P5: A's clear is only the deferred one, from the won-deferred flops
  // (a win never lands in a cycle the slice is clocked).
  assign clr_cb03h = wdr_cb03h[C] || kil_cb03h;
  assign h0_cb03h  = (held_q_cb03h && !(wdr_cb03h[C] && cooe_q_cb03h) && !kil_cb03h) ||
                     (me_cb02h && mwc_cb02h && mheld_cb02h);
  assign rp0_cb03h = (rp_q_cb03h && !(wdr_cb03h[C] && crdy_q_cb03h) && !kil_cb03h) ||
                     rpm_cb03h || rpc_cb03h;
  assign tla_cb03h = tl_q_cb03h && !wdx_cb03h[C];
  assign cpa_cb03h = cp_q_cb03h && !wdx_cb03h[C];
  assign tlm_cb03h = mtr_cb03h || tla_cb03h;
  assign tlp_cb03h = tlm_cb03h && !twf_cb03h;
  assign mwcx_cb03h = mwf_cb03h && res_q_cb03h && !any_tm3_cb03h && tlp_cb03h;
  assign cpp_cb03h = (cpa_cb03h && !mtr_cb03h) || mwcx_cb03h;
  assign wpp_cb03h = !kil_cb03h && ((wp_q_cb03h && !(me_cb02h && tph_cb03h)) ||
                                    (twf_cb03h && !twr_cb03h) || (mwf_cb03h && !mwr_cb03h));
  assign ap_cb03h  = !kil_cb03h && !(mwf_cb03h && res_q_cb03h) &&
                     ((me_cb02h && mka_cb02h) || (armed_q_cb03h && !(me_cb02h && mkm_cb02h && timm_cb03h)));

  // applyOp(), at M (P1): op 1 by the warp mask, op 0 by the slot, ops 2
  // and 3 by the warp (each decoded at the source, R1), never on a killed
  // context.
  logic op0_cb03h, op2_cb03h, op3_cb03h, opc_cb03h;
  assign op0_cb03h = o2hit_cb02h && o2f_cb02h && valid_q_cb03h;
`ifdef CCV_MUT_KILLOP2
  assign op2_cb03h = o2hit_cb02h && o2d_cb02h && valid_q_cb03h;
`else
  assign op2_cb03h = o2hit_cb02h && o2d_cb02h && valid_q_cb03h && !k1_cb03h;
`endif
  assign op3_cb03h = o2hit_cb02h && o2r_cb02h && valid_q_cb03h && !k1_cb03h;
  assign opc_cb03h = op1_cb02h || op0_cb03h || op3_cb03h;   // every lane cleared

  // pending: any before the op (R3: the win, a whole clear, masks it last).
  logic anyp_cb03h, pz_cb03h;
  assign anyp_cb03h = anyrel_cb03h || ((|pend_q_cb03h) && !clr_cb03h);
  assign pz_cb03h   = opc_cb03h || op2_cb03h;

  // ---- The merge (R2): one per flag, one per lane ----
  logic              n_valid_cb02h, n_res_cb02h, n_held_cb02h, n_armed_cb02h, n_wp_cb02h;
  logic              n_tl_cb02h, n_rp_cb02h, n_cp_cb02h, n_killed_cb02h;
  logic [WS-1:0]     n_slot_cb02h;
  logic [NL-1:0]     n_pend_cb02h;
  logic [2*NL-1:0]   n_lwk_cb02h;
  logic [WI*NL-1:0]  n_lwi_cb02h;
  logic [NL-1:0]     n_lwe_cb02h;
  logic              n_cfet_cb02h, n_cooe_cb02h, n_crdy_cb02h, n_t0_cb02h;
  // The flags the candidates read (R3: from the summaries).
  logic v3_cb03h, r3_cb03h, h3_cb03h, rp3_cb03h, ap3_cb03h, bp3_cb03h;
  assign v3_cb03h  = op1_cb02h || (valid_q_cb03h && !op0_cb03h);
  assign r3_cb03h  = op1_cb02h || op3_cb03h || (res_q_cb03h && !op0_cb03h && !op2_cb03h);
  assign h3_cb03h  = h0_cb03h && !opc_cb03h && !op2_cb03h;
  // Op 2: ready unless a barrier or phase lane waits, or only timed lanes
  // waited with nothing pending (RAU restores on the twake, SA-13).
  assign rp3_cb03h = !opc_cb03h && (rp0_cb03h || (op2_cb03h && !bpc_cb03h && !(any_tm3_cb03h && !anyp_cb03h)));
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
  // The kill clears every lane (it squashes C's record); op 2 the timed
  // lanes the wakes leave (with the wakes' own, a timed lane op 2 or twake
  // takes, or a monitor lane mwake takes).
  logic [NL-1:0] lclr_cb03h, lkeep_cb03h, lset_cb03h;
  assign lclr_cb03h  = {NL{opc_cb03h || kil_cb03h}} | lm_cb03h | mvl_cb03h |
                       ({NL{twr_cb03h || op2_cb03h}} & tm1_cb03h) | ({NL{mwr_cb03h}} & tb1_cb03h);
  assign lkeep_cb03h = ~lclr_cb03h & ~rec_cb03h;
  assign lset_cb03h  = ~lclr_cb03h & rec_cb03h;
  always_comb
    for (int l = 0; l < NL; l++) begin
      n_lwk_cb02h[2*l +: 2]   = (lwk_q_cb03h[2*l +: 2] & {2{lkeep_cb03h[l]}}) | (rk_cb02h & {2{lset_cb03h[l]}});
      n_lwi_cb02h[WI*l +: WI] = (lwi_q_cb03h[WI*l +: WI] & {WI{lkeep_cb03h[l]}}) | (ri_cb02h & {WI{lset_cb03h[l]}});
      n_lwe_cb02h[l]          = (lwe_q_cb03h[l] & lkeep_cb03h[l]) | (re_cb02h[l] & lset_cb03h[l]);
    end
  // The candidate flops (R3).
  assign n_cfet_cb02h = v3_cb03h && r3_cb03h && !h3_cb03h && ap3_cb03h;
  assign n_cooe_cb02h = v3_cb03h && r3_cb03h && h3_cb03h && ap3_cb03h && !bp3_cb03h;
  assign n_crdy_cb02h = v3_cb03h && !r3_cb03h && (rp3_cb03h || (ap3_cb03h && !bp3_cb03h));
  assign n_t0_cb02h   = !pz_cb03h && any_tn3_cb03h;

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
      tw_q_cb03h <= 1'b0; mw_q_cb03h <= 1'b0;
      cfet_k_cb03h <= 1'b0; cooe_k_cb03h <= 1'b0; crdy_k_cb03h <= 1'b0; pend_k_cb03h <= '0;
      valid_k_cb03h <= 1'b0; res_k_cb03h <= 1'b0; held_k_cb03h <= 1'b0; armed_k_cb03h <= 1'b0;
      wp_k_cb03h <= 1'b0; tl_k_cb03h <= 1'b0; cp_k_cb03h <= 1'b0; killed_k_cb03h <= 1'b0;
      slot_k_cb03h <= '0;
    end else if (ctx_en_cb03h) begin
      valid_q_cb03h <= n_valid_cb02h; res_q_cb03h <= n_res_cb02h; held_q_cb03h <= n_held_cb02h;
      armed_q_cb03h <= n_armed_cb02h; wp_q_cb03h <= n_wp_cb02h; tl_q_cb03h <= n_tl_cb02h;
      rp_q_cb03h <= n_rp_cb02h; cp_q_cb03h <= n_cp_cb02h; killed_q_cb03h <= n_killed_cb02h;
      slot_q_cb03h <= n_slot_cb02h; pend_q_cb03h <= n_pend_cb02h;
      lwk_q_cb03h <= n_lwk_cb02h; lwi_q_cb03h <= n_lwi_cb02h; lwe_q_cb03h <= n_lwe_cb02h;
      cooe_q_cb03h <= n_cooe_cb02h; crdy_q_cb03h <= n_crdy_cb02h;
      t0_q_cb03h <= n_t0_cb02h;
      // The wake bits (SI-37): set by the hit, which ev led, and held, with
      // the group on (ctx_en takes them), until C wins its channel.
      tw_q_cb03h <= (tw_cb03h[C] && !twin_cb03h) || twhit_cb02h;
      mw_q_cb03h <= (mw_cb03h[C] && !mwin_cb03h) || mwhit_cb02h;
      cfet_k_cb03h <= n_cfet_cb02h; cooe_k_cb03h <= n_cooe_cb02h; crdy_k_cb03h <= n_crdy_cb02h;
      pend_k_cb03h <= n_pend_cb02h;
      valid_k_cb03h <= n_valid_cb02h; res_k_cb03h <= n_res_cb02h; held_k_cb03h <= n_held_cb02h;
      armed_k_cb03h <= n_armed_cb02h; wp_k_cb03h <= n_wp_cb02h; tl_k_cb03h <= n_tl_cb02h;
      cp_k_cb03h <= n_cp_cb02h; killed_k_cb03h <= n_killed_cb02h; slot_k_cb03h <= n_slot_cb02h;
    end
  end

  // ---- The ungated flops: the won-deferred pair (S15) ----
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      wdr_q_cb03h <= 1'b0;
      wdx_q_cb03h <= 1'b0;
    end else begin
      wdr_q_cb03h <= wfet_cb03h | wooe_cb03h | wrdy_cb03h;
      wdx_q_cb03h <= wcx_cb03h;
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
  assign ev_o_cb02h = ev_q_cb02h;

  // ---- Assertions (S15) ----
  // At most one win per channel across slices: this slice wins only as
  // the lowest eligible context (the find-first), checked by the bench
  // over all 32; here, no win while killed.
  `CCV_ASSERT(syu_ctx_no_win_killed, !((wfet_cb03h || wooe_cb03h || wrdy_cb03h) && killed_q_cb03h && !ev_q_cb02h))
  // P5: no win in a cycle the slice is clocked, and none the kill takes.
  `CCV_ASSERT(syu_ctx_p5_quiet, !((wfet_cb03h || wooe_cb03h || wrdy_cb03h || wcx_cb03h) && ctx_en_cb03h))
  `CCV_ASSERT(syu_ctx_p5_kill, !(kh_cb02h[C] && valid_q_cb03h && (efet_cb03h[C] || eooe_cb03h[C] || erdy_cb03h[C])))
  // pending is never set on a lane with a wait.
  `CCV_ASSERT(syu_ctx_pend_no_wait, !(|(pend_q_cb03h & lwa_cb03h)))
  // M's issue and met lanes hold no wait (a lane that issues is not
  // parked): the summaries rely on it (R3).
  `CCV_ASSERT(syu_ctx_issue_no_wait, !(mhit_cb02h && |((missue_cb02h | mmet_cb02h) & lwa_cb03h)))
  // The sources' decode: one kind class, one op.
  `CCV_ASSERT(syu_ctx_mk_onehot, !mhit_cb02h || $onehot({mkw_cb02h, mkp_cb02h, mkn_cb02h, mkm_cb02h, mka_cb02h}))
  `CCV_ASSERT(syu_ctx_op_onehot, !o2hit_cb02h || $onehot({o2f_cb02h, o2a_cb02h, o2d_cb02h, o2r_cb02h}))
  `CCV_ASSERT_KNOWN(syu_ctx_kv_known, kv_cb01h)
  // SI-37: a wake hit lands only with the group on, ev having led it.
  `CCV_ASSERT(syu_ctx_wake_led, !((twhit_cb02h || mwhit_cb02h) && !ctx_en_cb03h))

endmodule
`undef CCV_CLK
`undef CCV_RST
