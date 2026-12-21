//===-- dcu_pfcfg.sv - DCU prefetcher's configuration registers -----------===//
//
// Spec: PF-62's register map (MA rev 520, MA-72 (3) resets, MA rev 528
// write rules); ccv_cru_dcu_cfg / ccv_dcu_cru_cfg_rsp (AR 510, AR 512,
// MA-72 (2); docs/payload-spec.md). The reference is the DCU model's
// cfgAccess (sim/dcu/dcu_core.cpp, TI-782); DI-204 (1) puts it in its own
// module beside dcu_pf.
//
//   0x00 PF_CTRL     [0] EN [1] NEXT_LINE [2] INSERT_LRU [3] THROTTLE
//                    [4] PROMOTE [5] TRAIN_ST [8] CLEAR (self-clearing:
//                    the table, the queues and the counters) [9] FREEZE
//   0x01 PF_SHAPE    [2:0] DEGREE [13:8] DISTANCE 1-63 [18:16] STRIDE_MAX
//                    1-7 [21:20] TRAIN 1-3 [29:24] STREAMS_USED 1-32
//   0x02 PF_LIMITS   [4:0] INFLIGHT 0-16 [12:8] RESERVE 0-16
//                    [18:16] QUEUE_USED 1-4
//   0x03 PF_THROTTLE [3:0] EPOCH (log2 cycles) [14:8] ACC_LO 0-100
//                    [22:16] ACC_HI 0-100
//   0x10-0x15        ISSUED, USEFUL, LATE, DROPPED, EVICTED_UNUSED,
//                    REPLACED: read-only, 32 bits, saturating
// An out-of-range field is clamped and reads back clamped; an unmapped
// address reads 0 and ignores a write. Any write to 0x00-0x03 empties the
// table and the queues (clr, a pulse); prefetches already holding a miss
// buffer stay in flight and counted (rev 528). FREEZE holds the counters:
// no event counts while it is set (the DCU model holds them the same way).
//
// The request's valid leads its payload by a cycle (CG-5): cv in 01 is
// captured every cycle, the access (op, addr, wdata) under it in 02 and
// done in 03, and its credit returns in 03 (crd, cru_dcu_cfg_credit). The answer leaves as the channel's sender must, its valid
// (rv, 04) a cycle ahead of its payload (rdata, 05): a write answers 0.
// One access is outstanding at most (the channel's contract), so a new
// one never meets the last one's answer. The counters' events arrive the
// same way: kv in 02, any counter's event, a cycle ahead of the amounts
// kn in 03 (one WK-bit field a counter, in the order above), captured
// under it and counted in 04.
//
// test/dcu/pfcfg_tb.cpp holds this module to a value model of cfgAccess.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_pfcfg #(
  parameter  int WK  = 4,                                     // a counter's amount a cycle
  parameter  int NST = 32,                                    // CCV_DCU_PF_STREAMS
  parameter  int NMS = ccv_params_pkg::CCV_DCU_MSHR_PER_BANK, // 16
  parameter  int NQ  = 4,                                     // a bank's candidate queue
  localparam int NK  = 6                                      // the counters
) (
  input  logic                 dcu_core_clk,
  input  logic                 rst_n,
  // ccv_cru_dcu_cfg: the valid (LEAD) in 01, the access in 02.
  input  logic                 cv_cc01h,
  input  logic                 cop_cc02h,      // 0 read, 1 write
  input  logic [5:0]           caddr_cc02h,
  input  logic [31:0]          cwdata_cc02h,
  // cru_dcu_cfg_credit: the access's credit in 03 (DI-278 (3)).
  output logic                 crd_cc03h,
  // ccv_dcu_cru_cfg_rsp: the valid in 04, cfg_rdata in 05.
  output logic                 rv_cc04h,
  output logic [31:0]          rdata_cc05h,
  // The counters' events: any (LEAD) in 02, the amounts in 03.
  input  logic                 kv_cc02h,
  input  logic [NK*WK-1:0]     kn_cc03h,
  // The configuration, from flops, and the table's clear.
  output logic                 en_cc04h,
  output logic                 nl_cc04h,
  output logic                 ilru_cc04h,
  output logic                 thr_cc04h,
  output logic                 prom_cc04h,
  output logic                 tst_cc04h,
  output logic [2:0]           deg_cc04h,
  output logic [5:0]           dist_cc04h,
  output logic [2:0]           smax_cc04h,
  output logic [1:0]           trn_cc04h,
  output logic [5:0]           nst_cc04h,
  output logic [4:0]           infl_cc04h,
  output logic [4:0]           rsv_cc04h,
  output logic [2:0]           nq_cc04h,
  output logic [3:0]           epoch_cc04h,
  output logic [6:0]           alo_cc04h,
  output logic [6:0]           ahi_cc04h,
  output logic                 clr_cc04h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- The access: its valid every cycle, the payload under it -----------
  logic cv_q_cc02h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) cv_q_cc02h <= 1'b0;
    else          cv_q_cc02h <= cv_cc01h;
  end
  // The credit (DI-278 (3)): the model's receiver returns it the cycle
  // after the pop (sim/skel/channel.h, CreditAt::Pop), and DCU pops the
  // access the cycle it lands (dcu_block.cpp; one outstanding, so its
  // answer's sender is always free). One flop, its D the valid's flop,
  // captured every cycle as the valid is, as dcu_cap's request credit is.
  logic crd_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) crd_q_cc03h <= 1'b0;
    else          crd_q_cc03h <= cv_q_cc02h;
  end
  assign crd_cc03h = crd_q_cc03h;
  logic        av_q_cc03h;     // the access, a cycle on
  logic        aop_q_cc03h;
  logic [5:0]  aad_q_cc03h;
  logic [31:0] awd_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) av_q_cc03h <= 1'b0;
    else          av_q_cc03h <= cv_q_cc02h;
  end
  logic acc_en_cc02h;
  assign acc_en_cc02h = cv_q_cc02h;
  always_ff @(posedge dcu_core_clk) begin
    if (acc_en_cc02h) begin
      aop_q_cc03h <= cop_cc02h;
      aad_q_cc03h <= caddr_cc02h;
      awd_q_cc03h <= cwdata_cc02h;
    end
  end

  // ---- The registers -----------------------------------------------------
  function automatic logic [7:0] clampf(logic [7:0] v, logic [7:0] lo, logic [7:0] hi);
    return v < lo ? lo : v > hi ? hi : v;
  endfunction
  logic        wr_cc03h;
  assign wr_cc03h = av_q_cc03h && aop_q_cc03h;
  logic [3:0]  wsel_cc03h;
  assign wsel_cc03h = {aad_q_cc03h == 6'h03, aad_q_cc03h == 6'h02,
                            aad_q_cc03h == 6'h01, aad_q_cc03h == 6'h00} & {4{wr_cc03h}};
  logic [31:0] w_cc03h;
  assign w_cc03h = awd_q_cc03h;

  logic       en_q_cc04h, nl_q_cc04h, ilru_q_cc04h, thr_q_cc04h, prom_q_cc04h, tst_q_cc04h, frz_q_cc04h;
  logic       clrb_q_cc04h;   // the last PF_CTRL write's CLEAR, read beside clr
  logic [2:0] deg_q_cc04h, smax_q_cc04h, nq_q_cc04h;
  logic [5:0] dist_q_cc04h, nst_q_cc04h;
  logic [1:0] trn_q_cc04h;
  logic [4:0] infl_q_cc04h, rsv_q_cc04h;
  logic [3:0] epoch_q_cc04h;
  logic [6:0] alo_q_cc04h, ahi_q_cc04h;
  logic  ctrl_en_cc03h;
  assign ctrl_en_cc03h = wsel_cc03h[0];
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      en_q_cc04h   <= 1'b1;   // MA-72 (3): EN at reset (DA 144, AR 511)
      nl_q_cc04h   <= 1'b0;
      ilru_q_cc04h <= 1'b1;
      thr_q_cc04h  <= 1'b1;
      prom_q_cc04h <= 1'b1;
      tst_q_cc04h  <= 1'b0;
      frz_q_cc04h  <= 1'b0;
      clrb_q_cc04h <= 1'b0;
    end else if (ctrl_en_cc03h) begin
      en_q_cc04h   <= w_cc03h[0];
      nl_q_cc04h   <= w_cc03h[1];
      ilru_q_cc04h <= w_cc03h[2];
      thr_q_cc04h  <= w_cc03h[3];
      prom_q_cc04h <= w_cc03h[4];
      tst_q_cc04h  <= w_cc03h[5];
      frz_q_cc04h  <= w_cc03h[9];
      clrb_q_cc04h <= w_cc03h[8];
    end
  end
  logic shape_en_cc03h;
  assign shape_en_cc03h = wsel_cc03h[1];
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      deg_q_cc04h  <= 3'd4;
      dist_q_cc04h <= 6'd16;
      smax_q_cc04h <= 3'd4;
      trn_q_cc04h  <= 2'd2;
      nst_q_cc04h  <= 6'(NST);
    end else if (shape_en_cc03h) begin
      deg_q_cc04h  <= w_cc03h[2:0];
      dist_q_cc04h <= 6'(clampf(8'(w_cc03h[13:8]), 8'd1, 8'd63));
      smax_q_cc04h <= 3'(clampf(8'(w_cc03h[18:16]), 8'd1, 8'd7));
      trn_q_cc04h  <= 2'(clampf(8'(w_cc03h[21:20]), 8'd1, 8'd3));
      nst_q_cc04h  <= 6'(clampf(8'(w_cc03h[29:24]), 8'd1, 8'(NST)));
    end
  end
  logic lim_en_cc03h;
  assign lim_en_cc03h = wsel_cc03h[2];
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      infl_q_cc04h <= 5'(NMS);
      rsv_q_cc04h  <= 5'd4;
      nq_q_cc04h   <= 3'(NQ);
    end else if (lim_en_cc03h) begin
      infl_q_cc04h <= 5'(clampf(8'(w_cc03h[4:0]), 8'd0, 8'(NMS)));
      rsv_q_cc04h  <= 5'(clampf(8'(w_cc03h[12:8]), 8'd0, 8'(NMS)));
      nq_q_cc04h   <= 3'(clampf(8'(w_cc03h[18:16]), 8'd1, 8'(NQ)));
    end
  end
  logic thrr_en_cc03h;
  assign thrr_en_cc03h = wsel_cc03h[3];
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      epoch_q_cc04h <= 4'd12;
      alo_q_cc04h   <= 7'd25;
      ahi_q_cc04h   <= 7'd75;
    end else if (thrr_en_cc03h) begin
      epoch_q_cc04h <= w_cc03h[3:0];
      alo_q_cc04h   <= 7'(clampf(8'(w_cc03h[14:8]), 8'd0, 8'd100));
      ahi_q_cc04h   <= 7'(clampf(8'(w_cc03h[22:16]), 8'd0, 8'd100));
    end
  end
  assign en_cc04h    = en_q_cc04h;
  assign nl_cc04h    = nl_q_cc04h;
  assign ilru_cc04h  = ilru_q_cc04h;
  assign thr_cc04h   = thr_q_cc04h;
  assign prom_cc04h  = prom_q_cc04h;
  assign tst_cc04h   = tst_q_cc04h;
  assign deg_cc04h   = deg_q_cc04h;
  assign dist_cc04h  = dist_q_cc04h;
  assign smax_cc04h  = smax_q_cc04h;
  assign trn_cc04h   = trn_q_cc04h;
  assign nst_cc04h   = nst_q_cc04h;
  assign infl_cc04h  = infl_q_cc04h;
  assign rsv_cc04h   = rsv_q_cc04h;
  assign nq_cc04h    = nq_q_cc04h;
  assign epoch_cc04h = epoch_q_cc04h;
  assign alo_cc04h   = alo_q_cc04h;
  assign ahi_cc04h   = ahi_q_cc04h;

  // Any write to 0x00-0x03 empties the table and the queues, a pulse.
  logic clr_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) clr_q_cc04h <= 1'b0;
    else          clr_q_cc04h <= |wsel_cc03h;
  end
  assign clr_cc04h = clr_q_cc04h;

  // ---- The counters ------------------------------------------------------
  // The events' lead every cycle, the amounts under it, counted a cycle on;
  // CLEAR zeroes them (clr beside a PF_CTRL write whose CLEAR was set: the
  // held address still names it), FREEZE holds them.
  logic kv_q_cc03h, kv2_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      kv_q_cc03h  <= 1'b0;
      kv2_q_cc04h <= 1'b0;
    end else begin
      kv_q_cc03h  <= kv_cc02h;
      kv2_q_cc04h <= kv_q_cc03h;
    end
  end
  logic kn_en_cc03h;
  assign kn_en_cc03h = kv_q_cc03h;
  logic [NK*WK-1:0] kn_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (kn_en_cc03h) kn_q_cc04h <= kn_cc03h;
  end
  logic kclr_cc04h;
  assign kclr_cc04h = clr_q_cc04h && clrb_q_cc04h && aad_q_cc03h == 6'h00;
  logic [31:0] cnt_q_cc04h [NK];
  logic cnt_en_cc04h;
  assign cnt_en_cc04h = (kv2_q_cc04h && !frz_q_cc04h) || kclr_cc04h;
  for (genvar k = 0; k < NK; k++) begin : g_cnt
    logic [32:0] sum_cc04h;
    assign sum_cc04h = {1'b0, cnt_q_cc04h[k]} + 33'(kn_q_cc04h[k*WK +: WK]);
    always_ff @(posedge dcu_core_clk) begin
      if (rst_r01h) cnt_q_cc04h[k] <= '0;
      else if (cnt_en_cc04h)
        cnt_q_cc04h[k] <= kclr_cc04h ? '0 : sum_cc04h[32] ? '1 : sum_cc04h[31:0];
    end
  end

  // ---- The answer --------------------------------------------------------
  // Its valid a cycle after the access is done, its payload a cycle later,
  // read from the registers as they stand after the access.
  logic rv_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) rv_q_cc04h <= 1'b0;
    else          rv_q_cc04h <= av_q_cc03h;
  end
  assign rv_cc04h = rv_q_cc04h;
  // An AND-OR select on the held address: a write and an unmapped address
  // select nothing and read 0.
  logic        rdo_cc03h;
  assign rdo_cc03h = !aop_q_cc03h;
  logic [3:0]  rsel_cc03h;
  assign rsel_cc03h = {aad_q_cc03h == 6'h03, aad_q_cc03h == 6'h02,
                            aad_q_cc03h == 6'h01, aad_q_cc03h == 6'h00} & {4{rdo_cc03h}};
  logic [NK-1:0] ksel_cc03h;
  for (genvar k = 0; k < NK; k++) begin : g_ksel
    assign ksel_cc03h[k] = rdo_cc03h && aad_q_cc03h == 6'(16 + k);
  end
  logic [31:0] rctl_cc04h;
  assign rctl_cc04h = 32'(en_q_cc04h) | (32'(nl_q_cc04h) << 1) | (32'(ilru_q_cc04h) << 2) |
                           (32'(thr_q_cc04h) << 3) | (32'(prom_q_cc04h) << 4) |
                           (32'(tst_q_cc04h) << 5) | (32'(frz_q_cc04h) << 9);
  logic [31:0] rshp_cc04h;
  assign rshp_cc04h = 32'(deg_q_cc04h) | (32'(dist_q_cc04h) << 8) | (32'(smax_q_cc04h) << 16) |
                           (32'(trn_q_cc04h) << 20) | (32'(nst_q_cc04h) << 24);
  logic [31:0] rlim_cc04h;
  assign rlim_cc04h = 32'(infl_q_cc04h) | (32'(rsv_q_cc04h) << 8) | (32'(nq_q_cc04h) << 16);
  logic [31:0] rthr_cc04h;
  assign rthr_cc04h = 32'(epoch_q_cc04h) | (32'(alo_q_cc04h) << 8) | (32'(ahi_q_cc04h) << 16);
  logic [31:0] rd_cc04h;
  always_comb begin
    rd_cc04h = ({32{rsel_cc03h[0]}} & rctl_cc04h) | ({32{rsel_cc03h[1]}} & rshp_cc04h) |
               ({32{rsel_cc03h[2]}} & rlim_cc04h) | ({32{rsel_cc03h[3]}} & rthr_cc04h);
    for (int k = 0; k < NK; k++) rd_cc04h = rd_cc04h | ({32{ksel_cc03h[k]}} & cnt_q_cc04h[k]);
  end
  logic rd_en_cc04h;
  assign rd_en_cc04h = rv_q_cc04h;
  logic [31:0] rdata_q_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (rd_en_cc04h) rdata_q_cc05h <= rd_cc04h;
  end
  assign rdata_cc05h = rdata_q_cc05h;

`ifndef SYNTHESIS
  // One access outstanding (the channel's contract): none arrives while the
  // last one is still being done or answered.
  `CCV_ASSERT(pfcfg_one_access, !(cv_q_cc02h && (av_q_cc03h || rv_q_cc04h)))
  `CCV_COVER(pfcfg_clear, kclr_cc04h)
  `CCV_COVER(pfcfg_frozen_event, kv2_q_cc04h && frz_q_cc04h)
`endif

endmodule
`undef CCV_CLK
`undef CCV_RST
