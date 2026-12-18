//===-- dcu_bdat.sv - DCU bank data: one bank's read data, check and event ---===//
//
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab, "MA's Phase 2", slice 1: the stage table's D3 to D5
//       rows, the module partition's dcu_bdat row, "Machine errors" (rev
//       158)); MA's rulings on DI-85 (MA rev 299) and DI-87 (MA rev 302), and
//       DI-88 (the wdata select beside the SRAMs).
//
// One instance per bank (8). The bank's 8 data SRAMs (512 x 137, one
// (137,128) code word of each line each) sit in dcu_bctl beside the flops
// that own their ce, we and address (CG-5; DI-87 (1)(a)), and so does their
// wdata select (DI-88). This module is the read side:
//
//   D1 = H+3  dcu_bctl's access is a read (rd, from its flops): flopped here
//        as the lead of everything below.
//   D2        the read's {set, way} (row) from dcu_bctl's flop, captured.
//   D3 = H+5  the word on rdata (dcu_bctl's macro launch), flopped behind the
//        macro (dq, 1,096): dcu_rslot's route reads it at D4.
//   D4 = H+6  each code word's check bits recomputed from the data (8
//        ccv_common_secded_enc, K = 128) and flopped (rc, 72; DI-87 (2)):
//        the recomputed bits change with nearly every read, so their gate
//        is efficient where a flopped syndrome, almost always 0, would not
//        be.
//   D5 = H+7  each syndrome is rc XOR the stored check bits, which the flop
//        behind the macro still holds (no read's data lands before D5 ends:
//        a bank is accessed at most every other cycle), and classified by
//        ccv_common_secded_fix (sec, ded). Each code word that erred flops
//        its syndrome and UE bit; an error-free read leaves those gates
//        closed.
//   D6 = H+8  one event a read (DI-85 (b)): UE if any code word is UE, else
//        CE; the code word named is the lowest UE, else the lowest CE, and
//        the syndrome is its (DI-85 (c)). The lead (evl) is the error's flop
//        at D6, so ccv_common_err sees a lead only on an error; the payload
//        is flopped a cycle on (D7). The fix's classification and a pick
//        behind it do not fit one stage, so the event takes D6 for the pick,
//        a cycle on the error path, which is off every timed one (MA rev
//        302, TI-655). Beside the lead, ce2: the read had an error and no
//        UE, so it needs a CE's second answer, dcu_park's CE entry (DI-153,
//        MA rev 460), flopped at D5's end from the same classification.
//
// The reference is the DCU model's response check bits and its error
// classification (sim/dcu/dcu_core.cpp; sim/skel/secded.h, the code bit for
// bit), and test/dcu/bdat_tb.cpp holds this module to a value model.
//
// Controls (test/dcu/cg-build.sh builds them): CCV_CTL_BDAT_NOXOR (the
// stored check bits left out of the syndrome, so a flipped bit, a stored
// check bit's included, is missed: MA's DI-87 (2) control),
// CCV_CTL_BDAT_CE_FIRST (the lowest nonzero code word reported over
// a UE elsewhere in the line), CCV_CTL_BDAT_FIXCE (dcu_fix's read raises
// the CE it rewrites again: MA rev 498 (1)(f)), CCV_CTL_BDAT_EVRAISE (the
// EvictR's read raises its own errors, which are dcu_wb's: DI-256). Each
// must fail the bench.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_bdat #(
  parameter  int BANK = 0,                                           // this bank
  parameter  int WS   = ccv_prov_pkg::CCV_W_DCU_SET,                 // set index, 9
  parameter  int WAYS = ccv_prov_pkg::CCV_DCU_WAYS,                  // 8
  localparam int NB   = $clog2(ccv_params_pkg::CCV_DCU_BANKS),         // bank bits, 3
  localparam int WR   = WS - NB,                                     // set in the bank, 6
  localparam int WWY  = WAYS > 1 ? $clog2(WAYS) : 1,                 // 3
  localparam int WRW  = WR + WWY,                                    // SRAM row, 9
  localparam int NI   = 8,                                           // SRAM instances (code words) a bank
  localparam int K    = 128,                                         // data bits a code word
  localparam int R    = $clog2(K + $clog2(K) + 1) + 1,               // check bits a code word, 9
  localparam int CW   = K + R,                                       // 137
  localparam int WI   = $clog2(NI)                                   // 3
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // D1: this cycle's access is a read, from dcu_bctl's flops.
  input  logic                   rd_cc04h,
  input  logic                   fxr_cc04h,      // dcu_bctl's fxg: with rd, the read is dcu_fix's (MA rev 498 (1)(f))
  input  logic                   evr_cc04h,      // dcu_bctl's: with rd, the read is the EvictR's (DI-256)
  // D2: its row, {set within the bank, way}, from dcu_bctl's flop.
  input  logic [WRW-1:0]         row_cc05h,
  // D3: the SRAMs' read word, instance i at [i*CW +: CW] = {check, data}.
  input  logic [NI*CW-1:0]       rdata_cc06h,
  // D4: the flop behind the macro, for dcu_rslot's route.
  output logic [NI*CW-1:0]       dq_cc07h,
  // D5: the check bits recomputed from it (code word i at [i*R +: R]), for
  // dcu_fix's syndrome of its rewrite's read (dq still holds through D5).
  output logic [NI*R-1:0]        rc_cc08h,
  // D6: the event's lead (a read at D5 found an error).
  output logic                   evl_cc09h,
  // D6: the read needs a CE's second answer (a correctable error and no UE
  // in the read; DI-153, MA rev 460): dcu_park's CE entry.
  output logic                   ce2_cc09h,
  // D7: its payload.
  output logic                   ev_v_cc10h,     // an error: CE or UE
  output logic                   ev_ue_cc10h,
  output logic [WI-1:0]          ev_inst_cc10h,  // the code word named (DI-85 (c))
  output logic [R-1:0]           ev_syn_cc10h,
  output logic [WRW-1:0]         ev_row_cc10h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- the read's valid, D2 to D5 (written every cycle) ---------------------
  logic rv_q_cc05h, rv_q_cc06h, rv_q_cc07h, rv_q_cc08h;
  logic fr_q_cc05h, fr_q_cc06h, fr_q_cc07h, fr_q_cc08h;   // dcu_fix's read, beside rv
  logic er_q_cc05h, er_q_cc06h, er_q_cc07h, er_q_cc08h;   // the EvictR's read, beside rv
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      rv_q_cc05h <= 1'b0;
      rv_q_cc06h <= 1'b0;
      rv_q_cc07h <= 1'b0;
      rv_q_cc08h <= 1'b0;
      fr_q_cc05h <= 1'b0;
      fr_q_cc06h <= 1'b0;
      fr_q_cc07h <= 1'b0;
      fr_q_cc08h <= 1'b0;
      er_q_cc05h <= 1'b0;
      er_q_cc06h <= 1'b0;
      er_q_cc07h <= 1'b0;
      er_q_cc08h <= 1'b0;
    end else begin
      rv_q_cc05h <= rd_cc04h;
      rv_q_cc06h <= rv_q_cc05h;
      rv_q_cc07h <= rv_q_cc06h;
      rv_q_cc08h <= rv_q_cc07h;
      fr_q_cc05h <= rd_cc04h && fxr_cc04h;
      fr_q_cc06h <= fr_q_cc05h;
      fr_q_cc07h <= fr_q_cc06h;
      fr_q_cc08h <= fr_q_cc07h;
      er_q_cc05h <= rd_cc04h && evr_cc04h;
      er_q_cc06h <= er_q_cc05h;
      er_q_cc07h <= er_q_cc06h;
      er_q_cc08h <= er_q_cc07h;
    end
  end

  // ---- the row, D2 to D5 ------------------------------------------------------
  // Two stages, since the next read's row lands two cycles after this one's.
  logic ra_en_cc05h;
  assign ra_en_cc05h = rv_q_cc05h;
  logic rb_en_cc07h;
  assign rb_en_cc07h = rv_q_cc07h;
  logic [WRW-1:0] ra_q_cc06h, rb_q_cc08h;
  always_ff @(posedge dcu_core_clk) begin
    if (ra_en_cc05h) ra_q_cc06h <= row_cc05h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rb_en_cc07h) rb_q_cc08h <= ra_q_cc06h;
  end

  // ---- D3: the flop behind the macro ------------------------------------------
  // Two copies (NGD-7; the DCU tab's port table: a flop that also feeds logic
  // inside has a (* keep *) copy for the port): dq for dcu_rslot, dqi for
  // the check here.
  logic dq_en_cc06h;
  assign dq_en_cc06h = rv_q_cc06h;
  (* keep *) logic [NI*CW-1:0] dq_q_cc07h, dqi_q_cc07h;
  always_ff @(posedge dcu_core_clk) begin
    if (dq_en_cc06h) begin
      dq_q_cc07h  <= rdata_cc06h;
      dqi_q_cc07h <= rdata_cc06h;
    end
  end
  assign dq_cc07h = dq_q_cc07h;

  // ---- D4: the check bits recomputed, flopped (DI-87 (2)) ---------------------
  logic [NI*R-1:0] rc_cc07h;
  for (genvar i = 0; i < NI; i++) begin : g_enc
    ccv_common_secded_enc #(.K(K)) u_enc (
      .data (dqi_q_cc07h[i*CW +: K]),
      .chk  (rc_cc07h[i*R +: R]));
  end
  logic rc_en_cc07h;
  assign rc_en_cc07h = rv_q_cc07h;
  // Two copies (NGD-7): rco for dcu_fix's port, rc for the check here.
  (* keep *) logic [NI*R-1:0] rc_q_cc08h, rco_q_cc08h;
  always_ff @(posedge dcu_core_clk) begin
    if (rc_en_cc07h) begin
      rc_q_cc08h  <= rc_cc07h;
      rco_q_cc08h <= rc_cc07h;
    end
  end
  assign rc_cc08h = rco_q_cc08h;

  // ---- D5: the syndromes and their class, flopped on an error ---------------
  // Each syndrome is the recomputed bits XOR the stored ones, which dqi
  // still holds. Each code word's syndrome and UE bit (ded,
  // ccv_common_secded_fix's) are flopped only when that word erred;
  // error-free reads leave every such gate closed. The pick of the code word named takes the next stage: the fix's
  // classification (15.4 NGD) and a pick behind it are more than one stage.
  logic [R-1:0]  syn_cc08h [NI];
  logic [NI-1:0] nz_cc08h, ded_cc08h, sec_cc08h;
  for (genvar i = 0; i < NI; i++) begin : g_syn
`ifdef CCV_CTL_BDAT_NOXOR
    // The control: the stored check bits left out, the recomputed bits
    // XORed with themselves re-encoded (always 0: every error missed).
    assign syn_cc08h[i] = rc_q_cc08h[i*R +: R] ^ rc_cc07h[i*R +: R];
`else
    assign syn_cc08h[i] = rc_q_cc08h[i*R +: R] ^ dqi_q_cc07h[i*CW + K +: R];
`endif
    assign nz_cc08h[i]  = |syn_cc08h[i];
    /* verilator lint_off PINCONNECTEMPTY */
    ccv_common_secded_fix #(.K(K)) u_fix (
      .data ('0),
      .syn  (syn_cc08h[i]),
      .q    (),
      .sec  (sec_cc08h[i]),
      .ded  (ded_cc08h[i]));
    /* verilator lint_on PINCONNECTEMPTY */
  end
  // dcu_fix's own read finds the CE it was sent to rewrite: no new event
  // and no second answer for it (MA rev 498 (1)(f)). A UE it finds is new,
  // and is raised as on any read ((1)(c)).
`ifdef CCV_CTL_BDAT_FIXCE
  logic fm_cc08h;   // the control: the fix's read raises its CE again
  assign fm_cc08h = 1'b0;
`else
  logic fm_cc08h;
  assign fm_cc08h = fr_q_cc08h && !(|(ded_cc08h & nz_cc08h));
`endif
  // The EvictR's read (DI-256) raises nothing here: dcu_wb corrects each
  // word it buffers and raises the victim's CE or UE itself.
`ifdef CCV_CTL_BDAT_EVRAISE
  logic em_cc08h;   // the control: the EvictR's read raises its errors here too
  assign em_cc08h = 1'b0;
`else
  logic em_cc08h;
  assign em_cc08h = er_q_cc08h;
`endif
  logic ep_cc08h;
  assign ep_cc08h = rv_q_cc08h && |nz_cc08h && !fm_cc08h && !em_cc08h;
  logic ep_q_cc09h;
  (* keep *) logic evl_q_cc09h;   // the port's copy of ep_q_cc09h
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      ep_q_cc09h  <= 1'b0;
      evl_q_cc09h <= 1'b0;
    end else begin
      ep_q_cc09h  <= ep_cc08h;
      evl_q_cc09h <= ep_cc08h;
    end
  end
  // Each code word's syndrome and UE bit, gated on its own error (a shallow
  // enable: its 9 bits' XOR and OR); which words erred in this read is the
  // 8-bit nzf, written with every read's check. The row needs no flop here:
  // rb holds it through D6, since the next read's lands at D6's end.
  logic [NI-1:0]   nzf_q_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) nzf_q_cc09h <= '0;
    else          nzf_q_cc09h <= nz_cc08h & {NI{rv_q_cc08h}};
  end
  logic [R-1:0]  syn_q_cc09h [NI];
  logic [NI-1:0] ded_q_cc09h;
  for (genvar i = 0; i < NI; i++) begin : g_es
    logic es_en_cc08h;
    assign es_en_cc08h = rv_q_cc08h && nz_cc08h[i];
    always_ff @(posedge dcu_core_clk) begin
      if (es_en_cc08h) begin
        syn_q_cc09h[i] <= syn_cc08h[i];
        ded_q_cc09h[i] <= ded_cc08h[i];
      end
    end
  end
  assign evl_cc09h = evl_q_cc09h;
  // The CE's second answer (DI-153, MA rev 460): an error in the read and no
  // word of it UE. A port-only flop, beside the event's lead.
`ifdef CCV_CTL_BDAT_CE2_ANY
  logic ce2_cc08h;
  assign ce2_cc08h = rv_q_cc08h && |nz_cc08h;
`else
  logic ce2_cc08h;
  assign ce2_cc08h = rv_q_cc08h && |nz_cc08h && !(|(ded_cc08h & nz_cc08h)) && !fm_cc08h && !em_cc08h;
`endif
  logic ce2_q_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    ce2_q_cc09h <= !rst_r01h && ce2_cc08h;
  end
  assign ce2_cc09h = ce2_q_cc09h;

  // ---- D6: the code word named, the lowest UE, else the lowest nonzero -------
  // (DI-85 (c)), and the event's payload, flopped.
  logic [NI-1:0] dedf_cc09h, cand_cc09h, first_cc09h;
  logic [R-1:0]  ssel_cc09h;
  logic [WI-1:0] inst_cc09h;
  assign dedf_cc09h = ded_q_cc09h & nzf_q_cc09h;   // this read's UE words
  logic ue_cc09h;
  assign ue_cc09h = |dedf_cc09h;
  always_comb begin
`ifdef CCV_CTL_BDAT_CE_FIRST
    cand_cc09h = nzf_q_cc09h;
`else
    cand_cc09h = ue_cc09h ? dedf_cc09h : nzf_q_cc09h;
`endif
    for (int i = 0; i < NI; i++) begin
      first_cc09h[i] = cand_cc09h[i];
      for (int j = 0; j < i; j++) first_cc09h[i] = first_cc09h[i] && !cand_cc09h[j];
    end
    ssel_cc09h = '0;
    inst_cc09h = '0;
    for (int i = 0; i < NI; i++) begin
      ssel_cc09h |= syn_q_cc09h[i] & {R{first_cc09h[i]}};
      inst_cc09h |= WI'(i) & {WI{first_cc09h[i]}};
    end
  end
  logic ev_v_q_cc10h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) ev_v_q_cc10h <= 1'b0;
    else          ev_v_q_cc10h <= ep_q_cc09h;
  end
  logic ev_en_cc09h;
  assign ev_en_cc09h = ep_q_cc09h;
  logic           ev_ue_q_cc10h;
  logic [WI-1:0]  ev_inst_q_cc10h;
  logic [R-1:0]   ev_syn_q_cc10h;
  logic [WRW-1:0] ev_row_q_cc10h;
  always_ff @(posedge dcu_core_clk) begin
    if (ev_en_cc09h) begin
      ev_ue_q_cc10h   <= ue_cc09h;
      ev_inst_q_cc10h <= inst_cc09h;
      ev_syn_q_cc10h  <= ssel_cc09h;
      ev_row_q_cc10h  <= rb_q_cc08h;
    end
  end
  assign ev_v_cc10h    = ev_v_q_cc10h;
  assign ev_ue_cc10h   = ev_ue_q_cc10h;
  assign ev_inst_cc10h = ev_inst_q_cc10h;
  assign ev_syn_cc10h  = ev_syn_q_cc10h;
  assign ev_row_cc10h  = ev_row_q_cc10h;

  // Every nonzero syndrome is a single (sec) or a multiple (ded) error.
  `CCV_ASSERT(bdat_classified, !rv_q_cc08h || (nz_cc08h == (sec_cc08h | ded_cc08h)))
  // A bank's reads are two cycles apart at least (the SRAM's every-other-
  // cycle rule), which dqi holding through D5 relies on.
  `CCV_ASSERT(bdat_read_gap, !(rd_cc04h && rv_q_cc05h))
  // A read is the fix's or the EvictR's, never both.
  `CCV_ASSERT(bdat_read_kind, !(rd_cc04h && fxr_cc04h && evr_cc04h))
endmodule
`undef CCV_CLK
`undef CCV_RST
