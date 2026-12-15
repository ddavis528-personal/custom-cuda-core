//===-- dcu_pf_tin.sv - DCU prefetcher's train intake ---------------------===//
//
// Spec: MA-70 (PF-62; MA revs 517-536), DI-204 (2) as amended by DI-205:
// the prefetcher trains on a flopped copy of each event, a cycle late or
// more (MA-70 (5)); eight banks can each raise an event in one cycle, so
// the intake is one slot a bank and a round-robin pick of one event a
// cycle into the stream table. Priced in the DCU model as
// CCV_DCU_PF_TRAIN_RATE=1, CCV_DCU_PF_TRAIN_FIFO=0 (S1 +0.033% at lat 1).
// The stage form is DI's proposal until MA rules DI-204.
//
// An event is a bank's demand miss that allocated its own buffer (a load,
// or a store under TRAIN_ST) or a demand's first use of a prefetched line
// (a pf-bit hit, or a merge into a prefetch's buffer, `late`). Its valid
// leads its payload by a cycle (tv in 05, the line and its kind in 06), as
// every DCU capture does: nothing earlier than the valid names an event,
// so the valids are captured every cycle (CG-5), interface lead flops
// charged to the block's 2% (RI-15), and each slot's payload is captured
// under that flop.
//
// Slot b takes bank b's event when it is free; an event whose bank's slot
// is held is dropped (sim-only cover pf_tin_drop). The pick in 06 takes
// the first held slot after the last one picked, and its event leaves on
// the flops in 07 (ov, ouse, olate, ola). clr (PF_CTRL's CLEAR or any
// configuration write, from dcu_pfcfg's flop; MA rev 528) empties the
// slots.
//
// test/dcu/pf_tin_tb.cpp holds this module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_pf_tin #(
  parameter  int NBK = ccv_params_pkg::CCV_DCU_BANKS,                 // 8
  parameter  int WLA = ccv_prov_pkg::CCV_P_W_PA - $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES)  // line address, 41
) (
  input  logic                 dcu_core_clk,
  input  logic                 rst_n,
  // Each bank's event: the valid (LEAD) in 05, its kind and line in 06.
  input  logic [NBK-1:0]       tv_cc05h,
  input  logic [NBK-1:0]       tuse_cc06h,     // a use (1) or a miss (0)
  input  logic [NBK-1:0]       tlate_cc06h,    // a use's merge into a prefetch's buffer
  input  logic [NBK*WLA-1:0]   tla_cc06h,      // the line's address, PA[47:7]
  input  logic                 clr_cc06h,      // dcu_pfcfg: empty the slots
  // The event picked, to the stream table: its lead in 06 (a slot is held;
  // a clr may still cancel it), the rest in 07.
  output logic                 ol_cc06h,
  output logic                 ov_cc07h,
  output logic                 ouse_cc07h,
  output logic                 olate_cc07h,
  output logic [WLA-1:0]       ola_cc07h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- The valids, captured every cycle (CG-5; lead flops) ---------------
  logic [NBK-1:0] tv_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) tv_q_cc06h <= '0;
    else          tv_q_cc06h <= tv_cc05h;
  end

  // ---- The slots --------------------------------------------------------
  logic [NBK-1:0]     sv_q_cc06h;
  logic [NBK-1:0]     suse_q_cc06h, slate_q_cc06h;
  logic [WLA-1:0]     sla_q_cc06h [NBK];
  logic [NBK-1:0]     pick_cc06h;   // one-hot, from the slots' flops
  // A slot takes its bank's event while free; the payload under that.
  logic  [NBK-1:0]     cap_cc06h;
  assign cap_cc06h = tv_q_cc06h & ~sv_q_cc06h;
  for (genvar b = 0; b < NBK; b++) begin : g_slot
    logic cap_en_cc06h;
    assign cap_en_cc06h = cap_cc06h[b];
    always_ff @(posedge dcu_core_clk) begin
      if (cap_en_cc06h) begin
        suse_q_cc06h[b]  <= tuse_cc06h[b];
        slate_q_cc06h[b] <= tlate_cc06h[b];
        sla_q_cc06h[b]   <= tla_cc06h[b*WLA +: WLA];
      end
    end
  end
  // The slots' valids change only with an event or a held slot.
  logic sv_en_cc06h;
  assign sv_en_cc06h = (|tv_q_cc06h) || (|sv_q_cc06h);
  // ol_q is |sv_q, its own flop for the lead output (a register driving an
  // output drives nothing else, NGD-7).
  logic ol_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      sv_q_cc06h <= '0;
      ol_q_cc06h <= 1'b0;
    end else if (sv_en_cc06h) begin
      sv_q_cc06h <= clr_cc06h ? '0 : ((sv_q_cc06h & ~pick_cc06h) | cap_cc06h);
      ol_q_cc06h <= !clr_cc06h && (|((sv_q_cc06h & ~pick_cc06h) | cap_cc06h));
    end
  end

  // ---- The pick: round robin from the bank after the last one picked -----
  // rm_q holds the banks after the last one picked (one-hot form, so no
  // encoded pointer fans out into the select): the lowest held slot among
  // them, else the lowest held slot.
  logic [NBK-1:0] rm_q_cc06h;
  logic [NBK-1:0] hi_cc06h, phi_cc06h, plo_cc06h, rm_nx_cc06h;
  logic           pv_cc06h;
  always_comb begin
    hi_cc06h = sv_q_cc06h & rm_q_cc06h;
    for (int j = 0; j < NBK; j++) begin
      phi_cc06h[j] = hi_cc06h[j]   && (j == 0 || !(|(hi_cc06h   & ((NBK'(1) << j) - NBK'(1)))));
      plo_cc06h[j] = sv_q_cc06h[j] && (j == 0 || !(|(sv_q_cc06h & ((NBK'(1) << j) - NBK'(1)))));
    end
    pick_cc06h = (|hi_cc06h) ? phi_cc06h : plo_cc06h;
    pv_cc06h   = |sv_q_cc06h;
    for (int j = 0; j < NBK; j++)
      rm_nx_cc06h[j] = |(pick_cc06h & ((NBK'(1) << j) - NBK'(1)));
  end
  // The picked slot's event, an AND-OR select on the one-hot pick.
  logic           suse_pk_cc06h, slate_pk_cc06h;
  logic [WLA-1:0] sla_pk_cc06h;
  always_comb begin
    suse_pk_cc06h  = 1'b0;
    slate_pk_cc06h = 1'b0;
    sla_pk_cc06h   = '0;
    for (int j = 0; j < NBK; j++) begin
      suse_pk_cc06h  |= pick_cc06h[j] & suse_q_cc06h[j];
      slate_pk_cc06h |= pick_cc06h[j] & slate_q_cc06h[j];
      sla_pk_cc06h   |= {WLA{pick_cc06h[j]}} & sla_q_cc06h[j];
    end
  end
  // A slot emptied by clr in the same cycle is picked but not sent.
  logic pick_en_cc06h;
  assign pick_en_cc06h = pv_cc06h;
  logic          ov_q_cc07h;
  logic          ouse_q_cc07h, olate_q_cc07h;
  logic [WLA-1:0] ola_q_cc07h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) ov_q_cc07h <= 1'b0;
    else          ov_q_cc07h <= pv_cc06h && !clr_cc06h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) rm_q_cc06h <= ~NBK'(1);   // as if bank 0 was picked last
    else if (pick_en_cc06h) rm_q_cc06h <= rm_nx_cc06h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (pick_en_cc06h) begin
      ouse_q_cc07h  <= suse_pk_cc06h;
      olate_q_cc07h <= slate_pk_cc06h;
      ola_q_cc07h   <= sla_pk_cc06h;
    end
  end
  assign ol_cc06h    = ol_q_cc06h;
  assign ov_cc07h    = ov_q_cc07h;
  assign ouse_cc07h  = ouse_q_cc07h;
  assign olate_cc07h = olate_q_cc07h;
  assign ola_cc07h   = ola_q_cc07h;

`ifndef SYNTHESIS
  // An event whose bank's slot is held is dropped (the model's
  // dcu_pf_train_drop_* bins).
  logic [NBK-1:0] drop_cc06h;
  assign drop_cc06h = tv_q_cc06h & sv_q_cc06h;
  `CCV_COVER(pf_tin_drop, |drop_cc06h)
  `CCV_ASSERT(pf_tin_pick_onehot, $onehot0(pick_cc06h))
  `CCV_ASSERT(pf_tin_pick_held, (pick_cc06h & ~sv_q_cc06h) == '0)
`endif

endmodule
`undef CCV_CLK
`undef CCV_RST
