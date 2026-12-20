//===-- dcu_mon.sv - DCU's MWAIT monitor (PF-64) ----------------------------===//
//
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab, "Monitor for MWAIT (PF-64)", rev 279; MA's price at
//       rev 552: the compare beside the write from flops, gated on
//       any-armed, a fill over a way counted as its eviction), TI-808 (the
//       ports ccv_dcu_mwake and ccv_rau_dcu_clr), DI-233 (the model).
//
// A table of CCV_WARP_CONTEXTS (32) entries keyed by warp context, each
// valid, trig and the line's place in the cache (set, way). An entry
// survives a park.
//
//   Arm.  dcu_bctl's lead (al) a cycle ahead of the arm's lookup result
//         (A), from its flops (CG-5). At A: the tag hit, the set and way it
//         hit, and the warp (arm_warp). This module flops them (A+1) and
//         writes the entry at A+1: valid, the set and way, and trig = a
//         miss (a miss wakes at once, the arm's line not held) or a write
//         to the line at A (raced against the arm's own set and way) or at
//         A+1 (against this module's flops of them). A re-arm overwrites.
//   Compare. Each write port (the 8 banks' writes: a store, a fill, an
//         atomic; and dcu_prb's invalidation or a UE's) names (set, way)
//         in the cycle it writes; it is compared with every valid entry in
//         that cycle and a match sets trig a cycle on. A fill over a way is
//         that way's write, so an eviction sets trig too.
//   Wake. ccv_dcu_mwake, one a cycle: the first entry by warp id whose
//         trig is set (not one being armed this cycle) is sent from flops a
//         cycle on, and its valid and trig clear (the wake frees the
//         entry). A write at W is woken at W+2 at the earliest.
//   Clear. ccv_rau_dcu_clr is RAU's broadcast, outside links.json, so it
//         goes straight into its entry flop (cq; AR's rev 285 (5)), as
//         pca_eng's kill: from here on "a clear" is cq, the port's mask a
//         cycle late (the spec allows a late clear: a legal spurious wake).
//         cq is written under any-armed, an arm's lead or pending, or cq
//         itself (CG-5), so it holds zero while it is off; a mask that
//         comes then has nothing to clear. A clear clears valid and trig;
//         it wins over a same-cycle trig, an arm or a pick (no wake goes
//         out), and a clear at A drops the arm in flight.
//
// Gating: an entry's set and way (12 flops) under its own arm to another
// line; valid and trig (64) under any-armed or an arm pending, waived
// and charged to the DCU block's 2% (CG-3 on trig in medium and high, CG-4
// on valid; MA rev 564, re:DI-236, rule (b)); the arm's flops
// under its lead; the clear's entry flops (32) under any-armed, an arm or
// cq itself; the reset, the lead and the wake's 6 flops are outside
// (8).
//
// Stage tags: the arm's lead at 01, its result and the write ports at 02,
// the arm's flops and the table at 03, the wake at 04.
//
// The reference is the bench's value model (test/dcu/mon_tb.cpp).
//
// Control (test/dcu/cg-build.sh builds it): CCV_CTL_MON_NO_PRB (the probe
// port's compare dropped): an invalidated line never wakes its waiter, and
// the bench fails.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_mon #(
  localparam int NE  = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int WI  = ccv_params_pkg::CCV_W_WARP_ID,       // 5
  localparam int WS  = ccv_prov_pkg::CCV_W_DCU_SET,         // 9
  localparam int WW  = $clog2(ccv_prov_pkg::CCV_DCU_WAYS),  // 3
  localparam int NB  = ccv_params_pkg::CCV_DCU_BANKS,       // 8
  localparam int NW  = NB + 1                               // write ports: banks, then the probe's
) (
  input  logic                 dcu_core_clk,
  input  logic                 rst_n,
  // The arm: dcu_bctl's lead a cycle ahead, then its lookup's result.
  input  logic                 al_cc01h,
  input  logic                 ahit_cc02h,
  input  logic [WS-1:0]        aset_cc02h,
  input  logic [WW-1:0]        away_cc02h,
  input  logic [WI-1:0]        awarp_cc02h,
  // The writes, a port each: valid, set, way.
  input  logic [NW-1:0]        wv_cc02h,
  input  logic [NW*WS-1:0]     wset_cc02h,
  input  logic [NW*WW-1:0]     wway_cc02h,
  // ccv_rau_dcu_clr.
  input  logic [NE-1:0]        clr_cc02h,
  // ccv_dcu_mwake.
  output logic                 mwv_cc04h,
  output logic [WI-1:0]        mwid_cc04h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

`ifdef CCV_CTL_MON_NO_PRB
  localparam int NC = NB;   // the control: the probe port not compared
`else
  localparam int NC = NW;
`endif

  // The arm's lead, flopped (CG-5).
  logic am_q_cc02h;
  always_ff @(posedge dcu_core_clk) begin
    am_q_cc02h <= !rst_r01h && al_cc01h;
  end

  // The clear's entry flop (see Clear above): the port goes straight in.
  logic           ap_q_cc03h, ahit_q_cc03h, r0_q_cc03h, ak_q_cc03h;
  logic [NE-1:0]  v_q_cc03h, t_q_cc03h;
  logic [NE-1:0] cq_q_cc03h;
  logic          cq_en_cc02h;
  assign cq_en_cc02h = rst_r01h || am_q_cc02h || ap_q_cc03h || (|v_q_cc03h) || (|cq_q_cc03h);
  always_ff @(posedge dcu_core_clk) begin
    if (cq_en_cc02h) begin
      cq_q_cc03h <= rst_r01h ? '0 : clr_cc02h;
    end
  end

  // A write at A to the arm's own line, and a clear at A of its warp.
  logic [NC-1:0] r0p_cc02h;
  always_comb begin
    for (int k = 0; k < NC; k++)
      r0p_cc02h[k] = wv_cc02h[k] && wset_cc02h[k*WS +: WS] == aset_cc02h &&
                     wway_cc02h[k*WW +: WW] == away_cc02h;
  end
  logic r0_cc02h, ak_cc02h;
  assign r0_cc02h = |r0p_cc02h;
  assign ak_cc02h = cq_q_cc03h[awarp_cc02h];

  // The arm's flops: written under its lead, and once more as it leaves
  // (ap clears).
  logic [WS-1:0]  aset_q_cc03h;
  logic [WW-1:0]  away_q_cc03h;
  logic [WI-1:0]  awarp_q_cc03h;
  logic           ap_en_cc02h;
  assign ap_en_cc02h = rst_r01h || am_q_cc02h || ap_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (ap_en_cc02h) begin
      ap_q_cc03h    <= !rst_r01h && am_q_cc02h;
      ahit_q_cc03h  <= ahit_cc02h;
      r0_q_cc03h    <= r0_cc02h;
      ak_q_cc03h    <= ak_cc02h;
      aset_q_cc03h  <= aset_cc02h;
      away_q_cc03h  <= away_cc02h;
      awarp_q_cc03h <= awarp_cc02h;
    end
  end

  // A write at A+1 to the arm's line, against its flops.
  logic [NC-1:0] r1p_cc03h;
  always_comb begin
    for (int k = 0; k < NC; k++)
      r1p_cc03h[k] = wv_cc02h[k] && wset_cc02h[k*WS +: WS] == aset_q_cc03h &&
                     wway_cc02h[k*WW +: WW] == away_q_cc03h;
  end
  logic at_cc03h;   // the armed entry's trig
  assign at_cc03h = !ahit_q_cc03h || r0_q_cc03h || (|r1p_cc03h);

  // The table.
  logic [WS-1:0]  eset_q_cc03h [NE];
  logic [WW-1:0]  eway_q_cc03h [NE];

  // Which entry is armed this cycle (one-hot).
  logic [NE-1:0] arm_cc03h;
  always_comb begin
    for (int i = 0; i < NE; i++)
      arm_cc03h[i] = ap_q_cc03h && awarp_q_cc03h == WI'(i);
  end

  // The compare: each valid entry against each write.
  logic [NE-1:0] hit_cc03h;
  always_comb begin
    for (int i = 0; i < NE; i++) begin
      hit_cc03h[i] = 1'b0;
      for (int k = 0; k < NC; k++)
        hit_cc03h[i] |= wv_cc02h[k] && wset_cc02h[k*WS +: WS] == eset_q_cc03h[i] &&
                        wway_cc02h[k*WW +: WW] == eway_q_cc03h[i];
      hit_cc03h[i] &= v_q_cc03h[i];
    end
  end

  // The pick: the first triggered entry not being armed, from flops.
  logic [NE-1:0] pr_cc03h, pk_cc03h;
  assign pr_cc03h = t_q_cc03h & v_q_cc03h & ~arm_cc03h;
  assign pk_cc03h = pr_cc03h & ~(pr_cc03h - NE'(1));   // lowest set bit
  logic [WI-1:0] pid_cc03h;
  always_comb begin
    pid_cc03h = '0;
    for (int i = 0; i < NE; i++)
      if (pk_cc03h[i]) pid_cc03h |= WI'(i);
  end
  logic fire_cc03h;   // a pick no clear takes
  assign fire_cc03h = |(pk_cc03h & ~cq_q_cc03h);

  // Valid and trig, under any-armed or an arm pending.
  logic vt_en_cc03h;
  assign vt_en_cc03h = rst_r01h || ap_q_cc03h || (|v_q_cc03h);
  logic [NE-1:0] vd_cc03h, td_cc03h;
  always_comb begin
    for (int i = 0; i < NE; i++) begin
      if (cq_q_cc03h[i] || pk_cc03h[i]) begin
        vd_cc03h[i] = 1'b0;
        td_cc03h[i] = 1'b0;
      end else if (arm_cc03h[i]) begin
        vd_cc03h[i] = !ak_q_cc03h;
        td_cc03h[i] = !ak_q_cc03h && at_cc03h;
      end else begin
        vd_cc03h[i] = v_q_cc03h[i];
        td_cc03h[i] = t_q_cc03h[i] || hit_cc03h[i];
      end
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (vt_en_cc03h) begin
      v_q_cc03h <= rst_r01h ? '0 : vd_cc03h;
      t_q_cc03h <= rst_r01h ? '0 : td_cc03h;
    end
  end

  // An entry's line, under its own arm.
  for (genvar i = 0; i < NE; i++) begin : g_ent
    logic se_en_cc03h;
    // A re-arm on the line it holds writes nothing (CG-3); the compare is
    // of this module's flops (CG-5).
    assign se_en_cc03h = arm_cc03h[i] &&
                         (aset_q_cc03h != eset_q_cc03h[i] || away_q_cc03h != eway_q_cc03h[i]);
    always_ff @(posedge dcu_core_clk) begin
      if (se_en_cc03h) begin
        eset_q_cc03h[i] <= aset_q_cc03h;
        eway_q_cc03h[i] <= away_q_cc03h;
      end
    end
  end

  // The wake, from flops.
  logic           mwv_q_cc04h;
  logic [WI-1:0]  mwid_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    mwv_q_cc04h  <= !rst_r01h && fire_cc03h;
    mwid_q_cc04h <= pid_cc03h;
  end
  assign mwv_cc04h  = mwv_q_cc04h;
  assign mwid_cc04h = mwid_q_cc04h;

  `CCV_ASSERT_KNOWN(mon_clr_known, clr_cc02h)

endmodule
`undef CCV_CLK
`undef CCV_RST
