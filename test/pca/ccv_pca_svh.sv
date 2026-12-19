// PCA's RTL in the SV top, the model beside it (CCV_PCA_RTL; TI-827 (c)).
// RCU's wrapper (test/rcu/ccv_rcu_svh.sv) is the pattern.
//
// Under CCV_PCA_RTL the top's ccv_pca is this wrapper, in place of the DPI
// shim rtl/top/dpi/ccv_pca.sv. It holds two blocks on the same inputs:
//   u_rtl     rtl/pca/ccv_pca.sv (as ccv_pca_rtl, test/pca/svh.py prep), whose
//             outputs drive the top's nets: the machine runs on the RTL. The
//             trace ids alone (CCV_TRACE's _tid, which the RTL ties to 0)
//             are the shadow's, so the host's checks find each message's
//             oracle record;
//   u_shadow  the C++ PCA through its DPI shim (pca_dpi), whose outputs
//             drive nothing.
// Each cycle the wrapper writes, with +ccv_pca_svh=BASE:
//   BASE.vcd  every plain port, the inputs and the shadow's outputs, as
//             ccv-skel's --port-dump writes them: the model's side;
//   BASE.obs  the RTL's outputs, one line a cycle.
// `test/pca/svh.py compare BASE` holds the RTL to the model on them every
// cycle and prints "pca=rtl divergences=N".
//
// Control +ccv_pca_svh_flip: bit 0 of every restored row's data flipped on
// the top's pca_rcu_mig (the record keeps the RTL's own value), which the
// host's end-of-run compare must catch.
//
// Simulation only; Verilator, with CCV_TRACE (the shim needs it).
`include "ccv_interfaces.svh"

/* verilator lint_off UNUSEDSIGNAL */
module ccv_pca (
  `include "ccv_pca_ports.svh"
);
  // The RTL's clock gate held open (cg_override): in this top every other
  // block is a DPI shim, whose wake ports sit inactive (gen-top), so a gate
  // that slept would sleep through its neighbours' first message. The gate
  // is held by PCA's own benches and formal (test/pca). -DCCV_PCA_SVH_GATE
  // keeps it, for a top whose neighbours drive their wakes.
`ifndef CCV_PCA_SVH_GATE
  initial force u_rtl.u_cg.cg_override = 1'b1;
`endif

`include "ccv_pca_svh_gen.svh"
endmodule
