// A stand-in for gen-top's rtl/top/ports/ccv_syu_bist_ports.svh (TI-958,
// SA-31 (2)), until TI's params/bist.json rows for SYU write that file.
// It holds the same lines gen-top's gen_bist_ports would write for those
// rows. Only the staged top's benches read it, from test/syu/top/, and
// rtl/top/ports comes first on their include path, so the generated file
// wins once it exists. TI's commit with the rows removes this one.
  , input  logic bist_g1_en
  , input  logic bist_g1_re
  , input  logic [4:0] bist_g1_raddr
  , input  logic bist_g1_we
  , input  logic [4:0] bist_g1_waddr
  , input  logic [255:0] bist_g1_wdata
  , input  logic rep_bar_rf0_row_en
  , input  logic [4:0] rep_bar_rf0_row
  , input  logic rep_bar_rf1_row_en
  , input  logic [4:0] rep_bar_rf1_row
  , input  logic scan_en
  , input  logic test_en
