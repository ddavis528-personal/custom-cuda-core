# syu_bar brief (SYU tab rev 124; model p2/sim/syu). For SI's split proposal. The live doc wins.

## Scope (S14 table, S17 (1), build order re:SI-11)
X, M, bar side of C. Holds: A0/A1 (2x ccv_common_rf_1r1w W=256 D=32; row=ctx, A0 ids 0-7, A1 8-15,
32 b a segment; re/we from bar's own flops, CG-5), W, row-valid, covered, live (moved from ctx, S2/S15),
entries 64x21, check set 8x16, count split, completion tests, drain, C1/C2, slot copy from O2.
Not bar: queues, D, fx (front's D/X register), slot table, alloc channel (front takes ops; bar only
applies O2 at M, P1), per-lane wait/pending (ctx), sends/cru FIFO (ans). SA rules on SI's split;
S11 count split "may need a second X stage", "M is the deepest stage". S14 estimate 5,000 flops.

## Inputs (all at 3.0 NGD unless said; sources are flops + keep copies)
- front fx (X's report): fxv, fxw 5, fxsl 3, fxid 4, fxkd 3, fxis 32, fxgu 32, fxax 32, fxhd, fxent 6 (base+id).
- front, array read (S17 (1)): vb, qne, qhw 5; plus port bar_valid (arrival 0) and bar_payload.warp_id
  (0). re_q <= bar_valid | qne | vb (last cycle); raddr = qne ? qhw : payload.warp_id (2:1, comb).
- front O2 (P1, apply at M after the record): o2v, o2op one-hot 4, o2sl 3, o2w 5, o2mk 32 (op1 mask;
  op0's contexts from front's table), o2bs 6, o2ct 5, o2ll 5.
- front kill: kv, kmask 32 (kill acts this cycle from front's flop, P4).
- Open: xhold and bhold are flops read at cycle start, so they must see the kill acting next cycle
  (model: kill() voids M before stageX's held_ test). Needs the kill port (kill_valid, mask) at t, or
  front masks xhold with M's kill (front's hold masks only fx's own kill: syu_front.sv l.450).

## Outputs (flops + (* keep *) copy; to front within 3.0, S17 budgets)
- front: chk[8] (|check[s] as cycle starts, P7), mla (M = exit or init with aux[9:0]==0), mlsl 3,
  xhold (M busy with a counted report next cycle; model fr_.xhold = m_.valid after stageM).
- ctx (S14 event table; all cb02h except c1hit lead cb01h): mhit[32] (record changing C: wait, phase,
  nanowait, mwait, arm), mkw/mkp/mkn/mkm/mka one-hot, mid 4, mheld, mpar (entry parity as X read it, P2),
  maux (nz), missue 32, mguard 32, mmet 32 (X's met), mexp 32 (aux); c1hit[32] = C1.v & mask[C1.slot];
  c2hit[32], c2id 4, c2par (after flip), c2first, c2final. xhit comes from front's fx.
- ans (S16): mt[32] onehot (M timed record), mkn, mkm, maux 32, bhold (X or M holds a ctx of the
  kill's mask), xr[32] (X holds a reserving report: nanowait aux!=0 or mwait).
  Open: ans.ngd.json says xr is "bar's X stage flop", but X's register is front's fx (S17); bar cannot
  make an fx-equal flop without front's take -> front drives xr, or a port move (row for SA).
- arrays: re, raddr (above); we, waddr=M.warp, wdata 256 from M flops (wdata setup 6, CCV_NGD_RF_DATA_SETUP).

## Cycles (model order in a cycle: kill, A, M, C, X, wakes, Op(O2), D; S1, P1-P3, P7)
t-1 port valid (bar's re lead). t: D takes, fx loads, array read sampled. t+1 X: rdata (read mux
/1.5 + RF_READ_GUARD 4). t+2 M: write sampled at end (same-edge read returns old -> W). t+3 C1, t+4 C2
moves waiters (P2). Same-row distance 1/2/3: M fwd / W / array.
- X (stageX): row = M's write ?: W ?: rdata (per array). seg = row[id] if rv_now[id] (completion bypass;
  rv_now = row-valid AFTER this cycle's M and C). rv_at_d (16 b flop at D) feeds only the bin and
  control no-completion-bypass. Kinds: arrive: seg_old, seg_new = seg_old|lanes, count split (below);
  wait: met = wl & ~seg; wait.phase: met = wl & ~(aux ^ {32{parity}}), parity after M's flip;
  exit: both rows, 16 segs masked, new_live = live & ~lanes (live after M). X held (xhold) while M has
  phases left; model captures M's write into a held X (equivalent to W: M writes only at final phase).
- M (stageM, mArrive/mWait/mExit/mTimed/mInit): arrive default: write row, rv set, covered[c][id],
  counter += pop(lanes & ~seg_old), defaultComplete -> complete (clear rv+covered of mask[slot] at id,
  covered = live==0, counter 0, parity ^1), wdata seg zeroed (redundant: rv cleared). Count: 1 phase a
  cycle; no completion: counter += p; each phase complete(); final: write seg_new, counter = pop(seg_new)
  (= r). Exit: live = new_live, 16 covered bits; if ctaLive(slot): setCheck ids < count with n==0 and
  OR(rv over CTA ctxs). Init (issue&guard!=0): n = aux[9:0]; n==0 setCheck; else counter >= n completes
  (O-102). Wait/timed/arm: outputs only. Op from O2 after the record: op1 slot copy, live (~0; warp o2w
  gets (1<<(ll+1))-1), rv/covered 0 for mask, entries base..base+count-1 (mod 64) cleared (O-88),
  check[sl]=0; op0 live/rv/covered 0 for mask, check[sl]=0, slot invalid. Kill voids M (data select).
- C (stageC): C2 <- C1; P3: drain only if M completes nothing; find-first slot (8) then ctz (16);
  if slot valid & ctaLive & n==0 & defaultComplete -> complete, C1 <- drain's; bit cleared on apply.
  Model: drain reads check_ AFTER M's setCheck the same cycle (P7 changed D only): RTL from flops
  drains a cycle later -> a model change for SA (as P7).
- Assert-only (P7 hold, AR 561, P1 2-cycle rule): no drain/C clear of X's or M's slot; no O2 op to
  X/M's ctx. So X forwards from M only, never from the drain.

## S11 depth notes (with model arithmetic)
- Count split (X): lanes = is&gu; p = pop32; need = n - counter (entry 64:1 by fxent, M fwd, 10-b sub);
  p >= need; r = p - need; k = 1 + floor(r/n) (loop: div of <=5 b by n<32); seg_new = above(lanes,p-r):
  32 prefix ranks vs p-r. > 25 in one stage. Split depends on lanes/n/counter only, not on rdata.
  Options: X2 stage; or M iterates thr += n a phase (it applies one a cycle) and selects at final.
- M default completion: 16:1 column of covered per ctx (512 loads on M.id) + own new bit, AND32 masked by
  mask[M.slot], OR32 of rv column (any, S5a (c)) ~10-13 NGD; then clears fan out to 2x32 bits; parity,
  counter, C1, c1hit = mask[slot]. Clears must be data selects: gate enable cone <= 8 NGD (CG).
- Cross-stage chains: M completion -> X's rv_now/parity/counter fwd -> X arithmetic -> M flops;
  M completion -> P3 drain apply -> check clear/chk_any/C1/rv/covered/entry. Precompute in X: own
  covered bit, exit's 16 covered bits (M then keeps 16 b not 512), counter next, init meets.
- Drain: find-first 128 (~8) + column mux/AND32 (~8) + ctaLive + n==0 at base+id (6-b add + 64:1) ~ >25
  unless n0[slot][id] (128 b) and per-ctx live_nz (32) are kept.
- Exit at M: ctaLive with own new live, used (OR32 per id), n==0 for 16 entries, id < count.

## State and flops (approx.)
row-valid 32x16=512; covered 512; live 32x32=1,024 (+live_nz 32); entries 64x(n 10, counter 10,
parity 1)=1,344 (+n0 128 opt.); check 128 + chk 8; slot copy 8x(v,base 6,count 5,mask 32)=352;
M ~590 (v, warp 5+onehot 32, slot, id, kind, is/gu/aux 96, held, ent 6, met 32, seg_old/new 64, row
256 wdata, new_live 32, cov16, phases 6, par, mla/mlsl, xhold; +512 if exit rows kept); W 263
(v, row 5, arr, 256); C1/C2 22 + c1hit/c2hit 64; rv_at_d 16, re 1, bhold. Core ~4,850.
Keep copies: ~140 b to slices; at one per 4 slices (front's rule) ~1,100 more; ans ~70, front ~26.
Sizes: 32 ctx, 32 lanes, 16 ids, 64 entries (CCV_BARRIER_ENTRIES), 8 slots (CCV_P_MAX_CTA), count
10 b (CCV_W_BAR_INIT_COUNT), entry 6 b, barrier_count 5 b (0-16).
