// syu_bar's bench top (test/syu/bartop_tb.cpp): syu_bar, its three units
// wired, its ports as the module's. The bench plays front and the kill
// from the model's bar trace (BarRec); the *_tb outputs show the units'
// state, the nets between them, and complete's three copies (S18: row's,
// cnt's and pipe's, which must agree every cycle).
module syu_bar_tb #(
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
  localparam int PW  = 6                                     // a count of 32 lanes
) (
  input  logic                 syu_core_clk,
  input  logic                 rst_n,
  // The kill (P4).
  input  logic                 kin_cb00h,       // front's kv: a kill landed; it acts next cycle
  input  logic [NW-1:0]        kinm_cb00h,      //   its mask (SYU's input, beside kv)
  input  logic [NW-1:0]        kmask_cb00h,     // front's kmask flop: the last kill's mask
  // front: D's read (S17 (1), P10), R, fx (X) and the ops.
  input  logic                 vb_cb00h,        // a report landed last cycle (the queue's next)
  input  logic                 qne_cb00h,       // the bar queue holds a report D may take
  input  logic [WW-1:0]        qhw_cb00h,       //   its head's warp
  input  logic                 bvl_cb00h,
  input  logic [WW-1:0]        bpw_cb00h,
  input  logic                 frv_cb00h,       // fr (R) holds a report
  input  logic [WW-1:0]        frw_cb00h,
  input  logic [SW-1:0]        frsl_cb00h,
  input  logic                 frc_cb00h,       //   its kind is one cnt counts
  input  logic                 fxa_cb00h,       // fx valid after the kill that lands this cycle
  input  logic [WW-1:0]        fxw_cb00h,
  input  logic [WW-1:0]        fxwr_cb00h,
  input  logic [SW-1:0]        fxsl_cb00h,
  input  logic [SW-1:0]        fxslr_cb00h,
  input  logic [IW-1:0]        fxid_cb00h,
  input  logic [IW-1:0]        fxidr_cb00h,
  input  logic [IW-1:0]        fxidc_cb00h,
  input  logic [NI-1:0]        fxio_cb00h,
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
  output logic [IW-1:0]        mid_o_cb01h,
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
  output logic                 busy_o_cb01h,    // ans's quiesced (S19)
  // DFT (TI-958): the macros' BIST, repair and scan pins, held 0 by the bench.
  input  logic                 bist_g1_en_cb00h,
  input  logic                 bist_g1_re_cb00h,
  input  logic [WW-1:0]        bist_g1_raddr_cb00h,
  input  logic                 bist_g1_we_cb00h,
  input  logic [WW-1:0]        bist_g1_waddr_cb00h,
  input  logic [8*LM-1:0]      bist_g1_wdata_cb00h,
  input  logic                 rep_bar_rf0_row_en_cb00h,
  input  logic [WW-1:0]        rep_bar_rf0_row_cb00h,
  input  logic                 rep_bar_rf1_row_en_cb00h,
  input  logic [WW-1:0]        rep_bar_rf1_row_cb00h,
  input  logic                 scan_en_cb00h,
  input  logic                 test_en_cb00h,
  // The nets between the units.
  output logic                 mv_tb, mar_tb, mex_tb, min_tb, mown_tb, msnz_tb,
  output logic [SW-1:0]        msl_tb,
  output logic [IW-1:0]        mid_tb,
  output logic [EW-1:0]        ment_tb,
  output logic [LM-1:0]        mln_tb,
  output logic [NI-1:0]        mcv_tb,
  output logic                 pv_tb,
  output logic [EW-1:0]        pe_tb,
  output logic [PW-1:0]        pn_tb,
  output logic                 mdf_tb, mclr_tb, mnxf_tb, mi1_tb,
  output logic [PW-1:0]        mrem_tb,
  output logic [NE-1:0]        parout_tb,
  output logic [NS-1:0]        sv_tb,
  output logic [NS*NW-1:0]     smk_tb,
  output logic                 dhv_tb, dhn0_tb, dtok_tb,
  output logic [SW-1:0]        dhsl_tb,
  output logic [IW-1:0]        dhid_tb,
  output logic [NW*NI-1:0]     rv_tb,
  output logic [NW*NI-1:0]     cov_tb,
  output logic [NW*LM-1:0]     live_tb,
  output logic [NW-1:0]        lnz_tb,
  output logic                 rdtv_tb, rdtc_tb,
  // cnt's state.
  output logic [NE*CW-1:0]     n_tb,
  output logic [NE*CW-1:0]     cnt_tb,
  output logic [NE-1:0]        par_tb,
  output logic [NS*NI-1:0]     chk_tb,
  output logic                 dtv_tb,
  output logic [SW-1:0]        dtsl_tb,
  output logic [IW-1:0]        dtid_tb,
  output logic                 c1v_tb,
  output logic [SW-1:0]        c1sl_tb,
  output logic [IW-1:0]        c1id_tb,
  output logic                 c1par_tb,
  output logic                 c1fst_tb,
  output logic                 c1fin_tb,
  output logic                 c2v_tb,
  // pipe's W.
  output logic                 wv_tb,
  output logic [WW-1:0]        wrow_tb,
  output logic                 warr_tb,
  output logic [8*LM-1:0]      wdat_tb,
  // complete's copies: [0] row's, [1] cnt's, [2] pipe's; dflt's likewise.
  output logic [2:0]           mcomp_tb,
  output logic [2:0]           dflt_tb
);
  syu_bar u (.*);
  assign {mv_tb, mar_tb, mex_tb, min_tb, mown_tb, msnz_tb} =
         {u.mv_cb01h, u.mar_cb01h, u.mex_cb01h, u.min_cb01h, u.mown_cb01h, u.msnz_cb01h};
  assign msl_tb  = u.msl_cb01h;
  assign mid_tb  = u.mid_cb01h;
  assign ment_tb = u.ment_cb01h;
  assign mln_tb  = u.mln_cb01h;
  assign mcv_tb  = u.mcv_cb01h;
  assign pv_tb   = u.pv_cb01h;
  assign pe_tb   = u.pe_cb01h;
  assign pn_tb   = PW'(u.pnl_cb01h) + PW'(u.pnh_cb01h);
  assign {mdf_tb, mclr_tb, mnxf_tb, mi1_tb} = {u.mdf_cb01h, u.mclr_cb01h, u.mnxf_cb01h, u.mi1_cb01h};
  assign mrem_tb = u.mrem_cb01h;
  assign parout_tb = u.par_cb01h;
  assign sv_tb   = u.sv_cb01h;
  assign smk_tb  = u.smk_cb01h;
  assign {dhv_tb, dhn0_tb, dtok_tb} = {u.dhv_cb01h, u.dhn0_cb01h, u.dtok_cb01h};
  assign dhsl_tb = u.dhsl_cb01h;
  assign dhid_tb = u.dhid_cb01h;
  assign rv_tb   = u.rv_cb01h;
  assign cov_tb  = u.u_row.cov_q_cb01h;
  assign live_tb = u.live_cb01h;
  assign lnz_tb  = u.lnz_cb01h;
  assign rdtv_tb = u.u_row.dtv_o_cb01h;
  assign rdtc_tb = u.dtc_cb01h;
  assign n_tb     = u.u_cnt.n_q_cb01h;
  assign cnt_tb   = u.u_cnt.cnt_q_cb01h;
  assign par_tb   = u.u_cnt.par_q_cb01h;
  assign chk_tb   = u.u_cnt.chk_q_cb01h;
  assign dtv_tb   = u.u_cnt.dtv_q_cb01h;
  assign dtsl_tb  = u.u_cnt.dtsl_q_cb01h;
  assign dtid_tb  = u.u_cnt.dtid_q_cb01h;
  assign c1v_tb   = u.u_cnt.c1v_q_cb01h;
  assign c1sl_tb  = u.u_cnt.c1sl_q_cb01h;
  assign c1id_tb  = u.u_cnt.c1id_q_cb01h;
  assign c1par_tb = u.u_cnt.c1par_q_cb01h;
  assign c1fst_tb = u.u_cnt.c1fst_q_cb01h;
  assign c1fin_tb = u.u_cnt.c1fin_q_cb01h;
  assign c2v_tb   = u.u_cnt.c2v_q_cb01h;
  assign wv_tb   = u.u_pipe.wv_q_cb01h;
  assign wrow_tb = u.u_pipe.wrow_q_cb01h;
  assign warr_tb = u.u_pipe.warr_q_cb01h;
  assign wdat_tb = u.u_pipe.wdat_q_cb01h;
  assign mcomp_tb = {u.u_pipe.mcomp_cb01h, u.u_cnt.mcomp_cb01h, u.u_row.mcomp_cb01h};
  assign dflt_tb  = {u.u_pipe.dflt_cb01h, u.u_cnt.dflt_cb01h, u.u_row.dflt_cb01h};
endmodule
