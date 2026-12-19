//===-- ccv_common_cr_src.sv - a credited channel's sending end -------------===//
//
// Spec: docs/rtl-coding-style.md, "Credit ends" (TI-537, Daniel 2026-11-23;
//       TI-595 v3 with TI-596 (A), TI-597, TI-598; AR 415, 426-429).
//
// One slot's sending end: the credit count (ccv_common_cr_cnt's, its next
// value the shared inner helper ccv_common_cr_nxt) and the decision to send
// (ccv_common_cr_go), one send a cycle. It takes the
// parent's flopped reset and adds no stage.
//
//   FLOPPED 1, the end's boundary flop in the wrapper (ccv_common_rpt
//     BOUNDARY 1, the RTL default): valid_o = go, from logic, and lead_o =
//     lead_d & go with it (zero with valid clear; AR 434 (2)), both under
//     the named exception; no payload flop: the parent's datapath drives the
//     port's payload the cycle after go itself (pay_o reads 0). credit_in
//     and stall come off the boundary flop, so they reach valid_o through
//     cr_go, the named exception to NGD-5 (AR 415 (5)).
//   FLOPPED 0, a no_flop end (params/links.json): the block's own register
//     drives the port: valid_o and lead_o are flops of go and lead_d, and
//     pay_o a payload register enabled by the valid flop, loading pay_d the
//     cycle after go.
//
// AVAIL is the end's form, generated from params/links.json beside FLOPPED
// and DEPTH (rtl/top/ports/ccv_<blk>_cr.svh): "COMB" (a credit spent the
// cycle it arrives) and "REG" (the counter's ok_q, the spend in-cycle) at
// credit 4 + 2N, "REG_LATE" (ok_q with the counter a send late) at
// 4 + 2N + 1 (AR 428). Under REG_LATE the late spend is the valid flop at
// FLOPPED 0, a flop of go (sent_q) at FLOPPED 1.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"

`define CCV_CLK clk
`define CCV_RST !rst_n

module ccv_common_cr_src #(
  parameter bit FLOPPED  = 1'b1,
  parameter int DEPTH    = 4,
  parameter     AVAIL    = "REG_LATE",
  parameter int PAY_W    = 1,
  parameter int LEAD_W   = 0,
  parameter int CRED_W   = 1,
  parameter int REFUND_W = 0,
  parameter int NTHR     = 1,
  parameter logic [NTHR*16-1:0] THRESH = {NTHR{16'd1}}, parameter bit THR_OUT = 1'b0,
  localparam int CW = (DEPTH < 1) ? 1 : $clog2(DEPTH + 1),
  localparam int RW = (REFUND_W < 1) ? 1 : REFUND_W,
  localparam int LW = (LEAD_W < 1) ? 1 : LEAD_W
) (
  input  logic              clk,
  input  logic              rst_n,       // the parent's, already flopped
  input  logic              want,        // the block would send this cycle
  input  logic              stall,
  input  logic [CRED_W-1:0] credit_in,
  // refund_n, lead_d and pay_d as REFUND_W, LEAD_W and FLOPPED take them
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [RW-1:0]     refund_n,
  input  logic [LW-1:0]     lead_d,      // the lead slice, with go
  input  logic [PAY_W-1:0]  pay_d,       // FLOPPED 0: the payload, a cycle after go
  /* verilator lint_on UNUSEDSIGNAL */
  output logic              go,
  output logic              valid_o,
  output logic [LW-1:0]     lead_o,
  output logic [PAY_W-1:0]  pay_o,
  output logic [CW-1:0]     count_q,
  output logic [NTHR-1:0]   thr_q
);
  localparam bit LATE = (64'(AVAIL) == 64'("REG_LATE"));

  localparam int SW = CW + NTHR + 1;

  // The count's register, {ok, thr, count}, this module's own, so cr_go reads
  // its flops (NGD-5's glue); its next value is ccv_common_cr_nxt's, as in
  // ccv_common_cr_cnt. Written every cycle: a credit's arrival is an input,
  // so no enable can come from this module's own flops (CG-5).
  logic          spend, in_range;
  logic [SW-1:0] cr_q, cr_d, cr_rst;
  logic           ok_q; (* keep *) logic [CW:0] ck_q; (* keep *) logic [NTHR-1:0] thr_r;
  assign ok_q = THR_OUT ? ck_q[CW] : cr_q[SW-1];
  ccv_common_cr_nxt #(.DEPTH(DEPTH), .SPEND_W(1), .CRED_W(CRED_W), .REFUND_W(REFUND_W),
                      .NTHR(NTHR), .THRESH(THRESH), .LATE_COUNT(LATE)) u_nxt (
    .count_q(THR_OUT ? ck_q[CW-1:0] : cr_q[CW-1:0]), .ok_q(ok_q), .spend_n(spend), .credit_in(credit_in),
    .refund_n(refund_n), .d(cr_d), .rst_d(cr_rst), .in_range(in_range)
  );
  always_ff @(posedge clk) begin
    if (!rst_n) cr_q <= cr_rst;
    else        cr_q <= cr_d;
  end
  assign count_q = THR_OUT ? ck_q[CW-1:0] : cr_q[CW-1:0];
  assign thr_q   = THR_OUT ? thr_r : cr_q[CW +: NTHR];

  ccv_common_cr_go #(.AVAIL(AVAIL), .CW(CW), .CRED_W(CRED_W), .SPEND_W(1)) u_go (
    .want(want), .stall(stall), .count_q(count_q), .credit_in(credit_in), .ok_q(ok_q),
    .go(go)
  );

  if (FLOPPED) begin : g_flopped
    // The boundary flop is the wrapper's: the port is driven from logic.
    assign valid_o = go;
    // The lead with its valid, one AND after go (AR 434 (2)).
    assign lead_o  = (LEAD_W > 0) ? (lead_d & {LW{go}}) : '0;
    assign pay_o   = '0;
    if (LATE) begin : g_late
      logic sent_q;                // last cycle's send, the counter's spend
      always_ff @(posedge clk) begin
        if (!rst_n) sent_q <= 1'b0;
        else        sent_q <= go;
      end
      assign spend = sent_q;
    end else begin : g_now
      assign spend = go;
    end
  end else begin : g_noflop
    // The block's own register drives the port (a no_flop end).
    logic             valid_q;
    logic [LW-1:0]    lead_q;
    logic [PAY_W-1:0] pay_q;
    logic              pay_en;   // the payload follows valid
    assign pay_en = valid_q;
    always_ff @(posedge clk) begin
      if (!rst_n) valid_q <= 1'b0;
      else        valid_q <= go;
    end
    always_ff @(posedge clk) begin
      lead_q <= (LEAD_W > 0) ? lead_d : '0;
    end
    always_ff @(posedge clk) begin
      if (pay_en) pay_q <= pay_d;
    end
    assign valid_o = valid_q;
    assign lead_o  = lead_q;
    assign pay_o   = pay_q;
    assign spend   = LATE ? valid_q : go;
  end

  `CCV_ASSERT(cr_bound, in_range)

  // THR_OUT (TI-914, WI-80, WI-91). At 0, the default, the one register cr_q
  // above, and thr_q its threshold bits, at the default required (cr_q also
  // reaches go's flops, NGD-7); ck_q and thr_r are tied off and the selects
  // on THR_OUT fold away. The form keeps cr_q's lines where they were: ABC
  // maps a parent by net and cell names, and a reordered cr_src moved
  // rau_admit's kv_ca01h by 1.2 NGD (TI-914). At 1, {ok, count} (ck_q) and
  // the thresholds (thr_r) are registers of their own, both kept (at THRESH
  // 1 a threshold bit equals ok, and synthesis would merge them), cr_q is
  // left unread, and thr_r drives only thr_q, which leaves at 0
  // (ccv_common_cr_src.ngd.json). A parent that reads thr_q sets 1.
  if (THR_OUT) begin : g_thr
    always_ff @(posedge clk) begin
      if (!rst_n) begin
        ck_q  <= {cr_rst[SW-1], cr_rst[CW-1:0]};
        thr_r <= cr_rst[CW +: NTHR];
      end else begin
        ck_q  <= {cr_d[SW-1], cr_d[CW-1:0]};
        thr_r <= cr_d[CW +: NTHR];
      end
    end
  end else begin : g_one
    assign ck_q  = '0;
    assign thr_r = '0;
  end


endmodule

`undef CCV_CLK
`undef CCV_RST
