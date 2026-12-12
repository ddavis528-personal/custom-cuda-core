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
// The fill payload, per lane, lsb first (FW = 117): pc[47:32] (decq's
// heads keep these 16 too, its PK), pc[31:1], the group mask, imm, ilen,
// pred_taken, ret (sched_attr bit 19), mem_kind (sched_attr [8:7]).
//
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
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
  localparam int LS  = (S > 1) ? $clog2(S) : 1,
  localparam int NC  = S * R,            // decq's heads, the go's candidates
  localparam int NSB = (NS > 0) ? NS : 1,
  localparam int FW  = 117,              // the fill payload a lane (above)
  localparam int PCW = 48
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
  input  logic [R*4-1:0]    x_cq01h,
  input  logic [R*4-1:0]    w_cq01h,
  input  logic [R*NC-1:0]   lc_cq01h,
  // The names, a cycle later, bound from rename's Rename 1 register; and
  // decq's fill read, per candidate.
  input  logic [NC*FW-1:0]  fill_cq02h,
  input  logic [R*GW-1:0]   gname_cq02h,
  input  logic [R*GW-1:0]   gold_cq02h,
  input  logic [R*PW-1:0]   pname_cq02h,
  input  logic [R*PW-1:0]   pold_cq02h,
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
  output logic [R-1:0]      fl_store_cq03h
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
  logic [R*4-1:0]    x1_cq02h;
  logic [R*4-1:0]    w1_cq02h;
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
      wn = (FR != 0 || x1_cq02h[l * 4 + 3]) ? 2'd0 : w1_cq02h[l * 4 + 0 +: 2];
      gsec_cq02h[l * NSB +: NSB]  = secs(gold_cq02h[l * GW +: GW], FR != 0 ? 2'd0 : w1_cq02h[l * 4 + 2 +: 2]);
      gnsec_cq02h[l * NSB +: NSB] = secs(gname_cq02h[l * GW +: GW], wn);
      // RS entries: the main one, a copy, an atomic's A2 and A3.
      rs_cq02h[l * 2 +: 2] = !x1_cq02h[l * 4] ? 2'd0 :
                             2'(2'd1 + 2'(x1_cq02h[l * 4 + 2]) + (x1_cq02h[l * 4 + 3] ? 2'd2 : 2'd0));
      store_cq02h[l] = x1_cq02h[l * 4 + 1] && f_cq02h[l * FW + 115 +: 2] == 2'd1;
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
  always_ff @(posedge ooe_core_clk)
    if (s2_en_cq02h) begin
      for (int l = 0; l < R; l++) begin
        fl_mem_cq03h[l]               <= x1_cq02h[l * 4 + 1];
        fl_ptaken_cq03h[l]            <= f_cq02h[l * FW + 113];
        fl_ret_cq03h[l]               <= f_cq02h[l * FW + 114];
        fl_gmask_cq03h[l * 32 +: 32]  <= f_cq02h[l * FW + 47 +: 32];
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
      fl_pold_cq03h   <= pold_cq02h;
      fl_pfree_cq03h  <= pfree_cq02h;
      fl_br_cq03h     <= br1_cq02h;
      fl_ckpt_cq03h   <= ckpt1_cq02h;
      fl_gnsec_cq03h  <= gnsec_cq02h;
      fl_palloc_cq03h <= pwe1_cq02h;
      fl_store_cq03h  <= store_cq02h;
    end

  // -- Stage 3: the targets (OA 626), a cycle with a branch -------------------
  // pc, imm and ilen registered from the fill, then the fall-through and
  // the taken target in one add each after the small sum (OA 622 (4)).
  (* keep *) logic bra2_cq03h;                   // stage 3 holds a branch's
  logic [R*47-1:0] t_pc_cq03h;                   // pc[47:1]
  logic [R*32-1:0] t_imm_cq03h;
  logic [R*2-1:0]  t_ilen_cq03h;
  logic t_en_cq02h, tq_en_cq02h;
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
