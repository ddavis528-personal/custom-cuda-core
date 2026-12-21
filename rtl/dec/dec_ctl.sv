//===-- dec_ctl.sv - DEC's kill ack, outbound wake and quiesced ------------===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (4) and (9), as DEC
// rev 92 rules them (FA rev 178, re:EI-44).
//
// D13 step 4 (DEC rev 92, FA rev 178, on EI-44). On dec_core_clk; ccv_dec
// holds the gate, the CSR header, the inbound wake flop and the kill
// detector (kvq: kill_valid's flop; keq: the epoch flopped under it, held
// to the next kill, this module's kept copy).
//
// CONTENTS.
//   - kc: this module's own flop of kvq, written every cycle: the clear's
//     cycle, t+2 from kill_valid, and the counter's only enable term from
//     the kill (CG-5).
//   - the ack counter ka: loaded at kc with LAT + 1, counted down, as each
//     dec_slot's copy is (dec_slot's ka; the bench holds them equal,
//     dec_ctl_ka_copy). The ack is set as ka reaches 2, so it is high from
//     the cycle ka is 1, the cycle each dec_slot drops its held mask:
//     kill_valid + 3 + LAT, the model's ack_at (sim/dec/dec_core.cpp).
//   - kill_ack and kill_ack_epoch: a level and its epoch, each with its
//     kept copy (NGD-7 for the ack, read by its own hold), set together and
//     held until the next clear. The epoch takes keq at every enabled edge:
//     keq holds the kill's epoch from t+2 to the next kill, so at the
//     count's last edge, ka at 1, it is the epoch the ack answers. A kill
//     drops the ack at its clear (kc, t+2), not at t+1 as the model's does:
//     the stale level carries the old epoch, which RAU does not count
//     (ccv_kill_ack's SHAPE).
//   - the outbound wake (ccv_dec_ooe_uop's): ccv_dec's inbound wake flop
//     (wkq) or any dec_slot nonempty, flopped, with its port copy.
//   - quiesced: a flop, low from the cycle after anything lands (fv, the
//     leads on the wire), while any dec_slot or dec_emit is busy (dec_emit's
//     busy includes a link credit not yet home: a credit returned while
//     the gate is shut would be lost), through the kill (kvq, kc, ka) and
//     while either wake is high. It goes to ccv_dec's gate and to the CSR
//     header's idle.
//
// Clock gating. ka, both ack flops and both epoch registers are one gate
// (2 + 2 + 2 * WEP = 10 flops), enabled by the reset, the clear or a
// running count: on only for LAT + 2 cycles a kill. kc, the wake pair and
// quiesced are written every cycle (4), with the reset's two flops, within
// the module's allowance.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dec_core_clk
`define CCV_RST rst_r02h
module dec_ctl #(
  parameter  int NT  = 4,                               // dec_slots
  parameter  int NI  = 2 * NT,                          // fet_dec slots
  parameter  int LAT = ccv_params_pkg::CCV_LAT_HOP,     // FET's sends in flight after the clear
  localparam int WEP = ccv_prov_pkg::CCV_P_W_FETCH_EPOCH
) (
  input  logic           dec_core_clk,
  input  logic           rst_n,
  input  logic           kvq,         // ccv_dec's kill_valid flop (t+1)
  input  logic [WEP-1:0] keq,         // ccv_dec's epoch flop (t+2, held), this module's copy
  input  logic           wkq,         // ccv_dec's flop of fet_dec_instr_wake
  input  logic [NI-1:0]  fv,          // the fet_dec valids, on the wire (the leads)
  input  logic [NT-1:0]  ne,          // each dec_slot nonempty (ne_cd02h)
  input  logic [NT-1:0]  bz,          // each dec_slot busy (bz_cd02h)
  input  logic           ebz,         // dec_emit busy (ebz_cd03h)
  output logic           kill_ack,
  output logic [WEP-1:0] kill_ack_epoch,
  output logic           uop_wake,
  output logic           quiesced
);
  if (LAT < 1) begin : g_lat
    $error("dec_ctl: the ack is set a cycle ahead (ka at 2), so LAT is at least 1");
  end

  // ---- Reset (RST-1: two stages) ----------------------------------------
  logic rst_cr01h_n;
  (* keep *) logic rstd_cr02h_n;
  always_ff @(posedge dec_core_clk) begin
    rst_cr01h_n  <= rst_n;
    rstd_cr02h_n <= rst_cr01h_n;
  end
  logic rst_r02h;
  assign rst_r02h = !rstd_cr02h_n;

  // ---- The clear: this module's own flop of kvq (written every cycle) ---
  logic kc_cd00h;
  always_ff @(posedge dec_core_clk) kc_cd00h <= !rst_r02h && kvq;

  // ---- The ack counter, the ack and its epoch: one gate -----------------
  localparam int KAW = $clog2(LAT + 2);
  logic [KAW-1:0] ka_cd00h;
  (* keep *) logic ack_cd00h;          // the held level, read here
  (* keep *) logic ackp_cd00h;         // its port copy (NGD-7)
  (* keep *) logic [WEP-1:0] ke_cd00h; // the epoch and its port copy (kept copies, DEC
  (* keep *) logic [WEP-1:0] kep_cd00h;//   rev 92 (1)): ccv_dec's keq at every enabled edge
  logic ka_en_cd00h;
  assign ka_en_cd00h = rst_r02h | kc_cd00h | (ka_cd00h != '0);
  logic set_cd00h;                     // the ack rises next cycle
  assign set_cd00h = !kc_cd00h && ka_cd00h == KAW'(2);
  logic ackd_cd00h;
  assign ackd_cd00h = !rst_r02h && !kc_cd00h && (ack_cd00h || set_cd00h);
  always_ff @(posedge dec_core_clk) begin
    if (ka_en_cd00h) begin
      ka_cd00h   <= rst_r02h ? '0 : kc_cd00h ? KAW'(LAT + 1) : ka_cd00h - KAW'(1);
      ack_cd00h  <= ackd_cd00h;
      ackp_cd00h <= ackd_cd00h;
      ke_cd00h   <= rst_r02h ? '0 : keq;
      kep_cd00h  <= rst_r02h ? '0 : keq;
    end
  end
  assign kill_ack = ackp_cd00h;
  assign kill_ack_epoch = kep_cd00h;
  `CCV_ASSERT(dec_ctl_ack_copy, ack_cd00h == ackp_cd00h && ke_cd00h == kep_cd00h)

  // ---- The outbound wake (written every cycle) --------------------------
  (* keep *) logic wo_cd00h;           // read by quiesced
  (* keep *) logic wop_cd00h;          // its port copy (NGD-7)
  always_ff @(posedge dec_core_clk) begin
    wo_cd00h  <= !rst_r02h && (wkq || ne != '0);
    wop_cd00h <= !rst_r02h && (wkq || ne != '0);
  end
  assign uop_wake = wop_cd00h;

  // ---- Quiesced (written every cycle) -----------------------------------
  logic q_cd00h;
  always_ff @(posedge dec_core_clk) begin
    q_cd00h <= !rst_r02h && fv == '0 && bz == '0 && !ebz && !kvq && !kc_cd00h &&
               ka_cd00h == '0 && !wkq && !wo_cd00h;
  end
  assign quiesced = q_cd00h;

endmodule
`undef CCV_CLK
`undef CCV_RST
