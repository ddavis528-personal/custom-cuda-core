# PCA model rulings, rounds 1 and 2 (moved word for word from PI.md, IN-35)

## Model rules settled in round 1 (beyond tab rev 83; WA rev 73 re PI-2,
## RA 193/194, RI-87/88, AR 489, TI-705). Full digest: PI-2 rows in WA tab.
Round 2 below supersedes this where they differ: every row "s+2" here is
s+3, and the event list is round 2's.
- Loop: COMB 8 cycles in model and RTL (A1). Skeleton can't yet (PI-5 (1));
  run its 9-cycle loop meanwhile, name it, report both, tag figures by mode.
- K = 4 is OOE's idle-R (R busy 3 of every 4), not MIG_MAX (A2). No 72
  assert (A3): log cmd->done and first-valid->last-credit, median/worst.
- Read row k when c + 2 > p + q (B1). Credits go oldest-first; to the skid
  head, else the oldest unreserved pipe row, which sends at its s+2 (B2;
  a credit landing that cycle counts under COMB). Row 0 + div RF read only
  with a fet_mig credit (B3). Tail clears at last credit home; done pends
  per warp; assert on the tail (B6). Refuse > MIG_MAX at PCA, cmd landing
  to done send, demotions too (B7). Bank turn on back-to-back = stat
  restore_bank_turn, not a bin (B8).
- Demotion: receive FIFO depth 4, head-only writes; same-cycle cmd+row
  writes (C2); refuse a demotion row/div state for a restoring warp, after
  the dead-mask check (C4); staging register by directed test (C5).
  Row before its command: accept, reach row_before_cmd by unit test (RA 192).
- Banks: read wins a tie; write waits <= 6 from writable, steady state too;
  report a 7, don't loosen (D2). bank_stall counts cycles (D3).
- Kill: in kill_valid's cycle no read, no fet send, no done decided; rows
  already read still go (E1). At mask: drop shadow for every warp in it,
  queued restores, pipe/skid rows, rx rows, staged state; dead |= mask,
  bit clears at that warp's next command (E2, E3). Credits return in landing
  order (RA 193): count killed-warp rows sent through the mask cycle, ack
  when that many are home (E5). New epoch: union, old never acked (E6).
  Assert 28 from kill_valid's cycle to ack high (E8).
- ECC: per-slice flip set, no Hamming (F1); ce counted at check s+2 for
  every read (F2); ue row goes out as read (F3; RCU round-trip check fires
  until RI's exemption, say so in notes); after a ue's s+2 read/send
  nothing, drop pipe/skid incl. the next restore's (F4). ce_alert via
  cru_err send ue 0 warp 0, a cycle after the count (F5). ue done waits for
  both done and cru_err credits; a demotion done may pass it (G1).
- Enable also on while a cru_err message waits (H1); assert no state change
  with enable off but input landings. Wakes: flops written every cycle (H2).
- Events: PCA_READ, _WRITE, _SKID, _DONE, _KILL_DROP, _ECC, _IDLE, _DIV.
  Unit-harness bins count for M0 once check-pca-unit gates them (I1).
  pca-kill-early-ack pending TI's kill-quiet check (I2, PI-5 (2)). No cycle
  bar; >0.2% slowdown on S1/cm32/cm128 goes to WA (I4).
- RCU side: the next demotion row within K = 4 cycles of the last (gap <= 3,
  R2 contention under idle-R) while dm_cred > 0 and PCA not stalling;
  within 1 only when R doesn't hold R2 (RA 202 corrects RA 194; RI asserts).
  A formal row-gap assume, if ever needed, uses 4. RI-87 (1): name the ue-exemption hook for RI.

## Round 2 rulings (PI-6..PI-11; WA rev 78-84, RA 195/196, RI-89, WI 29/30,
## AR 490/494, TI-711). Inventory: test/pca/test-plan.md.
- L2 timing: SRAM word at s+2, SECDED s+2/s+3, row valid s+3 (kRowLat),
  div s+1. Read-ahead 2, skid 2 confirmed (WA 84): first burst's rows 6-7
  a cycle late, done unchanged; PCA tab rev 89 says so. Tests pin both.
- Kill: 28 from kill_valid, unconditional (WA 78; RA 196); guard: no row
  sent with 4 out. Dead bit clears only at dir-0; dead dir-1 cmd dropped at
  landing (KILL_DROP 3, c = place); held cmds count against quiet; dir-0 for
  an unacked kill's warp is an env refusal (WA 80, WI 30). RAU asserts no
  PCA done for a killed warp > 8 cycles into a kill.
- Events: READ/WRITE (warp,row,place), SKID (0 push s+3 / 1 pop), ECC,
  IDLE (1/0, one-sided), KILL_DROP 0-5 compared (6 model-only), DIV
  (warp, 1 staged/0 direct). No DONE, no KILL_ACK. Counters at dump end.
- Validation: env refusals in one checker test/pca/pca_env_chk.sv (bind in
  sim, assume in formal); reset line per WA K5; random bench in
  check-pca-unit (fixed seeds); M0 needs no new kernel.
- Formal (Phase 2): exit items (a)-(f), (h); (g), M5 reported; mutants per
  test/pca/run-formal.sh; PDR else BMC 56; reduced params per AR 494
  (count-dependent logic: full-param BMC >= 56 or a named sim bin).
  SECDED exhaustive proof, RST-2 cross-block check, CCV_PCA_EVLOG: TI's.
- Cross-block (RI-89, RA 195): rows paired by EV_RCU_MIG_ROW_OUT/IN order
  and count; no hard credit L before launch (liveness assume), L <= 15
  after; no two-block harness. FET (AR 490): one fet_pca_mig per live
  dir-0 command; pca_fet_mig credit at fixed turnaround.
