// SYU's RTL in the SV top, the model beside it (CCV_SYU_RTL; TI-958).
// PCA's wrapper (test/pca/ccv_pca_svh.sv) is the pattern.
//
// Under CCV_SYU_RTL the top's ccv_syu is this wrapper, in place of the DPI
// shim rtl/top/dpi/ccv_syu.sv. It holds two blocks on the same inputs:
//   u_rtl     SYU's block top (rtl/syu/ccv_syu.sv, or test/syu/top/'s copy
//             until TI's swap; as ccv_syu_rtl, test/syu/svh.py prep), whose
//             outputs drive the top's nets: the machine runs on the RTL. The
//             trace ids alone (CCV_TRACE's _tid, which the RTL ties to 0)
//             are the shadow's, so the host's checks find each message's
//             oracle record;
//   u_shadow  the C++ SYU through its DPI shim (syu_dpi), whose outputs
//             drive nothing. Run it as the model (CCV_SYU_IMPL=model).
// Each cycle the wrapper writes, with +ccv_syu_svh=BASE:
//   BASE.vcd  every plain port, the inputs and the shadow's outputs, as
//             ccv-skel's --port-dump writes them: the model's side;
//   BASE.obs  the RTL's outputs, one line a cycle.
// `test/syu/svh.py compare BASE` holds the RTL to the model on them every
// cycle and prints "syu=rtl divergences=N".
//
// Control +ccv_syu_svh_flip: bit 0 of every release to OOE flipped on the
// top's syu_ooe_rel_payload (the record keeps the RTL's own value), which
// the host's end-of-run compare must catch.
//
// Simulation only; Verilator, with CCV_TRACE (the shim needs it).
`include "ccv_interfaces.svh"

/* verilator lint_off UNUSEDSIGNAL */
module ccv_syu (
  `include "ccv_syu_ports.svh"
  `include "ccv_syu_svh_ports.svh"
);
  // The RTL's clock gate held open (cg_override): in this top every other
  // block is a DPI shim, whose wake ports sit inactive (gen-top), so a gate
  // that slept would sleep through its neighbours' first message. The gate
  // is held by SYU's own top bench (test/syu/syu_top_tb.sv, its wake and
  // gate checks). -DCCV_SYU_SVH_GATE keeps it, for a top whose neighbours
  // drive their wakes.
`ifndef CCV_SYU_SVH_GATE
  initial force u_rtl.u_cg.cg_override = 1'b1;
`endif

`include "ccv_syu_svh_gen.svh"
endmodule
