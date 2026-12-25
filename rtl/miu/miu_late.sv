//===-- miu_late.sv - MIU slice 2's completions: a record's, once all back --===//
//
// Spec: CCV per-block architecture specs, MIU tab, "Slice 2: loads off the
//       hit path", Completion (miu_late, 1 instance) (MA, spec rev 300).
//
// A record (miu_rec's) completes when back equals its memop's active mask:
// miu_rec raises dn for it, and drops it the cycle after the free. Its completion goes on ccv_miu_ooe_cmpl on the
// memop's slot, the MQ entry's (slot j owns entries j*NC..j*NC+NC-1), with
// status 0, mlc_miss ORed over the responses that went for it, hit 0, and
// lane_mask the memop's issue mask (the echo's, as a hit's). The record is
// freed with it (fr, to miu_rec). Its MQ entry is not: MA-54 frees that at
// the last pass's launch + 2 (miu_snd), long before, and the entry may hold
// another memop by now. So the echo comes from the record's copy (miu_rec's
// cp, written at A2; MI-187, MA rev 508), by the picked record, never from
// the entry; the entry index (re) only names the slot.
//
// Never before its last data: a pass's data goes at miu_rsp's flop (bv,
// here at 00), miu_rec marks back from it and raises dn three cycles on,
// the pick's lead (dl) follows a cycle later (or stands already for another
// done record), and the completion's valid a cycle after the pick: four
// cycles after the data at the earliest, five when no other record waits.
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
// its tag and mlc_miss at 01 to 02; the state at 04: each record's mlc, the
// pick's lead (dl), and the pick's flops (the valid, the free, the record),
// which the pick (comb, 04) writes from miu_rec's dn and entries, miu_hitq's
// R1 line, the credits and the state; the payload at 05 (a cycle behind the
// valid, as the channel's lead has it). Inputs are other modules' flops;
// every enable comes from this module's own flops (CG-5). dl is a flop of a
// done record not freed: it stands from the cycle after dn rises until the
// cycle after the free, so the pick's flops open on the pick, the cycle its
// valid clears, and while a record waits; nothing else.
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
  localparam int HW = TW + DW + IW + GW + OW + PW + NL,                                // 63
  // A record's copy (miu_rec's, MI-187): {echo, A1 bits, lane map}; the
  // echo is its top HW bits.
  localparam int CP = HW + ccv_params_pkg::CCV_W_CHWIDTH + NS + 3 + NL*7                // 296
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  // ---- a pass's data went (miu_rsp's): its lanes are back -----------------
  input  logic [NB-1:0]      bv_cm00h,
  input  logic [NB*GT-1:0]   bt_cm01h,      // its tag {record, L}
  input  logic [NB-1:0]      bl_cm01h,      // its response's mlc_miss
  // ---- the records (miu_rec's flops) ---------------------------------------
  input  logic [NR-1:0]      dn_cm04h,      // complete: every active lane back
  input  logic [NR*EW-1:0]   re_cm04h,      // its MQ entry
  // ---- the slots: a hit's completion a cycle on, and the credits ----------
  input  logic [NS-1:0]      hv_cm04h,      // miu_hitq's R1: lookup slot k's first pass or pass
  input  logic [NS-1:0]      hp_cm04h,      //   a pass (no completion)
  input  logic [NS*SB-1:0]   hs_cm04h,      //   a first pass's address slot
  input  logic [NS-1:0]      cr_cm04h,      // slot s has 2 ccv_miu_ooe_cmpl credits or more
  input  logic [NR*CP-1:0]   cp_cm04h,      // miu_rec's copies, by record (the echo read)
  // ---- the completion ------------------------------------------------------
  output logic [NS-1:0]      cv_cm04h,      // a record's completion on slot s (valid)
  output logic [NR-1:0]      fr_cm04h,      // the records freed (miu_rec's fr)
  output logic [NS-1:0]      cm_cm05h,      // mlc_miss
  output logic [NS*TW-1:0]   rt_cm05h,      // rob_tag
  output logic [NS*DW-1:0]   dr_cm05h,      // done_row
  output logic [NS*IW-1:0]   ri_cm05h,      // rs_idx
  output logic [NS*NL-1:0]   lm_cm05h,      // lane_mask (the issue mask)
  output logic               dl_cm04h       // the pick's lead: miu_out's valid enable (CG-5)
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- 01: a back's lead, every cycle (CG-5) ------------------------------
  logic [NB-1:0] bv_q_cm01h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) bv_q_cm01h <= '0;
    else bv_q_cm01h <= bv_cm00h;
  end

  // ---- 02: the backs' tags and mlc_miss ------------------------------------
  logic [NB-1:0]    bv_q_cm02h;
  logic [NB*GT-1:0] bt_q_cm02h;
  logic [NB-1:0]    bl_q_cm02h;
  logic bt_en_cm01h;
  assign bt_en_cm01h = |bv_q_cm01h || |bv_q_cm02h;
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
  logic [NR-1:0] ml_q_cm04h;
  logic [NR-1:0] fr_q_cm04h;
  logic [NR-1:0] fx_q_cm04h;      // the records freed in the last two cycles (fr_q or its last)
  logic [NR-1:0] ml_d_cm04h;
  // The records a back with mlc_miss names, from the 02 flops alone (IN-113:
  // its own net, so each assignment of ml_d reads one stage's terms).
  logic [NR-1:0] mb_cm02h;
  always_comb
    for (int r = 0; r < NR; r++) begin
      mb_cm02h[r] = 1'b0;
      for (int j = 0; j < NB; j++)
        mb_cm02h[r] |= bv_q_cm02h[j] && bl_q_cm02h[j] && bt_q_cm02h[j*GT + LW +: RW] == RW'(r);
    end
  always_comb
    for (int r = 0; r < NR; r++)
      ml_d_cm04h[r] = (ml_q_cm04h[r] && !fr_q_cm04h[r]) || mb_cm02h[r];
  // Open only when a bit may change: a back with mlc_miss, or a free of a
  // record whose bit is set.
  logic ml_en_cm04h;
  assign ml_en_cm04h = |(bv_q_cm02h & bl_q_cm02h) || |(fr_q_cm04h & ml_q_cm04h);
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) ml_q_cm04h <= '0;
    else if (ml_en_cm04h) ml_q_cm04h <= ml_d_cm04h;
  end

  // ---- 04: the pick's lead, every cycle (CG-5) ------------------------------
  // A done record not freed last cycle: it stands from the cycle after dn
  // rises until the cycle after the free, so the pick's flops open exactly
  // on the pick, the cycle after (its valid clears) and while one waits.
  // Its (* keep *) copy leaves for miu_out, whose valid flops open on it a
  // cycle later (when cv may stand), so the port's flop starts no path in.
  logic dl_q_cm04h;
  (* keep *) logic dlo_q_cm04h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      dl_q_cm04h  <= 1'b0;
      dlo_q_cm04h <= 1'b0;
    end else begin
      dl_q_cm04h  <= |(dn_cm04h & ~fx_q_cm04h);
      dlo_q_cm04h <= |(dn_cm04h & ~fx_q_cm04h);
    end
  end
  assign dl_cm04h = dlo_q_cm04h;

  // ---- 04: the pick, per slot ----------------------------------------------
  logic [NS-1:0] cv_q_cm04h;
  logic [NS-1:0] busy_cm04h;      // a first pass's completion may take the slot
  logic [NR-1:0] cd_cm04h;        // done, not yet sent
  logic [NR*NS-1:0] rs_cm04h;     // record r's slot, one-hot
  logic [NR-1:0] pk_cm04h;        // picked
  logic [NS-1:0] sv_cm04h;
  logic [NS*NR-1:0] sp_cm04h;     // slot s's picked record, one-hot
  logic [NS-1:0] sm_cm04h;
  always_comb begin
    busy_cm04h = '0;
    for (int k = 0; k < NS; k++)
      for (int s = 0; s < NS; s++)
        busy_cm04h[s] |= hv_cm04h[k] && !hp_cm04h[k] && hs_cm04h[k*SB +: SB] == SB'(s);
    // miu_rec's dn falls two cycles after the free (its flop of fr opens
    // the record's gate): the records freed in the last two cycles are the
    // done records already sent.
    cd_cm04h = dn_cm04h & ~fx_q_cm04h;
    for (int r = 0; r < NR; r++)
      for (int s = 0; s < NS; s++)
        rs_cm04h[r*NS + s] = re_cm04h[r*EW +: EW] >= EW'(s * NC) &&
                             re_cm04h[r*EW +: EW] <  EW'((s + 1) * NC);
    pk_cm04h = '0;
    sv_cm04h = '0;
    sp_cm04h = '0;
    sm_cm04h = '0;
    for (int s = 0; s < NS; s++) begin
      logic f;
      f = !busy_cm04h[s] && cr_cm04h[s];
      for (int r = 0; r < NR; r++)
        if (f && cd_cm04h[r] && rs_cm04h[r*NS + s]) begin
          f = 1'b0;
          pk_cm04h[r] = 1'b1;
          sv_cm04h[s] = 1'b1;
          sp_cm04h[s*NR + r] = 1'b1;
          sm_cm04h[s] = ml_q_cm04h[r];
        end
    end
  end

  // ---- 04: the valid, the free, the record ----------------------------------
  logic [NS*NR-1:0] pp_q_cm04h;
  logic [NS-1:0]    pm_q_cm04h;
  logic p_en_cm04h;
  // Open on a pick, the cycle after (its valid clears) and the one after
  // that (fx clears), and while one waits. fx is its own flop of the pick
  // and of fr_q, so fr_q (out) reaches no pick.
  assign p_en_cm04h = dl_q_cm04h || |cv_q_cm04h || |fx_q_cm04h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      cv_q_cm04h <= '0;
      fr_q_cm04h <= '0;
      fx_q_cm04h <= '0;
    end else if (p_en_cm04h) begin
      cv_q_cm04h <= sv_cm04h;
      fr_q_cm04h <= pk_cm04h;
      fx_q_cm04h <= pk_cm04h | fr_q_cm04h;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (p_en_cm04h) begin
      pp_q_cm04h <= sp_cm04h;
      pm_q_cm04h <= sm_cm04h;
    end
  end
  assign cv_cm04h = cv_q_cm04h;
  assign fr_cm04h = fr_q_cm04h;

  // ---- 05: the payload: the record's echo -----------------------------------
  // An NR:1 AND-OR over the records' copies, by the flopped one-hot pick.
  logic [HW-1:0] eh_cm04h [NS];
  always_comb
    for (int s = 0; s < NS; s++) begin
      eh_cm04h[s] = '0;
      for (int r = 0; r < NR; r++)
        eh_cm04h[s] = eh_cm04h[s] | ({HW{pp_q_cm04h[s*NR + r]}} & cp_cm04h[r*CP + CP - HW +: HW]);
    end
  logic [NS-1:0]    cm_q_cm05h;
  logic [NS*TW-1:0] rt_q_cm05h;
  logic [NS*DW-1:0] dr_q_cm05h;
  logic [NS*IW-1:0] ri_q_cm05h;
  logic [NS*NL-1:0] lm_q_cm05h;
  for (genvar s = 0; s < NS; s++) begin : g_out
    logic o_en_cm04h;
    assign o_en_cm04h = cv_q_cm04h[s];
    always_ff @(posedge miu_core_clk) begin
      if (o_en_cm04h) begin
        cm_q_cm05h[s]          <= pm_q_cm04h[s];
        rt_q_cm05h[s*TW +: TW] <= eh_cm04h[s][HW-1 -: TW];
        dr_q_cm05h[s*DW +: DW] <= eh_cm04h[s][HW-1-TW -: DW];
        ri_q_cm05h[s*IW +: IW] <= eh_cm04h[s][HW-1-TW-DW -: IW];
        lm_q_cm05h[s*NL +: NL] <= eh_cm04h[s][NL-1:0];
      end
    end
  end
  assign cm_cm05h = cm_q_cm05h;
  assign rt_cm05h = rt_q_cm05h;
  assign dr_cm05h = dr_q_cm05h;
  assign ri_cm05h = ri_q_cm05h;
  assign lm_cm05h = lm_q_cm05h;

  // ---- Assertions ------------------------------------------------------------
  // A freed record was done (miu_rec's dn falls the cycle after the free).
  `CCV_ASSERT(free_done, rst_r01h || (fr_q_cm04h & ~dn_cm04h) == '0)
  // A done record's entry lies in a slot's range.
  logic [NR-1:0] rin_cm04h;
  always_comb
    for (int r = 0; r < NR; r++) rin_cm04h[r] = |rs_cm04h[r*NS +: NS];
  `CCV_ASSERT(entry_in_range, rst_r01h || (dn_cm04h & ~rin_cm04h) == '0)
  // The back's stale tag (ccv_miu.feedback.json: bt, miu_rsp's flop, read in
  // the record's frame a cycle after its valid): a pass's data goes before
  // its record is complete, and miu_rec's dn rises three cycles after the
  // last back's valid, so a back's tag in this module's 02 flops never names
  // a done record. A tag read a cycle staler names the record of the port's
  // last back, or none: one done, or soon to be, and mlc_miss lands on it.
  logic [NB-1:0] bd_cm04h;        // back j names a done record
  always_comb
    for (int j = 0; j < NB; j++) begin
      bd_cm04h[j] = 1'b0;
      for (int r = 0; r < NR; r++)
        bd_cm04h[j] |= bv_q_cm02h[j] && bt_q_cm02h[j*GT + LW +: RW] == RW'(r) && dn_cm04h[r];
    end
  `CCV_ASSERT(back_open, rst_r01h || bd_cm04h == '0)
endmodule
`undef CCV_CLK
`undef CCV_RST
