//===-- ccv_common_cr_go.sv - a credited sender's decision to send ----------===//
//
// Spec: docs/rtl-coding-style.md, "Credit ends" (TI-537; AR 415 (5) option
//       A, Daniel; AR 426-429).
//
// An inner helper (ccv_common_cr_go.ngd.json): combinational, no flops,
// timed in its parent. go = want & avail & !stall, one spend a cycle; a
// sender that spends several decides from ccv_common_cr_cnt's thr_q.
//
//   AVAIL "COMB":     avail = count_q != 0 | credit_in != 0: a credit is
//                     spent the cycle it arrives (credit 4 + 2N)
//   AVAIL "REG":      avail = ok_q, the counter's flop, the spend in-cycle
//                     (4 + 2N)
//   AVAIL "REG_LATE": avail = ok_q, the counter late by a send (LATE_COUNT;
//                     4 + 2N + 1)
//
// The named exception to NGD-5 (Daniel, AR 415 (5) option A): at a flopped
// sending end, credit_in and stall reach the same channel's valid through
// this helper and the block's want, timed as the pair of port budgets with
// credit and stall arriving at 0; tools/check-ngd.py recognises the path
// only through an instance of this module, and refuses any other.
//===----------------------------------------------------------------------===//
module ccv_common_cr_go #(
  parameter AVAIL       = "REG_LATE",           // "COMB", "REG" or "REG_LATE"
  parameter int CW      = 3,
  parameter int CRED_W  = 1,
  parameter int SPEND_W = 1                     // the counter's; COMB takes 1
) (
  input  logic              want,
  input  logic              stall,
  // count_q and credit_in are COMB's, ok_q the other forms'
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [CW-1:0]     count_q,
  input  logic [CRED_W-1:0] credit_in,
  input  logic              ok_q,
  /* verilator lint_on UNUSEDSIGNAL */
  output logic              go
);
  // The form, at one width whatever width the string came in at.
  localparam logic [63:0] AV = 64'(AVAIL);
  if (AV != 64'("COMB") && AV != 64'("REG") && AV != 64'("REG_LATE")) begin : g_bad_avail
    $error("ccv_common_cr_go: AVAIL must be \"COMB\", \"REG\" or \"REG_LATE\"");
  end
  // COMB spends a credit the cycle it arrives, which a counter that spends
  // several a cycle cannot price: refused (AR 416, TI-595 v3).
  if (AV == 64'("COMB") && SPEND_W > 1) begin : g_bad_comb
    $error("ccv_common_cr_go: AVAIL \"COMB\" with SPEND_W > 1");
  end

  logic avail;
  if (AV == 64'("COMB")) begin : g_comb
    assign avail = (count_q != '0) || (credit_in != '0);
  end else begin : g_reg
    assign avail = ok_q;
  end
  assign go = want && avail && !stall;
endmodule
