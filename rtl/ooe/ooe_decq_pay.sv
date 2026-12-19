//===-- ooe_decq_pay.sv - OOE decode queue: one slice of the payload -------===//
//
// Spec: OA 670 ((C'), on OI-390 and IN-70's unit cap): ooe_decq's payload,
//       cut into field-aligned bit slices, an instance a slice. Each holds
//       its slice's staging (sp), its slice of the entry array, and its
//       slice of the heads' output register (hp_o); the parent block only
//       concatenates the slices' outputs. No cycle is added.
//
// A slice's bits are B of the payload's, its low HB the heads carry (the
// payload's head bits it holds), its low AB the admission bits the heads
// past the payloads carry (rename's fits, AB 0 if none are its), and with
// FF all of them are the fill's (the payload's top PF, OA-624): read once,
// from the array, the cycle after the take.
//
// Every steer is ooe_decq's: what decides which entry an arrival takes,
// which entry each head shows and which each fill lane reads lives there,
// and this slice reads each from a (* keep *) copy of the flop ooe_decq
// holds it in, its own copy, exported straight from that copy. So each
// payload bit here moves as ooe_decq's would, at the same edges:
// - the staged arrival of rank r writes the entry of rank r, at the edge
//   after its staging (gkv, rq and the staged ranks, sgf's GRK); an idle
//   entry's bits are cleared;
// - each slot's heads are its uops at positions tk + j, the entries' (by
//   the head mux's owners, positions and busy bits, own and hpb) and the
//   staged arrivals' (by the staged slot and from-it-on one-hots, sgf, and
//   the slot's count one-hot, coh), then picked by the take in transit
//   (tko) and the take arriving now (deq_k), as ooe_decq's valids are;
// - fill lane (s, l) reads the entry slot s holds at position l, by the
//   fill's own copy of the owners, positions and busy bits, which the FF
//   slice registers from ooe_decq's next state (fo_nx, fpb_nx) at
//   ooe_decq's edges: so the fill is a select from this slice's flops
//   alone (OI-396; NGD-5).
// The enables are this slice's own flops (CG-5): the staging and the array
// on its flop of DEC's arrival lead (enq_l) and its staged-arrival bit
// (sgv), the fill's positions and busy bits on those and its flops of the
// takes and flushes (ooe_decq's pb_en), the heads' register on rename's per-slot take-enable (deq_sel, as
// ooe_decq's was: its CG-5 waiver, OA's response OI-65) or its own flops
// of the slot's arrivals and flush. The payload is never reset: it is read
// only through ooe_decq's valids. The reset is flopped (RST-1).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK ooe_core_clk
`define CCV_RST rst_r01h
module ooe_decq_pay #(
  parameter int S = 4,     // tier-1 slots (ooe_decq's S)
  parameter int Q = 12,    // shared entries (ooe_decq's Q)
  parameter int D = 12,    // uops one slot may hold (ooe_decq's D)
  parameter int E = 6,     // arrivals a cycle (ooe_decq's E)
  parameter int R = 4,     // uops rename takes a cycle (ooe_decq's R)
  parameter int B = 16,    // the slice's payload bits
  parameter int HB = 16,   // of those, the low HB the heads carry (at least 1)
  parameter int AB = 0,    // of those, the low AB the heads past the payloads carry (rename's fits); 0 none
  parameter bit FF = 0,    // the slice's bits are the fill's: read once, from the array, after the take
  parameter int FXB = -1,  // the slice's bit holding final_exit, kept only on an exit (OI-437, OA 713); -1 none
  localparam int LS = $clog2(S),
  localparam int LD = $clog2(D),
  localparam int H  = 2 * R - 1,
  localparam int NA = H - R,
  localparam int NCAND = 3 * R - 1,
  localparam int ABW = AB > 0 ? AB : 1,
  localparam int FBW = FF ? B : 1,
  localparam int SGF = E * (1 + S + E + E)  // ooe_decq's staged fields: {GRK, GBO, GSO, GV}
) (
  input  logic               ooe_core_clk,
  input  logic               ooe_rst_r00h,
  input  logic               enq_l_cq00h,      // DEC's channel valid: uops arrive next cycle
  input  logic [E-1:0]       enq_v_cq01h,      // port k delivers a uop
  input  logic [E*LS-1:0]    enq_slot_cq01h,   // its slot
  input  logic [E*B-1:0]     enq_pay_cq01h,    // its payload's slice
  input  logic [E*3-1:0]     enq_ser_cq01h,    // its sched_attr serial, for the final_exit fold (FXB)
  input  logic [S*(R+1)-1:0] deq_k_cq01h,      // rename's take from each slot, one-hot
  input  logic [S-1:0]       deq_sel_cq01h,    // rename may take from slot s (its early enable)
  input  logic [S-1:0]       flush_cq01h,      // a squash drops each slot's uops
  // ooe_decq's flops, this slice's kept copies of them:
  input  logic [Q*LD+Q-1:0]  hpb_cq02h,        // the head mux's positions and busy bits (inverted)
  input  logic [Q*LS-1:0]    own_cq02h,        // the owners
  input  logic [Q*E-1:0]     rq_cq02h,         // each entry's rank for the staged arrivals
  input  logic [E-1:0]       gkv_cq02h,        // the staged arrivals that take their entries
  input  logic [SGF-1:0]     sgf_cq02h,        // the staged arrivals' valids, slot and from-it-on one-hots, ranks
  input  logic [S*(D+1)-1:0] coh_cq02h,        // each slot's count, one-hot
  input  logic [S*(R+1)-1:0] tko_cq02h,        // each slot's take in transit, one-hot
  input  logic [Q*LS-1:0]    fo_nx_cq02h,      // ooe_decq's owners, next state (FF)
  input  logic [Q*LD+Q-1:0]  fpb_nx_cq02h,     // and positions and busy bits (FF)
  output logic [S*R*HB-1:0]  head_pay_cq02h,   // the first R heads' bits, the slice's low HB
  output logic [S*NA*ABW-1:0] head_adm_cq02h,  // the rest's admission bits (AB)
  output logic [S*R*FBW-1:0] fill_cq02h        // the take's fill lanes (FF)
);

  localparam int GV = 0, GSO = E, GBO = GSO + E * S, GRK = GBO + E * E;

  // The reset, flopped before any use (RST-1).
  logic rst_r01h;
  always_ff @(posedge ooe_core_clk) rst_r01h <= ooe_rst_r00h;

  // The staging: the arrival lead's flop, the staged-arrival bit, and the
  // payloads by port (ooe_decq's enq_en, sgv and sp).
  logic          enq_en_cq01h;
  logic          sgv_cq02h, sg_en_cq01h;
  logic [E*B-1:0] sp_cq02h;
  assign sg_en_cq01h = enq_en_cq01h || sgv_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      enq_en_cq01h <= 1'b0;
      sgv_cq02h    <= 1'b0;
    end else begin
      enq_en_cq01h <= enq_l_cq00h;
      if (sg_en_cq01h) sgv_cq02h <= |enq_v_cq01h;
    end
  end
  // The final_exit fold (OI-436, OI-437; OA 712, OA 713): final_exit is
  // the warp's last exit only on an exit (serial 3, OA 711); on a
  // parked-idle wait (FA-30) it is cleared here, so the fill's fx, which
  // ooe_rob_w takes as the entry's, raises xr only on an exit's retire.
  logic [E*B-1:0] sp_d_cq01h;
  always_comb begin
    sp_d_cq01h = enq_pay_cq01h;
    if (FXB >= 0)
      for (int k = 0; k < E; k++)
        sp_d_cq01h[k * B + (FXB >= 0 ? FXB : 0)] = enq_pay_cq01h[k * B + (FXB >= 0 ? FXB : 0)] &&
                                                   enq_ser_cq01h[k * 3 +: 3] == 3'd3;
  end
  always_ff @(posedge ooe_core_clk)
    if (sg_en_cq01h) sp_cq02h <= sp_d_cq01h;

  // The array: the staged arrival of rank r writes the entry of rank r; an
  // idle entry's bits are cleared (ooe_decq's next_state, its payload).
  logic [Q*B-1:0] pa_cq02h, pa_nx_cq02h;
  logic           pl_en_cq01h;
  assign pl_en_cq01h = sgv_cq02h;
  always_comb
    for (int e = 0; e < Q; e++) begin
      pa_nx_cq02h[e * B +: B] = pa_cq02h[e * B +: B] & {B{!hpb_cq02h[Q * LD + e]}};
      for (int r = 0; r < E; r++)
        pa_nx_cq02h[e * B +: B] = pa_nx_cq02h[e * B +: B] |
          (sp_cq02h[r * B +: B] & {B{gkv_cq02h[r] && |(rq_cq02h[e * E +: E] & sgf_cq02h[GRK + r * E +: E])}});
    end
  always_ff @(posedge ooe_core_clk)
    if (pl_en_cq01h) pa_cq02h <= pa_nx_cq02h;

  // The heads (ooe_decq's ap, cp and hp_nx, this slice's bits): each slot's
  // uop at each position p < D, the entries' and the staged arrivals' (one
  // at most matches: an AND-OR); then candidate j is the one at tk + j,
  // by the take in transit (tko); then head i is candidate t + i, by the
  // take arriving now (deq_k).
  logic [S*D*HB-1:0] ap_cq02h;
  always_comb begin
    ap_cq02h = '0;
    for (int s = 0; s < S; s++)
      for (int q = 0; q < D; q++) begin
        for (int e = 0; e < Q; e++) begin
          logic m;
          m = !hpb_cq02h[Q * LD + e] && 32'(own_cq02h[e * LS +: LS]) == s && 32'(hpb_cq02h[e * LD +: LD]) == q;
          ap_cq02h[(s * D + q) * HB +: HB] = ap_cq02h[(s * D + q) * HB +: HB] | (pa_cq02h[e * B +: HB] & {HB{m}});
        end
        for (int r = 0; r < E; r++) begin
          logic m;
          m = 1'b0;
          for (int b = 0; b < E; b++)
            if (q + b + 1 < D + 1) m = m | (sgf_cq02h[GBO + r * E + b] && coh_cq02h[s * (D + 1) + q + b + 1]);
          m = m && sgf_cq02h[GV + r] && sgf_cq02h[GSO + r * S + s];
          ap_cq02h[(s * D + q) * HB +: HB] = ap_cq02h[(s * D + q) * HB +: HB] | (sp_cq02h[r * B +: HB] & {HB{m}});
        end
      end
  end
  logic [S*NCAND*HB-1:0] cp_cq02h;
  always_comb begin
    for (int k = 0; k < S * NCAND; k++) cp_cq02h[k * HB +: HB] = '0;
    for (int s = 0; s < S; s++)
      for (int j = 0; j < NCAND; j++)
        for (int t = 0; t < R + 1; t++)
          if (j + t < D) begin
            if (j < 2 * R) cp_cq02h[(s * NCAND + j) * HB +: HB] = cp_cq02h[(s * NCAND + j) * HB +: HB] |
                                                                   (ap_cq02h[(s * D + j + t) * HB +: HB] & {HB{tko_cq02h[s * (R + 1) + t]}});
            else if (AB > 0) cp_cq02h[(s * NCAND + j) * HB +: ABW] = cp_cq02h[(s * NCAND + j) * HB +: ABW] |
                                                                   (ap_cq02h[(s * D + j + t) * HB +: ABW] & {ABW{tko_cq02h[s * (R + 1) + t]}});
          end
  end
  function automatic logic [HB-1:0] ohsel_p(input logic [(R+1)*HB-1:0] c, input logic [R:0] k);
    ohsel_p = '0;
    for (int t = 0; t < R + 1; t++) ohsel_p = ohsel_p | (c[t * HB +: HB] & {HB{k[t]}});
  endfunction
  function automatic logic [ABW-1:0] ohsel_a(input logic [(R+1)*ABW-1:0] c, input logic [R:0] k);
    ohsel_a = '0;
    for (int t = 0; t < R + 1; t++) ohsel_a = ohsel_a | (c[t * ABW +: ABW] & {ABW{k[t]}});
  endfunction
  logic [S*R*HB-1:0]   hp_nx_cq01h;
  logic [S*NA*ABW-1:0] ha_nx_cq01h;
  always_comb begin
    hp_nx_cq01h = '0;
    ha_nx_cq01h = '0;
    for (int s = 0; s < S; s++)
      for (int i = 0; i < H; i++)
        if (i < R) begin
          logic [(R+1)*HB-1:0] cc;
          for (int t = 0; t < R + 1; t++) cc[t * HB +: HB] = cp_cq02h[(s * NCAND + t + i) * HB +: HB];
          hp_nx_cq01h[(s * R + i) * HB +: HB] = ohsel_p(cc, deq_k_cq01h[s * (R + 1) +: R + 1]);
        end else if (AB > 0) begin
          logic [(R+1)*ABW-1:0] cc;
          for (int t = 0; t < R + 1; t++) cc[t * ABW +: ABW] = cp_cq02h[(s * NCAND + t + i) * HB +: ABW];
          ha_nx_cq01h[(s * NA + i - R) * ABW +: ABW] = ohsel_a(cc, deq_k_cq01h[s * (R + 1) +: R + 1]);
        end
  end

  // The heads' register, a group a slot, clocked as ooe_decq's was: on
  // rename's take-enable for the slot, its arrivals at the last edge or
  // its flush registered (this slice's own flops of them).
  logic [S-1:0] enq_s_cq01h;
  always_comb begin
    enq_s_cq01h = '0;
    for (int k = 0; k < E; k++) if (enq_v_cq01h[k]) enq_s_cq01h[enq_slot_cq01h[k * LS +: LS]] = 1'b1;
  end
  logic [S-1:0] arr_q_cq02h, fl_q_cq02h, pay_en_cq01h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      arr_q_cq02h <= '0;
      fl_q_cq02h  <= '0;
    end else begin
      arr_q_cq02h <= enq_s_cq01h;
      fl_q_cq02h  <= flush_cq01h;
    end
  end
  // Rename took from slot s at this edge (ooe_decq's deq_s).
  logic [S-1:0] deq_s_cq01h;
  always_comb
    for (int s = 0; s < S; s++) deq_s_cq01h[s] = !deq_k_cq01h[s * (R + 1)];
  always_comb
    for (int s = 0; s < S; s++)
      pay_en_cq01h[s] = deq_sel_cq01h[s] || arr_q_cq02h[s] || fl_q_cq02h[s];
  logic [S*R*HB-1:0]   hp_o_cq02h;
  logic [S*NA*ABW-1:0] ha_o_cq02h;
  for (genvar s = 0; s < S; s++) begin : g_out
    // The payloads: read only through their valids, so un-reset.
    always_ff @(posedge ooe_core_clk)
      if (pay_en_cq01h[s]) hp_o_cq02h[s * R * HB +: R * HB] <= hp_nx_cq01h[s * R * HB +: R * HB];
    if (AB > 0) begin : g_adm
      always_ff @(posedge ooe_core_clk)
        if (pay_en_cq01h[s]) ha_o_cq02h[s * NA * ABW +: NA * ABW] <= ha_nx_cq01h[s * NA * ABW +: NA * ABW];
    end else begin : g_noadm
      assign ha_o_cq02h[s * NA * ABW +: NA * ABW] = '0;
    end
  end
  assign head_pay_cq02h = hp_o_cq02h;
  assign head_adm_cq02h = ha_o_cq02h;

  // The fill (OA-624): lane (s, l) reads the entry slot s holds at
  // position l, a Q:1 AND-OR from flops, one generate block a lane. The
  // owners, positions and busy bits it decodes are this slice's own copy
  // (OI-396), loaded at ooe_decq's edges: the owners with the payloads
  // (pl_en, sgv), the positions and busy bits on ooe_decq's pb_en, from
  // this slice's flops of the same terms, and reset with ooe_decq's.
  logic [S*R*Q-1:0] fm_cq02h;
  if (FF) begin : g_fill
    logic [S-1:0]      tkv_cq02h;
    logic              fpb_en_cq01h;
    logic [Q*LS-1:0]   fo_cq02h;
    logic [Q*LD+Q-1:0] fpb_cq02h;
    assign fpb_en_cq01h = sgv_cq02h || enq_en_cq01h || |tkv_cq02h || |fl_q_cq02h;
    always_ff @(posedge ooe_core_clk) begin
      if (rst_r01h) tkv_cq02h <= '0;
      else          tkv_cq02h <= deq_s_cq01h;
    end
    always_ff @(posedge ooe_core_clk)
      if (pl_en_cq01h) fo_cq02h <= fo_nx_cq02h;
    always_ff @(posedge ooe_core_clk) begin
      if (rst_r01h) fpb_cq02h <= '0;
      else if (fpb_en_cq01h) fpb_cq02h <= fpb_nx_cq02h;
    end
    for (genvar ge = 0; ge < Q; ge++) begin : g_fm
      for (genvar gk = 0; gk < S * R; gk++) begin : g_k
        assign fm_cq02h[gk * Q + ge] = fpb_cq02h[Q * LD + ge] && 32'(fo_cq02h[ge * LS +: LS]) == gk / R &&
                                       32'(fpb_cq02h[ge * LD +: LD]) == gk % R;
      end
    end
    for (genvar gk = 0; gk < S * R; gk++) begin : g_k
      logic [B-1:0] fa_cq02h;
      always_comb begin
        fa_cq02h = '0;
        for (int e = 0; e < Q; e++) fa_cq02h = fa_cq02h | (pa_cq02h[e * B +: B] & {B{fm_cq02h[gk * Q + e]}});
      end
      assign fill_cq02h[gk * B +: B] = fa_cq02h;
    end
  end else begin : g_nofill
    assign fm_cq02h   = '0;
    assign fill_cq02h = '0;
  end

  // -- Checks -------------------------------------------------------------
  // Each fill lane the take in transit covers (lane l of a take of more
  // than l uops), when its entry is found, keeps its bits through the next
  // edge: nothing writes them before they are read (OA-624 (b)).
  logic [S*R-1:0] fl_bad_cq02h;
  always_comb
    for (int s = 0; s < S; s++)
      for (int l = 0; l < R; l++) begin
        logic ln;
        ln = 1'b0;
        for (int t = l + 1; t < R + 1; t++) ln = ln | tko_cq02h[s * (R + 1) + t];
        fl_bad_cq02h[s * R + l] = 1'b0;
        for (int e = 0; e < Q; e++)
          if (ln && fm_cq02h[(s * R + l) * Q + e] && sgv_cq02h && pa_nx_cq02h[e * B +: B] != pa_cq02h[e * B +: B])
            fl_bad_cq02h[s * R + l] = 1'b1;
      end
  `CCV_ASSERT(fill_entry_kept, fl_bad_cq02h == '0)
  // No take from a slot while its flush is registered (ooe_decq's assertion
  // of the same name, on this slice's own flops: the CCV-L23 loop
  // u_dqpl/u_dqpf.flush_cq01h -> u_rob0 rests on it, OA 671).
  `CCV_ASSERT(no_deq_while_flushing, (deq_s_cq01h & fl_q_cq02h) == '0)
  `CCV_ASSERT_KNOWN(enq_v_known, enq_v_cq01h)
  `CCV_ASSERT_KNOWN(deq_sel_known, deq_sel_cq01h)
  `CCV_ASSERT_KNOWN(flush_known, flush_cq01h)
endmodule
`undef CCV_CLK
`undef CCV_RST
