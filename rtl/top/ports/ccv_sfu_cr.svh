// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_sfu, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_rcu_sfu_ops, receiving end (rcu -> sfu)
  localparam bit CR_RCU_SFU_OPS_FLOPPED = 1'b0;
  localparam int CR_RCU_SFU_OPS_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_sfu_rcu_res, sending end (sfu -> rcu)
  localparam bit CR_SFU_RCU_RES_FLOPPED = 1'b0;
  localparam int CR_SFU_RCU_RES_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_SFU_RCU_RES_AVAIL = "REG_LATE";
