// syu_bar_pipe's bench top (test/syu/pipe_tb.cpp): syu_bar_pipe alone, its
// ports as the module's, so check-cg replays the bench's VCD at scope u.
// The bench plays front's, cnt's and row's flops from the model's bar
// trace (BarRec v9); the *_tb outputs show pipe's state for the bench.
module syu_bar_pipe_tb #(
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,       // 5
  localparam int SW = ccv_prov_pkg::CCV_P_W_CTA_SLOT,      // 3
  localparam int NS = 1 << SW,                             // 8 CTA slots
  localparam int IW = ccv_params_pkg::CCV_W_BAR_ID,        // 4
  localparam int NI = 1 << IW,                             // 16 barrier ids
  localparam int EW = ccv_params_pkg::CCV_W_BAR_ENTRY,     // 6
  localparam int NE = ccv_params_pkg::CCV_BARRIER_ENTRIES, // 64
  localparam int LM = ccv_params_pkg::CCV_W_LANE_MASK,     // 32
  localparam int CW = ccv_params_pkg::CCV_W_BAR_INIT_COUNT, // 10: an init's count (aux's low bits)
  localparam int SA = NI / 2,                              // 8 ids an array
  localparam int RW = SA * LM,                             // 256: a row
  localparam int PW = 6,                                   // a count of 32 lanes
  localparam int NG = LM / 4,                              // 8 groups of 4 lanes
  localparam int GW = 5                                    // a group's count above it (0-28)
) (
  input  logic                 syu_core_clk,
  input  logic                 rst_n,
  // front: D's read (S17 (1), P10) and X's lead.
  input  logic                 vb_cb00h,          // a report landed last cycle (the queue's next)
  input  logic                 qne_cb00h,         // the bar queue holds a report D may take
  input  logic [WW-1:0]        qhw_cb00h,         //   its head's warp
  input  logic                 bvl_cb00h,
  input  logic [WW-1:0]        bpw_cb00h,
  input  logic                 frv_cb00h,         // fr (R) holds a report
  input  logic [WW-1:0]        frw_cb00h,
  input  logic [SW-1:0]        frsl_cb00h,
  // front's fx (X); pipe applies the kill that acts this cycle (kfx).
  input  logic                 fxv_cb00h,
  input  logic [WW-1:0]        fxw_cb00h,
  input  logic [SW-1:0]        fxsl_cb00h,
  input  logic [IW-1:0]        fxid_cb00h,
  input  logic [2:0]           fxkd_cb00h,
  input  logic [LM-1:0]        fxis_cb00h,
  input  logic [LM-1:0]        fxgu_cb00h,
  input  logic [LM-1:0]        fxax_cb00h,
  input  logic [15:0]          fxc_cb00h,
  input  logic                 fxhd_cb00h,
  input  logic [EW-1:0]        fxent_cb00h,       // base[slot] + id
  input  logic [NE-1:0]        fxoh_cb00h,        //   one-hot
  // The kill: the one that acts next cycle, and the last one's mask.
  input  logic                 kin_cb00h,
  input  logic [NW-1:0]        kinm_cb00h,
  input  logic [NW-1:0]        kmask_cb00h,
  // cnt's flops.
  input  logic                 xhold_cb00h,       // M keeps its report next cycle (another phase, an init's second)
  input  logic                 mcwa_cb00h,        // M holds a count-rule arrive phase (P10: X holds behind it)
  input  logic                 mdf_cb00h,         // M's entry is under the default rule (n = 0)
  input  logic                 mclr_cb00h,        // M completes a count-rule phase or an init
  input  logic                 mfl_cb00h,         //   and flips its entry's parity (P13)
  input  logic                 xhra_cb00h,        // xhold's read-address copy
  input  logic [PW-1:0]        mrem_cb00h,        //   a phase's remainder after it (the final's: lanes left over)
  input  logic [NE-1:0]        par_cb00h,         // each entry's parity
  input  logic [NS*NW-1:0]     smk_cb00h,         // the slot copy's contexts
  // row's flops.
  input  logic [NW*NI-1:0]     rv_cb00h,          // row-valid, [NI*v + id]
  input  logic [NW*LM-1:0]     live_cb00h,        // live lanes, [LM*v + lane]
  input  logic                 cpo_cb00h,         // cov_pre for M's arrive
  input  logic                 rvo_cb00h,         // rv_other
  // To row and cnt: M, with the kill that acts this cycle applied.
  output logic                 mv_o_cb01h,
  output logic                 mar_o_cb01h,       //   an arrive
  output logic                 mex_o_cb01h,       //   an exit
  output logic                 min_o_cb01h,       //   an init
  output logic [WW-1:0]        mw_o_cb01h,
  output logic [WW-1:0]        mwf_o_cb01h,
  output logic [SW-1:0]        msl_o_cb01h,
  output logic [IW-1:0]        mid_o_cb01h,
  output logic [IW-1:0]        mic_o_cb01h,
  output logic [EW-1:0]        ment_o_cb01h,
  output logic                 mown_o_cb01h,      // the arrive's segment covers its context's live lanes
  output logic                 msnz_o_cb01h,      //   and is not 0
  output logic [LM-1:0]        mln_o_cb01h,       // the report's lanes (issue & guard)
  output logic [NI-1:0]        mcv_o_cb01h,       // the exit's covered bits
  // To cnt: the pending count (P9): last cycle's default arrive's new lanes.
  output logic                 pv_o_cb01h,
  output logic [EW-1:0]        pe_o_cb01h,
  output logic [PW-2:0]        pnl_o_cb01h,
  output logic [PW-2:0]        pnh_o_cb01h,
  // To the slices and ans: M as the cycle starts (each applies the kill).
  output logic [NW-1:0]        mhit_o_cb01h,      // a record that changes the context
  output logic                 mkw_o_cb01h,       //   its kind, one-hot: wait
  output logic                 mkp_o_cb01h,       //     wait.phase
  output logic                 mkn_o_cb01h,       //     nanowait
  output logic                 mkm_o_cb01h,       //     mwait
  output logic                 mka_o_cb01h,       //     arm
  output logic                 mheld_o_cb01h,
  output logic                 mpar_o_cb01h,      //   the entry's parity as X read it (P2)
  output logic                 maxz_o_cb01h,      //   aux is not 0
  output logic [LM-1:0]        missue_o_cb01h,
  output logic [LM-1:0]        mguard_o_cb01h,
  output logic [LM-1:0]        mmet_o_cb01h,      //   the wait's lanes met at X
  output logic [LM-1:0]        maux_o_cb01h,      //   aux (wait.phase's expected phases; ans's count)
  output logic [NW-1:0]        mt_o_cb01h,        // a timed record (nanowait, mwait): its context
  output logic                 bhold_o_cb01h,     // M holds a context of the kill's mask
  // To front: M's look-ahead (P7).
  output logic                 mla_o_cb01h,       // M holds an exit or an n = 0 init
  output logic [SW-1:0]        mlsl_o_cb01h,      //   its slot
  // DFT (TI-958): the macros' BIST, repair and scan pins, held 0 by the bench.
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
  input  logic                 test_en_cb00h,
  // The bench's view of pipe's state.
  output logic                 wv_tb,             // W, as the cycle starts: the write M made last cycle
  output logic [WW-1:0]        wrow_tb,
  output logic                 warr_tb,
  output logic [RW-1:0]        wdat_tb,
  output logic [7:0]           cov_tb             // coverage: see pipe_tb.cpp
);
  syu_bar_pipe u (.*);
  assign wv_tb   = u.wv_q_cb01h;
  assign wrow_tb = u.wrow_q_cb01h;
  assign warr_tb = u.warr_q_cb01h;
  assign wdat_tb = u.wdat_q_cb01h;
  // W2's write differs from the word the read returned (so taking it matters).
  logic [1:0] w2new_tb;
  assign w2new_tb = {u.w2dat_q_cb01h != u.rd_cb01h[u.RW +: u.RW], u.w2dat_q_cb01h != u.rd_cb01h[0 +: u.RW]};
  // [0] R takes W2's write into X's data, and it is new, [1] W's, [2] X reads M's write,
  // [3] X reads W's, [4] R holds (D re-reads fr's row), [5] X holds behind
  // M's count-rule write (P10), [6] the count rule's final writes its rank
  // select, [7] the pending count is dropped by a default completion.
  assign cov_tb  = {u.mva_q_cb01h && u.mar_q_cb01h && u.mdf_cb00h && u.dflt_cb01h,
                    u.we_cb01h && u.mph_cb00h && (|u.rs_cb01h),
                    u.fxa_cb01h && u.xmcw_cb01h && !u.xhold_cb00h,
                    u.rh_cb01h,
                    u.fxa_cb01h && (|u.fwq_q_cb01h) && (u.fxkd_cb00h == 3'd0 || u.fxkd_cb00h == 3'd1 || u.fxkd_cb00h == 3'd3),
                    u.fxa_cb01h && (|u.fmq_q_cb01h),
                    u.fra_cb01h && !u.xh_cb01h && (|u.fwr_cb01h),
                    u.fra_cb01h && !u.xh_cb01h && (|(u.fw2r_cb01h & ~u.fwr_cb01h & w2new_tb))};
endmodule
