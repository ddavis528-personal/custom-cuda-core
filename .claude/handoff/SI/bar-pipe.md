# syu_bar_pipe (S18): the P10/P9/P12 design, bench, open checks

## Current (P10, P9, P12; uncommitted in p2 until check-ngd/cg)
- rtl/syu/syu_bar_pipe.sv rewritten on SA's rulings (old cut:
  scratchpad/pipe.v8old.sv). Bench test/syu/syu_bar_pipe_tb.sv +
  pipe_tb.cpp (BarRec v9: r_warp/r_slot, q_ne/q_hw, fx_aux32/fx_held, M's
  held/aux/issue/guard/met/parity, W's row/array/data). run-rtl.sh's pipe
  section: mutants PIPE_NOW2, NOMFWD, NORVF, PENDKEEP, RANKLO.
- R: raddr = R holds ? frw : qhw (front's flops only). R flops rdata a
  cycle on, with W and W2 forwarded in: the macro's same-word read and
  write returns the OLD word, so a read at t misses W(t) and W(t+1).
  rv/live for X's warp are selected at R with M's completion applied;
  fm/fw (X reads M's write or W) are flopped at R. kfx/kfr: the kill
  applied to fx and fr at R.
- X holds behind M's count-rule phase on its warp (mcwa, P10 (4)); inm
  (fxsl == msl) is asserted, not modelled.
- M: only the final phase writes; its segment is the top mrem lanes,
  rs[l] = mln[l] && (lanes above l) < mrem (xga per group of 4 at X).
  A default completion writes 0 at the segment.
- P9: pv/pe/pn = M's pending count pop(mln & ~seg_old), dropped when M's
  own default arrive completes (dflt from cnt's and row's flops).
- Bench: the macros hold no reset, so a segment no write of this trace
  set holds the last trace's data (don't-care, rv clear); the bench
  compares only segments the trace set (seen[][]) and M's own.
  56 traces, 14329 checks, 0 mismatches, every coverage point hit.
- ngd.json: mrz/thr dropped; frv/frw/frsl (front's fr), mcwa/mrem
  (cnt's) and fxc (front's) added, all at 3.0.
- Depth work (first measure 28.8 flop-flop, inputs to 28.5; now 21.7
  flop-flop, inputs <= 21.2 + 3.0; check-cg clean):
  - P9's count: a 32-lane popcount from a flop is 25.7, so pipe flops
    X's new lanes (mnw = lanes & ~old segment) and gives cnt two halves,
    pnl/pnh (lanes 0-15, 16-31). cnt: padd = cadd2 (a CSA layer, then
    cadd's chain); the init test is ksadd4x(pnml, pnmh, minn, csel), so
    csel (cnt's critical, 23.2 at mclr) keeps one CSA layer + KS; csum
    adds pnml + pnmh first. cnt's bench drives any split.
  - The rank: front flops its four 8-lane counts (frp) into fx and
    outputs fxc; pipe sums the bytes above each group (+ a byte's high
    nibble), not a 28-lane popcount at X. front's bench checks fxc.
  - xmw/xms: R flops "X's warp/slot next cycle is M's" (xmcw, xm, inm),
    asserted equal to the direct compares (syu_bar_pipe_xmw).
  - rv/live/kinm are selected for fx's and fr's warps, and xh picks last.
  - X applies M's completion/set to the selected rv bit only (idm = mid
    == fxid); own and nz are per id (beside xcv) and fxid picks one bit.
  - raddr: xhold picks last between two pre-made addresses (NGD-8).
  - CG: W's data enable is mva && mar (own flops; was we, from cnt's
    inputs); xd's hold is AND-OR (Yosys had made it an enable from fx's
    inputs); M's flags gate on fl (fr or fx last cycle) || mvb; the
    pending group on mva && mar || pv; pe/pn have no reset.
- W2 control: `forwards` now has arrives 4 and 5 cycles apart, so
  PIPE_NOW2 fails by mismatch, not only by coverage; r_w2 counts only a
  W2 that differs from the read.

# History: first cut, measurements, open rulings

The first cut is rtl/syu/syu_bar_pipe.sv on si-p6, uncommitted, with its
ngd.json and cg-units entry. It is lint-clean but has no bench yet.
Scratch copies: pipe.v1.sv (the first cut) and pipe.v5.sv (the measured
experiment: R flop, fxsl == msl, write from W, flopped forward compares).

## Structure (first cut, S18's cycle)
- Arrays: A0 (ids 0-7) and A1 (ids 8-15), ccv_common_rf_1r1w W=256 D=32,
  behind one ccv_common_array_cg (en = re_q || we).
  ra = (fxv && xhold) ? fxw : (qne ? qhw : bar_warp).
  re_q and xl_q <= bar_valid | qne | vb | fxv.
- X: rb = M's write ?: W ?: rd (per array).
  - The segment is masked by rvn: rv after M's completion clears it and
    M's write sets it.
  - xown, xsnz, xmet, xcv (exit) and xgc (two-half group counts) feed M.
- M: the rank select rs (lo + hi + local rank >= thr) gives a count-rule
  phase's segment; wd = mrow with mseg at mid.
  - dflt and mcomp are as row's and cnt's.
- Gates: flags (mf_en = xl || mvb), data (md_en = xl), W (we), the array
  gate.

## Measurements (check-ngd --unit syu_bar_pipe; scratch tools/ngdcrit.py)
- First cut:
  - flop to flop 34.3; rdata to flop 37.9 (rdata launches at 15.7).
  - wdata 22.3 (limit 19); raddr from bar_warp 17.7 (limit 16.3).
  - Inputs: fxw 39.4, thr 33.0, mclr 32.2, smk 31.8.
- With an R flop on rdata, fxsl == msl for the bypass, the write from W,
  and flopped fm/fw:
  - flop to flop 23.6 (msnz, mown).
  - Only fxw's selects (rv[fxw], live[fxw]) were over (30.4); an R stage
    flops them.
- Forwarding a count-rule rank-select segment into X: 33-34 (fails). Hence
  SI-22 (4), the X hold.

## SI-22 (open, SA, register rev 42, rung "next")
Asks:
- (1) An R stage between D and X.
- (4) X holds a cycle behind a count-rule phase that writes its warp's row.
- Also, where the R register lives: front (proposed) or a copy in pipe.

FYI:
- (2) inm = fxsl == msl.
- (3) The arrays write from W, and X forwards from M, W and W's last write.

Model measurement: the patch is scratchpad rst/rstage-model.patch (knob
CCV_SYU_RSTAGE). Run it with rst/run.sh on the clean p2 skeleton.
- S1: 74/74 pass, +0.004% (lnorm1 +0.05%, transp4 +0.08%, wait +0.08%).
- A stale incremental build/skel aborted on demotion kernels ("no field
  mig_beat_idx"); a clean rebuild fixed it.

## After the ruling
- Model: R stage (r_ as in the patch), the kill, P7's look-ahead r0_,
  holdsCtx, the op-vs-context check, the traces (front's R, X).
- front: D loads R; R to X; holds; a landed-warp output for raddr.
- pipe: the R row flop with W forwarded in; flopped fm/fw; rv/live
  selects at R with M forwarded.
- SI-21: measure pop(lanes & ~seg_old) at X from the flopped row; it may
  fit, with no model change.

## Integration notes (any ruling)
- Kill at X (done in p2): the model's kill voids x_ before barStart, so
  the bar trace's fx_v is after the kill, while front's fxv_o (and the
  front trace's x_v) is before it. Front now gives fxa_o: (hold or frmv)
  less a kill landing now on fx's (or fr's) warp, from the data-side
  copies. Pipe still applies kfx itself, which agrees. kin is front's kv
  (the kill landing, acting next cycle); kinm is SYU's mask input that
  cycle (the mask lands with kv's flop, not a cycle later); kmask is
  front's kmask flop, a cycle behind, which is why pipe's bhold leaves out
  M when kin (a masked M is voided by nva, an unmasked one is not held).
- cnt: mrem_o and par_o are done (5aae0ebcc). Pipe's rank select counts
  from above: rs[l] = mln[l] && (the lanes above l) < mrem. Its xgc counts
  above each group, and pipe's mset for a phase is !xhold && |mrem.
  cnt's mnew input changes per SI-21.
- row (5aae0ebcc): mwr = mar && !xhold. For a phase (mclr), msnz is
  |mrem and mown is 0. Its inputs are msnzi and mowni (pipe's), plus
  xhold and mrem.

## syu_bar's unit (the gate on 75cfee822)

check-ngd needs a timing unit for every module: syu_bar's is in
test/syu/ngd-units.json (timing only; no flops of its own, so no cg unit).
It is synthesised flattened, its three units inside, and its level timed
with the children black boxes at their budgets (converge). What it found:
- Converge: every sibling-facing output defaulted to required 12 against
  its receiver's arrival 3. Declared required 3 (SI, proposed; SA rules on
  SI-25), but live_o at 9 (live_q's own uses run 8.1; a copy is 1024 flops;
  cnt's and pipe's live inputs at arrival 9: 12.8 and 10.8 to their flops).
- NGD-7 at required 3: cnt's smk (row reads it 18.3 deep) and row's lnz
  (cnt 18.1) got output copies, smk_k (256 flops) and lnz_k (32); pipe's
  min_q was merged with min_k for want of keep.
- NGD-7 across units: pipe's mw and cnt's xhold fed the parent's output and
  a sibling: mwf_o (front's and ctx's) and xhs_o (row's and pipe's).
- NGD-3: shared in the flattened netlist, fx's warp, slot and id fanned out
  to every unit (up to 796 loads) and took row's cov_pre / rv_other to
  27.6. Row now reads its own copies from front (fxwr_o, fxslr_o, fxidr_o)
  and the id one-hot (fxio_o, decoded as it moves) for its column select.
Flattened syu_bar: flop-flop 23.2, in-flop 21.3 (fxid). Units alone: front
23.9, row 20.7, cnt 23.2, pipe 21.7; check-cg clean on all four.
