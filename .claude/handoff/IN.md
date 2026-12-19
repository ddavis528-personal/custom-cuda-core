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
