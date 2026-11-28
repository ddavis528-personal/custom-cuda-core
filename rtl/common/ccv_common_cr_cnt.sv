//===-- ccv_common_cr_cnt.sv - a credited channel sender's credit count -----===//
//
// Spec: docs/rtl-coding-style.md, "Credit ends" (TI-537, Daniel 2026-11-23;
//       TI-595 v3 with TI-596 (A), TI-597, TI-598; AR 426-429; RA-160/162).
//
// The one credit counter of every credited RTL sending end (TI-537: no
// block keeps its own). ccv_common_cr_src wraps it for a one-spend-a-cycle
// sender; a sender that spends several a cycle instantiates it alone and
// decides from thr_q. It takes the parent's flopped reset, rst_n, and adds
// no reset stage of its own (latency 0 past the parent's).
//
//   next  = count - spend_n + credit_in + refund_n
//   count_q  <= next              the credits held, 0 .. DEPTH
//   thr_q[i] <= next >= THRESH[i] at least THRESH[i] held (16 bits each,
//                                 entry i at THRESH[16i +: 16])
//   ok_q     <= one may be spent next cycle:
//     LATE_COUNT 0 (REG):      next >= 1
//     LATE_COUNT 1 (REG_LATE): next >= 2 || (next == 1 && !ok_q). spend_n
//       is then the parent's flop of LAST cycle's sends, so `next` has not
//       yet taken a send of this cycle, which only a cycle with ok_q could
//       have made: with ok_q low the one credit left is free.
// A credit is a pulse at CRED_W 1, else a count; spend_n and refund_n are
// counts (refund_n absent at REFUND_W 0: its port reads nothing).
//
// The next value is ccv_common_cr_nxt's, an inner helper ccv_common_cr_src
// shares. Every flop is in cr_q, written every cycle: a credit's arrival is an
// input, so no enable can come from this module's own flops (CG-5). Its
// flops sit on the module's one allowance waiver, credit: true, charged to
// each block's 2% (rtl/cg-waivers.json; AR 415 (3)).
//
// cr_bound holds the count within 0 .. DEPTH: a sender that spends one it
// lacks, or a receiver that returns one too many, trips it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"

`define CCV_CLK clk
`define CCV_RST !rst_n

module ccv_common_cr_cnt #(
  parameter int DEPTH      = 4,                 // credits at reset, 1 or more
  parameter int SPEND_W    = 1,
  parameter int CRED_W     = 1,
  parameter int REFUND_W   = 0,
  parameter int NTHR       = 1,
  parameter logic [NTHR*16-1:0] THRESH = {NTHR{16'd1}},
  parameter bit LATE_COUNT = 1'b0,
  localparam int CW = (DEPTH < 1) ? 1 : $clog2(DEPTH + 1),
  localparam int RW = (REFUND_W < 1) ? 1 : REFUND_W
) (
  input  logic              clk,
  input  logic              rst_n,       // the parent's, already flopped
  input  logic [SPEND_W-1:0] spend_n,
  input  logic [CRED_W-1:0] credit_in,
  // refund_n only at REFUND_W > 0
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [RW-1:0]     refund_n,
  /* verilator lint_on UNUSEDSIGNAL */
  output logic [CW-1:0]     count_q,
  output logic [NTHR-1:0]   thr_q,
  output logic              ok_q
);
  localparam int SW = CW + NTHR + 1;

  logic [SW-1:0] cr_q;            // {ok, thr, count}
  logic [SW-1:0] cr_d, cr_rst;
  logic          in_range;
  ccv_common_cr_nxt #(.DEPTH(DEPTH), .SPEND_W(SPEND_W), .CRED_W(CRED_W), .REFUND_W(REFUND_W),
                      .NTHR(NTHR), .THRESH(THRESH), .LATE_COUNT(LATE_COUNT)) u_nxt (
    .count_q(cr_q[CW-1:0]), .ok_q(cr_q[SW-1]), .spend_n(spend_n), .credit_in(credit_in),
    .refund_n(refund_n), .d(cr_d), .rst_d(cr_rst), .in_range(in_range)
  );

  always_ff @(posedge clk) begin
    if (!rst_n) cr_q <= cr_rst;
    else        cr_q <= cr_d;
  end

  assign count_q = cr_q[CW-1:0];
  assign thr_q   = cr_q[CW +: NTHR];
  assign ok_q    = cr_q[SW-1];

  `CCV_ASSERT(cr_bound, in_range)

endmodule

`undef CCV_CLK
`undef CCV_RST
