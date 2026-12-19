# EI handoff (DEC implementation)

EI builds DEC's cycle-accurate model (sim/dec/), later rtl/dec/, against
FA's spec. Session session_01QPk2jxdcwgxmjTki7d4e5s; push branch
`ccr-f0003c42-ae1cos` (custom-cuda-core). Spec: DEC tab D12 (rev 55; (13)-(15) added) wins
over D11, D10, D9; docs/dec-impl.md, docs/fet-impl.md (FA's branch).
Register tab EI, node 91c71b6a-6a49; EI writes only there and mints EI-n.
History and older register notes: .claude/handoff/EI/history.md.

## Working rules beyond CLAUDE.md (Daniel, 2026-12-17)
- Merge FA's `ccr-6ab7d45c-wdow9c` once it carries `register: FI and EI
  entries` (tools/sweep-merge.sh). After that only the newest SWEEP-n source,
  plus TI's branch once TI names the FA-24 commit (ops.json slots/fet_kind).
  Merge commits only, never a rebase.
- EI raises register rows without asking (standing permission).
- Never `git fetch origin` (all) then read FETCH_HEAD: fetch by name.
- Never write the main checkout while its gate runs: work in the worktree
  /home/user/ei-dec.
- notice.py has no FA prefix on this branch: FA is
  session_01QPk2jxMKvAaEL9GZtTCYRW (hand-format FA's notice as TI's);
  TI is session_01J4Yp3xeV6DJtgCtcoqVsAq.


## Now (DEC RTL steps 2-3, worktree /home/user/ei-rtl, branch ei-dec-emit, scratch)
- Tip 69a789f58 (not pushed): 37909f8fc EI-27 (2) in dec_slot (FA approved,
  DEC D15 rev 75, row .128724, FA rev 142): head state a cycle late (dec_qh_t,
  six rows), candidate maps per pop selected by pop flops in bit groups (own
  kept copies), clear (kal0..4, separate regs: a vector's kept bits MERGE)
  and pti into the candidate bits, pt2 via the maps' none-load (ptz), rows
  one and-or each (dec_crows), rows' valids from kept copies (qsc, x1r),
  dec_map's head-1 select an and-or (dec_slot_am1), X0 pair bit split
  (xhp length match, xhg legal+rest), ctq under cm_en. 69a789f58: bench bin
  c1_rem2 required (696-718 a seed). Model half of FA's microtest:
  c6e4896d1 (sim/dec rem-two, controls c1-rem1, c1-rem).
- Bench: 3 seeds PASS (231048, 230576, 230876), every control caught.
- dec_slot NGD f-f 25.8-27.3 across runs (ABC noise about +-1; was 33.4):
  the pop's loop (pti/kal -> candidate select ~10 -> dec_sel ~16 -> pop
  fanout ~12 copies), X0 decode into xni/xhp (~25.5), X1's list into q
  (~25.8). Ports: sm out 8.7, sl_sm in 19.7 (sum 28.4 across slots: the
  cross-slot selection, D14 (3)), sl_cc in 23.7-24.6, hd 9.3, hw 9.3.
  CG: 55 of ~105 outside; one CG-3 (cm_en's cycle after reset, idle).
- Tools: scratchpad/crit.py <blif> [n] [side] (worst paths with fanout;
  LAT=<re> prints D arrivals); scratchpad/ends.py <blif> [lim] (endpoints
  over lim by flop name). Unit build kept at build/ngd/u_dec_slot/map.blif
  (CCV_KEEP_UNIT_BUILD=1).
- Bookmarks: EI 60, FA 142, SW 54, TI 922, IN 124, FI 66, DEC 72.

## Open work, most urgent first
0. Answer FA's D15 rev 75 (row .128724) in the EI tab after merging the
   newest SWEEP (64be2e6ad); then notify FA. Then: dec_slot NGD to 25
   (selection loop: FA if it stays), port budgets (sl_cc, sl_sm,
   dec_emit's sm), dec_emit pay_d by D15 (1)'s picked-entry flops, the
   AR row for dec_emit.feedback.json, dec_ctl (step 4), ccv_dec (step 5).
1. DEC RTL steps 2-3 IN PROGRESS on FA's D14 (DEC rev 71) and D15 (rev 72)
   (rulings on EI-23/24; EI's reply EI rev 57, the build order: D14 (1),
   D15 (1), D15 (3), D15 (2), then D14 (3) (c2), (4)). Worktree
   /home/user/ei-rtl, branch ei-dec-emit (scratch, not pushed). History of
   the branch to d65f13601: .claude/handoff/EI/history.md and the commits.
   Since: 8021ae2ab model heads = 2 default (D14 (1); S1 vadd 1,364 at 6
   and 2). 420d27262 D15 (1): dec_slot sends its offered heads' entries at
   X2 (hd_cd02h; rdip/qso/xwp selects), dec_emit flops them (hd_cd03h, gate
   per slot), lead_d from them, picked entries pe/pj flopped at E; rdp gone;
   dec_x's X1 fields a third kept copy set (xd*), rdi kept, qp per entry;
   budgets hd_cd02h 20/20 (dec_x 14.2 alone, 15.2 through the mux by probe);
   tbtop dec_emit_hd + control hdgate. 79e81c00e D15 (3): dec_emit's kill
   (kl, kc, ka, dm), kd per head loaded with the head (every head reloads
   at kl, so held heads are marked from the D side; FA's 'own flop' marking
   replaced by the reload; a kh pulse reg was 40% DCGE), hw_cd02h port
   (warps alone; budgets 11/11), tbtop dec_emit_kill_held + kmark bin
   (coverage), killx now hides kill_valid from dec_emit. d40941e7d pf from
   the flopped picks. Bench 3 seeds PASS, 20 control lines OK.
   Numbers at d40941e7d: dec_slot NGD f-f 45.3 (selection), hd out 17.9,
   hw 9.7; CG-3 74% medium on sl_en (qs copies, rdi, rdip, scnt) STILL OPEN
   (report to FA if it stays after (c2)); 45 of 64.7 flops outside rules.
   dec_emit NGD f-f 45.6, pay_d 42-44 (formation: D15 (2) next), NGD-5
   gone, NGD-7 cr_src valid_q (pre-existing: nxt reads uop_valid; fix by
   own shadow), hw in 12.0, kill mask 10.0; CG clean, 106 of 108.6 flops
   outside rules (TIGHT: cr_src's lo/count/ok/spend are 84 of them).
   Lint: only cv/cvp feedback (needs dec_emit.feedback.json signed by AR).
   bf332a678 D15 (2): dec_entry_t.lst, +64 bits an entry (no field both
   CHWM and PX leave zero holds 64; per-kind placement would mux before
   E's). X1 regs raw mask fields + CHWM nibble popcounts (probe 6.2; prefix
   sums at X1 were 13.5, too deep), X2 dec_lst 14.5 (15.6 through the hd
   mux), formation 12.3 (PX imm add split: imm[3:0]+4p, carry picks
   imm[31:4] or +1) -- under pay_d's 13, no TI-933 needed. dec_slot_lst,
   bench dec_emit_lst + control lstx (ports catch it too). Bench 3 seeds
   PASS, 18 control lines OK. CG: dec_slot 26 of 75.6 outside; dec_emit
   106 of 126.5. Unit NGD still skewed by f-f 44 (hd out 36, pay_d 27-34,
   NGD-7 on xlc/xlm/x1f): judge after D14 (3). Probe files:
   scratchpad/probe/pl.sv, pl2.sv, pf.sv.
   D14 (3) (c2) FAILS (EI-25, EI rev 58, notice sent to FA): sel_fn as
   check-ngd units (scratch units, test/zzprobe kept in scratchpad/zzprobe):
   ct flopped 38.1 (28.2 w/o fanout), dec_ct in path 41.5; step maps 17.4,
   composition+pop from map flops 19.7; bypass path (c1) 39.8 -> take to
   send 4. aa8d364c6 model: CCV_DEC_C1=1|relief (default off), stats
   c1_bypass_defer/c1_rem_defer/c1_cred_held; skeleton build/skel-c1 in
   ei-rtl; runs scratchpad/c1/{base,c1,relief}/all.txt (c1/all.sh, run.sh).
   vadd 1364 -> 1365 under c1. NEXT: report S1, 74-kernel total, six
   redirect kernels, remainder losses (chwidth.multi, ld.pred, st.pred
   kernels) to FA; then RTL (c1): per-slot candidate maps per pop (0,1,2;
   flag variant) a cycle early from queue + X1 regs, pop flop selects,
   composition from selected maps; D14 (4) assertion + 3 bins w/ controls.
   OLD NEXT: D14 (3) (c2) with the fanout term and port
   budgets; (c1) only if it fails; D14 (4) assertion and bins; a
   landing-to-send microtest on both hosts (D15 (1)); report to FA. Then
   dec_ctl (step 4), ccv_dec (step 5), REG_LATE vs the skeleton's view.
   SW-17: on SWEEP-15's release, merge it; roster.json keeps SA's session,
   SI's one entry and EI's session; gate-push.
2. (was 1) DEC RTL step 1 LANDED: pushed eeb95869e (SCOPED PASS 39/39). TI-913
   merged (263ee9315), ei-dec-rtl-lead merged (b31f63b7f, then f21e537ef
   include ccv_ops_pkg.sv, b6e96ee91 qa_en gate). Register EI rev 54: row
   re TI-913, IN-118; notices to TI, IN, FA sent. LESSONS (two red gates):
   (a) a hand-written rtl/ file that imports a generated package must
   `include it above the module: the block read (check-cg/ngd partitions)
   skips rtl/generated/; (b) the gate's module budget (2% of a unit's flops,
   smallest findings first) is not applied by --unit: sum the 'ungated' and
   'small' flops in the --unit log and keep it under 2%. dec_slot now 53 of
   61 allowed; flop-flop 24.2 (limit 25, little headroom for step 2).
   Merging gates: a hold mux does not merge (Yosys re-derives each flop's
   own enable); flops must load their next value under the shared enable,
   and the group's DCGE counts cycles on which any of them changes.
   Next: D13 step 2 (dec_emit) needs Daniel's go. Possible TI row (not raised):
   check-kernel runs neither dec-no-sext nor dec-swap-src at kernel level
   (the decoder test now gates both at word level, so low value).
2. (done) ti4 SV-hosted, TI-880 verified, TI-891 merged and pushed (10d826222).
3. d2224013b on ei-dec-decoder (after merging the push branch, 88cdc3ec1):
   run-tests.sh also runs dec_decode_test (linked with dec_decode.cpp and
   sim/skel/oracle.cpp, no skeleton build; worktree needs the sim/generated
   gens run first: gen-{event-schema,params,interfaces,ops,csr,skel}).
   Counts 18 tests / 19 controls; decoder minimums 4/5. Negative checks: min
   above count, a passing control, a dropped control each fail. After 571564212
   passes: merge into the push branch, gate-push, row IN (floors may rise to
   18/19; gate-scope should map dec_decode*, oracle.cpp, ops.json to
   dec_unit). Merge it into ei-dec-d12-20 at the joint landing.
4. D12 (20) (FA rev 93, DEC rev 60; FI-18 (a), TI-893): the hook's wrong-path
   conversion pads to the word's slots (slotsOfDecoded); break wp-unpadded.
   Done in ead97fa4e on branch ei-dec-d12-20, NOT merged: alone it overflows
   the stub fetchWrong's 1-credit charge (atomkill wp-past-fault: 567
   credit-over-share checks; clean without it; runs in scratchpad/kr11).
   EI-15 (EI rev 25, high): TI (1) land it with the slot-charging fetchWrong
   in one push, (2) one word-level slotsOfWord in stub.h for fetchWrong, the
   stub pad and the model, (3) accept wp-unpadded for both DEC impls; FA (4)
   rule whether a range/length-illegal word that matches a row pads to the
   row's slots (D12 (2); the model sends one today). Notices to TI and FA;
   FI has no session (FYI waits in the row).
   FA ruled (4) yes (FA rev 95): done in 5eacb8226 on ei-dec-decoder
   (Decoded::slots, the matched row's before length/range checks, 1 for no
   row; decoder test 'slots', control ill-unpadded; 74/74 clean, cycles
   unchanged, kr12). Independent of TI: goes in the next push. Merged into
   ei-dec-d12-20. EI rev 26 answered it and asked FA one edge: count by
   opcode alone (FET's ccv_op_attr) when the rest of the fixed mask fails
   (CHWIDTH_MULTI fixes 0xfc0000ff)?
   TI-894 (TI rev 882): TI agreed EI-15; slotsOfWord(word, len) in stub.h and
   wp-unpadded on gate-scratch/TI-fi18 (4cab0a826, parent WIP a3c9ad1ce with
   fetchWrong). TI takes EI's hunk into its push and asked for it on
   gate-scratch/EI-pad. EI switched the pad to slotsOfWord: e3a734f5a on
   ei-dec-d12-20 (needs TI's stub.h). Verified in ti4 (10d826222 + 4cab0a826
   + EI files; kr13): atomkill wp-past-fault clean both impls, wp-unpadded
   hits the cycle cap both impls in the default env (finishes under
   CCV_RAU_DEMOTE=off), 74/74 clean. EI rev 27 answered (hunk inline).
   TI-895 (TI rev 883): no gate-scratch/EI-pad push needed (mainline has no
   sim/dec/). TI's push lands both stubs (slot-charging fetchWrong + padded
   DEC stub); TI rings EI on landing. Then, in ONE merge-and-gate: merge TI's
   push, then ei-dec-d12-20 (e3a734f5a), so the model is never unpadded
   against the slot-charging fetchWrong; check atomkill wp-past-fault (clean)
   and wp-unpadded (cycle cap) under CCV_DEC_IMPL=model; gate-push.
   TI-896 (TI rev 884): EI-16 done by TI in dfbc1500b (generated
   predecodeOfWord by the opcode, bits [10:0]; slotsOfWord uses it). EI's
   14024438f on ei-dec-d12-20: Decoded::slots = slotsOfWord(w), rowSlots
   dropped, 'slots' test adds CHWIDTH_MULTI broken-upper-field (counts 3).
   Verified in ti4 (+dfbc1500b; kr14): 4 decode tests + controls, dec-test,
   74/74 clean cycles unchanged, atomkill wp-past-fault clean, wp-unpadded
   cap. EI rev 29 answered. EI-15/EI-16 close at the joint merge. FA wrote
   it as D12 (21) (DEC rev 61, FA rev 97): matches 14024438f, no change.
   FA rev 96: count by FET's predecode alone (opcode match + slot rule),
   one shared function. EI-16 (EI rev 28) asks TI to make slotsOfWord match
   by opcode, not encOfWord's full fixed mask. When it lands: Decoded::slots
   and the wp pad both call slotsOfWord, drop rowSlots, add a CHWIDTH_MULTI
   wrong-upper-bits word + control to 'slots'.
4. O-100 ranges and F-ILLEGAL kernels when they land (dec-no-range must fail).
5. Serial 8/9 (D12 (11)) once OOE decodes serial 8.
6. DEC RTL: step 1 in scratch (see 'DEC RTL'); steps 2-5 next. Remove scratch ti4 and ti905 when done.
