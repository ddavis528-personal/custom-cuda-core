# IS handoff (ISA owner)

Front page (tiers per .claude/handoff/README.md). Keep this current at every task's end; it is what
survives a compaction. CLAUDE.md holds the repo's rules; this holds IS's.

## Role and working rules
- IS owns the CCV ISA docs, not compiler code:
  custom-cuda-complier `docs/isa-v1.9-operation-map-and-encoding.md`.
  Raise ISA coverage and capability issues, propose efficiency features.
- Encoding or defined-semantics changes go to Daniel (DA) as decisions.
  Record his words verbatim; write adopted items as O-n (log, change
  summary, normative text). Notify the agents a decision affects.
- Branch `ccr-3868632d-p8esoz` in both repos. Merge commits only, never
  rebase or force-push. Push only after a green gate. Core (OI-95, DA
  2026-10-31; IN-18, Daniel 2026-12-11): every push, a SWEEP-n source
  merge included, is `CCV_PUSH_BRANCHES=ccr-3868632d-p8esoz
  tools/gate-push.sh` then `tools/gate-wait.sh <job log>` as a background
  task (SCOPED PASS); never regen + bare verify.sh, never verify.sh
  --changed by hand, never --full for an ordinary push (SW alone takes the
  full gate). Compiler: `ninja -C
  build` then `tools/verify.sh`. ISA-only commits: `python3 tools/check-docs.py`, run
  unpiped (a `| tail` once hid a failure).
- Merge rules (DA tab revs 78, 89; CP-69): merge every peer branch at the
  daily sweep, and between sweeps when a peer's pushed work bears on IS's.
  Skip release and gate-scratch/* (OI-102, DA 2026-11-01: unverified scratch
  commits, never merged or gated).
  Fast-forward when the peer's head contains IS's; skip a merge whose result
  tree equals IS's own (`git merge-tree --write-tree HEAD <b>` against
  `HEAD^{tree}`); otherwise merge and gate.
- Cite register IDs (CP-n, TI-n) rather than branch-only F-numbers, which
  check-docs rejects until merged.
- Editing ISA text that a status-isa param in core `params/ccv_params.json`
  quotes: notify TI in the same turn (IS-11).
- Register: write only the IS tab (node 60e6f93a-7fdc; opens table
  m8yvbw8rqgz.106, responses table m8yvbw8rqgz.717); DA tab d5076b00-ef1b.
  Notices via `.claude/skills/register/notice.py`, `send_message` priority
  "later". Answer a ping once with `notice.py pong`; never answer a pong.
- No pings any more (register skill section 6: IN checks reachability);
  a ping that still arrives gets one pong.
- Docs tool: a cell replace takes `with` and needs the block's `ifHash`
  and `ifRev`; target paragraph ids, not text ids.

- No daily task (IN-38, register skill section 5; Daniel approved deleting it). IS wakes for a
  notice or Daniel. Before a core push, merge the newest SWEEP-n source; before a
  compiler push, merge peer branches by the merge rules above.

## Gate timing
Disk, stuck-gate and old detach notes: IS/gate-timing.md.

## Register bookmarks (revs read through)
Conventions 24, AR 582, OA 678, IS 250, TI 829, OI 577, CP 188, DA 147, RA 231, RI 145, MA 551, MI 221, DI 277, WA 180 (tab c7e32865-f040), WI 118 (tab a6f35a42-72ad), PI 55 (tab a7a89d54-1290), SW 31 (tab 8e904ad0-1626), IN 37 (tab a6dde2ca-33a6, session_01QPk2jw3NtEVZmPabxMgFrF; in roster), FA 61 (tab f114ad24-72d4, session_01QPk2jxMKvAaEL9GZtTCYRW; NOT in roster, so notice.py refuses to=FA: compose with another prefix and hand-edit to=FA), SA 37 (tab ea4f0c49-fdb1, session_01QPk2jvevmidPpWNa6941w1; NOT in roster, same workaround): pass WA/WI/PI/SW node ids to register-reader.
Read through the register-reader subagent; this file is the durable
bookmark store.
Old ping notes and RA/RI tab notes: IS/history.md.

## Session home (TI-50)
Installed 2026-10-31 with Daniel's approval: python3 tools/setup-session-home.py
(writes /home/user/.claude: 400k window, handoff hook, agents link).
Daily sweep runs --check; on exit 1 ask Daniel again, never reinstall unasked.

## State
Settled state, sweep by sweep: IS/history.md (grep it).
- O-101 (CP-112 (a), IS-31 closed, AR-571; DA: "uimm4, signed compare (Recommended)"): Format K imm4 is uimm4 for every op; min.s/max.s compare signed; no encoding change. Compiler a03a5ab + merge 08684a9 of CP's F-224. IS rev 248 re:AR-571; CP and AR notified. F-223 as is. 
- O-102 (IS-32, SA-29, AR-573; DA: "(C) complete all, carry none (Recommended)"): a bar.init at or below the arrivals already made completes the phase at once with all of them, none carried; arrivals after the init carry as O-74. No encoding change. Compiler 411c5e2 + merge 807896a of CP's handoff. IS rev 250 (IS-32 decided, re:SA-29 answered, re:AR-573). AR, CP, RA, SA notified (ccv-sim initBarrier, SYU; SA retires S5a (h) interim). Next free O-number: O-103.
- Core: SWEEP-8 source 86671343e merged, pushed dc7b929ac. Compiler: CP +3 merged, pushed 263abd5.
- Session home reinstalled with Daniel's approval after SWEEP-8 (IS window 150k); --check ok.
- O-96 (host-only prefetcher knobs) in the compiler pin (TI-787); no reply yet to re:MA-73.
- O-97 (nanowait/monitor/mwait, srd 4-7 clocks; AR-515, PF-63..65) in the compiler at 24971b4 (CP merged first); re:AR-515 (IS rev 219) notified AR and TI (ops.json rows, counter wiring).
- re:AR-516/517, OA-664 (4)/665, TI-797 answered from O-97 (IS rev 220): relative %clock count, monitor not a load, absolute deadline would reopen O-97 (DA). AR, OA, TI notified.
- Core pushed e39672e1c (SCOPED PASS).
- re:CP-96 (IS rev 222): invariant 8 now says Format E conforms by slot (compiler e497475, pushed b1dc681 with CP edd95a0 merged); monitor's checker warnings are naming; alias override offered to CP. CP notified.
- re:FA-6 (IS rev 223; FA owns FET/DEC): 31-bit lane PCs (only the 4 GiB window binds); no form past 48 bits; image-end straddle read as F-FETCH at its PC; opcode width is ops.json's (TI). FA notified. Two DA questions put to Daniel: a 2^24 code-image bound (F-FETCH check at ret and indirect targets), and a normative §12.3 sentence for an image-end straddle.
- re:TI-840 / OA-677 (3) (IS rev 224): ISA confirms pc/target_pc/resume_pc fit CCV_W_PC_WINDOW (ret concatenates PC[47:32]; indirect call is call-to-ret-stub); start_pc full width; either CRU fault-pc option ISA-correct; A-18 area only. TI, OA notified. Handoff edit pushed with this commit.
- re:TI-840 FA condition (IS rev 226; FA rev 24): relative targets and fall-through are full adds, a target past the window edge is F-FETCH, so OOE flags carry/borrow out of bit 31 on the redirect (existing text, no DA). FA, TI, OA notified. SUPERSEDED by O-98: no OOE carry flag.
- O-98 (DA after AR 533: "Adopt 2^24 cap (AR's view)", "Adopt, against code_bounds"): code image in one 2^24-aligned block, checked at launch (launch error, no CTA); lane PC 23 stored bits (param may grow to 2^32); out-of-block ret/indirect/relative target and an instruction whose start or end page lies outside code_bounds are F-FETCH (§12.3 normative). Compiler 1af2db9 pushed. IS-29 closed (IS rev 228); responses row re:AR 533 (rev 227). Notified AR, TI, OA, WA, FA. FA confirmed FET's 8-bit [31:24] compare fits redirect capture (FA rev 29); AR confirmed (rev 535). Waiting: WA picks the launch check's home (RAU intake cause or CRU host contract); TI on CCV_W_PC_WINDOW 32->24 (status isa) and the pin.
- re:SA-1..4 and re:RA 222 (IS rev 229, existing text and O-74/O-97, no DA): per-lane arrival bit exact; ps compares completion parity per (CTA,id), inverse of PTX try_wait.parity (CP asked to confirm); early wake legal; SA-4 (b) non-conformant, (a) or (c), else IS takes it to Daniel. SA, RA, CP notified. notice.py rejects a row id with a space: hand-edit rows=. CP-100 confirmed the parity (SA-1/2); FA rev 33 confirmed the [31:24] compare.
- re:AR-548 (2) (IS rev 231, O-44, no DA): ISA's exact/one-RN dp rule stands; ccv-sim dp2.bf16 non-conformant (cancellation after sticky jam; x=y=0x0D803F80 acc=0xBF800000 -> sim 0x00800000, exact 0; 2548/20000 random), dp2.f16/dp4 exact. IS-30 (CP) asks the ccv-sim fix. AR, CP notified. Harness was in the scratchpad (dp/t.cpp, ref.py), not kept.
- re:FA-21 (IS rev 232, O-98 existing text, no DA): image-end straddle is F-FETCH only when the end PAGE is outside code_bounds (page-granular); FA proposed any-byte-outside, CP-102 agreed, IS corrected both; ccv-sim end-page check replaces F-ILLEGAL. FA, CP notified.
- re:RA-247/248 (IS rev 233, O-44 existing text, no DA): RA's 96-bit-window dp2 FMA accepted as exact; RA-248 (1),(2),(4) confirmed, (3) in principle; asked hex for (2),(3),(5),(6) to run through a rational reference; exact-zero sum read as +0 unless all addends -0 (ISA silent; write it into dp2 text if RA/CP read otherwise); timing is RI's. RA, AR notified.
- re:RA-252 (IS rev 234, O-44, no DA): all 11 RA-252 dp2 hex vectors match IS's Fraction reference; case (2) unreachable accepted, compare and RA-248 (5) dropped; RA takes the zero-sign rule. RA, AR notified. Closes the RA-247/248 thread.
- re:CP-103/104 (IS rev 235, O-44/O-98, no DA): CP-103 exact dp reference accepted (zero-sign rule); code page size is an implementation parameter, written into O-98 as a clarification (compiler 9395f1d, fast-forwarded CP 98b375b). CP, FA notified.
- re:FA-28 (IS rev 240): (1) O-100 (DA: "Reserved, F-ILLEGAL (Recommended)", "Must-be-zero (Recommended)"): unallocated Format K [15:8] bits and unused register fields reserved, F-ILLEGAL at decode; compiler 2a9722e, pushed (with merge e6ceda7 of CP's O-99 ccv-sim). (2) barrier IDs 16-63, fence scopes 3-7, bar.wait [15:14] already F-ILLEGAL; ccv-sim gives F-BARRIER / nothing: CP to fix (CP-108 (7) committed to it; IS re:CP-108 rev 241 asks for the O-100 fields in the same release). CP-109: barrier/fence faults released b552bc9; the rest of O-100 waits on CP's own emitter change (zeros in unused fields; IS re:CP-109 rev 242 says it is CP's, not IS's); a CP row will follow. CP-110 (FA-29 (1)): CP builds the compiler side too (IS re:CP-110 rev 243). (3) TI's dup-quote crosscheck. FA, CP, TI notified. CP-111: O-100 compiler side released 4612bc6 (src 199579c), done. IS re:CP-111 rev 244: Format K points 19,21,26,27,40-42,50,57-59 are ISA-defined but have no .td def, so ccv-sim faults legal words; CP to add decode/sim, or raise a row to withdraw a point (then DA). Open with CP.
- re:SA-15 (IS rev 236; (b) decided at rev 237 as O-99, compiler db5ba07): (a) a counted n<32 arrive completes several phases in turn; (c) count 1024 is emitted as count 0, no 11th bit; (d) default-rule second arrival counts once. (b) a lane that last arrived in an earlier phase leaves at once; one that never arrived since CTA start passes at once (Daniel: "Pass at once (Recommended)"; O-99). CP's ccv-sim change (fbc6bdd) merged into IS's compiler branch. SA, CP, TI, RA notified of rev 237.
- re:SA-21 / CP-106 (IS rev 238, existing text O-74/O-27, no DA): (a) bar.wait.phase is level-sensitive on current parity (mod 2), a waiter two phases behind stays parked (defined); (c) bar.init applies at once over parked lanes; (d) under a count exits never count. CP to confirm SI's ccv-sim reference. SA, CP notified.
- re:SA-27 (IS rev 239, existing text O-97, no DA): early nanowait/mwait returns are all within the hint; an mwake after MONITOR and before mwait must release it (wake-pending conforms); no lower bound, a wait may return at once. SA notified.
- re:RA-231 (IS rev 230, O-76/O-66, no DA): atom.add.f32's add is bit-exact to fadd, so A2 reuses the fadd opcode; serial ascending-lane chain still binds. RA notified.

## Open work (most urgent first)
1. TI-49 (2) and (3): OA rules on quieter notices and the register-reader
   subagent; follow the skill once it changes.
2. IS-14 item 2 (redux) waits on CP; item 3 (position hints) waits on
   PF-29's return.
3. IS-15: v1.10 work.
4. L1 size (AR-24): rests on TI's eight-trace sweep; not an ISA item, but
   IS reads it for any O-83/O-84 follow-up.

## Index
- IS/gate-timing.md: before a full gate or killing a stuck one.
- IS/history.md: anything old (decisions, sweeps, pings); search, do not read whole.
