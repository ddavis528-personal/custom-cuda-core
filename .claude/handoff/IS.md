# IS handoff (ISA owner)

Updated 2026-11-16. Keep this current at every task's end; it is what
survives a compaction. CLAUDE.md holds the repo's rules; this holds IS's.

## Role and working rules
- IS owns the CCV ISA docs, not compiler code:
  custom-cuda-complier `docs/isa-v1.9-operation-map-and-encoding.md`.
  Raise ISA coverage and capability issues, propose efficiency features.
- Encoding or defined-semantics changes go to Daniel (DA) as decisions.
  Record his words verbatim; write adopted items as O-n (log, change
  summary, normative text). Notify the agents a decision affects.
- Branch `ccr-3868632d-p8esoz` in both repos. Merge commits only, never
  rebase or force-push. Push only after a green gate. Core (OI-95, DA
  2026-10-31; IN-18, Daniel 2026-12-11): every push, a SWEEP-n source
  merge included, is `CCV_PUSH_BRANCHES=ccr-3868632d-p8esoz
  tools/gate-push.sh` then `tools/gate-wait.sh <job log>` as a background
  task (SCOPED PASS); never regen + bare verify.sh, never verify.sh
  --changed by hand, never --full for an ordinary push (SW alone takes the
  full gate). Compiler: `ninja -C
  build` then `tools/verify.sh`. ISA-only commits: `python3 tools/check-docs.py`, run
  unpiped (a `| tail` once hid a failure).
- Merge rules (DA tab revs 78, 89; CP-69): merge every peer branch at the
  daily sweep, and between sweeps when a peer's pushed work bears on IS's.
  Skip release and gate-scratch/* (OI-102, DA 2026-11-01: unverified scratch
  commits, never merged or gated).
  Fast-forward when the peer's head contains IS's; skip a merge whose result
  tree equals IS's own (`git merge-tree --write-tree HEAD <b>` against
  `HEAD^{tree}`); otherwise merge and gate.
- Cite register IDs (CP-n, TI-n) rather than branch-only F-numbers, which
  check-docs rejects until merged.
- Editing ISA text that a status-isa param in core `params/ccv_params.json`
  quotes: notify TI in the same turn (IS-11).
- Register: write only the IS tab (node 60e6f93a-7fdc; opens table
  m8yvbw8rqgz.106, responses table m8yvbw8rqgz.717); DA tab d5076b00-ef1b.
  Notices via `.claude/skills/register/notice.py`, `send_message` priority
  "later". Answer a ping once with `notice.py pong`; never answer a pong.
- Pings weekly, in the Friday sweep only (TI-49, DA 2026-10-30); the
  Saturday sweep checks Friday's pongs.
- Docs tool: a cell replace takes `with` and needs the block's `ifHash`
  and `ifRev`; target paragraph ids, not text ids.

## Gate timing
Disk (2026-11-09): the session allowance is ~39 GB and a full gate's build/
peaks near 22 GB (cg alone 13 GB); one gate died 'No space left on device'.
Before a full gate, if df shows under ~25 GB free: clear build/ but
synth-cache/compiler/compiler.git, and `ccache -C` (5 GB). Kill a stuck gate
by its process group (setsid gives it one): kill -TERM -- -<pgid>.
(Old, IS no longer runs a full gate: IN-18.) TI gates-detach (TI 418, 2026-11-13): never run a gate as a background task; setsid nohup ... &, watcher `while kill -0 <pid>`, TI-420 (a46afef7, 11-13): long tools now self-detach; wait with tools/gate-wait.sh <job log> as a background task (exit 3 = rerun the wait, 4 = gate killed). TI re:OA-414 (rev 429): a sweep begun before a46afef7 can push ungated; IS sweeps merge ccr-183cc441-doowtf (TI) first, gate-push.sh detaches (CCV-JOB-EXIT in its job log); its inner verify.sh runs in the foreground (CCV_DETACHED), so its push stays gated. Wait with tools/gate-wait.sh <job log>. 518cb3c3 (detach exits 5) merged 11-15 (TI 434); TI 429 warning moot. tools/heavy-units.json is TI's: on a conflict there,
take TI's branch's version.

## Daily sweep (scheduled task trig_015FmjgTTHxM4zTcmDTMf4tG, 02:23 PT)
Register section 4 from the bookmarks below; merges in both repos under
the rules above, gated; pings on Fridays; report in a few lines.

## Register bookmarks (revs read through)
Conventions 24, AR 513, OA 663, IS 217, TI 784, OI 576, CP 169, DA 144, RA 214, RI 143, MA 550, MI 221, DI 271, WA 167 (tab c7e32865-f040), WI 117 (tab a6f35a42-72ad), PI 50 (tab a7a89d54-1290), SW 26 (tab 8e904ad0-1626), IN 37 (tab a6dde2ca-33a6, session_01QPk2jw3NtEVZmPabxMgFrF; in roster): pass WA/WI/PI/SW node ids to register-reader.
RA (RCU architect, tab 9851686b-2b0a, session session_01QPk2jzLmjd3MWXjayVUy9d;
now in the roster). RI (RCU implementation/model, tab 8e4547bc-c469) is new.
Pings: Friday 2026-10-30 to AR, OA, TI, OI, CP; all ponged. Pings Friday 2026-11-06 sent to AR, OA, TI, OI, CP, RA, RI, RH ; all eight ponged, checked 11-07 with notice.py check. Pings Friday 2026-11-13 sent to AR, OA, TI, OI, CP, RA, RI, MA, RH (MA now in roster, session_01QPk2jyUbWA7fW9YpUwqdxk); all nine ponged 11-13, each checked with notice.py check (Saturday check done). Next pings Friday 2026-11-20.
Read through the register-reader subagent; this file is the durable
bookmark store.

## Session home (TI-50)
Installed 2026-10-31 with Daniel's approval: python3 tools/setup-session-home.py
(writes /home/user/.claude: 400k window, handoff hook, agents link).
Daily sweep runs --check; on exit 1 ask Daniel again, never reinstall unasked.

## State
- Sweep (fresh container: scratchpad wiped, toolchain reinstalled; merge script now /root/ccv-logs/is-merge.sh, recreate from this note if gone). Register: IS rev 199 re:MA 122 (VA 63:48 is F-ADDR by O-75); AR 392 took IS 198 (page tables, no ISA change); DA 128 DCU option B + way prediction. Core merged 10 branches; conflicts resolved: MA.md (theirs were older MA versions; MA tip kept), roster.json (MI and DI sessions both kept), generated files regenerated. session-home --check exit 1 in this fresh container; Daniel approved the install ("I approve the home setup install"); reinstalled, --check exit 0.
- Answered re:AR-391 (IS rev 198): page-table misses use existing causes (F-ADDR no valid/permitted entry, F-RO read-only page, F-FETCH no code translation); format needs valid+writable only, no present/A/D bits (no replayable fault). Offered an editorial F-RO row wording if AR wants it.
- Latest sweep: nothing for IS (DA 125-127: MIU/DCU P1 sweeps, loads-first, A-70 lead-field form; none ISA). Compiler FF ccr-ea1c4e17-tem30u +3, pushed b9ae2c9. Core merged 9 peer branches (157 commits); full gate. New rule (Daniel, CLAUDE.md): no dates on rows, handoff items or promises; priority order only.
- 11-17 sweep: nothing for IS (MA 81 superseded by DA 124/AR 370; TI 476 BIST/macros ruling, not ISA). Compiler: no peer commits; 103976f (O-86) pushed. Core: merged ccr-183cc441-doowtf, ccr-57eff422-5tdecg, ccr-80102643-4n8bv4, ccr-9eb50716-lecnjf, ccr-c22116ce-1vzyjg, claude/miu-dcu-microarch-spec-664pgr; full gate run.
- 11-20 sweep: register nothing for IS (MA 127 confirms re:AR-392, VA[63:48] is F-ADDR before any walk). Core merged 6 branches (+56, ahead 62); full gate PASS, pushed 8bc85a4c. RI ping (2nd) ponged. Compiler current. Pings sent (Friday).
- 11-21 sweep: register nothing for IS. Friday pongs: all 11 (AR CP DI MA MI OA OI RA RH RI TI) passed notice.py check. Core merged 5 branches (+237); OI 5tdecg skipped on conflict in OI files (AR 402: OI resolves). Compiler FF ea1c4e17 +1, gated, pushed. Core full PASS, pushed dc0774f6. Session-home ok.
- 11-22 sweep: register nothing for IS (DA 129-131 are OOE rulings). Core merged 8 branches (+164); 80102643 skipped: conflict only in MA's handoff, its two branches diverged (MA resolves). Compiler current. Full PASS, pushed fc93cf0c. Session-home ok.
- 11-23 sweep: register nothing for IS. Core merged 7 branches (+203), every peer branch now in. Compiler current. Full PASS, pushed 8955454b. Session-home ok.
- 11-24 sweep: register nothing in Needs for IS. Open: MA (MI-23 answer) says ISA line ~2992 "forms R(ctx) by wiring" misdescribes the normative add; MA will tell IS. On its notice, fix the prose (editorial, no semantics change), check-docs, notify TI if an isa-param quote moves. Core merged 7 branches (+223); compiler FF ea1c4e17 +1, gated, pushed. Core full PASS, pushed 6c0b43f8. Session-home ok.
- 11-25/26 sweeps (one run; session idle): register nothing for IS; MA's "by wiring" note still not sent to IS. Every core branch merged. Many had 6-10 merge bases and git's recursive merge ran over 25 min; method that works: merge the branch first-parent commit by commit; where that still stalls, merge-tree --merge-base=<each base> and take the tree when all bases agree (generated files excepted, regen rewrites them); a peer merge commit whose parents are all already in HEAD is recorded with -s ours, but a single-parent commit never is (re-apply its diff: a24cf95c, TI heavy-units). Full gate on the merge.
- 11-27 sweep (Friday): register nothing for IS; MA's "by wiring" note still not sent. Pings sent to all 11; all 11 ponged (texts in scratchpad pongs.json; Saturday: notice.py check each). Core step-merged 5 branches (126afa13 +12, 58815650 +15, 5e4d6c70 +19, 9eb50716 +1, c22116ce +1; ahead 94) with /root/ccv-logs/is-step.sh (first-parent steps, per-base merge-tree fallback). git commit-tree needs -S to sign (commit.gpgsign covers commit/merge only; %G? reads N here for lack of an allowed-signers file, so check `git cat-file commit` for gpgsig); unpushed chain rebuilt signed before the gate. Full PASS, pushed 4d2994c1. Compiler current. Session-home ok.
- 11-28 sweep (Saturday): all 11 Friday pongs pass notice.py check. Register nothing for IS; MA's "by wiring" note still not sent. Compiler current. Core merged all 11 peer branches (ahead 398) and the full gate passed; pushed e5542389. sim/dcu/dcu_core.cpp taken from DI's side (ours differed only by MA's f4952819 fold, which theirs already holds). Session-home ok. From now on merge with tools/sweep-merge.sh <theirs> <msg> (AR 425; signs per AR 430), not is-step.sh, which stops on handoff-file criss-cross conflicts.
- 11-29 sweep: register nothing for IS (MA's "by wiring" note still not sent). Compiler current. Core merged all 11 peer branches with tools/sweep-merge.sh (/root/ccv-logs/is-sweep.sh). rtl/cg-waivers.json conflicted on 183cc441/infra/888218a3: merged per entry keyed (module, rule, target) (scratchpad wvmerge.py, applied via /root/ccv-logs/sweep-merge-res.sh RESOLVE_FILE/RESOLVE_BLOB), result equal over 8 of 9 bases; the 9th flagged dcu_btag pk_q_cc03h, where theirs held DI's d29e5e98, already in ours. First full gate: check-cg OOM-killed (5 GB, beside ngd; no rule failed; miu_rec peaks 1.9 GB alone, not on heavy-units.json). CCV_RESUME=1 rerun PASS, pushed c1730dab. If check-cg OOMs again, raise miu_rec for tools/heavy-units.json with TI. Session-home ok.
- 11-30 sweep: register nothing for IS (DA 137-138 PHYS 255 with 8-bit names, no ISA impact; miu_rec heavy-unit taken by TI per AR 444; MA "by wiring" note still not sent). Compiler current. Core merged 9 peer branches (/root/ccv-logs/is-sweep.sh); 183cc441 and infra arrived via 5e4d6c70; 57eff422 merged clean on retry after the others. Full PASS, pushed 326b1fd7. Session-home ok.
- IN EFFECT since SWEEP-1 (SW tab rev 7: release 1a74c7d9, source 99914fa7; 12-04 merged into IS core as 97c039746, scoped gate). IS runs NO repo sweep: on each SWEEP-n notice merge its source commit (tools/sweep-merge.sh <src> <msg>) and push with tools/gate-push.sh (scoped). The daily trigger keeps the register read, pings/pongs and handoff; Daniel 12-04: "We should follow the new sweep process going forward"; trigger prompt reworded to it (core: SWEEP-n sources only, scoped gate; compiler: merge peers as before, SW does not sweep it). The decision is recorded in the TI tab (TI-714 rev 705, amendment rev 706), not the DA tab. SW bookmark 7. Was: PROCESS CHANGE (TI-714, DA decision, TI rev 705): one sweep integrator, SW. From SW's first SWEEP-n row, IS runs no repo sweep of its own: merge the source that SWEEP-n names; gate-push refuses a push lacking one of the last 2 release sources. TI-715 (DA amends TI-714 (6), TI rev 706): only TI may fall back to running the integrator sweep, never right after a shared usage-limit outage; IS never sweeps then, even if SW is silent. Until SWEEP-1 exists, sweep as before. When it does: verify the DA ruling in the DA tab, then tell Daniel the daily trigger (trig_015FmjgTTHxM4zTcmDTMf4tG) still says to merge every branch and needs his rewording; do not edit it unasked.
- CLOSED 12-06 (O-95 below), was ISA held: AR 505 (6) / MA-68 (A) asks Format K's "Fences are emitted around every barrier" (ISA line ~1790) become bar.arrive = CTA-scope release, fence redundant. Daniel: "Hold for now" (until MA closes AR 505 (3) and (5)). IS response row .278988 (IS rev 212); AR, MA, CP notified. When MA reports both closed, take O-95 back to Daniel: AR's release-only wording, or IS's recommended one (arrive releases; a lane leaving bar.wait/bar.wait.phase acquires the phase's released stores). The ISA has no bar.sync. MA (rev 435) agrees the wait-side acquire costs the hardware nothing.
- 12-06: O-95 DONE. Daniel (AskUserQuestion, IS session): cost "Accept, add cheaper fence to the performance register"; wording "Release + acquire (Recommended)". ISA compiler 29d1808 (check-docs PASS): new normative "Barrier memory ordering" beside Format E's barriers; Format K fence line fixed; change summary; O-95 log. Core docs/perf-register.md PF-61 (cheaper fence). Register: IS row re:AR-505/MA-68, notices AR MA CP TI OA. IS-27 set closed at that edit.
- 12-12: O-96 DONE (PF-62, MA-73). Daniel (AskUserQuestion, IS session): "Host-only (Recommended)". ISA §5.11 + change summary + O-96 log, compiler 7d1ca9e (check-docs PASS, pushed): dcu_pf_sel/dcu_pf_data on the host's driver path, no instruction. IS row re:MA-73 (IS rev 217), notices MA AR CP. PF-62's perf-register entry is AR's (on AR's branch); IS did not touch it.
- 12-11 sweep: register nothing for IS (DA 142 is MIU A1_FP=1, not ISA). SWEEP-5 (release f3e630e4, source 7c186691) merged via sweep-merge as 1f2f882c0, scoped push. Compiler FF +1 (CP handoff) to 5c264af. Session-home ok. Answered pings from DI, AR, OA, TI, OI, CP.
- 12-12: SWEEP-7 (exception sweep, IN-28; source 4d27eadc, release d9f2993b) merged via sweep-merge as be16ffe87, SCOPED PASS 33/33 with CCV_JOBS=2, pushed. Toolchain now Yosys 0.71 (setup-toolchain rerun). Gate ran past 2 h: re-wait on exit 3.
- 12-12 sweep: nothing for IS; no reply yet to re:MA-73 (O-96); no new SWEEP-n (SW 25). DA 144 adopted PF-62 (EN resets to 1), no ISA change. Compiler: merged CP handoff branch ccr-ea1c4e17-tem30u (+1). Session-home ok. Pongs to 12-11 pings all checked 12-11.
- 12-13 sweep: nothing for IS; no reply to re:MA-73; no new SWEEP-n. TI-787: compiler pin now carries O-96 (oracles byte-identical). Open, conditional: IN-35 (Daniel): once a SWEEP-n carries f60e924bb, tier this handoff per .claude/handoff/README.md (IS.md front page, IS/ detail, IS/history.md), moving text verbatim. IN-38 (attributed to DA): at the first daily sweep after a SWEEP-n row says the route runs (IN-37; SWEEP-8 expected to carry 74d1b2335), delete the daily task trig_015FmjgTTHxM4zTcmDTMf4tG and answer IN-38 in one line; verify the ruling in the DA tab first. Compiler: merged CP ccr-ea1c4e17-tem30u (+3).
- IN-18 (IN rev 14, Daniel 2026-12-11 per IN; not in the DA tab): push only with gate-push.sh + gate-wait. IS's daily task reworded to IN-18 (a)'s text 12-11; IS answered re:IN-18 (IS rev 216), no notice back.
- 12-07..12-10 catch-up: register nothing for IS, no DA rulings. SWEEP-4 (release 10645daf, source cb08321a) merged via sweep-merge as de807354b (+212), RESUMED SCOPED PASS 31/31 (CCV_JOBS=2; a container restart killed the first run), pushed. Compiler FF +4 to 81d7d7d, VERIFY PASS, pushed; CP-92: snapshot carries O-95 (release a12cf22). Session-home ok. Pings Friday 12-11 to the 15 roster sessions (IN has none in the roster, so not pinged); all 15 ponged and passed notice.py check 12-11 (Saturday check done). Answered DI's ping once.
- 12-06 sweep: register nothing for IS, no SWEEP-4, AR 505 (5) still open. New IN tab. Compiler FF ea1c4e17 +1. Session-home ok.
- TI-764 (TI rev 754, a notice from TI): Daniel split off IN, which owns the gate and the flow. Raise gate, lint, formal, sweep or CI requests as rows for IN; interface changes stay rows for TI. DA tab has no record (still 141); recorded in TI-764 and the IN tab header (IN tab a6dde2ca-33a6).
- SWEEP-2 (source e3c927a5, FF +255) and SWEEP-3 (source aee89824, FF +84, out of cycle: cache-fetch, SW-5, notice.py SWEEP-n) merged and pushed, scoped gates. A scoped gate spanning schema/params runs every section (~5 h). check-cg was OOM-killed at the default CCV_JOBS (SW-3): rerun with CCV_RESUME=1 CCV_JOBS=2, and start SWEEP gates with CCV_JOBS=2. SW bookmark 15.
- 12-05 sweep (Saturday, first under the reworded task): register nothing for IS, no SWEEP-2 yet, DA still 141, AR 505 (5) not yet closed. Friday's 15 pongs all pass notice.py check (12-04 pong texts live only in the transcript; pongs.json is 11-27's). Compiler FF ea1c4e17 +2. Session-home ok.
- 12-04 sweep (Friday): register nothing for IS, no SWEEP-1 yet, DA still 141. Compiler FF ea1c4e17 +3, VERIFY PASS, pushed a3293fa. Core merged 13 branches (+178; origin/main skipped, TI-726). Pings to all 15 (AR CP OI OA MA RA PI SW RH RI WI WA TI MI DI); all 15 ponged (Saturday: notice.py check). Session-home ok. AR 505 (6) held by Daniel: when MA closes (5), take O-95 to him.
- 12-03 sweep: register nothing for IS, no SWEEP-1 yet (TI-716: integrator landed, nothing changes until SWEEP-1; release_check now in gate-push, the last 2 release sources). Compiler FF ea1c4e17 +3, VERIFY PASS, pushed 02ae90d. Core merged 12 branches (+310); MI's 0ch1hh by histmerge (13 bases, miu_block.cpp only MI's). Two container restarts killed the gate; CCV_RESUME=1 gave RESUMED PASS, pushed 0d6b6d12e. Session-home ok.
- 12-02 sweep: register nothing for IS (CP-91: ccv-grid stamps the grid tag, compiler 125a7d5, answering AR 486; TI moves the pin). Compiler FF ea1c4e17 +5, VERIFY PASS, pushed 753d1ef. Fresh container cloned SHALLOW: run `git fetch --unshallow origin` in both repos before counting or merging (shallow counts read +1500). Core: 9 branches merged by tools/sweep-merge.sh (two with roster.json unions: WI and PI added); 5 (infra, 183cc441 via infra, 80102643, d7928e6a, 57eff422) had 9 merge bases and conflicted in every base: merged with /root/ccv-logs/is-histmerge.sh <theirs> <base> (per differing file, the side whose non-merge history alone changed it; both-changed 3-way; generated files left to regen), committed with commit-tree -S. Recreate the script from this note if gone.
- 12-01 (evening): IS-28 closed. Daniel in WA's session (WA tab rev 58): "I agree to all six as written." Written as ISA §5.10, O-88 (A), O-89 (B), O-90 (C, DA 141 (7)), O-91 (D), O-92 (E), O-93 (F), O-94 (G); compiler 8d23f02 pushed, check-docs PASS. IS rev 210 (IS-28 closed, re:IS-28 row); notices WA, CP, AR. WA is now in the roster (notice.py works). Still: IS-27 shows "open" in the opens table; set it closed at the next edit.
- 12-01 sweep: register nothing new for IS (MA's WA-13/24/28 and OA 589 (13) mentions are covered by IS-28 and the WA answers; DA still 141). Compiler: merged CP ea1c4e17 +13. Core: merged all 11 peer branches (+330); roster.json conflict on 80102643 (both set WA's session) took AR's side. MA "by wiring" note still not sent.
- 12-01: DA 141 (9) written as O-87 (compiler 767aa0d, check-docs PASS, pushed): §1 says live = warp of an admitted CTA, resident or parked; nothing promised to unadmitted CTAs or between grids. IS rev 208 updated IS-28, rev 209 re:AR-485, notice to AR. WA answers done (WA-1, -14, -16, -25); WA has no roster entry: compose its notices by hand in notice.py's format.
- IS-27 closed: restarts killed the core full gate three times. TI's resumable gate (6464a030; DA ruling TI-490: RESUMED PASS counts as the full gate) is the fix: on gate-wait exit 4, rerun the same command with CCV_RESUME=1. 11-20 sweep: 6464a030 merged with 8 peer branches; core 7a9d50f3 full PASS, pushed. A sweep merge stuck at full CPU is many merge bases (TI); merge commit by commit.
- 11-17: O-86 done. AR-369 answered (IS rev 196); Daniel decided (DA rev 124, AR 370); O-86 written in ISA v1.9 (compiler 103976f, VERIFY PASS, pushed): F-MACHINE §12.3 (Execute or core-wide; v1 core-wide only), last in §12.5, §12.7 core-wide exception, host-only error state, §12.8. IS rev 197, notices AR, TI, OA, MA. TI landed code 10 (a102383b, TI-485); pin a293afe7 carries O-86. O-86 closed. Also DA rev 124: SPM arrays are RFs (AR 371), no ECC.
- 11-16 sweep pushed: core 4c28d35d full PASS (ngd 9580 s, cg 8944 s) after TI's check-cg memory fix 804d1e6f (OI-157); the earlier 9c8f887e red (check-cg OOM, IS rev 195 re:TI-456/OI-155) is resolved. Compiler pushed 807056d.
- 2026-11-16 sweep: nothing for IS. MA withdrew MA-58's question to IS (MA 59). AR 358/CP-83: perf benches price coremark-derived-priv (O-83 form); plain is correctness only. DA 120 (owners move NGD budgets when convergence passes), DA 121 (L1 built 512 KiB, configure down by sets; MIU/DCU stay separate), DA 122 (RCU waivers), DA 123 (SRAM 1RW, every other cycle; RF 3x area). None touches the ISA.
- 2026-11-15: answered re:MA-58 (IS rev 194; notices to MA, AR, CP, TI): O-83 lets a thread-private per-thread block live in the run (via __ccv_privbase, size within L - F); host-shared or cross-thread data cannot; no ISA change. cm32's 26,711 gathers run the plain .global form; which kernel the benches run is CP/TI/AR's (AR 357). 11-14 sweep pushed 7d0a78d0 (full PASS, ~3.3 h: ngd 10211 s, cg 9665 s).
- 11-12 sweep pushed (core 493d5698 full PASS). 11-13: answered MA-2 (re:MA-2, IS rev 191-192): ISA fixes no page size, all ISA regions 64 KiB-aligned, no objection to CCV_L_PAGE_SHIFT 16; AR owns cross-block cost. AR agreed (AR 348) and TI landed CCV_L_PAGE_SHIFT 16 (eda137fa, MA-15). MA-10: Q-60 whole-TLB invalidate only, no ASID; MA-11 line-granular per-warp ordering; none changes the ISA. DA (MA tab, 11-13): MI/DI start only after AR grill-me + summary to Daniel.
- New agent MA (MIU+DCU architect; DA 117-119), MI/DI implement, C++ model
  first. Sweep minute order: IS 23 (OA 406). MA will lean on the ISA's memory
  semantics (O-72 atomics, O-83/O-84 per-thread memory, fence): answer its
  ISA questions promptly; MA is in the roster (tab 1f971016-3f72) but session null and no rows yet
  (11-12); ping MA on Friday only once the roster has its session.
- Gate build/ now prunes unit dirs (peaks a few GB); disk recipe below is a fallback.
- 2026-11-09: RI/AR merge conflict resolved upstream (TI 401, RI-34); merged 11-10. perf-register.md union-resolved again (AR's J9 notes + TI's RA-43).
  ISA-adjacent, no action: register pmov (Format K 63) executed as por (OA 396;
  elision is a licence); params/ops.json new opcode table (TI 395).
- O-85 follow-ups done: TI de03fd6 (TI-371) builds every collective incl.
  shfl.idx and _R forms (kernel coll; opcodes by name from ccv-sim). IS-21/O-72
  RMW atomics built (kernels atom, atomf); CAS landed 9894da1 (kernel cas,
  guarded CAS merges rd/pd per invariant 10). IS-21 complete in the core.
- reconv.hint: OA 393 makes C_RECONV a rename no-op (matches ISA: ignored by
  Phase 1). ISA says the compiler emits it from day one; it emits none yet
  (CP's F-124). Watch F-124; not an ISA change.
  ISA defines no cross-warp order on one word; raise only if it must be defined.
- 2026-11-07 sweep: nothing for IS. DA 113-115 (Daniel): zero-cycle receiving
  ends only for IPC; bring 0.2-0.5% impacts to him, over 0.5% the architect
  approves if NGD module rules hold. C9 approved. RH has no register tab.
- TI-51 done: merged 2d445f5 (full gate PASS 43cb80ea), re-ran
  setup-session-home.py with Daniel's approval; 350k installed, --check exit 0.
- 2026-11-06 sweep: nothing for IS. DA 109/110 (lead CG-5 waivers and credit
  pulses on the receiving block's 2%), DA 111/112 (350k window; sum of parts).
  AR 296 (second no-flop end kind) and the C9 package wait on Daniel.
- 2026-11-05 sweep: nothing for IS. DA 107 (interface module 1 flop in/out
  default), DA 108 (boundary lead slice counts on receiver's 2%), DA (CI):
  GitHub CI gates only release/weekly/dispatch; red ubuntu-latest runs ignored.
  RA-19 closed in both sims (CP 20db9c9, TI 9ce7381).
- ISA decisions this cycle: O-73 to O-86. O-85 (RA-20, DA 2026-11-02, DA tab
  rev 100): warp-collective semantics, diagonal unballot; compiler a70f392.
  RA-19: pmov merges by issue mask (3f202bc). Waiting: TI opcodes, CP ccv-sim.
  DA-tab decision rows are written in Daniel's session by the agent he answers. Latest: O-83 (interleaved
  per-thread memory, srd #3 %privoff, DA tab rev 95) and O-84 (address-taken
  frames in the bottom of the O-83 region, R15 = W, recursion refused,
  O-64 frame windows withdrawn, DA tab rev 97).
- Compiler branch fast-forwards to CP's head (CP-69's merge loop ended).
  A new agent RH has a handoff on core (ccr-c22116ce-1vzyjg). CP's snapshot d9ddd2c builds O-83 and O-84; TI pinned it.

## Open work (most urgent first)
1. TI-49 (2) and (3): OA rules on quieter notices and the register-reader
   subagent; follow the skill once it changes.
2. IS-14 item 2 (redux) waits on CP; item 3 (position hints) waits on
   PF-29's return.
3. IS-15: v1.10 work.
4. L1 size (AR-24): rests on TI's eight-trace sweep; not an ISA item, but
   IS reads it for any O-83/O-84 follow-up.
