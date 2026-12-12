// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_dcu, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_miu_dcu_req, receiving end (miu -> dcu)
  localparam bit CR_MIU_DCU_REQ_FLOPPED = 1'b0;
  localparam int CR_MIU_DCU_REQ_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_dcu_miu_rsp, sending end (dcu -> miu)
  localparam bit CR_DCU_MIU_RSP_FLOPPED = 1'b0;
  localparam int CR_DCU_MIU_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_DCU_MIU_RSP_AVAIL = "REG_LATE";
  // ccv_dcu_mlc_req, sending end (dcu -> mlc)
  localparam bit CR_DCU_MLC_REQ_FLOPPED = 1'b0;
  localparam int CR_DCU_MLC_REQ_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_DCU_MLC_REQ_AVAIL = "REG_LATE";
  // ccv_mlc_dcu_rsp, receiving end (mlc -> dcu)
  localparam bit CR_MLC_DCU_RSP_FLOPPED = 1'b0;
  localparam int CR_MLC_DCU_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_mlc_dcu_probe, receiving end (mlc -> dcu)
  localparam bit CR_MLC_DCU_PROBE_FLOPPED = 1'b0;
  localparam int CR_MLC_DCU_PROBE_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_dcu_mlc_probe_ack, sending end (dcu -> mlc)
  localparam bit CR_DCU_MLC_PROBE_ACK_FLOPPED = 1'b0;
  localparam int CR_DCU_MLC_PROBE_ACK_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_DCU_MLC_PROBE_ACK_AVAIL = "REG_LATE";
  // ccv_dcu_cru_err, sending end (dcu -> cru)
  localparam bit CR_DCU_CRU_ERR_FLOPPED = 1'b0;
  localparam int CR_DCU_CRU_ERR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_DCU_CRU_ERR_AVAIL = "REG_LATE";
  // ccv_cru_dcu_cfg, receiving end (cru -> dcu)
  localparam bit CR_CRU_DCU_CFG_FLOPPED = 1'b0;
  localparam int CR_CRU_DCU_CFG_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_dcu_cru_cfg_rsp, sending end (dcu -> cru)
  localparam bit CR_DCU_CRU_CFG_RSP_FLOPPED = 1'b0;
  localparam int CR_DCU_CRU_CFG_RSP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_DCU_CRU_CFG_RSP_AVAIL = "REG_LATE";
  // ccv_dcu_miu_fill_ntc, sending end (dcu -> miu)
  localparam bit CR_DCU_MIU_FILL_NTC_FLOPPED = 1'b0;
  localparam int CR_DCU_MIU_FILL_NTC_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_DCU_MIU_FILL_NTC_AVAIL = "REG_LATE";
  // ccv_dcu_miu_cred, sending end (dcu -> miu)
  localparam bit CR_DCU_MIU_CRED_FLOPPED = 1'b0;
  localparam int CR_DCU_MIU_CRED_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_DCU_MIU_CRED_AVAIL = "REG_LATE";
