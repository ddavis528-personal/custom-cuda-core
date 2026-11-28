// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_lane, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_rcu_lane_ops, receiving end (rcu -> lane)
  localparam bit CR_RCU_LANE_OPS_FLOPPED = 1'b0;
  localparam int CR_RCU_LANE_OPS_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_lane_rcu_res, sending end (lane -> rcu)
  localparam bit CR_LANE_RCU_RES_FLOPPED = 1'b0;
  localparam int CR_LANE_RCU_RES_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_LANE_RCU_RES_AVAIL = "REG_LATE";
