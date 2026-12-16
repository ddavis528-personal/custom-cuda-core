# AR history (append only; moved word for word from AR.md, 2026-12-15)

## The old front page header

# AR handoff (top-level architect)

Updated 2026-11-28 (trimmed from 65 KB; the full history before the trim is
`git show 60bceb62:.claude/handoff/AR.md`, and the register is the record).
Keep this current at every task's end. CLAUDE.md holds the repo's rules; this
file holds AR's.

## Register state items, 11-18 to 12-06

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
