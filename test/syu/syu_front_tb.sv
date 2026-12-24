// syu_front's bench top (test/syu/front_tb.cpp): syu_front alone, its
// ports as the module's, so check-cg replays the bench's VCD at scope f.
// The bench plays the wrapper's boundary flops, ccv_syu's kill capture
// flops, syu_bar's, syu_ans's and
// the slices' flops from the model's front trace (FrontRec).
module syu_front_tb #(
  localparam int NW  = ccv_params_pkg::CCV_WARP_CONTEXTS,    // 32
  localparam int WW  = ccv_params_pkg::CCV_W_WARP_ID,        // 5
  localparam int SW  = ccv_prov_pkg::CCV_P_W_CTA_SLOT,       // 3
  localparam int NS  = 1 << SW,                              // 8 CTA slots
  localparam int IW  = ccv_params_pkg::CCV_W_BAR_ID,         // 4
  localparam int NI  = 1 << IW,                              // 16 barrier ids
  localparam int LM  = ccv_params_pkg::CCV_W_LANE_MASK,      // 32
  localparam int EW  = ccv_params_pkg::CCV_W_BAR_ENTRY,      // 6
  localparam int NBE = 1 << EW,                             // 64 barrier entries
  localparam int BCW = ccv_params_pkg::CCV_L_W_BAR_COUNT,    // 5
  localparam int LIW = ccv_params_pkg::CCV_W_LANE_IDX,       // 5
  localparam int ICW = ccv_params_pkg::CCV_W_BAR_INIT_COUNT, // 10
  localparam int CD  = ccv_params_pkg::CCV_CREDIT_DEPTH,     // 4: each queue's entries
  localparam int FW  = 6,                                    // ans's cfree, signed
  // ccv_ooe_syu_bar_t, LSB first: held, phase_mask (aux), guard_mask,
  // issue_mask, bar_kind, barrier_id, cta_slot, warp_id.
  localparam int B_PH = 1, B_GU = B_PH + LM, B_IS = B_GU + LM, B_KD = B_IS + LM,
  localparam int B_ID = B_KD + 3, B_SL = B_ID + IW, B_WP = B_SL + SW, BPW = B_WP + WW,   // 112
  // ccv_rau_syu_alloc_t, LSB first: last_lanes, warp_id, warp_mask,
  // syu_alloc_op, barrier_count, barrier_base, cta_slot.
  localparam int O_WP = LIW, O_MK = O_WP + WW, O_OP = O_MK + NW, O_CT = O_OP + 2,
  localparam int O_BS = O_CT + BCW, O_SL = O_BS + EW, OPW = O_SL + SW                     // 58
) (
  input  logic                  syu_core_clk,
  input  logic                  rst_n,
  // The wrapper's boundary flops (R): each valid a cycle ahead of its payload.
  input  logic                  bar_valid_cb00h,
  input  logic [BPW-1:0]        bar_payload_cb00h,   // ccv_ooe_syu_bar_t
  input  logic                  op_valid_cb00h,
  input  logic [OPW-1:0]        op_payload_cb00h,    // ccv_rau_syu_alloc_t
  input  logic                  kv_cb00h,            // ccv_syu's kill capture flops (S19)
  input  logic [NW-1:0]         kmask_cb00h,
  input  logic [NW-1:0]         kill_warp_mask_cb00h,
  // bar's flops, as the cycle starts.
  input  logic [NS-1:0]         chk_cb00h,           // a slot's check bits: any set
  input  logic                  mla_cb00h,           // M holds an exit or an n = 0 init
  input  logic [SW-1:0]         mlsl_cb00h,          //   its slot
  input  logic                  xhold_cb00h,         // M is busy next cycle: fx and O1 hold
  input  logic                  mcwa_cb00h,
  input  logic [WW-1:0]         mw_cb00h,
  // ans's flop and the slices'.
  input  logic signed [FW-1:0]  cfree_cb00h,         // cru_wait credits less queued and reserved, but:
  input  logic                  cfcr_cb00h,          //   the credit landed last cycle (ans's crq, P15)
  input  logic [NW-1:0]         killed_cb00h,        // each context's killed flop
  // fx, the D/X register (bar's X, the slices' lead).
  output logic                  fxv_o_cb01h,
  output logic                  fxa_o_cb01h,
  output logic [WW-1:0]         fxw_o_cb01h,
  output logic [WW-1:0]         fxwr_o_cb01h,
  output logic [SW-1:0]         fxsl_o_cb01h,
  output logic [SW-1:0]         fxslr_o_cb01h,
  output logic [IW-1:0]         fxid_o_cb01h,
  output logic [IW-1:0]         fxidr_o_cb01h,
  output logic [IW-1:0]         fxidc_o_cb01h,
  output logic [NI-1:0]         fxio_o_cb01h,
  output logic [2:0]            fxkd_o_cb01h,
  output logic [LM-1:0]         fxis_o_cb01h,
  output logic [LM-1:0]         fxgu_o_cb01h,
  output logic [LM-1:0]         fxax_o_cb01h,
  output logic [5:0]            fxp_o_cb01h,
  output logic [15:0]           fxc_o_cb01h,
  output logic                  fxhd_o_cb01h,
  output logic [EW-1:0]         fxent_o_cb01h,       // base[slot] + id
  output logic [NBE-1:0]    fxoh_o_cb01h,        // the entry, one-hot
  output logic [NW-1:0]         xhit_o_cb01h,        // fx's context, when its kind changes one
  output logic [NW-1:0]         xr_o_cb01h,          // fx's context, when it reserves (ans)
  // fr, R's register (P10).
  output logic                  frv_o_cb01h,
  output logic [WW-1:0]         frw_o_cb01h,
  output logic [SW-1:0]         frsl_o_cb01h,
  output logic                  frc_o_cb01h,
  // bar's array read: the queue's head and the landing flop.
  output logic                  qne_o_cb01h,
  output logic [WW-1:0]         qhw_o_cb01h,
  output logic                  vb_o_cb01h,
  // The op pipe.
  output logic [NW-1:0]         o1hit_o_cb01h,
  output logic [1:0]            o1k_o_cb01h,         // O1 holds an op 0 [0] or op 1 [1] (bar_row's lead, S18)
  output logic [SW-1:0]         o1sl_o_cb01h,
  output logic [EW-1:0]         o1bs_o_cb01h,
  output logic [BCW-1:0]        o1ct_o_cb01h,
  output logic                  o2v_o_cb01h,
  output logic [3:0]            o2op_o_cb01h,        // one-hot: [0] free [1] alloc [2] demote [3] restore
  output logic [NW-1:0]         o2hit_o_cb01h,
  output logic [SW-1:0]         o2sl_o_cb01h,
  output logic [WW-1:0]         o2w_o_cb01h,
  output logic [NW-1:0]         o2mk_o_cb01h,
  output logic [EW-1:0]         o2bs_o_cb01h,
  output logic [BCW-1:0]        o2ct_o_cb01h,
  output logic [LIW-1:0]        o2ll_o_cb01h,
  // D's reservation, the kill's hold, busy (ans's quiesced, S19).
  output logic                  frsv_o_cb01h,
  output logic                  fhold_o_cb01h,
  output logic                  busy_o_cb01h,
  // The credits, into the wrapper's credit flops.
  output logic                  bar_credit_o_cb01h,
  output logic                  op_credit_o_cb01h
);
  syu_front f (.*);
endmodule
