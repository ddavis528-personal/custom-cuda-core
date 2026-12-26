//===-- dec_ctl.sv - DEC's outbound wake and quiesced ----------------------===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (4) and (9), as DEC
// rev 96 rules them (FA rev 181, re:EI-47).
//
// D13 step 4 (DEC rev 92, FA rev 178, on EI-44; DEC rev 96, FA rev 181, on
// EI-47). On dec_core_clk; ccv_dec holds the gate, the CSR header, the
// inbound wake flop, the kill detector (kvq: kill_valid's flop) and, since
// DEC rev 96 (P), the kill's ack: its counter (ka, counted from kvq), the
// ack level and its epoch, on core_clk, the ack dropped by kill_valid in its
// D, so it is low from kill_valid + 1 as the model's is.
//
// CONTENTS.
//   - the outbound wake (ccv_dec_ooe_uop's): ccv_dec's inbound wake flop
//     (wkq) or any dec_slot nonempty, flopped, with its port copy.
//   - quiesced: a flop, low from the cycle after anything lands (fv, the
//     leads on the wire), while any dec_slot or dec_emit is busy (dec_emit's
//     busy includes a link credit not yet home: a credit returned while
//     the gate is shut would be lost), through the kill (kvq, then ccv_dec's
//     ack counter, its kept copy kac, read here as data, never as an
//     enable: DEC rev 96) and while either wake is high. It goes to
//     ccv_dec's gate and to the CSR header's idle.
//
// Clock gating. The reset's two flops, the wake pair and quiesced, 5, are
// written every cycle, within the module's allowance of fewer than 8.
//===----------------------------------------------------------------------===//
module dec_ctl #(
  parameter  int NT  = 4,                               // dec_slots
  parameter  int NI  = 2 * NT,                          // fet_dec slots
  parameter  int KAW = 3                                // ccv_dec's ack counter
) (
  input  logic           dec_core_clk,
  input  logic           rst_n,
  input  logic           kvq_cd01h,         // ccv_dec's kill_valid flop (t+1)
  input  logic [KAW-1:0] kac_cd02h,         // ccv_dec's ack counter, this module's kept copy
  input  logic           wkq_cd01h,         // ccv_dec's flop of fet_dec_instr_wake
  input  logic [NI-1:0]  fv_cd00h,          // the fet_dec valids, on the wire (the leads)
  input  logic [NT-1:0]  ne_cd02h,          // each dec_slot nonempty
  input  logic [NT-1:0]  bz_cd02h,          // each dec_slot busy
  input  logic           ebz_cd03h,         // dec_emit busy
  output logic           uop_wake_cd03h,
  output logic           quiesced_cd04h
);
  // ---- Reset (RST-1: two stages) ----------------------------------------
  logic rst_cr01h_n;
  (* keep *) logic rstd_cr02h_n;
  always_ff @(posedge dec_core_clk) begin
    rst_cr01h_n  <= rst_n;
    rstd_cr02h_n <= rst_cr01h_n;
  end
  logic rst_r02h;
  assign rst_r02h = !rstd_cr02h_n;

  // ---- The outbound wake (written every cycle) --------------------------
  (* keep *) logic wo_cd03h;           // read by quiesced
  (* keep *) logic wop_cd03h;          // its port copy (NGD-7)
  always_ff @(posedge dec_core_clk) begin
    wo_cd03h  <= !rst_r02h && (wkq_cd01h || ne_cd02h != '0);
    wop_cd03h <= !rst_r02h && (wkq_cd01h || ne_cd02h != '0);
  end
  assign uop_wake_cd03h = wop_cd03h;

  // ---- Quiesced (written every cycle) -----------------------------------
  // HELD: whether quiesced waits for what the slots and E hold. The
  // gated-occupancy control (CCV_MUT_DEC_QUIESCE_HELD, DEC rev 98) clears
  // it, so the gate can shut on a held entry and dec_gated_empty fails.
`ifndef CCV_MUT_DEC_QUIESCE_HELD
  localparam bit HELD = 1'b1;
`else
  localparam bit HELD = 1'b0;
`endif
  logic q_cd04h;
  always_ff @(posedge dec_core_clk) begin
    q_cd04h <= !rst_r02h && fv_cd00h == '0 && !kvq_cd01h && kac_cd02h == '0 && !wkq_cd01h &&
               (!HELD || (bz_cd02h == '0 && !ebz_cd03h && !wo_cd03h));
  end
  assign quiesced_cd04h = q_cd04h;

endmodule
