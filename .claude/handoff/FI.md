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
- Merges: FA's branch was merged once (Daniel's leave). From now on, merge
  only the newest SWEEP-n source, plus TI's branch once TI names the commit
  carrying ops.json slots/fet_kind (FA-24). Merge commits only, via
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
- Pushed: 8dcade8c3 (M0 assertions and F13 pairings; SCOPED PASS 9/39).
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
  loop's. TI's 7763534b4 (gate-scratch/TI-mig) adds CCV_FET_PRED_BTFN = 1
  (TI-920): read ccv::kFetPredBtfn in place of the knob once it and OI's
  9aa704b74 (FI-18 (b)) are in a SWEEP (FA rev 131).
- PERFECT: S1 15649 (+0.51% vs the stub 15570); FI-23 closed (FA rev 125).
- OI-447: OI's 9aa704b74 checked in scratch: rokill, rokilllane, atomkill
  clean; 65/74; the rest are FI-15's nine (FI rev 59).
- fet_test: 44 tests, 55 controls, `fet-test: all passed (99 tests)`.
- Scratch worktrees fi-try, fi-try2, fi-try3, fi-f16, fi-lead, fi-m0, fi-mig:
  never commit or push. Scratchpad runk.sh, svh-m0.sh; result dirs lat/,
  pred/, oi/. Older state: .claude/handoff/FI/history.md.

## Spec answers in force (detail: .claude/handoff/FI/spec-answers.md)

FI-1 to FI-6 are closed (FI tab rev 8): FET F15 (FET tab rev 111) and
TI-854 answer them. F15 wins over older text, as F14 does; the pinned
snapshot is rev 105, so read F15 in the live doc until FA refreshes it.

## Open work, most urgent first

0. TI-919/921 done (FI rev 61): TI's FA-8 adapter at gate-scratch/TI-mig
   63eb2a68a is clean for FET and cycle-neutral (74 kernels equal 8dcade8c3
   with MIU stub, 32 sets); merged with 2eb6bddca, restore checks exact at
   t+9 from the last beat. Pushed since: 2eb6bddca (regen 70349742f).
   Results: scratchpad mig/ (k, ks, k32, km, svh). fi-mig holds the
   uncommitted scratch merge.
1. With the SWEEP that carries TI's 63c12cc39 and 7980b1d23: merge it,
   switch fet_block to CCV_FET_ICACHE_LINE_ACCESSES and the 128-set param,
   drop the SRAM_MIN derivation; the RTL send register zeroes warp_id in
   the send flop (FA rev 107).
2. With the SWEEP that carries OI's 9aa704b74 and TI's 7763534b4: close
   FI-18 (b); fet_block reads ccv::kFetPredBtfn in place of the knob.
3. M0 left: the end-of-run check. TI's hook is 8807cc8db (TI-922, on
   gate-scratch/TI-mig); FET's check is built and run on it (FI rev 64):
   .claude/handoff/FI/fi25-endcheck.patch (Core::endCheck, atEnd, test
   end_conserve, control end-skip; 101 tests). Apply it after the SWEEP
   that carries 8807cc8db; FI-15 (TI-881 order departures); TI-885 (c), (h)
   (inval handle: wire ccv_cru_fet_inval/inval_done then).
4. Report lb_half_lost if over 1% of I-cache reads (FI-8). Waiting:
   FA-26 (1), (2), FA-10 (OI), EI-5.

## Register bookmarks

`notice.py fresh`: exit 1 only on the newest SWEEP source; the sender's
branch is a note (IN-123, IN's a5c2a69ce, FI-22 closed). Until that
reaches a SWEEP, read an exit 1 from the sender's branch alone as the note.

FI 64, FA 131, FET spec tab 147, Conventions 24, TI 909, OI 635, OA 717, IN 107, EI 1, SA 8. Other tabs not
yet read since a bookmark. Older state: .claude/handoff/FI/history.md.
