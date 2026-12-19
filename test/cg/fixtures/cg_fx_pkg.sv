// check-cg fixture: a package, as rtl/generated/ holds them (ccv_ops_pkg),
// which the block read does not list. cg_fx_pkgimp imports it.
// tools/check-cg.py --selftest (the block read in a --unit run; EI, re TI-913).
`ifndef CG_FX_PKG_SV
`define CG_FX_PKG_SV
package cg_fx_pkg;
  localparam int unsigned W = 4;
endpackage
`endif
