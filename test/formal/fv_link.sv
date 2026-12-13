//===-- fv_link.sv - one credited link, for formal proof ------------------===//
//
// Spec: docs/interface-checker-convention.md; docs/physical.md; Q-43
// A formal harness; clk is the solver's clock.
//
// A sender and a receiver that follow the channel protocol at their own
// ports, joined by N sequential repeater stages (rtl/phys/ccv_common_rpt.sv),
// with the credit checker asserting at both ends. Every input is free: what
// the sender wants to send, when the receiver drains, when it stalls. The
// endpoints do what the C++ skeleton's Sender and Receiver do (channel.h),
// cycle for cycle -- the timing every block's RTL will inherit:
//   - a credit is spent on valid, and one that arrives is usable next cycle;
//   - the lead slice goes out with valid, the rest of the payload a cycle
//     later; the receiver takes the lead in the valid cycle;
//   - a message may be consumed in the cycle it lands, and its credit goes
//     back the cycle after.
//
// Proved, with no assumption beyond reset (tools/check-formal.sh, `safety`):
//   data_in_order     every message arrives, in order, lead slice and all
//   no_overflow       the receiver never holds more than DEPTH
//   credit_per_msg    one credit goes back per message consumed -- the
//                     property the S0 exerciser's receiver broke for months
//                     without a report (docs/fail-open-register.md)
//   conservation      credits at the sender + messages on the link + in the
//                     buffer + credits on the way back == DEPTH, always
//   ...plus every property of the credit checker, at both ends.
// And under FV_GREEDY -- the sender always wants to send, the receiver always
// drains and never stalls (`bandwidth`):
//   full_bandwidth    a message launches EVERY cycle out of reset: the credit
//                     depth covers the credit loop, 4 + 2N (Q-43)
//
// Mutants that must break a proof: FV_MUT_DOUBLE_POP (the S0 bug: two
// consumed, one credit), a DEPTH one short (full_bandwidth), and the
// repeater's own mutants from tools/check-phys.sh (data_in_order).
//
// FV_BUILT runs on the common credit ends (rtl/common/ccv_common_cr_*;
// TI-537): the sender is ccv_common_cr_src at FLOPPED 1, in the form
// FV_AVAIL_REG or FV_AVAIL_LATE give, else COMB; the receiver's credit is
// ccv_common_cr_dst at FLOPPED 1, PULSE 0, a release per pop. FV_SRC_NOFLOP
// makes the sending end a no_flop one (no boundary flop; cr_src FLOPPED 0,
// its own valid, lead and payload registers). Controls: FV_CR_SRC_FLOP0 and
// FV_CR_DST_FLOP0, a FLOPPED 0 module behind a flopped end (a register in
// series: full_bandwidth fails); FV_CR_PHANTOM, a credit out of the
// receiver for nothing (cr_bound fails). The modules' own cr_bound and
// owed_bound are proved with the rest.
//
// FV_COR (with FV_BUILT): the destination end returns credit on receipt
// (rtl/phys/ccv_common_rpt.sv CREDIT_ON_RECEIPT; AR's rev 322, RA-41). Its
// boundary stage loads the credit from its own valid flop, and the receiver,
// keeping its promise, takes every message the cycle it lands: the same
// loop, so full rate at 4 + 2N and not one less. FV_COR_SERIES is what credit
// on receipt removes: a receiver that registers its own credit from the
// landing valid (rcu_kill's credit flop) behind the boundary flop, a second
// register in series that the depth does not count -- full_bandwidth fails.
// FV_COR_LATE: credit on receipt, but the receiver takes a message when it
// likes (late, or never): credit_per_msg and no_overflow fail.
//===----------------------------------------------------------------------===//
`include "ccv_if.svh"
`include "ccv_params_pkg.sv"

`define CCV_CLK clk
`define CCV_RST !rst_n

module fv_link #(
  parameter int N     = 1,
  parameter int DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 2 * N,
  parameter int H     = 4              // half the payload; the low half leads
) (
  input logic clk,
  input logic want,       // the sender would launch, if it may
  input logic pop_en,     // the receiver would consume, if it holds one
  input logic stall_in,   // the receiver stalls the sender
  input logic pop2        // FV_MUT_DOUBLE_POP only: consume a second
);
  localparam int W  = 2 * H;
  localparam int CW = $clog2(DEPTH + 2) + 1;
  localparam int KW = 8;               // event counters, compared modulo 2^KW
  localparam logic [W-1:0] LEAD = {{H{1'b0}}, {H{1'b1}}};

  // No assumption that the inputs are X-free: under formal nothing is X, and
  // assuming it would pin every input to all ones (F-20).

  // -- reset: two cycles, generated here so no assumption is needed --------
  logic [1:0] boot = '0;
  logic       rst_n;
  // The endpoints' reset (below); built, it starts in reset, as boot does
  // (the common credit ends' bounds hold from their reset on).
  logic       blk_rst_n_q = 1'b0;
  logic       blk_rst_n;
  always_ff @(posedge clk) if (boot != 2'd3) boot <= boot + 2'd1;
  assign rst_n = (boot == 2'd3);
  // The endpoints' reset. With the boundary built, the sender and receiver
  // are blocks whose reset is flopped before any use (RST-1), as the end's
  // repeater's is: both leave reset in the same cycle.
`ifdef FV_BUILT
  always_ff @(posedge clk) begin
    blk_rst_n_q <= rst_n;
  end
  assign blk_rst_n = blk_rst_n_q;
`else
  assign blk_rst_n = rst_n;
`endif

  // -- the sender ----------------------------------------------------------
  // FV_BUILT: the boundary flops are built in the end's repeater (BOUNDARY 1,
  // Daniel 2026-11-05, AR 285/287), so the sender drives its port from logic
  // and takes credit and stall off its interface flop: b_* is its port, s_*
  // the wrapper's side, where the checker sits as on every link of the top.
  logic          s_valid, s_credit, s_stall, s_wake;
  logic [W-1:0]  s_payload;
  logic [63:0]   s_tid;
  logic [CW-1:0] credits;
  logic [H-1:0]  seq, prom;
  logic          go;
`ifdef FV_BUILT
  logic          b_credit, b_stall;
  logic [W-1:0]  b_payload;
  // The sending end is the common one, ccv_common_cr_src at FLOPPED 1
  // (TI-537): its counter, and go = want & avail & !stall through cr_go, in
  // the end's form, FV_AVAIL_REG or FV_AVAIL_LATE, else COMB (a credit out
  // of the interface flop usable the cycle it emerges, as one taken off the
  // wire is). FV_CR_SRC_FLOP0 is the control: the no-flop end's own valid
  // register in series with the wrapper's boundary flop.
`ifdef FV_AVAIL_LATE
  localparam AVAIL = "REG_LATE";
`elsif FV_AVAIL_REG
  localparam AVAIL = "REG";
`else
  localparam AVAIL = "COMB";
`endif
`ifdef FV_CR_SRC_FLOP0
  localparam bit SRC_FLOPPED = 1'b0;
`elsif FV_SRC_NOFLOP
  localparam bit SRC_FLOPPED = 1'b0;
`else
  localparam bit SRC_FLOPPED = 1'b1;
`endif
  logic          cr_valid;
  logic [$clog2(DEPTH + 1)-1:0] cr_count;
  logic [H-1:0]  cr_lead, cr_pay;
  ccv_common_cr_src #(.FLOPPED(SRC_FLOPPED), .DEPTH(DEPTH), .AVAIL(AVAIL), .PAY_W(H),
                      .LEAD_W(H)) u_cr_src (
    .clk(clk), .rst_n(blk_rst_n), .want(blk_rst_n && want), .stall(b_stall),
    .credit_in(b_credit), .refund_n(1'b0), .lead_d(seq), .pay_d(prom),
    .go(go), .valid_o(cr_valid), .lead_o(cr_lead), .pay_o(cr_pay), .count_q(cr_count),
    .thr_q()
  );
  // The credits the sender holds: its count, less, in the late form, the
  // send of last cycle it has yet to take.
  logic sent_q;
  always_ff @(posedge clk) begin
    if (!blk_rst_n) sent_q <= 1'b0;
    else            sent_q <= go;
  end
  localparam bit CR_LATE = (AVAIL == "REG_LATE");
  assign credits = CW'(cr_count) - CW'(CR_LATE && sent_q);
`else
  assign go = want && (credits != '0) && !s_stall;
`endif
  logic           cr_in;              // the credit the sender counts
`ifdef FV_BUILT
  assign cr_in = b_credit;
`else
  assign cr_in = s_credit;
`endif

  always_ff @(posedge clk) begin
    if (!blk_rst_n) begin
`ifndef FV_BUILT
      s_valid <= 1'b0;
`endif
`ifndef FV_BUILT
      credits <= CW'(DEPTH);
`endif
      seq     <= '0;
    end else begin
`ifndef FV_BUILT
      s_valid <= go;
`endif
      if (go) begin
        prom <= seq;
        seq  <= seq + 1'b1;
      end
`ifndef FV_BUILT
      if (go && !cr_in)      credits <= credits - 1'b1;
      else if (!go && cr_in) credits <= credits + 1'b1;
`endif
    end
  end
`ifdef FV_BUILT
  // The lead with valid; the rest the cycle after, from the sender's flop.
  // At FLOPPED 0 the end's own lead and payload registers drive it.
  // At FLOPPED 1 the lead is cr_src's, lead_d & go (AR 434 (2)).
  assign b_payload = SRC_FLOPPED ? {prom, cr_lead} : {cr_pay, cr_lead};
  // FV_SRC_NOFLOP: a no_flop sending end (params/links.json), no boundary
  // flop: the sender's own registers drive the port (cr_src FLOPPED 0) and
  // its credit and stall come straight off the wire.
`ifdef FV_SRC_NOFLOP
  localparam int SRC_BND = 0;
`else
  localparam int SRC_BND = 1;
`endif
  ccv_common_rpt #(.STAGES(0), .BOUNDARY(SRC_BND), .SLOTS(1), .PAYLOAD_W(W), .LEAD_MASK(LEAD)) u_bnd_src (
    .clk(clk), .rst_n(rst_n),
    .src_valid(cr_valid), .src_payload(b_payload), .src_wake(1'b0),
    .src_credit(b_credit), .src_stall(b_stall),
    .dst_valid(s_valid), .dst_payload(s_payload), .dst_wake(s_wake),
    .dst_credit(s_credit), .dst_stall(s_stall)
`ifdef CCV_TRACE
    , .src_tid(64'd0), .dst_tid(s_tid)
`endif
  );
`else
  // The lead with valid; the rest of the promised message a cycle later.
  always_ff @(posedge clk) begin
    if (!blk_rst_n)       s_payload <= '0;
    else begin
      if (go)      s_payload[H-1:0] <= seq;
      if (s_valid) s_payload[W-1:H] <= prom;
    end
  end
  assign s_wake = 1'b0;
`endif
  assign s_tid  = '0;

  // -- the link ------------------------------------------------------------
  logic          r_valid, r_credit, r_stall, r_wake;
  logic [W-1:0]  r_payload;
  logic [63:0]   r_tid;
  ccv_common_rpt #(.STAGES(N), .BOUNDARY(0), .SLOTS(1), .PAYLOAD_W(W), .LEAD_MASK(LEAD)) u_rpt (
    .clk(clk), .rst_n(rst_n),
    .src_valid(s_valid), .src_payload(s_payload), .src_wake(s_wake),
    .src_credit(s_credit), .src_stall(s_stall),
    .dst_valid(r_valid), .dst_payload(r_payload), .dst_wake(r_wake),
    .dst_credit(r_credit), .dst_stall(r_stall)
`ifdef CCV_TRACE
    , .src_tid(s_tid), .dst_tid(r_tid)
`endif
  );

  // -- the receiver ----------------------------------------------------------
  // `landing` is the cycle a message is counted, popped and its credit
  // decided; `due` the cycle its whole payload is readable. Without the
  // boundary built they are one cycle, the receiver's own valid flop; with
  // it (FV_BUILT) the interface flop's valid is `landing` and the payload is
  // in the interface flop the cycle after (AR 285 (2)).
  logic          landing, due;
  logic [H-1:0]  lead_q, expect_q;
  logic [W-1:0]  d_payload;
  logic [CW-1:0] occ;
  logic [CW-1:0]  avail;
  assign avail = occ + {{(CW-1){1'b0}}, landing};
`ifdef FV_COR
`ifdef FV_COR_LATE
  logic           pop;   // the promise broken
  assign pop = pop_en && (avail != '0);
`else
  // The promise: every message taken the cycle it lands, whatever pop_en.
  logic           pop;
  assign pop = landing;
`endif
`else
  logic           pop;
  assign pop = pop_en && (avail != '0);
`endif
`ifdef FV_MUT_DOUBLE_POP
  logic           pop_two;
  assign pop_two = pop && pop2 && (avail >= CW'(2));
`else
  logic           pop_two;
  assign pop_two = 1'b0;
`endif
`ifdef FV_BUILT
  logic          d_valid;
  // The credit the receiver drives into its end: none at a credit-on-receipt
  // end; FV_COR_SERIES, its own flop of the landing valid (rcu_kill's).
  logic          d_credit;
`ifdef FV_COR_SERIES
  always_ff @(posedge clk) begin
    if (!blk_rst_n) d_credit <= 1'b0;
    else            d_credit <= landing;
  end
`else
  // The receiving end's credit return is the common one, ccv_common_cr_dst
  // at FLOPPED 1, PULSE 0 (TI-537): each pop releases its message's credit,
  // owed a cycle if two meet, the credit from logic into the wrapper's
  // boundary flop. Controls: FV_CR_DST_FLOP0, its no-flop credit register in
  // series with that flop; FV_CR_PHANTOM, a credit for nothing (`pop2`).
`ifdef FV_CR_DST_FLOP0
  localparam bit DST_FLOPPED = 1'b0;
`else
  localparam bit DST_FLOPPED = 1'b1;
`endif
  logic cr_ret;
  ccv_common_cr_dst #(.FLOPPED(DST_FLOPPED), .DEPTH(DEPTH), .REL_MAX(1)) u_cr_dst (
    .clk(clk), .rst_n(blk_rst_n), .valid_in(1'b0), .land_rel(1'b0), .land_hold(1'b0),
    .rel_n(pop), .credit_o(cr_ret), .credit_n()
  );
`ifdef FV_CR_PHANTOM
  assign d_credit = cr_ret || pop2;
`else
  assign d_credit = cr_ret;
`endif
`endif
`ifdef FV_COR
  localparam bit COR = 1'b1;
`else
  localparam bit COR = 1'b0;
`endif
  ccv_common_rpt #(.STAGES(0), .BOUNDARY(1), .DST_END(1'b1), .CREDIT_ON_RECEIPT(COR), .SLOTS(1),
                   .PAYLOAD_W(W), .LEAD_MASK(LEAD)) u_bnd_dst (
    .clk(clk), .rst_n(rst_n),
    .src_valid(r_valid), .src_payload(r_payload), .src_wake(r_wake),
    .src_credit(r_credit), .src_stall(r_stall),
    .dst_valid(d_valid), .dst_payload(d_payload), .dst_wake(),
    .dst_credit(COR ? 1'b0 : d_credit), .dst_stall(stall_in)
`ifdef CCV_TRACE
    , .src_tid(r_tid), .dst_tid()
`endif
  );
  assign landing = d_valid;
  always_ff @(posedge clk) begin
    if (!blk_rst_n) due <= 1'b0;
    else        due <= landing;
    if (landing) lead_q <= d_payload[H-1:0];
  end
`else
  always_ff @(posedge clk) begin
    if (!blk_rst_n) begin
      landing  <= 1'b0;
      r_credit <= 1'b0;
      r_stall  <= 1'b0;
    end else begin
      landing  <= r_valid;
      r_credit <= pop;               // ONE credit, whatever was consumed
      r_stall  <= stall_in;
    end
    if (r_valid) lead_q <= r_payload[H-1:0];
  end
  assign due       = landing;
  assign d_payload = r_payload;
`endif
  always_ff @(posedge clk) begin
    if (!blk_rst_n) begin
      occ      <= '0;
      expect_q <= '0;
    end else begin
      if (due) expect_q <= expect_q + 1'b1;
      occ      <= avail - {{(CW-1){1'b0}}, pop} - {{(CW-1){1'b0}}, pop_two};
    end
  end

  // -- the interface checker, at both ends of the link ----------------------
  localparam int RT = ccv_params_pkg::CCV_RT_ABUT + 2 * N;
  // The sender's interface flop, as gen-skel tells the top's checkers
  // (SRC_BOUNDARY; AR's rev 289): built, a stall stops the sender a cycle
  // later. FV_CHK_BND0 keeps the abutted rule on a built link: the control
  // that the flop does delay the stall (stall_honoured fails).
`ifdef FV_BUILT
`ifdef FV_CHK_BND0
  localparam int BND = 0;
`elsif FV_SRC_NOFLOP
  localparam int BND = 0;      // no interface flop at the sending end
`else
  localparam int BND = 1;
`endif
`else
  localparam int BND = 0;
`endif
  ccv_common_chk_credit #(.PAYLOAD_W(W), .ROUND_TRIP(RT), .DEPTH(DEPTH),
                       .TIMEOUT_N(ccv_prov_pkg::CCV_P_TIMEOUT_N + 2 * N),
                       .LEAD_MASK(LEAD), .SRC_STAGES(0), .SRC_BOUNDARY(BND)) u_chk_src (
    .clk(clk), .rst_n(rst_n), .ch_valid(s_valid), .ch_payload(s_payload),
    .ch_credit(s_credit), .ch_stall(s_stall), .ch_exempt_en(1'b0)
`ifdef CCV_TRACE
    , .ch_tid(s_tid)
`endif
  );
  ccv_common_chk_credit #(.PAYLOAD_W(W), .ROUND_TRIP(RT), .DEPTH(DEPTH),
                       .TIMEOUT_N(ccv_prov_pkg::CCV_P_TIMEOUT_N + 2 * N),
                       .LEAD_MASK(LEAD), .SRC_STAGES(N), .SRC_BOUNDARY(BND)) u_chk_dst (
    .clk(clk), .rst_n(rst_n), .ch_valid(r_valid), .ch_payload(r_payload),
    .ch_credit(r_credit), .ch_stall(r_stall), .ch_exempt_en(1'b0)
`ifdef CCV_TRACE
    , .ch_tid(r_tid)
`endif
  );

  // -- bookkeeping for the properties: event counts, modulo 2^KW ------------
  logic [KW-1:0] n_go, n_land, n_consumed, n_credit_out, n_credit_in;
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      n_go <= '0; n_land <= '0; n_consumed <= '0;
      n_credit_out <= '0; n_credit_in <= '0;
    end else begin
      n_go         <= n_go + KW'(go);
      n_land       <= n_land + KW'(landing);
      n_consumed   <= n_consumed + KW'(pop) + KW'(pop_two);
      n_credit_out <= n_credit_out + KW'(r_credit);
      n_credit_in  <= n_credit_in + KW'(cr_in);
    end
  end
  // On the link: launched, not yet landed; credits sent, not yet arrived.
  logic [KW-1:0] fwd;
  assign fwd = n_go - n_land;
  logic [KW-1:0] back;
  assign back = n_credit_out - n_credit_in;
  logic [KW-1:0] owed;   // consumed, credit not yet sent
  assign owed = n_consumed - n_credit_out;

  `CCV_ASSERT(data_in_order,
              !due || (lead_q == expect_q && d_payload[W-1:H] == expect_q))
  `CCV_ASSERT(no_overflow, occ <= CW'(DEPTH))
  // Every message consumed before this cycle has had its credit sent, but
  // the last cycle's, which is the credit register now: exactly r_credit.
  `CCV_ASSERT(credit_per_msg, owed == KW'(r_credit))
  // The physical count: credits the sender holds, messages on the link and in
  // the buffer, the credit register, credits on the way back -- DEPTH, always.
  `CCV_ASSERT(conservation,
              KW'(credits) + fwd + KW'(occ) + KW'(r_credit) + back == KW'(DEPTH))

  // FV_FAIR, the receiver's side of response_within_n: it drains, never more
  // than two cycles in a row without trying, so a message waits at most
  // ~3 * DEPTH plus the loop -- inside TIMEOUT_N. Without it a free receiver
  // holds a message for ever and the bounded-response check is RIGHT to
  // fail. ONLY for that check: the first version assumed it everywhere, and
  // the reach_full witness came back unreachable -- the safety proofs had
  // never seen a full buffer.
  logic [1:0] idle_run;
  always_ff @(posedge clk) begin
    if (!rst_n)      idle_run <= '0;
    else if (pop_en) idle_run <= '0;
    else             idle_run <= idle_run + 2'd1;
  end
`ifdef FV_FAIR
  always @(*) if (rst_n) assume (idle_run < 2'd2 || pop_en);
`endif

`ifdef FV_GREEDY
  // The sender always has something; the receiver always drains, never stalls.
  always @(*) begin
    assume (want);
    assume (pop_en);
    assume (!stall_in);
  end
  `CCV_ASSERT(full_bandwidth, go || !blk_rst_n)
`endif

  // Non-vacuity, as assertions that must FAIL (tools/check-formal.sh): a
  // counterexample to each is the witness that three messages are delivered
  // and that the buffer fills, under exactly the proofs' assumptions.
`ifdef FV_REACH
  `CCV_ASSERT(reach_three, n_land != KW'(3))
  `CCV_ASSERT(reach_full, occ != CW'(DEPTH))
`endif

endmodule

`undef CCV_CLK
`undef CCV_RST
