//===-- pca_div.sv - PCA's divergence-state write side ---------------------===//
//
// Spec: docs/design-snapshots/pca-spec.md (live: CCV per-block architecture
//       specs, PCA tab); docs/pca-rtl-partition.md, pca_div; WA re:PI-18,
//       WA rev 157: (C), one landing capture at CCV_CREDIT_DEPTH, the write
//       or the drop at L+1 and the credit then (R10), resting on E14; Q8's
//       revision (WA rev 153, PI rev 38).
// Model: sim/pca/pca_core.cpp, takeDiv(), takeCmd()'s direction 0,
//       takeKill()'s map and dead mask.
//
// What it holds: the landing capture of ccv_fet_pca_mig (the state's 1,056
// bits, its warp binary and one-hot), the command and kill captures, a
// direction-0 place table (a valid and a place per warp, its own copy of
// pca_eng's map) and a dead mask (its own copy). It drives every RF's write
// port, fet_pca_mig's credit and div_in to pca_eng; pca_eng mirrors the
// command and kill captures itself; its busy flop (dbz) covers only this
// module's own work, for pca_eng's quiescent term.
//
// Timing, in the state's cycles: its valid leads at L-1 (stage 00), its
// payload lands at L (01) and is captured at L's edge (02). In L+1 the
// decision reads the capture and the table: a warp with an open demotion
// is written to the RF (we, waddr = its place, wdata = the capture, sampled
// by the RF's own input register at L+1's edge); any other is dropped. The
// credit is high in L+1, a flop of the lead's capture: every state is
// written or dropped at L+1, never held (R10 at (C)). div_in is high in
// L+2 (03) for a written warp (R7), unless its kill's mask lands with the
// write.
//
// E14 (WA re:PI-14 (2)): a demotion's command lands no later than its state
// (L). A command landing at C is captured at C's edge and enters the table
// at C+1's edge, so the decision at L+1 reads the table for C < L and the
// command capture for C = L. A kill's mask (a cycle after kill_valid) is
// handled the same way: a mask landing at L or before drops the state, one
// at L+1 finds it written, as the model's kill after the take does (WA
// re:PI-18 (2) (ii), PI rev 39). Within one cycle the model's order holds:
// the kill, then the command, then the state.
//
// Q8: valid[w] is set by a direction-0 command and cleared when this module
// writes or drops w's state, or by w's kill; direction-1 commands are
// ignored. The dead mask is set by a kill and cleared by a direction-0
// command. Under E14 a dropped state's warp is dead (div_e14 below).
//
// Clock gating: the capture is one gate (its lead); the command's and the
// kill's fields one each (their leads); the table and the dead mask in
// groups of eight warps, each enabled only when one of its bits changes,
// from this module's own flops (CG-5). The lead captures, the reset, the
// capture valid, the credit and div_in are ungated, within the 2%.
//
// Reset: rst_n is flopped twice (RST-1). Not reset: the captures' data and
// the places, read only under their valids.
//
// Mutation controls (never defined by a unit or an ngd run): CCV_MUT_DIV_NO
// _CLEAR keeps valid at the write; CCV_MUT_DIV_DROP_KEEPS_CREDIT returns no
// credit for a dropped state.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_interfaces.svh"
`define CCV_CLK pca_core_clk
`define CCV_RST rst_r02h
module pca_div #(
  localparam int NW  = ccv_params_pkg::CCV_WARP_CONTEXTS,   // warps, 32
  localparam int WW  = ccv_params_pkg::CCV_W_WARP_ID,       // 5
  localparam int WP  = ccv_params_pkg::CCV_W_PCA_PLACE,     // 5
  // ccv_fet_pca_mig_t's and ccv_rau_pca_mig_t's widths, field by field
  // (Yosys's reader takes no $bits of a type); the bench, which packs the
  // warp into the top bits of each, holds them to the typedefs.
  localparam int WD  = ccv_params_pkg::CCV_W_WARP_ID
                     + ccv_params_pkg::CCV_WARP_LANES * ccv_params_pkg::CCV_W_LANE_PC
                     + ccv_params_pkg::CCV_W_PC_UPPER + ccv_params_pkg::CCV_W_FAIR_PTR
                     + ccv_prov_pkg::CCV_W_FAIR_CNT + ccv_params_pkg::CCV_W_LANE_MASK,   // 1,056
  localparam int WC  = WW + 1 + WP,                         // 11: warp, direction, place
  localparam int RFW = 212,                                 // an RF's word (the partition)
  localparam int NRF = (WD + RFW - 1) / RFW,                // 5 RFs
  localparam int GW  = 8,                                   // warps per table and dead group
  localparam int NG  = NW / GW                              // 4 groups
) (
  input  logic                 pca_core_clk,
  input  logic                 rst_n,
  // ccv_fet_pca_mig: the lead valid on the wire, the payload a cycle after.
  input  logic                 fv_cp00h,
  input  logic [WD-1:0]        fp_cp01h,
  // ccv_rau_pca_mig by wire beside pca_eng (whose credit it is).
  input  logic                 cv_cp00h,
  input  logic [WC-1:0]        cp_cp01h,
  // The kill by wire: kill_valid, then the mask a cycle after.
  input  logic                 kv_cp00h,
  input  logic [NW-1:0]        km_cp01h,
  input  logic [1:0]           ke_cp01h,     // kill_epoch, held by RAU until the next kill
  // ccv_fet_pca_mig's credit, a flop.
  output logic                 fcr_cp02h,
  // Every RF's write port, sampled at L+1's edge by the RF.
  output logic [NRF-1:0]       rwe_cp02h,
  output logic [NRF*WP-1:0]    rwa_cp02h,
  output logic [NRF*RFW-1:0]   rwd_cp02h,
  // div_in to pca_eng: the warp written at L+1, high in L+2.
  output logic                 dinv_cp03h,
  output logic [WW-1:0]        dinw_cp03h,
  output logic [NW-1:0]        dinh_cp03h,   // dinw one-hot (pca_eng's same-cycle pick)
  // Busy, to pca_eng's quiescent term: this module's work a cycle on.
  output logic                 dbz_cp03h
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
  logic fl_cp01h, cl_cp01h, kl_cp01h;
  logic kd_cp01h;                    // a kill seen by its epoch (below)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) begin
      fl_cp01h  <= 1'b0;
      cl_cp01h  <= 1'b0;
      kl_cp01h  <= 1'b0;
    end else begin
      fl_cp01h  <= fv_cp00h;
      cl_cp01h  <= cv_cp00h;
      kl_cp01h  <= kv_cp00h | kd_cp01h;
    end
  end

  // ---- The state's capture (L's edge) -----------------------------------
  // cd drives only wdata; cw and coh are the decision's copies of its warp.
  logic [WD-1:0] cd_cp02h;
  logic [WW-1:0] cw_cp02h;
  logic [NW-1:0] coh_cp02h;
  logic [WW-1:0] fpw_cp01h;
  assign fpw_cp01h = fp_cp01h[WD-1 -: WW];
  logic cap_en_cp01h;
  assign cap_en_cp01h = fl_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (cap_en_cp01h) begin
      cd_cp02h  <= fp_cp01h;
      cw_cp02h  <= fpw_cp01h;
      coh_cp02h <= NW'(1) << fpw_cp01h;
    end
  end
  logic cs_cp02h;
  (* keep *) logic csh_cp02h;   // cs's copy for dinh's enable (its own fanout tree)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) begin
      cs_cp02h  <= 1'b0;
      csh_cp02h <= 1'b0;
    end else begin
      cs_cp02h  <= fl_cp01h;
      csh_cp02h <= fl_cp01h;
    end
  end

  // ---- The command's capture: direction 0 only --------------------------
  logic [WW-1:0] cpw_cp01h;
  assign cpw_cp01h = cp_cp01h[WC-1 -: WW];
  logic          cpd_cp01h;
  assign cpd_cp01h = cp_cp01h[WP];
  logic [WP-1:0] cpp_cp01h;
  assign cpp_cp01h = cp_cp01h[WP-1:0];
  logic          cmv_cp02h;
  logic [WW-1:0] cmw_cp02h;
  logic [WP-1:0] cmp_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) cmv_cp02h <= 1'b0;
    else          cmv_cp02h <= cl_cp01h & !cpd_cp01h;
  end
  logic cmd_en_cp01h;
  assign cmd_en_cp01h = cl_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (cmd_en_cp01h) begin
      cmw_cp02h <= cpw_cp01h;
      cmp_cp02h <= cpp_cp01h;
    end
  end

  // ---- The kill's capture: the mask, in its own cycle --------------------
  logic          kmv_cp02h;
  logic [NW-1:0] kmm_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) kmv_cp02h <= 1'b0;
    else          kmv_cp02h <= kl_cp01h;
  end
  logic kmm_en_cp01h;
  assign kmm_en_cp01h = kl_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (kmm_en_cp01h) kmm_cp02h <= km_cp01h;
  end

  // ---- The kill's epoch: a kill_valid the gated clock missed --------------
  // The spec's gated receiver: a kill is taken by kill_epoch differing from
  // the last one taken. RAU holds the mask and the epoch from kill_valid's
  // next cycle to the next kill, and PCA's wake ORs kill_valid, so a
  // kill_valid on a gated edge is taken at the first edge after, its lead a
  // cycle late (pca_eng does the same with its own copy).
  logic [1:0] kde_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h)          kde_cp02h <= 2'd0;
    else if (kmm_en_cp01h) kde_cp02h <= ke_cp01h;
  end
`ifdef CCV_MUT_DIV_KILL_NO_EPOCH
  assign kd_cp01h = 1'b0;
`else
  assign kd_cp01h = (ke_cp01h != kde_cp02h) & !kl_cp01h;
`endif

  // ---- The decision at L+1 ----------------------------------------------
  logic [NW-1:0]    tv_cp02h;        // the table's valids: an open demotion
  logic [NW*WP-1:0] tp_cp02h;        // and its place
  logic [NW-1:0]    dd_cp02h;        // the dead mask
  logic same_cp02h;
  assign same_cp02h = cmw_cp02h == cw_cp02h;
  logic chit_cp02h;                  // its command, landed with it
  assign chit_cp02h = cmv_cp02h & same_cp02h;
  logic khit_cp02h;    // a kill, landed with it
  assign khit_cp02h = kmv_cp02h & |(kmm_cp02h & coh_cp02h);
  logic tvh_cp02h;
  assign tvh_cp02h = |(tv_cp02h & coh_cp02h);
  logic [WP-1:0] tph_cp02h;
  always_comb begin
    tph_cp02h = '0;
    for (int w = 0; w < NW; w++)
      tph_cp02h = tph_cp02h | ({WP{coh_cp02h[w]}} & tp_cp02h[w*WP +: WP]);
  end
  // The model's order in one cycle: the kill, then the command.
  logic open_cp02h;
  assign open_cp02h = (tvh_cp02h & !khit_cp02h) | chit_cp02h;
  logic we_cp02h;
  assign we_cp02h = cs_cp02h & open_cp02h;
  logic drop_cp02h;
  assign drop_cp02h = cs_cp02h & !open_cp02h;
  logic [WP-1:0] wa_cp02h;
  assign wa_cp02h = chit_cp02h ? cmp_cp02h : tph_cp02h;
  assign rwe_cp02h = {NRF{we_cp02h}};
  assign rwa_cp02h = {NRF{wa_cp02h}};
  assign rwd_cp02h = {{(NRF * RFW - WD){1'b0}}, cd_cp02h};

  // ---- The table and the dead mask, eight warps a group ------------------
  // set: a direction-0 command, unless its state lands with it and takes it
  // at once; clear: the write or drop of a state its command did not bring
  // in the same cycle, or a kill of a valid warp.
`ifdef CCV_MUT_DIV_NO_CLEAR
  logic wclr_cp02h;
  assign wclr_cp02h = 1'b0;
`else
  logic wclr_cp02h;
  assign wclr_cp02h = cs_cp02h & !chit_cp02h;
`endif
  logic set_cp02h;
  assign set_cp02h = cmv_cp02h & !(cs_cp02h & same_cp02h);
  for (genvar g = 0; g < NG; g++) begin : g_grp
    logic [GW-1:0] cdec_cp02h;
    assign cdec_cp02h = (GW'(1) << cmw_cp02h[2:0]) &
                               {GW{cmw_cp02h[WW-1:3] == (WW - 3)'(g)}};
    logic [GW-1:0] wdec_cp02h;
    assign wdec_cp02h = (GW'(1) << cw_cp02h[2:0]) &
                               {GW{cw_cp02h[WW-1:3] == (WW - 3)'(g)}};
    logic [GW-1:0] tvg_cp02h;
    assign tvg_cp02h = tv_cp02h[g*GW +: GW];
    logic [GW-1:0] ddg_cp02h;
    assign ddg_cp02h = dd_cp02h[g*GW +: GW];
    logic [GW-1:0] kmg_cp02h;
    assign kmg_cp02h = kmm_cp02h[g*GW +: GW] & {GW{kmv_cp02h}};
    logic [GW-1:0] sg_cp02h;
    assign sg_cp02h = cdec_cp02h & {GW{set_cp02h}};
    logic [GW-1:0] cg_cp02h;
    assign cg_cp02h = wdec_cp02h & {GW{wclr_cp02h}};
    logic [GW-1:0] cdg_cp02h;
    assign cdg_cp02h = cdec_cp02h & {GW{cmv_cp02h}};
    logic t_en_cp02h;
    assign t_en_cp02h = (|sg_cp02h) | (|cg_cp02h) | (|(kmg_cp02h & tvg_cp02h));
    logic d_en_cp02h;
    assign d_en_cp02h = (|(kmg_cp02h & ~ddg_cp02h)) | (|(cdg_cp02h & ddg_cp02h));
    always_ff @(posedge pca_core_clk) begin
      if (rst_r02h)        tv_cp02h[g*GW +: GW] <= '0;
      else if (t_en_cp02h) tv_cp02h[g*GW +: GW] <= ((tvg_cp02h & ~kmg_cp02h) | sg_cp02h) & ~cg_cp02h;
    end
    // The group's places ride its table enable whole (one 48-flop gate): a
    // set warp takes the command's place, the rest keep theirs, AND-OR on D
    // (docs/rtl-coding-style.md, "A field held inside a group"), so Yosys
    // infers no per-warp enable.
    logic [GW*WP-1:0] tpn_cp02h;
    always_comb begin
      for (int i = 0; i < GW; i++)
        tpn_cp02h[i*WP +: WP] = ({WP{sg_cp02h[i]}} & cmp_cp02h) |
                                ({WP{!sg_cp02h[i]}} & tp_cp02h[(g*GW + i)*WP +: WP]);
    end
    always_ff @(posedge pca_core_clk) begin
      if (t_en_cp02h) tp_cp02h[g*GW*WP +: GW*WP] <= tpn_cp02h;
    end
    always_ff @(posedge pca_core_clk) begin
      if (rst_r02h)        dd_cp02h[g*GW +: GW] <= '0;
      else if (d_en_cp02h) dd_cp02h[g*GW +: GW] <= (ddg_cp02h | kmg_cp02h) & ~cdg_cp02h;
    end
  end

  // ---- fet_pca_mig's credit: every state released at L+1 -----------------
  logic cr_cp02h;
  ccv_common_cr_dst #(
    .FLOPPED (0),
    .DEPTH   (ccv_params_pkg::CCV_CREDIT_DEPTH),
    .WIDTH   (1),
    .PULSE   (1)
  ) u_fcr (
    .clk       (pca_core_clk),
    .rst_n     (rstd_cr02h_n),
    .valid_in  (fl_cp01h),
    .land_rel  (1'b0),
    .land_hold (1'b0),
    .rel_n     ('0),
    .credit_o  (cr_cp02h),
    .credit_n  ()
  );
`ifdef CCV_MUT_DIV_DROP_KEEPS_CREDIT
  assign fcr_cp02h = cr_cp02h & !drop_cp02h;
`else
  assign fcr_cp02h = cr_cp02h;
`endif

  // ---- div_in (R7): L+2, not for a warp whose mask lands with the write ---
  logic kwr_cp02h;
  assign kwr_cp02h = kl_cp01h & |(km_cp01h & coh_cp02h);
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) dinv_cp03h <= 1'b0;
    else          dinv_cp03h <= we_cp02h & !kwr_cp02h;
  end
  always_ff @(posedge pca_core_clk) begin
    dinw_cp03h <= cw_cp02h;
  end
  // One-hot beside it, loaded with each state captured (a write is one), so
  // its enable is a flop (CG-5, within 8 NGD at 32 loads); valid only with
  // dinv.
  logic dinh_en_cp02h;
  assign dinh_en_cp02h = csh_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (dinh_en_cp02h) dinh_cp03h <= coh_cp02h;
  end

  // ---- Busy, to pca_eng's quiescent term ---------------------------------
  // High a cycle after any of this module's work: a lead on the wire, a
  // capture, the decision, the epoch's missed kill. pca_eng ORs it with the
  // leads themselves and div_in, which carries the write on, so the level
  // runs unbroken from a lead to the last flop it moves; the table and the
  // dead mask move only with these.
  (* keep *) logic dbz_q_cp03h;   // drives a block output (NGD-7)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r02h) dbz_q_cp03h <= 1'b0;
    else          dbz_q_cp03h <= fv_cp00h | cv_cp00h | kv_cp00h | fl_cp01h | cl_cp01h | kl_cp01h |
                                 kd_cp01h | cs_cp02h | cmv_cp02h | kmv_cp02h;
  end
  assign dbz_cp03h = dbz_q_cp03h;

  // ---- Assertions --------------------------------------------------------
  logic ddh_cp02h;
  assign ddh_cp02h = |(dd_cp02h & coh_cp02h);
  logic dead_cp02h;
  assign dead_cp02h = (ddh_cp02h | khit_cp02h) & !chit_cp02h;
  // E14: a state is dropped only for a dead warp, never for want of its
  // command (WA re:PI-14 (2); control_pca_div_ahead in the model).
  `CCV_ASSERT(div_e14, !(drop_cp02h && !dead_cp02h))
  // Q8: one open demotion a warp; no state for a warp with none.
  // (A kill of the warp in the command's own cycle comes first.)
  `CCV_ASSERT(div_cmd_on_open, !(cmv_cp02h && |(tv_cp02h & ~(kmm_cp02h & {NW{kmv_cp02h}}) & (NW'(1) << cmw_cp02h))))
  // R10 at (C): the credit is the release, one a cycle, at L+1.
  `CCV_ASSERT(div_credit_at_release, fcr_cp02h == cs_cp02h)
  // A written warp is not dead.
  `CCV_ASSERT(div_write_live, !(we_cp02h && dead_cp02h))

endmodule
`undef CCV_CLK
`undef CCV_RST
