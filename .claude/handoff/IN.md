# IN handoff (gate and flow infrastructure)

Session: session_01QPk2jw3NtEVZmPabxMgFrF. Branch: `ccr-3b6f25a5-rzr9cy` (custom-cuda-core and custom-cuda-complier).

Role created by Daniel, 2026-12-06, split from TI so that interface fixes
are no longer queued behind gate and flow work, and the reverse. Read
CLAUDE.md first (the gate, "Sessions working side by side"), then
`docs/sweep-integrator.md`, then this file. You change the machinery that
checks the design. You make no design, RTL, model, schema or params change.


Front page (tier 1, `.claude/handoff/README.md`). Detail, read when pointed to:
`IN/ownership.md` (every file IN owns, TI's side, the seam: before taking
a file), `IN/rules.md` (working rules in full, with the reasons),
`IN/first-session.md` (a fresh session's setup), `IN/history.md` (settled
state and TI's handover list: search it, don't read it whole).

## Rules on every turn (full text: IN/rules.md)

- Push only with `CCV_PUSH_BRANCHES=ccr-3b6f25a5-rzr9cy tools/gate-push.sh`,
  then `tools/gate-wait.sh <log>` as a background task (timeout 7200000;
  exit 3 wait again, 4 rerun with `CCV_RESUME=1`). Never ungated, never to
  release, no PRs, no force-push. Ungated backup:
  `tools/gate-scratch.sh send-commit IN-slang`.
- Never edit a worktree while a gate runs in it. One heavy job at a time.
- Yosys 0.71 per Bash call:
  `PATH="$PWD/tools/shim:/opt/sby-0.71/bin:/opt/yosys-0.71/bin:$PATH"`.
- No bare `git stash`. Never weaken a negative control; every new check
  has a must-fail control and a mutant check.
- Register: write only the IN tab; ring only for an ask; never answer a
  notice with a notice; a DA decision only on Daniel's word. Bookmarks in
  `/home/user/in-register-bookmarks.json` (per-tab revs under `tabs`).
- Use absolute paths; don't `cd` between checkouts (each move re-injects
  that checkout's CLAUDE.md, about 6k tokens).

## Trees and runs

- `/home/user/in-formal` (branch in-formal): gates run here.
  `/home/user/in-handoff` (branch in-handoff): edits, merged into in-formal
  (`notice.py fresh`, then `git merge --no-edit -q in-handoff`) for each
  gate-push. `/home/user/custom-cuda-core`: the hook's checkout; bring it
  to origin after a push.
- Task 92 DONE: fea4ba0e7 pushed (SCOPED PASS 40/40; budget/ holds
  *.ngd.json, waivers/ every override and feedback declaration). IN-186
  written (rev 166, row .171732), Needs every implementer and architect
  plus SW; not rung one by one: SW's route rings them after the SWEEP
  that carries fea4ba0e7. Ring SW once, with the Re SW-24 row below.
- OI-509 DONE: f99537f91 pushed in e82be9948 (SCOPED PASS); IN-188
  (rev 168, row .174433) written, OI rung.
- AR 630 / TI-1006 DONE: 57253d1b8 pushed in c7fcd6687 (SCOPED PASS,
  ngd 6671s). IN-189 (rev 170, row .175047) written, Needs TI; TI rung
  with the two receive_budget faults (budget/ path; arrival vs 25 -
  arrival). AR not rung (nothing asked). The check is inert until TI's
  73e1dba01 (links.json "port": "out") reaches the branch.
  73e1dba01 is in rzr9cy now (SWEEP source 0b801f18a). TI-1028 (TI rev 1015):
  TI fixed both IN-189 faults in f75435230 (on TI's d2b046700, pin 78adcee);
  it reaches rzr9cy with the next SWEEP. Nothing asked of IN.
- Origin tip 2724b5c45 (SCOPED PASS): heavy-units ccv_miu (2bbba2317,
  SW-26, DI-318) and the ENOSPC scan fix (db57ac5a2). Rows IN-192..197 as
  before; IN-198 Re SW-26/DI-318 (rev 178; no ring); IN-199 Re MI-270
  (rev 179, last row .182516; MI rung). Next is IN-200.
- GATING (in-formal, job-gate-push-20261226-190934-24671, on 20e4d59a6:
  carries the SWEEP source 0b801f18a): 6c70f34ac gate-scope sim/dec/ ->
  rcu_ls + rcu_ls_read() unread check (EI-52 (4), IN-197). On pass: ff
  hook checkout; IN-200 naming the pushed commit, no ring.
- QUEUED after it: 9ec58114b ccv_budget (MI-270): --resolve skips an
  addition the blocks hold (both-sides text change reported), --check
  refuses a list identity twice (cg: module, rule, target, enable; macro:
  module, instance; else whole entry), split reports a non-JSON index.
  Gates iface, cg, ngd. On pass: row naming the commit, no ring (IN-199
  told MI it comes). (A first job,
  ...190912-24328, was stopped before its gate because fresh read stale.)
- HELD for OI: d3960f3fb on gate-scratch/IN-ibyp (on RI's 4d1a41a62;
  worktree /home/user/in-ibyp): check-rcu-unit holds byp-int-age2. OI
  merges it into oi-ibyp (IN-191, OI rung). Never merge it into rzr9cy
  before RI's commit is there.
- Daily 2026-12-26: register nothing new for IN; SWEEP-21 (06245bab4)
  carried; session-home matches; stale-release first seen on SW
  p8esoz, WI 6m6fgl, MA 664pgr (RH c22116ce again, idle since 12-19):
  row on the next report that repeats one.
- Earlier tip e82be9948 (was 249a5989b): the gate-combine fix (a84ed99af, SCOPED PASS
  4/40). IN-187 Re SW-24/SW-21 written (rev 167); SW rung once for IN-186
  and IN-187. Task 89 waits on SWEEP-22's release run: if its join is
  red SW rings IN; on green with the cache SW closes SW-24 and SW-21.
- Origin tip cef6227cf: SI-36 (CCV-L22 reads a core_clk block as its own
  statement, passes a reset stage by name; 140d237b2; RESUMED SCOPED PASS
  40/40). IN-171 written (rev 151), SI rung. Before it f0aabf5a7 (RST-2
  halves, IN-170).
- IN FLIGHT: 55a85a011 (Daniel 2026-12-23: reset flop stages may run on the
  ungated core_clk; guide's CCV-L22 + lint takes chained stages) gate-push
  job /root/ccv-logs/job-gate-push-20261223-064056-1450.log in in-formal.
  IN-172 (rev 152) recorded the ruling; no ring. On pass: nothing to write.
- DONE 2026-12-24 sweep: SWEEP-19 source merged and pushed (d17afe234);
  gate-scope maps tools/check-pca-formal.sh -> pca_formal (d28d59f69, pushed
  c458b6cde; scope report map gap). Last IN row now IN-178 (rev 159, node
  m8yvbw8rqgz.164126). First stale-release flags: WA, WI, SI, PI, MA (row
  only if flagged again).
- DONE: MI-262 / MA 707 outside-leg form pushed (cb3d97065); IN-182 (rev 163) asks MI to declare the ids.qid leg and MA to sign; MA and MI rung. in-leg removed (trial diff: scratchpad in-leg-trial.diff). Later IN task: retire the form once ccv_top checks the loop.
- SWEEP of 2026-12-25 (Friday): IN-184 (rev 165, close-out Re SI-38: e3d7b4d94 already
  fixed the empty log, in SWEEP-20's source). IN-185 (rev 165, last row node
  m8yvbw8rqgz.171286): reach found IS's pushed roster (p8esoz, both repos, 12-17)
  stale for EI/FA/FI/SA/SI; IS rung. CLOSED by IS (rev 251, re:IN-185):
  core branch carries SWEEP-20 source, compiler branch on CP's 13b4e26, roster current. PUSHED 3e1372adb (SCOPED PASS, 4 of 40):
  be8f88751 check-docs.sh -> prelude, ebb74e96c regated speed-up (per-file
  path-limited log kept: a whole-range log differed on 3 of 107 records;
  output identical to the old code, 7m50s vs 40+ min). Full report (313
  records, 16 min): 10.4% of 548 h section time re-gated peers' work; IN 11.1%,
  TI 12.5%, DI 16.9%, PI 17.9%; told Daniel. Task 69 remains: periodic report.
- DONE (Daniel 2026-12-25, tighten scope wherever possible; task 91): content-aware
  gate-scope scopes + check-docs generated-dir fix + CI three parts PUSHED cbe1e0214
  (SCOPED PASS 40/40). IN-183 (rev 164, last row node m8yvbw8rqgz.169939; FYI, no ring).
  Ruling in IN/rules.md.
- IN FLIGHT SW-21 (high: SWEEP-20 not complete until CI is green): CI split
  into gate (rest) --skip cg / gate (cg) --only cg + gate job joining with
  gate-combine.py --clean --commit --cache-into (57cc9bb04, pushed 3fc9a5c84).
  Measuring: dispatch run 51710336318 on rzr9cy (watch task polls 5 min).
  cg half 3h16m (its cg section passed; heavy-lock wait 13549 s summed),
  red only on check-docs `rtl/generated` on a branch's fresh clone (the
  2026-12-21 weekly's cause too; release trees carry generated files).
  Fix 78fa37874 pushed in cbe1e0214. Run 51770492251 on cbe1e0214 (three
  parts): cg 2h45m PASS, ngd 1h47m PASS, rest PARTIAL PASS 38/40 in 3h26m but
  its Tool-matrix drift step failed (matrix still recorded Yosys 0.33/SBY
  0.69), so the gate join was skipped. Fixed: db858240f re-records the matrix
  under 0.71 (six lifted cells; run-spike-1a first_error case-blind; gate-scope
  maps the matrix files to [] and spike/tb/ to s1b) + 7634ba7ae re-anchors
  check-1a's case 31 tripwire to F-22 (Icarus PARSE-FAIL, Yosys CHECK; the
  first gate failed on it: run check-1a.sh before pushing matrix changes).
  PUSHED 2c8d53388 (SCOPED PASS 40/40, ran ALL once for the map change).
  REDISPATCHED: run 51840097468 on 2c8d53388 (19:59Z); watch it.
  Weekly scheduled runs (12-07/14/21, on TI's default branch) failed only on
  check-docs rtl/generated: fixed by cbe1e0214, reaches the default with a SWEEP.
  Rest half 4h40m (ngd 4h17m of it) -> ngd its own job (three parts,
  committed after 78fa37874). IN row Re SW-21 + ring SW only once the
  redispatched three-part run is green (times, SPLIT CLEAN PASS).
  When it ends: IN row with both halves' times (cg alone no longer reuses
  ngd's netlists), say whether ready for SWEEP-21's release; ring SW. If a
  half nears 5 h: split cg or ngd by units instead. IN-179 (rev 160, last
  row node m8yvbw8rqgz.165007), SW rung.
- DONE EI-50: check-ngd INTERIM_BASELINE dec_slot {"NGD-3 sl_sm_cd02h": 25.15}
  (c2551ab4d, pushed 9ca35bf39, SCOPED PASS 5/40). Verified on EI's ae6d80bfb
  via policy() (the one-unit mode applies no ratchet): five cases right. IN-178
  (rev 159, last row node m8yvbw8rqgz.164126), EI rung; EI writes the ratchet
  entry in its landing after the next SWEEP. Scratch worktree in-ei50 removed.
- DONE Daniel 2026-12-24: reset stages count in the block 2%; a block over it
  reviews ungated flops for a clock gate, then goes to Daniel for a
  provisional waiver. Docs 66654580b (gating, job-gate-push-20261224-170315-2120);
  IN-177 (rev 158, last row node m8yvbw8rqgz.163021), no ring. QUEUED with the
  next check-cg change: its over-budget message says review first, then Daniel.
- DONE SW-19 (IN half): c000244e1 pushed (PCA formal log at
  build/pca-formal.log); IN-175 (rev 155, last row node m8yvbw8rqgz.161706), SW rung.
  SW-18: syu 496/431 under the all-flops 2%; SI/SA's (reported to Daniel).
- DONE: block 2% counts every flop (Daniel 2026-12-23): ea29d50d6 pushed;
  IN-173 (rev 153), MA and DI rung. rcu 2735/4959.7, dcu 2929/3010 (81
  headroom), pca 241/242.6. Reset-stage ruling pushed in 7c2e70227.
- Origin tip 57a293b58 (older): tools/gate-times.py (report / regated; Daniel's
  runtime tracking, phase 1 on IN's own logs: cg 25%, ngd 17%, ooe_rtl 16%
  of section time; 37 of 66 gates ALL-scoped, gate-scope.py 14%, verify.sh
  7%; re-gated 17% of scoped section time, all in 6 peer-merge gates).
  ASKED DANIEL: every agent's gate-push writes docs/gate-times/<PREFIX>.jsonl
  so sweeps gather all agents' records? Build phase 2 only on his answer.
  regated: --repo DIR --session <own id> --own <branch>.
  Before it, 42935280c (DI-277 DCU svh scope; 74e7f8d9e per-writer {i}
  loops, DI-274), after 2172c2041 (interim-sums.json MA 630 / DI-272 (a);
  9c73d66b6 per-kind CCV-L23 key "<child>[*].<input>", MA 632); both SCOPED
  PASS 40/40; IN-134 answered all, DI and MA rung. DI's interim ccv_dcu
  (gate-scratch/DI-top ab2487d31) lints 0 on it; DI merges and gates it.
  Its block budgets get measured by that gate. Old trial worktree
  /home/user/in-ditop (local 4bacf61ba, never push) can go. Before:
  533219fe5 (SI-10 syu_rtl section, IN-133, SI rung), after 6e72dfa16 (--unit applies the module budget and the block
  read; EI re:TI-913, IN-130; RESUMED SCOPED PASS), after ebcb0bc61
  (BLOCK_ARCH per AR 580, IN-128),
  after 8e5f81def (heavy-units miu_ids, TI-913, IN-126) and 45e3fff0c
  (SWEEP-13 merged, FI-22 fresh note, fet floor 76). Nothing running.
  Before it: fc84d7479 (SIGPIPE fix, MA 615; IN-119, TI rung for
  check-if.sh:145).
- Scratch branches (unverified; nothing merges them):
  - gate-scratch/IN-compound = e1c04f77f (local in-cmpd, worktree
    /home/user/in-cmpd): de412b223 (lint reads compound assignments) +
    MI-225's d_side fix. Lands on IN's branch once MI's ml_d fix
    (miu_late.sv:158) and DI's 439f32b0e (ccr-5e4d6c70-n6402z, DI-266) are
    on IN's tree. Tree lint with it: only those two, both fixed by owners.
  - gate-scratch/IN-lint439 = e2e3c5e06 (local in-lint439) and
    gate-scratch/IN-ooectl = 68cf7900f: OI lands them with its ooe fixes
    (IN-110).
  - gate-scratch/IN-replay = d206f4d74 (local in-replay-wip): replay and
    timing constraints. Parked: Daniel said not ready to push; tabled until IN is idle (2026-12-19).

## Open work, most urgent first

- LOW (EI-51 (6), FYI, no ask): check-cg --unit runs side by side in one
  tree race on the block-read cache build/cg/struct_<name>/ (one copy of
  level_<hash>.json hit FileNotFoundError): StructRead shares the work dir
  across processes, and clean_unit_build(work) can delete another's files.
  Fix: a per-process work dir (or write via temp + os.replace and skip the
  clean while another holds it); the gate runs one process, so not exposed.
  Run the check-cg selftest only when no gate runs.

0. STRAPS PUSHED 932c0d507 (SCOPED PASS, cg+ngd over all units); IN-142
   (rev 125) told DI and RI (both rung) that {"strap": true} is accepted.
   Detail of the design: docs/rtl-coding-style.md, Per-instance constants.
   IN-149 DORMANT (EI rev 75 re:IN-149; AR 589): dec_slot 9e8d4a169 meets 25 (24.9, three runs + seed 1), so no entry now. If a later dec_slot change measures over 25.0 on these inputs only, EI raises it and IN adds INTERIM_BASELINE['dec_slot'] = {'NGD-3 sl_sm_cd02h', 'NGD-3 sl_smn_cd02h', 'NGD-3 sl_flag_cd02h'} capped at 25.15 (AR's 25.1 + 0.05 rounding), citing DA rev 158 / AR 589; never higher, never xhl_cd01h or X1 decode.
   Pushed 1cdee7b4a: scope map tools/skel-expect.py -> skel, links (daily scope report map-gap). Daily sweep 2026-12-20 done: register nothing for IN.
   NOW (2026-12-21): pushed 1defe4b0e (SWEEP source c9a0d266a + 9a8d327e9 ccv_schema map + a79ab452c lint copy_of, EI-43 (2); all sections PASS). IN-152 Re EI-43 (rev 134, last row node m8yvbw8rqgz.135104), EI, FA, DI rung. Before: 383953b79 (SI-31), IN-151, SI and TI rung. Then pushed 33c41f277 (SCOPED PASS): syu floors 51/36/58/22, fet floor 86. Nothing in flight. HELD (EI-43 (1), DI-303 (b)): 6d51165ab on branch in-assignre (worktree /home/user/in-are) and gate-scratch/IN-assignre: ASSIGN_RE and d_side() both take any number of target indices; fixtures bad_midx.sv (check-1d control) and reference_midxd.sv (compliant); both mutants killed. IN-153 (rev 135, last row node m8yvbw8rqgz.136718), DI rung. Our tree lints only the 6 rarb nets DI's 86e6cfd8c retags; DI's ccv_dcu.sv adds 13 u_fill.rstp_cc02h findings until MA signs DI's entry. Land (merge in-assignre into in-formal, gate, push, row naming the commit) only when DI's pushed tip carries 86e6cfd8c and the signed entry, and the merged tree lints 0. PUSHED 1958566a9 (heavy-units ccv_syu, TI-958 (2a); SCOPED PASS); IN-154 (rev 136, last row node m8yvbw8rqgz.137742; close-out, no ring). DONE: EI-43 (1) PUSHED f5d3bcea8 (SCOPED PASS); IN-158 (rev 140, last row node m8yvbw8rqgz.142563), DI rung; hook checkout ff'd. Was: in-assignre merged with origin/rzr9cy and DI's gate-scratch/DI-rstp 5328bc3b0 (MA-signed u_fill.rstp_cc02h entry; DI-304, DI rev 353; DI tip ae4851e33 carries 86e6cfd8c) = b72ac5a1d, merged into in-formal; job-gate-push-20261221-200123-22711. Checked: merged tree lints 0; old lint + entry = 1 finding (refused), new lint without entry = 13. On pass: ff hook checkout; IN-158 (IN-155..157 taken) Re DI-304/DI-303/EI-43 (1)/IN-153 naming the commit, Needs DI (DI's push of 5328bc3b0 rides on it: DI merges rzr9cy), ring DI; EI only if it asks EI something. IN-155 (rev 137, last row node m8yvbw8rqgz.138187; Re WI-125/WI-123 (6); WA, WI rung): proposed a waiver policy() accepts takes its finding BEFORE the module allowance (no result changes today; WA's reset-stage list then writes as ordinary waivers); lead captures stay block-charged per RI-15/RI-14. WA confirmed (WA rev 264: WA signs ranks 1-11 only). BUILT f7c08e119 accepted_waiver (unmarked control rewritten to the new contract; refused controls marked + unmarked keep the old order; 3 mutants killed); gates with 14bbad6f0. Caveat for the row: IN-155 said no result changes today; that holds only if no waiver target spans findings the allowance took (compare the gate's block budget lines with the last cg log's). IN-156 (rev 138, last row node m8yvbw8rqgz.140293; Re TI-961 (1)/Q-37; TI, AR rung): agreed CCV_RST_LAT; IN to make reset_global a check (own depth + tree stages = LAT; widen to interim tops, RAU missing today), control + mutant, with or after TI's push, once AR picks (a) 2 everywhere (b) RAU to 1 (c) tree padding. AR 597 (1) (AR rev 608) chose exact equality; AR 598 (AR rev 609) picked (a) LAT=2 everywhere and IN's definition (own + tree stages, tree 0 until block z). BUILT 0270647b6 + c11bf148a (tree term): active only when params holds CCV_RST_LAT (TI adds it with the hosts and pads); interim tops join via reset_parts (report shows RAU after the next gate: check it). Row after the gate: name the commit, tell TI the check turns on with the param, so TI's push must carry PCA/RCU/repeater pads (or LAT matching). QUEUED (next gate after EI-43's, merge in-handoff): 14bbad6f0 check-cg charge_key, one register's CG-3 findings charged once across scenarios (WI-123 (6), WI rev 185; selftest + 3 mutants killed, check-cg's full selftest runs in the gate). Then IN row Re WI-123 (6) naming the commit, ring WI (rau_admit's allowance changes: WI re-reads its numbers); WI-123 (6)'s other half (common floors exceed the block's 2%) is WA's to rule. BUILT, UNPUSHED (branch in-waketap, worktree /home/user/in-wake, backup gate-scratch/IN-waketap e8b66f7ac): 78fd06f41 wake taps per block with flop endpoints (AR 594 (4)); 9b82bca08 BUDGETED_INPUTS mechanism (AR 594 (3)); e8b66f7ac syu kill_warp_mask entry (SA-34 grant, AR 596 (2) confirms outside 9); cb8b96e62 cites WA-42 per AR 599 (entry may land now; out with AR 596 (2c) if TI declines WA-42). Selftest 284 controls; mutants killed. IN-157 (rev 139, last row node m8yvbw8rqgz.141521; Re SI-33 SI rev 66; SI rung): heavy-units already pushed; taps and list next. DONE SYU measure (run3.log): block syu passes with SI's arrival 9 and the taps; control without the arrival refuses kill_warp_mask by name. Measured on TI-syutop3 b94fe229e + cb8b96e62 (e63efec83; SI's real ccv_syu.ngd.json has kill_warp_mask arrival 9 citing DA rev 159; control run drops it, script restores; scratchpad/wk/run3.sh, log run3.log, bg bl46mkmea). IN-159 (rev 141, last row node m8yvbw8rqgz.143201; Re RI-133, no ring): block RST-2 reads the wrapper; global takes the deepest arrival; IN to verify TI's wrapper form (stage at the wrapper counted on u_blk and the repeaters) on TI's branch before RI pushes. IN-160 (rev 142, last row node m8yvbw8rqgz.144207; Re OA 764 FYI, no ring): check-ooe-unit cannot count an unknown control (model tests judge each control by its named check, 119 names + count); the exposure is exit-judged run-rtl loops (ooe 26, dec, syu, pca; dcu/miu/rcu benches end non-zero on unknown control); offered a gate-wide guard (reserved exit code, or scan kept control logs) only on OA's or AR's word. PUSHED b09fa8ea7 (RESUMED SCOPED PASS; in-handoff + in-waketap: charge_key, accepted_waiver, RST_LAT check + tree, AR 596 (1) docs, wake taps, BUDGETED_INPUTS syu kill_warp_mask); hook checkout ff'd. Rows IN-161 (TI-965/SI-33/AR 594/596/599, rev 143), IN-162 (WI-123 (6)/125, corrects IN-155: auto-waived fell in miu_rec_rg_80, ooe_rob_w, ooe_rs, ooe_rspay, rcu_mem, syu_bar_cnt, syu_front; rau_admit unchanged), IN-163 (AR 598/TI-961: param's push must carry pads; IN to fix OOE depth reading unmeasured). TI rung; SI and WI FYI. PUSHED 913804c5c (7e0bbc644, RST-2 global lists an unmeasured block with its cause). BUT its gate log reads 'block ooe: reset depth not measured (no unit's reset endpoints reach the top)': the cut is not seen in the full run, though a probe on OOE's 32 units alone names tp_ooe_rst_r00h (scratchpad ooeprobe*.py). CAUSE: ccv_ooe's u_cg resets from rst_n and the rest from tp_ooe_rst_r00h; the walk handed up no port for two. FIXED 334b0536e (a level hands up the set of reset ports; fixtures cg_fx_rst2x/y; selftest 387 PASS; one-port mutant killed; probe 5 reads ooe 'unmeasured: test-port reset (u_blk's tp_ooe_rst_r00h, listed in rtl/ooe/ccv_ooe.tp.txt)', rcu/dcu/pca 1). PUSHED baddf188a with a910647e2 (SCOPED PASS; log reads ooe 'unmeasured: test-port reset (u_blk's tp_ooe_rst_r00h, listed in rtl/ooe/ccv_ooe.tp.txt)'); hook checkout ff'd. IN-165 (rev 145, last row node m8yvbw8rqgz.150150; Re AR 601/IN-164, FYI, no ring). DONE: SI-35 (2) pushed c1e7db5e2 (40/40), IN-167 written (rev 147), TI and SI rung. IN-166 (rev 146): OA 774 cap needs check-ngd INTERIM_BASELINE 27.95, 459e0cf1d on gate-scratch/IN-cap (merged into in-handoff), OI rung to merge it with its json edit. DONE RST-2 run (TI-972, DI-308) on TI-rst2 56785dcea + DI bef8fcb81 at CCV_RST_LAT 2: pca, rcu, design repeater 2; ooe test-port. Three failures: (1) IN's: bench unit test/cg rpt counted in RST-2 global, fixed 23c7a292e (only rtl/top/rpt-units.json units held; 2 controls, mutant killed). (2) TI's: tb_cg_rpt has no RST_STAGES and gen-top's build line passes none, so the design repeater's replay differs (cycles 6-8). (3) DI's: ccv_dcu has no cg unit, so the walk treats it as wiring and its six kept reset flops cut every child's rst_n; fix is a ccv_dcu unit like test/pca's ccv_pca. IN-168 (rev 148, last row node m8yvbw8rqgz.154007) says so; TI and DI rung. Rerun the merge (scratch worktree, check-cg alone, CCV_RST_LAT 2) once TI's and DI's fixes are on their branches; scratch worktree removed. DONE RST-2 (TI-972/973/975, DI-308/310): PUSHED 61539d454 (40/40; 23c7a292e, 13a51f67d, 459e0cf1d, SWEEP-18) and f0aabf5a7 (66655e63a selftest FIXTURE_LAT). Verified on rzr9cy + TI-rstcg + DI-rst at CCV_RST_LAT 2: selftest 391 PASS, check-cg exit 0, all at 2. IN-170 (rev 150, last row node m8yvbw8rqgz.156519), TI rung to merge. rst3 removed. Q-37 waits only on TI's CCV_RST_LAT push now.  GATING (in-formal, job-gate-push-20261222-123425-2514, runs ALL: lint-rtl + gate-scope): 4fe32f4bb SI-35 (2), lint reads <top>_bist_ports.svh after <top>_ports.svh (TI's SYU swap tip 56 -> 44 findings; the 44 are SI-35 (1), SA's cfcr entry); check-1d control in \$TMP via CCV_LINT_PORTS_DIR, 2 controls + single-header mutant fail; tree lints 0. Carries 8d9534850 (port-dump scope). On pass: IN row Re SI-35 (2)/TI-970 naming the commit, Needs SI, TI (TI merges rzr9cy into the swap), ring SI and TI. QUEUED next push: 8d9534850 gate-scope maps tools/check-port-dump.py (skel, kernel, links; TI's map-gap in the 2026-12-22 scope report). AR 601 (AR rev 612): exempt a block whose every cut reset is a .tp.txt-listed test port, 'unmeasured: test-port reset'; built as a910647e2 (in-handoff, gate-scratch), full selftest 385 PASS, mutants hold/any/nolist killed; HOLD its gate until the full-run cut is fixed (else OOE fails once CCV_RST_LAT is set). Then gate both, IN row Re AR 601 (no ring: FYI to AR/OI/OA unless something needs them). Then check-cg with the param on TI's branch when named.
   LAST: pushed f0982b3f8 (SWEEP source 352776bde merged; WI-115: RAU_RTL/RAU_READERS map rtl/rau/ as PCA_RTL, 08a5ea4cb, selftest + 4 mutants; IN-150 Re WI-115, no ring; rev 132, last row node m8yvbw8rqgz.132684). SA-31 (FYI): SI will raise ccv_syu check-cg/check-ngd units as an IN row, in test/rcu's form. Nothing in flight. Next: task 69 (runtime tracking: report to Daniel once other agents' records arrive via a SWEEP; split release gate unrecorded until SW uses it); 62/65 wait on FI/SI.
   GATE 3 PASSED, pushed ce08b6e00; IN-143 written (rev 126, node m8yvbw8rqgz.127134; Re SW 59/60, DI-288/291/292, TI-911; DI rung). RI push PASSED, pushed 61c9bd524 (RI merge + _k drop); IN-144 written (rev 127, node m8yvbw8rqgz.128089; Re RI-126/127; RI rung). Pushed 77d873bb1: 5e09843ba make-release records the release gate's times (task 69; split sweep gate and a periodic report to Daniel still open). Compound-lint gate on 56c942b27 FAILED: kernel gather@CCV_MIU_DCU_IDS=16 hit_under_miss=3 want 4 (check-kernel.sh:597 IMPL_PINS), from MI's b90b2298a (merged pass write, MA 620); MI's own tip carries the same pin. Rebuilt in-handoff on 77d873bb1 with MI merged at 67a3d0d5d (before b90; e5a9a2fc4); old tree kept as branch in-handoff-mi-b90. IN-145 written (rev 128, node m8yvbw8rqgz.128588; MI rung). MI-236 (MI rev 258): already repinned to 3 at 5a6b51b06 (MI tip 9d13a0ebe; my fetch was stale). NEXT PUSH after this gate: merge origin/ccr-58815650-0ch1hh tip (past b90b2298a), gate, push; then the IN row Re MI-227/MI-236 names it (no ring). REGATING compound lint + WI-104 together: job-gate-push-20261220-064104-28412 on 1987dbc26. On pass: IN row Re WI-104 naming the pushed commit (ring WI), and Re MI-227 naming it (no ring). Earlier: MI's ccr-58815650-0ch1hh merged (fece4e38a, clean; brings a48cea914) + de412b223/e1c04f77f CHERRY-PICKED (not a revert of a48cea914: that would restore stale IN files); check-1d rc=0, 101 PASS. On pass: IN row Re MI-227/IN-121 (no ring), close item 2. THEN push WI-104 fix (gate-scope selftest accepts rtl/rau/ RAU RTL; committed in in-handoff), IN row Re WI-104 naming the pushed commit, ring WI (WI holds its rau_ctx move for it). Next: task 69 (runtime tracking), 57 (compound-assign lint); 62/65 wait on FI/SI.    Was: NEXT PUSH (after gate 3): in-handoff has RI's ccr-888218a3-20cauz merged (ef0f56e4f, clean; strap adopted 0e752ff4f, _k units retired) + c4499486e drops heavy _k0/_k2/_k3 (RI-127). Gate it right after gate 3; IN-143/144 Re RI-127 too, ring RI (RI may now declare ksec_cr00h: IN tools reach it via rzr9cy).    GATE 2 (6575c2b7e, TI+SWEEP-15) FAILED the same way: ooe_decq_pay_fill g++ OOM at -j4 (alone too: g++ -j1 peaks 4952 MiB, clang++ 735 MiB). Fixed in f2b9578e2 (check-cg cxx_job_mem: g++ job = 1000x largest .cpp; 355 controls, 3 mutants killed; unit passes alone at -j1). GATE 3 job-gate-push-20261220-010016-1207 on 1cb9ceca1. IN-143 to add: the OOM fix; suggest OI replay_cxx clang++ for ooe_decq_pay_fill (its file, optional). Earlier:    TI MERGE gating: job-gate-push-20261219-193822-11974 FAILED: OOM killed g++ in ooe_decq_pay_fill harness build (cg, 20:02Z; not a finding; nothing pushed). Regating with SWEEP-15 as job-gate-push-20261219-221907-19674 on 6575c2b7e (wait: see task list). If cg OOMs again on a heavy unit, investigate what runs beside a heavy cg unit (light sections like ooe_rtl?) and cap its make -j. SWEEP-15 source 64be2e6ad merged clean in in-handoff (43051f1f5, check-1d rc=0): SW (rev 59) says SWEEP-16 takes rzr9cy once that is pushed, so gate it right after this push; IN-143 then, Re DI-291 too (DI merges rzr9cy then 64be2e6ad; its push still waits on TI-934): ring RI and DI. DI-292: DI merged SWEEP-15 itself (647bedb34, same bad_conn12/14 resolution, gating); once pushed, git merge-tree DI tip vs ours on rtl/lint, tools/check-1d.sh, heavy-units.json should be a no-op; IN-143 Re DI-292 too (bk1..7 already dropped in 04e1608a8).
   on d6458d966 = 250ef4a68 (TI's 3aa125f58 merged, bad_conn14, union
   check-1d, both heavy sides, job_miu_unit comment, TI-911) + 04e1608a8
   (bk1..7 dropped). On pass: ff custom-cuda-core; IN-143 Re DI-288,
   IN-141, TI-911, RI-126 (ring SW, RI: next sweep can take rzr9cy; with
   the merge, RI's ccr-888218a3-20cauz conflicts only in generated
   trust-report.md and walkthrough.md). RI-126: ksec_cr00h declared on
   gate-scratch/RI-strap 6876a3e02; RI's 32-slice control fails as it must.
   DI-289 (rev 337): dcu_bctl's bank is a strap port (gate-scratch/DI-strap
   107152b97, waits on 87799acd3); bk1..7 dropped again in 04e1608a8.
   RI-125 (rev 177, Needs IN, RA): rcu_bank_slice K as strap ksec_cr00h
   passes (gate-scratch/RI-strap 46766b518). Asks: say when "strap": true
   is accepted (answer in the strap-push row, naming the commit); ON RI's
   ADOPTION reaching IN's tree, drop rcu_bank_slice_k0/_k2/_k3 from
   heavy-units.json and reword check-cg.py's "rcu_bank_slice_k2's 650 s"
   comment (not before: the units still run until then).
   Gate records PUSHED d12754114 (SCOPED PASS 40/40), IN-140 written.
   NEXT after the strap push: merge TI's branch (IN-141 recipe; trial
   verified check-1d controls; tree lint clean needs TI's OOE fixes, which
   TI's branch has), gate-push, name both commits in an IN row.

1. Pushed 45e3fff0c: SWEEP-13 merge, a5c2a69ce (FI-22, IN-123), fet
   floor 76 (IN-124). Daily 2026-12-19: stale-release first seen on OI (ccr-57eff422) and RH (ccr-c22116ce); IS (2026-12-18) did not move. Row if any repeats.
   OI-441 (6) asks OA, then IN, whether `fo[i] == 1'b1` one-hot selects
   become a general CCV-L23 rule: wait for OA's ruling.
2. Compound lint (IN-121, Re MI-227): MI merged e1c04f77f and reverted
   it (a48cea914), so NEVER merge e1c04f77f (a later merge of MI's
   branch would undo it). Once IN's tree carries DI's 926db3cdd
   (ccr-5e4d6c70-n6402z) and MI's 2ef0a831c + a48cea914
   (ccr-58815650-0ch1hh, gating at IN-121), `git revert a48cea914`,
   check tree lint is clean, gate, push, IN row (no ring).
3. TI-911 / IN-122: once the makeMiu flip (TI's 98b99aee3) reaches IN's
   branch through a sweep, fix verify.sh job_miu_unit's comment (the
   model is the default now). Don't merge TI's branch directly: it
   conflicts with SWEEP-13 in check-kernel.sh, which is TI's to resolve.
   Reach after SWEEP-13: FI and FA are in the roster now; EI, SI and SA are still missing.
4. FI-22 / IN-123 (FI rung): a5c2a69ce makes fresh's sender half a note;
   push with the next gate. FI-14: fet_unit floor to 86 once FI pushes
   F16 (10)-(12) AND it is in a released SWEEP source (IN-124: 77 on
   SWEEP-13's 76 failed IN's gate; floors follow the newest SWEEP source,
   never an owner's branch). Same for dec/syu when their harness is swept:
   SI-4 / IN-125 asks syu floors 43 tests/30 controls/54 bins/21 checks, now 51/36/58/22 at SI 65dc9c76b (SI rev 47, info only; was 48/32/57/21 at be47da292): set them once a released SWEEP source carries 65dc9c76b
   once SI's commit is in a released SWEEP source.
5. Watch OI landing IN-lint439 / IN-ooectl.
   DI-283 (DCU bank instances): Daniel prefers straps as ports tied at the
   top if every check passes; MA 645 ruled (c), IN builds nothing. IN-136
   (rev 120, DI rung) gave the NGD (live input, port budget) and CG-5
   (strap into an enable) caveats. If (c) fails only on those, a declared
   strap port read as a tied constant is an IN change needing Daniel's yes.
6. FA-33 follow-up: EI lands test/dec/cg-units.json, run-rtl.sh and
   run-formal.sh with dec_slot's first push (EI rev 48). Nothing for IN
   unless a section misbehaves on it.
7. Daniel's answers (2026-12-19) to the three raised:
   - Third scope base (a peer's gated tip): DEFERRED until it is shown to
     be a significant share of total runtime (escape risk). Instead build
     a way to track runtime contributions: per section, per push, and how
     much of a push's gate re-gates work already gated elsewhere (folds
     in IN-15 gate times). Phase 1 pushed 57a293b58 (report/regated from
     logs). Phase 2, Daniel's yes (2026-12-19, in chat): c5ad14dd2, every
     agent's gate-push records each gate and commits it at its next push to
     docs/gate-times/<PREFIX>.jsonl (mechanics.md "Gate records"). Push it
     after the lane/sfu gate (job ...20261219-140908-505); then an IN row
     recording Daniel's yes (FYI, no ring). Later: SW's sweep gate and
     make-release record too; a monthly report to Daniel.
   - OOE controls: OI may change the OOE control list (list + count) with
     permission from OA, AR or Daniel; IN's own grant (IN-85) no longer
     suffices. Recorded in IN-131, OI rung.
   - Replay / timing constraints (in-replay-wip): TABLED until IN is idle
     with no agent waiting on an IN change.
8. Backlog: lane_unit for LI (same pattern as fet/dec/syu, on LI's first
   test commit; RA-259, IN-90); CXXRTL; RI-75 block-charged waivers;
   DI-86 DFT pin exemption; AR 486 T6/T7 RAU formal;
   sweep as a CI job (needs Daniel); old worktrees (in-dilegacy, in-meas,
   in-prof, in-slang, in-xloop, scratchpad conv and fa-sim) to clear when
   disk is needed; roster lines for EI, FI, SI, FA (missing from IN's
   roster copy: compose their notices by hand, sessions in IN/history.md).
9. Token use and sweep efficiency, the daily checks, CCV-L31/L30 history:
   IN/history.md ("Front page as it stood before the 2026-12-18 rewrite").

## State

- IN tab: last row IN-164 (rev 144, node m8yvbw8rqgz.148787); IN-163 .147674. IN-144 (rev 127, node .128089). IN-143 (rev 126, node .127134). Before: IN-141 (rev 124, node m8yvbw8rqgz.124246; Re DI-288/287: IN merges TI's branch ccr-183cc441-doowtf 3aa125f58 after the strap push, e2e3c5e06's bad_conn12 -> bad_conn14 + feedback comment, check-1d union, heavy-units both, regen walkthrough; SW and DI rung). IN-140 (.123718) gate records pushed d12754114 (no ring). IN-139 (rev 123, node m8yvbw8rqgz.122325; Re DI-286: eight dcu_bctl units ~25 min serial on a miss, no objection; DI and MA rung). IN-138 (node .120364) Re DI-285. IN-133
  pushed SI-10. IN-131
  Daniel's OOE-control ruling (OI rung); IN-132 answered DI-271/272 (MA
  rung; MA 631/632 then chose option 3 in IN's form and (a)). IN-129
  answered WA re:WI-93: CG-5 counts no input as the module's own, so
  WA's cco waiver stays (no ring). IN-127
  answered WI-91 (no third NGD-1 map setting from IN; Daniel's call; WI rung). Bookmarks
  in /home/user/in-register-bookmarks.json.
- Unit floors, IN's judges: dec 18 tests/19 controls; syu 38 tests/27
  controls/53 bins/20 checks; fet 76 (T + C; SWEEP-13's count).
  Raise each on its owner's row once the owner's commit is in a released
  SWEEP source, after checking it there (floor passes, floor+1 fails).
- DEC gate sections dec_rtl and dec_formal (75a3c2889) pass "no DEC RTL
  yet" until rtl/dec/ has a module.
- Sessions not in IN's roster copy: EI session_01QPk2jxdcwgxmjTki7d4e5s,
  FI session_01QPk2jy4whnqUopUEDf9P7d, SI session_01QPk2jzUf11xe4Q52fzmYta,
  FA session_01QPk2jxMKvAaEL9GZtTCYRW.
