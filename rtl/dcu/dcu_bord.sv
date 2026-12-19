//===-- dcu_bord.sv - DCU store order and booking: one bank's store writes --===//
//
// Spec: CCV per-block architecture specs, DCU tab (live rev 263): slice 2
//       part 3, "Store hit, MA-17 variant (b), and dcu_bstm" (the booking:
//       at most two stores between read and write, reads at R and R + 2,
//       writes at R + gap and R + gap + 2), "Dirty bits move to flops" (512
//       a bank) and the store-data RF's read "addressed a cycle before its
//       rdata"; the module is DI-186's sibling of dcu_bctl (MA rev 510 (a):
//       one a bank), which takes part 3's growth out of dcu_bctl's full
//       clock-gating budget and its 24.6 NGD pick.
//
// One instance a bank: the bookings, the store-data read, the entry's free
// and the dirty bits. The store queue is dcu_bctl's in-order hit FIFO
// (DI-188, MA rev 513): a store read is an entry there, so the FIFO keeps
// same-line order among queued entries. The new lead's compare is
// dcu_bctl's (the lead's set lands at D0, and nothing may pass straight
// through this module): it reads the bookings' sets from here (bkl, bks),
// live from G + 2 through W.
//
// Stage tags count a store read's access (dcu_bctl's grant flop, G) as 04,
// and the bank's own state (the bookings, the dirty bits) is 04 as well:
//   04  G      the store read's access (sg); a fill's write (fw, W)
//   05  G + 1  its {set, way} and store-data entry (sa, si: dcu_bctl's
//              flops, a cycle after the lead, CG-5) into the booking pair;
//              the booking enters the write-time shift register (wt), the
//              write due at G + gap
//   06  G + 2  dcu_bstd's read of the entry (re, ra), whose rdata reaches
//              dcu_bstm at G + 4
//   04  W - 2  bh: the next access must stay free (the bank's accesses are
//              two cycles long, so one at W - 1 would meet the write); bha,
//              the write's {set, way} a cycle ahead of bwa, from which
//              dcu_bctl flops the pin check (wck) to dcu_park for W - 1
//              (MA rev 571 (4b): a keep-copied flop, at 0 into dcu_bctl)
//   04  W - 1  bw and bwa: the booked write takes the next access, at this
//              {set, way} (dcu_bctl's address and we flops; its wdata is
//              dcu_bstm's flop); a UE of the merge read withholds the write
//              in dcu_bctl (dcu_bstm's mue), and the slot is still spent
//   04  W      fe and fi: the store-data entry frees (dcu_bstd, std_ret);
//              the line's dirty bit is set, UE or not (the model's StoreR)
// bk, from flops, says a store read may take the next access: fewer than
// two bookings would be live then (writes two or more cycles on). Two
// accesses of a bank are two cycles apart (its half-rate cadence), so
// reads two apart book writes two apart and never meet.
//
// The dirty bits (64 sets x 8 ways): a store's write sets its bit in its
// write cycle (seen from the next); a fill's write sets or clears its way's
// (fd: a store merged into it) from its payload, a cycle after its lead,
// flopped again, so seen from W + 3. Both lines are held then: a store's way
// from victim choice until its write, a fill's by its reservation. The row
// read (rv, a lead; rs, the set, a cycle on) returns the set's 8 bits three
// cycles after the lead (dr), as the array stood two cycles after the lead
// (the set is flopped one-hot first: its select would put rs 13 NGD deep).
//
// Every output from a flop; every input arrives at 0. The reference is the
// DCU model's booking (sim/dcu/dcu_core.cpp: bookable(), serve()'s StoreR
// and StoreW), and test/dcu/bord_tb.cpp holds this module to a value model
// of it.
//
// Controls (test/dcu/cg-build.sh builds them; each must fail the bench):
// CCV_CTL_BORD_NODIRTY (a store's write leaves its dirty bit clear: the
// model's dcu-st-dirty) and CCV_CTL_BORD_THREE (bk ignores the bookings
// live: a third store read is let in where the model's bookable() refuses
// it; at a gap of 5 the cadence keeps it out, so it is run at 6).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h

module dcu_bord #(
  parameter  int GAP  = ccv_prov_pkg::CCV_DCU_GAP,                   // read to write
  parameter  int WS   = ccv_prov_pkg::CCV_W_DCU_SET,                 // set index, 9
  parameter  int WAYS = ccv_prov_pkg::CCV_DCU_WAYS,                  // 8
  parameter  int WST  = 4,                                           // store-data index
  localparam int NBK  = ccv_params_pkg::CCV_DCU_BANKS,               // 8
  localparam int NB   = $clog2(NBK),                                 // bank bits, 3
  localparam int WR   = WS - NB,                                     // set in the bank, 6
  localparam int NSET = 1 << WR,                                     // 64
  localparam int WWY  = WAYS > 1 ? $clog2(WAYS) : 1,                 // 3
  localparam int WA   = WR + WWY                                     // {set, way}, 9
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  input  logic [NB-1:0]          bank_cr00h,    // the strap: this bank, tied in the parent (MA 645, IN-136)
  // This bank's dcu_bctl: a store read's access (G), and a cycle on its
  // {set, way} and store-data entry.
  input  logic                   sg_cc04h,
  input  logic [WA-1:0]          sa_cc05h,
  input  logic [WST-1:0]         si_cc05h,
  // This bank's dcu_bctl: a fill's write (W), and a cycle on its {set, way}
  // and dirty bit (a store merged into the fill).
  input  logic                   fw_cc04h,
  input  logic [WA-1:0]          fa_cc05h,
  input  logic                   fd_cc05h,
  // A dirty-row read: the lead, and a cycle on its set. The lead is
  // dcu_bctl's check (a slot's re-read) or a fill's lead itself, which this
  // module takes from dcu_mshr's flops (flv, fbk) as dcu_bctl does, so the
  // read starts with the fill's snapshot (DI-256 (3): the victim's dirty bit
  // at V+1, the lag 1 MA ruled at rev 591); dcu_bctl sends the set for both.
  input  logic                   rv_cc04h,
  input  logic                   flv_cc04h,
  input  logic [NBK-1:0]         fbk_cc04h,
  input  logic [WR-1:0]          rs_cc05h,
  // To dcu_bctl: a store read may take the access after next, a cycle
  // ahead from this module's flops (DI-190 (C), MA rev 516): bk0 with no
  // store read granted now, bk1 with one; dcu_bctl flops its pick by its
  // own grant. The next access stays free (a booked write the one after);
  // a booked write takes the next access, at this {set, way}.
  output logic                   bk0_cc06h,
  output logic                   bk1_cc06h,
  output logic                   bh_cc06h,
  output logic [WA-1:0]          bha_cc06h,
  output logic                   bw_cc06h,
  output logic [WA-1:0]          bwa_cc06h,
  // To dcu_bstd: the store read's entry, read at G + 2; an entry frees (the
  // write's cycle).
  output logic                   re_cc06h,
  output logic [WST-1:0]         ra_cc06h,
  output logic                   fe_cc06h,
  output logic [WST-1:0]         fi_cc06h,
  // The dirty row read: the set's 8 bits, three cycles after the lead.
  output logic [WAYS-1:0]        dr_cc06h,
  // The bookings' sets, each live from its capture (G + 2) through its
  // write's cycle (W): dcu_bctl's lead compare (DI-188, MA rev 513 (iii))
  // reads them beside its own grant's (G) and the cycle after (G + 1).
  output logic [1:0]             bkl_cc06h,
  output logic [2*WR-1:0]        bks_cc06h
);

  if (GAP < 5) begin : g_gap_err
    $error("dcu_bord: CCV_DCU_GAP %0d under 5 (bh warns three cycles ahead of the write, from the shift register)", GAP);
  end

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

  // ---- The store read's lead, piped (G + 1, G + 2) ----------------------------
  logic sg_q_cc05h;
  (* keep *) logic re_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    sg_q_cc05h <= !rst_r01h && sg_cc04h;
    re_q_cc06h <= !rst_r01h && sg_q_cc05h;
  end
  assign re_cc06h = re_q_cc06h;
  // ra: the entry just booked (ei, below), the one tp has just left.

  // ---- The write times: bit k, a booked write k cycles on ---------------------
  // A read granted at G is seen at G + 1 (sg_q), its write GAP - 1 cycles on
  // then, so it enters at GAP - 2 for the next cycle.
  localparam int NW = GAP - 1;
  logic [NW-1:0] wt_q_cc06h;
  logic wt_en_cc06h;
  assign wt_en_cc06h = rst_r01h || sg_q_cc05h || |wt_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (wt_en_cc06h) wt_q_cc06h <= {NW{!rst_r01h}} & ((wt_q_cc06h >> 1) | (NW'(sg_q_cc05h) << (GAP - 2)));
  end

  // bk for the access after next: the bookings whose writes come two or
  // more cycles after it (write k >= 3 now), the one seen now (sg_q) and the
  // one granted now (sg); the next cycle's access is never a store read
  // when this one is.
  // (the shift register's part, its own stage; the grants', theirs)
  logic [2:0] wl_cc06h;
  always_comb begin
    wl_cc06h = 3'd0;
    for (int k = 3; k < NW; k++) wl_cc06h = wl_cc06h + 3'(wt_q_cc06h[k]);
  end
  logic [2:0] sl_cc05h;
  assign sl_cc05h = 3'(sg_q_cc05h) + 3'(sg_cc04h);
  // Under wt's gate: with no booking and none seen it holds 1, as computed,
  // so the reset sets it to 1.
  logic bk_q_cc06h;
`ifdef CCV_CTL_BORD_THREE
  logic bk_d_cc06h;
  assign bk_d_cc06h = 1'b1;
`else
  logic bk_d_cc06h;
  assign bk_d_cc06h = rst_r01h || wl_cc06h + sl_cc05h < 3'd2;
`endif
  always_ff @(posedge dcu_core_clk) begin
    if (wt_en_cc06h) bk_q_cc06h <= bk_d_cc06h;
  end
  // bk_q stays for bord_book; dcu_bctl takes the same value from bk0 and
  // bk1, the grant term (sg) its own.
  logic [2:0] sq_cc06h;
  assign sq_cc06h = wl_cc06h + 3'(sg_q_cc05h);
`ifdef CCV_CTL_BORD_THREE
  assign bk0_cc06h = 1'b1;
  assign bk1_cc06h = 1'b1;
`else
  assign bk0_cc06h = sq_cc06h < 3'd2;
  assign bk1_cc06h = sq_cc06h < 3'd1;
`endif

  // ---- The booking pair: {set, way} and entry, in grant order ----------------
  // Under wt's gate: tp moves on a booking seen (sg_q), hp on a write
  // (wt[0]); both are in wt_en.
  logic tp_q_cc06h, hp_q_cc06h;   // the next to fill, the oldest
  always_ff @(posedge dcu_core_clk) begin
    if (wt_en_cc06h) begin
      tp_q_cc06h <= !rst_r01h && (tp_q_cc06h ^ sg_q_cc05h);
      hp_q_cc06h <= !rst_r01h && (hp_q_cc06h ^ wt_q_cc06h[0]);
    end
  end
  logic [WA-1:0]  ea_q_cc06h [2];
  logic [WST-1:0] ei_q_cc06h [2];
  for (genvar e = 0; e < 2; e++) begin : g_ent
    logic e_en_cc06h;
    assign e_en_cc06h = sg_q_cc05h && tp_q_cc06h == 1'(e);
    always_ff @(posedge dcu_core_clk) begin
      if (e_en_cc06h) begin
        ea_q_cc06h[e] <= sa_cc05h;
        ei_q_cc06h[e] <= si_cc05h;
      end
    end
  end

  assign ra_cc06h = ei_q_cc06h[!tp_q_cc06h];

  // Each entry live from its booking's capture (G + 2) through its write's
  // cycle (W), under wt's gate (sg_q and wt[0] are in wt_en).
  logic [1:0] ev_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (wt_en_cc06h)
      for (int e = 0; e < 2; e++)
        ev_q_cc06h[e] <= !rst_r01h && ((sg_q_cc05h && tp_q_cc06h == 1'(e)) ||
                                       (ev_q_cc06h[e] && !(wt_q_cc06h[0] && hp_q_cc06h == 1'(e))));
  end
  assign bkl_cc06h = ev_q_cc06h;
  assign bks_cc06h = {ea_q_cc06h[1][WA-1 -: WR], ea_q_cc06h[0][WA-1 -: WR]};

  // ---- The write: bw, bwa a cycle ahead; fe, fi in its cycle ----------------
  // Loaded two cycles ahead of the write (wt[2]) from the booking that
  // writes then: the oldest, or the one behind it if the oldest writes now.
  // The store's {set, way} for the dirty bits is kept predecoded: the set's
  // upper and lower 3 bits and the way, one-hot each.
  logic hd_cc06h;
  assign hd_cc06h = hp_q_cc06h ^ wt_q_cc06h[0];
  logic bwa_en_cc06h;
  assign bwa_en_cc06h = wt_q_cc06h[2];
  logic [WA-1:0] hda_cc06h;
  assign hda_cc06h = ea_q_cc06h[hd_cc06h];
  (* keep *) logic [WA-1:0]  bwa_q_cc06h;   // the output's
  (* keep *) logic [WST-1:0] fi_q_cc06h;
  logic [7:0] sh_q_cc06h, sl_q_cc06h;           // the store's set, one-hot halves
  logic [WAYS-1:0] sw_q_cc06h;                  // its way, one-hot
  always_ff @(posedge dcu_core_clk) begin
    if (bwa_en_cc06h) begin
      bwa_q_cc06h <= hda_cc06h;
      fi_q_cc06h  <= ei_q_cc06h[hd_cc06h];
      sh_q_cc06h  <= 8'(1) << hda_cc06h[WA-1 -: 3];
      sl_q_cc06h  <= 8'(1) << hda_cc06h[WWY +: 3];
      sw_q_cc06h  <= WAYS'(1) << hda_cc06h[WWY-1:0];
    end
  end
  // bha: the same {set, way} a cycle earlier (wt[3], so seen at W - 2). The
  // other booking, if one is live, writes now or next (wt[0], wt[1]: two
  // bookings are two or more apart), and then the oldest is it, not this.
  // The entry is filled by then (G + 2, and wt[3] is G + gap - 3, gap >= 5).
  logic bha_en_cc06h;
  assign bha_en_cc06h = wt_q_cc06h[3];
  (* keep *) logic [WA-1:0] bha_q_cc06h;   // the output's
  always_ff @(posedge dcu_core_clk) begin
    if (bha_en_cc06h)
      bha_q_cc06h <= ea_q_cc06h[hp_q_cc06h ^ (wt_q_cc06h[0] || wt_q_cc06h[1])];
  end
  // Under wt's gate: each is a bit of wt a cycle on, so 0 whenever wt is.
  (* keep *) logic bh_q_cc06h, bw_q_cc06h, fe_q_cc06h;   // the outputs'
  (* keep *) logic bwi_q_cc06h;              // bw again, for the assertions
  (* keep *) logic swv_q_cc06h;              // fe again: the store's write now, for the dirty bits
  always_ff @(posedge dcu_core_clk) begin
    if (wt_en_cc06h) begin
      bh_q_cc06h  <= !rst_r01h && wt_q_cc06h[3];
      bw_q_cc06h  <= !rst_r01h && wt_q_cc06h[2];
      bwi_q_cc06h <= !rst_r01h && wt_q_cc06h[2];
      fe_q_cc06h  <= !rst_r01h && wt_q_cc06h[1];
      swv_q_cc06h <= !rst_r01h && wt_q_cc06h[1];
    end
  end
  assign bh_cc06h  = bh_q_cc06h;
  assign bha_cc06h = bha_q_cc06h;
  assign bw_cc06h  = bw_q_cc06h;
  assign bwa_cc06h = bwa_q_cc06h;
  assign fe_cc06h  = fe_q_cc06h;
  assign fi_cc06h  = fi_q_cc06h;

  // ---- A fill's write, its payload flopped (W + 1, W + 2), predecoded -------
  logic fw_q_cc05h, flv_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    fw_q_cc05h  <= !rst_r01h && fw_cc04h;
    flv_q_cc06h <= !rst_r01h && fw_q_cc05h;
  end
  logic fl_en_cc05h;
  assign fl_en_cc05h = fw_q_cc05h;
  logic [7:0]      fh_q_cc06h, fo_q_cc06h;      // its set, one-hot halves
  logic [WAYS-1:0] fy_q_cc06h;                  // its way, one-hot
  logic            fld_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (fl_en_cc05h) begin
      fh_q_cc06h  <= 8'(1) << fa_cc05h[WA-1 -: 3];
      fo_q_cc06h  <= 8'(1) << fa_cc05h[WWY +: 3];
      fy_q_cc06h  <= WAYS'(1) << fa_cc05h[WWY-1:0];
      fld_q_cc06h <= fd_cc05h;
    end
  end

  // ---- The dirty bits: a row of 8 a set, each row on its own enable ---------
  // A row's enable is set only when a write changes it (a store's to a clean
  // bit, a fill's to a bit unlike its own), so its gate opens only to change
  // it. The fill's update first, then the store's (the later write: a
  // fill's is seen two cycles after its W).
  logic [WAYS-1:0] dt_q_cc06h [NSET];
  for (genvar k = 0; k < NSET; k++) begin : g_dt
    logic ms_cc06h;   // the store's row
    assign ms_cc06h = swv_q_cc06h && sh_q_cc06h[k / 8] && sl_q_cc06h[k % 8];
    logic mf_cc06h;   // the fill's
    assign mf_cc06h = flv_q_cc06h && fh_q_cc06h[k / 8] && fo_q_cc06h[k % 8];
`ifdef CCV_CTL_BORD_NODIRTY
    logic ss_cc06h;
    assign ss_cc06h = 1'b0;
`else
    logic ss_cc06h;
    assign ss_cc06h = ms_cc06h;
`endif
    // The store's set applies whenever it writes this row (a fill clearing
    // the same bit in the cycle needs it); only its enable is change-only.
    logic cs_cc06h;
    assign cs_cc06h = ss_cc06h && |(sw_q_cc06h & ~dt_q_cc06h[k]);
    logic cf_cc06h;
    assign cf_cc06h = mf_cc06h && |(fy_q_cc06h & (dt_q_cc06h[k] ^ {WAYS{fld_q_cc06h}}));
    logic dt_en_cc06h;
    assign dt_en_cc06h = rst_r01h || cs_cc06h || cf_cc06h;
    logic [WAYS-1:0] fclr_cc06h, fset_cc06h, sset_cc06h;
    assign fclr_cc06h = fy_q_cc06h & {WAYS{mf_cc06h}};
    assign fset_cc06h = fclr_cc06h & {WAYS{fld_q_cc06h}};
    assign sset_cc06h = sw_q_cc06h & {WAYS{ss_cc06h}};
    always_ff @(posedge dcu_core_clk) begin
      if (dt_en_cc06h) dt_q_cc06h[k] <= {WAYS{!rst_r01h}} & ((dt_q_cc06h[k] & ~fclr_cc06h) | fset_cc06h | sset_cc06h);
    end
  end

  // ---- The row read ------------------------------------------------------------
  // The set's one-hot halves are flopped first (rs fans out to 16 flops, not
  // to the 512 bits' select), then the rows are read by an AND-OR select.
  logic rv_q_cc05h, rd_v_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    rv_q_cc05h   <= !rst_r01h && (rv_cc04h || (flv_cc04h && fbk_cc04h[bk_q_cr02h]));
    rd_v_q_cc06h <= !rst_r01h && rv_q_cc05h;
  end
  logic rs_en_cc05h;
  assign rs_en_cc05h = rv_q_cc05h;
  logic [7:0] rsl_q_cc06h, rsh_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (rs_en_cc05h) begin
      rsl_q_cc06h <= 8'(1) << rs_cc05h[2:0];
      rsh_q_cc06h <= 8'(1) << rs_cc05h[WR-1 -: 3];
    end
  end
  logic [WAYS-1:0] rg_cc06h [8];
  logic [WAYS-1:0] rd_cc06h;
  always_comb begin
    rd_cc06h = '0;
    for (int g = 0; g < 8; g++) begin
      rg_cc06h[g] = '0;
      for (int j = 0; j < 8; j++) rg_cc06h[g] |= dt_q_cc06h[g * 8 + j] & {WAYS{rsl_q_cc06h[j]}};
      rd_cc06h |= rg_cc06h[g] & {WAYS{rsh_q_cc06h[g]}};
    end
  end
  logic dr_en_cc06h;
  assign dr_en_cc06h = rd_v_q_cc06h;
  logic [WAYS-1:0] dr_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (dr_en_cc06h) dr_q_cc06h <= rd_cc06h;
  end
  assign dr_cc06h = dr_q_cc06h;

  // A store read only when bk said so; no access in a booked write's cycle
  // nor in the one before it (a two-cycle access would meet it); one access
  // a cycle.
  `CCV_ASSERT(bord_book, !(sg_cc04h && !bk_q_cc06h))
  `CCV_ASSERT(bord_cadence, !(sg_cc04h && sg_q_cc05h))
  `CCV_ASSERT(bord_write_busy, !((sg_cc04h || fw_cc04h) && (swv_q_cc06h || bwi_q_cc06h)))
  `CCV_ASSERT(bord_one, !(sg_cc04h && fw_cc04h))
endmodule
`undef CCV_CLK
`undef CCV_RST
