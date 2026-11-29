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
// Requesting (miu_pass's rf class, kind K_LATER): a record with an unsent
// active lane raises rf on its MQ entry with the lowest unsent lane's line
// (va) and a tag {record, L}, L that lane, which the pass carries to its
// candidate, its TLB miss (tx) and A2's drop, and miu_ids keeps by req_id
// at the grant. On the pick (pk, pe: the pass's flops), rf falls by the
// next edge and va is held a cycle more (the pass reads it then); a cycle
// on, every unsent lane whose line equals the request's takes leader := L
// and sent (32 compares of 41 bits in the record, one pick a cycle), and
// the next request (the lowest unsent lane outside that line) loads, so a
// record asks every second cycle at best. Lines are found in lane order,
// the model's first-touch order. No limit on a record's passes in flight.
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
  localparam int CW = $clog2(NR + 1)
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
  logic [NR-1:0] al_q_cm02h;           // allocated
  logic [NR-1:0] ru_q_cm02h;           // its request is up
  logic [NR-1:0] hu_q_cm02h;           // it has an unsent lane: |(act & ~snt), kept as a flop
  logic [NR-1:0] pm_q_cm02h;           // picked last cycle
  logic [NR-1:0] fr_q_cm02h;           // freed last cycle
  logic [NS*NR-1:0] tg_q_cm01h;        // slot k's target record, one-hot (A2)
  (* keep *) logic [NR*EW-1:0] ent_q_cm02h;   // the MQ entry, read inside
  (* keep *) logic [NR*EW-1:0] eno_q_cm02h;   //   and its copy out
  logic [NR*NE-1:0] eh_q_cm02h;        // the MQ entry, one-hot
  logic [NR*NL-1:0] act_q_cm02h;
  logic [NR*NL*AW-1:0] vl_q_cm02h;
  logic [NR*NL-1:0] snt_q_cm02h, bk_q_cm02h;
  logic [NR*NL*LW-1:0] ld_q_cm02h;     // each lane's leader
  logic [NR*AW-1:0] rq_q_cm02h;        // the request's line
  logic [NR*LW-1:0] rl_q_cm02h;        //   and its lane, L

  // ---- Reservations --------------------------------------------------------
  logic [CW-1:0] cnt_q_cm02h;          // free reservations
  function automatic logic [CW-1:0] pop(input logic [NS-1:0] v);
    pop = '0;
    for (int i = 0; i < NS; i++) pop = pop + CW'(v[i]);
  endfunction
  function automatic logic [CW-1:0] popr(input logic [NR-1:0] v);
    popr = '0;
    for (int i = 0; i < NR; i++) popr = popr + CW'(v[i]);
  endfunction
  wire [CW-1:0] cnt_d_cm02h = cnt_q_cm02h - pop(rq_cm00h) + pop(rr_cm01h) + popr(fr_q_cm02h);
  logic [NS-1:0] rge_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      cnt_q_cm02h <= CW'(NR);
      rge_q_cm02h <= '1;
    end else begin
      cnt_q_cm02h <= cnt_d_cm02h;
      for (int k = 0; k < NS; k++) rge_q_cm02h[k] <= cnt_d_cm02h >= CW'(k + 1);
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
  // of al_d. The reservations guarantee one (checked below).
  logic [NS*NR-1:0] tg_d_cm00h;
  logic [NS-1:0]    tg_none_cm00h;
  always_comb begin
    logic [NR-1:0] fr;
    fr = ~al_d_cm01h;
    tg_d_cm00h = '0;
    tg_none_cm00h = '0;
    for (int k = 0; k < NS; k++) begin
      logic [NR-1:0] oh;
      oh = fr & (~fr + NR'(1));        // the lowest free
      if (rq_cm00h[k]) begin
        tg_d_cm00h[k*NR +: NR] = oh;
        tg_none_cm00h[k] = oh == '0;
        fr = fr & ~oh;
      end
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) tg_q_cm01h <= '0;
    else          tg_q_cm01h <= tg_d_cm00h;
  end
  // The record slot k took, out a cycle on.
  logic [NS*RW-1:0] ar_q_cm02h;
  wire ar_en_cm01h = |tg_q_cm01h;
  always_ff @(posedge miu_core_clk) begin
    if (ar_en_cm01h)
      for (int k = 0; k < NS; k++) begin
        ar_q_cm02h[k*RW +: RW] <= '0;
        for (int r = 0; r < NR; r++)
          if (tg_q_cm01h[k*NR + r]) ar_q_cm02h[k*RW +: RW] <= RW'(r);
      end
  end
  assign ar_cm02h = ar_q_cm02h;

  // ---- The input ports' flops ------------------------------------------------
  // Each outcome and query, flopped with its tag, so every group below opens
  // on this module's own flops. A port matches record r by the tag's record.
  logic [NF-1:0] fv_q_cm01h, fv_q_cm02h;  logic [NF*TW-1:0] ft_q_cm02h;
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
  always_ff @(posedge miu_core_clk) begin
    if (ft_en_cm01h) ft_q_cm02h <= ft_cm01h;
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
  // The pick, by record: the request is up and its entry is pe.
  logic [NR-1:0] pn_cm01h;
  always_comb
    for (int r = 0; r < NR; r++)
      pn_cm01h[r] = pk_cm01h && ru_q_cm02h[r] && ent_q_cm02h[r*EW +: EW] == pe_cm01h;

  // Per record, from its flops: the unsent lanes, those on the request's
  // line, the next request's candidates, and the lowest of them.
  logic [NR*NL-1:0] un_cm02h, mp_cm02h, cd_cm02h, nx_cm02h;
  logic [NR*AW-1:0] nl_cm02h;          // the next request's line
  logic [NR*LW-1:0] nn_cm02h;          //   and lane
  logic [NR-1:0]    na_cm02h;          // a next request exists
  logic [NR*NL-1:0] fk_cm02h, bk_m_cm02h;   // lanes failed, lanes back
  always_comb
    for (int r = 0; r < NR; r++) begin
      for (int l = 0; l < NL; l++) begin
        un_cm02h[r*NL + l] = act_q_cm02h[r*NL + l] && !snt_q_cm02h[r*NL + l];
        mp_cm02h[r*NL + l] = un_cm02h[r*NL + l] &&
                             vl_q_cm02h[(r*NL + l)*AW +: AW] == rq_q_cm02h[r*AW +: AW];
      end
      cd_cm02h[r*NL +: NL] = pm_q_cm02h[r] ? un_cm02h[r*NL +: NL] & ~mp_cm02h[r*NL +: NL]
                                           : un_cm02h[r*NL +: NL];
      nx_cm02h[r*NL +: NL] = cd_cm02h[r*NL +: NL] & (~cd_cm02h[r*NL +: NL] + NL'(1));
      na_cm02h[r] = |cd_cm02h[r*NL +: NL];
      nl_cm02h[r*AW +: AW] = '0;
      nn_cm02h[r*LW +: LW] = '0;
      for (int l = 0; l < NL; l++) begin
        nl_cm02h[r*AW +: AW] |= {AW{nx_cm02h[r*NL + l]}} & vl_q_cm02h[(r*NL + l)*AW +: AW];
        nn_cm02h[r*LW +: LW] |= {LW{nx_cm02h[r*NL + l]}} & LW'(l);
      end
      // Failed and back lanes: the leader is a named tag's L, sent, not back.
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
    end

  // The control: allocated, request up, picked, freed.
  logic [NR-1:0] ld_rq_cm02h;          // the request loads
  always_comb
    for (int r = 0; r < NR; r++)
      ld_rq_cm02h[r] = pm_q_cm02h[r] || (al_q_cm02h[r] && !ru_q_cm02h[r] && hu_q_cm02h[r]);
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      al_q_cm02h <= '0;
      ru_q_cm02h <= '0;
      pm_q_cm02h <= '0;
      fr_q_cm02h <= '0;
    end else begin
      al_q_cm02h <= al_d_cm01h;
      pm_q_cm02h <= pn_cm01h;
      fr_q_cm02h <= fr_cm01h;
      for (int r = 0; r < NR; r++)
        ru_q_cm02h[r] <= pn_cm01h[r] || fr_q_cm02h[r] ? 1'b0
                       : ld_rq_cm02h[r] ? na_cm02h[r] : ru_q_cm02h[r];
    end
  end

  // The storage a load writes in A2: its target's, from its slot's flops.
  for (genvar r = 0; r < NR; r++) begin : g_rec
    // Written when a slot targets it (the load may or may not leave).
    logic wr_en_cm01h;
    always_comb begin
      wr_en_cm01h = 1'b0;
      for (int k = 0; k < NS; k++) wr_en_cm01h |= tg_q_cm01h[k*NR + r];
    end
    logic [NL*AW-1:0] vd_cm01h;
    logic [NL-1:0]    ad_cm01h;
    logic [EW-1:0]    ed_cm01h;
    always_comb begin
      vd_cm01h = '0; ad_cm01h = '0; ed_cm01h = '0;
      for (int k = 0; k < NS; k++) begin
        vd_cm01h |= {(NL*AW){tg_q_cm01h[k*NR + r]}} & vl_cm01h[k*NL*AW +: NL*AW];
        ad_cm01h |= {NL{tg_q_cm01h[k*NR + r]}} & am_cm01h[k*NL +: NL];
        ed_cm01h |= {EW{tg_q_cm01h[k*NR + r]}} & ae_cm01h[k*EW +: EW];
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

    // The lanes' state: a pick, a failure, a back, or the free (which
    // clears it, the leaders to all ones, ready for the next record).
    logic ls_en_cm02h;
    assign ls_en_cm02h = pm_q_cm02h[r] || (|fm_cm02h[r*NF +: NF]) || (|bm_cm02h[r*NB +: NB]) ||
                         fr_q_cm02h[r] || rst_r01h;
    wire          clr_cm02h = fr_q_cm02h[r] || rst_r01h;
    wire [NL-1:0] mp = pm_q_cm02h[r] ? mp_cm02h[r*NL +: NL] : '0;
    // hu follows act and snt, so the request's enable reads a flop, not a
    // 32-lane OR (CG-2). Built apart from their D muxes, which synthesis
    // would otherwise share and so lose their gates: a target is free, its
    // snt clear, when A2 writes it.
    wire [NL-1:0] snt_d_cm02h = clr_cm02h ? '0
                              : (snt_q_cm02h[r*NL +: NL] | mp) & ~fk_cm02h[r*NL +: NL];
    wire hu_en_cm02h = wr_en_cm01h || ls_en_cm02h;
    always_ff @(posedge miu_core_clk) begin
      if (hu_en_cm02h)
        hu_q_cm02h[r] <= wr_en_cm01h ? |(ad_cm01h & ~snt_q_cm02h[r*NL +: NL])
                                     : |(act_q_cm02h[r*NL +: NL] & ~snt_d_cm02h);
    end
    always_ff @(posedge miu_core_clk) begin
      if (ls_en_cm02h) begin
        snt_q_cm02h[r*NL +: NL] <= snt_d_cm02h;
        bk_q_cm02h[r*NL +: NL]  <= clr_cm02h ? '0 : bk_q_cm02h[r*NL +: NL] | bk_m_cm02h[r*NL +: NL];
        for (int l = 0; l < NL; l++)
          ld_q_cm02h[(r*NL + l)*LW +: LW] <=
              ({LW{clr_cm02h}}) |
              ({LW{!clr_cm02h && mp[l]}} & rl_q_cm02h[r*LW +: LW]) |
              ({LW{!clr_cm02h && !mp[l]}} & ld_q_cm02h[(r*NL + l)*LW +: LW]);
      end
    end

    // The request: loads with the next candidate.
    logic rq_en_cm02h;
    assign rq_en_cm02h = ld_rq_cm02h[r];
    always_ff @(posedge miu_core_clk) begin
      if (rq_en_cm02h) begin
        rq_q_cm02h[r*AW +: AW] <= nl_cm02h[r*AW +: AW];
        rl_q_cm02h[r*LW +: LW] <= nn_cm02h[r*LW +: LW];
      end
    end
  end

  // ---- The requests out, by MQ entry -------------------------------------------
  // rf follows the record's request (falling with the pick by the next
  // edge); va and the tag load with the record's request.
  logic [NE-1:0]    rf_q_cm02h;
  logic [NE*AW-1:0] va_q_cm02h;
  logic [NE*TW-1:0] rt_q_cm02h;
  logic [NR-1:0]    ru_d_cm02h;
  always_comb
    for (int r = 0; r < NR; r++)
      ru_d_cm02h[r] = pn_cm01h[r] || fr_q_cm02h[r] ? 1'b0
                    : ld_rq_cm02h[r] ? na_cm02h[r] : ru_q_cm02h[r];
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) rf_q_cm02h <= '0;
    else
      for (int e = 0; e < NE; e++) begin
        logic f;
        f = 1'b0;
        for (int r = 0; r < NR; r++) f |= eh_q_cm02h[r*NE + e] && al_q_cm02h[r] && ru_d_cm02h[r];
        rf_q_cm02h[e] <= f;
      end
  end
  for (genvar e = 0; e < NE; e++) begin : g_ent
    logic va_en_cm02h;
    logic [AW-1:0] vd;
    logic [TW-1:0] td;
    always_comb begin
      va_en_cm02h = 1'b0; vd = '0; td = '0;
      for (int r = 0; r < NR; r++) begin
        // One record loads an entry's request: the one allocated to it (a
        // stale record's entry, a hit's target, never loads).
        va_en_cm02h |= eh_q_cm02h[r*NE + e] && ld_rq_cm02h[r];
        vd |= {AW{eh_q_cm02h[r*NE + e] && ld_rq_cm02h[r]}} & nl_cm02h[r*AW +: AW];
        td |= {TW{eh_q_cm02h[r*NE + e] && ld_rq_cm02h[r]}} & {RW'(r), nn_cm02h[r*LW +: LW]};
      end
    end
    always_ff @(posedge miu_core_clk) begin
      if (va_en_cm02h) begin
        va_q_cm02h[e*AW +: AW] <= vd;
        rt_q_cm02h[e*TW +: TW] <= td;
      end
    end
  end
  assign rf_cm02h = rf_q_cm02h;
  assign va_cm02h = va_q_cm02h;
  assign rt_cm02h = rt_q_cm02h;

  // ---- Queries: the lanes of a tag, a cycle on ---------------------------------
  logic [NQ*NL-1:0] qm_q_cm03h;
  for (genvar j = 0; j < NQ; j++) begin : g_q
    logic qm_en_cm02h;
    assign qm_en_cm02h = qv_q_cm02h[j];
    logic [NL-1:0] qd;
    always_comb begin
      qd = '0;
      for (int r = 0; r < NR; r++)
        if (qt_q_cm02h[j*TW + LW +: RW] == RW'(r))
          for (int l = 0; l < NL; l++)
            qd[l] = ld_q_cm02h[(r*NL + l)*LW +: LW] == qt_q_cm02h[j*TW +: LW] &&
                    snt_q_cm02h[r*NL + l] && !bk_q_cm02h[r*NL + l];
    end
    always_ff @(posedge miu_core_clk) begin
      if (qm_en_cm02h) qm_q_cm03h[j*NL +: NL] <= qd;
    end
  end
  assign qm_cm03h = qm_q_cm03h;

  // ---- Completion out ----------------------------------------------------------
  logic [NR-1:0] dn_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) dn_q_cm02h <= '0;
    else
      for (int r = 0; r < NR; r++)
        dn_q_cm02h[r] <= al_d_cm01h[r] && !an_cm01h[r] && !fr_q_cm02h[r] &&
                         (bk_q_cm02h[r*NL +: NL] | bk_m_cm02h[r*NL +: NL]) == act_q_cm02h[r*NL +: NL];
  end
  assign dn_cm02h = dn_q_cm02h;
  assign re_cm02h = eno_q_cm02h;

  // ---- Checks --------------------------------------------------------------------
  `CCV_ASSERT(tg_free, (tg_none_cm00h & ~{NS{rst_r01h}}) == '0)
  `CCV_ASSERT(av_tg, rst_r01h || (av_cm01h & ~ar_tgv_cm01h) == '0)
  logic [NR-1:0] hu_chk_cm02h;
  always_comb
    for (int r = 0; r < NR; r++) hu_chk_cm02h[r] = |un_cm02h[r*NL +: NL];
  `CCV_ASSERT(hu_un, rst_r01h || hu_q_cm02h == hu_chk_cm02h)
  `CCV_ASSERT(fr_al, rst_r01h || (fr_cm01h & ~al_q_cm02h) == '0)
  `CCV_ASSERT(cnt_rng, rst_r01h || cnt_q_cm02h <= CW'(NR))
  logic [NS-1:0] ar_tgv_cm01h;
  always_comb
    for (int k = 0; k < NS; k++) ar_tgv_cm01h[k] = |tg_q_cm01h[k*NR +: NR];

endmodule
`undef CCV_CLK
`undef CCV_RST
