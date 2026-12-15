//===-- ccv_common_cr_nxt.sv - a credit count's next value ------------------===//
//
// Spec: docs/rtl-coding-style.md, "Credit ends" (TI-537; TI-595 v3 with
//       TI-596 (A), TI-597; AR 426-429).
//
// An inner helper (ccv_common_cr_nxt.ngd.json): combinational, no flops,
// timed in its parent, ccv_common_cr_cnt or ccv_common_cr_src, each of which
// holds the count's register itself, {ok, thr, count}, so the decision to
// send (ccv_common_cr_go) reads the parent's own flops, never a child's
// (NGD-5's glue). From the register and this cycle's spends, credits and
// refunds:
//   nxt      = count - spend_n + credit_in + refund_n, wide enough that a
//              count out of 0 .. DEPTH shows as a value past DEPTH
//   d        the register's next value: {ok, thr, count}, where
//              thr[i] = nxt >= THRESH[i] (16 bits each, THRESH[16i +: 16]),
//              ok = nxt >= 1 (REG), or under LATE_COUNT (REG_LATE, spend_n
//              then last cycle's sends) nxt >= 2 || (nxt == 1 && !ok_q)
//   in_range nxt <= DEPTH: the parent's cr_bound
//   rst_d    the register's reset value: DEPTH held
//===----------------------------------------------------------------------===//
module ccv_common_cr_nxt #(
  parameter int DEPTH      = 4,
  parameter int SPEND_W    = 1,
  parameter int CRED_W     = 1,
  parameter int REFUND_W   = 0,
  parameter int NTHR       = 1,
  parameter logic [NTHR*16-1:0] THRESH = {NTHR{16'd1}},
  parameter bit LATE_COUNT = 1'b0,
  localparam int CW = (DEPTH < 1) ? 1 : $clog2(DEPTH + 1),
  localparam int RW = (REFUND_W < 1) ? 1 : REFUND_W,
  localparam int SW = CW + NTHR + 1
) (
  input  logic [CW-1:0]      count_q,
  input  logic               ok_q,
  input  logic [SPEND_W-1:0] spend_n,
  input  logic [CRED_W-1:0]  credit_in,
  // refund_n only at REFUND_W > 0
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [RW-1:0]      refund_n,
  /* verilator lint_on UNUSEDSIGNAL */
  output logic [SW-1:0]      d,
  output logic [SW-1:0]      rst_d,
  output logic               in_range
);
  localparam int MW  = (CW > SPEND_W ? CW : SPEND_W);
  localparam int MW2 = (MW > CRED_W ? MW : CRED_W);
  localparam int NW  = (MW2 > RW ? MW2 : RW) + 2;

  function automatic logic [NTHR-1:0] thr_of(input logic [NW-1:0] v);
    for (int i = 0; i < NTHR; i++) thr_of[i] = v >= NW'(THRESH[i*16 +: 16]);
  endfunction

  logic [NW-1:0] refund;
  assign refund = (REFUND_W > 0) ? NW'(refund_n) : '0;
  logic [NW-1:0] nxt;
  assign nxt = NW'(count_q) + NW'(credit_in) + refund - NW'(spend_n);
  logic          ok_d;
  assign ok_d = LATE_COUNT ? (nxt >= NW'(2) || (nxt == NW'(1) && !ok_q))
                                    : (nxt >= NW'(1));
  assign d        = {ok_d, thr_of(nxt), nxt[CW-1:0]};
  assign rst_d    = {1'b1, thr_of(NW'(DEPTH)), CW'(DEPTH)};
  assign in_range = nxt <= NW'(DEPTH);
endmodule
