// test/miu/rec_tb.cpp's top: miu_rec and the MQ entries' send state
// (miu_snd, one instance an entry, its index tied at the instance), wired as
// the ccv_miu top will wire them (MA-53, MI-85; MA revs 312 and 314). Wires
// only: every port of either is the other's or the bench's. Its ports keep
// the shape of the unsplit miu_rec's, so the bench reads one entry's request
// as it read one record's, plus the A1 entry (re) each spend names, and
// each entry's sent bits (snt_dbg).
module rec_top #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT,
  parameter  int NL = ccv_params_pkg::CCV_WARP_LANES,
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS,
  parameter  int NF = 2 * ccv_params_pkg::CCV_MIU_PIPES,
  parameter  int NB = ccv_params_pkg::CCV_MIU_PIPES,
  parameter  int NQ = ccv_params_pkg::CCV_MIU_PIPES,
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
  localparam int EW = $clog2(NE)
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
  input  logic               pk_cm01h,
  input  logic [EW-1:0]      pe_cm01h,
  input  logic [NF-1:0]      fv_cm00h,
  input  logic [NF*TW-1:0]   ft_cm01h,
  input  logic [NB-1:0]      bv_cm00h,
  input  logic [NB*TW-1:0]   bt_cm01h,
  input  logic [NQ-1:0]      qv_cm00h,
  input  logic [NQ*TW-1:0]   qt_cm01h,
  output logic [NQ*NL-1:0]   qm_cm03h,
  output logic [NR-1:0]      dn_cm02h,
  output logic [NR*EW-1:0]   re_cm02h,
  input  logic [NR-1:0]      fr_cm01h,
  // The bench's view of each entry's sent bits (a test top's hierarchical
  // read, not a port of miu_snd): a failure's clear is otherwise seen at the
  // ports only where it changes a later pick.
  output logic [NE*NL-1:0]   snt_dbg
);

  logic [NE-1:0]    mv;
  logic [NE*TW-1:0] mt;
  logic [NE*NL-1:0] ml;
  logic [NE-1:0]    fe;
  logic [NE*NL-1:0] fl;

  miu_rec #(.NS(NS), .NR(NR), .NL(NL), .NE(NE), .NF(NF), .NB(NB), .NQ(NQ), .HW(HW), .XA(XA)) u_rec (
    .miu_core_clk, .rst_n,
    .rq_cm00h, .rr_cm01h, .rge_cm02h,
    .av_cm01h, .ae_cm01h, .am_cm01h, .ar_cm01h, .hi_cm01h, .xa_cm01h, .lo_cm01h,
    .mv_cm01h(mv), .mt_cm02h(mt), .ml_cm02h(ml),
    .fv_cm00h, .ft_cm01h, .bv_cm00h, .bt_cm01h, .qv_cm00h, .qt_cm01h, .qm_cm03h,
    .fe_cm02h(fe), .fl_cm03h(fl),
    .dn_cm02h, .re_cm02h, .fr_cm01h, .cp_cm02h
  );

  for (genvar e = 0; e < NE; e++) begin : g_snd
    miu_snd #(.NS(NS), .NR(NR), .NL(NL), .NE(NE), .AW(AW)) u_snd (
      .miu_core_clk, .rst_n,
      .ix_cm00h(EW'(e)),
      .rq_cm00h, .re_cm00h, .av_cm01h, .am_cm01h, .vl_cm01h, .ar_cm01h,
      .rf_cm02h(rf_cm02h[e]), .va_cm02h(va_cm02h[e*AW +: AW]), .rt_cm02h(rt_cm02h[e*TW +: TW]),
      .rm_cm02h(rm_cm02h[e]), .vn_cm02h(vn_cm02h[e*AW +: AW]), .tn_cm02h(tn_cm02h[e*TW +: TW]),
      .pk_cm01h, .pe_cm01h,
      .mv_cm02h(mv[e]), .mt_cm02h(mt[e*TW +: TW]), .ml_cm02h(ml[e*NL +: NL]),
      .fe_cm01h(fe[e]), .fl_cm02h(fl[e*NL +: NL]),
      .fr_cm01h
    );
    assign snt_dbg[e*NL +: NL] = u_snd.snt_q_cm02h;
  end

endmodule
