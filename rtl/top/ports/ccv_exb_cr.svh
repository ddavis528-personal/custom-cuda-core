// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_exb, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_mlc_exb_req, receiving end (mlc -> exb)
  localparam bit CR_MLC_EXB_REQ_FLOPPED = 1'b0;
  localparam int CR_MLC_EXB_REQ_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_exb_mlc_rsp, sending end (exb -> mlc)
  localparam bit CR_EXB_MLC_RSP_FLOPPED = 1'b0;
  localparam int CR_EXB_MLC_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_EXB_MLC_RSP_AVAIL = "REG_LATE";
  // ccv_exb_ext_out, sending end (exb -> EXTERNAL)
  localparam bit CR_EXB_EXT_OUT_FLOPPED = 1'b0;
  localparam int CR_EXB_EXT_OUT_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_EXB_EXT_OUT_AVAIL = "REG_LATE";
  // ccv_ext_exb_in, receiving end (EXTERNAL -> exb)
  localparam bit CR_EXT_EXB_IN_FLOPPED = 1'b0;
  localparam int CR_EXT_EXB_IN_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
