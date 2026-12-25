//===-- rau_admit.sv - RAU admission: grid order, search, CTA slots, zero --===//
//
// Spec: docs/design-snapshots/rau-spec.md (live: CCV per-block architecture
//       specs, RAU tab): RTL partition (Phase 2), rau_admit's row, its
//       stage-table rows (C7, C13, SPM) and the port budgets (WA-33; WA revs
//       99-101, 103, 107; RAU tab revs 160-167); Flows, Admission; States,
//       the CTA slot. WA's rulings on WI-46, WI-47, WI-50 (b), WI-51 (acc_ld);
//       WI-52 (asked: no search start the cycle after a cfg kill_req).
// Model: sim/rau/rau_core.cpp, search(), stepSearch(), admit(), decideZero(),
//       takeZeroDone(), takeDrain(), the order's push in cycle() and its
//       removals in takeCfg() and startKill(), resourceFree() (C8).
//
// What it holds: the grid order (an in-order bit and an age matrix per grid
// entry), per entry the CTA counters (first ctaid, CTA count, live CTAs,
// exhausted) and a copy of the shape; the head's shape, its ctaid counter
// and CTAs left, and the C7 thermometer of its barrier count, all written at
// the edge the head changes; the search (its cycle count, the finders'
// registered picks, the SPM candidate's fit); the CTA slots (state, grid,
// ctaid, SPM interval, barrier run, warps, the age matrix); the barrier
// map; the zero FIFO and the spm_zero sender; C8's resource-free and
// search-failed flags; and 6 counters (ocnt 1-6).
//
// Timing, in the model's cycles. State flops hold M(t) during t; a cycle's
// takes and decisions are its next-state logic.
// - The order. rau_intake's acc_ld leads acc_v by a cycle (WI-51); its
//   capture enables the entry's write at the end of acc_v's cycle t (the
//   model's push), acc_v and the same-cycle fault or machine check's drop
//   as data; a lead with no acc_v writes nothing. A cfg kill_req removes its
//   entry at the take (takeCfg); rau_admit sees the entry a cycle later in
//   rau_kill's kph, so it removes it then and no search starts in that cycle
//   (WI-52). A fault or machine check clears the order at its start; no
//   search starts while it runs, and the order is cleared from the capture
//   of kv a cycle later.
// - The search's first cycle is its start (j = 1, the find cycle): the C7
//   finder, C13's first stage and SPM's first candidate read the head's flops
//   and run whenever a start could come, their results captured as the
//   search's. C13's second stage runs at j = 2, registered by j = 3; the
//   barrier run mask is registered at j = 2. j = 9 confirms: the picks still
//   free, a free slot, SPM found; an abort on anything that may kill or stop
//   launches at t's end (WI-50 (b): rau_admit's own cfg, status and mig_done
//   captures and rau_kill's kmay flop); an admission whose sends pend
//   (rau_ctx's level) holds the search at j = 9.
// - C8. res_free and search_failed are read as their flops OR the releases
//   that cross from rau_ctx and rau_kill a cycle late (the model's events of
//   the cycle before). A start clears res_free, and an event of the start's
//   takes sets it again; the intake's push of the start's cycle does not
//   (the model's push runs before the start's post).
//
// Clock gating (CG-5). Every enable is a decode of this module's flops: the
// lead captures (acc_ld, cfg, zero_done), the search count, the head's
// non-empty order and its flags, the slots' states. Inputs are data only.
//
// Reset: rst_n flopped twice, the second stage a kept copy per group (RST-2).
// Not reset: the per-entry and per-slot fields (read only under their
// state), the age matrices (written at each insert), the search's picks.
//
// The reference is sim/rau/rau_core.cpp; test/rau/admit_tb.cpp holds this
// module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK rau_core_clk
`define CCV_RST rst_r02h
module rau_admit #(
  parameter int CR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH,       // spm_zero's credits
  parameter     CR_AVAIL = "REG",
  localparam int NG  = ccv_prov_pkg::CCV_P_GRID_ENTRIES,           // grid entries, 8
  localparam int NS  = ccv_prov_pkg::CCV_P_MAX_CTA,                // CTA slots, 8
  localparam int NW  = ccv_params_pkg::CCV_WARP_CONTEXTS,          // contexts, 32
  localparam int NB  = ccv_params_pkg::CCV_BARRIER_ENTRIES,        // barriers, 64
  localparam int SL  = ccv_prov_pkg::CCV_P_RAU_SEARCH_LEN,         // 9
  localparam int WGE = $clog2(NG),                                 // 3
  localparam int WSL = $clog2(NS),                                 // 3
  localparam int WCT = ccv_params_pkg::CCV_W_CTAID,                // 32
  localparam int WSA = ccv_params_pkg::CCV_W_SPM_ADDR,             // 17
  localparam int NGR = ccv_params_pkg::CCV_SPM_BYTES / 128,        // granules, 1,024
  localparam int WGR = $clog2(NGR) + 1,                            // 11: a count or a limit
  localparam int WGB = $clog2(NGR),                                // 10: a base
  localparam int WBC = 5,                                          // barriers per CTA
  localparam int BMAX = 1 << ccv_params_pkg::CCV_W_BAR_ID,         // 16
  localparam int WBB = $clog2(NB),                                 // 6
  localparam int WW  = 6,                                          // warps per CTA
  localparam int WSC = $clog2(SL + 1),                             // 4
  localparam int NCN = 6                                           // counters, ocnt 1-6
) (
  input  logic                 rau_core_clk,
  input  logic                 rst_n,
  // ccv_cru_rau_cfg (beside rau_intake and rau_kill)
  input  logic                 cfgv_ca00h,
  input  logic                 le_ca01h,       // launch_enable
  input  logic                 kreq_ca01h,     // kill_req
  // ccv_ooe_rau_status's fault_taken and ccv_pca_rau_mig_done's ue (WI-50)
  input  logic                 stv_ca00h,
  input  logic                 ft_ca01h,
  input  logic                 mdv_ca00h,
  input  logic                 ue_ca01h,
  // rau_intake's accepted port (WI-46, WI-51)
  input  logic                 acc_ld_ca00h,   // a cycle ahead of acc_v (a superset)
  input  logic                 acc_v_ca01h,
  input  logic [WGE-1:0]       acc_e_ca01h,
  input  logic [WW-1:0]        acc_w_ca01h,
  input  logic [WGR-1:0]       acc_gran_ca01h,
  input  logic [WBC-1:0]       acc_bar_ca01h,
  input  logic [WCT-1:0]       acc_cnt_ca01h,
  input  logic                 acc_nz_ca01h,   // cta_count != 0, from intake's flop (WI-53 R5)
  input  logic [WCT-1:0]       acc_first_ca01h,
  // rau_kill's flops
  input  logic                 kv_ca01h,
  input  logic [2:0]           kkind_ca01h,
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic                 hk0_ca01h,      // read by none here: a host kill left the order at its take (WI-52)
  input  logic [NG:0]          kph_ca01h,      // [NG], the staged grid, is rau_intake's
  /* verilator lint_on UNUSEDSIGNAL */
  input  logic                 kwait_ca01h,
  input  logic                 kend_ca01h,     // a kill ended in the cycle before (C8)
  input  logic                 dead_ca01h,
  input  logic                 kmay_ca01h,     // a kill may start at this cycle's end (WI-50)
  input  logic                 cclr_v_ca01h,
  input  logic [3:0]           cclr_i_ca01h,
  // rau_ctx's flops (0 / 15, 0 / 12)
  input  logic [NW-1:0]        cfree_ca01h,    // the context free map
  input  logic                 sfv_ca01h,      // a CTA's syu_alloc free went out in the cycle before
  input  logic [WSL-1:0]       sfs_ca01h,      // its slot
  input  logic                 rf_ca01h,       // another resource-free of the cycle before (a context's free)
  input  logic                 apend_ca01h,    // an admission's sends pend
  input  logic [NS-1:0]        sret_ca01h,     // the slot's last warp is gone (retiring)
  input  logic [NS-1:0]        crd_ca01h,      // the slot's drain bit is readable
  input  logic [NS-1:0]        crl_ca01h,      // crd's lead: crd may rise at this cycle's end (the drain's gate)
  // ccv_spm_rau_zero_done and ccv_miu_rau_drain
  input  logic                 zdv_ca00h,
  input  logic                 dlv_ca00h,
  input  logic [NS-1:0]        dl_ca01h,       // drained_slots
  // ccv_rau_spm_zero
  input  logic                 zcr_ca01h,      // its credit
  output logic                 zv_ca02h,
  output logic                 zwk_ca02h,      // its wake: A | rau_intake's I (WA re:WI-108)
  output logic                 zd_cr_ca01h,    // ccv_spm_rau_zero_done's credit, at landing (WI-106 (i))
  output logic                 zd_sl_ca01h,    // its stall: constant 0
  // the sibling levels (WA re:WI-108)
  output logic                 alv_ca02h,      // A, a (* keep *) copy holding the level: a zero queued, sending or pending
  input  logic                 ilv_ca01h,      // rau_intake's I | a grid staging
  output logic [2*WSA-1:0]     zp_ca03h,       // {spm_limit, spm_base}, a cycle after valid
  // to rau_ctx (adm_v and slot 0 / 12; the rest 0 / 2)
  output logic                 adm_v_ca02h,
  output logic [WSL-1:0]       adm_s_ca02h,
  output logic [NW-1:0]        adm_m_ca02h,    // the CTA's contexts
  output logic [NW*5-1:0]      adm_wk_ca02h,   // each admitted context's warp_in_cta: its rank in adm_m
  output logic [WGE-1:0]       adm_g_ca02h,
  output logic [NG-1:0]        msel_ca02h,     // the admitted grid, one-hot, for miu_cta (0 / 12; WA re:WI-61 Q2)
  output logic [WCT-1:0]       adm_ct_ca02h,
  output logic [WGB-1:0]       adm_sb_ca02h,   // SPM base, granules
  output logic [WGR-1:0]       adm_sl_ca02h,   // SPM limit, granules
  output logic [WBB-1:0]       adm_bb_ca02h,
  output logic [WBC-1:0]       adm_bc_ca02h,
  output logic [WW-1:0]        adm_w_ca02h,
  output logic [NS*NS-1:0]     syg_ca02h,      // younger[s][u]: slot u is younger than s
  // to rau_intake (0 / 12)
  output logic [NG-1:0]        exh_ca02h,
  output logic [NG-1:0]        nol_ca02h,
  // to rau_kill (0 / 20, 0 / 6)
  output logic [NS-1:0]        slive_ca02h,
  output logic [NS*WCT-1:0]    sctaid_ca02h,
  output logic [NCN*32-1:0]    ocnt_ca02h
);

  // ---- Reset (RST-1, RST-2) ------------------------------------------------
  logic rst_cr01h_n;
  (* keep *) logic rsts_cr02h_n;   // order, search, slots, captures
  (* keep *) logic rsto_cr02h_n;   // outputs, the spm_zero end, counters
  always_ff @(posedge rau_core_clk) begin
    rst_cr01h_n  <= rst_n;
    rsts_cr02h_n <= rst_cr01h_n;
    rsto_cr02h_n <= rst_cr01h_n;
  end
  logic rst_r02h;
  assign rst_r02h = !rsts_cr02h_n;
  logic o_rst_r02h;
  assign o_rst_r02h = !rsto_cr02h_n;

  // ---- Lead captures (1 flop each, ungated; WA-33, WI-51) -------------------
  logic cfgc_ca01h, stc_ca01h, mdc_ca01h, aldc_ca01h, zdc_ca01h, dlc_ca01h;
  logic kqc_q_ca02h, kfc_q_ca02h, ccc_q_ca02h;
  logic [3:0] cci_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      cfgc_ca01h  <= 1'b0;
      stc_ca01h   <= 1'b0;
      mdc_ca01h   <= 1'b0;
      zdc_ca01h   <= 1'b0;
      dlc_ca01h   <= 1'b0;
      kqc_q_ca02h <= 1'b0;
      kfc_q_ca02h <= 1'b0;
      ccc_q_ca02h <= 1'b0;
    end else begin
      cfgc_ca01h  <= cfgv_ca00h;
      stc_ca01h   <= stv_ca00h;
      mdc_ca01h   <= mdv_ca00h;
      zdc_ca01h   <= zdv_ca00h;
      dlc_ca01h   <= dlv_ca00h;
      // A cfg kill_req was taken (WI-52); a fault or machine check started.
      kqc_q_ca02h <= cfgc_ca01h & kreq_ca01h;
      kfc_q_ca02h <= kv_ca01h & (kkind_ca01h != 3'b000);
      ccc_q_ca02h <= cclr_v_ca01h & (cclr_i_ca01h >= 4'd1) & (cclr_i_ca01h <= 4'(NCN));
    end
  end
  always_ff @(posedge rau_core_clk) begin  cci_q_ca02h <= cclr_i_ca01h; end  // read only with ccc
  // acc_ld's capture is not reset: its input is 1 NGD from intake's flop (WI-51,
  // 3 / 1), and every write it enables is under the reset's own priority.
  always_ff @(posedge rau_core_clk) begin  aldc_ca01h <= acc_ld_ca00h; end

  // ---- launch_enable and the reset zero ------------------------------------
  logic le_q_ca02h, rzp_q_ca02h, rzd_q_ca02h;
  logic  le_en_ca01h;
  assign le_en_ca01h = cfgc_ca01h;
  logic  le_rise_ca02h;
  assign le_rise_ca02h = cfgc_ca01h & le_ca01h & !le_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) le_q_ca02h <= 1'b0;
    else if (le_en_ca01h) le_q_ca02h <= le_ca01h;
  end

  // ---- The grid order and per-entry state ----------------------------------
  logic [NG-1:0]     in_q_ca02h;                 // in the order
  logic [NG-1:0]     old_q_ca02h [NG];           // old[e][f]: f is older than e
  logic [WCT-1:0]    efc_q_ca02h [NG];           // first_ctaid
  logic [WCT-1:0]    ecc_q_ca02h [NG];           // cta_count
  logic [WW-1:0]     ew_q_ca02h  [NG];
  logic [WGR-1:0]    egr_q_ca02h [NG];
  logic [WBC-1:0]    ebc_q_ca02h [NG];
  (* keep *) logic [NG-1:0] exh_q_ca02h;
  (* keep *) logic [NG-1:0] exho_q_ca02h, nolo_q_ca02h;   // the outputs' copies
  logic           dfq_q_ca02h;                   // a drain freed a slot at the last edge: spf takes it
  logic           dpr_q_ca02h;                   // a drain may hold in this cycle: the drain's gate (C3)

  // The head's registers (G4, G5): written at every edge the order may change.
  (* keep *) logic [NG-1:0] hs_q_ca02h;          // the head, one-hot (0: the order is empty)
  (* keep *) logic [NG-1:0] hst_q_ca02h;         // its copy for C7's thermometer select (fanout)
  logic [WW-1:0]  hw_q_ca02h;
  logic [WGR-1:0] hgr_q_ca02h;
  logic [WBC-1:0] hbc_q_ca02h;
  (* keep *) logic [BMAX-1:0] hth_q_ca02h [4];   // C7's thermometer, a copy per 16 window ANDs
  logic [WCT-1:0] hn_q_ca02h, hl_q_ca02h;        // next ctaid, CTAs left
  logic           hl1_q_ca02h;                   // hl == 1 (the order's enable)
  logic           hchg_q_ca02h;                  // the head changed: its shape loads now
  logic           kpc_q_ca02h;                   // kqc a cycle on: the kill_req removal's cycle
  logic [NG-1:0]  kphc_q_ca02h;                  // its grids, kph captured; 0 but while kpc

  // ---- The staged admission (R4): the slot rows and the barrier map are
  // written a cycle after j = 9 from these, read through bypasses meanwhile.
  // the admission's valid, slot and contexts: kept copies, one for the
  // outputs (NGD-7) and one for the rest
  (* keep *) logic admv_q_ca02h;                 // an admission went to rau_ctx in the cycle before
  (* keep *) logic [NW-1:0] admm_q_ca02h;
  (* keep *) logic admvo_q_ca02h;
  (* keep *) logic [NW-1:0] admmo_q_ca02h;
  (* keep *) logic [NW*5-1:0] admwk_q_ca02h;   // drives adm_wk only
  (* keep *) logic [WSL-1:0] admso_q_ca02h;
  // internal copies of the staged fields (the outputs' flops start no other path)
  (* keep *) logic [WGE-1:0] isg_q_ca02h;
  (* keep *) logic [WGB-1:0] isb_q_ca02h;
  (* keep *) logic [WGR-1:0] isl_q_ca02h;
  (* keep *) logic [WBB-1:0] ibb_q_ca02h;
  logic           isn_q_ca02h;                   // the admission takes SPM (sb != sl)
  logic [NS-1:0]  snr_q_ca02h;                   // each slot's row: it holds SPM
  logic [6:0]     ibe_q_ca02h;                   // the run's end, base + count
  logic           ibv_q_ca02h;                   // an admission in the cycle before took a run (set only then)
  logic [NS-1:0]  admo_ca02h;                    // the staged slot, one-hot (the rows' write)
  (* keep *) logic [NS-1:0] abs_q_ca02h;         // the same, a flop: the bypasses' select (so
                                                 // synthesis keeps the rows' clock gate apart)
  assign admo_ca02h = abs_q_ca02h;               // succ ? sp : 0, at admv (adm_en)
  // The admission's masks span CFL cycles (WA re:WI-113 (2)): rau_ctx takes
  // adm_v into admc (1), writes its table at the edge after (aev, isf; 2),
  // and crd and cfree are those rows' _dv copies (3), so an admitted slot or
  // context reads as free or drainable until adm_v + CFL.
  localparam int CFL = 1 + 1 + 1;
  // the staged slot 1 .. CFL-1 cycles on: not readable for drain until then
  logic [NS-1:0]  admo_h_q_ca02h [1:CFL-1];
  logic           admh_en_ca02h;
  always_comb begin
    admh_en_ca02h = rst_r02h | (|abs_q_ca02h);
    for (int k = 1; k < CFL; k++) admh_en_ca02h |= |admo_h_q_ca02h[k];
  end
  always_ff @(posedge rau_core_clk)
    if (admh_en_ca02h)
      for (int k = 1; k < CFL; k++)
        admo_h_q_ca02h[k] <= rst_r02h ? '0 : (k == 1 ? abs_q_ca02h : admo_h_q_ca02h[k-1]);
  logic [NS-1:0]  admx_ca02h;                    // not readable: admitted now or in the CFL-1 cycles before
`ifdef CCV_MUT_DRAIN_ADM_ONE   // run-rtl.sh's mutant: only the admission's own cycle masked
  assign admx_ca02h = admo_ca02h;
`else
  always_comb begin
    admx_ca02h = admo_ca02h;
    for (int k = 1; k < CFL; k++) admx_ca02h |= admo_h_q_ca02h[k];
  end
`endif

  // ---- Search state ----------------------------------------------------------
  logic [WSC-1:0] sc_q_ca02h;                    // 0 idle; j while searching (1 is the start)
  logic           act_q_ca02h;                   // sc != 0, its own flop (the SPM's selects)
  logic [NS-1:0]  pv_q_ca02h;                    // the SPM candidate's slot, one-hot: j = s + 2
  logic           rf_q_ca02h, sf_q_ca02h;        // C8: res_free, search_failed
  // The barrier map, 1 free. The syu free's release is read from its
  // capture (release late): the map is its flops OR the captured slot's run
  // (its base and count, written with the slot's fields, decoded at the
  // release) until the capture's write lands.
  logic [NB-1:0]  bf_q_ca02h;
  logic [WBB-1:0] srb_q_ca02h [NS];
  logic [NB/8-1:0] srm_q_ca02h [NS];            // the run's bytes of the map (bf's gates)
  logic [6:0]     sre_q_ca02h [NS];              // the run's end, base + count (no adder at the release)
  logic           sfvc_ca02h;                    // the syu free's capture (ungated)
  logic [WSL-1:0] sfsc_ca02h;
  logic [NB-1:0]  brel_ca02h, bf_ca02h;
  logic [NB-1:0]  bfn_ca02h;                     // the map less the staged run (consume local)
  // each slot's decoded run
  logic [NB-1:0]  srd_ca02h [NS];

  // CTA slots
  localparam logic [1:0] ST_FREE = 2'd0, ST_BUSY = 2'd1, ST_ZERO = 2'd2;
  (* fsm_encoding = "none" *) logic [1:0] st_q_ca02h [NS];
  logic [NS-1:0]  zpd_q_ca02h;                   // zero pending
  logic [WGE-1:0] sg_q_ca02h  [NS];
  logic [WCT-1:0] sct_q_ca02h [NS];
  logic [WGB-1:0] sb_q_ca02h  [NS];
  logic [WGR-1:0] sl_q_ca02h  [NS];
  (* keep *) logic [NS-1:0] syg_q_ca02h [NS];
  (* keep *) logic [NS-1:0] sygo_q_ca02h [NS];   // the output's copy (NGD-7)

  logic [NS-1:0] sfree_ca02h, sbusy_ca02h, snz_ca02h;
  logic [WGB-1:0] sbe_ca02h [NS];                // the rows as written, the staged one bypassed
  logic [WGR-1:0] sle_ca02h [NS];
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      sbe_ca02h[s]   = abs_q_ca02h[s] ? isb_q_ca02h : sb_q_ca02h[s];
      sle_ca02h[s]   = abs_q_ca02h[s] ? isl_q_ca02h : sl_q_ca02h[s];
      sfree_ca02h[s] = st_q_ca02h[s] == ST_FREE;
      sbusy_ca02h[s] = st_q_ca02h[s] == ST_BUSY;
      snz_ca02h[s]   = !sfree_ca02h[s] & (abs_q_ca02h[s] ? isn_q_ca02h : snr_q_ca02h[s]);
    end
  end

  // ---- Kill and enable views -------------------------------------------------
  logic killing_ca01h;
  assign killing_ca01h = kv_ca01h | kwait_ca01h;
    // C8's late releases: the model's events of the cycle before.
  logic late_rf_ca01h;
  assign late_rf_ca01h = kend_ca01h | sfv_ca01h | rf_ca01h;
  logic rf_eff_ca02h;
  assign rf_eff_ca02h = rf_q_ca02h | late_rf_ca01h;
  logic sf_eff_ca02h;
  assign sf_eff_ca02h = sf_q_ca02h & !late_rf_ca01h;

  // A start may come (own flops): the gate of j = 1's captures.
  // Not while the head's shape is being loaded (hchg; WI-53 (1)).
  logic may_ca02h;
  assign may_ca02h = (sc_q_ca02h == '0) & (|in_q_ca02h) & le_q_ca02h & rzd_q_ca02h & !hchg_q_ca02h;
  // No start in a cycle whose end removes from the order what rau_admit
  // did not originate (WI-52, K1): a cfg kill_req's grids (kqc) and a fault's
  // or machine check's clear (kfc; rau_kill's wait covers it too, but only
  // by its timing).
  logic start_ca02h;
  assign start_ca02h = may_ca02h & !killing_ca01h & !dead_ca01h & !sf_eff_ca02h & !kqc_q_ca02h &
                     !kpc_q_ca02h & !kfc_q_ca02h;
  logic act_ca02h;
  assign act_ca02h = (sc_q_ca02h != '0);
  logic j2_ca02h;
  assign j2_ca02h = (sc_q_ca02h == WSC'(2));
  // j = 1's captures: at a start, of this module's flops (R4)
  logic c1_en_ca02h;   // sf may end late
  assign c1_en_ca02h = may_ca02h & !kqc_q_ca02h & !kpc_q_ca02h & !kfc_q_ca02h;
  logic c2_en_ca02h;                   // j = 2's
  assign c2_en_ca02h = j2_ca02h;
  logic jl_ca02h;
  assign jl_ca02h = (sc_q_ca02h == WSC'(SL));

  // ---- C7: the barrier run finder (j = 1) ------------------------------------
  logic [NB-1:0] bok_ca02h;
  always_comb begin
    for (int i = 0; i < NB; i++) begin
      logic [BMAX-1:0] win;
      for (int k = 0; k < BMAX; k++) win[k] = (i + k < NB) ? bfn_ca02h[(i + k) % NB] : 1'b0;
      bok_ca02h[i] = &(win | ~hth_q_ca02h[i / 16]);
    end
  end
  logic [NB-1:0] boh_ca02h, bpo_ca02h;           // lowest run start, one-hot; prefix OR below
  always_comb begin
    bpo_ca02h = {bok_ca02h[NB-2:0], 1'b0};       // Kogge-Stone: bpo[i] = |bok[i-1:0]
    for (int d = 1; d < NB; d = d * 2) bpo_ca02h = bpo_ca02h | (bpo_ca02h << d);
    boh_ca02h = bok_ca02h & ~bpo_ca02h;
  end
  logic [NB-1:0] fbo_q_ca02h;                    // the finder's pick (one-hot; 0: none)
  logic [NB-1:0] frm_q_ca02h;                    // its run mask, registered at j = 2
  // C1 (WA re:WI-54): fbo reloads only when a source was written since its
  // last capture (fbd: bf, the staged run's ibv, frm, the head's shape).
  logic fbd_q_ca02h;
  logic fbo_en_ca02h;
  assign fbo_en_ca02h = c1_en_ca02h & fbd_q_ca02h;
  always_ff @(posedge rau_core_clk) begin  if (fbo_en_ca02h) fbo_q_ca02h <= boh_ca02h; end
  logic [NB-1:0] rmk_ca02h;
  always_comb begin
    rmk_ca02h = '0;
    for (int i = 0; i < NB; i++)
      for (int k = 0; k < BMAX; k++)
        if (i + k < NB) rmk_ca02h[i + k] |= fbo_q_ca02h[i] & hth_q_ca02h[0][k];
  end
  logic [NB/8-1:0] frb_ca02h;                    // frm's bytes (bf's gates, the slot's row)
  always_comb begin  for (int b = 0; b < NB / 8; b++) frb_ca02h[b] = |frm_q_ca02h[b * 8 +: 8]; end
  logic fbv_q_ca02h;                             // the finder found a run
  always_ff @(posedge rau_core_clk) begin
    if (c2_en_ca02h) begin
      frm_q_ca02h <= rmk_ca02h;
      fbv_q_ca02h <= |fbo_q_ca02h;
    end
  end
  logic [WBB-1:0] fbb_ca02h;
  always_comb begin
    fbb_ca02h = '0;
    for (int i = 0; i < NB; i++) if (fbo_q_ca02h[i]) fbb_ca02h |= WBB'(i);
  end

  // ---- C13: the context pick (stage 1 at j = 1, stage 2 at j = 2) -------------
  // The admitted contexts are masked CFL cycles (WA re:WI-62, X2; WA
  // re:WI-113 (2), the third from rau_tb): cfree drops them at adm_v + CFL.
  // admm_h[k] is the mask's (k+1)th cycle, cleared when the one before is
  // (its own flops' OR enables it: 32 flops, one gate each).
  (* keep *) logic [NW-1:0] admm_h_q_ca02h [1:CFL-1];
  logic [CFL-1:1] amh_en_ca02h;
  always_comb
    for (int k = 1; k < CFL; k++)
      amh_en_ca02h[k] = (k == 1 ? admv_q_ca02h : |admm_h_q_ca02h[k-1]) | (|admm_h_q_ca02h[k]);
  for (genvar k = 1; k < CFL; k++) begin : g_amh   // a register per cycle, each its own gate
    always_ff @(posedge rau_core_clk) begin
      if (o_rst_r02h) admm_h_q_ca02h[k] <= '0;
      else if (amh_en_ca02h[k])
        admm_h_q_ca02h[k] <= (k == 1) ? (admv_q_ca02h ? admm_q_ca02h : NW'(0)) : admm_h_q_ca02h[k-1];
    end
  end
  // Mutation control CCV_MUT_COPY1 (never defined by a unit, an ngd run or
  // the SV-hosted build): every cycle after adm_v's dropped;
  // CCV_MUT_COPY2 (run-rtl.sh's mutant): the last alone.
  logic  [NW-1:0]  cf_ca02h;
  always_comb begin
    cf_ca02h = cfree_ca01h & ~(admv_q_ca02h ? admm_q_ca02h : NW'(0));
`ifndef CCV_MUT_COPY1
    for (int k = 1; k < CFL; k++)
`ifdef CCV_MUT_COPY2
      if (k != CFL - 1)
`endif
        cf_ca02h &= ~admm_h_q_ca02h[k];
`endif
  end
  logic [NW-1:0]  cf1_q_ca02h;
  // A population count of 8 as a tree (a loop of adds is a chain).
  function automatic logic [3:0] pc8(input logic [7:0] v);
    logic [3:0] a0, a1, a2, a3, b0, b1;          // zero-extended by width
    a0 = '0; a1 = '0; a2 = '0; a3 = '0;
    a0[1:0] = {v[0] & v[1], v[0] ^ v[1]};
    a1[1:0] = {v[2] & v[3], v[2] ^ v[3]};
    a2[1:0] = {v[4] & v[5], v[4] ^ v[5]};
    a3[1:0] = {v[6] & v[7], v[6] ^ v[7]};
    b0 = a0 + a1;
    b1 = a2 + a3;
    pc8 = b0 + b1;
  endfunction
  logic [3:0]     gc_q_ca02h [NW / 8];
  always_ff @(posedge rau_core_clk) begin
    if (c1_en_ca02h) begin
      cf1_q_ca02h <= cf_ca02h;
      for (int g = 0; g < NW / 8; g++) gc_q_ca02h[g] <= pc8(cf_ca02h[g * 8 +: 8]);
    end
  end
  // Stage 2: each group's room, the head's warps less the free contexts of
  // the groups below (signed: none left is not above 0), against each context's
  // rank in its group; enough is the room past the last group.
  logic [NW-1:0] pick_ca02h;
  logic          enough_ca02h;
  always_comb begin
    logic signed [WW+1:0] room [NW / 8 + 1];
    logic [2:0] lr;
    logic [WW+1:0] ps [NW / 8 + 1];              // free contexts below each group, a tree
    ps[0] = '0;
    ps[1] = (WW + 2)'(gc_q_ca02h[0]);
    ps[2] = (WW + 2)'(gc_q_ca02h[0]) + (WW + 2)'(gc_q_ca02h[1]);
    ps[3] = ps[2] + (WW + 2)'(gc_q_ca02h[2]);
    ps[4] = ps[2] + ((WW + 2)'(gc_q_ca02h[2]) + (WW + 2)'(gc_q_ca02h[3]));
    for (int g = 0; g < NW / 8 + 1; g++) room[g] = $signed((WW + 2)'(hw_q_ca02h)) - $signed(ps[g]);
    enough_ca02h = room[NW / 8][WW + 1] | (room[NW / 8] == '0);   // no room left
    for (int c = 0; c < NW; c++) begin
      lr = '0;
      for (int k = (c / 8) * 8; k < c; k++) lr = lr + 3'(cf1_q_ca02h[k]);
      pick_ca02h[c] = cf1_q_ca02h[c] & (room[c / 8] > $signed((WW + 2)'(lr)));
    end
  end
  logic [NW-1:0] fct_q_ca02h;
  logic          fce_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (c2_en_ca02h) begin
      fct_q_ca02h <= pick_ca02h;
      fce_q_ca02h <= enough_ca02h;
    end
  end
  // warp_in_cta: each picked context's rank among the picked, from fct_q
  // (the groups' counts in a tree, then the rank within a group). The lowest
  // free contexts in context order are warp_in_cta 0, 1, ... (option D).
  // Two stages (NGD-1: 33.5 as one, 29.7 with the prefixes in the first):
  // at j = 3 the groups' counts (pg) and each context's rank within its
  // group (lk) are registered, fct_q holding from j = 3 through the capture
  // at j = SL (a hold included); the prefix and the sum are taken on the way
  // into admwk_q.
  logic [3:0]      pgn_ca02h [NW / 8];
  logic [NW*3-1:0] lkn_ca02h;
  always_comb begin
    logic [2:0] lk;
    for (int g = 0; g < NW / 8; g++) pgn_ca02h[g] = pc8(fct_q_ca02h[g * 8 +: 8]);
    for (int c = 0; c < NW; c++) begin
      lk = '0;
      for (int k = (c / 8) * 8; k < c; k++) lk = lk + 3'(fct_q_ca02h[k]);
      lkn_ca02h[c * 3 +: 3] = lk;
    end
  end
  logic          c3_en_ca02h;
  assign c3_en_ca02h = (sc_q_ca02h == WSC'(3));
  logic [3:0]      pgr_q_ca02h [NW / 8];
  logic [NW*3-1:0] lkr_q_ca02h;
  always_ff @(posedge rau_core_clk)
    if (c3_en_ca02h) begin
      pgr_q_ca02h <= pgn_ca02h;
      lkr_q_ca02h <= lkn_ca02h;
    end
  logic [4:0]      pp_ca02h [NW / 8];
  assign pp_ca02h[0] = '0;
  assign pp_ca02h[1] = 5'(pgr_q_ca02h[0]);
  assign pp_ca02h[2] = 5'(pgr_q_ca02h[0]) + 5'(pgr_q_ca02h[1]);
  assign pp_ca02h[3] = 5'(pgr_q_ca02h[0]) + 5'(pgr_q_ca02h[1]) + 5'(pgr_q_ca02h[2]);
  logic [NW*5-1:0] wkn_ca02h;
  always_comb
    for (int c = 0; c < NW; c++)
`ifdef CCV_MUT_WK_GROUP   // control: the groups below dropped, so a CTA past a group of 8 is misnumbered
      wkn_ca02h[c * 5 +: 5] = 5'(lkr_q_ca02h[c * 3 +: 3]);
`else
      wkn_ca02h[c * 5 +: 5] = pp_ca02h[c / 8] + 5'(lkr_q_ca02h[c * 3 +: 3]);
`endif

  // ---- SPM: one candidate a cycle (j = 1..9) ----------------------------------
  // The candidate is registered a cycle ahead (a slot's limit does not move
  // while it is not FREE); its validity is the slot's state now.
  // The candidate and its end are registered a cycle ahead (0 and the
  // head's granules at j = 1); its validity is the slot's state now.
  logic [WGR-1:0] cnd_q_ca02h;                   // the candidate: slot j - 2's limit, 0 while idle
  logic [WGR:0]   cne_q_ca02h;                   // its end, candidate + granules
  logic [WGR-1:0] cnn_ca02h, cand_ca02h;
  logic [WGR:0]   cend_ca02h;
  logic           cv_ca02h;
  always_comb begin
    cnn_ca02h = '0;
    for (int s = 0; s < NS; s++)
      if (act_ca02h ? (sc_q_ca02h == WSC'(s + 1)) : (s == 0)) cnn_ca02h = sle_ca02h[s];
    cv_ca02h   = act_q_ca02h ? |(pv_q_ca02h & snz_ca02h) : 1'b1;   // j = s + 2: slot s's limit
    cand_ca02h = cnd_q_ca02h;
    cend_ca02h = act_q_ca02h ? cne_q_ca02h : (WGR + 1)'(hgr_q_ca02h);
  end
  // declared before their first use (CCV-L30, IN-29)
  logic  sc_en_ca02h;
  assign sc_en_ca02h = act_ca02h | may_ca02h;
  logic spn_ca02h;   // the SPM searches next cycle
  assign spn_ca02h = start_ca02h | (act_ca02h & !jl_ca02h);
  logic spv_en_ca02h;           // and the cycle after a kill, to idle
  assign spv_en_ca02h = sc_en_ca02h | act_q_ca02h;
  logic cnd_en_ca02h;
  assign cnd_en_ca02h = spv_en_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h)          cnd_q_ca02h <= '0;
    else if (cnd_en_ca02h) cnd_q_ca02h <= spn_ca02h ? cnn_ca02h : WGR'(0);
  end
  logic fit_ca02h;
  always_comb begin
    fit_ca02h = cv_ca02h & !(cend_ca02h > (WGR + 1)'(NGR));
    for (int s = 0; s < NS; s++)
      if (snz_ca02h[s] && cand_ca02h < sle_ca02h[s] && (WGR + 1)'(sbe_ca02h[s]) < cend_ca02h)
        fit_ca02h = 1'b0;
  end
  logic           fsv_q_ca02h;
  logic [WGB-1:0] fsb_q_ca02h;
  logic [WGR-1:0] fsl_q_ca02h;                   // its limit, base + granules
  logic fs_en_ca02h;
  assign fs_en_ca02h = may_ca02h | (act_ca02h & !fsv_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) fsv_q_ca02h <= 1'b0;
    else if (fs_en_ca02h) fsv_q_ca02h <= fit_ca02h & (hgr_q_ca02h != '0);
  end

  // ---- j = 9: confirm, abort, admit or fail ------------------------------------
  // The picks are still free at j = 9: a context leaves FREE only at an
  // admission (rau_core.cpp, admit()), and none comes during a search; the
  // last one's are masked at j = 1 (cf). Asserted, not re-read (cfree is
  // 0 / 15, and j = 9's decision fans out to the whole module).
  logic ctx_ok_ca02h;
  assign ctx_ok_ca02h = fce_q_ca02h;
  // The run is still free at j = 9: barriers are taken only at an admission,
  // and a release only frees (asserted, not re-read).
  logic bar_ok_ca02h;
  assign bar_ok_ca02h = (hbc_q_ca02h == '0) | fbv_q_ca02h;
  logic [NS-1:0]  spf_q_ca02h;                   // the lowest FREE (spf_d), registered with the state
  logic [NS-1:0]  spx_q_ca02h;                   // the same less the slot admitted at that edge
  logic           sps_q_ca02h;                   // the edge admitted: spx is the lowest FREE
  logic slot_ok_ca02h;   // sp: not a slot a drain freed at the last edge
  assign slot_ok_ca02h = |(sps_q_ca02h ? spx_q_ca02h : spf_q_ca02h);
  logic spm_ok_ca02h;
  assign spm_ok_ca02h = (hgr_q_ca02h == '0) | fsv_q_ca02h;
  // WI-50 (b): any kill that may start at this cycle's end, or launch_enable
  // falling with this cycle's cfg.
  // ue (mig_done's, boundary-fed, arrival 11) joins last: abue only ANDs into
  // each outcome term below, after the rest of the abort (R6: in 14).
  logic abk_ca01h, abue_ca01h;   // the abort less ue (and less dead), and ue's
  assign abk_ca01h = killing_ca01h | kmay_ca01h |
                     (cfgc_ca01h & (kreq_ca01h | !le_ca01h)) |
                     (stc_ca01h & ft_ca01h);
  assign abue_ca01h = mdc_ca01h & ue_ca01h;
  // A cfg kill_req taken in the cycle before named the search's grid: the
  // model aborted it then (takeCfg).
  logic kabort_ca02h;
  assign kabort_ca02h = kqc_q_ca02h & |(kph_ca01h[NG-1:0] & hs_q_ca02h);
  logic allok_ca02h;
  assign allok_ca02h = ctx_ok_ca02h & bar_ok_ca02h & slot_ok_ca02h & spm_ok_ca02h;
  logic apend_ca02h;
  assign apend_ca02h = apend_ca01h | admv_q_ca02h;
  logic succ_ca02h;
  assign succ_ca02h = (jl_ca02h & !(abk_ca01h | dead_ca01h) & !kabort_ca02h & allok_ca02h & !apend_ca02h) & !abue_ca01h;
  logic hold_ca02h;
  assign hold_ca02h = jl_ca02h & !(abk_ca01h | abue_ca01h | dead_ca01h) & !kabort_ca02h & allok_ca02h & apend_ca02h;
  logic fail_ca02h;
  assign fail_ca02h = jl_ca02h & !(abk_ca01h | abue_ca01h | dead_ca01h) & !kabort_ca02h & !allok_ca02h;
  logic exh_now_ca02h;
  assign exh_now_ca02h = succ_ca02h & hl1_q_ca02h;
  // the exhaust were dead low: the order's next value is split on dead,
  // which only selects (IN-29, NGD-3); dead forces abort, so no exhaust
  logic exh_nd_ca02h;
  assign exh_nd_ca02h = jl_ca02h & !(abk_ca01h | abue_ca01h) & !kabort_ca02h & allok_ca02h & !apend_ca02h &
                        hl1_q_ca02h;

  // The new CTA's slot: the lowest FREE.
  logic [NS-1:0]  sp_ca02h;
  logic [WSL-1:0] spi_ca02h;
  always_comb begin
    sp_ca02h  = sps_q_ca02h ? spx_q_ca02h : spf_q_ca02h;   // the lowest FREE, both candidates registered (NGD-3)
    spi_ca02h = '0;
    for (int s = 0; s < NS; s++) if (sp_ca02h[s]) spi_ca02h |= WSL'(s);
  end
  logic [WGE-1:0] hsi_ca02h;
  always_comb begin
    hsi_ca02h = '0;
    for (int e = 0; e < NG; e++) if (hs_q_ca02h[e]) hsi_ca02h |= WGE'(e);
  end

  // ---- Search count, C8 ---------------------------------------------------------
  // In-cycle resource-free events (the model's takes): launch_enable rising,
  // a zero_done, a drain to FREE; the intake push (before the start's post).
  logic drain_free_ca02h;
  // C2 (WA re:WI-54): a hold repeats j = 9 with the payload's sources
  // unchanged but the CTA id (stepped at admv) and the lowest FREE slot (a
  // drain or zero to FREE); hcap says the captured payload is still current.
  logic hcap_q_ca02h;
  logic hsrc_ca02h;
  logic  zdone_ca01h;
  assign zdone_ca01h = zdc_ca01h & !dead_ca01h;
  logic  ins_ca01h;
  assign ins_ca01h = aldc_ca01h & acc_v_ca01h & !(kv_ca01h & (kkind_ca01h != 3'b000));
  logic  ins_rf_ca01h;
  assign ins_rf_ca01h = ins_ca01h & acc_nz_ca01h;
  logic  ev_take_ca02h;
  assign ev_take_ca02h = le_rise_ca02h | zdone_ca01h | drain_free_ca02h;
  logic [WSC-1:0] sc_d_ca02h;
  always_comb begin
    if (start_ca02h)                                 sc_d_ca02h = WSC'(2);
    else if (!act_ca02h)                             sc_d_ca02h = '0;
    else if (kabort_ca02h | kv_ca01h)                sc_d_ca02h = '0;   // a kill aborts (C10)
    else if (jl_ca02h)                               sc_d_ca02h = hold_ca02h ? sc_q_ca02h : '0;
    else                                             sc_d_ca02h = sc_q_ca02h + WSC'(1);
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      sc_q_ca02h  <= '0;
      act_q_ca02h <= 1'b0;
      pv_q_ca02h  <= '0;
      hcap_q_ca02h <= 1'b0;
    end else if (spv_en_ca02h) begin
      sc_q_ca02h  <= sc_d_ca02h;
      // the SPM's view takes no kill and ends at j = 9 (a hold reads no
      // candidate); after a kill it is stale until the next start, which
      // finds it idle (asserted)
      act_q_ca02h <= spn_ca02h;
      hcap_q_ca02h <= hold_ca02h & !hsrc_ca02h;
      for (int u = 0; u < NS; u++)
        pv_q_ca02h[u] <= start_ca02h ? (u == 0) : (spn_ca02h & ((u > 0) ? pv_q_ca02h[(u + NS - 1) % NS] : 1'b0));
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      rf_q_ca02h <= 1'b0;
      sf_q_ca02h <= 1'b0;
    end else begin
      // A drain to FREE, the latest term, enters last.
      rf_q_ca02h <= drain_free_ca02h | le_rise_ca02h | zdone_ca01h |
                    (!start_ca02h & (rf_eff_ca02h | ins_rf_ca01h));
      sf_q_ca02h <= !drain_free_ca02h &
                    (fail_ca02h ? !(rf_eff_ca02h | le_rise_ca02h | zdone_ca01h | ins_rf_ca01h)
                                : (sf_eff_ca02h & !(le_rise_ca02h | zdone_ca01h | ins_rf_ca01h)));
    end
  end

  // ---- The order's next state ------------------------------------------------
  // A cfg kill_req's grids (rau_kill's kph, seen the cycle after the take)
  // are captured and leave the order a cycle later (WI-53 (2)); a fault's or
  // machine check's clear takes all at its capture of kv.
  logic kphc_en_ca02h;
  assign kphc_en_ca02h = kqc_q_ca02h | kpc_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) kpc_q_ca02h <= 1'b0;
    else          kpc_q_ca02h <= kqc_q_ca02h;
  end
  always_ff @(posedge rau_core_clk) begin  if (kphc_en_ca02h) kphc_q_ca02h <= kqc_q_ca02h ? kph_ca01h[NG-1:0] : NG'(0); end
  logic [NG-1:0] ins1h_ca01h;
  // The order's view of the insert takes no kill: a fault's or machine
  // check's kv (kkind != 0) sets kfc, whose krm clears the whole order the
  // cycle after, the inserted grid with it (TI-834: kv's margin).
  logic  inso_ca01h;
  assign inso_ca01h = aldc_ca01h & acc_v_ca01h;
  assign ins1h_ca01h = inso_ca01h & acc_nz_ca01h ? (NG'(1) << acc_e_ca01h) : NG'(0);
  logic [NG-1:0] krm_ca02h;
  assign krm_ca02h = (kfc_q_ca02h ? {NG{1'b1}} : NG'(0)) |
                            kphc_q_ca02h;
  logic [NG-1:0] xrm_ca02h;
  assign xrm_ca02h = exh_nd_ca02h ? hs_q_ca02h : NG'(0);
  logic [NG-1:0] base_ca02h;           // the order less the kill's removals
  assign base_ca02h = in_q_ca02h & ~krm_ca02h;
  logic [NG-1:0] ind_ca02h;
  assign ind_ca02h = dead_ca01h ? (base_ca02h | ins1h_ca01h) : ((base_ca02h & ~xrm_ca02h) | ins1h_ca01h);
  // The next head: order[1] after an exhaust (the head was the search's
  // grid), else the head of what stays; the push is the youngest. Both
  // candidates are of this module's flops; the exhaust and the push select.
  logic [NG-1:0] hb_ca02h, hn1_ca02h, hsd_ca02h;
  always_comb begin
    for (int e = 0; e < NG; e++) begin
      hb_ca02h[e]  = base_ca02h[e] & ~|(old_q_ca02h[e] & base_ca02h);
      hn1_ca02h[e] = base_ca02h[e] & ~hs_q_ca02h[e] & ~|(old_q_ca02h[e] & base_ca02h & ~hs_q_ca02h);
    end
    if (exh_nd_ca02h & !dead_ca01h) hsd_ca02h = (|hn1_ca02h) ? hn1_ca02h : ins1h_ca01h;
    else                            hsd_ca02h = (|hb_ca02h)  ? hb_ca02h  : ins1h_ca01h;
  end
  logic ord_en_ca02h;
  // a kill's removal only where it removes a grid of the order, an exhaust
  // only where no admission's sends pend from the cycle before (apend; hbn
  // and the order are unchanged otherwise)
  assign ord_en_ca02h = aldc_ca01h | (kpc_q_ca02h & (|(kphc_q_ca02h & in_q_ca02h))) |
                        (kfc_q_ca02h & (|in_q_ca02h)) | (jl_ca02h & hl1_q_ca02h & allok_ca02h & !admv_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      in_q_ca02h  <= '0;
      hs_q_ca02h  <= '0;
      hst_q_ca02h <= '0;
    end else if (ord_en_ca02h) begin
      in_q_ca02h  <= ind_ca02h;
      hs_q_ca02h  <= hsd_ca02h;
      hst_q_ca02h <= hsd_ca02h;
    end
  end
  logic ent_en_ca01h;
  assign ent_en_ca01h = aldc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (ent_en_ca01h)
      for (int e = 0; e < NG; e++)
        if (ins1h_ca01h[e]) old_q_ca02h[e] <= base_ca02h & ~xrm_ca02h;
        else                old_q_ca02h[e] <= old_q_ca02h[e] & ~ins1h_ca01h;
  end
  // The entry's copy (G1), reset at the accepted: the accepted's fields are
  // staged at acc_ld's capture and written to the entry a cycle later,
  // enabled by the stage's own flops (CG-5); a read in that cycle takes the
  // stage.
  logic [NG-1:0] eacc_ca01h;
  assign eacc_ca01h = (aldc_ca01h & acc_v_ca01h) ? (NG'(1) << acc_e_ca01h) : NG'(0);
  logic           esv_q_ca02h;                   // a staged accepted
  logic [NG-1:0]  ese_q_ca02h;
  logic [WCT-1:0] esf_q_ca02h, esc_q_ca02h;
  logic [WW-1:0]  esw_q_ca02h;
  logic [WGR-1:0] esg_q_ca02h;
  logic [WBC-1:0] esb_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) esv_q_ca02h <= 1'b0;
    else          esv_q_ca02h <= aldc_ca01h & acc_v_ca01h;
  end
  always_ff @(posedge rau_core_clk) begin
    if (ent_en_ca01h) begin
      ese_q_ca02h <= NG'(1) << acc_e_ca01h;
      esf_q_ca02h <= acc_first_ca01h;
      esc_q_ca02h <= acc_cnt_ca01h;
      esw_q_ca02h <= acc_w_ca01h;
      esg_q_ca02h <= acc_gran_ca01h;
      esb_q_ca02h <= acc_bar_ca01h;
    end
  end
  // The copies' write source: the staging register, or under the mutation
  // control CCV_MUT_STAGE_LATE (WI-53 R3; never defined by a unit, an ngd
  // run or the SV-hosted build) a second stage, a cycle later.
  logic           wsv_ca02h;
  logic [NG-1:0]  wse_ca02h;
  logic [WCT-1:0] wsf_ca02h, wsc_ca02h;
  logic [WW-1:0]  wsw_ca02h;
  logic [WGR-1:0] wsg_ca02h;
  logic [WBC-1:0] wsb_ca02h;
`ifdef CCV_MUT_STAGE_LATE
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) wsv_ca02h <= 1'b0;
    else          wsv_ca02h <= esv_q_ca02h;
  end
  logic wsl_en_ca02h;   // read only with wsv
  assign wsl_en_ca02h = esv_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (wsl_en_ca02h) begin
      wse_ca02h <= ese_q_ca02h; wsf_ca02h <= esf_q_ca02h; wsc_ca02h <= esc_q_ca02h;
      wsw_ca02h <= esw_q_ca02h; wsg_ca02h <= esg_q_ca02h; wsb_ca02h <= esb_q_ca02h;
    end
  end
`else
  always_comb begin
    wsv_ca02h = esv_q_ca02h; wse_ca02h = ese_q_ca02h; wsf_ca02h = esf_q_ca02h; wsc_ca02h = esc_q_ca02h;
    wsw_ca02h = esw_q_ca02h; wsg_ca02h = esg_q_ca02h; wsb_ca02h = esb_q_ca02h;
  end
`endif
  for (genvar e = 0; e < NG; e++) begin : g_ent
    logic ec_en_ca02h;
    assign ec_en_ca02h = wsv_ca02h & wse_ca02h[e];
    always_ff @(posedge rau_core_clk) begin
      if (ec_en_ca02h) begin
        efc_q_ca02h[e] <= wsf_ca02h;
        ecc_q_ca02h[e] <= wsc_ca02h;
        ew_q_ca02h[e]  <= wsw_ca02h;
        egr_q_ca02h[e] <= wsg_ca02h;
        ebc_q_ca02h[e] <= wsb_ca02h;
      end
    end
  end
  // The head's shape (WI-53 (1)). A push into an empty order writes it from
  // the accepted's fields at its edge (WI-51); any other change of the head
  // loads it from the new head's copy a cycle later (hchg), and no search
  // starts in that cycle.
  logic w1_en_ca02h;
  assign w1_en_ca02h = aldc_ca01h & (base_ca02h == '0);
  // Neither the shape's select nor hchg reads the insert itself: an accept
  // dropped (killed, zero count, none) into an empty order writes a shape no
  // search reads, as the order stays empty; hchg after an exhaust, or for an
  // order left empty, loads one the same way unread.
  logic hbn_ca02h;
  assign hbn_ca02h = (hb_ca02h != '0) & (hb_ca02h != hs_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) hchg_q_ca02h <= 1'b0;
    else          hchg_q_ca02h <= ord_en_ca02h & (exh_now_ca02h | hbn_ca02h);
  end
  logic [WW-1:0]  hcw_ca02h;
  logic [WGR-1:0] hcg_ca02h;
  logic [WBC-1:0] hcb_ca02h;
  logic [WCT-1:0] hcf_ca02h, hcc_ca02h;
  // C7's thermometer: each entry's decoded from its own copy, then the head's
  // taken, so the decode stays off the head select's path
  logic [BMAX-1:0] hct_ca02h;
  always_comb begin
    hcw_ca02h = '0; hcg_ca02h = '0; hcb_ca02h = '0; hcf_ca02h = '0; hcc_ca02h = '0;
    hct_ca02h = '0;
    for (int e = 0; e < NG; e++) begin
      if (hs_q_ca02h[e]) begin
        hcw_ca02h |= ew_q_ca02h[e];  hcg_ca02h |= egr_q_ca02h[e]; hcb_ca02h |= ebc_q_ca02h[e];
        hcf_ca02h |= efc_q_ca02h[e]; hcc_ca02h |= ecc_q_ca02h[e];
      end
      // the staged entry masked out of the select and ORed in below (one
      // source is live, so the OR is the priority mux, in parallel)
      if (hst_q_ca02h[e] & !(esv_q_ca02h & ese_q_ca02h[e])) hct_ca02h |= BMAX'((32'd1 << ebc_q_ca02h[e]) - 32'd1);
    end
    if (esv_q_ca02h && (ese_q_ca02h & hs_q_ca02h) != '0) begin
      hcw_ca02h = esw_q_ca02h; hcg_ca02h = esg_q_ca02h; hcb_ca02h = esb_q_ca02h;
      hcf_ca02h = esf_q_ca02h; hcc_ca02h = esc_q_ca02h;
    end
    if (esv_q_ca02h && (ese_q_ca02h & hst_q_ca02h) != '0) hct_ca02h |= BMAX'((32'd1 << esb_q_ca02h) - 32'd1);
  end
  logic hd_en_ca02h;
  assign hd_en_ca02h = w1_en_ca02h | hchg_q_ca02h;
  logic [BMAX-1:0] thw_ca01h;
  assign thw_ca01h = BMAX'((32'd1 << acc_bar_ca01h) - 32'd1);
  always_ff @(posedge rau_core_clk) begin
    if (hd_en_ca02h) begin
      if (w1_en_ca02h) begin
        hw_q_ca02h  <= acc_w_ca01h;
        hgr_q_ca02h <= acc_gran_ca01h;
        hbc_q_ca02h <= acc_bar_ca01h;
      end else if (hchg_q_ca02h) begin
        hw_q_ca02h  <= hcw_ca02h;
        hgr_q_ca02h <= hcg_ca02h;
        hbc_q_ca02h <= hcb_ca02h;
      end
    end
  end
  // C7's thermometer copies: each its own copy of the select, so the empty
  // order's test (in_q to w1_en) fans out to 4, not to every copy's bit
  logic bz_ca02h;
  assign bz_ca02h = (base_ca02h == '0);
  for (genvar k = 0; k < 4; k++) begin : g_hth
    (* keep *) logic w1k_ca02h;
    assign w1k_ca02h = aldc_ca01h & bz_ca02h;
    logic hdk_en_ca02h;
    assign hdk_en_ca02h = w1k_ca02h | hchg_q_ca02h;
    always_ff @(posedge rau_core_clk) begin
      if (hdk_en_ca02h) hth_q_ca02h[k] <= w1k_ca02h ? thw_ca01h : hct_ca02h;
    end
  end
  // The head's counters: loaded with the shape, stepped at each admission.
  // The step lands a cycle after the admission (admv, the success's
  // capture; M2): hn and hl are read only at j = 9, SL cycles on.
  logic hnl_en_ca02h;
  assign hnl_en_ca02h = hd_en_ca02h | admv_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (hnl_en_ca02h) begin
      if (w1_en_ca02h) begin
        hn_q_ca02h <= acc_first_ca01h;
        hl_q_ca02h <= acc_cnt_ca01h;
        hl1_q_ca02h <= acc_cnt_ca01h == WCT'(1);
      end else if (hchg_q_ca02h) begin
        hn_q_ca02h <= hcf_ca02h;
        hl_q_ca02h <= hcc_ca02h;
        hl1_q_ca02h <= hcc_ca02h == WCT'(1);
      end else if (admv_q_ca02h) begin
        hn_q_ca02h <= hn_q_ca02h + WCT'(1);
        hl_q_ca02h <= hl_q_ca02h - WCT'(1);
        hl1_q_ca02h <= hl_q_ca02h == WCT'(2);
      end
    end
  end

  // ---- Drain, zero, slots --------------------------------------------------------
  // The drain level: the boundary's payload where it lands, else the last.
  logic [NS-1:0] dlq_q_ca02h;
  logic dlq_en_ca01h;
  assign dlq_en_ca01h = dlc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) dlq_q_ca02h <= '1;
    else if (dlq_en_ca01h) dlq_q_ca02h <= dl_ca01h;
  end
  // and-or, not the capture's mux: a shared mux would fold dlq's gate (CG-4)
  logic [NS-1:0] dlv_ca02h;
  assign dlv_ca02h = ({NS{dlc_ca01h}} & dl_ca01h) | ({NS{!dlc_ca01h}} & dlq_q_ca02h);
  // Readable: RETIRING and not drained (BUSY, rau_ctx's level), not a slot
  // admitted in this cycle or the 2 before (rau_ctx drops the level at
  // adm_v + 3).
  // C3 (WA re:WI-55; rev 276 (2)): the drain is applied in the cycle its
  // condition first holds. Its late inputs (crd, dl, dead) are in D only: the
  // gate is dpr, a flop set at the edge before wherever the condition may
  // hold (a BUSY slot whose crd is up or rises, crl, whose drain level is
  // up or lands, no machine check; assertion admit_drain_gated).
  logic [NS-1:0] drc_ca02h;
  assign drc_ca02h = (rzd_q_ca02h & !dead_ca01h) ?
                            (sbusy_ca02h & crd_ca01h & ~admx_ca02h & dlv_ca02h) : NS'(0);
  // dpw: may be readable at the next edge (the slots still masked then, abs
  // and admo_h[1], left out); dpk: drains now if its level is up. The level
  // (dl, late) enters last, once (NGD-3).
  logic [NS-1:0] dpw_ca02h, dpk_ca02h;
`ifdef CCV_MUT_DRAIN_NOLEAD   // run-rtl.sh's mutant: the gate without crd's lead
  assign dpw_ca02h = sbusy_ca02h & ~abs_q_ca02h & ~admo_h_q_ca02h[1] & crd_ca01h;
`else
  assign dpw_ca02h = sbusy_ca02h & ~abs_q_ca02h & ~admo_h_q_ca02h[1] & (crd_ca01h | crl_ca01h);
`endif
  assign dpk_ca02h = rzd_q_ca02h ? (sbusy_ca02h & ~admx_ca02h & crd_ca01h) : NS'(0);
  logic          dpr_d_ca02h;
  assign dpr_d_ca02h = !dead_ca01h & |((dlv_ca02h & dpw_ca02h & ~dpk_ca02h) | (~dlv_ca02h & dpw_ca02h & {NS{dlv_ca00h}}));
  logic          drg_ca02h;
  assign drg_ca02h = rzd_q_ca02h & dpr_q_ca02h;   // the gate from flops (admit_drain_gated: drc only under dpr_q)
  logic [NS-1:0] drn0_ca02h, drn_ca02h;   // drn0: the drain were dead low
  // the flops' side first (drp), the late inputs (crd, dl) last (NGD-3)
  logic [NS-1:0] drp_ca02h;
  assign drp_ca02h = drg_ca02h ? (sbusy_ca02h & ~admx_ca02h) : NS'(0);
  assign drn0_ca02h = drp_ca02h & (crd_ca01h & dlv_ca02h);
  assign drn_ca02h  = dead_ca01h ? NS'(0) : drn0_ca02h;
  logic [NS-1:0] drz_ca02h;      // to ZEROING
  assign drz_ca02h = drn_ca02h & snz_ca02h;
  assign drain_free_ca02h = |(drn_ca02h & ~snz_ca02h);  // straight to FREE

  // The zero FIFO (slot + 1; 0 the reset zero), 9 deep.
  localparam int ZD = NS + 1, WZI = $clog2(NS + 1);
  logic [WZI-1:0] zq_q_ca02h [ZD];
  // The send: the reset zero first, else the lowest slot pending.
  // dead holds the send through the source's stall, a wire (CG-5, NGD-5)
  // The FIFO takes a send a cycle late (zgq, zpq): its gates are of this
  // module's flops, not the source's stall (dead; CG-5). The reset zero's
  // request drops with it.
  logic           zgq_q_ca02h;
  logic [WZI-1:0] zpq_q_ca02h;
  logic            rzw_ca02h;
  assign rzw_ca02h = rzp_q_ca02h & !zgq_q_ca02h;
  logic            zwant_ca02h;
  assign zwant_ca02h = rzw_ca02h | (|zpd_q_ca02h);
  logic           zgo_ca02h;
  logic [NS-1:0]  zpk_ca02h;
  always_comb begin  zpk_ca02h = rzw_ca02h ? NS'(0) : (zpd_q_ca02h & ~(zpd_q_ca02h - NS'(1))); end
  logic [WZI-1:0] zpi_ca02h;
  logic [WGB-1:0] zb_ca02h;
  logic [WGR-1:0] zl_ca02h;
  always_comb begin
    zpi_ca02h = '0; zb_ca02h = '0; zl_ca02h = WGR'(NGR);
    for (int s = 0; s < NS; s++)
      if (zpk_ca02h[s]) begin
        zpi_ca02h = WZI'(s + 1);
        zb_ca02h  = sb_q_ca02h[s];
        zl_ca02h  = sl_q_ca02h[s];
      end
  end
  logic [2*WSA-1:0] zpay_q_ca02h;
  logic zpay_en_ca02h;
  assign zpay_en_ca02h = zwant_ca02h;
  // Reset, so synthesis keeps the limit's constant low bits as flops.
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) zpay_q_ca02h <= '0;
    else if (zpay_en_ca02h) zpay_q_ca02h <= {WSA'({zl_ca02h, 7'd0} - 1), WSA'({zb_ca02h, 7'd0})};
  end
  // CR: spm_zero's credits not home, in A (WA rev 244, re:WI-111): a credit
  // lands on the counter, which runs on the gated clock. REG: the count
  // falls at go's edge, with the valid flop, so A holds across the send.
  logic [$clog2(CR_DEPTH + 1)-1:0] zcq_ca02h;
  // CR in the quiesced flop assumes REG ends: the count falls at go's edge,
  // with the valid flop (WA rev 245, re:WI-112 (3)).
  `CCV_ASSERT(admit_cr_reg, 64'(CR_AVAIL) == 64'("REG"))
  logic zcrn_ca02h;
`ifdef CCV_MUT_QSC_NO_CR
  assign zcrn_ca02h = 1'b0;
`else
  assign zcrn_ca02h = zcq_ca02h != ($clog2(CR_DEPTH + 1))'(CR_DEPTH);
`endif
  ccv_common_cr_src #(
    .FLOPPED (1'b0),
    .DEPTH   (CR_DEPTH),
    .AVAIL   (CR_AVAIL),
    .PAY_W   (2 * WSA)
  ) u_zero (
    .clk       (rau_core_clk),
    .rst_n     (rsto_cr02h_n),
    .want      (zwant_ca02h),
    .stall     (dead_ca01h),
    .credit_in (zcr_ca01h),
    .refund_n  (1'b0),
    .lead_d    (1'b0),
    .pay_d     (zpay_q_ca02h),
    .go        (zgo_ca02h),
    .valid_o   (zv_ca02h),
    .lead_o    (),
    .pay_o     (zp_ca03h),
    .count_q   (zcq_ca02h),
    .thr_q     ()
  );
  // A shift register written only at a push (one gate; CG-4), the oldest at
  // the count's top, the count a thermometer (zt[i]: more than i queued).
  logic [ZD-1:0] zt_q_ca02h;
  logic zpop_ca02h;
  assign zpop_ca02h = zdc_ca01h & zt_q_ca02h[0];
  logic [WZI-1:0] zhd_ca02h;
  always_comb begin
    zhd_ca02h = '0;
    for (int i = 0; i < ZD; i++)
      if (zt_q_ca02h[i] & ((i + 1 < ZD) ? !zt_q_ca02h[(i + 1) % ZD] : 1'b1)) zhd_ca02h |= zq_q_ca02h[i];
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) zgq_q_ca02h <= 1'b0;
    else          zgq_q_ca02h <= zgo_ca02h;
  end
  always_ff @(posedge rau_core_clk) begin  if (zpay_en_ca02h) zpq_q_ca02h <= zpi_ca02h; end
  logic zq_en_ca02h;
  assign zq_en_ca02h = zgq_q_ca02h | zdc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) zt_q_ca02h <= '0;
    else if (zq_en_ca02h) begin
      if (zgq_q_ca02h & !zpop_ca02h)      zt_q_ca02h <= {zt_q_ca02h[ZD-2:0], 1'b1};
      else if (zpop_ca02h & !zgq_q_ca02h) zt_q_ca02h <= {1'b0, zt_q_ca02h[ZD-1:1]};
    end
  end
  logic zqs_en_ca02h;
  assign zqs_en_ca02h = zgq_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    // reset to 15 (no slot), so the reset zero's 0 is a change
    if (rst_r02h) for (int i = 0; i < ZD; i++) zq_q_ca02h[i] <= '1;
    else if (zqs_en_ca02h) begin
      zq_q_ca02h[0] <= zpq_q_ca02h;
      for (int i = 1; i < ZD; i++) zq_q_ca02h[i] <= zq_q_ca02h[i - 1];
    end
  end
  // The reset zero: pending from reset until sent, done at its zero_done.
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      rzp_q_ca02h <= 1'b1;
      rzd_q_ca02h <= 1'b0;
    end else if (zq_en_ca02h) begin
      rzp_q_ca02h <= rzp_q_ca02h & !zgq_q_ca02h;
      rzd_q_ca02h <= rzd_q_ca02h | (zpop_ca02h & !dead_ca01h & (zhd_ca02h == '0));
    end
  end
  logic [NS-1:0] zfree_ca02h;
  assign zfree_ca02h = (zpop_ca02h & !dead_ca01h & (zhd_ca02h != '0)) ?
                              (NS'(1) << (zhd_ca02h - WZI'(1))) : NS'(0);

  // Slot state: admission, the drain, the zero's send and done.
  // (a slot's zero follows the reset zero's done: zdc before rzd is the reset's,
  // which changes no slot)
  logic st_en_ca02h;
  assign st_en_ca02h = (jl_ca02h & allok_ca02h) | (rzd_q_ca02h & dpr_q_ca02h) | dfq_q_ca02h | (|zpd_q_ca02h) | (zdc_ca01h & rzd_q_ca02h);
  logic [1:0] st_d_ca02h [NS];
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      st_d_ca02h[s] = st_q_ca02h[s];
      if (succ_ca02h && sp_ca02h[s])  st_d_ca02h[s] = ST_BUSY;
      else if (drz_ca02h[s])          st_d_ca02h[s] = ST_ZERO;
      else if (drn_ca02h[s])          st_d_ca02h[s] = ST_FREE;
      else if (zfree_ca02h[s])        st_d_ca02h[s] = ST_FREE;
    end
  end
  // The lowest FREE after the edge, less a slot a drain frees at this edge
  // (its late bits stay off the priority; NGD-3): that slot joins the pick a
  // cycle later (dfq refreshes it) and slot_ok is |sp, so no search sees it
  // FREE before. Both candidates are registered, without the admission (spf;
  // dead, no zero's done, selects last) and less its slot (spx); the
  // admission (succ, the latest term) is a bit (sps) that selects after.
  logic [NS-1:0] zf0_ca02h;
  assign zf0_ca02h = (zpop_ca02h & (zhd_ca02h != '0)) ? (NS'(1) << (zhd_ca02h - WZI'(1))) : NS'(0);
  logic [NS-1:0] sfn_ca02h;
  assign sfn_ca02h = sfree_ca02h | zf0_ca02h;
  logic [NS-1:0] sfs_ca02h;
  assign sfs_ca02h = sfn_ca02h & ~sp_ca02h;
  logic [NS-1:0] spx_d_ca02h;
  assign spx_d_ca02h = sfs_ca02h & ~(sfs_ca02h - NS'(1));
  logic [NS-1:0] spf_d_ca02h;
  assign spf_d_ca02h = dead_ca01h ? (sfree_ca02h & ~(sfree_ca02h - NS'(1))) : (sfn_ca02h & ~(sfn_ca02h - NS'(1)));
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) dfq_q_ca02h <= 1'b0;
    else          dfq_q_ca02h <= drain_free_ca02h;
  end
  // slive's own flops (NGD-7: the state's decode is not an output's flop)
  (* keep *) logic [NS-1:0] slvo_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      for (int s = 0; s < NS; s++) st_q_ca02h[s] <= ST_FREE;
      zpd_q_ca02h  <= '0;
      slvo_q_ca02h <= '0;
      spf_q_ca02h  <= NS'(1);
      spx_q_ca02h  <= NS'(1);
      sps_q_ca02h  <= 1'b0;
    end else if (st_en_ca02h) begin
      spf_q_ca02h <= spf_d_ca02h;
      spx_q_ca02h <= spx_d_ca02h;
      sps_q_ca02h <= succ_ca02h;
      for (int s = 0; s < NS; s++) begin
        st_q_ca02h[s]   <= st_d_ca02h[s];
        slvo_q_ca02h[s] <= st_d_ca02h[s] == ST_BUSY;
        zpd_q_ca02h[s]  <= (zpd_q_ca02h[s] & !(zgo_ca02h & zpk_ca02h[s])) | drz_ca02h[s];
      end
    end
  end
  // Slot fields: the CTA id at the admission (j = 9) into the lowest FREE
  // slot; the grid, SPM and barrier rows a cycle later from the staged
  // admission (R4), bypassed (sbe, sle, sgm) in that cycle.
  for (genvar s = 0; s < NS; s++) begin : g_slf
    logic sct_en_ca02h;   // not at a failed search (own flops)
    assign sct_en_ca02h = jl_ca02h & allok_ca02h & sp_ca02h[s] & !hcap_q_ca02h;
    always_ff @(posedge rau_core_clk) begin  if (sct_en_ca02h) sct_q_ca02h[s] <= hn_q_ca02h; end
    logic slr_en_ca02h;   // not the bypass's select (synthesis would fold the gate)
    assign slr_en_ca02h = admv_q_ca02h & abs_q_ca02h[s];
    always_ff @(posedge rau_core_clk) begin
      if (slr_en_ca02h) begin
        sg_q_ca02h[s]  <= isg_q_ca02h;
        sb_q_ca02h[s]  <= isb_q_ca02h;
        sl_q_ca02h[s]  <= isl_q_ca02h;
        snr_q_ca02h[s] <= isn_q_ca02h;
        srb_q_ca02h[s] <= ibb_q_ca02h;
        srm_q_ca02h[s] <= frb_ca02h;
        sre_q_ca02h[s] <= ibe_q_ca02h;
      end
    end
  end
  // The age matrix (C15): the new CTA is younger than every slot not FREE.
  // Written at every j = 9 (M2): a failed or aborted search clears a FREE
  // slot's row and marks a FREE slot younger, bits no reader takes.
  // Each row's enable is a real change only (R4).
  for (genvar u = 0; u < NS; u++) begin : g_syg
    // (a FREE row's enable may fire; its data then holds it)
    // (a row never holds its own bit: the new slot's row is always enabled;
    // a FREE row holds)
    logic syg_en_ca02h;
    assign syg_en_ca02h = jl_ca02h & ((sp_ca02h[u] & (syg_q_ca02h[u] != '0)) | (!sfree_ca02h[u] & ((sp_ca02h & ~syg_q_ca02h[u]) != '0)));
    always_ff @(posedge rau_core_clk) begin
      if (syg_en_ca02h) begin
        syg_q_ca02h[u]  <= sp_ca02h[u] ? NS'(0) : (syg_q_ca02h[u] | (sfree_ca02h[u] ? NS'(0) : sp_ca02h));
        sygo_q_ca02h[u] <= sp_ca02h[u] ? NS'(0) : (syg_q_ca02h[u] | (sfree_ca02h[u] ? NS'(0) : sp_ca02h));
      end
    end
  end
  // The barrier map: a slot's run taken at its admission, freed at the syu
  // free's capture (rau_ctx's send flop, a cycle after the model's event).
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) sfvc_ca02h <= 1'b0;
    else          sfvc_ca02h <= sfv_ca01h;
  end
  always_ff @(posedge rau_core_clk) begin  sfsc_ca02h <= sfs_ca01h; end   // read only with sfvc
  always_comb begin
    // each slot's run decoded from its flops, then the captured slot's taken
    // (the decode stays off the capture's path)
    for (int u = 0; u < NS; u++) begin
      for (int i = 0; i < NB; i++)
        srd_ca02h[u][i] = (7'(i) >= 7'(srb_q_ca02h[u])) & (7'(i) < sre_q_ca02h[u]);
    end
    brel_ca02h = '0;
    for (int u = 0; u < NS; u++) if (sfsc_ca02h == WSL'(u)) brel_ca02h = srd_ca02h[u];
    // the staged admission's run taken (frm holds until the next j = 2):
    // C7 reads this; the captured release only reaches the map's flops
    // (release late, R4)
    bfn_ca02h = bf_q_ca02h & ~(ibv_q_ca02h ? frm_q_ca02h : NB'(0));
    bf_ca02h  = bfn_ca02h | (sfvc_ca02h ? brel_ca02h : NB'(0));
  end
  // C2 (WA re:WI-54): a gate per 8 barriers, enabled on its overlap with
  // the staged run (ibv, frm's bytes) or the captured release's slot's run
  // (its bytes, stored with the row).
  logic [NB/8-1:0] bfe_ca02h;
  always_comb begin
    logic [NB/8-1:0] rlb;
    rlb = '0;
    for (int u = 0; u < NS; u++) if (sfsc_ca02h == WSL'(u)) rlb = srm_q_ca02h[u];
    bfe_ca02h = (ibv_q_ca02h ? frb_ca02h : '0) | (sfvc_ca02h ? rlb : '0);
  end
  for (genvar b = 0; b < NB / 8; b++) begin : g_bf
    logic bf_en_ca02h;
    assign bf_en_ca02h = bfe_ca02h[b];
    always_ff @(posedge rau_core_clk) begin
      if (rst_r02h) bf_q_ca02h[b * 8 +: 8] <= '1;
      else if (bf_en_ca02h) bf_q_ca02h[b * 8 +: 8] <= bf_ca02h[b * 8 +: 8];
    end
  end

  // ---- Per-entry live CTAs and the levels out ------------------------------------
  logic [NS-1:0] sgm_ca02h [NG];                 // sgm[e][s]: slot s holds grid e
  always_comb begin
    for (int e = 0; e < NG; e++)
      for (int u = 0; u < NS; u++)
        sgm_ca02h[e][u] = abs_q_ca02h[u] ? (isg_q_ca02h == WGE'(e)) : (sg_q_ca02h[u] == WGE'(e));
  end
  // exh changes only at an accept or an exhaust (one CTA left at j = 9).
  // nol (C3): a drain is applied only under dpr, so its gate is of this
  // module's flops; its reader is rau_intake's done and killed decision,
  // a cycle later (WI-48).
  logic exh_en_ca02h;
  // an accept clears its entry's exh, and only a free entry is accepted, which
  // has no live CTA (nolo): exh's of entries still live wait for their free
  assign exh_en_ca02h = (aldc_ca01h & (|(exh_q_ca02h & nolo_q_ca02h))) | (jl_ca02h & hl1_q_ca02h & allok_ca02h & !admv_q_ca02h);
  logic nol_en_ca02h;
  assign nol_en_ca02h = (aldc_ca01h & !(&nolo_q_ca02h)) | (jl_ca02h & allok_ca02h & (|(nolo_q_ca02h & hs_q_ca02h))) | (rzd_q_ca02h & dpr_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) dpr_q_ca02h <= 1'b0;
    else          dpr_q_ca02h <= dpr_d_ca02h;
  end
  logic [NG-1:0] exhd_ca02h, nold_ca02h;
  always_comb begin
    for (int e = 0; e < NG; e++) begin
      exhd_ca02h[e] = !eacc_ca01h[e] & (exh_q_ca02h[e] | (exh_now_ca02h & hs_q_ca02h[e]));
      // No live CTA: no slot of the grid stays BUSY and none is admitted (the
      // live count is the grid's BUSY slots; an entry is re-accepted only free).
      // dead (arriving late) only selects: drn is 0 under it (IN-29, NGD-3)
      nold_ca02h[e] = eacc_ca01h[e] | (!(succ_ca02h & hs_q_ca02h[e]) &
                      (dead_ca01h ? ((sbusy_ca02h & sgm_ca02h[e]) == '0)
                                  : ((sbusy_ca02h & ~drn0_ca02h & sgm_ca02h[e]) == '0)));
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      exh_q_ca02h  <= '0;
      exho_q_ca02h <= '0;
    end else if (exh_en_ca02h) begin
      exh_q_ca02h  <= exhd_ca02h;
      exho_q_ca02h <= exhd_ca02h;
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h)          nolo_q_ca02h <= '1;
    else if (nol_en_ca02h) nolo_q_ca02h <= nold_ca02h;
  end

  // ---- The admission to rau_ctx -----------------------------------------------------
  (* keep *) logic [WGE-1:0] admg_q_ca02h;
  (* keep *) logic [NG-1:0]  msel_q_ca02h;
  (* keep *) logic [WCT-1:0] admct_q_ca02h;
  (* keep *) logic [WGB-1:0] admsb_q_ca02h;
  (* keep *) logic [WGR-1:0] admsl_q_ca02h;
  (* keep *) logic [WBB-1:0] admbb_q_ca02h;
  (* keep *) logic [WBC-1:0] admbc_q_ca02h;
  (* keep *) logic [WW-1:0]  admw_q_ca02h;
  logic adm_en_ca02h;
  assign adm_en_ca02h = (jl_ca02h & allok_ca02h) | admv_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) begin
      admv_q_ca02h  <= 1'b0;
      admvo_q_ca02h <= 1'b0;
      abs_q_ca02h   <= '0;
      ibv_q_ca02h   <= 1'b0;
    end else if (adm_en_ca02h) begin
      ibv_q_ca02h   <= succ_ca02h & (hbc_q_ca02h != '0);
      admv_q_ca02h  <= succ_ca02h;
      admvo_q_ca02h <= succ_ca02h;
      abs_q_ca02h   <= succ_ca02h ? sp_ca02h : NS'(0);
    end
  end
  logic admp_en_ca02h;   // succ is allok less the kills and the hold
  assign admp_en_ca02h = jl_ca02h & allok_ca02h & !hcap_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (admp_en_ca02h) begin
      admso_q_ca02h <= spi_ca02h;
      admm_q_ca02h  <= fct_q_ca02h;
      admmo_q_ca02h <= fct_q_ca02h;
      admwk_q_ca02h <= wkn_ca02h;
      admg_q_ca02h  <= hsi_ca02h;
      msel_q_ca02h  <= hs_q_ca02h;
      admct_q_ca02h <= hn_q_ca02h;
      admsb_q_ca02h <= (hgr_q_ca02h != '0) ? fsb_q_ca02h : WGB'(0);
      admsl_q_ca02h <= (hgr_q_ca02h != '0) ? fsl_q_ca02h : WGR'(0);
      admbb_q_ca02h <= (hbc_q_ca02h != '0) ? fbb_ca02h : WBB'(0);
      admbc_q_ca02h <= hbc_q_ca02h;
      admw_q_ca02h  <= hw_q_ca02h;
      isg_q_ca02h   <= hsi_ca02h;
      isb_q_ca02h   <= (hgr_q_ca02h != '0) ? fsb_q_ca02h : WGB'(0);
      isl_q_ca02h   <= (hgr_q_ca02h != '0) ? fsl_q_ca02h : WGR'(0);
      ibb_q_ca02h   <= (hbc_q_ca02h != '0) ? fbb_ca02h : WBB'(0);
      ibe_q_ca02h   <= (hbc_q_ca02h != '0) ? 7'(fbb_ca02h) + 7'(hbc_q_ca02h) : 7'd0;
      isn_q_ca02h   <= hgr_q_ca02h != '0;
    end
  end

  // C1's dirty flop for fbo: set by any write of its sources (bf, ibv, frm,
  // the head's shape), cleared at its capture; set at reset.
  logic fbs_ca02h;
  assign fbs_ca02h = (|bfe_ca02h) | adm_en_ca02h | c2_en_ca02h | hd_en_ca02h;
  logic fbd_en_ca02h;
  assign fbd_en_ca02h = fbo_en_ca02h | fbs_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h)          fbd_q_ca02h <= 1'b1;
    else if (fbd_en_ca02h) fbd_q_ca02h <= fbs_ca02h;
  end
  // hcap's sources: the CTA id's step and a slot to FREE.
  assign hsrc_ca02h = admv_q_ca02h | dfq_q_ca02h | (|zfree_ca02h);   // a drain's slot joins sp at dfq's edge

  // C1 (WA re:WI-54): out of a search, the candidate's end and the j = 1
  // capture (fsb 0, fsl the head's granules) read only the head's granules
  // and slot 0's limit; they reload only when a search, the head's shape or
  // an admission wrote those since the last capture (sd).
  logic sd_q_ca02h;
  logic sds_ca02h;
  assign sds_ca02h = act_ca02h | act_q_ca02h | hd_en_ca02h | admv_q_ca02h;
  logic sdc_ca02h;
  assign sdc_ca02h = may_ca02h & sd_q_ca02h;
  logic cne_en_ca02h;
  assign cne_en_ca02h = act_ca02h | sdc_ca02h;
  logic fsl_en_ca02h;
  assign fsl_en_ca02h = (act_ca02h & !fsv_q_ca02h) | sdc_ca02h;
  logic sd_en_ca02h;
  assign sd_en_ca02h = sdc_ca02h | sds_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h)         sd_q_ca02h <= 1'b1;
    else if (sd_en_ca02h) sd_q_ca02h <= sds_ca02h;
  end
  always_ff @(posedge rau_core_clk) begin
    if (cne_en_ca02h) cne_q_ca02h <= (WGR + 1)'(cnn_ca02h) + (WGR + 1)'(hgr_q_ca02h);
  end
  always_ff @(posedge rau_core_clk) begin
    if (fsl_en_ca02h) begin
      fsb_q_ca02h <= cand_ca02h[WGB-1:0];
      fsl_q_ca02h <= cend_ca02h[WGR-1:0];
    end
  end

  // ---- Counters (ocnt 1-6): admissions, waits by contexts, CTA slot, SPM,
  // barriers, dirty. A failed search counts each short resource once (C9).
  (* keep *) logic [31:0] cnt_q_ca02h [NCN];
  (* keep *) logic [31:0] cnto_q_ca02h [NCN];     // the output's copies (NGD-7)
  logic [NCN-1:0] cnz_q_ca02h;                    // each counter is nonzero
  logic [NCN-1:0] cinc_ca02h, cclr_ca02h;
  logic dirty_ca02h;
  assign dirty_ca02h = |((sbusy_ca02h & sret_ca01h & snz_ca02h) | (~sfree_ca02h & ~sbusy_ca02h & snz_ca02h));
  assign cinc_ca02h = {fail_ca02h & !spm_ok_ca02h & dirty_ca02h, fail_ca02h & !bar_ok_ca02h,
                       fail_ca02h & !spm_ok_ca02h, fail_ca02h & !slot_ok_ca02h,
                       fail_ca02h & !ctx_ok_ca02h, succ_ca02h};
  always_comb begin
    for (int i = 0; i < NCN; i++) cclr_ca02h[i] = ccc_q_ca02h & (cci_q_ca02h == 4'(i + 1));
  end
  // M2: the increments are captured at j = 9 and counted a cycle later, so
  // each counter's enable is of this module's flops.
  logic [NCN-1:0] cincq_ca02h;
  // One gate with the nonzero bits (CG-4: 6 flops alone): a search's end,
  // the cycle after, or a clear of a nonzero counter; cinc is zero but at j = 9.
  logic [NCN-1:0] cnz_d_ca02h;
  logic cz_en_ca02h;
  assign cz_en_ca02h = jl_ca02h | (|cincq_ca02h) | (|(cclr_ca02h & cnz_q_ca02h));
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) begin
      cincq_ca02h <= '0;
      cnz_q_ca02h <= '0;
    end else if (cz_en_ca02h) begin
      cincq_ca02h <= cinc_ca02h;
      cnz_q_ca02h <= cnz_d_ca02h;
    end
  end
  for (genvar i = 0; i < NCN; i++) begin : g_cnt
    // a clear of a zero counter changes nothing (CG-3)
    logic cnt_en_ca02h;
    assign cnt_en_ca02h = cincq_ca02h[i] | (cclr_ca02h[i] & cnz_q_ca02h[i]);
    // and-or, not a hold mux: a mux would fold to a gate of its own (CG-4)
    assign cnz_d_ca02h[i] = (cnz_q_ca02h[i] & !cclr_ca02h[i]) | cincq_ca02h[i];
    // A clear restarts at the captured increment; a held counter saturates.
    logic [31:0] cnd_ca02h;
    assign cnd_ca02h = cclr_ca02h[i] ? 32'(cincq_ca02h[i])
                          : (!(&cnt_q_ca02h[i])) ? cnt_q_ca02h[i] + 32'd1 : cnt_q_ca02h[i];
    always_ff @(posedge rau_core_clk) begin
      if (o_rst_r02h) begin
        cnt_q_ca02h[i]  <= '0;
        cnto_q_ca02h[i] <= '0;
      end else if (cnt_en_ca02h) begin
        cnt_q_ca02h[i]  <= cnd_ca02h;
        cnto_q_ca02h[i] <= cnd_ca02h;
      end
    end
    assign ocnt_ca02h[i * 32 +: 32] = cnto_q_ca02h[i];
  end

  // ---- Outputs ---------------------------------------------------------------------
  assign adm_v_ca02h  = admvo_q_ca02h;
  assign adm_s_ca02h  = admso_q_ca02h;
  assign adm_m_ca02h  = admmo_q_ca02h;
  assign adm_wk_ca02h = admwk_q_ca02h;
  assign adm_g_ca02h  = admg_q_ca02h;
  assign msel_ca02h   = msel_q_ca02h;
  assign adm_ct_ca02h = admct_q_ca02h;
  assign adm_sb_ca02h = admsb_q_ca02h;
  assign adm_sl_ca02h = admsl_q_ca02h;
  assign adm_bb_ca02h = admbb_q_ca02h;
  assign adm_bc_ca02h = admbc_q_ca02h;
  assign adm_w_ca02h  = admw_q_ca02h;
  assign exh_ca02h    = exho_q_ca02h;
  assign nol_ca02h    = nolo_q_ca02h;
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      syg_ca02h[s * NS +: NS]      = sygo_q_ca02h[s];
      sctaid_ca02h[s * WCT +: WCT] = sct_q_ca02h[s];
    end
  end
  // slive is BUSY here (LIVE or RETIRING; RETIRING is rau_ctx's)
  assign slive_ca02h = slvo_q_ca02h;

  // ---- Assertions ------------------------------------------------------------------
  `CCV_ASSERT(admit_bar_still_free, !(jl_ca02h && hbc_q_ca02h != '0 && fbv_q_ca02h &&
                                      (bf_ca02h & frm_q_ca02h) != frm_q_ca02h))
  `CCV_ASSERT(admit_ctx_still_free, !(jl_ca02h && fce_q_ca02h && (fct_q_ca02h & ~cf_ca02h) != '0))
  `CCV_ASSERT(admit_ld_before_v, !(acc_v_ca01h && !aldc_ca01h))
  `CCV_ASSERT(admit_spm_idle_at_start, !(start_ca02h && (act_q_ca02h || cnd_q_ca02h != '0)))
  `CCV_ASSERT(admit_zero_fifo, !(zdc_ca01h && !zt_q_ca02h[0]))
  // a drain's condition holds only where its gate is open (C3: crl leads crd)
  `CCV_ASSERT(admit_drain_gated, !((|drc_ca02h) && !dpr_q_ca02h))
  `CCV_ASSERT(admit_zero_fifo_full, !(zgq_q_ca02h && zt_q_ca02h[ZD-1] && !zpop_ca02h))
  // ---- channel ends and the sibling level (WA re:WI-108; WI-106 (i), (6)) ----
  // A, own flops: the reset zero pending, a zero sending or awaiting its
  // zero_done, a slot zeroing. (The model's A also holds a grid accepted or
  // launching and the intake's staging: both are inside the I | staging the
  // wake ORs in.) Read from flops only, so the copy holds A a cycle late.
  // A slot is ZEROING exactly while its zero pends (zpd), sends (zgq) or
  // waits its done in the FIFO (zt): no decode of st_q, whose compare sits
  // on the kill inputs' paths (NGD-3).
  logic alc_ca02h;
  assign alc_ca02h = rzp_q_ca02h | zgq_q_ca02h | zt_q_ca02h[0] | (|zpd_q_ca02h);
  logic aln_ca02h;   // from flops only (NGD-3: the slots' next state sits behind the kill inputs)
  assign aln_ca02h = alc_ca02h | zt_q_ca02h[1] | zcrn_ca02h;   // and CR (WA rev 244)
`ifdef CCV_MUT_WAKE_RST0   // control c1: the wake reset to 0
  localparam logic WKR = 1'b0;
`else
  localparam logic WKR = 1'b1;   // reset to 1 (WI-107): held through reset
`endif
  (* keep *) logic alo_q_ca02h;   // ungated (counted in the allowance)
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) alo_q_ca02h <= 1'b1;
    else            alo_q_ca02h <= aln_ca02h;
  end
  assign alv_ca02h = alo_q_ca02h;
  // rau_intake's I lands in an ungated input flop: the wake reads own flops only (CG-5)
  logic ilv_q_ca02h;
  always_ff @(posedge rau_core_clk) ilv_q_ca02h <= ilv_ca01h;
  (* keep *) logic zwk_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) zwk_q_ca02h <= WKR;
    else            zwk_q_ca02h <= alc_ca02h | ilv_q_ca02h;
  end
  assign zwk_ca02h = zwk_q_ca02h;
  (* keep *) logic ckzd_q_ca01h;   // the credit: one flop from the landing valid
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) ckzd_q_ca01h <= 1'b0;
    else            ckzd_q_ca01h <= zdv_ca00h;
  end
  assign zd_cr_ca01h = ckzd_q_ca01h;
  assign zd_sl_ca01h = 1'b0;

endmodule
`undef CCV_CLK
`undef CCV_RST
