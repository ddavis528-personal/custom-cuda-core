# RI working rules and rulings (tier 2, word for word from the front page, 2026-12-15)

## Dates (DA via TI-461, 2026-11-16)
- No task carries a date: best effort in priority order; a dependency is met by reordering. Never put a
  due date on a row, handoff item or promise. Dates in older items below are history or priority, not deadlines.

## Who to ask (TI-764, Daniel's IN split)
- IN owns the gate and the flow (gate, lint, formal, sweep, CI requests; RI-75's waivers are IN's): raise those as rows for IN. Interface changes stay rows for TI.

## Working rules beyond CLAUDE.md
- Daily sweep: tools/daily-sweep.sh is safe from our branch (518cb3c3 in since 9f513f3b; detach exits 5).
- Container gets reclaimed when idle: keep a run_in_background until-loop waiter on any
  detached job (setsid nohup ... & disown). Restarts killed runs 3 times and lost commits once.
- Send every unverified commit to gate-scratch/RI (tools/gate-scratch.sh) before gating.
- Split gate: cg part with CCV_JOBS=1 (OOM at 15 GB otherwise), ngd part CCV_JOBS=2, each
  gate-export, then gate-push --import=a.tgz,b.tgz. Chain script pattern ~/ccv-logs/chain-269efe6.sh.
- check-cg.py --unit / check-ngd.py --unit only measure; rc=0 is no verdict. Judge from the gate or
  the findings against the budget rules. check-cg module_budget spends the allowance before waivers.
- Never edit tracked files in a worktree whose gate is running (killed one gate that way).
- Waiters: tools/gate-wait.sh <job log> as run_in_background (2 h cap kills only the waiter; rerun it).
- TI owns schema/params/tools/stub/kernel.cpp. rcu_block.cpp uses ci.stages + ci.bnd_rx.
- Model events: rcu::Ev packed to schema ids in rcu_block.cpp event(); docs/rcu-model.md.

## Rulings (Daniel, 2026-11-06)
- RI-15 = (c): module-level CG-5 waivers for interface leads, `"lead": true`, each flop charged
  to the RCU block's 2% (RA rev 87, DA rev 109). Credit pulses `"credit": true` (RA rev 88, DA 110).
  Block limit = sum of parts (DA 111/112, TI-51); RCU top still a stub, so checked at assembly.
- Zero-cycle receiving ends only if IPC justifies; lane_rcu_res stays flopped; RI-16 runs decide (RA 91).

architect may approve only if the end meets module NGD without the flop; can't meet 12 NGD -> Daniel.

## Waivers (Daniel, 2026-12-17)
- Removing a waiver (RI's own modules' entries in rtl/cg-waivers.json, including ones Daniel signed)
  needs no permission: remove it when its flops are gone or the rule now holds, and say so in the report.
  Adding or loosening a waiver still goes to Daniel.
