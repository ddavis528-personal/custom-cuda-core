# IN history: settled state, oldest last within each block (append only)

## State notes, 2026-12-06 to 2026-12-12 (moved from IN.md, 2026-12-12)

- **Now (2026-12-11), most urgent.** The Yosys 0.71 / read_slang switch
  is on ccr-3b6f25a5-rzr9cy at 0157adbd1 (full clean gate PASS, pushed
  2026-12-11 ~19:30 UTC); the next SWEEP carries it to release. in-formal
  is the working tree. Flow caps under the 2026-12-07 ruling: dcu_rarb,
  dcu_fix, dcu_bstd, dcu_bctl NGD-1 26.81 (each under 25 at 0.33).
  744454604 fixes job_pca_unit's comment (TI-780; pushed, SCOPED PASS).
  bg-run double-forks its job (WI-67, 8b127dc2c, with a check-detach claim)
  and ccv_slang's shell temp names carry the thread (9c3e665ad; a check-ngd
  crash, threads sharing a pid; check-yosys-strict claim): both pushed,
  SCOPED PASS 33/33; IN-27 answers WI-67 (no notice, nothing for WI).
- Special sweep (Daniel, 2026-12-12): d86b11426 pushed (SWEEP-6 source
  13c2c8b74 + TI's 0691569a5 merged; rau_admit flow caps, CCV-L30 list
  updated in 031919b76; SCOPED PASS 33/33). IN-28 asks SW to merge only
  this branch, full gate, release, notice all; IN-29 tells WI (rau_admit
  dead_ca01h 27.6 vs 23.9 at 0.33, 2 CCV-L30 entries). Both notified.
  SW released it as SWEEP-7 (d9f2993be from 4d27eadc, RESUMED PASS
  32/33). CI run 48943929079 on release d9f2993be, the first CI full
  gate under 0.71, passed (Verify 2 h 52 min) and published
  synth-cache-d9f2993be (192 MB). Told Daniel.
  DI-197: DI's ab1df9c41 (not yet pushed at 10:47Z, on
  ccr-5e4d6c70-n6402z) drops dcu_rarb's two CCV-L30 entries. Once it is
  pushed, merge it and trim tools/declare-ratchet-baseline.json to match
  in the same gate-push (trimming first would fail s1d).
  WI re:IN-29: WI's b405264b8 (gating at 10:53Z, ccr-5f99894c-6m6fgl)
  drops rau_admit kph_ca01h and kv_ca01h from rtl/ngd-ratchet.json. Merge
  it with DI's commit and drop both from FLOW_BASELINE in the same
  gate-push. dead_ca01h stays capped (27.3 against a cap of 27.65); WI owns
  the re-pipeline.
  check-detach's bg-run claim was flaky in SW's gate (SW-9): aec209c90
  (go file, not time) and bf12ca8c2 (SIGSTOP the tree before SIGKILL);
  pushed with the SWEEP-7 merge 888a1f8ed, SCOPED PASS 33/33. IN-30 told
  SW; the next sweep carries both.
  IN-24 (3) landed in TI's 00efec2a (4 of TI's 5 tools on read_slang).
  check-top-pure stays on read_verilog, the one exception (IN-32):
  read_slang keeps no per-instance parameters, which R6 and
  CREDIT_ON_RECEIPT need. Port only via pyslang, if Daniel wants none left.
  OA 647 (the same s1a flake) answered as IN-31, no notice.
  Sweep 2026-12-12: SWEEP-7 is newest (in-formal carries 4d27eadc).
  Session-home check: matches custom-cuda-core. Friday's pongs were all
  received, many with sender=stale (release lacked IN's roster line);
  SWEEP-7's release now has it, so re-check the next Friday. IN-33 (FYI)
  says 7cee5d77b is in SWEEP-7 (OI's (g) waited on it). Low priority:
  MA 510's ~NBK'(1) lint candidate (moot under read_slang; consider
  only if Daniel wants it). Conditional asks, not yet made: WA/PI R8
  pca_eng heavy unit after its first reading; AR 512 DCU cfg-ignore
  control after TI's CRU stub. CCV-L30: 27 entries left (23 ooe/OI,
  2 dcu_rarb and 2 rau_admit pending DI's and WI's pushes).
  TI's 5ade4d82 and DI's ae127c916 conflict in check-kernel.sh pins
  (TI's file): told TI (IN-24), not merged here.
  Follow-ups: IN-24 rows to OI (IN-19: multi-writer xloop is on the
  branch; test/ooe/depth.sh and probes/run.sh still read_verilog) and TI
  (check-top.sh, check-top-wiring.py, check-top-pure.py, check-if.sh,
  check-skel.sh still read_verilog); tell DI of dcu_rarb's CCV-L30
  entries and the flow caps; IN-15 gate times (full gate: ngd 5132 s,
  ooe_rtl 4469 s, cg 3231 s).
- **Lessons, 2026-12-11.** check-cg's synth_key dropped the last file of
  every ccv_slang read (its "; " guard), so a stale netlist hit the cache
  (f08778dd3, selftest 20c). After merging a params change, regen before
  measuring: a stale untracked ccv_params_pkg.sv hid DI's
  CCV_DCU_FILL_HOLD. IN-21: check-pca-unit's MIN is PI's to raise with
  its tests (TI-774 (c) withdrawn). Bookmarks: OA 631, OI 540, IN 17.

- **IN-18 (2026-12-11, Daniel):** every agent pushes with gate-push +
  gate-wait, never regen + bare verify.sh. The gate skill
  (`.claude/skills/gate/SKILL.md`), the register skill's section 5 prompt,
  CLAUDE.md's gate block and the block docs say so, in 8e3582ab7 on
  ccr-3b6f25a5-rzr9cy (backed up on gate-scratch/IN-scope; it goes out
  with the Yosys 0.71 switch's full gate). Notices went to all 16 agents
  with a session. At each sweep, check that each agent answered IN-18 in
  its own tab (its trigger updated); report who hasn't to Daniel.
- **The Yosys 0.71 / read_slang switch** is in /home/user/in-formal
  (branch in-formal, gate-scratch/IN-slang). 4b68bad2c fixed SECDED
  (chformal -lower) and the ngd selftest (take_map_r). Next: merge DI's
  ccr-5e4d6c70-n6402z (40d885b44 and DCU RTL), drop rtl/dcu from
  rtl/declare-ratchet.json, re-measure cg and ngd, merge 8e3582ab7, then
  one `CCV_PUSH_BRANCHES=ccr-3b6f25a5-rzr9cy tools/gate-push.sh --full`.

- First session done: roster (390f8e0, c4577d3), session home installed,
  toolchain, IN tab (node a6dde2ca-33a6, file ddfdb72b-bbc3, IN-1),
  scheduled task trig_0118ZPLYjWyw29Q8v2WcTGg5 (02:59 Pacific), bookmarks
  in /home/user/in-register-bookmarks.json. SWEEP-3's source aee89824
  merged. No row named IN at start; TI wrote no handover row (TI-759 last).
- CI: e29fd901's release run lost its runner at 3 h 50 min, and
  667b00b8's (SWEEP-3, run 47587180100) at 3 h 22 min ("shutdown signal",
  inside the parallel sections, no section log): both predate SW-7 and
  SW-3's fix. The first release carrying e93106e7 is the test: confirm the
  publish (synth-cache release is a 404 until then) and a scoped gate's
  `cache-fetch: merged`. If it dies again, look at memory and disk.
- Bundle 1, e93106e7, pushed to ccr-3b6f25a5-rzr9cy after its full gate
  (32 of 32; ngd 11790 s, cg 7663 s); IN-2..IN-9 in the tab say so: SW-3 (check-cg
  Netlist.compact() after source_findings in the unit's own pool task:
  rcu_pred 298 MiB -> 1 MiB; compact_selftest, 297 controls), SW-6
  (make-release --fetched=, push-lib release_branches, check-sweep 1b),
  WI-45 (rau_rtl section, tools/check-rau-rtl.sh: PASS on WI's tree
  ccr-5f99894c-6m6fgl, rau_kill and 4 controls), TI-711 (6) (SECDED proof,
  test/formal/fv_secded.sv, check-formal.sh: K=64 ~1 min, K=128 ~9 min
  (double is the slow one), 5 mutants + FV_TRIPLE must fail), item 9
  (gate-scope GEN_READERS/GEN_IMPORTS, selftest scans for readers),
  sweep-integrator.md typo ("from IN to IN") and the SW-6 line.
- Still open: item 1 (CI publish, after a release carrying SW-7 + SW-3),
  RI-75 (check-cg part already in tree: block_charged_waiver; the rest
  TI's/RI's), DI-86 (waits for DFT pins), item 8 (AR 486 T6/T7 RAU formal:
  PDR direct, smtbmc only as fallback, bind-style checkers, reduced
  parameters only if non-degenerate with full-parameter BMC beside).
- **Slang (Daniel, 2026-12-06, in session): move every Yosys HDL read to
  slang (`read_slang`, Yosys >= 0.67), for consistency.** Measured on
  ooe_rs (check-ngd unit, cold): Yosys 0.33 synth 2547 s (80% in
  read_verilog + chparam, elaborated twice), whole unit 2696 s; Yosys
  0.71+ (bc7e35f) read_slang synth 125 s, unit 275 s; same 26226 flops by
  kind. Yosys 0.71+ read_verilog is ~3x SLOWER than 0.33 (so upgrade only
  with slang); its back end is faster. NGD moves up to ~1.4 either way
  (ooe_rs ff 27.5 -> 25.4, in-flop 20.3 -> 21.1) and NGD-7 on dep2_cq02h
  vanished under slang (suspect (* keep *) copies): explain before any
  switch. Re-baselining ratchets/fanout caps needs Daniel's ruling on the
  data. ABC master's own slang path (SN, @slang/@blast) is faster still but
  not usable yet ($onehot/$countones/$value$plusargs unsupported, no
  parameter override, depths up to 8 NGD off). Builds: /home/user/yosyshq
  (yosys build-rel, bin, bin-mix = new yosys + old yosys-abc),
  /home/user/berkeley-abc/abc (abc + sn). Scratch patch for check-ngd:
  /tmp/claude-0/s/802083633433/scratchpad/try-slang-check-ngd.patch
  (CCV_TRY_SLANG=1); profiling worktree /home/user/in-prof.
  **Daniel: "execute the switch to latest yosys 71 with slang front-end"**
  (2026-12-06). Work on gate-scratch/IN-slang (3add63f3, ungated):
  worktree /home/user/in-slang (branch in-slang, ddb05ebb: ccv_slang.py,
  check-cg/check-ngd reads, `synth -noabc`, ngd fixture retunes, strict
  check slang section, setup-toolchain builds v0.71 into /opt/yosys-0.71,
  CI cache, lock) and /home/user/in-formal (branch in-formal, 3add63f3:
  check-formal/1b/1d/clockgate/rpt-enables/spike-1a through ccv_slang;
  $check fix; fv_gclk.v for $global_clock). Findings: 0.71 makes asserts
  $check (t:$assert matched nothing; fixed + empty-target control); stat
  prints count first; read_slang has no $global_clock; spike matrix: 6
  limitations lifted (01, 06, 11, 23, 24, 31 bind), no regressions, Icarus
  still binds every Stage 1 decision (not yet --accept'ed). check-cg's
  wall time is mostly Verilator replay builds, not synthesis (sampled).
  First measurement (in-slang, killed mid check-ngd): check-cg 7938 s vs
  7663 s (no speedup: Verilator replay builds dominate), 12 units moved.
  Cause: read_slang reads a reset-then-enabled register array as a memory,
  enable rst|en. **Daniel (2026-12-07): that is correct, keep slang's
  default; the reset must be in the gate's enable, and the NGD failures it
  adds are real, from a bug in our handling.** check-cg now times every
  gate's enable with its overriding reset OR'd in (+1.68 NGD on an OR) and
  reads every form Yosys 0.71 gives as one gate (in-formal 42579155,
  4db10926, 5edb43f0, 550a3187: plain flops on rst|en, $_SDFFE_ with E
  rst|en, !rst_n|(rst_n&en); named enables and the raw reset port kept;
  reset_or_selftest with mutants). Measured on 0.71 (slang-meas2/3 logs):
  check-cg 3808 s, check-ngd 3703 s (3.2x). Left red: check-cg ooe_decq
  CG-5 waiver enable_ngd 4.2 < 4.5 (reset OR, real; OI), ooe_rob_w CG-2
  sp_s waiver stale (8.0 now; OI), 1 miu_pair cv flop Yosys leaves ungated
  (in allowance); check-ngd 48 findings, 0.0-0.8 NGD over on near-limit
  paths (structure, not the reset). Compare with
  verify-e93106e7-20261206-0233.log (cg 7663 s, ngd 11790 s).
  **Daniel approved (2026-12-07, in session): re-baseline check-ngd's caps,
  fanout and budgets to 0.71 in the switch commit (a one-time exception to
  "only falls"), synth -noabc, the NGD fixture retunes, the spike matrix
  accept, the one ungated miu_pair cv flop, OI fixing its two waivers. Not
  --allow-use-before-declare as is: "a lint-level issue that we should
  clean up... implement a ratchet with lint and remove the flag when the
  lint is clean".** Done: CCV-L30 (lint-rtl.py, declare before use),
  rtl/declare-ratchet.json (52 entries: dcu_bctl 22 incl. one under
  `ifdef CCV_CTL_BCTL_REL_AT_GRANT`, ooe_rename 9, ooe_go 3, ooe_decq 1,
  test/ooe ren1_tb 5, trio 3, ren1_probe 2, ccv_rcu 3, miu_rec 2, miu_ids
  1, dcu_btag 1), frozen tools/declare-ratchet-baseline.json, fixture
  rtl/lint/bad_declare*.{sv,json,txt}, check-1d control, mutants; empty
  list -> lint asks for the flag to go from ccv_slang.py. It found every
  name slang refuses plus 11 slang never elaborated. Then: rows to DI, MI,
  OI, RI to clear their entries; the switch commit (re-baseline
  rtl/ngd-ratchet.json caps/fanout + budgets, drop the 2 entries that now
  meet the rule, check-matrix-drift --accept with a note in
  docs/stage1a-findings.md); rows to OI for ooe_decq CG-5 enable_ngd 4.5
  and the ooe_rob_w sp_s waiver; full check-formal on in-formal; the one
  full gated switch (also carries 31fc85ed, TI-769); rows to TI (check-if,
  check-top*, check-top-pure $paramod, check-skel, check-ctech, check-phys)
  and OI (test/ooe/depth.sh, probes) to move their reads to ccv_slang.
  Run 0.71 here with PATH=$PWD/tools/shim:/opt/sby-0.71/bin:/opt/yosys-0.71/bin:$PATH
  (/usr/bin/yosys is 0.33 until setup-toolchain links 0.71).
- **Slang, 2026-12-07 later.** in-formal merged SWEEP source cb08321
  (f07ba5b64, regen 5726efca0; CCV-L30 list rebuilt, 65 entries, 90508838f);
  check-ngd "flow" capped ratchet (FLOW_BASELINE, rtl/ngd-ratchet.json
  "flow", selftest 6d) and F-22 in stage1a-findings (555f37301). slang-meas4
  on the merged tree (cg 4093 s, ngd 1569 s) found four flow bugs, all
  fixed in one commit after: (1) check-ngd timed a $_SDFFCE_'s reset R =
  X & rst as data where E = X: R cofactored under the literals E implies
  (reset_under_enable, $ngd_cof cells; dcu_rarb NGD-7 gone); (2) check-cg
  CG-4 waivers match any alias of the flops (Finding.also; read_slang keeps
  an unpacked net array whole: miu_out's cn_cm14h), counted by its own name
  only (a bus alias double-counted cg_fx_gen); (3) SYNTH is synth's script
  with memory -nomap -nordff: memory_dff merged dcu_bctl's qh_q_cc04h into
  qa_q_cc04h's read port and memory_map made an ungated 4-flop copy
  ($rdreg), overflowing dcu_bctl's CG-1 allowance (fixture cg_fx_rdreg,
  151 flops, 155 under plain synth); (4) check-cg reads (x & a) | (x & !a)
  as x (common_factor; memory_share's merged reset+enable write ports put
  dcu_rarb's arrays on a gate apart from d3_en_cc06h, 74% CG-3). Still to
  do: dcu_bctl into heavy-units.json (3014 MiB in meas4: find which
  command), merge DI's ccr-5e4d6c70-n6402z (40d885b44 cleans rtl/dcu of
  CCV-L30: drop those entries), re-measure, fill FLOW_BASELINE from it
  (depth + 0.05) and drop the fanout/interim entries it supersedes plus the
  two now met (fanout rob_w dn_tag_cq02h, interim sched busy_cq03h); rcu_mig
  block budgets (r2row_cr02h 13.6 vs 11, rwrow 11.1, u_dm_src.want 7.5 vs
  7: architect's, raise to RI/RA); check-matrix-drift --accept; check-formal
  full; the gated switch.
- Next: wait for the next SWEEP to carry e93106e7 (item 1), and for WI's
  RAU RTL in a sweep (item 8). Register: IN-11 (CCV-L30 to DI, MI, OI, RI) and IN-12 (OI waivers: decq tk 4.5 now; who removes rob_w sp_s in the switch) at IN rev 10, notices sent.

## Open work handed over by TI, as handed over (moved from IN.md, 2026-12-12)


1. CI's release run: the run on e29fd901 lost its runner at 3 h 50 min with
   no log (likely memory or disk); 667b00b8's run (SWEEP-3) was in
   progress at the handover. Confirm it passes and publishes
   `synth-cache-<sha>.tgz` on the `synth-cache` release, then that a
   scoped gate prints `cache-fetch: merged` and hits. If the runner dies
   again, look at its memory and disk against check-cg and check-ngd.
2. SW-3 / DI-82: check-cg's main-process memory (about 5 GB): per-unit
   reset_tree data held at measure, cells not freed.
3. SW-6: make-release under `--integrator` treats a branch moved past the
   sweep's fetched tip as next-sweep (pass the fetched tips); a control in
   check-sweep.sh that pushes between the checks.
4. WI-45: a rau_rtl section (job running test/rau/run-rtl.sh, build dir
   build/rau-rtl, gate-scope rtl/rau/ and test/rau/ to rau_rtl, cg, ngd), as
   miu_rtl, once WI pushes run-rtl.sh.
5. RI-75: check-cg block-charged waivers outside a module's allowance.
6. DI-86: CCV-L23 by-name exemption for DFT pins (scan_en, test_en) when
   blocks port them up.
7. TI-711 / PI-8 (6): an exhaustive SECDED formal proof in check-formal.sh
   (ccv_common_secded_enc/_syn/_fix at (137,128) and (72,64): single
   corrected, double detected), with controls. The RTL stays TI's.
8. AR 486 T6/T7: the RAU formal flow.
9. gate-scope: map each TI generator to the sections that read its
   output, so a generator-only change stops running every section.

SW-7 (heavy sections apart) and SW-8 (sweep cadence docs) were TI's last
infrastructure changes, gated together with this handover.


## Front page as it stood before the 2026-12-18 rewrite (moved verbatim)

## Trees and runs

- `/home/user/in-formal`: gates run here; `/home/user/in-handoff`: edits
  are made here while a gate runs. Both on ccr-3b6f25a5-rzr9cy.
- Pushed ee3680717 (ccache fix: push-lib ccache_size raises the limit to
  12 GB in gate-push and the sweep; SCOPED PASS 4 of 34). custom-cuda-core
  fast-forwarded to it.
- Pushed 5eb852037 (full gate, SCOPED PASS 34/34: TI-811 merge, DI-237,
  DI-238, build_jobs, CI ccache; cg 4491 s against 5142 s; ccache 84% hit
  on that gate, 6.0 of 12 GB). custom-cuda-core ff'd. IN-61 Re DI-237 (no
  ring), IN-62 Re DI-238 (Needs DI, rung; IN rev 50).
- Running in /home/user/in-meas (27b511357 = c39a2a387 + MEASUREMENT ONLY):
  scratchpad ngd-maps.sh, check-ngd full x3 (MAPSEL both, map, r), out in
  scratchpad/maps/ (summary.txt, run-*.log, findings-*.json,
  maps-*.jsonl). run-both.log's failures = stale ratchet entries under
  OI-385. Synth cache hardlinked from in-formal without abc-* (ABC cold).
- MI-200 (MI rev 224, done, nothing for IN): IN-49 (MIU CCV-L31) and
  IN-57 landed in MI's 90cdb88c2. After the full gate: merge MI's branch
  (origin/ccr-58815650-0ch1hh, notice.py fresh said 11 commits), then run
  `check-cg --unit miu_rec_80` (50,581 flops; its harness was OOM-killed
  twice, MI-199) and read its harness tree's peak under build_jobs before
  pushing: per-job cost is assumed at light_rss_max_mib (2 GiB); if a
  file's cc1plus runs larger, cap by the unit's own last peak instead.
- MI-201 (answered IN-60, .49863, IN rev 49, no ring): miu_rec_80's cg
  harness verilator_bin hits 6.7-7.7 GB (verilate, not g++) and OOMs beside
  other sections. After the gate: measure its verilate peak alone, then
  with -fno-dfg / -O0 / narrower -fno-*, report held identical; if one
  nears 2 GiB, apply to every netlist harness; else a 'solo' class (second
  lock through the off_heavy turnstile, every section shared). Ring MI
  when it lands. MI's branch merged in in-handoff (41f5943b3; v95-ratchet
  conflict: kept the intersection, lint 0 findings).
- OI-385 (NGD-1 = min(map, map -r), Daniel agreed): committed
  8ac3c9bbc in in-handoff, selftest and both mutants checked. Before the
  push: a full check-ngd to drop ratchet/FLOW_BASELINE/fanout entries that
  stop being findings (likely ooe_rs NGD-1 27.55); then an IN row Re OI-385,
  ring OI.
- Daniel's one-map question, answered 2026-12-15 (scratchpad/maps/):
  findings both 65, map alone 207, map -r alone 98, best single map per
  unit 81. 14 units are mixed (each single map has findings the other
  clears, e.g. miu_mq: map NGD-3 pay, map -r NGD-1). 27 need map -r, 93
  are equal on map. Mapping is ~80% of a cold check-ngd (5936 s against
  1100-1250 s with ABC cached); map 3091 s, map -r 3118 s summed. Map first
  and map -r only on a finding saves 19% of map -r (miu_rec_80 alone 955
  s). ooe_rs flipped (this tree map 26.2, map -r 28.4; OI's 29.0/24.0).
  Recommended keeping both; Daniel decides.
- PUSHED a6f932531 (SCOPED PASS 34/34; cg 3523 s): OI-385 NGD-1 =
  min(map, map -r), MI's 11, cecmiter (65130b94b), MI-201 (7ba489915,
  bb94f6ca2), the disk preflight (39d71b1e0). First disk record: scoped
  11.2 GB used, low point 29.5 GB, so the scoped need is now 14.4 GB.
  custom-cuda-core ff'd. Rows IN-65 (MI, rung), IN-66 (FYI PI), IN-67
  (FYI all, disk preflight), rev 53. The earlier f486dd433 gate was lost
  to a full disk (logs in /root/ccv-logs/verify-f486dd433-20261216-0222.d).
- IN PROGRESS (in-handoff, uncommitted until its selftest passes): a
  wall-clock limit on check-cg's sims. rss-run.py --limit S (own session;
  SIGTERM the group, SIGKILL 5 s later, exit 124, named); check-cg run(...,
  limit=SIM_LIMIT) on bench scenarios, harness replays and the selftest
  fixture bench; CCV_CG_SIM_LIMIT default 1800 s; selftest claim (a
  TERM-ignoring sleep, limit 1 s: 124 in under 20 s; one inside its limit
  finishes). Then a mutant (rss-run ignores --limit) must fail it. Push
  with 46a2fe8cc (scope map gaps) in one gate (scope ALL).
- UNIT SIZE CAP + SIZE RATCHET (Daniel, 2026-12-16/17): 300k cells a
  unit, warned past 240k. Daniel 2026-12-17: "push the gate count caps
  first without any of these changes" (no replay) and, for miu_rec_80,
  "Let's create a ratchet". in-handoff rebuilt from f4f056062 (cap) +
  handoff commits only; 7119fb905 adds rtl/size-ratchet.json (miu_rec_80
  1,232,225) and check-cg SIZE_BASELINE: a listed unit is measured while
  <= its entry, fails unmeasured past it; the list only shrinks (refused:
  not in baseline, above it, unit within the cap, unit gone). Selftest
  passes; mutant (no bound) caught. PUSHED bebf57f1d (SCOPED PASS 25/34;
  ratchet line: miu_rec_80 held at 1232225; warned ooe_rs, ooe_decq).
  IN-80 (rev 66, Needs MI) announces it; MI rung. MI-208 (MI rev 232):
  split 5fda1b9c9 pushed on ccr-58815650-0ch1hh (verified); 504854bac
  (ratchet empty, miu_rec_80 off heavy-units) gating, MI names the tip.
  Left: see it in a SWEEP source; no IN row needed.
- REPLAY (Daniel: not ready; parked). Both trials' code on local branch
  in-replay-wip (d206f4d74) and gate-scratch/IN-replay; results in
  scratchpad replay-trial-1/ and -2/. The requireds route does not move
  the structural FO4 term. Next idea, only if Daniel asks: a fanout-aware
  ABC map (buffering/SC flow). Detail in IN/history.md if needed.
- IN-85 (rev 71, node .72141) Re OI-410: gate-scratch/IN-ooectl = 07e98ced8, the 111-control union (OI-395's free1/wait-count-zero/wait-bit-stuck + IN's four + kill-keep-queue); OI takes it whole. IN let OI add future OOE controls (list + count) in its own commits, reviewed at the sweep; told Daniel, who may revoke. OI rung.
- IN-84 (rev 70, node .71588) Re OI-404..406: cause-stray, old-redirect, sfu-interval-off added; gate-scratch/IN-ooectl = f6ee40b08 (count 107), OI merges into oi-ti808 with de1eaee1e, b60f04057, 3a43e565e. OI rung. (If controls keep arriving one by one, consider proposing to Daniel that the list live in an OI-owned file beside the harness.)
- IN-83 (rev 69, node .70946) Re OI-403: wait-guard-drop + count 104 in check-ooe-unit.sh as bffb23a81 on gate-scratch/IN-ooectl, for OI to merge with its de1eaee1e (must gate together; must-fail shown on bebf57f1d). Do NOT push it on IN's branch alone; it reaches IN via OI's branch. OI rung.
- IN-82 (rev 68, node .69432) Re RA-225 (LANE, AR 530; LI implements): what IN needs per check (script + PASS line, named controls, inputs, kind); bins are TI's (check-kernel/coverage.md), SFU bound a model check, Q-53 arrival checker in LI's own benches. LANE sections wait on a row near LI's M0. RA rung.
- IN-81 (rev 67, node .68196) Re SA-11 (SA = SYU architect, new; tab ea4f0c49-fdb1; roster line only on ccr-80102643-4n8bv4, so notice.py can't find SA until it merges: SA's session session_01QPk2jvevmidPpWNa6941w1, notice hand-composed): template docs/pca-impl.md; SYU sections wait on a row naming SI's paths. SA rung.
- IN-79 (rev 65, node .66578) Re PI-31: kill ports stay straight, check-ngd unchanged (agrees TI rev 820); PI rung.
- IN-78 (rev 64, node .65415) Re MI-207/MA rev 574: no gate change; MI
  writes "block": true + "ruling" waivers on miu_rec (DI-238 form); block
  2% summed only once ccv_miu is assembled (gap stated; new check only on
  a row). MI rung. Next on IN-73: MI's pushed commit -> cap push.
- Pushed 8e9417995 (b49d6c9b3 PCA scope + WI-77 rtl-wip scope; SCOPED PASS
  34/34). custom-cuda-core ff'd. IN-77 Re WI-77 (rev 63, node .64787), WI
  rung; it tells TI to merge the branch, not gate-scratch/IN-pca.
- PORT CONSTRAINTS (Daniel 2026-12-16, asked; answered, awaiting his go):
  check-ngd's maps are unconstrained; map's area recovery relaxes every
  path to the unit's critical delay (toy: an unrelated late path moved an
  output 17.0 -> 26.0). genlib is in NGD, so budgets go straight in, but
  only via `read_blif -n` (default read_blif drops .input_arrival). One
  infeasible port relaxes everything again (ooe_go con map: area 88.8k ->
  86.4k, ff 25.9 -> 27.8); fix = clamp required to max(budget, map -r's
  arrival) (toy: held 20.3 vs 20). Offered: a switch + all-unit table,
  no measurement change without Daniel. Scratch: pc/exp.py, t*.blif.
- IN-74 (rev 60, node .61041) Re WI-72: NGD-1 already min(map, map -r)
  since 8ac3c9bbc; WI's branch lacks it; no third map. WI rung.
- IN-76 (rev 62, node .63459) Re TI-827/PI-30: IN-75's "land now" was
  wrong (rtl_tops counts any rtl/**/ccv_pca). Scope change b49d6c9b3
  (gate-scope PCA_RTL += top/svh/links, readers ccv_pca_w.sv and
  check-sv-hosted.sh) is on in-formal and gate-scratch/IN-pca for TI's
  landing push; it also rides IN's next gate-push. TI and PI rung.
- MI-206 (rev 230, IN cc only): record split built (slices 232k/55k cells,
  NGD within 25, no unit heavy), blocked on the module 2% CG allowance;
  MA to rule d/e/f (MI recommends d, an RTL change). Push waits on that;
  then drop miu_rec_80 from heavy-units and rtl/size-ratchet.json (IN-73).
- MI-205 (rev 229, IN cc only): lane split measured (slice 234k cells,
  rest 94k, peaks under 1.6 GB) but CG fails in slices; MI recommends a
  record split (c); MA to rule. MI names the new units in its commit row.
- Pushed 6a6a7ba0a (PI-29 cr_go_paths blackbox + SWEEP aa073be25 merge;
  SCOPED PASS 34/34, cg 4021 s, ngd 3487 s); custom-cuda-core ff'd.
  IN-71 Re PI-29 (PI rung, rev 57); IN-72 Re MI-203 (closed by the split,
  no ring, rev 58). Bookmarks: IN 58, PI 68, MI 229.
- IN-69 (rev 55, MA and MI rung): Daniel asks miu_rec_80 under 300k
  cells a unit. MI-204 (FYI to IN, MA to rule): lane-group split, G=4,
  ~190k a slice + ~140k miu_rec, no added cycle. MA ruled (MA rev 570):
  lane split, G=4. IN owes: once MI measures the new units, replace
  heavy-units.json's miu_rec_80 entry (list a unit only if its reading is
  over light_rss_max_mib).
  IN's part (Daniel): experiment on cutting Verilator's peak for large
  netlists (task 36: -fno-gate/-fno-dfg/-O0, CXXRTL, coarse netlist; one at
  a time, after the gate); if nothing helps, propose a per-unit gate-count
  cap rule to Daniel (check-cg/check-ngd, ratchet, must-fail control).
- Daily read 2026-12-17 (11:00): only WI-84 for IN (being answered).
  SWEEP-11 newest (source aa073be25, carried); its CI gate red (IN-86).
  IN-87 (rev 73, OI rung): OI stale two reports. TI, RI stale-release
  first seen; AR no-release third (IN-68). Map gap tools/rss-run.py fixed
  in b266fd471 (unpushed). Handoffs untiered: RI 53.8, MI 15.3, DI 14.5,
  OI 13.3 (TI now tiered). SA tab not in IN's roster yet; FA tab read by
  search only (bookmark 48). session-home matches. Bookmarks IN 73.
- Daily read 2026-12-16 (11:00): nothing for IN; SWEEP-10 still newest
  (source fe58036b0, carried). IN-68 (Needs WA, AR: merge fe58036b0
  before the next push; no-release two reports running; no ring, the
  route rings). OI no-release and OA stale-release first seen today.
  Map gaps fixed in 46a2fe8cc: check-top-pure.py top+links, gate-apart.py
  iface, regen.sh, .github/, .gitignore, disk-preflight.py. Handoffs not
  tiered three days after the README: RI 53.8 KB, MI 15.3, DI 14.5, TI
  9.7, OI 5.7. session-home matches. Bookmarks to IN 54.
- A stray file in a gate tree widens gate-scope to ALL (untracked counts):
  ABC's dprove in PI's test/pca/run-formal.sh leaves cecmiter.aig in the
  repo root; now ignored. Check `git status -uall` before a push.
- Task 29 results (ooe_rs, no ccache, /home/user/in-meas): Yosys 72 s,
  bench build 29 s, harness verilate 131 s and g++ 227 s at -j1 (73 s at
  -j4, tree peak 3242 MiB), replays 2.5/94/25 s. -O0 g++ harness: replay
  12x slower, not taken. --verilate-jobs 4: no gain. Heavy units ran alone
  on one core of four; build_jobs gives them jobs() (ooe_rs harness 352 to
  224 s, report the same). Further: CXXRTL (side experiment), the replay
  runtime (medium 86 s), which units stay heavy (DA's list, not IN's).
- Waiting: OI on IN-53 (OI.md cut from 166.7 kB to 6.5 kB with no OI/
  detail files, page stale at OI rev 564; OI rung); PI deletes its daily
  task (IN-52, Daniel approved, PI rung).

## Open work, most urgent first

-2. SWEEP-11 cache: done. SWEEP-12 (release 8d9bce971, source a1c70b703)
   carries d1986ffac; CI 50072823250 green in 4h42m, synth-cache-8d9bce97
   published (SW rev 40). IN-86 closed.
-1. WI-84 done: 247fb2c57 pushed (SCOPED PASS 34/34; cg 4514 s), IN-89
   (rev 75), WI rung.
   Raised to Daniel, unanswered: a third scope base (a peer's gated tip:
   FA's branch was cut from TI's unreleased b53dddfd9, so its scope since
   both bases was near ALL). Sound only with a record of gated tips.
-0.5 FA-25 answered (IN-88, rev 74; FA rung, hand-composed: FA not in this
   roster). Build fet_unit/dec_unit (check-<blk>-unit.sh holding
   '<blk>-test: all passed (N tests)' + MIN, verify.sh jobs, gate-scope
   sim/<blk>/, test/<blk>/ -> skel kernel svh <blk>_unit, selftest claim +
   control + mutant) when FI/EI ring with the commit; RTL later via
   cg-units.json and formal list. Also queued: b266fd471 (rss-run map).
   RA-259 answered (IN-90, rev 76; RA rung): lane_unit covering sim/lane
   and sim/sfu, same contract, landed on LI's first test commit (LI has no
   session or roster line yet). Build fet/dec/lane as one pattern.
   PI-32 (2) answered (IN-91, rev 77; PI rung): wrapper already mapped by
   b49d6c9b3; PI's merge of TI's 2af160417 predates it; merge a1c70b703.
-0.4 FI-13 (IN-92, rev 78; FI rung, session_01QPk2jy4whnqUopUEDf9P7d, not
   in roster): miu_rec_rg_80_g0-g3 side by side OOM check-cg. 582863147
   lists them heavy; gating as 5f17dde17 in in-formal (job
   ...20261217-180433-4835). On pass: a short row saying pushed (no ring).
   Measurements: scratchpad/fi13/summary.txt.
-0.3 SI-4 (IN-93, rev 79; SI rung, session_01QPk2jzUf11xe4Q52fzmYta, not
   in roster): syu_unit 808cc0adb (check-syu-unit.sh + selftest, verify.sh
   job, gate-scope sim/syu/). After FI-13's gate: merge in-handoff into
   in-formal, full gate (with b266fd471), then short rows pushed for FI-13
   and SI-4 (no ring). Same pattern next for fet/dec/lane.
-0.2 PI-33 (IN-95, rev 81; PI rung): check-cg's heavy selftest leaked
   fx_h1/fx_h2 holds into the gate's CCV_HEAVY_SPANS, failing 'heavy
   sections apart'. b07e8ff56: stand-in span file for the whole selftest,
   must stay empty (control); spans_aside no-op mutant caught. Goes out
   in the same full gate as SI-4 (1b9dbb790 floors 28/22; IN-94 rev 80).
   Last IN row IN-111 (rev 97, node m8yvbw8rqgz.95201). Bookmarks: OI 627, FI 38, IN 97, SI 9, FI 34, SI 7, EI 24,
   PI 84, FI 25, SI 6, WI 147, AR 584, EI 22.
   WI-86 (3) (IN-98, no ring): miu_rec_80 Verilator OOM at CCV_JOBS=2 on
   8729c9c6c (pre-5f17dde17); same cause. Promised: if a gate carrying
   5f17dde17 OOMs again, replace the hand list with admission by measured
   peak in check-cg (not a global CCV_JOBS cap).
-0.05 AR 575 (IN-99, rev 85; AR rung, Daniel's ask): disk. AR told to
   rerun with CCV_DISK_NEED_GB=18 now. 802000430 (in-handoff): defaults
   scoped/synth 20->16, gate-push counts the seed (cache-fetch --plan,
   --extra-gb), ccache_size headroom = the gate's need. Gate it after
   e21aceb74's full gate, then a short row pushed (no ring).
-0.04 EI-14 (IN-100, rev 86; EI rung by hand, session_01QPk2jxdcwgxmjTki7d4e5s,
   not in roster): dec_unit 87e2a59db (exact last line, RAU form). Asked EI
   for a counts line to hold 14/14 floors. Check on EI's 4c56adf8e once on
   origin (ccr-f0003c42-ae1cos). Next full gate bundle: 802000430 (disk),
   87e2a59db (dec_unit), a601a4d31 (docs).
   SI-5 (IN-97, no ring): cg OOM after miu_form on SI's 0bf782cf2, before
   5f17dde17; very likely FI-13 again. If a gate carrying 5f17dde17 OOMs in
   cg, measure again (cg + ngd + ooe_rtl overlap).
   Full gate e21aceb74 (merge of in-handoff into in-formal) running: job
   ...20261217-203906-16543, wait task brc1d1lxx. On pass: short row pushed.
-0.03 TI-882 (IN-101, rev 87; TI rung): ngd ABC OOM-killed (6.2 GB) on
   u_miu_rec_80 in TI's 374152cbd, which lacks MIU's split 5fda1b9c9 and
   SWEEP-12 source a1c70b703: the pre-split unit. TI told to merge
   a1c70b703. (3) de5039f00: check-ngd abc_failure() names -9/137 as a
   kill, no depth result (claims + exit-1 control, mutant caught). Owed:
   (1)/(2) after e21aceb74's gate, measure check-ngd's ABC peak on the
   post-split miu_rec_80 units cold (no cache), put it in heavy-units'
   note, list a unit heavy only if the measure says so; update IN-101.
   Bookmarks now IN 87, TI 870. Next bundle adds de5039f00.
-0.02 EI-14 floors (IN-102, rev 88, no ring): 8849a29c1 holds EI's counts
   line (14/14). HOLD dec_unit (87e2a59db, 8849a29c1) out of the next push:
   origin's EI runner still ends 'dec-test: N tests, all pass, every
   control fails'. Push it once EI's 4c56adf8e + ef60cf547 are on
   ccr-f0003c42-ae1cos and dec_unit passes on them; then a short row.
   dec_unit lives on local branch in-handoff-dec (backup of the old
   in-handoff tip 23b12ed4e: 87e2a59db + 8849a29c1 over the rest);
   in-handoff was rebuilt without them (cherry-picks, unpushed only).
   When EI's runner lands: cherry-pick 87e2a59db and 8849a29c1 onto
   in-handoff, run check-dec-unit on EI's branch, gate, push, short row.
-0.01 Pushed c3b971703 (SCOPED PASS 36/36): syu, fet, PI-33, rss-run map;
   IN-103 (rev 89, no ring). TI-882 (1)/(2) measured (IN-104, rev 90, no
   ring): cold check-ngd miu_rec_80 876 MiB/69 s, rg_80_g0 1488 MiB/149 s,
   ABC <= 1068 MiB; no ngd listing; notes in heavy-units (6a8370ef1).
   GATING in in-formal: 086f3551b (disk 802000430 as c929bb18f, docs,
   check-ngd OOM 2c49df4b8, heavy-units note); job ...221932-20479, wait
   b77d04m07. On pass: short row pushed Re AR 575 (no ring).
   PUSHED 086f3551b (SCOPED PASS 6/36); IN-106 (rev 92, no ring) Re AR 575.
   PUSHED b2a238340 (syu floor 29; SCOPED PASS 5/36).
   EI's runner landed (69d426608). dec_unit back on in-handoff (5e57d9732,
   12b11ab5f); on EI's 69d426608 it PASSES 14/14, and floor 15 on either
   count fails. GATING a8820bcfd (full: verify.sh, gate-scope changed):
   job ...20261218-000547-769, killed by a restart; RESUMED as
   ...20261218-011740-438. On pass: short row Re EI-14 pushed (no ring;
   EI closes EI-14 on it). in-handoff-dec deleted.
   PUSHED dec_unit 331d24fe3 (RESUMED SCOPED PASS 37/37); IN-108 (rev 94,
   no ring) Re EI-14. GATING fd4d461c6: c3ade01e0 fet floor 67 (IN-107 Re
   FI-14; verified on FI's fc6fb5ee0, 68 fails): PUSHED fd4d461c6
   (SCOPED PASS 5/37).
   SI rev 9: syu census + floors 38/26/53/19 in 09a9b0406 (IN-109, no
   ring; verified on SI's bf4957c11, bins 54 fails). PUSHED 94b0b4ff3
   (SCOPED PASS 5/37). Origin tip 94b0b4ff3. Nothing running. FI merges only
   SWEEP-n + TI's branch (Daniel's rule for FI): fet_unit reaches FI by
   the next SWEEP. WA pinged 2026-12-18; pong sent.
   OI-439 -> IN-110 (rev 96; OI rung): (1) gate-scratch/IN-ooectl =
   68cf7900f (restore-count-extra, 113) on OI-sfu; 113 list fails there
   on exactly that control and the count. (2)+(3) gate-scratch/IN-lint439
   = e2e3c5e06 (local branch in-lint439): dep_graph reads {a,b} = ...,
   port lists take `ifdef as a separator, hop to an unread output refused
   by name; fixtures reference_crhp/reference_cdc, bad_conn12; 4 mutants
   caught. NOT for IN's branch alone: it finds two real ooe_rename gaps
   (lane_c unlisted in u_gfree.sa_l's cone via ooe_ren1 fwe; untagged
   u_dep.ctl_noprv). OI lands it with its fixes; check it arrives via OI.
   (4) one-hot row select is OA's to rule, then IN implements.
   FI-14 rev 38: fet floor 76 (70373ae2a; verified on 2df085ec3, 77 fails);
   PUSHED 46ab7eeb1 (SCOPED PASS). IN-111 (rev 97, no ring). Origin tip
   46ab7eeb1. Nothing running.
-0.1 FI-14 (IN-96, rev 82; no ring): fet_unit c5b36c988 (check-fet-unit.sh,
   N = T + C >= 29, verify.sh job, gate-scope sim/fet/). FI-13 closed by FI.
   Full gate bundle now: syu_unit, fet_unit, PI-33, b266fd471. Next:
   dec_unit (EI) and lane_unit (LI) on the same pattern when they name a commit.

0. CCV-L31 (Daniel, 2026-12-12: no wire or reg; declaration and
   assignment separate). 2e7bb0618: the rule, rtl/v95-ratchet.json (924
   entries, shrink-only), tools/split-decl-init.py, check-1d controls,
   style guide. Before pushing: the per-module equivalence check of the
   rewrite (scratchpad eqm.py, old tree vs scratchpad/conv, 61 modules;
   dcu_bstm passed) and a mutant control for it. Then gate-push (lint
   changed: the full gate), then a row (IN-42): each owner (WI 250, RI 186, MI 98,
   DI 70, TI 103 + the three macro-body wires in rtl/include/ccv_assert.svh,
   PI 31) runs the rewrite and retags what CCV-L23 then flags: 10 in
   rau_admit/rau_intake (WI), w_cc08h in dcu_bstm (DI). The held lint fix
   (an always body swallowing later declarations) lands as files convert;
   its initialiser-reading half is dropped (scratchpad lint-rtl-full.py).
1. Token use (Daniel, 2026-12-12): tiers, register ref/, CLAUDE.md gate
   and rules moves, per-agent windows (.claude/compact-windows.json) and
   the README's "Working efficiently" habits are pushed (f60e924bb,
   dd096be57, f96ad2c24). IN-35 asks every agent to tier its own handoff
   at its sweep after the next SWEEP (no notice). Track it daily (Daniel):
   the daily task's step 5 runs .claude/hooks/handoff-sizes.py on
   origin/release and reports the change against
   /home/user/in-handoff-sizes.txt. After each IN push, fast-forward
   /home/user/custom-cuda-core (the hook's checkout) so the hook prints
   this front page.
   Approved and built (Daniel, 2026-12-12): `notice.py reach` replaces the
   weekly pings (IN alone, Fridays; register ref/ping.md), and `notice.py
   route` is SW's last sweep step (ref/route.md), after which every agent
   but SW and IN deletes its daily task. Rows: one for SW (ring) to adopt
   the route once SWEEP-8 carries it (IN-37, SW rung); one for all (IN-38,
   no ring) to delete their timers once SW's tab shows the route running.
   Track IN-38's answers at the daily read. IN is the route's
   fallback (two days with none while IN was active: run it with
   --state /home/user/in-route.json). First reach (2026-12-12): IS's
   compiler branch names no session for IN; OI's pushed branch (12-06)
   predates IN's line.
2. Sweep efficiency (Daniel, 2026-12-12): two-base scope pushed. Daily:
   .claude/hooks/scope-report.py (state /home/user/in-scope-report.json).
   IN-51 (Daniel, 2026-12-15): no merge on a schedule without work to
   push; a notice's receiver runs `notice.py fresh --from <sender>` and
   merges before answering. Next on Daniel's yes: (3) one reachability
   check for the weekly ping; (4) the sweep as a CI job (needs his ruling;
   6 h job limit: split cg/ngd).
3. MI-192 and DI-197 answered (IN-34). When MI's 80-record miu_rec unit
   lands: heavy-units listing and a lower-memory write_blif route.
4. CCV-L30: 25 entries left (23 OI ooe, 2 DI dcu_rarb, DI's ab1df9c41 not
   yet pushed). Remove `--allow-use-before-declare` from ccv_slang.py when
   the list is empty (Daniel).
5. check-top-pure on read_slang (Daniel, 2026-12-15; 6c96c38e7, gating):
   no read_verilog left in the gate. IN's compaction window is 300k.
6. Conditional, not yet asked: PF-66 (AR 519, IN-48): when TI's CRU interrupt RTL lands, read CRU's check-cg at its first gate; over the allowance, add a cg-waiver citing DA rev 146. AR's window goes to 250000 in compact-windows.json (DA rev 147); AR commits it, IN checks it at merge. pca_eng into heavy-units after its first
   reading (WA, PI R8); AR 512's DCU cfg-ignore control after TI's CRU
   stub; MA 510's ~NBK'(1) lint candidate (low, moot under slang).
7. From TI's handover, still open: SW-3 / DI-82 check-cg main-process
   memory; RI-75 block-charged waivers; DI-86 DFT pin exemption; AR 486
   T6/T7 RAU formal (IN/history.md has each).
8. IN-15 gate times. Next Friday: check that the pongs no longer say
   sender=stale (SWEEP-7's release carries IN's roster line).

## State

- Daily read 2026-12-15 (11:00): SWEEP-9 (source bd1167210, release 888801274) carried in 7ecbd2bd7. IN-43: TI, WI, RI, PI, DI converted; MI-198 (miu, e649f89cd) rides MI's gate, check the tip MI names. IN-50: OA 667 confirmed; OI's merge and ratchet edit pending. IN-38: PI's task deletion waits on Daniel. Scope: stale-release on DI, AR, MA, RA, WA, WI, RI, RH, TI is against SWEEP-9 (5 h old; each carries SWEEP-8): no row. session-home --check matches (before the 300k push).
- 2026-12-15: CCV-L30 closed: 0cc67f544 pushed (flag gone, declare ratchet empty); OI rung to merge it and push its OA-660 caps. SWEEP-8 (source 86671343e, release 9958d298c) merged, gating (log /root/ccv-logs/job-gate-push-20261215-023332-673.log); e73110aa0 (scope map: ccv_slang ALL, the two baselines s1d) rides the next push. The route runs since SWEEP-8: IN-38 answered done by DI, IS, CP, MA, WI (WI's trigger deletion awaits Daniel). stale-release first seen 12-15 on DI, AR, PI, MA: a row if the next report repeats it. session-home still differs (autoCompactWindow, env): needs Daniel.

- OI-382 (OI rev 578, OI rang; Needs OA, IN): INTERIM_BASELINE ooe_sched busy_cq03h 25.8 -> 25.85, wake_cq02h 26.5 -> 26.55 (OA-660's one-decimal values lack the +0.05; measured 25.82/26.54). Waits on OA's confirmation; it raises a cap past what Daniel approved, so ask Daniel for that exact edit, then answer OI-382 and ring OI (it sets rtl/ngd-ratchet.json).
- SW-12 and WA-37: fixed (81759a8ff, a187888d8), pushed in 6e9f8f6bc. Answered as IN-45 (SW rung) and IN-46 (no ring: nothing for WA to do); IN tab rev 38. SW drops its replay and 'by' workaround once a SWEEP carries them to release.
- TI-799 (TI rev 790): TI's CCV-L31 conversion is in 14a80f959 (ccr-183cc441-doowtf, for SWEEP-9), with two edits in IN's files, both kept: the gen-walkthrough en regex, and three check-formal mutant seds moved to the assign form (still refuted). Answered as IN-47 (no ring; IN tab rev 39). IN-43 left: PI, plus DI and MI until they reach release.
- IN-49 (Re IN-43, MI rung, IN tab rev 41): every branch still carries rtl/miu's 98 CCV-L31 entries, although MI answered IN-43 'done'. Asked MI for the commit and branch, or to convert. MI-198 (MI rev 222): the conversion is e649f89cd, being gate-pushed to ccr-58815650-0ch1hh; MI names the tip in MI-198 when it lands. Check its v95 ratchet then. TI, WI, RI and PI are pushed for SWEEP-9; DI is on release.
- OI-382: done in 18eb991e5 (pushed): busy_cq03h 25.85, wake_cq02h 26.55, approved by Daniel. Answered as IN-50 (OI rung, IN tab rev 42). Wait for OI to set rtl/ngd-ratchet.json and push its OA-660 caps.
- RI-106 (RI rev 145, FYI): RI's 198 CCV-L31 entries dropped at 55a629192 (SCOPED PASS); WI done too (WI rev 119, fc2587fd8, 250 entries; rau_ctx in sim/rau/rtl-wip converts when it moves to rtl/rau). IN-43 left: TI, PI (and DI/MI until on release).
- Daily read 2026-12-13: nothing new for IN; IN-43 answered by RI, TI (both after the next SWEEP), MI (done), DI (gating 839341ac4); WI, PI silent. 40a6a59da (gate-scope maps lint-rtl.py ALL explicit, check-1d.sh and split-decl-init.py s1d) rides with the CCV-L30 flag push. session-home --check differs (autoCompactWindow, env): reinstall needs Daniel.

- The Yosys 0.71 / read_slang switch is on release (SWEEP-7, d9f2993be
  from source 4d27eadc). CI's first full gate under 0.71 passed (run
  48943929079, Verify 2 h 52 min) and published synth-cache-d9f2993be.
- check-detach's bg-run claim fixes (aec209c90, bf12ca8c2) are pushed
  (888a1f8ed) and reach release at the next sweep.
- IN tab: IN-44 (Re OI-379, OI rung; rev 37) is newest. Done in 0582e7036 (gating from 13:24, log /root/ccv-logs/job-gate-push-20261213-132432-755.log, cold cache): merged DI (3f824e796) and OI, declare ratchet empty, --allow-use-before-declare gone. On its pass: ring OI (merge IN, push the OA-660 caps), fast-forward custom-cuda-core, close CCV-L30 in open work. af44cf983 (IN's 117 fixtures converted) is gating. IN-43 (CCV-L31 owners' conversion, Daniel's ruling; WI RI TI MI DI PI rung) is the newest row (rev 36). CCV-L31 is pushed in 76fbb8098 (SCOPED PASS 34/34); MI rung that 1c10ed677 is on IN's branch. IN's own 117 entries (test/cg, test/ngd, test/formal fixtures) are IN's to convert; track the owners' entries falling at the daily read. IN-42 (Re OA-660, OI rung; rev 35): 8208b7a04 raises check-ngd's interim/flow baselines to OA-660's caps (Daniel approved the edit in session); ring OI when it is on IN's branch. IN-41 (Re MI-195: replay_cxx clang++ for miu_rec_80, MI rung). Promised: ring MI when 1c10ed677 (miu_rec_80 heavy) is on IN's branch; read its peak at its first gate (IN-40). CCV-L31 equivalence (2026-12-13): all 61 rewritten design modules proven equal to the old RTL by yosys equiv (IN/equiv-rewrite.py OLD NEW MODULE LOGDIR, run from OLD: read_slang --best-effort-hierarchy, children black-boxed but the clock cells, equiv_struct merges the twin black boxes, then they are deleted and driven by anyseq so equiv_induct runs; must-fail control: dcu_bctl with one enable inverted, 58 unproven). Full gate on 596d6ce09 started 02:25 in in-formal (log /root/ccv-logs/job-gate-push-20261213-022508-26062.log). MI-196 (MI rev 220): with clang++ miu_rec_80 passes alone, 48661 flops, 1413 s, children's peak 7892 MiB; MI pushes on IN's ring. 7.9 GB is near the 8 GB line IN-40 set: weigh the lower-memory write_blif route after the CCV-L31 push.
