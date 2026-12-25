//===-- miu_rsp.sv - MIU R1: a first pass's hit, its data and completion ---===//
//
// Spec: docs/design-snapshots/miu-spec.md (live: CCV per-block architecture
//       specs, MIU tab, "MA's Phase 2", slice 1): the stage table's H+7
//       (R1) row, the module partition's miu_rsp row (R1: data valid, lead
//       fields of ccv_miu_rcu_data, per-lane selects, completion state), and
//       Port NGD budgets (miu_rsp outputs from flops).
//
// Slice 1's R1. A first-pass lookup on lookup slot k launched at H+2 and
// its response valid lands on rsp slot k at R1 = H+7; that it lands then is
// its hit (the L1-hit contract). miu_hitq names, per lookup slot, the
// lookup's MQ entry and its address slot. A memop of footprint F on address
// slot a (its lead pipe) owns lookup slots a .. a+F-1, group g of its 32/F
// lanes on slot a+g (miu_lead); a group with no active lane launches no
// lookup. Its data is valid only if every group with an active lane has
// its lookup at R1 (not dropped at A2; miu_hitq drops those) and a response
// on its rsp slot. Then, per address slot a, this module reads the
// memop's MQ entry (miu_mq's echo and A1 view, and its lane map) and flops:
//   - dv, the data valid on data slot a (launch R2, H+8), which is also the
//     completion's (miu_out gates it with the syndrome, MA-28 (c));
//   - rr, dv and not ps: a standing hit's data goes out, so miu_rec takes
//     its reservation back (MA 708);
//   - ccv_miu_rcu_data's lead fields: active_mask (the issue mask),
//     phys_dst, dst_pos, dst_width (the memop's chwidth) and phys_pred;
//   - rob_tag, and the completion state: done_row, rs_idx, the entry;
//   - per lane, its line select (the rsp slot of its group, a + l/(32/F))
//     and its lane map (address [6:0]: the word in the line and the byte),
//     which miu_ext reads at R2, with the memop's xfer_size and
//     xfer_signed (O-80's sized fill; xz, the A1 view's bottom 3 bits).
// pred_we and pred_result are 0 here (a load writes no predicate): the
// predicate transfer (TI-36) comes with its map, a later slice's hook.
// Slice 2 (MA's ruling on MI-76 (a), MA rev 298): a later pass that hits
// lands at its lookup's contract slot too, and miu_hitq names it with its
// pass bit and tag {record, L}. Its data goes on its memop's lead-pipe slot,
// the slot that owns its MQ entry (entry / NC, miu_mq's partition), with
// active_mask its lane mask (the lanes whose leader is L; pm_cm12h, whose
// source MA rules in MI-79) and each lane's select on the pass's lookup
// slot. It sends no completion (miu_late completes a record): ps marks the
// slot's message a pass's, pt its tag. RA-28 (a): A1 gives a pass a slot only
// in a cycle whose first passes' footprints miss the pass memop's, so a
// hitting pass never shares a data slot with a first pass (assertion
// pass_beside_hit). Several passes of one memop hitting in one cycle go as
// one message, their masks ORed (disjoint: assertion merge_disjoint); a
// pass of another memop on the same data
// slot yields (the lowest lookup slot's memop wins): yv/yt name it, and
// miu_rec clears sent on its lanes so it is requested again (bin
// pass_ra28_yield). Responses that read their id (refills, re-reads, UE
// second answers; MI-76 (b)/(c), MI-77) are not here yet.
// MI-187 (MA rev 508, (a)): a pass reads its memop's echo, A1 bits and
// lane map from its record's copy (miu_rec's cp, written at A2; miu_hitq's
// hr, the tag's record one-hot), never from the MQ entry, which MA-54 frees
// at the last pass's launch + 2 and may give a new memop while the
// record's passes still run. miu_hitq's entry select (hd) names no entry
// for a pass (assertion mq_pass_no_entry), and a memop's passes merge by
// record, not entry.
//
// That a response at R1 on a first pass's slot is that pass's hit assumes
// DCU sends no other response on that slot in that cycle: a missed first
// pass sends nothing at its contract slot (no completion is the miss), and
// a refill's slot is reserved by its notice. The check hit_pay (below) is
// for the bench; the payload's hit bit lands only at R2.
//
// Stage tags count from the memop's arrival, as miu_hitq does: R1 = 12,
// this module's flops 13. The rsp valid (dcu_miu_rsp_s<k>_valid) lands at
// 11 and is flopped here at 12 (rq), the module's own lead: every enable
// opens on it (CG-5), the data valid's while it is set or was. The MQ's
// views are flops (miu_mq's, tags 02 and 07), held for the memop's life.
//
// Depth: each lookup slot reads its own entry, a 40:1 AND-OR on
// miu_hitq's one-hot entry flops (hd), ORed with its record's copy, an
// NR:1 AND-OR on the one-hot record flops (hr), and address slot a ORs the reads
// of its lookups (first passes m, or the winning pass's f), so the m/f
// logic meets only a 4:1 AND-OR, never the entry decode's 299-load fanout;
// the data valid then takes the footprint and each group's activity from
// the read.
//
// The reference is the MIU model's first-pass hit (sim/miu/miu_block.cpp:
// dataMsg and cmpl at the L1 contract), and test/miu/rsp_tb.cpp holds this
// module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_rsp #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                                   // 4
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // 40
  parameter  int NL = ccv_params_pkg::CCV_W_LANE_MASK,                                 // lanes, 32
  localparam int EW = $clog2(NE),
  localparam int SB = (NS > 1) ? $clog2(NS) : 1,
  localparam int LB = 7,                                       // a lane's map: address [6:0]
  localparam int XW = SB + LB,                                 // a lane's select
  // The echo (miu_mq's HI view, the payload's top bits, first field most
  // significant): rob_tag, done_row, rs_idx, phys_dst, dst_pos, phys_pred,
  // issue_mask.
  localparam int TW = ccv_prov_pkg::CCV_P_W_ROB_TAG,
  localparam int DW = 2,
  localparam int IW = ccv_prov_pkg::CCV_P_W_RS_IDX,
  localparam int GW = ccv_prov_pkg::CCV_P_W_PHYS_REG,
  localparam int OW = ccv_params_pkg::CCV_W_PHYS_POS,
  localparam int PW = ccv_prov_pkg::CCV_P_W_PHYS_PRED,
  localparam int HW = TW + DW + IW + GW + OW + PW + NL,                                // 63
  // The A1 view (miu_mq's, the payload's low bits): chwidth then pipes,
  // just below mem_op, whose LSB is MOP (miu_mq's).
  localparam int CW = ccv_params_pkg::CCV_W_CHWIDTH,
  localparam int MOP = CW + ccv_params_pkg::CCV_MIU_PIPES + ccv_params_pkg::CCV_W_DISP + 1 +
                       ccv_params_pkg::CCV_L_W_SPACE + ccv_params_pkg::CCV_L_W_ORDERING +
                       1 + 4 + 1 + 2 + 1,                                              // 51
  localparam int AW = MOP + ccv_prelim_pkg::CCV_L_W_MEM_OP + ccv_prov_pkg::CCV_P_W_CTA_SLOT +
                      ccv_params_pkg::CCV_W_WARP_ID,                                   // 63
  localparam int NC = NE / NS,                                 // a slot's MQ entries
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT, // records
  parameter  int RTW = $clog2(NR) + 5,                         // a pass's tag {record, L}
  // A record's copy (miu_rec, MI-187): {echo, A1 bits, lane map}, the A1
  // bits {chwidth, pipes, xfer_size, xfer_signed}.
  localparam int XA = CW + NS + 3,
  localparam int CP = HW + XA + NL*LB                                                  // 296
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  // dcu_miu_rsp_s<k>_valid, the no-flop end (11): a response lands at R1.
  input  logic [NS-1:0]      v_cm11h,
  // miu_hitq's R1 flops: lookup slot k's lookup, its entry and address slot
  // (a first pass's), its pass bit and tag (a pass's).
  input  logic [NS-1:0]      hv_cm12h,
  input  logic [NS*EW-1:0]   he_cm12h,
  input  logic [NS*NE-1:0]   hd_cm12h,      // ...and one-hot, the entry read's select (first passes only)
  input  logic [NS*NR-1:0]   hr_cm12h,      // a pass's record, one-hot, its copy's read select
  input  logic [NS*SB-1:0]   hs_cm12h,
  input  logic [NS-1:0]      hp_cm12h,
  input  logic [NS*RTW-1:0]  ht_cm12h,
  // A pass's lane mask at R1, per lookup slot (MI-79).
  input  logic [NS*NL-1:0]   pm_cm12h,
  // miu_mq's flops: each entry's echo, A1 view and lane map.
  input  logic [NE*HW-1:0]   hi_cm02h,
  input  logic [NE*AW-1:0]   a1_cm02h,
  input  logic [NE*NL*LB-1:0] lm_cm07h,
  // miu_rec's flops: each record's copy, written at A2 (MI-187). A pass
  // reads its memop's echo, A1 bits and lane map here, never from the MQ
  // entry, which may be freed and reused while the record's passes run
  // (MA-54).
  input  logic [NR*CP-1:0]   cp_cm07h,
  // R1's flops, per address (data) slot a.
  output logic [NS-1:0]      dv_cm13h,      // data and completion valid
  output logic [NS*NL-1:0]   am_cm13h,      // active_mask (and the completion's lane_mask)
  output logic [NS*GW-1:0]   pd_cm13h,      // phys_dst
  output logic [NS*OW-1:0]   pp_cm13h,      // dst_pos
  output logic [NS*CW-1:0]   dw_cm13h,      // dst_width
  output logic [NS*3-1:0]    xz_cm13h,      // {xfer_size, xfer_signed} (O-80), miu_ext's fill
  output logic [NS*PW-1:0]   pr_cm13h,      // phys_pred
  output logic [NS*TW-1:0]   rt_cm13h,      // rob_tag
  output logic [NS*DW-1:0]   dr_cm13h,      // done_row
  output logic [NS*IW-1:0]   ri_cm13h,      // rs_idx
  output logic [NS*EW-1:0]   me_cm13h,      // the MQ entry (its free)
  output logic [NS*NL*XW-1:0] xs_cm13h,     // per lane: {rsp slot, address [6:0]}
  output logic [NS-1:0]      ps_cm13h,      // the slot's message is a pass's (no completion)
  output logic [NS*RTW-1:0]  pt_cm13h,      //   its tag {record, L}
  // Per lookup slot: a hitting pass that yielded (RA-28 (a)), and its tag.
  output logic [NS-1:0]      yv_cm13h,
  output logic [NS*RTW-1:0]  yt_cm13h,
  // Per address (data) slot: a standing hit's data goes out, dv and not
  // ps, its reservation returned to miu_rec (rr; MA 708).
  output logic [NS-1:0]      rr_cm13h
);

  if (NS != 4 || NL != 32) begin : g_chk
    $error("miu_rsp: built for 4 pipes of 32 lanes (footprints 1, 2, 4)");
  end

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- 12: the rsp valids, this module's own lead (CG-5) -----------------
  // Two (* keep *) copies: rq for the control, rql for the lane map's
  // select alone, so neither drives the whole read (NGD fanout term).
  (* keep *) logic [NS-1:0] rq_q_cm12h;
  (* keep *) logic [NS-1:0] rql_q_cm12h;
  // And the payload's open, |v flopped, a (* keep *) copy per response slot,
  // so no one net enables all four slots' payload flops (OI-318: at an
  // 8-bit rob_tag |rq_q's tree put the capture at 25.6).
  (* keep *) logic [NS-1:0] pe_q_cm12h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      rq_q_cm12h  <= '0;
      rql_q_cm12h <= '0;
      pe_q_cm12h  <= '0;
    end else begin
      rq_q_cm12h  <= v_cm11h;
      rql_q_cm12h <= v_cm11h;
      pe_q_cm12h  <= {NS{|v_cm11h}};
    end
  end

  // ---- 12: per address slot, its lookups, entry and the MQ read ----------
  // m[a][k]: lookup slot k holds a first pass of address slot a's memop.
  // A memop on slot a owns only slots at or above a in its aligned block.
  localparam logic [NS*NS-1:0] OWN = {4'b1000, 4'b1100, 4'b0010, 4'b1111};   // slot a's at [a*NS +: NS]
  logic [NS-1:0] m_cm12h [NS];
  always_comb
    for (int a = 0; a < NS; a++)
      for (int k = 0; k < NS; k++)
        m_cm12h[a][k] = OWN[a*NS + k] && hv_cm12h[k] && !hp_cm12h[k] && hs_cm12h[k*SB +: SB] == SB'(a);

  // ---- 12: the passes that hit, per data slot ------------------------------
  // c[a][k]: lookup slot k holds a pass whose entry is slot a's (from
  // miu_hitq's flops alone); q adds that its response landed. f[a]: the
  // lowest such k, whose memop wins slot a; w[a][k]: passes of that memop,
  // which go together (their records equal f's: eq, pairwise from the
  // tags' record fields, so no select of f's precedes the compare; not the
  // entries, which a freed entry's next memop may share, MI-187); the rest
  // yield.
  function automatic logic [NS-1:0] first(input logic [NS-1:0] v);
    first = v & ~(v << 1) & ~(v << 2) & ~(v << 3);
  endfunction
  logic [NS-1:0] c_cm12h [NS];
  logic [NS*NS-1:0] eq_cm12h;          // [k*NS + j]: k's entry is j's
  always_comb begin
    for (int a = 0; a < NS; a++)
      for (int k = 0; k < NS; k++)
        c_cm12h[a][k] = hv_cm12h[k] && hp_cm12h[k] &&
                        he_cm12h[k*EW +: EW] >= EW'(a * NC) && he_cm12h[k*EW +: EW] < EW'((a + 1) * NC);
    for (int k = 0; k < NS; k++)
      for (int j = 0; j < NS; j++)
        eq_cm12h[k*NS + j] = ht_cm12h[k*RTW + 5 +: RTW - 5] == ht_cm12h[j*RTW + 5 +: RTW - 5];
  end
  logic [NS-1:0] q_cm12h [NS];
  logic [NS-1:0] f_cm12h [NS];
  logic [NS-1:0] fl_cm12h [NS];        // f from rql, for the lane map's select
  logic [NS-1:0] w_cm12h [NS];
  logic [RTW-1:0] ft_cm12h [NS];
  logic [NS-1:0] y_d_cm12h;
  always_comb begin
    y_d_cm12h = '0;
    for (int a = 0; a < NS; a++) begin
      q_cm12h[a]  = c_cm12h[a] & rq_q_cm12h;
      f_cm12h[a]  = first(q_cm12h[a]);
      fl_cm12h[a] = first(c_cm12h[a] & rql_q_cm12h);
      ft_cm12h[a] = '0;
      for (int k = 0; k < NS; k++)
        ft_cm12h[a] = ft_cm12h[a] | ({RTW{f_cm12h[a][k]}} & ht_cm12h[k*RTW +: RTW]);
      for (int k = 0; k < NS; k++) begin
        logic e;
        e = 1'b0;
        for (int j = 0; j < NS; j++) e |= f_cm12h[a][j] && eq_cm12h[k*NS + j];
        w_cm12h[a][k] = q_cm12h[a][k] && e;
        y_d_cm12h[k] = y_d_cm12h[k] | (q_cm12h[a][k] && !e);
      end
    end
  end

  // ---- 12: the reads -------------------------------------------------------
  // In two levels, so the address slot's choice is off the entry's fanout:
  // each lookup slot k reads its own entry (he[k], decoded straight from
  // miu_hitq's flops, an AND-OR over the entries) and works out, for each
  // address slot a its memop might own, the footprint (f4, f2) and each
  // group's need from its own read; address slot a then ORs the results of
  // its lookups (m, or f: they name one entry, so the OR is that entry's).
  // One level with a's one-hot entry put the m/f logic before a 299-load
  // net, and the footprint after the read (NGD-1 31.4 with fanout).
  logic [HW-1:0]    hk_cm12h [NS];
  logic [CW+NS-1:0] fk_cm12h [NS];     // {chwidth, pipes}
  logic [2:0]       zk_cm12h [NS];     // {xfer_size, xfer_signed}
  logic [NL*LB-1:0] lk_cm12h [NS];
  logic [NS-1:0]    f4k_cm12h;         // k's memop spans all four slots
  logic [NS-1:0]    f2k_cm12h [NS];    // [k][a]: two, from slot a
  logic [NS-1:0]    ndk_cm12h [NS*NS]; // [k*NS + a]: the groups with an active lane
  logic [NE-1:0]    dk_cm12h [NS];     // k's entry, one-hot (miu_hitq's flops)
  always_comb
    for (int k = 0; k < NS; k++)
      for (int e = 0; e < NE; e++) dk_cm12h[k][e] = hd_cm12h[k*NE + e];
  always_comb
    for (int k = 0; k < NS; k++) begin
      logic [NS-1:0] pp;
      logic [NL-1:0] am;
      hk_cm12h[k] = '0;
      fk_cm12h[k] = '0;
      zk_cm12h[k] = '0;
      lk_cm12h[k] = '0;
      for (int e = 0; e < NE; e++) begin
        hk_cm12h[k] = hk_cm12h[k] | ({HW{dk_cm12h[k][e]}} & hi_cm02h[e*HW +: HW]);
        fk_cm12h[k] = fk_cm12h[k] | ({(CW+NS){dk_cm12h[k][e]}} & a1_cm02h[e*AW + MOP - CW - NS +: CW + NS]);
        zk_cm12h[k] = zk_cm12h[k] | ({3{dk_cm12h[k][e]}} & a1_cm02h[e*AW +: 3]);
        lk_cm12h[k] = lk_cm12h[k] | ({(NL*LB){dk_cm12h[k][e]}} & lm_cm07h[e*NL*LB +: NL*LB]);
      end
      // A pass's: its record's copy (hd is 0 for it, hr 0 for a first pass).
      for (int r = 0; r < NR; r++) begin
        logic [CP-1:0] c;
        c = {CP{hr_cm12h[k*NR + r]}} & cp_cm07h[r*CP +: CP];
        hk_cm12h[k] = hk_cm12h[k] | c[CP-1 -: HW];
        fk_cm12h[k] = fk_cm12h[k] | c[NL*LB + 3 +: CW + NS];
        zk_cm12h[k] = zk_cm12h[k] | c[NL*LB +: 3];
        lk_cm12h[k] = lk_cm12h[k] | c[NL*LB-1:0];
      end
      // Footprint F from pipes (1, 2 or 4 bits set); group g of 32/F lanes
      // on slot a + g. A group with an active lane needs its lookup and a
      // response.
      pp = fk_cm12h[k][NS-1:0];
      am = hk_cm12h[k][NL-1:0];
      f4k_cm12h[k] = &pp;
      for (int a = 0; a < NS; a++) begin
        logic [NS-1:0] need;
        f2k_cm12h[k][a] = !f4k_cm12h[k] && pp[a] && (a % 2 == 0) && pp[(a + 1) % NS];
        need = '0;
        if (f4k_cm12h[k]) begin
          for (int g = 0; g < 4; g++) need[g] = |am[g*8 +: 8];
        end else if (f2k_cm12h[k][a]) begin
          need[a]            = |am[15:0];
          need[(a + 1) % NS] = |am[31:16];
        end else begin
          need[a] = |am;
        end
        ndk_cm12h[k*NS + a] = need;
      end
    end
  logic [HW-1:0]    ha_cm12h [NS];
  logic [CW+NS-1:0] fr_cm12h [NS];
  logic [2:0]       zr_cm12h [NS];
  logic [NL*LB-1:0] lr_cm12h [NS];
  logic [EW-1:0]    er_cm12h [NS];
  logic [NS-1:0]    f4_cm12h, f2_cm12h;
  logic [NS-1:0]    nd_cm12h [NS];
  always_comb
    for (int a = 0; a < NS; a++) begin
      ha_cm12h[a] = '0;
      fr_cm12h[a] = '0;
      zr_cm12h[a] = '0;
      lr_cm12h[a] = '0;
      er_cm12h[a] = '0;
      f4_cm12h[a] = 1'b0;
      f2_cm12h[a] = 1'b0;
      nd_cm12h[a] = '0;
      for (int k = 0; k < NS; k++) begin
        logic s, sl;
        s  = m_cm12h[a][k] || f_cm12h[a][k];
        sl = m_cm12h[a][k] || fl_cm12h[a][k];
        ha_cm12h[a] = ha_cm12h[a] | ({HW{s}} & hk_cm12h[k]);
        fr_cm12h[a] = fr_cm12h[a] | ({(CW+NS){s}} & fk_cm12h[k]);
        zr_cm12h[a] = zr_cm12h[a] | ({3{s}} & zk_cm12h[k]);
        lr_cm12h[a] = lr_cm12h[a] | ({(NL*LB){sl}} & lk_cm12h[k]);
        er_cm12h[a] = er_cm12h[a] | ({EW{s}} & he_cm12h[k*EW +: EW]);
        f4_cm12h[a] = f4_cm12h[a] | (m_cm12h[a][k] && f4k_cm12h[k]);
        f2_cm12h[a] = f2_cm12h[a] | (m_cm12h[a][k] && f2k_cm12h[k][a]);
        nd_cm12h[a] = nd_cm12h[a] | ({NS{m_cm12h[a][k]}} & ndk_cm12h[k*NS + a]);
      end
    end

  // ---- 12: the data valid and the lanes' line selects --------------------
  logic [NS-1:0]       dv_d_cm12h;
  logic [NS-1:0]       ps_d_cm12h;
  logic [NL-1:0]       am_d_cm12h [NS];
  logic [NL*SB-1:0]    ls_cm12h [NS];
  always_comb
    for (int a = 0; a < NS; a++) begin
      ps_d_cm12h[a] = |w_cm12h[a];
      dv_d_cm12h[a] = ((|m_cm12h[a]) && ((nd_cm12h[a] & ~(m_cm12h[a] & rq_q_cm12h)) == '0)) || ps_d_cm12h[a];
      // A pass's lanes: the masks of its memop's passes, each lane on the
      // lookup slot whose pass holds it.
      am_d_cm12h[a] = ha_cm12h[a][NL-1:0];
      if (ps_d_cm12h[a]) begin
        am_d_cm12h[a] = '0;
        for (int k = 0; k < NS; k++)
          am_d_cm12h[a] = am_d_cm12h[a] | ({NL{w_cm12h[a][k]}} & pm_cm12h[k*NL +: NL]);
      end
      for (int l = 0; l < NL; l++) begin
        logic [SB-1:0] pk;
        pk = '0;
        for (int k = 0; k < NS; k++)
          pk = pk | ({SB{w_cm12h[a][k] && pm_cm12h[k*NL + l]}} & SB'(k));
        ls_cm12h[a][l*SB +: SB] = ps_d_cm12h[a] ? pk : f4_cm12h[a] ? SB'(l / 8) :
                                  f2_cm12h[a] ? SB'(a + l / 16) : SB'(a);
      end
    end

  // ---- 13: the flops ------------------------------------------------------
  // The payload a slot, open when a response lands on a lookup slot its
  // memop may own; the valid while it is set or was.
  // rr (MA 708), under dv's gate: set only with dv, so dv's own term
  // clears it.
  logic [NS-1:0] dv_q_cm13h;
  (* keep *) logic [NS-1:0] rr_q_cm13h;
  logic dv_en_cm12h;
  assign dv_en_cm12h = (|rq_q_cm12h) || (|dv_q_cm13h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (dv_en_cm12h) begin
      if (rst_r01h) begin
        dv_q_cm13h <= '0;
        rr_q_cm13h <= '0;
      end else begin
        dv_q_cm13h <= dv_d_cm12h;
        rr_q_cm13h <= dv_d_cm12h & ~ps_d_cm12h;
      end
    end
  end
  assign dv_cm13h = dv_q_cm13h;
  assign rr_cm13h = rr_q_cm13h;

  // A pass on any lookup slot may send on slot a, so the payload opens on
  // any response.
  for (genvar a = 0; a < NS; a = a + 1) begin : g_sl
    logic py_en_cm12h;
    assign py_en_cm12h = pe_q_cm12h[a];
    logic [NL-1:0]    am_q_cm13h;
    logic [GW-1:0]    pd_q_cm13h;
    logic [OW-1:0]    pp_q_cm13h;
    logic [CW-1:0]    dw_q_cm13h;
    logic [2:0]       xz_q_cm13h;
    logic [PW-1:0]    pr_q_cm13h;
    logic [TW-1:0]    rt_q_cm13h;
    logic [DW-1:0]    dr_q_cm13h;
    logic [IW-1:0]    ri_q_cm13h;
    logic [EW-1:0]    me_q_cm13h;
    logic [NL*XW-1:0] xs_q_cm13h;
    logic             ps_q_cm13h;
    logic [RTW-1:0]   pt_q_cm13h;
    always_ff @(posedge miu_core_clk) begin
      if (py_en_cm12h) begin
        {rt_q_cm13h, dr_q_cm13h, ri_q_cm13h, pd_q_cm13h, pp_q_cm13h, pr_q_cm13h} <= ha_cm12h[a][HW-1:NL];
        am_q_cm13h <= am_d_cm12h[a];
        ps_q_cm13h <= ps_d_cm12h[a];
        pt_q_cm13h <= ft_cm12h[a];
        dw_q_cm13h <= fr_cm12h[a][CW+NS-1 -: CW];
        xz_q_cm13h <= zr_cm12h[a];
        me_q_cm13h <= er_cm12h[a];
        for (int l = 0; l < NL; l++)
          xs_q_cm13h[l*XW +: XW] <= {ls_cm12h[a][l*SB +: SB], lr_cm12h[a][l*LB +: LB]};
      end
    end
    assign am_cm13h[a*NL +: NL]    = am_q_cm13h;
    assign pd_cm13h[a*GW +: GW]    = pd_q_cm13h;
    assign pp_cm13h[a*OW +: OW]    = pp_q_cm13h;
    assign dw_cm13h[a*CW +: CW]    = dw_q_cm13h;
    assign xz_cm13h[a*3 +: 3]      = xz_q_cm13h;
    assign pr_cm13h[a*PW +: PW]    = pr_q_cm13h;
    assign rt_cm13h[a*TW +: TW]    = rt_q_cm13h;
    assign dr_cm13h[a*DW +: DW]    = dr_q_cm13h;
    assign ri_cm13h[a*IW +: IW]    = ri_q_cm13h;
    assign me_cm13h[a*EW +: EW]    = me_q_cm13h;
    assign xs_cm13h[a*NL*XW +: NL*XW] = xs_q_cm13h;
    assign ps_cm13h[a]             = ps_q_cm13h;
    assign pt_cm13h[a*RTW +: RTW]  = pt_q_cm13h;
  end

  // ---- 13: the passes that yielded, per lookup slot ------------------------
  // The valids a small group; each lookup slot's tag its own gate, open
  // when its response lands (only then can its pass yield).
  logic [NS-1:0]     yv_q_cm13h;
  logic [NS*RTW-1:0] yt_q_cm13h;
  logic y_en_cm12h;
  assign y_en_cm12h = (|rq_q_cm12h) || (|yv_q_cm13h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (y_en_cm12h) begin
      if (rst_r01h) yv_q_cm13h <= '0;
      else          yv_q_cm13h <= y_d_cm12h;
    end
  end
  for (genvar k = 0; k < NS; k = k + 1) begin : g_yt
    logic yt_en_cm12h;
    assign yt_en_cm12h = rq_q_cm12h[k];
    always_ff @(posedge miu_core_clk) begin
      if (yt_en_cm12h) yt_q_cm13h[k*RTW +: RTW] <= ht_cm12h[k*RTW +: RTW];
    end
  end
  assign yv_cm13h = yv_q_cm13h;
  assign yt_cm13h = yt_q_cm13h;

  // ---- Checks --------------------------------------------------------------
  // A lookup slot names at most one address slot's memop, and a memop's
  // lookups name one entry.
  logic [NS-1:0] two_ent_cm12h;
  always_comb
    for (int a = 0; a < NS; a++) begin
      two_ent_cm12h[a] = 1'b0;
      for (int k = 0; k < NS; k++)
        for (int j = 0; j < NS; j++)
          two_ent_cm12h[a] |= (m_cm12h[a][k] || f_cm12h[a][k]) && (m_cm12h[a][j] || f_cm12h[a][j]) &&
                              he_cm12h[k*EW +: EW] != he_cm12h[j*EW +: EW];
    end
  `CCV_ASSERT(one_entry, two_ent_cm12h == '0)
  // RA-28 (a): A1 keeps a pass off a cycle whose first passes overlap it, so
  // no data slot holds both a first pass and a pass.
  logic [NS-1:0] both_cm12h;
  always_comb
    for (int a = 0; a < NS; a++) both_cm12h[a] = (|m_cm12h[a]) && (|q_cm12h[a]);
  `CCV_ASSERT(pass_beside_hit, both_cm12h == '0)
  // MA 620 (shape A): a record's passes merged into one write own disjoint
  // lanes (a lane sits on one line, so on one pass); masks that overlap on
  // one data slot are a CHECK, as the model's (bench control overlap).
  logic [NS-1:0] ovl_cm12h;
  always_comb
    for (int a = 0; a < NS; a++) begin
      ovl_cm12h[a] = 1'b0;
      for (int k = 0; k < NS; k++)
        for (int j = k + 1; j < NS; j++)
          ovl_cm12h[a] |= w_cm12h[a][k] && w_cm12h[a][j] && (|(pm_cm12h[k*NL +: NL] & pm_cm12h[j*NL +: NL]));
    end
  `CCV_ASSERT(merge_disjoint, ovl_cm12h == '0)
  // MI-187: no pass reads an MQ entry (its entry may be freed and reused
  // under it, MA-54); it reads only its record's copy. hd names no entry for
  // a pass, and hr names one record, and only for a pass.
  logic [NS-1:0] pass_ent_cm12h, rec_sel_cm12h;
  always_comb
    for (int k = 0; k < NS; k++) begin
      pass_ent_cm12h[k] = hv_cm12h[k] && hp_cm12h[k] && (|hd_cm12h[k*NE +: NE]);
      rec_sel_cm12h[k]  = hv_cm12h[k] && (hp_cm12h[k] ? !$onehot(hr_cm12h[k*NR +: NR]) : |hr_cm12h[k*NR +: NR]);
    end
  `CCV_ASSERT(mq_pass_no_entry, pass_ent_cm12h == '0)
  `CCV_ASSERT(pass_one_record, rec_sel_cm12h == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
