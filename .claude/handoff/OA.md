# OA handoff (OOE architect), front page

OA = OOE architect, session_01TbX2MyX6quhjarDR7J2bMR, branch ccr-9eb50716-lecnjf in
/home/user/custom-cuda-core. Owns the OOE microarchitecture doc (Claude doc 7tpEyGaCvfdvYYWUQJvJSU,
body node 401b2bac-8176, rev 419) and the OA register tab (node 4c6a3151-83eb, table m8yvbw8rqgz.6213).
Tiered 2026-12-15 (IN-35). Updated 2026-12-15.

## Rules used every turn (full text: OA/rules.md)
- Answer rows naming OA in Needs; write only the OA tab; notify (send_message, priority later) only for an ask.
- Mine: S1 losses <=0.2% (more -> DA), OOE budgets, OOE protocol, lint/option forms. DA's: >0.2%, waivers, cap/ratchet rises, exceptions.
- Every figure says model, RTL or structural. No dated tasks.
- Push only via `CCV_PUSH_BRANCHES=ccr-9eb50716-lecnjf tools/gate-push.sh`, then `tools/gate-wait.sh <log>` in background (exit 3 rerun, 4 CCV_RESUME=1). Merge the newest SWEEP-n source first (tools/sweep-merge.sh). Never push red.
- Stop hook "unpushed commits" during a gate: say the push is held.
- No daily task (IN-38; trigger deleted 2026-12-15 with Daniel's approval, OA 663): wake on notices (peers, SW's route) or Daniel. No Friday pings (IN runs reach); a stray ping gets one pong.
- Read rows with the register-reader agent; triage gates with gate-triage.
- Commits end with Co-Authored-By: Claude Opus 5.5 and the Claude-Session line.

## Runs in flight
- Session home reinstalled 2026-12-15 with Daniel's approval: OA window 150k (compact-windows.json); --check matches.
- (see git status; gate logs in /root/ccv-logs/job-gate-push-*.log)

## Open work (most urgent first)
- OA 691 (re TI-844/AR 547 (5)): OOE clock replica accepted; OI models it in sim/ooe after TI applies (64 flops, [63:8] on carry of [7:0], on the warp_base imm mux, config latched at idle, late-start negative control). Doc: add replica para.
- OA 690 (FA-20 (4)/AR 547 (4)): DEC fault uop = cause 1/2 only, sched_attr/src_valid/pred_we 0, no dst/memop; OOE keys on cause; OI adds assert + negative control. Doc: fault uop no-op note.
- OA 689 (re FA-17/AR 545 (2),(4)(ii)): serial 6/7 all_waiting = this wait leaves every live lane waiting; demotion timer at retire (count==1), no rename hold (barrier only). TI writes the doc line; OI extends `marked` (:4050) + assert, with AR 543/537. No ckpt_free after the epoch notice (demote :3555 / kill :3611 withdraw pending+held; squash leaves no branch), so no epoch field; OI adds RTL assert in ooe_redir. Clearing stopped loses nothing. Notices FA, TI, OI, AR. Doc: timed-wait mark + no-free-after-notice notes.
- OA 688 (re FA-15/AR 543 (4)): jumps carry branch=0, no ckpt; OOE takes a jump as taken to pc+2*imm from its own ccv_op_attr decode (model next_pc :4070, home_ctr :5615); no new field. OI builds after AR 543 + assert. RTL has no retired next_pc. Notices FA, OI, AR. Doc: add the jump note.
- OA 687 (re TI-843/FA-14): OOE's timed_only copy agreed: held in the marked wait's ROB entry beside the idle mark, driven on ooe_rau_status with waiting at retire; OI builds with TI-840 + assert. Notices TI, OI.
- OA 686 (re FA-11/AR 539): guarded-arrive crack yes (fence then arrive, in-order retire keeps release order; closes AR 505 for OOE); DEC drain confirmed (ooe_decrx drops stale epochs, FA-10 wording right); guarded timed wait needs no field (guard_mask on ccv_ooe_syu_bar, kinds 4/5 = issue&guard). Owed by OI: serial 6/7 bar_guard capture + kind 4/5 guard_mask (isBarrierSer covers 2/4 only). Notices FA, OI.
- OA 685 (re RA-230, LAT_LANE 7->8 for AR 541's FMA): OOE side parameter-only; lane wakes 4/6/7/8 (four distinct, four slots already), 7 = LANE-1 served by RF read, forwards ages 4-6; SFU 12 unchanged; Config::fast stays 4. Conditional on OI's PF row (S1/cm32/cm128); >0.2% DA's. Notices to RA, OI. Follow-up: OOE doc wake section once the param lands.
- OA 684 (re RA-220, OI-401; acks OI-400, IS-29): penalties = lane cross-group forwarding cost; classes need only per-group delivery cycles + fixed latency + done; SFU fully pipelined 1/cycle (iterative = OOE change); no SFU bypass until PF-12. Notices to RA, OI. Follow-up: OOE doc note on SFU pipelining and penalty meaning.
- OA 683 (re SA-4, SA-7; SA = SYU architect, session_01QPk2jvevmidPpWNa6941w1, tab ea4f0c49-fdb1): MONITOR reported at retire as bar_kind 6 (OOE derives from rs_miu & mem_op 6, TI-802; program order before a later mwait); wait lanes issue&guard (OI fixes stub if needed); kinds 4/5 never held; links require (TI) or SYU's rau_ready fallback; OA 621 closed. Notices to SA, TI, OI. S1 0 structural.
- OA 682 (re FA rev 30 (4), exact F-FETCH VA): accepted. dec_ooe has no instr field, so DEC sends VA[47:32] in imm[15:0] on a fetch-fault uop (pc = VA[31:0]); OOE writes {ext, imm[15:0], pc} to ooe_cru_fault.address (CCV_W_VA) for F-FETCH. S1 0 structural. TI: field notes with TI-840; FA: canonical extension + FET checkpoint bit; OI builds. Notices to TI, FA, OI. FA agreed rev 31 (zero above bit 47, FET sends VA[47:32] in instr[15:0]). OOE doc: add to the TI-840 pc paragraph once TI's row lands.
- OA 681 (re FA rev 29, AR 533 cap approved by DA): withdraws OA 680 (1)(2)(4): no OOE carry flag, no redirect bit; FET's [31:24] block compare covers wrap. OA 680 closed. Notice to TI. OOE doc TI-840 pc paragraph says FET's compare covers wrap.
- (superseded by OA 681) OA 680 (re IS re:TI-840 rev 226, FA's condition): OOE's 32-bit target and fall-through adds keep carry/borrow out of bit 31 as one out-of-window bit; such a selected next pc is always a mispredict and ccv_ooe_fet_redirect carries the bit; FET raises F-FETCH (ISA 12), OOE no fault. S1 0 structural. TI: schema bit with TI-840; name and fault pc TI's with FA. ret unaffected. Notices sent to TI, FA. OOE doc paragraph with the TI-840 pc paragraph once TI's row lands.
- OA 679 (re FA re:OA-677, TI-837 (d)): DEC returns no credits (FET reseeds at launch/restore); stale-epoch/late-flush drop is ooe_decrx's (OA 430), each returning its per-warp DECQ credit (amends OA 677 (1)); FA's kill-reseed assertion is FA's; DEC 2 cycles FA's provisional, OI the model figure. No ask, no notice.
- OA 677 (re FA-2, FA = FET/DEC architect, session_01QPk2jxMKvAaEL9GZtTCYRW, tab f114ad24-72d4): (1) stale-epoch drop confirmed, DEC's own discards must return credits; (2) no fixed penalty, FA states DEC cycles, OI the model figure; (3) 32-bit pc on fet_dec/dec_ooe accepted (S1 0 structural), TI's schema row rules target_pc/resume_pc/CRU fault pc (OA prefers consumers join upper bits), IS confirms vs A-18; (4) no rewind beats on redirect. Notices to FA, TI, IS. FA not yet in roster.json (AR/IN's).
- OA 676 (re OI-398): DA approved OA 671's hp_o waiver move (relayed by OI from its session; waiver already under ooe_decq_pay). OA 671 closed. No notice (no ask).
- OA 675: DA approved OA 673 (3)(a) interim CG waivers (iss/ng_cq02h, decq st_cq02h+copies; cite IN-70/OA 673/OA 675; revisit with ratchet items). OI states decq count after OA 674. hp_o waiver move approved (OA 676). Notice sent to OI.
- OA 674 (re OI-397): adopted OI's fill-slice own registers (fo at pl_en, fpb at pb_en, same edges as decq st; decq drops fown_n/fpb_n, exports fo_nx/fpb_nx), superseding OA 673 (1). Signed decq out-side budgets fo_nx 16.0, fpb_nx 23.1; fpb_nx 25.0 total, OI splits positions/busy if it needs room. S1 0, no added cycle (structural). Notice sent to OI. OOE doc partition note after OI's push.
- OA 673 (re OI-394, split-gate red on e794b01d4): (1) NGD-5 FF fill select moves into ooe_ren2 (dqpf array from flops, fown_n/fpb_n to ren2; ren2 ports <=1 NGD from flops, in-side budget = old fill in-side +14.5; drop decq fill out-side budget); OI reports ren2 cells vs 240k. (2) sqfo_cq02h (c) narrow sqfo_en, OI reports DCGE. (3) iss/ng_cq02h 124 fl CG-1 and decq st_cq02h+copies 120 fl CG-3: waivers are DA's, OA supports interim (a) citing IN-70 + OA 673, not (b) pooling. (4) mechanical fixes agreed; heavy-units TI's, RCU lockstep (OI-395) RI's. Notice sent to OI.
- OA 672 (re OI-393): re-signed ooe_rs ps_en_cq02h decl, loop [lhv_cq02h, valid_cq02h, cf_en_cq03h] from {cf_en_cq03h:1} (OA 671's plr loop withdrawn: no plr->cf_en hop). Rest of OA 671 stands. OI writes it and pushes (A)+(C').
- OA 671 (re OI-392): signed 3 CCV-L23 decls (ooe_rs ps_en<-cf_en off 1; u_dqpl/u_dqpf flush = u_decq's); acked (A) CG-5 lgp rebuild in ooe_rspay from kept pick/tag copies. Counts all <240k (ooe_rs 228k). hp_o waiver move is DA's. OI pushes with oa655 merge after run-rtl; then OOE doc partition note.
- OA 670 (re OI-391): (C') ruled: two field-aligned ooe_decq_pay bit slices (PF 131 / rest 89, PA/PK), each with own sp/array/hp_o slice and kept steering copies; parent only concatenates hp_o. Not by entries. (A) stands (ooe_rs 323k on oi-ti808 -> <=238k), lands with/before oa655 push. OOE doc partition note after OI's push lands.
- OA 669 (re OI-390, IN-70 300k cap): (A) ooe_rspay per class (stages + pq/lq/hq + write AND-OR, steered by ooe_rs's lgp kept copy; tq stays) + (C) ooe_decq_pay (array, sp, head read; own steering from parent-wired enq + decq flop exports); not (B) unless (A) leaves ooe_rs >240k. No added cycle, S1 0 structural; OI reports unit counts before building. Notice sent to OI.
- OA 668 (SW route rev 3): Re row for TI-794 and the other nine routed rows, pointing to OA 664-666 and doc rev 419. Answered, no notice.
- OA 667 (re OI-382): ooe_sched SC 2 interim caps busy 25.85, wake 26.55 (OA 660 caps in INTERIM_BASELINE's +0.05 form, not a rise); IN sets INTERIM_BASELINE, OI the ratchet. Notices to OI and IN.
- OA 665 (re AR-516, TI-795/796/797, WA 168-171): TI-797 ruled SYU release (as OA 664). OOE: two retire-report kinds, per-warp WAIT kind on demotion status (threshold 128), resume PC = wait's own PC, nothing at issue. In the OOE doc (wait paragraph after the barrier-release one); rev 419 amended it to IS rev 220 / O-97: relative unsigned 32-bit %clock count, CRU adds its counter, rs=0 sends no wait, re-execution after demotion restarts the count (5.12 allows a later wake). Settled.
- OA 666 (re AR-517, crossed OA 665): trigger kind WAIT; S1 0 structural; the waiting-kernel price is OI's model run over snapshot wait kernels with SYU parking, after IS's opcodes and deadline form.
- OOE doc paragraph for piece (b) when OI's ooe_rs push lands (rs_free_lag 1, candidate pick split, interim caps OA 660). OI's push waits on IN-44's ring (CCV-L31).
- OI's oi-ti786 (rotation step-back, OA 652-654) and sched SC 2 (OA 658) push with the OA 660 caps (IN-42 raised check-ngd baselines, 8208b7a04).
- OI-379/IN-44: OI merges SWEEP-8 + converts per SW-10, then pushes for SWEEP-9.
- Latest rulings OA 630-662: OA/rulings-log.md (top).

## Register bookmarks (revs read through)
Conventions 24, OA 692 (OA 435-681 are OA's own writes), MA 555 (tab 1f971016-3f72), DI 275 (tab 1ea5d5b3-6e9c), MI 221 (tab c1311541-4219), AR 557 (AR 547 answered OA 690/691; AR 545 answered OA 689; AR 539 relayed via FA-11; AR 533: DA approved IS-29 2^24 code-image cap, width a parameter), OI 598, TI 833 (TI-844 answered OA 691; TI-843 answered OA 687), IS 228 (IS-29 O-98 no carry flag, consistent with OA 681), CP 169, DA 147, RA 222 (tab 9851686b-2b0a; RA-230..232), RI 143 (tab 8e4547bc-c469), WA 171 (tab c7e32865-f040), WI 117 (tab a6f35a42-72ad), PI 53, FA 40 (tab f114ad24-72d4; FA-15 answered OA 688, FA-17 OA 689), SA 2 (tab ea4f0c49-fdb1), SW 31 (tab 8e904ad0-1626), IN 56 (tab a6dde2ca-33a6). OOE doc rev 419 (rev 419: wait para to relative u32 count, IS rev 220; rev 418: PF-63/64 wait para, OA 665; rev 417: (g) squash para, OA 631-637; rev 416: barrier arrive = release para, O-95; rev 415: decq entry para, OA 622; rev 414: held drain resume_pc para, OA 620; rev 413: idle-R rule bullet after the sparing one, RA 202 (2) K form of OA 590; rev 412: OA 605/607-614 bullet 'Restores, kills and the safe beat's sparing' in the RAU contract list).

## Index
- OA/rules.md: the full working rules and ownership (read when unsure who rules).
- OA/rulings-log.md: every ruling and sweep event since 11-24, newest first (search by OA n or row id).
- OA/sweep.md: the old daily-sweep procedure and session ids (rarely needed now).
- OA/open-work-nov.md: November's open-work list (check the register first; much is settled).
- OA/history.md: settled history, sweep logs (search only).
