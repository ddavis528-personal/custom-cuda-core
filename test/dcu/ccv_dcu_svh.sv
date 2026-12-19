// DCU's RTL in the SV top, the model beside it (CCV_DCU_RTL; MA 630, the
// Phase 2d exit). PCA's wrapper (test/pca/ccv_pca_svh.sv) is the pattern.
//
// Under CCV_DCU_RTL the top's ccv_dcu is this wrapper, in place of the DPI
// shim rtl/top/dpi/ccv_dcu.sv. It holds two blocks on the same inputs:
//   u_rtl     rtl/dcu/ccv_dcu.sv (as ccv_dcu_rtl, test/dcu/svh.py prep), whose
//             outputs drive the top's nets: the machine runs on the RTL. The
//             trace ids alone (CCV_TRACE's _tid, which the RTL ties to 0)
//             are the shadow's, so the host's checks find each message's
//             oracle record. Every tp_* input (rtl/dcu/ccv_dcu.tp.txt) is
//             tied 0: the run holds the RTL to the L1-hit path only, and
//             the wrapper checks it every cycle (MA 637): the shadow's
//             first event of any test port's class prints
//             "tp-idle: <class> (<its ports>) cycle N" and fails the run;
//   u_shadow  the C++ DCU through its DPI shim (dcu_dpi), whose outputs
//             drive nothing.
// Each cycle the wrapper writes, with +ccv_dcu_svh=BASE:
//   BASE.vcd  every plain port, the inputs and the shadow's outputs, as
//             ccv-skel's --port-dump writes them: the model's side;
//   BASE.obs  the RTL's outputs, one line a cycle.
// `test/dcu/svh.py compare BASE` holds the RTL to the model on them every
// cycle and prints "dcu=rtl divergences=N".
//
// Warm start (MA 635): +ccv_dcu_svh_warm=FILE preloads the RTL's tag, data
// and fold arrays from `test/dcu/svh.py warm`'s file, the lines the model
// preloads under CCV_DCU_WARM. Cold, or one line of two, must fail on the
// tp-idle line first: the first miss is a shadow event.
//
// Control +ccv_dcu_svh_flip: bit 0 of every response's payload flipped on
// the top's dcu_miu_rsp (the record keeps the RTL's own value), which the
// host's end-of-run compare must catch.
//
// The interim top's clock gate is already held open (cg_override tied 1 in
// rtl/dcu/ccv_dcu.sv), so nothing is forced here.
//
// Simulation only; Verilator, with CCV_TRACE (the shim needs it).
`include "ccv_interfaces.svh"

/* verilator lint_off UNUSEDSIGNAL */
module ccv_dcu (
  `include "ccv_dcu_ports.svh"
);
`include "ccv_dcu_svh_gen.svh"
endmodule
