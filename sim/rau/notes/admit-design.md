# rau_admit: WI's RTL design (working note)

The RAU tab's RTL partition (WA-33; RAU tab revs 160-164) is the contract;
this note is how WI builds rau_admit to it, and what waits on WA.
Model references are sim/rau/rau_core.cpp's functions.

## Timing convention
The model's cycle t is one RTL next-state: state flops hold M(t) during t;
D = f(M(t), what lands in t). A take at t (a boundary payload in t, the
cycle after its lead) is next-state logic at t. An internal port's crossing
lands a cycle late unless its sender drives it a cycle ahead (a lead).

## Open on WA
- WI-50: the last search cycle's kill abort (C10, C11). WI's (b): abort on
  any kill that may start at t's end, from rau_admit's own captures (cfg
  kill_req, status fault_taken, mig_done ue: boundary leads + payload) and
  one registered rau_kill export ("a start may come next"). Placeholder
  input kmay_ca01h until ruled.
- WI-51: acc_ld, rau_intake's last-beat term a cycle ahead of acc_v, so the
  order insert, the entry copy, the head counters and the head-shape write
  land at the end of acc_v's cycle t (the model's push), and the search's
  first cycle t + 1 reads flops. Alternative: FIND_CYCLE 2.
- G5: the head-shape D's total depth, from the success's start; answer
  from the measured unit (cut the 89-load select by kept copies of
  order[1]'s select, or flop the exhaust from left == 2).

## State
- Grid order (8 entries): an in-order bit per entry and an age matrix
  (older[e][f]); head = in & ~|(older & in). order[1] = the next oldest.
  Insert at acc (G3: a kill at the insert edge drops it, the drop applied
  a cycle later from the capture of rau_kill's flops, masked until then).
  Removed: exhausted at the admission (late_), a host kill (rau_kill's
  pending bits kph, and kv/hk0 with kph as the kill's grids), a fault or
  machine check (all).
- Per entry: first_ctaid (32), cta_count (32), shape copy (warps 6,
  granules 11, bar 5: 22), live CTAs (4), exhausted (1), the levels out
  to rau_intake (exh, nol: 0/12). Reset at accepted (G1, control noreset).
- Head (G4): next_ctaid (32) and left (32) loaded with the head shape;
  exhausted at the admission when left == 1.
- Slots (8): st (Free/Live/Retiring/Zeroing), grid (3), ctaid (32),
  spm_base (10), spm_limit (11), bar_base (6), bar_count (7), warps (6),
  younger[8] (age matrix, C15), zero_pend, drained.
  Retiring: rau_ctx's syu-free release (sf_v + sf_slot, 0/15) frees the bar
  run (bar_free |=) and opens the drain read; ctx's drain-readable level
  crd[8] (0/12; dropped at the slot's next adm_v capture), read only while
  the slot is Retiring && !drained (control rdstale).
- Barrier map bar_free (64).
- Zero FIFO (9 deep: reset zero + 8 slots): base and slot; reset zero
  first; spm_zero sends under credit; zero_done pops (dead: pop only).
- res_free (C8): cleared at a search start; set by acc insert, zero_done,
  a drain to Free, ctx's releases (ctx free, syu free), the kill end,
  launch_enable rising. Read as state OR this cycle's events at the last
  cycle; search_failed = !res_free.
- Counters (6, to rau_kill's snapshot 0/6): admissions, waits ctx, cta,
  spm, barriers, dirty; cleared by rau_kill's cclr.

## Search (9 cycles, j = 1..9)
- Start: !kill, !dead, launch_enable, reset zero done, order non-empty,
  !search_failed. Writes res_free = 0, the C7 thermometer of the head's
  bar_count (kept copies per 16 loads).
- SPM: candidate j = 1: 0; j = 2..9: slot j-2's limit if not Free and
  non-empty; first fit kept (found_spm).
- j = 1 (FIND_CYCLE): C13 stage 1 (per group of 8 counts over
  ctx_free & ~adm_mask_q), C7 run finder over bar_free; stage 2 at j = 2,
  registered by j = 3.
- j = 9: confirm (ctx subset still free, bar run still free, a Free slot,
  spm found or 0 granules), !abort -> admit (unless an admission pends:
  wait, re-check), else fail: count each short resource once, and
  search_failed = !res_free.
- Admit: slot = lowest Free; younger |= for every non-Free other; slot
  fields; bar_free &= ~run; head next_ctaid++, left--; live CTAs++;
  exhausted when left == 1: the entry leaves the order, head moves.
  adm_v + slot to rau_ctx (0/12), payload 0/2; adm_mask_q covers t + 1.

## Bench (test/rau/admit_tb.cpp) controls
noreset, killins, ctxsend, rdstale (all named in the RAU tab).
