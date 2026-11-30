// tools/check-skel.sh's array-macro lockstep (test/vl/vl_sram_tb.cpp): each
// macro's behavioural view (rtl/macro/: the 1RW SRAM, the 1R1W register
// file, and the register file with byte enables) at a small, odd size -- a
// depth no power of two, a word no whole number of bytes where the macro
// allows it -- for the C++ model in sim/skel/sram.h to follow cycle for
// cycle. Only the _be register file has a byte mask (Daniel, 2026-11-17).
// u_1rw, u_rfbe and u_rf leave their BIST and repair pins off (the
// tie-off, every mission-mode instance's); u_1rwr (over 8 KiB of data, so
// with column repair), u_rfber and u_rfr drive them all (DA rulings TI-474
// to TI-476), and their scan_en (scan_en4..6; Daniel, 2026-11-28): with it
// set, rdata is the scan injection flops'.
module vl_sram_top (
  input  logic        clk,
  input  logic        ce,
  input  logic        we,
  input  logic [3:0]  addr,
  input  logic [36:0] wdata,
  output logic [36:0] rdata,
  input  logic        re2,
  input  logic [3:0]  raddr2,
  output logic [55:0] rdata2,
  input  logic        we2,
  input  logic [3:0]  waddr2,
  input  logic [55:0] wdata2,
  input  logic [6:0]  wmask2,
  input  logic        re3,
  input  logic [2:0]  raddr3,
  output logic [31:0] rdata3,
  input  logic        we3,
  input  logic [2:0]  waddr3,
  input  logic [31:0] wdata3,
  // u_1rwr: 2080 words of 37 bits, 32 of them data (8320 bytes: column repair).
  input  logic        ce4, we4,
  input  logic [11:0] addr4,
  input  logic [36:0] wdata4,
  output logic [36:0] rdata4,
  input  logic        bist_en4, bist_ce4, bist_we4,
  input  logic [11:0] bist_addr4,
  input  logic [36:0] bist_wdata4,
  input  logic        rep_row_en4,
  input  logic [11:0] rep_row4,
  input  logic        rep_col_en4,
  input  logic [5:0]  rep_col4,
  input  logic        scan_en4,
  // u_rfber: u_rfbe's shape.
  input  logic        re5, we5,
  input  logic [3:0]  raddr5, waddr5,
  input  logic [55:0] wdata5,
  input  logic [6:0]  wmask5,
  output logic [55:0] rdata5,
  input  logic        bist_en5, bist_re5, bist_we5,
  input  logic [3:0]  bist_raddr5, bist_waddr5,
  input  logic [55:0] bist_wdata5,
  input  logic [6:0]  bist_wmask5,
  input  logic        rep_row_en5,
  input  logic [3:0]  rep_row5,
  input  logic        scan_en5,
  // u_rfr: u_rf's shape.
  input  logic        re6, we6,
  input  logic [2:0]  raddr6, waddr6,
  input  logic [31:0] wdata6,
  output logic [31:0] rdata6,
  input  logic        bist_en6, bist_re6, bist_we6,
  input  logic [2:0]  bist_raddr6, bist_waddr6,
  input  logic [31:0] bist_wdata6,
  input  logic        rep_row_en6,
  input  logic [2:0]  rep_row6,
  input  logic        scan_en6
);
  ccv_common_sram_1rw #(.W(37), .D(12)) u_1rw (.clk, .ce, .we, .addr, .wdata, .rdata);
  ccv_common_rf_1r1w_be #(.W(56), .D(10)) u_rfbe (
    .clk, .re(re2), .raddr(raddr2), .rdata(rdata2),
    .we(we2), .waddr(waddr2), .wdata(wdata2), .wmask(wmask2));
  ccv_common_rf_1r1w #(.W(32), .D(6)) u_rf (
    .clk, .re(re3), .raddr(raddr3), .rdata(rdata3),
    .we(we3), .waddr(waddr3), .wdata(wdata3));
  ccv_common_sram_1rw #(.W(37), .D(2080), .DATA_W(32)) u_1rwr (
    .clk, .ce(ce4), .we(we4), .addr(addr4), .wdata(wdata4), .rdata(rdata4),
    .bist_en(bist_en4), .bist_ce(bist_ce4), .bist_we(bist_we4), .bist_addr(bist_addr4),
    .bist_wdata(bist_wdata4), .rep_row_en(rep_row_en4), .rep_row(rep_row4),
    .rep_col_en(rep_col_en4), .rep_col(rep_col4), .scan_en(scan_en4));
  ccv_common_rf_1r1w_be #(.W(56), .D(10)) u_rfber (
    .clk, .re(re5), .raddr(raddr5), .rdata(rdata5),
    .we(we5), .waddr(waddr5), .wdata(wdata5), .wmask(wmask5),
    .bist_en(bist_en5), .bist_re(bist_re5), .bist_raddr(bist_raddr5), .bist_we(bist_we5),
    .bist_waddr(bist_waddr5), .bist_wdata(bist_wdata5), .bist_wmask(bist_wmask5),
    .rep_row_en(rep_row_en5), .rep_row(rep_row5), .scan_en(scan_en5));
  ccv_common_rf_1r1w #(.W(32), .D(6)) u_rfr (
    .clk, .re(re6), .raddr(raddr6), .rdata(rdata6),
    .we(we6), .waddr(waddr6), .wdata(wdata6),
    .bist_en(bist_en6), .bist_re(bist_re6), .bist_raddr(bist_raddr6), .bist_we(bist_we6),
    .bist_waddr(bist_waddr6), .bist_wdata(bist_wdata6),
    .rep_row_en(rep_row_en6), .rep_row(rep_row6), .scan_en(scan_en6));
endmodule
