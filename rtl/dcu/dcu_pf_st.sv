//===-- dcu_pf_st.sv - DCU prefetcher's stream table ----------------------===//
//
// Spec: MA-70 (PF-62; MA revs 517-539), DI-204 (2) as ruled by MA rev 539:
// a table of NST streams, each a page (64 KiB, CCV_L_PAGE_SHIFT), its last
// line, a stride of 1 to STRIDE_MAX lines either way and a confidence,
// trained by one event a cycle from dcu_pf_tin; several streams may share
// a page and an event takes the most recently used near match (rev 539
// (6)). The model is MA's Pf::train (sim/dcu/dcu_pf.h); the RTL against it
// at the RTL form's knobs is held to MA's tolerance (rev 539 (7)), not bit
// for bit: the pick sees the two entries written just before it only
// through the forwards below.
//
// Stages (an event's line `li`, its page `pg`, its offset in the page `lo`):
//   07  dcu_pf_tin's event: its lead (el) in 06, its valid, kind and line
//       in 07, captured under el's flop (CG-5).
//   08  A: each entry's page match and the event's distance d from its
//       last line, reduced to what B needs: d == 0, d > 0 and a miss's
//       nearness (0 < |d| <= STRIDE_MAX; |d| == 1 in next-line mode). The
//       table lacks the writes of the events now in B and C; for each, A
//       compares pages and the distance from that event's line.
//   09  B: the pick. The entry the event in C is writing (w1) and the one
//       written last cycle (w2) take those forwards. A use is near an entry
//       with a stride, in the stride's direction or at its last line (w1's
//       stride is the one before its write). Of the hits, w1 if it is one
//       (it is the most recent), else the most recently used (an age
//       matrix); with none, a miss allocates (the lowest free entry below
//       STREAMS_USED, else the least recently used of them, never w1,
//       counted as a replacement; with STREAMS_USED 1 and that entry in C,
//       the miss is dropped) and a use does nothing.
//   10  C: the picked entry, read through the pick's one-hot (flops), is
//       updated from its own fields and the event's line, as Pf::train
//       does, and written under that one-hot alone, so each entry's gate
//       opens only for its own writes; the age matrix's rows that change
//       are written (next but on its write-back, below).
//   11  the trigger's sums from C's line (from), each from + K*stride.
//   12  next' (MA rev 543, option A: the table owns next): from the
//       entry's next as C read it, or as the latest of its events still
//       ahead (in 13, 14, 15) left it, the first line n0 and the end of
//       the lines to queue, with no divide. next is written back from 13,
//       its one writer.
//   13  the trigger, on flops, when the stream is confirmed (TRAIN misses
//       at one stride, the first counting; every miss in next-line mode),
//       has a stride, a running degree and lines to queue: the entry, its
//       page, n0, the end and the stride (offsets in the page that may run
//       past it either way: the sequencer bounds them to the page).
//
// clr (PF_CTRL's CLEAR or any configuration write; AR 510: the table, not
// the counters) empties the table and drops the events in A and B.
//
// test/dcu/pf_st_tb.cpp holds this module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_pf_st #(
  parameter  int NST = ccv_params_pkg::CCV_DCU_PF_STREAMS,                                  // 32
  parameter  int WLA = ccv_prov_pkg::CCV_P_W_PA - $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES),   // 41
  parameter  int LPG = ccv_params_pkg::CCV_L_PAGE_SHIFT - $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES), // 9
  // A trigger with no run-ahead left (n0 reset to from + stride) issues up
  // to FIRST_MUL times the running degree (MA rev 549; 1 or 2).
  parameter  int FIRST_MUL = 2,
  localparam int WPG = WLA - LPG,     // the page, 32
  localparam int WNX = LPG + 2,       // next as a signed offset in the page
  localparam int WE  = $clog2(NST)
) (
  input  logic                 dcu_core_clk,
  input  logic                 rst_n,
  // dcu_pf_tin's event: the lead in 06, the rest in 07.
  input  logic                 el_cc06h,
  input  logic                 ev_cc07h,
  input  logic                 euse_cc07h,
  input  logic [WLA-1:0]       ela_cc07h,
  input  logic                 clr_cc07h,       // dcu_pfcfg: empty the table
  // PF_CTRL/PF_SHAPE fields (dcu_pfcfg's flops), taken at reset and clr.
  input  logic                 nl_cc08h,        // next-line mode
  input  logic [2:0]           smax_cc08h,      // STRIDE_MAX, 1-7
  input  logic [1:0]           train_cc08h,     // TRAIN, 1-3
  input  logic [5:0]           nst_cc08h,       // STREAMS_USED, 1-32
  input  logic [5:0]           dist_cc08h,      // DISTANCE, 1-63
  // The running degree (the throttle's), 0-7, taken with each event in C.
  input  logic [2:0]           deg_cc10h,
  // dcu_pf_seq full (MA rev 544; its sfull_cc16h, in this module's frame
  // 12): a trigger in 12 is refused, and its
  // entry's next is not moved (the stream's next trigger asks again).
  input  logic                 sfull_cc12h,
  // The trigger's lead (an event in 12, which may trigger), a cycle ahead.
  output logic                 tl_cc12h,
  // The trigger, to the sequencer: its lines run from n0 by the stride
  // while behind end (n0 itself the first), offsets in the page that may
  // run past it either way (the sequencer bounds them).
  output logic                 tv_cc13h,
  output logic [WE-1:0]        te_cc13h,
  output logic [WPG-1:0]       tpg_cc13h,
  output logic [WNX-1:0]       tn0_cc13h,
  output logic [WNX-1:0]       tend_cc13h,
  output logic [3:0]           tst_cc13h,       // signed stride
  output logic                 trep_cc11h       // a replacement (counter 0x15)
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- 07: the event, under its lead's flop (lead flop, RI-15) ----------
  logic el_q_cc07h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) el_q_cc07h <= 1'b0;
    else          el_q_cc07h <= el_cc06h;
  end
  logic           eva_q_cc08h, eusea_q_cc08h, clr_q_cc08h;
  logic [WLA-1:0] elaa_q_cc08h;
  logic eva_en_cc07h;
  assign eva_en_cc07h = el_q_cc07h || eva_q_cc08h;
  logic ela_en_cc07h;
  assign ela_en_cc07h = el_q_cc07h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) eva_q_cc08h <= 1'b0;
    else if (eva_en_cc07h) eva_q_cc08h <= el_q_cc07h && ev_cc07h;
  end
  // clr has no lead: captured every cycle (one flop in the allowance).
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) clr_q_cc08h <= 1'b0;
    else          clr_q_cc08h <= clr_cc07h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (ela_en_cc07h) begin
      eusea_q_cc08h <= euse_cc07h;
      elaa_q_cc08h  <= ela_cc07h;
    end
  end

  // ---- The configuration, held here -----------------------------------
  // Every configuration write raises clr (MA rev 528), so the fields are
  // taken at reset and for two cycles after a clr (whatever lag they have
  // behind it); the range of entries in use is decoded into flops then.
  logic clr2_q_cc09h;
  logic clr2_en_cc08h;
  assign clr2_en_cc08h = clr_q_cc08h || clr2_q_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) clr2_q_cc09h <= 1'b0;
    else if (clr2_en_cc08h) clr2_q_cc09h <= clr_q_cc08h;
  end
  logic cf_en_cc09h;
  assign cf_en_cc09h = rst_r01h || clr_q_cc08h || clr2_q_cc09h;
  logic           nl_cf_cc09h, trn1_cf_cc09h;
  logic [2:0]     smax_cf_cc09h;
  logic [1:0]     train_cf_cc09h;
  logic [NST-1:0] rng_cc09h;
  logic [5:0]     dist_cf_cc09h;
  logic [6:0]     dist1_cf_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (cf_en_cc09h) begin
      dist_cf_cc09h  <= dist_cc08h;
      dist1_cf_cc09h <= 7'(dist_cc08h) + 7'd1;
      nl_cf_cc09h    <= nl_cc08h;
      smax_cf_cc09h  <= smax_cc08h;
      train_cf_cc09h <= train_cc08h;
      trn1_cf_cc09h  <= nl_cc08h || (train_cc08h < 2'd2);
      for (int i = 0; i < NST; i++) rng_cc09h[i] <= (6'(i) < nst_cc08h);
    end
  end

  // ---- The table (written in C) ------------------------------------------
  logic [NST-1:0]       v_q_cc10h;
  logic [WPG-1:0]       pg_q_cc10h  [NST];
  logic [LPG-1:0]       last_q_cc10h[NST];
  logic [WNX-1:0]       nx_q_cc14h  [NST];
  logic [3:0]           st_q_cc10h  [NST];
  logic [1:0]           cf_q_cc10h  [NST];
  // next's write-back from 13 (the trigger section).
  logic [NST-1:0]       lw_q_cc13h;
  logic [WNX-1:0]       n13_q_cc13h;
  // Age: ag_q[i][j], i < j, is 1 when i was used before j.
  logic [NST-1:0]       ag_q_cc10h  [NST];

  // A distance's summary: zero, positive, a miss's nearness.
  function automatic logic [2:0] dsum(input logic [LPG-1:0] lo, input logic [LPG-1:0] last,
                                      input logic nl, input logic [2:0] smax);
    logic signed [LPG:0] d;
    logic        z, p, nm;
    d  = $signed({1'b0, lo}) - $signed({1'b0, last});
    z  = (d == '0);
    p  = !d[LPG] && !z;
    nm = nl ? (d == (LPG+1)'(1) || d == -(LPG+1)'(1))
            : (!z && (d <= $signed({{(LPG-2){1'b0}}, smax}))
                  && (d >= -$signed({{(LPG-2){1'b0}}, smax})));
    return {z, p, nm};
  endfunction

  // The events in B and C (their flops), for A's forwards.
  logic           evb_q_cc09h, useb_q_cc09h;
  logic [WLA-1:0] lab_q_cc09h;
  logic           evc_q_cc10h, usec_q_cc10h, allc_q_cc10h, repc_q_cc10h;
  logic [WLA-1:0] lac_q_cc10h;
  logic [WPG-1:0] pgb_cc09h;
  assign pgb_cc09h = lab_q_cc09h[WLA-1:LPG];
  logic [LPG-1:0] lob_cc09h;
  assign lob_cc09h = lab_q_cc09h[LPG-1:0];
  logic [WPG-1:0] pgc_cc10h;
  assign pgc_cc10h = lac_q_cc10h[WLA-1:LPG];
  logic [LPG-1:0] loc_cc10h;
  assign loc_cc10h = lac_q_cc10h[LPG-1:0];

  // ---- 08 A: page match and distance -------------------------------------
  logic [WPG-1:0] pga_cc08h;
  assign pga_cc08h = elaa_q_cc08h[WLA-1:LPG];
  logic [LPG-1:0] loa_cc08h;
  assign loa_cc08h = elaa_q_cc08h[LPG-1:0];
  logic [NST-1:0] pm_cc08h;
  logic [2:0]     ds_cc08h [NST];
  always_comb begin
    for (int i = 0; i < NST; i++) begin
      pm_cc08h[i] = v_q_cc10h[i] && (pg_q_cc10h[i] == pga_cc08h);
      ds_cc08h[i] = dsum(loa_cc08h, last_q_cc10h[i], nl_cf_cc09h, smax_cf_cc09h);
    end
  end
  logic fw1_cc08h;
  assign fw1_cc08h = evb_q_cc09h && (pgb_cc09h == pga_cc08h);
  logic [2:0] dsf1_cc08h;
  assign dsf1_cc08h = dsum(loa_cc08h, lob_cc09h, nl_cf_cc09h, smax_cf_cc09h);
  // C's line read from its register, not pgc/loc: the declared bypass names it.
  logic fw2_cc08h;
  assign fw2_cc08h = evc_q_cc10h && (lac_q_cc10h[WLA-1:LPG] == pga_cc08h);
  logic [2:0] dsf2_cc08h;
  assign dsf2_cc08h = dsum(loa_cc08h, lac_q_cc10h[LPG-1:0], nl_cf_cc09h, smax_cf_cc09h);

  logic [NST-1:0] pm_q_cc09h;
  logic [2:0]     ds_q_cc09h [NST];
  logic           fw1_q_cc09h, fw2_q_cc09h;
  logic [2:0]     dsf1_q_cc09h, dsf2_q_cc09h;
  logic evb_en_cc08h;
  assign evb_en_cc08h = eva_q_cc08h || evb_q_cc09h;
  logic ab_en_cc08h;
  assign ab_en_cc08h = eva_q_cc08h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) evb_q_cc09h <= 1'b0;
    else if (evb_en_cc08h) evb_q_cc09h <= eva_q_cc08h && !clr_q_cc08h && !clr2_q_cc09h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (ab_en_cc08h) begin
      useb_q_cc09h <= eusea_q_cc08h;
      lab_q_cc09h  <= elaa_q_cc08h;
      pm_q_cc09h   <= pm_cc08h;
      for (int i = 0; i < NST; i++) ds_q_cc09h[i] <= ds_cc08h[i];
      fw1_q_cc09h  <= fw1_cc08h;
      dsf1_q_cc09h <= dsf1_cc08h;
      fw2_q_cc09h  <= fw2_cc08h;
      dsf2_q_cc09h <= dsf2_cc08h;
    end
  end

  // ---- 09 B: the pick ----------------------------------------------------
  (* keep *) logic [NST-1:0] w1_q_cc10h;   // the pick of the event in C (one-hot, or none)
  logic [NST-1:0] w2_q_cc10h;   // the pick written last cycle
  (* keep *) logic [NST-1:0] w1s_q_cc10h;   // w1's copy for C's read alone
  logic [NST-1:0] pme_cc09h, hit_cc09h, mru_cc09h, avl_cc09h, inv_cc09h, finv_cc09h, lru_cc09h, sel_cc09h;
  logic [2:0]     dse_cc09h [NST];
  logic           hw1_cc09h, anyhit_cc09h, anyinv_cc09h, anyavl_cc09h, alloc_cc09h, wr_cc09h;
  function automatic logic older(input int i, input int j, input logic [NST-1:0] ag [NST]);
    return (i < j) ? ag[i][j] : !ag[j][i];
  endfunction
  always_comb begin
    for (int i = 0; i < NST; i++) begin
      pme_cc09h[i] = w1_q_cc10h[i] ? fw1_q_cc09h  : w2_q_cc10h[i] ? fw2_q_cc09h  : pm_q_cc09h[i];
      dse_cc09h[i] = w1_q_cc10h[i] ? dsf1_q_cc09h : w2_q_cc10h[i] ? dsf2_q_cc09h : ds_q_cc09h[i];
      hit_cc09h[i] = pme_cc09h[i] && (useb_q_cc09h
          ? (st_q_cc10h[i] != '0) && (dse_cc09h[i][2] || (dse_cc09h[i][1] == !st_q_cc10h[i][3]))
          : dse_cc09h[i][0]);
      avl_cc09h[i] = rng_cc09h[i] && !w1_q_cc10h[i];
      inv_cc09h[i] = !v_q_cc10h[i] && avl_cc09h[i];
    end
    hw1_cc09h = |(hit_cc09h & w1_q_cc10h);
    for (int i = 0; i < NST; i++) begin
      mru_cc09h[i]  = hit_cc09h[i];
      lru_cc09h[i]  = avl_cc09h[i];
      finv_cc09h[i] = inv_cc09h[i];
      for (int j = 0; j < NST; j++) if (j != i) begin
        if (hit_cc09h[j] && older(i, j, ag_q_cc10h)) mru_cc09h[i] = 1'b0;
        if (avl_cc09h[j] && older(j, i, ag_q_cc10h)) lru_cc09h[i] = 1'b0;
        if (j < i && inv_cc09h[j])                   finv_cc09h[i] = 1'b0;
      end
      if (hw1_cc09h) mru_cc09h[i] = w1_q_cc10h[i];
    end
    anyhit_cc09h = |hit_cc09h;
    anyinv_cc09h = |inv_cc09h;
    anyavl_cc09h = |avl_cc09h;   // none only when STREAMS_USED is 1 and C writes it
    alloc_cc09h  = !anyhit_cc09h && !useb_q_cc09h;
    sel_cc09h    = mru_cc09h | ({NST{alloc_cc09h}} & (anyinv_cc09h ? finv_cc09h : lru_cc09h));
    wr_cc09h     = evb_q_cc09h && !clr_q_cc08h && (anyhit_cc09h || (!useb_q_cc09h && anyavl_cc09h));
  end

  // B into C: the event, its pick (one-hot), whether it allocates.
  logic evc_en_cc09h;
  assign evc_en_cc09h = evb_q_cc09h || evc_q_cc10h;
  logic w2_en_cc09h;
  assign w2_en_cc09h = evc_q_cc10h || (|w2_q_cc10h);
  logic bc_en_cc09h;
  assign bc_en_cc09h = evb_q_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      evc_q_cc10h <= 1'b0;
      w1_q_cc10h  <= '0;
      w1s_q_cc10h <= '0;
    end else if (evc_en_cc09h) begin
      evc_q_cc10h <= wr_cc09h;
      w1_q_cc10h  <= wr_cc09h ? sel_cc09h : '0;
      w1s_q_cc10h <= wr_cc09h ? sel_cc09h : '0;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) w2_q_cc10h <= '0;
    else if (w2_en_cc09h) w2_q_cc10h <= evc_q_cc10h ? w1_q_cc10h : '0;
  end
  // The payload loads with every event in B (wr is too deep for a gate);
  // C reads it only with evc or a pick.
  always_ff @(posedge dcu_core_clk) begin
    if (bc_en_cc09h) begin
      usec_q_cc10h <= useb_q_cc09h;
      lac_q_cc10h  <= lab_q_cc09h;
      allc_q_cc10h <= alloc_cc09h;
      repc_q_cc10h <= alloc_cc09h && !anyinv_cc09h;
    end
  end

  // ---- 10 C: the update ---------------------------------------------------
  // Every entry computes its own update from its own fields and C's event,
  // as if picked; the pick alone gates its write (one group of an entry's
  // fields: what a write keeps is written back through AND-OR, never a
  // finer enable). The trigger takes the picked entry's primitives through
  // the one-hot and runs the short update after them.
  //
  // An entry's last always becomes C's line: a miss moves it, an
  // allocation sets it, and a use is written only when it hits, at or
  // ahead of last in its stride's direction (Pf::train moves last then, or
  // it is already there). A miss's stride is d's low bits, the same as the
  // stride when it repeats it; next-line mode keeps the confidence.
  logic [NST-1:0] eq_e_cc10h;
  logic [3:0]     d4_e_cc10h [NST];
  for (genvar i = 0; i < NST; i++) begin : g_prim
    assign d4_e_cc10h[i]  = loc_cc10h[3:0] - last_q_cc10h[i][3:0];
    assign eq_e_cc10h[i]  = (d4_e_cc10h[i] == st_q_cc10h[i]);
  end
  // What the event does, the same for every entry: allocate, a miss with a
  // new stride (next moves), a use (stride and confidence kept).
  logic [3:0] ast_cf_cc09h;
  assign ast_cf_cc09h = trn1_cf_cc09h ? 4'd1 : 4'd0;
  logic [1:0] acf_cf_cc09h;
  assign acf_cf_cc09h = trn1_cf_cc09h ? train_cf_cc09h : 2'd0;
  logic [WNX-1:0] anx_cc10h;
  assign anx_cc10h = trn1_cf_cc09h ? (WNX'(loc_cc10h) + WNX'(1)) : WNX'(loc_cc10h);
  logic mis_cc10h;
  assign mis_cc10h = !allc_q_cc10h && !usec_q_cc10h;
  logic mnl_cc10h;
  assign mnl_cc10h = mis_cc10h && nl_cf_cc09h;
  logic mdl_cc10h;
  assign mdl_cc10h = mis_cc10h && !nl_cf_cc09h;
  logic [3:0]     nst4_e_cc10h[NST];
  logic [1:0]     ncf_e_cc10h [NST];
  for (genvar i = 0; i < NST; i++) begin : g_upd
    always_comb begin
      logic chg, inc;
      chg = mdl_cc10h && !eq_e_cc10h[i];    // a new stride
      inc = mdl_cc10h &&  eq_e_cc10h[i];    // the stride again
      nst4_e_cc10h[i] = ({4{allc_q_cc10h}} & ast_cf_cc09h)
                      | ({4{mnl_cc10h}}    & 4'd1)
                      | ({4{mdl_cc10h}}    & d4_e_cc10h[i])
                      | ({4{usec_q_cc10h}} & st_q_cc10h[i]);
      ncf_e_cc10h[i]  = ({2{allc_q_cc10h}} & acf_cf_cc09h)
                      | ({2{chg}}          & 2'd1)
                      | ({2{inc}}          & ((cf_q_cc10h[i] == 2'd3) ? 2'd3 : cf_q_cc10h[i] + 2'd1))
                      | ({2{usec_q_cc10h || mnl_cc10h}} & cf_q_cc10h[i]);
    end
  end
  // The trigger's copy of the update, from the picked entry's primitives.
  logic [WNX-1:0] nx_w_cc10h, nxs_w_cc10h;
  logic [LPG-1:0] last_w_cc10h;
  logic [3:0]     st_w_cc10h, d4_w_cc10h;
  logic [1:0]     cf_w_cc10h;
  logic           eq_w_cc10h;
  always_comb begin
    nx_w_cc10h = '0; last_w_cc10h = '0; st_w_cc10h = '0; d4_w_cc10h = '0; cf_w_cc10h = '0;
    for (int i = 0; i < NST; i++) begin
      nx_w_cc10h  = nx_w_cc10h | ({WNX{w1s_q_cc10h[i]}} & nx_q_cc14h[i]);
      last_w_cc10h = last_w_cc10h | ({LPG{w1s_q_cc10h[i]}} & last_q_cc10h[i]);
      st_w_cc10h  = st_w_cc10h | ({4{w1s_q_cc10h[i]}}   & st_q_cc10h[i]);
      d4_w_cc10h  = d4_w_cc10h | ({4{w1s_q_cc10h[i]}}   & d4_e_cc10h[i]);
      cf_w_cc10h  = cf_w_cc10h | ({2{w1s_q_cc10h[i]}}   & cf_q_cc10h[i]);
    end
    eq_w_cc10h = |(w1s_q_cc10h & eq_e_cc10h);
    nxs_w_cc10h = {1'b0, loc_cc10h, 1'b0} - WNX'(last_w_cc10h);   // C's line plus the new stride
  end
  logic [WNX-1:0] nnx_cc10h;
  logic [3:0]     nst4_cc10h;
  logic [1:0]     ncf_cc10h;
  logic           go_cc10h;
  always_comb begin
    nnx_cc10h  = nx_w_cc10h;
    nst4_cc10h = st_w_cc10h;
    ncf_cc10h  = cf_w_cc10h;
    if (allc_q_cc10h) begin
      nnx_cc10h  = anx_cc10h;
      nst4_cc10h = ast_cf_cc09h;
      ncf_cc10h  = acf_cf_cc09h;
    end else if (mnl_cc10h) begin
      nst4_cc10h = 4'd1;
    end else if (mdl_cc10h) begin
      nst4_cc10h = d4_w_cc10h;
      if (eq_w_cc10h) begin
        ncf_cc10h = (cf_w_cc10h == 2'd3) ? 2'd3 : cf_w_cc10h + 2'd1;
      end else begin
        ncf_cc10h = 2'd1;
        nnx_cc10h = nxs_w_cc10h;
      end
    end
    go_cc10h = (nst4_cc10h != '0)
        && (allc_q_cc10h ? trn1_cf_cc09h
                         : (nl_cf_cc09h || (3'(ncf_cc10h) + 3'd1 >= 3'(train_cf_cc09h))));
  end

  // The writes. Each entry's fields load under its own pick (a flop), the
  // page kept but on an allocation; the valids on an allocation of a free
  // entry, or the clear.
  // The valids clear the cycle after the clear (clr2): the clear kills the
  // events in A and B then, and the one in A at clr2, which read them
  // before they cleared.
  logic v_en_cc10h;
  assign v_en_cc10h = clr2_q_cc09h || (evc_q_cc10h && allc_q_cc10h && !repc_q_cc10h);
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) v_q_cc10h <= '0;
    else if (v_en_cc10h) v_q_cc10h <= clr2_q_cc09h ? '0 : (v_q_cc10h | w1_q_cc10h);
  end
  // next has one writer, the write-back from 13 (the trigger section).
  for (genvar i = 0; i < NST; i++) begin : g_nx
    logic nx_en_cc13h;
    assign nx_en_cc13h = lw_q_cc13h[i];
    always_ff @(posedge dcu_core_clk) begin
      if (nx_en_cc13h) nx_q_cc14h[i] <= n13_q_cc13h;
    end
  end
  for (genvar i = 0; i < NST; i++) begin : g_ent
    logic f_en_cc10h;
    assign f_en_cc10h = w1_q_cc10h[i];
    always_ff @(posedge dcu_core_clk) begin
      if (f_en_cc10h) begin
        pg_q_cc10h[i]   <= ({WPG{allc_q_cc10h}} & pgc_cc10h) | ({WPG{!allc_q_cc10h}} & pg_q_cc10h[i]);
        last_q_cc10h[i] <= loc_cc10h;
        st_q_cc10h[i]   <= nst4_e_cc10h[i];
        cf_q_cc10h[i]   <= ncf_e_cc10h[i];
      end
    end
  end
  // The age matrix: the written entry becomes the most recent. Row i (its
  // bits j > i) changes when i is written while older than some j, or a
  // j > i is written while i is the more recent: each row's gate opens
  // for exactly that, and the row is written whole (AND-OR). The short rows
  // (fewer than 8 bits) share one gate.
  localparam int RSH = NST - 8;   // rows RSH.. are short
  logic [NST-1:0] agen_cc10h;
  logic [NST-1:0] agn_cc10h [NST];
  always_comb begin
    for (int i = 0; i < NST; i++) begin
      agen_cc10h[i] = w1_q_cc10h[i] && (|ag_q_cc10h[i]);
      agn_cc10h[i]  = '0;
      for (int j = i + 1; j < NST; j++) begin
        if (w1_q_cc10h[j] && !ag_q_cc10h[i][j]) agen_cc10h[i] = 1'b1;
        agn_cc10h[i][j] = !w1_q_cc10h[i] && (w1_q_cc10h[j] || ag_q_cc10h[i][j]);
      end
    end
  end
  logic agsh_en_cc10h;
  assign agsh_en_cc10h = |agen_cc10h[NST-1:RSH];
  for (genvar i = 0; i < NST; i++) begin : g_age
    logic ag_en_cc10h;
    assign ag_en_cc10h = (i < RSH) ? agen_cc10h[i] : agsh_en_cc10h;
    always_ff @(posedge dcu_core_clk) begin
      if (rst_r01h) ag_q_cc10h[i] <= '0;
      else if (ag_en_cc10h) ag_q_cc10h[i] <= agn_cc10h[i];
    end
  end

  // ---- 11-13: the trigger and next' (MA rev 543, option A) ---------------
  // The table owns next. Every event C writes goes on through 11 and 12
  // with the entry's next after it (C's own on an allocation or a new
  // stride, else what C read); 12 takes the latest of the entry's three
  // events ahead of it (13, 14, 15: their writes land after C read the
  // table) and, for a trigger, moves next past the lines it queues, as
  // Pf::issue does but in absolute form with no divide:
  //   n0   = next if ahead of from (C's line), else from + stride;
  //   end  = the nearer, in the stride's direction, of n0 + degree*stride
  //          (n0 + FIRST_MUL*degree*stride when n0 is from + stride: no
  //          run-ahead left, MA rev 549) and from + (distance+1)*stride;
  //          n0 when n0 is past
  //          from + distance*stride (no lines: no trigger).
  // A lattice that next left off from's (a use moved last off it) runs
  // one line past the model's limit, within MA's tolerance (rev 539 (7)).
  // 11 forms the products from the stride's magnitude (shift-adds), 12
  // the sums and compares; 13 holds the trigger and the write-back of
  // next, which C's own write of the entry (setc) overrides and a later
  // event of the entry in 11 or 12 (its own write follows) cancels.
  logic [WE-1:0] te_cc10h;
  always_comb begin
    te_cc10h = '0;
    for (int i = 0; i < NST; i++) te_cc10h |= {WE{w1_q_cc10h[i]}} & WE'(i);
  end
  logic setc_cc10h;
  assign setc_cc10h = allc_q_cc10h || (mdl_cc10h && !eq_w_cc10h);
  logic           v11_q_cc11h, tg11_q_cc11h, trep_q_cc11h;
  logic [WE-1:0]  te11_q_cc11h;
  logic [WPG-1:0] tpg11_q_cc11h;
  logic [LPG-1:0] f11_q_cc11h;
  logic [WNX-1:0] x11_q_cc11h;
  logic [3:0]     st11_q_cc11h;
  logic           setc11_q_cc11h, dz11_q_cc11h, dd11_q_cc11h;
  logic [2:0]     dg11_q_cc11h;
  logic [3:0]     dg1_11_q_cc11h;   // FIRST_MUL*degree + 1, at most 15
  logic [7:0]     dk11_q_cc11h;     // distance + 1 - degree, signed
  logic tg_cc10h;
  assign tg_cc10h = evc_q_cc10h && go_cc10h && !clr_q_cc08h;
  logic v11_en_cc10h;
  assign v11_en_cc10h = evc_q_cc10h || v11_q_cc11h || trep_q_cc11h;
  logic f11_en_cc10h;
  assign f11_en_cc10h = evc_q_cc10h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      v11_q_cc11h  <= 1'b0;
      tg11_q_cc11h <= 1'b0;
      trep_q_cc11h <= 1'b0;
    end else if (v11_en_cc10h) begin
      v11_q_cc11h  <= evc_q_cc10h;
      tg11_q_cc11h <= tg_cc10h;
      trep_q_cc11h <= evc_q_cc10h && repc_q_cc10h && !clr_q_cc08h;
    end
  end
  // The fields load with every event in C: the trigger's own condition is
  // too deep for a gate.
  always_ff @(posedge dcu_core_clk) begin
    if (f11_en_cc10h) begin
      te11_q_cc11h   <= te_cc10h;
      tpg11_q_cc11h  <= pgc_cc10h;
      f11_q_cc11h    <= loc_cc10h;
      x11_q_cc11h    <= nnx_cc10h;
      st11_q_cc11h   <= nst4_cc10h;
      setc11_q_cc11h <= setc_cc10h;
      dg11_q_cc11h   <= deg_cc10h;
      dg1_11_q_cc11h <= 4'(FIRST_MUL * deg_cc10h) + 4'd1;   // the first trigger's K
      dk11_q_cc11h   <= 8'(dist1_cf_cc09h) - 8'(deg_cc10h);
      dz11_q_cc11h   <= (deg_cc10h == '0);
      dd11_q_cc11h   <= (6'(FIRST_MUL * deg_cc10h) > dist_cf_cc09h);
    end
  end
  assign trep_cc11h = trep_q_cc11h;

  // 11: the sums from from, each from + K*stride with the stride signed:
  // K*st = K*st[2:0] - 8K*st[3], one carry-save sum with from; and which
  // of the entry's events ahead (then in 13, 14, 15) 12 takes next from.
  function automatic logic [WNX-1:0] fpk(input logic [WNX-1:0] f, input logic [WNX-1:0] k,
                                         input logic [3:0] s);
    return f + ({WNX{s[0]}} & k) + ({WNX{s[1]}} & (k << 1)) + ({WNX{s[2]}} & (k << 2))
             - ({WNX{s[3]}} & (k << 3));
  endfunction
  logic           v12_q_cc12h, tg12_q_cc12h;
  (* keep *) logic tl_q_cc12h;   // the lead's own copy (NGD-7)
  logic [WE-1:0]  te12_q_cc12h;
  logic           v13_q_cc13h, v14_q_cc14h, v15_q_cc15h;
  (* keep *) logic [WE-1:0]  te13_q_cc13h;
  logic [WE-1:0]  te14_q_cc14h, te15_q_cc15h;
  logic [WNX-1:0] n14_q_cc14h, n15_q_cc15h;
  logic [WNX-1:0] f11x_cc11h;
  assign f11x_cc11h = WNX'(f11_q_cc11h);
  logic [WNX-1:0] f1_cc11h;
  assign f1_cc11h = f11x_cc11h + WNX'($signed(st11_q_cc11h));
  logic [WNX-1:0] fd1_cc11h;
  assign fd1_cc11h = fpk(f11x_cc11h, WNX'(dg1_11_q_cc11h), st11_q_cc11h);     // + (FIRST_MUL*degree+1)*st
  logic [WNX-1:0] lim_cc11h;
  assign lim_cc11h = fpk(f11x_cc11h, WNX'(dist_cf_cc09h), st11_q_cc11h);      // + distance*st
  logic [WNX-1:0] b_cc11h;
  assign b_cc11h = fpk(f11x_cc11h, WNX'(dist1_cf_cc09h), st11_q_cc11h);     // + (distance+1)*st
  logic [WNX-1:0] bd_cc11h;
  assign bd_cc11h = fpk(f11x_cc11h, WNX'($signed(dk11_q_cc11h)), st11_q_cc11h); // + (distance+1-degree)*st
  logic [WNX-1:0] pd_cc11h;
  assign pd_cc11h = fpk('0, WNX'(dg11_q_cc11h), st11_q_cc11h);               // degree*st
  logic h13_cc11h;
  assign h13_cc11h = v12_q_cc12h && (te12_q_cc12h == te11_q_cc11h);
  logic h14_cc11h;
  assign h14_cc11h = v13_q_cc13h && (te13_q_cc13h == te11_q_cc11h);
  logic h15_cc11h;
  assign h15_cc11h = v14_q_cc14h && (te14_q_cc14h == te11_q_cc11h);
  logic [3:0] xs_cc11h;
  assign xs_cc11h = setc11_q_cc11h ? 4'b0001
                      : h13_cc11h ? 4'b0010 : h14_cc11h ? 4'b0100 : h15_cc11h ? 4'b1000 : 4'b0001;

  logic [WPG-1:0] tpg12_q_cc12h;
  logic [WNX-1:0] f12_q_cc12h, x12_q_cc12h;
  logic [3:0]     st12_q_cc12h, xs12_q_cc12h;
  logic           dz12_q_cc12h, dd12_q_cc12h, setc12_q_cc12h;
  logic [WNX-1:0] f1_12_q_cc12h, fd1_12_q_cc12h, lim12_q_cc12h, b12_q_cc12h, bd12_q_cc12h, pd12_q_cc12h;
  logic v12_en_cc11h;
  assign v12_en_cc11h = v11_q_cc11h || v12_q_cc12h;
  logic tl_en_cc11h;
  assign tl_en_cc11h = v11_q_cc11h || tl_q_cc12h;
  logic f12_en_cc11h;
  assign f12_en_cc11h = v11_q_cc11h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      v12_q_cc12h  <= 1'b0;
      tg12_q_cc12h <= 1'b0;
    end else if (v12_en_cc11h) begin
      v12_q_cc12h  <= v11_q_cc11h;
      tg12_q_cc12h <= v11_q_cc11h && tg11_q_cc11h;
    end
  end
  // The lead's own copy (NGD-7): an event in 12 whose trigger is possible.
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) tl_q_cc12h <= 1'b0;
    else if (tl_en_cc11h) begin
      tl_q_cc12h <= v11_q_cc11h && tg11_q_cc11h;
    end
  end
  assign tl_cc12h = tl_q_cc12h;
  always_ff @(posedge dcu_core_clk) begin
    if (f12_en_cc11h) begin
      te12_q_cc12h   <= te11_q_cc11h;
      tpg12_q_cc12h  <= tpg11_q_cc11h;
      f12_q_cc12h    <= f11x_cc11h;
      x12_q_cc12h    <= x11_q_cc11h;
      st12_q_cc12h   <= st11_q_cc11h;
      xs12_q_cc12h   <= xs_cc11h;
      setc12_q_cc12h <= setc11_q_cc11h;
      dz12_q_cc12h   <= dz11_q_cc11h;
      dd12_q_cc12h   <= dd11_q_cc11h;
      f1_12_q_cc12h  <= f1_cc11h;
      fd1_12_q_cc12h <= fd1_cc11h;
      lim12_q_cc12h  <= lim_cc11h;
      b12_q_cc12h    <= b_cc11h;
      bd12_q_cc12h   <= bd_cc11h;
      pd12_q_cc12h   <= pd_cc11h;
    end
  end

  // 12: next' and the trigger.
  // a ahead of b in the stride's direction (signed offsets).
  function automatic logic ahd(input logic [WNX-1:0] a, input logic [WNX-1:0] b, input logic sg);
    return sg ? ($signed(a) < $signed(b)) : ($signed(a) > $signed(b));
  endfunction
  logic sg12_cc12h;
  assign sg12_cc12h = st12_q_cc12h[3];
  logic [WNX-1:0] x_cc12h;
  assign x_cc12h = ({WNX{xs12_q_cc12h[0]}} & x12_q_cc12h) | ({WNX{xs12_q_cc12h[1]}} & n13_q_cc13h)
                         | ({WNX{xs12_q_cc12h[2]}} & n14_q_cc14h) | ({WNX{xs12_q_cc12h[3]}} & n15_q_cc15h);
  logic [WNX-1:0] xd_cc12h;
  assign xd_cc12h = x_cc12h + pd12_q_cc12h;
  logic ax_cc12h;
  assign ax_cc12h = ahd(x_cc12h, f12_q_cc12h, sg12_cc12h);
  logic alim_cc12h;
  assign alim_cc12h = ahd(x_cc12h, lim12_q_cc12h, sg12_cc12h);
  logic abd_cc12h;
  assign abd_cc12h = ahd(x_cc12h, bd12_q_cc12h, sg12_cc12h);
  logic [WNX-1:0] n0_cc12h;
  assign n0_cc12h = ax_cc12h ? x_cc12h : f1_12_q_cc12h;
  logic [WNX-1:0] end_cc12h;
  assign end_cc12h = ax_cc12h ? (alim_cc12h ? x_cc12h : (abd_cc12h ? b12_q_cc12h : xd_cc12h))
                                      : (dd12_q_cc12h ? b12_q_cc12h : fd1_12_q_cc12h);
  logic trig_cc12h;
  `ifdef CCV_CTL_ST_SFULL_IGNORED   // the control: a trigger not refused when the sequencer is full
  localparam bit SFI = 1'b1;
`else
  localparam bit SFI = 1'b0;
`endif
  assign trig_cc12h = tg12_q_cc12h && !dz12_q_cc12h && !(ax_cc12h && alim_cc12h) && (SFI || !sfull_cc12h);
  logic [WNX-1:0] nxp_cc12h;
  // A refused trigger (MA rev 544) keeps x, the next the table holds, so
  // only a next the table took is ever forwarded (MA rev 545).
`ifdef CCV_CTL_ST_REFUSED_FWD   // the control: a refused trigger's end forwarded
  assign nxp_cc12h = (trig_cc12h || (tg12_q_cc12h && !dz12_q_cc12h && !(ax_cc12h && alim_cc12h))) ? end_cc12h : x_cc12h;
`else
  assign nxp_cc12h = trig_cc12h ? end_cc12h : x_cc12h;
`endif
  // The write-back's one-hot: when next moves (C set it, a trigger moved
  // it, or it came from an event ahead whose own write was cancelled);
  // none when a later event of the entry is in 11 or C (it is then in 12
  // or 11 as this one writes: its own write follows and carries this
  // one's next).
  logic [NST-1:0] lw_cc12h;
  logic lwk_cc12h;
  assign lwk_cc12h = v12_q_cc12h && (trig_cc12h || !xs12_q_cc12h[0] || setc12_q_cc12h)
                && !(v11_q_cc11h && (te11_q_cc11h == te12_q_cc12h));
  always_comb begin
    for (int i = 0; i < NST; i++)
      lw_cc12h[i] = lwk_cc12h && (te12_q_cc12h == WE'(i)) && !w1_q_cc10h[i];
  end

  logic           tv_q_cc13h;
  (* keep *) logic [WE-1:0]  te_q_cc13h;
  logic [WPG-1:0] tpg_q_cc13h;
  logic [WNX-1:0] tn0_q_cc13h, tend_q_cc13h;
  logic [3:0]     tst_q_cc13h;
  logic v13_en_cc12h;
  assign v13_en_cc12h = v12_q_cc12h || v13_q_cc13h;
  logic v14_en_cc13h;
  assign v14_en_cc13h = v13_q_cc13h || v14_q_cc14h;
  logic v15_en_cc14h;
  assign v15_en_cc14h = v14_q_cc14h || v15_q_cc15h;
  logic f13_en_cc12h;
  assign f13_en_cc12h = v12_q_cc12h;
  logic lw_en_cc12h;
  assign lw_en_cc12h = v12_q_cc12h || (|lw_q_cc13h);
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      v13_q_cc13h <= 1'b0;
      tv_q_cc13h  <= 1'b0;
    end else if (v13_en_cc12h) begin
      v13_q_cc13h <= v12_q_cc12h;
      tv_q_cc13h  <= v12_q_cc12h && trig_cc12h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) lw_q_cc13h <= '0;
    else if (lw_en_cc12h) lw_q_cc13h <= lw_cc12h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (f13_en_cc12h) begin
      te13_q_cc13h <= te12_q_cc12h;
      n13_q_cc13h  <= nxp_cc12h;
      te_q_cc13h   <= te12_q_cc12h;
      tpg_q_cc13h  <= tpg12_q_cc12h;
      tn0_q_cc13h  <= n0_cc12h;
      tend_q_cc13h <= end_cc12h;
      tst_q_cc13h  <= st12_q_cc12h;
    end
  end
  // 14 and 15: the forwards' history (writes landing after C read).
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) v14_q_cc14h <= 1'b0;
    else if (v14_en_cc13h) begin
      v14_q_cc14h <= v13_q_cc13h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) v15_q_cc15h <= 1'b0;
    else if (v15_en_cc14h) begin
      v15_q_cc15h <= v14_q_cc14h;
    end
  end
  logic h14_en_cc13h;
  assign h14_en_cc13h = v13_q_cc13h;
  always_ff @(posedge dcu_core_clk) begin
    if (h14_en_cc13h) begin
      te14_q_cc14h <= te13_q_cc13h;
      n14_q_cc14h  <= n13_q_cc13h;
    end
  end
  logic h15_en_cc14h;
  assign h15_en_cc14h = v14_q_cc14h;
  always_ff @(posedge dcu_core_clk) begin
    if (h15_en_cc14h) begin
      te15_q_cc15h <= te14_q_cc14h;
      n15_q_cc15h  <= n14_q_cc14h;
    end
  end
  assign tv_cc13h   = tv_q_cc13h;
  assign te_cc13h   = te_q_cc13h;
  assign tpg_cc13h  = tpg_q_cc13h;
  assign tn0_cc13h  = tn0_q_cc13h;
  assign tend_cc13h = tend_q_cc13h;
  assign tst_cc13h  = tst_q_cc13h;

`ifndef SYNTHESIS
  `CCV_ASSERT(pf_st_sel_onehot, !evb_q_cc09h || $onehot0(sel_cc09h))
  `CCV_ASSERT(pf_st_w1_onehot, $onehot0(w1_q_cc10h))
  // ccv_dcu's loop from dcu_pf_seq (sfull; CCV-L23): no trigger goes while the sequencer is full
  // (sfull-ignored).
  `CCV_ASSERT(pf_st_sfull_refused, !(sfull_cc12h && trig_cc12h))
  `CCV_COVER(pf_st_forward_c, evb_q_cc09h && |(hit_cc09h & w1_q_cc10h))
  `CCV_COVER(pf_st_forward_w, evb_q_cc09h && |(hit_cc09h & w2_q_cc10h))
  `CCV_COVER(pf_st_replace, wr_cc09h && alloc_cc09h && !anyinv_cc09h)
  `CCV_COVER(pf_st_multi_hit, evb_q_cc09h && !$onehot0(hit_cc09h))
`endif

endmodule
`undef CCV_CLK
`undef CCV_RST
