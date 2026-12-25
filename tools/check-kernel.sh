#!/usr/bin/env bash
# Stage 3 skeleton -- S1: a kernel through the machine.
#
# vadd runs on S1's functional stubs, over the real channel path, with the
# checker bank judging every slot, and must end with the register file and
# memory ccv-sim ends with. Every clean result has a partner that must fail:
#
#   clean                                      negative control
#   final state == ccv-sim, 0 check failures   corrupt-fetch: DEC sees the byte
#                                              corrupt-load:  a lane sees the
#                                                operand AND the final R9 differs
#                                              drop-store:    all 32 words differ
#   responses correlated by req_id             corrupt-req-id: MLC refuses the
#                                                mis-tagged fill; nothing retires
#   addresses from the carried disp + scale    corrupt-disp: MIU's AGU address
#                                                disagrees with ccv-sim's
#   one ITLB miss outstanding                  itlb-double: the bank's
#                                                outstanding checker fires
#   a redirect names FET's own checkpoint     corrupt-ckpt: FET refuses it
#   no free for a checkpoint a redirect       stale-free: FET refuses a free
#     restores; the pair lands in send order     for a dead checkpoint (A-58)
#   OOE schedules on DEC's sched_attr         attr-store-as-load: OOE never
#     (A-66), never on opcode                    commits the store
#   a cross-lane op is warp-collective,     attr-coll-as-rcu (ropediv): OOE
#     lat_class 5 (OA-4; AR's rev 259)         refuses each shfl at 0
#   branches resolved in RCU, guard negated    drop-negate: RCU's resolution
#                                                and FET's redirect both wrong
#   load write-back from MIU's echo            corrupt-echo: C_ADD's lanes see
#                                                a stale R8
#   a guarded compare writes a predicate      conflate-pred: the next guard
#     other than its guard (pguard, Q-21)        is wrong at the lanes, and
#                                                P0 and P1 both end wrong
#   every op on its side of the rule (Q-32)   movi-in-lane: the lanes refuse
#                                                movi48 and movi, and OOE's
#                                                V-35 names the late done
#   srd's value from OOE's identity (Q-38)    corrupt-ctaid (srd kernel): the
#                                                lanes' srd result is wrong
#   a CTA is one CTA slot, its warps from one cta-per-warp (lanectx): MIU sees
#     ccv-sim -cta run, and a slot is one     one CTA's warps in two slots;
#     CTA's (CP-30)                              cta-shared (rope): two CTAs
#                                                in one slot
#   an unallocated srd selector faults        srd-selector: DEC's range check
#                                                names it; nothing retires it
#   DEC's table decodes the word ccv-sim ran  enc-word: a word one bit off
#     to the row its record names (TI-855)       decodes to nothing
#   FET fetches past a mispredict; DEC      wp-decode-swap (lnorm1): the
#     decodes the wrong path by encoding,      encoding decode trades rs0 and
#     held to every record it can be;          rs1, which DEC names;
#     nothing on it retires (TI-860)           wrong-path-retire: one real
#                                                instruction goes as wrong and
#                                                retires; retire names it
#   SYU completes each CTA's barrier as     syu-bar-uncounted (lnorm1): SYU's
#     often as ccv-sim (barriers_end,          completions go uncounted, so
#     CP-108/109, TI-862)                      both CTAs' barrier 0 falls short
#   the lane mask is on the wire with valid,  late-lead: every lane takes a
#     a cycle ahead of the operands (Q-40)       stale mask
#   a uop's warp and epoch lead it (AR 380)  uop-late-lead (lanectx): a uop
#                                                runs as the other warp
#   a masked-off lane does not compute, and   ignore-mask (pguard): its poison
#     RCU merges predicates by the mask (A-43)   lands in P1
#   final predicates are read through OOE's   swap-prat0 (pguard): P0 and P1
#     committed predicate map (OI-3)             both end wrong
#   a guarded write merges inactive lanes     wrong-merge (merge): the lanes
#     from its old destination (A-33, A-44)      refuse the wrong source
#   a launched warp reads the zero registers  dirty-zero (merge): every path
#     (A-64)                                     that reads one fails
#   a masked load's inactive lanes keep their skip-copy (mload): the lanes see
#     old value, by a copy-only op (A-38)        the fresh register's garbage
#                                              copy-from-new (mload): the lanes
#                                                refuse the copy's source
#   the copy lands within CCV_LAT_LANE of     late-copy (mload): RCU's
#     RCU taking it (A-38)                       contract check fires
#   a warp access split across two lines      one-line (unal): MIU's loaded
#     (unal) or spread over 32 (gather)          values and the stored words
#                                                past the boundary are wrong
#   a store covering its line is written      skip-read-partial (unal): a
#     without a read (full_line, AR-19); a       partial store written blind
#     partial one merges into the line read      loses its lines' other four
#                                                words
#   DCU is write-back, write-allocate with    write-through (predswap): the
#     ownership (DCU spec rev 8): a store        old policy, each store to MLC,
#     to an owned line merges there              misses store_hit
#     (store_hit), and a dirty line leaves    drop-writeback (slotform): the
#     whole when its set is taken                evicted lines' 32 words reload
#     (dcu_evict)                                stale and memory differs
#   ...on MLC's grant (ownership)             deny-ownership (predswap, vadd):
#                                                DCU's check refuses the line
#   O-69's interleaved spill space (IS-19):   local-no-ctx (localsp): warp
#     no base register; MIU forms each           1 spills into context 0's
#     lane's address from local_base (its        frame; local-base-slot: the
#     CTA message, launch-block byte 24) and     window read from slot 0's
#     warp's context (local_form)                word misses the space
#   O-83's private run (option W): the        priv-no-ctx (privwin): warp 1
#     decision on the lowest issuing lane's      in context 0's region;
#     rbase, each lane's cell (priv_form)        priv-lane0: decided on lane 0
#   retire frees the mapping a write          free-new (loop): live values
#     replaced; the free list wraps (loop)       reallocated, the lanes see it
#   the issue mask is FET's group mask,       corrupt-group-mask: the lanes
#     carried with the uop (A-69)                refuse a mask missing lane 31
#   FET picks each group itself, min-PC and   fair-off, fair-late (div): FET
#     O-60's fairness at CCV_FAIR_N, and         refuses ccv-sim's seq 82;
#     splits and reconverges groups              split-swap (div): the first
#     (IS-17 (b))                                split goes the wrong way
#   a load waits for an older store of its    no-st-wait (spinwait): lane 0
#     warp to commit (MIU's disambiguation)      reads the flag still clear
#   RAU's launch mask is per warp, [0,        whole-cta-mask (divtail2): warp
#     min(32, T - 32 x warp_in_cta))             1 picks lanes 20-31
#   a store into .const or the launch window  no-ro (roconst): its 32 stores
#     faults F-RO, and nothing lands; CRU        land, and the warp never
#     holds the fault to ccv-sim's (TI-26)       faults
#   a .global address outside [0, 2^48)       addr-wrap (addrhigh, addrneg):
#     faults F-ADDR, never wrapped (O-75)        the sum taken modulo 2^48,
#                                                so the stores land and
#                                                neither warp faults
#   a launch-slot memop's window is the       no-window-fill, window-from-base
#     word at launch block + 32 + 8k, from       (slotform): every lane's
#     MIU's table, filled on first use (TI-31)   address is in window 0
#   a memop's base is per lane (TI-32)        scalar-base (slotform): lanes
#                                                1-31 store into lane 0's window
#   srd #2, %lanectx, is the warp's context   lanectx-literal (lanectx): no
#     << 5 OOE substitutes, lane ORed (O-64)     substitution; the lanes refuse;
#     -- not its index in its CTA                lanectx-as-ctatid (lanectx2):
#                                                CTA 1's warp reads 0-31
#   ld.pred and st.pred (O-19, O-62, O-63;    drop-pred-copy, ldpred-whole-word
#     TI-36) move only the issue mask's bits:    (predmerge): the reload loses
#     the load's copy keeps the rest, the        lanes 16-31; stpred-whole-word
#     store merges its word after commit         (predlane): lanes 0-15's land
#   their address is lane 0's rbase, lane 0   xfer-low-lane (predlane): lanes
#     active or not                              16-31 use their own window
#   st.pred's predicate is data, not a guard  pdata-guard (predlane): its clear
#                                                bits keep memory's ones
#   a demotion between a cracked              resume-mid (predswap, at:74):
#     instruction's uops resumes at its          the warp resumes past it
#     first uop (AR's response TI-36)
#   OOE stamps each memop with its warp's     zero-cta-slot (vadd4): warps 1-3
#     CTA slot, from RAU's alloc (TI-34)         name slot 0, and MIU refuses
#   a fatal fault kills the context: every   no-kill, withheld-ack, stale-ack
#     owner drops the warps and acks at the      (rokill): never killed, or the
#     kill's epoch (V-24)                        kill never completes
#   RAU takes CRU's grid beats the cycle     rau-hold-grid (vadd): a beat
#     they land, zeroes SPM at reset and at      taken late counts cor_late;
#     each CTA's free, and dones come in         spm-zero-order (vadd4): RAU
#     send order (task 118, WA-27)               refuses an overtaking done
#   the kill's watchdog at kill_limit        withheld-ack (rokill), limit 300
#     (AR 469 (18))                              and the param: it fires
#   FET's model's groups are its own (F15     fet-merge-word (div, FET model):
#     (19)-(20), TI-881): a cursor per lane,     a lane's record a word off, and
#     each lane held to its own records; a       the host refuses the uop;
#     grouping-dependent result that differs     fet-group-blind (spinwait, FET
#     stops the run (fet_group_dependent),       model): the stop unseen, the
#     neither a pass nor a failure; a            cross-lane read fails;
#     barrier-ordered cross-lane read's          xlane-ordered-corrupt (lnorm1,
#     difference fails (FA rev 196)              FET model): a FAIL, no STOP
#   OOE ends a warp at the exit FET marks     early-mark (div): the warp ends
#     final (TI-27)                              with lanes live, and the rest
#                                                of its uops find no slot
#   spinwait needs the rule                   ccv-sim at -fairness=0 runs to
#                                                its step limit
#   a uop of a stale fetch epoch is dropped   stale-epoch (loop): OOE drops
#     before rename (A-70)                       it, and it never retires
#   a clean line's UE is recovered, bounded   ue-no-track (hit): the hard
#     by DCU's track table; a dirty line's,      error never ends the core;
#     a hard one or a full table's ends the      ue-dirty-recover, mce-ignore,
#     core: CRU's MACHINE_CHECK, RAU's kill,     mce-no-record, mce-no-kill
#     F-MACHINE in every record (AR 370)         (predswap)
#   an L1 hit with a CE is answered twice:     ce-close-first (MIU): the
#     MIU withholds the first, DCU re-reads      first taken, uncorrected;
#     through its corrector and MIU takes        ce-second-drop (DCU): the
#     that (DI-134, MA revs 441-445, TI-729)     id never answered
#   the DCU model's check bits are the line  dcu-ecc-recode (transp4, DCU
#     as written, so MIU's syndrome sees a      model): no hit corrected,
#     stored bit flipped (DI-16)                 stale reads
#   an L1 hit completes at the contract with  early-hit, late-hit-data,
#     its data, and its dependants read it       no-rcu-bypass (hit, with
#     (A-46, OI-5)                               l1_spec): V-44 or stale reads
#   a dependant woken at CCV_LAT_LANE_BYP     no-lane-bypass (byp, with
#     reads the value its lane forwards          bypass): four stale operands;
#     (A-59, TI-8)                               an OOE bypassing at 3: RCU
#                                                refuses it
#   a load MA-4 takes off the L1-hit        no-nohit (gather): its
#     contract gets the early no-hit           l1_nohit bin goes unreached
#     (AR 356, OA 410)
#   a notice's partner follows on its slot  late-refill, notice-wrong-id,
#     exactly its lead later, same keys        late-cmpl, hint-wrong-tag
#     (OA-23, TI-23)                           (vadd): the bank's notice check
#   a hint's safe requires its no_hit       safe-on-refill (vadd): the bank's
#     (MA rev 268, TI-629)                     payload_rule
#   no lookup two cycles after DCU's        miu-ignores-level (vadd6 under
#     slot_guar stood at MIU (AR 497,          CCV_DCU_FORCE_SLOT_GUAR=1): the
#     MI-141, TI-718)                          bank's level_hold
#   a completion echoes its memop's RS      rs-echo (vadd): OOE refuses
#     entry (OA-23)                            every completion
#   a done echoes its issue's ROB row       done-row (vadd): OOE refuses
#     (OI-85)                                  every done
#   the RCU-only class completes on        rcu-done-pool (callret): OOE
#     CCV_DONE_SLOT_RCU (OI-93)                refuses each off its slot
#   a slot carries only its slot_fields;    slot-field-aux (callret): the
#     the rest are zero (AR rev 260)           sender refuses aux off its slot
#   a branch's or call's lead says what     lead-corrupt (callret): OOE
#     its done says (AR rev 260)               refuses each branch done
#   a call's link is the imm OOE puts in    call-link-literal (callret,
#     (imm_kind 6; RA-18, RA-30)               stub RCU): RCU's first CHECK
#                                              is the link against ccv-sim
#   the collectives compute O-85's         shfl-wrap, coll-issue-only,
#     semantics (RA-20, DA tab rev 100)        unballot-lowest (coll, stub
#                                              RCU): CP-76's three readings
#   every R-pipe class writes its GPR at    r-write-coll-late (coll, stub
#     A+2, so they share R's one write         RCU): collectives write at
#     port (RA-16 (a), AR's rev 265)           A+4; RCU refuses each
#   an SFU result is taken only for an SFU  sfu-valid-stray (vadd, both
#     op in flight (RA-16 (b), RA rev 115)     pairs): RCU refuses lane 3's
#   serial 5 is C_RECONV's no-op, complete  nop-real-op (vadd, model OOE):
#     at rename (RA-16 (f), OA rev 393)        the add never runs; MIU
#                                                refuses its stored sum
#   register pmov is predicate logic on R,  pmov-negate (predlane's copy as
#     pd = ps0 under its negate (OA 396)       pmov, both RCUs): RCU refuses
#     and ps1 repeats ps0 (RA 119)              its own P1 at seq 7; pmov-ps1:
#                                                RCU refuses ps1 != ps0
#   an atomic is a decode pair, and runs    atom-one-slot: OOE refuses each
#     in passes, one lane an address in        one-slot atomic (OI-80);
#     ascending order, until MIU says no       atom-one-pass: a lane reads the
#     more (O-72; AR-21, V-72; IS-21)          word before a lower lane wrote;
#                                              atom-no-more: lanes left unrun;
#                                              atom-lane-old: A2 writes T back;
#                                              atom-descending (atomf): f32
#                                                rounding shows the order
#   a CAS is a pair too, its pd on the       cas-pd-first (cas): RCU refuses
#     second slot beside rd; A2 compares,        A2 without pd (stub), and pd's
#     swaps and writes pd, merged from its       reader stores stale (model);
#     old name when guarded (OI-127)           cas-pd-inverted: pd's reader
#                                                stores the wrong lanes;
#                                              cas-swap-always: a failing
#                                                lane's write is refused
#   a memop's fault lead is status == 1     lead-fault-replay (swap): OOE
#     (OI-125, AR rev 314)                     refuses each replay's lead;
#                                              lead-fault-drop (roconst):
#                                              and a fault with none
#   a lookup's set index leads it, a copy     dcu-set-lead (hit): DCU
#     of its PA bits (AR 362, AR 364)          refuses each
#   a response's req_id leads it, a copy      dcu-lead-req-id (hit): MIU
#     (MA-52 (A), DI-89, AR rev 455)           refuses each
#   a lookup's pa_fold is its PA's way-      miu-fold-flip (hit): DCU
#     predictor fold (MA-30, AR 405)           refuses each, both MIUs
#   MIU sends a lookup only with its bank's   bank-credit-ignore (gather,
#     entry credit, a store with a store-        STDATA 1): DCU refuses each
#     data credit too; DCU returns each on       bank past its credits;
#     ccv_dcu_miu_cred (MA-25)                   dcu-extra-credit (vadd): MIU
#                                                refuses a return it never spent
#   a way mispredict is answered late, on    wp-late-at-due (waypred, both
#     the bank loser's path, as a miss          models): the predicted way's
#     (MA-26, AR 390; MI-9 (3))                 line, refused by MIU's oracle
#   a machine-checked run is not held to    mce-no-exempt (predlane, MIU
#     quiesced_at_end, every other run is      model): it fires; miu-keep-
#     (MI-8; AR 387, AR 389)                   credit (vadd): it fires
#   under the MIU model's cold TLB (MI-7)    walk-no-dcu (vadd): no walk
#     a walk reads DCU once a level, FET's      read, and a UE no longer
#     first fetch walks, a UE on a walk line    reaches one; itlb-no-walk
#     recovers, and F-ADDR comes before any     (vadd): FET is answered at
#     walk                                      once; walk-before-faddr
#                                               (addrhigh, addrneg): MIU
#                                               refuses the walk
#   a warp demoted while held at its wait    fet-ignore-held (transp4,
#     steps back to the wait and asks again     CCV_RAU_CONCURRENT=1): it
#     (MI-4 (B); TI-40)                         reads unmade stores
#   a wait parking every live lane carries   park-idle-unmarked (wait,
#     the parked idle mark, and OOE starts      demote_barrier=5): no
#     the demotion timer at its retire          demotion; park-idle-hold
#     (FA-30, OA 711; TI-884)                   (wait): OOE refuses it
#   a parked warp is restored, resumes at     pca-row-order (swap): it ends
#     its boundary and ends as ccv-sim         wrong; early-restore-done
#     does (TI-24)                             (swap): RCU refuses the read
#   a demotion's bulk discard ends its       drop-replay (swap): it never
#     loads with one replay completion each,   drains; replay-twice (swap):
#     orphans their DCU requests, and MIU      OOE refuses the second;
#     reports the warp ready once they are     no-ready (swap): it stays
#     home, which RAU restores on (TI-21)      parked; early-ready (stall):
#                                              the replay misses again
#   CCV_RAU_READY=0: with a slot idle, a     guard-at-restore (provswap):
#     parked warp is restored provisionally,   it keeps the slot;
#     and demotes again for a ready warp       demote-unwanted (stall): it
#     (RAU spec rev 25)                        demotes with nobody waiting
#   a demotion moves one row per register,   restore-share (swap): RCU
#     restored each into its own (TI-25)       refuses the shared row
#   a demote that lands after the exit       ignore-refused (brs): RAU
#     retired is refused, and the exit         migrates it, and refuses
#     frees the slot (TI-25)                   the drained report
#   a demotion reserves its PCA place at     demote-no-place (vadd6, 2
#     demote, else waits (RA-164)              places): drained finds PCA full
#   a demoted warp parks in PCA with its     corrupt-map, mig-row-order,
#     state at its retirement boundary         resume-pc (stall, demoting):
#     (TI-24), at the place RAU names, each    resume-pc, rewind-pc (stall):
#     lane's PC from OOE's rewind beats        the parked check refuses each;
#                                              pca-place (mwmiss): PCA refuses
#   OOE renames and waits on the sources     drop-src-valid (vaddslow): DEC
#     DEC marks real (TI-1)                      hides a second source, and
#                                                seq 14 reads R9 stale
#   predicate logic reads renamed sources     arch-pred-srcs (plog): RCU
#     from imm, with negates (TI-1)              reads DEC's qualifiers, and
#                                                P3 comes out wrong
#   co-issued footprints are disjoint on the  no-resource-cap: two ops claim
#     nine resource slots (V-60, TI-9)           one group; RCU refuses each
#                                                shared slot
#   a register fits its row at its position   bad-pos: RCU and the lanes
#     (OI-29, TI-9)                              refuse a 32-bit one at 1
#   a memop's pipes are its width's span      narrow-pipes: MIU refuses one
#     (OI-33, TI-9)                              pipe for a 32-bit memop
#   only a fence carries an ordering          ordering-on-load: DEC's output
#     (IS-11)                                    and MIU refuse each of vadd's 7
#                                                loads; memop-ordering: MIU alone
#   a guarded bar.arrive is refused under     guarded-arrive: DEC refuses each
#     CCV_BAR_RELEASE (OA 617)                   arrive transp4 decodes
#   the suite issues out of order: enough     --in-order: the same traces held
#     instructions ahead of older ones, deep     in program order fail the
#     enough (tools/check-ooo.py)                floor
#   a warp stalled on a long miss holds no    dcu-one-miss (stall): the other
#     other up: they finish 300 cycles before    warps finish after it
#     it (stall)
#   every kernel reaches the bins it exists   (COVER counts, below; a stub
#     for (docs/coverage.md)                     change that stops reaching a
#                                                path fails here)
#   0 bank violations                          (S0's controls, tools/check-skel.sh)
#   EV_CH_XFER == every launch                 (exact multiset: one flipped bit
#                                                or identity fails it)
#
# Needs build/skel/ccv-skel from tools/check-skel.sh, which verify.sh runs
# first.
set -uo pipefail
cd "$(dirname "$0")/.."
B=build
SKEL="$B/skel/ccv-skel"
# The RAU stub's defaults moved with DA rev 139 (AR 457, AR 467): occmo3
# demotion, migrations overlapping up to CCV_TIER1_WARPS. The lines below
# were written against the old ones, so they run pinned to them: no
# demotion unless a line asks, MLC demotion on every trigger, one demotion
# at a time, and a line's CCV_RAU_CONCURRENT=1 uncapped. The DA rev 139
# block unsets the pins and runs the defaults themselves.
export CCV_RAU_DEMOTE=off CCV_RAU_RULE=evict CCV_RAU_CONCURRENT=0 CCV_RAU_MIG_MAX=64
K=build/oracle/vadd/oracle.jsonl
fail=0
say() { printf '  %-46s %s\n' "$1" "$2"; }
bad() { say "$1" "FAIL -- $2"; fail=1; }
# Whole-key match: `violations=` must not match `class_violations=`.
field() { tr ' ' '\n' <"$1" | sed -n "s/^$2=//p" | head -1; }
# A run's cycles, and those from FET's first instruction to DEC (AR-19): the
# launch and the cold ITLB and ifill misses before it are the same in every
# kernel, so comparisons between kernels and stubs run from_fetch.
cycles() { echo "$(field "$1" cycles) cycles, $(field "$1" from_fetch) from first fetch"; }

if [ ! -x "$SKEL" ]; then
  say "S1 kernel" "SKIP -- no $SKEL (tools/check-skel.sh builds it)"
  exit 0
fi

# -- the oracle records, from the pinned compiler snapshot -------------------
# Generated each run by the snapshot's built ccv-sim (tools/compiler.lock), not
# checked in. No oracle, no kernel runs: that is a failure, not a skip.
tools/gen-oracle.sh || { echo "  S1 kernels: no oracle records" >&2; exit 1; }

# A release kernel runs from the entry its pinned launch.txt names, and a pin
# may move it (d9ddd2c: coremark-derived 0x3330 -> 0x332c, OI-91). Every
# test/bench config must say what the snapshot says, and gen-oracle must
# refuse one that does not, before ccv-sim starts it mid-code.
Cs=$(tools/fetch-compiler.sh)
stale=""
for c in test/bench/*/kernel.cfg; do
  le=$(sed -n 's/^entry //p' "$Cs/$(dirname "$(sed -n 's/^SOURCE=//p' "$c")")/launch.txt" 2>/dev/null)
  ce=$(sed -n 's/^ENTRY=//p' "$c")
  [ -z "$le" ] || [ $(( ${ce:-0} )) -eq $(( le )) ] || stale="$stale $(basename "$(dirname "$c")")($ce, pin $le)"
done
se=$B/stale-entry; rm -rf "$se"; mkdir -p "$se"; cp -r test/bench/coremark1 "$se/coremark1"
sed -i 's/^ENTRY=.*/ENTRY=0x3330/' "$se/coremark1/kernel.cfg"
if [ -n "$stale" ]; then
  bad "bench ENTRY == the pinned launch.txt's" "stale:$stale"
elif seo=$(CCV_ORACLE_DIR="$se/o" tools/gen-oracle.sh "$se/coremark1" 2>&1); [ $? = 1 ] &&
     grep -q "but the pinned launch.txt says" <<<"$seo" && [ ! -e "$se/o/coremark1" ]; then
  say "bench ENTRY == the pinned launch.txt's" "PASS ($(ls -d test/bench/*/ | wc -l) configs; a stale one refused)"
else
  bad "bench ENTRY == the pinned launch.txt's" "gen-oracle ran coremark1 at a stale ENTRY"
fi

# A warm boundary (WARM_PC, FET F17 (8); FA re:AR-608, AR 608 (4)) moves
# with every pin as ENTRY does: gen-oracle refuses one the run never
# reaches. The control is coremark1 with a boundary at an odd address, where no
# instruction starts (ilen is a whole number of halfwords).
sw=$B/stale-warm; rm -rf "$sw"; mkdir -p "$sw"; cp -r test/bench/coremark1 "$sw/coremark1"
echo 'WARM_PC=0x455f' >> "$sw/coremark1/kernel.cfg"
if swo=$(CCV_ORACLE_DIR="$sw/o" tools/gen-oracle.sh "$sw/coremark1" 2>&1); [ $? = 1 ] &&
   grep -q "no record at that pc" <<<"$swo" && [ ! -e "$sw/o/coremark1" ]; then
  say "bench WARM_PC is reached by its oracle" "PASS ($(grep -l '^WARM_PC=' test/bench/*/kernel.cfg | wc -l) configs; a stale one refused)"
else
  bad "bench WARM_PC is reached by its oracle" "gen-oracle took coremark1 with an unreached WARM_PC"
fi

# -- the clean run -----------------------------------------------------------
log=$B/kernel_vadd.log
"$SKEL" --kernel "$K" --trace "$B/kernel_vadd.ccvtrace" >"$log" 2>&1
want="finished=1 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 violations=0"
ok=1
for kv in $want; do
  [ "$(field "$log" "${kv%%=*}")" = "${kv#*=}" ] || { ok=0; miss="$kv (got $(field "$log" "${kv%%=*}"))"; }
done
cyc=$(field "$log" cycles)
ff=$(field "$log" from_fetch)
# from_fetch counts from a cycle inside the run: set, and short of the total.
[ "${ff:-0}" -gt 0 ] && [ "$ff" -lt "$cyc" ] || { ok=0; miss="from_fetch=$ff of $cyc cycles"; }
if [ $ok = 1 ]; then
  say "vadd: final state == ccv-sim, 0 violations" "PASS ($(cycles "$log"), $(field "$log" channels_used) channels)"
else
  bad "vadd: final state == ccv-sim, 0 violations" "$miss"
fi
if [ "$(field "$log" match)" = "yes" ]; then
  say "vadd: bank EV_CH_XFER == every launch" "PASS ($(field "$log" events) transfers)"
else
  bad "vadd: bank EV_CH_XFER == every launch" "$(grep '^XFER' "$log")"
fi

# RCU's ports from a kernel run (RA-34): named as rtl/top/ports names them,
# each slot balanced, and the dump only watches: the run is cycle-identical.
"$SKEL" --kernel "$K" --port-dump "rcu=$B/kernel_vadd_rcu.vcd" >"$B/kernel_vadd_pd.log" 2>&1
if [ "$(field "$B/kernel_vadd_pd.log" cycles)" = "$cyc" ] &&
   pdo=$(python3 tools/check-port-dump.py "$B/kernel_vadd_rcu.vcd" 2>&1); then
  say "vadd: RCU port dump, ports and balance" "PASS (cycle-identical run)"
else
  bad "vadd: RCU port dump" "$(field "$B/kernel_vadd_pd.log" cycles) cycles, not $cyc; $(head -3 <<<"${pdo:-}" | tr '\n' ' ')"
fi
rm -f "$B/kernel_vadd_rcu.vcd"

# Deterministic: a second run is cycle-identical and trace-identical.
"$SKEL" --kernel "$K" --trace "$B/kernel_vadd2.ccvtrace" >"$B/kernel_vadd2.log" 2>&1
if cmp -s "$B/kernel_vadd.ccvtrace" "$B/kernel_vadd2.ccvtrace" &&
   [ "$(field "$B/kernel_vadd2.log" cycles)" = "$cyc" ]; then
  say "vadd: deterministic (trace byte-identical)" "PASS"
else
  bad "vadd: deterministic" "second run differs"
fi

# -- Perfetto: both views convert, and every retire is on its instruction --
if python3 tools/trace2perfetto.py "$B/kernel_vadd.ccvtrace" --by=instr \
     -o "$B/kernel_vadd.json" >/dev/null 2>&1 &&
   got=$(python3 - "$B/kernel_vadd.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))["traceEvents"]
names = {e["pid"]: e["args"]["name"] for e in d
         if e.get("ph") == "M" and e.get("name") == "process_name"}
ret = [e for e in d if e.get("name") == "EV_RETIRE"]
# One retire per instruction process, none elsewhere.
print(len(ret), len({e["pid"] for e in ret}),
      sum(1 for e in ret if e["pid"] >= 1000))
PY
   ) && [ "$got" = "17 17 17" ] &&
   python3 tools/trace2perfetto.py "$B/kernel_vadd.ccvtrace" \
     -o "$B/kernel_vadd_units.json" >/dev/null 2>&1; then
  say "vadd trace -> Perfetto, 17 retires on 17 instrs" "PASS"
else
  bad "vadd trace -> Perfetto" "${got:-conversion failed}"
fi

# -- negative controls: each must fail, where it should ---------------------
run() { "$SKEL" --kernel "$K" --break "$1" >"$B/kernel_$1.log" 2>&1; }
run corrupt-fetch
if [ "$(field "$B/kernel_corrupt-fetch.log" check_failures)" != 0 ] &&
   grep -q "^CHECK dec: seq 5 " "$B/kernel_corrupt-fetch.log"; then
  say "--break corrupt-fetch: DEC rejects the bytes" "PASS"
else
  bad "--break corrupt-fetch" "not caught at DEC"
fi
run corrupt-load
if grep -q "^CHECK lane 5: seq 14 operand 1 (R9)" "$B/kernel_corrupt-load.log" &&
   [ "$(field "$B/kernel_corrupt-load.log" gpr_mismatch)" = 1 ]; then
  say "--break corrupt-load: lane check + final R9" "PASS"
else
  bad "--break corrupt-load" "not caught by the lane and the final compare"
fi
run drop-store
if [ "$(field "$B/kernel_drop-store.log" mem_mismatch)" = 32 ]; then
  say "--break drop-store: all 32 words differ" "PASS"
else
  bad "--break drop-store" "mem_mismatch=$(field "$B/kernel_drop-store.log" mem_mismatch), want 32"
fi

# Responses are matched by req_id, per hop, not by arrival order: a response
# that names the wrong id is refused rather than taken as the oldest.
"$SKEL" --kernel "$K" --break corrupt-req-id --cycles 3000 >"$B/kernel_corrupt-req-id.log" 2>&1
if grep -q "^CHECK mlc: a response for req_id 1, which is not outstanding" \
     "$B/kernel_corrupt-req-id.log" &&
   [ "$(field "$B/kernel_corrupt-req-id.log" finished)" = 0 ]; then
  say "--break corrupt-req-id: MLC refuses, no retire" "PASS"
else
  bad "--break corrupt-req-id" "a mis-tagged response was accepted"
fi

# The AGU computes addresses from what it is SENT: a displacement off by 4
# on the memop must surface as MIU's address check against ccv-sim.
run corrupt-disp
if grep -q "^CHECK miu: seq 6 lane 0 address 20008, oracle 20004" "$B/kernel_corrupt-disp.log"; then
  say "--break corrupt-disp: MIU's AGU address rejected" "PASS"
else
  bad "--break corrupt-disp" "the displacement did not reach the address check"
fi

# FET is single-miss-outstanding, asserted rather than tagged. Two misses
# outstanding must trip the bank's outstanding checker -- and nothing else
# in the bank.
"$SKEL" --kernel "$K" --break itlb-double --cycles 3000 >"$B/kernel_itlb-double.log" 2>&1
props=$(grep -o "CCV [a-z_]* failed" "$B/kernel_itlb-double.log" | awk '{print $2}' | sort -u | tr '\n' '+' | sed 's/+$//')
if [ "$props" = "within_limit" ] &&
   grep -q "u_fet_miu_itlb_req_outstanding" "$B/kernel_itlb-double.log"; then
  say "--break itlb-double: outstanding limit fires" "PASS"
else
  bad "--break itlb-double" "bank fired {$props}, want {within_limit} on the ITLB pair"
fi

# Branches resolve in RCU from the guard, negate included. Without the
# negate, vadd's @!P0 branch is taken by every lane: RCU's resolution must
# disagree with ccv-sim, and the redirect it causes must reach FET, which
# must reject it too -- the one run that exercises ooe_fet_redirect.
run drop-negate
if grep -q "^CHECK rcu: seq 8 branch taken by ffffffff, oracle 00000000" "$B/kernel_drop-negate.log" &&
   grep -q "^CHECK fet: seq 8 redirect to" "$B/kernel_drop-negate.log" &&
   ! grep -q "redirect names checkpoint" "$B/kernel_drop-negate.log"; then
  say "--break drop-negate: RCU and FET reject the branch" "PASS"
else
  bad "--break drop-negate" "a backwards guard went unnoticed"
fi
# The checkpoint a redirect names is FET's own, back through DEC and OOE
# (A-42): drop-negate's redirect names the right one (checked just above),
# and one naming another must be refused.
run corrupt-ckpt
if grep -q "^CHECK fet: seq 8 redirect names checkpoint" "$B/kernel_corrupt-ckpt.log"; then
  say "--break corrupt-ckpt: FET refuses the checkpoint" "PASS"
else
  bad "--break corrupt-ckpt" "a redirect naming the wrong checkpoint went unnoticed"
fi
# A checkpoint is freed exactly once (A-56, A-58): stale-free has OOE also
# free the checkpoint its redirect restores. The two channels are a
# latency-matched pair and FET applies the redirect first, so the free lands
# on a checkpoint that is already dead, and FET must say so (V-46).
run stale-free
if grep -q "^CHECK fet: a free for tier-1 slot 0 checkpoint [0-9]*, which is not live" \
     "$B/kernel_stale-free.log"; then
  say "--break stale-free: FET refuses a dead free" "PASS"
else
  bad "--break stale-free" "a free for a restored checkpoint went unnoticed"
fi
# F7's fields (FA-31 (1)-(2)): a launch and a restore name the code's first
# and last page, and every ITLB refill carries execute [32]. FET checks both
# against what ccv-sim ran. refill-no-exec has MIU's stub clear execute;
# mig-bad-bounds has RAU's stub restore swap's warp with its last page one on.
CCV_MIU_IMPL=stub run refill-no-exec   # the break is in MIU's stub (kernel.cpp)
if grep -q "^CHECK fet: ITLB refill of page [0-9a-f]* without execute" "$B/kernel_refill-no-exec.log"; then
  say "--break refill-no-exec: FET asserts execute" "PASS"
else
  bad "--break refill-no-exec" "a refill without execute went unnoticed"
fi
CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/swap/oracle.jsonl --break mig-bad-bounds >"$B/kernel_mig-bad-bounds.log" 2>&1
if grep -q "^CHECK fet: warp [0-9]*'s restore names code pages" "$B/kernel_mig-bad-bounds.log"; then
  say "--break mig-bad-bounds: FET checks a restore's bounds" "PASS"
else
  bad "--break mig-bad-bounds" "a restore's wrong code_bounds went unnoticed"
fi
# OOE decides memory kind from DEC's decoded sched_attr, not from opcode
# (A-66): attr-store-as-load marks the store a load in sched_attr alone.
# mem_op still says store (A-68), so MIU buffers it, but OOE never sends the
# commit a store owes at retire, and every word of the result stays unwritten.
"$SKEL" --kernel "$K" --break attr-store-as-load --cycles 3000 >"$B/kernel_attr-store-as-load.log" 2>&1
if [ "$(field "$B/kernel_attr-store-as-load.log" mem_mismatch)" = 32 ]; then
  say "--break attr-store-as-load: the store never lands" "PASS (32 words)"
else
  bad "--break attr-store-as-load" "OOE ignored sched_attr's memory kind"
fi

# A cross-lane op (shfl) is warp-collective: lat_class 5, CCV_LAT_COLLECTIVE
# (Daniel's responses OA-4; AR's rev 259, TI's rev 274), never RCU's 0.
# attr-coll-as-rcu: DEC gives it 0, as the skeleton did, and OOE refuses each
# shfl it decodes, and nothing else fails.
"$SKEL" --kernel build/oracle/ropediv/oracle.jsonl --break attr-coll-as-rcu >"$B/kernel_attr-coll-as-rcu.log" 2>&1
n=$(grep -c "^CHECK ooe: seq [0-9]* is cross-lane with lat_class 0; a warp-collective op is lat_class 5" "$B/kernel_attr-coll-as-rcu.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_attr-coll-as-rcu.log" check_failures)" = "$n" ]; then
  say "--break attr-coll-as-rcu: OOE refuses a shfl at lat_class 0" "PASS ($n shfls)"
else
  bad "--break attr-coll-as-rcu" "$n refused: $(grep '^KERNEL' "$B/kernel_attr-coll-as-rcu.log")"
fi

# RCU keeps no table of outstanding loads: it writes where MIU's echo says.
# A wrong echo lands a[i] in R9, leaving R8 stale, and C_ADD's lanes must
# reject the operand. (The final compare cannot see it: the next load
# rewrites R9 and C_ADD's result comes from the oracle.)
run corrupt-echo
if grep -q "^CHECK lane 1: seq 14 operand 0 (R8)" "$B/kernel_corrupt-echo.log"; then
  say "--break corrupt-echo: stateless write-back misroutes" "PASS"
else
  bad "--break corrupt-echo" "a wrong echoed destination went unnoticed"
fi

# Credit on receipt (AR's rev 322 (b) 3, RA-41): at miu_rcu_data@rcu, the
# only such end since RA-43 made ooe_rcu_issue's zero-cycle, the wrapper
# returns the credit from its boundary valid flop, on RCU's promise to take
# each message the cycle it lands. A block
# that takes one a cycle late, or drops it, must fail by name at the
# receiver, not only as a divergence from the oracle; check-sv-hosted.sh
# holds the SV top to the same.
for brk in cor-late cor-drop; do
  run "$brk"
  n=$(field "$B/kernel_$brk.log" cor_late)
  if grep -q "^CHECK ccv_miu_rcu_data: credit on receipt, slot" "$B/kernel_$brk.log" &&
     [ "${n:-0}" -gt 0 ] && [ "$(field "$B/kernel_$brk.log" check_failures)" != 0 ]; then
    say "--break $brk: credit on receipt refuses it" "PASS (cor_late=$n)"
  else
    bad "--break $brk" "a landed message taken late or dropped went unnoticed (cor_late=${n:-none})"
  fi
done

# No stall (WA-40, from WI-106 (5)): RAU's ten outbound channels carry the
# schema's no_stall promise, and the kernel check fails a run on any stall
# their senders see (Sender::stalled; the bank's no_stall contract holds the
# SV side). --break nostall-stall stalls every such slot's receiver for one
# cycle at cycle 2000: each slot must be named once, with exactly one stall.
# A level channel (TI-962 (b)) implies the promise; its bank contract is
# level_no_stall.
ns_want=$(python3 -c 'import json; print(sum(c["rate"] for c in json.load(open("schema/interfaces.json"))["channels"] if c.get("no_stall") or c.get("level")))')
log="$B/kernel_nostall-stall.log"
"$SKEL" --kernel build/oracle/contend/oracle.jsonl --cycles 3000 --break nostall-stall >"$log" 2>&1
ns_one=$(grep -c "^CHECK ccv_[a-z_]*: no stall, slot [0-9]*: stalled 1 cycle(s)" "$log")
ns_all=$(grep -c "^CHECK ccv_[a-z_]*: no stall, slot" "$log")
ns_chan=$(grep -o "^CHECK ccv_[a-z_]*: no stall, slot [0-9]*" "$log" | sort -u | wc -l)
ns_bank=$(grep -c "CCV \(level_\)\?no_stall failed" "$log")
if [ "$ns_want" -gt 0 ] && [ "$ns_one" = "$ns_want" ] && [ "$ns_all" = "$ns_want" ] &&
   [ "$ns_chan" = "$ns_want" ] && [ "$ns_bank" = "$ns_want" ]; then
  say "--break nostall-stall: every no_stall slot fails once, one stall each" "PASS ($ns_want slots; bank no_stall $ns_bank)"
else
  bad "--break nostall-stall" "$ns_one of $ns_want slots counted exactly one stall ($ns_all named, $ns_chan distinct); bank no_stall fired $ns_bank times"
fi

# Level channels (WI-128, TI-962 (b)): no credit flows either way. --break
# level-credit has every level slot's receiver return one credit at cycle
# 2000: the sender must count it on each slot, and the bank's
# level_no_credit refuse it there.
lv_want=$(python3 -c 'import json; print(sum(c["rate"] for c in json.load(open("schema/interfaces.json"))["channels"] if c.get("level")))')
log="$B/kernel_level-credit.log"
"$SKEL" --kernel build/oracle/contend/oracle.jsonl --cycles 3000 --break level-credit >"$log" 2>&1
lv_one=$(grep -c "slot [0-9]*: 1 credit(s) on a level channel" "$log")
lv_bank=$(grep -c "CCV level_no_credit failed" "$log")
if [ "$lv_want" -gt 0 ] && [ "$lv_one" = "$lv_want" ] && [ "$lv_bank" = "$lv_want" ]; then
  say "--break level-credit: every level slot refuses a credit" "PASS ($lv_want slots; bank level_no_credit $lv_bank)"
else
  bad "--break level-credit" "$lv_one of $lv_want level slots counted one credit; bank level_no_credit fired $lv_bank times"
fi

IMPL_PINS="
dcu=model ldpar l1_hit=2
dcu=model transp4@CCV_DCU_ECC_INJECT=1 ce_second_answer=65
dcu=model late l1_late=0
dcu=model stall l1_late=0
dcu=model no-resource-cap v60=16
dcu=model privwin priv_form=27
dcu=model vadd@CCV_DCU_UE_INJECT=1 ue_recover=1
miu=model transp4@CCV_DCU_ECC_INJECT=1 ce_second_answer=68
miu=model gather@CCV_MIU_DCU_IDS=16 hit_under_miss=3
miu=model movi-in-lane total=266
miu=model vadd@CCV_DCU_UE_INJECT=1 ue_recover=0
miu=model ldpar@CCV_DCU_UE_INJECT=1 ue_recover=1
miu=model privwin priv_form=10
miu=model fet-kill-waits-exited scen=predlane:1
miu=model lnorm1-straggler demote=385
miu=model occmo3-declined kernel=lnorm1
miu=model dcu-ft-margin kernel=stream
dcu=model kill-cmpl at=1160
dcu=model,miu=model transp4@CCV_DCU_ECC_INJECT=1 ce_second_answer=93
dcu=model,miu=model vadd@CCV_DCU_UE_INJECT=1 ue_recover=1
dcu=model,miu=model no-resource-cap v60=16
dcu=model lnorm1-straggler demote=382
dcu=model,miu=model lnorm1-straggler demote=398
dcu=model slotform dcu_evict=51
dcu=model,miu=model slotform dcu_evict=57 frame_lookups=64
dcu=model waypred dcu_wp_wrong=2
dcu=model,miu=model waypred dcu_wp_wrong=2 l1_hit=2 l1_late=2
miu=model fet-reset-on-kill scen=rope:4:dcu=model
miu=model held-wait demote=890
dcu=model held-wait demote=890
dcu=model,miu=model fet-reset-on-kill scen=rope:4
dcu=model,miu=model held-wait demote=685
dcu=model vadd-cold-ue ue_recover=3
dcu=model pca-kill-keeps-late env=CCV_DCU_UE_FATAL_AT=1600
miu=model pca-kill-keeps-late env=CCV_DCU_UE_INJECT=2
dcu=model,miu=model pca-kill-keeps-late env=CCV_DCU_UE_FATAL_AT=1428
dcu=model,miu=model movi-in-lane total=283
dcu=model,miu=model gather@CCV_MIU_DCU_IDS=16 hit_under_miss=3
dcu=model,miu=model stream l1_hit=407
miu=model bankgrp drop_bank>0
miu=model banklose8 l1_first_pass=4
miu=model winbank window_fill_bank_wait>0
"
impl_pins() {   # kernel key, its expectations: those under this run's models
  local key=$1 want=$2 impl k w bin out i ok p x hit
  while read -r impl k w; do
    [ -n "$impl" ] && [ "$k" = "$key" ] || continue
    ok=1
    for i in ${impl//,/ }; do
      case "$i" in
        dcu=*) [ "${CCV_DCU_IMPL:-stub}" = "${i#dcu=}" ] || ok=0 ;;
        miu=*) [ "${CCV_MIU_IMPL:-model}" = "${i#miu=}" ] || ok=0 ;;
        *) ok=0 ;;
      esac
    done
    [ $ok = 1 ] || continue
    for p in $w; do   # each pin replaces its own bin (DI, re:TI-506)
      bin=${p%%[=>]*}; out=""; hit=0
      for x in $want; do
        if [ "${x%%[=>]*}" = "$bin" ]; then out="$out $p"; hit=1; else out="$out $x"; fi
      done
      [ $hit = 1 ] || out="$out $p"
      want=${out# }
    done
  done <<<"$IMPL_PINS"
  echo "$want"
}
# Where each op executes (Q-32, Q-38) is checked on every op. movi and
# movi48 have no per-lane input, so RCU writes their immediate itself; sent
# to the lanes instead, every lane must refuse both. The lane round trip also
# breaks CCV_LAT_RCU, which OOE schedules movi48's readers on: OOE's
# arrival-cycle checker on ccv_rcu_ooe_done (V-35) must name the late done,
# once. Its readers then see the stale register -- the cost of a broken
# latency contract to a latency-scheduled OOE, not a second fault -- and
# that shows up downstream as wrong lane operands, wrong addresses and
# loads at MIU. Those are the
# only other failures allowed, and the total is pinned: a new failure in
# this kernel still fails the control. (Re-pin MOVI_TOTAL only with the
# reason in the commit; it moves when OOE's timing does. 356 -> 259 when RCU's
# register read began to see the same cycle's writes, OI-5: fewer readers
# land before the value. 259 -> 676 when the lanes began answering at
# CCV_LAT_LANE rather than early, TI-8: the misplaced movi's round trip now
# lands two cycles later, so more readers land before the value. 676 -> 516
# when the lane channel became one message a cycle and OOE one full-width
# lane op a cycle, TI-9: the readers issue later, so fewer land before it.
# 516 -> 512 when the base became per lane, TI-32: the four reports that
# the window base differed across lanes went with the scalar base.)
# One lane message a cycle also means the misplaced movi takes the message
# OOE scheduled for the lane op issued beside it, seq 3's srd, whose done
# V-35 then names a cycle late too: the cost of the movi, not a second fault.
# 512 -> 258 when FET's decode-queue credits replaced OOE's per-warp
# refusal, TI-46 (b): the lone warp now waits on credits, so the readers of
# the late movi48 issue later and half of the downstream reads land after it.
# 258 -> 354 with the interface flops' bases (CCV_LAT_LANE 8, CCV_LAT_SFU 13,
# AR's rev 287): the misplaced movi's result lands a cycle later, so more of
# its readers issue before it (RI's rev 12 count).
# 354 -> 258 when ccv_lane_rcu_res's end at RCU went zero-cycle (RA's rev
# 95: CCV_LAT_LANE 7, CCV_LAT_SFU 12): the movi's result lands a cycle
# sooner again, so the count is the one before the bases (RI-16's list).
# Under the MIU model its own timing gives 266 (MI-131): an IMPL_PINS row.
MOVI_TOTAL=$(impl_pins movi-in-lane total=258); MOVI_TOTAL=${MOVI_TOTAL#total=}
run movi-in-lane
L="$B/kernel_movi-in-lane.log"
nmovi=$(grep -c "^CHECK lane [0-9]*: MOVI\(48\)\? " "$L")
nlate=$(grep -c "^CHECK ooe: V-35: " "$L")
nother=$(grep "^CHECK" "$L" | grep -v "^CHECK lane [0-9]*: MOVI\(48\)\? \|^CHECK ooe: V-35: " |
         grep -vc "^CHECK lane [0-9]*: seq [0-9]* operand \|^CHECK miu: seq [0-9]* lane [0-9]* \(address\|loaded\) ")
total=$(field "$L" check_failures)
if [ "$nmovi" = 64 ] && [ "$nlate" = 2 ] && [ "$nother" = 0 ] && [ "$total" = "$MOVI_TOTAL" ] &&
   grep -q "^CHECK ooe: V-35: seq 1 (rob tag [0-9]*) done" "$L" &&
   grep -q "^CHECK ooe: V-35: seq 3 (rob tag [0-9]*) done" "$L"; then
  say "--break movi-in-lane: the lanes refuse it" "PASS (V-35 names the late done; $total failures, as pinned)"
else
  bad "--break movi-in-lane" "$nmovi lane refusals (want 64), $nlate V-35 reports (want 2, seq 1 and 3), $nother failures of another kind (want 0), $total in all (want $MOVI_TOTAL)"
fi

# srd's selector is a legal field that can hold an unallocated value: DEC's
# range check, a separate obligation from the reserved-field zero checks,
# must name it, and the instruction must not retire.
run srd-selector
if grep -q "^CHECK dec: seq 2 srd selector 8 is unallocated" "$B/kernel_srd-selector.log" &&
   [ "$(field "$B/kernel_srd-selector.log" retired)" != 17 ]; then
  say "--break srd-selector: DEC's range check" "PASS"
else
  bad "--break srd-selector" "an unallocated selector decoded"
fi

# TI-855: DEC decodes every word ccv-sim ran by the opcode table's own
# encoding (kOpEnc, from the pinned compiler's TableGen records), to the row
# the record names and its length. A word one bit off must be named.
run enc-word
if grep -q "^CHECK dec: seq 0's word [0-9a-f]* decodes to nothing (0 bytes) by the opcode table's encoding, but ccv-sim ran POR (2 bytes) (TI-855)$" "$B/kernel_enc-word.log"; then
  say "--break enc-word: DEC's table decode names it" "PASS"
else
  bad "--break enc-word" "a word that is not what ccv-sim ran decoded unnoticed"
fi
# The wrong path (FI-7 (1), TI-860): FET fetches on past a branch it
# mispredicts, ALU and immediate-move rows only, from lines it holds; DEC
# decodes them from the encoding alone (no record), the same decode it holds
# to every correct-path instruction of those rows; the redirect squashes
# them all. lnorm1 reaches it (the bins). wp-decode-swap: the encoding decode
# trades rs0 and rs1, which DEC's cross-check names. wrong-path-retire: one
# real instruction goes as class wrong and retires, which retire names.
wpcover() { sed -n 's/^COVER //p' "$1" | tr ' ' '\n' | sed -n "s/^$2=//p"; }
log="$B/kernel_wrong-path.log"
"$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl >"$log" 2>&1
"$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl --break wp-decode-swap >"$B/kernel_wp-decode-swap.log" 2>&1
"$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl --break wrong-path-retire >"$B/kernel_wrong-path-retire.log" 2>&1
# Free wrong-path fetch (FI-10, FET F15 (17), TI-866): wp-past-fault has FET
# fetch the wrong path past every refused row, and on past rokill's faulting
# instruction until the kill, as a FET that cannot see the fault does; DEC
# sends each refused row on as an F-ILLEGAL uop, which a squash or the kill
# ends (retire's check holds it; wrong-path-retire is its control).
"$SKEL" --kernel build/oracle/rokill/oracle.jsonl --break wp-past-fault >"$B/kernel_wp-past-fault.log" 2>&1
if [ "$(field "$log" check_failures)" = 0 ] && [ "$(wpcover "$log" wrong_path_fetched)" -gt 0 ] 2>/dev/null &&
   [ "$(wpcover "$log" wrong_path_decoded)" = "$(wpcover "$log" wrong_path_fetched)" ] &&
   [ "$(wpcover "$log" wrong_path_decode_checked)" -gt 0 ] 2>/dev/null &&
   [ "$(field "$B/kernel_wp-past-fault.log" check_failures)" = 0 ] && [ "$(field "$B/kernel_wp-past-fault.log" finished)" = 1 ] &&
   [ "$(wpcover "$B/kernel_wp-past-fault.log" wrong_path_refused)" -gt 0 ] 2>/dev/null &&
   [ "$(wpcover "$B/kernel_wp-past-fault.log" wrong_path_decoded)" -gt 0 ] 2>/dev/null &&
   grep -q "^CHECK dec: seq [0-9]* [A-Z_0-9]*'s sources by its encoding are not its record's (wrong-path decode, TI-860)$" "$B/kernel_wp-decode-swap.log" &&
   grep -q "^CHECK retire: wrong-path uop [0-9a-f]* retired; only its redirect's squash may end it (TI-860)$" "$B/kernel_wrong-path-retire.log"; then
  say "wrong path fetched, decoded by encoding, squashed (TI-860)" "PASS (fetched=$(wpcover "$log" wrong_path_fetched), checked=$(wpcover "$log" wrong_path_decode_checked), free past rokill's fault decoded=$(wpcover "$B/kernel_wp-past-fault.log" wrong_path_decoded) refused rows=$(wpcover "$B/kernel_wp-past-fault.log" wrong_path_refused); wp-decode-swap and wrong-path-retire refused)"
else
  bad "wrong path fetched, decoded by encoding, squashed (TI-860)" "clean: $(grep '^KERNEL' "$log" | cut -c1-160); swap: $(grep -c 'TI-860' "$B/kernel_wp-decode-swap.log"); retire: $(grep -c 'TI-860' "$B/kernel_wrong-path-retire.log")"
fi
# A refused wrong-path word keeps its slots (FI-18 (a); FET F15 (23), DEC
# D11 (9), D12 (20)): FET charges a word slotsOfWord, its predecode slot
# count, and DEC sends that many identical F-ILLEGAL fault uops, so each
# entry returns the credit FET charged. atomkill under wp-past-fault fetches
# a 2-slot atomic on a wrong path and finishes with it padded
# (wrong_path_fault_padded). wp-unpadded, the control, sends one uop: the
# warp's slot never comes back to full and its demotion waits for the
# credits to the cycle cap (mig_credit_wait); both run under the default
# demotion rule (occmo3), which this script otherwise turns off, since the
# leak shows only at a demotion. Under CCV_DEC_IMPL=model the
# model's hook reads the same break (EI-15 (3)).
log="$B/kernel_wp-padded.log"
CCV_RAU_DEMOTE=occmo3 "$SKEL" --kernel build/oracle/atomkill/oracle.jsonl --break wp-past-fault >"$log" 2>&1
CCV_RAU_DEMOTE=occmo3 "$SKEL" --kernel build/oracle/atomkill/oracle.jsonl --break wp-unpadded >"$B/kernel_wp-unpadded.log" 2>&1
if [ "$(field "$log" finished)" = 1 ] && [ "$(field "$log" check_failures)" = 0 ] &&
   [ "$(wpcover "$log" wrong_path_fault_padded)" -gt 0 ] 2>/dev/null &&
   [ "$(field "$B/kernel_wp-unpadded.log" finished)" != 1 ] &&
   [ "$(wpcover "$B/kernel_wp-unpadded.log" mig_credit_wait)" -gt 0 ] 2>/dev/null; then
  say "a refused wrong-path word keeps its slots (FI-18 (a))" "PASS (atomkill: padded=$(wpcover "$log" wrong_path_fault_padded), refused=$(wpcover "$log" wrong_path_refused); wp-unpadded leaks to the cycle cap)"
else
  bad "a refused wrong-path word keeps its slots (FI-18 (a))" "padded: $(grep '^KERNEL' "$log" | cut -c1-120) padded=$(wpcover "$log" wrong_path_fault_padded); unpadded finished=$(field "$B/kernel_wp-unpadded.log" finished) mig_credit_wait=$(wpcover "$B/kernel_wp-unpadded.log" mig_credit_wait)"
fi
# barriers_end (CP-108/109, TI-862): every finished kernel's SYU completions,
# by (ctaid, id), equal ccv-sim's final epochs, which gen-oracle writes beside
# the records; every kernel run here holds it (checkBarEnd). lnorm1's two
# CTAs complete barrier 0 six times each. syu-bar-uncounted: SYU counts none.
log="$B/kernel_syu-bar-uncounted.log"
"$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl --break syu-bar-uncounted >"$log" 2>&1
if [ -s build/oracle/lnorm1/barriers_end ] && [ "$(wpcover "$B/kernel_wrong-path.log" bar_epoch_counted)" = 12 ] &&
   grep -q "^CHECK syu: CTA 0's barrier 0 completed 0 times; ccv-sim's barriers_end says 6$" "$log" &&
   grep -q "^CHECK syu: CTA 1's barrier 0 completed 0 times; ccv-sim's barriers_end says 6$" "$log"; then
  say "SYU's barrier completions == barriers_end" "PASS (lnorm1: 12 completions, 2 CTAs; syu-bar-uncounted refused)"
else
  bad "SYU's barrier completions == barriers_end" "counted=$(wpcover "$B/kernel_wrong-path.log" bar_epoch_counted); control: $(grep -c 'barriers_end' "$log")"
fi

# -- sel: a predicate read as DATA by the lane ------------------------------
# pred_bit is the lane's enable; sel's selector rides separately as
# pred_data, and half the lanes must choose rs1 for it to be observable.
S=build/oracle/sel/oracle.jsonl
"$SKEL" --kernel "$S" >"$B/kernel_sel.log" 2>&1
ok=1
for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 violations=0; do
  [ "$(field "$B/kernel_sel.log" "${kv%%=*}")" = "${kv#*=}" ] || ok=0
done
if [ $ok = 1 ]; then
  say "sel: final state == ccv-sim, 0 violations" "PASS ($(cycles "$B/kernel_sel.log"))"
else
  bad "sel: final state == ccv-sim, 0 violations" "$(grep '^KERNEL' "$B/kernel_sel.log")"
fi
"$SKEL" --kernel "$S" --break drop-pred-data >"$B/kernel_drop-pred-data.log" 2>&1
if grep -q "^CHECK lane 0: seq 5 pred_data (sel's selector) wrong" "$B/kernel_drop-pred-data.log"; then
  say "--break drop-pred-data: sel's lanes reject it" "PASS"
else
  bad "--break drop-pred-data" "a missing selector went unnoticed"
fi

# -- srd: identity from OOE, at a non-zero CTA index (Q-38) ----------------
# OOE puts srd's value in the immediate from its shadow of RAU's table; the
# lane ORs its index in for %ctatid. CTA 7, so %ctaid is visible.
D=build/oracle/srd/oracle.jsonl
"$SKEL" --kernel "$D" >"$B/kernel_srd.log" 2>&1
ok=1
for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 violations=0; do
  [ "$(field "$B/kernel_srd.log" "${kv%%=*}")" = "${kv#*=}" ] || ok=0
done
if [ $ok = 1 ]; then
  say "srd: final state == ccv-sim, 0 violations" "PASS ($(cycles "$B/kernel_srd.log"))"
else
  bad "srd: final state == ccv-sim, 0 violations" "$(grep '^KERNEL' "$B/kernel_srd.log")"
fi
"$SKEL" --kernel "$D" --break corrupt-ctaid >"$B/kernel_corrupt-ctaid.log" 2>&1
if grep -q "^CHECK lane [0-9]*: seq 2 srd 8, oracle 7" "$B/kernel_corrupt-ctaid.log"; then
  say "--break corrupt-ctaid: srd's lanes reject it" "PASS"
else
  bad "--break corrupt-ctaid" "a wrong CTA index reached a register unnoticed"
fi
# One CTA slot per CTA (CP-30): lanectx's two warps are one -cta run.
"$SKEL" --kernel build/oracle/lanectx/oracle.jsonl --break cta-per-warp >"$B/kernel_cta-per-warp.log" 2>&1
if grep -qE "^CHECK miu: warps (0 and 1|1 and 0) of ctaid 0 name CTA slots (0 and 1|1 and 0)" "$B/kernel_cta-per-warp.log"; then
  say "--break cta-per-warp: one CTA in two slots" "PASS (lanectx)"
else
  bad "--break cta-per-warp" "one CTA's warps in two CTA slots went unnoticed"
fi
"$SKEL" --kernel build/oracle/rope/oracle.jsonl --break cta-shared >"$B/kernel_cta-shared.log" 2>&1
if grep -qE "^CHECK miu: CTA slot 0 holds warp (0 of ctaid 0 and warp 1 of ctaid 1|1 of ctaid 1 and warp 0 of ctaid 0)" "$B/kernel_cta-shared.log"; then
  say "--break cta-shared: two CTAs in one slot" "PASS (rope)"
else
  bad "--break cta-shared" "two CTAs in one CTA slot went unnoticed"
fi

# -- the lane mask: one cycle ahead, and always gating (Q-40) ---------------
# section_en, sec_owner, sec_pred_bit and sec_pred_data are rcu_lane_ops' LEAD
# fields: driven with valid, a cycle ahead of the operands, so a lane gates
# each section before its operands land. Driven late, with the operands, the
# lane takes whatever the wire's lead slice held in the valid cycle -- a stale
# mask, empty before the first op -- and must reject it at once: every lane,
# on the first lane op.
run late-lead
if [ "$(grep -c "^CHECK lane [0-9]*: sections 0 owned 00; " "$B/kernel_late-lead.log")" = 32 ]; then
  say "--break late-lead: every lane sees a stale mask" "PASS"
else
  bad "--break late-lead" "a mask arriving with the operands went unnoticed"
fi
# warp_id and fetch_epoch are ccv_dec_ooe_uop's LEAD fields (AR 380, OA 432,
# DA tab rev 127): driven with valid, a cycle ahead, so OOE's decode receive
# keeps or drops a uop in the lead cycle. Driven late, with the rest, OOE
# takes the previous uop's warp and epoch off the wire: with two warps
# (lanectx), a uop runs as the other warp's -- its credit back to the wrong
# FET slot, its lanes on the wrong context -- and the run fails. (One warp
# cannot catch it: the stale lead holds the same values.)
"$SKEL" --kernel build/oracle/lanectx/oracle.jsonl --break uop-late-lead \
  >"$B/kernel_uop-late-lead.log" 2>&1
if grep -q "^CHECK fet: tier-1 slot [0-9]*'s credits return to " "$B/kernel_uop-late-lead.log" &&
   [ "$(field "$B/kernel_uop-late-lead.log" gpr_mismatch)" != 0 ]; then
  say "--break uop-late-lead: a uop runs as the other warp" "PASS (lanectx)"
else
  bad "--break uop-late-lead" "a uop's warp and epoch arriving with the payload went unnoticed"
fi
# A masked-off lane never computes: its predicate output is poison, and RCU
# merges predicates by read-modify-write under the active mask (A-43). If the
# merge drops the mask, pguard's guarded compare (lanes 16-31 off) puts poison
# into P1, which sel's lanes and the final compare see.
"$SKEL" --kernel build/oracle/pguard/oracle.jsonl --break ignore-mask \
  >"$B/kernel_ignore-mask.log" 2>&1
if grep -q "^CHECK lane [0-9]*: seq 9 pred_data (sel's selector) wrong" "$B/kernel_ignore-mask.log" &&
   [ "$(field "$B/kernel_ignore-mask.log" pred_mismatch)" = 1 ]; then
  say "--break ignore-mask: masked-off poison lands" "PASS"
else
  bad "--break ignore-mask" "a write-back from a masked-off lane went unnoticed"
fi

#   an unallocated srd selector faults        srd-selector: DEC's range check
#                                                names it; nothing retires it
#   DEC's table decodes the word ccv-sim ran  enc-word: a word one bit off
#     to the row its record names (TI-855)       decodes to nothing
#   FET fetches past a mispredict; DEC      wp-decode-swap (lnorm1): the
#     decodes the wrong path by encoding,      encoding decode trades rs0 and
#     held to every record it can be;          rs1, which DEC names;
#     nothing on it retires (TI-860)           wrong-path-retire: one real
#                                                instruction goes as wrong and
#                                                retires; retire names it
#   SYU completes each CTA's barrier as     syu-bar-uncounted (lnorm1): SYU's
#     often as ccv-sim (barriers_end,          completions go uncounted, so
#     CP-108/109, TI-862)                      both CTAs' barrier 0 falls short
#   the lane mask is on the wire with valid,  late-lead: every lane takes a
#     a cycle ahead of the operands (Q-40)       stale mask
#   a uop's warp and epoch lead it (AR 380)  uop-late-lead (lanectx): a uop
#                                                runs as the other warp
#   a masked-off lane does not compute, and   ignore-mask (pguard): its poison
#     RCU merges predicates by the mask (A-43)   lands in P1

# @P0 setp P1 carries its guard and destination in separate uop fields. With
# them conflated back into one (the destination named by the guard), the
# compare writes P0, so the next compare's guard is wrong at its lanes, and
# both predicates end differently from ccv-sim.
P=build/oracle/pguard/oracle.jsonl
"$SKEL" --kernel "$P" >"$B/kernel_pguard.log" 2>&1
ok=1
for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 violations=0; do
  [ "$(field "$B/kernel_pguard.log" "${kv%%=*}")" = "${kv#*=}" ] || ok=0
done
if [ $ok = 1 ]; then
  say "pguard: final state == ccv-sim, 0 violations" "PASS ($(cycles "$B/kernel_pguard.log"))"
else
  bad "pguard: final state == ccv-sim, 0 violations" "$(grep '^KERNEL' "$B/kernel_pguard.log")"
fi
"$SKEL" --kernel "$P" --break conflate-pred >"$B/kernel_conflate-pred.log" 2>&1
if grep -q "^CHECK lane [0-9]*: seq 7 pred_bit is not issue mask AND guard" "$B/kernel_conflate-pred.log" &&
   [ "$(field "$B/kernel_conflate-pred.log" pred_mismatch)" = 2 ]; then
  say "--break conflate-pred: guard and P0/P1 wrong" "PASS"
else
  bad "--break conflate-pred" "one field for guard and destination went unnoticed"
fi
# The final compare reads predicates through Kernel::prat0, OOE's committed
# map, once an OOE renames them (OI-3). A map with P0 and P1 swapped must
# fail both, and nothing else.
"$SKEL" --kernel "$P" --break swap-prat0 >"$B/kernel_swap-prat0.log" 2>&1
if [ "$(field "$B/kernel_swap-prat0.log" pred_mismatch)" = 2 ] &&
   [ "$(field "$B/kernel_swap-prat0.log" check_failures)" = 0 ] &&
   [ "$(field "$B/kernel_swap-prat0.log" gpr_mismatch)" = 0 ]; then
  say "--break swap-prat0: compare reads OOE's map" "PASS"
else
  bad "--break swap-prat0" "the final compare does not read through the predicate map"
fi

# merge (S2's first kernel): guarded GPR and predicate writes that merge their
# inactive lanes from the old destination (A-33, A-43, A-44), and a launched
# warp's reads of the zero registers (A-64). Lanes 16-31 are off for the
# guarded writes, so their old value is what the lane must return.
M=build/oracle/merge/oracle.jsonl
"$SKEL" --kernel "$M" >"$B/kernel_merge.log" 2>&1
ok=1
for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 violations=0; do
  [ "$(field "$B/kernel_merge.log" "${kv%%=*}")" = "${kv#*=}" ] || ok=0
done
if [ $ok = 1 ]; then
  say "merge: final state == ccv-sim, 0 violations" "PASS ($(cycles "$B/kernel_merge.log"))"
else
  bad "merge: final state == ccv-sim, 0 violations" "$(grep '^KERNEL' "$B/kernel_merge.log")"
fi
# The zero registers read as garbage: R6's first guarded write merges it into
# lanes 16-31 (16), the next write reads those lanes back (16), C_ADD reads
# the unwritten R7 in every lane (32), and P2's merge leaves it wrong (1).
"$SKEL" --kernel "$M" --break dirty-zero >"$B/kernel_dirty-zero.log" 2>&1
if grep -q "^CHECK lane 16: seq 4 merge_data 5a5a5a5a, but R6 keeps 00000000" "$B/kernel_dirty-zero.log" &&
   [ "$(field "$B/kernel_dirty-zero.log" check_failures)" = 64 ] &&
   [ "$(field "$B/kernel_dirty-zero.log" pred_mismatch)" = 2 ]; then
  say "--break dirty-zero: every zero-register path" "PASS (64 lane checks, P2, P3)"
else
  bad "--break dirty-zero" "a zero-register read went unnoticed: $(grep '^KERNEL' "$B/kernel_dirty-zero.log")"
fi
# The merge value from the wrong register: every inactive lane of both
# guarded writes refuses it, and R6 ends wrong on the lanes the second one
# switched off.
"$SKEL" --kernel "$M" --break wrong-merge >"$B/kernel_wrong-merge.log" 2>&1
if grep -q "^CHECK lane 16: seq 4 merge_data 00000010, but R6 keeps 00000000" "$B/kernel_wrong-merge.log" &&
   [ "$(field "$B/kernel_wrong-merge.log" gpr_mismatch)" = 16 ]; then
  say "--break wrong-merge: the lanes refuse it" "PASS"
else
  bad "--break wrong-merge" "a wrong merge source went unnoticed: $(grep '^KERNEL' "$B/kernel_wrong-merge.log")"
fi

# mload: masked loads under rename (A-33, A-38). MIU writes a load's active
# lanes; its inactive ones are copied from the old destination by the
# copy-only op OOE issues beside it, through a lane, written back on the
# inactive lanes only. Lanes 16-31 keep R5 = 100 + tid across the first load;
# lanes 0-15 keep R8 = 0, from the zero register, across the second.
L=build/oracle/mload/oracle.jsonl
"$SKEL" --kernel "$L" >"$B/kernel_mload.log" 2>&1
ok=1
for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 violations=0; do
  [ "$(field "$B/kernel_mload.log" "${kv%%=*}")" = "${kv#*=}" ] || ok=0
done
if [ $ok = 1 ]; then
  say "mload: final state == ccv-sim, 0 violations" "PASS ($(cycles "$B/kernel_mload.log"))"
else
  bad "mload: final state == ccv-sim, 0 violations" "$(grep '^KERNEL' "$B/kernel_mload.log")"
fi
# No copy: the fresh registers keep their power-on garbage on the inactive
# lanes. C_ADD reads R5's 16 of them, and R8 ends wrong on its 16.
"$SKEL" --kernel "$L" --break skip-copy >"$B/kernel_skip-copy.log" 2>&1
if grep -q "^CHECK lane 16: seq 9 operand 0 (R5) dead...., oracle 00000074" "$B/kernel_skip-copy.log" &&
   [ "$(field "$B/kernel_skip-copy.log" check_failures)" = 16 ] &&
   [ "$(field "$B/kernel_skip-copy.log" gpr_mismatch)" = 16 ]; then
  say "--break skip-copy: inactive lanes keep garbage" "PASS (R5 read, R8 final)"
else
  bad "--break skip-copy" "a masked load without its copy went unnoticed: $(grep '^KERNEL' "$B/kernel_skip-copy.log")"
fi
# The copy from the load's own fresh register: each lane it carries refuses
# it -- 16 inactive lanes per copy, two copies -- and C_ADD reads R5's 16.
"$SKEL" --kernel "$L" --break copy-from-new >"$B/kernel_copy-from-new.log" 2>&1
if grep -q "^CHECK lane 16: seq 7's copy carries dead...., but R5 keeps 00000074" "$B/kernel_copy-from-new.log" &&
   [ "$(field "$B/kernel_copy-from-new.log" check_failures)" = 48 ] &&
   [ "$(field "$B/kernel_copy-from-new.log" gpr_mismatch)" = 16 ]; then
  say "--break copy-from-new: the lanes refuse it" "PASS (32 copied lanes, 16 reads)"
else
  bad "--break copy-from-new" "a copy from the wrong register went unnoticed: $(grep '^KERNEL' "$B/kernel_copy-from-new.log")"
fi
# The copy held past its contract: the stubs' load completion is slow enough
# to hide it from the reader, so RCU's own check is what must fire, once per
# copy. A real OOE wakes the reader on the contract, not on the completion.
"$SKEL" --kernel "$L" --break late-copy >"$B/kernel_late-copy.log" 2>&1
if [ "$(grep -c "^CHECK rcu: seq [78]'s copy reached the PRF [0-9]* cycles after RCU took it" "$B/kernel_late-copy.log")" = 2 ] &&
   [ "$(field "$B/kernel_late-copy.log" check_failures)" = 2 ]; then
  say "--break late-copy: RCU's contract check fires" "PASS (both copies)"
else
  bad "--break late-copy" "a copy past CCV_LAT_LANE went unnoticed: $(grep '^KERNEL' "$B/kernel_late-copy.log")"
fi


# Coverage kernels (docs/coverage.md): misaligned and scattered warp accesses,
# mispredicted branches, checkpoint pressure. Each must match ccv-sim, AND
# reach the bins it exists for -- a kernel that passes without reaching its
# path proves nothing about it. Bins are counted in the stubs (COVER line).
# privwin's priv_form: 11 until OOE's C9h (OA's rev 372), 12 with it: one more
# private memop re-executed, its formation counted again (TI's response OI-123).
# 16 with MA-34's eight memops in flight (DA rev 136). The same run moves
# vadd's UE (CCV_DCU_UE_INJECT=1) to an access whose L1 answer comes late
# (l1_late=4), so nothing recovers there (0, as under MIU's model), and
# ldpar's second recovery away (1): hit and ldpar keep ue_recover covered.
# bankgrp, atomhold and banklose8 (MI-219, TI-898) reach MIU's bins no other
# kernel does: bankgrp a memop's group leaders on one L1 bank (drop_bank,
# the MIU model's eligibility; the stub never drops one), atomhold a load
# held behind an atomic to its line (atomic_hold_wait), and banklose8 four
# 8-bit loads, one a bank, each the first pass of its line (l1_first_pass
# under the model): l1_bank_loser stays 0 there until OOE packs two memops
# a cycle (V-60), so it is pinned 0, not reached. winbank (MI, MA-75; TI-904)
# meets a launch-slot load's window fill with an older load's first pass on
# its DCU bank, which the fill yields to under MIU's model
# (window_fill_bank_wait).
cover() { sed -n 's/^COVER //p' "$1" | tr ' ' '\n' | sed -n "s/^$2=//p"; }
# gstop: a run FET's model stopped at a grouping-dependent result (TI-881
# (d); FET F15 (19)): its diagnostic, the warp, pc and both masks, else
# nothing. Such a run is its own outcome, STOP, neither a pass nor a fail.
gstop() { sed -n 's/^FETGROUP //p' "$1" | head -1; }
# ok: a run ended clean (field checks) and each named cover bin holds its
# value; it prints why not, or nothing. Defined before its first use, the
# dcu_drops check (DI-145 (3)): called before it, bash ran no function and
# the check passed whatever the log said.
ok() {   # $1 log, then cover bins name=value; prints why not, or nothing
  local log=$1 why="" kv; shift
  for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 violations=0; do
    [ "$(field "$log" "${kv%%=*}")" = "${kv#*=}" ] || why="$why ${kv%%=*}=$(field "$log" "${kv%%=*}")"
  done
  for kv in "$@"; do
    [ "$(cover "$log" "${kv%%=*}")" = "${kv#*=}" ] || why="$why ${kv%%=*}=$(cover "$log" "${kv%%=*}")"
  done
  echo "${why# }"
}
# Pins that hold only for the stubs' timing (DI-3, MI-4): under a block's
# model (CCV_DCU_IMPL=model, CCV_MIU_IMPL=model) its row here replaces the
# kernel's bin of that name. A row is the implementations it holds under
# (comma-joined, every one must be the run's: dcu=model,miu=model is the
# pair; TI-500), the kernel as the table below names it, and the bin's
# expectation; a later row wins, so the pair's rows come last. Their owners
# keep them: the figures move with every timing change of the model.
NOTICE_ON=$([ "${CCV_DCU_IMPL:-stub}" = model ] && echo CCV_DCU_NOTICE=1)
while read -r k want; do
  [ -z "$k" ] && continue
  want=$(impl_pins "$k" "$want")
  # k@VAR=N: the run under that environment, for a bin only a narrower
  # resource reaches (gather@CCV_MIU_DCU_IDS=16: MIU waits for a DCU id,
  # which MA-6's 64 ids leave unreached by any kernel).
  # Two variables join with + (transp4@A=1+B=1).
  env=""; case "$k" in *@*) env=${k#*@}; env=${env//+/ }; k=${k%%@*} ;; esac
  log="$B/kernel_$k${env:+_${env##*=}}.log"
  # The DCU model sends no refill notice by default (CCV_DCU_NOTICE=0, MA
  # rev 129, DI-4): the kernels pinned on notices run with them on (DI-3).
  case "$k" in vadd|mlp) env="$env $NOTICE_ON" ;; esac
  env $env "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$log" 2>&1
  why=""
  for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 violations=0; do
    [ "$(field "$log" "${kv%%=*}")" = "${kv#*=}" ] || why="$why ${kv%%=*}=$(field "$log" "${kv%%=*}")"
  done
  for w in $want; do
    bin=${w%%[=>]*}; have=$(cover "$log" "$bin")
    case "$w" in
      *'>'*) [ "${have:-0}" -gt "${w#*>}" ] || why="$why $bin=$have (want >${w#*>})" ;;
      *)     [ "$have" = "${w#*=}" ] || why="$why $bin=$have (want ${w#*=})" ;;
    esac
  done
  if g=$(gstop "$log"); [ -n "$g" ]; then
    say "$k: == ccv-sim, reaches its bins" "STOP fet_group_dependent ($g)"
  elif [ -z "$why" ]; then
    say "$k: == ccv-sim, reaches its bins" "PASS ($(cycles "$log"); $want)"
  else
    bad "$k: == ccv-sim, reaches its bins" "${why# }"
  fi
done <<'KERNELS'
unal   line_split=3 lines_peak=2 partial_line=2 full_line=0 l1_inelig=2 l1_nohit=2
gather lines_peak=32 line_split=2 partial_line=32 full_line=0 dcu_id_wait=0 l1_inelig=1 l1_nohit=1
gather@CCV_MIU_DCU_IDS=16 lines_peak=32 dcu_id_wait>0 hit_under_miss=2
loop   redirect=99 ckpt_free=1 reg_reuse>0
brs    redirect=1 ckpt_peak=4 ckpt_full>0 ckpt_free=5
mload  copy=2 zero_read=1
merge  zero_read=2 merge=4
vadd   ckpt_free=1 redirect=0 epoch_drop=0 full_line=1 fill_notice=3 cmpl_hint=3
hit    l1_hit=4 l1_late=0 l1_inelig=0
waypred l1_hit=4 l1_late=0 dcu_wp_wrong=0
pgcross l1_inelig=1
hit@CCV_DCU_ECC_INJECT=1 ce_second_answer=4 l1_hit=0
transp4@CCV_DCU_ECC_INJECT=1 ce_second_answer=68 l1_hit=0
spinwait@CCV_DCU_ECC_INJECT=1 ce_second_answer>0 l1_hit=0
transp4@CCV_DCU_ECC_INJECT=3+CCV_DCU_CE_SECOND_UE=1 ue_on_ce_second>0 ce_second_answer=0
vadd@CCV_DCU_UE_INJECT=1 ue_recover=0 ue_fatal=0 machine_check=0 kill=0
ldpar@CCV_DCU_UE_INJECT=1 ue_recover=1 ue_fatal=0 machine_check=0
hit@CCV_DCU_UE_INJECT=1 ue_recover=1 ue_fatal=1 machine_check=1 kill=1
predswap@CCV_DCU_UE_INJECT=1 ue_recover=0 ue_fatal=1 machine_check=1 kill=1
atom@CCV_DCU_UE_INJECT=1 ue_fatal=1 machine_check=1 kill=1
cas@CCV_DCU_UE_INJECT=1 ue_fatal=1 machine_check=1 kill=1
atomf@CCV_DCU_UE_INJECT=1 ue_fatal=1 machine_check=1 kill=1
ropediv@CCV_DCU_UE_INJECT=3 ue_fatal=1 machine_check=1 kill=1 fet_kill_reset=1
predlane@CCV_DCU_UE_INJECT=1 ue_fatal=1 machine_check=1
predspill@CCV_DCU_UE_INJECT=1 ue_recover=0 ue_fatal=1 machine_check=1 kill=1
predmerge@CCV_DCU_UE_INJECT=1 ue_recover=1 ue_fatal=1 machine_check=1 kill=1
late   l1_late=1 l1_hit=2 hit_under_miss=1
byp    copy=1 lane_byp=3
plog   merge=3
chains lane_byp=9
missrun l1_hit=0 reexec=2
ldpar  l1_hit=4 hit_under_miss=4
mlp    l1_hit=0 reexec=4 fill_notice>0 cmpl_hint>0
mwmiss l1_hit=0
vadd4  full_line=4 memop_entries_peak=10 memop_entry_at_send>0
vadd4@CCV_OOE_CONFIG=discard_reserve_cond=0 memop_entries_peak=9
vadd6  full_line=6
vadd6@CCV_DCU_FORCE_SLOT_GUAR=1 slot_guar_held>0
swap   slot_reuse=2
provswap redirect>0 slot_reuse>0
stall  l1_late>0
vaddslow full_line=1
stream l1_hit=0
div    split=32 reconverge=2 groups_peak=2 fair_pick=1
spinwait fair_pick=4 groups_peak=3 st_ld_wait>0
divtail split=20 groups_peak=2
divtail2 split=51 groups_peak=2
roconst ro_fault=1 fault=1 kill=1
rolimit ro_fault=1 fault=1 kill=1
rolaunch ro_fault=1 fault=1 kill=1
rogated ro_fault=1 fault=1 split=1 kill=1
roload ro_fault=0 fault=0 kill=0
rokill ro_fault=1 fault=1 kill=1 kill_lane=0
rokilllane ro_fault=1 fault=1 kill=1 kill_lane=1
slotform slot_form=4 window_fill=2 frame_lookups=64 l1_hit=0 dcu_evict=32
lanectx redirect=0 split=0
lanectx2 redirect=0 split=0
predspill pred_xfer=7 pred_merge=6 pred_copy=0
predmerge pred_xfer=3 pred_merge=2 pred_copy=1
predlane pred_xfer=2 pred_merge=2 pred_copy=0
predswap pred_xfer=32 pred_merge=16 crack_split=0 store_hit=15
localsp local_form=12 window_fill=0 pred_xfer=4 frame_lookups=0
privwin priv_form=17 priv_fault=0
rope local_form=44 frame_lookups=0
fence fence=1 fence_wait>0
wait   split=0 redirect=0
addrhigh addr_fault=1 fault=1 kill=1
addrneg addr_fault=1 fault=1 kill=1
addrlimit addr_fault=0 fault=0
barinitf fault=1 kill=1 addr_fault=0
ropediv local_form=30 frame_lookups=0 split=2 groups_peak=2
narrowadd narrow_arith>0 partial_line>0 chw_converged=7 chw_diverged=0
sized partial_line>0
divchw fault=1 kill=1 split=1 chw_converged=2 chw_diverged=1
callret ret_pass=1 groups_peak=2
retmiss ret_pass=1 reexec>0
spmbank spm_pass=68 spm_conflict=2 spm_passes_peak=32 spm_wait>0 shared_fault=0 spm_rmw=0
spmrmw spm_pass=7 spm_rmw=2 spm_rmw_wait=1 spm_wait>0
lnorm1 bar_park=10 bar_complete=12 spm_pass=68 spm_conflict=0
transp4 bar_complete=1 spm_pass=64 held_ahead_wait>0 credit_wait>0 credit_borrow=0
borrow credit_borrow=1 credit_wait>0 chw_converged=2
atom   atomic_pair=7 atomic=7 atomic_write=193 atomic_repass=186 atomic_lane>0 spm_pass>0
atomf  atomic_pair=2 atomic=2 atomic_write=64 atomic_repass=62 spm_pass>0
cas    atomic_pair=6 atomic=6 atomic_write=130 atomic_repass=124 cas_lane>0 cas_lane_off>0 spm_pass>0
bankgrp drop_bank=0
atomhold atomic_hold_wait>0
banklose8 l1_first_pass=0 l1_bank_loser=0
winbank window_fill=1
KERNELS
# O-80's sized loads and stores (DA tab rev 90): the transfer from DEC's
# xfer_size, never rdata's width, and a signed load sign-filled to rdata.
#   xfer-ignored: MIU takes the transfer from rdata's width
#   xfer-unsigned: DEC marks no sized load signed
SZ=build/oracle/sized/oracle.jsonl
for b in xfer-ignored xfer-unsigned; do
  "$SKEL" --kernel "$SZ" --break "$b" >"$B/kernel_$b.log" 2>&1
done
if grep -q "^CHECK miu: seq 4 lane 0 moves 4 bytes, oracle 1" "$B/kernel_xfer-ignored.log" &&
   [ "$(field "$B/kernel_xfer-ignored.log" mem_mismatch)" != 0 ]; then
  say "--break xfer-ignored: MIU refuses rdata's width" "PASS (mem_mismatch=$(field "$B/kernel_xfer-ignored.log" mem_mismatch))"
else
  bad "--break xfer-ignored" "a sized transfer taken at rdata's width went unnoticed: $(grep '^KERNEL' "$B/kernel_xfer-ignored.log")"
fi
if grep -q "^CHECK miu: seq 7 lane 0 store data 000000ff, oracle ffffffff" "$B/kernel_xfer-unsigned.log" &&
   [ "$(field "$B/kernel_xfer-unsigned.log" gpr_mismatch)" != 0 ]; then
  say "--break xfer-unsigned: ld.s8 zero-filled is caught" "PASS (gpr_mismatch=$(field "$B/kernel_xfer-unsigned.log" gpr_mismatch))"
else
  bad "--break xfer-unsigned" "a signed sized load zero-filled went unnoticed: $(grep '^KERNEL' "$B/kernel_xfer-unsigned.log")"
fi
# Narrow registers on full rows (AR-24's interim; AR's rev 178, OA's rev 230):
# every narrow write zero-extends at its width code, so a widening finds the
# row clear above the old element (O-38), and MIU moves the data register's
# width. Each mechanism has its control:
#   narrow-carry: the lane leaves its 16-bit add's carry in bit 16
#   lane-unmasked: the lane drives ccv-sim's value, the slice's old bits kept
#   wide-xfer: MIU moves four bytes for every access
NA=build/oracle/narrowadd/oracle.jsonl
for b in narrow-carry lane-unmasked wide-xfer; do
  "$SKEL" --kernel "$NA" --break "$b" >"$B/kernel_$b.log" 2>&1
done
if grep -q "^CHECK lane 0: seq 8 chwidth R2 to width code 0 reads 00010113, oracle 00000113" "$B/kernel_narrow-carry.log" &&
   [ "$(field "$B/kernel_narrow-carry.log" gpr_mismatch)" != 0 ]; then
  say "--break narrow-carry: the widening finds the carry" "PASS ($(field "$B/kernel_narrow-carry.log" check_failures) checks)"
else
  bad "--break narrow-carry" "a carry above a narrow element went unnoticed: $(grep '^KERNEL' "$B/kernel_narrow-carry.log")"
fi
if grep -q "^CHECK lane 0: seq 8 chwidth R2 to width code 0 reads efcd0113, oracle 00000113" "$B/kernel_lane-unmasked.log" &&
   [ "$(field "$B/kernel_lane-unmasked.log" gpr_mismatch)" != 0 ]; then
  say "--break lane-unmasked: the widening finds old bits" "PASS ($(field "$B/kernel_lane-unmasked.log" check_failures) checks)"
else
  bad "--break lane-unmasked" "a narrow result's old bits went unnoticed: $(grep '^KERNEL' "$B/kernel_lane-unmasked.log")"
fi
if grep -q "^CHECK miu: seq 4 lane 0 moves 4 bytes, oracle 2" "$B/kernel_wide-xfer.log" &&
   [ "$(field "$B/kernel_wide-xfer.log" mem_mismatch)" != 0 ]; then
  say "--break wide-xfer: MIU's transfer size refused" "PASS (mem_mismatch=$(field "$B/kernel_wide-xfer.log" mem_mismatch))"
else
  bad "--break wide-xfer" "a 4-byte transfer for a narrow register went unnoticed: $(grep '^KERNEL' "$B/kernel_wide-xfer.log")"
fi
# A ret to two targets runs in two passes (AR-24 (b), CP-54): RCU's done
# names lane 0's target's lanes, OOE redirects them with stay, and the ret
# issues again for the rest, as ccv-sim records it.
#   ret-no-stay: FET sends the staying lanes past the ret instead
"$SKEL" --kernel build/oracle/callret/oracle.jsonl --break ret-no-stay >"$B/kernel_ret-no-stay.log" 2>&1
if grep -q "^CHECK fet: warp 0 picks 1054 for lanes aaaaaaaa; ccv-sim issued 1052 for aaaaaaaa" "$B/kernel_ret-no-stay.log"; then
  say "--break ret-no-stay: a ret's second pass is followed" "PASS ($(field "$B/kernel_ret-no-stay.log" check_failures) checks)"
else
  bad "--break ret-no-stay" "a ret's staying lanes sent past it went unnoticed: $(grep '^KERNEL' "$B/kernel_ret-no-stay.log")"
fi
# A ret held across its replay (RI-18): retmiss's ret reads a load that
# misses, so OOE issues it on the speculated hit, on stale lanes, and again
# when the data comes. Its check is held and keyed by the pass's active
# lanes, so the replay clears the speculated issue's failure.
#   ret-held-by-lanes: the RCU keys it by the lanes returned, and the
#   speculated pass, returning lane 0 alone, is never cleared
# Run on both RCUs, the stub and the model (RI's 350729e, RI-18): each must
# catch it with the same line.
for impl in stub model; do
  CCV_RCU_IMPL=$impl "$SKEL" --kernel build/oracle/retmiss/oracle.jsonl --break ret-held-by-lanes \
    >"$B/kernel_ret-held-by-lanes-$impl.log" 2>&1
  if grep -q "^CHECK rcu: seq 6 ret pass returns lanes 00000001, oracle 49249249" "$B/kernel_ret-held-by-lanes-$impl.log"; then
    say "--break ret-held-by-lanes ($impl): a replayed ret's pass" "PASS (retmiss seq 6's speculated issue held)"
  else
    bad "--break ret-held-by-lanes ($impl)" "a replayed ret keyed by its returned lanes went unnoticed: $(grep '^KERNEL' "$B/kernel_ret-held-by-lanes-$impl.log")"
  fi
done
# .shared through SPM (TI's rev 230): MIU forms passes of one word a bank,
# SPM serves a bank one pass a cycle, and each CTA slot has its own region;
# and FET parks lanes ccv-sim blocked at a barrier wait (TI-40).
#   spm-one-pass: every lane in one pass, a bank's last word taken for all
#   spm-no-wait: a pass never waits for its banks (spmbank's spm_wait bin)
#   spm-shared-region: every CTA slot given slot 0's region (lnorm1's two CTAs)
#   bar-park-off: no lane parked, so FET picks a group waiting at a barrier
# A bank is a ccv_common_rf_1r1w without byte enables (AR 371): a sub-word
# write reads its word and writes the merge the next cycle, holding the
# bank's read slot and then its write slot (spmrmw: its 16-bit store's
# whole-word pass waits a cycle for the merge's write, spm_rmw_wait).
#   spm-rmw-uncharged: the resolver books a merge as a whole-word write, and
#     SPM's port check finds two writes to a bank in a cycle
#   spm-rmw-no-merge: the merge drops the word's old bytes, and the loads
#     read them back wrong
for kb in spmbank:spm-one-pass spmbank:spm-no-wait lnorm1:spm-shared-region lnorm1:bar-park-off \
          spmrmw:spm-rmw-uncharged spmrmw:spm-rmw-no-merge; do
  k=${kb%%:*}; b=${kb#*:}
  "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --break "$b" --cycles 300000 2>&1 | head -c 2000000 >"$B/kernel_$b.log"
done
# Fanout copies (schema fanout_copies; MA 659, AR-591, TI-948): send() fills
# each copy from its field and take() refuses one that differs. copy-drift
# flips the run's first copy, which its receiver must refuse by name, and
# as the run's first check (vadd's loads cross miu_dcu_req and mlc_dcu_rsp).
"$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break copy-drift --cycles 300000 2>&1 | head -c 2000000 >"$B/kernel_copy-drift.log"
re="^CHECK [a-z_]*: fanout copy [a-z_0-9]*_k[1-9][0-9]* differs from [a-z_0-9]*$"
if grep -m1 '^CHECK' "$B/kernel_copy-drift.log" | grep -qE "$re"; then
  say "--break copy-drift: the receiver refuses a fanout copy unlike its field" "PASS ($(field "$B/kernel_copy-drift.log" check_failures) checks)"
else
  bad "--break copy-drift" "first check: $(grep -m1 '^CHECK' "$B/kernel_copy-drift.log"); $(grep '^KERNEL' "$B/kernel_copy-drift.log")"
fi
ctl() {   # control, what must show in its log
  if grep -q "$2" "$B/kernel_$1.log"; then
    say "--break $1: refused" "PASS ($(field "$B/kernel_$1.log" check_failures) checks)"
  else
    bad "--break $1" "went unnoticed: $(grep '^KERNEL' "$B/kernel_$1.log")"
  fi
}
ctl spm-one-pass "^CHECK miu: seq 4 lane 0 loaded 0000001f, oracle 00000000"
# Matched on its class, not its first line (DI-3): under the DCU model the
# two CTAs' loads swap, so either value may be read first.
ctl spm-shared-region "^CHECK miu: seq [0-9]* lane [0-9]* loaded \(c0340000, oracle 408a0000\|408a0000, oracle c0340000\)"
ctl bar-park-off "^CHECK fet: warp 0 picks 10c6 for lanes ffff0000; ccv-sim issued 10dc for 0000ffff"
ctl spm-rmw-uncharged "^CHECK spm: bank [0-9]*'s write port given twice in cycle"
ctl spm-rmw-no-merge "^CHECK miu: seq 15 lane 0 loaded 0000ab00, oracle 5a5aabd2"
if [ "$(cover "$B/kernel_spm-no-wait.log" spm_wait)" = 0 ]; then
  say "--break spm-no-wait: spmbank's spm_wait bin misses it" "PASS (spm_wait=0)"
else
  bad "--break spm-no-wait" "a pass that never waits still waited: $(grep '^COVER' "$B/kernel_spm-no-wait.log" | grep -o 'spm_wait=[0-9]*')"
fi
# TI-46, form (b) (DA tab rev 96): FET gates its pick on per-warp
# decode-queue credits, so OOE refuses no uop for a per-warp reason; an
# oversize instruction borrows only from full credits; a warp past a
# converged wait fetches at most CCV_P_HELD_AHEAD slots until released.
#   held-over-r: a held warp fetches on past r (transp4: three held warps)
#   borrow-partial: borrow's eight-slot chwidth.multi borrows from partial credits
#   decq_warp_max=4: a per-warp cap under FET's credits, which must be caught as a refusal
#   slots-one: FET reads every ops.json row's slots as ONE (TI-836), which
#     atom's pairs must catch against the crack's count
for kb in transp4:held-over-r borrow:borrow-partial atom:slots-one; do
  k=${kb%%:*}; b=${kb#*:}
  "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --break "$b" --cycles 20000 2>&1 | head -c 2000000 >"$B/kernel_$b.log"
done
CCV_OOE_CONFIG=decq_warp_max=4 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl --cycles 20000 2>&1 |
  head -c 2000000 >"$B/kernel_warp-cap.log"
# With both PF-47 (CCV_LAT_L1_WAKE 13, AR rev 351) and transp4's SFU ops at
# lat_class 4 (OI-145 (3), RI-52), warps 0, 1 and 2 are caught, warp 1 most
# (139 of 246 refusals); warp 0 with PF-47 alone, warp 1 with the SFU class
# alone, warp 3 from RA's rev 95 (LANE 7, SFU 12), warp 2 before.
# On its class (DI-3): any held warp, any count past r.
ctl held-over-r "^CHECK ooe: warp [0-9]* holds [0-9][0-9]* slots past its held wait, over r = 2 (TI-46 (b))"
ctl borrow-partial "^CHECK ooe: warp 0 holds 8 decode-queue slots, over its share outside a borrow (TI-46 (b))"
ctl warp-cap "^CHECK ooe: warp [0-9]*'s uop refused for a per-warp reason"
ctl slots-one "^CHECK fet: ATOM_[A-Z_]*'s slots 1, the crack's 2 (ops.json slots, TI-836)"
# The parked idle mark (FA-30, OA 711; TI-884, OI-450): wait's two timed
# waits park every live lane, so FET marks each all_waiting and final_exit,
# and OOE starts the barrier demotion timer at its retire. demote_barrier=5
# lets the timer fire inside the park, and CCV_RAU_DEMOTE=occmo3 (the
# default, off in this script) lets RAU act on it: the clean run demotes
# both, restores them and ends == ccv-sim.
#   park-idle-unmarked: no mark, no timer, no demotion
#   park-idle-hold: all_waiting alone, the converged hold, which OOE refuses
#     on a timed wait
for b in "" park-idle-unmarked park-idle-hold; do
  CCV_RAU_DEMOTE=occmo3 CCV_OOE_CONFIG=demote_barrier=5 "$SKEL" --kernel build/oracle/wait/oracle.jsonl ${b:+--break $b} \
    --cycles 20000 >"$B/kernel_${b:-park-idle}.log" 2>&1
done
# A restored warp parks again, so fet_park_idle counts 3 here (2 without
# the demotions); the claim is the two demotions.
w=$(ok "$B/kernel_park-idle.log"); d=$(field "$B/kernel_park-idle.log" demote)
n=$(cover "$B/kernel_park-idle.log" fet_park_idle)
if [ -z "$w" ] && [ "$d" = 2 ] && [ "${n:-0}" -ge 2 ]; then
  say "wait, demote_barrier=5: the parked idle mark starts the timer" "PASS (demote=2, fet_park_idle=$n)"
else
  bad "wait, demote_barrier=5: the parked idle mark starts the timer" "${w:-demote=$d, want 2; fet_park_idle=${n:-0}}"
fi
d=$(field "$B/kernel_park-idle-unmarked.log" demote)
if [ "$d" = 0 ]; then
  say "--break park-idle-unmarked: no timer, no demotion" "PASS (demote=0)"
else
  bad "--break park-idle-unmarked" "went unnoticed: demote=$d, want 0"
fi
ctl park-idle-hold "^CHECK ooe: FA-30: warp [0-9]*'s timed wait (serial [67]) carries all_waiting without final_exit"
# A demotion's rewind beat clears held-ahead (OA's revs 265, 270): every
# warp of transp4 demoted at cycle 760, three of them held at the converged
# wait, then restored. held-no-clear keeps it set, and the restored warps,
# whose wait is gone, never fetch again.
for b in "" held-no-clear; do
  CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:760 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl --cycles 20000 \
    ${b:+--break $b} 2>&1 | head -c 2000000 >"$B/kernel_heldrw${b:+-$b}.log"
done
L="$B/kernel_heldrw.log"
if grep -q "finished=1 .*order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0" "$L" &&
   [ "$(cover "$L" demote)" -gt 0 ] && [ "$(cover "$L" restored)" -gt 0 ] && [ "$(cover "$L" bar_ready)" -gt 0 ]; then
  say "transp4, held warps demoted and restored" "PASS ($(cycles "$L"); demote=$(cover "$L" demote))"
else
  bad "transp4 demoted at its barrier" "$(grep '^KERNEL' "$L")"
fi
if grep -q "finished=0" "$B/kernel_heldrw-held-no-clear.log"; then
  say "--break held-no-clear: restored warps never fetch" "PASS (never finishes)"
else
  bad "--break held-no-clear" "held-ahead kept over a demotion went unnoticed: $(grep '^KERNEL' "$B/kernel_heldrw-held-no-clear.log")"
fi
# V-41's partial outcome (OI's 8994b78, rev 210): a branch FET predicts
# taken that only some of its lanes take is a mispredict, and OOE redirects
# the lanes that took it. pred-taken-any (perfect fetch) predicts div's 32
# divergent branches taken; each must redirect and the run match ccv-sim.
#   inject_partial_taken_ok: OOE counts the partial outcome right, the old
#   rule, so no redirect comes and the warp never finishes
DV=build/oracle/div/oracle.jsonl
CCV_FET_PERFECT=1 "$SKEL" --kernel "$DV" --break pred-taken-any >"$B/kernel_pred-taken-any.log" 2>&1
CCV_FET_PERFECT=1 CCV_OOE_CONFIG=inject_partial_taken_ok=1 "$SKEL" --kernel "$DV" --break pred-taken-any \
  --cycles 200000 >"$B/kernel_partial-taken-ok.log" 2>&1
if grep -q "finished=1 .*order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0" "$B/kernel_pred-taken-any.log" &&
   [ "$(cover "$B/kernel_pred-taken-any.log" fet_pred_partial)" = 32 ] &&
   [ "$(cover "$B/kernel_pred-taken-any.log" redirect)" = 32 ]; then
  say "div, FET predicting taken on any lane: V-41 redirects" "PASS (fet_pred_partial=32 redirect=32)"
else
  bad "div under pred-taken-any" "a partially taken prediction was not recovered: $(grep '^KERNEL' "$B/kernel_pred-taken-any.log")"
fi
if grep -q "finished=0" "$B/kernel_partial-taken-ok.log" && [ "$(cover "$B/kernel_partial-taken-ok.log" redirect)" = 0 ]; then
  say "inject_partial_taken_ok: a partial outcome counted right" "PASS (no redirect; never finishes)"
else
  bad "inject_partial_taken_ok" "a partial outcome counted right went unnoticed: $(grep '^KERNEL' "$B/kernel_partial-taken-ok.log")"
fi
# O-81, converged-only chwidth (DA tab rev 91): FET marks a chwidth
# all_waiting only when its group holds every live lane, and OOE faults an
# unmarked one F-WIDTH with the lanes that issued it (divchw: lanes 0-15).
#   chw-mark-always: FET marks divchw's diverged chwidth converged
#   no-chw-mark: FET marks none, so narrowadd's converged ones fault
"$SKEL" --kernel build/oracle/divchw/oracle.jsonl --break chw-mark-always >"$B/kernel_chw-mark-always.log" 2>&1
"$SKEL" --kernel "$NA" --break no-chw-mark >"$B/kernel_no-chw-mark.log" 2>&1
if grep -q "^CHECK cru: warp 0 never faulted; ccv-sim ended it with F-WIDTH at pc 100e" "$B/kernel_chw-mark-always.log"; then
  say "--break chw-mark-always: a diverged chwidth must fault" "PASS ($(field "$B/kernel_chw-mark-always.log" check_failures) checks)"
else
  bad "--break chw-mark-always" "a diverged chwidth marked converged went unnoticed: $(grep '^KERNEL' "$B/kernel_chw-mark-always.log")"
fi
if grep -q "^CHECK cru: warp 0 faults (cause 3 at pc 100c), but ccv-sim ran it to its end" "$B/kernel_no-chw-mark.log"; then
  say "--break no-chw-mark: a converged chwidth must not fault" "PASS ($(field "$B/kernel_no-chw-mark.log" check_failures) checks)"
else
  bad "--break no-chw-mark" "an unmarked converged chwidth went unnoticed: $(grep '^KERNEL' "$B/kernel_no-chw-mark.log")"
fi
"$SKEL" --kernel build/oracle/unal/oracle.jsonl --break one-line >"$B/kernel_one-line.log" 2>&1
# 19 words: the 17 the lanes past the boundary should have stored in line 1,
# and two of the words unal pokes beside its store in line 0, which those
# lanes write over instead (17 before the pokes, AR-19).
if grep -q "^CHECK miu: seq 4 lane 27 loaded 000003e8, oracle 000004c8" "$B/kernel_one-line.log" &&
   [ "$(field "$B/kernel_one-line.log" mem_mismatch)" = 19 ]; then
  say "--break one-line: the lanes past the boundary" "PASS (loads at MIU, 17 stored words and 2 overwritten)"
else
  bad "--break one-line" "a warp access split across lines went unchecked: $(grep '^KERNEL' "$B/kernel_one-line.log")"
fi
# A store that covers its line is written without reading it (full_line:
# vadd, sel, srd and pguard each store one whole line), and a partial one
# merges into the line DCU reads (AR-19). Written blind, unal's two partial
# lines lose the four words it pokes beside the store and never writes.
"$SKEL" --kernel build/oracle/unal/oracle.jsonl --break skip-read-partial >"$B/kernel_skip-read-partial.log" 2>&1
if [ "$(field "$B/kernel_skip-read-partial.log" mem_mismatch)" = 4 ] &&
   [ "$(field "$B/kernel_skip-read-partial.log" check_failures)" = 0 ]; then
  say "--break skip-read-partial: words lost" "PASS (unal's 4 words beside its store)"
else
  bad "--break skip-read-partial" "a partial store written without a read went unnoticed: $(grep '^KERNEL' "$B/kernel_skip-read-partial.log")"
fi
# DCU spec rev 8: write-back, write-allocate with ownership. predswap's
# spills after the first each merge into the line DCU owns (store_hit=15);
# written through to MLC, as before rev 8, none does. slotform's 32 dirty
# lines are evicted by the lines its loads bring in (dcu_evict=32); dropped
# instead of written back, seq 8 reloads them stale and memory differs.
"$SKEL" --kernel build/oracle/predswap/oracle.jsonl --break write-through >"$B/kernel_write-through.log" 2>&1
if [ "$(cover "$B/kernel_write-through.log" store_hit)" = 0 ] &&
   grep -q "finished=1 .*order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0" "$B/kernel_write-through.log"; then
  say "--break write-through: no store merges in DCU" "PASS (predswap's store_hit 15 -> 0, $(field "$B/kernel_write-through.log" cycles) cycles)"
else
  bad "--break write-through" "store_hit not tied to the write-back policy: $(grep '^KERNEL' "$B/kernel_write-through.log")"
fi
# Under 16 MIU -> DCU ids, the pinned timing: with MA-6's 64, seq 8's last
# eight lanes request their line before the eviction drops it, and load it
# fresh (24 stale, the same 32 words lost), so the pin is held where it was set.
CCV_MIU_DCU_IDS=16 "$SKEL" --kernel build/oracle/slotform/oracle.jsonl --break drop-writeback >"$B/kernel_drop-writeback.log" 2>&1
if [ "$(grep -c '^CHECK miu: seq 8 lane' "$B/kernel_drop-writeback.log")" = 32 ] &&
   [ "$(field "$B/kernel_drop-writeback.log" mem_mismatch)" = 32 ]; then
  say "--break drop-writeback: evicted lines lost" "PASS (seq 8's 32 lanes reload stale; 32 words in memory)"
else
  bad "--break drop-writeback" "a dropped writeback went unnoticed: $(grep '^KERNEL' "$B/kernel_drop-writeback.log")"
fi
# MA-5 (AR 345/347): a memop's credit stands for its MIU queue entry and
# returns when its completion leaves (a miss's once its last line is sent, DA
# rev 137, below), 10 a slot; OOE's select waits for one
# (OI, efe09c78). vadd4 holds no store uncommitted and queues no discard,
# so under OA 762's condition (discard_reserve_cond 1, the default) P0 keeps
# no reserve and its ordinary memops fill all 10 (memop_entries_peak=10,
# above). With the reserve kept unconditionally (vadd4@discard_reserve_cond=0)
# they hold 9, OA 752's: only a bulk discard takes the 10th (OI-476, TI-957;
# contend's discard_reserved bin, below, shows the 10th still taken).
# --break memop-credit-on-take returns it as MIU takes the memop, as before:
# vadd4 then holds up to 15 entries on slot 0, and MIU refuses each over 10.
"$SKEL" --kernel build/oracle/vadd4/oracle.jsonl --break memop-credit-on-take >"$B/kernel_memop-credit-on-take.log" 2>&1
if grep -q '^CHECK miu: 11 memops hold queue entries on slot 0, over its 10 credits (MA-5)' "$B/kernel_memop-credit-on-take.log"; then
  say "--break memop-credit-on-take: over 10 entries" "PASS (vadd4, peak $(field "$B/kernel_memop-credit-on-take.log" memop_entries_peak))"
else
  bad "--break memop-credit-on-take" "credits returned on take went unnoticed: $(grep '^KERNEL' "$B/kernel_memop-credit-on-take.log")"
fi
# DA rev 137 (PF-55 option B; MA-50, TI-652), amended by MA-54 (MA rev 313,
# MI-84): a miss's entry and credit free once every line is sent to DCU and
# its last pass is past A2 (memop_entry_at_send, above): a record's at its
# last launch + 2, a non-record miss's at its contract cycle + 1, no sooner.
# --break memop-credit-early gives the credit back at its first pass's
# launch (its first line's send, at least two cycles early), the entry
# still held to its cycle: vadd4's slot 0 then holds more than its 10. A
# credit only a cycle early leaves vadd4 at 10: this check cannot see it.
"$SKEL" --kernel build/oracle/vadd4/oracle.jsonl --break memop-credit-early >"$B/kernel_memop-credit-early.log" 2>&1
if grep -q '^CHECK miu: 11 memops hold queue entries on slot 0, over its 10 credits (MA-5)' "$B/kernel_memop-credit-early.log"; then
  say "--break memop-credit-early: over 10 entries" "PASS (vadd4, peak $(field "$B/kernel_memop-credit-early.log" memop_entries_peak))"
else
  bad "--break memop-credit-early" "a credit returned before its last pass was past A2 went unnoticed: $(grep '^KERNEL' "$B/kernel_memop-credit-early.log")"
fi
# The exact cycle (MA rev 315): the stub's send path witnesses each miss's
# free cycle at its last line's send (expect_free, apart from freeAt), and
# the release is held to it. --break memop-credit-one-early gives every
# miss's credit back one cycle before it, which the check above cannot see
# (vadd4 stays at 10): the witness refuses each, and nothing else fails.
"$SKEL" --kernel build/oracle/vadd4/oracle.jsonl --break memop-credit-one-early >"$B/kernel_memop-credit-one-early.log" 2>&1
n=$(grep -c "^CHECK miu: memop rob tag [0-9]*'s credit returned at cycle [0-9]*, rule says [0-9]* (MA-54)" "$B/kernel_memop-credit-one-early.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_memop-credit-one-early.log" check_failures)" = "$n" ]; then
  say "--break memop-credit-one-early: refused at the cycle" "PASS (vadd4, $n misses)"
else
  bad "--break memop-credit-one-early" "$n refused: $(grep '^KERNEL' "$B/kernel_memop-credit-one-early.log")"
fi
# And OOE's side: inject_no_memop_credit grants a memop on a pipe whose slot
# holds no credit; the send is refused (vadd4, slot 0).
CCV_OOE_CONFIG=inject_no_memop_credit=1 "$SKEL" --kernel build/oracle/vadd4/oracle.jsonl >"$B/kernel_no-memop-credit.log" 2>&1
if grep -q '^CHECK ooe: no credit on ccv_ooe_miu_memop slot 0' "$B/kernel_no-memop-credit.log"; then
  say "inject_no_memop_credit: a send with none refused" "PASS (vadd4, slot 0)"
else
  bad "inject_no_memop_credit" "a memop sent without a credit went unnoticed: $(grep '^KERNEL' "$B/kernel_no-memop-credit.log")"
fi
# AR 436 (MA-40, OA 521; TI-619): an atomic-write (A3) is the one memop sent
# credit-free (schema credit_exempt), into its A1's queue entry, which MIU
# keeps with A1's credit from A1's arrival until the A3 completes, then
# returns one credit on A1's slot. CCV_CREDIT_EXEMPT=1 puts the declared
# exemptions in force for the run: the skeleton's senders send an A3
# credit-free, MIU's stub keeps A1's entry, and the bank's checkers owe an
# A3 no credit. Off (the default, OOE's a3_credit_free off), every A3 spends
# a credit and MIU treats it as any memop, as before: no bin moves. atom,
# atomf and cas are clean both ways, every A3 credit-free and every A1's
# entry held for it under the exemption. Controls (atom, exemptions on):
#   exempt-any         every memop credit-free (i): the sender's badExempt
#   a3-credit-return   MIU returns a credit for an A3 too (ii): the bank's
#                      no_phantom_credit, and the sender's overCredit
#   a1-credit-at-cmpl  MIU returns A1's at A1's completion, then again at
#                      its A3's (iii): the receiver refuses the second
# The checker's own (credit-free at DEPTH legal only if exempt, a credit for
# an exempt message a phantom) are tools/check-if.sh's exempt_* cases.
why=""; got=""
for k in atom atomf cas; do
  for x in 0 1; do
    l="$B/kernel_a3free_${k}_$x.log"
    CCV_CREDIT_EXEMPT=$x "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$l" 2>&1
    aw=$(cover "$l" atomic_write)
    want=$([ "$x" = 1 ] && echo "$aw" || echo 0)
    if [ "$(field "$l" finished)" != 1 ] || [ "$(field "$l" check_failures)" != 0 ] ||
       [ "$(field "$l" violations)" != 0 ] || [ "${aw:-0}" = 0 ] ||
       [ "$(cover "$l" a3_credit_free)" != "$want" ] || [ "$(cover "$l" a1_entry_held)" != "$want" ]; then
      why="$why $k(exempt=$x: $(grep '^KERNEL' "$l" | grep -o 'check_failures=[0-9]*'), a3_credit_free=$(cover "$l" a3_credit_free)/$want)"
    fi
  done
  got="$got $k=$aw"
done
[ -z "$why" ] && say "AR 436: A3 credit-free into A1's kept entry" "PASS (both ways; A3s$got)" ||
  bad "AR 436: A3 credit-free into A1's kept entry" "$why"
why=""
for c in "exempt-any:^CHECK ccv_ooe_miu_memop: slot [0-9]*: [0-9]* credit-free send(s) of a payload its exemption does not cover" \
         "a3-credit-return:CCV no_phantom_credit failed" \
         "a1-credit-at-cmpl:^CHECK ccv_ooe_miu_memop: slot [0-9]*: [0-9]* release(s) past the messages taken"; do
  nm=${c%%:*}; pat=${c#*:}
  CCV_CREDIT_EXEMPT=1 "$SKEL" --kernel build/oracle/atom/oracle.jsonl --break "$nm" >"$B/kernel_$nm.log" 2>&1
  grep -q "$pat" "$B/kernel_$nm.log" || why="$why $nm"
done
[ -z "$why" ] && say "--break exempt-any, a3-credit-return, a1-credit-at-cmpl" "PASS (3 controls caught)" ||
  bad "AR 436's controls" "went unnoticed:$why"
# OOE's own knob (OI's model change 424fe21b): a3_credit_free=1 sends an A3
# credit-free from OOE itself, and puts the exemptions in force for the run.
# Skipped while this tree's OOE model has no such knob; OI flips it.
l="$B/kernel_a3free_knob.log"
# (A subshell, quiet: an OOE without the knob aborts on it.)
( CCV_OOE_CONFIG=a3_credit_free=1 "$SKEL" --kernel build/oracle/atom/oracle.jsonl >"$l" 2>&1 ) 2>/dev/null
if grep -q "^ooe config: no knob 'a3_credit_free'" "$l"; then
  say "OOE's a3_credit_free: A3 credit-free" "SKIP -- this OOE model has no a3_credit_free knob yet (OI)"
elif [ "$(field "$l" check_failures)" = 0 ] && [ "$(field "$l" violations)" = 0 ] &&
     [ "$(field "$l" finished)" = 1 ] && [ "$(cover "$l" a3_credit_free)" = "$(cover "$l" atomic_write)" ]; then
  say "OOE's a3_credit_free: A3 credit-free" "PASS (atom, $(cover "$l" a3_credit_free) A3s)"
else
  bad "OOE's a3_credit_free" "$(grep '^KERNEL' "$l")"
fi
# Memop credits against their own watchdog (AR 349/350). A memop credit is
# held from landing to its MIU queue entry's release (MA-5), and behind the
# stub's in-order queue coremark128's outlived CCV_P_TIMEOUT_BP (8192) with
# four memops in flight (7328 with MA-34's eight), so the channel's is CCV_P_TIMEOUT_MEMOP (40960: CCV_MEMOP_CREDITS x CCV_WARP_LANES
# lines / 16 fills in flight, rounds of CCV_P_TIMEOUT_MEM; AR-410);
# ccv_dec_ooe_uop's, whose credits wait on memop's, derives from it
# (CCV_P_TIMEOUT_UOP, AR 352). The holds come from a stated stress, the
# testbench's memory at CCV_TB_LATENCY=1000 (AR-410, TI-531): at the
# placeholder's 10 cycles coremark128 holds a memop about 1,500 cycles, too
# short for the controls below. coremark128 is run 45000 cycles,
# from a partial oracle (PARTIAL=1, tools/gen-oracle.sh: 10000 records a
# warp, where 45000 cycles retire about 1300 in all). It must raise no
# response_within_n and no CHECK but the operand lines a bounded run's
# flushHeld() reports, and no assertion but quiesced_at_end, the cut-off
# run's, and its longest memop hold must pass 4096, or the control below
# proves nothing (8192 until MA-34's eight memops in flight, DA rev 136,
# drained the stub's queue faster: the hold fell from over 8192 to 7328).
# It guards the watchdogs and those checks only: the unbounded runs AR 350
# asks for (coremark32 and coremark128 to their end) are outside the
# gate. Control: the bank rebuilt with the memop watchdog at
# CCV_P_TIMEOUT_BP / 2 (tools/build-skel.sh, an incremental build) fires.
cb=$B/cm128-bounded; rm -rf "$cb"; mkdir -p "$cb"
cp -r test/bench/coremark128 "$cb/coremark128"
sed -i 's/^MAXSTEPS=.*/MAXSTEPS=40000/' "$cb/coremark128/kernel.cfg"
echo PARTIAL=1 >>"$cb/coremark128/kernel.cfg"
cbl=$B/kernel_cm128-bounded.log
if ! CCV_ORACLE_DIR="$cb/o" tools/gen-oracle.sh "$cb/coremark128" >"$cb/oracle.log" 2>&1; then
  bad "coremark128, 45000 cycles: memop watchdog" "no partial oracle: $(grep -m1 FAIL "$cb/oracle.log")"
else
  # Its stderr apart: the cap's note, unbuffered, can land inside a buffered
  # %Error line and hide its quiesced_at_end (task 118's longer COVER line
  # moved the buffer's edge there). The checks below read stdout's lines.
  # Pinned to the stub MIU (MI-146): the stress is the stub's memop hold;
  # the MIU model's longest is 3752, under the 4096 the control narrows to.
  CCV_MIU_IMPL=stub CCV_TB_LATENCY=1000 "$SKEL" --kernel "$cb/o/coremark128/oracle.jsonl" --cycles 45000 >"$cbl" 2>"$cbl.stderr"
  rwn=$(grep -c 'response_within_n' "$cbl")
  other=$(grep '^CHECK' "$cbl" | grep -vc '^CHECK lane [0-9]*: seq [0-9]* operand ')
  asrt=$(grep '%Error' "$cbl" | grep -vc 'quiesced_at_end')
  mh=$(sed -n 's/^BPAGE ccv_ooe_miu_memop max=\([0-9]*\) .*/\1/p' "$cbl")
  uh=$(sed -n 's/^BPAGE ccv_dec_ooe_uop max=\([0-9]*\) .*/\1/p' "$cbl")
  ret=$(field "$cbl" retired)
  if [ "$rwn" = 0 ] && [ "$other" = 0 ] && [ "$asrt" = 0 ] && [ "$(field "$cbl" finished)" = 0 ] &&
     [ "${ret:-0}" -gt 1000 ] && [ "${mh:-0}" -gt 4096 ]; then
    rm -rf "$B/skel-memop-narrow"; cp -a "$B/skel" "$B/skel-memop-narrow"
    sed -e 's/ccv_prov_pkg::CCV_P_TIMEOUT_MEMOP/(ccv_prov_pkg::CCV_P_TIMEOUT_BP \/ 2)/' \
        -e 's/ccv_prov_pkg::CCV_P_TIMEOUT_UOP/(ccv_prov_pkg::CCV_P_TIMEOUT_BP \/ 4)/' \
      rtl/generated/ccv_common_chk_bank.sv >"$cb/bank-memop-narrow.sv"
    if ! grep -q CCV_P_TIMEOUT_MEMOP rtl/generated/ccv_common_chk_bank.sv ||
       ! grep -q CCV_P_TIMEOUT_UOP rtl/generated/ccv_common_chk_bank.sv; then
      bad "coremark128: memop watchdog control" "the bank names no CCV_P_TIMEOUT_MEMOP or CCV_P_TIMEOUT_UOP to narrow"
    elif ! tools/build-skel.sh "$B/skel-memop-narrow" "$cb/bank-memop-narrow.sv"; then
      bad "coremark128: memop watchdog control" "the narrowed bank does not build ($B/skel-memop-narrow.log)"
    else
      CCV_MIU_IMPL=stub CCV_TB_LATENCY=1000 "$B/skel-memop-narrow/ccv-skel" --kernel "$cb/o/coremark128/oracle.jsonl" --cycles 45000 >"$cb/ctl.log" 2>&1
      # Both narrowed must fire (AR 352 (3)): memop's at 4096, and
      # dec_ooe_uop's, whose credits wait on memop's (CCV_P_TIMEOUT_UOP), at
      # 2048: since MA-34 (eight memops in flight) the run's longest uop hold
      # is 3536, under 4096, so a watchdog there proves nothing; the hold must
      # pass 2048, or this control proves nothing either.
      if ! grep -q 'u_ooe_miu_memop_s[0-9]*.*response_within_n' "$cb/ctl.log"; then
        bad "coremark128: memop watchdog control" "with the memop watchdog at 4096, no response_within_n on ccv_ooe_miu_memop"
      elif [ "${uh:-0}" -le 2048 ]; then
        bad "coremark128: uop watchdog control" "the longest uop hold ${uh:-none} is not over 2048: the narrowed watchdog proves nothing"
      elif ! grep -q 'u_dec_ooe_uop_s[0-9]*.*response_within_n' "$cb/ctl.log"; then
        bad "coremark128: uop watchdog control" "with the uop watchdog at 2048, no response_within_n on ccv_dec_ooe_uop (hold ${uh:-none})"
      else
        say "coremark128, 45000 cycles: memop and uop watchdogs" "PASS (longest holds memop $mh, uop ${uh:-none}, of $(sed -n 's/^BPAGE ccv_ooe_miu_memop .*watchdog=\([0-9]*\).*/\1/p' "$cbl"), at CCV_TB_LATENCY=1000; memop at 4096 and uop at 2048 fire)"
      fi
    fi
    rm -rf "$B/skel-memop-narrow" "$B/skel-memop-narrow.log"
  else
    bad "coremark128, 45000 cycles: memop watchdog" "$rwn response_within_n, $other CHECK not operand, $asrt assertions not quiesced_at_end, finished=$(field "$cbl" finished), retired=$ret, memop hold ${mh:-none} (want 0, 0, 0, 0, >1000, >4096)"
  fi
fi
# The partial oracle stays for the CE-on-a-parked-line line below, which
# removes it.
# DCU marks a line owned only on MLC's grant (ccv_mlc_dcu_rsp.ownership):
# refused it, predswap's first spill (AcquireBlock) and vadd's whole-line
# store (AcquirePerm) each stop at DCU's check.
"$SKEL" --kernel build/oracle/predswap/oracle.jsonl --break deny-ownership >"$B/kernel_deny-ownership.log" 2>&1
"$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break deny-ownership >"$B/kernel_deny-ownership_vadd.log" 2>&1
if grep -q "^CHECK dcu: MLC answered the acquire of line 90000 (req_id [0-9]*) without ownership" "$B/kernel_deny-ownership.log" &&
   grep -q "^CHECK dcu: MLC answered the acquire of line .* without ownership" "$B/kernel_deny-ownership_vadd.log"; then
  say "--break deny-ownership: DCU refuses the line" "PASS (predswap's AcquireBlock, vadd's AcquirePerm)"
else
  bad "--break deny-ownership" "a line taken as owned without MLC's grant: $(grep '^KERNEL' "$B/kernel_deny-ownership.log")"
fi
# O-69's spill space (IS-19): localsp's two warps spill in their own
# frames, 4 MiB apart. MIU forms ctx from the memop's warp_id; taken as 0,
# warp 1's first st.local lands in context 0's frame. local_base is the
# launch block's word at byte 24, which RAU sends on ccv_rau_miu_cta
# (TI-47); taken from the wrong word, 0, every local address misses the space.
"$SKEL" --kernel build/oracle/localsp/oracle.jsonl --break local-no-ctx >"$B/kernel_local-no-ctx.log" 2>&1
"$SKEL" --kernel build/oracle/localsp/oracle.jsonl --break local-base-slot >"$B/kernel_local-base-slot.log" 2>&1
if grep -q "^CHECK miu: seq 6 lane 0 address 11000100, oracle 11400100" "$B/kernel_local-no-ctx.log" &&
   grep -q "^CHECK miu: seq 6 lane 0 address 10000100, oracle 11000100" "$B/kernel_local-base-slot.log"; then
  say "--break local-no-ctx, local-base-slot" "PASS (warp 1 in context 0's frame; local_base from the wrong word)"
else
  bad "--break local-no-ctx, local-base-slot" "a local-form address went unchecked: $(grep '^KERNEL' "$B/kernel_local-no-ctx.log")"
fi
# O-83's private run (option W; DA tab rev 95): privwin's two warps each
# have their own region, 32 * L apart, and a group without lane 0 stores
# through a pointer lane 0 holds one window past the run. priv-no-ctx: R(ctx)
# at context 0, so warp 1's first interleaved store lands in warp 0's region
# (0x31010000 against R(1)'s 0x31210000). priv-lane0: the decision on lane
# 0's rbase, so lanes 16-31's store is ordinary and lands in the run's own
# window, which names logical offsets only: F-ADDR, where ccv-sim ran it.
"$SKEL" --kernel build/oracle/privwin/oracle.jsonl --break priv-no-ctx >"$B/kernel_priv-no-ctx.log" 2>&1
"$SKEL" --kernel build/oracle/privwin/oracle.jsonl --break priv-lane0 >"$B/kernel_priv-lane0.log" 2>&1
if grep -q "^CHECK miu: seq 6 lane 0 address 31010000, oracle 31210000" "$B/kernel_priv-no-ctx.log" &&
   grep -q "^CHECK miu: seq 24 lane 16 address 31000008, oracle 31010140" "$B/kernel_priv-lane0.log" &&
   [ "$(cover "$B/kernel_priv-lane0.log" priv_fault)" = 1 ]; then
  say "--break priv-no-ctx, priv-lane0" "PASS (warp 1 in context 0's region; the decision on lane 0's rbase faults)"
else
  bad "--break priv-no-ctx, priv-lane0" "a private-run address went unchecked: $(grep '^KERNEL' "$B/kernel_priv-lane0.log")"
fi
"$SKEL" --kernel build/oracle/loop/oracle.jsonl --break free-new >"$B/kernel_free-new.log" 2>&1
# The first wrong read follows when OOE's free lists refill: since OI's
# FreeVec alignment (OI-70, OI-71), seq 204's R3; since FET's decode-queue
# credits (TI-46 (b)) pace the warp, seq 203's R4; since the two-step refill
# (fl_two_step, OI-105), seq 204's R3 again; since the interface flops'
# bases (CCV_LAT_LANE 8, CCV_LAT_SFU 13: AR's rev 287), seq 379's R4; with
# the flop as the issue and data crossings' bnd_rx (AR's revs 300, 301), seq 384's R3;
# with ccv_lane_rcu_res's end at RCU zero-cycle (RA's rev 95: CCV_LAT_LANE 7,
# CCV_LAT_SFU 12), seq 379's R4 again; with ooe_rcu_issue's end at RCU
# zero-cycle (RA-43), seq 204's R3; with the testbench at 20+-5 cycles
# (DA rev 132, AR 412), lane 1's seq 206 R1.
if grep -q "^CHECK lane 1: seq 206 operand 1 (R1) 00000032, oracle 00000001" "$B/kernel_free-new.log" &&
   [ "$(field "$B/kernel_free-new.log" gpr_mismatch)" -gt 0 ]; then
  say "--break free-new: a live register reallocated" "PASS (seq 206, its source reallocated)"
else
  bad "--break free-new" "freeing the wrong register went unnoticed: $(grep '^KERNEL' "$B/kernel_free-new.log")"
fi
"$SKEL" --kernel "$K" --break corrupt-group-mask >"$B/kernel_corrupt-group-mask.log" 2>&1
if grep -q "^CHECK lane 31: seq 5 pred_bit is not issue mask AND guard" "$B/kernel_corrupt-group-mask.log" &&
   [ "$(field "$B/kernel_corrupt-group-mask.log" check_failures)" = 1 ]; then
  say "--break corrupt-group-mask: lane 31 refuses it" "PASS (A-69)"
else
  bad "--break corrupt-group-mask" "a wrong group mask went unnoticed: $(grep '^KERNEL' "$B/kernel_corrupt-group-mask.log")"
fi
"$SKEL" --kernel build/oracle/loop/oracle.jsonl --break stale-epoch >"$B/kernel_stale-epoch.log" 2>&1
if [ "$(cover "$B/kernel_stale-epoch.log" epoch_drop)" = 1 ] &&
   [ "$(field "$B/kernel_stale-epoch.log" order)" = bad ] &&
   [ "$(field "$B/kernel_stale-epoch.log" retired)" = 406 ]; then
  say "--break stale-epoch: OOE drops the uop" "PASS (A-70; 406 of 407 retire)"
else
  bad "--break stale-epoch" "a stale-epoch uop was not dropped: $(grep -E '^(KERNEL|COVER)' "$B/kernel_stale-epoch.log" | xargs)"
fi

# Divergence (IS-17 (b)): FET picks every group itself, min-PC and O-60's
# fairness rule at CCV_FAIR_N, and ccv-sim's record checks each pick. div's
# loop sends its leavers a lane at a time to a waiting group, which the rule
# picks once at seq 82: FET without the rule, or with N + 1, picks the loop
# again there. split-swap sends a redirect's taken lanes down the fall-through
# and the rest to the target, which the first split (seq 6) shows.
for b in fair-off fair-late; do
  "$SKEL" --kernel build/oracle/div/oracle.jsonl --break $b >"$B/kernel_$b.log" 2>&1
  if grep -q "^CHECK fet: warp 0 picks 102e for lanes fffe0000; ccv-sim issued 103a for 0001ffff (seq 82)" "$B/kernel_$b.log" &&
     [ "$(field "$B/kernel_$b.log" check_failures)" = 1 ]; then
    say "--break $b: FET skips the fair pick (div)" "PASS (seq 82)"
  else
    bad "--break $b" "a pick without O-60's rule went unnoticed: $(grep '^KERNEL' "$B/kernel_$b.log")"
  fi
done
"$SKEL" --kernel build/oracle/div/oracle.jsonl --break split-swap >"$B/kernel_split-swap.log" 2>&1
if grep -q "^CHECK fet: warp 0 picks 1014 for lanes 0000ffff; ccv-sim issued 1014 for ffff0000 (seq 6)" "$B/kernel_split-swap.log"; then
  say "--break split-swap: the halves go the wrong way (div)" "PASS ($(field "$B/kernel_split-swap.log" check_failures) picks refused)"
else
  bad "--break split-swap" "a split the wrong way went unnoticed: $(grep '^KERNEL' "$B/kernel_split-swap.log")"
fi
# The final exit (OA's rev 170, TI-27): OOE ends a warp when the exit FET
# marked final retires. Marked one exit early, at div's first partial exit,
# the warp ends with lanes still live, RAU frees its slot, and the rest of
# its uops find no slot.
"$SKEL" --kernel build/oracle/div/oracle.jsonl --break early-mark >"$B/kernel_early-mark.log" 2>&1
if grep -q "^CHECK ooe: uop for warp 0, which holds no tier-1 slot" "$B/kernel_early-mark.log" &&
   [ "$(field "$B/kernel_early-mark.log" finished)" = 0 ]; then
  say "--break early-mark: the warp ends with lanes live" "PASS (div, $(field "$B/kernel_early-mark.log" retired) of 144 retire)"
else
  bad "--break early-mark" "an early final exit went unnoticed: $(grep '^KERNEL' "$B/kernel_early-mark.log")"
fi
# RAU's launch mask is per warp (AR's rev 134): divtail2's warp 1 has lanes
# 0-19. Given the CTA's first warp's lanes, FET picks lanes 20-31 at its
# first instruction, which ccv-sim never issued.
"$SKEL" --kernel build/oracle/divtail2/oracle.jsonl --break whole-cta-mask >"$B/kernel_whole-cta-mask.log" 2>&1
if grep -q "^CHECK fet: warp 1 picks 1000 for lanes ffffffff; ccv-sim issued 1000 for 000fffff (seq 0)" "$B/kernel_whole-cta-mask.log"; then
  say "--break whole-cta-mask: warp 1 takes 32 lanes" "PASS (divtail2)"
else
  bad "--break whole-cta-mask" "a mask not per warp went unnoticed: $(grep '^KERNEL' "$B/kernel_whole-cta-mask.log")"
fi
# FET's model picks its own groups (FET F15 (19)-(20), TI-881): it splits
# what ccv-sim issued as one record and may merge lanes ccv-sim issued apart
# at one PC. The host keeps a record cursor per lane and names each uop by
# its PC, its mask and each lane's own next record; every lane's record must
# hold the uop's word (b: bin fet_merge where they span records), each
# lane's results and retire order are its own record's (c), and a
# grouping-dependent result, from a group or an order other than ccv-sim's,
# that differs stops the run with bin fet_group_dependent (d): STOP, neither
# a pass nor a FET failure. The divergent kernels under FET's model, each
# a PASS or a STOP; spinwait's flag, which lane 1 sets with no barrier, is
# read in FET's order (d).
#   fet-merge-word (div): each uop's highest lane's record held to the word
#     with a byte flipped, as a merged uop's lanes at another word: refused
#   fet-group-blind (spinwait): the host does not see the grouping, and the
#     cross-lane read fails as a check where the clean run stopped
FMK="div divtail divtail2 spinwait callret retmiss pmovdiv lnorm1 ropediv"
fm_pass=0; fm_stop=""; fm_bad=""
for k in $FMK; do
  log="$B/kernel_${k}_fetmodel.log"
  CCV_FET_IMPL=model "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$log" 2>&1
  if g=$(gstop "$log"); [ -n "$g" ]; then
    [ "$(cover "$log" fet_group_dependent)" = 1 ] || fm_bad="$fm_bad $k(FETGROUP without its bin)"
    fm_stop="$fm_stop $k(${g%% what=*})"
  elif w=$(ok "$log"); [ -z "$w" ]; then
    fm_pass=$((fm_pass + 1))
  else
    fm_bad="$fm_bad $k($w)"
  fi
done
if [ -z "$fm_bad" ]; then
  say "FET model, per-lane identity (TI-881)" "PASS ($fm_pass pass${fm_stop:+; STOP fet_group_dependent:$fm_stop})"
else
  bad "FET model, per-lane identity (TI-881)" "${fm_bad# }"
fi
CCV_FET_IMPL=model "$SKEL" --kernel build/oracle/div/oracle.jsonl --break fet-merge-word >"$B/kernel_fet-merge-word.log" 2>&1
n=$(grep -c "^CHECK fet: warp 0's uop at [0-9a-f]* for lanes [0-9a-f]* decodes from seq [0-9]* (.*), but lanes of it are at seq [0-9]*, whose word differs (TI-881 (b))" "$B/kernel_fet-merge-word.log")
if [ "$n" -gt 0 ]; then
  say "--break fet-merge-word: a lane's word refused" "PASS (div, FET model: $n uops)"
else
  bad "--break fet-merge-word" "a uop whose lanes' words differ went unnoticed: $(grep '^KERNEL' "$B/kernel_fet-merge-word.log")"
fi
if [ -n "$(gstop "$B/kernel_spinwait_fetmodel.log")" ]; then
  CCV_FET_IMPL=model "$SKEL" --kernel build/oracle/spinwait/oracle.jsonl --break fet-group-blind >"$B/kernel_fet-group-blind.log" 2>&1
  if [ -z "$(gstop "$B/kernel_fet-group-blind.log")" ] &&
     grep -q "^CHECK miu: seq [0-9]* lane [0-9]* loaded [0-9a-f]*, oracle [0-9a-f]*" "$B/kernel_fet-group-blind.log"; then
    say "--break fet-group-blind: the read fails instead" "PASS (spinwait, FET model)"
  else
    bad "--break fet-group-blind" "the cross-lane read neither stopped nor failed: $(grep '^KERNEL' "$B/kernel_fet-group-blind.log")"
  fi
else
  say "--break fet-group-blind" "n/a (spinwait did not stop under FET's model)"
fi
# A barrier orders a cross-lane read (FA rev 196): a difference there is a
# FAIL, never a STOP. xlane-ordered-corrupt (lnorm1, whose tree reduction
# reads across bar.sync with FET's order departed from ccv-sim's): the first
# such read's value made to differ fails as MIU's check, with no FETGROUP.
CCV_FET_IMPL=model "$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl --break xlane-ordered-corrupt >"$B/kernel_xlane-ordered-corrupt.log" 2>&1
if grep -q "^XLANE .*(FET's order has left ccv-sim's)" "$B/kernel_xlane-ordered-corrupt.log" &&
   grep -q "^CHECK miu: seq [0-9]* lane [0-9]* loaded [0-9a-f]*, oracle [0-9a-f]*" "$B/kernel_xlane-ordered-corrupt.log" &&
   [ -z "$(gstop "$B/kernel_xlane-ordered-corrupt.log")" ]; then
  say "--break xlane-ordered-corrupt: FAIL, not STOP" "PASS (lnorm1, FET model: $(sed -n 's/^XLANE //p' "$B/kernel_xlane-ordered-corrupt.log" | sed 's/ (FET.*//'))"
else
  bad "--break xlane-ordered-corrupt" "a barrier-ordered read's difference was not a failure: $(grep -E '^(FETGROUP|KERNEL)' "$B/kernel_xlane-ordered-corrupt.log" | xargs)"
fi
# F-RO (AR's responses TI-26): MIU refuses a store any byte of which lies in
# the CTA's .const range or the launch window, and the fault reaches CRU,
# held there to ccv-sim's cause, pc, lanes and address; the ro* kernels above
# pass only so, with nothing written. Without MIU's check, roconst's 32
# stores land and the warp never faults.
"$SKEL" --kernel build/oracle/roconst/oracle.jsonl --break no-ro >"$B/kernel_no-ro.log" 2>&1
if grep -q "^CHECK cru: warp 0 never faulted; ccv-sim ended it with F-RO at pc 100e" "$B/kernel_no-ro.log" &&
   [ "$(field "$B/kernel_no-ro.log" mem_mismatch)" = 32 ]; then
  say "--break no-ro: the stores land, no fault" "PASS (roconst: 32 words)"
else
  bad "--break no-ro" "a store into .const went unrefused: $(grep '^KERNEL' "$B/kernel_no-ro.log")"
fi
# A fault's completion leads with lead_fault (OI-125; AR's rev 314), and
# OOE's fault capture gates on it. lead-fault-drop never sets it: roconst's
# F-RO completion goes unled, which OOE's equality refuses.
"$SKEL" --kernel build/oracle/roconst/oracle.jsonl --break lead-fault-drop >"$B/kernel_lead-fault-drop.log" 2>&1
n=$(grep -c "^CHECK ooe: rob tag [0-9]* completion's lead_fault 0 is not its status 1 == fault" "$B/kernel_lead-fault-drop.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_lead-fault-drop.log" check_failures)" = "$n" ]; then
  say "--break lead-fault-drop: OOE refuses a fault with no lead" "PASS ($n faults)"
else
  bad "--break lead-fault-drop" "$n refused: $(grep '^KERNEL' "$B/kernel_lead-fault-drop.log")"
fi
# AR 362: ccv_miu_dcu_req's set index leads the PA by a cycle, a copy of
# its bits (its low bits are the bank, AR 364). dcu-set-lead sends a wrong one
# on every lookup; DCU must refuse each by name, and nothing else.
"$SKEL" --kernel build/oracle/hit/oracle.jsonl --break dcu-set-lead >"$B/kernel_dcu-set-lead.log" 2>&1
n=$(grep -c "^CHECK dcu: slot [0-9]* req_id [0-9]* lead_set_index " "$B/kernel_dcu-set-lead.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_dcu-set-lead.log" check_failures)" = "$n" ] &&
   [ "$(field "$B/kernel_dcu-set-lead.log" dcu_lookups)" = "$n" ]; then
  say "--break dcu-set-lead: DCU refuses each wrong lead" "PASS ($n lookups)"
else
  bad "--break dcu-set-lead" "$n refused: $(grep '^KERNEL' "$B/kernel_dcu-set-lead.log")"
fi
# MA-52 (A), DI-89, AR rev 455: ccv_dcu_miu_rsp's req_id leads the payload by
# a cycle as lead_req_id, a copy of its req_id. dcu-lead-req-id sends req_id ^ 1
# on every response; the MIU stub must refuse each by name, and nothing else.
"$SKEL" --kernel build/oracle/hit/oracle.jsonl --break dcu-lead-req-id >"$B/kernel_dcu-lead-req-id.log" 2>&1
n=$(grep -c "^CHECK miu: slot [0-9]* response req_id [0-9]* has lead_req_id " "$B/kernel_dcu-lead-req-id.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_dcu-lead-req-id.log" check_failures)" = "$n" ]; then
  say "--break dcu-lead-req-id: MIU refuses each wrong response lead" "PASS ($n responses)"
else
  bad "--break dcu-lead-req-id" "$n refused: $(grep '^KERNEL' "$B/kernel_dcu-lead-req-id.log")"
fi
# MA-30, AR 405 (3): ccv_miu_dcu_req's pa_fold is the lookup's PA folded by
# the one function both sides share (paFold); miu-fold-flip flips its low bit
# on every lookup, under the stub MIU and the MIU model, and the DCU stub
# must refuse each by name, and nothing else.
for m in stub model; do
  l="$B/kernel_miu-fold-flip_$m.log"
  CCV_MIU_IMPL=$m CCV_DCU_IMPL=stub "$SKEL" --kernel build/oracle/hit/oracle.jsonl --break miu-fold-flip >"$l" 2>&1
  n=$(grep -c "^CHECK dcu: slot [0-9]* req_id [0-9]* pa_fold " "$l")
  if [ "$n" -gt 0 ] && [ "$(field "$l" check_failures)" = "$n" ] &&
     [ "$(field "$l" dcu_lookups)" = "$n" ]; then
    say "--break miu-fold-flip, $m MIU: DCU refuses each wrong fold" "PASS ($n lookups)"
  else
    bad "--break miu-fold-flip, $m MIU" "$n refused: $(grep '^KERNEL' "$l")"
  fi
done
# F-ADDR (O-75; CP-34's kernels): a .global address is the exact sum, and
# one outside [0, 2^48) faults. Taken modulo 2^48, addrhigh's lanes 16-31
# store at the bottom of memory and lanes 0-15 land too, and addrneg's load
# reads 2^48 - 4: neither warp faults.
"$SKEL" --kernel build/oracle/addrhigh/oracle.jsonl --break addr-wrap >"$B/kernel_addr-wrap.log" 2>&1
"$SKEL" --kernel build/oracle/addrneg/oracle.jsonl --break addr-wrap >"$B/kernel_addr-wrap2.log" 2>&1
if grep -q "^CHECK cru: warp 0 never faulted; ccv-sim ended it with F-ADDR at pc 1016" "$B/kernel_addr-wrap.log" &&
   grep -q "^CHECK cru: warp 0 never faulted; ccv-sim ended it with F-ADDR at pc 1004" "$B/kernel_addr-wrap2.log"; then
  say "--break addr-wrap: a wrapped .global address" "PASS (addrhigh, addrneg)"
else
  bad "--break addr-wrap" "a .global address past 2^48 went unrefused"
fi
# The launch-slot form (TI-31): the window is the word at the CTA's launch
# block + 32 + 8 x arg_slot, which MIU reads into its table on first use.
# Taken as zero, or from base_per_lane (don't-care for the form), every lane
# of slotform's first load reads window 0.
for b in no-window-fill window-from-base; do
  "$SKEL" --kernel build/oracle/slotform/oracle.jsonl --break $b >"$B/kernel_$b.log" 2>&1
  if grep -q "^CHECK miu: seq 1 lane 0 address 0, oracle 30000" "$B/kernel_$b.log" &&
     [ "$(field "$B/kernel_$b.log" mem_mismatch)" = 64 ]; then
    say "--break $b: the slot's window is lost" "PASS (slotform: window 0, 64 words)"
  else
    bad "--break $b" "a launch-slot memop's window went unchecked: $(grep '^KERNEL' "$B/kernel_$b.log")"
  fi
done
# The base is per lane (TI-32): slotform's R6 is a window per lane, as an
# O-30 frame pointer is. Lane 0's base on every lane puts lanes 1-31's
# store and load in lane 0's window.
"$SKEL" --kernel build/oracle/slotform/oracle.jsonl --break scalar-base >"$B/kernel_scalar-base.log" 2>&1
if grep -q "^CHECK miu: seq 7 lane 1 address 5ffffc, oracle 60fffc" "$B/kernel_scalar-base.log" &&
   [ "$(field "$B/kernel_scalar-base.log" mem_mismatch)" = 32 ]; then
  say "--break scalar-base: lanes 1-31 in lane 0's window" "PASS (slotform: 32 words)"
else
  bad "--break scalar-base" "a per-lane base went unchecked: $(grep '^KERNEL' "$B/kernel_scalar-base.log")"
fi
# srd #2 (O-64): %lanectx is (hardware warp context << 5) | lane. OOE
# substitutes the context, the lane ORs its index; lanectx's warp 1 reads
# 32-63. With srd #2's imm_kind sent as a literal, OOE substitutes nothing,
# and 48 of the 64 lanes refuse the value (the 16 whose index already holds
# bit 1 of the literal 2 compute it by chance in warp 0).
"$SKEL" --kernel build/oracle/lanectx/oracle.jsonl --break lanectx-literal >"$B/kernel_lanectx-literal.log" 2>&1
if grep -q "^CHECK lane 0: seq 0 srd 2, oracle 32" "$B/kernel_lanectx-literal.log" &&
   [ "$(grep -c "^CHECK lane [0-9]*: seq 0 srd " "$B/kernel_lanectx-literal.log")" = 48 ]; then
  say "--break lanectx-literal: no context substituted" "PASS (lanectx: 48 lanes refuse)"
else
  bad "--break lanectx-literal" "srd #2's substitution went unchecked: $(grep '^KERNEL' "$B/kernel_lanectx-literal.log")"
fi
# srd #2 names the hardware context, not the warp's index in its CTA: over
# lanectx2's two one-warp CTAs those differ for CTA 1 (ccv-sim -context,
# TI-35). Taken as srd #0, CTA 1's 32 lanes read 0-31 and refuse.
"$SKEL" --kernel build/oracle/lanectx2/oracle.jsonl --break lanectx-as-ctatid >"$B/kernel_lanectx-as-ctatid.log" 2>&1
if grep -q "^CHECK lane 0: seq 0 srd 0, oracle 32" "$B/kernel_lanectx-as-ctatid.log" &&
   [ "$(grep -c "^CHECK lane [0-9]*: seq 0 srd " "$B/kernel_lanectx-as-ctatid.log")" = 32 ]; then
  say "--break lanectx-as-ctatid: srd #2 read as #0" "PASS (lanectx2: CTA 1's 32 lanes refuse)"
else
  bad "--break lanectx-as-ctatid" "srd #2's context went unchecked: $(grep '^KERNEL' "$B/kernel_lanectx-as-ctatid.log")"
fi
# And each oracle run must name the context RAU gives its warp: lanectx2's
# CTA 1 run again with ccv-sim -context 0, as before TI-35, is refused at
# load, before a cycle runs.
mkdir -p "$B/ctx0" && cp build/oracle/lanectx2/oracle.jsonl "$B/ctx0/oracle.jsonl" &&
"$(tools/fetch-compiler.sh)/release/bin/ccv-sim" build/oracle/lanectx2/kernel.bin -ctaid 1 -context 0 \
  -oracle "$B/ctx0/oracle.1.jsonl" >/dev/null 2>&1
"$SKEL" --kernel "$B/ctx0/oracle.jsonl" >"$B/kernel_ctx0.log" 2>&1
if grep -q "oracle.1.jsonl: ccv-sim ran it as context 0, but RAU gives it warp_id 1" "$B/kernel_ctx0.log"; then
  say "an oracle run of another context: refused" "PASS (lanectx2's CTA 1 at -context 0)"
else
  bad "an oracle run of another context" "loaded: $(tail -1 "$B/kernel_ctx0.log")"
fi
# Predicate transfers (TI-36; ISA O-19, O-62, O-63). predlane: lanes 16-31
# store P1 with rbase 9 + lane, non-uniform, and the address is lane 0's,
# window 9, though lane 0 is inactive (O-62); the lowest active lane's base
# puts them in window 25. The store merges only their bits (O-63): written
# whole, lanes 0-15's land too. Its last store writes P1, clear in lanes
# 16-31, over poked ones: as a guard, P1 would keep memory's ones there.
# predmerge (CP's): lanes 0-15 reload P1 from a zero word and store it. The
# reload writes only their bits, and its copy, a predicate-only one that
# names no GPR (the zero register, TI-37), keeps lanes 16-31's. Without the
# copy, or with the reload written whole, P1 loses lanes 16-31's ones.
for b in drop-pred-copy ldpred-whole-word; do
  "$SKEL" --kernel build/oracle/predmerge/oracle.jsonl --break $b >"$B/kernel_$b.log" 2>&1
  if grep -q "^CHECK miu: seq 6 P1's word 00000000, oracle ffff0000" "$B/kernel_$b.log" &&
     [ "$(field "$B/kernel_$b.log" pred_mismatch)" = 1 ]; then
    say "--break $b: P1 loses lanes 16-31" "PASS (predmerge)"
  else
    bad "--break $b" "ld.pred's lane enable went unchecked: $(grep '^KERNEL' "$B/kernel_$b.log")"
  fi
done
"$SKEL" --kernel build/oracle/predlane/oracle.jsonl --break stpred-whole-word >"$B/kernel_stpred-whole-word.log" 2>&1
if grep -q "^CHECK miu: seq 6 P1 merged ffffffff into 90010, oracle ffff0000" "$B/kernel_stpred-whole-word.log"; then
  say "--break stpred-whole-word: lanes 0-15 stored" "PASS (predlane: 0x90010)"
else
  bad "--break stpred-whole-word" "st.pred's merge went unchecked: $(grep '^KERNEL' "$B/kernel_stpred-whole-word.log")"
fi
"$SKEL" --kernel build/oracle/predlane/oracle.jsonl --break xfer-low-lane >"$B/kernel_xfer-low-lane.log" 2>&1
if grep -q "^CHECK miu: seq 6 uop 0 address 190010, oracle 90010" "$B/kernel_xfer-low-lane.log"; then
  say "--break xfer-low-lane: the lowest active lane's base" "PASS (predlane: window 25)"
else
  bad "--break xfer-low-lane" "a predicate transfer's lane 0 address went unchecked: $(grep '^KERNEL' "$B/kernel_xfer-low-lane.log")"
fi
"$SKEL" --kernel build/oracle/predlane/oracle.jsonl --break pdata-guard >"$B/kernel_pdata-guard.log" 2>&1
if grep -q "^CHECK miu: seq 8 P1 merged ffffffff into 90030, oracle 0000ffff" "$B/kernel_pdata-guard.log"; then
  say "--break pdata-guard: st.pred's predicate as a guard" "PASS (predlane)"
else
  bad "--break pdata-guard" "st.pred's data predicate was taken as a guard unnoticed: $(grep '^KERNEL' "$B/kernel_pdata-guard.log")"
fi
# A demotion between a cracked instruction's uops (AR's response TI-36):
# at cycle 59 (57 before the interface flops' bases, AR's rev 287; 58 with
# them; 59 with RCU's flopped ends as bnd_rx, AR's revs 300, 301; 58 with
# ccv_lane_rcu_res's end at RCU zero-cycle, RA's rev 95; 59 with OOE's C9h,
# OA's rev 372, TI's response OI-123; 58 with ooe_rcu_issue's end at RCU
# zero-cycle, RA-43; 72 with the testbench at 20+-5, DA rev 132; 74 with
# the C++ blocks held CCV_RST_LAT = 2 cycles past rst_n, AR 598 (a)) predswap's first st.pred has retired its first uop and not
# its second, and the warp resumes at the instruction, running its first
# uop again, which both transfers allow. Resumed past it, the second uop is
# lost. The cycle comes from a sweep of CCV_RAU_DEMOTE=at:<cycle>: if timing
# moves it, crack_split falls to 0 here and the cycle is swept again.
CCV_RAU_DEMOTE=at:74 "$SKEL" --kernel build/oracle/predswap/oracle.jsonl >"$B/kernel_predswap_at74.log" 2>&1
if [ "$(cover "$B/kernel_predswap_at74.log" crack_split)" = 1 ] &&
   grep -q "finished=1 .*order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0" "$B/kernel_predswap_at74.log"; then
  say "predswap demoted between a st.pred's uops" "PASS (at:74, it resumes at the instruction)"
else
  bad "predswap demoted between a st.pred's uops" "$(grep '^KERNEL' "$B/kernel_predswap_at74.log"); crack_split=$(cover "$B/kernel_predswap_at74.log" crack_split)"
fi
CCV_RAU_DEMOTE=at:74 "$SKEL" --kernel build/oracle/predswap/oracle.jsonl --break resume-mid >"$B/kernel_resume-mid.log" 2>&1
if grep -q "^CHECK fet: restored warp 0 lane 0 at 1014, but it resumes at 1018" "$B/kernel_resume-mid.log"; then
  say "--break resume-mid: past the split instruction" "PASS (predswap at:74)"
else
  bad "--break resume-mid" "a mid-instruction resume went unchecked: $(grep '^KERNEL' "$B/kernel_resume-mid.log")"
fi
# Each memop names its warp's CTA slot (TI-34): RAU sends it on the alloc,
# and OOE holds it per tier-1 slot and stamps it. Every memop zeroed, as
# before TI-34, and MIU refuses vadd4's warps 1-3, 8 memops each.
"$SKEL" --kernel build/oracle/vadd4/oracle.jsonl --break zero-cta-slot >"$B/kernel_zero-cta-slot.log" 2>&1
if [ "$(grep -c "^CHECK miu: rob tag [0-9]* (warp [123]) names CTA slot 0; RAU gave it [123]" "$B/kernel_zero-cta-slot.log")" = 24 ] &&
   [ "$(field "$B/kernel_zero-cta-slot.log" check_failures)" = 24 ]; then
  say "--break zero-cta-slot: warps 1-3 name slot 0" "PASS (vadd4: 24 memops refused)"
else
  bad "--break zero-cta-slot" "a memop's CTA slot went unchecked: $(grep '^KERNEL' "$B/kernel_zero-cta-slot.log")"
fi
# The kill (V-24): a fatal fault kills the context. RAU broadcasts the mask
# of every valid warp context with an epoch, and waits for the eight owners'
# acks at that epoch; rokill's CTAs 1-3, mid-loop, are stopped by it. Without
# the kill the faulted warp is never killed; with MIU's ack withheld, or
# FET's at the epoch before, the kill never completes.
for b in no-kill withheld-ack stale-ack; do
  "$SKEL" --kernel build/oracle/rokill/oracle.jsonl --break $b >"$B/kernel_$b.log" 2>&1
  case $b in
    no-kill)      want="rau: warp 0 faulted and was never killed" ;;
    withheld-ack) want="rau: the kill never completed: no ack at its epoch from miu" ;;
    stale-ack)    want="rau: the kill never completed: no ack at its epoch from fet" ;;
  esac
  if grep -q "^CHECK $want" "$B/kernel_$b.log" && [ "$(field "$B/kernel_$b.log" finished)" = 0 ]; then
    say "--break $b: the run never ends (rokill)" "PASS"
  else
    bad "--break $b" "the kill's failure went unnoticed: $(grep '^KERNEL' "$B/kernel_$b.log")"
  fi
done
# The host launch path (Q-50; WA-27, AR 479; task 118): CRU's full cfg after
# reset, then the kernel's grid as nine beats; RAU stages it, accepts it,
# zeroes the whole SPM before its first admission and each CTA's region at
# its free, after the drain wait, and sends done once nothing of the grid is
# left. vadd4's four CTAs free together, so SPM holds two zeros at once.
# Controls: RAU takes a grid beat a cycle after it lands (rau-hold-grid; its
# end promises credit on receipt, held at landing), and SPM answers the
# newest zero first (spm-zero-order), which RAU refuses (WA-27 (7)).
L="$B/kernel_vadd4.log"
"$SKEL" --kernel build/oracle/vadd4/oracle.jsonl >"$L" 2>&1
unused=$(grep '^UNUSED' "$L")
miss=""
for ch in ccv_cru_rau_cfg ccv_cru_rau_grid ccv_rau_cru_grid_evt ccv_rau_spm_zero ccv_spm_rau_zero_done ccv_miu_rau_drain; do
  grep -qw "$ch" <<<"$unused" && miss="$miss $ch"
done
if [ -z "$miss" ] && [ "$(cover "$L" grid_done)" = 1 ] && [ "$(cover "$L" zero_queued_2)" -gt 0 ] &&
   grep -q "finished=1 .*order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 .*cor_late=0" "$L"; then
  say "vadd4: grid launched, zeroed and done" "PASS (grid_done=1, zero_queued_2=$(cover "$L" zero_queued_2), $(cycles "$L"))"
else
  bad "vadd4: grid launched, zeroed and done" "unused:${miss:- none}; grid_done=$(cover "$L" grid_done) zero_queued_2=$(cover "$L" zero_queued_2); $(grep '^KERNEL' "$L")"
fi
"$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break rau-hold-grid >"$B/kernel_rau-hold-grid.log" 2>&1
n=$(field "$B/kernel_rau-hold-grid.log" cor_late)
if grep -q "^CHECK ccv_cru_rau_grid: credit on receipt, slot 0" "$B/kernel_rau-hold-grid.log" && [ "${n:-0}" -gt 0 ]; then
  say "--break rau-hold-grid: a beat taken late" "PASS (vadd, cor_late=$n)"
else
  bad "--break rau-hold-grid" "a grid beat taken a cycle after it landed went unnoticed (cor_late=${n:-none})"
fi
"$SKEL" --kernel build/oracle/vadd4/oracle.jsonl --break spm-zero-order >"$B/kernel_spm-zero-order.log" 2>&1
n=$(grep -c "^CHECK rau: zero_done for SPM byte [0-9a-f]*, but the zero FIFO's head is byte" "$B/kernel_spm-zero-order.log")
if [ "$n" -gt 0 ]; then
  say "--break spm-zero-order: dones out of order" "PASS (vadd4, $n refused)"
else
  bad "--break spm-zero-order" "SPM's zero dones out of send order went unrefused: $(grep '^KERNEL' "$B/kernel_spm-zero-order.log")"
fi
# The RAU hook (makeRau; task 118, WA-26 (3)): CCV_RAU_IMPL=stub is the
# default's stub, and =model, with no sim/rau/ file in blocks.list yet,
# stops the run with its reason instead of running the stub in its place.
CCV_RAU_IMPL=stub "$SKEL" --kernel build/oracle/vadd4/oracle.jsonl >"$B/kernel_rau-impl-stub.log" 2>&1
CCV_RAU_IMPL=model "$SKEL" --kernel build/oracle/vadd4/oracle.jsonl >"$B/kernel_rau-impl-model.log" 2>&1
st=$?
if ! grep -q '^sim/rau/' sim/skel/blocks.list; then
  if [ "$(grep '^KERNEL' "$B/kernel_rau-impl-stub.log")" = "$(grep '^KERNEL' "$B/kernel_vadd4.log")" ] && [ $st != 0 ] &&
     grep -q "^CCV_RAU_IMPL=model: no RAU model is linked" "$B/kernel_rau-impl-model.log"; then
    say "CCV_RAU_IMPL: stub the default, no model yet" "PASS (=model stops: no sim/rau/ in blocks.list)"
  else
    bad "CCV_RAU_IMPL" "=stub differs from the default, or =model ran without a model (exit $st)"
  fi
else
  # WI's model is linked (blocks.list). swap moves warps between hardware
  # contexts, so the oracle a context checks against goes by the warp it
  # holds (bindCtx); --break orc-by-hw indexes it by the hardware context,
  # which must fail the same run (order bad, GPRs differ). It exits 0 either
  # way: read KERNEL.
  L="$B/kernel_swap-rau-model.log"
  CCV_RAU_IMPL=model "$SKEL" --kernel build/oracle/swap/oracle.jsonl >"$L" 2>&1
  CCV_RAU_IMPL=model "$SKEL" --kernel build/oracle/swap/oracle.jsonl --break orc-by-hw >"$L.orc" 2>&1
  if grep -q "finished=1 .*order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0" "$L" &&
     [ "$(field "$L.orc" order)" = bad ] && [ "$(field "$L.orc" gpr_mismatch)" -gt 0 ] 2>/dev/null; then
    say "CCV_RAU_IMPL=model: swap's oracle follows the warp" "PASS (--break orc-by-hw: order bad, $(field "$L.orc" gpr_mismatch) GPR mismatches)"
  else
    bad "CCV_RAU_IMPL=model: swap's oracle follows the warp" "model: $(grep '^KERNEL' "$L"); orc-by-hw: $(grep '^KERNEL' "$L.orc")"
  fi
  # A machine check's kill quiesces (WI re:MI-149, MI-150): its mask names
  # every warp, and FET waits for the epoch notice only of a live, resident
  # one (an exited or demoted warp gets none), and PCA drops a killed warp's
  # late rows instead of building its context again. Each run below hung to
  # the cycle cap before, under the RAU model; the controls bring it back.
  # pf55 turned OOE's demote fallback off (OI-305 (18)), so these kernels
  # would never demote; the loop turns it back on (OI-323, re:TI-753).
  why=""; fx=0; fd=0; pd=0
  # swap:1 and stall:1 reached their fatal UE only through a restored warp's
  # immediate fallback re-demotion, which OA 782 (2) removed; gather:1 and
  # narrowadd:1 each demote and then take the machine check's kill.
  for c in gather:1 transp4:2 predmerge:3 provswap:1 provswap:2 narrowadd:1; do
    L="$B/kernel_mcekill_${c%%:*}_${c#*:}.log"
    CCV_OOE_CONFIG=demote_fallback=50 CCV_RAU_IMPL=model CCV_RAU_DEMOTE=mlc CCV_DCU_UE_INJECT=${c#*:} "$SKEL" --kernel "build/oracle/${c%%:*}/oracle.jsonl" >"$L" 2>&1
    [ "$(field "$L" check_failures)" = 0 ] && [ "$(cover "$L" machine_check)" = 1 ] || why="$why $c"
    fx=$((fx + $(cover "$L" fet_kill_exited))); fd=$((fd + $(cover "$L" fet_kill_demoted))); pd=$((pd + $(cover "$L" pca_kill_drop)))
  done
  # vadd6's cold-TLB UE under the MIU model, with either RAU (MI-150).
  for r in model stub; do
    L="$B/kernel_mcekill_vadd6_$r.log"
    CCV_RAU_IMPL=$r CCV_MIU_IMPL=model CCV_MIU_TLB=cold CCV_DCU_UE_INJECT=1 "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl --cycles 60000 >"$L" 2>&1
    [ "$(field "$L" check_failures)" = 0 ] && [ "$(cover "$L" machine_check)" = 1 ] || why="$why vadd6/rau=$r"
  done
  # FET's exited-warp ack at the kill: a UE where each implementation set
  # reaches it, kernel:inject (IMPL_PINS keys it, MI-185 (2); under the MIU
  # model no provswap UE 1-16 does; predlane's first does, swap's since OA 782 (2) no longer).
  fke=$(impl_pins fet-kill-waits-exited scen=provswap:1); fke=${fke#scen=}
  L="$B/kernel_mcekill_brk_fet.log"
  CCV_DCU_UE_INJECT=${fke#*:} CCV_OOE_CONFIG=demote_fallback=50 CCV_RAU_IMPL=model CCV_RAU_DEMOTE=mlc "$SKEL" --kernel "build/oracle/${fke%%:*}/oracle.jsonl" --break fet-kill-waits-exited >"$L" 2>&1
  grep -q '^CHECK rau: the kill never completed: no ack at its epoch from fet' "$L" || why="$why fet-kill-waits-exited($fke)"
  # PCA's late rows at the kill: a moment each implementation set reaches
  # at its own UE (IMPL_PINS keys it, OI-330): its clean run counts in the
  # bins, and the control hangs it.
  pce=$(impl_pins pca-kill-keeps-late env=CCV_DCU_UE_INJECT=2); pce=${pce#env=}
  L="$B/kernel_mcekill_pca.log"
  env "$pce" CCV_OOE_CONFIG=demote_fallback=50 CCV_RAU_IMPL=model CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$L" 2>&1
  [ "$(field "$L" check_failures)" = 0 ] && [ "$(cover "$L" machine_check)" = 1 ] || why="$why transp4/$pce"
  fx=$((fx + $(cover "$L" fet_kill_exited))); fd=$((fd + $(cover "$L" fet_kill_demoted))); pd=$((pd + $(cover "$L" pca_kill_drop)))
  L="$B/kernel_mcekill_brk_pca.log"
  env "$pce" CCV_OOE_CONFIG=demote_fallback=50 CCV_RAU_IMPL=model CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/transp4/oracle.jsonl --break pca-kill-keeps-late >"$L" 2>&1
  grep -q '^CHECK rau: the kill never completed: no ack at its epoch from pca' "$L" || why="$why pca-kill-keeps-late($pce)"
  [ "$fx" -gt 0 ] && [ "$fd" -gt 0 ] && [ "$pd" -gt 0 ] || why="$why bins(exited=$fx demoted=$fd pca_drop=$pd)"
  if [ -z "$why" ]; then
    say "a machine check's kill completes under the RAU model" "PASS (9 runs; fet_kill_exited=$fx fet_kill_demoted=$fd pca_kill_drop=$pd; 2 controls hang)"
  else
    bad "a machine check's kill completes under the RAU model" "failed:$why"
  fi
fi
# SI's SYU model (makeSyu; sim/syu/, SA-28, TI-872): CCV_SYU_IMPL=stub is the
# default's stub, and =model, with no sim/syu/ file in blocks.list, stops the
# run with its reason instead of running the stub in its place. Linked, the
# model sends wait's NANOWAITs to CRU (CCV_SYU_CRU=1, its default; PF-63). The
# stub RAU demotes the parked waiter and SYU drops its timed lanes (S7 op 2);
# CRU's deadline wakes it, RAU restores it (TI-888) and FET re-runs the wait
# (FA-13 (3), TI-892). twake-no-restore (TI-899): RAU ignores the wake, the
# demoted waiter is never restored, and the run stops at the cycle cap.
CCV_SYU_IMPL=stub "$SKEL" --kernel build/oracle/vadd4/oracle.jsonl >"$B/kernel_syu-impl-stub.log" 2>&1
if ! grep -q '^sim/syu/' sim/skel/blocks.list; then
  CCV_SYU_IMPL=model "$SKEL" --kernel build/oracle/vadd4/oracle.jsonl >"$B/kernel_syu-impl-model.log" 2>&1
  st=$?
  if [ "$(grep '^KERNEL' "$B/kernel_syu-impl-stub.log")" = "$(grep '^KERNEL' "$B/kernel_vadd4.log")" ] && [ $st != 0 ] &&
     grep -q "^CCV_SYU_IMPL=model: no model is linked" "$B/kernel_syu-impl-model.log"; then
    say "CCV_SYU_IMPL: stub the default, no model yet" "PASS (=model stops: no sim/syu/ in blocks.list)"
  else
    bad "CCV_SYU_IMPL" "=stub differs from the default, or =model ran without a model (exit $st)"
  fi
else
  # The RAU stub's own defaults (DA rev 139): the pins above turn demotion
  # off, and the waiter must be demoted for the wake to matter.
  L="$B/kernel_wait-syu-model.log"
  sw() { env -u CCV_RAU_DEMOTE -u CCV_RAU_RULE -u CCV_RAU_CONCURRENT -u CCV_RAU_MIG_MAX \
         CCV_SYU_IMPL=model "$SKEL" --kernel build/oracle/wait/oracle.jsonl "$@"; }
  sw >"$L" 2>&1
  sw --break twake-no-restore >"$L.brk" 2>&1
  if [ "$(grep '^KERNEL' "$B/kernel_syu-impl-stub.log")" = "$(grep '^KERNEL' "$B/kernel_vadd4.log")" ] &&
     grep -q "finished=1 .*order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0" "$L" &&
     [ "$(field "$L" demote)" -gt 0 ] 2>/dev/null && [ "$(field "$L" rau_twake_restore)" -gt 0 ] 2>/dev/null &&
     grep -q "^kernel wait: stopped at the cycle cap" "$L.brk" && [ "$(field "$L.brk" finished)" = 0 ]; then
    say "CCV_SYU_IMPL=model: wait's timed waits via CRU" "PASS ($(field "$L" cycles) cycles, $(field "$L" rau_twake_restore) wake restore; twake-no-restore stops at the cap)"
  else
    bad "CCV_SYU_IMPL=model: wait's timed waits via CRU" "model: $(grep '^KERNEL' "$L") demote=$(field "$L" demote) rau_twake_restore=$(field "$L" rau_twake_restore); twake-no-restore: $(grep '^KERNEL' "$L.brk")"
  fi
fi
# cfg's progress_threshold carries CCV_RAU_P (WA rev 62 (d)): transp4 under
# the fallback policy declines no demotion at the default P, and some at a
# P no restored warp reaches, which only the cfg can have told RAU. OOE's
# head-stall report is off by default since OA 585 (1); the fallback policy
# needs it, so this run sets it. At pf55's sizes (ROB 36) the legacy 50
# (kDemotionThreshold) leaves transp4 three demotions, none retriggered before
# P, so nothing to decline; 40 gives 0 at P=8 and 26 at P=1000 (OI-320).
L="$B/kernel_transp4_p.log"
FB="CCV_OOE_CONFIG=demote_fallback=40"
env "$FB" CCV_RAU_DEMOTE=fallback "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$L" 2>&1
env "$FB" CCV_RAU_DEMOTE=fallback CCV_RAU_P=1000 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$L.1000" 2>&1
if [ "$(cover "$L" decline_P)" = 0 ] && [ "$(cover "$L.1000" decline_P)" -gt 0 ] &&
   grep -q "finished=1 .*check_failures=0" "$L" && grep -q "finished=1 .*check_failures=0" "$L.1000"; then
  say "CCV_RAU_P through cfg's progress_threshold" "PASS (transp4: decline_P 0 at P=8, $(cover "$L.1000" decline_P) at P=1000)"
else
  bad "CCV_RAU_P through cfg's progress_threshold" "decline_P $(cover "$L" decline_P) at P=8, $(cover "$L.1000" decline_P) at P=1000"
fi
# The kill's watchdog (AR 469 (18)): kill_limit, CCV_RAU_KILL_LIMIT or the
# knob CCV_RAU_KILL_LIMIT_OVR. rokill's kill completes well within it (the
# kernel above); with MIU's ack withheld and the limit at 300, it fires.
KL=$(python3 -c "import json;print([p['value'] for p in json.load(open('params/ccv_params.json'))['params'] if p['name']=='CCV_RAU_KILL_LIMIT'][0])")
"$SKEL" --kernel build/oracle/rokill/oracle.jsonl --break withheld-ack >"$B/kernel_kill-limit.log" 2>&1
CCV_RAU_KILL_LIMIT_OVR=300 "$SKEL" --kernel build/oracle/rokill/oracle.jsonl --break withheld-ack \
  >"$B/kernel_kill-limit-300.log" 2>&1
if [ "$(cover "$B/kernel_kill-limit-300.log" kill_watchdog)" = 1 ] &&
   grep -q "^CHECK rau: the kill's acks (missing [0-9a-f]*) not in within kill_limit, 300 cycles" "$B/kernel_kill-limit-300.log" &&
   [ "$(cover "$B/kernel_kill-limit.log" kill_watchdog)" = 1 ] &&
   grep -q "^CHECK rau: the kill's acks (missing [0-9a-f]*) not in within kill_limit, $KL cycles" "$B/kernel_kill-limit.log"; then
  say "kill watchdog at kill_limit (withheld-ack)" "PASS (rokill: fires at 300 under CCV_RAU_KILL_LIMIT_OVR, at $KL without)"
else
  bad "kill watchdog at kill_limit" "kill_watchdog=$(cover "$B/kernel_kill-limit-300.log" kill_watchdog) at 300, $(cover "$B/kernel_kill-limit.log" kill_watchdog) at the param"
fi
# A demotion's live mask is FET's after the beats (AR's response TI-27 (b)):
# stall's warp 0 has fetched its exit when it demotes, so without the beats'
# lanes FET would park it with none live; held to the boundary's mask.
CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/stall/oracle.jsonl --break beats-dead >"$B/kernel_beats-dead.log" 2>&1
if grep -q "^CHECK fet: warp 0's live mask after the beats is 00000000; at its boundary, ffffffff" "$B/kernel_beats-dead.log"; then
  say "--break beats-dead: the parked mask is refused" "PASS (stall, swapped)"
else
  bad "--break beats-dead" "a parked mask without the beats' lanes went unnoticed: $(grep '^KERNEL' "$B/kernel_beats-dead.log")"
fi
# spinwait: lane 0's flag load waits behind lane 1's older store, which has
# not committed (MIU's disambiguation). Read past it, the flag is still 0.
"$SKEL" --kernel build/oracle/spinwait/oracle.jsonl --break no-st-wait >"$B/kernel_no-st-wait.log" 2>&1
if grep -q "^CHECK miu: seq 205 lane 0 loaded 00000000, oracle 00000001" "$B/kernel_no-st-wait.log"; then
  say "--break no-st-wait: the load reads past the store" "PASS (spinwait seq 205)"
else
  bad "--break no-st-wait" "a load past an older store went unnoticed: $(grep '^KERNEL' "$B/kernel_no-st-wait.log")"
fi
# And the rule is what lets spinwait finish: ccv-sim with it off (strict
# min-PC, -fairness=0) runs to its step limit, so no oracle exists to follow.
C=$(tools/fetch-compiler.sh)
pokes=(); while read -r p; do pokes+=(-poke "$p"); done < <(grep -E '^0x' test/kernels/spinwait/kernel.cfg)
# ccv-sim exits non-zero at the limit, so its output is taken whole first
# (under pipefail its status would fail the pipe however grep matched).
sw=$("$C/release/bin/ccv-sim" build/oracle/spinwait/kernel.bin "${pokes[@]}" -fairness=0 2>&1)
if grep -q "step limit reached with lanes still active" <<<"$sw"; then
  say "spinwait under strict min-PC: hangs" "PASS (ccv-sim at -fairness=0)"
else
  bad "spinwait under strict min-PC" "it finished: the kernel no longer needs O-60's rule"
fi

# The OOE modes. bypass and l1_spec are on by default (OI-5), so the runs
# above are both modes on. Here each runs alone, and every kernel runs once
# more with both off, the conservative scheduler (CCV_OOE_CONFIG=bypass=0,
# l1_spec=0): a mode's pass must not rest on the other.
#
# L1 speculation (A-46, OI-5). With OOE's l1_spec on, a load's dependants
# issue at CCV_LAT_L1_WAKE before the load completes, and are cancelled and
# replayed if it misses. That needs MIU to complete a hit at exactly the
# contract (CCV_LAT_L1_CMPL at OOE) with its data, RCU's register read to see
# the same cycle's write (the data lands in the dependant's read cycle), and
# the lanes to judge a replayed op on its last execution (Kernel::failHeld).
# Every kernel must pass so; hit must take its four hits on time and replay
# its miss's dependant. Each piece has a control that must fail.
for k in $(ls build/oracle); do
  log="$B/kernel_${k}_l1spec.log"
  CCV_OOE_CONFIG=bypass=0,l1_spec=1 "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$log" 2>&1
  why=""
  for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 violations=0; do
    [ "$(field "$log" "${kv%%=*}")" = "${kv#*=}" ] || why="$why ${kv%%=*}=$(field "$log" "${kv%%=*}")"
  done
  [ -z "$why" ] || bad "$k with l1_spec" "${why# }"
done
log="$B/kernel_hit_l1spec.log"
if [ "$(cover "$log" l1_hit)" = 4 ] && [ "$(cover "$log" reexec)" = 1 ] &&
   [ "$(field "$log" check_failures)" = 0 ]; then
  say "every kernel with l1_spec alone; hit's 4 on time" "PASS (its miss's dependant replayed)"
else
  bad "hit with l1_spec" "$(grep -E '^(KERNEL|COVER)' "$log" | xargs)"
fi
l1ctl() { CCV_OOE_CONFIG=l1_spec=1 "$SKEL" --kernel build/oracle/hit/oracle.jsonl --break "$1" >"$B/kernel_$1.log" 2>&1; }
# The completion a cycle early: OOE's V-44 names each of the four, one cycle
# short of the generated contract.
l1ctl early-hit
cmpl=$(sed -n 's/^static constexpr uint32_t kLatL1Cmpl = \([0-9]*\);/\1/p' sim/generated/ccv_params.h)
if [ "$(grep -c "^CHECK ooe: V-44: rob tag [0-9]* completed $((cmpl - 1)) cycles after issue" "$B/kernel_early-hit.log")" = 4 ] &&
   [ "$(field "$B/kernel_early-hit.log" check_failures)" = 4 ]; then
  say "--break early-hit: V-44 names all four" "PASS (at $((cmpl - 1)), CCV_LAT_L1_CMPL $cmpl)"
else
  bad "--break early-hit" "a hit completed early went unnoticed: $(grep '^KERNEL' "$B/kernel_early-hit.log")"
fi
# The data a cycle behind its completion, and RCU reading before the same
# cycle's write: either way the hits' dependants read the old register, and
# nothing replays them, so the held checks fail at the end of the run. Four
# dependants meet the contract cycle: R6's second reader, seq 13, issues a
# cycle after seq 11 while one lane op issues a cycle (TI-9), and finds the
# data in place.
# MA-4 (AR 356): gather's 32-line load loses the L1-hit contract from its
# address, and MIU says so with the early no-hit; with --break no-nohit it
# sends none, and the bin the table above holds gather to goes unreached.
"$SKEL" --kernel build/oracle/gather/oracle.jsonl --break no-nohit >"$B/kernel_no-nohit.log" 2>&1
if [ "$(cover "$B/kernel_no-nohit.log" l1_inelig)" = 1 ] && [ "$(cover "$B/kernel_no-nohit.log" l1_nohit)" = 0 ] &&
   [ "$(field "$B/kernel_no-nohit.log" finished)" = 1 ]; then
  say "--break no-nohit: gather's l1_nohit unreached" "PASS (ineligible 1, no-hit 0; a dropped no-hit is safe)"
else
  bad "--break no-nohit" "the no-hit bin did not depend on MIU: $(grep '^COVER' "$B/kernel_no-nohit.log" | tr ' ' '\n' | grep '^l1_' | xargs)"
fi
for brk in late-hit-data no-rcu-bypass; do
  l1ctl "$brk"
  n=$(grep -c "^CHECK lane [0-9]*: seq \(5\|7\|9\|11\) operand 1 " "$B/kernel_$brk.log")
  if [ "$n" = 128 ] && [ "$(field "$B/kernel_$brk.log" check_failures)" = 128 ]; then
    say "--break $brk: hits' dependants read stale" "PASS (4 ops x 32 lanes)"
  else
    bad "--break $brk" "$n stale reads (want 128): $(grep '^KERNEL' "$B/kernel_$brk.log")"
  fi
done

# An L1 hit's injected CE is answered twice (DI-134; MA revs 441 (2), 443,
# 445; TI-729; SECDED on every SRAM, DA rulings TI-474 to TI-476): a first
# answer with a single-bit syndrome is no answer, so MIU withholds its
# completion and keeps the req_id, and DCU re-reads the line through its
# corrector and answers again; MIU never corrects a line. The bin table
# above runs hit, transp4 and spinwait with every hit a CE, clean. Here
# vadd6 and transp4 at every third hit (CCV_DCU_ECC_INJECT=3) under every
# pairing of the stub and model MIU and DCU, each clean with second answers
# taken (COVER's ce_second_answer, which both MIUs count). Controls on transp4: ce-close-first, either MIU, takes the CE's
# first answer as the id's one, its line uncorrected; ce-second-drop,
# either DCU, never sends the second, and the id is never answered.
why=""; got=""
for pair in stub:stub model:stub stub:model model:model; do
  d=${pair%%:*}; m=${pair#*:}
  for k in vadd6 transp4; do
    L="$B/kernel_ce2_${k}_${d}_$m.log"
    CCV_DCU_IMPL=$d CCV_MIU_IMPL=$m CCV_DCU_ECC_INJECT=3 "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$L" 2>&1
    n=$(cover "$L" ce_second_answer)
    for kv in finished=1 gpr_mismatch=0 mem_mismatch=0 check_failures=0; do
      [ "$(field "$L" "${kv%%=*}")" = "${kv#*=}" ] || why="$why $k/dcu=$d,miu=$m:${kv%%=*}=$(field "$L" "${kv%%=*}")"
    done
    [ "${n:-0}" -gt 0 ] || why="$why $k/dcu=$d,miu=$m:ce_second_answer=${n:-none}"
    got="$got $k/$d/$m=${n:-0}"
  done
done
for m in stub model; do
  L="$B/kernel_ce-close-first_$m.log"
  CCV_MIU_IMPL=$m CCV_DCU_ECC_INJECT=3 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl --break ce-close-first >"$L" 2>&1
  grep -q 'a DCU response for req_id [0-9]*, which is not outstanding' "$L" || why="$why ce-close-first/miu=$m"
done
for d in stub model; do
  L="$B/kernel_ce-second-drop_$d.log"
  CCV_DCU_IMPL=$d CCV_DCU_ECC_INJECT=3 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl --break ce-second-drop >"$L" 2>&1
  grep -q "second answer after a CE never came" "$L" || why="$why ce-second-drop/dcu=$d"
done
if [ -z "$why" ]; then
  say "a CE answered twice, every MIU and DCU" "PASS (8 runs clean, second answers${got}; 4 controls caught)"
else
  bad "a CE answered twice, every MIU and DCU" "failed:$why"
fi

# A CE on a parked line under merges (DI-164/165, TI-763; MA rev 472):
# coremark128 with every seventh hit a CE on both models, from the bounded
# run's partial oracle above, capped at 50,000 cycles (the kernel does not
# end there, so the pass is no CHECK and the bin taken, not finished):
# dcu_park_ce_merge_reread (a merged reader re-reads the corrected line).
# Control, caught by CHECKs: dcu-park-ce-merge-owed-only re-reads only the
# owed merges. Under MIU's A1 gate (the design, MA rev 497) no kernel reaches
# dcu_park_ce_unmerged_drop; sim/dcu/dcu_test.cpp's park-ce-unmerged-drop
# holds it with its controls dcu-park-ce-unmerged-kept and ce-drop-keeps-pin
# (check-dcu-unit; DI-181 to DI-184, MA rev 504/507, TI-779).
ecco="$B/cm128-bounded/o/coremark128/oracle.jsonl"
# MI-246, TI-956: the MIU model with its old pass timing (CCV_MIU_PASS_ROOM=0
# CCV_MIU_PASS_ONE=0: no miu_pass room, two later-pass lines of one MQ entry in
# one cycle). The RTL's MIU never sends that, but it is a legal MIU->DCU pattern
# on ccv_miu_dcu_req's contract (rate 4 a cycle, within the bank credits), so
# it stays a valid DCU stress: since MA 680's room and one line a pick, no
# kernel here reaches a CE on a parked line under merges without it. Pins and controls unchanged.
OLDPASS="CCV_MIU_PASS_ROOM=0 CCV_MIU_PASS_ONE=0"
if [ ! -f "$ecco" ]; then
  bad "coremark128, a CE on a parked line" "no partial oracle ($ecco)"
else
  why=""
  L="$B/kernel_cm128_ecc7.log"
  env $OLDPASS CCV_DCU_IMPL=model CCV_MIU_IMPL=model CCV_DCU_ECC_INJECT=7 "$SKEL" --kernel "$ecco" --cycles 50000 >"$L" 2>"$L.stderr"
  mr=$(cover "$L" dcu_park_ce_merge_reread)
  [ "$(field "$L" check_failures)" = 0 ] || why="$why check_failures=$(field "$L" check_failures)"
  [ "${mr:-0}" -gt 0 ] || why="$why dcu_park_ce_merge_reread=${mr:-none}"
  ctl=""
  for brk in dcu-park-ce-merge-owed-only; do
    C="$B/kernel_cm128_ecc7_$brk.log"
    env $OLDPASS CCV_DCU_IMPL=model CCV_MIU_IMPL=model CCV_DCU_ECC_INJECT=7 "$SKEL" --kernel "$ecco" --cycles 50000 --break "$brk" >"$C" 2>"$C.stderr"
    n=$(field "$C" check_failures)
    if [ "${n:-0}" -gt 0 ]; then ctl="$ctl $brk=$n"; else why="$why $brk-not-caught(check_failures=${n:-none})"; fi
  done
  if [ -z "$why" ]; then
    say "coremark128, a CE on a parked line" "PASS (50000 cycles clean, merge_reread $mr; control caught:$ctl)"
  else
    bad "coremark128, a CE on a parked line" "failed:$why"
  fi
fi
# OA 765-766 (OI-485): a store-less bulk discard (a demotion's discard_all)
# waits on one P0 memop credit's service, bound by CCV_P_TIMEOUT_MEMOP
# (discard_wait_free_max); a discard with stores at MIU keeps 64. That bound
# is loose, so the longest store-less wait is pinned here, on coremark128
# with the MIU model and a warm MLC (RH's arm, where it was found: about 445
# in the whole run, OI-485), 50,000 cycles of the partial oracle: under
# 1,024 and reached, no discard late. Move the pin only by a register row
# (OA 766). Control: the store-less bound at 64 (CCV_OOE_CONFIG) must fire.
if [ ! -f "$ecco" ]; then
  bad "coremark128: store-less discard wait (OA 766)" "no partial oracle ($ecco)"
else
  L="$B/kernel_cm128_dwait.log"
  # The demotions are the discards: RAU at its defaults, not the pins above.
  env -u CCV_RAU_DEMOTE -u CCV_RAU_RULE -u CCV_RAU_CONCURRENT -u CCV_RAU_MIG_MAX CCV_MIU_IMPL=model CCV_MLC_WARM=1 "$SKEL" --kernel "$ecco" --cycles 50000 >"$L" 2>"$L.stderr"
  dw=$(cover "$L" discard_wait_free_max); dl=$(cover "$L" discard_wait_late)
  why=""
  [ "$(field "$L" check_failures)" = 0 ] || why="$why check_failures=$(field "$L" check_failures)"
  [ "${dl:-x}" = 0 ] || why="$why discard_wait_late=${dl:-none}"
  [ "${dw:-0}" -gt 64 ] || why="$why discard_wait_free_max=${dw:-none} (want >64: the bound unexercised)"
  [ "${dw:-0}" -lt 1024 ] || why="$why discard_wait_free_max=$dw (want <1024)"
  C="$B/kernel_cm128_dwait_ctl.log"
  env -u CCV_RAU_DEMOTE -u CCV_RAU_RULE -u CCV_RAU_CONCURRENT -u CCV_RAU_MIG_MAX CCV_OOE_CONFIG=discard_wait_free_max=64 CCV_MIU_IMPL=model CCV_MLC_WARM=1 "$SKEL" --kernel "$ecco" --cycles 50000 >"$C" 2>"$C.stderr"
  cl=$(cover "$C" discard_wait_late)
  if [ "${cl:-0}" -gt 0 ] && grep -aqF "(discard_wait_free)" "$C.stderr"; then :; else why="$why control-at-64-not-caught(discard_wait_late=${cl:-none})"; fi
  if [ -z "$why" ]; then
    say "coremark128: store-less discard wait (OA 766)" "PASS (50000 cycles, longest store-less wait $dw, pinned under 1024, none late; control at 64: $cl late)"
  else
    bad "coremark128: store-less discard wait (OA 766)" "failed:$why"
  fi
fi
rm -rf "$cb/o"

# OA 587, OA 589 (2), OA 593 (FA-10 (4), TI-685): OOE's own cycles in a
# demotion (drain_fixed_max: acceptance to the drained report leaving the
# block, no explicit term of DRAIN_BOUND holding it) and in a kill
# (kill_fixed_max: landing to kill_ack), each CHECKed in every run at its
# provisional bound (CCV_OOE_CONFIG drain_fixed_max 18, kill_fixed_max 16:
# twice the worst over the corpus and RAU's burst sweep, 9 on contend at
# CCV_RAU_DEMOTE=at:3000 and 8 on rokill, measured before CCV_RST_LAT = 2;
# contend's is 4 since, 5 at at:2950, over at:2900-4000, SW-23). The decode queue's longest full
# stall with none leaving (decq_stuck_max) is CHECKed at OA 593's 2 x
# P_TIMEOUT_MEM + DRAIN_FIXED and pinned here on transp4 (43) under 86; move
# a pin only by a register row. Controls: KILL_FIXED's bound at 4 and
# DRAIN_FIXED's at 2 must fire (contend's drain is 4 at CCV_RST_LAT = 2,
# so a bound of 4 no longer fires, SW-23; 2 does at every point), and
# rename stalled (inject_rename_stall, its credits never returning) must
# fire the decode-queue CHECK at its default.
E0="env -u CCV_RAU_DEMOTE -u CCV_RAU_RULE -u CCV_RAU_CONCURRENT -u CCV_RAU_MIG_MAX"
fx() {   # name log max-bin late-bin lo hi: the run clean, the bin in [lo, hi), none late
  local w=""
  [ "$(field "$2" check_failures)" = 0 ] || w="$w check_failures=$(field "$2" check_failures)"
  [ "$(cover "$2" "$4")" = 0 ] || w="$w $4=$(cover "$2" "$4")"
  local v; v=$(cover "$2" "$3")
  [ "${v:-0}" -ge "$5" ] && [ "${v:-0}" -lt "$6" ] || w="$w $3=${v:-none} (want $5..$(($6 - 1)))"
  echo "$w"
}
fc() {   # log late-bin pattern: the control caught
  [ "$(cover "$1" "$2")" -gt 0 ] 2>/dev/null && grep -aqF "$3" "$1"
}
L="$B/kernel_dfix"
$E0 CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:3000 "$SKEL" --kernel build/oracle/contend/oracle.jsonl >"$L.log" 2>&1
$E0 CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:3000 CCV_OOE_CONFIG=drain_fixed_max=2 "$SKEL" --kernel build/oracle/contend/oracle.jsonl >"$L.ctl.log" 2>&1
why=$(fx drain "$L.log" drain_fixed_max drain_fixed_late 1 19)
fc "$L.ctl.log" drain_fixed_late "over drain_fixed_max 2" || why="$why control-at-2-not-caught"
if [ -z "$why" ]; then say "contend, RAU burst: DRAIN_FIXED (OA 587)" "PASS (own cycles $(cover "$L.log" drain_fixed_max), under 18; control at 2 caught)"
else bad "contend, RAU burst: DRAIN_FIXED (OA 587)" "failed:$why"; fi
L="$B/kernel_kfix"
$E0 "$SKEL" --kernel build/oracle/rokill/oracle.jsonl >"$L.log" 2>&1
$E0 CCV_OOE_CONFIG=kill_fixed_max=4 "$SKEL" --kernel build/oracle/rokill/oracle.jsonl >"$L.ctl.log" 2>&1
why=$(fx kill "$L.log" kill_fixed_max kill_fixed_late 1 17)
fc "$L.ctl.log" kill_fixed_late "over kill_fixed_max 4" || why="$why control-at-4-not-caught"
if [ -z "$why" ]; then say "rokill: KILL_FIXED (OA 587)" "PASS (own cycles $(cover "$L.log" kill_fixed_max), under 16; control at 4 caught)"
else bad "rokill: KILL_FIXED (OA 587)" "failed:$why"; fi
L="$B/kernel_dqstuck"
$E0 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$L.log" 2>&1
$E0 CCV_OOE_CONFIG=inject_rename_stall=1 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl --cycles 6000 >"$L.ctl.log" 2>&1
why=$(fx decq "$L.log" decq_stuck_max decq_stuck_late 1 86)
fc "$L.ctl.log" decq_stuck_late "OA 593: the decode queue full" || why="$why rename-stall-not-caught"
if [ -z "$why" ]; then say "transp4: decode queue full, none leaving (OA 593)" "PASS (longest $(cover "$L.log" decq_stuck_max), pinned under 86; rename stalled caught)"
else bad "transp4: decode queue full, none leaving (OA 593)" "failed:$why"; fi

# OA 782 (1): atomics and demotion interlock both ways. A demote is held
# while the head's atomic has sent A1 and not retired (ath to retirement,
# not to atom_final), and an accepted demotion lets no atomic send A1 until
# the restore. atom and cas under RAU's mlc policy at demote_fallback=50 and
# RAU's burst demotes must run clean. Controls on atom: ath ending at
# atom_final (inject_ath_final=1) is caught by the demote-passes-atomic
# assertion, and with that assertion off too (=2) the replay applies the
# atomic twice (mem_mismatch); A1 after acceptance (inject_atom_after_accept,
# demote_hold_lag=4 opening the window) is caught. cas never reaches the
# window under mlc, so its controls are atom's.
# OA 782 (2): a restored warp is exempt from the trigger-2 fallback until its
# head retires once. slotform under the MIU and RAU models must finish clean,
# the exemption used; without it (inject_fallback_no_exempt=1) the assertion
# fires, and with the assertion off too (=2) slotform hangs.
E1="$E0 CCV_RAU_IMPL=model"
MLC1="CCV_RAU_DEMOTE=mlc CCV_OOE_CONFIG=demote_fallback=50"
why=""
for k in atom cas; do
  for v in mlc burst; do
    L="$B/kernel_oa782_${k}_$v"
    if [ $v = mlc ]; then $E1 $MLC1 "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$L.log" 2>&1
    else $E0 CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:760 "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$L.log" 2>&1; fi
    [ "$(field "$L.log" finished)" = 1 ] && [ "$(field "$L.log" check_failures)" = 0 ] && [ "$(field "$L.log" mem_mismatch)" = 0 ] \
      || why="$why $k.$v(finished=$(field "$L.log" finished),check_failures=$(field "$L.log" check_failures),mem_mismatch=$(field "$L.log" mem_mismatch))"
  done
done
L="$B/kernel_oa782_ctl"
$E1 CCV_RAU_DEMOTE=mlc CCV_OOE_CONFIG=demote_fallback=50,inject_ath_final=1 "$SKEL" --kernel build/oracle/atom/oracle.jsonl >"$L.ath1.log" 2>&1
$E1 CCV_RAU_DEMOTE=mlc CCV_OOE_CONFIG=demote_fallback=50,inject_ath_final=2 "$SKEL" --kernel build/oracle/atom/oracle.jsonl >"$L.ath2.log" 2>&1
$E1 CCV_RAU_DEMOTE=mlc CCV_OOE_CONFIG=demote_fallback=50,demote_hold_lag=4,inject_atom_after_accept=1 "$SKEL" --kernel build/oracle/atom/oracle.jsonl >"$L.acc.log" 2>&1
grep -aqF "demotion passes its atomic" "$L.ath1.log" || why="$why ath-final-not-caught"
grep -aqF "OA 782" "$L.ath2.log" && why="$why ath-final-2-still-asserts"
[ "$(field "$L.ath2.log" mem_mismatch)" -gt 0 ] 2>/dev/null || why="$why ath-final-2-no-double-apply"
grep -aqF "sends A1 after warp" "$L.acc.log" || why="$why a1-after-accept-not-caught"
if [ -z "$why" ]; then say "atom, cas: atomics x demotion interlock (OA 782)" "PASS (mlc and burst clean; ath-final, double apply, A1-after-accept caught)"
else bad "atom, cas: atomics x demotion interlock (OA 782)" "failed:$why"; fi
why=""
E2="$E1 CCV_MIU_IMPL=model CCV_MLC_WARM=1 CCV_RAU_DEMOTE=mlc"
L="$B/kernel_oa782_slot"
$E2 CCV_OOE_CONFIG=demote_fallback=50 CCV_OOE_STATS="$L.json" "$SKEL" --kernel build/oracle/slotform/oracle.jsonl >"$L.log" 2>&1
$E2 CCV_OOE_CONFIG=demote_fallback=50,inject_fallback_no_exempt=1 "$SKEL" --kernel build/oracle/slotform/oracle.jsonl --cycles 60000 >"$L.fb1.log" 2>&1
$E2 CCV_OOE_CONFIG=demote_fallback=50,inject_fallback_no_exempt=2 "$SKEL" --kernel build/oracle/slotform/oracle.jsonl --cycles 60000 >"$L.fb2.log" 2>&1
[ "$(field "$L.log" finished)" = 1 ] && [ "$(field "$L.log" check_failures)" = 0 ] || why="$why slotform(finished=$(field "$L.log" finished),check_failures=$(field "$L.log" check_failures))"
ex=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1])).get('counters',{}).get('demote_trigger.fallback_exempt',0))" "$L.json" 2>/dev/null)
[ "${ex:-0}" -gt 0 ] || why="$why exemption-unused"
grep -aqF "reports the stall fallback after its restore" "$L.fb1.log" || why="$why no-exempt-not-caught"
[ "$(field "$L.fb2.log" finished)" = 0 ] || why="$why no-exempt-2-did-not-hang"
if [ -z "$why" ]; then say "slotform, MIU+RAU: restored warp's fallback exemption (OA 782)" "PASS (finished clean, exempt $ex times; no-exempt caught, and hangs unasserted)"
else bad "slotform, MIU+RAU: restored warp's fallback exemption (OA 782)" "failed:$why"; fi

# The DCU model keeps the error in its arrays (DI-16): CCV_DCU_ECC_INJECT
# flips a stored bit and the response carries the line's check bits as
# written, so MIU's syndrome finds it. Its control, dcu-ecc-recode, sends
# check bits recomputed over the bad line: MIU's syndrome misses it, no CE
# is answered twice and the loads' dependants read the flipped bit. Run under
# the DCU model whatever the run's implementation set; the stub DCU has no
# arrays to recode.
CCV_DCU_IMPL=model CCV_DCU_ECC_INJECT=1 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl --break dcu-ecc-recode >"$B/kernel_dcu-ecc-recode.log" 2>&1
rf=$(cover "$B/kernel_dcu-ecc-recode.log" ce_second_answer); rc=$(field "$B/kernel_dcu-ecc-recode.log" check_failures)
if [ "${rf:-x}" = 0 ] && [ "${rc:-0}" -gt 0 ]; then
  say "--break dcu-ecc-recode, DCU model: MIU misses it" "PASS (transp4: ce_second_answer=0, check_failures=$rc)"
else
  bad "--break dcu-ecc-recode, DCU model" "ce_second_answer=${rf:-?} check_failures=${rc:-?} (want 0 / >0): $(grep '^KERNEL' "$B/kernel_dcu-ecc-recode.log")"
fi

# Dropped lookups (MA-27, AR 400; DI-19 (b)). The MIU model launches a
# lookup and drops it at A2 (vadd: 21 duplicate-leader drops); DCU answers
# nothing and returns no credit for it, and MIU refunds the entry credit
# itself. Run under the MIU model whatever the run's set, since the stub
# MIU sends no drops. Controls: dcu-drop-answers serves a drop as a lookup
# (both DCUs), and MIU refuses the answer as one to no outstanding request;
# dcu-drop-credit returns an entry credit for it (the DCU model only), and
# MIU refuses the credit past the bank's count.
dl() { CCV_MIU_IMPL=model CCV_DCU_IMPL=$1 "$SKEL" --kernel build/oracle/vadd/oracle.jsonl ${2:+--break "$2"} >"$B/kernel_drop_$1_${2:-none}.log" 2>&1; echo "$B/kernel_drop_$1_${2:-none}.log"; }
why=""; nd=""
for d in stub model; do
  l=$(dl $d); n=$(cover "$l" dcu_drops); nd="$nd $d:${n:-?}"
  [ "${n:-0}" -gt 0 ] && [ -z "$(ok "$l")" ] || why="$why clean-$d(dcu_drops=${n:-?} $(ok "$l"))"
  l=$(dl $d dcu-drop-answers)
  [ "$(grep -c '^CHECK miu: a DCU response for req_id [0-9]*, which is not outstanding' "$l")" -gt 0 ] || why="$why dcu-drop-answers-$d"
done
l=$(dl model dcu-drop-credit)
[ "$(grep -c '^CHECK miu: DCU returned an entry credit for bank [0-9]*, which holds all' "$l")" -gt 0 ] || why="$why dcu-drop-credit-model"
if [ -z "$why" ]; then
  say "drops: MIU model's drops unanswered; --break dcu-drop-answers, dcu-drop-credit caught" "PASS (vadd drops by DCU:$nd)"
else
  bad "dropped lookups" "$why"
fi

# The machine check (AR 370; DA rev 124; ISA v1.9 O-86). DCU's stub takes
# every read hit as an uncorrectable error under CCV_DCU_UE_INJECT=1. The
# bin table above: vadd and ldpar recover clean lines (invalidated,
# refetched), the run exact; hit's second UE lands on a location already
# recorded, a hard error, and predswap's on a dirty line, each core-fatal:
# ccv_dcu_cru_err's ue, CRU's MACHINE_CHECK, RAU's kill of every context,
# every live record F-MACHINE, the run held to its retire order. Here: a
# full table is fatal too (ldpar's two clean UEs, CCV_DCU_UE_TRACK=1), and
# the controls, each caught: ue-no-track (hit: every UE recovers, so the
# hard error never ends the core), ue-dirty-recover (predswap: a dirty
# line refetched loses its bytes), mce-ignore, mce-no-record, mce-no-kill
# (predswap: CRU takes no machine check, writes no record, or never asks
# RAU for the kill). atom and cas's machine checks land between an
# atomic's read and write: MIU keeps the atomic's hold until its write and
# completes every memop of a killed warp (OA 436, MA rev 104); their control
# kill-drop-atomic drops the atomic at the kill, as before, and the kill
# never completes. ropediv's (every third hit) lands with a checkpoint free
# in flight: FET keeps a killed warp's checkpoints until OOE's epoch notice
# (OA 436, FET spec rev 49), so the free finds its checkpoint live; its
# control fet-reset-on-kill resets them at RAU's kill, as before. DCU
# withholds the read a core-fatal UE hits (AR 389): MIU takes a killed
# warp's owed reads as answered, empty, at the kill (OA 436), and RAU's
# machine-check kill waits for no ack from MIU; predlane's lands on an
# exited warp's store drain, which MIU then holds to the end. Control
# ue-answer: DCU answers the read, and MIU refuses it. AR's option (3)
# (TI-487): a machine-checked run ends once MACHINE_CHECK is latched and
# F-MACHINE written, with no ack; the four predicate kernels' UEs (predswap,
# predspill, predlane, predmerge in the bin table) each land on a predicate
# store's merge read, withheld. Control ue-answer-merge (predlane): DCU
# answers only a withheld merge read, and MIU refuses it.
ue() { CCV_DCU_UE_INJECT=1 "$SKEL" --kernel "build/oracle/$1/oracle.jsonl" ${2:+--break "$2"} >"$B/kernel_ue_$1_${2:-none}.log" 2>&1; }
uelog() { echo "$B/kernel_ue_$1_${2:-none}.log"; }
# provswap, not ldpar: its UE lands where the table is full under every
# MIU and DCU implementation set (MI-4 (A2), MI rev 20). At its second hit
# since MA-34 (DA rev 136): with eight memops in flight its first hit's UE
# finds the table free under the stubs and under DCU's model. At its fourth
# since TI-712's timing: DCU's model's second lands on the first's line
# (a recorded location), the fourth is table full under all four sets (DI).
l=$(uelog provswap)
CCV_DCU_UE_TRACK=1 CCV_DCU_UE_INJECT=4 "$SKEL" --kernel build/oracle/provswap/oracle.jsonl >"$l" 2>&1
if [ "$(field "$l" check_failures)" = 0 ] && [ "$(cover "$l" ue_fatal)" = 1 ] &&
   [ "$(cover "$l" machine_check)" = 1 ] && grep -q '^UE dcu: core-fatal .*(table full)' "$l"; then
  say "a UE that finds DCU's track table full is core-fatal" "PASS (provswap, CCV_DCU_UE_TRACK=1, fourth hit)"
else
  bad "a UE that finds DCU's track table full" "not core-fatal: $(grep '^KERNEL' "$l")"
fi
ue hit ue-no-track; ue predswap mce-ignore; ue predswap mce-no-record; ue predswap mce-no-kill; ue predswap mce-cause-0; ue atom kill-drop-atomic; ue predswap ue-answer; ue predlane ue-answer-merge
# OA-618 (OI-322): OOE sends no discard for a kill, so the kill itself ends
# a killed warp's memops in MIU. ropediv's third UE kills a warp with
# memops in flight; under the stub MIU (the model has its kill_free_*
# paths) control kill-keeps-memops ends none of them and the kill never
# completes.
kkm="$B/kernel_ue_ropediv_kill-keeps-memops.log"
CCV_MIU_IMPL=stub CCV_DCU_UE_INJECT=3 "$SKEL" --kernel build/oracle/ropediv/oracle.jsonl >"$kkm.ok" 2>&1
CCV_MIU_IMPL=stub CCV_DCU_UE_INJECT=3 "$SKEL" --kernel build/oracle/ropediv/oracle.jsonl --break kill-keeps-memops >"$kkm" 2>&1
if [ "$(field "$kkm.ok" finished)" = 1 ] && [ "$(field "$kkm.ok" check_failures)" = 0 ] &&
   grep -q '^CHECK rau: the kill never completed' "$kkm"; then
  say "a kill ends its warps' memops in the stub MIU (OA-618)" "PASS (ropediv UE 3; control kill-keeps-memops caught)"
else
  bad "a kill ends its warps' memops in the stub MIU (OA-618)" "run: $(grep -m1 '^KERNEL' "$kkm.ok"); control: $(grep -m1 '^CHECK' "$kkm")"
fi
# ue-dirty-recover at every second hit: its dirty line is predswap's only
# UE there, recovered with its bytes lost, so no machine check hides it.
CCV_DCU_UE_INJECT=2 "$SKEL" --kernel build/oracle/predswap/oracle.jsonl --break ue-dirty-recover >"$(uelog predswap ue-dirty-recover)" 2>&1
# fet-reset-on-kill needs a machine check with a checkpoint free in flight,
# a moment each implementation set reaches at its own kernel and UE
# (MI-4 (A3), MI rev 20): IMPL_PINS keys the scenario, kernel:inject.
# Under the MIU model with the DCU stub no scenario reaches that race (MI-170:
# 160 tried, 101 reaching the machine check): scen=none runs it under the
# stubs and the pair only, never a weaker check.
# A third field, dcu=model, runs the control under the DCU model when this
# set's own DCU reaches no such moment: OI's 4570baf19 (V-64 from the
# dequeue) moved rope:9's free out of the kill under the MIU model with the
# DCU stub, and 163 machine-checked runs (every kernel, injects 1-10) reach
# none, so this set runs the pair's rope:4 and the FET check still fires
# in every gate rather than going unrun (TI-917).
frk=$(impl_pins fet-reset-on-kill scen=ropediv:3); frk=${frk#scen=}
frk_dcu=""; case "$frk" in *:*:dcu=model) frk_dcu=model; frk=${frk%:dcu=model} ;; esac
[ "$frk" = none ] || env ${frk_dcu:+CCV_DCU_IMPL=$frk_dcu} CCV_DCU_UE_INJECT=${frk#*:} "$SKEL" --kernel "build/oracle/${frk%%:*}/oracle.jsonl" --break fet-reset-on-kill >"$(uelog "${frk%%:*}" fet-reset-on-kill)" 2>&1
why=""
[ "$(cover "$(uelog hit ue-no-track)" machine_check)" = 0 ] && [ "$(cover "$(uelog hit ue-no-track)" ue_recover)" -gt 1 ] || why="$why ue-no-track"
[ "$(field "$(uelog predswap ue-dirty-recover)" check_failures)" -gt 0 ] || why="$why ue-dirty-recover"
grep -q '^CHECK cru: DCU raised a core-fatal UE on ccv_dcu_cru_err, and CRU never took' "$(uelog predswap mce-ignore)" || why="$why mce-ignore"
grep -q '^CHECK cru: warp 0 ended in the machine check with no record (F-MACHINE)' "$(uelog predswap mce-no-record)" || why="$why mce-no-record"
grep -q '^CHECK rau: warp 0 faulted and was never killed' "$(uelog predswap mce-no-kill)" || why="$why mce-no-kill"
grep -q '^CHECK cru: grid [0-9]* killed with cause 0 after CRU.s machine check, not 2' "$(uelog predswap mce-cause-0)" || why="$why mce-cause-0"
grep -q "^CHECK miu: rob tag [0-9]*'s atomic write has no read before it" "$(uelog atom kill-drop-atomic)" || why="$why kill-drop-atomic"
[ "$frk" = none ] || grep -q '^CHECK fet: a free for tier-1 slot [0-9]* checkpoint [0-9]*, which is not live' "$(uelog "${frk%%:*}" fet-reset-on-kill)" || why="$why fet-reset-on-kill(${frk})"
grep -q '^CHECK miu: DCU answered req_id [0-9]*, a read a core-fatal UE withheld' "$(uelog predswap ue-answer)" || why="$why ue-answer"
grep -q '^CHECK miu: DCU answered req_id [0-9]*, a read a core-fatal UE withheld' "$(uelog predlane ue-answer-merge)" || why="$why ue-answer-merge"
if [ -z "$why" ]; then
  say "--break ue-no-track, ue-dirty-recover, mce-*, kill-drop-atomic, ue-answer(-merge): the machine check" "PASS ($([ "$frk" = none ] && echo "9 controls caught; fet-reset-on-kill unreached under this set, MI-170" || echo "10 controls caught"))"
else
  bad "machine-check controls" "not caught:$why"
fi
# PF-66 (TI-830, AR 527): CRU's host_irq, the registered OR of IRQ_PENDING &
# ~IRQ_MASK. vadd with every cause unmasked (CCV_CRU_IRQ_MASK=0) raises it
# after its grid's done; at the mask's reset (all masked) it never rises;
# predswap's machine check raises it by IRQ_PENDING[3] alone (mask 7).
# Control irq-early sets IRQ_PENDING[0] at beat 0, a done that never came:
# the line rises with no cause seen, and CRU's check fails it.
ih="$B/kernel_irq"
CCV_CRU_IRQ_MASK=0 "$SKEL" --kernel build/oracle/vadd/oracle.jsonl >"$ih.on.log" 2>&1
"$SKEL" --kernel build/oracle/vadd/oracle.jsonl >"$ih.off.log" 2>&1
CCV_CRU_IRQ_MASK=7 CCV_DCU_UE_INJECT=1 "$SKEL" --kernel build/oracle/predswap/oracle.jsonl >"$ih.mce.log" 2>&1
CCV_CRU_IRQ_MASK=0 "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break irq-early >"$ih.early.log" 2>&1
if [ "$(field "$ih.on.log" check_failures)" = 0 ] && [ "$(cover "$ih.on.log" host_irq)" -gt 0 ] &&
   [ "$(field "$ih.off.log" check_failures)" = 0 ] && [ "$(cover "$ih.off.log" host_irq)" = 0 ] &&
   [ "$(field "$ih.mce.log" check_failures)" = 0 ] && [ "$(cover "$ih.mce.log" host_irq)" -gt 0 ] &&
   grep -q '^CHECK cru: host_irq high with no unmasked cause' "$ih.early.log"; then
  say "CRU's host_irq: after a grid done, a machine check; never masked (PF-66)" "PASS (vadd, predswap UE 1; control irq-early caught)"
else
  bad "CRU's host_irq (PF-66)" "on: $(cover "$ih.on.log" host_irq) off: $(cover "$ih.off.log" host_irq) mce: $(cover "$ih.mce.log" host_irq) $(grep -m1 '^CHECK' "$ih.mce.log"); control: $(grep -m1 '^CHECK' "$ih.early.log")"
fi

# MIU echoes each memop's RS entry on its completion (OA-23),
# so OOE wakes the entry the completion names with no lookup. An echo of the
# wrong entry is a completion waking another uop's dependants: OOE's check
# names every completion it receives.
"$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break rs-echo >"$B/kernel_rs-echo.log" 2>&1
n=$(grep -c "^CHECK ooe: rob tag [0-9]* completed for RS entry [0-9]*, but its memop named entry [0-9]*" "$B/kernel_rs-echo.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_rs-echo.log" check_failures)" = "$n" ]; then
  say "--break rs-echo: OOE refuses the wrong entry" "PASS ($n completions)"
else
  bad "--break rs-echo" "$n refused: $(grep '^KERNEL' "$B/kernel_rs-echo.log")"
fi
# A done echoes its issue's ROB row (OI-85, OA's rev 282), so OOE sets that
# row's done bit. done-row: RCU echoes the next row, and OOE refuses every
# done, and nothing else fails.
"$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break done-row >"$B/kernel_done-row.log" 2>&1
n=$(grep -c "^CHECK ooe: rob tag [0-9]* done for row [0-9], but its issue named row [0-9]" "$B/kernel_done-row.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_done-row.log" check_failures)" = "$n" ]; then
  say "--break done-row: OOE refuses the wrong row" "PASS ($n dones)"
else
  bad "--break done-row" "$n refused: $(grep '^KERNEL' "$B/kernel_done-row.log")"
fi
# The RCU-only class (branch, ret, predicate logic, pmov, movi: what RCU
# executes alone) completes on its one slot, CCV_DONE_SLOT_RCU, and no other
# class takes it (OA's response OI-93). rcu-done-pool: that class takes the
# lowest free slot of all, as the pool's did, and OOE refuses each such done
# off its slot, and nothing else fails.
# Off its slot such a done also carries fields that slot does not have
# (slot_fields: branch_taken, branch_mask, aux and the lead are
# CCV_DONE_SLOT_RCU's alone), which the sender refuses: both kinds, and
# nothing else.
"$SKEL" --kernel build/oracle/callret/oracle.jsonl --break rcu-done-pool >"$B/kernel_rcu-done-pool.log" 2>&1
n=$(grep -c "^CHECK ooe: rob tag [0-9]* (RCU-only) done on slot [0-4]; the RCU-only class completes on slot" "$B/kernel_rcu-done-pool.log")
sf=$(grep -c "^CHECK ccv_rcu_ooe_done: [a-z_]* is set on slot [0-4]; it is defined only on slots 0x20 (slot_fields)" "$B/kernel_rcu-done-pool.log")
if [ "$n" -gt 0 ] && [ "$sf" -gt 0 ] && [ "$(field "$B/kernel_rcu-done-pool.log" check_failures)" = "$((n + sf))" ]; then
  say "--break rcu-done-pool: OOE refuses an RCU-only done off its slot" "PASS ($n dones, $sf slot fields)"
else
  bad "--break rcu-done-pool" "$n refused, $sf slot fields: $(grep '^KERNEL' "$B/kernel_rcu-done-pool.log")"
fi
# slot_fields (AR rev 260): a field defined only on some slots of a channel
# is zero on the rest, and the sender refuses it set. slot-field-aux sets aux
# on each pool done; each is refused, and nothing else fails.
"$SKEL" --kernel build/oracle/callret/oracle.jsonl --break slot-field-aux >"$B/kernel_slot-field-aux.log" 2>&1
n=$(grep -c "^CHECK ccv_rcu_ooe_done: aux is set on slot [0-46]; it is defined only on slots 0x20 (slot_fields)" "$B/kernel_slot-field-aux.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_slot-field-aux.log" check_failures)" = "$n" ]; then
  say "--break slot-field-aux: the sender refuses a field off its slots" "PASS ($n dones)"
else
  bad "--break slot-field-aux" "$n refused: $(grep '^KERNEL' "$B/kernel_slot-field-aux.log")"
fi
# The branch lead (AR rev 260, RCU spec rev 20): a branch's or call's done
# carries lead_br_taken and lead_br_mask a cycle ahead, equal to the
# payload's branch_taken and branch_mask. lead-corrupt flips the lead's
# taken bit; OOE refuses each branch or call done, and nothing else fails.
"$SKEL" --kernel build/oracle/callret/oracle.jsonl --break lead-corrupt >"$B/kernel_lead-corrupt.log" 2>&1
n=$(grep -c "^CHECK ooe: rob tag [0-9]* branch done's lead (taken [01], mask [0-9a-f]*) is not its payload" "$B/kernel_lead-corrupt.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_lead-corrupt.log" check_failures)" = "$n" ]; then
  say "--break lead-corrupt: OOE refuses a branch lead that is not its done" "PASS ($n dones)"
else
  bad "--break lead-corrupt" "$n refused: $(grep '^KERNEL' "$B/kernel_lead-corrupt.log")"
fi
# The call link (RA-18, RA-30; AR's rev 264): DEC marks a call imm_kind 6,
# OOE puts pc + bytes(ilen) in imm, and RCU writes imm to the link register.
# call-link-literal has DEC send a call's imm_kind as a literal, so imm keeps
# the branch offset; the stub RCU's first CHECK is the link against ccv-sim's.
# The stub only: RI's model takes the link from ccv-sim until it drops its
# interim (RI-7); then the model joins, as ret-held-by-lanes's did.
CCV_RCU_IMPL=stub "$SKEL" --kernel build/oracle/callret/oracle.jsonl --break call-link-literal \
  >"$B/kernel_call-link-literal.log" 2>&1
n=$(grep -c "^CHECK rcu: seq [0-9]* call's link [0-9a-f]* in imm, oracle [0-9a-f]*" "$B/kernel_call-link-literal.log")
if [ "$n" -gt 0 ] && grep -m1 '^CHECK' "$B/kernel_call-link-literal.log" | grep -q "^CHECK rcu: seq [0-9]* call's link"; then
  say "--break call-link-literal (stub): a call's link is OOE's imm" "PASS ($n calls)"
else
  bad "--break call-link-literal" "$n refused: $(grep -m1 '^CHECK' "$B/kernel_call-link-literal.log")"
fi
# The warp collectives (O-85; RA-20, DA tab rev 100, CP-76): coll runs every
# shuffle mode in both index forms, the votes, ballot and the diagonal
# unballot. Each control is one of the readings O-85 ruled out, CP's three
# ccv-sim controls on the stub RCU: shfl-wrap wraps an out-of-range source
# modulo 32 rather than keeping the lane's own; coll-issue-only takes the
# issue mask alone as the participating lanes, dropping the guard;
# unballot-lowest takes every lane's bit from the lowest participating
# lane's rs, RA's first proposal, not the diagonal. Each must fail in RCU's
# own check against ccv-sim, and nothing else may fail.
for b in "shfl-wrap:seq [0-9]* R[0-9]* lane [0-9]* = " "coll-issue-only:seq [0-9]* P[0-9]* = " \
         "unballot-lowest:seq [0-9]* P[0-9]* = "; do
  nm=${b%%:*}; pat=${b#*:}
  CCV_RCU_IMPL=stub "$SKEL" --kernel build/oracle/coll/oracle.jsonl --break "$nm" >"$B/kernel_$nm.log" 2>&1
  n=$(grep -c "^CHECK rcu: $pat" "$B/kernel_$nm.log")
  if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_$nm.log" check_failures)" = "$n" ]; then
    say "--break $nm (stub): a collective O-85 ruled out" "PASS ($n refused)"
  else
    bad "--break $nm" "$n refused: $(grep '^KERNEL' "$B/kernel_$nm.log")"
  fi
done
# R's one GPR write port (RA-16 (a); AR's rev 265, TI's rev 284): params'
# pipe list counts it once for the RCU-only and collective classes
# (CCV_PRF_GPR_WRITE_PORTS 4), which holds only while each writes at A+2.
# r-write-coll-late has the stub RCU's collectives write at A +
# CCV_LAT_COLLECTIVE - 1; RCU refuses every GPR-writing collective (coll's
# eight shuffles and its ballot), and nothing else fails.
CCV_RCU_IMPL=stub "$SKEL" --kernel build/oracle/coll/oracle.jsonl --break r-write-coll-late \
  >"$B/kernel_r-write-coll-late.log" 2>&1
n=$(grep -c "^CHECK rcu: seq [0-9]*, [A-Z_]*, writes its GPR at A+[0-9]*; R's write port is shared only while every R-pipe class writes at A+2 (RA-16 (a))" "$B/kernel_r-write-coll-late.log")
if [ "$n" -eq 9 ] && [ "$(field "$B/kernel_r-write-coll-late.log" check_failures)" = "$n" ]; then
  say "--break r-write-coll-late (stub): R's write port is A+2's alone" "PASS ($n collectives refused)"
else
  bad "--break r-write-coll-late" "$n refused: $(grep '^KERNEL' "$B/kernel_r-write-coll-late.log")"
fi
# O-72's atomics (IS-21; AR-21, V-72): atom runs every RMW form but CAS on
# .global and .shared, most with all 32 lanes on one word, so each runs in
# passes. Each control must fail at its first check, by the check named:
#   atom-one-slot: DEC sends an atomic in one slot; OOE refuses it (OI-80)
#   atom-one-pass: MIU runs every lane in one pass; lane 1 reads the word
#     lane 0 has not yet written, and MIU's read check refuses it
#   atom-lane-old: the lane op writes T back, not the new value; MIU's
#     write check refuses lane 0's
#   atom-no-more: MIU never sets more, so one pass ends the atomic and the
#     lanes left never load; the next store of the old values sends them
#   atom-descending (atomf, CP-81): MIU takes each address's highest lane
#     first; f32 rounding makes lane 31's read differ, the integer RMWs'
#     sums could not
for b in "atom-one-slot:ooe: OI-80: warp 0's atomic (seq [0-9]*) arrives in one decode slot" \
         "atom-one-pass:miu: seq [0-9]* lane 1 loaded " \
         "atom-lane-old:miu: seq [0-9]* lane 0 atomic write " \
         "atom-no-more:miu: seq [0-9]* lane [0-9]* store data " \
         "atom-descending:miu: seq [0-9]* lane 31 loaded "; do
  nm=${b%%:*}; pat=${b#*:}
  k=atom; [ "$nm" = atom-descending ] && k=atomf
  "$SKEL" --kernel build/oracle/$k/oracle.jsonl --break "$nm" >"$B/kernel_$nm.log" 2>&1
  if grep -m1 '^CHECK' "$B/kernel_$nm.log" | grep -q "^CHECK $pat"; then
    say "--break $nm: an atomic O-72 rules out" "PASS ($(field "$B/kernel_$nm.log" check_failures) checks)"
  else
    bad "--break $nm" "first: $(grep -m1 '^CHECK' "$B/kernel_$nm.log")"
  fi
done
# CAS (O-72, IS-21; OI-127): cas runs CAS_G and CAS_S, contended (every
# lane on one word: a chain each lane wins in ascending order, and a word
# one lane wins), uncontended, and guarded on lanes 0-15 so rd and pd merge
# from their old names, every pd read back by a guarded add. DEC puts pd on
# the pair's second slot; OOE's A2 issues it; the lane compares and swaps.
# Each control must fail at its first check, by the check named:
#   cas-pd-first: DEC puts pd on the first slot, which OOE's join does not
#     read, so A2 issues without it: the stub RCU refuses that A2; on the
#     model RCU, pd is never written and its reader's store is refused
#   cas-pd-inverted: the lane drives the compare's opposite as pd: the
#     first CAS's reader stores lane 0's 1 as 0
#   cas-swap-always: the lane swaps whatever the compare says: lane 1 of
#     the one-winner CAS writes 2 over the 1 it should leave
# The default RCU, RI's model, runs cas clean with every kernel; the stub,
# which merges a CAS copy's pd itself, must too.
log="$B/kernel_cas_stub.log"
CCV_RCU_IMPL=stub "$SKEL" --kernel build/oracle/cas/oracle.jsonl >"$log" 2>&1
why=""
for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 violations=0; do
  [ "$(field "$log" "${kv%%=*}")" = "${kv#*=}" ] || why="$why ${kv%%=*}=$(field "$log" "${kv%%=*}")"
done
if [ -z "$why" ]; then
  say "cas on the stub RCU == ccv-sim" "PASS ($(cycles "$log"))"
else
  bad "cas on the stub RCU" "${why# }"
fi
for b in "cas-pd-first:stub:rcu: seq [0-9]*, CAS_G's A2, writes no predicate" \
         "cas-pd-first:model:miu: seq [0-9]* lane 0 store data 00000000, oracle 00000001" \
         "cas-pd-inverted:model:miu: seq [0-9]* lane 0 store data 00000000, oracle 00000001" \
         "cas-swap-always:model:miu: seq [0-9]* lane 1 atomic write 00000002, oracle 00000001"; do
  nm=${b%%:*}; rest=${b#*:}; impl=${rest%%:*}; pat=${rest#*:}
  CCV_RCU_IMPL=$impl "$SKEL" --kernel build/oracle/cas/oracle.jsonl --break "$nm" >"$B/kernel_$nm-$impl.log" 2>&1
  if grep -m1 '^CHECK' "$B/kernel_$nm-$impl.log" | grep -q "^CHECK $pat"; then
    say "--break $nm ($impl RCU): a CAS O-72 rules out" "PASS ($(field "$B/kernel_$nm-$impl.log" check_failures) checks)"
  else
    bad "--break $nm ($impl RCU)" "first: $(grep -m1 '^CHECK' "$B/kernel_$nm-$impl.log")"
  fi
done
# The issue lead (RA-31; OA's rev 307, AR's rev 267): every operand group an
# issue uses is named a cycle ahead, so RCU loads no other. lead-src-clear
# has OOE promise no source on every op; RCU refuses each op that reads one,
# once, and nothing else fails.
"$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break lead-src-clear >"$B/kernel_lead-src-clear.log" 2>&1
n=$(grep -c "^CHECK rcu: seq [0-9]*, [^,]*, reads a source its lead says is unused" "$B/kernel_lead-src-clear.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_lead-src-clear.log" check_failures)" = "$n" ]; then
  say "--break lead-src-clear: RCU refuses a source its lead calls unused" "PASS ($n issues)"
else
  bad "--break lead-src-clear" "$n refused: $(grep '^KERNEL' "$B/kernel_lead-src-clear.log")"
fi
# The A-1 leads of the zero-cycle issue end (RA-43; RA's revs 108-114, OA's
# rev 391). A COPY that differs from its payload is refused by name at RCU
# (lead-copy-corrupt: lead_phys_dst off by one on every lead slot). A MOVED
# lead has no payload left to compare with, so a wrong one must give a
# wrong result: lead-guard-corrupt names the wrong guard predicate, and
# vadd's guarded branch (seq 8) resolves the wrong way; lead-src-corrupt
# names R's wrong first source row, and callret's ret (seq 5) redirects to
# the wrong target. Each runs on both RCUs, RI's model and the stub, behind
# OI's OOE model, and the first two behind the OOE stub too, whose issue is
# built apart from the model's (sim/skel/ooe.cpp). callret does not run on
# the OOE stub, which forms no call's link (RA-18), so lead-src-corrupt runs
# behind the model only.
for pair in model/model model/stub stub/model stub/stub; do
  o=${pair%/*} impl=${pair#*/}
  tag=$([ "$o" = stub ] && echo "OOE stub, $impl RCU" || echo "$impl RCU")
  e=$impl
  l="$B/kernel_lead-copy-corrupt-$o-$impl.log"
  CCV_OOE_IMPL=$o CCV_RCU_IMPL=$e "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break lead-copy-corrupt >"$l" 2>&1
  re="^CHECK rcu: (seq [0-9]+ on [SPR][0-9]*|issue 0x[0-9a-f]+ on slot [0-9]+): lead_phys_dst 0x[0-9a-f]+ differs from its payload's phys_dst"
  n=$(grep -cE "$re" "$l")
  if [ "$n" -gt 0 ] && grep -m1 '^CHECK' "$l" | grep -qE "$re"; then
    say "--break lead-copy-corrupt ($tag): copy refused" "PASS ($n issues)"
  else
    bad "--break lead-copy-corrupt ($tag)" "$n refused; first: $(grep -m1 '^CHECK' "$l")"
  fi
  # lead_phys_src2 is a copy on S0-S3 too (RA's rev 132, OA's rev 403 on
  # RI-31): lead-src2-copy flips a bit of S0's, refused by name.
  l="$B/kernel_lead-src2-copy-$o-$impl.log"
  CCV_OOE_IMPL=$o CCV_RCU_IMPL=$e "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break lead-src2-copy >"$l" 2>&1
  re="^CHECK rcu: (seq [0-9]+ on S0|issue 0x[0-9a-f]+ on slot 0): lead_phys_src2 (0|0x[0-9a-f]+) differs from its payload's phys_src2"
  n=$(grep -cE "$re" "$l")
  if [ "$n" -gt 0 ] && [ "$(field "$l" check_failures)" = "$n" ] && grep -m1 '^CHECK' "$l" | grep -qE "$re"; then
    say "--break lead-src2-copy ($tag): S0's src2 copy refused" "PASS ($n issues)"
  else
    bad "--break lead-src2-copy ($tag)" "$n refused; first: $(grep -m1 '^CHECK' "$l")"
  fi
  # lead_sec_mask is exact (OA's rev 403): zero on a continuation
  # (lead-sec-cont sets one), and the footprint on a lead's slot
  # (lead-sec-superset sets a section beyond R's footprint 0, legal while
  # it was a superset). RI's model RCU still holds only the superset rule
  # (sim/rcu/rcu_core.cpp), so lead-sec-superset runs on the stub RCU.
  l="$B/kernel_lead-sec-cont-$o-$impl.log"
  CCV_OOE_IMPL=$o CCV_RCU_IMPL=$e "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break lead-sec-cont >"$l" 2>&1
  re="^CHECK rcu: seq [0-9]+'s continuation on [SP][0-9] (sets lead_sec_mask; a continuation's enables|carries a lead; a continuation's lead is zero)"
  n=$(grep -cE "$re" "$l")
  if [ "$n" -gt 0 ] && [ "$(field "$l" check_failures)" = "$n" ] && grep -m1 '^CHECK' "$l" | grep -qE "$re"; then
    say "--break lead-sec-cont ($tag): a continuation's mask refused" "PASS ($n slots)"
  else
    bad "--break lead-sec-cont ($tag)" "$n refused; first: $(grep -m1 '^CHECK' "$l")"
  fi
  if [ "$impl" = stub ]; then
    l="$B/kernel_lead-sec-superset-$o.log"
    CCV_OOE_IMPL=$o CCV_RCU_IMPL=stub "$SKEL" --kernel build/oracle/predlane/oracle.jsonl --break lead-sec-superset >"$l" 2>&1
    re="^CHECK rcu: seq [0-9]+, [^:]*: lead_sec_mask [01]+ differs from its footprint [01]+ \\(exact, OA's rev 403\\)"
    n=$(grep -cE "$re" "$l")
    if [ "$n" -gt 0 ] && [ "$(field "$l" check_failures)" = "$n" ] && grep -m1 '^CHECK' "$l" | grep -qE "$re"; then
      say "--break lead-sec-superset ($tag): a superset mask refused" "PASS ($n issues)"
    else
      bad "--break lead-sec-superset ($tag)" "$n refused; first: $(grep -m1 '^CHECK' "$l")"
    fi
  fi
  l="$B/kernel_lead-guard-corrupt-$o-$impl.log"
  CCV_OOE_IMPL=$o CCV_RCU_IMPL=$e "$SKEL" --kernel "$K" --break lead-guard-corrupt >"$l" 2>&1
  if [ "$(field "$l" check_failures)" != 0 ] &&
     grep -m1 '^CHECK' "$l" | grep -q "^CHECK rcu: seq 8 branch taken by"; then
    say "--break lead-guard-corrupt ($tag): wrong branch" "PASS"
  else
    bad "--break lead-guard-corrupt ($tag)" "first: $(grep -m1 '^CHECK' "$l")"
  fi
  [ "$o" = stub ] && continue
  l="$B/kernel_lead-src-corrupt-$impl.log"
  CCV_RCU_IMPL=$e "$SKEL" --kernel build/oracle/callret/oracle.jsonl --break lead-src-corrupt >"$l" 2>&1
  if [ "$(field "$l" check_failures)" != 0 ] && ! grep -q "differs from its payload" "$l" &&
     grep -m1 '^CHECK' "$l" | grep -q "^CHECK fet: seq 5 redirect to"; then
    say "--break lead-src-corrupt ($impl RCU): ret's wrong target" "PASS"
  else
    bad "--break lead-src-corrupt ($impl RCU)" "first: $(grep -m1 '^CHECK' "$l")"
  fi
done
# The SFU result on ccv_lane_rcu_res (RA-16 (b), RA's rev 115): RCU takes
# sfu_valid only for an SFU op it has in flight, from its own descriptor.
# None runs yet, so the lanes drive it 0; sfu-valid-stray has lane 3 drive
# it once, and RCU refuses it by name, on the model pair and the stub pair.
for impl in model stub; do
  env=""; [ "$impl" = stub ] && env="CCV_OOE_IMPL=stub CCV_RCU_IMPL=stub"
  log="$B/kernel_sfu-valid-stray-$impl.log"
  env $env "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break sfu-valid-stray >"$log" 2>&1
  n=$(grep -c "^CHECK rcu: lane 3 sfu_valid with no SFU op in flight (RA-16 (b))$" "$log")
  if [ "$n" = 1 ] && [ "$(field "$log" check_failures)" != 0 ]; then
    say "--break sfu-valid-stray ($impl pair): RCU refuses a stray SFU result" "PASS ($(field "$log" check_failures) checks)"
  else
    bad "--break sfu-valid-stray ($impl pair)" "$n refused: $(grep '^KERNEL' "$log")"
  fi
done
# serial 5 (RA-16 (f), OA's rev 393): C_RECONV, a hint, completes at rename
# with no rename and no issue. ccv-sim at the pin has no semantics for it,
# so no kernel runs one; nop-real-op has DEC give vadd's C_ADD serial 5
# instead, and its sum never reaches the store: MIU refuses the first lane's
# data, on RI's RCU and on the stub. OOE's model only: the S1 stub OOE does
# not run vadd at this pin.
for impl in model stub; do
  log="$B/kernel_nop-real-op-$impl.log"
  CCV_RCU_IMPL=$impl "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break nop-real-op >"$log" 2>&1
  if grep -m1 '^CHECK' "$log" | grep -q "^CHECK miu: seq [0-9]* lane 0 store data 00000000, oracle 00000001$" &&
     [ "$(field "$log" mem_mismatch)" = 32 ]; then
    say "--break nop-real-op ($impl RCU): serial 5 never runs" "PASS ($(field "$log" check_failures) checks)"
  else
    bad "--break nop-real-op ($impl RCU)" "first: $(grep -m1 '^CHECK' "$log"); $(grep '^KERNEL' "$log")"
  fi
done
# Register pmov (Format K 63; OA's rev 396): predicate logic on R, pd = ps0
# under its negate, merged on the issue mask. The pinned compiler emits none
# (its predicate copy is por pd, ps, ps), so CCV_DEC_POR_COPY_AS_PMOV=1 has
# DEC decode predlane's copy (seq 7, por P1, P0, P0 under lanes 16-31) as
# pmov: the run must still be ccv-sim's, and with pmov-negate RCU inverts
# ps0's negate and refuses its own P1, on RI's RCU and on the stub.
for impl in model stub; do
  log="$B/kernel_pmov-copy-$impl.log"
  CCV_DEC_POR_COPY_AS_PMOV=1 CCV_RCU_IMPL=$impl "$SKEL" --kernel build/oracle/predlane/oracle.jsonl >"$log" 2>&1
  if [ "$(field "$log" finished)" = 1 ] && [ "$(field "$log" check_failures)" = 0 ]; then
    say "predlane's copy as register pmov ($impl RCU) == ccv-sim" "PASS"
  else
    bad "predlane's copy as register pmov ($impl RCU)" "first: $(grep -m1 '^CHECK' "$log"); $(grep '^KERNEL' "$log")"
  fi
  log="$B/kernel_pmov-negate-$impl.log"
  CCV_DEC_POR_COPY_AS_PMOV=1 CCV_RCU_IMPL=$impl "$SKEL" --kernel build/oracle/predlane/oracle.jsonl --break pmov-negate >"$log" 2>&1
  if grep -m1 '^CHECK' "$log" | grep -q "^CHECK rcu: seq 7 P1 = ffffffff, oracle 0000ffff$"; then
    say "--break pmov-negate ($impl RCU): pmov's negate inverted" "PASS ($(field "$log" check_failures) checks)"
  else
    bad "--break pmov-negate ($impl RCU)" "first: $(grep -m1 '^CHECK' "$log"); $(grep '^KERNEL' "$log")"
  fi
  # RA 119: pmov's ps1 repeats its ps0; pmov-ps1 has DEC send ps1 with ps0's
  # negate flipped, and RCU must refuse it.
  log="$B/kernel_pmov-ps1-$impl.log"
  CCV_DEC_POR_COPY_AS_PMOV=1 CCV_RCU_IMPL=$impl "$SKEL" --kernel build/oracle/predlane/oracle.jsonl --break pmov-ps1 >"$log" 2>&1
  if grep -m1 '^CHECK' "$log" | grep -q "^CHECK rcu: seq 7: pmov's ps1 ([0-9]*) is not its ps0 ([0-9]*)$"; then
    say "--break pmov-ps1 ($impl RCU): RCU refuses ps1 != ps0" "PASS ($(field "$log" check_failures) checks)"
  else
    bad "--break pmov-ps1 ($impl RCU)" "first: $(grep -m1 '^CHECK' "$log"); $(grep '^KERNEL' "$log")"
  fi
done
# The RCU selector (RI-8, RA-38 (a)): RI's model is the default behind the
# RCU ports since M0 (RA's rev 68), and logs its events; CCV_RCU_IMPL=stub
# puts the stub there, which logs none.
ev="$B/rcu-model-ev.log"; rm -f "$ev"
CCV_RCU_EVLOG="$ev" "$SKEL" --kernel build/oracle/vadd/oracle.jsonl >"$B/kernel_rcu-model.log" 2>&1
nm=$( [ -s "$ev" ] && wc -l <"$ev" || echo 0 ); rm -f "$ev"
CCV_RCU_IMPL=stub CCV_RCU_EVLOG="$ev" "$SKEL" --kernel build/oracle/vadd/oracle.jsonl >"$B/kernel_rcu-stub.log" 2>&1
if [ "$nm" -gt 0 ] && [ ! -e "$ev" ]; then
  say "CCV_RCU_IMPL: model by default, stub when asked" "PASS ($nm model events)"
else
  bad "CCV_RCU_IMPL" "model events $nm; stub log $( [ -e "$ev" ] && echo written || echo absent)"
fi
# pmov.imm writes only the issue-mask lanes (RA-19; ccv-sim at b83777e):
# pmovdiv runs it on lanes 0-15 with P2 all ones, so lanes 16-31 keep theirs.
# pmov-all-lanes writes all 32, and the oracle's P2 must refuse it. RI's
# model has the break (ba3549b, TI's rev 319), so it runs on the default.
"$SKEL" --kernel build/oracle/pmovdiv/oracle.jsonl --break pmov-all-lanes >"$B/kernel_pmov-all-lanes.log" 2>&1
if grep -q "^CHECK rcu: seq [0-9]* P2 = 00000000, oracle ffff0000$" "$B/kernel_pmov-all-lanes.log" &&
   [ "$(field "$B/kernel_pmov-all-lanes.log" check_failures)" = 1 ]; then
  say "--break pmov-all-lanes: pmov.imm keeps the inactive lanes" "PASS (P2 ffff0000 refused as 0)"
else
  bad "--break pmov-all-lanes" "$(grep -m1 '^CHECK' "$B/kernel_pmov-all-lanes.log"); $(grep '^KERNEL' "$B/kernel_pmov-all-lanes.log")"
fi

# Notices (OA-23; AR's response TI-23): DCU promises a refill
# CCV_LAT_FILL_NOTICE cycles after its notice lands, MIU a completion
# CCV_LAT_CMPL_HINT cycles after its hint, each on the same slot with the
# same key fields, and the bank's ccv_common_chk_notice holds them to it. The
# runs above reach both (fill_notice, cmpl_hint); here each promise is broken
# both ways, and only the checker that guards it fires.
for spec in late-refill:dcu_miu_fill_ntc:on_time notice-wrong-id:dcu_miu_fill_ntc:same_keys \
            late-cmpl:miu_ooe_cmpl_hint:on_time hint-wrong-tag:miu_ooe_cmpl_hint:same_keys; do
  brk=${spec%%:*}; rest=${spec#*:}; chan=${rest%%:*}; prop=${rest#*:}
  env $NOTICE_ON "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break "$brk" >"$B/kernel_$brk.log" 2>&1
  n=$(grep -c "u_${chan}_notice_s[0-9]*\.g_${prop}_as" "$B/kernel_$brk.log")
  if [ "$n" -gt 0 ]; then
    say "--break $brk: $chan $prop" "PASS ($n)"
  else
    bad "--break $brk" "no $prop on $chan: $(grep '^KERNEL' "$B/kernel_$brk.log")"
  fi
done
# A declared payload rule (schema payload_rules; MA rev 268, TI-629): the
# hint's safe requires its no_hit, and the bank's payload_rule holds every
# message to it. vadd's three refill hints carry no_hit 0; --break
# safe-on-refill sets safe on them, and each must be caught.
env $NOTICE_ON "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break safe-on-refill >"$B/kernel_safe-on-refill.log" 2>&1
n=$(grep -c "u_miu_ooe_cmpl_hint_s[0-9]*\.g_payload_rule_as" "$B/kernel_safe-on-refill.log")
v=$(field "$B/kernel_safe-on-refill.log" violations)
if [ "$n" -gt 0 ] && [ "${v:-0}" -gt 0 ]; then
  say "--break safe-on-refill: miu_ooe_cmpl_hint payload_rule" "PASS ($n; violations=$v)"
else
  bad "--break safe-on-refill" "no payload_rule on miu_ooe_cmpl_hint: $(grep '^KERNEL' "$B/kernel_safe-on-refill.log")"
fi
# A declared level hold (schema level_hold; AR 497, MI-141, TI-718): with
# DCU's slot_guar at MIU's input in t - 2, MIU sends no lookup in t. The bin
# table runs vadd6 under CCV_DCU_FORCE_SLOT_GUAR=1 clean, lookups held
# (slot_guar_held); --break miu-ignores-level sends them anyway, and the
# bank's level_hold must catch it.
CCV_DCU_FORCE_SLOT_GUAR=1 "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl --break miu-ignores-level >"$B/kernel_miu-ignores-level.log" 2>&1
n=$(grep -c "u_miu_dcu_req_hold\.g_level_hold_as" "$B/kernel_miu-ignores-level.log")
v=$(field "$B/kernel_miu-ignores-level.log" violations)
if [ "$n" -gt 0 ] && [ "${v:-0}" -gt 0 ]; then
  say "--break miu-ignores-level: miu_dcu_req level_hold" "PASS ($n; violations=$v)"
else
  bad "--break miu-ignores-level" "no level_hold on miu_dcu_req: $(grep '^KERNEL' "$B/kernel_miu-ignores-level.log")"
fi
# A discard spares a load sent safe (TI-627, MI-62, MI-64): under
# CCV_MIU_SAFE=1 the stub marks a global load safe past its fault checks and
# keeps it through a demotion's discard. stream under MLC demotion runs clean
# so; --break discard-after-safe discards it anyway, and the check fails.
# Its memory at CCV_TB_LATENCY=100: since MA-50's 80 memop records (DA rev
# 137) the stub's misses no longer queue behind 8, and at the placeholder's
# 10 cycles no load holds the ROB head past 50, so nothing demotes.
SAFE_ENV="CCV_MIU_SAFE=1 CCV_OOE_CONFIG=demote_mlc_miss=50 CCV_RAU_DEMOTE=mlc CCV_TB_LATENCY=100"
env $SAFE_ENV "$SKEL" --kernel build/oracle/stream/oracle.jsonl >"$B/kernel_safe-discard.log" 2>&1
env $SAFE_ENV "$SKEL" --kernel build/oracle/stream/oracle.jsonl --break discard-after-safe >"$B/kernel_discard-after-safe.log" 2>&1
c0=$(field "$B/kernel_safe-discard.log" check_failures)
v0=$(field "$B/kernel_safe-discard.log" violations)
f0=$(field "$B/kernel_safe-discard.log" finished)
c1=$(field "$B/kernel_discard-after-safe.log" check_failures)
if [ "$f0" = 1 ] && [ "${c0:-1}" = 0 ] && [ "${v0:-1}" = 0 ] && [ "${c1:-0}" -gt 0 ]; then
  say "stream CCV_MIU_SAFE=1 demoted; --break discard-after-safe" "PASS (clean; caught, check_failures=$c1)"
else
  bad "CCV_MIU_SAFE=1 discard" "clean: $(grep '^KERNEL' "$B/kernel_safe-discard.log"); break: $(grep '^KERNEL' "$B/kernel_discard-after-safe.log")"
fi
# The swap (TI-24; Daniel, 2026-10-21): RAU demotes a warp whose head load
# is outstanding past CCV_DEMOTION_THRESHOLD_MLC (CCV_RAU_DEMOTE=mlc, OOE's
# trigger), parks it in PCA, and restores it into the next free tier-1
# slot, the oldest ready warp first. A warp that parks is checked where it
# parked: PCA's rows, predicates and each lane's PC against ccv-sim's state
# after the instructions it retired. Restored, it resumes at that boundary
# and must still end where ccv-sim does. Every kernel passes so; stall and
# swap (six warps, four slots) are held to the whole round trip.
# The testbench's latency, CCV_TB_LATENCY +- CCV_TB_JITTER drawn per answer
# from CCV_TB_SEED (DA rev 132, AR 412 (1)): with jitter on, a later Get's
# answer overtakes an earlier one's (tb_overtaken) and transp4 still ends as
# ccv-sim does; the control is the same run at jitter 0, where none may.
tbo=$(cover "$B/kernel_transp4.log" tb_overtaken)
tbl="$B/kernel_transp4_jitter0.log"
CCV_TB_JITTER=0 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$tbl" 2>&1
w=$(ok "$tbl" tb_overtaken=0)
if [ "${tbo:-0}" -gt 0 ] 2>/dev/null && grep -q "^TESTBENCH latency=20 jitter=5 seed=1" "$B/kernel_transp4.log" && [ -z "$w" ]; then
  say "testbench 20+-5: answers reorder, and not at jitter 0" "PASS (transp4 tb_overtaken=$tbo; 0 at jitter 0)"
else
  bad "testbench 20+-5: answers reorder, and not at jitter 0" "tb_overtaken=${tbo:-none} at 20+-5; jitter 0: ${w:-clean} $(grep -m1 '^TESTBENCH' "$B/kernel_transp4.log")"
fi
# The swap class (AR 412 (2)): more warps than tier-1 slots (vadd6, six
# CTAs of a warp over CCV_TIER1_WARPS 4, nothing in the slow regions) at
# CCV_TB_LATENCY=1000 under the MLC-miss trigger: it ends as ccv-sim does,
# demotes on misses and restores every warp it parks, and a demoted warp's
# tier-1 slot is refilled by a parked warp's restore (slot_refill_parked).
# The control is the same run at the testbench's 20+-5: memop-credit
# contention among six warps still demotes once there (seed 1; TI-545), so
# the claim is that the long latency demotes more, and the control fails it.
sl="$B/kernel_vadd6_swapclass.log"; sc="$B/kernel_vadd6_swapclass20.log"
CCV_TB_LATENCY=1000 CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl --cycles 400000 >"$sl" 2>&1
CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl >"$sc" 2>&1
swc() {   # $1 log, $2 baseline demotions: the class's claim, or why not
  local d; d=$(cover "$1" demote)
  local w; w=$(ok "$1" restored="$d" parked="$d")
  [ "${d:-0}" -gt "${2:-0}" ] 2>/dev/null || w="$w demote=${d:-none} (not over ${2:-0})"
  [ "$(cover "$1" slot_refill_parked)" -gt 0 ] 2>/dev/null || w="$w slot_refill_parked=$(cover "$1" slot_refill_parked)"
  echo "${w# }"
}
d20=$(cover "$sc" demote)
w=$(swc "$sl" "$d20"); wc=$(swc "$sc" "$d20")
if [ -z "$w" ] && [ -n "$wc" ]; then
  say "swap class: vadd6 at latency 1000" "PASS ($(cover "$sl" demote) demoted and restored, slot_refill_parked=$(cover "$sl" slot_refill_parked); at 20+-5 it fails: $wc)"
else
  bad "swap class: vadd6 at latency 1000" "${w:-clean}; control at 20+-5: ${wc:-passed, which it must not}"
fi
# The swap class's required control (AR 417): the same run at latency 1000
# with both demotion thresholds raised above the latency through their CSRs
# (the OOE model's demote_mlc_miss and demote_fallback, which stand for
# CCV_DEMOTION_THRESHOLD_MLC's and CCV_DEMOTION_THRESHOLD's), so no load is
# outstanding long enough to trigger: it still ends as ccv-sim does, nothing
# demotes, parks, restores or refills a slot, and the class check fails.
st="$B/kernel_vadd6_swapclass_thr.log"
CCV_TB_LATENCY=1000 CCV_RAU_DEMOTE=mlc CCV_OOE_CONFIG=demote_mlc_miss=2000,demote_fallback=2000 \
  "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl --cycles 400000 >"$st" 2>&1
w=$(ok "$st" demote=0 parked=0 restored=0 slot_refill_parked=0); wt=$(swc "$st" "$d20")
if [ -z "$w" ] && [ -n "$wt" ]; then
  say "swap class control: thresholds 2000 at 1000" "PASS (no demotion, restore or slot refill; the class check fails: $wt)"
else
  bad "swap class control: thresholds 2000 at 1000" "${w:-clean}; class check: ${wt:-passed, which it must not}"
fi
# The read class (AR 412 (3)): stream, four warps reading 512 lines, at
# CCV_TB_LATENCY=1000 with the default jitter. tools/read-class.py reports
# its sustained B/cycle after warm-up against the bar of 4.00 (OA 583, DA
# rev 139: the 4-warp stream at 1,000; it fails once the MIU and DCU models
# are the default past M0), each read-path queue's peak against its cap, and the longest hold
# against CCV_P_TIMEOUT_MEM: a tracked performance target, never a failure
# here. Only a broken measurement fails, and so must its control: the same
# run with MLC warm (CCV_MLC_WARM=1), whose reads never reach the testbench,
# so no line is measured.
rcl="$B/kernel_stream_readclass.log"; rcw="$B/kernel_stream_readclass_warm.log"
CCV_TB_LATENCY=1000 "$SKEL" --kernel build/oracle/stream/oracle.jsonl --cycles 400000 >"$rcl" 2>&1
CCV_MLC_WARM=1 CCV_TB_LATENCY=1000 "$SKEL" --kernel build/oracle/stream/oracle.jsonl --cycles 400000 >"$rcw" 2>&1
w=$(ok "$rcl"); rc=$(python3 tools/read-class.py "$rcl"); rcs=$?
rcc=$(python3 tools/read-class.py "$rcw"); rccs=$?
if [ -n "$w" ] || [ $rcs != 0 ]; then
  bad "read class: stream at latency 1000" "${w:-clean}; $rc"
elif [ $rccs = 0 ]; then
  bad "read class: stream at latency 1000" "control (MLC warm) measured, which it must not: $rcc"
else
  echo "$rc"
  say "read class: stream at latency 1000, measured" "PASS (reported above; control with MLC warm: ${rcc#READ-CLASS })"
fi
# RA-164, AR 431/432: RAU reserves a PCA place at demote, not at drained,
# and PCA has spares (CCV_PCA_PLACES = CCV_PARKED_WARPS + 3 since DA rev
# 139; one when this was written, PI-1 (6)). A demotion
# took its place only at drained, and only a restore frees one, so at full
# occupancy (gtw32: 4 slots, 28 places, 32 warps) a swap's demotion waited
# on the very restore its slot was to make room for. The swap class run
# again with RAU's places overridden (CCV_RAU_PLACES, a test override of
# CCV_PCA_PLACES): at 3, vadd6's 6 warps are 4 resident + 2 parked + the
# spare, and a demotion goes into the spare (demote_spare); at 2 there is
# no spare, and RAU declines a demotion for want of a place
# (demote_no_place). Both end clean. Control demote-no-place at 2: RAU
# demotes anyway, and drained finds PCA full.
pls="$B/kernel_vadd6_places3.log"; pl="$B/kernel_vadd6_places2.log"; plc="$B/kernel_vadd6_places2_brk.log"
CCV_RAU_PLACES=3 CCV_TB_LATENCY=1000 CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl --cycles 400000 >"$pls" 2>&1
CCV_RAU_PLACES=2 CCV_TB_LATENCY=1000 CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl --cycles 400000 >"$pl" 2>&1
CCV_RAU_PLACES=2 CCV_TB_LATENCY=1000 CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl --cycles 400000 --break demote-no-place >"$plc" 2>&1
w=$(ok "$pls" restored="$(cover "$pls" demote)" parked="$(cover "$pls" demote)")
[ "$(cover "$pls" demote_spare)" -gt 0 ] 2>/dev/null || w="$w places3:demote_spare=$(cover "$pls" demote_spare)"
w2=$(ok "$pl" restored="$(cover "$pl" demote)" parked="$(cover "$pl" demote)")
[ -n "$w2" ] && w="$w places2:$w2"
[ "$(cover "$pl" demote_no_place)" -gt 0 ] 2>/dev/null || w="$w places2:demote_no_place=$(cover "$pl" demote_no_place)"
if [ -n "${w# }" ]; then
  bad "RA-164: vadd6 at 3 and 2 places, a place reserved at demote" "${w# }"
elif ! grep -q "^CHECK rau: warp [0-9]* drained, and PCA has no free place" "$plc"; then
  bad "--break demote-no-place" "a demotion without a place was not caught: $(grep '^KERNEL' "$plc")"
else
  say "RA-164: vadd6 at 3 and 2 places, a place reserved at demote" "PASS (demote_spare=$(cover "$pls" demote_spare) at 3, demote_no_place=$(cover "$pl" demote_no_place) at 2; demote-no-place: PCA full at drained)"
fi
# AR 457, DA rev 139: RAU's migrations overlap by default, up to
# CCV_RAU_MIG_MAX in flight (CCV_TIER1_WARPS), demotions and the restore
# counted alike, and MLC demotion follows the occmo3 rule. vadd6 at latency
# 1000 (6 warps, 4 slots), at the stub's defaults (the pins above unset),
# demotes by occupancy with migrations overlapping
# (occmo3_by_occupancy, rau_mig_overlap); at CCV_RAU_MIG_MAX=1 RAU declines
# past the cap (rau_mig_cap); stream (4 warps, never more than the slots)
# declines every trigger until a warp's memops_out reaches
# CCV_P_RAU_MO_THRESH (occmo3_declined). All end clean. Control
# rau-mig-over-cap at CCV_RAU_MIG_MAX=1: RAU starts past the cap, and the
# in-flight check refuses it.
ocm="$B/kernel_vadd6_occmo3.log"; ocm1="$B/kernel_vadd6_migmax1.log"; ocmc="$B/kernel_vadd6_migmax1_brk.log"; ocs="$B/kernel_occmo3_declined.log"
env -u CCV_RAU_RULE -u CCV_RAU_CONCURRENT -u CCV_RAU_MIG_MAX -u CCV_RAU_DEMOTE CCV_TB_LATENCY=1000 "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl --cycles 400000 >"$ocm" 2>&1
env -u CCV_RAU_RULE -u CCV_RAU_CONCURRENT -u CCV_RAU_MIG_MAX -u CCV_RAU_DEMOTE CCV_RAU_MIG_MAX=1 CCV_TB_LATENCY=1000 "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl --cycles 400000 >"$ocm1" 2>&1
env -u CCV_RAU_RULE -u CCV_RAU_CONCURRENT -u CCV_RAU_MIG_MAX -u CCV_RAU_DEMOTE CCV_RAU_MIG_MAX=1 CCV_TB_LATENCY=1000 "$SKEL" --kernel build/oracle/vadd6/oracle.jsonl --cycles 400000 --break rau-mig-over-cap >"$ocmc" 2>&1
# occmo3_declined is reached under the PCA stub's restore timing: the model
# restores sooner and no CCV_TB_LATENCY reaches it (PI-13, TI-774), and the
# bin is RAU's, so this one run pins the stub. lnorm1 declines under the stub
# models (74) as under the MIU model (IMPL_PINS, MI-186); stream, the stub's
# kernel until RI-107, lost its one decline under RCU's corrected demote pick
# (re:OI-398).
ock=$(impl_pins occmo3-declined kernel=lnorm1); ock=${ock#kernel=}
env -u CCV_RAU_RULE -u CCV_RAU_CONCURRENT -u CCV_RAU_MIG_MAX -u CCV_RAU_DEMOTE CCV_PCA_IMPL=stub CCV_TB_LATENCY=1000 "$SKEL" --kernel "build/oracle/$ock/oracle.jsonl" --cycles 400000 >"$ocs" 2>&1
w=$(ok "$ocm" occmo3_by_occupancy="$(cover "$ocm" occmo3_by_occupancy)" rau_mig_overlap="$(cover "$ocm" rau_mig_overlap)")
w1=$(ok "$ocm1" rau_mig_cap="$(cover "$ocm1" rau_mig_cap)"); [ -n "$w1" ] && w="$w migmax1:$w1"
ws=$(ok "$ocs" occmo3_declined="$(cover "$ocs" occmo3_declined)"); [ -n "$ws" ] && w="$w $ock:$ws"
for b in occmo3_by_occupancy:$ocm rau_mig_overlap:$ocm rau_mig_cap:$ocm1 occmo3_declined:$ocs; do
  [ "$(cover "${b#*:}" "${b%%:*}")" -gt 0 ] 2>/dev/null || w="$w ${b%%:*}=$(cover "${b#*:}" "${b%%:*}")"
done
if [ -n "${w# }" ]; then
  bad "AR 457/DA rev 139: concurrent RAU, occmo3" "${w# }"
elif ! grep -q "^CHECK rau: [0-9]* migrations in flight, past CCV_RAU_MIG_MAX" "$ocmc"; then
  bad "--break rau-mig-over-cap" "migrations past the cap were not caught: $(grep '^KERNEL' "$ocmc")"
else
  say "AR 457/DA rev 139: concurrent RAU, occmo3" "PASS (vadd6: by_occupancy=$(cover "$ocm" occmo3_by_occupancy) overlap=$(cover "$ocm" rau_mig_overlap); MIG_MAX=1: cap=$(cover "$ocm1" rau_mig_cap); $ock: declined=$(cover "$ocs" occmo3_declined); rau-mig-over-cap caught)"
fi
# PCA's control pca-interleave (WA's test plan A2; PI 774980f5): a restore's
# row 16 is held while the next restore's rows go out, so two restores'
# rows interleave on ccv_pca_rcu_mig. RCU refuses a row of another warp
# before the restoring warp's predicate row (RA-28 (b)); which message
# catches it is TI's (RI-85 (16)). It needs restores queued behind each
# other: stream at latency 1000 under WI's RAU model at the defaults (the
# stub declines stream's triggers). The clean run's claim is no interleave
# and no GPR mismatch; its OOE V-64 reports under concurrent migration are
# OI's (OA 605 (4)), not this control's.
ilv="$B/kernel_stream_rau-model.log"; ilvb="$B/kernel_stream_pca-interleave.log"
env -u CCV_RAU_RULE -u CCV_RAU_CONCURRENT -u CCV_RAU_MIG_MAX -u CCV_RAU_DEMOTE CCV_RAU_IMPL=model CCV_TB_LATENCY=1000 "$SKEL" --kernel build/oracle/stream/oracle.jsonl --cycles 400000 >"$ilv" 2>&1
env -u CCV_RAU_RULE -u CCV_RAU_CONCURRENT -u CCV_RAU_MIG_MAX -u CCV_RAU_DEMOTE CCV_RAU_IMPL=model CCV_TB_LATENCY=1000 "$SKEL" --kernel build/oracle/stream/oracle.jsonl --cycles 400000 --break pca-interleave >"$ilvb" 2>&1
ilvre='^CHECK rcu: restore of warp [0-9]*: a row of warp [0-9]* before its predicate row'
n0=$(grep -c "$ilvre" "$ilv"); n=$(grep -c "$ilvre" "$ilvb")
if [ "$(field "$ilv" finished)" != 1 ] || [ "$(field "$ilv" gpr_mismatch)" != 0 ] || [ "$n0" != 0 ]; then
  bad "stream, RAU model, latency 1000: no interleave" "$(grep '^KERNEL' "$ilv"); $n0 interleaved rows"
elif [ "$n" -gt 0 ]; then
  say "--break pca-interleave: RCU refuses the row" "PASS ($n rows; clean run none)"
else
  bad "--break pca-interleave" "interleaved restore rows went unnoticed: $(grep '^KERNEL' "$ilvb")"
fi
# Decode-queue credits across a demotion (OA 463, OI-195; AR 395 (3)): OOE
# holds each returned credit decq_credit_lag cycles (a scenario knob, 0 the
# design), so lnorm1's MLC demotions under the MIU model start while credits
# are still out and FET's full-credit wait holds the migration
# (mig_credit_wait). --break mig-before-credits sends on the migration
# alone, and OOE refuses the slot's next warp with credits still held. The
# same kernel at the design's lag is MI-11's line: parked, clean.
mcl="$B/kernel_lnorm1_credit_lag.log"; mclb="$B/kernel_lnorm1_mig-before-credits.log"; mi11="$B/kernel_lnorm1_mlc_miu.log"
CCV_MIU_IMPL=model CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl >"$mi11" 2>&1
CCV_MIU_IMPL=model CCV_RAU_DEMOTE=mlc CCV_OOE_CONFIG=decq_credit_lag=512 "$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl --cycles 200000 >"$mcl" 2>&1
CCV_MIU_IMPL=model CCV_RAU_DEMOTE=mlc CCV_OOE_CONFIG=decq_credit_lag=512 "$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl --cycles 200000 --break mig-before-credits >"$mclb" 2>&1
w=$(ok "$mi11"); [ "$(cover "$mi11" parked)" -gt 0 ] 2>/dev/null || w="$w parked=$(cover "$mi11" parked)"
w1=$(ok "$mcl"); [ "$(cover "$mcl" mig_credit_wait)" -gt 0 ] 2>/dev/null || w1="$w1 mig_credit_wait=$(cover "$mcl" mig_credit_wait)"
n=$(grep -c "^CHECK ooe: slot [0-9]* goes to warp [0-9]* with [0-9]* decode-queue credits of warp -\?[0-9]* still held" "$mclb")
if [ -n "$w" ]; then
  bad "MI-11: lnorm1, MIU model, MLC demotion" "$w"
elif [ -n "$w1" ]; then
  bad "OA 463: lnorm1, credits returned 512 late" "$w1"
elif [ "$n" -eq 0 ]; then
  bad "--break mig-before-credits" "a migration sent with credits out went unnoticed: $(grep '^KERNEL' "$mclb")"
else
  say "OA 463: a migration waits on its credits" "PASS (lnorm1 parked=$(cover "$mi11" parked); lag 512 waits=$(cover "$mcl" mig_credit_wait); mig-before-credits: $n CHECKs)"
fi
# DCU's prefetcher's count of prefetches in flight (MA-70, DI-192 (d),
# DI-195): stream under both models with the prefetcher on ends clean, and
# DCU holds each bank's count to the prefetches it has live. The control
# dcu-pf-late-keeps-count keeps a late prefetch counted, and DCU's own
# check refuses the count (clean prints none). stream, not gather (DI-221):
# at the RTL's trigger delay, 13 (MA rev 544), gather has no late prefetch.
pfl="$B/kernel_stream_pf.log"; pflb="$B/kernel_stream_dcu-pf-late-keeps-count.log"
CCV_DCU_IMPL=model CCV_MIU_IMPL=model CCV_DCU_PF=1 "$SKEL" --kernel build/oracle/stream/oracle.jsonl >"$pfl" 2>&1
CCV_DCU_IMPL=model CCV_MIU_IMPL=model CCV_DCU_PF=1 "$SKEL" --kernel build/oracle/stream/oracle.jsonl --break dcu-pf-late-keeps-count >"$pflb" 2>&1
pfre='^CHECK dcu: bank [0-9]* counts [0-9]* prefetches in flight, [0-9]* live (MA-70)'
w=$(ok "$pfl"); n0=$(grep -c "$pfre" "$pfl"); n=$(grep -c "$pfre" "$pflb")
if [ -n "$w" ] || [ "$n0" != 0 ]; then
  bad "stream, prefetcher on (MA-70)" "${w# }; $n0 count CHECKs"
elif [ "$n" -eq 0 ]; then
  bad "--break dcu-pf-late-keeps-count" "a late prefetch kept counted went unnoticed: $(grep '^KERNEL' "$pflb")"
else
  say "stream, prefetcher on: its in-flight count" "PASS (dcu-pf-late-keeps-count: $n CHECKs)"
fi
# CRU writes DCU's prefetcher settings as the host would (AR 512, TI-783):
# each register a CCV_DCU_PF* setting names is read, its fields set,
# written and read back on ccv_cru_dcu_cfg. gather under both models with
# settings in PF_CTRL, PF_SHAPE and PF_THROTTLE: three writes, three
# read-backs, clean. DCU's model reads the same settings at its reset, so
# the probe (CCV_CRU_CFG_PROBE=1) moves PF_SHAPE's distance and back; under
# --break cru-cfg-no-write no write goes, and the read-back refuses it.
cfl="$B/kernel_gather_cru_cfg.log"; cfp="$B/kernel_vadd_cru_cfg_probe.log"; cfb="$B/kernel_vadd_cru-cfg-no-write.log"
CCV_DCU_IMPL=model CCV_MIU_IMPL=model CCV_DCU_PF=1 CCV_DCU_PF_DISTANCE=8 CCV_DCU_PF_EPOCH=2048 "$SKEL" --kernel build/oracle/gather/oracle.jsonl >"$cfl" 2>&1
CCV_DCU_IMPL=model CCV_CRU_CFG_PROBE=1 "$SKEL" --kernel "$K" >"$cfp" 2>&1
CCV_DCU_IMPL=model CCV_CRU_CFG_PROBE=1 "$SKEL" --kernel "$K" --break cru-cfg-no-write >"$cfb" 2>&1
w=$(ok "$cfl" cru_cfg_write=3 cru_cfg_readback=3); wp=$(ok "$cfp" cru_cfg_write=2 cru_cfg_readback=2)
n=$(grep -c "^CHECK cru: DCU config register 0x01 reads [0-9a-f]* after CRU wrote" "$cfb")
if [ -n "$w$wp" ]; then
  bad "CRU writes DCU's prefetcher settings" "gather:${w:- ok}; probe:${wp:- ok}"
elif [ "$n" -eq 0 ]; then
  bad "--break cru-cfg-no-write" "a write that never went read back as written: $(grep '^KERNEL' "$cfb")"
else
  say "CRU writes DCU's prefetcher settings" "PASS (3 written and read back; probe 2; cru-cfg-no-write: $n CHECK)"
fi
# A warp drained before it retired anything keeps its launch PC (OA 469,
# pc_kept): RAU restores it at the PC it launched with, not the drained
# report's. Demoted at cycle 11, transp4 and narrowadd keep it
# (pc_kept_launch) and end == ccv-sim; rau-pc-from-drained takes the
# report's PC instead, and the parked check refuses the resume.
for k in transp4 narrowadd; do
  pk="$B/kernel_${k}_at11.log"; pkb="$B/kernel_${k}_rau-pc-from-drained.log"
  CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:11 "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --cycles 20000 >"$pk" 2>&1
  CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:11 "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --cycles 20000 --break rau-pc-from-drained >"$pkb" 2>&1
  w=$(ok "$pk"); [ "$(cover "$pk" pc_kept_launch)" -gt 0 ] 2>/dev/null || w="$w pc_kept_launch=$(cover "$pk" pc_kept_launch)"
  n=$(grep -c "^CHECK parked warp [0-9]* resumes at" "$pkb")
  if [ -n "$w" ]; then
    bad "$k demoted at 11: the launch PC kept" "$w"
  elif [ "$n" -eq 0 ]; then
    bad "--break rau-pc-from-drained ($k)" "a resume at the drained PC went unnoticed: $(grep '^KERNEL' "$pkb")"
  else
    say "$k demoted at 11: the launch PC kept" "PASS (pc_kept_launch=$(cover "$pk" pc_kept_launch); rau-pc-from-drained: $n CHECKs)"
  fi
done
# MA-25: DCU's per-bank credits. MIU holds CCV_DCU_BANK_QDEPTH entry credits
# and CCV_DCU_BANK_STDATA store-data credits a bank, sends a lookup only with
# its entry credit and a store only with both, and DCU returns them on
# ccv_dcu_miu_cred as entries leave and writes finish. At the defaults no
# kernel here holds, so the hold is driven small (both stubs, and the DCU
# model, read the same overrides): every run == ccv-sim, a request held for a
# credit later sent (credit_hold_then_sent), and every lookup's entry credit
# home (dcu_ent_ret == dcu_lookups).
bank_ok() {   # $1 label, $2 kernel, then env; one line each
  local label=$1 k=$2 log w h e l; shift 2
  log="$B/kernel_bank_$(printf %s "$label" | tr -c 'A-Za-z0-9' _).log"
  env "$@" "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$log" 2>&1
  w=$(ok "$log"); h=$(cover "$log" credit_hold_then_sent); e=$(cover "$log" dcu_ent_ret); l=$(cover "$log" dcu_lookups)
  [ "${h:-0}" -gt 0 ] || w="$w credit_hold_then_sent=${h:-0} (want >0)"
  [ "${e:-x}" = "${l:-y}" ] || w="$w dcu_ent_ret=${e:-0} != dcu_lookups=${l:-0}"
  if [ -z "$w" ]; then
    say "$label: held, sent, == ccv-sim" "PASS ($k, $h held then sent, $e credits home)"
  else
    bad "$label" "${w# }"
  fi
}
# The holds and both controls run under both MIUs, whichever the rest of
# the run uses: the MIU model spends the credits too since MI's step 5
# (d639adb2; MI-13).
# MI-246, TI-956: the MIU model with its old pass timing (CCV_MIU_PASS_ROOM=0
# CCV_MIU_PASS_ONE=0: no miu_pass room, two later-pass lines of one MQ entry in
# one cycle). The RTL's MIU never sends that, but it is a legal MIU->DCU pattern
# on ccv_miu_dcu_req's contract (rate 4 a cycle, within the bank credits), so
# it stays a valid DCU stress: since MA 680's room and one line a pick, no
# kernel here reaches a store-data credit hold on gather (both runs below) without it. Pins and controls unchanged.
for m in stub model; do
  op=""; [ "$m" = model ] && op="CCV_MIU_PASS_ROOM=0 CCV_MIU_PASS_ONE=0"
  bank_ok "bank store-data credits 1, $m MIU" gather $op CCV_MIU_IMPL=$m CCV_DCU_BANK_STDATA=1
  bank_ok "bank entry credits 2, $m MIU" transp4 CCV_MIU_IMPL=$m CCV_DCU_BANK_QDEPTH=2 CCV_DCU_BANK_STDATA=1
  bank_ok "bank credits 2/1, DCU model, $m MIU" gather CCV_MIU_IMPL=$m CCV_DCU_IMPL=model CCV_DCU_BANK_QDEPTH=2 CCV_DCU_BANK_STDATA=1
  # --break bank-credit-ignore: MIU sends without its credits; at one
  # store-data credit a bank, gather's stores meet in a bank, and DCU must
  # refuse every bank past its credits by name, and nothing else.
  # --break dcu-extra-credit: DCU returns an entry credit MIU never spent, and
  # MIU refuses the return past its reset count by name. Both run under each
  # DCU, whichever the run uses: each DCU's refusal and break (DI-11).
  for d in stub model; do
    log="$B/kernel_bank-credit-ignore_${m}_$d.log"
    env $op CCV_MIU_IMPL=$m CCV_DCU_IMPL=$d CCV_DCU_BANK_STDATA=1 "$SKEL" --kernel build/oracle/gather/oracle.jsonl --break bank-credit-ignore >"$log" 2>&1
    n=$(grep -c '^CHECK dcu: bank [0-9]* holds [0-9]* lookup entries and [0-9]* store-data entries, past its credits' "$log")
    if [ "$n" -gt 0 ] && [ "$(field "$log" check_failures)" = "$n" ]; then
      say "--break bank-credit-ignore, $m MIU, $d DCU: refused" "PASS (gather, $n over STDATA 1)"
    else
      bad "--break bank-credit-ignore, $m MIU, $d DCU" "$n refused: $(grep '^KERNEL' "$log")"
    fi
    log="$B/kernel_dcu-extra-credit_${m}_$d.log"
    CCV_MIU_IMPL=$m CCV_DCU_IMPL=$d "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break dcu-extra-credit >"$log" 2>&1
    if grep -q '^CHECK miu: DCU returned an entry credit for bank 0, which holds all 16 (MA-25)' "$log" &&
       [ "$(field "$log" check_failures)" = 1 ]; then
      say "--break dcu-extra-credit, $m MIU, $d DCU: refused" "PASS (vadd, bank 0)"
    else
      bad "--break dcu-extra-credit, $m MIU, $d DCU" "an unspent credit's return went unnoticed: $(grep '^KERNEL' "$log")"
    fi
  done
done
# MI-9 (3): waypred puts two lines in L1 set 0 under tags whose folds agree
# and re-reads them in turn; the DCU model's predictor names the lowest
# matching way (MA-30, AR 405), a's, so each of b's two re-reads is a
# mispredict, answered on the bank loser's path (AR 390, OA-442) and taken by
# MIU as a late hit (l1_dcu_late), == ccv-sim. DI's wp-late-at-due answers at
# due with the predicted way's line instead, which MIU's oracle must refuse.
log="$B/kernel_waypred_models.log"
CCV_MIU_IMPL=model CCV_DCU_IMPL=model "$SKEL" --kernel build/oracle/waypred/oracle.jsonl >"$log" 2>&1
w=$(ok "$log" dcu_wp_wrong=2 l1_dcu_late=2)
if [ -z "$w" ]; then
  say "waypred, both models: mispredicts, == ccv-sim" "PASS (dcu_wp_wrong=2, l1_dcu_late=2)"
else
  bad "waypred, both models" "$w"
fi
log="$B/kernel_wp-late-at-due_models.log"
CCV_MIU_IMPL=model CCV_DCU_IMPL=model "$SKEL" --kernel build/oracle/waypred/oracle.jsonl --break wp-late-at-due >"$log" 2>&1
n=$(grep -c '^CHECK miu: seq [0-9]* lane [0-9]* loaded ' "$log")
if [ "$n" -gt 0 ] && [ "$(field "$log" gpr_mismatch)" != 0 ]; then
  say "--break wp-late-at-due, both models: refused" "PASS (waypred, $n lanes, gpr_mismatch=$(field "$log" gpr_mismatch))"
else
  bad "--break wp-late-at-due, both models" "the other way's line went unnoticed: $(grep '^KERNEL' "$log")"
fi
# MI-8: a run whose CRU took the machine check (AR 370) is not asked
# quiesced_at_end: its core is dead, and a committed store whose merge read DCU
# withheld never drains (AR 387, AR 389), so under the MIU model its queue
# entry's memop credit stays out. predlane and predmerge at
# CCV_DCU_UE_INJECT=1 end clean under the MIU model; mce-no-exempt asks the
# check of predlane anyway and it must fire; miu-keep-credit keeps one memop
# credit in a run with no machine check, and the check must still fire there.
for k in predlane predmerge; do
  log="$B/kernel_${k}_mce_miu.log"
  CCV_MIU_IMPL=model CCV_DCU_UE_INJECT=1 "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$log" 2>&1
  w=$(ok "$log" machine_check=1)
  if [ -z "$w" ] && ! grep -q 'quiesced_at_end failed' "$log"; then
    say "$k, MIU model, machine-checked: not asked" "PASS (machine_check=1, violations=0)"
  else
    bad "$k, MIU model, machine-checked" "${w:-quiesced_at_end asked}"
  fi
done
# MI-140 (MA rev 426): an atomic's A1 holds its MIU record until its A3,
# so at CCV_MIU_MEMOPS_INFLIGHT=2 atomkill's A3s still find it. The control,
# MI's atom-rec-release-a1 (read from CCV_MIU_BREAK by the model), frees the
# record at A1's completion; every A3 behind it must then be refused.
log="$B/kernel_atomkill_inflight2.log"
CCV_MIU_IMPL=model CCV_MIU_MEMOPS_INFLIGHT=2 "$SKEL" --kernel build/oracle/atomkill/oracle.jsonl >"$log" 2>&1
clog="$B/kernel_atom-rec-release-a1.log"
CCV_MIU_IMPL=model CCV_MIU_MEMOPS_INFLIGHT=2 CCV_MIU_BREAK=atom-rec-release-a1 "$SKEL" --kernel build/oracle/atomkill/oracle.jsonl >"$clog" 2>&1
n=$(grep -c "^CHECK miu: rob tag [0-9]*'s A3 finds no record held from its A1" "$clog")
if [ "$(field "$log" finished)" != 1 ] || grep -q '^CHECK' "$log"; then
  bad "atomkill, MIU model, two memops in flight" "$(grep -m1 '^CHECK' "$log") $(grep '^KERNEL' "$log")"
elif [ "$n" -gt 0 ]; then
  say "atomkill, MIU model, two memops in flight: A1 holds its record to A3" "PASS (atom-rec-release-a1 refused $n A3s)"
else
  bad "atom-rec-release-a1 (atomkill, MIU model)" "no A3 refused: $(grep '^KERNEL' "$clog")"
fi
# re:PI-14 (2) (WA rev 133, WI rev 93): each demotion's pca_mig leaves no
# later than 2 cycles after its rcu_mig and fet_mig. atomkill under the RAU
# model at MLC demotion and a 1000-cycle TB latency demotes; CCV_RAU_PCA_LAG=2
# must finish clean, and the control, LAG=3, must be refused by the bound.
log="$B/kernel_atomkill_pcalag2.log"
CCV_RAU_IMPL=model CCV_TB_LATENCY=1000 CCV_RAU_DEMOTE=mlc CCV_RAU_PCA_LAG=2 "$SKEL" --kernel build/oracle/atomkill/oracle.jsonl >"$log" 2>&1
clog="$B/kernel_atomkill_pcalag3.log"
CCV_RAU_IMPL=model CCV_TB_LATENCY=1000 CCV_RAU_DEMOTE=mlc CCV_RAU_PCA_LAG=3 "$SKEL" --kernel build/oracle/atomkill/oracle.jsonl >"$clog" 2>&1
n=$(grep -c '^CHECK rau: pca_mig [0-9]* cycles after its rcu_mig and fet_mig; the bound is 2' "$clog")
w=$(ok "$log"); d=$(cover "$log" demote | head -1)
if [ -n "$w" ] || grep -q '^CHECK' "$log" || [ "${d:-0}" -lt 1 ]; then
  bad "atomkill, RAU model, pca_mig 2 cycles late" "${w:-$(grep -m1 '^CHECK' "$log")} demote=${d:-none}"
elif [ "$n" -gt 0 ]; then
  say "atomkill, RAU model: pca_mig within 2 cycles" "PASS (PCA_LAG=2 clean; PCA_LAG=3 refused $n)"
else
  bad "CCV_RAU_PCA_LAG=3 (atomkill, RAU model)" "not refused: $(grep '^KERNEL' "$clog" | cut -c1-160)"
fi
# MI-149/150: the MIU model's bounds, each with its control (read from
# CCV_MIU_BREAK by the model): replay-late holds a discard's replay past
# CCV_MIU_DISCARD_BOUND (swap under MLC demotion, whose discard it
# replays); kill-hold-ack holds kill_ack past
# CCV_MIU_KILL_QUIESCE (rokill); orphan-lost keeps an orphan out past
# 2 x CCV_P_TIMEOUT_MEM (swap under MLC demotion, which orphans one).
# MA rev 606's never-happens checks (MI-220, TI-900): split-blind hides the
# page test from eligibility, so a two-page load reaches A2's split
# (pgcross, cold TLB; warm it never does); first-late takes first passes a
# cycle past H + 1 (hit).
for spec in "replay-late|swap|CCV_RAU_DEMOTE=mlc|past the discard bound|" \
            "kill-hold-ack|rokill||past CCV_MIU_KILL_QUIESCE|" \
            "orphan-lost|swap|CCV_RAU_DEMOTE=mlc|is still out at|orphan" \
            "split-blind|pgcross|CCV_MIU_TLB=cold|past eligibility's drop_split|" \
            "first-late|hit||not at H + 1|"; do
  IFS='|' read -r brk k envs pat bin <<<"$spec"
  log="$B/kernel_${k}_miu_${brk}_clean.log"; clog="$B/kernel_${k}_miu_${brk}.log"
  env CCV_MIU_IMPL=model $envs "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$log" 2>&1
  env CCV_MIU_IMPL=model $envs CCV_MIU_BREAK="$brk" "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$clog" 2>&1
  w=$(ok "$log")
  if [ -n "$bin" ]; then c=$(cover "$log" "$bin"); [ "${c:-0}" != 0 ] || w="$w $bin=0"; fi
  if [ -n "$w" ]; then
    bad "$k, MIU model${envs:+, $envs}" "$w"
  elif grep -q "^CHECK miu: .*$pat" "$clog"; then
    say "$k, MIU model: $brk caught" "PASS ($(grep -c '^CHECK' "$clog") CHECKs)"
  else
    bad "$brk ($k, MIU model)" "went unnoticed: $(grep -m1 '^CHECK' "$clog") $(grep '^KERNEL' "$clog")"
  fi
done
# MI-20: an L1 hit with a UE is answered twice (the first answer withheld,
# COVER's ue_second_answer) under the DCU model, which sends the first, and
# either MIU; ue-close-first, taking the first as the answer, is caught.
for k in vadd ldpar hit; do
  for m in stub model; do
    log="$B/kernel_${k}_ue2_$m.log"; clog="$B/kernel_${k}_ue2_${m}_c.log"
    CCV_DCU_IMPL=model CCV_MIU_IMPL=$m CCV_DCU_UE_INJECT=1 "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$log" 2>&1
    CCV_DCU_IMPL=model CCV_MIU_IMPL=$m CCV_DCU_UE_INJECT=1 "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --break ue-close-first >"$clog" 2>&1
    w=$(ok "$log"); n=$(cover "$log" ue_second_answer)
    if [ -n "$w" ] || [ "${n:-0}" = 0 ]; then
      bad "$k, a UE answered twice (DCU model, MIU $m)" "${w:-ue_second_answer=0}"
    elif ! grep -q '^CHECK' "$clog"; then
      bad "ue-close-first ($k, DCU model, MIU $m)" "went unnoticed: $(grep '^KERNEL' "$clog")"
    else
      say "$k, a UE answered twice (MIU $m)" "PASS (ue_second_answer=$n; ue-close-first caught)"
    fi
  done
done
# DI-98 (MA rev 343): a predicate store hit's merge read takes a UE
# (CCV_DCU_UE_MERGE_INJECT=1): core-fatal, the store acked and never merged,
# the machine check and the kill follow. Either MIU stops its data checks
# from the UE on, and nothing else may fail. The store-merged-anyway
# control (dcu-ue-merge-write) changes only memory no check reads past a
# fatal UE: DI's unit test ue-merge-read holds it.
for m in stub model; do
  log="$B/kernel_predswap_uemerge_$m.log"
  CCV_DCU_IMPL=model CCV_MIU_IMPL=$m CCV_DCU_UE_MERGE_INJECT=1 "$SKEL" --kernel build/oracle/predswap/oracle.jsonl >"$log" 2>&1
  w=$(ok "$log" dcu_ue_merge_read=1 ue_fatal=1 machine_check=1 kill=1)
  if [ -n "$w" ]; then
    bad "predswap, a UE in a merge read (MIU $m)" "$w $(grep -m1 '^CHECK' "$log")"
  else
    say "predswap, a UE in a merge read (MIU $m)" "PASS (core-fatal, killed)"
  fi
done
# WI-31 (TI-738): spmlast's second CTA waits for SPM (admit_wait_spm) under
# the RAU model; with MIU's stores held 30 cycles the drain holds the
# admission (drain_wait), and RAU ignoring the drain (ignore-drain) or MIU
# reporting it drained early (drain-level-ones) is caught by the data. At a
# 300-cycle hold PF-58's retire-to-admission bar (64) fails, so 30.
log="$B/kernel_spmlast_rau.log"
CCV_RAU_IMPL=model "$SKEL" --kernel build/oracle/spmlast/oracle.jsonl >"$log" 2>&1
w=$(ok "$log"); n=$(cover "$log" admit_wait_spm)
if [ -n "$w" ] || [ "${n:-0}" = 0 ]; then
  bad "spmlast, RAU model: admission waits on SPM" "${w:-admit_wait_spm=0}"
else
  say "spmlast, RAU model: admission waits on SPM" "PASS (admit_wait_spm=$n)"
fi
sx="CCV_RAU_IMPL=model CCV_MIU_IMPL=model CCV_MIU_HOLD_STORE=30"
log="$B/kernel_spmlast_hold.log"
env $sx "$SKEL" --kernel build/oracle/spmlast/oracle.jsonl >"$log" 2>&1
w=$(ok "$log"); n=$(cover "$log" drain_wait)
if [ -n "$w" ] || [ "${n:-0}" = 0 ]; then
  bad "spmlast, stores held 30: admission waits on the drain" "${w:-drain_wait=0}"
else
  say "spmlast, stores held 30: admission waits on the drain" "PASS (drain_wait=$n)"
fi
for c in CCV_RAU_BREAK=ignore-drain CCV_MIU_BREAK=drain-level-ones; do
  clog="$B/kernel_spmlast_${c##*=}.log"
  env $sx "$c" "$SKEL" --kernel build/oracle/spmlast/oracle.jsonl >"$clog" 2>&1
  g=$(field "$clog" gpr_mismatch)
  if [ -n "$(ok "$clog")" ] && [ "${g:-0}" != 0 ]; then
    say "spmlast, stores held 30: ${c##*=} caught" "PASS (gpr_mismatch=$g)"
  else
    bad "${c##*=} (spmlast, stores held 30)" "went unnoticed: $(grep '^KERNEL' "$clog")"
  fi
done
# WI-32 (TI-738): CCV_CRU_SCRIPT's timed host kill. CRU sends kill_req with
# kill_grid = the tag ahead of that cycle's beat; the grid ends killed with
# cause 0, each warp held to its retired prefix and memory to the stores of
# that prefix. Stream under both models with MLC demotion; rope (global and
# local stores before the kill) under the stubs. Controls: the prefix's
# stores taken as never made (host-kill-no-prefix) fail the memory check, and
# a kill naming a tag that holds no entry is refused.
# At 1940 under both models the kill takes 27 memops over three slots (MI-171):
# MIU sends kill completions one a cycle per slot (MA rev 488), within 25.
for spec in "stream|2930|CCV_RAU_IMPL=model CCV_MIU_IMPL=model CCV_RAU_DEMOTE=mlc" \
            "stream|1940|CCV_RAU_IMPL=model CCV_MIU_IMPL=model CCV_RAU_DEMOTE=mlc" \
            "stream|1940|" "rope|1200|"; do
  IFS='|' read -r kn at kx <<<"$spec"
  log="$B/kernel_cru-script_${kn}_$at.log"
  env $kx CCV_CRU_SCRIPT="$at kill 0" "$SKEL" --kernel "build/oracle/$kn/oracle.jsonl" >"$log" 2>&1
  w=$(ok "$log"); n=$(cover "$log" cru_script_kill); r=$(cover "$log" fet_kill_reset)
  if [ -n "$w" ] || [ "${n:-0}" != 1 ] || [ "${r:-0}" = 0 ]; then
    bad "$kn, host kill at $at${kx:+ ($kx)}" "${w:-cru_script_kill=${n:-0} fet_kill_reset=${r:-0}}"
  else
    say "$kn, host kill at $at${kx:+ ($kx)}" "PASS (fet_kill_reset=$r)"
  fi
done
# MA-62's two controls in the MIU model (CCV_MIU_BREAK, MI-172), on the
# host kill pinned below: kill-cmpl-across-slots sends kill completions one a cycle
# across all slots, as before MA rev 488, so the 27th leaves at 26;
# kill-cmpl-late holds the first past the bound. Each must trip MIU's bound.
# The kill's cycle per implementation set (IMPL_PINS): under the DCU model
# few kills leave enough completions at once. Scanned with OA 752's discard
# reserve and MI's cap 1 with miu_pass's room (MA 681, 9e54e9490), 1000-3600
# by 10, both controls tripping and the run finishing (OI-478, TI-958): the
# DCU stub at 2080-2100 among others (1960 no longer trips), the DCU model
# at 1160 only (2000 caught nowhere, already before the reserve). Under RAU
# model table A' (WA rev 277, WI-134) the DCU stub trips at 1240-1300, 1370,
# 1430-1490, 1510, 1520, 2110 and 2170, not at 2090; under the table before
# it, at 1460 but not 1450 or 1470: so 1460, which both hold (TI-968), and
# rescan when either table moves. These runs always take the MIU model, so
# the MIU's own implementation does not choose the cycle. A timing move needs
# the scan again.
kca=$(impl_pins kill-cmpl at=1460); kca=${kca#at=}
for brk in kill-cmpl-across-slots kill-cmpl-late; do
  log="$B/kernel_cru-script_$brk.log"
  CCV_RAU_IMPL=model CCV_MIU_IMPL=model CCV_RAU_DEMOTE=mlc CCV_MIU_BREAK=$brk CCV_CRU_SCRIPT="$kca kill 0" \
    "$SKEL" --kernel build/oracle/stream/oracle.jsonl >"$log" 2>&1
  if grep -q 'cycles after the kill landed, past CCV_MIU_KILL_CMPL_BOUND 25 (MA-62)' "$log" &&
     [ -n "$(ok "$log")" ]; then
    say "CCV_MIU_BREAK=$brk: the kill bound caught" "PASS (stream, host kill at $kca)"
  else
    bad "CCV_MIU_BREAK=$brk" "went unnoticed: $(grep '^KERNEL' "$log")"
  fi
done
log="$B/kernel_host-kill-no-prefix.log"
CCV_CRU_SCRIPT="1200 kill 0" "$SKEL" --kernel build/oracle/rope/oracle.jsonl --break host-kill-no-prefix >"$log" 2>&1
m=$(field "$log" mem_mismatch)
if [ -n "$(ok "$log")" ] && [ "${m:-0}" != 0 ]; then
  say "--break host-kill-no-prefix: the prefix's stores caught" "PASS (rope, mem_mismatch=$m)"
else
  bad "--break host-kill-no-prefix" "went unnoticed: $(grep '^KERNEL' "$log")"
fi
log="$B/kernel_cru-script-stale.log"
CCV_CRU_SCRIPT="1940 kill 3" "$SKEL" --kernel build/oracle/stream/oracle.jsonl >"$log" 2>&1
if grep -q 'CCV_CRU_SCRIPT kills host tag 3 at cycle 1940, which holds no entry' "$log" &&
   [ -n "$(ok "$log")" ]; then
  say "CCV_CRU_SCRIPT: a kill naming no live grid is refused" "PASS (stream, tag 3)"
else
  bad "CCV_CRU_SCRIPT kill of tag 3" "was not refused: $(grep '^KERNEL' "$log")"
fi
# WA-26 (6), TI-691 (6): CCV_CRU_SCRIPT's descriptors and launch_enable.
# Behind stream's own grid CRU sends five, each refused at intake with its
# cause (0 T, 1 SPM, 2 barriers, 3 the live tag, 4 a stale asid), and drops
# launch_enable from cycle 300 to 2000; the grid then finishes clean, under
# either RAU. A sixth, the all-ones tag, is refused with cause 3 under both
# (WA's ruling re:TI-791; WI's b775471ce).
# Controls: a refusal with another cause than the script's; a descriptor
# RAU accepts; launch_enable dropped and never raised hangs the grid.
cs="100 grid 1 T=0 error 0; 100 grid 2 smem=2047 error 1; 100 grid 3 bars=31 error 2; 100 grid 0 error 3; 100 grid 255 error 3"
cs="$cs; 100 grid 4 asid=5 error 4; 300 launch_enable 0; 2000 launch_enable 1"
for impl in stub model; do
  log="$B/kernel_cru-script-grids_$impl.log"
  CCV_RAU_IMPL=$impl CCV_CRU_SCRIPT="$cs" "$SKEL" --kernel build/oracle/stream/oracle.jsonl >"$log" 2>&1
  w=$(ok "$log" cru_script_refused=6 launch_error_T=1 launch_error_spm=1 launch_error_bar=1 \
    launch_error_tag=2 launch_error_asid=1 cru_script_launch_off=1 cru_script_launch_on=1)
  if [ -n "$w" ]; then
    bad "CCV_CRU_SCRIPT: launch errors 0 to 4, the all-ones tag, launch_enable ($impl RAU)" "$w"
  else
    say "CCV_CRU_SCRIPT: launch errors 0 to 4, the all-ones tag, launch_enable ($impl RAU)" "PASS (stream, $(field "$log" cycles) cycles)"
  fi
done
for ctl in "wrong|100 grid 4 asid=5 error 1|where error cause 1 was due" \
           "fits|100 grid 5 error 0|script grid 5 answered grid_evt 0"; do
  IFS='|' read -r tag sc pat <<<"$ctl"
  log="$B/kernel_cru-script-$tag.log"
  CCV_CRU_SCRIPT="$sc" "$SKEL" --kernel build/oracle/stream/oracle.jsonl >"$log" 2>&1
  if grep -q "$pat" "$log"; then
    say "CCV_CRU_SCRIPT control: $sc" "PASS (caught)"
  else
    bad "CCV_CRU_SCRIPT control: $sc" "not caught: $(grep '^KERNEL' "$log")"
  fi
done
# WA-25 (8), TI-691 (9): a launch's barriers (launch.txt's, the oracle's
# barriers file) ride the grid descriptor, and RAU gives the CTA that
# barrier_count, which OOE faults a barrier id at or past. lnorm1 and
# transp4 run with 1 (their KERNELS lines), rope and ropediv with 0.
# Control: bar-count-zero gives every CTA none, so OOE faults the barrier
# ccv-sim ran.
log="$B/kernel_bar-count-zero.log"
"$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl --break bar-count-zero >"$log" 2>&1
if [ "$(cat build/oracle/lnorm1/barriers 2>/dev/null)" != 1 ]; then
  bad "lnorm1's barriers file" "not 1: $(cat build/oracle/lnorm1/barriers 2>/dev/null)"
elif grep -q '^CHECK cru: warp [0-9]* faults .*but ccv-sim ran it to its end' "$log"; then
  say "--break bar-count-zero: the launch's barrier count reaches OOE" "PASS (lnorm1 faults its barrier)"
else
  bad "--break bar-count-zero" "not caught: $(grep '^KERNEL' "$log")"
fi
log="$B/kernel_cru-script-le-off.log"
CCV_CRU_SCRIPT="300 launch_enable 0" "$SKEL" --kernel build/oracle/stream/oracle.jsonl >"$log" 2>&1
if grep -q 'stopped at the cycle cap before it finished' "$log" && [ "$(field "$log" finished)" = 0 ]; then
  say "CCV_CRU_SCRIPT control: launch_enable 0 never raised" "PASS (stream hits the cycle cap)"
else
  bad "CCV_CRU_SCRIPT control: launch_enable 0 never raised" "did not hang: $(grep '^KERNEL' "$log")"
fi
# WI-40 (WA-2, WI-39 (b)): a grid of several multi-warp CTAs, widebar3's 3
# CTAs of 12 warps (gen-oracle's CTAS x WARPS form). RAU deals contexts by
# whole CTA: two CTAs take 24 of the 32, the third waits (admit_wait_ctx)
# and takes contexts the first two free, bound by (ctaid, warp_in_cta). It
# runs only with demotion on (12 warps at a barrier over 4 slots), so its
# records come from test/kernels-rau/, never build/oracle.
# Control: --break admit-per-warp deals contexts a warp at a time across the
# CTAs (11, 11, 10) and no CTA ever launches, in either migration rule.
# The stub RAU admits the same way (task 118, WA-26 (4)): a CTA whole, its
# CTA slot and contexts reused as CTAs exit. Its control, admit-per-warp,
# launches a CTA's first warp before the rest are admitted, so SYU's
# allocation names part of the CTA and its barrier never fills.
wo="$B/oracle-rau"
if ! CCV_ORACLE_DIR="$wo" tools/gen-oracle.sh test/kernels-rau/widebar3 >"$B/oracle-rau.log" 2>&1; then
  bad "widebar3's records (CTAS x WARPS)" "$(tail -1 "$B/oracle-rau.log")"
else
  log="$B/kernel_widebar3.log"
  CCV_RAU_IMPL=model CCV_RAU_DEMOTE=mlc "$SKEL" --cycles 80000 --kernel "$wo/widebar3/oracle.jsonl" >"$log" 2>&1
  w=$(ok "$log"); n=$(cover "$log" admit_wait_ctx)
  if [ -n "$w" ] || [ "${n:-0}" = 0 ]; then
    bad "widebar3, 3 CTAs of 12 warps (RAU model)" "${w:-admit_wait_ctx=0}"
  else
    say "widebar3, 3 CTAs of 12 warps (RAU model)" "PASS (admit_wait_ctx=$n, $(field "$log" cycles) cycles)"
  fi
  for rule in evict swap; do
    clog="$B/kernel_admit-per-warp_$rule.log"
    CCV_RAU_IMPL=model CCV_RAU_DEMOTE=mlc CCV_RAU_RULE=$rule "$SKEL" --cycles 80000 \
      --kernel "$wo/widebar3/oracle.jsonl" --break admit-per-warp >"$clog" 2>&1
    if grep -q 'stopped at the cycle cap before it finished' "$clog" && [ "$(field "$clog" finished)" = 0 ]; then
      say "--break admit-per-warp ($rule): no CTA launches" "PASS (widebar3 hits the cycle cap)"
    else
      bad "--break admit-per-warp ($rule)" "did not hang: $(grep '^KERNEL' "$clog")"
    fi
  done
  log="$B/kernel_widebar3_stub.log"
  CCV_RAU_DEMOTE=mlc CCV_RAU_CONCURRENT=1 "$SKEL" --cycles 80000 --kernel "$wo/widebar3/oracle.jsonl" >"$log" 2>&1
  w=$(ok "$log" grid_done=1); n=$(cover "$log" admit_wait_ctx)
  if [ -n "$w" ] || [ "${n:-0}" = 0 ]; then
    bad "widebar3, 3 CTAs of 12 warps (stub RAU)" "${w:-admit_wait_ctx=0}"
  else
    say "widebar3, 3 CTAs of 12 warps (stub RAU)" "PASS (admit_wait_ctx=$n, $(field "$log" cycles) cycles)"
  fi
  clog="$B/kernel_admit-per-warp_stub.log"
  CCV_RAU_DEMOTE=mlc CCV_RAU_CONCURRENT=1 "$SKEL" --cycles 80000 --kernel "$wo/widebar3/oracle.jsonl" \
    --break admit-per-warp >"$clog" 2>&1
  if grep -q '^CHECK syu: warp [0-9]* reports a barrier, and RAU allocated it no CTA' "$clog" &&
     [ "$(field "$clog" finished)" = 0 ]; then
    say "--break admit-per-warp (stub RAU): the CTA's barrier never fills" "PASS (caught $(grep -c '^CHECK syu' "$clog")x)"
  else
    bad "--break admit-per-warp (stub RAU)" "not caught: $(grep '^KERNEL' "$clog")"
  fi
  # WA-26 (4), TI-691 (4): the host keys each allocation that binds a
  # context by RAU's admission, EV_RAU_ADMIT on the trace sideband (CTA slot
  # -> grid tag, ctaid; Stub::bindOnAlloc), under either RAU. widebar3
  # reuses contexts and slots, so every key is checked across a reuse.
  # Control: admit-evt-wrong-slot (stub RAU) names the next CTA slot in the
  # event, so contend's launches find their slot unadmitted or another
  # CTA's.
  for impl in stub model; do
    log="$B/kernel_widebar3_$impl.log"; [ $impl = model ] && log="$B/kernel_widebar3.log"
    n=$(cover "$log" admit_keyed)
    if [ "${n:-0}" = 0 ] || [ "$(field "$log" check_failures)" != 0 ]; then
      bad "widebar3: allocations keyed by EV_RAU_ADMIT ($impl RAU)" "admit_keyed=${n:-0}"
    else
      say "widebar3: allocations keyed by EV_RAU_ADMIT ($impl RAU)" "PASS (admit_keyed=$n)"
    fi
  done
  clog="$B/kernel_admit-evt-wrong-slot.log"
  CCV_RAU_DEMOTE=mlc CCV_RAU_CONCURRENT=1 "$SKEL" --kernel build/oracle/contend/oracle.jsonl \
    --break admit-evt-wrong-slot >"$clog" 2>&1
  n=$(grep -c '^CHECK host: context [0-9]* allocated .*EV_RAU_ADMIT' "$clog")
  if [ "${n:-0}" -gt 0 ]; then
    say "--break admit-evt-wrong-slot: allocation off its admission" "PASS (caught ${n}x)"
  else
    bad "--break admit-evt-wrong-slot" "not caught: $(grep '^KERNEL' "$clog")"
  fi
fi
# Task 118 (WA-3, WA-5 (b), PF-56): CCV_RAU_SLOT_ORDER on a grid of real
# CTAs. contend is 2 CTAs of 8 warps at CCV_TB_LATENCY=300 (1000 before OA 752's discard reserve, OI-476): MLC demotion
# parks CTA 0's warps while CTA 1's wait to launch, so a free slot has both
# to choose from. Each order must finish clean and hit its own bin; launch
# and restore must part. age takes the same restores as restore here: warps
# launch in key order, so every parked warp is older than every waiting one,
# and age parts from restore only when a queued warp is skipped. These
# runs set the stub's demotion defaults (occmo3, concurrent), which
# check-kernel turns off.
declare -A so_cyc
for so in launch restore age; do
  case $so in launch) bin=slot_launch_first;; restore) bin=slot_restore_first;; age) bin=slot_age_restore;; esac
  log="$B/kernel_slot-order_$so.log"
  CCV_RAU_DEMOTE=occmo3 CCV_RAU_RULE=occmo3 CCV_RAU_CONCURRENT=1 CCV_RAU_MIG_MAX=0 \
    CCV_TB_LATENCY=300 CCV_RAU_SLOT_ORDER=$so "$SKEL" --cycles 100000 --kernel build/oracle/contend/oracle.jsonl >"$log" 2>&1
  w=$(ok "$log"); n=$(cover "$log" "$bin"); so_cyc[$so]=$(field "$log" cycles)
  if [ -n "$w" ] || [ "${n:-0}" = 0 ]; then
    bad "contend, CCV_RAU_SLOT_ORDER=$so" "${w:-$bin=${n:-0}}"
  else
    say "contend, CCV_RAU_SLOT_ORDER=$so" "PASS ($bin=$n, ${so_cyc[$so]} cycles)"
  fi
  # OA 752 (TI-957): a bulk discard takes the credit ordinary memops leave.
  if [ $so = launch ]; then
    d=$(cover "$log" discard_reserved)
    if [ "${d:-0}" = 0 ]; then
      bad "contend: a discard takes the reserved credit (OA 752)" "discard_reserved=${d:-0}"
    else
      say "contend: a discard takes the reserved credit (OA 752)" "PASS (discard_reserved=$d)"
    fi
  fi
done
if [ -n "${so_cyc[launch]}" ] && [ "${so_cyc[launch]}" != "${so_cyc[restore]}" ]; then
  say "contend: launch and restore orders part" "PASS (${so_cyc[launch]} vs ${so_cyc[restore]} cycles)"
else
  bad "contend: launch and restore orders" "took the same cycles (${so_cyc[launch]:-none}): the contest never happened"
fi
# OA-618 (re MI-157, WI-34): a kill sends no bulk discard and drops its
# warp's queued ones, so with MIU's strays off (CCV_RAU_MIU_STRAYS=0) RAU
# never sees a ready for a FREE warp. The control keeps the kill's discard.
OK618="CCV_RAU_IMPL=model CCV_RAU_DEMOTE=mlc CCV_MIU_IMPL=model CCV_RAU_MIU_STRAYS=0"
log="$B/kernel_predkill_oa618.log"
env $OK618 "$SKEL" --kernel build/oracle/predkill/oracle.jsonl >"$log" 2>&1
clog="$B/kernel_predkill_kill-discard.log"
# OA 752's discard reserve (OI-476, TI-957) sends the kill's discard at
# once, so under the default the injection leaves RAU no stray ready to
# catch (WI-122, with RAU's OI-477 check in f631738ce). The control needs a
# discard starved of its credit, the path the reserve removes, so it stays
# at discard_reserve=0 (OI-481).
env $OK618 CCV_OOE_CONFIG=inject_kill_discard=1,discard_reserve=0 "$SKEL" --kernel build/oracle/predkill/oracle.jsonl >"$clog" 2>&1
if [ "$(field "$log" finished)" != 1 ] || grep -q '^CHECK' "$log"; then
  bad "predkill, a kill sends no discard (OA-618)" "$(grep -m1 '^CHECK' "$log") $(grep '^KERNEL' "$log")"
elif grep -q "^CHECK rau: rau: MIU sends a ready for warp [0-9]* in FREE" "$clog"; then
  say "predkill: a kill sends no discard (OA-618)" "PASS (inject_kill_discard refused)"
else
  bad "inject_kill_discard (predkill)" "no stray ready caught: $(grep '^KERNEL' "$clog")"
fi
# OA 617 / AR 505 (A) / TI-719: a release arrive (rs_miu) issues to MIU as
# a CTA release fence and retires on its completion, so transp4's .shared
# stores are written before its barrier releases even with MIU holding
# stores 300 cycles (MI-147). barrier-no-release (AR 505 (7)): the same run
# at CCV_BAR_RELEASE=0 must read a stale .shared value; inject_bar_nop_release
# (the arrive completes at allocation) must fire OOE's OA 617 assertion.
BR="CCV_MIU_IMPL=model CCV_MIU_HOLD_STORE=300"
log="$B/kernel_transp4_release.log"
env $BR "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$log" 2>&1
clog="$B/kernel_transp4_no-release.log"
env $BR CCV_BAR_RELEASE=0 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$clog" 2>&1
ilog="$B/kernel_transp4_bar-nop-release.log"
env $BR CCV_OOE_CONFIG=inject_bar_nop_release=1 "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$ilog" 2>&1
if [ "$(field "$log" finished)" != 1 ] || grep -q '^CHECK' "$log"; then
  bad "transp4 at hold 300, the arrive's release fence (OA 617)" "$(grep -m1 '^CHECK' "$log") $(grep '^KERNEL' "$log")"
elif ! grep -q '^CHECK miu: seq [0-9]* lane [0-9]* loaded' "$clog"; then
  bad "barrier-no-release (transp4, CCV_BAR_RELEASE=0)" "no stale load caught: $(grep '^KERNEL' "$clog")"
elif ! grep -q '^CHECK ooe: OA 617: release arrive' "$ilog"; then
  bad "inject_bar_nop_release (transp4)" "OA 617 assertion silent: $(grep '^KERNEL' "$ilog")"
else
  say "transp4: a release arrive fences at MIU (OA 617)" "PASS (barrier-no-release, bar-nop-release refused)"
fi
# OI-321 (AR-506, OA-619): a held drain's resume_pc names the wait, so
# widebar's warps parked after a held restore resume at ccv-sim's next PC
# (swap mode). The control drains past the wait, the old encoding.
WB="CCV_RAU_IMPL=model CCV_RAU_MODE=swap CCV_RAU_DEMOTE=mlc"   # the section pins demote off
CCV_ORACLE_DIR="$B/rau-kernels" tools/gen-oracle.sh test/rau-kernels/widebar >"$B/oracle_widebar.log" 2>&1
log="$B/kernel_widebar_held.log"
env $WB "$SKEL" --kernel "$B/rau-kernels/widebar/oracle.jsonl" >"$log" 2>&1
clog="$B/kernel_widebar_resume-past.log"
env $WB CCV_OOE_CONFIG=inject_held_resume_past=1 "$SKEL" --kernel "$B/rau-kernels/widebar/oracle.jsonl" >"$clog" 2>&1
n=$(grep -c "^CHECK parked warp [0-9]* resumes at" "$clog")
if [ "$(field "$log" finished)" != 1 ] || grep -q '^CHECK parked\|OI-321' "$log"; then
  bad "widebar, a held drain resumes at its wait (OI-321)" "$(grep -m1 '^CHECK parked\|OI-321' "$log") $(grep '^KERNEL' "$log")"
elif [ "$n" -gt 0 ]; then
  say "widebar: a held drain resumes at its wait (OI-321)" "PASS (inject_held_resume_past: $n parked)"
else
  bad "inject_held_resume_past (widebar)" "no parked check failed: $(grep '^KERNEL' "$clog")"
fi
# Task 118 (WA-22, TI-40): the stub RAU demotes on OOE's barrier trigger (a
# stalled report with no MLC miss), exempt from occmo3 and P, as RAU's
# model's kind 1. widebar's one CTA of 8 warps, wider than the 4 tier-1
# slots, then runs on the stub: its waiting warps park, the rest launch and
# arrive. barrier-no-demote keeps the old rule, and the warps at the
# barrier hold every slot until the cycle cap.
log="$B/kernel_widebar_stub.log"; clog="$B/kernel_widebar_barrier-no-demote.log"
CCV_RAU_DEMOTE=mlc CCV_RAU_CONCURRENT=1 "$SKEL" --kernel "$B/rau-kernels/widebar/oracle.jsonl" --cycles 60000 >"$log" 2>&1
CCV_RAU_DEMOTE=mlc CCV_RAU_CONCURRENT=1 "$SKEL" --kernel "$B/rau-kernels/widebar/oracle.jsonl" --cycles 60000 --break barrier-no-demote >"$clog" 2>&1
w=$(ok "$log")
for b in barrier_trigger parked; do [ "$(cover "$log" $b)" -gt 0 ] 2>/dev/null || w="$w $b=$(cover "$log" $b)"; done
if [ -n "$w" ]; then
  bad "widebar on the stub RAU: barrier demotion" "${w# }"
elif [ "$(field "$clog" finished)" != 0 ]; then
  bad "--break barrier-no-demote (widebar)" "finished without barrier demotion: $(grep '^KERNEL' "$clog")"
else
  say "widebar on the stub RAU: barrier demotion" "PASS (barrier_trigger=$(cover "$log" barrier_trigger) parked=$(cover "$log" parked), $(field "$log" cycles) cycles; barrier-no-demote hits the cap)"
fi
log="$B/kernel_mce-no-exempt.log"
CCV_MIU_IMPL=model CCV_DCU_UE_INJECT=1 "$SKEL" --kernel build/oracle/predlane/oracle.jsonl --break mce-no-exempt >"$log" 2>&1
if grep -q 'CCV quiesced_at_end failed' "$log" && [ "$(field "$log" violations)" = 1 ]; then
  say "--break mce-no-exempt: the store's credit is out" "PASS (predlane, MIU model)"
else
  bad "--break mce-no-exempt" "quiesced_at_end did not fire: $(grep '^KERNEL' "$log")"
fi
# The stub MIU's control, on the stub in every gate (the model is the default).
log="$B/kernel_miu-keep-credit.log"
CCV_MIU_IMPL=stub "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break miu-keep-credit >"$log" 2>&1
if grep -q 'CCV quiesced_at_end failed' "$log" && [ "$(field "$log" violations)" = 1 ]; then
  say "--break miu-keep-credit: a run with no machine check is still asked" "PASS (vadd, the stub MIU)"
else
  bad "--break miu-keep-credit" "a kept credit went unnoticed: $(grep '^KERNEL' "$log")"
fi
# MI-7: the MIU model's cold TLB (CCV_MIU_TLB=cold; warm stays the default
# through M0), run in every gate whichever MIU the rest of it runs. vadd walks
# its pages with three DCU reads a level, and FET's first fetch walks the
# ITLB; a UE on a walk line (CCV_DCU_UE_INJECT=5) recovers twice (MA-126
# (3)). addrhigh and addrneg fault at F-ADDR before any walk. Controls:
# walk-no-dcu (no walk read; the UE then reaches none), itlb-no-walk (FET
# answered at once) and walk-before-faddr (the walker refuses a page past
# the 48-bit VA). pgcross's load across two pages reaches the two-page
# branch only already ineligible (MA-6 keeps a contracted load in one 64 KiB
# page), so MI-7's two-page-hit control has no case (TI-508; dropped, MI and
# MA). slotform's per-lane windows put a load over two pages.
cold() { CCV_MIU_IMPL=model CCV_MIU_TLB=cold "$@"; }
mi7() {   # $1 label, $2 log, then bins
  local lab=$1 log=$2 w; shift 2
  w=$(ok "$log" "$@")
  if [ -z "$w" ]; then say "$lab" "PASS ($*)"; else bad "$lab" "$w"; fi
}
log="$B/kernel_vadd_cold.log"; cold "$SKEL" --kernel build/oracle/vadd/oracle.jsonl >"$log" 2>&1
tw=$(cover "$log" tlb_walk); wr=$(cover "$log" walk_reads)
if [ "${tw:-0}" -gt 0 ] && [ "$wr" = $((3 * tw)) ]; then
  mi7 "vadd, cold TLB: three walk reads a level" "$log" itlb_walk=1 tlb_walk=$tw walk_reads=$wr
else
  bad "vadd, cold TLB" "tlb_walk=$tw walk_reads=$wr, not 3 a walk"
fi
log="$B/kernel_walk-no-dcu.log"; cold "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break walk-no-dcu >"$log" 2>&1
if [ "$(cover "$log" walk_reads)" = 0 ] && [ "$(cover "$log" tlb_walk)" -gt 0 ]; then
  say "--break walk-no-dcu: the walk reads nothing" "PASS (vadd; walk_reads 0, not 3 a walk)"
else
  bad "--break walk-no-dcu" "walk_reads=$(cover "$log" walk_reads)"
fi
log="$B/kernel_itlb-no-walk.log"; cold "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break itlb-no-walk >"$log" 2>&1
if [ "$(cover "$log" itlb_walk)" = 0 ]; then
  say "--break itlb-no-walk: FET answered at once" "PASS (vadd; itlb_walk 0)"
else
  bad "--break itlb-no-walk" "itlb_walk=$(cover "$log" itlb_walk)"
fi
log="$B/kernel_vadd_cold_ue.log"; CCV_DCU_UE_INJECT=5 cold "$SKEL" --kernel build/oracle/vadd/oracle.jsonl >"$log" 2>&1
mi7 "vadd, cold TLB, UE on a walk line: recovered" "$log" $(impl_pins vadd-cold-ue "ue_recover=2 ue_fatal=0")
log="$B/kernel_walk-no-dcu_ue.log"; CCV_DCU_UE_INJECT=5 cold "$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break walk-no-dcu >"$log" 2>&1
if [ "$(cover "$log" ue_recover)" = 0 ]; then
  say "--break walk-no-dcu, UE 5: no walk line to recover" "PASS (vadd; ue_recover 0)"
else
  bad "--break walk-no-dcu, UE 5" "ue_recover=$(cover "$log" ue_recover)"
fi
for k in addrhigh addrneg; do
  log="$B/kernel_${k}_cold.log"; cold "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$log" 2>&1
  mi7 "$k, cold TLB: F-ADDR before any walk" "$log" addr_fault=1
  log="$B/kernel_${k}_walk-before-faddr.log"
  cold "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --break walk-before-faddr >"$log" 2>&1
  if grep -q 'past the 48-bit VA' "$log" && [ "$(field "$log" check_failures)" -gt 0 ]; then
    say "--break walk-before-faddr: MIU refuses the walk" "PASS ($k, $(field "$log" check_failures) refused)"
  else
    bad "--break walk-before-faddr ($k)" "the walk past the VA went unnoticed: $(grep '^KERNEL' "$log")"
  fi
done
log="$B/kernel_pgcross_cold.log"; cold "$SKEL" --kernel build/oracle/pgcross/oracle.jsonl >"$log" 2>&1
mi7 "pgcross, cold TLB: two pages held, already ineligible" "$log" tlb_two_page=1 l1_inelig=1 tlb_two_page_lost=0
log="$B/kernel_slotform_cold.log"; cold "$SKEL" --kernel build/oracle/slotform/oracle.jsonl >"$log" 2>&1
mi7 "slotform, cold TLB: a load over two pages" "$log" tlb_two_page=2
# A demotion of a warp OOE holds behind a converged wait (MI-4 (B); TI-40,
# AR's rev 164): the wait retired, so its rewind beat sets rewind_held and
# FET steps the lanes back over it (held_long), and the restored warp
# fetches the wait and asks SYU again. transp4 under CCV_RAU_CONCURRENT=1,
# demoted while warp 1 is held at its barrier, ends == ccv-sim; the control
# fet-ignore-held resumes the warp past its wait, and its LD_SHARED reads
# the other warps' stores before they are made (the cycle is per
# implementation set, an IMPL_PINS row; the stubs' 881 became 868 with
# MA-34's eight memops in flight: 867-869 and 885-887 catch it; 880 with
# task 118's launch path ahead of the first launch, at:<cycle> counted from
# it: 874-895 hold a warp, and catch it; the MIU model's 875 became 890, and
# both models' 890 became 905, once the release arrive fenced at MIU, OA 617). The clean
# line must show the held beat (rewind_held). At DA rev 139's sizes (ROB 36,
# RS 62) the other warps' stores land before the skipped wait's load, so
# ccv-sim's values no longer catch the control; checkParked does: a held
# beat's lanes must resume at the wait its beat named.
hw=$(impl_pins held-wait demote=880); hw=${hw#demote=}
log="$B/kernel_transp4_held_wait.log"
CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:$hw "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$log" 2>&1
w=$(ok "$log")
[ "$(cover "$log" rewind_held)" -gt 0 ] 2>/dev/null || w="$w rewind_held=$(cover "$log" rewind_held)"
w=${w# }
if [ -z "$w" ]; then
  say "transp4 demoted at $hw, a warp held at its wait" "PASS (rewind_held=$(cover "$log" rewind_held), restored to its wait, == ccv-sim)"
else
  bad "transp4 demoted at $hw, a warp held at its wait" "$w"
fi
log="$B/kernel_fet-ignore-held.log"
CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:$hw "$SKEL" --kernel build/oracle/transp4/oracle.jsonl --break fet-ignore-held >"$log" 2>&1
if grep -q "^CHECK parked warp [0-9]* lane [0-9]* resumes at [0-9a-f]*, past the wait" "$log" ||
   [ "$(field "$log" mem_mismatch)" -gt 0 ] 2>/dev/null; then
  say "--break fet-ignore-held: past its wait" "PASS (transp4: $(grep -c '^CHECK parked warp' "$log") lane(s) past the held wait, mem_mismatch=$(field "$log" mem_mismatch))"
else
  bad "--break fet-ignore-held" "the warp resumed past its wait unnoticed: $(grep '^KERNEL' "$log")"
fi
# A demotion's straggler (AR 395 (1), OI-189): lnorm1 demoted at cycle 382
# (368 before the release arrive fenced at MIU, OA 617; 380-384 walk it)
# (332 before the testbench's 20+-5, DA rev 132; 324-329 also walk it, but
# there no-straggler-walk diverges only in memory)
# (328 in OI's tree, whose timing differs; 342 under both block models, DI's
# re:TI-503, an IMPL_PINS row)
# leaves a uop of the warp in DEC under rename backpressure past OOE's walk;
# OOE walks it on arrival and beats its lanes, and FET migrates only once the
# warp's credits are back to full (AR 395 (3)). no-straggler-walk drops it
# unwalked, so its lanes keep FET's PC past it and lose those instructions.
sdem=$(impl_pins lnorm1-straggler demote=382); sdem=${sdem#demote=}
log="$B/kernel_lnorm1_straggler.log"
CCV_RAU_DEMOTE=at:$sdem "$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl >"$log" 2>&1
w=$(ok "$log" decq_straggler_beat=1)
if [ -z "$w" ]; then
  say "lnorm1 demoted at $sdem: a straggler walked on arrival" "PASS (decq_straggler_beat=1)"
else
  bad "lnorm1 demoted at $sdem, straggler walk" "$w"
fi
log="$B/kernel_no-straggler-walk.log"
CCV_RAU_DEMOTE=at:$sdem "$SKEL" --kernel build/oracle/lnorm1/oracle.jsonl --break no-straggler-walk \
  --cycles 300000 >"$log" 2>&1
if [ "$(field "$log" finished)" != 1 ] || [ "$(field "$log" gpr_mismatch)" != 0 ]; then
  say "--break no-straggler-walk: the straggler's lanes lose it" "PASS (finished=$(field "$log" finished) gpr_mismatch=$(field "$log" gpr_mismatch))"
else
  bad "--break no-straggler-walk" "went unnoticed: $(grep '^KERNEL' "$log")"
fi

# Both block models with refill notices on (MA rev 134, re OA-453; MI-9):
# the DCU model's default sends none, so OA-23's hint contract is held here.
# The MIU model declines a second promise on a slot taken that cycle
# (hint_slot_taken) and is otherwise clean, and each control breaking a
# promise must be caught. vadd4 holds == ccv-sim, cmpl_hint and four of the
# controls. The slot-taken case is taken from vadd4 OR mload (DI-32): under
# the spec's miss-wait rule (DCU slice 2, part 1: a merge list of 4, a bank's
# later misses waiting behind its waiting miss) vadd4's later loads re-look as
# late hits and DCU never sends two notices a cycle on one slot, while mload
# reaches it under either DCU model; so the bin, and the hint-same-slot
# control that needs it, hold before and after.
MODELS="CCV_MIU_IMPL=model CCV_DCU_IMPL=model CCV_DCU_NOTICE=1"
hs_sum=0; w_all=""; ch=""
for k in vadd4 mload; do
  log="$B/kernel_${k}_models.log"
  env $MODELS "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$log" 2>&1
  w=$(ok "$log")
  [ -z "$w" ] || w_all="$w_all $k:$w"
  hs=$(cover "$log" hint_slot_taken); hs_sum=$((hs_sum + ${hs:-0}))
  [ "$k" = vadd4 ] && ch=$(cover "$log" cmpl_hint)
done
[ "$hs_sum" -gt 0 ] || w_all="$w_all hint_slot_taken=0 on vadd4 and mload (want >0)"
[ "${ch:-0}" -gt 0 ] || w_all="$w_all vadd4 cmpl_hint=${ch:-0} (want >0)"
if [ -z "$w_all" ]; then
  say "vadd4 and mload, both models, notices on: == ccv-sim, hints held" "PASS (hint_slot_taken=$hs_sum, cmpl_hint=$ch)"
else
  bad "vadd4 and mload, both models, notices on" "${w_all# }"
fi
for spec in late-refill:dcu_miu_fill_ntc:on_time:vadd4 notice-wrong-id:dcu_miu_fill_ntc:same_keys:vadd4 \
            late-cmpl:miu_ooe_cmpl_hint:on_time:vadd4 hint-wrong-tag:miu_ooe_cmpl_hint:same_keys:vadd4 \
            hint-same-slot:miu_ooe_cmpl_hint::vadd4,mload; do
  brk=${spec%%:*}; rest=${spec#*:}; chan=${rest%%:*}; rest=${rest#*:}; prop=${rest%%:*}; ks=${rest#*:}
  caught=""
  for k in ${ks//,/ }; do
    log="$B/kernel_${brk}_${k}_models.log"
    env $MODELS "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --break "$brk" >"$log" 2>&1
    n=$(grep -c "u_${chan}_notice_s[0-9]*\.g_${prop:-[a-z_]*}_as" "$log")
    f=$(field "$log" check_failures)
    if [ "$n" -gt 0 ] || [ "${f:-0}" -gt 0 ]; then caught="$k: $n notice violations, ${f:-0} checks"; break; fi
  done
  if [ -n "$caught" ]; then
    say "--break $brk, both models: caught" "PASS ($caught)"
  else
    bad "--break $brk, both models" "went unnoticed on ${ks//,/ and }"
  fi
done
# DCU model slice 2 (DI-32; DCU spec tab rev 104): miss buffers, fills,
# eviction and writeback, each broken on a kernel that reaches it. The
# model must be caught every time: a CHECK, a mismatch, a violation or a
# run that does not finish. dcu-miss-reorder needs notices on (both
# models); dcu-wb-drop is drop-writeback's spec name. Parts 3-4 (DI-33):
# a store writing a line it does not own (dcu-st-shared) and a store hit
# leaving the line clean (dcu-st-dirty). dcu-fill-nostale, dcu-wb-store,
# dcu-st-noorder, dcu-st-mergeall, dcu-ue-* and dcu-prb-* reach no kernel
# here (MIU holds a load behind its older store; no probe or UE injection
# yet), nor does dcu-wb-refetch since the DCU model takes a loser's miss at
# its D2 (DI-49): DI's unit tests hold them (sim/dcu/dcu_test.cpp;
# dcu-wb-refetch-control). dcu-ft-margin (DI-43) answers a lookup from a
# fold row read in a fill's write margin, which the model's check refuses.
for spec in dcu-fill-early:vadd4:dcu dcu-ft-margin:vadd6:dcu dcu-mshr-nomerge:lnorm1:dcu dcu-miss-reorder:vadd4:models \
            dcu-wb-early:slotform:dcu dcu-wb-drop:slotform:dcu \
            dcu-st-shared:narrowadd:dcu dcu-st-dirty:rope:dcu; do
  brk=${spec%%:*}; rest=${spec#*:}; k=${rest%%:*}; set=${rest#*:}
  # dcu-ft-margin's kernel per implementation set (IMPL_PINS, MI-185 (4)):
  # under the MIU model vadd6 never reads a fold row in a fill's margin;
  # stream does, at cap 2 (MA 628) and at cap 1 with the room (MA 681).
  if [ "$brk" = dcu-ft-margin ]; then k=$(impl_pins dcu-ft-margin kernel=$k); k=${k#kernel=}; fi
  envs="CCV_DCU_IMPL=model"; [ "$set" = models ] && envs=$MODELS
  log="$B/kernel_${brk}_dcu.log"
  env $envs "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --break "$brk" >"$log" 2>&1
  why=$(ok "$log")
  if [ -n "$why" ]; then
    say "--break $brk ($k, DCU model): caught" "PASS ($why)"
  else
    bad "--break $brk ($k, DCU model)" "went unnoticed: $(grep '^KERNEL' "$log")"
  fi
done
bad_k=""
for k in $(ls -d test/kernels/*/ | xargs -n1 basename); do
  CCV_RAU_DEMOTE=mlc "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$B/kernel_${k}_swap.log" 2>&1
  w=$(ok "$B/kernel_${k}_swap.log")
  [ -z "$w" ] || bad_k="$bad_k $k($w)"
done
n_par=$(cat "$B"/kernel_*_swap.log | sed -n 's/.* parked=\([0-9]*\) .*/\1/p' | awk '{n+=$1} END {print n+0}')
# order_diff (AR's responses TI-27, rev 134): a restored diverged warp whose
# own pick departs from ccv-sim's follows ccv-sim's group, a named exception
# to the swap-boundary rule, so each kernel's count is printed.
od=""
for k in $(ls -d test/kernels/*/ | xargs -n1 basename); do
  n=$(cover "$B/kernel_${k}_swap.log" order_diff)
  [ "${n:-0}" = 0 ] || od="$od $k=$n"
done
if [ -z "$bad_k" ]; then
  say "every kernel with the swap on == ccv-sim" "PASS ($n_par parks, each restored; order_diff:${od:- none})"
else
  bad "every kernel with the swap on" "${bad_k# }"
fi
for k in stall swap; do
  log="$B/kernel_${k}_swap.log"
  w=$(ok "$log" demote=1 parked=1 rewound=1 restored=1 resumed=1)
  if [ -z "$w" ]; then
    say "$k: warp 0 parked, restored, resumed == ccv-sim" "PASS (rows, predicates and lane PCs at its boundary)"
  else
    bad "$k swapped" "$w"
  fi
done
# The replay drain (TI-21): the demotion's squash sends a bulk discard, MIU
# ends each of the warp's loads in flight with a replay completion and
# orphans its DCU requests, and reports the warp ready to RAU once they are
# home. RAU restores only a ready warp (RAU spec rev 25), so the restored
# warp's replayed load hits (stall's one L1 hit; none without the swap).
# A drain of many orphans: spmbank's discard orphans 19 requests under every
# MIU and DCU implementation set, all home before the warp is ready. It was
# vadd4's, paced by the decode queue (TI-46 (b), OI-111), until MA-34's eight
# memops in flight (DA rev 136) completed vadd4's one MLC miss before RAU
# demotes it under the stubs too, as the MIU model already did (MI-4 (A)(4)):
# no drain forms there under any implementation set.
# At OA 519's CCV_DEMOTION_THRESHOLD_MLC of 75 spmbank demotes after its 19
# requests are home (orphan=0), so its drain runs at the old 50 through the
# OOE model's CSR stand-in: the threshold only places the demotion, and the
# check still asks every orphan home before the warp is ready.
sborph=19
CCV_OOE_CONFIG=demote_mlc_miss=50 CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/spmbank/oracle.jsonl >"$B/kernel_spmbank_drain.log" 2>&1
w=$(ok "$B/kernel_stall_swap.log" bulk_discard=1 replay=1 orphan=1 ready=1 l1_hit=1 provisional=0)
w2=$(ok "$B/kernel_spmbank_drain.log" bulk_discard=1 orphan=$sborph ready=1 restored=1)
if [ -z "$w$w2" ]; then
  say "replay drain: loads replayed, orphans home, then restored" "PASS (stall's replay hits and orphan home; spmbank's $sborph orphans home, then ready)"
else
  bad "replay drain" "stall: $w; spmbank: $w2"
fi
rd() { CCV_RAU_DEMOTE=mlc "$SKEL" --kernel "build/oracle/$1/oracle.jsonl" --break "$2" >"$B/kernel_$1_$2.log" 2>&1; }
rd swap drop-replay
if [ "$(field "$B/kernel_swap_drop-replay.log" finished)" != 1 ]; then
  say "--break drop-replay: the demotion never drains" "PASS"
else
  bad "--break drop-replay" "a load with no completion drained anyway"
fi
rd swap replay-twice
if grep -q "^CHECK ooe: completion for rob tag [0-9]*, which is not in the ROB" "$B/kernel_swap_replay-twice.log"; then
  say "--break replay-twice: OOE refuses the second completion" "PASS"
else
  bad "--break replay-twice" "two completions for one load went unnoticed"
fi
# The fault lead (OI-125; AR's rev 314): lead_fault on ccv_miu_ooe_cmpl is
# status == 1, a cycle ahead with the valid, and OOE holds that equality on
# every completion. lead-fault-replay sets it on each replay the demotion's
# drain sends (OA rev 376's first rule, status nonzero).
rd swap lead-fault-replay
n=$(grep -c "^CHECK ooe: rob tag [0-9]* completion's lead_fault 1 is not its status 2 == fault" "$B/kernel_swap_lead-fault-replay.log")
if [ "$n" -gt 0 ] && [ "$(field "$B/kernel_swap_lead-fault-replay.log" check_failures)" = "$n" ]; then
  say "--break lead-fault-replay: OOE refuses a replay's fault lead" "PASS ($n replays)"
else
  bad "--break lead-fault-replay" "$n refused: $(grep '^KERNEL' "$B/kernel_swap_lead-fault-replay.log")"
fi
rd swap no-ready
if [ "$(field "$B/kernel_swap_no-ready.log" finished)" != 1 ] &&
   [ "$(cover "$B/kernel_swap_no-ready.log" restored)" = 0 ]; then
  say "--break no-ready: RAU restores only a ready warp" "PASS"
else
  bad "--break no-ready" "a warp MIU never reported ready was restored"
fi
rd stall early-ready
if [ "$(cover "$B/kernel_stall_early-ready.log" l1_hit)" = 0 ]; then
  say "--break early-ready: the replay misses again" "PASS"
else
  bad "--break early-ready" "a restore before the orphans were home still hit"
fi
# A provisional restore (AR's revs 115-116, RAU spec rev 25; a knob,
# CCV_RAU_READY=0): with a free slot, no ready parked warp and no launch
# pending, RAU restores the oldest parked warp before its ready report
# (stall: 47 cycles sooner than waiting). Until the report it may demote again whenever a ready warp or a
# launch wants its slot, its P count starting at the report: provswap's
# warp 0, restored on a 1,000-cycle line, demotes again when warp 1's
# 250-cycle line lands first. OOE's thresholds are raised for provswap (a
# model setting), so only those two lines trigger, not the cold misses.
# CCV_RAU_CONCURRENT=1 since the walk became the default (demote_walk=1,
# OA 466): warp 0's walked demotion is still in flight when warp 1's
# trigger comes at cycle 351, and a one-at-a-time RAU declines it, so the
# scenario never forms; overlapped, the counts are the same at either
# walk setting.
CCV_RAU_READY=0 CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/stall/oracle.jsonl \
  >"$B/kernel_stall_prov.log" 2>&1
w=$(ok "$B/kernel_stall_prov.log" provisional=1 prov_demote=0)
pv() { CCV_RAU_CONCURRENT=1 CCV_RAU_READY=0 CCV_OOE_CONFIG=demote_mlc_miss=150,demote_fallback=150 CCV_RAU_DEMOTE=mlc "$SKEL" \
         --kernel build/oracle/provswap/oracle.jsonl "$@"; }
pv >"$B/kernel_provswap_prov.log" 2>&1
w2=$(ok "$B/kernel_provswap_prov.log" provisional=2 prov_demote=1 restored=3)
if [ -z "$w$w2" ]; then
  say "provisional restores, one demoted for a ready warp" "PASS (stall; provswap's warp 0 == ccv-sim)"
else
  bad "provisional restore" "stall: $w; provswap: $w2"
fi
pv --break guard-at-restore >"$B/kernel_provswap_guard-at-restore.log" 2>&1
if [ "$(cover "$B/kernel_provswap_guard-at-restore.log" prov_demote)" = 0 ]; then
  say "--break guard-at-restore: the warp keeps the slot" "PASS"
else
  bad "--break guard-at-restore" "a provisional warp held to P from its restore still demoted"
fi
CCV_RAU_READY=0 rd stall demote-unwanted
if [ "$(cover "$B/kernel_stall_demote-unwanted.log" prov_demote)" -gt 0 ]; then
  say "--break demote-unwanted: demoted with nobody waiting" "PASS ($(cover "$B/kernel_stall_demote-unwanted.log" prov_demote) times)"
else
  bad "--break demote-unwanted" "a provisional warp is never demoted"
fi
# Evict, the default (DA, 2026-10-22): RAU demotes a warp its trigger names
# whether or not another wants the slot, as stall shows, four warps in four
# slots. Swap (CCV_RAU_MODE=swap) demotes only when one does: none in
# stall, and swap's warp 0 while its warps 4 and 5 wait to launch.
for k in stall swap; do
  CCV_RAU_MODE=swap CCV_RAU_DEMOTE=mlc "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" \
    >"$B/kernel_${k}_swapmode.log" 2>&1
done
w=$(ok "$B/kernel_stall_swapmode.log" demote=0)
w2=$(ok "$B/kernel_swap_swapmode.log" demote=1 restored=1)
if [ -z "$w$w2" ] && [ "$(cover "$B/kernel_stall_swap.log" demote)" = 1 ]; then
  say "evict demotes regardless; swap only for a waiter" "PASS (stall: 1 and 0; swap: 1)"
else
  bad "evict and swap" "stall evict: $(cover "$B/kernel_stall_swap.log" demote); stall swap: $w; swap swap: $w2"
fi
# One row per register (TI-25 (1)): a restore map that gives two registers
# one row is refused by RCU.
rd swap restore-share
if grep -q "^CHECK rcu: warp [0-9]*'s restore map gives R1 and R2 one row" "$B/kernel_swap_restore-share.log"; then
  say "--break restore-share: RCU refuses a shared row" "PASS"
else
  bad "--break restore-share" "a restore map sharing a row was taken"
fi
# A refused demote (TI-25): OOE's fallback threshold lowered (a model
# setting) so brs's warp is demoted after its exit has retired.
ref() { CCV_OOE_CONFIG=demote_fallback=10 CCV_RAU_DEMOTE=fallback "$SKEL" --kernel build/oracle/brs/oracle.jsonl "$@"; }
ref >"$B/kernel_brs_refused.log" 2>&1
w=$(ok "$B/kernel_brs_refused.log" demote=1 refused=1 parked=0)
if [ -z "$w" ]; then
  say "brs: a demote after the exit is refused == ccv-sim" "PASS"
else
  bad "brs refused" "$w"
fi
ref --break ignore-refused >"$B/kernel_brs_ignore-refused.log" 2>&1
if grep -q "^CHECK rau: warp 0 drained after its exit retired" "$B/kernel_brs_ignore-refused.log"; then
  say "--break ignore-refused: RAU refuses the drained report" "PASS"
else
  bad "--break ignore-refused" "a refused demote was migrated"
fi

# A restore's controls: PCA's rows renumbered, so RCU refuses the first
# row out of order (RA-28 (b)), before its round-trip check and the final
# compare see the wrong registers (RI-85 (16): each control matched to its
# own message); and PCA's ack and PCs before its rows, so the restored warp
# reads a register before its row is written (RCU refuses the read: done
# means written, TI-13).
pro="$B/kernel_swap_pca-row-order.log"
CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/swap/oracle.jsonl --break pca-row-order >"$pro" 2>&1
first=$(grep -m1 '^CHECK' "$pro")
if [[ $first =~ ^CHECK\ rcu:\ restore\ of\ warp\ [0-9]+:\ row\ [0-9]+\ where\ row\ [0-9]+\ is\ next\ \(RA-28\ \(b\)\) ]] &&
   [ "$(field "$pro" gpr_mismatch)" -gt 0 ]; then
  say "--break pca-row-order: RCU refuses the row out of order" "PASS ($(grep -c 'RA-28 (b)' "$pro") rows; gpr_mismatch=$(field "$pro" gpr_mismatch))"
else
  bad "--break pca-row-order" "first failure not RCU's RA-28 (b): ${first:-none}"
fi
CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/swap/oracle.jsonl --break early-restore-done \
  >"$B/kernel_swap_early-restore-done.log" 2>&1
n=$(grep -c "^CHECK rcu: seq [0-9]* reads row [0-9]* before its restore row is written" "$B/kernel_swap_early-restore-done.log")
if [ "$n" -gt 0 ]; then
  say "--break early-restore-done: RCU refuses the read" "PASS ($n reads)"
else
  bad "--break early-restore-done" "a restored warp read before its rows were written"
fi
# FET's divergence state migrates in beats (FA-8, TI-917): PCA's stub sends a
# restore's beats 0 and 1 swapped, and FET's gather must refuse the order.
CCV_PCA_IMPL=stub CCV_RAU_DEMOTE=mlc "$SKEL" --kernel build/oracle/swap/oracle.jsonl --break mig-beat-order \
  >"$B/kernel_swap_mig-beat-order.log" 2>&1
n=$(grep -c "^CHECK fet: PCA's restore beats: warp [0-9]*'s beat 1 where beat 0 was due" "$B/kernel_swap_mig-beat-order.log")
if [ "$n" -gt 0 ]; then
  say "--break mig-beat-order: FET refuses a restore's beats out of order" "PASS ($n restores)"
else
  bad "--break mig-beat-order" "FET took a restore's beats out of order"
fi
# The end-of-run hook (FI-25): a block's atEnd runs once, before the KERNEL
# line, and what it raises counts there. --break at-end fails in the first
# block's hook; check-sv-hosted holds the SV host to the same KERNEL line.
"$SKEL" --kernel build/oracle/vadd/oracle.jsonl --break at-end >"$B/kernel_vadd_at-end.log" 2>&1
n=$(grep -c "^CHECK [a-z]*: --break at-end: the end-of-run hook ran (finished=1)" "$B/kernel_vadd_at-end.log")
if [ "$n" = 1 ] && grep -q "^KERNEL .* check_failures=1 " "$B/kernel_vadd_at-end.log"; then
  say "--break at-end: a block's end-of-run check counts in its kernel" "PASS (once, check_failures=1)"
else
  bad "--break at-end" "the end-of-run hook ran $n time(s), or its failure did not count: $(grep -oE 'check_failures=[0-9]+' "$B/kernel_vadd_at-end.log")"
fi

# Parked state, held without restore (CCV_RAU_RESTORE=0, so a parked warp
# ends its run parked): the controls break the map OOE sends RCU, the order
# RCU sends PCA its rows in, the resume PC OOE reports, and the rewind beats'
# PCs; PCA filing two warps at one place; and every warp parked at once.
dem() { CCV_RAU_RESTORE=0 CCV_RAU_DEMOTE=fallback "$SKEL" --kernel build/oracle/stall/oracle.jsonl "$@"; }
# PCA files a warp at the place RAU names (TI-24 (1)): RAU naming one place
# twice is refused. It needs two warps parked, so OOE's fallback threshold
# is lowered for this run (demote_fallback, a model setting): mwmiss then
# parks all four, each matching ccv-sim, instead of how many the default's
# timing happens to park (vadd4 parked two, until OI-45 moved its timing),
# and RAU lets demotions overlap (CCV_RAU_CONCURRENT=1), where the
# environment's RAU runs one at a time.
CCV_RAU_RESTORE=0 CCV_RAU_CONCURRENT=1 CCV_OOE_CONFIG=demote_fallback=20 CCV_RAU_DEMOTE=fallback "$SKEL" \
  --kernel build/oracle/mwmiss/oracle.jsonl --break pca-place \
  >"$B/kernel_demote_pca-place.log" 2>&1
if grep -Eq "^CHECK pca: (cycle [0-9]+: )?place 0 is already held, by warp" "$B/kernel_demote_pca-place.log"; then
  say "--break pca-place: PCA refuses a held place" "PASS"
else
  bad "--break pca-place" "a place named twice was filed: $(grep '^KERNEL' "$B/kernel_demote_pca-place.log")"
fi
log="$B/kernel_mwmiss_demote_all.log"
CCV_RAU_RESTORE=0 CCV_RAU_CONCURRENT=1 CCV_OOE_CONFIG=demote_fallback=20 CCV_RAU_DEMOTE=fallback "$SKEL" \
  --kernel build/oracle/mwmiss/oracle.jsonl >"$log" 2>&1
w=$(ok "$log" parked=4)
if [ -z "$w" ]; then
  say "mwmiss, every warp parked == ccv-sim" "PASS (4 places, each warp at its boundary)"
else
  bad "mwmiss, every warp parked" "$w"
fi
for spec in "corrupt-map:CHECK parked warp 0 R1 lane" "mig-row-order:CHECK parked warp 0 R0 lane" \
            "resume-pc:CHECK parked warp 0 resumes at" "rewind-pc:CHECK parked warp 0 lane 0 resumes at"; do
  brk=${spec%%:*}; want=${spec#*:}
  dem --break "$brk" >"$B/kernel_demote_$brk.log" 2>&1
  n=$(grep -c "^$want" "$B/kernel_demote_$brk.log")
  if [ "$n" -gt 0 ]; then
    say "--break $brk: the parked check refuses it" "PASS ($n)"
  else
    bad "--break $brk" "PCA's copy was not refused: $(grep '^KERNEL' "$B/kernel_demote_$brk.log")"
  fi
done
# A narrow register parks at its width (O-38; OI-200, OA 469): narrowadd
# demoted at cycle 100 has R2 at 16 bits, so PCA holds its element with zeros
# above, while ccv-sim keeps the slice's old upper half. The parked check
# compares within ccv-sim's width. parked-full-width compares all 32 bits.
log="$B/kernel_narrowadd_park100.log"
CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:100 "$SKEL" --kernel build/oracle/narrowadd/oracle.jsonl \
  --cycles 20000 >"$log" 2>&1
w=$(ok "$log")
if [ -z "$w" ]; then
  say "narrowadd parked at 100, R2 narrow == ccv-sim" "PASS"
else
  bad "narrowadd parked at 100" "$w"
fi
log="$B/kernel_narrowadd_park100_full.log"
CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:100 "$SKEL" --kernel build/oracle/narrowadd/oracle.jsonl \
  --cycles 20000 --break parked-full-width >"$log" 2>&1
n=$(grep -c "^CHECK parked warp 0 R2 lane" "$log")
if [ "$n" -gt 0 ]; then
  say "--break parked-full-width: R2 above its width" "PASS ($n)"
else
  bad "--break parked-full-width" "went unnoticed: $(grep '^KERNEL' "$log")"
fi

# DEC's decode fields (A-75, TI-1): OOE renames and waits on the sources
# src_valid marks, and nothing else, so a real read DEC hides is read stale.
# On vaddslow, whose b[i] lands long after a[i]: with DCU's misses in flight
# together, vadd's two loads land close enough that a hidden R9 is no longer
# stale by luck of timing, and the control would prove nothing.
"$SKEL" --kernel build/oracle/vaddslow/oracle.jsonl --break drop-src-valid >"$B/kernel_drop-src-valid.log" 2>&1
# The issue lead (RA-31) names the hidden source unused too, so RCU also
# refuses each op whose second source DEC hid: both must fire, and nothing
# else.
n=$(grep -c "^CHECK lane [0-9]*: seq 14 operand 1 (R9) " "$B/kernel_drop-src-valid.log")
l=$(grep -c "^CHECK rcu: seq [0-9]*, [^,]*, reads a source its lead says is unused" "$B/kernel_drop-src-valid.log")
if [ "$n" = 32 ] && [ "$l" -gt 0 ] && grep -q "^CHECK rcu: seq 14, C_ADD, reads a source its lead" "$B/kernel_drop-src-valid.log" &&
   [ "$(field "$B/kernel_drop-src-valid.log" check_failures)" = $((32 + l)) ]; then
  say "--break drop-src-valid: seq 14 reads R9 stale" "PASS (32 lanes; RCU refuses $l leads)"
else
  bad "--break drop-src-valid" "$n stale reads (want 32), $l lead refusals: $(grep '^KERNEL' "$B/kernel_drop-src-valid.log")"
fi
# Predicate logic's sources arrive renamed in imm: RCU reading DEC's
# qualifiers instead gets plog's P3 = !P1 | P2 wrong, and its own check, the
# guarded add's lanes and the final compare all say so; the pxor that reads
# P3 (RA-16 (f)) gets P2 wrong as well, refused by RCU and the final compare.
"$SKEL" --kernel build/oracle/plog/oracle.jsonl --break arch-pred-srcs >"$B/kernel_arch-pred-srcs.log" 2>&1
if grep -q "^CHECK rcu: seq 7 P3 = 0000ffff, oracle ffff00ff" "$B/kernel_arch-pred-srcs.log" &&
   grep -q "^CHECK rcu: seq 9 P2 = 00000000, oracle ffffff00" "$B/kernel_arch-pred-srcs.log" &&
   [ "$(field "$B/kernel_arch-pred-srcs.log" pred_mismatch)" = 2 ] &&
   [ "$(field "$B/kernel_arch-pred-srcs.log" check_failures)" = 42 ]; then
  say "--break arch-pred-srcs: plog's P3 and P2 wrong" "PASS (RCU's checks, 16 lanes' enable, the final P3 and P2)"
else
  bad "--break arch-pred-srcs" "a misnamed predicate source went unnoticed: $(grep '^KERNEL' "$B/kernel_arch-pred-srcs.log")"
fi

# Lane-local bypass (A-59, TI-8). With OOE's bypass on, a lane op's
# dependant issues CCV_LAT_LANE_BYP after it, before the result reaches
# RCU's register file: RCU names the producer's slot and age in operand_byp
# and the lane forwards its own result. The lanes answer at the contract, so
# a dependant that took the register file's value instead would read it
# stale. Every kernel must pass so with bypass alone, and with both modes
# off; byp forwards three operands, a third operand among them, and merge a
# merge_data. With both off nothing forwards. (byp forwarded five while
# full-width lane ops could co-issue; at one a cycle, TI-9, tid's third
# reader, seq 8, issues after tid's write lands and reads the register file.
# Four until FET's decode-queue credits, TI-46 (b): the lone warp waits on
# credits, and seq 7 issues after its producer's write lands.)
for k in $(ls build/oracle); do
  for cfg in bypass=1,l1_spec=0 bypass=0,l1_spec=0; do
    log="$B/kernel_${k}_${cfg//[=,]/_}.log"
    CCV_OOE_CONFIG=$cfg "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" >"$log" 2>&1
    why=""
    for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 violations=0; do
      [ "$(field "$log" "${kv%%=*}")" = "${kv#*=}" ] || why="$why ${kv%%=*}=$(field "$log" "${kv%%=*}")"
    done
    [ -z "$why" ] || bad "$k with $cfg" "${why# }"
  done
done
log="$B/kernel_byp_bypass_1_l1_spec_0.log"
nbyp=0; noff=0
for k in $(ls build/oracle); do
  [ "$(cover "$B/kernel_${k}_bypass_1_l1_spec_0.log" lane_byp)" -gt 0 ] && nbyp=$((nbyp + 1))
  [ "$(cover "$B/kernel_${k}_bypass_0_l1_spec_0.log" lane_byp)" = 0 ] || noff=$((noff + 1))
done
if [ "$(cover "$log" lane_byp)" = 3 ] && [ "$(cover "$log" copy)" = 1 ] && [ "$noff" = 0 ]; then
  say "every kernel with bypass alone, and both off" "PASS (forwarding in $nbyp kernels; byp's 3; none with both off)"
else
  bad "byp with bypass" "$(grep -E '^(KERNEL|COVER)' "$log" | xargs)"
fi
bctl() { CCV_OOE_CONFIG=$1 "$SKEL" --kernel "build/oracle/$2/oracle.jsonl" ${3:+--break "$3"} >"$B/kernel_$4.log" 2>&1; }
# RCU never names the producer: each forwarded operand is the stale value
# RCU read, on all 32 lanes, and nothing replays it.
bctl bypass=1 byp no-lane-bypass no-lane-bypass
n=$(grep -cE "^CHECK lane [0-9]+: seq (6 operand 0|9 operand 0|10 operand 2) " "$B/kernel_no-lane-bypass.log")
if [ "$n" = 96 ] && [ "$(field "$B/kernel_no-lane-bypass.log" check_failures)" = 96 ]; then
  say "--break no-lane-bypass: forwards read stale" "PASS (3 operands x 32 lanes)"
else
  bad "--break no-lane-bypass" "$n stale reads (want 96): $(grep '^KERNEL' "$B/kernel_no-lane-bypass.log")"
fi
bctl bypass=1 merge no-lane-bypass no-lane-bypass-merge
if [ "$(grep -c "^CHECK lane [0-9]*: seq 5 merge_data " "$B/kernel_no-lane-bypass-merge.log")" = 16 ]; then
  say "  ...and merge's merge_data" "PASS (its 16 switched-off lanes)"
else
  bad "--break no-lane-bypass (merge)" "the merge_data forward was not missed: $(grep '^KERNEL' "$B/kernel_no-lane-bypass-merge.log")"
fi
# An OOE bypassing a cycle faster than CCV_LAT_LANE_BYP: RCU refuses each
# dependant it meets three cycles behind its producer. Two do: with one RCU
# op a cycle (TI-9) byp's five immediates issue in turn, so seq 6 waits on
# R2's movi rather than on tid, and seq 7 follows it.
bctl bypass=1,lat_lane_byp=3 byp "" early-bypass
n=$(grep -cE "^CHECK rcu: seq [0-9]+ reads operand [0-9] 3 cycles after its lane producer; CCV_LAT_LANE_BYP is 4" "$B/kernel_early-bypass.log")
if [ "$n" = 2 ] && [ "$(field "$B/kernel_early-bypass.log" check_failures)" = 66 ]; then
  say "an OOE bypassing at 3: RCU refuses it" "PASS (2 dependants; their 64 lane reads stale)"
else
  bad "an OOE bypassing at 3" "$n refusals (want 2): $(grep '^KERNEL' "$B/kernel_early-bypass.log")"
fi

# Sectioned lanes (OI-28 to OI-33, TI-9). ccv_ooe_rcu_issue is one slot per
# select resource, S0-S3, P0-P3 and R, and co-issued footprints are disjoint
# (V-60), which OOE's sectioned select (OI-31) guarantees by construction.
# no-resource-cap makes the model grant a second lane op and a second memop
# onto resources already held (inject_double_grant): a second op claims a
# group already held, and RCU refuses every slot the two share: the lane
# sections for one pair, the pipes for three more. (Two more until MIU was
# pipelined, AR-19: vadd's memops now complete sooner, so a third pair is
# ready to issue together. 12 slots then, 16 now.) The DCU model's timing
# leaves three pairs, 12 slots (DI-3): IMPL_PINS keys the count.
nrc=$(impl_pins no-resource-cap v60=16); nrc=${nrc#v60=}
"$SKEL" --kernel "$K" --break no-resource-cap >"$B/kernel_no-resource-cap.log" 2>&1
log="$B/kernel_no-resource-cap.log"
if grep -q "^CHECK rcu: V-60: seq 3's footprint 1111 overlaps seq 2's at S0" "$log" &&
   grep -q "^CHECK rcu: V-60: seq 6's footprint 1111 overlaps seq 4's at P0" "$log" &&
   [ "$(grep -c "^CHECK rcu: V-60: " "$log")" = "$nrc" ]; then
  say "--break no-resource-cap: RCU refuses the overlap" "PASS (V-60: $((nrc / 4)) pairs, $nrc slots, sections and pipes)"
else
  bad "--break no-resource-cap" "$(grep -c "^CHECK rcu: V-60: " "$log") overlaps refused (want $nrc): $(grep '^KERNEL' "$log")"
fi
# A register is a row and a position; a 32-bit one fills its row from 0.
# OOE naming one at position 1 overruns the row: RCU refuses it, the lanes
# refuse the destination, and the next reader of it reads it stale.
"$SKEL" --kernel "$K" --break bad-pos >"$B/kernel_bad-pos.log" 2>&1
log="$B/kernel_bad-pos.log"
if grep -q "^CHECK rcu: seq 2's destination, a 32-bit register at position 1, overruns its row" "$log" &&
   [ "$(grep -c "^CHECK lane [0-9]*: a full-width op whose sections, operands or destination disagree" "$log")" = 32 ]; then
  say "--break bad-pos: RCU and the lanes refuse it" "PASS (seq 2's destination; 32 lanes)"
else
  bad "--break bad-pos" "a register past its row went unnoticed: $(grep '^KERNEL' "$log")"
fi
# A memop's pipe footprint is its width's span from its position (OI-33):
# four pipes at 32 bits. One pipe for each of vadd's memops, MIU refuses all.
"$SKEL" --kernel "$K" --break narrow-pipes >"$B/kernel_narrow-pipes.log" 2>&1
log="$B/kernel_narrow-pipes.log"
n=$(grep -c "^CHECK miu: rob tag [0-9]* has pipes 1, but a 32-bit memop at position 0 takes f" "$log")
if [ "$n" = 8 ] && [ "$(field "$log" check_failures)" = 8 ]; then
  say "--break narrow-pipes: MIU refuses each memop" "PASS (8 memops)"
else
  bad "--break narrow-pipes" "$n refusals (want 8): $(grep '^KERNEL' "$log")"
fi

"$SKEL" --kernel "$K" --break ordering-on-load >"$B/kernel_ordering-on-load.log" 2>&1
log="$B/kernel_ordering-on-load.log"
n=$(grep -c "^CHECK dec: pc 0x[0-9a-f]* has ordering 1 but is not a fence" "$log")
m=$(grep -c "^CHECK miu: rob tag [0-9]* has ordering 1 but is not a fence" "$log")
# OOE's model holds V-36 as an input assumption too (OI, dbe8acd).
o=$(grep -c "^CHECK ooe: V-36: uop seq [0-9]* carries ordering 1 on mem_op 0, not a fence" "$log")
if [ "$n" = 7 ] && [ "$m" = 7 ] && [ "$o" = 7 ] && [ "$(field "$log" check_failures)" = 21 ]; then
  say "--break ordering-on-load: DEC, OOE and MIU refuse" "PASS (7 loads each)"
else
  bad "--break ordering-on-load" "$n DEC, $o OOE and $m MIU refusals (want 7 each): $(grep '^KERNEL' "$log")"
fi

L="$B/kernel_guarded-arrive.log"
"$SKEL" --kernel build/oracle/transp4/oracle.jsonl --break guarded-arrive >"$L" 2>&1
n=$(grep -c "^CHECK dec: seq [0-9]* is a guarded bar.arrive, which DEC refuses under CCV_BAR_RELEASE" "$L")
if [ "$n" -ge 1 ]; then
  say "--break guarded-arrive: DEC refuses it" "PASS ($n arrives)"
else
  bad "--break guarded-arrive" "no DEC refusal: $(grep '^KERNEL' "$L")"
fi

# PI's PCA model in the kernels (PI-1, TI-749; test/pca/test-plan.md K9):
# transp4 demoted at 760 under concurrent migrations reaches a bank stall
# and the 6-cycle write wait, and runs clean. Its control: the same run
# under the stub writes no PCA stats, so the line reads the model it names.
L="$B/kernel_pca_k9.log"; J="$B/kernel_pca_k9.json"; rm -f "$J" "$J.stub"
CCV_PCA_IMPL=model CCV_PCA_STATS="$J" CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:760 \
  "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$L" 2>&1
CCV_PCA_IMPL=stub CCV_PCA_STATS="$J.stub" CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:760 \
  "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$L.stub" 2>&1
bs=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["counters"]["bank_stall"])' "$J" 2>/dev/null)
ww=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["counters"]["max_write_wait"])' "$J" 2>/dev/null)
if [ "$(field "$L" finished)" = 1 ] && [ "$(field "$L" check_failures)" = 0 ] && [ "$(field "$L" gpr_mismatch)" = 0 ] &&
   [ "${bs:-0}" -gt 0 ] && [ "$ww" = 6 ] && [ ! -e "$J.stub" ]; then
  say "PCA model: transp4 at:760 stalls a bank (K9)" "PASS (bank_stall=$bs max_write_wait=$ww; the stub writes no stats)"
else
  bad "PCA model: transp4 at:760 stalls a bank (K9)" "bank_stall=${bs:-none} max_write_wait=${ww:-none} stub_stats=$([ -e "$J.stub" ] && echo yes || echo no): $(grep '^KERNEL' "$L")"
fi

# PCA model's ECC in a kernel (PI-13; pca-impl.md section 5), the model named
# so the check holds whichever PCA is the default: transp4 at:760
# with one flipped bit (CCV_PCA_ECC_INJECT=0:6:130) is corrected (ce=1) and
# runs clean. Control pca-ecc-off: the model sends the row uncorrected, and
# the bad register value surfaces as lane and MIU check failures.
L="$B/kernel_pca_ecc.log"; Lb="$B/kernel_pca_ecc_off.log"; J="$B/kernel_pca_ecc.json"; rm -f "$J"
CCV_PCA_IMPL=model CCV_PCA_STATS="$J" CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:760 CCV_PCA_ECC_INJECT=0:6:130 \
  "$SKEL" --kernel build/oracle/transp4/oracle.jsonl >"$L" 2>&1
CCV_PCA_IMPL=model CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:760 CCV_PCA_ECC_INJECT=0:6:130 \
  "$SKEL" --kernel build/oracle/transp4/oracle.jsonl --break pca-ecc-off >"$Lb" 2>&1
ce=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["counters"]["ce"])' "$J" 2>/dev/null)
nb=$(field "$Lb" check_failures)
if [ "$(field "$L" finished)" = 1 ] && [ "$(field "$L" check_failures)" = 0 ] && [ "$(field "$L" gpr_mismatch)" = 0 ] &&
   [ "$(field "$L" mem_mismatch)" = 0 ] && [ "${ce:-0}" -ge 1 ] && [ "${nb:-0}" -gt 0 ]; then
  say "PCA model: transp4 ECC flip corrected; pca-ecc-off caught" "PASS (ce=$ce; control: $nb check failures)"
else
  bad "PCA model: transp4 ECC flip corrected; pca-ecc-off caught" "ce=${ce:-none} control=${nb:-none}: $(grep '^KERNEL' "$L")"
fi

"$SKEL" --kernel "$K" --break memop-ordering >"$B/kernel_memop-ordering.log" 2>&1
log="$B/kernel_memop-ordering.log"
n=$(grep -c "^CHECK miu: rob tag [0-9]* has ordering 1 but is not a fence" "$log")
o=$(grep -c "^CHECK ooe: V-36: uop seq [0-9]* carries ordering 1 on mem_op 0, not a fence" "$log")
if [ "$n" = 7 ] && [ "$o" = 7 ] && [ "$(field "$log" check_failures)" = 14 ]; then
  say "--break memop-ordering: OOE and MIU refuse each" "PASS (7 loads)"
else
  bad "--break memop-ordering" "$n MIU and $o OOE refusals (want 7 each): $(grep '^KERNEL' "$log")"
fi

# -- backpressured channels (AR's response TI-22) -------------------------------
# A channel whose receiver may hold behind a stall (schema: backpressure) is
# held to CCV_P_TIMEOUT_BP, a watchdog; what it measures is reported here, the
# longest any message waited in one of its slots in any kernel, so a kernel
# near the watchdog shows as a sizing signal before it is a failure.
bp=$(cat "$B"/kernel_*.log 2>/dev/null | sed -n 's/^BPAGE \([^ ]*\) max=\([0-9]*\) watchdog=\([0-9]*\)$/\1 \2 \3/p' |
     sort -k1,1 -k2,2n | awk '{m[$1]=$2; w[$1]=$3} END {for (c in m) printf "%s %d of %d; ", c, m[c], w[c]}')
if [ -n "$bp" ]; then
  say "backpressured channels: longest wait" "PASS (${bp%; })"
else
  bad "backpressured channels: longest wait" "no BPAGE line in any kernel's log"
fi

# -- out of order (Daniel, 2026-10-21) -----------------------------------------
# A suite of hazard-free kernels runs the OOE as an in-order machine and
# passes whatever its reordering does. So every kernel's trace is measured
# (tools/check-ooo.py, over retired instructions): how many issued ahead of
# an older instruction of their warp, and how deep. The suite must reach its
# floor, and each kernel written to force reordering its own bounds (OOO_WANT,
# step 2). The control: the same traces held in program order, as an
# in-order machine would at best issue them, must fail the floor.
# The floor sits below today's suite (ahead 69, depth 9, 12 kernels), so a
# timing change has room; the bounds below are the kernels' purpose.
OOO_FLOOR="ahead=50,depth=6,kernels=10"
OOO_STALLED=(
  "stall:0:300"                # warps 1 to 3 finish well before warp 0's slow line
)
OOO_WANT=(
  "chains:ahead>11 depth>6"    # the pairs behind a chain of eight adds
  "missrun:ahead>15 depth>3"   # twenty instructions under a miss and its chain
  "ldpar:ahead>3"              # four hits ahead of a miss's dependant
  "mlp:ahead>5 depth>4"        # each iteration's load ahead of the last's add
  "mwmiss:ahead>30"            # four warps' work past each warp's miss
  "stall:ahead>50"             # the other warps', and warp 0's own, under its miss
)
ooo_traces=""
for d in test/kernels/*/; do
  k=$(basename "$d")
  "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --trace "$B/ooo_$k.ccvtrace" >"$B/ooo_$k.log" 2>&1
  ooo_traces="$ooo_traces $B/ooo_$k.ccvtrace"
done
want_args=()
for w in "${OOO_WANT[@]}"; do want_args+=(--want "$w"); done
for w in "${OOO_STALLED[@]}"; do want_args+=(--stalled "$w"); done
if out=$(python3 tools/check-ooo.py --floor "$OOO_FLOOR" "${want_args[@]}" $ooo_traces 2>&1); then
  say "kernels issue out of order" "PASS ($(sed -n 's/^OOO suite //p' <<<"$out"))"
else
  bad "kernels issue out of order" "$(grep -m3 '^OOO FAIL' <<<"$out" | sed 's/^OOO FAIL //' | xargs)"
fi
# The stall bound's control: DCU one miss at a time, so the other warps' fast
# misses wait behind warp 0's slow line, and they finish after it.
"$SKEL" --kernel build/oracle/stall/oracle.jsonl --break dcu-one-miss \
  --trace "$B/ooo_stall-blocking.ccvtrace" >"$B/kernel_dcu-one-miss.log" 2>&1
if out=$(python3 tools/check-ooo.py --stalled stall-blocking:0:300 "$B/ooo_stall-blocking.ccvtrace" 2>&1); then
  bad "--break dcu-one-miss: the stall bound fails" "passed: $(grep '^OOO stall' <<<"$out")"
elif [ "$(field "$B/kernel_dcu-one-miss.log" gpr_mismatch)" = 0 ]; then
  say "--break dcu-one-miss: the stall bound fails" "PASS ($(grep -m1 '^OOO FAIL' <<<"$out" | sed 's/^OOO FAIL stall-blocking: //'))"
else
  bad "--break dcu-one-miss" "the run itself went wrong: $(grep '^KERNEL' "$B/kernel_dcu-one-miss.log")"
fi
if out=$(python3 tools/check-ooo.py --in-order --floor "$OOO_FLOOR" "${want_args[@]}" $ooo_traces 2>&1); then
  bad "--in-order: the same traces in program order" "passed the floor: $(sed -n 's/^OOO suite //p' <<<"$out")"
elif grep -q '^OOO suite ahead=0 depth=0 kernels=0 ' <<<"$out"; then
  say "--in-order: the same traces in program order" "PASS (fails the floor: nothing reordered)"
else
  bad "--in-order: the same traces in program order" "reordered still: $(sed -n 's/^OOO suite //p' <<<"$out")"
fi

exit $fail
