//===-- miu_late.sv - MIU slice 2's completions: a record's, once all back --===//
//
// Spec: CCV per-block architecture specs, MIU tab, "Slice 2: loads off the
//       hit path", Completion (miu_late, 1 instance) (MA, spec rev 300).
//
// A record (miu_rec's) completes when back equals its memop's active mask:
// miu_rec raises dn for it. Its completion goes on ccv_miu_ooe_cmpl on the
// memop's slot, the MQ entry's (slot j owns entries j*NC..j*NC+NC-1), with
// status 0, mlc_miss ORed over the responses that went for it, hit 0, and
// lane_mask the memop's issue mask (the echo's, as a hit's). The record is
// freed with it (fr, to miu_rec), and so is its MQ entry (the entry with
// the payload, to miu_mq's free).
//
// Never before its last data: a pass's data goes at miu_rsp's flop (bv,
// here at 00), miu_rec marks back from it and raises dn at 03, and the
// completion's valid is at 04 at the earliest: three cycles after the data.
//
// One completion a slot a cycle. Per slot, the lowest record that is done
// and not yet sent goes, unless:
//   - a first pass may complete on the slot in the same cycle (miu_hitq's
//     R1 line, a cycle ahead of the hit's completion: hv, not hp, its
//     address slot hs). The hit's contract wins; a first pass that misses
//     still holds the slot that cycle, which costs a late completion a
//     cycle at most;
//   - the slot's ccv_miu_ooe_cmpl credits are fewer than 2 (cr, the count's
//     owner's flop, the spends counted through the completion valid of the
//     cycle before). The one spend the count has not yet seen is the valid
//     standing now, a hit's or this module's, so 2 leave one for this one.
// A record that waits stays done; nothing else is lost.
//
// The due stamp (an inelig record at due + 1): not kept. A record exists
// from A2 at the earliest, and its first answer is a pass picked after
// that, so its completion's valid is past the contract's cycle by several
// cycles on every route; a first pass that stands and then misses takes its
// record at R1 of the contract cycle, and its answers are misses. The bench
// holds the floor (bv to valid >= 4); MI's row to MA says so.
//
// Not here yet (hooks): the fill notice's promise (the hint at the notice
// + 2, reserving the slot's rcu and completion credits), which waits on
// MA's ruling on MI-77 ((b), (c) or (d)); kill and discard (a moot record
// completes with replay, slices 6 and 7).
//
// Stages (tags _cmNNh, this module's own count): a pass's data at 00 (bv),
// its tag and mlc_miss at 01, the record's mlc at 03, dn and the pick at 03
// (miu_rec's dn, miu_hitq's R1 line and the credits are flops there), the
// completion's valid and the free at 04, its payload at 05 (a cycle behind,
// as the channel's lead has it). Inputs are other modules' flops; every
// enable comes from this module's own flops (CG-5), so dn rising is led by
// this module's flops of bv (b1..b3), and an assertion holds miu_rec to it.
//
// The reference is the MIU model's record completion (sim/miu/miu_block.cpp:
// passes() and complete()), and test/miu/late_tb.cpp holds this module to a
// value model of the rules above.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_late #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                                   // slots, 4
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT,                         // records, 8
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int NL = ccv_params_pkg::CCV_W_LANE_MASK,                                 // lanes, 32
  parameter  int NB = ccv_params_pkg::CCV_MIU_PIPES,                                   // back ports, 4
  localparam int LW = $clog2(NL),
  localparam int RW = $clog2(NR),
  localparam int GT = RW + LW,                                                         // a tag {record, L}
  localparam int EW = $clog2(NE),
  localparam int SB = (NS > 1) ? $clog2(NS) : 1,
  localparam int NC = NE / NS,                                                         // a slot's entries
  // The echo (miu_mq's HI view, first field most significant): rob_tag,
  // done_row, rs_idx, phys_dst, dst_pos, phys_pred, issue_mask.
  localparam int TW = ccv_prov_pkg::CCV_P_W_ROB_TAG,
  localparam int DW = 2,
  localparam int IW = ccv_prov_pkg::CCV_P_W_RS_IDX,
  localparam int GW = ccv_prov_pkg::CCV_P_W_PHYS_REG,
  localparam int OW = ccv_params_pkg::CCV_W_PHYS_POS,
  localparam int PW = ccv_prov_pkg::CCV_P_W_PHYS_PRED,
  localparam int HW = TW + DW + IW + GW + OW + PW + NL                                 // 63
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  // ---- a pass's data went (miu_rsp's): its lanes are back -----------------
  input  logic [NB-1:0]      bv_cm00h,
  input  logic [NB*GT-1:0]   bt_cm01h,      // its tag {record, L}
  input  logic [NB-1:0]      bl_cm01h,      // its response's mlc_miss
  // ---- the records (miu_rec's flops) ---------------------------------------
  input  logic [NR-1:0]      dn_cm03h,      // complete: every active lane back
  input  logic [NR*EW-1:0]   re_cm03h,      // its MQ entry
  // ---- the slots: a hit's completion a cycle on, and the credits ----------
  input  logic [NS-1:0]      hv_cm03h,      // miu_hitq's R1: lookup slot k's first pass or pass
  input  logic [NS-1:0]      hp_cm03h,      //   a pass (no completion)
  input  logic [NS*SB-1:0]   hs_cm03h,      //   a first pass's address slot
  input  logic [NS-1:0]      cr_cm03h,      // slot s has 2 ccv_miu_ooe_cmpl credits or more
  input  logic [NE*HW-1:0]   hi_cm04h,      // miu_mq's echo, by entry
  // ---- the completion ------------------------------------------------------
  output logic [NS-1:0]      cv_cm04h,      // a record's completion on slot s (valid)
  output logic [NR-1:0]      fr_cm04h,      // the records freed (miu_rec's fr)
  output logic [NS*EW-1:0]   ce_cm05h,      // its MQ entry (miu_mq's free)
  output logic [NS-1:0]      cm_cm05h,      // mlc_miss
  output logic [NS*TW-1:0]   rt_cm05h,      // rob_tag
  output logic [NS*DW-1:0]   dr_cm05h,      // done_row
  output logic [NS*IW-1:0]   ri_cm05h,      // rs_idx
  output logic [NS*NL-1:0]   lm_cm05h       // lane_mask (the issue mask)
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  wire rst_r01h = !rst_cr01h_n;

  // ---- 01 to 03: a back's lead, every cycle (CG-5) -------------------------
  // dn rises only at 03 of a back (miu_rec: back at its 02 flops from bv's,
  // dn a flop of that); b3 opens the pick's flops then.
  logic [NB-1:0] bv_q_cm01h;
  logic b2_q_cm02h, b3_q_cm03h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      bv_q_cm01h <= '0;
      b2_q_cm02h <= 1'b0;
      b3_q_cm03h <= 1'b0;
    end else begin
      bv_q_cm01h <= bv_cm00h;
      b2_q_cm02h <= |bv_q_cm01h;
      b3_q_cm03h <= b2_q_cm02h;
    end
  end

  // ---- 02: the backs' tags and mlc_miss ------------------------------------
  logic [NB-1:0]    bv_q_cm02h;
  logic [NB*GT-1:0] bt_q_cm02h;
  logic [NB-1:0]    bl_q_cm02h;
  wire bt_en_cm01h = |bv_q_cm01h || b2_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) bv_q_cm02h <= '0;
    else if (bt_en_cm01h) bv_q_cm02h <= bv_q_cm01h;
  end
  always_ff @(posedge miu_core_clk) begin
    if (bt_en_cm01h) begin
      bt_q_cm02h <= bt_cm01h;
      bl_q_cm02h <= bl_cm01h;
    end
  end

  // ---- 03: each record's mlc_miss, ORed over its backs ----------------------
  logic [NR-1:0] ml_q_cm03h;
  logic [NR-1:0] fr_q_cm04h;
  logic [NR-1:0] ml_d_cm02h;
  always_comb
    for (int r = 0; r < NR; r++) begin
      ml_d_cm02h[r] = ml_q_cm03h[r] && !fr_q_cm04h[r];
      for (int j = 0; j < NB; j++)
        ml_d_cm02h[r] |= bv_q_cm02h[j] && bl_q_cm02h[j] && bt_q_cm02h[j*GT + LW +: RW] == RW'(r);
    end
  wire ml_en_cm02h = b2_q_cm02h || |fr_q_cm04h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) ml_q_cm03h <= '0;
    else if (ml_en_cm02h) ml_q_cm03h <= ml_d_cm02h;
  end

  // ---- 03: the pick, per slot ----------------------------------------------
  logic [NR-1:0] ds_q_cm04h;      // sent: done and completed, until dn falls
  logic          w_q_cm04h;       // a done record waits
  logic [NS-1:0] cv_q_cm04h;
  logic [NS-1:0] busy_cm03h;      // a first pass's completion may take the slot
  logic [NR-1:0] cd_cm03h;        // done, not yet sent
  logic [NR*NS-1:0] rs_cm03h;     // record r's slot, one-hot
  logic [NR-1:0] pk_cm03h;        // picked
  logic [NS-1:0] sv_cm03h;
  logic [NS*EW-1:0] se_cm03h;
  logic [NS-1:0] sm_cm03h;
  always_comb begin
    busy_cm03h = '0;
    for (int k = 0; k < NS; k++)
      for (int s = 0; s < NS; s++)
        busy_cm03h[s] |= hv_cm03h[k] && !hp_cm03h[k] && hs_cm03h[k*SB +: SB] == SB'(s);
    cd_cm03h = dn_cm03h & ~ds_q_cm04h;
    for (int r = 0; r < NR; r++)
      for (int s = 0; s < NS; s++)
        rs_cm03h[r*NS + s] = re_cm03h[r*EW +: EW] >= EW'(s * NC) &&
                             re_cm03h[r*EW +: EW] <  EW'((s + 1) * NC);
    pk_cm03h = '0;
    sv_cm03h = '0;
    se_cm03h = '0;
    sm_cm03h = '0;
    for (int s = 0; s < NS; s++) begin
      logic f;
      f = !busy_cm03h[s] && cr_cm03h[s];
      for (int r = 0; r < NR; r++)
        if (f && cd_cm03h[r] && rs_cm03h[r*NS + s]) begin
          f = 1'b0;
          pk_cm03h[r] = 1'b1;
          sv_cm03h[s] = 1'b1;
          se_cm03h[s*EW +: EW] = re_cm03h[r*EW +: EW];
          sm_cm03h[s] = ml_q_cm03h[r];
        end
    end
  end

  // ---- 04: the valid, the free, the entry ------------------------------------
  logic [NS*EW-1:0] pe_q_cm04h;
  logic [NS-1:0]    pm_q_cm04h;
  wire p_en_cm03h = b3_q_cm03h || w_q_cm04h || |ds_q_cm04h || |cv_q_cm04h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      cv_q_cm04h <= '0;
      fr_q_cm04h <= '0;
      ds_q_cm04h <= '0;
      w_q_cm04h  <= 1'b0;
    end else if (p_en_cm03h) begin
      cv_q_cm04h <= sv_cm03h;
      fr_q_cm04h <= pk_cm03h;
      ds_q_cm04h <= (ds_q_cm04h | pk_cm03h) & dn_cm03h;
      w_q_cm04h  <= |(cd_cm03h & ~pk_cm03h);
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (p_en_cm03h) begin
      pe_q_cm04h <= se_cm03h;
      pm_q_cm04h <= sm_cm03h;
    end
  end
  assign cv_cm04h = cv_q_cm04h;
  assign fr_cm04h = fr_q_cm04h;

  // ---- 05: the payload: the entry's echo -----------------------------------
  // Slot s's entry is one of its own NC: a decode of the flopped entry, then
  // an AND-OR over those NC echoes.
  logic [HW-1:0] eh_cm04h [NS];
  always_comb
    for (int s = 0; s < NS; s++) begin
      eh_cm04h[s] = '0;
      for (int i = 0; i < NC; i++)
        eh_cm04h[s] = eh_cm04h[s] |
                      ({HW{pe_q_cm04h[s*EW +: EW] == EW'(s * NC + i)}} & hi_cm04h[(s*NC + i)*HW +: HW]);
    end
  logic [NS*EW-1:0] ce_q_cm05h;
  logic [NS-1:0]    cm_q_cm05h;
  logic [NS*TW-1:0] rt_q_cm05h;
  logic [NS*DW-1:0] dr_q_cm05h;
  logic [NS*IW-1:0] ri_q_cm05h;
  logic [NS*NL-1:0] lm_q_cm05h;
  for (genvar s = 0; s < NS; s++) begin : g_out
    wire o_en_cm04h = cv_q_cm04h[s];
    always_ff @(posedge miu_core_clk) begin
      if (o_en_cm04h) begin
        ce_q_cm05h[s*EW +: EW] <= pe_q_cm04h[s*EW +: EW];
        cm_q_cm05h[s]          <= pm_q_cm04h[s];
        rt_q_cm05h[s*TW +: TW] <= eh_cm04h[s][HW-1 -: TW];
        dr_q_cm05h[s*DW +: DW] <= eh_cm04h[s][HW-1-TW -: DW];
        ri_q_cm05h[s*IW +: IW] <= eh_cm04h[s][HW-1-TW-DW -: IW];
        lm_q_cm05h[s*NL +: NL] <= eh_cm04h[s][NL-1:0];
      end
    end
  end
  assign ce_cm05h = ce_q_cm05h;
  assign cm_cm05h = cm_q_cm05h;
  assign rt_cm05h = rt_q_cm05h;
  assign dr_cm05h = dr_q_cm05h;
  assign ri_cm05h = ri_q_cm05h;
  assign lm_cm05h = lm_q_cm05h;

  // ---- Assertions ------------------------------------------------------------
  // dn rises only under b3 (miu_rec's timing; else the pick's flops miss it).
  `CCV_ASSERT(dn_led, rst_r01h || p_en_cm03h || cd_cm03h == '0)
  // A done record's entry lies in a slot's range.
  logic [NR-1:0] rin_cm03h;
  always_comb
    for (int r = 0; r < NR; r++) rin_cm03h[r] = |rs_cm03h[r*NS +: NS];
  `CCV_ASSERT(entry_in_range, rst_r01h || (dn_cm03h & ~rin_cm03h) == '0)
endmodule
`undef CCV_CLK
`undef CCV_RST
