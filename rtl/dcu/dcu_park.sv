//===-- dcu_park.sv - DCU response park, one bank (MA-67, DI-142, DI-143) -===//
//
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab, rev 209: "Response slots and late answers (MA-67)",
//       "Where the park, pin and level sit (DI-142, MA rev 451)", "A CE's
//       second answer", and the module partition's dcu_park row).
//
// One instance per L1 bank. A bank read's answer that finds no response slot
// at D3 (dcu_rarb's flopped lost bit for the bank, seen at D4) never holds
// its bank: it is parked here as a descriptor taken from dcu_bctl's
// pipeline carry at D4. A read whose CE needs its second answer (DI-134)
// takes an entry too, written at D5 when the CE is classified, with the ce
// bit. Both are written at D5, from the carry's copy. Each read holds at most
// one entry: a read both late and CE'd takes its lost entry only, and its
// first re-read finds the CE again.
//
// The descriptor (DI-143, MA rev 452), 23 bits: req_id, set in the bank,
// way, hit, ownership_granted, mlc_miss, ce and a saturating 4-bit age from
// the bank read. lead_req_id is rebuilt from req_id and the re-read takes a
// slot dcu_rarb promised it, so neither is held.
//
// The re-read. The oldest valid entry not in flight (by age, ties to the
// lowest entry) is picked and frozen: want and the request's payload are
// this module's flops and do not change while it wants, so a go cannot meet
// a changed payload (ages saturate and can tie). dcu_rarb gives a go, with
// its promised slot, to a bank whose park wants and whose dcu_bctl is free
// (DI-144); the go flop reaches dcu_bctl, as its requester, and here in the
// same cycle. The go is a lead: want's next value drops the entry it named
// (its data path, so a second go two cycles on finds the next entry), and
// the go's flop, the cycle after (the re-read's access, D1), marks the
// entry in flight and loads the next pick, so no enable here reads an
// input (CG-5). At its D5 the entry is freed, or, if it was not yet a CE's
// and the re-read found a CE, kept with the ce bit for the corrected second
// answer, its age from the re-read.
//
// The cap: the count of valid entries, CE entries included, flopped to
// dcu_bctl, which issues no read while k are valid. k + i entries never
// overflow (i counts reads issued before the last cycle a read can take an
// entry, its CE's D5; MA rev 452); the assertion holds it.
//
// The pins: dcu_bctl presents the set of the bank's fill victim pick, and
// the set and way of its store write and probe invalidate, a cycle ahead;
// each is compared with every valid entry and with the one being written in
// the same cycle (so no check misses an entry being written), and the
// answer is flopped: a way mask for the victim pick, a pinned bit for each
// of the others.
//
// The old bit: any valid entry not in flight with age >= CCV_DCU_PARK_W,
// flopped, to dcu_rarb's slot-guarantee level.
//
// Stage tags: the entries, their ages, the pick, the request, the re-read
// pipeline and the outputs are one stage, 08, the park's state (CCV-L23's
// own-stage state). The carry's valid is a lead at D3 (05), its payload and
// the lost bit at D4 (06) and its copy at D5 07; the D5 CE, the go and the
// checks arrive at 07, and each is data here: every enable is this
// module's own flops (CG-5). Clock gates: the entries' state, the cap
// count, the old bit and the pins are one gate, on while any entry is valid,
// one is being written or an output must clear; each descriptor's own; the
// request's; the re-read pipeline's.
//
// Controls (builds): CCV_CTL_PARK_PIN_BYPASS (an entry written in the cycle
// of a matching check is not compared: DI-142 (5) park-pin-bypass) and
// CCV_CTL_PARK_CAP_IGNORES_CE (CE entries left out of the cap count:
// park-cap-ignores-ce). test/dcu/park_tb.cpp holds this module to a value
// model of the DCU model's park (sim/dcu/dcu_core.cpp: parkReread,
// parkCapped, parkPinned) at the bank's level.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_park #(
  parameter  int WI    = ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU,          // req_id, 6
  parameter  int WR    = ccv_prov_pkg::CCV_W_DCU_SET - $clog2(ccv_params_pkg::CCV_DCU_BANKS),   // set in the bank, 6
  parameter  int WAYS  = ccv_prov_pkg::CCV_DCU_WAYS,                 // 8
  parameter  int NE    = ccv_prov_pkg::CCV_DCU_PARK_BANK + ccv_prov_pkg::CCV_DCU_PARK_INFLIGHT,   // k + i
  parameter  int PW    = ccv_prov_pkg::CCV_DCU_PARK_W,             // the level's age, 8
  localparam int WWY   = WAYS > 1 ? $clog2(WAYS) : 1,                // 3
  localparam int WE    = NE > 1 ? $clog2(NE) : 1,                    // entry index
  localparam int WN    = $clog2(NE + 1),                             // entry count
  localparam int WAG   = 4,                                          // age, saturating
  localparam int AGMAX = (1 << WAG) - 1,
  localparam int WD    = WI + WR + WWY + 3,                          // descriptor but ce and age
  localparam int RL    = 5                                           // D1 + RL - 1 is the re-read's D5
) (
  input  logic                 dcu_core_clk,
  input  logic                 rst_n,
  // dcu_bctl's pipeline carry: a read's answer, its valid a lead at D3,
  // its descriptor at D4.
  input  logic                 cv_cc05h,
  input  logic [WI-1:0]        crid_cc06h,
  input  logic [WR-1:0]        cset_cc06h,
  input  logic [WWY-1:0]       cway_cc06h,
  input  logic                 chit_cc06h,
  input  logic                 cown_cc06h,
  input  logic                 cmiss_cc06h,
  // dcu_rarb: the D4 answer found no slot at D3 (flopped there).
  input  logic                 lost_cc06h,
  // dcu_bdat at D5: the bank's read a cycle on from the carry needs a CE's
  // second answer (a load's CE).
  input  logic                 ce_cc07h,
  // dcu_rarb: the go, a slot promised to this bank's oldest entry; dcu_bctl
  // takes the request this cycle and reads it the next.
  input  logic                 go_cc07h,
  // dcu_bctl's checks, a cycle ahead: the fill victim pick's set; the store
  // write's and the probe invalidate's set and way.
  input  logic                 vck_cc07h,
  input  logic [WR-1:0]        vset_cc07h,
  input  logic                 sck_cc07h,
  input  logic [WR-1:0]        sset_cc07h,
  input  logic [WWY-1:0]       sway_cc07h,
  input  logic                 pck_cc07h,
  input  logic [WR-1:0]        pset_cc07h,
  input  logic [WWY-1:0]       pway_cc07h,
  // The re-read's request: want (to dcu_rarb) and its payload (to dcu_bctl),
  // held while it wants.
  output logic                 want_cc08h,
  output logic [WI-1:0]        qrid_cc08h,
  output logic [WR-1:0]        qset_cc08h,
  output logic [WWY-1:0]       qway_cc08h,
  output logic                 qhit_cc08h,
  output logic                 qown_cc08h,
  output logic                 qmiss_cc08h,
  output logic                 qce_cc08h,
  // The cap count (dcu_bctl), the old bit (dcu_rarb), the pins (dcu_bctl).
  output logic [WN-1:0]        cnt_cc08h,
  output logic                 old_cc08h,
  output logic [WAYS-1:0]      vpin_cc08h,
  output logic                 spin_cc08h,
  output logic                 ppin_cc08h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  wire rst_r01h = !rst_cr01h_n;

  // ---- The state (stage 08) ------------------------------------------------
  logic [NE-1:0]           ev_q_cc08h;          // valid
  logic [NE-1:0]           ein_q_cc08h;         // its re-read in flight
  logic [NE-1:0]           ece_q_cc08h;         // a CE's second answer
  logic [WD-1:0]           eds_q_cc08h [NE];    // {rid, set, way, hit, own, miss}
  logic [WAG-1:0]          eag_q_cc08h [NE];    // age from the bank read
  (* keep *) logic         wv_q_cc08h;          // want, for the pick inside
  (* keep *) logic         wvo_q_cc08h;         // want, for the port
  logic [WE-1:0]           wsel_q_cc08h;        // the entry it wants for
  logic [WD-1:0]           qds_q_cc08h;
  logic                    qce_q_cc08h;
  logic                    goq_q_cc08h;         // the go, a cycle on: the re-read's D1
  logic [RL-1:1]           rpv_q_cc08h;         // the re-read pipeline: D1 + n
  logic [WE-1:0]           rpi_q_cc08h [1:RL-1];
  logic [WN-1:0]           cnt_q_cc08h;
  logic                    old_q_cc08h;
  logic [WAYS-1:0]         vpin_q_cc08h;
  logic                    spin_q_cc08h, ppin_q_cc08h;

  // ---- The carry held to D5 (stage 07), for a CE's entry -----------------
  // A read's descriptor is kept a cycle, under its valid, and whether it
  // parked at D4 goes with it (whether it is a re-read, the pipeline says).
  logic           cv_q_cc06h;
  logic           d5v_q_cc07h, d5l_q_cc07h;
  logic [WD-1:0]  d5ds_q_cc07h;
  wire  [WD-1:0]  cds_cc06h = {crid_cc06h, cset_cc06h, cway_cc06h, chit_cc06h, cown_cc06h, cmiss_cc06h};
  // The re-read reaching D4 now: its D1 was RL - 2 cycles ago.
  wire            rr4_cc08h = rpv_q_cc08h[RL-2];
  // The lead, the D5 valid and the go's flop: written every cycle, within
  // the module's allowance with rst_cr01h_n and want's two flops.
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      cv_q_cc06h  <= 1'b0;
      d5v_q_cc07h <= 1'b0;
      goq_q_cc08h <= 1'b0;
    end else begin
      cv_q_cc06h  <= cv_cc05h;
      d5v_q_cc07h <= cv_q_cc06h;
      goq_q_cc08h <= go_cc07h;
    end
  end
  wire d5_en_cc06h = cv_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (d5_en_cc06h) begin
      d5l_q_cc07h  <= lost_cc06h;
      d5ds_q_cc07h <= cds_cc06h;
    end
  end

  // ---- This cycle's events (stage 08: they read the state) ----------------
  // A re-read's D5: the entry it read for.
  wire           rr5_cc08h  = rpv_q_cc08h[RL-1];
  wire [WE-1:0]  rri5_cc08h = rpi_q_cc08h[RL-1];
  // Kept for its CE's second answer, else freed.
  wire           keep_cc08h = rr5_cc08h && ce_cc07h && !ece_q_cc08h[rri5_cc08h];
  // A new entry, written from the carry's copy at D5 (the state is fed only
  // from stage 07): a lost answer (dcu_rarb's bit at its D4; never a
  // re-read's, whose slot is promised), or a CE at D5 of a read that neither
  // parked nor was a re-read. A lost read's CE is left to its first re-read.
  wire           a4_cc08h   = d5v_q_cc07h && d5l_q_cc07h;
  wire           a5_cc08h   = d5v_q_cc07h && !d5l_q_cc07h && !rr5_cc08h && ce_cc07h;
  wire           alc_cc08h  = a4_cc08h || a5_cc08h;
  wire [WD-1:0]  ads_cc08h  = d5ds_q_cc07h;
  // The lowest free entry takes it.
  logic [WE-1:0] aidx_cc08h;
  logic          afree_cc08h;
  always_comb begin
    aidx_cc08h  = '0;
    afree_cc08h = 1'b0;
    for (int e = NE - 1; e >= 0; e = e - 1)
      if (!ev_q_cc08h[e]) begin
        aidx_cc08h  = WE'(e);
        afree_cc08h = 1'b1;
      end
  end
  // The go's flop: the entry wanted goes in flight (its D1).
  wire           take_cc08h = goq_q_cc08h;

  // ---- The entries ---------------------------------------------------------
  // Valid, in flight, ce and the ages, next values; written under st_en, the
  // state's one gate (below), with the count, the old bit and the pins. Each
  // is set-and-clear logic, never a select of its own value, so the whole
  // state keeps the one enable (a select of a flop's own value is an enable
  // of its own to synthesis, and per-entry groups fall under 8 flops).
  logic [NE-1:0]  alv_cc08h, rrv_cc08h, tkv_cc08h;
  logic [NE-1:0]  ev_nx_cc08h, ein_nx_cc08h, ece_nx_cc08h;
  logic [WAG-1:0] eag_nx_cc08h [NE];
  always_comb begin
    for (int e = 0; e < NE; e++) begin
      alv_cc08h[e] = alc_cc08h && afree_cc08h && aidx_cc08h == WE'(e);
      rrv_cc08h[e] = rr5_cc08h && rri5_cc08h == WE'(e);
      tkv_cc08h[e] = take_cc08h && wsel_q_cc08h == WE'(e);
    end
    ev_nx_cc08h  = (ev_q_cc08h & ~(rrv_cc08h & {NE{!keep_cc08h}})) | alv_cc08h;
    ein_nx_cc08h = (ein_q_cc08h & ~(alv_cc08h | rrv_cc08h)) | tkv_cc08h;
    ece_nx_cc08h = (ece_q_cc08h & ~(alv_cc08h | rrv_cc08h)) | (alv_cc08h & {NE{a5_cc08h}}) |
                   (rrv_cc08h & {NE{keep_cc08h}});
    for (int e = 0; e < NE; e++) begin
      // cycles from the bank read (D1), so 5 when an entry written at D5 is
      // first seen (a kept entry's from its re-read), saturating
      logic st;
      st = alv_cc08h[e] || (rrv_cc08h[e] && keep_cc08h);
      eag_nx_cc08h[e] = ({WAG{st}} & WAG'(5)) |
                        ({WAG{!st}} & (eag_q_cc08h[e] + WAG'(eag_q_cc08h[e] != WAG'(AGMAX))));
    end
  end
  // The descriptors: each entry's under its own gate, written at every D5
  // that could take an entry while the entry is the lowest free one (a free
  // entry's descriptor is read by nothing), so the enable reads only this
  // module's flops (CG-5): whether the D5 read takes it is the CE's, data.
  for (genvar e = 0; e < NE; e++) begin : g_ent
    wire ds_en_cc08h = d5v_q_cc07h && (d5l_q_cc07h || !rr5_cc08h) && afree_cc08h && aidx_cc08h == WE'(e);
    always_ff @(posedge dcu_core_clk) begin
      if (ds_en_cc08h) begin
        eds_q_cc08h[e] <= ads_cc08h;
      end
    end
  end

  // ---- The pick and the request -------------------------------------------
  // The oldest valid entry not in flight, ties to the lowest, by a parallel
  // compare (each entry against every other); frozen while it wants. The
  // entry the go's flop names is left out (in flight from the cycle after),
  // and so, for want's next value only, is the entry the go names now: want
  // is the pick's existence in the go's cycle, and the request's payload is
  // loaded the cycle after, from the go's flop (the enable reads only this
  // module's flops: CG-5).
  logic [NE-1:0]  pkv_cc08h, pob_cc08h, gox_cc08h;
  always_comb begin
    for (int e = 0; e < NE; e++) begin
      pkv_cc08h[e] = ev_q_cc08h[e] && !ein_q_cc08h[e] && !tkv_cc08h[e];
      gox_cc08h[e] = go_cc07h && wsel_q_cc08h == WE'(e);
    end
    for (int e = 0; e < NE; e++) begin
      logic b;
      b = pkv_cc08h[e];
      for (int f = 0; f < NE; f++)
        if (f != e)
          b = b && (!pkv_cc08h[f] || eag_q_cc08h[e] > eag_q_cc08h[f] ||
                    (f > e && eag_q_cc08h[e] == eag_q_cc08h[f]));
      pob_cc08h[e] = b;   // one-hot: the pick
    end
  end
  wire             pany_cc08h = |pkv_cc08h;
  wire             pgny_cc08h = |(pkv_cc08h & ~gox_cc08h);
  logic [WE-1:0]   psel_cc08h;
  logic [WD-1:0]   pds_cc08h;
  logic            pce_cc08h;
  always_comb begin
    psel_cc08h = '0;
    pds_cc08h  = '0;
    pce_cc08h  = 1'b0;
    for (int e = 0; e < NE; e++) begin
      psel_cc08h = psel_cc08h | ({WE{pob_cc08h[e]}} & WE'(e));
      pds_cc08h  = pds_cc08h  | ({WD{pob_cc08h[e]}} & eds_q_cc08h[e]);
      pce_cc08h  = pce_cc08h  | (pob_cc08h[e] && ece_q_cc08h[e]);
    end
  end
  // want: written every cycle (a go is data on its path, never an enable).
  wire wv_nx_cc08h = (go_cc07h || take_cc08h || !wv_q_cc08h) ? pgny_cc08h : wv_q_cc08h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      wv_q_cc08h  <= 1'b0;
      wvo_q_cc08h <= 1'b0;
    end else begin
      wv_q_cc08h  <= wv_nx_cc08h;
      wvo_q_cc08h <= wv_nx_cc08h;
    end
  end
  wire q_en_cc08h = (!wv_q_cc08h || take_cc08h) && pany_cc08h;
  always_ff @(posedge dcu_core_clk) begin
    if (q_en_cc08h) begin
      wsel_q_cc08h <= psel_cc08h;
      qds_q_cc08h  <= pds_cc08h;
      qce_q_cc08h  <= pce_cc08h;
    end
  end
  assign want_cc08h = wvo_q_cc08h;
  assign {qrid_cc08h, qset_cc08h, qway_cc08h, qhit_cc08h, qown_cc08h, qmiss_cc08h} = qds_q_cc08h;
  assign qce_cc08h = qce_q_cc08h;

  // ---- The re-read pipeline: D1 (the go's flop) to D5 ---------------------
  wire rp_en_cc08h = rst_r01h || take_cc08h || |rpv_q_cc08h;
  always_ff @(posedge dcu_core_clk) begin
    if (rp_en_cc08h) begin
      if (rst_r01h) begin
        rpv_q_cc08h <= '0;
      end else begin
        rpv_q_cc08h <= {rpv_q_cc08h[RL-2:1], take_cc08h};
      end
      rpi_q_cc08h[1] <= wsel_q_cc08h;
      for (int s = 2; s < RL; s++) rpi_q_cc08h[s] <= rpi_q_cc08h[s-1];
    end
  end

  // ---- The cap count and the old bit ----------------------------------------
  logic [WN-1:0] cnt_nx_cc08h;
  logic          old_nx_cc08h;
  always_comb begin
    cnt_nx_cc08h = '0;
    old_nx_cc08h = 1'b0;
    for (int e = 0; e < NE; e++) begin
`ifdef CCV_CTL_PARK_CAP_IGNORES_CE
      cnt_nx_cc08h = cnt_nx_cc08h + WN'(ev_q_cc08h[e] && !ece_q_cc08h[e]);
`else
      cnt_nx_cc08h = cnt_nx_cc08h + WN'(ev_q_cc08h[e]);
`endif
      old_nx_cc08h = old_nx_cc08h ||
                     (ev_q_cc08h[e] && !ein_q_cc08h[e] && eag_q_cc08h[e] >= WAG'(PW));
    end
  end
  assign cnt_cc08h = cnt_q_cc08h;
  assign old_cc08h = old_q_cc08h;

  // ---- The pins ------------------------------------------------------------
  // Every valid entry, and the one being written now (park-pin-bypass, the
  // control, leaves the latter out).
  logic [WAYS-1:0] vpin_nx_cc08h;
  logic            spin_nx_cc08h, ppin_nx_cc08h;
  wire  [WR-1:0]   aset_cc08h = ads_cc08h[WWY+3 +: WR];
  wire  [WWY-1:0]  away_cc08h = ads_cc08h[3 +: WWY];
`ifdef CCV_CTL_PARK_PIN_BYPASS
  wire             aw_cc08h   = 1'b0;
`else
  wire             aw_cc08h   = alc_cc08h && afree_cc08h;
`endif
  always_comb begin
    vpin_nx_cc08h = '0;
    spin_nx_cc08h = 1'b0;
    ppin_nx_cc08h = 1'b0;
    for (int e = 0; e < NE; e++) begin
      if (ev_q_cc08h[e] && eds_q_cc08h[e][WWY+3 +: WR] == vset_cc07h)
        vpin_nx_cc08h[eds_q_cc08h[e][3 +: WWY]] = vck_cc07h;
      spin_nx_cc08h = spin_nx_cc08h || (sck_cc07h && ev_q_cc08h[e] &&
                      eds_q_cc08h[e][WWY+3 +: WR] == sset_cc07h && eds_q_cc08h[e][3 +: WWY] == sway_cc07h);
      ppin_nx_cc08h = ppin_nx_cc08h || (pck_cc07h && ev_q_cc08h[e] &&
                      eds_q_cc08h[e][WWY+3 +: WR] == pset_cc07h && eds_q_cc08h[e][3 +: WWY] == pway_cc07h);
    end
    if (aw_cc08h && aset_cc08h == vset_cc07h) vpin_nx_cc08h[away_cc08h] = vck_cc07h;
    spin_nx_cc08h = spin_nx_cc08h || (aw_cc08h && sck_cc07h && aset_cc08h == sset_cc07h && away_cc08h == sway_cc07h);
    ppin_nx_cc08h = ppin_nx_cc08h || (aw_cc08h && pck_cc07h && aset_cc08h == pset_cc07h && away_cc08h == pway_cc07h);
  end
  // ---- The state's gate ------------------------------------------------------
  // On while any entry is valid or one may be written (a D5 read), and while
  // an output must clear to 0; off, every next value equals the state.
  wire st_en_cc08h = rst_r01h || |ev_q_cc08h || d5v_q_cc07h || cnt_q_cc08h != '0 || old_q_cc08h ||
                     |vpin_q_cc08h || spin_q_cc08h || ppin_q_cc08h;
  always_ff @(posedge dcu_core_clk) begin
    if (st_en_cc08h) begin
      if (rst_r01h) begin
        ev_q_cc08h   <= '0;
        ein_q_cc08h  <= '0;
        ece_q_cc08h  <= '0;
        cnt_q_cc08h  <= '0;
        old_q_cc08h  <= 1'b0;
        vpin_q_cc08h <= '0;
        spin_q_cc08h <= 1'b0;
        ppin_q_cc08h <= 1'b0;
      end else begin
        ev_q_cc08h   <= ev_nx_cc08h;
        ein_q_cc08h  <= ein_nx_cc08h;
        ece_q_cc08h  <= ece_nx_cc08h;
        cnt_q_cc08h  <= cnt_nx_cc08h;
        old_q_cc08h  <= old_nx_cc08h;
        vpin_q_cc08h <= vpin_nx_cc08h;
        spin_q_cc08h <= spin_nx_cc08h;
        ppin_q_cc08h <= ppin_nx_cc08h;
      end
      for (int e = 0; e < NE; e++) eag_q_cc08h[e] <= eag_nx_cc08h[e];
    end
  end
  assign vpin_cc08h = vpin_q_cc08h;
  assign spin_cc08h = spin_q_cc08h;
  assign ppin_cc08h = ppin_q_cc08h;

  // ---- Assertions ------------------------------------------------------------
  // k + i entries never overflow (MA rev 452: the park never fills).
  `CCV_ASSERT(park_bound, !(alc_cc08h && !afree_cc08h))
  // A re-read's slot is promised: it never parks again.
  `CCV_ASSERT(park_reread_not_lost, !(cv_q_cc06h && lost_cc06h && rr4_cc08h))
  // A go comes only to a park that wants.
  `CCV_ASSERT(park_go_wanted, !(go_cc07h && !wv_q_cc08h))
  // The bank's cadence: no go in the cycle after one.
  `CCV_ASSERT(park_go_cadence, !(go_cc07h && take_cc08h))

endmodule
`undef CCV_CLK
`undef CCV_RST
