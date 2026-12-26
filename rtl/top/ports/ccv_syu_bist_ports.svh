// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// BIST and repair ports of ccv_syu (params/bist.json; DA rulings
// TI-474 to TI-476): its macros' BIST and repair pins, ported up. Included
// after ccv_syu_ports.svh in the module header, in the stub, the DPI
// shim and the real RTL alike. Its wrapper ties each to zero until BIST
// insertion: none reaches the pin ring.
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
