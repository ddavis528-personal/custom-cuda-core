//===-- ooe_conf.svh - an RS entry's confirmation, written once ---------===//
//
// Spec: OA-644 (re:OI-360), top piece (c). An RS entry is confirmed, and
// freed with its ROB entry's completion, in the cycle it is issued, its
// row has emptied, and its result is final (ooe_wake's fin) or it writes
// nothing any entry may wake on. ooe_rs frees on ooe_conf; ooe_rename
// counts the same confirmations into its RS credit counters in their cycle
// (TI-19, ren_credit 2) from ooe_rs's cn (issued, empty, no product) and cy
// (issued, empty, a product) and the same fin, as ooe_conf(cn | cy, 1, fin,
// cy), which ooe_rs asserts equal to its own (prompt_is_conf). Any later term
// in the free goes through here, or into ooe_rs's late counts; never into
// one module alone.
//===----------------------------------------------------------------------===//
`ifndef OOE_CONF_SVH
`define OOE_CONF_SVH
function automatic logic ooe_conf(input logic iss, input logic emp, input logic fin, input logic prod);
  ooe_conf = iss && emp && (fin || !prod);
endfunction
`endif
