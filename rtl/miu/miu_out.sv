//===-- miu_out.sv - MIU R2 and out: ccv_miu_ooe_cmpl, its one driver ------===//
//
// Spec: CCV per-block architecture specs, MIU tab (rev 313): the module
//       partition's miu_out row (1, R2: the completion valid gated by the
//       syndrome, the completion payload flops, about 500), its miu_ecc row
//       (an inner helper of miu_out), the stage table's H+8 (R2), H+9 (the
//       completion valid launches, CCV_LAT_L1_ECC = 1) and H+10 (its payload)
//       rows, and Port NGD budgets (miu_ecc's flag 17, miu_out's inputs from
//       it at 17, its outputs out 0). MA rev 441 (re:MI-151): (1) miu_ecc
//       here; (2) a non-zero flag withholds the memop's completion and DCU
//       answers the req_id again; (3) miu_out is the one driver of
//       ccv_miu_ooe_cmpl, miu_late's flops at arrival 1, picked per slot
//       before the output flops, a hit and a late completion never on one
//       slot in a cycle (asserted, control collide). MA rev 309 and MI-82:
//       the per-slot credit count is here, cr to miu_late, no completion
//       valid with the slot's count at 0 (asserted, control stall).
//
// Two sources a slot, never both in a cycle:
//   - a first pass's hit, from miu_rsp's R1 flops on data slot a (dv, not a
//     pass's message, ps): it completes on slot a at H+9 unless a slot its
//     lanes read (each active lane's line select, xs) flags a non-zero
//     syndrome (miu_ecc over miu_rcap's capture, read_data and check_bits).
//     Then its completion is withheld (wh): the memop is a miss to OOE, and
//     DCU answers the req_id again (MA rev 441 (2); the refill route that
//     takes that answer is a later slice's, wh its hook);
//   - a record's late completion, from miu_late's flops (lv, its payload a
//     cycle behind). miu_late picks a slot only when miu_hitq's R1 line
//     shows no first pass completing on it in the same cycle (its hv) and
//     the slot has cr; through this module's flop it launches the cycle the
//     hit it yielded to would, so the two never share a slot (collide).
// The valid launches from this module's flop at 14 (H+9) and the payload a
// cycle on at 15 (H+10): the hit's from miu_rsp's flops captured at 14, a
// record's from miu_late's payload flops, which land the cycle its valid
// is here. A hit's status, cause, address and more are 0 and its mlc_miss
// 0; faults and replays come with their slices (lead_fault 0 until then).
//
// The credit count (ccv_common_cr_cnt, TI-537), per slot, of the channel's
// no-flop REG_LATE end (CR_MIU_OOE_CMPL_*: depth CCV_CREDIT_DEPTH): spend_n
// is this module's valid flop, credit_in OOE's return pulse. cr to miu_late
// is its thr_q at CRT: miu_late picks at cycle u from the count through the
// valid of u - 1; the valids of u and u + 1 and its own of u + 2 are not
// yet in it, so CRT is 3 (MA rev 309 had 2 with miu_late on the channel
// itself, a stage nearer). Hits spend unchecked at their contract: MI-82's
// depth (4, no slack at one valid a slot a cycle) is what keeps the count
// from 0; credit_floor asserts it.
//
// Stage tags count as miu_rsp's: R1's flops 13, R2's comb 13, the valid 14,
// the payload 15. miu_late's own 04 (its valid) is 13 here and its payload
// 14; its lead (dl, a done record waits) 12. Every enable comes from this
// module's flops (CG-5): the response lead (miu_rcap's rv, flopped, e) for
// the hit payload; e, miu_late's lead (flopped, q) and the valid itself for
// the valid flops; the valid for the payload.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_out #(
  parameter  int NS  = ccv_params_pkg::CCV_MIU_PIPES,                                   // slots, 4
  parameter  int NE  = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int NL  = ccv_params_pkg::CCV_W_LANE_MASK,                                 // lanes, 32
  parameter  int WD  = ccv_params_pkg::CCV_W_DATA,                                      // a line, 1024
  parameter  int KW  = ccv_params_pkg::CCV_DCU_ECC_CHECK_W,                             // its check bits, 72
  parameter  int DEP = ccv_params_pkg::CCV_CREDIT_DEPTH,                                // cmpl credits a slot
  parameter  int CRT = 3,                                                               // cr: credits for a late one
  localparam int EW  = $clog2(NE),
  localparam int SB  = (NS > 1) ? $clog2(NS) : 1,
  localparam int LB  = 7,
  localparam int XW  = SB + LB,
  localparam int TW  = ccv_prov_pkg::CCV_P_W_ROB_TAG,
  localparam int DW  = 2,
  localparam int IW  = ccv_prov_pkg::CCV_P_W_RS_IDX,
  localparam int PW  = TW + DW + IW + NL,                                               // a completion's payload here
  localparam int CNW = (DEP < 1) ? 1 : $clog2(DEP + 1)
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  // miu_rcap: the rsp valids at R1 (the lead), and the captures at R2.
  input  logic [NS-1:0]      rv_cm12h,
  input  logic [NS*WD-1:0]   rd_cm13h,
  input  logic [NS*KW-1:0]   cb_cm13h,
  // miu_rsp's R1 flops, per data slot.
  input  logic [NS-1:0]      dv_cm13h,
  input  logic [NS-1:0]      ps_cm13h,
  input  logic [NS*NL-1:0]   am_cm13h,
  input  logic [NS*NL*XW-1:0] xs_cm13h,
  input  logic [NS*TW-1:0]   rt_cm13h,
  input  logic [NS*DW-1:0]   dr_cm13h,
  input  logic [NS*IW-1:0]   ri_cm13h,
  // miu_late: its lead (dl), its valid (cv), its payload a cycle on.
  input  logic               ll_cm12h,
  input  logic [NS-1:0]      lv_cm13h,
  input  logic [NS-1:0]      lc_cm14h,      // mlc_miss
  input  logic [NS*TW-1:0]   lt_cm14h,      // rob_tag
  input  logic [NS*DW-1:0]   ld_cm14h,      // done_row
  input  logic [NS*IW-1:0]   li_cm14h,      // rs_idx
  input  logic [NS*NL-1:0]   lm_cm14h,      // lane_mask
  // ccv_miu_ooe_cmpl_s<s>_credit, OOE's return pulse.
  input  logic [NS-1:0]      cg_cm14h,
  // ccv_miu_ooe_cmpl: the valid, and the payload a cycle on.
  output logic [NS-1:0]      cv_cm14h,
  output logic [NS*TW-1:0]   rt_cm15h,
  output logic [NS*DW-1:0]   dr_cm15h,
  output logic [NS*IW-1:0]   ri_cm15h,
  output logic [NS*NL-1:0]   lm_cm15h,
  output logic [NS-1:0]      mc_cm15h,      // mlc_miss
  // A first pass's completion withheld on slot a (a flag on its lines).
  output logic [NS-1:0]      wh_cm14h,
  // To miu_late: slot s holds CRT credits or more.
  output logic [NS-1:0]      cr_cm14h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- 13: the leads, every cycle (CG-5) -----------------------------------
  // e: a response landed at R1 (a hit may complete now); q: a record waits
  // in miu_late (its valid may be here now).
  logic e_q_cm13h, q_q_cm13h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      e_q_cm13h <= 1'b0;
      q_q_cm13h <= 1'b0;
    end else begin
      e_q_cm13h <= |rv_cm12h;
      q_q_cm13h <= ll_cm12h;
    end
  end

  // ---- 13: the flags, the slots each memop reads ---------------------------
  localparam int NW = WD / 128;     // code words a line, 8
  logic [NW-1:0] fk_cm13h [NS];     // rsp slot k's words with a non-zero syndrome
  for (genvar k = 0; k < NS; k++) begin : g_ecc
    miu_ecc #(.WD(WD), .CW(KW)) u_ecc (
      .rd  (rd_cm13h[k*WD +: WD]),
      .cb  (cb_cm13h[k*KW +: KW]),
      .flag(fk_cm13h[k])
    );
  end
  // The flags are the late arrivals (miu_ecc's 16 NGD over the line): each
  // enters last, through one AND-OR a slot. Everything else is folded
  // early into uh (the rsp slots a completing hit reads, out of reset) and
  // bv (a valid unless flagged): a hit and a late one never share a slot
  // (collide), so a flag withholds the whole of bv. bd, the flagged hit, is
  // computed once a slot and feeds both flops (fk's fanout NS, not 2 NS).
  logic [NS-1:0] us_cm13h [NS];     // data slot a: the rsp slots its active lanes read
  logic [NS-1:0] uh_cm13h [NS];     // the same, for a hit that completes now, out of reset
  logic [NS-1:0] hv_cm13h, bv_cm13h, wd_cm13h, vd_cm13h;
  always_comb
    for (int a = 0; a < NS; a++) begin
      us_cm13h[a] = '0;
      for (int l = 0; l < NL; l++)
        for (int k = 0; k < NS; k++)
          us_cm13h[a][k] = us_cm13h[a][k] |
                           (am_cm13h[a*NL + l] && xs_cm13h[(a*NL + l)*XW + LB +: SB] == SB'(k));
      hv_cm13h[a] = dv_cm13h[a] && !ps_cm13h[a];
      uh_cm13h[a] = us_cm13h[a] & {NS{hv_cm13h[a] && !rst_r01h}};
      bv_cm13h[a] = (hv_cm13h[a] || lv_cm13h[a]) && !rst_r01h;
      wd_cm13h[a] = 1'b0;
      for (int k = 0; k < NS; k++)
        wd_cm13h[a] = wd_cm13h[a] | (|({NW{uh_cm13h[a][k]}} & fk_cm13h[k]));
      vd_cm13h[a] = bv_cm13h[a] && !wd_cm13h[a];
    end

  // ---- 14: the valid, a record's pick, the withheld -------------------------
  // The valid's own copy for the port and the other, the payload's enable
  // and the count's spend, each (* keep *) so synthesis keeps them apart.
  (* keep *) logic [NS-1:0] v_q_cm14h;
  logic [NS-1:0]            ls_q_cm14h, wh_q_cm14h;
  (* keep *) logic [NS-1:0] vo_q_cm14h;
  logic v_en_cm13h;
  assign v_en_cm13h = e_q_cm13h || q_q_cm13h || (|v_q_cm14h) || (|wh_q_cm14h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    // Reset is folded into vd and wd (uh, bv), so the late flag meets no
    // reset mux; ls takes it here, as it is early.
    if (v_en_cm13h) begin
      v_q_cm14h  <= vd_cm13h;
      vo_q_cm14h <= vd_cm13h;
      ls_q_cm14h <= rst_r01h ? '0 : lv_cm13h;
      wh_q_cm14h <= wd_cm13h;
    end
  end
  assign cv_cm14h = vo_q_cm14h;
  assign wh_cm14h = wh_q_cm14h;

  // ---- 14: a hit's payload, captured from miu_rsp's R1 flops ----------------
  logic hp_en_cm13h;
  assign hp_en_cm13h = e_q_cm13h;
  logic [PW-1:0] hp_q_cm14h [NS];
  always_ff @(posedge miu_core_clk) begin
    if (hp_en_cm13h)
      for (int a = 0; a < NS; a++)
        hp_q_cm14h[a] <= {rt_cm13h[a*TW +: TW], dr_cm13h[a*DW +: DW], ri_cm13h[a*IW +: IW],
                          am_cm13h[a*NL +: NL]};
  end

  // ---- 15: the payload, the hit's or the record's ----------------------------
  logic op_en_cm14h;
  assign op_en_cm14h = |v_q_cm14h;
  logic [PW-1:0] op_q_cm15h [NS];
  logic [NS-1:0] mc_q_cm15h;
  always_ff @(posedge miu_core_clk) begin
    if (op_en_cm14h)
      for (int a = 0; a < NS; a++) begin
        op_q_cm15h[a] <= ls_q_cm14h[a] ? {lt_cm14h[a*TW +: TW], ld_cm14h[a*DW +: DW], li_cm14h[a*IW +: IW],
                                          lm_cm14h[a*NL +: NL]}
                                       : hp_q_cm14h[a];
        mc_q_cm15h[a] <= ls_q_cm14h[a] && lc_cm14h[a];
      end
  end
  for (genvar a = 0; a < NS; a++) begin : g_pay
    assign {rt_cm15h[a*TW +: TW], dr_cm15h[a*DW +: DW], ri_cm15h[a*IW +: IW], lm_cm15h[a*NL +: NL]} =
           op_q_cm15h[a];
  end
  assign mc_cm15h = mc_q_cm15h;

  // ---- The credit count, per slot (ccv_common_cr_cnt, TI-537) ----------------
  logic [CNW-1:0] cn_cm14h [NS];
  for (genvar s = 0; s < NS; s++) begin : g_cr
    logic ok_unused_cm14h;
    ccv_common_cr_cnt #(
      .DEPTH(DEP), .SPEND_W(1), .CRED_W(1), .NTHR(1), .THRESH(16'(CRT)), .LATE_COUNT(1'b1)
    ) u_cnt (
      .clk      (miu_core_clk),
      .rst_n    (rst_cr01h_n),
      .spend_n  (v_q_cm14h[s]),
      .credit_in(cg_cm14h[s]),
      .refund_n (1'b0),
      .count_q  (cn_cm14h[s]),
      .thr_q    (cr_cm14h[s]),
      .ok_q     (ok_unused_cm14h)
    );
  end

  // ---- Assertions -----------------------------------------------------------
  // A hit and a record's late completion never on one slot in a cycle.
  `CCV_ASSERT(collide, rst_r01h || (hv_cm13h & lv_cm13h) == '0)
  // No completion valid spends a credit the slot lacks (MI-82): its count,
  // with this cycle's return, covers it.
  logic [NS-1:0] fl_cm14h;
  always_comb
    for (int s = 0; s < NS; s++) fl_cm14h[s] = v_q_cm14h[s] && cn_cm14h[s] == '0 && !cg_cm14h[s];
  `CCV_ASSERT(credit_floor, rst_r01h || fl_cm14h == '0)
endmodule
`undef CCV_CLK
`undef CCV_RST
