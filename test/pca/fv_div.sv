// pca_div's formal harness (test/pca/run-formal.sh): the divergence landing
// (C) against a shadow of the landing written here, independently, in the
// PCA model's terms (sim/pca/pca_core.cpp: per cycle the kill, then a
// direction-0 command, then the state).
//
// Every input is free but for the environment's two promises, assumed:
//   no_second_open  RAU sends no direction-0 command for a warp already
//                   open, unless the kill in the same cycle takes it first
//                   (Q8: one open demotion a warp).
//   e14             a state lands only for a warp open (its command in this
//                   cycle or before) or dead (WA re:PI-14 (2); E14).
// Under them, for all time (PDR):
//   credit_bound    the credit returns at L+1 for every state, and at no
//                   other time (R10 at (C): progress bound 1).
//   write_exact     every RF's write enable at L+1 is the shadow's: an open
//                   warp's state is written, a dead one's dropped (Q8's
//                   open set and dead mask agree with the shadow's).
//   write_place     a write goes to the place the warp's command named.
//   div_in_exact    div_in at L+2 is the write's warp, unless the kill whose
//                   mask lands at L+1 takes it (R7).
// and pca_div's own assertions (div_e14, div_cmd_on_open,
// div_credit_at_release, div_write_live).
`include "ccv_if.svh"
`include "ccv_params_pkg.sv"
`include "ccv_assert.svh"
`define CCV_CLK clk
`define CCV_RST !up
module fv_div #(
  parameter int NW  = ccv_params_pkg::CCV_WARP_CONTEXTS,
  parameter int WW  = ccv_params_pkg::CCV_W_WARP_ID,
  parameter int WP  = ccv_params_pkg::CCV_W_PCA_PLACE,
  parameter int WD  = ccv_params_pkg::CCV_W_WARP_ID
                     + ccv_params_pkg::CCV_WARP_LANES * ccv_params_pkg::CCV_W_LANE_PC
                     + ccv_params_pkg::CCV_W_PC_UPPER + ccv_params_pkg::CCV_W_FAIR_PTR
                     + ccv_prov_pkg::CCV_W_FAIR_CNT + ccv_params_pkg::CCV_W_LANE_MASK,
  parameter int WC  = WW + 1 + WP
) (
  input logic clk,
  // ---- Free inputs: top-level ports, free in every cycle -------------------
  input logic          rst_n,
  input logic          fv, cv, kv,
  input logic [WD-1:0] fp,
  input logic [WC-1:0] cp,
  input logic [NW-1:0] km
);
  localparam int RFW = 212;
  localparam int NRF = (WD + RFW - 1) / RFW;

  // ---- Reset: rst_n free, assumed low for cycles 0 and 1 and high from
  // cycle 2 (IN-36). Every DUT flop starts anywhere (-ff2anyinit), its two
  // reset stages too, so the flopped reset is unknown in cycles 0 and 1
  // (run-formal.sh skips them: chformal -skip 2), low in 2 and 3, and high
  // from 4 (RST-2), every flop with a reset cleared. The reset input path is
  // exercised. No lead before cycle 4 ----------------------------------------
  logic [2:0] boot = '0;
  always_ff @(posedge clk) begin
    if (boot != 3'd5) boot <= boot + 3'd1;
  end
  logic up;       // every shadow flop has seen a clean cycle
  assign up = boot == 3'd5;
  always @(posedge clk) assume (rst_n == (boot >= 3'd2));
  always @(posedge clk) if (boot < 3'd4) assume (!fv && !cv && !kv);

  logic                 fcr;
  logic [NRF-1:0]       rwe;
  logic [NRF*WP-1:0]    rwa;
  logic [NRF*RFW-1:0]   rwd;
  logic                 dinv;
  logic [WW-1:0]        dinw;
  logic [NW-1:0]        dinh;
  // The kill epoch as RAU sends it: a count of the kill_valids before this
  // cycle. Ungated, every kill_valid lands on its own edge, so the epoch
  // never differs from pca_div's copy and the late-kill path stays idle.
  logic [1:0]           ep = 2'd0;
  always_ff @(posedge clk) begin
    ep <= ep + 2'(kv);
  end
  pca_div dut (
    .pca_core_clk (clk),
    .rst_n        (rst_n),
    .fv_cp00h     (fv),
    .fp_cp01h     (fp),
    .cv_cp00h     (cv),
    .cp_cp01h     (cp),
    .kv_cp00h     (kv),
    .km_cp01h     (km),
    .ke_cp01h     (ep),
    .fcr_cp02h    (fcr),
    .rwe_cp02h    (rwe),
    .rwa_cp02h    (rwa),
    .rwd_cp02h    (rwd),
    .dinv_cp03h   (dinv),
    .dinw_cp03h   (dinw),
    .dinh_cp03h   (dinh),
    .dbz_cp03h    ()
  );

  // ---- The shadow -----------------------------------------------------------
  // The leads, a cycle later: the payloads' cycle L.
  logic fq = 1'b0, cq = 1'b0, kq = 1'b0;
  always_ff @(posedge clk) begin
    fq <= fv;
    cq <= cv;
    kq <= kv;
  end
  // L's payloads, taken at L's edge as pca_div takes them: the shadow
  // decides in L+1, the stage pca_div's tables decide in, so what PDR must
  // find is that the two tables are equal, warp by warp.
  logic          f2 = 1'b0, c2 = 1'b0, k2 = 1'b0, cd2 = 1'b0;
  logic [WW-1:0] ws2 = '0, cw2 = '0;
  logic [WP-1:0] cpl2 = '0;
  logic [NW-1:0] km2 = '0;
  always_ff @(posedge clk) begin
    f2   <= fq;
    c2   <= cq;
    k2   <= kq;
    ws2  <= fp[WD-1 -: WW];
    cw2  <= cp[WC-1 -: WW];
    cd2  <= cp[WP];
    cpl2 <= cp[WP-1:0];
    km2  <= km;
  end
  logic [NW-1:0]    open = '0, dead = '0;
  logic [NW*WP-1:0] plc = '0;
  // Loops, not variable part-selects: no out-of-range x in the model.
  logic [WP-1:0] plw;
  always @(*) begin
    plw = '0;
    for (int i = 0; i < NW; i++) if (ws2 == WW'(i)) plw = plc[i*WP +: WP];
  end
  logic [NW-1:0] kmask;
  assign kmask = k2 ? km2 : '0;
  logic          c0;
  assign c0 = c2 && !cd2;
  logic [NW-1:0] cbit;
  assign cbit = c0 ? NW'(1) << cw2 : '0;
  // The kill, then the command, then the state.
  logic [NW-1:0] open_k;
  assign open_k = open & ~kmask;
  logic [NW-1:0] open_c;
  assign open_c = open_k | cbit;
  logic [NW-1:0] dead_c;
  assign dead_c = (dead | kmask) & ~cbit;
  logic          hit;
  assign hit = open_c[ws2];
  logic [WP-1:0] pl;
  assign pl = (c0 && cw2 == ws2) ? cpl2 : plw;

  // The environment, on L's payloads (a cycle on: the same trace).
  always @(posedge clk) if (up && c0) assume (!open_k[cw2]);              // no_second_open
`ifndef FV_NO_E14   // the control: without E14, div_e14 must fail
  always @(posedge clk) if (up && f2) assume (open_c[ws2] || dead_c[ws2]); // e14
`endif

  logic          we_q = 1'b0;   // L+1's write, for L+2's div_in
  logic [WW-1:0] w_q = '0;
  always_ff @(posedge clk) begin
    open <= f2 && hit ? open_c & ~(NW'(1) << ws2) : open_c;
    dead <= dead_c;
    for (int i = 0; i < NW; i++) if (c0 && cw2 == WW'(i)) plc[i*WP +: WP] <= cpl2;
    we_q <= f2 && hit;
    w_q  <= ws2;
  end
  // L+2: the write's warp, unless the kill whose mask lands at L+1 takes it.
  logic din;
  assign din = we_q && !(k2 && km2[w_q]);

  `CCV_ASSERT(credit_bound, fcr == f2)
  `CCV_ASSERT(write_exact, rwe == {NRF{f2 && hit}})
  `CCV_ASSERT(write_place, !(f2 && hit) || rwa == {NRF{pl}})
  `CCV_ASSERT(div_in_exact, dinv == din && (!din || dinw == w_q))
  `CCV_ASSERT(div_in_hot, !dinv || dinh == (NW'(1) << dinw))

`ifdef FV_REACH
  // Non-vacuity (run-formal.sh): each must FAIL, its counterexample the
  // witness that the assumptions leave the case reachable.
  `CCV_ASSERT(reach_write, !(f2 && hit))
  `CCV_ASSERT(reach_drop, !(f2 && !hit))
  `CCV_ASSERT(reach_write_with_cmd, !(f2 && c0 && cw2 == ws2))
  `CCV_ASSERT(reach_div_in_killed, !(we_q && k2 && km2[w_q]))
  `CCV_ASSERT(reach_dead_reopened, !(|(dead & cbit) && kmask == '0))
`endif
endmodule

`undef CCV_CLK
`undef CCV_RST
