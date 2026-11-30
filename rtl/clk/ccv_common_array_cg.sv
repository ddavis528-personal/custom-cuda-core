//===-- ccv_common_array_cg.sv - an array's coded clock gate ----------------===//
//
// Spec: docs/rtl-coding-style.md, "Array clock gates: MACRO-4" (DA,
//       2026-11-28); docs/clock-gate.md, "Array clock gates".
//
// The clock of every hard macro (rtl/macro/: ccv_common_sram_1rw,
// ccv_common_rf_1r1w, _be) comes from one of these (MACRO-4): a macro's own
// internal clock gating is not relied on alone, and the ungated clock load
// does not grow one for one with the number of arrays (Daniel, 2026-11-28).
// One gate may clock several macros of its module. It is the second, and
// last, home of the ctech ICG (CCV-L27): the cell and nothing else.
//
//   en       the gate's enable, from the instantiating module's own flops
//            (CG-5) within CCV_NGD_CG_EN NGD (CG-2), as every clock gate's;
//            its DCGE, the share of its enabled edges on which a macro it
//            clocks has work (an access, or an SRAM read's data edge), is
//            held in the idle, medium and high scenarios to a floor by its
//            fanout k, the macro clk pins it drives: 75 - 25 (k - 1) / 7
//            percent up to k = 8, CCV_DCGE_ARRAY_MIN_PCT (50) from there
//            (DA 2026-11-28, TI-615). No 8-flop minimum: it clocks macros,
//            not flops. tools/check-cg.py. A gate that clocks a
//            ccv_common_sram_1rw opens on its ce and on the edge after it
//            (DI-90): that edge is the read's data edge, and the macro's
//            sram_ce_every_other assertion, like the silicon, samples ce
//            only on the edges it gets, so a gate open on ce alone hides
//            the idle cycle after an access and two accesses two cycles
//            apart fire it. An RF (ccv_common_rf_1r1w) needs no such edge.
//   test_en  the scan override: gclk runs whenever it is set. It goes to
//            the cell's own test-enable pin, as scan expects (the cell ORs
//            it ahead of its latch), so there is no logic here at all. A
//            DFT pin, class "dft" like a macro's scan_en: ported up to the
//            block's top module and tied off in its wrapper
//            (params/bist.json), untimed by check-ngd, and exempt from CG-5
//            by its name alone.
//
// Combinational, no flops: check-ngd times it as a unit (test/common/
// ngd-units.json), its enable an endpoint at the ICG; a unit that
// instantiates it names it under "blackbox", as it does the ICG.
//===----------------------------------------------------------------------===//

module ccv_common_array_cg (
  input  logic clk,         // the module's clock
  input  logic en,          // from the module's own flops (CG-5)
  input  logic test_en,     // scan: run whatever en says (DFT; tied off)
  output logic gclk         // the macros' clock
);
  ccv_common_ctech_icg u_icg (
    .clk (clk),
    .en  (en),
    .te  (test_en),
    .gclk(gclk)
  );
endmodule
