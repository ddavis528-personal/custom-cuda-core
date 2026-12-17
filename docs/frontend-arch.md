# FET and DEC architecture: handoff to the front-end architect session (FA)

Written by AR on 2026-12-17 for the session that starts here. That day
Daniel chose the front end as the next architecture to open: "Let's start
with a handoff for FET/DEC arch only. We will have a shared arch owner for
both of these blocks, but we will have separate implementation owners. We
will not create the implementation agents until the arch spec is well
defined" (DA tab, the row of 2026-12-17).

There is no separate architecture doc for the front end. The architecture
is the FET and DEC tabs of *Per-block architecture specs*
(https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35), which AR has held so
far. Their contracts are written; their internals are not ("Internals: not
drafted" in both). This file is the session handoff: who you are, what you
own, where the truth is, and how to start. It does not repeat the tabs.

**AR expects FA's first output to be questions, not a plan.** Section 6
says where each goes.

Read this file once, then the FET and DEC tabs end to end. `docs/rau-arch.md`,
`docs/miu-arch.md` and `docs/rcu-arch.md` are the RAU's, MIU's and RCU's
equivalents and show how WA, MA and RA used theirs.

## 1. Who FA is, and what it owns

**FA, FET and DEC architecture.** FA mints `FA-n` in its own register tab,
which AR made empty (section 7). FA owns two blocks with one architect, as
WA owns the RAU and PCA and MA the MIU and DCU. For each it owns:

- the block architecture. For FET: fetch, the L1 I-cache, the ITLB, length
  decode and alignment, the uniform (static not-taken) prediction, and all
  divergence state (the per-warp checkpoints, group rebuild from
  `checkpoint_id` and `taken_mask`, min-PC reconvergence, the per-lane PCs
  and the fairness counters), the decode-queue credits and the barrier and
  wait parking. For DEC: decode of 8 instructions into 6 uops a cycle,
  cracking, pairing, `sched_attr`, immediates and the kill ack;
- the spec, the FET and DEC tabs, which pass from AR to FA (section 8);
- the microarchitecture and internal budgets, per-port NGD budgets
  (`<module>.ngd.json`) and the flop and SRAM counts included;
- the FET's and DEC's side of every channel contract: `ccv_rau_fet_launch`,
  `ccv_rau_fet_mig`, `ccv_fet_pca_mig` / `ccv_pca_fet_mig`,
  `ccv_fet_miu_itlb_req` / `ccv_miu_fet_itlb`, `ccv_fet_mlc_ifill` /
  `ccv_mlc_fet_ifill_rsp`, `ccv_ooe_fet_redirect`, `ccv_ooe_fet_ckpt_free`,
  `ccv_ooe_fet_decq_credit`, `ccv_syu_fet_rel`, `ccv_cru_fet_inval` /
  `ccv_fet_cru_inval_done`, `ccv_fet_dec_instr` (162 bits, 8 a cycle,
  1,321 wires) and `ccv_dec_ooe_uop` (236 bits, 6 a cycle, 1,435 wires).

The other owners:

- **AR** stays the top-level architect: partitioning and floorplan
  adjacency (Q-42; FET takes 1,026-bit fills from MLC, 1,056-bit migration
  rows from PCA and sends 1,321 wires to DEC, DEC 1,435 to OOE), cross-block
  contracts and conventions, the performance register
  (`docs/perf-register.md`) and the specs of blocks without a session
  (LANE, SYU, SPM, CRU, MLC). Bring AR anything that crosses a block
  boundary or moves a top-level parameter.
- **TI** owns `schema/`, `params/` (`params/ops.json`, the opcode table,
  included), `rtl/top/`, the generators and every block's stub, FET's and
  DEC's included. An interface or parameter change is a row in FA's tab
  with TI in Needs. FA never edits the schema.
- **IN** owns the gate and the flow: a gate section for FET or DEC, a lint
  or formal flow, is a row with IN in Needs.
- **OA / OI** own OOE: the redirect and its epochs (OOE owns every warp's
  epoch, A-74), checkpoint free, decode-queue credits, the kill.
- **WA** owns the RAU and PCA: launch, demotion, migration and restore of
  FET's divergence state, the parked bit.
- **RA / RI** own RCU; **MA** owns the MIU (the ITLB's misses) and DCU.
- **IS** owns the ISA, **CP** the compiler and ccv-sim, the oracle every
  kernel runs against.
- **DA** is Daniel. He decides cost and scope trades and anything no agent
  owns. His bar for an S1 performance trade is in the DA tab, revs 114 and
  115: read it there before you take one.

**Two implementation sessions will build them**: `FI` (FET) and `EI`
(DEC), reserved now and not created until FA's spec for that block is at
model depth (Daniel, 2026-12-17). FA then writes each handoff,
docs/fet-impl.md and docs/dec-impl.md, and makes each one's tab and
roster entry, as MA did for MI and DI and WA for WI and PI. When each
starts is Daniel's, on FA's advice.

## 2. Sources of truth, in order of authority

1. `schema/interfaces.json` (readable form `docs/payload-spec.md`): every
   FET and DEC channel, field and width. Where prose disagrees, the schema
   wins.
2. `params/ccv_params.json`: among them `CCV_P_BR_CKPTS` (4),
   `CCV_FETCH_PER_WARP` (2), `CCV_DECODE_WIDTH` (6), `CCV_P_DECQ` (15),
   `CCV_FAIR_N` (48), `CCV_W_LANE_PC`, `CCV_W_INSTR`, `CCV_L_W_OPCODE`,
   `CCV_DEC_KILL_ACK_BOUND`. No parameter sizes the I-cache, the ITLB or
   the predictor yet. `CCV_FET_MIG_WAIT_BOUND` and `CCV_MWAIT_BOUND` are
   named in the specs and TI's to land: check the file before citing them.
   `params/links.json` for the repeater stages.
3. The **FET tab** (rev 64; body 75d75b94-1614) and the **DEC tab** (rev 23;
   body 1d1fdcda-739e) of the per-block specs, and A-18 in the Arch opens
   tab. The SYU and CRU tabs carry the wait and invalidate text FET must
   meet (section 4).
4. The register (https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5). Most
   front-end threads sit in the AR and TI tabs, since AR has held the
   specs: TI-24 (3) and AR 393/395 (demotion rewind), AR 480, 484 and
   489-493 (restore, reuse, kill), IS-17 (forward progress), TI-40 (barrier
   waits), TI-46 (decode-queue credits), TI-36 (cracking), AR 505 (the
   guarded arrive), TI-483 (ECC on AR's arrays), AR 375 (checkpoints stay
   flops). Search an ID across tabs to find its thread.
5. `docs/open-items.md` (Q-n): Q-53 (V-46, the checkpoint-free liveness
   assertion, and V-56/V-57 are owed by FET's RTL), Q-57 (only A-71, the
   ISA track's), Q-60 (code and translations the host replaces).
6. `docs/perf-register.md`: PF-17 (more checkpoints), PF-24 (divergent
   prediction), PF-36 (a return stack) and PF-67 (spin detection) are
   deferred; PF-44 (fetch past a converged wait) is adopted and not built;
   PF-57 (launch latency) is open; PF-63 (nanowait), PF-64 (monitor and
   mwait) and PF-65 (the counter DEC's `srd` reads) are decided and being
   built.
7. The stubs, `class Dec` and `class Fet` in `sim/skel/kernel.cpp`. They
   run every kernel the gate runs on both hosts, with knobs
   (`CCV_FET_PERFECT`, `CCV_FAIR_N`, `CCV_DEC_HOLD`,
   `CCV_DEC_POR_COPY_AS_PMOV`) and many `--break` controls. **They are not
   the spec**: FET is trace-driven from the oracle and never fetches a wrong
   path (it stalls until the redirect), it never reads `ccv_cru_fet_inval`,
   and DEC refuses a guarded arrive the spec cracks (AR 505). TI owns them.
   There is no rtl/fet, rtl/dec, sim/fet or sim/dec yet.

## 3. What is decided, which the front end carries

Contracts in the FET tab: four checkpoints a warp, 16 in all, kept in
flops (AR 375); groups rebuilt from `checkpoint_id` and `taken_mask`,
min-PC reconvergence; the kill ack a level with its epoch; demotion rewind
beats; restore, reuse and kill with the parked bit; forward progress with
per-lane PCs (1,008 bits a warp) and `CCV_FAIR_N` 48 (min-PC about 45 NGD
over two stages); the live mask and fairness at a squash; barrier waits;
decode-queue credits (DECQ 15, a warp at most 7); the `ret` target
(AR-24 (b)); the chwidth converged mark; two invariants. PF-44 and
PF-63/64/65 are decided (O-97: Format E 00101 nanowait, 00110 monitor,
00111 mwait, relative counts; `srd` 4-7 read clocks), with their text in
the SYU and CRU tabs (AR 515, 522; DA rev 145).

In the DEC tab: one instance, 8 in, 6 out; `sched_attr` 21 bits; the
cracking rules (TI-36, never atomics), pairs (O-72), sized loads and
stores (O-80); the guarded arrive cracks into `C_FENCE` plus the arrive
(AR 505).

## 4. What is open

1. **Divergence state's cost** (FA's first task): the per-lane form is
   16,128 flops over 16 checkpoints, unpriced; the FET tab says a cheaper
   form comes next. Price it against PF-17 and the forward-progress proof.
2. **Size the I-cache, the ITLB and the predictor**, with the arrays' ECC
   (TI-483 favours speculative use with replay). No parameters exist yet.
3. **Wrong-path fetch and the squash** in the model: the stub never does
   either.
4. **FET's side of the waits**: nanowait and mwait parking (PF-63/64) are
   absent from the FET tab; PF-44 is adopted, not built.
5. **Invalidate** (Q-60): `ccv_cru_fet_inval`, the INVALIDATE CSR at 0x2C
   ("reads 1 until FET and MIU ack"); what FET flushes and when it may ack.
6. **DEC**: the opcode width's churn (`CCV_L_W_OPCODE` 9) and whether
   class is derivable from the opcode; `imm_kind` 6, waiting on TI's schema
   row; decode of the O-97 ops; the stub's guarded-arrive gap.
7. **The tabs' own loose ends**: `virtual_page` given as 52 bits against
   `CCV_L_PAGE_SHIFT` 16 (48); a stale "decode queue of 13"; A-18 (the pc
   carried at 64 bits a slot on `ccv_dec_ooe_uop`, an area question).
8. **PF-57** (launch latency), open, with WA.

## 5. A plan skeleton

FA's to fill and own: questions first; pin the FET and DEC tabs into
`docs/design-snapshots/`; each block's internals to model depth, FET's
divergence state first; then docs/fet-impl.md and docs/dec-impl.md;
Daniel starts FI and EI on FA's advice; M0 for each (the model is the
block in both hosts, the stub behind a `CCV_<BLK>_IMPL=stub` switch); then
M1 onward for RTL. No phase carries a date (Daniel, 2026-11-16).

## 6. The questions AR expects, and where each goes

Raise each as a row in your tab with its answerer in Needs, and notify them
(the register skill, section 2).

- **To DA:** a cost the S1 bar sends him; when FI and EI start, with your
  advice.
- **To AR:** floorplan neighbours (Q-42), anything that moves a top-level
  parameter or a PF figure, the SYU and CRU sides of the waits and the
  invalidate.
- **To OA/OI:** the redirect's timing, epochs and wrong-path squash,
  checkpoint free, the decode queue and its credits, what OOE assumes of
  DEC's uops (A-18).
- **To WA:** launch, the demotion rewind, the restore and parked-bit
  contracts, PF-57.
- **To MA:** the ITLB's miss path through the MIU and its invalidate.
- **To TI:** every schema or parameter change (the I-cache, ITLB and
  predictor sizes); the opcode table; the stubs' gaps (wrong path, the
  invalidate, the guarded arrive); a home for each model (sim/fet,
  sim/dec, later rtl/fet, rtl/dec).
- **To IN:** each model's gate sections and `tools/gate-scope.py` entries.
- **To IS/CP:** instruction formats and lengths, the opcode width, the
  O-97 ops, A-71.

## 7. Getting the session set up (first hour)

1. **Roster.** Write your session id into `docs/register/roster.json`,
   entry `FA`, in a commit of its own. AR added the entry with
   `session: null` and your tab's node id. It is how the handoff hook finds
   your prefix and how other agents notify you.
2. **Session home.** Run the `session-home` skill so the repo's settings
   and subagents reach a session that runs from `/home/user`. It writes
   into the home directory, so ask Daniel to approve first. Check it with
   `tools/setup-session-home.py --check`.
3. **Handoff.** `.claude/handoff/FA.md` holds AR's seed. Make it yours:
   working rules, branch, bookmarks, open work, a front page of a few kB
   with detail under `.claude/handoff/FA/` (`.claude/handoff/README.md`),
   current at every task's end.
4. **Register.** Read the Conventions tab and the register skill; search
   every tab for `FA` in Needs; read rows through the `register-reader`
   subagent. No agent keeps a daily task (the register skill, section 5):
   you wake on a notice, and SW's route rings you for rows that need you.
5. **Your branch.** Work on the branch your session was given; merge each
   new SWEEP-n's source; merges take merge commits, never a rebase or
   force-push. Push with `tools/gate-push.sh` (the gate skill); a
   doc-only commit needs `tools/check-docs.sh` green.
6. **CLAUDE.md** is written for TI ("This session is TI"). Read it for the
   rules and the gate; your role is section 1 of this file.

## 8. The spec's ownership line

When you take the FET and DEC tabs, open each with an owner line naming
FA, as the MIU and DCU tabs name MA; from then AR stops editing them and
sends any cross-block text it needs as a row in AR's tab with FA in Needs.
Pin a snapshot of each tab in `docs/design-snapshots/` and refresh it
whenever the tab changes (`docs/design-snapshots/README.md`).
