//===-- dcu_pf_bq.sv - DCU prefetcher's bank queues -----------------------===//
//
// Spec: MA-70 (PF-62), DI-204 (3)/(4) as MA rev 539 ruled it: the
// sequencer moves one candidate a cycle into its bank's queue, and each
// bank's oldest candidate is offered to dcu_bctl, which checks it at G
// (MA rev 539: the offer at G). The model is Pf::pushBank and Pf::head/pop
// (sim/dcu/dcu_pf.h): a bank's queue holds `queue` (4) lines; a candidate
// already queued in its bank is dropped silently, one whose bank's queue is
// full is dropped and counted (the `dropped` counter).
//
// Stages. The candidate's valid (LEAD) comes in 12, its line and bank in
// 13. Both are captured (av, ala, abk in 14), since a write enable comes
// only from the module's own flops (CG-5). In 14 the candidate is compared
// with its bank's entries (dup) and its bank's fill (full), and written
// into the slot at the bank's write pointer, under that slot's enable
// (av, abk, wp: own flops). The entries are the state of 14. A candidate
// is a head two cycles after its line comes in (the model: the cycle
// tick() moves it, before the bank's check).
//
// The head (hv, hla in 14) is bank b's entry at its read pointer, held in
// its own flops (hd), written in the edge that changes it. dcu_bctl takes a
// head it was shown with pop from its flops the cycle after (pop in 13
// here); pop is captured (pk in 14), clears that entry, moves the read
// pointer and loads the next head at the end of 14, and the head is not
// shown meanwhile. No input reaches an output, so the head stays shown in
// the cycle its pop comes in: dcu_bctl masks a bank it popped last cycle,
// and a bank offers a candidate every third cycle at most. clr (dcu_pfcfg's
// flop: PF_CTRL's CLEAR or a configuration write, MA rev 528) empties every
// queue; a candidate captured with a clr is dropped.
//
// Approximations against the model, for MA: (a) the model's pushBank
// compares with and fills against the queue before that cycle's check pops
// it; here the entry whose pop is being applied still counts for dup and
// full. (b) The head appears two cycles after the line comes in (the
// model: in the cycle tick() moves it). (c) A bank offers every third
// cycle at most (the model: every cycle the bank is idle).
//
// test/dcu/pf_bq_tb.cpp holds this module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_pf_bq #(
  parameter  int NBK = ccv_params_pkg::CCV_DCU_BANKS,                 // 8
  parameter  int NQ  = 4,                                              // a bank's queue (PfConfig::queue)
  parameter  int WLA = ccv_prov_pkg::CCV_P_W_PA - $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES),  // line address, 41
  localparam int WB  = $clog2(NBK),
  localparam int WQ  = $clog2(NQ)
) (
  input  logic                 dcu_core_clk,
  input  logic                 rst_n,
  // The sequencer's candidate: its valid (LEAD) in 12, line and bank in 13.
  input  logic                 cl_cc12h,
  input  logic [WLA-1:0]       cla_cc13h,
  input  logic [WB-1:0]        cbk_cc13h,
  input  logic                 clr_cc13h,      // dcu_pfcfg: empty the queues
  // dcu_bctl takes bank b's head (from its flops).
  input  logic [NBK-1:0]       pop_cc13h,
  // Each bank's oldest candidate.
  output logic [NBK-1:0]       hv_cc14h,
  output logic [NBK*WLA-1:0]   hla_cc14h,
  // A candidate dropped because its bank's queue was full (the counter).
  output logic                 drop_cc15h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- Front end: the lead every cycle, the candidate under it ----------
  logic cl_q_cc13h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) cl_q_cc13h <= 1'b0;
    else          cl_q_cc13h <= cl_cc12h;
  end
  // av: a candidate in 14 (none with a clr, so av and clr_q never meet);
  // the pops and clr, every cycle. A pop that comes in while a clr is
  // applied is of a head the clr empties: it is dropped.
  logic           av_q_cc14h, clr_q_cc14h;
  logic [NBK-1:0] pk_q_cc14h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      av_q_cc14h  <= 1'b0;
      clr_q_cc14h <= 1'b0;
      pk_q_cc14h  <= '0;
    end else begin
      av_q_cc14h  <= cl_q_cc13h && !clr_cc13h;
      clr_q_cc14h <= clr_cc13h;
      pk_q_cc14h  <= pop_cc13h & ~{NBK{clr_q_cc14h}};   // a head the clr is emptying
    end
  end
  logic           cap_en_cc13h;
  assign cap_en_cc13h = cl_q_cc13h;
  logic [WLA-1:0] ala_q_cc14h;
  logic [WB-1:0]  abk_q_cc14h;
  always_ff @(posedge dcu_core_clk) begin
    if (cap_en_cc13h) begin
      ala_q_cc14h <= cla_cc13h;
      abk_q_cc14h <= cbk_cc13h;
    end
  end

  // ---- The queues: state of 14 -------------------------------------------
  logic [WLA-1:0] e_q_cc14h  [NBK][NQ];
  logic [NQ-1:0]  v_q_cc14h  [NBK];
  logic [WQ-1:0]  wp_q_cc14h [NBK];
  logic [WQ-1:0]  rp_q_cc14h [NBK];
  logic [NBK-1:0] hdv_q_cc14h;
  logic [WLA-1:0] hd_q_cc14h [NBK];

  // The candidate's bank, one-hot, from its flops.
  logic [NBK-1:0] ab_cc14h;
  always_comb
    for (int b = 0; b < NBK; b++) ab_cc14h[b] = av_q_cc14h && abk_q_cc14h == WB'(b);

  // dup: the line is queued in its bank; full: no free slot in its bank.
  logic [NBK-1:0] dupb_cc14h, fullb_cc14h;
  logic           dup_cc14h, full_cc14h, push_cc14h;
  always_comb begin
    for (int b = 0; b < NBK; b++) begin
      dupb_cc14h[b] = 1'b0;
      for (int k = 0; k < NQ; k++)
        dupb_cc14h[b] |= v_q_cc14h[b][k] && e_q_cc14h[b][k] == ala_q_cc14h;
      fullb_cc14h[b] = &v_q_cc14h[b];
    end
    dup_cc14h  = |(ab_cc14h & dupb_cc14h);
    full_cc14h = |(ab_cc14h & fullb_cc14h);
    push_cc14h = !dup_cc14h && !full_cc14h;
  end

  for (genvar b = 0; b < NBK; b++) begin : g_bank
    // Slot k is written when the candidate's bank is b and its write
    // pointer is k: own flops (CG-5). A full bank's slot k holds the head
    // and keeps it (AND-OR on full, so the enable stays coarse).
    for (genvar k = 0; k < NQ; k++) begin : g_slot
      logic e_en_cc14h;
      assign e_en_cc14h = ab_cc14h[b] && wp_q_cc14h[b] == WQ'(k);
      always_ff @(posedge dcu_core_clk) begin
        if (e_en_cc14h)
          e_q_cc14h[b][k] <= ({WLA{fullb_cc14h[b]}} & e_q_cc14h[b][k]) | ({WLA{!fullb_cc14h[b]}} & ala_q_cc14h);
      end
    end
    // The valids and pointers: a push, a pop or a clr.
    logic          q_en_cc14h;
    assign q_en_cc14h = ab_cc14h[b] || pk_q_cc14h[b] || clr_q_cc14h;
    logic [NQ-1:0] set_cc14h, clrv_cc14h;
    always_comb
      for (int k = 0; k < NQ; k++) begin
        set_cc14h[k]  = ab_cc14h[b] && push_cc14h && wp_q_cc14h[b] == WQ'(k);
        clrv_cc14h[k] = pk_q_cc14h[b] && rp_q_cc14h[b] == WQ'(k);
      end
    always_ff @(posedge dcu_core_clk) begin
      if (rst_r01h) begin
        v_q_cc14h[b]  <= '0;
        wp_q_cc14h[b] <= '0;
        rp_q_cc14h[b] <= '0;
      end else if (q_en_cc14h) begin
        v_q_cc14h[b]  <= clr_q_cc14h ? '0 : ((v_q_cc14h[b] & ~clrv_cc14h) | set_cc14h);
        wp_q_cc14h[b] <= clr_q_cc14h ? '0 : wp_q_cc14h[b] + WQ'(ab_cc14h[b] && push_cc14h);
        rp_q_cc14h[b] <= clr_q_cc14h ? '0 : rp_q_cc14h[b] + WQ'(pk_q_cc14h[b]);
      end
    end
    // The head, its own flops (a register driving an output drives nothing
    // else, NGD-7): the entry at the read pointer after this edge, written
    // when that entry changes, from own flops (CG-5): a pop applied, a clr,
    // or a candidate for an empty bank. While a pop or a clr is applied the
    // head is not shown.
    logic [WQ-1:0]  rn_cc14h;
    logic           hd_en_cc14h, hdv_n_cc14h;
    logic [WLA-1:0] hd_n_cc14h;
    assign rn_cc14h    = rp_q_cc14h[b] + WQ'(pk_q_cc14h[b]);
    assign hd_en_cc14h = pk_q_cc14h[b] || clr_q_cc14h || (ab_cc14h[b] && !hdv_q_cc14h[b]);
    always_comb begin
      hdv_n_cc14h = !clr_q_cc14h && ((v_q_cc14h[b][rn_cc14h] && !clrv_cc14h[rn_cc14h]) || set_cc14h[rn_cc14h]);
      // The candidate's slot is the new head only when it is pushed; when
      // it is not, the head is invalid and its value unused, so the select
      // takes no dup or full (they stay off the 41-bit fanout).
      hd_n_cc14h  = (ab_cc14h[b] && wp_q_cc14h[b] == rn_cc14h) ? ala_q_cc14h : e_q_cc14h[b][rn_cc14h];
    end
    always_ff @(posedge dcu_core_clk) begin
      if (rst_r01h)         hdv_q_cc14h[b] <= 1'b0;
      else if (hd_en_cc14h) hdv_q_cc14h[b] <= hdv_n_cc14h;
    end
    always_ff @(posedge dcu_core_clk) begin
      if (hd_en_cc14h) hd_q_cc14h[b] <= hd_n_cc14h;
    end
    assign hv_cc14h[b] = hdv_q_cc14h[b] && !pk_q_cc14h[b] && !clr_q_cc14h;
    assign hla_cc14h[b*WLA +: WLA] = hd_q_cc14h[b];
  end

  // The drop pulse, its own flop.
  logic drop_q_cc15h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) drop_q_cc15h <= 1'b0;
    else          drop_q_cc15h <= av_q_cc14h && full_cc14h;
  end
  assign drop_cc15h = drop_q_cc15h;

`ifndef SYNTHESIS
  `CCV_COVER(pf_bq_dup, av_q_cc14h && dup_cc14h)
  `CCV_COVER(pf_bq_full, av_q_cc14h && full_cc14h)
  `CCV_COVER(pf_bq_pop_push, |(pk_q_cc14h & ab_cc14h))
  // dcu_bctl pops a head it was shown last cycle, never twice running.
  logic [NBK-1:0] hv_p_cc15h;
  always_ff @(posedge dcu_core_clk) hv_p_cc15h <= hv_cc14h;
  `CCV_ASSERT(pf_bq_pop_shown, (pop_cc13h & ~hv_p_cc15h) == '0)
  `CCV_ASSERT(pf_bq_pop_twice, (pop_cc13h & pk_q_cc14h) == '0)
  for (genvar b = 0; b < NBK; b++) begin : g_chk
    // The head flops mirror the entry at the read pointer.
    `CCV_ASSERT(pf_bq_head_v, hdv_q_cc14h[b] == v_q_cc14h[b][rp_q_cc14h[b]])
    `CCV_ASSERT(pf_bq_head_la, !hdv_q_cc14h[b] || hd_q_cc14h[b] == e_q_cc14h[b][rp_q_cc14h[b]])
  end
`endif

endmodule
`undef CCV_CLK
`undef CCV_RST
