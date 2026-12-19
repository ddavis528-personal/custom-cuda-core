// pca_eng's divergence landing (C) (test/pca/run-formal.sh; WA re:PI-28,
// ruling A: the landing is pca_eng's since pca_div merged into it), against
// a shadow of the landing written here, independently, in the PCA model's
// terms (sim/pca/pca_core.cpp: per cycle the kill, then a direction-0
// command, then the state).
//
// Every landing input is free (fet_pca_mig's valid and payload, the
// command's, the kill's valid and mask) but for the environment's promises,
// assumed:
//   no_second_open  RAU sends no direction-0 command for a warp already
//                   open, unless the kill in the same cycle takes it first
//                   (Q8: one open demotion a warp).
//   e14             a state lands only for a warp open (its command in this
//                   cycle or before) or dead (WA re:PI-14 (2); E14).
//   e14_beat        and that command comes no later than the state's beat 0:
//                   none for the warp whose beats are landing (FA-8), so a
//                   state is written whole or dropped whole, as the model's
//                   gather decides it at its last beat.
//   beats           FET's order (FA-8): beats 0..NRF-1 a state, one warp's
//                   in a row, the next beat 0 after a kill whose mask lands
//                   on the warp before its last beat (the model drops the
//                   gather then).
//   places          a direction-0 command names a place below
//                   CCV_PCA_PLACES (NONE, all ones, is not a place).
//   the epoch       the kill's epoch is RAU's count of its kill_valids, so
//                   every kill lands on its own edge (ungated: the late-kill
//                   path stays idle; it is the value bench's).
// and the rest of pca_eng held idle: no row (rv low), no restore (every
// command direction 0), nothing sent back (the senders' credits low). With
// no row 16 no demotion's done is picked, so the place table is written by
// the commands and the kills alone, as the shadow's; a done's clearing of
// its entry, after div_in, is the value bench's (run-rtl.sh's traces, with
// eng_div_place asserted there too). The SRAMs, the array gates and the
// RFs are read as shells (run-formal.sh's BBOX); the RF pins are read
// inside pca_eng.
// Under them, for all time (each target alone, with the fvh_* helpers
// below, by k-induction):
//   credit_bound    the credit returns at L+1 for every state, and at no
//                   other time (R10 at (C): progress bound 1).
//   write_exact     the RFs' write enable at L+1 is the shadow's: an open
//                   warp's beat is written, a dead one's dropped (Q8's
//                   open set and dead mask agree with the shadow's).
//   write_beat      PCA's own beat count, which picks the RF a beat is
//                   written to, is the shadow's (fvh_beat, every cycle).
//   write_place     a write goes to the place the warp's command named.
//   div_in_exact    div_in at L+2 is the last beat's write's warp, unless the
//                   kill whose mask lands at L+1 takes it (R7).
//   div_in_hot      div_in's one-hot copy is its warp's.
// and pca_eng's own (eng_div_e14, eng_div_cmd_on_open, eng_div_place,
// eng_div_credit_at_release, eng_div_write_live, and FA-8's eng_div_beat,
// eng_div_beat_warp and eng_div_e14_beat).
`include "ccv_if.svh"
`include "ccv_params_pkg.sv"
`include "ccv_assert.svh"
`define CCV_CLK clk
`define CCV_RST !up
module fv_div #(
  parameter int NW   = ccv_params_pkg::CCV_WARP_CONTEXTS,
  parameter int WW   = ccv_params_pkg::CCV_W_WARP_ID,
  parameter int WR   = ccv_params_pkg::CCV_W_MIG_ROW,
  parameter int WP   = ccv_params_pkg::CCV_W_PCA_PLACE,
  parameter int WDAT = ccv_params_pkg::CCV_W_DATA,
  parameter int NPL  = ccv_params_pkg::CCV_PCA_PLACES,
  parameter int RFW  = ccv_params_pkg::CCV_W_MIG_BEAT,          // a beat
  parameter int NRF  = ccv_prov_pkg::CCV_FET_MIG_BEATS,         // beats a state
  parameter int WBI  = ccv_params_pkg::CCV_W_FET_MIG_BEAT_IDX,  // a beat's index
  parameter int WD   = WW + WBI + RFW,                          // fet_pca_mig's payload
  parameter int WRP  = WW + WR + WDAT,
  parameter int WC   = WW + 1 + WP
) (
  input logic clk,
  // ---- Free inputs: top-level ports, free in every cycle -------------------
  input logic           rst_n,
  input logic           fv, cv, kv,
  input logic [WD-1:0]  fp,
  input logic [WC-1:0]  cp,
  input logic [NW-1:0]  km,
  input logic           rv,           // RCU's row valid, held low
  input logic [WRP-1:0] rp,
  input logic           mocr, focr, docr, eocr,  // the senders' credits, held low
  input logic           cea,          // ce_alert's level, free
  input logic           rwk           // RAU's wake: no proved property reads it
);
  // ---- Reset: rst_n free, assumed low for cycles 0 and 1 and high from
  // cycle 2 (IN-36). Every DUT flop starts anywhere (-ff2anyinit), its two
  // reset stages too, so the flopped reset is unknown in cycles 0 and 1
  // (run-formal.sh skips them: chformal -skip 2), low in 2 and 3, and high
  // from 4 (RST-2), every flop with a reset cleared. No lead before cycle 4.
  logic [2:0] boot = '0;
  always_ff @(posedge clk) begin
    if (boot != 3'd5) boot <= boot + 3'd1;
  end
  logic up;       // every shadow flop has seen a clean cycle
  assign up = boot == 3'd5;
  always @(posedge clk) assume (rst_n == (boot >= 3'd2));
  always @(posedge clk) if (boot < 3'd4) assume (!fv && !cv && !kv);

  // The kill epoch as RAU sends it: a count of the kill_valids before this
  // cycle, so it never differs from pca_eng's copy.
  logic [1:0] ep = 2'd0;
  always_ff @(posedge clk) begin
    if (boot < 3'd4) ep <= 2'd0;     // pca_eng's copy is reset to 0 by then
    else             ep <= ep + 2'(kv);
  end
  logic fcr;
  pca_eng dut (
    .pca_core_clk (clk),
    .rst_n        (rst_n),
    .rv_cp00h     (rv),
    .rp_cp01h     (rp),
    .rcr_cp03h    (),
    .cv_cp00h     (cv),
    .cp_cp01h     (cp),
    .cw_cp00h     (rwk),
    .ccr_cp01h    (),
    .fdp_cp01h    (fp),
    .fdcr_cp02h   (fcr),
    .mov_cp03h    (),
    .mop_cp03h    (),
    .mocr_cp01h   (mocr),
    .fov_cp03h    (),
    .fop_cp03h    (),
    .focr_cp01h   (focr),
    .mowk_cp03h   (),
    .fowk_cp03h   (),
    .dowk_cp03h   (),
    .eowk_cp03h   (),
    .ecl_cp03h    (),
    .ecv_cp03h    (),
    .ecu_cp03h    (),
    .eca_cp03h    (),
    .ecs_cp03h    (),
    .dov_cp03h    (),
    .dop_cp03h    (),
    .docr_cp01h   (docr),
    .eov_cp03h    (),
    .eop_cp03h    (),
    .eocr_cp01h   (eocr),
    .cea_cp01h    (cea),
    .kv_cp00h     (kv),
    .km_cp00h     (km),
    .ke_cp00h     (ep),
    .kill_ack_cp03h       (),
    .kill_ack_epoch_cp03h (),
    .fv_cp00h     (fv),
    .qsc_cp03h    (),
    .kmo_cp02h    (),
    .aso_cp02h    (),
    .igo_cp01h    ('0),      // no injection: the landing does not read it
    .ito_cp01h    (1'b0)
  );
  // The landing's outputs, inside pca_eng since the merge: the RFs' write
  // pins and div_in, as the RFs and the done pick read them.
  logic          rwe;
  logic [WP-1:0] rwa;
  logic          dinv;
  logic [WW-1:0] dinw;
  logic [NW-1:0] dinh;
  assign rwe  = dut.div_we_cp02h;
  assign rwa  = dut.div_wa_cp02h;
  assign dinv = dut.div_dinv_cp02h;
  assign dinw = dut.div_dinw_cp02h;
  assign dinh = dut.div_dinh_cp02h;

  // ---- The rest of pca_eng, idle -------------------------------------------
  always @(posedge clk) assume (!rv);                              // no row
  always @(posedge clk) assume (!mocr && !focr && !docr && !eocr); // nothing owed

  // ---- The shadow -----------------------------------------------------------
  // The kill's entry flops (WA's ruling on PI-31): the kill's valid and its
  // mask a cycle late, so its lead and L come a cycle after a state's.
  logic          kvd = 1'b0;
  logic [NW-1:0] kmd = '0;
  always_ff @(posedge clk) begin
    kvd <= kv;
    kmd <= km;
  end
  // The leads, a cycle later: the payloads' cycle L.
  logic fq = 1'b0, cq = 1'b0, kq = 1'b0;
  always_ff @(posedge clk) begin
    fq <= fv;
    cq <= cv;
    kq <= kvd;
  end
  always @(posedge clk) if (cq) assume (!cp[WP]);                  // no restore
  always @(posedge clk) if (cq) assume (cp[WP-1:0] < WP'(NPL));    // places
  // L's payloads, taken at L's edge as pca_eng takes them: the shadow
  // decides in L+1, the stage pca_eng's table decides in, so what PDR must
  // find is that the two tables are equal, warp by warp.
  logic          f2 = 1'b0, c2 = 1'b0, k2 = 1'b0;
  logic [WW-1:0] ws2 = '0, cw2 = '0;
  logic [WP-1:0] cpl2 = '0;
  logic [NW-1:0] km2 = '0;
  logic [WBI-1:0] bi2 = '0;
  always_ff @(posedge clk) begin
    f2   <= fq;
    bi2  <= fp[RFW +: WBI];
    c2   <= cq;
    k2   <= kq;
    ws2  <= fp[WD-1 -: WW];
    cw2  <= cp[WC-1 -: WW];
    cpl2 <= cp[WP-1:0];
    km2  <= kmd;
  end
  logic [NW-1:0]    open = '0, dead = '0;
  logic [NW*WP-1:0] plc = '0;
  // Loops, not variable part-selects: no out-of-range x in the model.
  logic [WP-1:0] plw;
  always @(*) begin
    plw = '0;
    for (int i = 0; i < NW; i++) if (ws2 == WW'(i)) plw = plc[i*WP +: WP];
  end
  logic [NW-1:0] kmask;
  assign kmask = k2 ? km2 : '0;
  logic          c0;
  assign c0 = c2;                // every command is direction 0 (above)
  logic [NW-1:0] cbit;
  assign cbit = c0 ? NW'(1) << cw2 : '0;
  // The kill, then the command, then the state.
  logic [NW-1:0] open_k;
  assign open_k = open & ~kmask;
  logic [NW-1:0] open_c;
  assign open_c = open_k | cbit;
  logic [NW-1:0] dead_c;
  assign dead_c = (dead | kmask) & ~cbit;
  logic          hit;
  assign hit = open_c[ws2];
  logic [WP-1:0] pl;
  assign pl = (c0 && cw2 == ws2) ? cpl2 : plw;

  // The beat count (FA-8): bexp the beat due next, of warp gw's state when
  // not 0; a kill whose mask lands on gw now drops its gather first (the
  // model's onKill, before the cycle's take), so bk is the beat due now.
  logic [WBI-1:0] bexp = '0;
  logic [WW-1:0]  gw = '0;
  logic [WBI-1:0] bk;
  assign bk = (k2 && km2[gw]) ? '0 : bexp;
  logic           blast;
  assign blast = bk == WBI'(NRF - 1);

  // The environment, on L's payloads (a cycle on: the same trace).
  always @(posedge clk) if (up && f2) assume (bi2 == bk);                    // beats
  always @(posedge clk) if (up && f2 && bk != '0) assume (ws2 == gw);
  always @(posedge clk) if (up && c0) assume (!open_k[cw2]);              // no_second_open
`ifndef FV_NO_E14B  // the control: without it, eng_div_e14_beat must fail
  always @(posedge clk) if (up && c0 && bk != '0) assume (cw2 != gw);     // e14_beat
`endif
`ifndef FV_NO_E14   // the control: without E14, eng_div_e14 must fail
  always @(posedge clk) if (up && f2) assume (open_c[ws2] || dead_c[ws2]); // e14
`endif

  logic          we_q = 1'b0;   // L+1's last beat's write, for L+2's div_in
  logic [WW-1:0] w_q = '0;
  always_ff @(posedge clk) begin
    if (boot < 3'd4) begin           // as pca_eng's reset leaves its own
      open <= '0;
      dead <= '0;
      bexp <= '0;
    end else begin
      open <= f2 && hit && blast ? open_c & ~(NW'(1) << ws2) : open_c;
      dead <= dead_c;
      bexp <= !f2 ? bk : blast ? '0 : bk + WBI'(1);
    end
    if (f2) gw <= ws2;
    for (int i = 0; i < NW; i++) if (c0 && cw2 == WW'(i)) plc[i*WP +: WP] <= cpl2;
    we_q <= f2 && hit && blast;
    w_q  <= ws2;
  end
  // L+2: the write's warp, unless the kill whose mask lands at L+1 takes it.
  logic din;
  assign din = we_q && !(k2 && km2[w_q]);

  `CCV_ASSERT(credit_bound, fcr == f2)
  `CCV_ASSERT(write_exact, rwe == (f2 && hit))
  `CCV_ASSERT(write_place, !(f2 && hit) || rwa == pl)
  `CCV_ASSERT(div_in_exact, dinv == din && (!din || dinw == w_q))
  `CCV_ASSERT(div_in_hot, !dinv || dinh == (NW'(1) << dinw))
  // write_beat is fvh_beat (a helper: the counter's own invariant).

  // ---- Helpers (fvh_*): proved with every target, by k-induction ---------
  // Each relates a pca_eng flop to the shadow, or holds the row side idle,
  // so that the step closes on any state that satisfies them all: together
  // they are the landing's invariant. run-formal.sh keeps them beside each
  // target (HELP=fvh_), so a proof claims them too.
  // The leads and the reset's stages, the kill's entry flops, and its
  // epoch copies (kei is the epoch less the kill in its entry flop, kme
  // less that one and the kill whose mask lands now).
  `CCV_ASSERT(fvh_leads, dut.div_fl_cp01h == fq && dut.cl_cp01h == cq && dut.kl_cp01h == kq &&
                         dut.kvi_cp01h == kvd && (!kq || dut.kmi_cp01h == kmd) &&
                         !dut.rl_cp01h && dut.rst_cr01h_n &&
                         dut.kei_cp01h == ep - 2'(kvd) && dut.kme_cp02h == ep - 2'(kvd) - 2'(kq))
  // The beat count, and the warp of the beats in flight (div_dinw, the last
  // landing's, is eng_div_beat_warp's; div_cw holds it between landings).
  `CCV_ASSERT(fvh_beat, dut.div_bnh_cp02h == (NRF'(1) << bk))
  `CCV_ASSERT(fvh_gw, bexp == '0 || (dut.div_dinw_cp02h == gw && (f2 || dut.div_cw_cp02h == gw)))
  // L's captures: the kill's mask, the command, the state's warp.
  `CCV_ASSERT(fvh_kill, dut.kmv_cp02h == k2 && (!k2 || dut.kmm_cp02h == km2))
  `CCV_ASSERT(fvh_cmd, dut.cmv_cp02h == c2 && (!c2 || (dut.cmw_cp02h == cw2 && dut.cmp_cp02h == cpl2)))
  `CCV_ASSERT(fvh_cap, dut.div_cs_cp02h == f2 && dut.div_csh_cp02h == f2 &&
                       dut.u_fdcr.g_pulse.pulse_q == f2 &&
                       (!f2 || (dut.div_cw_cp02h == ws2 && dut.div_coh_cp02h == NW'(1) << ws2 &&
                                dut.div_cb_cp02h == bi2)))
  // The tables: div_tv is the open set, dm the dead mask as the kill and
  // the command at L+1 leave it, the two disjoint, and an open warp's place
  // its command's.
  logic tp_ok;
  always @(*) begin
    tp_ok = 1'b1;
    for (int i = 0; i < NW; i++)
      if (open[i]) tp_ok = tp_ok && dut.tp_cp02h[i*WP +: WP] == plc[i*WP +: WP] &&
                           plc[i*WP +: WP] < WP'(NPL);
  end
  `CCV_ASSERT(fvh_tv, dut.div_tv_cp02h == open && (open & dead) == '0)
  `CCV_ASSERT(fvh_dead, dut.dm_cp02h == dead_c)
  `CCV_ASSERT(fvh_tp, tp_ok)
  // The row side idle (no row, no restore, nothing owed back): no slot, no
  // read, no row 16, nothing pends, the tail and the done pick idle, the
  // done credit full (fv_eng.sv's h_held, h_noread and h_map, less div_in's
  // own state, which the landing drives here).
  `CCV_ASSERT(fvh_idle, dut.sv_cp02h == '0 && dut.bz_cp02h == '0 &&
                        dut.qv_cp02h == '0 && !dut.v1_cp02h && !dut.v2_cp02h && !dut.v3_cp02h && !dut.v4_cp02h &&
                        !dut.w16v_cp02h && dut.r16_cp02h == '0 && dut.pd_cp02h == '0 && dut.pdu_cp02h == '0 &&
                        dut.tv_cp02h == '0 && dut.trd_cp02h == '0 && !dut.pkv_cp02h && !dut.dov_q_cp03h &&
                        !dut.dpe_cp02h && dut.dcr_cp02h == dut.dcr_rst_cp02h && !dut.dgs_cp02h)

`ifdef FV_REACH
  // Non-vacuity (run-formal.sh): each must FAIL, its counterexample the
  // witness that the assumptions leave the case reachable.
  `CCV_ASSERT(reach_write, !(f2 && hit))
  `CCV_ASSERT(reach_drop, !(f2 && !hit))
  `CCV_ASSERT(reach_write_with_cmd, !(f2 && c0 && cw2 == ws2))
  `CCV_ASSERT(reach_div_in_killed, !(we_q && k2 && km2[w_q]))
  `CCV_ASSERT(reach_dead_reopened, !(|(dead & cbit) && kmask == '0))
  `CCV_ASSERT(reach_last_write, !(f2 && hit && blast))
  `CCV_ASSERT(reach_kill_mid_state, !(k2 && km2[gw] && bexp != '0))
`endif
endmodule

`undef CCV_CLK
`undef CCV_RST
