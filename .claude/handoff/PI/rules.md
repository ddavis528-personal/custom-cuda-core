# PI working rules (moved word for word from PI.md, IN-35)

## Working rules beyond CLAUDE.md
- Base: main at bf2a7776 (ce6eb9b3, ti-rau1, is in it), merged with WA's
  56253097 (PI tab, roster line, pca-impl.md at tab rev 83). Merge others
  with `tools/sweep-merge.sh`; on "unsettled", a hand merge of only the
  named files, with git merge --no-commit under a timeout.
- Push only via `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-d7928e6a-vw8cq0
  tools/gate-push.sh` (SCOPED: it fetches CI's synth-cache, so cg/ngd
  resynthesise only touched units), then `tools/gate-wait.sh` as a
  background task. Never ungated, never regen + bare verify.sh, and NEVER
  --full, after a SWEEP-n merge too (IN-18, Daniel 12-11): --full clears
  the cache, ~6.5 h (cg and ngd now run apart) vs ~2 h scoped. Only SW's
  sweep and releases take the full gate. The daily task's prompt says so.
- 4 cores / 15 GB: gate with `CCV_JOBS=2` (4 jobs OOMed check-cg for WA).
  Toolchain installed in this container (Verilator 5.052, 2026-12-02).
- Own only sim/pca/, test/pca/, rtl/pca/ (once WA's Phase 2 lands), the PI
  tab, and `<module>.ngd.json` files (numbers are WA's). Schema, params,
  stubs, generators, kernel.cpp make*, blocks.list, events.json,
  check-kernel/check-skel/check-sv-hosted = rows to TI. Gate, verify.sh
  sections, gate-scope, lint, formal flow (pca_formal, SECDED proof), sweep,
  CI, notice.py, hooks/agents = rows to IN (TI-764, Daniel's split; IN tab,
  .claude/handoff/IN.md). Architecture, budgets, partition, exit criteria =
  rows to WA.
- Model follows the PCA tab, not the stub (WA-23 (a)): keep a killed warp's
  places for RAU, ack only once every credit is home. Decisions from own
  receivers and registered state only; oracle for checks only.
- Refusals become RTL assertions in a bind file too (WA re WI-24 (2), tab
  rev 83). Row credit on ccv_rcu_pca_mig leaves PCA from a flop at 0 NGD
  (AR 487; never FLOPPED 1 PULSE 0).
- Read register rows via `register-reader`; red gates via `gate-triage`.
- Read the ISA from the pinned snapshot (tools/compiler.lock 6536de5 = v1.8
  era); v1.9 (O-88..O-94, IS-28) is on IS's compiler branch 8d23f02.

- Sweep integrator ACTIVE since SWEEP-1 (TI-714; docs/sweep-integrator.md):
  SW merges every branch; PI never merges other agents' branches. After each
  SWEEP-n (SW tab), merge the source commit it names (never release) with
  sweep-merge, gate, push. gate-push refuses a branch lacking both of the
  last 2 releases' sources. A conflict SWEEP-n names in our files: merge the
  source, settle, gate, push. Daily task (trig_01MmZit7vdodk53aSzPFTW9G)
  already edited to match. PI never runs the integrator sweep.
- rtl/top/g: deleted on purpose by the gate's regen (tools/genout.py; TI-737,
  TI's 2a759026). NEVER restore it (Daniel, 12-05). PI committed the deletion
  (PI rev 21, notice to TI). If a generated file vanishes after a gate, commit
  the deletion; it is genout's, not a fault.

## Formal triage (fv_eng)
- When an all-at-once k-induction is UNDECIDED, check each assertion's
  step alone with the rest assumed: $S/diag1.sh DIR NAME (base.il from
  m.ys lines 1-11, chformal -assert2assume on all but c:NAME, abc ind).
  Split a failing assertion's conjuncts to find the missing helper. smtbmc
  induction is far too slow on fv_eng; don't use it.
- Scratch branches (Daniel, in conversation): PI may push to
  gate-scratch/PI-pca only the block top (granted earlier) and the FA-8
  RTL (rtl/pca on beats, for TI to merge into TI-917's one gate; granted
  2026-12-19). Also, standing (Daniel, 2026-12-22): saving PI's own
  work so it is not lost (retired worktrees' diffs and tarballs, scratch
  results) goes to gate-scratch/PI-pca without asking; it is under
  archive/pi-wt-retired/ there (44e9803dc). Not gate-scratch/TI-mig, nor any other branch, without a
  new grant. Push there with a plumbing commit-tree and a temp index,
  never by committing from a scratch worktree.

- Never ask Daniel to clean up PI's disks or files (Daniel, 2026-12-23:
  "I do not own maintenance in your area"). What a safety check will not let
  PI remove stays, unless it costs real disk; then raise it with IN.
