//===-- dcu_btag.sv - DCU bank tags: one bank's tag RF and its compare ----===//
//
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab, "MA's Phase 2", slice 1 (rev 82): the stage table's
//       D0 and D1 rows, the module partition's dcu_btag row and the port
//       budgets).
//
// One instance per bank (8). The bank's tags sit in NRF register files
// (ccv_common_rf_1r1w, 64 x 140 at 8 ways: four ways' entries a word), one
// word per set of the bank. A way's entry is {dirty, state[1:0], tag}: the
// tag is the line PA above the set index (PA[47:16]), and state 0 is
// invalid; what the other states mean is slice 2's (fills, stores, probes).
//
//   H+1  the leads (each slot's valid and lead_set_index's bank bits, on the
//        channel's wires): the lowest slot whose lead names this bank is
//        picked and flopped. MIU's A2 drops every other slot on the bank
//        (MA-27), so one lookup a cycle reads a bank's tags.
//   D0 = H+2  the pick reads the RFs (re from the pick's flops, CG-5), at the
//        set that slot's dcu_cap holds.
//   D1 = H+3  the read words against the picked slot's line PA from its
//        dcu_cap: the one-hot way and the hit by half of the ways, flopped,
//        with each way's state and dirty.
//   D2 = H+4  the way straight from its flop; the hit (an OR of two flops)
//        and the hit way's state and dirty (a select of the flopped ways)
//        just after them (TI-628: the macro's scan mux leaves the read data
//        no room for the whole OR before D2). To dcu_bctl, read through
//        dcu_bctl's own carry of the lookup (they hold their last value
//        otherwise).
//
// The pick is flopped here from the channel's lead wires rather than decoded
// from dcu_cap's D0 flops: the RFs' read enable must come from this module's
// own flops (CG-5; docs/rtl-coding-style.md, "Hard macros"), and a decode
// of dcu_cap's outputs would be an input. Those pick flops capture an
// interface lead every cycle: a "lead": true waiver, charged to the block's
// 2% (as dcu_cap's lead flops are).
//
// The write port (slice 2's fills and state changes; the bench preloads the
// tags through it) follows the valid-leads-payload rule: twe, a write's
// lead, is flopped here and is the RFs' we; the set and the words come a
// cycle later, straight to the RFs' pins. Its stage tags are placeholders
// until slice 2 times the fill path.
//
// The relook port (slice 2 part 1, increment B; DI-70): dcu_bctl's tag
// read for a lookup marked tag-stale. xv, from dcu_bctl's flop, asks; the
// read is taken in a cycle when no lead names the bank (H+1), a decision
// dcu_bctl makes from the same leads, so there is no grant. Taken, it reads
// as a lead would: the set (xs) at D0 and the line (xl) at D1, both held in
// dcu_bctl's flops, and its result on the same flops at D2, a cycle no
// lookup's result can use.
//
// The fill's tag write (DI-25; MA rev 234, the coupling as MA ruled on
// DI-72, rev 239; the split take, DI-73, rev 240): a lean read-modify-
// write, one engine a bank. dcu_bctl offers its head fill from its flops
// (mc); the read is taken here in a cycle when no lead names the bank and
// no relook asks, the same test dcu_bctl grants on: at the fill's W (D0
// here) the set (ms) and the way (mwy), and the data's write beside it in
// dcu_bdat. dcu_bctl confirms the grant at W (mw, a flop of it); a read
// not confirmed is spare and writes nothing. At W+1 the read word is
// merged with the way's new entry (me) on its way to the RFs' write pins:
// no word is held. Two RMWs to a set cannot lose a
// tag: a fill's W takes the bank, so no grant comes in the cycle after one,
// and no read in the cycle an RMW writes (asserted: btag_rmw_rbw).
//
// The RFs run on one array clock gate (ccv_common_array_cg, MACRO-4), open
// only on an edge that reads or writes them.
//
// The reference is the DCU model's tag lookup (sim/dcu/dcu_core.cpp,
// find()), and test/dcu/btag_tb.cpp holds this module to a value model.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_btag #(
  parameter  int BANK  = 0,                                          // this bank
  parameter  int SLOTS = 4,                                          // ccv_miu_dcu_req slots
  parameter  int NB    = $clog2(ccv_params_pkg::CCV_DCU_BANKS),        // bank bits, 3
  parameter  int WS    = ccv_prov_pkg::CCV_W_DCU_SET,                // set index, 9
  parameter  int WAYS  = ccv_prov_pkg::CCV_DCU_WAYS,                 // 8
  parameter  int WA    = ccv_prov_pkg::CCV_P_W_PA,                   // 48
  parameter  int WO    = $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES),     // 7
  localparam int WL    = WA - WO,                                    // line PA, 41
  localparam int WT    = WL - WS,                                    // tag, 32
  localparam int WE    = WT + 3,                                     // way entry, 35
  localparam int WPR   = 4,                                          // ways per RF word
  localparam int NRF   = (WAYS + WPR - 1) / WPR,                     // 2
  localparam int WW    = WPR * WE,                                   // RF word, 140
  localparam int WR    = WS - NB,                                    // RF address, 6
  localparam int WWY   = WAYS > 1 ? $clog2(WAYS) : 1
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // H+1: the channel's leads, each slot's valid and its set's bank bits.
  input  logic [SLOTS-1:0]       rv_cc01h,
  input  logic [SLOTS*NB-1:0]    lsb_cc01h,
  // D0: each slot's set, from its dcu_cap.
  input  logic [SLOTS*WS-1:0]    lsi_cc02h,
  // D1: each slot's line PA, from its dcu_cap.
  input  logic [SLOTS*WL-1:0]    pa_cc03h,
  // The relook (DI-70): its ask at H+1, its set at D0 and line at D1, all
  // from dcu_bctl's flops.
  input  logic                   xv_cc01h,
  input  logic [WR-1:0]          xs_cc02h,
  input  logic [WL-1:0]          xl_cc03h,
  // The fill's tag RMW (DI-25, DI-73): the offer at H+1; the set, the way
  // and the grant's confirmation at D0 (the fill's W); the way's new entry
  // at W+1.
  input  logic                   mc_cc01h,
  input  logic                   mw_cc02h,
  input  logic [WR-1:0]          ms_cc02h,
  input  logic [WWY-1:0]         mwy_cc02h,
  input  logic [WE-1:0]          me_cc03h,
  // The write port: twe a cycle ahead of the set and the words (slice 2).
  input  logic [NRF-1:0]         twe_cc02h,
  input  logic [WR-1:0]          twa_cc03h,
  input  logic [NRF*WW-1:0]      twd_cc03h,
  // D2: the lookup's tag result.
  output logic                   hit_cc04h,
  output logic [WAYS-1:0]        way_cc04h,      // one-hot, 0 on a miss
  output logic [1:0]             st_cc04h,       // the hit way's state
  output logic                   dty_cc04h       // the hit way's dirty
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- H+1: the lowest slot whose lead names this bank --------------------
  logic [SLOTS-1:0] nm_cc01h, pk_cc01h;
  always_comb begin
    for (int s = 0; s < SLOTS; s++)
      nm_cc01h[s] = rv_cc01h[s] && lsb_cc01h[s*NB +: NB] == NB'(BANK);
    for (int s = 0; s < SLOTS; s++) begin
      pk_cc01h[s] = nm_cc01h[s];
      for (int j = 0; j < s; j++) pk_cc01h[s] = pk_cc01h[s] && !nm_cc01h[j];
    end
  end

  // The pick, captured every cycle (an interface lead: CG-5, waived "lead"),
  // and the relook's take: asked, and no lead names the bank.
  logic [SLOTS-1:0] pk_q_cc02h;
  logic             xg_q_cc02h, mg_q_cc02h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      pk_q_cc02h <= '0;
      xg_q_cc02h <= 1'b0;
      mg_q_cc02h <= 1'b0;
    end else begin
      pk_q_cc02h <= pk_cc01h;
      xg_q_cc02h <= xv_cc01h && !(|nm_cc01h);
      mg_q_cc02h <= mc_cc01h && !xv_cc01h && !(|nm_cc01h);
    end
  end

  // ---- D0: the RF read ------------------------------------------------------
  logic re_cc02h;
  assign re_cc02h = |pk_q_cc02h || xg_q_cc02h || mg_q_cc02h;
  logic [WR-1:0] ra_cc02h;
  always_comb begin
    ra_cc02h = (xs_cc02h & {WR{xg_q_cc02h}}) | (ms_cc02h & {WR{mg_q_cc02h}});
    for (int s = 0; s < SLOTS; s++)
      if (pk_q_cc02h[s]) ra_cc02h = ra_cc02h | lsi_cc02h[s*WS + NB +: WR];
  end

  // The read's slot (or the relook), a cycle on, for the PA select (written
  // every cycle: a 0 is no read).
  logic [SLOTS-1:0] pk_q_cc03h;
  logic             xg_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      pk_q_cc03h <= '0;
      xg_q_cc03h <= 1'b0;
    end else begin
      pk_q_cc03h <= pk_q_cc02h;
      xg_q_cc03h <= xg_q_cc02h;
    end
  end

  // The write's lead, flopped: the RFs' we (CG-5).
  logic [NRF-1:0] we_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) we_q_cc03h <= '0;
    else          we_q_cc03h <= twe_cc02h;
  end

  // The RMW's write a cycle after its read, when dcu_bctl confirms it,
  // flopped (the RFs' we, CG-5), with its set and way, one gate opened by
  // the read.
  logic           mwe_q_cc03h;
  logic [WR-1:0]  mwa_q_cc03h;
  logic [WAYS-1:0] mwd_q_cc03h;   // the way, one-hot (the merge's select)
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) mwe_q_cc03h <= 1'b0;
    else          mwe_q_cc03h <= mg_q_cc02h && mw_cc02h;
  end
  logic mr_en_cc02h;
  assign mr_en_cc02h = mg_q_cc02h;
  always_ff @(posedge dcu_core_clk) begin
    if (mr_en_cc02h) begin
      mwa_q_cc03h <= ms_cc02h;
      for (int w = 0; w < WAYS; w++) mwd_q_cc03h[w] <= mwy_cc02h == WWY'(w);
    end
  end
  // At W: the read word with the way's entry put in (the merge), else the
  // write port's words. One AND-OR whose selects come from flops alone, so
  // the read data (late: the macro's read mux and scan mux) passes one level
  // to the RF's wdata (NGD-8, TI-628).
  logic [NRF-1:0]    rwe_cc03h;
  logic [WR-1:0]     rwa_cc03h;
  logic [NRF*WW-1:0] rwd_cc03h;
  logic [NRF*WW-1:0] rd_cc03h;
  always_comb begin
    rwe_cc03h = we_q_cc03h | {NRF{mwe_q_cc03h}};
    rwa_cc03h = mwe_q_cc03h ? mwa_q_cc03h : twa_cc03h;
    for (int w = 0; w < WAYS; w++)
      rwd_cc03h[w*WE +: WE] =
          (rd_cc03h[w*WE +: WE]  & {WE{mwe_q_cc03h && !mwd_q_cc03h[w]}})
        | (me_cc03h              & {WE{mwe_q_cc03h &&  mwd_q_cc03h[w]}})
        | (twd_cc03h[w*WE +: WE] & {WE{!mwe_q_cc03h}});
  end

  // The RFs' clock (MACRO-4; TI-614/615): one array gate for both, open on
  // exactly the edges an RF uses, a read (re, D0) or a write (rwe, W+1 or a
  // twe write), all from this module's flops (CG-5). Its DCGE is 100%
  // against the two-macro floor, 71.4%. Its test_en (scan) is tied off here
  // until DCU's RTL has a top module to port it to (params/bist.json), as
  // the RFs' scan_en is left at its default.
  logic  acg_en_cc03h;
  assign acg_en_cc03h = re_cc02h || |rwe_cc03h;
  logic rf_clk;
  ccv_common_array_cg u_acg (
    .clk    (dcu_core_clk),
    .en     (acg_en_cc03h),
    .test_en(1'b0),
    .gclk   (rf_clk)
  );

  for (genvar r = 0; r < NRF; r++) begin : g_rf
    ccv_common_rf_1r1w #(.W(WW), .D(1 << WR)) u_rf (
      .clk   (rf_clk),
      .re    (re_cc02h),
      .raddr (ra_cc02h),
      .rdata (rd_cc03h[r*WW +: WW]),
      .we    (rwe_cc03h[r]),
      .waddr (rwa_cc03h),
      .wdata (rwd_cc03h[r*WW +: WW])
    );
  end

  // ---- D1: the compare ------------------------------------------------------
  logic v_cc03h;
  assign v_cc03h = |pk_q_cc03h || xg_q_cc03h;
  logic [WT-1:0] tg_cc03h;
  always_comb begin
    tg_cc03h = xl_cc03h[WS +: WT] & {WT{xg_q_cc03h}};
    for (int s = 0; s < SLOTS; s++)
      if (pk_q_cc03h[s]) tg_cc03h = tg_cc03h | pa_cc03h[s*WL + WS +: WT];
  end

  // The tag compare (eq) and the entry's valid (vl), side by side; a way
  // hits on both (wh). The read data is late (the macro's read mux and its
  // scan mux, launching at 14.8 NGD), so only the compare and the hit's
  // first OR, by half of the ways, sit before the flops; the hit's last OR
  // and the state and dirty select run after them, from the flopped one-hot
  // way and each way's flopped state and dirty (NGD-8, TI-628).
  logic [WAYS-1:0] eq_cc03h, vl_cc03h, dv_cc03h, wh_cc03h;
  always_comb begin
    for (int w = 0; w < WAYS; w++) begin
      eq_cc03h[w] = rd_cc03h[w*WE +: WT] == tg_cc03h;
      vl_cc03h[w] = rd_cc03h[w*WE + WT +: 2] != 2'b00;
      dv_cc03h[w] = rd_cc03h[w*WE + WT + 2] && vl_cc03h[w];
      wh_cc03h[w] = eq_cc03h[w] && vl_cc03h[w];
    end
  end

  // The result, under the read's flop a cycle on: one clock gate. The way
  // twice (* keep *): way_q only for the output, ws_q for the select, so
  // way_q's paths are the output's 0 (NGD-7).
  logic res_en_cc03h;
  assign res_en_cc03h = v_cc03h;
  logic [1:0]      hh_q_cc04h;     // the hit, by half of the ways
  (* keep *) logic [WAYS-1:0] way_q_cc04h;
  (* keep *) logic [WAYS-1:0] ws_q_cc04h;
  logic [WAYS-1:0]   dv_q_cc04h;     // each way's dirty, valid ways only
  logic [2*WAYS-1:0] sts_q_cc04h;     // each way's state
  always_ff @(posedge dcu_core_clk) begin
    if (res_en_cc03h) begin
      hh_q_cc04h  <= {|wh_cc03h[WAYS-1:WAYS/2], |wh_cc03h[WAYS/2-1:0]};
      way_q_cc04h <= wh_cc03h;
      ws_q_cc04h   <= wh_cc03h;
      dv_q_cc04h   <= dv_cc03h;
      for (int w = 0; w < WAYS; w++) sts_q_cc04h[2*w +: 2] <= rd_cc03h[w*WE + WT +: 2];
    end
  end
  always_comb begin
    st_cc04h = '0;
    for (int w = 0; w < WAYS; w++) st_cc04h = st_cc04h | (sts_q_cc04h[2*w +: 2] & {2{ws_q_cc04h[w]}});
  end
  assign hit_cc04h = |hh_q_cc04h;
  assign way_cc04h = way_q_cc04h;
  assign dty_cc04h = |(ws_q_cc04h & dv_q_cc04h);

  // A line is in one way of its set (the model's find(); slice 2's fills
  // keep it so).
  `CCV_ASSERT(btag_hit_onehot, !v_cc03h || $onehot0(wh_cc03h))
  `CCV_ASSERT(btag_pick_onehot, $onehot0(pk_q_cc02h))
  `CCV_ASSERT(btag_relook_free, !(xg_q_cc02h && |pk_q_cc02h))
  `CCV_ASSERT(btag_rmw_free, !(mg_q_cc02h && (|pk_q_cc02h || xg_q_cc02h)))
  // dcu_bctl grants a fill only when the port is free: a confirmed grant's
  // read was taken.
  `CCV_ASSERT(btag_rmw_taken, !(mw_cc02h && !mg_q_cc02h))
  // One engine: no RMW read in a granted RMW's write cycle (read before
  // write, MA rev 234), and the write port idle then.
  `CCV_ASSERT(btag_rmw_rbw, !(mwe_q_cc03h && mg_q_cc02h))
  `CCV_ASSERT(btag_rmw_one_writer, !(mwe_q_cc03h && |we_q_cc03h))

endmodule
`undef CCV_CLK
`undef CCV_RST
