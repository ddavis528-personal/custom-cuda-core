// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_mlc, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_dcu_mlc_req, receiving end (dcu -> mlc)
  localparam bit CR_DCU_MLC_REQ_FLOPPED = 1'b0;
  localparam int CR_DCU_MLC_REQ_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_mlc_dcu_rsp, sending end (mlc -> dcu)
  localparam bit CR_MLC_DCU_RSP_FLOPPED = 1'b0;
  localparam int CR_MLC_DCU_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MLC_DCU_RSP_AVAIL = "REG_LATE";
  // ccv_mlc_dcu_probe, sending end (mlc -> dcu)
  localparam bit CR_MLC_DCU_PROBE_FLOPPED = 1'b0;
  localparam int CR_MLC_DCU_PROBE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MLC_DCU_PROBE_AVAIL = "REG_LATE";
  // ccv_dcu_mlc_probe_ack, receiving end (dcu -> mlc)
  localparam bit CR_DCU_MLC_PROBE_ACK_FLOPPED = 1'b0;
  localparam int CR_DCU_MLC_PROBE_ACK_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_fet_mlc_ifill, receiving end (fet -> mlc)
  localparam bit CR_FET_MLC_IFILL_FLOPPED = 1'b0;
  localparam int CR_FET_MLC_IFILL_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_mlc_fet_ifill_rsp, sending end (mlc -> fet)
  localparam bit CR_MLC_FET_IFILL_RSP_FLOPPED = 1'b0;
  localparam int CR_MLC_FET_IFILL_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MLC_FET_IFILL_RSP_AVAIL = "REG_LATE";
  // ccv_mlc_exb_req, sending end (mlc -> exb)
  localparam bit CR_MLC_EXB_REQ_FLOPPED = 1'b0;
  localparam int CR_MLC_EXB_REQ_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_MLC_EXB_REQ_AVAIL = "REG_LATE";
  // ccv_exb_mlc_rsp, receiving end (exb -> mlc)
  localparam bit CR_EXB_MLC_RSP_FLOPPED = 1'b0;
  localparam int CR_EXB_MLC_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
