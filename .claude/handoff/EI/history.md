# EI history (moved from EI.md's front page, 2026-12-17)

## Register
- Raised EI-1 to EI-6 (EI tab rev 2). Notices delivered to FA (all six) and
  TI (EI-1, EI-2).
  - EI-1: decode source; there is no ISA encoding-to-row map in ops.json; what F-ILLEGAL covers.
  - EI-2: the build has per-slot dec_ooe credits (6 x 4), but D10 says one counter of 15; when E can hold; the total assertion.
  - EI-3: buffer d or 2d; when the fet_dec credit returns; latency edges.
  - EI-4: fault uop fields; a fault against FET's slot count and checkpoint.
  - EI-5: M0 bins DEC cannot see at its ports; microtest form; guarded arrive.
  - EI-6: model defaults (kill bound param, imm_kind 7, CCV_DEC_SEL, uop_class).
- Bookmarks: EI 3, FA 51, TI 844, DEC tab 46, AR 569, OA 698 (read 2026-12-17 via the reader).

- TI-855 (TI rev 844) answers EI-1 (2): TI adds an ops.json `isa` column
  (the TableGen record(s) a row stands for); gen-ops.py derives each row's
  fixed mask/value, operand field positions and format from the snapshot's
  CCV.json into ccv_ops.h and ccv_ops_pkg, with a crosscheck at the pin.
  Reserved-zero bits are fixed-0 in TableGen, so the mask carries them
  (FA to confirm, EI-1 (3)). EI writes decode against that shape (mask,
  value, fields); TI names the generated fields when it lands. EI-2 (1):
  per slot confirmed. The stub fills slots from 0, takes the next free slot, stops
  at the first slot without a credit; a pair needs s and s+1; a held uop keeps the
  queue head, not a slot. Shared counter vs per slot is FA's ruling (TI adds
  a pooled-credit channel form if shared). No reply owed.

- FA answered EI-1 to EI-6 in DEC D11 (rev 46; FA tab rev 51). The model's rules:
  - decode instr itself; a legal instruction with no row = model failure; ISA-reserved = F-ILLEGAL.
  - per-slot dec_ooe credits stand: place selected uops on credited slots
    ascending, skip uncredited; pair = two consecutive credited slots; X selects
    only against credited slots, so E never holds; uops wait in the buffer
    (bins: ready head with no credited slot, wait beside another's send, wait
    across a demotion's drain is FI's). Pointer assertion: >= 2 credited slots
    -> the pointer slot with a head sends. AR asked to object (FA-26 (4)).
  - queue assertion per warp only (<= CCV_P_DECQ_WARP_MAX or borrowed count).
  - buffer 2d per tier-1 slot; credit returns when the entry frees (last uop
    into E); assert each channel slot's occupancy <= d. take->send = 2.
  - fault uop keeps warp_id, fetch_epoch, pc, group_mask, ilen, cause,
    imm[15:0] on F-FETCH; zero all else; send as many fault uops as FET's
    slots count (unknown opcode = 1); crack-count assertion exempts faults.
  - FI records conservation, the redirect and demotion bins; EI records the
    epoch-change proxy. Port tests on a dec_unit bench (IN: FA-25); full-share
    and both-host runs as kernels. Guarded arrive: bench case for now.
  - EI-6 defaults agreed.
- EI rev 3 (response): D11 taken; asked FA and TI to agree on one form for the
  encoding table (TI-855's generated form, not D11 (2)'s hand draft), on
  reserved masks (TableGen fixed-0 bits), and an F-ILLEGAL case for an
  operand outside its allocated range (srd 8-15). Notices delivered to both.

## Open work, most urgent first
1. FA and TI: settle the encoding table's form (EI rev 3); then the decoder.
2. Model skeleton that needs no decode: buffers, selection, credits, kill
   (D11 (4)-(8), D10 (5)), behind makeDec / CCV_DEC_IMPL (TI or EI adds the hook).
3. Merge FA's branch when the FI/EI register commit lands.
4. IN rows for dec_unit and gate-scope: FA-25 raised; name the commit that first needs dec_unit.

## DEC RTL steps 2-3 to d65f13601 (EI.md item 1 before D14/D15, moved here)
1. DEC RTL steps 2-3 IN PROGRESS (user: "continue with dec_emit", then
   "Please continue"): worktree /home/user/ei-rtl, branch ei-dec-emit
   (scratch, not pushed): 611763fa0 functional loop form; aa2c22e75 the
   PARALLEL form at 2 heads a tier-1 slot (dec_sel.svh rewritten: one-hot
   positions 0..6, dec_ct(cred) tables, per-head step maps, slot starts for
   all 4 ptrs, pop one-hot per slot; model Config::heads / CCV_DEC_HEADS,
   default 6, bench sets 2). Bench 3 seeds PASS (~303k uops), controls caught
   (killx at the ports; checker off under ctl[1]). Model tests pass at 6.
   NGD dec_slot: loop form 617 (6 heads) / 313 (2) / 331 (1); parallel 46.2
   flop-flop (35.0 no fanout), 46,127 cells. sel alone by stage: p0 10.8,
   t0 7.7, em 13.3, st 22.0, pops 26.7, picks 43.7; maps-a-cycle-early bound
   15.7. Kernels: 6 heads 165,656 cycles, 2 heads -0.1%, 1 head +0.3%.
   EI-23 (rev 55) to FA, notice sent: proposes (a) 2 heads, (b) picks to E,
   (c1) maps a cycle early (needs FA's rule: bypass xn heads and a crack's
   remainder not offered the cycle after), else (c2) port budgets or (c3) a
   stage. Probe: scratchpad/probe/probe.py <top> <file.sv> (no fanout term).
   f65081066: picks' one-hot flopped at X2 (cr_src want <= 7.25, lead_d
   <= 10), sibling j at E (dec_pick). EI-24 (rev 56; FA, TI (3)): NGD-5 on
   kx->want, lead_cd03h->lead_d, head_cd04h->pay_d (D13's E partition);
   dec_uop_of 34.2 NGD (nth bit 26.5; index list 6.6, formation 14.1);
   proposes heads flopped in dec_emit at X2, index list, pay_d budget 16
   (TI), and a kill rule. Notices to FA and TI sent.
   Since: 84d6b51d9 NGD-7 port copies (xn, kx; both copies (* keep *),
   X1's read fields via narrow kept inside-copies; only q->head_cd03h left,
   which EI-24 (a) removes); cd8559e14 stage retags (xn_cd01h, lead_cd02h,
   head_cd03h ports); 871c30c2f rdi AND-OR on D (CG-5 fixed), cg unit traces
   g_s[0] (the replay failed since 611763fa0: S=0 default vs g_s[1]; per-S
   units needed at step 5); d65f13601 header. Tip d65f13601, bench 3 seeds
   PASS, 15 controls caught. dec_slot: NGD 45.7 f-f; CG exit 0 but CG-3 74%
   medium on sl_en group (qs copies, rdi, scnt; needs 75%) and rdp idle.
   dec_emit: NGD 48.5 (pay_d 48, the sibling formation); CG pass. Lint: 2
   left, cv_cd02h/cvp_cd02h feedback (E flop read at X2): needs a
   <module>.feedback.json signed by AR; raise after FA's EI-24 ruling.
   NEXT: wait for FA on EI-23/24 and TI on EI-24 (3); then rebuild E per
   the ruling; then dec_ctl (step 4), ccv_dec (step 5). Also open:
   REG_LATE vs the skeleton's credits view (step 5).


# Moved from EI.md (2026-12-19): branches, decoder, register notes, DEC RTL steps 1-3 history

## Branches (history; current state under 'Since the kill bins')
- main checkout `ccr-f0003c42-ae1cos`: 843150d54 (SWEEP-11 merged, roster EI
  line, handoff). Gated push started 11:33 (job
  /root/ccv-logs/job-gate-push-20261217-113321-21851.log; gate-wait task).
  On pass: merge `ei-dec-model`, then `notice.py fresh`, gate-push again.
- worktree /home/user/ei-dec, `ei-dec-model`: the core (D10, D11 (4)-(13),
  D12 (5)-(8), (13) empty masks, (15) borrow bound and the one-instruction
  assertion, CCV_DEC_STATS=1 stderr line), 13 unit tests (sim/dec/run-tests.sh, every
  control fails), the adapter (dec_block.cpp, fault uops only), blocks.list
  with dec_core and dec_block, the decoder files (dec_decode.*,
  opnd-stopgap.py; not in blocks.list). Pushable: needs no TI change.
- `ei-dec-decoder` (on ei-dec-model): the adapter decodes with the decoder,
  blocks.list adds dec_decode.cpp; bc6dca1a9 ports it to kOpEnc's operand
  roles (stopgap deleted), enforces opRangeBad and kOpUnclaimed, and adds
  dec_decode_test.cpp + run-decode-test.sh (roles, ranges, unclaimed; every
  control fails). Needs TI's 375d20ebc, 7d8ee1060, a777c8dbe (TI's push
  after the one gating at 13:30). Merge into the push branch once that lands.

## Decoder state
- Scratch worktree (remove with `git worktree remove --force` when done):
  /tmp/claude-0/s/964075557204/scratchpad/ti3 = TI's fb9ef7c34 (pin
  4612bc6, oracles built in its build/oracle) + EI's sim/dec, blocks.list,
  and wrongPathRefused moved out of kernel.cpp's anonymous namespace (TI's
  link bug, EI rev 15); build/skel-ei. Runs: scratchpad kr5/run.sh
  <oracle> <outdir> [break].
- At fb9ef7c34: 74/74 kernels pass under CCV_DEC_IMPL=model (kr5/
  summary.txt); rokill wp-past-fault clean (refused 23, decoded 26);
  dec_decode_test and dec_test pass, every control fails. No oracle ends in
  F-ILLEGAL yet; O-100's ranges not in ops.json yet.
- Not yet in: serial 8/9 (D12 (11); TI's 90a1a8ecd widens serial to 4 bits),
  MONITOR nsrc 2 (FA-29 (2), TI). D12 (14) O-100 checks: with pin 4612bc6
  (TI's 54e7828d7) as operand_ranges entries; F-ILLEGAL kernels arrive then.

## Register
- Open rows: EI-1..EI-6 answered by D11/D12; EI-7, EI-8 closed for EI;
  EI-9 (ranges draft; TI (1)(2), FA (3)-(5)); EI-10 (decoder needs: operand
  roles in kOpEnc, the two breaks, ranges/masks; FA FYI). EI tab rev 11:
  the response to D12 (13)-(15) and TI-861 (notices sent to FA and TI).
- TI-861: TI writes operand_ranges and emits kUnclaimedEnc.
- FA D12 (17)-(18): D12 (18)'s conversion is in the adapter (c92c5e7f1),
  calling TI's wrongPathRefused(tid, word) (TI-867, fb9ef7c34), plus the
  stub's wrong_path_* bins (750e38eb9). TI must move its definition out of
  the anonymous namespace (EI rev 15). D12 (17): causes held by
  checkAgainst + CRU; run F-ILLEGAL kernels and O-100 ranges when they land.
- TI-862/863: table 375d20ebc, roles 7d8ee1060, ranges a777c8dbe (all
  answered in EI rev 12; asked TI for dec-no-range in main.cpp).
- FA D12 (16) (DEC rev 56, FA rev 68): take->send stays 2, change nothing;
  unread fields to CP as FA-29 (1), MONITOR's two sources to TI as FA-29 (2).
- Bookmarks: EI 21, FA 80, TI 864, DEC tab 58.
- TI-868: wrongPathRow in stub.h (05cd1fc71, gate-scratch/TI-main).
- TI-869: wrongPathRefused exported outside kernel.cpp's anonymous namespace
  (1b6efda98, gate-scratch/TI-main; checked). ti3's local move drops on merge.

- TI-876: 849abef67 (ccr-183cc441-doowtf; 375d20ebc, FA-24's three) is the
  FA-24 commit: merge it (standing rule). Trial merge onto f05c7c049
  conflicts only in docs/walkthrough.md (generated: regenerate). ti-fa24
  (ce9338167: hooks, wrong path, operand_ranges, pin 40b24d4) is still gating;
  TI rows a further notice when it lands. TI-870..875 name no EI.

- FA's branch merged (329f9b7da, tools/sweep-merge.sh; it carries bb07035d9
  'register: FI and EI entries'); gate-push of it started 21:24
  (job-gate-push-20261217-212445-566.log). Standing merges now: newest SWEEP-n
  source and TI's branch only. docs/dec-impl.md now in the tree; it predates
  D11/D12 -> EI-11; FA refreshed it (c851d04b3, FA rev 80), EI-11 closed.
- Scratch ti4 (scratchpad/ti4, detached): ce9338167 (ti-fa24) + ei-dec-decoder
  (bafb0d80a; kernel.cpp's SYU hunk taken from TI). ti4-build.sh builds
  build/skel-ei and the pin-40b24d4 oracles (done). Results (kr6/): 73/74
  clean under the model, cycles equal to fb9ef7c34's run (kr5/summary.txt);
  rokill wp-past-fault clean (52/26/23); dec-no-sext and dec-swap-src fail;
  13 core + 3 decode tests pass, controls fail. kOpRanges still 12 entries (no
  O-100), no F-ILLEGAL oracle. wait: 2 check failures from TI's c7e6d3afd SYU
  wake + OI's eddfbe689 (clean with CCV_OOE_IMPL=stub) -> EI-12 to TI (OI FYI).
  The real ti-fa24 merge waits on TI's answer to EI-12.

- M0 kill bins added (9de9e589e on ei-dec-model; dec_kill_pair_half,
  dec_kill_mid_crack; test kill-mid, controls kill-keeps-flag and
  kill-spares-buffer; DECSTATS prints all counters). Merged into
  ccr-f0003c42-ae1cos; gate-push started 21:35
  (job-gate-push-20261217-213542-18532.log). Kernel coverage (scratchpad
  kr8/stats2.txt): five M0 bins only in dec_test -> EI-13 to FA (rule).
- SV-hosted under the model running in ti4 (build/svh-model.out; build/skel
  -> skel-ei, CCV_SVH_RCU_RTL=0).

## Since the kill bins (EI rev 22)
- FA D12 (19) on EI-13 (FA rev 82): bench bins count once dec_test runs gated
  (dec_unit, FA-25). Done: run-tests.sh is the gated runner (4c56adf8e; min 14
  tests / 14 controls, last line exactly 'dec-test: all passed'). EI rev 22:
  the response, and EI-14 to IN (dec_unit + gate-scope). Notices sent to IN
  (session_01QPk2jw3NtEVZmPabxMgFrF) and FA. Owed: epoch_change's kernel count
  once FI's model runs at CCV_FET_HOLD=0; M0's report gives each bin's kernel
  count beside its bench count.
- TI-880 (TI rev 868) answers EI-12: 6405250af (gate-scratch/TI-wait;
  ti-fa24 + SWEEP-12): the SYU stub answers OOE if it holds the warp, FET
  nothing. Lands in TI's push after ti-fa24. Verified in ti4 (kernel.cpp from
  6405250af; runs in scratchpad/kr9): wait clean (0 cf, 1261 cycles), 74/74
  clean with cycles equal to kr6; SV-hosted under the model passes (u_dec
  late control caught). EI rev 24: TI-880 answered, EI-12 'settled; closes
  when TI's push carries 6405250af'. Notice sent to TI.
- IN-100 (IN rev 86) on EI-14: dec_unit and gate-scope in IN's 87e2a59db (out
  with IN's next full gate). IN asked for a counts line: done in ef60cf547,
  'dec-test: 14 tests, 14 controls caught' just before 'dec-test: all passed';
  IN holds 14/14 as floors, EI raises them in its own commits and rows IN.
  EI rev 23 answered; close EI-14 once 87e2a59db lands.
- TI-891 (TI rev 879): TI landed 430a88182 (ccr-183cc441-doowtf; carries
  ce9338167 ti-fa24, 6405250af EI-12 fix, 849abef67, SWEEP a1c70b703; plus
  TI-883 FET timed-wait park, TI-884 idle mark, TI-887 F7 code_bounds/asid/
  execute bit). No DEC change asked; ask: merge before the next push.
  Merged on ccr-f0003c42-ae1cos as 82c603f27 (walkthrough.md: TI's side), then
  ei-dec-decoder as 10d826222 (clean). Pre-checked in ti4 at 10d826222 (pin
  40b24d4 unchanged; kr10): 74/74 clean under CCV_DEC_IMPL=model; only wait's
  cycles moved, 1261 -> 1305 (stub DEC 1299: TI's park, not DEC); rokill
  wp-past-fault 52/26/23; dec-swap-src fails vadd; dec-no-sext fails addrneg,
  loop, divtail (passes vadd: no negative immediate); 14/14 core and 3 decode
  tests pass, every control fails. Gate-push of 10d826222: SCOPED PASS 34/34,
  pushed. EI rev 30: TI-891 answered, EI-12 closed; notice sent to TI.
  Then ei-dec-decoder (5eacb8226 + handoffs) merged as 571564212; gate-push
  started 04:48 (job-gate-push-20261218-044832-26962.log). Note check-kernel runs neither dec-no-sext nor
  dec-swap-src (main.cpp only accepts them): candidates for a TI row.
- Bookmarks: EI 30, FA 97, TI 884, IN 86, FI 36, DEC tab 61.

## Joint landing (TI-901, TI rev 889)
- TI's FI-18 push landed: 3f25615fe (ccr-183cc441-doowtf). Branch ei-dec-joint
  in the worktree = ei-dec-decoder + 3f25615fe + ei-dec-d12-20 (clean merges)
  + 112b3d005 (model bin renamed wrong_path_fault_padded, the stub's name,
  which check-kernel's FI-18 check reads). Verified (scratchpad/kr15):
  run-tests.sh 18/19; atomkill occmo3 wp-past-fault clean both impls
  (padded=1, refused=434; model 13353, stub 12615 cycles), wp-unpadded cycle
  cap both (mig_credit_wait 18773); 74/74 clean under the model, cycles equal
  to kr14. 571564212 passed and pushed; ei-dec-joint merged as 3f7d84d96,
  SCOPED PASS 34/34, pushed. EI rev 31-34: TI-901 answered, EI-15 and EI-16
  closed, EI-17 to IN (dec_unit floors 18/19; gate-scope for the decoder's
  inputs). Notices sent to TI and IN. WORK BRANCH IS NOW ei-dec-joint
  (superset of ei-dec-decoder and ei-dec-d12-20, which are retired).
- Bookmarks: EI 51, FA 110, TI 896, IN 102, FI 36, DEC tab 70 (D13 (12) closed).
- EI-18 (EI rev 35, high, to FA): Daniel asks FA to prioritize DEC's RTL
  partition; the row lists what EI needs (module split, port budgets, stage
  tags, CG groups, decoder table vs logic; decoder first is enough). Notice sent.

## TI-911 (TI rev 898): EI-19, EI-20 landed
- Main checkout: 1d47e2399 merges SWEEP source 782156840 (blocks.list: dec
  and fet lines both kept; roster: one EI line, this session, LI added),
  09daa433b merges TI's 98b99aee3 (carries e413951dd, f1e5f95e2; NOT
  5988fbd1f, 5c11792be, 83d0afaf4). check-kernel.sh conflict: took the
  sweep's AR 436 block (no MIU-model skip; MI's model has a1_entry_held),
  dropping TI's stub pin there. FIRST TRY WAS WRONG: `git checkout --ours`
  took the SWEEP's whole file and lost TI's other hunks (impl_pins default
  model, stub pins for refill-no-exec and miu-keep-credit): 11 kernel checks
  red on 159c9887d. Redone three-way (git merge-file) in 45084cc27, SCOPED
  PASS 39/39, pushed. RULE: resolve a conflicted file hunk by hunk, never
  --ours/--theirs on a file the other side also changed outside the conflict.
- ei-dec-rtl NOT merged: dec_rtl scope brings cg/ngd on dec_slot, and
  without the lead (5988fbd1f) check-ngd fails (land_rel/land_hold, NGD-5,
  NGD-3). Land ei-dec-rtl-lead (has ei-dec-rtl) when TI's FA-35 push
  ("gating now") carries 5988fbd1f; then close EI-19, EI-20 with it.
- Bookmarks: EI 56 (EI-24), TI 900, FA 110, IN 102, FI 36, DEC 70.
- ei-dec-rtl-lead merged up to 45084cc27 in /home/user/ei-rtl.

## DEC RTL (D13, DEC rev 62)
- EI-18 closed by D13; EI rev 36 answered (step 1 started). FA-32 (TI: ccv_op_dec,
  ccv_op_slots generated) and FA-33 (IN: rtl/dec in the gate) are open.
- EI-19 (EI rev 37, to TI, FA FYI): proposed ccv_op_dec_t (legality + reasons,
  opcode, attr, new ccv_op_info_t, operands gin[4]/gdst/pdst/qual[2]/imm[3]x33).
  The split: TI extracts fields; DEC forms uop fields (RTL buildUops).
  TI-903 (TI rev 891) crossed it: ccv_op_dec_t built (gate-scratch/TI-dec
  5b5482270): legal/hit/hit_multi/range_ok, opcode, format, bytes, attr, raw
  f_<field> per encoding field; ccv_op_slots_t {hit, slots, fet_kind}. EI
  adopted it (EI rev 38) and narrowed EI-19 to: generated operand roles +
  rest of OpInfo, as readers by opcode (A) or inside ccv_op_dec_t (B).
  FA ruled B (D13 (3) rev 63); TI built it (TI-904, 84a7894ba): no stand-in
  needed. EI-19 settled, closes when TI's push carries it. Layout in
  EI/rtl-conventions.md. TI-905 (e413951dd) reworked it to EI-19 (e)'s
  operands (gin/gdst/pdst/qual/imm); EI adopted it (EI rev 42). Build dec_slot
  against e413951dd in scratch only; regenerated copy in scratchpad ti905/.
- FA-34 (D13 (3) rev 64; EI rev 41 noted): dec_slot's first unit run reports
  X's receiver-to-entry NGD; limit 23 (2 kept for ~440 rows). Over 25: raise
  plane-formed role values to TI with the measured depth. Unclaimed words stay
  F-ILLEGAL; --complete stays off until sign-off.
- Conventions for writing rtl/dec: .claude/handoff/EI/rtl-conventions.md.
- dec_slot (step 1) is DONE in scratch: worktree /home/user/ei-rtl, branch
  ei-dec-rtl, d59233fc6, unpushed until TI's push carries e413951dd. Detail,
  numbers and how to rerun: .claude/handoff/EI/dec-slot.md.
- EI rev 44: EI-21 to FA (the FA-34 report: X 38.9 NGD, drop options with
  warp_id as a lead field recommended, heads 6.7 against 4, rel_n) and
  EI-22 to TI (gen-ops balanced reductions, fet_dec past-length bytes zero,
  warp_id lead field). Notices sent to both.
- TI-908 (TI rev 895): EI-20 done on gate-scratch/TI-dec f1e5f95e2 (carries
  e413951dd; TI-906 void). ei-dec-rtl bb1a80727 reads d.info's xfer,
  xfer_signed, cas, pmov; stand-in removed; bench and checks pass; rel_n met
  in both slots. gen.sh now uses f1e5f95e2's gen-ops. EI rev 45 answered.
  TI's d15d7d4d5 (MI-221, PCA shadow) merged on ei-dec-joint (12800135a).
- D13 (12) CLOSED (FA rev 110, DEC rev 70): X1/X2, take-to-send 3, ack
  bound 5 (params), n = fetch_fault ? 1 : ccv_op_slots.slots, contend's
  2.5/redirect is L1 timing (taken). Model 822f86cd3 pushed in de3f2247a.
  RTL on EI scratch: ei-dec-rtl 80dd83ecd (X1/X2 ccf6380a8, X2 pop via
  slots e386e85cf, n = slots 80dd83ecd + dec_slot_n assertion; flop-flop
  23.0, X2 20.0, X1 22.5-23.6 on TI's balanced 83d0afaf4 too: margin 1.4
  accepted, trigger = remeasure at FA-34's ~440 rows, over 25 move the
  attr/info OR planes to X2 with the hit vector registered in X1).
  ei-dec-rtl-lead (3685b7651 + merge of 80dd83ecd): the drop at the lead on
  TI's FA-35 (1) 5988fbd1f (gate-scratch/TI-bal): lw/dl flops at fv, drop
  = lv && dl; all dec_slot NGD findings clear, in-flop 10.7; control lead.
  EI rows: rev 46-51 (46 report; 47 correction; 48 TI-909/IN-118; 49 the
  lead; 50 FA rev 108; 51 pushed). TI-909: tree kept, no per-bit form.
  IN-118: land test/dec/cg-units.json + run-rtl.sh with dec_slot;
  run-formal.sh with the first proof. IN-117 closes EI-17 (status cell not
  yet set closed in the opens table).
- Next: on TI's push carrying f1e5f95e2, merge it, then ei-dec-rtl; close
  EI-19 and EI-20; drop gen.sh. On TI's push carrying 5988fbd1f: merge
  ei-dec-rtl-lead instead (it holds ei-dec-rtl). Then D13 steps 2-5.


## Open work as it stood before the move

## Open work, most urgent first
1. DEC RTL steps 2-3 IN PROGRESS on FA's D14 (DEC rev 71) and D15 (rev 72)
   (rulings on EI-23/24; EI's reply EI rev 57, the build order: D14 (1),
   D15 (1), D15 (3), D15 (2), then D14 (3) (c2), (4)). Worktree
   /home/user/ei-rtl, branch ei-dec-emit (scratch, not pushed). History of
   the branch to d65f13601: .claude/handoff/EI/history.md and the commits.
   Since: 8021ae2ab model heads = 2 default (D14 (1); S1 vadd 1,364 at 6
   and 2). 420d27262 D15 (1): dec_slot sends its offered heads' entries at
   X2 (hd_cd02h; rdip/qso/xwp selects), dec_emit flops them (hd_cd03h, gate
   per slot), lead_d from them, picked entries pe/pj flopped at E; rdp gone;
   dec_x's X1 fields a third kept copy set (xd*), rdi kept, qp per entry;
   budgets hd_cd02h 20/20 (dec_x 14.2 alone, 15.2 through the mux by probe);
   tbtop dec_emit_hd + control hdgate. 79e81c00e D15 (3): dec_emit's kill
   (kl, kc, ka, dm), kd per head loaded with the head (every head reloads
   at kl, so held heads are marked from the D side; FA's 'own flop' marking
   replaced by the reload; a kh pulse reg was 40% DCGE), hw_cd02h port
   (warps alone; budgets 11/11), tbtop dec_emit_kill_held + kmark bin
   (coverage), killx now hides kill_valid from dec_emit. d40941e7d pf from
   the flopped picks. Bench 3 seeds PASS, 20 control lines OK.
   Numbers at d40941e7d: dec_slot NGD f-f 45.3 (selection), hd out 17.9,
   hw 9.7; CG-3 74% medium on sl_en (qs copies, rdi, rdip, scnt) STILL OPEN
   (report to FA if it stays after (c2)); 45 of 64.7 flops outside rules.
   dec_emit NGD f-f 45.6, pay_d 42-44 (formation: D15 (2) next), NGD-5
   gone, NGD-7 cr_src valid_q (pre-existing: nxt reads uop_valid; fix by
   own shadow), hw in 12.0, kill mask 10.0; CG clean, 106 of 108.6 flops
   outside rules (TIGHT: cr_src's lo/count/ok/spend are 84 of them).
   Lint: only cv/cvp feedback (needs dec_emit.feedback.json signed by AR).
   bf332a678 D15 (2): dec_entry_t.lst, +64 bits an entry (no field both
   CHWM and PX leave zero holds 64; per-kind placement would mux before
   E's). X1 regs raw mask fields + CHWM nibble popcounts (probe 6.2; prefix
   sums at X1 were 13.5, too deep), X2 dec_lst 14.5 (15.6 through the hd
   mux), formation 12.3 (PX imm add split: imm[3:0]+4p, carry picks
   imm[31:4] or +1) -- under pay_d's 13, no TI-933 needed. dec_slot_lst,
   bench dec_emit_lst + control lstx (ports catch it too). Bench 3 seeds
   PASS, 18 control lines OK. CG: dec_slot 26 of 75.6 outside; dec_emit
   106 of 126.5. Unit NGD still skewed by f-f 44 (hd out 36, pay_d 27-34,
   NGD-7 on xlc/xlm/x1f): judge after D14 (3). Probe files:
   scratchpad/probe/pl.sv, pl2.sv, pf.sv.
   D14 (3) (c2) FAILS (EI-25, EI rev 58, notice sent to FA): sel_fn as
   check-ngd units (scratch units, test/zzprobe kept in scratchpad/zzprobe):
   ct flopped 38.1 (28.2 w/o fanout), dec_ct in path 41.5; step maps 17.4,
   composition+pop from map flops 19.7; bypass path (c1) 39.8 -> take to
   send 4. aa8d364c6 model: CCV_DEC_C1=1|relief (default off), stats
   c1_bypass_defer/c1_rem_defer/c1_cred_held; skeleton build/skel-c1 in
   ei-rtl; runs scratchpad/c1/{base,c1,relief}/all.txt (c1/all.sh, run.sh).
   vadd 1364 -> 1365 under c1. NEXT: report S1, 74-kernel total, six
   redirect kernels, remainder losses (chwidth.multi, ld.pred, st.pred
   kernels) to FA; then RTL (c1): per-slot candidate maps per pop (0,1,2;
   flag variant) a cycle early from queue + X1 regs, pop flop selects,
   composition from selected maps; D14 (4) assertion + 3 bins w/ controls.
   OLD NEXT: D14 (3) (c2) with the fanout term and port
   budgets; (c1) only if it fails; D14 (4) assertion and bins; a
   landing-to-send microtest on both hosts (D15 (1)); report to FA. Then
   dec_ctl (step 4), ccv_dec (step 5), REG_LATE vs the skeleton's view.
   SW-17: on SWEEP-15's release, merge it; roster.json keeps SA's session,
   SI's one entry and EI's session; gate-push.
2. (was 1) DEC RTL step 1 LANDED: pushed eeb95869e (SCOPED PASS 39/39). TI-913
   merged (263ee9315), ei-dec-rtl-lead merged (b31f63b7f, then f21e537ef
   include ccv_ops_pkg.sv, b6e96ee91 qa_en gate). Register EI rev 54: row
   re TI-913, IN-118; notices to TI, IN, FA sent. LESSONS (two red gates):
   (a) a hand-written rtl/ file that imports a generated package must
   `include it above the module: the block read (check-cg/ngd partitions)
   skips rtl/generated/; (b) the gate's module budget (2% of a unit's flops,
   smallest findings first) is not applied by --unit: sum the 'ungated' and
   'small' flops in the --unit log and keep it under 2%. dec_slot now 53 of
   61 allowed; flop-flop 24.2 (limit 25, little headroom for step 2).
   Merging gates: a hold mux does not merge (Yosys re-derives each flop's
   own enable); flops must load their next value under the shared enable,
   and the group's DCGE counts cycles on which any of them changes.
   Next: D13 step 2 (dec_emit) needs Daniel's go. Possible TI row (not raised):
   check-kernel runs neither dec-no-sext nor dec-swap-src at kernel level
   (the decoder test now gates both at word level, so low value).
2. (done) ti4 SV-hosted, TI-880 verified, TI-891 merged and pushed (10d826222).
3. d2224013b on ei-dec-decoder (after merging the push branch, 88cdc3ec1):
   run-tests.sh also runs dec_decode_test (linked with dec_decode.cpp and
   sim/skel/oracle.cpp, no skeleton build; worktree needs the sim/generated
   gens run first: gen-{event-schema,params,interfaces,ops,csr,skel}).
   Counts 18 tests / 19 controls; decoder minimums 4/5. Negative checks: min
   above count, a passing control, a dropped control each fail. After 571564212
   passes: merge into the push branch, gate-push, row IN (floors may rise to
   18/19; gate-scope should map dec_decode*, oracle.cpp, ops.json to
   dec_unit). Merge it into ei-dec-d12-20 at the joint landing.
4. D12 (20) (FA rev 93, DEC rev 60; FI-18 (a), TI-893): the hook's wrong-path
   conversion pads to the word's slots (slotsOfDecoded); break wp-unpadded.
   Done in ead97fa4e on branch ei-dec-d12-20, NOT merged: alone it overflows
   the stub fetchWrong's 1-credit charge (atomkill wp-past-fault: 567
   credit-over-share checks; clean without it; runs in scratchpad/kr11).
   EI-15 (EI rev 25, high): TI (1) land it with the slot-charging fetchWrong
   in one push, (2) one word-level slotsOfWord in stub.h for fetchWrong, the
   stub pad and the model, (3) accept wp-unpadded for both DEC impls; FA (4)
   rule whether a range/length-illegal word that matches a row pads to the
   row's slots (D12 (2); the model sends one today). Notices to TI and FA;
   FI has no session (FYI waits in the row).
   FA ruled (4) yes (FA rev 95): done in 5eacb8226 on ei-dec-decoder
   (Decoded::slots, the matched row's before length/range checks, 1 for no
   row; decoder test 'slots', control ill-unpadded; 74/74 clean, cycles
   unchanged, kr12). Independent of TI: goes in the next push. Merged into
   ei-dec-d12-20. EI rev 26 answered it and asked FA one edge: count by
   opcode alone (FET's ccv_op_attr) when the rest of the fixed mask fails
   (CHWIDTH_MULTI fixes 0xfc0000ff)?
   TI-894 (TI rev 882): TI agreed EI-15; slotsOfWord(word, len) in stub.h and
   wp-unpadded on gate-scratch/TI-fi18 (4cab0a826, parent WIP a3c9ad1ce with
   fetchWrong). TI takes EI's hunk into its push and asked for it on
   gate-scratch/EI-pad. EI switched the pad to slotsOfWord: e3a734f5a on
   ei-dec-d12-20 (needs TI's stub.h). Verified in ti4 (10d826222 + 4cab0a826
   + EI files; kr13): atomkill wp-past-fault clean both impls, wp-unpadded
   hits the cycle cap both impls in the default env (finishes under
   CCV_RAU_DEMOTE=off), 74/74 clean. EI rev 27 answered (hunk inline).
   TI-895 (TI rev 883): no gate-scratch/EI-pad push needed (mainline has no
   sim/dec/). TI's push lands both stubs (slot-charging fetchWrong + padded
   DEC stub); TI rings EI on landing. Then, in ONE merge-and-gate: merge TI's
   push, then ei-dec-d12-20 (e3a734f5a), so the model is never unpadded
   against the slot-charging fetchWrong; check atomkill wp-past-fault (clean)
   and wp-unpadded (cycle cap) under CCV_DEC_IMPL=model; gate-push.
   TI-896 (TI rev 884): EI-16 done by TI in dfbc1500b (generated
   predecodeOfWord by the opcode, bits [10:0]; slotsOfWord uses it). EI's
   14024438f on ei-dec-d12-20: Decoded::slots = slotsOfWord(w), rowSlots
   dropped, 'slots' test adds CHWIDTH_MULTI broken-upper-field (counts 3).
   Verified in ti4 (+dfbc1500b; kr14): 4 decode tests + controls, dec-test,
   74/74 clean cycles unchanged, atomkill wp-past-fault clean, wp-unpadded
   cap. EI rev 29 answered. EI-15/EI-16 close at the joint merge. FA wrote
   it as D12 (21) (DEC rev 61, FA rev 97): matches 14024438f, no change.
   FA rev 96: count by FET's predecode alone (opcode match + slot rule),
   one shared function. EI-16 (EI rev 28) asks TI to make slotsOfWord match
   by opcode, not encOfWord's full fixed mask. When it lands: Decoded::slots
   and the wp pad both call slotsOfWord, drop rowSlots, add a CHWIDTH_MULTI
   wrong-upper-bits word + control to 'slots'.
4. O-100 ranges and F-ILLEGAL kernels when they land (dec-no-range must fail).
5. Serial 8/9 (D12 (11)) once OOE decodes serial 8.
6. DEC RTL: step 1 in scratch (see 'DEC RTL'); steps 2-5 next. Remove scratch ti4 and ti905 when done.



## Front page replaced 2026-12-20 (EI-31 to EI-33: b2 withdrawn, (i) in build)

## Now (DEC RTL steps 2-3, worktree /home/user/ei-rtl, branch ei-dec-emit, scratch)
- Tip 69a789f58 (not pushed): 37909f8fc EI-27 (2) in dec_slot (FA approved,
  DEC D15 rev 75, row .128724, FA rev 142): head state a cycle late (dec_qh_t,
  six rows), candidate maps per pop selected by pop flops in bit groups (own
  kept copies), clear (kal0..4, separate regs: a vector's kept bits MERGE)
  and pti into the candidate bits, pt2 via the maps' none-load (ptz), rows
  one and-or each (dec_crows), rows' valids from kept copies (qsc, x1r),
  dec_map's head-1 select an and-or (dec_slot_am1), X0 pair bit split
  (xhp length match, xhg legal+rest), ctq under cm_en. 69a789f58: bench bin
  c1_rem2 required (696-718 a seed). Model half of FA's microtest:
  c6e4896d1 (sim/dec rem-two, controls c1-rem1, c1-rem).
- Bench: 3 seeds PASS (231048, 230576, 230876), every control caught.
- dec_slot NGD f-f 25.8-27.3 across runs (ABC noise about +-1; was 33.4):
  the pop's loop (pti/kal -> candidate select ~10 -> dec_sel ~16 -> pop
  fanout ~12 copies), X0 decode into xni/xhp (~25.5), X1's list into q
  (~25.8). Ports: sm out 8.7, sl_sm in 19.7 (sum 28.4 across slots: the
  cross-slot selection, D14 (3)), sl_cc in 23.7-24.6, hd 9.3, hw 9.3.
  CG: 55 of ~105 outside; one CG-3 (cm_en's cycle after reset, idle).
- Tools: scratchpad/crit.py <blif> [n] [side] (worst paths with fanout;
  LAT=<re> prints D arrivals); scratchpad/ends.py <blif> [lim] (endpoints
  over lim by flop name). Unit build kept at build/ngd/u_dec_slot/map.blif
  (CCV_KEEP_UNIT_BUILD=1).
- Bookmarks: EI 60, FA 142, SW 54, TI 922, IN 124, FI 66, DEC 72.

## Open work, most urgent first
0. Answer FA's D15 rev 75 (row .128724) in the EI tab after merging the
   newest SWEEP (64be2e6ad); then notify FA. Then: dec_slot NGD to 25
   (selection loop: FA if it stays), port budgets (sl_cc, sl_sm,
   dec_emit's sm), dec_emit pay_d by D15 (1)'s picked-entry flops, the
   AR row for dec_emit.feedback.json, dec_ctl (step 4), ccv_dec (step 5).
1. DEC RTL steps 2-3 IN PROGRESS on FA's D14 (DEC rev 71) and D15 (rev 72)
   (rulings on EI-23/24; EI's reply EI rev 57, the build order: D14 (1),
   D15 (1), D15 (3), D15 (2), then D14 (3) (c2), (4)). Worktree
   /home/user/ei-rtl, branch ei-dec-emit (scratch, not pushed). History of
   the branch to d65f13601: .claude/handoff/EI/history.md and the commits.
   Since: 8021ae2ab model heads = 2 default (D14 (1); S1 vadd 1,364 at 6
   and 2). 420d27262 D15 (1): dec_slot sends its offered heads' entries at
   X2 (hd_cd02h; rdip/qso/xwp selects), dec_emit flops them (hd_cd03h, gate
   per slot), lead_d from them, picked entries pe/pj flopped at E; rdp gone;
   dec_x's X1 fields a third kept copy set (xd*), rdi kept, qp per entry;
   budgets hd_cd02h 20/20 (dec_x 14.2 alone, 15.2 through the mux by probe);
   tbtop dec_emit_hd + control hdgate. 79e81c00e D15 (3): dec_emit's kill
   (kl, kc, ka, dm), kd per head loaded with the head (every head reloads
   at kl, so held heads are marked from the D side; FA's 'own flop' marking
   replaced by the reload; a kh pulse reg was 40% DCGE), hw_cd02h port
   (warps alone; budgets 11/11), tbtop dec_emit_kill_held + kmark bin
   (coverage), killx now hides kill_valid from dec_emit. d40941e7d pf from
   the flopped picks. Bench 3 seeds PASS, 20 control lines OK.
   Numbers at d40941e7d: dec_slot NGD f-f 45.3 (selection), hd out 17.9,
   hw 9.7; CG-3 74% medium on sl_en (qs copies, rdi, rdip, scnt) STILL OPEN
   (report to FA if it stays after (c2)); 45 of 64.7 flops outside rules.
   dec_emit NGD f-f 45.6, pay_d 42-44 (formation: D15 (2) next), NGD-5
   gone, NGD-7 cr_src valid_q (pre-existing: nxt reads uop_valid; fix by
   own shadow), hw in 12.0, kill mask 10.0; CG clean, 106 of 108.6 flops
   outside rules (TIGHT: cr_src's lo/count/ok/spend are 84 of them).
   Lint: only cv/cvp feedback (needs dec_emit.feedback.json signed by AR).
   bf332a678 D15 (2): dec_entry_t.lst, +64 bits an entry (no field both
   CHWM and PX leave zero holds 64; per-kind placement would mux before
   E's). X1 regs raw mask fields + CHWM nibble popcounts (probe 6.2; prefix
   sums at X1 were 13.5, too deep), X2 dec_lst 14.5 (15.6 through the hd
   mux), formation 12.3 (PX imm add split: imm[3:0]+4p, carry picks
   imm[31:4] or +1) -- under pay_d's 13, no TI-933 needed. dec_slot_lst,
   bench dec_emit_lst + control lstx (ports catch it too). Bench 3 seeds
   PASS, 18 control lines OK. CG: dec_slot 26 of 75.6 outside; dec_emit
   106 of 126.5. Unit NGD still skewed by f-f 44 (hd out 36, pay_d 27-34,
   NGD-7 on xlc/xlm/x1f): judge after D14 (3). Probe files:
   scratchpad/probe/pl.sv, pl2.sv, pf.sv.
   D14 (3) (c2) FAILS (EI-25, EI rev 58, notice sent to FA): sel_fn as
   check-ngd units (scratch units, test/zzprobe kept in scratchpad/zzprobe):
   ct flopped 38.1 (28.2 w/o fanout), dec_ct in path 41.5; step maps 17.4,
   composition+pop from map flops 19.7; bypass path (c1) 39.8 -> take to
   send 4. aa8d364c6 model: CCV_DEC_C1=1|relief (default off), stats
   c1_bypass_defer/c1_rem_defer/c1_cred_held; skeleton build/skel-c1 in
   ei-rtl; runs scratchpad/c1/{base,c1,relief}/all.txt (c1/all.sh, run.sh).
   vadd 1364 -> 1365 under c1. NEXT: report S1, 74-kernel total, six
   redirect kernels, remainder losses (chwidth.multi, ld.pred, st.pred
   kernels) to FA; then RTL (c1): per-slot candidate maps per pop (0,1,2;
   flag variant) a cycle early from queue + X1 regs, pop flop selects,
   composition from selected maps; D14 (4) assertion + 3 bins w/ controls.
   OLD NEXT: D14 (3) (c2) with the fanout term and port
   budgets; (c1) only if it fails; D14 (4) assertion and bins; a
   landing-to-send microtest on both hosts (D15 (1)); report to FA. Then
   dec_ctl (step 4), ccv_dec (step 5), REG_LATE vs the skeleton's view.
   SW-17: on SWEEP-15's release, merge it; roster.json keeps SA's session,
   SI's one entry and EI's session; gate-push.
2. (was 1) DEC RTL step 1 LANDED: pushed eeb95869e (SCOPED PASS 39/39). TI-913
   merged (263ee9315), ei-dec-rtl-lead merged (b31f63b7f, then f21e537ef
   include ccv_ops_pkg.sv, b6e96ee91 qa_en gate). Register EI rev 54: row
   re TI-913, IN-118; notices to TI, IN, FA sent. LESSONS (two red gates):
   (a) a hand-written rtl/ file that imports a generated package must
   `include it above the module: the block read (check-cg/ngd partitions)
   skips rtl/generated/; (b) the gate's module budget (2% of a unit's flops,
   smallest findings first) is not applied by --unit: sum the 'ungated' and
   'small' flops in the --unit log and keep it under 2%. dec_slot now 53 of
   61 allowed; flop-flop 24.2 (limit 25, little headroom for step 2).
   Merging gates: a hold mux does not merge (Yosys re-derives each flop's
   own enable); flops must load their next value under the shared enable,
   and the group's DCGE counts cycles on which any of them changes.
   Next: D13 step 2 (dec_emit) needs Daniel's go. Possible TI row (not raised):
   check-kernel runs neither dec-no-sext nor dec-swap-src at kernel level
   (the decoder test now gates both at word level, so low value).
2. (done) ti4 SV-hosted, TI-880 verified, TI-891 merged and pushed (10d826222).
3. d2224013b on ei-dec-decoder (after merging the push branch, 88cdc3ec1):
   run-tests.sh also runs dec_decode_test (linked with dec_decode.cpp and
   sim/skel/oracle.cpp, no skeleton build; worktree needs the sim/generated
   gens run first: gen-{event-schema,params,interfaces,ops,csr,skel}).
   Counts 18 tests / 19 controls; decoder minimums 4/5. Negative checks: min
   above count, a passing control, a dropped control each fail. After 571564212
   passes: merge into the push branch, gate-push, row IN (floors may rise to
   18/19; gate-scope should map dec_decode*, oracle.cpp, ops.json to
   dec_unit). Merge it into ei-dec-d12-20 at the joint landing.
4. D12 (20) (FA rev 93, DEC rev 60; FI-18 (a), TI-893): the hook's wrong-path
   conversion pads to the word's slots (slotsOfDecoded); break wp-unpadded.
   Done in ead97fa4e on branch ei-dec-d12-20, NOT merged: alone it overflows
   the stub fetchWrong's 1-credit charge (atomkill wp-past-fault: 567
   credit-over-share checks; clean without it; runs in scratchpad/kr11).
   EI-15 (EI rev 25, high): TI (1) land it with the slot-charging fetchWrong
   in one push, (2) one word-level slotsOfWord in stub.h for fetchWrong, the
   stub pad and the model, (3) accept wp-unpadded for both DEC impls; FA (4)
   rule whether a range/length-illegal word that matches a row pads to the
   row's slots (D12 (2); the model sends one today). Notices to TI and FA;
   FI has no session (FYI waits in the row).
   FA ruled (4) yes (FA rev 95): done in 5eacb8226 on ei-dec-decoder
   (Decoded::slots, the matched row's before length/range checks, 1 for no
   row; decoder test 'slots', control ill-unpadded; 74/74 clean, cycles
   unchanged, kr12). Independent of TI: goes in the next push. Merged into
   ei-dec-d12-20. EI rev 26 answered it and asked FA one edge: count by
   opcode alone (FET's ccv_op_attr) when the rest of the fixed mask fails
   (CHWIDTH_MULTI fixes 0xfc0000ff)?
   TI-894 (TI rev 882): TI agreed EI-15; slotsOfWord(word, len) in stub.h and
   wp-unpadded on gate-scratch/TI-fi18 (4cab0a826, parent WIP a3c9ad1ce with
   fetchWrong). TI takes EI's hunk into its push and asked for it on
   gate-scratch/EI-pad. EI switched the pad to slotsOfWord: e3a734f5a on
   ei-dec-d12-20 (needs TI's stub.h). Verified in ti4 (10d826222 + 4cab0a826
   + EI files; kr13): atomkill wp-past-fault clean both impls, wp-unpadded
   hits the cycle cap both impls in the default env (finishes under
   CCV_RAU_DEMOTE=off), 74/74 clean. EI rev 27 answered (hunk inline).
   TI-895 (TI rev 883): no gate-scratch/EI-pad push needed (mainline has no
   sim/dec/). TI's push lands both stubs (slot-charging fetchWrong + padded
   DEC stub); TI rings EI on landing. Then, in ONE merge-and-gate: merge TI's
   push, then ei-dec-d12-20 (e3a734f5a), so the model is never unpadded
   against the slot-charging fetchWrong; check atomkill wp-past-fault (clean)
   and wp-unpadded (cycle cap) under CCV_DEC_IMPL=model; gate-push.
   TI-896 (TI rev 884): EI-16 done by TI in dfbc1500b (generated
   predecodeOfWord by the opcode, bits [10:0]; slotsOfWord uses it). EI's
   14024438f on ei-dec-d12-20: Decoded::slots = slotsOfWord(w), rowSlots
   dropped, 'slots' test adds CHWIDTH_MULTI broken-upper-field (counts 3).
   Verified in ti4 (+dfbc1500b; kr14): 4 decode tests + controls, dec-test,
   74/74 clean cycles unchanged, atomkill wp-past-fault clean, wp-unpadded
   cap. EI rev 29 answered. EI-15/EI-16 close at the joint merge. FA wrote
   it as D12 (21) (DEC rev 61, FA rev 97): matches 14024438f, no change.
   FA rev 96: count by FET's predecode alone (opcode match + slot rule),
   one shared function. EI-16 (EI rev 28) asks TI to make slotsOfWord match
   by opcode, not encOfWord's full fixed mask. When it lands: Decoded::slots
   and the wp pad both call slotsOfWord, drop rowSlots, add a CHWIDTH_MULTI
   wrong-upper-bits word + control to 'slots'.
4. O-100 ranges and F-ILLEGAL kernels when they land (dec-no-range must fail).
5. Serial 8/9 (D12 (11)) once OOE decodes serial 8.
6. DEC RTL: step 1 in scratch (see 'DEC RTL'); steps 2-5 next. Remove scratch ti4 and ti905 when done.

## Front page 'Now' as of 7a2b50f6d (DEC rev 77 (i) in build), moved here 2026-12-20

## Now (DEC RTL, worktree /home/user/ei-rtl, branch ei-dec-emit, scratch, not pushed)
- Tip c4cf0d15c (merge of d27aebebf: SWEEP-15's source 64be2e6ad and the
  Pidx/BAR_INIT fix) + uncommitted DEC rev 77 (i) (EI-33). Since 69a789f58:
  1c1d6492c, 94437b416, f93f60838, b4c5bb696, 8c86787fc (dec_slot depth);
  81296c10d (port budgets); ce7c78683 (dec_emit.feedback.json signed by
  FA, EI-29); 8023c0782 (merge TI's af608e8da, TI-937); ab91376e2 (model
  CCV_DEC_WALK=b2|b1 arms, walk-reach test); 6fc375691 (dec_emit PX imm,
  pay_d within 16; ptp from ptr, NGD-7); 80f235e9f (bench: EI-28 directed
  run, L = 1..5, controls no-hold, c1-rem1).
- DEC rev 77 (i), in build (FA rev 148; EI-33): each dec_slot sends its
  four candidate maps (cmp flops, sm_cd02h 4x126), smn (none: ptp|kal4) and
  bz (its busy term with its leads lvp). Each receiver (dec_slot g_rs,
  dec_emit g_rx) selects with its own one-hot copies {pop2, pop1, pop0&flag,
  pop0&!flag}, NRG=8 groups, from its own selection. dec_slot gates the
  copies per sender (bzr | copy not at none); dec_emit under its sl_en.
  dec_slot's tables (ctq) now load under cm_en | ebz (any slot's bz a cycle
  before): an idle receiver's stale tables made its copies wrong (found by
  dec_rx_copy on the first run). Bench top: dec_rx_copy (each copy ==
  {pso, dec_emit fl}, each selected map == the sender's smi), bins rxc[0..3]
  (required), control copyx (build CCV_CTL_DEC_COPYX; cg-build.sh takes
  DEC_VL_DEFINES). Port budgets: sm/sl_sm 0, smn/sl_smn 2.
  Seed 1 PASS, bins 93462/18942/43258/36740. Next: the full run-rtl,
  check-ngd both units (not beside the main gate), check-cg (gates and
  ungated: bzr x3, ebz, lvp x2), then commit, row FA with the numbers.
- b2 (EI-30) withdrawn by FA (rev 148); the full walk stays. ei-b2-rtl
  176f44291 kept for reference only.
- Main checkout: d27aebebf pushed (SCOPED PASS; carries SWEEP-15's source
  64be2e6ad and TI-862 (9)'s Pidx and BAR_INIT imm in DEC).
- Bookmarks: EI 66, FA 149, AR 593, SW 60, TI 924, IN 124, FI 66, DEC 79.

