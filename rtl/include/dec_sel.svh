//===-- dec_sel.svh - DEC's selection, one function for every copy ---------===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (FA, revs 62-70):
//       (6) the selection, duplicated; D10, D11 (4)-(5), D12 (5)-(8) its rule.
// Model: sim/dec/dec_core.cpp, select() under CCV_DEC_SEL=rr (the default;
//       the RTL has no oldest form) and CCV_DEC_HEADS=2 (Config::heads).
//
// dec_sel is sel_fn (D13 (6)): dec_emit calls it for its selection flops,
// each dec_slot for its own pop and cursor, so the copies are one function
// and agree by construction (the bench checks it). It is included inside
// each module that calls it, after dec_types.svh, as dec_fn.svh is.
//
// HEADS. Each tier-1 slot offers its first DEC_NHS = 2 unselected
// instructions at the cycle's start, the bypass's counted (EI's proposal
// to FA, for depth: a tier-1 slot's inflow is two a cycle, its fet_dec
// channel slots 2s and 2s+1; the model's Config::heads).
//
// ITS INPUTS, at X2 (t+2; D13 (12)), each a flop or a flop's short form:
//   ptr    the pointer's tier-1 slot (dec_emit's, a kept copy);
//   ct     the credit view's tables (dec_ct of the output slots E will
//          hold a credit on at t+3);
//   flag   each tier-1 slot's pair-wait flag (D12 (5)), and older[a*4+b],
//          flag a set before flag b (dec_emit's);
//   kx     the kill's clear takes the tier-1 slot this cycle (dec_slot's);
//   qs     each tier-1 slot's queue head state (dec_qs_t, dec_slot's flops):
//          one or two unselected entries, heads 0 and 1 (pair bit, uops
//          left) and head 0's cursor;
//   xn     each tier-1 slot's x_new (dec_xn_t): X1's instructions, written
//          at this cycle's end and offered now (the bypass, D10 (1)).
// ITS OUTPUT, dec_sel_t: E's state (dec_pick makes E's picks from it,
// a cycle later); per tier-1 slot its pop
// (instructions finished, 0 to 2), next cursor and the head that stays (a
// crack in part, or a pair that waits) with its uops left; the flags.
//
// THE RULE (select()). The tier-1 slots go in pointer order. A flag whose
// slot offers nothing (a kill took its pair) is gone. When the pointer's
// slot offers a pair first and no two consecutive output slots hold a
// credit, that slot is flagged. While a flag is set nothing else goes: the
// flagged pairs go, older first, each on the first two consecutive
// credited slots past the last placed, until one cannot. Then each slot in
// order places its heads: a pair whole on two consecutive credited slots
// (else the slot stops), any other uop by uop on the next credited slots
// (a crack may go in part; the slot stops). Placement is ascending and
// never goes back: a pair may skip a credited slot, unused this cycle.
//
// THE FORM (for depth). A position, 0 to 6, is where the next placement
// may start (6: none left). Each step maps positions to positions, one-hot:
// a head's from the credit view's tables and its uops left; a slot's (its
// two heads) is one composition; each slot's start is the walk's start
// (past the flagged pairs) through the slots before it, for each of the
// four pointers at once, the pointer selecting last. A single that finds
// too few credits ends at 6 (none are left past it), so its stop needs no
// state of its own; a pair that finds no two ends where it began, and its
// slot's second head does not go. A flag that holds is a pair waiting with
// no two consecutive credits anywhere past the flagged pairs before it.
//===----------------------------------------------------------------------===//
`ifndef DEC_SEL_SVH
`define DEC_SEL_SVH

/* verilator lint_off UNUSEDPARAM */
localparam int DEC_NT  = ccv_params_pkg::CCV_TIER1_WARPS;   // tier-1 slots (4)
localparam int DEC_NO  = ccv_prov_pkg::CCV_DECODE_WIDTH;    // output slots (6)
localparam int DEC_NHS = 2;                                 // heads a tier-1 slot offers
localparam int DEC_NP  = DEC_NO + 1;                        // positions, 0 to 6
localparam int DEC_NL  = 7;                                 // uops left, one-hot: 1 to 6, 7 or more
/* verilator lint_on UNUSEDPARAM */

// A head as the selection reads it: its uops left twice, a count for what
// stays and a one-hot for the tables.
typedef struct packed {
  logic              pr;   // a pair
  logic [4:0]        lb;   // its uops left, 1 to 16
  logic [DEC_NL-1:0] l;    // the same, one-hot: l[m] is m+1 (l[6]: seven or more)
} dec_hd_t;

// A tier-1 slot's queue head state (D13 (6)): dec_slot's flops, the
// selection's view after its last pop.
typedef struct packed {
  logic [1:0] c;           // c[0]: one or more unselected entries; c[1]: two or more
  logic [3:0] cur;         // head 0's uops already selected
  dec_hd_t    h0;          // head 0 (its uops less the cursor)
  dec_hd_t    h1;          // head 1
} dec_qs_t;

// A tier-1 slot's x_new (D13 (6), (12)): X1's instructions, written to the
// queue at this cycle's end and offered now (D10 (1)'s bypass), decoder 0
// (channel slot 2s) first.
typedef struct packed {
  logic       r;           // a receiver holds an instruction (X1's next; dec_emit's busy)
  logic [1:0] v;           // decoder j's instruction is written and kept
  dec_hd_t    x1;          // decoder 1's
  dec_hd_t    x0;          // decoder 0's
} dec_xn_t;

// One output slot's pick (E's, dec_pick): the (tier-1 slot, head) it
// takes, one-hot at [k*NHS + i], none if it is empty.
typedef struct packed {
  logic [DEC_NT*DEC_NHS-1:0] oh;
  logic [3:0]                j;    // the sibling (its uop index in the instruction)
} dec_pick_t;

// What E reads of one tier-1 slot's walk (dec_sel's, flopped): head 0
// places in [st, sa), head 1 in [sa, se), positions one-hot.
typedef struct packed {
  logic [DEC_NP-1:0] st;
  logic [DEC_NP-1:0] sa;
  logic [DEC_NP-1:0] se;
  logic              pr0;  // head 0 is a pair
  logic              pr1;
  logic              g0;   // head 0 went whole (a pair goes only so)
  logic              g1;
  logic              f;    // head 0 is a standing flag's pair (gone before the walk, or held)
  logic [3:0]        cu;   // head 0's cursor
} dec_es_t;
localparam int DEC_W_ES = $bits(dec_es_t);

// E's state: the selection's, flopped, from which E makes its picks.
typedef struct packed {
  logic                       hold;  // a flag held: nothing walked
  logic [DEC_NT-1:0]          fpl;   // the flag's pair went
  logic [DEC_NT*2-1:0]        rk;    // its rank (flags older than it)
  logic [DEC_NT*DEC_W_ES-1:0] es;
} dec_ep_t;

// The credit view's tables: functions of the six credit bits alone, so
// dec_emit can make them a cycle early, from the view's next value, and
// the selection reads flops.
typedef struct packed {
  logic [DEC_NO-1:0]               cr;    // the credit view
  logic [DEC_NP*DEC_NP-1:0]        cn;    // [p*7 + m]: m credited slots at or past p
  logic [DEC_NP*DEC_NL*DEC_NP-1:0] sx;    // [(p*7 + l)*7 + q]: l+1 uops from p end at q (6 if too few)
  logic [DEC_NP*DEC_NL-1:0]        sok;   // [p*7 + l]: l+1 uops from p all go
  logic [DEC_NP*DEC_NP-1:0]        px;    // [p*7 + q]: a pair from p ends at q (p if none)
  logic [DEC_NP-1:0]               pok;   // [p]: a pair from p goes
  logic [4*DEC_NP-1:0]             ge;    // [n*7 + q]: the first n greedy pairs end at q
  logic [4:0]                      gn;    // [n]: at least n greedy pairs (gn[4] is 0)
  logic [3*DEC_NO-1:0]             gp;    // [r*6 + s]: the r-th greedy pair starts at s
  logic [DEC_NO*DEC_NO*3-1:0]      cc;    // [(b*6 + s)*3 +: 3]: credited slots in [b, s), b <= s
  logic                            adj;   // two consecutive credited slots
} dec_ct_t;

localparam int DEC_W_HD   = $bits(dec_hd_t);
localparam int DEC_W_QS   = $bits(dec_qs_t);
localparam int DEC_W_XN   = $bits(dec_xn_t);
localparam int DEC_W_PICK = $bits(dec_pick_t);
localparam int DEC_W_CT   = $bits(dec_ct_t);
localparam int DEC_W_EP   = $bits(dec_ep_t);

typedef struct packed {
  dec_ep_t                      ep;     // E's state (dec_pick makes the picks from it)
  logic [DEC_NT*3-1:0]          pop;    // tier-1 slot k's finished instructions, one-hot (0, 1, 2)
  logic [DEC_NT*4-1:0]          cur;    // and its next cursor
  logic [DEC_NT*DEC_W_HD-1:0]   nh;     // and the head that stays (pop 0 or 1): its uops left
  logic [DEC_NT-1:0]            flag;   // the flags after
  logic [DEC_NT*DEC_NT-1:0]     older;  // older[a*NT+b]: flag a set before b
} dec_sel_t;

// A head from its pair bit and uops left (1 to 16).
function automatic dec_hd_t dec_hd_of(input logic pr, input logic [4:0] n);
  dec_hd_t h;
  h.pr = pr;
  h.lb = n;
  for (int m = 0; m < DEC_NL - 1; m++) h.l[m] = n == 5'(m + 1);
  h.l[DEC_NL-1] = n >= 5'(DEC_NL);
  return h;
endfunction

// The credit view's tables.
function automatic dec_ct_t dec_ct(input logic [DEC_NO-1:0] cred);
  dec_ct_t t;
  int c, k, q, a, pos;
  t = '0;
  t.cr = cred;
  for (int p = 0; p < DEC_NP; p++) begin
    c = 0;
    for (int s = p; s < DEC_NO; s++) c = c + int'(cred[s]);
    t.cn[p*DEC_NP + c] = 1'b1;
    for (int l = 0; l < DEC_NL; l++) begin
      if (l + 1 <= c) begin
        k = 0;
        q = DEC_NO;
        for (int s = p; s < DEC_NO; s++) begin
          if (cred[s]) begin
            k = k + 1;
            if (k == l + 1) q = s + 1;
          end
        end
        t.sx[(p*DEC_NL + l)*DEC_NP + q] = 1'b1;
        t.sok[p*DEC_NL + l] = 1'b1;
      end else
        t.sx[(p*DEC_NL + l)*DEC_NP + DEC_NO] = 1'b1;
    end
    a = -1;
    for (int s = DEC_NO - 2; s >= p; s--) if (cred[s] && cred[s + 1]) a = s;
    if (a < 0) t.px[p*DEC_NP + p] = 1'b1;
    else begin
      t.px[p*DEC_NP + a + 2] = 1'b1;
      t.pok[p] = 1'b1;
    end
  end
  for (int b = 0; b < DEC_NO; b++)
    for (int s = b; s < DEC_NO; s++) begin
      c = 0;
      for (int u = b; u < s; u++) c = c + int'(cred[u]);
      t.cc[(b*DEC_NO + s)*3 +: 3] = 3'(c);
    end
  pos = 0;
  t.ge[0] = 1'b1;
  t.gn[0] = 1'b1;
  for (int n = 0; n < 3; n++) begin
    if (t.gn[n]) begin
      a = -1;
      for (int s = DEC_NO - 2; s >= 0; s--) if (s >= pos && cred[s] && cred[s + 1]) a = s;
      if (a >= 0) begin
        t.gp[n*DEC_NO + a] = 1'b1;
        pos = a + 2;
        t.ge[(n + 1)*DEC_NP + pos] = 1'b1;
        t.gn[n + 1] = 1'b1;
      end
    end
  end
  for (int s = 0; s + 1 < DEC_NO; s++) t.adj = t.adj | (cred[s] & cred[s + 1]);
  return t;
endfunction

// A one-hot position through a map of positions.
function automatic logic [DEC_NP-1:0] dec_ap7(input logic [DEC_NP-1:0] p,
                                              input logic [DEC_NP*DEC_NP-1:0] m);
  logic [DEC_NP-1:0] r;
  r = '0;
  for (int q = 0; q < DEC_NP; q++) r = r | ({DEC_NP{p[q]}} & m[q*DEC_NP +: DEC_NP]);
  return r;
endfunction

function automatic dec_sel_t dec_sel(input logic [1:0] ptr, input dec_ct_t ct,
                                     input logic [DEC_NT-1:0] flag,
                                     input logic [DEC_NT*DEC_NT-1:0] older,
                                     input logic [DEC_NT-1:0] kx,
                                     input logic [DEC_NT*DEC_W_QS-1:0] qsv,
                                     input logic [DEC_NT*DEC_W_XN-1:0] xnv);
  localparam int NP = DEC_NP;
  localparam int NL = DEC_NL;
  localparam int WH = DEC_W_HD;
  dec_sel_t r;
  dec_qs_t qs;
  /* verilator lint_off UNUSEDSIGNAL */
  dec_xn_t xn;                       // r is dec_emit's busy, not the rule's
  dec_hd_t h1 [DEC_NT];              // (h1.lb's top bits: the stayer's, not the rule's)
  /* verilator lint_on UNUSEDSIGNAL */
  dec_hd_t h0 [DEC_NT];              // each slot's heads: the queue's, then x_new
  logic [DEC_NT-1:0] v0, v1;         // and whether each is offered
  logic [3:0] cu [DEC_NT];           // head 0's cursor
  logic [DEC_NT-1:0] fl0;            // the flags that stand (their pairs offered)
  logic [3:0] ptro;                  // the pointer, one-hot
  logic setn;                        // the pointer's slot is flagged now
  logic hold;
  logic [2:0] nf;                    // flags standing
  logic [DEC_NT-1:0] fpl;            // the flag's pair goes this cycle
  logic [1:0] rk [DEC_NT];           // a flag's rank: flags older than it
  logic [NP-1:0] p0;                 // the walk's start: past the flagged pairs
  // Per slot: each head's step from each position q; per start p, the
  // walk's (head 0 then head 1, or head 1 alone when the flag's pair went)
  // end, pop, cursor and the head that stays.
  logic [NP*NP-1:0] t0 [DEC_NT];     // head 0's end from q, [q*7 +: 7]
  logic [NP*NP-1:0] t1 [DEC_NT];
  logic [NP-1:0]    k0 [DEC_NT];     // head 0 goes whole from q
  logic [NP-1:0]    k1 [DEC_NT];
  logic [NP*WH-1:0] n0 [DEC_NT];     // head 0 as it stays from q (uops left)
  logic [NP*WH-1:0] n1 [DEC_NT];
  logic [NP*4-1:0]  c0 [DEC_NT];     // the cursor when head 0 stays from q
  logic [NP*4-1:0]  c1 [DEC_NT];
  logic [NP*NP-1:0] am [DEC_NT];     // [p*7 +: 7]: head 0's end from p (the walk's)
  logic [NP*NP-1:0] em [DEC_NT];     // the slot's end from p
  logic [NP*3-1:0]  pp [DEC_NT];     // [p*3 +: 3]: its pop from p, one-hot
  logic [NP*4-1:0]  cp [DEC_NT];     // its next cursor from p
  logic [NP*WH-1:0] lp [DEC_NT];     // the head that stays, from p
  logic [NP*NP-1:0] m2 [DEC_NT];     // slot k's map after slot k-1's
  logic [NP-1:0]    w1 [DEC_NT];     // p0 through slot k
  logic [NP-1:0]    st [DEC_NT];     // each slot's start
  logic [NP-1:0]    sa [DEC_NT];     // head 0's end
  logic [NP-1:0]    se [DEC_NT];     // the slot's end
  logic [2:0] po [DEC_NT];           // each slot's pop, one-hot
  logic [4:0] lbm;
  logic d0, d1;
  logic [NP-1:0] a, e;
  dec_es_t es;

  r = '0;
  ptro = 4'b0001 << ptr;
  for (int k = 0; k < DEC_NT; k++) begin
    qs = qsv[k*DEC_W_QS +: DEC_W_QS];
    xn = xnv[k*DEC_W_XN +: DEC_W_XN];
    h0[k] = qs.c[0] ? qs.h0 : xn.v[0] ? xn.x0 : xn.x1;
    h1[k] = qs.c[1] ? qs.h1 : (qs.c[0] && xn.v[0]) ? xn.x0 : xn.x1;
    v0[k] = !kx[k] && (qs.c[0] || xn.v != '0);
    v1[k] = !kx[k] && (qs.c[1] || (qs.c[0] && xn.v != '0) || xn.v == 2'b11);
    cu[k] = qs.c[0] ? qs.cur : '0;
    fl0[k] = flag[k] && v0[k];
  end

  // ---- The flags -----------------------------------------------------------
  setn = 1'b0;
  for (int k = 0; k < DEC_NT; k++)
    setn = setn | (ptro[k] && v0[k] && !fl0[k] && h0[k].pr && !ct.adj);
  r.older = older;
  r.flag = fl0;
  if (setn) begin
    for (int t = 0; t < DEC_NT; t++) begin
      r.older[t*DEC_NT + 32'(ptr)] = fl0[t];
      r.older[32'(ptr)*DEC_NT + t] = 1'b0;
    end
    r.flag[ptr] = 1'b1;
  end
  nf = 3'(fl0[0]) + 3'(fl0[1]) + 3'(fl0[2]) + 3'(fl0[3]);
  // A set flag holds: no two consecutive credits (setn), or more flags
  // than greedy pairs. Rank r goes on the r-th greedy pair, if there is one.
  hold = setn || !ct.gn[nf];
  for (int t = 0; t < DEC_NT; t++) begin
    rk[t] = '0;
    for (int u = 0; u < DEC_NT; u++) rk[t] = rk[t] + 2'(fl0[u] && older[u*DEC_NT + t]);
    fpl[t] = fl0[t] && ct.gn[3'(rk[t]) + 3'd1];
  end
  r.flag = r.flag & ~fpl;
  p0 = ct.ge[32'(nf[1:0])*NP +: NP];

  // ---- Each head's step, each slot's map ------------------------------------
  for (int k = 0; k < DEC_NT; k++) begin
    for (int q = 0; q < NP; q++) begin
      t0[k][q*NP +: NP] = '0;
      t1[k][q*NP +: NP] = '0;
      k0[k][q] = 1'b0;
      k1[k][q] = 1'b0;
      for (int l = 0; l < NL; l++) begin
        t0[k][q*NP +: NP] = t0[k][q*NP +: NP] | ({NP{h0[k].l[l]}} & ct.sx[(q*NL + l)*NP +: NP]);
        t1[k][q*NP +: NP] = t1[k][q*NP +: NP] | ({NP{h1[k].l[l]}} & ct.sx[(q*NL + l)*NP +: NP]);
        k0[k][q] = k0[k][q] | (h0[k].l[l] & ct.sok[q*NL + l]);
        k1[k][q] = k1[k][q] | (h1[k].l[l] & ct.sok[q*NL + l]);
      end
      // A single that stays from q: q's credits go, the rest stay.
      n0[k][q*WH +: WH] = '0;
      n1[k][q*WH +: WH] = '0;
      c0[k][q*4 +: 4] = '0;
      c1[k][q*4 +: 4] = '0;
      for (int m = 0; m < NP; m++) begin
        lbm = h0[k].lb - 5'(m);
        n0[k][q*WH +: WH] = n0[k][q*WH +: WH] | ({WH{ct.cn[q*NP + m]}} & dec_hd_of(1'b0, lbm));
        lbm = h1[k].lb - 5'(m);
        n1[k][q*WH +: WH] = n1[k][q*WH +: WH] | ({WH{ct.cn[q*NP + m]}} & dec_hd_of(1'b0, lbm));
        c0[k][q*4 +: 4] = c0[k][q*4 +: 4] | ({4{ct.cn[q*NP + m]}} & (cu[k] + 4'(m)));
        c1[k][q*4 +: 4] = c1[k][q*4 +: 4] | ({4{ct.cn[q*NP + m]}} & 4'(m));
      end
      if (h0[k].pr) begin
        t0[k][q*NP +: NP] = ct.px[q*NP +: NP];
        k0[k][q] = ct.pok[q];
        n0[k][q*WH +: WH] = h0[k];
        c0[k][q*4 +: 4] = '0;
      end
      if (h1[k].pr) begin
        t1[k][q*NP +: NP] = ct.px[q*NP +: NP];
        k1[k][q] = ct.pok[q];
        n1[k][q*WH +: WH] = h1[k];
        c1[k][q*4 +: 4] = '0;
      end
    end
    for (int p = 0; p < NP; p++) begin
      if (fl0[k]) begin
        // Head 0 is the flag's pair, gone before the walk: head 1 alone.
        a = NP'(1) << p;
        d0 = 1'b1;
      end else begin
        a = v0[k] ? t0[k][p*NP +: NP] : NP'(1) << p;
        d0 = v0[k] && k0[k][p];
      end
      d1 = d0 && v1[k] && ((a & k1[k]) != '0);
      e = (d0 && v1[k]) ? dec_ap7(a, t1[k]) : a;
      am[k][p*NP +: NP] = a;
      em[k][p*NP +: NP] = e;
      pp[k][p*3 +: 3] = {d1, d0 && !d1, !d0};
      if (!d0) begin
        cp[k][p*4 +: 4] = v0[k] ? c0[k][p*4 +: 4] : cu[k];
        lp[k][p*WH +: WH] = n0[k][p*WH +: WH];
      end else begin
        cp[k][p*4 +: 4] = '0;
        lp[k][p*WH +: WH] = h1[k];
        for (int q = 0; q < NP; q++)
          if (a[q] && v1[k] && !d1) begin
            cp[k][p*4 +: 4] = c1[k][q*4 +: 4];
            lp[k][p*WH +: WH] = n1[k][q*WH +: WH];
          end
      end
    end
  end

  // ---- Each slot's start: p0 through the slots before it ------------------
  for (int k = 0; k < DEC_NT; k++) begin
    w1[k] = dec_ap7(p0, em[k]);
    for (int p = 0; p < NP; p++)
      m2[k][p*NP +: NP] = dec_ap7(em[(k + DEC_NT - 1) % DEC_NT][p*NP +: NP], em[k]);
  end
  for (int k = 0; k < DEC_NT; k++) begin
    st[k] = ({NP{ptro[k]}} & p0) |
            ({NP{ptro[(k + 3) % 4]}} & w1[(k + 3) % 4]) |
            ({NP{ptro[(k + 2) % 4]}} & dec_ap7(w1[(k + 2) % 4], em[(k + 3) % 4])) |
            ({NP{ptro[(k + 1) % 4]}} & dec_ap7(w1[(k + 1) % 4], m2[(k + 3) % 4]));
    sa[k] = dec_ap7(st[k], am[k]);
    se[k] = dec_ap7(st[k], em[k]);
  end

  // ---- Each slot's pop, cursor and the head that stays ---------------------
  for (int k = 0; k < DEC_NT; k++) begin
    po[k] = '0;
    r.cur[k*4 +: 4] = '0;
    r.nh[k*WH +: WH] = '0;
    for (int p = 0; p < NP; p++) begin
      po[k] = po[k] | ({3{st[k][p]}} & pp[k][p*3 +: 3]);
      r.cur[k*4 +: 4] = r.cur[k*4 +: 4] | ({4{st[k][p]}} & cp[k][p*4 +: 4]);
      r.nh[k*WH +: WH] = r.nh[k*WH +: WH] | ({WH{st[k][p]}} & lp[k][p*WH +: WH]);
    end
    if (hold) begin
      // Nothing walks: a flag's pair that went pops it; the rest stay.
      po[k] = fpl[k] ? 3'b010 : 3'b001;
      r.cur[k*4 +: 4] = fpl[k] ? '0 : cu[k];
      r.nh[k*WH +: WH] = fpl[k] ? h1[k] : h0[k];
    end
    r.pop[k*3 +: 3] = po[k];
  end

  // ---- E's state -----------------------------------------------------------
  r.ep.hold = hold;
  r.ep.fpl = fpl;
  for (int k = 0; k < DEC_NT; k++) begin
    r.ep.rk[k*2 +: 2] = rk[k];
    es.st = st[k];
    es.sa = sa[k];
    es.se = se[k];
    es.pr0 = h0[k].pr;
    es.pr1 = h1[k].pr;
    es.g0 = !po[k][0];
    es.g1 = po[k][2];
    es.f = fl0[k];
    es.cu = cu[k];
    r.ep.es[k*DEC_W_ES +: DEC_W_ES] = es;
  end
  dec_sel = r;
endfunction

// E's picks from the selection's flopped state and the credit tables of
// the same view. The flagged pairs: rank r on the r-th greedy pair. The
// walk's: head 0 from the slot's start to sa, head 1 from sa to se. A
// single takes every credited slot between; a pair, the two before its
// end, if it went. The picks are disjoint, so each is an OR.
function automatic logic [DEC_NO*DEC_W_PICK-1:0] dec_pick(input dec_ep_t ep, input dec_ct_t ct);
  localparam int NP = DEC_NP;
  logic [DEC_NO*DEC_W_PICK-1:0] r;
  dec_pick_t pk;
  dec_es_t es;
  logic [NP-1:0] b, e, lo;
  logic [1:0] rk;
  logic [3:0] cc, jb;
  logic pr, went, on;
  for (int s = 0; s < DEC_NO; s++) begin
    pk = '0;
    lo = (NP'(2) << s) - NP'(1);     // positions at or before s
    for (int t = 0; t < DEC_NT; t++) begin
      rk = ep.rk[t*2 +: 2];
      on = ep.fpl[t] && ct.gp[32'(rk)*DEC_NO + s];
      pk.oh[t*DEC_NHS] = pk.oh[t*DEC_NHS] | on;
      if (s > 0) begin
        on = ep.fpl[t] && ct.gp[32'(rk)*DEC_NO + s - 1];
        pk.oh[t*DEC_NHS] = pk.oh[t*DEC_NHS] | on;
        pk.j = pk.j | {3'd0, on};
      end
    end
    for (int k = 0; k < DEC_NT; k++) begin
      es = ep.es[k*DEC_W_ES +: DEC_W_ES];
      for (int i = 0; i < DEC_NHS; i++) begin
        b = (i == 0) ? es.st : es.sa;
        e = (i == 0) ? es.sa : es.se;
        pr = (i == 0) ? es.pr0 : es.pr1;
        went = (i == 0) ? es.g0 : es.g1;
        if (pr) begin
          on = !ep.hold && !(i == 0 && es.f) && went && s + 2 < NP && e[s + 2];
          pk.oh[k*DEC_NHS + i] = pk.oh[k*DEC_NHS + i] | on;
          on = !ep.hold && !(i == 0 && es.f) && went && e[s + 1];
          pk.oh[k*DEC_NHS + i] = pk.oh[k*DEC_NHS + i] | on;
          pk.j = pk.j | {3'd0, on};
        end else begin
          cc = '0;
          for (int q = 0; q <= s; q++)
            cc = cc | ({4{b[q]}} & {1'b0, ct.cc[(q*DEC_NO + s)*3 +: 3]});
          jb = ((i == 0) ? es.cu : 4'd0) + cc;
          on = !ep.hold && !(i == 0 && es.f) && ct.cr[s] && (b & lo) != '0 && (e & ~lo) != '0;
          pk.oh[k*DEC_NHS + i] = pk.oh[k*DEC_NHS + i] | on;
          pk.j = pk.j | ({4{on}} & jb);
        end
      end
    end
    r[s*DEC_W_PICK +: DEC_W_PICK] = pk;
  end
  dec_pick = r;
endfunction

`endif // DEC_SEL_SVH
