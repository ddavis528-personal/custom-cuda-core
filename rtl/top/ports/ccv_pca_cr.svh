// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_pca, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_rcu_pca_mig, receiving end (rcu -> pca)
  localparam bit CR_RCU_PCA_MIG_FLOPPED = 1'b0;
  localparam int CR_RCU_PCA_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_pca_rcu_mig, sending end (pca -> rcu)
  localparam bit CR_PCA_RCU_MIG_FLOPPED = 1'b0;
  localparam int CR_PCA_RCU_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_PCA_RCU_MIG_AVAIL = "REG_LATE";
  // ccv_fet_pca_mig, receiving end (fet -> pca)
  localparam bit CR_FET_PCA_MIG_FLOPPED = 1'b0;
  localparam int CR_FET_PCA_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_pca_fet_mig, sending end (pca -> fet)
  localparam bit CR_PCA_FET_MIG_FLOPPED = 1'b0;
  localparam int CR_PCA_FET_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_PCA_FET_MIG_AVAIL = "REG_LATE";
  // ccv_pca_rau_mig_done, sending end (pca -> rau)
  localparam bit CR_PCA_RAU_MIG_DONE_FLOPPED = 1'b0;
  localparam int CR_PCA_RAU_MIG_DONE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_PCA_RAU_MIG_DONE_AVAIL = "REG_LATE";
  // ccv_rau_pca_mig, receiving end (rau -> pca)
  localparam bit CR_RAU_PCA_MIG_FLOPPED = 1'b0;
  localparam int CR_RAU_PCA_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_pca_cru_err, sending end (pca -> cru)
  localparam bit CR_PCA_CRU_ERR_FLOPPED = 1'b0;
  localparam int CR_PCA_CRU_ERR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_PCA_CRU_ERR_AVAIL = "REG_LATE";
