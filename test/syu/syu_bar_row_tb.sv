// syu_bar_row's bench top (test/syu/bar_tb.cpp): syu_bar_row alone, its
// ports as the module's, so check-cg replays the bench's VCD at scope u.
// The bench plays front's, pipe's and cnt's flops from the model's bar
// trace (BarRec); dflt_tb and mcomp_tb show M's completion for the bench.
module syu_bar_row_tb #(
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,       // 5
  localparam int SW = ccv_prov_pkg::CCV_P_W_CTA_SLOT,      // 3
  localparam int NS = 1 << SW,                             // 8 CTA slots
  localparam int IW = ccv_params_pkg::CCV_W_BAR_ID,        // 4
  localparam int NI = 1 << IW,                             // 16 barrier ids
  localparam int LM = ccv_params_pkg::CCV_W_LANE_MASK,     // 32
  localparam int LIW = ccv_params_pkg::CCV_W_LANE_IDX,     // 5
  localparam int NB = NW / 8                               // 4 blocks of 8 contexts
) (
  input  logic                 syu_core_clk,
  input  logic                 rst_n,
  // front's fx (X's report) and op pipe, as the cycle starts.
  input  logic                 fxv_cb00h,
  input  logic [WW-1:0]        fxw_cb00h,
  input  logic [SW-1:0]        fxsl_cb00h,
  input  logic [IW-1:0]        fxid_cb00h,
  input  logic [NI-1:0]        fxio_cb00h,
  input  logic [2:0]           fxkd_cb00h,
  input  logic [9:0]           fxax_cb00h,
  input  logic [LM-1:0]        fxis_cb00h,
  input  logic [LM-1:0]        fxgu_cb00h,
  input  logic [NW-1:0]        o1hit_cb00h,     // O1's contexts (the lead)
  input  logic [1:0]           o1k_cb00h,
  input  logic                 o2v_cb00h,
  input  logic [3:0]           o2op_cb00h,      // one-hot: [0] free [1] alloc [2] demote [3] restore
  input  logic [NW-1:0]        o2hit_cb00h,     // the contexts O2's op applies to
  input  logic [WW-1:0]        o2w_cb00h,
  input  logic [LIW-1:0]       o2ll_cb00h,
  // pipe's M register (after the kill).
  input  logic                 mv_cb00h,        // M holds a report
  input  logic                 mar_cb00h,       //   an arrive
  input  logic                 mex_cb00h,       //   an exit
  input  logic [WW-1:0]        mw_cb00h,
  input  logic [SW-1:0]        msl_cb00h,
  input  logic [IW-1:0]        mid_cb00h,
  input  logic                 mnxf_cb00h,
  input  logic                 mi1_cb00h,
  input  logic                 msnzi_cb00h,     // the arrive's segment is not 0 (pipe's)
  input  logic                 mowni_cb00h,     //   and covers its context's live lanes
  input  logic [LM-1:0]        mln_cb00h,       // the exit's lanes (issue & guard)
  input  logic [NI-1:0]        mcv_cb00h,       // the exit's covered bits (X's)
  // cnt's flops.
  input  logic                 mdf_cb00h,       // M's entry is under the default rule (n = 0)
  input  logic                 mclr_cb00h,      // M completes a count-rule phase or an init
  input  logic                 xhold_cb00h,     // M keeps its report for another phase
  input  logic [5:0]           mrem_cb00h,      //   a phase's remainder after it
  input  logic [NS-1:0]        sv_cb00h,        // the slot copy: valid
  input  logic [NS*NW-1:0]     smk_cb00h,       //   and contexts
  input  logic                 dhv_cb00h,       // the drain's head (P8)
  input  logic [SW-1:0]        dhsl_cb00h,
  input  logic [IW-1:0]        dhid_cb00h,
  input  logic                 dhn0_cb00h,      //   its entry's n = 0
  input  logic                 dtok_cb00h,      // the test's check bit is still set
  // To pipe and cnt.
  output logic [NW*NI-1:0]     rv_o_cb01h,      // row-valid, [NI*v + id]
  output logic [NW*LM-1:0]     live_o_cb01h,    // live lanes, [LM*v + lane]
  output logic [NW-1:0]        lnz_o_cb01h,     // some lane live
  output logic                 cpo_o_cb01h,     // cov_pre: X's other contexts covered
  output logic                 rvo_o_cb01h,     // X's other contexts: one row-valid
  output logic                 dtv_o_cb01h,     // the drain's test (P8)
  output logic                 dtc_o_cb01h,     //   completes
  output logic                 dflt_tb,
  output logic                 mcomp_tb,
  output logic [NW*NI-1:0]     cov_tb
);
  syu_bar_row u (.*);
  assign dflt_tb  = u.dflt_cb01h;
  assign mcomp_tb = u.mcomp_cb01h;
  assign cov_tb   = u.cov_q_cb01h;
endmodule
