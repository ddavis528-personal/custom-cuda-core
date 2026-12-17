# SI: the SYU model's cycle semantics, choices and gaps

Read before changing sim/syu/. Spec: SYU tab rev 96 (syu-spec.md).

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

## Choices the spec leaves open (raised to SA as SI-1)
(a) Count rule: X's need = n - counter reads the counter (and n) after the
    same-entry report in M this cycle: an M-to-X forward of the entry.
(b) C and M's same-cycle wait write: exclude for an M completion, include
    for a check-set completion (a C-to-M path in the RTL).
(c) Default-rule completion also needs one arrival in the phase (any
    row-valid of the CTA's contexts at id); otherwise an exit's check of
    every id, and the final exits, complete ids no warp used, and
    barriers_end differs.
(d) A held wait's ooe_rel goes only when no lane of the context waits at a
    barrier or phase, so guard-false lanes of a held wait do not answer it
    early (one answer per held wait).
(e) Op 0 keeps timer-live and cancel-pending: S7 says op 0 clears "its
    contexts", but S9 needs timer-live to survive to op 1's 0.
(f) Op 2 with pending lanes and dropped timed lanes: ready-pending =
    no barrier/phase lane waits AND (pending != 0 OR no timed lane waited).
(g) A report X holds behind a counted report captures M's write to its row.
(h) Init completing with a carried counter (counter >= 2n or a remainder):
    the carried arrivals' lanes are cleared with the phase, so their waits
    pass at once. M0 addendum; check against ccv-sim's syu_initover.
(i) A report naming an id at or past its CTA's barrier_count fails.

## Waiting on others
- TI (SI-2): the CRU stub takes ccv_syu_cru_wait (one a cycle, twake at
  max(c,1)+1, 0 cancels, AR 560) and drives cru_twake; dcu_mwake has no
  driver in the skeleton (DI's DCU model). Until then CCV_SYU_CRU=0 (the
  default): timed and monitored waits return at once, bin syu_timed_no_cru.
- TI-872's batch (makeSyu, barriers_end, kernels): merge with its SWEEP.
- No kernel-end hook calls Core::finish() yet (open waits at the end).

## Not yet done (M0 list)
- Kernel runs on both hosts, bins against S12's list, cm32/cm128/S1 cycles
  against the stub, Phase 1a with WI's RAU model.
- S12's per-wait default-rule check (k-th wait released by completion k).
- Wake lead on the answer channels (CCV_WAKE_LAT) is the skeleton's.
