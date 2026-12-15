# WA handoff (RAU and PCA architecture)

Session session_01QPk2jwgezMjVsZNHdwoLwG (roster entry WA, 2026-11-30).
Branch `ccr-564baaef-1wyjsz` in both repos. AR's seed is in git history
(b641c409); this file is WA's from its first task on.

## Who and what
- WA is the RAU and PCA architect (DA tab revs 139-140). WA owns the
  *CCV RAU Architecture* doc (https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y,
  tab node 1df7a085-db52, rev 20), the RAU tab (body 090626bb-a50c, rev 122)
  and the PCA tab (body 94b3a0ea-7224, rev 79) of *Per-block specs*
  (DJeg9Hh8rkPDecq4hrAz35). Both tabs carry WA's owner line.
- WA writes only its own register tab (node c7e32865-f040; opens table
  m8yvbw8rqgz.815), minting WA-n. Interface and parameter changes go in
  WA's tab as rows with TI in Needs.
- WI (RAU) and PI (PCA) are the implementation sessions. WA writes their
  handoffs (docs/rau-impl.md, docs/pca-impl.md), tabs and roster entries.
  Daniel starts them, on WA's advice.


## Working rules (full text: WA/rules.md)
- Merge only with `tools/sweep-merge.sh <ref> <msg>`, only the SWEEP-n source.
- Push only with `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-564baaef-1wyjsz tools/gate-push.sh
  --branches=ccr-564baaef-1wyjsz`; then `tools/gate-wait.sh <log>` in the background.
- Schema beats the spec tab. Docs edits: markdown replace guarded by ifHash.
- Never write the working tree while a gate runs. CCV_JOBS=2 (15 GB container).
- Grill every WI/PI proposal with pointed questions before ruling (Daniel);
  WA alone writes the RAU and PCA tabs.
- Rows short (~100 words); ring only for an ask; no daily task (SW's route rings).

## Runs in flight
- none (see the newest job log in ~/ccv-logs if a gate-push was started)

## Bookmarks (tab revs read)
See the last lines of WA/history.md or the newest sweep line below.
DA 145, AR 515, OA 663, IS 217, TI 784, OI 576, CP 169, RA 214, RI 143, MA 550, MI 221,
DI 275, Conv 24, WA 168, WI 117, PI 53, SW 31, IN 37 (12-15). RAU tab 181, PCA tab 98.
Last WA responses row m8yvbw8rqgz.442262 (rev 167). SWEEP-8 source 86671343e merged
(27211b579). Friday pings: next 12-18 (notice.py ping, then check pongs).

## Open work, most urgent first
0. AR 515 / DA rev 145 (PF-63 timed wait, PF-64 MWAIT): WA rev 168 proposal to AR
   (wait-trigger kind, demote only while ready order non-empty, P applies, fallback
   unchanged; wake = event ready, wait state in the wake unit per context; spurious
   wake legal; CCV_DEMOTION_THRESHOLD_WAIT, CCV_RAU_WAKE_LEAD). Only AR rung. On
   AR's ruling: write the RAU tab section. PF-68 (traps) later.
1. WI-67/68 (RAU, WA/rau.md): step 85's pruned readers need the structural
   argument, compositional proof (A lemmas + B cut PDR) with input contracts
   as bench assertions; WI lists contracts -> WA raises sender-side rows
   (RI for RCU, PI for migration). rau_ctx 27.2 NGD -> at 25 set input
   budgets pairwise, then write the RAU tab option D section.
2. TI-791: model and RTL refuse the all-ones tag (WI b775471ce); TI adds the
   '100 grid 255 error 3' kernel line. Nothing for WA.
3. PCA (WA/pca.md): partition section of the PCA tab once PI builds
   pca_div/pca_eng (Q8, Q10, Q11 answers), after paragraph m30rdwkg40n.72027.
4. Older spec folds (WA/rau.md, end): WI-33 (d)(f), WI-39, WI-41, TI-734,
   grid_cause (TI-713), PCA tab RA 210 L=21, RA 204.

## Index
- WA/rules.md: the full working rules, with reasons. Read before changing how WA gates or edits docs.
- WA/rau.md: RAU option D and Phase 2 state, rulings by row. Read before any WI ruling.
- WA/pca.md: PCA Phase 2 rulings. Read before any PI ruling.
- WA/history.md: state at 11-30, rulings 12-11, rounds 1-2, older items, session notes. Search only.
