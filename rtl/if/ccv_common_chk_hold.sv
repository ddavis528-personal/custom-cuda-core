//===-- ccv_common_chk_hold.sv - a level that holds a channel back ----------===//
//
// Spec: schema/interfaces.json level_hold (AR 497, MA-67, MI-141, TI-718);
//       docs/skeleton.md
// One instance per channel instance whose schema entry declares a
// level_hold; clk/rst_n are generic formals.
//
// A level_hold names a 1-bit common-port fabric that runs into the
// channel's SOURCE, and an offset: with the level standing at the source's
// input in cycle t - OFFSET, the source offers nothing on any slot of the
// channel in cycle t. The first is slot_guar, DCU to MIU: while a DCU late
// answer has waited CCV_DCU_PARK_W cycles for a ccv_dcu_miu_rsp slot, MIU
// sends no ccv_miu_dcu_req lookup, so the answer finds its slot.
//
// `level` is the fabric as the source's input sees it this cycle; `valid`
// the channel instance's slots where the bank watches them. The generator
// adds to OFFSET the cycles between the source's port and that point (its
// boundary flop and the repeater stages in its own wrapper), so the rule
// is the schema's offset at the source's ports in both hosts.
//===----------------------------------------------------------------------===//
`include "ccv_if.svh"

`define CCV_CLK clk
`define CCV_RST !rst_n

module ccv_common_chk_hold #(
  parameter int MODE   = `CCV_MODE_ASSERT,
  parameter int N      = 1,        // slots in the channel instance
  parameter int OFFSET = 2         // cycles from the level to the held valid
) (
  input logic         clk,
  input logic         rst_n,
  input logic         level,
  input logic [N-1:0] valid
);

  // [k]: the level k+1 cycles ago.
  logic [OFFSET-1:0] level_ago;
  always_ff @(posedge clk) begin
    if (!rst_n) level_ago <= '0;
    else        level_ago <= OFFSET'({level_ago, level});
  end
  logic held;
  assign held = level_ago[OFFSET-1];

  `CCV_CONTRACT_M(MODE, level_hold, !(held && (valid != '0)))

  // -- satisfiability (§3.3): the level can stand, and a lookup can go ----
  `CCV_IF_SAT(level_stood, held)
  `CCV_IF_SAT(sent_unheld, !held && (valid != '0))

endmodule

`undef CCV_CLK
`undef CCV_RST
