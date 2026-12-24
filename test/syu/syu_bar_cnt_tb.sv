// syu_bar_cnt's bench top (test/syu/cnt_tb.cpp): syu_bar_cnt alone, its
// ports as the module's, so check-cg replays the bench's VCD at scope u.
// The bench plays front's, pipe's and row's flops from the model's bar
// trace (BarRec); the *_tb outputs show cnt's state for the bench.
module syu_bar_cnt_tb #(
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,       // 5
  localparam int SW = ccv_prov_pkg::CCV_P_W_CTA_SLOT,      // 3
  localparam int NS = 1 << SW,                             // 8 CTA slots
  localparam int IW = ccv_params_pkg::CCV_W_BAR_ID,        // 4
  localparam int NI = 1 << IW,                             // 16 barrier ids
  localparam int EW = ccv_params_pkg::CCV_W_BAR_ENTRY,     // 6
  localparam int NE = ccv_params_pkg::CCV_BARRIER_ENTRIES, // 64
  localparam int BCW = ccv_params_pkg::CCV_L_W_BAR_COUNT,  // 5
  localparam int LM = ccv_params_pkg::CCV_W_LANE_MASK,     // 32
  localparam int CW = 10,                                  // a count (S3 kind 7)
  localparam int PW = 6                                    // a popcount of 32 lanes
) (
  input  logic                 syu_core_clk,
  input  logic                 rst_n,
  // The kill's input: it acts next cycle (front's boundary flop, P4).
  input  logic                 kin_cb00h,
  input  logic [NW-1:0]        kinm_cb00h,
  // front: the D lead (a report lands, or is queued), fx, O1's op and O2's.
  input  logic                 frv_cb00h,
  input  logic                 frc_cb00h,
  input  logic                 fxv_cb00h,
  input  logic [WW-1:0]        fxw_cb00h,
  input  logic [SW-1:0]        fxsl_cb00h,
  input  logic [IW-1:0]        fxid_cb00h,
  input  logic [2:0]           fxkd_cb00h,
  input  logic [LM-1:0]        fxis_cb00h,
  input  logic [LM-1:0]        fxgu_cb00h,
  input  logic [CW-1:0]        fxax_cb00h,      // an init's n (aux's low bits)
  input  logic [EW-1:0]        fxent_cb00h,     // base[slot] + id
  input  logic [PW-1:0]        fxp_cb00h,       // popcount(issue & guard)
  input  logic [NE-1:0]        fxoh_cb00h,      // the entry, one-hot (front's)
  input  logic [1:0]           o1k_cb00h,       // O1 holds an op 0 [0] or an op 1 [1]
  input  logic [SW-1:0]        o1sl_cb00h,
  input  logic [EW-1:0]        o1bs_cb00h,
  input  logic [BCW-1:0]       o1ct_cb00h,
  input  logic                 o2v_cb00h,
  input  logic [3:0]           o2op_cb00h,      // one-hot: [0] free [1] alloc [2] demote [3] restore
  input  logic [SW-1:0]        o2sl_cb00h,
  input  logic [NW-1:0]        o2mk_cb00h,
  input  logic [EW-1:0]        o2bs_cb00h,
  input  logic [BCW-1:0]       o2ct_cb00h,
  // pipe's M register (after the kill).
  input  logic                 mv_cb00h,
  input  logic                 mar_cb00h,       // an arrive
  input  logic                 mex_cb00h,       // an exit
  input  logic                 min_cb00h,       // an init
  input  logic [WW-1:0]        mw_cb00h,
  input  logic [SW-1:0]        msl_cb00h,
  input  logic [IW-1:0]        mid_cb00h,
  input  logic [EW-1:0]        ment_cb00h,
  input  logic                 pv_cb00h,        // pipe's pending count (P9)
  input  logic [EW-1:0]        pe_cb00h,
  input  logic [PW-2:0]        pnl_cb00h,
  input  logic [PW-2:0]        pnh_cb00h,
  input  logic                 mown_cb00h,      // the arrive's segment covers its context's live lanes
  input  logic                 msnz_cb00h,      //   and is not 0
  input  logic [LM-1:0]        mln_cb00h,       // an exit's lanes
  // row's flops.
  input  logic                 cpo_cb00h,       // cov_pre for M's arrive
  input  logic                 rvo_cb00h,       // rv_other
  input  logic [NW*NI-1:0]     rv_cb00h,        // row-valid, [NI*v + id]
  input  logic [NW*LM-1:0]     live_cb00h,      // live lanes, [LM*v + lane]
  input  logic [NW-1:0]        lnz_cb00h,
  input  logic                 dtc_cb00h,       // the drain's test completes
  // To row (and pipe): M's rule, the slot copy, the drain.
  output logic                 mdf_o_cb01h,     // M's entry is under the default rule (n = 0)
  output logic                 mclr_o_cb01h,    // M completes a count-rule phase or an init
  output logic                 mfl_o_cb01h,     //   and flips its entry's parity (P13)
  output logic                 xhr_o_cb01h,     // xhold, pipe's read address's copy
  output logic                 mnxf_o_cb01h,    // M holds its counted arrive for the final phase next
  output logic                 mi1_o_cb01h,     // M holds an init's first cycle (P9)
  output logic [PW-1:0]        mrem_o_cb01h,    // a count-rule phase's remainder after it
  output logic [NE-1:0]        par_o_cb01h,     // each entry's parity
  output logic [NS-1:0]        sv_o_cb01h,      // the slot copy: valid
  output logic [NS*NW-1:0]     smk_o_cb01h,     //   contexts
  output logic                 dhv_o_cb01h,     // the drain's head (P8)
  output logic [SW-1:0]        dhsl_o_cb01h,
  output logic [IW-1:0]        dhid_o_cb01h,
  output logic                 dhn0_o_cb01h,    //   its entry's n = 0
  output logic                 dtok_o_cb01h,    // the test's check bit is still set
  output logic                 xhs_o_cb01h,
  // To front.
  output logic [NS-1:0]        chk_o_cb01h,     // a slot's check bits: any set
  output logic                 xhold_o_cb01h,   // M is busy next cycle: fx and O1 hold
  output logic                 mcwa_o_cb01h,
  output logic                 mcwap_o_cb01h,
  // To the slices: C1's lead and C2's completion (S14 P2).
  output logic [NW-1:0]        c1hit_o_cb01h,
  output logic [NW-1:0]        c2hit_o_cb01h,
  output logic [IW-1:0]        c2id_o_cb01h,
  output logic                 c2par_o_cb01h,   //   the parity after the flip
  output logic                 c2first_o_cb01h,
  output logic                 c2final_o_cb01h,
  output logic                 busy_o_cb01h,    // ans's quiesced (S19)
  output logic [NE*CW-1:0]     n_tb,
  output logic [NE*CW-1:0]     cnt_tb,
  output logic [NE-1:0]        par_tb,
  output logic [NS*NI-1:0]     z_tb,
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
  output logic                 mmore_tb,
  output logic                 minz_tb,
  output logic [3:0]           fwdk_tb,         // M's forward to X: default, count, final phase, init
  output logic                 pend_tb          // an init's first cycle adds the pending count (P9)
);
  syu_bar_cnt u (.*);
  assign n_tb     = u.n_q_cb01h;
  assign cnt_tb   = u.cnt_q_cb01h;
  assign par_tb   = u.par_q_cb01h;
  assign z_tb     = u.z_q_cb01h;
  assign chk_tb   = u.chk_q_cb01h;
  assign dtv_tb   = u.dtv_q_cb01h;
  assign dtsl_tb  = u.dtsl_q_cb01h;
  assign dtid_tb  = u.dtid_q_cb01h;
  assign c1v_tb   = u.c1v_q_cb01h;
  assign c1sl_tb  = u.c1sl_q_cb01h;
  assign c1id_tb  = u.c1id_q_cb01h;
  assign c1par_tb = u.c1par_q_cb01h;
  assign c1fst_tb = u.c1fst_q_cb01h;
  assign c1fin_tb = u.c1fin_q_cb01h;
  assign c2v_tb   = u.c2v_q_cb01h;
  assign mmore_tb = u.mcph_cb01h && u.more_cb01h;
  assign minz_tb  = u.mnw_cb01h && u.minn_q_cb01h == '0;   // an init writes n = 0
  assign pend_tb  = u.mi1_q_cb01h && u.mv_cb00h && u.pnm_cb00h != '0;
  assign fwdk_tb  = {u.mnw_cb01h, u.mfin_cb01h, u.mcn0_cb01h, u.mda_cb01h} & {4{u.fwd_cb01h}};
endmodule
