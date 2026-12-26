# DI handoff (DCU implementation)

Session `session_01QPk2jz5TVESyWMKVKjqqEA`, branch `ccr-5e4d6c70-n6402z`
(core and compiler). Start: `docs/dcu-impl.md` (MA's handoff), then
`docs/miu-impl.md` sections 1, 2, 4, 5, 8, 9 read as DI/DCU.

## Working rules beyond CLAUDE.md
- NEVER edit rtl/ or test/ in the main checkout while a gate runs there: its benches build from
  the working tree (gate 01a5c3138 went red on uncommitted bctl edits). Work in a worktree.
- DI writes only the DI tab (node `1ea5d5b3-6e9c`) and mints DI-n.
- Never edit TI's files (schema, params, tools, sim/skel stubs, kernel.cpp's
  makeDcu, blocks.list, rtl/top). Ask with a DI row, TI in Needs.
- `sim/dcu/dcu_p1.cpp` is MA's resource model: read, never edit.
- Model layout (RCU pattern): `sim/dcu/dcu_core.{h,cpp}` (no skeleton
  deps, unit-tested by `sim/dcu/dcu_test.cpp`, `sim/dcu/run-tests.sh`),
  `sim/dcu/dcu_block.cpp` (ports only).
- DI-1 landed (TI-497, cb8ca9be, merged here): CCV_DCU_IMPL=model and
  check-dcu-unit are real; the local hook patch is retired.
- No dates on tasks; no model identifiers in anything pushed.
- Merge a blocker the moment it lands on a working branch, never waiting
  for the daily sweep (Daniel). Ask its owner to move it up (a DI row and a
  notice), and set an hourly check while it is pending.

## Timing frame (DCU-local; checked against the MIU tab's L1-hit budget)
- L = lead (valid) at DCU = H+2; P = payload lands (Stub::has) = H+3.
- Response valid launches at P + (CCV_LAT_L1_HIT - 5): P+2 at 7, P+3 at 8 (C),
  P+4 at 9 (B). A mispredict (C) re-reads as a bank-conflict loser: due + 2
  at the earliest (DI-2).
- A lookup's data-bank access starts at D (P under A and C, P+1 under B) and
  each bank is arbitrated in work(D) from what DCU holds then; the response
  launches at D+2 (A) or D+3 (B, C).

- Memory: 15 GB, 4 cores. Never run a coremark ccv-skel (up to 5 GB each)
  beside a gate: it OOM-killed check-cg once. Gates take ~3.5 h (ngd, cg).
- check-cg --unit never applies the module budget (max(2% flops, 7)); use
  scratchpad/cgbudget.py <unit> (execs check-cg with the budget printed).
- Scratch worktrees (never push from them): scratchpad/m0w (old port work),
  scratchpad/ma33 (MA-33 debug instrumentation: g_dbg_site, DBG prints).

- cgbudget.py does NOT run check-cg's form rules (if/else enables, unnamed
  enables): also run tools/check-cg.py's form_findings on changed RTL
  (import the module; anything but 'written every cycle, under no enable'
  fails the gate outright). dcu_wb failed the 699584f27 gate on it.
## Open work, most urgent first
NOW (newest): TI-989: merged TI's 2765f5b60 (CCV_RST_LAT 2 with every block's reset stages, carrying DI's
   bef8fcb81 reset stage and 4a12170d7 CG unit; DI-310 done) as 4c1df440b. kill-cmpl conflict took TI's/MI's
   1160 (trips both controls pf on or off). Under RST_LAT 2 the dcu=model,miu=model lnorm1-straggler window moved
   to 399-404: pinned 401. Full DCU-model check-kernel green. 831f5248e SCOPED PASS 40/40, pushed; DI-315 (rev 364), TI and SW notified.
   MI-264 (MI rev 283): MIU interim top at MI 7474415f9 carries 50f13071c as b5938d847. Merged it (14ed50bbf):
   the 36 lead arrivals 2.2 land on main; DI-fan's rest (fanout copies, cq, cq waiver, arrivals 0) was already in
   via TI. Its gate (dc6a656f3) is RED on RST-2 global only: block miu reset at cycle 1, needs +1 stage under
   RST_LAT 2 (MI's ccv_miu has no reset stage; MI's tip lacks TI's 2765f5b60). DI-316 (rev 365, row .561473) asks MI
- TI-998 answered in DI-317 (rev 366): the pf count bug was the model's (fillWrite left m.pf on a
- MI-266 fix merged (b631ea879). Gate on 34918293c (7 h) red only on check-cg: ccv_miu peaks 2558 MiB,
  not in tools/heavy-units.json. DI-318 (rev 367, row .564228) asks IN to list it (MI FYI). Merge IN's
  commit when it lands, then gate-push again. TI landed the TI-998 fix (TI-1020, d28c10bb0).
  dirty-victim entry). Fix 47e552db5 on gate-scratch/DI-ti998 for TI's pin move; on this branch as
  b5080b0bf. SWEEP source 06245bab4 merged (de40afdb5). All held with the MI merge; backup
  gate-scratch/DI-mimerge. Worktree $S/pin885 is TI-998's repro (skel + cm128 oracle built).
   for ccv_miu's reset stage + CG unit. Hold the merge unpushed; when MI's fix lands, merge it, one gate-push.
Before that: DI-314 (rev 363) done: bf0a3b868 pushed (SCOPED PASS 31/40) with MI's 221dc9311 and SWEEP-20
   source 40eaa31b4 merged; re-pins stream l1_hit 408, pca-kill-keeps-late env=CCV_DCU_UE_INJECT=2; kill-cmpl
   stays 1930 (pf off). MA 702 (DA) lifted the MA 700 hold; SW notified that SWEEP-21 can take the branch.
   Waiting: IN on the 6 reset-stage flops (IN-173), TI on 4a12170d7 (DI-310).
Before that: MI-258 (MI rev 277, re MA 700): SW holds DI from b59bb7404 (cap-2 flip) out of sweeps until DA rules. DI-313: SW may take e8e546083 + 4a12170d7 (no flip); keep new sweepable work off the flip; on the fallback revert, merge it and re-measure our dcu=model pins. Before that: IN-173 (IN rev 153): block 2% counts every flop outside the rules incl. waivers; dcu 2929/3010, 81 headroom. DI-312 acked (MA, IN noticed): cite flop count + block total in every row adding flops; ccv_dcu reset stage (6) pending. Earlier: idle on DI-311 (closed DI-306, rev 360): MI's cap-2 flip 85ddd45d5 merged as b59bb7404,
   pushed f6449728f (SCOPED PASS 30/40; DI-main moved). Pins: gather@IDS=8 hit_under_miss 17 (needs
   check-kernel's RAU env, line 329; 10 without it), stream l1_hit 411; movi 283, kill-cmpl 1930 hold.
   MI and TI notified. Waiting: IN's merge rerun and TI taking 4a12170d7 (DI-310).
PREVIOUS (12): MI-256 (MI tab rev 275) rang DI-306; done above.
PREVIOUS (11): DI-310 (rev 359, row m8yvbw8rqgz.555664; IN, TI notified) answers IN-168 (3): 4a12170d7 on
   gate-scratch/DI-rst (di-rst in $S/rst, on bef8fcb81): unit ccv_dcu in test/dcu/cg-units.json (PCA's
   ccv_pca form; 33 blackboxes from $S/dcu_hier.py), cg-build.sh case ccv_dcu, bench test/dcu/tb_cg_dcu.sv.
   check-cg --unit ccv_dcu passes (6 flops, 7 allowed; $S/cgdcu/cg.txt). NGD needs no top unit. Waits on
   IN's merge rerun and TI taking it into TI-rst2.
   Main: PUSHED b299c081b (SCOPED PASS 12/40; DI-main too). DI-309 (rev 358, Closed) answered TI-971.
PREVIOUS (10): DI-308 (rev 357; TI, IN notified): DCU's reset stage for CCV_RST_LAT 2 (TI-972, AR 598):
   bef8fcb81 on gate-scratch/DI-rst (worktree $S/rst, branch di-rst, on 37ed77e27): six kept rst_n
   copies in ccv_dcu (gen-interim-top.py), top nets stage-tagged (CCV-L29), lint 0. TI merges it into the
   one RST_LAT gate; IN runs check-cg RST-2 on it + TI-rst2. Main: merged TI-971's 2312be1bf (DI-307's 3
   fixed) as 1acaac5c2; stream re-pinned 407 -> 402 (MIU cap 1 default again, f9b3dc8ba/MA 681; cap 2
   gives 407). Kernel ($S/ck-dcu3.txt): only gather (2 at cap 1, 1 at cap 2; pin 3) and movi (279) fail:
   DI-306, waits on MI.
PREVIOUS (9): DI-307 (rev 356, TI notified): TI's script changes for the DCU model (heldrw at:760 -> 695;
   stream host kill 2930 -> 2200; kill-cmpl controls with CCV_DCU_PF=0 at 1930). 4a16b1768: the model
   takes CCV_DCU_CE_SECOND_UE (transient: CE, UE, corrected; line kept) + unit test ce-second-ue, and
   DI's pair re-pins (ce_second_answer 93, lnorm1 398, held-wait 685, pca-kill 1428, stream l1_hit 407).
   Full DCU-model check-kernel ($S/ck-dcu2.txt): 5 FAILs left = DI-307's 3 + gather/movi (DI-306).
PREVIOUS (8): DI-306 (rev 355; TI-969/MI-253): once MI's cap-2 flip lands (MI rings with SHA), merge it
   by SHA, measure under CCV_DCU_IMPL=model CCV_MIU_IMPL=model, re-key tools/check-kernel.sh IMPL_PINS
   `dcu=model,miu=model gather@CCV_MIU_DCU_IDS=16 hit_under_miss=3` -> IDS=8 (MI measured 10) and the
   movi-in-lane pair total (283 -> MI measured 285). Pin rows only. Also: 11 kernel checks fail under
   the DCU model regardless (MI-253 lists them): DI's toward DCU M0.
PREVIOUS (7): PUSHED 2cfc35063 (SCOPED PASS 40/40; DI-main too): merged IN-158's f5d3bcea8 (multi-index
   lint + MA-signed u_fill.rstp_cc02h) as 1da100151. DI-305 (rev 354) closes DI-304, FYI IN, MA.
   gate-scratch/DI-rstp is spent. Next: DI-fan/DI-lead still wait on TI's 4 links.json ends + MIU's RTL top.
PREVIOUS (6): PUSHED ae4851e33 (86e6cfd8c rarb retags for IN-152 (1); SCOPED PASS). MA 686 signed
   u_fill.rstp_cc02h (5328bc3b0 on gate-scratch/DI-rstp); DI-304 (rev 353) asked IN to land the pair.
PREVIOUS (5): PUSHED 93297e20f (SCOPED PASS 40/40; gate-scratch/DI-main too). Carries d6249a816 NGD-7
   budgets, 009af0060 bctl copies, ba10e522a fwent, TI d9073e7c8 (DI-301 fix, merged as fecd8108f), and
   de7d48465: fill's keep copies bnl_q/fpend_q were merged with their non-keep twins new_q/fv_q (NGD-7
   wants BOTH twins (* keep *)); twins now keep, fill required and rarb arrivals back to 0.7. DI-302 (rev
   351, row .547033) answered TI-955 and IN-143 (ce08b6e00 already an ancestor), FYI MA. DI-301 closed.
   LESSON: after notice.py fresh, merge by full SHA, never FETCH_HEAD (fresh refetches it).
   Next: the DI-fan/DI-lead pushes still wait on TI's 4 links.json ends + MIU's RTL top (PREVIOUS (3)).
   ($S/fb, $S/da114 removed; the diff is $S/da114-experiment.diff.)
PREVIOUS (4): main tip d6249a816 (on gate-scratch/DI-top), NOT pushed (origin ee9962058). Over 1e17531df:
   ba10e522a fwent feedback entry (MA 678 signed), 009af0060 bctl fl2s + gfar copies (NGD-1 26.86 -> 26.3,
   ratchet 26.81; gfar is 1 ungated flop in the module allowance 90/111), d6249a816 NGD-7 required = reach
   + 0.1 on DCU-internal outputs, reader arrivals raised (MA 678 (3); bctl mc_cc04h 19.9 and vck_set 2.8
   cover map and map -r). All checked in $S/fb: units clean, block dcu fails 0, run-rtl 221 pass, lint 0.
   BLOCKED on DI-301: TI's sim/skel/channel.h Sender keeps valid_k lead bits after a message; fix proposed
   in $S/ti-lead-clear.patch (TI's file: never commit it). TI ccr-183cc441-doowtf still 5cd82da25 without it.
   When it lands: notice.py fresh, merge TI, one scoped gate-push (everything bundled), then DI-main.
   Maybe a DI row to MA: mc_cc04h required 18.0 -> 19.9 (internal). Remove $S/fb and $S/da114 when idle.
PREVIOUS (3): main tip aa41d38f2 (SWEEP merge on c1ff68d0a, 72fff3b9d bctl fix), on gate-scratch/DI-top,
   NOT pushed (origin ee9962058). Option (1) zero-cycle: MA 666 approved under DA-114, AR-592 confirmed.
   Worktree $S/fan (keep until merged; gate-scratch/DI-fan): 7f6c0b995 merges TI-fan 6bc183a00 (Unbuilt),
   6158d4c03 rewires DCU to fanout_copies (boundary fanout 274 -> 0), aa7c4f81d flops rau_dcu_clr into
   dcu_mon's cq (a broadcast can't be in links.json no_flop_port_budget: must go straight into a flop;
   model mon_clr_q_, mon_tb, dcu_test move with it). cq fails CG-3 (0%/2%).
   DI-297 (rev 346, row .536895; corrected by delete+insert) to TI, MA, AR: TI add 4 links.json ends
   (miu_dcu_req@dcu, mlc_dcu_rsp@dcu, mlc_dcu_probe@dcu, dcu_mlc_probe_ack@dcu port credit); MA rule cq:
   (a) CG-3 waiver under rule (b) rev 564, block 2% (96) [DI rec] or (b) rau_dcu_clr valid lead (TI, WA).
   Measured with the 4 entries + arrivals 0 ($S/ccvdcu-ov.json) + cq: block dcu fails 0.
   When TI lands: merge TI's branch, cherry-pick 6158d4c03 + aa7c4f81d (+ waiver per MA), add
   rtl/dcu/ccv_dcu.ngd.json (arrivals 0; >2.2 on miu_dcu_req lead fails), one scoped gate-push.
   MA 668 ruled cq (a); AR-593/MA 669: lead_set_index (+k1..k8, s0..3) arrival 2.2 in ccv_dcu.ngd.json,
   MIU required 0 (MI). 75037ee6c split: f3627bdd8 (cq waiver, push set, gate-scratch/DI-fan) and
   50f13071c (36 lead arrivals 2.2, gate-scratch/DI-lead), held until MIU's RTL top lands: MI-243, MIU
   can't declare on a stub, and lead_cross's field sum fails at the default (34.8). DI-299 (rev 348,
   row .542280) asks MI to cherry-pick 50f13071c with its top. Push needs only TI's 4 ends + fanout_copies
   on a working branch; then cherry-pick 6158d4c03 aa7c4f81d 0f8c7738a f3627bdd8.
   Bookmarks: MA tab rev 664, AR tab rev 603.
   Block check tool: NGDROOT=<repo> $S/ngdopt3.py check [ov] (10-15 min, bg); remeasure <unit>.
   Worktree $S/da114: experiment only, remove when idle.
PREVIOUS: tip 72fff3b9d (bctl tpf-late fix) on e9c1fafe0 (IN rzr9cy merged), on gate-scratch/DI-top,
   NOT pushed (origin ee9962058): the gate stays red on ccv_dcu's boundary fanout until it is settled.
   DI-295 (rev 343, .529903): per-field counts (valid/lsi k9, rid/fold/drop k3, mlc valid/rid k3, 432 flops).
   AR 590: (2) flopped ends default; zero-cycle needs DA-114's run; if approved, (1) preferred.
   DI-296 (rev 344, row .532237) to MA, AR, TI: DA-114 run S1 +1.30% (170158->172361, 78 kernels;
   cm32 -1.7%, cm128 +1.5% retired in 45k) = over 0.5%: MA's to approve zero-cycle -> option (1);
   option (2) check: all clear after 72fff3b9d (bctl lsb_cc01h 24.74 -> 22.8 <= 23.6).
   Waiting: MA/AR confirm, TI's fanout_copies (option 1: rewire banks to copies) or links.json/params
   (option 2: budgets at fanout-term arrivals, $S/opt2-overlay.json). Worktrees $S/da114 (experiment,
   never push), $S/bfix (done; remove). $S/s1.sh <repo> <out> runs S1+cm.
EARLIER: branch tip 0fce21583 (on gate-scratch/DI-top), NOT pushed (origin still ee9962058).
   25f4e9166's gate was red on logic depth (block sums) + SV-hosted; SV-hosted fixed by 6a9704019
   (svh.py: a tp-idle stop is a divergence; check-sv-hosted svh=0). Block sums: Daniel allows DI to set
   budgets whose two ends are DCU child ports; 0fce21583 sets 158 from measurements ($S/ngdopt.py
   measure|check [overlay], $S/ngdprop.py -> $S/dcu-overlay.json): 1095 child-to-child findings -> 0.
   Left 274 boundary findings (miu_dcu_req_s0..3 valid/payload 25-26 pins, mlc_dcu_rsp 9 pins: >4 pins,
   not straight into a flop, AR rev 285 (5)); no budget fixes it (bctl rv/lsb ir 23.1/24.7).
   DI-293 (rev 341) to MA+AR: (1) link copies [DI recommends] (2) +1 cycle capture (3) AR excuse.
   MA 659 (MA tab rev 654) RULED (1): sender copies, kept flops, bit-equal, arrival 0; Needs TI (schema +
   mlc stub), MI (miu_snd), DI (each bank reads its copy, recount, block check), AR (consent).
   DI-294 (rev 342, row .528301) gives the pin counts + grouping (8 per-bank copies for valid/lsi,
   2 for rid/fold/drop and mlc valid/rid); waits on MA's confirmation and TI's copy names.
   Push waits on DI-293 (block sums red otherwise) unless Daniel says to push the interim top red-free
   some other way. Also pending: merge IN's rzr9cy (conflict heavy-units.json: take IN's side).
OLDER: bundle gate on 073e4db7e (log /root/ccv-logs/verify-073e4db7e-20261219-1219.log) RED, nothing pushed.
   Fixed (uncommitted in main): ngd-units dcu_top blackbox +dcu_cred; pfcfg_tb result line labels
   "control credlate:"; dcu_cap crd_d_cc02h assigned under `ifdef (check-cg's source form read rst_r01h as an
   enable); cg-waivers split dcu_cred's multi-name waiver into ent/std (credit), + dcu_cap and dcu_pfcfg
   crd_q_cc03h credit waivers (max 1). New units dcu_clk (NWAKE 1) and dcu_hdr (type 7, INST 0, OWN 0),
   benches test/dcu/tb_cg_dcu_{clk,hdr}.sv (PCA's pattern). OPEN: block dcu needs units at BANK/BK 1..7 for
   bctl/bord/bstd/btag/mshr: DI-283 (rev 331, .512382) asks IN+MA (a) 35 units (b) straps in check-cg
   (DI prefers) (c) BANK port. Push waits on that ruling (block budget otherwise red). dcu_hdr fails CG-3 (rdata_q 47-52% at OWN 0):
   DI-284 (rev 332) to TI (header fix/waiver) and MA (OWN 1?). Committed 80c5d7c7f, on gate-scratch/DI-top.
   TI-934 (rev 921): TI takes (a) for DI-284 (rdata_q loads only on non-err); merge it when it lands.
   DI-285 (rev 333) to MA, IN: strap option (c) measured in worktree $S/strap, commit c7a470d49 on
   gate-scratch/DI-strap (own-flop capture). bctl misses NGD (fls 25.6, fbk/lsb 25.1, NGD-7 on vent);
   btag/bstd miss the CG module allowance (+3 strap flops). DI recommends IN-136's fallback (straps as
   constants in the checks).
   IN-138 (IN rev 122): strap = .ngd.json {strap:true}; folding stays Daniel's question; interim
   step 4 keeps a parameter whose strap fails only on folding. DONE in $S/strap d0d840b38
   (gate-scratch/DI-strap): bord/bstd/btag/mshr read bank_cr00h directly (CG passes, benches 92/127,
   lint clean); bctl keeps BANK. DI-286 (rev 334) asks MA: 8 bctl units or bctl out of the block sum;
   asks IN the cost. NEXT: when IN's 87799acd3 lands, merge it, rerun check-ngd on the 4 units, then
   bring d0d840b38 into main (after TI-934's header fix), gate-push.
   MA 647: eight dcu_bctl units (not bctl out). DONE 669c059d3 on gate-scratch/DI-strap: units
   dcu_bctl_bk1..7 (params BANK k, cg-build -GBANK=k -DBCTL_BK=k); bctl_tb's other-bank noise avoids
   kBank (bank-0 stream unchanged); run-rtl.sh bank 5 seeds 3, 7; check-cg dcu_bctl_bk5 rc 0. Seeds
   outside the suite (2, flood 5, park flood 4) fail only bin pf_head_left, at bank 0 too: not a bug.
   DI-287 (rev 335, .519196) asks IN to add bk1..7 to heavy-units.json BEFORE the next gate-push
   (else check-cg fails them as unlisted over 2048 MiB), and re-asks for 87799acd3.
   IN-139 (IN 123): 8 units ~25 min serial on a cache miss, no objection; 87799acd3 lands with
   878191a38 (strap_cover proves ccv_dcu's 3'd<i> ties) and 5e6b5d34e, not pushed yet: wait for IN's row.
   TI-935 (TI 922): DI-276 (1) + DI-279 (b)(c) at 3aa125f58 (ccr-183cc441-doowtf). Direct merge FAILS:
   sweep-merge can't settle rtl/lint/bad_conn12.sv (IN 9c73d66b6 vs OI e2e3c5e06, different fixtures,
   same name) and tools/check-1d.sh. DI-288 (rev 336, .520546) to IN, SW. Take TI-935 via SWEEP-15.
   IN rev 124: IN merges TI's branch with bad_conn12 resolved (e2e's fixture -> bad_conn14) after the
   strap push; bk1..7 heavy entries in 200f095ab.
   MA 649 (Daniel): no folding through ports; bctl goes to the strap port, the bk units go. DONE 107152b97
   on gate-scratch/DI-strap: binary bank_cr00h (one-hot measured: lsb 26.8, ff 27.5, did not fit;
   kept in $S/bctl-onehot.sv); binary gives ff 26.3, inputs under 25; strap finding (arrival 13) left
   for IN-138's code. CG 108/111.1, run-rtl 221/221. bk1..7 units removed from cg-units.json. DI-289
   (rev 337, .521712) to MA, IN (drop bk1..7 heavy entries; DI-287 withdrawn).
   IN-142 (rev 125): straps live on IN's branch 932c0d507. DONE a9084cf37 on gate-scratch/DI-strap
   (merge of 932c0d507 onto 107152b97): check-ngd bctl/bord/bstd/btag/mshr/dcu_top all rc 0, strap
   finding gone (bctl ff 26.3 <= 26.81, bstd fi 25.9 <= 25.95), lint clean. DI-290 (rev 338, .523293) to IN.
   NEXT: when TI-934 lands: merge it + IN's branch into main, merge gate-scratch/DI-strap (a9084cf37),
   regen, back up DI-top, notice fresh, gate-push (scoped).
   SWEEP-15 (SW rev 59): source 64be2e6ad (has TI-935, not TI-934) conflicts with main on bad_conn12.sv +
   check-1d.sh (IN's vs TI's fixture). DI-291 (rev 339, .524141) to IN, SW: take it via IN's merge
   (TI's fixture -> bad_conn14), never resolve it here. Merge IN's branch first, then 64be2e6ad.
STATUS (container restarted; old $S, worktrees and logs gone): main = gate-scratch/DI-top 8a61292bd
   (fast-forward over ee9962058): dcu_cred (MA 636 (2)), interim ccv_dcu + svh lockstep (DI-276), dcu_pfcfg
   credit flop (DI-278 (3)), tp-idle per cycle (MA 637; DI-280 accepted by MA 638), tp classes in Core
   (Core::tpEvents/tpMask, testTpKill) with dcu_test tp-<class>-fires / -dead-control (DI-281, rev 329,
   answers MA 638), IN-134 merged (42935280c: interim sums, CCV-L23 kind keys, DCU svh scope; lint 0 over 329
   files; DI-282 rev 330 .511907 answers IN). Being gated as ONE bundle (first measure of ccv_dcu's block sums,
   NGD/CG on dcu_pfcfg). On green: push gate-scratch/DI-main; then the MA 630 exit items left: dcu_err (DI-75).
   SVH set (hit): warm 0 div; cold/one-warm fail first "tp-idle: miss" at 1097/1191; flip, skew, msg caught.
A000000000000000000000. #53 Phase 2d, the interim ccv_dcu (Daniel: "start on the ccv_dcu top"). Work in
   worktree $S/top (detached; tip 0d9904683 on gate-scratch/DI-top, parents bbab9a6ac, 49e16cdad, 019f7f8af;
   rtl/generated, sim/generated copied in from main, never checked in). Generator
   test/dcu/gen-interim-top.py + test/dcu/interim_top_conn.py (FRAME = {wake:4, pf_bq:4, rslot:4}: L23
   misnumbering 54 -> 49 keys, all real loops); rtl/dcu/ccv_dcu.sv + ccv_dcu.tp.txt (84 instances, 157
   tps; --check fresh); children -Wall clean; test/dcu/ngd-units.json unit dcu_top.
   L23 (MA 631/632, option 3, IN-132 (b)): rtl/dcu/ccv_dcu.feedback.json SIGNED by MA (MA 633: 49 keys; bha has bord's
   own why; 8-source loops use {i}, every hop i=0..7 checked with $S/hops.py); regenerate with python3 $S/mkfb.py $S/fbdraft.json <out>, its map of keys to
   assert/control/why). New guards + controls (run-rtl asserts lines): bctl_store_booked (store_nobook,
   dcu_bctl_snb), bctl_mue_withholds (mue_ignored, _mui), bctl_cap_holds (nocap, _ncp), bctl_khd_wb (khd_wb,
   _khd0; the khd0 scoreboard control now runs with assertOn(false), the bench's rule), pf_st_sfull_refused
   (sfull_ignored, dcu_pf_st_sfi). Suite dcutop3 green: 213 PASS/caught, 0 NOT CAUGHT.
   DI-273 (rev 320) to MA; DI-274 (rev 321, .498933) answers MA 633 and tells IN the
   per-kind lint must expand [*] and each source's {i}; both notified. IN-132 (a) interim-sums.json + per-kind lint: NOT
   landed (IN rings DI); then lint ccv_dcu with the declarations.
   MA 630 (rev 628) conditions for the 2d exit: tps off the L1-hit path allowed IF each tp checked idle every
   cycle (miss kernel = negative control), dcu_err lands, sums per module over the named interim top;
   ccv_dcu becomes an RTL top only when tp.txt is empty.
   DI-275 (rev 322) to MA: warm start. MA 634 closed DI-274 (feedback final; (a)'s expansion as DI read it).
   MA 635 accepted CCV_DCU_WARM: a bench knob only (no port, no schema); model and RTL preload the same lines;
   data = the kernel's initial memory, check bits from the fill's ECC function; only tag + data (PLRU, park,
   mon, pf at reset). Controls: cold, and one-warm (0x30000 only: hit's last load at 0x30080 misses).
   MODEL DONE, main 177ca75de (gate-scratch/DI-wip, NOT gated): Core::preload, DcuModel::warm(), unit test
   warm-preload. hit: cold 2 misses/1416 cyc, one-warm 1/1383, warm 0 misses 0 fills/1344; mismatches 0.
   DI-276 (rev 323, .502263) TI: dcu_dpi shadow in gen-top, CCV_DCU_RTL section in check-sv-hosted (hit warm
   +, cold/one-warm/shadow-late controls). DI-277 (rev 324, .504149) IN: gate scope. DI-278 (rev 325,
   .505021, moved below DI-277 at rev 326) MA: interim outputs on the hit path: (1) req credits from dcu_cap
   (a flop of the landing valid), (2) dcu_miu_cred_valid = OR of 16 bits: a dcu_cred child or a parent OR,
   MA's call, (3) cru_dcu_cfg_credit from dcu_pfcfg, (4) cfg_rsp_wake later. All notified.
   NEXT: test/dcu/ccv_dcu_svh.sv + test/dcu/svh.py (prep --shim, compare) in $S/top, RCU's pattern
   (test/rcu/ccv_rcu_svh.sv, svh.py; check-sv-hosted.sh 297-376); backdoor preload of btag/bdat/bctl fold;
   tp-idle = the shadow's miss/fill/store/probe/mon/pf counts 0. Then (1)/(3) in RTL unless MA objects.
A00000000000000000000. DONE: #52 the khd victim hold (MA rev 569) pushed, cbd15fb9a (SCOPED PASS; DI-main).
   bctl evh/vfv/vfs group + kvs/vfm at k1; wof joins the grant after the slots' reduction (wof 18.0;
   NGD-1 26.6 of 26.81). Bench --vf (victim lean + stretch) only on seeds 3/5/7 and control novf: without
   it every other control keeps its stimulus (pay_nohold/wf_other/exm_held went uncaught when it was
   always on). ALWAYS grep a suite log for 'NOT CAUGHT': gate-summary shows FAILs only. DI-261 (rev 308,
   .483302) to MA, also answering MA 601. dcu_bctl CG: 108 of 110.6 out-of-rules flops: the next one needs
   a split or a waiver row first. Open: the model CHECK MA asked for in rev 569 (optional).
   DI-262 (rev 309, .484965) answers MI-223 (credit return points, stub vs model; offered a DCU-model cm32 run if MI wants it from DI).
   IN-113/114 DONE: DCU fix (bypass decl, signed MA 616, + explicit loop form) pushed 439f32b0e; DI-265/266 (rev 313) told IN. IN lands de412b223 after MI's two fixes. Local branch DI-in113-merged unused. MI-226: MI-223 closed, no DCU run needed.
   TI-911/DI-268: DONE. TI's 98b99aee3 merged by hand (ea37f9c45; check-kernel AR 436 kept the sweep's no-skip form) + fix ea0633d1e: SCOPED PASS, pushed. DI-269 (rev 316) told TI. gate-scratch/DI-miudef retired.
A0000000000000000000. DONE: the CG/EvictR bundle passed its scoped gate and is pushed (3f3df5593; DI-main).
   MA ruled (a) on DI-259 (MA rev 598): qh_q CG-3 waiver stays; its text now cites 598 (committed, not yet
   pushed: goes with the next bundle). DI-260 (rev 307, .482636) closes DI-259. #49 done. khd (5) deferred.
A000000000000000000. EvictR (#49, DI-256, MA rev 591) in $S/wt580 (gate-scratch/DI-wip 726dcf2d2, on
   main 09e98990f whose scoped gate job-gate-push-20261217-121658-6666 was in flight): bctl EvictR grant/
   ports (vdr wof fwent ewt vr evr vent rvp rvs), gevb dropped (the read is an access), clean_victim
   control, bdat evr suppression, held-fill bound restarts on ewt, bench EvictR stimulus + bins required
   (wof 3 in 4), reseeds (nsd 17 20, park 3 5, park flood 4), model vdirty_lag=1 default. run-rtl green
   but park 2 (since reseeded; dirtl580). TODO: NGD+CG dcu_bctl/dcu_bdat (vdr/wof budgets if >12, by DI,
   tab rev 104's rule), then merge to main + one scoped gate; DI row to MA (bord flv/fbk direct, bdat evr
   suppression, gevb not needed, ewt outside the DI-72 bound) + notice. khd (5) deferred.
   MA rev 592 (DI-256 addendum): lag up to 2 allowed (S1 +7); build lag 2 UNLESS lag 1 fits without
   the 8:1 mux. BUILT lag 2 (4c319a05f): grant masks dpd (V+1), dx = sd_q (vdr's mux only into sd's
   flop), assert bctl_ev_dpd_nogrant; model vdirty_lag=2 default, stale-relook tests start a cycle
   later past lag 1; bench waiter wayAt+2*vv. Model tests pass; bench reseeds pending ($S/rescan.txt:
   default 2, old 2, park flood 4 lose pf_head_left, nsd 17/20 lose bypass - all rare, not broken).
A00000000000000000. PUSHED aeb9a638b (scoped gate green; gate-scratch/DI-main updated). Since 5532c5ba2:
   gl-cycle model, qhw/pkq_en/yd-in-fs, and the CG-1 fix: 9 pure copy flops (vs2r fl2 fl2p exv2 rg2 d3v)
   under exact-change gate cpy_en_cc04h (bctl 106 <= 109.7; NGD 26.6). fk/fw-into-fa tried and reverted
   (yosys extracts fa's inner if as its own enable). DI-255 written (rev 301, MA notified): gl never fires
   on cm128 (15557 both ways; mode 1 15540, mode 2 15467), mode 2/3 attribution, (c) CE-drop case. Next:
   wait for MA on DI-255; then #49 bctl EvictR + victim flop, MA 569 (3) CHECK, MA 577 (b) rarb NGD.
A0000000000000000. HEAD 5532c5ba2 (gate-scratch/DI-wip): MA 578 (3) early hold, 578 (4) store-read pin
   check (sck from gas_q keep copy, park spin_q flop + CG-1 waiver, bctl gl_q one-cycle wait, rev-219
   arrival/required-0 budgets), --nsd, rev 580 pricing, reseeds (bench pf head leaves 1 in 20, was 48).
   run-rtl green (di578rtl3). Bundled scoped gate-push started (log
   /root/ccv-logs/job-gate-push-20261217-011047-16160.log). On 0: push gate-scratch/DI-main. DI-254
   posted (rev 300, row after .469154), MA notified: asks MA about the spin_q waiver and whether to
   price the gl wait in the model (store_pin_wait 2.8k->8k/seed in the bench).
A000000000000000. LOCAL HEAD 6fc6eb976 (gate-scratch/DI-wip, ungated; pushed tip 5b36db48c). #24 go
   hookup BUILT: 58d6e85b0 (bctl pkw/pkg hold, bkw_q, fhqo_q keep flop + assert bctl_fhq_copy, control
   dcu_bctl_pgu park_unheld + assert bctl_park_go_free; rarb w gated on bkw/fhq, control dcu_rarb_gk;
   model defaults park_want=1 store_hold=2, park-ce-unmerged-drop(+2 ctls)/park-free-hold pinned
   park_want=0) and 6fc6eb976 (rarb go select gfi&lim: alate 25.5->24.1, ff 23.5, bkw/fhq 22.1).
   bctl ff 26.3 (ratchet 26.81), CG 109/109.3. DI-253 posted (rev 299, row after .466648), MA notified:
   BLOCKED on MA signing arrival-0 budgets bctl pkw_cc04h/pkg_cc04h, rarb bkw_cc05h/fhq_cc05h (default
   13 -> 31.0/31.3/35.1, gate red). On signature: add to the ngd.json with MA's rev, full run-rtl
   (bg-run dcu-rtl-253 started after 6fc6eb976), ONE bundled scoped gate push. Also asked MA whether
   CE unmerged drop needs a stimulus under park_want=1.
A00000000000000. LOCAL HEAD a14f3eb44 (gate-scratch/DI-wip, ungated; on 96b8b7657 store-read hold DI-251,
   72b9a3808, 58d871b56, eb01e878d, 6d97b4191; pushed tip 5b36db48c). MA rev 577 (b): fhq (aged fill as
   bctl's fill-hold flops see it drops the want) BUILT in model (parkFree; CHECK yields<=2; bins
   dcu_fill_aged_yield/dcu_want_fhq; controls dcu-fill-aged-nohold, dcu-fhq-off). Priced p252: w1+fhq =
   w1nofhq (S1 162261, cm128 15540); off 15561. DI-252 posted (rev 298, row likely m8yvbw8rqgz.466648;
   MA notified at session_01QPk2jyUbWA7fW9YpUwqdxk - "jy", the "jx" id is not found).
   WAITING on MA: DI-251 (3)(4)(6) (no_nsd control uncaught).
   NOW (#24): RTL go hookup. bctl has NO go/park re-read input yet (pav = av_q, no park path). Plan:
   bctl inputs park want (want_q), rarb go (go flop), rq_set/way/rid/flags; at G (= L-5) grant nothing
   but bw while want && !go_last && !fhq; at G+1 (go_cc06h) grant the park re-read the L-3 access; store
   reads held on want; outputs bkw = bw || bh || store-grant-3-ago (new flop) and fhq (held-fill flops)
   to rarb, gating w = want && !go_q && !bkw && !fhq. Template: bctl mispredict re-read (mp/mph/tr/ra).
   Then NGD/CG/lint/benches/controls, rarb NGD report to MA, flip CCV_DCU_PARK_WANT/STORE_HOLD on, ONE gate.
A0000000000000. MA rev 575 RULED the store-read hold (hold a store read at grant while an older same-line
   lookup is between D0 and its park decision; model same hold; bin dcu_store_hold; control the bench
   catches; wpin stays an assertion). MA rev 576 (b) RULED in principle, priced: want hold + store reads on
   want + bkw (bkw = data from bctl booking flops, never an enable). PRICED (task #50), model eb01e878d on
   gate-scratch/DI-wip (not gated): knobs CCV_DCU_STORE_HOLD, CCV_DCU_PARK_WANT (1/2), default OFF until
   RTL lands; tests store-hold(+control, caught by MA 408 pin CHECK). Price: S1 0 change all cfgs; cm128
   sh 0, w1 -0.135%, w2 +0.019% (logs /root/ccv-logs/p250, script $S/p250.sh). DI-250 posted (rev 296,
   MA notified): under bars -> building RTL; asks fill bound (a) DI-37 + 2E + S or (b) aged held fill
   drops the want hold (fhq to rarb). NOW: RTL store-read hold in bctl (+ bench control), then want
   hold/bkw (#24), then rarb NGD with bkw; flip both knobs on with the RTL in one gate.
A00000000000. PUSHED 5b36db48c (SCOPED PASS; gate-scratch/DI-main): MA rev 571 built (rarb free removed,
   control dcu_rarb_gb; bord bha W-2 keep flop; bctl wck/wpin store half, assert bctl_wpin_store/
   bctl_wck_write, control dcu_bctl_wcki; model bin dcu_pin_store_write) + bctl NGD (victim pick split on
   nmg; nsd by late fl2 select; keep on every copy of tsl/xl/kpa: Yosys merges unkept copies -> NGD-7).
   bctl NGD flop-flop 26.0 (ratchet 26.81), CG 107/108.7. S1 74/74 identical, cm128 retired 15561, bin 0.
   DI-248 written (rev 294, MA notified): asks MA to rule the hazard (store read granted between an older
   same-line load's D0 and its park decision is unheld; propose hold at grant). WAITING on MA.
   DI-249 posted (rev 295, MA notified): MA rev 571 (4a) 'go wins, bctl yields' has no RTL form (bctl's
   G arbitration can't see the go; booked writes at L-3/L-2); corrects rev 294's 'go yields a cycle';
   asks (a) free bit back or (b) bctl hold on park want + no store read while want + bkw bit to rarb.
   #24 go hookup WAITS on DI-249. NOW: bctl EvictR (task #49): bctl has NO victim read yet (no ewt/wof/
   vr/vpa/vent ports to dcu_wb); the 'victim flop' of MA rev 569 belongs in that build.
   DI-256 (row .476303, rev 302, MA notified): dirty bit via dcu_bord row read lands F+4, a cycle
   after the way; model knob CCV_DCU_VDIRTY_LAG (3a27e0b30) priced S1 +5 (0.003%), cm128 equal.
   Proposed: (1) VDIRTY_LAG=1 default, (2) bctl leads bord rv/rs at F+2, (3) EvictR = head fill slot's
   first grant when dirty+wof, write on next grant >=2 later, (4) victim PA from btag RMW W+1 into
   dcu_wb, (5) khd victim flop + CHECK. MA to rule (1),(4); build (2),(3),(5) meanwhile.
   S1 recipe: tools/gen-oracle.sh (build/oracle), then $S/s1-248b.sh; cm128 oracle $S/cmst/o.
A000000000. MA rev 569 ruled DI-246: (1)(2) accepted; (3) wb live ends at send, add CHECK 'wb live OR
   mshr wb entry == wb_lines_' when dcu_mshr's wb entry exists; bctl victim flop with EvictR (todo).
   (4c) BUILT, commit a98f007db (suite green; old stimulus opt-in via bench --old), scoped gate
   job-gate-push-20261216-142044-6877; DI-247 written (rev 293, row m8yvbw8rqgz.452224), MA notified.
   Waiting on MA for (4a)/(4b). Detail of the build:
   bctl input pold_cc04h (park old_q, now (* keep *)), kb = !kw || (bkq && !pold) in wv and agc,
   assert bctl_old_store, control CCV_CTL_BCTL_PARK_OLD_STORES / dcu_bctl_pos / park_old_stores
   (+ccv_assert_off=1), bin store_old_wait, budget 'by MA (MA rev 569 (4c), on DI-246)'; NGD-7 on
   tsl_q fixed by kept copy tslm_q for mc (NGD 26.2). CG 103/106.6.
   DI-247 asks MA: (4a) 'tie free to 0' would block every rarb go (w = want && free && !go):
   propose DI-146's free bit without the MA 462 hold; (4b) wck frame (bwa valid only at W-1 in
   bord; bctl ba copies at W) and wpin's consumer in bctl. Delayed mispredict (tr && !go) after (4a).
A00000000. DI-246 (DI tab rev 292, row .450330, MA notified): khd PUSHED (6a85add0c, scoped gate green).
   Waits MA on: wb live bit to send vs ack; park asks (free bit DI-156/161, wck source DI-158,
   MA rev 467 (3) old_cc09h). Then build the park hookup (task #24) and bctl victim flop with EvictR.
   Bench lesson: new random stimulus takes its own Gen (wg), or seeded controls go uncaught.
   Inventory (subagent): no ccv_dcu top yet (phase 2d; pattern
   rtl/rcu/ccv_rcu.sv), dcu_mon uninstantiated, no dcu_err.sv; bctl park go/hold/free ports not built;
   store path built; ds_og (DI-151) and ds_miss tied 0. no_nsd directed case: covered (control now
   caught by the data hazard itself at seed 6).
A0000000. PUSHED 99b228d54 (SCOPED PASS): MA rev 566 (DI-243) payload hold + HAND-OFF (hof: the
   lead's snapshot goes to the oldest same-set waiter, not vtn; yield alone gave 15-17), PNH control,
   bins fill_held_waiter/handoff, run-rtl --sets 1/2/4, model same-set CHECK; NGD fix: same-set
   compare from the lead a cycle ahead, flopped (ssq in hwp's gate, enable +|fpw), assertion
   bctl_hold_set; NGD 25.9, CG findings unchanged (103/106.6). DI-244 written (DI tab rev 290),
   MA ACCEPTED in rev 567 (hand-off confirmed; DCU spec tab rev 282). gate-scratch/DI-wip and DI-main at 99b228d54.
A000000. PUSHED 9f1733aa8 (SCOPED PASS): DI-241/DI-242 (MA rev 565 order, DI-188 booked write;
   bench at gap 6; held re-read in the pick's exm; wfg hold; sv keep; hw0/pnv/fpw one 12-flop
   gate, CG budget 103/106.5, pnv waiver removed; NGD 25.9). DI-242 written (DI tab rev 288),
   MA notified. gate-scratch/DI-wip and DI-main at 9f1733aa8.
   NEXT (DI): a directed bctl_tb case for no_nsd's data hazard (loser queued fresh at D2+1 reads
   at the pick past the window's reads; DI-241 (6)); then the dcu block-budget line, dcu_mon/khd
   hookups, park go/hold (#24), dcu_err (blocked on DI-75).
A00000. PUSHED abeacac06 (SCOPED PASS twice): dcu_bctl DI-232 fixes (nsd short form from
   flopped set compares nsb_q/nfs_q; mh1 carried one-hot mh1o_q + bctl_mh1_onehot assert; NGD 26.1
   under the 26.81 cap; pnv_q CG-4 waiver as yd's); dcu_mon RTL back (860329fc5 reverted) with MA
   rev 564 rule (b) waivers t_q CG-3 and v_q CG-4, marked "block": true + "ruling" after merging
   IN's DI-238 (origin/ccr-3b6f25a5-rzr9cy). Answered IN-62 / told MA in DI-239 (DI tab rev 285, notices sent). Open: the scoped gate printed no
   'block budget: dcu' line; read DCU's count/2% use from SW's next sweep gate, add to the mon waivers' why. Worktrees wmon,
   wbctl removed. Next: dcu_mon hookup into the DCU top, DI-188 store path, dcu_bord.
A0000. DI-212 (.402336, rev 260, to MA, notified) answers MA rev 543. Bundle for the next
   scoped gate (after 66f3b3500's gate job-gate-push-20261212-204543 passes; ff main to nx):
   nx 30803329f dcu_pf_bq, 61dd725b7 defaults->RTL form, merge of MA 734c53ab5 (trig_delay),
   d47b4a8de knobs CCV_DCU_PF_TRIG_DELAY (default 0) + CCV_DCU_PF_OFFER_GAP + onUse split
   (exact at defaults, S1 72/72), handoffs. OFFER_GAP=3 S1 +0.010% (logs /root/ccv-logs/s1gap).
A000. dcu_pf_st option (A) BUILT on di-pfst ed573f76c (worktree scratchpad/pst, scratch
   gate-scratch/DI-pfst): table owns next; 11 sums from from (signed carry-save), 12 next'
   with forwards 13/14/15, 13 trigger (te, tpg, tn0, tend, tst) + nx write-back (one writer,
   only when next moves). Inputs dist_cc08h, deg_cc10h. NGD 23.3, cg ok, seeds 1-3 + controls
   nofwd/nolfwd. Lint: only the old pm/ds bypass findings (DI-208, waits IN). feedback.json
   draft signed by MA rev 542 for the old form; recheck once IN settles the form.
   MA rev 544: replace rule WITHDRAWN -> refuse: pf_seq's sfull_cc16h (flop: E+W+I+lead13 >= 2)
   refuses the trigger in pf_st's 12 (trig &&= !sfull; next not moved). No DROPPED, dl/dn gone.
   di-pfst 9020ad5c1 (scratch DI-pfst): both; pf_seq bench (all taken lines moved in order on no-clr
   runs) + control build dcu_pf_seq_noif (asserts pf_seq_no_overrun); pf_st bench drives sfull.
   NGD 22.5/23.3, cg ok. nx: pf_seq refreshed to this + TRIG_DELAY default 13 (MA: fold bq's 2).
   pf_st READY (di-pfst b7e212145): lint clean under IN's 7beb248fb (DI-214's four bypasses signed
   MA rev 545; sfull input named in pf_st's own frame, sfull_cc12h, no decl). Merge into a gate once
   7beb248fb is on release (old lint shows 4 false findings). Control build dcu_pf_st_rfwd.
   MA rev 546: refuse rule accepted. MA rev 547: backlog 2 refused; SEQ_TRIGS param (>=4) BUILT
   (pst c0f4c8968, nx 6829a1116; DI-218). Default 4 vs 8 and FIRST wait on MA's grid: set
   MA rev 549: SEQ_TRIGS 4 final; FIRST_MUL 2 BUILT in pf_st (pst dc2fd3998, fm1 control; DI-219).
   MA 2a245cef1 merged; dcu_block defaults SEQ_TRIGS 4, FIRST_MUL 2, OFFER_GAP 3 (MA rev 550);
   S1 +0.001% vs all off (DI-220). pf_st (pst) still waits on 7beb248fb reaching release.
   Bundle PUSHED (229f1071c, SCOPED PASS): pf_bq, pf_seq SEQ_TRIGS 4, model defaults TD13/SEQ4/FM2/OG3,
   TI's eebff6659 (DI-221 done). Next bundle: IN's branch (lint 7beb248fb, CCV-L31) merged, pf_st
   (FIRST_MUL), rtl/dcu converted to CCV-L31 (IN-43; 70 ratchet entries dropped). Write new RTL as
   `logic x; assign x = e;` (no wire/reg, no declaration values).
   That gate (528bf1957) RED: cg CG-1 pf_st enable names (fixed b7a11be7d) + PCA stats (PI's
   pca_stats.py, killed row's bank wait; DI-223 to PI, fix proposed). Re-gate when PI lands it; ping MI.
   Write "by":"MA" only where MA's row says to.
   DONE (gating as one bundle with SWEEP src bd1167210): btag pf-bit RF eeb11bbc6, dcu_mshr prefetch
   check/queue/promotion 092b45c79 (controls pfnores/pfkeep/pfnodemand; budgets pending MA in DI-232),
   g_mpick demand-first 92315b012 (hpf input, control pfirst; RTL picks the oldest non-passed pf head,
   the model only pf_mlc_'s front: tell MA in DI-232). After the gate: DI-232 row re:DI-231 (RF area
   512 bits/bank 1r1w + ~100 control flops), notify MA. NEXT: bctl pf hookup (kl/kpa/khd, rsv/ifl/prom
   from pfcfg, fwpf -> btag mpf, ilru skips PLRU, k outcomes + klt -> pfcfg counters).
   OLD NEXT: btag/mshr pf bits; bctl offer at G. DI-231 (.422875, rev 279) asks MA where the line pf bit
   lives: (c) proposed, a 64x8 RF a bank beside the tags. Meanwhile build mshr pf bit + per-bank
   in-flight count, bctl offer at G (ruled, MA rev 539: excl. demand-first MissW + other kinds).
   MA rev 557 RULED (c): 64x8 rf_1r1w a bank beside the tags. Conditions: read in lockstep with
   every tag read (fill RMW too: victim bit + row free); whole-row writes, bypass the last write
   and the pending clear; one pending clear (set,way) a bank, dropped by a fill to it, a D0 read
   of it sees pf=0; a 2nd clear while one pends holds that hit a cycle, never dropped. Fill wins,
   insert_lru skips PLRU touch, mshr pf clears on merge. Give RF area in the build row (re:DI-231).
   DI-230 (.422377, rev 278) re:MI-197 answered. RI session session_01QPk2jvvXPLs4m8ZQbSk1g6.
A00. MA rev 539 (on DI-204/205/206) RULED: expand 1 a cycle, offer at G, accuracy useful(incl late)/issued,
   several streams a page (MRU near-match), tolerance S1 0.2% cm128 0.5% EN0 exact + stream@300 0.5%.
   nx (ungated, scratch DI-main): PF_ENV default 0, CCV_DCU_PF_TRAIN_SLOTS, merge of MA 6bbb1b86d +
   CCV_DCU_PF_EXPAND env line (4bea3e016; skel + dcu tests pass). S1: EXPAND=1 +0.023%, RTL form
   (RATE1 FIFO0 LAT1 EXPAND1) +0.037%, worst transp4 +2.31% (/root/ccv-logs/pfexp, scratchpad/pfexp.sh).
   Model defaults -> RTL form once MA runs stream@300 (asked in DI-208).
   dcu_pf_st BUILT on branch gate-scratch/DI-pfst (bb8c7ad69, local branch di-pfst in nx): A/B/C
   pipeline, C per-entry update (AND-OR holds, one gate group per entry), trigger at cc11
   (tv/trep/te/tpg/tfrom/tnext/tst), 24.1 NGD, cg 8 single flops in allowance, bench pf_st_tb
   (seeds 1-2, control nofwd), run-rtl entries. BLOCKED for the gate: CCV-L23 draft
   rtl/dcu/dcu_pf_st.feedback.json needs MA's signature, and pm<-pg_q / ds<-last_q bypasses need
   IN's form (DI-208, rev 256). NEXT: dcu_pf_tin lead output (el = pv, its flops) for st's
   el_cc06h; the sequencer (owns next; table's tnext seeds it), bank queues, bctl offer at G.
A0. Prefetcher RTL (PF-62). No cycle-level spec: DI-204 (rev 252) proposes the form to MA
   (dcu_pf + dcu_pfcfg; pf bits in btag/mshr; train 1/cycle a cycle+ late; 2-stage table;
   sequencer 1 candidate/cycle; head offered to bctl at G) and asks (3) expansion pricing
   (Pf::issue is MA's), (4) bctl stage, (5) accuracy def, (6) one stream per page?, (7)
   tolerance. DI-205 (rev 253): intake is a slot per bank (priced S1 +0.033%).
   Model knobs CCV_DCU_PF_TRAIN_RATE/_LAT/_FIFO (default 0 = MA's model).
   BUILT (bundled for gate): dcu_pf_tin (intake, lead waiver tv_q), dcu_pfcfg (regs,
   counters, cfg channel; model FREEZE now holds counters). NEXT after MA rules: stream
   table + sequencer + bank queues (dcu_pf), btag/mshr pf bits, bctl hookup.
   Earlier: DI-203 (rev 251) closed MA rev 536 work, pushed e70523520.
A. dcu_bord common part COMMITTED 48f43ffda (bookings, RF read, frees, dirty
   bits; dr at lead+3, set flopped one-hot to keep rs within 12 NGD; cg 7/7
   taken, ngd clean, controls nodirty/three/busy). DI-188 (.353463, rev 232)
   ACCEPTED by MA rev 513: FIFO form. Conditions: (i) flip ORDER_FIFO and
   ORDER_STALE to 1 with the order-term RTL (keep 0 as knobs, hol bins);
   (ii) the next head's store terms ready the cycle after a pop (precompute
   head and head+1, or a bubble priced on S1+cm128 first), say how in the
   push row; (iii) the lead-bypass compare (16+2 vs last cycle's FIFO and
   bstm's two bookings) gets an assertion (a lead never passes an older
   same-set store entry or same-line entry) and a control (bord-lead-bypass);
   (iv) STORE_READ_BOUND term = head-only FIFO wait + the stale cycle, in the
   push row (MA raises TI's row); (v) DI-76 victim compare stays.
   LESSON: cgbudget.py exit 0 is not a pass: every F line must be taken.
   A budget file citing MA's rule was refused to me: restructure instead.
Plan (docs/dcu-impl.md section 5): the modules MA has specified, in order.
Blocked: dcu_err (DI-75: ccv_common_err N=64 waits on MA/AR and TI) and the
ccv_dcu assembly (2d).
0. Pushed 977829bd0 (dcu_wake; unit test park-ce-unmerged-drop with
   controls dcu-park-ce-unmerged-kept and ce-drop-keeps-pin). NEXT: merge
   sweep source 13c2c8b74 (merged copy: gate-scratch/DI-merged) once TI-779
   lands (cm128 CE kernel row drops the unmerged bin, cites dcu_test.cpp;
   the A1 default 986672bb7 makes the row fail without it). An hourly
   send_later check watches for it. Repro: scratchpad/cm7.sh (bg-run).
1. DONE except the RTL items below: MA rev 498 (on DI-178), in order: (1)(b) price CCV_DCU_GAP=6 in
   the model (S1, cm128, store-heaviest kernel), recompute RSP_STAGE_BOUND
   (gap+2, FILL_AGE+gap+1) and STORE_READ_BOUND; if within 0.2% S1/0.5%
   elsewhere MA takes 6 (params row to TI), else syndrome to D3 in bdat.
   (1)(e) model: fix entry frees a cycle after the write's grant. (1)(f)
   bctl flags the fix's read, bdat masks its CE event (ce2, evl), control.
   (2) dcu_wake at 2d with a control dropping one busy term. (3)(i) dcu_wb
   offers free buffers round robin over banks with an EvictR waiter (state
   the wait bound); (3)(v) dcu_rslot gains a dcu_bstm source (CE re-read
   passes bstm's correct stage, no merge/write).
1a. MA rev 498 (3)(v) BUILT: dcu_rslot 20:1 with a dcu_bstm source a bank
   (970f98b12, control bstmraw) and dcu_bstm's cr re-read (7ec8e734a, rue/rce,
   control crmerge); hookup in bctl/rarb/assembly later. Gated with dcu_wb
   and the model UE change in one scoped gate (HEAD carries 7c186691, so no
   sweep merge was needed; merge 13c2c8b74 + TI-779 when it lands).
   DI-186 (.349641, rev 230) to MA: bctl store path does not fit (CG 101/101.4,
   24.6 NGD); proposed sibling dcu_bord with a cycle-old eligible mask.
   MA rev 510 ruled DI-186: dcu_bord a bank; cycle-old mask only
   over-blocks (block last cycle's entries by default), assert order,
   control bord-stale-underblock (in dcu_bord's bench: the model cannot
   under-block, it queues a store 2+ cycles before a younger decision),
   price before the bound row; upgrade stays in bctl, no waivers. Model knob
   CCV_DCU_ORDER_STALE (09a09c796): S1 +0.0025% total, worst rope +0.19%,
   no CHECKs; coremark128 45k: retired 15607 off / 15712 on (noise), no
   CHECKs. Answered in DI-187 (.351549, rev 231) to MA, with DI-185 (c) and
   rslot/bstm status. Pushed f8b64aec4 (scoped pass).
   MA rev 512 accepted DI-187: flip CCV_DCU_ORDER_STALE default to 1 when
   dcu_bord's RTL lands; put the STORE_READ_BOUND term in that push's DI row.
   Pricing CCV_DCU_ORDER_FIFO (374a5c6b6; bctl's head-only FIFO with stores)
   for DI-188 to MA: how bctl's queue holds stores before dcu_bord RTL.
   Script scratchpad/fifo-price.sh, logs /root/ccv-logs/fifo.
   IN-26: 0.71/read_slang switch on IN's ccr-3b6f25a5-rzr9cy (0157adbd1);
   DCU NGD flow caps; dcu_rarb CCV-L30 fixed (96d70f211); remove the dcu_*
   entries of tools/declare-ratchet-baseline.json once that branch is
   merged (bctl/btag entries already stale vs our files), then answer IN-26.
   Next: dcu_bord design; dcu_prb (3d) built (A0b).
1b. dcu_wb COMMITTED fa084fb5d (unit clean: 23.4 NGD, cg in allowance,
   controls caught), ungated: bundle into the next scoped gate with the
   TI-779 + sweep merge. DI-185 (.346764, rev 229) to MA (full at G+6, UE
   holds the buffer, one offer outstanding; open: 2:1 select's home, F+2 vs
   F+3 pick, fill W after a victim UE) and IN (Yosys reads ~NBK'(1) unlike
   Verilator: write {{(N-1){1'b1}},1'b0}).
   MA rev 509 took DI-185: (a) select in mpick, (b) pick at F+3, (c) a victim
   UE withholds the fill's write too: model done (ue-evict-read, control
   wb-ue-writes-fill; CCV_DCU_UE_EVICT_INJECT). RTL side waits for bctl's
   hookup of dcu_wb (wue to bctl's fill write). Bookmark MA 509.
2. Phase 3c BUILT: dcu_bstd (spare row 12 when full, read flopped: rdata
   grant+2, bstd_free_read), dcu_bstm (dcu_fix's stages, gap 6, mue/mce
   pulses at G+5, bstm_gap). DI-179 asks MA to confirm (coh/drop arrival 0).
   Next: dcu_bctl's store path (booked writes, RF read grant at G+2, frees,
   dirty bits), then 3b dcu_wb, then 3d dcu_prb (scratchpad/spec/*.md).
3. Low, older: TI-590 IMPL_PINS re-measure; DI-38 (1)/(5); gaps vs spec
   (probes, CE injection on the DCU side, MA-25 vectors); price
   VICTIM_AT=2 and wb_ack_delay.
Merges: tools/sweep-merge.sh <theirs> <msg>. Push only via gate-push
(IN-18; the gate skill).

## Register bookmarks
Now: MI 256, MA 664, AR 603, OA 726, TI 922, OI 633, DA 157, RA 248, RI 170, WA 220, IS 250, CP 191,
WI 156, PI 89, SW 45, IN 125, Conventions 24, DI 344, SW 59. DI tab last row DI-299 (rev 348, m8yvbw8rqgz.542280; DI-298 .540659; DI-297 .536895; DI-296 .532237; DI-295 .529903; DI-294 .528301; DI-291 (rev 339) .524141; DI-290 .523293; DI-289 .521712; DI-288 .520546; DI-287 .519196; DI-286 .517665; DI-285 .515237; DI-284 .514026; DI-283 .512382; DI-282 .511907;
DI-281 .510797, DI-280 .509303).
Sweep 12-15 (read since): MI 221, MA 557, AR 513, OA 663, TI 784, OI 576, DA 144, RA 214, RI 143,
WA 167, IS 217, CP 169, WI 117, PI 53, SW 31 (SWEEP-8 src 86671343e merged on main; DI rides SWEEP-9),
IN 37 (node a6dde2ca-33a6), Conventions 24, DI 277. DI tab last row DI-229 (.421305): answers all 19 SW-route rows (MA 530-550, PI 48/50/51, RI 139 (4), TI 781); DI-228 (.420928) re:IN-38. 9036400fa SCOPED PASS, pushed.
IN-38: daily register task trig_012HeCB5PRdC5uQzvjzTtU7g disabled; DI wakes only for notices (SW's route,
a peer's) or Daniel; no Friday pings (a stray ping still gets one pong). Session home installed (window 200k).
DI-226 (.419607, rev 274) to PI: fv_eng.sv CCV-L31 is the only red in gate 839341ac4 (main; nx 50e39e5bf has
PI's DI-223 fix merged, PCA stats pass). On PI's fix: merge, re-gate, notice MI (MI-197), IN (IN-44), SW (DI-225).
DI-225 (.418985) re:SW-10. DI-224 (.418008): TI-788 yes (PF_ENV=0 pushed); RI's park-ce FYI moot (control is
in dcu_test since TI-779; kernel passed on 839341ac4).
DI tab last row DI-226 (.419607, rev 274); DI-223 (.416538, rev 271; DI-222 .415650; DI-221 .414462, DI-220 .413732; DI-219 .412639, MA tab rev 549 read; DI-218 .411661, DI-217 .410497, pf_st bypass decls for MA; IN tab rev 32 read, to MA: knobs, OFFER_GAP, (A) built). DI-211 .398550. MA 543 read. DI-210 .396655. DI-209 .393411. DI-208 .390049 (rev 256). DI-207 .388261. MA 539. DI-204 .383455 (rev 252). DI 253.
Then: TI's cfg read-back control follows the receiver; dcu_err (DI-75) and 2d assembly
blocked. gemv-128 lat-1000 run superseded: MA re-prices on MI's fix.
Pending context: DA 144 adopts PF-62 with EN=1 at reset once MA-71 closes; AR 510 conditions
(writes clear table not counters; sixth counter = stream-table replacements); IS 217 O-96.
No daily task, no ping rounds (IN-38).
