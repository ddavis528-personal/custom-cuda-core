//===-- syu_bar_cnt.sv - SYU: entries, check set, slots, C (syu_bar, S18) -===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 126): S3 (kind 7), S4 (the count rule and its
//       split), S5 and S5a (the check set), S14 (P2, P3, P8), S18
//       (syu_bar's split: this is syu_bar_cnt).
// Model: sim/syu/syu_core.cpp: stageX()'s count split, mArrive()'s and
//       mInit()'s entry writes, mExit()'s check set, complete()'s counter
//       and parity, stageC() and drainP8(), applyOp()'s slot copy, check
//       and entry clears.
//
// One instance, under syu_bar's wiring-only parent. It holds the 64
// barrier entries (n, counter, parity) with an n = 0 bit per (slot, id),
// the check set (8 x 16) with a per-slot any bit to front, the slot copy
// (O2's op 1 and op 0), the count split's X-to-M state, the drain's head
// (P8) and C1 and C2. In the model's order within a cycle:
//
// - M (pipe's M register): a default-rule arrive adds its new lanes to the
//   counter, and completes (counter 0, parity flips) as row and pipe find;
//   a count-rule arrive adds p, or completes a phase a cycle (S18's split:
//   X flopped p and rem = p - need; while rem >= n, rem -= n and M holds),
//   the final phase leaving counter = rem; an init sets n (n = 0 sets the
//   id's check bit; else counter >= n completes); an exit, unless it
//   leaves the CTA no live lane, sets the check bit of each id below the
//   slot's count with n = 0 that some context of the slot holds a segment
//   for.
// - C (P3, P8): the test row took last cycle applies if M completes
//   nothing and its check bit is still set (dtok): the bit clears, and a
//   completing test completes the entry. The head moves to the test when
//   the test is free; a new head is the find-first over the check set as
//   it stands (after M and the apply), the test's bit left out. C1 takes
//   the cycle's completion; C2 takes C1 (the slices move waiters at C2).
// - X (fx, front's D/X register, moving to M): the entry, forwarded from
//   M and the apply; mdf (n = 0), the split (p, rem), an init's n and
//   test, an exit's no-live-lane test; mclr, mnxf and xhold for M's next
//   cycle (the kill that acts then applied).
// - O2 (P1, last): op 1 writes the slot copy, clears the slot's check
//   bits and its count entries from base; op 0 clears the slot.
//
// Stage tags (CCV-L23): cnt's state is one stage, cb01h; every input is
// tagged cb00h.
//
// Gates (CG): an entry (n, counter, parity: 21 flops) on an entry lead
// (M's next entry, the test's, O1's op 1 range); the n = 0 bits and the
// check bits by slot (16 each); the slot copy by slot (44); the X-to-M
// state on X's lead (front may load or hold fx: vb, qne, fxv); C1 and C2
// on a completion lead. The leads are cnt's own flops, set a cycle ahead.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK syu_core_clk
`define CCV_RST rst_r01h
module syu_bar_cnt #(
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,       // 5
  localparam int SW = ccv_prov_pkg::CCV_P_W_CTA_SLOT,      // 3
  localparam int NS = 1 << SW,                             // 8 CTA slots
  localparam int IW = ccv_params_pkg::CCV_W_BAR_ID,        // 4
  localparam int NI = 1 << IW,                             // 16 barrier ids
  localparam int EW = ccv_params_pkg::CCV_W_BAR_ENTRY,     // 6
  localparam int NE = ccv_params_pkg::CCV_BARRIER_ENTRIES, // 64
  localparam int BCW = ccv_params_pkg::CCV_L_W_BAR_COUNT,  // 5
  localparam int LM = ccv_params_pkg::CCV_W_LANE_MASK,     // 32
  localparam int CW = 10,                                  // a count (S3 kind 7)
  localparam int PW = 6                                    // a popcount of 32 lanes
) (
  input  logic                 syu_core_clk,
  input  logic                 rst_n,
  // The kill's input: it acts next cycle (front's boundary flop, P4).
  input  logic                 kin_cb00h,
  input  logic [NW-1:0]        kinm_cb00h,
  // front: the D lead (a report lands, or is queued), fx, O1's op and O2's.
  input  logic                 frv_cb00h,       // fr, R's register, is valid (P10: fx's lead)
  input  logic                 fxv_cb00h,
  input  logic [WW-1:0]        fxw_cb00h,
  input  logic [SW-1:0]        fxsl_cb00h,
  input  logic [IW-1:0]        fxid_cb00h,
  input  logic [2:0]           fxkd_cb00h,
  input  logic [LM-1:0]        fxis_cb00h,
  input  logic [LM-1:0]        fxgu_cb00h,
  input  logic [CW-1:0]        fxax_cb00h,      // an init's n (aux's low bits)
  input  logic [EW-1:0]        fxent_cb00h,     // base[slot] + id
  input  logic [PW-1:0]        fxp_cb00h,       // popcount(issue & guard)
  input  logic [NE-1:0]        fxoh_cb00h,      // the entry, one-hot (front's)
  input  logic [1:0]           o1k_cb00h,       // O1 holds an op 0 [0] or an op 1 [1]
  input  logic [SW-1:0]        o1sl_cb00h,
  input  logic [EW-1:0]        o1bs_cb00h,
  input  logic [BCW-1:0]       o1ct_cb00h,
  input  logic                 o2v_cb00h,
  input  logic [3:0]           o2op_cb00h,      // one-hot: [0] free [1] alloc [2] demote [3] restore
  input  logic [SW-1:0]        o2sl_cb00h,
  input  logic [NW-1:0]        o2mk_cb00h,
  input  logic [EW-1:0]        o2bs_cb00h,
  input  logic [BCW-1:0]       o2ct_cb00h,
  // pipe's M register (after the kill).
  input  logic                 mv_cb00h,
  input  logic                 mar_cb00h,       // an arrive
  input  logic                 mex_cb00h,       // an exit
  input  logic                 min_cb00h,       // an init
  input  logic [WW-1:0]        mw_cb00h,
  input  logic [SW-1:0]        msl_cb00h,
  input  logic [IW-1:0]        mid_cb00h,
  input  logic [EW-1:0]        ment_cb00h,
  input  logic [PW-1:0]        mnew_cb00h,      // a default arrive's new lanes (lanes & ~seg_old), counted
  input  logic                 mown_cb00h,      // the arrive's segment covers its context's live lanes
  input  logic                 msnz_cb00h,      //   and is not 0
  input  logic [LM-1:0]        mln_cb00h,       // an exit's lanes
  // row's flops.
  input  logic                 cpo_cb00h,       // cov_pre for M's arrive
  input  logic                 rvo_cb00h,       // rv_other
  input  logic [NW*NI-1:0]     rv_cb00h,        // row-valid, [NI*v + id]
  input  logic [NW*LM-1:0]     live_cb00h,      // live lanes, [LM*v + lane]
  input  logic [NW-1:0]        lnz_cb00h,
  input  logic                 dtc_cb00h,       // the drain's test completes
  // To row (and pipe): M's rule, the slot copy, the drain.
  output logic                 mdf_o_cb01h,     // M's entry is under the default rule (n = 0)
  output logic                 mclr_o_cb01h,    // M completes a count-rule phase or an init
  output logic                 mnxf_o_cb01h,    // M holds its counted arrive for the final phase next
  output logic [PW-1:0]        mrem_o_cb01h,    // a count-rule phase's remainder after it (the final's: lanes left over)
  output logic [NE-1:0]        par_o_cb01h,     // each entry's parity (X's wait.phase reads its own)
  output logic [NS-1:0]        sv_o_cb01h,      // the slot copy: valid
  output logic [NS*NW-1:0]     smk_o_cb01h,     //   contexts
  output logic                 dhv_o_cb01h,     // the drain's head (P8)
  output logic [SW-1:0]        dhsl_o_cb01h,
  output logic [IW-1:0]        dhid_o_cb01h,
  output logic                 dhn0_o_cb01h,    //   its entry's n = 0
  output logic                 dtok_o_cb01h,    // the test's check bit is still set
  // To front.
  output logic [NS-1:0]        chk_o_cb01h,     // a slot's check bits: any set
  output logic                 xhold_o_cb01h,   // M is busy next cycle: fx and O1 hold
  output logic                 mcwa_o_cb01h,    // M holds a count-rule arrive phase (P10: X holds when its warp is M's)
  // To the slices: C1's lead and C2's completion (S14 P2).
  output logic [NW-1:0]        c1hit_o_cb01h,
  output logic [NW-1:0]        c2hit_o_cb01h,
  output logic [IW-1:0]        c2id_o_cb01h,
  output logic                 c2par_o_cb01h,   //   the parity after the flip
  output logic                 c2first_o_cb01h,
  output logic                 c2final_o_cb01h
);

  // The bench's mutants (test/syu/run-rtl.sh), each a behaviour the bench
  // must catch.
`ifdef CCV_MUT_CNT_NOFWD
  localparam bit M_NOFWD = 1'b1;   // X reads its entry without this cycle's M write
`else
  localparam bit M_NOFWD = 1'b0;
`endif
`ifdef CCV_MUT_CNT_NOMORE
  localparam bit M_NOMORE = 1'b1;   // a held count phase never repeats
`else
  localparam bit M_NOMORE = 1'b0;
`endif
`ifdef CCV_MUT_CNT_HEADSELF
  localparam bit M_HEADSELF = 1'b1;   // the head's find-first keeps the test's bit
`else
  localparam bit M_HEADSELF = 1'b0;
`endif
`ifdef CCV_MUT_CNT_EXITLIVE
  localparam bit M_EXITLIVE = 1'b1;   // an exit sets check bits though the CTA has no live lane
`else
  localparam bit M_EXITLIVE = 1'b0;
`endif
`ifdef CCV_MUT_CNT_LEADHOLD
  localparam bit M_LEADHOLD = 1'b1;   // M's entry lead drops while M holds
`else
  localparam bit M_LEADHOLD = 1'b0;
`endif

  localparam logic [2:0] K_ARRIVE = 3'd0, K_EXIT = 3'd3, K_INIT = 3'd7;

  // Log-depth arithmetic (Kogge-Stone): Yosys's own adders and compares
  // ripple, and cnt's X path is need, compare, select (S18's "about 17").
  localparam int AW = CW + 3;   // every count, doubled and summed, fits
  function automatic logic [AW:0] ksadd(input logic [AW-1:0] a, input logic [AW-1:0] b, input logic ci);
    // a + b + ci, with the carry out at [AW].
    logic [AW-1:0] p, g, pp, gg, g2, p2;
    p = a ^ b;
    g = a & b;
    gg = g;
    gg[0] = g[0] | (p[0] & ci);
    pp = p;
    for (int s = 1; s < AW; s = s * 2) begin
      g2 = gg;
      p2 = pp;
      for (int i = s; i < AW; i++) begin
        g2[i] = gg[i] | (pp[i] & gg[i-s]);
        p2[i] = pp[i] & pp[i-s];
      end
      gg = g2;
      pp = p2;
    end
    return {gg[AW-1], p ^ {gg[AW-2:0], ci}};
  endfunction
  // a >= b (unsigned): the carry out of a + ~b + 1.
  function automatic logic kge(input logic [AW-1:0] a, input logic [AW-1:0] b);
    logic [AW:0] t;
    t = ksadd(a, ~b, 1'b1);
    return t[AW];
  endfunction
  // a + b - c, and a + b >= c: a carry-save layer, then one carry chain.
  function automatic logic [AW:0] ksadd3(input logic [AW-1:0] a, input logic [AW-1:0] b, input logic [AW-1:0] c);
    logic [AW-1:0] sm, cy;
    logic          ct;
    logic [AW:0]   t;
    sm = a ^ b ^ ~c;
    cy = {((a[AW-2:0] & b[AW-2:0]) | (a[AW-2:0] & ~c[AW-2:0]) | (b[AW-2:0] & ~c[AW-2:0])), 1'b0};
    ct = (a[AW-1] & b[AW-1]) | (a[AW-1] & ~c[AW-1]) | (b[AW-1] & ~c[AW-1]);
    t  = ksadd(sm, cy, 1'b1);
    return {t[AW] | ct, t[AW-1:0]};
  endfunction
  // a - b - c (a carry-save layer, then one carry chain).
  function automatic logic [AW-1:0] ksub3(input logic [AW-1:0] a, input logic [AW-1:0] b, input logic [AW-1:0] c);
    logic [AW-1:0] sm, cy, nb, nc;
    logic [AW:0]   t;
    nb = ~b;
    nc = ~c;
    sm = a ^ nb ^ nc;
    cy = {((a[AW-2:0] & nb[AW-2:0]) | (a[AW-2:0] & nc[AW-2:0]) | (nb[AW-2:0] & nc[AW-2:0])), 1'b1};
    t  = ksadd(sm, cy, 1'b1);
    return t[AW-1:0];
  endfunction
  // a + b + c - d, and a + b + c >= d (two carry-save layers, then one
  // carry chain; the sum fits AW).
  function automatic logic [AW:0] ksadd4(input logic [AW-1:0] a, input logic [AW-1:0] b, input logic [AW-1:0] c,
                                         input logic [AW-1:0] d);
    logic [AW-1:0] sm, cy;
    sm = a ^ b ^ c;
    cy = {((a[AW-2:0] & b[AW-2:0]) | (a[AW-2:0] & c[AW-2:0]) | (b[AW-2:0] & c[AW-2:0])), 1'b0};
    return ksadd3(sm, cy, d);
  endfunction
  // A need as X compares it with p: exact while 0 < need < 63, else 63,
  // which no p reaches (p <= LM < 63).
  function automatic logic [PW-1:0] sat6(input logic [CW:0] v, input logic ok);
    sat6 = (ok && v[CW:PW] == '0) ? v[PW-1:0] : '1;
  endfunction

  // ---- Reset (RST-1) ----
  logic rst_cb01h_n;
  always_ff @(posedge syu_core_clk) rst_cb01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cb01h_n;

  // ---- The state ----
  logic [NE*CW-1:0] n_q_cb01h, cnt_q_cb01h;    // [CW*e +: CW]
  (* keep *) logic [NE-1:0] par_q_cb01h, par_k_cb01h;   // par_k: par_o's copy (NGD-7)
  // Each entry's need and need2 (n - counter, 2n - counter) as X compares
  // them with p (sat6), kept beside the entry so X's compares start at
  // flops (each write's from M's flops, the apply's from n).
  logic [NE*PW-1:0] ndp_q_cb01h, nd2p_q_cb01h; // [PW*e +: PW]
  logic [NE-1:0]    dty_q_cb01h;               // M or the test may have written it since O2 cleared it
  logic [PW-1:0]    wndp_cb01h, wnd2p_cb01h;    // M's write's
  logic [NS*NI-1:0] z_q_cb01h;                 // n = 0, [NI*slot + id]
  logic [NS*NI-1:0] chk_q_cb01h;               // the check set
  logic [NS-1:0]    sv_q_cb01h;
  logic [NS*NW-1:0] smk_q_cb01h;
  logic [NS*EW-1:0] sbs_q_cb01h;
  logic [NS*BCW-1:0] sct_q_cb01h;
  logic [NS-1:0]    chka_q_cb01h;              // chk_o
  // X's report as M reads it (forwarded at X: S18's split), and M's held
  // phase: p, need = n - counter, need2 = 2n - counter, n, counter, the
  // remainder after the next phase; an init's n; an exit's slot contexts
  // (and without its own) and its candidate ids (below the count, n = 0).
  logic [PW-1:0]    mp_q_cb01h;
  (* keep *) logic [PW-1:0] mrem_q_cb01h, mrem_k_cb01h;   // mrem_k: mrem_o's copy (NGD-7)
  logic [CW-1:0]    mn_q_cb01h, mc_q_cb01h, minn_q_cb01h;
  logic             mph_q_cb01h, mfst_q_cb01h, mnl_q_cb01h, minz_q_cb01h, minn0_q_cb01h;
  // minw: minn's copy for the init's need after its write (wndp's fanout
  // to every entry follows it), so minn's other loads do not slow it.
  (* keep *) logic [CW-1:0] minw_q_cb01h;
  logic [NW-1:0]    msmk_q_cb01h, msmko_q_cb01h;
  logic [NI-1:0]    mpre_q_cb01h;
  logic [NS-1:0]    msoh_q_cb01h, mlow_q_cb01h;  // M's slot one-hot, and the slots below it
  logic [NI-1:0]    mioh_q_cb01h;                // M's id one-hot
  logic             mnxf_q_cb01h;
  // The outputs' registers are copied, one for cnt and one for the output,
  // each (* keep *) (NGD-7).
  (* keep *) logic  mdf_q_cb01h, mclr_q_cb01h, xhold_q_cb01h, mcwa_q_cb01h;
  (* keep *) logic  mdf_k_cb01h, mclr_k_cb01h, xhold_k_cb01h, mcwa_k_cb01h;
  // The drain (P8): the head and its check bit, the test, its entry and bit.
  logic             dhn0_q_cb01h, dhck_q_cb01h, dtv_q_cb01h;
  logic [SW-1:0]    dtsl_q_cb01h;
  logic [IW-1:0]    dtid_q_cb01h;
  (* keep *) logic  dhv_q_cb01h, dtok_q_cb01h;
  (* keep *) logic [SW-1:0] dhsl_q_cb01h;
  (* keep *) logic [IW-1:0] dhid_q_cb01h;
  logic [NS-1:0]    dhso_q_cb01h, dtso_q_cb01h;   // the head's and the test's slot, one-hot (0: none)
  logic [NI-1:0]    dhio_q_cb01h, dtio_q_cb01h;   //   and id
  (* keep *) logic  dhv_k_cb01h, dtok_k_cb01h;                  // the outputs' copies (NGD-7)
  (* keep *) logic [SW-1:0] dhsl_k_cb01h;
  (* keep *) logic [IW-1:0] dhid_k_cb01h;
  // C1 and C2.
  logic             c1v_q_cb01h, c1par_q_cb01h, c1fst_q_cb01h, c1fin_q_cb01h;
  logic [SW-1:0]    c1sl_q_cb01h;
  logic [IW-1:0]    c1id_q_cb01h;
  logic [NW-1:0]    c1hit_q_cb01h, c2hit_q_cb01h;
  logic             c2v_q_cb01h, c2par_q_cb01h, c2fst_q_cb01h, c2fin_q_cb01h;
  logic [IW-1:0]    c2id_q_cb01h;
  // Leads.
  logic             xld_q_cb01h, cl_q_cb01h, dra_q_cb01h;
  logic             mel_q_cb01h, all_q_cb01h, alw_q_cb01h;
  logic [EW-1:0]    mei_q_cb01h, dei_q_cb01h, allo_q_cb01h, alhi_q_cb01h;
  logic             msl_l_q_cb01h, osl_l_q_cb01h;
  logic [SW-1:0]    msli_q_cb01h, osli_q_cb01h;

  // ---- Per entry, from the flops: n = 0 ----
  logic [NE-1:0] ez_cb01h;
  always_comb
    for (int e = 0; e < NE; e++) ez_cb01h[e] = n_q_cb01h[CW*e +: CW] == '0;

  // ---- M ----
  // The default completion (S18): the same as row's and pipe's.
  logic dflt_cb01h, mcomp_cb01h, mda_cb01h, mca_cb01h, mcn0_cb01h, mcph_cb01h, mfin_cb01h;
  logic mnw_cb01h, mic_cb01h, more_cb01h, nmh_cb01h, nxh_cb01h;
  logic [PW-1:0] rema_cb01h, remb_cb01h;
  assign dflt_cb01h  = mv_cb00h && mar_cb00h && mdf_q_cb01h && cpo_cb00h && mown_cb00h &&
                       (rvo_cb00h || msnz_cb00h);
  assign mcomp_cb01h = dflt_cb01h || mclr_q_cb01h;
  assign mda_cb01h   = mv_cb00h && mar_cb00h && mdf_q_cb01h;    // a default-rule arrive
  assign mca_cb01h   = mv_cb00h && mar_cb00h && !mdf_q_cb01h;   // a count-rule arrive
  assign mcn0_cb01h  = mca_cb01h && !mph_q_cb01h;               //   with no phase: counter += p
  assign mcph_cb01h  = mca_cb01h && mph_q_cb01h;                //   a phase this cycle
  assign mnw_cb01h   = mv_cb00h && min_cb00h && minz_q_cb01h;   // an init writes n
  assign mic_cb01h   = mv_cb00h && min_cb00h && mclr_q_cb01h;   //   and completes
  // The phase: the remainder after it (X flopped the first, p - need;
  // then M), another, and the remainder after the next.
  assign rema_cb01h = mrem_q_cb01h;
  // Another phase: X or M flopped it as xhold (the bench's assertion
  // checks it against the remainder).
  assign more_cb01h = xhold_q_cb01h;
  logic morec_cb01h;
  assign morec_cb01h = mn_q_cb01h[CW-1:PW] == '0 && rema_cb01h >= mn_q_cb01h[PW-1:0];
  assign mfin_cb01h = mcph_cb01h && !more_cb01h;
  // (With another phase, n <= 32: its low bits.)
  assign remb_cb01h = PW'(ksadd(AW'(rema_cb01h), ~AW'(mn_q_cb01h[PW-1:0]), 1'b1));
  assign nmh_cb01h  = more_cb01h && kge(AW'(rema_cb01h), AW'({mn_q_cb01h[PW-1:0], 1'b0}));
  assign nxh_cb01h  = nmh_cb01h && !kge(AW'(rema_cb01h), AW'({mn_q_cb01h[PW-1:0], 1'b0}) + AW'(mn_q_cb01h[PW-1:0]));
  // M's new counter for its entry, and whether M writes it.
  logic [CW-1:0] mcd_cb01h, mcn_cb01h;
  logic          mew_cb01h, mpf_cb01h;
  assign mcd_cb01h = dflt_cb01h ? '0 : mc_q_cb01h + CW'(mnew_cb00h);
  assign mcn_cb01h = mda_cb01h ? mcd_cb01h :
                     mcn0_cb01h ? mc_q_cb01h + CW'(mp_q_cb01h) :
                     mcph_cb01h ? (more_cb01h ? '0 : CW'(rema_cb01h)) :
                     mic_cb01h ? '0 : mc_q_cb01h;
  assign mew_cb01h = mv_cb00h && (mar_cb00h || mnw_cb01h);
  assign mpf_cb01h = mcomp_cb01h;                               // the parity flips

  // M's check bits: an n = 0 init sets its id's; an exit sets each id
  // below the count with n = 0 that the slot holds a segment for, unless
  // the CTA has no live lane after it (S5a (c)). X flopped the slot's
  // contexts and the candidates.
  logic [NI-1:0] mset_cb01h, used_cb01h;
  logic          live_cb01h;
  always_comb begin
    for (int i = 0; i < NI; i++) begin
      used_cb01h[i] = 1'b0;
      for (int v = 0; v < NW; v++) used_cb01h[i] = used_cb01h[i] || (rv_cb00h[NI*v + i] && msmk_q_cb01h[v]);
    end
    live_cb01h = (|(lnz_cb00h & msmko_q_cb01h)) || !mnl_q_cb01h || M_EXITLIVE;
    for (int i = 0; i < NI; i++)
      mset_cb01h[i] = (mv_cb00h && mex_cb00h && live_cb01h && mpre_q_cb01h[i] && used_cb01h[i]) ||
                      (mnw_cb01h && minn0_q_cb01h && mioh_q_cb01h[i]);
  end

  // ---- C: the drain's apply (P3, P8) ----
  logic dap_cb01h, dac_cb01h;
  assign dap_cb01h = dtv_q_cb01h && !mcomp_cb01h && dtok_q_cb01h;   // the test applies: its bit clears
  assign dac_cb01h = dap_cb01h && dtc_cb00h;                         //   and completes

  // The check set after M and the apply.
  logic [NS*NI-1:0] chkm_cb01h;
  always_comb
    for (int s = 0; s < NS; s++)
      for (int i = 0; i < NI; i++)
        chkm_cb01h[NI*s + i] = (chk_q_cb01h[NI*s + i] || (msoh_q_cb01h[s] && mset_cb01h[i])) &&
                               !(dap_cb01h && dtso_q_cb01h[s] && dtio_q_cb01h[i]);

  // The test moves on when it applies or is dropped; the head moves to it
  // when it is free; a new head when the head moved or there was none:
  // the lowest (slot, id) of the check set after M and the apply, the
  // test's bit left out. The head and the test are kept one-hot too (slot
  // and id), so the bits a new head never takes (the test's and the
  // head's) need no decode. From the flops (A: per slot the lowest id,
  // then the lowest slot with any) and M's set bits (in M's slot) apart:
  // M's lowest wins when no bit of A lies below it.
  logic          dtf_cb01h, dtld_cb01h, dtv_n_cb01h, dhnew_cb01h;
  logic [SW-1:0] dtsl_n_cb01h;
  logic [IW-1:0] dtid_n_cb01h;
  assign dtf_cb01h    = !dtv_q_cb01h || !mcomp_cb01h;
  assign dtld_cb01h   = dtf_cb01h && dhv_q_cb01h;
  assign dtv_n_cb01h  = dtld_cb01h || (dtv_q_cb01h && mcomp_cb01h);
  assign dtsl_n_cb01h = (dhsl_q_cb01h & {SW{dtld_cb01h}}) | (dtsl_q_cb01h & {SW{!dtld_cb01h}});
  assign dtid_n_cb01h = (dhid_q_cb01h & {IW{dtld_cb01h}}) | (dtid_q_cb01h & {IW{!dtld_cb01h}});
  assign dhnew_cb01h  = !dhv_q_cb01h || dtld_cb01h;

  // A prefix OR: bit k is the OR of x's bits below k (log depth).
  function automatic logic [NI-1:0] pfx16(input logic [NI-1:0] x);
    logic [NI-1:0] y;
    y = {x[NI-2:0], 1'b0};
    for (int s = 1; s < NI; s = s * 2) y = y | (y << s);
    return y;
  endfunction
  function automatic logic [NS-1:0] pfx8(input logic [NS-1:0] x);
    logic [NS-1:0] y;
    y = {x[NS-2:0], 1'b0};
    for (int s = 1; s < NS; s = s * 2) y = y | (y << s);
    return y;
  endfunction
  function automatic logic [IW-1:0] enc16(input logic [NI-1:0] x);
    logic [IW-1:0] y;
    y = '0;
    for (int i = 0; i < NI; i++) y = y | (IW'(i) & {IW{x[i]}});
    return y;
  endfunction
  function automatic logic [SW-1:0] enc8(input logic [NS-1:0] x);
    logic [SW-1:0] y;
    y = '0;
    for (int s = 0; s < NS; s++) y = y | (SW'(s) & {SW{x[s]}});
    return y;
  endfunction

  logic [NS*NI-1:0] ex_cb01h, base_cb01h, pfo_cb01h;
  logic [NS-1:0]    sa_cb01h, fs_cb01h;
  logic [NI-1:0]    ida_cb01h, msx_cb01h, ohm_cb01h, bm_cb01h, pfb_cb01h, exm_cb01h, mce_cb01h;
  logic             anya_cb01h, anym_cb01h, winm_cb01h, bels_cb01h, wexit_cb01h, winit_cb01h;
  logic [IW-1:0]    idae_cb01h, ohe_cb01h;
  logic [NI-1:0]    xs_cb01h, xlo_cb01h;
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      for (int i = 0; i < NI; i++)
        ex_cb01h[NI*s + i] = (dhso_q_cb01h[s] && dhio_q_cb01h[i]) ||
                             (!M_HEADSELF && dtso_q_cb01h[s] && dtio_q_cb01h[i]);
    end
    base_cb01h = chk_q_cb01h & ~ex_cb01h;
    // A: per slot its lowest id, then the lowest slot with any.
    for (int s = 0; s < NS; s++) begin
      pfo_cb01h[NI*s +: NI] = base_cb01h[NI*s +: NI] & ~pfx16(base_cb01h[NI*s +: NI]);
      sa_cb01h[s]           = |base_cb01h[NI*s +: NI];
    end
    fs_cb01h   = sa_cb01h & ~pfx8(sa_cb01h);
    anya_cb01h = |sa_cb01h;
    ida_cb01h  = '0;
    idae_cb01h = '0;
    for (int s = 0; s < NS; s++) begin
      ida_cb01h  = ida_cb01h | (pfo_cb01h[NI*s +: NI] & {NI{fs_cb01h[s]}});
      idae_cb01h = idae_cb01h | (enc16(pfo_cb01h[NI*s +: NI]) & {IW{fs_cb01h[s]}});   // each slot's encoded first
    end
    // M's bits, less the test's and the head's; the base in M's slot and
    // the slots below it.
    // (M's slot and id one-hot are X's, flopped: from cnt's flops alone.)
    exm_cb01h = (dhio_q_cb01h & {NI{|(dhso_q_cb01h & msoh_q_cb01h)}}) |
                (dtio_q_cb01h & {NI{!M_HEADSELF && (|(dtso_q_cb01h & msoh_q_cb01h))}});
    bm_cb01h  = '0;
    for (int s = 0; s < NS; s++) bm_cb01h = bm_cb01h | (base_cb01h[NI*s +: NI] & {NI{msoh_q_cb01h[s]}});
    pfb_cb01h  = pfx16(bm_cb01h);
    bels_cb01h = |(sa_cb01h & mlow_q_cb01h);
    msx_cb01h  = mset_cb01h & ~exm_cb01h;
    // Its lowest, when M wins (winm): an exit's from its candidates (the
    // kind and live last), an init's its id.
    xs_cb01h   = mpre_q_cb01h & used_cb01h & ~exm_cb01h;
    xlo_cb01h  = xs_cb01h & ~pfx16(xs_cb01h);
    ohm_cb01h  = mex_cb00h ? xlo_cb01h : mioh_q_cb01h;
    ohe_cb01h  = mex_cb00h ? enc16(xlo_cb01h) : enc16(mioh_q_cb01h);
    anym_cb01h = |msx_cb01h;
    // M wins: one of its bits lies below every bit of A in its slot, and no
    // slot below has any. Split by kind, the flops' part first (mset's
    // terms, written apart so the inputs' part comes last).
    mce_cb01h   = ~exm_cb01h & ~pfb_cb01h;
    wexit_cb01h = mv_cb00h && mex_cb00h && live_cb01h && (|(mpre_q_cb01h & mce_cb01h & used_cb01h));
    winit_cb01h = mnw_cb01h && minn0_q_cb01h && (|(mioh_q_cb01h & mce_cb01h));
    winm_cb01h  = !bels_cb01h && (wexit_cb01h || winit_cb01h);
  end

  // ---- O2: the slot copy, its check bits and its count entries ----
  logic o2a_cb00h, o2f_cb00h;
  logic [NS-1:0] os_cb00h;                     // O2's op 0 or 1 is the slot's
  assign o2a_cb00h = o2v_cb00h && o2op_cb00h[1];
  assign o2f_cb00h = o2v_cb00h && o2op_cb00h[0];
  always_comb
    for (int s = 0; s < NS; s++) os_cb00h[s] = (o2a_cb00h || o2f_cb00h) && o2sl_cb00h == SW'(s);
  logic [NE-1:0] aclr_cb00h;                   // the op 1's entries: base .. base + count - 1
  always_comb
    for (int e = 0; e < NE; e++)
      aclr_cb00h[e] = o2a_cb00h && (EW'(EW'(e) - o2bs_cb00h) < EW'(o2ct_cb00h)) &&
                      (EW'(EW'(e) - o2bs_cb00h) < EW'(NI));

  // ---- Next state ----
  // The entries: M, then the apply, then O2's clear.
  logic [NE*CW-1:0] n_n_cb01h, cnt_n_cb01h;
  logic [NE-1:0]    par_n_cb01h;
  logic [NE*PW-1:0] ndp_n_cb01h, nd2p_n_cb01h;
  logic [NE-1:0]    dty_n_cb01h;
  always_comb
    for (int e = 0; e < NE; e++) begin
      logic me, de;
      me = ment_cb00h == EW'(e);
      de = dac_cb01h && dei_q_cb01h == EW'(e);
      n_n_cb01h[CW*e +: CW]   = ((me && mnw_cb01h) ? minn_q_cb01h : n_q_cb01h[CW*e +: CW]) &
                                {CW{!aclr_cb00h[e]}};
      cnt_n_cb01h[CW*e +: CW] = ((me && mew_cb01h) ? mcn_cb01h : de ? '0 : cnt_q_cb01h[CW*e +: CW]) &
                                {CW{!aclr_cb00h[e]}};
      par_n_cb01h[e]          = (par_q_cb01h[e] ^ ((me && mpf_cb01h) || de)) && !aclr_cb00h[e];
      dty_n_cb01h[e]          = (dty_q_cb01h[e] || (mv_cb00h && me) || de) && !aclr_cb00h[e];
      ndp_n_cb01h[PW*e +: PW]  = ((me && mew_cb01h) ? wndp_cb01h :
                                  de ? sat6((CW+1)'(n_q_cb01h[CW*e +: CW]), n_q_cb01h[CW*e +: CW] != '0) :
                                  ndp_q_cb01h[PW*e +: PW]) | {PW{aclr_cb00h[e]}};
      nd2p_n_cb01h[PW*e +: PW] = ((me && mew_cb01h) ? wnd2p_cb01h :
                                  de ? sat6({n_q_cb01h[CW*e +: CW], 1'b0}, n_q_cb01h[CW*e +: CW] != '0) :
                                  nd2p_q_cb01h[PW*e +: PW]) | {PW{aclr_cb00h[e]}};
    end
  // n = 0, the check set, the slot copy: M and the apply, then O2.
  logic [NS*NI-1:0] z_n_cb01h, chk_n_cb01h;
  logic [NS-1:0]    sv_n_cb01h;
  logic [NS*NW-1:0] smk_n_cb01h;
  logic [NS*EW-1:0] sbs_n_cb01h;
  logic [NS*BCW-1:0] sct_n_cb01h;
  logic [NS-1:0]    chka_n_cb01h;
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      logic oa;
      oa = o2a_cb00h && o2sl_cb00h == SW'(s);
      for (int i = 0; i < NI; i++)
        z_n_cb01h[NI*s + i] = oa || ((mnw_cb01h && msoh_q_cb01h[s] && mioh_q_cb01h[i]) ?
                                     minn0_q_cb01h : z_q_cb01h[NI*s + i]);
      chk_n_cb01h[NI*s +: NI]   = chkm_cb01h[NI*s +: NI] & {NI{!os_cb00h[s]}};
      sv_n_cb01h[s]             = oa || (sv_q_cb01h[s] && !os_cb00h[s]);
      smk_n_cb01h[NW*s +: NW]   = (o2mk_cb00h & {NW{oa}}) | (smk_q_cb01h[NW*s +: NW] & {NW{!os_cb00h[s]}});
      sbs_n_cb01h[EW*s +: EW]   = (o2bs_cb00h & {EW{oa}}) | (sbs_q_cb01h[EW*s +: EW] & {EW{!os_cb00h[s]}});
      sct_n_cb01h[BCW*s +: BCW] = (o2ct_cb00h & {BCW{oa}}) | (sct_q_cb01h[BCW*s +: BCW] & {BCW{!os_cb00h[s]}});
    end
    for (int s = 0; s < NS; s++) chka_n_cb01h[s] = |chk_n_cb01h[NI*s +: NI];
  end
  // The drain's next head, test bit and head bit (each check bit after M,
  // the apply and O2; a new head's is set until O2's op clears its slot).
  logic          dhv_n_cb01h, dhn0_n_cb01h, dhck_n_cb01h, dtok_n_cb01h, dhaf_cb01h, dtaf_cb01h, nwaf_cb01h;
  logic          za_cb01h, zh_cb01h;
  logic [SW-1:0] dhsl_n_cb01h;
  logic [IW-1:0] dhid_n_cb01h;
  logic [NS-1:0] dhso_n_cb01h, dtso_n_cb01h;
  logic [NI-1:0] dhio_n_cb01h, dtio_n_cb01h;
  // n = 0 at A's head and at the head: the flops' bit, unless M's init
  // writes it or O2's op 1 sets the slot's (z's next state, written apart
  // so O2 and M come last).
  logic zhq_cb01h;
  logic [NS-1:0] oas_cb00h, zsq_cb01h, zsm_cb01h, zs_cb01h;
  always_comb begin
    zhq_cb01h = 1'b0;
    for (int s = 0; s < NS; s++) begin
      // Per slot, its lowest base bit's n = 0, M's init and O2 applied;
      // then the slot select (fs) last.
      zsq_cb01h[s] = |(pfo_cb01h[NI*s +: NI] & z_q_cb01h[NI*s +: NI]);
      zsm_cb01h[s] = msoh_q_cb01h[s] && (|(pfo_cb01h[NI*s +: NI] & mioh_q_cb01h));
      oas_cb00h[s] = o2a_cb00h && o2sl_cb00h == SW'(s);
      zs_cb01h[s]  = oas_cb00h[s] || ((mnw_cb01h && zsm_cb01h[s]) ? minn0_q_cb01h : zsq_cb01h[s]);
      zhq_cb01h = zhq_cb01h || (dhso_q_cb01h[s] && (|(dhio_q_cb01h & z_q_cb01h[NI*s +: NI])));
    end
    za_cb01h = |(fs_cb01h & zs_cb01h);
    zh_cb01h = (|(dhso_q_cb01h & oas_cb00h)) ||
               ((mnw_cb01h && (|(dhso_q_cb01h & msoh_q_cb01h)) && (|(dhio_q_cb01h & mioh_q_cb01h))) ?
                minn0_q_cb01h : zhq_cb01h);
  end
  assign dhaf_cb01h   = (dhck_q_cb01h || ((|(msoh_q_cb01h & dhso_q_cb01h)) && (|(mset_cb01h & dhio_q_cb01h)))) &&
                        !(|(os_cb00h & dhso_q_cb01h));
  assign dtaf_cb01h   = (dtok_q_cb01h || ((|(msoh_q_cb01h & dtso_q_cb01h)) && (|(mset_cb01h & dtio_q_cb01h)))) &&
                        !(|(os_cb00h & dtso_q_cb01h));
  assign nwaf_cb01h   = winm_cb01h ? !(|(msoh_q_cb01h & os_cb00h)) : !(|(fs_cb01h & os_cb00h));
  assign dhv_n_cb01h  = dhnew_cb01h ? (anya_cb01h || anym_cb01h) : 1'b1;
  assign dhso_n_cb01h = (dhso_q_cb01h & {NS{!dhnew_cb01h}}) | (msoh_q_cb01h & {NS{dhnew_cb01h && winm_cb01h}}) |
                        (fs_cb01h & {NS{dhnew_cb01h && !winm_cb01h}});
  assign dhio_n_cb01h = (dhio_q_cb01h & {NI{!dhnew_cb01h}}) | (ohm_cb01h & {NI{dhnew_cb01h && winm_cb01h}}) |
                        (ida_cb01h & {NI{dhnew_cb01h && !winm_cb01h}});
  assign dhsl_n_cb01h = !dhnew_cb01h ? dhsl_q_cb01h : winm_cb01h ? msl_cb00h : enc8(fs_cb01h);
  assign dhid_n_cb01h = (dhid_q_cb01h & {IW{!dhnew_cb01h}}) | (ohe_cb01h & {IW{dhnew_cb01h && winm_cb01h}}) |
                        (idae_cb01h & {IW{dhnew_cb01h && !winm_cb01h}});
  assign dhn0_n_cb01h = !dhnew_cb01h ? zh_cb01h : (winm_cb01h || za_cb01h);
  assign dhck_n_cb01h = dhnew_cb01h ? nwaf_cb01h : dhaf_cb01h;
  assign dtok_n_cb01h = dtld_cb01h ? dhaf_cb01h : dtaf_cb01h;
  assign dtso_n_cb01h = dtld_cb01h ? dhso_q_cb01h : dtso_q_cb01h & {NS{mcomp_cb01h}};
  assign dtio_n_cb01h = dtld_cb01h ? dhio_q_cb01h : dtio_q_cb01h & {NI{mcomp_cb01h}};

  // C1 takes the cycle's completion: M's, else the apply's.
  logic          c1v_n_cb01h, c1par_n_cb01h, c1fst_n_cb01h, c1fin_n_cb01h;
  logic [SW-1:0] c1sl_n_cb01h;
  logic [IW-1:0] c1id_n_cb01h;
  always_comb begin
    c1v_n_cb01h   = mcomp_cb01h || dac_cb01h;
    c1sl_n_cb01h  = mcomp_cb01h ? msl_cb00h : dtsl_q_cb01h;
    c1id_n_cb01h  = mcomp_cb01h ? mid_cb00h : dtid_q_cb01h;
    c1par_n_cb01h = mcomp_cb01h ? !par_q_cb01h[ment_cb00h] : !par_q_cb01h[dei_q_cb01h];
    c1fst_n_cb01h = !mcph_cb01h || mfst_q_cb01h;
    c1fin_n_cb01h = !mcph_cb01h || !more_cb01h;
  end

  // ---- X: the report moving to M (or M held for its next phase) ----
  // Its entry (one-hot), read from the flops' per-entry values, or M's
  // write to the same entry this cycle (forwarded from M's own flops; the
  // apply never touches X's slot: D's check hold, P7).
  logic [NE-1:0] xoh_cb00h;
  logic [CW-1:0] xns_cb01h, xcs_cb01h;
  logic          xzs_cb01h, xphs_cb01h, xmos_cb01h, xges_cb01h;
  logic [PW-1:0] xrems_cb01h, xndp_cb01h, xnd2p_cb01h;
  always_comb begin
    xoh_cb00h = fxoh_cb00h;
    xns_cb01h = '0; xcs_cb01h = '0;
    xzs_cb01h = 1'b0; xndp_cb01h = '0; xnd2p_cb01h = '0;
    for (int e = 0; e < NE; e++) begin
      xns_cb01h   = xns_cb01h   | (n_q_cb01h[CW*e +: CW] & {CW{xoh_cb00h[e]}});
      xcs_cb01h   = xcs_cb01h   | (cnt_q_cb01h[CW*e +: CW] & {CW{xoh_cb00h[e]}});
      xzs_cb01h   = xzs_cb01h   || (ez_cb01h[e] && xoh_cb00h[e]);
      xnd2p_cb01h = xnd2p_cb01h | (nd2p_q_cb01h[PW*e +: PW] & {PW{xoh_cb00h[e]}});
      xndp_cb01h  = xndp_cb01h  | (ndp_q_cb01h[PW*e +: PW] & {PW{xoh_cb00h[e]}});
    end
  end
  // M's write as X sees it: a default arrive (counter only: X's n = 0), a
  // count arrive with no phase (counter += p), its final phase (counter =
  // the remainder), an init (n, and counter 0 if it completes).
  logic          fwd_cb01h, fz_cb01h, fph_cb01h, fmo_cb01h, fge_cb01h;
  logic [CW-1:0] fn_cb01h, fc_cb01h, fic_cb01h;
  always_comb begin
    logic [CW-1:0] k0, k1, k2;
    logic [CW:0]   k02, k12, k22;
    logic          g0, g2;
    logic [PW-1:0] s0, s1, s2, s3, s02, s12, s22, s32;
    fwd_cb01h = mv_cb00h && ment_cb00h == fxent_cb00h && !M_NOFWD &&
                (mda_cb01h || mcn0_cb01h || mfin_cb01h || mnw_cb01h);
    fic_cb01h = mc_q_cb01h & {CW{!mclr_q_cb01h}};   // an init's counter after it
    fz_cb01h  = mda_cb01h || (mnw_cb01h && minn0_q_cb01h);
    fn_cb01h  = (minn_q_cb01h & {CW{mnw_cb01h}}) | (mn_q_cb01h & {CW{!mnw_cb01h}});
    fc_cb01h  = (mcd_cb01h & {CW{mda_cb01h}}) | ((mc_q_cb01h + CW'(mp_q_cb01h)) & {CW{mcn0_cb01h}}) |
                (CW'(rema_cb01h) & {CW{mfin_cb01h}}) |
                (fic_cb01h & {CW{!mda_cb01h && !mcn0_cb01h && !mfin_cb01h}});
    // Per kind, from M's flops: need and need2 after the write, and
    // whether counter < n (g); then the kind's AND-OR (the kinds are
    // M's inputs: last).
    // (M's need, n - counter, from its n and counter flops.)
    k0  = CW'(ksub3(AW'(mn_q_cb01h), AW'(mc_q_cb01h), AW'(mp_q_cb01h)));
    k02 = (CW+1)'(ksub3(AW'({mn_q_cb01h, 1'b0}), AW'(mc_q_cb01h), AW'(mp_q_cb01h)));
    g0  = !ksadd3(AW'(mc_q_cb01h), AW'(mp_q_cb01h), AW'(mn_q_cb01h))[AW];
    k1  = CW'(ksadd(AW'(mn_q_cb01h), ~AW'(rema_cb01h), 1'b1));
    k12 = (CW+1)'(ksadd(AW'({mn_q_cb01h, 1'b0}), ~AW'(rema_cb01h), 1'b1));
    // (An init's counter after it, fic: 0 if it completes, mclr, which
    // selects last.)
    k2  = mclr_q_cb01h ? minn_q_cb01h : CW'(ksadd(AW'(minn_q_cb01h), ~AW'(mc_q_cb01h), 1'b1));
    k22 = mclr_q_cb01h ? {minn_q_cb01h, 1'b0} : (CW+1)'(ksadd(AW'({minn_q_cb01h, 1'b0}), ~AW'(mc_q_cb01h), 1'b1));
    g2  = mclr_q_cb01h ? minn_q_cb01h != '0 : !kge(AW'(mc_q_cb01h), AW'(minn_q_cb01h));
    s0  = sat6((CW+1)'(k0), g0);  s02 = sat6(k02, g0);
    s1  = sat6((CW+1)'(k1), 1'b1); s12 = sat6(k12, 1'b1);
    s2  = mclr_q_cb01h ? sat6((CW+1)'(minw_q_cb01h), minw_q_cb01h != '0) :
                         sat6((CW+1)'(CW'(ksadd(AW'(minw_q_cb01h), ~AW'(mc_q_cb01h), 1'b1))),
                              !kge(AW'(mc_q_cb01h), AW'(minw_q_cb01h)));
    s22 = mclr_q_cb01h ? sat6({minw_q_cb01h, 1'b0}, minw_q_cb01h != '0) :
                         sat6((CW+1)'(ksadd(AW'({minw_q_cb01h, 1'b0}), ~AW'(mc_q_cb01h), 1'b1)),
                              !kge(AW'(mc_q_cb01h), AW'(minw_q_cb01h)));
    s3  = sat6((CW+1)'(mn_q_cb01h), mn_q_cb01h != '0); s32 = sat6({mn_q_cb01h, 1'b0}, mn_q_cb01h != '0);
    // A phase: 0 < need <= p, as counter < n and counter + p >= n; another:
    // counter + p >= 2n (one carry chain each).
    fph_cb01h = (mcn0_cb01h && g0 && ksadd4(AW'(mc_q_cb01h), AW'(mp_q_cb01h), AW'(fxp_cb00h), AW'(mn_q_cb01h))[AW]) ||
                (mfin_cb01h && ksadd3(AW'(rema_cb01h), AW'(fxp_cb00h), AW'(mn_q_cb01h))[AW]) ||
                (mnw_cb01h && (mclr_q_cb01h ? minn_q_cb01h != '0 && kge(AW'(fxp_cb00h), AW'(minn_q_cb01h)) :
                               !kge(AW'(mc_q_cb01h), AW'(minn_q_cb01h)) &&
                               ksadd3(AW'(mc_q_cb01h), AW'(fxp_cb00h), AW'(minn_q_cb01h))[AW]));
    fmo_cb01h = (mcn0_cb01h && g0 && ksadd4(AW'(mc_q_cb01h), AW'(mp_q_cb01h), AW'(fxp_cb00h), AW'({mn_q_cb01h, 1'b0}))[AW]) ||
                (mfin_cb01h && ksadd3(AW'(rema_cb01h), AW'(fxp_cb00h), AW'({mn_q_cb01h, 1'b0}))[AW]) ||
                (mnw_cb01h && (mclr_q_cb01h ? minn_q_cb01h != '0 && kge(AW'(fxp_cb00h), AW'({minn_q_cb01h, 1'b0})) :
                               !kge(AW'(mc_q_cb01h), AW'(minn_q_cb01h)) &&
                               ksadd3(AW'(mc_q_cb01h), AW'(fxp_cb00h), AW'({minn_q_cb01h, 1'b0}))[AW]));
    fge_cb01h = (mda_cb01h && (dflt_cb01h ? fxax_cb00h == '0 :
                               ksadd3(AW'(mc_q_cb01h), AW'(mnew_cb00h), AW'(fxax_cb00h))[AW])) ||
                (mcn0_cb01h && ksadd3(AW'(mc_q_cb01h), AW'(mp_q_cb01h), AW'(fxax_cb00h))[AW]) ||
                (mfin_cb01h && kge(AW'(mrem_q_cb01h), AW'(fxax_cb00h))) ||
                (mnw_cb01h && (mclr_q_cb01h ? fxax_cb00h == '0 : kge(AW'(mc_q_cb01h), AW'(fxax_cb00h))));
    // M's write's need and need2 as kept (63 for a default arrive's, n = 0;
    // n after a phase that leaves more, counter 0).
    wndp_cb01h  = (s0 & {PW{mcn0_cb01h}}) | (s1 & {PW{mfin_cb01h}}) | (s2 & {PW{mnw_cb01h}}) |
                  (s3 & {PW{mcph_cb01h && more_cb01h}}) |
                  {PW{!mcn0_cb01h && !mfin_cb01h && !mnw_cb01h && !(mcph_cb01h && more_cb01h)}};
    wnd2p_cb01h = (s02 & {PW{mcn0_cb01h}}) | (s12 & {PW{mfin_cb01h}}) | (s22 & {PW{mnw_cb01h}}) |
                  (s32 & {PW{mcph_cb01h && more_cb01h}}) |
                  {PW{!mcn0_cb01h && !mfin_cb01h && !mnw_cb01h && !(mcph_cb01h && more_cb01h)}};
  end
  // X's first remainder, p - need (6 bits: kept only when a phase), from
  // M's forward (p less what M leaves needed) or the entry.
  logic [PW-1:0] fr0_cb01h, fr1_cb01h, fr2_cb01h, xrem_cb01h;
  assign fr0_cb01h  = PW'(ksadd4(AW'(fxp_cb00h), AW'(mp_q_cb01h), AW'(mc_q_cb01h[PW-1:0]), AW'(mn_q_cb01h[PW-1:0])));
  assign fr1_cb01h  = PW'(ksadd3(AW'(fxp_cb00h), AW'(mrem_q_cb01h), AW'(mn_q_cb01h[PW-1:0])));
  assign fr2_cb01h  = mclr_q_cb01h ? PW'(ksadd(AW'(fxp_cb00h), ~AW'(minn_q_cb01h[PW-1:0]), 1'b1)) :
                                     PW'(ksadd3(AW'(fxp_cb00h), AW'(mc_q_cb01h[PW-1:0]), AW'(minn_q_cb01h[PW-1:0])));
  // The entry's compares, after the select (the entry comes one-hot):
  // p - need, a phase (need <= p), another (need2 <= p), counter >= aux.
  assign xrems_cb01h = PW'(ksadd(AW'(fxp_cb00h), ~AW'(xndp_cb01h), 1'b1));
  assign xphs_cb01h  = kge(AW'(fxp_cb00h), AW'(xndp_cb01h));
  assign xmos_cb01h  = kge(AW'(fxp_cb00h), AW'(xnd2p_cb01h));
  assign xges_cb01h  = kge(AW'(xcs_cb01h), AW'(fxax_cb00h));
  assign xrem_cb01h = (fr0_cb01h & {PW{fwd_cb01h && mcn0_cb01h}}) |
                      (fr1_cb01h & {PW{fwd_cb01h && mfin_cb01h}}) |
                      (fr2_cb01h & {PW{fwd_cb01h && !mcn0_cb01h && !mfin_cb01h}}) |
                      (xrems_cb01h & {PW{!fwd_cb01h}});
  // X's report, its entry forwarded.
  logic [CW-1:0] xn_cb01h, xc_cb01h;
  logic          xz_cb01h, xph_cb01h, xmo_cb01h, xge_cb01h;
  assign xn_cb01h   = (fn_cb01h & {CW{fwd_cb01h}}) | (xns_cb01h & {CW{!fwd_cb01h}});
  assign xc_cb01h   = (fc_cb01h & {CW{fwd_cb01h}}) | (xcs_cb01h & {CW{!fwd_cb01h}});
  assign xz_cb01h   = fwd_cb01h ? fz_cb01h : xzs_cb01h;
  assign xph_cb01h  = fwd_cb01h ? fph_cb01h : xphs_cb01h;
  assign xmo_cb01h  = fwd_cb01h ? fmo_cb01h : xmos_cb01h;
  assign xge_cb01h  = fwd_cb01h ? fge_cb01h : xges_cb01h;
  // The kind, an exit's lanes leaving its context no live lane (M's exit
  // of the same context this cycle forwarded), an init that applies
  // (xinz, with M's copy minz: every init, whatever its masks; SI-12).
  logic [LM-1:0] xln_cb00h, xlive_cb00h;
  logic          xar_cb00h, xex_cb00h, xin_cb00h, xnl_cb00h, xinz_cb00h, xic_cb01h;
  always_comb begin
    xar_cb00h = fxv_cb00h && fxkd_cb00h == K_ARRIVE;
    xex_cb00h = fxv_cb00h && fxkd_cb00h == K_EXIT;
    xin_cb00h = fxv_cb00h && fxkd_cb00h == K_INIT;
    xln_cb00h = fxis_cb00h & fxgu_cb00h;
    xlive_cb00h = '0;
    for (int v = 0; v < NW; v++)
      xlive_cb00h = xlive_cb00h | (live_cb00h[LM*v +: LM] & {LM{fxw_cb00h == WW'(v)}});
    xlive_cb00h = xlive_cb00h & ~(mln_cb00h & {LM{mv_cb00h && mex_cb00h && mw_cb00h == fxw_cb00h}});
    xnl_cb00h  = !(|(xlive_cb00h & ~xln_cb00h));
    xinz_cb00h = xin_cb00h;   // an init that applies: every init (its masks are don't-care)
  end
  assign xic_cb01h = xinz_cb00h && fxax_cb00h != '0 && xge_cb01h;
  // An exit's slot (the slot copy after this cycle's op) and candidates.
  logic [NW-1:0] xsmk_cb01h;
  logic [NI-1:0] xpre_cb01h;
  logic [NW-1:0] xwoh_cb00h;
  logic [NS-1:0] xsoh_cb00h, xslw_cb00h;
  logic [NW-1:0] xsmq_cb01h;
  logic [NI-1:0] xioh_cb00h;
  always_comb begin
    // (X's slot's contexts: smk's row selected first, then O2's write to
    // it, so smk_q's own path stays short (NGD-7: it drives smk_o).)
    xsmq_cb01h = '0;
    xpre_cb01h = '0;
    for (int s = 0; s < NS; s++)
      xsmq_cb01h = xsmq_cb01h | (smk_q_cb01h[NW*s +: NW] & {NW{fxsl_cb00h == SW'(s)}});
    xsmk_cb01h = (xsmq_cb01h & {NW{!os_cb00h[fxsl_cb00h]}}) |
                 (o2mk_cb00h & {NW{o2a_cb00h && o2sl_cb00h == fxsl_cb00h}});
    for (int s = 0; s < NS; s++) begin
      for (int i = 0; i < NI; i++)
        xpre_cb01h[i] = xpre_cb01h[i] || (fxsl_cb00h == SW'(s) && BCW'(i) < sct_n_cb01h[BCW*s +: BCW] &&
                                          z_n_cb01h[NI*s + i]);
    end
    for (int v = 0; v < NW; v++) xwoh_cb00h[v] = fxw_cb00h == WW'(v);
    for (int s = 0; s < NS; s++) begin
      xsoh_cb00h[s] = fxsl_cb00h == SW'(s);
      xslw_cb00h[s] = SW'(s) < fxsl_cb00h;
    end
    for (int i = 0; i < NI; i++) xioh_cb00h[i] = fxid_cb00h == IW'(i);
  end
  // M's next cycle: held for its next phase (xhold), or X's report.
  logic          hold_cb01h, nv_cb01h, nkill_cb01h, nmore_cb01h, nnxf_cb01h, xtwo_cb01h;
  logic [WW-1:0] nw_cb01h;
  // Each written as AND-OR with the entry's late compare last: the held
  // report's term (gh), X's (gx), and X's compare from the entry (!fwd)
  // or from M's forward.
  // xmcw (P10): X holds behind M's count-rule arrive phase to its warp's
  // row, and M takes nothing next cycle.
  logic gh_cb01h, gx_cb01h, gxa_cb01h, gxi_cb01h, xmcw_cb01h;
  always_comb begin
    hold_cb01h  = xhold_q_cb01h;              // M holds this cycle's report (the kill applied)
    xmcw_cb01h  = mcwa_q_cb01h && mw_cb00h == fxw_cb00h;
    nv_cb01h    = hold_cb01h ? mv_cb00h : fxv_cb00h && !xmcw_cb01h;
    nw_cb01h    = hold_cb01h ? mw_cb00h : fxw_cb00h;
    nkill_cb01h = kin_cb00h && kinm_cb00h[nw_cb01h];
    gh_cb01h    = hold_cb01h && mv_cb00h && !(kin_cb00h && kinm_cb00h[mw_cb00h]);
    gx_cb01h    = !hold_cb01h && fxv_cb00h && !xmcw_cb01h && !(kin_cb00h && kinm_cb00h[fxw_cb00h]);
    gxa_cb01h   = gx_cb01h && xar_cb00h;
    gxi_cb01h   = gx_cb01h && xin_cb00h && xinz_cb00h && fxax_cb00h != '0;
    xtwo_cb01h  = xar_cb00h && xph_cb01h && xmo_cb01h;   // X's arrive takes two phases or more (mo: a phase too)
  end
  // X's compares: the entry's (!fwd) or M's forward; the kind, X's kill
  // and hold last.
  logic xiz_cb00h;
  assign xiz_cb00h = xin_cb00h && xinz_cb00h && fxax_cb00h != '0;
  always_comb begin
    nmore_cb01h = !M_NOMORE && ((gh_cb01h && nmh_cb01h) ||
                                (gx_cb01h && xar_cb00h && ((!fwd_cb01h && xmos_cb01h) || (fwd_cb01h && fmo_cb01h))));
    // The final phase next: held, exact; from X, any second phase (row's
    // lead, kept wide by a cycle when there are three or more).
    nnxf_cb01h  = (gh_cb01h && nxh_cb01h) ||
                  (gx_cb01h && xar_cb00h && ((!fwd_cb01h && xmos_cb01h) || (fwd_cb01h && fmo_cb01h)));
  end
  logic mdf_n_cb01h, mclr_n_cb01h, mph_n_cb01h;
  assign mdf_n_cb01h  = hold_cb01h ? mdf_q_cb01h : xz_cb01h;
  assign mclr_n_cb01h = gh_cb01h ||
                        (gx_cb01h && ((xar_cb00h && ((!fwd_cb01h && xphs_cb01h) || (fwd_cb01h && fph_cb01h))) ||
                                      (xiz_cb00h && ((!fwd_cb01h && xges_cb01h) || (fwd_cb01h && fge_cb01h)))));
  assign mph_n_cb01h  = hold_cb01h || (!fwd_cb01h && xphs_cb01h) || (fwd_cb01h && fph_cb01h);
  // mcwa: M's next is a count-rule arrive phase (a held report is one).
  logic mcwa_n_cb01h;
  assign mcwa_n_cb01h = mclr_n_cb01h && (hold_cb01h || xar_cb00h);
  logic mclr_r_cb01h;   // the same, as the rule reads (the assertion's)
  assign mclr_r_cb01h = nv_cb01h && !nkill_cb01h &&
                        (hold_cb01h || (xar_cb00h && xph_cb01h) || (xin_cb00h && xic_cb01h));

  // ---- The leads: what may be written next cycle ----
  logic          mel_n_cb01h, all_n_cb00h, alw_n_cb00h, cl_n_cb01h, dra_n_cb01h;
  logic [EW-1:0] mei_n_cb01h, alhi_n_cb00h;
  logic          msl_l_n_cb01h, osl_l_n_cb00h;
  logic [SW-1:0] msli_n_cb00h;
  always_comb begin
    // M's entry and slot next cycle (an arrive, an init or an exit).
    mel_n_cb01h  = hold_cb01h ? mv_cb00h && !M_LEADHOLD : (xar_cb00h || (xin_cb00h && xinz_cb00h));
    mei_n_cb01h  = hold_cb01h ? ment_cb00h : fxent_cb00h;
    msl_l_n_cb01h = hold_cb01h ? 1'b0 : ((xin_cb00h && xinz_cb00h) || xex_cb00h);
    msli_n_cb00h = fxsl_cb00h;
    // O1's op 1: its count entries (base .. base + count - 1, at most 16),
    // and its slot; op 0 too.
    all_n_cb00h  = o1k_cb00h[1] && o1ct_cb00h != '0 && !hold_cb01h;
    alhi_n_cb00h = o1bs_cb00h + EW'(((o1ct_cb00h > BCW'(NI)) ? BCW'(NI) : o1ct_cb00h) - BCW'(1));
    alw_n_cb00h  = alhi_n_cb00h < o1bs_cb00h;
    osl_l_n_cb00h = (|o1k_cb00h) && !hold_cb01h;
    // C1 and C2: M or the test may complete next cycle.
    cl_n_cb01h   = (mel_n_cb01h && mdf_n_cb01h) || dtv_n_cb01h;
    // The drain may move next cycle: a check bit, a head or a test, or an
    // exit or init moving to M.
    dra_n_cb01h  = (|chka_n_cb01h) || dhv_n_cb01h || dtv_n_cb01h || msl_l_n_cb01h;
  end

  // The test's entry next cycle: the head's or its own (each from flops).
  logic [EW-1:0] dhe_cb01h, dte_cb01h, dhb_cb01h, dtb_cb01h;
  always_comb begin
    dhb_cb01h = '0;
    dtb_cb01h = '0;
    for (int s = 0; s < NS; s++) begin
      dhb_cb01h = dhb_cb01h | (sbs_q_cb01h[EW*s +: EW] & {EW{dhso_q_cb01h[s]}});
      dtb_cb01h = dtb_cb01h | (sbs_q_cb01h[EW*s +: EW] & {EW{dtso_q_cb01h[s]}});
    end
    dhe_cb01h = dhb_cb01h + EW'(dhid_q_cb01h);
    dte_cb01h = dtb_cb01h + EW'(dtid_q_cb01h);
  end

  // ---- The registers ----
  // Ungated: the leads, M's flags and their copies.
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      xld_q_cb01h   <= 1'b0;
      cl_q_cb01h    <= 1'b0;
      dra_q_cb01h   <= 1'b0;
      all_q_cb01h   <= 1'b0;
      alw_q_cb01h   <= 1'b0;
      allo_q_cb01h  <= '0;
      alhi_q_cb01h  <= '0;
      osl_l_q_cb01h <= 1'b0;
      osli_q_cb01h  <= '0;
    end else begin
      // fx is valid next cycle only if fr moves to it, or it holds now
      // (behind M's next phase, or P10's row write).
      xld_q_cb01h   <= frv_cb00h || (fxv_cb00h && (xhold_q_cb01h || xmcw_cb01h));
      cl_q_cb01h    <= cl_n_cb01h;
      dra_q_cb01h   <= dra_n_cb01h;
      all_q_cb01h   <= all_n_cb00h;
      alw_q_cb01h   <= alw_n_cb00h;
      allo_q_cb01h  <= o1bs_cb00h;
      alhi_q_cb01h  <= alhi_n_cb00h;
      osl_l_q_cb01h <= osl_l_n_cb00h;
      osli_q_cb01h  <= o1sl_cb00h;
    end
  end

  // M's flags and leads: they change only when X may load or M holds, and
  // clear after (each from fx, which is valid only under xld_q or xhold_q).
  logic mf_en_cb01h;
  assign mf_en_cb01h = xld_q_cb01h || xhold_q_cb01h || mclr_q_cb01h || mnxf_q_cb01h ||
                       mel_q_cb01h || msl_l_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      mel_q_cb01h   <= 1'b0;
      mei_q_cb01h   <= '0;
      msl_l_q_cb01h <= 1'b0;
      msli_q_cb01h  <= '0;
      mdf_q_cb01h   <= 1'b0;
      mclr_q_cb01h  <= 1'b0;
      mnxf_q_cb01h  <= 1'b0;
      xhold_q_cb01h <= 1'b0;
      mcwa_q_cb01h  <= 1'b0;
      mdf_k_cb01h   <= 1'b0;
      mclr_k_cb01h  <= 1'b0;
      xhold_k_cb01h <= 1'b0;
      mcwa_k_cb01h  <= 1'b0;
    end else if (mf_en_cb01h) begin
      mel_q_cb01h   <= mel_n_cb01h;
      mei_q_cb01h   <= mei_n_cb01h;
      msl_l_q_cb01h <= msl_l_n_cb01h;
      msli_q_cb01h  <= msli_n_cb00h;
      mdf_q_cb01h   <= mdf_n_cb01h;
      mclr_q_cb01h  <= mclr_n_cb01h;
      mnxf_q_cb01h  <= nnxf_cb01h;
      xhold_q_cb01h <= nmore_cb01h;
      mcwa_q_cb01h  <= mcwa_n_cb01h;
      mdf_k_cb01h   <= mdf_n_cb01h;
      mclr_k_cb01h  <= mclr_n_cb01h;
      xhold_k_cb01h <= nmore_cb01h;
      mcwa_k_cb01h  <= mcwa_n_cb01h;
    end
  end

  // The drain, on its lead (a check bit, a head, a test, or M's set).
  logic drn_en_cb01h;
  assign drn_en_cb01h = dra_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      dhv_q_cb01h   <= 1'b0;
      dhsl_q_cb01h  <= '0;
      dhid_q_cb01h  <= '0;
      dhn0_q_cb01h  <= 1'b0;
      dhck_q_cb01h  <= 1'b0;
      dtv_q_cb01h   <= 1'b0;
      dtsl_q_cb01h  <= '0;
      dtid_q_cb01h  <= '0;
      dtok_q_cb01h  <= 1'b0;
      dhso_q_cb01h  <= '0;
      dhio_q_cb01h  <= '0;
      dtso_q_cb01h  <= '0;
      dtio_q_cb01h  <= '0;
      dhv_k_cb01h   <= 1'b0;
      dhsl_k_cb01h  <= '0;
      dhid_k_cb01h  <= '0;
      dtok_k_cb01h  <= 1'b0;
      dei_q_cb01h   <= '0;
    end else if (drn_en_cb01h) begin
      dhv_q_cb01h   <= dhv_n_cb01h;
      dhsl_q_cb01h  <= dhsl_n_cb01h;
      dhid_q_cb01h  <= dhid_n_cb01h;
      dhn0_q_cb01h  <= dhn0_n_cb01h;
      dhck_q_cb01h  <= dhck_n_cb01h;
      dtv_q_cb01h   <= dtv_n_cb01h;
      dtsl_q_cb01h  <= dtsl_n_cb01h;
      dtid_q_cb01h  <= dtid_n_cb01h;
      dtok_q_cb01h  <= dtok_n_cb01h;
      dhso_q_cb01h  <= dhso_n_cb01h;
      dhio_q_cb01h  <= dhio_n_cb01h;
      dtso_q_cb01h  <= dtso_n_cb01h;
      dtio_q_cb01h  <= dtio_n_cb01h;
      dhv_k_cb01h   <= dhv_n_cb01h;
      dhsl_k_cb01h  <= dhsl_n_cb01h;
      dhid_k_cb01h  <= dhid_n_cb01h;
      dtok_k_cb01h  <= dtok_n_cb01h;
      // The test's entry next cycle (read only while the test is valid).
      dei_q_cb01h   <= dtld_cb01h ? dhe_cb01h : dte_cb01h;
    end
  end

  // The X-to-M state, on X's lead (front may have loaded or held fx).
  logic xm_en_cb01h;
  assign xm_en_cb01h = xld_q_cb01h || xhold_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      mp_q_cb01h    <= '0;
      mrem_q_cb01h  <= '0;
      mrem_k_cb01h  <= '0;
      mn_q_cb01h    <= '0;
      mc_q_cb01h    <= '0;
      mph_q_cb01h   <= 1'b0;
      mfst_q_cb01h  <= 1'b0;
      mnl_q_cb01h   <= 1'b0;
      minz_q_cb01h  <= 1'b0;
      minn_q_cb01h  <= '0;
      minw_q_cb01h  <= '0;
      minn0_q_cb01h <= 1'b0;
      msmk_q_cb01h  <= '0;
      msmko_q_cb01h <= '0;
      mpre_q_cb01h  <= '0;
      msoh_q_cb01h  <= '0;
      mlow_q_cb01h  <= '0;
      mioh_q_cb01h  <= '0;
    end else if (xm_en_cb01h) begin
      mp_q_cb01h    <= hold_cb01h ? mp_q_cb01h : fxp_cb00h;
      mrem_q_cb01h  <= hold_cb01h ? remb_cb01h : xrem_cb01h;
      mrem_k_cb01h  <= hold_cb01h ? remb_cb01h : xrem_cb01h;
      mn_q_cb01h    <= hold_cb01h ? mn_q_cb01h : xn_cb01h;
      mc_q_cb01h    <= hold_cb01h ? mc_q_cb01h : xc_cb01h;
      mph_q_cb01h   <= mph_n_cb01h;
      mfst_q_cb01h  <= !hold_cb01h;
      mnl_q_cb01h   <= hold_cb01h ? mnl_q_cb01h : xnl_cb00h;
      minz_q_cb01h  <= hold_cb01h ? minz_q_cb01h : xinz_cb00h;
      minn_q_cb01h  <= hold_cb01h ? minn_q_cb01h : fxax_cb00h;
      minw_q_cb01h  <= hold_cb01h ? minw_q_cb01h : fxax_cb00h;
      minn0_q_cb01h <= hold_cb01h ? minn0_q_cb01h : fxax_cb00h == '0;
      msmk_q_cb01h  <= hold_cb01h ? msmk_q_cb01h : xsmk_cb01h;
      msmko_q_cb01h <= hold_cb01h ? msmko_q_cb01h : xsmk_cb01h & ~xwoh_cb00h;
      mpre_q_cb01h  <= hold_cb01h ? mpre_q_cb01h : xpre_cb01h;
      msoh_q_cb01h  <= hold_cb01h ? msoh_q_cb01h : xsoh_cb00h;
      mlow_q_cb01h  <= hold_cb01h ? mlow_q_cb01h : xslw_cb00h;
      mioh_q_cb01h  <= hold_cb01h ? mioh_q_cb01h : xioh_cb00h;
    end
  end

  // The entries, each on its lead: M's entry, the test's, O1's op 1 range.
  logic [NE-1:0] een_cb01h;
  logic [NS-1:0] sken_cb01h, soen_cb01h;
  for (genvar e = 0; e < NE; e++) begin : g_e
    logic en_en_cb01h, inr_cb01h;
    assign inr_cb01h   = alw_q_cb01h ? (EW'(e) >= allo_q_cb01h || EW'(e) <= alhi_q_cb01h)
                                     : (EW'(e) >= allo_q_cb01h && EW'(e) <= alhi_q_cb01h);
    assign en_en_cb01h = (mel_q_cb01h && mei_q_cb01h == EW'(e)) ||
                         (dtv_q_cb01h && dei_q_cb01h == EW'(e)) ||
                         (all_q_cb01h && inr_cb01h && dty_q_cb01h[e]);
    assign een_cb01h[e] = en_en_cb01h;
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h) begin
        n_q_cb01h[CW*e +: CW]   <= '0;
        cnt_q_cb01h[CW*e +: CW] <= '0;
        par_q_cb01h[e]          <= 1'b0;
        par_k_cb01h[e]          <= 1'b0;
        dty_q_cb01h[e]          <= 1'b0;
        ndp_q_cb01h[PW*e +: PW]  <= '1;
        nd2p_q_cb01h[PW*e +: PW] <= '1;
      end else if (en_en_cb01h) begin
        n_q_cb01h[CW*e +: CW]   <= n_n_cb01h[CW*e +: CW];
        cnt_q_cb01h[CW*e +: CW] <= cnt_n_cb01h[CW*e +: CW];
        par_q_cb01h[e]          <= par_n_cb01h[e];
        par_k_cb01h[e]          <= par_n_cb01h[e];
        dty_q_cb01h[e]          <= dty_n_cb01h[e];
        ndp_q_cb01h[PW*e +: PW]  <= ndp_n_cb01h[PW*e +: PW];
        nd2p_q_cb01h[PW*e +: PW] <= nd2p_n_cb01h[PW*e +: PW];
      end
    end
  end

  // Per slot: n = 0 and the check bits (M's slot, the test's, O1's op), and
  // the slot copy (O1's op).
  for (genvar s = 0; s < NS; s++) begin : g_s
    logic sk_en_cb01h, so_en_cb01h;
    assign so_en_cb01h = osl_l_q_cb01h && osli_q_cb01h == SW'(s);
    assign sk_en_cb01h = (msl_l_q_cb01h && msli_q_cb01h == SW'(s)) ||
                         (dtv_q_cb01h && dtsl_q_cb01h == SW'(s)) ||
                         (so_en_cb01h && (chka_q_cb01h[s] || !(&z_q_cb01h[NI*s +: NI])));
    assign sken_cb01h[s] = sk_en_cb01h;
    assign soen_cb01h[s] = so_en_cb01h;
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h) begin
        z_q_cb01h[NI*s +: NI]   <= '1;
        chk_q_cb01h[NI*s +: NI] <= '0;
        chka_q_cb01h[s]         <= 1'b0;
      end else if (sk_en_cb01h) begin
        z_q_cb01h[NI*s +: NI]   <= z_n_cb01h[NI*s +: NI];
        chk_q_cb01h[NI*s +: NI] <= chk_n_cb01h[NI*s +: NI];
        chka_q_cb01h[s]         <= chka_n_cb01h[s];
      end
    end
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h) begin
        sv_q_cb01h[s]              <= 1'b0;
        smk_q_cb01h[NW*s +: NW]    <= '0;
        sbs_q_cb01h[EW*s +: EW]    <= '0;
        sct_q_cb01h[BCW*s +: BCW]  <= '0;
      end else if (so_en_cb01h) begin
        sv_q_cb01h[s]              <= sv_n_cb01h[s];
        smk_q_cb01h[NW*s +: NW]    <= smk_n_cb01h[NW*s +: NW];
        sbs_q_cb01h[EW*s +: EW]    <= sbs_n_cb01h[EW*s +: EW];
        sct_q_cb01h[BCW*s +: BCW]  <= sct_n_cb01h[BCW*s +: BCW];
      end
    end
  end

  // C1 and C2, on the completion lead (and to clear).
  logic c1_en_cb01h, c2_en_cb01h;
  assign c1_en_cb01h = cl_q_cb01h || mclr_q_cb01h || c1v_q_cb01h;
  assign c2_en_cb01h = c1v_q_cb01h || c2v_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      c1v_q_cb01h   <= 1'b0;
      c1sl_q_cb01h  <= '0;
      c1id_q_cb01h  <= '0;
      c1par_q_cb01h <= 1'b0;
      c1fst_q_cb01h <= 1'b0;
      c1fin_q_cb01h <= 1'b0;
      c1hit_q_cb01h <= '0;
    end else if (c1_en_cb01h) begin
      c1v_q_cb01h   <= c1v_n_cb01h;
      c1sl_q_cb01h  <= c1sl_n_cb01h;
      c1id_q_cb01h  <= c1id_n_cb01h;
      c1par_q_cb01h <= c1par_n_cb01h;
      c1fst_q_cb01h <= c1fst_n_cb01h;
      c1fin_q_cb01h <= c1fin_n_cb01h;
      c1hit_q_cb01h <= smk_n_cb01h[NW*c1sl_n_cb01h +: NW] & {NW{c1v_n_cb01h}};
    end
  end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      c2v_q_cb01h   <= 1'b0;
      c2id_q_cb01h  <= '0;
      c2par_q_cb01h <= 1'b0;
      c2fst_q_cb01h <= 1'b0;
      c2fin_q_cb01h <= 1'b0;
      c2hit_q_cb01h <= '0;
    end else if (c2_en_cb01h) begin
      c2v_q_cb01h   <= c1v_q_cb01h;
      c2id_q_cb01h  <= c1id_q_cb01h;
      c2par_q_cb01h <= c1par_q_cb01h;
      c2fst_q_cb01h <= c1fst_q_cb01h;
      c2fin_q_cb01h <= c1fin_q_cb01h;
      c2hit_q_cb01h <= smk_n_cb01h[NW*c1sl_q_cb01h +: NW] & {NW{c1v_q_cb01h}};
    end
  end

  // ---- The outputs ----
  assign mdf_o_cb01h     = mdf_k_cb01h;
  assign mclr_o_cb01h    = mclr_k_cb01h;
  assign mnxf_o_cb01h    = mnxf_q_cb01h;
  assign mrem_o_cb01h    = mrem_k_cb01h;
  assign par_o_cb01h     = par_k_cb01h;
  assign sv_o_cb01h      = sv_q_cb01h;
  assign smk_o_cb01h     = smk_q_cb01h;
  assign dhv_o_cb01h     = dhv_k_cb01h;
  assign dhsl_o_cb01h    = dhsl_k_cb01h;
  assign dhid_o_cb01h    = dhid_k_cb01h;
  assign dhn0_o_cb01h    = dhn0_q_cb01h;
  assign dtok_o_cb01h    = dtok_k_cb01h;
  assign chk_o_cb01h     = chka_q_cb01h;
  assign xhold_o_cb01h   = xhold_k_cb01h;
  assign mcwa_o_cb01h    = mcwa_k_cb01h;
  assign c1hit_o_cb01h   = c1hit_q_cb01h;
  assign c2hit_o_cb01h   = c2hit_q_cb01h;
  assign c2id_o_cb01h    = c2id_q_cb01h;
  assign c2par_o_cb01h   = c2par_q_cb01h;
  assign c2first_o_cb01h = c2fst_q_cb01h;
  assign c2final_o_cb01h = c2fin_q_cb01h;

  // ---- Assertions ----
  // The outputs' copies agree with cnt's own.
  `CCV_ASSERT(syu_bar_cnt_copies, mrem_k_cb01h == mrem_q_cb01h && par_k_cb01h == par_q_cb01h &&
                                    minw_q_cb01h == minn_q_cb01h)
  // The drain never applies to X's slot, nor to M's entry (P7: D's check hold).
  `CCV_ASSERT(syu_bar_cnt_apply_x, !(dac_cb01h && fxv_cb00h && fxsl_cb00h == dtsl_q_cb01h))
  `CCV_ASSERT(syu_bar_cnt_apply_m, !(dac_cb01h && mew_cb01h && ment_cb00h == dei_q_cb01h))
  // M's held phase agrees with the xhold X flopped for it.
  `CCV_ASSERT(syu_bar_cnt_more, !mcph_cb01h || xhold_q_cb01h == morec_cb01h)
  // M's slot and id one-hot are its report's.
  `CCV_ASSERT(syu_bar_cnt_mslot, !mv_cb00h || (msoh_q_cb01h == NS'(1) << msl_cb00h &&
                                               mioh_q_cb01h == NI'(1) << mid_cb00h))
  // The head's and the test's check bits are the set's.
  `CCV_ASSERT(syu_bar_cnt_dhck, !dhv_q_cb01h || dhck_q_cb01h == chk_q_cb01h[NI*dhsl_q_cb01h + dhid_q_cb01h])
  `CCV_ASSERT(syu_bar_cnt_dtok, !dtv_q_cb01h || dtok_q_cb01h == chk_q_cb01h[NI*dtsl_q_cb01h + dtid_q_cb01h])
  // The one-hot head and test agree with their encodings.
  `CCV_ASSERT(syu_bar_cnt_onehot, dhso_q_cb01h == (dhv_q_cb01h ? NS'(1) << dhsl_q_cb01h : '0) &&
                                  dhio_q_cb01h == (dhv_q_cb01h ? NI'(1) << dhid_q_cb01h : '0) &&
                                  dtso_q_cb01h == (dtv_q_cb01h ? NS'(1) << dtsl_q_cb01h : '0) &&
                                  dtio_q_cb01h == (dtv_q_cb01h ? NI'(1) << dtid_q_cb01h : '0))
  // mclr's AND-OR is the rule's.
  `CCV_ASSERT(syu_bar_cnt_mclr, mclr_n_cb01h == mclr_r_cb01h)
  // The kept needs are the entries'.
  logic ndok_cb01h;
  always_comb begin
    ndok_cb01h = 1'b1;
    for (int e = 0; e < NE; e++) begin
      logic [CW-1:0] n, c;
      n = n_q_cb01h[CW*e +: CW];
      c = cnt_q_cb01h[CW*e +: CW];
      ndok_cb01h = ndok_cb01h && ndp_q_cb01h[PW*e +: PW] == sat6((CW+1)'(n) - (CW+1)'(c), c < n) &&
                   nd2p_q_cb01h[PW*e +: PW] == sat6({n, 1'b0} - (CW+1)'(c), c < n);
    end
  end
  `CCV_ASSERT(syu_bar_cnt_need, ndok_cb01h)
  // mph's select is X's phase, forwarded.
  `CCV_ASSERT(syu_bar_cnt_mph, mph_n_cb01h == (hold_cb01h || xph_cb01h))
  // The copies agree.
  `CCV_ASSERT(syu_bar_cnt_copy, mdf_k_cb01h == mdf_q_cb01h && mclr_k_cb01h == mclr_q_cb01h &&
                                xhold_k_cb01h == xhold_q_cb01h && mcwa_k_cb01h == mcwa_q_cb01h &&
                                dhv_k_cb01h == dhv_q_cb01h &&
                                dhsl_k_cb01h == dhsl_q_cb01h && dhid_k_cb01h == dhid_q_cb01h &&
                                dtok_k_cb01h == dtok_q_cb01h)
  // No entry, n = 0 bit, check bit, slot or drain flop changes under a closed gate.
  logic [NE-1:0] ex_e_cb01h;
  logic [NS-1:0] sx_cb01h, ox_cb01h;
  logic          dx_cb01h;
  always_comb begin
    for (int e = 0; e < NE; e++)
      ex_e_cb01h[e] = !een_cb01h[e] && ((n_n_cb01h[CW*e +: CW] != n_q_cb01h[CW*e +: CW]) ||
                                        (cnt_n_cb01h[CW*e +: CW] != cnt_q_cb01h[CW*e +: CW]) ||
                                        (par_n_cb01h[e] != par_q_cb01h[e]));
    for (int s = 0; s < NS; s++) begin
      sx_cb01h[s] = !sken_cb01h[s] && ((z_n_cb01h[NI*s +: NI] != z_q_cb01h[NI*s +: NI]) ||
                                       (chk_n_cb01h[NI*s +: NI] != chk_q_cb01h[NI*s +: NI]));
      ox_cb01h[s] = !soen_cb01h[s] && ((sv_n_cb01h[s] != sv_q_cb01h[s]) ||
                                       (smk_n_cb01h[NW*s +: NW] != smk_q_cb01h[NW*s +: NW]) ||
                                       (sbs_n_cb01h[EW*s +: EW] != sbs_q_cb01h[EW*s +: EW]) ||
                                       (sct_n_cb01h[BCW*s +: BCW] != sct_q_cb01h[BCW*s +: BCW]));
    end
    dx_cb01h = !dra_q_cb01h && (dhv_n_cb01h != dhv_q_cb01h || dtv_n_cb01h != dtv_q_cb01h ||
                                (dhv_q_cb01h && (dhsl_n_cb01h != dhsl_q_cb01h || dhid_n_cb01h != dhid_q_cb01h)));
  end
  `CCV_ASSERT(syu_bar_cnt_lead, ex_e_cb01h == '0 && sx_cb01h == '0 && ox_cb01h == '0 && !dx_cb01h)
  // M's flags and leads: none would set under their closed gate.
  `CCV_ASSERT(syu_bar_cnt_mflead, mf_en_cb01h || !(mel_n_cb01h || msl_l_n_cb01h || mclr_n_cb01h ||
                                                  nnxf_cb01h || nmore_cb01h))
  // An entry O2 may skip is as O2 leaves it: n, counter and parity 0.
  logic dtyok_cb01h;
  always_comb begin
    dtyok_cb01h = 1'b1;
    for (int e = 0; e < NE; e++)
      dtyok_cb01h = dtyok_cb01h && (dty_q_cb01h[e] || (n_q_cb01h[CW*e +: CW] == '0 &&
                                    cnt_q_cb01h[CW*e +: CW] == '0 && !par_q_cb01h[e]));
  end
  `CCV_ASSERT(syu_bar_cnt_dirty, dtyok_cb01h)
  // C1 and C2 likewise.
  `CCV_ASSERT(syu_bar_cnt_clead, c1_en_cb01h || !c1v_n_cb01h)

endmodule

`undef CCV_CLK
`undef CCV_RST
