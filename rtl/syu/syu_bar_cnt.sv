//===-- syu_bar_cnt.sv - SYU: entries, check set, slots, C (syu_bar, S18) -===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 126): S3 (kind 7), S4 (the count rule and its
//       split), S5 and S5a (the check set), S14 (P2, P3, P8), S18
//       (syu_bar's split: this is syu_bar_cnt).
// Model: sim/syu/syu_core.cpp: stageX()'s count split, mArrive()'s and
//       mInit()'s entry writes, mExit()'s check set, complete()'s counter
//       and parity, stageC() and drainP8(), applyOp()'s slot copy, check
//       and entry clears.
//
// One instance, under syu_bar's wiring-only parent. It holds the 64
// barrier entries (n, counter, parity) with an n = 0 bit per (slot, id),
// the check set (8 x 16) with a per-slot any bit to front, the slot copy
// (O2's op 1 and op 0), the count split's X-to-M state, the drain's head
// (P8) and C1 and C2. In the model's order within a cycle:
//
// - M (pipe's M register): a default-rule arrive completes (counter 0,
//   parity flips) as row and pipe find; else pipe counts its new lanes into
//   its pending-count flop, which cnt adds into that entry's counter the
//   next cycle unless the entry completes then (P9, SI-21);
//   a count-rule arrive adds p, or completes a phase a cycle (S18's split:
//   X flopped p and rem = p - need; while rem >= n, rem -= n and M holds),
//   the final phase leaving counter = rem; an init with n = 0 sets n and
//   its id's check bit; one with n != 0 spends two cycles (P9): the first
//   tests counter + the pending count (if its entry's) >= n from flops,
//   the second sets n and completes if the test met; an exit, unless it
//   leaves the CTA no live lane, sets the check bit of each id below the
//   slot's count with n = 0 that some context of the slot holds a segment
//   for.
// - C (P3, P8): the test row took last cycle applies if M completes
//   nothing and its check bit is still set (dtok): the bit clears, and a
//   completing test completes the entry. The head moves to the test when
//   the test is free; a new head is the find-first over the check set as
//   it stands (after M and the apply), the test's bit left out. C1 takes
//   the cycle's completion; C2 takes C1 (the slices move waiters at C2).
// - X (fx, front's D/X register, moving to M): the entry, forwarded from
//   M and the apply; mdf (n = 0), the split (p, rem), an init's n and
//   test, an exit's no-live-lane test; mclr, mnxf and xhold for M's next
//   cycle (the kill that acts then applied).
// - O2 (P1, last): op 1 writes the slot copy, clears the slot's check
//   bits and its count entries from base; op 0 clears the slot.
//
// busy (S19, the clock gate's quiesced): a keep flop, syu_bar's to ans,
// set the cycle after bar holds anything: pipe's M or pending count, M
// last cycle (mvd: pipe's W and W2 writes follow M by one and two cycles),
// or cnt's pending write, C1, C2, the drain's head or test, or a check
// bit (M's own counting state, an init's first cycle among it, rides with
// pipe's M). Each comes only from those or from front's fx and
// O2, which front's busy covers, so bar is empty the cycle after both are
// low (syu_bar_cnt_busy).
//
// Stage tags (CCV-L23): cnt's state is one stage, cb01h; every input is
// tagged cb00h.
//
// Gates (CG): an entry (n, counter, parity: 21 flops) on an entry lead
// (M's next entry, the test's, O1's op 1 range); the n = 0 bits and the
// check bits by slot (16 each); the slot copy by slot (44); the X-to-M
// state on X's lead (front may load or hold fx: vb, qne, fxv); C1 and C2
// on a completion lead. The leads are cnt's own flops, set a cycle ahead.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK syu_core_clk
`define CCV_RST rst_r01h
module syu_bar_cnt #(
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,       // 5
  localparam int SW = ccv_prov_pkg::CCV_P_W_CTA_SLOT,      // 3
  localparam int NS = 1 << SW,                             // 8 CTA slots
  localparam int IW = ccv_params_pkg::CCV_W_BAR_ID,        // 4
  localparam int NI = 1 << IW,                             // 16 barrier ids
  localparam int EW = ccv_params_pkg::CCV_W_BAR_ENTRY,     // 6
  localparam int NE = ccv_params_pkg::CCV_BARRIER_ENTRIES, // 64
  localparam int BCW = ccv_params_pkg::CCV_L_W_BAR_COUNT,  // 5
  localparam int LM = ccv_params_pkg::CCV_W_LANE_MASK,     // 32
  localparam int CW = 10,                                  // a count (S3 kind 7)
  localparam int PW = 6                                    // a popcount of 32 lanes
) (
  input  logic                 syu_core_clk,
  input  logic                 rst_n,
  // The kill's input: it acts next cycle (front's boundary flop, P4).
  input  logic                 kin_cb00h,
  input  logic [NW-1:0]        kinm_cb00h,
  // front: the D lead (a report lands, or is queued), fx, O1's op and O2's.
  input  logic                 frv_cb00h,       // fr, R's register, is valid (P10: fx's lead)
  input  logic                 frc_cb00h,       //   its kind is one cnt counts (M's counting state's lead)
  input  logic                 fxv_cb00h,
  input  logic [WW-1:0]        fxw_cb00h,
  input  logic [SW-1:0]        fxsl_cb00h,
  input  logic [IW-1:0]        fxid_cb00h,
  input  logic [2:0]           fxkd_cb00h,
  input  logic [LM-1:0]        fxis_cb00h,
  input  logic [LM-1:0]        fxgu_cb00h,
  input  logic [CW-1:0]        fxax_cb00h,      // an init's n (aux's low bits)
  input  logic [EW-1:0]        fxent_cb00h,     // base[slot] + id
  input  logic [PW-1:0]        fxp_cb00h,       // popcount(issue & guard)
  input  logic [NE-1:0]        fxoh_cb00h,      // the entry, one-hot (front's)
  input  logic [1:0]           o1k_cb00h,       // O1 holds an op 0 [0] or an op 1 [1]
  input  logic [SW-1:0]        o1sl_cb00h,
  input  logic [EW-1:0]        o1bs_cb00h,
  input  logic [BCW-1:0]       o1ct_cb00h,
  input  logic                 o2v_cb00h,
  input  logic [3:0]           o2op_cb00h,      // one-hot: [0] free [1] alloc [2] demote [3] restore
  input  logic [SW-1:0]        o2sl_cb00h,
  input  logic [NW-1:0]        o2mk_cb00h,
  input  logic [EW-1:0]        o2bs_cb00h,
  input  logic [BCW-1:0]       o2ct_cb00h,
  // pipe's M register (after the kill).
  input  logic                 mv_cb00h,
  input  logic                 mar_cb00h,       // an arrive
  input  logic                 mex_cb00h,       // an exit
  input  logic                 min_cb00h,       // an init
  input  logic [WW-1:0]        mw_cb00h,
  input  logic [SW-1:0]        msl_cb00h,
  input  logic [IW-1:0]        mid_cb00h,
  input  logic [EW-1:0]        ment_cb00h,
  // pipe's pending-count flop (P9): last cycle's default arrive's new
  // lanes (lanes & ~seg_old), counted, and their entry.
  input  logic                 pv_cb00h,
  input  logic [EW-1:0]        pe_cb00h,
  input  logic [PW-2:0]        pnl_cb00h,       // the count's halves (pipe's: lanes 0-15, 16-31)
  input  logic [PW-2:0]        pnh_cb00h,
  input  logic                 mown_cb00h,      // the arrive's segment covers its context's live lanes
  input  logic                 msnz_cb00h,      //   and is not 0
  input  logic [LM-1:0]        mln_cb00h,       // an exit's lanes
  // row's flops.
  input  logic                 cpo_cb00h,       // cov_pre for M's arrive
  input  logic                 rvo_cb00h,       // rv_other
  input  logic [NW*NI-1:0]     rv_cb00h,        // row-valid, [NI*v + id]
  input  logic [NW*LM-1:0]     live_cb00h,      // live lanes, [LM*v + lane]
  input  logic [NW-1:0]        lnz_cb00h,
  input  logic                 dtc_cb00h,       // the drain's test completes
  // To row (and pipe): M's rule, the slot copy, the drain.
  output logic                 mdf_o_cb01h,     // M's entry is under the default rule (n = 0)
  output logic                 mclr_o_cb01h,    // M completes a count-rule phase or an init
  output logic                 mfl_o_cb01h,     //   and flips its entry's parity (P13: not when k is even)
  output logic                 mnxf_o_cb01h,    // M holds its counted arrive for the final phase next
  output logic                 mi1_o_cb01h,     // M holds an init's first cycle (P9: it writes next cycle)
  output logic [PW-1:0]        mrem_o_cb01h,    // a count-rule phase's remainder after it (the final's: lanes left over)
  output logic [NE-1:0]        par_o_cb01h,     // each entry's parity (X's wait.phase reads its own)
  output logic [NS-1:0]        sv_o_cb01h,      // the slot copy: valid
  output logic [NS*NW-1:0]     smk_o_cb01h,     //   contexts
  output logic                 dhv_o_cb01h,     // the drain's head (P8)
  output logic [SW-1:0]        dhsl_o_cb01h,
  output logic [IW-1:0]        dhid_o_cb01h,
  output logic                 dhn0_o_cb01h,    //   its entry's n = 0
  output logic                 dtok_o_cb01h,    // the test's check bit is still set
  output logic                 xhs_o_cb01h,     // xhold, row's and pipe's copy (NGD-7: xhold_o is front's)
  output logic                 xhr_o_cb01h,     // xhold, pipe's read address's own copy (NGD-8)
  // To front.
  output logic [NS-1:0]        chk_o_cb01h,     // a slot's check bits: any set
  output logic                 xhold_o_cb01h,   // M is busy next cycle: fx and O1 hold
  output logic                 mcwa_o_cb01h,    // M holds a count-rule arrive phase (P10: X holds when its warp is M's)
  output logic                 mcwap_o_cb01h,   //   pipe's copy
  // To the slices: C1's lead and C2's completion (S14 P2).
  output logic [NW-1:0]        c1hit_o_cb01h,
  output logic [NW-1:0]        c2hit_o_cb01h,
  output logic [IW-1:0]        c2id_o_cb01h,
  output logic                 c2par_o_cb01h,   //   the parity after the flip
  output logic                 c2first_o_cb01h,
  output logic                 c2final_o_cb01h,
  // To ans (through syu_bar): busy, the clock gate's quiesced (S19).
  output logic                 busy_o_cb01h
);

  // The bench's mutants (test/syu/run-rtl.sh), each a behaviour the bench
  // must catch.
`ifdef CCV_MUT_CNT_NOFWD
  localparam bit M_NOFWD = 1'b1;   // X reads its entry without this cycle's M write
`else
  localparam bit M_NOFWD = 1'b0;
`endif
`ifdef CCV_MUT_CNT_NODIV
  localparam bit M_NODIV = 1'b1;   // P13: the final applies the undivided remainder
`else
  localparam bit M_NODIV = 1'b0;
`endif
`ifdef CCV_MUT_CNT_P13PAR
  localparam bit M_P13PAR = 1'b1;   // P13: the parity flips once, not k mod 2
`else
  localparam bit M_P13PAR = 1'b0;
`endif
`ifdef CCV_MUT_CNT_HEADSELF
  localparam bit M_HEADSELF = 1'b1;   // the head's find-first keeps the test's bit
`else
  localparam bit M_HEADSELF = 1'b0;
`endif
`ifdef CCV_MUT_CNT_EXITLIVE
  localparam bit M_EXITLIVE = 1'b1;   // an exit sets check bits though the CTA has no live lane
`else
  localparam bit M_EXITLIVE = 1'b0;
`endif
`ifdef CCV_MUT_CNT_NOPEND
  localparam bit M_NOPEND = 1'b1;   // an init's test leaves out the pending count
`else
  localparam bit M_NOPEND = 1'b0;
`endif
`ifdef CCV_MUT_CNT_BUSYNODRAIN
  localparam bit M_BUSYNODRAIN = 1'b1;   // busy without the drain (check set, head, test)
`else
  localparam bit M_BUSYNODRAIN = 1'b0;
`endif
`ifdef CCV_MUT_CNT_LEADHOLD
  localparam bit M_LEADHOLD = 1'b1;   // M's entry lead drops while M holds
`else
  localparam bit M_LEADHOLD = 1'b0;
`endif

  localparam logic [2:0] K_ARRIVE = 3'd0, K_EXIT = 3'd3, K_INIT = 3'd7;

  // Log-depth arithmetic (Kogge-Stone): Yosys's own adders and compares
  // ripple, and cnt's X path is need, compare, select (S18's "about 17").
  localparam int AW = CW + 3;   // every count, doubled and summed, fits
  function automatic logic [AW:0] ksadd(input logic [AW-1:0] a, input logic [AW-1:0] b, input logic ci);
    // a + b + ci, with the carry out at [AW].
    logic [AW-1:0] p, g, pp, gg, g2, p2;
    p = a ^ b;
    g = a & b;
    gg = g;
    gg[0] = g[0] | (p[0] & ci);
    pp = p;
    for (int s = 1; s < AW; s = s * 2) begin
      g2 = gg;
      p2 = pp;
      for (int i = s; i < AW; i++) begin
        g2[i] = gg[i] | (pp[i] & gg[i-s]);
        p2[i] = pp[i] & pp[i-s];
      end
      gg = g2;
      pp = p2;
    end
    return {gg[AW-1], p ^ {gg[AW-2:0], ci}};
  endfunction
  // a >= b (unsigned): the carry out of a + ~b + 1.
  function automatic logic kge(input logic [AW-1:0] a, input logic [AW-1:0] b);
    logic [AW:0] t;
    t = ksadd(a, ~b, 1'b1);
    return t[AW];
  endfunction
  // a + b - c, and a + b >= c: a carry-save layer, then one carry chain.
  function automatic logic [AW:0] ksadd3(input logic [AW-1:0] a, input logic [AW-1:0] b, input logic [AW-1:0] c);
    logic [AW-1:0] sm, cy;
    logic          ct;
    logic [AW:0]   t;
    sm = a ^ b ^ ~c;
    cy = {((a[AW-2:0] & b[AW-2:0]) | (a[AW-2:0] & ~c[AW-2:0]) | (b[AW-2:0] & ~c[AW-2:0])), 1'b0};
    ct = (a[AW-1] & b[AW-1]) | (a[AW-1] & ~c[AW-1]) | (b[AW-1] & ~c[AW-1]);
    t  = ksadd(sm, cy, 1'b1);
    return {t[AW] | ct, t[AW-1:0]};
  endfunction
  // a - b - c (a carry-save layer, then one carry chain).
  function automatic logic [AW-1:0] ksub3(input logic [AW-1:0] a, input logic [AW-1:0] b, input logic [AW-1:0] c);
    logic [AW-1:0] sm, cy, nb, nc;
    logic [AW:0]   t;
    nb = ~b;
    nc = ~c;
    sm = a ^ nb ^ nc;
    cy = {((a[AW-2:0] & nb[AW-2:0]) | (a[AW-2:0] & nc[AW-2:0]) | (nb[AW-2:0] & nc[AW-2:0])), 1'b1};
    t  = ksadd(sm, cy, 1'b1);
    return t[AW-1:0];
  endfunction
  // a + b + c - d, and a + b + c >= d (two carry-save layers, then one
  // carry chain; the sum fits AW).
  function automatic logic [AW:0] ksadd4(input logic [AW-1:0] a, input logic [AW-1:0] b, input logic [AW-1:0] c,
                                         input logic [AW-1:0] d);
    logic [AW-1:0] sm, cy;
    sm = a ^ b ^ c;
    cy = {((a[AW-2:0] & b[AW-2:0]) | (a[AW-2:0] & c[AW-2:0]) | (b[AW-2:0] & c[AW-2:0])), 1'b0};
    return ksadd3(sm, cy, d);
  endfunction
  // a + b + x - d, and a + b + x >= d, with x (a late input) in the second
  // carry-save layer only.
  function automatic logic [AW:0] ksadd4x(input logic [AW-1:0] a, input logic [AW-1:0] b, input logic [AW-1:0] d,
                                          input logic [AW-1:0] x);
    logic [AW-1:0] nd, sm, cy, sm2, cy2;
    logic          ct, ct2;
    logic [AW:0]   t;
    nd  = ~d;
    sm  = a ^ b ^ nd;
    cy  = {((a[AW-2:0] & b[AW-2:0]) | (a[AW-2:0] & nd[AW-2:0]) | (b[AW-2:0] & nd[AW-2:0])), 1'b1};
    ct  = (a[AW-1] & b[AW-1]) | (a[AW-1] & nd[AW-1]) | (b[AW-1] & nd[AW-1]);
    sm2 = sm ^ cy ^ x;
    cy2 = {((sm[AW-2:0] & cy[AW-2:0]) | (sm[AW-2:0] & x[AW-2:0]) | (cy[AW-2:0] & x[AW-2:0])), 1'b0};
    ct2 = (sm[AW-1] & cy[AW-1]) | (sm[AW-1] & x[AW-1]) | (cy[AW-1] & x[AW-1]);
    t   = ksadd(sm2, cy2, 1'b0);
    return {t[AW] | ct | ct2, t[AW-1:0]};
  endfunction
  // c + p for a counter and a popcount (P9's pending add): the low bits
  // Kogge-Stone, the high bits incremented beside it and selected by the
  // carry, so the popcount's path is short.
  function automatic logic [CW-1:0] cadd(input logic [CW-1:0] c, input logic [PW-1:0] p);
    logic [PW-1:0] pp, gg, g2, p2, x;
    logic [CW-PW-1:0] hi;
    x  = c[PW-1:0] ^ p;
    gg = c[PW-1:0] & p;
    pp = x;
    for (int s = 1; s < PW; s = s * 2) begin
      g2 = gg;
      p2 = pp;
      for (int i = s; i < PW; i++) begin
        g2[i] = gg[i] | (pp[i] & gg[i-s]);
        p2[i] = pp[i] & pp[i-s];
      end
      gg = g2;
      pp = p2;
    end
    hi = c[CW-1:PW] + (CW-PW)'(1);
    return {gg[PW-1] ? hi : c[CW-1:PW], x ^ {gg[PW-2:0], 1'b0}};
  endfunction
  // c + a + b for a counter and the pending count's two halves: a
  // carry-save layer over the low bits, then cadd's chain (the halves'
  // path is short; c's is cadd's).
  function automatic logic [CW-1:0] cadd2(input logic [CW-1:0] c, input logic [PW-2:0] a, input logic [PW-2:0] b);
    logic [PW-1:0] sm, k, k2, pp, gg, g2, p2, x;
    logic [CW-PW-1:0] hi;
    logic          co;
    sm = c[PW-1:0] ^ PW'(a) ^ PW'(b);
    k  = (c[PW-1:0] & PW'(a)) | (c[PW-1:0] & PW'(b)) | (PW'(a) & PW'(b));
    k2 = {k[PW-2:0], 1'b0};
    x  = sm ^ k2;
    gg = sm & k2;
    pp = x;
    for (int s = 1; s < PW; s = s * 2) begin
      g2 = gg;
      p2 = pp;
      for (int i = s; i < PW; i++) begin
        g2[i] = gg[i] | (pp[i] & gg[i-s]);
        p2[i] = pp[i] & pp[i-s];
      end
      gg = g2;
      pp = p2;
    end
    co = gg[PW-1] | k[PW-1];   // c + a + b < 2^(PW+1): one carry at most
    hi = c[CW-1:PW] + (CW-PW)'(1);
    return {co ? hi : c[CW-1:PW], x ^ {gg[PW-2:0], 1'b0}};
  endfunction
  // A need as X compares it with p: exact while 0 < need < 63, else 63,
  // which no p reaches (p <= LM < 63).
  function automatic logic [PW-1:0] sat6(input logic [CW:0] v, input logic ok);
    sat6 = (ok && v[CW:PW] == '0) ? v[PW-1:0] : '1;
  endfunction

  // ---- Reset (RST-1) ----
  logic rst_cb01h_n;
  always_ff @(posedge syu_core_clk) rst_cb01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cb01h_n;

  // ---- The state ----
  logic [NE*CW-1:0] n_q_cb01h, cnt_q_cb01h;    // [CW*e +: CW]
  (* keep *) logic [NE-1:0] par_q_cb01h, par_k_cb01h;   // par_k: par_o's copy (NGD-7)
  // Each entry's need and need2 (n - counter, 2n - counter) as X compares
  // them with p (sat6), kept beside the entry so X's compares start at
  // flops (each write's from M's flops, the apply's from n).
  logic [NE*PW-1:0] ndp_q_cb01h, nd2p_q_cb01h; // [PW*e +: PW]
  logic [NE-1:0]    dty_q_cb01h;               // M or the test may have written it since O2 cleared it
  logic [PW-1:0]    wndp_cb01h, wnd2p_cb01h;    // M's write's
  logic [NS*NI-1:0] z_q_cb01h;                 // n = 0, [NI*slot + id]
  logic [NS*NI-1:0] chk_q_cb01h;               // the check set
  logic [NS-1:0]    sv_q_cb01h;
  // smk_k: the slot copy's output copy (NGD-7: row reads it 18 NGD deep, so
  // it must arrive at 3, and smk_q's own select runs 8.7).
  (* keep *) logic [NS*NW-1:0] smk_q_cb01h, smk_k_cb01h;
  logic [NS*EW-1:0] sbs_q_cb01h;
  logic [NS*BCW-1:0] sct_q_cb01h;
  (* keep *) logic [NS-1:0] chka_q_cb01h;     // the slot's check bits: any set
  (* keep *) logic [NS-1:0] chka_k_cb01h;     // chk_o's own copy (NGD-7, TI-958)
  // X's report as M reads it (forwarded at X: S18's split), and M's held
  // phase: p, need = n - counter, need2 = 2n - counter, n, counter, the
  // remainder after the next phase; an init's n; an exit's slot contexts
  // (and without its own) and its candidate ids (below the count, n = 0).
  logic [PW-1:0]    mp_q_cb01h;
  (* keep *) logic [PW-1:0] mrem_q_cb01h, mrem_k_cb01h;   // mrem_k: mrem_o's copy (NGD-7)
  logic [CW-1:0]    mn_q_cb01h, mc_q_cb01h, minn_q_cb01h;
  logic             mph_q_cb01h, mfst_q_cb01h, mnl_q_cb01h, minz_q_cb01h, minn0_q_cb01h;
  // P13: M holds a k-phase report's first (m1) or second (m2) cycle; its
  // final is P13's (mpf, first as well) with q's bit 0 set (mq0f: k even,
  // the parity unflipped); pr, the divide's partial remainder after M1.
  logic             m1_q_cb01h, m2_q_cb01h, mpf_q_cb01h, mq0f_q_cb01h;
  logic [PW-1:0]    pr_q_cb01h;
  // minw: minn's copy for the init's need after its write (wndp's fanout
  // to every entry follows it), so minn's other loads do not slow it.
  (* keep *) logic [CW-1:0] minw_q_cb01h;
  logic [NW-1:0]    msmk_q_cb01h;
  // An exit's slot has another context with a live lane (X's, from row's
  // lnz with M's exit forwarded: S5a (c)'s test from a flop at M).
  logic [NW-1:0]    msmko_q_cb01h;
  logic [NI-1:0]    mpre_q_cb01h;
  logic [NS-1:0]    msoh_q_cb01h;  // M's slot one-hot
  logic [NI-1:0]    mioh_q_cb01h;                // M's id one-hot
  logic             mnxf_q_cb01h;
  // P9: M holds an init's first cycle (mi1_k: mi1_o's copy); the pending
  // count's lead (M's entry last cycle, under the default rule).
  (* keep *) logic  mi1_q_cb01h, mi1_k_cb01h;
  logic             pl_q_cb01h;
  logic [EW-1:0]    pli_q_cb01h;
  // P9: the counter of M's entry after last cycle (csum), so the pending
  // add is one adder from a flop: pc + the pending count, into pli's entry.
  logic [CW-1:0]    pc_q_cb01h;
  // The outputs' registers are copied, one for cnt and one for the output,
  // each (* keep *) (NGD-7).
  (* keep *) logic  mdf_q_cb01h, mclr_q_cb01h, xhold_q_cb01h, mcwa_q_cb01h;
  // mdfw: mdf's copy for the entries' writes (their 64-way selects), so
  // M's other uses of mdf do not slow them.
  (* keep *) logic  mdfw_q_cb01h;
  (* keep *) logic  mdf_k_cb01h, mclr_k_cb01h, xhold_k_cb01h, mcwa_k_cb01h, xhold_s_cb01h, xhold_r_cb01h;
  (* keep *) logic  mcwa_p_cb01h;   // pipe's own copy of mcwa (NGD-7, TI-958: mcwa_o goes to front)
  // mfl: pipe's copy of mclr && !mq0f, for X's parity forward (P13).
  (* keep *) logic  mfl_k_cb01h;
  // The forward's own copies of M's kind flops, for its operand select
  // alone (the originals fan out to the needs' selects: depth).
  // (mph, minz and minn0's copies are kept inverted: synthesis merges a
  // same-valued copy into its original, keep or not.)
  (* keep *) logic  mclr_f_cb01h;
  (* keep *) logic  mphn_f_cb01h;
  (* keep *) logic  minzn_f_cb01h;
  (* keep *) logic  mnz_f_cb01h;
  // The drain (P8): the head and its check bit, the test, its entry and bit.
  logic             dhn0_q_cb01h, dhck_q_cb01h, dtv_q_cb01h;
  logic [SW-1:0]    dtsl_q_cb01h;
  logic [IW-1:0]    dtid_q_cb01h;
  (* keep *) logic  dhv_q_cb01h, dtok_q_cb01h;
  (* keep *) logic [SW-1:0] dhsl_q_cb01h;
  (* keep *) logic [IW-1:0] dhid_q_cb01h;
  logic [NS-1:0]    dhso_q_cb01h, dtso_q_cb01h;   // the head's and the test's slot, one-hot (0: none)
  logic [NI-1:0]    dhio_q_cb01h, dtio_q_cb01h;   //   and id
  // The drain's exclusion (ex) reads its own copies: the originals fan out
  // to the head's and test's other uses, and ex starts the find-first's
  // path (NGD). Kept true, not inverted: an inverted copy costs an
  // inverter after the find-first, which ends the loop (SI/p13.md).
  (* keep *) logic [NS-1:0] dhsox_q_cb01h, dtsox_q_cb01h;
  (* keep *) logic [NI-1:0] dhiox_q_cb01h, dtiox_q_cb01h;
  (* keep *) logic  dhv_k_cb01h, dtok_k_cb01h;                  // the outputs' copies (NGD-7)
  (* keep *) logic [SW-1:0] dhsl_k_cb01h;
  (* keep *) logic [IW-1:0] dhid_k_cb01h;
  // C1 and C2.
  logic             c1v_q_cb01h, c1par_q_cb01h, c1fst_q_cb01h, c1fin_q_cb01h;
  logic [SW-1:0]    c1sl_q_cb01h;
  logic [IW-1:0]    c1id_q_cb01h;
  logic [NW-1:0]    c1hit_q_cb01h, c2hit_q_cb01h;
  logic             c2v_q_cb01h, c2par_q_cb01h, c2fst_q_cb01h, c2fin_q_cb01h;
  logic [IW-1:0]    c2id_q_cb01h;
  // Leads.
  logic             xld_q_cb01h, xlc_q_cb01h, cl_q_cb01h, dra_q_cb01h;
  logic             mel_q_cb01h, all_q_cb01h, alw_q_cb01h;
  logic [EW-1:0]    mei_q_cb01h, dei_q_cb01h, allo_q_cb01h, alhi_q_cb01h;
  logic             msl_l_q_cb01h, osl_l_q_cb01h;
  logic [SW-1:0]    msli_q_cb01h, osli_q_cb01h;

  // ---- Per entry, from the flops: n = 0 ----
  logic [NE-1:0] ez_cb01h;
  always_comb
    for (int e = 0; e < NE; e++) ez_cb01h[e] = n_q_cb01h[CW*e +: CW] == '0;

  // ---- M ----
  // The default completion (S18): the same as row's and pipe's.
  logic dflt_cb01h, mcomp_cb01h, mda_cb01h, mca_cb01h, mcn0_cb01h, mcph_cb01h, mfin_cb01h;
  logic mnw_cb01h, mic_cb01h, more_cb01h, mhd_cb01h;
  logic [PW-1:0] rema_cb01h, rdv_cb01h;
  logic          q0_cb01h;
  assign dflt_cb01h  = mv_cb00h && mar_cb00h && mdf_q_cb01h && cpo_cb00h && mown_cb00h &&
                       (rvo_cb00h || msnz_cb00h);
  assign mcomp_cb01h = dflt_cb01h || mclr_q_cb01h;
  assign mda_cb01h   = mv_cb00h && mar_cb00h && mdf_q_cb01h;    // a default-rule arrive
  assign mca_cb01h   = mv_cb00h && mar_cb00h && !mdf_q_cb01h;   // a count-rule arrive
  assign mcn0_cb01h  = mca_cb01h && !mph_q_cb01h;               //   with no phase: counter += p
  assign mcph_cb01h  = mca_cb01h && mph_q_cb01h;                //   a phase this cycle
  assign mnw_cb01h   = mv_cb00h && min_cb00h && minz_q_cb01h && !mi1_q_cb01h;   // an init writes n
  // An n = 0 init (one cycle: an init with n != 0 is never mi1's and n = 0
  // at once, so this needs no mi1 term; the check set's and drain's).
  logic mnw0_cb01h;
  assign mnw0_cb01h  = mv_cb00h && min_cb00h && minz_q_cb01h && minn0_q_cb01h;
  assign mic_cb01h   = mv_cb00h && min_cb00h && mclr_q_cb01h;   //   and completes
  // The phase: the remainder after it (X flopped the first, p - need;
  // then M), another, and the remainder after the next.
  assign rema_cb01h = mrem_q_cb01h;
  // Another phase: X or M flopped it as xhold (the bench's assertion
  // checks it against the remainder).
  assign more_cb01h = xhold_q_cb01h;
  logic morec_cb01h;
  assign morec_cb01h = mn_q_cb01h[CW-1:PW] == '0 && rema_cb01h >= mn_q_cb01h[PW-1:0];
  assign mfin_cb01h = mcph_cb01h && !more_cb01h;
  // P13 (SA re:SI-26): a report of k >= 2 phases (rem >= n, so n < 32 and
  // rem < 32: 5 bits) holds M for 3 cycles. M1 divides rem by n, steps 4
  // to 2, into pr; M2 steps 1 and 0, into r (mrem) and q's bit 0; M3 is the
  // final phase with counter = r, the parity flipped k mod 2 (k = 1 + q),
  // and one completion, first and final. M1 and M2 write no entry and
  // complete nothing (mhd).
  assign mhd_cb01h = m1_q_cb01h || m2_q_cb01h;
  function automatic logic [PW-1:0] dstep(input logic [PW-1:0] r, input logic b,
                                          input logic [PW-1:0] n, output logic q);
    logic [PW-1:0] t;
    t = {r[PW-2:0], b};
    q = t >= n;
    return q ? t - n : t;
  endfunction
  // The divide reads its own copies of n and the remainder (mnd, mremd:
  // (* keep *), loaded beside mn and mrem), off their fanout trees (NGD).
  (* keep *) logic [PW-1:0] mnd_q_cb01h, mremd_q_cb01h;
  logic [PW-1:0] pr_n_cb01h;
  always_comb begin
    logic qx, qy;
    pr_n_cb01h = dstep(dstep(dstep('0, mremd_q_cb01h[4], mnd_q_cb01h, qx),
                             mremd_q_cb01h[3], mnd_q_cb01h, qx),
                       mremd_q_cb01h[2], mnd_q_cb01h, qx);
    rdv_cb01h  = dstep(dstep(pr_q_cb01h, mremd_q_cb01h[1], mnd_q_cb01h, qy),
                       mremd_q_cb01h[0], mnd_q_cb01h, q0_cb01h);
    if (M_NODIV) rdv_cb01h = mremd_q_cb01h;
  end
  // M's new counter for its entry. A default arrive writes it only when
  // it completes (0; P9: its count is pipe's pending count, added next
  // cycle); mewn: a count-rule arrive or an init writes it (mcn).
  // P9: an init's counter: X's (mc) for n = 0; for n != 0, its first
  // cycle's sum, which pc holds in its second (no pending count is of it
  // then: M held the init). (The forward selects its own, fci, from
  // copies of the flops: depth.)
  logic [CW-1:0] mci_cb01h;
  assign mci_cb01h = minn0_q_cb01h ? mc_q_cb01h : pc_q_cb01h;
  logic [CW-1:0] mcd_cb01h, mcn_cb01h;
  logic          mew_cb01h, mewn_cb01h, mpf_cb01h;
  assign mcd_cb01h = dflt_cb01h ? '0 : mc_q_cb01h;
  assign mcn_cb01h = mcn0_cb01h ? mc_q_cb01h + CW'(mp_q_cb01h) :
                     mcph_cb01h ? (more_cb01h ? '0 : CW'(rema_cb01h)) :
                     mic_cb01h ? '0 : mci_cb01h;
  assign mew_cb01h = mv_cb00h && ((mar_cb00h && !mhd_cb01h) || mnw_cb01h);
  assign mewn_cb01h = mv_cb00h && ((mar_cb00h && !mdfw_q_cb01h && !mhd_cb01h) || mnw_cb01h);
  // The default completion as the entries' writes read it (mdfw).
  logic dfltw_cb01h, mpfw_cb01h;
  assign dfltw_cb01h = mv_cb00h && mar_cb00h && mdfw_q_cb01h && cpo_cb00h && mown_cb00h &&
                       (rvo_cb00h || msnz_cb00h);
  assign mpfw_cb01h  = dfltw_cb01h || (mclr_q_cb01h && !mq0f_q_cb01h);
  // P9: the pending count, into the entry it belongs to (pl, cnt's own
  // lead, names it: M's entry last cycle), unless that entry is written:
  // pc (that entry's counter as last cycle left it) + the count.
  logic [NE-1:0] ple_cb01h;
  logic [CW-1:0] padd_cb01h;
  // (ple and pne are per-entry flops, each under its entry's gate: pl and
  // pnv at pli, one-hot, so no decode of pli fans out to the entries.)
  logic [NE-1:0] pld_q_cb01h, pnd_q_cb01h;
  assign ple_cb01h = pld_q_cb01h;
  assign padd_cb01h = cadd2(pc_q_cb01h, pnl_cb00h, pnh_cb00h);
  // M's kept needs (ndp, nd2p) land a cycle later, from flops (wnd*_q, at
  // pli: M's entry last cycle, while pnv), so the write's fanout to the
  // entries starts at a flop; X reads each entry with its pending value
  // in. Dropped if O2's op clears M's entry this cycle (its clear is
  // after M's write); the apply's later write wins over it.
  logic          pnv_q_cb01h, pnv_n_cb01h, aclm_cb01h, wn_en_cb01h;
  logic [PW-1:0] wndp_q_cb01h, wnd2p_q_cb01h;
  logic [NE-1:0] pne_cb01h;
  assign pne_cb01h = pnd_q_cb01h;
  logic [EW-1:0] mrel_cb01h;
  // P9: an init's first cycle tests counter + the pending count (if its
  // entry's) >= n, from flops (its entry from cnt's lead, mei), and keeps
  // the sum in mc for its second cycle.
  logic [CW-1:0] csel_cb01h, csum_cb01h;
  // meoh: M's entry one-hot (front's fxoh, flopped as M takes X's report;
  // held with it), the counter select's, so no decode of mei fans out to
  // the 64 entries (depth).
  logic [NE-1:0] meoh_q_cb01h;
  logic          pgt_cb01h;
  logic [PW-1:0] pnm_cb00h;
  logic          tst_cb01h;
  always_comb begin
    csel_cb01h = '0;
    for (int e = 0; e < NE; e++)
      csel_cb01h = csel_cb01h | (cnt_q_cb01h[CW*e +: CW] & {CW{meoh_q_cb01h[e]}});
    // (Each sum made with the count and without, and the pending gate,
    // from pipe's pv, picks last; csel, the late one, is in the second
    // carry-save layer only.)
    pgt_cb01h  = pv_cb00h && pl_q_cb01h && pli_q_cb01h == mei_q_cb01h && !M_NOPEND;
    pnm_cb00h  = PW'(pnl_cb00h) + PW'(pnh_cb00h);
    csum_cb01h = pgt_cb01h ? cadd(csel_cb01h, pnm_cb00h) : csel_cb01h;
    tst_cb01h  = pgt_cb01h ? ksadd4x(AW'(pnl_cb00h), AW'(pnh_cb00h), AW'(minn_q_cb01h), AW'(csel_cb01h))[AW]
                           : ksadd3(AW'(csel_cb01h), AW'(0), AW'(minn_q_cb01h))[AW];
  end
  assign mpf_cb01h = mcomp_cb01h;                               // the parity flips

  // M's check bits: an n = 0 init sets its id's; an exit sets each id
  // below the count with n = 0 that the slot holds a segment for, unless
  // the CTA has no live lane after it (S5a (c)). X flopped the slot's
  // contexts and the candidates.
  logic [NI-1:0] mset_cb01h, used_cb01h;
  logic          live_cb01h;
  always_comb begin
    for (int i = 0; i < NI; i++) begin
      used_cb01h[i] = 1'b0;
      for (int v = 0; v < NW; v++) used_cb01h[i] = used_cb01h[i] || (rv_cb00h[NI*v + i] && msmk_q_cb01h[v]);
    end
    live_cb01h = (|(lnz_cb00h & msmko_q_cb01h)) || !mnl_q_cb01h || M_EXITLIVE;
    for (int i = 0; i < NI; i++)
      mset_cb01h[i] = (mv_cb00h && mex_cb00h && live_cb01h && mpre_q_cb01h[i] && used_cb01h[i]) ||
                      (mnw0_cb01h && mioh_q_cb01h[i]);
  end

  // ---- C: the drain's apply (P3, P8) ----
  logic dap_cb01h, dac_cb01h;
  assign dap_cb01h = dtv_q_cb01h && !mcomp_cb01h && dtok_q_cb01h;   // the test applies: its bit clears
  assign dac_cb01h = dap_cb01h && dtc_cb00h;                         //   and completes

  // The check set after M and the apply.
  logic [NS*NI-1:0] chkm_cb01h;
  always_comb
    for (int s = 0; s < NS; s++)
      for (int i = 0; i < NI; i++)
        chkm_cb01h[NI*s + i] = (chk_q_cb01h[NI*s + i] || (msoh_q_cb01h[s] && mset_cb01h[i])) &&
                               !(dap_cb01h && dtso_q_cb01h[s] && dtio_q_cb01h[i]);

  // The test moves on when it applies or is dropped; the head moves to it
  // when it is free; a new head when the head moved or there was none:
  // the lowest (slot, id) of the check set as the cycle starts, the head's
  // and the test's bits left out (P12, SI-24: a bit M sets this cycle is
  // a candidate from next cycle, from the flops). The head and the test
  // are kept one-hot too (slot and id), so the bits a new head never takes
  // need no decode. A: per slot the lowest id, then the lowest slot with
  // any.
  logic          dtf_cb01h, dtld_cb01h, dtv_n_cb01h, dhnew_cb01h;
  logic [SW-1:0] dtsl_n_cb01h;
  logic [IW-1:0] dtid_n_cb01h;
  assign dtf_cb01h    = !dtv_q_cb01h || !mcomp_cb01h;
  assign dtld_cb01h   = dtf_cb01h && dhv_q_cb01h;
  assign dtv_n_cb01h  = dtld_cb01h || (dtv_q_cb01h && mcomp_cb01h);
  assign dtsl_n_cb01h = (dhsl_q_cb01h & {SW{dtld_cb01h}}) | (dtsl_q_cb01h & {SW{!dtld_cb01h}});
  assign dtid_n_cb01h = (dhid_q_cb01h & {IW{dtld_cb01h}}) | (dtid_q_cb01h & {IW{!dtld_cb01h}});
  assign dhnew_cb01h  = !dhv_q_cb01h || dtld_cb01h;

  // A prefix OR: bit k is the OR of x's bits below k (log depth).
  function automatic logic [NI-1:0] pfx16(input logic [NI-1:0] x);
    logic [NI-1:0] y;
    y = {x[NI-2:0], 1'b0};
    for (int s = 1; s < NI; s = s * 2) y = y | (y << s);
    return y;
  endfunction
  function automatic logic [NS-1:0] pfx8(input logic [NS-1:0] x);
    logic [NS-1:0] y;
    y = {x[NS-2:0], 1'b0};
    for (int s = 1; s < NS; s = s * 2) y = y | (y << s);
    return y;
  endfunction
  function automatic logic [IW-1:0] enc16(input logic [NI-1:0] x);
    logic [IW-1:0] y;
    y = '0;
    for (int i = 0; i < NI; i++) y = y | (IW'(i) & {IW{x[i]}});
    return y;
  endfunction
  function automatic logic [SW-1:0] enc8(input logic [NS-1:0] x);
    logic [SW-1:0] y;
    y = '0;
    for (int s = 0; s < NS; s++) y = y | (SW'(s) & {SW{x[s]}});
    return y;
  endfunction

  logic [NS*NI-1:0] ex_cb01h, base_cb01h, pfo_cb01h;
  logic [NS-1:0]    sa_cb01h, fs_cb01h;
  logic [NI-1:0]    ida_cb01h;
  logic             anya_cb01h;
  logic [IW-1:0]    idae_cb01h;
  logic [IW+1:0]    ftd_cb01h [NS];
  logic [SW-1:0]    fti_cb01h [NS];
  logic [NS-1:0]    ftv_cb01h;
  logic [SW-1:0]    fsl_cb01h;
  logic             za_cb01h, fso_cb01h;
  logic [NS-1:0]    zs_cb01h, os_cb00h;
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      for (int i = 0; i < NI; i++)
        ex_cb01h[NI*s + i] = (dhsox_q_cb01h[s] && dhiox_q_cb01h[i]) ||
                             (!M_HEADSELF && dtsox_q_cb01h[s] && dtiox_q_cb01h[i]);
    end
    base_cb01h = chk_q_cb01h & ~ex_cb01h;
    // A: per slot its lowest id, then the lowest slot with any.
    for (int s = 0; s < NS; s++) begin
      pfo_cb01h[NI*s +: NI] = base_cb01h[NI*s +: NI] & ~pfx16(base_cb01h[NI*s +: NI]);
      sa_cb01h[s]           = |base_cb01h[NI*s +: NI];
    end
    fs_cb01h   = sa_cb01h & ~pfx8(sa_cb01h);
    anya_cb01h = |sa_cb01h;
  end

  // ---- O2: the slot copy, its check bits and its count entries ----
  logic o2a_cb00h, o2f_cb00h;
  // (os_cb00h: O2's op 0 or 1 is the slot's.)
  assign o2a_cb00h = o2v_cb00h && o2op_cb00h[1];
  assign o2f_cb00h = o2v_cb00h && o2op_cb00h[0];
  always_comb
    for (int s = 0; s < NS; s++) os_cb00h[s] = (o2a_cb00h || o2f_cb00h) && o2sl_cb00h == SW'(s);
  logic [NE-1:0] aclr_cb00h;                   // the op 1's entries: base .. base + count - 1
  always_comb
    for (int e = 0; e < NE; e++)
      aclr_cb00h[e] = o2a_cb00h && (EW'(EW'(e) - o2bs_cb00h) < EW'(o2ct_cb00h)) &&
                      (EW'(EW'(e) - o2bs_cb00h) < EW'(NI));

  // (O2's op clears M's entry: the pending needs are dropped.)
  assign mrel_cb01h  = EW'(mei_q_cb01h - o2bs_cb00h);
  assign aclm_cb01h  = o2a_cb00h && (mrel_cb01h < EW'(o2ct_cb00h)) && (mrel_cb01h < EW'(NI));
  // (Only a count-rule entry's write or an init's: a default arrive's
  // needs are its entry's already, 63.)
  assign wn_en_cb01h = mel_q_cb01h && (!mdf_q_cb01h || msl_l_q_cb01h);
  assign pnv_n_cb01h = mew_cb01h && wn_en_cb01h && !aclm_cb01h;

  // ---- Next state ----
  // The entries: M, then the apply, then O2's clear.
  logic [NE*CW-1:0] n_n_cb01h, cnt_n_cb01h;
  logic [NE-1:0]    par_n_cb01h;
  logic [NE*PW-1:0] ndp_n_cb01h, nd2p_n_cb01h;
  logic [NE-1:0]    dty_n_cb01h;
  always_comb
    for (int e = 0; e < NE; e++) begin
      logic me, de;
      // M's entry from cnt's own lead flop (mei: the same as pipe's ment
      // whenever M writes an entry; the assertion's), so the entry decode
      // starts at a flop.
      me = mei_q_cb01h == EW'(e);
      de = dac_cb01h && dei_q_cb01h == EW'(e);
      n_n_cb01h[CW*e +: CW]   = ((me && mnw_cb01h) ? minn_q_cb01h : n_q_cb01h[CW*e +: CW]) &
                                {CW{!aclr_cb00h[e]}};
      // (0 for O2's clear, the apply's completion and M's default
      // completion; M's other write; the pending add, its select last.)
      cnt_n_cb01h[CW*e +: CW] = ((me && mewn_cb01h) ? mcn_cb01h :
                                 (pv_cb00h && ple_cb01h[e]) ? padd_cb01h :
                                 cnt_q_cb01h[CW*e +: CW]) &
                                {CW{!aclr_cb00h[e] && !de && !(me && dfltw_cb01h)}};
      par_n_cb01h[e]          = (par_q_cb01h[e] ^ ((me && mpfw_cb01h) || de)) && !aclr_cb00h[e];
      dty_n_cb01h[e]          = (dty_q_cb01h[e] || (mv_cb00h && me) || de) && !aclr_cb00h[e];
      // (The apply's, else last cycle's M's pending, else held.)
      ndp_n_cb01h[PW*e +: PW]  = (de ? sat6((CW+1)'(n_q_cb01h[CW*e +: CW]), n_q_cb01h[CW*e +: CW] != '0) :
                                  pne_cb01h[e] ? wndp_q_cb01h : ndp_q_cb01h[PW*e +: PW]) | {PW{aclr_cb00h[e]}};
      nd2p_n_cb01h[PW*e +: PW] = (de ? sat6({n_q_cb01h[CW*e +: CW], 1'b0}, n_q_cb01h[CW*e +: CW] != '0) :
                                  pne_cb01h[e] ? wnd2p_q_cb01h : nd2p_q_cb01h[PW*e +: PW]) | {PW{aclr_cb00h[e]}};
    end
  // n = 0, the check set, the slot copy: M and the apply, then O2.
  logic [NS*NI-1:0] z_n_cb01h, chk_n_cb01h;
  logic [NS-1:0]    sv_n_cb01h;
  logic [NS*NW-1:0] smk_n_cb01h;
  logic [NS*EW-1:0] sbs_n_cb01h;
  logic [NS*BCW-1:0] sct_n_cb01h;
  logic [NS-1:0]    chka_n_cb01h;
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      logic oa;
      oa = o2a_cb00h && o2sl_cb00h == SW'(s);
      for (int i = 0; i < NI; i++)
        z_n_cb01h[NI*s + i] = oa || ((mnw_cb01h && msoh_q_cb01h[s] && mioh_q_cb01h[i]) ?
                                     minn0_q_cb01h : z_q_cb01h[NI*s + i]);
      chk_n_cb01h[NI*s +: NI]   = chkm_cb01h[NI*s +: NI] & {NI{!os_cb00h[s]}};
      sv_n_cb01h[s]             = oa || (sv_q_cb01h[s] && !os_cb00h[s]);
      smk_n_cb01h[NW*s +: NW]   = (o2mk_cb00h & {NW{oa}}) | (smk_q_cb01h[NW*s +: NW] & {NW{!os_cb00h[s]}});
      sbs_n_cb01h[EW*s +: EW]   = (o2bs_cb00h & {EW{oa}}) | (sbs_q_cb01h[EW*s +: EW] & {EW{!os_cb00h[s]}});
      sct_n_cb01h[BCW*s +: BCW] = (o2ct_cb00h & {BCW{oa}}) | (sct_q_cb01h[BCW*s +: BCW] & {BCW{!os_cb00h[s]}});
    end
    for (int s = 0; s < NS; s++) chka_n_cb01h[s] = |chk_n_cb01h[NI*s +: NI];
  end
  // The drain's next head, test bit and head bit (each check bit after M,
  // the apply and O2; a new head's is set until O2's op clears its slot).
  logic          dhv_n_cb01h, dhn0_n_cb01h, dhck_n_cb01h, dtok_n_cb01h, dhaf_cb01h, dtaf_cb01h;
  logic          zh_cb01h;
  logic [SW-1:0] dhsl_n_cb01h;
  logic [IW-1:0] dhid_n_cb01h;
  logic [NS-1:0] dhso_n_cb01h, dtso_n_cb01h;
  logic [NI-1:0] dhio_n_cb01h, dtio_n_cb01h;
  // n = 0 at A's head and at the head: the flops' bit, unless M's init
  // writes it or O2's op 1 sets the slot's (z's next state, written apart
  // so O2 and M come last).
  logic zhq_cb01h;
  logic [NS-1:0] oas_cb00h, zsq_cb01h, zsm_cb01h;
  always_comb begin
    zhq_cb01h = 1'b0;
    for (int s = 0; s < NS; s++) begin
      // Per slot, its lowest base bit's n = 0, M's init and O2 applied;
      // then the slot select (fs) last.
      zsq_cb01h[s] = |(pfo_cb01h[NI*s +: NI] & z_q_cb01h[NI*s +: NI]);
      zsm_cb01h[s] = msoh_q_cb01h[s] && (|(pfo_cb01h[NI*s +: NI] & mioh_q_cb01h));
      oas_cb00h[s] = o2a_cb00h && o2sl_cb00h == SW'(s);
      zs_cb01h[s]  = oas_cb00h[s] || ((mnw_cb01h && zsm_cb01h[s]) ? minn0_q_cb01h : zsq_cb01h[s]);
      zhq_cb01h = zhq_cb01h || (dhso_q_cb01h[s] && (|(dhio_q_cb01h & z_q_cb01h[NI*s +: NI])));
    end
    zh_cb01h = (|(dhso_q_cb01h & oas_cb00h)) ||
               ((mnw_cb01h && (|(dhso_q_cb01h & msoh_q_cb01h)) && (|(dhio_q_cb01h & mioh_q_cb01h))) ?
                minn0_q_cb01h : zhq_cb01h);
  end
  always_comb begin
    // The first slot's lowest id, its encoding, its n = 0 and O2's op on it,
    // by a tree of 2:1 selects on each pair's low half (so a slot's lowest
    // and the slots' any meet only at the selects, not after a prefix).
    for (int s = 0; s < NS; s++) begin
      ftd_cb01h[s] = {os_cb00h[s] && sa_cb01h[s], zs_cb01h[s] && sa_cb01h[s],
                      enc16(pfo_cb01h[NI*s +: NI])};
      ftv_cb01h[s] = sa_cb01h[s];
      fti_cb01h[s] = SW'(s);
    end
    for (int w = 1; w < NS; w = w * 2)
      for (int k = 0; k < NS; k = k + 2 * w) begin
        if (!ftv_cb01h[k]) begin
          ftd_cb01h[k] = ftd_cb01h[k + w];
          fti_cb01h[k] = fti_cb01h[k + w];
        end
        ftv_cb01h[k] = ftv_cb01h[k] || ftv_cb01h[k + w];
      end
    // (The one-hot is the first slot's lowest, an AND-OR on fs beside the
    // tree: the tree's selects then drive the encoding alone, not 16 more
    // bits each (depth, SI/p13.md); 0 when A has none, as fs is then 0.)
    idae_cb01h = ftd_cb01h[0][IW-1:0];
    ida_cb01h  = '0;
    for (int s = 0; s < NS; s++) ida_cb01h = ida_cb01h | (pfo_cb01h[NI*s +: NI] & {NI{fs_cb01h[s]}});
    za_cb01h   = ftd_cb01h[0][IW];
    fso_cb01h  = ftd_cb01h[0][IW + 1];
    fsl_cb01h  = fti_cb01h[0] & {SW{anya_cb01h}};
  end
  assign dhaf_cb01h   = (dhck_q_cb01h || ((|(msoh_q_cb01h & dhso_q_cb01h)) && (|(mset_cb01h & dhio_q_cb01h)))) &&
                        !(|(os_cb00h & dhso_q_cb01h));
  assign dtaf_cb01h   = (dtok_q_cb01h || ((|(msoh_q_cb01h & dtso_q_cb01h)) && (|(mset_cb01h & dtio_q_cb01h)))) &&
                        !(|(os_cb00h & dtso_q_cb01h));
  assign dhv_n_cb01h  = dhnew_cb01h ? anya_cb01h : 1'b1;
  assign dhso_n_cb01h = (dhso_q_cb01h & {NS{!dhnew_cb01h}}) | (fs_cb01h & {NS{dhnew_cb01h}});
  assign dhio_n_cb01h = (dhio_q_cb01h & {NI{!dhnew_cb01h}}) | (ida_cb01h & {NI{dhnew_cb01h}});
  assign dhsl_n_cb01h = dhnew_cb01h ? fsl_cb01h : dhsl_q_cb01h;
  assign dhid_n_cb01h = dhnew_cb01h ? idae_cb01h : dhid_q_cb01h;
  assign dhn0_n_cb01h = dhnew_cb01h ? za_cb01h : zh_cb01h;
  assign dhck_n_cb01h = dhnew_cb01h ? !fso_cb01h : dhaf_cb01h;
  assign dtok_n_cb01h = dtld_cb01h ? dhaf_cb01h : dtaf_cb01h;
  assign dtso_n_cb01h = dtld_cb01h ? dhso_q_cb01h : dtso_q_cb01h & {NS{mcomp_cb01h}};
  assign dtio_n_cb01h = dtld_cb01h ? dhio_q_cb01h : dtio_q_cb01h & {NI{mcomp_cb01h}};

  // C1 takes the cycle's completion: M's, else the apply's.
  logic          c1v_n_cb01h, c1par_n_cb01h, c1fst_n_cb01h, c1fin_n_cb01h;
  logic [SW-1:0] c1sl_n_cb01h;
  logic [IW-1:0] c1id_n_cb01h;
  always_comb begin
    c1v_n_cb01h   = mcomp_cb01h || dac_cb01h;
    c1sl_n_cb01h  = mcomp_cb01h ? msl_cb00h : dtsl_q_cb01h;
    c1id_n_cb01h  = mcomp_cb01h ? mid_cb00h : dtid_q_cb01h;
    c1par_n_cb01h = mcomp_cb01h ? par_q_cb01h[ment_cb00h] ^ !mq0f_q_cb01h : !par_q_cb01h[dei_q_cb01h];
    c1fst_n_cb01h = !mcph_cb01h || mfst_q_cb01h || mpf_q_cb01h;
    c1fin_n_cb01h = !mcph_cb01h || !more_cb01h;
  end

  // ---- X: the report moving to M (or M held for its next phase) ----
  // Its entry (one-hot), read from the flops' per-entry values, or M's
  // write to the same entry this cycle (forwarded from M's own flops; the
  // apply never touches X's slot: D's check hold, P7).
  logic [NE-1:0] xoh_cb00h;
  logic [CW-1:0] xns_cb01h, xcs_cb01h;
  logic          xzs_cb01h, xphs_cb01h, xmos_cb01h;
  logic [PW-1:0] xrems_cb01h, xndp_cb01h, xnd2p_cb01h;
  always_comb begin
    xoh_cb00h = fxoh_cb00h;
    xns_cb01h = '0; xcs_cb01h = '0;
    xzs_cb01h = 1'b0; xndp_cb01h = '0; xnd2p_cb01h = '0;
    for (int e = 0; e < NE; e++) begin
      xns_cb01h   = xns_cb01h   | (n_q_cb01h[CW*e +: CW] & {CW{xoh_cb00h[e]}});
      xcs_cb01h   = xcs_cb01h   | (cnt_q_cb01h[CW*e +: CW] & {CW{xoh_cb00h[e]}});
      xzs_cb01h   = xzs_cb01h   || (ez_cb01h[e] && xoh_cb00h[e]);
      // (Each entry's with its pending value in, from flops; then X's select.)
      xnd2p_cb01h = xnd2p_cb01h | ((pne_cb01h[e] ? wnd2p_q_cb01h : nd2p_q_cb01h[PW*e +: PW]) & {PW{xoh_cb00h[e]}});
      xndp_cb01h  = xndp_cb01h  | ((pne_cb01h[e] ? wndp_q_cb01h : ndp_q_cb01h[PW*e +: PW]) & {PW{xoh_cb00h[e]}});
    end
  end
  // M's write as X sees it: a default arrive (counter only: X's n = 0), a
  // count arrive with no phase (counter += p), its final phase (counter =
  // the remainder), an init (n, and counter 0 if it completes).
  logic          fwd_cb01h, fz_cb01h, fph_cb01h, fmo_cb01h, fsc_cb01h, fgw_cb01h;
  logic [PW-1:0] fr_cb01h;    // the forward's remainder: the phase sum's low bits, whichever branch (p + a + b - n)
  logic [CW-1:0] fn_cb01h, fc_cb01h, fic_cb01h;
  always_comb begin
    logic [CW-1:0] k0, k1, k2;
    logic [CW:0]   k02, k12, k22;
    logic          g0, g2, fg;
    logic [AW-1:0] fa, fb, fd1, fd2;
    logic          fc0, fc1, fc3, fc4;
    logic [AW:0]   fs1, fs2;
    logic [PW-1:0] s0, s1, s2, s3, s02, s12, s22, s32;
    fwd_cb01h = mv_cb00h && ment_cb00h == fxent_cb00h && !M_NOFWD &&
                (mda_cb01h || mcn0_cb01h || mfin_cb01h || mnw_cb01h);
    fic_cb01h = mci_cb01h & {CW{!mclr_q_cb01h}};   // an init's counter after it
    fz_cb01h  = mda_cb01h || (mnw_cb01h && minn0_q_cb01h);
    fn_cb01h  = mn_q_cb01h;   // (an init's n, as mn holds it)
    fc_cb01h  = (mcd_cb01h & {CW{mda_cb01h}}) | ((mc_q_cb01h + CW'(mp_q_cb01h)) & {CW{mcn0_cb01h}}) |
                (CW'(rema_cb01h) & {CW{mfin_cb01h}}) |
                (fic_cb01h & {CW{!mda_cb01h && !mcn0_cb01h && !mfin_cb01h}});
    // Per kind, from M's flops: need and need2 after the write, and
    // whether counter < n (g); then the kind's AND-OR (the kinds are
    // M's inputs: last).
    // (M's need, n - counter, from its n and counter flops.)
    k0  = CW'(ksub3(AW'(mn_q_cb01h), AW'(mc_q_cb01h), AW'(mp_q_cb01h)));
    k02 = (CW+1)'(ksub3(AW'({mn_q_cb01h, 1'b0}), AW'(mc_q_cb01h), AW'(mp_q_cb01h)));
    g0  = !ksadd3(AW'(mc_q_cb01h), AW'(mp_q_cb01h), AW'(mn_q_cb01h))[AW];
    k1  = CW'(ksadd(AW'(mn_q_cb01h), ~AW'(rema_cb01h), 1'b1));
    k12 = (CW+1)'(ksadd(AW'({mn_q_cb01h, 1'b0}), ~AW'(rema_cb01h), 1'b1));
    // (An init's counter after it, fic: 0 if it completes, mclr, which
    // selects last.)
    k2  = mclr_q_cb01h ? minn_q_cb01h : CW'(ksadd(AW'(minn_q_cb01h), ~AW'(mci_cb01h), 1'b1));
    k22 = mclr_q_cb01h ? {minn_q_cb01h, 1'b0} : (CW+1)'(ksadd(AW'({minn_q_cb01h, 1'b0}), ~AW'(mci_cb01h), 1'b1));
    g2  = !minn0_q_cb01h;   // (gi2, as fg's)
    s0  = sat6((CW+1)'(k0), g0);  s02 = sat6(k02, g0);
    s1  = sat6((CW+1)'(k1), 1'b1); s12 = sat6(k12, 1'b1);
    s2  = mclr_q_cb01h ? sat6((CW+1)'(minw_q_cb01h), !minn0_q_cb01h) :
                         sat6((CW+1)'(CW'(ksadd(AW'(minw_q_cb01h), ~AW'(mci_cb01h), 1'b1))), !minn0_q_cb01h);
    s22 = mclr_q_cb01h ? sat6({minw_q_cb01h, 1'b0}, !minn0_q_cb01h) :
                         sat6((CW+1)'(ksadd(AW'({minw_q_cb01h, 1'b0}), ~AW'(mci_cb01h), 1'b1)), !minn0_q_cb01h);
    s3  = sat6((CW+1)'(mn_q_cb01h), mn_q_cb01h != '0); s32 = sat6({mn_q_cb01h, 1'b0}, mn_q_cb01h != '0);
    // A phase: 0 < need <= p, as counter < n and counter + p >= n; another:
    // counter + p >= 2n (one carry chain each).
    // (One sum each, fxp entering last: cnt's own flops pick the branch's
    // operands (an init, a count-rule arrive's final phase, else its
    // count), and the guard, fg, which reads M's kind and never fxp, ANDs
    // in at the end. Where no guard holds, the remainder is unread.)
    // The cases, one-hot from the copies: a count-rule arrive's count
    // (fc0), its phase (fc1), an n = 0 init (fc3), an init's second cycle
    // (fc4); an init that completes (minz, mclr) adds nothing.
    fc0 = minzn_f_cb01h && mphn_f_cb01h;
    fc1 = minzn_f_cb01h && !mphn_f_cb01h;
    fc3 = !minzn_f_cb01h && !mclr_f_cb01h && !mnz_f_cb01h;
    fc4 = !minzn_f_cb01h && !mclr_f_cb01h && mnz_f_cb01h;
    fa  = (AW'(mc_q_cb01h) & {AW{fc0 || fc3}}) | (AW'(rema_cb01h) & {AW{fc1}}) | (AW'(pc_q_cb01h) & {AW{fc4}});
    fb  = AW'(mp_q_cb01h) & {AW{fc0}};
    fd1 = AW'(mn_q_cb01h);   // n, an init's included
    fd2 = AW'({mn_q_cb01h, 1'b0});
    // An init leaves a need iff n != 0 (gi2): an n = 0 init never clears,
    // and counter >= 0; an n != 0 init's second cycle clears iff its first
    // found counter >= n (tst), so uncleared, its counter (pc) is below n.
    fg = (mcn0_cb01h && g0) || mfin_cb01h || (mnw_cb01h && mnz_f_cb01h);
    fs1 = ksadd4x(fa, fb, fd1, AW'(fxp_cb00h));
    fs2 = ksadd4x(fa, fb, fd2, AW'(fxp_cb00h));
    fph_cb01h = fg && fs1[AW];
    fsc_cb01h = fs1[AW];
    fgw_cb01h = fg;
    fr_cb01h  = fs1[PW-1:0];
    fmo_cb01h = fg && fs2[AW];
    // M's write's need and need2 as kept (63 for a default arrive's, n = 0;
    // n after a phase that leaves more, counter 0).
    wndp_cb01h  = (s0 & {PW{mcn0_cb01h}}) | (s1 & {PW{mfin_cb01h}}) | (s2 & {PW{mnw_cb01h}}) |
                  (s3 & {PW{mcph_cb01h && more_cb01h}}) |
                  {PW{!mcn0_cb01h && !mfin_cb01h && !mnw_cb01h && !(mcph_cb01h && more_cb01h)}};
    wnd2p_cb01h = (s02 & {PW{mcn0_cb01h}}) | (s12 & {PW{mfin_cb01h}}) | (s22 & {PW{mnw_cb01h}}) |
                  (s32 & {PW{mcph_cb01h && more_cb01h}}) |
                  {PW{!mcn0_cb01h && !mfin_cb01h && !mnw_cb01h && !(mcph_cb01h && more_cb01h)}};
  end
  // X's first remainder, p - need (6 bits: kept only when a phase), from
  // M's forward (p less what M leaves needed) or the entry.
  logic [PW-1:0] xrem_cb01h;
  // The entry's compares, after the select (the entry comes one-hot):
  // p - need, a phase (need <= p), another (need2 <= p). (An init's test
  // is M's, P9.)
  assign xrems_cb01h = PW'(ksadd(AW'(fxp_cb00h), ~AW'(xndp_cb01h), 1'b1));
  assign xphs_cb01h  = kge(AW'(fxp_cb00h), AW'(xndp_cb01h));
  assign xmos_cb01h  = kge(AW'(fxp_cb00h), AW'(xnd2p_cb01h));
  assign xrem_cb01h = fwd_cb01h ? fr_cb01h : xrems_cb01h;
  // X's report, its entry forwarded.
  logic [CW-1:0] xn_cb01h, xc_cb01h;
  logic          xz_cb01h, xph_cb01h, xmo_cb01h;
  assign xn_cb01h   = (fn_cb01h & {CW{fwd_cb01h}}) | (xns_cb01h & {CW{!fwd_cb01h}});
  assign xc_cb01h   = (fc_cb01h & {CW{fwd_cb01h}}) | (xcs_cb01h & {CW{!fwd_cb01h}});
  assign xz_cb01h   = fwd_cb01h ? fz_cb01h : xzs_cb01h;
  assign xph_cb01h  = fwd_cb01h ? fph_cb01h : xphs_cb01h;
  assign xmo_cb01h  = fwd_cb01h ? fmo_cb01h : xmos_cb01h;
  // The kind, an exit's lanes leaving its context no live lane (M's exit
  // of the same context this cycle forwarded), an init that applies
  // (xinz, with M's copy minz: every init, whatever its masks; SI-12).
  logic [LM-1:0] xln_cb00h, xlive_cb00h;
  logic          xar_cb00h, xex_cb00h, xin_cb00h, xnl_cb00h, xinz_cb00h;
  always_comb begin
    xar_cb00h = fxv_cb00h && fxkd_cb00h == K_ARRIVE;
    xex_cb00h = fxv_cb00h && fxkd_cb00h == K_EXIT;
    xin_cb00h = fxv_cb00h && fxkd_cb00h == K_INIT;
    xln_cb00h = fxis_cb00h & fxgu_cb00h;
    xlive_cb00h = '0;
    for (int v = 0; v < NW; v++)
      xlive_cb00h = xlive_cb00h | (live_cb00h[LM*v +: LM] & {LM{fxw_cb00h == WW'(v)}});
    xlive_cb00h = xlive_cb00h & ~(mln_cb00h & {LM{mv_cb00h && mex_cb00h && mw_cb00h == fxw_cb00h}});
    xnl_cb00h  = !(|(xlive_cb00h & ~xln_cb00h));
    xinz_cb00h = xin_cb00h;   // an init that applies: every init (its masks are don't-care)
  end
  // An exit's slot (the slot copy after this cycle's op) and candidates.
  logic [NW-1:0] xsmk_cb01h;
  logic [NI-1:0] xpre_cb01h;
  logic [NW-1:0] xwoh_cb00h;
  logic [NS-1:0] xsoh_cb00h;
  logic [NW-1:0] xsmq_cb01h;
  logic [NI-1:0] xioh_cb00h;
  always_comb begin
    // (X's slot's contexts: smk's row selected first, then O2's write to
    // it, so smk_q's own path stays short (NGD-7: it drives smk_o).)
    xsmq_cb01h = '0;
    xpre_cb01h = '0;
    for (int s = 0; s < NS; s++)
      xsmq_cb01h = xsmq_cb01h | (smk_q_cb01h[NW*s +: NW] & {NW{fxsl_cb00h == SW'(s)}});
    xsmk_cb01h = (xsmq_cb01h & {NW{!os_cb00h[fxsl_cb00h]}}) |
                 (o2mk_cb00h & {NW{o2a_cb00h && o2sl_cb00h == fxsl_cb00h}});
    for (int s = 0; s < NS; s++) begin
      for (int i = 0; i < NI; i++)
        xpre_cb01h[i] = xpre_cb01h[i] || (fxsl_cb00h == SW'(s) && BCW'(i) < sct_n_cb01h[BCW*s +: BCW] &&
                                          z_n_cb01h[NI*s + i]);
    end
    for (int v = 0; v < NW; v++) xwoh_cb00h[v] = fxw_cb00h == WW'(v);
    for (int s = 0; s < NS; s++) begin
      xsoh_cb00h[s] = fxsl_cb00h == SW'(s);
    end
    for (int i = 0; i < NI; i++) xioh_cb00h[i] = fxid_cb00h == IW'(i);
  end
  // M's next cycle: held for its next phase (xhold), or X's report.
  logic          hold_cb01h, nv_cb01h, nkill_cb01h, nmore_cb01h, nnxf_cb01h, xtwo_cb01h, xmore_cb01h;
  logic [WW-1:0] nw_cb01h;
  // Each written as AND-OR with the entry's late compare last: the held
  // report's term (gh), X's (gx), and X's compare from the entry (!fwd)
  // or from M's forward.
  // xmcw (P10): X holds behind M's count-rule arrive phase to its warp's
  // row, and M takes nothing next cycle. gi (P9): M holds an init's first
  // cycle, and keeps it for its second (gh is a held arrive's phase).
  logic gh_cb01h, gi_cb01h, gx_cb01h, gxa_cb01h, gxi_cb01h, xmcw_cb01h;
  always_comb begin
    hold_cb01h  = xhold_q_cb01h;              // M holds this cycle's report (the kill applied)
    xmcw_cb01h  = mcwa_q_cb01h && mw_cb00h == fxw_cb00h;
    nv_cb01h    = hold_cb01h ? mv_cb00h : fxv_cb00h && !xmcw_cb01h;
    nw_cb01h    = hold_cb01h ? mw_cb00h : fxw_cb00h;
    nkill_cb01h = kin_cb00h && kinm_cb00h[nw_cb01h];
    gh_cb01h    = hold_cb01h && !mi1_q_cb01h && mv_cb00h && !(kin_cb00h && kinm_cb00h[mw_cb00h]);
    gi_cb01h    = mi1_q_cb01h && mv_cb00h && !(kin_cb00h && kinm_cb00h[mw_cb00h]);
    gx_cb01h    = !hold_cb01h && fxv_cb00h && !xmcw_cb01h && !(kin_cb00h && kinm_cb00h[fxw_cb00h]);
    gxa_cb01h   = gx_cb01h && xar_cb00h;
    gxi_cb01h   = gx_cb01h && xin_cb00h && xinz_cb00h && fxax_cb00h != '0;
    xtwo_cb01h  = xar_cb00h && xph_cb01h && xmo_cb01h;   // X's arrive takes two phases or more (mo: a phase too)
  end
  // X's compares: the entry's (!fwd) or M's forward; the kind, X's kill
  // and hold last.
  always_comb begin
    // P13: X's arrive of two phases or more (xmore) holds M for M1 and M2.
    xmore_cb01h = gx_cb01h && xar_cb00h && ((!fwd_cb01h && xmos_cb01h) || (fwd_cb01h && fmo_cb01h));
    nmore_cb01h = (gh_cb01h && m1_q_cb01h) || xmore_cb01h ||
                  gxi_cb01h;   // P9: M keeps an init for its second cycle
    // The final phase next: held, exact; from X, any second phase (row's
    // lead, kept wide by a cycle when there are three or more).
    nnxf_cb01h  = (gh_cb01h && m1_q_cb01h) || xmore_cb01h;
  end
  logic mdf_n_cb01h, mclr_n_cb01h, mph_n_cb01h;
  assign mdf_n_cb01h  = hold_cb01h ? mdf_q_cb01h : xz_cb01h;
  // (P13: a phase from X only when it is the one; a held arrive's at M3.)
  assign mclr_n_cb01h = (gh_cb01h && m2_q_cb01h) || (gi_cb01h && tst_cb01h) ||
                        (gx_cb01h && xar_cb00h && ((!fwd_cb01h && xphs_cb01h && !xmos_cb01h) ||
                                                   (fwd_cb01h && fph_cb01h && !fmo_cb01h)));
  // mfl: mclr && !mq0f, term by term, so q0 sits only on the hold's term
  // (gh excludes gi and gx) and mfl is no deeper than mclr.
  logic mfl_n_cb01h;
  assign mfl_n_cb01h  = (gh_cb01h && m2_q_cb01h && (!q0_cb01h || M_P13PAR)) || (gi_cb01h && tst_cb01h) ||
                        (gx_cb01h && xar_cb00h && ((!fwd_cb01h && xphs_cb01h && !xmos_cb01h) ||
                                                   (fwd_cb01h && fph_cb01h && !fmo_cb01h)));
  assign mph_n_cb01h  = hold_cb01h || (!fwd_cb01h && xphs_cb01h) || (fwd_cb01h && fph_cb01h);
  // mcwa: M's next is a count-rule arrive phase (a held report is one).
  logic mcwa_n_cb01h;
  // (mclr_n's terms with mi1's dropped, which mcwa never is; the
  // forward's carry, the latest, ANDs in last: depth.)
  assign mcwa_n_cb01h = (gh_cb01h && m2_q_cb01h) ||
                        (gxa_cb01h && !mi1_q_cb01h && !fwd_cb01h && xphs_cb01h && !xmos_cb01h) ||
                        ((gxa_cb01h && !mi1_q_cb01h && fwd_cb01h && fgw_cb01h && !fmo_cb01h) && fsc_cb01h);
  logic mclr_r_cb01h;   // the same, as the rule reads (the assertion's)
  assign mclr_r_cb01h = nv_cb01h && !nkill_cb01h &&
                        ((hold_cb01h && !mi1_q_cb01h && m2_q_cb01h) || (mi1_q_cb01h && tst_cb01h) ||
                         (!hold_cb01h && xar_cb00h && xph_cb01h && !xmo_cb01h));

  // ---- The leads: what may be written next cycle ----
  logic          mel_n_cb01h, all_n_cb00h, alw_n_cb00h, cl_n_cb01h, dra_n_cb01h;
  logic [EW-1:0] mei_n_cb01h, alhi_n_cb00h;
  logic          msl_l_n_cb01h, osl_l_n_cb00h;
  logic [SW-1:0] msli_n_cb00h;
  always_comb begin
    // M's entry and slot next cycle (an arrive, an init or an exit).
    mel_n_cb01h  = hold_cb01h ? mv_cb00h && !M_LEADHOLD : (xar_cb00h || (xin_cb00h && xinz_cb00h));
    mei_n_cb01h  = hold_cb01h ? ment_cb00h : fxent_cb00h;
    // (An init's first cycle: its second writes n.)
    // (An init with n != 0 writes the slot in its second cycle only.)
    msl_l_n_cb01h = hold_cb01h ? mi1_q_cb01h : ((xin_cb00h && xinz_cb00h && fxax_cb00h == '0) || xex_cb00h);
    msli_n_cb00h = mi1_q_cb01h ? msli_q_cb01h : fxsl_cb00h;
    // O1's op 1: its count entries (base .. base + count - 1, at most 16),
    // and its slot; op 0 too.
    all_n_cb00h  = o1k_cb00h[1] && o1ct_cb00h != '0 && !hold_cb01h;
    alhi_n_cb00h = o1bs_cb00h + EW'(((o1ct_cb00h > BCW'(NI)) ? BCW'(NI) : o1ct_cb00h) - BCW'(1));
    alw_n_cb00h  = alhi_n_cb00h < o1bs_cb00h;
    osl_l_n_cb00h = (|o1k_cb00h) && !hold_cb01h;
    // C1 and C2: M or the test may complete next cycle.
    cl_n_cb01h   = (mel_n_cb01h && mdf_n_cb01h) || dtv_n_cb01h;
    // The drain may move next cycle: a check bit, a head or a test, or an
    // exit or init moving to M.
    dra_n_cb01h  = (|chka_n_cb01h) || dhv_n_cb01h || dtv_n_cb01h || msl_l_n_cb01h;
  end

  // The test's entry next cycle: the head's or its own (each from flops).
  logic [EW-1:0] dhe_cb01h, dte_cb01h, dhb_cb01h, dtb_cb01h;
  always_comb begin
    dhb_cb01h = '0;
    dtb_cb01h = '0;
    for (int s = 0; s < NS; s++) begin
      dhb_cb01h = dhb_cb01h | (sbs_q_cb01h[EW*s +: EW] & {EW{dhso_q_cb01h[s]}});
      dtb_cb01h = dtb_cb01h | (sbs_q_cb01h[EW*s +: EW] & {EW{dtso_q_cb01h[s]}});
    end
    dhe_cb01h = dhb_cb01h + EW'(dhid_q_cb01h);
    dte_cb01h = dtb_cb01h + EW'(dtid_q_cb01h);
  end

  // ---- The registers ----
  // Ungated: the leads, M's flags and their copies.
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      xld_q_cb01h   <= 1'b0;
      xlc_q_cb01h   <= 1'b0;
      cl_q_cb01h    <= 1'b0;
      dra_q_cb01h   <= 1'b0;
      all_q_cb01h   <= 1'b0;
      alw_q_cb01h   <= 1'b0;
      allo_q_cb01h  <= '0;
      alhi_q_cb01h  <= '0;
      osl_l_q_cb01h <= 1'b0;
      osli_q_cb01h  <= '0;
      pl_q_cb01h    <= 1'b0;
      pli_q_cb01h   <= '0;
      pnv_q_cb01h   <= 1'b0;
    end else begin
      // fx is valid next cycle only if fr moves to it, or it holds now
      // (behind M's next phase, or P10's row write).
      xld_q_cb01h   <= frv_cb00h || (fxv_cb00h && (xhold_q_cb01h || xmcw_cb01h));
      // ... and it is a report cnt counts (fx's own kind if it holds, else fr's).
      xlc_q_cb01h   <= (fxv_cb00h && (xhold_q_cb01h || xmcw_cb01h)) ? (xar_cb00h || xin_cb00h || xex_cb00h) :
                                                                       (frv_cb00h && frc_cb00h);
      cl_q_cb01h    <= cl_n_cb01h;
      dra_q_cb01h   <= dra_n_cb01h;
      all_q_cb01h   <= all_n_cb00h;
      alw_q_cb01h   <= alw_n_cb00h;
      allo_q_cb01h  <= o1bs_cb00h;
      alhi_q_cb01h  <= alhi_n_cb00h;
      osl_l_q_cb01h <= osl_l_n_cb00h;
      osli_q_cb01h  <= o1sl_cb00h;
      // P9: pipe's pending count next cycle is of M's entry, if M holds a
      // default-rule arrive (a lead: wide by an init into a default entry).
      pl_q_cb01h    <= mel_q_cb01h && mdf_q_cb01h;
      pli_q_cb01h   <= mei_q_cb01h;
      pnv_q_cb01h   <= pnv_n_cb01h;
    end
  end

  // P9: M's entry's counter after this cycle (its pending add in), on the
  // pending count's lead (M holds a default-rule arrive or init).
  logic pc_en_cb01h;
  assign pc_en_cb01h = mel_q_cb01h && (mdf_q_cb01h || mi1_q_cb01h);
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) pc_q_cb01h <= '0;
    else if (pc_en_cb01h) pc_q_cb01h <= csum_cb01h;
  end

  // M's flags and leads: they change only when X may load or M holds, and
  // clear after (each from fx, which is valid only under xld_q or xhold_q).
  logic mf_en_cb01h;
  assign mf_en_cb01h = xld_q_cb01h || xhold_q_cb01h || mclr_q_cb01h || mnxf_q_cb01h ||
                       mel_q_cb01h || msl_l_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      mel_q_cb01h   <= 1'b0;
      mei_q_cb01h   <= '0;
      msl_l_q_cb01h <= 1'b0;
      msli_q_cb01h  <= '0;
      mdf_q_cb01h   <= 1'b0;
      mdfw_q_cb01h  <= 1'b0;
      mclr_q_cb01h  <= 1'b0;
      mclr_f_cb01h  <= 1'b0;
      mnxf_q_cb01h  <= 1'b0;
      xhold_q_cb01h <= 1'b0;
      mcwa_q_cb01h  <= 1'b0;
      mi1_q_cb01h   <= 1'b0;
      mi1_k_cb01h   <= 1'b0;
      mdf_k_cb01h   <= 1'b0;
      mclr_k_cb01h  <= 1'b0;
      mfl_k_cb01h   <= 1'b0;
      xhold_k_cb01h <= 1'b0;
      xhold_s_cb01h <= 1'b0;
      xhold_r_cb01h <= 1'b0;
      mcwa_k_cb01h  <= 1'b0;
      mcwa_p_cb01h  <= 1'b0;
      m1_q_cb01h    <= 1'b0;
      m2_q_cb01h    <= 1'b0;
      mpf_q_cb01h   <= 1'b0;
      mq0f_q_cb01h  <= 1'b0;
    end else if (mf_en_cb01h) begin
      mel_q_cb01h   <= mel_n_cb01h;
      mei_q_cb01h   <= mei_n_cb01h;
      msl_l_q_cb01h <= msl_l_n_cb01h;
      msli_q_cb01h  <= msli_n_cb00h;
      mdf_q_cb01h   <= mdf_n_cb01h;
      mdfw_q_cb01h  <= mdf_n_cb01h;
      mclr_q_cb01h  <= mclr_n_cb01h;
      mclr_f_cb01h  <= mclr_n_cb01h;
      mnxf_q_cb01h  <= nnxf_cb01h;
      xhold_q_cb01h <= nmore_cb01h;
      mcwa_q_cb01h  <= mcwa_n_cb01h;
      mi1_q_cb01h   <= gxi_cb01h;
      mi1_k_cb01h   <= gxi_cb01h;
      mdf_k_cb01h   <= mdf_n_cb01h;
      mclr_k_cb01h  <= mclr_n_cb01h;
      mfl_k_cb01h   <= mfl_n_cb01h;
      xhold_k_cb01h <= nmore_cb01h;
      xhold_s_cb01h <= nmore_cb01h;
      xhold_r_cb01h <= nmore_cb01h;
      mcwa_k_cb01h  <= mcwa_n_cb01h;
      mcwa_p_cb01h  <= mcwa_n_cb01h;
      m1_q_cb01h    <= xmore_cb01h;
      m2_q_cb01h    <= gh_cb01h && m1_q_cb01h;
      mpf_q_cb01h   <= gh_cb01h && m2_q_cb01h;
      mq0f_q_cb01h  <= gh_cb01h && m2_q_cb01h && q0_cb01h && !M_P13PAR;
    end
  end
  // M's kept needs, read only the cycle after pnv (pne), which wn_en
  // qualifies: under M's control gate (mf_en covers wn_en), whose group
  // changes often enough; under wn_en alone they changed on 30% (CG-3).
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      wndp_q_cb01h  <= '1;
      wnd2p_q_cb01h <= '1;
    end else if (mf_en_cb01h) begin
      wndp_q_cb01h  <= wndp_cb01h;
      wnd2p_q_cb01h <= wnd2p_cb01h;
    end
  end

  // The drain, on its lead (a check bit, a head, a test, or M's set).
  logic drn_en_cb01h;
  assign drn_en_cb01h = dra_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      dhv_q_cb01h   <= 1'b0;
      dhsl_q_cb01h  <= '0;
      dhid_q_cb01h  <= '0;
      dhn0_q_cb01h  <= 1'b0;
      dhck_q_cb01h  <= 1'b0;
      dtv_q_cb01h   <= 1'b0;
      dtsl_q_cb01h  <= '0;
      dtid_q_cb01h  <= '0;
      dtok_q_cb01h  <= 1'b0;
      dhso_q_cb01h  <= '0;
      dhio_q_cb01h  <= '0;
      dtso_q_cb01h  <= '0;
      dtio_q_cb01h  <= '0;
      dhsox_q_cb01h <= '0;
      dhiox_q_cb01h <= '0;
      dtsox_q_cb01h <= '0;
      dtiox_q_cb01h <= '0;
      dhv_k_cb01h   <= 1'b0;
      dhsl_k_cb01h  <= '0;
      dhid_k_cb01h  <= '0;
      dtok_k_cb01h  <= 1'b0;
      dei_q_cb01h   <= '0;
    end else if (drn_en_cb01h) begin
      dhv_q_cb01h   <= dhv_n_cb01h;
      dhsl_q_cb01h  <= dhsl_n_cb01h;
      dhid_q_cb01h  <= dhid_n_cb01h;
      dhn0_q_cb01h  <= dhn0_n_cb01h;
      dhck_q_cb01h  <= dhck_n_cb01h;
      dtv_q_cb01h   <= dtv_n_cb01h;
      dtsl_q_cb01h  <= dtsl_n_cb01h;
      dtid_q_cb01h  <= dtid_n_cb01h;
      dtok_q_cb01h  <= dtok_n_cb01h;
      dhso_q_cb01h  <= dhso_n_cb01h;
      dhio_q_cb01h  <= dhio_n_cb01h;
      dtso_q_cb01h  <= dtso_n_cb01h;
      dtio_q_cb01h  <= dtio_n_cb01h;
      dhsox_q_cb01h <= dhso_n_cb01h;
      dhiox_q_cb01h <= dhio_n_cb01h;
      dtsox_q_cb01h <= dtso_n_cb01h;
      dtiox_q_cb01h <= dtio_n_cb01h;
      dhv_k_cb01h   <= dhv_n_cb01h;
      dhsl_k_cb01h  <= dhsl_n_cb01h;
      dhid_k_cb01h  <= dhid_n_cb01h;
      dtok_k_cb01h  <= dtok_n_cb01h;
      // The test's entry next cycle (read only while the test is valid).
      dei_q_cb01h   <= dtld_cb01h ? dhe_cb01h : dte_cb01h;
    end
  end

  // The X-to-M state, on X's lead (front may have loaded or held fx).
  logic xm_en_cb01h;
  assign xm_en_cb01h = xld_q_cb01h || xhold_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      mrem_q_cb01h  <= '0;
      mrem_k_cb01h  <= '0;
      mremd_q_cb01h <= '0;
      pr_q_cb01h    <= '0;
      mph_q_cb01h   <= 1'b0;
      mphn_f_cb01h  <= 1'b1;
      mfst_q_cb01h  <= 1'b0;
    end else if (xm_en_cb01h) begin
      mrem_q_cb01h  <= hold_cb01h ? (m2_q_cb01h ? rdv_cb01h : mrem_q_cb01h) : xrem_cb01h;
      mrem_k_cb01h  <= hold_cb01h ? (m2_q_cb01h ? rdv_cb01h : mrem_q_cb01h) : xrem_cb01h;
      mremd_q_cb01h <= hold_cb01h ? (m2_q_cb01h ? rdv_cb01h : mremd_q_cb01h) : xrem_cb01h;
      pr_q_cb01h    <= pr_n_cb01h;
      mph_q_cb01h   <= mph_n_cb01h;
      mphn_f_cb01h  <= !mph_n_cb01h;
      mfst_q_cb01h  <= !hold_cb01h;
    end
  end
  // M's counting state (P9 split: only a report cnt counts loads it; a
  // wait, nanowait, mwait or arm leaves it, and no output reads it then).
  logic xmc_en_cb01h;
  assign xmc_en_cb01h = xlc_q_cb01h || xhold_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      mp_q_cb01h    <= '0;
      mn_q_cb01h    <= '0;
      mnd_q_cb01h   <= '0;
      mc_q_cb01h    <= '0;
      meoh_q_cb01h  <= '0;
      mnl_q_cb01h   <= 1'b0;
      minz_q_cb01h  <= 1'b0;
      minzn_f_cb01h <= 1'b1;
      mnz_f_cb01h   <= 1'b1;
      minn_q_cb01h  <= '0;
      minw_q_cb01h  <= '0;
      minn0_q_cb01h <= 1'b0;
      msmk_q_cb01h  <= '0;
      msmko_q_cb01h <= '0;
      mpre_q_cb01h  <= '0;
      msoh_q_cb01h  <= '0;
      mioh_q_cb01h  <= '0;
    end else if (xmc_en_cb01h) begin
      mp_q_cb01h    <= hold_cb01h ? mp_q_cb01h : fxp_cb00h;
      // (An init's n, so the forward's need is mn whatever M holds.)
      mn_q_cb01h    <= hold_cb01h ? mn_q_cb01h : xinz_cb00h ? fxax_cb00h : xn_cb01h;
      mnd_q_cb01h   <= hold_cb01h ? mnd_q_cb01h : xinz_cb00h ? fxax_cb00h[PW-1:0] : xn_cb01h[PW-1:0];
      mc_q_cb01h    <= hold_cb01h ? mc_q_cb01h : xc_cb01h;
      meoh_q_cb01h  <= hold_cb01h ? meoh_q_cb01h : fxoh_cb00h;
      mnl_q_cb01h   <= hold_cb01h ? mnl_q_cb01h : xnl_cb00h;
      minz_q_cb01h  <= hold_cb01h ? minz_q_cb01h : xinz_cb00h;
      minzn_f_cb01h <= hold_cb01h ? minzn_f_cb01h : !xinz_cb00h;
      mnz_f_cb01h   <= hold_cb01h ? mnz_f_cb01h : fxax_cb00h != '0;
      minn_q_cb01h  <= hold_cb01h ? minn_q_cb01h : fxax_cb00h;
      minw_q_cb01h  <= hold_cb01h ? minw_q_cb01h : fxax_cb00h;
      minn0_q_cb01h <= hold_cb01h ? minn0_q_cb01h : fxax_cb00h == '0;
      msmk_q_cb01h  <= hold_cb01h ? msmk_q_cb01h : xsmk_cb01h;
      msmko_q_cb01h <= hold_cb01h ? msmko_q_cb01h : xsmk_cb01h & ~xwoh_cb00h;
      mpre_q_cb01h  <= hold_cb01h ? mpre_q_cb01h : xpre_cb01h;
      msoh_q_cb01h  <= hold_cb01h ? msoh_q_cb01h : xsoh_cb00h;
      mioh_q_cb01h  <= hold_cb01h ? mioh_q_cb01h : xioh_cb00h;
    end
  end

  // The entries, each on its lead: M's entry, the test's, O1's op 1 range.
  logic [NE-1:0] een_cb01h;
  logic [NS-1:0] sken_cb01h, soen_cb01h;
  for (genvar e = 0; e < NE; e++) begin : g_e
    logic en_en_cb01h, inr_cb01h;
    assign inr_cb01h   = alw_q_cb01h ? (EW'(e) >= allo_q_cb01h || EW'(e) <= alhi_q_cb01h)
                                     : (EW'(e) >= allo_q_cb01h && EW'(e) <= alhi_q_cb01h);
    assign en_en_cb01h = (mel_q_cb01h && mei_q_cb01h == EW'(e)) || ple_cb01h[e] || pne_cb01h[e] ||
                         (dtv_q_cb01h && dei_q_cb01h == EW'(e)) ||
                         (all_q_cb01h && inr_cb01h && dty_q_cb01h[e]);
    assign een_cb01h[e] = en_en_cb01h;
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h) begin
        n_q_cb01h[CW*e +: CW]   <= '0;
        cnt_q_cb01h[CW*e +: CW] <= '0;
        par_q_cb01h[e]          <= 1'b0;
        par_k_cb01h[e]          <= 1'b0;
        dty_q_cb01h[e]          <= 1'b0;
        ndp_q_cb01h[PW*e +: PW]  <= '1;
        nd2p_q_cb01h[PW*e +: PW] <= '1;
        pld_q_cb01h[e]           <= 1'b0;
        pnd_q_cb01h[e]           <= 1'b0;
      end else if (en_en_cb01h) begin
        pld_q_cb01h[e]           <= mel_q_cb01h && mdf_q_cb01h && mei_q_cb01h == EW'(e);
        pnd_q_cb01h[e]           <= pnv_n_cb01h && mei_q_cb01h == EW'(e);
        n_q_cb01h[CW*e +: CW]   <= n_n_cb01h[CW*e +: CW];
        cnt_q_cb01h[CW*e +: CW] <= cnt_n_cb01h[CW*e +: CW];
        par_q_cb01h[e]          <= par_n_cb01h[e];
        par_k_cb01h[e]          <= par_n_cb01h[e];
        dty_q_cb01h[e]          <= dty_n_cb01h[e];
        ndp_q_cb01h[PW*e +: PW]  <= ndp_n_cb01h[PW*e +: PW];
        nd2p_q_cb01h[PW*e +: PW] <= nd2p_n_cb01h[PW*e +: PW];
      end
    end
  end

  // Per slot: n = 0 and the check bits (M's slot, the test's, O1's op), and
  // the slot copy (O1's op).
  for (genvar s = 0; s < NS; s++) begin : g_s
    logic sk_en_cb01h, so_en_cb01h;
    assign so_en_cb01h = osl_l_q_cb01h && osli_q_cb01h == SW'(s);
    assign sk_en_cb01h = (msl_l_q_cb01h && msli_q_cb01h == SW'(s)) ||
                         (dtv_q_cb01h && dtsl_q_cb01h == SW'(s)) ||
                         (so_en_cb01h && (chka_q_cb01h[s] || !(&z_q_cb01h[NI*s +: NI])));
    assign sken_cb01h[s] = sk_en_cb01h;
    assign soen_cb01h[s] = so_en_cb01h;
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h) begin
        z_q_cb01h[NI*s +: NI]   <= '1;
        chk_q_cb01h[NI*s +: NI] <= '0;
        chka_q_cb01h[s]         <= 1'b0;
        chka_k_cb01h[s]         <= 1'b0;
      end else if (sk_en_cb01h) begin
        z_q_cb01h[NI*s +: NI]   <= z_n_cb01h[NI*s +: NI];
        chk_q_cb01h[NI*s +: NI] <= chk_n_cb01h[NI*s +: NI];
        chka_q_cb01h[s]         <= chka_n_cb01h[s];
        chka_k_cb01h[s]         <= chka_n_cb01h[s];
      end
    end
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h) begin
        sv_q_cb01h[s]              <= 1'b0;
        smk_q_cb01h[NW*s +: NW]    <= '0;
        smk_k_cb01h[NW*s +: NW]    <= '0;
        sbs_q_cb01h[EW*s +: EW]    <= '0;
        sct_q_cb01h[BCW*s +: BCW]  <= '0;
      end else if (so_en_cb01h) begin
        sv_q_cb01h[s]              <= sv_n_cb01h[s];
        smk_q_cb01h[NW*s +: NW]    <= smk_n_cb01h[NW*s +: NW];
        smk_k_cb01h[NW*s +: NW]    <= smk_n_cb01h[NW*s +: NW];
        sbs_q_cb01h[EW*s +: EW]    <= sbs_n_cb01h[EW*s +: EW];
        sct_q_cb01h[BCW*s +: BCW]  <= sct_n_cb01h[BCW*s +: BCW];
      end
    end
  end

  // C1 and C2, on the completion lead (and to clear).
  logic c1_en_cb01h, c2_en_cb01h;
  assign c1_en_cb01h = cl_q_cb01h || mclr_q_cb01h || c1v_q_cb01h;
  assign c2_en_cb01h = c1v_q_cb01h || c2v_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      c1v_q_cb01h   <= 1'b0;
      c1sl_q_cb01h  <= '0;
      c1id_q_cb01h  <= '0;
      c1par_q_cb01h <= 1'b0;
      c1fst_q_cb01h <= 1'b0;
      c1fin_q_cb01h <= 1'b0;
      c1hit_q_cb01h <= '0;
    end else if (c1_en_cb01h) begin
      c1v_q_cb01h   <= c1v_n_cb01h;
      c1sl_q_cb01h  <= c1sl_n_cb01h;
      c1id_q_cb01h  <= c1id_n_cb01h;
      c1par_q_cb01h <= c1par_n_cb01h;
      c1fst_q_cb01h <= c1fst_n_cb01h;
      c1fin_q_cb01h <= c1fin_n_cb01h;
      c1hit_q_cb01h <= smk_n_cb01h[NW*c1sl_n_cb01h +: NW] & {NW{c1v_n_cb01h}};
    end
  end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      c2v_q_cb01h   <= 1'b0;
      c2id_q_cb01h  <= '0;
      c2par_q_cb01h <= 1'b0;
      c2fst_q_cb01h <= 1'b0;
      c2fin_q_cb01h <= 1'b0;
      c2hit_q_cb01h <= '0;
    end else if (c2_en_cb01h) begin
      c2v_q_cb01h   <= c1v_q_cb01h;
      c2id_q_cb01h  <= c1id_q_cb01h;
      c2par_q_cb01h <= c1par_q_cb01h;
      c2fst_q_cb01h <= c1fst_q_cb01h;
      c2fin_q_cb01h <= c1fin_q_cb01h;
      c2hit_q_cb01h <= smk_n_cb01h[NW*c1sl_q_cb01h +: NW] & {NW{c1v_q_cb01h}};
    end
  end

  // ---- busy (S19): ans's quiesced, a cycle behind bar's state ----
  logic mvd_q_cb01h;               // M was valid last cycle: W and W2 may hold its write
  (* keep *) logic busy_q_cb01h;   // to ans (NGD-7: the flop is the output's own)
  logic busy_n_cb01h;
  assign busy_n_cb01h = mv_cb00h || mvd_q_cb01h || pv_cb00h || pnv_q_cb01h ||
                        c1v_q_cb01h || c2v_q_cb01h ||
                        (!M_BUSYNODRAIN && (dhv_q_cb01h || dtv_q_cb01h || (|chka_q_cb01h)));
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      mvd_q_cb01h  <= 1'b0;
      busy_q_cb01h <= 1'b1;
    end else begin
      mvd_q_cb01h  <= mv_cb00h;
      busy_q_cb01h <= busy_n_cb01h;
    end
  end

  // ---- The outputs ----
  assign busy_o_cb01h    = busy_q_cb01h;
  assign mdf_o_cb01h     = mdf_k_cb01h;
  assign mclr_o_cb01h    = mclr_k_cb01h;
  assign mfl_o_cb01h     = mfl_k_cb01h;
  assign mnxf_o_cb01h    = mnxf_q_cb01h;
  assign mi1_o_cb01h     = mi1_k_cb01h;
  assign mrem_o_cb01h    = mrem_k_cb01h;
  assign par_o_cb01h     = par_k_cb01h;
  assign sv_o_cb01h      = sv_q_cb01h;
  assign smk_o_cb01h     = smk_k_cb01h;
  assign dhv_o_cb01h     = dhv_k_cb01h;
  assign dhsl_o_cb01h    = dhsl_k_cb01h;
  assign dhid_o_cb01h    = dhid_k_cb01h;
  assign dhn0_o_cb01h    = dhn0_q_cb01h;
  assign dtok_o_cb01h    = dtok_k_cb01h;
  assign chk_o_cb01h     = chka_k_cb01h;
  assign xhold_o_cb01h   = xhold_k_cb01h;
  assign xhs_o_cb01h     = xhold_s_cb01h;
  assign xhr_o_cb01h     = xhold_r_cb01h;
  assign mcwa_o_cb01h    = mcwa_k_cb01h;
  assign mcwap_o_cb01h   = mcwa_p_cb01h;
  assign c1hit_o_cb01h   = c1hit_q_cb01h;
  assign c2hit_o_cb01h   = c2hit_q_cb01h;
  assign c2id_o_cb01h    = c2id_q_cb01h;
  assign c2par_o_cb01h   = c2par_q_cb01h;
  assign c2first_o_cb01h = c2fst_q_cb01h;
  assign c2final_o_cb01h = c2fin_q_cb01h;

  // ---- Assertions ----
  // busy low: bar held nothing of cnt's last cycle, and pipe's M was empty
  // then, so cnt holds nothing now (S19: the clock gate may close on it).
  `CCV_ASSERT(syu_bar_cnt_busy, busy_q_cb01h || !(mvd_q_cb01h || pv_cb00h || pnv_q_cb01h ||
              c1v_q_cb01h || c2v_q_cb01h || dhv_q_cb01h || dtv_q_cb01h ||
              (|chka_q_cb01h)))
  // The outputs' copies agree with cnt's own.
  `CCV_ASSERT(syu_bar_cnt_copies, mrem_k_cb01h == mrem_q_cb01h && par_k_cb01h == par_q_cb01h &&
                                    minw_q_cb01h == minn_q_cb01h && mremd_q_cb01h == mrem_q_cb01h &&
                                    mnd_q_cb01h == mn_q_cb01h[PW-1:0])
  // The drain never applies to X's slot, nor to M's entry (P7: D's check hold).
  `CCV_ASSERT(syu_bar_cnt_apply_x, !(dac_cb01h && fxv_cb00h && fxsl_cb00h == dtsl_q_cb01h))
  `CCV_ASSERT(syu_bar_cnt_apply_m, !(dac_cb01h && mew_cb01h && ment_cb00h == dei_q_cb01h))
  // M's held phase agrees with the xhold X flopped for it.
  `CCV_ASSERT(syu_bar_cnt_more, !mcph_cb01h || xhold_q_cb01h == morec_cb01h)
  // M's slot and id one-hot are its report's.
  // (A report cnt counts, the only kind whose counting state M keeps.)
  `CCV_ASSERT(syu_bar_cnt_mslot, !(mv_cb00h && (mar_cb00h || min_cb00h || mex_cb00h)) || (msoh_q_cb01h == NS'(1) << msl_cb00h &&
                                               mioh_q_cb01h == NI'(1) << mid_cb00h))
  // The head's and the test's check bits are the set's.
  `CCV_ASSERT(syu_bar_cnt_excopy, dhsox_q_cb01h == dhso_q_cb01h && dhiox_q_cb01h == dhio_q_cb01h &&
                                  dtsox_q_cb01h == dtso_q_cb01h && dtiox_q_cb01h == dtio_q_cb01h)
  `CCV_ASSERT(syu_bar_cnt_dhck, !dhv_q_cb01h || dhck_q_cb01h == chk_q_cb01h[NI*dhsl_q_cb01h + dhid_q_cb01h])
  `CCV_ASSERT(syu_bar_cnt_dtok, !dtv_q_cb01h || dtok_q_cb01h == chk_q_cb01h[NI*dtsl_q_cb01h + dtid_q_cb01h])
  // The one-hot head and test agree with their encodings.
  `CCV_ASSERT(syu_bar_cnt_onehot, dhso_q_cb01h == (dhv_q_cb01h ? NS'(1) << dhsl_q_cb01h : '0) &&
                                  dhio_q_cb01h == (dhv_q_cb01h ? NI'(1) << dhid_q_cb01h : '0) &&
                                  dtso_q_cb01h == (dtv_q_cb01h ? NS'(1) << dtsl_q_cb01h : '0) &&
                                  dtio_q_cb01h == (dtv_q_cb01h ? NI'(1) << dtid_q_cb01h : '0))
  // mclr's AND-OR is the rule's.
  `CCV_ASSERT(syu_bar_cnt_mclr, mclr_n_cb01h == mclr_r_cb01h)
  `CCV_ASSERT(syu_bar_cnt_mfl, mfl_n_cb01h == (mclr_n_cb01h && !(gh_cb01h && m2_q_cb01h && q0_cb01h && !M_P13PAR)))
  `CCV_ASSERT(syu_bar_cnt_mcwa, mcwa_n_cb01h == (mclr_n_cb01h && !mi1_q_cb01h && (hold_cb01h || xar_cb00h)))
  // An init in M has its n in mn (the forward's need).
  `CCV_ASSERT(syu_bar_cnt_mninit, !(mv_cb00h && min_cb00h) || mn_q_cb01h == minn_q_cb01h)
  // The kept needs are the entries'.
  logic ndok_cb01h;
  always_comb begin
    ndok_cb01h = 1'b1;
    for (int e = 0; e < NE; e++) begin
      logic [CW-1:0] n, c;
      n = n_q_cb01h[CW*e +: CW];
      c = cnt_q_cb01h[CW*e +: CW];
      ndok_cb01h = ndok_cb01h &&
                   (pne_cb01h[e] ? wndp_q_cb01h : ndp_q_cb01h[PW*e +: PW]) == sat6((CW+1)'(n) - (CW+1)'(c), c < n) &&
                   (pne_cb01h[e] ? wnd2p_q_cb01h : nd2p_q_cb01h[PW*e +: PW]) == sat6({n, 1'b0} - (CW+1)'(c), c < n);
    end
  end
  `CCV_ASSERT(syu_bar_cnt_need, ndok_cb01h)
  // mph's select is X's phase, forwarded.
  `CCV_ASSERT(syu_bar_cnt_mph, mph_n_cb01h == (hold_cb01h || xph_cb01h))
  // The copies agree.
  `CCV_ASSERT(syu_bar_cnt_copy, mdf_k_cb01h == mdf_q_cb01h && mdfw_q_cb01h == mdf_q_cb01h &&
                                mclr_k_cb01h == mclr_q_cb01h &&
                                xhold_k_cb01h == xhold_q_cb01h && xhold_s_cb01h == xhold_q_cb01h && xhold_r_cb01h == xhold_q_cb01h && mcwa_k_cb01h == mcwa_q_cb01h && mcwa_p_cb01h == mcwa_q_cb01h &&
                                mi1_k_cb01h == mi1_q_cb01h &&
                                dhv_k_cb01h == dhv_q_cb01h && smk_k_cb01h == smk_q_cb01h &&
                                dhsl_k_cb01h == dhsl_q_cb01h && dhid_k_cb01h == dhid_q_cb01h &&
                                dtok_k_cb01h == dtok_q_cb01h)
  // No entry, n = 0 bit, check bit, slot or drain flop changes under a closed gate.
  logic [NE-1:0] ex_e_cb01h;
  logic [NS-1:0] sx_cb01h, ox_cb01h;
  logic          dx_cb01h;
  always_comb begin
    for (int e = 0; e < NE; e++)
      ex_e_cb01h[e] = !een_cb01h[e] && ((n_n_cb01h[CW*e +: CW] != n_q_cb01h[CW*e +: CW]) ||
                                        (cnt_n_cb01h[CW*e +: CW] != cnt_q_cb01h[CW*e +: CW]) ||
                                        (par_n_cb01h[e] != par_q_cb01h[e]));
    for (int s = 0; s < NS; s++) begin
      sx_cb01h[s] = !sken_cb01h[s] && ((z_n_cb01h[NI*s +: NI] != z_q_cb01h[NI*s +: NI]) ||
                                       (chk_n_cb01h[NI*s +: NI] != chk_q_cb01h[NI*s +: NI]));
      ox_cb01h[s] = !soen_cb01h[s] && ((sv_n_cb01h[s] != sv_q_cb01h[s]) ||
                                       (smk_n_cb01h[NW*s +: NW] != smk_q_cb01h[NW*s +: NW]) ||
                                       (sbs_n_cb01h[EW*s +: EW] != sbs_q_cb01h[EW*s +: EW]) ||
                                       (sct_n_cb01h[BCW*s +: BCW] != sct_q_cb01h[BCW*s +: BCW]));
    end
    dx_cb01h = !dra_q_cb01h && (dhv_n_cb01h != dhv_q_cb01h || dtv_n_cb01h != dtv_q_cb01h ||
                                (dhv_q_cb01h && (dhsl_n_cb01h != dhsl_q_cb01h || dhid_n_cb01h != dhid_q_cb01h)));
  end
  `CCV_ASSERT(syu_bar_cnt_lead, ex_e_cb01h == '0 && sx_cb01h == '0 && ox_cb01h == '0 && !dx_cb01h)
  // M's flags and leads: none would set under their closed gate.
  `CCV_ASSERT(syu_bar_cnt_mflead, mf_en_cb01h || !(mel_n_cb01h || msl_l_n_cb01h || mclr_n_cb01h ||
                                                  nnxf_cb01h || nmore_cb01h || gxi_cb01h))
  // M's entry as cnt's lead flop holds it is pipe's, whenever M writes one.
  // gi2: an init's second cycle (or an n = 0 init) leaves a need iff
  // n != 0 (fg, g2 and s2 read it so, without the compare).
  `CCV_ASSERT(syu_bar_cnt_gi2, !mnw_cb01h || ((mclr_q_cb01h ? minn_q_cb01h != '0 : !kge(AW'(mci_cb01h), AW'(minn_q_cb01h))) == !minn0_q_cb01h))
  // The forward's copies match their originals.
  `CCV_ASSERT(syu_bar_cnt_fcopy, mclr_f_cb01h == mclr_q_cb01h && mphn_f_cb01h == !mph_q_cb01h &&
              minzn_f_cb01h == !minz_q_cb01h && mnz_f_cb01h == !minn0_q_cb01h)
  // meoh is mei, one-hot, whenever M holds an entry's report.
  `CCV_ASSERT(syu_bar_cnt_meoh, !(mv_cb00h && (mar_cb00h || min_cb00h)) || meoh_q_cb01h == NE'(1) << mei_q_cb01h)
  `CCV_ASSERT(syu_bar_cnt_mei, !(mv_cb00h && (mar_cb00h || min_cb00h)) || (mel_q_cb01h && mei_q_cb01h == ment_cb00h))
  // P9: pipe's pending count is of the entry cnt's lead names, an entry
  // under the default rule; an init's first cycle is M's init.
  `CCV_ASSERT(syu_bar_cnt_pend, !pv_cb00h || (pl_q_cb01h && pli_q_cb01h == pe_cb00h &&
                                              n_q_cb01h[CW*pe_cb00h +: CW] == '0 &&
                                              pc_q_cb01h == cnt_q_cb01h[CW*pe_cb00h +: CW]))
  // A report cnt counts never moves to M without its counting state's lead.
  `CCV_ASSERT(syu_bar_cnt_xlc, !(xld_q_cb01h && !xhold_q_cb01h && (xar_cb00h || xin_cb00h || xex_cb00h)) ||
                               xlc_q_cb01h)
  // The per-entry pending leads are pl's and pnv's at pli.
  `CCV_ASSERT(syu_bar_cnt_pld, ple_cb01h == (pl_q_cb01h ? NE'(1) << pli_q_cb01h : '0) &&
                               pne_cb01h == (pnv_q_cb01h ? NE'(1) << pli_q_cb01h : '0))
  `CCV_ASSERT(syu_bar_cnt_mi1, !mi1_q_cb01h || !mv_cb00h || (min_cb00h && xhold_q_cb01h && !minn0_q_cb01h))
  // An entry O2 may skip is as O2 leaves it: n, counter and parity 0.
  logic dtyok_cb01h;
  always_comb begin
    dtyok_cb01h = 1'b1;
    for (int e = 0; e < NE; e++)
      dtyok_cb01h = dtyok_cb01h && (dty_q_cb01h[e] || (n_q_cb01h[CW*e +: CW] == '0 &&
                                    cnt_q_cb01h[CW*e +: CW] == '0 && !par_q_cb01h[e]));
  end
  `CCV_ASSERT(syu_bar_cnt_dirty, dtyok_cb01h)
  // C1 and C2 likewise.
  `CCV_ASSERT(syu_bar_cnt_clead, c1_en_cb01h || !c1v_n_cb01h)

endmodule

`undef CCV_CLK
`undef CCV_RST
