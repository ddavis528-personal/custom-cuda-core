//===-- ccv_common_array_scan.sv - scan flops around a hard macro -----------===//
//
// Spec: docs/rtl-coding-style.md, "Array test and repair", scan around the
//       array (DA, 2026-11-28).
//
// A hard macro is no scan cell: without these, every data path ending at an
// array's inputs or starting from its read data would lose its scan
// coverage. Each macro wrapper (rtl/macro/) instantiates one, and nothing
// else does:
//
//   shadow_q  a shadow flop on every array input (ce/we or re/we, the
//             addresses, the write data, the byte mask where there is one;
//             never the bist_ and rep_ pins), sampling it: the logic in
//             front of the array is observed;
//   inj_q     an injection flop on every bit of the read data, capturing the
//             array's own rdata (so the array's output is observed too); the
//             wrapper muxes it onto its rdata while scan_en is set, so the
//             logic after the array is controlled.
//
// All of them are one inferred clock gate, enable scan_en, so in mission
// mode (scan_en tied to 0 at the block's top wrapper, params/bist.json) the
// clock never reaches them: check-cg measures this module as a unit (test/
// common/cg-units.json) and finds that gate closed in every functional
// scenario. scan_en is a DFT pin, class "dft", exempt from CG-5 by its name
// alone. Each register is (* keep *): nothing in the design reads shadow_q,
// and synthesis would remove it otherwise; the scan chain reads it.
//
// No reset: scan loads them. Every output is straight from a flop.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"

`define CCV_CLK clk
`define CCV_RST 1'b0

module ccv_common_array_scan #(
  parameter int IW = 1,                  // array input bits sampled
  parameter int OW = 1                   // read data bits
) (
  input  logic          clk,
  input  logic          scan_en,         // DFT: tied to 0 in mission mode
  input  logic [IW-1:0] in_d,            // the array's inputs, as its pins hold them
  input  logic [OW-1:0] rd,              // the array's read data
  output logic [OW-1:0] inj_q            // the injection flops, for the wrapper's mux
);
  /* verilator lint_off UNUSEDSIGNAL */
  (* keep *) logic [IW-1:0] shadow_q;    // read by the scan chain alone
  /* verilator lint_on UNUSEDSIGNAL */
  (* keep *) logic [OW-1:0] inj_r;

  always_ff @(posedge clk) begin
    if (scan_en) begin
      shadow_q <= in_d;
      inj_r    <= rd;
    end
  end

  assign inj_q = inj_r;

  `CCV_ASSERT_KNOWN(scan_en_known, scan_en)
endmodule

`undef CCV_CLK
`undef CCV_RST
