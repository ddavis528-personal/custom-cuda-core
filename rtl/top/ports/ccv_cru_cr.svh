// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_cru, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_syu_cru_wait, receiving end (syu -> cru)
  localparam bit CR_SYU_CRU_WAIT_FLOPPED = 1'b0;
  localparam int CR_SYU_CRU_WAIT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 1;
  // ccv_ooe_cru_fault, receiving end (ooe -> cru)
  localparam bit CR_OOE_CRU_FAULT_FLOPPED = 1'b0;
  localparam int CR_OOE_CRU_FAULT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_dcu_cru_err, receiving end (dcu -> cru)
  localparam bit CR_DCU_CRU_ERR_FLOPPED = 1'b0;
  localparam int CR_DCU_CRU_ERR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_cru_dcu_cfg, sending end (cru -> dcu)
  localparam bit CR_CRU_DCU_CFG_FLOPPED = 1'b0;
  localparam int CR_CRU_DCU_CFG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_CRU_DCU_CFG_AVAIL = "REG_LATE";
  // ccv_dcu_cru_cfg_rsp, receiving end (dcu -> cru)
  localparam bit CR_DCU_CRU_CFG_RSP_FLOPPED = 1'b0;
  localparam int CR_DCU_CRU_CFG_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_pca_cru_err, receiving end (pca -> cru)
  localparam bit CR_PCA_CRU_ERR_FLOPPED = 1'b0;
  localparam int CR_PCA_CRU_ERR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 1;
  // ccv_cru_rau_cfg, sending end (cru -> rau)
  localparam bit CR_CRU_RAU_CFG_FLOPPED = 1'b0;
  localparam int CR_CRU_RAU_CFG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_CRU_RAU_CFG_AVAIL = "REG_LATE";
  // ccv_cru_rau_grid, sending end (cru -> rau)
  localparam bit CR_CRU_RAU_GRID_FLOPPED = 1'b0;
  localparam int CR_CRU_RAU_GRID_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_CRU_RAU_GRID_AVAIL = "REG_LATE";
  // ccv_rau_cru_grid_evt, receiving end (rau -> cru)
  localparam bit CR_RAU_CRU_GRID_EVT_FLOPPED = 1'b0;
  localparam int CR_RAU_CRU_GRID_EVT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_cru_fet_inval, sending end (cru -> fet)
  localparam bit CR_CRU_FET_INVAL_FLOPPED = 1'b0;
  localparam int CR_CRU_FET_INVAL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_CRU_FET_INVAL_AVAIL = "REG_LATE";
  // ccv_fet_cru_inval_done, receiving end (fet -> cru)
  localparam bit CR_FET_CRU_INVAL_DONE_FLOPPED = 1'b0;
  localparam int CR_FET_CRU_INVAL_DONE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_cru_miu_inval, sending end (cru -> miu)
  localparam bit CR_CRU_MIU_INVAL_FLOPPED = 1'b0;
  localparam int CR_CRU_MIU_INVAL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_CRU_MIU_INVAL_AVAIL = "REG_LATE";
  // ccv_miu_cru_inval_done, receiving end (miu -> cru)
  localparam bit CR_MIU_CRU_INVAL_DONE_FLOPPED = 1'b0;
  localparam int CR_MIU_CRU_INVAL_DONE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
