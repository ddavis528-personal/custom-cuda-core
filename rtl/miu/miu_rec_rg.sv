//===-- miu_rec_rg.sv - MIU memop records: one record group ----------------===//
//
// Spec: CCV per-block architecture specs, MIU tab, "Slice 2: loads off the
//       hit path"; the record split (MA's ruling on MI-205, MA rev 572,
//       which replaces the lane split of rev 570): miu_rec's records are held
//       by NG record groups, NG instances of this module (GI the group, its
//       records R0 = GI*NRG to R0+NRG-1, all lanes), beside miu_rec, which
//       keeps what is per record and not per lane (reservations, the target
//       choice's outputs, the entries' failure valids fe, re, the copy's
//       echo and A1 bits).
//
// Why by record: a record's every enable (its write, free, a mark, back or
// failure naming it) touches only that record's lanes, so each gate is the
// unsplit miu_rec's and changes as often (a lane split gated a quarter of
// the lanes on the same enables; MI-205). Per record outputs concatenate
// (dn, cl). The two outputs indexed by entry or port, the failed lanes by
// entry (fl) and the query's lanes (qm), are this group's records' and zero
// otherwise; their readers OR the NG groups (miu_snd's fl input, the query's
// reader; MA signs +1 NGD there).
//
// miu_rec keeps the preselections and hands each group a keep copy; the
// group takes the k-th spending slot's record from them into its own
// flops, so every enable is its own flop's (CG-5), and decodes them for its
// own records only (MI-206: repeating the whole choice in each group put
// its control flops past the module's 2%; taking miu_rec's targets made
// each record's write enable an input's). It holds each of its records' MQ
// entry by number (eno, EW bits), from which it decodes a mark's record and
// each failure port's entry. Both reads are one-hot selects (one mark a
// cycle; a failure tag names one record).
//
// The rules, as miu_rec states them in full: leaders start as the lane
// itself (set at the free), an entry's mark gives its lanes leader L, a
// failure of {record, L} names the lanes whose leader is L and not back, a
// response marks back on {record, L}'s lanes, a query reads {record, L}'s
// lanes not back a cycle on, and a record is complete when its lanes back
// equal its active lanes.
//
// Stages (tags _cmNNh, miu_rec's count): the A1 spend and the preselections
// at 00, the A2 flops and every other input at 01, the state at 02, the query's lanes and the
// failed lanes out at 03. Inputs are other modules' flops; every enable
// comes from this module's own flops (CG-5); every output comes straight
// from a flop.
//
// The reference: test/miu/rec_tb.cpp holds miu_rec, its NG groups and the
// entries' miu_snd (test/miu/rec_top.sv) to the value model of the rules.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h

module miu_rec_rg #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                                   // slots, 4
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT,                         // records, 8
  parameter  int NL = ccv_params_pkg::CCV_WARP_LANES,                                  // lanes, 32
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int NA = ccv_params_pkg::CCV_MIU_PIPES,                                   // miu_a2's failure ports (its pd), 4
  parameter  int NB = ccv_params_pkg::CCV_MIU_PIPES,                                   // back ports, 4
  parameter  int NQ = ccv_params_pkg::CCV_MIU_PIPES,                                   // query ports, 4
  parameter  int NG = 4,                                                               // record groups (MA rev 572)
  parameter  int GI = 0,                                                               // this group
  localparam int NRG = NR / NG,                                                        // its records, 20 at 80
  localparam int R0 = GI * NRG,                                                        // its first
  localparam int NF = NA + 2,                                                          // failure ports: miu_a2's NA, miu_pass's tx and tx1
  localparam int LW = $clog2(NL),
  localparam int RW = $clog2(NR),
  localparam int TW = RW + LW,                                                         // a tag {record, L}
  localparam int EW = $clog2(NE),
  localparam int LB = 7,                                                               // a lane's address [6:0]
  localparam int QN = NR / NS,                                                         // records a preselection quarter holds
  localparam int QI = QN > 1 ? $clog2(QN) : 1
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  // ---- A1 and A2: the target choice and the write -------------------------
  input  logic [NS-1:0]      rq_cm00h,      // slot k's load spends one
  input  logic [NS*QI-1:0]   ps_cm00h,      // miu_rec's preselections, its keep copy for this group,
  input  logic [NS-1:0]      pv_cm00h,      //   and their valids (quarter q's record, in q)
  input  logic [NS-1:0]      av_cm01h,      // slot k's load leaves the hit path
  input  logic [NS*EW-1:0]   ae_cm01h,      //   its MQ entry
  input  logic [NS*NL-1:0]   am_cm01h,      //   its active lanes
  input  logic [NS*NL*LB-1:0] lo_cm01h,     //   its lanes' address [6:0]
  // ---- the entries' marks (miu_snd's): a cycle ahead, then tag and lanes ---
  input  logic [NE-1:0]      mv_cm01h,
  input  logic [NE*TW-1:0]   mt_cm02h,      // {record, L}, zero where no mark stands
  input  logic [NE*NL-1:0]   ml_cm02h,      // its lanes, zero likewise
  input  logic [NE*TW-1:0]   mt1_cm02h,     // a pick's second line (cap 2, MA 627): its {record, L}
  input  logic [NE*NL-1:0]   ml1_cm02h,     //   and lanes, zero likewise
  // ---- outcomes, by tag: each valid leads its tag by a cycle ---------------
  // failures, as miu_rec's (MA 705 (f): one port a source, each a whole net at one lag)
  input  logic [NA-1:0]      fva_cm00h,     // miu_a2's pd: a pass dropped at A2, one a slot
  input  logic [NA*TW-1:0]   fta_cm01h,     //   their tags (its pdt)
  input  logic               fvp_cm00h,     // miu_pass's tx: a pick missed the TLB
  input  logic [TW-1:0]      ftp_cm01h,     //   its tag (tt_cm04h)
  input  logic               fvp1_cm00h,    // miu_pass's tx1: a pair's way 1 failed
  input  logic [TW-1:0]      ftp1_cm01h,    //   its tag (tt1_cm04h)
  input  logic [NB-1:0]      bv_cm00h,
  input  logic [NB*TW-1:0]   bt_cm01h,
  input  logic [NQ-1:0]      qv_cm00h,
  input  logic [NQ*TW-1:0]   qt_cm01h,
  output logic [NQ*NL-1:0]   qm_cm03h,      // the query's lanes, a cycle on; zero for another group's record
  // ---- the failed lanes of this group's records, to the entries (miu_snd's fl)
  output logic [NE*NL-1:0]   fl_cm03h,
  // ---- the records ----------------------------------------------------------
  output logic [NRG-1:0]     dn_cm02h,      // this group's records: active lanes all back
  input  logic [NRG-1:0]     fr_cm01h,      // this group's records freed (miu_late's completion)
  output logic [NRG*NL*LB-1:0] cl_cm02h    // this group's records: the copy's lane addresses
);

  if (NR < NS || NR % NS != 0 || NR % 4 != 0 || (1 << LW) != NL || NR > (1 << RW) ||
      NR % NG != 0 || GI >= NG) begin : g_chk
    $error("miu_rec_rg: %0d records for %0d slots, %0d lanes, %0d groups", NR, NS, NL, NG);
  end

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- The records' control (a few flops each, outside the gates) ---------
  logic [NRG-1:0] al_q_cm02h;          // this group's records: allocated
  logic [NRG-1:0] fr_q_cm02h;          //   freed last cycle
  logic [NS*NRG-1:0] tg_cm01h;         // slot k's target is record R0+i, one-hot
  // This group's records (index i, record R0+i):
  logic [NRG*EW-1:0] eno_q_cm02h;      // the MQ entry
  logic [NRG*NL-1:0] act_q_cm02h;
  logic [NRG*NL-1:0] bk_q_cm02h;
  logic [NRG*NL*LW-1:0] ld_q_cm02h;    // each lane's leader
  logic [NRG-1:0] dn_q_cm02h;          // complete

  // ---- The targets ---------------------------------------------------------
  // miu_rec keeps the preselections (one free record a quarter, refilled
  // from every record's allocated bit) and hands each group a keep copy; the
  // group makes only the last step, the k-th spending slot taking the k-th
  // valid preselection, into its own flops, so its records' write enables
  // are its own flops' (CG-5), the same records as miu_rec's ar.
  localparam int CW = $clog2(NR + 1);
  logic [NS*RW-1:0] tgb_q_cm01h;       // slot k's target record (A2)
  logic [NS-1:0]    tgv_q_cm01h;       // slot k spent last cycle
  logic [NS*RW-1:0] tgb_d_cm00h;
  always_comb begin
    logic [NS*NS-1:0] sk, qk;
    for (int k = 0; k < NS; k++) begin
      logic [CW-1:0] n;
      n = '0;
      for (int i = 0; i < k; i++) n = n + CW'(rq_cm00h[i]);
      for (int j = 0; j < NS; j++) sk[k*NS + j] = rq_cm00h[k] && n == CW'(j);
    end
    for (int q = 0; q < NS; q++) begin
      logic [CW-1:0] n;
      n = '0;
      for (int i = 0; i < q; i++) n = n + CW'(pv_cm00h[i]);
      for (int j = 0; j < NS; j++) qk[q*NS + j] = pv_cm00h[q] && n == CW'(j);
    end
    for (int k = 0; k < NS; k++) begin
      tgb_d_cm00h[k*RW +: RW] = '0;
      for (int q = 0; q < NS; q++)
        tgb_d_cm00h[k*RW +: RW] |= {RW{|(sk[k*NS +: NS] & qk[q*NS +: NS])}} &
                                   (RW'(q*QN) + RW'(ps_cm00h[q*QI +: QI]));
    end
  end
  // Written every cycle (within the 2%).
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      tgb_q_cm01h <= '0;
      tgv_q_cm01h <= '0;
    end else begin
      tgb_q_cm01h <= tgb_d_cm00h;
      tgv_q_cm01h <= rq_cm00h;
    end
  end
  always_comb
    for (int k = 0; k < NS; k++)
      for (int i = 0; i < NRG; i++)
        tg_cm01h[k*NRG + i] = tgv_q_cm01h[k] && tgb_q_cm01h[k*RW +: RW] == RW'(R0 + i);

  // ---- Allocation ------------------------------------------------------------
  logic [NRG-1:0] an_cm01h;
  always_comb begin
    an_cm01h = '0;
    for (int k = 0; k < NS; k++)
      if (av_cm01h[k]) an_cm01h |= tg_cm01h[k*NRG +: NRG];
  end
  logic [NRG-1:0] al_d_cm01h;
  assign al_d_cm01h = (al_q_cm02h & ~fr_q_cm02h) | an_cm01h;

  // ---- The input ports' flops ------------------------------------------------
  // The failure ports as one list (wires, no logic): port 0 miu_pass's tx,
  // 1 its tx1, 2 to NF-1 miu_a2's pd, the order the unsplit port had (MA 705
  // (f) split it by source; its two spare ports, tied low, are gone).
  logic [NF-1:0]    fv_cm00h;
  logic [NF*TW-1:0] ft_cm01h;
  assign fv_cm00h = {fva_cm00h, fvp1_cm00h, fvp_cm00h};
  assign ft_cm01h = {fta_cm01h, ftp1_cm01h, ftp_cm01h};
  logic [NF-1:0] fv_q_cm01h, fv_q_cm02h;
  logic [NRG*NF-1:0] fm_q_cm02h;       // port j names record R0+i, one-hot
  (* keep *) logic [NF*LW-1:0] ftl_q_cm02h, ftn_q_cm02h;
  logic [NB-1:0] bv_q_cm01h, bv_q_cm02h;
  (* keep *) logic [NRG*NB-1:0] bm_q_cm02h;  // back port j names record R0+i: the leaders' read
  (* keep *) logic [NRG*NB-1:0] bmk_q_cm02h; //   its copy for the back bits
  (* keep *) logic [NB*LW-1:0] btl_q_cm02h, btn_q_cm02h;
  logic [NQ-1:0] qv_q_cm01h, qv_q_cm02h;  (* keep *) logic [NQ*RW-1:0] qtr_q_cm02h;
  logic [NQ-1:0] qg_q_cm02h;           // port j's query names this group's record
  (* keep *) logic [NQ*LW-1:0] qtl_q_cm02h, qtn_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      fv_q_cm01h <= '0; bv_q_cm01h <= '0; qv_q_cm01h <= '0;
    end else begin
      fv_q_cm01h <= fv_cm00h; bv_q_cm01h <= bv_cm00h; qv_q_cm01h <= qv_cm00h;
    end
  end
  logic ft_en_cm02h, bt_en_cm02h, qt_en_cm02h;
  assign ft_en_cm02h = (|fv_q_cm01h) || (|fv_q_cm02h) || rst_r01h;
  assign bt_en_cm02h = (|bv_q_cm01h) || (|bv_q_cm02h) || rst_r01h;
  assign qt_en_cm02h = (|qv_q_cm01h) || (|qv_q_cm02h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (ft_en_cm02h) begin
      for (int j = 0; j < NF; j++) begin
        for (int i = 0; i < NRG; i++)
          fm_q_cm02h[i*NF + j] <= !rst_r01h && fv_q_cm01h[j] && ft_cm01h[j*TW + LW +: RW] == RW'(R0 + i);
        ftl_q_cm02h[j*LW +: LW] <= ft_cm01h[j*TW +: LW];
        ftn_q_cm02h[j*LW +: LW] <= ~ft_cm01h[j*TW +: LW];
      end
      fv_q_cm02h <= rst_r01h ? '0 : fv_q_cm01h;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (bt_en_cm02h) begin
      for (int j = 0; j < NB; j++) begin
        for (int i = 0; i < NRG; i++) begin
          bm_q_cm02h[i*NB + j]  <= !rst_r01h && bv_q_cm01h[j] && bt_cm01h[j*TW + LW +: RW] == RW'(R0 + i);
          bmk_q_cm02h[i*NB + j] <= !rst_r01h && bv_q_cm01h[j] && bt_cm01h[j*TW + LW +: RW] == RW'(R0 + i);
        end
        btl_q_cm02h[j*LW +: LW] <= bt_cm01h[j*TW +: LW];
        btn_q_cm02h[j*LW +: LW] <= ~bt_cm01h[j*TW +: LW];
      end
      bv_q_cm02h <= rst_r01h ? '0 : bv_q_cm01h;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (qt_en_cm02h) begin
      for (int j = 0; j < NQ; j++) begin
        qtr_q_cm02h[j*RW +: RW] <= qt_cm01h[j*TW + LW +: RW];
        qg_q_cm02h[j] <= !rst_r01h && qv_q_cm01h[j] &&
                         qt_cm01h[j*TW + LW +: RW] >= RW'(R0) &&
                         {1'b0, qt_cm01h[j*TW + LW +: RW]} < (RW+1)'(R0 + NRG);  // a bit wider: R0 + NRG is NR for the last group
        qtl_q_cm02h[j*LW +: LW] <= qt_cm01h[j*TW +: LW];
        qtn_q_cm02h[j*LW +: LW] <= ~qt_cm01h[j*TW +: LW];
      end
      qv_q_cm02h <= rst_r01h ? '0 : qv_q_cm01h;
    end
  end

  // ---- The marks -----------------------------------------------------------------
  // One entry marks a cycle (mv one-hot): its number, then the allocated
  // record that holds it.
  logic          mqv_d_cm01h;
  logic [RW-1:0] mqr_d_cm01h;
  always_comb begin
    logic [EW-1:0] me;
    me = '0;
    for (int e = 0; e < NE; e++) me |= {EW{mv_cm01h[e]}} & EW'(e);
    mqv_d_cm01h = 1'b0;
    mqr_d_cm01h = '0;
    for (int i = 0; i < NRG; i++) begin
      logic m;
      m = (|mv_cm01h) && al_q_cm02h[i] && eno_q_cm02h[i*EW +: EW] == me;
      mqv_d_cm01h |= m;
      mqr_d_cm01h |= {RW{m}} & RW'(i);
    end
  end
  logic          mqv_q_cm02h;
  logic [RW-1:0] mqr_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      mqv_q_cm02h <= 1'b0;
      mqr_q_cm02h <= '0;
    end else begin
      mqv_q_cm02h <= mqv_d_cm01h;
      mqr_q_cm02h <= mqr_d_cm01h;
    end
  end
  logic [NRG-1:0] mq_cm02h;
  always_comb
    for (int i = 0; i < NRG; i++) mq_cm02h[i] = mqv_q_cm02h && mqr_q_cm02h == RW'(i);
  // A pick marks up to two lines (cap 2, MA 627), each its own L and lanes;
  // the lines differ, so no lane is in both (mark_disjoint), and neither
  // mark's select defers to the other.
  logic [LW-1:0]  mll_cm02h, mll1_cm02h;   // the marks' L
  logic [NL-1:0]  mm_cm02h, mm1_cm02h;     //   and their lanes
  always_comb begin
    mll_cm02h = '0; mm_cm02h = '0; mll1_cm02h = '0; mm1_cm02h = '0;
    for (int e = 0; e < NE; e++) begin
      mll_cm02h  |= mt_cm02h[e*TW +: LW];
      mm_cm02h   |= ml_cm02h[e*NL +: NL];
      mll1_cm02h |= mt1_cm02h[e*TW +: LW];
      mm1_cm02h  |= ml1_cm02h[e*NL +: NL];
    end
  end

  // ---- Failed and back lanes (miu_rec's rules, this group's records) -----------
  // A failure names one record, so its lanes are compared once, on the
  // leaders and back bits of the record its tag names, and gathered to the
  // entries by port. The port's entry: the named record's number, if
  // allocated.
  logic [NF*NL-1:0] fpl_cm02h;        // port j's failed lanes
  logic [NF*NE-1:0]  fpe_cm02h;        // port j's record is entry e's, allocated
  always_comb
    for (int j = 0; j < NF; j++) begin
      logic [NL*LW-1:0] d;
      logic [NL-1:0] k;
      logic [LW-1:0] t, tn;
      logic [EW-1:0] pe;
      logic pa;
      d = '0; k = '0; pe = '0; pa = 1'b0;
      for (int i = 0; i < NRG; i++) begin
        logic m;
        m = fm_q_cm02h[i*NF + j];
        for (int l = 0; l < NL; l++) begin
          d[l*LW +: LW] |= {LW{m}} & ld_q_cm02h[(i*NL + l)*LW +: LW];
          k[l] |= m && bk_q_cm02h[i*NL + l];
        end
        pe |= {EW{m && al_q_cm02h[i]}} & eno_q_cm02h[i*EW +: EW];
        pa |= m && al_q_cm02h[i];
      end
      for (int e = 0; e < NE; e++) fpe_cm02h[j*NE + e] = pa && pe == EW'(e);
      t  = ftl_q_cm02h[j*LW +: LW];
      tn = ftn_q_cm02h[j*LW +: LW];
      for (int l = 0; l < NL; l++)
        fpl_cm02h[j*NL + l] = &((d[l*LW +: LW] & t) | (~d[l*LW +: LW] & tn)) && !k[l];
    end
  // A back names one record a port: its lanes' leaders are read once, by
  // the port's record, and compared once with the port's L.
  logic [NB*NL-1:0] bpl_cm02h;        // port j's lanes whose leader is its L
  always_comb
    for (int j = 0; j < NB; j++) begin
      logic [NL*LW-1:0] d;
      logic [LW-1:0] t, tn;
      d = '0;
      for (int i = 0; i < NRG; i++)
        for (int l = 0; l < NL; l++)
          d[l*LW +: LW] |= {LW{bm_q_cm02h[i*NB + j]}} & ld_q_cm02h[(i*NL + l)*LW +: LW];
      t  = btl_q_cm02h[j*LW +: LW];
      tn = btn_q_cm02h[j*LW +: LW];
      for (int l = 0; l < NL; l++)
        bpl_cm02h[j*NL + l] = &((d[l*LW +: LW] & t) | (~d[l*LW +: LW] & tn));
    end
  logic [NRG*NL-1:0] bk_m_cm02h;
  always_comb
    for (int i = 0; i < NRG; i++)
      for (int l = 0; l < NL; l++) begin
        logic b;
        b = 1'b0;
        for (int j = 0; j < NB; j++) b |= bmk_q_cm02h[i*NB + j] && bpl_cm02h[j*NL + l];
        bk_m_cm02h[i*NL + l] = b && !bk_q_cm02h[i*NL + l];
      end

  // ---- The records ------------------------------------------------------------
  // Each record's write and free under its gate with its state.
  logic [NRG-1:0] wr_cm01h;            // record R0+i is a slot's target
  always_comb begin
    wr_cm01h = '0;
    for (int k = 0; k < NS; k++) wr_cm01h |= tg_cm01h[k*NRG +: NRG];
  end
  logic [NRG*NL*LB-1:0] cl_q_cm02h;
  for (genvar i = 0; i < NRG; i++) begin : g_rec
    logic wr_en_cm01h;
    assign wr_en_cm01h = wr_cm01h[i];
    logic [NL-1:0]    ad_cm01h;
    logic [EW-1:0]    ed_cm01h;
    logic [NL*LB-1:0] cd_cm01h;
    always_comb begin
      ad_cm01h = '0; ed_cm01h = '0; cd_cm01h = '0;
      for (int k = 0; k < NS; k++) begin
        ad_cm01h |= {NL{tg_cm01h[k*NRG + i]}} & am_cm01h[k*NL +: NL];
        ed_cm01h |= {EW{tg_cm01h[k*NRG + i]}} & ae_cm01h[k*EW +: EW];
        cd_cm01h |= {NL*LB{tg_cm01h[k*NRG + i]}} & lo_cm01h[k*NL*LB +: NL*LB];
      end
    end
    // Allocated shares the gate, as in miu_rec.
    logic rw_en_cm01h;
    assign rw_en_cm01h = wr_en_cm01h || fr_q_cm02h[i] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (rw_en_cm01h) begin
        act_q_cm02h[i*NL +: NL] <= wr_en_cm01h ? ad_cm01h : '0;
        eno_q_cm02h[i*EW +: EW] <= wr_en_cm01h ? ed_cm01h : '0;
        al_q_cm02h[i] <= !rst_r01h && al_d_cm01h[i];
      end
    end
    // The copy's lane addresses: written with the target.
    always_ff @(posedge miu_core_clk) begin
      if (wr_en_cm01h) cl_q_cm02h[i*NL*LB +: NL*LB] <= cd_cm01h;
    end
    // The leaders: each lane its own (its lane number) from the free and the
    // reset; L where a mark names the record.
    logic ld_en_cm02h;
    assign ld_en_cm02h = fr_q_cm02h[i] || mq_cm02h[i] || rst_r01h;
    logic  lc_cm02h;
    assign lc_cm02h = fr_q_cm02h[i] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (ld_en_cm02h)
        for (int l = 0; l < NL; l++)
          ld_q_cm02h[(i*NL + l)*LW +: LW] <=
              ({LW{lc_cm02h}} & LW'(l)) |
              ({LW{!lc_cm02h && mm_cm02h[l]}} & mll_cm02h) |
              ({LW{!lc_cm02h && mm1_cm02h[l]}} & mll1_cm02h) |   // disjoint (mark_disjoint)
              ({LW{!lc_cm02h && !mm_cm02h[l] && !mm1_cm02h[l]}} & ld_q_cm02h[(i*NL + l)*LW +: LW]);
    end
    // Back and complete, under the record's one gate.
    logic bk_en_cm02h;
    assign bk_en_cm02h = (|bmk_q_cm02h[i*NB +: NB]) || fr_q_cm02h[i] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (bk_en_cm02h) begin
        bk_q_cm02h[i*NL +: NL] <= (fr_q_cm02h[i] || rst_r01h) ? '0
                                : bk_q_cm02h[i*NL +: NL] | bk_m_cm02h[i*NL +: NL];
        dn_q_cm02h[i] <= !rst_r01h && al_q_cm02h[i] && !fr_q_cm02h[i] &&
                         (bk_q_cm02h[i*NL +: NL] | bk_m_cm02h[i*NL +: NL]) == act_q_cm02h[i*NL +: NL];
      end
    end
  end

  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) fr_q_cm02h <= '0;
    else          fr_q_cm02h <= fr_cm01h;
  end

  // ---- The failed lanes out, by entry ---------------------------------------------
  // fe (miu_rec's output too, for every record) made here, for this group's
  // records, from the ports' first flops, the lanes' enable; fl a cycle on from the ports' failed lanes. The records
  // a port fails are ORed over the ports first, then each record's entry,
  // decoded from its flops off the tag's path, picks the entries.
  logic [NE-1:0] fe_q_cm02h, fe_d_cm01h;
  always_comb begin
    fe_d_cm01h = '0;
    for (int i = 0; i < NRG; i++) begin
      logic m;
      m = 1'b0;
      for (int j = 0; j < NF; j++) m |= fv_q_cm01h[j] && ft_cm01h[j*TW + LW +: RW] == RW'(R0 + i);
      for (int e = 0; e < NE; e++)
        fe_d_cm01h[e] |= m && al_q_cm02h[i] && eno_q_cm02h[i*EW +: EW] == EW'(e);
    end
  end
  logic fe_en_cm01h;
  assign fe_en_cm01h = ft_en_cm02h || (|fe_q_cm02h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (fe_en_cm01h) fe_q_cm02h <= rst_r01h ? '0 : fe_d_cm01h;
  end
  logic [NE*NL-1:0] fl_q_cm03h;
  for (genvar e = 0; e < NE; e++) begin : g_fl
    logic fl_en_cm02h;
    assign fl_en_cm02h = fe_q_cm02h[e] || (|fl_q_cm03h[e*NL +: NL]) || rst_r01h;
    logic [NL-1:0] fd_cm02h;
    always_comb begin
      fd_cm02h = '0;
      for (int j = 0; j < NF; j++)
        fd_cm02h |= {NL{fpe_cm02h[j*NE + e]}} & fpl_cm02h[j*NL +: NL];
    end
    always_ff @(posedge miu_core_clk) begin
      if (fl_en_cm02h) fl_q_cm03h[e*NL +: NL] <= fe_q_cm02h[e] && !rst_r01h ? fd_cm02h : '0;
    end
  end
  assign fl_cm03h = fl_q_cm03h;

  // ---- Queries: a tag's lanes, a cycle on (this group's records) ------------------
  logic [NQ*NL-1:0] qm_q_cm03h;
  for (genvar j = 0; j < NQ; j++) begin : g_q
    // Held until the port's next query, as before the split: written on a
    // query of this group's record, and cleared on another group's query if
    // it holds lanes, so the reader's OR over the groups holds the query's
    // group (a query of another group's record with zero held changes nothing).
    logic qm_en_cm02h;
    assign qm_en_cm02h = qg_q_cm02h[j] || (qv_q_cm02h[j] && (|qm_q_cm03h[j*NL +: NL])) || rst_r01h;
    logic [NL-1:0] qd_cm02h;
    always_comb begin
      logic [NL*LW-1:0] d;
      logic [NL-1:0] k;
      logic [LW-1:0] t, tn;
      d = '0; k = '0;
      for (int i = 0; i < NRG; i++) begin
        logic m;
        m = qtr_q_cm02h[j*RW +: RW] == RW'(R0 + i);
        for (int l = 0; l < NL; l++) begin
          d[l*LW +: LW] |= {LW{m}} & ld_q_cm02h[(i*NL + l)*LW +: LW];
          k[l] |= m && bk_q_cm02h[i*NL + l];
        end
      end
      t  = qtl_q_cm02h[j*LW +: LW];
      tn = qtn_q_cm02h[j*LW +: LW];
      for (int l = 0; l < NL; l++)
        qd_cm02h[l] = &((d[l*LW +: LW] & t) | (~d[l*LW +: LW] & tn)) && !k[l];
    end
    always_ff @(posedge miu_core_clk) begin
      if (qm_en_cm02h) qm_q_cm03h[j*NL +: NL] <= qg_q_cm02h[j] && !rst_r01h ? qd_cm02h : '0;
    end
  end
  assign qm_cm03h = qm_q_cm03h;

  assign dn_cm02h = dn_q_cm02h;
  assign cl_cm02h = cl_q_cm02h;

  // ---- Checks --------------------------------------------------------------------
  `CCV_ASSERT(mv_one, rst_r01h || $countones(mv_cm01h) <= 1)
  `CCV_ASSERT(mark_disjoint, rst_r01h || (mm_cm02h & mm1_cm02h) == '0)
  // The stale reads ccv_miu.feedback.json declares at this module's ports,
  // each read a stage or more after its writer's flop: every one names a
  // record of this group in use (allocated), never one freed since.
  //   A failure (miu_a2's pd/pdt, miu_pass's tx/tx1): its pass's lanes are
  //   not back, so the record is not complete.
  //   A back (miu_rsp's bv/bt): its pass's data goes before the record is
  //   complete.
  //   A query (miu_hitq's qv/qt): its pass is at R1, so likewise.
  //   A free (miu_late's fr): of a complete record, once; it leaves the
  //   record the cycle after (al falls with fr's flop).
  // A tag or valid read staler than declared names a record freed since
  // (or none), and the lanes it fails, marks back or reads are another
  // memop's; a free read twice frees a record no longer allocated.
  logic [NRG-1:0] fl_bad_cm02h, bk_bad_cm02h;
  logic [NQ-1:0]  qy_bad_cm02h;
  always_comb begin
    for (int i = 0; i < NRG; i++) begin
      fl_bad_cm02h[i] = (|fm_q_cm02h[i*NF +: NF]) && !al_q_cm02h[i];
      bk_bad_cm02h[i] = (|bm_q_cm02h[i*NB +: NB]) && !al_q_cm02h[i];
    end
    for (int j = 0; j < NQ; j++) begin
      logic m;
      m = 1'b0;
      for (int i = 0; i < NRG; i++) m |= qtr_q_cm02h[j*RW +: RW] == RW'(R0 + i) && al_q_cm02h[i];
      qy_bad_cm02h[j] = qg_q_cm02h[j] && !m;
    end
  end
  `CCV_ASSERT(fail_live, rst_r01h || fl_bad_cm02h == '0)
  `CCV_ASSERT(back_live, rst_r01h || bk_bad_cm02h == '0)
  `CCV_ASSERT(query_live, rst_r01h || qy_bad_cm02h == '0)
  `CCV_ASSERT(free_live, rst_r01h || (fr_cm01h & ~al_q_cm02h) == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
