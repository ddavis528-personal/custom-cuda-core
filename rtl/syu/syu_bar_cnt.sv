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
  input  logic                 vb_cb00h,
  input  logic                 qne_cb00h,
  input  logic                 fxv_cb00h,
  input  logic [WW-1:0]        fxw_cb00h,
  input  logic [SW-1:0]        fxsl_cb00h,
  input  logic [IW-1:0]        fxid_cb00h,
  input  logic [2:0]           fxkd_cb00h,
  input  logic [LM-1:0]        fxis_cb00h,
  input  logic [LM-1:0]        fxgu_cb00h,
  input  logic [CW-1:0]        fxax_cb00h,      // an init's n (aux's low bits)
  input  logic [EW-1:0]        fxent_cb00h,     // base[slot] + id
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

  // ---- Reset (RST-1) ----
  logic rst_cb01h_n;
  always_ff @(posedge syu_core_clk) rst_cb01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cb01h_n;

  // ---- The state ----
  logic [NE*CW-1:0] n_q_cb01h, cnt_q_cb01h;    // [CW*e +: CW]
  logic [NE-1:0]    par_q_cb01h;
  logic [NS*NI-1:0] z_q_cb01h;                 // n = 0, [NI*slot + id]
  logic [NS*NI-1:0] chk_q_cb01h;               // the check set
  logic [NS-1:0]    sv_q_cb01h;
  logic [NS*NW-1:0] smk_q_cb01h;
  logic [NS*EW-1:0] sbs_q_cb01h;
  logic [NS*BCW-1:0] sct_q_cb01h;
  logic [NS-1:0]    chka_q_cb01h;              // chk_o
  // The X-to-M state (S18's split) and M's next-cycle flags.
  logic [PW-1:0]    mp_q_cb01h, mrem_q_cb01h;
  logic             mph_q_cb01h, mfst_q_cb01h, mnl_q_cb01h, minz_q_cb01h;
  logic [CW-1:0]    minn_q_cb01h;
  logic             mdf_q_cb01h, mclr_q_cb01h, mnxf_q_cb01h, xhold_q_cb01h;
  // The drain (P8): the head, the test's copy, dtok.
  logic             dhv_q_cb01h, dhn0_q_cb01h, dtv_q_cb01h, dtok_q_cb01h;
  logic [SW-1:0]    dhsl_q_cb01h, dtsl_q_cb01h;
  logic [IW-1:0]    dhid_q_cb01h, dtid_q_cb01h;
  // C1 and C2.
  logic             c1v_q_cb01h, c1par_q_cb01h, c1fst_q_cb01h, c1fin_q_cb01h;
  logic [SW-1:0]    c1sl_q_cb01h;
  logic [IW-1:0]    c1id_q_cb01h;
  logic [NW-1:0]    c1hit_q_cb01h, c2hit_q_cb01h;
  logic             c2v_q_cb01h, c2par_q_cb01h, c2fst_q_cb01h, c2fin_q_cb01h;
  logic [IW-1:0]    c2id_q_cb01h;
  // Leads.
  logic             xlq_q_cb01h, xld_q_cb01h, cl_q_cb01h;
  logic             mel_q_cb01h, del_q_cb01h, all_q_cb01h, alw_q_cb01h;
  logic [EW-1:0]    mei_q_cb01h, dei_q_cb01h, allo_q_cb01h, alhi_q_cb01h;
  logic             msl_l_q_cb01h, dsl_l_q_cb01h, osl_l_q_cb01h;
  logic [SW-1:0]    msli_q_cb01h, dsli_q_cb01h, osli_q_cb01h;

  // ---- Reads ----
  logic [CW-1:0] mn_cb01h, mc_cb01h;           // M's entry
  logic          mpar_cb01h;
  logic [NW-1:0] msmk_cb01h, moh_cb00h;
  logic [BCW-1:0] msct_cb01h;
  logic [EW-1:0] dte_cb01h;                    // the test's entry
  always_comb begin
    mn_cb01h   = n_q_cb01h[CW*ment_cb00h +: CW];
    mc_cb01h   = cnt_q_cb01h[CW*ment_cb00h +: CW];
    mpar_cb01h = par_q_cb01h[ment_cb00h];
    msmk_cb01h = smk_q_cb01h[NW*msl_cb00h +: NW];
    msct_cb01h = sct_q_cb01h[BCW*msl_cb00h +: BCW];
    moh_cb00h  = '0;
    moh_cb00h[mw_cb00h] = 1'b1;
    dte_cb01h  = sbs_q_cb01h[EW*dtsl_q_cb01h +: EW] + EW'(dtid_q_cb01h);
  end

  // ---- M ----
  // The default completion (S18): the same as row's and pipe's.
  logic dflt_cb01h, mcomp_cb01h, mca_cb01h, mmore_cb01h, mfin_cb01h, mic_cb01h;
  logic [PW-1:0] mrst_cb01h;                   // rem - n, the next phase's
  assign dflt_cb01h  = mv_cb00h && mar_cb00h && mdf_q_cb01h && cpo_cb00h && mown_cb00h &&
                       (rvo_cb00h || msnz_cb00h);
  assign mcomp_cb01h = dflt_cb01h || mclr_q_cb01h;
  assign mca_cb01h   = mv_cb00h && mar_cb00h && !mdf_q_cb01h;   // a count-rule arrive
  assign mmore_cb01h = mca_cb01h && mph_q_cb01h && ({{(CW-PW){1'b0}}, mrem_q_cb01h} >= mn_cb01h);
  assign mrst_cb01h  = mrem_q_cb01h - mn_cb01h[PW-1:0];
  assign mfin_cb01h  = !mmore_cb01h;
  assign mic_cb01h   = mv_cb00h && min_cb00h && mclr_q_cb01h;   // an init that completes
  // M's new counter for its entry, and whether M writes it.
  logic [CW-1:0] mcn_cb01h;
  logic          mew_cb01h, mpf_cb01h, mnw_cb01h;
  logic mda_cb01h;
  assign mda_cb01h = mv_cb00h && mar_cb00h && mdf_q_cb01h;     // a default-rule arrive
  assign mcn_cb01h = mda_cb01h ? (dflt_cb01h ? '0 : mc_cb01h + CW'(mnew_cb00h)) :
                     (mca_cb01h && !mph_q_cb01h) ? mc_cb01h + CW'(mp_q_cb01h) :
                     mca_cb01h ? (mmore_cb01h ? '0 : CW'(mrem_q_cb01h)) :
                     mic_cb01h ? '0 : mc_cb01h;
  assign mew_cb01h = mv_cb00h && (mar_cb00h || (min_cb00h && minz_q_cb01h));
  assign mpf_cb01h = dflt_cb01h || mclr_q_cb01h;              // the parity flips
  assign mnw_cb01h = mv_cb00h && min_cb00h && minz_q_cb01h;   // n is written

  // M's check bits: an n = 0 init sets its id's; an exit sets each id below
  // the count with n = 0 that the slot holds a segment for, unless the CTA
  // has no live lane after it (S5a (c)).
  logic [NI-1:0] mset_cb01h, used_cb01h;
  logic          live_cb01h;
  always_comb begin
    for (int i = 0; i < NI; i++) begin
      used_cb01h[i] = 1'b0;
      for (int v = 0; v < NW; v++) used_cb01h[i] = used_cb01h[i] || (rv_cb00h[NI*v + i] && msmk_cb01h[v]);
    end
    live_cb01h = (|(lnz_cb00h & msmk_cb01h & ~moh_cb00h)) || !mnl_q_cb01h || M_EXITLIVE;
    for (int i = 0; i < NI; i++)
      mset_cb01h[i] = (mv_cb00h && mex_cb00h && live_cb01h && (BCW'(i) < msct_cb01h) &&
                       z_q_cb01h[NI*msl_cb00h + i] && used_cb01h[i]) ||
                      (mnw_cb01h && minn_q_cb01h == '0 && mid_cb00h == IW'(i));
  end

  // ---- C: the drain's apply (P3, P8) ----
  logic dap_cb01h, dac_cb01h;
  assign dap_cb01h = dtv_q_cb01h && !mcomp_cb01h && dtok_q_cb01h;   // the test applies: its bit clears
  assign dac_cb01h = dap_cb01h && dtc_cb00h;                         //   and completes

  // The check set after M and the apply (the head's find-first reads it).
  logic [NS*NI-1:0] chkm_cb01h;
  always_comb begin
    chkm_cb01h = chk_q_cb01h;
    chkm_cb01h[NI*msl_cb00h +: NI] = chk_q_cb01h[NI*msl_cb00h +: NI] | mset_cb01h;
    if (dap_cb01h) chkm_cb01h[NI*dtsl_q_cb01h + dtid_q_cb01h] = 1'b0;
  end

  // The test moves on when it applies or is dropped; the head moves to it
  // when it is free; a new head when the head moved or there was none.
  logic          dtf_cb01h, dtld_cb01h, dtv_n_cb01h, dhv_n_cb01h, dhnew_cb01h;
  logic [SW-1:0] dtsl_n_cb01h, dhsl_n_cb01h;
  logic [IW-1:0] dtid_n_cb01h, dhid_n_cb01h;
  logic [NS*NI-1:0] hcand_cb01h;
  assign dtf_cb01h   = !dtv_q_cb01h || !mcomp_cb01h;
  assign dtld_cb01h  = dtf_cb01h && dhv_q_cb01h;
  assign dtv_n_cb01h = dtld_cb01h || (dtv_q_cb01h && mcomp_cb01h);
  assign dtsl_n_cb01h = dtld_cb01h ? dhsl_q_cb01h : dtsl_q_cb01h;
  assign dtid_n_cb01h = dtld_cb01h ? dhid_q_cb01h : dtid_q_cb01h;
  assign dhnew_cb01h = !dhv_q_cb01h || dtld_cb01h;
  always_comb begin
    hcand_cb01h = chkm_cb01h;
    if (dtv_n_cb01h && !M_HEADSELF) hcand_cb01h[NI*dtsl_n_cb01h + dtid_n_cb01h] = 1'b0;
    dhsl_n_cb01h = dhsl_q_cb01h;
    dhid_n_cb01h = dhid_q_cb01h;
    if (dhnew_cb01h) begin
      dhsl_n_cb01h = '0;
      dhid_n_cb01h = '0;
      for (int s = NS - 1; s >= 0; s--)
        if (|hcand_cb01h[NI*s +: NI]) begin
          dhsl_n_cb01h = SW'(s);
          for (int i = NI - 1; i >= 0; i--)
            if (hcand_cb01h[NI*s + i]) dhid_n_cb01h = IW'(i);
        end
    end
  end
  assign dhv_n_cb01h = dhnew_cb01h ? |hcand_cb01h : 1'b1;

  // C1 takes the cycle's completion: M's, else the apply's.
  logic          c1v_n_cb01h, c1par_n_cb01h, c1fst_n_cb01h, c1fin_n_cb01h;
  logic [SW-1:0] c1sl_n_cb01h;
  logic [IW-1:0] c1id_n_cb01h;
  always_comb begin
    c1v_n_cb01h   = mcomp_cb01h || dac_cb01h;
    c1sl_n_cb01h  = mcomp_cb01h ? msl_cb00h : dtsl_q_cb01h;
    c1id_n_cb01h  = mcomp_cb01h ? mid_cb00h : dtid_q_cb01h;
    c1par_n_cb01h = mcomp_cb01h ? !mpar_cb01h : !par_q_cb01h[dte_cb01h];
    c1fst_n_cb01h = !(mca_cb01h && mph_q_cb01h) || mfst_q_cb01h;
    c1fin_n_cb01h = !(mca_cb01h && mph_q_cb01h) || mfin_cb01h;
  end

  // ---- O2: the slot copy, its check bits and its count entries ----
  logic o2a_cb00h, o2f_cb00h;
  assign o2a_cb00h = o2v_cb00h && o2op_cb00h[1];
  assign o2f_cb00h = o2v_cb00h && o2op_cb00h[0];
  logic [NE-1:0] aclr_cb00h;                   // the op 1's entries: base .. base + count - 1
  always_comb
    for (int e = 0; e < NE; e++)
      aclr_cb00h[e] = o2a_cb00h && (EW'(EW'(e) - o2bs_cb00h) < EW'(o2ct_cb00h)) &&
                      (EW'(EW'(e) - o2bs_cb00h) < EW'(NI));

  // ---- Next state ----
  // The entries: M, then the apply, then O2's clear.
  logic [NE*CW-1:0] n_n_cb01h, cnt_n_cb01h;
  logic [NE-1:0]    par_n_cb01h;
  always_comb
    for (int e = 0; e < NE; e++) begin
      logic me, de;
      me = ment_cb00h == EW'(e);
      de = dac_cb01h && dte_cb01h == EW'(e);
      n_n_cb01h[CW*e +: CW]   = ((me && mnw_cb01h) ? minn_q_cb01h : n_q_cb01h[CW*e +: CW]) &
                                {CW{!aclr_cb00h[e]}};
      cnt_n_cb01h[CW*e +: CW] = ((me && mew_cb01h) ? mcn_cb01h : de ? '0 : cnt_q_cb01h[CW*e +: CW]) &
                                {CW{!aclr_cb00h[e]}};
      par_n_cb01h[e]          = (par_q_cb01h[e] ^ ((me && mpf_cb01h) || de)) && !aclr_cb00h[e];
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
      logic os, oa;
      os = (o2a_cb00h || o2f_cb00h) && o2sl_cb00h == SW'(s);   // O2's op 0 or 1 is this slot's
      oa = o2a_cb00h && o2sl_cb00h == SW'(s);
      for (int i = 0; i < NI; i++)
        z_n_cb01h[NI*s + i] = oa || ((mnw_cb01h && msl_cb00h == SW'(s) && mid_cb00h == IW'(i)) ?
                                     minn_q_cb01h == '0 : z_q_cb01h[NI*s + i]);
      chk_n_cb01h[NI*s +: NI]   = chkm_cb01h[NI*s +: NI] & {NI{!os}};
      sv_n_cb01h[s]             = os ? oa : sv_q_cb01h[s];
      smk_n_cb01h[NW*s +: NW]   = os ? (o2mk_cb00h & {NW{oa}}) : smk_q_cb01h[NW*s +: NW];
      sbs_n_cb01h[EW*s +: EW]   = os ? (o2bs_cb00h & {EW{oa}}) : sbs_q_cb01h[EW*s +: EW];
      sct_n_cb01h[BCW*s +: BCW] = os ? (o2ct_cb00h & {BCW{oa}}) : sct_q_cb01h[BCW*s +: BCW];
    end
    for (int s = 0; s < NS; s++) chka_n_cb01h[s] = |chk_n_cb01h[NI*s +: NI];
  end
  logic dtok_n_cb01h, dhn0_n_cb01h;
  assign dtok_n_cb01h = chk_n_cb01h[NI*dtsl_n_cb01h + dtid_n_cb01h];
  assign dhn0_n_cb01h = z_n_cb01h[NI*dhsl_n_cb01h + dhid_n_cb01h];

  // ---- X: the report moving to M (or M held for its next phase) ----
  // The entry, forwarded from this cycle's M and apply (the apply never
  // touches X's slot: D's check hold, P7).
  logic [CW-1:0] xn_cb01h, xc_cb01h, xneed_cb01h;
  logic [PW-1:0] xp_cb00h, xrem_cb01h;
  logic [LM-1:0] xln_cb00h, xlive_cb00h;
  logic          xme_cb00h, xar_cb00h, xex_cb00h, xin_cb00h, xph_cb01h, xnl_cb00h, xinz_cb00h, xic_cb01h;
  always_comb begin
    xme_cb00h = mv_cb00h && ment_cb00h == fxent_cb00h && !M_NOFWD;
    xn_cb01h  = (xme_cb00h && mnw_cb01h) ? minn_q_cb01h : n_q_cb01h[CW*fxent_cb00h +: CW];
    xc_cb01h  = (xme_cb00h && mew_cb01h) ? mcn_cb01h : cnt_q_cb01h[CW*fxent_cb00h +: CW];
    xar_cb00h = fxv_cb00h && fxkd_cb00h == K_ARRIVE;
    xex_cb00h = fxv_cb00h && fxkd_cb00h == K_EXIT;
    xin_cb00h = fxv_cb00h && fxkd_cb00h == K_INIT;
    xln_cb00h = fxis_cb00h & fxgu_cb00h;
    xp_cb00h  = '0;
    for (int l = 0; l < LM; l++) xp_cb00h = xp_cb00h + PW'(xln_cb00h[l]);
    xneed_cb01h = (xn_cb01h > xc_cb01h) ? xn_cb01h - xc_cb01h : '0;
    xph_cb01h   = xn_cb01h != '0 && xneed_cb01h != '0 && CW'(xp_cb00h) >= xneed_cb01h;
    xrem_cb01h  = xp_cb00h - xneed_cb01h[PW-1:0];
    // An exit's lanes leave its context no live lane (M's exit of the same
    // context this cycle forwarded).
    xlive_cb00h = '0;
    for (int v = 0; v < NW; v++)
      xlive_cb00h = xlive_cb00h | (live_cb00h[LM*v +: LM] & {LM{fxw_cb00h == WW'(v)}});
    xlive_cb00h = xlive_cb00h & ~(mln_cb00h & {LM{mv_cb00h && mex_cb00h && mw_cb00h == fxw_cb00h}});
    xnl_cb00h  = !(|(xlive_cb00h & ~xln_cb00h));
    xinz_cb00h = |xln_cb00h;
    xic_cb01h  = xinz_cb00h && fxax_cb00h != '0 && xc_cb01h >= fxax_cb00h;
  end
  // M's next cycle: held for its next phase (xhold), or X's report.
  logic          hold_cb01h, nv_cb01h, nkill_cb01h, nmore_cb01h, nnxf_cb01h, nca_cb01h;
  logic [WW-1:0] nw_cb01h;
  logic [PW-1:0] nrem_cb01h;
  logic [CW-1:0] nn_cb01h;
  always_comb begin
    hold_cb01h  = xhold_q_cb01h;              // M holds this cycle's report (the kill applied)
    nv_cb01h    = hold_cb01h ? mv_cb00h : fxv_cb00h;
    nw_cb01h    = hold_cb01h ? mw_cb00h : fxw_cb00h;
    nkill_cb01h = kin_cb00h && kinm_cb00h[nw_cb01h];
    nca_cb01h   = hold_cb01h ? 1'b1 : (xar_cb00h && xph_cb01h);
    nrem_cb01h  = hold_cb01h ? mrst_cb01h : xrem_cb01h;
    nn_cb01h    = hold_cb01h ? mn_cb01h : xn_cb01h;
    nmore_cb01h = !M_NOMORE && nv_cb01h && !nkill_cb01h && nca_cb01h && ({{(CW-PW){1'b0}}, nrem_cb01h} >= nn_cb01h);
    nnxf_cb01h  = nmore_cb01h && ({{(CW-PW){1'b0}}, PW'(nrem_cb01h - nn_cb01h[PW-1:0])} < nn_cb01h);
  end
  logic mdf_n_cb01h, mclr_n_cb01h;
  assign mdf_n_cb01h  = hold_cb01h ? mdf_q_cb01h : (xn_cb01h == '0);
  assign mclr_n_cb01h = hold_cb01h ? 1'b1 : ((xar_cb00h && xph_cb01h) || (xin_cb00h && xic_cb01h));

  // ---- The leads: what may be written next cycle ----
  logic          mel_n_cb01h, del_n_cb01h, all_n_cb00h, alw_n_cb00h, cl_n_cb01h;
  logic [EW-1:0] mei_n_cb01h, alhi_n_cb00h;
  logic          msl_l_n_cb01h, osl_l_n_cb00h;
  logic [SW-1:0] msli_n_cb00h;
  always_comb begin
    // M's entry and slot next cycle (an arrive, an init or an exit).
    mel_n_cb01h  = hold_cb01h ? mv_cb00h && !M_LEADHOLD : (xar_cb00h || (xin_cb00h && xinz_cb00h));
    mei_n_cb01h  = hold_cb01h ? ment_cb00h : fxent_cb00h;
    msl_l_n_cb01h = hold_cb01h ? 1'b0 : ((xin_cb00h && xinz_cb00h) || xex_cb00h);
    msli_n_cb00h = fxsl_cb00h;
    // The test next cycle may complete its entry and clear its bit.
    del_n_cb01h  = dtv_n_cb01h;
    // O1's op 1: its count entries (base .. base + count - 1, at most 16),
    // and its slot; op 0 too.
    all_n_cb00h  = o1k_cb00h[1] && o1ct_cb00h != '0;
    alhi_n_cb00h = o1bs_cb00h + EW'(((o1ct_cb00h > BCW'(NI)) ? BCW'(NI) : o1ct_cb00h) - BCW'(1));
    alw_n_cb00h  = alhi_n_cb00h < o1bs_cb00h;
    osl_l_n_cb00h = |o1k_cb00h;
    // C1 and C2: M or the test may complete next cycle.
    cl_n_cb01h   = mel_n_cb01h || dtv_n_cb01h;
  end

  // ---- The registers ----
  // Ungated: the leads, M's flags, the drain, the per-slot any bits.
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      xlq_q_cb01h   <= 1'b0;
      xld_q_cb01h   <= 1'b0;
      cl_q_cb01h    <= 1'b0;
      mel_q_cb01h   <= 1'b0;
      mei_q_cb01h   <= '0;
      del_q_cb01h   <= 1'b0;
      dei_q_cb01h   <= '0;
      all_q_cb01h   <= 1'b0;
      alw_q_cb01h   <= 1'b0;
      allo_q_cb01h  <= '0;
      alhi_q_cb01h  <= '0;
      msl_l_q_cb01h <= 1'b0;
      msli_q_cb01h  <= '0;
      dsl_l_q_cb01h <= 1'b0;
      dsli_q_cb01h  <= '0;
      osl_l_q_cb01h <= 1'b0;
      osli_q_cb01h  <= '0;
      mdf_q_cb01h   <= 1'b0;
      mclr_q_cb01h  <= 1'b0;
      mnxf_q_cb01h  <= 1'b0;
      xhold_q_cb01h <= 1'b0;
      dhv_q_cb01h   <= 1'b0;
      dhsl_q_cb01h  <= '0;
      dhid_q_cb01h  <= '0;
      dhn0_q_cb01h  <= 1'b0;
      dtv_q_cb01h   <= 1'b0;
      dtsl_q_cb01h  <= '0;
      dtid_q_cb01h  <= '0;
      dtok_q_cb01h  <= 1'b0;
      chka_q_cb01h  <= '0;
    end else begin
      // fx is valid next cycle only if it holds now, or D takes this cycle
      // (a report landed: vb last cycle; or was queued: qne last cycle).
      xlq_q_cb01h   <= vb_cb00h || qne_cb00h;
      xld_q_cb01h   <= xlq_q_cb01h || fxv_cb00h;
      cl_q_cb01h    <= cl_n_cb01h;
      mel_q_cb01h   <= mel_n_cb01h;
      mei_q_cb01h   <= mei_n_cb01h;
      del_q_cb01h   <= del_n_cb01h;
      dei_q_cb01h   <= sbs_q_cb01h[EW*dtsl_n_cb01h +: EW] + EW'(dtid_n_cb01h);
      all_q_cb01h   <= all_n_cb00h;
      alw_q_cb01h   <= alw_n_cb00h;
      allo_q_cb01h  <= o1bs_cb00h;
      alhi_q_cb01h  <= alhi_n_cb00h;
      msl_l_q_cb01h <= msl_l_n_cb01h;
      msli_q_cb01h  <= msli_n_cb00h;
      dsl_l_q_cb01h <= dtv_n_cb01h;
      dsli_q_cb01h  <= dtsl_n_cb01h;
      osl_l_q_cb01h <= osl_l_n_cb00h;
      osli_q_cb01h  <= o1sl_cb00h;
      mdf_q_cb01h   <= mdf_n_cb01h;
      mclr_q_cb01h  <= nv_cb01h && !nkill_cb01h && mclr_n_cb01h;
      mnxf_q_cb01h  <= nnxf_cb01h;
      xhold_q_cb01h <= nmore_cb01h;
      dhv_q_cb01h   <= dhv_n_cb01h;
      dhsl_q_cb01h  <= dhsl_n_cb01h;
      dhid_q_cb01h  <= dhid_n_cb01h;
      dhn0_q_cb01h  <= dhn0_n_cb01h;
      dtv_q_cb01h   <= dtv_n_cb01h;
      dtsl_q_cb01h  <= dtsl_n_cb01h;
      dtid_q_cb01h  <= dtid_n_cb01h;
      dtok_q_cb01h  <= dtok_n_cb01h;
      chka_q_cb01h  <= chka_n_cb01h;
    end
  end

  // The X-to-M state, on X's lead (front may have loaded or held fx).
  logic xm_en_cb01h;
  assign xm_en_cb01h = xld_q_cb01h || xhold_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      mp_q_cb01h   <= '0;
      mrem_q_cb01h <= '0;
      mph_q_cb01h  <= 1'b0;
      mfst_q_cb01h <= 1'b0;
      mnl_q_cb01h  <= 1'b0;
      minz_q_cb01h <= 1'b0;
      minn_q_cb01h <= '0;
    end else if (xm_en_cb01h) begin
      mp_q_cb01h   <= hold_cb01h ? mp_q_cb01h : xp_cb00h;
      mrem_q_cb01h <= hold_cb01h ? mrst_cb01h : xrem_cb01h;
      mph_q_cb01h  <= hold_cb01h ? 1'b1 : xph_cb01h;
      mfst_q_cb01h <= !hold_cb01h;
      mnl_q_cb01h  <= hold_cb01h ? mnl_q_cb01h : xnl_cb00h;
      minz_q_cb01h <= hold_cb01h ? minz_q_cb01h : xinz_cb00h;
      minn_q_cb01h <= hold_cb01h ? minn_q_cb01h : fxax_cb00h;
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
                         (del_q_cb01h && dei_q_cb01h == EW'(e)) || (all_q_cb01h && inr_cb01h);
    assign een_cb01h[e] = en_en_cb01h;
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h) begin
        n_q_cb01h[CW*e +: CW]   <= '0;
        cnt_q_cb01h[CW*e +: CW] <= '0;
        par_q_cb01h[e]          <= 1'b0;
      end else if (en_en_cb01h) begin
        n_q_cb01h[CW*e +: CW]   <= n_n_cb01h[CW*e +: CW];
        cnt_q_cb01h[CW*e +: CW] <= cnt_n_cb01h[CW*e +: CW];
        par_q_cb01h[e]          <= par_n_cb01h[e];
      end
    end
  end

  // Per slot: n = 0 and the check bits (M's slot, the test's, O1's op), and
  // the slot copy (O1's op).
  for (genvar s = 0; s < NS; s++) begin : g_s
    logic sk_en_cb01h, so_en_cb01h;
    assign so_en_cb01h = osl_l_q_cb01h && osli_q_cb01h == SW'(s);
    assign sk_en_cb01h = (msl_l_q_cb01h && msli_q_cb01h == SW'(s)) ||
                         (dsl_l_q_cb01h && dsli_q_cb01h == SW'(s)) || so_en_cb01h;
    assign sken_cb01h[s] = sk_en_cb01h;
    assign soen_cb01h[s] = so_en_cb01h;
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h) begin
        z_q_cb01h[NI*s +: NI]   <= '1;
        chk_q_cb01h[NI*s +: NI] <= '0;
      end else if (sk_en_cb01h) begin
        z_q_cb01h[NI*s +: NI]   <= z_n_cb01h[NI*s +: NI];
        chk_q_cb01h[NI*s +: NI] <= chk_n_cb01h[NI*s +: NI];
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
  assign c1_en_cb01h = cl_q_cb01h || c1v_q_cb01h;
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
  assign mdf_o_cb01h     = mdf_q_cb01h;
  assign mclr_o_cb01h    = mclr_q_cb01h;
  assign mnxf_o_cb01h    = mnxf_q_cb01h;
  assign sv_o_cb01h      = sv_q_cb01h;
  assign smk_o_cb01h     = smk_q_cb01h;
  assign dhv_o_cb01h     = dhv_q_cb01h;
  assign dhsl_o_cb01h    = dhsl_q_cb01h;
  assign dhid_o_cb01h    = dhid_q_cb01h;
  assign dhn0_o_cb01h    = dhn0_q_cb01h;
  assign dtok_o_cb01h    = dtok_q_cb01h;
  assign chk_o_cb01h     = chka_q_cb01h;
  assign xhold_o_cb01h   = xhold_q_cb01h;
  assign c1hit_o_cb01h   = c1hit_q_cb01h;
  assign c2hit_o_cb01h   = c2hit_q_cb01h;
  assign c2id_o_cb01h    = c2id_q_cb01h;
  assign c2par_o_cb01h   = c2par_q_cb01h;
  assign c2first_o_cb01h = c2fst_q_cb01h;
  assign c2final_o_cb01h = c2fin_q_cb01h;

  // ---- Assertions ----
  // The drain never applies to X's or M's slot (P7: D's check hold).
  `CCV_ASSERT(syu_bar_cnt_apply_x, !(dac_cb01h && fxv_cb00h && fxsl_cb00h == dtsl_q_cb01h))
  // No entry, n = 0 bit, check bit or slot changes under a closed gate.
  logic [NE-1:0] ex_cb01h;
  logic [NS-1:0] sx_cb01h, ox_cb01h;
  always_comb begin
    for (int e = 0; e < NE; e++)
      ex_cb01h[e] = !een_cb01h[e] && ((n_n_cb01h[CW*e +: CW] != n_q_cb01h[CW*e +: CW]) ||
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
  end
  `CCV_ASSERT(syu_bar_cnt_lead, ex_cb01h == '0 && sx_cb01h == '0 && ox_cb01h == '0)
  // C1 and C2 likewise.
  `CCV_ASSERT(syu_bar_cnt_clead, c1_en_cb01h || !c1v_n_cb01h)

endmodule

`undef CCV_CLK
`undef CCV_RST
