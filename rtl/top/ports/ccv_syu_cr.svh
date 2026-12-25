// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_syu, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_ooe_syu_bar, receiving end (ooe -> syu)
  localparam bit CR_OOE_SYU_BAR_FLOPPED = 1'b1;
  localparam int CR_OOE_SYU_BAR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 2;
  // ccv_syu_ooe_rel, sending end (syu -> ooe)
  localparam bit CR_SYU_OOE_REL_FLOPPED = 1'b0;
  localparam int CR_SYU_OOE_REL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 1;
  localparam CR_SYU_OOE_REL_AVAIL = "REG_LATE";
  // ccv_syu_fet_rel, sending end (syu -> fet)
  localparam bit CR_SYU_FET_REL_FLOPPED = 1'b0;
  localparam int CR_SYU_FET_REL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 1;
  localparam CR_SYU_FET_REL_AVAIL = "REG_LATE";
  // ccv_syu_rau_ready, sending end (syu -> rau)
  localparam bit CR_SYU_RAU_READY_FLOPPED = 1'b0;
  localparam int CR_SYU_RAU_READY_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 1;
  localparam CR_SYU_RAU_READY_AVAIL = "REG_LATE";
  // ccv_syu_cru_wait, sending end (syu -> cru)
  localparam bit CR_SYU_CRU_WAIT_FLOPPED = 1'b0;
  localparam int CR_SYU_CRU_WAIT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 1;
  localparam CR_SYU_CRU_WAIT_AVAIL = "REG_LATE";
  // ccv_rau_syu_alloc, receiving end (rau -> syu)
  localparam bit CR_RAU_SYU_ALLOC_FLOPPED = 1'b1;
  localparam int CR_RAU_SYU_ALLOC_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 2;
