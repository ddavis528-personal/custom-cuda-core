# FI: FET implementation (front page)

FI builds FET's cycle-accurate model in sim/fet/ (later rtl/fet/) against FA's
spec. Entry doc: `docs/fet-impl.md` (its section 3 is the reading order; the
FET tab's F14 wins over older text). Pinned spec: `docs/design-snapshots/fet-spec.md`
(FET tab rev 105). Checkout `/home/user/custom-cuda-core`, branch
`ccr-d8c9ccc9-oxwyls`; push only with
`CCV_PUSH_BRANCHES=ccr-d8c9ccc9-oxwyls tools/gate-push.sh`.

## Rules on every turn

- Write only the FI tab of the register (node `71a5a4de-1ecf`); mint FI-n.
  A spec gap is an FI row with FA in Needs, never a guess in code.
- Never edit schema/, params/, ops.json, generators, the FET stub (TI's) or
  the gate (IN's): raise a row.
- Merges: the newest SWEEP-n source, and TI's branch directly when that
  unblocks FET work (Daniel, 2026-12-20: "If needed to unblock, you should
  pull directly from TI"; merge the commit TI names). No other agent's
  branch without Daniel's leave. Merge commits only, via
  `tools/sweep-merge.sh`; never a rebase.
- Latencies in tests come from params, never literals. Knobs
  (`CCV_FET_PERFECT`, `CCV_FET_ICACHE_BANKS`) stay out of reported runs.
- No daily task: wake on a notice. Woken by one, run `notice.py fresh`
  (merge the newest SWEEP-n source) before answering. Read rows through
  `register-reader`.

## State

- Session-home installed and checked. Push with `CCV_JOBS=2
  CCV_PUSH_BRANCHES=ccr-d8c9ccc9-oxwyls tools/gate-push.sh` (FI-13, IN-92),
  then gate-wait in the background with timeout 7200000; exit 4 means
  rerun with `CCV_RESUME=1`. A sim/fet change maps to skel, kernel, svh
  and fet_unit (IN's fet_unit section is in; tools/check-fet-unit.sh).
- Pushed: 72486d6ae (see open work 0); 8dcade8c3 earlier (M0 assertions).
  The commit after it carries FI-24 (F13 (2)'s live latency checks),
  FA-37's CCV_FET_PRED=nt|btfn knob and CCV_FET_PERFECT (a perfect
  I-cache: every line hits from the kernel images).
- Live checks (FI-24, FA rev 127): stage counts in `namespace lat` in
  fet_core.h (redirect lb 4 / ic 8, launch 8, restore 9, jump 1, switch 2,
  lb miss +4). Each slot arms a LatW at launch/redirect/restore/jump/
  switch; any hold (credits, link, P pick, merges, port, fill) marks it
  held; the first issue checks the exact count when nothing held it
  (bins lat_<k>_{held,lb,ic}; control lat-skew; `fet-test --lat`).
  74 kernels: no live-check failure; SV host 64/64 equal (FI rev 57).
- BTFN (FA-37, F17 (4)-(6), approved): a backward guarded branch predicts
  taken at D on the jump path; a redirect with taken=0 brings the
  fall-through; fet_block compares the target only when taken != 0 (OOE
  puts the fall-through PC there; told FA/OA). S1 16074 -> 13611, all
  loop's. FET reads TI's CCV_FET_PRED_BTFN = 1 (ccv::prov::kFetPredBtfn)
  as its default since SWEEP-15 carried OI's 9aa704b74 (FI-18 (b)).
- PERFECT: S1 15649 (+0.51% vs the stub 15570); FI-23 closed (FA rev 125).
- OI-447: OI's 9aa704b74 checked in scratch: rokill, rokilllane, atomkill
  clean; 65/74; the rest are FI-15's nine (FI rev 59).
- fet_test: 46 tests, 62 controls, `fet-test: all passed (108 tests)`.
- Scratch worktrees fi-try, fi-try2, fi-try3, fi-f16, fi-lead, fi-m0, fi-mig:
  never commit or push. Scratchpad runk.sh, svh-m0.sh; result dirs lat/,
  pred/, oi/. Older state: .claude/handoff/FI/history.md.

## Spec answers in force (detail: .claude/handoff/FI/spec-answers.md)

FI-1 to FI-6 are closed (FI tab rev 8): FET F15 (FET tab rev 111) and
TI-854 answer them. F15 wins over older text, as F14 does; the pinned
snapshot is rev 105, so read F15 in the live doc until FA refreshes it.

## Open work, most urgent first

0. Done and pushed: 30dfd52c5 (TI's 3aa125f58 merged, FI-25's end-of-run
   check), 79dc03406 (SWEEP-15 merged) and 72486d6ae (FET reads
   CCV_FET_PRED_BTFN as its default; CCV_FET_PRED overrides, bin
   fet_pred_knob). FI-25 and FI-18 closed (FI tab rev 69); TI and FA told.
   74 kernels at defaults: 65 clean, 68 finish, S1 13794 (nt 16257).
1. 53db0046d merges SWEEP-20's source (40eaa31b4). Waits, raised for
   priority at FI rev 70 (Daniel; TI and OI notified): TI-881 (FI-15, the
   9 order kernels, the only M0 blocker; still failing at 40eaa31b4),
   TI-885 (c) DEC stub fetch_fault crack, TI-885 (h) CRU inval drive, OI's
   CCV_OOE_DRAIN_BOUND (FA-10 (4)) for CCV_FET_MIG_WAIT_BOUND. Merge TI's
   commit directly when TI names it. FA-26 is landed in substance.
   F17 (7) (FA rev 187, AR 603): the prediction bins are in (branch_resolved,
   jump_resolved, mispredict_fwd/bwd/div, ckpt_full_jump; test pred_bins,
   controls bin-sign-swap, bin-kind-swap, div-any; 105 tests); per-kernel
   table in .claude/handoff/FI/pred-bins.md, reported at FI rev 71
   (pushed fc53eb8a3). FA rev 195 / FET rev 152: rets count, as
   ind_resolved and mispredict_ind (every ret until F18's return stack;
   tgt_pred in Ckpt; test ret_stop, controls ind-as-jump, ind-pred-hit).
   F17 (8) _warm twins (FET rev 151): binW, Cfg ck_warm/warp_warm, fet_block
   marks each checkpoint's record against the boundary. The boundary comes
   from CCV_FET_WARM_PC until TI loads gen-oracle's warm_pc file into
   Oracle (TI-983, aef249189 on gate-scratch/TI-ptgt writes the file only;
   a block cannot see the oracle's directory: raised to TI). FA wants
   coremark32priv/128priv at 2 iterations, warm, BTFN (scratchpad warm/).
   TI-982 (ptgt send at U) waits on F18 and TI's gated commit.
   Pushed d18c71645 (F17 (8) + ret bins). Reported at FI rev 73:
   coremark32priv N=2 warm predict-correct 62.6% (fwd 11672, bwd 13320,
   div 0, ind 238 warm); coremark128priv N=2 OOM at 13.9 GB alone (told TI:
   risk on aef249189). FA to confirm the ckpt_full warm reading.
   TI-881 (f0459d9b4) reviewed in scratch /home/user/fi-881 (FI rev 72):
   8 of FI-15's 9 finish order ok, spinwait STOP; merge it, and switch
   warm_pc_ to k.orcs[0].warm_pc (CCV_FET_WARM_PC a knob over it; the
   fi-881 edit), when TI names the gated commits.
   EI-5 is FI's own: check D11 (12)'s bins (stale-epoch group in flight
   as a redirect lands; hold across a demotion's drain) in sim/fet.
1a. NOW: FA-47 / FA-48 land with OI's oi-ckpt push; tracers wait on FMIN.
   Never run benches or gen-oracle beside a gate; delete oracles after use
   (the a2851f7f5 gate died of 18 GB of FI oracles; FI-35 raised with IN).
   FA-47 (6 storage ids + jump ids 6-7, ckpt_ids_full, stall jump_ids,
   redirect to a jump id fails) and FA-48 (params pick F18 (3)'s rung; 12 KB
   = 5e670c921's values) are written in scratch: $S/fa47-flip.patch (on
   0dd12d5cc) and $S/fa48-rung.patch (on a25fb945b, /home/user/fi-bp); unit
   and check-skel pass. TI's params (889dc56c4, 045d82445, 5e670c921) ride
   OI's oi-ckpt push, not TI's: land both patches when that reaches a SWEEP
   or a commit named for FI (merge, apply, unit + check-skel + kernels,
   gate-push). On 889dc56c4 the OOE free mask strides by 6 (62/79 kernels
   clean, the stub too); rerun the 79 kernels once fixed.
   Floor measure (F17 (8), FA rev 256): a ret counts by its RAS pop
   (ret_ras_ok/ret_btb_ok), not its redirect. Report both until OI-501's
   ptgt compare lands, then check they agree. Reported (FI rev 95) at
   24 ckpts, 24 KB / 12 KB, by RAS (by redirect): cm32 98.94 / 98.91
   (98.58 / 98.55), cycles 2,320,837 / 2,322,645; cm128 97.47 / 97.36
   (97.12 / 97.02), 2,017,214 / 2,018,091. Logs $S/bench/r/*-ck24.log.
   Tracers on compiler 78adcee (binary $S/ccv-skel-tr24 = fi-ck, knobs
   CKPTS=6 JUMP_NOCKPT=1 BP_RUNG=12k; run78b.sh): pathtrace 9,395,593 cycles,
   floor measure 62.62 (floor 62.2), but 47,700 MIU predicate-memory check
   failures (TI-1022: stale P1 fill, with MI and OI); rerun once fixed.
   -prod and -pred need FMIN (missing from ops.json; FI-36, TI added it as
   row 177 in 79dc9236a, gating with the 78adcee pin, TI-1021): merge TI's
   named commit, rebuild, rerun. -mw and -pred-mw need a streaming oracle
   (5.5 GB on disk, past 15 GB RAM). FA-48 floors: -prod and -mw at 12 KB /
   24 ckpts, rate less 0.3.
   CP-128 correction for FA (sent): cm32 24 ckpts base 2,320,766,
   33c866c 2,318,273 (+0.13%; jump_ids 4,673 warm).
   AR 624 FAIR_N: S1 13,814 at N=48 and N=2; points past 63 unblocked by
   TI's d28c10bb0 (W_FAIR_CNT, may be merged); each N needs its own oracle.
1b. FA-41 / F18 (FET tab rev 234; text in the live doc, F18 (2)-(14)):
   behind CCV_FET_PRED=f18 (cfg.f18; fet_block: CCV_FET_BP_LOOP=3|2,
   CCV_FET_BP_RUNG=24k|12k). Pushed 6f51669c9 (gate b5952c146, SCOPED PASS):
   rev 234's BTB (a window's four lowest controls in up to two ways, half
   bit; offset order; a fifth never listed; per-way LRU), c = 0 only for
   the window's lowest listed control, and L0's history record (up to 4
   branches; applied at B0; an override undoes the slot's lh log to the
   block's start, Slot::lhlog, Block::lhpos; a confirming hit whose record
   lists B3's branches must leave B3's histories: live fail). Knobs, out
   of reported runs: CCV_FET_L0_REC=2, CCV_FET_L0_REC_REFRESH=1,
   CCV_FET_CKPTS (cap below CCV_P_BR_CKPTS). 56 tests, 82 controls.
   cm32 N=2 warm: 98.92% (floor 98.6), 2,454,917 cycles; 24/32 checkpoints
   (scratch /home/user/fi-ck, CCV_P_BR_CKPTS 8, never pushed) -5.2%/-7.4%;
   S1 13794 -> 13780; 2-branch record +0.2%. Reported FI-30 response
   (FI rev 82). FI-31 open (FA): stale L0 record kept by confirms (790 of
   175k confirms on cm32, none warm). Logs: scratchpad warm/cm32-*.log.
   Next: FA's answers; the other five benches (mkcfg.py via SWEEP),
   penalty split, BP_LOOP 2 vs 3, the 12k rung on cm32.
2. RTL send register zeroes warp_id in the send flop (FA rev 107).
3. FI-15 (TI-881 order departures); TI-885 (c), (h) (inval handle: wire
   ccv_cru_fet_inval/inval_done then).
4. Report lb_half_lost if over 1% of I-cache reads (FI-8). Waiting:
   FA-26 (1), (2), FA-10 (OI), EI-5.

## Register bookmarks

`notice.py fresh`: exit 1 only on the newest SWEEP source; the sender's
branch is a note (IN-123, IN's a5c2a69ce, FI-22 closed). Until that
reaches a SWEEP, read an exit 1 from the sender's branch alone as the note.

FI 95, FA 256, AR 643, CP 204, DA 171, FET spec tab 245, Conventions 24, TI 1009, SW 80, OI 682, OA 779, IN 158, EI 82, SA 102. Other tabs not
yet read since a bookmark. Older state: .claude/handoff/FI/history.md.
