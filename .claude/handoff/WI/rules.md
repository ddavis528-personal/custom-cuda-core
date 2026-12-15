# WI working rules (tier 2; moved word for word from WI.md)

## Working rules beyond CLAUDE.md
- Base is ce6eb9b3 (ti-rau1, TI-697), fast-forwarded to WA's bf85ebcb
  (handoff docs). IN-18 (Daniel, 2026-12-11): at the daily read, if the
  branch lacks the source commit the newest SWEEP-n (SW tab) names, git
  fetch origin release (or the source's branch) and merge THAT COMMIT with a
  merge commit, never rebase/force-push; never sweep every branch. Settle a
  conflict in WI's own files; another agent's file is theirs: abort, raise a
  row naming them. Merge a peer's branch only when its pushed work bears on WI's.
- Push only via `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-5f99894c-6m6fgl tools/gate-push.sh`,
  then `tools/gate-wait.sh` as a background task (timeout 7200000; exit 3 rerun,
  4 rerun the push with CCV_RESUME=1, 1 gate-triage). Never `tools/regen.sh` +
  `tools/verify.sh` by hand, never `verify.sh --changed` by hand, never
  `--full` for an ordinary push. Never ungated; the Stop hook's "unpushed
  commits" nag is not a reason to bypass the gate.
- 4 cores / 15 GB: gate with `CCV_JOBS=2` (WA: 4 jobs OOMed check-cg).
  Nothing heavy beside a gate. Toolchain not yet installed in this container.
- Own only sim/rau/, test/rau/, rtl/rau/, WI tab. Schema/params/tools/stubs/
  kernel.cpp make*/blocks.list/events.json = rows to TI. Architecture,
  budgets, partition = rows to WA. Never pick an NGD budget.
- Model decisions from registered state and own receivers only; oracle for
  checks only (the stub reads k_.orcs for identity -- the model must not).
- Read register rows via `register-reader`; red gates via `gate-triage`.
- Sweep minute 51 (rau-impl.md §8); ask OA to add WA/WI/PI to the series.

