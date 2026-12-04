// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_miu, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_rcu_miu_addr, receiving end (rcu -> miu)
  localparam bit CR_RCU_MIU_ADDR_FLOPPED = 1'b0;
  localparam int CR_RCU_MIU_ADDR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_miu_rcu_data, sending end (miu -> rcu)
  localparam bit CR_MIU_RCU_DATA_FLOPPED = 1'b0;
  localparam int CR_MIU_RCU_DATA_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MIU_RCU_DATA_AVAIL = "REG_LATE";
  // ccv_ooe_miu_memop, receiving end (ooe -> miu)
  localparam bit CR_OOE_MIU_MEMOP_FLOPPED = 1'b0;
  localparam int CR_OOE_MIU_MEMOP_DEPTH = ccv_prov_pkg::CCV_MEMOP_CREDITS + 0;
  // ccv_miu_ooe_cmpl, sending end (miu -> ooe)
  localparam bit CR_MIU_OOE_CMPL_FLOPPED = 1'b0;
  localparam int CR_MIU_OOE_CMPL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MIU_OOE_CMPL_AVAIL = "REG_LATE";
  // ccv_ooe_miu_retire, receiving end (ooe -> miu)
  localparam bit CR_OOE_MIU_RETIRE_FLOPPED = 1'b0;
  localparam int CR_OOE_MIU_RETIRE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_miu_spm_req, sending end (miu -> spm)
  localparam bit CR_MIU_SPM_REQ_FLOPPED = 1'b0;
  localparam int CR_MIU_SPM_REQ_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MIU_SPM_REQ_AVAIL = "REG_LATE";
  // ccv_spm_miu_rsp, receiving end (spm -> miu)
  localparam bit CR_SPM_MIU_RSP_FLOPPED = 1'b0;
  localparam int CR_SPM_MIU_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_miu_dcu_req, sending end (miu -> dcu)
  localparam bit CR_MIU_DCU_REQ_FLOPPED = 1'b0;
  localparam int CR_MIU_DCU_REQ_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MIU_DCU_REQ_AVAIL = "REG_LATE";
  // ccv_dcu_miu_rsp, receiving end (dcu -> miu)
  localparam bit CR_DCU_MIU_RSP_FLOPPED = 1'b0;
  localparam int CR_DCU_MIU_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_miu_fet_itlb, sending end (miu -> fet)
  localparam bit CR_MIU_FET_ITLB_FLOPPED = 1'b0;
  localparam int CR_MIU_FET_ITLB_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MIU_FET_ITLB_AVAIL = "REG_LATE";
  // ccv_fet_miu_itlb_req, receiving end (fet -> miu)
  localparam bit CR_FET_MIU_ITLB_REQ_FLOPPED = 1'b0;
  localparam int CR_FET_MIU_ITLB_REQ_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_miu_rau_ready, sending end (miu -> rau)
  localparam bit CR_MIU_RAU_READY_FLOPPED = 1'b0;
  localparam int CR_MIU_RAU_READY_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MIU_RAU_READY_AVAIL = "REG_LATE";
  // ccv_rau_miu_cta, receiving end (rau -> miu)
  localparam bit CR_RAU_MIU_CTA_FLOPPED = 1'b0;
  localparam int CR_RAU_MIU_CTA_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_miu_rau_drain, sending end (miu -> rau)
  localparam bit CR_MIU_RAU_DRAIN_FLOPPED = 1'b0;
  localparam int CR_MIU_RAU_DRAIN_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MIU_RAU_DRAIN_AVAIL = "REG_LATE";
  // ccv_cru_miu_inval, receiving end (cru -> miu)
  localparam bit CR_CRU_MIU_INVAL_FLOPPED = 1'b0;
  localparam int CR_CRU_MIU_INVAL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_miu_cru_inval_done, sending end (miu -> cru)
  localparam bit CR_MIU_CRU_INVAL_DONE_FLOPPED = 1'b0;
  localparam int CR_MIU_CRU_INVAL_DONE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MIU_CRU_INVAL_DONE_AVAIL = "REG_LATE";
  // ccv_dcu_miu_fill_ntc, receiving end (dcu -> miu)
  localparam bit CR_DCU_MIU_FILL_NTC_FLOPPED = 1'b0;
  localparam int CR_DCU_MIU_FILL_NTC_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_dcu_miu_cred, receiving end (dcu -> miu)
  localparam bit CR_DCU_MIU_CRED_FLOPPED = 1'b0;
  localparam int CR_DCU_MIU_CRED_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_miu_ooe_cmpl_hint, sending end (miu -> ooe)
  localparam bit CR_MIU_OOE_CMPL_HINT_FLOPPED = 1'b0;
  localparam int CR_MIU_OOE_CMPL_HINT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MIU_OOE_CMPL_HINT_AVAIL = "REG_LATE";
