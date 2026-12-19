# FI: FET implementation (front page)

FI builds FET's cycle-accurate model in sim/fet/ (later rtl/fet/) against FA's
spec. Entry doc: `docs/fet-impl.md` (its section 3 is the reading order; the
FET tab's F14 wins over older text). Pinned spec: `docs/design-snapshots/fet-spec.md`
(FET tab rev 105). Checkout `/home/user/custom-cuda-core`, branch
`ccr-d8c9ccc9-oxwyls`; push only with
`CCV_PUSH_BRANCHES=ccr-d8c9ccc9-oxwyls tools/gate-push.sh`.

## Rules on every turn

- Write only the FI tab of the register (node `71a5a4de-1ecf`); mint FI-n.
  A spec gap is an FI row with FA in Needs, never a guess in code.
- Never edit schema/, params/, ops.json, generators, the FET stub (TI's) or
  the gate (IN's): raise a row.
- Merges: FA's branch was merged once (Daniel's leave). From now on, merge
  only the newest SWEEP-n source, plus TI's branch once TI names the commit
  carrying ops.json slots/fet_kind (FA-24). Merge commits only, via
  `tools/sweep-merge.sh`; never a rebase.
- Latencies in tests come from params, never literals. Knobs
  (`CCV_FET_PERFECT`, `CCV_FET_ICACHE_BANKS`) stay out of reported runs.
- No daily task: wake on a notice. Woken by one, run `notice.py fresh`
  (merge the newest SWEEP-n source) before answering. Read rows through
  `register-reader`.

## State

- Session-home installed and checked. Push with `CCV_JOBS=2
  CCV_PUSH_BRANCHES=ccr-d8c9ccc9-oxwyls tools/gate-push.sh` (FI-13, IN-92),
  then gate-wait in the background with timeout 7200000; exit 4 means
  rerun with `CCV_RESUME=1`. A FET change maps to ALL sections until
  IN-88's fet_unit section reaches a SWEEP (IN's c3b971703, minimum 67;
  not merged: IN's branch is not FI's to merge).
- F16 (I-cache on MACRO-1's banks): step 1 pushed as 1a06f2a00 (regen
  27fb80c41, SCOPED PASS 9/39). F16 (10) to (12) pushed as d78acd4d3
  (SCOPED PASS 9/39): two-half fill writes, fill_install_dropped, the wait
  cleared on leaving the line, the lookup under the slot's own fill with
  lookup_retry, port_wait. FI-20, FI-21 closed (FI rev 49). F16 (13)
  (Daniel: 64 KiB, timing at 128 KiB) pushed as c5e43b2cd: Cfg default
  128 sets; knob CCV_FET_ICACHE_SETS 32/64/128/256 with the no-alias check
  (bin fet_icache_sets_knob). fet_block reads the param (still 32) until TI
  lands FA-36's 128 and CCV_FET_ICACHE_LINE_ACCESSES; until then the model
  derives one access or two from CCV_MACRO_SRAM_MIN_BYTES. CCV_FET_BINS=1
  prints every FET bin on stderr. A relaunched slot does not join its last
  occupant's fill (stale generation): it retries (FA rev 117).
- Earlier: 004828371 (FI-19; RESUMED SCOPED PASS 34/34). 07ab802c2
  merges TI's 3f25615fe alone (FI-18 (a), slotsOfWord), by Daniel's
  one-time leave; TI's branch is otherwise not FI's to merge. Before:
  2df085ec3 (SCOPED PASS), carrying f5ac8fb94. Before it,
  fc6fb5ee0 (slices 1-3, F15 (22)). f9828fc6e merges TI's 430a88182 (ccr-183cc441-doowtf: makeFet hook,
  ops.json slots/fet_kind, encOfWord, wrongPathRow, TI-880/883/884/887,
  SWEEP-12). On it: sim/fet/*.cpp in blocks.list (the model builds in both
  hosts; the stub stays the default until M0), F7, FA-30, the wrapper's
  F6 default.
- `sim/fet/`: fet_test + run-tests.sh: 43 tests, 52 controls,
  `fet-test: all passed (95 tests)`; `fet-test --pairs` prints F13's
  pairing bins the tests reach. IN told 86 (FI-14, FI rev 45).
  Predecode: kind = the row's fet_kind (predecodeOfWord; none for no row),
  slots = slotsOfWord; the format decode only for a jump's offset (FI-19).
- F7 as built: x.win = PC >> W at launch/restore; A fetches nothing out of
  the block; D faults at the carry (fall-through or jump target), at
  bytes that end on a no-execute page or the block's end, and at an
  instruction outside code_bounds (start or end page). issueFault: one
  slot, one credit, fault=1, pc = VA, instr = VA[47:32], group stopped,
  lane PCs = VA, stream ends. Bins f_fetch, f_fetch_{window,noexec,bounds}.
  Controls noexec-skip, bounds-skip, window-skip, fault-nostop.
- FA-30: an idle park carries all_waiting=1 final_exit=1 (bin
  fet_park_idle; control idle-unmarked).
- Wrapper: CCV_FET_HOLD=0 default; rows mode wires row_ok (encOfWord +
  wrongPathRow); the check side stamps IdClass::kWrong past a branch the
  record says mispredicts (until an instruction carries the redirect's
  epoch) and past a faulting last record; rau_fet_mig's asid and
  code_bounds; vpn_bits.
- Kernels (main checkout, build/oracle copied from fi-try2, same pin;
  scratchpad runall-main.sh, svh-main.sh; results main-f7b.txt,
  svh-main.txt): 63 of 74 in the C++ host (was 55), all 63 identical in
  the SV host. atomkill hangs: a refused 2-slot wrong-path word becomes one
  F-ILLEGAL uop, so one credit never returns and the demotion waits
  (FI-18 (a): TI, FA, EI). rokilllane: OI's OOE returns a credit the cycle
  after the kill notice (FI-18 (b): OI, OA; FA-26 (2)). The rest: FI-15
  order departures.
- Kernels with FI-19 + 3f25615fe: 64 of 74, atomkill passes; the rest are
  FI-15's 9 and rokilllane (FI-18 (b)).
- Scratch worktrees fi-try, fi-try2, fi-try3, fi-f16 (F16 (10)-(12) kernel arms), fi-lead (63c12cc39 merged uncommitted; its rtl/generated and sim/generated copied from the main checkout): never commit or push.

- `.claude/handoff/FI/fi19-predecode.patch`: FI-19 as applied in 004828371 (history only).

## Spec answers in force (detail: .claude/handoff/FI/spec-answers.md)

FI-1 to FI-6 are closed (FI tab rev 8): FET F15 (FET tab rev 111) and
TI-854 answer them. F15 wins over older text, as F14 does; the pinned
snapshot is rev 105, so read F15 in the live doc until FA refreshes it.

## Open work, most urgent first

0. M0 (fet-impl.md section 5), in the commit after d9dc38694: assertions
   credit conservation (at slot reuse: launch/restore over an exited warp;
   bin credits_conserved; control credit-leak), one ccv_fet_pca_mig per
   direction 0 (control mig-twice), nothing after a kill's notice (credit,
   redirect, beat; controls credit-after-kill, redirect-after-kill,
   beat-after-kill); F13 pairing bins pair_<a>_<b> and pair_fill_relaunch,
   test pairs (kill with notice, redirect, relaunch, fill; redirect with
   relaunch; fill with relaunch), controls kill-eats-notice, kill-eats-fill.
   Kernels unchanged (74: 64 clean, 68 finish); they reach only
   redirect/fill/relaunch with issue and redirect_relaunch. Left for M0:
   an end-of-run conservation check needs a block end hook (TI, not raised
   yet); microtests in the SV host; IN's fet_unit; FI-15, FI-18 (b).
0b. F16 (13) pushed (c5e43b2cd, SCOPED PASS 9/39) and reported to FA (FI
   rev 51, re:FA-36; kernels at 128/256 equal 64, S1 16074). FA-36 landed
   in TI's 7980b1d23 (TI rev 902; FI answered rev 53). With the SWEEP that
   carries it: switch fet_block to the derived
   param and drop the SRAM_MIN derivation. Kernel arms: scratchpad f13r/,
   f10/, base/kernels.txt, runk.sh.

1. FA-35 (1) landed in TI's 63c12cc39 (TI-913): warp_id is a lead field.
   The C++ model needs no change (channel.h sends lead bits with valid);
   checked on a scratch merge (fi-lead, uncommitted): suite 86, 74 kernels
   equal with CCV_MIU_IMPL=stub, SV host 64/64 (FI rev 52, re:TI-913).
   Merge it with the first SWEEP that carries it (it also makes MIU's model
   the default: S1 16257 at defaults). The RTL send register follows FA
   rev 107: warp_id zero while valid is clear, zeroed in the send flop
   (enable = send | valid_q), never an AND after it.
2. FI-18: (a) FA rev 93 ruled per-slot padding; TI landed 3f25615fe
   (TI-901); FI checked atomkill clean in scratch (both demote policies).
   (b) OA 714 stands; OI's fix is uncommitted in OI's worktree (OI-440). FI
   named the control's case (rokilllane, CCV_FET_IMPL=model, no seed,
   notice 2528, return 2529; FI rev 37). Rerun rokilllane once OI's fix is
   in a SWEEP. OA 716 keeps OA 714 open until the break trips live.
3. TI-885 (c): the DEC stub's fault uop (today `dec: fetch fault` for a
   right-path F-FETCH). TI-885 (h): the inval handle; wire
   ccv_cru_fet_inval/inval_done in fet_block then.
4. FI-15 (TI-881 per-lane identity; FA order and count) and FI-16: apply
   as they land. Report lb_half_lost if over 1% of I-cache reads (FI-8).
   TI-896: predecodeOfWord/slotsOfWord are the shared count (FI-19, done).
5. Waiting on others: FA-26 (1) (TI: I-cache, ITLB, byte-queue params),
   FA-26 (2) (OA, OI, EI: kill-notice contract), FA-10 (OI), EI-5.

Closed in the FI tab: FI-19 (rev 40, applied in 004828371). At rev 37: FI-7 (all three), FI-17 from FA's side
((h) waits on TI-885).

## Register bookmarks

`notice.py fresh`: exit 1 only on the newest SWEEP source; the sender's
branch is a note (IN-123, IN's a5c2a69ce, FI-22 closed). Until that
reaches a SWEEP, read an exit 1 from the sender's branch alone as the note.

FI 53, FA 119, FET spec tab 140, Conventions 24, TI 902, OI 628, OA 717, IN 107, EI 1, SA 8. Other tabs not
yet read since a bookmark. Older state: .claude/handoff/FI/history.md.
