# SA grilling plan (Daniel: >= 4 rounds, aimed at cycle-model depth)
Start once AR answers SA-14. Each round is a batch of SA rows plus notices; the next round starts when its answers are in.
R1: SYU-Q1..Q5 plus whatever AR's review raises.
  IS/CP: count rule cascade; never-arrived wait vs ccv-sim. AR: flops vs RF, area unit, ungated sidebands, CRU on kill. OA: exit lanes guard; bar report rate and order.
R2: timing and ordering. OOE retire-report cadence (several a cycle?); link stages each way; FET's acceptance of fet_rel (SA-8); RAU restore-op timing vs a pending answer; credit depths (CCV_CREDIT_DEPTH 4) on each SYU output.
R3: the cycle model's interfaces to ccv-sim checks. Which oracle events SYU checks; a model-depth stage count; kernels for the bins (barcount.cu, split-phase).
R4: corner cases. Kill mid-completion; an alloc op the same cycle as a report; init during arrivals; wait.phase after a demotion; mwake before the arm; twake after the restore.
