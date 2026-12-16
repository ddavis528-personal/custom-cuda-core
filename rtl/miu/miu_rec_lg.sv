//===-- miu_rec_lg.sv - MIU memop records: one lane group ------------------===//
//
// Spec: CCV per-block architecture specs, MIU tab, "Slice 2: loads off the
//       hit path"; the lane split (MA's ruling on MI-204 and IN-69, MA rev
//       570): miu_rec's records are held by NG lane groups, NG instances of
//       this module (GI the group), beside miu_rec, which keeps what is per
//       record and not per lane (reservations, the target choice's outputs,
//       the entries' failure valids fe, re, the copy's echo and A1 bits).
//
// Why by lane: everything per lane of a record (its leader, back and active
// bits, its address [6:0] in the copy, and the failure, back and query
// matches that read them) is independent across lanes, and every output is
// a concatenation over lanes: the failed lanes by entry (fl), the query's
// lanes (qm), the copy's lane addresses (cl). So a group needs no gather
// with the others and no added cycle (a record split would OR fl and qm
// across slices). The one cross-lane fact is completion: this group's lanes
// all back (dn), which miu_late ANDs over the groups at its input.
//
// Each group decides alone what it needs a cycle early, so every enable is
// its own flop's (CG-5): it makes the same target choice as miu_rec (the
// preselections, from rq, the allocated bits and the frees; the same
// inputs, so the same records), and holds each record's MQ entry by number
// (eno, EW bits), from which it decodes a mark's record and each failure
// port's entry (miu_rec's one-hot form, NE bits a record, would be 3200
// flops a group at 80 records). Both reads are one-hot selects (one mark a
// cycle; a failure tag names one record), so the number serves as the
// one-hot did.
//
// The rules, as miu_rec states them in full: leaders start as the lane
// itself (set at the free), an entry's mark gives its lanes leader L, a
// failure of {record, L} names the lanes whose leader is L and not back, a
// response marks back on {record, L}'s lanes, a query reads {record, L}'s
// lanes not back a cycle on, and the group is complete for a record when
// its lanes back equal its active lanes.
//
// Stages (tags _cmNNh, miu_rec's count): the A1 spend at 00, the A2 flops
// and every other input at 01, the state at 02, the query's lanes and the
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

module miu_rec_lg #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                                   // slots, 4
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT,                         // records, 8
  parameter  int NL = ccv_params_pkg::CCV_WARP_LANES,                                  // lanes, 32
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int NF = 2 * ccv_params_pkg::CCV_MIU_PIPES,                               // failure ports, 8
  parameter  int NB = ccv_params_pkg::CCV_MIU_PIPES,                                   // back ports, 4
  parameter  int NQ = ccv_params_pkg::CCV_MIU_PIPES,                                   // query ports, 4
  parameter  int NG = 4,                                                               // lane groups (MA rev 570)
  parameter  int GI = 0,                                                               // this group
  localparam int NLG = NL / NG,                                                        // its lanes, 8
  localparam int LW = $clog2(NL),
  localparam int RW = $clog2(NR),
  localparam int TW = RW + LW,                                                         // a tag {record, L}
  localparam int EW = $clog2(NE),
  localparam int LB = 7                                                                // a lane's address [6:0]
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  // ---- A1 and A2: the target choice and the write -------------------------
  input  logic [NS-1:0]      rq_cm00h,      // slot k's load spends one
  input  logic [NS-1:0]      av_cm01h,      // slot k's load leaves the hit path
  input  logic [NS*EW-1:0]   ae_cm01h,      //   its MQ entry
  input  logic [NS*NLG-1:0]  am_cm01h,      //   its active lanes, this group's
  input  logic [NS*NLG*LB-1:0] lo_cm01h,    //   its lanes' address [6:0], this group's
  // ---- the entries' marks (miu_snd's): a cycle ahead, then tag and lanes ---
  input  logic [NE-1:0]      mv_cm01h,
  input  logic [NE*TW-1:0]   mt_cm02h,      // {record, L}, zero where no mark stands
  input  logic [NE*NLG-1:0]  ml_cm02h,      // its lanes, this group's, zero likewise
  // ---- outcomes, by tag: each valid leads its tag by a cycle ---------------
  input  logic [NF-1:0]      fv_cm00h,
  input  logic [NF*TW-1:0]   ft_cm01h,
  input  logic [NB-1:0]      bv_cm00h,
  input  logic [NB*TW-1:0]   bt_cm01h,
  input  logic [NQ-1:0]      qv_cm00h,
  input  logic [NQ*TW-1:0]   qt_cm01h,
  output logic [NQ*NLG-1:0]  qm_cm03h,      // the query's lanes, this group's, a cycle on
  // ---- the failed lanes, this group's, to the entries (miu_snd's fl) ------
  output logic [NE*NLG-1:0]  fl_cm03h,
  // ---- the records ----------------------------------------------------------
  output logic [NR-1:0]      dn_cm02h,      // this group's active lanes all back
  input  logic [NR-1:0]      fr_cm01h,      // freed (miu_late's completion)
  output logic [NR*NLG*LB-1:0] cl_cm02h     // the copy's lane addresses, this group's
);

  if (NR < NS || NR % NS != 0 || NR % 4 != 0 || (1 << LW) != NL || NR > (1 << RW) ||
      NL % NG != 0 || GI >= NG) begin : g_chk
    $error("miu_rec_lg: %0d records for %0d slots, %0d lanes in %0d groups", NR, NS, NL, NG);
  end

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- The records' control (a few flops each, outside the gates) ---------
  logic [NR-1:0] al_q_cm02h;           // allocated
  logic [NR-1:0] fr_q_cm02h;           // freed last cycle
  logic [NS*RW-1:0] tgb_q_cm01h;       // slot k's target record (A2)
  logic [NS*NR-1:0] tg_cm01h;          //   decoded, one-hot
  logic [NS-1:0] tgv_q_cm01h;          // slot k spent last cycle
  logic [NR*EW-1:0] eno_q_cm02h;       // the MQ entry
  logic [NR*NLG-1:0] act_q_cm02h;
  logic [NR*NLG-1:0] bk_q_cm02h;
  logic [NR*NLG*LW-1:0] ld_q_cm02h;    // each lane's leader
  logic [NR-1:0] dn_q_cm02h;           // complete, this group's lanes

  // ---- The target choice (miu_rec's, made again here) ----------------------
  // The same preselections from the same inputs (rq, the allocated bits, the
  // frees, last cycle's targets), so the same record for each spending slot
  // as miu_rec puts on ar. miu_rec's rge holds the spends to its count;
  // a spend this group sees is one miu_rec allowed.
  localparam int CW = $clog2(NR + 1);
  localparam int QN = NR / NS;
  localparam int QI = QN > 1 ? $clog2(QN) : 1;
  logic [NS*QI-1:0] ps_q_cm00h;        // quarter q's preselected record, in q
  logic [NS-1:0]    pv_q_cm00h;        //   valid
  logic [NS*QI-1:0] ps_d_cm00h;
  logic [NS-1:0]    pv_d_cm00h;
  logic [NS*RW-1:0] psr_cm00h;
  logic [NS*RW-1:0] tgb_d_cm00h;
  logic [NR-1:0]    tgx_cm01h;         // last cycle's targets, for the refill
  always_comb begin
    logic [NR-1:0] fz;
    logic [NS*NS-1:0] sk, qk, dq;
    logic [NS-1:0] tk;
    for (int q = 0; q < NS; q++)
      psr_cm00h[q*RW +: RW] = RW'(q*QN) + RW'(ps_q_cm00h[q*QI +: QI]);
    fz = ~(al_q_cm02h & ~fr_q_cm02h) & ~tgx_cm01h;
    for (int k = 0; k < NS; k++) begin
      logic [CW-1:0] n;
      n = '0;
      for (int i = 0; i < k; i++) n = n + CW'(rq_cm00h[i]);
      for (int j = 0; j < NS; j++) sk[k*NS + j] = rq_cm00h[k] && n == CW'(j);
    end
    for (int q = 0; q < NS; q++) begin
      logic [CW-1:0] n;
      n = '0;
      for (int i = 0; i < q; i++) n = n + CW'(pv_q_cm00h[i]);
      for (int j = 0; j < NS; j++) qk[q*NS + j] = pv_q_cm00h[q] && n == CW'(j);
    end
    tk = '0;
    for (int k = 0; k < NS; k++) begin
      tgb_d_cm00h[k*RW +: RW] = '0;
      for (int q = 0; q < NS; q++) begin
        dq[k*NS + q] = |(sk[k*NS +: NS] & qk[q*NS +: NS]);
        tgb_d_cm00h[k*RW +: RW] |= {RW{dq[k*NS + q]}} & psr_cm00h[q*RW +: RW];
        tk[q] |= dq[k*NS + q];
      end
    end
    for (int q = 0; q < NS; q++) begin
      logic [QN-1:0] fq, lo;
      logic [QI-1:0] fb;
      logic sn;
      for (int i = 0; i < QN; i++)
        fq[i] = fz[q*QN + i] && !(pv_q_cm00h[q] && ps_q_cm00h[q*QI +: QI] == QI'(i));
      sn = 1'b0;
      for (int i = 0; i < QN; i++) begin lo[i] = fq[i] && !sn; sn = sn || fq[i]; end
      fb = '0;
      for (int i = 0; i < QN; i++) fb |= {QI{lo[i]}} & QI'(i);
      if (pv_q_cm00h[q] && !tk[q]) begin
        ps_d_cm00h[q*QI +: QI] = ps_q_cm00h[q*QI +: QI];
        pv_d_cm00h[q] = 1'b1;
      end else begin
        ps_d_cm00h[q*QI +: QI] = fb;
        pv_d_cm00h[q] = |fq;
      end
    end
  end
  // Written every cycle (within the 2%).
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      ps_q_cm00h <= '0;
      pv_q_cm00h <= '0;
      tgb_q_cm01h <= '0;
      tgv_q_cm01h <= '0;
    end else begin
      ps_q_cm00h <= ps_d_cm00h;
      pv_q_cm00h <= pv_d_cm00h;
      tgb_q_cm01h <= tgb_d_cm00h;
      tgv_q_cm01h <= rq_cm00h;
    end
  end
  always_comb
    for (int k = 0; k < NS; k++)
      for (int r = 0; r < NR; r++)
        tg_cm01h[k*NR + r] = tgv_q_cm01h[k] && tgb_q_cm01h[k*RW +: RW] == RW'(r);
  // Last cycle's targets for the refill: past 64 records from a copy of the
  // spend's flops (miu_rec's form, MA rev 529), up to 64 from the decode.
  if (NR > 64) begin : g_tgx
    (* keep *) logic [NS*RW-1:0] tgxb_q_cm01h;
    (* keep *) logic [NS-1:0]    tgxv_q_cm01h;
    always_ff @(posedge miu_core_clk) begin
      if (rst_r01h) begin
        tgxb_q_cm01h <= '0;
        tgxv_q_cm01h <= '0;
      end else begin
        tgxb_q_cm01h <= tgb_d_cm00h;
        tgxv_q_cm01h <= rq_cm00h;
      end
    end
    always_comb begin
      tgx_cm01h = '0;
      for (int k = 0; k < NS; k++)
        for (int r = 0; r < NR; r++)
          tgx_cm01h[r] |= tgxv_q_cm01h[k] && tgxb_q_cm01h[k*RW +: RW] == RW'(r);
    end
  end else begin : g_tgn
    always_comb begin
      tgx_cm01h = '0;
      for (int k = 0; k < NS; k++) tgx_cm01h |= tg_cm01h[k*NR +: NR];
    end
  end

  // ---- Allocation ------------------------------------------------------------
  logic [NR-1:0] an_cm01h;
  always_comb begin
    an_cm01h = '0;
    for (int k = 0; k < NS; k++)
      if (av_cm01h[k]) an_cm01h |= tg_cm01h[k*NR +: NR];
  end
  logic [NR-1:0] al_d_cm01h;
  assign al_d_cm01h = (al_q_cm02h & ~fr_q_cm02h) | an_cm01h;

  // ---- The input ports' flops ------------------------------------------------
  logic [NF-1:0] fv_q_cm01h, fv_q_cm02h;
  logic [NR*NF-1:0] fm_q_cm02h;        // port j names record r, one-hot
  (* keep *) logic [NF*LW-1:0] ftl_q_cm02h, ftn_q_cm02h;
  logic [NB-1:0] bv_q_cm01h, bv_q_cm02h;
  (* keep *) logic [NR*NB-1:0] bm_q_cm02h;   // back port j names record r: the leaders' read
  (* keep *) logic [NR*NB-1:0] bmk_q_cm02h;  //   its copy for the back bits
  (* keep *) logic [NB*LW-1:0] btl_q_cm02h, btn_q_cm02h;
  logic [NQ-1:0] qv_q_cm01h, qv_q_cm02h;  (* keep *) logic [NQ*RW-1:0] qtr_q_cm02h;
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
        for (int r = 0; r < NR; r++)
          fm_q_cm02h[r*NF + j] <= !rst_r01h && fv_q_cm01h[j] && ft_cm01h[j*TW + LW +: RW] == RW'(r);
        ftl_q_cm02h[j*LW +: LW] <= ft_cm01h[j*TW +: LW];
        ftn_q_cm02h[j*LW +: LW] <= ~ft_cm01h[j*TW +: LW];
      end
      fv_q_cm02h <= rst_r01h ? '0 : fv_q_cm01h;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (bt_en_cm02h) begin
      for (int j = 0; j < NB; j++) begin
        for (int r = 0; r < NR; r++) begin
          bm_q_cm02h[r*NB + j]  <= !rst_r01h && bv_q_cm01h[j] && bt_cm01h[j*TW + LW +: RW] == RW'(r);
          bmk_q_cm02h[r*NB + j] <= !rst_r01h && bv_q_cm01h[j] && bt_cm01h[j*TW + LW +: RW] == RW'(r);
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
    for (int r = 0; r < NR; r++) begin
      logic m;
      m = (|mv_cm01h) && al_q_cm02h[r] && eno_q_cm02h[r*EW +: EW] == me;
      mqv_d_cm01h |= m;
      mqr_d_cm01h |= {RW{m}} & RW'(r);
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
  logic [NR-1:0] mq_cm02h;
  always_comb
    for (int r = 0; r < NR; r++) mq_cm02h[r] = mqv_q_cm02h && mqr_q_cm02h == RW'(r);
  logic [LW-1:0]  mll_cm02h;           // the mark's L
  logic [NLG-1:0] mm_cm02h;            //   and its lanes, this group's
  always_comb begin
    mll_cm02h = '0; mm_cm02h = '0;
    for (int e = 0; e < NE; e++) begin
      mll_cm02h |= mt_cm02h[e*TW +: LW];
      mm_cm02h |= ml_cm02h[e*NLG +: NLG];
    end
  end

  // ---- Failed and back lanes (miu_rec's rules, this group's lanes) -------------
  // A failure names one record, so its lanes are compared once, on the
  // leaders and back bits of the record its tag names, and gathered to the
  // entries by port. The port's entry: the named record's number, if
  // allocated.
  logic [NF*NLG-1:0] fpl_cm02h;        // port j's failed lanes
  logic [NF*NE-1:0]  fpe_cm02h;        // port j's record is entry e's, allocated
  always_comb
    for (int j = 0; j < NF; j++) begin
      logic [NLG*LW-1:0] d;
      logic [NLG-1:0] k;
      logic [LW-1:0] t, tn;
      logic [EW-1:0] pe;
      logic pa;
      d = '0; k = '0; pe = '0; pa = 1'b0;
      for (int r = 0; r < NR; r++) begin
        logic m;
        m = fm_q_cm02h[r*NF + j];
        for (int l = 0; l < NLG; l++) begin
          d[l*LW +: LW] |= {LW{m}} & ld_q_cm02h[(r*NLG + l)*LW +: LW];
          k[l] |= m && bk_q_cm02h[r*NLG + l];
        end
        pe |= {EW{m && al_q_cm02h[r]}} & eno_q_cm02h[r*EW +: EW];
        pa |= m && al_q_cm02h[r];
      end
      for (int e = 0; e < NE; e++) fpe_cm02h[j*NE + e] = pa && pe == EW'(e);
      t  = ftl_q_cm02h[j*LW +: LW];
      tn = ftn_q_cm02h[j*LW +: LW];
      for (int l = 0; l < NLG; l++)
        fpl_cm02h[j*NLG + l] = &((d[l*LW +: LW] & t) | (~d[l*LW +: LW] & tn)) && !k[l];
    end
  // A back names one record a port: its lanes' leaders are read once, by
  // the port's record, and compared once with the port's L.
  logic [NB*NLG-1:0] bpl_cm02h;        // port j's lanes whose leader is its L
  always_comb
    for (int j = 0; j < NB; j++) begin
      logic [NLG*LW-1:0] d;
      logic [LW-1:0] t, tn;
      d = '0;
      for (int r = 0; r < NR; r++)
        for (int l = 0; l < NLG; l++)
          d[l*LW +: LW] |= {LW{bm_q_cm02h[r*NB + j]}} & ld_q_cm02h[(r*NLG + l)*LW +: LW];
      t  = btl_q_cm02h[j*LW +: LW];
      tn = btn_q_cm02h[j*LW +: LW];
      for (int l = 0; l < NLG; l++)
        bpl_cm02h[j*NLG + l] = &((d[l*LW +: LW] & t) | (~d[l*LW +: LW] & tn));
    end
  logic [NR*NLG-1:0] bk_m_cm02h;
  always_comb
    for (int r = 0; r < NR; r++)
      for (int l = 0; l < NLG; l++) begin
        logic b;
        b = 1'b0;
        for (int j = 0; j < NB; j++) b |= bmk_q_cm02h[r*NB + j] && bpl_cm02h[j*NLG + l];
        bk_m_cm02h[r*NLG + l] = b && !bk_q_cm02h[r*NLG + l];
      end

  // ---- The records ------------------------------------------------------------
  logic [NR*NLG*LB-1:0] cl_q_cm02h;
  for (genvar r = 0; r < NR; r++) begin : g_rec
    logic wr_en_cm01h;
    always_comb begin
      wr_en_cm01h = 1'b0;
      for (int k = 0; k < NS; k++) wr_en_cm01h |= tg_cm01h[k*NR + r];
    end
    logic [NLG-1:0]    ad_cm01h;
    logic [EW-1:0]     ed_cm01h;
    logic [NLG*LB-1:0] cd_cm01h;
    always_comb begin
      ad_cm01h = '0; ed_cm01h = '0; cd_cm01h = '0;
      for (int k = 0; k < NS; k++) begin
        ad_cm01h |= {NLG{tg_cm01h[k*NR + r]}} & am_cm01h[k*NLG +: NLG];
        ed_cm01h |= {EW{tg_cm01h[k*NR + r]}} & ae_cm01h[k*EW +: EW];
        cd_cm01h |= {NLG*LB{tg_cm01h[k*NR + r]}} & lo_cm01h[k*NLG*LB +: NLG*LB];
      end
    end
    // Allocated shares the gate, as in miu_rec.
    logic rw_en_cm01h;
    assign rw_en_cm01h = wr_en_cm01h || fr_q_cm02h[r] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (rw_en_cm01h) begin
        act_q_cm02h[r*NLG +: NLG] <= wr_en_cm01h ? ad_cm01h : '0;
        eno_q_cm02h[r*EW +: EW]   <= wr_en_cm01h ? ed_cm01h : '0;
        al_q_cm02h[r] <= !rst_r01h && al_d_cm01h[r];
      end
    end
    // The copy's lane addresses: written with the target.
    always_ff @(posedge miu_core_clk) begin
      if (wr_en_cm01h) cl_q_cm02h[r*NLG*LB +: NLG*LB] <= cd_cm01h;
    end
    // The leaders: each lane its own (its lane number in the warp) from the
    // free and the reset; L where a mark names the record.
    logic ld_en_cm02h;
    assign ld_en_cm02h = fr_q_cm02h[r] || mq_cm02h[r] || rst_r01h;
    logic  lc_cm02h;
    assign lc_cm02h = fr_q_cm02h[r] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (ld_en_cm02h)
        for (int l = 0; l < NLG; l++)
          ld_q_cm02h[(r*NLG + l)*LW +: LW] <=
              ({LW{lc_cm02h}} & LW'(GI*NLG + l)) |
              ({LW{!lc_cm02h && mm_cm02h[l]}} & mll_cm02h) |
              ({LW{!lc_cm02h && !mm_cm02h[l]}} & ld_q_cm02h[(r*NLG + l)*LW +: LW]);
    end
    // Back and complete (this group's lanes), under the record's one gate.
    logic bk_en_cm02h;
    assign bk_en_cm02h = (|bmk_q_cm02h[r*NB +: NB]) || fr_q_cm02h[r] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (bk_en_cm02h) begin
        bk_q_cm02h[r*NLG +: NLG] <= (fr_q_cm02h[r] || rst_r01h) ? '0
                                  : bk_q_cm02h[r*NLG +: NLG] | bk_m_cm02h[r*NLG +: NLG];
        dn_q_cm02h[r] <= !rst_r01h && al_q_cm02h[r] && !fr_q_cm02h[r] &&
                         (bk_q_cm02h[r*NLG +: NLG] | bk_m_cm02h[r*NLG +: NLG]) == act_q_cm02h[r*NLG +: NLG];
      end
    end
  end

  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) fr_q_cm02h <= '0;
    else          fr_q_cm02h <= fr_cm01h;
  end

  // ---- The failed lanes out, by entry ---------------------------------------------
  // fe (miu_rec's output too) made here from the ports' first flops, the
  // lanes' enable; fl a cycle on from the ports' failed lanes. The records
  // a port fails are ORed over the ports first, then each record's entry,
  // decoded from its flops off the tag's path, picks the entries.
  logic [NE-1:0] fe_q_cm02h, fe_d_cm01h;
  always_comb begin
    fe_d_cm01h = '0;
    for (int r = 0; r < NR; r++) begin
      logic m;
      m = 1'b0;
      for (int j = 0; j < NF; j++) m |= fv_q_cm01h[j] && ft_cm01h[j*TW + LW +: RW] == RW'(r);
      for (int e = 0; e < NE; e++)
        fe_d_cm01h[e] |= m && al_q_cm02h[r] && eno_q_cm02h[r*EW +: EW] == EW'(e);
    end
  end
  logic fe_en_cm01h;
  assign fe_en_cm01h = ft_en_cm02h || (|fe_q_cm02h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (fe_en_cm01h) fe_q_cm02h <= rst_r01h ? '0 : fe_d_cm01h;
  end
  logic [NE*NLG-1:0] fl_q_cm03h;
  for (genvar e = 0; e < NE; e++) begin : g_fl
    logic fl_en_cm02h;
    assign fl_en_cm02h = fe_q_cm02h[e] || (|fl_q_cm03h[e*NLG +: NLG]) || rst_r01h;
    logic [NLG-1:0] fd_cm02h;
    always_comb begin
      fd_cm02h = '0;
      for (int j = 0; j < NF; j++)
        fd_cm02h |= {NLG{fpe_cm02h[j*NE + e]}} & fpl_cm02h[j*NLG +: NLG];
    end
    always_ff @(posedge miu_core_clk) begin
      if (fl_en_cm02h) fl_q_cm03h[e*NLG +: NLG] <= fe_q_cm02h[e] && !rst_r01h ? fd_cm02h : '0;
    end
  end
  assign fl_cm03h = fl_q_cm03h;

  // ---- Queries: this group's lanes of a tag, a cycle on --------------------------
  logic [NQ*NLG-1:0] qm_q_cm03h;
  for (genvar j = 0; j < NQ; j++) begin : g_q
    logic qm_en_cm02h;
    assign qm_en_cm02h = qv_q_cm02h[j];
    logic [NLG-1:0] qd_cm02h;
    always_comb begin
      logic [NLG*LW-1:0] d;
      logic [NLG-1:0] k;
      logic [LW-1:0] t, tn;
      d = '0; k = '0;
      for (int r = 0; r < NR; r++) begin
        logic m;
        m = qtr_q_cm02h[j*RW +: RW] == RW'(r);
        for (int l = 0; l < NLG; l++) begin
          d[l*LW +: LW] |= {LW{m}} & ld_q_cm02h[(r*NLG + l)*LW +: LW];
          k[l] |= m && bk_q_cm02h[r*NLG + l];
        end
      end
      t  = qtl_q_cm02h[j*LW +: LW];
      tn = qtn_q_cm02h[j*LW +: LW];
      for (int l = 0; l < NLG; l++)
        qd_cm02h[l] = &((d[l*LW +: LW] & t) | (~d[l*LW +: LW] & tn)) && !k[l];
    end
    always_ff @(posedge miu_core_clk) begin
      if (qm_en_cm02h) qm_q_cm03h[j*NLG +: NLG] <= qd_cm02h;
    end
  end
  assign qm_cm03h = qm_q_cm03h;

  assign dn_cm02h = dn_q_cm02h;
  assign cl_cm02h = cl_q_cm02h;

  // ---- Checks --------------------------------------------------------------------
  `CCV_ASSERT(mv_one, rst_r01h || $countones(mv_cm01h) <= 1)

endmodule
`undef CCV_CLK
`undef CCV_RST
