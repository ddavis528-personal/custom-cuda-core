# SW handoff (sweep integrator)

Session session_01QPk2jvf6wULgurojSgKGjW, branch `ccr-b38c7f66-le34d0`
(custom-cuda-core and custom-cuda-complier). Role by Daniel, 2026-12-02;
the process is `docs/sweep-integrator.md`. SW merges every agent's pushed
work, runs the full clean gate, cuts the release, posts SWEEP-n and runs
the route. It writes no design, RTL, model, schema or params change.
Tiered per `.claude/handoff/README.md` (IN-35).

## Rules every turn (full text and reasons: SW/rules.md)

- Push only through `tools/daily-sweep.sh`; never ungated, never force, no PR, no branch deletes.
- Never resolve a conflict in others' work; a tool bug is a row to IN.
- A sweep is complete only when CI's run on `release` is green and its synth-cache asset is published; a red CI run is triaged at once (Daniel, 12-17; SW/procedure.md step 3).
- A red gate: `gate-triage`, then `--skip=<branch>` plus an SW-n row. Two design reds in a day: release nothing, tell Daniel.
- Pre-check lint, regen, check-skel, gen-oracle, the fet/dec/syu unit tests and pca_stats on the fetched tips right before launching (SW/procedure.md step 8).
- One heavy job per container; never commit on the branch while a sweep's gate runs.
- Regular sweeps send no notices; an exception named by Daniel, TI or IN notifies every agent with a session.
- The route runs after every sweep gate, released or not (SW/procedure.md step 7).
- No dates on rows or tasks, no model ids in commits or rows; commits carry the session's trailer lines.
- After a usage-limit outage, run the delivered trigger's sweep; no extra catch-up sweeps.

## Runs in flight

- CI on release b4cf5a580 (SWEEP-21): run 51841623509 RED in the join
  only. cg/ngd/rest parts all green (split fixed the 6 h cap), but
  gate-combine --cache-into refused gate-rest (no synth-cache), so no cache
  published; scoped gates seed from d29a212d6. SW-24 to IN (rev 96, IN
  notified). No re-run asked (it fails the same). SWEEP-22 with IN's fix
  is the check; on green+cache close SW-24 and SW-21. Tell Daniel at once
  if SWEEP-22 lacks the fix.
- IN fixed SW-24 (IN-187, IN rev 167): a84ed99af on rzr9cy, tip 249a5989b;
  SWEEP-22 must carry it; join red again -> ring IN. IN-186 (fea4ba0e7):
  budgets/waivers moved to rtl/<blk>/budget/ and rtl/<blk>/waivers/; a branch
  still on the old rtl/<name>.json layout conflicts in the merge. IN offers
  `tools/ccv_budget.py --resolve` / `--split` then `--check`. Daniel
  (12-26): SW may settle conflicts that are only these file moves itself;
  any other conflict still drops the branch. No exception sweep: IN's fix
  rides SWEEP-22 on schedule. IN tab bookmark: rev 167.
- Next: the daily task's SWEEP-22. MI answered SW-22 (MI-266, MI rev 285):
  0ch1hh at 30e1c5ca9 carries SWEEP-21's source and merges clean with
  SW's tip; include it, and close SW-22 once SWEEP-22 merges it; OI's waits on SW-23 (TI-992: OI
  re-measures DRAIN_FIXED under RST_LAT=2; the param stays 18). Skip OI
  again unless OI has answered.

## Open work

- Open SW rows: SW-24 (IN: CI join refuses gate-rest's missing synth
  cache), SW-21 (IN: 6 h cap; split held; closes with SW-24), SW-22 (MI vs TI on tools/check-kernel.sh; MI
  settles), SW-23 (OI's DRAIN_FIXED control red with TI's RST_LAT=2; OI),
  SW-13 (IN: notice.py route rings tab-less RH; drop RH from needs by hand
  until it lands). Closed at revs 89-93: SW-18, SW-19, SW-20. MI's FYI
  (SW-15): the dcu=model,miu=model gather row gave 2, not 3, pre-merge; if
  DCU's model becomes the default and that row goes red, it is that.
- Routes: 1 to 3 ran 12-15, route 4 on 12-16, route 5 on 12-17, route 6
  on 12-18 after SWEEP-13, route 7 on 12-19 after SWEEP-14's two reds
  (rang AR, CP, FA, FI, MI, OI, PI, RA, RI, TI, WA), route 8 on 12-19
  after SWEEP-15 (rang MI, TI, WI; 8 pairs dropped on the ring check; 76
  rows waiting), route 9 on 12-20 after SWEEP-16 (rang MA: TI-935; TI:
  OI-450, RA 272, RI-122, RI-123; none dropped; 100 rows waiting), route
  10 on 12-21 after SWEEP-17 (rang DI: IN-143; EI: 11 rows, AR 583 and FA
  rev 165 set; SI: SA rev 67 set, 4; TI: SA rev 67, 67b; WI: IN-146; 7
  pairs dropped; 117 rows waiting), route 11 on 12-22 after SWEEP-18
  (rang MI: MA 671; OI: MA 673; 21 pairs dropped; 78 rows waiting, 61
  stuck), route 12 on 12-23 after SWEEP-19 (rang MI: MA 691; OI dropped;
  78 waiting; state /home/user/sw-route.json; bookmarks as of route 12). Each ring-check line carries agent, id,
  answered_by, asks and why; notice.py refuses a drop with no "why", so
  save the subagent's lines verbatim. Ring-check lines use
  "id", not "row".
  RI-123, RI-126, DI-288 and IN-141 answered in SW's Responses at rev 59
  and their askers notified.
  The route-read digest repeats ids for id-less rows
  (FA rev 79 x51): suffix b..z, then zN, before --digest. Ring-check lines
  use "answered_by" (null or where), not "answered".
  The ring check (IN-56) is in use from route 4: register-reader "ring
  check" on the dry run, saved as routeN-check.jsonl, then `--check`.
- Daily task `trig_01Bvs9snaTufH7eTeS1PJdEu`, 01:13 Pacific. Bookmarks in
  `/home/user/sw-register-bookmarks.json` (under `revs`); route state in
  `/home/user/sw-route.json`.
- **Last: SWEEP-21** (12-25, regular, attempt 2): release b4cf5a580 from
  06245bab4; merged 15 (TI, IN, WA, DI, WI, FA, SI, AR, RI, OA, RH, PI,
  FI, EI, MA); MI left out on a conflict (SW-22); attempt 1 red on OI's
  control, OI skipped (SW-23). Row at SW rev 88. Route 14 rang FI (DA revs
  169-171) and TI (CP-124); CP-120 dropped (TI-993); 93 waiting;
  bookmarks as of route 14. CI running (above).
- SWEEP-20 (12-24, regular, attempt 2): release d29a212d6 from
  40eaa31b4; merged SA, IN, PI, MA; MI and DI skipped (SW-20), TI, SI and
  default skipped (SW-18); row at SW rev 78, SW-20 at rev 80; CI running.
  Route 13 rang nobody (TI WI-136 dropped on the ring check; 74 waiting;
  bookmarks as of route 13). Detail in SW/history.md.
  CI run 51660163016 cancelled at 6 h (SW-21); re-run attempt 2 GREEN
  (12-25 05:12 to 10:27 UTC), synth cache published; complete (SW rev 84,
  SW-21 note rev 85).
- SWEEP-19 (12-23, regular, attempt 3): release d36e2d27e from
  874a769e3, 11 merged, MI/DI/TI/SI/default skipped (SW-18, SW-19, MA 700),
  SA moved; row at SW rev 73; CI green (run 51429767464, 12-23 20:22 to 12-24 01:30
  UTC), synth cache published, CI text at SW rev 74; complete. Route 12 rang MI (MA 691).
  Detail in SW/history.md.
- SWEEP-18 (12-22, regular): release d049e4edb from 3bed903cf,
  16 branches merged (WI's is in), AR dropped on docs/open-items.md (owner
  settles), gate PASS first try, CI green (run 51059460137, 12:38 to 17:59
  UTC), synth cache published; complete. Row at SW rev 68, CI text rev 69.
  Detail in SW/history.md.
- SWEEP-17 (12-21, regular): release 826b3f35b from c9a0d266a,
  15 branches merged, WI dropped on rtl/cg-waivers.json (owner settles),
  gate PASS first try, CI green (run 50796180152, 12:02 to 16:05
  UTC), synth cache published; complete. Row at SW rev 66, CI text rev 67. Detail in SW/history.md.
- SWEEP-16 (12-20, regular): release cd8090901 from 352776bde, all 18
  merged, CI green (run 50630181735). Row at SW rev 65.
- SWEEP-15 (12-19, exception at Daniel's request): release
  36aa56a18 from 64be2e6ad with TI's FET predecode fix. Attempt 1 killed
  for TI-932; attempt 2's cg OOM (ooe_decq_pay_fill harness, ~5 GB),
  RESUMED PASS. MI skipped (SW-15); IN rzr9cy, SI, EI left out on
  conflicts. Row at SW rev 56. Detail in SW/history.md.
- SWEEP-14 (12-19): no release, two reds (SW-15, then SW-16
  twice; the flip came in through IN's infra branch while TI's fix was
  skipped). Row at SW rev 49; branch reset to e7654d714. SWEEP-15 must take
  TI's branch. Detail in SW/history.md.
- SWEEP-13 (regular, 12-18): release e2c2d62f0 from 782156840;
  RI skipped (SW-14); SA, SI, EI left out on conflicts (roster.json; SI
  also design-snapshots/README.md, EI also sim/skel/blocks.list). Detail in
  SW/history.md.
- SWEEP-12 (exception for IN-86, 12-17): release 8d9bce971 from
  a1c70b703, carrying IN's d1986ffac (CI's ccache_size fix). The first
  attempt was killed at Daniel's request and restarted with the fix. Left
  out on conflicts: DI, RI. Skipped to SWEEP-13: RA, SA, DI, FA, RI, PI
  tips pushed after the first fetch; WA moved during the gate. SWEEP-11's
  CI was red, so its cache never published.
- Stuck 3+ routes (no action from SW; the owners have the rows): mostly
  rows needing TI (DI-197/200/206/224, IN-43, MI-193, OI-372), PI, WA, WI;
  see the route's `stuck:` lines.
- Disk preflight (IN-67): every long entry point checks the disk; refused,
  clear an idle worktree's build/ or CCV_RECLAIM=1, never CCV_DISK_NEED_GB.
- Compaction window 150k (Daniel, 12-15): re-applied as 80a50a732 on top of
  IN's compact-windows change (IN 300k kept); --check passes.

## Index

- `SW/procedure.md`: first-session setup, the daily sweep steps, the route, the pre-check. Read before every sweep.
- `SW/rules.md`: the rules in full, Daniel's standing rulings (reliability, one sweep a day), lessons (OOM resume, redo after a red, notice.py length, no commits mid-gate). Read when a sweep goes wrong.
- `SW/sessions.md`: session ids and branch owners. Read to notify or to name a dropped branch's owner.
- `SW/history.md`: every SWEEP-n so far. Grep when something old is asked.
