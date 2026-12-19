# SA decisions from the first round (2026-12-17, register rev 4)

What the SYU tab must now say, each with its source. Reconcile into the tab (open work 2).

- SA-1 (IS re:SA-1, CP-98/100): per-(context, id, lane) bit "arrived in the phase in
  progress", set at arrival, cleared at completion; carried-over arrivals leave it set.
  Third ccv_common_rf_1r1w 32 x 512 (AR 535). Per entry: count 10, counter 10, parity 1.
  Replaces AR 484's per-(context, id) phase-done bit. CP builds a split-phase kernel.
- SA-2 (IS): wait.phase compares ps per guarded lane with the parity of the barrier's
  completion count, one per (CTA, id), 0 at CTA start; inverse of PTX (ps = !P).
- SA-3 (AR 535, IS): CRU keeps the earlier deadline (33-bit compare). SYU sends every
  wait; sends 0 only when no lane of the context waits on time; releases every
  timed-waiting lane (mwait's included) at the twake.
- SA-4 (OA 683, MA 586, IS): bar_kind 6 = arm (MONITOR retire), 7 = init, init_count
  overlay phase_mask[9:0]. Armed bit per ctx; arm never clears wake-pending; mwait
  returns at once if wake-pending or !armed; return clears both. Init once per instr.
- SA-5 (AR 537, WA): cru_twake to SYU at the deadline; a separate lead sideband to RAU
  at deadline - CCV_RAU_WAKE_LEAD. SYU never releases early. TI adds the channel.
- SA-6 (WA): readies one a cycle into RAU's ready order; restores by free-slot order,
  <= CCV_RAU_MIG_MAX 4 in flight: a 28-warp release drains at tier-1 turnover.
  Kill: SYU acks on its own quiet; RAU later sends op 0 free per emptied CTA; an alloc
  pending at the kill still goes first. Restore op leaves with restore-activate.
- SA-7 (OA 683, OI-400): wait lanes (kinds 1, 2, 4, 5) are issue & guard. held only on
  kinds 1, 2. No links require: a wait after op 2 is answered on rau_ready once met.
  OA 621 closed under O-95; PF-61 unowned by OA.
- SA-9 (AR 535): model SYU's channels as one hop; SYU beside OOE retire and RAU.
  No separate release-tail target; measure it, then a wider channel under the S1 bar.
- SA-10 (TI 841): TI adds ops rows (bar.init, bar.wait.phase), bar_kind 6/7, home
  sim/syu + CCV_SYU_IMPL, stub answers kinds 4/5 at once, blocks.json line (SA's text).
- SA-11 (IN-81): template docs/pca-impl.md (+ rau-impl.md); gate paths
  sim/syu/run-tests.sh, test/syu/run-rtl.sh, run-formal.sh, cg-units.json.
- SA-12 (DA rev 152): no block flop/area budget; the S1 bar governs.
- SA-13 (WA 202, FA-14): SYU readies at op 2 only if no lane waits at all; with a
  barrier lane, when its last barrier lane is answered; timed/monitored-only: no SYU
  ready (RAU restores on lead/mwake, timed_only bit). Op 2 drops timed lanes (FET
  rewinds them, FA-13 (3)), no cancel; twake/mwake while not resident set wake-pending.
- FA-12: guard-false lanes (issue & ~guard) of any wait kind answered at once on
  fet_rel; all false: nothing to CRU. SYU needs no timed bit from FET.
