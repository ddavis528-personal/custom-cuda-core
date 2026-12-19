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
