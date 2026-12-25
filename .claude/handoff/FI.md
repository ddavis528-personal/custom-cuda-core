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
1b. FA-41 / F18 (FET tab rev 225; text in the live doc, F18 (2)-(14)):
   behind CCV_FET_PRED=f18 (cfg.f18; fet_block: CCV_FET_BP_LOOP=3|2,
   CCV_FET_BP_RUNG=24k|12k, bins fet_bp_loop_knob, fet_bp_rung_12k).
   Pushed c7b0b05e8 (slices A, B at FET rev 201) and 67b092e57: rev 222 (BTB keeps its two lowest controls; the
   checkpoint carries the lookup's Look and training trains the stored
   provider if its tag matches; filter at enqueue, a duplicate dropped
   whole; upd_steal; ret_btb_ok/ret_ras_ok; the 12k rung, tag
   (pcx^fold9^fold8<<1) mod 2^9) and L0 (rev 225, FI-29): 16 entries a
   slot (Slot::l0, cfg.l0, 0 off), B0 hit writes its block at vis=now+1,
   its paired lookup holds a pipe next cycle (l0p, res_next) or B0 waits
   (l0_pipe_wait); the model reads the tables at B0, timing B1's.
   full_vis = B1 + loop: l0Check (in aSync) confirms (LRU), overrides
   while the block is in bq (alt: B3's block and state; flush behind,
   A's queue cut, B from B3's next), or stands once D passed it (l0_done;
   l0_stand). D sees only ctl0 (L0's end control) before full_vis; other
   controls bp_late. Misses write L0 at vis (l0_write). Tests f18_l0
   (gap 1), f18_l0_over (122 overrides, 2 mispredicts), f18_btb3; the toy
   OOE drops a warp's younger resolutions at a redirect (a harness race L0
   exposed). 55 tests, 80 controls. FI-29 answered (FET rev 225); its (6)
   (histories under back-to-back hits: each lookup sees its predecessors')
   was added after FA's read: unanswered, the model is exact there.
   Kernels at both rungs: 70 clean, the rest FI-15's nine. FI-29 answered
   (response row, FI rev 80). FI-30 (FA): coremark32priv N=2 warm with L0
   94.95% vs floor 96.9 (2.584M cycles, BTFN 3.94M): btb_unlisted 19,258,
   3,091 of 3,400 warm mispredicts forward (BTFN fallback); asks whether
   predsim7 lists more than two controls a window. Next: FA's answer; benches (six
   floors; mkcfg.py via SWEEP), penalty split, S1 IPC vs BTFN at both
   rungs, ckpt_full_warm, BP_LOOP 2 vs 3.
2. RTL send register zeroes warp_id in the send flop (FA rev 107).
3. FI-15 (TI-881 order departures); TI-885 (c), (h) (inval handle: wire
   ccv_cru_fet_inval/inval_done then).
4. Report lb_half_lost if over 1% of I-cache reads (FI-8). Waiting:
   FA-26 (1), (2), FA-10 (OI), EI-5.

## Register bookmarks

`notice.py fresh`: exit 1 only on the newest SWEEP source; the sender's
branch is a note (IN-123, IN's a5c2a69ce, FI-22 closed). Until that
reaches a SWEEP, read an exit 1 from the sender's branch alone as the note.

FI 80, FA 221, AR 625, FET spec tab 225, Conventions 24, TI 972, SW 80, OI 682, OA 779, IN 158, EI 82, SA 102. Other tabs not
yet read since a bookmark. Older state: .claude/handoff/FI/history.md.
