//===-- bad_v95.sv - lint fixture for CCV-L31, no Verilog-95 type --------===//
//
// Spec: docs/rtl-coding-style.md, CCV-L31
//
// Every violation is intentional. tools/check-1d.sh fails if any rule stops
// firing here. DO NOT FIX THE VIOLATIONS IN THIS FILE.
//
// reference_v95 declares in each refused form (Daniel, 2026-12-12): a wire
// with a value, a plain wire, a reg, a wire port, and a design `logic` with
// a value (only an initial value). old_cy01h is the one check-1d's fixture
// ratchet excuses. reference_plain declares each the allowed way and must
// stay clean; the ratchet lists it, so the stale-entry control has a module
// it read.
//===----------------------------------------------------------------------===//

module reference_v95 (
  input  logic       core_clk,
  input  logic [3:0] a_cy00h,
  output wire  [3:0] y_cy01h
);

  wire [3:0] w_cy00h = a_cy00h & 4'h5;
  wire       p_cy00h;
  reg  [3:0] r_cy01h;
  logic [3:0] i_cy00h = a_cy00h;
  wire [3:0] old_cy01h = r_cy01h;

  assign p_cy00h = |w_cy00h;

  always_ff @(posedge core_clk) begin
    r_cy01h <= i_cy00h ^ {4{p_cy00h}};
  end

  assign y_cy01h = old_cy01h;

endmodule

module reference_plain (
  input  logic       core_clk,
  input  logic [3:0] a_cy00h,
  output logic [3:0] y_cy01h
);

  localparam logic [3:0] K = 4'h5;

  logic [3:0] w_cy00h;
  logic [3:0] r_cy01h;

  assign w_cy00h = a_cy00h & K;

  function automatic logic [3:0] f(input logic [3:0] v);
    logic [3:0] t;
    t = v;
    f = t;
  endfunction

  always_ff @(posedge core_clk) begin
    r_cy01h <= f(w_cy00h);
  end

  assign y_cy01h = r_cy01h;

endmodule
