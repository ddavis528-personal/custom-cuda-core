// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_spm, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_miu_spm_req, receiving end (miu -> spm)
  localparam bit CR_MIU_SPM_REQ_FLOPPED = 1'b0;
  localparam int CR_MIU_SPM_REQ_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_spm_miu_rsp, sending end (spm -> miu)
  localparam bit CR_SPM_MIU_RSP_FLOPPED = 1'b0;
  localparam int CR_SPM_MIU_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_SPM_MIU_RSP_AVAIL = "REG_LATE";
  // ccv_rau_spm_zero, receiving end (rau -> spm)
  localparam bit CR_RAU_SPM_ZERO_FLOPPED = 1'b0;
  localparam int CR_RAU_SPM_ZERO_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_spm_rau_zero_done, sending end (spm -> rau)
  localparam bit CR_SPM_RAU_ZERO_DONE_FLOPPED = 1'b0;
  localparam int CR_SPM_RAU_ZERO_DONE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_SPM_RAU_ZERO_DONE_AVAIL = "REG_LATE";
