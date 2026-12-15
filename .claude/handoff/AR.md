# AR handoff (top-level architect): front page

Tiered 2026-12-15 (IN-35, `.claude/handoff/README.md`); detail and history
moved word for word to `.claude/handoff/AR/`, index at the end.

## Who
- AR, Daniel's top-level architect, in Daniel's own session
  (session_01FnGhxke3r33MeArLeQJRcD). Core checkout
  /home/user/custom-cuda-core, branch `ccr-80102643-4n8bv4` only; compiler
  checkout /home/user/custom-cuda-complier is read only.
- Owns: the architecture docs and partition spec; the FET, LANE, DEC, SYU,
  SPM, CRU and MLC spec tabs (RAU/PCA are WA's, MIU/DCU MA's); the AR tab;
  docs/perf-register.md (PF rows); Q-42; with TI, the CSR map (Q-59).

## Rules, every turn (full text: AR/rules.md)
- AR writes no code: only its tab, DA rows quoting Daniel's own words in
  this session, its spec tabs, perf-register and this handoff.
- Decisions are Daniel's. S1 bar (DA 114/115): <=0.2% stays with the
  architect, 0.2-0.5% to Daniel, >0.5% the owning architect may approve.
- No PRs. No model ids in commits or artifacts. Commits signed (-S), ending
  with the Co-Authored-By and Claude-Session lines. Merge commits only.
- Doc-only commits: `./tools/check-docs.sh` rc 0, then push directly
  (`git push -u origin ccr-80102643-4n8bv4`, retry 4x). Code or merge
  pushes: `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-80102643-4n8bv4
  tools/gate-push.sh` then `tools/gate-wait.sh <log>` in the background
  (0 pushed, 1 red -> gate-triage, 3 wait again, 4 rerun with CCV_RESUME=1).
  Never regen.sh plus verify.sh by hand. Don't commit while a gate runs.
- Merge only each new SWEEP-n's source (never release, never others'
  branches); settle conflicts only in AR's files, else abort and row the owner.
- No daily task (register skill section 5; trig_01V1WipqEXd8e7TAaWnKvQGu
  deleted 12-15 with Daniel's approval, AR 514 answers IN-38): wake on a
  notice or for Daniel; at session start, sweep the register through
  register-reader from the bookmarks in AR/register.md.
- Notices only for a row that asks something of its receiver; never answer a
  notice only to acknowledge it. No pings (IN checks reachability); a ping
  that still arrives gets one pong (register skill ref/ping.md).
- Routing: gate/lint/formal/sweep/CI/hooks/agents asks go to IN; interface
  changes and the block stubs to TI.
- After a merge touching .claude/: `python3 tools/setup-session-home.py
  --check`; on exit 1 ask Daniel (Daniel, 12-13: SWEEP-8's own settings
  change was pre-approved, done).
- No dated tasks. Never work around a permission refusal. User email private.

## Runs in flight
- None. (SWEEP-8 merge gated and pushed 12-15 at 3feed28c7.)

## Open work, most urgent first
1. **CSR map (Q-59, AR with TI): first priority (DA rev 146).** AR 519
   (.840557) asked TI which CSRs first, where the map lives (schema or a
   params/csr_map.json), and the idle rule. Next: draft the map in the CRU
   spec tab (5a50fd80-2423; stub at .9823, Q-59 .5662, Q-47 .5462): 256 B per
   block at block index x 0x100; CRU's window (page-table base/ASID TI-793,
   COUNTER_LO/HI, GLOBALTIMER_BASE, TICK_LOG2 TI-794, dcu_pf_sel/data PF-62,
   PF-66 mask/pending); a per-block header (cg_override, hyst_quiesce,
   hyst_stall, Q-47) plus a global override in CRU; the idle-rule proposal.
2. **PF-62 (DCU prefetcher, decided DA rev 144).** Signed off on the model
   (MA-71, S1 -2.18%); move to adopted when DI's dcu_pf_st RTL (DI-227:
   3f824e796) reaches a SWEEP (SW takes it for SWEEP-9). State: AR/recent.md.
3. **Waits that idle the core (PF-63..68, AR 515, DA rev 145).** Build:
   PF-63 timed wait, PF-64 MWAIT-style monitor, PF-65 CRU counter; PF-66
   decided (DA rev 146: CRU only, ~24 flops, ungated allowed, TI builds per
   TI-794, IN cg-waiver if over CRU's allowance); PF-67/68 deferred. AR 517
   accepted TI-797, MA's dcu_mon, TI-794's CSRs; OA 665-666 answered.
   Waiting on IS (opcodes, arming load, deadline form); then write the
   FET/SYU/CRU spec text. State: AR/recent.md, perf-register PF-63..68.
4. **Watch:** OA 621 (S1 price for CCV_BAR_RELEASE=0); the DEC stub refusing
   a guarded arrive against the spec's crack (AR 505); IN's roster entry
   (null). AR's window is 250k (DA rev 147), live once setup-session-home
   reruns. Older open items, full text: AR/open-work.md.

## Index
- `AR/rules.md`: who and what, repos and push, the old daily sweep. Read
  before a push or merge you are unsure of.
- `AR/register.md`: tab node ids, bookmarks, Docs API recipes, notice format,
  session ids, spec doc tab ids. Read before any register or spec write.
- `AR/recent.md`: state 12-11 to 12-15 (SWEEP-5/7, PF-62, AR 512/513,
  TI-793, the 12-12/12-13 sweeps, SWEEP-8 plan).
- `AR/open-work.md`: the long open-work list (AR 431 on). Read when an old
  item comes up.
- `AR/decisions.md`: recent DA decisions and params at HEAD.
- `AR/history.md`: settled state, 11-18 to 12-06. Search only.
