# MA handoff (MIU and DCU architecture)

Session `session_01QPk2jyUbWA7fW9YpUwqdxk`, started 2026-11-13. Start doc:
`docs/miu-arch.md`. Branch `claude/miu-dcu-microarch-spec-664pgr` in
custom-cuda-core. Earlier history (2026-11-13 to 11-28) is in this file's git
log (`git log -p .claude/handoff/MA.md`, before the trim commit).

## Working rules beyond CLAUDE.md

- MA owns the MIU and DCU tabs of *Per-block architecture specs* (doc
  DJeg9Hh8rkPDecq4hrAz35). MIU body node aa7a288a-dae2 (tab c4c7d09e-a445 for
  export), DCU body c18a112b-d2c6. MA never edits schema, params or tools: a
  change is an MA row with TI in Needs, after AR agrees where it crosses a block.
- Register: MA tab node `1f971016-3f72` in doc JApHYjaUESeq8tsGMGXMU5. Opens
  table m8yvbw8rqgz.1470 (ID|Status|Priority|Owner|Needs|Text), Responses
  m8yvbw8rqgz.9397 (Re|Date|From|Answer). Write with
  `mcp__Claude_Docs__update`, engine prose. Insert by blocks `side:end`; a
  whole-block replace needs ifHash and ifRev; for find with bold markers, use
  a chars range. Read with payload kind search, view or history.
- Notices: send_message, priority later,
  `REGISTER-NOTICE v1 from=MA to=X tab=1f971016-3f72 rows=... rev=N — ...`.
  Sessions: AR session_01FnGhxke3r33MeArLeQJRcD, TI
  session_01J4Yp3xeV6DJtgCtcoqVsAq, MI session_01QPk2jzH1Gd3DcxK4F4pwCC, DI
  session_01QPk2jz5TVESyWMKVKjqqEA, RI session_01QPk2jvvXPLs4m8ZQbSk1g6, OA
  session_01TbX2MyX6quhjarDR7J2bMR.
- Push: `CCV_PUSH_BRANCHES=claude/miu-dcu-microarch-spec-664pgr
  tools/gate-push.sh` (detaches, exit 5), then `tools/gate-wait.sh <job log>`
  in the background (exit 3: rerun; 4: restart with CCV_RESUME=1). Never edit
  the main tree while a gate runs on it. Commits use `-S` and the
  Co-Authored-By/Claude-Session trailers.
- Daniel (2026-11-15): MA may record his rulings in the DA tab (node
  d5076b00-ef1b, table m8yvbw8rqgz.231), ending "Recorded by MA in Daniel's
  session".
- Daily sweep: trigger `trig_015gBGZ169gCKj4KbpYm5bhB`, 02:35 Pacific. Merge
  with tools/sweep-merge.sh.
- Model grids run at most 2 at a time; each run is ~4+ GB RSS, and 3 runs OOM.

## Bookmarks (register revs)

Conventions 20, AR 441, OA 521, IS 201, CP 160, OI 439, RA 164, RI 102,
MA 252, DA 136, MI 81, DI 115, TI 620.

## Now

- MIU Phase 2 spec slices 1-7 are all issued (MIU tab through rev 259). MA
  rev 248 answers AR 433/435/436, RI-73, TI-618, MI-56/57, DI-76 and OA 521:
  - MA-36 closed: RA-28 (a), a pass yields to hits (slice 2, rev 253).
  - MA-40 closed: A3 is credit-free; A1's credit is held until A3 completes
    (slice 4, rev 255).
  - MA-42's SPM part closed: st.pred .shared is a held read, then a write,
    with no merge op (slice 5, rev 259).
  - MA-44 (A3 credit exception in the ccv_ooe_miu_memop doc) CLOSED by
    TI-619 (9784a202), MA rev 249.
  - Notices sent to TI, MI, AR, OA and DI.
- MI-58 ruled (MA rev 250-251, MIU tab rev 260): records stay 8 (4 costs
  +0.34% on cm128priv, +0.29% on S1); stores are NOT posted (-0.32% on
  cm128priv only, at TB latency 1000), so MA-38 is closed. MA-36, MA-38,
  MA-40 and MA-44 are closed in the opens table. MI still owes the slice
  alignment reports for MA-39, MA-41 and MA-42 (if any is over 0.2%, MA
  revisits).
- MA-30 grid (task #16), in scratchpad/g4, 2 runs at a time:
  - runs3.sh covers cm32priv: R4, R5, R3, R2, B9, cap128/256/512 and hit7.
  - runs4.sh then reruns cm128priv B9, hit7 and R3. The first b9 and h7
    builds had failed params regen and were copies of r5, so they were
    rebuilt by rebuild.sh: b9 needs BASE/HIT/WAKE/CMPL 9/9/15/17; h7
    overrides BASE's derive to 7, with 7/7/13/15 and Pipe A.
  - Done on cm128priv: R5, R4, R2, cap128/256/512.
  - Results go to res/; waiter ben8jyqm2 waits for ALLDONE in runs4.out. The
    table script is scratchpad/g2/tab.py.
  - When done, send the table to AR (AR 418) as a response row plus a notice.

## Open work, most urgent first

0. MA-45 (MA rev 252, AR asked): MIU caps a 1-line-memop stream at 8 records,
   about 1 B/cycle at latency 1000, against AR 412's 16 (TI-624 (6), f7faa801
   stream kernel). Candidate: a 1-line memop completes from its id's return
   state with no record and frees its MQ entry at acceptance. Price it in the
   MIU model after f7faa801 merges, then change slices 2 and 7.

1. The MA-30 grid table to AR (above).
2. Push the unpushed handoff commits through gate-push once the grid frees
   memory.
3. Rule on MI's MA-39/41/42 alignment reports as they arrive.
4. TI-614: check DCU read paths against the scan-mux level on macro reads
   when TI's landing row arrives.
5. Sign the DCU bank parent's CCV-L23 relook-loop declaration when DI raises
   it (DI-71).
6. Snapshots refreshed: miu-spec rev 259, dcu-spec rev 152 (refresh after
   each batch of tab edits).
7. MA-33/35 figures row: missrun/plog were identical at 64/128/512 sets.
   cm128 runs one at a time if still wanted.
