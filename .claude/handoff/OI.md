# OI handoff (OOE model and RTL)

Trimmed 12-12 (Sat). The old 168 kB file is in git history (last commit touching
.claude/handoff/OI.md before this one) and in $S/OI-old-1212.md.
S=/tmp/claude-0/-home-user/f45e5bc5-a4af-595e-a4dd-e1d6ad6f715c/scratchpad

## Now (most urgent first)
1. PUSH pf55 (branch oi-pf55 in /home/user/wt-pf55 -> ccr-57eff422-5tdecg). Contents past
   8af7c868a: 9ed01af96 check-ooe-unit controls 98->101 (ath-late dp-no-exempt sq-gap-1; file is
   probably IN's: tell IN); 11 peer merges + TI ccr-183cc441-doowtf (check-kernel IMPL_PINS conflict
   took OURS: dcu=model,miu=model lnorm1 demote=394; slotform dcu_evict=51; slotform dcu_evict=57
   frame_lookups=64; TI had 384/50/56/66; NOT re-measured) + ccr-888218a3; 7ba79cd89 (ooe_rs named
   enables, sqd CG-3; rob_w alo_en); NGD commit (ren2 tgt carry-save; decq rk_cq02h staged ranks,
   coh_cq02h one-hot counts, hpb_cq02h head copy of pos/busy (busy inverted, else merged);
   rob_w hr = ~&vhn_cq03h copy of v; ren1n q_nk_cq01h width decode from rename flops nq_k/nr_k;
   decq cg-build PF 118; declare-ratchet emptied (DI's dcu_rarb fix) and tools/ccv_slang.py
   COMPAT = [] as lint demands: IN's file, tell IN); merges of 5f99894c, 80102643, miu-dcu spec.
   Measured: ren2 22.7, rename 24.7, decq 24.5 (then dropped tkon: it loaded deq_k -> NGD-3 25.4;
   ngdt re-measure), rob_w 31.6 f2f / al_n 26.6 / cm_tag 26.4 / fl_m 25.8 (all within ratchet caps;
   dn_tag, dn_row, ev_miu gone). TODO before push: remove ngd-ratchet entries the gate says now
   meet (decq NGD-3 deq_t_cq01h; rob_w NGD-7 br, cmp_q, rsv); check-cg decq/rob_w/rename (new
   flops); rerun test/ooe/run-rtl.sh (rtlb ran while I edited decq: rerun); lint; gate-push.
   Expected red outside OOE: rau_admit NGD-1 26.1 / NGD-3 dead,kph (RAU's); kernel coremark128 CE
   parked line (DI); occmo3 (AR 457 concurrent RAU) and pca-place --break: TI's branch alone passes
   check-kernel (kti), merged tree re-run is kmg ($S/wt-ti at 182442c8e, /root/ccv-logs/kmg*.log):
   attribute to the merged branch's owner if it fails there.
2. Register rows to write after the push result: IN (check-ooe-unit list; ccv_slang COMPAT;
   OI-359 = IN-25 answer once depth.sh runs in wt-oa640); OA (piece (a) frame: ren2 stage-2
   payload cannot close at cq03h: fill mux lc1 fo130 + 16-way AND-OR 13.3 plus imm-kind decode,
   select, port steer ~13 = 28.8; ask payload a cycle later (ren2 regs cq04h -> RS pay_cq02h) or
   another frame). Next OI id OI-359. OI tab rev 554.
3. wt-oa640 ($S/wt-oa640, branch oi-oa640-wip): 9a5e41315 IN-25 depth.sh (not run: heavy),
   60bef045e redir wid/ep1, 91cf6904d RS PW 182, 95ad2b14e/16ec0ae92 piece (a) steps 1-2
   (excluded from pf55 until OA answers the frame), b173ab69b (cherry-picked to pf55).
   After the push: run depth.sh there, merge all but piece (a) into pf55, answer IN-25.
4. Then: piece (c) design question to OA; then pieces (b), (f), (i), (h), (j), (l), (m), (k), (e);
   then the ratchet (DA: finish the top, then clear the ratchet, then the rest).
5. OI-354 remaining; OA 640/641 (demote hold dp + A1 gate, V-70 bench assertions and controls
   gate-all/gate-none) BLOCKED on atomics in OOE RTL as a whole.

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
OA 643, TI 766, AR 508, MA 500, DA 142, RA 213, MI 206, DI 223, WA 136, OI 554, WI 93, RI 136,
SW 20, IN 20, PI 28 (IN tab a6dde2ca-33a6).
