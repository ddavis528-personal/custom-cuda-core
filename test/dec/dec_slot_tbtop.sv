//===-- dec_slot_tbtop.sv - dec_slot's bench top --------------------------===//
//
// Wraps rtl/dec/dec_slot.sv for test/dec/dec_slot_tb.cpp: the ports flat,
// and one head's uops through dec_fn.svh's dec_uop_of, the function dec_emit
// will call (D13 (4)), so the bench holds X's entry and E's siblings
// together to the model's buildUops. hsel picks the head (0 to 5); the
// bench sets it and evaluates, once per head, each cycle. Not a unit.
//===----------------------------------------------------------------------===//
`include "ccv_interfaces.svh"
`include "dec_types.svh"
module dec_slot_tbtop
  import ccv_ops_pkg::*;
(
  input  logic                        dec_core_clk,
  input  logic                        rst_n,
  input  logic                        kill_valid,
  input  logic [31:0]                 kill_warp_mask,
  input  logic [1:0]                  fv,
  input  ccv_fet_dec_instr_t          fp0,
  input  ccv_fet_dec_instr_t          fp1,
  input  logic [2:0]                  pop_i,
  output logic [1:0]                  fcr,
  output logic [3:0]                  hcnt,
  output logic                        ne,
  input  logic [2:0]                  hsel,
  output logic [2:0]                  hkind,
  output logic [4:0]                  hn,
  output ccv_dec_ooe_uop_t [15:0]     huop
);
  `include "dec_fn.svh"
  localparam int WE = $bits(dec_entry_t);
  logic [6*WE-1:0] head;
  dec_slot u_slot (
    .dec_core_clk, .rst_n, .kill_valid, .kill_warp_mask, .fv, .fp0, .fp1, .pop_i,
    .fcr, .head_cd02h(head), .hcnt_cd02h(hcnt), .ne_cd02h(ne)
  );
  dec_entry_t h;
  assign h = head[hsel*WE +: WE];
  assign hkind = h.kind;
  assign hn = h.n;
  for (genvar k = 0; k < 16; k++) begin : g_u
    assign huop[k] = dec_uop_of(h, 4'(k));
  end
endmodule
