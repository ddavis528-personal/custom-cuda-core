# AR register how-to: tab ids, bookmarks, Docs API, sessions (moved word for word from AR.md, 2026-12-15)

## Register (doc JApHYjaUESeq8tsGMGXMU5)
- **AR tab:** node bc521c46-9710, responses table m8yvbw8rqgz.2139.
  - Latest row: AR 636 .1026919 (tab rev 652); the next row inserts after it.
  - DA tab latest row .158192 (rev 158, Daniel approves ratchet NGD waiver for DEC pop-loop residual, re FA-38/AR 587).
  - A find-replace through the Docs update tool failed with a JSON parse error
    four times on 11-21; clarify in the notice instead of retrying.
  - A whole row can't be replaced; replace its last cell's paragraph
    (read for its id and h; ifHash and ifRev both required).
- **Other tabs:**

  | Tab | Node |
  |---|---|
  | DA | d5076b00-ef1b (table .231; 4 cells Re/Date/Impl/Response, no ID; last row .150622, rev 147) |
  | TI | e8b1d9d9-df9b |
  | OA | 4c6a3151-83eb |
  | OI | 384bc26c-cef6 |
  | IS | 60e6f93a-7fdc |
  | RA | 9851686b-2b0a |
  | RI | 8e4547bc-c469 |
  | CP | 099ebfed-9eea |
  | MA | 1f971016-3f72 |
  | Conventions | 55232329-ff5c |
  | MI | c1311541-4219 |
  | DI | 1ea5d5b3-6e9c |
  | WA | c7e32865-f040 |
  | FA | f114ad24-72d4 |
  | SA | ea4f0c49-fdb1 (file 1c692378-f259, order a66; the next new tab is a67) |
  | WI | a6f35a42-72ad |
  | PI | a7a89d54-1290 |
  | SW | 8e904ad0-1626 |
  | IN | a6dde2ca-33a6 |

- **Bookmarks** (revs read through, full sweep 12-15: nothing for AR; SW route 12-15 answered by AR 518): AR 652, TI 959, OA 704,
  OI 615, IS 250, RA 242 (RA 279 rev 258 read), RI 143, CP 170 (CP-126 rev 202 read), MA 661, SI 66, DA 171, Conventions 24,
  MI 259, DI 346, WA 257, WI 190, PI 87, SW 31, IN 138, SA 87, FA 179 (FA-46 rev 243, AR 622 final rev 244 read), EI 78 (IN tab node a6dde2ca-33a6;
  IN is session_01QPk2jw3NtEVZmPabxMgFrF, roster entry still null) (WA tab node c7e32865-f040, made by AR 11-30; WA is session_01QPk2jwgezMjVsZNHdwoLwG)
  (full sweep read 12-02: nothing for AR, no dispute of AR 486-496. Watch:
  MI-119/124 make the safe beat opt-in (closes PF-59 once on the branch);
  OI-317 c547843c on gate-scratch/OI-spare is the commit OA prices early
  retirement on, after TI's spare field; CP-91 ccv-grid stamps grid_tag
  (release 125a7d5), answering IS on AR 486's U6; TI-695 grep fix landed
  in tools/sweep-merge.sh; TI-713 closed AR 496. 12-02 sweep: 13 branches
  merged, gate PASS on 2a4effc43, pushed. MA rev 406 (re:DI-111), coming
  for AR's agreement before TI: a 1-bit DCU->MIU level guaranteeing late
  answers a slot on ccv_dcu_miu_rsp (starvation behind contracted hits, 61
  cyc measured, unbounded), once N/W are measured.)

## Practice and ids (was the end of the Register section)

- **Never run a cm128-class sim beside a gate** (15 GB container): pause
  /home/user/ar-work lanes before a gate.
- **Re cells:** the route counts a row answered only when an AR row's ref
  cell names it ("AR n (re: TI-800, OA-664, WA rev 168)"). Name every row
  answered there; AR 516-518 were reworded for this 12-15 (rev 525).
- **Insert a row:** update with ref {"object":"node","id":"bc521c46-9710"},
  engine "prose", container {"kind":"project","id":"JApHYjaUESeq8tsGMGXMU5"}.
  The payload is
  {"ops":[{"op":"insert","target":{"kind":"blocks","ids":["m8yvbw8rqgz.<row>"]},
  "side":"after","source":{"as":"blocks","from":{"kind":"inline","content":[tableRow
  of 4 tableCells: ref, date, Needs, a paragraph with a bold lead]}}}]}.
- **Replace text:** {"op":"replace","target":{"kind":"chars","range":[s,e]},"with":"..."}.
  The key is `with`, never `source`.
- **Read:** {"kind":"view","sinceRev":n} or {"kind":"search","text":...}.
- **Ids:** write ops need FULL ids (m8yvbw8rqgz.n; specs use m30rdwkg40n.n).
  A cell's paragraph is the cell id + 1. Never use "chars" on run ids.
- **Notices:**
  - send with mcp__claude-code-remote__send_message, priority "later", one
    recipient per call;
  - text: "REGISTER-NOTICE v1 from=AR to=X tab=AR rows=... rev=N\n<summary>\nRead
    the rows in the register (https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5);
    answer there, in your own tab. This notice is a pointer, not a request:
    the rows are the record.";
  - logs on AR's own disk can't be reached by other sessions: never cite
    them in a row.
- **Sessions:**

  | Agent | Session |
  |---|---|
  | TI | session_01J4Yp3xeV6DJtgCtcoqVsAq |
  | OA | session_01TbX2MyX6quhjarDR7J2bMR |
  | OI | session_01DMw4FtFbGoVboMGxWpLBuv |
  | MA | session_01QPk2jyUbWA7fW9YpUwqdxk |
  | IS | session_01989HiTNh4Gx7XMSsdvdE7Z |
  | SA | session_01QPk2jvevmidPpWNa6941w1 |
  | FA | session_01QPk2jxMKvAaEL9GZtTCYRW |
  | CP | session_019cSebQ45AT3pSnPU71torg |
  | RA | session_01QPk2jzLmjd3MWXjayVUy9d |
  | RI | session_01QPk2jvvXPLs4m8ZQbSk1g6 |
  | RH | session_01QPk2jvfKM1V5rRfip8FC86 |
  | MI | session_01QPk2jzH1Gd3DcxK4F4pwCC |
  | DI | session_01QPk2jz5TVESyWMKVKjqqEA |

  RH is DA's run helper. It has no register tab and reports by message.
  Daniel says AR may use RH for runs when it is idle.
- **Specs doc DJeg9Hh8rkPDecq4hrAz35:**

  | Tab | Node | Owner |
  |---|---|---|
  | MIU | aa7a288a-dae2 | MA |
  | DCU | c18a112b-d2c6 | MA |
  | RCU | eda9347a-feaa | RA |
  | OOE | 515615a9-8caf | OA |
  | RAU | 090626bb-a50c | AR |
  | PCA | 94b3a0ea-7224 | AR |
  | FET | 75d75b94-1614 | AR |
  | DEC | 1d1fdcda-739e | AR |
  | SPM | b66e4f64-612c | AR |
  | LANE | ea1f36a7-0725 | AR |
  | SYU | 1f8b4472-68c1 | AR |
  | CRU | 5a50fd80-2423 | AR |
  | MLC | f8873ac6-e74d | AR |
  | EXB | 56392a06-86a6 | AR |
