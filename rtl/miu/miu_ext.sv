//===-- miu_ext.sv - MIU R2: one data slot's lane octet of load_data -------===//
//
// Spec: CCV per-block architecture specs, MIU tab, "MA's Phase 2" (rev 311):
//       the module partition's miu_ext row (16, data slot s x lane octet u,
//       R2: 8 lanes' word select over F lines, byte align, sized fill;
//       flops 8 lanes of load_data, about 260), the stage table's R2 row
//       (a 128:1 word select a lane, the byte align and O-80's sized fill,
//       25 NGD) and Port NGD budgets (miu_ext read_data inputs at arrival 1:
//       read_data's fanout to 16 instances; MIU outputs straight from flops).
//
// One instance per data slot s and octet u of its lanes (lanes 8u .. 8u+7).
// At R2 (tag 13) every rsp slot's read_data is held in miu_rcap's capture
// (rd, its flops), and miu_rsp's R1 flops name, per lane of slot s, its
// line select (the rsp slot that holds its line: a + l/(32/F) for a first
// pass, the pass's lookup slot for a pass) and its lane map (address [6:0]:
// word [6:2] of the line, byte [1:0] of the word); and, per slot, the
// memop's chwidth (dw) and {xfer_size, xfer_signed} (xz). Per lane:
//   - the word: a 128:1 select over the NS lines' 32 words, by {line, word};
//   - the byte align: byte 0 is the word's byte [1:0], byte 1 its byte 1
//     or 3 (a halfword at byte 2), bytes 2 and 3 its own (a word load is
//     aligned: F-ALIGN, miu_agu8);
//   - O-80's sized fill: a nonzero xfer_size sets the transfer (1 or 2
//     bytes), zero takes the element's span (chwidth: 4, 2 or 1 bytes); a
//     transfer under 4 bytes is filled above it with its top bit when
//     xfer_signed, else with zeros;
//   - then held to the element's width (chwidth 32, 16, 8 or 4 bits).
// This is the MIU model's dataMsg() (sim/miu/miu_block.cpp), lane by lane;
// test/miu/ext_tb.cpp holds the module to it.
//
// load_data is flopped here at 14 (launch H+8) and leaves straight from the
// flops (out 0); miu_out sends it under the slot's data valid. The flops'
// enable is this module's own flop (CG-5): a response landed on some rsp
// slot a cycle before (miu_rcap's rv, R1 = 12, flopped here at 13), which
// is when every capture and select above is new. The payload is guarded
// (read only under miu_out's valid), so it holds nothing of its own.
//
// Not here yet: ld.pred's word (TI-36's pred_result: lane 0's element from
// its own map) comes with the predicate transfer's slice, as in miu_rsp.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_ext #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,          // rsp slots, 4
  parameter  int NU = 8,                                       // lanes an instance
  parameter  int WD = ccv_params_pkg::CCV_W_DATA,              // a line, 1024
  localparam int CW = ccv_params_pkg::CCV_W_CHWIDTH,
  localparam int SB = (NS > 1) ? $clog2(NS) : 1,
  localparam int LB = 7,                                       // a lane's map: address [6:0]
  localparam int XW = SB + LB,                                 // a lane's select
  localparam int NW = WD / 32                                  // a line's words, 32
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  // miu_rcap's R1 valids (each rsp slot's, from its flops): the lead.
  input  logic [NS-1:0]      rv_cm12h,
  // miu_rcap's captures, every rsp slot's read_data (arrival 1).
  input  logic [NS*WD-1:0]   rd_cm13h,
  // miu_rsp's R1 flops for slot s: each of the octet's lanes' select
  // {rsp slot, address [6:0]}, the memop's chwidth and {xfer_size,
  // xfer_signed}.
  input  logic [NU*XW-1:0]   xs_cm13h,
  input  logic [CW-1:0]      dw_cm13h,
  input  logic [2:0]         xz_cm13h,
  // load_data, the octet's lanes (lane 8u + i at [32i +: 32]).
  output logic [NU*32-1:0]   ld_cm14h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- 13: the lead, a response landed a cycle ago -------------------------
  logic e_q_cm13h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) e_q_cm13h <= 1'b0;
    else          e_q_cm13h <= |rv_cm12h;
  end

  // ---- 13: the transfer, per slot ------------------------------------------
  // one: a one-byte transfer; four: a four-byte one (else two bytes).
  // mk: the element's width mask (chwidth 0 = 32, 1 = 16, 2 = 8, 3 = 4 bits).
  logic        one_cm13h, four_cm13h, sg_cm13h;
  logic [31:0] mk_cm13h;
  always_comb begin
    one_cm13h  = (xz_cm13h[2:1] == 2'd1) ||
                 (xz_cm13h[2:1] != 2'd2 && xz_cm13h[2:1] != 2'd1 && dw_cm13h[1]);
    four_cm13h = (xz_cm13h[2:1] != 2'd2 && xz_cm13h[2:1] != 2'd1 && dw_cm13h == '0);
    sg_cm13h   = xz_cm13h[0];
    mk_cm13h   = dw_cm13h == 2'd0 ? 32'hffff_ffff : dw_cm13h == 2'd1 ? 32'h0000_ffff :
                 dw_cm13h == 2'd2 ? 32'h0000_00ff : 32'h0000_000f;
  end

  // ---- 13: per lane, the word, the align, the fill -------------------------
  // The word is the deep part (a 128:1 select); everything after it is one
  // AND-OR on selects made early from the lane map, chwidth and xz:
  //   - byte 0 is word byte [1:0]; byte 1 word byte 1 or 3 (a halfword at
  //     byte 2), or the fill for a one-byte transfer; bytes 2 and 3 the
  //     word's own for a four-byte transfer, else the fill;
  //   - the fill is the transfer's top bit when signed: word bit 8q + 7 for
  //     q = {address [1], address [0] or a two-byte transfer};
  //   - chwidth's mask folded into every select.
  logic [NU*32-1:0] ld_d_cm13h;
  always_comb
    for (int i = 0; i < NU; i++) begin
      logic [XW-1:0] x;
      logic [31:0]   w, o;
      logic [3:0]    s0;          // byte 0's source byte, one-hot
      logic [1:0]    s1;          // byte 1's: word byte 1 or 3
      logic [3:0]    sq;          // the fill's source byte, one-hot
      logic          sb, f1, f23;
      x = xs_cm13h[i*XW +: XW];
      // The word: {line, word} one-hot over NS x 32, an AND-OR.
      w = '0;
      for (int k = 0; k < NS; k++)
        for (int j = 0; j < NW; j++)
          w = w | ({32{x[XW-1:LB] == SB'(k) && x[LB-1:2] == 5'(j)}} & rd_cm13h[k*WD + j*32 +: 32]);
      // The selects, early.
      for (int q = 0; q < 4; q++) begin
        s0[q] = x[1:0] == 2'(q);
        sq[q] = {x[1], x[0] || !one_cm13h} == 2'(q);
      end
      s1  = {!one_cm13h && x[1], !one_cm13h && !x[1]};
      f1  = one_cm13h && sg_cm13h;
      f23 = !four_cm13h && sg_cm13h;
      // The fill's bit, then each byte.
      sb = 1'b0;
      for (int q = 0; q < 4; q++) sb = sb | (sq[q] && w[8*q + 7]);
      o[7:0] = '0;
      for (int q = 0; q < 4; q++) o[7:0] = o[7:0] | ({8{s0[q]}} & w[8*q +: 8]);
      o[15:8]  = ({8{s1[0]}} & w[15:8]) | ({8{s1[1]}} & w[31:24]) | {8{f1 && sb}};
      o[31:16] = ({16{four_cm13h}} & w[31:16]) | {16{f23 && sb}};
      ld_d_cm13h[i*32 +: 32] = o & mk_cm13h;
    end

  // ---- 14: load_data, under the lead ----------------------------------------
  logic ld_en_cm13h;
  assign ld_en_cm13h = e_q_cm13h;
  logic [NU*32-1:0] ld_q_cm14h;
  always_ff @(posedge miu_core_clk) begin
    if (ld_en_cm13h) ld_q_cm14h <= ld_d_cm13h;
  end
  assign ld_cm14h = ld_q_cm14h;

endmodule
`undef CCV_CLK
`undef CCV_RST
