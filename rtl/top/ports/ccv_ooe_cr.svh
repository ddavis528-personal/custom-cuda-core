// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_ooe, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_ooe_fet_decq_credit, sending end (ooe -> fet)
  localparam bit CR_OOE_FET_DECQ_CREDIT_FLOPPED = 1'b0;
  localparam int CR_OOE_FET_DECQ_CREDIT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_OOE_FET_DECQ_CREDIT_AVAIL = "REG_LATE";
  // ccv_dec_ooe_uop, receiving end (dec -> ooe)
  localparam bit CR_DEC_OOE_UOP_FLOPPED = 1'b0;
  localparam int CR_DEC_OOE_UOP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_ooe_rcu_issue, sending end (ooe -> rcu)
  localparam bit CR_OOE_RCU_ISSUE_FLOPPED = 1'b0;
  localparam int CR_OOE_RCU_ISSUE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_OOE_RCU_ISSUE_AVAIL = "REG_LATE";
  // ccv_rcu_ooe_done, receiving end (rcu -> ooe)
  localparam bit CR_RCU_OOE_DONE_FLOPPED = 1'b0;
  localparam int CR_RCU_OOE_DONE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_ooe_miu_memop, sending end (ooe -> miu)
  localparam bit CR_OOE_MIU_MEMOP_FLOPPED = 1'b0;
  localparam int CR_OOE_MIU_MEMOP_DEPTH = ccv_prov_pkg::CCV_MEMOP_CREDITS + 0;
  localparam CR_OOE_MIU_MEMOP_AVAIL = "REG_LATE";
  // ccv_miu_ooe_cmpl, receiving end (miu -> ooe)
  localparam bit CR_MIU_OOE_CMPL_FLOPPED = 1'b0;
  localparam int CR_MIU_OOE_CMPL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_ooe_miu_retire, sending end (ooe -> miu)
  localparam bit CR_OOE_MIU_RETIRE_FLOPPED = 1'b0;
  localparam int CR_OOE_MIU_RETIRE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_OOE_MIU_RETIRE_AVAIL = "REG_LATE";
  // ccv_ooe_fet_redirect, sending end (ooe -> fet)
  localparam bit CR_OOE_FET_REDIRECT_FLOPPED = 1'b0;
  localparam int CR_OOE_FET_REDIRECT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_OOE_FET_REDIRECT_AVAIL = "REG_LATE";
  // ccv_ooe_fet_ckpt_free, sending end (ooe -> fet)
  localparam bit CR_OOE_FET_CKPT_FREE_FLOPPED = 1'b0;
  localparam int CR_OOE_FET_CKPT_FREE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_OOE_FET_CKPT_FREE_AVAIL = "REG_LATE";
  // ccv_fet_ooe_ptgt, receiving end (fet -> ooe)
  localparam bit CR_FET_OOE_PTGT_FLOPPED = 1'b0;
  localparam int CR_FET_OOE_PTGT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rau_ooe_alloc, receiving end (rau -> ooe)
  localparam bit CR_RAU_OOE_ALLOC_FLOPPED = 1'b0;
  localparam int CR_RAU_OOE_ALLOC_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_ooe_rau_status, sending end (ooe -> rau)
  localparam bit CR_OOE_RAU_STATUS_FLOPPED = 1'b0;
  localparam int CR_OOE_RAU_STATUS_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_OOE_RAU_STATUS_AVAIL = "REG_LATE";
  // ccv_rau_ooe_demote, receiving end (rau -> ooe)
  localparam bit CR_RAU_OOE_DEMOTE_FLOPPED = 1'b0;
  localparam int CR_RAU_OOE_DEMOTE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_ooe_rau_drained, sending end (ooe -> rau)
  localparam bit CR_OOE_RAU_DRAINED_FLOPPED = 1'b0;
  localparam int CR_OOE_RAU_DRAINED_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_OOE_RAU_DRAINED_AVAIL = "REG_LATE";
  // ccv_ooe_rcu_map, sending end (ooe -> rcu)
  localparam bit CR_OOE_RCU_MAP_FLOPPED = 1'b0;
  localparam int CR_OOE_RCU_MAP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_OOE_RCU_MAP_AVAIL = "REG_LATE";
  // ccv_ooe_syu_bar, sending end (ooe -> syu)
  localparam bit CR_OOE_SYU_BAR_FLOPPED = 1'b0;
  localparam int CR_OOE_SYU_BAR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 2;
  localparam CR_OOE_SYU_BAR_AVAIL = "REG_LATE";
  // ccv_syu_ooe_rel, receiving end (syu -> ooe)
  localparam bit CR_SYU_OOE_REL_FLOPPED = 1'b0;
  localparam int CR_SYU_OOE_REL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 1;
  // ccv_ooe_cru_fault, sending end (ooe -> cru)
  localparam bit CR_OOE_CRU_FAULT_FLOPPED = 1'b0;
  localparam int CR_OOE_CRU_FAULT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_OOE_CRU_FAULT_AVAIL = "REG_LATE";
  // ccv_miu_ooe_cmpl_hint, receiving end (miu -> ooe)
  localparam bit CR_MIU_OOE_CMPL_HINT_FLOPPED = 1'b0;
  localparam int CR_MIU_OOE_CMPL_HINT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
