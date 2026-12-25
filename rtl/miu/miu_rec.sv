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
// The record split (MA rev 572, ruling MI-205; rev 573, ruling MI-206):
// what is per lane of a record (its leaders, back and active bits, the
// copy's lane addresses, and the failure, back and query matches that read
// them) is held by NG record groups, miu_rec_rg, NG instances beside this
// one, each NR/NG records with all their lanes. This module keeps the
// preselections and hands each group a keep copy; each group takes its
// spends' records from them into its own flops (MI-206). It keeps what is per record and not per lane: the
// reservations and rge, the target choice and ar, allocation, each record's
// MQ entry (re) and the entries' failure valids (fe), and the copy's echo
// and A1 bits. A record's dn is its group's.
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
// A failure of {record, L} (NF ports, 6: miu_a2's four, miu_pass's two;
// MA 705 (f) split them by source) raises fe for the record's entry a cycle
// ahead of the groups' failed lanes (fl), which clear the entry's sent bits
// so they are asked again.
//
// The copy (MI-187): what a response or completion reads once the entry may
// be gone, written with the record at A2 and read by record (cp): the
// entry's echo (miu_mq's HI view, 64 bits) and its A1 view's chwidth, pipes,
// xfer_size and xfer_signed (xa); each lane's address [6:0] is its group's
// (cl). Each slot reads its entry's echo and A1 bits from miu_mq's flops by
// its A2 entry (ae, a 40:1 AND-OR), so nothing a response reads comes from
// the entry after its free (MA-54).
//
// Stages (tags _cmNNh, this module's own count): the A1 spend at 00, the A2
// flops and every other input at 01, the state at 02. Inputs are other
// modules' flops; every enable comes from this module's own flops (CG-5);
// every output comes straight from a flop, with a (* keep *) copy where a
// register is read inside as well.
//
// The reference is the MIU model's records (sim/miu/miu_block.cpp, Job's
// lines, recFull) as slice 2 restates them; test/miu/rec_tb.cpp holds this
// module, its record groups and the entries' miu_snd together to a value
// model of the rules (test/miu/rec_top.sv).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h

module miu_rec #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                                   // slots, 4
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT,                         // records, 8
  parameter  int NL = ccv_params_pkg::CCV_WARP_LANES,                                  // lanes, 32
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int NA = ccv_params_pkg::CCV_MIU_PIPES,                                   // miu_a2's failure ports (its pd), 4
  parameter  int NG = 4,                                                               // record groups (miu_rec_rg; MA revs 572, 573)
  localparam int NF = NA + 2,                                                          // failure ports: miu_a2's NA, miu_pass's tx and tx1
  localparam int LW = $clog2(NL),
  localparam int RW = $clog2(NR),
  localparam int TW = RW + LW,                                                         // a tag {record, L}
  localparam int EW = $clog2(NE),
  localparam int CW = $clog2(NR + 1),
  localparam int QN = NR / NS,                                                         // records a preselection quarter holds
  localparam int QI = QN > 1 ? $clog2(QN) : 1,
  // The copy (MI-187): the echo (miu_mq's HI view: rob_tag, done_row,
  // rs_idx, phys_dst, dst_pos, phys_pred, issue_mask) and the A1 bits
  // ({chwidth, pipes, xfer_size, xfer_signed}), first most significant;
  // the lane map is the groups' (miu_rec_rg's cl).
  parameter  int HW = ccv_prov_pkg::CCV_P_W_ROB_TAG + 2 + ccv_prov_pkg::CCV_P_W_RS_IDX +
                      ccv_prov_pkg::CCV_P_W_PHYS_REG + ccv_params_pkg::CCV_W_PHYS_POS +
                      ccv_prov_pkg::CCV_P_W_PHYS_PRED + NL,                              // 64
  parameter  int XA = ccv_params_pkg::CCV_W_CHWIDTH + ccv_params_pkg::CCV_MIU_PIPES + 3,   // 9
  localparam int CH = HW + XA                                                          // 73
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
  output logic [NS*RW-1:0]   ar_cm01h,      // slot k's target record (valid with the spend's flop, a cycle on)
  output logic [NG*NS*QI-1:0] ps_cm00h,     // the record groups' copies of the preselections (MI-206),
  output logic [NG*NS-1:0]   pv_cm00h,      //   and their valids, one keep copy a group
  // ---- A2: the copy's sources (MI-187) -------------------------------------
  input  logic [NE*HW-1:0]   hi_cm01h,      // miu_mq's echo, by entry (its flops)
  input  logic [NE*XA-1:0]   xa_cm01h,      // miu_mq's A1 bits, by entry (its flops)
  // ---- failures, by tag: each valid leads its tag by a cycle ---------------
  // MA 705 (f): one port a source, each a whole net at one lag.
  input  logic [NA-1:0]      fva_cm00h,     // miu_a2's pd: a pass dropped at A2, one a slot
  input  logic [NA*TW-1:0]   fta_cm01h,     //   their tags (its pdt)
  input  logic               fvp_cm00h,     // miu_pass's tx: a pick missed the TLB
  input  logic [TW-1:0]      ftp_cm01h,     //   its tag (tt_cm04h)
  input  logic               fvp1_cm00h,    // miu_pass's tx1: a pair's way 1 failed
  input  logic [TW-1:0]      ftp1_cm01h,    //   its tag (tt1_cm04h)
  // ---- the entries with failed lanes (miu_snd's fe; the lanes are the groups') --
  output logic [NE-1:0]      fe_cm02h,      // entry e has lanes to clear, a cycle ahead
  // ---- the records, to miu_late --------------------------------------------
  output logic [NR*EW-1:0]   re_cm02h,      // its MQ entry
  input  logic [NR-1:0]      fr_cm01h,      // freed (its completion)
  // ---- the copy, to miu_rsp and miu_late (MI-187) ----------------------------
  output logic [NR*CH-1:0]   cp_cm02h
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
  (* keep *) logic [NR*EW-1:0] eni_q_cm02h;   //   its copy for the paths inside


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
  (* keep *) logic [NS*QI-1:0] ps_q_cm00h;  // quarter q's preselected record, in q
  (* keep *) logic [NS-1:0]    pv_q_cm00h;  //   valid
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
  // The record groups' copies of the preselections, one a group, each out as
  // it stands, each kept: a group makes the last step of the choice (the
  // k-th spending slot takes the k-th valid one) into its own flops (MI-206).
  for (genvar g = 0; g < NG; g++) begin : g_psg
    (* keep *) logic [NS*QI-1:0] psg_q_cm00h;
    (* keep *) logic [NS-1:0]    pvg_q_cm00h;
    always_ff @(posedge miu_core_clk) begin
      if (rst_r01h) begin
        psg_q_cm00h <= '0;
        pvg_q_cm00h <= '0;
      end else begin
        psg_q_cm00h <= ps_d_cm00h;
        pvg_q_cm00h <= pv_d_cm00h;
      end
    end
    assign ps_cm00h[g*NS*QI +: NS*QI] = psg_q_cm00h;
    assign pv_cm00h[g*NS +: NS] = pvg_q_cm00h;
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

  // ---- The failure ports' valids ----------------------------------------------
  // The failure ports as one list (wires, no logic): port 0 miu_pass's tx,
  // 1 its tx1, 2 to NF-1 miu_a2's pd, the order the unsplit port had (MA 705
  // (f) split it by source; its two spare ports, tied low, are gone).
  logic [NF-1:0]    fv_cm00h;
  logic [NF*TW-1:0] ft_cm01h;
  assign fv_cm00h = {fva_cm00h, fvp1_cm00h, fvp_cm00h};
  assign ft_cm01h = {fta_cm01h, ftp1_cm01h, ftp_cm01h};
  logic [NF-1:0] fv_q_cm01h, fv_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) fv_q_cm01h <= '0;
    else          fv_q_cm01h <= fv_cm00h;
  end
  logic ft_en_cm02h;
  assign ft_en_cm02h = (|fv_q_cm01h) || (|fv_q_cm02h) || rst_r01h;
  // fv_q_cm02h (NF flops, 6 since the split) shares fe's gate below: alone
  // its gate would be under 8 flops (CG-4). Written under fe_en, which holds
  // ft_en, it is the same register: where fe_en stands and ft_en does not,
  // fv_q_cm01h and fv_q_cm02h are both zero, and it is written zero.

  // The copy each slot writes (MI-187): its A2 entry's echo and A1 bits, a
  // 40:1 AND-OR on miu_mq's flops.
  logic [NS*CH-1:0] sc_cm01h;
  always_comb
    for (int k = 0; k < NS; k++) begin
      logic [HW-1:0] h;
      logic [XA-1:0] x;
      h = '0; x = '0;
      for (int e = 0; e < NE; e++) begin
        h |= {HW{ae_cm01h[k*EW +: EW] == EW'(e)}} & hi_cm01h[e*HW +: HW];
        x |= {XA{ae_cm01h[k*EW +: EW] == EW'(e)}} & xa_cm01h[e*XA +: XA];
      end
      sc_cm01h[k*CH +: CH] = {h, x};
    end
  logic [NR*CH-1:0] cp_q_cm02h;

  // The storage a load writes in A2: its target's, from its slot's flops.
  for (genvar r = 0; r < NR; r++) begin : g_rec
    // Written when a slot targets it (the load may or may not leave).
    logic wr_en_cm01h;
    always_comb begin
      wr_en_cm01h = 1'b0;
      for (int k = 0; k < NS; k++) wr_en_cm01h |= tg_cm01h[k*NR + r];
    end
    logic [EW-1:0] ed_cm01h;
    always_comb begin
      ed_cm01h = '0;
      for (int k = 0; k < NS; k++) ed_cm01h |= {EW{tg_cm01h[k*NR + r]}} & ae_cm01h[k*EW +: EW];
    end
    // Allocated shares the gate: it rises with a write (a load that
    // leaves) and falls with the free, which clears the entry (read only
    // while allocated). A target is a free record, so never freed as it is
    // written.
    logic rw_en_cm01h;
    assign rw_en_cm01h = wr_en_cm01h || fr_q_cm02h[r] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (rw_en_cm01h) begin
        eno_q_cm02h[r*EW +: EW] <= wr_en_cm01h ? ed_cm01h : '0;
        eni_q_cm02h[r*EW +: EW] <= wr_en_cm01h ? ed_cm01h : '0;
        al_q_cm02h[r] <= !rst_r01h && al_d_cm01h[r];
      end
    end
    // The copy: written with the target (read only while allocated).
    logic [CH-1:0] cd_cm01h;
    always_comb begin
      cd_cm01h = '0;
      for (int k = 0; k < NS; k++) cd_cm01h |= {CH{tg_cm01h[k*NR + r]}} & sc_cm01h[k*CH +: CH];
    end
    always_ff @(posedge miu_core_clk) begin
      if (wr_en_cm01h) cp_q_cm02h[r*CH +: CH] <= cd_cm01h;
    end
  end

  // Freed last cycle (written every cycle: a flop of fr, the gates' enable).
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) fr_q_cm02h <= '0;
    else          fr_q_cm02h <= fr_cm01h;
  end

  // ---- The entries with failed lanes ------------------------------------------------
  // From the ports' first flops: a failure's record by its tag, the record's
  // entry by number if allocated (one record a port, so a select).
  logic [NE-1:0] fe_q_cm02h, fe_d_cm01h;
  always_comb begin
    fe_d_cm01h = '0;
    for (int j = 0; j < NF; j++) begin
      logic [EW-1:0] pe;
      logic pa;
      pe = '0; pa = 1'b0;
      for (int r = 0; r < NR; r++) begin
        logic m;
        m = fv_q_cm01h[j] && ft_cm01h[j*TW + LW +: RW] == RW'(r) && al_q_cm02h[r];
        pe |= {EW{m}} & eni_q_cm02h[r*EW +: EW];
        pa |= m;
      end
      for (int e = 0; e < NE; e++) fe_d_cm01h[e] |= pa && pe == EW'(e);
    end
  end
  logic fe_en_cm01h;
  assign fe_en_cm01h = ft_en_cm02h || (|fe_q_cm02h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (fe_en_cm01h) begin
      fe_q_cm02h <= rst_r01h ? '0 : fe_d_cm01h;
      fv_q_cm02h <= rst_r01h ? '0 : fv_q_cm01h;
    end
  end
  assign fe_cm02h = fe_q_cm02h;

  assign re_cm02h = eno_q_cm02h;
  assign cp_cm02h = cp_q_cm02h;

  // ---- Checks --------------------------------------------------------------------
  logic [NS-1:0] ar_tgv_cm01h;
  always_comb begin
    for (int k = 0; k < NS; k++) ar_tgv_cm01h[k] = tgv_q_cm01h[k];
  end
  `CCV_ASSERT(tg_free, (tg_none_cm00h & ~{NS{rst_r01h}}) == '0)
  `CCV_ASSERT(av_tg, rst_r01h || (av_cm01h & ~ar_tgv_cm01h) == '0)
  `CCV_ASSERT(fr_al, rst_r01h || (fr_cm01h & ~al_q_cm02h) == '0)
  `CCV_ASSERT(cnt_rng, rst_r01h || CW'(NR) >= cnt_q_cm02h)
  // The failures' stale reads (ccv_miu.feedback.json: miu_a2's pd and pdt,
  // each at its lag): a failed pass's lanes are not back, so its record is
  // not complete, not freed, and a failure's tag names a record in use. A
  // tag read stale (another failure's) names a record freed since, and the
  // failure would fail another memop's lanes.
  logic [NF-1:0] fl_bad_cm01h;    // port j's failure names a record not allocated
  always_comb
    for (int j = 0; j < NF; j++) begin
      logic m;
      m = 1'b0;
      for (int r = 0; r < NR; r++) m |= ft_cm01h[j*TW + LW +: RW] == RW'(r) && al_q_cm02h[r];
      fl_bad_cm01h[j] = fv_q_cm01h[j] && !m;
    end
  `CCV_ASSERT(fail_live, rst_r01h || fl_bad_cm01h == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
