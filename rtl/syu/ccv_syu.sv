//===-- ccv_syu.sv - SYU: the block's top (S19) ---------------------------===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 141): S19 (the top), S15 (syu_ctx), S16
//       (syu_ans), S17 (syu_front), S18 (syu_bar).
// Model: sim/syu/syu_core.cpp; sim/syu/syu_block.cpp (the ports).
//
// The stub's module and its generated ports (ccv_syu_ports.svh): the swap
// from rtl/top/stubs/ccv_syu.sv is a file-list change. This module holds
// instances, wires, constants, one ccv_common_clk on core_clk and a core_clk
// wake detector of capture flops only, no logic after them (NGD-5).
//
// - syu_front: the two inbound channels (each cr_dst FLOPPED; the wrapper's
//   repeater holds the boundary flop, so front reads the ports), D, R, X's
//   register (fx), O1, O2.
// - syu_bar: X, M, W, C1, C2 (pipe, cnt, row).
// - syu_ctx x 32: each context's state, candidates and wake bits.
// - syu_ans: the four outbound channels (cr_cnt REG_LATE; the outputs are
//   its flops), the cru FIFO, kill_ack, and the gate's quiesced (qsc).
// - ccv_common_csr_hdr: words 0-3 (CSR_TYPE_SYU), OWN 0. On core_clk, as
//   RCU's: a request reaches it while the block sleeps, it flops csr_valid
//   at the port and answers from its own flops. CG_CTRL is live: the gate's
//   override and thresholds are its. STATUS.idle is ans's qsc. So
//   csr_valid is no wake source, of the gate or the outbound wake: no gated
//   flop reads a request (re:TI-958 (2b)).
//
// The wake detector (S19), on core_clk: each pulse that lands while the
// block may sleep is captured on the ungated clock and the gated flops read
// the capture a cycle later. Each is the flop the children read before S19
// (held one cycle, not delayed), so the model's timing is unchanged.
// - kill: kd_v <= kill_valid every cycle; kd_ep, kd_km enabled by kd_v (the
//   mask and the epoch land beside kd_v, P4), held to the next kill. front,
//   bar, ctx and ans read them where they read front's kill flops.
// - twake, mwake, in two stages (P14, re:SI-28 (2)): stage 1 captures
//   cru_twake_valid/_id and dcu_mwake_valid/_id raw (12 flops); stage 2 is
//   tw_hit[c] <= s1 twake valid && s1 twake id == c, mw_hit likewise,
//   decoded between the detector's own two flops, each 32 gated on stage
//   1's valid or a hit still set (own flops, CG-5). Slice c's own wake
//   bits hold them (S15). A twake at the port in P releases at P + 5.
// - The outbound wake: one flop of OR(both inbound _wake, twake, mwake,
//   kill_valid, !qsc, and sv: stage 1's valids or the kill's capture,
//   this cycle or the two before), a keep copy for each of the
//   four outbound _wake (NGD-7). Awake, it is high; asleep, it rises the
//   cycle after any input that opens the gate (P + 1), CCV_WAKE_LAT ahead
//   of a valid. sv covers the cycles between a sideband valid and qsc's
//   fall (stage 1, stage 2, the slice's wake bit, ans's qsc: a twake's
//   release, the shortest path).
// These flops are outside the gate: SYU's 2% holds them (S19). The slices'
// wake bits sit in each slice's group, led by the hits' decode (SI-37).
//
// Reset: the block's reset stage (AR 598, CCV_RST_LAT 2; TI-976) flops
// rst_n once on core_clk, in three kept copies, one a child group; every
// child flops its copy again before any use (RST-1), so reset reaches every
// endpoint at cycle 2 (RST-2). The detector's flops need none (written every
// cycle, or enabled by one that is).
//
// The bar macros' DFT pins (SA-31 (2), TI-958): ccv_syu_bist_ports.svh's
// BIST group 1, the two spare rows, scan_en and test_en, after the port
// list, go to syu_bar unchanged; ccv_syu_w ties them off (params/bist.json).
// Trace ids (CCV_TRACE) are not carried: every _tid output is 0.
//
// Controls (test/syu/run-rtl.sh; each must fail the bench):
// CCV_MUT_TOP_RAWTWAKE (the slices take the raw twake, no capture),
// CCV_MUT_TOP_WAKE1STAGE (stage 2 decodes the raw sideband: P14 undone),
// CCV_MUT_TOP_RAWKILL (front takes kill_valid raw), CCV_MUT_TOP_NOWAKEO
// (the outbound wake tied 0), CCV_MUT_TOP_WAKESHORT (the wake leaves out
// last cycle's sideband valids); CCV_MUT_TOP_QSC_NOWAKEBIT is ans's.
//
// Stage tags (CCV-L23): the detector's flops are cb01h (kd_v, stage 1),
// cb02h (the hits, sv2; kd_ep, kd_km: loaded by kd_v), cb03h (sv3) and cb04h
// (the outbound wake, from ans's qsc at cb03h); each child's output keeps
// its own port's tag.
//===----------------------------------------------------------------------===//
`include "ccv_interfaces.svh"
`include "ccv_csr_pkg.sv"

/* verilator lint_off UNUSEDSIGNAL */
module ccv_syu (
  `include "ccv_syu_ports.svh"
  `include "ccv_syu_bist_ports.svh"
);
  localparam int NW  = ccv_params_pkg::CCV_WARP_CONTEXTS;      // 32
  localparam int NL  = ccv_params_pkg::CCV_WARP_LANES;         // 32
  localparam int WW  = ccv_params_pkg::CCV_W_WARP_ID;          // 5
  localparam int SW  = ccv_prov_pkg::CCV_P_W_CTA_SLOT;         // 3
  localparam int NS  = 1 << SW;                                // 8
  localparam int IW  = ccv_params_pkg::CCV_W_BAR_ID;           // 4
  localparam int NI  = 1 << IW;                                // 16
  localparam int EW  = ccv_params_pkg::CCV_W_BAR_ENTRY;        // 6
  localparam int NE  = 1 << EW;                                // 64
  localparam int LM  = ccv_params_pkg::CCV_W_LANE_MASK;        // 32
  localparam int LIW = ccv_params_pkg::CCV_W_LANE_IDX;         // 5
  localparam int BCW = ccv_params_pkg::CCV_L_W_BAR_COUNT;      // 5
  localparam int WC  = ccv_params_pkg::CCV_W_WAIT_COUNT;       // 32
  localparam int FW  = 6;                                      // ans's cfree, signed
  localparam int NWAKE = 5;   // the two inbound _wake, twake, mwake, kill (csr_hdr is on core_clk)

`ifdef CCV_MUT_TOP_RAWTWAKE
  localparam bit M_RAWTWAKE = 1'b1;
`else
  localparam bit M_RAWTWAKE = 1'b0;
`endif
`ifdef CCV_MUT_TOP_WAKE1STAGE
  localparam bit M_WAKE1STAGE = 1'b1;
`else
  localparam bit M_WAKE1STAGE = 1'b0;
`endif
`ifdef CCV_MUT_TOP_RAWKILL
  localparam bit M_RAWKILL = 1'b1;
`else
  localparam bit M_RAWKILL = 1'b0;
`endif
`ifdef CCV_MUT_TOP_WAKESHORT
  localparam bit M_WAKESHORT = 1'b1;
`else
  localparam bit M_WAKESHORT = 1'b0;
`endif
`ifdef CCV_MUT_TOP_NOWAKEO
  localparam bit M_NOWAKEO = 1'b1;
`else
  localparam bit M_NOWAKEO = 1'b0;
`endif

  // ---- The block's reset stage (AR 598: CCV_RST_LAT = 2, Q-37) -------------
  // One flop of rst_n ahead of every child, which flops it again before any
  // use (RST-1), so reset reaches every endpoint at cycle 2 (RST-2). Three
  // kept copies, each a group of children: contexts 0-15, contexts 16-31, and
  // the rest. On core_clk, the ungated clock, so the stage runs whatever the
  // block's gate does. Not gated: the module's allowance (as RCU's, 34137a4c4).
  (* keep *) logic ca_rst_r01h_n;   // syu_ctx 0-15
  (* keep *) logic cb_rst_r01h_n;   // syu_ctx 16-31
  (* keep *) logic co_rst_r01h_n;   // gate, csr header, front, bar, ans, checks
  always_ff @(posedge core_clk) begin
    ca_rst_r01h_n <= rst_n;
    cb_rst_r01h_n <= rst_n;
    co_rst_r01h_n <= rst_n;
  end

  // ---- The clock gate ------------------------------------------------------
  localparam int HDR_HW = ccv_csr_pkg::CSR_HDR_CG_CTRL_HYST_QUIESCE_W;
  localparam int CG_HW  = ccv_prov_pkg::CCV_CG_HYST_W;
  logic syu_core_clk, cg_gated_cb02h, qsc_cb03h;
  logic [NWAKE-1:0] wake_cb00h;
  logic hdr_cg_ovr_cb01h;
  logic [HDR_HW-1:0] hdr_hyst_q_cb01h, hdr_hyst_s_cb01h;
  assign wake_cb00h = {kill_valid, dcu_mwake_valid, cru_twake_valid,
                       rau_syu_alloc_wake, ooe_syu_bar_wake};
  ccv_common_clk #(.NWAKE(NWAKE)) u_cg (
    .clk         (core_clk),
    .rst_n       (co_rst_r01h_n),
    .quiesced    (qsc_cb03h),
    .stalled     (1'b0),
    .hyst_quiesce(CG_HW'(hdr_hyst_q_cb01h)),
    .hyst_stall  (CG_HW'(hdr_hyst_s_cb01h)),
    .wake        (wake_cb00h),
    .cg_override (hdr_cg_ovr_cb01h),
    .te          (1'b0),
    .gclk        (syu_core_clk),
    .gated       (cg_gated_cb02h)
  );
`ifdef CCV_CHECK
  assign clk_gated = cg_gated_cb02h;
`endif

  // ---- The CSR slot --------------------------------------------------------
  logic hdr_own_v_cb02h;
  logic [ccv_prelim_pkg::CCV_L_W_CSR_WORD+ccv_params_pkg::CCV_W_CSR:0] hdr_own_req_cb02h;
  ccv_common_csr_hdr #(
    .BLK_TYPE(ccv_csr_pkg::CSR_TYPE_SYU),
    .INST    (0),
    .CG_LIVE (1'b1),
    .OWN     (1'b0)
  ) u_csr_hdr (
    .clk         (core_clk),
    .rst_n       (co_rst_r01h_n),
    .csr_valid   (csr_valid),
    .csr_req     (csr_req),
    .csr_rsp     (csr_rsp),
    .csr_credit  (csr_credit),
    .own_v       (hdr_own_v_cb02h),
    .own_req     (hdr_own_req_cb02h),
    .own_done    (1'b0),
    .own_rdata   ('0),
    .own_err     (1'b0),
    .idle        (qsc_cb03h),
    .cg_override (hdr_cg_ovr_cb01h),
    .hyst_quiesce(hdr_hyst_q_cb01h),
    .hyst_stall  (hdr_hyst_s_cb01h)
  );

  // ---- The wake detector (core_clk) ----------------------------------------
  logic          kd_v_cb01h, kd_en_cb01h;
  logic [1:0]    kd_ep_cb01h;
  logic [NW-1:0] kd_km_cb01h;
  logic          s1_tv_cb01h, s1_mv_cb01h;
  logic [WW-1:0] s1_tid_cb01h, s1_mid_cb01h;
  logic [NW-1:0] tw_hit_cb02h, mw_hit_cb02h;
  (* keep *) logic wake_ooe_cb04h, wake_fet_cb04h, wake_rau_cb04h, wake_cru_cb04h;
  logic          wake_n_cb03h, sv_cb01h, sv2_cb02h, sv3_cb03h;
  assign kd_en_cb01h = kd_v_cb01h;
  always_ff @(posedge core_clk) begin
    kd_v_cb01h <= kill_valid;
    // P14's stage 1: the sideband raw.
    s1_tv_cb01h  <= cru_twake_valid;
    s1_tid_cb01h <= cru_twake_id;
    s1_mv_cb01h  <= dcu_mwake_valid;
    s1_mid_cb01h <= dcu_mwake_id;
    // A sideband valid or a kill in the last three cycles (sv, sv2, sv3):
    // holds the outbound wake until qsc can see it (stage 1, stage 2, the
    // slice's wake bit, ans's qsc: four cycles from the port). Without it,
    // a qsc that rises as the valid lands (a credit home) drops the wake
    // short of a twake's or mwake's release (S19's lead).
    sv2_cb02h  <= sv_cb01h;
    sv3_cb03h  <= sv2_cb02h;
    // The kill's boundary flops (P4), loaded by its valid's.
    if (kd_en_cb01h) begin
      kd_ep_cb01h <= kill_epoch;
      kd_km_cb01h <= kill_warp_mask;
    end
  end
  // P14's stage 2 (CCV_MUT_TOP_WAKE1STAGE decodes the raw sideband), each
  // 32 gated on stage 1's valid or a hit to clear: both SYU's own flops
  // (CG-5), and a disabled cycle holds the zeros the decode would load.
  logic tw_en_cb01h, mw_en_cb01h;
  // The decode the hit flops load, which also leads each slice's ev a cycle
  // ahead of its hit (SI-37: the wake bits sit in the slice's gate).
  logic [NW-1:0] twake_dec_cb01h, mwake_dec_cb01h;
  always_comb
    for (int c = 0; c < NW; c++) begin
      twake_dec_cb01h[c] = M_WAKE1STAGE ? cru_twake_valid && cru_twake_id == WW'(c) :
                                     s1_tv_cb01h && s1_tid_cb01h == WW'(c);
      mwake_dec_cb01h[c] = M_WAKE1STAGE ? dcu_mwake_valid && dcu_mwake_id == WW'(c) :
                                     s1_mv_cb01h && s1_mid_cb01h == WW'(c);
    end
  assign tw_en_cb01h = (M_WAKE1STAGE ? cru_twake_valid : s1_tv_cb01h) || (|tw_hit_cb02h);
  assign mw_en_cb01h = (M_WAKE1STAGE ? dcu_mwake_valid : s1_mv_cb01h) || (|mw_hit_cb02h);
  always_ff @(posedge core_clk) begin
    if (tw_en_cb01h) begin
      tw_hit_cb02h <= twake_dec_cb01h;
    end
    if (mw_en_cb01h) begin
      mw_hit_cb02h <= mwake_dec_cb01h;
    end
  end
  assign sv_cb01h     = s1_tv_cb01h || s1_mv_cb01h || kd_v_cb01h;
  assign wake_n_cb03h = !M_NOWAKEO && (ooe_syu_bar_wake || rau_syu_alloc_wake || cru_twake_valid ||
                      dcu_mwake_valid || kill_valid || ((sv_cb01h || sv2_cb02h || sv3_cb03h) && !M_WAKESHORT) ||
                      !qsc_cb03h);
  always_ff @(posedge core_clk) begin
    wake_ooe_cb04h <= wake_n_cb03h;
    wake_fet_cb04h <= wake_n_cb03h;
    wake_rau_cb04h <= wake_n_cb03h;
    wake_cru_cb04h <= wake_n_cb03h;
  end
  assign syu_ooe_rel_wake   = wake_ooe_cb04h;
  assign syu_fet_rel_wake   = wake_fet_cb04h;
  assign syu_rau_ready_wake = wake_rau_cb04h;
  assign syu_cru_wait_wake  = wake_cru_cb04h;

  // The controls' raw paths (the bench only; each must fail it).
  logic          f_kv_cb01h;
  logic [NW-1:0] twhit_cb02h, rtw_cb00h;
  for (genvar c = 0; c < NW; c++) begin : g_rtw
    assign rtw_cb00h[c] = cru_twake_valid && cru_twake_id == WW'(c);
  end
  assign f_kv_cb01h  = M_RAWKILL ? kill_valid : kd_v_cb01h;
  assign twhit_cb02h = M_RAWTWAKE ? rtw_cb00h : tw_hit_cb02h;

  // ---- Nets between the children -------------------------------------------
  // front's
  logic          f_fxv_cb01h, f_fxa_cb01h, f_fxhd_cb01h;
  logic [WW-1:0] f_fxw_cb01h, f_fxwr_cb01h;
  logic [SW-1:0] f_fxsl_cb01h, f_fxslr_cb01h;
  logic [IW-1:0] f_fxid_cb01h, f_fxidr_cb01h, f_fxidc_cb01h;
  logic [NI-1:0] f_fxio_cb01h;
  logic [2:0]    f_fxkd_cb01h;
  logic [LM-1:0] f_fxis_cb01h, f_fxgu_cb01h, f_fxax_cb01h;
  logic [5:0]    f_fxp_cb01h;
  logic [15:0]   f_fxc_cb01h;
  logic [EW-1:0] f_fxent_cb01h;
  logic [NE-1:0] f_fxoh_cb01h;
  logic [NW-1:0] f_xhit_cb01h, f_xr_cb01h;
  logic          f_frv_cb01h, f_frc_cb01h;
  logic [WW-1:0] f_frw_cb01h;
  logic [SW-1:0] f_frsl_cb01h;
  logic          f_qne_cb01h, f_vb_cb01h;
  logic [WW-1:0] f_qhw_cb01h;
  logic [NW-1:0] f_o1hit_cb01h;
  logic [1:0]    f_o1k_cb01h;
  logic [SW-1:0] f_o1sl_cb01h;
  logic [EW-1:0] f_o1bs_cb01h;
  logic [BCW-1:0] f_o1ct_cb01h;
  logic          f_o2v_cb01h;
  logic [3:0]    f_o2op_cb01h;
  logic [NW-1:0] f_o2hit_cb01h;
  logic [SW-1:0] f_o2sl_cb01h;
  logic [WW-1:0] f_o2w_cb01h;
  logic [NW-1:0] f_o2mk_cb01h;
  logic [EW-1:0] f_o2bs_cb01h;
  logic [BCW-1:0] f_o2ct_cb01h;
  logic [LIW-1:0] f_o2ll_cb01h;
  logic          f_frsv_cb01h, f_fhold_cb01h, f_busy_cb01h;
  // bar's
  logic [NS-1:0] b_chk_cb01h;
  logic          b_xhold_cb01h, b_mcwa_cb01h, b_mla_cb01h;
  logic [WW-1:0] b_mw_cb01h;
  logic [SW-1:0] b_mlsl_cb01h;
  logic [NW-1:0] b_mhit_cb01h, b_mt_cb01h;
  logic          b_mkw_cb01h, b_mkp_cb01h, b_mkn_cb01h, b_mkm_cb01h, b_mka_cb01h;
  logic [IW-1:0] b_mid_cb01h;
  logic          b_mheld_cb01h, b_mpar_cb01h, b_maxz_cb01h, b_bhold_cb01h;
  logic [LM-1:0] b_missue_cb01h, b_mguard_cb01h, b_mmet_cb01h, b_maux_cb01h;
  logic [NW-1:0] b_c1hit_cb01h, b_c2hit_cb01h;
  logic [IW-1:0] b_c2id_cb01h;
  logic          b_c2par_cb01h, b_c2first_cb01h, b_c2final_cb01h, b_busy_cb01h;
  // the slices'
  logic [NW-1:0] c_cfet_cb03h, c_cooe_cb03h, c_crdy_cb03h, c_ccx_cb03h;
  logic [NW-1:0] c_wdr_cb03h, c_wdx_cb03h, c_tw_cb03h, c_mw_cb03h, c_ev_cb02h;
  logic [NW-1:0] c_wp_cb03h, c_armed_cb03h, c_killed_cb03h, c_valid_cb03h;
  logic [NW*NL-1:0] c_pend_cb03h;
  // ans's
  logic [2:0]    a_cana_cb03h, a_cancr_cb03h;
  logic          a_cxa_cb03h, a_cxb_cb03h, a_cxcr_cb03h;
  logic signed [FW-1:0] a_cfree_cb03h;
  logic          a_cfcr_cb03h;
  logic          a_kq_cb02h;
  logic [3:0]    a_credit_cb00h, a_stall_cb00h;
  logic [WW+NL-1:0] a_fetp_cb04h;
  logic [WW+WC-1:0] a_crup_cb04h;
  assign a_credit_cb00h = {syu_cru_wait_credit, syu_rau_ready_credit, syu_fet_rel_credit, syu_ooe_rel_credit};
  assign a_stall_cb00h  = {syu_cru_wait_stall, syu_rau_ready_stall, syu_fet_rel_stall, syu_ooe_rel_stall};

  // ---- syu_front -----------------------------------------------------------
  syu_front u_front (
    .syu_core_clk, .rst_n(co_rst_r01h_n),
    .bar_valid_cb00h      (ooe_syu_bar_valid),
    .bar_payload_cb00h    (ooe_syu_bar_payload),
    .op_valid_cb00h       (rau_syu_alloc_valid),
    .op_payload_cb00h     (rau_syu_alloc_payload),
    .kv_cb00h             (f_kv_cb01h),
    .kmask_cb00h          (kd_km_cb01h),
    .kill_warp_mask_cb00h (kill_warp_mask),
    .chk_cb00h            (b_chk_cb01h),
    .mla_cb00h            (b_mla_cb01h),
    .mlsl_cb00h           (b_mlsl_cb01h),
    .xhold_cb00h          (b_xhold_cb01h),
    .mcwa_cb00h           (b_mcwa_cb01h),
    .mw_cb00h             (b_mw_cb01h),
    .cfree_cb00h          (a_cfree_cb03h),
    .cfcr_cb00h           (a_cfcr_cb03h),
    .killed_cb00h         (c_killed_cb03h),
    .fxv_o_cb01h (f_fxv_cb01h), .fxa_o_cb01h (f_fxa_cb01h), .fxw_o_cb01h (f_fxw_cb01h),
    .fxwr_o_cb01h(f_fxwr_cb01h), .fxsl_o_cb01h(f_fxsl_cb01h), .fxslr_o_cb01h(f_fxslr_cb01h),
    .fxid_o_cb01h(f_fxid_cb01h), .fxidr_o_cb01h(f_fxidr_cb01h), .fxidc_o_cb01h(f_fxidc_cb01h), .fxio_o_cb01h(f_fxio_cb01h),
    .fxkd_o_cb01h(f_fxkd_cb01h), .fxis_o_cb01h(f_fxis_cb01h), .fxgu_o_cb01h(f_fxgu_cb01h),
    .fxax_o_cb01h(f_fxax_cb01h), .fxp_o_cb01h (f_fxp_cb01h), .fxc_o_cb01h (f_fxc_cb01h),
    .fxhd_o_cb01h(f_fxhd_cb01h), .fxent_o_cb01h(f_fxent_cb01h), .fxoh_o_cb01h(f_fxoh_cb01h),
    .xhit_o_cb01h(f_xhit_cb01h), .xr_o_cb01h  (f_xr_cb01h),
    .frv_o_cb01h (f_frv_cb01h), .frw_o_cb01h (f_frw_cb01h), .frsl_o_cb01h(f_frsl_cb01h),
    .frc_o_cb01h (f_frc_cb01h), .qne_o_cb01h (f_qne_cb01h), .qhw_o_cb01h (f_qhw_cb01h),
    .vb_o_cb01h  (f_vb_cb01h),
    .o1hit_o_cb01h(f_o1hit_cb01h), .o1k_o_cb01h(f_o1k_cb01h), .o1sl_o_cb01h(f_o1sl_cb01h),
    .o1bs_o_cb01h(f_o1bs_cb01h), .o1ct_o_cb01h(f_o1ct_cb01h),
    .o2v_o_cb01h (f_o2v_cb01h), .o2op_o_cb01h(f_o2op_cb01h), .o2hit_o_cb01h(f_o2hit_cb01h),
    .o2sl_o_cb01h(f_o2sl_cb01h), .o2w_o_cb01h (f_o2w_cb01h), .o2mk_o_cb01h(f_o2mk_cb01h),
    .o2bs_o_cb01h(f_o2bs_cb01h), .o2ct_o_cb01h(f_o2ct_cb01h), .o2ll_o_cb01h(f_o2ll_cb01h),
    .frsv_o_cb01h(f_frsv_cb01h), .fhold_o_cb01h(f_fhold_cb01h), .busy_o_cb01h(f_busy_cb01h),
    .bar_credit_o_cb01h(ooe_syu_bar_credit),
    .op_credit_o_cb01h (rau_syu_alloc_credit)
  );
  assign ooe_syu_bar_stall   = 1'b0;
  assign rau_syu_alloc_stall = 1'b0;

  // ---- syu_bar -------------------------------------------------------------
  syu_bar u_bar (
    .syu_core_clk, .rst_n(co_rst_r01h_n),
    .kin_cb00h  (f_kv_cb01h),
    .kinm_cb00h (kill_warp_mask),
    .kmask_cb00h(kd_km_cb01h),
    .vb_cb00h (f_vb_cb01h), .qne_cb00h(f_qne_cb01h), .qhw_cb00h(f_qhw_cb01h),
    .bvl_cb00h(ooe_syu_bar_valid), .bpw_cb00h(ooe_syu_bar_payload.warp_id),
    .frv_cb00h(f_frv_cb01h), .frw_cb00h(f_frw_cb01h), .frsl_cb00h(f_frsl_cb01h), .frc_cb00h(f_frc_cb01h),
    .fxa_cb00h(f_fxa_cb01h), .fxw_cb00h(f_fxw_cb01h), .fxwr_cb00h(f_fxwr_cb01h),
    .fxsl_cb00h(f_fxsl_cb01h), .fxslr_cb00h(f_fxslr_cb01h), .fxid_cb00h(f_fxid_cb01h),
    .fxidr_cb00h(f_fxidr_cb01h), .fxidc_cb00h(f_fxidc_cb01h), .fxio_cb00h(f_fxio_cb01h), .fxkd_cb00h(f_fxkd_cb01h),
    .fxis_cb00h(f_fxis_cb01h), .fxgu_cb00h(f_fxgu_cb01h), .fxax_cb00h(f_fxax_cb01h),
    .fxp_cb00h(f_fxp_cb01h), .fxc_cb00h(f_fxc_cb01h), .fxhd_cb00h(f_fxhd_cb01h),
    .fxent_cb00h(f_fxent_cb01h), .fxoh_cb00h(f_fxoh_cb01h),
    .o1hit_cb00h(f_o1hit_cb01h), .o1k_cb00h(f_o1k_cb01h), .o1sl_cb00h(f_o1sl_cb01h),
    .o1bs_cb00h(f_o1bs_cb01h), .o1ct_cb00h(f_o1ct_cb01h),
    .o2v_cb00h(f_o2v_cb01h), .o2op_cb00h(f_o2op_cb01h), .o2hit_cb00h(f_o2hit_cb01h),
    .o2sl_cb00h(f_o2sl_cb01h), .o2w_cb00h(f_o2w_cb01h), .o2mk_cb00h(f_o2mk_cb01h),
    .o2bs_cb00h(f_o2bs_cb01h), .o2ct_cb00h(f_o2ct_cb01h), .o2ll_cb00h(f_o2ll_cb01h),
    .chk_o_cb01h(b_chk_cb01h), .xhold_o_cb01h(b_xhold_cb01h), .mcwa_o_cb01h(b_mcwa_cb01h),
    .mw_o_cb01h(b_mw_cb01h), .mla_o_cb01h(b_mla_cb01h), .mlsl_o_cb01h(b_mlsl_cb01h),
    .mhit_o_cb01h(b_mhit_cb01h), .mkw_o_cb01h(b_mkw_cb01h), .mkp_o_cb01h(b_mkp_cb01h),
    .mkn_o_cb01h(b_mkn_cb01h), .mkm_o_cb01h(b_mkm_cb01h), .mka_o_cb01h(b_mka_cb01h),
    .mid_o_cb01h(b_mid_cb01h), .mheld_o_cb01h(b_mheld_cb01h), .mpar_o_cb01h(b_mpar_cb01h),
    .maxz_o_cb01h(b_maxz_cb01h), .missue_o_cb01h(b_missue_cb01h), .mguard_o_cb01h(b_mguard_cb01h),
    .mmet_o_cb01h(b_mmet_cb01h), .maux_o_cb01h(b_maux_cb01h), .mt_o_cb01h(b_mt_cb01h),
    .bhold_o_cb01h(b_bhold_cb01h), .c1hit_o_cb01h(b_c1hit_cb01h), .c2hit_o_cb01h(b_c2hit_cb01h),
    .c2id_o_cb01h(b_c2id_cb01h), .c2par_o_cb01h(b_c2par_cb01h), .c2first_o_cb01h(b_c2first_cb01h),
    .c2final_o_cb01h(b_c2final_cb01h), .busy_o_cb01h(b_busy_cb01h),
    .bist_g1_en_cb00h(bist_g1_en), .bist_g1_re_cb00h(bist_g1_re), .bist_g1_raddr_cb00h(bist_g1_raddr),
    .bist_g1_we_cb00h(bist_g1_we), .bist_g1_waddr_cb00h(bist_g1_waddr), .bist_g1_wdata_cb00h(bist_g1_wdata),
    .rep_bar_rf0_row_en_cb00h(rep_bar_rf0_row_en), .rep_bar_rf0_row_cb00h(rep_bar_rf0_row),
    .rep_bar_rf1_row_en_cb00h(rep_bar_rf1_row_en), .rep_bar_rf1_row_cb00h(rep_bar_rf1_row),
    .scan_en_cb00h(scan_en), .test_en_cb00h(test_en)
  );

  // ---- syu_ctx x 32 --------------------------------------------------------
  logic [NW-1:0] cx_rst_r01h_n;     // a context's copy, by its group
  assign cx_rst_r01h_n = {{(NW/2){cb_rst_r01h_n}}, {(NW/2){ca_rst_r01h_n}}};
  /* verilator lint_off PINCONNECTEMPTY */
  for (genvar c = 0; c < NW; c++) begin : g_ctx
    syu_ctx #(.C(c)) u_ctx (
      .syu_core_clk, .rst_n(cx_rst_r01h_n[c]),
      .xhit_cb01h (f_xhit_cb01h[c]), .o1hit_cb01h(f_o1hit_cb01h[c]), .c1hit_cb01h(b_c1hit_cb01h[c]),
      .kv_cb01h   (f_kv_cb01h), .kq_cb02h(a_kq_cb02h),
      .mhit_cb02h (b_mhit_cb01h[c]), .mkw_cb02h(b_mkw_cb01h), .mkp_cb02h(b_mkp_cb01h),
      .mkn_cb02h  (b_mkn_cb01h), .mkm_cb02h(b_mkm_cb01h), .mka_cb02h(b_mka_cb01h),
      .mid_cb02h  (b_mid_cb01h), .mheld_cb02h(b_mheld_cb01h), .mpar_cb02h(b_mpar_cb01h),
      .maux_cb02h (b_maxz_cb01h), .missue_cb02h(b_missue_cb01h), .mguard_cb02h(b_mguard_cb01h),
      .mmet_cb02h (b_mmet_cb01h), .mexp_cb02h(b_maux_cb01h),
      .o2hit_cb02h(f_o2hit_cb01h[c]), .o2f_cb02h(f_o2op_cb01h[0]), .o2a_cb02h(f_o2op_cb01h[1]),
      .o2d_cb02h  (f_o2op_cb01h[2]), .o2r_cb02h(f_o2op_cb01h[3]), .o2sl_cb02h(f_o2sl_cb01h),
      .c2hit_cb02h(b_c2hit_cb01h[c]), .c2id_cb02h(b_c2id_cb01h), .c2par_cb02h(b_c2par_cb01h),
      .c2first_cb02h(b_c2first_cb01h), .c2final_cb02h(b_c2final_cb01h),
      .kmask_cb02h(kd_km_cb01h),
      .cana_cb02h (a_cana_cb03h), .cancr_cb02h(a_cancr_cb03h),
      .cxa_cb02h  (a_cxa_cb03h), .cxb_cb02h(a_cxb_cb03h), .cxcr_cb02h(a_cxcr_cb03h),
      .twhit_cb02h(twhit_cb02h[c]), .mwhit_cb02h(mw_hit_cb02h[c]),
      .twl_cb01h  (twake_dec_cb01h[c]), .mwl_cb01h(mwake_dec_cb01h[c]),
      .cfet_cb03h (c_cfet_cb03h), .cooe_cb03h(c_cooe_cb03h), .crdy_cb03h(c_crdy_cb03h),
      .ccx_cb03h  (c_ccx_cb03h), .wdr_cb03h(c_wdr_cb03h), .wdx_cb03h(c_wdx_cb03h),
      .ev_cb02h   (c_ev_cb02h), .tw_cb03h(c_tw_cb03h), .mw_cb03h(c_mw_cb03h),
      .cfet_o_cb03h(c_cfet_cb03h[c]), .cooe_o_cb03h(c_cooe_cb03h[c]), .crdy_o_cb03h(c_crdy_cb03h[c]),
      .pend_o_cb03h(c_pend_cb03h[NL*c +: NL]),
      .valid_o_cb03h(c_valid_cb03h[c]), .slot_o_cb03h(), .res_o_cb03h(), .held_o_cb03h(),
      .armed_o_cb03h(c_armed_cb03h[c]), .wp_o_cb03h(c_wp_cb03h[c]), .tl_o_cb03h(),
      .cp_o_cb03h (c_ccx_cb03h[c]), .killed_o_cb03h(c_killed_cb03h[c]), .t0_o_cb03h(),
      .tw_o_cb03h (c_tw_cb03h[c]), .mw_o_cb03h(c_mw_cb03h[c]),
      .wdr_o_cb03h(c_wdr_cb03h[c]), .wdx_o_cb03h(c_wdx_cb03h[c]), .ev_o_cb02h(c_ev_cb02h[c])
    );
  end
  /* verilator lint_on PINCONNECTEMPTY */

  // ---- syu_ans -------------------------------------------------------------
`ifdef CCV_CHECK
  logic [3:0]    chk_cqn_cb03h;   // ans's cru FIFO count (syu_top_cru_room)
`endif
  syu_ans u_ans (
    .syu_core_clk, .rst_n(co_rst_r01h_n),
    .kv_cb01h    (f_kv_cb01h),
    .bv_cb01h    (ooe_syu_bar_valid),
    .ov_cb01h    (rau_syu_alloc_valid),
    .fbusy_cb02h (f_busy_cb01h),
    .bbusy_cb02h (b_busy_cb01h),
    .xr_cb02h    (f_xr_cb01h),
    .mt_cb02h    (b_mt_cb01h),
    .mkn_cb02h   (b_mkn_cb01h),
    .mkm_cb02h   (b_mkm_cb01h),
    .maux_cb02h  (b_maux_cb01h),
    .frsv_cb02h  (f_frsv_cb01h),
    .fhold_cb02h (f_fhold_cb01h),
    .bhold_cb02h (b_bhold_cb01h),
    .kmask_cb02h (kd_km_cb01h),
    .kep_cb02h   (kd_ep_cb01h),
    .credit_cb02h(a_credit_cb00h),
    .stall_cb02h (a_stall_cb00h),
    .cfet_cb03h  (c_cfet_cb03h), .cooe_cb03h(c_cooe_cb03h), .crdy_cb03h(c_crdy_cb03h),
    .ccx_cb03h   (c_ccx_cb03h), .wdr_cb03h(c_wdr_cb03h), .wdx_cb03h(c_wdx_cb03h),
    .tw_cb03h    (c_tw_cb03h), .mw_cb03h(c_mw_cb03h), .ev_cb02h(c_ev_cb02h),
    .wp_cb03h    (c_wp_cb03h), .armed_cb03h(c_armed_cb03h), .pend_cb03h(c_pend_cb03h),
    .cana_o_cb03h(a_cana_cb03h), .cancr_o_cb03h(a_cancr_cb03h),
    .cxa_o_cb03h (a_cxa_cb03h), .cxb_o_cb03h(a_cxb_cb03h), .cxcr_o_cb03h(a_cxcr_cb03h), .cfree_o_cb03h(a_cfree_cb03h), .cfcr_o_cb03h(a_cfcr_cb03h),
    .kq_o_cb02h(a_kq_cb02h),
    .ooe_v_o_cb03h     (syu_ooe_rel_valid),   .ooe_p_o_cb04h(syu_ooe_rel_payload),
    .fet_v_o_cb03h     (syu_fet_rel_valid),   .fet_p_o_cb04h(a_fetp_cb04h),
    .rau_v_o_cb03h     (syu_rau_ready_valid), .rau_p_o_cb04h(syu_rau_ready_payload),
    .cru_v_o_cb03h     (syu_cru_wait_valid),  .cru_p_o_cb04h(a_crup_cb04h),
    .kill_ack_o_cb03h  (kill_ack),
    .kill_ack_epoch_o_cb03h(kill_ack_epoch),
    .qsc_o_cb03h (qsc_cb03h)
`ifdef CCV_CHECK
    , .cqn_o_cb03h(chk_cqn_cb03h)
`endif
  );
  assign syu_fet_rel_payload = a_fetp_cb04h;
  assign syu_cru_wait_payload = a_crup_cb04h;

`ifdef CCV_CHECK
  // The declared cross-child loops' stale reads (ccv_syu.feedback.json),
  // each held by a check-only shadow here: no design flop.
`define CCV_CLK syu_core_clk
`define CCV_RST !co_rst_r01h_n
  // (1) u_front.killed_cb00h: D reads the slices' killed flops, which a kill
  // sets the cycle after it acts; in the cycle it acts front voids by the
  // mask itself (S17). So every context the kill takes (valid, and no op 1
  // for it that cycle) shows killed the cycle after.
  logic          chk_ka_cb02h, chk_ka_cb03h;
  logic [NW-1:0] chk_kt_cb02h, chk_cv_cb04h;
  always_ff @(posedge syu_core_clk) begin
    chk_ka_cb02h <= co_rst_r01h_n && kd_v_cb01h;
    chk_ka_cb03h <= co_rst_r01h_n && chk_ka_cb02h;
    chk_kt_cb02h <= kd_km_cb01h & ~(f_o2hit_cb01h & {NW{f_o2op_cb01h[1]}});
    chk_cv_cb04h <= c_valid_cb03h;
  end
  `CCV_ASSERT(syu_top_killed_lag, !chk_ka_cb03h || !(|(chk_kt_cb02h & chk_cv_cb04h & ~c_killed_cb03h)))
  // (2) u_front.cfree_cb00h: front's cru test reads ans's cfree a cycle
  // behind D's reservation, and subtracts its own (frsv); ans's cfree takes
  // the reservation a cycle late from the same flop. So the FIFO never
  // holds more than the 2 x CCV_CREDIT_DEPTH entries the credits and their
  // cancels allow (SI-29 (2), SA's (a)). Controls: FRONT_NOFRSV and
  // ANS_NOFRSV, each caught by the cru-room test (ends-cru-room).
  `CCV_ASSERT(syu_top_cru_room, chk_cqn_cb03h <= 4'(2 * ccv_params_pkg::CCV_CREDIT_DEPTH))
  // cfree's own bound (SA tab rev 94): cfree plus the credit ans landed last
  // cycle never exceeds the credits, which an uncounted reservation breaks.
  // No lower bound: a cancel's 0 and a count can be pushed against one
  // reservation, so cfree reaches -1 by design. Control: ANS_NOFRSV.
  `CCV_ASSERT(syu_top_cru_rsv, $signed(a_cfree_cb03h + $signed(FW'(a_cfcr_cb03h))) <= $signed(FW'(ccv_params_pkg::CCV_CREDIT_DEPTH)))
`undef CCV_CLK
`undef CCV_RST
`endif

`ifdef CCV_TRACE
  assign syu_ooe_rel_tid   = '0;
  assign syu_fet_rel_tid   = '0;
  assign syu_rau_ready_tid = '0;
  assign syu_cru_wait_tid  = '0;
`endif
endmodule
/* verilator lint_on UNUSEDSIGNAL */
