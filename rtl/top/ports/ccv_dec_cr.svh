// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// The channel ends of ccv_dec, for the common credit ends
// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,
// AVAIL, from params/links.json and the schema. Included in the block's
// body; the checkers and the C++ skeleton read the same entries.
  // ccv_fet_dec_instr, receiving end (fet -> dec)
  localparam bit CR_FET_DEC_INSTR_FLOPPED = 1'b0;
  localparam int CR_FET_DEC_INSTR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  // ccv_dec_ooe_uop, sending end (dec -> ooe)
  localparam bit CR_DEC_OOE_UOP_FLOPPED = 1'b0;
  localparam int CR_DEC_OOE_UOP_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH + 0;
  localparam CR_DEC_OOE_UOP_AVAIL = "REG_LATE";
