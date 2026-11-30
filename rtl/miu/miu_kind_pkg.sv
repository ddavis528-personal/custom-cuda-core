// The kinds of an MQ-sourced lookup (MI-55, MA's answer at MA rev 235).
// Kind is MIU-internal: ccv_miu_dcu_req carries none, and miu_a2 turns it
// into coh_op, exclusive_req, size and the mask. Defined here once; miu_pass,
// the MQ requester and miu_a2 read it, never a module's own copy. The
// walker's read is all ones.
package miu_kind_pkg;

  /* verilator lint_off UNUSEDPARAM */
  localparam int unsigned KIND_W = 3;
  localparam logic [KIND_W-1:0] K_LATER  = 3'd0;   // a memop's later pass (lost at A2 or its bank)
  localparam logic [KIND_W-1:0] K_FILL   = 3'd1;   // a window fill
  localparam logic [KIND_W-1:0] K_DRAIN  = 3'd2;   // a store's drain
  localparam logic [KIND_W-1:0] K_RMW    = 3'd3;   // a st.pred drain's read-modify-write
  localparam logic [KIND_W-1:0] K_ATOM1  = 3'd4;   // an atomic's A1
  localparam logic [KIND_W-1:0] K_ATOM3  = 3'd5;   // an atomic's A3
  // 3'd6 is unused.
  localparam logic [KIND_W-1:0] K_WALK   = 3'd7;   // the walker's read
  /* verilator lint_on UNUSEDPARAM */

endpackage
