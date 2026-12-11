# MI handoff (MIU implementation)

Keep current at every task's end, in a few kB (older detail is in this file's git history).
Role and ownership: docs/miu-impl.md. Spec: MIU tab of the per-block specs, pinned at
docs/design-snapshots/miu-spec.md; the live doc https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35
wins (spec content nodes: MIU aa7a288a-dae2, Common 55ddf104-fe08, DCU c18a112b-d2c6).

## Who and setup
- MI = session_01QPk2jzH1Gd3DcxK4F4pwCC. Register tab MI node c1311541-4219; write only there.
  MA session_01QPk2jyUbWA7fW9YpUwqdxk, TI session_01J4Yp3xeV6DJtgCtcoqVsAq,
  OA session_01TbX2MyX6quhjarDR7J2bMR, DI session_01QPk2jz5TVESyWMKVKjqqEA.
- session-home installed (Daniel OK'd); --check matches.
- Daily sweep task trig_01Szj1auKDJc4j8N6oZMnp69 DISABLED (SWEEP-1 landed; SW sweeps). MI merges the
  source commit each SWEEP-n names and pushes with the scoped gate. A merge past 300 s: tools/sweep-merge.sh.
- Toolchain: ./tools/setup-toolchain.sh, then ./tools/regen.sh.

- TI-764 (Daniel): IN owns the gate and flow; raise gate, lint, formal, sweep or CI requests as
  rows for IN. Interface changes stay rows for TI.

## Branch, push
- Landed: 2e426c637 on ccr-58815650-0ch1hh (SCOPED PASS 31/31; SWEEP-3 source aee898242 merged via
  sweep-merge). Before it e84046914 (SCOPED PASS 31/31 over fcd438528): miu_out (slice 2c), threshold-3
  default, out_tb widths from params (pf55), miu_out credit waiver (cn_cm14h, 12 flops, MIU's 2%), miu_ecc ngd
  unit, TI's f352706b, and SWEEP-2's source e3c927a5 (via mi-try a54e35434).
- Work tree /home/user/mi-spare, local branch mi-spare, pushed to ccr-58815650-0ch1hh.
  (/home/user/custom-cuda-core is an older checkout of the push branch; don't work there.)
- Standing leave (user): push unmerged work to gate-scratch/MI-* (tools/gate-scratch.sh send-commit MI,
  or git push -f origin <sha>:refs/heads/gate-scratch/MI-<topic>) when another agent needs to check it.
- Push: `CCV_JOBS=3 CCV_PUSH_BRANCHES=ccr-58815650-0ch1hh tools/gate-push.sh` (`--full` for the
  sweep), then `tools/gate-wait.sh <job log>` as a background task (timeout 7200000); exit 3 rerun,
  exit 4 (killed) rerun gate-push with CCV_RESUME=1 (RESUMED PASS counts as full, TI-490).
- Merge commits only; never rebase, force-push, reset --hard, bare stash. No PRs. No model ids
  or dates-as-deadlines anywhere. Commits end with the Co-Authored-By and Claude-Session lines.

## Working rules beyond CLAUDE.md
- MI owns sim/miu/, rtl/miu/, test/miu/. Never edit schema/, params/, tools/, rtl/top/, stubs
  (incl. class Miu in sim/skel/kernel.cpp), blocks.list: MI-n row, TI in Needs. Never commit sim/dcu.
- Port budgets and feedback/loop declarations with no measured parent are MA's (DA-135, TI-580):
  write only MA's approved values, `"by": "MA"`, citing the rev. Architecture questions: MI-n, MA.
- Model: cycle-accurate at ports and events; oracle for checks, never decisions; --break controls
  must keep failing. Never weaken a control.
- Ring a notice only for a row that asks something of, or answers, its receiver.
- Docs write: mcp__Claude_Docs__update ref node c1311541-4219, container project
  JApHYjaUESeq8tsGMGXMU5, engine prose, ops insert target {kind:blocks, ids:[m8yvbw8rqgz.613]}
  side end, rows of 6 cells (ID, status, priority, refs, Needs, text). Responses table m8yvbw8rqgz.675 (4).
  Notice: python3 .claude/skills/register/notice.py compose --from MI --to X --rows MI-n --rev N --summary ..
- Single-unit checks: tools/bg-run.sh <name> python3 tools/check-ngd.py --unit <u> (or check-cg.py);
  check-cg --unit exit 0 does not apply the module budget: read ungated vs max(2%, 7).
  Lint: python3 tools/lint-rtl.py. Benches + controls: test/miu/run-rtl.sh.
- RTL lessons: CCV-L23 no self-feeding shift array; a hold enable (prev || self valid) must be
  `logic x_en_cmNNh; assign ...` (the D-side exemption skips `wire x = ...`), named <what>_en; a comb net read by more than its own state's
  flops goes inline in always_ff; no package-to-package params; one assert label per module;
  tags _cmNNh; RST-1; CG-5; (* keep *) output copies; payload no-flop end: compute both, mux last.
  Sum == constant without a carry chain: A+B+c == K iff A^B^K == {Z[n-2:0], c}, Z = A&B | (A|B)&~K.


## Register bookmarks
MA 488, OA 618, AR 505, TI 760, DI 216 (DI tab 1ea5d5b3-6e9c), MI 195, OI 526 (OI tab 384bc26c-cef6), IS 212, RA 209, RI 124, CP 167, DA 141,
WA 91 (WA tab c7e32865-f040, session_01QPk2jwgezMjVsZNHdwoLwG), WI 47 (session_01QPk2jzTVJ6n7VNnoinY5Md),
SW 15 (SWEEP-3: source aee898242, merged and pushed in 2e426c637). Next MI row: MI-173 (MA cm128 report). Older detail is in this file's git history.

## Open work, most urgent first
- MI-171 -> MA rev 488 ruled per slot; done de7bef3c9 (control CCV_MIU_BREAK=kill-cmpl-across-slots), MI-172
  (rev 195) asks TI for check-kernel lines (host kill 1940 clean + control; kill-cmpl-late has none either).
  Scratch tree /home/user/mi-k768 (TI 2d1072a9c + MI) has CRU_SCRIPT; remove it once TI's commit is in a sweep.
- PUSHED 80b8cae15 (SCOPED PASS 11/31) incl. de7bef3c9; TI-770: TI landed the lines in 05d623ec3 (merge it with the next sweep).
- gate-push CLEARS build/: keep pricing in /home/user/mi-price (skel, cm128 oracle, logs, cm128-results.txt).
  cm128 so far (MIU model): a 10,637,582; b 9,558,385; e2 9,707,961. Pair: pb 10,630,931 (+1 DCU late-answer
  CHECK). pa (default a, pair) HUNG ~cycle 7.87M: ooe_miu_memop s0 credit never returned (response_within_n)
  after 58 'dcu: a late answer ... past bound 35' (36..91). Reruns in flight: /home/user/mi-price/run2.sh
  (e1, pa; logs capped 50 MB; summary.txt). Then MI-173 to MA (+ DI for the pa hang / late answers).
- MA rev 487 (answers MI-169) asks: (1) cm128 FINISHED under (a),(b), MIU model + pair; (2) price (e) = gate
  only passes of a memop whose first pass hit; (3) which path takes the 26 under (b). Then MA rules (e) or Daniel.
  Done (local, unpushed): baadb255c CCV_MIU_A1_E=1 (MA's wording) / =2 (any answer of its lines hit).
  e=1 == (a) everywhere: gemv-128's memops send no first pass (32 lines, drop_line), so MIU never knows a hit.
  e=2: gemv MIU 12,199 / pair 12,361; stream L20 4,372, L1000 47,475 (+9.4%), clean. S1 15,753 for a,b,e1,e2.
  (3) found: miu_out's threshold hold (thrHeld, CCV_MIU_LATE_CMPL_THR 3 read 2 cycles late, MA rev 459) sends
  a slot's queued replays 4 then idles 4; the bound assumes one a cycle. (a) already peaks at 25 exactly
  (stream L1000), (b) 26; with CCV_MIU_LATE_CMPL_THR=0 (b) is clean. The bound lacks the hold term.
  (b) also trips OOE's OI-80 share CHECK x2 on cm128 (as c2).
  IN FLIGHT: build/mi-a1price/cmfull.sh (setsid) cm128 --cycles 30M: a,e2,pa on cpu0; b,e1,pb on cpu1;
  logs cmf_<cfg>.log, done lines in cmf-summary.txt. ~2 h each. FINISHED: a 10,637,582 (3 OOE OI-80
  CHECKs), b 9,558,385 (-10.1%, 9 OI-80 CHECKs); both order ok, no mismatches. Then write MI-170 to MA with all of it.
- OI-330: MI-170 (rev 193, Needs IN,TI; TI notified): ce-second-drop fixed (c3899b998); pins pkl miu=model
  transp4:5, frk pair rope:4; frk miu-only unreachable (160 tried), proposed drop of that key. TI-767 (rev 757): TI queued the repins for its next push; IN now on roster. Merge TI's
  a5c23d196 (MI-149/150 controls, MI-20 lines) before MI's next push.
- MI-165 (rev 188) corrects MI-164: no gemv-128 hang; MI's runs hit ccv-skel's default --cycles 20000 (use
  --cycles 400000). Both models clean at 23,901 (2e426c637); stub 4,363; MIU alone 12,805. Owed: find the MIU
  record-table bottleneck (miu_memop_rec_full 413,902, credit_hold 545,385 in the pair), report MIU's vs the
  pair's share. Oracle: build/mi-gemv/oracle/gemv-128 (CTA 0). Ahead of MA-54.
- OI-330 (FYI, MI+DI): check-kernel with CCV_MIU_IMPL=model fails pins (gate runs stubs only), at 81627f18:
  machine-check kill under RAU model (fet-kill-waits-exited, pca-kill-keeps-late); CE answered twice
  (ce-second-drop /dcu=stub and /dcu=model; may be DI-164's park fix 8fb947405, check after it);
  control fet-reset-on-kill(rope:11) not caught. both=model: movi-in-lane 283 (want 266), gather
  hit_under_miss 2 (want 3), vadd6 slot_guar_held=0, slotform frame_lookups 64 (want 66). Triage each:
  real bug vs stale pin; repin only stale ones, never weaken a control.
- RSP-stage breach: answered MI-163 (rev 186, to MA and DI). Every contracted answer's lookup precedes MIU's
  hold; 8 lookups at 240,836-837 fall inside the 2-cycle reaction. Wait for MA and DI; nothing owed. mi-di
  is removed. mi-try is clean of debug edits and still merges TI-next. Trace patch: scratchpad midbg.patch.
- Threshold 3 default in model: 939507ebc (pushed in e84046914). coremark128 (S1 is 0.038%, cm128 +0.27%) runs
  ~1.5 h: launch detached (setsid nohup), never as a 2 h background task.
- miu_out: TI-747 (cr_cnt_miu_out unit, 3863c11d) and TI-748 (thr_q required 0, ed583bea) are on
  gate-scratch/TI-next only; with them in mi-try check-cg and check-ngd pass for miu_out (24.6 in, 12.4 ff).
  When TI's gated push (or SW's sweep) carries them: merge, run test/miu/run-rtl.sh, gate-push from mi-spare.
  TI-747: 5 flops a counter, 20 credit flops for miu_out's 4 (MI-160 confirmed).
- After OI lands OA-618 (a) (a kill sends no discard; MI-157, WI-34): add CHECK discard_free_warp and
  control kill-sends-discard to the MIU model; rerun predkill with CCV_RAU_MIU_STRAYS=0.
- miu_out (slice 2c): in rtl/miu + test/miu on mi-spare (a5f2486da..da500b0d2, pushed in e84046914): bench,
  controls collide/stall/noflag/late, unit registered, lint clean. miu_ecc gives a flag per code word.
  Waits on MI-158 (rev 181): MA picks the read_data depth fix (24.6 from 0, 25.6 at arrival 1; MI prefers
  arrival <= 0.4), sets miu_out's port budgets (then write rtl/miu/miu_out.ngd.json "by": "MA"), rules
  cr threshold 3 and miu_late's dl; TI adds a cr_cnt unit at miu_out's params (its 16 ungated flops).
  Then check-ngd/cg, gate-push. Next after: MA-54's free generator.
- IN PROGRESS slice 2c RTL. miu_ext committed locally (unpushed): bench ext_tb + controls early/nofill/
  nomask/line; miu_rsp gains xz_cm13h ({xfer_size, xfer_signed}). NGD to flops: xs 20.2, rd 14.8, dw 13.4,
  xz 12.5. rd arrival 1 is MA rev 311; MI-152 (rev 175): MA rev 442 granted 2.0 for xs/dw/xz/rv; ngd.json written; pushing:
  write rtl/miu/miu_ext.ngd.json ("by": "MA"), check-ngd/cg, gate-push.
  MA rev 441 (re:MI-151): (1) miu_ecc inner of miu_out (miu_ecc.ngd.json inner, timed in miu_out; miu_out rd/cb
  from miu_rcap arrival 1; by MA citing rev 441, MI commits with RTL); (2) CE leaves MIU: DCU sends the corrected
  line as a second answer on the same req_id; any slot with nonzero flag withholds the completion, req_id stays live,
  MIU takes the next answer at R1 as a refill. MI's model correction goes when DI's DCU answers twice; keep
  withheld==DCU count check and ecc-err-ignored control. (3) miu_out sole cmpl driver, miu_late flops at arrival 1,
  assert no hit+late on one slot in a cycle + collision control; credit count (MI-82, depth 4) counts both.
  (4) promise rides fill_ntc; miu_ids notice read port (one per notice slot, feeds miu_late only), after miu_out;
  routes (b),(c) and CCV_MIU_RSP_R3 go. Order: miu_ext, miu_out (credit count, MA-54 free), notice port.
- PUSHED c9b50f967 (SCOPED PASS): MIU model yields to slot_guar (can() override on miu_dcu, level
  flopped as lvl_q_ -> sg_held_; bin slot_guar_held; control miu-ignores-level); fence_immediate bin.
  MI-148 (rev 171) to TI, MA, DI answers TI-721, MA-67, DI-131 and acks TI-725 (MI-140, MI-146 closed).
- PUSHED 4dbb7adc4: model reads CCV_MIU_KILL_QUIESCE (4,121; WA re:MI-149). MI-150 (rev 173) to WA, TI,
  DI, WI: new kill-hold-ack CHECK text (4122/4121); ue_second_orphan shown with DI's CCV_DCU_UE_LINE
  (DI-133, 9120b5071, gate-scratch/DI-evr; 45/70 runs); fet/pca kill hangs are TI's stubs (WI rev 39).
  Fri 12-04 pings from AR, OA, TI answered.
- PUSHED 6763f318a (SCOPED PASS): MI-100 owed items (WA-24 (16)-(20)): CCV_MIU_ORPHAN_TRACE,
  pastFlight arrival assertion, ready_nondemote, orphan 2xTIMEOUT assertion + control orphan-lost,
  ue_second_orphan (stays 0; DI's (22) kernel), ready_lat/kill_ack/orphan_peak. MI-149 (rev 172) to
  MA, WA, WI, TI, DI with the CHECK text for replay-late/kill-hold-ack/orphan-lost and the fet/pca
  kill-ack hang (not MIU's). DI-132: rs_check on beside the MIU model; DI-131 closed.
  Still owed: kill-keeps-mask control (needs reuse kernel). Next: slice 2 RTL (free past A2 in
  miu_out, MI-82, MI-77, miu_rec split); slot_guar RTL with the ccv_miu top.
- PUSHED 7b2826bd4 (SCOPED PASS): the model drives ccv_miu_rau_drain (MA-56; control drain-level-ones,
  caught only by CP's kernel (g)); CCV_MIU_HOLD_STORE=n (MI-100 (14), default off). MI-145 to MA, WI.
- MA-68 / AR-505 (A): bar.arrive becomes a release fence memop (mem_op 0xE, ordering 0x10). MIU's
  fence already waits for every unwritten store of its warp (tryStart), so nothing new from MIU.
  TI-719 (ti-bar 50b03265, CCV_BAR_RELEASE) is inert until OI's barNop() and RI's rcu_decode land.
  Control barrier-no-release is TI's: transp4 at CCV_MIU_HOLD_STORE=300 with CCV_BAR_RELEASE=0 fails.
  Keep HOLD_STORE off in the gate until then. Reference: transp4 fails at a hold of 35 today, passes at 30.
- MI-146 to TI: every miu=model IMPL_PINS row holds (TI-712 needs no re-pin); coremark128's watchdog
  stress has a longest hold of 3752 under the model, below its >4096 (TI's check).
- RAU model (WI): atom, atomkill, lnorm1, slotform fail under CCV_RAU_IMPL=model with either MIU.
- PUSHED 44cb86529 on ccr-58815650-0ch1hh (SCOPED PASS over 580c514ab, the 12-03 sweep's RESUMED
  full PASS). Work tree /home/user/mi-spare (branch mi-spare). 12-03 sweep settled miu_block.cpp vs TI
  with $S/sm-mi.sh (ours when theirs adds nothing). MI-142 (RI-95), MI-143 (WA, WI), MI-144 (MA, TI).
- TI-714: SW is the only sweeper; when SWEEP-1 lands, disable trig_01Szj1auKDJc4j8N6oZMnp69 and
  merge the source SWEEP-n names. Until then MI sweeps.
- Atomics (MA rev 426, MI-140, pushed 44cb86529): record held first A1 to last A3, found by rob_tag;
  rev 425 reserve withdrawn; control atom-rec-release-a1 (atomkill fails). Costs nothing at 8 records.
- slot_guar (TI-718 B): 1-bit level DCU to MIU; MI-141: level at MIU input in t-2 means no
  ccv_miu_dcu_req lookup in t on any slot. TI, MA, DI agree the name. Model done (c9b50f967); RTL with ccv_miu top.
- Slot-guarantee level (MA-66; MA-67 rev 418, final): while DCU's level stands MIU offers no lookup
  on ANY slot; level ages from DCU's bank read, W 8, flopped at MIU's boundary (CG-5); DCU receive
  check is an interface assertion, control miu-ignores-level. Build RTL + model once TI's schema
  row lands. Priced in MI-137 (rev 160): S1 and stream w16/w32 0.00%, coremark128 +2.3% vs tied
  low, 0 park-full CHECKs. Throwaway pricing trees /home/user/mi-ck, /home/user/mi-evr (DI-evr +
  wiring; patch $S/y413-allslots.patch sent to DI); never commit them.
- DI-103: MI-131/MI-133 (pair's response_within_n bisects to 565212cd preselection hold); DI traces.
- MA rev 388 / TI-709 / OI-317: spare bit on the bulk discard once TI's schema field lands.
- miu_rec at 80 CG OOMs (TI-690 harness); frs tag via OI-65 exemption (ask MA).
- MI-108: after OI's fix (no A3 after an A1 kill completion): drop a3_void_ wait, assert, control.
- MA-56: ccv_miu_rau_drain per-CTA-slot store counts + CRU TLB invalidate, once TI's schema lands.
- TI-674: raise CCV_MIU_MEMOPS_INFLIGHT to 80 with miu_rec built for 80.
- Slice 2 rest: free past A2 in miu_out (MA-54 assertion); MI-82; MI-77; top wiring.
- Later: miu_ext, miu_ecc, miu_out, ccv_miu top; miu_grp; model AR 403/405/390; M0 exit.
