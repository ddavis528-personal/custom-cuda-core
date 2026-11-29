//===-- miu_rec.sv - MIU memop records: the loads off the hit path ---------===//
//
// Spec: CCV per-block architecture specs, MIU tab, "Slice 2: loads off the
//       hit path" (MA, spec rev 260): miu_rec, one instance, A2 on.
//
// A load whose first pass does not stand (an A2 drop of any cause, a bank
// loser, the A1 hold, no req_id, a memop held at A2) leaves the hit path
// and takes a record. A record holds its MQ entry, the memop's active mask
// and, per lane, VA[47:7] (the line), sent, back and a 5-bit leader. NR
// (CCV_MIU_MEMOPS_INFLIGHT, 8) records; at the default sizes 8 x (32 x 48 +
// 38) flops, written as flops (MACRO-1: no register file at 8 x 1,536 bits).
//
// Reservations (the model's in-flight cap, MA-34): every load spends one at
// A1 (rq), so a load waits at A1 while none is free (miu_rec_full there:
// rge, the free count as a thermometer, flopped). A standing hit returns
// its reservation (rr) once its data is out; a load that leaves keeps it as
// its record, returned when the record frees (fr, miu_late's completion).
// So free storage always covers the loads in A2: each A2 load has a target
// record, chosen as A1 spends (the k-th free record of the next cycle for
// the k-th spending slot), and the target's storage group is written from
// the slot's A2 flops whether or not the load leaves (CG-5: the enable is
// this module's flop of the spend, never av); only av allocates it.
//
// Requesting (miu_pass's rf class, kind K_LATER; MA rev 272): a record's
// requests run in three stages, each a lane L and its line, tagged {record,
// L}, which the pass carries to its candidate, its TLB miss (tx) and A2's
// drop, and miu_ids keeps by req_id at the grant:
//   S1 (comb): the lowest unsent active lane whose line is in none of the
//      stages, by a prefix OR; the line test is exact against vn and rq
//      (eqn and eq, the 32 compares of 41 bits flopped as each loads) and a
//      4-bit hash against nx (a superset: a lane held back by a hash
//      collision is asked for a cycle or two later), so two requests of a
//      record in the stages never share a line and no pass is asked twice;
//   nx: S1's lane, one-hot;
//   vn: nx's line by an AND-OR, out on vn and tn: the request after va's;
//   rq: out on va and rt: the request the next pick reads.
// rf is up while rq or vn stands past the picks in flight, rm while one
// stands past the pick just made, so the pass may pick the entry again the
// next cycle and read vn and tn for it. The pick (pk, pe: the pass's flops)
// sets pm a cycle on; the stages advance at the end of that cycle, and
// every unsent lane whose line equals rq's takes leader := L and sent
// (unless a failure names {record, L} in the same cycle). A record asks
// once a cycle at best (S1 alone was 26.9 NGD flop to flop with the line
// compare beside it, so the compares are flopped and S1 reads them). Lines
// are found in lane order, the model's first-touch order. No limit on a
// record's passes in flight.
//
// Failures (a TLB miss, an A2 drop or bank loss, no credit, a dropped
// response under RA-28 (a)) name {record, L}: the lanes whose leader is L,
// sent and not back, clear sent, and are asked again. A response that goes
// (miu_rsp's) marks back on those lanes (bv). A query (qv) reads the lanes
// of {record, L} into qm a cycle on, for miu_rsp's steering. A record is
// complete (dn) when back equals its active mask; miu_late frees it (fr).
//
// Not here yet: the window-fill hook (a slot-form memop whose window is
// invalid stores sums without the window, added 8 lanes a cycle when the
// fill returns), and the due stamp, inelig and promise, which miu_late keeps
// by record (an MI row to MA proposes the move).
//
// Stages (tags _cmNNh, this module's own count): the A1 spend at 00, the A2
// flops and every other input at 01, the state (records, requests,
// reservations, the input ports' flops) at 02, the query's lanes at 03.
// Inputs are other modules' flops; every enable comes from this module's
// own flops (CG-5); every output comes straight from a flop, with a
// (* keep *) copy where a register is read inside as well.
//
// The reference is the MIU model's records (sim/miu/miu_block.cpp, Job's
// lines, recFull) as slice 2 restates them; test/miu/rec_tb.cpp holds this
// module to a value model of the rules above.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_rec #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                                   // slots, 4
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT,                         // records, 8
  parameter  int NL = ccv_params_pkg::CCV_WARP_LANES,                                  // lanes, 32
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int AW = 41,                                                              // a VA line, VA[47:7]
  parameter  int NF = 3 * ccv_params_pkg::CCV_MIU_PIPES,                               // failure ports, 12
  parameter  int NB = ccv_params_pkg::CCV_MIU_PIPES,                                   // back ports, 4
  parameter  int NQ = ccv_params_pkg::CCV_MIU_PIPES,                                   // query ports, 4
  localparam int LW = $clog2(NL),
  localparam int RW = $clog2(NR),
  localparam int TW = RW + LW,                                                         // a tag {record, L}
  localparam int EW = $clog2(NE),
  localparam int CW = $clog2(NR + 1),
  localparam int HB = 4                                                                // line bits S1 matches nx's by
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  // ---- A1: reservations ----------------------------------------------------
  input  logic [NS-1:0]      rq_cm00h,      // slot k's load spends one (the lead of its A2)
  input  logic [NS-1:0]      rr_cm01h,      // one returned by a standing hit
  output logic [NS-1:0]      rge_cm02h,     // at least k+1 free
  // ---- A2: a load leaves the hit path --------------------------------------
  input  logic [NS-1:0]      av_cm01h,
  input  logic [NS*EW-1:0]   ae_cm01h,      // its MQ entry
  input  logic [NS*NL-1:0]   am_cm01h,      // its active lanes
  input  logic [NS*NL*AW-1:0] vl_cm01h,     // its lanes' lines (miu_agu8's A2 flops)
  output logic [NS*RW-1:0]   ar_cm02h,      // the record slot k's load took (valid with av, a cycle on)
  // ---- the requests, by MQ entry (miu_pass's rf class) ----------------------
  output logic [NE-1:0]      rf_cm02h,
  output logic [NE*AW-1:0]   va_cm02h,
  output logic [NE*TW-1:0]   rt_cm02h,      // the tag {record, L}
  output logic [NE-1:0]      rm_cm02h,      // a further request stands (the pass may pick again)
  output logic [NE*AW-1:0]   vn_cm02h,      // the request after va's
  output logic [NE*TW-1:0]   tn_cm02h,      //   and its tag
  input  logic               pk_cm01h,      // the pass picked
  input  logic [EW-1:0]      pe_cm01h,      //   this entry
  // ---- outcomes, by tag ----------------------------------------------------
  // Each valid leads its tag by a cycle (the tag's flops open on this
  // module's flop of the valid, CG-5).
  input  logic [NF-1:0]      fv_cm00h,      // a pass failed
  input  logic [NF*TW-1:0]   ft_cm01h,
  input  logic [NB-1:0]      bv_cm00h,      // a pass's data went: its lanes are back
  input  logic [NB*TW-1:0]   bt_cm01h,
  input  logic [NQ-1:0]      qv_cm00h,      // which lanes a tag holds
  input  logic [NQ*TW-1:0]   qt_cm01h,
  output logic [NQ*NL-1:0]   qm_cm03h,      //   a cycle on
  // ---- the records, to miu_late --------------------------------------------
  output logic [NR-1:0]      dn_cm02h,      // complete: every active lane back
  output logic [NR*EW-1:0]   re_cm02h,      // its MQ entry
  input  logic [NR-1:0]      fr_cm01h       // freed (its completion)
);

  if (NR < NS || (1 << LW) != NL || NR > (1 << RW)) begin : g_chk
    $error("miu_rec: %0d records for %0d slots, %0d lanes", NR, NS, NL);
  end

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  wire rst_r01h = !rst_cr01h_n;

  // ---- The records' control (a few flops each, outside the gates) ---------
  (* keep *) logic [NR-1:0] al_q_cm02h;   // allocated (alo_q its copy out)
  logic [NR-1:0] rqv_q_cm02h;          // the request stages hold one: rq,
  logic [NR-1:0] vnv_q_cm02h;          //   vn
  logic [NR-1:0] na_q_cm02h;           //   and nx
  logic [NR-1:0] tr_q_cm02h;           // an event last cycle that may free a lane for S1
  logic [NR-1:0] wr_any_cm01h;         // A2 writes it
  logic [NR*NL-1:0] un_q_cm02h;        // the unsent lanes, act & ~snt, kept as flops
  logic [NR-1:0] hu_cm02h;             // it has one
  logic [NR-1:0] pm_q_cm02h;           // picked last cycle
  logic [NR-1:0] fr_q_cm02h;           // freed last cycle
  (* keep *) logic [NS*NR-1:0] tg_q_cm01h;    // slot k's target record, one-hot (A2)
  (* keep *) logic [NS*NR-1:0] tgw_q_cm01h;   //   its copy for the records' writes (fanout)
  (* keep *) logic [NR*EW-1:0] ent_q_cm02h;   // the MQ entry, read inside
  (* keep *) logic [NR*EW-1:0] eno_q_cm02h;   //   and its copy out
  logic [NR*NE-1:0] eh_q_cm02h;        // the MQ entry, one-hot
  logic [NR*NL-1:0] act_q_cm02h;
  logic [NR*NL*AW-1:0] vl_q_cm02h;
  logic [NR*NL-1:0] snt_q_cm02h, bk_q_cm02h;
  logic [NR*NL*LW-1:0] ld_q_cm02h;     // each lane's leader
  logic [NR*NL-1:0] nx_q_cm02h;        // nx: the next request's lane, one-hot
  (* keep *) logic [NR*HB-1:0] hn_q_cm02h;      // and its line's hash (S1 holds back lanes that match it)
  (* keep *) logic [NR*HB-1:0] hna_q_cm02h;   // its copies for the lanes' compares, by thirds
  (* keep *) logic [NR*HB-1:0] hnb_q_cm02h;   //   of the lanes (a copy loaded past 16 costs
  (* keep *) logic [NR*HB-1:0] hnc_q_cm02h;   //   an inverter stage on S1's path)
  (* keep *) logic [NR*AW-1:0] vn_q_cm02h;        // vn: the one after rq, its line
  (* keep *) logic [NR*LW-1:0] vl_n_q_cm02h;      //   and lane
  (* keep *) logic [NR*AW-1:0] vno_q_cm02h;   // their copies out, by MQ entry
  (* keep *) logic [NR*LW-1:0] vlo_q_cm02h;
  (* keep *) logic [NR*AW-1:0] rq_q_cm02h;        // rq: the request's line
  (* keep *) logic [NR*LW-1:0] rl_q_cm02h;        //   and its lane, L
  (* keep *) logic [NR*AW-1:0] rqo_q_cm02h;   // their copies out, by MQ entry
  (* keep *) logic [NR*LW-1:0] rlo_q_cm02h;
  (* keep *) logic [NR-1:0]    alo_q_cm02h;   // al's copy out
  (* keep *) logic [NR-1:0]    alt_q_cm02h;   //   and for the targets (al's fanout)
  logic [NR*NL-1:0] eq_q_cm02h;        // lanes whose line is rq's (loaded with it)
  logic [NR*NL-1:0] eqn_q_cm02h;       //   and vn's

  // ---- Reservations --------------------------------------------------------
  // The count after last cycle, plus what came back: a standing hit's
  // return a cycle late (its flop, rr_q) and the frees. From flops alone,
  // so rq only selects: the count and rge for each number of spends.
  localparam int BW2 = $clog2(NR + NS + NR + 1);
  logic [CW-1:0] cnt_q_cm02h;          // free reservations, before last cycle's spends
  logic [CW-1:0] rrc_q_cm02h;          // returns counted, flopped (a cycle late)
  logic [CW-1:0] spc_q_cm01h;          // last cycle's spends counted (rq reaches only rge)
  logic [CW-1:0] fra_q_cm02h, frb_q_cm02h;   // last cycle's frees counted, by halves
  logic [BW2-1:0] base_cm02h;
  always_comb base_cm02h = BW2'(cnt_q_cm02h) - BW2'(spc_q_cm01h) + BW2'(rrc_q_cm02h)
                         + BW2'(fra_q_cm02h) + BW2'(frb_q_cm02h);
  // The spends, one-hot by count: ps[p], p of NS spend.
  logic [CW-1:0] spc_cm00h, rrc_cm01h, fra_cm01h, frb_cm01h;
  always_comb begin
    spc_cm00h = '0; rrc_cm01h = '0; fra_cm01h = '0; frb_cm01h = '0;
    for (int i = 0; i < NS; i++) spc_cm00h = spc_cm00h + CW'(rq_cm00h[i]);
    for (int i = 0; i < NS; i++) rrc_cm01h = rrc_cm01h + CW'(rr_cm01h[i]);
    for (int i = 0; i < NR / 2; i++) fra_cm01h = fra_cm01h + CW'(fr_cm01h[i]);
    for (int i = NR / 2; i < NR; i++) frb_cm01h = frb_cm01h + CW'(fr_cm01h[i]);
  end
  // rge: the thermometer of base (from flops), shifted down by the number
  // of spending slots, one-hot (from rq alone): one AND-OR, no adder on rq
  // and no chain of muxes on base.
  logic [NS-1:0] rge_d_cm02h;
  always_comb begin
    logic [2*NS-1:0] th;
    logic [NS:0] sn;
    logic [CW-1:0] nq;
    for (int m = 0; m < 2*NS; m++) th[m] = base_cm02h >= BW2'(m + 1);
    nq = '0;
    for (int k = 0; k < NS; k++) nq = nq + CW'(rq_cm00h[k]);
    for (int n = 0; n <= NS; n++) sn[n] = nq == CW'(n);
    rge_d_cm02h = '0;
    for (int n = 0; n <= NS; n++)
      for (int j = 0; j < NS; j++)
        rge_d_cm02h[j] |= sn[n] && th[j + n];
  end
  logic [NS-1:0] rge_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      rrc_q_cm02h <= '0;
      spc_q_cm01h <= '0;
      fra_q_cm02h <= '0;
      frb_q_cm02h <= '0;
    end else begin
      rrc_q_cm02h <= rrc_cm01h;
      spc_q_cm01h <= spc_cm00h;
      fra_q_cm02h <= fra_cm01h;
      frb_q_cm02h <= frb_cm01h;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      cnt_q_cm02h <= CW'(NR);
      rge_q_cm02h <= '1;
    end else begin
      cnt_q_cm02h <= CW'(base_cm02h);
      rge_q_cm02h <= rge_d_cm02h;
    end
  end
  assign rge_cm02h = rge_q_cm02h;

  // ---- Allocation ------------------------------------------------------------
  // The records a leaving load takes this cycle, and the next free vector.
  logic [NR-1:0] an_cm01h;             // allocated now
  always_comb begin
    an_cm01h = '0;
    for (int k = 0; k < NS; k++)
      if (av_cm01h[k]) an_cm01h |= tg_q_cm01h[k*NR +: NR];
  end
  wire [NR-1:0] al_d_cm01h = (al_q_cm02h & ~fr_q_cm02h) | an_cm01h;
  // Next cycle's targets: the k-th spending slot takes the k-th free record
  // of fz, which is from flops alone: not allocated after this cycle's
  // frees, and none of this cycle's targets, whether its load leaves or not
  // (a target's reservation is still out, so the count never promises one
  // of them; checked below). Each free record's rank among them, one-hot,
  // from flops; rq only selects.
  // One procedure, its steps locals, so tg_d is read only by its flops (its
  // D side, stage 00) and the free set's steps need no stage of their own.
  logic [NS*NR-1:0] tg_d_cm00h;
  logic [NS-1:0]    tg_none_cm00h;
  always_comb begin
    logic [NR-1:0] t, fz;
    logic [NR*NS-1:0] rk;              // record r is the j-th free, j < NS
    logic [NS*NS-1:0] sk;              // slot k is the j-th spender
    t = '0;
    for (int k = 0; k < NS; k++) t |= tg_q_cm01h[k*NR +: NR];
    fz = ~(alt_q_cm02h & ~fr_q_cm02h) & ~t;
    // Each free record's rank: the free records below it, as a saturating
    // thermometer (bit j: at least j), by a parallel prefix of log2 NR
    // levels (an adder chain over NR was the deepest path from fr).
    begin
      logic [NS:0] pp [NR];
      logic [NS:0] qq [NR];
      for (int r = 0; r < NR; r++) begin
        pp[r] = '0;
        pp[r][0] = 1'b1;
        pp[r][1] = fz[r];
      end
      for (int s = 1; s < NR; s = s * 2) begin
        for (int r = 0; r < NR; r++) begin
          qq[r] = pp[r];
          if (r >= s)
            for (int j = 1; j <= NS; j++) begin
              qq[r][j] = 1'b0;
              for (int i = 0; i <= j; i++) qq[r][j] |= pp[r-s][i] && pp[r][j-i];
            end
        end
        for (int r = 0; r < NR; r++) pp[r] = qq[r];
      end
      for (int r = 0; r < NR; r++)
        for (int j = 0; j < NS; j++)
          rk[r*NS + j] = fz[r] && (r == 0 ? j == 0 : pp[r-1][j] && !pp[r-1][j+1]);
    end
    for (int k = 0; k < NS; k++) begin
      logic [CW-1:0] n;
      n = '0;
      for (int i = 0; i < k; i++) n = n + CW'(rq_cm00h[i]);
      for (int j = 0; j < NS; j++) sk[k*NS + j] = rq_cm00h[k] && n == CW'(j);
    end
    for (int k = 0; k < NS; k++) begin
      logic [NR-1:0] d;
      for (int r = 0; r < NR; r++) d[r] = |(sk[k*NS +: NS] & rk[r*NS +: NS]);
      tg_d_cm00h[k*NR +: NR] = d;
      tg_none_cm00h[k] = rq_cm00h[k] && d == '0;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      tg_q_cm01h  <= '0;
      tgw_q_cm01h <= '0;
    end else begin
      tg_q_cm01h  <= tg_d_cm00h;
      tgw_q_cm01h <= tg_d_cm00h;
    end
  end
  // The record slot k took, out a cycle on.
  // 12 flops written every cycle, within the 2% (a gate on |tg read 69%
  // DCGE in idle).
  logic [NS*RW-1:0] ar_q_cm02h, ar_d_cm01h;
  always_comb
    for (int k = 0; k < NS; k++) begin
      ar_d_cm01h[k*RW +: RW] = '0;
      for (int r = 0; r < NR; r++)
        ar_d_cm01h[k*RW +: RW] |= {RW{tg_q_cm01h[k*NR + r]}} & RW'(r);
    end
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) ar_q_cm02h <= '0;
    else          ar_q_cm02h <= ar_d_cm01h;
  end
  assign ar_cm02h = ar_q_cm02h;

  // ---- The input ports' flops ------------------------------------------------
  // Each outcome and query, flopped with its tag, so every group below opens
  // on this module's own flops. A port matches record r by the tag's record.
  logic [NF-1:0] fv_q_cm01h, fv_q_cm02h;  (* keep *) logic [NF*TW-1:0] ft_q_cm02h;
  logic [NB-1:0] bv_q_cm01h, bv_q_cm02h;  logic [NB*TW-1:0] bt_q_cm02h;
  logic [NQ-1:0] qv_q_cm01h, qv_q_cm02h;  logic [NQ*TW-1:0] qt_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      fv_q_cm01h <= '0; bv_q_cm01h <= '0; qv_q_cm01h <= '0;
      fv_q_cm02h <= '0; bv_q_cm02h <= '0; qv_q_cm02h <= '0;
    end else begin
      fv_q_cm01h <= fv_cm00h; bv_q_cm01h <= bv_cm00h; qv_q_cm01h <= qv_cm00h;
      fv_q_cm02h <= fv_q_cm01h; bv_q_cm02h <= bv_q_cm01h; qv_q_cm02h <= qv_q_cm01h;
    end
  end
  // The tags: a guarded payload, written whenever a valid of its kind is in.
  wire ft_en_cm01h = |fv_q_cm01h;
  wire bt_en_cm01h = |bv_q_cm01h;
  wire qt_en_cm01h = |qv_q_cm01h;
  // fel's copy of the tags' lanes: the lanes' compares load ft_q past 256
  // (a fourth inverter stage on every fk path).
  (* keep *) logic [NF*LW-1:0] ftl_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (ft_en_cm01h) begin
      ft_q_cm02h <= ft_cm01h;
      for (int j = 0; j < NF; j++) ftl_q_cm02h[j*LW +: LW] <= ft_cm01h[j*TW +: LW];
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (bt_en_cm01h) bt_q_cm02h <= bt_cm01h;
  end
  always_ff @(posedge miu_core_clk) begin
    if (qt_en_cm01h) qt_q_cm02h <= qt_cm01h;
  end

  // Per record: which ports name it (decoded from the flops).
  logic [NR*NF-1:0] fm_cm02h;
  logic [NR*NB-1:0] bm_cm02h;
  always_comb
    for (int r = 0; r < NR; r++) begin
      for (int j = 0; j < NF; j++)
        fm_cm02h[r*NF + j] = fv_q_cm02h[j] && ft_q_cm02h[j*TW + LW +: RW] == RW'(r);
      for (int j = 0; j < NB; j++)
        bm_cm02h[r*NB + j] = bv_q_cm02h[j] && bt_q_cm02h[j*TW + LW +: RW] == RW'(r);
    end

  // ---- The records -------------------------------------------------------------
  // The pick, by record: the pass named its entry (any request of it: which
  // one the stages below know by order).
  logic [NR-1:0] pn_cm01h;
  always_comb
    for (int r = 0; r < NR; r++)
      pn_cm01h[r] = pk_cm01h && al_q_cm02h[r] && ent_q_cm02h[r*EW +: EW] == pe_cm01h;

  // Per record, from its flops: the lanes being marked, the lanes covered by
  // an earlier request, the search (S1) and the stages' moves.
  logic [NR*NL-1:0] un_cm02h, mpr_cm02h, s1_cm02h;
  logic [NR*NL-1:0] cd_cm02h;           // S1's candidates
  logic [NR*NL-1:0] rqd_cm02h;          // rq's lane, decoded
  logic [NR-1:0]    s1v_cm02h;          // S1 found one
  logic [NR-1:0]    fel_cm02h;          // a failure names the request being marked
  logic [NR-1:0]    mr_cm02h, mv_cm02h, mx_cm02h;   // vn to rq, nx to vn, S1 to nx
  logic [NR*AW-1:0] nl_cm02h;           // nx's line
  logic [NR*LW-1:0] nn_cm02h;           //   and lane
  logic [NR*NL-1:0] nxm_cm02h;          // lanes off nx's line by its hash (a superset)
  logic [NR*HB-1:0] s1h_cm02h;          // S1's lane's hash
  logic [NR-1:0]    rqv_d_cm02h, vnv_d_cm02h, na_d_cm02h;
  logic [NR*NL-1:0] fk_cm02h, bk_m_cm02h;   // lanes failed, lanes back
  always_comb
    for (int r = 0; r < NR; r++) begin
      for (int l = 0; l < NL; l++) begin
        un_cm02h[r*NL + l]  = un_q_cm02h[r*NL + l];
        rqd_cm02h[r*NL + l] = rl_q_cm02h[r*LW +: LW] == LW'(l);
      end
      // Failed and back lanes: the leader is a named tag's L, sent, not back.
      fel_cm02h[r] = 1'b0;
      for (int l = 0; l < NL; l++) begin
        logic f, b;
        f = 1'b0; b = 1'b0;
        for (int j = 0; j < NF; j++)
          f |= fm_cm02h[r*NF + j] && ld_q_cm02h[(r*NL + l)*LW +: LW] == ft_q_cm02h[j*TW +: LW];
        for (int j = 0; j < NB; j++)
          b |= bm_cm02h[r*NB + j] && ld_q_cm02h[(r*NL + l)*LW +: LW] == bt_q_cm02h[j*TW +: LW];
        fk_cm02h[r*NL + l]   = f && snt_q_cm02h[r*NL + l] && !bk_q_cm02h[r*NL + l];
        bk_m_cm02h[r*NL + l] = b && snt_q_cm02h[r*NL + l] && !bk_q_cm02h[r*NL + l];
      end
      for (int j = 0; j < NF; j++)
        fel_cm02h[r] |= fm_cm02h[r*NF + j] && ftl_q_cm02h[j*LW +: LW] == rl_q_cm02h[r*LW +: LW];
      // The pick pm names is rq's: its line's unsent lanes take sent, unless
      // a failure names it in the same cycle (they stay unsent, found again).
      mpr_cm02h[r*NL +: NL] = (pm_q_cm02h[r] && !fel_cm02h[r])
                            ? un_cm02h[r*NL +: NL] & eq_q_cm02h[r*NL +: NL] : '0;
      // nx's line, by HB bits of it (hn, flopped with nx): every lane whose
      // line could be nx's.
      for (int k = 0; k < NL; k++)
        nxm_cm02h[r*NL + k] = vl_q_cm02h[(r*NL + k)*AW +: HB] == (k < NL/3     ? hna_q_cm02h[r*HB +: HB] :
                                                                     k < 2*NL/3 ? hnb_q_cm02h[r*HB +: HB]
                                                                                : hnc_q_cm02h[r*HB +: HB]);
      // S1: the lowest unsent lane off rq's line (eq), vn's (eqn) and nx's
      // (its hash), by a parallel prefix OR (log2 NL levels, no carry
      // chain). So no two requests in the stages share a line, and a lane
      // the hash shuts out waits only while nx stands.
      cd_cm02h[r*NL +: NL] = un_cm02h[r*NL +: NL] & ~({NL{rqv_q_cm02h[r]}} & eq_q_cm02h[r*NL +: NL])
                                                  & ~({NL{vnv_q_cm02h[r]}} & eqn_q_cm02h[r*NL +: NL])
                                                  & ~({NL{na_q_cm02h[r]}} & nxm_cm02h[r*NL +: NL]);
      begin
        logic [NL-1:0] c, p;
        c = cd_cm02h[r*NL +: NL];
        p = c;
        for (int s = 0; s < LW; s++) p = p | (p << (1 << s));
        s1_cm02h[r*NL +: NL] = c & ~(p << 1);
        // Whether S1 finds a lane, for rm: per hash value v from flops (a
        // lane off rq's and vn's lines whose hash is not v), hn (a flop)
        // selecting one; so it skips the compare against hn and the OR.
        begin
          logic [NL-1:0] bb;
          logic [(1<<HB)-1:0] bv;
          bb = un_cm02h[r*NL +: NL] & ~({NL{rqv_q_cm02h[r]}} & eq_q_cm02h[r*NL +: NL])
                                    & ~({NL{vnv_q_cm02h[r]}} & eqn_q_cm02h[r*NL +: NL]);
          s1v_cm02h[r] = 1'b0;
          for (int v = 0; v < (1 << HB); v++) begin
            bv[v] = 1'b0;
            for (int l = 0; l < NL; l++) bv[v] |= bb[l] && vl_q_cm02h[(r*NL + l)*AW +: HB] != HB'(v);
            s1v_cm02h[r] |= na_q_cm02h[r] && hn_q_cm02h[r*HB +: HB] == HB'(v) && bv[v];
          end
          s1v_cm02h[r] |= !na_q_cm02h[r] && (|bb);
        end
        // The hash of S1's lane, for hn: a priority tree beside the prefix,
        // the lower half's when it has one.
        begin
          logic [NL-1:0] tv;
          logic [NL*HB-1:0] th;
          tv = c;
          for (int l = 0; l < NL; l++) th[l*HB +: HB] = vl_q_cm02h[(r*NL + l)*AW +: HB];
          for (int w = 1; w < NL; w = w * 2)
            for (int l = 0; l + w < NL; l = l + 2 * w) begin
              th[l*HB +: HB] = tv[l] ? th[l*HB +: HB] : th[(l + w)*HB +: HB];
              tv[l] = tv[l] || tv[l + w];
            end
          s1h_cm02h[r*HB +: HB] = th[0 +: HB];
        end
      end
      // nx's line and lane, by a one-hot AND-OR.
      nl_cm02h[r*AW +: AW] = '0;
      nn_cm02h[r*LW +: LW] = '0;
      for (int l = 0; l < NL; l++) begin
        nl_cm02h[r*AW +: AW] |= {AW{nx_q_cm02h[r*NL + l]}} & vl_q_cm02h[(r*NL + l)*AW +: AW];
        nn_cm02h[r*LW +: LW] |= {LW{nx_q_cm02h[r*NL + l]}} & LW'(l);
      end
      // The moves, from flops: pm moves rq out; vn moves into an rq that is
      // empty or leaving; nx into a vn that is; S1 into an nx that moves, or
      // into an empty one after an event that may have freed a lane.
      mr_cm02h[r] = vnv_q_cm02h[r] && (pm_q_cm02h[r] || !rqv_q_cm02h[r]);
      mv_cm02h[r] = na_q_cm02h[r] && (!vnv_q_cm02h[r] || mr_cm02h[r]);
      mx_cm02h[r] = mv_cm02h[r] || (!na_q_cm02h[r] && al_q_cm02h[r] && hu_cm02h[r] && tr_q_cm02h[r]);
      rqv_d_cm02h[r] = !fr_q_cm02h[r] && (mr_cm02h[r] || (rqv_q_cm02h[r] && !pm_q_cm02h[r]));
      vnv_d_cm02h[r] = !fr_q_cm02h[r] && (mv_cm02h[r] || (vnv_q_cm02h[r] && !mr_cm02h[r]));
      na_d_cm02h[r]  = !fr_q_cm02h[r] && (mx_cm02h[r] ? s1v_cm02h[r] : na_q_cm02h[r] && !mv_cm02h[r]);
    end

  // The control: allocated, the stages' valids, picked, freed.
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      al_q_cm02h <= '0;
      alo_q_cm02h <= '0;
      alt_q_cm02h <= '0;
      rqv_q_cm02h <= '0;
      vnv_q_cm02h <= '0;
      na_q_cm02h <= '0;
      pm_q_cm02h <= '0;
      fr_q_cm02h <= '0;
      tr_q_cm02h <= '0;
    end else begin
      al_q_cm02h <= al_d_cm01h;
      alo_q_cm02h <= al_d_cm01h;
      alt_q_cm02h <= al_d_cm01h;
      rqv_q_cm02h <= rqv_d_cm02h;
      vnv_q_cm02h <= vnv_d_cm02h;
      na_q_cm02h <= na_d_cm02h;
      pm_q_cm02h <= pn_cm01h;
      fr_q_cm02h <= fr_cm01h;
      // An event that may free a lane for S1: nx moving (its hash), a
      // failure, A2's write. A mark only takes lanes, and a move into rq
      // keeps vn's line shut out (as eq).
      for (int r = 0; r < NR; r++)
        tr_q_cm02h[r] <= mv_cm02h[r] || (|fm_cm02h[r*NF +: NF]) || wr_any_cm01h[r];
    end
  end

  // The storage a load writes in A2: its target's, from its slot's flops.
  for (genvar r = 0; r < NR; r++) begin : g_rec
    // Written when a slot targets it (the load may or may not leave).
    logic wr_en_cm01h;
    always_comb begin
      wr_en_cm01h = 1'b0;
      for (int k = 0; k < NS; k++) wr_en_cm01h |= tgw_q_cm01h[k*NR + r];
    end
    assign wr_any_cm01h[r] = wr_en_cm01h;
    logic [NL*AW-1:0] vd_cm01h;
    logic [NL-1:0]    ad_cm01h;
    logic [EW-1:0]    ed_cm01h;
    always_comb begin
      vd_cm01h = '0; ad_cm01h = '0; ed_cm01h = '0;
      for (int k = 0; k < NS; k++) begin
        vd_cm01h |= {(NL*AW){tgw_q_cm01h[k*NR + r]}} & vl_cm01h[k*NL*AW +: NL*AW];
        ad_cm01h |= {NL{tgw_q_cm01h[k*NR + r]}} & am_cm01h[k*NL +: NL];
        ed_cm01h |= {EW{tgw_q_cm01h[k*NR + r]}} & ae_cm01h[k*EW +: EW];
      end
    end
    always_ff @(posedge miu_core_clk) begin
      if (wr_en_cm01h) begin
        vl_q_cm02h[r*NL*AW +: NL*AW] <= vd_cm01h;
        act_q_cm02h[r*NL +: NL]      <= ad_cm01h;
        ent_q_cm02h[r*EW +: EW]      <= ed_cm01h;
        eno_q_cm02h[r*EW +: EW]      <= ed_cm01h;
        for (int e = 0; e < NE; e++) eh_q_cm02h[r*NE + e] <= ed_cm01h == EW'(e);
      end
    end

    // The lanes' state: a mark, a failure, a back, or the free (which
    // clears it, the leaders to all ones, ready for the next record).
    logic ls_en_cm02h;
    assign ls_en_cm02h = pm_q_cm02h[r] || (|fm_cm02h[r*NF +: NF]) || (|bm_cm02h[r*NB +: NB]) ||
                         fr_q_cm02h[r] || rst_r01h;
    wire          clr_cm02h = fr_q_cm02h[r] || rst_r01h;
    wire [NL-1:0] mk_cm02h  = mpr_cm02h[r*NL +: NL];
    // un follows act and snt as flops of its own, so the search starts at a
    // flop. Built apart from their D muxes, which synthesis would otherwise
    // share and so lose their gates: a target is free, its snt clear, when
    // A2 writes it. A back alone leaves it.
    wire [NL-1:0] snt_d_cm02h = clr_cm02h ? '0
                              : (snt_q_cm02h[r*NL +: NL] | mk_cm02h) & ~fk_cm02h[r*NL +: NL];
    logic un_en_cm02h;
    assign un_en_cm02h = wr_en_cm01h || pm_q_cm02h[r] || (|fm_cm02h[r*NF +: NF]) ||
                         fr_q_cm02h[r] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (un_en_cm02h)
        un_q_cm02h[r*NL +: NL] <= wr_en_cm01h ? ad_cm01h & ~snt_q_cm02h[r*NL +: NL]
                                              : act_q_cm02h[r*NL +: NL] & ~snt_d_cm02h;
    end
    assign hu_cm02h[r] = |un_q_cm02h[r*NL +: NL];
    always_ff @(posedge miu_core_clk) begin
      if (ls_en_cm02h) begin
        snt_q_cm02h[r*NL +: NL] <= snt_d_cm02h;
        bk_q_cm02h[r*NL +: NL]  <= clr_cm02h ? '0 : bk_q_cm02h[r*NL +: NL] | bk_m_cm02h[r*NL +: NL];
        for (int l = 0; l < NL; l++)
          ld_q_cm02h[(r*NL + l)*LW +: LW] <=
              ({LW{clr_cm02h}}) |
              ({LW{!clr_cm02h && mk_cm02h[l]}} & rl_q_cm02h[r*LW +: LW]) |
              ({LW{!clr_cm02h && !mk_cm02h[l]}} & ld_q_cm02h[(r*NL + l)*LW +: LW]);
      end
    end

    // The stages: S1 into nx (a one-hot lane), nx's line into vn, vn into rq.
    logic nx_en_cm02h;
    assign nx_en_cm02h = mx_cm02h[r];
    always_ff @(posedge miu_core_clk) begin
      if (nx_en_cm02h) begin
        nx_q_cm02h[r*NL +: NL] <= s1_cm02h[r*NL +: NL];
        hn_q_cm02h[r*HB +: HB] <= s1h_cm02h[r*HB +: HB];
        hna_q_cm02h[r*HB +: HB] <= s1h_cm02h[r*HB +: HB];
        hnb_q_cm02h[r*HB +: HB] <= s1h_cm02h[r*HB +: HB];
        hnc_q_cm02h[r*HB +: HB] <= s1h_cm02h[r*HB +: HB];
      end
    end
    logic vn_en_cm02h;
    assign vn_en_cm02h = mv_cm02h[r];
    always_ff @(posedge miu_core_clk) begin
      if (vn_en_cm02h) begin
        vn_q_cm02h[r*AW +: AW]   <= nl_cm02h[r*AW +: AW];
        vl_n_q_cm02h[r*LW +: LW] <= nn_cm02h[r*LW +: LW];
        vno_q_cm02h[r*AW +: AW]  <= nl_cm02h[r*AW +: AW];
        vlo_q_cm02h[r*LW +: LW]  <= nn_cm02h[r*LW +: LW];
      end
    end
    logic rq_en_cm02h;
    assign rq_en_cm02h = mr_cm02h[r];
    always_ff @(posedge miu_core_clk) begin
      if (rq_en_cm02h) begin
        rq_q_cm02h[r*AW +: AW]  <= vn_q_cm02h[r*AW +: AW];
        rl_q_cm02h[r*LW +: LW]  <= vl_n_q_cm02h[r*LW +: LW];
        rqo_q_cm02h[r*AW +: AW] <= vn_q_cm02h[r*AW +: AW];
        rlo_q_cm02h[r*LW +: LW] <= vl_n_q_cm02h[r*LW +: LW];
      end
    end
    // The lanes on vn's line, compared as nx's line loads vn (eqn), and
    // rq's (eq), eqn's copy as vn moves to rq: each stands with its stage.
    logic eqn_en_cm02h;
    assign eqn_en_cm02h = mv_cm02h[r];
    always_ff @(posedge miu_core_clk) begin
      if (eqn_en_cm02h)
        for (int l = 0; l < NL; l++)
          eqn_q_cm02h[r*NL + l] <= vl_q_cm02h[(r*NL + l)*AW +: AW] == nl_cm02h[r*AW +: AW];
    end
    logic eq_en_cm02h;
    assign eq_en_cm02h = mr_cm02h[r];
    always_ff @(posedge miu_core_clk) begin
      if (eq_en_cm02h) eq_q_cm02h[r*NL +: NL] <= eqn_q_cm02h[r*NL +: NL];
    end
  end

  // ---- The requests out, by MQ entry -------------------------------------------
  // The pass's picks of an entry reach the stages two cycles on (pk, then
  // pm), so in a cycle the picks of the last two are not yet out of them.
  // rf: a request stands beyond last-but-one cycle's pick; rm: beyond last
  // cycle's too. Flops per entry, from the next cycle's stages. va/rt are
  // rq's, vn/tn vn's (the pass reads vn for a pick made right after
  // another of the entry).
  logic [NE-1:0] rf_q_cm02h, rm_q_cm02h;
  // A pick next cycle is read the cycle after: rq then (a pick next cycle
  // alone), vn then (after one this cycle too). The stages two cycles on,
  // from next cycle's (the D side) and pn, which is next cycle's pm.
  // An entry's record is picked exactly when pe names the entry (eh one-hot
  // by entry among the allocated records), so with sel that pick:
  //   rf = al & (vnv_d | (!sel & rqv_d))
  //   rm = al & (na_d  | (!sel & vnv_d & rqv_d))
  // and na_d = P | (Q & s1v), P (nx stays) and Q (S1 loads nx) from flops.
  // Each record term fans out to the entries alone, Q & s1v as one, so the
  // deep s1v meets the rest only in the entry's last OR.
  logic [NR-1:0] rfv_cm01h, fr2_cm01h, mp_cm01h, mw_cm01h, ms_cm01h;
  always_comb
    for (int r = 0; r < NR; r++) begin
      rfv_cm01h[r]  = al_q_cm02h[r] && vnv_d_cm02h[r];
      fr2_cm01h[r] = al_q_cm02h[r] && rqv_d_cm02h[r];
      mp_cm01h[r]  = al_q_cm02h[r] && !fr_q_cm02h[r] && na_q_cm02h[r] && !mv_cm02h[r];
      mw_cm01h[r]  = al_q_cm02h[r] && vnv_d_cm02h[r] && rqv_d_cm02h[r];
      ms_cm01h[r]  = al_q_cm02h[r] && !fr_q_cm02h[r] && mx_cm02h[r] && s1v_cm02h[r];
    end
  logic [NE-1:0] rf_d_cm01h, rm_d_cm01h;
  always_comb
    for (int e = 0; e < NE; e++) begin
      logic fa, fb, pa, wa, sv, sel;
      fa = 1'b0; fb = 1'b0; pa = 1'b0; wa = 1'b0; sv = 1'b0;
      for (int r = 0; r < NR; r++) begin
        fa |= eh_q_cm02h[r*NE + e] && rfv_cm01h[r];
        fb |= eh_q_cm02h[r*NE + e] && fr2_cm01h[r];
        pa |= eh_q_cm02h[r*NE + e] && mp_cm01h[r];
        wa |= eh_q_cm02h[r*NE + e] && mw_cm01h[r];
        sv |= eh_q_cm02h[r*NE + e] && ms_cm01h[r];   // eh stands in a record not allocated too
      end
      sel = pk_cm01h && pe_cm01h == EW'(e);
      rf_d_cm01h[e] = fa || (!sel && fb);
      rm_d_cm01h[e] = pa || sv || (!sel && wa);
    end
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      rf_q_cm02h <= '0;
      rm_q_cm02h <= '0;
    end else begin
      rf_q_cm02h <= rf_d_cm01h;
      rm_q_cm02h <= rm_d_cm01h;
    end
  end
  always_comb
    for (int e = 0; e < NE; e++) begin
      va_cm02h[e*AW +: AW] = '0;
      rt_cm02h[e*TW +: TW] = '0;
      vn_cm02h[e*AW +: AW] = '0;
      tn_cm02h[e*TW +: TW] = '0;
      for (int r = 0; r < NR; r++) begin
        va_cm02h[e*AW +: AW] |= {AW{eh_q_cm02h[r*NE + e] && alo_q_cm02h[r]}} & rqo_q_cm02h[r*AW +: AW];
        rt_cm02h[e*TW +: TW] |= {TW{eh_q_cm02h[r*NE + e] && alo_q_cm02h[r]}} &
                                {RW'(r), rlo_q_cm02h[r*LW +: LW]};
        vn_cm02h[e*AW +: AW] |= {AW{eh_q_cm02h[r*NE + e] && alo_q_cm02h[r]}} & vno_q_cm02h[r*AW +: AW];
        tn_cm02h[e*TW +: TW] |= {TW{eh_q_cm02h[r*NE + e] && alo_q_cm02h[r]}} &
                                {RW'(r), vlo_q_cm02h[r*LW +: LW]};
      end
    end
  assign rf_cm02h = rf_q_cm02h;
  assign rm_cm02h = rm_q_cm02h;
  // ---- Queries: the lanes of a tag, a cycle on ---------------------------------
  logic [NQ*NL-1:0] qm_q_cm03h;
  for (genvar j = 0; j < NQ; j++) begin : g_q
    logic qm_en_cm02h;
    assign qm_en_cm02h = qv_q_cm02h[j];
    logic [NL-1:0] qd_cm02h;
    always_comb begin
      qd_cm02h = '0;
      for (int r = 0; r < NR; r++)
        if (qt_q_cm02h[j*TW + LW +: RW] == RW'(r))
          for (int l = 0; l < NL; l++)
            qd_cm02h[l] = ld_q_cm02h[(r*NL + l)*LW +: LW] == qt_q_cm02h[j*TW +: LW] &&
                    snt_q_cm02h[r*NL + l] && !bk_q_cm02h[r*NL + l];
    end
    always_ff @(posedge miu_core_clk) begin
      if (qm_en_cm02h) qm_q_cm03h[j*NL +: NL] <= qd_cm02h;
    end
  end
  assign qm_cm03h = qm_q_cm03h;

  // ---- Completion out ----------------------------------------------------------
  logic [NR-1:0] dn_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) dn_q_cm02h <= '0;
    else
      for (int r = 0; r < NR; r++)
        // Every lane back leaves the stages empty: each holds an unsent
        // lane (pm_new). A load leaving now (an) is not complete.
        dn_q_cm02h[r] <= al_q_cm02h[r] && !fr_q_cm02h[r] &&
                         (bk_q_cm02h[r*NL +: NL] | bk_m_cm02h[r*NL +: NL]) == act_q_cm02h[r*NL +: NL] &&
                         !an_cm01h[r];
  end
  assign dn_cm02h = dn_q_cm02h;
  assign re_cm02h = eno_q_cm02h;

  // ---- Checks --------------------------------------------------------------------
  `CCV_ASSERT(tg_free, (tg_none_cm00h & ~{NS{rst_r01h}}) == '0)
  `CCV_ASSERT(av_tg, rst_r01h || (av_cm01h & ~ar_tgv_cm01h) == '0)
  logic [NR*NL-1:0] un_chk_cm02h;      // un_q is act & ~snt wherever a record is allocated
  always_comb
    for (int r = 0; r < NR; r++)
      un_chk_cm02h[r*NL +: NL] = {NL{al_q_cm02h[r]}} &
                                 (un_q_cm02h[r*NL +: NL] ^ (act_q_cm02h[r*NL +: NL] & ~snt_q_cm02h[r*NL +: NL]));
  `CCV_ASSERT(un_as, rst_r01h || un_chk_cm02h == '0)
  `CCV_ASSERT(fr_al, rst_r01h || (fr_cm01h & ~al_q_cm02h) == '0)
  // A mark names a request in rq, whose own lane is unsent: no request
  // in the stages shares a line with an earlier one.
  `CCV_ASSERT(pm_rq, rst_r01h || (pm_q_cm02h & ~rqv_q_cm02h) == '0)
  logic [NR-1:0] pm_un_cm02h;
  always_comb
    for (int r = 0; r < NR; r++)
      pm_un_cm02h[r] = !pm_q_cm02h[r] || fel_cm02h[r] || |(un_cm02h[r*NL +: NL] & rqd_cm02h[r*NL +: NL]);
  `CCV_ASSERT(pm_new, rst_r01h || pm_un_cm02h == '1)
  `CCV_ASSERT(cnt_rng, rst_r01h || CW'(NR) >= cnt_q_cm02h)
  logic [NS-1:0] ar_tgv_cm01h;
  always_comb
    for (int k = 0; k < NS; k++) ar_tgv_cm01h[k] = |tg_q_cm01h[k*NR +: NR];

endmodule
`undef CCV_CLK
`undef CCV_RST
