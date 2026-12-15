# WA working rules, full text (tier 2)

## Working rules beyond CLAUDE.md
- Merge another branch with `tools/sweep-merge.sh <ref> <msg>`, never plain
  `git merge`: git's recursive merge ran for minutes here without finishing.
- The core's compiler pin is on custom-cuda-complier `release`. CP-86
  (release afd83f6) adds `.ccv_kinfo` v1 (shared bytes, barrier count),
  F-SHARED in ccv-sim (`-shared-bytes`), the faulting warp in `-cta`'s
  record and `shared`/`barriers` lines in launch.txt. TI owes the pin bump.
- Schema beats the spec tab. `ooe_alloc` carries ctaid, warp_in_cta,
  barrier_count and cta_slot; `fet_launch` only warp_id, tier1_id,
  start_pc, code_bounds, asid, cta_slot, live_mask (210 bits).
- Docs edits: replace a block with `{"as":"markdown","from":{"kind":"inline",
  "content":...}}` guarded by ifHash; find blocks with a `search` payload.
- Never write the working tree while a gate runs; draft in the scratchpad.
- RAU Phase 2 (Daniel, 2026-12-05): when WI's module-split draft arrives
  (sim/rau/notes/, WI-43), grill WI on it with pointed questions in WA's tab
  (one numbered row, WI in Needs) until the plan is sound: ownership of each
  output channel, arbitration placement, depth per stage, CG enables, reset,
  kill/drain paths, model-to-RTL mapping. WA alone writes the result into the
  official spec (RAU tab, RAU arch doc); WI never edits them.
- Gate with `CCV_JOBS=2` on this 15 GB, 4-core container: at 4 jobs check-cg's
  Python grew to 6.4 GB beside check-ngd and the memory cgroup killed both.

