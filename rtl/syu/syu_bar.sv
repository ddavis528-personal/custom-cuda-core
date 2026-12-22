//===-- syu_bar.sv - SYU: bar's X, M and C (S18), its three units wired ---===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 126): S18 (syu_bar's split into row, cnt and
//       pipe), S17 (front beside it).
// Model: sim/syu/syu_core.cpp: stageX(), stageM(), stageC() and the bar
//       trace (barStart(), barEnd()).
//
// Wiring only (docs/rtl-coding-style.md: no logic in a parent between its
// children). Each unit's flops and depth are its own (test/syu/cg-units.json;
// rtl/syu/<unit>.ngd.json); this parent adds none.
//
// - syu_bar_pipe: D's read of the rows (R), X's datapath, the M register,
//   the M/W forward and W, the pending count; M's outputs to ans, ctx and
//   front.
// - syu_bar_cnt: the barrier entries, the count rule and init, the check
//   set and its drain, C1 and C2, the slot copy; xhold and mcwa to front.
// - syu_bar_row: row-valid, covered and live per context and id.
//
// front's fx comes in after the kill that lands this cycle (fxa: front's
// fxa_o, the model's X after the kill); pipe still applies the kill to fx
// and fr itself (kfx, kfr), which agrees. The kill: kin is front's kv (the
// kill landing; it acts next cycle), kinm SYU's mask input that cycle (it
// lands a cycle behind kill_valid, beside kv), kmask front's kmask flop.
//
// Each register that leaves syu_bar and also feeds a sibling has two copies,
// one for each (NGD-7): pipe's M warp (mw to row and cnt, mwf out) and
// cnt's xhold (xhs to row and pipe, xhold out). Row reads fx's warp, slot
// and id from its own copies (front's fxwr_o, fxslr_o, fxidr_o) and selects
// X's column by the id one-hot (fxio_o, decoded as it moves): shared with
// cnt's and pipe's in the flattened unit, their fanout took row's cov_pre
// and rv_other over the stage. Every sibling-facing output is declared at required 3 in its
// unit's budgets, the arrival its receiver assumes.
//
// Stage tags (CCV-L23): every input is cb00h, every unit's output cb01h.
//===----------------------------------------------------------------------===//
module syu_bar #(
  localparam int NW  = ccv_params_pkg::CCV_WARP_CONTEXTS,    // 32
  localparam int WW  = ccv_params_pkg::CCV_W_WARP_ID,        // 5
  localparam int SW  = ccv_prov_pkg::CCV_P_W_CTA_SLOT,       // 3
  localparam int NS  = 1 << SW,                              // 8 CTA slots
  localparam int IW  = ccv_params_pkg::CCV_W_BAR_ID,         // 4
  localparam int NI  = 1 << IW,                              // 16 barrier ids
  localparam int EW  = ccv_params_pkg::CCV_W_BAR_ENTRY,      // 6
  localparam int NE  = ccv_params_pkg::CCV_BARRIER_ENTRIES,  // 64
  localparam int BCW = ccv_params_pkg::CCV_L_W_BAR_COUNT,    // 5
  localparam int LM  = ccv_params_pkg::CCV_W_LANE_MASK,      // 32
  localparam int LIW = ccv_params_pkg::CCV_W_LANE_IDX,       // 5
  localparam int CW  = ccv_params_pkg::CCV_W_BAR_INIT_COUNT, // 10: an init's count (aux's low bits)
  localparam int PW  = 6,                                    // a count of 32 lanes
  localparam int RW  = (NI / 2) * LM                         // 256: a macro's row (pipe's)
) (
  input  logic                 syu_core_clk,
  input  logic                 rst_n,
  // The kill (P4).
  input  logic                 kin_cb00h,       // front's kv: a kill landed; it acts next cycle
  input  logic [NW-1:0]        kinm_cb00h,      //   its mask (SYU's input, beside kv)
  input  logic [NW-1:0]        kmask_cb00h,     // front's kmask flop: the last kill's mask
  // front: D's read (S17 (1), P10), R, fx (X) and the ops.
  input  logic                 vb_cb00h,        // front's vb: a report lands this cycle
  input  logic                 qne_cb00h,       // front's queue holds a report (landed before this cycle)
  input  logic [WW-1:0]        qhw_cb00h,       //   its head's warp
  input  logic                 bvl_cb00h,       // SYU's bar valid port: a report lands next cycle
  input  logic [WW-1:0]        bpw_cb00h,       // SYU's bar payload's warp, as it lands (D's read, S17 (1))
  input  logic                 frv_cb00h,       // fr (R) holds a report
  input  logic [WW-1:0]        frw_cb00h,
  input  logic [SW-1:0]        frsl_cb00h,
  input  logic                 frc_cb00h,       //   its kind is one cnt counts
  input  logic                 fxa_cb00h,       // fx valid after the kill that lands this cycle
  input  logic [WW-1:0]        fxw_cb00h,
  input  logic [WW-1:0]        fxwr_cb00h,      //   row's copy
  input  logic [SW-1:0]        fxsl_cb00h,
  input  logic [SW-1:0]        fxslr_cb00h,     //   row's copy
  input  logic [IW-1:0]        fxid_cb00h,
  input  logic [IW-1:0]        fxidr_cb00h,     //   row's copy
  input  logic [IW-1:0]        fxidc_cb00h,     //   cnt's copy
  input  logic [NI-1:0]        fxio_cb00h,      //   one-hot (front's fxio_o): row's
  input  logic [2:0]           fxkd_cb00h,
  input  logic [LM-1:0]        fxis_cb00h,
  input  logic [LM-1:0]        fxgu_cb00h,
  input  logic [LM-1:0]        fxax_cb00h,
  input  logic [5:0]           fxp_cb00h,       // pop(issue & guard)
  input  logic [15:0]          fxc_cb00h,       // its four 8-lane counts
  input  logic                 fxhd_cb00h,
  input  logic [EW-1:0]        fxent_cb00h,     // base[slot] + id
  input  logic [NE-1:0]        fxoh_cb00h,      //   one-hot
  input  logic [NW-1:0]        o1hit_cb00h,     // O1's contexts
  input  logic [1:0]           o1k_cb00h,       // O1 holds an op 0 [0] or an op 1 [1]
  input  logic [SW-1:0]        o1sl_cb00h,
  input  logic [EW-1:0]        o1bs_cb00h,
  input  logic [BCW-1:0]       o1ct_cb00h,
  input  logic                 o2v_cb00h,
  input  logic [3:0]           o2op_cb00h,      // one-hot: [0] free [1] alloc [2] demote [3] restore
  input  logic [NW-1:0]        o2hit_cb00h,
  input  logic [SW-1:0]        o2sl_cb00h,
  input  logic [WW-1:0]        o2w_cb00h,
  input  logic [NW-1:0]        o2mk_cb00h,
  input  logic [EW-1:0]        o2bs_cb00h,
  input  logic [BCW-1:0]       o2ct_cb00h,
  input  logic [LIW-1:0]       o2ll_cb00h,
  // To front.
  output logic [NS-1:0]        chk_o_cb01h,     // a slot's check bits: any set (cnt's)
  output logic                 xhold_o_cb01h,   // M is busy next cycle: fx, fr and O1 hold (cnt's)
  output logic                 mcwa_o_cb01h,    // M holds a count-rule arrive phase (cnt's; P10)
  output logic [WW-1:0]        mw_o_cb01h,      // M's warp (pipe's)
  output logic                 mla_o_cb01h,     // M holds an exit or an n = 0 init (pipe's; P7)
  output logic [SW-1:0]        mlsl_o_cb01h,    //   its slot
  // To ans and the slices: M (pipe's).
  output logic [NW-1:0]        mhit_o_cb01h,    // a record that changes the context
  output logic                 mkw_o_cb01h,     // its kind, one-hot: wait
  output logic                 mkp_o_cb01h,     //   wait.phase
  output logic                 mkn_o_cb01h,     //   nanowait
  output logic                 mkm_o_cb01h,     //   mwait
  output logic                 mka_o_cb01h,     //   arm
  output logic [IW-1:0]        mid_o_cb01h,     // its id (pipe's slices' copy, mic_o; S19)
  output logic                 mheld_o_cb01h,
  output logic                 mpar_o_cb01h,    // the entry's parity as X read it (P2)
  output logic                 maxz_o_cb01h,    // aux is not 0
  output logic [LM-1:0]        missue_o_cb01h,
  output logic [LM-1:0]        mguard_o_cb01h,
  output logic [LM-1:0]        mmet_o_cb01h,    // the wait's lanes met at X
  output logic [LM-1:0]        maux_o_cb01h,
  output logic [NW-1:0]        mt_o_cb01h,      // a timed record (nanowait, mwait): its context
  output logic                 bhold_o_cb01h,   // M holds a context of the kill's mask
  // To the slices: the completions (cnt's C1 and C2).
  output logic [NW-1:0]        c1hit_o_cb01h,
  output logic [NW-1:0]        c2hit_o_cb01h,
  output logic [IW-1:0]        c2id_o_cb01h,
  output logic                 c2par_o_cb01h,   // the parity after the flip
  output logic                 c2first_o_cb01h,
  output logic                 c2final_o_cb01h,
  // To ans: busy, the clock gate's quiesced (cnt's flop; S19).
  output logic                 busy_o_cb01h,
  // DFT (params/bist.json; TI-958, SA-31 (2)): pipe's two macros'
  // broadcast BIST group 1, each macro's spare row, scan, and its array
  // gate's scan override. Ported up unchanged to ccv_syu, whose wrapper ties
  // them off until BIST insertion. Each is ccv_syu's port of bist.json's
  // name, with its stage here (CCV-L23: a sequential child's ports say
  // their stage).
  input  logic                 bist_g1_en_cb00h,
  input  logic                 bist_g1_re_cb00h,
  input  logic [WW-1:0]        bist_g1_raddr_cb00h,
  input  logic                 bist_g1_we_cb00h,
  input  logic [WW-1:0]        bist_g1_waddr_cb00h,
  input  logic [RW-1:0]        bist_g1_wdata_cb00h,
  input  logic                 rep_bar_rf0_row_en_cb00h,
  input  logic [WW-1:0]        rep_bar_rf0_row_cb00h,
  input  logic                 rep_bar_rf1_row_en_cb00h,
  input  logic [WW-1:0]        rep_bar_rf1_row_cb00h,
  input  logic                 scan_en_cb00h,
  input  logic                 test_en_cb00h
);
  // pipe's M register, to row and cnt.
  logic             mv_cb01h, mar_cb01h, mex_cb01h, min_cb01h, mown_cb01h, msnz_cb01h;
  logic [SW-1:0]    msl_cb01h;
  logic [IW-1:0]    mid_cb01h;
  logic [EW-1:0]    ment_cb01h;
  logic [LM-1:0]    mln_cb01h;
  logic [NI-1:0]    mcv_cb01h;
  logic [WW-1:0]    mw_cb01h;
  logic             pv_cb01h;
  logic [EW-1:0]    pe_cb01h;
  logic [PW-2:0]    pnl_cb01h, pnh_cb01h;
  // cnt's, to row and pipe.
  logic             mdf_cb01h, mclr_cb01h, mfl_cb01h, mnxf_cb01h, mi1_cb01h, xhs_cb01h, xhr_cb01h;
  logic [PW-1:0]    mrem_cb01h;
  logic [NE-1:0]    par_cb01h;
  logic [NS-1:0]    sv_cb01h;
  logic [NS*NW-1:0] smk_cb01h;
  logic             dhv_cb01h, dhn0_cb01h, dtok_cb01h;
  logic [SW-1:0]    dhsl_cb01h;
  logic [IW-1:0]    dhid_cb01h;
  // row's, to cnt and pipe.
  logic [NW*NI-1:0] rv_cb01h;
  logic [NW*LM-1:0] live_cb01h;
  logic [NW-1:0]    lnz_cb01h;
  logic             cpo_cb01h, rvo_cb01h, dtc_cb01h;
  logic             mcwap_cb01h;   // cnt's mcwa, pipe's copy

  syu_bar_pipe u_pipe (
    .syu_core_clk, .rst_n,
    .vb_cb00h, .qne_cb00h, .qhw_cb00h, .bvl_cb00h, .bpw_cb00h, .frv_cb00h, .frw_cb00h, .frsl_cb00h,
    .fxv_cb00h(fxa_cb00h), .fxw_cb00h, .fxsl_cb00h, .fxid_cb00h, .fxkd_cb00h,
    .fxis_cb00h, .fxgu_cb00h, .fxax_cb00h, .fxc_cb00h, .fxhd_cb00h, .fxent_cb00h, .fxoh_cb00h,
    .kin_cb00h, .kinm_cb00h, .kmask_cb00h,
    .xhold_cb00h(xhs_cb01h), .xhra_cb00h(xhr_cb01h), .mcwa_cb00h(mcwap_cb01h), .mdf_cb00h(mdf_cb01h),
    .mclr_cb00h(mclr_cb01h), .mfl_cb00h(mfl_cb01h), .mrem_cb00h(mrem_cb01h), .par_cb00h(par_cb01h), .smk_cb00h(smk_cb01h),
    .rv_cb00h(rv_cb01h), .live_cb00h(live_cb01h), .cpo_cb00h(cpo_cb01h), .rvo_cb00h(rvo_cb01h),
    .mv_o_cb01h(mv_cb01h), .mar_o_cb01h(mar_cb01h), .mex_o_cb01h(mex_cb01h), .min_o_cb01h(min_cb01h),
    .mw_o_cb01h(mw_cb01h), .msl_o_cb01h(msl_cb01h), .mid_o_cb01h(mid_cb01h), .mic_o_cb01h(mid_o_cb01h), .ment_o_cb01h(ment_cb01h),
    .mown_o_cb01h(mown_cb01h), .msnz_o_cb01h(msnz_cb01h), .mln_o_cb01h(mln_cb01h), .mcv_o_cb01h(mcv_cb01h),
    .pv_o_cb01h(pv_cb01h), .pe_o_cb01h(pe_cb01h), .pnl_o_cb01h(pnl_cb01h), .pnh_o_cb01h(pnh_cb01h),
    .mwf_o_cb01h(mw_o_cb01h), .mhit_o_cb01h, .mkw_o_cb01h, .mkp_o_cb01h, .mkn_o_cb01h, .mkm_o_cb01h, .mka_o_cb01h,
    .mheld_o_cb01h, .mpar_o_cb01h, .maxz_o_cb01h, .missue_o_cb01h, .mguard_o_cb01h,
    .mmet_o_cb01h, .maux_o_cb01h, .mt_o_cb01h, .bhold_o_cb01h, .mla_o_cb01h, .mlsl_o_cb01h,
    .bist_g1_en_cb00h, .bist_g1_re_cb00h, .bist_g1_raddr_cb00h, .bist_g1_we_cb00h, .bist_g1_waddr_cb00h, .bist_g1_wdata_cb00h,
    .rep_bar_rf0_row_en_cb00h, .rep_bar_rf0_row_cb00h, .rep_bar_rf1_row_en_cb00h, .rep_bar_rf1_row_cb00h, .scan_en_cb00h, .test_en_cb00h);

  syu_bar_cnt u_cnt (
    .syu_core_clk, .rst_n,
    .kin_cb00h, .kinm_cb00h, .frv_cb00h, .frc_cb00h,
    .fxv_cb00h(fxa_cb00h), .fxw_cb00h, .fxsl_cb00h, .fxid_cb00h(fxidc_cb00h), .fxkd_cb00h, .fxis_cb00h, .fxgu_cb00h,
    .fxax_cb00h(fxax_cb00h[CW-1:0]), .fxent_cb00h, .fxp_cb00h, .fxoh_cb00h,
    .o1k_cb00h, .o1sl_cb00h, .o1bs_cb00h, .o1ct_cb00h,
    .o2v_cb00h, .o2op_cb00h, .o2sl_cb00h, .o2mk_cb00h, .o2bs_cb00h, .o2ct_cb00h,
    .mv_cb00h(mv_cb01h), .mar_cb00h(mar_cb01h), .mex_cb00h(mex_cb01h), .min_cb00h(min_cb01h),
    .mw_cb00h(mw_cb01h), .msl_cb00h(msl_cb01h), .mid_cb00h(mid_cb01h), .ment_cb00h(ment_cb01h),
    .pv_cb00h(pv_cb01h), .pe_cb00h(pe_cb01h), .pnl_cb00h(pnl_cb01h), .pnh_cb00h(pnh_cb01h),
    .mown_cb00h(mown_cb01h), .msnz_cb00h(msnz_cb01h), .mln_cb00h(mln_cb01h),
    .cpo_cb00h(cpo_cb01h), .rvo_cb00h(rvo_cb01h), .rv_cb00h(rv_cb01h), .live_cb00h(live_cb01h),
    .lnz_cb00h(lnz_cb01h), .dtc_cb00h(dtc_cb01h),
    .mdf_o_cb01h(mdf_cb01h), .mclr_o_cb01h(mclr_cb01h), .mfl_o_cb01h(mfl_cb01h), .mnxf_o_cb01h(mnxf_cb01h), .mi1_o_cb01h(mi1_cb01h),
    .mrem_o_cb01h(mrem_cb01h), .par_o_cb01h(par_cb01h), .sv_o_cb01h(sv_cb01h), .smk_o_cb01h(smk_cb01h),
    .dhv_o_cb01h(dhv_cb01h), .dhsl_o_cb01h(dhsl_cb01h), .dhid_o_cb01h(dhid_cb01h), .dhn0_o_cb01h(dhn0_cb01h),
    .dtok_o_cb01h(dtok_cb01h), .xhs_o_cb01h(xhs_cb01h), .xhr_o_cb01h(xhr_cb01h), .chk_o_cb01h, .xhold_o_cb01h, .mcwa_o_cb01h, .mcwap_o_cb01h(mcwap_cb01h),
    .c1hit_o_cb01h, .c2hit_o_cb01h, .c2id_o_cb01h, .c2par_o_cb01h, .c2first_o_cb01h, .c2final_o_cb01h,
    .busy_o_cb01h);

  /* verilator lint_off PINCONNECTEMPTY */
  syu_bar_row u_row (
    .syu_core_clk, .rst_n,
    .fxv_cb00h(fxa_cb00h), .fxw_cb00h(fxwr_cb00h), .fxsl_cb00h(fxslr_cb00h), .fxid_cb00h(fxidr_cb00h),
    .fxio_cb00h, .fxkd_cb00h,
    .fxax_cb00h(fxax_cb00h[CW-1:0]), .fxis_cb00h, .fxgu_cb00h,
    .o1hit_cb00h, .o1k_cb00h, .o2v_cb00h, .o2op_cb00h, .o2hit_cb00h, .o2w_cb00h, .o2ll_cb00h,
    .mv_cb00h(mv_cb01h), .mar_cb00h(mar_cb01h), .mex_cb00h(mex_cb01h), .mw_cb00h(mw_cb01h),
    .msl_cb00h(msl_cb01h), .mid_cb00h(mid_cb01h), .mnxf_cb00h(mnxf_cb01h), .mi1_cb00h(mi1_cb01h),
`ifdef CCV_MUT_BAR_OWNSWAP   // the mutant: row's own-coverage bit from pipe's segment-not-0
    .msnzi_cb00h(msnz_cb01h), .mowni_cb00h(msnz_cb01h), .mln_cb00h(mln_cb01h), .mcv_cb00h(mcv_cb01h),
`else
    .msnzi_cb00h(msnz_cb01h), .mowni_cb00h(mown_cb01h), .mln_cb00h(mln_cb01h), .mcv_cb00h(mcv_cb01h),
`endif
    .mdf_cb00h(mdf_cb01h), .mclr_cb00h(mclr_cb01h), .xhold_cb00h(xhs_cb01h), .mrem_cb00h(mrem_cb01h),
    .sv_cb00h(sv_cb01h), .smk_cb00h(smk_cb01h),
    .dhv_cb00h(dhv_cb01h), .dhsl_cb00h(dhsl_cb01h), .dhid_cb00h(dhid_cb01h), .dhn0_cb00h(dhn0_cb01h),
    .dtok_cb00h(dtok_cb01h),
    .rv_o_cb01h(rv_cb01h), .live_o_cb01h(live_cb01h), .lnz_o_cb01h(lnz_cb01h),
    .cpo_o_cb01h(cpo_cb01h), .rvo_o_cb01h(rvo_cb01h), .dtv_o_cb01h(), .dtc_o_cb01h(dtc_cb01h));
  /* verilator lint_on PINCONNECTEMPTY */
endmodule
