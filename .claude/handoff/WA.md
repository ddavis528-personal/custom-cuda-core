# WA handoff (RAU and PCA architecture)

Session session_01QPk2jwgezMjVsZNHdwoLwG (roster entry WA, 2026-11-30).
Branch `ccr-564baaef-1wyjsz` in both repos. AR's seed is in git history
(b641c409); this file is WA's from its first task on.

## Who and what
- WA is the RAU and PCA architect (DA tab revs 139-140). WA owns the
  *CCV RAU Architecture* doc (https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y),
  the RAU tab (rev 72; body 090626bb-a50c) and the PCA tab (rev 27; body
  94b3a0ea-7224) of the per-block specs, once WA puts an owner line on each.
- WA writes only its own register tab (node c7e32865-f040), minting WA-n.
  Interface and parameter changes go in WA's tab as rows with TI in Needs.
- WI (RAU) and PI (PCA) are the implementation sessions. WA writes their
  handoffs (docs/rau-impl.md, docs/pca-impl.md), tabs and roster entries.
  Daniel starts them, on WA's advice.

## Working rules beyond CLAUDE.md
- Merge another branch with `tools/sweep-merge.sh <ref> <msg>`, never plain
  `git merge`: git's recursive merge ran for minutes here without finishing.
- The core's compiler pin is on custom-cuda-complier `release`
  (ccr-ea1c4e17-tem30u, ISA v1.9). The complier checkout's own branch is
  stale (Oct 19); read the pinned tree with `git show`.
- Schema beats the spec tab. The RAU tab is stale in places, for example
  fet_launch is 210 bits in the schema (code_bounds 96) but 218 in the tab.

## State at 2026-11-30
- Done: roster commit (8dde11cb); AR's WA branch merged (283f786e).
- In flight: the scoped gate for the first push.
- Not done: the session-home skill, which writes to /home/user/.claude and
  needs Daniel's approval first. The daily sweep at minute 47 is not created.
- TI-675 and TI-677 (on gate-scratch/TI-pf55, not landed) carry DA rev 139:
  CCV_PCA_PLACES 31, CCV_P_RAU_MO_THRESH 3, memops_out on status, the
  stub's occmo3 default and CCV_RAU_MIG_MAX 4. Until it lands, main says 29
  places and has no MO_THRESH.
- Nothing in the register has WA in Needs (sweep of 2026-11-30).

## Bookmarks (tab revs read, 2026-11-30)
DA 140, AR 472, OA 584, IS 201, TI 673 (TI-677 seen), OI 504, CP 160,
RA 182, RI 110, MA 327, MI 116, DI 130, Conventions 23, WA 4.

## Open work, most urgent first
1. Questions 1-5 of the doc's section 11, which gate the model. Raise them
   as WA rows: Q-50 launch path, whole-CTA admission, launch against
   restore for a free slot, scratchpad granule and fit, stub against spec.
   - Q-50 inputs from the compiler: only `ccv-shared-bytes` (an IR
     attribute, not emitted), `.ccv_info` (the .const size, per module), and
     threads from the launch. No barrier count and no frame size F are
     emitted (ISA v1.9:2599 says F rides the launch). These are CP and IS
     asks.
   - ISA v1.9: at most 16 barriers per CTA, F-BARRIER is checked in OOE
     against RAU's count, and up to 1024 threads per CTA. A fatal fault
     kills the context, and barrier entries are cleared before reallocation.
     %lanectx must be unique device-wide and constant while the warp is
     parked.
2. The RAU tab at model depth, reconciled with the doc and the schema.
   Then the PCA tab, whose Internals section is still undrafted.
3. docs/rau-impl.md (WI) and docs/pca-impl.md (PI).
4. ccv-sim's JSON fault record hard-codes warp 0 (main.cpp:555), and it
   has no .shared bound, so it never raises F-SHARED. Both matter to RAU
   kill and admission tests. Raise with CP.
