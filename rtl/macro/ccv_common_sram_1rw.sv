//===-- ccv_common_sram_1rw.sv - one-port SRAM hard macro: behavioural view ---===//
//
// Spec: docs/rtl-coding-style.md, "Hard macros" (AR register rev 344; TI
//       revs 408-410; MA-3, MA-15 item 5; no byte enables, Daniel,
//       2026-11-17).
//
// A large data or tag array is a hard macro, never a flop array. This file
// is the macro's behavioural view, for simulation; synthesis and the gate's
// depth and clock-gating checks read it -lib, ports only (a unit names it
// under "blackbox", as it does the ctech ICG), since a hard macro has
// nothing inside to measure. Only rtl/macro/'s views write a memory array.
//
// ONE PORT, W bits wide, D words deep, whole words only, accessed
// at most every other cycle (DA, 2026-11-16, DA tab rev 123; MA-16): a 6T
// array's bank is busy the cycle after an access, so ce is never set two
// cycles running, and every-cycle bandwidth comes from banking. An array
// that needs every cycle, or a read and a write together, is a register
// file (ccv_common_rf_1r1w), not this. An SRAM has NO BYTE ENABLES
// (Daniel, 2026-11-17): it writes whole words, and an array that must
// write part of a word is a register file with them (ccv_common_rf_1r1w_be,
// 1.5 times a register file's area per bit) or merges the bytes itself. Every input is sampled at the rising
// edge of clk, as the macro's own input register does it -- that register
// is the stage boundary:
//   ce && we   write: wdata replaces the word at addr; a write takes the
//              port's cycle, so nothing is read.
//   ce && !we  read: rdata is word addr from two cycles on (the address
//              registered at the edge that samples ce, the data at the
//              edge after it, the bank busy in between).
//   !ce        nothing: the array holds, and rdata holds after a read's
//              data has arrived.
// rdata holds the last word read until the next read's data (not X), so a
// lockstep check of two models compares it on every cycle.
//
// The timing model (tools/check-ngd.py, NGD-8; Daniel, 2026-11-17): every
// input pin is a timing endpoint and rdata a start point, never a path
// through, each dearer than a flop's: addr, ce and we set up a one-hot
// decode of D words plus CCV_NGD_SRAM_ADDR_MARGIN before the edge, wdata
// CCV_NGD_SRAM_DATA_SETUP; rdata launches at a static W-bit D:1
// read mux / 1.5 (CCV_NGD_MACRO_READ_DYN_PCT) + CCV_NGD_SRAM_READ_GUARD,
// the decode and mux measured as check-ngd times any logic. Storage is
// not flops: check-cg counts none of it. ce and we must come from the
// parent's own flops (CG-5), as every enable does.
//
// SECDED (DA rulings TI-474 to TI-476, Daniel, 2026-11-17): every SRAM
// holds SECDED ECC, its check bits in its word, the encode and decode the
// block's own logic (rtl/common/ccv_common_secded_enc, _syn, _fix), never
// this wrapper's. The word is W bits: DATA_W data bits in code words of
// ECC_K data bits each, each with its check bits, so W = DATA_W + (DATA_W /
// ECC_K) x R(ECC_K), R(k) = clog2(k + clog2(k) + 1) + 1 ((72,64), (137,128)).
// The parameters only describe the word: check-ngd's MACRO-1 holds W to
// them, and counts the size limit and the array efficiency on DATA_W x D
// (TI-475 (2), TI-476 (2)), the shape limit on W.
//
// Test and repair (DA rulings TI-474 to TI-476; docs/rtl-coding-style.md,
// "Array test and repair"): the wrapper holds the BIST override and the
// repair, never ECC logic.
//   bist_en      overrides the whole functional interface: bist_ce, bist_we,
//                bist_addr and bist_wdata stand for ce, we, addr and wdata
//                (rdata is BIST's read data too). With it, everything below
//                (the every-other-cycle rule, the repair) holds as for the
//                functional port.
//   rep_row_en,  one spare row, outside the array: every access to word
//   rep_row      rep_row, read or write, goes to the spare row instead; the
//                array's row is neither written nor read.
//   rep_col_en,  one spare column, on an instance over
//   rep_col      CCV_MACRO_COL_REPAIR_BYTES of data (COL_REPAIR, DATA_W x D
//                / 8 bytes): bit rep_col of every word, the spare row's
//                too, is the spare column's, never the array column's. An
//                instance without COL_REPAIR never sets rep_col_en.
// Every one is sampled at the edge, as the functional pins are, and is
// static in mission mode. They are ported up, unchanged, through every
// parent to the block's top wrapper and tied off there until BIST
// insertion (the port-up rule; BIST_GROUP names the instance's broadcast
// group, MACRO-3): each has a default, its tie-off (all zero), so an
// instance that leaves them off is a mission-mode instance, bit for bit
// the macro without them. check-ngd times none of them (NGD-8's class
// "bist": they are tied off), and check-cg holds none to CG-5.
//
// No reset: an SRAM has none. Its contents are unknown until written.
//
// Scan around the array (DA, 2026-11-28; docs/rtl-coding-style.md, "Array
// test and repair"): a hard macro is no scan cell, so the wrapper keeps the
// scan coverage of the paths that end at it and start from it.
//   scan_en      a DFT pin, class "dft": defaulted to its tie-off, 0, ported
//                up and tied off at the block's top wrapper like the BIST
//                pins (params/bist.json). With it 0, the macro is bit for bit
//                what it was without it. ccv_common_array_scan holds a shadow
//                flop on every functional input (ce, we, addr, wdata;
//                never a bist_ or rep_ pin) and an injection flop on every
//                rdata bit, capturing the array's own read data, all one
//                clock gate enabled by scan_en, so their clock never toggles
//                in mission mode; with scan_en set, rdata is the injection
//                flops' (one 2:1 mux, which check-ngd's rdata launch pays:
//                macro_ref("scanmux")).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"

module ccv_common_sram_1rw #(
  parameter int W = 72,                       // bits per word, check bits included
  parameter int D = 64,                       // words, 2 or more
  // Read by check-ngd's MACRO-1 and MACRO-3 alone (see SECDED, above), not
  // by the view.
  /* verilator lint_off UNUSEDPARAM */
  parameter int DATA_W = 64,                  // data bits per word (MACRO-1 counts these)
  parameter int ECC_K = DATA_W,               // data bits per SECDED code word
  parameter int BIST_GROUP = 0,               // BIST broadcast group: 0 alone, n > 0 shared (MACRO-3)
  /* verilator lint_on UNUSEDPARAM */
  localparam int AW = $clog2(D),
  localparam int CW = W > 1 ? $clog2(W) : 1,
  // CCV_MACRO_COL_REPAIR_BYTES (params/ccv_params.json; check-ngd holds
  // this copy to it): column repair over it.
  localparam int COL_REPAIR_BYTES = 8192,
  localparam bit COL_REPAIR = 64'(DATA_W) * 64'(D) > 64'(COL_REPAIR_BYTES) * 64'd8
) (
  input  logic          clk,
  input  logic          ce,
  input  logic          we,
  input  logic [AW-1:0] addr,
  input  logic [W-1:0]  wdata,
  output logic [W-1:0]  rdata,
  // BIST and repair, each defaulted to its tie-off (see Test and repair).
  input  logic          bist_en = 1'b0,
  input  logic          bist_ce = 1'b0,
  input  logic          bist_we = 1'b0,
  input  logic [AW-1:0] bist_addr = '0,
  input  logic [W-1:0]  bist_wdata = '0,
  input  logic          rep_row_en = 1'b0,
  input  logic [AW-1:0] rep_row = '0,
  input  logic          rep_col_en = 1'b0,
  input  logic [CW-1:0] rep_col = '0,
  // Scan (DFT), defaulted to its tie-off (see Scan around the array).
  input  logic          scan_en = 1'b0
);
`define CCV_CLK clk
`define CCV_RST 1'b0
  // The array's D rows and the spare row, D.
  logic [W-1:0]  mem_q [D+1];
  logic          scol_q [D+1];                // the spare column (COL_REPAIR)
  logic [W-1:0]  rdata_q;
  logic [AW:0]   rrow_q;
  logic [CW-1:0] rcol_q;
  logic          rcol_on_q;
  logic          rd_pend_q, ce_q;
  // BIST's override: the whole interface.
  logic           e_ce;
  assign e_ce = bist_en ? bist_ce : ce;
  logic           e_we;
  assign e_we = bist_en ? bist_we : we;
  logic [AW-1:0]  e_addr;
  assign e_addr = bist_en ? bist_addr : addr;
  logic [W-1:0]   e_wdata;
  assign e_wdata = bist_en ? bist_wdata : wdata;
  // The repair: the physical row (the spare's is D) and the spare column.
  logic [AW:0]    row;
  assign row = rep_row_en && e_addr == rep_row ? (AW+1)'(D) : {1'b0, e_addr};
  logic           col_on;
  assign col_on = COL_REPAIR && rep_col_en;
  logic           wr_en;
  assign wr_en = e_ce & e_we;
  logic           rd_en;
  assign rd_en = e_ce & ~e_we;
  logic           rd_done_en;
  assign rd_done_en = rd_pend_q;

  always_ff @(posedge clk) begin
    if (wr_en) begin
      for (int b = 0; b < W; b++) begin
        if (!(col_on && 32'(rep_col) == b)) mem_q[row][b] <= e_wdata[b];
      end
      if (col_on) scol_q[row] <= e_wdata[rep_col];
    end
  end

  // A read: the address at the edge that samples ce, the word at the next.
  always_ff @(posedge clk) begin
    ce_q      <= e_ce;
    rd_pend_q <= rd_en;
  end

  always_ff @(posedge clk) begin
    if (rd_en) begin
      rrow_q    <= row;
      rcol_on_q <= col_on;
      rcol_q    <= rep_col;
    end
  end

  always_ff @(posedge clk) begin
    if (rd_done_en) begin
      rdata_q <= mem_q[rrow_q];
      if (rcol_on_q) rdata_q[rcol_q] <= scol_q[rrow_q];
    end
  end

  // Scan around the array: shadow flops on the functional inputs, injection
  // flops on the read data, one clock gate on scan_en.
  logic [W-1:0] inj_q;
  ccv_common_array_scan #(.IW(2 + AW + W), .OW(W)) u_scan (
    .clk, .scan_en, .in_d({ce, we, addr, wdata}), .rd(rdata_q), .inj_q);

  assign rdata = scan_en ? inj_q : rdata_q;

  // An unknown control or index on a real SRAM corrupts what it touches:
  // prohibited (docs/rtl-coding-style.md, X-propagation).
  `CCV_ASSERT_KNOWN(sram_bist_en_known, bist_en)
  `CCV_ASSERT_KNOWN(sram_scan_en_known, scan_en)
  `CCV_ASSERT_KNOWN(sram_ce_known, e_ce)
  `CCV_ASSERT_KNOWN_IF(sram_we_known, e_ce, e_we)
  `CCV_ASSERT_KNOWN_IF(sram_addr_known, e_ce, e_addr)
  `CCV_ASSERT(sram_addr_in_range, !e_ce || 32'(e_addr) < D)
  `CCV_ASSERT_KNOWN(sram_rep_row_en_known, rep_row_en)
  `CCV_ASSERT_KNOWN_IF(sram_rep_row_known, rep_row_en, rep_row)
  `CCV_ASSERT(sram_rep_row_in_range, !rep_row_en || 32'(rep_row) < D)
  `CCV_ASSERT_KNOWN(sram_rep_col_en_known, rep_col_en)
  `CCV_ASSERT_KNOWN_IF(sram_rep_col_known, rep_col_en, rep_col)
  `CCV_ASSERT(sram_rep_col_in_range, !rep_col_en || 32'(rep_col) < W)
  // Column repair only where the instance has its spare column.
  `CCV_ASSERT(sram_rep_col_needs_repair, !rep_col_en || COL_REPAIR)
  // Every other cycle at most (DA tab rev 123): the bank is busy the cycle
  // after an access. Sampled on the edges this macro gets: behind a
  // ccv_common_array_cg, the gate opens on ce and on the edge after it (the
  // read's data edge; DI-90), or this sees no idle cycle between accesses.
  `CCV_ASSERT(sram_ce_every_other, !(e_ce && ce_q))
`undef CCV_CLK
`undef CCV_RST
endmodule
