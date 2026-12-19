//===-- dec_sel.svh - DEC's selection, one function for every copy ---------===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (FA, revs 62-70):
//       (6) the selection, duplicated; D10, D11 (4)-(5), D12 (5)-(8) its rule.
// Model: sim/dec/dec_core.cpp, select() under CCV_DEC_SEL=rr (the default;
//       the RTL has no oldest form).
//
// dec_sel is sel_fn (D13 (6)): dec_emit calls it for its selection flops,
// each dec_slot for its own pop and cursor, so the copies are one function
// and agree by construction (dec_emit asserts it). It is included inside
// each module that calls it, after dec_types.svh, as dec_fn.svh is.
//
// ITS INPUTS, at X2 (t+2; D13 (12)), each a flop or a flop's short form:
//   ptr    the pointer's tier-1 slot (dec_emit's, a kept copy);
//   cred   the output slots E will hold a credit on at t+3 (dec_emit's);
//   flag   each tier-1 slot's pair-wait flag (D12 (5)), and older[a*4+b],
//          flag a set before flag b (dec_emit's);
//   kx     the kill's clear takes the tier-1 slot this cycle (dec_slot's);
//   qs     each tier-1 slot's queue head state (dec_slot's flops, dec_qs_t):
//          its unselected entries' count, each one's uops and pair bit,
//          and head 0's cursor (its uops already selected);
//   xn     each tier-1 slot's x_new (dec_xn_t): X1's instructions, written
//          at this cycle's end and offered now (the bypass, D10 (1)).
// ITS OUTPUT, dec_sel_t: per output slot the pick (which tier-1 slot, which
// head, which sibling); per tier-1 slot how many instructions it finishes
// (its pop) and its next cursor; the flags after.
//
// THE RULE (select()). The tier-1 slots go in pointer order. A flag whose
// slot offers nothing (a kill took its pair: a tier-1 slot holds one warp,
// so the clear empties it) is gone. When the pointer's slot offers a pair
// first and no two consecutive output slots hold a credit, that slot is
// flagged. While a flag is set nothing else goes: the flagged pairs go,
// older first, each on the first two consecutive credited slots past the
// last placed, until one cannot. Then each slot in order places its
// instructions: a pair whole on two consecutive credited slots (else the
// slot stops), any other uop by uop on the next credited slots (a crack
// may go in part: its cursor keeps its place; the slot stops).
// Placement is ascending and never goes back: a pair may skip a credited
// slot, which then goes unused this cycle.
//===----------------------------------------------------------------------===//
`ifndef DEC_SEL_SVH
`define DEC_SEL_SVH

/* verilator lint_off UNUSEDPARAM */
localparam int DEC_NT  = ccv_params_pkg::CCV_TIER1_WARPS;   // tier-1 slots (4)
localparam int DEC_NO  = ccv_prov_pkg::CCV_DECODE_WIDTH;    // output slots (6)
localparam int DEC_NHS = 6;                                 // heads offered a slot
/* verilator lint_on UNUSEDPARAM */

// A tier-1 slot's queue head state (D13 (6): head counts, pair bits, the
// cursor): dec_slot's flops, the selection's view after its last pop.
typedef struct packed {
  logic [2:0]  cnt;        // unselected entries, 0 to 6 (6: six or more)
  logic [3:0]  cur;        // head 0's uops already selected
  logic [5:0]  pr;         // head i is a pair
  logic [29:0] n;          // head i's uops, 1 to 16, at [5*i +: 5]
} dec_qs_t;

// A tier-1 slot's x_new (D13 (6), (12)): X1's registers, written to the
// queue at this cycle's end and offered now (D10 (1)'s bypass), decoder 0
// (channel slot 2s) first.
typedef struct packed {
  logic       r;           // a receiver holds an instruction (X1's next; dec_emit's busy)
  logic [1:0] v;           // decoder j's instruction is written and kept
  logic [1:0] pr;          // and is a pair
  logic [9:0] n;           // and its uops, at [5*j +: 5]
} dec_xn_t;

// One output slot's pick.
typedef struct packed {
  logic       v;
  logic [1:0] k;           // the tier-1 slot
  logic [2:0] i;           // its head
  logic [3:0] j;           // the sibling (its uop index in the instruction)
} dec_pick_t;

localparam int DEC_W_QS = $bits(dec_qs_t);
localparam int DEC_W_XN = $bits(dec_xn_t);
localparam int DEC_W_PICK = $bits(dec_pick_t);

typedef struct packed {
  logic [DEC_NO*DEC_W_PICK-1:0] pick;   // output slot s at [s*W +: W]
  logic [DEC_NT*3-1:0]          pop;    // tier-1 slot k's finished instructions
  logic [DEC_NT*4-1:0]          cur;    // and its next cursor
  logic [DEC_NT-1:0]            flag;   // the flags after
  logic [DEC_NT*DEC_NT-1:0]     older;  // older[a*NT+b]: flag a set before b
} dec_sel_t;

function automatic dec_sel_t dec_sel(input logic [1:0] ptr, input logic [DEC_NO-1:0] cred,
                                     input logic [DEC_NT-1:0] flag,
                                     input logic [DEC_NT*DEC_NT-1:0] older,
                                     input logic [DEC_NT-1:0] kx,
                                     input logic [DEC_NT*DEC_W_QS-1:0] qsv,
                                     input logic [DEC_NT*DEC_W_XN-1:0] xnv);
  dec_sel_t r;
  dec_qs_t qs;
  /* verilator lint_off UNUSEDSIGNAL */
  dec_xn_t xn;                       // r is dec_emit's busy, not the rule's
  /* verilator lint_on UNUSEDSIGNAL */
  dec_qs_t hs;
  dec_qs_t hv [DEC_NT];              // each slot's heads: the queue's, then x_new
  logic [DEC_NT-1:0] fl0;            // the flags before any goes (their ranks)
  logic [3:0] tot;
  logic [2:0] nn;
  logic [DEC_NO-1:0] rem;            // credited, unused, past the last placed
  logic [DEC_NT-1:0] fl;
  logic [DEC_NT*DEC_NT-1:0] old;
  logic [2:0] h [DEC_NT];            // each slot's instructions finished
  logic [3:0] c [DEC_NT];            // and its cursor
  logic adj, hold, stop, placed;
  logic [2:0] rank;
  logic [1:0] k;
  logic [4:0] left;
  int a;
  r = '0;
  rem = cred;
  old = older;
  hold = 1'b0;
  // Each slot's heads: the queue's unselected entries, then X1's new ones
  // (the bypass), six at most; none at the clear that takes the slot (a
  // tier-1 slot holds one warp).
  for (int t = 0; t < DEC_NT; t++) begin
    qs = qsv[t*DEC_W_QS +: DEC_W_QS];
    xn = xnv[t*DEC_W_XN +: DEC_W_XN];
    hs = qs;
    nn = 3'(xn.v[0]) + 3'(xn.v[1]);
    for (int i = 0; i < DEC_NHS; i++) begin
      if (3'(i) == qs.cnt) begin
        hs.pr[i] = xn.v[0] ? xn.pr[0] : xn.pr[1];
        hs.n[5*i +: 5] = xn.v[0] ? xn.n[4:0] : xn.n[9:5];
      end else if (3'(i) == qs.cnt + 3'd1) begin
        hs.pr[i] = xn.pr[1];
        hs.n[5*i +: 5] = xn.n[9:5];
      end
    end
    tot = 4'(qs.cnt) + 4'(nn);
    hs.cnt = kx[t] ? 3'd0 : (tot > 4'd6) ? 3'd6 : 3'(tot);
    hv[t] = hs;
  end
  for (int t = 0; t < DEC_NT; t++) begin
    hs = hv[t];
    fl[t] = flag[t] && hs.cnt != '0;
    h[t] = '0;
    c[t] = hs.cur;
  end
  adj = 1'b0;
  for (int s = 0; s + 1 < DEC_NO; s++) adj = adj | (cred[s] & cred[s + 1]);

  // The pointer's slot offers a pair first, and no two consecutive output
  // slots hold a credit: it is flagged, the youngest flag.
  hs = hv[ptr];
  if (hs.cnt != '0 && !fl[ptr] && hs.pr[0] && hs.cur == '0 && !adj) begin
    for (int t = 0; t < DEC_NT; t++) begin
      old[t*DEC_NT + ptr] = fl[t];
      old[ptr*DEC_NT + t] = 1'b0;
    end
    fl[ptr] = 1'b1;
  end

  // The flagged pairs, older first, until one finds no two consecutive
  // credited slots. A flag's rank is how many flags are older than it,
  // counted before any goes.
  fl0 = fl;
  for (int q = 0; q < DEC_NT; q++) begin
    for (int t = 0; t < DEC_NT; t++) begin
      rank = '0;
      for (int u = 0; u < DEC_NT; u++) rank = rank + 3'(fl0[u] && old[u*DEC_NT + t]);
      if (fl0[t] && rank == 3'(q) && !hold) begin
        a = -1;
        for (int s = DEC_NO - 2; s >= 0; s--) if (rem[s] && rem[s + 1]) a = s;
        if (a < 0) hold = 1'b1;
        else begin
          r.pick[a*DEC_W_PICK +: DEC_W_PICK] = {1'b1, 2'(t), 3'd0, 4'd0};
          r.pick[(a+1)*DEC_W_PICK +: DEC_W_PICK] = {1'b1, 2'(t), 3'd0, 4'd1};
          for (int s = 0; s < DEC_NO; s++) if (s <= a + 1) rem[s] = 1'b0;
          fl[t] = 1'b0;
          h[t] = 3'd1;
          c[t] = '0;
        end
      end
    end
  end

  // Each slot in pointer order.
  for (int o = 0; o < DEC_NT; o++) begin
    k = ptr + o[1:0];
    hs = hv[k];
    stop = hold;
    for (int i = 0; i < DEC_NHS; i++) begin
      if (!stop && 3'(i) < hs.cnt && 3'(i) >= h[k]) begin
        if (hs.pr[i]) begin
          a = -1;
          for (int s = DEC_NO - 2; s >= 0; s--) if (rem[s] && rem[s + 1]) a = s;
          if (a < 0) stop = 1'b1;
          else begin
            r.pick[a*DEC_W_PICK +: DEC_W_PICK] = {1'b1, k, 3'(i), 4'd0};
            r.pick[(a+1)*DEC_W_PICK +: DEC_W_PICK] = {1'b1, k, 3'(i), 4'd1};
            for (int s = 0; s < DEC_NO; s++) if (s <= a + 1) rem[s] = 1'b0;
            h[k] = h[k] + 3'd1;
            c[k] = '0;
          end
        end else begin
          // Its uops, one on each next credited slot.
          left = hs.n[5*i +: 5] - ((i == 0) ? {1'b0, c[k]} : 5'd0);
          if (i != 0) c[k] = '0;
          for (int s = 0; s < DEC_NO; s++) begin
            placed = rem[s] && left != '0;
            if (placed) begin
              r.pick[s*DEC_W_PICK +: DEC_W_PICK] = {1'b1, k, 3'(i), c[k]};
              c[k] = c[k] + 4'd1;
              left = left - 5'd1;
              for (int u = 0; u < DEC_NO; u++) if (u <= s) rem[u] = 1'b0;
            end
          end
          if (left == '0) begin
            h[k] = h[k] + 3'd1;
            c[k] = '0;
          end else stop = 1'b1;
        end
      end
    end
  end

  for (int t = 0; t < DEC_NT; t++) begin
    r.pop[t*3 +: 3] = h[t];
    r.cur[t*4 +: 4] = c[t];
  end
  r.flag = fl;
  r.older = old;
  dec_sel = r;
endfunction

`endif // DEC_SEL_SVH
