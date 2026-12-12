# OI handoff (OOE model and RTL)

Trimmed 12-12 (Sat). The old 168 kB file is in git history (last commit touching
.claude/handoff/OI.md before this one) and in $S/OI-old-1212.md.
S=/tmp/claude-0/-home-user/f45e5bc5-a4af-595e-a4dd-e1d6ad6f715c/scratchpad

## Now (most urgent first)
1. GATING pf55: job-gate-push-20261212-053350-13479 (tip 69d63e39e in /home/user/wt-pf55, branch
   oi-pf55 -> ccr-57eff422-5tdecg). Adds on 97aa01b3a: 020c532db (rob_w vhn CG-1 reset outermost;
   ooe_test control lines exact for sq-gap-1/ath-late/dp-no-exempt; budgets as owner: ooe_rs
   grp_code arrival 10->9, rename/rat po_dst 2->1.5, both were 25.0x NGD-3), merge TI
   ccr-183cc441 (DI pins; walkthrough ours), merge ccr-3b6f25a5 (special sweep for Yosys 0.71:
   rau_admit caps, TI-781 parked-line CE; declare-ratchet kept OURS = empty, lint clean).
   Previous gate's other reds: miu_pass NGD 25.1 (MI; not capped in ratchet: may still be red),
   rau_admit (should be capped now), coremark128 CE (TI-781 should settle). If red outside OOE:
   attribute (MI for miu_pass) and raise a row; gate-wait with tail -6 in background.
2. After the push: register rows to IN (check-ooe-unit list 98->101; ccv_slang COMPAT = [];
   IN-25 answer after depth.sh in wt-oa640).
3. Piece (a)+(c) in $S/wt-oa640 (branch oi-oa640-wip): 7bde5426d piece (a) step 3; 21fe981b1 piece
   (c) WIP (ooe_conf.svh; RS cn/cy/flr/flm/rsf_l; rename from cn/cy/fin; model sqcf: a squash's free
   of an entry RS confirms in the same cycle counts prompt; rs_tb late check + late-cap; rename_tb
   drop-confirm). Benches: rs 0 mismatches, rename all PASS (rename_tb rerun after the sqcf model
   change still owed: $S/rtlpart.sh). NGD: rename 28.2 (cn/cy/fin 28.0 at arrival 0), RS 45.7
   (late popcount); RS with (a) alone 27.2 ($S/wt-pa worktree at 7bde5426d, scratch).
   OI-361 WRITTEN rev 557 (answers OA-643 (a): nothing to price; asks OA L1/L2 for RS late, P1-P3
   for rename prompt), rang OA. Waiting on OA. Then merge oa640 into pf55, re-measure ren2
   (oa640 predates ren2 carry-save) and Rename 1 flops, check-cg rename/rs DCGE.
4. Then pieces (b), (f), (i), (h), (j), (l), (m), (k), (e); then the ratchet.
5. OI-354 remaining; OA 640/641 BLOCKED on atomics in OOE RTL as a whole.
   Next OI id OI-362. OI tab rev 557.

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
OA 644, TI 766, AR 508, MA 500, DA 142, RA 213, MI 206, DI 223, WA 136, OI 557, WI 93, RI 136,
SW 20, IN 20, PI 28 (IN tab a6dde2ca-33a6).
