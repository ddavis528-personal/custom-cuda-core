# IN handoff (gate and flow infrastructure)

Session: session_01QPk2jw3NtEVZmPabxMgFrF. Branch: `ccr-3b6f25a5-rzr9cy` (custom-cuda-core and custom-cuda-complier).

Role created by Daniel, 2026-12-06, split from TI so that interface fixes
are no longer queued behind gate and flow work, and the reverse. Read
CLAUDE.md first (the gate, "Sessions working side by side"), then
`docs/sweep-integrator.md`, then this file. You change the machinery that
checks the design. You make no design, RTL, model, schema or params change.

## What IN owns, file by file

- **The gate:** `tools/verify.sh` with every section and job in it,
  `gate-scope.py`, `gate-push.sh`, `push-lib.sh`, `gate-wait.sh`,
  `gate-resume.py`, `gate-summary.py`, `gate-export.sh`, `gate-combine.py`,
  `gate-scratch.sh`, `gate-apart.py`, `detach.sh`, `bg-run.sh`, `regen.sh`,
  `build-stamp.py`, `rss-run.py`, `time-bench.sh`, `check-detach.sh`,
  `check-docs.sh`, `gen-walkthrough.py`.
- **Each block's gate section script** (`check-*-unit.sh`, `check-*-formal.sh`,
  `test/<block>/run-rtl.sh` hookup in verify.sh; the block owns the script's
  content, IN owns the section).
- **The synthesis cache:** `cache-fetch.py`, `cache-publish.sh`.
- **The measurements:** `check-cg.py`, `check-ngd.py`, `ngd.genlib`,
  `genlib-xor.py`, `heavy-units.json`, `check-clockgate.sh`,
  `check-rpt-enables.py`, `check-yosys-strict.sh`, `tools/shim/`, `test/cg`,
  `test/ngd`, `test/yosys`. The rules they enforce (CG, RST, NGD) are
  Daniel's; owners write their waivers and budgets.
- **Lint:** `lint-rtl.py`, `check-1a..1d.sh` and their fixtures,
  `conn-ratchet-baseline.json`, `stage-ratchet-baseline.json`. The rules
  come from Daniel's and OA's rulings in `docs/rtl-coding-style.md`.
- **Formal:** `check-formal.sh`, `check-pca-formal.sh`, `test/formal`.
- **Sweep and release:** `daily-sweep.sh`, `sweep-merge.sh`,
  `sweep-fair.sh`, `make-release.sh`, `check-sweep.sh`, and the fallback
  sweep (`docs/sweep-integrator.md`, "Cadence and fallbacks").
- **Toolchain and CI:** `setup-toolchain.sh`, `toolchain.lock.json`,
  `check-toolchain.sh`, `check-matrix-drift.py`, `setup-session-home.py`,
  `.github/`.
- **Agent plumbing:** `.claude/skills/register/notice.py`, `.claude/hooks`,
  `.claude/agents`, `.claude/settings.json`.

**TI keeps** schema/, params/, rtl/top, rtl/common, rtl/clk, rtl/macro, the
block stubs, `gen-params/-ops/-skel/-top/-interfaces/-payload-spec/
-trust-report/-event-schema.py`, `genout.py`, `ccv_schema.py`,
`ccv_links.py`, `ccv_ctech.py`, `check-if`, `check-top*`, `check-links`, `check-phys`,
`check-isa-params.py`, `check-skel`, `check-kernel`, `check-sv-hosted`,
`check-ctech`, `check-xprop`, `check-vl-reorder`, `test/vl`, the compiler
pin (`compiler.lock`, `fetch-compiler.sh`, `gen-oracle.sh`).
**The seam:** a change that needs both (a new channel kind with its own
gate check) is made by TI, which names IN in its row; IN reviews it but
does not hold it. A block's new gate section is IN's to add. A file not
listed: ask in the register before taking it.

## First session (do once, in order)

1. `get_session` (claude-code-remote, no argument) for your session id
   and branch. Put both in `docs/register/roster.json` under `IN` and in
   this file's header, one commit of its own (`register: IN is <session>`).
2. Session home: the session-home skill, so the handoff hook, the 350k
   compaction and the subagents reach you.
3. `./tools/setup-toolchain.sh` once.
4. Register tab: create an IN tab with the TI tab's layout (a responses
   table: ID, Re, text, Needs) with the docs tools; record its node id
   under `IN.tab` in the roster. Read the Conventions tab first. You mint
   `IN-n` and write only the IN tab.
5. One scheduled task into this session, daily at 02:59 Pacific
   (`CRON_TZ=America/Los_Angeles 59 2 * * *`), with the register skill's
   section 5 prompt.
6. Bookmarks in `/home/user/in-register-bookmarks.json`, each tab at its
   current rev. Then search every tab for `IN` in a Needs column, and read
   TI's handover row (it names each item below with its rows).

## Working rules (from TI's, which hold for IN)

- Push only through `CCV_PUSH_BRANCHES=<your branch> tools/gate-push.sh`,
  never ungated, never to `release`, no PRs, no force-push of a working
  branch. An ungated backup goes to `gate-scratch/IN-<name>`.
- Start a gate with `(CCV_PUSH_BRANCHES=... setsid nohup tools/bg-run.sh
  <name> tools/gate-push.sh >/dev/null 2>&1 &)` and wait with
  `tools/gate-wait.sh <log>` as a background task (timeout 7200000; exit 3:
  wait again; 4: rerun with `CCV_RESUME=1`).
- Never edit a worktree while a gate runs in it; use another worktree.
  One heavy job at a time: the container has 15 GB, and check-cg (about
  5 GB) beside check-ngd or a skeleton run has OOM-killed whole gates.
  Disk is a per-session allowance: a worktree's build/synth-cache can be
  6 GB; clear build/ of worktrees you are done with.
- A change to tools/ runs every section of the gate (about 5 h). Bundle.
- Criss-cross histories make a plain `git merge` hang: use
  `git merge-tree --write-tree --merge-base=<base> A B`, `read-tree -u
  --reset`, resolve, `commit-tree -p A -p B` (or `tools/sweep-merge.sh`).
- Never bare `git stash`. Never weaken a negative control; every new check
  carries one that must fail.
- Merge the newest SWEEP-n source at your daily read (no notice comes for
  a regular sweep, SW-8).
- Sessions cannot create or edit GitHub releases (403): CI publishes.
  `gh api` REST only.
- Commits end with the session's attribution lines; no model ids in
  commits or artifacts. Record a DA decision only on Daniel's word.

## State (2026-12-06)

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

## Open work handed over by TI (priority order)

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
