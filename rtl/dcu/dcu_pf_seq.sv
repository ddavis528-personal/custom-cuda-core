//===-- dcu_pf_seq.sv - DCU prefetcher's sequencer ------------------------===//
//
// Spec: MA rev 543 on DI-211 (2): dcu_pf_st's trigger (13) names a page,
// a first line n0, an end and a signed stride; the sequencer moves its
// lines n0, n0+st, ... while behind end and inside the page, one a cycle,
// into dcu_pf_bq (its lead cl, then the line and its bank). The model is
// Pf::issue's loop with expand 1 (sim/dcu/dcu_pf.h); its sequencer queue
// is unbounded, this one holds two triggers: one expanding (E) and one
// waiting (W). A trigger that finds both taken replaces the waiting one,
// whose lines (those inside the page) count as DROPPED (PF_DROPPED; the
// counters' event form: a lead dl, the amount dn a cycle later).
//
// Stages (offsets in the page are WNX-bit signed, as dcu_pf_st's):
//   13  the trigger, its lead tl in 12 (an event that may trigger).
//   14  I: the trigger under its lead's flop; W's span (the lines inside
//       the page from n0 to end, in strides' worth of offset) formed here.
//   15  E and W, state: E moves a line a cycle (cur, and nxt = cur + st
//       kept beside it so that whether the next line is the last is read
//       from flops); E frees when its line is the last, or none is left,
//       and takes W, else I; W takes I when E does not.
//   16  the line's lead cl; the drop's lead dl.
//   17  the line (page, offset) and its bank (the line's low bits, the bank
//       hash off: CCV_DCU_BANK_HASH's within-page XOR is a later change);
//       the drop's amount dn.
// clr (dcu_pfcfg's, any configuration write) empties I, E and W, nothing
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
  parameter  int WLA = ccv_prov_pkg::CCV_P_W_PA - $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES),   // 41
  parameter  int LPG = ccv_params_pkg::CCV_L_PAGE_SHIFT - $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES), // 9
  localparam int WPG = WLA - LPG,
  localparam int WNX = LPG + 2,
  localparam int WBK = $clog2(NBK)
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
  // PF_DROPPED: the lead in 16, the lines dropped (1-7) in 17.
  output logic                 dl_cc16h,
  output logic [2:0]           dn_cc17h
);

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
  // next, eok and elast, the leads in 16 and the drop count): one gate, on
  // while anything is in flight. E's line and flags are read only while E
  // is valid, and dc only under dl, so loading them on the gate's other
  // cycles is harmless.
  logic           ev_q_cc15h, wv_q_cc15h, eok_q_cc15h, elast_q_cc15h, cl_q_cc16h, dl_q_cc16h;
  logic [2:0]     dc_q_cc16h;
  logic iv_en_cc13h;
  assign iv_en_cc13h = tl_q_cc13h || iv_q_cc14h;
  logic sv_en_cc15h;
  assign sv_en_cc15h = clr_q_cc14h || iv_q_cc14h || ev_q_cc15h || wv_q_cc15h
                    || cl_q_cc16h || dl_q_cc16h;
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
  // The span W keeps for a drop's count: from n0 to the nearer of end and
  // the page's edge, in offsets along the stride (0 when n0 is outside).
  // end is at most degree strides past n0 (dcu_pf_st), so 6 bits hold it.
  logic isg_cc14h;
  assign isg_cc14h = ist_q_cc14h[3];
  logic [WNX-1:0] ispn_cc14h;
  assign ispn_cc14h = isg_cc14h ? (in0_q_cc14h - iend_q_cc14h) : (iend_q_cc14h - in0_q_cc14h);
  logic [WNX-1:0] iedg_cc14h;
  assign iedg_cc14h = isg_cc14h ? (in0_q_cc14h + WNX'(1))
                                        : (WNX'(1 << LPG) - in0_q_cc14h);
  logic iin_cc14h;
  assign iin_cc14h = inpg(in0_q_cc14h);
  logic [WNX-1:0] imin_cc14h;
  assign imin_cc14h = ($signed(ispn_cc14h) < $signed(iedg_cc14h)) ? ispn_cc14h : iedg_cc14h;
  logic [5:0] isp_cc14h;
  assign isp_cc14h = !iin_cc14h ? 6'd0 : (|imin_cc14h[WNX-1:6]) ? 6'd63 : imin_cc14h[5:0];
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
  logic [5:0]     wsp_q_cc15h;
  function automatic logic okl(input logic [WNX-1:0] c, input logic [WNX-1:0] e, input logic sg);
    return inpg(c) && ahd(e, c, sg);
  endfunction
  logic emit_cc15h;
  assign emit_cc15h = ev_q_cc15h && eok_q_cc15h;
  logic efree_cc15h;
  assign efree_cc15h = !ev_q_cc15h || !eok_q_cc15h || elast_q_cc15h;
  // E's next: W, else I, when it frees; W's: I unless E takes it.
  logic etw_cc15h;
  assign etw_cc15h = efree_cc15h && wv_q_cc15h;                       // E takes W
  logic eti_cc15h;
  assign eti_cc15h = efree_cc15h && !wv_q_cc15h && iv_q_cc14h;        // E takes I
  logic wti_cc15h;
  assign wti_cc15h = iv_q_cc14h && !eti_cc15h;                        // W takes I
  logic drop_cc15h;
  assign drop_cc15h = wti_cc15h && wv_q_cc15h && !etw_cc15h && !clr_q_cc14h;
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

  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      ev_q_cc15h <= 1'b0;
    end else if (sv_en_cc15h) begin
      ev_q_cc15h <= !clr_q_cc14h && (efree_cc15h ? (wv_q_cc15h || iv_q_cc14h) : 1'b1);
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
      wv_q_cc15h <= !clr_q_cc14h && (wti_cc15h || (wv_q_cc15h && !etw_cc15h));
    end
  end
  logic wf_en_cc14h;
  assign wf_en_cc14h = iv_q_cc14h;
  always_ff @(posedge dcu_core_clk) begin
    if (wf_en_cc14h) begin
      wpg_q_cc15h  <= ipg_q_cc14h;
      wn0_q_cc15h  <= in0_q_cc14h;
      wend_q_cc15h <= iend_q_cc14h;
      wst_q_cc15h  <= ist_q_cc14h;
      wsp_q_cc15h  <= isp_cc14h;
    end
  end
  // W's lines, for a drop: how many j in 0..6 have j*|st| below its span.
  logic [2:0] wsm_cc15h;
  assign wsm_cc15h = wst_q_cc15h[3] ? 3'(-wst_q_cc15h) : wst_q_cc15h[2:0];
  logic [2:0] wcnt_cc15h;
  always_comb begin
    wcnt_cc15h = '0;
    for (int j = 0; j < 7; j++)
      wcnt_cc15h += 3'(6'(j * wsm_cc15h) < wsp_q_cc15h);
  end

  // ---- 16: the leads -------------------------------------------------------
  (* keep *) logic [WLA-1:0] ca_q_cc16h;
  // dc follows W's count whenever the control runs; it is read only under
  // dl, which W's being valid a cycle earlier implies.
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      cl_q_cc16h <= 1'b0;
      dl_q_cc16h <= 1'b0;
    end else if (sv_en_cc15h) begin
      cl_q_cc16h <= emit_cc15h && !clr_q_cc14h;
      dl_q_cc16h <= drop_cc15h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (sv_en_cc15h) begin
      dc_q_cc16h <= wcnt_cc15h;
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
  logic [2:0]     dn_q_cc17h;
  logic c_en_cc16h;
  assign c_en_cc16h = cl_q_cc16h || dl_q_cc16h;   // dn shares the line's gate
  always_ff @(posedge dcu_core_clk) begin
    if (c_en_cc16h) begin
      cla_q_cc17h <= ca_q_cc16h;
      cbk_q_cc17h <= ca_q_cc16h[WBK-1:0];
      dn_q_cc17h  <= dc_q_cc16h;
    end
  end
  assign cl_cc16h  = cl_q_cc16h;
  assign dl_cc16h  = dl_q_cc16h;
  assign cla_cc17h = cla_q_cc17h;
  assign cbk_cc17h = cbk_q_cc17h;
  assign dn_cc17h  = dn_q_cc17h;

`ifndef SYNTHESIS
  `CCV_ASSERT(pf_seq_w_needs_e, !wv_q_cc15h || ev_q_cc15h)
  `CCV_COVER(pf_seq_replace, drop_cc15h)
  `CCV_COVER(pf_seq_w_to_e, etw_cc15h && wv_q_cc15h && ev_q_cc15h)
  `CCV_COVER(pf_seq_page_edge, ev_q_cc15h && !inpg(ecur_q_cc15h))
`endif

endmodule
`undef CCV_CLK
`undef CCV_RST
