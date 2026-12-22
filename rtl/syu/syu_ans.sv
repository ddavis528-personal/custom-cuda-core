//===-- syu_ans.sv - SYU: stage A's channels, the cru FIFO, kill_ack -------===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 118): S14 (partition and timing, P5), S16
//       (syu_ans, SI-13's ruling) and SI-14's amendments.
// Model: sim/syu/syu_core.cpp: stageA()'s sends and the cru pop, cruSend()
//       and mTimed()'s push, the reservation (stageD's reserve, mTimed()'s
//       and kill()'s releases), cancelRoom(), killCheck(), the kill's voids
//       (kvoid_now_, a cycle late) and Core::cycle's ends.
//
// One instance. It holds no state of a context and decides no winner
// (SI-13's ruling): the slices' find-first picks each channel's winner
// under the same credit flop. ans's want for a channel is the OR over the
// slices of a candidate that is not clocked this cycle (P5: ev, the
// won-deferred pair and the wake bits, every slice's flops), and go is
// want and the end's ok (P15: the stall leaves go; SYU's receivers never
// stall it).
//
// The ends (SI-14 (1)): each is a ccv_common_cr_cnt, as miu_out's. go goes
// into ans's own valid flop (vld, with a kept copy for the port), which
// spends the counter the cycle after. Each credit lands straight in a
// flop (crq, P15: PCA's form, AR 569), the counter's credit_in, so the
// counter is a credit behind: the credits held are its count and crq.
// ok, ans's own, is the counter's ok as SI-14 (1) had it (next >= 2, or
// next == 1 and ok clear, from a next count with the credit in): oka, a
// register formed from the counter's thresholds (count >= 1, 2, 3), crq
// and the spend, takes the next count with no credit landing, and ok is
// oka or crq (a landed credit is always free: with the count after the
// spend at 0, ok was clear). So a credit is free the cycle after it
// lands, as before, with no logic before its flop. The slices' credit terms (can)
// are the same ok (SI-14 (2)): a win is a candidate under can. The
// stalls reach no logic (P15; the receivers of SYU's four channels never
// stall, RCU's convention): under CCV_CHECK each lands in a flop that
// assertion no_stall reads beside the valid. Each payload register is
// ans's own, loaded on its valid flop the cycle after go: under P5 a win
// is never in a cycle its slice is clocked, so the cycle after it the
// winner's won-deferred flop is set (a one-hot: wdr for the rel channels,
// wdx for the cancel) and its candidate and pend flops still hold what it
// sent. ans muxes the payload from them: wdr & cooe for ooe_rel, wdr &
// cfet for fet_rel (its pend is the lane mask), wdr & crdy for rau_ready,
// wdx for the cancel; the payload leaves a cycle after its valid.
//
// The cru FIFO (S8, S16): queued counts and 0s. M pushes a timed wait's
// count (cruSend: a nanowait with aux non-zero, an armed mwait, no wake
// pending; the count aux, or CCV_MWAIT_BOUND for an mwait of aux 0), with
// its context's 0 ahead of it while the context's cancel is pending. Its
// entries sit in 9 slots with a 9-slot age matrix (SI-14 (5)): M's data
// goes into the two lowest free slots every cycle (their selects ans's own
// flops), and a push marks them valid and younger than every entry; the
// pop sends the oldest entry, and the kill voids the entries of its mask
// as it acts. The pop waits out the kill's cycle (P5, the model's stageA)
// and runs under the valid flop (SI-14 (4)): the oldest slot, flopped
// one-hot with the FIFO, is the sent entry's; the cycle after go its
// payload is read from that slot, which clears as it is read and is free
// to that cycle's push. The model holds at most 8 entries after a cycle
// (D's reservation), and the slot leaving is a ninth, so 9 slots.
//
// cfree (front's count of cru_wait credits less the queued and reserved)
// and cxok (the cancel's credit: the FIFO empty after the cycle, the cru
// end's ok, and cfree past one): cfree's flop plus the cycle's change,
// made from the flops as eight sums (cfree, last cycle's voids and -4 ..
// 3) and picked by a chain of 2:1 stages, one a term, in the order the
// terms arrive (M's push last). The kill's voids reach cfree and cxok a
// cycle late, from their flop (SI-14 (3), the model's rule): their count
// is a carry-save tree into that flop. D's reservation is front's take
// flop (frsv), a cycle after D's take, and M's and a killed X's release
// are this cycle's terms; ans keeps no count of the reserved (the bench
// does), only its changes, in cfree. cxok's credit term is cfree's next
// value at 2 or more: with the queue empty, that is next cycle's credits
// less the reserved, and ans cannot see D's take of last cycle, which the
// model's count already holds (cancelRoom(): exact after a cycle D
// reserved, one credit short after any other).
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
// Clock gating (S16, SI-14 (6)): every gate's enable from ans's own flops
// (CG-5). The FIFO's slots, its age matrix, the pop's slot and the kill's
// voids are written under bar's X lead (a reserving report in X reaches M
// next cycle), a pop's chance (an entry and the end's ok), the kill with
// an entry, a pop last cycle or voids to count. kill_ack's flops sit under
// the kill's flop and its pending. fet_rel's payload has its own gate;
// ooe_rel's and rau_ready's (5 flops each) share cru_wait's, each field
// holding when its channel did not send. The flops that follow a credit's
// arrival, an input, are written every cycle and take credit waivers
// (rtl/cg-waivers.json, re:SI-14 (6)): ok, cfree and its copy, cxok, and
// the counters' count and thresholds. The reset, the kill's flop, the
// push lead and the valid flops and their copies fit the module's
// allowance.
//
// qsc (S19): the clock gate's quiesced, a keep flop to ccv_syu's
// ccv_common_clk and the CSR header's STATUS idle. Set when, as the cycle
// ends, nothing is in flight or owed: front's and bar's busy flops low
// (each a cycle behind its module), no message landing on either channel
// (the wrapper's valids, so qsc drops the cycle after a capture, as the
// gate's contract asks), no kill landing, acting or waiting for its ack,
// the cru FIFO empty and no send under way, every outbound credit home,
// and no slice with a candidate, a won-deferred clear, a cancel pending, a
// wake bit or an event (ev). A context waiting at a barrier, armed or with
// pending lanes, is idle: SYU sleeps while its warps wait.
//
// Mutations (CCV_MUT_*, the bench's controls only): ANS_SELSWAP (ooe_rel's
// payload from the rau_ready winner's select), ANS_FETSLICE (fet_rel's lane
// mask from the next slice), ANS_CX0LATE (the cancel's 0 younger than its
// count), ANS_KILLKEEP (the kill leaves its entries in the FIFO),
// ANS_KILLPOP (the pop does not wait out the kill's cycle), ANS_ACKSTAYS
// (kill_ack does not fall as the next kill acts), ANS_NOLAG (the kill's
// voids reach cfree in the kill's own cycle), ANS_NOFRSV (cfree leaves out
// D's reservation, frsv: front's cru test without its own term then
// over-admits; ccv_syu's bench, SI-29 (2)), TOP_QSC_NOWAKEBIT (qsc
// ignores the slices' wake bits: S19's control, for ccv_syu's bench too),
// ANS_NOCRQ (a landed credit is not free until the counter holds it) and
// ANS_NOCXB (nor for the cancel), P15's.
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
  localparam int FW = QW + 2                               // cfree, signed: -12 .. 4
) (
  input  logic                  syu_core_clk,
  input  logic                  rst_n,
  // Leads, a cycle ahead (other modules' flops, and the kill's valid).
  input  logic                  kv_cb01h,      // kill_valid (ccv_syu's capture flop, S19)
  input  logic                  bv_cb01h,      // a report lands at front (the wrapper's valid)
  input  logic                  ov_cb01h,      // an op lands at front
  input  logic                  fbusy_cb02h,   // front's busy flop (S19)
  input  logic                  bbusy_cb02h,   // bar's (cnt's)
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
  // To the slices and front: flops, or ok's form from flops (P15).
  // can = cana | cancr and cxok = cxa | (cxcr & cxb), each slice's (P15).
  output logic [2:0]            cana_o_cb03h,  // oka's copy: [0] ooe_rel [1] fet_rel [2] rau_ready
  output logic [2:0]            cancr_o_cb03h, // crq's copy, the same ends
  output logic                  cxa_o_cb03h,
  output logic                  cxb_o_cb03h,
  output logic                  cxcr_o_cb03h,  // cru_wait's crq copy
  output logic                  kq_o_cb02h,    // the kill acts this cycle (kq's copy)
  output logic signed [FW-1:0]  cfree_o_cb03h, // cfree, a cru_wait credit behind (P15)
  output logic                  cfcr_o_cb03h,  // that credit: cru_wait's crq
  // The ports.
  output logic                  ooe_v_o_cb03h,
  output logic [WW-1:0]         ooe_p_o_cb04h,       // ccv_syu_ooe_rel_t: warp_id
  output logic                  fet_v_o_cb03h,
  output logic [WW+NL-1:0]      fet_p_o_cb04h,       // ccv_syu_fet_rel_t: {warp_id, lane_mask}
  output logic                  rau_v_o_cb03h,
  output logic [WW-1:0]         rau_p_o_cb04h,       // ccv_syu_rau_ready_t: warp_id
  output logic                  cru_v_o_cb03h,
  output logic [WW+WC-1:0]      cru_p_o_cb04h,       // ccv_syu_cru_wait_t: {warp_id, wait_count}
  output logic                  kill_ack_o_cb03h,
  output logic [1:0]            kill_ack_epoch_o_cb03h,
  // ccv_syu's clock gate and STATUS idle (S19).
  output logic                  qsc_o_cb03h
`ifdef CCV_CHECK
  // Read only by ccv_syu's syu_top_cru_room (SI-29 (2), SA's (a), as
  // ooe_freelist's check ports): no design port, so synthesis sees none.
  ,
  output logic [QW-1:0]         cqn_o_cb03h          // the cru FIFO's entries as the model counts them
`endif
);

  localparam int KO = 0, KF = 1, KR = 2, KC = 3;   // the ends

  // ---- Reset (RST-1) ----
  logic rst_cb01h_n;
  always_ff @(posedge syu_core_clk) rst_cb01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cb01h_n;

  if (QS != 9 || QW != 4) begin : g_chk
    $error("syu_ans: the FIFO's %0d slots; the kill's count (nk) is written for 9", QS);
  end

  // ---- The kill this cycle (P4) ----
  // kq, and its copy for the slices (kq_o: one flop for all 32, so none
  // holds its own; NGD-7).
  (* keep *) logic kq_q_cb02h;
  (* keep *) logic kq_k_cb02h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      kq_q_cb02h <= 1'b0;
      kq_k_cb02h <= 1'b0;
    end else begin
      kq_q_cb02h <= kv_cb01h;
      kq_k_cb02h <= kv_cb01h;
    end
  end

  // ---- The ends: ccv_common_cr_cnt, ans's valid flops (SI-14 (1)) ----
  // Each credit lands in crq (P15, PCA's form: straight into a flop), and
  // crq is the counter's credit_in (LATE_COUNT 1, REG_LATE): its spend is
  // ans's valid flop, last cycle's go; its thresholds (thr_q, its own
  // flops, which leave at 0) are count >= 1, 2, 3. The credits held are
  // the count and crq. ok is SI-14 (1)'s, the end's ok_q from the next
  // count with the credit in: next >= 2, or next == 1 and ok clear
  // (ccv_common_cr_nxt). Its register, oka, takes next without the credit
  // now landing, and ok = oka | crq: with one landing, next + 1 >= 2 or
  // next + 1 == 1 with ok clear, and next == 0 only with ok clear (the
  // count after a send in flight at 0 means ok was clear for it; a count
  // of 0 with none means ok was), so a landed credit is free (assertion
  // crq_free). ok drives go; can is the same from the outputs' own copies
  // (NGD-7). crq is written every cycle from an input,
  // so it, the ok registers and their copies are on the credit waiver
  // (re:SI-14 (6)).
  localparam int NT = 3;                        // the thresholds: count >= 1, 2, 3
  localparam logic [NT*16-1:0] THR = {16'd3, 16'd2, 16'd1};
  (* keep *) logic [3:0] crq_q_cb03h;           // each end's credit, landed last cycle
  (* keep *) logic [3:0] oka_q_cb03h;           // ok's register: go's
  (* keep *) logic [2:0] crq_k_cb03h, oka_k_cb03h;   // can_o's own copies (NGD-7, TI-958)
  (* keep *) logic       crq_x_cb03h;           // cru_wait's crq: cxok_o's and cfcr_o's copy
  (* keep *) logic [3:0] vld_cb03h;             // each end's valid flop
  logic [3:0]          ok_cb03h;                // each end's ok
  logic [4*NT-1:0]     thr_cb03h;               // end k's count >= j + 1 at [NT*k + j]
  logic [4*CW-1:0]     cnt_cb03h;               // each end's count_q, at [CW*k +: CW] (qsc's: a credit away)
  logic [3:0]          oka_n_cb03h, zl_cb03h;   // zl: next == 0 (crq_free's)
`ifdef CCV_MUT_ANS_NOCRQ
  assign ok_cb03h = oka_q_cb03h;                 // mutant: a landed credit not free until counted
`else
  assign ok_cb03h = oka_q_cb03h | crq_q_cb03h;
`endif
  always_comb
    for (int k = 0; k < 4; k++) begin
      logic t1, t2, t3, up, dn, ge2, eq1;
      t1 = thr_cb03h[NT*k];
      t2 = thr_cb03h[NT*k + 1];
      t3 = thr_cb03h[NT*k + 2];
      up = crq_q_cb03h[k] && !vld_cb03h[k];     // the counter's next = count + 1
      dn = !crq_q_cb03h[k] && vld_cb03h[k];     // next = count - 1
      ge2 = up ? t1 : (dn ? t3 : t2);
      eq1 = up ? !t1 : (dn ? (t2 && !t3) : (t1 && !t2));
      zl_cb03h[k] = !up && (dn ? !t2 : !t1);
      oka_n_cb03h[k] = ge2 || (eq1 && !ok_cb03h[k]);   // next, no credit landing
    end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      crq_q_cb03h <= '0;
      oka_q_cb03h <= '1;
      crq_k_cb03h <= '0;
      oka_k_cb03h <= '1;
      crq_x_cb03h <= 1'b0;
    end else begin
      crq_q_cb03h <= credit_cb02h;
      oka_q_cb03h <= oka_n_cb03h;
      crq_k_cb03h <= credit_cb02h[2:0];
      oka_k_cb03h <= oka_n_cb03h[2:0];
      crq_x_cb03h <= credit_cb02h[KC];
    end
  end
  for (genvar k = 0; k < 4; k++) begin : g_cnt
    logic ok_unused_cb03h;
    ccv_common_cr_cnt #(
      .DEPTH(CD), .SPEND_W(1), .CRED_W(1), .NTHR(NT), .THRESH(THR), .LATE_COUNT(1'b1)
    ) u_cnt (
      .clk      (syu_core_clk),
      .rst_n    (rst_cb01h_n),
      .spend_n  (vld_cb03h[k]),
      .credit_in(crq_q_cb03h[k]),
      .refund_n (1'b0),
      .count_q  (cnt_cb03h[CW*k +: CW]),
      .thr_q    (thr_cb03h[NT*k +: NT]),
      .ok_q     (ok_unused_cb03h)
    );
  end
`ifdef CCV_CHECK
  // The stalls, each straight into a flop, read only by no_stall (P15).
  logic [3:0] stq_q_cb03h;
  always_ff @(posedge syu_core_clk) stq_q_cb03h <= stall_cb02h;
`endif

  // ---- A: some slice wins (S16: ans decides no winner) ----
  // P5: a slice clocked this cycle is no candidate (the slices' own mask).
  logic [NW-1:0] bz_cb03h;
  assign bz_cb03h = ev_cb02h | wdr_cb03h | wdx_cb03h | tw_cb03h | mw_cb03h;
  // cxok: its registers without the cru_wait credit now landing (cxa) and
  // with it (cxb), and cxok = cxa | (crq & cxb).
  (* keep *) logic cxa_q_cb03h, cxb_q_cb03h;
  (* keep *) logic cxa_k_cb03h, cxb_k_cb03h;   // cxok_o's own copies (NGD-7, TI-958)
  logic cxok_q_cb03h;
  assign cxok_q_cb03h = cxa_q_cb03h | (crq_q_cb03h[KC] & cxb_q_cb03h);
  logic [QS-1:0] qv_q_cb03h;   // the FIFO's slots: valid
  logic [3:0] want_cb03h, go_cb03h;
  assign want_cb03h[KO] = |(cooe_cb03h & ~bz_cb03h);
  assign want_cb03h[KF] = |(cfet_cb03h & ~bz_cb03h);
  assign want_cb03h[KR] = |(crdy_cb03h & ~bz_cb03h);
  // The pop runs under the send's flop (S16): an entry sent at go leaves
  // its slot the cycle after, as its payload is read (px, at slot pi), so
  // the queue as the model counts it is the valid slots but that one.
  logic          px_q_cb03h;         // last cycle's cru send was a pop
  logic [QS-1:0] ph_q_cb03h;         // its slot, one-hot (the oldest as that cycle started)
  logic [QS-1:0] pm_cb03h, qe_cb03h;
  always_comb
    for (int i = 0; i < QS; i++) pm_cb03h[i] = px_q_cb03h && ph_q_cb03h[i];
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
  // The sent entry, the cycle after go, from its slot before it clears.
  logic [WW-1:0] hw_cb03h;
  logic [WC-1:0] hc_cb03h;
  always_comb begin
    logic [WW-1:0] w;
    logic [WC-1:0] n;
    w = '0;
    n = '0;
    for (int i = 0; i < QS; i++) begin
      w = w | (qw_q_cb03h[WW*i +: WW] & {WW{ph_q_cb03h[i]}});
      n = n | (qc_q_cb03h[WC*i +: WC] & {WC{ph_q_cb03h[i]}});
    end
    hw_cb03h = w;
    hc_cb03h = n;
  end
  // cru's payload: the cancel's 0 (a won-deferred cancel) or the popped entry.
  logic [WW+WC-1:0] pcru_cb03h;
  assign pcru_cb03h = (|wdx_cb03h) ? {pcx_cb03h, WC'(0)} : {hw_cb03h, hc_cb03h};

  // go (ccv_common_cr_go's REG form): want and ok, into ans's valid flop
  // (P15: no stall); the payload register loads under it, the cycle after
  // go (SI-14 (1), a no_flop end's convention).
  assign go_cb03h = want_cb03h & ok_cb03h;
  // The valid and the ports' kept copy (NGD-7: the counter's spend takes
  // the valid past the outputs' required 12).
  (* keep *) logic [3:0] vld_k_cb03h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      vld_cb03h   <= '0;
      vld_k_cb03h <= '0;
    end else begin
      vld_cb03h   <= go_cb03h;
      vld_k_cb03h <= go_cb03h;
    end
  end
  logic [WW-1:0]    po_q_cb04h, pr_q_cb04h;
  logic [WW+NL-1:0] pf_q_cb04h;
  logic [WW+WC-1:0] pc_q_cb04h;
  // The payload registers, loaded on their valid flops: fet's its own gate;
  // ooe_rel's and rau_ready's warps (5 each, too few for a gate of their
  // own, CG-4) share cru_wait's gate, each field holding when its own
  // channel did not send (AND-OR, CG-5).
  logic po_v_cb03h, pr_v_cb03h, pc_v_cb03h, pf_en_cb03h, pc_en_cb03h;
  assign po_v_cb03h  = vld_cb03h[KO];
  assign pr_v_cb03h  = vld_cb03h[KR];
  assign pc_v_cb03h  = vld_cb03h[KC];
  assign pf_en_cb03h = vld_cb03h[KF];
  assign pc_en_cb03h = po_v_cb03h | pr_v_cb03h | pc_v_cb03h;
  always_ff @(posedge syu_core_clk)
    if (pc_en_cb03h) begin
      po_q_cb04h <= (pooe_cb03h & {WW{po_v_cb03h}}) | (po_q_cb04h & {WW{!po_v_cb03h}});
      pr_q_cb04h <= (prdy_cb03h & {WW{pr_v_cb03h}}) | (pr_q_cb04h & {WW{!pr_v_cb03h}});
      pc_q_cb04h <= (pcru_cb03h & {(WW+WC){pc_v_cb03h}}) | (pc_q_cb04h & {(WW+WC){!pc_v_cb03h}});
    end
  always_ff @(posedge syu_core_clk) if (pf_en_cb03h) pf_q_cb04h <= {pfet_cb03h, mask_cb03h};
  assign ooe_p_o_cb04h = po_q_cb04h;
  assign fet_p_o_cb04h = pf_q_cb04h;
  assign rau_p_o_cb04h = pr_q_cb04h;
  assign cru_p_o_cb04h = pc_q_cb04h;
  assign ooe_v_o_cb03h = vld_k_cb03h[KO];
  assign fet_v_o_cb03h = vld_k_cb03h[KF];
  assign rau_v_o_cb03h = vld_k_cb03h[KR];
  assign cru_v_o_cb03h = vld_k_cb03h[KC];

  // ---- M's push (cruSend, mTimed) ----
  // The record's context, not taken by this cycle's kill; its flags from
  // the slices' flops (R4: nothing before M touches them).
  logic          mv_cb02h, anz_cb02h, mwp_cb03h, marm_cb03h, mcp_cb03h;
  logic          push_cb03h, push0_cb03h;
  logic [WW-1:0] mw_cb02h;
  logic [WC-1:0] mcnt_cb02h;
  assign mv_cb02h   = kq_q_cb02h ? (|(mt_cb02h & ~kmask_cb02h)) : (|mt_cb02h);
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
      // The mask bit by a decode of the entry's warp (from the flops, early),
      // and kq last: the kill's valid flop drives few loads.
      qk_cb03h[i] = kq_q_cb02h && (|(kmask_cb02h & (NW'(1) << qw_q_cb03h[WW*i +: WW])));
`endif
    end
  logic [QS-1:0] fr_cb03h;   // free to this cycle's push
  logic [QW:0]   nk_cb03h, nk_q_cb03h;   // the kill's voids, and last cycle's (cfree's, SI-14 (2))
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
  logic [QS-1:0] wd_cb03h;   // the slots M's data goes into
  assign wd_cb03h = f0_cb03h | f1_cb03h;
  logic [QS-1:0]    nqv_cb03h;
  logic [QS*WW-1:0] nqw_cb03h;
  logic [QS*WC-1:0] nqc_cb03h;
  logic [QS*QS-1:0] nao_cb03h;
  always_comb begin
    nao_cb03h = ao_q_cb03h;
    for (int i = 0; i < QS; i++) begin
      nqv_cb03h[i] = (qe_cb03h[i] && !qk_cb03h[i]) || wr_cb03h[i];
      // The data goes into the two lowest free slots every cycle, push or
      // not (a free slot's data is nobody's): its selects are ans's own
      // flops, so M's push decision reaches only the valids and the ages.
      // The first takes the 0 when M's cancel is pending (push0 under a
      // push), else the count; the second the count.
      nqw_cb03h[WW*i +: WW] = (qw_q_cb03h[WW*i +: WW] & {WW{!wd_cb03h[i]}}) | (mw_cb02h & {WW{wd_cb03h[i]}});
      nqc_cb03h[WC*i +: WC] = (qc_q_cb03h[WC*i +: WC] & {WC{!wd_cb03h[i]}}) |
                              (mcnt_cb02h & {WC{wd_cb03h[i] && !(f0_cb03h[i] && mcp_cb03h)}});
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
  assign fifo_en_cb03h = pl_q_cb03h | px_q_cb03h | (|nk_q_cb03h) | ((|qv_q_cb03h) & (ok_cb03h[KC] | kq_q_cb02h));
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      qv_q_cb03h <= '0;
      qw_q_cb03h <= '0;
      qc_q_cb03h <= '0;
      ao_q_cb03h <= '0;
      ph_q_cb03h <= '0;
      px_q_cb03h <= 1'b0;
      nk_q_cb03h <= '0;
    end else if (fifo_en_cb03h) begin
      qv_q_cb03h <= nqv_cb03h;
      qw_q_cb03h <= nqw_cb03h;
      qc_q_cb03h <= nqc_cb03h;
      ao_q_cb03h <= nao_cb03h;
      ph_q_cb03h <= old_cb03h;
      px_q_cb03h <= gpop_cb03h;
      nk_q_cb03h <= nk_cb03h;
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
  // The entries the kill voids (the one leaving is not the model's); cfree
  // takes them a cycle later, from their flop (SI-14 (2)).
  // A carry-save count of the 9 voids, full adders written out (a sum's
  // adders map to a ripple): three, then two on their sums and carries,
  // then the weight-2 and weight-4 bits.
  logic [QS-1:0] vd_cb03h;
  logic [2:0]    ns_cb03h, nc_cb03h;   // layer 1: each group's sum and carry
  logic          s1_cb03h, c1_cb03h, t1_cb03h, u1_cb03h;
  assign vd_cb03h = qe_cb03h & qk_cb03h;
  always_comb
    for (int g = 0; g < 3; g++) begin
      ns_cb03h[g] = vd_cb03h[3*g] ^ vd_cb03h[3*g+1] ^ vd_cb03h[3*g+2];
      nc_cb03h[g] = (vd_cb03h[3*g] & vd_cb03h[3*g+1]) | (vd_cb03h[3*g+2] & (vd_cb03h[3*g] | vd_cb03h[3*g+1]));
    end
  assign s1_cb03h = ^ns_cb03h;                                                          // weight 1
  assign c1_cb03h = (ns_cb03h[0] & ns_cb03h[1]) | (ns_cb03h[2] & (ns_cb03h[0] | ns_cb03h[1])); // 2
  assign t1_cb03h = ^nc_cb03h;                                                          // 2
  assign u1_cb03h = (nc_cb03h[0] & nc_cb03h[1]) | (nc_cb03h[2] & (nc_cb03h[0] | nc_cb03h[1])); // 4
  assign nk_cb03h = {u1_cb03h & c1_cb03h & t1_cb03h, u1_cb03h ^ (c1_cb03h & t1_cb03h), c1_cb03h ^ t1_cb03h, s1_cb03h};

  // ---- The reservation, cfree and the cancel's credit ----
  logic           mres_cb02h, xdec_cb02h;
  assign mres_cb02h = (|mt_cb02h) && ((mkn_cb02h && anz_cb02h) || mkm_cb02h);   // killed or not
  assign xdec_cb02h = kq_q_cb02h && (|(xr_cb02h & kmask_cb02h));
  // cfree = next cycle's credits - queued - reserved, less the cru_wait
  // credit landing (crq's, P15: cfree is a credit behind, as the counter
  // is), as its flop plus this cycle's change: last cycle's credit, a
  // cancel sent (a popped entry leaves the
  // queue as its credit goes), M's pushes, the kill's voids, D's
  // reservation, M's and a killed X's release. The late terms (go, M's
  // push) choose among sums made from the flops.
  (* keep *) logic signed [FW-1:0] cfree_q_cb03h, cfree_k_cb03h;   // cfree, and the output's copy (NGD-7)
  logic signed [FW-1:0] cfree_n_cb03h;
  logic [QW:0]          nkx_cb03h;   // the voids cfree takes: last cycle's
`ifdef CCV_MUT_ANS_NOLAG
  assign nkx_cb03h = nk_cb03h;
`else
  assign nkx_cb03h = nk_q_cb03h;
`endif
  // From the flops: cfv[j] = cfree + last cycle's voids + j - 4, j = 0 ..
  // 8, and whether each is 2 or more (cxok's credit terms, at j = 4 and
  // 5). The cycle's terms each move the pick by one, in a chain of 2:1
  // stages in the order they arrive, the latest (M's push) last: D's
  // reservation (-1), crq, a killed X's and M's release (+1 each), the
  // cancel's go, M's 0 and M's push (-1 each). The picks from j = 4 and 5
  // stay within 0 .. 8, the 9 sums.
  localparam int NCS = 7;
  logic signed [FW-1:0] cfv_cb03h [NCS+1][9];
  logic [8:0]           cfg_cb03h [NCS+1];
  logic [NCS-1:0]       cft_cb03h;   // each stage's term
  localparam logic [NCS-1:0] CFUP = 7'b0001110;   // the stages that add
`ifdef CCV_MUT_ANS_NOFRSV
  assign cft_cb03h = {push_cb03h, push0_cb03h, gcx_cb03h, mres_cb02h, xdec_cb02h, crq_q_cb03h[KC], 1'b0};
`else
  assign cft_cb03h = {push_cb03h, push0_cb03h, gcx_cb03h, mres_cb02h, xdec_cb02h, crq_q_cb03h[KC], frsv_cb02h};
`endif
  always_comb begin
    for (int j = 0; j < 9; j++) begin
      cfv_cb03h[0][j] = cfree_q_cb03h + FW'($signed({1'b0, nkx_cb03h}) + (j - 4));
      cfg_cb03h[0][j] = cfv_cb03h[0][j] > $signed(FW'(1));
    end
    for (int t = 0; t < NCS; t++)
      for (int j = 0; j < 9; j++) begin
        int k;
        k = CFUP[t] ? j + 1 : j - 1;
        if (cft_cb03h[t] && k >= 0 && k < 9) begin
          cfv_cb03h[t+1][j] = cfv_cb03h[t][k];
          cfg_cb03h[t+1][j] = cfg_cb03h[t][k];
        end else begin
          cfv_cb03h[t+1][j] = cfv_cb03h[t][j];
          cfg_cb03h[t+1][j] = cfg_cb03h[t][j];
        end
      end
  end
  assign cfree_n_cb03h = cfv_cb03h[NCS][4];
  // cxok: the queue empty after the cycle, the cru end's ok, and next
  // cycle's credits past the reserved and one more. With the queue empty
  // (and nothing voided this cycle), cfree's next value and next cycle's
  // crq are exactly next cycle's credits less the reserved, so the term is
  // cfree's next >= 2 (cxa, no credit landing, with oka) or >= 1 (cxb,
  // one landing: ok then holds).
  logic qz0_cb03h, qz1_cb03h, qz_cb03h, cxa_n_cb03h, cxb_n_cb03h;
  assign qz0_cb03h = !(|qe_cb03h);                  // nothing queued, the kill's voids counted (SI-14 (2))
  assign qz1_cb03h = $onehot(qe_cb03h);             // a pop leaves nothing (no kill: want's)
  assign qz_cb03h  = !push_cb03h && (gpop_cb03h ? qz1_cb03h : qz0_cb03h);
  assign cxa_n_cb03h = qz_cb03h && oka_n_cb03h[KC] && cfg_cb03h[NCS][4];
`ifdef CCV_MUT_ANS_NOCXB
  assign cxb_n_cb03h = 1'b0;   // mutant: a cancel waits for its landed credit to be counted
`else
  assign cxb_n_cb03h = qz_cb03h && cfg_cb03h[NCS][5];
`endif
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      cfree_q_cb03h <= FW'(CD);
      cfree_k_cb03h <= FW'(CD);
      cxa_q_cb03h   <= 1'b1;
      cxb_q_cb03h   <= 1'b1;
      cxa_k_cb03h   <= 1'b1;
      cxb_k_cb03h   <= 1'b1;
    end else begin
      cfree_q_cb03h <= cfree_n_cb03h;
      cfree_k_cb03h <= cfree_n_cb03h;
      cxa_q_cb03h   <= cxa_n_cb03h;
      cxb_q_cb03h   <= cxb_n_cb03h;
      cxa_k_cb03h   <= cxa_n_cb03h;
      cxb_k_cb03h   <= cxb_n_cb03h;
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
      ack_q_cb03h   <= 1'b0;
    end else if (kgrp_en_cb03h) begin
      // One gate: the mask and epoch load at the kill (AND-OR, so no
      // enable of their own), and the ack changes only while one is
      // pending (ack_n is ack with kq and kpend clear).
      kpend_q_cb03h <= kq_q_cb02h || !quiet_cb03h;
      km_q_cb03h    <= (kmask_cb02h & {NW{kq_q_cb02h}}) | (km_q_cb03h & {NW{!kq_q_cb02h}});
      kep_q_cb03h   <= (kep_cb02h & {2{kq_q_cb02h}}) | (kep_q_cb03h & {2{!kq_q_cb02h}});
      ack_q_cb03h   <= ack_n_cb03h;
    end
  end
`ifdef CCV_MUT_ANS_ACKSTAYS
  assign ack_n_cb03h = (!kq_q_cb02h && kpend_q_cb03h && quiet_cb03h) || ack_q_cb03h;
`else
  assign ack_n_cb03h = !kq_q_cb02h && ((kpend_q_cb03h && quiet_cb03h) || ack_q_cb03h);
`endif

  // ---- qsc (S19): nothing in flight or owed as the cycle ends ----
`ifdef CCV_MUT_TOP_QSC_NOWAKEBIT
  localparam bit M_QSCNOWAKE = 1'b1;
`else
  localparam bit M_QSCNOWAKE = 1'b0;
`endif
  logic [NW-1:0] sbz_cb03h;   // a slice with work: a candidate, a deferred clear, a cancel, a wake bit, an event
  assign sbz_cb03h = cfet_cb03h | cooe_cb03h | crdy_cb03h | ccx_cb03h | wdr_cb03h | wdx_cb03h | ev_cb02h |
                     ((tw_cb03h | mw_cb03h) & {NW{!M_QSCNOWAKE}});
  logic [3:0] away_cb03h;     // an end with a credit away
  always_comb
    for (int k = 0; k < 4; k++)   // the count and crq short of the depth
      away_cb03h[k] = cnt_cb03h[CW*k +: CW] != CW'(CD) &&
                      !(crq_q_cb03h[k] && cnt_cb03h[CW*k +: CW] == CW'(CD - 1));
  logic qsc_n_cb03h;
  assign qsc_n_cb03h = !(bv_cb01h || ov_cb01h || fbusy_cb02h || bbusy_cb02h || kv_cb01h || kq_q_cb02h ||
                         kpend_q_cb03h || (|qv_q_cb03h) || px_q_cb03h || (|vld_cb03h) || (|away_cb03h) ||
                         (|sbz_cb03h));
  (* keep *) logic qsc_q_cb03h;   // the output's own (NGD-7)
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) qsc_q_cb03h <= 1'b0;
    else          qsc_q_cb03h <= qsc_n_cb03h;
  end

  // ---- Outputs: the registers themselves, or their own copies (NGD-7),
  // every path they start within the outputs' required time; the slices
  // form can and cxok from the copies (P15) ----
  assign cana_o_cb03h     = oka_k_cb03h;
  assign cancr_o_cb03h    = crq_k_cb03h;
  assign cxa_o_cb03h      = cxa_k_cb03h;
  assign cxb_o_cb03h      = cxb_k_cb03h;
  assign cxcr_o_cb03h     = crq_x_cb03h;
  assign cfcr_o_cb03h     = crq_x_cb03h;
  assign kq_o_cb02h       = kq_k_cb02h;
  assign cfree_o_cb03h    = cfree_k_cb03h;
  assign kill_ack_o_cb03h       = ack_q_cb03h;
  assign kill_ack_epoch_o_cb03h = kep_q_cb03h;
  assign qsc_o_cb03h      = qsc_q_cb03h;
`ifdef CCV_CHECK
  assign cqn_o_cb03h      = QW'($countones(qe_cb03h));
`endif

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
  // No receiver stalls a win (a slice clears a cycle after it).
`ifdef CCV_CHECK
  `CCV_ASSERT(syu_ans_no_stall, !(|(stq_q_cb03h & vld_cb03h)))
`endif
  // A landed credit is free (ok's form): the next count without it at 0
  // only with ok clear; and cxb holds wherever cxa does (cxok's).
  `CCV_ASSERT(syu_ans_crq_free, !(|(zl_cb03h & ok_cb03h)) && !(cxa_q_cb03h && !cxb_q_cb03h))
  // A cancel only from an empty FIFO; M's record is one context.
  `CCV_ASSERT(syu_ans_out_copy, oka_k_cb03h == oka_q_cb03h[2:0] &&
                                crq_k_cb03h == crq_q_cb03h[2:0] && crq_x_cb03h == crq_q_cb03h[KC] &&
                                cxa_k_cb03h == cxa_q_cb03h && cxb_k_cb03h == cxb_q_cb03h &&
                                kq_k_cb02h == kq_q_cb02h)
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
