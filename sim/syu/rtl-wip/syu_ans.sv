//===-- syu_ans.sv - SYU: stage A's channels, the cru FIFO, kill_ack -------===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 113): S14 (partition and timing) and S16
//       (syu_ans).
// Model: sim/syu/syu_core.cpp: stageA()'s sends and the cru pop, cruSend()
//       and mTimed()'s push, the reservation (stageD's reserve, mTimed()'s
//       and kill()'s releases), cancelRoom(), killCheck(), and Core::cycle's
//       ends (Inputs::ends: each a REG_LATE ccv_common_cr_src).
//
// Status (SI-13): work in progress, here and not in rtl/syu/ until SA
// rules. Bench-exact with the model (test/syu/run-rtl.sh: every trace of
// syu-test --trace-ends and S1's, a bench control and five mutants), lint
// clean, but not yet within the depth and clock-gating rules, so it has no
// unit in test/syu/cg-units.json: one cycle from the slices' flops through
// the find-first to cr_src's want (NGD-5; want is due at 7.25) and from
// cru's go through the FIFO's pop and compaction (44 NGD), and the payload
// registers' lead enables (DCGE 4% to 29%; CG-5 bars the wins as enables).
//
// One instance. It holds no state of a context: the slices' candidate,
// won-deferred and flag flops come in on all-slices buses, and ans repeats
// each slice's choice from the same flops (the find-first, with the
// slices' terms: candidate, not won-deferred, not taken by this cycle's
// kill, the channel's credit flop).
//
// The four sending ends are ccv_common_cr_src, FLOPPED 0 and REG_LATE
// (rtl/top/ports/ccv_syu_cr.svh): valid is the end's flop of go, and the
// payload its register, which loads pay_d the cycle after go. So ans
// registers each winner's payload as it wins (pay_q below) and the end
// loads it a cycle later. The slices' credit flops (can) are ans's copies
// of each end's ok_q, from the same next value (ccv_common_cr_nxt's, the
// count's spend last cycle's send): the end has no ok_q port.
//
// The receivers of SYU's four channels never stall them (RCU's convention,
// every receiving stall tied low): a slice clears on its win, so a stall
// that refused the send would lose the answer. stall still reaches each
// end's cr_go, and an assertion holds that it never meets a win.
//
// The cru FIFO (S8, S16): queued counts and 0s, oldest at entry 0, the
// valid bits a thermometer. M pushes a timed wait's count (cruSend: a
// nanowait with aux non-zero, an armed mwait, no wake pending; the count
// aux, or CCV_MWAIT_BOUND for an mwait of aux 0), with its context's 0
// ahead of it while the context's cancel is pending and did not win this
// cycle. The pop sends the oldest entry whose context this cycle's kill
// does not take; the kill's entries leave with it, and the rest close up
// in order (the compaction: each kept entry moves to the count of kept
// entries before it). The FIFO holds at most 8: D reserves a credit per
// report that may push (q + reserved <= 4 when it does), and each pushes
// at most 2.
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
// channels have no repeater stages): the kill masks every candidate the
// cycle it acts, so an answer to a masked context was won a cycle before
// at the latest, and has landed by the ack's first cycle (the assertion
// no_masked_send holds the reason; S16's record of each send's warp is not
// needed while link_lat is 2 or less). The
// ack falls as the next kill acts, a cycle after its valid (CCV-L23: the
// ack is stage-3 state, and the valid a stage-1 lead); kill_ack_epoch
// tells an old ack from the new.
//
// Clock gating (S16): every gate's enable from ans's own flops (CG-5).
// The payload registers load under a lead and the end's ok (a send needs
// it): a slice's candidate changes only in a cycle its ctx_en is on, which
// is its flop of the leads (bar's X, front's O1, bar's C1, the kill's
// valid) a cycle earlier, or its won-deferred or wake flops; so ans flops
// the leads twice and those flops once, and with last cycle's "a candidate
// is set" that covers every cycle a slice can win. The FIFO's entries are written under bar's X
// lead (a reserving report in X reaches M next cycle), a pop's chance (an
// entry and the end's ok) or the kill. The counters and the ok copies
// follow a credit's arrival, an input: written every cycle, as
// ccv_common_cr_cnt's.
//
// Mutations (CCV_MUT_*, the bench's controls only): ANS_FFINVERT (ans's
// find-first takes the highest context), ANS_FETSLICE (fet_rel's lane mask
// from the next slice), ANS_CX0LATE (the cancel's 0 queued behind its
// count), ANS_KILLKEEP (the kill leaves its entries in the FIFO),
// ANS_ACKSTAYS (kill_ack does not fall as the next kill acts).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK syu_core_clk
`define CCV_RST rst_r01h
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
  localparam int QD = 2 * CD,                              // the cru FIFO: 8
  localparam int QW = $clog2(QD + 1),                      // 4
  localparam int FW = QW + 2                               // cfree, signed: -12 .. 4
) (
  input  logic                  syu_core_clk,
  input  logic                  rst_n,
  // Leads, a cycle ahead (other modules' flops, and the kill's valid).
  input  logic                  xl_cb01h,      // bar's X holds a report that changes a context
  input  logic                  ol_cb01h,      // front's O1 holds an op
  input  logic                  cl_cb01h,      // bar's C1 holds a completion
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
  logic [3:0]          ok_q_cb03h;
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

  // ---- A: the wins, from every slice's flops (S6, S15, S16) ----
  logic [NW-1:0] eooe_cb03h, efet_cb03h, erdy_cb03h, ecx_cb03h;
  assign eooe_cb03h = cooe_cb03h & ~wdr_cb03h & ~kh_cb02h;
  assign efet_cb03h = cfet_cb03h & ~wdr_cb03h & ~kh_cb02h;
  assign erdy_cb03h = crdy_cb03h & ~wdr_cb03h & ~kh_cb02h;
  assign ecx_cb03h  = ccx_cb03h & ~wdx_cb03h;
  // Each channel's first: the context with none below it set, an OR tree a
  // bit as the slices' (ANS_FFINVERT: none above).
  logic [NW-1:0] fooe_cb03h, ffet_cb03h, frdy_cb03h, fcx_cb03h;
  always_comb
    for (int i = 0; i < NW; i++) begin
      logic [NW-1:0] lo;
`ifdef CCV_MUT_ANS_FFINVERT
      lo = ~((NW'(2) << i) - NW'(1));
`else
      lo = (NW'(1) << i) - NW'(1);
`endif
      fooe_cb03h[i] = eooe_cb03h[i] && !(|(eooe_cb03h & lo));
      ffet_cb03h[i] = efet_cb03h[i] && !(|(efet_cb03h & lo));
      frdy_cb03h[i] = erdy_cb03h[i] && !(|(erdy_cb03h & lo));
      fcx_cb03h[i]  = ecx_cb03h[i] && !(|(ecx_cb03h & lo));
    end
  // Their warps, each an OR of the one-hot's indices.
  logic [WW-1:0] wooe_cb03h, wfet_cb03h, wrdy_cb03h, wcxw_cb03h;
  always_comb begin
    logic [WW-1:0] a, b, c, d;
    a = '0; b = '0; c = '0; d = '0;
    for (int i = 0; i < NW; i++) begin
      a = a | (WW'(i) & {WW{fooe_cb03h[i]}});
      b = b | (WW'(i) & {WW{ffet_cb03h[i]}});
      c = c | (WW'(i) & {WW{frdy_cb03h[i]}});
      d = d | (WW'(i) & {WW{fcx_cb03h[i]}});
    end
    wooe_cb03h = a;
    wfet_cb03h = b;
    wrdy_cb03h = c;
    wcxw_cb03h = d;
  end
  logic cxok_q_cb03h;
  // The cancel's winner, the context that clears its cancel-pending.
  logic [NW-1:0] wcx_cb03h;
  assign wcx_cb03h = fcx_cb03h & {NW{cxok_q_cb03h}};

  // ---- The cru FIFO ----
  logic [QD-1:0]    qv_q_cb03h;          // valid, a thermometer
  logic [QD*WW-1:0] qw_q_cb03h;          // each entry's context, entry i at [WW*i +: WW]
  logic [QD*WC-1:0] qc_q_cb03h;          // its count (0: the cancel), at [WC*i +: WC]
  // The entries the kill leaves, and the oldest of them.
  logic [QD-1:0] qk_cb03h, ev_cb03h, fp_cb03h;
  always_comb
    for (int i = 0; i < QD; i++) begin
`ifdef CCV_MUT_ANS_KILLKEEP
      qk_cb03h[i] = 1'b0;
`else
      qk_cb03h[i] = kh_cb02h[qw_q_cb03h[WW*i +: WW]];
`endif
      ev_cb03h[i] = qv_q_cb03h[i] && !qk_cb03h[i];
    end
  always_comb
    for (int i = 0; i < QD; i++)
      fp_cb03h[i] = ev_cb03h[i] && !(|(ev_cb03h & ((QD'(1) << i) - QD'(1))));
  logic qany_cb03h;
  assign qany_cb03h = |ev_cb03h;

  // ---- The ends ----
  logic [3:0] want_cb03h, go_cb03h;
  assign want_cb03h[KO] = |eooe_cb03h;
  assign want_cb03h[KF] = |efet_cb03h;
  assign want_cb03h[KR] = |erdy_cb03h;
  assign want_cb03h[KC] = qany_cb03h || ((|ecx_cb03h) && cxok_q_cb03h);
  logic pop_cb03h;   // the oldest kept entry goes
  assign pop_cb03h = go_cb03h[KC] && qany_cb03h;

  // The payloads, registered as each channel wins (the end loads them a
  // cycle later), under the leads' enable and the end's ok (a send needs
  // it: a candidate held on its credit does not reload the register).
  logic                 anyr_q_cb03h, anyx_q_cb03h, ld1_q_cb02h, ld_q_cb03h;
  logic                 prel_en_cb03h, pfet_en_cb03h, por_en_cb03h, pcru_en_cb03h;
  logic [WW-1:0]        pooe_q_cb03h, prdy_q_cb03h;
  logic [WW+NL-1:0]     pfet_q_cb03h;    // {warp, lanes}
  logic [WW+WC-1:0]     pcru_q_cb03h;    // {warp, count}
  logic [NL-1:0]        mask_cb03h;      // fet_rel's lanes: the winner's pending
  logic [NW-1:0]        fsel_cb03h;
`ifdef CCV_MUT_ANS_FETSLICE
  assign fsel_cb03h = {ffet_cb03h[NW-2:0], ffet_cb03h[NW-1]};
`else
  assign fsel_cb03h = ffet_cb03h;
`endif
  always_comb begin
    logic [NL-1:0] m;
    m = '0;
    for (int c = 0; c < NW; c++) m = m | (pend_cb03h[NL*c +: NL] & {NL{fsel_cb03h[c]}});
    mask_cb03h = m;
  end
  logic [WW-1:0] hw_cb03h;   // the popped entry
  logic [WC-1:0] hc_cb03h;
  always_comb begin
    logic [WW-1:0] w;
    logic [WC-1:0] n;
    w = '0;
    n = '0;
    for (int i = 0; i < QD; i++) begin
      w = w | (qw_q_cb03h[WW*i +: WW] & {WW{fp_cb03h[i]}});
      n = n | (qc_q_cb03h[WC*i +: WC] & {WC{fp_cb03h[i]}});
    end
    hw_cb03h = w;
    hc_cb03h = n;
  end
  assign prel_en_cb03h = anyr_q_cb03h | ld_q_cb03h;
  assign pfet_en_cb03h = prel_en_cb03h & ok_q_cb03h[KF];
  assign por_en_cb03h  = prel_en_cb03h & (ok_q_cb03h[KO] | ok_q_cb03h[KR]);
  assign pcru_en_cb03h = (anyx_q_cb03h | ld_q_cb03h | qv_q_cb03h[0]) & ok_q_cb03h[KC];
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h)           pfet_q_cb03h <= '0;
    else if (pfet_en_cb03h) pfet_q_cb03h <= {wfet_cb03h, mask_cb03h};
  end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      pooe_q_cb03h <= '0;
      prdy_q_cb03h <= '0;
    end else if (por_en_cb03h) begin
      pooe_q_cb03h <= wooe_cb03h;
      prdy_q_cb03h <= wrdy_cb03h;
    end
  end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h)           pcru_q_cb03h <= '0;
    else if (pcru_en_cb03h) pcru_q_cb03h <= qany_cb03h ? {hw_cb03h, hc_cb03h} : {wcxw_cb03h, WC'(0)};
  end

  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CD), .AVAIL("REG_LATE"), .PAY_W(WW)) u_ooe (
    .clk(syu_core_clk), .rst_n(rst_cb01h_n), .want(want_cb03h[KO]), .stall(stall_cb02h[KO]),
    .credit_in(credit_cb02h[KO]), .refund_n(1'b0), .lead_d(1'b0), .pay_d(pooe_q_cb03h),
    .go(go_cb03h[KO]), .valid_o(vld_cb03h[KO]), .lead_o(), .pay_o(ooe_p_o),
    .count_q(cnt_cb03h[CW*KO +: CW]), .thr_q());
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CD), .AVAIL("REG_LATE"), .PAY_W(WW + NL)) u_fet (
    .clk(syu_core_clk), .rst_n(rst_cb01h_n), .want(want_cb03h[KF]), .stall(stall_cb02h[KF]),
    .credit_in(credit_cb02h[KF]), .refund_n(1'b0), .lead_d(1'b0), .pay_d(pfet_q_cb03h),
    .go(go_cb03h[KF]), .valid_o(vld_cb03h[KF]), .lead_o(), .pay_o(fet_p_o),
    .count_q(cnt_cb03h[CW*KF +: CW]), .thr_q());
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CD), .AVAIL("REG_LATE"), .PAY_W(WW)) u_rdy (
    .clk(syu_core_clk), .rst_n(rst_cb01h_n), .want(want_cb03h[KR]), .stall(stall_cb02h[KR]),
    .credit_in(credit_cb02h[KR]), .refund_n(1'b0), .lead_d(1'b0), .pay_d(prdy_q_cb03h),
    .go(go_cb03h[KR]), .valid_o(vld_cb03h[KR]), .lead_o(), .pay_o(rau_p_o),
    .count_q(cnt_cb03h[CW*KR +: CW]), .thr_q());
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CD), .AVAIL("REG_LATE"), .PAY_W(WW + WC)) u_cru (
    .clk(syu_core_clk), .rst_n(rst_cb01h_n), .want(want_cb03h[KC]), .stall(stall_cb02h[KC]),
    .credit_in(credit_cb02h[KC]), .refund_n(1'b0), .lead_d(1'b0), .pay_d(pcru_q_cb03h),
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
  // Its cancel still pending: not won by now (a won-deferred flop), nor
  // this cycle.
  assign mcp_cb03h  = |(mt_cb02h & ccx_cb03h & ~wdx_cb03h & ~wcx_cb03h);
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

  // The FIFO's next state: the kept entries close up, the push behind them.
  logic [QD-1:0]    keep_cb03h;
  logic [QD*QW-1:0] pos_cb03h;    // a kept entry's place, at [QW*i +: QW]: the kept entries before it
  logic [QW-1:0]    nk_cb03h;     // the kept entries
  always_comb
    for (int i = 0; i < QD; i++) keep_cb03h[i] = ev_cb03h[i] && !(pop_cb03h && fp_cb03h[i]);
  always_comb begin
    logic [QW-1:0] n;
    n = '0;
    for (int i = 0; i < QD; i++) begin
      pos_cb03h[QW*i +: QW] = n;
      n = n + QW'(keep_cb03h[i]);
    end
    nk_cb03h = n;
  end
  // The pushed entries: the count at nk, or the 0 at nk and the count at nk + 1.
  logic [QW-1:0] pc_cb03h;   // the count's place
  logic [QW:0]   qn_n_cb03h;
  assign pc_cb03h   = nk_cb03h + QW'(push0_cb03h);
  assign qn_n_cb03h = (QW+1)'(nk_cb03h) + (QW+1)'(push_cb03h) + (QW+1)'(push0_cb03h);
  logic [QD-1:0]    nqv_cb03h;
  logic [QD*WW-1:0] nqw_cb03h;
  logic [QD*WC-1:0] nqc_cb03h;
  always_comb
    for (int j = 0; j < QD; j++) begin
      logic pz, pn;   // entry j takes the pushed 0, the pushed count
      logic [WW-1:0] w;
      logic [WC-1:0] n;
`ifdef CCV_MUT_ANS_CX0LATE
      pz = push0_cb03h && QW'(j) == nk_cb03h + QW'(1);
      pn = push_cb03h && QW'(j) == nk_cb03h;
`else
      pz = push0_cb03h && QW'(j) == nk_cb03h;
      pn = push_cb03h && QW'(j) == pc_cb03h;
`endif
      nqv_cb03h[j] = (QW+1)'(j) < qn_n_cb03h;
      w = mw_cb02h & {WW{pz | pn}};
      n = mcnt_cb02h & {WC{pn}};
      for (int i = j; i < QD; i++)
        if (keep_cb03h[i] && pos_cb03h[QW*i +: QW] == QW'(j)) begin
          w = w | qw_q_cb03h[WW*i +: WW];
          n = n | qc_q_cb03h[WC*i +: WC];
        end
      nqw_cb03h[WW*j +: WW] = w;
      nqc_cb03h[WC*j +: WC] = n;
    end
  // Written under bar's X lead (a reserving report reaches M next cycle),
  // a pop's chance, or the kill (S16).
  logic pl_q_cb03h, fifo_en_cb03h;
  assign fifo_en_cb03h = pl_q_cb03h | (qv_q_cb03h[0] & (ok_q_cb03h[KC] | kq_q_cb02h));
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      qv_q_cb03h <= '0;
      qw_q_cb03h <= '0;
      qc_q_cb03h <= '0;
    end else if (fifo_en_cb03h) begin
      qv_q_cb03h <= nqv_cb03h;
      qw_q_cb03h <= nqw_cb03h;
      qc_q_cb03h <= nqc_cb03h;
    end
  end

  // ---- The reservation, cfree and the cancel's credit ----
  logic [CW-1:0]  rsv_q_cb03h;
  logic [CW+1:0]  rsv_n_cb03h;          // a bit of headroom each way, for the assertion
  logic           mres_cb02h, xdec_cb02h;
  assign mres_cb02h = (|mt_cb02h) && ((mkn_cb02h && anz_cb02h) || mkm_cb02h);   // killed or not
  assign xdec_cb02h = |(xr_cb02h & kh_cb02h);
  assign rsv_n_cb03h = (CW+2)'(rsv_q_cb03h) + (CW+2)'(frsv_cb02h) - (CW+2)'(mres_cb02h) - (CW+2)'(xdec_cb02h);
  // Next cycle's credits on cru_wait: its count less this cycle's send.
  logic signed [FW-1:0] crv_n_cb03h, cfree_n_cb03h;
  logic                 cxok_n_cb03h;
  assign crv_n_cb03h   = FW'(cnt_n_cb03h[(CW+1)*KC +: CW+1]) - FW'(go_cb03h[KC]);
  assign cfree_n_cb03h = crv_n_cb03h - FW'(qn_n_cb03h) - FW'(rsv_n_cb03h[CW-1:0]);
  assign cxok_n_cb03h  = qn_n_cb03h == '0 && ok_n_cb03h[KC] &&
                         crv_n_cb03h > FW'(rsv_n_cb03h[CW-1:0]) + FW'(1);
  logic signed [FW-1:0] cfree_q_cb03h;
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

  // ---- The leads (the payload registers' enable) ----
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      anyr_q_cb03h <= 1'b0;
      anyx_q_cb03h <= 1'b0;
      ld1_q_cb02h  <= 1'b0;
      ld_q_cb03h   <= 1'b0;
      pl_q_cb03h   <= 1'b0;
    end else begin
      anyr_q_cb03h <= |(cfet_cb03h | cooe_cb03h | crdy_cb03h);
      anyx_q_cb03h <= |ccx_cb03h;
      ld1_q_cb02h  <= xl_cb01h | ol_cb01h | cl_cb01h | kv_cb01h;
      ld_q_cb03h   <= ld1_q_cb02h | (|wdr_cb03h) | (|wdx_cb03h) | (|tw_cb03h) | (|mw_cb03h);
      pl_q_cb03h   <= |xr_cb02h;
    end
  end

  // ---- kill_ack (killCheck) ----
  logic          ack_q_cb03h, kpend_q_cb03h, quiet_cb03h, held_cb02h, kgrp_en_cb03h, ack_n_cb03h;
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
  // A win only under the payload registers' enable: the leads cover it.
  `CCV_ASSERT(syu_ans_win_enabled, !((go_cb03h[KO] || go_cb03h[KR]) && !por_en_cb03h) &&
                                   !(go_cb03h[KF] && !pfet_en_cb03h))
  `CCV_ASSERT(syu_ans_cru_enabled, !(go_cb03h[KC] && !pcru_en_cb03h))
  // The FIFO changes only under its enable, and never overflows.
  `CCV_ASSERT(syu_ans_fifo_enabled, !(!fifo_en_cb03h && (push_cb03h || pop_cb03h || (|(qv_q_cb03h & qk_cb03h)))))
  `CCV_ASSERT(syu_ans_fifo_bound, qn_n_cb03h <= (QW+1)'(QD))
  // The reservation stays within the credits.
  `CCV_ASSERT(syu_ans_rsv_range, !rsv_n_cb03h[CW+1] && rsv_n_cb03h <= (CW+2)'(CD))
  // No receiver stalls a win (a slice clears on it).
  `CCV_ASSERT(syu_ans_no_stall, !(|(stall_cb02h & want_cb03h & ok_q_cb03h)))
  // A cancel only from an empty FIFO; M's record is one context.
  `CCV_ASSERT(syu_ans_cancel_empty, !(cxok_q_cb03h && (|qv_q_cb03h)))
  `CCV_ASSERT(syu_ans_mt_onehot, $onehot0(mt_cb02h))
  // No answer to a masked context leaves while the kill waits for quiet:
  // why kill_ack needs no wait on the link (the header).
  `CCV_ASSERT(syu_ans_no_masked_send, !(kpend_q_cb03h && ((vld_cb03h[KO] && km_q_cb03h[pooe_q_cb03h]) ||
                                         (vld_cb03h[KF] && km_q_cb03h[pfet_q_cb03h[WW+NL-1:NL]]) ||
                                         (vld_cb03h[KR] && km_q_cb03h[prdy_q_cb03h]))))
  `CCV_ASSERT_KNOWN(syu_ans_kv_known, kv_cb01h)

endmodule
`undef CCV_CLK
`undef CCV_RST
