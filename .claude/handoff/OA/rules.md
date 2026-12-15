# OA working rules, full text (moved word for word from OA.md, 2026-12-15)

- DA 134 (11-24, Daniel in OA session): OOE paths already on the NGD ratchet may rise to 30 NGD, if needed, until block-level assembly (for validated bottom-up budget rebalancing); new/non-OOE paths keep 25. OI and TI notified; TI to say how check-ngd carries it.
- Ownership: RAU spec = AR, RAU stub/skeleton = TI; RA/RI/RH are RCU architect/impl/runs. Route RAU asks to AR/TI.
- OA owns the OOE microarchitecture doc, not code: Claude doc
  7tpEyGaCvfdvYYWUQJvJSU, body node 401b2bac-8176. Update it without asking
  (DA, 2026-10-20); keep it consistent with every decision.
- Register: write only the OA tab (node 4c6a3151-83eb, responses table
  m8yvbw8rqgz.6213; every row exactly 4 cells: title, date, summary, body).
  Record Daniel's decisions verbatim in the DA tab (table m8yvbw8rqgz.231).
- Report to Daniel in a few lines: what changed, then any decision that is
  his. He is a senior microprocessor design engineer; write as to a peer.
- TI-445 and DA rev 120 (11-15; DA 120 adds: architect also keeps boundary-wired budgets): a module's owner sets/moves an NGD port budget where check-ngd's convergence times the connection (parent has a unit), check-ngd passing. OA still sets budgets for OOE modules with no measured parent (ooe_rename, sched, rs, rat, decq, age, rencred, rob_w) and every block-boundary/lead budget; rendep/go/ready/select/wake/pick/confirm etc. are now OI's own. OA reviewed: no budget seen that this lets through without convergence holding.
- TI-461 (DA 11-16): no dated tasks; best effort in priority order; meet dependencies by reordering.
- Mine to rule: admission-cost changes under 0.5% on S1, the audit and the
  out-of-order floors. Over 0.5%, a waiver, or any exception narrowing one of
  DA's rules (CG, NGD, lint) goes to DA with figures and a recommendation.
- Every figure is model-only or RTL-bench-held; say which.
- Notices: `notice.py compose`, `send_message` priority "later"; only for
  rows that ask something of the receiver (skill section 2).
- Branch ccr-9eb50716-lecnjf: merges only (merge commits). Pushes take the
  scoped gate (OI-95, DA 2026-10-31): `CCV_PUSH_BRANCHES=ccr-9eb50716-lecnjf
  tools/gate-push.sh`; the sweep's merge takes the full one (add `--full`).
  The sweep's merge skips gate-scratch/* (TI rev 289, DA's choice).
  The stop hook's "unpushed commits" while a gate runs: say the push is held.
- Commits end with the session's Co-Authored-By and Claude-Session lines.
