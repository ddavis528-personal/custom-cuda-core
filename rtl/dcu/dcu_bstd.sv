//===-- dcu_bstd.sv - DCU store data: one bank's store-data entries --------===//
//
// Spec: CCV per-block architecture specs, DCU tab (live rev 263): slice 2
//       part 3, "Store data: a register file a bank" and the module
//       partition's dcu_bstd row; the port NGD budgets of part 3 (the write
//       data, mask and index from ccv_miu_dcu_req at arrival 0; rdata out at
//       the RF's launch, the mask from flops).
//
// One instance a bank. A store's write_data (1,024 bits) and byte_mask
// (128) go into one of the bank's CCV_DCU_BANK_STDATA (12) entries: the data
// in 4 ccv_common_rf_1r1w of 16 x 256 bits (12 words used), the masks in
// flops. MIU holds a credit for each entry (MA-25), so a store always finds
// one free; the entry's index travels with the store (dcu_bctl's queue, or a
// miss buffer's merge list), and the entry frees at the store's write (a
// hit) or its merge into a fill buffer, when its credit returns on std_ret.
//
//   01  H+1  the leads (each slot's valid and lead_set_index's bank bits):
//            the lowest slot naming this bank is picked and flopped, as
//            dcu_btag picks (MIU's A2 drops every other slot on the bank).
//   03  H+3  the payload: the picked slot's write_data into the RFs at the
//            next free entry (nf, from flops), on every pick (the RF's write
//            enable is the pick's flop, CG-5; a load's data lands in a free
//            entry and is never read); its byte_mask flopped (ms) under the
//            pick, and the store bit (st: a store, not dropped) beside it,
//            which alone takes the entry from the free list.
//   04  H+4  the mask into its entry's flops, under the store bit and the
//            entry's index (both this module's flops, CG-5); the index
//            (ix) and the store bit leave for dcu_bctl, from flops.
// The mask is staged a cycle (a choice of DI's): the store kind and drop
// are the payload's wires, an input, so the entries' enable must wait for
// their flop (CG-5).
//
// The read (a store hit's merge or a fill's merge, one a cycle, dcu_bctl's
// grant at 04): flopped here (05, the RFs' read enable and address from this
// module's flops, CG-5), rdata at 06 from the macro's launch, and the
// entry's mask at 06 from a flop (12:1 select at 05). The flop is a choice
// of DI's against the tab's 'addressed a cycle before its rdata': it moves
// the rdata a cycle later than a grant-driven read would. The mask flop
// keeps its entry's mask while no store rewrites that entry, so a read of
// the same entry again leaves it (CG-3). A free (fe, fi at 04): the entry
// is free from the next cycle, and its credit returns (ret at 05, from a
// flop). dcu_bctl never frees an entry in its read's grant cycle
// (bstd_free_read): the read, a cycle on, could meet a new store's write.
//
// The free list: nf, the next entry, from flops; with none free it names
// row NE, a spare RF row (NE entries in 2^WE rows), so a full bank's pick
// writes no entry's data. Its next value is shallow from the inputs
// (check-ngd: dcu_bctl's free at the default arrival): the entry after nf
// from flops alone, each candidate compared with the free's index, and the
// store bit last.
//
// Controls (test/dcu/cg-build.sh builds them; each must fail the bench):
// CCV_CTL_BSTD_HIGHEST (the highest free entry taken) and
// CCV_CTL_BSTD_DROPWRITE (a dropped store takes an entry); the bench's
// --control freeread (a free in its read's grant cycle) fires
// bstd_free_read.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h

module dcu_bstd #(
  parameter  int SLOTS = 4,                                          // ccv_miu_dcu_req slots
  parameter  int NB    = $clog2(ccv_params_pkg::CCV_DCU_BANKS),        // bank bits, 3
  parameter  int NE    = ccv_prov_pkg::CCV_DCU_BANK_STDATA  ,          // entries, 12
  parameter  int WC    = ccv_prelim_pkg::CCV_L_W_COH_OP,               // coh_op, 4
  localparam int WE    = $clog2(NE + 1),                               // entry index, 4: a spare row
  localparam int WD    = ccv_params_pkg::CCV_W_DATA,                   // 1024
  localparam int WM    = WD / 8,                                       // 128
  localparam int NRF   = 4,                                            // RFs, 256 bits each
  localparam int WW    = WD / NRF,
  localparam int D     = 1 << WE                                       // RF words, 16
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  input  logic [NB-1:0]          bank_cr00h,    // the strap: this bank, tied in the parent (MA 645, IN-136)
  input  logic [SLOTS-1:0]       rv_cc01h,       // each slot's valid (the lead)
  input  logic [SLOTS*NB-1:0]    lsb_cc01h,      // its lead_set_index's bank bits
  input  logic [SLOTS*WC-1:0]    coh_cc03h,      // the payload: coh_op
  input  logic [SLOTS-1:0]       drop_cc03h,     //   drop
  input  logic [SLOTS*WD-1:0]    wd_cc03h,       //   write_data
  input  logic [SLOTS*WM-1:0]    bm_cc03h,       //   byte_mask
  input  logic                   re_cc04h,       // dcu_bctl: a read's grant
  input  logic [WE-1:0]          ra_cc04h,       //   its entry
  input  logic                   fe_cc04h,       // an entry frees
  input  logic [WE-1:0]          fi_cc04h,       //   which
  output logic                   sv_cc04h,       // a store took an entry
  output logic [WE-1:0]          ix_cc04h,       //   its index
  output logic [WD-1:0]          rd_cc06h,       // the read's data (the RFs' launch)
  output logic [WM-1:0]          rm_cc06h,       //   its mask, from flops
  output logic                   ret_cc05h       // std_ret: the freed entry's credit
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
  // The pick, captured every cycle (an interface lead: CG-5), to the payload.
  logic [SLOTS-1:0] pk_q_cc02h, pk_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      pk_q_cc02h <= '0;
      pk_q_cc03h <= '0;
    end else begin
      pk_q_cc02h <= pk_cc01h;
      pk_q_cc03h <= pk_q_cc02h;
    end
  end

  // ---- H+3: the picked slot's payload ----------------------------------------
  logic          st_cc03h;
  logic [WD-1:0] wd_s_cc03h;
  logic [WM-1:0] bm_s_cc03h;
  always_comb begin
    st_cc03h   = 1'b0;
    wd_s_cc03h = '0;
    bm_s_cc03h = '0;
    // A store: coh_op neither a read (0) nor an atomic's exclusive read (2),
    // as dcu_bctl decodes it.
    for (int s = 0; s < SLOTS; s++)
      if (pk_q_cc03h[s]) begin
`ifdef CCV_CTL_BSTD_DROPWRITE
        st_cc03h   = st_cc03h | (coh_cc03h[s*WC +: WC] != WC'(0) && coh_cc03h[s*WC +: WC] != WC'(2));
`else
        st_cc03h   = st_cc03h | (coh_cc03h[s*WC +: WC] != WC'(0) && coh_cc03h[s*WC +: WC] != WC'(2) &&
                                 !drop_cc03h[s]);
`endif
        wd_s_cc03h = wd_s_cc03h | wd_cc03h[s*WD +: WD];
        bm_s_cc03h = bm_s_cc03h | bm_cc03h[s*WM +: WM];
      end
  end

  // ---- The free list --------------------------------------------------------
  // fv: an entry free; nf: the next store's entry, the lowest free, from
  // flops (picked a cycle ahead). Both change on the payload's store bit and
  // on dcu_bctl's frees, inputs, so they are written every cycle.
  logic [NE-1:0] fv_q_cc04h;
  logic [WE-1:0] nf_q_cc04h;
  logic          nfv_q_cc04h;       // a free entry exists
  logic [NE-1:0] fvn_cc04h;
  always_comb begin
    fvn_cc04h = fv_q_cc04h;
    for (int e = 0; e < NE; e++) begin
      if (st_cc03h && nf_q_cc04h == WE'(e)) fvn_cc04h[e] = 1'b0;
      if (fe_cc04h && fi_cc04h == WE'(e)) fvn_cc04h[e] = 1'b1;
    end
  end
  // The next entry, shallow from the inputs (check-ngd): the free entry after
  // nf (sn, from flops alone), each candidate against a free's index, and
  // the store bit last. nf stays nf without a store; a free below it (above
  // it, under CCV_CTL_BSTD_HIGHEST) takes its place.
  logic [WE-1:0] sn_cc04h;
  logic          snv_cc04h;
  always_comb begin
    sn_cc04h  = WE'(NE);   // none free: the spare row
    snv_cc04h = 1'b0;
`ifdef CCV_CTL_BSTD_HIGHEST
    for (int e = 0; e < NE; e++)
`else
    for (int e = NE - 1; e >= 0; e--)
`endif
      if (fv_q_cc04h[e] && nf_q_cc04h != WE'(e)) begin
        sn_cc04h  = WE'(e);
        snv_cc04h = 1'b1;
      end
  end
`ifdef CCV_CTL_BSTD_HIGHEST
  logic fs_cc04h;    // the free before sn
  assign fs_cc04h = fe_cc04h && (!snv_cc04h || fi_cc04h > sn_cc04h);
  logic fn_cc04h;
  assign fn_cc04h = fe_cc04h && (!nfv_q_cc04h || fi_cc04h > nf_q_cc04h);
`else
  logic fs_cc04h;
  assign fs_cc04h = fe_cc04h && (!snv_cc04h || fi_cc04h < sn_cc04h);
  logic fn_cc04h;
  assign fn_cc04h = fe_cc04h && (!nfv_q_cc04h || fi_cc04h < nf_q_cc04h);
`endif
  logic [WE-1:0] nfn_cc04h;
  assign nfn_cc04h = st_cc03h ? (fs_cc04h ? fi_cc04h : sn_cc04h)
                                      : (fn_cc04h ? fi_cc04h : nf_q_cc04h);
  logic          nfvn_cc04h;
  assign nfvn_cc04h = fe_cc04h || (st_cc03h ? snv_cc04h : nfv_q_cc04h);
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      fv_q_cc04h  <= {NE{1'b1}};
      nf_q_cc04h  <= '0;
      nfv_q_cc04h <= 1'b1;
    end else begin
      fv_q_cc04h  <= fvn_cc04h;
      nf_q_cc04h  <= nfn_cc04h;
      nfv_q_cc04h <= nfvn_cc04h;
    end
  end

  // ---- The data: 4 RFs of 16 x 256 ---------------------------------------------
  // The read, flopped here first: a macro's enables come from its owner's
  // flops (CG-5, as dcu_bctl owns dcu_bdat's SRAMs: DI-87 (1)(a)).
  logic          re_q_cc05h;
  logic [WE-1:0] ra_q_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    re_q_cc05h <= !rst_r01h && re_cc04h;
    ra_q_cc05h <= ra_cc04h;
  end
  // The write on every pick, at the next free entry: a load's data lands in
  // an entry no store holds, so only the free list and the store bit read
  // the payload's store kind and drop (CG-5: the RF's write enable is this
  // module's flop). A full bank's pick (a load's, every entry held) writes
  // row NE, one of the RF's spare rows (NE entries in D rows), never an
  // entry's.
  logic we_cc03h;
  assign we_cc03h = |pk_q_cc03h;
  // The RFs run on one array clock gate (MACRO-4), open on a pick (the
  // payload's cycle) or a read.
  logic  acg_en_cc05h;
  assign acg_en_cc05h = we_cc03h || re_q_cc05h;
  logic rf_clk;
  ccv_common_array_cg u_acg (
    .clk    (dcu_core_clk),
    .en     (acg_en_cc05h),
    .test_en(1'b0),
    .gclk   (rf_clk)
  );
  for (genvar r = 0; r < NRF; r++) begin : g_rf
    ccv_common_rf_1r1w #(.W(WW), .D(D)) u_rf (
      .clk   (rf_clk),
      .re    (re_q_cc05h),
      .raddr (ra_q_cc05h),
      .rdata (rd_cc06h[r*WW +: WW]),
      .we    (we_cc03h),
      .waddr (nf_q_cc04h),
      .wdata (wd_s_cc03h[r*WW +: WW])
    );
  end

  // ---- H+4: the mask staged, then into its entry ----------------------------------
  logic [WM-1:0] ms_q_cc04h;
  logic          st_q_cc04h;
  logic [WE-1:0] nw_q_cc04h;
  logic ms_en_cc03h;
  assign ms_en_cc03h = |pk_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (ms_en_cc03h) begin
      ms_q_cc04h <= bm_s_cc03h;
      nw_q_cc04h <= nf_q_cc04h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    st_q_cc04h <= !rst_r01h && st_cc03h;
  end
  logic [WM-1:0] mk_q_cc05h [NE];
  for (genvar e = 0; e < NE; e++) begin : g_mk
    logic mk_en_cc04h;
    assign mk_en_cc04h = st_q_cc04h && nw_q_cc04h == WE'(e);
    always_ff @(posedge dcu_core_clk) begin
      if (mk_en_cc04h) mk_q_cc05h[e] <= ms_q_cc04h;
    end
  end
  assign sv_cc04h = st_q_cc04h;
  assign ix_cc04h = nw_q_cc04h;

  // ---- The read's mask and the credit ------------------------------------------------
  logic          ret_q_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    ret_q_cc05h <= !rst_r01h && fe_cc04h;
  end
  assign ret_cc05h = ret_q_cc05h;
  logic [WM-1:0] rmn_cc05h;
  always_comb begin
    rmn_cc05h = '0;
    for (int e = 0; e < NE; e++)
      if (ra_q_cc05h == WE'(e)) rmn_cc05h = mk_q_cc05h[e];
  end
  // rm_q keeps the last read's mask: rx names its entry, and rh says no
  // store has written that entry since (a write needs it freed and taken
  // again). A read of the same entry again leaves rm_q as it is (CG-3: a
  // merge's retry reads its entry twice).
  logic [WM-1:0] rm_q_cc06h;
  logic [WE-1:0] rx_q_cc05h;
  logic          rh_q_cc05h;
  logic           rm_en_cc05h;
  assign rm_en_cc05h = re_q_cc05h && !(rh_q_cc05h && rx_q_cc05h == ra_q_cc05h);
  always_ff @(posedge dcu_core_clk) begin
    if (rm_en_cc05h) begin
      rm_q_cc06h <= rmn_cc05h;
      rx_q_cc05h <= ra_q_cc05h;
    end
  end
  // rh changes only on a read, at reset, or while set (a write to the
  // held entry clears it), so that is its enable.
  logic rh_en_cc05h;
  assign rh_en_cc05h = rst_r01h || rm_en_cc05h || rh_q_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (rh_en_cc05h)
      rh_q_cc05h <= !rst_r01h && (rm_en_cc05h ? !(st_q_cc04h && nw_q_cc04h == ra_q_cc05h)
                                              : !(st_q_cc04h && nw_q_cc04h == rx_q_cc05h));
  end
  assign rm_cc06h = rm_q_cc06h;

  // MIU's credits: a store always finds a free entry (MA-25).
  `CCV_ASSERT(bstd_credit, !st_cc03h || nfv_q_cc04h)
  // An entry frees once, and only one in use.
  `CCV_ASSERT(bstd_free_used, !fe_cc04h || !fv_q_cc04h[fi_cc04h])
  // A read names an entry in use.
  `CCV_ASSERT(bstd_read_used, !re_cc04h || !fv_q_cc04h[ra_cc04h])
  // dcu_bctl frees an entry only once its merge has the data: never in its
  // read's grant cycle, when the read (a cycle on) could meet a new store's
  // write of the freed entry.
  `CCV_ASSERT(bstd_free_read, !(fe_cc04h && re_cc04h && fi_cc04h == ra_cc04h))
endmodule
`undef CCV_CLK
`undef CCV_RST
