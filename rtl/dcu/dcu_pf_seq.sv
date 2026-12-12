//===-- dcu_pf_seq.sv - DCU prefetcher's sequencer ------------------------===//
//
// Spec: MA rev 543 on DI-211 (2): dcu_pf_st's trigger (13) names a page,
// a first line n0, an end and a signed stride; the sequencer moves its
// lines n0, n0+st, ... while behind end and inside the page, one a cycle,
// into dcu_pf_bq (its lead cl, then the line and its bank). The model is
// Pf::issue's loop with expand 1 (sim/dcu/dcu_pf.h); its sequencer queue
// is unbounded, this one holds SEQ_TRIGS triggers (MA rev 547, at least 4):
// one expanding (E) and SEQ_TRIGS-1 waiting in FIFO order, the oldest in
// W (the queue's head, beside E so that E loads from flops) and the rest in
// Q (SEQ_TRIGS-2 entries, a ring). MA rev 544: a trigger is never dropped
// here; dcu_pf_st refuses one while sfull is set (and then does not write
// its entry's next back, so the stream's next trigger asks for the same
// lines), nothing counted. sfull counts every trigger that may be on its
// way: E, W, Q's, I and the lead in 13 (the lead of a trigger dcu_pf_st
// may have taken in 12), SEQ_TRIGS or more of them; so a trigger
// dcu_pf_st takes always finds room when it arrives in 15. sfull leaves on
// a flop, formed from the state's next values and the lead coming in.
//
// Stages (offsets in the page are WNX-bit signed, as dcu_pf_st's):
//   13  the trigger, its lead tl in 12 (an event that may trigger).
//   14  I: the trigger under its lead's flop.
//   15  E, W and Q, state: E moves a line a cycle (cur, and nxt = cur + st
//       kept beside it so that whether the next line is the last is read
//       from flops); E frees when its line is the last, or none is left,
//       and takes W, else I; W, when empty or taken by E, takes Q's oldest,
//       else I; I goes to Q when neither E nor W takes it.
//   16  the line's lead cl.
//   17  the line (page, offset) and its bank (the line's low bits, the bank
//       hash off: CCV_DCU_BANK_HASH's within-page XOR is a later change).
// clr (dcu_pfcfg's, any configuration write) empties I, E, W and Q, nothing
// counted.
//
// The bank's queues drop a line already queued or a full queue's
// (dcu_pf_bq); this module never waits on them.
//
// test/dcu/pf_seq_tb.cpp holds this module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_pf_seq #(
  parameter  int NBK = 8,
  parameter  int SEQ_TRIGS = 4,   // the backlog: E and SEQ_TRIGS-1 waiting (MA rev 547)
  parameter  int WLA = ccv_prov_pkg::CCV_P_W_PA - $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES),   // 41
  parameter  int LPG = ccv_params_pkg::CCV_L_PAGE_SHIFT - $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES), // 9
  localparam int WPG = WLA - LPG,
  localparam int WNX = LPG + 2,
  localparam int WBK = $clog2(NBK),
  localparam int NQ  = SEQ_TRIGS - 2,                 // Q's entries
  localparam int WQP = NQ > 1 ? $clog2(NQ) : 1,        // a Q pointer
  localparam int WQC = $clog2(NQ + 1),                 // Q's count
  localparam int WSC = $clog2(SEQ_TRIGS + 3)           // sfull's count
) (
  input  logic                 dcu_core_clk,
  input  logic                 rst_n,
  // dcu_pf_st's trigger: the lead in 12, the rest in 13.
  input  logic                 tl_cc12h,
  input  logic                 tv_cc13h,
  input  logic [WPG-1:0]       tpg_cc13h,
  input  logic [WNX-1:0]       tn0_cc13h,
  input  logic [WNX-1:0]       tend_cc13h,
  input  logic [3:0]           tst_cc13h,
  input  logic                 clr_cc13h,       // dcu_pfcfg: empty the sequencer
  // To dcu_pf_bq: the line's lead in 16, the line and its bank in 17.
  output logic                 cl_cc16h,
  output logic [WLA-1:0]       cla_cc17h,
  output logic [WBK-1:0]       cbk_cc17h,
  // To dcu_pf_st: refuse the trigger in its 12 (MA rev 544; feedback).
  output logic                 sfull_cc16h
);

  if (SEQ_TRIGS < 3) begin : g_bad
    $error("dcu_pf_seq: SEQ_TRIGS must be 3 or more (MA rev 547: at least 4)");
  end

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // a ahead of b in the stride's direction (signed offsets).
  function automatic logic ahd(input logic [WNX-1:0] a, input logic [WNX-1:0] b, input logic sg);
    return sg ? ($signed(a) < $signed(b)) : ($signed(a) > $signed(b));
  endfunction
  // An offset inside the page.
  function automatic logic inpg(input logic [WNX-1:0] a);
    return a[WNX-1:LPG] == '0;
  endfunction

  // ---- 13: the lead, and clr (no lead: captured every cycle) --------------
  logic tl_q_cc13h, clr_q_cc14h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) tl_q_cc13h <= 1'b0;
    else          tl_q_cc13h <= tl_cc12h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) clr_q_cc14h <= 1'b0;
    else          clr_q_cc14h <= clr_cc13h;
  end

  // ---- 14 I: the trigger -------------------------------------------------
  logic           iv_q_cc14h;
  logic [WPG-1:0] ipg_q_cc14h;
  logic [WNX-1:0] in0_q_cc14h, iend_q_cc14h;
  logic [3:0]     ist_q_cc14h;
  logic if_en_cc13h;
  assign if_en_cc13h = tl_q_cc13h;
  // The sequencer's control and E's line (E's and W's valids, E's line, its
  // next, eok and elast, the lead in 16): one gate, on while anything is in
  // flight. E's line and flags are read only while E is valid, so loading
  // them on the gate's other cycles is harmless.
  logic           ev_q_cc15h, wv_q_cc15h, eok_q_cc15h, elast_q_cc15h, cl_q_cc16h;
  logic iv_en_cc13h;
  assign iv_en_cc13h = tl_q_cc13h || iv_q_cc14h;
  logic sv_en_cc15h;
  assign sv_en_cc15h = clr_q_cc14h || iv_q_cc14h || ev_q_cc15h || wv_q_cc15h
                    || cl_q_cc16h;   // Q holds a trigger only while W does
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      iv_q_cc14h <= 1'b0;
    end else if (iv_en_cc13h) begin
      iv_q_cc14h <= tl_q_cc13h && tv_cc13h && !clr_cc13h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (if_en_cc13h) begin
      ipg_q_cc14h  <= tpg_cc13h;
      in0_q_cc14h  <= tn0_cc13h;
      iend_q_cc14h <= tend_cc13h;
      ist_q_cc14h  <= tst_cc13h;
    end
  end
  logic [WNX-1:0] inx_cc14h;
  assign inx_cc14h = in0_q_cc14h + WNX'($signed(ist_q_cc14h));

  // ---- 15 E and W ----------------------------------------------------------
  // E keeps, beside its line (cur) and the next (nxt), whether cur is to be
  // moved (eok) and whether it is the last (elast), formed as they load,
  // so that E's gates and whether it frees read flops alone.
  logic [WPG-1:0] epg_q_cc15h, wpg_q_cc15h;
  logic [WNX-1:0] ecur_q_cc15h, enxt_q_cc15h, eend_q_cc15h;
  logic [WNX-1:0] wn0_q_cc15h, wend_q_cc15h;
  logic [3:0]     est_q_cc15h, wst_q_cc15h;
  function automatic logic okl(input logic [WNX-1:0] c, input logic [WNX-1:0] e, input logic sg);
    return inpg(c) && ahd(e, c, sg);
  endfunction
  logic emit_cc15h;
  assign emit_cc15h = ev_q_cc15h && eok_q_cc15h;
  logic efree_cc15h;
  assign efree_cc15h = !ev_q_cc15h || !eok_q_cc15h || elast_q_cc15h;
  // Q: a ring, its oldest at qh, its count qc (nonzero only while W is
  // valid).
  logic [WQP-1:0] qh_q_cc15h, qt_q_cc15h;
  logic [WQC-1:0] qc_q_cc15h;
  logic [WPG-1:0] qpg_q_cc15h [NQ];
  logic [WNX-1:0] qn0_q_cc15h [NQ];
  logic [WNX-1:0] qend_q_cc15h [NQ];
  logic [3:0]     qst_q_cc15h [NQ];
  logic qne_cc15h;
  assign qne_cc15h = qc_q_cc15h != '0;
  // E's next: W, else I, when it frees; W's: Q's oldest, else I, when it is
  // empty or E takes it; Q's: I when neither takes it.
  logic etw_cc15h;
  assign etw_cc15h = efree_cc15h && wv_q_cc15h;                       // E takes W
  logic eti_cc15h;
  assign eti_cc15h = efree_cc15h && !wv_q_cc15h && iv_q_cc14h;        // E takes I
  logic wtq_cc15h;
  assign wtq_cc15h = etw_cc15h && qne_cc15h;                          // W takes Q's oldest
  logic wti_cc15h;
  assign wti_cc15h = iv_q_cc14h && !eti_cc15h && (!wv_q_cc15h || (etw_cc15h && !qne_cc15h)); // W takes I
  logic qti_cc15h;
  assign qti_cc15h = iv_q_cc14h && wv_q_cc15h && !(etw_cc15h && !qne_cc15h);          // Q takes I
  logic [WNX-1:0] wnx_cc15h;
  assign wnx_cc15h = wn0_q_cc15h + WNX'($signed(wst_q_cc15h));
  logic [WNX-1:0] enn_cc15h;
  assign enn_cc15h = enxt_q_cc15h + WNX'($signed(est_q_cc15h));
  // What E loads: W's, I's, or its own next line.
  logic [WNX-1:0] ncur_cc15h, nnxt_cc15h;
  logic           nok_cc15h, nlast_cc15h;
  always_comb begin
    if (etw_cc15h) begin
      ncur_cc15h  = wn0_q_cc15h;
      nnxt_cc15h  = wnx_cc15h;
      nok_cc15h   = okl(wn0_q_cc15h, wend_q_cc15h, wst_q_cc15h[3]);
      nlast_cc15h = !okl(wnx_cc15h, wend_q_cc15h, wst_q_cc15h[3]);
    end else if (eti_cc15h) begin
      ncur_cc15h  = in0_q_cc14h;
      nnxt_cc15h  = inx_cc14h;
      nok_cc15h   = okl(in0_q_cc14h, iend_q_cc14h, ist_q_cc14h[3]);
      nlast_cc15h = !okl(inx_cc14h, iend_q_cc14h, ist_q_cc14h[3]);
    end else begin
      ncur_cc15h  = enxt_q_cc15h;
      nnxt_cc15h  = enn_cc15h;
      nok_cc15h   = !elast_q_cc15h;
      nlast_cc15h = !okl(enn_cc15h, eend_q_cc15h, est_q_cc15h[3]);
    end
  end

  logic ev_n_cc15h, wv_n_cc15h;
  assign ev_n_cc15h = !clr_q_cc14h && (efree_cc15h ? (wv_q_cc15h || iv_q_cc14h) : 1'b1);
  assign wv_n_cc15h = !clr_q_cc14h && (wti_cc15h || wtq_cc15h || (wv_q_cc15h && !etw_cc15h));
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      ev_q_cc15h <= 1'b0;
    end else if (sv_en_cc15h) begin
      ev_q_cc15h <= ev_n_cc15h;
    end
  end
  // E's page, end and stride load with a new trigger.
  logic el_en_cc15h;
  assign el_en_cc15h = efree_cc15h && (wv_q_cc15h || iv_q_cc14h);
  always_ff @(posedge dcu_core_clk) begin
    if (sv_en_cc15h) begin
      ecur_q_cc15h  <= ncur_cc15h;
      enxt_q_cc15h  <= nnxt_cc15h;
      eok_q_cc15h   <= nok_cc15h;
      elast_q_cc15h <= nlast_cc15h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (el_en_cc15h) begin
      epg_q_cc15h  <= etw_cc15h ? wpg_q_cc15h  : ipg_q_cc14h;
      eend_q_cc15h <= etw_cc15h ? wend_q_cc15h : iend_q_cc14h;
      est_q_cc15h  <= etw_cc15h ? wst_q_cc15h  : ist_q_cc14h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      wv_q_cc15h <= 1'b0;
    end else if (sv_en_cc15h) begin
      wv_q_cc15h <= wv_n_cc15h;
    end
  end
  // W loads when it takes I or Q's oldest.
  logic wf_en_cc15h;
  assign wf_en_cc15h = wti_cc15h || wtq_cc15h;
  always_ff @(posedge dcu_core_clk) begin
    if (wf_en_cc15h) begin
      wpg_q_cc15h  <= wtq_cc15h ? qpg_q_cc15h[qh_q_cc15h]  : ipg_q_cc14h;
      wn0_q_cc15h  <= wtq_cc15h ? qn0_q_cc15h[qh_q_cc15h]  : in0_q_cc14h;
      wend_q_cc15h <= wtq_cc15h ? qend_q_cc15h[qh_q_cc15h] : iend_q_cc14h;
      wst_q_cc15h  <= wtq_cc15h ? qst_q_cc15h[qh_q_cc15h]  : ist_q_cc14h;
    end
  end
  // Q: an entry loads I's trigger when its pointer is the tail and a
  // trigger is in I (harmless when Q does not take it: the tail stays).
  for (genvar k = 0; k < NQ; ++k) begin : g_q
    logic qf_en_cc14h;
    assign qf_en_cc14h = iv_q_cc14h && qt_q_cc15h == WQP'(k);
    always_ff @(posedge dcu_core_clk) begin
      if (qf_en_cc14h) begin
        qpg_q_cc15h[k]  <= ipg_q_cc14h;
        qn0_q_cc15h[k]  <= in0_q_cc14h;
        qend_q_cc15h[k] <= iend_q_cc14h;
        qst_q_cc15h[k]  <= ist_q_cc14h;
      end
    end
  end
  function automatic logic [WQP-1:0] qinc(input logic [WQP-1:0] p);
    return p == WQP'(NQ - 1) ? '0 : p + 1'b1;
  endfunction
  logic [WQC-1:0] qc_n_cc15h;
  assign qc_n_cc15h = clr_q_cc14h ? '0 : qc_q_cc15h + WQC'(qti_cc15h) - WQC'(wtq_cc15h);
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      qc_q_cc15h <= '0;
    end else if (sv_en_cc15h) begin
      qc_q_cc15h <= qc_n_cc15h;
    end
  end
  // The pointers move on a pop or a push, and return to 0 on clr.
  logic qh_en_cc15h, qt_en_cc15h;
  assign qh_en_cc15h = clr_q_cc14h || wtq_cc15h;
  assign qt_en_cc15h = clr_q_cc14h || qti_cc15h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      qh_q_cc15h <= '0;
    end else if (qh_en_cc15h) begin
      qh_q_cc15h <= clr_q_cc14h ? '0 : qinc(qh_q_cc15h);
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      qt_q_cc15h <= '0;
    end else if (qt_en_cc15h) begin
      qt_q_cc15h <= clr_q_cc14h ? '0 : qinc(qt_q_cc15h);
    end
  end

  // ---- sfull: E, W, Q, I and the lead in 13, next cycle's, SEQ_TRIGS or more
  logic iv_n_cc13h;
  assign iv_n_cc13h = tl_q_cc13h && tv_cc13h && !clr_cc13h;
  logic [WSC-1:0] sc_cc15h;
`ifdef CCV_CTL_SEQ_NO_INFLIGHT   // the control: E, W and Q alone, the triggers on their way not counted
  assign sc_cc15h = WSC'(ev_n_cc15h) + WSC'(wv_n_cc15h) + WSC'(qc_n_cc15h);
`else
  assign sc_cc15h = WSC'(ev_n_cc15h) + WSC'(wv_n_cc15h) + WSC'(qc_n_cc15h)
                  + WSC'(iv_n_cc13h) + WSC'(tl_cc12h);
`endif
  logic sfn_cc15h;
  assign sfn_cc15h = sc_cc15h >= WSC'(SEQ_TRIGS);
  logic sfull_q_cc16h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) sfull_q_cc16h <= 1'b0;
    else          sfull_q_cc16h <= sfn_cc15h;
  end
  assign sfull_cc16h = sfull_q_cc16h;

  // ---- 16: the lead --------------------------------------------------------
  (* keep *) logic [WLA-1:0] ca_q_cc16h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      cl_q_cc16h <= 1'b0;
    end else if (sv_en_cc15h) begin
      cl_q_cc16h <= emit_cc15h && !clr_q_cc14h;
    end
  end
  logic ca_en_cc15h;
  assign ca_en_cc15h = ev_q_cc15h;
  always_ff @(posedge dcu_core_clk) begin
    if (ca_en_cc15h) begin
      ca_q_cc16h <= {epg_q_cc15h, ecur_q_cc15h[LPG-1:0]};
    end
  end

  // ---- 17: the payloads ----------------------------------------------------
  logic [WLA-1:0] cla_q_cc17h;
  logic [WBK-1:0] cbk_q_cc17h;
  logic c_en_cc16h;
  assign c_en_cc16h = cl_q_cc16h;
  always_ff @(posedge dcu_core_clk) begin
    if (c_en_cc16h) begin
      cla_q_cc17h <= ca_q_cc16h;
      cbk_q_cc17h <= ca_q_cc16h[WBK-1:0];
    end
  end
  assign cl_cc16h  = cl_q_cc16h;
  assign cla_cc17h = cla_q_cc17h;
  assign cbk_cc17h = cbk_q_cc17h;

`ifndef SYNTHESIS
  `CCV_ASSERT(pf_seq_w_needs_e, !wv_q_cc15h || ev_q_cc15h)
  `CCV_ASSERT(pf_seq_q_needs_w, qc_q_cc15h == '0 || wv_q_cc15h)
  // A trigger dcu_pf_st took always finds room (MA rev 544).
  `CCV_ASSERT(pf_seq_no_overrun, !(qti_cc15h && !wtq_cc15h && qc_q_cc15h == WQC'(NQ) && !clr_q_cc14h))
  `CCV_COVER(pf_seq_full, sfull_q_cc16h)
  `CCV_COVER(pf_seq_w_to_e, etw_cc15h && wv_q_cc15h && ev_q_cc15h)
  `CCV_COVER(pf_seq_q_full, qc_q_cc15h == WQC'(NQ))
  `CCV_COVER(pf_seq_page_edge, ev_q_cc15h && !inpg(ecur_q_cc15h))
`endif

endmodule
`undef CCV_CLK
`undef CCV_RST
