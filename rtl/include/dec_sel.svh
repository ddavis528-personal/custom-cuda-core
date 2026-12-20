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
// (c1) (D14 (3), FA): the selection runs in two halves a cycle apart.
// dec_map is a tier-1 slot's step map: from its two heads (uops left,
// pair bits, offered), its cursor and the credit view's tables, each
// position's end, pop, next cursor and the head that stays. Each dec_slot
// makes it a cycle early (X1, t+1) for each candidate of its own pop
// then (0, 0 with its pair flagged, 1, 2), from its head state and x_new
// as they will stand, and flops them; a slot offers nothing for two
// cycles after a crack of it is placed in part, or when the clear takes
// it. At X2 (t+2) the slot's own flops (the pop, the part bits, the
// clear, its flag) select one map (dec_sm_t, to every copy), and dec_sel
// composes the four from the pointer, the flags and the view.
// The head state is a cycle late (EI-27 (2), FA's D15 rev 75): the slot
// applies a selection's pop the cycle after it, and its maps read the
// state past the pop of the cycle before (0 to 2 rows); a crack placed in
// part has its cursor in the state a cycle after its selection and in
// the maps a cycle after that, so its remainder waits two cycles.
// The bypass is gone: an instruction X2 writes at t+2 is offered at t+3
// (take to send 4), and the view is the conservative one (dec_emit.sv).
//
// dec_sel's INPUTS, at X2 (t+2), each a flop or a flop's short form:
//   ptr    the pointer's tier-1 slot (dec_emit's, a kept copy);
//   ct     the credit view's tables (flopped where made, a cycle early);
//   flag   each tier-1 slot's pair-wait flag (D12 (5)), and older[a*4+b],
//          flag a set before flag b (dec_emit's);
//   sm     each tier-1 slot's selected map (dec_sm_t).
// ITS OUTPUT, dec_sel_t: E's state (dec_pick makes E's picks from it,
// a cycle later); per tier-1 slot its start (st) and pop (instructions
// finished, 0 to 2); the flags. A dec_slot takes its part bit from its own
// map at st, and the cycle after, its next cursor and the head that stays
// (dec_slot.sv).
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
// selection's view after its last pop: its first four unselected entries
// (rows), so the maps of each pop's candidate are made from flops.
typedef struct packed {
  logic [3:0] c;           // c[r]: r+1 or more unselected entries
  logic [3:0] cur;         // row 0's uops already selected
  dec_hd_t    h3;
  dec_hd_t    h2;
  dec_hd_t    h1;          // row 1
  dec_hd_t    h0;          // row 0 (its uops less the cursor)
} dec_qs_t;
// The head state dec_slot keeps (EI-27 (2)): a cycle late, so six rows,
// the maps' view (dec_qs_t) taken past the last pop (0 to 2).
typedef struct packed {
  logic [5:0] c;           // c[r]: r+1 or more unselected entries
  logic [3:0] cur;         // row 0's uops already selected
  dec_hd_t    h5;
  dec_hd_t    h4;
  dec_hd_t    h3;
  dec_hd_t    h2;
  dec_hd_t    h1;
  dec_hd_t    h0;          // row 0 (its uops less the cursor)
} dec_qh_t;

// A tier-1 slot's x_new (D13 (6), (12)): X1's instructions, written to the
// queue at this cycle's end and offered the cycle after ((c1)), decoder 0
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
localparam int DEC_W_PO = DEC_NO*DEC_NHS;                     // one slot's pick bits: [s*NHS + i]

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

// A tier-1 slot's step map (dec_map), as every copy reads it: from each
// start position p, the slot's end, head 0's end and its pop; its heads'
// pair bits, whether it offers anything, and head 0's cursor.
typedef struct packed {
  logic [DEC_NP*DEC_NP-1:0] em;   // [p*7 +: 7]: the slot's end from p, one-hot
  logic [DEC_NP*DEC_NP-1:0] am;   // head 0's end from p
  logic [DEC_NP*3-1:0]      pp;   // [p*3 +: 3]: its pop from p, one-hot (0, 1, 2)
  logic                     pr0;  // head 0 is a pair
  logic                     pr1;
  logic                     v0;   // it offers head 0
  logic [3:0]               cu;   // head 0's cursor
} dec_sm_t;
// And what only its own dec_slot reads: from each start p, the next
// cursor and the head that stays ({pair, uops left}), read only when a
// head was placed in part (EI-27 (2): the cycle after the selection), and
// whether one was (pt: its remainder waits two cycles).
typedef struct packed {
  logic [DEC_NP*4-1:0] cp;
  logic [DEC_NP*6-1:0] lp;
  logic [DEC_NP-1:0]   pt;
} dec_so_t;
typedef struct packed {
  dec_sm_t m;
  dec_so_t o;
} dec_smo_t;
localparam int DEC_W_SM  = $bits(dec_sm_t);
localparam int DEC_W_SO  = $bits(dec_so_t);
localparam int DEC_W_SMO = $bits(dec_smo_t);
// A receiver's copies of a sender's pop and flag (DEC rev 77 (i), rev 80
// (3)): one set per DEC_GR bits of the map, so each copy drives four gates.
localparam int DEC_GR    = 4;
localparam int DEC_NRG   = (DEC_W_SM + DEC_GR - 1) / DEC_GR;
// A slot's none (smn) to each receiver: DEC_NSN kept copies, each its own
// flop, each applied to DEC_W_SN bits of the selected map (rev 80 (3)).
localparam int DEC_NSN   = 16;
localparam int DEC_W_SN  = (DEC_W_SM + DEC_NSN - 1) / DEC_NSN;

typedef struct packed {
  dec_ep_t                      ep;     // E's state (dec_pick makes the picks from it)
  logic [DEC_NT*3-1:0]          pop;    // tier-1 slot k's finished instructions, one-hot (0, 1, 2)
  logic [DEC_NT*DEC_NP-1:0]     st;     // and its start, one-hot
  logic                         hold;   // a flag held: nothing walked
  logic [DEC_NT-1:0]            fpl;    // a flag's pair went
  logic [DEC_NT-1:0]            flag;   // the flags after
  logic [DEC_NT*DEC_NT-1:0]     older;  // older[a*NT+b]: flag a set before b
  logic [DEC_NO*DEC_NT*DEC_NHS-1:0] poh; // the picks' oh from the heads ([s][k*NHS+i]): dec_pick's, but its fpl terms, before the hold (dec_hold: the caller's)
  // The pop's parts the pointer does not choose (dec_pov): each slot's pop
  // per pointer case ([k*12 + c*3]), the hold's terms (sn: a slot that sets
  // a flag if the pointer is on it; hn: the flags' count holds).
  logic [DEC_NT*12-1:0]         pc;
  logic [DEC_NT-1:0]            sn;
  logic                         hn;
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

// Uops left as the heads' one-hot (dec_hd_of's l) from a count of 0 to 16,
// 0 read as 1 (a mask field's empty popcount, ccv_op_slots).
function automatic logic [DEC_NL-1:0] dec_ohc(input logic [4:0] n);
  logic [DEC_NL-1:0] l;
  l[0] = n <= 5'd1;
  for (int m = 1; m < DEC_NL - 1; m++) l[m] = n == 5'(m + 1);
  l[DEC_NL-1] = n >= 5'(DEC_NL);
  return l;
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

// A one-hot position through a table of pops (3 bits a position).
function automatic logic [2:0] dec_ap3(input logic [DEC_NP-1:0] p,
                                       input logic [DEC_NP*3-1:0] t);
  logic [2:0] r;
  r = '0;
  for (int q = 0; q < DEC_NP; q++) r = r | ({3{p[q]}} & t[q*3 +: 3]);
  return r;
endfunction

// A map of positions composed with a table of pops: the table's pop from
// each start position, through the map (DEC rev 81 (gamma)).
function automatic logic [DEC_NP*3-1:0] dec_apt(input logic [DEC_NP*DEC_NP-1:0] m,
                                                input logic [DEC_NP*3-1:0] t);
  logic [DEC_NP*3-1:0] r;
  for (int p = 0; p < DEC_NP; p++) r[p*3 +: 3] = dec_ap3(m[p*DEC_NP +: DEC_NP], t);
  return r;
endfunction

// Two maps of positions composed: m1's then m2's step from each start.
function automatic logic [DEC_NP*DEC_NP-1:0] dec_apm(input logic [DEC_NP*DEC_NP-1:0] m1,
                                                    input logic [DEC_NP*DEC_NP-1:0] m2);
  logic [DEC_NP*DEC_NP-1:0] r;
  for (int p = 0; p < DEC_NP; p++) r[p*DEC_NP +: DEC_NP] = dec_ap7(m1[p*DEC_NP +: DEC_NP], m2);
  return r;
endfunction

// A tier-1 slot's step map: its heads h0 and h1, offered (v0, v1), head
// 0's cursor (cu), f: head 0 is a standing flag's pair, gone before the
// walk (head 1 alone walks). Each head's step from each position q: a
// single's from the tables by its uops left, a pair's the pair's; then
// the slot's (head 0 then head 1) from each start p.
// dec_map_g is the same map with each head's pair bit given per lane q
// (p0v[q], p1v[q]: the steps from q read it) and the offer of head 0 per
// start p (v0v[p]), each equal to h0.pr, h1.pr and v0 (dec_map): so a
// caller can feed each group of lanes, or of starts, from its own copy
// (DEC rev 83: each pair bit drives 16 or fewer). The map's own pr0,
// pr1 and v0 stay h0.pr, h1.pr and v0.
function automatic dec_smo_t dec_map_g(input dec_ct_t ct, input dec_hd_t h0, input dec_hd_t h1,
                                       input logic [DEC_NP-1:0] p0v, input logic [DEC_NP-1:0] p1v,
                                       input logic v0, input logic [DEC_NP-1:0] v0v,
                                       input logic v1, input logic [3:0] cu, input logic f);
  localparam int NP = DEC_NP;
  localparam int NL = DEC_NL;
  dec_smo_t r;
  logic [NP*NP-1:0] t0, t1;          // each head's end from q, [q*7 +: 7]
  logic [NP-1:0]    k0, k1;          // it goes whole from q
  logic [NP*6-1:0]  n0, n1;          // it as it stays from q ({pair, uops left})
  logic [NP*4-1:0]  c0, c1;          // the cursor when it stays from q
  logic [NP-1:0]    g0, g1;          // it is placed in part from q
  logic [4:0] lbm;
  logic d0, d1;
  logic [NP-1:0] a, e;
  logic [NP-1:0] u1;                 // head 1 is placed in part from q (and does not go whole)
  r = '0;
  for (int q = 0; q < NP; q++) begin
    t0[q*NP +: NP] = '0;
    t1[q*NP +: NP] = '0;
    k0[q] = 1'b0;
    k1[q] = 1'b0;
    for (int l = 0; l < NL; l++) begin
      t0[q*NP +: NP] = t0[q*NP +: NP] | ({NP{h0.l[l]}} & ct.sx[(q*NL + l)*NP +: NP]);
      t1[q*NP +: NP] = t1[q*NP +: NP] | ({NP{h1.l[l]}} & ct.sx[(q*NL + l)*NP +: NP]);
      k0[q] = k0[q] | (h0.l[l] & ct.sok[q*NL + l]);
      k1[q] = k1[q] | (h1.l[l] & ct.sok[q*NL + l]);
    end
    // A single that stays from q: q's credits go, the rest stay.
    n0[q*6 +: 6] = '0;
    n1[q*6 +: 6] = '0;
    c0[q*4 +: 4] = '0;
    c1[q*4 +: 4] = '0;
    for (int m = 0; m < NP; m++) begin
      lbm = h0.lb - 5'(m);
      n0[q*6 +: 6] = n0[q*6 +: 6] | ({6{ct.cn[q*NP + m]}} & {1'b0, lbm});
      lbm = h1.lb - 5'(m);
      n1[q*6 +: 6] = n1[q*6 +: 6] | ({6{ct.cn[q*NP + m]}} & {1'b0, lbm});
      c0[q*4 +: 4] = c0[q*4 +: 4] | ({4{ct.cn[q*NP + m]}} & (cu + 4'(m)));
      c1[q*4 +: 4] = c1[q*4 +: 4] | ({4{ct.cn[q*NP + m]}} & 4'(m));
    end
    g0[q] = !ct.cn[q*NP];
    g1[q] = !ct.cn[q*NP];
    if (p0v[q]) begin
      t0[q*NP +: NP] = ct.px[q*NP +: NP];
      k0[q] = ct.pok[q];
      n0[q*6 +: 6] = {1'b1, h0.lb};
      c0[q*4 +: 4] = '0;
      g0[q] = 1'b0;
    end
    if (p1v[q]) begin
      t1[q*NP +: NP] = ct.px[q*NP +: NP];
      k1[q] = ct.pok[q];
      n1[q*6 +: 6] = {1'b1, h1.lb};
      c1[q*4 +: 4] = '0;
      g1[q] = 1'b0;
    end
  end
  u1 = g1 & ~k1;
  for (int p = 0; p < NP; p++) begin
    if (f) begin
      // Head 0 is the flag's pair, gone before the walk: head 1 alone.
      a = NP'(1) << p;
      d0 = 1'b1;
    end else begin
      a = v0v[p] ? t0[p*NP +: NP] : NP'(1) << p;
      d0 = v0v[p] && k0[p];
    end
    d1 = d0 && v1 && ((a & k1) != '0);
    e = (d0 && v1) ? dec_ap7(a, t1) : a;
    r.m.am[p*NP +: NP] = a;
    r.m.em[p*NP +: NP] = e;
    r.m.pp[p*3 +: 3] = {d1, d0 && !d1, !d0};
    if (!d0) begin
      r.o.cp[p*4 +: 4] = v0v[p] ? c0[p*4 +: 4] : cu;
      r.o.lp[p*6 +: 6] = n0[p*6 +: 6];
      r.o.pt[p] = v0v[p] && g0[p];
    end else begin
      // Head 1 stays from a's lane: a is one-hot (a head's end, or the
      // start; dec_slot_am1), so an and-or, not a chain of ifs.
      r.o.cp[p*4 +: 4] = '0;
      r.o.lp[p*6 +: 6] = '0;
      for (int q = 0; q < NP; q++) begin
        r.o.cp[p*4 +: 4] = r.o.cp[p*4 +: 4] | ({4{a[q]}} & c1[q*4 +: 4]);
        r.o.lp[p*6 +: 6] = r.o.lp[p*6 +: 6] | ({6{a[q]}} & n1[q*6 +: 6]);
      end
      if (!v1 || d1 || a == '0) begin
        r.o.cp[p*4 +: 4] = '0;
        r.o.lp[p*6 +: 6] = {p1v[p], h1.lb};
      end
      // Its part bit from a's lane alone (a one-hot): placed in part from
      // q and not whole there (d1 is a's k1), so neither d1 nor a's zero
      // test follows the and-or.
      r.o.pt[p] = v1 && ((a & u1) != '0);
    end
  end
  r.m.pr0 = h0.pr;
  r.m.pr1 = h1.pr;
  r.m.v0 = v0;
  r.m.cu = cu;
  dec_map_g = r;
endfunction
function automatic dec_smo_t dec_map(input dec_ct_t ct, input dec_hd_t h0, input dec_hd_t h1,
                                     input logic v0, input logic v1, input logic [3:0] cu,
                                     input logic f);
  dec_map = dec_map_g(ct, h0, h1, {DEC_NP{h0.pr}}, {DEC_NP{h1.pr}}, v0, {DEC_NP{v0}}, v1, cu, f);
endfunction

// The map of a slot that offers nothing (a remainder waiting, the clear).
function automatic dec_sm_t dec_sm_none(input logic [3:0] cu);
  dec_sm_t r;
  r = '0;
  for (int p = 0; p < DEC_NP; p++) begin
    r.em[p*DEC_NP + p] = 1'b1;
    r.am[p*DEC_NP + p] = 1'b1;
    r.pp[p*3] = 1'b1;
  end
  r.cu = cu;
  dec_sm_none = r;
endfunction

// One slot's picks from each start position (DEC rev 81 (gamma)): what
// dec_pick makes of its heads (not the fpl terms) when its walk starts at
// p, the hold aside, [p*W_PO + s*NHS + i]. The walk's start is one-hot, so
// dec_pick's terms for the slot are the table's row at the start.
function automatic logic [DEC_NP*DEC_W_PO-1:0] dec_pkt(input dec_sm_t m, input dec_ct_t ct,
                                                       input logic f);
  localparam int NP = DEC_NP;
  logic [DEC_NP*DEC_W_PO-1:0] r;
  logic [NP-1:0] st, sa, se, b, e, lo;
  logic g0, g1, pr, went, on;
  r = '0;
  for (int p = 0; p < NP; p++) begin
    st = NP'(1) << p;
    sa = m.am[p*NP +: NP];
    se = m.em[p*NP +: NP];
    g0 = !m.pp[p*3];
    g1 = m.pp[p*3 + 2];
    for (int s = 0; s < DEC_NO; s++) begin
      lo = (NP'(2) << s) - NP'(1);
      for (int i = 0; i < DEC_NHS; i++) begin
        b = (i == 0) ? st : sa;
        e = (i == 0) ? sa : se;
        pr = (i == 0) ? m.pr0 : m.pr1;
        went = (i == 0) ? g0 : g1;
        if (pr)
          on = !(i == 0 && f) && went && ((s + 2 < NP && e[s + 2]) || e[s + 1]);
        else
          on = !(i == 0 && f) && ct.cr[s] && (b & lo) != '0 && (e & ~lo) != '0;
        r[p*DEC_W_PO + s*DEC_NHS + i] = on;
      end
    end
  end
  return r;
endfunction

// A one-hot position through a table of picks, and a map composed with one.
function automatic logic [DEC_W_PO-1:0] dec_apk(input logic [DEC_NP-1:0] p,
                                                input logic [DEC_NP*DEC_W_PO-1:0] t);
  logic [DEC_W_PO-1:0] r;
  r = '0;
  for (int q = 0; q < DEC_NP; q++) r = r | ({DEC_W_PO{p[q]}} & t[q*DEC_W_PO +: DEC_W_PO]);
  return r;
endfunction
function automatic logic [DEC_NP*DEC_W_PO-1:0] dec_apkt(input logic [DEC_NP*DEC_NP-1:0] m,
                                                        input logic [DEC_NP*DEC_W_PO-1:0] t);
  logic [DEC_NP*DEC_W_PO-1:0] r;
  for (int p = 0; p < DEC_NP; p++) r[p*DEC_W_PO +: DEC_W_PO] = dec_apk(m[p*DEC_NP +: DEC_NP], t);
  return r;
endfunction

// The count of standing flags as dec_sel's start choice takes it: one-hot
// over 0-3 (4 as 0), from the pairs' own (both, one, none).
function automatic logic [3:0] dec_nfo(input logic [DEC_NT-1:0] fv);
  logic [2:0] fa, fb;
  logic [4:0] nfc;
  fa = {fv[0] && fv[1], fv[0] != fv[1], !(fv[0] || fv[1])};
  fb = {fv[2] && fv[3], fv[2] != fv[3], !(fv[2] || fv[3])};
  nfc[0] = fa[0] && fb[0];
  nfc[1] = (fa[0] && fb[1]) || (fa[1] && fb[0]);
  nfc[2] = (fa[0] && fb[2]) || (fa[1] && fb[1]) || (fa[2] && fb[0]);
  nfc[3] = (fa[1] && fb[2]) || (fa[2] && fb[1]);
  nfc[4] = fa[2] && fb[2];
  return {nfc[3:1], nfc[0] || nfc[4]};
endfunction

// Whether slot S's start lands on a position of a one-bit table (t: one
// bit a position) and no hold holds: the caller's own question of the
// start dec_sel makes (dec_slot's part placement), asked the gamma way
// (DEC rev 81): t composed through the maps of the slots before S, off the
// loop, then one lookup of each pointer case's first step. It repeats
// dec_sel's own terms (the synthesis shares them).
function automatic logic dec_sel_hit(input logic [1:0] ptr, input dec_ct_t ct,
                                     input logic [DEC_NT-1:0] fv,
                                     input logic [DEC_NT*DEC_NT-1:0] fvw,
                                     input logic [DEC_NT*DEC_W_SM-1:0] smv,
                                     input logic [DEC_NP-1:0] t, input int S);
  localparam int NP = DEC_NP;
  dec_sm_t sm [DEC_NT];
  logic [3:0] ptro;
  logic setn, hold, h;
  logic [2:0] fa, fb;
  logic [4:0] nfc;
  logic [NP-1:0] p0, t1, t2, w1;
  logic [NP-1:0] ws [DEC_NT];
  logic [3:0] nfk;
  ptro = 4'b0001 << ptr;
  for (int k = 0; k < DEC_NT; k++) sm[k] = smv[k*DEC_W_SM +: DEC_W_SM];
  setn = 1'b0;
  for (int k = 0; k < DEC_NT; k++)
    setn = setn | (ptro[k] && sm[k].v0 && !fv[k] && sm[k].pr0 && !ct.adj);
  fa = {fv[0] && fv[1], fv[0] != fv[1], !(fv[0] || fv[1])};
  fb = {fv[2] && fv[3], fv[2] != fv[3], !(fv[2] || fv[3])};
  nfc[0] = fa[0] && fb[0];
  nfc[1] = (fa[0] && fb[1]) || (fa[1] && fb[0]);
  nfc[2] = (fa[0] && fb[2]) || (fa[1] && fb[1]) || (fa[2] && fb[0]);
  nfc[3] = (fa[1] && fb[2]) || (fa[2] && fb[1]);
  nfc[4] = fa[2] && fb[2];
  hold = setn || (nfc & ct.gn) == '0;
  nfk = dec_nfo(fvw[S*DEC_NT +: DEC_NT]);
  p0 = '0;
  for (int n = 0; n < 4; n++) p0 = p0 | ({NP{nfk[n]}} & ct.ge[n*NP +: NP]);
  for (int k = 0; k < DEC_NT; k++) begin
    nfk = dec_nfo(fvw[k*DEC_NT +: DEC_NT]);
    ws[k] = '0;
    for (int n = 0; n < 4; n++) begin
      w1 = dec_ap7(ct.ge[n*NP +: NP], sm[k].em);
      ws[k] = ws[k] | ({NP{nfk[n]}} & w1);
    end
  end
  // t through the map of the slot before S (t1), and the one before that (t2).
  for (int p = 0; p < NP; p++) begin
    t1[p] = (sm[(S + 3) % 4].em[p*NP +: NP] & t) != '0;
  end
  for (int p = 0; p < NP; p++) begin
    t2[p] = (sm[(S + 2) % 4].em[p*NP +: NP] & t1) != '0;
  end
  h = (ptro[S] && (p0 & t) != '0) ||
      (ptro[(S + 3) % 4] && (ws[(S + 3) % 4] & t) != '0) ||
      (ptro[(S + 2) % 4] && (ws[(S + 2) % 4] & t1) != '0) ||
      (ptro[(S + 1) % 4] && (ws[(S + 1) % 4] & t2) != '0);
  return !hold && h;
endfunction

// The composition: the flags, each slot's start (the walk's start, past
// the flagged pairs, through the slots before it in pointer order), its
// pop. Each slot's first step is made from each of its four possible
// starts at once (ge[n]: the first n greedy pairs' end, from the credit
// tables, flops), and the count of standing flags (nf, from flops) chooses
// among them on that step (ws), as early as the step itself (EI-27 (1)).
// DEC rev 81 (gamma): the pop and the picks leave the walk's back end.
// Each slot's pop table (pp: its pop from each start position) is composed
// through the maps of the slots before it, off the loop (q1 = em[k-1] o
// pp[k], q2 = em[k-2] o q1), so the pop of the slot two or three past the
// pointer is one lookup of the first step's end (ws) in a precomputed
// table, not a composition then a lookup; past that lookup only the and-or
// of the precomputed one-hots is left: each pointer case's term under its
// control (the pointer, the hold: flops, or early), and the hold's
// constant, in one OR. The picks the same way (k0-k2, dec_pkt). The
// position (st) keeps its own walk: it goes to flops (ep), off the pop's
// path.
// fv: each slot's flag standing with its head 0 still there (flag && v0),
// made by the caller. A standing flag pops nothing (it goes, cleared, or it
// holds), so a receiver's copy then selects candidate 1 (pop 0 with the
// flag) and fv is the flag and candidate 1's v0, from the flops, not the
// select's (DEC rev 80 (3); the caller asserts fv == flag && v0).
// Each slot's first step from each of the four starts (ge[n]): w1v[(n*NT
// + k)*NP +: NP] = ge[n] through slot k's map. dec_sel's input, so a
// caller may make it before its select of the maps (dec_emit: per
// candidate, from the candidates' flops, then selected).
function automatic logic [4*DEC_NT*DEC_NP-1:0] dec_w1(input dec_ct_t ct,
                                                       input logic [DEC_NT*DEC_W_SM-1:0] smv);
  logic [4*DEC_NT*DEC_NP-1:0] r;
  dec_sm_t sm;
  for (int k = 0; k < DEC_NT; k++) begin
    sm = smv[k*DEC_W_SM +: DEC_W_SM];
    for (int n = 0; n < 4; n++)
      r[(n*DEC_NT + k)*DEC_NP +: DEC_NP] = dec_ap7(ct.ge[n*DEC_NP +: DEC_NP], sm.em);
  end
  return r;
endfunction

function automatic dec_sel_t dec_sel(input logic [1:0] ptr, input dec_ct_t ct,
                                     input logic [DEC_NT-1:0] fv,
                                     input logic [3*DEC_NT*DEC_NT-1:0] fvw,
                                     input logic [DEC_NT*DEC_NT-1:0] older,
                                     input logic [DEC_NT*DEC_W_SM-1:0] smv,
                                     input logic [4*DEC_NT*DEC_NP-1:0] w1v);
  localparam int NP = DEC_NP;
  dec_sel_t r;
  dec_sm_t sm [DEC_NT];
  logic [DEC_NT-1:0] fl0;
  logic [3:0] ptro;
  logic setn, hold;
  logic [2:0] fa, fb;                // flags 0-1, 2-3: {both, one, none}
  logic [4:0] nfc;                   // the count of standing flags, one-hot
  logic [3:0] nfk [DEC_NT];          // nfc, 4 as 0, from slot k's copy of fv (fvw)
  logic [3:0] nfp [DEC_NT];          // the same from the picks' copies (fvw's upper half)
  logic [NP-1:0] wsp [DEC_NT];       // ws, p0k from those: the picks' own
  logic [3:0] nfx [DEC_NT];          // the same from the rank count's copies (fvw's third set)
  logic [NP-1:0] wsx [DEC_NT];       // ws from those: the pops' lookups' own
  logic [NP-1:0] p0p [DEC_NT];
  logic [DEC_NT-1:0] fpl;
  logic [1:0] rk [DEC_NT];
  logic [DEC_NT-1:0] ao;              // the flags older than t
  logic [2:0] ra, rb;
  logic [4:0] rc;                    // their count, one-hot
  logic [NP*NP-1:0] m2 [DEC_NT];
  logic [NP-1:0] w1 [4][DEC_NT];
  logic [NP-1:0] ws [DEC_NT];        // w1 of the start nf chose
  logic [NP*3-1:0] q1 [DEC_NT];      // em[k-1] o pp[k]: slot k's pop from a start before k-1
  logic [NP*3-1:0] q2 [DEC_NT];      // em[k-2] o q1[k]: from a start before k-2
  logic [2:0] pc [4];                // slot k's pop for pointer case c
  logic [DEC_NP*DEC_W_PO-1:0] k0 [DEC_NT];  // slot k's picks from each start (dec_pkt)
  logic [DEC_NP*DEC_W_PO-1:0] k1 [DEC_NT];  // em[k-1] o k0[k]
  logic [DEC_NP*DEC_W_PO-1:0] k2 [DEC_NT];  // m2[k-1] o k0[k] (em[k-2] o k1[k])
  logic [DEC_W_PO-1:0] kc [4];       // slot k's picks for pointer case c
  logic [DEC_W_PO-1:0] ko;
  logic [NP-1:0] st [DEC_NT];
  logic [NP*NP-1:0] a1 [DEC_NT];     // em[k-1] o am[k], and o em[k-2] (a2): head 0's end
  logic [NP*NP-1:0] a2 [DEC_NT];
  logic [NP*NP-1:0] e2 [DEC_NT];     // em[k-2] o m2[k]: head 1's end from a start before k-2
  logic [NP-1:0] sa [DEC_NT];
  logic [NP-1:0] se [DEC_NT];
  logic [2:0] hc;                    // the pop under a hold
  logic [2:0] po [DEC_NT];
  logic [NP-1:0] p0k [DEC_NT];       // the start (nf's choice of ge), slot k's copy
  dec_es_t es;
  r = '0;
  ptro = 4'b0001 << ptr;
  for (int k = 0; k < DEC_NT; k++) begin
    sm[k] = smv[k*DEC_W_SM +: DEC_W_SM];
    fl0[k] = fv[k];
  end
  setn = 1'b0;
  for (int k = 0; k < DEC_NT; k++) begin
    r.sn[k] = sm[k].v0 && !fl0[k] && sm[k].pr0 && !ct.adj;
    setn = setn | (ptro[k] && r.sn[k]);
  end
  r.older = older;
  r.flag = fl0;
  if (setn) begin
    for (int t = 0; t < DEC_NT; t++) begin
      r.older[t*DEC_NT + 32'(ptr)] = fl0[t];
      r.older[32'(ptr)*DEC_NT + t] = 1'b0;
    end
    r.flag[ptr] = 1'b1;
  end
  // The count one-hot from the two pairs' own (none, one, both), not an
  // adder then a compare; 4 walks from ge[0], as the count's low bits
  // would (a hold: no pop). gn is a thermometer, so gn[count] is the
  // one-hot's AND-OR with it.
  fa = {fl0[0] && fl0[1], fl0[0] != fl0[1], !(fl0[0] || fl0[1])};
  fb = {fl0[2] && fl0[3], fl0[2] != fl0[3], !(fl0[2] || fl0[3])};
  nfc[0] = fa[0] && fb[0];
  nfc[1] = (fa[0] && fb[1]) || (fa[1] && fb[0]);
  nfc[2] = (fa[0] && fb[2]) || (fa[1] && fb[1]) || (fa[2] && fb[0]);
  nfc[3] = (fa[1] && fb[2]) || (fa[2] && fb[1]);
  nfc[4] = fa[2] && fb[2];
  r.hn = (nfc & ct.gn) == '0;
  hold = setn || r.hn;
  // rk: the flags older than t, as a one-hot count from the pairs' own
  // (both, one, none), not an adder (rk is 2 bits: 4 wraps to 0); fpl its
  // and-or with gn.
  // Each t's count from its own copy of fv (fvw's third set), so fv's
  // fanout is not on the count's path to fpl.
  for (int t = 0; t < DEC_NT; t++) begin
    for (int u = 0; u < DEC_NT; u++) ao[u] = fvw[(2*DEC_NT + t)*DEC_NT + u] && older[u*DEC_NT + t];
    ra = {ao[0] && ao[1], ao[0] != ao[1], !(ao[0] || ao[1])};
    rb = {ao[2] && ao[3], ao[2] != ao[3], !(ao[2] || ao[3])};
    rc[0] = ra[0] && rb[0];
    rc[1] = (ra[0] && rb[1]) || (ra[1] && rb[0]);
    rc[2] = (ra[0] && rb[2]) || (ra[1] && rb[1]) || (ra[2] && rb[0]);
    rc[3] = (ra[1] && rb[2]) || (ra[2] && rb[1]);
    rc[4] = ra[2] && rb[2];
    rk[t] = {rc[2] || rc[3], rc[1] || rc[3]};
    fpl[t] = fvw[(2*DEC_NT + t)*DEC_NT + t] && ((rc[0] && ct.gn[1]) || (rc[1] && ct.gn[2]) || (rc[2] && ct.gn[3]) ||
                        (rc[3] && ct.gn[4]) || (rc[4] && ct.gn[1]));
  end
  r.flag = r.flag & ~fpl;
  for (int k = 0; k < DEC_NT; k++)
    for (int p = 0; p < NP; p++)
      m2[k][p*NP +: NP] = dec_ap7(sm[(k + DEC_NT - 1) % DEC_NT].em[p*NP +: NP], sm[k].em);
  // Each slot's first step from all four starts (ge: flops), then nf's
  // choice of start (nfo, from flops) on w1, as early as w1 itself is.
  // Each slot's terms take nf from its own copy of fv (fvw: the caller's,
  // each from other flops, so each copy's count is its own logic and nf's
  // fanout splits four ways): its start (p0k) and its first step (ws); the
  // picks' lookups the same from a second set of copies (p0p, wsp), so
  // each start's fanout splits between the pops and the picks.
  for (int n = 0; n < 4; n++)
    for (int k = 0; k < DEC_NT; k++) w1[n][k] = w1v[(n*DEC_NT + k)*NP +: NP];
  for (int k = 0; k < DEC_NT; k++) begin
    nfk[k] = dec_nfo(fvw[k*DEC_NT +: DEC_NT]);
    p0k[k] = '0;
    ws[k] = '0;
    nfp[k] = dec_nfo(fvw[(DEC_NT + k)*DEC_NT +: DEC_NT]);
    p0p[k] = '0;
    wsp[k] = '0;
    nfx[k] = dec_nfo(fvw[(2*DEC_NT + k)*DEC_NT +: DEC_NT]);
    wsx[k] = '0;
    for (int n = 0; n < 4; n++) wsx[k] = wsx[k] | ({NP{nfx[k][n]}} & w1[n][k]);
    for (int n = 0; n < 4; n++) begin
      p0k[k] = p0k[k] | ({NP{nfk[k][n]}} & ct.ge[n*NP +: NP]);
      ws[k] = ws[k] | ({NP{nfk[k][n]}} & w1[n][k]);
      p0p[k] = p0p[k] | ({NP{nfp[k][n]}} & ct.ge[n*NP +: NP]);
      wsp[k] = wsp[k] | ({NP{nfp[k][n]}} & w1[n][k]);
    end
  end
  for (int k = 0; k < DEC_NT; k++)
    q1[k] = dec_apt(sm[(k + 3) % 4].em, sm[k].pp);
  for (int k = 0; k < DEC_NT; k++)
    q2[k] = dec_apt(sm[(k + 2) % 4].em, q1[k]);
  for (int k = 0; k < DEC_NT; k++) begin
    // Without the flag's mask (head 0 of a standing flag's slot is never
    // picked): a mask on head 0's bits of every row, so it commutes with
    // the compositions and goes on after the lookup (fl0 off the tables).
    // k2 through m2[k-1] (em[k-2] then em[k-1]), beside k1, not after it.
    k0[k] = dec_pkt(sm[k], ct, 1'b0);
    k1[k] = dec_apkt(sm[(k + 3) % 4].em, k0[k]);
    k2[k] = dec_apkt(m2[(k + 3) % 4], k0[k]);
  end
  for (int k = 0; k < DEC_NT; k++) begin
    st[k] = ({NP{ptro[k]}} & p0k[k]) |
            ({NP{ptro[(k + 3) % 4]}} & ws[(k + 3) % 4]) |
            ({NP{ptro[(k + 2) % 4]}} & dec_ap7(ws[(k + 2) % 4], sm[(k + 3) % 4].em)) |
            ({NP{ptro[(k + 1) % 4]}} & dec_ap7(ws[(k + 1) % 4], m2[(k + 3) % 4]));
    // Its heads' ends the same way, from tables composed off the loop: one
    // lookup of each pointer case's start, not st then a lookup.
    a1[k] = dec_apm(sm[(k + 3) % 4].em, sm[k].am);
    a2[k] = dec_apm(sm[(k + 2) % 4].em, a1[k]);
    e2[k] = dec_apm(sm[(k + 2) % 4].em, m2[k]);
    sa[k] = ({NP{ptro[k]}} & dec_ap7(p0k[k], sm[k].am)) |
            ({NP{ptro[(k + 3) % 4]}} & dec_ap7(ws[(k + 3) % 4], sm[k].am)) |
            ({NP{ptro[(k + 2) % 4]}} & dec_ap7(ws[(k + 2) % 4], a1[k])) |
            ({NP{ptro[(k + 1) % 4]}} & dec_ap7(ws[(k + 1) % 4], a2[k]));
    se[k] = ({NP{ptro[k]}} & dec_ap7(p0k[k], sm[k].em)) |
            ({NP{ptro[(k + 3) % 4]}} & dec_ap7(ws[(k + 3) % 4], sm[k].em)) |
            ({NP{ptro[(k + 2) % 4]}} & dec_ap7(ws[(k + 2) % 4], m2[k])) |
            ({NP{ptro[(k + 1) % 4]}} & dec_ap7(ws[(k + 1) % 4], e2[k]));
    // Case c: the pointer c slots before k (c = 0: k itself).
    pc[0] = dec_ap3(p0k[k], sm[k].pp);
    pc[1] = dec_ap3(p0k[k], q1[k]);
    pc[2] = dec_ap3(wsx[(k + 2) % 4], q1[k]);
    pc[3] = dec_ap3(wsx[(k + 1) % 4], q2[k]);
    for (int c = 0; c < 4; c++) r.pc[k*12 + c*3 +: 3] = pc[c];
    // The hold chooses last (its count is the latest of the controls): the
    // walk's pop, or the hold's.
    hc = {1'b0, fpl[k], !fpl[k]};
    po[k] = '0;
    for (int c = 0; c < 4; c++)
      po[k] = po[k] | ({3{ptro[(k + 4 - c) % 4]}} & pc[c]);
    po[k] = hold ? hc : po[k];
    // The picks the same way: each case's row, under its control.
    kc[0] = dec_apk(p0p[k], k0[k]);
    kc[1] = dec_apk(p0p[k], k1[k]);
    kc[2] = dec_apk(wsp[(k + 2) % 4], k1[k]);
    kc[3] = dec_apk(wsp[(k + 1) % 4], k2[k]);
    ko = '0;
    for (int c = 0; c < 4; c++)
      ko = ko | ({DEC_W_PO{ptro[(k + 4 - c) % 4]}} & kc[c]);
    for (int s2 = 0; s2 < DEC_NO; s2++) ko[s2*DEC_NHS] = ko[s2*DEC_NHS] && !fl0[k];
    for (int s2 = 0; s2 < DEC_NO; s2++)
      for (int i = 0; i < DEC_NHS; i++)
        r.poh[(s2*DEC_NT + k)*DEC_NHS + i] = ko[s2*DEC_NHS + i];
    r.pop[k*3 +: 3] = po[k];
    r.st[k*NP +: NP] = st[k];
  end
  r.hold = hold;
  r.fpl = fpl;
  r.ep.hold = hold;
  r.ep.fpl = fpl;
  for (int k = 0; k < DEC_NT; k++) begin
    r.ep.rk[k*2 +: 2] = rk[k];
    es.st = st[k];
    es.sa = sa[k];                   // dec_ap7(st[k], sm[k].am)
    es.se = se[k];                   // dec_ap7(st[k], sm[k].em)
    es.pr0 = sm[k].pr0;
    es.pr1 = sm[k].pr1;
    es.g0 = !po[k][0];
    es.g1 = po[k][2];
    es.f = fl0[k];
    es.cu = sm[k].cu;
    r.ep.es[k*DEC_W_ES +: DEC_W_ES] = es;
  end
  dec_sel = r;
endfunction

// The hold from dec_sel's parts and a pointer (dec_sel's hold at the same
// pointer): the caller gates the picks (poh) with it, a copy a slot.
function automatic logic dec_hold(input dec_sel_t sl, input logic [1:0] ptr);
  logic [3:0] ptro;
  ptro = 4'b0001 << ptr;
  return (ptro & sl.sn) != '0 || sl.hn;
endfunction

// The flags after, the same way (dec_sel's r.flag at the same pointer; fv
// is dec_sel's own input).
function automatic logic [DEC_NT-1:0] dec_flv(input dec_sel_t sl, input logic [1:0] ptr,
                                              input logic [DEC_NT-1:0] fv);
  logic [3:0] ptro;
  ptro = 4'b0001 << ptr;
  return (fv | ({DEC_NT{(ptro & sl.sn) != '0}} & ptro)) & ~sl.fpl;
endfunction

// The pops again from dec_sel's pointer-free parts and a pointer: a caller
// with copies of the pointer (each its own flop) gets a pop whose last
// gates are its own, so a pop's fanout to its copies splits (DEC rev 81
// (gamma); equal to dec_sel's pop at the same pointer).
function automatic logic [DEC_NT*3-1:0] dec_pov(input dec_sel_t sl, input logic [1:0] ptr);
  logic [3:0] ptro;
  logic hold;
  logic [2:0] po;
  logic [DEC_NT*3-1:0] r;
  ptro = 4'b0001 << ptr;
  hold = (ptro & sl.sn) != '0 || sl.hn;
  for (int k = 0; k < DEC_NT; k++) begin
    po = '0;
    for (int c = 0; c < 4; c++)
      po = po | ({3{ptro[(k + 4 - c) % 4]}} & sl.pc[k*12 + c*3 +: 3]);
    r[k*3 +: 3] = hold ? {1'b0, sl.fpl[k], !sl.fpl[k]} : po;
  end
  return r;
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
