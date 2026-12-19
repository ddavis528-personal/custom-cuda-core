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
// The prefetch bits (DI-231; MA rev 557, option (c)): a 64x8 RF beside
// the tag RFs, a bit a way, set when a prefetch's fill writes the way (mpf
// with me) and read in lockstep with every tag read, the fill's RMW
// included. Rows are written whole, so each write path carries the set's
// bits as of then: the D0 read misses the writes of its own and the next
// cycle, and the fill's read its W's, so both bypass the last writes (two
// held rows) and the pending clear. At a lookup's D2 the hit way's bit is
// pf; a demand's lookup there (pu, dcu_bctl's flop) clears it if it hit.
// One clear pends a bank: it writes in the next cycle neither a fill nor
// the write port writes, a fill to its set merges it (the fill's row
// carries it; one to its way drops it), and while it pends (kb) a second
// clear is lost: that line keeps its bit though a demand used it (DI-232
// (3), MA rev 559: the DCU model drops the same clears, Core::pfClrEdge,
// bin dcu_pf_clr_lost; CCV_DCU_PF_CLR_DROP=0 never drops). A fill's victim that was
// valid, a prefetch's and another line is eu, a cycle after the write
// (the victim's tag against the fill's, XORed and flopped at W).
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
  input  logic [NB-1:0]          bank_cr00h,    // the strap: this bank, tied in the parent (MA 645, IN-136)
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
  input  logic                   mpf_cc03h,      // the fill's line is a prefetch's (DI-231)
  // The write port: twe a cycle ahead of the set and the words (slice 2).
  input  logic [NRF-1:0]         twe_cc02h,
  input  logic [WR-1:0]          twa_cc03h,
  input  logic [NRF*WW-1:0]      twd_cc03h,
  // D2: the lookup's tag result.
  output logic                   hit_cc04h,
  output logic [WAYS-1:0]        way_cc04h,      // one-hot, 0 on a miss
  output logic [1:0]             st_cc04h,       // the hit way's state
  output logic                   dty_cc04h,      // the hit way's dirty
  // The prefetch bits (DI-231, MA rev 557): the hit way's bit at D2; whether
  // the lookup at D2 is a demand's (dcu_bctl's flop: its hit clears the
  // bit); the hold (a clear pends and cannot write this cycle: a second
  // clear is lost); a fill evicting a prefetched line no demand used, a
  // cycle after the fill's tag write.
  output logic                   pf_cc04h,
  input  logic                   pu_cc04h,
  output logic                   kb_cc04h,
  output logic                   eu_cc04h,
  // The fill's victim (DI-256 (4), MA rev 591): the way's old entry from
  // the RMW's read word at W+1, flopped: at W+2 a pulse (vtv), the victim's
  // line ({tag, set, bank}) and whether it was valid, for dcu_wb's
  // writeback (a dirty victim's line, read by dcu_bctl's EvictR before W).
  output logic                   vtv_cc04h,
  output logic                   vtl_cc04h,
  output logic [WL-1:0]          vtp_cc04h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // The bank strap (MA 645 (c), IN-136): captured while reset is held, so
  // every compare reads this module's own flops, never the input.
  logic bk_en_cr01h;
  assign bk_en_cr01h = rst_r01h;
  logic [NB-1:0] bk_q_cr02h;
  always_ff @(posedge dcu_core_clk) begin
    if (bk_en_cr01h) bk_q_cr02h <= bank_cr00h;
  end
  (* keep *) logic [NB-1:0] bko_q_cr02h;   // the output's copy
  always_ff @(posedge dcu_core_clk) begin
    if (bk_en_cr01h) bko_q_cr02h <= bank_cr00h;
  end

  // ---- H+1: the lowest slot whose lead names this bank --------------------
  logic [SLOTS-1:0] nm_cc01h, pk_cc01h;
  always_comb begin
    for (int s = 0; s < SLOTS; s++)
      nm_cc01h[s] = rv_cc01h[s] && lsb_cc01h[s*NB +: NB] == bk_q_cr02h;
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
  // twe write; the prefetch bits' a cycle later, lw1), all from this
  // module's flops (CG-5). Its DCGE is 100%
  // against the two-macro floor, 71.4%. Its test_en (scan) is tied off here
  // until DCU's RTL has a top module to port it to (params/bist.json), as
  // the RFs' scan_en is left at its default.
  logic  l1v_q_cc04h;              // the prefetch bits' write (below)
  logic  acg_en_cc04h;
  assign acg_en_cc04h = re_cc02h || |rwe_cc03h || l1v_q_cc04h;
  logic rf_clk;
  ccv_common_array_cg u_acg (
    .clk    (dcu_core_clk),
    .en     (acg_en_cc04h),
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
    tg_cc03h = (xl_cc03h[WS +: WT] & {WT{xg_q_cc03h}})
             | (me_cc03h[WT-1:0]  & {WT{mwe_q_cc03h}});   // a fill's, for eu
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
  logic [WAYS*WT-1:0] xd_cc03h;    // each way's tag ^ the compare's (the victim's, below)
  always_comb begin
    for (int w = 0; w < WAYS; w++) begin
      xd_cc03h[w*WT +: WT] = rd_cc03h[w*WE +: WT] ^ tg_cc03h;
      eq_cc03h[w] = xd_cc03h[w*WT +: WT] == '0;
      vl_cc03h[w] = rd_cc03h[w*WE + WT +: 2] != 2'b00;
      dv_cc03h[w] = rd_cc03h[w*WE + WT + 2] && vl_cc03h[w];
      wh_cc03h[w] = eq_cc03h[w] && vl_cc03h[w];
    end
  end

  // The result, under the read's flop a cycle on: one clock gate. The way
  // three times (* keep *): way_q only for the output, ws_q for the state
  // and dirty select, wp_q for the prefetch bit's, so way_q's paths are the
  // output's 0 and each select's its own (NGD-7).
  logic res_en_cc03h;
  assign res_en_cc03h = v_cc03h;
  logic [1:0]      hh_q_cc04h;     // the hit, by half of the ways
  (* keep *) logic [WAYS-1:0] way_q_cc04h;
  (* keep *) logic [WAYS-1:0] ws_q_cc04h;
  (* keep *) logic [WAYS-1:0] wp_q_cc04h;   // the prefetch bit's select (below)
  logic [WAYS-1:0]   dv_q_cc04h;     // each way's dirty, valid ways only
  logic [2*WAYS-1:0] sts_q_cc04h;     // each way's state
  always_ff @(posedge dcu_core_clk) begin
    if (res_en_cc03h) begin
      hh_q_cc04h  <= {|wh_cc03h[WAYS-1:WAYS/2], |wh_cc03h[WAYS/2-1:0]};
      way_q_cc04h <= wh_cc03h;
      ws_q_cc04h   <= wh_cc03h;
      wp_q_cc04h   <= wh_cc03h;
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

  // ---- The prefetch bits (DI-231; MA rev 557, option (c)) --------------------
  // A 64 x 8 RF beside the tag RFs, a set's word one bit a way, read at the
  // tag RFs' read address on their read enable and clock (the fill's RMW
  // read too), written a whole word at a time a cycle after the write is
  // decided, from the last write's flops (lw1), so the write data is flops
  // alone and the read word reaches only flops (NGD-8). A D0 read misses
  // the writes decided in the cycle before, its own and the next (the
  // macro returns the old word on a same-edge write): the older two, kept
  // in lw1 and lw2 at D1, correct the read word into one flop there, and
  // the newest, the write at D1, is lw1 at D2; a fill's read (at W) misses
  // those of W-1 and W (lw2 and lw1 at W+1). One clear a bank pends (pc):
  // written in the first cycle neither a fill nor the write port writes,
  // merged into a fill to its set (whose way's bit the fill sets, so a fill
  // to its way drops it), and read by every bypass as the newest word of
  // its set. The write port (the bench's preload) writes a zero word.
  logic [WAYS-1:0] prd_cc03h;       // the read word, a cycle after D0
  logic            pwe_cc04h;
  logic [WR-1:0]   pwa_cc04h;
  logic [WAYS-1:0] pwd_cc04h;

  // The pending clear: its valid (declared above), set and the set's whole
  // new word.
  logic [WR-1:0]   pcs_q_cc04h;
  (* keep *) logic [WAYS-1:0] pcr_q_cc04h;
  // The D2 word's registers drive pf and reach the clear's flops past the
  // output's 12 NGD, so each is copied (* keep *), the copy (o) for pf
  // alone (NGD-7).
  (* keep *) logic [WAYS-1:0] pcro_q_cc04h, l1ro_q_cc04h;
  // The last two writes (lw1 the newer): valid, set, word.
  logic            pcv_q_cc04h;     // a clear pends
  logic            l2v_q_cc04h;
  logic            v_q_cc04h;       // a lookup at D2
  logic [WR-1:0]   rs_q_cc04h;      // its set
  logic [WR-1:0]   l1s_q_cc04h, l2s_q_cc04h;
  (* keep *) logic [WAYS-1:0] l1r_q_cc04h;
  logic [WAYS-1:0] l2r_q_cc04h;

  // At W+1: the fill's word, the read word made current (the pending
  // clear's word, else the newer of the two writes the read missed, by
  // set) with the fill's way set to the fill's bit (mpf), into lw1.
  logic fpc_cc04h, fl1_cc04h, fl2_cc04h, frd_cc04h;
  assign fpc_cc04h = pcv_q_cc04h && pcs_q_cc04h == mwa_q_cc03h;
  assign fl1_cc04h = !fpc_cc04h && l1v_q_cc04h && l1s_q_cc04h == mwa_q_cc03h;
  assign fl2_cc04h = !fpc_cc04h && !fl1_cc04h && l2v_q_cc04h && l2s_q_cc04h == mwa_q_cc03h;
  assign frd_cc04h = !fpc_cc04h && !fl1_cc04h && !fl2_cc04h;
  // The write: the fill's, else the write port's (a zero word), else the
  // pending clear's.
  logic tw_cc03h, pw_cc04h;
  assign tw_cc03h  = |we_q_cc03h;
  assign pw_cc04h  = pcv_q_cc04h && !mwe_q_cc03h && !tw_cc03h;
  assign pwe_cc04h = mwe_q_cc03h || tw_cc03h || pcv_q_cc04h;
  // The write port's set (late, an input) passes one mux, as into the tag
  // RFs' waddr (NGD-8); the fill and the write port never write together
  // (asserted: btag_rmw_one_writer).
  assign pwa_cc04h = tw_cc03h ? twa_cc03h
                              : (mwa_q_cc03h & {WR{mwe_q_cc03h}}) | (pcs_q_cc04h & {WR{pw_cc04h}});
  // The write's word (into lw1, whose flops write the RF next cycle).
  always_comb begin
    for (int w = 0; w < WAYS; w++)
      pwd_cc04h[w] = (mwe_q_cc03h && !mwd_q_cc03h[w]
                      && ((prd_cc03h[w] && frd_cc04h) || (l1r_q_cc04h[w] && fl1_cc04h)
                          || (l2r_q_cc04h[w] && fl2_cc04h) || (pcr_q_cc04h[w] && fpc_cc04h)))
                  || (mpf_cc03h && mwe_q_cc03h && mwd_q_cc03h[w])
                  || (pcr_q_cc04h[w] && pw_cc04h);
  end

  ccv_common_rf_1r1w #(.W(WAYS), .D(1 << WR)) u_prf (
    .clk   (rf_clk),
    .re    (re_cc02h),
    .raddr (ra_cc02h),
    .rdata (prd_cc03h),
    .we    (l1v_q_cc04h),
    .waddr (l1s_q_cc04h),
    .wdata (l1r_q_cc04h)
  );

  // Evicted unused (the model's onEvictUnused): at W the hit's compare,
  // against the fill's tag (a fill's RMW read takes the read port alone,
  // so the compare is free then, tg_cc03h above), at the fill's way, so
  // the tag RFs' read data keeps two loads (the compare and the merge,
  // NGD-8); the victim's valid and bit, flopped; at W+1 eu is a difference
  // under that valid and bit. One gate, open on a fill and the cycle after
  // (so eu is a pulse).
  logic [WAYS-1:0] exw_cc03h;
  assign exw_cc03h = mwd_q_cc03h & ~eq_cc03h;
  logic evp_cc04h;
  // The victim's bit, from the fill set's current word (the pending clear's,
  // else the newer missed write's, else the read word), each source reduced
  // at the victim way before the select. The fill's way (mwd) is one-hot,
  // so the victim's valid is reduced once (evv) and ANDed after: each way's
  // valid, late off the tag RFs, keeps the hit's few loads (NGD-8).
  logic evv_cc03h, evr_cc03h, evl_cc04h, ev2_cc04h, evc_cc04h;
  assign evv_cc03h = |(mwd_q_cc03h & vl_cc03h);
  assign evr_cc03h = |(mwd_q_cc03h & prd_cc03h);
  assign evl_cc04h = |(mwd_q_cc03h & l1r_q_cc04h);
  assign ev2_cc04h = |(mwd_q_cc03h & l2r_q_cc04h);
  assign evc_cc04h = |(mwd_q_cc03h & pcr_q_cc04h);
  assign evp_cc04h = mwe_q_cc03h && evv_cc03h &&
                     ((evr_cc03h && frd_cc04h) || (evl_cc04h && fl1_cc04h)
                      || (ev2_cc04h && fl2_cc04h) || (evc_cc04h && fpc_cc04h));
  logic           evp_q_cc04h;
  logic [WAYS-1:0] exw_q_cc04h;
  logic            vtv_q_cc04h;     // the victim's pulse (DI-256 (4), below)
  // (Flopped under the write history's gate, below: a fill opens it, and
  // the cycle after, which drops evp.)
  assign eu_cc04h = evp_q_cc04h && |exw_q_cc04h;

  // The pending clear's next valid and set (below), and the hold's next
  // value: a clear pends next cycle and does not leave then (the fill
  // granted now writes another set, or the write port writes).
  logic            pfi_cc04h;       // pf, for this module's own logic (below)
  logic            cap_cc04h, pfree_cc04h, pd_en_cc04h;
  logic            pcvn_cc04h;
  logic            kbn_cc04h, kb_q_cc04h;
  assign pcvn_cc04h = cap_cc04h || (pcv_q_cc04h && !pfree_cc04h);
  // (Compared against each source, so the set's flops keep their enable.)
  assign kbn_cc04h  = pcvn_cc04h && ((mg_q_cc02h && mw_cc02h)
                                     ? (pd_en_cc04h ? ms_cc02h != rs_q_cc04h : ms_cc02h != pcs_q_cc04h)
                                     : |twe_cc02h);

  // The write history, the pending clear's valid, the hold and the evicted
  // unused flops: one gate, open on a write, the cycle after and a
  // lookup's D2 whose hit bit is set (a clear's capture needs it). A clear
  // pending writes (pwe), so the hold, 0 with no clear, is never stale.
  logic hs_en_cc04h;
  assign hs_en_cc04h = pwe_cc04h || l1v_q_cc04h || (v_q_cc04h && pfi_cc04h);
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      l1v_q_cc04h <= 1'b0;
      pcv_q_cc04h <= 1'b0;
      kb_q_cc04h  <= 1'b0;
      evp_q_cc04h <= 1'b0;
      vtv_q_cc04h <= 1'b0;
    end else if (hs_en_cc04h) begin
      evp_q_cc04h <= evp_cc04h;
      vtv_q_cc04h <= mwe_q_cc03h;
      l1v_q_cc04h <= pwe_cc04h;
      pcv_q_cc04h <= pcvn_cc04h;
      kb_q_cc04h  <= kbn_cc04h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (hs_en_cc04h) begin
      exw_q_cc04h <= exw_cc03h;
      l1s_q_cc04h <= pwa_cc04h;
      l1r_q_cc04h <= pwd_cc04h;
      l1ro_q_cc04h <= pwd_cc04h;
    end
  end
  // The victim's entry (DI-256 (4)): the fill's way of the RMW's read word,
  // under the write's own flop (a fill's W+1). The read word is late (the
  // macro's read mux), so its way is chosen by mwd, a flop, in one AND-OR
  // into flops alone (NGD-8). The pulse, vtv_q, sits in the gate above
  // (open on the write and the cycle after, as evp's). Its valid is evv's
  // (the victim's valid, reduced once). Its tag takes no load of the read
  // bits: their compare to the hit flops has no slack (NGD-8), and a fifth
  // load would cost a fanout stage. It reads the compare's own differences
  // instead (xd, above): mwd is one-hot, so the AND-OR is the victim's tag
  // XOR the compare's tag, and that tag, flopped beside it, is XORed back
  // after the flops.
  logic           vtl_q_cc04h;
  logic [WT-1:0]  vtx_q_cc04h;     // the victim's tag ^ vtg_q
  logic [WT-1:0]  vtg_q_cc04h;     // the compare's tag
  logic [WR-1:0]  vts_q_cc04h;
  logic [WT-1:0]  vte_cc03h;
  always_comb begin
    vte_cc03h = '0;
    for (int w = 0; w < WAYS; w++) vte_cc03h = vte_cc03h | (xd_cc03h[w*WT +: WT] & {WT{mwd_q_cc03h[w]}});
  end
  logic vt_en_cc03h;
  assign vt_en_cc03h = mwe_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (vt_en_cc03h) begin
      vtx_q_cc04h <= vte_cc03h;
      vtg_q_cc04h <= tg_cc03h;
      vtl_q_cc04h <= evv_cc03h;
      vts_q_cc04h <= mwa_q_cc03h;
    end
  end
  assign vtv_cc04h = vtv_q_cc04h;
  assign vtl_cc04h = vtl_q_cc04h;
  assign vtp_cc04h = {vtx_q_cc04h ^ vtg_q_cc04h, vts_q_cc04h, bko_q_cr02h};

  logic l2_en_cc04h;
  assign l2_en_cc04h = l1v_q_cc04h || l2v_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h)         l2v_q_cc04h <= 1'b0;
    else if (l2_en_cc04h) l2v_q_cc04h <= l1v_q_cc04h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (l2_en_cc04h) begin
      l2s_q_cc04h <= l1s_q_cc04h;
      l2r_q_cc04h <= l1r_q_cc04h;
    end
  end

  // D1: the lookup's set (the RF address), from the line PA's select, the
  // read word made current by the last two writes, and which word is its
  // set's newest at D2 (the pending clear's, the write now's, else that
  // one), so D2's select is flops alone; flopped for D2 under one gate
  // with the lookup's valid.
  logic [WR-1:0] rs_cc03h;
  always_comb begin
    rs_cc03h = xl_cc03h[NB +: WR] & {WR{xg_q_cc03h}};
    for (int s = 0; s < SLOTS; s++)
      if (pk_q_cc03h[s]) rs_cc03h = rs_cc03h | pa_cc03h[s*WL + NB +: WR];
  end
  // The newest word of the set at D2: a clear captured now on it (mcp), the
  // write now (ml1, by each writer's set, so the write port's late set skips
  // pwa's mux), the held clear's (mpq: held, so its word stays; a write now
  // to its set frees it and is newer), else the older word, chosen here
  // (lw1's, lw2's, else the read word) into one flop.
  logic mcp_cc03h, mpq_cc03h, ml1_cc03h;
  assign mcp_cc03h = cap_cc04h && rs_q_cc04h == rs_cc03h;
  assign mpq_cc03h = kb_q_cc04h && pcs_q_cc04h == rs_cc03h;
  assign ml1_cc03h = (tw_cc03h && twa_cc03h == rs_cc03h) || (mwe_q_cc03h && mwa_q_cc03h == rs_cc03h)
                  || (pw_cc04h && pcs_q_cc04h == rs_cc03h);
  // (lw1's and lw2's set compares inline: read only by ow_q)
  logic [WAYS-1:0] ow_cc03h;
  assign ow_cc03h = (l1v_q_cc04h && l1s_q_cc04h == rs_cc03h) ? l1r_q_cc04h
                  : (l2v_q_cc04h && l2s_q_cc04h == rs_cc03h) ? l2r_q_cc04h : prd_cc03h;
  logic dg_en_cc03h;
  assign dg_en_cc03h = v_cc03h || v_q_cc04h;
  (* keep *) logic [WAYS-1:0] ow_q_cc04h, owo_q_cc04h;
  (* keep *) logic            spc_q_cc04h, sl1_q_cc04h, sow_q_cc04h;
  (* keep *) logic            spco_q_cc04h, sl1o_q_cc04h, sowo_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h)         v_q_cc04h <= 1'b0;
    else if (dg_en_cc03h) v_q_cc04h <= v_cc03h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (dg_en_cc03h) begin
      rs_q_cc04h  <= rs_cc03h;
      ow_q_cc04h  <= ow_cc03h;
      owo_q_cc04h <= ow_cc03h;
      spc_q_cc04h <= mcp_cc03h || (mpq_cc03h && !ml1_cc03h);
      sl1_q_cc04h <= !mcp_cc03h && ml1_cc03h;
      sow_q_cc04h <= !mcp_cc03h && !ml1_cc03h && !mpq_cc03h;
      spco_q_cc04h <= mcp_cc03h || (mpq_cc03h && !ml1_cc03h);
      sl1o_q_cc04h <= !mcp_cc03h && ml1_cc03h;
      sowo_q_cc04h <= !mcp_cc03h && !ml1_cc03h && !mpq_cc03h;
    end
  end

  // D2: the lookup set's word made current, by D1's one-hot select. The hit
  // way's bit is pf (by the hit's third kept copy, wp_q). A fill writing
  // the lookup's way this cycle makes the lookup tag-stale (dcu_bctl
  // relooks it), so its bit is left out of pf (the fill's inputs would run
  // straight to the output); the word the pending clear keeps takes it.
  logic [WAYS-1:0] db_cc04h;
  assign db_cc04h = (pcr_q_cc04h & {WAYS{spc_q_cc04h}})
                  | (l1r_q_cc04h & {WAYS{sl1_q_cc04h}})
                  | (ow_q_cc04h  & {WAYS{sow_q_cc04h}});
  // pf, from the copies; pfi, the same bit from the originals, for the
  // clear's logic.
  logic [WAYS-1:0] dbo_cc04h;
  assign dbo_cc04h = (pcro_q_cc04h & {WAYS{spco_q_cc04h}})
                   | (l1ro_q_cc04h & {WAYS{sl1o_q_cc04h}})
                   | (owo_q_cc04h  & {WAYS{sowo_q_cc04h}});
  assign pf_cc04h = |(dbo_cc04h & wp_q_cc04h);
  assign pfi_cc04h = |(db_cc04h & wp_q_cc04h);

  // The hold, from its flop.
  assign kb_cc04h = kb_q_cc04h;

  // The pending clear. Captured on a demand hit dcu_bctl takes (pu) whose
  // bit is set, unless a fill writes that way this cycle (the fill wins);
  // its word is the set's current one (with this cycle's fill or write-port
  // word in it) less the hit way's bit. Freed when written, when a fill to
  // its set merges it, or when the write port zeroes its set.
  logic dfm_cc04h, dtw_cc04h;
  assign dfm_cc04h   = mwe_q_cc03h && mwa_q_cc03h == rs_q_cc04h;
  assign dtw_cc04h   = tw_cc03h && twa_cc03h == rs_q_cc04h;
  assign cap_cc04h   = v_q_cc04h && pu_cc04h && pfi_cc04h && !kb_q_cc04h
                    && !(dfm_cc04h && |(mwd_q_cc03h & wp_q_cc04h));
  assign pfree_cc04h = pw_cc04h || (mwe_q_cc03h && mwa_q_cc03h == pcs_q_cc04h)
                    || (tw_cc03h && twa_cc03h == pcs_q_cc04h);
  logic [WAYS-1:0] dcr_cc04h;       // the set's word now, less the hit way
  always_comb begin
    for (int w = 0; w < WAYS; w++)
      dcr_cc04h[w] = !wp_q_cc04h[w] && !dtw_cc04h
                  && (dfm_cc04h && mwd_q_cc03h[w] ? mpf_cc03h : db_cc04h[w]);
  end
  // The clear's set and word, written on a lookup's D2 whose hit bit is set
  // when no clear is held (every capture; a clear held keeps them, one not
  // held leaves this cycle, so a write without a capture is never read).
  assign pd_en_cc04h = v_q_cc04h && pfi_cc04h && !kb_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (pd_en_cc04h) begin
      pcs_q_cc04h <= rs_q_cc04h;
      pcr_q_cc04h <= dcr_cc04h;
      pcro_q_cc04h <= dcr_cc04h;
    end
  end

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
  // dcu_bctl takes a hit (pu) only on a lookup's hit, and never one whose
  // bit is set while a clear is held (MA rev 557: that hit waits a cycle).
  `CCV_ASSERT(btag_use_lookup, !(pu_cc04h && !v_q_cc04h))

endmodule
`undef CCV_CLK
`undef CCV_RST
