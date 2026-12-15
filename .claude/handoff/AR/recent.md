# AR recent state, 12-11 to 12-15 (moved word for word from AR.md, 2026-12-15)

- **12-15, Daniel (DA rev 146, .150059): "If TI need the CSR map then make it the priority. 24 flops is OK for the host completion interrupt, even if they must be ungated".**
  PF-66 decided (perf-register row and detail). AR 519 (.840557, Needs TI, IN):
  CSR map is AR's first priority; AR drafts it in the CRU spec tab, TI owns the
  source of truth and generator; asked TI the first CSRs, where the map lives,
  the idle rule; IN a cg-waiver if PF-66 exceeds CRU's allowance. Notices sent.
- **12-15, Daniel (DA rev 147, .150622): AR's window 150k -> 250k** (handoff
  tiered). Set in .claude/compact-windows.json; takes effect when
  setup-session-home.py reruns (needs Daniel's approval) or `/autocompact 250000`.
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
- 12-15: SWEEP-8 follow-through closed: daily trigger deleted (Daniel approved), AR 514 answers IN-38.
- 12-15: Daniel asked about spin-wait power and interrupts, then decided
  (DA rev 145, row .149275): build the timed wait (PF-63) and MWAIT-style
  monitor (PF-64) now, with the CRU cycle counter (PF-65); PF-66 (host
  completion interrupt) open for TI to price; PF-67 (hardware spin
  detection) and PF-68 (CPU-style traps, timer preemption) on the register,
  deferred, for general-purpose code. AR 515 (.836803) asks IS (opcodes),
  OA (FET park/wake, demotion under OA rev 261), MA (monitor placement and
  store-compare price), WA (RAU demote/restore of a waiting warp) and TI
  (wake channel, counter tick, ops.json rows, Q-59 CSRs, PF-66 price);
  notices sent to all five.
- 12-15, AR 516 (.837626, rev 516): ruled on WA rev 168 (re:AR 515).
  Accepted WA's wait-trigger kind (demote only while the ready order is
  non-empty; P applies, barrier and fallback exempt). Wake sources by
  owner: per-context deadline beside the CRU counter (TI, AR's CRU tab),
  per-context monitor in DCU (MA), SYU's ready unchanged; each its own RAU
  receiver, ORed inside RAU; the same wake releases a resident warp at FET.
  Lost monitor tracking wakes; MWAIT may carry a deadline. Duration is a
  hint; early/spurious return legal. Notices to WA, OA, MA, TI, IS.
- 12-15, AR 517 (.838819, rev 517): accepted TI-797's wait path. SYU is
  FET's one release unit (ccv_syu_fet_rel); OOE reports retired timed and
  monitored waits to SYU as two new retire-report kinds; the warp parks at
  FET and a demotion rewinds to the wait. ccv_syu_cru_wait {ctx, absolute
  %clock deadline, 0 cancels} replaces ccv_ooe_cru_wait; wakes are
  ccv_cru_syu_twake and ccv_dcu_syu_mwake; SYU keeps a per-warp
  wake-pending bit; RAU keeps its own receivers, ORed (WA 169-171).
  CCV_DEMOTION_THRESHOLD_WAIT 128, CCV_RAU_WAKE_LEAD 40. Accepted MA's
  dcu_mon (MA 553-554: 32 entries, 448 flops, ~3.5k XNOR, ~9 NGD, +0 store
  latency, spurious wakes legal, arm = load with ARM attr). TI-794's CSRs
  (COUNTER_LO/HI, GLOBALTIMER_BASE, TICK_LOG2) join Q-59; PF-66 priced at
  ~24 flops, CRU only, for Daniel. Needs OA (trigger kind, S1) and IS
  (opcodes, arming load, deadline form); notices sent. perf-register
  PF-63..66 updated.
- 12-15: OA 665-666 (rev 667) answered AR 516/517, no dispute: trigger
  kind WAIT apart from BARRIER, wait bit a warp in OOE, resume PC = the
  wait's own PC, S1 0 structural; waiting-kernel price from OI's run once
  IS answers. Nothing asked of AR; no reply row. perf-register PF-63 updated.

- 12-15, SW route (TI-788, TI-790, TI-793): AR 518 (.839861, rev 518) answers all three, asking nothing; no notice. AR 392 (4) stays open until the CSR map (Q-59).
