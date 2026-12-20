//===-- syu_bar_row.sv - SYU: row-valid, covered and live (syu_bar, S18) --===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 126): S2 and S15 (the state), S4 and S5 (the
//       completion), S14 (P1, P3, P8), S18 (syu_bar's split: this is
//       syu_bar_row).
// Model: sim/syu/syu_core.cpp: mArrive()'s and mExit()'s writes,
//       setCovered(), complete()'s clears, defaultComplete(), ctaLive(),
//       drainTest() and drainP8()'s apply, applyOp()'s op 0 and op 1.
//
// One instance, under syu_bar's wiring-only parent. It holds each
// context's row-valid and covered bit per barrier id (32 x 16 each), its
// live lanes (32 x 32) and a live-non-zero bit, and every write to them,
// in the model's order within a cycle:
//
// - M (pipe's M register, cnt's entry rule and completions): an arrive
//   writes its own context's bits at its id (row-valid set if the segment
//   it writes is not 0, covered as pipe computed it at X); a completion
//   clears the id's column over the slot's contexts (row-valid 0, covered
//   = no live lane). A default-rule completion clears after the write, a
//   count-rule one before it (the final phase writes the lanes past the
//   split). An exit writes its context's live lanes and its 16 covered
//   bits (pipe's, from X).
// - C (P8's apply): the drain's test of last cycle, if M completes
//   nothing this cycle and the check bit is still set (cnt's dtok),
//   clears its column when it completes.
// - O2 (P1, after the cycle's report): op 1 clears its contexts' bits and
//   sets their live lanes (the warp's last lanes, the rest all 32); op 0
//   clears its slot's contexts and their lanes.
//
// The default completion (S18): at X, row flops cov_pre (every other
// context of the slot covered at the id) and rv_other (some other context
// row-valid there), from the flops as forwarded by this cycle's M and
// apply; at M, complete = an arrive under the default rule, cov_pre, its
// own covered bit and (rv_other or its own segment). pipe and cnt compute
// the same from the same flops.
//
// The drain (P8): row flops the test of cnt's head (dead: no live lane in
// the slot; comp: the slot valid, the id's n = 0, every context covered
// and one row-valid) as it moves to the test, and applies it the next
// cycle M completes nothing.
//
// Stage tags (CCV-L23): row's state is one stage, cb01h; every input is
// tagged cb00h.
//
// Gates (CG): row-valid (with rv_o's copy) and covered by (id, block of 8
// contexts), 24 flops each, enabled by an id lead and a block lead; live
// and live-non-zero by block of 8 contexts (264 flops). The leads are
// row's own flops, set a cycle ahead from what can write next cycle: fx
// (moving to M), a held M's final phase, the drain's test and head, and
// O1's op (O2 never holds; CG-5). Ungated: the leads,
// cov_pre and rv_other (loaded every cycle), the drain's test and the reset.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK syu_core_clk
`define CCV_RST rst_r01h
module syu_bar_row #(
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,       // 5
  localparam int SW = ccv_prov_pkg::CCV_P_W_CTA_SLOT,      // 3
  localparam int NS = 1 << SW,                             // 8 CTA slots
  localparam int IW = ccv_params_pkg::CCV_W_BAR_ID,        // 4
  localparam int NI = 1 << IW,                             // 16 barrier ids
  localparam int LM = ccv_params_pkg::CCV_W_LANE_MASK,     // 32
  localparam int LIW = ccv_params_pkg::CCV_W_LANE_IDX,     // 5
  localparam int NB = NW / 8,                              // 4 blocks of 8 contexts
  localparam int PW = 6,                                   // a count of 32 lanes
  localparam int CW = 10                                   // a count (S3 kind 7)
) (
  input  logic                 syu_core_clk,
  input  logic                 rst_n,
  // front's fx (X's report) and op pipe, as the cycle starts.
  input  logic                 fxv_cb00h,
  input  logic [WW-1:0]        fxw_cb00h,
  input  logic [SW-1:0]        fxsl_cb00h,
  input  logic [IW-1:0]        fxid_cb00h,
  input  logic [NI-1:0]        fxio_cb00h,      //   its id, one-hot (front decodes it as it moves): the column select
  input  logic [2:0]           fxkd_cb00h,
  input  logic [CW-1:0]        fxax_cb00h,      // an init's n (aux's low bits; P9: n != 0 takes two cycles in M)
  input  logic [LM-1:0]        fxis_cb00h,      // its issue
  input  logic [LM-1:0]        fxgu_cb00h,      //   and guard (an exit's lanes; the lead)
  input  logic [NW-1:0]        o1hit_cb00h,     // O1's contexts (the lead)
  input  logic [1:0]           o1k_cb00h,       //   O1 holds an op 0 [0] or an op 1 [1]
  input  logic                 o2v_cb00h,
  input  logic [3:0]           o2op_cb00h,      // one-hot: [0] free [1] alloc [2] demote [3] restore
  input  logic [NW-1:0]        o2hit_cb00h,     // the contexts O2's op applies to
  input  logic [WW-1:0]        o2w_cb00h,
  input  logic [LIW-1:0]       o2ll_cb00h,
  // pipe's M register (after the kill).
  input  logic                 mv_cb00h,        // M holds a report
  input  logic                 mar_cb00h,       //   an arrive
  input  logic                 mex_cb00h,       //   an exit
  input  logic [WW-1:0]        mw_cb00h,
  input  logic [SW-1:0]        msl_cb00h,
  input  logic [IW-1:0]        mid_cb00h,
  input  logic                 mnxf_cb00h,      //   which M holds for its final phase next (S18's split)
  input  logic                 mi1_cb00h,       // M holds an init's first cycle (cnt's; P9: it writes next cycle)
  input  logic                 msnzi_cb00h,     // the arrive's segment is not 0 (pipe's; a default or no-phase arrive)
  input  logic                 mowni_cb00h,     //   and covers its context's live lanes
  input  logic [LM-1:0]        mln_cb00h,       // the exit's lanes (issue & guard)
  input  logic [NI-1:0]        mcv_cb00h,       // the exit's covered bits (X's)
  // cnt's flops.
  input  logic                 mdf_cb00h,       // M's entry is under the default rule (n = 0)
  input  logic                 mclr_cb00h,      // M completes a count-rule phase or an init
  input  logic                 xhold_cb00h,     // M keeps its report for another phase
  input  logic [PW-1:0]        mrem_cb00h,      //   a phase's remainder after it (the final's lanes left over)
  input  logic [NS-1:0]        sv_cb00h,        // the slot copy: valid
  input  logic [NS*NW-1:0]     smk_cb00h,       //   and contexts
  input  logic                 dhv_cb00h,       // the drain's head (P8)
  input  logic [SW-1:0]        dhsl_cb00h,
  input  logic [IW-1:0]        dhid_cb00h,
  input  logic                 dhn0_cb00h,      //   its entry's n = 0
  input  logic                 dtok_cb00h,      // the test's check bit is still set
  // To pipe and cnt.
  output logic [NW*NI-1:0]     rv_o_cb01h,      // row-valid, [NI*v + id]
  output logic [NW*LM-1:0]     live_o_cb01h,    // live lanes, [LM*v + lane]
  output logic [NW-1:0]        lnz_o_cb01h,     // some lane live
  output logic                 cpo_o_cb01h,     // cov_pre: X's other contexts covered
  output logic                 rvo_o_cb01h,     // X's other contexts: one row-valid
  output logic                 dtv_o_cb01h,     // the drain's test (P8)
  output logic                 dtc_o_cb01h      //   completes
);

  // The bench's mutants (test/syu/run-rtl.sh), each a behaviour the bench
  // must catch.
`ifdef CCV_MUT_ROW_NOFWD
  localparam bit M_NOFWD = 1'b1;   // cov_pre and rv_other read the column without this cycle's M and apply
`else
  localparam bit M_NOFWD = 1'b0;
`endif
`ifdef CCV_MUT_ROW_OWNKEEP
  localparam bit M_OWNKEEP = 1'b1;   // a default completion keeps M's own write
`else
  localparam bit M_OWNKEEP = 1'b0;
`endif
`ifdef CCV_MUT_ROW_NOEXFIN
  localparam bit M_NOEXFIN = 1'b1;   // the exit's lead ignores a final exit (every id turns covered)
`else
  localparam bit M_NOEXFIN = 1'b0;
`endif
`ifdef CCV_MUT_ROW_NOTHERM
  localparam bit M_NOTHERM = 1'b1;   // an op 1 sets every lane of the warp's last context
`else
  localparam bit M_NOTHERM = 1'b0;
`endif
`ifdef CCV_MUT_ROW_OPCOV
  localparam bit M_OPCOV = 1'b1;   // an op leaves covered bits set
`else
  localparam bit M_OPCOV = 1'b0;
`endif

  localparam logic [2:0] K_ARRIVE = 3'd0, K_EXIT = 3'd3, K_INIT = 3'd7;

  // ---- Reset (RST-1) ----
  logic rst_cb01h_n;
  always_ff @(posedge syu_core_clk) rst_cb01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cb01h_n;

  // ---- The state ----
  (* keep *) logic [NW*NI-1:0] rv_q_cb01h, rv_k_cb01h;   // [NI*v + id]; rv_k: rv_o's copy (NGD-7)
  logic [NW*NI-1:0] cov_q_cb01h;
  logic [NW*LM-1:0] live_q_cb01h;              // [LM*v + lane]
  // lnz_k: lnz's output copy (NGD-7: cnt reads it 18 NGD deep, so it must
  // arrive at 3, and lnz_q's own uses run 10).
  (* keep *) logic [NW-1:0] lnz_q_cb01h, lnz_k_cb01h;
  (* keep *) logic  cpo_q_cb01h, rvo_q_cb01h, cpo_k_cb01h, rvo_k_cb01h;   // _k: the outputs' copies
  (* keep *) logic  dtv_q_cb01h, dtc_q_cb01h, dtv_k_cb01h, dtc_k_cb01h;
  logic [SW-1:0]    dtsl_q_cb01h;
  logic [IW-1:0]    dtid_q_cb01h;
  logic [NI-1:0]    idl_q_cb01h;               // leads: an id that may be written
  logic [NB-1:0]    blk_q_cb01h, lvb_q_cb01h;  //   a block whose bits, or live, may be

  // ---- The slot masks M, X, the head and the test read ----
  logic [NW-1:0] mmk_cb00h, xmk_cb00h, hmk_cb00h, tmk_cb01h;
  logic [NW-1:0] moh_cb00h, xoh_cb00h, o2woh_cb00h;
  logic [NI-1:0] mio_cb00h, xio_cb00h, tio_cb01h, hio_cb00h;
  always_comb begin
    mmk_cb00h = smk_cb00h[NW*msl_cb00h +: NW];
    xmk_cb00h = smk_cb00h[NW*fxsl_cb00h +: NW];
    hmk_cb00h = smk_cb00h[NW*dhsl_cb00h +: NW];
    tmk_cb01h = smk_cb00h[NW*dtsl_q_cb01h +: NW];
    moh_cb00h = '0;
    moh_cb00h[mw_cb00h] = 1'b1;
    xoh_cb00h = '0;
    xoh_cb00h[fxw_cb00h] = 1'b1;
    o2woh_cb00h = '0;
    o2woh_cb00h[o2w_cb00h] = 1'b1;
    mio_cb00h = '0;
    mio_cb00h[mid_cb00h] = 1'b1;
    xio_cb00h = fxio_cb00h;
    tio_cb01h = '0;
    tio_cb01h[dtid_q_cb01h] = 1'b1;
    hio_cb00h = '0;
    hio_cb00h[dhid_cb00h] = 1'b1;
  end

  // ---- M's write (S18's split) ----
  // An arrive writes its segment unless M keeps it for another phase. A
  // count-rule phase's segment is the lanes left over, which pipe ranks at
  // M: not 0 when cnt's remainder is not, and never all of the context's
  // live lanes (the phase took some of them).
  logic mwr_cb00h, msnz_cb00h, mown_cb00h;
  assign mwr_cb00h  = mar_cb00h && !xhold_cb00h;
  assign msnz_cb00h = mclr_cb00h ? |mrem_cb00h : msnzi_cb00h;
  assign mown_cb00h = mowni_cb00h && !mclr_cb00h;

  // ---- M's completion (S4, S18) and the drain's apply (P8) ----
  logic dflt_cb01h, mcomp_cb01h, ap_cb01h;
  logic wre_cb01h, exv_cb00h;
  // (A default-rule arrive never clears (mclr is a count-rule phase's or
  // an init's: syu_bar_row_dfclr), so its test reads pipe's flags direct,
  // and mclr reaches the clears through mcomp alone.)
  assign dflt_cb01h  = mv_cb00h && mar_cb00h && mdf_cb00h && cpo_q_cb01h && mowni_cb00h &&
                       (rvo_q_cb01h || msnzi_cb00h);
  assign mcomp_cb01h = dflt_cb01h || mclr_cb00h;
  assign ap_cb01h    = dtv_q_cb01h && !mcomp_cb01h && dtok_cb00h && dtc_q_cb01h;
  // The own write: a default completion clears it again (write, then clear).
  assign wre_cb01h   = mv_cb00h && mwr_cb00h && (!dflt_cb01h || M_OWNKEEP);
  assign exv_cb00h   = mv_cb00h && mex_cb00h;

  // ---- O2's op ----
  logic [NW-1:0] opc_cb00h, op1_cb00h;   // an op 0 or op 1 clears the context; an op 1 sets live
  logic [LM-1:0] therm_cb00h;             // the warp's last lanes: 0 .. o2ll
  always_comb begin
    opc_cb00h = o2hit_cb00h & {NW{o2v_cb00h && (o2op_cb00h[0] || o2op_cb00h[1])}};
    op1_cb00h = o2hit_cb00h & {NW{o2v_cb00h && o2op_cb00h[1]}};
    for (int l = 0; l < LM; l++) therm_cb00h[l] = !(LIW'(l) > o2ll_cb00h);
  end

  // ---- Next row-valid and covered, AND-OR (each (id, block) keeps its gate) ----
  // Per bit: cD a default completion's clear, cC a count or init clear, cA
  // the drain's, cO an op's; w the own write; x the exit's covered bit.
  logic [NW*NI-1:0] rv_n_cb01h, cov_n_cb01h;
  always_comb
    for (int v = 0; v < NW; v++)
      for (int i = 0; i < NI; i++) begin
        logic cd, cc, ca, co, w, x, clr;
        cd  = dflt_cb01h && mmk_cb00h[v] && mio_cb00h[i];
        cc  = mclr_cb00h && mmk_cb00h[v] && mio_cb00h[i];
        ca  = ap_cb01h && tmk_cb01h[v] && tio_cb01h[i];
        co  = opc_cb00h[v];
        w   = wre_cb01h && moh_cb00h[v] && mio_cb00h[i];
        x   = exv_cb00h && moh_cb00h[v];
        clr = cd || (cc && !w) || ca;
        rv_n_cb01h[NI*v + i]  = (rv_q_cb01h[NI*v + i] && !(cd || cc || ca || co)) ||
                                (w && msnz_cb00h && !co);
        cov_n_cb01h[NI*v + i] = (cov_q_cb01h[NI*v + i] && !(clr || w || x || (co && !M_OPCOV))) ||
                                (w && mown_cb00h && !co) ||
                                (clr && !lnz_q_cb01h[v] && !co) ||
                                (x && mcv_cb00h[i] && !co);
      end

  // ---- Next live ----
  logic [NW*LM-1:0] live_n_cb01h;
  logic [NW-1:0]    lnz_n_cb01h, lex_cb00h, lch_cb00h;
  always_comb
    for (int v = 0; v < NW; v++) begin
      lex_cb00h[v] = exv_cb00h && moh_cb00h[v] && !opc_cb00h[v];
      lch_cb00h[v] = lex_cb00h[v] || opc_cb00h[v];
      live_n_cb01h[LM*v +: LM] = (live_q_cb01h[LM*v +: LM] & {LM{!lch_cb00h[v]}}) |
                                 (live_q_cb01h[LM*v +: LM] & ~mln_cb00h & {LM{lex_cb00h[v]}}) |
                                 ((therm_cb00h | {LM{M_NOTHERM}}) & {LM{op1_cb00h[v] && o2woh_cb00h[v]}}) |
                                 ({LM{op1_cb00h[v] && !o2woh_cb00h[v]}});
      lnz_n_cb01h[v] = (lnz_q_cb01h[v] && !lch_cb00h[v]) || op1_cb00h[v] ||
                       (lex_cb00h[v] && |(live_q_cb01h[LM*v +: LM] & ~mln_cb00h));
    end

  // ---- cov_pre and rv_other for X's report (S18), forwarded from this cycle's M and apply ----
  // Two results, M's default completion selecting at the end (its path is
  // the long one): d, M completes by the default rule, which then writes
  // nothing else (no exit, no count or init clear, no apply: P3); n, it
  // does not.
  logic [NW-1:0] xcov_cb01h, xrv_cb01h, xcovd_cb01h, xrvd_cb01h, xrvc_cb01h, xcovc_cb01h, xoth_cb00h;
  logic [NW-1:0] xcc_cb00h, xca_cb01h, xw_cb00h, xx_cb00h, xclr_cb01h, xmc_cb00h;
  logic          cpo_n_cb01h, rvo_n_cb01h, xmid_cb00h, xdid_cb01h, apn_cb01h, cpon_cb01h, rvon_cb01h;
  logic          cpod_cb01h, rvod_cb01h;
  assign xmid_cb00h = mid_cb00h == fxid_cb00h;
  assign xdid_cb01h = dtid_q_cb01h == fxid_cb00h;
  // The apply, when M's default rule completes nothing.
  assign apn_cb01h  = dtv_q_cb01h && !mclr_cb00h && dtok_cb00h && dtc_q_cb01h;
  always_comb begin
    xoth_cb00h = xmk_cb00h & ~xoh_cb00h;
    for (int v = 0; v < NW; v++) begin
      // X's column by AND-OR over the id's one-hot: each select drives 64
      // gates, not 512 muxes (the fanout term).
      xrvc_cb01h[v]  = |(rv_q_cb01h[NI*v +: NI] & xio_cb00h);
      xcovc_cb01h[v] = |(cov_q_cb01h[NI*v +: NI] & xio_cb00h);
      xmc_cb00h[v]   = mmk_cb00h[v] && xmid_cb00h;
      xw_cb00h[v]    = mv_cb00h && mwr_cb00h && moh_cb00h[v] && xmid_cb00h;
      xx_cb00h[v]    = exv_cb00h && moh_cb00h[v];
      xcc_cb00h[v]   = mclr_cb00h && xmc_cb00h[v] && !xw_cb00h[v];
      xca_cb01h[v]   = apn_cb01h && tmk_cb01h[v] && xdid_cb01h;
      xclr_cb01h[v]  = xcc_cb00h[v] || xca_cb01h[v];
      xrv_cb01h[v]   = M_NOFWD ? xrvc_cb01h[v] :
                       (xrvc_cb01h[v] && !((mclr_cb00h && xmc_cb00h[v]) || xca_cb01h[v])) ||
                       (xw_cb00h[v] && msnz_cb00h);
      xcov_cb01h[v]  = M_NOFWD ? xcovc_cb01h[v] :
                       (xcovc_cb01h[v] && !(xclr_cb01h[v] || xw_cb00h[v] || xx_cb00h[v])) ||
                       (xw_cb00h[v] && mown_cb00h) || (xclr_cb01h[v] && !lnz_q_cb01h[v]) ||
                       (xx_cb00h[v] && |(mcv_cb00h & xio_cb00h));
      xrvd_cb01h[v]  = xrvc_cb01h[v] && !xmc_cb00h[v];
      xcovd_cb01h[v] = xmc_cb00h[v] ? !lnz_q_cb01h[v] : xcovc_cb01h[v];
    end
    cpon_cb01h  = &(xcov_cb01h | ~xoth_cb00h);
    rvon_cb01h  = |(xrv_cb01h & xoth_cb00h);
    cpod_cb01h  = &(xcovd_cb01h | ~xoth_cb00h);
    rvod_cb01h  = |(xrvd_cb01h & xoth_cb00h);
    cpo_n_cb01h = dflt_cb01h ? cpod_cb01h : cpon_cb01h;
    rvo_n_cb01h = dflt_cb01h ? rvod_cb01h : rvon_cb01h;
  end

  // ---- The drain's test of the head (P8), from the flops ----
  logic          hdead_cb01h, hcomp_cb01h, dtld_cb01h;
  logic [NW-1:0] hcov_cb01h, hrv_cb01h;
  always_comb
    for (int v = 0; v < NW; v++) begin
      hcov_cb01h[v] = cov_q_cb01h[NI*v + dhid_cb00h];
      hrv_cb01h[v]  = rv_q_cb01h[NI*v + dhid_cb00h];
    end
  assign hdead_cb01h = sv_cb00h[dhsl_cb00h] && !(|(hmk_cb00h & lnz_q_cb01h));
  assign hcomp_cb01h = sv_cb00h[dhsl_cb00h] && !hdead_cb01h && dhn0_cb00h &&
                       (&(hcov_cb01h | ~hmk_cb00h)) && (|(hrv_cb01h & hmk_cb00h));
  // The test moves on when it applies or is dropped: M completes nothing.
  assign dtld_cb01h  = dhv_cb00h && (!dtv_q_cb01h || !mcomp_cb01h);

  // The test's data, AND-OR (ungated: the load is cnt's head).
  logic          dtc_n_cb01h;
  logic [SW-1:0] dtsl_n_cb01h;
  logic [IW-1:0] dtid_n_cb01h;
  assign dtc_n_cb01h  = (hcomp_cb01h && dtld_cb01h) || (dtc_q_cb01h && !dtld_cb01h);
  assign dtsl_n_cb01h = (dhsl_cb00h & {SW{dtld_cb01h}}) | (dtsl_q_cb01h & {SW{!dtld_cb01h}});
  assign dtid_n_cb01h = (dhid_cb00h & {IW{dtld_cb01h}}) | (dtid_q_cb01h & {IW{!dtld_cb01h}});

  // ---- The leads: what may be written next cycle ----
  // A lead names the ids and the blocks some event may write next cycle;
  // each (id, block) gate opens on the two together. The events, each from
  // what it reads next cycle:
  //  X's arrive (fx, to be M): its own bit, and on completion its slot's
  //    contexts at its id; X's init: its slot's contexts at its id;
  //  X's exit: its context's covered bits, at the ids it holds a segment
  //    for, or at every id if it may leave no live lane (then each turns
  //    covered); an id it holds none for is not covered while a lane is
  //    live (every write that leaves rv 0 leaves cov = !lnz), so is kept;
  //  M's counted arrive, held for its final phase: its own bit (a middle
  //    phase clears what the first cleared; X holds meanwhile, the drain
  //    never tests M's slot (P7) and no op touches M's context (P1);
  //    syu_bar_row_lead checks it);
  //  the drain (P8): the head the test takes, if it completes, and the
  //    test, if it holds (M completes) and completes: its slot at its id;
  //  an op 0 or op 1 in O1 (O2's applies once, the cycle it holds it): its
  //    contexts, at the ids with a bit
  //    set, now or written this cycle (a bit can only be set next cycle if
  //    it is now, or if its gate is open now).
  logic          xevl_cb00h, xex_cb00h, xar_cb00h, xin_cb00h, mev_cb00h, xmx_cb00h, xfin_cb01h, hld_cb01h, tld_cb01h;
  logic [NW-1:0] ctxs_cb01h, lvs_cb01h, ohit_cb00h, o1h_cb00h, o0h_cb00h, opctx_cb01h, rcz_cb01h;
  logic [NI-1:0] ids_cb01h, opid_cb01h, xrvl_cb01h, exid_cb01h;
  logic [NB-1:0] blk_n_cb01h, lvb_n_cb01h, opb_cb00h;
  logic [LM-1:0] xln_cb00h, xlive_cb01h;
  logic          idany_cb01h;
  always_comb begin
    xar_cb00h   = fxv_cb00h && fxkd_cb00h == K_ARRIVE;
    xex_cb00h   = fxv_cb00h && fxkd_cb00h == K_EXIT;
    xin_cb00h   = fxv_cb00h && fxkd_cb00h == K_INIT;
    // (P9: an init with n != 0 writes in M's second cycle, so X's lead
    // skips it, and M's first cycle (mi1) leads its write instead.)
    xevl_cb00h  = xar_cb00h || (xin_cb00h && fxax_cb00h == '0);
    mev_cb00h   = mv_cb00h && mar_cb00h && mnxf_cb00h;   // a counted arrive M holds for its final phase
    hld_cb01h   = dtld_cb01h && hcomp_cb01h;
    tld_cb01h   = dtv_q_cb01h && mcomp_cb01h && dtc_q_cb01h;
    // The ops that write row's state: op 0 (free) and op 1 (alloc).
    o1h_cb00h   = o1hit_cb00h & {NW{o1k_cb00h[1]}};
    o0h_cb00h   = o1hit_cb00h & {NW{o1k_cb00h[0]}};
    ohit_cb00h  = o1h_cb00h | o0h_cb00h;
    for (int b = 0; b < NB; b++) opb_cb00h[b] = |ohit_cb00h[8*b +: 8];
    idany_cb01h = |idl_q_cb01h;
    for (int v = 0; v < NW; v++)
      rcz_cb01h[v] = |(rv_q_cb01h[NI*v +: NI] | cov_q_cb01h[NI*v +: NI]);
    for (int i = 0; i < NI; i++) begin
      opid_cb01h[i] = 1'b0;
      xrvl_cb01h[i] = 1'b0;
      for (int v = 0; v < NW; v++) begin
        opid_cb01h[i] = opid_cb01h[i] ||
                        ((rv_q_cb01h[NI*v + i] || cov_q_cb01h[NI*v + i]) && ohit_cb00h[v]);
        xrvl_cb01h[i] = xrvl_cb01h[i] || (rv_q_cb01h[NI*v + i] && xoh_cb00h[v]);
      end
      opid_cb01h[i] = opid_cb01h[i] || (idl_q_cb01h[i] && |(blk_q_cb01h & opb_cb00h));
    end
    for (int v = 0; v < NW; v++)
      opctx_cb01h[v] = ohit_cb00h[v] && (rcz_cb01h[v] || (blk_q_cb01h[v / 8] && idany_cb01h));
    // X's exit: its lanes, and its context's live lanes (M's exit of the
    // same context this cycle may take more: then assume the final one).
    xln_cb00h   = fxis_cb00h & fxgu_cb00h;
    xlive_cb01h = '0;
    for (int v = 0; v < NW; v++) xlive_cb01h = xlive_cb01h | (live_q_cb01h[LM*v +: LM] & {LM{xoh_cb00h[v]}});
    xmx_cb00h   = exv_cb00h && mw_cb00h == fxw_cb00h;
    xfin_cb01h  = xmx_cb00h || !(|(xlive_cb01h & ~xln_cb00h));
    exid_cb01h  = (xrvl_cb01h | (mio_cb00h & {NI{mv_cb00h && mwr_cb00h && mw_cb00h == fxw_cb00h}}) |
                   {NI{xfin_cb01h && !M_NOEXFIN}}) & {NI{xex_cb00h}};
    ctxs_cb01h  = (xoh_cb00h & {NW{xar_cb00h || xex_cb00h}}) | (xmk_cb00h & {NW{xevl_cb00h}}) | (mmk_cb00h & {NW{mi1_cb00h}}) |
                  (moh_cb00h & {NW{mev_cb00h}}) |
                  (tmk_cb01h & {NW{tld_cb01h}}) | (hmk_cb00h & {NW{hld_cb01h}}) | opctx_cb01h;
    ids_cb01h   = (xio_cb00h & {NI{xevl_cb00h}}) | exid_cb01h | opid_cb01h | (mio_cb00h & {NI{mi1_cb00h}}) |
                  (mio_cb00h & {NI{mev_cb00h}}) | (tio_cb01h & {NI{tld_cb01h}}) |
                  (hio_cb00h & {NI{hld_cb01h}});
    // live: X's exit, if it takes a live lane (or M's may); an op 1; an
    // op 0 of a context with a live lane (or whose live gate is open).
    for (int v = 0; v < NW; v++)
      lvs_cb01h[v] = (xoh_cb00h[v] && xex_cb00h && (xmx_cb00h || |(xlive_cb01h & xln_cb00h))) ||
                     o1h_cb00h[v] || (o0h_cb00h[v] && (lnz_q_cb01h[v] || lvb_q_cb01h[v / 8]));
    for (int b = 0; b < NB; b++) begin
      blk_n_cb01h[b] = |ctxs_cb01h[8*b +: 8];
      lvb_n_cb01h[b] = |lvs_cb01h[8*b +: 8];
    end
  end

  // ---- The registers ----
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      idl_q_cb01h  <= '0;
      blk_q_cb01h  <= '0;
      lvb_q_cb01h  <= '0;
      cpo_q_cb01h  <= 1'b0;
      rvo_q_cb01h  <= 1'b0;
      dtv_q_cb01h  <= 1'b0;
      dtc_q_cb01h  <= 1'b0;
      cpo_k_cb01h  <= 1'b0;
      rvo_k_cb01h  <= 1'b0;
      dtv_k_cb01h  <= 1'b0;
      dtc_k_cb01h  <= 1'b0;
      dtsl_q_cb01h <= '0;
      dtid_q_cb01h <= '0;
    end else begin
      idl_q_cb01h  <= ids_cb01h;
      blk_q_cb01h  <= blk_n_cb01h;
      lvb_q_cb01h  <= lvb_n_cb01h;
      cpo_q_cb01h  <= cpo_n_cb01h;
      rvo_q_cb01h  <= rvo_n_cb01h;
      dtv_q_cb01h  <= dtld_cb01h || (dtv_q_cb01h && mcomp_cb01h);
      dtc_q_cb01h  <= dtc_n_cb01h;
      cpo_k_cb01h  <= cpo_n_cb01h;
      rvo_k_cb01h  <= rvo_n_cb01h;
      dtv_k_cb01h  <= dtld_cb01h || (dtv_q_cb01h && mcomp_cb01h);
      dtc_k_cb01h  <= dtc_n_cb01h;
      dtsl_q_cb01h <= dtsl_n_cb01h;
      dtid_q_cb01h <= dtid_n_cb01h;
    end
  end

  for (genvar b = 0; b < NB; b++) begin : g_b
    for (genvar i = 0; i < NI; i++) begin : g_i
      logic rc_en_cb01h;
      assign rc_en_cb01h = idl_q_cb01h[i] && blk_q_cb01h[b];
      always_ff @(posedge syu_core_clk) begin
        if (rst_r01h) begin
          for (int k = 0; k < 8; k++) begin
            rv_q_cb01h[NI*(8*b + k) + i]  <= 1'b0;
            rv_k_cb01h[NI*(8*b + k) + i]  <= 1'b0;
            cov_q_cb01h[NI*(8*b + k) + i] <= 1'b0;
          end
        end else if (rc_en_cb01h) begin
          for (int k = 0; k < 8; k++) begin
            rv_q_cb01h[NI*(8*b + k) + i]  <= rv_n_cb01h[NI*(8*b + k) + i];
            rv_k_cb01h[NI*(8*b + k) + i]  <= rv_n_cb01h[NI*(8*b + k) + i];
            cov_q_cb01h[NI*(8*b + k) + i] <= cov_n_cb01h[NI*(8*b + k) + i];
          end
        end
      end
    end
    logic lv_en_cb01h;
    assign lv_en_cb01h = lvb_q_cb01h[b];
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h) begin
        live_q_cb01h[LM*8*b +: LM*8] <= '0;
        lnz_q_cb01h[8*b +: 8]        <= '0;
        lnz_k_cb01h[8*b +: 8]        <= '0;
      end else if (lv_en_cb01h) begin
        live_q_cb01h[LM*8*b +: LM*8] <= live_n_cb01h[LM*8*b +: LM*8];
        lnz_q_cb01h[8*b +: 8]        <= lnz_n_cb01h[8*b +: 8];
        lnz_k_cb01h[8*b +: 8]        <= lnz_n_cb01h[8*b +: 8];
      end
    end
  end

  assign rv_o_cb01h   = rv_k_cb01h;
  assign live_o_cb01h = live_q_cb01h;
  assign lnz_o_cb01h  = lnz_k_cb01h;
  assign cpo_o_cb01h  = cpo_k_cb01h;
  assign rvo_o_cb01h  = rvo_k_cb01h;
  assign dtv_o_cb01h  = dtv_k_cb01h;
  assign dtc_o_cb01h  = dtc_k_cb01h;

  // ---- Assertions ----
  // The drain never applies to M's slot (P7: D's check hold), and no op 1
  // touches M's context (P1's two-cycle rule). An op 0 may (a report D
  // took before it, P10's op-behind-report): it applies after M's record,
  // its clear winning over M's write above.
  `CCV_ASSERT(syu_bar_row_apply_m, !(ap_cb01h && mv_cb00h && msl_cb00h == dtsl_q_cb01h))
  `CCV_ASSERT(syu_bar_row_op_m, !(mv_cb00h && (mar_cb00h || mex_cb00h) && op1_cb00h[mw_cb00h]))
  // live-non-zero is live's OR (the drain's dead test reads it).
  logic [NW-1:0] lnzc_cb01h;
  always_comb
    for (int v = 0; v < NW; v++) lnzc_cb01h[v] = |live_q_cb01h[LM*v +: LM];
  `CCV_ASSERT(syu_bar_row_lnz, lnz_q_cb01h == lnzc_cb01h)
  // An id a context holds no segment for is not covered while a lane of it
  // is live (the exit's lead keeps those ids).
  logic [NW-1:0] covx_cb01h;
  always_comb
    for (int v = 0; v < NW; v++)
      covx_cb01h[v] = lnz_q_cb01h[v] && |(cov_q_cb01h[NI*v +: NI] & ~rv_q_cb01h[NI*v +: NI]);
  `CCV_ASSERT(syu_bar_row_cov_rv, covx_cb01h == '0)
  // The leads: no bit would change under a closed gate.
  logic [NW*NI-1:0] rcx_cb01h;
  logic [NB-1:0]    lvx_cb01h;
  always_comb begin
    for (int v = 0; v < NW; v++)
      for (int i = 0; i < NI; i++)
        rcx_cb01h[NI*v + i] = !(idl_q_cb01h[i] && blk_q_cb01h[v / 8]) &&
                              ((rv_n_cb01h[NI*v + i] != rv_q_cb01h[NI*v + i]) ||
                               (cov_n_cb01h[NI*v + i] != cov_q_cb01h[NI*v + i]));
    for (int b = 0; b < NB; b++)
      lvx_cb01h[b] = !lvb_q_cb01h[b] && ((live_n_cb01h[LM*8*b +: LM*8] != live_q_cb01h[LM*8*b +: LM*8]) ||
                                         (lnz_n_cb01h[8*b +: 8] != lnz_q_cb01h[8*b +: 8]));
  end
  `CCV_ASSERT(syu_bar_row_dfclr, !(mv_cb00h && mar_cb00h && mdf_cb00h && mclr_cb00h))
  `CCV_ASSERT(syu_bar_row_lead, rcx_cb01h == '0 && lvx_cb01h == '0)

  `CCV_ASSERT(syu_bar_row_lnz_copy, lnz_k_cb01h == lnz_q_cb01h)
endmodule

`undef CCV_CLK
`undef CCV_RST
