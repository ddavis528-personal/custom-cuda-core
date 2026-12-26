//===-- dec_emit.sv - DEC's selection and its six uop senders --------------===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (FA, revs 62-70):
//       items 1, 6, 7, 8 and 12 for this module; D10, D11 (4)-(5), D12
//       (5)-(8) the selection's rule (rtl/include/dec_sel.svh); D14 (1)-(2)
//       and D15 (1)-(3) (revs 71-72): the heads, the picks, the index
//       list and the kill.
// Model: sim/dec/dec_core.cpp, select() and emit(); dec_block.cpp's send.
//
// D13 ITEM 11, STEP 3 (with step 2, sel_fn and dec_slot's pop).
//
// What it holds:
//   - the round-robin pointer (ptr), a tier-1 slot on each cycle some
//     tier-1 slot holds an instruction, held otherwise (D11 (5) as DEC
//     rev 98 amends it: it is on dec_core_clk, which sleeps only when no
//     slot holds one, so it stays the model's through any sleep);
//   - the pair-wait flags and their order (fl, old; D12 (5));
//   - each output slot's credit view for the selection (cv): the credit E
//     will hold next cycle, from its sender's count;
//   - the selection's copy (sel_fn) and its flops: per output slot the
//     walk as E reads it (ep: each slot's start and ends, the flags'
//     ranks) and the picks' one-hot (oh: tier-1 slot and head), from which
//     E makes each pick's sibling (dec_pick);
//   - each dec_slot's offered heads' entries (hd, D15 (1)), and E's picked
//     entries and siblings (pe, pj) for the payload;
//   - the six ccv_dec_ooe_uop senders (ccv_common_cr_src, a no_flop end:
//     FLOPPED 0, REG_LATE) and the sibling formation (dec_fn.svh's
//     dec_uop_of, its k-th register a 16:1 mux of the entry's index list,
//     D15 (2); 12.3 NGD alone) into their payload registers.
//
// TIMING (dec_core.h; D13 (12)). At X2 (t+2) the selection reads the
// pointer, the credit view and the flags (this module's flops, each sent
// to every dec_slot as a kept copy, D13 (7)), and each dec_slot's head
// state and x_new; it flops its walk (ep). At E (t+3) the picks are made
// from ep and the view it used (cve; dec_pick), and each pick goes
// (cr_src's go, the valid a cycle later) with its head's lead fields,
// from the heads' entries flopped at X2 (hd), unless the head is killed
// (kd: the model's clearKilled drops E's sends); the picked entry is
// flopped (pe). A cycle after (t+4) the
// payload register loads the pick's uop, formed from pe; the port carries
// it at t+5, the lead fields beside the valid at t+4.
//
// THE CREDIT VIEW. cv[s] is the sender's ok_q of the next cycle with no
// credit arriving this cycle: the count's next value less this cycle's
// send, under REG_LATE's rule (ccv_common_cr_nxt: ok = nxt >= 2 || (nxt ==
// 1 && !ok_q)). A credit arriving in X2's cycle is counted a cycle later,
// so the view never names a slot E cannot send on (E never holds). ok_q
// is cr_src's own; ok is its shadow here, from the same terms.
//
// THE KILL (D15 (3)). dec_slot's kx says its clear takes the slot this
// cycle: the selection offers nothing of it (sel_fn). E's sends are this
// module's own: ccv_dec's kv_q says the mask is on its wire (t+1), this
// module's own flop of it (kc) is the clear (t+2), and from t+2 through
// the ack (ka, counted as dec_slot counts it) the held mask is ccv_dec's
// mask flop, read as data (DEC rev 92). Each head carries a killed bit (kd), set as it
// loads from its dec_slot: at t+1 (when every head loads, held or not) if
// the wire's mask names its warp, from t+2 to the ack if dm names it. E's picks of a killed head neither go (want)
// nor lead (lead_d), so want and lead_d read only this module's flops.
//
// Clock gating (D13 (8)): E's state, its view, the flags and their copies
// are one gate, enabled while any slot offered anything or might (bz, a
// flop of every slot's head count, x_new and receiver: a superset of what
// the next selection sees), or E may hold a pick (bzq, bz a cycle late).
// Each slot's heads (hd) and their killed bits load when they may change
// (pf, ar) and at the kill's t+1 (kl); each output
// slot's picked entry (pe, pj) by its pick (oh). The senders' payloads are cr_src's. The pointer, the credit view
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
  localparam int CW = $clog2(DO + 1),
  localparam int NW = 32,                                      // kill_warp_mask's warps
  localparam int LAT = ccv_params_pkg::CCV_LAT_HOP             // lat(ccv_fet_dec_instr): the ack's
) (
  input  logic                     dec_core_clk,
  input  logic                     rst_n,
  // The kill (DEC rev 92): ccv_dec's detector, its kv_q (kill_valid a
  // cycle late) and its mask flop (from t+2, held to the next kill), each
  // this module's kept copy; and the mask on its wire at t+1, read as data.
  input  logic                     kvq,
  input  logic [NW-1:0]            kmq,
  input  logic [NW-1:0]            kill_warp_mask,
  // From each dec_slot k: its four candidate maps and its none (the
  // selection's input, selected here, DEC rev 77 (i)), its
  // clear, head state and x_new (the busy and arrival terms), and its
  // offered heads' entries, flopped here at X2's edge.
  input  logic [NT*4*DEC_W_SM-1:0] sm_cd02h,     // slot k's candidate c at [(k*4+c)*DEC_W_SM +: DEC_W_SM]
  input  logic [NT*DEC_NSN-1:0]    smn_cd02h,    // and whether it offers none (DEC_NSN copies)
  input  logic [NT-1:0]            kx_cd02h,
  input  logic [NT*DEC_W_QS-1:0]   qs_cd02h,
  input  logic [NT*DEC_W_XN-1:0]   xn_cd01h,
  input  logic [NT*NH*WE-1:0]      hd_cd02h,     // slot k head i at [(k*NH+i)*WE +: WE]
  input  logic [NT*NH*WW-1:0]      hw_cd02h,     // and its warp_id, at [(k*NH+i)*WW +: WW]
  input  logic [NT-1:0]            ne_cd02h,     // slot k holds an entry (the pointer's step, DEC rev 98)
  // To every dec_slot: the selection's inputs of this module's, kept
  // copies; the credit view a cycle early (the maps are made from it).
  output logic [1:0]               sl_ptr_cd02h,
  output logic [NO-1:0]            sl_cc_cd01h,
  output logic [NT-1:0]            sl_flag_cd02h,
  output logic [NT*NT-1:0]         sl_older_cd02h,
  // ccv_dec_ooe_uop, slot s at bit s and [s*WU +: WU].
  // Busy, for dec_ctl's quiesced: the selection may offer, E may hold a
  // pick or send, or a link credit is not yet home (DEC rev 92 (1)).
  output logic                     ebz_cd03h,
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
  logic [1:0] pst_cd02h;                // the step: 1 on a cycle some tier-1 slot holds an entry
  assign pst_cd02h = {1'b0, ne_cd02h != '0};
  always_ff @(posedge dec_core_clk) begin
    ptr_cd02h <= rst_r02h ? '0 : ptr_cd02h + pst_cd02h;
    ptp_cd02h <= rst_r02h ? '0 : ptr_cd02h + pst_cd02h;   // from ptr: two self-counting copies merge
  end
  // The pops' copies, each set of the receivers' groups from its own copy
  // of the pointer (dec_pov: each its own last gates, so a pop's fanout to
  // its copies splits three ways; DEC rev 81 (gamma)).
  // A fourth copy for the picks' holds (dec_hold, a slot a copy).
  localparam int NV = 3;
  logic [1:0] ptv_cd02h [NV + 1];
  for (genvar v = 0; v <= NV; v++) begin : g_ptv
    (* keep *) logic [1:0] pq_cd02h;
    always_ff @(posedge dec_core_clk) begin
      pq_cd02h <= rst_r02h ? '0 : ptr_cd02h + pst_cd02h;
    end
    assign ptv_cd02h[v] = pq_cd02h;
    `CCV_ASSERT(dec_emit_ptv, pq_cd02h == ptr_cd02h)
  end
  assign sl_ptr_cd02h = ptp_cd02h;

  // ---- The senders and the credit view ----------------------------------
  // The plain view (cv: E holds a credit next cycle; the bench's) and
  // the conservative one ((c1): cc, the selection's a cycle after next,
  // two copies: this module's and the ports').
  /* verilator lint_off UNUSEDSIGNAL */
  logic [NO-1:0] cv_cd04h;
  /* verilator lint_on UNUSEDSIGNAL */
  (* keep *) logic [NO-1:0] cc_cd01h;
  (* keep *) logic [NO-1:0] ccp_cd01h;
  assign sl_cc_cd01h = ccp_cd01h;
  logic [NO-1:0] go_cd03h;
  logic [NO-1:0] want_cd03h;
  logic [NO*WL-1:0] ld_cd03h;          // each pick's lead fields
  logic [NO*WP-1:0] pd_cd04h;          // each pick's payload past the lead
  logic [NO-1:0] crn_cd03h;            // a link credit not yet home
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
    assign crn_cd03h[s] = count_cd03h != CW'(DO);
    // The port: the lead fields beside the valid, the rest a cycle later.
    ccv_dec_ooe_uop_t u_cd05h;
    assign u_cd05h = dec_unlead(lo_cd04h, po_cd05h);
    assign uop_payload[s*WU +: WU] = u_cd05h;
    // The count's next value with this cycle's credit, the shadow of
    // cr_src's ok, and the plain view: the next cycle's ok with no credit
    // then. The conservative view ((c1), D14 (3)): the count two cycles on,
    // less a send next cycle, with no credit before, still 2 (ok then
    // with no hysteresis): n2 at least 3. It is the selection's a cycle
    // after next (the maps are made from it next cycle), so E never holds.
    logic [CW+1:0] nxt_cd03h, n2_cd03h;
    logic okn_cd03h, ok_cd03h, cvn_cd03h;
    assign nxt_cd03h = (CW + 2)'(count_cd03h) + (CW + 2)'(uop_credit[s]) - (CW + 2)'(uop_valid[s]);
    assign okn_cd03h = nxt_cd03h >= (CW + 2)'(2) || (nxt_cd03h == (CW + 2)'(1) && !ok_cd03h);
    // want, not go: they are equal (dec_emit_cv), and want keeps the
    // credit loop inside this module, where its declaration is checked.
    assign n2_cd03h  = nxt_cd03h - (CW + 2)'(want_cd03h[s]);
    assign cvn_cd03h = n2_cd03h >= (CW + 2)'(2) || (n2_cd03h == (CW + 2)'(1) && !okn_cd03h);
    always_ff @(posedge dec_core_clk) begin
      ok_cd03h       <= rst_r02h ? 1'b1 : okn_cd03h;
      cv_cd04h[s]    <= rst_r02h ? 1'b1 : cvn_cd03h;
      cc_cd01h[s]    <= !rst_r02h && n2_cd03h >= (CW + 2)'(3);
      ccp_cd01h[s]   <= !rst_r02h && n2_cd03h >= (CW + 2)'(3);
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
  (* keep *) logic [NT-1:0] flb_cd02h;       // fvw's second set's (separate registers: each
  (* keep *) logic [NT-1:0] flc_cd02h;       // its own fl & v0, the sets' fanout apart), third's
  (* keep *) logic [NT*NT-1:0] olp_cd02h;
  assign sl_flag_cd02h  = flp_cd02h;
  assign sl_older_cd02h = olp_cd02h;
  // The view's tables, made a cycle early and flopped (ct): the
  // composition's and the picks'.
  // ct: the tables, one gate, loaded only when the view changes (EI-45:
  // the 55 flops written every cycle were over the module's 2%; made from
  // a six-bit flop beside the selection they cost 31.9 NGD). ctc, the view
  // as ct last took it, written every cycle, is the gate's change test;
  // ct is dec_ct(ctc) after every edge (dec_emit_ct).
  dec_ct_t ct_cd02h;
  logic [NO-1:0] ctc_cd02h;
  logic ct_en_cd01h;
  assign ct_en_cd01h = rst_r02h | (cc_cd01h != ctc_cd02h);
  always_ff @(posedge dec_core_clk) begin
    ctc_cd02h <= cc_cd01h;
    if (ct_en_cd01h) ct_cd02h <= dec_ct(cc_cd01h);
  end
  `CCV_ASSERT(dec_emit_ct, ct_cd02h == dec_ct(ctc_cd02h))
  // Each slot's map, selected here from its four candidates by this
  // module's own copies of its pop and flag (DEC rev 77 (i), EI-33; below,
  // under the selection's gate).
  logic [NT*DEC_W_SM-1:0] smv_cd02h;
  dec_sel_t sel_cd02h;
  // fv: a standing flag with its head 0 still there, from the flag and
  // candidate 1's v0 (a standing flag pops nothing, so its slot's copies
  // select candidate 1; dec_sel), not through the select.
  // fvw: a copy of fv for each slot's start terms (dec_sel), each from
  // another of the none's flop copies (1 to NT), so each is its own logic.
  logic [NT-1:0] fv_cd02h;
  logic [3*NT*NT-1:0] fvw_cd02h;       // the pops' copies (none copies 1-4), the picks' (5-8), the flags' ranks (9-12)
  for (genvar k = 0; k < NT; k++) begin : g_fv
    dec_sm_t c1_cd02h, sv_cd02h;
    assign c1_cd02h = sm_cd02h[(k*4 + 1)*DEC_W_SM +: DEC_W_SM];
    assign sv_cd02h = smv_cd02h[k*DEC_W_SM +: DEC_W_SM];
    assign fv_cd02h[k] = fl_cd02h[k] && !smn_cd02h[k*DEC_NSN] && c1_cd02h.v0;
    for (genvar w = 0; w < 3*NT; w++) begin : g_fvw
      assign fvw_cd02h[w*NT + k] = (w < NT ? fl_cd02h[k] : w < 2*NT ? flb_cd02h[k] : flc_cd02h[k]) &&
                                   !smn_cd02h[k*DEC_NSN + 1 + w] && c1_cd02h.v0;
    end
    `CCV_ASSERT(dec_emit_fv, fv_cd02h[k] == (fl_cd02h[k] && sv_cd02h.v0))
  end
  `CCV_ASSERT(dec_emit_fvw, fvw_cd02h == {(3*NT){fv_cd02h}} && flb_cd02h == fl_cd02h && flc_cd02h == fl_cd02h)
  // w1v: each slot's first step from each start (dec_w1), made per
  // candidate from the candidates' flops (sm, beside the credit tables'
  // ct) and selected after, by its own receiver copies (g_rx's g_wg), not
  // through the selected map (whose em bits drove 66 loads).
  logic [4*NT*DEC_NP-1:0] w1v_cd02h;
  assign sel_cd02h = dec_sel(ptr_cd02h, ct_cd02h, fv_cd02h, fvw_cd02h, old_cd02h, smv_cd02h, w1v_cd02h);
  `CCV_ASSERT(dec_emit_w1v, w1v_cd02h == dec_w1(ct_cd02h, smv_cd02h))
  logic [NT*3-1:0] pov_cd02h [NV];
  logic [NT-1:0] flv_cd02h [NV];
  for (genvar v = 0; v < NV; v++) begin : g_pov
    assign pov_cd02h[v] = dec_pov(sel_cd02h, ptv_cd02h[v]);
    assign flv_cd02h[v] = dec_flv(sel_cd02h, ptv_cd02h[v], fv_cd02h);
    `CCV_ASSERT(dec_emit_pov, pov_cd02h[v] == sel_cd02h.pop && flv_cd02h[v] == sel_cd02h.flag)
  end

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
    bz_cd02h <= !rst_r02h && bzn_cd02h;
  end

  // E's state and the view it was made with (the picks' credit tables),
  // under one gate: enabled while the selection may offer (bz) or E may
  // hold a pick (bzq, bz a cycle late: a superset of E's picks).
  logic bzq_cd03h;
  always_ff @(posedge dec_core_clk) begin
    bzq_cd03h <= !rst_r02h && bz_cd02h;
  end
  // ebz: written every cycle (1 flop, the allowance's).
  always_ff @(posedge dec_core_clk) begin
    ebz_cd03h <= !rst_r02h && (bzn_cd02h || bz_cd02h || bzq_cd03h || want_cd03h != '0 ||
                               crn_cd03h != '0);
  end
  dec_ep_t ep_cd03h;
  logic [NO-1:0] cve_cd03h;
  // The picks' (slot, head), made at X2 (cr_src's want reads a flop).
  // DEC rev 81 (gamma): the heads' terms come from the selection's tables
  // (sel.poh, per start position, off the loop); dec_pick here makes the
  // flags' pairs' terms alone (its walk state zero), and the sum is held
  // to dec_pick of the whole state.
  logic [NO*DEC_W_PICK-1:0] px_cd02h, pf_cd02h;
  dec_ep_t epf_cd02h;
  always_comb begin
    epf_cd02h = sel_cd02h.ep;
    epf_cd02h.es = '0;
  end
  assign pf_cd02h = dec_pick(epf_cd02h, ct_cd02h);
  // The picks' hold, each slot's rows from its own copy (the pointer copy
  // ptv[k]: each its own gate, its fanout a slot's rows).
  logic [NT-1:0] hv_cd02h;
  for (genvar k = 0; k < NT; k++) begin : g_hv
    assign hv_cd02h[k] = dec_hold(sel_cd02h, ptv_cd02h[k % (NV + 1)]);
    `CCV_ASSERT(dec_emit_hv, hv_cd02h[k] == sel_cd02h.hold)
  end
  // Built flat, one index on each left-hand side, so lint's dependency
  // graph reads it (the declared loop cc -> ct -> oh runs through it).
  logic [NO*NT*NH-1:0] ohf_cd02h;
  logic [NT*NH-1:0] ohn_cd02h [NO];
  for (genvar s = 0; s < NO; s++) begin : g_ohn
    for (genvar k = 0; k < NT; k++) begin : g_ohk
      assign ohf_cd02h[(s*NT + k)*NH +: NH] = pf_cd02h[s*DEC_W_PICK + 4 + k*NH +: NH] |
                                              ({NH{!hv_cd02h[k]}} & sel_cd02h.poh[(s*NT + k)*NH +: NH]);
    end
    assign ohn_cd02h[s] = ohf_cd02h[s*NT*NH +: NT*NH];
  end
`ifndef SYNTHESIS
  assign px_cd02h = dec_pick(sel_cd02h.ep, ct_cd02h);
  for (genvar s = 0; s < NO; s++) begin : g_ohx
    `CCV_ASSERT(dec_emit_poh, ohn_cd02h[s] == px_cd02h[s*DEC_W_PICK + 4 +: NT*NH])
  end
`endif
  logic [NT*NH-1:0] oh_cd03h [NO];
  logic sl_en_cd02h;
  assign sl_en_cd02h = rst_r02h | bz_cd02h | bzq_cd03h;
  always_ff @(posedge dec_core_clk) begin
    if (sl_en_cd02h) begin
      ep_cd03h  <= rst_r02h ? '0 : sel_cd02h.ep;
      for (int s = 0; s < NO; s++)
        oh_cd03h[s] <= rst_r02h ? '0 : ohn_cd02h[s];
      cve_cd03h <= rst_r02h ? '0 : ct_cd02h.cr;
      fl_cd02h  <= rst_r02h ? '0 : sel_cd02h.flag;
      flp_cd02h <= rst_r02h ? '0 : sel_cd02h.flag;
      flb_cd02h <= rst_r02h ? '0 : sel_cd02h.flag;
      flc_cd02h <= rst_r02h ? '0 : sel_cd02h.flag;
      old_cd02h <= rst_r02h ? '0 : sel_cd02h.older;
      olp_cd02h <= rst_r02h ? '0 : sel_cd02h.older;
    end
  end

  // The slots' maps (DEC rev 77 (i), EI-33): each slot sends its four
  // candidates from their flops, and this module selects one with its own
  // copies of the slot's pop and flag, one-hot over the candidates ({pop
  // 2, pop 1, pop 0 with the flag, pop 0 without}), one per group of the
  // map's bits (each its own register: a select's fanout is its group's),
  // loaded from this module's selection under its gate (sl_en: as fl, so
  // each copy equals fl and the slot's pso; the copies' checker in ccv_dec
  // holds them to it). The slot's none (smn) zeroes the candidate.
  localparam int NRG = DEC_NRG;
  localparam int GR = DEC_GR;
  for (genvar k = 0; k < NT; k++) begin : g_rx
    (* keep *) dec_sm_t sms_cd02h;     // the candidate selected, before the none
    for (genvar g = 0; g < NRG; g++) begin : g_gr
      localparam int LR = g*GR;
      localparam int HR = (g + 1)*GR > DEC_W_SM ? DEC_W_SM : (g + 1)*GR;
      // The copy: the pop and the flag apart (their AND here, not on the
      // selection's path into the flops).
      (* keep *) logic [2:0] cp_cd02h;
      (* keep *) logic cf_cd02h;
      always_ff @(posedge dec_core_clk) begin
        if (sl_en_cd02h) begin
          cp_cd02h <= rst_r02h ? 3'b001 : pov_cd02h[g % NV][k*3 +: 3];
          cf_cd02h <= !rst_r02h && flv_cd02h[g % NV][k];
        end
      end
      logic [3:0] cn_cd02h;
      assign cn_cd02h = {cp_cd02h[2], cp_cd02h[1], cp_cd02h[0] && cf_cd02h, cp_cd02h[0] && !cf_cd02h};
      assign sms_cd02h[HR-1:LR] =
        ({(HR-LR){cn_cd02h[0]}} & sm_cd02h[(k*4 + 0)*DEC_W_SM + LR +: HR - LR]) |
        ({(HR-LR){cn_cd02h[1]}} & sm_cd02h[(k*4 + 1)*DEC_W_SM + LR +: HR - LR]) |
        ({(HR-LR){cn_cd02h[2]}} & sm_cd02h[(k*4 + 2)*DEC_W_SM + LR +: HR - LR]) |
        ({(HR-LR){cn_cd02h[3]}} & sm_cd02h[(k*4 + 3)*DEC_W_SM + LR +: HR - LR]);
    end
    // w1 of each candidate, [n*NP + q] (from ge[n]), and of the none (ge
    // itself: its map's em is the identity); selected per DEC_GR bits by
    // its own copies of the pop and flag, the none from none copies 13-15.
    localparam int NW1 = 4*DEC_NP;
    localparam int NWG = (NW1 + GR - 1) / GR;
    logic [NW1-1:0] w1c_cd02h [4];
    logic [NW1-1:0] w1s_cd02h;
    for (genvar c = 0; c < 4; c++) begin : g_w1c
      dec_sm_t cs_cd02h;
      assign cs_cd02h = sm_cd02h[(k*4 + c)*DEC_W_SM +: DEC_W_SM];
      for (genvar n = 0; n < 4; n++) begin : g_n
        assign w1c_cd02h[c][n*DEC_NP +: DEC_NP] = dec_ap7(ct_cd02h.ge[n*DEC_NP +: DEC_NP], cs_cd02h.em);
      end
    end
    for (genvar g = 0; g < NWG; g++) begin : g_wg
      localparam int LR = g*GR;
      localparam int HR = (g + 1)*GR > NW1 ? NW1 : (g + 1)*GR;
      (* keep *) logic [2:0] cp_cd02h;
      (* keep *) logic cf_cd02h;
      always_ff @(posedge dec_core_clk) begin
        if (sl_en_cd02h) begin
          cp_cd02h <= rst_r02h ? 3'b001 : pov_cd02h[g % NV][k*3 +: 3];
          cf_cd02h <= !rst_r02h && flv_cd02h[g % NV][k];
        end
      end
      logic [3:0] cn_cd02h;
      logic [HR-LR-1:0] ws_cd02h;
      assign cn_cd02h = {cp_cd02h[2], cp_cd02h[1], cp_cd02h[0] && cf_cd02h, cp_cd02h[0] && !cf_cd02h};
      assign ws_cd02h = ({(HR-LR){cn_cd02h[0]}} & w1c_cd02h[0][HR-1:LR]) |
                        ({(HR-LR){cn_cd02h[1]}} & w1c_cd02h[1][HR-1:LR]) |
                        ({(HR-LR){cn_cd02h[2]}} & w1c_cd02h[2][HR-1:LR]) |
                        ({(HR-LR){cn_cd02h[3]}} & w1c_cd02h[3][HR-1:LR]);
      assign w1s_cd02h[HR-1:LR] = smn_cd02h[k*DEC_NSN + 13 + g % 3] ? ct_cd02h.ge[HR-1:LR] : ws_cd02h;
    end
    for (genvar n = 0; n < 4; n++) begin : g_w1v
      assign w1v_cd02h[(n*NT + k)*DEC_NP +: DEC_NP] = w1s_cd02h[n*DEC_NP +: DEC_NP];
    end
    // The none, each copy of it over its own share of the bits.
    logic [DEC_W_SM-1:0] smz_cd02h, smb_cd02h;
    assign smz_cd02h = dec_sm_none('0);
    assign smb_cd02h = sms_cd02h;
    for (genvar q = 0; q < DEC_NSN; q++) begin : g_nn
      localparam int LQ = q*DEC_W_SN;
      localparam int HQ = (q + 1)*DEC_W_SN > DEC_W_SM ? DEC_W_SM : (q + 1)*DEC_W_SN;
      assign smv_cd02h[k*DEC_W_SM + LQ +: HQ - LQ] =
        smn_cd02h[k*DEC_NSN + q] ? smz_cd02h[HQ-1:LQ] : smb_cd02h[HQ-1:LQ];
    end
  end

  // ---- The heads' entries (D15 (1)) -------------------------------------
  // Each dec_slot's offered heads, flopped at X2's edge: the entries E's
  // picks name. Slot k's pair loads when its heads may have changed: the
  // selection picked of it (pf, from the picks' one-hot flopped at X2: a
  // superset of its pops), or X1 may hold an arrival it offers (ar: a
  // receiver held one and the slot's heads were not both the queue's, or
  // the clear took them). Else the heads are the ones held, or none is
  // offered (dec_tbtop's dec_emit_hd checks it).
  logic [NT-1:0] pf_cd03h;           // the selection picked of slot k
  logic [NT-1:0] ar_cd03h;           // slot k's X1 may hold an offered arrival
  logic [NT-1:0] arn_cd02h;
  for (genvar k = 0; k < NT; k++) begin : g_pf
    dec_qs_t q_cd02h;
    dec_xn_t x_cd01h;
    assign q_cd02h = qs_cd02h[k*DEC_W_QS +: DEC_W_QS];
    assign x_cd01h = xn_cd01h[k*DEC_W_XN +: DEC_W_XN];
    assign arn_cd02h[k] = x_cd01h.v != '0 && (!q_cd02h.c[1] || kx_cd02h[k]);
    always_comb begin
      pf_cd03h[k] = 1'b0;
      for (int s = 0; s < NO; s++)
        pf_cd03h[k] = pf_cd03h[k] | (oh_cd03h[s][k*NH +: NH] != '0);
    end
  end
  always_ff @(posedge dec_core_clk) begin
    ar_cd03h <= rst_r02h ? '0 : arn_cd02h;
  end
  // ---- The kill (D15 (3), DEC rev 92): the clear and the held mask -----
  // kvq: ccv_dec's kv_q, the mask then on its wire (t+1); kc this
  // module's own flop of it (the clear, t+2), the only kill term in an
  // enable. dm: the mask held from t+2 through the ack, which ka counts as
  // dec_slot's does (loaded at the clear with 1 + lat, the mask dropped at
  // the end of the cycle it is 1).
  logic kc_cd00h;                      // this module's own flop of kv_q
  always_ff @(posedge dec_core_clk) begin
    kc_cd00h <= !rst_r02h && kvq;
  end
  localparam int KAW = $clog2(LAT + 2);
  logic [KAW-1:0] ka_cd00h;
  logic ka_en_cd00h;
  assign ka_en_cd00h = rst_r02h | kc_cd00h | (ka_cd00h != '0);
  always_ff @(posedge dec_core_clk) begin
    if (ka_en_cd00h)
      ka_cd00h <= rst_r02h ? '0 : kc_cd00h ? KAW'(LAT + 1) : ka_cd00h - KAW'(1);
  end
  logic ack_cd00h;
  assign ack_cd00h = !kc_cd00h && ka_cd00h == KAW'(1);
  // The held mask, t+2 through the ack: ccv_dec's mask flop while the
  // clear or the count says so (kc, then ka from LAT + 1 down to the ack).
  logic hld_cd00h;
  assign hld_cd00h = kc_cd00h | (ka_cd00h != '0);
  logic [NW-1:0] dm_cd00h;
  assign dm_cd00h = {NW{hld_cd00h}} & kmq;

  // The heads, each with its killed bit (kd, D15 (3)), marked as it loads
  // if the mask it meets names its warp (dec_slot's hw, its warp_id alone,
  // the D side): the wire's at t+1 (kv_q), the held mask's from t+2
  // through the ack (dm), none after. kd is marked at t+1 whether its head
  // loads or not, so a head held through it is marked too: dec_slot still
  // offers it. kv_q is ccv_dec's flop, never in an enable (CG-5, DEC rev
  // 92), so kd is written every cycle, holding unless its head loads or
  // the mask is on its wire (8 flops, from the allowance).
  logic [NT*NH*WE-1:0] hd_cd03h;
  logic [NT*NH-1:0] kd_cd03h;          // the head is killed: E sends none of it
  for (genvar k = 0; k < NT; k++) begin : g_hd
    logic hd_en_cd03h;
    assign hd_en_cd03h = pf_cd03h[k] | ar_cd03h[k];
    logic [NH-1:0] kdn_cd02h;
    for (genvar i = 0; i < NH; i++) begin : g_kd
      logic [WW-1:0] hwi_cd02h;
      assign hwi_cd02h = hw_cd02h[(k*NH+i)*WW +: WW];
      assign kdn_cd02h[i] = kvq ? kill_warp_mask[hwi_cd02h] : dm_cd00h[hwi_cd02h];
    end
    always_ff @(posedge dec_core_clk) begin
      if (hd_en_cd03h) hd_cd03h[k*NH*WE +: NH*WE] <= hd_cd02h[k*NH*WE +: NH*WE];
    end
    always_ff @(posedge dec_core_clk) begin
      kd_cd03h[k*NH +: NH] <= (hd_en_cd03h | kvq) ? kdn_cd02h : kd_cd03h[k*NH +: NH];
    end
  end

  // ---- E (t+3): the picks, each goes with its head's lead fields --------
  logic [NO*DEC_W_PICK-1:0] pkv_cd03h;
  assign pkv_cd03h = dec_pick(ep_cd03h, dec_ct(cve_cd03h));
  // E's picked entries and siblings, for the payload a cycle later: each
  // output slot's a gate, enabled by its pick (the one-hot, X2's flops).
  logic [NO*WE-1:0] pe_cd04h;
  logic [NO*4-1:0] pj_cd04h;
  // A predicate transfer's immediate for each of its uops (k < 4): imm[3:0]
  // + 4p, p the k-th predicate of the list, as {carry, nibble}, made at E
  // from the entry alone, so the payload's add is a pick by k (pay_d's
  // arrival 16, TI-937; dec_emit_pxl holds it to dec_uop_of).
  logic [NO*20-1:0] pxl_cd04h;
  for (genvar s = 0; s < NO; s++) begin : g_e
    // The one-hot from X2's flops less the killed heads (D15 (3)), the
    // sibling from E's (dec_pick again).
    logic [NT*NH-1:0] ohs_cd03h;
    logic [3:0] j_cd03h;
    assign ohs_cd03h = oh_cd03h[s] & ~kd_cd03h;
    assign j_cd03h = pkv_cd03h[s*DEC_W_PICK +: 4];
    assign want_cd03h[s] = ohs_cd03h != '0;
    logic [WE-1:0] e_cd03h;          // the picked head's entry
    always_comb begin
      e_cd03h = '0;
      for (int h = 0; h < NT*NH; h++)
        e_cd03h = e_cd03h | ({WE{ohs_cd03h[h]}} & hd_cd03h[h*WE +: WE]);
    end
    dec_entry_t el_cd03h;
    assign el_cd03h = e_cd03h;
    assign ld_cd03h[s*WL +: WL] = {el_cd03h.u.warp_id, el_cd03h.u.fetch_epoch};
    logic [19:0] pxl_cd03h;
    always_comb
      for (int k = 0; k < 4; k++)
        pxl_cd03h[k*5 +: 5] = {1'b0, el_cd03h.u.imm[3:0]} + {1'b0, el_cd03h.lst[4*k +: 2], 2'b00};
    logic pe_en_cd03h;
    assign pe_en_cd03h = oh_cd03h[s] != '0;
    always_ff @(posedge dec_core_clk) begin
      if (pe_en_cd03h) begin
        pe_cd04h[s*WE +: WE] <= e_cd03h;
        pj_cd04h[s*4 +: 4]   <= j_cd03h;
        pxl_cd04h[s*20 +: 20] <= pxl_cd03h;
      end
    end
  end

  // ---- The payload (t+4): the pick's entry, its sibling's uop ----------
  for (genvar s = 0; s < NO; s++) begin : g_p
    dec_entry_t pn_cd04h;
    ccv_dec_ooe_uop_t pu_cd04h, pr_cd04h;
    logic [4:0] pl_cd04h;
    assign pn_cd04h = pe_cd04h[s*WE +: WE];
    assign pl_cd04h = pxl_cd04h[s*20 + 5*32'(pj_cd04h[s*4 +: 2]) +: 5];
    assign pr_cd04h = dec_uop_of(pn_cd04h, pj_cd04h[s*4 +: 4]);
    always_comb begin
      pu_cd04h = pr_cd04h;
      pu_cd04h.imm = pn_cd04h.kind == DEC_DK_PX ?
          {pl_cd04h[4] ? pn_cd04h.u.imm[31:4] + 28'd1 : pn_cd04h.u.imm[31:4], pl_cd04h[3:0]} :
          pn_cd04h.u.imm;
    end
    assign pd_cd04h[s*WP +: WP] = dec_lead_off(pu_cd04h);
    // The picked immediate is dec_uop_of's (a transfer's k is below 4).
    `CCV_ASSERT(dec_emit_pxl, (pn_cd04h.kind == DEC_DK_PX && pj_cd04h[s*4 + 2 +: 2] != '0) ||
                              pu_cd04h.imm == pr_cd04h.imm)
  end

endmodule

`undef CCV_CLK
`undef CCV_RST
