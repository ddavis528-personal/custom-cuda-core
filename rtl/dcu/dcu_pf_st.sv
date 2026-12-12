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
//       are written. The trigger to the sequencer leaves on flops in 11
//       when the stream is confirmed (TRAIN misses at one stride, the first
//       counting; every miss in next-line mode) and has a stride: the
//       entry, its page, the line to run from (its last), the next line not
//       yet queued (an offset in the page, which may run past it either
//       way) and the stride.
//
// The sequencer (next) owns `next` once a stream runs; until it writes it
// back the table keeps the value it set on a stride change or allocation.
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
  // The trigger, to the sequencer.
  output logic                 tv_cc11h,
  output logic [WE-1:0]        te_cc11h,
  output logic [WPG-1:0]       tpg_cc11h,
  output logic [LPG-1:0]       tfrom_cc11h,
  output logic [WNX-1:0]       tnext_cc11h,
  output logic [3:0]           tst_cc11h,       // signed stride
  output logic                 trep_cc11h       // a replacement (counter 0x15)
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  wire rst_r01h = !rst_cr01h_n;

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
  wire ela_en_cc07h = el_q_cc07h;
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
  wire cf_en_cc09h = rst_r01h || clr_q_cc08h || clr2_q_cc09h;
  logic           nl_cf_cc09h, trn1_cf_cc09h;
  logic [2:0]     smax_cf_cc09h;
  logic [1:0]     train_cf_cc09h;
  logic [NST-1:0] rng_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (cf_en_cc09h) begin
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
  logic [WNX-1:0]       nx_q_cc10h  [NST];
  logic [3:0]           st_q_cc10h  [NST];
  logic [1:0]           cf_q_cc10h  [NST];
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
  wire [WPG-1:0]  pgb_cc09h = lab_q_cc09h[WLA-1:LPG];
  wire [LPG-1:0]  lob_cc09h = lab_q_cc09h[LPG-1:0];
  wire [WPG-1:0]  pgc_cc10h = lac_q_cc10h[WLA-1:LPG];
  wire [LPG-1:0]  loc_cc10h = lac_q_cc10h[LPG-1:0];

  // ---- 08 A: page match and distance -------------------------------------
  wire [WPG-1:0] pga_cc08h = elaa_q_cc08h[WLA-1:LPG];
  wire [LPG-1:0] loa_cc08h = elaa_q_cc08h[LPG-1:0];
  logic [NST-1:0] pm_cc08h;
  logic [2:0]     ds_cc08h [NST];
  always_comb begin
    for (int i = 0; i < NST; i++) begin
      pm_cc08h[i] = v_q_cc10h[i] && (pg_q_cc10h[i] == pga_cc08h);
      ds_cc08h[i] = dsum(loa_cc08h, last_q_cc10h[i], nl_cf_cc09h, smax_cf_cc09h);
    end
  end
  wire       fw1_cc08h  = evb_q_cc09h && (pgb_cc09h == pga_cc08h);
  wire [2:0] dsf1_cc08h = dsum(loa_cc08h, lob_cc09h, nl_cf_cc09h, smax_cf_cc09h);
  // C's line read from its register, not pgc/loc: the declared bypass names it.
  wire       fw2_cc08h  = evc_q_cc10h && (lac_q_cc10h[WLA-1:LPG] == pga_cc08h);
  wire [2:0] dsf2_cc08h = dsum(loa_cc08h, lac_q_cc10h[LPG-1:0], nl_cf_cc09h, smax_cf_cc09h);

  logic [NST-1:0] pm_q_cc09h;
  logic [2:0]     ds_q_cc09h [NST];
  logic           fw1_q_cc09h, fw2_q_cc09h;
  logic [2:0]     dsf1_q_cc09h, dsf2_q_cc09h;
  wire evb_en_cc08h = eva_q_cc08h || evb_q_cc09h;
  wire ab_en_cc08h  = eva_q_cc08h;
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
  wire evc_en_cc09h = evb_q_cc09h || evc_q_cc10h;
  wire w2_en_cc09h  = evc_q_cc10h || (|w2_q_cc10h);
  wire bc_en_cc09h  = evb_q_cc09h;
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
  logic [WNX-1:0] nxs_e_cc10h[NST];
  for (genvar i = 0; i < NST; i++) begin : g_prim
    assign d4_e_cc10h[i]  = loc_cc10h[3:0] - last_q_cc10h[i][3:0];
    assign nxs_e_cc10h[i] = {1'b0, loc_cc10h, 1'b0} - WNX'(last_q_cc10h[i]);
    assign eq_e_cc10h[i]  = (d4_e_cc10h[i] == st_q_cc10h[i]);
  end
  // What the event does, the same for every entry: allocate, a miss with a
  // new stride (next moves), a use (stride and confidence kept).
  wire [3:0]     ast_cc10h = trn1_cf_cc09h ? 4'd1 : 4'd0;
  wire [1:0]     acf_cc10h = trn1_cf_cc09h ? train_cf_cc09h : 2'd0;
  wire [WNX-1:0] anx_cc10h = trn1_cf_cc09h ? (WNX'(loc_cc10h) + WNX'(1)) : WNX'(loc_cc10h);
  wire           mis_cc10h = !allc_q_cc10h && !usec_q_cc10h;
  wire           mnl_cc10h = mis_cc10h && nl_cf_cc09h;
  wire           mdl_cc10h = mis_cc10h && !nl_cf_cc09h;
  logic [WNX-1:0] nnx_e_cc10h [NST];
  logic [3:0]     nst4_e_cc10h[NST];
  logic [1:0]     ncf_e_cc10h [NST];
  for (genvar i = 0; i < NST; i++) begin : g_upd
    always_comb begin
      logic chg, inc;
      chg = mdl_cc10h && !eq_e_cc10h[i];    // a new stride
      inc = mdl_cc10h &&  eq_e_cc10h[i];    // the stride again
      nst4_e_cc10h[i] = ({4{allc_q_cc10h}} & ast_cc10h)
                      | ({4{mnl_cc10h}}    & 4'd1)
                      | ({4{mdl_cc10h}}    & d4_e_cc10h[i])
                      | ({4{usec_q_cc10h}} & st_q_cc10h[i]);
      ncf_e_cc10h[i]  = ({2{allc_q_cc10h}} & acf_cc10h)
                      | ({2{chg}}          & 2'd1)
                      | ({2{inc}}          & ((cf_q_cc10h[i] == 2'd3) ? 2'd3 : cf_q_cc10h[i] + 2'd1))
                      | ({2{usec_q_cc10h || mnl_cc10h}} & cf_q_cc10h[i]);
      nnx_e_cc10h[i]  = ({WNX{allc_q_cc10h}} & anx_cc10h)
                      | ({WNX{chg}}          & nxs_e_cc10h[i])
                      | ({WNX{!allc_q_cc10h && !chg}} & nx_q_cc10h[i]);
    end
  end
  // The trigger's copy of the update, from the picked entry's primitives.
  logic [WNX-1:0] nx_w_cc10h, nxs_w_cc10h;
  logic [3:0]     st_w_cc10h, d4_w_cc10h;
  logic [1:0]     cf_w_cc10h;
  logic           eq_w_cc10h;
  always_comb begin
    nx_w_cc10h = '0; nxs_w_cc10h = '0; st_w_cc10h = '0; d4_w_cc10h = '0; cf_w_cc10h = '0;
    for (int i = 0; i < NST; i++) begin
      nx_w_cc10h  |= {WNX{w1s_q_cc10h[i]}} & nx_q_cc10h[i];
      nxs_w_cc10h |= {WNX{w1s_q_cc10h[i]}} & nxs_e_cc10h[i];
      st_w_cc10h  |= {4{w1s_q_cc10h[i]}}   & st_q_cc10h[i];
      d4_w_cc10h  |= {4{w1s_q_cc10h[i]}}   & d4_e_cc10h[i];
      cf_w_cc10h  |= {2{w1s_q_cc10h[i]}}   & cf_q_cc10h[i];
    end
    eq_w_cc10h = |(w1s_q_cc10h & eq_e_cc10h);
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
      nst4_cc10h = ast_cc10h;
      ncf_cc10h  = acf_cc10h;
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
  wire v_en_cc10h = clr2_q_cc09h || (evc_q_cc10h && allc_q_cc10h && !repc_q_cc10h);
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) v_q_cc10h <= '0;
    else if (v_en_cc10h) v_q_cc10h <= clr2_q_cc09h ? '0 : (v_q_cc10h | w1_q_cc10h);
  end
  for (genvar i = 0; i < NST; i++) begin : g_ent
    wire f_en_cc10h = w1_q_cc10h[i];
    always_ff @(posedge dcu_core_clk) begin
      if (f_en_cc10h) begin
        pg_q_cc10h[i]   <= ({WPG{allc_q_cc10h}} & pgc_cc10h) | ({WPG{!allc_q_cc10h}} & pg_q_cc10h[i]);
        last_q_cc10h[i] <= loc_cc10h;
        nx_q_cc10h[i]   <= nnx_e_cc10h[i];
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
  wire agsh_en_cc10h = |agen_cc10h[NST-1:RSH];
  for (genvar i = 0; i < NST; i++) begin : g_age
    wire ag_en_cc10h = (i < RSH) ? agen_cc10h[i] : agsh_en_cc10h;
    always_ff @(posedge dcu_core_clk) begin
      if (rst_r01h) ag_q_cc10h[i] <= '0;
      else if (ag_en_cc10h) ag_q_cc10h[i] <= agn_cc10h[i];
    end
  end

  // ---- 11: the trigger -----------------------------------------------------
  logic [WE-1:0] te_cc10h;
  always_comb begin
    te_cc10h = '0;
    for (int i = 0; i < NST; i++) te_cc10h |= {WE{w1_q_cc10h[i]}} & WE'(i);
  end
  logic           tv_q_cc11h, trep_q_cc11h;
  logic [WE-1:0]  te_q_cc11h;
  logic [WPG-1:0] tpg_q_cc11h;
  logic [LPG-1:0] tfrom_q_cc11h;
  logic [WNX-1:0] tnext_q_cc11h;
  logic [3:0]     tst_q_cc11h;
  wire tg_cc10h = evc_q_cc10h && go_cc10h && !clr_q_cc08h;
  wire tv_en_cc10h = evc_q_cc10h || tv_q_cc11h || trep_q_cc11h;
  wire tf_en_cc10h = evc_q_cc10h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      tv_q_cc11h   <= 1'b0;
      trep_q_cc11h <= 1'b0;
    end else if (tv_en_cc10h) begin
      tv_q_cc11h   <= tg_cc10h;
      trep_q_cc11h <= evc_q_cc10h && repc_q_cc10h && !clr_q_cc08h;
    end
  end
  // The fields load with every event in C (tv says whether they trigger):
  // the trigger's own condition is too deep for a gate.
  always_ff @(posedge dcu_core_clk) begin
    if (tf_en_cc10h) begin
      te_q_cc11h    <= te_cc10h;
      tpg_q_cc11h   <= pgc_cc10h;
      tfrom_q_cc11h <= loc_cc10h;
      tnext_q_cc11h <= nnx_cc10h;
      tst_q_cc11h   <= nst4_cc10h;
    end
  end
  assign tv_cc11h    = tv_q_cc11h;
  assign trep_cc11h  = trep_q_cc11h;
  assign te_cc11h    = te_q_cc11h;
  assign tpg_cc11h   = tpg_q_cc11h;
  assign tfrom_cc11h = tfrom_q_cc11h;
  assign tnext_cc11h = tnext_q_cc11h;
  assign tst_cc11h   = tst_q_cc11h;

`ifndef SYNTHESIS
  `CCV_ASSERT(pf_st_sel_onehot, !evb_q_cc09h || $onehot0(sel_cc09h))
  `CCV_ASSERT(pf_st_w1_onehot, $onehot0(w1_q_cc10h))
  `CCV_COVER(pf_st_forward_c, evb_q_cc09h && |(hit_cc09h & w1_q_cc10h))
  `CCV_COVER(pf_st_forward_w, evb_q_cc09h && |(hit_cc09h & w2_q_cc10h))
  `CCV_COVER(pf_st_replace, wr_cc09h && alloc_cc09h && !anyinv_cc09h)
  `CCV_COVER(pf_st_multi_hit, evb_q_cc09h && !$onehot0(hit_cc09h))
`endif

endmodule
`undef CCV_CLK
`undef CCV_RST
