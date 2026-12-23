# SYU implementation: handoff to the SYU implementation session (SI)

SA, the SYU architect, wrote this on 2026-12-17 for the session that builds
the SYU, the barrier and wait unit. Daniel named SA that day (DA tab, the
row of 2026-12-17). This file is SI's first read and its standing reference
for who owns what. It points at the spec rather than restating it. Where the
two disagree, the spec wins: raise the disagreement as a row.

**Status.** The SYU tab of the per-block specs is at model depth, rev 179,
pinned as [`design-snapshots/syu-spec.md`](design-snapshots/syu-spec.md).
It folds:

- AR's review of SA's first pass (SA-14, AR 558);
- four grilling rounds with AR, OA, OI, WA, MA, IS, CP and TI (SA-15 to
  SA-27, all agreed; `.claude/handoff/SA/grilling.md` has the index).

The tab covers:

- S1, the pipeline;
- S2, the state;
- S3 to S6, reports by kind, completion, the check set and answers;
- S7, alloc ops;
- S8, wakes;
- S9, the kill;
- S10, clock gating;
- S11, where NGD bites;
- S12, what the model holds and counts;
- S13, M0;
- S5a, SA's rulings on SI-1's model choices (rev 97). Rev 99: (h) is
  O-102 (an init at or below the arrivals made completes with all, carrying
  none; the carry interim is withdrawn, and syu_initover's mismatch is the
  known item O-102 (pin) until TI's pin carries CP's ccv-sim); (j) rules
  SI-3: D holds every report of a slot while its check set is non-empty.

The contract history at the end of the tab is the record of why.

**The model comes first**, as for every block. It must cover every important
event, and it may evolve as the RTL uncovers timing limits. SA's Phase 2
(module partition, stage tables, port budgets) follows the model's first
figures.

Paths under sim/syu/, rtl/syu/ and test/syu/ are written plain, not as code,
until they exist.

---

## 1. Who SI is, and what it owns

- **SI = SYU implementation.** It mints `SI-n` in its own register tab and
  writes nowhere else in the register
  (https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5). SA created the SI tab
  (body node 9785b528-4b5f) and the roster entry `SI` with that node id.
- **SI owns:**
  - the SYU's cycle-accurate C++ model, sim/syu/, behind the swap boundary,
    and its lock-step with the RTL;
  - the SYU's RTL, rtl/syu/, once SA's Phase 2 gives its partition;
  - its units, benches and fixtures, test/syu/;
  - the directed kernels of S12 once TI has written them (SA-23), and their
    bins and controls;
  - every assertion, bin and negative control in S12, and the never-happens
    checks of S13;
  - its `<module>.ngd.json` files, whose numbers are SA's.
- **SI does not own:**
  - **The architecture**, which is SA's. A change is an `SI-n` row with SA
    in Needs.
  - **The schema, the parameters, `params/ops.json`, the generators, `rtl/top/`
    and the SYU stub**, which are TI's. A change is an `SI-n` row with TI
    in Needs.
  - **The gate and an SYU gate section**, which are IN's (IN-81).
  - **The other end of each channel:**
    - OOE's retire reports and held mark: OA and OI;
    - FET's parking and converged hold: FA;
    - RAU's alloc ops, readiness use and kill: WA and WI;
    - CRU's timer and twake: AR;
    - DCU's monitor and mwake: MA and DI.
  - **The RF macro** `ccv_common_rf_1r1w`, TI's common library, which SYU
    instantiates twice.

## 2. Sources of truth, in order of authority

| What | Where |
|---|---|
| Ports, fields, widths | [`schema/interfaces.json`](../schema/interfaces.json); [`payload-spec.md`](payload-spec.md): `ccv_ooe_syu_bar` (112 bits a slot), `ccv_rau_syu_alloc` (58), `ccv_syu_ooe_rel` (5), `ccv_syu_fet_rel` (37), `ccv_syu_rau_ready` (5), `ccv_syu_cru_wait` (37), the `cru_twake_*` and `dcu_mwake_*` sidebands, kill, CSR, wake |
| Sizes and latencies | [`params/ccv_params.json`](../params/ccv_params.json): `CCV_BARRIER_ENTRIES` (64), `CCV_SYU_KILL_ACK_BOUND` (8), `CCV_CREDIT_DEPTH` (4, the op queue's depth, SA-20 (d)), `CCV_WAKE_LAT` (4), `CCV_MWAIT_BOUND` (65,536, preliminary), `CCV_W_WAIT_COUNT`, `CCV_LAT_SYU_SLOT_SLACK` (2) |
| **The SYU spec** | *CCV per-block architecture specs*, SYU tab: https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35 ([`design-snapshots/syu-spec.md`](design-snapshots/syu-spec.md)). The live doc wins |
| The ISA's barrier and wait rules | ISA v1.9 in the pinned compiler snapshot: the default and count rules, wait.phase, O-74 (init), O-97 (timed and monitored waits), O-99 (a never-arrived bar.wait passes at once) |
| The oracle | ccv-sim 040a255, which equals 22aaece for barriers (CP-107); O-99 in release 3b64540; `-bar-epochs FILE` in CP's next release (CP-108 (3)) |
| Why each decision is what it is | the SA tab of the register (SA-1 to SA-27 and their responses), with AR 558 to 566 in the AR tab, and Daniel's rulings in the DA tab (S1 bar: revs 114-115) |
| The kill and wake rule | the Common tab of the per-block specs |
| RAU's side of the alloc ops and the kill | the RAU tab ([`design-snapshots/rau-spec.md`](design-snapshots/rau-spec.md)) and [`rau-impl.md`](rau-impl.md) |
| Coding rules | [`rtl-coding-style.md`](rtl-coding-style.md) and CLAUDE.md |

## 3. Reading order (the first day)

1. **This file.**
2. **The SYU tab**, all of it:
   - Scope and ports, and Payloads;
   - S0 to S13;
   - the contract history.

   S1 (the R to A pipeline, the W forward, answers at R+5) and S2 (the
   state) are what the model transcribes.
3. **The SA tab's rows** SA-14 to SA-27 with their responses. They say why
   each cycle is where it is.
4. **The SYU stub, `class Syu` in `sim/skel/kernel.cpp`.** It is your head
   start, and its timing is not the spec's. It answers at once, and M0's
   cycle delta is measured against it.
5. **ccv-sim's barrier code** in the pinned compiler (Interp.cpp:
   `retireIfComplete`, the arrive's carry into the next phase,
   `initBarrier`). It is the oracle's view, not SYU's structure.

## 4. Where the code goes

- **The model:** sim/syu/. TI adds a `makeSyu` hook in
  `sim/skel/kernel.cpp` with `CCV_SYU_IMPL` (TI-859, SA-24).
  `CCV_SYU_IMPL=stub` keeps the stub selectable in both hosts, and the stub
  stays the default until the model passes M0. The rest of the wiring:
  - the model is listed in `sim/skel/blocks.list`;
  - unit tests run in a job TI wires;
  - IN maps sim/syu/ in `tools/gate-scope.py` (IN-81).
- **RTL: none yet.** SA's Phase 2 gives the partition and port budgets. S11
  says where NGD bites first:
  - C's completion check, an AND over a CTA's contexts' covered bits;
  - the find-first answer sends;
  - the per-lane wait match in X.
- **The arrays are macros,** never flop arrays: two `ccv_common_rf_1r1w`
  of 32 x 256, A0 for ids 0 to 7 and A1 for ids 8 to 15 (AR 375). Model
  them by their ports. Everything else in S2 is flops, named as S2 names
  them, so the RTL is a transcription:
  - row-valid;
  - covered;
  - context;
  - per-lane wait, 7,168 flops: they stay flops because C reads all of a
    CTA's contexts in one cycle (AR 558);
  - pending;
  - barrier entry;
  - CTA slot;
  - check set;
  - pipeline.

  That is about 13,420 flops. Area is reported in RF-bit units, a flop =
  3 RF bits (AR 565): 56,644 in all.

## 5. The model, and how the RTL is verified against it

**Cycle-accurate** in how it drives its interfaces and when the interesting
events happen (S13). The model must get these right:

- **One report and one op a cycle,** in one ordered stream. An alloc op
  queues behind reports, and a report goes first at a tie (AR 561, SA-19).
  The op queue is the alloc receiver's `CCV_CREDIT_DEPTH` = 4 credit
  entries, and RAU waits on credit (SA-20 (d)).
- **Answers at R+5,** with the W forward and M's same-row forwards (S1,
  AR 558 H1, H2).
- **Counted barriers:** one phase a cycle, holding R for up to 31 cycles
  under n = 1 (AR 564). Count the hold in `syu_d_hold` by cause.
  `stall.bar_credit` per slot is OOE's view of the hold, and
  `stall.syu_alloc_credit` is WI's.
- **The rules SI is most likely to get wrong**, each settled:
  - a never-arrived bar.wait passes at once (O-99);
  - init applies at once over arrived and parked lanes (O-74);
  - exits count for nothing under a count, and every arrival counts;
  - wait.phase is level-sensitive, modulo 2;
  - an mwake sets wake-pending regardless of arm (SA-26);
  - early nanowait and mwait returns are legal (SA-27);
  - ids 16 to 63 fault at decode, so SYU asserts every id is below 16.
- **The kill (S9):**
  - whole CTAs only, asserted, ignoring mask bits for contexts SYU holds
    nothing for (a machine check's all-ones mask);
  - it squashes reports and pending, never the op queue;
  - an op 2 or op 3 after the kill is a binned no-op;
  - an op 1 for a context that was FREE at the kill may arrive after the
    ack, and is applied;
  - the ack comes within `CCV_SYU_KILL_ACK_BOUND` = 8.
- **CRU's 0 rules** (AR 559, 560): no 0 at a kill; op 1's 0 clears a killed
  context's deadline; CRU takes one wait a cycle, and twake comes at
  max(c,1)+1.
- **Clock gating (S10):** the twake and mwake masks are ungated and
  accumulate. Report the idle fraction.

**Oracle checks (S12, SA-22).** Nothing per wait is checked against the
oracle. Three checks stand instead:

1. At kernel end, completions per (CTA, id) equal `barriers_end`, which
   gen-oracle builds from ccv-sim's `-bar-epochs`.
2. SYU's own assertions hold, including the per-wait rule for the default
   case, k-th wait released by completion k (CP-108 (4)).
3. OOE's data compare finds no mismatch across a barrier.

**Bins and controls:** S12's list. The kept controls are bar-own-warp,
bar-no-exit and bar-full-last. Eleven new ones run from count-no-split to
C-clear-erases-overflow. Every bin is reached by a kernel or by directed
stimulus at M0, and every control must fail. Never weaken a control to get
green.

**Verification, in order:**

1. **The model at M0:** every kernel on both hosts against the oracle, with
   the RAU stub and then with WI's RAU model (Phase 1a).
2. **Module benches.**
3. **Block lock-step** at the ports and events.
4. **SV-hosted equivalence.**

SYU is the strategy's first formal target (section 7). S12's properties
become SVA once the RTL exists.

## 6. Build order and exit criteria

| Phase | Build | Exit, and who reads the row |
|---|---|---|
| 0, setup | section 8 | roster, session home, handoff; check that TI-859's batch has landed (`makeSyu`, `CCV_SYU_IMPL`, `barriers_end`, the directed kernels), and raise an `SI-n` row only for what it lacks |
| 1, the model (M0) | sim/syu/ at SYU's ports, cycle-accurate to S1, S2's state as named flops and arrays | S13's five conditions: (1) every kernel and control passes on both hosts, every S12 bin is reached and every S12 control fails; (2) every never-happens check and unit test passes, each with an injecting control that fails; (3) S1, cm32 and cm128 cycles reported against the stub under Daniel's 0.2% bar (a delta over it goes to AR with a PF row); (4) area in one unit; (5) Phase 1a. Reported too: report-to-answer latency, the release tail, `syu_d_hold` by cause and pending peaks. TI flips `makeSyu`'s default. **SA reads it** |
| 1a, with WI's model | both models in place | every kernel and control passes with both |
| M0 addendum | kinds 6 (arm) and 7 (init) | their kernels (`syu_initover` among them), bins and controls, once TI-802 part B lands |
| 2 onward, the RTL | each module SA's Phase 2 lands (S14: the partition and timing; S15: `syu_ctx`, the first module; re:SI-8). First the model changes P1 to P3, with M0 rerun and the deltas reported | per module, a bench against the model, then check-cg and check-ngd at SA's budgets; then the block, lock-stepped in the SV top. **SA reads it** |

## 7. What SI waits on

| Item | Owner | Row | Meanwhile |
|---|---|---|---|
| `makeSyu`, `CCV_SYU_IMPL`, blocks.list, the home sim/syu | TI | TI-859, SA-24, SA-28; TI-872 | done on TI's branch ti-fa24 (backup `gate-scratch/TI-main` d4723bc7a), landing with its gated push: `CCV_SYU_IMPL=model` or `stub` (the default); the model defines `makeSyuModel(int, Kernel &)`, weak until SI lists its sim/syu files in `sim/skel/blocks.list`; sim/syu/README.md states the contract. Merge it once it reaches a SWEEP |
| The compiler pin at 40b24d4 (`-bar-epochs`, CP's three hand kernels) and gen-oracle's `barriers_end` | TI | TI-872 | on the same branch (158b1a115) |
| `bar_kind` 6 and 7 with `init_count`, the ops.json rows, BAR_INIT | TI, TI-802 part B; first OI's decode of serial codes 8 (MONITOR) and 9 (BAR_INIT), a 4-bit serial with its top bit at `sched_attr` bit 21 | SA-4, SA-10; TI-862 (9) | M0 on kinds 0 to 5 |
| The seven directed kernels of S12: `syu_barcount1`, `syu_initover`, `syu_barphase`, `syu_neverarrived`, `syu_partexit`, `syu_demote`, `syu_kill` | TI, in its SYU batch, with CP's hand .s for (1), (2) and (5), released in compiler 40b24d4 (CP-113; TI-862 (3)) and CP's barphase, barwait-unarrived, m0bar16 and m0bar1024 added (TI-862 (10)) | SA-23, CP-108 (5), TI-861 (8) | the released compiled kernels (cta-reduce-128, transpose-128, sgemm-128, m0bar16, m0bar1024, spinwarp) and CP's barphase and barwait-unarrived |
| Directed-kernel status (TI-872) | TI, OI | TI-872, TI-873 | syu_barcount1, syu_initover, syu_partexit and syu_barphase wait on the BAR_INIT and bar.wait.phase rows, behind OI's serial bit 21 (TI-862 (9)). syu_neverarrived is written, and the stub passes it with bin `bar_wait_unarrived` and control `syu-wait-unarrived-parks`, but it waits on OI: the OOE model trips its held-wait bound (r = 2) on it (TI-873). syu_demote and syu_kill are TI's to write |
| The split-phase kernel | CP | re:SA-1 | — |
| The SYU gate paths | IN | IN-81 | — |
| Kinds 4 to 7 sent by the OOE model | OA, OI | SA-16 | the stub OOE's reports |
| `timed_only` and the timed-lane rewind | FA | FA-13, FA-14 | the tab's assumption |
| CRU's lead sideband to RAU | TI | SA-5, AR 537 | SYU never sees it |
| SA's Phase 2 | SA | — | the model |

## 8. Getting the session set up (first hour)

1. **Roster.** Write your session id into `docs/register/roster.json`, entry
   `SI` (SA added it with your tab's node id, 9785b528-4b5f), in a commit of
   its own.
2. **Session home.** Run the `session-home` skill, which needs Daniel's
   approval. Check it with `tools/setup-session-home.py --check`.
3. **Handoff.** Create `.claude/handoff/SI.md` (`.claude/handoff/README.md`
   gives the shape), and keep it current at every task's end.
4. **Register.** Read the Conventions tab and the register skill. Search
   every tab for `SI` in Needs. Keep no daily task. You wake on a notice,
   and at session start you sweep from your bookmarks through
   `register-reader`.
5. **Toolchain.** In a fresh container, run `./tools/setup-toolchain.sh`.
   Then read CLAUDE.md's "The gate" and the gate skill.
6. **Branch.** Work on the branch your session was given. Merge commits
   only, never a rebase or a force-push. Merge the newest SWEEP-n source
   before every push. Push only with `tools/gate-push.sh`, followed by
   `tools/gate-wait.sh`.

## 9. Working beside the others

- **SA** answers every architecture question and reviews each phase's exit
  row.
- **WI** builds the RAU beside you. The alloc ops, readiness and kill meet
  at `ccv_rau_syu_alloc` and `ccv_syu_rau_ready`. Each model passes against
  the other's stub first, then Phase 1a.
- **OI** sends the reports, and FA's FET parks the waits. Ask OA or FA what
  is sent, and OI when its model sends it.
- **TI** applies schema, parameter, stub and kernel changes, and merges
  your named commits. **IN** owns the gate section.
- **CP** owns the oracle and the compiled kernels.
- **Daniel** starts this session and reads the DA-tagged rows.
