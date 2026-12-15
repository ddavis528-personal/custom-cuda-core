//===-- pca_eng.sv - PCA's engine: rows, places, reads, sends, the kill ------===//
//
// Spec: docs/design-snapshots/pca-spec.md (live: CCV per-block architecture
//       specs, PCA tab); docs/pca-rtl-partition.md, pca_eng (option A, WA rev
//       149, and WA's rulings R1 to R10, Q2, Q9).
// Model: sim/pca/pca_core.cpp, under Config::rx (R1's receive stage, PI's
//       proposal to WA): writeRow(), takeCmd()'s direction 0.
//
// Built a step at a time, each into its bench in lock-step with the model
// (docs/pca-rtl-partition.md, section 6). This is step 1, the demotion's
// write side:
//   - the receive buffer: CCV_CREDIT_DEPTH slots, a FIFO, each holding a
//     row of ccv_rcu_pca_mig SECDED-encoded as it lands (R1: 8 slices of
//     (137,128)), its warp, its row, its place and whether the place is
//     known (placed);
//   - the direction-0 places: a valid and a place per warp, written from
//     the command's capture the cycle after it lands (the context map's
//     direction-0 half; step 4 adds the rest);
//   - Q2 (WA rev 149): a row that lands before its command, or with it, is
//     written from the command's flopped place a cycle after the command
//     lands. A per-slot flop marks, as the command lands, the slots of its
//     warp not yet placed, so the decision then reads flops only;
//   - the write decision: the head slot, placed, its bank not accessed the
//     cycle before, is written to its bank's 8 instances (ce, we, its
//     address, wdata its encoded slices) and leaves the buffer;
//   - ccv_rcu_pca_mig's credit: released at the write, out of cr_dst's
//     credit flop the cycle after (FLOPPED 0, PULSE 0).
// Steps to come: the restore's reads, which the write yields to, and R9;
// the decode, the pipe, the skid and the sends; the map's other half, the
// queue, the tail and the dones; the kill (the dead bit a slot keeps from
// its landing, Config::rx); cru_err, the enable and the wakes.
//
// The row arrays' layout (PI's proposal to WA, in place of the tab's L =
// place x 17 + row, address L / 2): the bank is place[0] ^ row[0], which
// is L mod 2, so the model's banks and timing are the tab's; the address
// in the bank is {place, row[3:1]} for rows 0 to 15 (words 0 to 247) and
// 248 + place[4:1] for row 16 (248 to 263). Every one of the 528 words
// but one is used, as with L, and the address is wiring, not an add.
//
// Timing, in a row's cycles: its valid leads at P-1 (stage 00); its payload
// lands at P (01) and is encoded into the slot at P's edge (02). From P+1
// the slot may be written: the decision reads only flops (the slot, the
// command's capture and its per-slot mark, the banks' last access), and
// the macro samples ce, we, addr and wdata at the decision's edge. The
// credit is on the wire the cycle after the write (03). A command lands at
// C (01), is in its capture at C+1 and in the place table from C+2; a row
// landing at C+1 takes its place from the capture.
//
// Clock gating: each slot's data, warp and row behind its landing (the lead
// capture and the write pointer); its place and placed behind its landing
// or its Q2 mark; the place table in groups of eight warps, each enabled
// from the capture when one of its entries is set; the command capture
// behind its lead. The lead captures, the slot valids, marks and pointers,
// the banks' last access and the reset are ungated, within the 2%.
//
// Mutation controls (never defined by a unit or an ngd run): CCV_MUT_ENG
// _NO_BUSY writes a bank accessed the cycle before; CCV_MUT_ENG_Q2_LATE
// writes a row placed by Q2 a cycle late, once its slot holds the place;
// CCV_MUT_ENG_Q2_EARLY writes a row landing with its command in its landing
// cycle, from the command on the wire; CCV_MUT_ENG_CREDIT_AT_LAND returns the
// credit as the row lands.
//
// Reset: rst_n is flopped twice (RST-1). Not reset: the slots' data, warp,
// row and place, the table's places and the command capture's fields, read
// only under their valids.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_interfaces.svh"
`define CCV_CLK pca_core_clk
`define CCV_RST rst_r02h
module pca_eng #(
  localparam int NW   = ccv_params_pkg::CCV_WARP_CONTEXTS,       // warps, 32
  localparam int WW   = ccv_params_pkg::CCV_W_WARP_ID,           // 5
  localparam int WR   = ccv_params_pkg::CCV_W_MIG_ROW,           // 5
  localparam int WP   = ccv_params_pkg::CCV_W_PCA_PLACE,         // 5
  localparam int WDAT = ccv_params_pkg::CCV_W_DATA,              // 1,024
  localparam int NS   = ccv_params_pkg::CCV_CREDIT_DEPTH,        // receive slots, 4
  localparam int WRP  = WW + WR + WDAT,                          // ccv_rcu_pca_mig_t, 1,034
  localparam int WC   = WW + 1 + WP,                             // ccv_rau_pca_mig_t, 11
  localparam int K    = 128,                                     // a code word's data bits
  localparam int R    = $clog2(K + $clog2(K) + 1) + 1,           // its check bits, 9
  localparam int SW   = K + R,                                   // an instance's word, 137
  localparam int NSL  = WDAT / K,                                // slices, 8 a bank
  localparam int NB   = 2,                                       // banks
  localparam int NI   = NB * NSL,                                // SRAM instances, 16
  localparam int AW   = 9,                                       // a bank's address, 264 words
  localparam int GW   = 8,                                       // warps per place group
  localparam int NG   = NW / GW                                  // 4 groups
) (
  input  logic                 pca_core_clk,
  input  logic                 rst_n,
  // ccv_rcu_pca_mig: the lead valid on the wire, the payload a cycle after,
  // and the credit out.
  input  logic                 rv_cp00h,
  input  logic [WRP-1:0]       rp_cp01h,
  output logic                 rcr_cp03h,
  // ccv_rau_pca_mig by wire (its credit is step 4's).
  input  logic                 cv_cp00h,
  input  logic [WC-1:0]        cp_cp01h,
  // Every SRAM instance's port, bank b's slice i at b x NSL + i, sampled at
  // the decision's edge.
  output logic [NI-1:0]        sce_cp02h,
  output logic [NI-1:0]        swe_cp02h,
  output logic [NI*AW-1:0]     sad_cp02h,
  output logic [NI*SW-1:0]     swd_cp02h
);

  // ---- Reset (RST-1: two stages) ----------------------------------------
  logic rst_cr01h_n;
  (* keep *) logic rstd_cr02h_n;
  always_ff @(posedge pca_core_clk) begin
    rst_cr01h_n  <= rst_n;
    rstd_cr02h_n <= rst_cr01h_n;
  end
  logic rst_r02h;
  assign rst_r02h = !rstd_cr02h_n;

  // ---- Lead captures (ungated, D from the wire) --------------------------
  logic rl_cp01h, cl_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) begin
      rl_cp01h <= 1'b0;
      cl_cp01h <= 1'b0;
    end else begin
      rl_cp01h <= rv_cp00h;
      cl_cp01h <= cv_cp00h;
    end
  end

  // ---- The command's capture ---------------------------------------------
  logic [WW-1:0] cpw_cp01h;
  logic          cpd_cp01h;
  logic [WP-1:0] cpp_cp01h;
  assign cpw_cp01h = cp_cp01h[WC-1 -: WW];
  assign cpd_cp01h = cp_cp01h[WP];
  assign cpp_cp01h = cp_cp01h[WP-1:0];
  logic c0_cp01h;                          // a direction-0 command landing now
  assign c0_cp01h = cl_cp01h & !cpd_cp01h;
  logic          cmv_cp02h;
  logic [WW-1:0] cmw_cp02h;
  logic [WP-1:0] cmp_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) cmv_cp02h <= 1'b0;
    else          cmv_cp02h <= c0_cp01h;
  end
  logic cm_en_cp01h;
  assign cm_en_cp01h = cl_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (cm_en_cp01h) begin
      cmw_cp02h <= cpw_cp01h;
      cmp_cp02h <= cpp_cp01h;
    end
  end

  // ---- The place table, from the capture -----------------------------------
  // An open demotion's place per warp, eight warps a group, each group
  // enabled when the capture sets one of its entries (CG-5: own flops).
  // Place NONE (all ones, past the last place) marks no open demotion, so
  // the table needs no valid bits. Step 4 sets an entry back to NONE at its
  // done; in step 1 a warp is demoted once.
  localparam logic [WP-1:0] NONE = '1;
  if (ccv_params_pkg::CCV_PCA_PLACES >= 2**WP)
    $error("pca_eng: place %0d is a place, not NONE", 2**WP - 1);
  logic [NW*WP-1:0] tp_cp02h;
  for (genvar g = 0; g < NG; g++) begin : g_tbl
    logic [GW-1:0] sg_cp02h;
    assign sg_cp02h = (GW'(1) << cmw_cp02h[2:0]) &
                      {GW{cmv_cp02h && cmw_cp02h[WW-1:3] == (WW - 3)'(g)}};
    logic t_en_cp02h;
    assign t_en_cp02h = |sg_cp02h;
    logic [GW*WP-1:0] tpn_cp02h;
    always_comb begin
      for (int i = 0; i < GW; i++)
        tpn_cp02h[i*WP +: WP] = ({WP{sg_cp02h[i]}} & cmp_cp02h) |
                                ({WP{!sg_cp02h[i]}} & tp_cp02h[(g*GW + i)*WP +: WP]);
    end
    always_ff @(posedge pca_core_clk) begin
      if (rst_r02h)        tp_cp02h[g*GW*WP +: GW*WP] <= '1;
      else if (t_en_cp02h) tp_cp02h[g*GW*WP +: GW*WP] <= tpn_cp02h;
    end
  end

  // ---- The landing: encode (R1) and the place ------------------------------
  logic [WW-1:0]   rpw_cp01h;
  logic [WR-1:0]   rpr_cp01h;
  logic [WDAT-1:0] rpd_cp01h;
  assign rpw_cp01h = rp_cp01h[WRP-1 -: WW];
  assign rpr_cp01h = rp_cp01h[WDAT +: WR];
  assign rpd_cp01h = rp_cp01h[WDAT-1:0];
  // The encoded row: slice i's word {check bits, data} at i x SW.
  logic [NSL*SW-1:0] enc_cp01h;
  for (genvar i = 0; i < NSL; i++) begin : g_enc
    logic [R-1:0] chk_cp01h;
    ccv_common_secded_enc #(.K(K)) u_enc (
      .data (rpd_cp01h[i*K +: K]),
      .chk  (chk_cp01h)
    );
    assign enc_cp01h[i*SW +: SW] = {chk_cp01h, rpd_cp01h[i*K +: K]};
  end
  // The warp's place: the table's, or the capture's for a command a cycle
  // ago, not yet in the table.
  logic [NW-1:0] rpo_cp01h;
  assign rpo_cp01h = NW'(1) << rpw_cp01h;
  logic rch_cp02h;
  assign rch_cp02h = cmv_cp02h & (cmw_cp02h == rpw_cp01h);
  logic [WP-1:0] rpt_cp02h;
  always_comb begin
    rpt_cp02h = '0;
    for (int w = 0; w < NW; w++)
      rpt_cp02h = rpt_cp02h | ({WP{rpo_cp01h[w]}} & tp_cp02h[w*WP +: WP]);
  end
  // Each entry's open bit, from the flops ahead of the landing's mux.
  logic [NW-1:0] tk_cp02h;
  for (genvar w = 0; w < NW; w++) begin : g_tk
    assign tk_cp02h[w] = tp_cp02h[w*WP +: WP] != NONE;
  end
  logic rph_cp02h;
  assign rph_cp02h = |(tk_cp02h & rpo_cp01h) | rch_cp02h;
  logic [WP-1:0] rpp_cp02h;
  assign rpp_cp02h = rch_cp02h ? cmp_cp02h : rpt_cp02h;
  // A place's bank and its row's address there (the layout in the header).
  function automatic logic rbank(input logic [WP-1:0] p, input logic [WR-1:0] r);
    return p[0] ^ r[0];
  endfunction
  function automatic logic [AW-1:0] raddr(input logic [WP-1:0] p, input logic [WR-1:0] r);
    // Row 16 at 248 + p / 2: 0_1111_1xxx for p / 2 < 8, 1_0000_0xxx above.
    return r[WR-1] ? {p[4], {4{!p[4]}}, !p[4], p[3:1]} : {p, r[3:1]};
  endfunction

  // ---- The receive buffer ------------------------------------------------
  logic [NS-1:0]        sv_cp02h;    // a row held
  logic [NS-1:0]        sk_cp02h;    // its place known: it may be written
  logic [NS-1:0]        sb_cp02h;    // its bank, a cycle after it is known
  logic [NS-1:0]        pm_cp02h;    // Q2: its command landed last cycle
  logic [NS-1:0]        pb_cp02h;    // Q2: its bank, from that command
  logic [NS*NSL*SW-1:0] sd_cp02h;    // its encoded row
  logic [NS*WW-1:0]     sw_cp02h;    // its warp
  logic [NS*WR-1:0]     sr_cp02h;    // its row
  logic [NS*AW-1:0]     sa_cp02h;    // its address in the bank, once known
  logic [NS-1:0]        wp_cp02h;    // the slot the next landing takes, one-hot
  logic [NS-1:0]        hp_cp02h;    // the head, one-hot
  // Copies of the head (NGD-7): per bank, the one that selects wdata, and
  // the one that selects the address.
  (* keep *) logic [NS-1:0] hpb0_cp02h;
  (* keep *) logic [NS-1:0] hpb1_cp02h;
  (* keep *) logic [NS-1:0] hpa_cp02h;
  logic [NS-1:0] ld_cp02h;           // the slot a row lands in now
  // Mutation control CCV_MUT_ENG_Q2_EARLY (WA re:PI-23 (2)): a row landing
  // with its command into an empty buffer is written in its landing cycle,
  // from the command on the wire, not the flopped place; it never takes a
  // slot. Outside the mutant, ee is 0 and synthesis removes it.
  logic [NB-1:0] bz_cp02h;           // the banks accessed last cycle
  logic ee_cp02h, eb_cp01h;
`ifdef CCV_MUT_ENG_Q2_EARLY
  assign eb_cp01h = rbank(cpp_cp01h, rpr_cp01h);
  assign ee_cp02h = rl_cp01h & c0_cp01h & (cpw_cp01h == rpw_cp01h) & !(|sv_cp02h) & !bz_cp02h[eb_cp01h];
`else
  assign eb_cp01h = 1'b0;
  assign ee_cp02h = 1'b0;
`endif
  assign ld_cp02h = wp_cp02h & {NS{rl_cp01h & !ee_cp02h}};

  // ---- The write decision --------------------------------------------------
  // The head may be written once its place is known (sk, which Q2's mark
  // sets as the command lands); its bank is sb, or pb under the mark.
  logic hk_cp02h, hb_cp02h, hm_cp02h;
  assign hk_cp02h = |(hp_cp02h & sk_cp02h);
  assign hb_cp02h = |(hp_cp02h & ((pm_cp02h & pb_cp02h) | (~pm_cp02h & sb_cp02h)));
  // Its address: the slot's, or, the cycle Q2 marks it, the capture's place.
  logic [WR-1:0] hr_cp02h;
  logic [AW-1:0] hsa_cp02h;
  always_comb begin
    hr_cp02h  = '0;
    hsa_cp02h = '0;
    for (int j = 0; j < NS; j++) begin
      hr_cp02h  = hr_cp02h  | ({WR{hpa_cp02h[j]}} & sr_cp02h[j*WR +: WR]);
      hsa_cp02h = hsa_cp02h | ({AW{hpa_cp02h[j]}} & sa_cp02h[j*AW +: AW]);
    end
  end
  assign hm_cp02h = |(hpa_cp02h & pm_cp02h);
  logic [AW-1:0] ha_cp02h;
  assign ha_cp02h = ee_cp02h ? raddr(cpp_cp01h, rpr_cp01h) :
                    hm_cp02h ? raddr(cmp_cp02h, hr_cp02h) : hsa_cp02h;
  // A bank accessed last cycle is busy now (the macro's every-other-cycle).
  logic go_cp02h;
`ifdef CCV_MUT_ENG_NO_BUSY
  assign go_cp02h = hk_cp02h;
`elsif CCV_MUT_ENG_Q2_LATE
  assign go_cp02h = hk_cp02h & !(|(hp_cp02h & pm_cp02h)) & !bz_cp02h[hb_cp02h];
`else
  assign go_cp02h = hk_cp02h & !bz_cp02h[hb_cp02h];
`endif
  logic [NB-1:0] gob_cp02h;
  assign gob_cp02h = {(go_cp02h & hb_cp02h) | (ee_cp02h & eb_cp01h),
                       (go_cp02h & !hb_cp02h) | (ee_cp02h & !eb_cp01h)};
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) bz_cp02h <= '0;
    else          bz_cp02h <= gob_cp02h;
  end

  // The SRAM ports: the head's encoded row to every instance of its bank.
  logic [NSL*SW-1:0] wd0_cp02h, wd1_cp02h;
  always_comb begin
    wd0_cp02h = '0;
    wd1_cp02h = '0;
    for (int j = 0; j < NS; j++) begin
      wd0_cp02h = wd0_cp02h | ({NSL*SW{hpb0_cp02h[j]}} & sd_cp02h[j*NSL*SW +: NSL*SW]);
      wd1_cp02h = wd1_cp02h | ({NSL*SW{hpb1_cp02h[j]}} & sd_cp02h[j*NSL*SW +: NSL*SW]);
    end
  end
  for (genvar b = 0; b < NB; b++) begin : g_bank
    for (genvar i = 0; i < NSL; i++) begin : g_inst
      assign sce_cp02h[b*NSL + i] = gob_cp02h[b];
      assign swe_cp02h[b*NSL + i] = gob_cp02h[b];
      assign sad_cp02h[(b*NSL + i)*AW +: AW] = ha_cp02h;
      assign swd_cp02h[(b*NSL + i)*SW +: SW] = ee_cp02h ? enc_cp01h[i*SW +: SW] :
                                               (b == 0) ? wd0_cp02h[i*SW +: SW] : wd1_cp02h[i*SW +: SW];
    end
  end

  // ---- The slots and their pointers ---------------------------------------
  logic [NS-1:0] pop_cp02h;          // the head written now
  assign pop_cp02h = hp_cp02h & {NS{go_cp02h}};
  // Q2's mark: as a direction-0 command lands, its warp's slots not placed,
  // the one landing with it included.
  logic [NS-1:0] pmn_cp02h;
  for (genvar j = 0; j < NS; j++) begin : g_pm
    // (Each side compared alone: a mux of the landing's warp and the
    // slot's would be the slot's D, and Yosys would merge the two.)
    logic ml_cp02h, ms_cp02h;        // landing, or held, its warp's, not placed
    assign ml_cp02h = !rph_cp02h & (rpw_cp01h == cpw_cp01h);
    assign ms_cp02h = sv_cp02h[j] & !sk_cp02h[j] & (sw_cp02h[j*WW +: WW] == cpw_cp01h);
    assign pmn_cp02h[j] = c0_cp01h & (ld_cp02h[j] ? ml_cp02h : ms_cp02h);
  end
  // Each slot's place known, and its bank: at the landing, from the table
  // or the capture; as Q2 marks it, from the command on the wire.
  // Q2's bank is flopped from the wire every cycle (pb, read only under
  // the mark), and kept in sb from the cycle after.
  logic [NS-1:0] skn_cp02h, pbn_cp02h;
  for (genvar j = 0; j < NS; j++) begin : g_sk
    assign skn_cp02h[j] = (ld_cp02h[j] ? rph_cp02h : sk_cp02h[j] & !pop_cp02h[j]) | pmn_cp02h[j];
    assign pbn_cp02h[j] = ld_cp02h[j] ? rbank(cpp_cp01h, rpr_cp01h) :
                                        rbank(cpp_cp01h, sr_cp02h[j*WR +: WR]);
  end
  logic wp_en_cp01h, hp_en_cp02h;
  assign wp_en_cp01h = rl_cp01h & !ee_cp02h;
  assign hp_en_cp02h = go_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) begin
      sv_cp02h <= '0;
      sk_cp02h <= '0;
      pm_cp02h <= '0;
    end else begin
      sv_cp02h <= (sv_cp02h & ~pop_cp02h) | ld_cp02h;
      sk_cp02h <= skn_cp02h;
      pm_cp02h <= pmn_cp02h;
    end
  end
  always_ff @(posedge pca_core_clk) begin
    pb_cp02h <= pbn_cp02h;
  end
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h)         wp_cp02h <= NS'(1);
    else if (wp_en_cp01h) wp_cp02h <= {wp_cp02h[NS-2:0], wp_cp02h[NS-1]};
  end
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) begin
      hp_cp02h   <= NS'(1);
      hpb0_cp02h <= NS'(1);
      hpb1_cp02h <= NS'(1);
      hpa_cp02h  <= NS'(1);
    end else if (hp_en_cp02h) begin
      hp_cp02h   <= {hp_cp02h[NS-2:0], hp_cp02h[NS-1]};
      hpb0_cp02h <= {hpb0_cp02h[NS-2:0], hpb0_cp02h[NS-1]};
      hpb1_cp02h <= {hpb1_cp02h[NS-2:0], hpb1_cp02h[NS-1]};
      hpa_cp02h  <= {hpa_cp02h[NS-2:0], hpa_cp02h[NS-1]};
    end
  end
  for (genvar j = 0; j < NS; j++) begin : g_slot
    // The row: its data, warp and row behind its landing.
    logic sd_en_cp02h;
    assign sd_en_cp02h = ld_cp02h[j];
    always_ff @(posedge pca_core_clk) begin
      if (sd_en_cp02h) begin
        sd_cp02h[j*NSL*SW +: NSL*SW] <= enc_cp01h;
        sw_cp02h[j*WW +: WW]         <= rpw_cp01h;
        sr_cp02h[j*WR +: WR]         <= rpr_cp01h;
      end
    end
    // The address: at the landing, or from the capture after Q2's mark.
    logic sa_en_cp02h;
    assign sa_en_cp02h = ld_cp02h[j] | pm_cp02h[j];
    always_ff @(posedge pca_core_clk) begin
      if (sa_en_cp02h) begin
        sa_cp02h[j*AW +: AW] <= ld_cp02h[j] ? raddr(rpp_cp02h, rpr_cp01h) :
                                              raddr(cmp_cp02h, sr_cp02h[j*WR +: WR]);
        sb_cp02h[j]          <= ld_cp02h[j] ? rbank(rpp_cp02h, rpr_cp01h) : pb_cp02h[j];
      end
    end
  end

  // ---- ccv_rcu_pca_mig's credit: released at the write ---------------------
  logic rcr_n_cp03h;
  ccv_common_cr_dst #(
    .FLOPPED (0),
    .PULSE   (0),
    .DEPTH   (NS),
    .WIDTH   (1),
    .REL_MAX (1)
  ) u_rcr (
    .clk       (pca_core_clk),
    .rst_n     (rstd_cr02h_n),
    .valid_in  (1'b0),
`ifdef CCV_MUT_ENG_CREDIT_AT_LAND
    .land_rel  (rl_cp01h),
    .land_hold (1'b0),
    .rel_n     (1'b0),
`else
    .land_rel  (1'b0),
    .land_hold (rl_cp01h),
    .rel_n     (go_cp02h | ee_cp02h),
`endif
    .credit_o  (rcr_cp03h),
    .credit_n  (rcr_n_cp03h)
  );

  // ---- Assertions --------------------------------------------------------
  // A row lands only in a free slot (RCU holds a credit for it).
  `CCV_ASSERT(eng_rx_free, !(rl_cp01h && |(wp_cp02h & sv_cp02h)))
  // Q2's mark is only on a held slot, its place now known.
  `CCV_ASSERT(eng_mark_held, !(|(pm_cp02h & ~(sv_cp02h & sk_cp02h))))
  // A slot's place is known only while it holds a row.
  `CCV_ASSERT(eng_known_held, !(|(sk_cp02h & ~sv_cp02h)))
  // The macro: no bank accessed two cycles running.
  `CCV_ASSERT(eng_bank_rest, !(|(gob_cp02h & bz_cp02h)))

endmodule
`undef CCV_CLK
`undef CCV_RST
