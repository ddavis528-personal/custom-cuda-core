// check-cg fixture: a module that imports cg_fx_pkg and no block instantiates.
// Read with the block's files and the package left out, the block read fails
// ("unknown package"), as dec_slot's bare import of ccv_ops_pkg failed the
// gate's read of rcu and pca (EI, re TI-913); with the package listed it
// elaborates. tools/check-cg.py --selftest.
module cg_fx_pkgimp
  import cg_fx_pkg::*;
(
  input  logic         clk,
  input  logic [W-1:0] d,
  output logic [W-1:0] q
);
  always_ff @(posedge clk) q <= d;
endmodule
