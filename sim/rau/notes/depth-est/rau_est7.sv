// Uses est_syu_arb (rau_est5.sv) and est_ready_first2 (rau_est6.sv): time it as
// cat rau_est5.sv rau_est6.sv rau_est7.sv > all.sv; python3 time.py all.sv:<module>.
// Folded 3's worst stages (WA-33 (17)), each a whole cone between flops.
// (A) The registered status (the trigger) to syu_alloc's flops: the trigger
// warp's context fields (32:1 muxes), demotion's shared conditions with a
// kept free-place count, then the syu arbiter with demote on top.
module est_chain_demote (input logic tv, input logic [4:0] tw, input logic t_mlc, t_stalled, t_fault, t_exited,
                         input logic [15:0] t_retired, P,
                         input logic [32*3-1:0] st, input logic [31:0] restored, in_kill,
                         input logic [4:0] free_cnt, reserved, input logic [2:0] migs, mig_max,
                         input logic credits_ok, killing, input logic [5:0] unexited, occ_lim,
                         input logic [7:0] syu_free_pend, input logic [31:0] act_pend, input logic alloc_pend, syu_credit,
                         output logic demote, output logic [1:0] syu_op, output logic [7:0] free_win,
                         output logic [31:0] act_win, output logic syu_valid);
  logic [2:0] s;
  logic ok;
  always_comb begin
    s = st[tw*3 +: 3];
    ok = !killing && credits_ok && free_cnt > reserved && migs < mig_max &&
         (!restored[tw] || t_retired >= P) && unexited > occ_lim && !in_kill[tw];
    demote = tv && t_mlc && t_stalled && !t_fault && !t_exited && s == 3'd2 && ok;
  end
  est_syu_arb u (.demote, .free_pend(syu_free_pend), .act_pend, .alloc_pend, .credit(syu_credit),
                 .op(syu_op), .free_win, .act_win, .valid(syu_valid));
endmodule
// (B) The ready order's head to the fallback count's next state: the first
// waiter's index against the registered waiter, then the count.
module est_chain_fallback (input logic [31:0] ready, input logic [32*32-1:0] older, input logic [4:0] fb_w,
                           input logic fb_valid, all_held, killing, input logic [15:0] cnt, thr,
                           output logic [15:0] cnt_n, output logic fire, output logic [4:0] w_n);
  logic [4:0] idx;
  logic any, same;
  est_ready_first2 u (.ready, .older, .idx, .any);
  always_comb begin
    same = any && fb_valid && idx == fb_w;
    cnt_n = !same ? 16'd0 : (all_held && !killing && cnt != 16'hffff) ? cnt + 16'd1 : cnt;
    fire = thr != 0 && cnt >= thr;
    w_n = idx;
  end
endmodule
