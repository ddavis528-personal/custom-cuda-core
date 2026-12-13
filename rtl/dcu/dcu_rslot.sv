//===-- dcu_rslot.sv - DCU response slot: one ccv_dcu_miu_rsp slot's route --===//
//
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab, rev 216: the module partition's dcu_rslot row, the
//       hit pipeline's H+6 (D4) and H+7 (D5) rows, the fill path's F+3 and
//       F+4 rows, "Answer slots" (the route grows from 8:1 to 12:1), and the
//       port NGD budget rows D1 and D2); MA rev 498 on DI-178, (3)(v): the
//       route gains a dcu_bstm source, 20:1).
//
// One instance per slot of ccv_dcu_miu_rsp (CCV_DCACHE_LOOKUPS, 4). At D4
// the slot's valid launches from dcu_rarb's flop, with lead_req_id (also
// dcu_rarb's); here, in the same cycle, the slot's source, one hot from
// dcu_rarb's flop (the 8 banks, the 4 fill buffers, then the 8 banks'
// dcu_bstm), routes into the payload flops, which launch at D5:
//
//   a bank:         read_data and check_bits from dcu_bdat's flop behind the
//                   macro (8 code words, {check, data} each: the stored check
//                   bits, so MIU's R2 finds what the array holds), hit 1,
//                   mlc_miss 0;
//   a fill buffer:  its line and its encoded check bits (dcu_fill's flops),
//                   hit 0, mlc_miss the fill's (ccv_mlc_dcu_rsp.miss);
//   no source, an ack: a store's ack (sak, DI-189 (6), MA's ruling: dcu_bctl's
//                   ack lane through dcu_rarb, not a source here), hit 1,
//                   mlc_miss 0, read_data and check_bits zero (a valid code
//                   word; MIU reads no data of an ack, sim/miu/miu_block.cpp);
//   a bank's dcu_bstm: a CE's second answer (MA rev 498 (3)(v)): the park's
//                   re-read passes dcu_bstm's correct stage with no merge and
//                   no write, and its encode flop (bmd, {check, data} a word,
//                   the corrected line and its fresh check bits) routes here,
//                   hit 1, mlc_miss 0.
//
// req_id is the answer's, dcu_rarb's lead_req_id a cycle on. ownership_granted
// is 0 here for now. MA rev 458 sets it to 1 iff an exclusive request (an
// AtomRead) is answered on a line DCU holds exclusive, and the model does
// (sim/dcu/dcu_core.cpp, exclAnswer). This RTL has no line state in
// dcu_bctl yet: an AtomRead's owned-only hit is unbuilt. The bit rides
// dcu_bctl's carry here once it is (DI-151); MIU reads nothing from it yet.
// With no source (the slot idle) every field routes to zero.
//
// Clock gating (CG-5: every enable is this module's own flops). The payload
// (1,105 flops) sits behind a lead: dcu_rarb's flopped "this slot may carry
// an answer at D4" (sl, from its flops at D3, a superset of the valid),
// captured here (pl_q) and used as the payload's enable at D4. The
// assertion holds every valid to its lead. The lead's flop and the flopped
// reset are ungated, within the allowance.
//
// Depth: the source's fanout over the 1,105 routed bits (five inverter
// stages by the fanout rule, RA-33) and the 20:1 AND-OR (five): about 10 NGD
// from dcu_rarb's and dcu_bdat's flops (port budget rows D1, D2).
//
// Stage tags: D4 is 06 (the route, from the flops of D3's decision and the
// bank read's flop behind the macro, both 06 here), the payload 07.
//
// Controls (build): CCV_CTL_RSLOT_NO_LEAD, the payload gated on its own
// valid's flop of a cycle late (the lead dropped), and CCV_CTL_RSLOT_BSTM_RAW,
// a dcu_bstm source routed from its bank's flop behind the macro (the line
// as read, uncorrected): the bench must fail both.
//
// test/dcu/rslot_tb.cpp holds this module to a value model of the DCU
// model's response fields (sim/dcu/dcu_block.cpp, the rsp send).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_rslot #(
  parameter  int NBK   = ccv_params_pkg::CCV_DCU_BANKS,               // 8
  parameter  int NFB   = ccv_params_pkg::CCV_CREDIT_DEPTH,            // fill buffers, 4
  parameter  int WI    = ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU,           // req_id
  parameter  int LB    = 8 * ccv_prov_pkg::CCV_P_LINE_BYTES,          // line bits, 1024
  localparam int NW    = 8,                                           // code words a line
  localparam int KW    = LB / NW,                                     // 128
  localparam int R     = $clog2(KW + $clog2(KW) + 1) + 1,             // check bits a word, 9
  localparam int CWD   = KW + R,                                      // a stored code word, 137
  localparam int CW    = NW * R,                                      // check bits a line, 72
  localparam int NSRC  = NBK + NFB + NBK                              // 20
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // dcu_rarb, D3: this slot may carry an answer next cycle (its flops).
  input  logic                   sl_cc05h,
  // dcu_rarb, D4: the slot's valid and its source, one hot (banks, fill
  // buffers, then the banks' dcu_bstm), and the answer's req_id (its
  // lead_req_id).
  input  logic                   sv_cc06h,
  input  logic [NSRC-1:0]        ssel_cc06h,
  input  logic [WI-1:0]          srid_cc06h,
  // dcu_rarb, D4: the slot carries a store's ack (DI-189 (6)), with no
  // source.
  input  logic                   sak_cc06h,
  // dcu_bdat, per bank, D4: the flop behind the macro, word i at
  // [i*CWD +: CWD] = {check, data}.
  input  logic [NBK*NW*CWD-1:0]  bq_cc06h,
  // dcu_fill, per buffer: the line, its check bits (word w at [w*R +: R])
  // and the fill's mlc miss.
  input  logic [NFB*LB-1:0]      fdata_cc06h,
  input  logic [NFB*CW-1:0]      fchk_cc06h,
  input  logic [NFB-1:0]         fmiss_cc06h,
  // dcu_bstm, per bank: its encode flop (bmd), word i at [i*CWD +: CWD] =
  // {check, data}, a CE re-read's corrected line.
  input  logic [NBK*NW*CWD-1:0]  mq_cc06h,
  // ccv_dcu_miu_rsp's payload for this slot, D5.
  output logic [WI-1:0]          req_id_cc07h,
  output logic [LB-1:0]          read_data_cc07h,
  output logic                   hit_cc07h,
  output logic                   ownership_granted_cc07h,
  output logic                   mlc_miss_cc07h,
  output logic [CW-1:0]          check_bits_cc07h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- D3: the lead, captured -----------------------------------------------
  logic pl_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
`ifdef CCV_CTL_RSLOT_NO_LEAD
    pl_q_cc06h <= !rst_r01h && sv_cc06h;
`else
    pl_q_cc06h <= !rst_r01h && sl_cc05h;
`endif
  end

  // ---- D4: the route ----------------------------------------------------------
  logic [LB-1:0] rdat_cc06h;
  logic [CW-1:0] rchk_cc06h;
  logic          rhit_cc06h, rmiss_cc06h;
  always_comb begin
    rdat_cc06h  = '0;
    rchk_cc06h  = '0;
    rhit_cc06h  = sak_cc06h;
    rmiss_cc06h = 1'b0;
    for (int b = 0; b < NBK; b++) begin
      for (int w = 0; w < NW; w++) begin
        rdat_cc06h[w*KW +: KW] = rdat_cc06h[w*KW +: KW] |
            ({KW{ssel_cc06h[b]}} & bq_cc06h[(b*NW + w)*CWD +: KW]);
        rchk_cc06h[w*R +: R] = rchk_cc06h[w*R +: R] |
            ({R{ssel_cc06h[b]}} & bq_cc06h[(b*NW + w)*CWD + KW +: R]);
      end
      rhit_cc06h = rhit_cc06h | ssel_cc06h[b];
    end
    for (int f = 0; f < NFB; f++) begin
      rdat_cc06h  = rdat_cc06h | ({LB{ssel_cc06h[NBK + f]}} & fdata_cc06h[f*LB +: LB]);
      rchk_cc06h  = rchk_cc06h | ({CW{ssel_cc06h[NBK + f]}} & fchk_cc06h[f*CW +: CW]);
      rmiss_cc06h = rmiss_cc06h | (ssel_cc06h[NBK + f] & fmiss_cc06h[f]);
    end
    for (int b = 0; b < NBK; b++) begin
      for (int w = 0; w < NW; w++) begin
`ifdef CCV_CTL_RSLOT_BSTM_RAW
        rdat_cc06h[w*KW +: KW] = rdat_cc06h[w*KW +: KW] |
            ({KW{ssel_cc06h[NBK + NFB + b]}} & bq_cc06h[(b*NW + w)*CWD +: KW]);
        rchk_cc06h[w*R +: R] = rchk_cc06h[w*R +: R] |
            ({R{ssel_cc06h[NBK + NFB + b]}} & bq_cc06h[(b*NW + w)*CWD + KW +: R]);
`else
        rdat_cc06h[w*KW +: KW] = rdat_cc06h[w*KW +: KW] |
            ({KW{ssel_cc06h[NBK + NFB + b]}} & mq_cc06h[(b*NW + w)*CWD +: KW]);
        rchk_cc06h[w*R +: R] = rchk_cc06h[w*R +: R] |
            ({R{ssel_cc06h[NBK + NFB + b]}} & mq_cc06h[(b*NW + w)*CWD + KW +: R]);
`endif
      end
      rhit_cc06h = rhit_cc06h | ssel_cc06h[NBK + NFB + b];
    end
  end

  // ---- D5: the payload --------------------------------------------------------
  logic [WI-1:0] rid_q_cc07h;
  logic [LB-1:0] dat_q_cc07h;
  logic [CW-1:0] chk_q_cc07h;
  logic          hit_q_cc07h, miss_q_cc07h;
  logic          p_en_cc06h;
  assign p_en_cc06h = pl_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (p_en_cc06h) begin
      rid_q_cc07h  <= srid_cc06h;
      dat_q_cc07h  <= rdat_cc06h;
      chk_q_cc07h  <= rchk_cc06h;
      hit_q_cc07h  <= rhit_cc06h;
      miss_q_cc07h <= rmiss_cc06h;
    end
  end
  assign req_id_cc07h            = rid_q_cc07h;
  assign read_data_cc07h         = dat_q_cc07h;
  assign check_bits_cc07h        = chk_q_cc07h;
  assign hit_cc07h               = hit_q_cc07h;
  assign mlc_miss_cc07h          = miss_q_cc07h;
  assign ownership_granted_cc07h = 1'b0;

  // ---- CHECKs -------------------------------------------------------------
  // Every valid has its lead; a valid has one source and no source routes
  // without one.
  // (Left out of the control build, whose fault it is: the bench must
  // catch that one by the payload.)
`ifndef CCV_CTL_RSLOT_NO_LEAD
  `CCV_ASSERT(rslot_lead, !sv_cc06h || pl_q_cc06h)
`endif
  `CCV_ASSERT(rslot_one_source, sv_cc06h ? $onehot({sak_cc06h, ssel_cc06h}) : {sak_cc06h, ssel_cc06h} == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
