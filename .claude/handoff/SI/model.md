# SI: the SYU model's cycle semantics, choices and gaps

Read before changing sim/syu/. Spec: SYU tab rev 96 (syu-spec.md), and S5a of rev 97 (SA's rulings on SI-1).

## Files
- sim/syu/syu_core.{h,cpp}: the core, no skeleton dependence.
- sim/syu/syu_test.cpp, run-tests.sh: unit tests + `--controls` (every
  CCV_BREAK the core reads must be caught). Last line `syu-test: all passed`.
- sim/syu/syu_block.cpp: the adapter (makeSyuModel). Needs TI-872's batch
  (`Kernel::barCompleted`, makeImpl); NOT in blocks.list until the SWEEP
  carrying ti-fa24 lands. Compile-checked against gate-scratch/TI-main
  d4723bc7a in a scratch worktree (gen-* then `g++ -fsyntax-only`).

## Timing (S1, with S14's P1 to P3, SYU tab rev 107)
A report landing at t (R) does D at t+1, X at t+2, M at t+3 (the
completion applied), C1 at t+4, C2 at t+5 (the move to pending), A (the
send) at t+6. A wait met at once reaches pending at M and is sent at t+4.
Find-first per channel can push a second context's answer a cycle.
- P1: an op landing at t is taken at D t+1 (O1 at t+2, O2) and applies at
  t+3, the M cycle of a report taken with it, after the cycle's other
  events (stageOp, after wakes). O1 holds while X holds. A D take that
  starts with an op (the op older) ends there, so the report behind it
  waits a cycle: the op still applies before it (SI's choice, told SA).
  A report of a context within 2 cycles of an op 1 take for it fails
  ("cycles after an op 1"); D's killed test sees an op 1 in O1 or O2.
  The rig's cta() waits 3 cycles; a test waits 4 for an op's effect.
- P2: Completion carries k (its number at (slot, id)) for kthCheck. A
  barrier lane's expect bit is the entry parity at M; it moves when
  first and expect ^ 1 == the completion's parity (after the flip).
- P3: the drain runs only when c_next_ (M's completion) is empty; it then
  writes c_next_, and C1 takes it. Stats drain_yield, check_wait_peak,
  d_hold_check_peak on SYUSTATS.
- Controls syu-bar-no-parity (re-wait), syu-op-at-d (op-behind),
  syu-drain-no-yield (drain-yield).

## Evaluation order within a cycle
kill mask, A, M, C, X, wakes, D, then the array write commits and W loads.
- A reads pending as the cycle starts.
- M runs before C, so C's clear in a cycle wins over M's arrive (S4).
- C runs before X, so X sees every completion up to this cycle: this is the
  completion bypass of S4 (X zeroes a segment whose row-valid is clear now;
  the bin counts the ones set at D and clear at X).
- X forwards the row from M's write this cycle (wr_), else W (last cycle's
  write), else the D-time read (the RF's old word). Distances 1, 2, 3.
- D reads the array before this cycle's write commits (RF semantics).
- (Before P2: C excluded the wait lanes M recorded this cycle for an
  M-origin completion. P2's parity match replaced the exclusion.)

## SI-1's gaps, as SA ruled them (SYU tab S5a, rev 97)
(a) Count rule: X's need = n - counter reads the counter (and n) after the
    same-entry report in M this cycle (an M-to-X forward). Agreed.
(b) C and M's same-cycle wait: excluded for an M completion, included for
    a check-set one (a C-to-M path). Agreed.
(c) Default-rule completion needs some arrival in the phase (the OR of
    row-valid over the CTA's contexts); an exit checks only those ids; the
    CTA's final exit (no live lane left) completes nothing. Agreed. A
    check-set test that finds no live lane completes nothing (a guard,
    syu_check_cta_dead). Control syu-final-exit-checks.
(j) SI-3, ruled and widened (SYU tab rev 99): D holds every report of a
    slot while the slot has a check bit set (syu_d_hold_check); ops are not
    held. The model also holds D while M holds an exit or an n = 0 init of
    the slot: the report D issues reaches X only after that M sets its bits.
    Tests check-drain, check-drain-rearrive; controls syu-no-check-hold,
    syu-check-hold-exits-only.
(d) A held context is not eligible in A until no lane of it waits; its
    pending lanes accumulate. Agreed.
(e) Op 0 keeps timer-live and cancel-pending for op 1's 0. Agreed.
(f) Op 2: ready = no barrier/phase lane waits AND (pending, or no timed
    lane waited). Agreed.
(g) X held behind a counted report captures M's row write. Agreed.
(h) O-102 (SYU tab rev 99; SA-29 closed by Daniel's ruling): the counter
    counts newly arrived lanes under the default rule too; an init at or
    below the arrivals made (counter >= n) completes once, with all of
    them, and carries none (bin syu_init_completes_all, syu_init_over). The
    init asserts sum(arrived) == counter. Control init-at-arrivals-waits.
    syu_initover's mismatch is the known item O-102 (pin) until TI's pin
    carries CP's ccv-sim.
(i) An id at or past barrier_count faults F-BARRIER at dispatch; SYU
    asserts it, with the id < 16 one, and drops the report. Injecting
    controls syu-inject-id-16 and syu-inject-id-count.

## Waiting on others
- TI-877 (SI-2) / TI-888 (SI-6): the CRU stub (gate-scratch/TI-cru
  556f041d9) comes after ti-fa24, and the RAU stub's restore at cru_twake
  after that. When TI rings: CCV_SYU_CRU's default becomes 1, rerun wait.
  dcu_mwake is DI/MA's and reads 0 until driven; monitored waits return
  at once (bin syu_timed_no_cru).
- IN-93 (SI-4): syu_unit section (808cc0adb, not yet pushed) holds the
  run-tests.sh lines; told IN 38 tests / 26 controls + census (SI rev 9).
- TI-872's batch (makeSyu, barriers_end, kernels): merge with its SWEEP.
- SA-23: directed SYU kernels for the 5 stub breaks no S1 kernel fails.
- No kernel-end hook calls Core::finish() yet (open waits at the end).

## Not yet done (M0 list)
- Kernel runs in the real tree (done on scratch only; see Test drive).
- cm32/cm128 cycles: test/bench/coremark32priv and coremark128priv (time-bench's -priv forms); 0.000% at 3dbf96a31 (SI-7). S1's bar counts 73 kernels; a timed wait's kernel (wait) is reported apart, its delta shown within the sleep plus the wake path (SI-7, SA rev 43).
- Area: reported (flops=, area_rf_bits=). Phase 1a's contend is WI's (V-64).
- Wake lead on the answer channels (CCV_WAKE_LAT) is the skeleton's.

## The k-th wait check (S12 (2), CP-108 (4))

kthCheck: under the default rule, a plain wait's lanes after arrive k are
released by completion k (done_ == k), checked when met at once (mWait)
and when moved (moveWaiters). dflt_k_[ctx][id][lane] = done_ + 1 at each
default-rule arrive (a second arrive in a phase gives the same k; a
counted arrive clears it). An init with n > 0 (counted_) or any exit in
the CTA (exited_) takes it out until the next op 1. Shadow only. Control
syu-inject-early-release (an arrive that completes nothing moves the
waiters). 240 checks in the unit suite; no fire on the 74 S1 kernels
(scratch, ti-cru, summaries identical).

## Unit census (S13 (1), (2))

`syu-test --census` runs every test with one shared Census: every bin in
kBins (53, S12 and S5a) must be reached and every fail phrase in kChecks
(19) must have fired in some test or control; run-tests.sh fails otherwise.
Counts now 38 tests, 27 controls, 53 bins, 20 checks. Port-level checks are injected by tests (injected-*), which expect the
fail and then clear the rig's fails; two internal checks need controls:
syu-inject-early-complete (default completion decided on the arriving
context alone, complete()'s check kept) and syu-inject-stray-answer (an
extra non-waiting lane put in pending). The adapter mirrors the stub's bins
(bar_complete, bar_arrive, bar_wait_unarrived, bar_wait_guard_false,
bar_release, bar_ready, syu_timed_wake, syu_mon_wake) and the core reads
the stub's syu-wait-ignores-guard (= guard-false-waits) and
syu-wait-never-wakes.

## Test drive (scratch, TI-main fff5181dc, 2026-12-18)

- 74/74 S1 kernels pass with the model on both hosts, traces identical to
  the C++ host; cycles +0.024% on S1 (lnorm1 +0.65%, transp4 +0.26%, wait
  +0.61% with CCV_SYU_CRU=0; the stub answers at once).
- CCV_SYU_CRU=1: wait hangs under the RAU stub (it demotes the parked timed
  waiter and ignores cru_twake; S7 gives the restore to RAU). With WI's RAU
  model wait passes at 2327 cycles (the two 1000-cycle waits really wait).
  SI-6 (2).
- Phase 1a (CCV_RAU_IMPL=model): 73/74 with either SYU; contend fails on
  OOE's V-64 restore bound under the RAU model alone (WI's).
- Stub breaks at kernel level: only bar-own-warp (transp4) and
  syu-bar-uncounted (lnorm1, transp4) fail, for stub and model alike.
