# MA working rules beyond CLAUDE.md (moved word for word from MA.md, 2026-12-15)

## Working rules beyond CLAUDE.md

- MA owns the MIU and DCU tabs of *Per-block architecture specs* (doc
  DJeg9Hh8rkPDecq4hrAz35). MIU body node aa7a288a-dae2 (tab c4c7d09e-a445 for
  export), DCU body c18a112b-d2c6. MA never edits schema, params or tools: a
  change is an MA row with TI in Needs, after AR agrees where it crosses a block.
- Register: MA tab node `1f971016-3f72` in doc JApHYjaUESeq8tsGMGXMU5. Opens
  table m8yvbw8rqgz.1470 (ID|Status|Priority|Owner|Needs|Text), Responses
  m8yvbw8rqgz.9397 (Re|Date|From|Answer). Write with
  `mcp__Claude_Docs__update`, engine prose. Insert: op insert, target {"kind":"blocks","ids":[table id]}, side end, source {"as":"blocks","from":{"kind":"inline","content":[row of cells]}}; a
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
- Daily read: trigger `trig_015gBGZ169gCKj4KbpYm5bhB`, 02:35 Pacific; prompt
  carries IN-18's text (Daniel's go-ahead, MA 494): git fetch origin release,
  merge the newest SWEEP-n source commit (merge commit), a conflict in another
  agent's file is theirs (abort, raise a row); push only via gate-push.sh +
  gate-wait.sh, never regen.sh + bare verify.sh.
- Model grids run at most 2 at a time; each run is ~4+ GB RSS, and 3 runs OOM.
