//===-- dec_emit.sv - DEC's selection and its six uop senders --------------===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (FA, revs 62-70):
//       items 1, 6, 7, 8 and 12 for this module; D10, D11 (4)-(5), D12
//       (5)-(8) the selection's rule (rtl/include/dec_sel.svh).
// Model: sim/dec/dec_core.cpp, select() and emit(); dec_block.cpp's send.
//
// D13 ITEM 11, STEP 3 (with step 2, sel_fn and dec_slot's pop).
//
// What it holds:
//   - the round-robin pointer (ptr), a tier-1 slot a cycle (D11 (5));
//   - the pair-wait flags and their order (fl, old; D12 (5));
//   - each output slot's credit view for the selection (cv): the credit E
//     will hold next cycle, from its sender's count;
//   - the selection's copy (sel_fn) and its flops: per output slot the
//     walk as E reads it (ep: each slot's start and ends, the flags'
//     ranks), from which E makes the picks (dec_pick: tier-1 slot and head
//     one-hot, sibling), a cycle later their copy for the payload (pq);
//   - the six ccv_dec_ooe_uop senders (ccv_common_cr_src, a no_flop end:
//     FLOPPED 0, REG_LATE) and the sibling formation (dec_fn.svh's
//     dec_uop_of) into their payload registers.
//
// TIMING (dec_core.h; D13 (12)). At X2 (t+2) the selection reads the
// pointer, the credit view and the flags (this module's flops, each sent
// to every dec_slot as a kept copy, D13 (7)), and each dec_slot's head
// state and x_new; it flops its walk (ep). At E (t+3) the picks are made
// from ep and the view it used (cve; dec_pick), and each pick goes
// (cr_src's go, the valid a cycle later) with its head's lead fields,
// read through dec_slot's rdo, unless the kill's clear takes its tier-1
// slot this cycle (kx: the model's clearKilled drops E's sends). A cycle
// after (t+4) the payload register loads the pick's uop, the entry read
// through dec_slot's rdp; the port carries it at t+5, the lead fields
// beside the valid at t+4.
//
// THE CREDIT VIEW. cv[s] is the sender's ok_q of the next cycle with no
// credit arriving this cycle: the count's next value less this cycle's
// send, under REG_LATE's rule (ccv_common_cr_nxt: ok = nxt >= 2 || (nxt ==
// 1 && !ok_q)). A credit arriving in X2's cycle is counted a cycle later,
// so the view never names a slot E cannot send on (E never holds). ok_q
// is cr_src's own; ok is its shadow here, from the same terms.
//
// THE KILL. dec_slot's kx says its clear takes the slot this cycle: the
// selection offers nothing of it (sel_fn), and E sends none of its picks.
// No other kill state is needed here (D13 (9)'s capture is dec_slot's).
//
// Clock gating (D13 (8)): E's state, its view, the flags and their copies
// are one gate, enabled while any slot offered anything or might (bz, a
// flop of every slot's head count, x_new and receiver: a superset of what
// the next selection sees), or E may hold a pick (bzq, bz a cycle late);
// the payload picks (pq) by bzq. The senders' payloads are cr_src's. The pointer, the credit view
// and its shadow, bz and the reset are ungated control within the 2%.
//
// Reset: rst_n is flopped twice (RST-1).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_interfaces.svh"
`include "dec_types.svh"
`include "ccv_ops_pkg.sv"
`include "dec_sel.svh"
`define CCV_CLK dec_core_clk
`define CCV_RST rst_r02h
module dec_emit
  import ccv_ops_pkg::*;
#(
  parameter int DO = ccv_params_pkg::CCV_CREDIT_DEPTH,      // each dec_ooe_uop slot's credit depth
  localparam int NT = DEC_NT,
  localparam int NO = DEC_NO,
  localparam int NH = DEC_NHS,
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,
  localparam int WEP = ccv_prov_pkg::CCV_P_W_FETCH_EPOCH,
  localparam int WL = WW + WEP,                                // a head's lead fields
  localparam int WE = $bits(dec_entry_t),
  localparam int WU = $bits(ccv_dec_ooe_uop_t),
  localparam int WP = WU - WL,                                 // the payload past the lead
  localparam int CW = $clog2(DO + 1)
) (
  input  logic                     dec_core_clk,
  input  logic                     rst_n,
  // From each dec_slot k: its clear, head state and x_new (the selection's
  // inputs), at E its heads' lead fields, a cycle later its picked entries.
  input  logic [NT-1:0]            kx_cd02h,
  input  logic [NT*DEC_W_QS-1:0]   qs_cd02h,
  input  logic [NT*DEC_W_XN-1:0]   xn_cd01h,
  input  logic [NT*NH*WL-1:0]      lead_cd02h,   // slot k head i at [(k*NH+i)*WL +: WL]
  input  logic [NT*NH*WE-1:0]      head_cd03h,   // slot k head i at [(k*NH+i)*WE +: WE]
  // To every dec_slot: the selection's inputs of this module's, kept copies.
  output logic [1:0]               sl_ptr_cd02h,
  output logic [NO-1:0]            sl_cred_cd02h,
  output logic [NT-1:0]            sl_flag_cd02h,
  output logic [NT*NT-1:0]         sl_older_cd02h,
  // ccv_dec_ooe_uop, slot s at bit s and [s*WU +: WU].
  output logic [NO-1:0]            uop_valid,
  output logic [NO*WU-1:0]         uop_payload,
  input  logic [NO-1:0]            uop_credit,
  input  logic [NO-1:0]            uop_stall
);

  `include "dec_fn.svh"

  // ---- Reset (RST-1: two stages) ----------------------------------------
  logic rst_cr01h_n;
  logic rstd_cr02h_n;
  always_ff @(posedge dec_core_clk) begin
    rst_cr01h_n  <= rst_n;
    rstd_cr02h_n <= rst_cr01h_n;
  end
  logic rst_r02h;
  assign rst_r02h = !rstd_cr02h_n;

  // ---- The pointer: a tier-1 slot a cycle, two copies (* keep *) --------
  (* keep *) logic [1:0] ptr_cd02h;
  (* keep *) logic [1:0] ptp_cd02h;    // the ports'
  always_ff @(posedge dec_core_clk) begin
    ptr_cd02h <= rst_r02h ? '0 : ptr_cd02h + 2'd1;
    ptp_cd02h <= rst_r02h ? '0 : ptp_cd02h + 2'd1;
  end
  assign sl_ptr_cd02h = ptp_cd02h;

  // ---- The senders and the credit view ----------------------------------
  (* keep *) logic [NO-1:0] cv_cd02h;  // E holds a credit next cycle: the selection's
  (* keep *) logic [NO-1:0] cvp_cd02h; // the ports'
  assign sl_cred_cd02h = cvp_cd02h;
  logic [NO-1:0] go_cd03h;
  logic [NO-1:0] want_cd03h;
  logic [NO*WL-1:0] ld_cd03h;          // each pick's lead fields
  logic [NO*WP-1:0] pd_cd04h;          // each pick's payload past the lead
  for (genvar s = 0; s < NO; s++) begin : g_s
    logic [CW-1:0] count_cd03h;
    logic [WL-1:0] lo_cd04h;
    logic [WP-1:0] po_cd05h;
    /* verilator lint_off UNUSEDSIGNAL */
    logic thr_cd03h;
    /* verilator lint_on UNUSEDSIGNAL */
    ccv_common_cr_src #(
      .FLOPPED(1'b0), .DEPTH(DO), .AVAIL("REG_LATE"), .PAY_W(WP), .LEAD_W(WL)
    ) u_src (
      .clk(dec_core_clk), .rst_n(!rst_r02h),
      .want(want_cd03h[s]), .stall(uop_stall[s]), .credit_in(uop_credit[s]),
      .refund_n(1'b0), .lead_d(ld_cd03h[s*WL +: WL]), .pay_d(pd_cd04h[s*WP +: WP]),
      .go(go_cd03h[s]), .valid_o(uop_valid[s]), .lead_o(lo_cd04h), .pay_o(po_cd05h),
      .count_q(count_cd03h), .thr_q(thr_cd03h)
    );
    // The port: the lead fields beside the valid, the rest a cycle later.
    ccv_dec_ooe_uop_t u_cd05h;
    assign u_cd05h = dec_unlead(lo_cd04h, po_cd05h);
    assign uop_payload[s*WU +: WU] = u_cd05h;
    // The count's next value with this cycle's credit, the shadow of
    // cr_src's ok, and the view: the next cycle's ok with no credit then.
    logic [CW+1:0] nxt_cd03h, n2_cd03h;
    logic okn_cd03h, ok_cd03h, cvn_cd03h;
    assign nxt_cd03h = (CW + 2)'(count_cd03h) + (CW + 2)'(uop_credit[s]) - (CW + 2)'(uop_valid[s]);
    assign okn_cd03h = nxt_cd03h >= (CW + 2)'(2) || (nxt_cd03h == (CW + 2)'(1) && !ok_cd03h);
    assign n2_cd03h  = nxt_cd03h - (CW + 2)'(go_cd03h[s]);
    assign cvn_cd03h = n2_cd03h >= (CW + 2)'(2) || (n2_cd03h == (CW + 2)'(1) && !okn_cd03h);
    always_ff @(posedge dec_core_clk) begin
      ok_cd03h       <= rst_r02h ? 1'b1 : okn_cd03h;
      cv_cd02h[s]    <= rst_r02h ? 1'b1 : cvn_cd03h;
      cvp_cd02h[s]   <= rst_r02h ? 1'b1 : cvn_cd03h;
    end
    // E: never a stall (the selection cannot see one coming; see EI's row).
    `CCV_ASSERT(dec_emit_no_stall, !(want_cd03h[s] && uop_stall[s]))
    `CCV_ASSERT(dec_emit_cv, !(want_cd03h[s] && !go_cd03h[s]))
  end

  // The port's payload: the lead fields at their places, the rest between.
  function automatic ccv_dec_ooe_uop_t dec_unlead(input logic [WL-1:0] l, input logic [WP-1:0] p);
    localparam int WB = ccv_params_pkg::CCV_W_VA + ccv_params_pkg::CCV_W_LANE_MASK;
    logic [WU-1:0] u;
    u = {l[WL-1 -: WW], p[WP-1 -: WB], l[WEP-1:0], p[WP-WB-1:0]};
    dec_unlead = u;
  endfunction
  function automatic logic [WP-1:0] dec_lead_off(input ccv_dec_ooe_uop_t u);
    localparam int WB = ccv_params_pkg::CCV_W_VA + ccv_params_pkg::CCV_W_LANE_MASK;
    logic [WU-1:0] b;
    b = u;
    dec_lead_off = {b[WU-WW-1 -: WB], b[WU-WW-WB-WEP-1:0]};
  endfunction

  // ---- The selection (D13 (6)) ------------------------------------------
  (* keep *) logic [NT-1:0] fl_cd02h;        // the pair-wait flags
  (* keep *) logic [NT*NT-1:0] old_cd02h;    // older[a*NT+b]: flag a set before b
  (* keep *) logic [NT-1:0] flp_cd02h;       // the ports'
  (* keep *) logic [NT*NT-1:0] olp_cd02h;
  assign sl_flag_cd02h  = flp_cd02h;
  assign sl_older_cd02h = olp_cd02h;
  dec_sel_t sel_cd02h;
  assign sel_cd02h = dec_sel(ptr_cd02h, dec_ct(cv_cd02h), fl_cd02h, old_cd02h, kx_cd02h, qs_cd02h, xn_cd01h);

  // bz: the next selection may offer something (a slot's queue holds
  // unselected entries, or X1 or a receiver an instruction).
  logic bz_cd02h;
  logic bzn_cd02h;
  always_comb begin
    bzn_cd02h = 1'b0;
    for (int k = 0; k < NT; k++) begin
      dec_qs_t q;
      dec_xn_t x;
      q = qs_cd02h[k*DEC_W_QS +: DEC_W_QS];
      x = xn_cd01h[k*DEC_W_XN +: DEC_W_XN];
      bzn_cd02h = bzn_cd02h | q.c[0] | (x.v != '0) | x.r;
    end
  end
  always_ff @(posedge dec_core_clk) begin
    bz_cd02h <= rst_r02h | bzn_cd02h;
  end

  // E's state and the view it was made with (the picks' credit tables),
  // under one gate: enabled while the selection may offer (bz) or E may
  // hold a pick (bzq, bz a cycle late: a superset of E's picks).
  logic bzq_cd03h;
  always_ff @(posedge dec_core_clk) begin
    bzq_cd03h <= rst_r02h | bz_cd02h;
  end
  dec_ep_t ep_cd03h;
  logic [NO-1:0] cve_cd03h;
  // The picks' (slot, head), made at X2 (cr_src's want reads a flop).
  logic [NO*DEC_W_PICK-1:0] px_cd02h;
  assign px_cd02h = dec_pick(sel_cd02h.ep, dec_ct(cv_cd02h));
  logic [NT*NH-1:0] oh_cd03h [NO];
  logic sl_en_cd02h;
  assign sl_en_cd02h = bz_cd02h | bzq_cd03h;
  always_ff @(posedge dec_core_clk) begin
    if (sl_en_cd02h) begin
      ep_cd03h  <= rst_r02h ? '0 : sel_cd02h.ep;
      for (int s = 0; s < NO; s++)
        oh_cd03h[s] <= rst_r02h ? '0 : px_cd02h[s*DEC_W_PICK + 4 +: NT*NH];
      cve_cd03h <= rst_r02h ? '0 : cv_cd02h;
      fl_cd02h  <= rst_r02h ? '0 : sel_cd02h.flag;
      flp_cd02h <= rst_r02h ? '0 : sel_cd02h.flag;
      old_cd02h <= rst_r02h ? '0 : sel_cd02h.older;
      olp_cd02h <= rst_r02h ? '0 : sel_cd02h.older;
    end
  end

  // ---- E (t+3): the picks, each goes with its head's lead fields --------
  logic [NO*DEC_W_PICK-1:0] pkv_cd03h;
  assign pkv_cd03h = dec_pick(ep_cd03h, dec_ct(cve_cd03h));
  dec_pick_t pk_cd03h [NO];
  logic [NT*NH-1:0] kxh_cd02h;                // the heads the kill's clear takes
  for (genvar h = 0; h < NT*NH; h++) begin : g_kxh
    assign kxh_cd02h[h] = kx_cd02h[h / NH];
  end
  for (genvar s = 0; s < NO; s++) begin : g_e
    // The one-hot from X2's flops, the sibling from E's (dec_pick again).
    assign pk_cd03h[s].oh = oh_cd03h[s];
    assign pk_cd03h[s].j  = pkv_cd03h[s*DEC_W_PICK +: 4];
    assign want_cd03h[s] = (pk_cd03h[s].oh & ~kxh_cd02h) != '0;
    always_comb begin
      ld_cd03h[s*WL +: WL] = '0;
      for (int h = 0; h < NT*NH; h++)
        ld_cd03h[s*WL +: WL] = ld_cd03h[s*WL +: WL] | ({WL{pk_cd03h[s].oh[h]}} & lead_cd02h[h*WL +: WL]);
    end
  end

  // ---- The payload (t+4): the pick's entry, its sibling's uop ----------
  // pq: E's picks a cycle later, enabled while E may hold one (bzq; the
  // valid is go's, and the payload register loads under the valid flop).
  dec_pick_t pq_cd04h [NO];
  always_ff @(posedge dec_core_clk) begin
    if (bzq_cd03h)
      for (int s = 0; s < NO; s++) pq_cd04h[s] <= pk_cd03h[s];
  end
  for (genvar s = 0; s < NO; s++) begin : g_p
    logic [WE-1:0] e_cd04h;
    always_comb begin
      e_cd04h = '0;
      for (int h = 0; h < NT*NH; h++)
        e_cd04h = e_cd04h | ({WE{pq_cd04h[s].oh[h]}} & head_cd03h[h*WE +: WE]);
    end
    assign pd_cd04h[s*WP +: WP] = dec_lead_off(dec_uop_of(e_cd04h, pq_cd04h[s].j));
  end

endmodule

`undef CCV_CLK
`undef CCV_RST
