# SA grilling plan (Daniel: >= 4 rounds, aimed at cycle-model depth)
Start once AR answers SA-14. Each round is a batch of SA rows plus notices; the next round starts when its answers are in.
R1: SYU-Q1..Q5 plus whatever AR's review raises.
  IS/CP: count rule cascade; never-arrived wait vs ccv-sim. AR: flops vs RF, area unit, ungated sidebands, CRU on kill. OA: exit lanes guard; bar report rate and order.
R2: timing and ordering. OOE retire-report cadence (several a cycle?); link stages each way; FET's acceptance of fet_rel (SA-8); RAU restore-op timing vs a pending answer; credit depths (CCV_CREDIT_DEPTH 4) on each SYU output.
R3: the cycle model's interfaces to ccv-sim checks. Which oracle events SYU checks; a model-depth stage count; kernels for the bins (barcount.cu, split-phase).
R4: corner cases. Kill mid-completion; an alloc op the same cycle as a report; init during arrivals; wait.phase after a demotion; mwake before the arm; twake after the restore.

Status: R1 (SA-14..18) done except SA-15 (b), Daniel's. SA-19 (an R2 extra) agreed.
R2 out at SA tab rev 21: SA-20 (back-pressure: OA all-retire?, AR accept 31-cycle
hold?, WA RAU op on credit?), SA-21 (IS/CP: wait.phase parity, init, counted exit).
R3 next once R2 lands: oracle events SYU checks, model-depth stage count, kernels per
bin (barcount.cu, barphase bc3e555, split-phase), SI's M0 bar (TI, CP, IN).
R2 closed but SA-20 (d) (WA). R3 out at SA tab rev 28: SA-22 oracle checks, SA-23 kernels,
SA-24 M0. R4 next: corner cases (kill mid-completion; op same cycle as report; init during
arrivals (O-74 settles); wait.phase after demotion; mwake before arm; twake after restore;
op 0 before kill ack (WA re:SA-18 (c))).
R3 closed but CP's SA-22 (b)(c), SA-23 (b)(c). R4 out at SA tab rev 31: SA-25..27.
R4 closed, SA tab rev 33: SA-25 agreed (WA rev 209: whole-CTA kill asserted, unheld-context
bits ignored (machine check), op 2/3 after kill a binned no-op, op queue never squashed, late
op 1 for a FREE-at-kill context applied); SA-22/23 agreed (CP-108: barriers_end from ccv-sim
-bar-epochs, per-wait default-rule assertion, id < 16 assertion, released kernels barphase,
barwait-unarrived, m0bar16, m0bar1024). SYU tab rev 95. GRILLING COMPLETE: SA-14..27 agreed.
