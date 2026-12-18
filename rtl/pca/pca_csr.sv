//===-- pca_csr.sv - PCA's own counters, its CSR answer and its quiesced ----===//
//
// Spec: docs/design-snapshots/pca-spec.md (live: the per-block specs, PCA
//       tab), CSR: "PCA's own counters count saves, restores, ce and ue:
//       32-bit, saturating, cleared by a write"; params/csr_map.json's PCA
//       window (rev 2, TI-827): CNT_SAVES 0x24, CNT_RESTORES 0x28, CNT_CE
//       0x2C, CNT_UE 0x30, each wc; docs/clock-gate.md (quiesced);
//       docs/pca-rtl-partition.md (pca_csr).
//
// On the gated clock (pca_core_clk; CCV-L22: a sub-block never sees
// core_clk). The header (ccv_common_csr_hdr) hands every word from 4 on to
// ccv_common_err on core_clk, which answers words 4 to 8 (CE_COUNT,
// UE_COUNT, ERR_LOG, ERR_ROW, ERR_CTRL) and errs on every other word,
// changing nothing. Its answer comes here: for words 9 to 12 this module
// puts its own counter's value and no err in its place, and clears that
// counter on a write; any other word's answer goes up as u_err gave it.
//
// THE OWN WORDS (CW = 32 bits each, saturating at 2^32 - 1; any write
// clears one, its event in the clearing cycle lost; reset 0):
//   9  CNT_SAVES     each demotion done: pca_rau_mig_done, direction 0
//   10 CNT_RESTORES  each restore done, ue ones included: direction 1
//   11 CNT_CE        each corrected event, per instance, as u_err counts
//                    CE_COUNT: a cycle adds its popcount
//   12 CNT_UE        each uncorrectable event, the same
// A killed migration counts neither: pca_eng drops a killed migration's
// done (pca_core.cpp, "A done pending is dropped, never sent"), so every
// done sent is counted.
//
// THE CSR TURN (u_err's done, ers[0], in cycle X; own_v at X - 3 as
// u_err is built, a wake that holds the gate open through X + 3):
//   X     erd_cp04h takes the done (a lead capture, ungated)
//   X+1   the response, under erd: data, err and the clear's one-hot from
//         own_req (held by the header until its next own_v) and u_err's
//         held answer; done_cp05h, a cycle (own_done)
//   X+2   a write's counter is cleared (done & clw)
// The response is held until the next done, and so until the next own_v.
//
// THE EVENTS. The done: pca_eng's dov at C and its payload's direction at
// C+1 (the lead-valid form), counted at C+1's end. The ECC events: u_err's
// form (a lead at t, each instance's flag and ue at t+1), the nets u_err
// reads, so CNT_CE and CE_COUNT count alike but for the width and a clear;
// the popcount is flopped before the add (logic depth).
//
// QUIESCED. ccv_common_clk's quiesced is this module's qsc_cp06h, a flop of
// pca_eng's quiesced flop (qsc), the block inputs it reads landing now, and
// its compares of them, ANDed here, and this module's own work: an input
// landing now (an ECC lead, a done, u_err's done) or any of its stages
// holding one. A capture here makes the block busy from the next cycle, as
// docs/clock-gate.md requires; the flop moved here from pca_eng so that one
// register holds both halves (no logic in the parent between children).
//
// Controls (test/pca/csr_tb.cpp, and test/pca/fv_csr.sv), each of which
// must be caught: CCV_MUT_CSR_NOSAT (the counters wrap), CCV_MUT_CSR_PASS
// (an own word answered with u_err's err), CCV_MUT_CSR_NO_CLEAR (a write
// leaves its counter), CCV_MUT_CSR_QSC_LATE (quiesced ignores the inputs
// landing now).
//
// Reset: rst_n flopped once (RST-1), as pca_eng and ccv_pca's other children (RST-2).
// Not reset: the response's data, err and clear one-hot, read only under
// done.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK pca_core_clk
`define CCV_RST rst_r01h

module pca_csr #(
  parameter int N = 16,                                   // ECC instances
  localparam int AW = ccv_prelim_pkg::CCV_L_W_CSR_WORD,
  localparam int DW = ccv_params_pkg::CCV_W_CSR,
  localparam int CW = 32                                  // a counter's bits
) (
  input  logic           pca_core_clk,
  input  logic           rst_n,
  // The header's own_req (ccv_common_csr_hdr), held until its next own_v.
  input  logic [AW+DW:0] oq_cp03h,      // {word, wdata, we}
  // u_err's answer (ccv_common_err's csr_rsp: {err, rdata, done}).
  input  logic [DW+1:0]  ers_cp03h,
  // The answer to the header's own_*.
  output logic           od_cp05h,      // own_done
  output logic [DW-1:0]  ord_cp07h,     // own_rdata
  output logic           oer_cp05h,     // own_err
  // The events, from pca_eng's flops.
  input  logic           dv_cp03h,      // pca_rau_mig_done valid
  input  logic           dd_cp03h,      // its direction, a cycle on: 1 a restore
  input  logic [N-1:0]   el_cp03h,      // the ECC leads, per instance
  input  logic [N-1:0]   evv_cp03h,     // the flags, a cycle on
  input  logic [N-1:0]   evu_cp03h,     // their ue
  // The block's quiesced: pca_eng's quiesced flop, its copies of the flops
  // it compares with input levels, and those inputs, from the ports.
  input  logic           qs_cp03h,      // pca_eng's qsc: nothing in flight last cycle
  input  logic [1:0]     kmo_cp02h,     // pca_eng's kme: the epoch last taken
  input  logic           aso_cp02h,     // pca_eng's as: the ce_alert level last sent
  input  logic           rv_cp00h,      // rcu_pca_mig_valid
  input  logic           cv_cp00h,      // rau_pca_mig_valid
  input  logic           cw_cp00h,      // rau_pca_mig_wake
  input  logic           kv_cp00h,      // kill_valid
  input  logic           fvc_cp01h,     // pca_eng's fvo: fet_pca_mig_valid's entry flop
  input  logic [1:0]     kec_cp01h,     // pca_eng's keo: kill_epoch's entry flop
  input  logic           cea_cp01h,     // u_err's ce_alert
  output logic           qsc_cp06h      // to ccv_common_clk and the header
);
  localparam int PW = $clog2(N + 1);                      // a popcount's bits
  // The own words (params/csr_map.json, PCA, rev 2: 0x24 to 0x30).
  localparam logic [AW-1:0] W_SAVES = AW'(9);

  // ---- Reset (RST-1: one stage, as the block's common children; RST-2) -------------------------------------------
  (* keep *) logic rst_cr01h_n;
  always_ff @(posedge pca_core_clk) rst_cr01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- Lead captures (ungated, D from the wire) ----------------------------
  logic any_cp04h, dvq_cp04h, erd_cp04h, done_cp05h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      any_cp04h  <= 1'b0;
      dvq_cp04h  <= 1'b0;
      erd_cp04h  <= 1'b0;
      done_cp05h <= 1'b0;
    end else begin
      any_cp04h  <= |el_cp03h;
      dvq_cp04h  <= dv_cp03h;
      erd_cp04h  <= ers_cp03h[0];
      done_cp05h <= erd_cp04h;
    end
  end

  // ---- The ECC events: the flags, then their popcounts ---------------------
  // u_err's form: one gate, open in the payload's cycle and the one after,
  // which takes the then empty vectors back to zero.
  // The same gate takes a done's direction, a cycle after its valid (dvq),
  // as a one-hot {restore, save}, so each done counter's own gate opens
  // on its own flop and the late direction feeds no counter logic.
  logic [N-1:0] cev_cp04h, uev_cp04h;
  logic [1:0] dsq_cp05h;
  logic pay_en_cp04h;
  assign pay_en_cp04h = any_cp04h | dvq_cp04h | (|cev_cp04h) | (|uev_cp04h) | (|dsq_cp05h);
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      cev_cp04h <= '0;
      uev_cp04h <= '0;
      dsq_cp05h <= '0;
    end else if (pay_en_cp04h) begin
      cev_cp04h <= evv_cp03h & ~evu_cp03h;
      uev_cp04h <= evv_cp03h & evu_cp03h;
      dsq_cp05h <= {dvq_cp04h & dd_cp03h, dvq_cp04h & !dd_cp03h};
    end
  end
  function automatic logic [PW-1:0] popc(input logic [N-1:0] v);
    popc = '0;
    for (int i = 0; i < N; i++) popc = popc + PW'(v[i]);
  endfunction
  logic [PW-1:0] pce_cp05h, pue_cp05h;
  logic pc_en_cp05h;
  assign pc_en_cp05h = (|cev_cp04h) | (|uev_cp04h) | (|pce_cp05h) | (|pue_cp05h);
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      pce_cp05h <= '0;
      pue_cp05h <= '0;
    end else if (pc_en_cp05h) begin
      pce_cp05h <= popc(cev_cp04h);
      pue_cp05h <= popc(uev_cp04h);
    end
  end

  // ---- The response --------------------------------------------------------
  // Under erd (u_err's done a cycle on): the word from own_req; an own
  // word's data from its counter (a write's data is not defined) and err 0,
  // any other's u_err's held answer; a write to an own word's one-hot, its
  // clear in the next cycle (done & clw).
  logic [AW-1:0] owd_cp03h;
  assign owd_cp03h = oq_cp03h[DW+1 +: AW];
  logic mine_cp03h;
  assign mine_cp03h = (owd_cp03h >= W_SAVES) && (owd_cp03h <= W_SAVES + AW'(3));
  // Whether this module answers the word (the PASS control: never).
  logic ans_cp03h;
`ifdef CCV_MUT_CSR_PASS
  assign ans_cp03h = 1'b0;
`else
  assign ans_cp03h = mine_cp03h;
`endif
  logic [1:0] osel_cp03h;
  assign osel_cp03h = 2'(owd_cp03h - W_SAVES);
  logic [4*CW-1:0] cnt_cp06h;
  logic [CW-1:0] crd_cp06h;
  assign crd_cp06h = cnt_cp06h[osel_cp03h*CW +: CW];
  logic [DW-1:0] rd_cp07h;
  logic rer_cp05h;
  logic [3:0] clw_cp05h;
  logic rd_en_cp04h;
  assign rd_en_cp04h = erd_cp04h;
  always_ff @(posedge pca_core_clk) begin
    if (rd_en_cp04h) begin
      rd_cp07h  <= ans_cp03h ? DW'(crd_cp06h) : ers_cp03h[1 +: DW];
      rer_cp05h <= ans_cp03h ? 1'b0 : ers_cp03h[DW+1];
`ifdef CCV_MUT_CSR_NO_CLEAR
      // Mutation control: a write leaves its counter.
      clw_cp05h <= 4'b0000;
`else
      clw_cp05h <= {4{mine_cp03h & oq_cp03h[0]}} & (4'b0001 << osel_cp03h);
`endif
    end
  end
  assign od_cp05h  = done_cp05h;
  assign ord_cp07h = rd_cp07h;
  assign oer_cp05h = rer_cp05h;

  // ---- The counters --------------------------------------------------------
  // inc: what each counter adds this cycle, {CNT_UE, CNT_CE, CNT_RESTORES,
  // CNT_SAVES}. Each gate opens on its own inc's flops or its clear (CG-5:
  // own flops only). A saturated counter's gate may open; add_sat holds it.
  logic [4*PW-1:0] inc_cp05h;
  assign inc_cp05h = {pue_cp05h, pce_cp05h, PW'(dsq_cp05h[1]), PW'(dsq_cp05h[0])};
  logic [3:0] clr_cp05h;
  assign clr_cp05h = {4{done_cp05h}} & clw_cp05h;
  logic [3:0] cnt_en_cp05h;
  assign cnt_en_cp05h = {(|pue_cp05h) | clr_cp05h[3], (|pce_cp05h) | clr_cp05h[2],
                      dsq_cp05h[1] | clr_cp05h[1], dsq_cp05h[0] | clr_cp05h[0]};
  function automatic logic [CW-1:0] add_sat(input logic [CW-1:0] c,
                                            input logic [PW-1:0] n);
    logic [CW:0] s;
    s = {1'b0, c} + (CW + 1)'(n);
`ifdef CCV_MUT_CSR_NOSAT
    // Mutation control: the counters wrap.
    add_sat = s[CW-1:0];
`else
    add_sat = s[CW] ? {CW{1'b1}} : s[CW-1:0];
`endif
  endfunction
  // Formal only (test/pca/run-formal.sh): FV_CNT_NEAR_MAX resets the
  // counters three below saturation, so the NOSAT control and the
  // saturation witness lie within the BMC's depth (csr_count checks each
  // step against the value before it, never the reset value).
`ifdef FV_CNT_NEAR_MAX
  localparam logic [CW-1:0] CNT_RST = {CW{1'b1}} - CW'(3);
`else
  localparam logic [CW-1:0] CNT_RST = '0;
`endif
  for (genvar k = 0; k < 4; k++) begin : g_cnt
    logic [CW-1:0] nxt_cp05h;
    assign nxt_cp05h = clr_cp05h[k] ? '0 : add_sat(cnt_cp06h[k*CW +: CW], inc_cp05h[k*PW +: PW]);
    always_ff @(posedge pca_core_clk) begin
      if (rst_r01h) cnt_cp06h[k*CW +: CW] <= CNT_RST;
      else if (cnt_en_cp05h[k]) cnt_cp06h[k*CW +: CW] <= nxt_cp05h;
    end
  end

  // ---- The kill's entry flop (WA re:PI-31, TI-829, IN-79) -----------------
  // kill_valid is RAU's broadcast, outside links.json: it goes straight into
  // a flop, as in pca_eng (kvi) and ccv_rcu, written every cycle the clock
  // runs. kill_epoch's entry flop is pca_eng's (kec, its kept copy keo):
  // the epoch compare needs it whenever kill_valid met a gated edge, and one
  // ungated epoch flop in pca_eng's allowance serves both (TI-857 (a)).
  logic       kvc_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) kvc_cp01h <= 1'b0;
    else          kvc_cp01h <= kv_cp00h;
  end

  // ---- Quiesced ------------------------------------------------------------
  // Written every cycle: pca_eng's quiesced flop (qs: nothing in flight and
  // no input landing in the cycle before), the inputs it reads landing now
  // (from the ports, so nothing runs through pca_eng), and none of this
  // module's inputs landing or stages holding work (each stage's capture is
  // covered from the next cycle by the stage before it). An input at t is
  // caught here at t and in qs from t + 1, by which time pca_eng holds it.
  // The kill and fet_pca_mig's valid are the exceptions (TI-857): their
  // entry flops (kvc here; kec and fvc from pca_eng, copies of kei and
  // div_fl) catch an input at t from t + 1, and qs from t + 2, so qe
  // misses the port's own cycle. Both wake ccv_common_clk directly, which
  // holds it six edges, so the clock is not lost; the level reads
  // quiesced at most a cycle late. At the end it falls a cycle after
  // pca_eng's.
  logic qe_cp03h;
  assign qe_cp03h = qs_cp03h & !(rv_cp00h | cv_cp00h | cw_cp00h | kvc_cp01h | fvc_cp01h) &
                    (kec_cp01h == kmo_cp02h) & (cea_cp01h == aso_cp02h);
  logic bzi_cp03h, bzs_cp05h;
`ifdef CCV_MUT_CSR_QSC_LATE
  assign bzi_cp03h = 1'b0;
`else
  assign bzi_cp03h = (|el_cp03h) | dv_cp03h | ers_cp03h[0];
`endif
  assign bzs_cp05h = any_cp04h | (|cev_cp04h) | (|uev_cp04h) | (|pce_cp05h) | (|pue_cp05h) |
                     (|dsq_cp05h) | dvq_cp04h | erd_cp04h | done_cp05h;
  (* keep *) logic qsc_q_cp06h;   // drives a module output (NGD-7)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) qsc_q_cp06h <= 1'b0;
    else          qsc_q_cp06h <= qe_cp03h & !bzi_cp03h & !bzs_cp05h;
  end
  assign qsc_cp06h = qsc_q_cp06h;

  // ---- Contracts -----------------------------------------------------------
  // One request at a time: u_err's next done only once this one is answered.
  `CCV_ASSERT(csr_one, !(erd_cp04h && done_cp05h))
  `CCV_ASSERT_KNOWN(csr_dv_known, dv_cp03h)
  `CCV_ASSERT_KNOWN(csr_erd_known, ers_cp03h[0])
endmodule
`undef CCV_CLK
`undef CCV_RST
