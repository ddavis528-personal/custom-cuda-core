//===-- fv_gclk.v - formal harness primitive: a flop on the global clock --===//
//
// A flop that takes its input at EVERY solver step, the one clock Yosys's
// multiclock model (clk2fflogic) has under every other. read_slang has no
// `$global_clock` (SV's global clocking it does not lower), and every RTL and
// harness file goes through read_slang (Daniel, 2026-12-06), so this one
// primitive is read with read_verilog -formal, before read_slang, which
// links it as a module already in the design. Nothing else is read so.
//
//   fv_gclk_q   no initial value: any, as an unconstrained flop's
//   fv_gclk_q0  starts at 0
//
// One bit each, with no parameter: read_slang sees a module loaded before it
// only by its ports, so a vector is an instance array.
//
//===----------------------------------------------------------------------===//
// ccv-lint: exempt CCV-L31 -- read by check-formal's read_verilog -formal as Verilog-2005, where logic is no type (IN, 2026-12-12)
module fv_gclk_q (input d, output reg q);
  always @($global_clock) q <= d;
endmodule

module fv_gclk_q0 (input d, output reg q);
  initial q = 1'b0;
  always @($global_clock) q <= d;
endmodule
