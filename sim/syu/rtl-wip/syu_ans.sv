//===-- syu_ans.sv - SYU: stage A's channels, the cru FIFO, kill_ack -------===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 115): S14 (partition and timing, P5) and S16
//       (syu_ans, SI-13's ruling).
// Model: sim/syu/syu_core.cpp: stageA()'s sends and the cru pop, cruSend()
//       and mTimed()'s push, the reservation (stageD's reserve, mTimed()'s
//       and kill()'s releases), cancelRoom(), killCheck(), and Core::cycle's
//       ends (Inputs::ends: each a REG_LATE ccv_common_cr_src).
//
// Status (SI-13): work in progress, here and not in rtl/syu/ until its
// depth, clock gating and SA's word on the FIFO below are settled.
//
// One instance. It holds no state of a context and decides no winner
// (SI-13's ruling): the slices' find-first picks each channel's winner
// under the same credit flop. ans's want for a channel is the OR over the
// slices of a candidate that is not clocked this cycle (P5: ev, the
// won-deferred pair and the wake bits, every slice's flops), and the end's
// go follows from it.
//
// The four sending ends are ccv_common_cr_src, FLOPPED 0 and REG_LATE
// (rtl/top/ports/ccv_syu_cr.svh): valid is the end's flop of go, and the
// payload its register, which loads pay_d the cycle after go. Under P5 a
// win is never in a cycle its slice is clocked, so the cycle after it the
// winner's won-deferred flop is set (a one-hot: wdr for the rel channels,
// wdx for the cancel) and its candidate and pend flops still hold what it
// sent. ans muxes the payload from them: wdr & cooe for ooe_rel, wdr &
// cfet for fet_rel (its pend is the lane mask), wdr & crdy for rau_ready,
// wdx for the cancel. ans keeps no payload register and no send flops. The
// slices' credit flops (can) are ans's copies of each end's ok_q, from the
// same next value (ccv_common_cr_nxt's, the count's spend last cycle's
// send): the end has no ok_q port.
//
// The receivers of SYU's four channels never stall them (RCU's convention,
// every receiving stall tied low): a slice clears a cycle after its win, so
// a stall that refused the send would lose the answer. stall still reaches
// each end's cr_go, and an assertion holds that it never meets a win.
//
// The cru FIFO (S8, S16): queued counts and 0s. M pushes a timed wait's
// count (cruSend: a nanowait with aux non-zero, an armed mwait, no wake
// pending; the count aux, or CCV_MWAIT_BOUND for an mwait of aux 0), with
// its context's 0 ahead of it while the context's cancel is pending. Its
// entries sit in 9 slots with an age matrix: a push takes the lowest free
// slots and is younger than every entry, the pop sends the oldest entry,
// and the kill voids the entries of its mask as it acts; the pop waits out
// that cycle (P5, the model's stageA), so want needs no term of the kill's
// mask. The pop runs under the send's flop (S16): the oldest slot's
// index, flopped with the FIFO, is the sent entry's; the cycle after go
// its payload is read from that slot, which clears as it is read and is
// free to that cycle's push. The model holds at most 8 entries after a
// cycle (D's reservation), and the slot leaving is a ninth, so 9 slots.
// cfree is its flop plus the cycle's change, cxok its flop's terms from the
// flops, each with go and M's push choosing last among values made from
// the flops: a popped entry leaves the queue as its credit goes, so only a
// cancel's go changes cfree. SI-13's ruling
// asked for pointers: a pointer ring keeps the voided entries as holes,
// which only a pop past them reclaims, so a kill while the end has no
// credit leaves the ring short of slots for later pushes; the age matrix
// frees a voided slot at once (SI row to SA).
//
// The reservation and the cancel's credit: rsv counts D's reservations
// (front's take flop, frsv, a cycle after D's take), less M's (a record
// D reserved for, killed or not) and a killed X's. front reads
// cfree = credits - queued - reserved as this flop and subtracts its own
// take of the cycle before. The cancel's flop, cxok, is the FIFO empty,
// the cru end's ok and a credit past the reserved and one more: ans
// cannot see D's take of last cycle, which the model's count already holds
// (cancelRoom(): exact after a cycle D reserved, one credit short after
// any other).
//
// kill_ack (killCheck, S9, P4): the kill acts the cycle after its valid,
// its mask from front's boundary flop. The ack rises the cycle after the
// state is quiet: no stage of front or bar holds a masked context (their
// one flop each), and no masked slice with pending lanes or a ready
// pending (its candidate; a won-deferred clear counts as done). No answer
// to one can still be on its link (the model's link_lat, 2; SYU's four
// channels have no repeater stages): the kill clocks every valid slice, so
// none wins as it acts, and an answer to a masked context was won a cycle
// before at the latest and has landed by the ack's first cycle (assertion
// no_masked_send; SI-13 (c)). The ack falls as the next kill acts, a cycle
// after its valid (CCV-L23: the ack is stage-3 state, and the valid a
// stage-1 lead); kill_ack_epoch tells an old ack from the new.
//
// Clock gating (S16): every gate's enable from ans's own flops (CG-5).
// The FIFO's slots, its age matrix and its payload index are written under
// bar's X lead (a reserving report in X reaches M next cycle), a pop's
// chance (an entry and the end's ok) or the kill with an entry. kill_ack's
// flops sit under the kill's flop and its pending. The ends' counters, the
// ok copies, cfree and cxok follow a credit's arrival, an input: written
// every cycle, as ccv_common_cr_cnt's (a credit waiver, RI-14's).
//
// Mutations (CCV_MUT_*, the bench's controls only): ANS_SELSWAP (ooe_rel's
// payload from the rau_ready winner's select), ANS_FETSLICE (fet_rel's lane
// mask from the next slice), ANS_CX0LATE (the cancel's 0 younger than its
// count), ANS_KILLKEEP (the kill leaves its entries in the FIFO),
// ANS_KILLPOP (the pop does not wait out the kill's cycle), ANS_ACKSTAYS
// (kill_ack does not fall as the next kill acts).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK syu_core_clk
`define CCV_RST rst_r01h
module syu_ans #(
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int NL = ccv_params_pkg::CCV_WARP_LANES,      // 32
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,       // 5
  localparam int WC = ccv_params_pkg::CCV_W_WAIT_COUNT,    // 32
  localparam int CD = ccv_params_pkg::CCV_CREDIT_DEPTH,    // 4
  localparam int CW = $clog2(CD + 1),                      // 3
  localparam int QD = 2 * CD,                              // the FIFO's entries after a cycle: 8
  localparam int QS = QD + 1,                              // its slots: 9 (a pop's slot is not free to the push)
  localparam int QW = $clog2(QS + 1),                      // 4
  localparam int QI = $clog2(QS),                          // a slot's index: 4
  localparam int FW = QW + 2                               // cfree, signed: -12 .. 4
) (
  input  logic                  syu_core_clk,
  input  logic                  rst_n,
  // Leads, a cycle ahead (other modules' flops, and the kill's valid).
  input  logic                  kv_cb01h,      // kill_valid
  // bar's X and M, front's flops.
  input  logic [NW-1:0]         xr_cb02h,      // X holds a reserving report (nanowait aux != 0, mwait): its context
  input  logic [NW-1:0]         mt_cb02h,      // M holds a timed record (nanowait, mwait): its context
  input  logic                  mkn_cb02h,     //   a nanowait
  input  logic                  mkm_cb02h,     //   an mwait
  input  logic [WC-1:0]         maux_cb02h,    //   its aux
  input  logic                  frsv_cb02h,    // front: D's take last cycle reserved a credit
  input  logic                  fhold_cb02h,   // front: a stage holds a context of the kill's mask
  input  logic                  bhold_cb02h,   // bar: X or M holds a context of the kill's mask
  input  logic [NW-1:0]         kmask_cb02h,   // kill_warp_mask, front's boundary flop (P4)
  input  logic [1:0]            kep_cb02h,     // kill_epoch, with it
  // The ends' credits and stalls: [0] ooe_rel [1] fet_rel [2] rau_ready [3] cru_wait.
  input  logic [3:0]            credit_cb02h,
  input  logic [3:0]            stall_cb02h,
  // Every slice's flops.
  input  logic [NW-1:0]         cfet_cb03h,
  input  logic [NW-1:0]         cooe_cb03h,
  input  logic [NW-1:0]         crdy_cb03h,
  input  logic [NW-1:0]         ccx_cb03h,     // cancel-pending
  input  logic [NW-1:0]         wdr_cb03h,     // won-deferred, rel channels
  input  logic [NW-1:0]         wdx_cb03h,     // won-deferred, the cancel
  input  logic [NW-1:0]         tw_cb03h,      // twake bits
  input  logic [NW-1:0]         mw_cb03h,      // mwake bits
  input  logic [NW-1:0]         ev_cb02h,      // ev, the leads' flop (P5)
  input  logic [NW-1:0]         wp_cb03h,      // wake-pending
  input  logic [NW-1:0]         armed_cb03h,
  input  logic [NW*NL-1:0]      pend_cb03h,    // context c's pending lanes at [NL*c +: NL]
  // To the slices and front, each a flop.
  output logic [2:0]            can_o_cb03h,   // [0] ooe_rel [1] fet_rel [2] rau_ready
  output logic                  cxok_o_cb03h,
  output logic signed [FW-1:0]  cfree_o_cb03h,
  // The ports.
  output logic                  ooe_v_o,
  output logic [WW-1:0]         ooe_p_o,       // ccv_syu_ooe_rel_t: warp_id
  output logic                  fet_v_o,
  output logic [WW+NL-1:0]      fet_p_o,       // ccv_syu_fet_rel_t: {warp_id, lane_mask}
  output logic                  rau_v_o,
  output logic [WW-1:0]         rau_p_o,       // ccv_syu_rau_ready_t: warp_id
  output logic                  cru_v_o,
  output logic [WW+WC-1:0]      cru_p_o,       // ccv_syu_cru_wait_t: {warp_id, wait_count}
  output logic                  kill_ack_o,
  output logic [1:0]            kill_ack_epoch_o
);

  localparam int KO = 0, KF = 1, KR = 2, KC = 3;   // the ends

  // ---- Reset (RST-1) ----
  logic rst_cb01h_n;
  always_ff @(posedge syu_core_clk) rst_cb01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cb01h_n;

  // ---- The kill this cycle (P4) ----
  logic kq_q_cb02h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) kq_q_cb02h <= 1'b0;
    else          kq_q_cb02h <= kv_cb01h;
  end
  logic [NW-1:0] kh_cb02h;
  assign kh_cb02h = kq_q_cb02h ? kmask_cb02h : '0;

  // ---- The ends' credit copies ----
  // Each end's ok_q, as ccv_common_cr_nxt makes it under LATE_COUNT: the
  // count with this cycle's credit, less last cycle's send (the valid flop).
  (* keep *) logic [3:0] ok_q_cb03h;   // the ends' ok, ans's own copy (the outputs' are can_k)
  logic [4*CW-1:0]     cnt_cb03h;      // each end's count_q, end k at [CW*k +: CW]
  logic [3:0]          vld_cb03h;      // each end's valid flop
  logic [4*(CW+1)-1:0] cnt_n_cb03h;    // its next count, at [(CW+1)*k +: CW+1]
  logic [3:0]          ok_n_cb03h;
  always_comb
    for (int k = 0; k < 4; k++) begin
      cnt_n_cb03h[(CW+1)*k +: CW+1] = (CW+1)'(cnt_cb03h[CW*k +: CW]) + (CW+1)'(credit_cb02h[k]) -
                                      (CW+1)'(vld_cb03h[k]);
      ok_n_cb03h[k] = cnt_n_cb03h[(CW+1)*k +: CW+1] >= (CW+1)'(2) ||
                      (cnt_n_cb03h[(CW+1)*k +: CW+1] == (CW+1)'(1) && !ok_q_cb03h[k]);
    end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) ok_q_cb03h <= '1;
    else          ok_q_cb03h <= ok_n_cb03h;
  end

  // ---- A: some slice wins (S16: ans decides no winner) ----
  // P5: a slice clocked this cycle is no candidate (the slices' own mask).
  logic [NW-1:0] bz_cb03h;
  assign bz_cb03h = ev_cb02h | wdr_cb03h | wdx_cb03h | tw_cb03h | mw_cb03h;
  (* keep *) logic cxok_q_cb03h;   // ans's own copy (the output's is cxok_k)
  logic [QS-1:0] qv_q_cb03h;   // the FIFO's slots: valid
  logic [3:0] want_cb03h, go_cb03h;
  assign want_cb03h[KO] = |(cooe_cb03h & ~bz_cb03h);
  assign want_cb03h[KF] = |(cfet_cb03h & ~bz_cb03h);
  assign want_cb03h[KR] = |(crdy_cb03h & ~bz_cb03h);
  // The pop runs under the send's flop (S16): an entry sent at go leaves
  // its slot the cycle after, as its payload is read (px, at slot pi), so
  // the queue as the model counts it is the valid slots but that one.
  logic          px_q_cb03h;         // last cycle's cru send was a pop
  logic [QI-1:0] pi_q_cb03h;         // its slot (the oldest as that cycle started)
  logic [QS-1:0] pm_cb03h, qe_cb03h;
  always_comb
    for (int i = 0; i < QS; i++) pm_cb03h[i] = px_q_cb03h && pi_q_cb03h == QI'(i);
  assign qe_cb03h = qv_q_cb03h & ~pm_cb03h;
`ifdef CCV_MUT_ANS_KILLPOP
  assign want_cb03h[KC] = (|qe_cb03h) || ((|(ccx_cb03h & ~bz_cb03h)) && cxok_q_cb03h);
`else
  assign want_cb03h[KC] = ((|qe_cb03h) && !kq_q_cb02h) || ((|(ccx_cb03h & ~bz_cb03h)) && cxok_q_cb03h);
`endif
  logic gpop_cb03h, gcx_cb03h;   // this cycle's send: a pop, or a cancel (the FIFO empty: cxok)
  assign gpop_cb03h = go_cb03h[KC] && !cxok_q_cb03h;
  assign gcx_cb03h  = go_cb03h[KC] && cxok_q_cb03h;

  // ---- The payloads, the cycle after go: the winner's flops ----
  logic [NW-1:0] sooe_cb03h, sfet_cb03h, srdy_cb03h;   // the winners, one-hot
`ifdef CCV_MUT_ANS_SELSWAP
  assign sooe_cb03h = wdr_cb03h & crdy_cb03h;
`else
  assign sooe_cb03h = wdr_cb03h & cooe_cb03h;
`endif
`ifdef CCV_MUT_ANS_FETSLICE
  assign sfet_cb03h = {wdr_cb03h[NW-2:0] & cfet_cb03h[NW-2:0], wdr_cb03h[NW-1] & cfet_cb03h[NW-1]};
`else
  assign sfet_cb03h = wdr_cb03h & cfet_cb03h;
`endif
  assign srdy_cb03h = wdr_cb03h & crdy_cb03h;
  logic [WW-1:0] pooe_cb03h, pfet_cb03h, prdy_cb03h, pcx_cb03h;   // their warps
  logic [NL-1:0] mask_cb03h;                                       // fet_rel's lanes
  always_comb begin
    logic [WW-1:0] a, b, c, d;
    logic [NL-1:0] m;
    a = '0; b = '0; c = '0; d = '0; m = '0;
    for (int i = 0; i < NW; i++) begin
      a = a | (WW'(i) & {WW{sooe_cb03h[i]}});
      b = b | (WW'(i) & {WW{sfet_cb03h[i]}});
      c = c | (WW'(i) & {WW{srdy_cb03h[i]}});
      d = d | (WW'(i) & {WW{wdx_cb03h[i]}});
      m = m | (pend_cb03h[NL*i +: NL] & {NL{sfet_cb03h[i]}});
    end
    pooe_cb03h = a;
    pfet_cb03h = b;
    prdy_cb03h = c;
    pcx_cb03h  = d;
    mask_cb03h = m;
  end

  // ---- The cru FIFO: 9 slots, an age matrix ----
  logic [QS*WW-1:0] qw_q_cb03h;          // each slot's context, slot i at [WW*i +: WW]
  logic [QS*WC-1:0] qc_q_cb03h;          // its count (0: the cancel), at [WC*i +: WC]
  // ao_q[i][j], i < j: slot i's entry is older than slot j's.
  logic [QS*QS-1:0] ao_q_cb03h;          // at [QS*i + j], i < j only
  function automatic logic older(input logic [QS*QS-1:0] ao, input int i, input int j);
    if (i < j) return ao[QS*i + j];
    else       return !ao[QS*j + i];
  endfunction
  // The oldest entry the model holds (not the one leaving).
  logic [QS-1:0] old_cb03h;
  always_comb
    for (int i = 0; i < QS; i++) begin
      logic o;
      o = qe_cb03h[i];
      for (int j = 0; j < QS; j++)
        if (j != i) o = o && (!qe_cb03h[j] || older(ao_q_cb03h, i, j));
      old_cb03h[i] = o;
    end
  logic [QI-1:0] oi_cb03h;
  always_comb begin
    logic [QI-1:0] x;
    x = '0;
    for (int i = 0; i < QS; i++) x = x | (QI'(i) & {QI{old_cb03h[i]}});
    oi_cb03h = x;
  end
  // The sent entry, the cycle after go, from its slot before it clears.
  logic [WW-1:0] hw_cb03h;
  logic [WC-1:0] hc_cb03h;
  always_comb begin
    logic [WW-1:0] w;
    logic [WC-1:0] n;
    w = '0;
    n = '0;
    for (int i = 0; i < QS; i++) begin
      w = w | (qw_q_cb03h[WW*i +: WW] & {WW{pi_q_cb03h == QI'(i)}});
      n = n | (qc_q_cb03h[WC*i +: WC] & {WC{pi_q_cb03h == QI'(i)}});
    end
    hw_cb03h = w;
    hc_cb03h = n;
  end
  // cru's payload: the cancel's 0 (a won-deferred cancel) or the popped entry.
  logic [WW+WC-1:0] pcru_cb03h;
  assign pcru_cb03h = (|wdx_cb03h) ? {pcx_cb03h, WC'(0)} : {hw_cb03h, hc_cb03h};

  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CD), .AVAIL("REG_LATE"), .PAY_W(WW)) u_ooe (
    .clk(syu_core_clk), .rst_n(rst_cb01h_n), .want(want_cb03h[KO]), .stall(stall_cb02h[KO]),
    .credit_in(credit_cb02h[KO]), .refund_n(1'b0), .lead_d(1'b0), .pay_d(pooe_cb03h),
    .go(go_cb03h[KO]), .valid_o(vld_cb03h[KO]), .lead_o(), .pay_o(ooe_p_o),
    .count_q(cnt_cb03h[CW*KO +: CW]), .thr_q());
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CD), .AVAIL("REG_LATE"), .PAY_W(WW + NL)) u_fet (
    .clk(syu_core_clk), .rst_n(rst_cb01h_n), .want(want_cb03h[KF]), .stall(stall_cb02h[KF]),
    .credit_in(credit_cb02h[KF]), .refund_n(1'b0), .lead_d(1'b0), .pay_d({pfet_cb03h, mask_cb03h}),
    .go(go_cb03h[KF]), .valid_o(vld_cb03h[KF]), .lead_o(), .pay_o(fet_p_o),
    .count_q(cnt_cb03h[CW*KF +: CW]), .thr_q());
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CD), .AVAIL("REG_LATE"), .PAY_W(WW)) u_rdy (
    .clk(syu_core_clk), .rst_n(rst_cb01h_n), .want(want_cb03h[KR]), .stall(stall_cb02h[KR]),
    .credit_in(credit_cb02h[KR]), .refund_n(1'b0), .lead_d(1'b0), .pay_d(prdy_cb03h),
    .go(go_cb03h[KR]), .valid_o(vld_cb03h[KR]), .lead_o(), .pay_o(rau_p_o),
    .count_q(cnt_cb03h[CW*KR +: CW]), .thr_q());
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CD), .AVAIL("REG_LATE"), .PAY_W(WW + WC)) u_cru (
    .clk(syu_core_clk), .rst_n(rst_cb01h_n), .want(want_cb03h[KC]), .stall(stall_cb02h[KC]),
    .credit_in(credit_cb02h[KC]), .refund_n(1'b0), .lead_d(1'b0), .pay_d(pcru_cb03h),
    .go(go_cb03h[KC]), .valid_o(vld_cb03h[KC]), .lead_o(), .pay_o(cru_p_o),
    .count_q(cnt_cb03h[CW*KC +: CW]), .thr_q());
  assign ooe_v_o = vld_cb03h[KO];
  assign fet_v_o = vld_cb03h[KF];
  assign rau_v_o = vld_cb03h[KR];
  assign cru_v_o = vld_cb03h[KC];

  // ---- M's push (cruSend, mTimed) ----
  // The record's context, not taken by this cycle's kill; its flags from
  // the slices' flops (R4: nothing before M touches them).
  logic          mv_cb02h, anz_cb02h, mwp_cb03h, marm_cb03h, mcp_cb03h;
  logic          push_cb03h, push0_cb03h;
  logic [WW-1:0] mw_cb02h;
  logic [WC-1:0] mcnt_cb02h;
  assign mv_cb02h   = |(mt_cb02h & ~kh_cb02h);
  assign mwp_cb03h  = |(mt_cb02h & wp_cb03h);
  assign marm_cb03h = |(mt_cb02h & armed_cb03h);
  // Its cancel still pending: not won by now (a won-deferred flop). M's
  // record clocks its slice (ev), so it does not win this cycle (P5).
  assign mcp_cb03h  = |(mt_cb02h & ccx_cb03h & ~wdx_cb03h);
  assign anz_cb02h  = |maux_cb02h;
  assign push_cb03h = mv_cb02h && !mwp_cb03h && ((mkn_cb02h && anz_cb02h) || (mkm_cb02h && marm_cb03h));
  assign push0_cb03h = push_cb03h && mcp_cb03h;
  always_comb begin
    logic [WW-1:0] w;
    w = '0;
    for (int i = 0; i < NW; i++) w = w | (WW'(i) & {WW{mt_cb02h[i]}});
    mw_cb02h = w;
  end
  assign mcnt_cb02h = (mkm_cb02h && !anz_cb02h) ? WC'(ccv_prelim_pkg::CCV_MWAIT_BOUND) : maux_cb02h;

  // The FIFO's next state. The kill voids its entries; the pop clears the
  // slot sent from last cycle; the push takes the lowest free slots (free
  // as the cycle starts, or clearing by the pop): the 0 at the first and
  // the count at the second, or the count at the first. The slots are
  // written in AND-OR form, so the FIFO's one enable stays the only one
  // (CG-5).
  logic [QS-1:0] qk_cb03h, f0_cb03h, f1_cb03h, wz_cb03h, wn_cb03h, wr_cb03h;
  always_comb
    for (int i = 0; i < QS; i++) begin
`ifdef CCV_MUT_ANS_KILLKEEP
      qk_cb03h[i] = 1'b0;
`else
      qk_cb03h[i] = kh_cb02h[qw_q_cb03h[WW*i +: WW]];
`endif
    end
  logic [QS-1:0] fr_cb03h;   // free to this cycle's push
  assign fr_cb03h = ~qe_cb03h;
  always_comb
    for (int i = 0; i < QS; i++) begin
      f0_cb03h[i] = fr_cb03h[i] && !(|(fr_cb03h & ((QS'(1) << i) - QS'(1))));
      f1_cb03h[i] = fr_cb03h[i] && !f0_cb03h[i] &&
                    !(|(fr_cb03h & ~f0_cb03h & ((QS'(1) << i) - QS'(1))));
    end
  assign wz_cb03h = push0_cb03h ? f0_cb03h : '0;                          // the 0
  assign wn_cb03h = push0_cb03h ? f1_cb03h : (push_cb03h ? f0_cb03h : '0); // the count
  assign wr_cb03h = wz_cb03h | wn_cb03h;
  logic [QS-1:0]    nqv_cb03h;
  logic [QS*WW-1:0] nqw_cb03h;
  logic [QS*WC-1:0] nqc_cb03h;
  logic [QS*QS-1:0] nao_cb03h;
  always_comb begin
    nao_cb03h = ao_q_cb03h;
    for (int i = 0; i < QS; i++) begin
      nqv_cb03h[i] = (qe_cb03h[i] && !qk_cb03h[i]) || wr_cb03h[i];
      nqw_cb03h[WW*i +: WW] = (qw_q_cb03h[WW*i +: WW] & {WW{!wr_cb03h[i]}}) | (mw_cb02h & {WW{wr_cb03h[i]}});
      nqc_cb03h[WC*i +: WC] = (qc_q_cb03h[WC*i +: WC] & {WC{!wr_cb03h[i]}}) | (mcnt_cb02h & {WC{wn_cb03h[i]}});
      // A new entry is younger than every other; of two new ones, the 0
      // (the lower slot) is the older (ANS_CX0LATE: the younger). AND-OR,
      // so no bit's write infers its own enable (CG-4, CG-5).
      for (int j = i + 1; j < QS; j++)
`ifdef CCV_MUT_ANS_CX0LATE
        nao_cb03h[QS*i + j] = (ao_q_cb03h[QS*i + j] & !wr_cb03h[i] & !wr_cb03h[j]) |
                              (wr_cb03h[j] & !wr_cb03h[i]);
`else
        nao_cb03h[QS*i + j] = (ao_q_cb03h[QS*i + j] & !wr_cb03h[i] & !wr_cb03h[j]) |
                              wr_cb03h[j];
`endif
    end
  end
  // Written under bar's X lead (a reserving report reaches M next cycle),
  // a send's chance (an entry and the end's ok), the pop, or the kill with
  // an entry (S16).
  logic pl_q_cb03h, fifo_en_cb03h;
  assign fifo_en_cb03h = pl_q_cb03h | px_q_cb03h | ((|qv_q_cb03h) & (ok_q_cb03h[KC] | kq_q_cb02h));
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      qv_q_cb03h <= '0;
      qw_q_cb03h <= '0;
      qc_q_cb03h <= '0;
      ao_q_cb03h <= '0;
      pi_q_cb03h <= '0;
      px_q_cb03h <= 1'b0;
    end else if (fifo_en_cb03h) begin
      qv_q_cb03h <= nqv_cb03h;
      qw_q_cb03h <= nqw_cb03h;
      qc_q_cb03h <= nqc_cb03h;
      ao_q_cb03h <= nao_cb03h;
      pi_q_cb03h <= oi_cb03h;
      px_q_cb03h <= gpop_cb03h;
    end
  end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) pl_q_cb03h <= 1'b0;
    else          pl_q_cb03h <= |xr_cb02h;
  end
  // The entries after the cycle, as the model counts them (the assertion's).
  logic [QW:0] qn_n_cb03h;
  always_comb begin
    logic [QW:0] n;
    n = '0;
    for (int i = 0; i < QS; i++) n = n + (QW+1)'(nqv_cb03h[i]);
    qn_n_cb03h = n - (QW+1)'(gpop_cb03h);
  end
  // The entries the kill voids (the one leaving is not the model's).
  logic [QW:0] nk_cb03h;
  always_comb begin
    logic [QW:0] n;
    n = '0;
    for (int i = 0; i < QS; i++) n = n + (QW+1)'(qe_cb03h[i] && qk_cb03h[i]);
    nk_cb03h = n;
  end

  // ---- The reservation, cfree and the cancel's credit ----
  logic [CW-1:0]  rsv_q_cb03h;
  logic [CW+1:0]  rsv_n_cb03h;          // a bit of headroom each way, for the assertion
  logic           mres_cb02h, xdec_cb02h;
  assign mres_cb02h = (|mt_cb02h) && ((mkn_cb02h && anz_cb02h) || mkm_cb02h);   // killed or not
  assign xdec_cb02h = |(xr_cb02h & kh_cb02h);
  assign rsv_n_cb03h = (CW+2)'(rsv_q_cb03h) + (CW+2)'(frsv_cb02h) - (CW+2)'(mres_cb02h) - (CW+2)'(xdec_cb02h);
  // cfree = next cycle's credits - queued - reserved, as its flop plus this
  // cycle's change: a credit in, a cancel sent (a popped entry leaves the
  // queue as its credit goes), M's pushes, the kill's voids, D's
  // reservation, M's and a killed X's release. The late terms (go, M's
  // push) choose among sums made from the flops.
  logic signed [FW-1:0] cfree_q_cb03h, cfree_n_cb03h, cfb_cb03h;
  logic signed [3:0]    cfa_cb03h;   // the change but M's push and the cancel: -1 .. 3
  assign cfb_cb03h = cfree_q_cb03h + FW'(nk_cb03h);
  assign cfa_cb03h = 4'(credit_cb02h[KC]) + 4'(mres_cb02h) + 4'(xdec_cb02h) - 4'(frsv_cb02h);
  logic signed [FW-1:0] cfv_cb03h [8];   // cfb + j - 4, j = 0 .. 7
  always_comb
    for (int j = 0; j < 8; j++) cfv_cb03h[j] = cfb_cb03h + FW'(j - 4);
  logic [2:0] cfi_cb03h;
  assign cfi_cb03h = 3'(cfa_cb03h + 4'sd4 - 4'(push_cb03h) - 4'(push0_cb03h) - 4'(gcx_cb03h));
  assign cfree_n_cb03h = cfv_cb03h[cfi_cb03h];
  // cxok: the queue empty after the cycle, the cru end's ok, and next
  // cycle's credits (its count less this cycle's send) past the reserved
  // and one more: credits - reserved - 1 = cxp + the change, cxp from the
  // flops; go chooses last.
  logic signed [FW-1:0] cxp_cb03h;
  assign cxp_cb03h = FW'(cnt_cb03h[CW*KC +: CW]) - FW'(vld_cb03h[KC]) - FW'(rsv_q_cb03h) - FW'(1);
  logic [5:0] cxg_cb03h;   // cxp + j - 2 > 0, j = 0 .. 5
  always_comb
    for (int j = 0; j < 6; j++) cxg_cb03h[j] = cxp_cb03h + FW'(j - 2) > FW'(0);
  logic [2:0] cxi_cb03h;
  assign cxi_cb03h = 3'(cfa_cb03h + 4'sd2 - 4'(go_cb03h[KC]));
  logic qz0_cb03h, qz1_cb03h, qz_cb03h, cxok_n_cb03h;
  assign qz0_cb03h = !(|(qe_cb03h & ~qk_cb03h));    // the kill leaves nothing
  assign qz1_cb03h = $onehot(qe_cb03h);             // a pop leaves nothing (no kill: want's)
  assign qz_cb03h  = !push_cb03h && (gpop_cb03h ? qz1_cb03h : qz0_cb03h);
  assign cxok_n_cb03h = qz_cb03h && ok_n_cb03h[KC] && cxg_cb03h[cxi_cb03h];
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      rsv_q_cb03h   <= '0;
      cfree_q_cb03h <= FW'(CD);
      cxok_q_cb03h  <= 1'b1;
    end else begin
      rsv_q_cb03h   <= rsv_n_cb03h[CW-1:0];
      cfree_q_cb03h <= cfree_n_cb03h;
      cxok_q_cb03h  <= cxok_n_cb03h;
    end
  end

  // ---- kill_ack (killCheck) ----
  (* keep *) logic ack_q_cb03h;
  logic          kpend_q_cb03h, quiet_cb03h, held_cb02h, kgrp_en_cb03h, ack_n_cb03h;
  logic [NW-1:0] km_q_cb03h;
  logic [1:0]    kep_q_cb03h;
  logic [NW-1:0] pany_cb03h;
  always_comb
    for (int c = 0; c < NW; c++) pany_cb03h[c] = |pend_cb03h[NL*c +: NL];
  assign held_cb02h = fhold_cb02h || bhold_cb02h;
  assign quiet_cb03h = !held_cb02h &&
                       !(|(km_q_cb03h & (pany_cb03h | crdy_cb03h) & ~wdr_cb03h));
  assign kgrp_en_cb03h = kq_q_cb02h | kpend_q_cb03h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      kpend_q_cb03h <= 1'b0;
      km_q_cb03h    <= '0;
      kep_q_cb03h   <= '0;
    end else if (kgrp_en_cb03h) begin
      kpend_q_cb03h <= kq_q_cb02h || !quiet_cb03h;
      if (kq_q_cb02h) begin
        km_q_cb03h  <= kmask_cb02h;
        kep_q_cb03h <= kep_cb02h;
      end
    end
  end
`ifdef CCV_MUT_ANS_ACKSTAYS
  assign ack_n_cb03h = (!kq_q_cb02h && kpend_q_cb03h && quiet_cb03h) || ack_q_cb03h;
`else
  assign ack_n_cb03h = !kq_q_cb02h && ((kpend_q_cb03h && quiet_cb03h) || ack_q_cb03h);
`endif
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) ack_q_cb03h <= 1'b0;
    else          ack_q_cb03h <= ack_n_cb03h;
  end

  // ---- Outputs: kept copies where ans also reads the flop (NGD-7) ----
  (* keep *) logic [2:0] can_k_cb03h;
  (* keep *) logic       cxok_k_cb03h, ack_k_cb03h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      can_k_cb03h  <= '1;
      cxok_k_cb03h <= 1'b1;
      ack_k_cb03h  <= 1'b0;
    end else begin
      can_k_cb03h  <= ok_n_cb03h[2:0];
      cxok_k_cb03h <= cxok_n_cb03h;
      ack_k_cb03h  <= ack_n_cb03h;
    end
  end
  assign can_o_cb03h      = can_k_cb03h;
  assign cxok_o_cb03h     = cxok_k_cb03h;
  assign cfree_o_cb03h    = cfree_q_cb03h;
  assign kill_ack_o       = ack_k_cb03h;
  assign kill_ack_epoch_o = kep_q_cb03h;

  // ---- Assertions (S16) ----
  // One won flop per channel the cycle after go, and none without go.
  `CCV_ASSERT(syu_ans_one_winner, $onehot0(sooe_cb03h) && $onehot0(sfet_cb03h) && $onehot0(srdy_cb03h) &&
                                  $onehot0(wdx_cb03h) &&
                                  (|sooe_cb03h) == vld_cb03h[KO] && (|sfet_cb03h) == vld_cb03h[KF] &&
                                  (|srdy_cb03h) == vld_cb03h[KR] && !((|wdx_cb03h) && !vld_cb03h[KC]))
  // The pop only under the FIFO's enable; the FIFO never past its slots.
  `CCV_ASSERT(syu_ans_fifo_enabled, !(!fifo_en_cb03h && (push_cb03h || gpop_cb03h || (|(qv_q_cb03h & qk_cb03h)))))
  `CCV_ASSERT(syu_ans_fifo_room, !(push0_cb03h && !(|f1_cb03h)) && !(push_cb03h && !(|f0_cb03h)))
  `CCV_ASSERT(syu_ans_fifo_bound, qn_n_cb03h <= (QW+1)'(QD))
  // The reservation stays within the credits.
  `CCV_ASSERT(syu_ans_rsv_range, !rsv_n_cb03h[CW+1] && rsv_n_cb03h <= (CW+2)'(CD))
  // No receiver stalls a win (a slice clears a cycle after it).
  `CCV_ASSERT(syu_ans_no_stall, !(|(stall_cb02h & want_cb03h & ok_q_cb03h)))
  // A cancel only from an empty FIFO; M's record is one context.
  `CCV_ASSERT(syu_ans_cancel_empty, !(cxok_q_cb03h && (|qe_cb03h)))
  // A pop never in the kill's cycle (want's term), so qz1 needs no kill.
  `CCV_ASSERT(syu_ans_pop_no_kill, !(gpop_cb03h && kq_q_cb02h))
  `CCV_ASSERT(syu_ans_mt_onehot, $onehot0(mt_cb02h))
  // No answer to a masked context leaves while the kill waits for quiet:
  // why kill_ack needs no wait on the link (the header).
  `CCV_ASSERT(syu_ans_no_masked_send, !(kpend_q_cb03h && ((vld_cb03h[KO] && km_q_cb03h[pooe_cb03h]) ||
                                         (vld_cb03h[KF] && km_q_cb03h[pfet_cb03h]) ||
                                         (vld_cb03h[KR] && km_q_cb03h[prdy_cb03h]))))
  `CCV_ASSERT_KNOWN(syu_ans_kv_known, kv_cb01h)

endmodule
`undef CCV_CLK
`undef CCV_RST
