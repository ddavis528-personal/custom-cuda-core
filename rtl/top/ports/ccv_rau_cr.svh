// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_rau, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_rau_fet_launch, sending end (rau -> fet)
  localparam bit CR_RAU_FET_LAUNCH_FLOPPED = 1'b0;
  localparam int CR_RAU_FET_LAUNCH_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RAU_FET_LAUNCH_AVAIL = "REG_LATE";
  // ccv_rau_ooe_alloc, sending end (rau -> ooe)
  localparam bit CR_RAU_OOE_ALLOC_FLOPPED = 1'b0;
  localparam int CR_RAU_OOE_ALLOC_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RAU_OOE_ALLOC_AVAIL = "REG_LATE";
  // ccv_ooe_rau_status, receiving end (ooe -> rau)
  localparam bit CR_OOE_RAU_STATUS_FLOPPED = 1'b0;
  localparam int CR_OOE_RAU_STATUS_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rau_ooe_demote, sending end (rau -> ooe)
  localparam bit CR_RAU_OOE_DEMOTE_FLOPPED = 1'b0;
  localparam int CR_RAU_OOE_DEMOTE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RAU_OOE_DEMOTE_AVAIL = "REG_LATE";
  // ccv_ooe_rau_drained, receiving end (ooe -> rau)
  localparam bit CR_OOE_RAU_DRAINED_FLOPPED = 1'b0;
  localparam int CR_OOE_RAU_DRAINED_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rau_rcu_mig, sending end (rau -> rcu)
  localparam bit CR_RAU_RCU_MIG_FLOPPED = 1'b0;
  localparam int CR_RAU_RCU_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RAU_RCU_MIG_AVAIL = "REG_LATE";
  // ccv_rau_fet_mig, sending end (rau -> fet)
  localparam bit CR_RAU_FET_MIG_FLOPPED = 1'b0;
  localparam int CR_RAU_FET_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RAU_FET_MIG_AVAIL = "REG_LATE";
  // ccv_pca_rau_mig_done, receiving end (pca -> rau)
  localparam bit CR_PCA_RAU_MIG_DONE_FLOPPED = 1'b0;
  localparam int CR_PCA_RAU_MIG_DONE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rau_pca_mig, sending end (rau -> pca)
  localparam bit CR_RAU_PCA_MIG_FLOPPED = 1'b0;
  localparam int CR_RAU_PCA_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RAU_PCA_MIG_AVAIL = "REG_LATE";
  // ccv_miu_rau_ready, receiving end (miu -> rau)
  localparam bit CR_MIU_RAU_READY_FLOPPED = 1'b0;
  localparam int CR_MIU_RAU_READY_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rau_miu_cta, sending end (rau -> miu)
  localparam bit CR_RAU_MIU_CTA_FLOPPED = 1'b0;
  localparam int CR_RAU_MIU_CTA_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RAU_MIU_CTA_AVAIL = "REG_LATE";
  // ccv_syu_rau_ready, receiving end (syu -> rau)
  localparam bit CR_SYU_RAU_READY_FLOPPED = 1'b0;
  localparam int CR_SYU_RAU_READY_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rau_syu_alloc, sending end (rau -> syu)
  localparam bit CR_RAU_SYU_ALLOC_FLOPPED = 1'b0;
  localparam int CR_RAU_SYU_ALLOC_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RAU_SYU_ALLOC_AVAIL = "REG_LATE";
  // ccv_cru_rau_cfg, receiving end (cru -> rau)
  localparam bit CR_CRU_RAU_CFG_FLOPPED = 1'b0;
  localparam int CR_CRU_RAU_CFG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_cru_rau_grid, receiving end (cru -> rau)
  localparam bit CR_CRU_RAU_GRID_FLOPPED = 1'b0;
  localparam int CR_CRU_RAU_GRID_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_rau_cru_grid_evt, sending end (rau -> cru)
  localparam bit CR_RAU_CRU_GRID_EVT_FLOPPED = 1'b0;
  localparam int CR_RAU_CRU_GRID_EVT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RAU_CRU_GRID_EVT_AVAIL = "REG_LATE";
  // ccv_rau_spm_zero, sending end (rau -> spm)
  localparam bit CR_RAU_SPM_ZERO_FLOPPED = 1'b0;
  localparam int CR_RAU_SPM_ZERO_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_RAU_SPM_ZERO_AVAIL = "REG_LATE";
  // ccv_spm_rau_zero_done, receiving end (spm -> rau)
  localparam bit CR_SPM_RAU_ZERO_DONE_FLOPPED = 1'b0;
  localparam int CR_SPM_RAU_ZERO_DONE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_miu_rau_drain, receiving end (miu -> rau)
  localparam bit CR_MIU_RAU_DRAIN_FLOPPED = 1'b0;
  localparam int CR_MIU_RAU_DRAIN_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
