//===-- ccv_common_cr_dst.sv - a credited channel's credit return -----------===//
//
// Spec: docs/rtl-coding-style.md, "Credit ends" (TI-537, Daniel 2026-11-23;
//       TI-595 v3 with TI-596 (A), TI-597, TI-598 (D); AR 415, 426-429).
//
// The receiving end's credit return, one channel slot (or WIDTH pulse
// slots). It takes the parent's flopped reset and adds no stage.
//
//   PULSE 1: credit_o[i] is a flop of valid_in[i], the credit returned the
//     cycle the payload lands (channel.h CreditAt::Landing); nothing else
//     is built. Refused with FLOPPED 1 (a flopped end's credit is from
//     logic), REL_MAX > 0 or RET_MAX > 1.
//   PULSE 0: credits owed, owed_q, and the release ports, at either end:
//     land_rel  the message landing this cycle is released now (credit on
//               landing, per message)
//     land_hold the message landing this cycle is held, released later by
//               rel_n (only one of the two in a cycle)
//     rel_n     held messages released this cycle, 0 .. REL_MAX
//   Every cycle with any owed or released goes out as a credit:
//     credit = owed_q != 0 | land_rel | rel_n != 0
//   one a cycle (RET_MAX 1, credit_o: WIDTH copies of the one bit, for a
//   fanout that wants its own flops), or up to RET_MAX a cycle as a count,
//   credit_n (RET_MAX > 1); owed_q holds the rest a cycle, as channel.h's
//   CreditAt::Release does.
//   FLOPPED only places the credit. FLOPPED 1: the end's boundary flop is
//   the wrapper's, so credit is that expression from logic, no credit
//   flop: the receiving twin of NGD-5's named exception, the boundary valid
//   through the block's release decision and this OR to the wrapper's credit
//   flop (AR 434 (1)). FLOPPED 0 (a no_flop end): the same expression into
//   credit_q.
// owed_bound holds owed_q within DEPTH: a release with no message held
// behind it, or a credit not taken off what is owed, trips it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"

`define CCV_CLK clk
`define CCV_RST !rst_n

module ccv_common_cr_dst #(
  parameter bit FLOPPED = 1'b1,
  parameter bit PULSE   = 1'b0,
  parameter int DEPTH   = 4,
  parameter int WIDTH   = 1,
  parameter int REL_MAX = 0,
  parameter int RET_MAX = 1,
  localparam int RLW = (REL_MAX < 1) ? 1 : $clog2(REL_MAX + 1),
  localparam int CNW = (RET_MAX < 1) ? 1 : $clog2(RET_MAX + 1)
) (
  input  logic             clk,
  input  logic             rst_n,        // the parent's, already flopped
  // valid_in is PULSE 1's, the rest PULSE 0's
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [WIDTH-1:0] valid_in,     // PULSE 1: the slots' valids
  input  logic             land_rel,
  input  logic             land_hold,
  input  logic [RLW-1:0]   rel_n,
  /* verilator lint_on UNUSEDSIGNAL */
  output logic [WIDTH-1:0] credit_o,     // RET_MAX 1
  output logic [CNW-1:0]   credit_n      // RET_MAX > 1
);
  if (PULSE && (FLOPPED || REL_MAX > 0 || RET_MAX > 1)) begin : g_bad_pulse
    $error("ccv_common_cr_dst: PULSE 1 takes FLOPPED 0, REL_MAX 0 and RET_MAX 1");
  end
  if (RET_MAX < 1) begin : g_bad_ret
    $error("ccv_common_cr_dst: RET_MAX is 1 or more");
  end

  if (PULSE) begin : g_pulse
    // A credit pulse a slot, its D the slot's valid on the wire.
    logic [WIDTH-1:0] pulse_q;
    always_ff @(posedge clk) begin
      if (!rst_n) pulse_q <= '0;
      else        pulse_q <= valid_in;
    end
    assign credit_o = pulse_q;
    assign credit_n = '0;
  end else begin : g_owed
    localparam int OW = $clog2(DEPTH + 1);
    localparam int TW = ((OW > RLW) ? OW : RLW) + 2;
    logic [OW-1:0] owed_q;
    logic  [TW-1:0] total;
    assign total = TW'(owed_q) + TW'(land_rel) + TW'(rel_n);
    logic  [TW-1:0] ret;
    assign ret = (total > TW'(RET_MAX)) ? TW'(RET_MAX) : total;
    logic  [TW-1:0] owed_d;
    assign owed_d = total - ret;
    always_ff @(posedge clk) begin
      if (!rst_n) owed_q <= '0;
      else        owed_q <= owed_d[OW-1:0];
    end
    if (FLOPPED) begin : g_logic
      assign credit_o = {WIDTH{total != '0}};
      assign credit_n = CNW'(ret);
    end else if (RET_MAX == 1) begin : g_flop
      logic [WIDTH-1:0] credit_q;     // WIDTH copies, one D
      always_ff @(posedge clk) begin
        if (!rst_n) credit_q <= '0;
        else        credit_q <= {WIDTH{total != '0}};
      end
      assign credit_o = credit_q;
      assign credit_n = CNW'(credit_q[0]);
    end else begin : g_flop_n
      logic [CNW-1:0] credit_n_q;
      always_ff @(posedge clk) begin
        if (!rst_n) credit_n_q <= '0;
        else        credit_n_q <= CNW'(ret);
      end
      assign credit_o = {WIDTH{credit_n_q != '0}};
      assign credit_n = credit_n_q;
    end
    `CCV_ASSERT(owed_bound, owed_d <= TW'(DEPTH))
    `CCV_ASSERT(land_one, !(land_rel && land_hold))
  end
endmodule

`undef CCV_CLK
`undef CCV_RST
