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
// per record before the split, two lines a pick at most (cap 2: MA 626, 627):
// three stages, nx (two lanes and their hashes), vn (their lines by a decode
// and an AND-OR, out on vn/tn and vn1/tn1) and rq (out on va/rt and va1/rt1),
// each two ways wide and moving as one. Way 1 is a pair's second line: it
// stands only beside way 0 and on way 0's page (VA[47:16]), compared as nx
// moves into vn (way 1 dropped otherwise, its lane found again), so one TLB
// lookup serves the pair (miu_pass). S1 is split (MA 627): S1a, every
// cycle, finds each hash value's lowest unsent active lane (hash VA[10:7])
// off the lines of rq and vn (exact, by the flopped compares eq and eqn)
// and off nx's two hashes, and flops the found set; S1b takes the two
// lowest hash values found, off nx's current hashes, into nx. The two lines
// are then distinct, and no line stands twice in the stages. No recheck: a
// lane S1a found is unsent a cycle on, since only a mark sets sent and a
// mark is on rq's lines, which S1a skipped; A2's write and the free zero
// the found set. Ways take lines in hash order, not lane order (MA 626).
// rf stands while rq or vn does past the picks in flight, rm while one does
// past the pick just made. The pick (pk, pe) sets pm a cycle on; every
// unsent lane whose line is one of rq's takes sent, and the marks go to
// miu_rec: mv (pm, a cycle ahead), then each way's tag {record, L} and its
// lanes (mt/ml, mt1/ml1, held a cycle and cleared), so the record's leaders
// follow. A record asks once a cycle at best, two lines a pick.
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
  localparam int HV = 1 << HB,                                                         // hash values
  localparam int PO = 9                                                                // line bits under the page, VA[15:7]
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
  output logic               p1_cm02h,      // rq's way 1 stands: va1 is a pair's second line (va's page)
  output logic [AW-1:0]      va1_cm02h,
  output logic [TW-1:0]      rt1_cm02h,
  output logic               pn1_cm02h,     // vn's way 1 stands
  output logic [AW-1:0]      vn1_cm02h,
  output logic [TW-1:0]      tn1_cm02h,
  input  logic               pk_cm01h,      // the pass picked
  input  logic [EW-1:0]      pe_cm01h,      //   this entry, if it names ix
  // ---- the mark, to miu_rec: a cycle ahead (only one with lanes beyond L),
  //      then the tag and lanes
  output logic               mv_cm02h,
  output logic [TW-1:0]      mt_cm02h,
  output logic [NL-1:0]      ml_cm02h,
  output logic [TW-1:0]      mt1_cm02h,     // way 1's mark (zero without one)
  output logic [NL-1:0]      ml1_cm02h,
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
  logic rqv_q_cm02h, vnv_q_cm02h, na_q_cm02h;   // the stages hold one: rq, vn, nx (way 0)
  (* keep *) logic r1v_q_cm02h, v1v_q_cm02h;   //   and way 1 beside it (kept: r1o and v1o are their copies out)
  logic n1v_q_cm02h;
  logic tr_q_cm02h;                     // an event last cycle that may free a lane for S1
  logic tr2_q_cm02h;                    //   held a cycle more: S1b reads what S1a found
  logic pm_q_cm02h;                     // picked last cycle
  logic fr_q_cm02h;                     // freed last cycle (the record's or miu_mq's)
  logic dz_q_cm02h;                     // live with every active lane sent (un's gate)
  logic [NS-1:0] wa_q_cm02h;            // the slot whose load left last cycle
  (* keep *) logic fe_q_cm02h;          // fl stands this cycle
  (* keep *) logic feo_q_cm02h;         //   its copy for dn
  logic [NL-1:0] un_q_cm02h;            // the unsent lanes, act & ~snt, kept as flops
  logic [NL-1:0] act_q_cm02h;
  logic [NL*AW-1:0] vl_q_cm02h;
  logic [NL-1:0] snt_q_cm02h;
  (* keep *) logic [RW-1:0] rec_q_cm02h;    // the record, read inside
  (* keep *) logic [RW-1:0] reo_q_cm02h;    //   and its copy out (the tags)
  logic [HV-1:0]    fv_q_cm02h;         // S1a's found set: hash v has a lane
  logic [HV*LW-1:0] fl_q_cm02h;         //   its lowest
  logic [LW-1:0] nx_q_cm02h, nx1_q_cm02h;   // nx: the next pick's lanes
  logic [HB-1:0] hn_q_cm02h, hn1_q_cm02h;   //   and their lines' hashes
  (* keep *) logic [AW-1:0] vn_q_cm02h, vn1_q_cm02h;     // vn: the pick after rq's, its lines
  (* keep *) logic [LW-1:0] vln_q_cm02h, vl1_q_cm02h;    //   and lanes
  (* keep *) logic [AW-1:0] vno_q_cm02h, vn1o_q_cm02h;   // their copies out
  (* keep *) logic [LW-1:0] vlo_q_cm02h, vl1o_q_cm02h;
  (* keep *) logic v1o_q_cm02h;                          //   and way 1's valid out
  (* keep *) logic [AW-1:0] rq_q_cm02h, rq1_q_cm02h;     // rq: the pick's lines
  (* keep *) logic [LW-1:0] rl_q_cm02h, rl1_q_cm02h;     //   and lanes, L
  (* keep *) logic [AW-1:0] rqo_q_cm02h, rq1o_q_cm02h;   // their copies out
  (* keep *) logic [LW-1:0] rlo_q_cm02h, rl1o_q_cm02h;
  (* keep *) logic r1o_q_cm02h;                          //   and way 1's valid out
  logic [NL-1:0] eq_q_cm02h, eq1_q_cm02h;   // lanes whose line is rq's (loaded with it)
  logic [NL-1:0] eqn_q_cm02h, eqn1_q_cm02h; //   and vn's

  // ---- S1a, the stages' moves and S1b, from flops -----------------------------
  logic [NL-1:0] cd_cm02h;              // S1a's candidates
  logic [HV-1:0]    fv_d_cm02h;         // S1a: hash v has a candidate
  logic [HV*LW-1:0] fl_d_cm02h;         //   its lowest
  logic          s1v_cm02h, s1w_cm02h;  // S1b found one, and a second
  logic [LW-1:0] s1n_cm02h, s1n1_cm02h; //   their lanes
  logic [HB-1:0] s1h_cm02h, s1h1_cm02h; //   and hashes
  logic          mr_cm02h, mn_cm02h, mx_cm02h;   // vn to rq, nx to vn, S1b to nx
  logic [AW-1:0] nl_cm02h, nl1_cm02h;   // nx's lines
  logic          pg_cm02h;              // they share a page
  logic          wl_cm02h;              // a leaving load wrote the entry last cycle
  logic          b1_cm02h;              // S1a found one hash value
  logic          by_cm02h;              // the S1 bypass loads nx (MA 694)
  logic [LW-1:0] byn_cm02h;             //   its lane, the lowest unsent
  logic [HB-1:0] byh_cm02h;             //   and its hash, the found set's one value
  logic          rqv_d_cm02h, vnv_d_cm02h, na_d_cm02h;
  logic          r1v_d_cm02h, v1v_d_cm02h, n1v_d_cm02h;
  logic [NL-1:0] mk_cm02h, mk1_cm02h;   // the lanes the pick marks, by way
  logic  [NL-1:0] fk_cm02h;   // lanes failed
  logic  [NL-1:0] flo_cm02h;  //   the groups' ORed
  always_comb begin
    flo_cm02h = '0;
    for (int g = 0; g < NG; g++) flo_cm02h |= fl_cm02h[g*NL +: NL];
  end
  assign fk_cm02h = {NL{fe_q_cm02h}} & flo_cm02h;
  assign wl_cm02h = |wa_q_cm02h;
  assign by_cm02h = wl_cm02h && b1_cm02h;
  always_comb begin
    // The pick pm names is rq's: its lines' unsent lanes take sent.
    mk_cm02h  = pm_q_cm02h ? un_q_cm02h & eq_q_cm02h : '0;
    mk1_cm02h = pm_q_cm02h && r1v_q_cm02h ? un_q_cm02h & eq1_q_cm02h : '0;
    // S1a: the unsent lanes off rq's and vn's lines and nx's hashes; per
    // hash value its lowest, by a priority tree (log2 NL levels of muxes
    // carrying the lane).
    cd_cm02h = un_q_cm02h & ~({NL{rqv_q_cm02h}} & eq_q_cm02h)  & ~({NL{r1v_q_cm02h}} & eq1_q_cm02h)
                          & ~({NL{vnv_q_cm02h}} & eqn_q_cm02h) & ~({NL{v1v_q_cm02h}} & eqn1_q_cm02h);
    for (int l = 0; l < NL; l++)
      cd_cm02h[l] = cd_cm02h[l] && !(na_q_cm02h && vl_q_cm02h[l*AW +: HB] == hn_q_cm02h)
                                && !(n1v_q_cm02h && vl_q_cm02h[l*AW +: HB] == hn1_q_cm02h);
    for (int v = 0; v < HV; v++) begin
      logic [NL-1:0] tv;
      logic [NL*LW-1:0] tn;
      for (int l = 0; l < NL; l++) begin
        tv[l] = cd_cm02h[l] && vl_q_cm02h[l*AW +: HB] == HB'(v);
        tn[l*LW +: LW] = LW'(l);
      end
      for (int w = 1; w < NL; w = w * 2)
        for (int l = 0; l + w < NL; l = l + 2 * w) begin
          tn[l*LW +: LW] = tv[l] ? tn[l*LW +: LW] : tn[(l + w)*LW +: LW];
          tv[l] = tv[l] || tv[l + w];
        end
      fv_d_cm02h[v] = tv[0];
      fl_d_cm02h[v*LW +: LW] = tn[0 +: LW];
    end
    // S1b: the two lowest hash values found, off nx's current hashes. Per
    // value, whether one and whether two values below it are found, by a
    // prefix tree (log2 HV levels); the first is found with none below, the
    // second with one; each lane and hash by an AND-OR.
    begin
      logic [HV-1:0] av, b1, b2, s0, s1;
      for (int v = 0; v < HV; v++)
        av[v] = fv_q_cm02h[v] && !(na_q_cm02h && hn_q_cm02h == HB'(v)) && !(n1v_q_cm02h && hn1_q_cm02h == HB'(v));
      // b1[v]: some value below v is found; b2[v]: two are. Kogge-Stone
      // over the (any, two) pairs of the values below.
      begin
        logic [HV-1:0] o1, o2;
        o1 = av; o2 = '0;
        for (int w = 1; w < HV; w = w * 2) begin
          logic [HV-1:0] n1, n2;
          for (int v = 0; v < HV; v++)
            if (v >= w) begin
              n1[v] = o1[v] || o1[v - w];
              n2[v] = o2[v] || o2[v - w] || (o1[v] && o1[v - w]);
            end else begin
              n1[v] = o1[v];
              n2[v] = o2[v];
            end
          o1 = n1; o2 = n2;
        end
        // o1/o2 count v itself; below v is v-1's.
        b1[0] = 1'b0; b2[0] = 1'b0;
        for (int v = 1; v < HV; v++) begin
          b1[v] = o1[v - 1];
          b2[v] = o2[v - 1];
        end
        s1v_cm02h = o1[HV-1];
        s1w_cm02h = o2[HV-1];
      end
      s0 = av & ~b1;
      s1 = av & b1 & ~b2;
      s1n_cm02h = '0; s1n1_cm02h = '0; s1h_cm02h = '0; s1h1_cm02h = '0;
      for (int v = 0; v < HV; v++) begin
        s1n_cm02h  |= {LW{s0[v]}} & fl_q_cm02h[v*LW +: LW];
        s1n1_cm02h |= {LW{s1[v]}} & fl_q_cm02h[v*LW +: LW];
        s1h_cm02h  |= {HB{s0[v]}} & HB'(v);
        s1h1_cm02h |= {HB{s1[v]}} & HB'(v);
      end
    end
    // The S1 bypass (MA 685, 694): the cycle after a leaving load's write
    // (wl), the stages are empty and S1a's set is of the new lines alone. If
    // it holds one hash value, the record has no pair to wait for: nx takes
    // the lowest unsent lane (off un's flops) and that hash at once, a cycle
    // ahead of S1b. Every unsent lane then has that hash, so the lowest is
    // S1a's own find; S1b, a cycle on, skips it by nx's hash.
    begin
      logic [NL-1:0] bv;
      logic [NL*LW-1:0] bn;
      logic          o1, o2;
      bv = un_q_cm02h;
      for (int l = 0; l < NL; l++) bn[l*LW +: LW] = LW'(l);
      for (int w = 1; w < NL; w = w * 2)
        for (int l = 0; l + w < NL; l = l + 2 * w) begin
          bn[l*LW +: LW] = bv[l] ? bn[l*LW +: LW] : bn[(l + w)*LW +: LW];
          bv[l] = bv[l] || bv[l + w];
        end
      byn_cm02h = bn[0 +: LW];
      // One value found: any and not two, by a pairwise tree.
      begin
        logic [HV-1:0] a1, a2;
        a1 = fv_d_cm02h; a2 = '0;
        for (int w = 1; w < HV; w = w * 2)
          for (int v = 0; v + w < HV; v = v + 2 * w) begin
            a2[v] = a2[v] || a2[v + w] || (a1[v] && a1[v + w]);
            a1[v] = a1[v] || a1[v + w];
          end
        o1 = a1[0]; o2 = a2[0];
      end
      b1_cm02h = o1 && !o2;
      byh_cm02h = '0;
      for (int v = 0; v < HV; v++) byh_cm02h |= {HB{fv_d_cm02h[v]}} & HB'(v);
    end
    // nx's lines, by a decode and an AND-OR, and whether they share a page.
    nl_cm02h = '0; nl1_cm02h = '0;
    for (int l = 0; l < NL; l++) begin
      nl_cm02h  |= {AW{nx_q_cm02h  == LW'(l)}} & vl_q_cm02h[l*AW +: AW];
      nl1_cm02h |= {AW{nx1_q_cm02h == LW'(l)}} & vl_q_cm02h[l*AW +: AW];
    end
    pg_cm02h = nl1_cm02h[AW-1:PO] == nl_cm02h[AW-1:PO];
    // The moves, from flops: pm moves rq out; vn moves into an rq that is
    // empty or leaving; nx into a vn that is; S1b into an nx that moves, or
    // into an empty one after an event that may have freed a lane (two
    // cycles on: S1a's flop between). A stage's ways move as one.
    mr_cm02h = vnv_q_cm02h && (pm_q_cm02h || !rqv_q_cm02h);
    mn_cm02h = na_q_cm02h && (!vnv_q_cm02h || mr_cm02h);
    mx_cm02h = mn_cm02h || (!na_q_cm02h && al_q_cm02h && (|un_q_cm02h) && tr2_q_cm02h);
    rqv_d_cm02h = !fr_q_cm02h && (mr_cm02h || (rqv_q_cm02h && !pm_q_cm02h));
    vnv_d_cm02h = !fr_q_cm02h && (mn_cm02h || (vnv_q_cm02h && !mr_cm02h));
    na_d_cm02h  = !fr_q_cm02h && (mx_cm02h ? s1v_cm02h : (na_q_cm02h && !mn_cm02h) || by_cm02h);
    r1v_d_cm02h = !fr_q_cm02h && (mr_cm02h ? v1v_q_cm02h : r1v_q_cm02h && !pm_q_cm02h);
    v1v_d_cm02h = !fr_q_cm02h && (mn_cm02h ? n1v_q_cm02h && pg_cm02h : v1v_q_cm02h && !mr_cm02h);
    n1v_d_cm02h = !fr_q_cm02h && (mx_cm02h ? s1w_cm02h : n1v_q_cm02h && !mn_cm02h);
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
      r1v_q_cm02h <= 1'b0;
      v1v_q_cm02h <= 1'b0;
      n1v_q_cm02h <= 1'b0;
      pm_q_cm02h  <= 1'b0;
      fr_q_cm02h  <= 1'b0;
      tr_q_cm02h  <= 1'b0;
      tr2_q_cm02h <= 1'b0;
      wa_q_cm02h  <= '0;
      fe_q_cm02h  <= 1'b0;
      feo_q_cm02h <= 1'b0;
    end else begin
      al_q_cm02h  <= (al_q_cm02h && !fr_q_cm02h) || lv_cm01h;
      rqv_q_cm02h <= rqv_d_cm02h;
      vnv_q_cm02h <= vnv_d_cm02h;
      na_q_cm02h  <= na_d_cm02h;
      r1v_q_cm02h <= r1v_d_cm02h;
      v1v_q_cm02h <= v1v_d_cm02h;
      n1v_q_cm02h <= n1v_d_cm02h;
      pm_q_cm02h  <= pn_cm01h;
      fr_q_cm02h  <= fq_cm01h && al_q_cm02h && !fr_q_cm02h;   // once: fq is a level, al clears a cycle on
      wa_q_cm02h  <= we_q_cm01h & av_cm01h;
      fe_q_cm02h  <= fe_cm01h;
      feo_q_cm02h <= fe_cm01h;
      // An event that may free a lane for S1: nx moving (its hashes, and
      // way 1's lane when it leaves vn for its page), a failure, A2's
      // write. A mark only takes lanes.
      tr_q_cm02h  <= mn_cm02h || fe_q_cm02h || wr_en_cm01h;
      tr2_q_cm02h <= tr_q_cm02h;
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
  assign snt_d_cm02h = clr_cm02h ? '0 : (snt_q_cm02h | mk_cm02h | mk1_cm02h) & ~fk_cm02h;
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
  assign dn_cm02h = dz_q_cm02h && !feo_q_cm02h && !fr_q_cm02h;
  logic sn_en_cm02h;
  assign sn_en_cm02h = wr_en_cm01h || pm_q_cm02h || fe_q_cm02h || fr_q_cm02h || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (sn_en_cm02h) snt_q_cm02h <= wr_en_cm01h ? '0 : snt_d_cm02h;
  end

  // nx's lanes load only when the found set holds one: with none S1b finds
  // nothing, nx goes empty, and its lanes are read only while it holds one.
  logic nx_en_cm02h;
  logic fa_q_cm02h;   // the found set holds a lane (S1b may load nx)
  // The bypass's cycle loads it too, from the bypass by wl (a flop): S1b
  // never loads nx then (by_mx), and nx is read only if by holds it.
  assign nx_en_cm02h = (mx_cm02h && fa_q_cm02h) || wl_cm02h;

  // ---- S1a's found set ---------------------------------------------------------
  logic fs_en_cm02h;
  // It is S1a of last cycle's state, so it moves only a cycle after what S1a
  // reads moved (ch, a flop): A2's write (a cycle on it is found from the
  // new lines, before S1b first reads it at tr2), a failure (lanes unsent),
  // nx moving or loading lanes (its hashes, vn's lines, way 1 dropped for its
  // page). Nothing zeroes it but the reset: an entry frees done, every lane
  // sent, so its set is empty then (fs_free), and a write recomputes it. A pick and vn's move into rq
  // change nothing S1a finds: the lanes a pick marks are on rq's lines,
  // which it skips, and they are sent once rq's lines leave. In between it
  // holds what it would load again.
  logic ch_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) ch_q_cm02h <= 1'b0;
    else          ch_q_cm02h <= wr_en_cm01h || fe_q_cm02h || mn_cm02h || (mx_cm02h && fa_q_cm02h) || by_cm02h;
  end
  always_ff @(posedge miu_core_clk) begin
    if (fs_en_cm02h) fa_q_cm02h <= !rst_r01h && (|fv_d_cm02h);
  end
  assign fs_en_cm02h = ch_q_cm02h || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (fs_en_cm02h) begin
      fv_q_cm02h <= rst_r01h ? '0 : fv_d_cm02h;
      fl_q_cm02h <= fl_d_cm02h;
    end
  end

  // ---- The stages: S1b into nx (lanes), nx's lines into vn, vn into rq --------
  always_ff @(posedge miu_core_clk) begin
    if (nx_en_cm02h) begin
      nx_q_cm02h  <= wl_cm02h ? byn_cm02h : s1n_cm02h;
      hn_q_cm02h  <= wl_cm02h ? byh_cm02h : s1h_cm02h;
      nx1_q_cm02h <= s1n1_cm02h;
      hn1_q_cm02h <= s1h1_cm02h;
    end
  end
  logic vn_en_cm02h;
  assign vn_en_cm02h = mn_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (vn_en_cm02h) begin
      vn_q_cm02h   <= nl_cm02h;
      vln_q_cm02h  <= nx_q_cm02h;
      vno_q_cm02h  <= nl_cm02h;
      vlo_q_cm02h  <= nx_q_cm02h;
      vn1_q_cm02h  <= nl1_cm02h;
      vl1_q_cm02h  <= nx1_q_cm02h;
      vn1o_q_cm02h <= nl1_cm02h;
      vl1o_q_cm02h <= nx1_q_cm02h;
      for (int l = 0; l < NL; l++) begin
        eqn_q_cm02h[l]  <= vl_q_cm02h[l*AW +: AW] == nl_cm02h;
        eqn1_q_cm02h[l] <= vl_q_cm02h[l*AW +: AW] == nl1_cm02h;
      end
    end
  end
  logic rq_en_cm02h;
  assign rq_en_cm02h = mr_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rq_en_cm02h) begin
      rq_q_cm02h   <= vn_q_cm02h;
      rl_q_cm02h   <= vln_q_cm02h;
      rqo_q_cm02h  <= vn_q_cm02h;
      rlo_q_cm02h  <= vln_q_cm02h;
      eq_q_cm02h   <= eqn_q_cm02h;
      rq1_q_cm02h  <= vn1_q_cm02h;
      rl1_q_cm02h  <= vl1_q_cm02h;
      rq1o_q_cm02h <= vn1_q_cm02h;
      rl1o_q_cm02h <= vl1_q_cm02h;
      eq1_q_cm02h  <= eqn1_q_cm02h;
    end
  end
  // Way 1's valids out: copies of r1v and v1v, by their own D.
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      r1o_q_cm02h <= 1'b0;
      v1o_q_cm02h <= 1'b0;
    end else begin
      r1o_q_cm02h <= r1v_d_cm02h;
      v1o_q_cm02h <= v1v_d_cm02h;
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
  logic mur_cm02h, muq_cm02h;           // vn's lanes beyond their L, rq's (either way)
  logic mul_cm01h;                      // a lane beyond L may be marked
  always_comb begin
    // A failure in hand counts every lane as one it may unsend (fe_q, not
    // its lanes: the failed lanes arrive late, MA rev 572), so mv may rise
    // for a mark of L alone, which writes nothing.
    mur_cm02h = 1'b0; muq_cm02h = 1'b0;
    for (int l = 0; l < NL; l++) begin
      mur_cm02h |= eqn_q_cm02h[l] && (un_q_cm02h[l] || fe_q_cm02h) && vln_q_cm02h != LW'(l);
      muq_cm02h |= eq_q_cm02h[l]  && (un_q_cm02h[l] || fe_q_cm02h) && rl_q_cm02h  != LW'(l);
      mur_cm02h |= v1v_q_cm02h && eqn1_q_cm02h[l] && (un_q_cm02h[l] || fe_q_cm02h) && vl1_q_cm02h != LW'(l);
      muq_cm02h |= r1v_q_cm02h && eq1_q_cm02h[l]  && (un_q_cm02h[l] || fe_q_cm02h) && rl1_q_cm02h != LW'(l);
    end
    mul_cm01h = (mr_cm02h ? mur_cm02h : muq_cm02h) || wr_en_cm01h || fr_q_cm02h;
  end
  (* keep *) logic pmo_q_cm02h;
  logic [TW-1:0] mt_q_cm02h, mt1_q_cm02h;
  logic [NL-1:0] ml_q_cm02h, ml1_q_cm02h;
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
      mt_q_cm02h  <= pm_q_cm02h && !rst_r01h ? {rec_q_cm02h, rl_q_cm02h} : '0;
      ml_q_cm02h  <= pm_q_cm02h && !rst_r01h ? mk_cm02h : '0;
      mt1_q_cm02h <= pm_q_cm02h && r1v_q_cm02h && !rst_r01h ? {rec_q_cm02h, rl1_q_cm02h} : '0;
      ml1_q_cm02h <= pm_q_cm02h && !rst_r01h ? mk1_cm02h : '0;
    end
  end
  assign mv_cm02h = pmo_q_cm02h;
  assign mt_cm02h = mt_q_cm02h;
  assign ml_cm02h = ml_q_cm02h;
  assign mt1_cm02h = mt1_q_cm02h;
  assign ml1_cm02h = ml1_q_cm02h;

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
                    (!fr_q_cm02h && by_cm02h) ||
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
  assign p1_cm02h  = r1o_q_cm02h;
  assign va1_cm02h = rq1o_q_cm02h;
  assign rt1_cm02h = {reo_q_cm02h, rl1o_q_cm02h};
  assign pn1_cm02h = v1o_q_cm02h;
  assign vn1_cm02h = vn1o_q_cm02h;
  assign tn1_cm02h = {reo_q_cm02h, vl1o_q_cm02h};

  logic [HV-1:0] fv_ok_cm02h;   // assertion only
  always_comb
    for (int v = 0; v < HV; v++) begin
      logic [LW-1:0] l;
      l = fl_q_cm02h[v*LW +: LW];
      fv_ok_cm02h[v] = un_q_cm02h[l] && vl_q_cm02h[l*AW +: HB] == HB'(v);
    end

  // ---- Checks ------------------------------------------------------------------
  `CCV_ASSERT(we_one, rst_r01h || $countones(we_q_cm01h) <= 1)
  // A live entry never spends (rc is the record while live).
  `CCV_ASSERT(we_live, rst_r01h || !(|we_q_cm01h) || !al_q_cm02h)
  `CCV_ASSERT(un_as, rst_r01h || !al_q_cm02h || un_q_cm02h == (act_q_cm02h & ~snt_q_cm02h))
  // A mark names a request in rq, whose own lane is unsent: no request in
  // the stages shares a line with an earlier one.
  `CCV_ASSERT(pm_rq, rst_r01h || !pm_q_cm02h || rqv_q_cm02h)
  `CCV_ASSERT(pm_new, rst_r01h || !pm_q_cm02h || un_q_cm02h[rl_q_cm02h])
  `CCV_ASSERT(pm_new1, rst_r01h || !pm_q_cm02h || !r1v_q_cm02h || un_q_cm02h[rl1_q_cm02h])
  // Way 1 stands only beside way 0, on its page, with another line.
  `CCV_ASSERT(w1_rq, rst_r01h || !r1v_q_cm02h || (rqv_q_cm02h && rq1_q_cm02h[AW-1:PO] == rq_q_cm02h[AW-1:PO] &&
                                                  rq1_q_cm02h != rq_q_cm02h))
  `CCV_ASSERT(w1_vn, rst_r01h || !v1v_q_cm02h || (vnv_q_cm02h && vn1_q_cm02h[AW-1:PO] == vn_q_cm02h[AW-1:PO] &&
                                                  vn1_q_cm02h != vn_q_cm02h))
  `CCV_ASSERT(w1_nx, rst_r01h || !n1v_q_cm02h || (na_q_cm02h && hn1_q_cm02h != hn_q_cm02h))
  // S1a's found lanes are unsent and carry their hash (no recheck: MA 627).
  // Checked where the set is current (no ch: what S1a reads held still);
  // the cycle after a write it may still hold an earlier load's lanes (a hit
  // writes the lines too), and S1b first reads it a cycle later (tr2).
  `CCV_ASSERT(fs_un, rst_r01h || !al_q_cm02h || ch_q_cm02h || (fv_q_cm02h & ~fv_ok_cm02h) == '0)
  `CCV_ASSERT(fs_free, rst_r01h || !fr_q_cm02h || ch_q_cm02h || fv_q_cm02h == '0)
  // A failure clears only lanes sent, none the pick marks in its cycle.
  `CCV_ASSERT(fl_snt, rst_r01h || (fk_cm02h & ~snt_q_cm02h) == '0)
  `CCV_ASSERT(fl_mk, rst_r01h || (fk_cm02h & (mk_cm02h | mk1_cm02h)) == '0)
  `CCV_ASSERT(pk_live, rst_r01h || !sel_cm01h || al_q_cm02h)
  // Done: live with nothing unsent, and no request in the stages then.
  // A record frees only after MA-54's free took its entry (MI-212, MA rev
  // 589): the early free is the entry's only free, so the record's never
  // finds it live.
  // The bypass's lane is unsent and has the hash it loads (by_hash).
  `CCV_ASSERT(by_hash, rst_r01h || !by_cm02h || (un_q_cm02h[byn_cm02h] && vl_q_cm02h[byn_cm02h*AW +: HB] == byh_cm02h))
  // The cycle after a leaving load's write, the stages are empty and S1b
  // waits a cycle on (tr2), so wl alone selects the bypass's lane (by_mx).
  `CCV_ASSERT(by_mx, rst_r01h || !wl_cm02h || (!mx_cm02h && !na_q_cm02h && !vnv_q_cm02h && !rqv_q_cm02h))
  `CCV_ASSERT(fr_gone, rst_r01h || !(al_q_cm02h && !(|wa_q_cm02h) && fr_cm01h[rec_q_cm02h]))
  `CCV_ASSERT(dz_as, rst_r01h || dz_q_cm02h == (al_q_cm02h && un_q_cm02h == '0))
  `CCV_ASSERT(dz_stg, rst_r01h || !dz_q_cm02h || !(rqv_q_cm02h || vnv_q_cm02h || na_q_cm02h))

endmodule
`undef CCV_CLK
`undef CCV_RST
