//===-- ccv_common_csr_hdr.sv - a CSR slot's responder and common header ---===//
//
// Spec: params/csr_map.json's header (Q-59; AR 519-521, TI-801 (d), AR 521
//       (d), TI-805 (3)/(4); CRU spec tab rev 39), its offsets, fields and
//       resets read from ccv_csr_pkg, which tools/gen-csr.py writes from the
//       map: a header change is a map change, never an edit here.
//
// Every block instantiates one on its CSR star slot (TI-801 (d)). It is the
// slot's one responder: it answers the header words itself and hands every
// other word to the block's own CSR logic (own_*), forwarding that logic's
// answer, so a block writes no header decode and the slot's response
// always comes from one module's flops.
//
// WORDS (CSR word addresses, the slot's csr_req address [5:0]):
//   0  BLK_ID   RO   {revision[15:0], instance[7:0], block type[7:0]}: the
//                    map's revision and this module's BLK_TYPE and INST.
//                    A block is one parameterless macro for all its
//                    instances (32 lanes), so it passes INST 0, and CRU
//                    ORs the decoded host address [15:8] into a read of
//                    word 0 (TI-822, AR 526; CRU tab rev 43).
//   1  CG_CTRL  RW   [0] cg_override, [13:8] hyst_quiesce, [21:16]
//                    hyst_stall (Q-47), reset from the map; live in every
//                    window, quiesced or not (TI-805 (3)). The fields leave
//                    on cg_override, hyst_quiesce and hyst_stall for the
//                    block's ccv_common_clk. CG_LIVE = 0 (RCU, RA-26):
//                    reads 0, ignores writes, and the outputs hold the reset
//                    values.
//   2  STATUS   RO   [0] idle, the input as the request is decoded.
//   3  (0x0C)        reserved.
//   4..63            the block's own (OWN = 1), else past the window.
// err (TI-806, TI-813): a write to BLK_ID or STATUS, any access to word 3,
// and, when OWN = 0, any access to words 4..63; such a write changes
// nothing and a read returns 0. Cold-window writes are CRU's to drop (its
// ERR_STATUS[4]); they never reach a slot.
//
// THE STAR (Q-59; TI-821, AR 525): csr_valid leads the request a cycle,
// csr_req = {word, write data, write enable} (the word in the high bits);
// csr_rsp = {err, read data, done} (done in bit 0; TI-806), with csr_credit
// on done. One request at a time (the star's one credit).
//
// OWN WORDS. A request for word 4 or above goes on to the block: own_v
// leads it a cycle, as csr_valid does, and own_req carries it, held until the
// slot's next request. The block answers with own_done (a cycle, its read
// data on own_rdata and its err on own_err in the same cycle), at any
// latency, and holds own_rdata and own_err from then until its next own_v;
// this module takes them the cycle after own_done and answers the cycle
// after that, so its response's flops are enabled only when they load
// (CG-3). ccv_common_err's csr_* ports are an own_* responder as they
// stand (its response flops hold until its next request).
//
// PIPELINE. A: csr_valid. A+1: the request lands, taken under csr_valid_q.
// A+2: it is decoded (go_q), never before (AR 525): a header word is applied and answered at A+3; an own
// word sets own_v (A+3) and waits (wait_q) for own_done at O, takes its
// answer at O+1 and answers at O+2. Every enable is
// from this module's own flops (CG-5): the request is flopped before it is
// decoded, and own_done is taken only under wait_q.
//
// Controls (test/vl/vl_csr_hdr_tb.cpp; check-skel.sh), each of which its
// bench must catch: CCV_CTL_HDR_RO_WRITE (a write to STATUS's word lands
// in CG_CTRL), CCV_CTL_HDR_NOERR (err never set), CCV_CTL_HDR_OWN_EARLY
// (an own word is answered at once, without the block).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_params_pkg.sv"
`include "ccv_csr_pkg.sv"
`define CCV_CLK clk
`define CCV_RST rst_r

module ccv_common_csr_hdr #(
  parameter int BLK_TYPE = 0,    // the block's position in params/blocks.json
  parameter int INST = 0,        // BLK_ID's instance field: 0 in a block (AR 526)
  parameter bit CG_LIVE = 1'b1,  // 0: CG_CTRL reads 0 and ignores writes (RA-26)
  parameter bit OWN = 1'b1,      // the block decodes words 4..63
  localparam int AW = ccv_prelim_pkg::CCV_L_W_CSR_WORD,
  localparam int DW = ccv_params_pkg::CCV_W_CSR,
  localparam int HW = ccv_csr_pkg::CSR_HDR_CG_CTRL_HYST_QUIESCE_W
) (
  input  logic           clk,
  input  logic           rst_n,
  // The slot.
  input  logic           csr_valid,
  input  logic [AW+DW:0] csr_req,
  output logic [DW+1:0]  csr_rsp,
  output logic           csr_credit,
  // The block's own words.
  output logic           own_v,
  output logic [AW+DW:0] own_req,
  input  logic           own_done,
  input  logic [DW-1:0]  own_rdata,
  input  logic           own_err,
  // STATUS and CG_CTRL.
  input  logic           idle,
  output logic           cg_override,
  output logic [HW-1:0]  hyst_quiesce,
  output logic [HW-1:0]  hyst_stall
);
  localparam logic [DW-1:0] BLK_ID_VAL = ccv_csr_pkg::csr_blk_id(BLK_TYPE, INST);
  localparam int OL = ccv_csr_pkg::CSR_HDR_CG_CTRL_CG_OVERRIDE_LSB;
  localparam int QL = ccv_csr_pkg::CSR_HDR_CG_CTRL_HYST_QUIESCE_LSB;
  localparam int SL = ccv_csr_pkg::CSR_HDR_CG_CTRL_HYST_STALL_LSB;
  localparam logic          OVR_RST = ccv_csr_pkg::CSR_HDR_CG_CTRL_RESET[OL];
  localparam logic [HW-1:0] HQ_RST = ccv_csr_pkg::CSR_HDR_CG_CTRL_RESET[QL +: HW];
  localparam logic [HW-1:0] HS_RST = ccv_csr_pkg::CSR_HDR_CG_CTRL_RESET[SL +: HW];

  // rst_n flopped before any use (RST-1).
  logic rst_q_n;
  always_ff @(posedge clk) begin
    rst_q_n <= rst_n;
  end
  logic rst_r;
  assign rst_r = !rst_q_n;

  // ---- The request: captured, then decoded ------------------------------
  logic csr_valid_q, go_q;
  always_ff @(posedge clk) begin
    if (rst_r) csr_valid_q <= 1'b0;
    else       csr_valid_q <= csr_valid;
  end
  // Two copies, each (* keep *): creq_q for the decode, oreq_q for own_req
  // (an output's flop drives nothing else; docs/rtl-rules-brief.md).
  (* keep *) logic [AW+DW:0] creq_q;
  (* keep *) logic [AW+DW:0] oreq_q;
  logic creq_en;
  assign creq_en = csr_valid_q;
  always_ff @(posedge clk) begin
    if (creq_en) begin
      creq_q <= csr_req;
      oreq_q <= csr_req;
    end
  end
  logic go_en;
  assign go_en = csr_valid_q | go_q;
  always_ff @(posedge clk) begin
    if (rst_r) go_q <= 1'b0;
    else if (go_en) go_q <= csr_valid_q;
  end
  logic [AW-1:0] cw;
  assign cw = creq_q[DW+1 +: AW];
  logic [DW-1:0] cwd;
  assign cwd = creq_q[1 +: DW];
  logic cwe;
  assign cwe = creq_q[0];
  logic is_own;
  assign is_own = cw >= AW'(4);

  // ---- CG_CTRL ----------------------------------------------------------
  // Two copies, each (* keep *): cg_*_q for the read, cgo_*_q for the
  // outputs.
  logic wr_cg;
`ifdef CCV_CTL_HDR_RO_WRITE
  assign wr_cg = go_q & cwe & (cw == ccv_csr_pkg::CSR_HDR_CG_CTRL || cw == ccv_csr_pkg::CSR_HDR_STATUS) & CG_LIVE;
`else
  assign wr_cg = go_q & cwe & (cw == ccv_csr_pkg::CSR_HDR_CG_CTRL) & CG_LIVE;
`endif
  // At CG_LIVE = 0 (TI-828) there are no CG_CTRL flops: the outputs are
  // the reset values and a CG_CTRL read is 0, so a netlist (which folds a
  // never-enabled flop to its reset constant) and the RTL agree from cycle 0.
  logic          cg_ovr_q;
  logic [HW-1:0] cg_hq_q, cg_hs_q;
  generate
    if (CG_LIVE) begin : g_cg
      (* keep *) logic          cgo_ovr_q;
      (* keep *) logic [HW-1:0] cgo_hq_q, cgo_hs_q;
      (* keep *) logic          cgr_ovr_q;
      (* keep *) logic [HW-1:0] cgr_hq_q, cgr_hs_q;
      logic cg_en;
      assign cg_en = wr_cg;
      always_ff @(posedge clk) begin
        if (rst_r) begin
          cgr_ovr_q <= OVR_RST;
          cgr_hq_q  <= HQ_RST;
          cgr_hs_q  <= HS_RST;
          cgo_ovr_q <= OVR_RST;
          cgo_hq_q  <= HQ_RST;
          cgo_hs_q  <= HS_RST;
        end else if (cg_en) begin
          cgr_ovr_q <= cwd[OL];
          cgr_hq_q  <= cwd[QL +: HW];
          cgr_hs_q  <= cwd[SL +: HW];
          cgo_ovr_q <= cwd[OL];
          cgo_hq_q  <= cwd[QL +: HW];
          cgo_hs_q  <= cwd[SL +: HW];
        end
      end
      assign cg_ovr_q     = cgr_ovr_q;
      assign cg_hq_q      = cgr_hq_q;
      assign cg_hs_q      = cgr_hs_q;
      assign cg_override  = cgo_ovr_q;
      assign hyst_quiesce = cgo_hq_q;
      assign hyst_stall   = cgo_hs_q;
    end else begin : g_nocg
      logic unused_nocg;  // the write data only ever reaches CG_CTRL
      assign unused_nocg = ^{wr_cg, cwd};
      assign cg_ovr_q     = 1'b0;
      assign cg_hq_q      = '0;
      assign cg_hs_q      = '0;
      assign cg_override  = OVR_RST;
      assign hyst_quiesce = HQ_RST;
      assign hyst_stall   = HS_RST;
    end
  endgenerate

  // ---- The header's answer ----------------------------------------------
  logic [DW-1:0] hrd;
  always_comb begin
    hrd = '0;
    if (cw == ccv_csr_pkg::CSR_HDR_BLK_ID) hrd = BLK_ID_VAL;
    if (cw == ccv_csr_pkg::CSR_HDR_CG_CTRL && CG_LIVE) begin
      hrd[OL]       = cg_ovr_q;
      hrd[QL +: HW] = cg_hq_q;
      hrd[SL +: HW] = cg_hs_q;
    end
    if (cw == ccv_csr_pkg::CSR_HDR_STATUS) hrd[ccv_csr_pkg::CSR_HDR_STATUS_IDLE_LSB] = idle;
  end
  logic hbad;
`ifdef CCV_CTL_HDR_NOERR
  assign hbad = 1'b0;
`else
  assign hbad = (cwe & (cw == ccv_csr_pkg::CSR_HDR_BLK_ID || cw == ccv_csr_pkg::CSR_HDR_STATUS)) |
                (cw == AW'(3)) | (is_own & !OWN);
`endif

  // ---- Own words: forwarded, then awaited -------------------------------
`ifdef CCV_CTL_HDR_OWN_EARLY
  localparam bit FWD = 1'b0;
`else
  localparam bit FWD = OWN;
`endif
  logic fwd;
  assign fwd = go_q & is_own & FWD;
  logic ownv_q, wait_q;
  logic ownv_en;
  assign ownv_en = fwd | ownv_q;
  always_ff @(posedge clk) begin
    if (rst_r) ownv_q <= 1'b0;
    else if (ownv_en) ownv_q <= fwd;
  end
  assign own_v   = ownv_q;
  assign own_req = oreq_q;
  logic wait_en;
  assign wait_en = fwd | wait_q;
  always_ff @(posedge clk) begin
    if (rst_r) wait_q <= 1'b0;
    else if (wait_en) wait_q <= fwd | (wait_q & !own_done);
  end
  // The block's answer seen: its data, held, is taken the cycle after.
  logic own_take_q;
  always_ff @(posedge clk) begin
    if (rst_r) own_take_q <= 1'b0;
    else       own_take_q <= wait_q & own_done;
  end

  // ---- The response -----------------------------------------------------
  logic hdr_now;
  assign hdr_now = go_q & !fwd;
  logic          err_q;
  logic [DW-1:0] rdata;
  logic rsp_en;
  assign rsp_en = hdr_now | own_take_q;
  generate
    if (OWN) begin : g_rsp_own
      // The block's answer is data of its own, taken into a register.
      logic [DW-1:0] rdata_q;
      always_ff @(posedge clk) begin
        if (rsp_en) begin
          rdata_q <= hdr_now ? hrd : own_rdata;
          err_q   <= hdr_now ? hbad : own_err;
        end
      end
      assign rdata = rdata_q;
    end else begin : g_rsp_hdr
      // OWN = 0 (DI-284, TI-934): every answer is the header's, so the
      // answer is which word it was (sel_q: 0 none, 1 BLK_ID, 2 CG_CTRL,
      // 3 STATUS) and STATUS's idle as decoded, read out through the
      // header's own registers. A DW-bit register here would load a 0 on
      // most cycles (an err answers 0) and fail CG-3. CG_CTRL's read copy
      // changes only on a write, and one request is in flight at a time,
      // so a read's answer is the value at its decode; a write's data is
      // not part of its answer.
      logic [1:0] sel_q;
      logic       idle_q;
      logic [1:0] sel;
      always_comb begin
        sel = 2'd0;
        if (!hbad && cw == ccv_csr_pkg::CSR_HDR_BLK_ID) sel = 2'd1;
        if (!hbad && cw == ccv_csr_pkg::CSR_HDR_CG_CTRL && CG_LIVE) sel = 2'd2;
        if (!hbad && cw == ccv_csr_pkg::CSR_HDR_STATUS) sel = 2'd3;
      end
      always_ff @(posedge clk) begin
        if (rsp_en) begin
          sel_q  <= sel;
          idle_q <= idle;
          err_q  <= hbad;
        end
      end
      always_comb begin
        rdata = '0;
        if (sel_q == 2'd1) rdata = BLK_ID_VAL;
        if (sel_q == 2'd2) begin
          rdata[OL]       = cg_ovr_q;
          rdata[QL +: HW] = cg_hq_q;
          rdata[SL +: HW] = cg_hs_q;
        end
        if (sel_q == 2'd3) rdata[ccv_csr_pkg::CSR_HDR_STATUS_IDLE_LSB] = idle_q;
      end
    end
  endgenerate
  // done: ungated, one flop (within a module's allowance), so the response
  // and its credit fall the cycle after.
  logic done_q;
  always_ff @(posedge clk) begin
    if (rst_r) done_q <= 1'b0;
    else       done_q <= hdr_now | own_take_q;
  end
  assign csr_rsp    = {err_q, rdata, done_q};
  assign csr_credit = done_q;

  // ---- Contracts --------------------------------------------------------
  `CCV_ASSERT_KNOWN(hdr_csr_v_known, csr_valid)
  // One request at a time: none lands while one is in flight.
  `CCV_ASSERT(hdr_csr_one, !(csr_valid_q && (go_q || wait_q || own_take_q || done_q)))
  // The block answers only a forwarded request.
  `CCV_ASSERT(hdr_own_done_asked, !own_done || wait_q || !OWN)
endmodule
`undef CCV_CLK
`undef CCV_RST
