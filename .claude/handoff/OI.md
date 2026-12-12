# OI handoff (OOE model and RTL)

Trimmed 12-12 (Sat). The old 168 kB file is in git history (last commit touching
.claude/handoff/OI.md before this one) and in $S/OI-old-1212.md.
S=/tmp/claude-0/-home-user/f45e5bc5-a4af-595e-a4dd-e1d6ad6f715c/scratchpad

## Now (most urgent first)
1. pf55 (/home/user/wt-pf55, branch oi-pf55 = 03f633e08 on 16ffd15b6 rau_admit restored to release's
   decl order + declare-ratchet entries + ccv_slang COMPAT flag; on 01da5a43f = SWEEP-7 merge on cb6080bd0).
   Last gate cb6080bd0 RED only on logic depth: miu_pass 25.1 (MI's e430edc61; MI-191 fixed in 86a66d777,
   24.7, NOT yet on origin/ccr-58815650-0ch1hh as of last check) and rau_admit (fixed, 23.5).
   When 86a66d777 lands: merge it into wt-pf55, lint, setup-toolchain.sh if needed, gate-push per IN-18.
   Then IN rows: check-ooe-unit list 98->101; IN-25 after depth.sh. (COMPAT=[] row no longer needed.)
2. L1 (OA-645) in $S/wt-oa640, UNCOMMITTED as of writing: RS two-stage late count (8-entry partial
   sums plr/pcr/plm/pcm registered on ps_en, then sum + max(conf-F,0) into flr/flm on lt_en), late hold
   lf = free & ~conf into tk_nx, lhv flop in rcu_en/miu_en, rsf_l |= psv. Model: rs_late_lag default 1;
   rs_lhold_ (non-prompt frees only) feeds rs_prev_late_; ALLOCATOR (ooe_core.cpp ~1695) now skips
   rs_prev_late_ (before, the knob only changed counts: RH's 0.000% priced counts only; the hold only
   changes which entry, not how many); RenEvents rs_late_prev = prev2 under lag; rs_tb late check uses pm.
   ooe_test: TI-24 drained check skips pc_kept (latent harness bug, failed at lag 0 seed 53 too); N-b soak
   and testCogrant pin rs_late_lag=0 (schedule-tuned, beside sq_free_late=false; OI-350 dips).
   cfnow (ooe_core.cpp ~1745) now counts a timed wake due this cycle as final (fin = late ||
   (!on_completion && now+skew >= late_at)): the model squashes before advanceWakes raises it, while
   RTL cfin is up; this fixed the trio mismatch (and its no-force/no-hold controls). rencred uses
   rs_late_mid. testMapWait runs seed 91 at rs_late_lag 0 (no seed in 800 drops a waiting map at a
   kill under lag 1; ratmap kill-map-send still caught). L1DBG debug removed; lint clean.
   cf_fin also carries that squash-time final bit (rsFree sets it; confirmPass ORs), so rs/rnrs
   benches drive cfin as ooe_wake would. testSlotRandom's launch skips warp ids another slot holds
   (map-scan seed 173 "demote of warp 7 in state 4", pre-existing harness bug). Suite PASS; rs PASS;
   l1-rtl3 failed only rs/rs-no-decode/rnrs (before the cf_fin fix); l1-rtl4 full run-rtl PASS (every control caught). Committed in wt-oa640.
   NEXT: check-ngd ooe_rs (was 45.7 from the late count), check-cg ooe_rs; tell OA the allocator hold.
   NEXT: fix remaining benches, commit, check-ngd ooe_rs (was 45.7 from the late count), check-cg rs.
3. OI-363 written (rev 559) to OA, notified: (c) rename 23.8 carry-select, ren2 24.3, Rename flops
   2314; L1 priced; (b) sched 28.1 over caps -> asked budgets/direction. Await OA.
   Merged-tree numbers came from $S/wt-mb (oi-merged-b = pf55 + SWEEP-7 + oa640 + rau fix).
4. ooe_rs CG-2: el_cq02h enable 8.6 NGD (>8), within allowance: cut it.
5. Then pieces (f), (i), (h), (j), (l), (m), (k), (e); then the ratchet.
6. OI-354 remaining; OA 640/641 BLOCKED on atomics in OOE RTL as a whole.
   Next OI id OI-364. OI tab rev 559.

## Working rules
- User is DA (Daniel). Continue OOE RTL until blocked; ask only at key decisions. Long perf runs
  -> RH (session_01QPk2jvfKM1V5rRfip8FC86). OA owns microarchitecture and budgets; DA waivers.
  Approvals in force: interim waivers ooe_rob_w CG; interim NGD caps ooe_go (pl 27.3, ha 28.1).
- PUSH (IN-18): commit in the worktree, then from it, output redirected, `< /dev/null`:
  `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-57eff422-5tdecg tools/gate-push.sh` (SCOPED; no --full).
  Exit 5 -> `tools/gate-wait.sh <job log> 2>&1 | tail -6` run_in_background, timeout 7200000;
  "waiting" -> rerun; exit 4 -> relaunch with CCV_RESUME=1; red -> gate-summary.py / gate-triage.
  Never regen + bare verify.sh; never verify.sh --changed by hand; never push manually or red;
  no PRs. gate-push refuses unless the branch carries one of the last 2 releases' source trees.
  `git merge origin/release` is refused (unrelated histories): never merge release.
- One gate or heavy job (check-ngd, check-cg, depth.sh) at a time; light benches beside it OK,
  never two runs sharing a build dir. Never edit a worktree a gate/bg-run reads.
  bg-run: `cd /home/user/custom-cuda-core && tools/bg-run.sh <name> <script> < /dev/null`
  (chmod +x; log /root/ccv-logs/<name>.log ends CCV-JOB-EXIT n). Waits: timeout 110 bash -c
  'until grep -q X log; do sleep 5; done' in a for loop. Never pgrep/pkill -f; never TaskStop
  bg-run or gate-wait.
- NGD tracing: $S/ngdpath.py <build/ngd/u_<unit>/map.blif> rr | in:<port>; DETAIL='<flop>' per
  gate; units kept with CCV_KEEP_UNIT_BUILD=1 (scripts $S/ngdp.sh family). A kept copy register
  with the same D and reset is merged back: invert it or change its reset.
- Ownership: TI schema/params/rtl/top/common/clk/macro, generators, check-kernel/skel/sv-hosted;
  IN rest of tools/ (verify, check-cg/ngd, heavy-units, lint, gate tools); OI sim/ooe, rtl/ooe,
  test/ooe. Schema change = TI row; gate request = IN row. ccv_ooe.tp.txt only shrinks. Ratchets
  and caps only fall. Never weaken a negative control.
- Handoff: edit only this mirror (custom-cuda-core), cp to a worktree to commit; never commit in
  /home/user/custom-cuda-core. No dates on rows or handoff items. Commits end with
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com> and the Claude-Session line; no model
  ids pushed. Run `python3 tools/lint-rtl.py -q` before any gate-push.
- Register: write only the OI tab: cells json [title, Re, summary ending "Needs: X", details] ->
  `python3 $S/row.py f.json > payload.json` -> mcp__Claude_Docs__update ref node 384bc26c-cef6,
  container project JApHYjaUESeq8tsGMGXMU5, engine prose. Notice via notice.py compose, send_message
  priority later, only for an ask. OA session_01TbX2MyX6quhjarDR7J2bMR (tab 4c6a3151-83eb).

## Daily sweep (scheduled task trig_01RHTzEomNoTP7mgfQxaNkmm)
Read tabs since bookmarks (register-reader), answer OI Needs, merge the newest SWEEP-n source,
gate-push + gate-wait; `python3 tools/setup-session-home.py --check`; pings Friday, pong check
Saturday. 12-12 (Sat): Friday's 15 pongs all checked ok.

## Register bookmarks
OA 646, TI 766, AR 508, MA 500, DA 142, RA 213, MI 215, DI 223, WA 136, OI 559, WI 93, RI 136,
SW 25, IN 20, PI 28 (IN tab a6dde2ca-33a6).
