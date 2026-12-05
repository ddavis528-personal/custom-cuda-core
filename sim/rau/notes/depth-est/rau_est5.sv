// Depth estimates for module-split.md section 2's untimed structures (WI;
// not design RTL). Each module is the combinational cone between flops.

// The ooe_alloc arbiter (proposal B): free > restore-activate (with its syu
// restore granted) > restore-allocate > launch, lowest context first; the
// last two arrive as the free-slot order's one-hot picks.
module est_alloc_arb (input logic [31:0] free_pend, act_pend, ralloc_pick, launch_pick,
                      input logic credit, syu_free_for_restore,
                      output logic [31:0] win, output logic [1:0] op, output logic valid);
  always_comb begin
    win = '0; op = '0; valid = 1'b0;
    if (credit) begin
      if (|free_pend) begin win = free_pend & (~free_pend + 32'd1); op = 2'd0; valid = 1'b1; end
      else if (|act_pend && syu_free_for_restore) begin win = act_pend & (~act_pend + 32'd1); op = 2'd3; valid = 1'b1; end
      else if (|ralloc_pick) begin win = ralloc_pick; op = 2'd2; valid = 1'b1; end
      else if (|launch_pick) begin win = launch_pick; op = 2'd1; valid = 1'b1; end
    end
  end
endmodule

// The free-slot order, as two levels: the oldest CTA slot holding a
// candidate (the age matrix), then the lowest warp_in_cta in it.
module est_slot_order (input logic [31:0] cand, input logic [32*3-1:0] cta_of, input logic [32*5-1:0] wic,
                       input logic [63:0] older,   // older[a*8+b]: slot a admitted before b
                       output logic [31:0] pick);
  logic [7:0] has, oldest;
  logic [31:0] in_slot;
  always_comb begin
    has = '0;
    for (int i = 0; i < 32; i++) if (cand[i]) has[cta_of[i*3 +: 3]] = 1'b1;
    for (int a = 0; a < 8; a++) begin
      oldest[a] = has[a];
      for (int b = 0; b < 8; b++) if (b != a && has[b] && older[b*8+a]) oldest[a] = 1'b0;
    end
    for (int i = 0; i < 32; i++) in_slot[i] = cand[i] & oldest[cta_of[i*3 +: 3]];
    for (int i = 0; i < 32; i++) begin
      pick[i] = in_slot[i];
      for (int j = 0; j < 32; j++) if (j != i && in_slot[j] && wic[j*5 +: 5] < wic[i*5 +: 5]) pick[i] = 1'b0;
    end
  end
endmodule

// The ready order's next state: a collapsing queue of 32 contexts; one
// leaves (a match anywhere), up to two join at the tail, lowest first.
module est_ready_q (input logic [32*5-1:0] q, input logic [5:0] cnt,
                    input logic leave, input logic [4:0] leave_ctx,
                    input logic [1:0] join_n, input logic [4:0] j0, j1,
                    output logic [32*5-1:0] q_n, output logic [5:0] cnt_n);
  logic [31:0] hit, at_or_past;
  logic [5:0] base;
  always_comb begin
    for (int k = 0; k < 32; k++) hit[k] = leave && 6'(k) < cnt && q[k*5 +: 5] == leave_ctx;
    at_or_past[0] = hit[0];
    for (int k = 1; k < 32; k++) at_or_past[k] = at_or_past[k-1] | hit[k];
    base = cnt - 6'(|hit);
    for (int k = 0; k < 32; k++) begin
      q_n[k*5 +: 5] = (at_or_past[k] && k < 31) ? q[(k < 31 ? k+1 : 31)*5 +: 5] : q[k*5 +: 5];
      if (join_n != 0 && 6'(k) == base) q_n[k*5 +: 5] = j0;
      if (join_n == 2 && 6'(k) == base + 6'd1) q_n[k*5 +: 5] = j1;
    end
    cnt_n = base + 6'(join_n);
  end
endmodule

// Demotion's shared conditions, the place-map side: free places (31-bit
// popcount) above the reserved count; the migration cap; P on the
// registered status; the command credits; occmo3's count compare.
module est_demote_ok (input logic [30:0] place_free, input logic [4:0] reserved,
                      input logic [2:0] migs, mig_max, input logic [15:0] retired, P,
                      input logic restored, credits_ok, killing,
                      input logic [5:0] unexited, input logic [5:0] occ_lim,
                      output logic ok);
  logic [4:0] pop;
  always_comb begin
    pop = '0;
    for (int i = 0; i < 31; i++) pop = pop + 5'(place_free[i]);
    ok = !killing && credits_ok && pop > reserved && migs < mig_max &&
         (!restored || retired >= P) && unexited > occ_lim;
  end
endmodule

// The fallback count and its fire compare.
module est_fallback (input logic [15:0] cnt, thr, input logic waiter, all_held, killing,
                     output logic [15:0] cnt_n, output logic fire);
  always_comb begin
    cnt_n = (waiter && all_held && !killing && cnt != 16'hffff) ? cnt + 16'd1 : cnt;
    fire = thr != 0 && cnt >= thr;
  end
endmodule

// The tier-1 rank update: a slot frees (every rank above falls) and one
// takes rank n.
module est_rank (input logic [7:0] rank, input logic [3:0] valid, input logic rel, input logic [1:0] rel_t,
                 input logic take, input logic [1:0] take_t, output logic [7:0] rank_n);
  logic [1:0] r [4];
  logic [2:0] n;
  always_comb begin
    n = 3'(valid[0]) + 3'(valid[1]) + 3'(valid[2]) + 3'(valid[3]) - 3'(rel);
    for (int t = 0; t < 4; t++) begin
      r[t] = rank[t*2 +: 2];
      if (rel && valid[t] && r[t] > rank[rel_t*2 +: 2]) r[t] = r[t] - 2'd1;
      if (take && 2'(t) == take_t) r[t] = n[1:0];
      rank_n[t*2 +: 2] = r[t];
    end
  end
endmodule

// The syu_alloc arbiter: demote > free (lowest slot) > restore > alloc.
module est_syu_arb (input logic demote, input logic [7:0] free_pend, input logic [31:0] act_pend,
                    input logic alloc_pend, credit,
                    output logic [1:0] op, output logic [7:0] free_win, output logic [31:0] act_win, output logic valid);
  always_comb begin
    op = '0; free_win = '0; act_win = '0; valid = credit;
    if (!credit) valid = 1'b0;
    else if (demote) op = 2'd2;
    else if (|free_pend) begin op = 2'd0; free_win = free_pend & (~free_pend + 8'd1); end
    else if (|act_pend) begin op = 2'd3; act_win = act_pend & (~act_pend + 32'd1); end
    else if (alloc_pend) op = 2'd1;
    else valid = 1'b0;
  end
endmodule

// v2s: the restructures for the three over 25.
// Free-slot order: whole-CTA admission gives a CTA's contexts its
// warp_in_cta in ascending context order (Core::admit), so the lowest
// warp_in_cta in the oldest slot is its lowest candidate context.
module est_slot_order2 (input logic [31:0] cand, input logic [32*3-1:0] cta_of,
                        input logic [63:0] older, output logic [31:0] pick);
  logic [7:0] has, oldest;
  logic [31:0] in_slot;
  always_comb begin
    has = '0;
    for (int i = 0; i < 32; i++) if (cand[i]) has[cta_of[i*3 +: 3]] = 1'b1;
    for (int a = 0; a < 8; a++) begin
      oldest[a] = has[a];
      for (int b = 0; b < 8; b++) if (b != a && has[b] && older[b*8+a]) oldest[a] = 1'b0;
    end
    for (int i = 0; i < 32; i++) in_slot[i] = cand[i] & oldest[cta_of[i*3 +: 3]];
    pick = in_slot & (~in_slot + 32'd1);
  end
endmodule
// The same with the slot membership kept one-hot per slot (the CTA table's
// context mask, which the slot holds anyway): no 3-bit decode per context.
module est_slot_order3 (input logic [31:0] cand, input logic [8*32-1:0] smask,
                        input logic [63:0] older, output logic [31:0] pick);
  logic [7:0] has, oldest;
  logic [31:0] in_slot;
  always_comb begin
    for (int a = 0; a < 8; a++) has[a] = |(cand & smask[a*32 +: 32]);
    for (int a = 0; a < 8; a++) begin
      oldest[a] = has[a];
      for (int b = 0; b < 8; b++) if (b != a && has[b] && older[b*8+a]) oldest[a] = 1'b0;
    end
    in_slot = '0;
    for (int a = 0; a < 8; a++) if (oldest[a]) in_slot = in_slot | (cand & smask[a*32 +: 32]);
    pick = in_slot & (~in_slot + 32'd1);
  end
endmodule

// Ready order with a valid bit per entry and a one-hot tail (the first
// invalid entry), so no count compares; the leave's match is per entry.
module est_ready_q2 (input logic [32*5-1:0] q, input logic [31:0] v, input logic [32:0] tail,
                     input logic leave, input logic [4:0] leave_ctx,
                     input logic [1:0] join_n, input logic [4:0] j0, j1,
                     output logic [32*5-1:0] q_n, output logic [31:0] v_n, output logic [32:0] tail_n);
  logic [31:0] hit, past;
  logic [32:0] t0;
  always_comb begin
    for (int k = 0; k < 32; k++) hit[k] = leave && v[k] && q[k*5 +: 5] == leave_ctx;
    past[0] = hit[0];
    for (int k = 1; k < 32; k++) past[k] = past[k-1] | hit[k];
    t0 = |hit ? tail >> 1 : tail;
    for (int k = 0; k < 32; k++) begin
      q_n[k*5 +: 5] = (past[k] && k < 31) ? q[(k < 31 ? k+1 : 31)*5 +: 5] : q[k*5 +: 5];
      v_n[k] = (past[k] && k < 31) ? v[k < 31 ? k+1 : 31] : (past[k] ? 1'b0 : v[k]);
      if (join_n != 0 && t0[k]) begin q_n[k*5 +: 5] = j0; v_n[k] = 1'b1; end
      if (join_n == 2 && k > 0 && t0[k == 0 ? 0 : k-1]) begin q_n[k*5 +: 5] = j1; v_n[k] = 1'b1; end
    end
    tail_n = join_n == 2 ? t0 << 2 : join_n == 1 ? t0 << 1 : t0;
  end
endmodule

// Demotion's conditions with the free-place count kept (WI-14 (2) lets
// Phase 2 keep it): a 5-bit compare instead of the 31-bit popcount.
module est_demote_ok2 (input logic [4:0] free_cnt, reserved,
                       input logic [2:0] migs, mig_max, input logic [15:0] retired, P,
                       input logic restored, credits_ok, killing,
                       input logic [5:0] unexited, input logic [5:0] occ_lim,
                       output logic ok);
  always_comb ok = !killing && credits_ok && free_cnt > reserved && migs < mig_max &&
                   (!restored || retired >= P) && unexited > occ_lim;
endmodule

// The free-slot order and the ooe_alloc arbiter in one stage, as proposal B
// puts them (WA-33 (12)): launch and restore-allocate picks from
// est_slot_order3, then the four-class arbiter.
module est_pick_arb (input logic [31:0] free_pend, act_pend, launch_cand, ralloc_cand,
                     input logic [8*32-1:0] smask, input logic [63:0] older,
                     input logic credit, syu_free_for_restore,
                     output logic [31:0] win, output logic [1:0] op, output logic valid);
  logic [31:0] lp, rp;
  est_slot_order3 u_l (.cand(launch_cand), .smask, .older, .pick(lp));
  est_slot_order3 u_r (.cand(ralloc_cand), .smask, .older, .pick(rp));
  est_alloc_arb u_a (.free_pend, .act_pend, .ralloc_pick(rp), .launch_pick(lp), .credit, .syu_free_for_restore,
                     .win, .op, .valid);
endmodule

// WA-33 P6 option (b): slot membership replicated, (* keep *) flop copies in
// RTL: one copy per use (has, select) per pick (launch, restore-allocate).
module est_pick_arb_b (input logic [31:0] free_pend, act_pend, launch_cand, ralloc_cand,
                       input logic [8*32-1:0] sm_hl, sm_sl, sm_hr, sm_sr, input logic [63:0] older_l, older_r,
                       input logic credit, syu_free_for_restore,
                       output logic [31:0] win, output logic [1:0] op, output logic valid);
  logic [31:0] lp, rp;
  est_slot_order4 u_l (.cand(launch_cand), .sm_h(sm_hl), .sm_s(sm_sl), .older(older_l), .pick(lp));
  est_slot_order4 u_r (.cand(ralloc_cand), .sm_h(sm_hr), .sm_s(sm_sr), .older(older_r), .pick(rp));
  est_alloc_arb u_a (.free_pend, .act_pend, .ralloc_pick(rp), .launch_pick(lp), .credit, .syu_free_for_restore,
                     .win, .op, .valid);
endmodule
module est_slot_order4 (input logic [31:0] cand, input logic [8*32-1:0] sm_h, sm_s,
                        input logic [63:0] older, output logic [31:0] pick);
  logic [7:0] has, oldest;
  logic [31:0] in_slot;
  always_comb begin
    for (int a = 0; a < 8; a++) has[a] = |(cand & sm_h[a*32 +: 32]);
    for (int a = 0; a < 8; a++) begin
      oldest[a] = has[a];
      for (int b = 0; b < 8; b++) if (b != a && has[b] && older[b*8+a]) oldest[a] = 1'b0;
    end
    in_slot = '0;
    for (int a = 0; a < 8; a++) if (oldest[a]) in_slot = in_slot | (cand & sm_s[a*32 +: 32]);
    pick = in_slot & (~in_slot + 32'd1);
  end
endmodule
// (b) plus a parallel class select: the one-hot winner as an AND-OR of the
// four classes' lowest-first vectors with their precedence terms, so the
// pick enters the last two levels only.
module est_alloc_arb2 (input logic [31:0] free_pend, act_pend, ralloc_pick, launch_pick,
                       input logic credit, syu_free_for_restore,
                       output logic [31:0] win, output logic [1:0] op, output logic valid);
  logic f, a, r;
  logic [31:0] lf, la;
  always_comb begin
    lf = free_pend & (~free_pend + 32'd1);
    la = act_pend & (~act_pend + 32'd1);
    f = |free_pend; a = |act_pend & syu_free_for_restore; r = |ralloc_pick;
    win = {32{credit}} & ((f ? lf : '0) | (!f && a ? la : '0) | (!f && !a ? ralloc_pick : '0) |
                          (!f && !a && !r ? launch_pick : '0));
    op = f ? 2'd0 : a ? 2'd3 : r ? 2'd2 : 2'd1;
    valid = credit & (f | a | r | |launch_pick);
  end
endmodule
module est_pick_arb_b2 (input logic [31:0] free_pend, act_pend, launch_cand, ralloc_cand,
                        input logic [8*32-1:0] sm_hl, sm_sl, sm_hr, sm_sr, input logic [63:0] older_l, older_r,
                        input logic credit, syu_free_for_restore,
                        output logic [31:0] win, output logic [1:0] op, output logic valid);
  logic [31:0] lp, rp;
  est_slot_order4 u_l (.cand(launch_cand), .sm_h(sm_hl), .sm_s(sm_sl), .older(older_l), .pick(lp));
  est_slot_order4 u_r (.cand(ralloc_cand), .sm_h(sm_hr), .sm_s(sm_sr), .older(older_r), .pick(rp));
  est_alloc_arb2 u_a (.free_pend, .act_pend, .ralloc_pick(rp), .launch_pick(lp), .credit, .syu_free_for_restore,
                      .win, .op, .valid);
endmodule

// Lowest set bit with a log-depth exclusive prefix OR (Kogge-Stone), and the
// candidates in two copies (has, select).
module est_lowest_ks (input logic [31:0] v, output logic [31:0] lo);
  logic [31:0] p [6];
  always_comb begin
    p[0] = {v[30:0], 1'b0};
    for (int s = 0; s < 5; s++) p[s+1] = p[s] | (p[s] << (1 << s));
    lo = v & ~p[5];
  end
endmodule
module est_slot_order5 (input logic [31:0] cand_h, cand_s, input logic [8*32-1:0] sm_h, sm_s,
                        input logic [63:0] older, output logic [31:0] pick);
  logic [7:0] has, oldest;
  logic [31:0] in_slot;
  always_comb begin
    for (int a = 0; a < 8; a++) has[a] = |(cand_h & sm_h[a*32 +: 32]);
    for (int a = 0; a < 8; a++) begin
      oldest[a] = has[a];
      for (int b = 0; b < 8; b++) if (b != a && has[b] && older[b*8+a]) oldest[a] = 1'b0;
    end
    in_slot = '0;
    for (int a = 0; a < 8; a++) if (oldest[a]) in_slot = in_slot | (cand_s & sm_s[a*32 +: 32]);
  end
  est_lowest_ks u_lo (.v(in_slot), .lo(pick));
endmodule
module est_pick_arb_b3 (input logic [31:0] free_pend, act_pend, lc_h, lc_s, rc_h, rc_s,
                        input logic [8*32-1:0] sm_hl, sm_sl, sm_hr, sm_sr, input logic [63:0] older_l, older_r,
                        input logic credit, syu_free_for_restore,
                        output logic [31:0] win, output logic [1:0] op, output logic valid);
  logic [31:0] lp, rp;
  est_slot_order5 u_l (.cand_h(lc_h), .cand_s(lc_s), .sm_h(sm_hl), .sm_s(sm_sl), .older(older_l), .pick(lp));
  est_slot_order5 u_r (.cand_h(rc_h), .cand_s(rc_s), .sm_h(sm_hr), .sm_s(sm_sr), .older(older_r), .pick(rp));
  est_alloc_arb2 u_a (.free_pend, .act_pend, .ralloc_pick(rp), .launch_pick(lp), .credit, .syu_free_for_restore,
                      .win, .op, .valid);
endmodule

// The restore class's "any" from the candidates themselves (|rc, shallow),
// not from its pick, so the picks enter only a final 2-level AND-OR whose
// selects settle early.
module est_pick_arb_b4 (input logic [31:0] free_pend, act_pend, lc_h, lc_s, rc_h, rc_s, rc_any,
                        input logic [8*32-1:0] sm_hl, sm_sl, sm_hr, sm_sr, input logic [63:0] older_l, older_r,
                        input logic credit, syu_free_for_restore,
                        output logic [31:0] win, output logic [1:0] op, output logic valid);
  logic [31:0] lp, rp, lf, la;
  logic f, a, r;
  est_slot_order5 u_l (.cand_h(lc_h), .cand_s(lc_s), .sm_h(sm_hl), .sm_s(sm_sl), .older(older_l), .pick(lp));
  est_slot_order5 u_r (.cand_h(rc_h), .cand_s(rc_s), .sm_h(sm_hr), .sm_s(sm_sr), .older(older_r), .pick(rp));
  est_lowest_ks u_f (.v(free_pend), .lo(lf));
  est_lowest_ks u_a (.v(act_pend), .lo(la));
  always_comb begin
    f = |free_pend; a = |act_pend & syu_free_for_restore; r = |rc_any;
    win = (f ? lf : '0) | (!f && a ? la : '0) | (!f && !a && r ? rp : '0) | (!f && !a && !r ? lp : '0);
    win = win & {32{credit}};
    op = f ? 2'd0 : a ? 2'd3 : r ? 2'd2 : 2'd1;
    valid = credit & (f | a | r | |lc_h);
  end
endmodule
