# PI open work in full (the front page points here)

Earlier versions of this list are kept word for word in history.md: "Open
work before step 3b", "Open work items 1-2 before the kill", and "Open work
as it stood after the wakes and clock enable" (fv_eng's kill, TI-857, the
kill RTL, PI-26, the wakes and clock enable). Everything in them has landed.

## Landed since (detail on the front page, items 0-3)
- Block top ccv_pca (8e9f1b44c), svh harness (6f5e30ef8), pca_div merged
  into pca_eng (PI-28), SW-14's killed_between fix.
- FA-8: rtl/pca on 212-bit beats (TI merged 6e8eba06c, TI-935); beats
  native in sim/pca's core (d92cba2e1). PI-37 closed.
- Watch items closed: IN's pca_stats section is in tools/verify.sh
  (job_pca_stats), and the SECDED proof e93106e7 is in SWEEP-16's source
  (352776bde, merged as df900f592).

## Open work, most urgent first
0. PI-38 (WI): phase 1a. On WI's answer about at:<cycle> under the RAU
   model, raise a row to TI for check-kernel's two PCA lines (K9, ECC) if
   they need a new cycle or a pinned stub RAU. Rerun check-kernel with
   both models after WI's M0 flip.
1. Nothing else waits on PI. The next work comes in from the register: TI-840
   (FET mig beats 5 -> 4, derived CCV_FET_MIG_BEATS). Neither rtl/pca nor
   sim/pca counts beats by hand, so once it lands: merge the SWEEP that
   carries it, then run test/pca/run-rtl.sh, run-formal.sh, run-svh.sh,
   tools/check-pca-unit.sh, check-ngd and check-cg on pca_eng, and fix
   anything a fixed width shook out.
2. Scratch worktrees still present: pca-comb, pca-dq, pca-m0, pca-try and
   pca-rd hold uncommitted edits (keep; auto mode refused overwriting
   pca-rd); pca-base is the clean baseline. Never commit from any of them.
   Retired and removed (Daniel approved): pca-di, pca-rx2, pca-kill,
   pca-fa8, pca-beat, pca-sw14, pca-mrg, pca-acg, pca-mig, pca-top, and the
   plain directory /home/user/pca-a4. Their uncommitted diffs (all landed
   or superseded), untracked sources and pca-a4 without build/ were saved
   in the session scratchpad, wt-retired/ (README.txt names each base
   commit); the scratchpad is not durable.
3. Q3/Q9/Q15 scratch, for reuse: see history.md, "Open work before step
   3b", item 1.
4. Stray logs /rtl25.log, /rtl25b.log, /ngd25.log, /build.log in / (11 kB;
   the rm safety check refuses them): left in place. Never ask Daniel to
   clean up PI's disks or files (Daniel, 2026-12-23).
