//===-- kernel.h - Stage 3 S1: a kernel through the machine -------*- C++ -*-===//
//
// Functional stubs behind the same ports the S0 exerciser used, one per
// block, so a real instruction stream flows over the real channel path with
// the checker bank still judging every slot. Timing is placeholder (§8:
// fixed latency, no arbitration worth the name); what S1 establishes is that
// every value an instruction needs can travel the channels that exist, and
// where it cannot.
//
// The path, as vadd exercises it:
//
//   RAU --launch--> FET --itlb--> MIU --itlb--> FET
//   FET --ifill--> MLC --req--> EXB --tl_out--> testbench memory
//       testbench --tl_in--> EXB --rsp--> MLC --ifill_rsp--> FET
//   FET --instr--> DEC --uop--> OOE --issue--> RCU --ops--> 32 LANEs
//       LANEs --res--> RCU --done--> OOE
//   loads/stores: OOE --memop--> MIU;  RCU --addr--> MIU --req--> DCU
//       DCU --req--> MLC --> EXB --> testbench, and back;
//       MIU --data--> RCU, MIU --cmpl--> OOE, OOE --retire--> MIU (stores)
//
// Encodings the payload spec leaves open are chosen here and listed in
// docs/skeleton.md ("S1 wire conventions"); each is a placeholder the owning
// block's session replaces.
//===----------------------------------------------------------------------===//
#ifndef CCV_SKEL_KERNEL_H
#define CCV_SKEL_KERNEL_H

#include "ccv_params.h"
#include "machine.h"
#include "oracle.h"

#include <algorithm>
#include <array>
#include <deque>
#include <functional>
#include <map>
#include <memory>
#include <set>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace ccv {
namespace skel {

/// An instruction's identity carries its warp in the sequence's top bits
/// and its place in that warp's oracle stream below (kSeqWarpLsb): each
/// warp's identities rise in fetch order, and warp 0's are the oracle's
/// own sequence numbers, as before there were several. The warp is the
/// ORACLE's index, which FET takes from the host's binding of its context
/// (Kernel::orcIdx; WI-26 (1)), so identities of a context's successive
/// warps never collide; with the RAU stub it is the warp_id too.
constexpr unsigned kSeqWarpLsb = 24;
inline uint32_t warpSeq(unsigned warp, uint64_t seq) {
  return uint32_t(warp) << kSeqWarpLsb | uint32_t(seq & ((1u << kSeqWarpLsb) - 1));
}
inline unsigned seqWarp(uint32_t seq) { return seq >> kSeqWarpLsb; }
inline uint32_t seqIndex(uint32_t seq) { return seq & ((1u << kSeqWarpLsb) - 1); }

struct Kernel {
  /// ccv-sim's run of each warp: warp w is one CTA, ctaid orcs[w].ctaid,
  /// alone in its CTA, since ccv-sim runs one warp a CTA. One unless the
  /// kernel launches several (kernel.cfg CTAS, tools/gen-oracle.sh).
  std::vector<Oracle> orcs = std::vector<Oracle>(1);
  /// Load the oracle at `path` as warp 0 and its siblings, <path less
  /// .jsonl>.<w>.jsonl for w = 1, 2, ..., as warps 1 upward.
  std::string loadOracles(const std::string &path);
  /// A hardware warp context's oracle, bound per lifetime (WI-26 (1), TI-707):
  /// RAU's warp_id is the context its pick chose, not the oracle's index, so
  /// a context a later CTA reuses runs another warp's oracle. The host binds
  /// a context as RAU sends its launch or restore-allocate on
  /// ccv_rau_ooe_alloc, to the oracle whose (ctaid, warp_in_cta) the message
  /// carries, and releases it as RAU sends the context's free (Stub::cycle;
  /// a check, never a decision). A record of the warp's lifetime (finals,
  /// faults, killed, parked, the retire order and every instruction's
  /// identity, warpSeq) is keyed by the ORACLE index; what holds a hardware
  /// id translates it through orcIdx while the context is bound. With the
  /// RAU stub, warp w is context w for life, so the binding is the identity.
  ///   orc-by-hw  the binding ignored: a context is its own oracle, as
  ///              before, which a reused context's checks then take wrongly
  void bindCtx(unsigned hw, uint32_t ctaid, uint32_t warp_in_cta);
  void unbindCtx(unsigned hw);
  /// The oracle index context hw is bound to; fails (once a lifetime) if
  /// it is unbound, and answers hw then so the run goes on reporting.
  unsigned orcIdx(unsigned hw);
  Oracle &orcOf(unsigned hw) { return orcs[orcIdx(hw)]; }
  /// The context oracle w last ran in (w until it is bound): where its
  /// registers are read at the end if it never exited.
  unsigned ctxOf(unsigned w) const {
    auto i = orc_ctx_.find(w);
    return i == orc_ctx_.end() ? w : i->second;
  }
  std::map<unsigned, unsigned> ctx_orc_;   ///< bound context -> oracle index
  std::map<unsigned, unsigned> ctx_last_;  ///< a context's last oracle, kept across its free (WI rev 33)
  std::map<unsigned, unsigned> orc_ctx_;   ///< oracle index -> its last context
  std::set<unsigned> unbound_said_;        ///< contexts whose unbound use was reported
  const Record *bySeq(uint32_t seq) const {
    const unsigned w = seqWarp(seq);
    if (const LaneUop *u = laneUop(seq)) return &u->rec;
    return w < orcs.size() ? orcs[w].bySeq(seqIndex(seq)) : nullptr;
  }

  // -- per-lane identity (TI-881; FET F15 (19)-(20)) --------------------------
  /// FET's model picks its own groups: it may split what ccv-sim issued as
  /// one record and merge lanes ccv-sim issued in separate records at one
  /// PC. So the host keeps a next-record cursor per lane, not per record
  /// group (a), and names each uop FET sends by one identity of its own: its
  /// warp, PC and mask, and for each lane in the mask that lane's own next
  /// record. The identity's record (bySeq) is the uop's: every field the
  /// word decides from any of those records, which all hold the same word
  /// (asserted, (b): bin fet_merge when the lanes span records), and each
  /// lane's values, accesses and branch outcome from its own record, an
  /// inactive lane's from where its own run stands (c). A stub FET follows
  /// ccv-sim's records, so its uops keep the records' own identities.
  /// Identities count up from kLaneSeqBase in fetch order, so an identity's
  /// seq orders a warp's uops as FET fetched them.
  static constexpr uint32_t kLaneSeqBase = 1u << 23;
  struct LaneUopId {
    unsigned orc = 0;
    uint32_t mask = 0;                 ///< FET's group
    uint32_t sim_mask = 0;             ///< the lanes' records' groups, ORed
    bool differs = false;              ///< not one ccv-sim record's group
    std::array<int32_t, kLanes> ridx;  ///< each lane's record index, -1 off the mask
    std::array<uint32_t, kLanes> pos;  ///< the lane cursors before it (a restore's)
  };
  /// A uop FET named. Its record is ccv-sim's own where the one built from
  /// its lanes' records equals it (every uop that follows ccv-sim's group),
  /// else the built one, held in `own` (task 64: a copy per fetched uop was
  /// half of coremark128priv's memory).
  struct LaneUop : LaneUopId {
    LaneUop(const LaneUopId &id, std::unique_ptr<Record> o, const Record &r)
        : LaneUopId(id), own(std::move(o)), rec(r) {}
    std::unique_ptr<Record> own;       ///< the built record, or null
    const Record &rec;                 ///< the uop's record, built from its lanes'
  };
  struct LaneCursor {
    bool built = false;
    std::array<std::vector<uint32_t>, kLanes> recs;   ///< each lane's records, in order
    std::array<uint32_t, kLanes> pos{};               ///< fetch: each lane's next
    std::map<std::pair<bool, unsigned>, std::vector<uint32_t>> defs;   ///< a register's def records
    uint32_t whole_next = 0;   ///< ccv-sim's next record, while FET has followed its order
    bool departed = false;     ///< FET's order or groups have left ccv-sim's
  };
  bool lane_ids = false;                 ///< FET's model names uops per lane (set by it)
  std::deque<LaneUop> lane_uops;
  std::map<unsigned, LaneCursor> lane_cur;   ///< by oracle index
  const LaneUop *laneUop(uint32_t seq) const {
    const uint32_t i = seqIndex(seq);
    if (i < kLaneSeqBase || i - kLaneSeqBase >= lane_uops.size()) return nullptr;
    const LaneUop &u = lane_uops[i - kLaneSeqBase];
    return u.orc == seqWarp(seq) ? &u : nullptr;
  }
  LaneCursor &laneCursor(unsigned orc);
  /// A launch: every lane's cursor at its first record.
  void laneLaunch(unsigned orc);
  /// A restore to the uop `seq` names: the cursors as they stood before it.
  void laneRestore(uint32_t seq);
  /// A redirect by the uop `seq` names squashes every uop of its warp FET
  /// fetched after it: the cursors as they stood after it.
  void laneRedirect(uint32_t seq);
  /// The identity of FET's uop at `pc` for `mask` in oracle `orc`, its lanes'
  /// cursors moved past it. Fails, naming the lane, where a lane's next
  /// record is not at `pc`, or the lanes' records hold different words (b).
  uint64_t laneIdentify(unsigned orc, uint64_t pc, uint32_t mask);
  /// Every lane of warp `orc`'s faulting last record has fetched it.
  bool laneFaultFetched(unsigned orc);
  /// Lane l's value of a register before record index `at` of oracle `orc`
  /// (its own run's, wherever the other lanes stand).
  uint32_t laneValue(unsigned orc, unsigned l, bool pred, unsigned idx, uint32_t at);
  /// (d) An instruction whose result depends on which lanes issue together
  /// (collectives, chwidth's F-WIDTH, a cross-lane read with no barrier),
  /// issued in a group other than ccv-sim's, whose result differs: the run
  /// stops here (bin fet_group_dependent), neither a pass nor a FET failure.
  /// Returns true, and stops the run, when `tid` is such a uop; the caller
  /// then skips its failure. Later failures are moot and not counted.
  bool groupDependent(uint64_t tid, const char *what);
  /// The same for warp `orc`'s latest grouping-dependent uop at `pc` (a
  /// fault, which names no uop): chwidth's F-WIDTH.
  bool groupDependentAt(unsigned orc, uint64_t pc, const char *what);
  /// (d)'s cross-lane read: lane `lane` of uop `tid` loaded a value other
  /// than ccv-sim's from `addr`, which another lane of its warp writes in
  /// ccv-sim's run, after FET's order left ccv-sim's. Stops the run as
  /// groupDependent does, and returns true; else false.
  bool crossLaneRead(uint64_t tid, unsigned lane, uint64_t addr);
  /// How a barrier orders lane j's write at record wi against lane l's read
  /// at record ri, in warp `orc`'s run: 1 the write before, -1 after, 0
  /// unordered (FA rev 196).
  int xlaneOrder(unsigned orc, unsigned j, uint32_t wi, unsigned l, uint32_t ri);
  bool xlane_corrupted = false;   ///< xlane-ordered-corrupt has struck
  /// A grouping-dependent result held as a check is (failHeld): it stops
  /// the run only if its last execution stands, at the end (flushHeld), and
  /// then whatever failed after it is moot (TI-881 (d)).
  bool groupHeld(const std::string &where, uint64_t tid, const char *what);
  struct GroupHeld { std::string what; uint64_t failures; };
  std::map<std::pair<std::string, uint64_t>, GroupHeld> group_held;
  bool group_stop = false;
  std::string group_stop_line;           ///< its FETGROUP line
  uint64_t moot_failures = 0;            ///< failures after the stop
  /// Whether tid is its instruction's last uop: a cracked predicate
  /// transfer retires, as an instruction, with its last uop (TI-36).
  bool lastUop(uint64_t tid);   ///< at retirement: false for a wrong-path uop, named
  std::string name;
  /// Negative controls. Each must make the run FAIL, and say where:
  ///   corrupt-fetch  one instruction byte flipped on its way FET -> DEC
  ///   corrupt-load   one lane's load data flipped on its way MIU -> RCU
  ///   drop-store     MIU discards a committed store instead of writing it
  ///   corrupt-req-id the first EXB -> MLC response carries the wrong req_id,
  ///                  proving responses are matched by id, not by order
  ///   itlb-double    FET asks for a second translation with one outstanding,
  ///                  which the bank's outstanding checker must catch
  ///   corrupt-disp   seq 6's displacement +4 between OOE and MIU, so the AGU
  ///                  computes a wrong address from what it was sent
  ///   drop-negate    OOE drops the guard's negate bit, so vadd's @!P0 branch
  ///                  resolves as taken and redirects fetch to the wrong place
  ///   drop-pred-data RCU withholds pred_data, so sel's lanes see a clear
  ///                  selector (run on the sel kernel)
  ///   corrupt-echo   MIU echoes phys_dst + 1 for seq 12's load, so a stateless
  ///                  RCU writes a[i] into R9 instead of R8
  ///   movi-in-lane   RCU forwards movi/movi48 to the lanes instead of writing
  ///                  the immediate itself; the lanes must refuse them (Q-38)
  ///   srd-selector   DEC reads srd's selector as 2, which is unallocated; its
  ///                  range check, not the zero checks, must catch it
  ///   corrupt-ctaid  RAU sends OOE ctaid + 1, so srd #1's lanes compute a
  ///                  value the oracle disagrees with (run on the srd kernel)
  ///   late-lead      the lane mask is driven with the operands instead of with
  ///                  valid, so each lane takes a stale mask (Q-40)
  ///   corrupt-ckpt   drop-negate's mispredict, with the redirect naming a
  ///                  checkpoint FET did not take for that branch (A-42)
  ///   stale-free     drop-negate's mispredict, with OOE also freeing the
  ///                  checkpoint its redirect restores: the redirect lands
  ///                  first, so FET sees a free for a dead checkpoint (A-58)
  ///   dirty-zero     the zero registers read as garbage instead of zero, so
  ///                  the merge kernel's first guarded writes and its read of
  ///                  an unwritten register take it (A-64)
  ///   wrong-merge    RCU sends a guarded write's second source as merge_data
  ///                  instead of its old destination (merge kernel; A-44)
  ///   skip-copy      OOE issues a masked load without its copy-only op, so
  ///                  the inactive lanes keep the fresh register's stale value
  ///                  (mload kernel; A-38)
  ///   late-copy      RCU holds the copy-only op CCV_LAT_LANE cycles before
  ///                  sending it to the lanes: it lands after the wake OOE
  ///                  cleared copy-pending on (mload kernel; A-38)
  ///   copy-from-new  the copy-only op carries the load's new destination as
  ///                  merge_data instead of its old one (mload kernel; A-33)
  ///   free-new       OOE's retire frees the write's own new register instead
  ///                  of the one it replaced: once the free list wraps, live
  ///                  values are reallocated and overwritten (loop kernel)
  ///   one-line       MIU takes a warp's access to lie in the line of its first
  ///                  active lane, the aligned-only shortcut (unal kernel)
  ///   corrupt-group-mask  FET drops lane 31 from seq 5's group mask, which
  ///                  OOE issues as its issue mask: the lanes refuse it (A-69)
  ///   stale-epoch    FET tags the first instruction after a redirect with the
  ///                  epoch before it; OOE drops it, and it never retires (A-70)
  ///   attr-store-as-load  DEC's sched_attr calls each store a load, so OOE
  ///                  sends MIU a load and the store never lands (A-66)
  ///   ignore-mask    RCU's predicate merge ignores the active mask, so the
  ///                  switched-off lanes' poison lands (pguard kernel; A-43)
  ///   conflate-pred  DEC writes a guarded compare's predicate to its guard,
  ///                  as one pred_reg field did (Q-21; run on the pguard kernel)
  ///   swap-prat0     the final compare reads P0 and P1 through a predicate
  ///                  map with the two swapped, as an OOE reporting a wrong
  ///                  committed map would (OI-3; pguard kernel)
  ///   drop-src-valid DEC clears a two-source ALU op's second src_valid bit,
  ///                  so OOE does not wait on it (TI-1; vadd: seq 14 reads R9
  ///                  stale)
  ///   arch-pred-srcs RCU reads predicate logic's sources as DEC's qualifiers,
  ///                  not OOE's renamed predicates (TI-1; plog)
  ///   no-lane-bypass RCU never sets operand_byp, so a dependant OOE woke at
  ///                  CCV_LAT_LANE_BYP takes the stale value it read from the
  ///                  register file (TI-8; with CCV_OOE_CONFIG=bypass=1)
  ///   no-resource-cap OOE's select grants a second lane op and a second memop
  ///                  onto resources already held (inject_double_grant), and
  ///                  the second lead takes the next free slot of
  ///                  ccv_ooe_rcu_issue: RCU refuses the overlap (V-60, TI-9)
  ///   bad-pos        OOE names the first GPR-writing lane op's 32-bit
  ///                  destination at position 1, overrunning its row: RCU
  ///                  refuses it (TI-9)
  ///   narrow-pipes   OOE gives every memop the one pipe P0, not a 32-bit
  ///                  memop's four: MIU refuses it (OI-33, TI-9)
  ///   ordering-on-load DEC gives every load ordering 1, which only a fence
  ///                  may carry: DEC's output assertion refuses it (IS-11)
  ///   memop-ordering the same from a DEC without that assertion: MIU
  ///                  refuses each memop it reaches (IS-11, mem_op 0xE)
  ///   dcu-one-miss   DCU keeps one miss in flight, as it once did: a fast
  ///                  miss waits behind a slow one, and the stall kernel's
  ///                  other warps finish after the stalled one
  ///   exempt-any     under the declared credit exemptions, every memop is
  ///                  sent credit-free, not only an A3 (AR 436, TI-619 (i)):
  ///                  the sender's badExempt and overCredit refuse it
  ///   a3-credit-return  MIU takes an A3 as holding a credit and returns
  ///                  one for it on its slot, A1's as well (ii): one credit
  ///                  too many, the bank's no_phantom_credit and overCredit
  ///   a1-credit-at-cmpl  MIU returns A1's credit at A1's own completion and
  ///                  again at its A3's (iii): likewise one too many
  ///   fet-merge-word FET model: each uop's highest lane's record is held to
  ///                  the uop's word with a byte flipped, so the host's
  ///                  words-agree assertion refuses it (TI-881 (b))
  ///   xlane-ordered-corrupt FET model: the first cross-lane read a barrier
  ///                  orders after another lane's write expects its value
  ///                  with bit 0 flipped, so the load differs: a failure,
  ///                  never a grouping-dependent stop (FA rev 196)
  ///   fet-group-blind FET model: no result is taken as grouping-dependent,
  ///                  so one that differs fails as a check (TI-881 (d))
  std::string brk = "none";
  /// The run's declared credit exemptions are in force (schema credit_exempt;
  /// AR 436, MA-40, TI-619): an atomic-write is sent credit-free into its
  /// A1's kept queue entry, the stubs keep that entry and the checker bank
  /// owes it no credit. Set by loadOracles from CCV_CREDIT_EXEMPT=1, or from
  /// OOE's own knob, a3_credit_free=1 in CCV_OOE_CONFIG (OI flips it). Off,
  /// an atomic-write spends a credit like any memop, as before.
  bool credit_exempt = false;

  // -- filled in by the stubs ------------------------------------------------
  std::map<uint64_t, uint8_t> mem;                 ///< testbench memory
  std::vector<std::array<uint32_t, kLanes>> gpr;   ///< RCU physical GPRs
  std::vector<uint32_t> pred;                      ///< RCU physical predicates
  /// The RTL's register files, where RCU's RTL runs in the SV top
  /// (CCV_RCU_RTL, RI-44): the end-of-run state is read from them, not from
  /// the shadow model's gpr/pred. Unset, gprAt and predAt read gpr and pred.
  std::function<uint32_t(unsigned, unsigned)> hw_gpr;
  std::function<uint32_t(unsigned)> hw_pred;
  uint32_t gprAt(unsigned row, unsigned l) const { return hw_gpr ? hw_gpr(row, l) : gpr[row][l]; }
  uint32_t predAt(unsigned row) const { return hw_pred ? hw_pred(row) : pred[row]; }
  /// OOE's committed GPR map, by warp, which the final compare reads.
  std::vector<std::vector<unsigned>> rat;
  /// OOE's committed predicate map, by warp, which the final compare reads
  /// through (OI-3). An OOE that renames predicates sets it at retirement,
  /// as it does rat; left empty, the compare reads the fixed physPred
  /// windows, which is right only while predicates are not renamed.
  std::vector<std::vector<unsigned>> prat;
  /// A warp's maps, made at its first use: the zero register for every GPR,
  /// and the zero predicate for every predicate if `preds` (A-64).
  std::vector<unsigned> &ratOf(unsigned w);
  std::vector<unsigned> &pratOf(unsigned w, bool preds);
  uint64_t retired = 0;
  std::vector<uint64_t> retire_order;              ///< seq, as retired
  /// The cycle FET first sent DEC an instruction. The KERNEL line counts the
  /// run from it beside the total (from_fetch, AR-19), so a comparison need
  /// not carry the launch and the cold ITLB and ifill misses before it.
  uint64_t first_fetch = 0;
  bool fetched = false;
  unsigned exits = 0;                              ///< warps whose exit retired
  /// Warps that ended in a fault CRU took (TI-26), by warp: what it reported.
  struct FaultSeen { unsigned cause = 0; uint64_t pc = 0, addr = 0; uint32_t lanes = 0; };
  std::map<unsigned, FaultSeen> faults;
  std::set<unsigned> killed;                       ///< warps RAU's kill ended (V-24)
  /// The machine check (AR 370): DCU raised a core-fatal UE (its injection,
  /// CCV_DCU_UE_INJECT), and CRU took it (latched MACHINE_CHECK, asked RAU
  /// to kill every grid, wrote F-MACHINE into every live record).
  bool mce_raised = false, mce_taken = false;
  bool mce_done = false;                 ///< RAU's machine-check kill has its acks
  /// CRU sent a host kill from CCV_CRU_SCRIPT (WI-32): a warp it took ends
  /// mid-run, held to its retired prefix, its memory to that prefix's stores.
  bool host_kill = false;
  /// Whether warp w ended cut short: killed by the machine check or by a host
  /// kill (no fault record of its own), so it has no final state to compare.
  bool cutShort(unsigned w) const {
    auto f = faults.find(w);
    if (!killed.count(w)) return false;
    if (f != faults.end()) return f->second.cause == 10u;   // F-MACHINE (stub.h kFaultMachine)
    return host_kill;
  }
  std::set<unsigned> ue_withheld;        ///< req_ids DCU withheld for a core-fatal UE
  /// A kill RAU has broadcast and not seen through: the owners whose ack at
  /// its epoch has not come (kFabs kill_ack order), else 0.
  uint32_t kill_unacked = 0;
  /// Lane results still to send, summed over the lanes: coverage only (the
  /// kill_lane bin, RI-57), never read by a block to decide anything.
  /// RI-57 (TI 452), coverage only: the lanes' results still to send, at the
  /// end of each cycle, kept by cycle parity so a reader in cycle t takes
  /// slot (t-1)&1, which every lane finished writing in cycle t-1 whatever the
  /// step order (the C++ block order and the SV top's DPI call order differ).
  size_t lane_inflight_at[2] = {0, 0};
  /// A demoted warp, as the blocks that moved it saw it (TI-24). Observed for
  /// the check at the end, never read by a block: the resume PC RAU got, the
  /// rows RCU read out (each arch register's row name, in the map OOE sent),
  /// and the rows and PC groups PCA holds. With no restore yet (TI-24 (1)), a
  /// parked warp ends its run parked, and its state is checked against
  /// ccv-sim's at the retirement boundary instead of at the end.
  struct Parked {
    uint64_t resume_pc = 0;
    std::map<unsigned, std::array<uint32_t, kLanes>> rows;  ///< PCA's, by mig_row
    std::array<uint64_t, kLanes> lane_pc{};                 ///< PCA's, from FET (IS-17)
    bool rewound = false;                                   ///< FET had OOE's beats
    bool held_wait = false;                                 ///< a beat stepped back over its retired wait (TI-40)
    uint32_t held_lanes = 0;                                ///< lanes OOE's held beats named (rewind_held)
    uint64_t held_pc = 0;                                   ///< the wait those lanes must resume at
    /// Bit r: PCA sent mig_row r of the warp's current restore with a ue.
    /// A testbench record, never read by a block: PCA's model clears it at the
    /// warp's direction-1 command and sets the bit when it sends a ue row
    /// (PI re:RI-87); RCU's restore check skips marked rows.
    uint32_t ue_rows = 0;
    bool done = false;                                      ///< PCA acked it
    bool restored = false;                                  ///< and it came back
  };
  std::map<unsigned, Parked> parked;
  /// Whether RAU restores what it parks (CCV_RAU_RESTORE, on unless 0): if
  /// not, a parked warp ends its run parked and counts as finished.
  bool restores = true;
  bool parkedNow(unsigned w) const {
    auto p = parked.find(w);
    return p != parked.end() && p->second.done && !p->second.restored;
  }
  unsigned parked_done() const {
    unsigned n = 0;
    for (auto &p : parked) n += p.second.done && !p.second.restored;
    return n;
  }
  bool exited() const {
    return exits + killed.size() + (restores ? 0 : parked_done()) >= orcs.size();
  }
  /// A warp's architectural registers and predicates as it exits, read
  /// through its maps before OOE frees them for another warp: the final
  /// compare reads these, since a slot reused after an exit reallocates the
  /// registers (an observation; RAU takes it at the exit's quiesce).
  struct Final { std::array<std::array<uint32_t, kLanes>, kArchGprs> gpr{}; std::array<uint32_t, kArchPreds> pred{}; };
  std::map<unsigned, Final> finals;
  void snapshotFinal(unsigned w);
  /// The check of a warp PCA has just acked: its rows, predicates and PCs
  /// against ccv-sim's state after the instructions it has retired, which
  /// is its boundary, since the demotion squashed the rest (TI-24).
  void checkParked(unsigned w);
  uint64_t failures = 0;                           ///< check failures
  uint64_t class_violations = 0;
  std::vector<uint64_t> rx_per_chan = std::vector<uint64_t>(kNumChans, 0);
  unsigned busy = 0;                               ///< blocks with work left

  /// Coverage bins: what each kernel exists to reach, counted where it
  /// happens, so a stub change that stops reaching a path fails the gate
  /// instead of passing it vacuously (docs/coverage.md). kCoverBins is the
  /// COVER line's order; every bin prints, reached or not.
  static constexpr const char *kCoverBins[] = {
      "redirect", "ckpt_free", "ckpt_full", "ckpt_peak", "merge", "copy",
      "zero_read", "reg_reuse", "line_split", "lines_peak", "partial_line", "full_line", "store_hit", "dcu_evict",
      "dcu_id_wait", "epoch_drop", "l1_hit", "l1_late", "hit_under_miss", "reexec",
      // DCU's uncorrectable errors (AR 370): a clean line's recovered, a
      // core-fatal one, and CRU's machine check.
      "ue_recover", "ue_fatal", "machine_check", "grid_killed_mce",
      // An L1 hit's injected CE answered twice (DI-134; MA revs 441 (2),
      // 443, 445; TI-729): the stub MIU's taken second answer, and a UE on
      // that re-read (the MIU model counts both in its MIUBINS).
      "ce_second_answer", "ue_on_ce_second",
      // MA-4's eligibility and the early no-hit (OA 410; AR 356).
      "l1_inelig", "l1_nohit", "l1_nohit_drop",
      // The MIU model's own paths (MI-5 (2), MI-7, MI-9): its L1 first pass,
      // holds, drain guard and TLB walks, a hint declined on a promised
      // slot, and a hit DCU answered past the contract (taken as a miss).
      "l1_first_pass", "l1_bank_loser", "l1_first_held", "l1_first_late", "l1_held_lost",
      "ld_pass_held", "fence_hold", "drain_guard", "drain_guard_withheld", "st_wide_hold",
      "tlb_miss", "tlb_walk", "itlb_walk", "tlb_two_page", "walk_reads", "tlb_two_page_lost",
      "hint_slot_taken", "l1_dcu_late", "ue_second_answer",
      // A memop held at A1 with every in-flight record taken (MA-34,
      // option B; MI-53).
      "miu_memop_rec_full",
      // Lookups the MIU model launched and then dropped (drop on
      // ccv_miu_dcu_req; MA-27, AR 400; MI-19), all and by cause.
      "dcu_drops", "drop_tlb", "drop_fault", "drop_split", "drop_line", "drop_bank", "drop_dup", "drop_held",
      // A testbench response that passed one asked for before it (DA rev
      // 132, AR 412 (1)): the latency draw's reorder; CCV_TB_JITTER=0 is its
      // control on a kernel clear of the slow regions.
      "tb_overtaken",
      // The DCU model's way mispredicts (MA-26, AR 390; MI-9 (3)).
      "dcu_wp_wrong",
      // A CE on a parked line under merges (DI-164/165, TI-763; MA rev 472):
      // a merged reader re-reads the corrected line, and an unmerged
      // waiter's answer is dropped.
      "dcu_park_ce_merge_reread", "dcu_park_ce_unmerged_drop",
      // DI-98 (MA rev 343): a store hit's merge read takes a UE, core-fatal.
      "dcu_ue_merge_read",
      // A uop DEC held past a demotion's walk (AR 395).
      "dec_hold",
      // A demoted warp's tier-1 slot refilled by a parked warp's restore (the
      // swap class, AR 412 (2)).
      "slot_refill_parked",
      // A demotion RAU declined for want of a PCA place (RA-164).
      "demote_no_place",
      // A demotion into the last free place: at 28 parked, the spare (AR 431).
      "demote_spare",
      // AR 457: a demotion declined at CCV_RAU_MIG_MAX migrations in flight,
      // and two or more migrations in flight at once.
      // A demoted warp's rewind beat stepping back over a held wait (TI-40),
      // the scenario of the held-wait line and its control fet-ignore-held.
      "rewind_held",
      "rau_mig_cap", "rau_mig_overlap",
      // A free slot both a launch and a restore wanted, by CCV_RAU_SLOT_ORDER
      // (WA-3, WA-5 (b)).
      "slot_launch_first", "slot_restore_first", "slot_age_restore",
      // The occmo3 rule (DA rev 139): an MLC trigger demoted by occupancy,
      // by the warp's memops_out count alone, or declined.
      "occmo3_by_occupancy", "occmo3_by_count", "occmo3_declined",
      "lane_byp", "fill_notice", "cmpl_hint", "demote", "parked", "rewound", "restored", "resumed", "slot_reuse",
      "bulk_discard", "replay", "orphan", "ready", "refused", "provisional", "prov_demote", "pc_kept_launch", "pc_kept_restore",
      "split", "reconverge", "groups_peak", "fair_pick", "st_ld_wait", "order_diff", "ro_fault", "fault", "kill", "kill_lane",
      "slot_form", "window_fill", "window_fill_bank_wait", "store_held", "dcu_lookups", "frame_lookups", "local_form",
      "pred_xfer", "pred_merge", "pred_copy", "crack_split",
      // Fences and barriers (IS-11, TI-40).
      "fence", "fence_wait", "bar_wait", "bar_arrive", "bar_complete", "bar_release", "bar_ready",
      "syu_ready", "bar_epoch_counted", "bar_wait_guard_false", "syu_timed_wake", "syu_mon_wake", "rau_twake_restore", "rau_mwake_restore", "rau_wake_resident", "wrong_path_fault_padded", "fet_timed_park", "fet_park_idle", "fet_code_bounds", "addr_fault", "narrow_arith", "chw_converged", "chw_diverged", "ret_pass",
      "fet_pred_partial",
      // FET's model's own groups (TI-881): a uop whose lanes span ccv-sim
      // records (b), and a grouping-dependent result that stopped the run (d).
      "fet_merge", "fet_group_dependent",
      // .shared through SPM (TI's rev 230).
      "spm_pass", "spm_conflict", "spm_passes_peak", "spm_wait", "shared_fault",
      // SPM's read-modify-write passes (AR 371), and the cycles a pass waited
      // for a bank port one held.
      "spm_rmw", "spm_rmw_wait",
      // Lanes at a barrier wait in FET (TI-40).
      "bar_park", "bar_diverged", "bar_unpark", "bar_syu_wait",
      // Decode-queue credits at FET (TI-46 (b)).
      "credit_wait", "credit_borrow", "held_ahead_wait",
      // An instruction of more than one decode slot, its count from ops.json's
      // slots and held to the crack (TI-836).
      "fet_slots_multi",
      // O-83's private run through MIU (option W; DA tab rev 95).
      "priv_form", "priv_fault",
      // O-72's atomics (IS-21; AR-21): the decode pair, the three steps,
      // the passes and the holds between a pass's read and write.
      "atomic_pair", "atomic", "atomic_repass", "atomic_write", "atomic_lane",
      "atomic_acquire", "atomic_hold_wait",
      // A killed warp's load completed by MIU at the kill (OA 436).
      "kill_cmpl",
      // FET's killed warp's checkpoints reset on OOE's epoch notice (OA 436).
      "fet_kill_reset",
      // A kill that names a warp every lane of which has exited: FET does not
      // wait on its notice (WI re:MI-149 (1)); a killed warp's late row, PC
      // group or command PCA dropped while the kill was pending ((2)).
      "fet_kill_exited", "fet_kill_demoted", "pca_kill_drop",
      // CAS (OI-127): its lane op on an active lane, and on a guarded-off one.
      "cas_lane", "cas_lane_off",
      // MIU's memop queue entries held on one slot, at most (MA-5).
      "memop_entries_peak",
      // Misses whose entry and credit freed once every line was sent to DCU,
      // ahead of their completion (DA rev 137, PF-55 option B; MA-50).
      "memop_entry_at_send",
      // Of those, loads holding a return record, freed at their last
      // pass's launch + 2 (MA-54, MI-84).
      "memop_entry_at_record",
      // AR 436 (MA-40, TI-619), under the declared credit exemptions: A3s
      // that arrived credit-free into their A1's kept entry, and A1
      // completions whose entry and credit were kept for their A3.
      "a3_credit_free", "a1_entry_held",
      // A demoted warp's straggler walked on arrival, and one whose lanes
      // no beat had named yet (AR 395).
      "decq_straggler", "decq_straggler_beat",
      // DCU's per-bank credits (MA-25): a request MIU held for one, the same
      // request sent once it came, and DCU's returns of each kind.
      "credit_hold", "credit_hold_then_sent", "dcu_ent_ret", "dcu_std_ret",
      // Cycles FET held a demotion's migration for its credits (OA 463).
      "mig_credit_wait",
      // A lookup MIU held while DCU's slot_guar stood (AR 497, MI-141,
      // TI-718); only CCV_DCU_FORCE_SLOT_GUAR raises it under the stub DCU.
      "slot_guar_held",
      // A killed warp's uop landing after its slot's release (RI-57, OA 462).
      "decq_killed_late",
      // The go's rotation stepped back one where a restore dropped a split
      // that held an allowance (OA 652, OA-653; OI-372).
      "restore_stepback",
      // A bulk discard took the MIU credit an ordinary memop leaves it
      // (OA 752, OI-476, TI-957).
      "discard_reserved",
      // OA 765-766: bulk discards past their wait bound (by kind, 64 with
      // stores at MIU, CCV_P_TIMEOUT_MEMOP without), and the longest a
      // store-less one waited, which check-kernel pins on coremark128.
      "discard_wait_late", "discard_wait_free_max", "admit_keyed", "cru_script_grid", "cru_script_refused",
      "cru_script_launch_off", "cru_script_launch_on",
      // PF-66 (TI-830, AR 527): host_irq high a cycle, under CCV_CRU_IRQ_MASK.
      "host_irq",
      // RAU's own paths, the RAU model's (WI-19, RAU spec rev 122; WA rev 62
      // (f)): declared, never required, as the MIU model's are. The model
      // hits them by name; the stub reaches few of them. Which a kernel must
      // reach, and which only a CCV_BREAK does, is WA's (WI-15 N4).
      "admit_wait_ctx", "admit_wait_cta", "admit_wait_spm", "admit_wait_bar", "admit_wait_dirty",
      "launch_error_T", "launch_error_spm", "launch_error_bar", "launch_error_tag", "launch_error_asid",
      "grid_zero_cta", "grid_done", "drain_wait", "zero_queued_2", "syu_alloc_delayed",
      "decline_occmo3", "decline_P", "decline_cmd_credit", "decline_kill", "trigger_stale",
      "barrier_exempt_P", "barrier_trigger", "fallback_fire", "fallback_waiter_slot", "fet_mig_wait_64",
      "ready_dropped", "ready_stale", "ready_on_parking",
      // A ready landing in a kill, owed or not, and after its ack (WI-122).
      "ready_in_kill", "ready_in_kill_owed", "ready_after_kill_ack",
      "kill_host_partial", "kill_host_stale", "cru_script_kill", "cru_cfg_write", "cru_cfg_readback", "kill_mid_migration", "kill_machine_check",
      "kill_watchdog", "kill_stale_ack", "kill_pca_ue", "mc_skips_drain", "mc_after_drain",
      "cta_wider_than_tier1",
      // The wrong path (FI-7 (1), TI-860): FET's fetches past a mispredict,
      // DEC's decodes of them from the encoding, the words no row claims
      // (F-ILLEGAL), and the correct-path decodes held to their records.
      "wrong_path_fetched", "wrong_path_decoded", "wrong_path_illegal", "wrong_path_unclaimed", "wrong_path_refused",
      "wrong_path_stop",
      "wrong_path_decode_checked"};
  std::map<std::string, uint64_t> cover;
  /// DCU's dirty lines (DCU spec rev 8: write-back), by line address: what
  /// memory holds that the testbench does not yet. For the final memory
  /// compare only, never for a decision.
  std::map<uint64_t, std::vector<uint8_t>> dcu_dirty;
  /// Each warp's CTA slot, as RAU gave it (TI-34): for the checks on the
  /// cta_slot OOE stamps on memops and faults, never for a decision.
  std::map<unsigned, unsigned> cta_slot_of;
  /// Each warp's CTA, by the order ccv-sim's runs name ctaids: the warps of
  /// one -cta run share one (CP-30), each CTAS run has its own. RAU gives a
  /// CTA one slot, and MIU checks a slot names one CTA (oracle, for checks).
  std::vector<unsigned> cta_of;
  unsigned ctas = 0;
  /// barriers_end (CP-108/109; SA's SYU batch, TI-862): ccv-sim's final
  /// epoch of each CTA's barrier, by (ctaid, id), gen-oracle's file beside
  /// the records; and the completions SYU counted, by the same key, through
  /// barCompleted(). A finished kernel's two must agree (checkBarEnd), a
  /// check on SYU's count rule, never a decision.
  ///   syu-bar-uncounted  SYU's completions go uncounted, so a kernel with
  ///                      a barrier fails barriers_end
  std::map<std::pair<uint32_t, unsigned>, uint64_t> bar_end, bar_done;
  bool have_bar_end = false;
  void barCompleted(unsigned hw, unsigned id);
  void checkBarEnd();
  /// The kernel's .shared bytes a CTA, rounded to 128 (a release kernel's
  /// launch.txt `shared`, CP-86; gen-oracle writes it beside the records):
  /// the host's launch description, which CRU's grid descriptor carries.
  /// 0 where the kernel has no launch.txt (ccv-sim's .shared unbounded).
  uint64_t shared_bytes = 0;
  unsigned barriers = 16;   ///< the launch's barrier_count (gen-oracle's barriers file)
  void hit(const char *bin, uint64_t n = 1) { cover[bin] += n; }
  void peak(const char *bin, uint64_t v) { cover[bin] = std::max(cover[bin], v); }

  void fail(const char *fmt, ...);
  /// A check on the VALUES an execution read, held rather than failed. OOE
  /// may issue an op on an L1 hit it speculated, cancel it when the hit does
  /// not come, and replay it under the same id (A-46): the cancelled
  /// execution read stale operands by design. A held failure is dropped if
  /// the same instruction executes again at the same place (`executing`),
  /// and fails at the end of the run if it never does (flushHeld, before the
  /// final compare). The lane returns ccv-sim's result whatever its
  /// operands, so a dropped execution cannot hide a wrong architectural
  /// value; the final compare would still see one.
  void failHeld(const std::string &where, uint64_t tid, const char *fmt, ...);
  void executing(const std::string &where, uint64_t tid);
  void flushHeld();
  /// The run stopped at its cycle cap, not at KernelEnd's finish: a check
  /// held for an instruction its warp had not yet retired may still have
  /// been made moot by its replay, so flushHeld drops it. The run fails on
  /// finished=0 regardless (colwalk-p1k at CCV_TB_LATENCY 600, 11-27).
  bool cut_short = false;
  std::map<std::pair<std::string, uint64_t>, std::vector<std::string>> held;
  /// Each (where, tid) that executed, so a second execution is a replay:
  /// `where` interned to a small index, the pair hashed (TI-1024: a
  /// std::set of string pairs was most of a long run's growth, about 150 B
  /// an execution).
  struct ExecKey {
    uint32_t where;
    uint64_t tid;
    bool operator==(const ExecKey &o) const { return where == o.where && tid == o.tid; }
  };
  struct ExecHash {
    size_t operator()(const ExecKey &k) const noexcept {
      return std::hash<uint64_t>()(k.tid * 0x9e3779b97f4a7c15ull ^ k.where);
    }
  };
  std::unordered_map<std::string, uint32_t> exec_where;
  std::unordered_set<ExecKey, ExecHash> executed;
  std::set<uint64_t> reexecuted;                   ///< tids that ran twice
};

std::unique_ptr<Block> makeKernelBlock(int inst, Kernel &k);

/// Physical predicate of arch P<idx> for a warp. OOE owns the RATs and RAU
/// allocates nothing (A-30). GPRs are renamed (Kernel::rat holds each warp's
/// map at the end); predicates are not, so each warp keeps a fixed window.
inline unsigned physPred(unsigned warp, unsigned idx) { return warp * 4 + idx; }

struct KernelReport {
  unsigned gpr_mismatch = 0, pred_mismatch = 0, mem_mismatch = 0;
  bool order_ok = false;
  unsigned channels_used = 0;
  std::string unused;   ///< channels that carried nothing, space separated
};
/// Compare the machine's final architectural state with ccv-sim's.
KernelReport compareFinal(Kernel &k);

/// The kernel's name: the directory its oracle record sits in.
std::string kernelName(const std::string &oracle_path);

/// When a kernel run is over, by ONE rule for both hosts -- the C++ loop in
/// main.cpp and the SV-hosted testbench (dpi_host.cpp): the exit has retired,
/// no block has work left, nothing is in flight on any slot, and that has held
/// for a short tail, so a late message would still be seen by the bank.
/// Call once per cycle, after every block has run it; it clears k.busy.
struct KernelEnd {
  static constexpr uint64_t kReset = 2, kTail = 8;
  /// The first cycle a block runs: rst_n lets go at kReset, and every
  /// block's flops, as every repeater's, leave reset CCV_RST_LAT cycles on
  /// (AR 598 (a), AR 600). Both hosts hold their C++ blocks to it, so a C++
  /// block and an RTL one beside it start the same cycle. The reset tree's
  /// stages (block z) are none until it exists.
  static constexpr uint64_t kRelease = kReset + ccv::kRstLat;
  uint64_t quiet = 0, finish = 0;
  bool finished = false;
  /// Per slot, the cycles its sender saw a stall on a no_stall channel
  /// (schema no_stall; WA-40): every one fails the run, and the control
  /// --break nostall-stall must count exactly one on each such slot.
  std::vector<uint64_t> nostall;
  /// True once the tail has run out.
  bool after(uint64_t c, Kernel &k, Machine &m);
};

/// The KERNEL and UNUSED lines, the same from either host, so
/// tools/check-sv-hosted.sh can compare them as text.
void printKernelReport(Kernel &k, Machine &m, const KernelEnd &e,
                       int violations);

} // namespace skel
} // namespace ccv
#endif // CCV_SKEL_KERNEL_H
