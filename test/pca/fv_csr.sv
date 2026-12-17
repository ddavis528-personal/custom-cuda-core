// pca_csr's proofs (test/pca/run-formal.sh): the four counters, the own
// words' answer and the quiesced term, at full parameters, every flop
// starting anywhere.
//
// Every input is free but for the environment's promises, assumed:
//   flags      an instance's ECC flag only a cycle after its lead
//              (ccv_common_err's form: el, then {evv, evu});
//   requests   u_err's done (ers[0]) never in two cycles running (csr_one);
//   reset      rst_n low in cycles 0 and 1, high from 2, and no lead or
//              request before cycle 4, once the flopped reset has cleared
//              every flop (IN-36, as fv_eng's).
//
// The properties (each its own proof; a mutant of pca_csr's is each one's
// control, CCV_MUT_CSR_*):
//   csr_count    each counter steps exactly as the map says: cleared the
//                cycle after a write to its word is answered, else its
//                events added, saturating at 2^32-1. The events come from
//                this harness's own record of the inputs: a done counts
//                in CNT_SAVES or CNT_RESTORES by the direction a cycle
//                after its valid, a flag in CNT_CE or CNT_UE by its ue.
//                Controls: NOSAT (wraps), NO_CLEAR (a write leaves it).
//   csr_answer   an own word's answer (words 9 to 12) is its counter's
//                value in the cycle u_err's done is taken, with err 0;
//                any other word's is u_err's own. Control: PASS.
//   csr_quiet    quiesced only once nothing has landed for the stages
//                that hold it: no lead in the two cycles before, no done
//                or u_err done in the three before, no flag in the second
//                or third before. Control: QSC_LATE.
`include "ccv_params_pkg.sv"
`include "ccv_assert.svh"
`define CCV_CLK clk
`define CCV_RST !up
module fv_csr (
  input logic           clk,
  input logic           rst_n,
  input logic [6+32:0]  oq,     // {word, wdata, we}
  input logic [32+1:0]  ers,    // {err, rdata, done}
  input logic           dv,
  input logic           dd,
  input logic [15:0]    el,
  input logic [15:0]    evv,
  input logic [15:0]    evu,
  input logic           qf,
  input logic [1:0]     kmo,
  input logic           aso,
  input logic           rv, cv, cw, kv, fv,
  input logic [1:0]     ke,
  input logic           cea
);
  localparam int N = 16, AW = 6, DW = 32, CW = 32;
  localparam logic [CW-1:0] MAX = '1;

  // ---- Reset --------------------------------------------------------------
  logic [2:0] boot = '0;
  always_ff @(posedge clk) begin
    if (boot != 3'd5) boot <= boot + 3'd1;
  end
  logic up;
  assign up = boot == 3'd5;
  always @(posedge clk) assume (rst_n == (boot >= 3'd2));
  always @(posedge clk) if (boot < 3'd4) assume (!dv && el == '0 && evv == '0 && !ers[0]);

  // ---- The environment's promises -----------------------------------------
  logic [15:0] el_d = '0;
  logic er_d = 1'b0;
  always_ff @(posedge clk) begin
    el_d <= el;
    er_d <= ers[0];
  end
  always @(posedge clk) assume ((evv & ~el_d) == '0);
  always @(posedge clk) assume (!(ers[0] && er_d));

  // ---- The DUT ------------------------------------------------------------
  logic od, oer, qsc;
  logic [DW-1:0] ord;
  pca_csr #(.N(N)) dut (
    .pca_core_clk (clk),
    .rst_n        (rst_n),
    .oq_cp03h     (oq),
    .ers_cp03h    (ers),
    .od_cp05h     (od),
    .ord_cp07h    (ord),
    .oer_cp05h    (oer),
    .dv_cp03h     (dv),
    .dd_cp03h     (dd),
    .el_cp03h     (el),
    .evv_cp03h    (evv),
    .evu_cp03h    (evu),
    .qs_cp03h     (qf),
    .kmo_cp02h    (kmo),
    .aso_cp02h    (aso),
    .rv_cp00h     (rv),
    .cv_cp00h     (cv),
    .cw_cp00h     (cw),
    .kv_cp00h     (kv),
    .fv_cp00h     (fv),
    .ke_cp00h     (ke),
    .cea_cp01h    (cea),
    .qsc_cp06h    (qsc)
  );

  // ---- The harness's record of the inputs ---------------------------------
  function automatic logic [4:0] popc(input logic [N-1:0] v);
    popc = '0;
    for (int i = 0; i < N; i++) popc = popc + 5'(v[i]);
  endfunction
  function automatic logic [CW-1:0] sat(input logic [CW-1:0] c, input logic [4:0] n);
    logic [CW:0] s;
    s = {1'b0, c} + (CW + 1)'(n);
    sat = s[CW] ? MAX : s[CW-1:0];
  endfunction
  // A done's valid, then its direction a cycle on; the flags' popcounts.
  logic dv1 = 1'b0;
  logic [4:0] ce1 = '0, ue1 = '0;
  always_ff @(posedge clk) begin
    dv1 <= dv;
    ce1 <= popc(evv & ~evu);
    ue1 <= popc(evv & evu);
  end
  // What lands in each counter in the cycle after: a done's direction is
  // known in dv1's cycle, so it counts two cycles on, as the flags'
  // popcounts do (each a register on from ce1).
  logic [1:0] dn2 = '0;
  logic [4:0] ce2 = '0, ue2 = '0;
  always_ff @(posedge clk) begin
    dn2 <= {dv1 & dd, dv1 & !dd};
    ce2 <= ce1;
    ue2 <= ue1;
  end
  logic [4*5-1:0] inc;
  assign inc = {ue2, ce2, 5'(dn2[1]), 5'(dn2[0])};

  // u_err's done a cycle ago (pca_csr's erd): the request it answers, and
  // the counters it reads, recorded; the answer is out a cycle later (od).
  logic erd = 1'b0;
  always_ff @(posedge clk) begin
    erd <= ers[0];
  end
  logic [AW-1:0] wd;
  assign wd = oq[DW+1 +: AW];
  logic own;
  assign own = wd >= AW'(9) && wd <= AW'(12);
  logic          a_own = 1'b0, a_we = 1'b0, a_err = 1'b0;
  logic [1:0]    a_k = '0;
  logic [DW-1:0] a_rd = '0;
  always_ff @(posedge clk) begin
    if (erd) begin
      a_own <= own;
      a_we  <= oq[0];
      a_k   <= 2'(wd - AW'(9));
      a_err <= ers[DW+1];
      a_rd  <= own ? dut.cnt_cp06h[2'(wd - AW'(9))*CW +: CW] : ers[1 +: DW];
    end
  end

  // ---- csr_count ----------------------------------------------------------
  logic [4*CW-1:0] cnt_d = '0;
  logic [4*5-1:0]  inc_d = '0;
  logic [3:0]      clr_d = '0;
  logic            v_d = 1'b0;      // a step since `up` to check
  logic [3:0] clr;
  assign clr = {4{od & a_own & a_we}} & (4'b0001 << a_k);
  always_ff @(posedge clk) begin
    cnt_d <= dut.cnt_cp06h;
    inc_d <= inc;
    clr_d <= clr;
    v_d   <= up;
  end
  // The harness's view of the reset: two cycles of history after `up` keep
  // its own records (dn2, ce2, ue2, the answer's) clean.
  logic [1:0] warm = '0;
  always_ff @(posedge clk) begin
    if (up && warm != 2'd3) warm <= warm + 2'd1;
  end
  logic count_ok;
  always_comb begin
    count_ok = 1'b1;
    for (int k = 0; k < 4; k++)
      if (dut.cnt_cp06h[k*CW +: CW] != (clr_d[k] ? '0 : sat(cnt_d[k*CW +: CW], inc_d[k*5 +: 5])))
        count_ok = 1'b0;
  end
  `CCV_ASSERT(csr_count, !(v_d && warm == 2'd3) || count_ok)

  // ---- csr_answer ---------------------------------------------------------
  `CCV_ASSERT(csr_answer, !(od && warm == 2'd3) ||
                             (ord == a_rd && oer == (a_own ? 1'b0 : a_err)))

  // ---- csr_quiet ----------------------------------------------------------
  logic [2:0] h_el = '0, h_dv = '0, h_er = '0, h_fl = '0;   // [0]: a cycle ago
  always_ff @(posedge clk) begin
    h_el <= {h_el[1:0], |el};
    h_dv <= {h_dv[1:0], dv};
    h_er <= {h_er[1:0], ers[0]};
    h_fl <= {h_fl[1:0], |evv};
  end
  `CCV_ASSERT(csr_quiet, !(qsc && warm == 2'd3) ||
                            !(h_el[0] | h_el[1] | (|h_dv) | (|h_er) | h_fl[1] | h_fl[2]))

  // ---- Witnesses (FV_REACH: each must fail, so each state is reached) ------
`ifdef FV_REACH
  `CCV_ASSERT(reach_saturate, !(warm == 2'd3 && dut.cnt_cp06h[0 +: CW] == MAX && inc_d[0]))
  `CCV_ASSERT(reach_clear, !(warm == 2'd3 && clr_d[3] && cnt_d[3*CW +: CW] != '0))
  `CCV_ASSERT(reach_quiet, !(warm == 2'd3 && qsc))
`endif
endmodule
`undef CCV_CLK
`undef CCV_RST
