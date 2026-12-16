//===-- miu_rec.sv - MIU memop records: the loads off the hit path ---------===//
//
// Spec: CCV per-block architecture specs, MIU tab, "Slice 2: loads off the
//       hit path" (MA, spec rev 260), Records as split by MA-53 and MI-85
//       (MA revs 312 and 314; MIU tab rev 279): miu_rec, one instance, A2 on.
//
// A load whose first pass does not stand (an A2 drop of any cause, a bank
// loser, the A1 hold, no req_id, a memop held at A2) leaves the hit path
// and takes a record. Since the split, a memop's send state (its lanes'
// lines, sent bits, request stages and rf) is its MQ entry's (miu_snd, one
// instance an entry), and the record proper keeps what a response needs once
// the entry may be gone: its MQ entry, the active mask and, per lane, back and
// a 5-bit leader. NR (CCV_MIU_MEMOPS_INFLIGHT) records, in flops.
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
// this module's flop of the spend, never av); only av allocates it. The
// record a load targets goes out on ar as it is chosen, which its entry
// takes when it spends (MA rev 381) and its tags carry.
//
// Leaders. A lane's leader starts as the lane itself (set at the free, so
// a record is ready when written), so a lane no pass has
// marked never matches another lane's tag, and the record needs no sent bit
// (MI's row on MA-53, (1)). An entry's pick marks its lanes (miu_snd's mv a
// cycle ahead, then mt, {record, L}, and ml, its lanes): they take leader L.
//
// Failures at A1 or A2 (a TLB miss, an A2 drop or bank loss; NF ports, 8)
// name {record, L}: the lanes whose leader is L and not back, the mark in
// flight counted as written, go to the record's entry (fe a cycle ahead of
// fl), which clears their sent so they are asked again. Failures after DCU
// answered never reach here: they keep their req_id and are asked again from
// miu_ids' row (MI-85, MA rev 314). A response that goes (miu_rsp's) marks
// back on {record, L}'s lanes (bv). A query (qv) reads the lanes of
// {record, L} into qm a cycle on, for steering at R1 (miu_hitq). A record is
// complete (dn) when back equals its active mask; miu_late frees it (fr).
//
// The copy (MI-187, MA rev 508): what a response or completion reads once
// the entry may be gone, written with the record at A2 and read by record
// (cp): the entry's echo (miu_mq's HI view, 64 bits), its A1 view's
// chwidth, pipes, xfer_size and xfer_signed (xa), and each lane's address
// [6:0], the lane map (miu_agu8's A2 flops, as the entry's lines are). Each
// slot reads its entry's echo and A1 bits from miu_mq's flops by its A2
// entry (ae, a 40:1 AND-OR), so nothing a response reads comes from the
// entry after its free (MA-54).
//
// Not here yet: the window-fill hook, and the due stamp, inelig and promise,
// which miu_late keeps by record.
//
// Stages (tags _cmNNh, this module's own count): the A1 spend at 00, the A2
// flops and every other input at 01, the state (records, reservations, the
// input ports' flops) at 02, the query's lanes and the failed lanes out at
// 03. Inputs are other modules' flops; every enable comes from this module's
// own flops (CG-5); every output comes straight from a flop, with a
// (* keep *) copy where a register is read inside as well.
//
// The reference is the MIU model's records (sim/miu/miu_block.cpp, Job's
// lines, recFull) as slice 2 restates them; test/miu/rec_tb.cpp holds this
// module and the entries' miu_snd together to a value model of the rules
// above (test/miu/rec_top.sv).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_rec #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                                   // slots, 4
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT,                         // records, 8
  parameter  int NL = ccv_params_pkg::CCV_WARP_LANES,                                  // lanes, 32
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int NF = 2 * ccv_params_pkg::CCV_MIU_PIPES,                               // failure ports, 8
  parameter  int NB = ccv_params_pkg::CCV_MIU_PIPES,                                   // back ports, 4
  parameter  int NQ = ccv_params_pkg::CCV_MIU_PIPES,                                   // query ports, 4
  localparam int LW = $clog2(NL),
  localparam int RW = $clog2(NR),
  localparam int TW = RW + LW,                                                         // a tag {record, L}
  localparam int EW = $clog2(NE),
  localparam int CW = $clog2(NR + 1),
  // The copy (MI-187): the echo (miu_mq's HI view: rob_tag, done_row,
  // rs_idx, phys_dst, dst_pos, phys_pred, issue_mask), the A1 bits
  // ({chwidth, pipes, xfer_size, xfer_signed}) and the lane map, first most
  // significant.
  parameter  int HW = ccv_prov_pkg::CCV_P_W_ROB_TAG + 2 + ccv_prov_pkg::CCV_P_W_RS_IDX +
                      ccv_prov_pkg::CCV_P_W_PHYS_REG + ccv_params_pkg::CCV_W_PHYS_POS +
                      ccv_prov_pkg::CCV_P_W_PHYS_PRED + NL,                              // 64
  parameter  int XA = ccv_params_pkg::CCV_W_CHWIDTH + ccv_params_pkg::CCV_MIU_PIPES + 3,   // 9
  localparam int LB = 7,                                                               // a lane's address [6:0]
  localparam int CP = HW + XA + NL*LB                                                  // 297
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
  output logic [NS*RW-1:0]   ar_cm01h,      // slot k's target record (valid with the spend's flop, a cycle on)
  // ---- A2: the copy's sources (MI-187) -------------------------------------
  input  logic [NE*HW-1:0]   hi_cm01h,      // miu_mq's echo, by entry (its flops)
  input  logic [NE*XA-1:0]   xa_cm01h,      // miu_mq's A1 bits, by entry (its flops)
  input  logic [NS*NL*LB-1:0] lo_cm01h,     // slot k's lanes' address [6:0] (miu_agu8's A2 flops)
  // ---- the entries' marks (miu_snd's): a cycle ahead, then tag and lanes ---
  input  logic [NE-1:0]      mv_cm01h,
  input  logic [NE*TW-1:0]   mt_cm02h,      // {record, L}, zero where no mark stands
  input  logic [NE*NL-1:0]   ml_cm02h,      // its lanes, zero likewise
  // ---- outcomes, by tag ----------------------------------------------------
  // Each valid leads its tag by a cycle (the tag's flops open on this
  // module's flop of the valid, CG-5).
  input  logic [NF-1:0]      fv_cm00h,      // a pass failed at A1 or A2
  input  logic [NF*TW-1:0]   ft_cm01h,
  input  logic [NB-1:0]      bv_cm00h,      // a pass's data went: its lanes are back
  input  logic [NB*TW-1:0]   bt_cm01h,
  input  logic [NQ-1:0]      qv_cm00h,      // which lanes a tag holds
  input  logic [NQ*TW-1:0]   qt_cm01h,
  output logic [NQ*NL-1:0]   qm_cm03h,      //   a cycle on
  // ---- the failed lanes, to the entries (miu_snd's fe and fl) --------------
  output logic [NE-1:0]      fe_cm02h,      // entry e has lanes to clear, a cycle ahead
  output logic [NE*NL-1:0]   fl_cm03h,      //   the lanes
  // ---- the records, to miu_late --------------------------------------------
  output logic [NR-1:0]      dn_cm02h,      // complete: every active lane back
  output logic [NR*EW-1:0]   re_cm02h,      // its MQ entry
  input  logic [NR-1:0]      fr_cm01h,      // freed (its completion)
  // ---- the copy, to miu_rsp and miu_late (MI-187) ----------------------------
  output logic [NR*CP-1:0]   cp_cm02h
);

  if (NR < NS || NR % NS != 0 || NR % 4 != 0 || (1 << LW) != NL || NR > (1 << RW)) begin : g_chk
    $error("miu_rec: %0d records for %0d slots, %0d lanes", NR, NS, NL);
  end

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- The records' control (a few flops each, outside the gates) ---------
  (* keep *) logic [NR-1:0] al_q_cm02h;   // allocated
  logic [NR-1:0] fr_q_cm02h;           // freed last cycle
  (* keep *) logic [NS*RW-1:0] tgb_q_cm01h;     // slot k's target record (A2), out
  (* keep *) logic [NS*RW-1:0] tgb_in_q_cm01h;  //   its copy for the paths inside
  logic [NS*NR-1:0] tg_cm01h;          //   decoded, one-hot
  (* keep *) logic [NR*EW-1:0] eno_q_cm02h;   // the MQ entry, out
  logic [NR*NE-1:0] eh_q_cm02h;        // the MQ entry, one-hot
  logic [NR*NL-1:0] act_q_cm02h;
  logic [NR*NL-1:0] bk_q_cm02h;
  logic [NR*NL*LW-1:0] ld_q_cm02h;     // each lane's leader
  logic [NR-1:0] dn_q_cm02h;           // complete

  // ---- Reservations --------------------------------------------------------
  // The count after last cycle, plus what came back: a standing hit's
  // return a cycle late (its flop, rr_q) and the frees two cycles late
  // (MI-105, MA rev 361): counted by quarters into flops, then summed into
  // a flop, so the count adds four operands and fr's 80-bit count is off
  // its path. A freed record is reusable a cycle later than before. From
  // flops alone, so rq only selects: the count and rge for each number of
  // spends. Last cycle's spends are the target valids' (tgv, a flop of rq).
  localparam int BW2 = $clog2(NR + NS + NR + 1);
  localparam int FQ = NR / 4;          // records a free quarter counts
  // The back and query tags' L copies' groups: four, one a quarter, up to
  // 64 records; eight past it, so a copy's net stays near ten records'
  // lanes (MA rev 529: at 80 a quarter's copy fed 293 loads).
  localparam int TG = (NR > 64) ? 8 : 4;
  localparam int TQ = (NR + TG - 1) / TG;   // records a copy feeds
  localparam int FW = $clog2(FQ + 1);
  logic [CW-1:0] cnt_q_cm02h;          // free reservations, before last cycle's spends
  logic [CW-1:0] rrc_q_cm02h;          // returns counted, flopped (a cycle late)
  logic [CW-1:0] frs_q_cm02h;          // last cycle's frees counted, a cycle on
  logic [NS-1:0] tgv_q_cm01h;          // slot k spent last cycle (its target's valid)
  localparam int SW = $clog2(NS + 1);
  logic [SW-1:0] spn_q_cm01h;          // how many spent last cycle (rq's count, flopped)
  logic [SW-1:0] nq_cm00h;             // how many spend now
  always_comb begin
    nq_cm00h = '0;
    for (int k = 0; k < NS; k++) nq_cm00h = nq_cm00h + SW'(rq_cm00h[k]);
  end
  logic [NS-1:0] pv_d_cm00h;           // each quarter's preselection, valid next cycle
  logic [BW2-1:0] base_cm02h;
  always_comb begin
    base_cm02h = BW2'(cnt_q_cm02h) - BW2'(spn_q_cm01h) + BW2'(rrc_q_cm02h) + BW2'(frs_q_cm02h);
  end
  logic [CW-1:0] rrc_cm01h;
  always_comb begin
    rrc_cm01h = '0;
    for (int i = 0; i < NS; i++) rrc_cm01h = rrc_cm01h + CW'(rr_cm01h[i]);
  end
  // The frees' count, a cycle after fr_q. Past 16 records by the quarters'
  // flops (frq, the same cycle as fr_q), whose sum is shallow; up to 16 the
  // count of fr_q itself, which is as shallow, so frq's flops (written every
  // cycle, outside the gates) are not built.
  logic [CW-1:0] frs_cm02h;
  if (NR > 16) begin : g_frq
    logic [4*FW-1:0] frq_q_cm02h;      // last cycle's frees counted, by quarters
    logic [4*FW-1:0] frq_cm01h;
    always_comb
      for (int q = 0; q < 4; q++) begin
        logic [FW-1:0] n;
        n = '0;
        for (int i = q * FQ; i < (q + 1) * FQ; i++) n = n + FW'(fr_cm01h[i]);
        frq_cm01h[q*FW +: FW] = n;
      end
    always_ff @(posedge miu_core_clk) begin
      if (rst_r01h) frq_q_cm02h <= '0;
      else          frq_q_cm02h <= frq_cm01h;
    end
    always_comb begin
      frs_cm02h = '0;
      for (int q = 0; q < 4; q++) frs_cm02h = frs_cm02h + CW'(frq_q_cm02h[q*FW +: FW]);
    end
  end else begin : g_frn
    always_comb begin
      frs_cm02h = '0;
      for (int r = 0; r < NR; r++) frs_cm02h = frs_cm02h + CW'(fr_q_cm02h[r]);
    end
  end
  // rge: the thermometer of base (from flops), shifted down by the number
  // of spending slots, one-hot (from rq alone): one AND-OR, no adder on rq
  // and no chain of muxes on base.
  logic [NS-1:0] rge_d_cm02h;
  always_comb begin
    logic [2*NS-1:0] th;
    logic [NS:0] sn;
    for (int m = 0; m < 2*NS; m++) th[m] = base_cm02h >= BW2'(m + 1);
    for (int n = 0; n < NS + 1; n++) sn[n] = nq_cm00h == SW'(n);
    rge_d_cm02h = '0;
    for (int n = 0; n < NS + 1; n++)
      for (int j = 0; j < NS; j++)
        rge_d_cm02h[j] |= sn[n] && th[j + n];
    // And no more spends than next cycle's preselections (MA rev 338).
    begin
      logic [CW-1:0] np;
      np = '0;
      for (int q = 0; q < NS; q++) np = np + CW'(pv_d_cm00h[q]);
      for (int j = 0; j < NS; j++) rge_d_cm02h[j] &= np >= CW'(j + 1);
    end
  end
  logic [NS-1:0] rge_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      rrc_q_cm02h <= '0;
      frs_q_cm02h <= '0;
    end else begin
      rrc_q_cm02h <= rrc_cm01h;
      frs_q_cm02h <= frs_cm02h;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      cnt_q_cm02h <= CW'(NR);
      rge_q_cm02h <= '0;                // the preselections fill first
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
      if (av_cm01h[k]) an_cm01h |= tg_cm01h[k*NR +: NR];
  end
  logic [NR-1:0] al_d_cm01h;
  assign al_d_cm01h = (al_q_cm02h & ~fr_q_cm02h) | an_cm01h;
  // Next cycle's targets (MA rev 338, MIU tab rev 288): the records in NS
  // quarters of NR/NS, each quarter's next free record preselected in a
  // flop (ps, valid pv), as miu_ids preselects its req_ids. The k-th
  // spending slot takes the k-th valid preselection; rq only selects among
  // four. A quarter whose preselection went, or has none, refills from the
  // lowest record of its quarter in fz, which is from flops alone: not
  // allocated after this cycle's frees, none of last cycle's targets (a
  // target's reservation is still out, so the count never promises one of
  // them), and not the quarter's own preselection. So a freed record is a
  // target a cycle after its free at the soonest, and rge holds the spends
  // to the preselections (above). The depth is a find-first over NR/NS, not
  // a rank over NR (MI-99: the rank was 64 NGD at 80 records).
  // A preselection is held by its index in its quarter (QI bits); the
  // quarter supplies the rest, so the record is a constant plus it.
  localparam int QN = NR / NS;
  localparam int QI = QN > 1 ? $clog2(QN) : 1;
  logic [NS*QI-1:0] ps_q_cm00h;        // quarter q's preselected record, in q
  logic [NS-1:0]    pv_q_cm00h;        //   valid
  logic [NS*QI-1:0] ps_d_cm00h;
  logic [NS*RW-1:0] psr_cm00h;         // the preselections as records
  logic [NS*RW-1:0] tgb_d_cm00h;
  // Last cycle's targets, for the refill's exclusion (fz). Past 64 records
  // from their own kept copy of the spend's flops, so the refill does not
  // read the decode that writes every record's lanes and copy (333 loads at
  // 80, 25.7 NGD; MA rev 529); up to 64 from that decode itself.
  logic [NR-1:0] tgx_cm01h;
  logic [NS-1:0]    tg_none_cm00h;
  always_comb begin
    logic [NR-1:0] t, fz;
    logic [NS*NS-1:0] sk;              // slot k is the j-th spender
    logic [NS*NS-1:0] qk;              // quarter q is the j-th valid preselection
    logic [NS*NS-1:0] dq;              // slot k takes quarter q
    logic [NS-1:0] tk;                 // quarter q's preselection is taken
    for (int q = 0; q < NS; q++)
      psr_cm00h[q*RW +: RW] = RW'(q*QN) + RW'(ps_q_cm00h[q*QI +: QI]);
    t = tgx_cm01h;
    fz = ~(al_q_cm02h & ~fr_q_cm02h) & ~t;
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
      tg_none_cm00h[k] = rq_cm00h[k] && dq[k*NS +: NS] == '0;
    end
    // Each quarter's refill: its lowest record in fz but its preselection.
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
  // Written every cycle (4 x QI + 4 flops, within the 2%).
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      ps_q_cm00h <= '0;
      pv_q_cm00h <= '0;
    end else begin
      ps_q_cm00h <= ps_d_cm00h;
      pv_q_cm00h <= pv_d_cm00h;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      tgb_q_cm01h <= '0;
      tgb_in_q_cm01h <= '0;
      tgv_q_cm01h <= '0;
      spn_q_cm01h <= '0;
    end else begin
      tgb_q_cm01h <= tgb_d_cm00h;
      tgb_in_q_cm01h <= tgb_d_cm00h;
      tgv_q_cm01h <= rq_cm00h;
      spn_q_cm01h <= nq_cm00h;
    end
  end
  always_comb
    for (int k = 0; k < NS; k++)
      for (int r = 0; r < NR; r++)
        tg_cm01h[k*NR + r] = tgv_q_cm01h[k] && tgb_in_q_cm01h[k*RW +: RW] == RW'(r);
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
  // Slot k's target, out as it stands (MA rev 381): the entries take it
  // under their own flop of the spend, so no copy a cycle on. tgb_q drives
  // only ar; the paths inside start at tgb_in_q, the same source and enable
  // (MA rev 394: a copy, not a waiver; at every record count).
  assign ar_cm01h = tgb_q_cm01h;

  // ---- The input ports' flops ------------------------------------------------
  // Each outcome and query, flopped with its tag, so every group below opens
  // on this module's own flops. A port matches record r by the tag's record.
  logic [NF-1:0] fv_q_cm01h, fv_q_cm02h;
  // Each port's record, one-hot, decoded before its flop so the lanes'
  // gather opens on it (MA rev 529: 28.4 NGD at 80 records decoded after).
  logic [NR*NF-1:0] fm_q_cm02h;
  // Past 64 records the lanes' gather reads its own copies, one per FC
  // lane groups (MI on MA rev 548: fm_q's 208 loads put the gather at 25.1
  // NGD at 80 records); fm_q feeds the entries' gather alone.
  localparam int FC = (NR > 64) ? 4 : 1;
  logic [FC*NR*NF-1:0] fml_cm02h;
  // The failure tags' L, each with its complement: one copy a port, read
  // only by the lanes of the record its tag names (below).
  (* keep *) logic [NF*LW-1:0] ftl_q_cm02h, ftn_q_cm02h;
  logic [NB-1:0] bv_q_cm01h, bv_q_cm02h;  (* keep *) logic [NB*RW-1:0] btr_q_cm02h;
  (* keep *) logic [TG*NB*LW-1:0] btl_q_cm02h, btn_q_cm02h;   // the back tags' L likewise
  logic [NQ-1:0] qv_q_cm01h, qv_q_cm02h;  (* keep *) logic [NQ*RW-1:0] qtr_q_cm02h;
  (* keep *) logic [TG*NQ*LW-1:0] qtl_q_cm02h, qtn_q_cm02h;   // the query tags' L likewise
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      fv_q_cm01h <= '0; bv_q_cm01h <= '0; qv_q_cm01h <= '0;
    end else begin
      fv_q_cm01h <= fv_cm00h; bv_q_cm01h <= bv_cm00h; qv_q_cm01h <= qv_cm00h;
    end
  end
  // The tags, and each port's second valid with them: written whenever a
  // valid of its kind is in, and the cycle after, to clear the valids.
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
  if (NR > 64) begin : g_fml
    (* keep *) logic [FC*NR*NF-1:0] fml_q_cm02h;
    always_ff @(posedge miu_core_clk) begin
      if (ft_en_cm02h) begin
        for (int c = 0; c < FC; c++)
          for (int j = 0; j < NF; j++)
            for (int r = 0; r < NR; r++)
              fml_q_cm02h[(c*NR + r)*NF + j] <= !rst_r01h && fv_q_cm01h[j] && ft_cm01h[j*TW + LW +: RW] == RW'(r);
      end
    end
    assign fml_cm02h = fml_q_cm02h;
  end else begin : g_fmn
    assign fml_cm02h = fm_q_cm02h;
  end
  always_ff @(posedge miu_core_clk) begin
    if (bt_en_cm02h) begin
      for (int j = 0; j < NB; j++) begin
        btr_q_cm02h[j*RW +: RW] <= bt_cm01h[j*TW + LW +: RW];
        for (int q = 0; q < TG; q++) begin
          btl_q_cm02h[(q*NB + j)*LW +: LW] <= bt_cm01h[j*TW +: LW];
          btn_q_cm02h[(q*NB + j)*LW +: LW] <= ~bt_cm01h[j*TW +: LW];
        end
      end
      bv_q_cm02h <= rst_r01h ? '0 : bv_q_cm01h;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (qt_en_cm02h) begin
      for (int j = 0; j < NQ; j++) begin
        qtr_q_cm02h[j*RW +: RW] <= qt_cm01h[j*TW + LW +: RW];
        for (int q = 0; q < TG; q++) begin
          qtl_q_cm02h[(q*NQ + j)*LW +: LW] <= qt_cm01h[j*TW +: LW];
          qtn_q_cm02h[(q*NQ + j)*LW +: LW] <= ~qt_cm01h[j*TW +: LW];
        end
      end
      qv_q_cm02h <= rst_r01h ? '0 : qv_q_cm01h;
    end
  end

  // Per record: which ports name it (decoded from the flops).
  logic [NR*NF-1:0] fm_cm02h;
  logic [NR*NB-1:0] bm_cm02h;
  always_comb
    for (int r = 0; r < NR; r++) begin
      for (int j = 0; j < NF; j++)
        fm_cm02h[r*NF + j] = fm_q_cm02h[r*NF + j];
      for (int j = 0; j < NB; j++)
        bm_cm02h[r*NB + j] = bv_q_cm02h[j] && btr_q_cm02h[j*RW +: RW] == RW'(r);
    end

  // ---- The marks -----------------------------------------------------------------
  // At most one entry is picked a cycle. Its mv names the records it may mark,
  // by the entry's record (eh); the tag and lanes come a cycle on, zero from
  // every other entry, so they are ORed with no select.
  // One mark a cycle names one record, so the flops hold it encoded (RW
  // and a valid, written every cycle), decoded for the leaders' enables.
  logic          mqv_d_cm01h;
  logic [RW-1:0] mqr_d_cm01h;
  always_comb begin
    mqv_d_cm01h = 1'b0;
    mqr_d_cm01h = '0;
    for (int r = 0; r < NR; r++) begin
      logic m;
      m = 1'b0;
      for (int e = 0; e < NE; e++) m |= mv_cm01h[e] && eh_q_cm02h[r*NE + e];
      m = m && al_q_cm02h[r];
      mqv_d_cm01h |= m;
      mqr_d_cm01h |= {RW{m}} & RW'(r);
    end
  end
  logic          mqv_q_cm02h;          // a mark stands this cycle
  logic [RW-1:0] mqr_q_cm02h;          //   of this record
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      mqv_q_cm02h <= 1'b0;
      mqr_q_cm02h <= '0;
    end else begin
      mqv_q_cm02h <= mqv_d_cm01h;
      mqr_q_cm02h <= mqr_d_cm01h;
    end
  end
  logic [NR-1:0] mq_cm02h;             // record r's mark stands this cycle
  always_comb
    for (int r = 0; r < NR; r++) mq_cm02h[r] = mqv_q_cm02h && mqr_q_cm02h == RW'(r);
  logic [LW-1:0] mll_cm02h;             // the mark's L
  logic [NL-1:0] mm_cm02h;             //   and its lanes
  always_comb begin
    mll_cm02h = '0; mm_cm02h = '0;
    for (int e = 0; e < NE; e++) begin
      mll_cm02h |= mt_cm02h[e*TW +: LW];
      mm_cm02h |= ml_cm02h[e*NL +: NL];
    end
  end

  // ---- The records -------------------------------------------------------------
  // Failed and back lanes: the leader is a named tag's L, not back. Both
  // read the written leaders only: a mark standing this cycle is not yet
  // counted, so a failure of its L leaves its lanes sent, and they return
  // with L's re-ask (L leads itself at its pick, so that re-ask carries
  // them). The mark's lanes and tag meet the leaders only in their write.
  // A failure names one record, so its lanes are compared once, on the
  // leaders and back bits of the record its tag names, and gathered to the
  // entries by port (NF ways), not by record (NR ways): in the record-major
  // form every record-lane's failure fed all NE entries' gathers (25.9 NGD
  // at 80 records; MA rev 529).
  logic [NF*NL-1:0] fpl_cm02h;         // port j's failed lanes
  logic [NF*NE-1:0] fpe_cm02h;         // port j's record is entry e's, allocated
  always_comb
    for (int j = 0; j < NF; j++) begin
      logic [NL*LW-1:0] d;
      logic [NL-1:0] k;
      logic [LW-1:0] t, tn;
      d = '0; k = '0;
      fpe_cm02h[j*NE +: NE] = '0;
      for (int r = 0; r < NR; r++) begin
        for (int l = 0; l < NL; l++) begin
          logic m;
          m = fml_cm02h[((l / (NL / FC))*NR + r)*NF + j];
          d[l*LW +: LW] |= {LW{m}} & ld_q_cm02h[(r*NL + l)*LW +: LW];
          k[l] |= m && bk_q_cm02h[r*NL + l];
        end
        for (int e = 0; e < NE; e++)
          fpe_cm02h[j*NE + e] |= fm_cm02h[r*NF + j] && eh_q_cm02h[r*NE + e] && al_q_cm02h[r];
      end
      t  = ftl_q_cm02h[j*LW +: LW];
      tn = ftn_q_cm02h[j*LW +: LW];
      for (int l = 0; l < NL; l++)
        fpl_cm02h[j*NL + l] = &((d[l*LW +: LW] & t) | (~d[l*LW +: LW] & tn)) && !k[l];
    end
  logic [NR*NL-1:0] bk_m_cm02h;
  always_comb
    for (int r = 0; r < NR; r++) begin
      for (int l = 0; l < NL; l++) begin
        logic b;
        b = 1'b0;
        for (int j = 0; j < NB; j++) begin
          logic [LW-1:0] d, t, tn;
          d  = ld_q_cm02h[(r*NL + l)*LW +: LW];
          t  = btl_q_cm02h[((r / TQ)*NB + j)*LW +: LW];
          tn = btn_q_cm02h[((r / TQ)*NB + j)*LW +: LW];
          b |= bm_cm02h[r*NB + j] && &((d & t) | (~d & tn));
        end
        bk_m_cm02h[r*NL + l] = b && !bk_q_cm02h[r*NL + l];
      end
    end

  // The copy each slot writes (MI-187): its A2 entry's echo and A1 bits, a
  // 40:1 AND-OR on miu_mq's flops, and its lanes' address [6:0].
  logic [NS*CP-1:0] sc_cm01h;
  always_comb
    for (int k = 0; k < NS; k++) begin
      logic [HW-1:0] h;
      logic [XA-1:0] x;
      h = '0; x = '0;
      for (int e = 0; e < NE; e++) begin
        h |= {HW{ae_cm01h[k*EW +: EW] == EW'(e)}} & hi_cm01h[e*HW +: HW];
        x |= {XA{ae_cm01h[k*EW +: EW] == EW'(e)}} & xa_cm01h[e*XA +: XA];
      end
      sc_cm01h[k*CP +: CP] = {h, x, lo_cm01h[k*NL*LB +: NL*LB]};
    end
  logic [NR*CP-1:0] cp_q_cm02h;

  // The storage a load writes in A2: its target's, from its slot's flops.
  for (genvar r = 0; r < NR; r++) begin : g_rec
    // Written when a slot targets it (the load may or may not leave).
    logic wr_en_cm01h;
    always_comb begin
      wr_en_cm01h = 1'b0;
      for (int k = 0; k < NS; k++) wr_en_cm01h |= tg_cm01h[k*NR + r];
    end
    logic [NL-1:0]    ad_cm01h;
    logic [EW-1:0]    ed_cm01h;
    always_comb begin
      ad_cm01h = '0; ed_cm01h = '0;
      for (int k = 0; k < NS; k++) begin
        ad_cm01h |= {NL{tg_cm01h[k*NR + r]}} & am_cm01h[k*NL +: NL];
        ed_cm01h |= {EW{tg_cm01h[k*NR + r]}} & ae_cm01h[k*EW +: EW];
      end
    end
    // Allocated shares the gate: it rises with a write (a load that
    // leaves) and falls with the free, which clears the rest (read only
    // while allocated). A target is a free record, so never freed as it is
    // written.
    logic rw_en_cm01h;
    assign rw_en_cm01h = wr_en_cm01h || fr_q_cm02h[r] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (rw_en_cm01h) begin
        act_q_cm02h[r*NL +: NL] <= wr_en_cm01h ? ad_cm01h : '0;
        eno_q_cm02h[r*EW +: EW] <= wr_en_cm01h ? ed_cm01h : '0;
        for (int e = 0; e < NE; e++) eh_q_cm02h[r*NE + e] <= wr_en_cm01h && ed_cm01h == EW'(e);
        al_q_cm02h[r] <= !rst_r01h && al_d_cm01h[r];
      end
    end
    // The copy: written with the target (read only while allocated).
    logic [CP-1:0] cd_cm01h;
    always_comb begin
      cd_cm01h = '0;
      for (int k = 0; k < NS; k++) cd_cm01h |= {CP{tg_cm01h[k*NR + r]}} & sc_cm01h[k*CP +: CP];
    end
    always_ff @(posedge miu_core_clk) begin
      if (wr_en_cm01h) cp_q_cm02h[r*CP +: CP] <= cd_cm01h;
    end

    // The leaders: each lane its own from the free (and the reset), so a
    // record is ready before any write targets it; L where a mark names it.
    // An AND-OR under the record's one enable, so the lanes' holds stay in
    // the record's gate (no per-lane enable from the mark's lanes).
    logic ld_en_cm02h;
    assign ld_en_cm02h = fr_q_cm02h[r] || mq_cm02h[r] || rst_r01h;
    logic  lc_cm02h;   // back to each lane its own
    assign lc_cm02h = fr_q_cm02h[r] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (ld_en_cm02h)
        for (int l = 0; l < NL; l++)
          ld_q_cm02h[(r*NL + l)*LW +: LW] <=
              ({LW{lc_cm02h}} & LW'(l)) |
              ({LW{!lc_cm02h && mm_cm02h[l]}} & mll_cm02h) |
              ({LW{!lc_cm02h && !mm_cm02h[l]}} & ld_q_cm02h[(r*NL + l)*LW +: LW]);
    end

    // Back and complete, under the record's one gate: a response, or the
    // free (which clears both, ready for the next record). Nothing else
    // moves complete: a write lands only on a free record (complete low)
    // and leaves it incomplete (a leaving load has an active lane, av_act).
    // So complete falls a cycle after this module's flop of the free, two
    // after fr, and miu_late masks the records it freed in its last two
    // cycles.
    logic bk_en_cm02h;
    assign bk_en_cm02h = (|bm_cm02h[r*NB +: NB]) || fr_q_cm02h[r] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (bk_en_cm02h) begin
        bk_q_cm02h[r*NL +: NL] <= (fr_q_cm02h[r] || rst_r01h) ? '0
                                : bk_q_cm02h[r*NL +: NL] | bk_m_cm02h[r*NL +: NL];
        dn_q_cm02h[r] <= !rst_r01h && al_q_cm02h[r] && !fr_q_cm02h[r] &&
                         (bk_q_cm02h[r*NL +: NL] | bk_m_cm02h[r*NL +: NL]) == act_q_cm02h[r*NL +: NL];
      end
    end
  end

  // Freed last cycle (written every cycle: a flop of fr, the gates' enable).
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) fr_q_cm02h <= '0;
    else          fr_q_cm02h <= fr_cm01h;
  end

  // ---- The failed lanes out, by entry ---------------------------------------------
  // fe from the ports' first flops (a record's entry by the tag), fl a cycle
  // on from the records' failed lanes.
  logic [NE-1:0] fe_q_cm02h, fe_d_cm01h;
  always_comb
    for (int e = 0; e < NE; e++) begin
      fe_d_cm01h[e] = 1'b0;
      for (int j = 0; j < NF; j++)
        for (int r = 0; r < NR; r++)
          fe_d_cm01h[e] |= fv_q_cm01h[j] && ft_cm01h[j*TW + LW +: RW] == RW'(r) &&
                           eh_q_cm02h[r*NE + e] && al_q_cm02h[r];
    end
  logic fe_en_cm01h;
  assign fe_en_cm01h = ft_en_cm02h || (|fe_q_cm02h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (fe_en_cm01h) fe_q_cm02h <= rst_r01h ? '0 : fe_d_cm01h;
  end
  assign fe_cm02h = fe_q_cm02h;
  logic [NE*NL-1:0] fl_q_cm03h;
  // Each entry's lanes load with fe and clear the cycle after (the entry
  // reads them only under its flop of fe), so the flops change when enabled.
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

  // ---- Queries: the lanes of a tag, a cycle on ---------------------------------
  logic [NQ*NL-1:0] qm_q_cm03h;
  for (genvar j = 0; j < NQ; j++) begin : g_q
    logic qm_en_cm02h;
    assign qm_en_cm02h = qv_q_cm02h[j];
    logic [NL-1:0] qd_cm02h;
    always_comb begin
      // One record matches, so an AND-OR over the records, not a priority
      // chain: a chain of NR ifs is NR muxes deep (64.4 NGD at 80, MI-102).
      qd_cm02h = '0;
      for (int r = 0; r < NR; r++)
        for (int l = 0; l < NL; l++) begin
          logic [LW-1:0] d, t, tn;
          d  = ld_q_cm02h[(r*NL + l)*LW +: LW];
          t  = qtl_q_cm02h[((r / TQ)*NQ + j)*LW +: LW];
          tn = qtn_q_cm02h[((r / TQ)*NQ + j)*LW +: LW];
          qd_cm02h[l] |= qtr_q_cm02h[j*RW +: RW] == RW'(r) &&
                         &((d & t) | (~d & tn)) && !bk_q_cm02h[r*NL + l];
        end
    end
    always_ff @(posedge miu_core_clk) begin
      if (qm_en_cm02h) qm_q_cm03h[j*NL +: NL] <= qd_cm02h;
    end
  end
  assign qm_cm03h = qm_q_cm03h;

  // ---- Completion out (the records' dn, above) ----------------------------------
  assign dn_cm02h = dn_q_cm02h;
  assign re_cm02h = eno_q_cm02h;
  assign cp_cm02h = cp_q_cm02h;

  // ---- Checks --------------------------------------------------------------------
  logic [NS-1:0] ar_tgv_cm01h;
  always_comb begin
    for (int k = 0; k < NS; k++) ar_tgv_cm01h[k] = tgv_q_cm01h[k];
  end
  logic [NS-1:0] am_nz_cm01h;
  always_comb begin
    for (int k = 0; k < NS; k++) am_nz_cm01h[k] = |am_cm01h[k*NL +: NL];
  end
  `CCV_ASSERT(tg_free, (tg_none_cm00h & ~{NS{rst_r01h}}) == '0)
  `CCV_ASSERT(av_tg, rst_r01h || (av_cm01h & ~ar_tgv_cm01h) == '0)
  `CCV_ASSERT(fr_al, rst_r01h || (fr_cm01h & ~al_q_cm02h) == '0)
  `CCV_ASSERT(cnt_rng, rst_r01h || CW'(NR) >= cnt_q_cm02h)
  // At most one mark a cycle, of an allocated record.
  // A leaving load has an active lane (its record's dn waits on a back).
  `CCV_ASSERT(av_act, rst_r01h || (av_cm01h & ~am_nz_cm01h) == '0)
  `CCV_ASSERT(mv_one, rst_r01h || $countones(mv_cm01h) <= 1)
  `CCV_ASSERT(mq_al, rst_r01h || (mq_cm02h & ~al_q_cm02h) == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
