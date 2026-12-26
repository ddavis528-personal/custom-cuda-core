// check-cg fixture: a blackboxed child that imports cg_fx_pkg, which its
// parent's unit lists only in "files" (MI-267: the ccv_miu unit's children
// import miu_kind_pkg). The replay harness compiles the unit's package
// files, so it builds; without them Verilator refuses the import.
// tools/check-cg.py --selftest (8d).
module cg_fx_bbimp
  import cg_fx_pkg::*;
(
  input  logic         clk,
  input  logic [W-1:0] d,
  output logic [W-1:0] q
);
  always_ff @(posedge clk) q <= d;
endmodule
