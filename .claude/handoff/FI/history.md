# FI: history (moved from the front page, newest last)

## Front page as of slice 2 (eb9573e1b)

### State

- Session-home installed and checked (`tools/setup-session-home.py --check`
  matches).
- Pushed: `ccr-d8c9ccc9-oxwyls` at b1175e85b (SCOPED PASS, 34 of 34):
  SWEEP source a1c70b703 merged (2396caf3c; docs/design-snapshots/README.md
  settled by hand as the union of FA's FET/DEC row and the sweep's LANE row)
  and `fi-slice1` merged (6432a4457). The worktree `/home/user/fi-slice1`
  is merged and idle; work in the main checkout from now on.
  - `sim/fet/fet_predecode.*`: FET's own decode from ISA v1.9 (FI-8 (f)).
  - `sim/fet/fet_core.*`: the core at its ports, slice 1.
  - `sim/fet/fet_test.cpp` and `run-tests.sh` (first in 48302ba9f): 23
    tests and 22 controls since slice 2, `fet-test: all passed (45 tests)`.
    FI-14 rang IN for IN-88 (fet_unit section, minimum 29; the count only
    grows).
- Slice 2 (divergence) in e453aa121 (worktree `/home/user/fi-slice2`,
  merged by fast-forward): the registered tree and merge PC, sticky
  streams, the min-PC switch (2 empty) and the override's switch (1, P
  overlapped), merges (1 bubble), the redirect pick, full F4 checkpoints,
  ret stops, parked bar and timed waits, SYU releases (the wrapper takes
  ccv_syu_fet_rel), the F13 fairness bound. Fairness count is ccv-sim's
  (`Cfg::fair_ccv_sim`) until FA rules on FI-15 (2). FI-16's (a)-(e) are
  built as the row says, pending FA.
- Scratch kernels with slice 2 (fi-try, oracles regenerated in
  `/home/user/fi-try/build/oracle`; results in `scratchpad/try2.txt`):
  54 of 74 pass. 9 are FI-15 order departures, 10 fetch past their last
  record (FI-9 (2), TI-863 (4)), and `wait` hangs because the SYU stub
  answers no timed wait (FI-16, for TI).
  - `sim/fet/fet_block.cpp`: the skeleton wrapper, with `makeFetModel`
    for TI's hook. Not in blocks.list yet (waits on TI's hook reaching a
    pushed branch).
- Gate memory (FI-13, IN-92): until IN's 582863147 (gating as 5f17dde17;
  the four miu_rec_rg_80_g* units listed heavy) is on a SWEEP source, push
  with `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-d8c9ccc9-oxwyls tools/gate-push.sh`;
  at the default CCV_JOBS check-cg is OOM-killed after miu_a2.
- Scratch run (worktree `/home/user/fi-try`, detached, never pushed):
  fi-slice1 plus TI's 376a36f14 applied uncommitted plus sim/fet/*.cpp in
  blocks.list. C++ host, all 74 oracles, hold mode on: 51 pass under
  CCV_FET_IMPL=model (no violation, order ok, 0 check failures). 14 stop
  on "divergence is slice 2", 1 (wait) on "timed waits are slice 2", 8
  fault kernels (addrhigh, addrneg, predkill, roconst, rolaunch, rolimit,
  rokill, rokilllane) on "fetches past its last record" (FI-9 (2)). Model
  cycles run 0-13% over the stub's. Results: `/home/user/fi-try/build/try/`,
  script `/tmp/claude-0/s/764571917612/scratchpad/runall.sh`. SV host
  (`scratchpad/svh.sh`, binary `/home/user/fi-try/build/svh_vo/ccv-svh`):
  all 51 identical to the C++ host (KERNEL/UNUSED/XFER/COVER lines and
  event trace), with check-kernel's RAU pin (CCV_RAU_DEMOTE=off ...). Under
  RAU's default policy 4 of them (atomkill, provswap, stream, swap) demote
  and the model never answers rau_fet_mig in either host: migration is
  slice 3. So slice 1's two-host gate holds before TI pushes the hook.
- `sim/generated/` in the worktree was generated or copied there (gitignored).

### Open work

1. Done: slice 1 pushed (b1175e85b); FI-13 closed; FI-14 (IN-88) waits
   on IN's fet_unit section, nothing for FI to do.
2. FI-7: (2) approved as FET F15 (13) (FA rev 57; done in 76c1b32c8:
   assertion, control hold-skip, bin hold_branch_cycles, the mode named).
   The model becomes the default only after (1) lands and kernels pass with
   CCV_FET_HOLD=0; then the mode is deleted. (3) TI's 376a36f14 (makeFet,
   makeFetModel weak, CCV_FET_IMPL=stub|model) rides TI's next push: once
   it is on a SWEEP or TI's branch, FI appends sim/fet/*.cpp to blocks.list
   and runs the kernels that never diverge with CCV_FET_IMPL=model in both
   hosts. (1) TI-860: written on gate-scratch/TI-main (859310205 class
   wrong = 3, `wrongPath()`, rec() null; f6e89c9e6 FET stub wrong path,
   uid `makeUid(IdClass::kWrong, warpSeq(orc, wrong_seq++))`), not pushed.
   The stub's wrong path ends at a row wrongPathRow refuses: FI-9.
2a. FI-9 (FI tab rev 15): (1) closed, FET F15 (15) (spec-answers 15),
   in 372c2e2d4: Cfg::row_ok, bin wp_row_hold, control wp-row-skip,
   CCV_FET_HOLD=rows (refused until encOfWord and wrongPathRow reach a
   pushed branch; then the wrapper sets row_ok from them and the default
   moves from 1 to rows, once TI-860 lands). (2) TI-863 (4): words past a
   fault carry the wrong class; the wrapper may stamp it on every word its
   cursor has no record for. encOfWord and wrongPathRow land with TI's
   ti-fa24 push (TI rings FI). TI-863 (1) repins the compiler: every oracle
   regenerates, so rerun the scratch kernels after that merge.
2b. FI-10 (FI tab rev 17): TI-863 (4) also has the fetch
   past a fault stop at a refused row, but nothing in FET's state marks a
   fault, so that stop would be the oracle deciding. Closed: FA adopted
   (a) as F15 (16), then withdrew (16) for TI-864's form in F15 (17)
   (spec-answers 17): F13's credit check stays strict.
2c. FI-11 closed (FA rev 78, FET F15 (17); spec-answers 17): follow
   TI-864. When ti-fa24 lands on a pushed branch: merge it, set
   CCV_FET_HOLD's default to 0 in fet_block.cpp, wire row_ok from
   encOfWord + wrongPathRow for the rows comparison mode, rerun every
   kernel in both hosts (oracles regenerate with TI-863's pin).
2d. FI-12 closed (FA rev 79, F15 (18)): TI-864 (1)'s conversion is the one
   rule; item 2c's plan stands.
3. FI-8 answered (F15 (14), FET tab rev 118; applied in 76c1b32c8): credits
   counted at t, ckpt_free at t+1, an empty chwidth.multi is 1 slot,
   predecode moves to TI's encOfWord/encField over kOpEnc when FA-24's
   table lands (the oracle check stays as a test of it). Report
   lb_half_lost if it is over 1% of I-cache reads on any kernel. Close
   FI-7 (2), (3) and FI-8 in the FI tab.
4. Slice 2: built and pushed with this handoff. Its kernel gate waits on
   FI-15 (TI: per-lane identity; FA: order and the count) and FI-16 (FA:
   (a)-(e); TI: the SYU stub's timed-wait answer). Apply FA's rulings.
   Slice 3 (migration, kill, faults, invalidate) is next and unblocked in
   its core: start it in a new worktree from this branch.
5. Waiting on others, nothing for FI to do:
   - FA-24 (TI): slots/fet_kind (59caf4841) and the kill bounds
     (a2db0e312) are only on gate-scratch/TI-sfu2. The wrapper checks
     predecode against the oracle record instead.
   - FA-26 (1) (TI): I-cache, ITLB and byte-queue sizes as params (names
     in spec-answers 12).
   - FA-26 (2) (OA, OI, EI): the kill-notice contract.
   - FA-10 (OI): CCV_OOE_DRAIN_BOUND.
6. EI-5 (D11): FI owns the cross-block redirect, demotion and credit
   conservation checks; DEC records what it sees.




## Front page State and Open work before the F13 (2) live-check commit (replaced)

### State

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

### Open work, most urgent first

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


## Item 1a as it stood before the FA-47/48 work (moved from FI.md)

1a. NOW: FA-43 / AR 620 / AR 622 / FA-44 / AR 624 (DA revs 169-171).
   Pushed 139ada2e2 (7ce08af63: F18 sizes from TI-997's ccv::kFet* params,
   static_asserts in fet_block.cpp; TI's 363fad9fc merged). FA-43 reported
   (FI rev 86, response row .98450); TI-997 answered (FI rev 87).
   Benches: scratchpad bench/ (runb.sh <oracle dir> <name>: f18 24k, 12k,
   btfn; tab.py <logs>; mkcfg2.sh <rel> <kernels|kernels-base> <k> <name>
   [iters]; for cm128 set THREADS=128, WARPS=4, 0x20000=128 after). Run
   coremark128 alone, never beside a gate (OOM). Binary $S/ccv-skel-pen.
   cm32priv N=2 warm 0x455c, 24k/12k/BTFN: 2,454,773 / 2,455,386 /
   3,940,731; 98.68 / 98.67 / 65.80%; pen mean 7.36 at the FET input.
   cm128priv N=1 cold: 2,024,253 / 2,033,386 / 2,661,280. Splits 0.
   FA-44 (cm32, 24k): base 2,454,701; 548a464 2,480,002 (+1.03%; more
   controls, warm ckpt_full 162,929 -> 182,442); f8e394b 2,438,728 (-0.65%).
   cm128 548a464 vs base oracles in bench/o4 (k/cm128-548, -548base): run
   each alone at 24k, then write the FA-44 row and notify FA.
   FA re:CP-127 (FA rev 246, over re:CP-126's b2e75a3): the tracer benches
   (frontend, pathtrace, pathtrace-prod) run on compiler release 33c866c;
   sources in bench/src/33c866c/ (prod and every base twin equal 548a464's). They wait on TI's FA-42 push (TI-993 opcodes, with
   680a3beda for FI-32): merge it when TI names it, copy each base twin's
   LOAD inputs beside its kernel.s, report the split share beside each rate
   (FA-46).
   AR 624 / FA re:FI-34: CCV_FAIR_N sweep 48, 64, ..., 4096 at F18 24k, 16
   ckpts, over S1 and the benches; each N needs its own oracles
   (gen-oracle reads CCV_FAIR_N). 48 first; the rest after TI's 95b466d8b
   (CCV_W_FAIR_CNT widening, TI-1000) lands with the pin move.

## Moved from FI.md item 1a (FA re:CP-131, superseded)

Pushed a2851f7f5 (SWEEP 06245bab4 merged); answered TI-1008/1010 (FI rev 90); FA re:CP-131 (FA rev 254) asked for the tracers on compiler 78adcee at 12 KB, 24 ckpts. IN row raised as FI-35 (disk-use counts other writers; the .d job-log dir is never made; no OUT OF DISK line).
