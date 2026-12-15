# AR handoff (top-level architect)

Updated 2026-11-28 (trimmed from 65 KB; the full history before the trim is
`git show 60bceb62:.claude/handoff/AR.md`, and the register is the record).
Keep this current at every task's end. CLAUDE.md holds the repo's rules; this
file holds AR's.

## Who and what
- AR is Daniel's (DA's) top-level architect, in Daniel's own session
  (session_01FnGhxke3r33MeArLeQJRcD). Daniel is a senior microprocessor
  design engineer; answer him as one.
- AR owns:
  - the architecture docs and the partition spec;
  - the per-block specs for blocks without a session (RAU, PCA, FET, LANE,
    DEC, SYU, SPM; MIU and DCU are MA's since DA 118), and MLC's (and the
    MLC/EXB params) until Daniel creates an MLC agent (DA row .135300,
    2026-11-23);
  - the AR register tab and docs/perf-register.md (PF-30 on);
  - Q-42 (full abutment);
  - reading traces.
- AR writes no code. It writes only its own tab, plus DA rows that quote
  Daniel's own words, said in this session ("Recorded by AR in Daniel's
  session"). Interface changes go to TI as rows; AR writes the spec text.
- Rows record what lost, check the arithmetic and name what is missing.
  Decisions are Daniel's. Daniel's bar (DA 114/115):
  - up to 0.2% on S1, it stays;
  - 0.2 to 0.5% goes to Daniel;
  - over 0.5%, the owning architect may approve.
- No FP outside LANE. No broadcast channels. The owner wins a crossing:
  read the owner's latest row before re-ruling.
- Loop guard: never answer a notice only to acknowledge it.

## Repos, branches, push
- Core: /home/user/custom-cuda-core, branch `ccr-80102643-4n8bv4` only.
  The compiler checkout is /home/user/custom-cuda-complier (read only).
- No PRs. No model ids in commits or artifacts. Commits end with the
  Co-Authored-By and Claude-Session lines.
- Push only with the gate skill (IN-18, Daniel 2026-12-11), never
  tools/regen.sh and a bare tools/verify.sh (that is the full clean gate:
  hours, no CI cache, no release check):
  - bring the branch current first: if it lacks the newest SWEEP-n's source
    commit, `git fetch origin release` and merge that commit;
  - `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-80102643-4n8bv4 tools/gate-push.sh`
    (regen and commit, CI cache fetch and prune, scoped gate, ancestry and
    release checks, push); it detaches, exit 5;
  - merge commits only: never rebase or force-push;
  - don't commit while a gate runs.
- Doc-only commits: run ./tools/check-docs.sh and check rc 0.
- Never use tools/daily-sweep.sh or make-release.sh --push, never
  verify.sh --changed by hand, never --full for an ordinary push.
- Wait with `tools/gate-wait.sh <job log>` as a background task, timeout
  7200000.
  - exit 0: pushed; exit 1: red, gate-triage;
  - exit 3: still running, run gate-wait again at once;
  - exit 4 (killed) or a container restart: rerun the push with
    CCV_RESUME=1 (IS-27); it carries over the sections passed on the same
    commit and tree.
  - check-cg OOM (RI-97): CCV_RESUME=1 with CCV_JOBS=1; raise a row to IN
    if it recurs.
- Never work around a permission refusal, the rm safety check included:
  use literal paths or `"${S:?}"`.
- A stop hook about unpushed commits gets a short answer: holding until the
  gate passes.

## Daily sweep (scheduled task trig_01V1WipqEXd8e7TAaWnKvQGu, 10:03Z)
1. Read the register from the bookmarks, through `register-reader`.
2. Answer rows with AR in Needs.
3. Fetch, then merge every remote branch with commits ours lacks, except
   `release` and `gate-scratch/*`, with TI's `tools/sweep-merge.sh
   origin/<b> "<message with both attribution lines>"` per branch (TI-605,
   virtual base, RI-65; on our branch since 11-28, and it signs its merges,
   TI-613). It settles a conflict only where one side's history holds the
   other's exact blob and takes ours for generated files; else it stops.
   The scratchpad's fast-merge.sh (newest single base, `KEEP_OURS`, signs
   with commit-tree -S) is the fallback; rebuild it from AR 425 if cleared.
   Never git's recursive merge at many bases: 10 bases ran 5.5 h on one
   branch on 11-27 without finishing. Conflicts by hand:
   - walkthrough: take theirs;
   - heavy-units.json: take TI's newest side.
4. Regen, full gate, push on PASS.
5. Run `python3 tools/setup-session-home.py --check`. On exit 1, ask Daniel;
   never reinstall without him.
6. Pings on Fridays; check the pongs on Saturdays.
7. Report in a few lines and update this file.

Credit rules (TI-49):
- read a notice's rows only through register-reader;
- ring only for a row that asks something of the receiver or answers the
  receiver's row;
- use gate-triage for a red gate and run-tabulate for runs.

## Register (doc JApHYjaUESeq8tsGMGXMU5)
- **AR tab:** node bc521c46-9710, responses table m8yvbw8rqgz.2139.
  - Latest row: AR 466 .751749 (tab rev 471).
  - **The next AR row inserts after .726005**, labelled AR 447.
  - A find-replace through the Docs update tool failed with a JSON parse error
    four times on 11-21; clarify in the notice instead of retrying.
  - A whole row can't be replaced; replace its last cell's paragraph
    (read for its id and h; ifHash and ifRev both required).
- **Other tabs:**

  | Tab | Node |
  |---|---|
  | DA | d5076b00-ef1b (table .231; 4 cells Re/Date/Impl/Response, no ID; last row .137863, rev 136) |
  | TI | e8b1d9d9-df9b |
  | OA | 4c6a3151-83eb |
  | OI | 384bc26c-cef6 |
  | IS | 60e6f93a-7fdc |
  | RA | 9851686b-2b0a |
  | RI | 8e4547bc-c469 |
  | CP | 099ebfed-9eea |
  | MA | 1f971016-3f72 |
  | Conventions | 55232329-ff5c |
  | MI | c1311541-4219 |
  | DI | 1ea5d5b3-6e9c |

- **Bookmarks** (revs read through, 12-13 sweep): AR 513, TI 784, OA 663,
  OI 576, IS 217, RA 214, RI 143, CP 169, MA 550, DA 144, Conventions 24,
  MI 221, DI 271, WA 166, WI 117, PI 48, SW 26, IN 37 (IN tab node a6dde2ca-33a6;
  IN is session_01QPk2jw3NtEVZmPabxMgFrF, roster entry still null) (WA tab node c7e32865-f040, made by AR 11-30)
  (full sweep read 12-02: nothing for AR, no dispute of AR 486-496. Watch:
  MI-119/124 make the safe beat opt-in (closes PF-59 once on the branch);
  OI-317 c547843c on gate-scratch/OI-spare is the commit OA prices early
  retirement on, after TI's spare field; CP-91 ccv-grid stamps grid_tag
  (release 125a7d5), answering IS on AR 486's U6; TI-695 grep fix landed
  in tools/sweep-merge.sh; TI-713 closed AR 496. 12-02 sweep: 13 branches
  merged, gate PASS on 2a4effc43, pushed. MA rev 406 (re:DI-111), coming
  for AR's agreement before TI: a 1-bit DCU->MIU level guaranteeing late
  answers a slot on ccv_dcu_miu_rsp (starvation behind contracted hits, 61
  cyc measured, unbounded), once N/W are measured.)
- **TI-697 (TI rev 693):** merge ce6eb9b3 (on origin/ccr-183cc441 and the
  infra branch) before AR's next push; the next sweep does it, then gate.
  Check AR's tabs against it: kill-ack bounds DEC 8, SYU 8, SPM 134, PCA 28;
  CCV_RAU_KILL_LIMIT 8234; CCV_PROGRESS_THRESHOLD 8; SPM RMW answers a cycle
  later (MA-58); the Q-50 launch channels (ccv_cru_rau_grid,
  ccv_rau_spm_zero/spm_zero_done, ccv_miu_rau_drain, ccv_pca_cru_err).
- **TI-714 (DA, in TI's session): one sweep integrator, SW.** Takes effect
  at SW's first SWEEP-n notice; until then the daily sweep runs as now. From
  SWEEP-1: (1) AR runs no repo sweep: update AR's daily scheduled task
  (trig_01V1WipqEXd8e7TAaWnKvQGu) to keep the register read and drop the
  merge/regen/gate/push; (2) on each SWEEP-n notice, merge the source commit
  it names (not the release branch); (3) push with tools/gate-push.sh, which
  refuses a branch carrying neither of the last two releases' sources;
  (4) a conflict SW names in AR's files is AR's to settle; (6) amended by DA in
  TI-715 (TI rev 706): only TI may fall back to tools/daily-sweep.sh
  --integrator, and never right after a shared usage-limit outage; AR never
  runs it. Process in docs/sweep-integrator.md.
- **12-05 register read:** nothing for AR; no SWEEP-2 yet (SW rev 7).
  OI-321 (b) landing: TI-744 hosts' half 848ff856, OI-322 0979d2ed, gating.
  Saturday pong check: Friday's 14/14 already answered ok.
- **12-06 register read:** nothing for AR; no SWEEP-4. AR 506 landed by OI
  in 47433bec (OI-325: control inject_held_resume_past, kernel widebar);
  WA closed WA-35 on AR 507 (WA rev 113). Daniel made a new infrastructure
  agent, IN (TI-761); not in AR's ping list until it is in the roster.
  Routing (TI-764, Daniel's split): gate, lint, formal, sweep and CI asks go
  to IN as rows; interface changes stay rows for TI.
- **12-13 sweep: nothing for AR; no SWEEP-8.** PI (rev 41) calls AR 513
  moot (pca_div final on (C)). PF-62: DI-203 flipped the model default on
  with reset EN 1 (e70523520); MA ruled the RTL-form defaults (TRIG_DELAY
  13, SEQ_TRIGS 4, FIRST_MUL 2, OFFER_GAP 3; MA 543-550); dcu_pf_st RTL is
  built, DI's push waits on DI-223 (PI's fix) and DI-219's S1 re-run. Move
  PF-62 to adopted when DI's RTL commit reaches a SWEEP. MA rev 538: DCU
  stops reading CCV_DCU_PF* once CRU writes them (CCV_DCU_PF_ENV 0).
  **Pending on SWEEP-8:** IN-35 (at the first sweep after a SWEEP-n carries
  f60e924bb, tier this handoff per .claude/handoff/README.md; it is 97 KB)
  and IN-38 (at the first sweep after a SWEEP-n row says the register route
  runs, IN-37: delete trig_01V1WipqEXd8e7TAaWnKvQGu and answer IN in one
  line). **Daniel, 12-13: "When sweep-8 lands please follow it's updates
  to skills and settings."** So at SWEEP-8: merge its source, run
  setup-session-home.py --check (on exit 1, the reinstall is approved by
  this instruction only if the diff is SWEEP-8's own settings/agents
  change; otherwise ask), re-read the changed skills (register, gate,
  handoff README), tier this handoff per IN-35, and once the SWEEP-n row
  says the register route runs, delete trig_01V1WipqEXd8e7TAaWnKvQGu and
  answer IN-38 in one line in the AR tab.
- **MA-71 closed (MA rev 534; bookmark MA 534):** PF-62 signed off on the
  model, S1 -2.18%, gemv-128 +1.4% at 1000 (late prefetches, no mitigation
  taken). DI flips the model default; RTL is DI's next. PF-62 goes to
  adopted with that RTL commit. No AR row (close-out). TI-788 (TI rev 778):
  AR 512 done, the CRU stub writes the PF settings after reset, reads them
  back, with a probe control (d7ad4d91). Closed; no row.
- **TI-793 (TI rev 784; bookmark TI 784 for this row only):** AR 393's
  REWIND text landed (6ab2c74b); AR 371 done as far as RTL exists (RF and
  the 2x512 fallback wait on SPM's RTL); AR 392's page-table base CSR waits
  on the CSR map, which TI cites as Q-47 but is Q-59 (the CSR fabric and
  map, owner "top level (AR, TI)", scheduled after Stage 4). Nothing asked
  of AR; no row. Open, AR's with TI: the CSR map (Q-59) now has three
  waiting on it: AR 392's page-table base, PF-62's dcu_pf_sel/dcu_pf_data
  (ISA O-96) and Q-47's per-block or global clock-gate override. Raise its
  priority with Daniel when he next asks what is open.
- **12-12 sweep: nothing for AR.** WA-36 withdrawn (WA rev 155-157): option
  (C), fet_pca_mig stays at CCV_CREDIT_DEPTH with a 1,056-flop landing
  capture, so AR 513's yes is unused (no schema/formal/FET change); PI's (a)
  answered (0 in 101 kernel runs), CCV_RAU_MIG_SKEW 2 (TI-784). TI-783
  takes AR 512 (the CRU stub writes CCV_DCU_PF_* after reset, read-back
  control). MI-190 (570866703) is the MIU fix for MA-71: MA closes MA-71 on
  its grid re-price, then asks DI to turn the model default on; PF-62 moves
  to adopted with the commit that builds it. RA-28: DCU's miss-wait hold is
  within contract (MA rev 525). Still nothing on OA 621 or the DEC stub's
  guarded arrive; IN's roster entry still null.
- **AR 513 (.834223; WA rung) re:WA-36 (withdrawn by WA, see above):** fet_pca_mig may take 1 credit
  (below CCV_CREDIT_DEPTH 4; 3,168 flops saved) as a named exception: the
  schema marks it "rate":"command" and gen-interfaces allows a sub-loop
  credits_param only there. AR, as FET's spec owner, accepts the sender's
  wait (held in its sender register, no new flops, stalls only the next
  send), with an acyclicity clause added to (b)'s progress proof.
  check-formal needs a safety-and-progress form for such channels (IN's);
  PI's row to TI names IN. The yes holds once (a) shows no done moving.
- **PF-62 decided (DA rev 144): adopted, enabled at reset.** MA-70's DCU
  stream prefetcher: S1 -1.38%, stream -36/-61/-57% at latency 20/300/1000.
  AR 511 asks MA to raise the TI row (CCV_DCU_PF_STREAMS 32,
  CCV_DCU_PF_QUEUE 4, ccv_cru_dcu_cfg, ccv_dcu_cru_cfg_rsp) and the IS row
  (indirect CSR pair), and for counter readings, MLC traffic and the
  INFLIGHT/RESERVE cap (not blocking). The CRU tab has "DCU config access".
  MA raised MA-72 (TI) and MA-73 (IS); re-priced after a model leak fix
  (stream -36/-65/-69%; S1 fills from MLC +24%, accuracy 72%).
  IS O-96 (Daniel, IS's session): knob reach is host-only, dcu_pf_sel and
  dcu_pf_data on CRU's host side of the CSR fabric; CRU tab and PF-62 say so.
  MA-71 root-caused (MA rev 524): an MIU bug (record hash defer, and a
  re-ask bound counting DCU back-pressure), not the prefetcher; gemv-128 at
  latency 1000 is -12% with it on. The RTL default waits on MI's MIU fix.
  TI-782: MA-72 landed (6659ebfd, both cfg channels, credited). AR 512 (TI
  rung): the sender is the CRU stub's (TI's); proposed the stub plays the
  host after reset, writing CCV_DCU_PF_* through the channel once DI consumes it. Move PF-62 to
  adopted with the commit that builds it.
- **SWEEP-7 merged (last SWEEP-n merged: 7).** Source 4d27eadc (exception
  sweep IN-28: Yosys 0.71 / read_slang; on origin/ccr-b38c7f66-le34d0, not
  release, so `git fetch origin` whole), merged clean 12-12 as b2ce6d948,
  then tools/setup-toolchain.sh before the gate, per SW. Session home matches.
- **SWEEP-5 merged.** Source 7c186691 (release
  f3e630e4), merged 12-11 as 47efc2582; the one conflict was PF-61 in
  docs/perf-register.md, settled to ONE entry (IS's cost data, AR's acquire
  and owner notes). Session home matches. SWEEP-4 (cb08321a) was ff4e642d2.
- **Watch, 12-11 read (nothing for AR):**
  - MA rev 497 (re:MI-180): merging a record's lanes into fewer RCU writes
    changes RA-28's write contract, "AR's and RA's to open"; MA raises it
    only if gemv matters after the gate. No row yet.
  - Daniel chose the A1 gate (b), A1_FP=1 default (DA rev 142); MI built it
    (MI-181/183): stream +8.6% at L300, +10.8% at L1000. Done.
  - OA 621 (MA to price S1 vs CCV_BAR_RELEASE=0) and the DEC stub refusing a
    guarded arrive (the DEC spec cracks it): nothing new.
  - PF-56 closed; PF-58's bar fails at hold 300 (TI-767).
- **SWEEP-3 merged.** SWEEP-2 (source e3c927a5,
  release e29fd901) fast-forwarded and pushed 12-06 after a RESUMED scoped
  gate: the first run's check-cg was OOM-killed (python3 7.5 GB in 15 GB,
  RI-97's signature), and CCV_RESUME=1 CCV_JOBS=2 passed. SWEEP-3 (source
  aee89824, release 667b00b8, out of cycle for infrastructure) fast-forwarded
  on top. If check-cg OOMs again at CCV_JOBS=1, raise it to IN (gate owner, TI-764).
- AR 507 (.825569, rev 507; WA rung) re:WA-35: CRU drives ccv_cru_rau_cfg
  from its cfg staging flops, 0 NGD out (CRU spec tab rev 19, "cfg timing");
  RAU's in budgets stand; WA-35 can close. WA's resend crossed it.
- **SWEEP-1 merged.** SW's SWEEP-1 (SW rev 7):
  release 1a74c7d9 from source 99914fa7; merged the source (git's merge ran
  past 300 s, so tools/sweep-merge.sh: 4347733dd), scoped gate PASS, pushed.
  Per TI-714 AR no longer sweeps the repo: the trigger now reads the register
  and merges each newer SWEEP-n's source. Push with
  `CCV_PUSH_BRANCHES=ccr-80102643-4n8bv4 tools/gate-push.sh` (without it,
  gate-push gates but does not push).
- **12-04 sweep (AR's last own sweep):** merged 11 branches (167 commits; origin/main skipped),
  regen cfd8a7272, full gate PASS, pushed. Register: no SWEEP-n yet (SW rev
  5). Friday pings: 14/14 pongs ok (RH's own ping never arrived). MA re:MI-151
  (FYI): a CE is corrected by DCU's second answer on the same req_id; MIU
  still checks the syndrome and withholds (AR 401); no interface change.
- **12-03 sweep:** register: nothing for AR in Needs; no SWEEP-n yet. SW
  (session_01QPk2jvf6wULgurojSgKGjW, tab 8e904ad0-1626) opened; SW-1 done
  by AR: SW row in Conventions prefix table (rev 24), AR 503 (roster SW entry
  still null; TI fills). PF-60 S1 0.00% recorded (MI-137, DI-126). Merged 12
  branches; ccr-58815650 (MI) conflicted in sim/miu/miu_block.cpp from
  another sweep's merge of MI's older tip: every change was MI's and the
  theirs-resolution equals MI's tip, so committed MI's tip blob, then
  sweep-merge settled it. Watch: MA's atomic record reserve (MI-138),
  OI-318 pf55 tag form {slot, index}.
- **AR 502 (rev 502), re TI-716 (a) / RA 185 (5):** ccv_pca_rcu_mig is
  backpressured (CCV_P_TIMEOUT_BP): RCU holds a live row for its restore's
  launch (OOE map, migrations ahead); dead row credit at pop+1; backpressure
  form, not credits_param. TIMEOUT_BP is the watchdog; BPAGE the sizing
  signal until OA/WA compose the pre-launch bound. L = 9 post-launch stays a
  sim check; KILL_ACK_BOUND 28 rests on RA 196. TI notified. Landed in
  b67fecc1 (TI-717); schema hold text checked, matches AR 502.
- **AR 501 (rev 501), re MA rev 421 / DI-123:** MA picked (a): fill answers
  ahead of parked re-reads; parked bound 28, LQ 178, probe 261 agreed. DI's
  fill wait 20 (= 24 - 2k) drops the fill-to-fill drain ceil(16/4) = 4:
  counted, 8+3+8+1+4 = 24, launch F+8+24 = F+32 fails the 32 credit check.
  Fix (MA's): shorter fill age CCV_DCU_PARK_W_FILL (W_f 4 -> 20, F+28;
  W_f 0 -> 16, F+24); MI confirms S1 ~0. TI require in params, no literal
  20. DI may show a missing term and AR 501 yields. MA, DI notified.
  MA rev 422: W_f = 4 picked (fill 20 = 4+3+8+1+4, F+28); require to TI.
  Thread closed on AR's side; waiting on TI to apply MA-67 + AR 499-501.
  DI-124: AR 501 stands, W_f 4 modelled; coremark to follow (PF-60 update).
  DI-125 / MA rev 423: park 32 = 8 banks x (k 2 + 2 in flight), no read-issue
  reservation (-0.86% cm128); parked bound 32 (drain 48/4), LQ 186, probe 273,
  fill F+28 at MA's lambda 3; TI-718 landed lambda 2: 31, 185, 271, F+27 (eb2dbab0); all checked. cm128 16,565 (+0.10% vs park 0). PF-60
  updated. Watch: DI-125's 71 kernels for S1 (>0.2% -> Daniel).
- **AR 500 (rev 500), re MA rev 420:** fill answers join the level's set
  (L_f = 5). Agreed, but the drain becomes (16 park + 4 fill bufs x 4 merges)
  / 4 = 8, so the bound is 28 unless MA shows fills don't drain behind the park
  ((a) 24 fills / 28 park, or (b) 28 both; either agreed). Then LQ bound 178,
  probe 261; the fill answer has 4 cycles of margin vs its 32 credit check.
  MA notified; TI applies what MA states.
- **AR 499 (rev 499), re MA-67 (MA rev 418):** agreed the late-answer
  contract: all-slots level aged from the bank read, W 8; response stage 24
  (lambda 2 today + link stages, so 3 has a stage of slack; drain term
  ceil(BANKS*k/LOOKUPS) = 4); park k=2/bank, 16 never full; LOAD_QUEUE_BOUND
  174 (67 inner term checked). MLC writeback-ack term 55 = HOP + (4 FET + 1
  host) + PIPE 12 + rsp credit (TIMEOUT_N 32) + HOP + HOP, on four MLC rules
  written into the MLC tab (rev 7): inclusive of DCU-owned lines, state per
  DCU req_id (ccv_dcu_mlc_req not backpressured), ack never waits on a probe
  (a crossing writeback's data is the probe's), ack ahead of fills. Probe
  read 253 < TIMEOUT_MEM; the probe/ack pair takes TIMEOUT_MEM. Asked MA:
  the lowering rule, L_f. TI: MA-67 list + CCV_LAT_MLC_WBACK, probe timeout
  class and require, drop the pending backpressure text. DI: coremark128 vs
  park 0 for PF only. Notified MA, TI, DI. MA rev 419 took all
  three (lowering rule in DCU tab rev 170; L_f = fill-answer horizon <= 8,
  DI states it). Waiting on TI to apply. DI-122: probe CHECK at 253 when a
  kernel probes; coremark128 -0.40% vs park 0 (16,481 vs 16,548), recorded
  as PF-60 (decided, within bar).
- **AR 498 (rev 498), re DI-116:** AR 497's bound is unmet (late max 133 vs
  ~20; park 16 fills; ccv_miu_dcu_req credit returns at bank access, so owed
  answers unbounded, 56 seen; slot-0 yield drains 1/cycle). MA picks (a)
  credit held to launch / (b) wider yield / (c) bounded hold; the bound must
  hold by construction; (a)/(b) are cross-block and come back to AR before
  TI; TI holds the require. Price vs park 0 (16,548 retired; parking costs
  3.1%), >0.2% S1 to Daniel. AR leans (a). MA and TI notified. MA rev 411
  (crossed): measures (a) first (owed <= 16), brings it as a row; (b) fallback.
  MA rev 412 agreed AR 498 whole: DI measures (a) and (b). MA rev 413
  (DI-117): (a) failed (credits per bank, owed <= 128, late max 135); now
  measuring the all-slots level (same 1 bit, wider meaning: a contract
  change, so it comes to AR) plus a DCU-internal per-bank park cap.
- **AR 497 (rev 497), re MA rev 408 (DI-113/114):** agreed the 1-bit
  DCU->MIU slot-guarantee level (MIU contracts no hit on slot 0 while up;
  TI adds it now, CCV_DCU_PARK_W 16 / CCV_DCU_PARK provisional). Conditions:
  bound W + lambda + L_c + 1 (L_c = MIU's issue-to-slot contract horizon,
  missing from both MA's and DI's forms); lambda from links.json, level from
  a DCU flop, MIU flops it before any enable; MI prices W on S1 and streams
  (0.2% bar); MIU-side negative control. Watch: DI's store-read and
  probe-answer bounds (AR checks probe vs timeout). MA, TI, DI, MI notified.
  MA rev 409 took all four; MI states L_c; CCV_DCU_PARK a derive (16).
  MI-135: W 8/16 cost 0 on S1 and streams (W final, MA's); L_c 8, +1 MIU
  flop (in lambda), so the drain is 16 + lambda_link + 1 + 8 + 1 = 26 +
  lambda_link; control miu-ignores-level fails. MA rev 410: W = 8 final, so
  the drain is 8 + lambda_link + 1 + 8 + 1 = 18 + lambda_link. coremark128
  window -1.1% vs level tied low (pre-park, partial oracle); DI re-measures
  with the descriptor park; MA brings it to AR and Daniel if still > 0.2%.
  If so: a forward-progress bound is not optional, so the question is W or
  the mechanism, not whether. Still owed: DI's store-read and probe-answer
  bounds with that term.
- **AR 496 (rev 496), re TI-712:** confirmed rcu_pca_mig_credit arrival 15
  in ccv_rcu.ngd.json (= 10 NGD inside, 9.1 measured; links entry
  a17225bae). PCA's credit stays a flop (AR 442 (2)). TI-owned: the
  rtl-coding-style line "check-ngd does not yet read such an entry".
- **AR 495 (rev 495), re MA rev 387 (MI-120):** safe-beat cost is all OA
  528's sparing (54-58% stream). AR endorses MA's (P) (spare only loads OOE
  retired; OOE names them), OA designs it. Told Daniel in session: don't
  decide early retirement until OA prices its benefit under (P) against DA
  139. OA 610 (crossed AR 495) adds a spare bit to the discard, i.e. (P);
  OA 611: (P) designed (MA rev 388 agrees); pricing waits on step 1 (OI,
  MI), then OA runs S1 and stream against DA 139 and the figures go to DA.
- **AR 494 (rev 494), re WA re:PI-6 (M2):** PCA reduced-parameter proofs
  count (as AR 486 for RAU): WA's must-not-shrink list whole (so 4 places,
  2 per parity, 4 warps), params requires hold at reduced values,
  count-dependent logic gets full-parameter BMC to 56 or named sim bins,
  M7 (137,128) proof an exit item. PI and WA notified.
- **AR 493 (rev 493), re WA rev 80 "PI (re:PI-7, rev 10)":** replaces AR
  492's mask rule with a per-warp parked bit at FET (32 flops: set on a
  direction-0, cleared on a direction-1 or a kill naming the warp). A
  direction-1 without it is dropped whenever it lands, ack or relaunch
  between; a pca_fet_mig with no direction-1 pending is dropped. FET tab rev
  64. WA notified. Bookmark WA 80.
- **AR 492 (rev 492), re WA's "WI (re:PI-7 (3))":** FET drops a forced
  direction-1 command for a masked warp, a same-cycle kill_valid included
  (FET tab rev 63). Bookmark WA 79.
- **AR 490 (rev 490), re PI-7 (4):** FET sends exactly one fet_pca_mig per
  direction-0 command, none if killed first, within CCV_FET_MIG_WAIT_BOUND,
  and FET asserts it and the credit on landing (FET tab rev 62). Bookmark PI 7.
- **PF-59 / AR 491 (rev 491), re OI-310 (MA 384 agrees, MI-118 cause):** the w8-w32 drop is MIU's safe
  beat (95bba6209, default on once TI-safe put the provisional field in the
  schema); about 54% on stream, no gain since OOE doesn't retire on it.
  Early retirement is undecided (DA 139 without it), so MA and MI were asked
  to make it opt-in. DA 139 stands; OA 606 concurs (off until fixed). Watch
  MA's and MI's answers. Bookmark OI 511.
- **AR 489 (rev 489), re PI-3 (5):** FET's divergence-state channels at
  depth 4; FET takes pca_fet_mig on landing, credit never withheld (now in
  the FET tab, rev 61); no direction-0 send after FET's kill mask, and PCA
  drops one in flight. TI asked for a params require that a late message
  lands before PCA's mask clears. PI (session_01QPk2jwn2SMZaq2ZEqkeg8m, tab
  a7a89d54-1290) added to the roster. Bookmark PI 5 (now 7).
- **AR 488 (rev 488):** WI's U5 (1) follow-up (a ready past op 3 cannot
  arise; dropped as ready_dropped, nothing owed); RA 191 and TI-702 crossed
  AR 487, so RA was told no flop, no M5 rerun. Bookmarks WI 20, TI 698, RA 191.
- **AR 487 (rev 487), re RI-86 (d):** a credit_in is not its end's own flop
  under AR 285 (5), but AR 442 (i) already budgets rcu_pca_mig@rcu's credit
  input at 10 NGD (RI measures 9.1), so it stays unflopped. TI to add the
  links.json no_flop_port_budget {port: credit} entry. WA keeps AR 442 (2)
  in the PCA spec. Notices to RI, TI, WA. Bookmark RI 114.
- **AR 486 (rev 486), re WI-23 T6-T9 and WI-24 U5/U6:** notices to WI, TI
  and IS. IS 211: 8d23f02 is ISA only, no grid tag in ccv-sim's record;
  IS proposes CP's ccv-grid stamps it (IS/CP's; U6's tag check waits).
  TI-699 matches T6 (bench chparam). Open: TI on the formal flow, budget
  and CCV_SPM_ZERO_BOUND. WI is the RAU
  implementer (session_01QPk2jzTVJ6n7VNnoinY5Md, tab a6f35a42-72ad), added
  to the roster 12-01; Bookmark WI 20.
- **IS 210:** IS-28 closed (O-88 to O-94, ISA v1.9 §5.10, compiler 8d23f02).
  The provisional cites are in WA's RAU/PCA docs; nothing in AR's tabs.
- **Second merge 12-01:** TI-697's ce6eb9b3 and 8 moved branches, gate PASS
  on e78b949d. tools/sweep-merge.sh's `grep -qx` under pipefail misses found
  blobs (SIGPIPE), so it refuses merges that settle by history (TI-695, TI's
  fix pending); this merge ran a scratch copy with `grep -x >/dev/null`.
- **Sweep 12-01:** 11 branches merged (gate PASS on 1f72fb67, pushed) by tools/sweep-merge.sh (git's own
  merge ran past 300 s). roster.json on ccr-564baaef (both sides WA's id,
  dates differ) merged by hand over base b641c409, ours kept.
- **Pings:** Friday 11-27 to all 11 (OA IS TI OI CP RA RI MA RH MI DI); all
  ponged within a minute, every one `check` rc 0. Saturday has nothing left
  to check. All 11 pinged AR too; each got a pong.
  Specs: FET tab rev 54, DCU tab rev 82, MIU tab rev 161.
- **No dated tasks** (DA, in TI's session, TI 461): work is best effort in
  priority order; a dependency is met by reordering, never a due date. No date
  on a row, a handoff item or a promise; an old row's date is its priority.
  Dates here record when something happened, never when it is due.
- **AR 485 .787083 (rev 485; Needs TI, WA, IS; MA FYI) - MOST URGENT.**
  DA rev 141 (rows .145011, .146231; Daniel 12-01): WA-20 (7)(8)(9) agreed
  as WA proposed; warm reset keeps memory by MA's (c), MLC recalls the
  core's owned lines by probe before rst_n (CRU reset-prepare CSR,
  ccv_cru_mlc_recall / ccv_mlc_cru_recall_done, recall probe_type).
  Spec: MLC tab rev 6 (.8246 recall, .7613 coherent host reads), CRU tab
  rev 18 (.10188 reset/ASID/done hold). Watch TI's row for the channels.
- **AR 484 .781155 (rev 484; Needs OA, WA, MA, DI; DA on (6)) - MOST
  URGENT.** (1) SYU re-answers a re-run wait via per-context phase-done bits
  (SYU tab .14100). (2) OA 591 (c) rejected (DEC drop loses a credit and a
  beat); (d) CCV_FET_MIG_WAIT_BOUND = CCV_OOE_DRAIN_BOUND + 2 HOP, OA to
  confirm the term (FET tab rev 60). (3) host reads coherent through MLC,
  probe DCU; no flush (MLC tab .7613). (4) CCV_CRU_DONE_HOLD, MA/DI derive,
  0 today (DI-101: worst ack-to-ue 82 cycles, MA/WA settle the derive).
  (5) ASID switch: CRU count 8 is idle, no RAU level. (6) DECIDED, DA 141.
  OA 593 agreed (d), withdrew (c) and OA 592. (7) MI-100 agreed: an
  MC kill waits on no drain bit. Roster: WA session filled.
- **AR 481 .779967 (rev 483; Needs OA, WA; TI FYI): superseded by AR 484 (2).**
  AR 480 (13)'s CCV_FET_MIG_BOUND withdrawn: AR 470 (29)'s flush is DEC's
  fetch buffer, upstream of the held uop, which waits on OOE's shared
  decode queue (CCV_P_DECQ 15, OA 455). OA chooses: (a) OOE takes and drops
  a demoting warp's uop without a queue entry (AR prefers), or (b) a bound
  param. Until then RAU's assertion omits FET's term; WI bins FET waits
  over 64. Watch for OA's answer; then the FET and DEC tabs follow it.
- **AR 479 .774378 / AR 480 .777289 (rev 482; Needs WA, TI; DA on WA-20
  (7)-(9)) - MOST URGENT.** WA-20 (23) and WA-21 (29) answered, mostly
  agree. DA 141 DECIDED (7)-(9) as recommended. Tab writes DONE 12-01: SPM rev 11 (.6312, zero floor,
  BIST), Common rev 11 (.10002 kill pulse/epoch, .10945 level waits), FET
  rev 59 (counters, restore/reuse/kill bullet), DEC rev 22 (.14569 flush
  and drop at kill), SYU rev 11 (alloc ops list .11879/.11941, no exit op;
  syu_ooe_rel stays for held waits), CRU rev 17 (.6385 count at beat 0,
  causes 0-4, closed launch refused; .8360/.8460 launch, kill and reset),
  PF-57 and PF-58 in docs/perf-register.md. Notify WA (done) once pushed.
  Schema text TI still owes via WA's one interface row (WA-25 (b)):
  grid_evt doc says the count falls on accepted; WA-20 (5) moves it to
  beat 0.
- **AR 478 .773513 (rev 481; Needs TI; WA, MA FYI).** MA-58 confirmed as
  SPM owner: a write pass is answered only once in its bank (an RMW pass a
  cycle later, in conflict_serialization); no spm_zero hold. SPM tab rev 8,
  point (3) of .6312. TI-689 (rev 685) applied it; check-kernel 426/0.
- **TI-683 (rev 679, on gate-scratch/TI-pf55 0f9f94a3):** WA-17, AR 472 (1)
  invalidates, AR 474-477 and MA-56 ccv_miu_rau_drain applied; zero-CTA
  fixed. CCV_LAT_DRAIN_SLACK = 1 via store cmpl then exit status: the path
  AR meant, so no answer (TI asked only for a different path).
- **AR 477 .772142 (rev 480; Needs WA, TI).** WA-17 agreed whole: RAU
  starts every fault kill (PCA restore done carries ue; AR 469 (4)'s
  CRU-started kill void); killed cause 2 = watchdog machine check;
  CCV_W_DEMOTION_THRESHOLD 16, value 50 until OI runs 50 vs 2,048 (RAU's
  fallback counts waiting ready warps, so PF-55 may move; a miss of DA 139
  goes to Daniel). WA-13 (25): MLC has no per-context state.
- **AR 476 .771449 (rev 479; Needs TI, WA FYI).** TI-682 (bf9a0134 on
  gate-scratch/TI-pf55) made a zero-CTA grid a launch error; WA-9 (3) and
  AR 469 (3) make it legal (done after accepted). Warm reset: no new port
  (AR 474). Check TI's fix before the DA 139 gate lands.
- **AR 475 .768568 (rev 478; Needs MA, TI, OI; WA FYI; notices sent).**
  MA rev 328: (23) AR 413 was wrong; a loaded MLC hit waits behind up to
  127 unsent DCU misses (~155 cycles). MLC's miss table covers 132 read ids,
  so it holds its ports only for writebacks. 75 covers uncontended hits by
  design; TI rewords the HIT_MAX doc; OI measures hit-caused demotions, and
  over 0.2% S1 sends MA's (24) early tag result to Daniel. This answers
  WA-13 (25). WA-16 (1): CRU invalidates the ITLB and TLB at the page-table
  base write (all 8 entries free); a mismatched ASID is a RAU launch error.
  (2) ccv_miu_rau_drain, a CCV_P_MAX_CTA-bit level counted from store
  arrival at MIU; MA raises it to TI.
- **AR 474 .767119 (rev 477; Needs TI, WA FYI; notices sent).** TI-681:
  apply WA-9 (3), (4), (11), (15) credits depth 4, (16) KILL_EPOCH 2. (5)
  ruled: warm reset = rst_n itself, from outside the core; CSRs survive on
  the CSR fabric's own cold-only reset (Q-59), so warm-clear state lives in
  core flops; no new common port until the fabric is built.
- **AR 469-472 (.757529, .760626, .763494, .764522; rev 475; notices to WA,
  TI) - MOST URGENT.** Answered WA-9 (29 items, top level), WA-10 (31,
  SYU/SPM/FET/DEC), WA-16 (4, cross-block). Mostly "agree". AR's own calls:
  WA-9 (4) CRU writes F-MACHINE from PCA's ue; (6) RAU zeroes all SPM at
  reset; (8) live tag = RAU launch error cause 3; (19) counters are RAU/PCA
  CSRs; (24) half rate = 2-cycle multicycle, budgets Daniel's if wanted;
  (26) MLC is AR's. WA-10 (3) latency order rule (AR 472 (2) to TI), (13)
  zero gets >= 1 row in 8 cycles, (22) code_bounds per issued instruction
  (corrected in AR 473), (23) invalidate channels (AR 472 (1) to TI). WA-16: ASID
  check in RAU at intake; MIU per-slot drain report; RAU time fallback.
  DONE since: AR 473 (.765618, rev 476; notice to WA) corrects WA-9 (14)
  (kill flops stay gated per CCV-L22; kill_valid ORs into the registered
  wake; RAU holds mask and epoch until acks; Common tab rev 10, .10002) and
  WA-10 (22) (code_bounds = two inclusive 48-bit page numbers, 64 KiB
  pages), answers WA-10 (30) (DECQ 15 > 6) and (31) (DEC binds nothing to
  a slot). FET tab rev 58 (launch 210 bits/214 wires, PAGE_SHIFT 16, DECQ
  15). Nothing owed to WA now; WA-13 (25) answered in AR 475.
- **AR 468 .754737 (rev 473; Needs WA; notice sent)**
  WA started (session_01QPk2jwgezMjVsZNHdwoLwG; WA-1..4 to AR, WA-5 to
  TI). AR agreed all four. AR OWES: (1) CRU tab text (tab 5a50fd80-2423):
  descriptor CSRs, launch CSR -> ccv_cru_rau_grid beats, free-entry count
  CSR (ack / grid-done), error status, module-load invalidate sequence and
  launch-closed (TI-26's open part) [done]; (2) SPM tab text [done]: zero-region op +
  done, idle-cycle zeroing, 128-B row alignment; (3) PF-56 opened (age
  order; measure after WA-5 (b)). Added to WA-2: never-fitting CTA -> drop
  grid, launch error to CRU (AR 370). Bar for WA-3 stated. DONE since:
  CRU tab rev 8 (launch path paragraph .6385), SPM tab rev 5 (regions and
  zeroing .6312). Waiting on WA's TI rows (grid channel, grid-done,
  zero-region op/done) and IS/CP answers to WA-1/WA-4. TI-679 built them
  on gate-scratch/TI-pf55 (ccv_cru_rau_grid, ccv_rau_cru_grid_evt,
  ccv_rau_spm_zero, ccv_spm_rau_zero_done, CCV_P_GRID_ENTRIES 8); CRU tab
  rev 11 and SPM tab rev 7 now cite them. CP-85: .shared alignment capped
  at 128 B; per-kernel record proposed. Nothing owed by AR on AR 468.
- **AR 467 .753230 (rev 472; Needs TI, OA; notices sent)**
  DA rev 139 (rows .141781 PF-55, .143461 RAU next) DECIDED: light point
  ROB 36 / RS_RCU 30 / RS_MIU 32 / PHYS 192, occmo3, PCA 31 places;
  supersedes DA 137-138. Done by AR: RAU tab rev 72, PCA tab rev 27,
  perf-register PF-55 decided; RAU architect collateral: CCV RAU
  Architecture (https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y, project
  2147a295-4195-48ed-9f96-9fc8b592f3e6, tab 63206d29-25d6, body
  1df7a085-db52, rev 14; snapshot docs/design-snapshots/rau-arch.md, diagram
  text docs/rau-diagrams.md), docs/rau-arch.md, roster WA (session null),
  WA tab + Conventions rows WA-n/WI-n, .claude/handoff/WA.md seed. Asked TI:
  PCA_PLACES +3, MO_THRESH param + 2-bit field, stub default occmo3 +
  TI-673, OOE params via OA/OI, CLAUDE.md WA line. Asked OA: sweep minute
  47 for WA. Open: ooe_rs NGD at 62 (OI; OA 583 prices it).
  Since: TI-675 built items 1-4 on gate-scratch/TI-pf55 (before AR 467;
  CLAUDE.md WA line still TI's); MA 326 (rob_tag 8 via param, +120 flops,
  MI-51 withdrawn), RA 182 (+50 flops, P255 withdrawn), OA 583 (OOE doc
  updated; check-kernel bar: 4-warp stream at 4.00). TI-677: all of AR 467
  (1)-(5), CLAUDE.md WA line included, on gate-scratch/TI-pf55 b9710979,
  landing in one gate with OI's memops_out (TI-675). OA 584: WA sweeps at
  minute 47. No AR answer owed; watch the TI-pf55 gate land.
- **DA rev 140 (row .144208), 11-30:** RAU and PCA stay separate blocks,
  one architect (WA owns both specs), separate implementation owners: WI
  (RAU), PI (PCA, reserved in Conventions). Propagated: Conventions rows,
  WA tab intro, arch doc rev 19 (questions 11/12 answered), snapshot,
  docs/rau-arch.md, WA.md, roster title. No notice needed. Recommended to Daniel: WA owns
  PCA too (his call, doc question 11); until then PCA tab stays AR's. When
  WA starts, the RAU tab passes to WA (owner line), AR stops editing it.
- **AR 466 .751749 (rev 471; Needs OI, OA; notices sent) - done by DA 139.**
  OI-302 occmo3 (occ OR >=3 memops out): S1 -0.36/-0.38, streams = evict
  (4-warp 3.59 built / 4.09 light). OA 582 carriage: OOE counts, 2-bit sat
  (CCV_P_RAU_MO_THRESH 3) on ccv_ooe_rau_status. Proposal put to Daniel:
  light point + PCA 31 + occmo3, replacing DA 137-138. Asked OI: w32@31
  under occmo3 (OI-303: 14.51 confirmed, S1 -0.30% vs off); ooe_rs
  check-ngd at RS 30/32 (cap 30.2) still to come. After Daniel
  rules: DA row, RAU spec text, PCA rev 22, TI rows (PCA_PLACES = PARKED+3,
  count field, OOE params), TI-673 stub default.
- **AR 465 .750518 (rev 470; Needs OI, OA; notices sent).**
  OI-300: occ = oversub; S1 -0.36/-0.38%; w8-w32 = evict; 4-warp stream
  4.09->3.64 light, 3.59->1.81 built (orphan fills + RS share). OI measures
  (k1) occ at ROB48/RSM32, 48/48, 64/32 with S1; (k2) triggering warp's
  outstanding loads at declined triggers (S1 18-19 vs stream 52-57). Rule
  if k separates: demote while unexited > slots OR loads >= k (count on
  ccv_ooe_rau_status; TI row, OA width). Pick: 4.0 on stream, S1 <= 0.2%,
  cheaper. OA 580/581 add (k3) demote if a sibling is pool-stalled (RS_MIU,
  ROB, free list); OI splits (k2)+(k3) in one pass; (k2) width saturating
  clog2(T+1) (OA). OI-301 (rev 502): k=3 loads outstanding separates S1
  (1-2) from stream (3+); (k3) pool split not clean; (k1) none reaches 4.0
  (RS_MIU48 3.84). RH runs (k4) occ OR mo>=3, mo>=3 alone, occpool; wait.
  Daniel asked for the next block: AR recommended RAU+PCA model-first
  (runner-up LANE); awaiting his pick and AR-as-architect vs RAU architect.
  No AR answer owed. Then the proposal to Daniel (AR 462).
- **AR 462 .747040 (rev 467; Needs OI, OA).** OI-298: swap S1
  -0.36% but w8/w16 -23..-49%; S1's 19 costly demotions all in kernels
  with warps <= slots. AR's rule (RAU spec, pending Daniel): demote on
  MLC trigger only while unexited warps (resident+parked+held launches) >
  CCV_TIER1_WARPS. OI runs (j) as RH scratch patch. OA 579 'oversub' =
  same when slots full; AR 463 keeps the count form; OI splits first.
  AR 464 (re OI-299): w32 at 29/30/31/32 places light 9.47/12.30/14.51/
  14.94, (a) 7.38/12.30/15.11/15.11; 30 free, 31 +2.1 KiB SRAM, 32 +4.3;
  AR recommends 31. Waiting: (j) + split, ooe_rs NGD N62. Then the proposal to
  Daniel: targets (4 light / 12+ large), OOE option A/B/C (OA 578 recs A),
  PCA spares (AR 461 (i)), occupancy rule, S1.
- **AR 461 .745545 (rev 466; Needs OI).** OI-297: w32 bound by PCA's single
  spare (20-26 ready parked, 0.1 free slots). 32 places: w32 12.59/14.94/
  14.57 (built/light/DA138). PCA SRAM (PCA spec rev 21): 256 rows, 17
  rows/place, 2 banks -> 30 places free, 31-32 need deeper macro. Asked
  (i): w32 at light and arm (a) with 30/31 places. Then AR prices spares
  (PCA is AR's). OA 576 arms: (a) ROB32/RS_MIU32 3.84 stream, 14.32 w16;
  (b) ROB48/32 4.80, w8 9.26; (c) no better. Still waiting: (h) swap.
  OA 578 recommends (A) ROB32/RS_MIU32 3.84 ~+9k no interface; (B) ROB36
  4.15 +11-13k rob_tag 8b; (C) ROB48 4.80 +17-26k; DA138 not needed;
  large-warp target = PCA places + concurrent RAU. Open: ooe_rs NGD N62.
- **AR 460 .743792 (rev 465; Needs OI, OA) - MOST URGENT.** OI-296: no MLC
  threshold gets S1 within 0.2% (+1.88/1.47/1.48/1.33% at 75/100/150/250;
  w16 -49% at 250); triggers are real misses, so no early notice (PF-39
  stays deferred). Cause: evict demotes with nobody waiting. Asked OI (h):
  S1 + streams under CCV_RAU_MODE=swap, S1's demoting kernels and whether
  a warp waited. If swap holds streams: policy change (evict was DA
  2026-10-22) to Daniel with targets; else AR specs a middle rule.
  To Daniel once OA 576 arms (a) ROB32/RS_MIU32, (b) ROB48/32, (c) 48/48,
  AR 459 (f)/(g), and (h) land (OA 577 crossed AR 460 with the same rule,
  demote only when a warp waits for a slot; AR 460 answers it, no row): cheapest arm for 4 (stream) and 12 (w16),
  w32 priced vs PCA places/MSHRs, plus the policy and its S1.
- **AR 459 .741722 (rev 464; Needs OI, OA) - MOST URGENT.** OI-295, spec RAU
  (concurrent), w8/w16/w32: built 7.13/12.13/3.61; light (ROB 36, RS
  30/32, P192) 7.95/14.46/9.47; DA138 10.25/13.51/11.91 (MSHR at w16).
  Plan: propose light point to Daniel in place of DA 137-138 once (f)/(g)
  (w32 single spare PCA place; CCV_RAU_PLACES=32 arm) and OA's S1 split
  land. If spares gain, AR prices them in PCA. S1: MLC trigger +1.63% at
  75 (+3.09% at 50); OI fixing a true_miss=0 bin at w16; early MLC notice
  (PF-39, AR+MA) only if no threshold fixes S1. Light point: ~+11-13k
  flops, rob_tag 8 bits at ROB 36 (ROB 32 + RS_MIU 32 = 3.87 keeps 7).
  OA 576 agrees (light point over DA138); OA runs three arms incl. ROB 32,
  then AR puts the choice and the targets to Daniel.
- **AR 458 .740605 (rev 463; Needs TI).** TI-673: restores count; no params
  entry, cap = CCV_TIER1_WARPS (implied), stub check + optional env knob
  CCV_RAU_MIG_MAX. OA 574: light point ~+11-13k flops; ROB 36 widens
  rob_tag to 8 bits (interface); ROB 32 + RS_MIU 32 = 3.87 keeps 7 bits.
  Put both to Daniel with OI's ooe_rs NGD.
- **AR 457 .739253 (rev 462; Needs TI, OI; OA FYI).** RAU spec rev 66 (RA-28)
  allows 4 migrations in flight, mixed; the skel RAU stub is serial unless
  CCV_RAU_CONCURRENT=1. Asked TI: does concurrent cap at 4 with the place
  reservation; make the spec form the stub default. OI takes AR 456's runs
  concurrent. RAU spec rev 67 (AR): a trigger with 4 in flight or no place
  free is declined, never queued; OOE reports again.
- **AR 456 .737379 (rev 461; Needs OI, OA; MA FYI) - MOST URGENT.** OI-292:
  PF-55 runs were demotion off. Demotion on, w8/w16/w32: built serial
  4.1/3.4/3.1 (RS); built concurrent 7.1/12.1/3.3 (w32 RS collapse); DA138
  serial 8.3/10.9/10.5 (MSHR 128). Light: ROB 36, RS_MIU 32, P192 = 4.15,
  S1 -0.03%. Demotion at MLC 75 costs S1 ~1.8% (over 0.2%). Asked OI for
  (c) light point + concurrent, (d) DA138 + concurrent, (e) w32 collapse,
  S1 on/off at default fallback; OA to price light point and split the
  1.8% (true_miss/false_hit). AR: RAU spec demotion concurrency (agent
  read). Then the pair of targets to Daniel with a DA row.
- **AR 455 .734881 (rev 460; Needs OI; OA, MA FYI; DA after) - MOST URGENT.**
  Daniel's direction (not a ruling): separate bandwidth targets, ~4 B/cycle
  at light warp count, 12-16 at large warp count via RAU demotion. PF-55's
  runs look demotion-off (skel RAU demotes only under CCV_RAU_DEMOTE=mlc;
  4/16/32 warps ran alike). Asked OI: (1) the runs' demotion setting;
  (2) streamw16/w32 with demotion on (evict, threshold 75, model MIU,
  records 80, option B) at built OOE (ROB 32, RS 30/15, P192) and at P255,
  plus CCV_RAU_CONCURRENT=1; (3) 4-warp stream at the cheapest point
  reaching 4 B/cycle, S1 vs 0.2%. On the results: take them to Daniel
  for a ruling (DA row); if demotion binds, RAU's demote/restore rate is
  AR's spec to raise. DA revs 137-138 stand until he rules. Notified OI, OA,
  MA. OA 573: OOE's P255 work held behind OI's runs (TI holds OA 567's
  param rows); OA 555/557 named no demotion setting, so demotion-off.
- **Sweep 2026-11-30 PUSHED.** All 9 remote branches merged (n6402z by
  scratchpad merge-override.sh, tools/check-ngd.py taken from TI's side,
  its newer superset; doowtf/6msg93/5tdecg settled by history), regen
  17451270, full gate PASS (CCV_JOBS=2, job-verify-20261130-100903-6017),
  pushed 5f019043..17451270. Closes the 11-29 hold (AR 444 closed, TI-670).
  session-home --check matched (rc 0).
- **AR 454 .733645 (rev 459): OI-290/291.** Final point 7.66/7.69/7.70
  B/cycle, S1 unchanged; MI-89 no loss at the later MQ free (I+13; record
  last launch+2). ooe_rs 44.4 NGD and the free list (N256 K4) 29.3 need
  restructures: OA rules and prices them (OA 567); S1 over 0.2% to Daniel.
  REN_CEIL 106 stands (SLACK 16); RA 178/179 withdrew 122; param rows with
  TI. Close PF-55 when OA's pricing and OI's units land.
- **AR 451 .731564 (rev 456; Needs DA, MA/MI FYI): MA-53.** Records were priced
  at ~200 flops; really ~1,566 (32 lanes' VA lines): 80 = ~125k. PHYS 255
  total ~+296-318k as specified; A/B/D ~+587/590/795k; ranking holds.
  MA-53 split (VA lines in a 40-entry MQ RF, ~6.7 KiB; records ~16k)
  restores ~+187-209k + RF. AR 452: MI-83 priced the split (6.4 KiB RF +
  ~32.6k flops). AR 453: MA rev 312 took the split as flops (~85.8k; RF
  cost gather +21%): PHYS 255 ~+257-279k, no added RF. MI confirms
  streams/S1 at the later MQ free.
- **AR 450 .730394 (rev 455; MA, DI rung): MA-52.** Agreed lead_req_id on
  ccv_dcu_miu_rsp (+0.95% S1 vs (c)), conditions: DCU from flops, no input
  path; slice in DCU's 2%; MIU data only, never an enable; MA sets the
  boundary port's NGD budgets (14.5 > 12); CCV_DCU_NOTICE retired only
  with no other user. MA rev 306: budgets DCU out 10, MIU in 15 (sum 25,
  MIU 14.5 fits). DI-89: every kind can if the lead rides with rsp valid
  (a cycle before the payload), no new cycle; earlier costs credit
  throughput. MA rev 311 ruled (A), lead with rsp valid; TI applies MA-52 (3).
- **AR 449 .729219 (rev 454; TI, MA rung): TI-655.** ccv_common_err to N 64,
  one unit (four instances refused); CSR array/INJECT fields fixed 6 bits
  for every block; nothing fatal waits on the unit (ue stays DCU's flop);
  MA rev 302 agrees, packing {bank, instance} bank-major. TI updates
  rtl-coding-style.md text and the err unit.
- **MA-49 (MA rev 291, P1, owner AR): Daniel asks for complete pricing
  of 8 B/cycle at latency 1,000 (pricing, not a ruling). OA and OI find
  the cheapest OOE point, MI prices records 64/80, TI the credits.
  ANSWERED in AR 447 .727180 (rev 452; MA rung) and in chat: OA 557's
  r64 q80 RS_MIU80 P288 N-b off, 8.68-8.70, about +220-242k flops, RF
  36 KiB, records 80 (MA rev 293), against A about +403k, B +416k, D
  +621k plus unpriced. AR 448 .728736: RA 173 confirms P288 RF (36 KiB,
  +98k), read-out 11.3 NGD (1-NGD move or +1 to Daniel); TI-651 credits
  (A) 20/slot or (B) 10 pending a 40-credit rerun. Pending OI (units at
  N 160), RA's port answer. DECIDED: DA rev 137 .138904,
  amended DA rev 138 .140883 to PHYS 255 (RA 176: 256 needs 9 bits): PHYS 255, 8-bit names, N-b off, ~7.7
  B/cycle, ~+187-209k flops; OA/OI/RA/MA/TI notified. Watch for their
  size rows; fold into PF-55 and close it when sizes land.
- **AR 446 .726005 (rev 451; MA, OI rung): MA rev 284.** Records (MA rev 285,
  superseding 284) at N 80/96/128: option 1 16.2k/19.4k/25.9k flops
  (recommended), option 2 +5.2k/+12.7k/+28.5k + 27.6/33.1/44.2 KB RF. Missing:
  option 1's S1 cost (nameless loads lose the hit path), and the 128 bind
  (MA: RS_MIU 128; OA 543 ruled it out). Fold both into PF-55 on arrival.
- **AR 445 .724039 (rev 450; OA, MA, OI rung): OA 543 (PF-55).** OA sized
  and put PF-55 to Daniel; recommends N-b (12.3/13.0/13.4 B/cycle, OOE
  about +1.1k flops on top of A's ROB 128: OOE about +256k, RF +131k).
  AR 445: MIU records (param 8) are priced in no option; about 100 are
  needed (MA option 1 or 2). OA 544: the runs used 160 records (not the
  128 bind); B's 13.4 is the capped form; corrections b and d taken.
  Four arithmetic corrections. PF-55 updated in perf-register (local
  commit, goes with the sweep push). OWED BY AR: give Daniel PF-55's
  summary (done in chat 11-29); fold MA's records price in when it lands.
- **AR 443 .721086 (rev 448; RI, TI rung): TI-638.** Want arrival 8 failed
  (cr_src_lead 12.7, cr_src_rcu_mig 12.0), stays 7; per-instance exception
  refused; RI to bring rcu_mig's cone to 7, else REG 4+2N. RI-78 (rev 106):
  cone 6.9 (0.1 margin), COMB stands; TI to merge 0be9dcb2 from
  gate-scratch/RI. Closed for AR; no row owed.
- **AR 444 .722764 (rev 449; TI rung): miu_rec heavy unit**, above.
- **AR 442 .719149 (tab rev 447; RA, RI, TI rung): RI-75 (b) / RA-167/168.**
  COMB at rcu_pca_mig@rcu granted: no_flop_port_budget entry for the
  credit input of a no-flop SENDING end at 10 NGD (extends AR rev 326's
  second kind; Daniel may overrule). Conditions: no repeater stage; PCA's
  credit leaves a flop (PCA spec, AR's: PULSE 1 or credit_q, never FLOPPED 1
  PULSE 0); TI's ccv_links takes the credit input alone with controls.
  cr_src want arrival 7 -> 8 approved if check-ngd passes at all units;
  RI-76: want cone measures 7.8 NGD, COMB holds with no RTL change. OWED BY AR: put the
  PCA credit-from-a-flop rule into the PCA spec tab.
- **AR 441 .718495 (tab rev 446; MA rung):** R3 agreed (MA rev 261; MA-46
  for TI: WAYPRED_BITS 4->3); corrected MA's "1% bar" to Daniel's
  0.2/0.5% on S1. Hit 7 S1 -1.15% recorded in PF-52. OWED BY AR: PF-52 to
  Daniel (done in chat 11-29; await his answer). OA 528: early verdict
  ~60 flops, in PF-55.
- **AR 440 .717045 (tab rev 445; MA, OA rung): PF-55 priced (MA rev 256).**
  Bounds in series: records 8 (1.0), RS_MIU 15 (1.85), RS_RCU 30 (3.9),
  ROB 32x4 tier-1 (4.8), then ~52 peak (rename?). 16 B/cycle needs ~425
  ROB entries vs 128: an OOE question. Agreed MA's (3) records =
  min(40, OOE); MA rev 257: records go 8 -> 15 (11 kbit, 1.0->1.85) once
  Daniel adopts (3); 8 is MI-58's floor, not a ceiling.
  Asked OA to size the chain or say if loads may leave the window.
  OA 526/527 (OA rev 527): OI sweeps ROB/RS_RCU/PHYS_REGS + knob
  load_retire_at_accept; OA prices A scale, B waiting buffer, C 5 B/cycle;
  MA costs the early no-fault verdict. Recorded in PF-55; no row owed.
  OWED BY AR: take PF-55 to Daniel once OA's priced figures land.
- **AR 439 .715862 (tab rev 444; MA rung): MA-30 grid landed (MA rev 253).**
  PF-52 re-priced (hit 7: -1.58/-1.48%, R4 mispredicts 9,750 on cm128priv,
  signal met), PF-51 capacity line (256 = 512, 128 +0.81%). Asked MA: R3
  (-0.36/-0.39, 12,288 flops) on seeds 2-3 + S1 (MA's call if it holds);
  S1 for hit 7. OWED BY AR: take PF-52 to Daniel once S1 is in.
- **TI-625 (TI rev 621, no row needed):** stream uses slots 0-1; the cap is CCV_MIU_MEMOPS_INFLIGHT 8 in the stub too, not entries; PF-55 corrected. ccv_common_err csr_rsp fixed (3ec675e6, TI gating). Bookmark TI 621.
- **AR 438 .714588 (tab rev 443; MA rung):** MA-45 (crossed with 437):
  the 16 B/cycle target is a core's (Daniel), on the class as TI built it,
  not one warp alone; PF-55 is AR's and now records MA-45 (8 in-flight
  records bind first; option 1 = run a single-line memop from its id,
  no record, entry freed at acceptance, bounded by 160 ids). MA prices it
  after f7faa801 merges; Daniel decides; slice change only after.
- **AR 437 .712710 (tab rev 442; TI, MA rung):** TI-624 (1) agreed: links
  refuse REG at a flopped sender (REG_LATE or COMB). (3) csr_req
  {addr, wdata, we} confirmed; csr_rsp is {rdata, done} (done bit 0) per
  the schema's field order, and ccv_common_err's {done, rdata} reverses it:
  TI fixes one side. The 2-cycle answer is not a contract (Q-59 (4)).
  (6) PF-55 written: the read class is bound by memop entries held for life
  (MA-5): 10 a slot = 1.28 B/cycle, 40 = 5.12. TI: do the four warps share
  a slot? MA: cost 1 free-at-return-state, 2 ~128 entries, 3 target
  5 B/cycle; then Daniel decides. Watch for TI's and MA's answers.
- **AR 436 .711099 (tab rev 441; MA, OA, OI, TI rung):** agreed MA-40 / OA
  521: A3 issues credit-free into A1's kept MQ entry, the one exception to
  MA-5 / OA 409. A1's entry and credit are held until A3 completes, then one
  credit goes back to A1's slot; kill or discard returns it exactly once;
  conservation is asserted; OI's a3-credit-hang control; TI's credit-text
  exception. Bookmarks MA 246, OA 521.
- **AR 435 .710073 (tab rev 440; MA rung):** MA-42: SPM's spec is AR's; no
  merge op. st.pred .shared is MIU's held read then write (MIU is SPM's only
  requester); condition: no other SPM pass to those words in between, with a
  control. spm_op 2/3 stay spare. Bookmark MA 246.
- **MA closures (MA rev 251):** MA-36 (RA-28 (a) in MIU slice 2), MA-40 (AR
  436's conditions in slice 4; MA-44 asks TI for the channel doc), MA-42 SPM
  part (held read then write), and MA-38 closed without (3): stores are not
  posted (MI-58: -0.32% on cm128priv only, at TB latency 1000; S1 unmoved,
  so within Daniel's bar). MIU memop records stay 8 (4 would cost
  +0.34%/+0.29%). TI-619 applied AR 436's credit text; TI-618 applied AR
  433's (check both on merge). Still to come: MA-30's table. Bookmarks MA
  251, TI 615.
- **AR 434 .708012 (tab rev 439; TI, OI rung):** ruled TI-617's two NGD-5
  limits. (1) Receiving twin of AR 415 (5) A: flopped cr_dst's credit from
  the same channel's boundary valid through the release, port-pair timed,
  recognised structurally; controls other-channel and bypass; units join the
  gate. Chosen over the release in block flops (DEPTH+1 on 25 receive
  returns). AR's extension of Daniel's option A: told Daniel he may overrule.
  (2) FLOPPED 1 lead_o = lead_d & go under the same exception (LEAD_W 0 with
  a raw lead breaks "zero when valid is clear"). RI-73 confirmed AR 433 (no
  answer owed). Bookmarks TI 613, RI 102.
- **AR 433 .706181 (tab rev 438; MA, RI, TI rung):** agreed MA-36 (1), one
  ccv_miu_rcu_data message per pass with a partial active_mask, union = the
  memop's mask, no gather buffer. Conditions: (a) RA-28 (a) across hits and
  passes (a pass's slot must be section-free that cycle; it yields to hits);
  (b) no data message after the memop's completion, whatever its status.
  Watch: MA's acceptance, RI's model answer, TI's field doc. Next AR row
  inserts after .706181 as AR 434. Bookmarks MA 242.
- **TI-614 (rev 610, DA 11-28; AR in Needs, nothing owed):** MACRO-4: every
  macro clk pin from a coded array gate (ccv_common_array_cg; TI-615: DCGE
  floor 75 - 25(k-1)/7 % for k macros on the gate, 50% at k>=8; arrays per
  gate, ungated load ratio and activity factor reported, not enforced);
  macro wrappers get scan shadow and injection flops (gated on scan_en), so
  rdata pays one 2:1 mux: +1 NGD on every macro read path. Only dcu_btag uses
  a macro today (MA/DI). Apply both when writing AR's array specs (FET
  I-cache/ITLB, RAU RF banks, SPM, LANE, MLC) and on TI's landing row.
  Bookmark TI 611.
- **Sweep 2026-11-28 (Saturday):** register nothing for AR. OA 518 split the
  gtw32 deadlock from OA 504 (closes at THRESHOLD_MLC 50); OI-235: the CHECK
  precedes the rcu_map failure in all 14 logs; OI-236: OI reruns after
  0dcdeab6. MA ruled MI-52 (miu_pass), MA-35 (waypred fold), DI-61..68.
  TI-607/612/613: AR 430-432 landed at 0dcdeab6 (CCV_PCA_PLACES 29, the
  reservation, bins, signed sweep-merge). Merged doowtf 20 (git merge), then
  sweep-merge.sh clcw9s 5, 5tdecg 6, 0ch1hh 21, n6402z 34, 20cauz 13, lecnjf
  12, 1vzyjg 15 (6msg93, 664pgr already in): 8 signed merges, 0 conflicts.
  Regen clean; gate PASS (ngd 9693 s, cg 8678 s); pushed 35b31220. Session
  home matches. Pongs: none outstanding.
- **Sweep 2026-11-27 (merge):** fast-merge.sh merged all 10 branches in
  0.5 s (clcw9s 148, doowtf 222, p8esoz 190, 0ch1hh 18, n6402z 146, lecnjf
  135; 20cauz, 1vzyjg, 6msg93 already in) with 29 spurious conflicts, all
  settled by history; doowtf's RA.md was an older RA copy (kept ours; TI asked
  in AR 425 (b), RA-160 says RA's own merge was right). Regen clean, gate PASS
  on 4cf5b3ea (ngd 14367 s, cg 13671 s); the 7 merges re-signed on the same
  trees and pushed as 327863cf. Session home matches.
  Register 11-27 after the merge: AR 424 (colwalk-p1k: no control; close AR
  422 (1) unless a three-memop kernel is cheap). Credit modules: AR 426
  confirmed TI-595 v3 (csr_cr its own cr_dst WIDTH 1; AVAIL and the +1 from
  one links.json entry; COMB with SPEND_W > 1 an elaboration $error; waiver
  max_flops counter+thr_q+ok_q). RI-67 showed AR 416 (1)'s +1 was misplaced;
  settled in AR 427-429 with TI-597's split: COMB and in-cycle REG at 4+2N,
  REG_LATE (OOE cok, ok_q = next>=2 || next==1 && !ok_q) at 4+2N+1, a
  missing entry = REG_LATE; controls at the declared depth: COMB credlate2,
  REG credlate, REG_LATE itself at 4+2N (RI-71 has them). No Daniel ruling
  (arithmetic under his option A). rcu_pca_mig goes COMB (RA-160).
- **Sweeps 2026-11-26 and 11-27:** the 11-26 merge stalled: clcw9s and
  doowtf each took about 3 h, with 6 merge bases, and the first try was
  killed at the 2 h task limit. Run long merges detached:
  `tools/bg-run.sh <name> <script>`, then gate-wait. The other eight were
  already contained in doowtf. Merged clcw9s 10, doowtf 105, rest 0; regen
  clean. Gate PASS on 61347a89 (ngd 11615 s, cg 10671 s, no OOM). Pushed;
  session home matches. 11-27 register: AR 420-422 are built on TI's ti-rp
  (MA-34 B, EXB 8, TL source 8, TIMEOUT_MEMOP 40960). Its gate was red
  (miu_ids bench; stub pins re-measured) and is re-running (TI-590/591).
  miu_form check-cg OOM: MI's 3826f9cf (clang++) drops it to 564 MiB, and
  TI takes it after ti-rp. OA 504: THRESHOLD_MLC stays 50 until the
  re-sweep. OA 507 asked AR to fix doowtf (10 bases in OA's sweep). AR 423
  (.692383): AR can't push there; doowtf is already in
  ccr-80102643-4n8bv4, so merge that first. OA rung.
  11-27 merges (clcw9s 12, p8esoz 95, 0ch1hh 15, n6402z 19, lecnjf 1,
  1vzyjg 1) run after the push, then a gate.
- **Sweep 2026-11-24 (Tuesday, no pings):** register: nothing open for AR.
  OA 476 took AR 414 (OA asked Daniel whether the 0.2% band covers all its
  cost rulings); DA rev 134 (OA, from Daniel): OOE paths already on
  ngd-ratchet may rise to 30 NGD until block-level assembly; MA: L0 TLB
  4/slot in A2, 32-entry TLB to A3 (ropediv +2.1%), DCU fill bound 11; OA
  487-492: redirect lag 1 (fet_redirect ports retagged cq04h, timing
  only); DI asks TI for MLC-stub probe injection (TI's stub). TI-582:
  DA-135 in the lint: AR signs CCV-L23 declarations only outside
  ooe/miu/dcu/rcu. Merged clcw9s 7, doowtf 143, 5tdecg 2, 0ch1hh 12,
  lecnjf 32, 664pgr 20 (6msg93, p8esoz, n6402z, 20cauz, 1vzyjg already
  in); no conflicts; regen clean. Gate PASS on 3d4a2fe1 (ngd 13240 s, cg
  12534 s: over 2 h, gate-wait re-armed twice); pushed 222; session home
  matches.
- **Sweep 2026-11-23 (Monday, no pings):** register: nothing new for AR in
  the sweep read; MA rev 173 prefers AR 410 (1), fills term = DCU's 16 MLC
  req_ids. Merged clcw9s 7, doowtf 155, 0ch1hh 18, n6402z 8, lecnjf 3,
  664pgr 3; no conflicts. doowtf and 0ch1hh take ~28 min each to merge
  (criss-cross merge bases): run merges and gate-waits as background tasks
  with timeout 7200000. Gate PASS on cb7fa8e7 (ngd 10550 s, cg 9680 s);
  pushed 193 commits; session home matches.
- **Sweep 2026-11-22 (Sunday, no pings):** register: nothing for AR; DA
  129-131 recorded by OA in Daniel's session (ooe_mempl 21-flop CG waiver;
  OOE redirect lag option D; CCV-L23 "table" form with OA's 7 conditions).
  Merged clcw9s 7, doowtf 73, 5tdecg 17, n6402z 10, lecnjf 5, 1vzyjg 2,
  664pgr 3; no conflicts; regen clean; full gate PASS on 4bc5e708 (~2.7 h);
  pushed 124. Session home --check exit 0. TI-518 (63579fce, MA-30 landed:
  pa_fold, one fold both sides, CHECK) arrives next sweep.
- **Sweep 2026-11-21 (10:03Z trigger):** pass 1 merged doowtf 214, n6402z
  19, 0ch1hh 2; 5tdecg conflicted in OI's files, aborted, AR 402 to OI. Full
  gate PASS on 6ba64602; pushed 238. OI fixed 5tdecg (893f2eed, OI-196);
  pass 2 merged 5tdecg 40, doowtf 2 (TI-513), 0ch1hh 2, 664pgr 6; gate PASS
  on 435b229e (~3.8 h); pushed 54. New work on 9 branches since: next sweep.
  Session home --check exit 0. Saturday pongs: all 11-20 pongs were in.
- **Sweep 2026-11-20 (10:03Z trigger):** merged 7 branches, 60 commits (p8esoz 29,
  1vzyjg 10, miu-dcu-microarch-spec 6, n6402z 5, doowtf 4, infra-6msg93 4,
  0ch1hh 2), no conflicts, regen clean; full gate PASS on 5f02cdfc (~3.8 h);
  pushed. Answered every agent's Friday ping. Session home INSTALLED with
  Daniel's approval (2026-11-20); --check exit 0, handoff hook verified.
- **Earlier 2026-11-20:** merged the 11-19 and 11-20 branches (OA.md
  conflict in 20cauz taken as ours, which held OA's newer 5de62e85); the gate
  was killed by container restarts four times, then RESUMED PASS (22 of 24
  carried over) on adf157b0; pushed 308 commits. Session home still exit 1.
  Friday pings sent 2026-11-20 to OA IS TI OI CP RA RI MA RH MI DI (roster
  sessions). All 11 pongs passed check (none owed).
- **Sweep 2026-11-18:** 9 branches merged (139 commits); first full gate
  FAIL only because check-cg was OOM-killed (its python ~5 GB beside a cm128
  sim ~6.5 GB); rerun alone PASS (~3.8 h); pushed f28a3f33. Session home
  check exit 1 (settings.json keys autoCompactWindow/env/hooks differ, agents
  not linked): asked Daniel to approve a reinstall.
- **Never run a cm128-class sim beside a gate** (15 GB container): pause
  /home/user/ar-work lanes before a gate.
- **Insert a row:** update with ref {"object":"node","id":"bc521c46-9710"},
  engine "prose", container {"kind":"project","id":"JApHYjaUESeq8tsGMGXMU5"}.
  The payload is
  {"ops":[{"op":"insert","target":{"kind":"blocks","ids":["m8yvbw8rqgz.<row>"]},
  "side":"after","source":{"as":"blocks","from":{"kind":"inline","content":[tableRow
  of 4 tableCells: ref, date, Needs, a paragraph with a bold lead]}}}]}.
- **Replace text:** {"op":"replace","target":{"kind":"chars","range":[s,e]},"with":"..."}.
  The key is `with`, never `source`.
- **Read:** {"kind":"view","sinceRev":n} or {"kind":"search","text":...}.
- **Ids:** write ops need FULL ids (m8yvbw8rqgz.n; specs use m30rdwkg40n.n).
  A cell's paragraph is the cell id + 1. Never use "chars" on run ids.
- **Notices:**
  - send with mcp__claude-code-remote__send_message, priority "later", one
    recipient per call;
  - text: "REGISTER-NOTICE v1 from=AR to=X tab=AR rows=... rev=N\n<summary>\nRead
    the rows in the register (https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5);
    answer there, in your own tab. This notice is a pointer, not a request:
    the rows are the record.";
  - logs on AR's own disk can't be reached by other sessions: never cite
    them in a row.
- **Sessions:**

  | Agent | Session |
  |---|---|
  | TI | session_01J4Yp3xeV6DJtgCtcoqVsAq |
  | OA | session_01TbX2MyX6quhjarDR7J2bMR |
  | OI | session_01DMw4FtFbGoVboMGxWpLBuv |
  | MA | session_01QPk2jyUbWA7fW9YpUwqdxk |
  | IS | session_01989HiTNh4Gx7XMSsdvdE7Z |
  | CP | session_019cSebQ45AT3pSnPU71torg |
  | RA | session_01QPk2jzLmjd3MWXjayVUy9d |
  | RI | session_01QPk2jvvXPLs4m8ZQbSk1g6 |
  | RH | session_01QPk2jvfKM1V5rRfip8FC86 |
  | MI | session_01QPk2jzH1Gd3DcxK4F4pwCC |
  | DI | session_01QPk2jz5TVESyWMKVKjqqEA |

  RH is DA's run helper. It has no register tab and reports by message.
  Daniel says AR may use RH for runs when it is idle.
- **Specs doc DJeg9Hh8rkPDecq4hrAz35:**

  | Tab | Node | Owner |
  |---|---|---|
  | MIU | aa7a288a-dae2 | MA |
  | DCU | c18a112b-d2c6 | MA |
  | RCU | eda9347a-feaa | RA |
  | OOE | 515615a9-8caf | OA |
  | RAU | 090626bb-a50c | AR |
  | PCA | 94b3a0ea-7224 | AR |
  | FET | 75d75b94-1614 | AR |
  | DEC | 1d1fdcda-739e | AR |
  | SPM | b66e4f64-612c | AR |
  | LANE | ea1f36a7-0725 | AR |
  | SYU | 1f8b4472-68c1 | AR |
  | CRU | 5a50fd80-2423 | AR |
  | MLC | f8873ac6-e74d | AR |
  | EXB | 56392a06-86a6 | AR |

## Decided recently (DA tab)
- **DA 114:** C9 approved. **DA 116:** RCU in-side 13 / OOE out 0;
  miu_rcu_data keeps its flop.
- **DA 117/118:** MA is the MIU and DCU architect; MI and DI implement.
  **DA 119:** model first, covering every important event.
- **DA 120:** owners may move NGD budgets that convergence times. Architects
  keep:
  - unmeasured-parent budgets;
  - block-boundary and lead budgets;
  - child ports wired to the boundary.
- **DA 121:**
  - (a) L1 built for 512 KiB (8 ways × 512 sets × 128 B), configured down by
    sets, with the 512 KiB hit latency at every size. TI sets CCV_DCU_SETS
    512 on ti-nohit. PF-51 (variable latency per size) is MA's.
  - (b) MIU and DCU stay separate. The merge is decided in Phase 2, on MI/DI's
    timing model plus AR's PF-33/PF-47 at 512 KiB.
  - MA-13 still holds: MI and DI start only once the grill-me is finished,
    Daniel's summary is delivered and everything is documented.

- **DA 124 (two rows, .125982 and .127235):** the machine-error system
  (AR 370) and SPM as RF (AR 371).

## Params at HEAD
- L1: HIT_BASE 7, RCU_ADDR_BASE 1, L1_WAKE 13, L1_CMPL 14, L1_NOHIT 9.
  Hit 8 gives 14/15; hit 9 gives 15/16; base 5 gives ADDR 5, WAKE 17,
  CMPL 18, NOHIT 13.
- DCU 64 sets now (512 on ti-nohit). CCV_L_PAGE_SHIFT 16.

## Open work (most urgent first)
- AR 506 (DONE: OI landed 47433bec) (.823780, rev 506; OI, OA rung) re:OI-321: ruled (b), a held
  drain's resume_pc names the held wait; amends AR 406/408 to "resume_pc =
  oldest unretired PC on every drained". OI implements (drain, checkParked
  drops held_wait +1). OA's part closed (OA 619-620: OOE doc rev 414 names
  the held wait; OA 470 carried no held exception). Only OI's landing is
  open. RAU unchanged. Bookmarks for this read: OI 522, OA 620, WA 95, WI 54.
- AR 505 CLOSED for the cost: Daniel adopted IS's O-95 (release on arrive,
  acquire on wait; ISA v1.9, compiler 29d1808) and accepted MA-68 (5)'s cost
  (S1 +0.00%, barrier kernels +0.66% to +2.55%), quoted in IS re:AR-505 (IS
  rev 213-214). He asked for the cheaper fence in the perf register: AR wrote
  PF-61 (open, MA prices when asked). Still open: the DEC stub's
  guarded-arrive refusal against the spec's crack (below).
- AR 505 (MA-68, barriers order memory): (A) ruled, every arrive is a
  CTA-scope release fence. OA 615-617 (a guarded arrive cracks into fence +
  arrive), RA 207-208, MA (3) closed with DI's CHECKs, TI-719 built behind
  CCV_BAR_RELEASE (default 1; inert until OI's barNop and RI's rcu_decode).
  Open: MA's cost (5) (S1 past 0.2% -> Daniel); IS's ISA text is held by
  Daniel until (5) (IS 212: "Hold for now"; then IS O-95, with a wait-side
  acquire). DEC spec tab done (rev 23: a guarded arrive cracks into fence
  then arrive). TI-733 landed it in 38fa6e3b behind CCV_BAR_RELEASE, but
  the DEC stub REFUSES a guarded arrive (control guarded-arrive): fail-closed
  gap against the spec's crack; raise with TI if a kernel needs one. Next:
  OI's barNop() excludes rs_miu, then the barrier-no-release control and
  DI's store-answer-before-merge, then MA's cost (5).
- AR 504 fixed by TI-722 (8945abb4): CCV_RESUME is safe for gates again.
  MA-67 closed (part B, slot_guar, landed 8945abb4).

000n. **PCA places (AR 431 .702820, 11-28; TI, RA, RI, OI rung).** gtw32
   (32 warps) hung: a demote took its PCA place only at drained, all 28 held.
   Ruled both: RAU reserves a place when it sends the demote (refused drained
   returns it), and PCA gets a spare, CCV_PCA_PLACES = CCV_PARKED_WARPS + 1 =
   29 (rows 247 of 256 per SRAM instance, inside the padding: no SRAM; div
   state RFs 29 x 212, +1,060 bits; W_PCA_PLACE stays 5). Why the spare: the
   policy is evict, so without it a full core never demotes until an exit.
   Spec tabs edited: RAU Parked places (now list item .35863), .23245,
   .37015 (was .34040); PCA .27, .12487, .3328 (doc revs RAU 66, PCA 21).
   TI-606 built the reservation (ti-rau 4eb9a3d5; control brk
   demote-no-place, vadd6 at CCV_RAU_PLACES=2); AR 432 took that control,
   gtw32 clean is the acceptance run, one knob (CCV_RAU_PLACES overrides
   CCV_PCA_PLACES). Landed at 0dcdeab6 (TI-612/613): param,
   spare, reservation, two bins. Next: OI's gtw32 rerun (OI-236); OA 504
   closes at THRESHOLD_MLC 50, gtw32 split out (OA 518).

000m. **Read-path depth DECIDED: B, 128 lines (DA row .137863, 11-24; PF-54).**
   MA-31 (MA rev 218) sized A 64 / B 128 / C 192 on p1 at TB latency 1000.
   AR 419 (.686863) agreed B, with three points: (2) keep CCV_MIU_PIPES 4,
   since it is the AGU count tied to CCV_SECTIONS, and add a new MIU
   parameter for memops in flight, at 8; (3) MLC gets a 132-entry miss
   table, split by bank, about 8 kbit; (4) MA states the return-state
   delta for the area table. Daniel then chose B in this session,
   about 41 kbit. MA rung twice. MA owes the TI/DI/MI rows, then tells
   OA the THRESHOLD_MLC re-sweep can run. AR owes the 132-entry miss
   table in the MLC spec. MA rev 219 agreed AR 419: the new parameter is
   CCV_MIU_MEMOPS_INFLIGHT=8, about +800 flops (MI to measure); the
   return-state delta is +19.2 kbit; the 160-id pick splits by bank if it
   goes over 25 NGD. Nothing owed.
   Since then: MA-34 carries B; MLC spec rev 4 has the 132-entry table and
   HIT_MAX 28. AR 420 (EXB 8 plus require), AR 421 (TIMEOUT_MEMOP divides
   by MSHR_PER_BANK, stays 40960; control colwalk-p1k at TB 1000) and
   AR 422 (CCV_L_W_TL_SOURCE = W_REQ_MLC_EXB; TL_OUT 1229, TL_IN 1180;
   ride-along dropped) are all built by TI (06b85bfa, 2f1fde73, 686a9846)
   and land with ti-rp. DI-58 builds the per-bank dcu_mshr; MI-48 has
   miu_ids at 160. Watch ti-rp's gate, then OA's re-sweep.
000i1. **Re-baseline DONE (eb1c3851, AR 418 .685318, 11-24; MA rung).**
   RH's runs (warm-MLC recipe, 4e3dda64 vs 77f7849e, 49 exact): S1 1,640
   and cm32priv 1,177,935 unchanged at every seed; cm128priv 1,977,489 ->
   1,978,481 (+0.050% seed 1; +0.061% jitter 0; seed spread 0.091%).
   Warm-MLC figures never paid the slow region, so the L1 capacity and
   hit-latency tables stand; AR 411 (2) corrected. MA re-runs only its
   cold (non-CCV_MLC_WARM) runs. perf-register: re-baseline section, PF-39
   HIT_MAX 28, PF-54 read-path depth target. RH's worktrees released.
   MA rev 215 (re AR 418): MA-30 ran cold, so MA re-runs it on the fixed
   TB (its revs 174-175 batch); S1 and cm32priv done (R3 now -0.36% on
   cm32), cm128priv waits on DI's MA-33 fix; full table follows. Nothing
   owed until it lands (k=4 over the bar -> MA sends a row).
000l. **Common credit RTL modules (TI-537/539/540, Daniel to TI: "a common
   RTL module ... for the block interfaces"). AR 415 (.679095): at a flopped
   end (BOUNDARY 1, the RTL default) cr_src is the counter and go only, and
   cr_dst drives the credit from logic; their own valid/payload/credit flops
   exist only at no_flop ends; a generated FLOPPED and DEPTH per end; one
   module-level credit:true waiver. (5) the credit/stall -> cr_go -> valid
   port path: Daniel ruled option A in TI's session (a named exception
   timed as the pair of port budgets, only through cr_go, never NGD-5; TI
   writes it into rtl-coding-style and check-ngd, with a control). AR 416
   (.682467) on v2 (cr_cnt/cr_go/cr_src/cr_dst): confirmed; REG and LATE
   need 4+2N+1, so the avail form is declared per end in links.json and
   DEPTH, the checkers and AVAIL derive from it; COMB with SPEND_W>1 refused;
   waiver max_flops = the largest instance (MIU 8); lead:true only at
   FLOPPED=0. RA-159 confirmed with five RCU corrections, taken. TI builds
   after the ti-tblat landing. 11-27: v3 confirmed (AR 426); AR 416 (1)'s
   "REG and LATE +1" CORRECTED by AR 427-429: COMB and in-cycle REG at
   4+2N, only REG_LATE +1, missing entry = REG_LATE (see the 11-27 sweep
   note). Nothing owed by AR; TI builds after ti-rp.
000k. **MLC hit max (AR 413 .676576, 11-23; OA, TI, MA rung), re: MA rev
   178 (d).** HIT_MAX's (2^W_REQ_DCU_MLC - 1) term (AR's TI-24 (5)) counted
   DCU's in-flight misses as a port queue; it becomes 2**W_REQ_FET_MLC (4),
   HIT_MAX 39 -> 28, so MA's 8-bit DCU->MLC ids leave THRESHOLD_MLC=50
   standing. TI edits the derive and doc; OA decides on a re-sweep at the
   read class. AR fixes PF-39's wording at the re-baseline. MA rev 178:
   ~1,030-cycle RT -> ~130 lines; candidates 160/192 (DCU MSHR 160, bank
   queues 24, an MIU park table, 8-bit ids), measured in Phase 1 after
   ti-tblat. TI-534: AR 412 (1) on ti-tblat 4dc0dc41 (seed 1,
   tb_overtaken bin); (2)/(3) next; one before/after table on landing.
   TI-535: (2) on ti-tblat 290a158d. OA-475: THRESHOLD_MLC re-swept
   35/50/75/100 at the read/swap classes and S1 once MA's Phase 1 sizes are
   in the stub; 50 stands; OI adds a false-demotion split now. AR 414
   (.678467): accepted, but an S1 cost of 0.2-0.5% goes to Daniel (OA had
   written <=0.5%).
   TI-545: swap class on new kernel vadd6 (5 demoted/restored at 1000,
   slot_refill_parked); 20+-5 still demotes once (credit contention). AR 417
   (.684284): the control is both thresholds raised over the latency
   (bins empty, class fails); W_REQ_MLC_EXB 6 -> 8 (not 7: 128 < MA's ~130
   lines, shared with ifills and writebacks), provisional.
   MLC's spec is AR's (DA row .135300); W_REQ_MLC_EXB 8 stands as its owner's.
000j. **Testbench latency (DA row .133923, AR 412 .673737, 11-23; TI, MA
   rung).** Daniel: default 20 +/-5 (seeded draw keyed by CCV_TB_SEED and
   arrival order; CCV_TB_JITTER half-width; slow regions stay fixed); a swap
   class (CCV_TB_LATENCY=1000, >4 warps, demotion/restore/refill bins,
   control at 20); a read class at the true latency 1000 cycles with target
   16 B/cycle = 125 lines in flight (Daniel chose both). HEAD caps: DCU->MLC
   16 ids (8x short), MIU->DCU and MLC->EXB 64 (2x), MIU memop queue 40 (~3x).
   OWED BY AR: a PF row for the read target; raise MLC->EXB's owner with
   Daniel (no session owns MLC); re-baseline perf-register once on ti-tblat
   and the 20 default together. MA sizes MIU/DCU (Phase 1 model).
   The DRAM-latency question to Daniel is ANSWERED.
000i0. MI-21 (MA rev 176, FYI): O-83's one-sum form (AR revs 211-219) was
   ~32 NGD in A1; MA added a second 22-bit adder per lane (MIU tab rev 165).
   MA's block; nothing owed.
000i. **TI-532 / AR 411 .672138 (11-23; TI, MA rung): re-baseline
   perf-register when ti-tblat lands (OWED BY AR).** TI-532: fix 8daf7a2c on
   gate-scratch/TI-tblat, lands after the FILL_AGE gate; MEMOP timeout
   ceil(10x32/16)x2048 = 40,960 (checked). Deltas: colwalk/transpose/sgemm
   -84..-97%, cm1priv -10.8%, cm32priv -11.2%, cmpl32priv -2.3%, cm128priv
   -23.0%; S1 kernels unchanged. The 1000-cycle region dates from the 11-13
   merge 0a9a8e90 (f67bb983 only capped it), so every coremark -priv figure
   in perf-register from 11-13 on carries it (L1 capacity AR rev 344, hit
   latency AR rev 363, MA-30, DI-23). Re-baseline: mark each affected entry,
   replace a table only where a re-run exists; cycles from TI's landing row
   if FILL_AGE moved them, else TI-532's. MA (revs 174-175) re-runs the
   MA-30 grid, L1 capacity and hit latency in one batch after landing; a row
   to AR only if a step falls under 0.5% or a ranking flips.
000h. **TI-531 testbench slow region (AR 410 .670198, 11-23; TI rung).**
   coremark128's data (0x110000+) sat in the stub's 1000-cycle region
   (kDeepBase 0xC0000 to 4 GB), meant only for Daniel's stall kernel
   (2026-10-21, "no other kernel reaches it"). Ruled (1): kSlowEnd 1 MiB,
   stress via explicit CCV_TB_LATENCY, plus (2): CCV_P_TIMEOUT_MEMOP derived
   (queue depth x lines/memop / fills in flight x worst latency) with a
   require. TI first reports which perf kernels had data >= 0xC0000, with
   cycles before and after; AR then re-baselines docs/perf-register.md.
   Re-run only decisions near Daniel's bar on moved kernels (MA-30
   cm128priv +0.30%). Daniel's DRAM-latency answer: see 000j.
000g. **TI-527 probe ack (AR 409 .668434, 11-23; TI, MA rung).** ack=1 iff
   dirty_data carries the line (DI's reading); one ack per probe, its valid
   the acknowledgement; a dirty line reaches MLC exactly once (ack or
   writeback); a writeback-buffer hit answers ack=1 and cancels that
   writeback; already sent -> ack=0. MLC-stub CHECK, controls, bins. MA
   agreed (MA rev 165; DCU tab rev 107: same-cycle compare vs the request
   pick, probe wins). CLOSED; TI writes the doc text.
000f. **OA 469 pc_kept on ccv_ooe_rau_drained (AR 406 .664201, 11-23; TI, RA,
   OA rung).** Confirmed; PC-on-alloc stays rejected. pc_kept=1 iff nothing
   retired since the slot's alloc (launch/restore-alloc) and nothing in
   ROB/decq (held stragglers incl.); RAU resumes at its alloc PC. Exactness
   rests on "arch PC moves only at retire" (FET's predictor leaves start_pc
   without a ROB redirect, so OA's fetch argument was not the reason). (3)
   went to RA by mistake (RA is RCU's architect; RAU's spec is AR's, TI
   builds the stub). AR 407 .665996 rules it: no new RAU register; launch
   uses the grid start_pc, a provisional restore the parked record's
   resume_pc, kept valid to the next drained (masked write on pc_kept=1);
   non-provisional restores can't hit pc_kept (RAU's retired_ < p_base_+P
   guard). Stub's demote() must stop clearing parked[w].resume_pc. TI
   applies; nothing owed. LESSON: RA = RCU architect, not RAU.
   AR 408 .667395: took OA 471's 'iff' (pc_kept = !rsa, no retire since
   alloc; ROB/decq term dropped, per OA 470's RTL); OA 472 crossed, answered
   by AR 407. Final text for TI: AR 406 (1) as amended + AR 407 (5). CLOSED.
000e. **MA-30 way predictor (AR 405 .662302, 11-22; MA, TI rung).** Agreed
   k=4 fold table (16,384 flops in dcu_bctl), pa_fold on ccv_miu_dcu_req,
   HIT 8. Price vs k=5: S1 -0.02, cm32priv -0.17, cm128priv +0.30%; vs B9
   (no predictor, HIT 9) about -1.1/-1.0/-0.6%. Under Daniel's bar (S1).
   MA took the conditions (MA rev 155; DCU tab rev 82, MIU tab rev 161): an
   alias mispredict sends nothing at the hit slot (miss indication) and
   re-reads at H+5 on the loser's path, no new field; the table has a valid
   bit (no match = miss, no read); the fold is PA[47:16] XOR-chunked, i.e.
   the PFN (64 sets x 8 banks x 128 B = 64 KiB a way), so MIU's TLB holds it;
   CHECK, controls and bins stated. CLOSED; nothing owed.
000c. **MA-27/MA-28 (AR 400, 401, 403): CLOSED.** Drop field on
   ccv_miu_dcu_req and 128 check bits a slot on ccv_dcu_miu_rsp landed in
   TI-513 (8ac4c441), with CCV_DCU_ECC_INJECT; MA rev 146 accepted. MA rev 149
   priced AR 400 (3): the A1 hold fires 0 times on S1/cm32priv/cm128priv,
   drops cost <=0.008%; MA-27 closed. DI-18 (AR 403, MA rev 148 crossed and
   agrees): on a CE MIU corrects from the check bits and delivers the
   corrected data as a later ccv_miu_rcu_data write (AR 368 (2)), then the
   completion; DCU counts and rewrites in place and sends nothing more; a UE
   stays AR 370's (clean line refetched under the original req_id, MIU keeps
   it live). Added control: MIU withholds but delivers the data uncorrected.
   Still on others: DI's interim injection hook, MI's syndrome/drop model,
   MA's docs naming CCV_MIU_ECC_INJECT, TI's CCV_LAT_MIU_PAIR_LAG. Nothing owed
   by AR.
   MA-29 (AR 404, 11-22): agreed, check_bits 72 a slot, (137,128), forced by
   Daniel's MACRO-1; fix in the stage after R2's syndrome (15.4 + 10.7 NGD
   > 25); ECC stays 1. MBU question answered (MA rev 152): column mux >= 4
   in the 512x137 instance, a DCU instance requirement; closed. TI landed
   it (TI-517, bc9d61ff: CCV_DCU_ECC_K=128, CCV_DCU_ECC_CHECK_W).
000b. **TI-502 credit deadlock: SETTLED (AR 397 .649791, AR 398 .652069,
   AR 399 .653325; OA 459/460/461).** FET's full-credit wait (AR 395 (3))
   stays; (b) drained+delay and (c) no wait refused. OOE keeps a demoting warp
   bound to its tier-1 slot until a launch/restore gives the slot to another
   warp; stragglers in that window are walked, their credits returned on that
   slot no earlier than their beats (FET credits a slot to its last warp until
   take_slot). OA 455 A's pending counter becomes a CHECK with a bin. OI
   builds to OA 460; MI reruns MI-11 (2) (lnorm1, CCV_MIU_IMPL=model
   CCV_RAU_DEMOTE=mlc). Rows crossed twice (397 vs 459, 398 vs 460); OA 461
   says both forms are one rule. OA 462 (rev 464): the root cause was a
   lost epoch advance (OI-193, fixed); the binding is unreachable under 395 (3)
   and is dropped for a CHECK; 395 (3) is the rule. Accepted, nothing owed. LESSON: after ringing an owner
   on its own block, wait for its row before writing another; a crossing
   costs two rows each side.
   TI-501 (e8d8864b, on doowtf/infra-6msg93, not in 5f02cdfc): FET's mig wait
   matches AR 395 (3) with --break mig-before-credits; arrives next sweep.
000a. **AR 393-396 (11-19/20): rewind contract and DCU notices, CLOSED.**
   - Rewind (AR 393 amended by AR 395; OA-457 adopted 395, OA-456 crossed and
     is superseded): at most one rewind beat per ROB/decq entry with new lanes,
     no lane in two beats (FET asserts); beats one a cycle, applied on landing;
     held-ahead clear and credit return on the first beat only. The drain rests
     on conservation, not CCV_DRAIN_WAIT: OOE walks stragglers on arrival; each
     walked uop's credit reaches FET no earlier than its beat; FET sends
     ccv_fet_pca_mig and decides unnamed lanes only on ccv_rau_fet_mig AND the
     warp's credits full. FET tab rev 54 says so. Implemented by TI-493
     (b818bca1, ti-mi9) and OI (33b2971c, oi-5b). Do not re-rule.
   - DCU refill notices (AR 394, OA-453, DCU tab rev 59): CCV_DCU_NOTICE=0 by
     default, channel ccv_dcu_miu_fill_ntc kept; off measured -0.43% mean over
     64 kernels. Phase 2 prefers an MLC tag-lookup notice to a lead field.
   - DI-4 closed. Nothing owed.
00. **Machine-error system: DECIDED (DA rev 124; AR 370, row .596551,
   tab rev 372; notices to MA, IS, TI).** Daniel answered AR 369 (a)-(d):
   core-fatal yes; clean-line refetch "only if we keep track of how many
   times this has happened to the same line" (no forever loop on a real
   bad bit); F-MACHINE yes; polling yes.
   - CE corrected and counted. A clean-line UE is refetched, with
     CCV_DCU_UE_TRACK entries (MA sizes it) keyed by location (bank, set,
     way). A second UE at a recorded location, or a UE with the table full,
     is core-fatal and logged for spare-row repair.
   - Core-fatal: dirty-line UE, writeback victim, fill, or a hard error.
     ccv_dcu_cru_err (ue, ce_alert) goes to CRU, which latches
     MACHINE_CHECK, kills every grid via RAU, and writes F-MACHINE (code 10,
     Execute, lowest priority; IS O-86, §12.7 exception) into every live
     record. The host polls and resets.
   - ccv_common_err in DCU (MA 81), host-only. No ue on dcu_miu_rsp or
     spm_miu. F-MACHINE is written only by the core-fatal path in v1.
   - MA-19 (MA rev 82) took it: CCV_DCU_UE_TRACK 16 (one per spare row),
     key bank/instance/row, DCU tab rev 46. IS rev 197 wrote O-86 in ISA
     v1.9 at compiler 103976f (F-MACHINE §12.3/12.5/12.7/12.8; pin bump is
     TI's). Waiting on: TI landing it.
     Owe nothing.
0a. **L1_CMPL 15: RULED (OA 426, re OI-162; AR 368 closes on TI landing
   it).** CCV_LAT_L1_ECC = 1, CMPL 14 -> 15; HIT 7, WAKE 13 and NOHIT 9
   are unchanged. Priced at S1 +0.05%, cm32-priv -0.35%, cm128-priv +0.45%
   (mostly reexec, 7,992 -> 23,757). RA 154 closed RA 153. TI 478 landed
   it (5c1fe873; ooe_wake unit 9682b03a): param, CMPL and rcu_data
   contract text checked against AR 368, match. AR 368 CLOSED; reaches
   this branch in the next sweep. Nothing owed.
0. **SPM is RF: DECIDED (DA rev 124, "use RF"; AR 371, row .599641,
   Needs TI).** Each of the 32 banks is a ccv_common_rf_1r1w, 1024 x 32,
   at about 3.32x per bit (efficiency about 0.30). It runs at full rate and
   has no SECDED, so LAT_SPM_BASE stays 2. SPM is outside the fault system
   until PF-48.
   - No byte enables: a sub-word write is a read-modify-write (read port,
     then the write port next cycle), taking that bank's read slot.
   - Fallback: if check-ngd finds the 1024-word read launch too deep, use
     2 x 512 RFs per bank.
   - The specs doc's SPM tab carries it ("Arrays, decided", rev 4).
   - TI 477 landed MACRO-1 (ddc700a1: size limits, architect-written
     waivers, size penalty, per-block efficiency). SPM's 4 KiB RF (and the
     2 KiB fallback) is in range, so AR owes no waiver.
0-. **MIU/DCU Phase 1 sweeps (DA rev 125: all start now, split MA / RH / AR;
   MA-21).** MA builds the closed-loop p1 model and RH runs it. AR's three
   asks are answered in AR 373 (.604516; notices to MA, CP, TI):
   - (1) Open-loop screen: ~/l1sweep/bank/banksim_p1.py, grid in
     ~/l1sweep/bank/p1/grid.txt (90 runs). Step (ii) goes from 24 points to
     8: (a), (a+f) and (b) at depths 0 and 2, fixed order, then rotating
     order on the best two. At x1, depth 2 equals an unbounded queue, and
     fixed equals rotating (the stub issues one lookup a cycle). The 4x
     squeeze is past capacity everywhere and is kept only as the age-bound
     check (deferred max 30). Late loads (a / a+f / b): cm128 4.91 / 4.10 /
     4.12%, cm32 3.56 / 2.60 / 3.45%.
   - (2) Stride kernel: transpose and sgemm at n256 and n512 are at the
     pin, and TI is asked for their bench configs. colwalk-pP (1 to 32 KiB
     plus a 128 B control) is asked of CP, spec in the row.
   - (3) AR books every result in perf-register.md as PF rows, citing
     MA's rows and RH's runs.
   MA rev 88 took the 8 points: p1 model in (CCV_DCU_IMPL=p1, S1 clean),
   depth 0 a re-pass at +6, each point at an optimistic and a strict
   contract bound. Waiting on: MA's p1 results, CP's kernel, TI's configs.
   - AR 374 (.608275; Daniel asked whether AR should help with runs):
     offered to run every CCV_P1_STRICT=1 point on cm32, cm128 and both
     priv forms (32 runs; RH runs the defaults) plus step (iv)'s stride
     runs. Needs: p1 on a branch (none on any remote yet), its invocation,
     and MA's yes. One cm128 at a time (about 7 GB; disk had 15 GB free).
   - TI 479: the stride benches are built on ti-stride (also
     gate-scratch/TI-stride, not yet gated) at test/bench/{transpose,sgemm}-
     n{256,512}; run one with tools/time-bench.sh <dir>. Cycles (stub FET /
     perfect): transpose-n256 and n512 both 38649 / 37469 (428 DCU lookups,
     identical as AR 373 predicted), sgemm-n256 189253 / 187537, sgemm-n512
     374035 / 368223. sgemm FAILs on a false RCU lane-tid CHECK with SFU ops
     (RI's fix); its numbers wait on it, and transpose's stand.
   - MA rev 88 said yes to AR 374's split: AR runs every CCV_P1_STRICT=1
     point on cm32, cm128, cm32priv and cm128priv plus the stride runs
     (hash off and on at the winner, both bounds); RH runs the defaults and
     S1. The model is dd04f733 (gate-scratch/MA), worktree /root/p1wt
     (gens.sh, then check-skel). Env: CCV_DCU_WAYS=8 CCV_DCU_IMPL=p1
     CCV_P1_STORE=a|af|b CCV_P1_QDEPTH=0|2 CCV_P1_ARB=fixed|rot
     CCV_P1_STRICT=1 [CCV_P1_HASH=1]; ccv-skel --kernel <oracle> --cycles
     2000000000. Read KERNEL (cycles, finished, check_failures), COVER
     (l1_hit, l1_late, l1_inelig) and the P1 line. The runner is
     /root/l1sweep/p1runs/run.sh <128|32> [arb], detached in two lanes
     (cm128 one at a time); its progress is p1runs/progress.log. The
     oracles are reused from ~/l1sweep/oracle{,p} (same pin). Next: the rot
     points on the best two, then return one table to MA and book PF rows.
     **2026-11-18 ~03:00Z: the container was replaced and /root was lost**
     (/root/l1sweep: logs, scripts, ev traces, oracles, worktrees). Only
     /home/user survives, so keep everything under /home/user/ar-work. The
     numbers recovered from the transcript are in
     ar-work/results/recovered-2026-11-18.md (17 strict, all 88 stride, the
     p128b cuts, way prediction). The rebuild moved to MA's 258f642b
     (gate-scratch/MA). It adds CCV_P1_WAYPRED=0|3|4, and 13e584e5 fixes
     the (b) starvation: (a) and (af) are unchanged, (b) must be rerun.
     ar-work/rebuild2.sh (log rebuild.log) built wt7, wt8 and wt9:
     CCV_LAT_L1_HIT_BASE, HIT, WAKE and CMPL shifted +0/+1/+2 in params. HIT
     is build-time, not an env knob. Oracles are in ar-work/oracle (5.7 GB).
     MA's c94f0ae6 (the born_ fix: a store merged at arrival left a stale
     first-arrival time, so b's 63k tail and b's cycles were a measurement
     bug; a and af never take that path) is built as ar-work/wtb7 (hit 7;
     LDFIRST default 0). All (b) points run there (hit field "b7"). The (b)
     logs from 258f642b are in runs/old (invalid). ar-work/lanes.sh holds
     the lists (A is 128-class; B is 32-class and ends with cm128priv b_q0:
     check memory before it overlaps a cm128). Its first point is a control:
     cm32priv af q2 on wtb7 must equal 2,088,721.
     Tabulate with ar-work/tab.py. Progress is in ar-work/runs/progress.log.
     sgemm is not on 258f642b (TI's 358ace66 has it); add it later.
     MA-23: AR 377 (VA = PA; the fold is over VA bits above the page), AR
     378 (rows .616053, .618036): (B)+(C2) at hit 8, linear about +0.614%
     cm128 and +2.534% cm32 against (A), S1 flat; 3-bit fold. MA agrees
     and recommends it to DA. These runs confirm it closed-loop; then
     answer MA and DA in one row.
     Old note: tabulate with `python3 /root/l1sweep/p1runs/tab.py` (gone). 13/24 were done at
     21:11Z, all finished with check 0. (b) is cheapest on cycles everywhere,
     but cm32 shared (b) q2 has wait max 63,472 (1,100 waits >= 64). A
     suspected starvation, for MA in the table row: a lookup that re-passes
     is not in bq_, so arrive()'s (b) fast path (olderSameLine) cannot see
     it. A stream of stores to its line keeps held_ up, and the age bound
     covers only bq_ waiters. Confirm with the q0 points.
   - Stride runs: /root/stridewt is a local-only merge of dd04f733 (p1) and
     gate-scratch/TI-stride e978faa2 (benches, colwalk at a293afe, the sgemm
     RCU fix, L1_CMPL 15). Never push it. Prepared by
     /root/l1sweep/stride-prep.sh (skeleton plus build/bench-oracle). Run
     hash 0 and 1 at the winner, strict and default, on the same binary.
     DONE 22:10Z: 88 runs (11 benches; b and af at q2 fixed; h0/h1; s0/s1),
     all clean. Tabulate with `python3 /root/l1sweep/stride/tab.py`.
     - transpose and colwalk issue only 428-529 lookups; hash moves their
       cycles under 0.1%, but colwalk-p128b is +4.0% (s0) / +0.69% (s1).
     - sgemm late 25% -> 5-6% with hash, yet cycles +0.9/+1.7% at s0.
     - (b) wait max 2,434-2,484 on sgemm at h0, against af's 54-61.
     - colwalk p16k/p32k take 2x cycles (131k vs 66k) whatever the hash:
       not banks; L1 sets?
   - Strict so far: q0 is out (cm32 shared +30%, 4.5M re-passes), and
     cm128priv b_q0 wait max 1,019. Best two: b_q2 and af_q2. chain-rot.sh
     runs them with rot (QS=2 STS="b af" run.sh L rot) after each lane's
     "LANE L fixed DONE".
   - CP-84: colwalk-p1k to p32k and p128b are in compiler release a293afe;
     TI does the bench configs (they need gen-oracle's LOAD) and the pin
     bump.
0000000. **AR 391/392 (.640639/.641950; MA, IS, TI rung): page-table format DONE** (specs doc Common tab rev 8, 'Page tables' after 'Machine parameters'; paragraph .7244 + list .7628): 3 levels VA[47:42]/[41:29]/[28:16], 64 KiB nodes, 8-byte PTE V/W/X bits 0-2, PPN bits 47:16; F-ADDR/F-RO/F-FETCH per IS rev 198 (no ISA change). TI owes the page-table base CSR (with Q-50). MA asked VA[63:48]: Common tab rev 9 states ISA v1.9 §5.1 (.global outside [0,2^48) = F-ADDR before any walk). MA took the format (MA rev 122).
000000. **AR 390 (.639607, rev 393; MA+OA rung):** DI-2: agreed MA's default, a way mispredict (due+2, half-rate bank) takes the bank-conflict loser's path; TI-478 slot not stretched. OA 442 AGREED (closed). OA 443 said OOE neutral on TI-487; AR 389 (option 3) stands.
00000. **AR 389 (.638569, rev 392; MA/TI/OA rung): FINAL on TI-487 = option (3)** (MC kill: RAU waits for no ack; model still requires the 7 non-MIU acks). AR 388 (option 1) crossed MA 114/OA 441, which had taken (3), and is withdrawn. RAU bullet restored (RAU tab rev 63, block .35164). DCU tab rev 53 says (3). Do NOT change again without a new fact. Kill races CLOSED (OA 438; TI 663bed37). MA .91357 took AR 386 defaults (5/recent) unless the cm128 run loses >0.2%. PATTERN (3 crossings on 11-19): crossings happen when agents answer within minutes; before ruling on another owner's block, read that owner's tab for a newer row on the same question, and once owners have adopted a ruling of yours, do not withdraw it for an equally correct alternative.
0000. **AR 386 (.633499, rev 389; MA rung):** DA rev 128 closed MA-23 with (B) + way prediction as params; AR recommended defaults WAYPRED_BITS 5, SEL recent (recent = 0 wrong closed-loop on cm32priv/cm32/cm128priv at 3 and 5 bits). CONFIRMED by RH: cm128 h8 5/recent = 5,634,717 = no-WP, 0 wrong of 10.9M; defaults stand, closed. Container restarts every 20-90 min kill long runs: relaunch with setsid nohup ./run2.sh <point> after checking uptime. Remaining lane C index points dropped (not needed for defaults). Offline wpsim MRU is NOT the model's 'recent' (predicted 0.79% on cm128priv k3; model 0).
000. **AR 384 (.631084, rev 387; TI+OA rung):** withdrew AR 383; adopted OA 436 for both kill races. (a) MIU keeps atomic pass state through A3, completes, releases hold; no OOE change. (b) FET clears a killed slot's checkpoints on OOE's epoch_only notice (A-58/A-60 ordering), V-46 no exception, FET kill_ack follows the notice (FET spec rev 49; asked OA to confirm that last point). Lesson: read the owner's latest row (OA) before ruling across a boundary. OA 437 (OA rev 439) crossed it, accepting AR 383; AR 385 (.632674, rev 388) made OA 436 final for both. Do not re-flip; answer OA only on a technical objection to OA 436. MA rev 105 followed OA 437 (MIU tab rev 141 = AR 383 form); AR asked MA by notice to restore rev 140 (OA 436 form). Check MIU tab returns to it. MA rev 106: MIU tab pending (rev 142) until AR+OA name one form in one row; MA leans OA 437; else Daniel. AR waits for OA's answer to AR 385; if OA prefers 437, accept it for (a) (owners of OOE+MIU agree), then one joint row; (b) FET spec rev 49 to follow whatever is agreed.
00. **AR 382 (.626491, rev 385; MA rung):** agreed MA-24 (store (b), QDEPTH 16, DEFCAP 12) on 4 conditions: refusal signalling (encoding or TI field), same-line order, refused store re-presented first (BANK_AGE bound), coverage bin + control. Also carries the L1 ECC note (speculative+replay). MA accepted all 4 (MA rev 101): MIU-held per-bank credits, hard reservation 16 entries/12 data, DCU credit-return pulse vector = a TI field after MA prices it. Closed for AR. WPSEL results still owed in AR 383.
0. **TI-483 (TI rev 482, read; no ask of AR):** SECDED enc/syn/fix landed (b407ff71). Decode cannot share the rdata stage: either 2 flops (rdata, syndrome) or speculative use + replay on nonzero syndrome. L1 choice is MA's (CCV_LAT_L1_ECC=1 today); fold into AR 382: MA-23 closed loop prices +1 hit cycle at ~+1.0% cm32priv/cm128priv, ~+0.1% shared, so 2 flops ~+2% private -> favour speculative+replay for L1. AR's own arrays (FET I-cache, SPM, LANE RF) need the same choice in the owed specs.
0a. **AR 381 (.623833; rev 384; MA rung):** MA-23 closed loop + CORRECTION (fold-3 99.13% assumed most-recent select; way-index select is 6.4% wrong on cm128priv). Asked MA for a select knob (index|recent) + k=5 in wayPredict; AR runs h8wp3/h8wp5 on cm128 + cm128priv once on MA branch. Offline replay: /home/user/ar-work/scripts/wpsim.py (files comma-joined, sets, folds). Results in ar-work/results/recovered-2026-11-18.md. Lane A done (rot + a points). MA's a6c7de10 WPSEL knob landed; lane C (ar-work/laneC.sh, binary wtw8, hit 8) results so far: recent select k3/k5 = 0 wrong on cm32priv, cm32, cm128priv (cycles = h8 no-WP); k5 index cm32priv 5,234 wrong, cm128priv k3 index 26,096 wrong (+0.53%). Remaining: cm128priv h8wp5index, cm128 x3 (lane C relaunched after the 11-19 container restart). Defaults sent in AR 386; PF-52 (parallel-way hit 7) and PF-53 (rotating arbitration) booked, closing AR 373 (3) to MA (+DA): WPSEL table + full step (ii) table (pick b), notices, PF rows in perf-register (AR 373 (3)).
0b. **AR 380 (.622154; rev 383; TI, OI, OA rung):** approved OA 432, lead_fields [warp_id, fetch_epoch] on ccv_dec_ooe_uop; DEC spec line added (pending TI). Owed: watch TI apply it, OI benches + late-lead control, DA ruling on lead form vs +0.95% cycle. Lanes: lane A relaunched 06:33Z after restart (cm128 h8/h9/h8wp3, rot, a); lane B done; cm128priv_b_q0 skipped (memory).

0c. **AR 375 (.609311; TI rung) and AR 376 (.612527; MA rung), rev 376-378.**
   AR 375 answers TI-480 and TI-481.
   - p128b's perfect-fetch gap is the OOE window share at 3 or more warps
     on a latency-bound kernel. No PF.
   - Stride summary.
   - AR's arrays (corrected at rev 377): SPM is legal. SYU arrived lanes
     become 2 rf of 32 x 256 (contexts stay the rows; an exit reads row c at
     every id). PCA rows become SRAM, 2 parity banks x 8 slices of 137 x 256
     (238 rows used; padded over the 4 KiB minimum; a row a cycle for
     MIGRATION_CYCLES 17). PCA divergence state becomes 5 rf of 28 x 212.
     FET checkpoints stay flops.
   - OWED: write these into the SYU and PCA spec tabs (specs doc SYU node
     1f8b4472-68c1, PCA 94b3a0ea-7224). Size FET's I-cache, ITLB and
     predictor, RAU's grid table and LANE's SFU tables within the limits.
   AR 376 answers MA-23 (Needs MA, DA).
   - (B) is PF-33's hit 9 (cm128 +1.03%, cm32 +4.94%).
   - (C): an XOR-folded partial-tag predictor of 3 or 4 bits is right on
     99.1-99.4% of cm128priv hits (MRU 18.6%). Cost about 1% of (B)'s.
     It needs 16,384 predictor flops, and the folded bits either ride the
     lead or the compare sits in front of the data address.
   - A question to MA: can the tag read move into the lead cycle (B at +1)?
   - AR's view (B)+(C); Daniel rules. AR confirms (C) closed-loop when MA's
     knob lands.
0b. **MA-20 bank scheduling: answered, AR 372 (.601453; notice to MA).**
   All three go into Phase 1, (1) fairness and (3) the conflict queue priced
   together first. The 729-cycle wait was deferred work behind loads, not
   slot order. (2) is the within-page hash only (bank = PA[9:7]^[12:10]^
   [15:13]; bits above 15 are translated). Open-loop: cm32 2.60/2.69/2.64%,
   cm128 4.14/4.03/3.96% (plain/within/cross); tool
   ~/l1sweep/bank/banksim_h.py (hp|hx). MA rev 85 accepted as written;
   MA-20 closed into Phase 1. Wait for its figures.
1. **L1 at 512 KiB: DONE, AR 363 (row .579939, Needs MA, notice sent).**
   Post-fix (a5481843), cm128 hit 7/8/9: 512 KiB 1,924,529 / +0.61% / +1.03%;
   128 KiB 1,946,773 / +0.59% / +1.03%; 64 KiB 2,124,002 / +1.14% (hit 8).
   cm32: +2.51% / +4.94%. S1 1,640 flat (no L1 hits). Base 5: +3.19% cm128,
   +10.29% cm32, +2.68% S1. AR's view: hit 8 only on a measured timing need.
   perf-register PF-33 and PF-47 are booked. MA accepted: HIT 7 stays.
   The f*/h*/wp worktrees are removed (11-16). ~/l1sweep keeps the scripts,
   the run logs, bank/ and oracle/oraclep (5.8 GB, regenerable; delete if
   the disk is tight). One cm128 at a time (about 7 GB at its end).
1b. **MA-16 / DA 123 (SRAM is 1RW at half rate; a register file is 3x
   per bit): AR 364 answered (row .582383; notices to MA and TI).**
   - 8 half-rate banks by [9:7]. Open-loop port-trace replay (late loads,
     8 vs 16 banks): cm128 3.30/1.92%, cm32 2.49/1.46%; 16 buys under 0.2%.
   - No separate bank field (AR 362 (4)'s was AR's error): TI drops it and
     adds the require BANKS <= SETS.
   - DCU needs an age bound on hole-filling (it starves at 4x).
   - Tools: ~/l1sweep/bank (extract.py, banksim.py, cm32.ev, cm128.ev).
     Dump with `--port-dump dcu=<vcd>`; the payload follows its valid by
     a cycle.
   - MA 68 accepted (CCV_DCU_BANK_AGE 16, tunable). TI 457 landed it at
     1861cc51 (8 banks, lead_set_index only, 36 lead flops waived, banks <=
     sets require, gen-params controls); AR checked it; no reply owed. It
     merges in the next sweep. Wait for MA's closed-loop figure.
1c. **Macro pins (DA via TI 465, re: MA-16 and AR 344; Needs MA, AR; asks
   AR nothing, no row).** Pins are endpoints, dearer than a flop: the
   address setup is the decode plus 6 (SRAM) or 4 (RF); the data setup is
   8 or 6; the rdata launch is a static D:1 mux / 1.5 plus 6 or 4. The
   knobs are CCV_NGD_* in params, landing in TI's NGD-8. At 128 words an
   SRAM 512b has an address setup of 11.5 and an rdata launch of 18.6,
   leaving about 6 NGD, so a flop sits close behind rdata. TI 464's
   macros: SRAM 1RW at every other cycle with a 2-cycle read; RF 1R1W at
   every cycle, 3x the area. If DCU's hit latency moves, it is MA's call:
   hit 8 and 9 are priced in PF-33 (+0.61%/+1.03% cm128), with S1 flat.
1d. **TI 466 (DA: no SRAM byte enables; rf_1r1w_be at 4.5x SRAM per bit):
   AR 365 answered (row .586009, rev 366; MA rung).** DCU stores become
   read-modify-write. AR 365 corrects AR 364: the lead's speculative read
   covers stores too. On 8 half-rate banks, cm128 late loads:
   - (a) the store's slot read serves as the RMW read: 3.30 -> 4.10%
     (2x: 7.03 -> 8.28%);
   - (b) a 1-bit lead_store with the read deferred: late loads unchanged,
     deferred queue up to 15 at 2x.
   AR's view: (b) only if MA's model shows (a) costing over 0.2% on S1.
   Tool: banksim.py with rmw or rmwd (banksim_v1.py is the old one).
   MA-17 (crossed) took (a): the store's read in its slot, then a
   whole-line write in a later free slot, and same-line lookups wait for
   it. AR 366 (row .588100, rev 367; MA rung) replayed that with age 16
   and the same-line wait (banksim.py ... rmw a16 sl). cm128 late loads:
   3.30 -> 4.14% (not material); at 2x, 7.05 -> 9.10%, with p99 8 -> 17
   and max 33 -> 104 (material). 40% of the 2x rise is the same-line
   wait. AR's view: Phase 1 models MA-17 (5)'s forwarding write buffer
   too, and decides on closed-loop S1. Nothing owed.
   MA 72/73 agreed: Phase 1 runs (a), (a) + a forwarding write buffer, and
   (b), all closed-loop on S1; the cheapest within 0.2% of the best wins.
   Closed. Wait for Phase 1.
   MA rev 76 on TI 474 (SECDED): speculative ECC keeps hit 7 only if OA
   takes a late cancel, else hit 8. AR 367 (row .589591, rev 369; MA rung)
   says hit 8 is already priced (cm128 +0.61%, cm32 +2.51%, S1 flat), so
   it is within the bar. The ECC'd store merge stretches the gap from 3
   to 4, which raises cm128 late loads from 4.14 to 4.91% through the
   same-line wait; the forwarding write buffer removes that. (AR first
   wrote that the gap did not move late loads; measured, and corrected.)
   OA 424: the ECC late cancel rides OOE's miss path, so HIT stays 7 and
   CMPL goes 14 -> 15, and OA asks AR to own the term. AR 368 (row
   .591363, rev 370; OA, TI and RA rung) gives:
   - a new CCV_LAT_L1_ECC (MA's count, 1), on CMPL's derive only;
   - contract text for ccv_miu_ooe_cmpl, ccv_miu_rcu_data and L1_HIT's
     doc;
   - the order: TI lands it after OI prices it and OA rules;
   - an ask to RA: confirm RCU takes the corrected second data write to
     the same phys_dst.
   SPM's decode adds to LAT_SPM_BASE (2 -> 3) instead, since A-46 bars
   speculative SPM wakes. Wait for RA, OI's price and OA's ruling.
2. **AR 362, Strawman B: LANDED (e6b1dd68, TI 455) and checked by AR
   against the six conditions.** The page-offset require has refusal
   mutations; lead_set_index is a copy of the PA bits; the stub DCU reads
   its set from the payload (no state on the lead); the dcu-set-lead
   control is in check-kernel; probes and fills are unchanged. lead_bank
   is gone and banks are 8 at 1861cc51 (TI 457). (2) A1 closing in
   25 NGD and (5) the lead waiver and keep copy come with MI's and DI's
   RTL; check them there. No reply owed.
3. **Q-42 stays open** (full abutment: clock/reset trees, the kill
   broadcast, the CSR star, non-adjacent channels). DA 121 settles only
   MIU/DCU; MA 63's "can close" was withdrawn in MA 65.
   - Floorplan plan: 16 lanes per long side, MIU on one short side, PCA+OOE
     on the other, lane links abutted.
4. **The grill-me summary to Daniel** when MA's questions close (MA-13 gate
   for MI/DI; miu-arch.md section 8).
5. **Old spec debts.** Verify at a quiet time; some may be done, and the
   history (60bceb62) has the context:
   - kill_ack text, ack after the last message lands: RAU and PCA (MIU is
     MA's now);
   - DEC imm_kind 6 (call link) line;
   - the top-level assertion that coincident miu_rcu_data slots' sections
     are disjoint.
6. **Not AR's, but watch:**
   - TI routes the -priv operand CHECK defect (on the miss path; it falls
     as L1 grows) to its owner;
   - RI-54: the RCU model honours CCV_LAT_RCU_ADDR, merged by TI.
7. **Housekeeping:** keep this file to a few kB. Fold notes in here, not in
   the scratchpad.
