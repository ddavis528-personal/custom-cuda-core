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

## Timing (S1)
A report landing at t (R) does D at t+1, X at t+2, M at t+3, C at t+4, A
(the send) at t+5. A wait met at once reaches pending at M and is sent at
t+4. Find-first per channel can push a second context's answer a cycle.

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
- C excludes the wait lanes M recorded this cycle for an M-origin
  completion (X already saw it) and includes them for a check-set one.

## SI-1's gaps, as SA ruled them (SYU tab S5a, rev 97)
(a) Count rule: X's need = n - counter reads the counter (and n) after the
    same-entry report in M this cycle (an M-to-X forward). Agreed.
(b) C and M's same-cycle wait: excluded for an M completion, included for
    a check-set one (a C-to-M path). Agreed.
(c) Default-rule completion needs some arrival in the phase (the OR of
    row-valid over the CTA's contexts); an exit checks only those ids; the
    CTA's final exit (no live lane left) completes nothing. Agreed, plus:
    an exit waits in X while its CTA's check set is not empty
    (syu_d_hold_check), so a pending check is never tested after a later,
    final exit; a check-set test that finds no live lane completes nothing
    (syu_check_cta_dead, a guard). SI-3 asks SA to confirm. Controls
    syu-final-exit-checks, syu-exit-skips-check-hold.
(d) A held context is not eligible in A until no lane of it waits; its
    pending lanes accumulate. Agreed.
(e) Op 0 keeps timer-live and cancel-pending for op 1's 0. Agreed.
(f) Op 2: ready = no barrier/phase lane waits AND (pending, or no timed
    lane waited). Agreed.
(g) X held behind a counted report captures M's row write. Agreed.
(h) CORRECTED. The counter counts newly arrived lanes under the default
    rule too. An init meeting the count completes the first ph * n
    arrivals (interim order SA-29: context, then lane, ascending); the rest
    keep their arrived bits and their waits stay parked (Completion.keep).
    M then rewrites each carried context's row, one a cycle, D held
    (syu_d_hold_init_carry), bins syu_init_carry_rewrite and
    syu_init_carry_multi_report. The init asserts sum(arrived) == counter.
    Control syu-init-carry-released.
(i) An id at or past barrier_count faults F-BARRIER at dispatch; SYU
    asserts it, with the id < 16 one, and drops the report. Injecting
    controls syu-inject-id-16 and syu-inject-id-count.

## Waiting on others
- TI-877 (SI-2): the CRU stub's side is on gate-scratch/TI-cru 556f041d9,
  after ti-fa24. On its SWEEP: CCV_SYU_CRU's default becomes 1. dcu_mwake
  is DI/MA's and reads 0 until driven; monitored waits return at once.
- SA-29 (IS, AR): the retire order of an init's arrivals over several
  reports. Interim: context, then lane, ascending.
- TI-872's batch (makeSyu, barriers_end, kernels): merge with its SWEEP.
- No kernel-end hook calls Core::finish() yet (open waits at the end).

## Not yet done (M0 list)
- Kernel runs on both hosts, bins against S12's list, cm32/cm128/S1 cycles
  against the stub, Phase 1a with WI's RAU model.
- S12's per-wait default-rule check (k-th wait released by completion k).
- Wake lead on the answer channels (CCV_WAKE_LAT) is the skeleton's.
