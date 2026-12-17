//===-- miu_snd.sv - MIU send state: one MQ entry's lanes, sent and requests ===//
//
// Spec: CCV per-block architecture specs, MIU tab, "Slice 2: loads off the
//       hit path", Records (MA-53 and MI-85, MA revs 312 and 314; MIU tab
//       rev 279): a memop's send state (its 32 lanes' VA lines, its sent
//       bits, its request stages and rf) is held per MQ entry, in flops, and
//       lives as long as the entry. The record proper (miu_rec) keeps what a
//       response needs once the entry may be gone.
//
// One instance per MQ entry (NE, 40), its index on ix (a constant at the
// instance). Nothing is shared between entries, so each instance is its own
// unit and the 40 are a sum of parts.
//
// A1 spends a reservation for a load (rq), with its MQ entry (re) a cycle
// ahead of A2: the entry whose index re names opens its line group on its own
// flop of that match (CG-5), and A2 writes the slot's lane lines and active
// mask whether or not the load leaves (av). A leaving load makes the entry
// live; its record (miu_rec's ar, a cycle on) names its requests' tags.
//
// Requesting (miu_pass's rf class, kind K_LATER; MA rev 272), as miu_rec did
// per record before the split: three stages, S1 (the lowest unsent active
// lane off the lines of the stages: exact against vn and rq by the flopped
// compares eqn and eq, by a 4-bit hash against nx), nx (a lane and its
// hash), vn (nx's line by a decode and an AND-OR, out on vn and tn) and rq
// (out on va and rt). rf stands while rq or vn does past the picks in
// flight, rm while one does past the pick just made. The pick (pk, pe) sets
// pm a cycle on; every unsent lane whose line equals rq's takes sent, and
// the mark goes to miu_rec: mv (pm, a cycle ahead), then the tag {record, L}
// and the lanes (mt, ml, held a cycle and cleared), so the record's leaders
// follow. A record asks once a cycle at best; lines are found in lane order.
//
// Failures at A1 or A2 (a TLB miss, an A2 drop or bank loss) reach miu_rec's
// failure ports, which find the lanes by the record's leaders and send them
// here (fe a cycle ahead of fl): fl's lanes clear sent and are asked again.
// Failures after DCU answered never reach here (MI-85, MA rev 314).
//
// The entry frees by MA-54's free alone (MA revs 315, 588 and 589): dn says
// every active lane is sent with no failure in hand, and miu_mq frees the
// entry once dn stands and no pipeline stage holds it; the entry free there
// (fq, a level: miu_mq's free list) clears a live entry. The record's free
// (miu_late's fr) comes only after it, so it never finds the entry live: fr
// is read by the assert fr_gone alone (MI-212, MA rev 589). dn is
// the one output not straight from a flop: dz (under un's gate) and the two
// flops that end it in their own cycle, fe and fr.
//
// Stages (tags _cmNNh, this module's own count): the A1 spend at 00, the A2
// write and every other input at 01, the state at 02. Inputs are other
// modules' flops; every enable comes from this module's own flops (CG-5);
// every output comes straight from a flop, with a (* keep *) copy where a
// register is read inside as well.
//
// The reference is the MIU model's Job lines and sent marks
// (sim/miu/miu_block.cpp); test/miu/rec_tb.cpp holds this module and
// miu_rec together to a value model (test/miu/rec_top.sv).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_snd #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                                   // slots, 4
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT,                         // records, 8
  parameter  int NL = ccv_params_pkg::CCV_WARP_LANES,                                  // lanes, 32
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int NG = 4,                                                               // miu_rec's record groups (MA rev 572)
  parameter  int AW = 41,                                                              // a VA line, VA[47:7]
  localparam int LW = $clog2(NL),
  localparam int RW = $clog2(NR),
  localparam int TW = RW + LW,                                                         // a tag {record, L}
  localparam int EW = $clog2(NE),
  localparam int HB = 4,                                                               // line bits S1 matches nx's by
  localparam int HV = 1 << HB                                                          // hash values
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  input  logic [EW-1:0]      ix_cm00h,      // this entry's index (a constant at the instance)
  // ---- A1 and A2: a load writes the entry, and leaves ----------------------
  input  logic [NS-1:0]      rq_cm00h,      // slot k's load spends a reservation
  input  logic [NS*EW-1:0]   re_cm00h,      //   its MQ entry
  input  logic [NS-1:0]      av_cm01h,      // it leaves the hit path
  input  logic [NS*NL-1:0]   am_cm01h,      // its active lanes
  input  logic [NS*NL*AW-1:0] vl_cm01h,     // its lanes' lines (miu_agu8's A2 flops)
  input  logic [NS*RW-1:0]   ar_cm01h,      // its target record (miu_rec's, with the spend's flop)
  // ---- the requests (miu_pass's rf class) ----------------------------------
  output logic               rf_cm02h,
  output logic [AW-1:0]      va_cm02h,
  output logic [TW-1:0]      rt_cm02h,      // the tag {record, L}
  output logic               rm_cm02h,      // a further request stands (the pass may pick again)
  output logic [AW-1:0]      vn_cm02h,      // the request after va's
  output logic [TW-1:0]      tn_cm02h,      //   and its tag
  input  logic               pk_cm01h,      // the pass picked
  input  logic [EW-1:0]      pe_cm01h,      //   this entry, if it names ix
  // ---- the mark, to miu_rec: a cycle ahead (only one with lanes beyond L),
  //      then the tag and lanes
  output logic               mv_cm02h,
  output logic [TW-1:0]      mt_cm02h,
  output logic [NL-1:0]      ml_cm02h,
  // ---- failures, from miu_rec: a cycle ahead, then the lanes, from each of
  //      miu_rec's record groups (zero but the failed record's; ORed here,
  //      MA rev 572 signs the NGD)
  input  logic               fe_cm01h,
  input  logic [NG*NL-1:0]   fl_cm02h,
  // ---- the frees: miu_late's (the assert's only), and MA-54's: done out,
  //      miu_mq's free back ------------------------------------------------
  input  logic [NR-1:0]      fr_cm01h,
  output logic               dn_cm02h,
  input  logic               fq_cm01h       // miu_mq's free list: this entry is free
);

  if ((1 << LW) != NL || NR > (1 << RW) || NE > (1 << EW)) begin : g_chk
    $error("miu_snd: %0d records, %0d lanes, %0d entries", NR, NL, NE);
  end

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- A1: this entry's spend, flopped (the write's enable, CG-5) ----------
  // Slot k's load is this entry's. Two slots never name one entry (we_one).
  logic [NS-1:0] we_q_cm01h;
  (* keep *) logic [NS-1:0] ww_q_cm01h;   // its copy for the line group's selects (fanout)
  logic [NS-1:0] we_d_cm00h;
  always_comb
    for (int k = 0; k < NS; k++) we_d_cm00h[k] = rq_cm00h[k] && re_cm00h[k*EW +: EW] == ix_cm00h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      we_q_cm01h <= '0;
      ww_q_cm01h <= '0;
    end else begin
      we_q_cm01h <= we_d_cm00h;
      ww_q_cm01h <= we_d_cm00h;
    end
  end
  logic wr_en_cm01h;
  assign wr_en_cm01h = |we_q_cm01h;
  logic  lv_cm01h;   // the load left: the entry goes live
  assign lv_cm01h = |(we_q_cm01h & av_cm01h);

  // ---- State ------------------------------------------------------------------
  logic al_q_cm02h;                     // live
  logic rqv_q_cm02h, vnv_q_cm02h, na_q_cm02h;   // the stages hold one: rq, vn, nx
  logic tr_q_cm02h;                     // an event last cycle that may free a lane for S1
  logic pm_q_cm02h;                     // picked last cycle
  logic fr_q_cm02h;                     // freed last cycle (the record's or miu_mq's)
  logic dz_q_cm02h;                     // live with every active lane sent (un's gate)
  logic [NS-1:0] wa_q_cm02h;            // the slot whose load left last cycle
  logic fe_q_cm02h;                     // fl stands this cycle
  logic [NL-1:0] un_q_cm02h;            // the unsent lanes, act & ~snt, kept as flops
  logic [NL-1:0] act_q_cm02h;
  logic [NL*AW-1:0] vl_q_cm02h;
  logic [NL-1:0] snt_q_cm02h;
  (* keep *) logic [RW-1:0] rec_q_cm02h;    // the record, read inside
  (* keep *) logic [RW-1:0] reo_q_cm02h;    //   and its copy out (the tags)
  logic [LW-1:0] nx_q_cm02h;            // nx: the next request's lane
  logic [HB-1:0] hn_q_cm02h;            //   and its line's hash
  (* keep *) logic [AW-1:0] vn_q_cm02h;     // vn: the one after rq, its line
  (* keep *) logic [LW-1:0] vln_q_cm02h;    //   and lane
  (* keep *) logic [AW-1:0] vno_q_cm02h;    // their copies out
  (* keep *) logic [LW-1:0] vlo_q_cm02h;
  (* keep *) logic [AW-1:0] rq_q_cm02h;     // rq: the request's line
  (* keep *) logic [LW-1:0] rl_q_cm02h;     //   and its lane, L
  (* keep *) logic [AW-1:0] rqo_q_cm02h;    // their copies out
  (* keep *) logic [LW-1:0] rlo_q_cm02h;
  logic [NL-1:0] eq_q_cm02h;            // lanes whose line is rq's (loaded with it)
  logic [NL-1:0] eqn_q_cm02h;           //   and vn's

  // ---- The search and the stages' moves, from flops -------------------------
  logic [NL-1:0] cd_cm02h;              // S1's candidates
  logic          s1v_cm02h;             // S1 found one
  logic          mr_cm02h, mn_cm02h, mx_cm02h;   // vn to rq, nx to vn, S1 to nx
  logic [AW-1:0] nl_cm02h;              // nx's line
  logic [NL-1:0] nxm_cm02h;             // lanes off nx's line by its hash (a superset)
  logic [HB-1:0] s1h_cm02h;             // S1's lane's hash
  logic [LW-1:0] s1n_cm02h;             //   and the lane
  logic          rqv_d_cm02h, vnv_d_cm02h, na_d_cm02h;
  logic [NL-1:0] mk_cm02h;              // the lanes the pick marks
  logic  [NL-1:0] fk_cm02h;   // lanes failed
  logic  [NL-1:0] flo_cm02h;  //   the groups' ORed
  always_comb begin
    flo_cm02h = '0;
    for (int g = 0; g < NG; g++) flo_cm02h |= fl_cm02h[g*NL +: NL];
  end
  assign fk_cm02h = {NL{fe_q_cm02h}} & flo_cm02h;
  always_comb begin
    // The pick pm names is rq's: its line's unsent lanes take sent.
    mk_cm02h = pm_q_cm02h ? un_q_cm02h & eq_q_cm02h : '0;
    for (int k = 0; k < NL; k++)
      nxm_cm02h[k] = vl_q_cm02h[k*AW +: HB] == hn_q_cm02h;
    // S1: the lowest unsent lane off rq's line (eq), vn's (eqn) and nx's
    // (its hash), by a priority tree (log2 NL levels of muxes carrying the
    // lane and its hash).
    cd_cm02h = un_q_cm02h & ~({NL{rqv_q_cm02h}} & eq_q_cm02h)
                          & ~({NL{vnv_q_cm02h}} & eqn_q_cm02h)
                          & ~({NL{na_q_cm02h}} & nxm_cm02h);
    // Whether S1 finds a lane, for rm: per hash value v from flops (a lane
    // off rq's and vn's lines whose hash is not v), hn selecting one.
    begin
      logic [NL-1:0] bb;
      logic [HV-1:0] bv;
      bb = un_q_cm02h & ~({NL{rqv_q_cm02h}} & eq_q_cm02h) & ~({NL{vnv_q_cm02h}} & eqn_q_cm02h);
      s1v_cm02h = 1'b0;
      for (int v = 0; v < HV; v++) begin
        bv[v] = 1'b0;
        for (int l = 0; l < NL; l++) bv[v] |= bb[l] && vl_q_cm02h[l*AW +: HB] != HB'(v);
        s1v_cm02h |= na_q_cm02h && hn_q_cm02h == HB'(v) && bv[v];
      end
      s1v_cm02h |= !na_q_cm02h && (|bb);
    end
    // S1's lane and its hash: the tree takes the lower half's when it has one.
    begin
      logic [NL-1:0] tv;
      logic [NL*HB-1:0] th;
      logic [NL*LW-1:0] tn;
      tv = cd_cm02h;
      for (int l = 0; l < NL; l++) begin
        th[l*HB +: HB] = vl_q_cm02h[l*AW +: HB];
        tn[l*LW +: LW] = LW'(l);
      end
      for (int w = 1; w < NL; w = w * 2)
        for (int l = 0; l + w < NL; l = l + 2 * w) begin
          th[l*HB +: HB] = tv[l] ? th[l*HB +: HB] : th[(l + w)*HB +: HB];
          tn[l*LW +: LW] = tv[l] ? tn[l*LW +: LW] : tn[(l + w)*LW +: LW];
          tv[l] = tv[l] || tv[l + w];
        end
      s1h_cm02h = th[0 +: HB];
      s1n_cm02h = tn[0 +: LW];
    end
    // nx's line, by a decode and an AND-OR.
    nl_cm02h = '0;
    for (int l = 0; l < NL; l++)
      nl_cm02h |= {AW{nx_q_cm02h == LW'(l)}} & vl_q_cm02h[l*AW +: AW];
    // The moves, from flops: pm moves rq out; vn moves into an rq that is
    // empty or leaving; nx into a vn that is; S1 into an nx that moves, or
    // into an empty one after an event that may have freed a lane.
    mr_cm02h   = vnv_q_cm02h && (pm_q_cm02h || !rqv_q_cm02h);
    mn_cm02h = na_q_cm02h && (!vnv_q_cm02h || mr_cm02h);
    mx_cm02h   = mn_cm02h || (!na_q_cm02h && al_q_cm02h && (|un_q_cm02h) && tr_q_cm02h);
    rqv_d_cm02h = !fr_q_cm02h && (mr_cm02h || (rqv_q_cm02h && !pm_q_cm02h));
    vnv_d_cm02h = !fr_q_cm02h && (mn_cm02h || (vnv_q_cm02h && !mr_cm02h));
    na_d_cm02h  = !fr_q_cm02h && (mx_cm02h ? s1v_cm02h : na_q_cm02h && !mn_cm02h);
  end

  // ---- Control: live, the stages' valids, picked, freed ----------------------
  // The free names a record: this entry's once the record is known (not in
  // the cycle ar loads it).
  logic pn_cm01h;
  assign pn_cm01h = pk_cm01h && al_q_cm02h && pe_cm01h == ix_cm00h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      al_q_cm02h  <= 1'b0;
      rqv_q_cm02h <= 1'b0;
      vnv_q_cm02h <= 1'b0;
      na_q_cm02h  <= 1'b0;
      pm_q_cm02h  <= 1'b0;
      fr_q_cm02h  <= 1'b0;
      tr_q_cm02h  <= 1'b0;
      wa_q_cm02h  <= '0;
      fe_q_cm02h  <= 1'b0;
    end else begin
      al_q_cm02h  <= (al_q_cm02h && !fr_q_cm02h) || lv_cm01h;
      rqv_q_cm02h <= rqv_d_cm02h;
      vnv_q_cm02h <= vnv_d_cm02h;
      na_q_cm02h  <= na_d_cm02h;
      pm_q_cm02h  <= pn_cm01h;
      fr_q_cm02h  <= fq_cm01h && al_q_cm02h && !fr_q_cm02h;   // once: fq is a level, al clears a cycle on
      wa_q_cm02h  <= we_q_cm01h & av_cm01h;
      fe_q_cm02h  <= fe_cm01h;
      // An event that may free a lane for S1: nx moving (its hash), a
      // failure, A2's write. A mark only takes lanes.
      tr_q_cm02h  <= mn_cm02h || fe_q_cm02h || wr_en_cm01h;
    end
  end

  // ---- The A2 write: the lines and the active mask ---------------------------
  logic [NL*AW-1:0] vd_cm01h;
  logic [NL-1:0]    ad_cm01h;
  always_comb begin
    vd_cm01h = '0; ad_cm01h = '0;
    for (int k = 0; k < NS; k++) begin
      vd_cm01h |= {(NL*AW){ww_q_cm01h[k]}} & vl_cm01h[k*NL*AW +: NL*AW];
      ad_cm01h |= {NL{ww_q_cm01h[k]}} & am_cm01h[k*NL +: NL];
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (wr_en_cm01h) begin
      vl_q_cm02h  <= vd_cm01h;
      act_q_cm02h <= ad_cm01h;
    end
  end
  // The record: the spend's target, taken with A2's write whether or not
  // the load leaves (MA rev 381). It is read only while the entry is live,
  // and a live entry never spends (we_live).
  logic rc_en_cm01h;
  assign rc_en_cm01h = |we_q_cm01h;
  logic [RW-1:0] rc_d_cm01h;
  always_comb begin
    rc_d_cm01h = '0;
    for (int k = 0; k < NS; k++) rc_d_cm01h |= {RW{we_q_cm01h[k]}} & ar_cm01h[k*RW +: RW];
  end
  always_ff @(posedge miu_core_clk) begin
    if (rc_en_cm01h) begin
      rec_q_cm02h <= rc_d_cm01h;
      reo_q_cm02h <= rc_d_cm01h;
    end
  end

  // ---- The lanes' state: a mark, a failure, the write or the free ------------
  // un follows act and snt as flops of its own, so the search starts at a
  // flop. A2's write clears snt (a target is free when written).
  logic clr_cm02h;
  assign clr_cm02h = fr_q_cm02h || rst_r01h;
  logic [NL-1:0] snt_d_cm02h;
  assign snt_d_cm02h = clr_cm02h ? '0 : (snt_q_cm02h | mk_cm02h) & ~fk_cm02h;
  logic un_en_cm02h;
  assign un_en_cm02h = wr_en_cm01h || pm_q_cm02h || fe_q_cm02h || fr_q_cm02h || rst_r01h;
  logic [NL-1:0] un_d_cm02h;
  assign un_d_cm02h = wr_en_cm01h ? ad_cm01h : act_q_cm02h & ~snt_d_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (un_en_cm02h) begin
      un_q_cm02h <= un_d_cm02h;
      // al changes only on a write or a free, both in un's enable.
      dz_q_cm02h <= !rst_r01h && !fr_q_cm02h && (al_q_cm02h || lv_cm01h) && !(|un_d_cm02h);
    end
  end
  // Done (MA-54): a failure in hand (fe, its lanes unsent a cycle on) or a
  // free (fr, the entry clear a cycle on) ends it in its own cycle; a
  // failure a cycle ahead is a stage miu_mq holds the entry for (miu_rec's
  // fe), and so is the cycle of its own free (its rel_cm01h).
  assign dn_cm02h = dz_q_cm02h && !fe_q_cm02h && !fr_q_cm02h;
  logic sn_en_cm02h;
  assign sn_en_cm02h = wr_en_cm01h || pm_q_cm02h || fe_q_cm02h || fr_q_cm02h || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (sn_en_cm02h) snt_q_cm02h <= wr_en_cm01h ? '0 : snt_d_cm02h;
  end

  // ---- The stages: S1 into nx (a lane), nx's line into vn, vn into rq ---------
  logic nx_en_cm02h;
  assign nx_en_cm02h = mx_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (nx_en_cm02h) begin
      nx_q_cm02h <= s1n_cm02h;
      hn_q_cm02h <= s1h_cm02h;
    end
  end
  logic vn_en_cm02h;
  assign vn_en_cm02h = mn_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (vn_en_cm02h) begin
      vn_q_cm02h  <= nl_cm02h;
      vln_q_cm02h <= nx_q_cm02h;
      vno_q_cm02h <= nl_cm02h;
      vlo_q_cm02h <= nx_q_cm02h;
      for (int l = 0; l < NL; l++)
        eqn_q_cm02h[l] <= vl_q_cm02h[l*AW +: AW] == nl_cm02h;
    end
  end
  logic rq_en_cm02h;
  assign rq_en_cm02h = mr_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rq_en_cm02h) begin
      rq_q_cm02h  <= vn_q_cm02h;
      rl_q_cm02h  <= vln_q_cm02h;
      rqo_q_cm02h <= vn_q_cm02h;
      rlo_q_cm02h <= vln_q_cm02h;
      eq_q_cm02h  <= eqn_q_cm02h;
    end
  end

  // ---- The mark out: pm, then {record, L} and its lanes for a cycle ---------
  // Held under pm and cleared the cycle after, so miu_rec ORs the entries'
  // marks with no select. mv only for a mark that may hold a lane beyond L:
  // L leads itself at its pick (the free sets each lane its own leader, and
  // a lane led by another is unsent again only with that leader, the lower
  // lane of its line), so a mark of L alone writes no leader. Which request
  // the pick takes is known a cycle early (vn's if it moves into rq), and
  // its lanes then are a subset of un and the failure's lanes, or of a
  // write's (any).
  // Each candidate request's answer apart, the select last: a mux of the
  // lanes themselves would be rq's own load (eq_q's D), and synthesis would
  // share it and lose rq's gate.
  logic mur_cm02h, muq_cm02h;           // vn's lanes beyond its L, rq's
  logic mul_cm01h;                      // a lane beyond L may be marked
  always_comb begin
    mur_cm02h = 1'b0; muq_cm02h = 1'b0;
    for (int l = 0; l < NL; l++) begin
      mur_cm02h |= eqn_q_cm02h[l] && (un_q_cm02h[l] || fk_cm02h[l]) && vln_q_cm02h != LW'(l);
      muq_cm02h |= eq_q_cm02h[l]  && (un_q_cm02h[l] || fk_cm02h[l]) && rl_q_cm02h  != LW'(l);
    end
    mul_cm01h = (mr_cm02h ? mur_cm02h : muq_cm02h) || wr_en_cm01h || fr_q_cm02h;
  end
  (* keep *) logic pmo_q_cm02h;
  logic [TW-1:0] mt_q_cm02h;
  logic [NL-1:0] ml_q_cm02h;
  logic mo_q_cm02h;                     // the mark stands out this cycle
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      pmo_q_cm02h <= 1'b0;
      mo_q_cm02h  <= 1'b0;
    end else begin
      pmo_q_cm02h <= pn_cm01h && mul_cm01h;
      mo_q_cm02h  <= pm_q_cm02h;
    end
  end
  logic mk_en_cm02h;
  assign mk_en_cm02h = pm_q_cm02h || mo_q_cm02h || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (mk_en_cm02h) begin
      mt_q_cm02h <= pm_q_cm02h && !rst_r01h ? {rec_q_cm02h, rl_q_cm02h} : '0;
      ml_q_cm02h <= pm_q_cm02h && !rst_r01h ? mk_cm02h : '0;
    end
  end
  assign mv_cm02h = pmo_q_cm02h;
  assign mt_cm02h = mt_q_cm02h;
  assign ml_cm02h = ml_q_cm02h;

  // ---- The requests out ------------------------------------------------------
  // The pass's picks of the entry reach the stages two cycles on (pk, then
  // pm), so rf says a request stands beyond last-but-one cycle's pick, rm
  // beyond last cycle's too. From next cycle's stages (the D side) and pn,
  // next cycle's pm:
  //   rf = al & (vnv_d | (!sel & rqv_d))
  //   rm = al & (na_d  | (!sel & vnv_d & rqv_d))
  // and na_d = P | (Q & s1v), P (nx stays) and Q (S1 loads nx) from flops,
  // so the deep s1v meets the rest only in the last OR.
  logic rf_q_cm02h, rm_q_cm02h;
  logic sel_cm01h;
  assign sel_cm01h = pk_cm01h && pe_cm01h == ix_cm00h;
  logic rf_d_cm01h;
  assign rf_d_cm01h = al_q_cm02h && (vnv_d_cm02h || (!sel_cm01h && rqv_d_cm02h));
  logic rm_d_cm01h;
  assign rm_d_cm01h = (al_q_cm02h && !fr_q_cm02h && na_q_cm02h && !mn_cm02h) ||
                    (al_q_cm02h && !fr_q_cm02h && mx_cm02h && s1v_cm02h) ||
                    (!sel_cm01h && al_q_cm02h && vnv_d_cm02h && rqv_d_cm02h);
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      rf_q_cm02h <= 1'b0;
      rm_q_cm02h <= 1'b0;
    end else begin
      rf_q_cm02h <= rf_d_cm01h;
      rm_q_cm02h <= rm_d_cm01h;
    end
  end
  assign rf_cm02h = rf_q_cm02h;
  assign rm_cm02h = rm_q_cm02h;
  // Straight from their flops: miu_pass reads them only while rf stands.
  assign va_cm02h = rqo_q_cm02h;
  assign rt_cm02h = {reo_q_cm02h, rlo_q_cm02h};
  assign vn_cm02h = vno_q_cm02h;
  assign tn_cm02h = {reo_q_cm02h, vlo_q_cm02h};

  // ---- Checks ------------------------------------------------------------------
  `CCV_ASSERT(we_one, rst_r01h || $countones(we_q_cm01h) <= 1)
  // A live entry never spends (rc is the record while live).
  `CCV_ASSERT(we_live, rst_r01h || !(|we_q_cm01h) || !al_q_cm02h)
  `CCV_ASSERT(un_as, rst_r01h || !al_q_cm02h || un_q_cm02h == (act_q_cm02h & ~snt_q_cm02h))
  // A mark names a request in rq, whose own lane is unsent: no request in
  // the stages shares a line with an earlier one.
  `CCV_ASSERT(pm_rq, rst_r01h || !pm_q_cm02h || rqv_q_cm02h)
  `CCV_ASSERT(pm_new, rst_r01h || !pm_q_cm02h || un_q_cm02h[rl_q_cm02h])
  // A failure clears only lanes sent, none the pick marks in its cycle.
  `CCV_ASSERT(fl_snt, rst_r01h || (fk_cm02h & ~snt_q_cm02h) == '0)
  `CCV_ASSERT(fl_mk, rst_r01h || (fk_cm02h & mk_cm02h) == '0)
  `CCV_ASSERT(pk_live, rst_r01h || !sel_cm01h || al_q_cm02h)
  // Done: live with nothing unsent, and no request in the stages then.
  // A record frees only after MA-54's free took its entry (MI-212, MA rev
  // 589): the early free is the entry's only free, so the record's never
  // finds it live.
  `CCV_ASSERT(fr_gone, rst_r01h || !(al_q_cm02h && !(|wa_q_cm02h) && fr_cm01h[rec_q_cm02h]))
  `CCV_ASSERT(dz_as, rst_r01h || dz_q_cm02h == (al_q_cm02h && un_q_cm02h == '0))
  `CCV_ASSERT(dz_stg, rst_r01h || !dz_q_cm02h || !(rqv_q_cm02h || vnv_q_cm02h || na_q_cm02h))

endmodule
`undef CCV_CLK
`undef CCV_RST
