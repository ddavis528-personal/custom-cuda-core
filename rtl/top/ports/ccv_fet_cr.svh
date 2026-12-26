// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_fet, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_fet_dec_instr, sending end (fet -> dec)
  localparam bit CR_FET_DEC_INSTR_FLOPPED = 1'b0;
  localparam int CR_FET_DEC_INSTR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_FET_DEC_INSTR_AVAIL = "REG_LATE";
  // ccv_ooe_fet_decq_credit, receiving end (ooe -> fet)
  localparam bit CR_OOE_FET_DECQ_CREDIT_FLOPPED = 1'b0;
  localparam int CR_OOE_FET_DECQ_CREDIT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_ooe_fet_redirect, receiving end (ooe -> fet)
  localparam bit CR_OOE_FET_REDIRECT_FLOPPED = 1'b0;
  localparam int CR_OOE_FET_REDIRECT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_ooe_fet_ckpt_free, receiving end (ooe -> fet)
  localparam bit CR_OOE_FET_CKPT_FREE_FLOPPED = 1'b0;
  localparam int CR_OOE_FET_CKPT_FREE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_fet_ooe_ptgt, sending end (fet -> ooe)
  localparam bit CR_FET_OOE_PTGT_FLOPPED = 1'b0;
  localparam int CR_FET_OOE_PTGT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_FET_OOE_PTGT_AVAIL = "REG_LATE";
  // ccv_fet_mlc_ifill, sending end (fet -> mlc)
  localparam bit CR_FET_MLC_IFILL_FLOPPED = 1'b0;
  localparam int CR_FET_MLC_IFILL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_FET_MLC_IFILL_AVAIL = "REG_LATE";
  // ccv_mlc_fet_ifill_rsp, receiving end (mlc -> fet)
  localparam bit CR_MLC_FET_IFILL_RSP_FLOPPED = 1'b0;
  localparam int CR_MLC_FET_IFILL_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_miu_fet_itlb, receiving end (miu -> fet)
  localparam bit CR_MIU_FET_ITLB_FLOPPED = 1'b0;
  localparam int CR_MIU_FET_ITLB_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_fet_miu_itlb_req, sending end (fet -> miu)
  localparam bit CR_FET_MIU_ITLB_REQ_FLOPPED = 1'b0;
  localparam int CR_FET_MIU_ITLB_REQ_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_FET_MIU_ITLB_REQ_AVAIL = "REG_LATE";
  // ccv_rau_fet_launch, receiving end (rau -> fet)
  localparam bit CR_RAU_FET_LAUNCH_FLOPPED = 1'b0;
  localparam int CR_RAU_FET_LAUNCH_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_fet_pca_mig, sending end (fet -> pca)
  localparam bit CR_FET_PCA_MIG_FLOPPED = 1'b0;
  localparam int CR_FET_PCA_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_FET_PCA_MIG_AVAIL = "REG_LATE";
  // ccv_pca_fet_mig, receiving end (pca -> fet)
  localparam bit CR_PCA_FET_MIG_FLOPPED = 1'b0;
  localparam int CR_PCA_FET_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 1;
  // ccv_rau_fet_mig, receiving end (rau -> fet)
  localparam bit CR_RAU_FET_MIG_FLOPPED = 1'b0;
  localparam int CR_RAU_FET_MIG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_syu_fet_rel, receiving end (syu -> fet)
  localparam bit CR_SYU_FET_REL_FLOPPED = 1'b0;
  localparam int CR_SYU_FET_REL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 1;
  // ccv_cru_fet_inval, receiving end (cru -> fet)
  localparam bit CR_CRU_FET_INVAL_FLOPPED = 1'b0;
  localparam int CR_CRU_FET_INVAL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_fet_cru_inval_done, sending end (fet -> cru)
  localparam bit CR_FET_CRU_INVAL_DONE_FLOPPED = 1'b0;
  localparam int CR_FET_CRU_INVAL_DONE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_FET_CRU_INVAL_DONE_AVAIL = "REG_LATE";
