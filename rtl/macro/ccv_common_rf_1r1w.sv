//===-- ccv_common_rf_1r1w.sv - 1R1W register-file macro: behavioural view ---===//
//
// Spec: docs/rtl-coding-style.md, "Hard macros" (AR register rev 344; TI
//       revs 408-410; MA-3, MA-15 item 5; DA tab rev 123 and MA-16, which
//       made it a register file in place of the 1R1W SRAM; byte enables
//       only on ccv_common_rf_1r1w_be, Daniel, 2026-11-17).
//
// An array that needs a read and a write together, or unrestricted
// every-cycle access, is a register file, never an SRAM (an SRAM is one
// port, every other cycle: ccv_common_sram_1rw) and never a flop array.
// Its area is 3 times an SRAM's per bit (DA tab rev 123;
// CCV_MACRO_AREA_RF_PCT), the weight any area report gives it. This file is the macro's behavioural view, for
// simulation; synthesis and the gate's depth and clock-gating checks read
// it -lib, ports only (see ccv_common_sram_1rw.sv). It is one of the
// three places a memory array is written (rtl/macro/).
//
// ONE READ PORT AND ONE WRITE PORT on one clock, each usable every cycle,
// W bits wide, D words deep, whole words only: a register file that must
// write part of a word is ccv_common_rf_1r1w_be, the same with a byte mask,
// at 1.5 times this one's area per bit (Daniel, 2026-11-17). Every input is
// sampled at the rising edge of clk, by the macro's own input register, the
// stage boundary:
//   we         write: wdata replaces the word at waddr.
//   re         read: rdata is word raddr from the next cycle on. A read of
//              the word written in the same cycle returns the OLD word
//              (read before write).
//   neither    rdata holds the last word read (not X).
//
// The timing model, storage and enables are ccv_common_sram_1rw's, with
// the register file's own knobs (CCV_NGD_RF_*; Daniel, 2026-11-17): raddr,
// re, waddr and we set up a decode plus CCV_NGD_RF_ADDR_MARGIN, wdata
// CCV_NGD_RF_DATA_SETUP; rdata launches at the read mux / 1.5 plus
// CCV_NGD_RF_READ_GUARD. No storage counts as flops, and re and we come
// from the parent's own flops (CG-5).
//
// Test and repair (DA rulings TI-474 to TI-476; docs/rtl-coding-style.md,
// "Array test and repair"), as ccv_common_sram_1rw's: bist_en overrides
// the whole interface (bist_re, bist_raddr, bist_we, bist_waddr and
// bist_wdata stand for its pins; rdata is BIST's read data too), and one
// spare row outside the array takes every access to word rep_row while
// rep_row_en is set, the array's row neither written nor read. No register
// file holds over CCV_MACRO_COL_REPAIR_BYTES (8 KiB is its largest), so
// none has a spare column. Each pin defaults to its tie-off (zero), is
// ported up to the block's top wrapper and tied off there until BIST
// insertion; BIST_GROUP names its broadcast group (MACRO-3).
//
// No reset: the macro has none. Its contents are unknown until written.
//
// Scan around the array (DA, 2026-11-28; docs/rtl-coding-style.md, "Array
// test and repair"): a hard macro is no scan cell, so the wrapper keeps the
// scan coverage of the paths that end at it and start from it.
//   scan_en      a DFT pin, class "dft": defaulted to its tie-off, 0, ported
//                up and tied off at the block's top wrapper like the BIST
//                pins (params/bist.json). With it 0, the macro is bit for bit
//                what it was without it. ccv_common_array_scan holds a shadow
//                flop on every functional input (re, raddr, we, waddr, wdata;
//                never a bist_ or rep_ pin) and an injection flop on every
//                rdata bit, capturing the array's own read data, all one
//                clock gate enabled by scan_en, so their clock never toggles
//                in mission mode; with scan_en set, rdata is the injection
//                flops' (one 2:1 mux, which check-ngd's rdata launch pays:
//                macro_ref("scanmux")).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"

module ccv_common_rf_1r1w #(
  parameter int W = 64,                       // bits per word
  parameter int D = 64,                       // words, 2 or more
  // Read by check-ngd's MACRO-3 alone, not by the view.
  /* verilator lint_off UNUSEDPARAM */
  parameter int BIST_GROUP = 0,               // BIST broadcast group: 0 alone, n > 0 shared (MACRO-3)
  /* verilator lint_on UNUSEDPARAM */
  localparam int AW = $clog2(D)
) (
  input  logic          clk,
  input  logic          re,
  input  logic [AW-1:0] raddr,
  output logic [W-1:0]  rdata,
  input  logic          we,
  input  logic [AW-1:0] waddr,
  input  logic [W-1:0]  wdata,
  // BIST and repair, each defaulted to its tie-off (see Test and repair).
  input  logic          bist_en = 1'b0,
  input  logic          bist_re = 1'b0,
  input  logic [AW-1:0] bist_raddr = '0,
  input  logic          bist_we = 1'b0,
  input  logic [AW-1:0] bist_waddr = '0,
  input  logic [W-1:0]  bist_wdata = '0,
  input  logic          rep_row_en = 1'b0,
  input  logic [AW-1:0] rep_row = '0,
  // Scan (DFT), defaulted to its tie-off (see Scan around the array).
  input  logic          scan_en = 1'b0
);
`define CCV_CLK clk
`define CCV_RST 1'b0
  // The array's D rows and the spare row, D.
  logic [W-1:0] mem_q [D+1];
  logic [W-1:0] rdata_q;
  // BIST's override: the whole interface.
  logic          e_re;
  assign e_re = bist_en ? bist_re : re;
  logic          e_we;
  assign e_we = bist_en ? bist_we : we;
  logic [AW-1:0] e_raddr;
  assign e_raddr = bist_en ? bist_raddr : raddr;
  logic [AW-1:0] e_waddr;
  assign e_waddr = bist_en ? bist_waddr : waddr;
  logic [W-1:0]  e_wdata;
  assign e_wdata = bist_en ? bist_wdata : wdata;
  // The repair: each port's physical row, the spare's D.
  logic [AW:0]   rrow;
  assign rrow = rep_row_en && e_raddr == rep_row ? (AW+1)'(D) : {1'b0, e_raddr};
  logic [AW:0]   wrow;
  assign wrow = rep_row_en && e_waddr == rep_row ? (AW+1)'(D) : {1'b0, e_waddr};
  logic          wr_en;
  assign wr_en = e_we;
  logic          rd_en;
  assign rd_en = e_re;

  always_ff @(posedge clk) begin
    if (wr_en) mem_q[wrow] <= e_wdata;
  end

  // Nonblocking: the read samples the array as it stood before this
  // edge's write, which is read before write.
  always_ff @(posedge clk) begin
    if (rd_en) rdata_q <= mem_q[rrow];
  end

  // Scan around the array: shadow flops on the functional inputs, injection
  // flops on the read data, one clock gate on scan_en.
  logic [W-1:0] inj_q;
  ccv_common_array_scan #(.IW(2 + 2 * AW + W), .OW(W)) u_scan (
    .clk, .scan_en, .in_d({re, raddr, we, waddr, wdata}), .rd(rdata_q), .inj_q);

  assign rdata = scan_en ? inj_q : rdata_q;

  `CCV_ASSERT_KNOWN(rf_bist_en_known, bist_en)
  `CCV_ASSERT_KNOWN(rf_scan_en_known, scan_en)
  `CCV_ASSERT_KNOWN(rf_re_known, e_re)
  `CCV_ASSERT_KNOWN(rf_we_known, e_we)
  `CCV_ASSERT_KNOWN_IF(rf_raddr_known, e_re, e_raddr)
  `CCV_ASSERT_KNOWN_IF(rf_waddr_known, e_we, e_waddr)
  `CCV_ASSERT(rf_raddr_in_range, !e_re || 32'(e_raddr) < D)
  `CCV_ASSERT(rf_waddr_in_range, !e_we || 32'(e_waddr) < D)
  `CCV_ASSERT_KNOWN(rf_rep_row_en_known, rep_row_en)
  `CCV_ASSERT_KNOWN_IF(rf_rep_row_known, rep_row_en, rep_row)
  `CCV_ASSERT(rf_rep_row_in_range, !rep_row_en || 32'(rep_row) < D)
`undef CCV_CLK
`undef CCV_RST
endmodule
