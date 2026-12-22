//===-- ccv_rau.sv - the RAU block: its modules, wired ----------------------===//
//
// Spec: docs/design-snapshots (live: the per-block specs, RAU tab), its
//       "RTL partition (Phase 2)" (WA-33: the parent only wires, a fan-out
//       is a wire), Sidebands (CSR, Wake, Clock) and Clock gating;
//       docs/rtl-coding-style.md, CCV-L22 (a block runs on its own gated
//       clock).
//
// The block's top: the generated port list (rtl/top/ports/ccv_rau_ports.svh,
// the stub's, so the swap is a file-list change), its clock gate, its CSR
// header and its four modules. No logic sits here between children: every
// net is a wire, a concatenation, a struct field or a constant.
//
// CHILDREN.
//   u_cg     ccv_common_clk: gates core_clk once; the four modules run on
//            its gclk (rau_core_clk). stalled 0 (RAU never waits on a stall
//            alone). The hysteresis and the override from the header's
//            CG_CTRL (Q-47).
//   u_hdr    ccv_common_csr_hdr: the CSR slot's one responder (TI-823,
//            WI-71), on core_clk: BLK_ID, CG_CTRL and STATUS, and every word
//            from 4 on handed to rau_kill (own_v, own_req), which answers
//            (own_done, own_rdata, own_err).
//   u_kill   rau_kill: the kill fabric, the fault identity, RAU's CSRs.
//   u_intake rau_intake: cfg and the grid intake, the grid table, grid_evt.
//   u_admit  rau_admit: the grid order, the slots, spm_zero, zero_done and
//            the drain level.
//   u_ctx    rau_ctx: the contexts and the eight channels they send
//            (ooe_alloc, ooe_demote, syu_alloc, miu_cta, fet_launch,
//            rcu_mig, fet_mig, pca_mig), status, drained, mig_done, the
//            readies and the wakes (twake, mwake); rau_dcu_clr.
//
// STAGES. An inbound channel's valid lands on its takers' *_ca00h port and
// its payload's fields on their *_ca01h ports; an outbound channel's valid
// is its sender's *_ca02h and its payload's fields its *_ca03h. A sibling's
// output x_caNNh lands on its reader's x_ca(NN-1)h. The 10 outbound
// channels are no_stall (TI-943, WA re:TI-943): their stall inputs are
// declared and unread.
//
// WAKES: the eight credited inbound channels' wakes and the CSR star's
// csr_valid. u_hdr hands an own word to rau_kill (own_v) three cycles after
// csr_valid (A to A+3); csr_valid's hold (through A + CCV_WAKE_LAT + 2)
// covers rau_kill's capture at A+3 and the answer, so own_v is no wake
// (WA re:WI-114: its term and its wake removed, NWAKE 9).
//
// OPEN (CCV-L23): two leads close a loop through rau_kill's flops:
// rau_intake's stend_ca03h read at rau_kill's stend_ca00h and its acc_ld_ca03h
// at rau_admit's acc_ld_ca00h (each ahead 3; rau_intake's outputs read
// rau_kill's dead and kill state). Each needs WA's declaration in
// ccv_rau.feedback.json, with its assertion and bench control.
//
// QUIESCED (WA rev 244, re:WI-111; RAU tab rev 198): rau_kill's qsc_ca02h,
// from the terms the parent wires to it: the eight credited inbound
// channels' valids (qlead), rau_intake's I, rau_admit's A and rau_ctx's
// cqb (C, or its channels' credits not home). It is u_cg's quiesced and
// u_hdr's idle.
//===----------------------------------------------------------------------===//
`include "ccv_interfaces.svh"

// Inputs the block reads none of, or not all of: the 10 no_stall outbound
// channels' stalls (TI-943), ooe_rau_drained's resume_pc, arch_state_ready
// and pc_kept, spm_rau_zero_done's spm_base, miu_rau_drain's wake (not one
// of the gate's wakes) and, with CCV_TRACE, the inbound tids.
/* verilator lint_off UNUSEDSIGNAL */
module ccv_rau (
  `include "ccv_rau_ports.svh"
);
  /* verilator lint_on UNUSEDSIGNAL */
  localparam int NWAKE = 9;
  localparam int CG_HW = ccv_prov_pkg::CCV_CG_HYST_W;
  localparam int NW    = ccv_params_pkg::CCV_WARP_CONTEXTS;   // contexts, 32
  localparam int NS    = ccv_prov_pkg::CCV_P_MAX_CTA;         // CTA slots, 8
  localparam int NG    = ccv_prov_pkg::CCV_P_GRID_ENTRIES;    // grid entries, 8
  localparam int WW    = $clog2(NW);                          // 5
  localparam int WSL   = $clog2(NS);                          // 3
  localparam int WGE   = $clog2(NG);                          // 3
  localparam int WT    = ccv_prelim_pkg::CCV_L_W_GRID_SEL;    // grid tag, 8
  localparam int WCT   = ccv_params_pkg::CCV_W_CTAID;         // 32
  localparam int WDT   = ccv_prov_pkg::CCV_W_DEMOTION_THRESHOLD;   // 16
  localparam int WRC   = ccv_params_pkg::CCV_W_RETIRED_CNT;   // 8
  localparam int WAS   = ccv_params_pkg::CCV_W_ASID;          // 8
  localparam int WTH   = 11;                                  // T
  localparam int WBC   = 5;                                   // barriers per CTA
  localparam int WBB   = 6;                                   // barrier base
  localparam int WGB   = 10;                                  // SPM base, granules
  localparam int WGR   = 11;                                  // SPM granules
  localparam int WWP   = 6;                                   // warps per CTA
  localparam int WVPN  = ccv_params_pkg::CCV_ADDR_BITS - ccv_params_pkg::CCV_L_PAGE_SHIFT;   // 32
  localparam int WPGO  = ccv_params_pkg::CCV_L_PAGE_SHIFT;    // 16

  // ---- The clock gate ------------------------------------------------------
  logic rau_core_clk, cg_ovr_ca00h;
  /* verilator lint_off UNUSEDSIGNAL */
  logic cg_gated_ca00h;   // read only with CCV_CHECK (clk_gated)
  /* verilator lint_on UNUSEDSIGNAL */
  logic [CG_HW-1:0] hyst_q_ca00h, hyst_s_ca00h;
  logic own_v_ca00h;   // u_hdr's handover to rau_kill
  logic qsc_ca02h;   // rau_kill's quiesced flop
  logic [NWAKE-1:0] wake_ca00h;
  assign wake_ca00h = {csr_valid, spm_rau_zero_done_wake, cru_rau_grid_wake, cru_rau_cfg_wake,
                       syu_rau_ready_wake, miu_rau_ready_wake, pca_rau_mig_done_wake,
                       ooe_rau_drained_wake, ooe_rau_status_wake};
  ccv_common_clk #(.NWAKE(NWAKE)) u_cg (
    .clk         (core_clk),
    .rst_n       (rst_n),
    .quiesced    (qsc_ca02h),
    .stalled     (1'b0),
    .hyst_quiesce(hyst_q_ca00h),
    .hyst_stall  (hyst_s_ca00h),
    .wake        (wake_ca00h),
    .cg_override (cg_ovr_ca00h),
    .te          (1'b0),
    .gclk        (rau_core_clk),
    .gated       (cg_gated_ca00h)
  );
`ifdef CCV_CHECK
  assign clk_gated = cg_gated_ca00h;
`endif

  // ---- The CSR slot: the header, rau_kill its own words --------------------
  localparam int CAW = ccv_prelim_pkg::CCV_L_W_CSR_WORD;
  localparam int CDW = ccv_params_pkg::CCV_W_CSR;
  logic             own_done_ca02h, own_err_ca02h;
  logic [CAW+CDW:0] own_req_ca01h;
  logic [CDW-1:0]   own_rdata_ca02h;
  ccv_common_csr_hdr #(.BLK_TYPE(ccv_csr_pkg::CSR_TYPE_RAU), .INST(0), .CG_LIVE(1'b1), .OWN(1'b1)) u_hdr (
    .clk         (core_clk),
    .rst_n       (rst_n),
    .csr_valid   (csr_valid),
    .csr_req     (csr_req),
    .csr_rsp     (csr_rsp),
    .csr_credit  (csr_credit),
    .own_v       (own_v_ca00h),
    .own_req     (own_req_ca01h),
    .own_done    (own_done_ca02h),
    .own_rdata   (own_rdata_ca02h),
    .own_err     (own_err_ca02h),
    .idle        (qsc_ca02h),
    .cg_override (cg_ovr_ca00h),
    .hyst_quiesce(hyst_q_ca00h),
    .hyst_stall  (hyst_s_ca00h)
  );

  // ---- Sibling nets, each named by its driver's port ------------------------
  // rau_kill
  logic           kv_ca02h, hk0_ca02h, kwait_ca02h, kend_ca02h, dead_ca02h, kpf_ca02h, kmay_ca02h;
  logic [NW-1:0]  kmask_c_ca02h;
  logic [2:0]     kkind_ca02h;
  logic [NG:0]    kph_ca02h;
  logic [1:0]     krk_ca02h, bu_ca02h;
  logic           cclr_v_ca02h;
  logic [3:0]     cclr_i_ca02h;
  // rau_intake
  logic              ilv_ca02h, stend_ca03h, sgv_ca02h;
  logic [NG-1:0]     glive_ca02h, gkset_ca02h;
  logic [NG*WT-1:0]  gtag_ca02h;
  logic [WT-1:0]     sgtag_ca02h;
  logic              acc_ld_ca03h, acc_v_ca02h, acc_nz_ca02h;
  logic [WGE-1:0]    acc_e_ca02h;
  logic [WWP-1:0]    acc_w_ca02h;
  logic [WGR-1:0]    acc_gran_ca02h;
  logic [WBC-1:0]    acc_bar_ca02h;
  logic [WCT-1:0]    acc_cnt_ca02h, acc_first_ca02h;
  logic [NG*WTH-1:0] gth_ca02h;
  logic [WDT-1:0]    dt_ca02h;
  logic [WRC-1:0]    pt_ca02h;
  logic [WAS-1:0]    asid_ca02h;
  logic [63:0]       fpc_ca02h, mlb_ca02h, mcb_ca02h, mcl_ca02h;
  logic [47:0]       fclo_ca02h, fchi_ca02h, mlo_ca02h;
  // rau_admit
  logic               alv_ca02h, adm_v_ca02h;
  logic [WSL-1:0]     adm_s_ca02h;
  logic [NW-1:0]      adm_m_ca02h;
  logic [NW*5-1:0]    adm_wk_ca02h;
  logic [WGE-1:0]     adm_g_ca02h;
  logic [NG-1:0]      msel_ca02h, exh_ca02h, nol_ca02h;
  logic [WGB-1:0]     adm_sb_ca02h;
  logic [WGR-1:0]     adm_sl_ca02h;
  logic [WBB-1:0]     adm_bb_ca02h;
  logic [WBC-1:0]     adm_bc_ca02h;
  logic [WWP-1:0]     adm_w_ca02h;
  logic [NS*NS-1:0]   syg_ca02h;
  logic [NS-1:0]      slive_ca02h;
  logic [NS*WCT-1:0]  sctaid_ca02h;
  logic [6*32-1:0]    aocnt_ca02h;   // ocnt 1 to 6
  // rau_ctx
  logic [NW-1:0]      cfree_ca02h, clive_ca02h;
  logic               cqb_ca02h;
  logic               sfv_ca02h, rf_ca02h, apend_ca02h;
  logic [WSL-1:0]     sfs_ca02h;
  logic [NS-1:0]      sret_ca02h, crd_ca02h, crl_ca02h;
  logic [NG-1:0]      fsel_ca02h;
  logic [NW*WSL-1:0]  cslot_ca02h;
  logic [NW*5-1:0]    cwic_ca02h;
  logic [NS*WGE-1:0]  sgrid_ca02h;
  logic [WW-1:0]      fw_ca02h;
  logic [31:0]        cocnt0_ca02h;  // ocnt 0
  logic [9*32-1:0]    cocnt_ca02h;   // ocnt 7 to 15
  // ccv_rau_fet_launch's code_bounds: the first and last code byte addresses
  // from rau_ctx, of which the VPNs, [47:16], are the payload's (FA-31 (2)).
  logic [WVPN-1:0]    flvh_ca03h, flvl_ca03h;
  /* verilator lint_off UNUSEDSIGNAL */
  logic [WPGO-1:0]    floh_ca03h, flol_ca03h;   // the page offsets: unread
  /* verilator lint_on UNUSEDSIGNAL */

  // ---- The outbound channels' sidebands ------------------------------------
  assign kill_valid  = kv_ca02h;
  assign rau_fet_launch_payload.code_bounds = {flvh_ca03h, flvl_ca03h};
  // OPEN: rau_ctx has no squash_to_retirement output; the model always sends 1
  // (sim/rau/rau_block.cpp).
  assign rau_ooe_demote_payload.squash_to_retirement = 1'b1;

  // ---- rau_kill --------------------------------------------------------------
  /* verilator lint_off PINCONNECTEMPTY */
  rau_kill u_kill (
    .rau_core_clk   (rau_core_clk),
    .rst_n          (rst_n),
    .cfgv_ca00h     (cru_rau_cfg_valid),
    .stv_ca00h      (ooe_rau_status_valid),
    .mdv_ca00h      (pca_rau_mig_done_valid),
    .csrv_ca00h     (own_v_ca00h),
    .kreq_ca01h     (cru_rau_cfg_payload.kill_req),
    .kgrid_ca01h    (cru_rau_cfg_payload.kill_grid),
    .ft_ca01h       (ooe_rau_status_payload.fault_taken),
    .stw_ca01h      (ooe_rau_status_payload.warp_id),
    .ue_ca01h       (pca_rau_mig_done_payload.ue),
    .csrq_ca01h     (own_req_ca01h),
    .kack_ca01h     (kill_acks),
    .kaep_ca01h     (kill_ack_epochs),
    .clive_ca01h    (clive_ca02h),
    .cslot_ca01h    (cslot_ca02h),
    .cwic_ca01h     (cwic_ca02h),
    .fw_ca01h       (fw_ca02h),
    .slive_ca01h    (slive_ca02h),
    .sgrid_ca01h    (sgrid_ca02h),
    .sctaid_ca01h   (sctaid_ca02h),
    .glive_ca01h    (glive_ca02h),
    .gkset_ca01h    (gkset_ca02h),
    .gtag_ca01h     (gtag_ca02h),
    .sgv_ca01h      (sgv_ca02h),
    .sgtag_ca01h    (sgtag_ca02h),
    .stend_ca00h    (stend_ca03h),
    // ocnt i at [32i +: 32]: 0 rau_ctx's first, 1 to 6 rau_admit's, 7 to 15 rau_ctx's rest
    .ocnt_ca01h     ({cocnt_ca02h, aocnt_ca02h, cocnt0_ca02h}),
    .qlead_ca00h    ({miu_rau_ready_valid, syu_rau_ready_valid, spm_rau_zero_done_valid,
                      pca_rau_mig_done_valid, ooe_rau_drained_valid, ooe_rau_status_valid,
                      cru_rau_grid_valid, cru_rau_cfg_valid}),
    .qi_ca01h       (ilv_ca02h),
    .qa_ca01h       (alv_ca02h),
    .qc_ca01h       (cqb_ca02h),
    .kv_ca02h       (kv_ca02h),
    .kmask_ca02h    (kill_warp_mask),
    .kep_ca02h      (kill_epoch),
    .kmask_c_ca02h  (kmask_c_ca02h),
    .kmask_s_ca02h  (kill_warp_mask_syu),
    .kkind_ca02h    (kkind_ca02h),
    .hk0_ca02h      (hk0_ca02h),
    .kph_ca02h      (kph_ca02h),
    .kwait_ca02h    (kwait_ca02h),
    .krk_ca02h      (krk_ca02h),
    .kend_ca02h     (kend_ca02h),
    .dead_ca02h     (dead_ca02h),
    .kpf_ca02h      (kpf_ca02h),
    .kmay_ca02h     (kmay_ca02h),
    .bu_ca02h       (bu_ca02h),
    .cclr_v_ca02h   (cclr_v_ca02h),
    .cclr_i_ca02h   (cclr_i_ca02h),
    .own_done_ca02h (own_done_ca02h),
    .own_rdata_ca02h(own_rdata_ca02h),
    .own_err_ca02h  (own_err_ca02h),
    .qsc_ca02h      (qsc_ca02h)
  );

  // ---- rau_intake ------------------------------------------------------------
  rau_intake u_intake (
    .rau_core_clk   (rau_core_clk),
    .rst_n          (rst_n),
    .cfgv_ca00h     (cru_rau_cfg_valid),
    .le_ca01h       (cru_rau_cfg_payload.launch_enable),
    .dt_ca01h       (cru_rau_cfg_payload.demotion_threshold),
    .pt_ca01h       (cru_rau_cfg_payload.progress_threshold),
    .asid_ca01h     (cru_rau_cfg_payload.asid),
    .kreq_ca01h     (cru_rau_cfg_payload.kill_req),
    .kgrid_ca01h    (cru_rau_cfg_payload.kill_grid),
    .gv_ca00h       (cru_rau_grid_valid),
    .gidx_ca01h     (cru_rau_grid_payload.grid_beat_idx),
    .glast_ca01h    (cru_rau_grid_payload.grid_beat_last),
    .gdata_ca01h    (cru_rau_grid_payload.grid_beat_data),
    .kv_ca01h       (kv_ca02h),
    .kkind_ca01h    (kkind_ca02h),
    .hk0_ca01h      (hk0_ca02h),
    .kph_ca01h      (kph_ca02h),
    .kwait_ca01h    (kwait_ca02h),
    .krk_ca01h      (krk_ca02h),
    .kend_ca01h     (kend_ca02h),
    .dead_ca01h     (dead_ca02h),
    .exh_ca01h      (exh_ca02h),
    .nol_ca01h      (nol_ca02h),
    .fsel_ca01h     (fsel_ca02h),
    .msel_ca01h     (msel_ca02h),
    .gev_cr_ca01h   (rau_cru_grid_evt_credit),
    .gev_v_ca02h    (rau_cru_grid_evt_valid),
    .gev_wk_ca02h   (rau_cru_grid_evt_wake),
    .cfg_cr_ca01h   (cru_rau_cfg_credit),
    .grid_cr_ca01h  (cru_rau_grid_credit),
    .cfg_sl_ca01h   (cru_rau_cfg_stall),
    .grid_sl_ca01h  (cru_rau_grid_stall),
    .ilv_ca02h      (ilv_ca02h),
    .alv_ca01h      (alv_ca02h),
    .gev_ca03h      (rau_cru_grid_evt_payload),   // {grid_evt, grid_tag, grid_cause}: the struct's order
    .glive_ca02h    (glive_ca02h),
    .gkset_ca02h    (gkset_ca02h),
    .gtag_ca02h     (gtag_ca02h),
    .sgv_ca02h      (sgv_ca02h),
    .sgtag_ca02h    (sgtag_ca02h),
    .stend_ca03h    (stend_ca03h),
    .acc_ld_ca03h   (acc_ld_ca03h),
    .acc_v_ca02h    (acc_v_ca02h),
    .acc_e_ca02h    (acc_e_ca02h),
    .acc_w_ca02h    (acc_w_ca02h),
    .acc_gran_ca02h (acc_gran_ca02h),
    .acc_bar_ca02h  (acc_bar_ca02h),
    .acc_cnt_ca02h  (acc_cnt_ca02h),
    .acc_nz_ca02h   (acc_nz_ca02h),
    .acc_first_ca02h(acc_first_ca02h),
    .gth_ca02h      (gth_ca02h),
    .gbar_ca02h     (),              // OPEN: no reader (rau_admit takes acc_* at acceptance)
    .ggran_ca02h    (),              // OPEN: no reader
    .gcnt_ca02h     (),              // OPEN: no reader
    .gfirst_ca02h   (),              // OPEN: no reader
    .le_ca02h       (),              // OPEN: no reader (rau_admit takes launch_enable from cfg)
    .dt_ca02h       (dt_ca02h),
    .pt_ca02h       (pt_ca02h),
    .asid_ca02h     (asid_ca02h),
    .fpc_ca02h      (fpc_ca02h),
    .fclo_ca02h     (fclo_ca02h),
    .fchi_ca02h     (fchi_ca02h),
    .mlb_ca02h      (mlb_ca02h),
    .mcb_ca02h      (mcb_ca02h),
    .mcl_ca02h      (mcl_ca02h),
    .mlo_ca02h      (mlo_ca02h)
  );

  // ---- rau_admit -------------------------------------------------------------
  rau_admit u_admit (
    .rau_core_clk   (rau_core_clk),
    .rst_n          (rst_n),
    .cfgv_ca00h     (cru_rau_cfg_valid),
    .le_ca01h       (cru_rau_cfg_payload.launch_enable),
    .kreq_ca01h     (cru_rau_cfg_payload.kill_req),
    .stv_ca00h      (ooe_rau_status_valid),
    .ft_ca01h       (ooe_rau_status_payload.fault_taken),
    .mdv_ca00h      (pca_rau_mig_done_valid),
    .ue_ca01h       (pca_rau_mig_done_payload.ue),
    .acc_ld_ca00h   (acc_ld_ca03h),
    .acc_v_ca01h    (acc_v_ca02h),
    .acc_e_ca01h    (acc_e_ca02h),
    .acc_w_ca01h    (acc_w_ca02h),
    .acc_gran_ca01h (acc_gran_ca02h),
    .acc_bar_ca01h  (acc_bar_ca02h),
    .acc_cnt_ca01h  (acc_cnt_ca02h),
    .acc_nz_ca01h   (acc_nz_ca02h),
    .acc_first_ca01h(acc_first_ca02h),
    .kv_ca01h       (kv_ca02h),
    .kkind_ca01h    (kkind_ca02h),
    .hk0_ca01h      (hk0_ca02h),
    .kph_ca01h      (kph_ca02h),
    .kwait_ca01h    (kwait_ca02h),
    .kend_ca01h     (kend_ca02h),
    .dead_ca01h     (dead_ca02h),
    .kmay_ca01h     (kmay_ca02h),
    .cclr_v_ca01h   (cclr_v_ca02h),
    .cclr_i_ca01h   (cclr_i_ca02h),
    .cfree_ca01h    (cfree_ca02h),
    .sfv_ca01h      (sfv_ca02h),
    .sfs_ca01h      (sfs_ca02h),
    .rf_ca01h       (rf_ca02h),
    .apend_ca01h    (apend_ca02h),
    .sret_ca01h     (sret_ca02h),
    .crd_ca01h      (crd_ca02h),
    .crl_ca01h      (crl_ca02h),
    .zdv_ca00h      (spm_rau_zero_done_valid),
    .dlv_ca00h      (miu_rau_drain_valid),
    .dl_ca01h       (miu_rau_drain_payload.drained_slots),
    .zcr_ca01h      (rau_spm_zero_credit),
    .zv_ca02h       (rau_spm_zero_valid),
    .zwk_ca02h      (rau_spm_zero_wake),
    .zd_cr_ca01h    (spm_rau_zero_done_credit),
    .zd_sl_ca01h    (spm_rau_zero_done_stall),
    .alv_ca02h      (alv_ca02h),
    .ilv_ca01h      (ilv_ca02h),
    .zp_ca03h       ({rau_spm_zero_payload.spm_limit, rau_spm_zero_payload.spm_base}),
    .adm_v_ca02h    (adm_v_ca02h),
    .adm_s_ca02h    (adm_s_ca02h),
    .adm_m_ca02h    (adm_m_ca02h),
    .adm_wk_ca02h   (adm_wk_ca02h),
    .adm_g_ca02h    (adm_g_ca02h),
    .msel_ca02h     (msel_ca02h),
    .adm_ct_ca02h   (),              // OPEN: no reader (rau_ctx reads each slot's ctaid, sctaid)
    .adm_sb_ca02h   (adm_sb_ca02h),
    .adm_sl_ca02h   (adm_sl_ca02h),
    .adm_bb_ca02h   (adm_bb_ca02h),
    .adm_bc_ca02h   (adm_bc_ca02h),
    .adm_w_ca02h    (adm_w_ca02h),
    .syg_ca02h      (syg_ca02h),
    .exh_ca02h      (exh_ca02h),
    .nol_ca02h      (nol_ca02h),
    .slive_ca02h    (slive_ca02h),
    .sctaid_ca02h   (sctaid_ca02h),
    .ocnt_ca02h     (aocnt_ca02h)
  );

  // ---- rau_ctx ---------------------------------------------------------------
  rau_ctx u_ctx (
    .rau_core_clk   (rau_core_clk),
    .rst_n          (rst_n),
    .stv_ca00h      (ooe_rau_status_valid),
    .stw_ca01h      (ooe_rau_status_payload.warp_id),
    .ft_ca01h       (ooe_rau_status_payload.fault_taken),
    .stl_ca01h      (ooe_rau_status_payload.stalled),
    .mlc_ca01h      (ooe_rau_status_payload.mlc_miss_seen),
    .ret_ca01h      (ooe_rau_status_payload.retired_since_restore),
    .ex_ca01h       (ooe_rau_status_payload.exited),
    .mo_ca01h       (ooe_rau_status_payload.memops_out),
    .wt_ca01h       (ooe_rau_status_payload.waiting),
    .drv_ca00h      (ooe_rau_drained_valid),
    .drw_ca01h      (ooe_rau_drained_payload.warp_id),
    .dref_ca01h     (ooe_rau_drained_payload.refused),
    .mdv_ca00h      (pca_rau_mig_done_valid),
    .mdw_ca01h      (pca_rau_mig_done_payload.warp_id),
    .mdd_ca01h      (pca_rau_mig_done_payload.direction),
    .ue_ca01h       (pca_rau_mig_done_payload.ue),
    .syv_ca00h      (syu_rau_ready_valid),
    .syw_ca01h      (syu_rau_ready_payload.warp_id),
    .mrv_ca00h      (miu_rau_ready_valid),
    .mrw_ca01h      (miu_rau_ready_payload.warp_id),
    .twv_ca00h      (cru_twake_valid),
    .tww_ca00h      (cru_twake_id),
    .mwv_ca00h      (dcu_mwake_valid),
    .mww_ca00h      (dcu_mwake_id),
    .aocr_ca01h     (rau_ooe_alloc_credit),
    .dmcr_ca01h     (rau_ooe_demote_credit),
    .sycr_ca01h     (rau_syu_alloc_credit),
    .mccr_ca01h     (rau_miu_cta_credit),
    .flcr_ca01h     (rau_fet_launch_credit),
    .rmcr_ca01h     (rau_rcu_mig_credit),
    .fmcr_ca01h     (rau_fet_mig_credit),
    .pmcr_ca01h     (rau_pca_mig_credit),
    .adm_v_ca01h    (adm_v_ca02h),
    .adm_s_ca01h    (adm_s_ca02h),
    .adm_m_ca01h    (adm_m_ca02h),
    .adm_wk_ca01h   (adm_wk_ca02h),
    .adm_g_ca01h    (adm_g_ca02h),
    .adm_sb_ca01h   (adm_sb_ca02h),
    .adm_sl_ca01h   (adm_sl_ca02h),
    .adm_bb_ca01h   (adm_bb_ca02h),
    .adm_bc_ca01h   (adm_bc_ca02h),
    .adm_w_ca01h    (adm_w_ca02h),
    .syg_ca01h      (syg_ca02h),
    .sct_ca01h      (sctaid_ca02h),
    .dt_ca01h       (dt_ca02h),
    .pt_ca01h       (pt_ca02h),
    .asid_ca01h     (asid_ca02h),
    .gth_ca01h      (gth_ca02h),
    .fpc_ca01h      (fpc_ca02h),
    .fclo_ca01h     (fclo_ca02h),
    .fchi_ca01h     (fchi_ca02h),
    .mlb_ca01h      (mlb_ca02h),
    .mcb_ca01h      (mcb_ca02h),
    .mcl_ca01h      (mcl_ca02h),
    .mlo_ca01h      (mlo_ca02h),
    .kv_ca01h       (kv_ca02h),
    .kkind_ca01h    (kkind_ca02h),
    .kph_ca01h      (kph_ca02h),
    .kwait_ca01h    (kwait_ca02h),
    .krk_ca01h      (krk_ca02h),
    .kend_ca01h     (kend_ca02h),
    .dead_ca01h     (dead_ca02h),
    .kpf_ca01h      (kpf_ca02h),
    .kmask_c_ca01h  (kmask_c_ca02h),
    .bu_ca01h       (bu_ca02h),
    .cclr_v_ca01h   (cclr_v_ca02h),
    .cclr_i_ca01h   (cclr_i_ca02h),
    // ccv_rau_ooe_alloc
    .aov_ca02h      (rau_ooe_alloc_valid),
    .aop_ca03h      (rau_ooe_alloc_payload.alloc_op),
    .aow_ca03h      (rau_ooe_alloc_payload.warp_id),
    .aot_ca03h      (rau_ooe_alloc_payload.tier1_id),
    .aoct_ca03h     (rau_ooe_alloc_payload.ctaid),
    .aowic_ca03h    (rau_ooe_alloc_payload.warp_in_cta),
    .aobc_ca03h     (rau_ooe_alloc_payload.barrier_count),
    .aos_ca03h      (rau_ooe_alloc_payload.cta_slot),
    // ccv_rau_ooe_demote
    .dmv_ca02h      (rau_ooe_demote_valid),
    .dmw_ca03h      (rau_ooe_demote_payload.warp_id),
    // ccv_rau_syu_alloc
    .syav_ca02h     (rau_syu_alloc_valid),
    .syop_ca03h     (rau_syu_alloc_payload.syu_alloc_op),
    .sys_ca03h      (rau_syu_alloc_payload.cta_slot),
    .sybb_ca03h     (rau_syu_alloc_payload.barrier_base),
    .sybc_ca03h     (rau_syu_alloc_payload.barrier_count),
    .sym_ca03h      (rau_syu_alloc_payload.warp_mask),
    .syw_ca03h      (rau_syu_alloc_payload.warp_id),
    .syll_ca03h     (rau_syu_alloc_payload.last_lanes),
    // ccv_rau_miu_cta
    .mcv_ca02h      (rau_miu_cta_valid),
    .mcs_ca03h      (rau_miu_cta_payload.cta_slot),
    .mcsb_ca03h     (rau_miu_cta_payload.spm_base),
    .mcsl_ca03h     (rau_miu_cta_payload.spm_limit),
    .mclb_ca03h     (rau_miu_cta_payload.launch_block_addr),
    .mccb_ca03h     (rau_miu_cta_payload.const_base),
    .mccl_ca03h     (rau_miu_cta_payload.const_limit),
    .mclo_ca03h     (rau_miu_cta_payload.local_base),
    // ccv_rau_fet_launch
    .flv_ca02h      (rau_fet_launch_valid),
    .flw_ca03h      (rau_fet_launch_payload.warp_id),
    .flt_ca03h      (rau_fet_launch_payload.tier1_id),
    .flpc_ca03h     (rau_fet_launch_payload.start_pc),
    .flcb_ca03h     ({flvh_ca03h, floh_ca03h, flvl_ca03h, flol_ca03h}),   // {code_hi, code_lo}
    .flas_ca03h     (rau_fet_launch_payload.asid),
    .fls_ca03h      (rau_fet_launch_payload.cta_slot),
    .flm_ca03h      (rau_fet_launch_payload.live_mask),
    // ccv_rau_rcu_mig, ccv_rau_fet_mig, ccv_rau_pca_mig
    .rmv_ca02h      (rau_rcu_mig_valid),
    .rmw_ca03h      (rau_rcu_mig_payload.warp_id),
    .rmd_ca03h      (rau_rcu_mig_payload.direction),
    .fmv_ca02h      (rau_fet_mig_valid),
    .fmw_ca03h      (rau_fet_mig_payload.warp_id),
    .fmt_ca03h      (rau_fet_mig_payload.tier1_id),
    .fmd_ca03h      (rau_fet_mig_payload.direction),
    .fmas_ca03h     (rau_fet_mig_payload.asid),          // direction 1; 0 on direction 0 (WA re:WI-112)
    .fmcb_ca03h     (rau_fet_mig_payload.code_bounds),   // the VPNs {hi, lo}, as fet_launch's
    .pmv_ca02h      (rau_pca_mig_valid),
    .pmw_ca03h      (rau_pca_mig_payload.warp_id),
    .pmd_ca03h      (rau_pca_mig_payload.direction),
    .pmp_ca03h      (rau_pca_mig_payload.pca_place),
    // to rau_admit, rau_intake, rau_kill, DCU
    .dclr_ca02h     (rau_dcu_clr),
    .cfree_ca02h    (cfree_ca02h),
    .sfv_ca02h      (sfv_ca02h),
    .sfs_ca02h      (sfs_ca02h),
    .rf_ca02h       (rf_ca02h),
    .apend_ca02h    (apend_ca02h),
    .sret_ca02h     (sret_ca02h),
    .crd_ca02h      (crd_ca02h),
    .crl_ca02h      (crl_ca02h),
    .fsel_ca02h     (fsel_ca02h),
    .clive_ca02h    (clive_ca02h),
    // channel ends
    .sibi_ca01h     (ilv_ca02h),
    .wk_ao_ca02h    (rau_ooe_alloc_wake),
    .wk_mc_ca02h    (rau_miu_cta_wake),
    .wk_sy_ca02h    (rau_syu_alloc_wake),
    .wk_fl_ca02h    (rau_fet_launch_wake),
    .wk_dm_ca02h    (rau_ooe_demote_wake),
    .wk_rm_ca02h    (rau_rcu_mig_wake),
    .wk_fm_ca02h    (rau_fet_mig_wake),
    .wk_pm_ca02h    (rau_pca_mig_wake),
    .cr_st_ca01h    (ooe_rau_status_credit),
    .cr_dr_ca01h    (ooe_rau_drained_credit),
    .cr_md_ca01h    (pca_rau_mig_done_credit),
    .cr_sy_ca01h    (syu_rau_ready_credit),
    .cr_mr_ca01h    (miu_rau_ready_credit),
    .sl_st_ca01h    (ooe_rau_status_stall),
    .sl_dr_ca01h    (ooe_rau_drained_stall),
    .sl_md_ca01h    (pca_rau_mig_done_stall),
    .sl_sy_ca01h    (syu_rau_ready_stall),
    .sl_mr_ca01h    (miu_rau_ready_stall),
    .cslot_ca02h    (cslot_ca02h),
    .cwic_ca02h     (cwic_ca02h),
    .sgrid_ca02h    (sgrid_ca02h),
    .fw_ca02h       (fw_ca02h),
    .ocnt_ca02h     ({cocnt_ca02h, cocnt0_ca02h}),
    .cqb_ca02h      (cqb_ca02h)
  );
  /* verilator lint_on PINCONNECTEMPTY */

  // ---- The block's other outputs: constants ----------------------------------
`ifdef CCV_TRACE
  assign rau_fet_launch_tid   = '0;
  assign rau_ooe_alloc_tid    = '0;
  assign rau_ooe_demote_tid   = '0;
  assign rau_rcu_mig_tid      = '0;
  assign rau_fet_mig_tid      = '0;
  assign rau_pca_mig_tid      = '0;
  assign rau_miu_cta_tid      = '0;
  assign rau_syu_alloc_tid    = '0;
  assign rau_cru_grid_evt_tid = '0;
  assign rau_spm_zero_tid     = '0;
  // ccv_miu_rau_drain is a level (schema level; TI-962 (b), TI-967): no
  // credit and no stall; the checker bank holds both low.
  assign miu_rau_drain_credit = 1'b0;
  assign miu_rau_drain_stall  = 1'b0;
`endif
endmodule
