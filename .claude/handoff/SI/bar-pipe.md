# syu_bar_pipe (S18): first cut, measurements, open rulings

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
- Front's fxv_o is not kill-applied; the bar units assume a kill-applied fx
  valid. Front should give bar one.
- row: mwr = mv && mar && !xhold (needs xhold); a phase's msnz from cnt's
  mrz; a phase's mown is 0.
- cnt: mrem_o and par_o are done (5aae0ebcc). Pipe's rank select counts
  from above: rs[l] = mln[l] && (the lanes above l) < mrem. Its xgc counts
  above each group, and pipe's mset for a phase is !xhold && |mrem.
  cnt's mnew input changes per SI-21.
- row (5aae0ebcc): mwr = mar && !xhold. For a phase (mclr), msnz is
  |mrem and mown is 0. Its inputs are msnzi and mowni (pipe's), plus
  xhold and mrem.
