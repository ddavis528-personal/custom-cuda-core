// test/miu/rec_tb.cpp's top: miu_rec, its NG record groups (miu_rec_rg;
// MA revs 572, 573: four groups at 80 records, one at 8) and the MQ entries' send state
// (miu_snd, one instance an entry, its index tied at the instance), wired as
// the ccv_miu top will wire them (MA-53, MI-85; MA revs 312 and 314). Wires
// only: every port of either is the other's or the bench's. Its ports keep
// the shape of the unsplit miu_rec's, so the bench reads one entry's request
// as it read one record's, plus the A1 entry (re) each spend names, and
// each entry's sent bits (snt_dbg); but the query's lanes come from each
// group (qm, NG copies, zero but the query's record's group), which their
// reader ORs, here the bench, as miu_snd ORs the groups' failed lanes. dn
// and the copy are the groups' records put back in record order. miu_rec
// keeps the preselections and hands each group its copy (ps, pv), from which
// the group takes its spends' records; each group takes its own records' frees.
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_q
module rec_top #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT,
  parameter  int NL = ccv_params_pkg::CCV_WARP_LANES,
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS,
  parameter  int NA = ccv_params_pkg::CCV_MIU_PIPES,   // miu_a2's failure ports
  localparam int NF = NA + 2,   // the bench's failure ports: 0 miu_pass's tx, 1 its tx1, 2.. miu_a2's pd
  parameter  int NB = ccv_params_pkg::CCV_MIU_PIPES,
  parameter  int NQ = ccv_params_pkg::CCV_MIU_PIPES,
  parameter  int NG = NR > 8 ? 4 : 1,   // MA rev 573: no split at 8 records
  parameter  int AW = 41,
  parameter  int HW = ccv_prov_pkg::CCV_P_W_ROB_TAG + 2 + ccv_prov_pkg::CCV_P_W_RS_IDX +
                      ccv_prov_pkg::CCV_P_W_PHYS_REG + ccv_params_pkg::CCV_W_PHYS_POS +
                      ccv_prov_pkg::CCV_P_W_PHYS_PRED + NL,   // miu_rec's default, 64
  parameter  int XA = ccv_params_pkg::CCV_W_CHWIDTH + NS + 3,
  localparam int LB = 7,
  localparam int CP = HW + XA + NL*LB,
  localparam int LW = $clog2(NL),
  localparam int RW = $clog2(NR),
  localparam int TW = RW + LW,
  localparam int EW = $clog2(NE),
  localparam int NRG = NR / NG,
  localparam int CH = HW + XA
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  input  logic [NS-1:0]      rq_cm00h,
  input  logic [NS*EW-1:0]   re_cm00h,
  input  logic [NS-1:0]      rr_cm01h,
  output logic [NS-1:0]      rge_cm02h,
  input  logic [NS-1:0]      av_cm01h,
  input  logic [NS*EW-1:0]   ae_cm01h,
  input  logic [NS*NL-1:0]   am_cm01h,
  input  logic [NS*NL*AW-1:0] vl_cm01h,
  output logic [NS*RW-1:0]   ar_cm01h,
  input  logic [NE*HW-1:0]   hi_cm01h,
  input  logic [NE*XA-1:0]   xa_cm01h,
  input  logic [NS*NL*LB-1:0] lo_cm01h,
  output logic [NR*CP-1:0]   cp_cm02h,
  output logic [NE-1:0]      rf_cm02h,
  output logic [NE*AW-1:0]   va_cm02h,
  output logic [NE*TW-1:0]   rt_cm02h,
  output logic [NE-1:0]      rm_cm02h,
  output logic [NE*AW-1:0]   vn_cm02h,
  output logic [NE*TW-1:0]   tn_cm02h,
  output logic [NE-1:0]      p1_cm02h,
  output logic [NE*AW-1:0]   va1_cm02h,
  output logic [NE*TW-1:0]   rt1_cm02h,
  output logic [NE-1:0]      pn1_cm02h,
  output logic [NE*AW-1:0]   vn1_cm02h,
  output logic [NE*TW-1:0]   tn1_cm02h,
  input  logic               pk_cm01h,
  input  logic [EW-1:0]      pe_cm01h,
  input  logic [NF-1:0]      fv_cm00h,   // split to the modules' ports by source below (MA 705 (f))
  input  logic [NF*TW-1:0]   ft_cm01h,
  input  logic [NB-1:0]      bv_cm00h,
  input  logic [NB*TW-1:0]   bt_cm01h,
  input  logic [NQ-1:0]      qv_cm00h,
  input  logic [NQ*TW-1:0]   qt_cm01h,
  output logic [NG*NQ*NL-1:0] qm_cm03h,   // by group: the reader ORs them
  output logic [NR-1:0]      dn_cm02h,
  output logic [NR*EW-1:0]   re_cm02h,
  input  logic [NR-1:0]      fr_cm01h,
  // MA-54's early free: each entry's done (ed), miu_mq's free back (fq).
  output logic [NE-1:0]      ed_cm02h,
  input  logic [NE-1:0]      fq_cm01h,
  // The bench's view of each entry's sent bits (a test top's hierarchical
  // read, not a port of miu_snd): a failure's clear is otherwise seen at the
  // ports only where it changes a later pick.
  output logic [NE*NL-1:0]   snt_dbg
);

  logic [NE-1:0]    mv;
  logic [NE*TW-1:0] mt;
  logic [NE*NL-1:0] ml;
  logic [NE*TW-1:0] mt1;
  logic [NE*NL-1:0] ml1;
  logic [NE-1:0]    fe;

  logic [NR*CH-1:0] cph;
  localparam int QI = NR / NS > 1 ? $clog2(NR / NS) : 1;
  logic [NG*NS*QI-1:0] psg;
  logic [NG*NS-1:0]    pvg;
  miu_rec #(.NS(NS), .NR(NR), .NL(NL), .NE(NE), .NA(NA), .NG(NG), .HW(HW), .XA(XA)) u_rec (
    .miu_core_clk, .rst_n,
    .rq_cm00h, .rr_cm01h, .rge_cm02h,
    .av_cm01h, .ae_cm01h, .ar_cm01h, .ps_cm00h(psg), .pv_cm00h(pvg), .hi_cm01h, .xa_cm01h,
    .fva_cm00h(fv_cm00h[NF-1:2]), .fta_cm01h(ft_cm01h[NF*TW-1:2*TW]),
    .fvp_cm00h(fv_cm00h[0]), .ftp_cm01h(ft_cm01h[0 +: TW]),
    .fvp1_cm00h(fv_cm00h[1]), .ftp1_cm01h(ft_cm01h[TW +: TW]),
    .fe_cm02h(fe),
    .re_cm02h, .fr_cm01h, .cp_cm02h(cph)
  );

  logic [NG*NE*NL-1:0] flg;
  for (genvar g = 0; g < NG; g++) begin : g_rg
    logic [NRG*NL*LB-1:0] cl;
    for (genvar i = 0; i < NRG; i++) begin : g_r
      assign cp_cm02h[(g*NRG + i)*CP +: NL*LB] = cl[i*NL*LB +: NL*LB];
    end
    miu_rec_rg #(.NS(NS), .NR(NR), .NL(NL), .NE(NE), .NA(NA), .NB(NB), .NQ(NQ), .NG(NG), .GI(g)) u_rg (
      .miu_core_clk, .rst_n,
      .rq_cm00h, .ps_cm00h(psg[g*NS*QI +: NS*QI]), .pv_cm00h(pvg[g*NS +: NS]),
      .av_cm01h, .ae_cm01h, .am_cm01h, .lo_cm01h,
      .mv_cm01h(mv), .mt_cm02h(mt), .ml_cm02h(ml), .mt1_cm02h(mt1), .ml1_cm02h(ml1),
      .fva_cm00h(fv_cm00h[NF-1:2]), .fta_cm01h(ft_cm01h[NF*TW-1:2*TW]),
      .fvp_cm00h(fv_cm00h[0]), .ftp_cm01h(ft_cm01h[0 +: TW]),
      .fvp1_cm00h(fv_cm00h[1]), .ftp1_cm01h(ft_cm01h[TW +: TW]),
      .bv_cm00h, .bt_cm01h, .qv_cm00h, .qt_cm01h,
      .qm_cm03h(qm_cm03h[g*NQ*NL +: NQ*NL]),
      .fl_cm03h(flg[g*NE*NL +: NE*NL]),
      .dn_cm02h(dn_cm02h[g*NRG +: NRG]), .fr_cm01h(fr_cm01h[g*NRG +: NRG]), .cl_cm02h(cl)
    );
  end
  for (genvar r = 0; r < NR; r++) begin : g_cp
    assign cp_cm02h[r*CP + NL*LB +: CH] = cph[r*CH +: CH];
  end

  // A leaving load has an active lane (its record's dn waits on a back):
  // miu_rec's check before the split, kept for every slot here.
  logic rst_q;
  always_ff @(posedge miu_core_clk) rst_q <= !rst_n;
  logic [NS-1:0] am_nz;
  always_comb
    for (int k = 0; k < NS; k++) am_nz[k] = |am_cm01h[k*NL +: NL];
  `CCV_ASSERT(av_act, rst_q || (av_cm01h & ~am_nz) == '0)

  for (genvar e = 0; e < NE; e++) begin : g_snd
    logic [NG*NL-1:0] flo;   // entry e's failed lanes from each group
    for (genvar g = 0; g < NG; g++) begin : g_g
      assign flo[g*NL +: NL] = flg[(g*NE + e)*NL +: NL];
    end
    miu_snd #(.NS(NS), .NR(NR), .NL(NL), .NE(NE), .NG(NG), .AW(AW)) u_snd (
      .miu_core_clk, .rst_n,
      .ix_cm00h(EW'(e)),
      .rq_cm00h, .re_cm00h, .av_cm01h, .am_cm01h, .vl_cm01h, .ar_cm01h,
      .rf_cm02h(rf_cm02h[e]), .va_cm02h(va_cm02h[e*AW +: AW]), .rt_cm02h(rt_cm02h[e*TW +: TW]),
      .rm_cm02h(rm_cm02h[e]), .vn_cm02h(vn_cm02h[e*AW +: AW]), .tn_cm02h(tn_cm02h[e*TW +: TW]),
      .pk_cm01h, .pe_cm01h,
      .mv_cm02h(mv[e]), .mt_cm02h(mt[e*TW +: TW]), .ml_cm02h(ml[e*NL +: NL]),
      .mt1_cm02h(mt1[e*TW +: TW]), .ml1_cm02h(ml1[e*NL +: NL]),
      .p1_cm02h(p1_cm02h[e]), .va1_cm02h(va1_cm02h[e*AW +: AW]), .rt1_cm02h(rt1_cm02h[e*TW +: TW]),
      .pn1_cm02h(pn1_cm02h[e]), .vn1_cm02h(vn1_cm02h[e*AW +: AW]), .tn1_cm02h(tn1_cm02h[e*TW +: TW]),
      .fe_cm01h(fe[e]), .fl_cm02h(flo),
      .fr_cm01h, .dn_cm02h(ed_cm02h[e]), .fq_cm01h(fq_cm01h[e])
    );
    assign snt_dbg[e*NL +: NL] = u_snd.snt_q_cm02h;
  end

endmodule
`undef CCV_CLK
`undef CCV_RST
