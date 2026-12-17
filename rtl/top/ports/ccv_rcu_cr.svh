// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_rcu, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_ooe_rcu_issue, receiving end (ooe -> rcu)
  localparam bit CR_OOE_RCU_ISSUE_FLOPPED = 1'b0;
  localparam int CR_OOE_RCU_ISSUE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rcu_lane_ops, sending end (rcu -> lane)
  localparam bit CR_RCU_LANE_OPS_FLOPPED = 1'b0;
  localparam int CR_RCU_LANE_OPS_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RCU_LANE_OPS_AVAIL = "REG_LATE";
  // ccv_lane_rcu_res, receiving end (lane -> rcu)
  localparam bit CR_LANE_RCU_RES_FLOPPED = 1'b0;
  localparam int CR_LANE_RCU_RES_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rcu_sfu_ops, sending end (rcu -> sfu)
  localparam bit CR_RCU_SFU_OPS_FLOPPED = 1'b0;
  localparam int CR_RCU_SFU_OPS_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RCU_SFU_OPS_AVAIL = "REG_LATE";
  // ccv_sfu_rcu_res, receiving end (sfu -> rcu)
  localparam bit CR_SFU_RCU_RES_FLOPPED = 1'b0;
  localparam int CR_SFU_RCU_RES_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rcu_ooe_done, sending end (rcu -> ooe)
  localparam bit CR_RCU_OOE_DONE_FLOPPED = 1'b0;
  localparam int CR_RCU_OOE_DONE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RCU_OOE_DONE_AVAIL = "REG_LATE";
  // ccv_rcu_miu_addr, sending end (rcu -> miu)
  localparam bit CR_RCU_MIU_ADDR_FLOPPED = 1'b0;
  localparam int CR_RCU_MIU_ADDR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RCU_MIU_ADDR_AVAIL = "REG_LATE";
  // ccv_miu_rcu_data, receiving end (miu -> rcu)
  localparam bit CR_MIU_RCU_DATA_FLOPPED = 1'b1;
  localparam int CR_MIU_RCU_DATA_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rau_rcu_mig, receiving end (rau -> rcu)
  localparam bit CR_RAU_RCU_MIG_FLOPPED = 1'b0;
  localparam int CR_RAU_RCU_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_ooe_rcu_map, receiving end (ooe -> rcu)
  localparam bit CR_OOE_RCU_MAP_FLOPPED = 1'b0;
  localparam int CR_OOE_RCU_MAP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rcu_pca_mig, sending end (rcu -> pca)
  localparam bit CR_RCU_PCA_MIG_FLOPPED = 1'b0;
  localparam int CR_RCU_PCA_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RCU_PCA_MIG_AVAIL = "COMB";
  // ccv_pca_rcu_mig, receiving end (pca -> rcu)
  localparam bit CR_PCA_RCU_MIG_FLOPPED = 1'b0;
  localparam int CR_PCA_RCU_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
