//===-- ccv_common_err.sv - an SRAM-bearing block's error-event sink -------===//
//
// Spec: AR 370 (6), ruled by Daniel (DA rev 124); docs/design-snapshots/
//       dcu-spec.md, "Machine errors"; docs/rtl-coding-style.md, "Error
//       events: ccv_common_err" (DA rulings TI-474 to TI-476: ECC events go
//       to the fault system, not to BIST).
//
// One unit for a block's N arrays (DCU's 16 data arrays): every SECDED
// decode that finds an error reports it here; this counts and logs them and
// holds the controls, all host-only on the CSR star (IS O-38).
//
// EVENTS. Array k reports an error as a lead and a payload, as every
// interface here does (valid leads payload by a cycle):
//   ev_lead[k]  cycle t: an event's payload comes at t+1 (from the array's
//               own event flop)
//   ev_v[k]     cycle t+1: the payload's own flag, set with ev_lead[k] a
//               cycle before, and only then
//   ev_ue[k]    1: uncorrectable (the decode's ded), 0: corrected (sec)
//   ev_hit[k]   the location was already in the block's recovery table
//               (DCU's UE track table)
//   ev_row[k]   the array row (never an address: a bad bit is physical)
//   ev_syn[k]   the syndrome
// Any number of arrays may report in one cycle (up to 8 of DCU's banks).
//
// REGISTERS, a CSR word each from BASE (CSR word addresses):
//   BASE+0  CE_COUNT   corrected errors, saturating at 2^CNT_W - 1: each
//                      cycle adds the popcount of its CE events. A write
//                      clears it.
//   BASE+1  UE_COUNT   uncorrectable errors, the same.
//   BASE+2  ERR_LOG    the first error since the log was cleared, the
//                      lowest-numbered reporting array first:
//                      [31] valid, [30] overflow (another event came while
//                      it was valid, or beside it in its cycle), [29] UE,
//                      [28] recovery-table hit, [27:24] array, [SYN_W-1:0]
//                      syndrome; all zero while it is not valid. A write
//                      clears it (an event in the same cycle is taken).
//   BASE+3  ERR_ROW    the logged event's row, [ROW_W-1:0] (zero while the
//                      log is not valid).
//   BASE+4  ERR_CTRL   [15:0] the CE alert threshold (0: off): ce_alert is
//                      CE_COUNT >= it; [16] INJECT, write 1: inj_go[array]
//                      pulses once (reads 0); [17] two bits, else one;
//                      [23:20] the injection's array.
// Other words read 0 and ignore writes.
//
// INJECT. inj_go[k] pulses for one cycle; array k flips one bit (inj_two
// 0) or two of the next word it writes, its own logic holding the request
// until that write.
//
// THE CSR STAR (Q-59; rcu_kill's responder): csr_v leads the request a
// cycle, csr_req = {address, write data, write enable} (the address in
// the high bits); the response, csr_rsp = {err, read data, done} (done in
// bit 0, the schema's order; AR 437, TI-806), and its credit come two cycles after the
// request lands, as built, not a contract (a write's read data is not
// defined). err: the word is not one of BASE..BASE+4, or a write to
// ERR_ROW (read-only); such a write changes nothing. One request at a time
// (the star's one credit).
//
// PIPELINE. t: ev_lead lands, ev_any_q (an ungated flop: the leads' OR).
// t+1: the payload, under ev_any_q: the CE and UE vectors, and each group
// of four arrays' lowest reporting array's payload. t+2: the lowest group's
// selected, the counters add their popcounts and saturate, the log takes
// the selection if it is empty, and
// overflow is set. The CSR request is captured under csr_v_q, applied the
// cycle after, and answered the next.
//
// ADOPTION (DCU; DI owns rtl/dcu): dcu_err instantiates one at N = 16,
// ROW_W = 9, SYN_W = 9, its arrays' events on ev_*, the block's CSR star
// port on csr_*, and ce_alert to ccv_dcu_cru_err's ce_alert; each array
// takes inj_go[k] and inj_two into its write path. Its unit:
// test/cg/cg-units.json, err.
//
// Controls (test/vl/vl_err_tb.cpp; check-skel.sh), each of which its bench
// must catch: CCV_CTL_ERR_NOSAT (the counters wrap), CCV_CTL_ERR_OVERWRITE
// (a second error overwrites the log), CCV_CTL_ERR_HIGH_FIRST (the highest
// reporting array is logged), CCV_CTL_ERR_NOERR (err never set).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK clk
`define CCV_RST rst_r

module ccv_common_err #(
  parameter int N = 16,          // arrays, 2 to 16
  parameter int ROW_W = 9,       // row bits, at most 32
  parameter int SYN_W = 9,       // syndrome bits, at most 16
  parameter int CNT_W = 16,      // counter bits, at most 32
  parameter int BASE = 0,        // CE_COUNT's word in the block's window
  localparam int AW = ccv_prelim_pkg::CCV_L_W_CSR_WORD,   // a slot's word (TI-801 (2))
  localparam int DW = ccv_params_pkg::CCV_W_CSR,
  localparam int PW = $clog2(N + 1),
  localparam int IW = $clog2(N),
  localparam int NG = (N + 3) / 4   // groups of four arrays
) (
  input  logic                 clk,
  input  logic                 rst_n,
  // Events: the lead at t, the payload at t+1.
  input  logic [N-1:0]         ev_lead,
  input  logic [N-1:0]         ev_v,
  input  logic [N-1:0]         ev_ue,
  input  logic [N-1:0]         ev_hit,
  input  logic [N*ROW_W-1:0]   ev_row,
  input  logic [N*SYN_W-1:0]   ev_syn,
  // The CSR star.
  input  logic                 csr_v,
  input  logic [AW+DW:0]       csr_req,
  output logic [DW+1:0]        csr_rsp,
  output logic                 csr_credit,
  // Status and injection.
  output logic                 ce_alert,
  output logic [N-1:0]         inj_go,
  output logic                 inj_two
);
  // rst_n flopped before any use (RST-1).
  logic rst_q_n;
  always_ff @(posedge clk) begin
    rst_q_n <= rst_n;
  end
  logic rst_r;
  assign rst_r = !rst_q_n;

  // ---- t: the leads ---------------------------------------------------
  logic ev_any_q;
  always_ff @(posedge clk) begin
    if (rst_r) ev_any_q <= 1'b0;
    else       ev_any_q <= |ev_lead;
  end

  // ---- t+1: the payload, the lowest reporting array of each group of 4 ----
  // Selected in two steps for depth: at t+1, from the inputs, within each
  // group of four arrays; at t+2, from these flops, across the groups.
  // Bank 0 first (CCV_CTL_ERR_HIGH_FIRST: the highest, a control).
  logic [NG-1:0]       gv;
  logic [NG*2-1:0]     gi;
  logic [NG-1:0]       gue, ghit;
  logic [NG*ROW_W-1:0] grow;
  logic [NG*SYN_W-1:0] gsyn;
  always_comb begin
    gv = '0;
    gi = '0;
    gue = '0;
    ghit = '0;
    grow = '0;
    gsyn = '0;
    for (int g = 0; g < NG; g++) begin
`ifdef CCV_CTL_ERR_HIGH_FIRST
      for (int j = 0; j < 4; j++) begin
`else
      for (int j = 3; j >= 0; j--) begin
`endif
        if (4 * g + j < N && ev_v[4 * g + j]) begin
          gv[g] = 1'b1;
          gi[g*2 +: 2] = 2'(j);
          gue[g] = ev_ue[4 * g + j];
          ghit[g] = ev_hit[4 * g + j];
          grow[g*ROW_W +: ROW_W] = ev_row[(4 * g + j) * ROW_W +: ROW_W];
          gsyn[g*SYN_W +: SYN_W] = ev_syn[(4 * g + j) * SYN_W +: SYN_W];
        end
      end
    end
  end

  // One gate: open in the payload's cycle and the one after, which takes
  // the (then empty) vectors back to zero.
  logic [N-1:0]        cev_q, uev_q;
  logic [NG-1:0]       gv_q, gue_q, ghit_q;
  logic [NG*2-1:0]     gi_q;
  logic [NG*ROW_W-1:0] grow_q;
  logic [NG*SYN_W-1:0] gsyn_q;
  logic [N-1:0] evs;
  assign evs = cev_q | uev_q;
  logic any;
  assign any = |evs;
  // Two or more events in the cycle: all but the logged one overflow.
  logic multi;
  assign multi = (evs & (evs - N'(1))) != '0;
  logic pay_en;
  assign pay_en = ev_any_q | any;
  always_ff @(posedge clk) begin
    if (rst_r) begin
      cev_q <= '0;
      uev_q <= '0;
    end else if (pay_en) begin
      cev_q  <= ev_v & ~ev_ue;
      uev_q  <= ev_v & ev_ue;
      gv_q   <= gv;
      gi_q   <= gi;
      gue_q  <= gue;
      ghit_q <= ghit;
      grow_q <= grow;
      gsyn_q <= gsyn;
    end
  end
  // t+2: across the groups.
  logic [IW-1:0]    larr;
  logic             lue, lhit;
  logic [ROW_W-1:0] lrow;
  logic [SYN_W-1:0] lsyn;
  always_comb begin
    larr = '0;
    lue = 1'b0;
    lhit = 1'b0;
    lrow = '0;
    lsyn = '0;
`ifdef CCV_CTL_ERR_HIGH_FIRST
    for (int g = 0; g < NG; g++) begin
`else
    for (int g = NG - 1; g >= 0; g--) begin
`endif
      if (gv_q[g]) begin
        larr = IW'(4 * g) | IW'(gi_q[g*2 +: 2]);
        lue  = gue_q[g];
        lhit = ghit_q[g];
        lrow = grow_q[g*ROW_W +: ROW_W];
        lsyn = gsyn_q[g*SYN_W +: SYN_W];
      end
    end
  end

  // ---- The CSR request: captured, then applied --------------------------
  logic          csr_v_q, cgo_q;
  logic [AW+DW:0] creq_q;
  always_ff @(posedge clk) begin
    if (rst_r) csr_v_q <= 1'b0;
    else       csr_v_q <= csr_v;
  end
  // The request, taken once; cgo_q marks the cycle it is applied in.
  logic creq_en;
  assign creq_en = csr_v_q;
  always_ff @(posedge clk) begin
    if (creq_en) creq_q <= csr_req;
  end
  logic cgo_en;
  assign cgo_en = csr_v_q | cgo_q;
  always_ff @(posedge clk) begin
    if (rst_r) cgo_q <= 1'b0;
    else if (cgo_en) cgo_q <= csr_v_q;
  end
  logic [AW-1:0] caddr;
  assign caddr = creq_q[DW+1 +: AW];
  /* verilator lint_off UNUSEDSIGNAL */
  logic [DW-1:0] cwd;   // the bits ERR_CTRL defines
  assign cwd = creq_q[1 +: DW];
  /* verilator lint_on UNUSEDSIGNAL */
  logic          cwe;
  assign cwe = creq_q[0];
  logic wr_ce;
  assign wr_ce = cgo_q & cwe & (caddr == AW'(BASE));
  logic wr_ue;
  assign wr_ue = cgo_q & cwe & (caddr == AW'(BASE + 1));
  logic wr_log;
  assign wr_log = cgo_q & cwe & (caddr == AW'(BASE + 2));
  logic wr_ctrl;
  assign wr_ctrl = cgo_q & cwe & (caddr == AW'(BASE + 4));

  // ---- t+2: the counters ------------------------------------------------
  logic [CNT_W-1:0] ce_q, ue_q;
  function automatic logic [CNT_W-1:0] add_sat(input logic [CNT_W-1:0] c,
                                               input logic [N-1:0] ev);
    logic [PW-1:0] n;
    logic [CNT_W:0] s;
    n = '0;
    for (int k = 0; k < N; k++) n = n + PW'(ev[k]);
    s = {1'b0, c} + (CNT_W + 1)'(n);
`ifdef CCV_CTL_ERR_NOSAT
    add_sat = s[CNT_W-1:0];
`else
    add_sat = s[CNT_W] ? {CNT_W{1'b1}} : s[CNT_W-1:0];
`endif
  endfunction
`ifdef CCV_CTL_ERR_NOSAT
  logic ce_full, ue_full;
  assign ce_full = 1'b0;
  assign ue_full = 1'b0;
`else
  logic ce_full, ue_full;
  assign ce_full = &ce_q;
  assign ue_full = &ue_q;
`endif
  logic ce_en;
  assign ce_en = (|cev_q & ~ce_full) | wr_ce;
  logic ue_en;
  assign ue_en = (|uev_q & ~ue_full) | wr_ue;
  always_ff @(posedge clk) begin
    if (rst_r) ce_q <= '0;
    else if (ce_en) ce_q <= wr_ce ? '0 : add_sat(ce_q, cev_q);
  end
  always_ff @(posedge clk) begin
    if (rst_r) ue_q <= '0;
    else if (ue_en) ue_q <= wr_ue ? '0 : add_sat(ue_q, uev_q);
  end

  // ---- t+2: the first-error log -----------------------------------------
  logic             log_v_q, log_ue_q, log_hit_q, ovf_q;
  logic [IW-1:0]    log_arr_q;
  logic [ROW_W-1:0] log_row_q;
  logic [SYN_W-1:0] log_syn_q;
`ifdef CCV_CTL_ERR_OVERWRITE
  logic log_take;
  assign log_take = any | wr_log;
`else
  logic log_take;
  assign log_take = (any & ~log_v_q) | wr_log;
`endif
  // Overflow: an event while the log holds one, or beside the logged one.
  logic ovf_take;
  assign ovf_take = wr_log | (any & ~ovf_q & (log_v_q | multi));
  // One gate for the log and its overflow bit.
  logic log_en;
  assign log_en = log_take | ovf_take;
  always_ff @(posedge clk) begin
    if (rst_r) begin
      log_v_q   <= 1'b0;
      log_ue_q  <= 1'b0;
      log_hit_q <= 1'b0;
      log_arr_q <= '0;
      log_row_q <= '0;
      log_syn_q <= '0;
      ovf_q     <= 1'b0;
    end else if (log_en) begin
      log_v_q   <= log_take ? any : log_v_q;
      log_ue_q  <= log_take ? lue : log_ue_q;
      log_hit_q <= log_take ? lhit : log_hit_q;
      log_arr_q <= log_take ? larr : log_arr_q;
      log_row_q <= log_take ? lrow : log_row_q;
      log_syn_q <= log_take ? lsyn : log_syn_q;
      ovf_q     <= !ovf_take ? ovf_q : wr_log ? any & multi : 1'b1;
    end
  end

  // ---- ERR_CTRL and INJECT ----------------------------------------------
  logic [15:0]   thr_q;
  logic          two_q;
  logic [IW-1:0] iarr_q;
  logic ctrl_en;
  assign ctrl_en = wr_ctrl;
  always_ff @(posedge clk) begin
    if (rst_r) begin
      thr_q  <= '0;
      two_q  <= 1'b0;
      iarr_q <= '0;
    end else if (ctrl_en) begin
      thr_q  <= cwd[15:0];
      two_q  <= cwd[17];
      iarr_q <= cwd[20 +: IW];
    end
  end
  // inj_go: the array's pulse, the cycle after the write that asks it.
  logic [N-1:0] go_q;
  logic go_en;
  assign go_en = (wr_ctrl & cwd[16]) | (|go_q);
  always_ff @(posedge clk) begin
    if (rst_r) go_q <= '0;
    else if (go_en) go_q <= wr_ctrl & cwd[16] ? N'(1) << cwd[20 +: IW] : '0;
  end
  assign inj_go  = go_q;
  assign inj_two = two_q;

  // ce_alert: status only (AR 370), a cycle after the count or threshold.
  logic alert_q;
  always_ff @(posedge clk) begin
    if (rst_r) alert_q <= 1'b0;
    else       alert_q <= (thr_q != '0) && (32'(ce_q) >= 32'(thr_q));
  end
  assign ce_alert = alert_q;

  // ---- The response -----------------------------------------------------
  logic [DW-1:0] rd;
  always_comb begin
    rd = '0;
    if (caddr == AW'(BASE))     rd = DW'(ce_q);
    if (caddr == AW'(BASE + 1)) rd = DW'(ue_q);
    if (caddr == AW'(BASE + 2) && log_v_q) begin
      rd[31]       = log_v_q;
      rd[30]       = ovf_q;
      rd[29]       = log_ue_q;
      rd[28]       = log_hit_q;
      rd[24 +: IW] = log_arr_q;
      rd[SYN_W-1:0] = log_syn_q;
    end
    if (caddr == AW'(BASE + 3) && log_v_q) rd = DW'(log_row_q);
    if (caddr == AW'(BASE + 4)) begin
      rd[15:0]     = thr_q;
      rd[17]       = two_q;
      rd[20 +: IW] = iarr_q;
    end
  end
  // err (TI-806): a word this unit does not map, or a write to ERR_ROW.
  // The offset wraps below BASE, so one compare covers both ends.
  logic [AW-1:0] coff;
  assign coff = caddr - AW'(BASE);
  logic cbad;
`ifdef CCV_CTL_ERR_NOERR
  assign cbad = 1'b0;
`else
  assign cbad = (coff > AW'(4)) | (cwe & (coff == AW'(3)));
`endif
  // The response's data and err, taken for every request (a write's data
  // is not defined).
  logic          done_q, rerr_q;
  logic [DW-1:0] rdata_q;
  logic rdata_en;
  assign rdata_en = cgo_q;
  always_ff @(posedge clk) begin
    if (rdata_en) begin
      rdata_q <= rd;
      rerr_q  <= cbad;
    end
  end
  logic done_en;
  assign done_en = cgo_q | done_q;
  always_ff @(posedge clk) begin
    if (rst_r) done_q <= 1'b0;
    else if (done_en) done_q <= cgo_q;
  end
  assign csr_rsp    = {rerr_q, rdata_q, done_q};
  assign csr_credit = done_q;

  // ---- Contracts --------------------------------------------------------
  // A payload's flags only with its lead, a cycle on.
  `CCV_ASSERT(err_ev_v_with_lead, ev_any_q || ev_v == '0)
  `CCV_ASSERT_KNOWN(err_ev_lead_known, ev_lead)
  `CCV_ASSERT_KNOWN(err_csr_v_known, csr_v)
  // One request at a time: none lands while one is in flight.
  `CCV_ASSERT(err_csr_one, !(csr_v_q && (cgo_q || done_q)))
endmodule
`undef CCV_CLK
`undef CCV_RST
