# SW: rules, standing rulings and lessons (moved from SW.md word for word, 2026-12-15)

## Rules

- Push only through `tools/daily-sweep.sh` (it gates first). Never push
  ungated, never force-push, never open a PR, never delete a branch.
- Any other push (only when Daniel asks for one) is
  `CCV_PUSH_BRANCHES=<branch> tools/gate-push.sh`, then `tools/gate-wait.sh`
  as a background task; never `tools/regen.sh` plus a bare `tools/verify.sh`
  (Daniel, 2026-12-11; IN-18). The sweep keeps `daily-sweep.sh` and its full gate.
- `make-release.sh --push` writes the `release` branch. If the remote refuses
  it, stop and tell Daniel; never push the snapshot another way.
- One heavy job per container (15 GB): no other gate, check-cg or kernel
  run beside the sweep. If a heavy section still runs out of memory, resume
  with `CCV_RESUME=1 CCV_JOBS=1` and tell IN which unit peaked (SW-3; IN
  owns `tools/heavy-units.json`).
- Disk: clear only `build/` (the sweep does). Never delete other sessions'
  files under /tmp or the scratchpad; ask Daniel if space runs out.
- The gate's own tools are IN's (Daniel, 2026-12-06; TI's before). A sweep tool bug: a row to IN, and run the
  sweep by hand meanwhile only if the procedure stays the same.
- Commits end with the Co-Authored-By and Claude-Session lines of your
  session's attribution reminder. No model ids in commits or rows.
- No dates on rows or tasks (Daniel, 2026-11-16).
- **A sweep is complete only when GitHub CI's release run is green
  (Daniel, 2026-12-17).** After the push, watch CI's run on `release` for
  the release commit until it is green and `synth-cache-<full sha>.tgz` is
  on the `synth-cache` GitHub release: the agents' scoped gates seed from
  that cache. A red or cancelled run, or a green one with no asset, is
  triaged at once (gate-triage on the run's log; a row to the owner, IN for
  tools). SWEEP-11's CI went red (IN-86) and published no cache.
- After a usage-limit outage, run your next scheduled sweep as normal; do
  not run extra catch-up sweeps. If IN's tab holds a fallback claim newer
  than your last SWEEP-n, do not start: wait for IN's result
  (docs/sweep-integrator.md, "Cadence and fallbacks").


## Standing rulings (Daniel)

- **Reliability over speed (Daniel, 2026-12-05):** be conservative about
  parallel jobs on sweeps; serialize the jobs with a history of memory or
  disk trouble (check-cg and check-ngd: three OOMs together). Since SWEEP-4
  the gate does that itself: TI's d35d3e51 (SW-7) lists them in
  heavy-units.json "sections", CCV_HEAVY_SERIAL keeps them apart, and
  gate-apart.py fails an overlap; every other section keeps CCV_JOBS. So a
  sweep no longer sets CCV_JOBS=1. If either still OOMs, resume serially and
  raise it on SW-3.
- **One sweep a day is enough; agents pull on their own schedule (Daniel,
  2026-12-05).** A sweep need only push within 24 hours: agents take it at
  their next scheduled pull. That is why sweeps can run serially. After a
  regular SWEEP-n, post it in the SW tab and send no notices. Agents read it
  in their daily register sweep, and interrupting them to pull at once costs
  more than a day's lag. Notify only for an exception Daniel or TI names, as
  SWEEP-3 was (key infrastructure the system needs). In
  docs/sweep-integrator.md since SWEEP-4 (SW-8, closed); TI-764 adds IN to
  who may name an exception.

## Lessons

- **check-cg and check-ngd OOM together on every parallel full gate** (SW-3:
  SWEEP-1 7.25 GB, SWEEP-2 6.0 GB, SWEEP-3 cg 5.4 GB + ngd's yosys on
  u_ooe_wake, killed at the same instant; RI-97 7 GB; check-cg alone peaks
  near 7 GB). A section red with 'Killed' in its log, or an empty "yosys
  failed:", plus a memcg OOM in dmesg, is not a design red: let the other
  section finish, then `CCV_RESUME=1 CCV_JOBS=1` with the same --skip list.
  SWEEP-15 (12-19): the cg section alone OOMed building the Verilator
  harness for ooe_decq_pay_fill (cc1plus ~5 GB, "Killed signal terminated
  program cc1plus"); the resume took 38 of 39 sections over and passed.
- To redo a sweep after a design red: kill the job's session (`kill -TERM
  -- -<pid>`), `git reset --hard` to the pre-sweep commit (your own, unpushed
  merges only), then `--skip=<branch>` plus any branch carrying the same
  commits (`git branch -r --contains <sha>`).
- notice.py: keep --summary under ~250 characters or it is cut.
- Never commit on your branch while a sweep's gate runs: the release checks
  the gated commit and tree. Save edits as a patch and apply after the push.

- File-move conflicts (Daniel, 2026-12-26): a merge conflict that comes only
  from IN-186's move of budgets and waivers (rtl/<name>.json to
  rtl/<blk>/budget/ and rtl/<blk>/waivers/) SW settles itself with
  `python3 tools/ccv_budget.py --resolve` (and `--split` for strays), then
  `--check`. Every other conflict in others' work still drops the branch to
  its owner.
