# EI handoff (DEC implementation)

EI builds DEC's cycle-accurate model (sim/dec/), later rtl/dec/, against
FA's spec. Session session_01QPk2jxdcwgxmjTki7d4e5s; push branch
`ccr-f0003c42-ae1cos` (custom-cuda-core). Spec: DEC tab D12 (rev 55; (13)-(15) added) wins
over D11, D10, D9; docs/dec-impl.md, docs/fet-impl.md (FA's branch).
Register tab EI, node 91c71b6a-6a49; EI writes only there and mints EI-n.
History and older register notes: .claude/handoff/EI/history.md.

## Working rules beyond CLAUDE.md (Daniel, 2026-12-17)
- Merge FA's `ccr-6ab7d45c-wdow9c` once it carries `register: FI and EI
  entries` (tools/sweep-merge.sh). After that only the newest SWEEP-n source,
  plus TI's branch once TI names the FA-24 commit (ops.json slots/fet_kind).
  Merge commits only, never a rebase.
- EI raises register rows without asking (standing permission).
- Never `git fetch origin` (all) then read FETCH_HEAD: fetch by name.
- Never write the main checkout while its gate runs: work in the worktree
  /home/user/ei-dec.
- notice.py has no FA prefix on this branch: FA is
  session_01QPk2jxMKvAaEL9GZtTCYRW (hand-format FA's notice as TI's);
  TI is session_01J4Yp3xeV6DJtgCtcoqVsAq.


## Now (DEC RTL landed; worktree /home/user/ei-rtl, branch ei-dec-emit at 4b33391a2)
- CURRENT (newest first; the older bullets below are history):
  - LANDED DEFAULT + REMTWO: fd0695f48 on ccr-f0003c42-ae1cos (SCOPED
    PASS 14/40; merge ca1bd53df of ei-dec-emit 9e0d3d0b4). check-sv-hosted
    DEC section PASS (L = 6, 3; c1-rem1 fails on both hosts). EI-57 (EI
    rev 90, TI, FA) is the landing row with the cap answer (25.05, not
    dropped); TI and FA notified. NEXT: TI flips (TI-1027); then update
    dec_block.cpp's "stub stays the default until M0" comment and rerun
    model tests, run-rtl, every kernel, check-sv-hosted. Bookmarks: FA
    262, EI 90, TI 1014, DEC 101.
  - DEFAULT SWITCH (EI-52, EI rev 85): TI-1027 (TI rev 1014) switches in
    024b0215a's shape (+ gate-scope sim/dec -> rcu_ls) once FA confirms;
    FA rev 259: the M0 bar is met but for item 2's remTwo microtest in both
    hosts, "EI lands it, with its negative control, in check-sv-hosted,
    and TI's flip follows in the next push". EI-53 (EI rev 86, FA, TI FYI)
    asks which form becomes the default: the model's Config is c1 = 0 /
    parts 7, the RTL c1 = 1 / parts 15; EI recommends c1 = 1 / 15 with a
    79-kernel rerun. FA rev 260 (DEC rev 101): (a). Default c1 = 1 /
    parts 15 IN THE SAME PUSH as the microtest; c1 = 0 never a default or
    a reported figure. Rerun 79 kernels + check-sv-hosted; report S1 and
    total vs the stub beside EI-49's c1 = 0 figures. Bar: S1 within 0.2%
    of the stub, total within 0.2% of EI-26/27's accepted (+0.68% on 74;
    S1 1364 -> 1365). Past it: back to FA before TI flips. Microtest plan
    accepted; CCV_DEC_LANES never in reported runs. The c1_rem2 "bin":
    DEC's bins are not in TI's kCoverBins, so the atEnd check holds it.
  - DEFAULT DONE in worktree: dec_core.h c1 = 1 / parts 15; dec_test.cpp
    walkBase() (c1 0 / parts 7) for the walk-timed tests (21 tests, 25
    controls). 79 kernels ($S/m0c1.sh -> m0c1.tsv), all 237 runs clean:
    S1 stub 1363 / c1=0 1366 / default 1367 (+0.29%, PAST FA's 0.2%);
    total 171,910 / 174,389 / 175,495 (default over c1=0 +0.63%, in bar).
    Cause traced: the stub's take-to-send is 0 (kernel.cpp 5585-5598), the
    model's 3 / 4; vadd's trace = the stub's +4 from cycle 1076. EI-54 (rev
    87) and EI-55 (rev 88) to FA, TI FYI: FA decides before TI flips. The
    push goes either way.
  - FA rev 261: (c1)'s cost accepted, PUSH default + microtest; flip held
    until the stub-gap move since EI-49 is explained. FA misread EI-49's
    -0.388% (old vs new pointer rule) as a stub gap. EI-56 (rev 89):
    192f0a613 stub 171,869 / model c1=0 173,972 (+1.224%), now +1.442%;
    S1 +3 on both; sim/dec unchanged; move = contend +485, stream -103.
    contend gap -575 / +654 (d3c71ed2d) / -90 (9df429085). vadd bins all
    0 at c1=0. FA rev 262: trace accepted, drift withdrawn, bisect stopped
    (worktree ei-49 removed). NEXT: check-sv-hosted (after the cap gate),
    commit, merge, gate-push; landing row EI-57 (with the cap answer):
    TI flips after it.
  - remTwo microtest + default: committed 9e0d3d0b4 on ei-dec-emit:
    test/kernels/remtwo (SRD, MOVI48, 4 SETP, ST_PRED_G 15, CHWIDTH_MULTI
    65535, LD_PRED_G 15, ST_PRED_G 15, C_EXIT); dec_block.cpp
    CCV_DEC_LANES=L (lanes >= L uncredited), atEnd check (placements 3
    apart, non-last fill L, span 3k-2, c1_rem2 = sum k-1; refuses without
    c1=1 + parts bit 8; "no crack ran" when finished), CCV_DEC_BREAK=c1-rem1
    (control by env: main.cpp's --break list is TI's); dec_core.h config().
    check-sv-hosted section "DEC remainder at 3k - 2" (L 6, 3, both
    controls). Skeleton: L=6 c1_rem2 2 clean, L=3 10 clean (0x1020/0x1024
    decoded twice: the chwidth's refetch); controls fail 2k-1. DEC model
    tests pass. NEXT: check-kernel (running), SV host build + the section
    once the gate is done (-j 0 build: not beside a gate), commit, merge
    into ccr, gate-push, row to FA + TI (EI-56, with the cap answer).
  - LANDED: ccr-f0003c42-ae1cos pushed at 360c601c3 (SCOPED PASS, 29 of
    40 sections) = SWEEP 06245bab4 + ei-dec-emit 12c597801 (merge
    f2d60e4b3): dec_slot, dec_emit, dec_ctl, ccv_dec, test/dec. First gate
    (dfd5ecddb) failed cg on DEC only: RST-2 (u_cg/u_csr_hdr on raw rst_n,
    now kill_detect_rst_cd01h_n) and three whole-DEC bench builds
    OOM-killed side by side (cg-build.sh now builds once per input hash in
    build/dec-cg-bench under flock at CCV_JOBS=2). EI-51 (EI rev 84, Needs
    FA, IN FYI) reports the landing with FA rev 185 (7)'s figures and
    closes EI-50; FA and IN notified. FA rev 258 accepted it (FA-38
    closes; block CG 246/13,410 = 1.83%, 22 flops spare: weigh any new
    ungated flop against the block's 2%; DEC rev 100 has RST-2). FA asked
    the 25.15 interim entry shrink or go: without it check-ngd still
    reports sl_sm 25.0 over (raw in 25.005..25.05), so cap 25.05
    (ei-dec-emit 9a22c4a06), gate-push. NEXT on pass: EI-52 to FA.
    FA-47 / TI-1008 (checkpoint_id 3 bits, TI's gate-scratch/TI-ckpt
    889dc56c4, lands with OOE): DEC passes it through (model copies by
    name; RTL widths from generated types); confirm on TI's landing
    (model tests, run-rtl, kernels), no row needed unless it breaks.
  - IN-178 (IN rev 159) answered EI-50: INTERIM_BASELINE['dec_slot']
    {'NGD-3 sl_sm_cd02h': 25.15} only, c2551ab4d (pushed 9ca35bf39 on
    IN's ccr-3b6f25a5-rzr9cy); IN verified key+entry pass on ae6d80bfb,
    either alone fails. EI's entry STAGED: ei-dec-emit 591c626c6
    (rtl/ngd-ratchet.json interim dec_slot 25.15; gate-scratch/EI). NEXT:
    the SWEEP carrying c2551ab4d -> merge it into ei-dec-emit, then
    ei-dec-emit into ccr-f0003c42-ae1cos, gate-push, landing row EI-51.
  - 2026-12-24: IN-152 ARRIVED in SWEEP 40eaa31b4 (main checkout now at
    it). ei-dec-emit = ae6d80bfb (merge of 40eaa31b4 + FA's ccp_cd01h
    copy_of entry; gate-scratch/EI). Lint clean on it. check-ngd dec_slot
    still reports NGD-3 sl_sm_cd02h 25.0 over => EI-50 (EI rev 83) asks IN
    to activate IN-149: INTERIM_BASELINE['dec_slot'] {'NGD-3
    sl_sm_cd02h': 25.15}; IN and FA notified. NEXT when IN's commit is in
    a SWEEP: merge it, add rtl/ngd-ratchet.json "interim" dec_slot
    {"NGD-3 sl_sm_cd02h": 25.15} (unless IN writes both), merge
    ei-dec-emit into ccr-f0003c42-ae1cos (trust-report.md conflicts:
    take either side, regen rewrites it), gate-push, then the landing row
    EI-51 with FA rev 185 (7)'s items, IN FYI.
  - FA rev 185 (DEC rev 99) accepted EI-49 in full: M0 accepted (from
    now on the kernel bound is read on all 79 of build/oracle, not 74);
    sample point (ne at the cycle's start) written into D11 (5); widened
    dec_kill_wake, both ka/kac kept, the CG_LIVE-override child
    measurement accepted. FA-38 closes on the LANDING ROW (EI-50), which
    must carry FA rev 185 (7): ccv_dec 176 flops / 170 in 2 gates / 6 of
    7 outside (nothing more without FA) / NGD 5.0 / 3.2 / 211 cells;
    dec_emit 23.1 / 23.9 and its ops-cone figure vs 24.4 (MEASURED: none:
    dec_emit calls no ccv_op_attr/ccv_op_slots/ccv_op_dec, grep; rev 93's
    bar names dec_slot's cones only); dec_slot three runs on the landed
    source (f2f, ops cones via scratchpad cone_max.py, sl_sm; cap 25.1)
    -- DONE on 192f0a613 (dec_slot.sv unchanged since f928ceebc): 24.5
    f2f / 25.0 sl_sm (check-ngd reports NGD-3 over => write sl_sm's
    ratchet entry at landing) on 5 runs; ops cones 23.7 x3 on the UNIT
    netlist build/ngd/u_dec_slot/map.blif (x1dm[354]). NB the converge
    netlist h_u_dec_slot/*/map.blif reads 24.6 (x1dm[199]) by the same
    tracer; check-ngd reports only the unit's. Say both. dec_ctl + CSR hdr as
    given; lint's verdict on the ccp_cd01h copy_of entry (after IN-152's
    SWEEP); a one-line contend trace; IN in Needs as FYI (check-cg's
    1,000-edge floor is why --cg holds the gate open).
    CONTEND TRACE (done, scratch trace reverted): DEC's selection starved
    nobody under either pointer (head-unsent cycles 13 old / 5 new of
    ~7.5k; longest wait 2 cycles both; sends per slot within 4%). What
    differs: after an empty cycle the free pointer sat on a slot holding
    the resuming head at 88 of 1073 resumes, the held one at 272 of 955,
    so the old one put a different warp's uop first after each gap. The
    -8.2% is phase, not fairness: initial pointer 0..3 gives new
    6924/7595/7030/7099, old 7543/7249/7099/7284 (spread ~9% either
    rule; means -1.8%). No model test warranted.
  - FA rev 181/182 (DEC rev 96): outcome 1 accepted (sl_sm 25.0 meets
    the rule: write its ratchet entry only if check-ngd reports it over
    on the landed source); (P) accepted (ack/ackp ungated on core_clk,
    dropped by kill_valid in D; ka + epoch copy gated in ccv_dec; dec_ctl
    reads ka copy as data; 6 of 7 outside, nothing more without FA; kill
    epoch 2 bits). FA rev 182 signs ccp_cd01h for dec_emit.feedback.json:
    "ccp_cd01h": {"copy_of": "cc_cd01h", "by": "FA", "date": "2026-12-21",
    "why": "cc_cd01h's (* keep *) port copy, which the depth rule requires
    (a register that drives an output is copied); same next value, same
    block and clock, no enable, so its reads are cc_cd01h's on the loop FA
    signed (FA rev 144, EI-29; FA rev 177, EI-43; IN-152)."} -- stands
    only if lint verifies it; needs IN-152 (a79ab452c, pushed 1defe4b0e on
    ccr-3b6f25a5-rzr9cy) via a SWEEP or Daniel's one-off merge.
  - FA rev 183 (DEC rev 98) ruled EI-48: (B). The pointer steps only on a
    cycle some tier-1 slot holds an entry; add gated => no slot occupied
    + control; rerun M0, S1 <= 0.2% / 74 <= 0.5% are FA's call on numbers
    only, larger goes back to FA. Two gates accepted; nokw good. Landing
    row must give ccv_dec CG, NGD, cells.
    DONE 7ebddbdae (ei-dec-emit, backed up to gate-scratch/EI): dec_emit
    ptr += (ne != 0) (new input ne_cd02h from dec_slot); model steps when
    some buf_ is nonempty at the cycle's start (probe: matches ne bit for
    bit, 0 of 10k; sel/post do not); ccv_dec dec_gated_empty assertion +
    CCV_MUT_DEC_QUIESCE_HELD control (dec_ctl) in run-rtl; model test
    pointer-holds (control free-pointer); oldest test steps to ptr 1.
    dec-test PASS (17 tests, 20 controls). Kernels (scratchpad ptrb/,
    old rule via a reverted scratch env): all 79 clean both; total
    174637 -> 173959 (-0.388%); S1 vadd 1364 -> 1364; contend -8.2%,
    stream -0.95%, 6 others within 0.5%.
    THEN (to 192f0a613): dec_kill_wake widened to kvq || ka != 0 (nokw
    had tripped dec_ctl_ka_copy first); dec_ctl's qheld control as a
    localparam (lint stage); ka and kac both (* keep *) (synthesis had
    merged them: gate 5 -> 8); --cg bench forces u_cg.cg_override
    (cg_hold) so the children's idle sees edges; ccv_dec includes
    dec_sel.svh (check-ngd's per-file read). ALL PASS: run-rtl (28
    controls; gated 881/872/837, gkill 39/33/35), check-sv-hosted with
    CCV_DEC_IMPL=model, check-cg ccv_dec (176 fl, 170 in 2 gates, 6 out,
    211 cells) / csr_hdr_dec (198) / dec_ctl (36) / dec_emit (87855) /
    dec_slot (88171), check-ngd ccv_dec 5.0/3.2, dec_ctl 3.7/4.5, dec_emit
    23.1/23.9; lint only ccp_cd01h. EI-49 (EI rev 82, FA notified) gives
    FA every number. WAITING: FA's answer to EI-49; IN-152 in a SWEEP,
    then the landing (ccp_cd01h entry, lint, gate-push, landing row).
  - STEP 5 WIP COMMITTED db41e6911 on ei-dec-emit (backed up to
    gate-scratch/EI; probe reverted): rtl/dec/ccv_dec.sv interim top
    (+ ccv_dec.tp.txt: tp_ctl, controls under CCV_DEC_BENCH_CTL;
    CCV_MUT_DEC_NO_KILL_WAKE + dec_kill_wake assertion = nokw control,
    caught at 20k), dec_ctl now wake hold + quiesced only, bench wraps
    ccv_dec, csr_hdr_dec + ccv_dec CG units, nokw in run-rtl. Lint clean
    but the known L23 on ccp_cd01h. run-rtl RED on the RR pointer: it
    freezes while the gate is shut, the model's moves every cycle.
    EI-48 (EI rev 81, FA notified) asks FA: (A) 2-bit core_clk phase
    counter in ccv_dec, dec_emit ptr loads it (7 of 7; CCV-L22 needs IN),
    (B) advance only when a tier-1 slot holds an instruction (D11 (5)
    change, model too, rerun M0), (C) model models the gate. EI
    recommends A else B. With the model following the RTL pointer: 3
    seeds x 100k PASS, all controls caught. NEXT after FA's ruling:
    implement, run-rtl, check-cg (ccv_dec, csr_hdr_dec, dec_ctl),
    check-ngd, lint, cells.
    Stray file /dec_core.h.orig (bash $S unset; rm refused): tell Daniel.
  - EI-47 (EI rev 80; FA notified), answering FA rev 180 (DEC rev 94: try
    X1 word copies w/o one-hot; outcomes 1/2/3; ack clear at kvq; credits
    home made spec): f928ceebc = 16e9c421f (rh: xhl's own word copy, 48
    flops, own ccv_op_slots, dec_slot_slh; rsz: reset copy for the maps'
    ptz|rst select) + rename (mz_rst_r02h, CCV-L29). dec_slot 24.5 f2f /
    25.0 sl_sm x4, ops cones <= 23.7 (scratchpad cone_max.py, over.py);
    run-rtl PASS same counts; CG 108/123.3; lint known L23. => outcome 1:
    land with sl_sm entry 25.1 (IN-149 form) once EI-43 clears.
    Ack: clear at kvq not free (CG-5; still stale at kv+1). BUG to fix:
    kill epoch is CCV_P_W_KILL_EPOCH = 2, dec_ctl/bench use fetch's 3.
    Asked (P): ack (cleared by kill_valid, low at kv+1 = model), ka and
    epoch copy in ccv_dec on core_clk (gate kv_q | ka!=0); dec_ctl keeps
    wake hold + quiesced. vs (Q) keep kc. Building ccv_dec with (P)
    unless FA says otherwise. Bar now (rev 179): ops-cone endpoints <=24.4
    x3, others 25.0.
  - EI-46 (EI rev 79; FA notified): rev 92 + dec_ctl results; dec_slot
    25.1 f2f (xhl endpoint) / 25.1 sl_sm x3 on 50aa5d181 (run32), so the
    rev 158 waiver entry for sl_sm is due at landing. xhl one-hot on it:
    25.3 (receivers' loop cp -> select -> sel -> pov -> cp). Tried a
    second receiver select for smv0 (smrb): 25.0/25.2 smn, +7.5k cells,
    not kept (scratchpad var_xhl_smrb.patch). Findings: selected map bit
    fo21 per selection; own pop bit 1 has no v0 term, so NV versions
    collapse to one fo42 net (34 psg + 8 ps). Asked A (land 50aa5d181,
    xhl 25.1 named for AR; recommended) / B (one-hot, 25.3) / C (own pop
    twice). Also asked: ack clear at kc vs kvq; credits home in
    quiesced. WAITING on FA; meanwhile step 5 (ccv_dec).
  - 50aa5d181: kvq/kmq arrival 0.0 budgets (dec_slot, dec_emit ngd.json).
  - 076d32648 / 685c08258: dec_ctl (D13 step 4, DEC rev 92): own kc
    flop of kvq; ka (dec_slot's copy) + ack/ackp + ke/kep under one gate
    (rst|kc|ka!=0, 10 flops); ack set at ka==2 (high at kv+3+LAT, the
    model's ack_at), cleared at kc (kv+3: stale old-epoch level, the bench
    allows kv+1..kv+2); epoch = keq at every enabled edge. wo/wop =
    wkq | any ne; quiesced q = !(fv|bz|ebz|kvq|kc|ka|wkq|wo). dec_emit:
    new ebz_cd03h (bz|bzq|want|link credit not home: a credit returned
    while gated is lost; tell FA). dec_emit ct: full dec_ct flop again,
    gated on change (ct_en = rst | cc != ctc; ctc 6-bit every cycle)
    after the 6-bit cut gave 31.9 f2f / smn 25.1.
  - 8850c83e9: DEC rev 92 kill rework in dec_slot/dec_emit (ports kvq,
    kmq, kill_warp_mask; own kc <= kvq; kr/kx/kq/kqp/kxp every cycle; km
    gone), dec_slot reset ternaries (CG form), bench models ccv_dec's
    detector. CG at it (variant B): dec_slot 107/122.4, dec_emit
    115/140.1 PASS.
  - Bench: quiet windows (last 40 of every 1000 cycles) so quiesced is
    exercised; bins acks and quiesced required; controls late-ack,
    quietx, kax added; all caught; seed 1 223388 uops (stimulus changed).
  - Lint: only ccp_cd01h's L23 (EI-43, waits on IN's copy_of form).
  - In flight: scratchpad/run29.sh (run-rtl, check-cg dec_ctl/dec_emit/
    dec_slot, check-ngd dec_ctl, dec_emit, dec_slot kept build). Then 2
    more NGD runs each, row EI-46 to FA (results + credits-home in
    quiesced + ack drop at kc), then step 5 (ccv_dec).
- DEC rev 83 (FA-38, FA rev 160): no AR yet; EI closes both units inside
  the rules. Bar <=24.5 flop to flop, both units, two consecutive
  check-ngd runs. dec_emit: em select copies split by consumer (fewest
  with margin, <=~800 flops OK); dec_slot: per-output-group pair bits,
  each <=16. Report what grew dec_emit's cells 47% (59,485 -> 87,554),
  share terms where no depth cost. beta stays the fallback.
- 44600a50b on ei-dec-emit (on gamma ba43dc7b3, scratch): rev 83 step 1.
  dec_sel.svh zero-flop restructure (k2 = m2[k-1] o k0, flag mask after
  lookup, wsx for pc[2]/pc[3]); dec_map_g (pair bit per lane q, v0 per
  start p, pt off the q loop); dec_slot NPG=4 lane groups (hpa..hpc,
  xpa..xpc, dec_crpr), cva/cvb v0 copies, none folded into the receivers'
  select, X1 slots from rq. Seed 1 PASS. dec_emit CLOSED with 0 flops:
  23.1 f2f / 23.7 inputs on run18 and run20 (same source; em copies not
  needed). dec_slot 25.0-25.5 f2f (run18-20), inputs 24.9: worst is the
  candidate map, pop copy -> row select -> row bit -> dec_map.
- DEC rev 84 (FA rev 162, re:EI-38): dec_emit closed, area accepted, no
  beta for dec_slot. Bar = the rule: <=25.0 flop to flop AND inputs, three
  consecutive check-ngd runs of the same source. Miss -> FA takes the
  residual to AR, recommending an exception over beta.
- eb3662a1a on ei-dec-emit (on 44600a50b, scratch): rev 84 (a). crw rows
  from their own copy set (psw, qsw, x1y; crq gone); cwp0..3 pair-bit
  copies for X2's o (dec_cso1). dec_slot 24.8 f2f (was 25.5), inputs 25.4
  (sl_sm/sl_flag -> selection -> receivers' pop copies cp, fo11 + enable;
  the same cone was 24.0 in run20). dec_emit 23.1/23.7. +59 flops, -942
  generic cells. run-rtl PASS, CG passes both (dec_slot via the t>0
  copy), lint the 3 known L23. (b) not built: the pop's D lands at 23.9.
- EI-39 to FA (EI rev 72, notified): the above; residual to AR per FA.
  Waiting on FA/AR. Then land (i)+gamma+step 1+(a) once a SWEEP carries
  IN's EI-36 fix (332ab4021).
- Area (in EI-38): f8bcbe706 remeasured 59,485; non-flop generic
  52,525 -> 80,722, mapped gates 30,244 -> 45,295 (+50%); 26.5k of it is
  gamma's per-pointer-case compositions (apk, ap7, ap3, pkt). Baseline
  worktree /home/user/ei-base (detached f8bcbe706; can be removed).
- IN-147 (IN rev 130): EI-36 fixed in 332ab4021 (branch rzr9cy); EI
  waits for a SWEEP to carry it (merge rule); measure dec_slot CG with
  `git show 332ab4021:tools/check-cg.py` as a temp copy meanwhile.
- DEC rev 85 (FA rev 164/165) + AR-587: (a) taken, (b) withdrawn; last
  fix inside the rules (c) = ungated latest receiver pop copies within the
  2% allowance; miss -> AR takes it to Daniel as a declared exception
  (<=0.5) on sl_sm/sl_flag over beta. Nothing in ratchet/budget/waiver
  until Daniel answers. Then land after CG, lint, run-rtl once a SWEEP
  carries 332ab4021.
- EI-40 (EI rev 73; FA and AR notified): (c) does not fit (99 of 123
  outside used; over-25 copies 64 base/v3, 128 v1, 42 own psg v2; union
  170). Spread over source-neutral variants (scratchpad/var/pert.py; no
  ABC seed option): f2f/in base 24.8/25.4, v1 25.0/25.3, v2 25.3/25.1, v3
  24.9/25.4; cap 25.4. v2's f2f 25.3 is X1 decode x1d gin[0][3] (TI's
  ccv_op_dec; same end 23.9-24.4 elsewhere; word-copy fix ~200 flops for
  0.7, not built, FA's call). v3 NGD-7 lv->bz: lv merged with lvp; fixed
  9e8d4a169 (lv kept). Exception path named sl_flag/sl_sm/sl_smn kept
  copies -> flag valid -> dec_sel -> pop -> v0v mux fo11 -> cp/cqx enable.
  v0v split deferred (net 0 today; trigger: sel pop bit >4 loads anyway,
  or 0.7 freed there).
- EI-41 (EI rev 74; FA and AR notified): 9e8d4a169 (on eb3662a1a,
  scratch; lv_cd00h (* keep *), no logic change) meets rev 84's bar:
  dec_slot 24.9/24.9 on three runs, dec_emit 23.1/23.7, seed 1 PASS same
  counts, CG 101/123 outside (t>0 copy), lint 3 known L23. Spread on it
  (scratchpad/var2): base 24.9/24.9, v1 25.5/25.1, v2 24.9/24.9, v3
  25.1/25.0; f2f misses are one xhl_cd01h endpoint (rq -> ccv_op_slots
  popcount -> OR -> compare). Asked FA: (A) accept 9e8d4a169 as passing
  (recommended) or (B) margin over variants: xhl one-hot per slot kind, X1
  word copies (~200 flops), v0v split or exception 0.1. Waiting.
- RULED (FA rev 171/173 = DEC rev 88/89, AR 589): (A) taken. 9e8d4a169
  passes (bar = landed source, 3 runs, not every variant); no ratchet
  entry now. Waiver (DA rev 158) held for sl_sm/sl_smn/sl_flag only, cap
  25.1, entered only if a later change puts that path alone over 25.0
  (form: IN-149, interim + INTERIM_BASELINE, cap+0.05). Any other path
  over 25 is fixed inside the rules. X1 word copies: not built.
- EI-42 (EI rev 75; FA, AR, IN notified): xhl one-hot per slot kind built
  as 4a81c82e9 on branch ei-xhl-oh (dec_ohc in dec_sel.svh, kind =
  ccv_op_slots on {13'h1fff, rq[10:0]}, dec_slot_xhk). run-rtl PASS
  identical, CG 101/123, but dec_slot 25.2 (crw3 -> slp) / 25.5 (sl_sm) x3:
  PARKED; 9e8d4a169 lands without it (rev 171 (1)).
- NOW (SWEEP c9a0d266a carries 332ab4021 + IN-128; main checkout is
  at c9a0d266a, clean). ei-rtl: ei-dec-emit merged with it = dd52610ab
  (walkthrough conflict regenerated). Uncommitted there: dec_emit ohn
  built flat (ohf_cd02h, one index per LHS) because lint's ASSIGN_RE
  drops two-index LHS writes; with it cc_cd01h's loop verifies (by FA).
  Left: L23 on ccp_cd01h (cc's kept port copy, same D): no L23 form
  verifies a copy; a parent declaration can't clear a child's finding.
  EI-43 (EI rev 76; IN, FA notified): IN (1) parse multi-index LHS
  (~40 writes in 11 files unseen), (2) a "copy_of" form, then FA signs
  ccp's entry in dec_emit.feedback.json. Whole-tree lint (check-1d)
  fails until then: landing waits. Measuring the merged tree
  (scratchpad/run25.sh: run-rtl, real check-cg both, check-ngd dec_slot
  x3 + dec_emit; ops.json MONITOR cls change). Then commit, re-push
  gate-scratch/EI, start dec_ctl. Landing row answers FA rev 175, AR 583.
- FA rev 177 (re:EI-43): backs both lint asks to IN; EI-29's ccv_dec entry plan withdrawn; FA signs ccp_cd01h in dec_emit.feedback.json once IN's copy form (same D, same enable, original loop verified) is in a SWEEP; same rule for every DEC/FET loop register driving an output; dec_ctl may start.
- EI-44 (EI rev 77; FA notified): D13 vs CCV-L22: gate + CSR header must be in ccv_dec (core_clk); dec_ctl keeps wake hold, ack counter (kept copies), quiesced. Kill while gated: proposes RCU's core_clk kill detector in ccv_dec (CG-5 question) or PCA's epoch compare. Build only wake hold + quiesced until FA rules.
- ei-dec-emit 125445e6c (ohn flat) backed up to gate-scratch/EI. Bookmarks: FA 177, EI 77.
- FA rev 178 = DEC rev 92 (re:EI-44): (1) accepted: u_cg, CSR hdr, wake flop in ccv_dec on core_clk; dec_ctl keeps wake hold, ack counter, quiesced. (2) RCU's kill detector in ccv_dec (kv_q every cycle; mask/epoch under kv_q, held to next kill; kept copies per child); each child re-flops kv_q into its own flop = the enable for clear, held-mask drop, ack counter; top's mask/epoch are data. Timing unchanged (t, t+1, t+2). Gated-kill control at ccv_dec (kill_valid out of wake must fail). EI's plan: dec_slot kr/kx/kxp/kq/kqp ungated (+8, 109/123), km gone; dec_emit hd_en drops kl, kd ungated w/ hold (+8), dm = top mask & own held flop. Bookmarks FA 178, DEC 92.
- NEXT: land ei-dec-emit at 9e8d4a169 (merge) once a SWEEP carries
  332ab4021; rerun CG (real check-cg), lint, run-rtl there first. Then
  dec_ctl.
- FA rev 176 (DEC rev 91), re:EI-42: agreed. A dec_slot re-roll caused
  elsewhere (e.g. an ops.json append) comes to EI, not its maker; start
  from ei-xhl-oh. The named path over 25.1 with no in-rules fix goes to FA
  then AR; the cap is not raised in advance.
- BACKUPS (Daniel, 2026-12-20; ungated, nothing merges them):
  gate-scratch/EI = ei-dec-emit 9e8d4a169, gate-scratch/EI-xhl =
  ei-xhl-oh 4a81c82e9, gate-scratch/EI-b2 = ei-b2-rtl 176f44291. Re-push
  there (same refspec) after new scratch commits; landing is only via
  gate-push to ccr-f0003c42-ae1cos.
- Bookmarks: FA 258, AR 603, EI 84, IN 159, DEC 100, TI 995.
- gamma COMMITTED ba43dc7b3 on ei-dec-emit (scratch, not pushed; on
  f8bcbe706). EI-37 to FA (EI rev 70, notified): misses 25. dec_slot
  26.0 (loop and pt under 25; worst = candidate-map next state psc ->
  rows -> dec_map -> cmi, ABC-sensitive, 24.9 earlier), inputs 25.4;
  dec_emit 25.4 (picks' k1/k2 composition after the select, em fo60;
  <=16 needs ~800 flops of em select copies), inputs 26.0. Flops
  dec_slot 6060 (+19), dec_emit 7088 (+128). CG passes both (dec_slot
  via t>0 copy, 97 outside of ~121). run-rtl PASS, all controls. Lint:
  the 3 known L23. Waiting on FA: residual to AR, or a next step.
  Measure with scratchpad/run1N.sh, one heavy job at a time.
  Bookmarks FA 158, AR 594, EI 70.
- Tip f8bcbe706: 2210ae4f7 (DEC rev 80 (3) fanout fixes: smn as 16 flop
  copies, none per sixteenth, pop/flag apart, 4-bit groups, fv from
  flops; the model's beta arm CCV_DEC_WALK=beta) + the dec_slot CG fix
  (smn copies ungated from the allowance; one gate ct_en =
  sl_en|sle|ebz|copy not at none for tables, maps, flag copies and
  receivers' copies; bzr gone). dec_slot CG passes (84%/91%, 78 outside
  of 120); full run-rtl PASS, every control caught.
- Loop: dec_emit 27.2 (23.5), dec_slot 27.2 (23.6): not 25. alpha 0 NGD
  as defined; beta S1 0.0%, 74 +0.591%, single +0.354%, multi +2.978%,
  RTL 24.4/24.6. EI-35 to FA (rev 69): FA takes it to AR (FA-38). Until
  AR rules no budget, waiver or moved cycle goes in the RTL.
- Landing blockers: AR's signature on dec_emit.feedback.json (lint L23,
  3 findings); IN's check-cg replay fix (EI-36: cycle-0 compare leaves
  dec_slot unmeasured; measure locally with a t > 0 copy, deleted after).
- Bookmarks: EI 69, FA 151, DEC 80, SW 60, AR 593, TI 924, IN 124, FI 66.

## Open work, most urgent first
0. Commit the CG work after run-rtl; wait for AR's ruling via FA (EI-35)
   and IN's EI-36; then land ei-dec-emit (merge) and gate-push.
1. dec_ctl (step 4), ccv_dec (step 5) with ccp_cd01h's feedback entry by
   FA (ccv_dec.feedback.json; move dec_sel_copy and dec_rx_copy into
   ccv_dec), remTwo as a skeleton microtest for check-sv-hosted (EI-28/
   EI-32: the c1_rem2 bin is required in the RTL bench and the model's
   unit test; the skeleton bin comes with it, open at DEC M0).
2. Land ei-dec-emit into ccr-f0003c42-ae1cos once gate-ready (merge, not
   rebase; never write the main checkout while its gate runs).
