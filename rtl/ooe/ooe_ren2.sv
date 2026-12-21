//===-- ooe_ren2.sv - OOE Rename 2: the ROB's fill register --------------===//
//
// Spec: OA 622 (top piece (d)), OI-332; the fill's fields are the model's
// RobLog::Alloc (sim/ooe/ooe_core.cpp, the rename's commit) as
// test/ooe/rob_tb.cpp's driveFills drives ooe_rob_w.
//
// A child of ooe_rename, a stage behind its frame (this cq01h is rename's
// cq02h): rename's lanes in the take's cycle, registered here (stage 1, its
// own copy of what rename's Rename 1 register holds of them, and the go's
// lane picks), then the fill register (stage 2) the next cycle, with the
// lanes' names, which rename binds from its Rename 1 register (ooe_ren1n):
// the new GPR and predicate names and the old destinations'. So a lane
// fills its ROB entry two cycles after its take, the ROB's fill lag
// (ooe_rob_w's fl_*).
//
// The fill payload is decq's fill read (OA 624-626, re:OI-336/337), the
// cycle after the take, per slot and position (candidate h * S + s, as
// the go numbers them); stage 2 picks each lane's by the registered lane
// picks. The fall-through and taken targets add on it a cycle on (OA 626):
// stage 2 registers pc, imm and ilen of a cycle with a branch, stage 3
// adds and registers them, so fl_pcn/fl_tgt come a cycle after the other
// fill fields, which ooe_rob_w writes into the branch's record then.
//
// Per lane: fl_v; fl_m, bit s * R + l, the lane's slot decoded (OA 418,
// #52: each ROB instance wires its own slot's bits); its kind (mem, RS
// entries, store), its writes and names, the sections each GPR name holds,
// and a branch's record: checkpoint, prediction, ret, group mask, the
// fall-through pcn = pc + 2 (ilen + 1) and the taken target tgt = pc +
// (2 (ilen + 1) + 2 sext(imm)), one add after the small sum (OA 622), and
// pc[47:32] (pcn and tgt a cycle later). The leads: some fill next cycle,
// and a branch among them.
//
// Enables (CG-5): the lead of the take's cycle, decq's first head per slot
// (a superset of the take: the go's sel), flopped here; then stage 1's
// valid bits, this module's own flops.
//
// The RS payload (top piece (a), OA 642, re:OI-358): stage 2 also forms
// each lane's RS entry (ooe_ent_t, ooe_pl.svh) and its home issue slot,
// as the model's makeIssue forms them (sim/ooe/ooe_core.cpp) less what an
// issue adds, and steers them to the RS ports as rename's request numbers
// them (req_of): RCU port k the k-th lane with an RS entry not a memop or
// with a copy (a masked load's copy-only op, issueCopy's form), MIU port
// k the k-th memop. Registered beside the fill, so pay/home reach ooe_rs
// with rename's request (rename's cq04h). The rob tag is zero: ooe_rs
// writes its own (the ROB entry it keeps, tgx). chwidth is the op's width
// (Core::opWidth, piece (h)): its destination's, else src0's; 0 on a copy. No
// atomic reaches here (OOE's RTL builds none yet; asserted).
//
// The fill payload, per lane, lsb first (FW = 130): pc[47:32] (decq's
// heads keep these 16 too, its PK), pc[31:1], the group mask, imm, ilen,
// pred_taken, ret (sched_attr bit 19), mem_kind (sched_attr [8:7]), and for
// the RS payload (piece (a), OA 642) opcode, pred_neg and imm_kind.
//
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ooe_pl.svh"
`define CCV_CLK ooe_core_clk
`define CCV_RST rst_r01h
module ooe_ren2 #(
  parameter int S  = 4,                  // tier-1 slots
  parameter int R  = 4,                  // rename width: lanes
  parameter int GW = 10,                 // GPR name: row and position
  parameter int GR = 8,                  // its row bits
  parameter int PW = 6,                  // predicate name
  parameter int LC = 2,                  // a checkpoint
  parameter int NS = 4,                  // GPR row sections (0: whole rows)
  parameter int FR = 0,                  // with NS: every register a whole row (full_rows)
  parameter int XL = 24,                 // a lane's class bits and attributes (rename's l_x)
  parameter int WW = 5,                  // a slot's warp id
  parameter int WC = 32,                 // its ctaid
  parameter int WI = 5,                  // its warp_in_cta
  parameter int CID = ccv_prov_pkg::CCV_P_CORE_ID,   // the core's index (the model's core_id)
  localparam int LS  = (S > 1) ? $clog2(S) : 1,
  localparam int NC  = S * R,            // decq's heads, the go's candidates
  localparam int NSB = (NS > 0) ? NS : 1,
  localparam int FW  = 130,              // the fill payload a lane (above)
  localparam int PCW = 48,
  localparam int P   = 2 * R,            // RS ports: R RCU, then R MIU
  localparam int EW  = OOE_PL_EW,        // an RS entry (ooe_ent_t)
  localparam int K   = 9,                // issue slots: S0-S3, P0-P3, R
  localparam int LP  = $clog2(R + 1)     // a count of lanes
) (
  input  logic              ooe_core_clk,
  input  logic              ooe_rst_r00h,
  // Lead: per slot, decq's first head next cycle (the go's sel's D).
  input  logic [S-1:0]      sl_l_cq00h,
  // The lanes, in the take's cycle (ooe_ren1's): valid, slot, writes,
  // destinations, a branch and its checkpoint; the class bits (an RS
  // entry, MIU, a copy, an atomic); the width codes (bits 6-7 the
  // destination's as set, 8-9 the old destination's); the go's lane picks
  // (lane l: bits l * NC +: NC, one-hot or zero).
  input  logic [R-1:0]      v_cq01h,
  input  logic [R*LS-1:0]   slot_cq01h,
  input  logic [R*4-1:0]    dst_cq01h,
  input  logic [R-1:0]      gwe_cq01h,
  input  logic [R*2-1:0]    pdst_cq01h,
  input  logic [R-1:0]      pwe_cq01h,
  input  logic [R-1:0]      br_cq01h,
  input  logic [R*LC-1:0]   ckpt_cq01h,
  input  logic [R*XL-1:0]   x_cq01h,
  input  logic [R*10-1:0]   w_cq01h,
  input  logic [R-1:0]      ws_cq01h,        // a width commit (a chwidth or a sibling; c_wset), piece (h)
  input  logic [R*NC-1:0]   lc_cq01h,
  // The names, a cycle later, bound from rename's Rename 1 register; and
  // decq's fill read, per candidate.
  input  logic [NC*FW-1:0]  fill_cq02h,
  input  logic [R*GW-1:0]   gname_cq02h,
  input  logic [R*GW-1:0]   gold_cq02h,
  input  logic [R*PW-1:0]   pname_cq02h,
  input  logic [R*PW-1:0]   pold_cq02h,
  // The RS payload's operands (piece (a)): each lane's source names
  // (src0..2) and its predicate reads (the guard, pred logic's q0 and q1),
  // as rename binds them beside the names above; and each slot's warp, a
  // level while the slot holds it (ooe_slot's, set at its allocation, long
  // before any of its uops reaches rename).
  input  logic [R*3*GW-1:0] src_cq02h,
  input  logic [R*3*PW-1:0] prd_cq02h,
  input  logic [S*WW-1:0]   swarp_cq02h,
  input  logic [S*WC-1:0]   sctaid_cq02h,
  input  logic [S*WI-1:0]   swic_cq02h,
  // The home slot by port, to ooe_rs with rename's request, and the RS
  // payload a cycle later (OA-643 (A)).
  output logic [P*EW-1:0]   pay_cq04h,
  output logic [P*K-1:0]    home_cq03h,
  // The fill, to each slot's ooe_rob_w, and its leads.
  output logic              fl_l_cq02h,
  output logic              fl_brl_cq02h,
  output logic [R-1:0]      fl_v_cq03h,
  output logic [S*R-1:0]    fl_m_cq03h,
  output logic [R-1:0]      fl_mem_cq03h,
  output logic [R*2-1:0]    fl_rs_cq03h,
  output logic [R-1:0]      fl_gwe_cq03h,
  output logic [R*4-1:0]    fl_dst_cq03h,
  output logic [R*GW-1:0]   fl_gname_cq03h,
  output logic [R*GW-1:0]   fl_gold_cq03h,
  output logic [R*NSB-1:0]  fl_gsec_cq03h,
  output logic [R-1:0]      fl_pwe_cq03h,
  output logic [R*2-1:0]    fl_pdst_cq03h,
  output logic [R*PW-1:0]   fl_pname_cq03h,
  output logic [R*PW-1:0]   fl_pold_cq03h,
  output logic [R-1:0]      fl_pfree_cq03h,
  output logic [R-1:0]      fl_br_cq03h,
  output logic [R*LC-1:0]   fl_ckpt_cq03h,
  output logic [R-1:0]      fl_ptaken_cq03h,
  output logic [R-1:0]      fl_ret_cq03h,
  output logic [R*32-1:0]   fl_gmask_cq03h,
  output logic [R*PCW-1:0]  fl_pcn_cq04h,
  output logic [R*PCW-1:0]  fl_tgt_cq04h,
  output logic [R*16-1:0]   fl_pchi_cq03h,
  output logic [R*NSB-1:0]  fl_gnsec_cq03h,
  output logic [R-1:0]      fl_palloc_cq03h,
  output logic [R-1:0]      fl_store_cq03h,
  output logic [R-1:0]      fl_wc_cq03h,     // piece (h): the entry commits its width at retire
  output logic [R*2-1:0]    fl_wv_cq03h      // that width (the destination's as set)
`ifdef CCV_CHECK_RENAME
  // A check-build control (test/ooe/rename_tb.cpp's port-steer): the MIU
  // class's first two ports swap payloads, which the bench must catch.
  ,
  input  logic              ctl_pst_cq03h
`endif
);

  logic rst_r01h;
  always_ff @(posedge ooe_core_clk) rst_r01h <= ooe_rst_r00h;

  // -- Stage 1: the lanes ------------------------------------------------------
  logic [S-1:0] sl_q_cq01h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) sl_q_cq01h <= '0;
    else          sl_q_cq01h <= sl_l_cq00h;
  end
  // The valid bits for stage 2, and their ORs registered apart (* keep *)
  // for the leads out.
  (* keep *) logic [R-1:0] v1_cq02h;
  (* keep *) logic         lo1_cq02h;            // some lane valid, for the fill lead (NGD-2: from a flop)
  (* keep *) logic         bro1_cq02h;           // some lane a branch, for the branch lead
  (* keep *) logic         bra1_cq02h;           // its copy, stage 3's enable
  logic [R*LS-1:0]   slot1_cq02h;
  logic [R*4-1:0]    dst1_cq02h;
  logic [R-1:0]      gwe1_cq02h, pwe1_cq02h, br1_cq02h;
  logic [R*2-1:0]    pdst1_cq02h;
  logic [R*LC-1:0]   ckpt1_cq02h;
  logic [R*XL-1:0]   x1_cq02h;
  logic [R*10-1:0]   w1_cq02h;
  logic [R-1:0]      ws1_cq02h;
  logic [R*NC-1:0]   lc1_cq02h;
  logic s1_en_cq01h, v1_en_cq01h;
  assign s1_en_cq01h = sl_q_cq01h != '0;
  assign v1_en_cq01h = s1_en_cq01h || v1_cq02h != '0;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      v1_cq02h   <= '0;
      lo1_cq02h  <= 1'b0;
      bro1_cq02h <= 1'b0;
      bra1_cq02h <= 1'b0;
    end else if (v1_en_cq01h) begin
      v1_cq02h   <= v_cq01h;
      lo1_cq02h  <= v_cq01h != '0;
      bro1_cq02h <= (v_cq01h & br_cq01h) != '0;
      bra1_cq02h <= (v_cq01h & br_cq01h) != '0;
    end
  end
  always_ff @(posedge ooe_core_clk)
    if (s1_en_cq01h) begin
      slot1_cq02h <= slot_cq01h;
      dst1_cq02h  <= dst_cq01h;
      gwe1_cq02h  <= gwe_cq01h;
      pwe1_cq02h  <= pwe_cq01h;
      br1_cq02h   <= br_cq01h;
      pdst1_cq02h <= pdst_cq01h;
      ckpt1_cq02h <= ckpt_cq01h;
      x1_cq02h    <= x_cq01h;
      w1_cq02h    <= w_cq01h;
      ws1_cq02h   <= ws_cq01h;
      lc1_cq02h   <= lc_cq01h;
    end

  // The leads: some fill next cycle, a branch among them.
  assign fl_l_cq02h   = lo1_cq02h;
  assign fl_brl_cq02h = bro1_cq02h;

  // -- Stage 2: the fill register ---------------------------------------------
  // Each lane's fill payload: decq's read of its candidate, picked by the
  // registered lane pick (AND-OR: one-hot or zero).
  logic [R*FW-1:0] f_cq02h;
  always_comb
    for (int l = 0; l < R; l++) begin
      f_cq02h[l * FW +: FW] = '0;
      for (int c = 0; c < NC; c++)
        f_cq02h[l * FW +: FW] = f_cq02h[l * FW +: FW] | ({FW{lc1_cq02h[l * NC + c]}} & fill_cq02h[c * FW +: FW]);
    end
  // The imm kind, one-hot, decoded from each candidate before the lane
  // pick and picked with it. The imm itself is chosen at stage 3, from the
  // registered fill imm, the call's pc (the targets' register) and the
  // lane's registered terms: chosen here, the kind's selects reached every
  // imm bit from the pick's depth (NGD-3, the fill's 13.4).
  logic [R*8-1:0] ikl_cq02h;
  always_comb
    for (int l = 0; l < R; l++) begin
      ikl_cq02h[l * 8 +: 8] = '0;
      for (int c = 0; c < NC; c++)
        ikl_cq02h[l * 8 +: 8] = ikl_cq02h[l * 8 +: 8]
                              | ({8{lc1_cq02h[l * NC + c]}} & (8'd1 << fill_cq02h[c * FW + 127 +: 3]));
    end
  // A name's sections (the model's sectionsOf): none for the zero register
  // (its row all ones), every one for a whole row, else its width's at its
  // position (a 16-bit half, an 8- or 4-bit section).
  function automatic logic [NSB-1:0] secs(input logic [GW-1:0] n, input logic [1:0] w);
    logic [NSB-1:0] m;
    if (n[GW-1 -: GR] == '1) m = '0;
    else if (NS == 0 || w == 2'd0) m = '1;
    else if (w == 2'd1) m = NSB'(2'b11) << (n[1:0] & 2'b10);
    else m = NSB'(1) << n[1:0];
    secs = m;
  endfunction

  logic [R*NSB-1:0] gsec_cq02h, gnsec_cq02h;
  logic [R*2-1:0]   rs_cq02h;
  logic [R-1:0]     store_cq02h, pfree_cq02h;
  always_comb
    for (int l = 0; l < R; l++) begin
      logic [1:0]     wn;
      // The new name's width: a whole row under full_rows or for an atomic
      // (as rename allocates it), else the destination's as set.
      wn = (FR != 0 || x1_cq02h[l * XL + 3]) ? 2'd0 : w1_cq02h[l * 10 + 6 +: 2];
      gsec_cq02h[l * NSB +: NSB]  = secs(gold_cq02h[l * GW +: GW], FR != 0 ? 2'd0 : w1_cq02h[l * 10 + 8 +: 2]);
      gnsec_cq02h[l * NSB +: NSB] = secs(gname_cq02h[l * GW +: GW], wn);
      // RS entries: the main one, a copy, an atomic's A2 and A3.
      rs_cq02h[l * 2 +: 2] = !x1_cq02h[l * XL] ? 2'd0 :
                             2'(2'd1 + 2'(x1_cq02h[l * XL + 2]) + (x1_cq02h[l * XL + 3] ? 2'd2 : 2'd0));
      store_cq02h[l] = x1_cq02h[l * XL + 1] && f_cq02h[l * FW + 115 +: 2] == 2'd1;
      pfree_cq02h[l] = pwe1_cq02h[l] && pold_cq02h[l * PW +: PW] != '1;
    end

  logic s2_en_cq02h, fv_en_cq02h;
  assign s2_en_cq02h = v1_cq02h != '0;
  assign fv_en_cq02h = s2_en_cq02h || fl_v_cq03h != '0;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      fl_v_cq03h <= '0;
      fl_m_cq03h <= '0;
    end else if (fv_en_cq02h) begin
      fl_v_cq03h <= v1_cq02h;
      for (int s = 0; s < S; s++)
        for (int l = 0; l < R; l++)
          fl_m_cq03h[s * R + l] <= v1_cq02h[l] && slot1_cq02h[l * LS +: LS] == LS'(s);
    end
  end
  // fl_mem, fl_palloc, fl_gmask and fl_pold leave from registers of their own
  // (* keep *): the payload's (e_m, e_r) hold the same bits, and synthesis would merge them
  // into registers that start deeper paths than the outputs' budgets (NGD-7).
  (* keep *) logic [R-1:0] mo_cq03h, pao_cq03h;
  assign fl_mem_cq03h    = mo_cq03h;
  assign fl_palloc_cq03h = pao_cq03h;
  (* keep *) logic [R*32-1:0] gmo_cq03h;
  assign fl_gmask_cq03h  = gmo_cq03h;
  // fl_pold too: e_m holds the same bits since stage 3 clears them (NGD-7).
  (* keep *) logic [R*PW-1:0] poo_cq03h;
  assign fl_pold_cq03h   = poo_cq03h;
  always_ff @(posedge ooe_core_clk)
    if (s2_en_cq02h) begin
      for (int l = 0; l < R; l++) begin
        mo_cq03h[l]                   <= x1_cq02h[l * XL + 1];
        fl_ptaken_cq03h[l]            <= f_cq02h[l * FW + 113];
        fl_ret_cq03h[l]               <= f_cq02h[l * FW + 114];
        gmo_cq03h[l * 32 +: 32]       <= f_cq02h[l * FW + 47 +: 32];
        fl_pchi_cq03h[l * 16 +: 16]   <= f_cq02h[l * FW +: 16];
      end
      fl_rs_cq03h     <= rs_cq02h;
      fl_gwe_cq03h    <= gwe1_cq02h;
      fl_dst_cq03h    <= dst1_cq02h;
      fl_gname_cq03h  <= gname_cq02h;
      fl_gold_cq03h   <= gold_cq02h;
      fl_gsec_cq03h   <= gsec_cq02h;
      fl_pwe_cq03h    <= pwe1_cq02h;
      fl_pdst_cq03h   <= pdst1_cq02h;
      fl_pname_cq03h  <= pname_cq02h;
      poo_cq03h       <= pold_cq02h;
      fl_pfree_cq03h  <= pfree_cq02h;
      fl_br_cq03h     <= br1_cq02h;
      fl_ckpt_cq03h   <= ckpt1_cq02h;
      fl_gnsec_cq03h  <= gnsec_cq02h;
      pao_cq03h       <= pwe1_cq02h;
      fl_store_cq03h  <= store_cq02h;
      fl_wc_cq03h     <= ws1_cq02h;
      for (int l = 0; l < R; l++) fl_wv_cq03h[l * 2 +: 2] <= w1_cq02h[l * 10 + 6 +: 2];
    end

  // -- Stage 2: the RS payload (piece (a), OA 642) -----------------------------
  // CCV_FOOT_MIN by bypass group (the model's foot_min): integer, FP,
  // address, SFU, collective, predicate; 6 and 7 spare, the integer's.
  function automatic int fmin(input logic [2:0] g);
    case (g)
      3'd1:    fmin = ccv_prov_pkg::CCV_P_FOOT_MIN_FP;
      3'd2:    fmin = ccv_prov_pkg::CCV_P_FOOT_MIN_ADDR;
      3'd3:    fmin = ccv_prov_pkg::CCV_P_FOOT_MIN_SFU;
      3'd4:    fmin = ccv_prov_pkg::CCV_P_FOOT_MIN_COLLECTIVE;
      3'd5:    fmin = ccv_prov_pkg::CCV_P_FOOT_MIN_PRED;
      default: fmin = ccv_prov_pkg::CCV_P_FOOT_MIN_INT;
    endcase
  endfunction
  // The lowest set bit of a footprint, one-hot.
  function automatic logic [3:0] low1(input logic [3:0] m);
    low1 = m & (~m + 4'd1);
  endfunction
  localparam logic [GW-1:0] GZ = {{GR{1'b1}}, {(GW - GR){1'b0}}};   // the zero register's name
  localparam logic [PW-1:0] PZ = '1;                                 // the zero predicate
  localparam int            WS = GW - GR;                            // a name's position
  localparam logic [OOE_PL_WOP-1:0] OPC = OOE_PL_WOP'(ccv_prelim_pkg::CCV_OP_PRF_COPY);
  localparam logic [OOE_PL_WIM-1:0] PRV = OOE_PL_WIM'(3 * ccv_prov_pkg::CCV_LANE_CONTEXTS);

  // Each lane's main entry (e_m) and, a masked load, its copy (e_c), with
  // their home slots; the RCU port's candidate is the copy for a memop.
  logic [R*EW-1:0] e_r_cq02h, e_m_cq02h;
  logic [R*K-1:0]  h_r_cq02h, h_m_cq02h;
  logic [R-1:0]    rq_r_cq02h, rq_m_cq02h, atom_cq02h;
  logic [R*4-1:0]  fc_cq02h;                     // each lane's copy footprint
  logic [R-1:0]    mem_cq02h, grd_cq02h;         // a memop; guarded
  logic [R-1:0]    lk_cq02h;                     // imm is a call's link: pc, its add at stage 3
  logic [R*2-1:0]  ln_cq02h;                     // the link's ilen
  // The imm's lane part's terms, for stage 3 (lt): its kinds 1 to 5 (none
  // for a memop), the renamed selector sources, the slot's ids.
  logic [R*7-1:0]  lik_cq02h;               // kinds 1 to 5 (lane), 0 or 7 (DEC's), 1 (its selector bits)
  logic [R*2*PW-1:0] lq_cq02h;
  logic [R*WI-1:0] lwi_cq02h;
  logic [R*WC-1:0] lct_cq02h;
  logic [R*WW-1:0] lwa_cq02h;
  always_comb
    for (int l = 0; l < R; l++) begin
      logic [XL-1:0] xl;
      logic [9:0]    wl;
      logic [FW-1:0] fv;
      logic          mem, cp, rcu, guard, merge, mrg, gwe, pwe;
      logic [2:0]    reads, bg;
      logic [7:0]    ik;
      logic [GW-1:0] gn, go, s0, s1, s2, pdst, pold;
      logic [PW-1:0] pg, q0, q1, ppdst, ppold;
      logic [1:0]    wd, wo, w0, w1, w2, wn, dstw;
      logic [LS-1:0] sl;
      logic [31:0]   iv;
      logic [3:0]    m, d, rd, c, fpm, fpc;
      logic          rres, px;
      logic [K-1:0]  hm, hc;
      int            fm;
      xl    = x1_cq02h[l * XL +: XL];
      wl    = w1_cq02h[l * 10 +: 10];
      fv    = f_cq02h[l * FW +: FW];
      mem   = xl[1];
      cp    = xl[2];
      guard = xl[4];
      rcu   = xl[5];
      reads = xl[9:7];
      // r.merge: a GPR merge, a predicate one, or a masked load's (its copy).
      merge = xl[10] || xl[13] || cp;
      // The issue's merge_en (V-05): masked or guarded, whatever it writes.
      mrg   = guard || fv[47 +: 32] != '1;
      bg    = xl[22:20];
      gwe   = gwe1_cq02h[l];
      pwe   = pwe1_cq02h[l];
      gn    = gname_cq02h[l * GW +: GW];
      go    = gold_cq02h[l * GW +: GW];
      s0    = src_cq02h[(l * 3 + 0) * GW +: GW];
      s1    = src_cq02h[(l * 3 + 1) * GW +: GW];
      s2    = src_cq02h[(l * 3 + 2) * GW +: GW];
      pg    = prd_cq02h[(l * 3 + 0) * PW +: PW];
      q0    = prd_cq02h[(l * 3 + 1) * PW +: PW];
      q1    = prd_cq02h[(l * 3 + 2) * PW +: PW];
      w0    = wl[1:0];
      w1    = wl[3:2];
      w2    = wl[5:4];
      wd    = wl[7:6];
      wo    = wl[9:8];
      wn    = (FR != 0 || xl[3]) ? 2'd0 : wd;
      dstw  = gwe ? wd : 2'd0;
      pdst  = gwe ? gn : GZ;
      pold  = !gwe ? GZ : merge ? go : '0;
      ppdst = pwe ? pname_cq02h[l * PW +: PW] : '0;
      // Unmasked here; stage 3 clears it where merge_en is 0 (NGD-3:
      // the group mask's all-ones compare, through mrg, was the fill's
      // deepest path at stage 2).
      ppold = pold_cq02h[l * PW +: PW];
      sl    = slot1_cq02h[l * LS +: LS];
      ik    = ikl_cq02h[l * 8 +: 8];
      // imm: the identity selectors (A-25, O-64, O-83), a call's link
      // (RA-18), predicate logic's renamed sources with their negates
      // (TI-1), else DEC's; none for a memop.
      // Here the fill's imm as it stands; stage 3 chooses (above).
      iv = fv[79 +: 32];
      lik_cq02h[l * 7 +: 7] = {ik[1], ik[0] | ik[7], mem ? 5'd0 : ik[5:1]};
      lq_cq02h[l * 2 * PW +: 2 * PW] = {q1, q0};
      lwi_cq02h[l * WI +: WI] = swic_cq02h[sl * WI +: WI];
      lct_cq02h[l * WC +: WC] = sctaid_cq02h[sl * WC +: WC];
      lwa_cq02h[l * WW +: WW] = swarp_cq02h[sl * WW +: WW];
      // The footprint (the model's resOf): a memop's its data, base and
      // index registers' sections (V-63; RA 266, OA 722), every pipe for
      // none (the zero register adds none); an RCU op's none (R);
      // else its operands' sections, widened to its group's minimum; a
      // copy's its new and old names'. Whole rows: every section.
      fm  = fmin(bg);
      rres = rcu || (NS != 0 && fm == 0);
      m   = 4'(gwe ? secs(gn, wn) : '0)
          | 4'(reads[0] ? secs(s0, w0) : '0) | 4'(reads[1] ? secs(s1, w1) : '0) | 4'(reads[2] ? secs(s2, w2) : '0)
          | 4'((merge && gwe) ? secs(go, wo) : '0);
      if (m == '0) m = 4'd1;
      if (fm >= 4) m = 4'hF;
      else if (fm == 2) m = m | {m[2], m[3], m[0], m[1]};
      rd  = 4'(reads[0] ? secs(s0, w0) : '0) | 4'(reads[1] ? secs(s1, w1) : '0) | 4'(reads[2] ? secs(s2, w2) : '0);
      d   = 4'(gwe ? secs(gn, wn) : '0) | rd;
      // MA 653 (OA 736): MIU pairs a memop's address on its lowest pipe, so
      // a predicate transfer (no GPR data: ld.pred writes a predicate and
      // no GPR, st.pred reads its predicate as data, pguse without the
      // guard) holds all four pipes and P0 is its own, whatever its base's
      // sections (the model's isPxfer). Early flops alone, beside d's zero.
      px  = mem && ((pwe && !gwe) || (xl[11] && !guard));
      if (d == '0 || px) d = 4'hF;
      c   = 4'(gwe ? secs(gn, wn) : '0) | 4'(secs(go, wo));
      if (c == '0) c = 4'd1;
      if (NS == 0) begin
        m = 4'hF;
        d = 4'hF;
        c = 4'hF;
      end
      fpm = mem ? d : rres ? 4'd0 : m;
      fpc = c;
      hm  = mem ? {1'b0, low1(d), 4'd0} : rres ? K'(1) << 8 : {5'd0, low1(m)};
      hc  = {5'd0, low1(c)};
      // The entry, ooe_ent_t's order (MSB first); the rob tag ooe_rs's.
      e_m_cq02h[l * EW +: EW] = {
          OOE_PL_WT'(0), 2'd0, OOE_PL_WW'(swarp_cq02h[sl * WW +: WW]), fv[47 +: 32], fpm,
          reads, !mem, mrg, xl[11], pg, fv[117 +: 9],
          pdst[GW-1 -: GR], pdst[WS-1:0], dstw, pwe, ppdst, fv[126],
          s0[GW-1 -: GR], s1[GW-1 -: GR], s2[GW-1 -: GR], pold[GW-1 -: GR], pold[WS-1:0],
          s2[WS-1:0], s1[WS-1:0], s0[WS-1:0], ppold, mrg, bg, w2, w1, w0,
          OOE_PL_WCW'(0),  // chwidth: stage 3 sets it (e_mm)
          mem ? 32'd0 : iv};
      // The copy-only op (issueCopy): row 1, CCV_OP_PRF_COPY, its own
      // footprint, imm sent and zero, and unguarded, the zero predicate
      // negated.
      e_r_cq02h[l * EW +: EW] = {
          OOE_PL_WT'(0), 2'd1, OOE_PL_WW'(swarp_cq02h[sl * WW +: WW]), fv[47 +: 32], fpc,
          reads, 1'b1, mrg, xl[11], guard ? pg : PZ, OPC,
          pdst[GW-1 -: GR], pdst[WS-1:0], dstw, pwe, ppdst, guard ? fv[126] : 1'b1,
          s0[GW-1 -: GR], s1[GW-1 -: GR], s2[GW-1 -: GR], pold[GW-1 -: GR], pold[WS-1:0],
          s2[WS-1:0], s1[WS-1:0], s0[WS-1:0], ppold, mrg, bg, w2, w1, w0,
          OOE_PL_WCW'(0),  // the copy's chwidth is 0 (Core::allocIssue)
          32'd0};
      if (!mem) e_r_cq02h[l * EW +: EW] = e_m_cq02h[l * EW +: EW];
      begin
        ooe_ent_t er;
        er = e_r_cq02h[l * EW +: EW];
        if (!er.merge_en) er.phys_pred_old_dst = '0;
        e_r_cq02h[l * EW +: EW] = er;
      end
      fc_cq02h[l * 4 +: 4] = fpc;
      mem_cq02h[l] = mem;
      lk_cq02h[l] = ik[6] && !mem;
      ln_cq02h[l * 2 +: 2] = fv[111 +: 2];
      grd_cq02h[l] = guard;
      h_m_cq02h[l * K +: K] = hm;
      h_r_cq02h[l * K +: K] = mem ? hc : hm;
      // The requests, as rename's req_of: an RS entry, and on the RCU side
      // not a memop or with its copy.
      rq_r_cq02h[l] = v1_cq02h[l] && xl[0] && (!mem || cp);
      rq_m_cq02h[l] = v1_cq02h[l] && xl[0] && mem;
      atom_cq02h[l] = v1_cq02h[l] && xl[0] && xl[3];
    end
  // Each port's lane: port k of a class takes that class's k-th lane. The
  // home steers now, with the request; the payload a cycle later (OA-643
  // (A)): each lane's main entry is registered with its copy's few own
  // fields, the copy rebuilt from them, then steered to its port.
  logic [P*K-1:0]  home_cq02h;
  always_comb begin
    logic [LP-1:0] nr, nm;
    home_cq02h = '0;
    nr = 0;
    nm = 0;
    for (int l = 0; l < R; l++) begin
      for (int k = 0; k < R; k++) begin
        if (rq_r_cq02h[l] && nr == LP'(k)) home_cq02h[k * K +: K] = home_cq02h[k * K +: K] | h_r_cq02h[l * K +: K];
        if (rq_m_cq02h[l] && nm == LP'(k))
          home_cq02h[(R + k) * K +: K] = home_cq02h[(R + k) * K +: K] | h_m_cq02h[l * K +: K];
      end
      nr = nr + LP'(rq_r_cq02h[l]);
      nm = nm + LP'(rq_m_cq02h[l]);
    end
  end
  // e_m and mem hold fl_palloc's and fl_mem's bits too: (* keep *) on both
  // copies, or synthesis merges the outputs' registers into these (NGD-7).
  (* keep *) logic [R*EW-1:0] e_m_cq03h;
  logic [R*4-1:0]  fc_cq03h;
  (* keep *) logic [R-1:0] mem_cq03h;
  logic [R-1:0]    grd_cq03h, rq_r_cq03h, rq_m_cq03h, lk_cq03h;
  logic [R*2-1:0]  ln_cq03h;
  logic [R*7-1:0]  lik_cq03h;
  logic [R*2*PW-1:0] lq_cq03h;
  logic [R*WI-1:0] lwi_cq03h;
  logic [R*WC-1:0] lct_cq03h;
  logic [R*WW-1:0] lwa_cq03h;
  (* keep *) logic s3_cq03h;                     // stage 3 holds a request's payload
  // e_m with its predicate old name cleared where merge_en is 0 (above),
  // and its chwidth.
  logic [R*EW-1:0] e_mm_cq03h;
  always_comb
    for (int l = 0; l < R; l++) begin
      ooe_ent_t e;
      e = e_m_cq03h[l * EW +: EW];
      if (!e.merge_en) e.phys_pred_old_dst = '0;
      // The op's width (AR-24 (d), piece (h)): its destination's, else its
      // first source's (Core::opWidth); the zero row (no write) is no
      // destination. From the registered entry: at stage 2 the zero-row
      // compare on gname deepened the home steer's cone (NGD-3, 25.8).
      e.chwidth = e.phys_dst == GZ[GW-1 -: GR] ? e.src_width[OOE_PL_WCW-1:0] : e.dst_width;
      e_mm_cq03h[l * EW +: EW] = e;
    end
  always_ff @(posedge ooe_core_clk)
    if (rst_r01h) s3_cq03h <= 1'b0;
    else          s3_cq03h <= s2_en_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (s2_en_cq02h) begin
      home_cq03h <= home_cq02h;
      e_m_cq03h  <= e_m_cq02h;
      fc_cq03h   <= fc_cq02h;
      mem_cq03h  <= mem_cq02h;
      lk_cq03h   <= lk_cq02h;
      ln_cq03h   <= ln_cq02h;
      lik_cq03h  <= lik_cq02h;
      lq_cq03h   <= lq_cq02h;
      lwi_cq03h  <= lwi_cq02h;
      lct_cq03h  <= lct_cq02h;
      lwa_cq03h  <= lwa_cq02h;
      grd_cq03h  <= grd_cq02h;
      rq_r_cq03h <= rq_r_cq02h;
      rq_m_cq03h <= rq_m_cq02h;
    end
  end
  // The copy-only op (issueCopy), from its memop's main entry: row 1,
  // CCV_OP_PRF_COPY, its own footprint, imm sent and zero, and unguarded,
  // the zero predicate negated. Not a memop: the main entry.
  // A call's link (imm kind 6) is pc + 2 * (ilen + 1), added here from the
  // registered pc: from the fill in stage 2 it overran the stage (NGD-3).
  // A link is never a memop's, so the memops' entries (e_m) go as they are.
  // The imm is chosen here (NGD-3: the fill's depth at stage 2): DEC's
  // (kinds 0, 7), predicate logic's selector bits of it (1), a call's link
  // from the targets' pc (6: a call is a branch, so they hold it), and the
  // lane part (lt) from its registered terms. e_m holds DEC's imm as the
  // fill gave it (none for a memop), the copy check's too.
  // The targets' pc and enable (stage 3, below), read here for a call's link.
  logic [R*47-1:0] t_pc_cq03h;                   // pc[47:1]
  logic t_en_cq02h, tq_en_cq02h;
  logic [R*EW-1:0] e_x_cq03h;                     // the main entry, its link and lane part added
  always_comb
    for (int l = 0; l < R; l++) begin
      ooe_ent_t e;
      logic [4:0]  k;
      logic [31:0] lt, r;
      k  = lik_cq03h[l * 7 +: 5];
      lt = ({32{k[0]}} & 32'({1'b0, lq_cq03h[(2 * l + 1) * PW +: PW], 1'b0, lq_cq03h[2 * l * PW +: PW]}))
         | ({32{k[1]}} & (32'(lwi_cq03h[l * WI +: WI]) << 5))
         | ({32{k[2]}} & 32'(lct_cq03h[l * WC +: WC]))
         | ({32{k[3]}} & ((32'(CID) << (WW + 5)) | (32'(lwa_cq03h[l * WW +: WW]) << 5)))
         | ({32{k[4]}} & 32'(PRV));
      e = e_mm_cq03h[l * EW +: EW];
      r = 32'(e.imm);
      if (lk_cq03h[l]) e.imm = OOE_PL_WIM'({t_pc_cq03h[l * 47 +: 31], 1'b0} + {28'd0, 3'({1'b0, ln_cq03h[l * 2 +: 2]} + 3'd1), 1'b0});
      else             e.imm = OOE_PL_WIM'(({32{lik_cq03h[l * 7 + 5]}} & r)
                                         | ({32{lik_cq03h[l * 7 + 6]}} & 32'({r[5], {PW{1'b0}}, r[2], {PW{1'b0}}}))
                                         | lt);
      e_x_cq03h[l * EW +: EW] = e;
    end

  logic [R*EW-1:0] e_r_cq03h;
  logic [R*EW-1:0] e_q_cq03h;                     // the copy as stage 2 formed it, link unadded
  always_comb
    for (int l = 0; l < R; l++) begin
      ooe_ent_t e;
      e = e_mm_cq03h[l * EW +: EW];
      if (mem_cq03h[l]) begin
        e.done_row = 2'd1;
        e.fp       = OOE_PL_NS'(fc_cq03h[l * 4 +: 4]);
        e.imm_used = 1'b1;
        e.opcode   = OPC;
        e.imm      = '0;
        e.chwidth  = '0;   // the copy's chwidth is 0 (Core::allocIssue), as stage 2's e_r
        if (!grd_cq03h[l]) begin
          e.guard_pred = PZ;
          e.pred_neg   = 1'b1;
        end
      end
      e_q_cq03h[l * EW +: EW] = e;
      e_r_cq03h[l * EW +: EW] = mem_cq03h[l] ? e : e_x_cq03h[l * EW +: EW];
    end
  logic [P*EW-1:0] pay_cq03h;
  always_comb begin
    logic [LP-1:0] nr, nm;
    pay_cq03h = '0;
    nr = 0;
    nm = 0;
    for (int l = 0; l < R; l++) begin
      for (int k = 0; k < R; k++) begin
        if (rq_r_cq03h[l] && nr == LP'(k)) pay_cq03h[k * EW +: EW] = pay_cq03h[k * EW +: EW] | e_r_cq03h[l * EW +: EW];
        if (rq_m_cq03h[l] && nm == LP'(k))
          pay_cq03h[(R + k) * EW +: EW] = pay_cq03h[(R + k) * EW +: EW] | e_mm_cq03h[l * EW +: EW];
      end
      nr = nr + LP'(rq_r_cq03h[l]);
      nm = nm + LP'(rq_m_cq03h[l]);
    end
  end
  logic [P*EW-1:0] payc_cq03h;
`ifdef CCV_CHECK_RENAME
  always_comb begin
    payc_cq03h = pay_cq03h;
    if (ctl_pst_cq03h && R > 1) begin
      payc_cq03h[R * EW +: EW]       = pay_cq03h[(R + 1) * EW +: EW];
      payc_cq03h[(R + 1) * EW +: EW] = pay_cq03h[R * EW +: EW];
    end
  end
  // The copy rebuilt equals the one stage 2 formed; a non-memop's chwidth
  // is set only at stage 3 (e_mm, piece (h)), so it is left out here (the
  // bench compares it against the model's payload).
  logic [R*EW-1:0] e_rk_cq03h, e_qk_cq03h;
  always_ff @(posedge ooe_core_clk) if (s2_en_cq02h) e_rk_cq03h <= e_r_cq02h;
  always_comb
    for (int l = 0; l < R; l++) begin
      ooe_ent_t e;
      e = e_q_cq03h[l * EW +: EW];
      if (!mem_cq03h[l]) e.chwidth = '0;
      e_qk_cq03h[l * EW +: EW] = e;
    end
  `CCV_ASSERT(copy_rebuilt, !s3_cq03h || e_qk_cq03h == e_rk_cq03h)
`else
  assign payc_cq03h = pay_cq03h;
`endif
  logic s3_en_cq03h;
  assign s3_en_cq03h = s3_cq03h;
  always_ff @(posedge ooe_core_clk)
    if (s3_en_cq03h) pay_cq04h <= payc_cq03h;
  // A call is a branch: the targets' register holds its pc at stage 3.
  `CCV_ASSERT(link_pc_held, (lk_cq02h & rq_r_cq02h) == '0 || t_en_cq02h)
  // OOE's RTL builds no atomic yet (OA 642): none reaches the RS payload.
  `CCV_ASSERT(no_atomic_pay, atom_cq02h == '0)

  // -- Stage 3: the targets (OA 626), a cycle with a branch -------------------
  // pc, imm and ilen registered from the fill, then the fall-through and
  // the taken target in one add each after the small sum (OA 622 (4)).
  (* keep *) logic bra2_cq03h;                   // stage 3 holds a branch's
  logic [R*32-1:0] t_imm_cq03h;
  logic [R*2-1:0]  t_ilen_cq03h;
  assign t_en_cq02h  = bra1_cq02h;
  assign tq_en_cq02h = bra1_cq02h || bra2_cq03h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h)         bra2_cq03h <= 1'b0;
    else if (tq_en_cq02h) bra2_cq03h <= bra1_cq02h;
  end
  always_ff @(posedge ooe_core_clk)
    if (t_en_cq02h)
      for (int l = 0; l < R; l++) begin
        t_pc_cq03h[l * 47 +: 47]   <= {f_cq02h[l * FW +: 16], f_cq02h[l * FW + 16 +: 31]};
        t_imm_cq03h[l * 32 +: 32]  <= f_cq02h[l * FW + 79 +: 32];
        t_ilen_cq03h[l * 2 +: 2]   <= f_cq02h[l * FW + 111 +: 2];
      end
  logic [R*PCW-1:0] pcn_cq03h, tgt_cq03h;
  always_comb
    for (int l = 0; l < R; l++) begin
      logic [PCW-1:0] pc, sm, x, cs_s, cs_c;
      logic [31:0]    imm;
      pc   = {t_pc_cq03h[l * 47 +: 47], 1'b0};
      imm  = t_imm_cq03h[l * 32 +: 32];
      sm   = PCW'({1'b0, t_ilen_cq03h[l * 2 +: 2]} + 3'd1) << 1;
      x    = {{(PCW - 33){imm[31]}}, imm, 1'b0};
      // The three terms in one carry-save level, then one add (NGD-1: the
      // small sum's add and the target's in series were 28.8 with fanout).
      cs_s = pc ^ x ^ sm;
      cs_c = ((pc & x) | (pc & sm) | (x & sm)) << 1;
      pcn_cq03h[l * PCW +: PCW] = pc + sm;
      tgt_cq03h[l * PCW +: PCW] = cs_s + cs_c;
    end
  logic tp_en_cq03h;
  assign tp_en_cq03h = bra2_cq03h;
  always_ff @(posedge ooe_core_clk)
    if (tp_en_cq03h) begin
      fl_pcn_cq04h <= pcn_cq03h;
      fl_tgt_cq04h <= tgt_cq03h;
    end

  // A lane valid only behind its slot's lead: the take is within the go's sel.
  logic [R-1:0] chk_lead_cq01h;
  always_comb
    for (int l = 0; l < R; l++)
      chk_lead_cq01h[l] = v_cq01h[l] && !sl_q_cq01h[slot_cq01h[l * LS +: LS]];
  `CCV_ASSERT(lane_led, chk_lead_cq01h == '0)
endmodule
`undef CCV_CLK
`undef CCV_RST
