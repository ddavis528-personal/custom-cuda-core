# IN: working rules in full (moved from IN.md, 2026-12-12)


- Push only through `CCV_PUSH_BRANCHES=<your branch> tools/gate-push.sh`,
  never ungated, never to `release`, no PRs, no force-push of a working
  branch. An ungated backup goes to `gate-scratch/IN-<name>`.
- Start a gate with `(CCV_PUSH_BRANCHES=... setsid nohup tools/bg-run.sh
  <name> tools/gate-push.sh >/dev/null 2>&1 &)` and wait with
  `tools/gate-wait.sh <log>` as a background task (timeout 7200000; exit 3:
  wait again; 4: rerun with `CCV_RESUME=1`).
- Never edit a worktree while a gate runs in it; use another worktree.
  One heavy job at a time: the container has 15 GB, and check-cg (about
  5 GB) beside check-ngd or a skeleton run has OOM-killed whole gates.
  Disk is a per-session allowance: a worktree's build/synth-cache can be
  6 GB; clear build/ of worktrees you are done with.
- A change to tools/ runs every section of the gate (about 5 h). Bundle.
- Criss-cross histories make a plain `git merge` hang: use
  `git merge-tree --write-tree --merge-base=<base> A B`, `read-tree -u
  --reset`, resolve, `commit-tree -p A -p B` (or `tools/sweep-merge.sh`).
- Never bare `git stash`. Never weaken a negative control; every new check
  carries one that must fail.
- Merge the newest SWEEP-n source at your daily read (no notice comes for
  a regular sweep, SW-8).
- Sessions cannot create or edit GitHub releases (403): CI publishes.
  `gh api` REST only.
- Commits end with the session's attribution lines; no model ids in
  commits or artifacts. Record a DA decision only on Daniel's word.
- Scope (Daniel, 2026-12-25, in chat: "Yes please try to tighten the scope
  wherever possible"): narrow every gate-scope mapping a reader table and a
  selftest can hold; don't ask again. Built: verify.sh per job, lint-rtl.py
  by its importers' API closure, gate-scope.py to iface plus the base's map,
  rtl/lint/ to s1d (tools/gate-scope.py, the content-aware scopes). Next
  candidates: tools/shim/ (RTL + ccv_slang's readers), ccv_slang.py by its
  importers' API closure, check-cg.py per function for ngd.
- Block-scoped waivers and a budget directory (Daniel, 2026-12-25, in chat:
  a clock-gate waiver change reran every block; split the global files
  into block-scoped ones, each able to affect only its block and rerunning
  only that block, and the same for the other waiver files; move the
  budget files out of the RTL). Daniel's picks: `rtl/<blk>/budget/` per
  block; budgets only (*.ngd.json move; *.feedback.json and *.tp.txt stay
  beside the RTL). Plan (task 92): (1) the global files map to their
  readers' sections (WAIVER_READERS), (2) check-cg/check-ngd run a block's
  units alone, gate-scope passing the blocks, (3) split the files per
  block into rtl/<blk>/budget/ with a same-block guard, move the budgets.
  Built (task 92): `tools/ccv_budget.py` (FILES, load merges every block's
  file, --check in iface refuses an index entry, a stray .ngd.json, an
  entry for another block's module, --split puts them home); check-cg's and
  check-ngd's load() read rtl/<name> through it; gate-scope maps
  rtl/<blk>/budget/ to `cg@<blk> ngd@<blk>` plus every block whose RTL names
  its modules (a shared dir, or a non-block user, gives cg+ngd); verify.sh
  turns the tokens into CCV_CG_BLOCKS/CCV_NGD_BLOCKS; check-cg's
  block_selection (own modules, partition structure, word closure, unit
  blackboxes) with block_selection_selftest (3 mutants killed). The index
  files keep only `_comment` and map to iface alone.
  Then the user, the same day: "I actually didn't want the waivers to be
  mixed in with the budgets. Should we have another separate sub-directory
  for waivers? This could include all overrides for CG, NGD, and lint
  (including stage feedback)"; picked `rtl/<blk>/waivers/` for all
  (*.tp.txt stays beside the RTL: TI's ccv_links reads it as ports). Built:
  budget/ holds *.ngd.json only; waivers/ the seven CG/NGD files, the four
  lint ratchets (stage, declare, conn by "parent", v95; FILES kinds
  "list:<field>") and *.feedback.json (module defined by a .sv in the
  waivers dir's parent; rtl/lint/waivers/ and sim/rau/rtl-wip/waivers/ too).
  lint-rtl: feedback_decls reads <dir>/waivers/, check_orphan_feedback
  refuses one outside waivers/ (check-1d control), ratchets load through
  ccv_budget (ratchet_load/ratchet_home). gate-scope: WAIVER_SECTIONS per
  file (cg-*: cg; ngd-*, macro: ngd; size: both; lint ratchets: none),
  qualified by the block's users; the dir itself (feedback) gets
  FEEDBACK_SECTIONS (ooe: ooe_rtl) with a FEEDBACK_READERS guard; 6 gate-
  scope mutants and the lint feedback-path mutant killed. The first gate
  (job ...212325-7656) was stopped before it pushed, so agents migrate once.

Register write (the form that works, 2026-12-12): mcp__Claude_Docs__update with
container {kind: project, id: JApHYjaUESeq8tsGMGXMU5}, ref {object: node, id:
a6dde2ca-33a6} (the IN tab), payload {"ops":[{"op":"insert","target":{"kind":
"blocks","ids":["<last row id>"]},"side":"after","source":{"as":"blocks","from":
{"kind":"inline","content":[<row of 4 cells: ID, Re, text, Needs>]}}}]}. Find
the last row with a read payload {"kind":"search","text":"IN-<n>"}.
