//===-- bad_declare.sv - lint fixture for CCV-L30, declare before use ----===//
//
// Spec: docs/rtl-coding-style.md, CCV-L30
//
// Every violation is intentional. tools/check-1d.sh fails if any rule stops
// firing here. DO NOT FIX THE VIOLATIONS IN THIS FILE.
//
// reference_late reads late_cy01h before it declares it, which read_slang
// refuses without --allow-use-before-declare (Daniel, 2026-12-07).
// reference_early declares first and must stay clean; check-1d's fixture
// ratchet lists it, so the stale-entry control has a module it read.
//===----------------------------------------------------------------------===//

module reference_late (
  input  logic       core_clk,
  input  logic [3:0] a_cy00h,
  output logic [3:0] y_cy01h
);

  assign y_cy01h = late_cy01h;

  logic [3:0] late_cy01h;

  always_ff @(posedge core_clk) begin
    late_cy01h <= a_cy00h;
  end

endmodule

module reference_early (
  input  logic       core_clk,
  input  logic [3:0] a_cy00h,
  output logic [3:0] y_cy01h
);

  logic [3:0] early_cy01h;

  always_ff @(posedge core_clk) begin
    early_cy01h <= a_cy00h;
  end

  assign y_cy01h = early_cy01h;

endmodule
