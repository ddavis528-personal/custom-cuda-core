//===-- rau_ctx.sv - RAU's contexts, tier 1, demotion and migration -------===//
//
// The third module of the RAU tab's RTL partition (WA-33; RAU tab rev 158,
// module row 3): the warp contexts, the tier-1 map and its ranks, the ready
// order (an age matrix), demotion and the fallback, the migration sequencer
// and the place map, the per-slot admission sends and retire state, and ten
// counters (ocnt 0, 7-15). It owns ooe_alloc, ooe_demote, syu_alloc,
// miu_cta, fet_launch, rcu_mig, fet_mig and pca_mig, and takes status,
// drained, mig_done, syu_ready and miu_ready.
//
// Timing, in the model's cycles (sim/rau/notes/ctx-design.md). State flops
// hold M(t) during t; a cycle's decisions read them, and its sends' effects
// and takes are its next-state logic, in the model's order (Core::decide,
// then the register half). An output the model sends at t is its valid
// flop in t + 1 and its payload in t + 2, the payload loaded from the
// send's pick register and the tables, which hold. The model alignments
// this module assumes are WI-61 Q3: the admission's contexts written at the
// end of adm_v's cycle (rau_admit's adm_ld a cycle ahead), and the kill's
// end applied at the end of kend's cycle, which counts as a kill here.
//
// FIRST CUT: functionally exact against test/rau/ctx_tb.cpp; the clock
// gating and the depth split (pick register, kept copies) follow from the
// unit's measurements.
//
// Reset: rst_n flopped twice, the second stage a kept copy per group (RST-2).
//
// The reference is sim/rau/rau_core.cpp; test/rau/ctx_tb.cpp holds this
// module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK rau_core_clk
`define CCV_RST rst_r02h
module rau_ctx #(
  parameter int CR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH,
  parameter     CR_AVAIL = "REG",
  // The model's knobs (WI-61 Q4)
  parameter int DEMOTE   = 0,          // 0 occmo3 or mlc, 1 fallback, 2 off
  parameter bit EVICT    = 1'b0,       // CCV_RAU_RULE=evict: no occmo3
  parameter bit SWAP     = 1'b0,       // CCV_RAU_MODE=swap
  parameter bit RESTORE  = 1'b1,
  parameter bit PROV     = 1'b0,       // CCV_RAU_READY=0
  parameter int MIG_MAX  = ccv_params_pkg::CCV_TIER1_WARPS,
  parameter bit CONC     = 1'b1,
  parameter int SLOT_ORD = 0,          // 0 launch, 1 restore, 2 age
  parameter int PLACES   = ccv_params_pkg::CCV_PCA_PLACES,
  parameter bit FALLBACK = 1'b1,
  localparam int NW  = ccv_params_pkg::CCV_WARP_CONTEXTS,          // 32
  localparam int NT  = ccv_params_pkg::CCV_TIER1_WARPS,            // 4
  localparam int NS  = ccv_prov_pkg::CCV_P_MAX_CTA,                // 8
  localparam int NG  = ccv_prov_pkg::CCV_P_GRID_ENTRIES,           // 8
  localparam int NP  = ccv_params_pkg::CCV_PCA_PLACES,             // 31
  localparam int WW  = $clog2(NW),                                 // 5
  localparam int WT1 = $clog2(NT),                                 // 2
  localparam int WSL = $clog2(NS),                                 // 3
  localparam int WGE = $clog2(NG),                                 // 3
  localparam int WPL = ccv_params_pkg::CCV_W_PCA_PLACE,            // 5
  localparam int WCT = ccv_params_pkg::CCV_W_CTAID,                // 32
  localparam int WRC = ccv_params_pkg::CCV_W_RETIRED_CNT,          // 8
  localparam int WMO = ccv_prov_pkg::CCV_P_W_RAU_MO,               // 2
  localparam int MOT = ccv_prov_pkg::CCV_P_RAU_MO_THRESH,          // 3
  localparam int WDT = ccv_prov_pkg::CCV_W_DEMOTION_THRESHOLD,     // 16
  localparam int WAS = ccv_params_pkg::CCV_W_ASID,                 // 8
  localparam int WSA = ccv_params_pkg::CCV_W_SPM_ADDR,             // 17
  localparam int WTH = 11,                                         // T
  localparam int WGB = 10,                                         // SPM base, granules
  localparam int WGR = 11,                                         // SPM limit, granules
  localparam int WBB = 6,                                          // barrier base
  localparam int WBC = 5,                                          // barrier count
  localparam int WWP = 6,                                          // warps per CTA
  localparam int DRR = ccv_params_pkg::CCV_LAT_HOP + ccv_params_pkg::CCV_LAT_DRAIN_SLACK,   // kDrainRead, 3
  localparam int NCN = 10
) (
  input  logic                 rau_core_clk,
  input  logic                 rst_n,
  // ccv_ooe_rau_status
  input  logic                 stv_ca00h,
  input  logic [WW-1:0]        stw_ca01h,
  input  logic                 ft_ca01h,
  input  logic                 stl_ca01h,      // stalled
  input  logic                 mlc_ca01h,      // mlc_miss_seen
  input  logic [WRC-1:0]       ret_ca01h,      // retired_since_restore
  input  logic                 ex_ca01h,       // exited
  input  logic [WMO-1:0]       mo_ca01h,       // memops_out
  // ccv_ooe_rau_drained
  input  logic                 drv_ca00h,
  input  logic [WW-1:0]        drw_ca01h,
  input  logic                 dref_ca01h,     // refused
  // ccv_pca_rau_mig_done
  input  logic                 mdv_ca00h,
  input  logic [WW-1:0]        mdw_ca01h,
  input  logic                 mdd_ca01h,      // direction
  input  logic                 ue_ca01h,
  // ccv_syu_rau_ready, ccv_miu_rau_ready
  input  logic                 syv_ca00h,
  input  logic [WW-1:0]        syw_ca01h,
  input  logic                 mrv_ca00h,
  input  logic [WW-1:0]        mrw_ca01h,
  // the owned channels' credits
  input  logic                 aocr_ca01h,     // ooe_alloc
  input  logic                 dmcr_ca01h,     // ooe_demote
  input  logic                 sycr_ca01h,     // syu_alloc
  input  logic                 mccr_ca01h,     // miu_cta
  input  logic                 flcr_ca01h,     // fet_launch
  input  logic                 rmcr_ca01h,     // rcu_mig
  input  logic                 fmcr_ca01h,     // fet_mig
  input  logic                 pmcr_ca01h,     // pca_mig
  // rau_admit
  input  logic                 adm_ld_ca00h,   // adm_v may come next cycle (WI-61 Q1)
  input  logic                 adm_v_ca01h,
  input  logic [WSL-1:0]       adm_s_ca01h,
  input  logic [NW-1:0]        adm_m_ca01h,
  input  logic [WGE-1:0]       adm_g_ca01h,
  input  logic [WGB-1:0]       adm_sb_ca01h,
  input  logic [WGR-1:0]       adm_sl_ca01h,
  input  logic [WBB-1:0]       adm_bb_ca01h,
  input  logic [WBC-1:0]       adm_bc_ca01h,
  input  logic [WWP-1:0]       adm_w_ca01h,
  input  logic [NS*NS-1:0]     syg_ca01h,      // younger[s][u]: slot u is younger than s
  input  logic [NS*WCT-1:0]    sct_ca01h,      // each slot's ctaid (0 / 20; WA re:WI-61 Q5)
  // rau_intake
  input  logic [WDT-1:0]       dt_ca01h,       // demotion_threshold
  input  logic [WRC-1:0]       pt_ca01h,       // progress_threshold (P)
  input  logic [WAS-1:0]       asid_ca01h,
  input  logic [NG*WTH-1:0]    gth_ca01h,
  input  logic [63:0]          fpc_ca01h,
  input  logic [47:0]          fclo_ca01h,
  input  logic [47:0]          fchi_ca01h,
  input  logic [63:0]          mlb_ca01h,
  input  logic [63:0]          mcb_ca01h,
  input  logic [63:0]          mcl_ca01h,
  input  logic [47:0]          mlo_ca01h,
  // rau_kill
  input  logic                 kv_ca01h,
  input  logic [2:0]           kkind_ca01h,
  input  logic [NG:0]          kph_ca01h,
  input  logic                 kwait_ca01h,
  input  logic [1:0]           krk_ca01h,      // the waiting kill's kind: 0 host, 1 fault, 2 machine check
  input  logic                 kend_ca01h,
  input  logic                 dead_ca01h,
  input  logic                 kpf_ca01h,
  input  logic [NW-1:0]        kmask_c_ca01h,
  input  logic [1:0]           bu_ca01h,       // CSR 0x24: demote off, restore off (WA re:WI-61 Q4)
  input  logic                 cclr_v_ca01h,
  input  logic [3:0]           cclr_i_ca01h,
  // ccv_rau_ooe_alloc
  output logic                 aov_ca02h,
  output logic [1:0]           aop_ca03h,
  output logic [WW-1:0]        aow_ca03h,
  output logic [WT1-1:0]       aot_ca03h,
  output logic [WCT-1:0]       aoct_ca03h,
  output logic [4:0]           aowic_ca03h,
  output logic [WBC-1:0]       aobc_ca03h,
  output logic [WSL-1:0]       aos_ca03h,
  // ccv_rau_ooe_demote
  output logic                 dmv_ca02h,
  output logic [WW-1:0]        dmw_ca03h,
  // ccv_rau_syu_alloc
  output logic                 syav_ca02h,
  output logic [1:0]           syop_ca03h,
  output logic [WSL-1:0]       sys_ca03h,
  output logic [WBB-1:0]       sybb_ca03h,
  output logic [WBC-1:0]       sybc_ca03h,
  output logic [NW-1:0]        sym_ca03h,
  output logic [WW-1:0]        syw_ca03h,
  output logic [4:0]           syll_ca03h,
  // ccv_rau_miu_cta
  output logic                 mcv_ca02h,
  output logic [WSL-1:0]       mcs_ca03h,
  output logic [WSA-1:0]       mcsb_ca03h,
  output logic [WSA-1:0]       mcsl_ca03h,
  output logic [63:0]          mclb_ca03h,
  output logic [63:0]          mccb_ca03h,
  output logic [63:0]          mccl_ca03h,
  output logic [47:0]          mclo_ca03h,
  // ccv_rau_fet_launch
  output logic                 flv_ca02h,
  output logic [WW-1:0]        flw_ca03h,
  output logic [WT1-1:0]       flt_ca03h,
  output logic [63:0]          flpc_ca03h,
  output logic [95:0]          flcb_ca03h,     // {code_hi, code_lo}
  output logic [WAS-1:0]       flas_ca03h,
  output logic [WSL-1:0]       fls_ca03h,
  output logic [NW-1:0]        flm_ca03h,
  // ccv_rau_rcu_mig, ccv_rau_fet_mig, ccv_rau_pca_mig
  output logic                 rmv_ca02h,
  output logic [WW-1:0]        rmw_ca03h,
  output logic                 rmd_ca03h,
  output logic                 fmv_ca02h,
  output logic [WW-1:0]        fmw_ca03h,
  output logic [WT1-1:0]       fmt_ca03h,
  output logic                 fmd_ca03h,
  output logic                 pmv_ca02h,
  output logic [WW-1:0]        pmw_ca03h,
  output logic                 pmd_ca03h,
  output logic [WPL-1:0]       pmp_ca03h,
  // to rau_admit
  output logic [NW-1:0]        cfree_ca02h,
  output logic                 sfv_ca02h,
  output logic [WSL-1:0]       sfs_ca02h,
  output logic                 rf_ca02h,
  output logic                 apend_ca02h,
  output logic [NS-1:0]        sret_ca02h,
  output logic [NS-1:0]        crd_ca02h,
  // to rau_intake
  output logic [NG-1:0]        fsel_ca02h,
  // to rau_kill
  output logic [NW-1:0]        clive_ca02h,
  output logic [NW*WSL-1:0]    cslot_ca02h,
  output logic [NW*5-1:0]      cwic_ca02h,
  output logic [NS*WGE-1:0]    sgrid_ca02h,
  output logic [WW-1:0]        fw_ca02h,
  output logic [NCN*32-1:0]    ocnt_ca02h
);

  localparam logic [2:0] SF = 3'd0, SQ = 3'd1, SA = 3'd2, SD = 3'd3, SDX = 3'd4,
                         SPK = 3'd5, SPD = 3'd6, SR = 3'd7;
  localparam logic [NP-1:0] PL_INIT = NP'((64'd1 << PLACES) - 64'd1);

  // ---- Reset (RST-1, RST-2) ------------------------------------------------
  logic rst_cr01h_n;
  (* keep *) logic rsts_cr02h_n;   // state
  (* keep *) logic rsto_cr02h_n;   // outputs, credits, counters
  always_ff @(posedge rau_core_clk) begin
    rst_cr01h_n  <= rst_n;
    rsts_cr02h_n <= rst_cr01h_n;
    rsto_cr02h_n <= rst_cr01h_n;
  end
  wire rst_r02h   = !rsts_cr02h_n;
  wire o_rst_r02h = !rsto_cr02h_n;

  // ---- Lead captures (1 flop each, ungated; WA-33) -----------------------
  logic stc_ca01h, drc_ca01h, mdc_ca01h, syc_ca01h, mrc_ca01h, ldc_ca01h;
  logic kvq_q_ca02h, ccc_q_ca02h;
  logic [3:0] cci_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      stc_ca01h   <= 1'b0;
      drc_ca01h   <= 1'b0;
      mdc_ca01h   <= 1'b0;
      syc_ca01h   <= 1'b0;
      mrc_ca01h   <= 1'b0;
      ldc_ca01h   <= 1'b0;
      kvq_q_ca02h <= 1'b0;
      ccc_q_ca02h <= 1'b0;
    end else begin
      stc_ca01h   <= stv_ca00h;
      drc_ca01h   <= drv_ca00h;
      mdc_ca01h   <= mdv_ca00h;
      syc_ca01h   <= syv_ca00h;
      mrc_ca01h   <= mrv_ca00h;
      ldc_ca01h   <= adm_ld_ca00h;
      kvq_q_ca02h <= kv_ca01h;
      ccc_q_ca02h <= cclr_v_ca01h;
    end
  end
  always_ff @(posedge rau_core_clk) begin  cci_q_ca02h <= cclr_i_ca01h; end   // read only with ccc

  // ---- State -----------------------------------------------------------------
  // contexts
  logic [2:0]      cst_q_ca02h  [NW];
  logic [WT1-1:0]  ct1_q_ca02h  [NW];
  logic [WSL-1:0]  ccta_q_ca02h [NW];
  logic [4:0]      cwic_q_ca02h [NW];
  logic [WPL-1:0]  cpl_q_ca02h  [NW];
  logic [1:0]      cxa_q_ca02h  [NW];      // exit age, saturating at DRR
  logic [NW-1:0]   crm_q_ca02h, crs_q_ca02h, crst_q_ca02h, cprv_q_ca02h, cow_q_ca02h;
  logic [NW-1:0]   cfp_q_ca02h, cap_q_ca02h, cbp_q_ca02h, cd0_q_ca02h;
  // the ready order
  logic [NW-1:0]   rdy_q_ca02h;
  logic [NW-1:0]   old_q_ca02h  [NW];      // old[w][j]: j is older than w
  // tier 1
  logic [NT-1:0]   t1v_q_ca02h, t1k_q_ca02h;
  logic [WW-1:0]   t1c_q_ca02h  [NT];
  logic [WT1-1:0]  t1r_q_ca02h  [NT];
  // CTA slots
  logic [WGE-1:0]  sgr_q_ca02h  [NS];
  logic [WBB-1:0]  sbb_q_ca02h  [NS];
  logic [WBC-1:0]  sbc_q_ca02h  [NS];
  logic [1:0]      sag_q_ca02h  [NS];      // the last exit's age
  logic [NS-1:0]   scp_q_ca02h, scs_q_ca02h, ssf_q_ca02h, srt_q_ca02h;
  // places and counts
  logic [NP-1:0]   pf_q_ca02h;
  logic [WPL-1:0]  pfc_q_ca02h, prs_q_ca02h;
  logic [2:0]      mig_q_ca02h;
  logic [WW:0]     unx_q_ca02h;
  // the trigger: the last status, registered
  logic            tgv_q_ca02h, tgl_q_ca02h;
  logic [WW-1:0]   tgw_q_ca02h;
  logic [WRC-1:0]  tgr_q_ca02h;
  logic [WMO-1:0]  tgm_q_ca02h;
  // the fallback
  logic [WDT-1:0]  fbc_q_ca02h;
  logic            fbf_q_ca02h, fbwv_q_ca02h, fbr_q_ca02h;
  logic [WW-1:0]   fbw_q_ca02h, fbrw_q_ca02h;
  logic [WT1-1:0]  fbrt_q_ca02h;
  // sends in flight between their halves
  logic            fnv_q_ca02h, d1v_q_ca02h, apq_q_ca02h;
  logic [WW-1:0]   fnw_q_ca02h, d1w_q_ca02h;
  logic [WT1-1:0]  fnt_q_ca02h, d1t_q_ca02h;
  logic [WPL-1:0]  d1p_q_ca02h;
  // decline causes and counted events, registered (counted a cycle later)
  logic [1:0]      dcq_q_ca02h  [6];       // occmo3, P, credit, place, cap, kill
  logic [3:0]      evq_q_ca02h;            // launch, demotion, restore, fallback

  // ---- Next state: the model's cycle --------------------------------------
  logic [2:0]      cst_n  [NW];
  logic [WT1-1:0]  ct1_n  [NW];
  logic [WSL-1:0]  ccta_n [NW];
  logic [4:0]      cwic_n [NW];
  logic [WPL-1:0]  cpl_n  [NW];
  logic [1:0]      cxa_n  [NW];
  logic [NW-1:0]   crm_n, crs_n, crst_n, cprv_n, cow_n, cfp_n, cap_n, cbp_n, cd0_n;
  logic [NW-1:0]   rdy_n, join_n;
  logic [NW-1:0]   old_n  [NW];
  logic [NT-1:0]   t1v_n, t1k_n;
  logic [WW-1:0]   t1c_n  [NT];
  logic [WT1-1:0]  t1r_n  [NT];
  logic [WGE-1:0]  sgr_n  [NS];
  logic [WBB-1:0]  sbb_n  [NS];
  logic [WBC-1:0]  sbc_n  [NS];
  logic [1:0]      sag_n  [NS];
  logic [NS-1:0]   scp_n, scs_n, ssf_n, srt_n;
  logic [NP-1:0]   pf_n;
  logic [WPL-1:0]  pfc_n, prs_n;
  logic [2:0]      mig_n;
  logic [WW:0]     unx_n;
  logic            tgv_n, tgl_n;
  logic [WW-1:0]   tgw_n;
  logic [WRC-1:0]  tgr_n;
  logic [WMO-1:0]  tgm_n;
  logic [WDT-1:0]  fbc_n;
  logic            fbf_n, fbwv_n, fbr_n;
  logic [WW-1:0]   fbw_n, fbrw_n;
  logic [WT1-1:0]  fbrt_n;
  logic            fnv_n, d1v_n, apq_n;
  logic [WW-1:0]   fnw_n, d1w_n;
  logic [WT1-1:0]  fnt_n, d1t_n;
  logic [WPL-1:0]  d1p_n;
  logic [1:0]      dc_n [6];
  logic [3:0]      ev_n;
  logic            rf_n;

  // the cycle's sends (with the credit sources' go)
  logic            ao_w, dm_w, sy_w, mc_w, fl_w, mg_w;
  logic [1:0]      ao_op, sy_op;
  logic [WW-1:0]   ao_wp, dm_wp, sy_wp, mg_wp;
  logic [WT1-1:0]  ao_t, mg_t;
  logic [WSL-1:0]  sy_s;
  logic            mg_d;
  logic [WPL-1:0]  mg_p;
  logic            sf_now;                 // the syu_alloc is a free (sfv)
  logic [NG-1:0]   fsel_n;

  // credit counts at the cycle's start: [0] one or more, [1] two or more
  logic [1:0] aocr_q, dmcr_q, sycr_q, mccr_q, flcr_q, rmcr_q, fmcr_q, pmcr_q;

  // the kill as this module sees it
  logic            killing, dead;
  logic [NW-1:0]   kin, live;

  // scratch for the procedural cycle
  logic            found, dmd, sent, alloc_taken, syu_taken, syu_left, any, launch, to_res, prov;
  logic            restore_ok, launch_cr, cap, occ, cnt, mig3, fbok, wanted, dir0;
  logic [WW-1:0]   w, v, pick, bq, bp, bo;
  logic            hq, hp, ho, hpick;
  logic [WT1-1:0]  slot, tt;
  logic [WSL-1:0]  s;
  logic [WPL-1:0]  pl;
  logic [2:0]      inflight, best;
  logic [NW-1:0]   eq, ep, eo;
  logic [NS-1:0]   had;
  logic [4:0]      wic;
  logic [WT1:0]    nr;
  logic            fw_valid, mcend;
  logic [WW-1:0]   fwait;

  // free-slot order: a before b (WA's D5): its CTA older, else lower wic
  function automatic logic precedes(input logic [WW-1:0] a, input logic [WW-1:0] b,
                                  input logic [WSL-1:0] sa, input logic [WSL-1:0] sb,
                                  input logic [4:0] wa, input logic [4:0] wb,
                                  input logic [NS*NS-1:0] syg);
    precedes = (sa != sb) ? syg[sa * NS + sb] : (wa < wb);
  endfunction

  always_comb begin
    // ---- copies --------------------------------------------------------
    for (int c = 0; c < NW; c++) begin
      cst_n[c] = cst_q_ca02h[c]; ct1_n[c] = ct1_q_ca02h[c]; ccta_n[c] = ccta_q_ca02h[c];
      cwic_n[c] = cwic_q_ca02h[c]; cpl_n[c] = cpl_q_ca02h[c];
      cxa_n[c] = (cxa_q_ca02h[c] == 2'(DRR)) ? cxa_q_ca02h[c] : cxa_q_ca02h[c] + 2'd1;
      old_n[c] = old_q_ca02h[c];
    end
    crm_n = crm_q_ca02h; crs_n = crs_q_ca02h; crst_n = crst_q_ca02h; cprv_n = cprv_q_ca02h;
    cow_n = cow_q_ca02h; cfp_n = cfp_q_ca02h; cap_n = cap_q_ca02h; cbp_n = cbp_q_ca02h;
    cd0_n = cd0_q_ca02h; rdy_n = rdy_q_ca02h; join_n = '0;
    t1v_n = t1v_q_ca02h; t1k_n = t1k_q_ca02h;
    for (int t = 0; t < NT; t++) begin t1c_n[t] = t1c_q_ca02h[t]; t1r_n[t] = t1r_q_ca02h[t]; end
    for (int i = 0; i < NS; i++) begin
      sgr_n[i] = sgr_q_ca02h[i]; sbb_n[i] = sbb_q_ca02h[i];
      sbc_n[i] = sbc_q_ca02h[i];
      sag_n[i] = (sag_q_ca02h[i] == 2'(DRR)) ? sag_q_ca02h[i] : sag_q_ca02h[i] + 2'd1;
    end
    scp_n = scp_q_ca02h; scs_n = scs_q_ca02h; ssf_n = ssf_q_ca02h; srt_n = srt_q_ca02h;
    pf_n = pf_q_ca02h; pfc_n = pfc_q_ca02h; prs_n = prs_q_ca02h; mig_n = mig_q_ca02h;
    unx_n = unx_q_ca02h;
    tgv_n = 1'b0; tgl_n = tgl_q_ca02h; tgw_n = tgw_q_ca02h; tgr_n = tgr_q_ca02h; tgm_n = tgm_q_ca02h;
    fbc_n = fbc_q_ca02h; fbf_n = fbf_q_ca02h; fbwv_n = fbwv_q_ca02h; fbw_n = fbw_q_ca02h;
    fbr_n = fbr_q_ca02h; fbrw_n = fbrw_q_ca02h; fbrt_n = fbrt_q_ca02h;
    fnv_n = 1'b0; fnw_n = fnw_q_ca02h; fnt_n = fnt_q_ca02h;
    d1v_n = 1'b0; d1w_n = d1w_q_ca02h; d1t_n = d1t_q_ca02h; d1p_n = d1p_q_ca02h;
    apq_n = apq_q_ca02h;
    for (int i = 0; i < 6; i++) dc_n[i] = 2'd0;
    ev_n = '0;
    rf_n = 1'b0;
    ao_w = 1'b0; ao_op = '0; ao_wp = '0; ao_t = '0;
    dm_w = 1'b0; dm_wp = '0;
    sy_w = 1'b0; sy_op = '0; sy_wp = '0; sy_s = '0; sf_now = 1'b0;
    mc_w = 1'b0; fl_w = 1'b0;
    mg_w = 1'b0; mg_wp = '0; mg_t = '0; mg_d = 1'b0; mg_p = '0;
    fsel_n = '0;
    found = 0; dmd = 0; sent = 0; alloc_taken = 0; syu_taken = 0; syu_left = 0; any = 0;
    launch = 0; to_res = 0; prov = 0; restore_ok = 0; launch_cr = 0; cap = 0; occ = 0;
    cnt = 0; mig3 = 0; fbok = 0; wanted = 0; dir0 = 0;
    w = '0; v = '0; pick = '0; bq = '0; bp = '0; bo = '0; hq = 0; hp = 0; ho = 0; hpick = 0;
    slot = '0; tt = '0; s = '0; pl = '0; inflight = '0; best = '0; eq = '0; ep = '0; eo = '0;
    wic = '0; nr = '0; fw_valid = 0; fwait = '0;

    // ---- 1. the pairs already started ---------------------------------
    if (fnv_q_ca02h) fl_w = 1'b1;
    if (d1v_q_ca02h) begin
      mg_w = 1'b1; mg_wp = d1w_q_ca02h; mg_t = d1t_q_ca02h; mg_d = 1'b1; mg_p = d1p_q_ca02h;
    end

    // ---- 2. demotion (decideDemote, decideFallback; tryDemote) --------
    wanted = |rdy_q_ca02h;
    if (tgv_q_ca02h && DEMOTE != 2 && !bu_ca01h[0]) begin
      w = tgw_q_ca02h;
      if (killing || dead) dc_n[5] = dc_n[5] + 2'd1;
      else if (cst_q_ca02h[w] == SA) begin
        // tryDemote(w, kind, s): kind 0 an MLC trigger, 1 the barrier
        cap = CONC ? (mig_q_ca02h >= 3'(MIG_MAX)) : (mig_q_ca02h != 3'd0);
        occ = unx_q_ca02h > (WW+1)'(NT);
        cnt = tgm_q_ca02h >= WMO'(MOT);
        if (kpf_ca01h) dc_n[5] = dc_n[5] + 2'd1;
        else if (cap) dc_n[4] = dc_n[4] + 2'd1;
        else if (!(pfc_q_ca02h > prs_q_ca02h)) dc_n[3] = dc_n[3] + 2'd1;
        else if ((tgl_q_ca02h || DEMOTE == 1) && !EVICT && DEMOTE != 1 && !occ && !cnt)
          dc_n[0] = dc_n[0] + 2'd1;
        else if ((tgl_q_ca02h || DEMOTE == 1) && crst_q_ca02h[w] && !cprv_q_ca02h[w] &&
                 pt_ca01h != '0 && tgr_q_ca02h < pt_ca01h)
          dc_n[1] = dc_n[1] + 2'd1;
        else if ((SWAP || cprv_q_ca02h[w]) && !wanted) begin
          // only when a warp waits: no send, no count
        end else if (!(dmcr_q[0] && sycr_q[0] && rmcr_q[0] && fmcr_q[0] && pmcr_q[0]))
          dc_n[2] = dc_n[2] + 2'd1;
        else begin
          dmd = 1'b1; v = w;
        end
      end
    end
    if (!dmd && FALLBACK && DEMOTE != 2 && !bu_ca01h[0] && dt_ca01h != '0 && fbwv_q_ca02h && !fbf_q_ca02h &&
        fbc_q_ca02h >= dt_ca01h && !killing && !dead) begin
      // the victim: the oldest rank among ACTIVE tier-1 warps with no free pending
      found = 1'b0; best = '1;
      for (int t = 0; t < NT; t++) begin
        if (t1v_q_ca02h[t] && t1k_q_ca02h[t] && cst_q_ca02h[t1c_q_ca02h[t]] == SA &&
            !cfp_q_ca02h[t1c_q_ca02h[t]] && (!found || {1'b0, t1r_q_ca02h[t]} < best)) begin
          found = 1'b1; best = {1'b0, t1r_q_ca02h[t]}; w = t1c_q_ca02h[t];
        end
      end
      if (found) begin
        cap = CONC ? (mig_q_ca02h >= 3'(MIG_MAX)) : (mig_q_ca02h != 3'd0);
        if (kpf_ca01h) dc_n[5] = dc_n[5] + 2'd1;
        else if (cap) dc_n[4] = dc_n[4] + 2'd1;
        else if (!(pfc_q_ca02h > prs_q_ca02h)) dc_n[3] = dc_n[3] + 2'd1;
        else if (!(dmcr_q[0] && sycr_q[0] && rmcr_q[0] && fmcr_q[0] && pmcr_q[0]))
          dc_n[2] = dc_n[2] + 2'd1;
        else begin
          dmd = 1'b1; v = w;
          fbf_n = 1'b1; fbr_n = 1'b1; fbrt_n = ct1_q_ca02h[w]; fbrw_n = fbw_q_ca02h;
          ev_n[3] = 1'b1;
        end
      end
    end
    if (dmd) begin
      dm_w = 1'b1; dm_wp = v;
      sy_w = 1'b1; sy_op = 2'd2; sy_wp = v; sy_s = ccta_q_ca02h[v];
      syu_taken = 1'b1;
    end

    // ---- 3. ooe_alloc and syu_alloc (decideAlloc) ---------------------
    syu_left = dmd ? sycr_q[1] : sycr_q[0];
    if (aocr_q[0]) begin
      found = 1'b0;
      for (int c = 0; c < NW; c++)
        if (!found && cfp_q_ca02h[c] && !kin[c]) begin found = 1'b1; w = WW'(c); end
      if (found) begin
        ao_w = 1'b1; ao_op = 2'd0; ao_wp = w; ao_t = ct1_q_ca02h[w]; alloc_taken = 1'b1;
      end
    end
    if (!syu_taken && syu_left) begin
      found = 1'b0;
      for (int i = 0; i < NS; i++)
        if (!found && ssf_q_ca02h[i] && !scp_q_ca02h[i]) begin found = 1'b1; s = WSL'(i); end
      if (found) begin
        sy_w = 1'b1; sy_op = 2'd0; sy_s = s; sy_wp = '0; sf_now = 1'b1; syu_taken = 1'b1;
      end
    end
    if (!alloc_taken && aocr_q[0] && !syu_taken && syu_left) begin
      found = 1'b0;
      for (int c = 0; c < NW; c++)
        if (!found && cap_q_ca02h[c] && !kin[c]) begin found = 1'b1; w = WW'(c); end
      if (found) begin
        ao_w = 1'b1; ao_op = 2'd3; ao_wp = w; ao_t = ct1_q_ca02h[w];
        sy_w = 1'b1; sy_op = 2'd3; sy_wp = w; sy_s = ccta_q_ca02h[w];
        alloc_taken = 1'b1; syu_taken = 1'b1;
      end
    end
    if (adm_v_ca01h || apq_q_ca02h) begin
      if (!syu_taken && syu_left && mccr_q[0]) begin
        mc_w = 1'b1;
        sy_w = 1'b1; sy_op = 2'd1; sy_s = adm_s_ca01h; sy_wp = '0;
        syu_taken = 1'b1;
      end
    end

    // ---- 4. the free-slot pick (decideSlot) ---------------------------
    if (!alloc_taken && aocr_q[0] && !killing && !dead) begin
      dir0 = |((cd0_q_ca02h | cbp_q_ca02h) & ~kin);
      inflight = mig_q_ca02h + 3'(dmd);
      restore_ok = RESTORE && !bu_ca01h[1] && !dir0 &&
                   !(CONC ? (inflight >= 3'(MIG_MAX)) : (inflight != 3'd0)) &&
                   (d1v_q_ca02h ? (rmcr_q[1] && fmcr_q[1] && pmcr_q[1])
                                : (rmcr_q[0] && fmcr_q[0] && pmcr_q[0]));
      launch_cr = fnv_q_ca02h ? flcr_q[1] : flcr_q[0];
      for (int c = 0; c < NW; c++) begin
        eq[c] = cst_q_ca02h[c] == SQ && scs_q_ca02h[ccta_q_ca02h[c]] && launch_cr;
        ep[c] = cst_q_ca02h[c] == SPD && crm_q_ca02h[c] && crs_q_ca02h[c] && restore_ok;
        eo[c] = cst_q_ca02h[c] == SPD && !(crm_q_ca02h[c] && crs_q_ca02h[c]) && crs_q_ca02h[c] &&
                !cow_q_ca02h[c] && restore_ok;
        any = any | (cst_q_ca02h[c] == SQ);
      end
      hpick = 1'b0;
      if (fbr_q_ca02h && !t1v_q_ca02h[fbrt_q_ca02h] && (eq[fbrw_q_ca02h] || ep[fbrw_q_ca02h])) begin
        hpick = 1'b1; pick = fbrw_q_ca02h; slot = fbrt_q_ca02h; to_res = 1'b1;
      end else begin
        found = 1'b0;
        for (int t = 0; t < NT; t++)
          if (!found && !t1v_q_ca02h[t] && !(fbr_q_ca02h && WT1'(t) == fbrt_q_ca02h)) begin
            found = 1'b1; slot = WT1'(t);
          end
        if (found) begin
          hq = 1'b0; hp = 1'b0; ho = 1'b0;
          for (int c = 0; c < NW; c++) begin
            if (eq[c] && (!hq || precedes(WW'(c), bq, ccta_q_ca02h[c], ccta_q_ca02h[bq],
                                        cwic_q_ca02h[c], cwic_q_ca02h[bq], syg_ca01h))) begin
              hq = 1'b1; bq = WW'(c);
            end
            if (ep[c] && (!hp || precedes(WW'(c), bp, ccta_q_ca02h[c], ccta_q_ca02h[bp],
                                        cwic_q_ca02h[c], cwic_q_ca02h[bp], syg_ca01h))) begin
              hp = 1'b1; bp = WW'(c);
            end
            if (eo[c] && (!ho || precedes(WW'(c), bo, ccta_q_ca02h[c], ccta_q_ca02h[bo],
                                        cwic_q_ca02h[c], cwic_q_ca02h[bo], syg_ca01h))) begin
              ho = 1'b1; bo = WW'(c);
            end
          end
          if (SLOT_ORD == 1) begin
            if (hp) begin hpick = 1'b1; pick = bp; end
            else if (hq) begin hpick = 1'b1; pick = bq; end
          end else if (SLOT_ORD == 2) begin
            if (hq && hp) begin
              hpick = 1'b1;
              pick = precedes(bp, bq, ccta_q_ca02h[bp], ccta_q_ca02h[bq], cwic_q_ca02h[bp],
                            cwic_q_ca02h[bq], syg_ca01h) ? bp : bq;
            end else if (hq) begin hpick = 1'b1; pick = bq; end
            else if (hp) begin hpick = 1'b1; pick = bp; end
          end else begin
            if (hq) begin hpick = 1'b1; pick = bq; end
            else if (hp) begin hpick = 1'b1; pick = bp; end
          end
          if (!hpick && PROV && RESTORE && !bu_ca01h[1] && ho && !any) begin
            hpick = 1'b1; pick = bo; prov = 1'b1;
          end
        end
      end
      if (hpick) begin
        launch = cst_q_ca02h[pick] == SQ;
        ao_w = 1'b1; ao_op = launch ? 2'd1 : 2'd2; ao_wp = pick; ao_t = slot;
        alloc_taken = 1'b1;
      end
    end

    // ---- 5. the migration commands (decideMig) ------------------------
    mig3 = rmcr_q[0] && fmcr_q[0] && pmcr_q[0];
    found = 1'b0;
    for (int c = 0; c < NW; c++)
      if (!found && cbp_q_ca02h[c] && !kin[c]) begin found = 1'b1; w = WW'(c); end
    if (found) begin
      // binds the lowest free place, whether or not its commands go now
      any = 1'b0;
      for (int p = 0; p < NP; p++)
        if (!any && pf_q_ca02h[p]) begin any = 1'b1; pl = WPL'(p); end
      if (!mg_w && mig3) begin
        mg_w = 1'b1; mg_wp = w; mg_t = ct1_q_ca02h[w]; mg_d = 1'b0; mg_p = pl;
        sent = 1'b1;
      end
    end else if (!mg_w && mig3) begin
      for (int c = 0; c < NW; c++)
        if (!mg_w && cd0_q_ca02h[c] && !kin[c]) begin
          mg_w = 1'b1; mg_wp = WW'(c); mg_t = ct1_q_ca02h[c]; mg_d = 1'b0; mg_p = cpl_q_ca02h[c];
        end
    end

    // ======== the sends' effects (the model's post_, in its order) ========
    // demote
    if (dmd) begin
      cst_n[v] = SD; crm_n[v] = 1'b0; crs_n[v] = 1'b0; cprv_n[v] = 1'b0;
      prs_n = prs_n + WPL'(1); mig_n = mig_n + 3'd1;
      ev_n[1] = 1'b1;
    end
    // ooe_alloc free (sendFree)
    if (ao_w && ao_op == 2'd0) begin
      w = ao_wp;
      cfp_n[w] = 1'b0;
      rf_n = 1'b1;
      if (cst_n[w] == SPK) begin
        tt = ct1_n[w];
        if (t1v_n[tt] && t1c_n[tt] == w) begin
          for (int u = 0; u < NT; u++)
            if (t1v_n[u] && t1k_n[u] && t1k_n[tt] && t1r_n[u] > t1r_n[tt]) t1r_n[u] = t1r_n[u] - WT1'(1);
          t1v_n[tt] = 1'b0; t1k_n[tt] = 1'b0;
        end
        cst_n[w] = SPD;
        if (mig_n != 3'd0) mig_n = mig_n - 3'd1;
        if (crm_n[w] && crs_n[w]) join_n[w] = 1'b1;
      end else begin
        // freeContext
        tt = ct1_n[w];
        if (t1v_n[tt] && t1c_n[tt] == w) begin
          for (int u = 0; u < NT; u++)
            if (t1v_n[u] && t1k_n[u] && t1k_n[tt] && t1r_n[u] > t1r_n[tt]) t1r_n[u] = t1r_n[u] - WT1'(1);
          t1v_n[tt] = 1'b0; t1k_n[tt] = 1'b0;
        end
        rdy_n[w] = 1'b0; join_n[w] = 1'b0;
        unx_n = unx_n - (WW+1)'(1);
        s = ccta_n[w];
        any = 1'b0;
        for (int c = 0; c < NW; c++)
          if (WW'(c) != w && cst_n[c] != SF && ccta_n[c] == s) any = 1'b1;
        if (!any) begin
          srt_n[s] = 1'b1; ssf_n[s] = 1'b1;
          sag_n[s] = (cxa_q_ca02h[w] == 2'(DRR)) ? 2'(DRR) : cxa_q_ca02h[w] + 2'd1;
        end
        cst_n[w] = SF; crm_n[w] = 1'b0; crs_n[w] = 1'b0; crst_n[w] = 1'b0; cprv_n[w] = 1'b0;
        cap_n[w] = 1'b0; cbp_n[w] = 1'b0; cd0_n[w] = 1'b0; ct1_n[w] = '0; cpl_n[w] = '0;
      end
    end
    // syu_alloc free
    if (sf_now) ssf_n[sy_s] = 1'b0;
    // restore-activate (sendActivate)
    if (ao_w && ao_op == 2'd3) begin
      w = ao_wp;
      cap_n[w] = 1'b0; cst_n[w] = SA; crst_n[w] = 1'b1;
      nr = '0;
      for (int u = 0; u < NT; u++) nr = nr + (WT1+1)'(t1v_n[u] && t1k_n[u]);
      t1r_n[ct1_n[w]] = WT1'(nr); t1k_n[ct1_n[w]] = 1'b1;
      pf_n[cpl_n[w]] = 1'b1; pfc_n = pfc_n + WPL'(1);
      if (mig_n != 3'd0) mig_n = mig_n - 3'd1;
      ev_n[2] = 1'b1;
    end
    // the admission's sends
    if (mc_w) begin
      scp_n[adm_s_ca01h] = 1'b0; scs_n[adm_s_ca01h] = 1'b1; apq_n = 1'b0;
    end
    // the pick
    if (ao_w && (ao_op == 2'd1 || ao_op == 2'd2)) begin
      w = ao_wp;
      if (launch) begin
        fnv_n = 1'b1; fnw_n = w; fnt_n = slot;
        fsel_n[sgr_q_ca02h[ccta_q_ca02h[w]]] = 1'b1;
      end
      nr = '0;
      for (int u = 0; u < NT; u++) nr = nr + (WT1+1)'(t1v_n[u] && t1k_n[u] && WT1'(u) != slot);
      ct1_n[w] = slot; t1v_n[slot] = 1'b1; t1c_n[slot] = w;
      rdy_n[w] = 1'b0; join_n[w] = 1'b0;
      if (to_res) fbr_n = 1'b0;
      if (launch) begin
        cst_n[w] = SA; t1r_n[slot] = WT1'(nr); t1k_n[slot] = 1'b1;
        ev_n[0] = 1'b1;
      end else begin
        cst_n[w] = SR; t1k_n[slot] = 1'b0; mig_n = mig_n + 3'd1;
        if (prov) begin cprv_n[w] = 1'b1; cow_n[w] = 1'b1; end
        d1v_n = 1'b1; d1w_n = w; d1t_n = slot; d1p_n = cpl_n[w];
      end
    end
    // the bind, and its direction-0 send
    if (found) begin
      // found still names decideMig's bind (w was reused above only on its path)
    end

    // ======== the takes (the register half) ========
    // (each in its turn below; the bind's effects first, as the model's post_)
  end

  // The bind's effects and the takes need the pre-take state of the sends
  // above; they are a second block for readability.
  logic [WW-1:0]   bw;
  logic            bfound;
  logic [WPL-1:0]  bpl;
  always_comb begin
    bfound = 1'b0; bw = '0; bpl = '0;
    for (int c = 0; c < NW; c++)
      if (!bfound && cbp_q_ca02h[c] && !kin[c]) begin bfound = 1'b1; bw = WW'(c); end
    for (int p = NP - 1; p >= 0; p--)
      if (pf_q_ca02h[p]) bpl = WPL'(p);
  end

  // Final next state: the bind, the dir-0 retry, the takes, the kill, the
  // admission's capture, the joins and the fallback count.
  logic [2:0]      cst_f  [NW];
  logic [WT1-1:0]  ct1_f  [NW];
  logic [WSL-1:0]  ccta_f [NW];
  logic [4:0]      cwic_f [NW];
  logic [WPL-1:0]  cpl_f  [NW];
  logic [1:0]      cxa_f  [NW];
  logic [NW-1:0]   crm_f, crs_f, crst_f, cprv_f, cow_f, cfp_f, cap_f, cbp_f, cd0_f, rdy_f, jn;
  logic [NW-1:0]   old_f  [NW];
  logic [NT-1:0]   t1v_f, t1k_f;
  logic [WT1-1:0]  t1r_f  [NT];
  logic [NS-1:0]   srt_f, ssf_f, scp_f, scs_f;
  logic [1:0]      sag_f  [NS];
  logic [WGE-1:0]  sgr_f  [NS];
  logic [WBB-1:0]  sbb_f  [NS];
  logic [WBC-1:0]  sbc_f  [NS];
  logic [NP-1:0]   pf_f;
  logic [WPL-1:0]  pfc_f, prs_f;
  logic [2:0]      mig_f;
  logic [WW:0]     unx_f;
  logic            apq_f, rf_f, tgv_f;
  logic [WDT-1:0]  fbc_f;
  logic            fbf_f, fbwv_f, fbr_f;
  logic [WW-1:0]   fbw_f;
  logic            ok, dropd, xk, fq, ff;
  logic [WW-1:0]   x, fwn;
  logic [WSL-1:0]  xs;
  logic [NW-1:0]   endm, ord;
  logic [4:0]      k;
  logic            mce;
  logic [NS-1:0]   hd;
  logic [WT1-1:0]  t2;
  always_comb begin
    for (int c = 0; c < NW; c++) begin
      cst_f[c] = cst_n[c]; ct1_f[c] = ct1_n[c]; ccta_f[c] = ccta_n[c]; cwic_f[c] = cwic_n[c];
      cpl_f[c] = cpl_n[c]; cxa_f[c] = cxa_n[c]; old_f[c] = old_n[c];
    end
    crm_f = crm_n; crs_f = crs_n; crst_f = crst_n; cprv_f = cprv_n; cow_f = cow_n; cfp_f = cfp_n;
    cap_f = cap_n; cbp_f = cbp_n; cd0_f = cd0_n; rdy_f = rdy_n; jn = join_n;
    t1v_f = t1v_n; t1k_f = t1k_n;
    for (int t = 0; t < NT; t++) t1r_f[t] = t1r_n[t];
    srt_f = srt_n; ssf_f = ssf_n; scp_f = scp_n; scs_f = scs_n;
    for (int i = 0; i < NS; i++) begin
      sag_f[i] = sag_n[i]; sgr_f[i] = sgr_n[i]; sbb_f[i] = sbb_n[i];
      sbc_f[i] = sbc_n[i];
    end
    pf_f = pf_n; pfc_f = pfc_n; prs_f = prs_n; mig_f = mig_n; unx_f = unx_n; apq_f = apq_n;
    rf_f = rf_n; tgv_f = 1'b0;
    fbc_f = fbc_n; fbf_f = fbf_n; fbwv_f = fbwv_n; fbr_f = fbr_n; fbw_f = fbw_n;
    ok = 0; dropd = 0; xk = 0; fq = 0; ff = 0; x = '0; xs = '0; endm = '0; ord = '0; k = '0;
    fwn = '0; mce = 1'b0; hd = '0; t2 = '0;

    // ---- the bind (decideMig's post) -----------------------------------
    if (bfound) begin
      cbp_f[bw] = 1'b0; cd0_f[bw] = 1'b1; cpl_f[bw] = bpl;
      pf_f[bpl] = 1'b0; pfc_f = pfc_f - WPL'(1);
      if (prs_f != '0) prs_f = prs_f - WPL'(1);
      if (mg_w && !mg_d && mg_wp == bw) cd0_f[bw] = 1'b0;
    end else if (mg_w && !mg_d) begin
      cd0_f[mg_wp] = 1'b0;
    end

    // ---- takes: drained, status, mig_done, syu_ready, miu_ready ----------
    dropd = stc_ca01h && ft_ca01h && stw_ca01h == drw_ca01h;
    if (drc_ca01h && !dropd && !dead && !kin[drw_ca01h]) begin
      x = drw_ca01h;
      if (dref_ca01h) begin
        xk = cst_f[x] == SDX;
        cst_f[x] = SA;
        if (prs_f != '0) prs_f = prs_f - WPL'(1);
        if (mig_f != 3'd0) mig_f = mig_f - 3'd1;
        if (xk) cfp_f[x] = 1'b1;
      end else begin
        cst_f[x] = SPK; cbp_f[x] = 1'b1;
      end
    end
    if (stc_ca01h && !dead && !kin[stw_ca01h] && !ft_ca01h) begin
      x = stw_ca01h;
      if (ex_ca01h) begin
        if (cst_f[x] == SA && !cfp_f[x]) begin cfp_f[x] = 1'b1; cxa_f[x] = 2'd1; end
        else if (cst_f[x] == SD) begin cst_f[x] = SDX; cxa_f[x] = 2'd1; end
      end else if (stl_ca01h) begin
        tgv_f = 1'b1;
      end
    end
    if (mdc_ca01h && !ue_ca01h && !dead && !kin[mdw_ca01h]) begin
      if (!mdd_ca01h) cfp_f[mdw_ca01h] = 1'b1;
      else cap_f[mdw_ca01h] = 1'b1;
    end
    for (int r = 0; r < 2; r++) begin
      // r 0: SYU's, r 1: MIU's (the model's order)
      if ((r == 0 ? syc_ca01h : mrc_ca01h) && !dead) begin
        x = r == 0 ? syw_ca01h : mrw_ca01h;
        if (r == 1 && !kin[x] && cow_f[x]) begin
          cow_f[x] = 1'b0; cprv_f[x] = 1'b0;
        end else begin
          ok = cst_f[x] == SD || cst_f[x] == SDX || cst_f[x] == SPK || cst_f[x] == SPD;
          if (!(dm_w && dm_wp == x) && !kin[x] && ok) begin
            if (r == 0) begin
              if (!crs_f[x]) begin
                crs_f[x] = 1'b1;
                if (cst_f[x] == SPD && crm_f[x]) jn[x] = 1'b1;
              end
            end else if (!crm_f[x]) begin
              crm_f[x] = 1'b1; cprv_f[x] = 1'b0;
              if (cst_f[x] == SPD && crs_f[x]) jn[x] = 1'b1;
            end
          end
        end
      end
    end

    // ---- the kill's start: the pends drop (from the capture of kv) ------
    // (bind_pend stays: the bind is masked by kin, and the end releases
    // the reservation by it)
    if (kvq_q_ca02h) begin
      cfp_f = cfp_f & ~kmask_c_ca01h;
      cap_f = cap_f & ~kmask_c_ca01h;
      cd0_f = cd0_f & ~kmask_c_ca01h;
    end

    // ---- the kill's end (WI-61 Q3 (b)): at the end of kend's cycle ---------
    if (kend_ca01h && !dead) begin
      mce = krk_ca01h == 2'd2;
      for (int c = 0; c < NW; c++) endm[c] = kmask_c_ca01h[c] && cst_f[c] != SF;
      hd = '0;
      for (int c = 0; c < NW; c++) if (cst_f[c] != SF) hd[ccta_f[c]] = 1'b1;
      for (int c = 0; c < NW; c++) begin
        if (endm[c]) begin
          case (cst_f[c])
            SD, SDX: begin
              if (prs_f != '0) prs_f = prs_f - WPL'(1);
              if (mig_f != 3'd0) mig_f = mig_f - 3'd1;
            end
            SPK: begin
              if (cbp_f[c]) begin if (prs_f != '0) prs_f = prs_f - WPL'(1); end
              else begin pf_f[cpl_f[c]] = 1'b1; pfc_f = pfc_f + WPL'(1); end
              if (mig_f != 3'd0) mig_f = mig_f - 3'd1;
            end
            SPD: begin pf_f[cpl_f[c]] = 1'b1; pfc_f = pfc_f + WPL'(1); end
            SR: begin
              pf_f[cpl_f[c]] = 1'b1; pfc_f = pfc_f + WPL'(1);
              if (mig_f != 3'd0) mig_f = mig_f - 3'd1;
            end
            default: ;
          endcase
          cow_f[c] = 1'b0;
          // releaseTier1
          t2 = ct1_f[c];
          if (t1v_f[t2] && t1c_n[t2] == WW'(c)) begin
            for (int u = 0; u < NT; u++)
              if (t1v_f[u] && t1k_f[u] && t1k_f[t2] && t1r_f[u] > t1r_f[t2]) t1r_f[u] = t1r_f[u] - WT1'(1);
            t1v_f[t2] = 1'b0; t1k_f[t2] = 1'b0;
          end
          rdy_f[c] = 1'b0; jn[c] = 1'b0;
          unx_f = unx_f - (WW+1)'(1);
          cst_f[c] = SF; crm_f[c] = 1'b0; crs_f[c] = 1'b0; crst_f[c] = 1'b0; cprv_f[c] = 1'b0;
          cfp_f[c] = 1'b0; cap_f[c] = 1'b0; cbp_f[c] = 1'b0; cd0_f[c] = 1'b0; ct1_f[c] = '0;
          cpl_f[c] = '0;
          rf_f = 1'b1;
        end
      end
      if (!mce)
        for (int i = 0; i < NS; i++) begin
          ok = 1'b0;
          for (int c = 0; c < NW; c++) if (cst_f[c] != SF && ccta_f[c] == WSL'(i)) ok = 1'b1;
          if (hd[i] && !ok) begin srt_f[i] = 1'b1; ssf_f[i] = 1'b1; sag_f[i] = 2'd1; end
        end
    end

    // ---- the admission's capture (WI-61 Q1, Q3 (a)) ------------------------
    if (adm_v_ca01h) begin
      k = '0;
      for (int c = 0; c < NW; c++)
        if (adm_m_ca01h[c]) begin
          cst_f[c] = SQ; ccta_f[c] = adm_s_ca01h; cwic_f[c] = k; k = k + 5'd1;
          ct1_f[c] = '0; cpl_f[c] = '0;
          crm_f[c] = 1'b0; crs_f[c] = 1'b0; crst_f[c] = 1'b0; cprv_f[c] = 1'b0; cow_f[c] = 1'b0;
          cfp_f[c] = 1'b0; cap_f[c] = 1'b0; cbp_f[c] = 1'b0; cd0_f[c] = 1'b0;
          jn[c] = 1'b1;
        end
      unx_f = unx_f + (WW+1)'(adm_w_ca01h);
      sgr_f[adm_s_ca01h] = adm_g_ca01h;
      sbb_f[adm_s_ca01h] = adm_bb_ca01h; sbc_f[adm_s_ca01h] = adm_bc_ca01h;
      srt_f[adm_s_ca01h] = 1'b0; ssf_f[adm_s_ca01h] = 1'b0;
      if (!mc_w) begin apq_f = 1'b1; scp_f[adm_s_ca01h] = 1'b1; scs_f[adm_s_ca01h] = 1'b0; end
    end

    // ---- flushJoins: lowest context first ------------------------------
    // a joiner is younger than every member: its column clears in every
    // row (a row may hold it from an earlier membership), its row loads
    jn = jn & ~rdy_f;
    for (int c = 0; c < NW; c++) begin
      old_f[c] = old_f[c] & ~jn;
      if (jn[c]) old_f[c] = rdy_f | (jn & ((NW'(1) << c) - NW'(1)));
    end
    rdy_f = rdy_f | jn;

    // ---- fallbackCount (the cycle's start's kill state; WI-61) ------------
    fq = 1'b0;
    for (int c = 0; c < NW; c++) begin
      ord[c] = rdy_f[c] && ((RESTORE && !bu_ca01h[1]) || cst_f[c] == SQ);
    end
    for (int c = 0; c < NW; c++)
      if (ord[c] && !(|(old_f[c] & ord))) begin fq = 1'b1; fwn = WW'(c); end
    if (fq != fbwv_n || (fq && fwn != fbw_n)) begin
      fbwv_f = fq; fbw_f = fwn; fbc_f = '0; fbf_f = 1'b0; fbr_f = 1'b0;
    end else if (fq && !killing && !dead && (&t1v_f) && !(&fbc_f)) begin
      fbc_f = fbc_f + WDT'(1);
    end
  end

  // ---- The kill view -----------------------------------------------------
  always_comb begin
    killing = kv_ca01h | kwait_ca01h | kend_ca01h;
    dead = dead_ca01h;
    for (int c = 0; c < NW; c++) begin
      live[c] = cst_q_ca02h[c] != SF;
      kin[c] = kv_ca01h ? (live[c] && (kkind_ca01h != 3'b000 || kph_ca01h[sgr_q_ca02h[ccta_q_ca02h[c]]]))
                        : ((kwait_ca01h | kend_ca01h) & kmask_c_ca01h[c]);
    end
  end

  // ---- Flops ----------------------------------------------------------------
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      for (int c = 0; c < NW; c++) begin
        cst_q_ca02h[c] <= SF; ct1_q_ca02h[c] <= '0; ccta_q_ca02h[c] <= '0; cwic_q_ca02h[c] <= '0;
        cpl_q_ca02h[c] <= '0; cxa_q_ca02h[c] <= '0; old_q_ca02h[c] <= '0;
      end
      {crm_q_ca02h, crs_q_ca02h, crst_q_ca02h, cprv_q_ca02h, cow_q_ca02h} <= '0;
      {cfp_q_ca02h, cap_q_ca02h, cbp_q_ca02h, cd0_q_ca02h, rdy_q_ca02h} <= '0;
      t1v_q_ca02h <= '0; t1k_q_ca02h <= '0;
      for (int t = 0; t < NT; t++) begin t1c_q_ca02h[t] <= '0; t1r_q_ca02h[t] <= '0; end
      for (int i = 0; i < NS; i++) begin
        sgr_q_ca02h[i] <= '0; sbb_q_ca02h[i] <= '0; sbc_q_ca02h[i] <= '0;
        sag_q_ca02h[i] <= '0;
      end
      {scp_q_ca02h, scs_q_ca02h, ssf_q_ca02h, srt_q_ca02h} <= '0;
      pf_q_ca02h <= PL_INIT; pfc_q_ca02h <= WPL'(PLACES); prs_q_ca02h <= '0;
      mig_q_ca02h <= '0; unx_q_ca02h <= '0;
      tgv_q_ca02h <= 1'b0; tgl_q_ca02h <= 1'b0; tgw_q_ca02h <= '0; tgr_q_ca02h <= '0; tgm_q_ca02h <= '0;
      fbc_q_ca02h <= '0; fbf_q_ca02h <= 1'b0; fbwv_q_ca02h <= 1'b0; fbr_q_ca02h <= 1'b0;
      fbw_q_ca02h <= '0; fbrw_q_ca02h <= '0; fbrt_q_ca02h <= '0;
      fnv_q_ca02h <= 1'b0; d1v_q_ca02h <= 1'b0; apq_q_ca02h <= 1'b0;
      fnw_q_ca02h <= '0; fnt_q_ca02h <= '0; d1w_q_ca02h <= '0; d1t_q_ca02h <= '0; d1p_q_ca02h <= '0;
      for (int i = 0; i < 6; i++) dcq_q_ca02h[i] <= '0;
      evq_q_ca02h <= '0;
    end else begin
      for (int c = 0; c < NW; c++) begin
        cst_q_ca02h[c] <= cst_f[c]; ct1_q_ca02h[c] <= ct1_f[c]; ccta_q_ca02h[c] <= ccta_f[c];
        cwic_q_ca02h[c] <= cwic_f[c]; cpl_q_ca02h[c] <= cpl_f[c]; cxa_q_ca02h[c] <= cxa_f[c];
        old_q_ca02h[c] <= old_f[c];
      end
      crm_q_ca02h <= crm_f; crs_q_ca02h <= crs_f; crst_q_ca02h <= crst_f; cprv_q_ca02h <= cprv_f;
      cow_q_ca02h <= cow_f; cfp_q_ca02h <= cfp_f; cap_q_ca02h <= cap_f; cbp_q_ca02h <= cbp_f;
      cd0_q_ca02h <= cd0_f; rdy_q_ca02h <= rdy_f;
      t1v_q_ca02h <= t1v_f; t1k_q_ca02h <= t1k_f;
      for (int t = 0; t < NT; t++) begin t1c_q_ca02h[t] <= t1c_n[t]; t1r_q_ca02h[t] <= t1r_f[t]; end
      for (int i = 0; i < NS; i++) begin
        sgr_q_ca02h[i] <= sgr_f[i]; sbb_q_ca02h[i] <= sbb_f[i];
        sbc_q_ca02h[i] <= sbc_f[i]; sag_q_ca02h[i] <= sag_f[i];
      end
      scp_q_ca02h <= scp_f; scs_q_ca02h <= scs_f; ssf_q_ca02h <= ssf_f; srt_q_ca02h <= srt_f;
      pf_q_ca02h <= pf_f; pfc_q_ca02h <= pfc_f; prs_q_ca02h <= prs_f; mig_q_ca02h <= mig_f;
      unx_q_ca02h <= unx_f;
      tgv_q_ca02h <= tgv_f;
      if (tgv_f) begin
        tgw_q_ca02h <= stw_ca01h; tgl_q_ca02h <= mlc_ca01h; tgr_q_ca02h <= ret_ca01h; tgm_q_ca02h <= mo_ca01h;
      end
      fbc_q_ca02h <= fbc_f; fbf_q_ca02h <= fbf_f; fbwv_q_ca02h <= fbwv_f; fbr_q_ca02h <= fbr_f;
      fbw_q_ca02h <= fbw_f; fbrw_q_ca02h <= fbrw_n; fbrt_q_ca02h <= fbrt_n;
      fnv_q_ca02h <= fnv_n; fnw_q_ca02h <= fnw_n; fnt_q_ca02h <= fnt_n;
      d1v_q_ca02h <= d1v_n; d1w_q_ca02h <= d1w_n; d1t_q_ca02h <= d1t_n; d1p_q_ca02h <= d1p_n;
      apq_q_ca02h <= apq_f;
      for (int i = 0; i < 6; i++) dcq_q_ca02h[i] <= dc_n[i];
      evq_q_ca02h <= ev_n;
    end
  end

  // ---- Credits and the owned channels ----------------------------------------
  // Pick registers: what each send needs for its payload a cycle later.
  logic [1:0]      aop_q_ca02h, syop_q_ca02h;
  logic [WW-1:0]   aow_q_ca02h, dmw_q_ca02h, syw_q_ca02h, flw_q_ca02h, mgw_q_ca02h;
  logic [WT1-1:0]  aot_q_ca02h, flt_q_ca02h, mgt_q_ca02h;
  logic [WSL-1:0]  sys_q_ca02h;
  logic            mgd_q_ca02h;
  logic [WPL-1:0]  mgp_q_ca02h;
  logic [NG-1:0]   fsel_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (ao_w) begin aop_q_ca02h <= ao_op; aow_q_ca02h <= ao_wp; aot_q_ca02h <= ao_t; end
    if (dm_w) dmw_q_ca02h <= dm_wp;
    if (sy_w) begin syop_q_ca02h <= sy_op; syw_q_ca02h <= sy_wp; sys_q_ca02h <= sy_s; end
    if (fl_w) begin flw_q_ca02h <= fnw_q_ca02h; flt_q_ca02h <= fnt_q_ca02h; end
    if (mg_w) begin mgw_q_ca02h <= mg_wp; mgt_q_ca02h <= mg_t; mgd_q_ca02h <= mg_d; mgp_q_ca02h <= mg_p; end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) fsel_q_ca02h <= '0;
    else if (ao_w && launch) fsel_q_ca02h <= fsel_n;
  end

  // payloads, from the pick registers and the tables (which hold)
  logic [WSL-1:0]  ps_ca02h;
  logic [WTH-1:0]  pth_ca02h, fth_ca02h;
  logic [10:0]     nl_ca02h;
  logic [NW-1:0]   smask_ca02h;
  logic [WW-1:0]   slast_ca02h;
  logic [1:0]      ao_pay_op;
  logic [WCT-1:0]  ao_pay_ct;
  logic [4:0]      ao_pay_wic;
  logic [WBC-1:0]  ao_pay_bc;
  logic [WSL-1:0]  ao_pay_s;
  logic [WBB-1:0]  sy_pay_bb;
  logic [WBC-1:0]  sy_pay_bc;
  logic [NW-1:0]   sy_pay_m;
  logic [WW-1:0]   sy_pay_w;
  logic [4:0]      sy_pay_ll;
  logic [NW-1:0]   fl_pay_m;
  logic [WSA-1:0]  mc_pay_sb, mc_pay_sl;
  always_comb begin
    // ooe_alloc: a launch or restore-allocate carries the CTA's fields (L1)
    ps_ca02h   = ccta_q_ca02h[aow_q_ca02h];
    ao_pay_op  = aop_q_ca02h;
    if (aop_q_ca02h == 2'd1 || aop_q_ca02h == 2'd2) begin
      ao_pay_ct  = sct_ca01h[ps_ca02h * WCT +: WCT];   // rau_admit's, stable from jl to the retire
      ao_pay_wic = cwic_q_ca02h[aow_q_ca02h];
      ao_pay_bc  = sbc_q_ca02h[ps_ca02h];
      ao_pay_s   = ps_ca02h;
    end else begin
      ao_pay_ct = '0; ao_pay_wic = '0; ao_pay_bc = '0; ao_pay_s = '0;
    end
    // syu_alloc
    // the alloc op's mask and last warp: rau_admit's held payload (the
    // slot's admitted contexts; wic follows context order, so the last is
    // the highest), which holds through the send's payload cycle
    smask_ca02h = adm_m_ca01h; slast_ca02h = '0;
    for (int c = 0; c < NW; c++) if (adm_m_ca01h[c]) slast_ca02h = WW'(c);
    pth_ca02h = gth_ca01h[adm_g_ca01h * WTH +: WTH];
    sy_pay_bb = '0; sy_pay_bc = '0; sy_pay_m = '0; sy_pay_w = '0; sy_pay_ll = '0;
    case (syop_q_ca02h)
      2'd0: begin sy_pay_bc = sbc_q_ca02h[sys_q_ca02h];
                  sy_pay_bb = sy_pay_bc != '0 ? sbb_q_ca02h[sys_q_ca02h] : '0; end
      2'd1: begin sy_pay_bc = adm_bc_ca01h;
                  sy_pay_bb = sy_pay_bc != '0 ? adm_bb_ca01h : '0;
                  sy_pay_m = smask_ca02h; sy_pay_w = slast_ca02h; sy_pay_ll = 5'(pth_ca02h - 1'b1); end
      default: sy_pay_w = syw_q_ca02h;
    endcase
    // fet_launch's live mask: min(32, T - 32 * wic) lanes
    fth_ca02h = gth_ca01h[sgr_q_ca02h[ccta_q_ca02h[flw_q_ca02h]] * WTH +: WTH];
    nl_ca02h  = fth_ca02h - {cwic_q_ca02h[flw_q_ca02h], 5'd0};
    fl_pay_m  = nl_ca02h >= 11'd32 ? '1 : NW'((NW+1)'(1) << nl_ca02h[5:0]) - NW'(1);
    // miu_cta's SPM interval, from rau_admit's held payload (an empty one: 128, 0)
    if (adm_sb_ca01h == adm_sl_ca01h[WGB-1:0] && adm_sl_ca01h[WGR-1] == 1'b0) begin
      mc_pay_sb = WSA'(128); mc_pay_sl = '0;
    end else begin
      mc_pay_sb = {adm_sb_ca01h, 7'd0};
      mc_pay_sl = {adm_sl_ca01h[WSA-8:0], 7'd0} - WSA'(1);
    end
  end

  localparam logic [31:0] TH21 = {16'd2, 16'd1};
  logic [1:0] aothr, dmthr, sythr, mcthr, flthr, rmthr, fmthr, pmthr;
  assign aocr_q = aothr; assign dmcr_q = dmthr; assign sycr_q = sythr; assign mccr_q = mcthr;
  assign flcr_q = flthr; assign rmcr_q = rmthr; assign fmcr_q = fmthr; assign pmcr_q = pmthr;
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL),
    .PAY_W(2 + WW + WT1 + WCT + 5 + WBC + WSL), .NTHR(2), .THRESH(TH21)) u_ao (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(ao_w), .stall(1'b0), .credit_in(aocr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0),
    .pay_d({ao_pay_s, ao_pay_bc, ao_pay_wic, ao_pay_ct, aot_q_ca02h, aow_q_ca02h, ao_pay_op}),
    .go(), .valid_o(aov_ca02h), .lead_o(),
    .pay_o({aos_ca03h, aobc_ca03h, aowic_ca03h, aoct_ca03h, aot_ca03h, aow_ca03h, aop_ca03h}),
    .count_q(), .thr_q(aothr));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL), .PAY_W(WW),
    .NTHR(2), .THRESH(TH21)) u_dm (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(dm_w), .stall(1'b0), .credit_in(dmcr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0), .pay_d(dmw_q_ca02h),
    .go(), .valid_o(dmv_ca02h), .lead_o(), .pay_o(dmw_ca03h), .count_q(), .thr_q(dmthr));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL),
    .PAY_W(2 + WSL + WBB + WBC + NW + WW + 5), .NTHR(2), .THRESH(TH21)) u_sy (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(sy_w), .stall(1'b0), .credit_in(sycr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0),
    .pay_d({sy_pay_ll, sy_pay_w, sy_pay_m, sy_pay_bc, sy_pay_bb, sys_q_ca02h, syop_q_ca02h}),
    .go(), .valid_o(syav_ca02h), .lead_o(),
    .pay_o({syll_ca03h, syw_ca03h, sym_ca03h, sybc_ca03h, sybb_ca03h, sys_ca03h, syop_ca03h}),
    .count_q(), .thr_q(sythr));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL),
    .PAY_W(WSL + 2 * WSA + 3 * 64 + 48), .NTHR(2), .THRESH(TH21)) u_mc (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(mc_w), .stall(1'b0), .credit_in(mccr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0),
    .pay_d({mlo_ca01h, mcl_ca01h, mcb_ca01h, mlb_ca01h, mc_pay_sl, mc_pay_sb, adm_s_ca01h}),
    .go(), .valid_o(mcv_ca02h), .lead_o(),
    .pay_o({mclo_ca03h, mccl_ca03h, mccb_ca03h, mclb_ca03h, mcsl_ca03h, mcsb_ca03h, mcs_ca03h}),
    .count_q(), .thr_q(mcthr));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL),
    .PAY_W(WW + WT1 + 64 + 96 + WAS + WSL + NW), .NTHR(2), .THRESH(TH21)) u_fl (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(fl_w), .stall(1'b0), .credit_in(flcr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0),
    .pay_d({fl_pay_m, ccta_q_ca02h[flw_q_ca02h], asid_ca01h, fchi_ca01h, fclo_ca01h, fpc_ca01h,
            flt_q_ca02h, flw_q_ca02h}),
    .go(), .valid_o(flv_ca02h), .lead_o(),
    .pay_o({flm_ca03h, fls_ca03h, flas_ca03h, flcb_ca03h, flpc_ca03h, flt_ca03h, flw_ca03h}),
    .count_q(), .thr_q(flthr));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL), .PAY_W(WW + 1),
    .NTHR(2), .THRESH(TH21)) u_rm (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(mg_w), .stall(1'b0), .credit_in(rmcr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0), .pay_d({mgd_q_ca02h, mgw_q_ca02h}),
    .go(), .valid_o(rmv_ca02h), .lead_o(), .pay_o({rmd_ca03h, rmw_ca03h}), .count_q(), .thr_q(rmthr));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL), .PAY_W(WW + WT1 + 1),
    .NTHR(2), .THRESH(TH21)) u_fm (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(mg_w), .stall(1'b0), .credit_in(fmcr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0), .pay_d({mgd_q_ca02h, mgt_q_ca02h, mgw_q_ca02h}),
    .go(), .valid_o(fmv_ca02h), .lead_o(), .pay_o({fmd_ca03h, fmt_ca03h, fmw_ca03h}),
    .count_q(), .thr_q(fmthr));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL), .PAY_W(WW + 1 + WPL),
    .NTHR(2), .THRESH(TH21)) u_pm (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(mg_w), .stall(1'b0), .credit_in(pmcr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0), .pay_d({mgp_q_ca02h, mgd_q_ca02h, mgw_q_ca02h}),
    .go(), .valid_o(pmv_ca02h), .lead_o(), .pay_o({pmp_ca03h, pmd_ca03h, pmw_ca03h}),
    .count_q(), .thr_q(pmthr));

  // ---- Outputs to the siblings (each a flop of its own) ----------------------
  logic [NW-1:0]   cfo_q_ca02h, clo_q_ca02h;
  logic            sfvo_q_ca02h, rfo_q_ca02h, apo_q_ca02h;
  logic [WSL-1:0]  sfso_q_ca02h;
  logic [NS-1:0]   srto_q_ca02h, crdo_q_ca02h;
  logic [WW-1:0]   fwo_q_ca02h;
  logic [NS-1:0]   crd_d;
  always_comb
    for (int i = 0; i < NS; i++) crd_d[i] = srt_f[i] & !ssf_f[i] & (sag_f[i] == 2'(DRR));
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) begin
      cfo_q_ca02h <= '1; clo_q_ca02h <= '0; sfvo_q_ca02h <= 1'b0; rfo_q_ca02h <= 1'b0;
      apo_q_ca02h <= 1'b0; srto_q_ca02h <= '0; crdo_q_ca02h <= '0;
    end else begin
      for (int c = 0; c < NW; c++) begin
        cfo_q_ca02h[c] <= cst_f[c] == SF;
        clo_q_ca02h[c] <= cst_f[c] != SF;
      end
      sfvo_q_ca02h <= sf_now;
      rfo_q_ca02h  <= rf_f;
      apo_q_ca02h  <= apq_f;
      srto_q_ca02h <= srt_f;
      crdo_q_ca02h <= crd_d;
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (sf_now) sfso_q_ca02h <= sy_s;
    if (stc_ca01h) fwo_q_ca02h <= stw_ca01h;
  end
  assign cfree_ca02h = cfo_q_ca02h;
  assign clive_ca02h = clo_q_ca02h;
  assign sfv_ca02h   = sfvo_q_ca02h;
  assign sfs_ca02h   = sfso_q_ca02h;
  assign rf_ca02h    = rfo_q_ca02h;
  assign apend_ca02h = apo_q_ca02h;
  assign sret_ca02h  = srto_q_ca02h;
  assign crd_ca02h   = crdo_q_ca02h;
  assign fsel_ca02h  = fsel_q_ca02h;
  assign fw_ca02h    = fwo_q_ca02h;
  always_comb begin
    for (int c = 0; c < NW; c++) begin
      cslot_ca02h[c * WSL +: WSL] = ccta_q_ca02h[c];
      cwic_ca02h[c * 5 +: 5]      = cwic_q_ca02h[c];
    end
    for (int i = 0; i < NS; i++) sgrid_ca02h[i * WGE +: WGE] = sgr_q_ca02h[i];
  end

  // ---- Counters (ocnt 0, 7-15): a cycle after the decision -------------------
  // order here: launches, demotions, occmo3, P, credit, place, cap, kill,
  // restores, fallbacks (CSR 0x40, 0x5C-0x7C)
  logic [31:0] cnt_q_ca02h [NCN];
  logic [1:0]  cinc_ca02h  [NCN];
  logic [NCN-1:0] cclr_ca02h;
  // each counter's index in rau_kill's snapshot, 4 bits apiece, the first lowest
  localparam logic [NCN*4-1:0] CIDX = {4'd15, 4'd14, 4'd13, 4'd12, 4'd11, 4'd10, 4'd9, 4'd8, 4'd7, 4'd0};
  always_comb begin
    cinc_ca02h[0] = {1'b0, evq_q_ca02h[0]};
    cinc_ca02h[1] = {1'b0, evq_q_ca02h[1]};
    for (int i = 0; i < 6; i++) cinc_ca02h[2 + i] = dcq_q_ca02h[i];
    cinc_ca02h[8] = {1'b0, evq_q_ca02h[2]};
    cinc_ca02h[9] = {1'b0, evq_q_ca02h[3]};
    for (int i = 0; i < NCN; i++) cclr_ca02h[i] = ccc_q_ca02h & (cci_q_ca02h == CIDX[i * 4 +: 4]);
  end
  for (genvar i = 0; i < NCN; i++) begin : g_cnt
    wire [32:0] sum_ca02h = 33'(cnt_q_ca02h[i]) + 33'(cinc_ca02h[i]);
    always_ff @(posedge rau_core_clk) begin
      if (o_rst_r02h) cnt_q_ca02h[i] <= '0;
      else if (cclr_ca02h[i]) cnt_q_ca02h[i] <= 32'(cinc_ca02h[i]);
      else cnt_q_ca02h[i] <= sum_ca02h[32] ? '1 : sum_ca02h[31:0];
    end
    assign ocnt_ca02h[i * 32 +: 32] = cnt_q_ca02h[i];
  end

  // ---- Assertions ------------------------------------------------------------
  `CCV_ASSERT(pfc_kept, pfc_q_ca02h == WPL'($countones(pf_q_ca02h)))
  `CCV_ASSERT(prs_le_pfc, prs_q_ca02h <= pfc_q_ca02h)

endmodule

`undef CCV_CLK
`undef CCV_RST
