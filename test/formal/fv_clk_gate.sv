//===-- fv_clk_gate.sv - formal harness: the block clock gate -------------===//
//
// Spec: docs/clock-gate.md
//
// ccv_common_clk with the SIMULATION view of its ctech ICG, latch and all,
// proved by tools/check-formal.sh on Yosys's multiclock model
// (clk2fflogic): `clk` is an input like any other, toggling every global
// step, so the latch, the AND and the gated clock are modelled as they
// switch -- not as a cycle-level abstraction that would assume the very
// glitch-freedom being proved.
//
// Two stimulus modes:
//   FV_ASYNC  every input may move at ANY step, the high phase included.
//             Proves the gated clock clean whatever the enable does:
//             glitch_high_only, glitch_rise, glitch_fall.
//   default   inputs move only as a flop on clk would drive them, at the
//             rising step. Proves the cycle behaviour:
//               edge_decides   the edge that ends a cycle reaches the block
//                              exactly when `gated` was low in that cycle
//               wake_second_edge  a wake in cycle T opens the edge that
//                              ends T + 1 (it is registered first, Q-49)
//               wake_hold      ...and the WAKE_HOLD edges after it
//               override_opens / reset_opens / te_opens
//               spec           `gated` equals an independent model built
//                              from input HISTORIES (shift registers), not
//                              the design's saturating counters
//   FV_Q33    ccv_common_chk_wake on this gate's own `gated`, the sender's
//             half ASSUMED and the receiver's asserted: proves
//             wake_keeps_rx at RX_HOLD 2 (the gate runs from LAT through
//             LAT + 2 cycles after any wake; AR rev 343),
//             q33_valid_meets_clock (so no valid that keeps the contract
//             arrives in a cycle whose edge the gate withholds) and
//             q33_lead_payload (a valid in the wake window's last cycle,
//             T + LAT, has its payload land in T + LAT + 1, a lead valid:
//             that cycle's edge is not withheld either).
//   FV_EPISODE  the thresholds free, moving as flops would (CSRs, Q-59),
//             against a model of run LENGTHS: wherever each threshold has
//             held one value through the current run of quiesced / stalled
//             cycles, `gated` is what that value gives (episode). A CSR is
//             written only while its block is idle (Daniel, 2026-10-17), so
//             this is the whole promise; a value written mid-run takes
//             effect at the counter's next step or at the next run.
//   FV_REACH  non-vacuity: the gate does close (reach_gated), and a valid
//             is captured in a cycle right after a sleep (reach_woken).
//===----------------------------------------------------------------------===//
`include "ccv_if.svh"

module fv_clk_gate #(
  parameter int HQ   = 3,
  parameter int HS   = 5,
  parameter int HOLD = ccv_params_pkg::CCV_WAKE_LAT + 1
) (
  input logic clk,
  input logic rst_n,
  input logic quiesced,
  input logic stalled,
  input logic wake,
  input logic cg_override,
  input logic te,
  input logic valid,
  input logic [ccv_prov_pkg::CCV_CG_HYST_W-1:0] hyst_q_in,
  input logic [ccv_prov_pkg::CCV_CG_HYST_W-1:0] hyst_s_in
);
  localparam int HW = ccv_prov_pkg::CCV_CG_HYST_W;
  // The thresholds are CSR inputs. The cycle model needs them fixed, at HQ
  // and HS; the clean-clock and Q-33 proofs hold for ANY values, changing
  // at any time (FV_FREE_HYST), and the episode model for any values held
  // through a run.
`ifdef FV_FREE_HYST
  logic [HW-1:0] hyst_q;
  assign hyst_q = hyst_q_in;
  logic [HW-1:0] hyst_s;
  assign hyst_s = hyst_s_in;
`else
  logic [HW-1:0] hyst_q;
  assign hyst_q = HW'(HQ);
  logic [HW-1:0] hyst_s;
  assign hyst_s = HW'(HS);
`endif
  logic gclk, gated;
  ccv_common_clk #(.WAKE_HOLD(HOLD)) dut (
    .clk         (clk),
    .rst_n       (rst_n),
    .quiesced    (quiesced),
    .stalled     (stalled),
    .hyst_quiesce(hyst_q),
    .hyst_stall  (hyst_s),
    .wake        (wake),
    .cg_override (cg_override),
    .te          (te),
    .gclk        (gclk),
    .gated       (gated)
  );

  // -- the clock, and the previous step of everything ----------------------
  // Every step's flops are test/formal/fv_gclk.v's (read_slang has no
  // $global_clock).
  logic started;
  fv_gclk_q0 u_started (.d(1'b1), .q(started));
  logic clk_p, gclk_p, gated_p, rst_n_p, q_p, s_p, w_p, o_p, te_p, v_p;
  fv_gclk_q u_prev [9:0] (
    .d({clk,   gclk,   gated,   rst_n,   quiesced, stalled, wake, cg_override, te,   valid}),
    .q({clk_p, gclk_p, gated_p, rst_n_p, q_p,      s_p,     w_p,  o_p,         te_p, v_p}));
  logic rose;
  assign rose = started && clk && !clk_p;
  logic fell;
  assign fell = started && !clk && clk_p;
  // Each phase lasts one step or two, freely: with a clock that toggled on
  // every step, nothing could ever change MID-phase, and the glitch an AND
  // gate makes would be unrepresentable rather than absent.
  logic held_p;
  fv_gclk_q u_held (.d(started && (clk == clk_p)), .q(held_p));
  always @* if (started) assume (!(clk == clk_p && held_p));

`ifndef FV_ASYNC
  // Driven by flops on clk: a change lands only at a rising step.
  always @* if (started && !rose)
    assume (rst_n == rst_n_p && quiesced == q_p && stalled == s_p &&
            wake == w_p && cg_override == o_p && te == te_p && valid == v_p);
`ifdef FV_EPISODE
  logic [HW-1:0] hq_p, hs_p;
  fv_gclk_q u_hyst [2*HW-1:0] (.d({hyst_q, hyst_s}), .q({hq_p, hs_p}));
  always @* if (started && !rose) assume (hyst_q == hq_p && hyst_s == hs_p);
`endif
`endif

  // -- the gated clock is clean, whatever the enable does -------------------
  logic g_rise;
  assign g_rise = started && gclk && !gclk_p;
  logic g_fall;
  assign g_fall = started && !gclk && gclk_p;
  always @* begin
    glitch_high_only: assert (!gclk || clk);
    glitch_rise:      assert (!g_rise || rose);
    glitch_fall:      assert (!g_fall || fell);
  end

`ifndef FV_ASYNC
  // -- the decision is the edge ---------------------------------------------
  // `gated` in the cycle's last step is what the next rising edge does.
  always @* if (rose) edge_decides: assert (gclk == !gated_p);

  // -- cycle behaviour, sampled at the edge that ends each cycle ------------
  // The gate flops the reset, the block's reports and the override before
  // any use (CG-5, RST-1), so each acts a cycle late: rd, qd, sd and od are
  // they, a cycle ago. History of the last HQ / HS / HOLD cycles, cleared by
  // that reset: the model the gate is held to, deliberately not built the
  // way the gate is.
  logic            rd, qd, sd, od;
  logic [HQ-1:0]   qh;
  logic [HS-1:0]   sh;
  logic [HOLD:0]   wh;     // the wake is registered: HOLD + 1 cycles open
  initial begin qh = '0; sh = '0; wh = '0; end
  always @(posedge clk) begin
    rd <= rst_n;
    qd <= quiesced;
    sd <= stalled;
    od <= cg_override;
    qh <= !rd ? '0 : HQ'({qh, qd});
    sh <= !rd ? '0 : HS'({sh, sd});
    wh <= !rd ? '0 : (HOLD+1)'({wh, wake});
  end
  // No `wake` term: this cycle's wake reaches the gate a cycle later.
  logic exp_gated;
  assign exp_gated = rd && !te && !od && !(|wh) &&
                   ((&qh) || (&sh));

  // Flops power up anything (formalff -ff2anyinit), the gate's counters as
  // real ones do; the cycle properties hold from the first edge of the
  // gate's own (flopped) reset on.
  logic reset_seen;
  initial reset_seen = 1'b0;
  always @(posedge clk) if (!rd && started) reset_seen <= 1'b1;
  // ...and the first cycle is one, as the top's is: the checker below has
  // flops of its own that mean nothing before it.
  always @(posedge clk) if (!reset_seen) assume (!rst_n);

  always @(posedge clk) if (started && reset_seen) begin
`ifndef FV_Q33
`ifndef FV_REACH
    spec:             assert (gated == exp_gated);
    wake_second_edge: assert (!(rd && wh[0] && gated));
    wake_hold:        assert (!(rd && (|wh) && gated));
    override_opens: assert (!(od && gated));
    reset_opens:    assert (!(!rd && gated));
    te_opens:       assert (!(te && gated));
`endif
`endif
  end

`ifdef FV_EPISODE
  // -- the thresholds as CSRs: promised from the start of a steady run -----
  // Each run's length, counted on (not saturating at the threshold, as the
  // gate's counters do), the threshold in its last cycle, and whether the
  // threshold held that value through all of it. A run of n cycles reaches
  // threshold t when n >= max(t, 1).
  localparam int RW = HW + 1;
  logic [RW-1:0] qrun, srun;
  logic [HW-1:0] qthr, sthr;
  logic          qok, sok;
  always @(posedge clk) begin
    if (!rd) begin
      qrun <= '0;
      srun <= '0;
      qok  <= 1'b1;
      sok  <= 1'b1;
    end else begin
      qrun <= !qd ? '0 : ((&qrun) ? qrun : qrun + 1'b1);
      srun <= !sd ? '0 : ((&srun) ? srun : srun + 1'b1);
      qok  <= !qd || qrun == '0 || (qok && hyst_q == qthr);
      sok  <= !sd || srun == '0 || (sok && hyst_s == sthr);
    end
    qthr <= hyst_q;
    sthr <= hyst_s;
  end
  logic ep_q;
  assign ep_q = qrun != '0 && qrun >= RW'(qthr);
  logic ep_s;
  assign ep_s = srun != '0 && srun >= RW'(sthr);
  logic exp_gated_ep;
  assign exp_gated_ep = rd && !te && !od && !(|wh) && (ep_q || ep_s);
  always @(posedge clk) if (started && reset_seen && qok && sok)
    episode: assert (gated == exp_gated_ep);
`endif

`ifdef FV_Q33
  // -- Q-33, both halves, as ccv_common_chk_wake states them about THIS gate ---
  // The sender's half assumed, the receiver's asserted: the gate keeps
  // wake_keeps_rx (running LAT cycles after any wake), and so any sender
  // keeping its half never lands a valid on a withheld edge.
  // Reset as the gate sees it: flopped once, as every receiver and sender
  // flops it, so they leave reset in the same cycle (the reset contract);
  // and held until that flop has been seen low, since it powers up anything.
  ccv_common_chk_wake #(.MODE(`CCV_MODE_ASSUME), .RX_MODE(`CCV_MODE_ASSERT),
                     .LAT(ccv_params_pkg::CCV_WAKE_LAT), .RX_HOLD(2)) u_contract (
    .clk       (clk),
    .rst_n     (rd && reset_seen),
    .rx_gated  (gated),
    .wake_seen (wake),
    .valid_seen(valid)
  );
  always @(posedge clk) if (started && reset_seen && rd)
    q33_valid_meets_clock: assert (!(valid && gated));

  // A lead valid: its payload lands the cycle after it. A valid in the last
  // cycle of a wake's window, T + LAT, whatever the block reports, has its
  // payload captured by the edge that ends T + LAT + 1 (AR rev 343).
  localparam int LAT = ccv_params_pkg::CCV_WAKE_LAT;
  logic [LAT:0] wk_h;    // [k]: a wake k + 1 cycles ago
  logic         v_q;     // a valid last cycle: its payload lands now
  always @(posedge clk) begin
    if (!(rd && reset_seen)) begin
      wk_h <= '0;
      v_q  <= 1'b0;
    end else begin
      wk_h <= (LAT+1)'({wk_h, wake});
      v_q  <= valid;
    end
  end
  always @(posedge clk) if (started && reset_seen && rd)
    q33_lead_payload: assert (!(v_q && wk_h[LAT] && gated));
`endif

`ifdef FV_REACH
  // Asserted false: their counterexamples ARE the witnesses.
  logic slept_q;
  initial slept_q = 1'b0;
  always @(posedge clk)
    slept_q <= (gated && reset_seen && rd) ? 1'b1 : (valid ? 1'b0 : slept_q);
  always @(posedge clk) if (started && reset_seen) begin
    reach_gated: assert (!gated);
    reach_woken: assert (!(valid && !gated && slept_q && rd));
  end
`endif
`endif

endmodule
