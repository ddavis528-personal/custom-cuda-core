//===-- dcu_fix.sv - DCU CE rewrite: one rewrite and one pending, block-wide -===//
//
// Spec: CCV per-block architecture specs, DCU tab (live rev 263; pinned copy
//       docs/design-snapshots/dcu-spec.md at rev 167, unchanged here): "MA's
//       Phase 2", "The CE rewrite (DI-18)", the module partition's dcu_fix
//       row and the port NGD budgets (slice 1); slice 2 part 3, "The CE
//       rewrite's cancel"; slice 2 part 4, "A CE's second answer" (the
//       answer is dcu_park's, never this module's: "its rewrite stays as it
//       is and may still drop when full, and the answer never waits on it").
//
// One instance. A read of a lookup's that finds a correctable error (and no
// UE) in its line asks for a rewrite: dcu_bdat's ce2 (its lead) and, a cycle
// on, the read's row {set within the bank, way}. This module holds one
// rewrite and one pending (e0, e1); a CE that finds both in use is dropped
// (ce_rewrite_full: the line is corrected again on its next read), and one
// whose (bank, row) is already held is the same rewrite. Of CEs in several
// banks in one cycle the lowest bank's is taken and the others dropped as
// full, a choice of DI's (the tab names none; the model serves them in bank
// order, and a CE in two banks at once is rare).
//
// The rewrite (e0) reads its line through its bank's arbitration, corrects
// it, encodes it and writes it, with the request protocol dcu_bctl's header
// gives: a one-cycle lead (fxv, to the bank), the payload a cycle on (fxw,
// fxa) and held, and the grant (fxg) from the bank's flop when it wins a
// cycle. Stage tags count the read's grant as 04:
//   04  G     the read's access (fxg); dcu_bdat flops the word at G + 3 (dq)
//             and its recomputed check bits at G + 4 (rc)
//   08  G + 4 the bank's line routed (8:1, from the bank's one-hot select
//             piped beside the grant), each code word's syndrome rc XOR the
//             stored check bits, and corrected (ccv_common_secded_fix): the
//             code word, or the word as read if it is now uncorrectable
//             (ded: writing it back changes nothing), flopped (cq)
//   09  G + 5 each corrected word encoded (ccv_common_secded_enc), flopped
//             (wq): the write's data, held to the write's access
//   G + 3     the write's lead (from e0's state at G + 2), so its grant
//             comes at G + 6 at the earliest: read to write 6 cycles, the
//             model's kFixRdWr 5 or more
// (e0's state and the requests are a loop through the bank: their tags
// are this module's own, 05, and its inputs from the bank 04.)
// The write's grant frees e0 a cycle on (from a flop), and e1 is e0.
//
// The cancel (slice 2 part 3): a store's or a fill's write to e0's or e1's
// (bank, set, way), seen here from each bank's access (we, sa, not the
// rewrite's own: fxg), marks the entry; a marked entry is dropped before its
// read, or after its read without its write. A write that lands between the
// read's grant and the write's grant is dcu_bctl's own to stop (fk there):
// the rewrite's write becomes a read, so a line a fill replaced is never
// written over with the old one.
//
// Every output from a flop; inputs arrive at 0 except the bank's access
// (we, sa: dcu_bctl's SRAM controls, the default budget). The reference is
// the DCU model's dcu_fix (sim/dcu/dcu_core.cpp: eccOnHit, fixStart,
// fixDone, serve's EccR and EccW), and test/dcu/fix_tb.cpp holds this module
// to a value model of it.
//
// Controls (test/dcu/cg-build.sh builds them; each must fail the bench):
// CCV_CTL_FIX_NOCANCEL (an entry's cancel ignored: a replaced line's old
// data written back) and CCV_CTL_FIX_THREE (a third rewrite taken over a
// held pair: the model's ce-rewrite-unbounded).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_fix #(
  parameter  int WS   = ccv_prov_pkg::CCV_W_DCU_SET,                 // set index, 9
  parameter  int WAYS = ccv_prov_pkg::CCV_DCU_WAYS,                  // 8
  localparam int NB   = ccv_params_pkg::CCV_DCU_BANKS,               // 8
  localparam int WB   = $clog2(NB),                                  // 3
  localparam int WR   = WS - WB,                                     // set in the bank, 6
  localparam int WWY  = WAYS > 1 ? $clog2(WAYS) : 1,                 // 3
  localparam int WRW  = WR + WWY,                                    // SRAM row, 9
  localparam int NI   = 8,                                           // code words a line
  localparam int K    = 128,                                         // data bits a code word
  localparam int R    = $clog2(K + $clog2(K) + 1) + 1,               // check bits a code word, 9
  localparam int CW   = K + R                                        // 137
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // Each bank's dcu_bdat: a lookup's read found a CE and no UE (the lead),
  // and the read's row a cycle on.
  input  logic [NB-1:0]          ce_cc02h,
  input  logic [NB*WRW-1:0]      row_cc03h,
  // Each bank's dcu_bctl, this cycle's access: the rewrite's grant, and the
  // write enable and {set, way} of any access.
  input  logic [NB-1:0]          fxg_cc04h,
  input  logic [NB-1:0]          we_cc04h,
  input  logic [NB*WRW-1:0]      sa_cc04h,
  // Each bank's dcu_bdat: the flop behind the macro (code word i at
  // [i*CW +: CW] = {check, data}), held through G + 4, and the check bits
  // recomputed from its data (code word i at [i*R +: R]).
  input  logic [NB*NI*CW-1:0]    dq_cc07h,
  input  logic [NB*NI*R-1:0]     rc_cc08h,
  // To each bank's dcu_bctl: the rewrite's access, a lead and a held payload.
  output logic [NB-1:0]          fxv_cc05h,
  output logic                   fxw_cc05h,
  output logic [WRW-1:0]         fxa_cc05h,
  output logic [NI*CW-1:0]       fxd_cc10h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- A new CE: the lowest bank's lead, then its row ------------------------
  logic [WB-1:0] pb_cc02h;
  always_comb begin
    pb_cc02h = '0;
    for (int b = NB - 1; b >= 0; b--) if (ce_cc02h[b]) pb_cc02h = WB'(b);
  end
  logic          pv_q_cc03h;
  logic [WB-1:0] pb_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    pv_q_cc03h <= !rst_r01h && |ce_cc02h;
    pb_q_cc03h <= pb_cc02h;
  end
  logic [WRW-1:0] prow_cc03h;
  always_comb begin
    prow_cc03h = '0;
    for (int b = 0; b < NB; b++)
      if (pb_q_cc03h == WB'(b)) prow_cc03h = row_cc03h[b*WRW +: WRW];
  end
  logic           nv_q_cc04h;
  logic [WB-1:0]  nb_q_cc04h;
  logic [WRW-1:0] nr_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    nv_q_cc04h <= !rst_r01h && pv_q_cc03h;
  end
  logic n_en_cc03h;
  assign n_en_cc03h = pv_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (n_en_cc03h) begin
      nb_q_cc04h <= pb_q_cc03h;
      nr_q_cc04h <= prow_cc03h;
    end
  end

  // ---- The entries: e0 the rewrite, e1 the pending one -----------------------
  // Two slots and a head (hd): e0 is slot hd, e1 the other. A slot's
  // (bank, row) is written only when a CE is taken into it, under an enable
  // from this module's own flops (CG-5), so e1 never moves up: the head
  // turns. e0's phase: 0 ask for the read, 1 the read asked, 2 and 3 the
  // read granted (G + 1, G + 2), 4 the write asked, 5 the write granted (it
  // leaves a cycle after its grant, from a flop: the leave, and with it the
  // room for a new CE, never waits on the bank's grant combinationally).
  localparam logic [2:0] P_ASK = 3'd0, P_RW = 3'd1, P_G1 = 3'd2, P_G2 = 3'd3, P_WW = 3'd4,
                         P_DN  = 3'd5;
  logic [1:0]     sv_q_cc05h, sx_q_cc05h;          // valid, cancelled, a slot
  logic [WB-1:0]  sb_q_cc05h [2];
  logic [WRW-1:0] sr_q_cc05h [2];
  logic           hd_q_cc05h;
  logic [2:0]     ph_q_cc05h;

  // Another access's write this cycle to (bank, row), not the rewrite's.
  function automatic logic hitw(input logic [NB-1:0] we, input logic [NB-1:0] g,
                                input logic [NB*WRW-1:0] sa,
                                input logic [WB-1:0] b, input logic [WRW-1:0] r);
    hitw = 1'b0;
    for (int k = 0; k < NB; k++)
      hitw = hitw | (we[k] && !g[k] && sa[k*WRW +: WRW] == r && b == WB'(k));
  endfunction

  logic           v0_cc05h, v1_cc05h, x0_cc05h;    // e0's and e1's, through hd
  logic [WB-1:0]  b0_cc05h;
  logic [WRW-1:0] r0_cc05h;
  logic           g0_cc05h;      // e0's bank granted this cycle
  logic [1:0]     cs_cc05h;      // a slot's cancel
  logic           cn_cc04h;      // the new CE's
  logic           dup_cc05h, take_cc05h, fl_cc05h;
  logic           fr_cc05h;      // e0 leaves: written, or dropped
  logic           ask_cc05h, askw_cc05h;
  logic           v0n_cc05h, hdn_cc05h, sel_cc05h;
  logic [1:0]     ld_cc05h;      // a slot's load (its enable)
  logic [1:0]     svn_cc05h, sxn_cc05h;
  logic [2:0]     phn_cc05h;
  always_comb begin
    v0_cc05h = sv_q_cc05h[hd_q_cc05h];
    v1_cc05h = sv_q_cc05h[!hd_q_cc05h];
    x0_cc05h = sx_q_cc05h[hd_q_cc05h];
    b0_cc05h = sb_q_cc05h[hd_q_cc05h];
    r0_cc05h = sr_q_cc05h[hd_q_cc05h];
    g0_cc05h = v0_cc05h && fxg_cc04h[b0_cc05h];
`ifdef CCV_CTL_FIX_NOCANCEL
    cs_cc05h = '0;
    cn_cc04h = 1'b0;
`else
    for (int j = 0; j < 2; j++)
      cs_cc05h[j] = hitw(we_cc04h, fxg_cc04h, sa_cc04h, sb_q_cc05h[j], sr_q_cc05h[j]);
    cn_cc04h = hitw(we_cc04h, fxg_cc04h, sa_cc04h, nb_q_cc04h, nr_q_cc04h);
`endif
    dup_cc05h = (sv_q_cc05h[0] && sb_q_cc05h[0] == nb_q_cc04h && sr_q_cc05h[0] == nr_q_cc04h) ||
                (sv_q_cc05h[1] && sb_q_cc05h[1] == nb_q_cc04h && sr_q_cc05h[1] == nr_q_cc04h);
    // e0's moves: ask for the read unless cancelled (then it leaves); the
    // read's grant; two cycles on, ask for the write unless cancelled (then
    // it leaves); the write's grant; a cycle on, it leaves.
    ask_cc05h  = v0_cc05h && ph_q_cc05h == P_ASK && !x0_cc05h;
    askw_cc05h = v0_cc05h && ph_q_cc05h == P_G2 && !x0_cc05h;
    fr_cc05h   = v0_cc05h && ((ph_q_cc05h == P_ASK && x0_cc05h) ||
                              (ph_q_cc05h == P_G2 && x0_cc05h) || ph_q_cc05h == P_DN);
    unique case (ph_q_cc05h)
      P_ASK:   phn_cc05h = ask_cc05h ? P_RW : P_ASK;
      P_RW:    phn_cc05h = g0_cc05h ? P_G1 : P_RW;
      P_G1:    phn_cc05h = P_G2;
      P_G2:    phn_cc05h = askw_cc05h ? P_WW : P_ASK;
      P_WW:    phn_cc05h = g0_cc05h ? P_DN : P_WW;
      default: phn_cc05h = P_ASK;
    endcase
    // After e0's move: the head turns when it leaves (e1, if any, is e0),
    // then the new CE goes to e0 if none is left, else to e1.
    hdn_cc05h = hd_q_cc05h ^ fr_cc05h;
    v0n_cc05h = fr_cc05h ? v1_cc05h : v0_cc05h;
    fl_cc05h  = !fr_cc05h && v0_cc05h && v1_cc05h;
    sel_cc05h = v0n_cc05h ? !hdn_cc05h : hdn_cc05h;
`ifdef CCV_CTL_FIX_THREE
    take_cc05h = nv_q_cc04h && !dup_cc05h;
`else
    take_cc05h = nv_q_cc04h && !dup_cc05h && !fl_cc05h;
`endif
    // A slot's load: a CE (a duplicate too: it lands in a free slot, which
    // stays invalid) into the slot chosen, never a full pair's.
    for (int j = 0; j < 2; j++) begin
`ifdef CCV_CTL_FIX_THREE
      ld_cc05h[j] = nv_q_cc04h && sel_cc05h == 1'(j);
`else
      ld_cc05h[j] = nv_q_cc04h && !fl_cc05h && sel_cc05h == 1'(j);
`endif
      svn_cc05h[j] = (sv_q_cc05h[j] && !(fr_cc05h && hd_q_cc05h == 1'(j))) ||
                     (take_cc05h && sel_cc05h == 1'(j));
      sxn_cc05h[j] = (take_cc05h && sel_cc05h == 1'(j)) ? cn_cc04h
                                                        : sx_q_cc05h[j] || cs_cc05h[j];
    end
  end
  // The small state, every cycle (it changes on its own inputs; eleven flops
  // within the module's allowance).
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      sv_q_cc05h <= '0;
      hd_q_cc05h <= 1'b0;
      ph_q_cc05h <= P_ASK;
    end else begin
      sv_q_cc05h <= svn_cc05h;
      hd_q_cc05h <= hdn_cc05h;
      ph_q_cc05h <= phn_cc05h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    sx_q_cc05h <= sxn_cc05h;
  end
  for (genvar j = 0; j < 2; j++) begin : g_slot
    logic s_en_cc05h;
    assign s_en_cc05h = ld_cc05h[j];
    always_ff @(posedge dcu_core_clk) begin
      if (s_en_cc05h) begin
        sb_q_cc05h[j] <= nb_q_cc04h;
        sr_q_cc05h[j] <= nr_q_cc04h;
      end
    end
  end

  // ---- The requests to the bank -----------------------------------------------
  // The lead for one cycle; the payload with it, held until the next.
  logic [NB-1:0]  fxv_q_cc05h;
  logic           fxw_q_cc05h;
  logic [WRW-1:0] fxa_q_cc05h;
  logic rq_cc05h;
  assign rq_cc05h = ask_cc05h || askw_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) fxv_q_cc05h <= '0;
    else          fxv_q_cc05h <= NB'(rq_cc05h) << b0_cc05h;
  end
  logic fa_en_cc05h;
  assign fa_en_cc05h = rq_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (fa_en_cc05h) begin
      fxw_q_cc05h <= askw_cc05h;
      fxa_q_cc05h <= r0_cc05h;
    end
  end
  assign fxv_cc05h = fxv_q_cc05h;
  assign fxw_cc05h = fxw_q_cc05h;
  assign fxa_cc05h = fxa_q_cc05h;

  // ---- The read's data: the bank beside the grant, G + 1 to G + 4 ------------
  logic          rg_q_cc05h, rg_q_cc06h, rg_q_cc07h, rg_q_cc08h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      rg_q_cc05h <= 1'b0;
      rg_q_cc06h <= 1'b0;
      rg_q_cc07h <= 1'b0;
      rg_q_cc08h <= 1'b0;
    end else begin
      rg_q_cc05h <= g0_cc05h && ph_q_cc05h == P_RW;
      rg_q_cc06h <= rg_q_cc05h;
      rg_q_cc07h <= rg_q_cc06h;
      rg_q_cc08h <= rg_q_cc07h;
    end
  end
  // The bank's one-hot select, piped beside the grant; at G + 4 one copy a
  // code word, so no select fans out to the whole line (NGD-7).
  logic [NB-1:0] bs_q_cc06h, bs_q_cc07h;
  logic bs6_en_cc05h;
  assign bs6_en_cc05h = rg_q_cc05h;
  logic bs7_en_cc06h;
  assign bs7_en_cc06h = rg_q_cc06h;
  logic bs8_en_cc07h;
  assign bs8_en_cc07h = rg_q_cc07h;
  always_ff @(posedge dcu_core_clk) begin
    if (bs6_en_cc05h) bs_q_cc06h <= NB'(1) << b0_cc05h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (bs7_en_cc06h) bs_q_cc07h <= bs_q_cc06h;
  end
  (* keep *) logic [NB-1:0] bs_q_cc08h [NI];
  for (genvar i = 0; i < NI; i++) begin : g_bs
    always_ff @(posedge dcu_core_clk) begin
      if (bs8_en_cc07h) bs_q_cc08h[i] <= bs_q_cc07h;
    end
  end

  // ---- G + 4: route, syndrome, correct; flopped -------------------------------
  logic [NI*CW-1:0] cqn_cc08h;
  logic [NI-1:0]    ded_cc08h;
  for (genvar i = 0; i < NI; i++) begin : g_fix
    logic [CW-1:0] w_cc08h;
    logic [R-1:0]  c_cc08h;
    always_comb begin
      w_cc08h = '0;
      c_cc08h = '0;
      for (int b = 0; b < NB; b++) begin
        w_cc08h |= dq_cc07h[(b*NI + i)*CW +: CW] & {CW{bs_q_cc08h[i][b]}};
        c_cc08h |= rc_cc08h[(b*NI + i)*R +: R] & {R{bs_q_cc08h[i][b]}};
      end
    end
    logic [K-1:0] q_cc08h;
    logic         sec_cc08h;
    ccv_common_secded_fix #(.K(K)) u_fix (
      .data (w_cc08h[K-1:0]),
      .syn  (c_cc08h ^ w_cc08h[K +: R]),
      .q    (q_cc08h),
      .sec  (sec_cc08h),
      .ded  (ded_cc08h[i]));
    // Uncorrectable now: the word as read, check bits and all, so the write
    // changes nothing of it.
    assign cqn_cc08h[i*CW +: CW] = ded_cc08h[i] ? w_cc08h : {w_cc08h[K +: R], q_cc08h};
  end
  logic cq_en_cc08h;
  assign cq_en_cc08h = rg_q_cc08h;
  logic [NI*CW-1:0] cq_q_cc09h;
  logic [NI-1:0]    cd_q_cc09h;
  logic             cg_q_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (cq_en_cc08h) begin
      cq_q_cc09h <= cqn_cc08h;
      cd_q_cc09h <= ded_cc08h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    cg_q_cc09h <= !rst_r01h && rg_q_cc08h;
  end

  // ---- G + 5: encode; the write's data, flopped --------------------------------
  logic [NI*CW-1:0] wqn_cc09h;
  for (genvar i = 0; i < NI; i++) begin : g_enc
    logic [R-1:0] chk_cc09h;
    ccv_common_secded_enc #(.K(K)) u_enc (
      .data (cq_q_cc09h[i*CW +: K]),
      .chk  (chk_cc09h));
    assign wqn_cc09h[i*CW +: CW] = cd_q_cc09h[i] ? cq_q_cc09h[i*CW +: CW]
                                                 : {chk_cc09h, cq_q_cc09h[i*CW +: K]};
  end
  logic wq_en_cc09h;
  assign wq_en_cc09h = cg_q_cc09h;
  logic [NI*CW-1:0] wq_q_cc10h;
  always_ff @(posedge dcu_core_clk) begin
    if (wq_en_cc09h) wq_q_cc10h <= wqn_cc09h;
  end
  assign fxd_cc10h = wq_q_cc10h;

  // dcu_fix holds two rewrites (the model's CHECK; ce-rewrite-unbounded).
  `CCV_ASSERT(fix_two, !(take_cc05h && fl_cc05h))
  // One request in flight: no grant but the one e0 asked for.
  `CCV_ASSERT(fix_grant_asked, !(|fxg_cc04h) || (v0_cc05h && (ph_q_cc05h == P_RW || ph_q_cc05h == P_WW) &&
                                                  fxg_cc04h == (NB'(1) << b0_cc05h)))
endmodule
`undef CCV_CLK
`undef CCV_RST
