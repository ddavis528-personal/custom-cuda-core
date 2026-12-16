//===-- ccv_common_chk_wake.sv - wake leads valid by CCV_WAKE_LAT ------------===//
//
// Spec: open item Q-33 (docs/open-items.md); schema channel_signals `_wake`
// One instance per channel instance; clk/rst_n are generic formals.
//
// THE CONTRACT. If valid asserts toward a gated receiver at cycle T, the
// channel's wake must have asserted at or before T - LAT. A receiver's clock
// takes LAT cycles to come back after a wake, so a later wake means the
// message meets a stopped clock.
//
// WHAT "GATED AT T" MEANS HERE, since a correctly woken receiver is running
// by T and cannot be judged from its state at T alone: the obligation starts
// when the receiver gates (`rx_gated` rises) and holds until either
//   - THIS channel's wake, asserted after the receiver gated, has aged LAT
//     cycles; or
//   - the receiver has run ungated for LAT consecutive cycles, woken by
//     something else, and is up by any account.
// A wake that arrived while the receiver was still awake does not count
// toward a sleep that begins after it: nothing obliges a receiver to stay
// awake because a wake passed it by -- beyond the promise below.
//
// THE RECEIVER'S HALF, wake_keeps_rx. The reading above excuses a receiver
// that sleeps again, and charges the sender for the valid that meets it,
// however the sender timed its wake. So the sender's rule is sufficient only
// if a receiver keeps a promise: a wake at T means the receiver is running
// at T + LAT -- the earliest cycle the sender may rely on it. Stated here
// with its own role, RX_MODE, because it binds the other side: the sender
// is checked by MODE, the receiver by RX_MODE. RX_HOLD extends it: running
// from T + LAT through T + LAT + RX_HOLD. ccv_common_clk keeps it with
// RX_HOLD 2 (AR rev 343: the lead valid's payload, a cycle after the valid,
// and its sleep path's lag on `quiesced`): it registers the wake and opens
// the edge after next, then holds open through T + LAT + 2;
// tools/check-formal.sh proves the gate against this property at RX_HOLD 2.
// The channel checkers keep RX_HOLD 0, the promise a sender relies on.
//
// ARRIVE: where the checker watches a repeated link (params/links.json), the
// valid and the wake still have ARRIVE stages to go before the receiver sees
// them. Both are delayed by that much here, so the contract is judged
// against the receiver's gate at the moment they reach it. 0 on an abutted
// link, and wherever the checker sits at the receiver.
//
// A tracking register rather than a sequence, because no multi-cycle
// construct exists in any tool (F-2). Ternary selects, not `if` on the
// inputs (CCV-L08), as in ccv_common_chk_outstanding.
//===----------------------------------------------------------------------===//
`include "ccv_if.svh"

`define CCV_CLK clk
`define CCV_RST !rst_n

module ccv_common_chk_wake #(
  parameter int MODE = `CCV_MODE_ASSERT,
  parameter int RX_MODE = `CCV_MODE_ASSERT,
  parameter int LAT  = ccv_params_pkg::CCV_WAKE_LAT,
  parameter int ARRIVE = 0,
  parameter int RX_HOLD = 0
) (
  input logic clk,
  input logic rst_n,
  input logic rx_gated,   // the receiver's clk_gated: its clock is stopped
  input logic wake_seen,  // this channel instance's _wake, where watched
  input logic valid_seen  // any slot of this channel instance, where watched
);

  // Valid and wake as the receiver sees them: ARRIVE cycles later.
  logic wake, valid;
  if (ARRIVE == 0) begin : g_here
    assign wake  = wake_seen;
    assign valid = valid_seen;
  end else begin : g_later
    logic [ARRIVE-1:0] wake_h, valid_h;
    always_ff @(posedge clk) begin
      if (!rst_n) begin
        wake_h  <= '0;
        valid_h <= '0;
      end else begin
        wake_h  <= ARRIVE'({wake_h, wake_seen});
        valid_h <= ARRIVE'({valid_h, valid_seen});
      end
    end
    assign wake  = wake_h[ARRIVE-1];
    assign valid = valid_h[ARRIVE-1];
  end

  localparam int AW = $clog2(LAT + 1);
  localparam int AW_LAT = LAT;
  logic [AW-1:0] lat;
  assign lat = AW_LAT[AW-1:0];

  logic          gated_q;   // rx_gated last cycle: a rise starts a sleep
  logic          owed_q;    // a sleep began and is not yet answered
  logic          woken_q;   // this channel's wake has answered it
  logic [AW-1:0] age_q;     // cycles since that wake, saturating at LAT
  logic [AW-1:0] run_q;     // cycles the receiver has run ungated, saturating

  logic sleep_start;
  assign sleep_start = rx_gated && !gated_q;
  // Answered as of THIS cycle: the wake is LAT old, or the receiver is up.
  logic answered;
  assign answered = (woken_q && age_q >= lat) || (run_q >= lat);
  logic owed_now;
  assign owed_now = sleep_start || (owed_q && !answered);

  logic          woken_d;
  assign woken_d = sleep_start ? wake : owed_now && (woken_q || wake);
  // The wake that answers a sleep: the first one after it began. A new sleep
  // restarts the count even if an older wake is still recorded.
  logic first_wake;
  assign first_wake = wake && (sleep_start || (owed_now && !woken_q));
  logic [AW-1:0] age_d;
  assign age_d = first_wake ? AW'(1) :
                          (woken_q && age_q != lat) ? age_q + 1'b1 : age_q;
  logic [AW-1:0] run_d;
  assign run_d = rx_gated ? '0 : (run_q != lat) ? run_q + 1'b1 : run_q;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      gated_q <= 1'b0;
      owed_q  <= 1'b0;
      woken_q <= 1'b0;
      age_q   <= '0;
      run_q   <= lat;      // blocks come out of reset running
    end else begin
      gated_q <= rx_gated;
      owed_q  <= owed_now;
      woken_q <= woken_d;
      age_q   <= woken_d ? age_d : '0;
      run_q   <= run_d;
    end
  end

  `CCV_CONTRACT_M(MODE, wake_leads_valid, !(valid && owed_now))

  // The receiver's half: running LAT cycles after any wake it was sent,
  // and RX_HOLD more.
  localparam int WA = LAT + RX_HOLD;
  logic [WA-1:0] wake_ago;    // [k]: a wake k+1 cycles ago
  always_ff @(posedge clk) begin
    if (!rst_n) wake_ago <= '0;
    else        wake_ago <= WA'({wake_ago, wake});
  end
  `CCV_CONTRACT_M(RX_MODE, wake_keeps_rx, !((|wake_ago[WA-1:LAT-1]) && rx_gated))

  // -- satisfiability (§3.3): a sleep is answered by this channel's wake --
  `CCV_IF_SAT(slept,        sleep_start)
  `CCV_IF_SAT(woken_in_time, valid && woken_q && age_q >= lat)
  `CCV_IF_SAT(rx_up_on_time, wake_ago[LAT-1] && !rx_gated)

endmodule

`undef CCV_CLK
`undef CCV_RST
