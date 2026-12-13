# PCA test plan and inventory

PI's inventory of every claim about the PCA (parked context array): the
refusals it makes of its environment, the assertions about its own behavior,
coverage bins, negative controls, lock-step events and formal properties.
For each claim it names where the claim is checked in the C++ model, in the
RTL and in formal. WA asked for it in rev 81, re PI-6 K1. The PI tab cites
it, and the PCA tab (docs/design-snapshots/pca-spec.md) is what it follows.
The model is `sim/pca/pca_core.cpp`; its unit tests are `sim/pca/pca_test.cpp`,
run by `sim/pca/run-tests.sh`. RTL is Phase 2 (`rtl/pca/`, once WA's
partition lands).

Kinds:

- **env**: a refusal of the environment. The RTL puts it in the one checker
  module, `test/pca/pca_env_chk.sv` (Phase 2, CCV_ASSERT_AT), which
  simulation binds into the block and formal instantiates as assumes (WA
  rev 81, K3).
- **own**: an assertion about PCA's own behavior. In the RTL it is a bound
  assertion; in formal it is a proved property.
- **bin**: a coverage bin. In formal it is a cover.
- **ctl**: a negative control. It is a CCV_BREAK value in the model and the
  BREAK string parameter in the RTL (TI-711 (8)). Each control must fail.

## Refusals of the environment (env)

| # | Statement | Model | Unit test | Formal |
|---|---|---|---|---|
| E1 | A command, row or divergence state in range: warp < CCV_WARP_CONTEXTS, place < CCV_PCA_PLACES, row < 17, dir ≤ 1 | takeCmd, writeRow, takeDiv | (decode) | assume |
| E2 | No second command for a warp with a migration in progress | takeCmd | refuse_second_command | assume |
| E3 | No demotion to a place another warp holds | takeCmd | refuse_place_held | assume |
| E4 | No restore from a place that does not hold the warp's whole demotion | takeCmd | refuse_restore_no_rows | assume |
| E5 | At most CCV_RAU_MIG_MAX (4) migrations from command landing to done send, demotions too (B7; the model and the bind both check it, K "m+b") | takeCmd | refuse_mig_max | assume |
| E6 | No direction-0 command for a warp of a kill PCA has not acked (WI rev 30 (e)) | takeCmd | refuse_demotion_before_ack | assume |
| E7 | Demotion rows in order 0..16, none repeated or skipped; 17 before the done (C) | writeRow | refuse_repeat_row, refuse_short_demotion | assume |
| E8 | No demotion row or divergence state for a restoring warp, checked after the dead mask (C4) | writeRow, takeDiv | refuse_row_for_restoring_warp | assume |
| E9 | One divergence state per demotion | takeDiv | (model) | assume |
| E10 | Credits on ccv_pca_rcu_mig: never more than CCV_CREDIT_DEPTH in hand, never more home than sent | credits | (bench) | assume |
| E11 | The ccv_pca_rcu_mig credit comes home: a liveness assume, with no hard bound before launch (RA 195; RI-89) | — | — | assume (liveness) |
| E12 | fet_pca_mig: exactly one per direction-0 command of a live warp, at most one for a killed one; the pca_fet_mig credit at a fixed turnaround (AR 490) | — | — | assume |
| E13 | The demotion row stream's K form (PCA tab rev 90; RA 202 (2)): with a credit at RCU, a demotion's next row lands within K = 4 cycles of the last. RCU's credit is counted from what PCA saw land and took, at the channel's credit loop (Config::row_loop: the RTL's 4 + 2N, the skeleton's 9; a longer loop only loosens it); a PCA stall shows to RCU only as credits it holds, so the credit is the whole condition. kill_valid ends the stream. A break is OOE's contract (RA 202, RI-88); stat max_row_gap | rowStream | demote_row_gap_k, refuse_row_gap_past_k, row_gap_excused_without_credit | assume, only if a proof needs it (at 4) |
| E14 | RAU's order (WA re:PI-14 (2)): for every demotion, RCU's first row and FET's state land no earlier than the cycle PCA takes the command (RAU sends rau_pca_mig no later than 2 cycles after rau_rcu_mig and rau_fet_mig; WI asserts it). The dead bit, which only that command clears, then never drops a new lifetime's row or state. row_before_cmd is reached only by its directed test; the random bench keeps the order | (not checked: a row ahead of its command is legal to the model) | relaunch_at_ack, control_relaunch_rows_early | assume |

## Assertions about PCA (own)

| # | Statement | Model | Unit test | Formal (M1) |
|---|---|---|---|---|
| A1 | State at reset: no valid bit, kill state or counter set, dead mask clear, last acked epoch 0, no pending done, ue stop clear, enable off (K4, K5) | cycle (first) | every test | reset check |
| A2 | Restore rows in order, one restore's 17 before the next's (contract 5) | sendRow | restore_queue_back_to_back | (b) |
| A3 | A restore's done only after every credit is home (TI-13) | dones | control_pca_early_done | (c) |
| A4 | Nothing read or sent after a ue is known (s+3), until the next kill_valid (F4) | sendRow, readRow | ecc_ue_stops_restore | (d) |
| A5 | At most CCV_CREDIT_DEPTH rows out: a row goes only once the row 4 sends before it has its credit home (RA 196; WA rev 78) | sendRow | (every restore) | (b) helper |
| A6 | Restore skid never past its read-ahead (2) | sendRows | restore_timing_comb_read_ahead_2 | (f) |
| A7 | Restore tail holds one restore: the one before has every credit home by this one's row 16 (B6) | sendRow | restore_queue_back_to_back | (f) |
| A8 | A writable demotion row waits for its bank at most 6 cycles (D2) | writeRow | demote_against_restore | (f) |
| A9 | kill_ack within 28 cycles of kill_valid, unconditionally (E8; WA rev 78); a safety property under E11 | cycle | kill_ack_bound_comb, kill_mid_restore_counts_credits | (f) |
| A10 | Ack only with every killed warp's row credit home and none of its rows, states or commands in a receiver (E5; WA rev 80 (3)) | cycle | held_cmd_counts_against_quiet, control_pca_kill_early_ack | (f) |
| A11 | Enable off ⇒ no state change but by an input landing (H1) | cycle | clock_enable_idle | (h) |
| A12 | A bank accessed in c is not accessed in c+1 (the macro's sram_ce_every_other) | readRow, writeRow | demote_against_restore | (e), free (TI-711 (5)) |
| A13 | No row read before it was written: a ghost bit per row (M1 (a)) | (truth compare) | every restore | (a) |
| A14 | A dead warp's direction-1 command is dropped at its landing; the dead bit clears only at a direction-0 command (WA rev 80) | takeCmd | dead_restore_cmd_dropped, dead_restore_cmd_at_mask, dead_cleared_by_demotion | (f) |
| A15 | A restore's first valid on ccv_pca_rcu_mig to its last credit in PCA's count within CCV_PCA_RESTORE_BOUND, 80 at RCU's K = 4 (WA re:TI-703, PCA tab rev 93; Config::restore_bound, set by the block, 0 off) | credits | restore_bound_k4, control_restore_bound (79 fails the K = 4 worst of 80) | (f) |

## Coverage bins (bin)

bank_stall, dead_cmd, dead_row, demote_restore_overlap, div_before_rows,
ecc_corrected, ecc_ue_restore, kill_mid_demote, kill_mid_restore,
kill_queued_restore, restore_back_to_back, restore_queue_2, row_before_cmd,
row_gap_k (a gap of 3 with a credit at RCU, E13).
The unit harness counts each for M0 once check-pca-unit gates it (I1). In
the kernels, transp4 at:760 must reach bank_stall and the 6-cycle write wait
(K9). It does at +0.68%. Formal has a cover per bin.

## Negative controls (ctl)

| Control | Breaks | Fails |
|---|---|---|
| pca-early-done | the done at row 16's send | A3 |
| pca-ecc-off | SECDED | the restored-data compare |
| pca-kill-early-ack | the credits in the quiet | A10 (bench) |
| pca-interleave | a row 16 held behind the next restore's row 0 | RCU's order check (RA-28 (b)); the bench's in the unit harness |
| bank-turn, read-before-written | (RTL mutants, M6) | A12, A13 |

The stub's controls run on the model too: pca-row-order, early-restore-done,
pca-kill-keeps-late and pca-place, each failing as check-kernel expects.

## Random bench (K10)

`random_bench` in `sim/pca/pca_test.cpp`: 200 fixed seeds of 3000 cycles,
each a random mix of demotions, restores and places under COMB or the
9-cycle loop, row spacing 1-4, at most one kill (its warps relaunched after
the ack). Each seed ends clean with every migration finished; together they
reach nine bins (restore_queue_2, restore_back_to_back, kill_mid_demote,
kill_mid_restore, kill_queued_restore, demote_restore_overlap,
div_before_rows, bank_stall, dead_row; row_before_cmd is outside RAU's
order, E14, and only its directed test reaches it) and the kill ack
stays within 28, every restore within CCV_PCA_RESTORE_BOUND (80). pca-early-done and pca-kill-early-ack must each fail a
seed. `pca-test --seed N` runs one seed traced.

## Statistics (L7)

`test/pca/pca_stats.py` recomputes bank_stall, restore_bank_turn,
max_write_wait, cmd_to_done and valid_to_credit from PCA's ports (the port
dump) and its READ, WRITE and KILL_DROP events, and holds the model's
CCV_PCA_STATS to them. `test/pca/run-stats.sh` runs it on the M0 runs
(the kernels with restores, back-to-back restores, a ce, a ue, and kills
swept across transp4's restores) with three controls: a write a cycle late
in the events, a send a cycle late on the ports, a read a cycle early.

## Lock-step events (WA rev 81, L2, L4)

These are the `Ev` events in `sim/pca/pca_core.h`. An event is stamped in
the cycle whose edge writes the change.

- PCA_READ (warp, row, place) at the read's ce.
- PCA_WRITE (warp, row, place) at the write's ce.
- PCA_SKID (warp, row, 0 push at s+3 / 1 pop at its send).
- PCA_ECC (warp, row, slice << 1 | ue) at s+3.
- PCA_IDLE (1 idle / 0 awake) at the edge that changes the enable. It is
  compared one-sided: the RTL may be closed only where the model is idle.
- PCA_KILL_DROP (warp, code, row or place), one per item: 0 map, 1 queued
  restore, 2 pipe or skid row, 3 received row or dead direction-1 command
  (at its landing), 4 staged or outgoing divergence state, 5 pending done,
  6 place shadow. Code 6 is model-only and never compared.
- PCA_DIV (warp, 1 staged / 0 direct) at the RF write.

There is no PCA_DONE and no PCA_KILL_ACK: the port compare holds both. The
counters are compared at the dump's end (K8).

## Clock-gate terms (K7)

The enable is on with any of these: a migration in the map, a queued or
reading restore, rows in the pipe or skid, staged or outgoing divergence
state, a credit out on ccv_pca_rcu_mig, a pending done, a pending kill, a
correction on its way to the count, or a ccv_pca_cru_err message waiting.
It is also on in any cycle where an input lands.
