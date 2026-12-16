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
- Pushed: 7ecbd2bd7 (IN-51: notice.py fresh, no scheduled merge; SWEEP-9
  source merged). Gating in in-formal: 6c96c38e7 (check-top-pure on
  read_slang) with 702d41208 (IN's window 300k), log
  /root/ccv-logs/job-gate-push-20261215-103357-25585.log. On PASS: ff
  /home/user/custom-cuda-core, run `python3 tools/setup-session-home.py`
  there (Daniel asked for 300k, 2026-12-15), then an IN row naming TI for
  the port (its file: three slang reads, $buf folded, mutants declare
  first, exit 3 for a failed read or a mutation that no longer applies).
- Next push, after that gate: in-handoff carries 86f62f023 (SWEEP-10
  source fe58036b0 merged; compact-windows conflict kept both AR 250k and
  IN 300k) and b9a511ffe (SW-13: route never rings a prefix with no roster
  tab; answered as IN-54, IN tab rev 46, no ring).
- Committed, unpushed (in-handoff): b814efd86 (IN-56: route reads every
  citation form, --check ring check; then write IN-56, Needs SW: add step 3
  to SW/procedure.md, which is SW's; ring SW) and 189e1619c (IN-57, MI-199:
  heavy-units.json off_heavy [miu_rtl], gate-apart.py hold/check, check-cg
  heavy-spans; verify.sh maps to ALL, so the push is the full gate; check the
  miu_rtl hold line and 'off heavy units' PASS; then write IN-57 Re MI-199,
  Needs MI, ring MI).
  And 723fddec2 (WA-38, WI-69: sim/rau, sim/ooe, sim/pca map to rcu_ls;
  rcu_ls_models() in the selftest): then write IN-58 Re WA-38, done, no
  ring (WA need not act). WA's branch merged (1ca850f62) per notice.py fresh.
- Verilator build speed (Daniel, 2026-12-15, task #29): ccache was
  thrashing at its 5 GB default (4.87 of 4.95 GiB touched in 2 h). This
  container set to 12G by hand; ba845a575 (push-lib ccache_size, run by
  gate-push and the sweep; check-sweep controls) pushes on a small scoped gate
  right after 576b5925f's full gate. Then: measure ooe_rs in /home/user/in-meas
  (ee1b98b0c, MEASUREMENT ONLY: CCV_CG_TIMES per-command times; never push),
  -O0 replay harnesses (RI-70: clang -O0 matched -O1), CI ccache via
  actions/cache (ci.yml maps to ALL: ride with the -O0 change).
- Pushed 7ad2bbf4b (IN-56 route, IN-57 off_heavy: 'miu_rtl held, 30
  holds, never beside one', IN-58 rcu_ls scope). Rows IN-56..59 written (IN
  rev 48); SW rung (IN-56: step 3 into SW/procedure.md), MI rung (IN-57:
  merge and rerun). TI-811's merge (a540b94d9) is accepted as IN-59; it
  pushes after the ccache fix (ee3680717 gating now), on a full gate.
- DI-237 (DI rev 283, Needs IN): zero-byte synth-cache entries served as
  hits. Fixed in 6a3e6294e (whole_json; selftest 20a; 3 mutants caught);
  rides with TI's merge on the full gate. Then IN-60 Re DI-237, done, no ring
  (DI says nothing is needed from DI). Cause: Yosys write_json exits 0 with an
  empty file on a full disk (DI's previous gate filled it).
- Waiting: OI on IN-53 (OI.md cut from 166.7 kB to 6.5 kB with no OI/
  detail files, page stale at OI rev 564; OI rung); PI deletes its daily
  task (IN-52, Daniel approved, PI rung).

## Open work, most urgent first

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
