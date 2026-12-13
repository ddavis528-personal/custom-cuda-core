//===-- dcu_bstm.sv - DCU store merge: one bank's correct, merge and encode -===//
//
// Spec: CCV per-block architecture specs, DCU tab (live rev 263): slice 2
//       part 3, "Store hit, MA-17 variant (b), and dcu_bstm" and the module
//       partition's dcu_bstm row; the port NGD budgets of part 3 (dcu_bstm's
//       rdata in at the RF's launch; every other input at 0).
//
// One instance a bank. A store hit's read (dcu_bctl's merge grant, the
// bank's access) brings the line to the flop behind the macro; this module
// corrects each code word with dcu_bdat's recomputed check bits, merges the
// store's bytes over it under the store's mask, encodes the merged line and
// holds it for the line's write, with the stages of dcu_fix's rewrite
// (TI-483). Stage tags count the merge read's grant as 04:
//   04  G     the merge read's access (mg, dcu_bctl's flop); dcu_bdat flops
//             the line at G + 3 (dq, held through G + 4) and its recomputed
//             check bits at G + 4 (rc)
//   08  G + 4 each code word's syndrome (rc XOR the stored check bits) and
//             correction (ccv_common_secded_fix); the store's data (rd, the
//             RF's rdata, dcu_bstd's read granted by dcu_bctl at G + 2) over
//             it under the store's mask (rm, from dcu_bstd's flops); flopped
//             (mq), with the UE and CE found (any word's ded; sec without)
//   09  G + 5 each merged word encoded (ccv_common_secded_enc), flopped
//             (wq): the write's data (bmd), held until the next merge; the
//             UE and CE leave from flops (mue: dcu_bctl withholds the write,
//             AR 370; mce: dcu_err's count)
//   10  G + 6 the write's data on bmd: the write's access at G + 6 at the
//             earliest, read to write 6, as dcu_fix's (DI-178 (1)(b) asks
//             MA for CCV_DCU_GAP = 6)
// A CE's second answer (MA rev 498 (3)(v)): the park's re-read (cr, dcu_bctl's
// flop, at the park's priority) takes the same stages with no merge (the
// mask held off) and no write (dcu_bctl books none); its encode flop, the
// corrected line and its fresh check bits, is dcu_rslot's dcu_bstm source
// at G + 6, held until the next read here. Its UE and CE leave on their own
// flops (rue: the recovered-UE path, a third answer; rce: dcu_err's count),
// apart from a merge's.
// A read (merge or re-read) is two cycles from the next (the tab's cadence:
// reads at R and R + 2), as dcu_bdat holds dq two cycles (bstm_gap). A CE found by the
// merge's read is corrected by this write and asks dcu_fix for nothing; a
// UE's word is merged as read, and the write is withheld.
//
// Every output from a flop. The reference is the DCU model's store merge
// (sim/dcu/dcu_core.cpp), and test/dcu/bstm_tb.cpp holds this module to a
// value model of it, bit for bit with sim/skel/secded.h.
//
// Controls (test/dcu/cg-build.sh builds them; each must fail the bench):
// CCV_CTL_BSTM_NOFIX (the store merged over the word as read, uncorrected)
// and CCV_CTL_BSTM_WHOLE (the mask ignored: the store's whole line
// written), and CCV_CTL_BSTM_CR_MERGE (a re-read merges the RF's bytes
// under its mask); the bench's --control close (two merge reads a cycle apart)
// fires bstm_gap.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h

module dcu_bstm #(
  parameter  int BANK = 0,                                           // this bank
  localparam int NI   = 8,                                           // code words a line
  localparam int K    = 128,                                         // data bits a code word
  localparam int R    = $clog2(K + $clog2(K) + 1) + 1,               // check bits a code word, 9
  localparam int CW   = K + R,                                       // 137
  localparam int WD   = NI * K,                                      // 1024
  localparam int WM   = WD / 8                                       // 128
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // This bank's dcu_bctl: the merge read's access (G).
  input  logic                   mg_cc04h,
  // This bank's dcu_bctl: a CE re-read's access (G), never with mg.
  input  logic                   cr_cc04h,
  // This bank's dcu_bdat: the flop behind the macro (code word i at
  // [i*CW +: CW] = {check, data}), held through G + 4, and the check bits
  // recomputed from its data (code word i at [i*R +: R]).
  input  logic [NI*CW-1:0]       dq_cc07h,
  input  logic [NI*R-1:0]        rc_cc08h,
  // This bank's dcu_bstd: the store's data (the RF's launch) and mask.
  input  logic [WD-1:0]          rd_cc08h,
  input  logic [WM-1:0]          rm_cc08h,
  // To this bank's dcu_bctl: the merged line, encoded (dcu_bdat's wdata),
  // and the merge read's UE; to dcu_err, its CE.
  output logic [NI*CW-1:0]       bmd_cc10h,
  output logic                   mue_cc09h,
  output logic                   mce_cc09h,
  // A re-read's UE (to dcu_bctl and dcu_err: recovery) and CE (dcu_err).
  output logic                   rue_cc09h,
  output logic                   rce_cc09h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- The merge read's grant, piped to G + 4 ---------------------------------
  logic mg_q_cc05h, mg_q_cc06h, mg_q_cc07h, mg_q_cc08h;
  logic cr_q_cc05h, cr_q_cc06h, cr_q_cc07h, cr_q_cc08h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      mg_q_cc05h <= 1'b0;
      mg_q_cc06h <= 1'b0;
      mg_q_cc07h <= 1'b0;
      mg_q_cc08h <= 1'b0;
      cr_q_cc05h <= 1'b0;
      cr_q_cc06h <= 1'b0;
      cr_q_cc07h <= 1'b0;
      cr_q_cc08h <= 1'b0;
    end else begin
      mg_q_cc05h <= mg_cc04h;
      mg_q_cc06h <= mg_q_cc05h;
      mg_q_cc07h <= mg_q_cc06h;
      mg_q_cc08h <= mg_q_cc07h;
      cr_q_cc05h <= cr_cc04h;
      cr_q_cc06h <= cr_q_cc05h;
      cr_q_cc07h <= cr_q_cc06h;
      cr_q_cc08h <= cr_q_cc07h;
    end
  end

  // ---- G + 4: correct, merge; flopped ------------------------------------------
  logic [WD-1:0] mqn_cc08h;
  logic [NI-1:0] ded_cc08h, sec_cc08h;
  for (genvar i = 0; i < NI; i++) begin : g_mrg
    logic [CW-1:0] w_cc07h;
    assign w_cc07h = dq_cc07h[i*CW +: CW];
    logic [K-1:0] q_cc08h;
    ccv_common_secded_fix #(.K(K)) u_fix (
      .data (w_cc07h[K-1:0]),
      .syn  (rc_cc08h[i*R +: R] ^ w_cc07h[K +: R]),
      .q    (q_cc08h),
      .sec  (sec_cc08h[i]),
      .ded  (ded_cc08h[i]));
    logic [K-1:0] m_cc08h;   // the store's bytes, the mask a bit each
    for (genvar y = 0; y < K / 8; y++) begin : g_by
`ifdef CCV_CTL_BSTM_WHOLE
      assign m_cc08h[y*8 +: 8] = 8'hff;
`elsif CCV_CTL_BSTM_CR_MERGE
      assign m_cc08h[y*8 +: 8] = {8{rm_cc08h[i*(K/8) + y]}};
`else
      assign m_cc08h[y*8 +: 8] = {8{rm_cc08h[i*(K/8) + y] && !cr_q_cc08h}};
`endif
    end
`ifdef CCV_CTL_BSTM_NOFIX
    assign mqn_cc08h[i*K +: K] = (rd_cc08h[i*K +: K] & m_cc08h) | (w_cc07h[K-1:0] & ~m_cc08h);
`else
    assign mqn_cc08h[i*K +: K] = (rd_cc08h[i*K +: K] & m_cc08h) | (q_cc08h & ~m_cc08h);
`endif
  end
  logic mq_en_cc08h;
  assign mq_en_cc08h = mg_q_cc08h || cr_q_cc08h;
  logic [WD-1:0] mq_q_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (mq_en_cc08h) mq_q_cc09h <= mqn_cc08h;
  end
  logic mv_q_cc09h, mue_q_cc09h, mce_q_cc09h, rue_q_cc09h, rce_q_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    mv_q_cc09h  <= !rst_r01h && (mg_q_cc08h || cr_q_cc08h);
    mue_q_cc09h <= !rst_r01h && mg_q_cc08h && |ded_cc08h;
    mce_q_cc09h <= !rst_r01h && mg_q_cc08h && |sec_cc08h && !(|ded_cc08h);
    rue_q_cc09h <= !rst_r01h && cr_q_cc08h && |ded_cc08h;
    rce_q_cc09h <= !rst_r01h && cr_q_cc08h && |sec_cc08h && !(|ded_cc08h);
  end
  assign mue_cc09h = mue_q_cc09h;
  assign mce_cc09h = mce_q_cc09h;
  assign rue_cc09h = rue_q_cc09h;
  assign rce_cc09h = rce_q_cc09h;

  // ---- G + 5: encode; the write's data, flopped --------------------------------
  logic [NI*CW-1:0] wqn_cc09h;
  for (genvar i = 0; i < NI; i++) begin : g_enc
    logic [R-1:0] chk_cc09h;
    ccv_common_secded_enc #(.K(K)) u_enc (
      .data (mq_q_cc09h[i*K +: K]),
      .chk  (chk_cc09h));
    assign wqn_cc09h[i*CW +: CW] = {chk_cc09h, mq_q_cc09h[i*K +: K]};
  end
  logic wq_en_cc09h;
  assign wq_en_cc09h = mv_q_cc09h;
  logic [NI*CW-1:0] wq_q_cc10h;
  always_ff @(posedge dcu_core_clk) begin
    if (wq_en_cc09h) wq_q_cc10h <= wqn_cc09h;
  end
  assign bmd_cc10h = wq_q_cc10h;

  // A read two cycles from the next at least: dcu_bdat holds dq two. A
  // re-read is never a merge.
  `CCV_ASSERT(bstm_gap, !((mg_cc04h || cr_cc04h) && (mg_q_cc05h || cr_q_cc05h)))
  `CCV_ASSERT(bstm_one, !(mg_cc04h && cr_cc04h))
endmodule
`undef CCV_CLK
`undef CCV_RST
