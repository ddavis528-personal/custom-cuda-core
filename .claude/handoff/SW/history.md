# SW history (append only; settled state moved from SW.md word for word, 2026-12-15)

- **SWEEP-8 not released (12-13), waiting on Daniel (SW-11).** Two design
  reds: (1) 86dc09db, all but OI: pca_stats PI+DI (SW-10) and CCV-L31 lint on
  DI's 6 dcu files (also on MI, TI both, OI); (2) redo 5de528c9 skipping DI,
  MI, TI x2, OI: CCV-L31 in PI's new test/pca/fv_eng.sv (a7f755852, pushed
  after SW's pre-check). Branch reset to 85d59d0ef. Daniel to choose: a third
  run skipping PI too, or wait for SWEEP-9. DI's bundle (839341ac4, CCV-L31
  converted; DI-225) and PI's fix 7c753387 go to SWEEP-9. Lesson: pre-check
  lint right before launching, on the fetched tips the sweep will use.
- **Pending on release (IN-37, IN-35; Daniel 2026-12-12):** once a released
  SWEEP carries 74d1b2335 (IN's branch; expected in SWEEP-8): after every
  sweep gate, released or not, run the register route as the last step
  (docs/sweep-integrator.md step 4, register skill ref/route.md:
  register-reader route read, `notice.py route`, send what it prints, then
  `--write`); fold the step into this file and say "the route runs" in that
  SWEEP-n row (IN-38's agents wait for it). Same sweep: tier this handoff
  per .claude/handoff/README.md (f60e924bb). SW has no Friday pings to drop.
- **Last: SWEEP-7** (exception, IN-28; notices sent to all 16): IN's
  branch alone (d86b1142, Yosys 0.71 / read_slang, with TI's 0691569a5 and
  IN's e93106e7), every other branch in --skip. Release d9f2993b from
  4d27eadc, RESUMED PASS 32/33: the first run was red only in s1a
  (check-detach bg-run claim, load race; SW-9, IN fixed it in aec209c90, not
  yet released). cg 1.4 h, ngd 0.9 h. It stands as 12-12's sweep: the 01:13
  trigger on 12-12 starts no second sweep; the next regular one is 12-13's.
  This container has Yosys 0.71 (built with IN's setup-toolchain.sh before
  the sweep: a toolchain switch must be installed before the gate starts).
- SWEEP-6: release cee12a7c from 13c2c8b7; PASS first try, ngd 3.1 h,
  cg 1.1 h. Left out TI, DI (check-kernel.sh), AR (perf-register.md).
- SWEEP-5: release f3e630e4 from 7c186691; RESUMED PASS (restart), ngd
  1.9 h, cg 1.0 h.
- SWEEP-4: release 10645daf from cb08321a; fully serial, about 9 h
  (ngd 5.2 h, cg 1.6 h).
- SWEEP-3: release 667b00b8 from aee89824 (out of cycle, TI-756).
- **SWEEP-8 (12-13, exception, Daniel: critical infrastructure).** Third
  run, after two design reds (SW-10, SW-11). Release 9958d298c from
  86671343e, clean PASS (cg 3448 s, ngd 3489 s). Merged RA, IS, IN, WA, DI,
  WI, AR, RI, OA, RH, PI, MA; left out on purpose MI, TI x2, OI (SW-10:
  CCV-L31 conversion). Carries 74d1b2335 (the route), f60e924bb (handoff
  tiers) and aec209c90 (SW-9). Row at SW rev 30; SW-9, SW-10, SW-11 closed
  at rev 31; notices to all 16 agents. Its route read failed on the weekly
  usage limit (12-13) and ran on 12-15 with SWEEP-9's recovery.
- **SWEEP-9 (12-14's sweep, run 12-15 after the usage-limit outage).**
  Release 888801274 from bd1167210, PASS first try; tag local only (remote
  refuses tags, as before). Merged TI (7; infra branch same tip), WA 2,
  MI 15, AR 1, MA 1, IN 118; OI in whole through them. Moved after fetch:
  WI, RH, RA, IS, DI, OA. Pre-check: lint 0, pca_stats 48/3. Row at SW
  rev 32, no notices. Route 1 (SWEEP-8's, run 12-15 before the sweep) rang
  DI, MI, OI, PI, RA, RI, TI, WA, WI; none stuck. Relayed DI-229 to RI.
- **SWEEP-10 (12-15, regular).** Release f8b483e25 from fe58036b0, PASS
  first try; tag local only. Merged RA 4, IS 6, WA 2, DI 2, WI 3, OA 11,
  RH 1, PI 10, MA 5, IN 14, AR 19. Dropped on rtl/v95-ratchet.json
  conflicts: TI x2 (16, same work), RI 5; each owner merges origin/release.
  Pre-check: lint 0, pca_stats 48/3; lint on the sweep HEAD 0. Carries
  IN's SW-12 fix 81759a8ff. Row at SW rev 34 with SW-12 closed and SW-13
  raised (route rings tab-less RH), notice to IN. Route 3 rang AR, IS, MA, OA,
  TI, WA, WI; none stuck; 71 waiting. Daniel set SW's window to 150k
  (120k was too tight); installed and --check passes.
- **SWEEP-11 (12-16, regular, the daily task).** Release 1cad6fe9c from
  aa073be25, PASS first try; tag local only. Merged TI 55, IN 91 (carrying
  WA and OI), WI 40, AR 4, OA 1, PI 12, MA 14. Left out on conflicts: MI 1
  (rtl/v95-ratchet.json), DI 33 (rtl/cg-waivers.json), RI 19 (rcu RTL and
  model, v95-ratchet). Moved during the gate: TI, IN, OI, PI, MA, DI.
  Preflight 53.4 GB free; lint on HEAD 0. Row at SW rev 37, no notices.
  Route 4, the first with the ring check: 7 pairs dropped on evidence;
  rang CP, PI, TI; 52 waiting, 26 stuck 3 routes. compact-windows SW 150k
  re-applied as 80a50a732.
- **SWEEP-12 (12-17, exception for IN-86, named by IN for Daniel).** The
  regular run (from 7b338e229, regen cd0f5aeea; DI and RI left out on
  conflicts) lacked IN's d1986ffac, CI's fix after SWEEP-11's red CI; Daniel
  had it killed mid-gate (check-cg) and restarted on that tree plus d1986ffac
  only, the other moved tips (RA, SA, DI, FA, RI, PI) skipped to SWEEP-13.
  Release 8d9bce971 from a1c70b703, PASS; tag local only. Moved during the
  gate: WA. Row at SW rev 39. CI run 50072823250 green in 4h42m (14:13 to
  18:55 UTC), synth-cache-8d9bce971... published; row annotated at SW rev 40;
  notices to all 18 agents with a session (IN told IN-86 done; RH by hand,
  notice.py has no RH prefix). c1d077994 restored compact-windows `_doc` so
  RA's note merges.
- **SWEEP-13 (12-18, regular, the daily task).** Pre-check: pca_stats
  failed on RI's eb0359971 (RCU pick by lowest entry); RI skipped with
  `--skip`, SW-14 raised (SW rev 41, Needs RI, PI), notices to RI and PI.
  RI-116 answered: the model is right, pca_stats.py's killed_between is off
  by one (`a<=t`); PI lands it, SWEEP-14 takes RI. Release e2c2d62f0 from
  782156840, PASS; gate-wait needed a second wait (rc=3 at 110 min).
  Merged RA 11, TI 74, IS 14, IN 72, WA 10, MI 9, DI 112, WI 19, FA 60,
  AR 72, OA 25, RH 13, PI 32, FI 38 (new), MA 21. Left out on conflicts:
  SA 24 (roster.json), SI 40 (new; design-snapshots/README.md, roster.json),
  EI 98 (new; roster.json, sim/skel/blocks.list). Moved after the fetch:
  none. Row at SW rev 42, no notices. CI run 50297000817 started 12:38 UTC.

CI: run 50297000817 green, 12:38 to 16:46 UTC (4h07m); synth-cache-e2c2d62f0cba2f54aca651b02a7b5bb00b5ee946.tgz published 16:45 UTC. Row annotated at SW rev 45: SWEEP-13 complete. SW-14 closed at SW rev 44 on PI's f507fda11 (pushed at 6207ac242).
- **SWEEP-14 (12-19, the daily task): no release, two red gates.**
  Attempt 1 (c63afd351, all branches) was red on SW-15 (MI's b90b2298a:
  gather hit_under_miss pin, 3 vs 4) and SW-16 (TI's MIU-default flip
  024b0215a leaves run-lockstep's atomkill_at1554 kpick-drop control
  uncaught). SW-15/16 were raised at SW rev 46. TI-927 and RI-120 both
  claimed SW-16; SW asked them for one owner (rev 47); RI-121 took TI's
  07f555c36, and TI-928 reported it SCOPED PASS (rev 48). Attempt 2
  (4768c6dc8) used --skip MI, TI, DI, WI. Merged RA 7, SA 32, IN 35, WA 10,
  FA 15, AR 10, RI 51, OA 16, RH 1, PI 12, FI 17, IN-infra 34, MA 25.
  Left out on conflicts: SI and EI (roster.json), OI (rtl/lint/bad_conn12.sv,
  tools/check-1d.sh). It was red again on SW-16: the flip 024b0215a reached
  the sweep through IN's claude/custom-cuda-core-infra-6msg93, and the fix
  sits on the skipped TI branch. Lesson: before skipping a branch for a
  red, check with `git merge-base --is-ancestor` whether another branch
  carries the cause. Nothing pushed; the branch was reset to e7654d714.
  Row at SW rev 49; Daniel told. SWEEP-15 takes TI's branch (07f555c36),
  and MI once it re-pins.
- **SWEEP-15 (12-19, exception at Daniel's request).** Carries TI's FET
  predecode fix (07f555c36, 3aa125f58; TI-872, TI-935) and RI's 3fb4f07a2.
  Attempt 1 was killed at Daniel's request for TI-932 (FET unit test) and
  restarted on TI's fix; the branch was reset to d9becf2aa (not a red). The
  fet, dec and syu unit tests joined the pre-check (all green). Attempt 2's
  gate was red only on local clock gating: a cgroup OOM building
  ooe_decq_pay_fill's check-cg harness (cc1plus ~5 GB; no branch at
  fault, gate-triage). `CCV_RESUME=1 CCV_JOBS=1 --skip=ccr-58815650-0ch1hh`
  gave RESUMED PASS (38 of 39 sections carried). Release 36aa56a18 from
  64be2e6ad. Merged RA 9, SA 35, TI 256, WA 12, DI 13, WI 59, FA 19, AR 11,
  RI 26, OA 18, RH 3, PI 2, FI 4, MA 29, OI 4. Left out on conflicts: IN
  rzr9cy 41 (bad_conn12.sv, check-1d.sh vs OI's fixture on TI's branch; IN
  renames to bad_conn14, IN rev 124), SI 72 and EI 142 (roster.json; SW-17,
  and why their sessions are not rung: no roster entry until it merges).
  Skipped: MI (SW-15). Moved after the fetch, for SWEEP-16: RA, SA, IN, OI,
  FA, MA, SI, EI. Row at SW rev 56; SW-16 closed at rev 58. CI on release
  green (run 50544663505, 21:55Z to 01:30Z), synth-cache published; row
  updated at SW rev 60 and every agent with a session notified (exception).
- **SWEEP-16 (12-20, regular, the daily task).** Pre-check green (lint 0;
  regen, check-skel, gen-oracle rc 0; FET 45, DEC 18, SYU 51 unit tests and
  pca_stats 48 PASS; no tip moved before launch). Gate PASS on the first
  attempt (about 4 h; check-cg's harnesses at -j 1 did not OOM). Release
  cd8090901 from 352776bde. Merged all 18 branches: RA 6, SA 20, TI 24,
  IN 119, WA 18, OI 3, MI 6, WI 19, FA 16, SI 79, AR 5, RI 7, OA 16, RH 3,
  PI 5, FI 6, EI 149, MA 7; none dropped, none skipped. SI's and EI's
  roster sessions are in the release, so SW-17 closed (SW rev 64) and both
  can be rung. Row at SW rev 63. CI on release: run 50630181735 green
  (13:17 to 18:47 UTC), synth-cache published; complete at SW rev 65.
- Route 9 (after SWEEP-16): rang MA (TI-935) and TI (OI-450, RA 272, RI-122, RI-123); ring check dropped none; 100 rows waiting; bookmarks moved to route 9's revs.
- **SWEEP-17 (12-21, regular, the daily task).** Pre-check green (lint 0;
  regen, check-skel, gen-oracle rc 0; FET 45, DEC 18, SYU 111 unit tests and
  pca_stats 48 PASS; no tip moved before launch). Gate PASS on the first
  attempt (the first gate-wait hit its 2 h limit, the second returned 0).
  Release 826b3f35b from c9a0d266a. Merged 15: SA 20, TI 51, IN 20, WA 22,
  MI 9, FA 14, SI 34, AR 17, RI 6, OA 30, RH 11, PI 1, EI 12 (carries
  EI-36, 332ab4021), MA 40, OI 12. Dropped: WI ccr-5f99894c-6m6fgl (15) on
  rtl/cg-waivers.json; the owner merges origin/release and settles. None
  moved after the fetch. Row at SW rev 66. CI on release: green, run 50796180152 (12:02 to
  16:05 UTC), synth-cache-826b3f35b… published; complete (row text rev 67).
  Route 10 after it: rang DI (IN-143), EI (11: AR 583, FA rev 165 set), SI
  (4: SA rev 67 set), TI (SA rev 67, 67b), WI (IN-146); 7 pairs dropped on
  the ring check; 117 rows waiting.
- **SWEEP-18 (12-22, regular, the daily task).** Pre-check green (lint 0;
  regen, check-skel, gen-oracle rc 0; FET 45, DEC 18, SYU 111 unit tests and
  pca_stats 48 PASS; no tip moved before launch). Gate PASS on the first
  attempt (the first gate-wait hit its 110 min limit, the second returned 0).
  Release d049e4edb from 3bed903cf. Merged 16: RA 1, SA 17, TI 34, IN 127,
  WA 41, OI 6, DI 7, WI 60 (SWEEP-17's dropped branch, now in), FA 16, SI 23,
  RI 4, OA 22, RH 3, PI 15 (carries 9a72712cb for OI-480), EI 16, MA 23.
  MI's 0ch1hh was already contained. Dropped: AR ccr-80102643-4n8bv4 (14) on
  docs/open-items.md; the owner merges origin/release and settles. None
  moved after the fetch. Row at SW rev 68. CI on release: green, run 51059460137
  (12:38 to 17:59 UTC), synth-cache-d049e4edb...tgz published (three
  ci-watch launches; the first two hit their poll limit). CI text at SW rev
  69. Complete.
- Route 11 (12-22, after SWEEP-18): 160 digest rows (RH dropped from
  needs); dry run rang DI, MI, OI, RA, SA, SI, TI, WI; the ring check
  dropped 21 pairs (answered or asking nothing), so only MI (MA 671) and
  OI (MA 673) were rung; 78 rows waiting, 61 stuck lines. Bookmarks as of
  route 11.
- **SWEEP-19 (12-23, regular, the daily task).** Three attempts. Attempt 1
  (merge 74c20a59f) killed for MA 700's hold on MI and DI; nothing pushed.
  Attempt 2 (merge aaa0dff23) red twice over: CG, block syu 65 flops over
  its 2% from b94fe229e (on TI's, SI's and the default branch; SW-18, SA-35
  and SI-37 work it, and a block over its 2% goes to Daniel under his 12-23
  rule); PCA formal, eng_kill_all BMC and PDR at the 900 s timeout (SW-19;
  IN-175 c000244e1 and PI 023ecba55 answer it). Attempt 3 skipped MI, DI,
  TI ccr-183cc441-doowtf, SI ccr-7261ed1e-8hpg29 and the default branch;
  gate PASS (about 4 h; gate-wait rc 3 twice). Release d36e2d27e from
  874a769e3. Merged 11: RA 2, SA 15, IN rzr9cy 45, WA 6, WI 49, AR 17
  (SWEEP-18's dropped branch, now in), RI 5, OA 15, PI 6, MA 3, OI 6.
  Dropped: none. Moved after the fetch: SA ccr-13f59c41-m4vsz5. MA 702
  lifted the MI/DI hold during attempt 3 (DA ruled cap 2 landed). Row at SW
  rev 73. The snapshot tag was refused by the remote, as on every release.
  CI on release: green, run 51429767464 (12-23 20:22 to 12-24 01:30 UTC),
  synth-cache-d36e2d27e...tgz published (four ci-watch launches; the first
  three hit their poll limit). CI text at SW rev 74. Complete.
- Route 12 (12-23, after SWEEP-19): 77 digest rows; dry run rang MI (MA
  691) and OI (AR 601); the ring check dropped OI (AR 601 asks nothing of
  it), so only MI was rung; 78 rows waiting. Bookmarks as of route 12.
- SWEEP-20 (12-24, regular, attempt 2): attempt 1 red on MI's stale
  kernel pin (SW-20); MI and DI skipped, attempt 2 gate PASS. Release
  d29a212d6 from 40eaa31b4. Merged: SA m4vsz5 7, IN rzr9cy 11, PI 10, MA 2.
  Dropped: none. Moved: none. TI, SI and the default branch still skipped
  (SW-18). Row at SW rev 78; SW-20 updated at rev 80 (MI's fix pushed,
  DI must merge SWEEP-20 and MI's fix, then gate-push), DI notified. A
  weekly usage-limit outage (reset 22:00 UTC) paused the route read. CI on
  release: run 51660163016 from 20:19 UTC, being watched.
- Route 13 (12-24, after SWEEP-20): 19 digest rows; dry run rang TI
  (WI-136); the ring check dropped it (Info, asks TI nothing); nothing
  rung; 74 rows waiting. Bookmarks as of route 13.

- SWEEP-20 CI: run 51660163016 cancelled at GitHub's 6 h job cap (12-24 20:18 to 12-25 02:18 UTC) in Verify, no section failed, no synth cache. Triage: margin, not the change (rtl/sim/params/schema unchanged since d36e2d27e). SW-21 to IN at SW rev 82; IN notified.

SWEEP-20 CI: attempt 1 of run 51660163016 cancelled at GitHub's 6 h cap; re-run
on Daniel's go, attempt 2 green 12-25 05:12 to 10:27 UTC (5 h 15 m), synth cache
synth-cache-d29a212d6...tgz published. Row CI text at SW rev 84; SW-21 note at
rev 85 (SW-21 stays open until IN-179's split reaches release). SW-19 stays open:
IN c000244e1 and PI 023ecba55 are not yet in release.

SWEEP-21 (12-25, regular, the daily task): attempt 1 red on OI's
DRAIN_FIXED negative control with TI's CCV_RST_LAT=2 (SW-23; TI-992: OI
re-measures, the param stays 18); branch reset to 04a20063c and relaunched
with --skip=ccr-57eff422-5tdecg. Attempt 2 PASS; release b4cf5a580 from
06245bab4 (a snapshot commit: check ancestry against the source sha).
Merged 15: TI(90), IN rzr9cy(32), WA(6), DI(64), WI(12), FA(54), SI(6),
AR(42), RI(4), OA(21), RH(2), PI(6), FI(23), EI(4), MA(11). MI(41) left out
on tools/check-kernel.sh (SW-22). It carries IN c000244e1 and PI 023ecba55
(SW-19 closed, rev 93), SW-18's settled cg hunk (closed, rev 90), DI's and
MI's SW-20 fix via DI (closed, rev 89) and IN-179's split CI 3fc9a5c84.
Row at SW rev 88. CI run 51841623509 on release: running.
Route 14 (after SWEEP-21): 171 lines; rang FI (DA revs 169, 170, 171) and
TI (CP-124); CP-120 dropped on the ring check (TI-993); 93 waiting, 73
stuck lines. Bookmarks as of route 14.

SWEEP-21 CI (12-26): run 51841623509, the first split run on release. cg 20:11-23:20, ngd 20:11-22:50, rest 20:11-00:28 UTC all green; the join (00:28-00:29) failed: gate-combine.py --cache-into refused parts/gate-rest/verify (no synth-cache; the rest part synthesizes nothing and upload-artifact drops the empty dir). No cache published for b4cf5a580. SW-24 raised to IN (SW rev 96), SWEEP-21 row CI text and SW-21 note updated; IN notified. No re-run requested: deterministic.
