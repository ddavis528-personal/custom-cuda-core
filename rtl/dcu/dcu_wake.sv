//===-- dcu_wake.sv - DCU's outbound wakes: inbound wakes and pending work --===//
//
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab: "Wake: 3 inbound channel wakes ... it drives the
//       wake of each channel it sends on, at least CCV_WAKE_LAT = 4 cycles
//       before valid", and the module partition's dcu_wake row), with the
//       terms DI-180 (9) proposed and MA confirmed (rev 501).
//
// DCU sends on six channels: ccv_dcu_miu_rsp, ccv_dcu_miu_fill_ntc,
// ccv_dcu_miu_cred, ccv_dcu_mlc_req, ccv_dcu_mlc_probe_ack and
// ccv_dcu_cru_err. Each of their valids follows, by at least
// CCV_WAKE_LAT, either an inbound channel's wake (a request, a fill or a
// probe that lands no sooner than CCV_WAKE_LAT after it) or work DCU
// already holds: a bank's lookup queue or waiter entry, a live miss buffer,
// a held fill buffer, a held writeback buffer, a dcu_fix entry, a probe
// buffer, a park entry or a store-data entry. Each such term is a flop in
// its own module, which says it is busy while the entry is held; this
// module ORs the three inbound wakes and every term and flops the OR once.
// The six wakes are that one flop: they are the same signal, and one flop
// keeps the module's flops (the flopped reset and this) inside its
// allowance with no enable, which CG-5 could not take from the inputs.
//
// Timing: a term high from T - 5 to T (an entry held at least a cycle
// before the work it makes leaves; every DCU valid is a flop's, a cycle
// after the entry's own flop at the latest) raises the wake at T - 4. An
// inbound wake at W lands its valid at W + 4 at the earliest, and DCU's
// first outbound valid from it is at least a cycle later; the wake rises
// at W + 1. Both hold the wake through the valid, as long as the term or
// the inbound wake does.
//
// Stage tags count from the terms' flops at 01.
//
// The reference is the bench's value model (test/dcu/wake_tb.cpp): the
// wake as the OR of last cycle's terms, and every valid it times woken
// CCV_WAKE_LAT ahead.
//
// Control (test/dcu/cg-build.sh builds it): CCV_CTL_WAKE_NO_WB (the
// writeback buffer's term dropped, MA rev 498 (2)): a writeback's
// MLC request, with only its buffer held, meets no wake, and the bench
// fails.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_wake #(
  localparam int NB  = ccv_params_pkg::CCV_DCU_BANKS,   // 8
  localparam int NIW = 3,                                // inbound wakes
  localparam int NOW = 6                                 // outbound channels
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // The inbound wakes: ccv_miu_dcu_req, ccv_mlc_dcu_rsp, ccv_mlc_dcu_probe.
  input  logic [NIW-1:0]         iw_cc01h,
  // The busy terms, each from its module's own flops.
  input  logic [NB-1:0]          lq_cc01h,   // dcu_bctl: a lookup queue or waiter entry held
  input  logic [NB-1:0]          ms_cc01h,   // dcu_mshr: a live miss buffer
  input  logic [NB-1:0]          sd_cc01h,   // dcu_bstd: a store-data entry held
  input  logic                   fb_cc01h,   // dcu_fill: a fill buffer held
  input  logic                   wb_cc01h,   // dcu_wb: a writeback buffer held
  input  logic                   fx_cc01h,   // dcu_fix: an entry held
  input  logic                   pr_cc01h,   // dcu_prb: a probe buffer held
  input  logic                   pk_cc01h,   // dcu_park: an entry held
  // The outbound wakes: dcu_miu_rsp, dcu_miu_fill_ntc, dcu_miu_cred,
  // dcu_mlc_req, dcu_mlc_probe_ack, dcu_cru_err, in that order.
  output logic [NOW-1:0]         ow_cc02h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

`ifdef CCV_CTL_WAKE_NO_WB
  logic wbt_cc01h;   // the control: the writeback buffer's term dropped
  assign wbt_cc01h = 1'b0;
`else
  logic wbt_cc01h;
  assign wbt_cc01h = wb_cc01h;
`endif
  logic any_cc01h;
  assign any_cc01h = (|iw_cc01h) || (|lq_cc01h) || (|ms_cc01h) || (|sd_cc01h) ||
                   fb_cc01h || wbt_cc01h || fx_cc01h || pr_cc01h || pk_cc01h;
  logic w_q_cc02h;
  always_ff @(posedge dcu_core_clk) begin
    w_q_cc02h <= !rst_r01h && any_cc01h;
  end
  assign ow_cc02h = {NOW{w_q_cc02h}};
  // The bench times its valids at CCV_WAKE_LAT 4 (test/dcu/wake_tb.cpp);
  // a term flop a cycle ahead and this flop give the lead at any LAT up to 4.
  if (ccv_params_pkg::CCV_WAKE_LAT != 4) begin : g_lat
    $error("dcu_wake: CCV_WAKE_LAT is not 4; recheck the terms' lead");
  end
endmodule
`undef CCV_CLK
`undef CCV_RST
