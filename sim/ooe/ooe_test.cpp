//===-- ooe_test.cpp - unit tests of ooe::Core ---------------------------===//
//
// The paths no S1 kernel reaches yet (docs/coverage.md, "What is not
// reached"): wrong-path squash, deferred free, bulk discard, speculative L1
// wake and transitive cancel, bypass, predicate renaming, several warps,
// demotion, kill, restore, faults and barriers -- plus exact wake timings.
//
// Env stands in for FET, DEC, RCU and MIU at the core's decoded interface,
// honouring every contract (fixed latency, L1 hit at exactly CCV_LAT_L1_CMPL,
// one completion per memop), and checks three things on every run:
//   - dataflow: no source is read before its producer's value is readable
//     under the contract (a speculative read is allowed only if that issue is
//     later cancelled and the uop reissues; a memop never reads one);
//   - no late write: an op's result never lands in a register a younger
//     producer has since been issued to write (deferred free, V-22);
//   - retirement: exactly the correct path, in program order per warp.
// The core's own invariants (V-01 ...) run every cycle; any error fails.
//
// Usage: ooe-test [--seeds N]. Exit status 0 iff every test passes.
//===----------------------------------------------------------------------===//
#include "ooe_core.h"
#include "ccv_interfaces.h"
#include "ccv_event_ids.h"

#include <algorithm>
#include <functional>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <random>
#include <set>
#include <string>
#include <vector>

using namespace ccv::ooe;


namespace {

int g_fail = 0;
bool g_quiet = false;     ///< a negative control's expected failures
int g_mcred_depth = int(ccv::prov::kMemopCredits);   ///< MA-5: every Env's MIU credits a slot (-1 none)
bool g_row_no_hold = false;   ///< testRowHold: select issues past 3 dones in flight
unsigned g_row_over = 0;      ///< testRowHold: OI-90's check fired
/// Called after every core cycle of every Env: an RTL testbench compiled
/// with OOE_TEST_AS_LIBRARY uses it to check RTL against the live core.
void (*g_cycle_hook)(const Core &) = nullptr;
void (*g_config_hook)(Config &) = nullptr;   // an RTL bench's settings, over every test's
/// An RTL bench's settings over each random test's own (randomConfig's last
/// step): what the bench's build is for, whatever the seed and mode chose.
void (*g_random_config_hook)(Config &) = nullptr;
/// The random programs predict every branch FET's way (an RTL bench whose
/// block has no squash yet, test/ooe/rob_tb.cpp): the draws are the same,
/// only the prediction is the outcome.
bool g_random_predict_all = false;
unsigned g_random_ret_every = 0;   // every n-th random branch a ret (an RTL bench's ret_hold run)
/// Called just before every core cycle, after that cycle's inputs: the
/// whole interval between two FreeVec::clock() calls is then visible.
void (*g_pre_cycle_hook)(const Core &) = nullptr;
/// DEC delivers up to g_dec_width uops on one cycle in g_dec_every: a
/// scenario's traffic (ooeTestScenario; docs/rtl-coding-style.md, the
/// clock-gating scenarios).
unsigned g_dec_every = 1, g_dec_width = 6;
std::string g_test;
std::string g_random_only;   // testRandom runs only this test when set (testCogrant)
#define EXPECT(c, ...)                                                      \
  do {                                                                      \
    if (!(c)) {                                                             \
      ++g_fail;                                                             \
      if (!g_quiet) {                                                       \
        std::fflush(stdout); /* keep a control's line whole in a 2>&1 log */ \
        std::fprintf(stderr, "FAIL %s:%d [%s] %s: ", __FILE__, __LINE__,    \
                     g_test.c_str(), #c);                                   \
        std::fprintf(stderr, __VA_ARGS__);                                  \
        std::fputc('\n', stderr);                                           \
      }                                                                     \
    }                                                                       \
  } while (0)

uint32_t attr(bool miu, bool rcu, bool cross, bool wg, bool wp, unsigned memk, bool br,
              unsigned ser, unsigned lat) {
  return uint32_t(miu) << 13 | uint32_t(rcu) << 12 | uint32_t(cross) << 11 | uint32_t(wg) << 10 |
         uint32_t(wp) << 9 | memk << 7 | uint32_t(br) << 6 | (ser & 7u) << 3 | (ser >> 3) << 21 | lat;
}

enum Kind { kLane, kRcuOp, kSetp, kPlogic, kLoad, kStore, kBranch, kExit, kBarrier, kChw, kSfu, kFp, kAtomic, kColl, kReconv,
            kWait, kBarInitOp, kMonitorOp };

/// A kind's unit (its lat_class) and its consumer group (Config::byp).
unsigned unitOf(Kind k) { return k == kLane || k == kSetp || k == kFp || k == kAtomic ? 1 : k == kSfu ? 4 : k == kColl ? 5 : 0; }
/// Its bypass group as a producer (sched_attr's bypass_group).
unsigned pgroupOf(Kind k) {
  return k == kSfu ? Config::kGrpSfu : k == kFp ? Config::kGrpFp : k == kPlogic ? Config::kGrpPred
       : k == kColl ? Config::kGrpColl : Config::kGrpInt;
}
/// Its group as a consumer: a memop consumes as address calculation, and
/// an op RCU executes takes no bypass (V-48).
int groupOf(Kind k) {
  if (k == kLoad || k == kStore || k == kAtomic) return int(Config::kGrpAddr);
  if (k == kRcuOp || k == kPlogic || k == kBranch || k == kColl) return -1;
  return int(pgroupOf(k));
}

/// One instruction of a synthetic trace.
struct Op {
  Kind k = kLane;
  unsigned dst = 0, src[3] = {}, nsrc = 0, pdst = 0, pguard = 0, pq[2] = {};
  bool guard = false, cross = false, taken = false, pred_taken = false;
  /// kColl: vote (a predicate destination, pdst) or ballot (a GPR), each
  /// reading pq[0] as its predicate source, qualifiers in imm as pand's
  /// (RA-29 (e)); neither, a shfl.
  bool vote = false, ballot = false;
  uint32_t mask = kFullMask;
  uint32_t tmask = kFullMask;    ///< kBranch: the lanes that take it, when taken
  unsigned w = 0;                ///< sectioned: the destination's width code
  bool backward = false;         ///< a backward branch (OA-14's rotation)
  unsigned cause = 0;            ///< a fault DEC found (1 F-FETCH, 2 F-ILLEGAL)
  /// OA 690's control (cause-stray): a cause uop carrying one stray field,
  /// 1 sched_attr, 2 src_valid, 3 pred_we, 4 mem_op (0: DEC's zeros).
  unsigned stray = 0;
  unsigned pc_hi = 0;            ///< pc[47:32] (a warp's code window, CCV_W_PC_WINDOW)
  unsigned chw = 2;              ///< kChw: the width code it sets on dst
  unsigned fmt_rsv = 0, fmt_opnd = 0;   ///< F-FORMAT's decoded inputs
  // kAtomic (AR-21; O-72, TI-39): src[0] rbase, src[1] rindex (A1's
  // base+index address), src[2] rs (an RMW's operand), dst rd (atom)
  // unless red; MIU runs it in `passes` passes, or faults its first read.
  // cas: a CAS, two decode slots, the second with rs_cmp and rs_swap
  // (csrc, ncsrc of them read) and the destination; late2, the second
  // reaches DEC a cycle after the first.
  unsigned passes = 1;
  bool red = false, afault = false;
  bool cas = false, late2 = false;
  bool cas_pd = false;           ///< a CAS writes pd (pdst) from its second slot (OI-127)
  unsigned csrc[2] = {}, ncsrc = 0;
  /// kExit (TI-27): last, its fetch clears the warp's last live lanes, so
  /// FET fetches no further; final, the mark FET sends (the last exit's, or
  /// under the control the exit before it).
  bool last = false, final = false;
  /// OA 585 (16): another uop of this instruction follows (TI-36's cracked
  /// instructions): the next op's tid shares this one's seq (uidSeq).
  bool more = false;
  int srd = -1;                  ///< kLane: an srd identity OOE substitutes (A-25, O-64)
  bool pred_only = false;        ///< kLoad: ld.pred, its only destination predicate pdst (TI-36)
  bool local = false;            ///< a memop: an interleaved local form, no base (IS-19, O-69)
  bool pred_data = false;        ///< kStore: st.pred (TI-36), its predicate pguard read as data, src[0] the base
  /// A load that misses to DRAM (TI-21's stall_hole): its fill this many
  /// cycles after its issue, or 0 for the environment's DRAM draw.
  bool dram = false;
  unsigned fill = 0;
  /// kBarrier (TI-40, TI-41): arrive, bar.arrive (serial 4) rather than a
  /// wait; phase, wait.phase, its expected phases a predicate data source;
  /// aw, FET's all_waiting mark (a converged wait, held at rename). lanes:
  /// a guarded one's guard lanes, or wait.phase's phases, on its done. An
  /// unguarded arrive or wait completes without issue.
  /// mark: all_waiting on any other kind (the barrier timer's start).
  bool arrive = false, phase = false, aw = true, mark = false;
  /// kWait (TI-802, OI-386): nanowait (serial 6) or, with mwait, mwait
  /// (serial 7), reading src[0]; lanes is its operand on its done's aux.
  bool mwait = false;
  uint32_t wguard = 0;   ///< kWait, guarded: its guard lanes on its done's branch_mask (OI-387)
  /// kChw: a chwidth.multi sibling (AR-24 (c)): serial 0 and commit_width.
  bool sibling = false;
  bool chw_writes = false;   ///< kChw: writes its register (DEC's gdst), so it renames a destination
  bool diverged = false;     ///< kChw: FET's converged mark clear (O-81), so it faults
  unsigned xfer = 0;         ///< a memop's sized transfer (O-80): 0 rdata's width, 1 a byte, 2 a halfword
  /// kBranch: a ret (AR-24 (b)), its target offset in the code window on
  /// its done's aux.
  bool ret = false;
  uint32_t ret_to = 0;
  bool call = false;   ///< kBranch: a call, its link in imm (RA-18, imm_kind 6)
  unsigned ilen = 1;   ///< the instruction length code
  uint32_t lanes = 0;
};

Uop makeUop(const Op &o, unsigned warp, uint64_t tid, unsigned epoch, unsigned ckpt) {
  Uop u;
  u.tid = tid;
  u.warp = warp;
  u.pc = (uint64_t(o.pc_hi) << 32) | (0x1000 + 4 * (tid & 0xffff));
  u.group_mask = o.mask;
  u.fetch_epoch = epoch;
  u.ilen = o.ilen;
  for (unsigned i = 0; i != 3; ++i) u.src[i] = o.src[i];
  u.dst = o.dst;
  u.w = o.w;
  u.backward = o.backward;
  u.cause = o.cause;
  u.shape.srd = o.srd;
  u.shape.call_link = o.call;
  u.fmt_rsv = o.fmt_rsv;
  u.fmt_opnd = o.fmt_opnd;
  for (unsigned i = 0; i != o.nsrc; ++i) u.shape.gpr_reads |= uint8_t(1u << i);
  u.shape.guard = o.guard;
  u.pred_guard = o.pguard;
  u.local_form = o.local ? 1u : 0u;
  if (o.pred_data) u.shape.pdata = true;
  switch (o.k) {
  case kLane: u.attr_raw = attr(0, 0, o.cross, 1, 0, 0, 0, 0, 1); break;
  case kFp: u.attr_raw = attr(0, 0, 0, 1, 0, 0, 0, 0, 1); break;     // a lane FP op
  case kSfu: u.attr_raw = attr(0, 0, 0, 1, 0, 0, 0, 0, 4); break;   // a spare lane unit
  case kRcuOp: u.attr_raw = attr(0, 1, 0, 1, 0, 0, 0, 0, 0); break;
  case kColl:                                                // a warp-collective: R, lat_class 5
    u.attr_raw = attr(0, 0, 0, !o.vote, o.vote, 0, 0, 0, 5);
    if (o.vote || o.ballot) {
      u.shape.pred_logic = true;
      u.imm = o.pq[0] | o.pq[1] << 3;
    }
    if (o.vote) {
      u.pred_we = true;
      u.pred_dst = o.pdst;
    }
    break;
  case kSetp:
    u.attr_raw = attr(0, 0, 0, 0, 1, 0, 0, 0, 1);
    u.pred_we = true;
    u.pred_dst = o.pdst;
    break;
  case kPlogic:
    u.attr_raw = attr(0, 1, 0, 0, 1, 0, 0, 0, 0);
    u.pred_we = true;
    u.pred_dst = o.pdst;
    u.shape.pred_logic = true;
    u.imm = o.pq[0] | o.pq[1] << 3;
    break;
  case kLoad:
    if (o.pred_only) {          // ld.pred (TI-36): a predicate destination only
      u.attr_raw = attr(1, 0, 0, 0, 1, 0, 0, 0, 2);
      u.pred_we = true;
      u.pred_dst = o.pdst;
    } else {
      u.attr_raw = attr(1, 0, 0, 1, 0, 0, 0, 0, 2);
    }
    break;
  case kStore: u.attr_raw = attr(1, 0, 0, 0, 0, 1, 0, 0, 3); break;
  case kAtomic:
    // mem_kind atomic: OOE splits it; the opcode is A2's, unexamined. An
    // atomic is two decode slots (OI-80 (d), DA tab rev 94): the first
    // carries rbase and rindex and names no destination; the second an
    // RMW's rs, or a CAS's rs_cmp and rs_swap, and the destination
    // (atomSecond).
    u.attr_raw = attr(1, 0, 0, 0, 0, 2, 0, 0, 3) | 1u << 17;
    u.opcode = o.cas ? 0x2B : 0x2A;
    u.src[2] = 0;
    u.shape.gpr_reads &= 3u;
    break;
  case kBranch:
    u.attr_raw = attr(0, 1, 0, 0, 0, 0, 1, 0, 0);
    u.shape.guard = true;      // the condition is the guard (BRA_PRED)
    u.ckpt = ckpt;
    u.pred_taken = o.pred_taken;
    u.imm = 8;
    if (o.ret) u.attr_raw |= 1u << 19;
    break;
  case kExit:
    u.attr_raw = attr(0, 1, 0, 0, 0, 0, 0, 0, 0);
    u.shape.exit = true;
    u.shape.final_exit = o.final;
    break;
  case kBarrier:
    u.attr_raw = attr(0, 1, 0, 0, 0, 0, 0, o.arrive ? kSerArrive : kSerBarrier, 0);
    u.imm = 3;
    u.shape.pdata = o.phase;
    u.shape.final_exit = o.final;   // with aw: parked idle (FA-30)
    break;
  case kChw:
    u.attr_raw = attr(0, 1, 0, o.chw_writes, 0, 0, 0, o.sibling ? 0 : 1, 0) | (o.sibling ? 1u << 20 : 0u);
    u.imm = o.chw;
    break;
  case kWait:     // nanowait / mwait (OI-386): RCU reads rs, no destination
    u.attr_raw = attr(0, 1, 0, 0, 0, 0, 0, o.mwait ? kSerMWait : kSerTWait, 0);
    u.shape.final_exit = o.final;   // with mark: parked idle (FA-30)
    break;
  case kBarInitOp:   // bar.init #id, n (OI-424): serial 9, control class; id imm[5:0], n imm[15:6]
    u.attr_raw = attr(0, 1, 0, 0, 0, 0, 0, kSerBarInit, 0);
    u.imm = o.chw;     // the encoded operand bits
    break;
  case kMonitorOp:   // monitor (OI-425, OA 704): serial 8, control class; reported as kind 6
    u.attr_raw = attr(0, 1, 0, 0, 0, 0, 0, kSerMonitor, 0);
    break;
  case kReconv:   // C_RECONV: serial 5, every other attribute bit 0 (OA rev 393)
    u.attr_raw = attr(0, 0, 0, 0, 0, 0, 0, kSerNop, 0);
    u.imm = 0xA5;   // its payload, ignored
    break;
  }
  // A chwidth carries FET's converged mark (O-81) unless the test diverges it.
  u.all_waiting = o.k == kBarrier ? o.aw && !o.arrive : o.k == kChw ? !o.diverged : o.mark;
  u.xfer_size = o.xfer;
  u.attr_raw |= pgroupOf(o.k) << 14;
  if (o.k == kLoad || o.k == kStore || o.k == kAtomic) u.attr_raw = (u.attr_raw & ~(7u << 14)) | Config::kGrpAddr << 14;
  // OA 690: DEC zeroes every field of a fault uop but its identity.
  if (o.cause) {
    u.attr_raw = 0;
    u.shape.gpr_reads = 0;
    u.pred_we = false;
    u.mem_op = 0;
    if (o.stray == 1) u.attr_raw = 1u << 10;            // writes_gpr: a destination
    if (o.stray == 2) u.shape.gpr_reads = 1;
    if (o.stray == 3) u.pred_we = true;
    if (o.stray == 4) u.mem_op = 1;
  }
  u.attr = SchedAttr::decode(u.attr_raw);
  return u;
}

/// An atomic's second decode slot (TI-39, AR's rev 156; OI-80 (d)): a
/// CAS's rs_cmp and rs_swap, or an RMW's rs, in src0 and src1; the
/// destination unless a reduction; the first slot's instruction, marked
/// second.
Uop atomSecond(const Op &o, const Uop &first) {
  Uop u = first;
  if (o.cas) {
    u.src[0] = o.csrc[0];
    u.src[1] = o.csrc[1];
    u.shape.gpr_reads = uint8_t((1u << o.ncsrc) - 1u);
  } else {
    u.src[0] = o.src[2];
    u.src[1] = 0;
    u.shape.gpr_reads = uint8_t(o.nsrc > 2 ? 1u : 0u);
  }
  u.src[2] = 0;
  u.dst = o.dst;
  // A CAS's pd beside rd (OI-127; TI rev 366).
  u.pred_we = o.cas && o.cas_pd;
  u.pred_dst = u.pred_we ? o.pdst : 0;
  u.attr_raw = (first.attr_raw & ~(1u << 17)) | 1u << 18 | (o.red ? 0u : 1u << 10);   // writes_gpr: rd
  u.attr = SchedAttr::decode(u.attr_raw);
  return u;
}

// ---- the environment: FET, DEC, RCU and MIU at the core's interface ----------------

struct Env {
  Config cfg;
  Core core;
  /// A GPR destination: none is the zero register's name (TI-37), not 0,
  /// which is a real row.
  bool gpr(unsigned p) const { return !core.isZeroName(p); }
  uint64_t t = 0;
  std::mt19937 rng;
  std::vector<std::string> errors;

  // contract knobs
  unsigned fetch_delay = 3;          ///< FET to OOE, so stale uops are in flight
  unsigned miss_pct = 0;             ///< loads that miss L1
  bool hold_fault = false;           ///< OA 520: CRU's end gives no credit, so the first-fault register stays full
  bool nohit = false;                ///< OA 410: MIU sends a no-hit hint for each L1 miss
  /// Issue to the no-hit's payload landing (CCV_LAT_L1_NOHIT; AR 353).
  unsigned nohit_lat = ccv::prov::kLatL1Nohit;
  bool nohit_safe = false;            ///< OI-311: each no-hit is the safe beat, {no_hit 1, safe 1}
  std::multimap<uint64_t, unsigned> nohits;  ///< no-hit hints due, by cycle: rob tag
  unsigned miss_extra = 25;          ///< past-L1 latency beyond CCV_LAT_L1_CMPL
  unsigned miss_add = 0;             ///< a fixed latency added to every miss
  /// Without l1_spec: latency added to a load by its architectural
  /// destination (N-b's tests).
  std::array<unsigned, 16> load_add{};
  /// A directed wrong path: when set, FET fetches these after a mispredict
  /// instead of random junk (so a wrong path can hold a branch).
  std::vector<Op> junk_prog;
  bool rcu_fast = false;             ///< dones earlier than the bound
  /// Load data past L1 becomes readable this many cycles after the
  /// completion lands (a longer ccv_miu_rcu_data link, in issue-time terms).
  unsigned data_after_cmpl = 0;
  /// MA-5: MIU's credits per memop slot (CCV_MEMOP_CREDITS), each back
  /// mcred_ret cycles after its memop leaves, about when an L1 hit's entry
  /// frees (-1: the core is told none, as before MA-5).
  int mcred_depth = g_mcred_depth;
  unsigned mcred_ret = ccv::prov::kLatL1Cmpl + 2;
  std::array<unsigned, 4> mcred{};
  std::multimap<uint64_t, unsigned> mcred_back;
  /// A bulk discard's credit: MIU takes a discard into no entry and returns
  /// its credit as it takes it (the stub's and the MIU model's "a discard
  /// holds no entry"), so no hold (st_hold, lock_spin) keeps it back.
  std::multimap<uint64_t, unsigned> mcred_back_disc;
  bool mcred_init = false;
  unsigned mcred_over = 0;              ///< memops sent on a slot with no credit
  std::array<unsigned, 4> mcred_sent{}; ///< memops per slot
  /// MA-40: spinners on the held lock line. While any atomic pass holds its
  /// lines, MIU frees no other memop's entry (their credits come back once
  /// the hold ends), so only A1's kept entry can take A3.
  bool lock_spin = false;
  /// OA 752: MIU keeps its memops in order behind a store it holds
  /// uncommitted (st_ld_wait), so while any store sent is neither committed
  /// nor discarded, no credit comes back (st_hold).
  bool st_hold = false;
  /// OA 765 (3)'s control: this many ordinary memops sent on pipe 0 never
  /// return their credit (a leaked P0 credit).
  unsigned leak_p0 = 0;
  /// The same on every pipe (ordinary memops; the trio's leak-p0 run
  /// leaks all of P1-P3's, so P0's last credit is the only one).
  std::array<unsigned, 4> leak_port{};
  std::set<std::pair<unsigned, unsigned>> st_open;   ///< (warp, rob_tag) of stores at MIU, open
  unsigned a3_free_sent = 0;            ///< A3s MIU took into A1's kept entry

  struct Warp {
    unsigned id = 0, slot = 0, epoch = 0;
    std::vector<Op> prog;
    size_t next = 0;                 ///< next correct-path op
    bool launched = false, exited = false;
    // FET's checkpoints, in the order taken
    std::vector<unsigned> taken_order;
    unsigned live = 0;
    bool wrong = false;              ///< fetching a wrong path
    uint64_t wrong_branch_tid = 0;
    unsigned junk = 0;
    std::vector<uint64_t> retired;
    bool crack_open = false;         ///< the last op fetched had more: the next shares its seq
    uint32_t crack_seq = 0;
    uint16_t crack_sub = 0;
    std::map<uint64_t, unsigned> ckpt_of;   ///< branch tid -> checkpoint
    // TI-21's swap: parked (not in a slot), ready from ready_at, restored at
    // least once (P applies), and the fill its demoting miss waits for.
    bool parked = false, restored = false, restoring = false;
    bool demoting = false;                  ///< demoted; FET resets it at the epoch notice
    bool killed = false;                    ///< killed (Env::kill); FET frees its checkpoints at the notice
    uint64_t ready_at = 0, fill_at = 0;
    uint64_t abandon_at = 0;                ///< PF-23: its last abandoned load's own answer
    /// AR's rev 115: restored before its ready report (provisional); its P
    /// count starts at that report, from the retirements it had then.
    bool provisional = false, prov_based = false;
    uint64_t parked_at = 0;                 ///< when it last parked (FET's epoch notice), for RAU's age order
    size_t prov_base = 0;
    uint64_t rewind_pc = 0;                 ///< the oldest unretired uop's PC at its demote, or 0
    bool rewind_seen = false;
    uint64_t exit_at = 0;                   ///< its exit's retirement
    unsigned cta_slot = 0;                  ///< its CTA slot at RAU (TI-34), on its allocs
  };
  /// RAU's CTA slot for a warp (TI-34): any value the field holds, here
  /// from its warp_id so that a wrong slot's is caught.
  static unsigned ctaSlotOf(unsigned warp) { return warp % 7 + 1; }   // never 0, the control's
  std::vector<Warp> w;
  std::map<uint64_t, Op> op_of;                  ///< tid -> op
  uint64_t last_sfu = 0;                         ///< RA-239: the last SFU issue's cycle
  bool sfu_seen = false;
  uint64_t lane_ops = 0, lane_ops_one_section = 0;   ///< sectioned stats
  std::map<uint64_t, bool> correct;              ///< tid -> correct path
  std::map<uint64_t, size_t> idx_of;             ///< tid -> program index
  std::multimap<uint64_t, Uop> fetched;          ///< arrival cycle -> uop
  std::multimap<uint64_t, Done> dones;
  std::multimap<uint64_t, Cmpl> cmpls;
  /// PF-23: each load outstanding at MIU, by rob tag, so a demotion's
  /// discard can abandon it: its completion, its data beat and its done.
  struct Pend { uint64_t tid = 0; unsigned warp = 0; uint64_t when = 0, rd = 0; unsigned pdst = 0; uint64_t sent = 0; bool safe = false, dropped = false; };
  /// OA 533: MIU holds a load sent safe this long after it takes it (its
  /// A3; MA rev 265) and says so through Core::safe(). 0: no events (the
  /// old lra_accept_lag runs). safe_then_replay is MIU's own control: a
  /// discard takes a sent-safe load anyway.
  unsigned safe_lag = 3;
  bool safe_then_replay = false;
  /// By rob tag and RS index: under load_retire_at_accept (OA 527) a
  /// retired load's tag is reused while it is still out at MIU.
  std::map<uint64_t, Pend> pend;
  static uint64_t pkey(unsigned tag, unsigned rs) { return uint64_t(rs) << 32 | tag; }
  bool pendTag(unsigned tag) const {
    for (const auto &x : pend) if (unsigned(x.first) == tag) return true;
    return false;
  }
  uint64_t abandoned = 0, abandon_started = 0, spare_discards = 0;
  unsigned replay_spread = 0;   ///< PF-23: MIU's replays come up to this many cycles after the discard
  std::multimap<uint64_t, Redirect> redirects;   ///< at FET
  std::multimap<uint64_t, uint64_t> frees;       ///< at FET
  uint64_t next_tid = 1;

  // dataflow model: when each physical register's value is readable
  /// When a register's value is readable: `late` for every reader; a timed
  /// producer's bypass readers from issue + the table's offset for the pair.
  struct Ready {
    uint64_t issue = 0, late = 0, tid = 0;
    unsigned unit = 0, pgroup = 0;
    bool timed = false, cross = false;
  };
  uint64_t readableFor(const Ready &r, int group) const {
    if (!r.timed || r.cross || group < 0 || !cfg.bypass) return r.late;
    const unsigned b = cfg.bypWake(r.unit, r.pgroup, unsigned(group));
    return b ? r.issue + b : r.late;
  }
  std::map<unsigned, Ready> gready, pready;
  struct Viol { uint64_t at; std::string what; };
  std::map<uint64_t, std::vector<Viol>> viol;    ///< tid -> violations
  std::map<uint64_t, uint64_t> last_issue;       ///< tid -> cycle
  std::map<uint64_t, std::string> issues_of;     ///< tid -> "c@port,..."
  std::map<unsigned, std::pair<uint64_t, uint64_t>> gwriter;  ///< preg -> (tid, issue cycle)
  std::multimap<uint64_t, std::pair<unsigned, uint64_t>> landings;   ///< cycle -> (preg, tid)
  std::map<uint64_t, bool> hit_of;               ///< load tid -> L1 hit
  /// MIU's side of an atomic (AR-21, V-72): its passes left, whether a pass
  /// holds its lines (from its read to its write), and when the pass's old
  /// values are readable for A2.
  struct Atom {
    unsigned left = 0, passes = 0;
    bool started = false, hold = false, faulted = false, final = false;
    uint64_t t_ready = 0;
    unsigned T = 0;
    unsigned P = 0;              ///< a CAS's pd, as A2 names it (OI-127)
    bool has_p = false;          ///< P is named (pp0 is a register when pred_zero is not 0)
    int cred_port = -1;          ///< MA-40: the slot whose credit A1's kept entry holds
  };
  std::map<uint64_t, Atom> atom;
  unsigned atom_mlc_pct = 0;                     ///< atomic reads that report an MLC miss
  std::vector<Outputs> log;
  bool keep_log = false;

  // ---- TI-21: RAU, PCA and FET's side of a warp swap -----------------------------
  // AR's rev 86 as OA adopted it (revs 132-133): a crossing is CCV_LAT_HOP
  // and RAU decides in a cycle, so a demote reaches OOE 2 hops + 1 after
  // OOE's trigger and a pick a hop + 1 after both its conditions hold. A
  // demote: drained to RAU, migrate to RCU, 17 rows to PCA (the first a hop
  // on), done to RAU; the slot is then free. A restore: restore-allocate,
  // with PCA's command beside it, 17 rows to RCU, done to RAU, activate. One
  // demote and one restore in flight, across different slots; a slot's
  // restore waits for its own demote.
  struct Swap {
    bool rau = false;                 ///< the environment's RAU acts: frees, demotes and restores
    /// kNever, kSwap (demote only with a ready parked warp) or kEvict
    /// (always): evict is the policy (DA, OA's rev 64), swap a knob.
    unsigned mode = kEvict;
    unsigned P = 8;                   ///< retirements before a restored warp may demote again
    unsigned dram_pm = 0;             ///< loads that miss to DRAM, per mille
    unsigned dram_lo = 700, dram_hi = 1300;
    bool charge_ports = true;         ///< a demote's reads hold a PRF read port (OA's rev 132)
    /// AR's rev 115: a free slot with no ready parked warp takes the oldest
    /// parked warp that is not ready, provisionally.
    bool provisional = false;
    /// PF-41 (AR's revs 116-117): with provisional, a provisional warp is
    /// demoted the moment a ready parked warp appears, no threshold wait.
    bool preempt = false;
    /// RA-17 (AR's answers to RA-6 and RA-8): a migration's rows go
    /// through R's PRF ports, one in each cycle R holds no op, not a
    /// read or write port of their own. Off: 17 rows in 17 cycles, as
    /// TI-21 has them, on the ports charge_ports names.
    bool r_ports = false;
  } swap;
  enum : unsigned { kNever = 0, kSwap = 1, kEvict = 2 };
  unsigned hop = ccv::kLatHop;
  std::multimap<uint64_t, std::function<void()>> acts;   ///< RAU, PCA and FET's actions, by cycle
  bool demote_busy = false, restore_busy = false;
  std::set<unsigned> free_slots;                         ///< slots RAU holds free
  std::map<std::pair<unsigned, size_t>, uint64_t> served;   ///< (warp, index) -> when its DRAM fill lands
  std::vector<std::pair<uint64_t, uint64_t>> read_busy, write_busy;   ///< migration port intervals
  uint64_t write_conflicts = 0;          ///< cycles a restore's write port would have been short
  /// RA-17: a migration's rows under r_ports, each moved in a cycle R held
  /// no op; done(last) runs at the cycle its last row moved.
  struct Xfer { uint64_t from = 0; unsigned left = ccv::kMigrationCycles; std::function<void(uint64_t)> done; };
  std::vector<Xfer> xfers;
  uint64_t xfer_rows = 0, xfer_waits = 0;   ///< rows moved, and cycles a row waited on a busy R
  uint64_t xfer_max = 0;                    ///< the longest migration, first row's cycle to last
  /// A migration of 17 rows from cycle first: under r_ports, as R allows;
  /// else in 17 cycles. done(last) at the cycle of its last row.
  void migrate(uint64_t first, std::function<void(uint64_t)> done) {
    if (!swap.r_ports) { done(first + ccv::kMigrationCycles - 1); return; }
    Xfer x;
    x.from = first;
    x.done = std::move(done);
    xfers.push_back(std::move(x));
  }
  std::map<std::pair<unsigned, size_t>, uint64_t> tid_at;   ///< (warp, index) -> its latest correct-path tid
  std::map<unsigned, unsigned> slot_owner;                  ///< slot -> its latest occupant (launch, activate)
  // Measures: swaps, each demoted slot's empty time (from the miss at the
  // head to the restored warp's first rename) with its drain D and refetch R.
  struct Gap { unsigned warp = 0, slot = 0; uint64_t head = 0, demote = 0, drained = 0, activate = 0, rename = 0; };
  std::vector<Gap> gaps;
  unsigned swaps = 0, declined = 0, refused = 0, provisional = 0, merged_fills = 0, preempted = 0;
  std::string swap_errors_note;

  void park(unsigned warp, std::vector<Op> prog, uint64_t ready_at = 0) {
    swap.rau = true;
    Warp x;
    x.id = warp;
    x.prog = std::move(prog);
    markExits(x.prog);
    x.parked = true;
    x.launched = true;
    x.ready_at = ready_at;
    x.cta_slot = ctaSlotOf(warp);
    w.push_back(x);
  }

  /// The oldest ready parked warp (RAU's pick), or null.
  Warp *readyParked() {
    Warp *best = nullptr;
    for (Warp &x : w)
      if (x.parked && !x.exited && x.ready_at <= t && (!best || x.ready_at < best->ready_at)) best = &x;
    return best;
  }

  /// RAU: restore into a free slot when a parked warp is ready.
  /// decide: RAU's decision cycle (the cycle after both conditions hold, or
  /// the decision that freed the slot).
  void rauRestore(uint64_t decide) {
    if (restore_busy || free_slots.empty()) return;
    Warp *x = readyParked();
    bool prov = false;
    if (!x && swap.provisional) {
      // AR's rev 115 (a): no ready warp and no launch pending (the
      // environment launches nothing later), the oldest parked warp (the
      // longest parked) whose drain is done but whose fill is not.
      for (Warp &y : w)
        if (y.parked && !y.exited && y.ready_at != ~uint64_t(0) && y.ready_at > t &&
            (!x || y.parked_at < x->parked_at))
          x = &y;
      prov = x != nullptr;
    }
    if (!x) return;
    x->provisional = prov;
    x->prov_based = false;
    provisional += prov;
    const unsigned slot = *free_slots.begin();
    free_slots.erase(free_slots.begin());
    restore_busy = true;
    x->parked = false;               // reserved for the slot
    x->restoring = true;
    x->slot = slot;
    const unsigned id = x->id;
    const uint64_t a = decide;
    acts.insert({a + hop, [this, id, slot] {
      Alloc ra;
      ra.warp = id;
      ra.slot = slot;
      ra.op = kAllocRestoreAlloc;
      ra.cta_slot = ctaSlotOf(id);
      ra.ctaid = 7;
      ra.barrier_count = 16;
      core.alloc(ra);
    }});
    // PCA's command beside it: the first row a hop on, 16 more, done to RAU,
    // RAU's decision, activate.
    const uint64_t first = a + 2 * hop;
    if (!swap.r_ports) write_busy.push_back({first, first + ccv::kMigrationCycles});
    migrate(first, [this, id, slot](uint64_t last) {
    acts.insert({last + hop + 1 + hop, [this, id, slot] {
      Alloc ac;
      ac.warp = id;
      ac.slot = slot;
      ac.op = kAllocRestoreActivate;
      core.alloc(ac);
      Warp *y = warpOf(id);
      y->slot = slot;
      y->restored = true;
      y->restoring = false;
      slot_owner[slot] = id;
      y->next = y->retired.size();
      for (Gap &g : gaps)
        if (g.slot == slot && !g.activate) g.activate = t;
      restore_busy = false;
      ++swaps;
    }});
    });
  }

  /// RAU on OOE's report: a stalled head with an outstanding load.
  void rauStatus(const Status &st) {
    Warp *x = warpOf(st.warp);
    if (!x || x->parked) return;
    if (st.exited) {
      // RAU frees the slot (alloc_op 0), and at the same decision may pick a
      // parked warp for it: the free lands first.
      const unsigned slot = x->slot;
      const uint64_t decide = t + hop + 1;
      acts.insert({decide, [this, slot, id = x->id, decide] {
        acts.insert({decide + hop, [this, slot, id] {
          Alloc f;
          f.warp = id;
          f.slot = slot;
          f.op = kAllocFree;
          core.alloc(f);
        }});
        free_slots.insert(slot);
        rauRestore(decide);
      }});
      return;
    }
    if (!st.stalled || !st.mlc_miss_seen || swap.mode == kNever) return;
    // RAU decides a hop after OOE's trigger.
    acts.insert({t + hop, [this, st] {
      Warp *y = warpOf(st.warp);
      if (!y || y->parked || y->exited || demote_busy) { ++declined; return; }
      // P (AR's rev 115 (b)): a provisional warp's count starts at its
      // ready report, and before it the warp may demote on the trigger.
      if (y->restored && y->provisional) {
        if (t >= y->ready_at && y->retired.size() - y->prov_base < swap.P) { ++declined; return; }
      } else if (y->restored && st.retired_since_restore < swap.P) {
        ++declined;
        return;
      }
      if (swap.mode == kSwap && !readyParked()) { ++declined; return; }
      rauDemote(y, t - hop - (cfg.demote_mlc_miss + 1));
    }});
  }

  /// RAU demotes y, deciding this cycle (the demote reaches OOE a hop and a
  /// cycle on); head: the cycle the slot's gap counts from.
  void rauDemote(Warp *y, uint64_t head) {
    {
      demote_busy = true;
      Gap g;
      g.warp = y->id;
      g.slot = y->slot;
      g.head = head;
      gaps.push_back(g);
      acts.insert({t + 1 + hop, [this, id = y->id] {
        core.demote(id);
        for (Gap &q : gaps)
          if (q.warp == id && !q.demote) q.demote = t;
        Warp *z = warpOf(id);
        const auto ta = tid_at.find({id, z->retired.size()});
        z->rewind_pc = ta != tid_at.end() ? 0x1000 + 4 * (ta->second & 0xffff) : 0;
        z->rewind_seen = false;
        z->demoting = true;
      }});
    }
  }

  /// PF-41: a ready parked warp and no free slot pre-empt a provisional
  /// warp still waiting for its own fill.
  void rauPreempt() {
    if (!swap.preempt || demote_busy || !free_slots.empty() || !readyParked()) return;
    for (Warp &y : w)
      if (y.provisional && !y.prov_based && !y.parked && !y.restoring && !y.exited && !y.demoting &&
          t < y.ready_at) {
        ++preempted;
        rauDemote(&y, t);
        return;
      }
  }

  /// OOE's drained: migrate out; the slot is free when PCA's done reaches RAU.
  void rauDrained(const Drained &d) {
    Warp *x = warpOf(d.warp);
    if (d.refused) {
      // TI-25: RAU cancels the demotion; exited frees the slot.
      ++refused;
      demote_busy = false;
      x->demoting = false;
      for (auto it = gaps.begin(); it != gaps.end(); ++it)
        if (it->warp == d.warp && !it->drained) { gaps.erase(it); break; }
      return;
    }
    for (Gap &g : gaps)
      if (g.warp == d.warp && !g.drained) g.drained = t;
    // The knob's own bench (OA's rev 131): the squash freed exactly the
    // warp's RS entries, and it holds exactly its committed registers.
    {
      const unsigned slot = x->slot;
      if (core.rsHeldIn(slot, false) || core.rsHeldIn(slot, true))
        errors.push_back("TI-21: warp " + std::to_string(d.warp) + " drained holding RS entries");
      std::set<unsigned> names;
      for (unsigned p : core.committedGprs(slot)) if (!core.isZeroName(p)) names.insert(cfg.sectioned ? p / 4 : p);
      if (!cfg.sectioned && names.size() != core.heldGprs(slot))
        errors.push_back("TI-21: warp " + std::to_string(d.warp) + " drained holding " +
                         std::to_string(core.heldGprs(slot)) + " registers, its map " + std::to_string(names.size()));
      // A pc_kept drain's PC is RAU's own (AR 408); the field is not read,
      // and the core's OA 470 check holds it where it is set.
      if (x->rewind_seen && !d.pc_kept && d.resume_pc != x->rewind_pc)
        errors.push_back("TI-24: drained's resume PC is not the oldest beat's");
    }
    const uint64_t migrate = t + hop + 1;            // drained to RAU, its decision
    const uint64_t first = migrate + 2 * hop;        // migrate to RCU, the first row to PCA
    if (swap.charge_ports && !swap.r_ports) read_busy.push_back({migrate + hop, migrate + hop + ccv::kMigrationCycles});
    const unsigned slot = x->slot, id = x->id;
    this->migrate(first, [this, slot, id](uint64_t last) {
    const uint64_t decide = last + hop + 1;           // done to RAU, its decision
    acts.insert({decide, [this, slot, id, decide] {
      // Free the slot (alloc_op 0) and, at the same decision, pick a parked
      // warp for it; the warp is parked, ready when its fill has landed.
      acts.insert({decide + hop, [this, slot, id] {
        Alloc f;
        f.warp = id;
        f.slot = slot;
        f.op = kAllocFree;
        core.alloc(f);
      }});
      Warp *y = warpOf(id);
      // Ready when its fill has landed: under PF-23, when its last
      // abandoned load has been answered (ccv_miu_rau_ready, AR's rev 107).
      y->ready_at = std::max({t, y->fill_at, y->abandon_at});
      free_slots.insert(slot);
      demote_busy = false;
      rauRestore(decide);
    }});
    });
  }

  explicit Env(const Config &c, unsigned seed = 1) : cfg(c), core(c), rng(seed) {
    core.on_error = [this](const std::string &m) {
      if (m.rfind("OI-90", 0) == 0) ++g_row_over;
      errors.push_back(m);
    };
    const char *d = std::getenv("OOE_TEST_TRACE");
    core.on_event = [this, d](const char *n, unsigned w, uint64_t a, uint64_t b, uint64_t tid) {
      // TI-21: a restored warp's first rename ends its slot's gap.
      if (!gaps.empty() && n[0] == 'd' && std::string(n) == "dispatch")
        for (Gap &g : gaps)
          if (g.activate && !g.rename && warpOf(w) && warpOf(w)->slot == g.slot) g.rename = t;
      if (d && (std::to_string(tid) == d || std::string(d) == "all"))
        std::fprintf(stderr, "  t=%llu %s w%u a=%llu b=%llu tid=%llu\n", (unsigned long long)t, n, w,
                     (unsigned long long)a, (unsigned long long)b, (unsigned long long)tid);
    };
  }

  unsigned rnd(unsigned n) { return n ? unsigned(rng() % n) : 0; }

  void launch(unsigned warp, unsigned slot, std::vector<Op> prog, unsigned barriers = 16) {
    Warp x;
    x.id = warp;
    x.slot = slot;
    x.prog = std::move(prog);
    markExits(x.prog);
    x.cta_slot = ctaSlotOf(warp);
    w.push_back(x);
    slot_owner[slot] = warp;
    Alloc a;
    a.warp = warp;
    a.slot = slot;
    a.op = kAllocLaunch;
    a.cta_slot = ctaSlotOf(warp);
    a.ctaid = 7;
    a.barrier_count = barriers;
    core.alloc(a);
    // A test's narrow registers (Op::w) are its warp's committed widths
    // (OA's rev 166: rename takes the table's), as though their chwidths
    // had retired before the program; set once the launch has landed.
    if (cfg.sectioned) {
      std::array<uint8_t, 16> cw{};
      std::array<bool, 16> seen{};
      bool any = false;
      for (const Op &o : w.back().prog)
        if ((o.k == kLane || o.k == kRcuOp || o.k == kLoad || o.k == kSfu || o.k == kFp) && !seen[o.dst & 15]) {
          seen[o.dst & 15] = true;
          cw[o.dst & 15] = uint8_t(o.w);
          any = any || o.w;
        }
      if (any) preset_cw[slot] = cw;
    }
  }
  std::map<unsigned, std::array<uint8_t, 16>> preset_cw;   ///< slot -> widths, applied after its launch lands

  Op junkOp() {
    Op o;
    const unsigned r = rnd(4);
    o.k = r == 0 ? kLoad : r == 1 ? kStore : kLane;
    o.dst = rnd(16);
    o.src[0] = rnd(16);
    o.src[1] = rnd(16);
    o.nsrc = o.k == kLoad ? 1 : 2;
    return o;
  }

  /// FET: up to two uops per warp per cycle into the DEC path.
  void fetch() {
    for (Warp &x : w) {
      if (!x.launched || x.exited || x.parked || x.restoring) continue;
      for (unsigned n = 0; n != 2; ++n) {
        Op o;
        bool corr = true;
        if (x.wrong) {
          if (x.junk >= (junk_prog.empty() ? 12u : unsigned(junk_prog.size()))) break;
          o = junk_prog.empty() ? junkOp() : junk_prog[x.junk];
          corr = false;
          ++x.junk;
        } else {
          if (x.next == x.prog.size()) break;
          o = x.prog[x.next];
        }
        unsigned ck = 0;
        if (o.k == kBranch) {
          while (ck != cfg.ckpts && (x.live >> ck & 1)) ++ck;
          if (ck == cfg.ckpts) break;            // every checkpoint live: stall
          x.live |= 1u << ck;
          x.taken_order.push_back(ck);
        }
        uint64_t tid;
        if (x.crack_open) tid = uint64_t(++x.crack_sub) << ccv::kUidSubLsb | x.crack_seq;
        else { tid = next_tid++; x.crack_sub = 0; x.crack_seq = uint32_t(tid); }
        x.crack_open = o.more;
        op_of[tid] = o;
        correct[tid] = corr;
        Uop u = makeUop(o, x.id, tid, x.epoch, ck);
        fetched.insert({t + fetch_delay, u});
        // An atomic is two slots of one instruction; nothing of the warp is
        // fetched between them (a late second ends the cycle's fetch).
        if (o.k == kAtomic) fetched.insert({t + fetch_delay + (o.late2 ? 1 : 0), atomSecond(o, u)});
        if (o.k == kBranch) x.ckpt_of[tid] = ck;
        if (corr) {
          tid_at[{x.id, x.next}] = tid;
          idx_of[tid] = x.next++;
          if (o.k == kBranch && (o.taken != o.pred_taken || (o.pred_taken && o.taken && o.tmask != kFullMask))) {
            x.wrong = true;                      // fetch the wrong path until redirected
            x.wrong_branch_tid = tid;
            x.junk = 0;
            break;
          }
          if (o.k == kExit && o.last) break;
        }
        if (o.k == kAtomic) break;
      }
    }
  }

  /// FET's final-exit mark (TI-27, OA's rev 170): the exit whose fetch
  /// clears the last live lanes, in program order (the correct path's).
  void markExits(std::vector<Op> &p) const {
    uint32_t lanes = kFullMask;
    int prev = -1;
    for (size_t i = 0; i != p.size(); ++i) {
      if (p[i].k != kExit) continue;
      lanes &= ~p[i].mask;
      if (lanes == 0) {
        p[i].last = true;
        if (cfg.inject_final_exit_early && prev >= 0) p[size_t(prev)].final = true;
        else p[i].final = true;
        break;
      }
      prev = int(i);
    }
  }

  Warp *warpOf(unsigned id) {
    for (Warp &x : w) if (x.id == id) return &x;
    return nullptr;
  }
  /// A uop FET fetches later: appended to the warp's program (TI-802's
  /// wait test, a uop that reaches OOE after the wait retired).
  void append(unsigned warp, const Op &o) { if (Warp *x = warpOf(warp)) x->prog.push_back(o); }

  /// A kill as FET and the test see it: OOE is told, and FET stops the
  /// killed warps' streams and frees their checkpoints at the notice.
  void kill(uint32_t mask, unsigned epoch) {
    core.kill(mask, epoch);
    for (Warp &x : w)
      if (mask >> (x.id % 32) & 1u) { x.killed = true; x.exited = true; }
    for (auto it = fetched.begin(); it != fetched.end();)
      it = mask >> (it->second.warp % 32) & 1u ? fetched.erase(it) : std::next(it);
  }

  void fetApply() {
    for (auto it = redirects.begin(); it != redirects.end() && it->first <= t;) {
      const Redirect &r = it->second;
      Warp *x = warpOf(r.warp);
      if (r.epoch_only) {
        x->epoch = r.epoch;
        if (x->killed && !r.rewind) {
          // FET at a kill's epoch notice frees the warp's checkpoints itself
          // (TI-485, OA 436): a free that lands after it is a dead one (V-46).
          x->live = 0;
          x->taken_order.clear();
        }
        if (x->demoting && !r.rewind) {
          // FET at a demotion's epoch notice: the warp stops fetching, resets
          // its checkpoints, and resumes at its oldest unretired instruction
          // (the rewind); what is in flight carries the old epoch.
          x->demoting = false;
          x->parked = true;
          x->parked_at = t;
          x->ready_at = ~uint64_t(0);
          x->wrong = false;
          x->junk = 0;
          x->live = 0;
          x->taken_order.clear();
          for (auto it = fetched.begin(); it != fetched.end();)
            it = it->second.warp == x->id ? fetched.erase(it) : std::next(it);
        }
        // TI-24 (3): the first beat is the oldest unretired uop's PC.
        if (r.rewind && !x->rewind_seen) {
          x->rewind_seen = true;
          if (x->rewind_pc && r.target_pc != x->rewind_pc)
            errors.push_back("TI-24: warp " + std::to_string(r.warp) + "'s first rewind beat is not its oldest unretired uop");
        }
      } else {
        if (!x->wrong || r.tid != x->wrong_branch_tid)
          errors.push_back("redirect for a branch FET did not mispredict");
        if (x->ckpt_of[r.tid] != r.ckpt) errors.push_back("redirect names the wrong checkpoint");
        // Restoring frees the checkpoint and every younger one (A-56).
        for (size_t i = 0; i != x->taken_order.size(); ++i)
          if (x->taken_order[i] == r.ckpt) {
            for (size_t j = i; j != x->taken_order.size(); ++j) x->live &= ~(1u << x->taken_order[j]);
            x->taken_order.resize(i);
            break;
          }
        x->wrong = false;
        x->epoch = r.epoch;
      }
      it = redirects.erase(it);
    }
    for (auto it = frees.begin(); it != frees.end() && it->first <= t;) {
      for (unsigned b = 0; b != 64; ++b) {
        if (!(it->second >> b & 1)) continue;
        Warp *x = nullptr;
        const auto own = slot_owner.find(b / cfg.ckpts);
        if (own != slot_owner.end()) x = warpOf(own->second);
        const unsigned ck = b % cfg.ckpts;
        if (!x || !(x->live >> ck & 1)) { errors.push_back("V-46: a free for a dead checkpoint"); continue; }
        x->live &= ~(1u << ck);
        for (size_t i = 0; i != x->taken_order.size(); ++i)
          if (x->taken_order[i] == ck) { x->taken_order.erase(x->taken_order.begin() + long(i)); break; }
      }
      it = frees.erase(it);
    }
  }

  std::string what_extra;
  void violation(uint64_t tid, const std::string &what) { viol[tid].push_back({t, what}); }

  /// When a source written by `p` is readable for this consumer.
  void checkRead(uint64_t tid, unsigned preg, bool pred, int group) {
    if (pred ? preg == cfg.pred_zero : core.isZeroName(preg)) return;
    auto &m = pred ? pready : gready;
    auto it = m.find(preg);
    if (it == m.end()) return;    // never written: architectural state
    const uint64_t at = readableFor(it->second, pred ? -1 : group);
    if (t < at && op_of[it->second.tid].k == kAtomic && op_of[tid].k != kAtomic) {
      // An atomic's consumers wake once, on its last write (V-71): an
      // earlier read is never a speculation a replay may clean up.
      errors.push_back("V-71: tid " + std::to_string(tid) + " reads atomic tid " + std::to_string(it->second.tid) +
                       "'s result at " + std::to_string(t) + ", before its last pass (" + (pred ? "pp" : "p") +
                       std::to_string(preg) + ", readable at " + std::to_string(at) + "; writer issues " +
                       issues_of[it->second.tid] + "; reader issues " + issues_of[tid] + ")");
      return;
    }
    if (t < at) {
      char b[160];
      std::snprintf(b, sizeof b, "(kind %d) reads %s%u at %llu, readable at %llu, written by tid %llu (kind %d)",
                    int(op_of[tid].k), pred ? "pp" : "p", preg, (unsigned long long)t,
                    (unsigned long long)at, (unsigned long long)it->second.tid,
                    int(op_of[it->second.tid].k));
      what_extra = " prod issues: " + issues_of[it->second.tid] + " my issues: " + issues_of[tid];
      violation(tid, std::string(b) + what_extra);
    }
  }

  /// TI-37 (OA's rev 182): an op that writes no GPR names the zero register
  /// as its destination, and one that writes a GPR never does.
  void noneName(uint64_t tid, const Op &o, unsigned pdst, const char *what) {
    const bool wg = makeUop(o, 0, tid, 0, 0).attr.writes_gpr;
    if (wg == core.isZeroName(pdst))
      errors.push_back(std::string("TI-37: tid ") + std::to_string(tid) + "'s " + what + " names p" +
                       std::to_string(pdst) + (wg ? ", the zero register, for its GPR" : " for no GPR destination"));
  }

  void onIssue(const Issue &is) {
    const Op &o = op_of[is.tid];
    if (o.k != kAtomic) noneName(is.tid, o, is.pdst, is.copy ? "copy" : "issue");
    if (is.copy) {
      checkRead(is.tid, is.pold, false, int(Config::kGrpInt));
      return;
    }
    if (o.k == kAtomic) { atomIssue(is, o); return; }
    last_issue[is.tid] = t;
    issues_of[is.tid] += std::to_string(t) + "@" + std::to_string(is.port) + "/tag" + std::to_string(is.rob_tag) + " ";
    const int group = groupOf(o.k);
    for (unsigned i = 0; i != o.nsrc; ++i) checkRead(is.tid, is.psrc[i], false, group);
    if (is.merge && gpr(is.pdst) && o.k != kLoad) checkRead(is.tid, is.pold, false, group);
    if (o.guard || o.k == kBranch) checkRead(is.tid, is.ppguard, true, -1);
    if (o.k == kPlogic || (o.k == kColl && (o.vote || o.ballot))) {
      // The qualifier sources, renamed into imm (TI-1; vote's and ballot's
      // too, RA-29 (e)): each physical predicate, its negate above it, must
      // be readable as the op issues.
      constexpr unsigned w = ccv::prov::kWPhysPred;
      if (!is.send_imm) violation(is.tid, "predicate sources without imm");
      checkRead(is.tid, is.imm & ((1u << w) - 1), true, -1);
      checkRead(is.tid, (is.imm >> (w + 1)) & ((1u << w) - 1), true, -1);
    }
    if (is.pred_we && is.merge) checkRead(is.tid, is.ppold, true, -1);
    // Results: when they are readable, and when they land.
    const unsigned unit = unitOf(o.k);
    const unsigned lat = cfg.unitLat(unit);
    if (gpr(is.pdst) && o.k != kLoad) {
      gready[is.pdst] = {t, t + lat, is.tid, unit, pgroupOf(o.k), true, o.cross};
      gwriter[is.pdst] = {is.tid, t};
      landings.insert({t + lat, {is.pdst, is.tid}});
    }
    if (is.pred_we) pready[is.ppdst] = {t, t + lat, is.tid, unit, pgroupOf(o.k), true, false};
    // RCU's done: within the bound (V-35), at a fixed latency per issue.
    if (o.k != kLoad && o.k != kStore) {
      const unsigned bound = cfg.issue_link + lat - 1 + cfg.done_link;
      Done d;
      d.rob_tag = is.rob_tag;
      d.row = is.row;   // RCU echoes the issue's row (OI-85)
      if (o.k == kBranch) {
        d.branch_taken = correct[is.tid] ? o.taken : rnd(2);
        d.branch_mask = d.branch_taken ? (correct[is.tid] ? o.tmask : kFullMask) : 0;
        if (o.ret) d.aux = o.ret_to;
      }
      // A guarded barrier's guard lanes on branch_mask, wait.phase's
      // phases on aux (TI-40, OA's rev 226).
      if (o.k == kBarrier && o.guard) d.branch_mask = o.lanes;
      if (o.k == kBarrier && o.phase) d.aux = o.lanes;
      if (o.k == kWait) d.aux = o.lanes;   // the lowest executing lane's rs (OI-386)
      if (o.k == kWait && o.guard) d.branch_mask = o.wguard;   // issue mask AND guard (OI-387)
      dones.insert({doneRoom(t + (rcu_fast ? 2 : bound)), d});
    }
  }

  /// An atomic's issue to RCU: A1's address, A3's data (each a memop's
  /// operand read, never speculative), or A2, the lane op.
  void atomIssue(const Issue &is, const Op &o) {
    issues_of[is.tid] += std::to_string(t) + "@" + std::to_string(is.port) + "/a" + std::to_string(is.res) + " ";
    Atom &a = atom[is.tid];
    if (is.res == Issue::kMemop) {
      const size_t before = viol[is.tid].size();
      if (gpr(is.pdst)) {
        // A1: the address is rbase and rindex, as many as the op reads
        // (O-72's base+index; TI-39).
        const unsigned want = (1u << std::min(o.nsrc, 2u)) - 1u;
        if ((is.gpr_reads & 3u) != want)
          errors.push_back("TI-39: tid " + std::to_string(is.tid) + "'s A1 reads address sources " +
                           std::to_string(is.gpr_reads & 3u) + ", want " + std::to_string(want));
        for (unsigned i = 0; i != 2; ++i)
          if ((is.gpr_reads >> i) & 1u) checkRead(is.tid, is.psrc[i], false, int(Config::kGrpAddr));
      } else {
        checkRead(is.tid, is.psrc[0], false, int(Config::kGrpAddr));
      }
      if (o.guard) checkRead(is.tid, is.ppguard, true, -1);
      // A memop's read is never speculative (V-17).
      for (size_t i = before; i != viol[is.tid].size(); ++i)
        errors.push_back("atomic memop step: " + viol[is.tid][i].what);
      viol[is.tid].resize(before);
      return;
    }
    last_issue[is.tid] = t;
    // A2: inside a pass, after the pass's read data lands.
    if (!a.hold) errors.push_back("AR-21: tid " + std::to_string(is.tid) + "'s lane op issues outside a pass");
    else if (t < a.t_ready)
      violation(is.tid, "A2 reads T at " + std::to_string(t) + ", readable at " + std::to_string(a.t_ready));
    // A2's operands after T: an RMW's rs, a CAS's rs_cmp and rs_swap.
    const unsigned want = o.cas ? (1u << o.ncsrc) - 1u : o.nsrc >= 3 ? 1u : 0u;
    if (((is.gpr_reads >> 1) & 3u) != want || !(is.gpr_reads & 1u))
      errors.push_back("TI-39: tid " + std::to_string(is.tid) + "'s A2 reads " + std::to_string(is.gpr_reads) +
                       ", want T and operands " + std::to_string(want));
    for (unsigned i = 1; i != 3; ++i)
      if ((is.gpr_reads >> i) & 1u) checkRead(is.tid, is.psrc[i], false, int(Config::kGrpInt));
    if (o.guard) checkRead(is.tid, is.ppguard, true, -1);
    // A CAS's pd: A2 writes it on every pass, merged from the old one
    // (OI-127, OA rev 380); its consumers read it after the last (V-71).
    const bool want_pd = o.cas && o.cas_pd;
    if (is.pred_we != want_pd || (want_pd && is.ppdst == cfg.pred_zero))
      errors.push_back("OI-127: tid " + std::to_string(is.tid) + "'s A2 pred_we " + std::to_string(is.pred_we) +
                       " ppdst " + std::to_string(is.ppdst) + ", want " + (want_pd ? "its pd" : "none"));
    if (is.pred_we) {
      if (is.merge) checkRead(is.tid, is.ppold, true, -1);
      if (a.has_p && a.P != is.ppdst) errors.push_back("OI-127: tid " + std::to_string(is.tid) + "'s A2 renames pd between passes");
      a.P = is.ppdst;
      a.has_p = true;
      pready[is.ppdst] = {t, ~uint64_t(0) >> 1, is.tid, 1, 0, false, false};
    }
    const unsigned lat = cfg.unitLat(1);
    gready[is.pdst] = {t, t + lat, is.tid, 1, Config::kGrpInt, true, false};
    gwriter[is.pdst] = {is.tid, t};
    landings.insert({t + lat, {is.pdst, is.tid}});
    Done d;
    d.rob_tag = is.rob_tag;
    d.row = is.row;
    dones.insert({doneRoom(t + (rcu_fast ? 2 : cfg.issue_link + lat - 1 + cfg.done_link)), d});
  }

  /// MIU's half of an atomic: a read holds its pass's lines, the write
  /// releases them and says whether lanes remain (more).
  void atomMemop(const Memop &m, const Op &o) {
    Atom &a = atom[m.tid];
    Cmpl c;
    c.rob_tag = m.rob_tag;
    c.row = m.row;   // MIU echoes the memop's row (OI-85)
    c.rs_idx = m.rs_idx;
    const uint64_t when = cmplRoom(t + 4 + miss_add + rnd(miss_extra));
    const std::string who = "tid " + std::to_string(m.tid);
    if (m.mem_op == kMemOpAtomicRead) {
      if (a.hold) errors.push_back("V-69: " + who + " reads again before its pass's write");
      if (a.final) errors.push_back("AR-21: " + who + " reads after its last pass");
      const bool first = !a.started;
      // V-69: the read issues only once every older instruction of the warp
      // has retired.
      const Warp *x = warpOf(m.warp);
      if (x && idx_of.count(m.tid) && x->retired.size() != idx_of[m.tid])
        errors.push_back("V-69: " + who + "'s read issues with " +
                         std::to_string(idx_of[m.tid] - x->retired.size()) + " older instructions unretired");
      if (first) {
        a.started = true;
        a.left = o.passes;
        a.T = m.pdst;
      }
      if (first && o.afault) {
        // Every lane checked before any hold: the fault comes with none.
        c.status = kCmplFault;
        c.cause = 6;                     // F-ADDR
        c.lane_mask = 1;
        c.address = 0xA70;
        a.faulted = a.final = true;
        cmpls.insert({when, c});
        return;
      }
      a.hold = true;
      a.t_ready = when + data_after_cmpl;
      c.mlc_miss = rnd(100) < atom_mlc_pct;
      // T's consumers read it only after the last pass (V-71).
      gready[m.pdst] = {t, ~uint64_t(0) >> 1, m.tid, 2, Config::kGrpAddr, false, false};
      gwriter[m.pdst] = {m.tid, t};
      landings.insert({a.t_ready, {m.pdst, m.tid}});
    } else {
      if (!a.hold) errors.push_back("V-69: " + who + " writes with no read in its pass");
      if (a.faulted) errors.push_back("V-72: " + who + " writes after its read faulted");
      a.hold = false;
      ++a.passes;
      if (a.left) --a.left;
      c.more = a.left > 0;
      if (!c.more) {
        a.final = true;
        if (gready.count(a.T)) gready[a.T].late = when + data_after_cmpl;
        if (a.has_p && pready.count(a.P) && pready[a.P].tid == m.tid) pready[a.P].late = when + data_after_cmpl;
      }
    }
    cmpls.insert({when, c});
    if (cfg.memop_rcu_done) {
      Done d;
      d.rob_tag = m.rob_tag;
      dones.insert({when + 1, d});
    }
  }

  /// The latest cycle at or before `when`, and after the issue at t, with a
  /// lane free on ccv_rcu_ooe_done: RCU may be early, never late (V-35), and
  /// never sends more than the channel's rate.
  uint64_t doneRoom(uint64_t when) const {
    while (when > t + 1 && dones.count(when) >= ccv::channelInfo(ccv::CH_RCU_OOE_DONE).rate) --when;
    return when;
  }

  /// The first cycle from `when` with a lane free on ccv_miu_ooe_cmpl (its
  /// hint channel's rate is the same): MIU never sends more than its rate.
  uint64_t cmplRoom(uint64_t when) const {
    while (cmpls.count(when) >= ccv::channelInfo(ccv::CH_MIU_OOE_CMPL).rate) ++when;
    return when;
  }

  /// PF-23 (OA's rev 160, AR's rev 106): a bulk discard abandons the
  /// warp's outstanding loads in its range (every discard takes them,
  /// TI-21). Each is answered at once with replay; its data is never
  /// written and its own response is dropped, so nothing lands in a
  /// register freed to the slot's next occupant. A load whose
  /// beat or completion is already under way finishes as it is (exactly
  /// one completion, A-41). The line still fills: served stands.
  void abandonLoads(const Memop &d) {
    // The circular range (branch, tail]; branch == tail is the whole ROB
    // (a demotion's, full or empty).
    const unsigned D = cfg.rob_depth, mask = (1u << ccv::prov::kWRobIdx) - 1;
    const unsigned branch = d.rob_tag & mask, tail = d.disp & mask;
    if (d.spare) ++spare_discards;   // OA 610
    auto covered = [&](unsigned tag) {
      const unsigned i = tag & mask;
      return branch == tail || (i + D - branch - 1) % D < (tail + D - branch) % D;
    };
    for (auto &pe : pend) {
      Pend &q = pe.second;
      if (q.warp != d.warp || !covered(unsigned(pe.first))) continue;
      // OA 527/528: MIU spares a load it holds sent safe (it may have
      // retired, and its tag gone to a younger uop); it completes as sent.
      // OA 610: only on a discard that asks (spare), else it orphans all.
      if (cfg.load_retire_at_accept && !safe_then_replay && d.spare &&
          (safe_lag ? q.safe : t >= q.sent + cfg.lra_accept_lag)) { ++abandon_started; continue; }
      q.dropped = true;
      if (q.when <= t + 1 || (q.rd && q.rd <= t + 1)) {
        ++abandon_started;
        continue;
      }
      const unsigned tag = unsigned(pe.first);
      Cmpl c;
      bool found = false;
      for (auto r = cmpls.equal_range(q.when); r.first != r.second; ++r.first)
        if (r.first->second.rob_tag == tag && r.first->second.rs_idx == unsigned(pe.first >> 32)) { c = r.first->second; cmpls.erase(r.first); found = true; break; }
      if (!found) { errors.push_back("PF-23: no completion pending for rob tag " + std::to_string(tag)); continue; }
      for (auto r = landings.equal_range(q.rd); q.rd && r.first != r.second; ++r.first)
        if (r.first->second.second == q.tid) { landings.erase(r.first); break; }
      // Nothing will write it: once freed, its next holder (a restore's row,
      // say) sees no pending write.
      if (gpr(q.pdst) && gready.count(q.pdst) && gready[q.pdst].tid == q.tid) gready[q.pdst].late = t + 1;
      if (Warp *x = warpOf(q.warp)) x->abandon_at = std::max(x->abandon_at, q.when);
      const uint64_t old = q.when;
      c.status = kCmplReplay;
      c.mlc_miss = false;
      q.when = cmplRoom(t + 1 + (replay_spread ? rnd(replay_spread + 1) : 0));
      q.rd = 0;
      cmpls.insert({q.when, c});
      if (cfg.memop_rcu_done)
        for (auto r = dones.equal_range(old + 1); r.first != r.second; ++r.first)
          if (r.first->second.rob_tag == tag) {
            Done dn = r.first->second;
            dones.erase(r.first);
            dones.insert({q.when + 1, dn});
            break;
          }
      ++abandoned;
    }
  }

  void onMemop(const Memop &m) {
    if (m.mem_op == 0xF) {
      abandonLoads(m);
      return;
    }
    const Op &o = op_of[m.tid];
    if (o.k == kAtomic) {
      if (m.mem_op != kMemOpAtomicRead && m.mem_op != kMemOpAtomicWrite)
        errors.push_back("V-72: an atomic reaches MIU as mem_op " + std::to_string(m.mem_op));
      else atomMemop(m, o);
      return;
    }
    if (m.mem_op == kMemOpAtomicRead || m.mem_op == kMemOpAtomicWrite)
      errors.push_back("V-72: a non-atomic reaches MIU as mem_op " + std::to_string(m.mem_op));
    noneName(m.tid, o, m.pdst, "memop");
    // V-17: a memop never reads an unconfirmed (here: unreadable) source.
    const size_t before = viol[m.tid].size();
    (void)before;
    Cmpl c;
    c.rob_tag = m.rob_tag;
    c.row = m.row;   // MIU echoes the memop's row (OI-85)
    c.rs_idx = m.rs_idx;
    uint64_t when;
    // TI-21: a load that misses to DRAM, once per program position (its
    // replay after a restore hits the landed fill).
    {
      Warp *x = warpOf(m.warp);
      const bool corr = correct.count(m.tid) && correct[m.tid];
      const std::pair<unsigned, size_t> at{m.warp, corr ? idx_of[m.tid] : ~size_t(0)};
      const bool dram = o.k == kLoad && corr && !served.count(at) &&
                        (o.dram || (swap.dram_pm && rnd(1000) < swap.dram_pm));
      if (dram) {
        const unsigned fill = o.fill ? o.fill : swap.dram_lo + rnd(swap.dram_hi - swap.dram_lo + 1);
        when = cmplRoom(t + fill);
        served[at] = when;
        hit_of[m.tid] = false;
        if (x) x->fill_at = std::max(x->fill_at, when);
        if (gpr(m.pdst)) {
          const uint64_t rd = when + data_after_cmpl;
          gready[m.pdst] = {t, rd, m.tid, 2, Config::kGrpAddr, false, false};
          gwriter[m.pdst] = {m.tid, t};
          landings.insert({rd, {m.pdst, m.tid}});
        }
        c.mlc_miss = true;
        cmpls.insert({when, c});
        pend[pkey(m.rob_tag, m.rs_idx)] = {m.tid, m.warp, when, gpr(m.pdst) ? when + data_after_cmpl : 0, m.pdst, t};
        return;
      }
      // A replay of a load whose line is still filling (a provisional
      // restore, AR's rev 115) merges into that fill at DCU.
      const auto sv = served.find(at);
      if (o.k == kLoad && corr && sv != served.end() && sv->second > t + cfg.lat_l1_cmpl) {
        when = cmplRoom(sv->second);
        hit_of[m.tid] = false;
        if (gpr(m.pdst)) {
          const uint64_t rd = when + data_after_cmpl;
          gready[m.pdst] = {t, rd, m.tid, 2, Config::kGrpAddr, false, false};
          gwriter[m.pdst] = {m.tid, t};
          landings.insert({rd, {m.pdst, m.tid}});
        }
        c.mlc_miss = true;
        cmpls.insert({when, c});
        pend[pkey(m.rob_tag, m.rs_idx)] = {m.tid, m.warp, when, gpr(m.pdst) ? when + data_after_cmpl : 0, m.pdst, t};
        ++merged_fills;
        return;
      }
    }
    if (o.k == kLoad && cfg.l1_spec) {
      bool hit = rnd(100) >= miss_pct;
      when = cmplRoom(t + cfg.lat_l1_cmpl + (hit ? 0 : 1 + miss_add + rnd(miss_extra)));
      // A hit the channel has no room for at the L1 contract completes
      // later, which is a miss.
      hit = hit && when == t + cfg.lat_l1_cmpl;
      // OA 410: the address stage's no-hit, payload at I+CCV_LAT_L1_NOHIT (t
      // is I plus the payload stage; AR 353); ooe_block defers it a cycle
      // under rx_lag 16.
      if (!hit && nohit)
        nohits.insert({t + nohit_lat - 1 + ((cfg.rx_lag & 16) ? 1 : 0), m.rob_tag});
      hit_of[m.tid] = hit;
      if (gpr(m.pdst)) {
        // Readable at the L1 wake on a hit; on a miss, after the completion.
        const uint64_t rd = hit ? t + cfg.lat_l1_wake : when + data_after_cmpl;
        gready[m.pdst] = {t, rd, m.tid, 2, Config::kGrpAddr, false, false};
        gwriter[m.pdst] = {m.tid, t};
        landings.insert({rd, {m.pdst, m.tid}});
      }
    } else {
      const unsigned extra = o.k == kLoad ? load_add[o.dst & 15] : 0;
      when = cmplRoom(t + 4 + miss_add + extra + rnd(miss_extra));
      if (o.k == kLoad && gpr(m.pdst)) {
        const uint64_t rd = when + data_after_cmpl;
        gready[m.pdst] = {t, rd, m.tid, 2, Config::kGrpAddr, false, false};
        gwriter[m.pdst] = {m.tid, t};
        landings.insert({rd, {m.pdst, m.tid}});
      }
      c.mlc_miss = true;
    }
    cmpls.insert({when, c});
    if (o.k == kLoad) pend[pkey(m.rob_tag, m.rs_idx)] = {m.tid, m.warp, when, gpr(m.pdst) ? gready[m.pdst].late : 0, m.pdst, t};
    if (cfg.memop_rcu_done) {
      Done d;
      d.rob_tag = m.rob_tag;
      dones.insert({when + 1, d});
    }
  }

  void step() {
    // inputs due this cycle
    for (auto it = dones.begin(); it != dones.end() && it->first <= t;) { core.done(it->second); it = dones.erase(it); }
    for (auto it = cmpls.begin(); it != cmpls.end() && it->first <= t;) {
      core.cmpl(it->second);
      pend.erase(pkey(it->second.rob_tag, it->second.rs_idx));
      it = cmpls.erase(it);
    }
    // OA 533: the sent-safe event, model-only, a load's A3 with no fault.
    if (safe_lag && cfg.load_retire_at_accept)
      for (auto &pe : pend)
        if (!pe.second.safe && !pe.second.dropped && t >= pe.second.sent + safe_lag && pe.second.when > t) {
          pe.second.safe = true;
          core.safe(unsigned(pe.first), unsigned(pe.first >> 32));
        }
    // OA-23's hint, two cycles ahead of its completion; none for an
    // abandoned load (PF-23).
    // rx_lag 16 (C9h): the hint acts a cycle after it lands, as ooe_block
    // defers it, so the core takes it one cycle ahead of its completion.
    for (auto r = cmpls.equal_range(t + ((core.config().rx_lag & 16) ? 1 : 2)); r.first != r.second; ++r.first)
      if (r.first->second.status != kCmplReplay) core.hint(r.first->second.rob_tag);
    for (auto it = nohits.begin(); it != nohits.end() && it->first <= t;) {
      if (pendTag(it->second)) core.hint(it->second, true, nohit_safe);
      it = nohits.erase(it);
    }
    // TI-21: a restore's rows hold a PRF write port (OA's rev 132): count
    // the cycles its landings would have found the ports short.
    if (!write_busy.empty()) {
      unsigned busy = 0, land = 0;
      for (const auto &b : write_busy) busy += b.first <= t && t < b.second;
      for (auto r = landings.equal_range(t); r.first != r.second; ++r.first) ++land;
      if (busy && land + busy > 8) ++write_conflicts;
    }
    // a result landing in a register a younger producer was issued to write
    for (auto it = landings.begin(); it != landings.end() && it->first <= t;) {
      const unsigned p = it->second.first;
      const uint64_t tid = it->second.second;
      auto wr = gwriter.find(p);
      if (wr != gwriter.end() && wr->second.first != tid && wr->second.second < t)
        errors.push_back("late write: tid " + std::to_string(tid) + " lands in p" +
                         std::to_string(p) + " after tid " + std::to_string(wr->second.first) +
                         " was issued to write it");
      it = landings.erase(it);
    }
    fetApply();
    for (auto it = acts.begin(); it != acts.end() && it->first <= t;) {
      auto f = it->second;
      it = acts.erase(it);
      f();
    }
    if (swap.rau) rauRestore(t + 1);
    if (swap.rau) rauPreempt();
    for (Warp &x : w)
      if (x.provisional && !x.prov_based && !x.parked && t >= x.ready_at) {
        x.prov_based = true;            // its ready report (c): P counts from here
        x.prov_base = x.retired.size();
      }
    // No slot runs two warps (OA's rev 131).
    if (swap.rau) {
      std::map<unsigned, unsigned> in;
      for (const Warp &x : w)
        if ((!x.parked || x.restoring) && !x.exited && ++in[x.slot] > 1)
          errors.push_back("TI-21: slot " + std::to_string(x.slot) + " runs two warps at " + std::to_string(t));
    }
    {
      unsigned busy = 0;
      for (const auto &b : read_busy) busy += b.first <= t && t < b.second;
      core.migrationReads(busy);
    }
    if (mcred_depth >= 0) {
      if (!mcred_init) mcred.fill(unsigned(mcred_depth)), mcred_init = true;
      bool held = false;
      if (lock_spin)
        for (const auto &kv : atom) held |= kv.second.hold;
      held |= st_hold && !st_open.empty();
      for (auto it = mcred_back.begin(); it != mcred_back.end() && it->first <= t;) {
        if (held) { const auto v = *it; it = mcred_back.erase(it); mcred_back.emplace(t + 1, v.second); continue; }
        ++mcred[it->second];
        it = mcred_back.erase(it);
      }
      for (auto it = mcred_back_disc.begin(); it != mcred_back_disc.end() && it->first <= t;) {
        ++mcred[it->second];
        it = mcred_back_disc.erase(it);
      }
      core.memopCredits(mcred);
    }
    if (g_pre_cycle_hook) g_pre_cycle_hook(core);
    const auto presets = std::move(preset_cw);
    preset_cw.clear();
    core.cycle(t);
    // RA-17: a migration's row moves in each cycle R held no op (its read
    // or write in the cycle after; a cycle either way).
    for (auto it = xfers.begin(); it != xfers.end();) {
      if (t < it->from) { ++it; continue; }
      if (!core.rIdle()) { ++xfer_waits; ++it; continue; }
      ++xfer_rows;
      if (--it->left) { ++it; continue; }
      xfer_max = std::max<uint64_t>(xfer_max, t - it->from + 1);
      auto done = std::move(it->done);
      it = xfers.erase(it);
      done(t + 1);
    }
    for (const auto &pc : presets) core.presetWidths(pc.first, pc.second);
    if (g_cycle_hook) g_cycle_hook(core);
    const Outputs o = core.out;
    if (keep_log) log.push_back(o);
    // TI-34: every memop, barrier and fault carries RAU's CTA slot for its
    // warp, from OOE's per-slot register.
    auto ctaCheck = [&](const char *what, unsigned warp, unsigned slot) {
      const Warp *x = warpOf(warp);
      if (x && slot != x->cta_slot)
        errors.push_back(std::string("TI-34: ") + what + " of warp " + std::to_string(warp) + " carries CTA slot " +
                         std::to_string(slot) + ", RAU's " + std::to_string(x->cta_slot));
    };
    for (const Memop &m : o.memops) ctaCheck("a memop", m.warp, m.cta_slot);
    for (const Bar &b : o.bars) ctaCheck("a barrier", b.warp, b.cta_slot);
    for (const Fault &f : o.faults) ctaCheck("a fault", f.warp, f.cta_slot);
    // OA 520: CRU's end takes the first-fault register's record at once,
    // unless a test holds it (no credit).
    if (!o.faults.empty() && !hold_fault) core.faultSent();
    for (const Retired &r : core.retired) {
      Warp *x = warpOf(r.warp);
      x->retired.push_back(r.tid);
      if (r.exit && op_of[r.tid].last) { x->exited = true; x->exit_at = t; }
    }
    // PF-23: drained only once every load of the warp has its completion.
    for (const Drained &d : o.drained)
      for (const auto &pe : pend)
        if (!d.refused && pe.second.warp == d.warp) {
          errors.push_back("PF-23: warp " + std::to_string(d.warp) + " drained with rob tag " +
                           std::to_string(pe.first) + " still owed a completion");
          break;
        }
    if (swap.rau) {
      for (const Status &st : o.status) rauStatus(st);
      for (const Drained &d : o.drained) rauDrained(d);
    }
    for (const Issue &is : o.issues) onIssue(is);
    for (const Memop &m : o.memops) onMemop(m);
    if (st_hold) {
      for (const Memop &m : o.memops)
        if (m.mem_op == 0xF) {
          for (auto it = st_open.begin(); it != st_open.end();) it = it->first == m.warp ? st_open.erase(it) : std::next(it);
        } else if (op_of.count(m.tid) && op_of[m.tid].k == kStore) {
          st_open.insert({m.warp, m.rob_tag});
        }
      for (const Commit &x : o.commits)
        for (auto it = st_open.begin(); it != st_open.end();) it = it->second == x.rob_tag ? st_open.erase(it) : std::next(it);
    }
    if (mcred_depth >= 0)
      for (const Memop &m : o.memops) {
        if (m.port >= 4) continue;
        ++mcred_sent[m.port];
        // MA-40: A3 takes A1's kept entry and spends no credit; A1's comes
        // back once A3 completes (here, as any entry's, mcred_ret after it
        // leaves). A faulted A1 keeps no entry.
        if (cfg.a3_credit_free && m.mem_op == kMemOpAtomicWrite) {
          Atom &a = atom[m.tid];
          ++a3_free_sent;
          if (a.cred_port < 0) { errors.push_back("MA-40: tid " + std::to_string(m.tid) + "'s A3 with no A1 entry held"); continue; }
          mcred_back.emplace(t + mcred_ret, unsigned(a.cred_port));
          a.cred_port = -1;
          continue;
        }
        if (!mcred[m.port]) { ++mcred_over; continue; }
        --mcred[m.port];
        if (cfg.a3_credit_free && m.mem_op == kMemOpAtomicRead && !atom[m.tid].faulted) {
          atom[m.tid].cred_port = int(m.port);
          continue;
        }
        if (leak_p0 && m.port == 0 && m.mem_op != 0xF) { --leak_p0; continue; }   // OA 765 (3)
        if (m.mem_op != 0xF && leak_port[m.port & 3u]) { --leak_port[m.port & 3u]; continue; }
        (m.mem_op == 0xF ? mcred_back_disc : mcred_back).emplace(t + mcred_ret, m.port);
      }
    // Sectioned lanes (OI-28): the lane ops leaving in one cycle use
    // disjoint sections of the four operand ports, each op every section its
    // operands sit in. Checked from the names alone, not the core's
    // footprints.
    if (cfg.sectioned) {
      unsigned used = 0;
      for (const Issue &is : o.issues) {
        const Op &op = op_of[is.tid];
        const bool lane = is.copy || op.k == kLane || op.k == kSfu || op.k == kSetp || op.k == kFp;
        if (!lane) continue;
        unsigned m = 0;
        if (is.copy) {
          m = core.sectionsOf(is.pdst) | core.sectionsOf(is.pold);
        } else {
          if (op.k != kSetp) m |= core.sectionsOf(is.pdst);
          for (unsigned i = 0; i != op.nsrc; ++i) m |= core.sectionsOf(is.psrc[i]);
          if (is.merge && op.k != kSetp) m |= core.sectionsOf(is.pold);
        }
        if (used & m)
          errors.push_back("cycle " + std::to_string(t) + ": two lane ops share a section (tid " +
                           std::to_string(is.tid) + ")");
        used |= m;
        ++lane_ops;
        if (m && !(m & (m - 1))) ++lane_ops_one_section;
      }
    }
    // RA-239: SFU issues at least sfu_interval cycles apart.
    if (cfg.sfu_interval > 1)
      for (const Issue &is : o.issues)
        if (!is.copy && op_of[is.tid].k == kSfu) {
          if (sfu_seen && t < last_sfu + cfg.sfu_interval)
            errors.push_back("sfu_interval: cycle " + std::to_string(t) + ": an SFU issue " +
                             std::to_string(t - last_sfu) + " cycles after the last");
          sfu_seen = true;
          last_sfu = t;
        }
    for (const Redirect &r : o.redirects) redirects.insert({t + cfg.redirect_lat, r});
    if (o.free_mask) frees.insert({t + cfg.redirect_lat, o.free_mask});
    for (Warp &x : w) x.launched = true;
    fetch();
    // DEC: up to six uops a cycle, in fetch order, as credit allows (a
    // scenario's traffic: up to g_dec_width on one cycle in g_dec_every).
    const unsigned width = t % g_dec_every ? 0 : g_dec_width;
    unsigned n = 0;
    std::set<unsigned> held;
    for (auto it = fetched.begin(); it != fetched.end() && it->first <= t && n != width;) {
      if (held.count(it->second.warp)) { ++it; continue; }
      // A CAS's two slots go together, on credit for both (TI-39): its first
      // alone could wait at the queue's head for a second that no credit
      // lets in.
      if (it->second.attr.pair_first) {
        auto it2 = std::next(it);
        while (it2 != fetched.end() && it2->second.warp != it->second.warp) ++it2;
        if (it2 == fetched.end() || it2->first > t || n + 2 > width || !core.canAccept(it->second.warp, 2)) {
          held.insert(it->second.warp);
          ++it;
          continue;
        }
        core.uop(it->second);
        core.uop(it2->second);
        fetched.erase(it2);
        it = fetched.erase(it);
        n += 2;
        continue;
      }
      if (!core.canAccept(it->second.warp)) { held.insert(it->second.warp); ++it; continue; }
      core.uop(it->second);
      it = fetched.erase(it);
      ++n;
    }
    ++t;
  }

  bool done() const {
    for (const Warp &x : w) if (!x.exited) return false;
    return !core.busy() && dones.empty() && cmpls.empty();
  }

  /// Run to the end; check retirement and dataflow.
  void finish(uint64_t limit = 200000) {
    while (!done() && t < limit) step();
    for (unsigned k = 0; k != 20; ++k) step();
    EXPECT(done(), "did not finish by cycle %llu", (unsigned long long)t);
    for (const Warp &x : w) {
      size_t i = 0;
      bool ok = true;
      for (uint64_t tid : x.retired) {
        if (!correct[tid]) { ok = false; EXPECT(false, "warp %u retired wrong-path tid %llu", x.id, (unsigned long long)tid); break; }
        if (idx_of[tid] != i) { ok = false; EXPECT(false, "warp %u retired index %zu, want %zu", x.id, idx_of[tid], i); break; }
        ++i;
      }
      EXPECT(ok && i == x.prog.size(), "warp %u retired %zu of %zu", x.id, i, x.prog.size());
    }
    std::set<uint64_t> ret;
    for (const Warp &x : w) ret.insert(x.retired.begin(), x.retired.end());
    for (const auto &v : viol) {
      const uint64_t tid = v.first;
      const Op &o = op_of[tid];
      for (const Viol &x : v.second) {
        // Acceptable only for a speculative issue that was later replayed,
        // or whose uop a squash removed; never for a memop (V-17).
        const bool replayed = last_issue.count(tid) && last_issue[tid] > x.at;
        EXPECT((replayed || !ret.count(tid)) && o.k != kLoad && o.k != kStore, "tid %llu %s",
               (unsigned long long)tid, x.what.c_str());
      }
    }
    for (const auto &a : atom)
      EXPECT(!a.second.hold, "tid %llu's atomic still holds its lines (V-70)", (unsigned long long)a.first);
    for (const std::string &e : errors) EXPECT(false, "%s", e.c_str());
    errors.clear();
  }
};

// ---- program generators ----------------------------------------------------------------

std::vector<Op> randomProgram(std::mt19937 &rng, unsigned n, bool preds_renamed, bool sfu = false,
                              bool narrow = false) {
  auto r = [&](unsigned k) { return unsigned(rng() % k); };
  std::vector<Op> p;
  unsigned rets_seen = 0;
  // Sectioned: each architectural register has one width for the program,
  // as the committed chwidth table gives it: R0-R3 32-bit, the rest any.
  std::array<unsigned, 16> width{};
  for (unsigned i = 4; i != 16 && narrow; ++i) width[i] = r(4);
  // a prologue that writes some registers and predicates
  for (unsigned i = 0; i != 4; ++i) { Op o; o.k = kRcuOp; o.dst = i; p.push_back(o); }
  { Op o; o.k = kSetp; o.pdst = 1; o.src[0] = 0; o.src[1] = 1; o.nsrc = 2; p.push_back(o); }
  for (unsigned i = 0; i != n; ++i) {
    Op o;
    const unsigned c = r(100);
    o.dst = r(16);
    o.src[0] = r(16);
    o.src[1] = r(16);
    o.src[2] = r(16);
    if (c < 35) { o.k = sfu && r(3) == 0 ? kSfu : kLane; o.nsrc = 1 + r(3); o.cross = o.k == kLane && r(8) == 0; }
    else if (c < 45) { o.k = kRcuOp; }
    else if (c < 58) { o.k = kLoad; o.nsrc = 1; }
    else if (c < 66) { o.k = kStore; o.nsrc = 2; }
    else if (c < 74) { o.k = kSetp; o.nsrc = 2; o.pdst = r(4); }
    else if (c < 78 && preds_renamed) { o.k = kPlogic; o.pdst = r(4); o.pq[0] = r(4); o.pq[1] = r(4); }
    else if (c < 88) {
      o.k = kBranch; o.pguard = r(4); o.taken = r(2);
      o.pred_taken = r(3) || g_random_predict_all ? o.taken : !o.taken;
      if (g_random_ret_every && ++rets_seen % g_random_ret_every == 0) {
        o.ret = true;
        o.taken = true;
        o.pred_taken = r(4) != 0;
        o.ret_to = 0x2468;
      }
    }
    else { o.k = kLane; o.nsrc = 2; }
    if ((o.k == kLane || o.k == kLoad || o.k == kSetp) && r(5) == 0) { o.guard = true; o.pguard = r(4); }
    if ((o.k == kLane || o.k == kSfu || o.k == kLoad) && r(6) == 0) o.mask = 0x0000ffffu;
    // A memory access whose data register is 4 bits wide faults (F-WIDTH,
    // from the committed table rename now reads): keep the data 8 bits or
    // wider (a load's destination, a store's first source, src_arch[0]).
    if (o.k == kLoad && width[o.dst] == 3) { o.k = kLane; o.nsrc = 1; }
    if (o.k == kStore && width[o.src[0]] == 3) o.src[0] = r(4);
    o.w = width[o.dst];
    o.backward = o.k == kBranch && r(2) == 0;
    p.push_back(o);
  }
  Op e;
  e.k = kExit;
  p.push_back(e);
  return p;
}

Config baseConfig() {
  Config c;
  c.memop_rcu_done = false;
  if (g_config_hook) g_config_hook(c);
  return c;
}

/// A bypass-group configuration: an SFU-like unit 4 a long way from the ALUs,
/// with its own bypass back to itself, slower ones across, and RCU-only
/// results bypassed to the lanes a cycle early.
Config groupConfig() {
  Config c = baseConfig();
  c.unit_lat[4] = 12;
  c.fast[4] = 6;                                   // SFU's fastest bypass point
  c.byp[Config::kGrpSfu][Config::kGrpSfu] = 0;     // SFU -> SFU at 6
  c.byp[Config::kGrpSfu][Config::kGrpInt] = 3;     // SFU -> ALU at 9
  c.byp[Config::kGrpInt][Config::kGrpSfu] = 1;     // ALU -> SFU at 4 + 1
  return c;
}

// ---- targeted tests ----------------------------------------------------------------------

uint64_t issueCycle(const Env &e, uint64_t tid) {
  for (size_t c = 0; c != e.log.size(); ++c)
    for (const Issue &i : e.log[c].issues) if (i.tid == tid && !i.copy) return c;
  return ~0ull;
}
unsigned issueCount(const Env &e, uint64_t tid) {
  unsigned n = 0;
  for (const Outputs &o : e.log) for (const Issue &i : o.issues) n += i.tid == tid && !i.copy;
  return n;
}

void testWakeTimes() {
  g_test = "wake-times";
  // A lane producer and three readers: a lane op (bypass), an RCU op (late)
  // and a lane op of a cross-lane producer (late).
  for (int byp = 0; byp != 2; ++byp) {
    Config c = baseConfig();
    c.bypass = byp;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);                   // tid 1
    Op b; b.k = kLane; b.dst = 2; b.src[0] = 1; b.nsrc = 1; p.push_back(b);     // tid 2: lane reads lane
    Op s; s.k = kStore; s.src[0] = 1; s.src[1] = 1; s.nsrc = 2; p.push_back(s); // tid 3: memop reads lane
    Op x; x.k = kLane; x.cross = true; x.dst = 3; x.nsrc = 1; p.push_back(x);  // tid 4: cross-lane
    Op y; y.k = kLane; y.dst = 4; y.src[0] = 3; y.nsrc = 1; p.push_back(y);     // tid 5: reads cross-lane
    Op z; z.k = kRcuOp; z.dst = 5; p.push_back(z);                              // tid 6
    Op q; q.k = kLane; q.dst = 6; q.src[0] = 5; q.nsrc = 1; p.push_back(q);     // tid 7: reads RCU op
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    const uint64_t t1 = issueCycle(e, 1), t2 = issueCycle(e, 2), t4 = issueCycle(e, 4),
                   t5 = issueCycle(e, 5), t6 = issueCycle(e, 6), t7 = issueCycle(e, 7);
    EXPECT(t2 - t1 == (byp ? c.lat_lane_byp : c.lat_lane), "lane->lane %llu (bypass %d)",
           (unsigned long long)(t2 - t1), byp);
    EXPECT(t5 - t4 == c.lat_lane, "cross-lane producer woke its reader at %llu",
           (unsigned long long)(t5 - t4));
    EXPECT(t7 - t6 == c.lat_rcu, "RCU op -> lane %llu", (unsigned long long)(t7 - t6));
    EXPECT(issueCycle(e, 3) - t1 >= c.lat_lane, "a memop read a bypassed value");
  }
}

void testBypassGroups() {
  g_test = "bypass-groups";
  // ib: OA 784's integer fastest point (0: the lane's lat_lane_byp for every
  // group). int's dependants wake at it, FP's at lat_lane_byp still.
  for (unsigned ib : {0u, 3u}) {
  Config c = groupConfig();
  c.lat_lane_byp_int = ib;
  const unsigned fi = ib ? ib : c.lat_lane_byp, ff = c.lat_lane_byp;
  EXPECT(c.check().empty(), "%s", c.check().c_str());
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  auto add = [&](Kind k, unsigned dst, int src) {
    Op o; o.k = k; o.dst = dst;
    if (src >= 0) { o.src[0] = unsigned(src); o.nsrc = 1; }
    p.push_back(o);
  };
  add(kSfu, 1, -1);   // tid 1
  add(kSfu, 2, 1);    // tid 2: SFU -> SFU, 6
  add(kLane, 3, 1);   // tid 3: SFU -> ALU, 9
  add(kLane, 4, -1);  // tid 4
  add(kSfu, 5, 4);    // tid 5: ALU -> SFU, 5
  add(kLane, 6, 4);   // tid 6: ALU -> ALU, the default CCV_LAT_LANE_BYP
  add(kRcuOp, 7, -1); // tid 7
  add(kLane, 8, 7);   // tid 8: RCU -> ALU: single-time, CCV_LAT_RCU
  add(kRcuOp, 9, 4);  // tid 9: ALU -> RCU: no bypass, CCV_LAT_LANE
  add(kRcuOp, 10, 1); // tid 10: SFU -> RCU: no bypass, the SFU's 12
  add(kFp, 11, 4);    // tid 11: ALU -> FP, CCV_LAT_LANE_BYP + 2
  add(kLane, 12, 11); // tid 12: FP -> ALU, + 2
  add(kFp, 13, 11);   // tid 13: FP -> FP, in-unit + 0
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  e.finish();
  struct W { uint64_t prod, cons; unsigned want; const char *what; };
  const W ws[] = {{1, 2, 6, "SFU -> SFU"}, {1, 3, 9, "SFU -> ALU"}, {4, 5, fi + 1, "ALU -> SFU"},
                  {4, 6, fi, "ALU -> ALU"}, {7, 8, c.lat_rcu, "RCU -> ALU"},
                  {4, 9, c.lat_lane, "ALU -> RCU"}, {1, 10, 12, "SFU -> RCU"},
                  {4, 11, fi + 2, "ALU -> FP"}, {11, 12, ff + 2, "FP -> ALU"},
                  {11, 13, ff, "FP -> FP"}};
  for (const W &w : ws)
    EXPECT(issueCycle(e, w.cons) - issueCycle(e, w.prod) == w.want, "%s woke after %llu, want %u (int point %u)",
           w.what, (unsigned long long)(issueCycle(e, w.cons) - issueCycle(e, w.prod)), w.want, ib);
  }
  // An integer point at or over the lane's latency is refused too.
  Config badi = groupConfig();
  badi.lat_lane_byp_int = badi.lat_lane;
  EXPECT(!badi.check().empty(), "an integer bypass no faster than the register file was accepted");
  // A fastest point at or over the unit's latency is refused at elaboration.
  Config bad = groupConfig();
  bad.fast[4] = 12;
  EXPECT(!bad.check().empty(), "a bypass no faster than the register file was accepted");
}

void testL1Spec() {
  g_test = "l1-spec";
  for (int miss = 0; miss != 2; ++miss) {
    Config c = baseConfig();
    // A long shadow, one lane latency past the wake, so a grandchild issues
    // inside it. (It read 20, against a wake of 13, until CCV_LAT_RCU_ADDR_BASE
    // moved the wake to 16: OA-5.)
    c.lat_l1_cmpl = c.lat_l1_wake + c.lat_lane;
    Env e(c);
    e.keep_log = true;
    e.miss_pct = miss ? 100 : 0;
    e.miss_extra = 10;
    std::vector<Op> p;
    Op ld; ld.k = kLoad; ld.dst = 1; ld.nsrc = 1; p.push_back(ld);               // tid 1
    Op ch; ch.k = kRcuOp; ch.dst = 2; p.push_back(ch);                          // tid 2: independent
    Op a; a.k = kLane; a.dst = 3; a.src[0] = 1; a.nsrc = 1; p.push_back(a);     // tid 3: child
    Op g; g.k = kLane; g.dst = 4; g.src[0] = 3; g.nsrc = 1; p.push_back(g);     // tid 4: grandchild
    Op st; st.k = kStore; st.src[0] = 4; st.src[1] = 4; st.nsrc = 2; p.push_back(st);  // tid 5
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    const uint64_t tl = issueCycle(e, 1);
    EXPECT(issueCycle(e, 3) - tl == c.lat_l1_wake, "child woke at %llu", (unsigned long long)(issueCycle(e, 3) - tl));
    if (!miss) {
      EXPECT(issueCount(e, 3) == 1 && issueCount(e, 4) == 1, "a hit replayed something");
    } else {
      // Child and grandchild both issued in the shadow, both replayed (V-15).
      EXPECT(issueCount(e, 3) == 2, "child issued %u times", issueCount(e, 3));
      EXPECT(issueCount(e, 4) == 2, "grandchild issued %u times", issueCount(e, 4));
      EXPECT(e.core.counters["cancel.replay"] == 2, "replays %llu",
             (unsigned long long)e.core.counters["cancel.replay"]);
      EXPECT(issueCount(e, 5) == 1, "the store issued %u times", issueCount(e, 5));
    }
  }
}

/// OA 410 (l1_nohit): MIU's no-hit, its payload at CCV_LAT_L1_NOHIT, clears a
/// spec load's wake before CCV_LAT_L1_WAKE, so on a miss its child and
/// grandchild wait for the completion and nothing replays. Knob off, the
/// no-hit is ignored and both replay as in l1-spec. Two controls must show the
/// replays again: a no-hit that clears nothing, and one landing at L1_WAKE - 1,
/// inside the margin CCV_LAT_L1_NOHIT + 2 <= CCV_LAT_L1_WAKE (OA 416); at
/// L1_WAKE - 2 it still clears. Run at the generated contract and at
/// CCV_LAT_RCU_ADDR_BASE 5's (wake 17, no-hit 13; the param's doc).
void testL1NoHit() {
  struct Lat { const char *name; unsigned wake, nohit; };
  const Lat lats[] = {{"", ccv::prov::kLatL1Wake, ccv::prov::kLatL1Nohit}, {"-base5", 17, 13}};
  for (const Lat &lt : lats)
  for (const int mode : {0, 1, 2, 3, 4}) {
    // 0: l1_nohit; 1: knob off; 2: control, ignore; 3: control, at L1_WAKE - 1;
    // 4: at L1_WAKE - 2, the margin's edge, still clears.
    static const char *const names[] = {"l1-nohit", "l1-nohit off", "l1-nohit (control)",
                                        "l1-nohit (control wake-1)", "l1-nohit wake-2"};
    g_test = std::string(names[mode]) + (*lt.name ? " base5" : "");
    Config c = baseConfig();
    c.lat_l1_wake = lt.wake;
    c.lat_l1_cmpl = c.lat_l1_wake + c.lat_lane;
    c.l1_nohit = mode != 1;
    c.inject_ignore_nohit = mode == 2;
    Env e(c);
    e.keep_log = true;
    e.miss_pct = 100;
    e.miss_extra = 10;
    e.nohit = true;
    e.nohit_lat = mode == 3 ? lt.wake - 1 : mode == 4 ? lt.wake - 2 : lt.nohit;
    std::vector<Op> p;
    Op ld; ld.k = kLoad; ld.dst = 1; ld.nsrc = 1; p.push_back(ld);               // tid 1
    Op a; a.k = kLane; a.dst = 3; a.src[0] = 1; a.nsrc = 1; p.push_back(a);     // tid 2: child
    Op g; g.k = kLane; g.dst = 4; g.src[0] = 3; g.nsrc = 1; p.push_back(g);     // tid 3: grandchild
    Op st; st.k = kStore; st.src[0] = 4; st.src[1] = 4; st.nsrc = 2; p.push_back(st);  // tid 4
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    const bool control = mode == 2 || mode == 3;
    if (control) g_quiet = true;
    const int saved = g_fail;
    e.finish();
    g_quiet = false;
    const unsigned replays = unsigned(e.core.counters["cancel.replay"]);
    if (control) {
      // A no-hit too late leaves the child's speculative issue at the wake:
      // replayed (ignored), or pulled back as it lands (at L1_WAKE - 1, which
      // counts no replay), so the child issues more than once.
      g_fail = saved;
      const bool caught = replays != 0 || issueCount(e, 2) != 1;
      const std::string what = std::string(mode == 2 ? "control ignore-nohit" : "control nohit-wake-1") + lt.name;
      std::printf("  %-24s %s\n", what.c_str(), caught ? "caught" : "MISSED");
      EXPECT(caught, "a no-hit that clears nothing in time should leave the child's speculative issue");
      continue;
    }
    EXPECT(e.core.counters["load.no_hit"] == 1, "no-hits taken %llu", (unsigned long long)e.core.counters["load.no_hit"]);
    EXPECT(e.w[0].retired.size() == p.size(), "retired %zu of %zu", e.w[0].retired.size(), p.size());
    if (mode != 1) {
      EXPECT(replays == 0, "replays %u after a no-hit", replays);
      EXPECT(issueCount(e, 2) == 1 && issueCount(e, 3) == 1, "child %u, grandchild %u issues", issueCount(e, 2),
             issueCount(e, 3));
    } else {
      EXPECT(replays == 2, "knob off: replays %u, as l1-spec's miss", replays);
    }
  }
}

/// OI-311 (MA rev 383, OA 608): the safe beat, {no_hit 1, safe 1}, is not a
/// no-hit. Sent where l1-nohit sends its no-hit, it cancels nothing and
/// clears no wake, so the miss's child and grandchild replay as with no hint
/// at all (l1-nohit off). Control safe-beat-cancels takes the beat as a plain
/// no-hit, which the assertion "no wake cancel on a hint with safe set" must
/// catch.
void testL1SafeBeat() {
  for (const bool control : {false, true}) {
    g_test = control ? "l1-safe-beat (control)" : "l1-safe-beat";
    Config c = baseConfig();
    c.lat_l1_wake = ccv::prov::kLatL1Wake;   // as l1-nohit: the beat lands where its no-hit would
    c.lat_l1_cmpl = c.lat_l1_wake + c.lat_lane;
    c.l1_nohit = true;
    c.inject_safe_cancels = control;
    Env e(c);
    e.keep_log = true;
    e.miss_pct = 100;
    e.miss_extra = 10;
    e.nohit = true;
    e.nohit_safe = true;
    std::vector<Op> p;
    Op ld; ld.k = kLoad; ld.dst = 1; ld.nsrc = 1; p.push_back(ld);
    Op a; a.k = kLane; a.dst = 3; a.src[0] = 1; a.nsrc = 1; p.push_back(a);
    Op g; g.k = kLane; g.dst = 4; g.src[0] = 3; g.nsrc = 1; p.push_back(g);
    Op st; st.k = kStore; st.src[0] = 4; st.src[1] = 4; st.nsrc = 2; p.push_back(st);
    Op ex; ex.k = kExit; p.push_back(ex);
    unsigned safe_err = 0;   // finish() reports and clears e.errors, so count as they come
    e.core.on_error = [&e, &safe_err](const std::string &m) {
      if (m.find("hint with safe set") != std::string::npos) ++safe_err;
      e.errors.push_back(m);
    };
    e.launch(0, 0, p);
    if (control) g_quiet = true;
    const int saved = g_fail;
    e.finish();
    g_quiet = false;
    if (control) {
      g_fail = saved;
      std::printf("  %-24s %s\n", "control safe-beat-cancels", safe_err ? "caught" : "MISSED");
      EXPECT(safe_err > 0, "a safe beat taken as a no-hit should be caught");
      continue;
    }
    const unsigned replays = unsigned(e.core.counters["cancel.replay"]);
    EXPECT(e.core.counters["errors"] == 0, "%llu errors", (unsigned long long)e.core.counters["errors"]);
    EXPECT(e.core.counters["load.safe_beat"] == 1, "safe beats taken %llu", (unsigned long long)e.core.counters["load.safe_beat"]);
    EXPECT(e.core.counters["load.no_hit"] == 0 && e.core.counters["cancel.no_hit"] == 0, "no-hits %llu, cancels %llu",
           (unsigned long long)e.core.counters["load.no_hit"], (unsigned long long)e.core.counters["cancel.no_hit"]);
    EXPECT(e.w[0].retired.size() == p.size(), "retired %zu of %zu", e.w[0].retired.size(), p.size());
    EXPECT(replays == 2, "replays %u, want l1-nohit off's 2", replays);
  }
}

void testL1WakeAfterCmpl() {
  // Slow links can put CCV_LAT_L1_WAKE after CCV_LAT_L1_CMPL (the links
  // split does): a miss is known before any dependant wakes, so nothing
  // issues speculatively and nothing replays.
  for (int miss = 0; miss != 2; ++miss) {
    g_test = std::string("l1-wake-after-cmpl ") + (miss ? "miss" : "hit");
    Config c = baseConfig();
    c.lat_l1_wake = 18;
    c.lat_l1_cmpl = 15;
    Env e(c);
    e.keep_log = true;
    e.miss_pct = miss ? 100 : 0;
    std::vector<Op> p;
    Op ld; ld.k = kLoad; ld.dst = 1; ld.nsrc = 1; p.push_back(ld);             // tid 1
    Op a; a.k = kLane; a.dst = 3; a.src[0] = 1; a.nsrc = 1; p.push_back(a);   // tid 2
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    if (!miss) EXPECT(issueCycle(e, 2) - issueCycle(e, 1) == c.lat_l1_wake, "woke at %llu",
                      (unsigned long long)(issueCycle(e, 2) - issueCycle(e, 1)));
    EXPECT(issueCount(e, 2) == 1, "the dependant issued %u times", issueCount(e, 2));
  }
}

void testMaskedLoad() {
  g_test = "masked-load";
  Config c = baseConfig();
  c.l1_spec = false;
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  Op w; w.k = kLane; w.dst = 5; w.nsrc = 1; p.push_back(w);                         // tid 1: old R5
  Op ld; ld.k = kLoad; ld.dst = 5; ld.nsrc = 1; ld.mask = 0xffff; p.push_back(ld);  // tid 2: masked
  Op u; u.k = kLane; u.dst = 6; u.src[0] = 5; u.nsrc = 1; p.push_back(u);           // tid 3
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  e.finish();
  unsigned copies = 0;
  uint64_t copy_at = 0;
  for (size_t cyc = 0; cyc != e.log.size(); ++cyc)
    for (const Issue &i : e.log[cyc].issues)
      if (i.copy) { ++copies; copy_at = cyc; EXPECT(i.merge && !e.core.isZeroName(i.pold), "copy without its old destination"); }
  EXPECT(copies == 1, "%u copies (V-20: exactly one)", copies);
  EXPECT(copy_at == issueCycle(e, 2), "the copy left apart from its load");
  EXPECT(copy_at - issueCycle(e, 1) >= c.lat_lane, "the copy read R5 before it landed");
  EXPECT(e.core.counters["errors"] == 0, "errors");
}

/// TI-786 (1), OA 460: a demotion lands while a mispredicted branch's
/// squash is still due (squash_act_lag), the branch behind a long load so
/// it has not retired. The squash to retirement takes the due squash and
/// its epoch advance (squash.due_epoch_taken), so the demotion's notice
/// moves past the epoch the redirect left with. No kernel reaches it; this
/// is its home. The control (due-epoch-lost) drops the advance, so the
/// notice repeats the redirect's epoch. Returns whether the case held.
struct DueEpochRun { int resolve_step = -1, redirect_epoch = -1; uint64_t taken = 0; std::vector<int> later; std::vector<std::string> errors; };
/// demote_before: the step before which the demotion is queued (-1: none),
/// so it acts in that step, after the branch resolves and before the next
/// step's squashDue takes the due squash.
DueEpochRun dueEpochRun(bool control, int demote_before) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.inject_due_epoch_lost = control;
  Env e(c);
  e.keep_log = true;
  e.miss_add = 300;               // the load holds the head: the branch cannot retire
  std::vector<Op> p;
  Op ld; ld.k = kLoad; ld.dst = 2; ld.nsrc = 1; p.push_back(ld);
  Op s; s.k = kSetp; s.pdst = 1; s.nsrc = 2; p.push_back(s);
  Op b; b.k = kBranch; b.pguard = 1; b.taken = true; b.pred_taken = false; p.push_back(b);
  for (unsigned i = 0; i != 4; ++i) { Op a; a.k = kLane; a.dst = 3 + i; a.src[0] = 2; a.nsrc = 1; p.push_back(a); }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  DueEpochRun r;
  bool demoted = false;
  for (int k = 0; k != 200; ++k) {
    if (k == demote_before) {
      e.warpOf(0)->demoting = true;   // as the environment's own demotions: FET stops at the notice
      e.core.demote(0);
      demoted = true;
    }
    e.step();
    if (r.resolve_step < 0 && e.core.counters["branch.mispredict"] == 1) r.resolve_step = k;
    for (const Redirect &x : e.log.back().redirects) {
      if (!x.epoch_only && r.redirect_epoch < 0) r.redirect_epoch = int(x.epoch);
      else if (demoted && x.epoch_only) r.later.push_back(int(x.epoch));
    }
  }
  r.taken = e.core.counters["squash.due_epoch_taken"];
  r.errors = e.errors;
  return r;
}

/// Returns whether the case held: the due squash taken with its advance,

/// OA 652 (OI-371): a restore-allocate owns the ports and drops the split
/// registered for the next cycle; when that split held an allowance, the
/// rotation steps back one, so the slot that was first in the dropped split
/// is first again when rename resumes and OI-80's bound (slots + 1 counted
/// steps) holds through the restores. Warps on slots 0-2 contend for a few
/// RCU rows; k restores into slot 3, one after another (RAU frees each
/// restored warp's slot two cycles after its activate), are each accepted
/// right after a step whose split gave slot 0 an allowance while slot 0's
/// head waited, so each drops it. The case holds, per restore, that the
/// rotation rename resumes with is the dropped split's, and slot 0's wait
/// within the bound. The wait past the bound itself needs a memory-bound
/// pool (MA's streamw32 with the DCU prefetcher, OI-371's trace), which the
/// unit environment does not reach: the resumed rotation is what the
/// control (no step-back) breaks.
struct RestoreRotRun {
  unsigned restores = 0, max_wait = 0, resumed_first = 0, resumed_other = 0;
  bool oi80 = false;
  unsigned long long stepbacks = 0;
  std::vector<std::string> errs;
};
RestoreRotRun restoreRotRun(bool control, unsigned k, unsigned rs_rcu, unsigned steps) {
  RestoreRotRun r;
  Config c = baseConfig();
  c.l1_spec = false;
  c.rs_rcu = rs_rcu;
  c.inject_no_rr_stepback = c.inject_no_rr_stepback || control;   // or a bench's (go_tb no-stepback)
  Env e(c);
  e.keep_log = true;
  const unsigned ns = ccv::kTier1Warps, nc = ns - 1;   // contenders on slots 0.., each restore into the last
  for (unsigned s = 0; s != nc; ++s) {
    std::vector<Op> p;
    for (unsigned i = 0; i != 120; ++i) {
      Op x; x.k = kSfu; x.dst = 1 + i % 8; x.src[0] = 1 + (i + 7) % 8; x.nsrc = 1; p.push_back(x);
    }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(s, s, p);
  }
  bool pending = false, first_step = false;
  unsigned pw = 0, granted = 0, free_at = ~0u;
  for (unsigned t = 0; t != steps; ++t) {
    if (t == free_at) {
      // RAU frees the restored warp's slot (it holds nothing in flight), so
      // the next restore can take it.
      Alloc f; f.warp = pw; f.slot = nc; f.op = kAllocFree;
      e.core.alloc(f);
    }
    if (!pending && e.core.warpOfSlot(nc) < 0 && r.restores != k && e.core.shareReg(0, 0) > 0 &&
        e.core.shareWait(0) > 0) {
      pw = 20 + r.restores;
      granted = (e.core.rrRename() + ns - 1) % ns;   // the last step's rotation, first in its split
      Alloc ra; ra.warp = pw; ra.slot = nc; ra.op = kAllocRestoreAlloc; ra.cta_slot = Env::ctaSlotOf(pw);
      ra.barrier_count = 16;
      e.core.alloc(ra);
      pending = first_step = true;
    }
    e.step();
    if (first_step) {
      // The restore's first cycle dropped the split; the rotation it leaves
      // is the one rename resumes with (held while the restore owns the ports).
      (e.core.rrRename() == granted ? r.resumed_first : r.resumed_other) += 1;
      first_step = false;
    }
    r.max_wait = std::max(r.max_wait, e.core.shareWait(0));
    bool mapped = false;
    for (const RatMap &m : e.log.back().maps) mapped = mapped || (m.direction == 1 && m.warp == pw);
    e.log.clear();
    if (pending && mapped) {
      Alloc ac; ac.warp = pw; ac.slot = nc; ac.op = kAllocRestoreActivate;
      e.core.alloc(ac);
      free_at = t + 2;
      pending = false;
      ++r.restores;
    }
  }
  r.stepbacks = e.core.counters["rename.restore_stepback"];
  for (const std::string &x : e.errors) {
    r.oi80 = r.oi80 || x.find("OI-80") != std::string::npos;
    r.errs.push_back(x);
  }
  return r;
}

// control: restore-stepback-lost (inject_no_rr_stepback), which must fail:
// rename resumes a restore with the rotation one past the dropped split's.
void testRestoreRotation(bool control = false) {
  g_test = control ? "restore rotation (control)" : "restore rotation";
  const unsigned k = 3, bound = ccv::kTier1Warps + 1;
  const RestoreRotRun r = restoreRotRun(control, k, 4, 600);
  if (getenv("OOE_RR_PROBE") || control)
    std::fprintf(stderr, "restore rotation%s: restores %u step-backs %llu resumed first %u other %u max wait %u (bound %u)\n",
                 control ? " (control)" : "", r.restores, r.stepbacks, r.resumed_first, r.resumed_other, r.max_wait, bound);
  if (control) {
    EXPECT(r.restores == k && (r.resumed_other != 0 || r.oi80), "restore-stepback-lost MISSED: %u of %u restores resumed first",
           r.resumed_first, r.restores);
    return;
  }
  EXPECT(r.restores == k, "%u of %u restores done", r.restores, k);
  EXPECT(r.stepbacks == k, "%llu step-backs for %u restores that each dropped an allowance", r.stepbacks, k);
  EXPECT(r.resumed_first == k && r.resumed_other == 0, "%u of %u restores resumed with the dropped split's rotation",
         r.resumed_first, k);
  EXPECT(r.max_wait <= bound, "slot 0's head waited %u, bound %u", r.max_wait, bound);
  for (const std::string &x : r.errs) EXPECT(false, "%s", x.c_str());
}

/// and every notice after it past the redirect's epoch, no errors.
bool dueEpoch(bool control) {
  const int at = dueEpochRun(false, -1).resolve_step;
  g_quiet = control;
  const DueEpochRun r = dueEpochRun(control, at);
  g_quiet = false;
  bool moved = !r.later.empty();
  for (int x : r.later) moved = moved && x != r.redirect_epoch;
  if (std::getenv("OOE_DUE_EPOCH_PROBE")) {
    std::printf("due-epoch probe control=%d resolve=%d redirect=%d taken=%llu errors=%zu notices:", control, at,
                r.redirect_epoch, (unsigned long long)r.taken, r.errors.size());
    for (int x : r.later) std::printf(" %d", x);
    std::printf("%s%s\n", r.errors.empty() ? "" : " first: ", r.errors.empty() ? "" : r.errors[0].c_str());
  }
  const bool ok = at >= 0 && r.redirect_epoch >= 0 && r.taken == 1 && moved && r.errors.empty();
  if (!control) {
    g_test = "due squash's epoch at a demotion (OA 460)";
    EXPECT(ok, "resolve step %d, redirect epoch %d, due_epoch_taken %llu, %zu notices, moved %d, %zu errors%s%s", at,
           r.redirect_epoch, (unsigned long long)r.taken, r.later.size(), moved, r.errors.size(),
           r.errors.empty() ? "" : ", first: ", r.errors.empty() ? "" : r.errors[0].c_str());
  }
  return ok;
}

void testDueEpoch() {
  dueEpoch(false);
  const bool held = dueEpoch(true);
  std::printf("  %-24s %s\n", "control due-epoch-lost", held ? "MISSED" : "caught");
  g_test = "due squash's epoch (control)";
  EXPECT(!held, "a demotion dropping a due squash's epoch advance must repeat the redirect's epoch");
}

void testSquash() {
  g_test = "squash";
  Config c = baseConfig();
  c.l1_spec = false;
  Env e(c, 7);
  e.keep_log = true;
  e.miss_extra = 60;               // memops outstanding across the squash
  std::vector<Op> p;
  Op s; s.k = kSetp; s.pdst = 1; s.nsrc = 2; p.push_back(s);
  Op ld; ld.k = kLoad; ld.dst = 2; ld.nsrc = 1; p.push_back(ld);
  Op b; b.k = kBranch; b.pguard = 1; b.taken = true; b.pred_taken = false; p.push_back(b);
  for (unsigned i = 0; i != 4; ++i) { Op a; a.k = kLane; a.dst = 3 + i; a.src[0] = 2; a.nsrc = 1; p.push_back(a); }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  e.finish();
  unsigned discards = 0, redirects = 0;
  for (const Outputs &o : e.log) {
    for (const Memop &m : o.memops) if (m.mem_op == 0xF) ++discards;
    for (const Redirect &r : o.redirects) if (!r.epoch_only) {
      ++redirects;
      EXPECT(r.target_pc == 0x1000 + 4 * 3 + 4 + 16, "target %llx", (unsigned long long)r.target_pc);
      EXPECT(r.epoch == 1, "epoch %u", r.epoch);
    }
    EXPECT(!(o.free_mask & 1), "a free for the mispredicted branch's checkpoint (A-58)");
  }
  EXPECT(redirects == 1, "%u redirects", redirects);
  EXPECT(e.core.counters["squash.entries"] > 0, "nothing was squashed");
  EXPECT(e.core.counters["branch.mispredict"] == 1, "mispredicts");
  // Wrong-path stores that reached MIU went with one bulk discard each squash.
  EXPECT(discards <= 1, "%u bulk discards", discards);
  EXPECT(e.core.freeGprs() + e.core.heldGprs(0) == c.phys_regs, "register leak");
}

/// cw_rename_gap (piece (h), OI-469): a slot renames no sooner than 3
/// cycles after its width table changes, since ccv_ooe carries the change
/// from ooe_rob_w through ooe_rat to ooe_rename's copy two cycles past what
/// rename_tb presents. Chwidths, each followed by a reader of its register,
/// on four warps hold it under cw_hold_lag 2; the control (cw_hold_lag 0)
/// lifts the hold at the retire, so the reader renames a cycle after the
/// width changed, and the assertion must name it.
void testCwRenameGap(bool base_only = false) {
  for (const bool control : {false, true}) {
    if (control && base_only) continue;
    g_test = control ? "width-rename gap (control)" : "width-rename gap";
    unsigned named = 0, other = 0, changes = 0, lo = ~0u;
    const int saved = g_fail;
    for (unsigned seed = 1; seed != 4; ++seed) {
      Config c = baseConfig();
      if (control) c.cw_hold_lag = 0;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.core.on_error = [&](const std::string &m) { (m.find("cw_rename_gap") != std::string::npos ? named : other)++; };
      for (unsigned i = 0; i != 4; ++i) {
        std::vector<Op> p;
        for (unsigned k = 0; k != 6; ++k) {
          Op w; w.k = kChw; w.dst = 1 + rng() % 14; w.chw = rng() % 3; p.push_back(w);
          Op d; d.k = kLane; d.dst = 1 + rng() % 14; d.src[0] = w.dst; d.nsrc = 1; p.push_back(d);
        }
        Op ex; ex.k = kExit; p.push_back(ex);
        e.launch(i, i, p);
      }
      e.finish(20000);
      // RAU frees each slot, its widths still set (rat_tb's cw-release-kept).
      for (unsigned i = 0; i != 4; ++i) { Alloc f; f.warp = i; f.slot = i; f.op = kAllocFree; e.core.alloc(f); }
      for (unsigned k = 0; k != 4; ++k) e.step();
      for (const auto &[g, n] : e.core.histograms["width.rename_gap"]) { changes += unsigned(n); lo = std::min(lo, unsigned(g)); }
      if (!control) EXPECT(e.core.counters["errors"] == 0, "errors");
    }
    if (control) {
      g_fail = saved;
      std::printf("  %-24s %s\n", "control cw-hold-0", named ? "caught" : "MISSED");
      std::printf("    (cw_hold_lag=0: %u named, min gap %u)\n", named, lo);
      EXPECT(named > 0, "a rename under 3 cycles after its width changed, unnamed");
      continue;
    }
    std::printf("  width-rename gap: %u changes read, min gap %u\n", changes, lo);
    EXPECT(changes > 0 && lo >= 3 && named == 0 && other == 0, "%u changes, min gap %u, %u named, %u other", changes, lo, named, other);
  }
}

/// sq_rename_gap (OA 636, re:OI-351): a slot renames no sooner than 2
/// cycles after its squash acts, since ooe_rob_w restores the RAT a cycle
/// after the squash (OA 633 (B)). Random mispredicting programs on four
/// warps hold it; the control (sq-gap-1) loses the squash's flush (its
/// queued uops stay and pass rename's epoch check) under the unregistered
/// go, so rename takes one a cycle after the act; the assertion must name it.
void testSqRenameGap() {
  for (const bool control : {false, true}) {
    g_test = control ? "squash-rename gap (control)" : "squash-rename gap";
    unsigned named = 0, other = 0, squashes = 0, lo = ~0u;
    const int saved = g_fail;
    const bool quiet = g_quiet;
    g_quiet = control;   // the lost flush breaks the run in other ways too
    for (unsigned seed = 1; seed != 4; ++seed) {
      Config c = baseConfig();
      c.inject_sq_keep_decq = control;
      // The registered go (go_static) holds a squashed slot two cycles on
      // its ROB room, which alone floors the gap at 3; the control turns it
      // off so the lost flush reaches rename at gap 1.
      if (control) c.go_static = false;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.core.on_error = [&](const std::string &m) { (m.find("sq_rename_gap") != std::string::npos ? named : other)++; };
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
      e.finish(20000);
      for (const auto &[g, n] : e.core.histograms["squash.rename_gap"]) { squashes += unsigned(n); lo = std::min(lo, unsigned(g)); }
      if (!control) EXPECT(e.core.counters["errors"] == 0, "errors");
    }
    g_quiet = quiet;
    if (control) {
      g_fail = saved;
      std::printf("  %-24s %s\n", "control sq-gap-1", named ? "caught" : "MISSED");
      std::printf("    (inject_sq_keep_decq, go_static=0: %u named, min gap %u)\n", named, lo);
      EXPECT(named > 0, "a rename under 2 cycles after its squash, unnamed");
      continue;
    }
    std::printf("  squash-rename gap: %u squashes, min gap %u\n", squashes, lo);
    EXPECT(squashes > 0 && lo >= 2, "%u squashes, min gap %u", squashes, lo);
  }
}

/// resolve_lag 1 under retire_lag 0 (OI-87): a branch completes and could
/// retire in that cycle, before its resolution acts a cycle later; its
/// squash would be lost and the wrong path retire. The branch waits at the
/// head until it has acted. Random programs on four warps, mispredicting;
/// the control lets the branch retire unresolved.
void testResolveLagRetire() {
  for (const bool control : {false, true}) {
    g_test = control ? "resolve-lag retire (control)" : "resolve-lag retire";
    const int saved = g_fail;
    const bool quiet = g_quiet;
    g_quiet = control;
    unsigned waited = 0, mispredicts = 0;
    for (unsigned seed = 1; seed != 4; ++seed) {
      Config c = baseConfig();
      c.retire_lag = 0;
      c.resolve_lag = 1;
      c.resolve_lag_ret_only = 0;   // every branch lags: these programs carry no rets
      c.inject_retire_unresolved = control;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 20;
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
      e.finish(20000);
      waited += unsigned(e.core.counters["retire.res_pend"]);
      mispredicts += unsigned(e.core.counters["branch.mispredict"]);
      if (!control) EXPECT(e.core.counters["errors"] == 0, "errors");
    }
    g_quiet = quiet;
    if (control) {
      const bool caught = g_fail != saved;
      g_fail = saved;
      std::printf("  %-24s %s\n", "control retire-unresolved", caught ? "caught" : "MISSED");
      EXPECT(caught, "a branch retired before its resolution acted, unnoticed");
      continue;
    }
    EXPECT(waited > 0, "no branch waited at the head for its resolution");
    EXPECT(mispredicts > 0, "no mispredicts");
  }
}

/// OA's rev 293: (b) with rets still at resolve_lag 1 (AR's lead is for
/// branches and calls only). A ret resolves a cycle after its done, a
/// branch in its done's cycle, so a branch done the cycle after a ret's
/// would resolve beside it on the ROB's one outcome path; ret_hold keeps
/// a branch or call off RCU the cycle after a ret is selected, and the core
/// checks no branch resolves beside a ret. Random programs with every third
/// branch a ret, some mispredicted, on four warps; the control drops the
/// hold, and the check must fire.
void testRetHold() {
  for (const bool control : {false, true}) {
    g_test = control ? "ret hold (control)" : "ret hold";
    const int saved = g_fail;
    const bool quiet = g_quiet;
    g_quiet = control;
    unsigned held = 0, rets = 0, errors = 0;
    for (unsigned seed = 1; seed != 4; ++seed) {
      Config c = baseConfig();
      c.resolve_lag = 1;
      c.resolve_lag_ret_only = 1;
      c.squash_act_lag = 1;
      c.ret_hold = 2;   // the default (OA's rev 320): a held win cancelled
      c.inject_no_ret_hold = control;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 20;
      for (unsigned i = 0; i != 4; ++i) {
        std::vector<Op> p = randomProgram(rng, 300, true);
        unsigned nb = 0;
        for (Op &o : p)
          if (o.k == kBranch && ++nb % 3 == 0) {
            o.ret = true;
            o.taken = true;
            o.pred_taken = rng() % 4 != 0;
            o.ret_to = 0x2468;
            ++rets;
          }
        e.launch(i, i, p);
      }
      e.finish(20000);
      held += unsigned(e.core.counters["issue.ret_hold_cancel"]);
      errors += unsigned(e.core.counters["errors"]);
      if (!control) EXPECT(e.core.counters["errors"] == 0, "errors");
    }
    g_quiet = quiet;
    if (control) {
      const bool caught = errors > 0;
      g_fail = saved;
      std::printf("  %-24s %s\n", "control no-ret-hold", caught ? "caught" : "MISSED");
      EXPECT(caught, "a branch resolved beside a ret, unnoticed without the hold");
      continue;
    }
    EXPECT(held > 0, "the hold never held a branch (%u rets)", rets);
  }
}

/// RA-17 (OA's revs 298-299): a migration's rows use R's PRF ports, one in
/// each cycle R holds no op (swap.r_ports), and select leaves R idle after
/// idle_r_k - 1 cycles running with R granted while one is in flight. Three
/// warps of RCU-only ops and collectives keep R busy every cycle it can be; warp 0's DRAM
/// miss demotes it, and parked warps restore. With K = 4 every migration
/// moves its 17 rows within 17 x 4 cycles and the check stays quiet; the
/// control drops the force, and the check must fire.
void testIdleR(bool controls = true, unsigned seeds = 3) {
  for (const bool control : {false, true}) {
    if (control && !controls) break;
    g_test = control ? "idle R (control)" : "idle R";
    const int saved = g_fail;
    const bool quiet = g_quiet;
    g_quiet = control;
    unsigned forced = 0, errors = 0, swaps = 0;
    uint64_t rows = 0, waits = 0;
    for (unsigned seed = 1; seed != seeds + 1; ++seed) {
      Config c = baseConfig();
      c.sectioned = true;
      c.decq = 13;
      c.idle_r_k = 4;
      c.inject_no_idle_r = control;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 10;
      e.swap.rau = true;
      e.swap.r_ports = true;
      e.swap.dram_pm = 40;
      e.replay_spread = 60;
      for (unsigned i = 0; i != 4; ++i) {
        std::vector<Op> p;
        if (i == 0) {
          p = randomProgram(rng, 200, true);
          for (Op &o : p)
            if (o.k == kLoad) { o.dram = true; o.fill = e.swap.dram_hi; break; }
        } else {
          // Warp 3's are collectives: R's one class (RA-29 (a)) runs the
          // count as RCU-only ops do.
          for (unsigned j = 0; j != 600; ++j) { Op o; o.k = i == 3 ? kColl : kRcuOp; o.dst = j % 16; p.push_back(o); }
          Op x; x.k = kExit; p.push_back(x);
        }
        e.launch(i, i, p);
      }
      for (unsigned i = 4; i != 8; ++i) e.park(i, randomProgram(rng, 200, true));
      if (control) { while (!e.done() && e.t < 20000) e.step(); }
      else e.finish(200000);
      forced += unsigned(e.core.counters["issue.idle_r"]);
      errors += unsigned(e.core.counters["errors"]);
      swaps += e.swaps;
      rows += e.xfer_rows;
      waits += e.xfer_waits;
      if (!control) {
        EXPECT(e.core.counters["errors"] == 0, "errors");
        EXPECT(e.xfers.empty(), "%zu migrations unfinished", e.xfers.size());
        EXPECT(e.xfer_max <= 17u * 4, "a migration took %llu cycles, over 17 x 4", (unsigned long long)e.xfer_max);
      }
    }
    g_quiet = quiet;
    if (control) {
      const bool caught = errors > 0;
      g_fail = saved;
      std::printf("  %-24s %s\n", "control no-idle-r", caught ? "caught" : "MISSED");
      EXPECT(caught, "R busy past K running beside a migration, unnoticed without the force");
      continue;
    }
    EXPECT(swaps > 0 && rows > 0, "%u swaps, %llu rows", swaps, (unsigned long long)rows);
    EXPECT(forced > 0 && waits > 0, "R never forced idle (%u) or never busy beside a row (%llu)", forced,
           (unsigned long long)waits);
    std::printf("      idle R (K 4): %u swaps, %llu rows, %llu row waits, %u forced idles\n", swaps,
                (unsigned long long)rows, (unsigned long long)waits, forced);
  }
}

/// RA-29 (a): RCU-only ops and warp-collectives are one issue class at R,
/// at most one a cycle (OA's rev 305; RA's confirmation). Two warps of
/// RCU-only ops and two of collectives, with lane work between, contend
/// for R every cycle; select must grant one of them a cycle, and the
/// check stays quiet. The control gives collectives R's own copy in the
/// pick (inject_split_r_class), so one goes beside an RCU-only op, and the
/// check must fire.
void testRClass(bool controls = true, unsigned seeds = 3) {
  for (const bool control : {false, true}) {
    if (control && !controls) break;
    g_test = control ? "R class (control)" : "R class";
    const int saved = g_fail;
    const bool quiet = g_quiet;
    g_quiet = control;
    unsigned errors = 0, pairs = 0;
    uint64_t coll = 0, rcu = 0, cycles = 0;
    for (unsigned seed = 1; seed != seeds + 1; ++seed) {
      Config c = baseConfig();
      c.sectioned = true;
      c.inject_split_r_class = control;
      std::mt19937 rng(seed);
      Env e(c, seed);
      for (unsigned i = 0; i != 4; ++i) {
        std::vector<Op> p;
        for (unsigned j = 0; j != 300; ++j) {
          Op o;
          o.k = rng() % 4 == 0 ? kLane : i < 2 ? kRcuOp : kColl;
          o.dst = j % 16;
          if (o.k == kLane || rng() % 3 == 0) { o.src[0] = (j + 15) % 16; o.nsrc = 1; }
          p.push_back(o);
        }
        Op x; x.k = kExit; p.push_back(x);
        e.launch(i, i, p);
        for (const Op &o : p) { if (o.k == kColl) ++coll; else if (o.k == kRcuOp) ++rcu; }
      }
      if (control) { while (!e.done() && e.t < 20000) e.step(); }
      else e.finish(100000);
      cycles += e.t;
      errors += unsigned(e.core.counters["errors"]);
      pairs += unsigned(e.core.counters["issue.r_class_pair"]);
      if (!control) EXPECT(e.core.counters["errors"] == 0, "errors");
    }
    g_quiet = quiet;
    if (control) {
      const bool caught = errors > 0 && pairs > 0;
      g_fail = saved;
      std::printf("  %-24s %s\n", "control split-r-class", caught ? "caught" : "MISSED");
      EXPECT(caught, "a collective beside an RCU-only op at R, unnoticed");
      continue;
    }
    EXPECT(pairs == 0, "%u cycles granted two of R's class", pairs);
    std::printf("      R class: %llu RCU-only ops, %llu collectives, %llu cycles, one a cycle\n",
                (unsigned long long)rcu, (unsigned long long)coll, (unsigned long long)cycles);
  }
}

/// RA-29 (e) (OA's rev 303): vote's and ballot's predicate source is
/// renamed into imm as pand's and por's are (TI-1), on the same path and
/// with the same dependency. Each warp sets predicates from lane compares
/// and votes and ballots on them at once, with pand/por among them; the
/// environment decodes each op's imm and holds both physical predicates
/// readable at its issue. The control drops the sources' dependency
/// (inject_pq_no_dep), so a vote issues before its setp lands, and the
/// check must fire.
void testPredSources(bool controls = true, unsigned seeds = 3) {
  for (const bool control : {false, true}) {
    if (control && !controls) break;
    g_test = control ? "pred sources (control)" : "pred sources";
    const int saved = g_fail;
    const bool quiet = g_quiet;
    g_quiet = control;
    unsigned votes = 0, ballots = 0;
    for (unsigned seed = 1; seed != seeds + 1; ++seed) {
      Config c = baseConfig();
      c.sectioned = true;
      c.inject_pq_no_dep = control;
      std::mt19937 rng(seed);
      auto r = [&](unsigned n) { return unsigned(rng() % n); };
      Env e(c, seed);
      for (unsigned i = 0; i != 2; ++i) {
        std::vector<Op> p;
        for (unsigned j = 0; j != 150; ++j) {
          Op s; s.k = kSetp; s.nsrc = 2; s.src[0] = r(16); s.src[1] = r(16); s.pdst = 1 + r(3); p.push_back(s);
          Op o;
          o.k = r(5) == 0 ? kPlogic : kColl;
          o.pq[0] = s.pdst | (r(2) << 2);      // the qualifier's negate bit
          o.pq[1] = r(4);
          if (o.k == kColl) (r(2) ? o.vote : o.ballot) = true;
          o.pdst = r(4);
          o.dst = r(16);
          p.push_back(o);
          // A lane op after each: a ballot's reader, or the work between.
          // (Denser predicate writes than this, a setp and a vote in every
          // two uops, reach a V-04 under fits_stale 6 that is not this
          // test's: raised as its own item.)
          Op l; l.k = kLane; l.nsrc = 1; l.src[0] = o.k == kColl && o.ballot ? o.dst : r(16); l.dst = r(16);
          p.push_back(l);
          votes += o.vote;
          ballots += o.ballot;
        }
        Op x; x.k = kExit; p.push_back(x);
        e.launch(i, i, p);
      }
      e.finish(100000);
    }
    g_quiet = quiet;
    if (control) {
      const bool caught = g_fail > saved;
      g_fail = saved;
      std::printf("  %-24s %s\n", "control pq-no-dep", caught ? "caught" : "MISSED");
      EXPECT(caught, "a vote issued before its predicate source, unnoticed");
      continue;
    }
    std::printf("      pred sources: %u votes, %u ballots, every source readable at issue\n", votes, ballots);
  }
}

/// The floors and the ceiling, which binds: two slots, a ceiling well under
/// the ROB. The ceiling is a term of the go (OI-73 (3), OA's rev 207): it
/// holds each warp at its ceiling, and the check after the go never fires.
/// The control drops the go's term, so a take passes the ceiling (V-04).
void testFloorCeiling() {
  for (const bool control : {false, true}) {
    g_test = control ? "floor-ceiling (control)" : "floor-ceiling";
    Config c = baseConfig();
    c.l1_spec = false;
    c.slots = 2;
    c.phys_regs = 64;
    c.ren_floor = 8;
    c.ren_ceil = 12;
    c.pred_regs = 16;
    c.pred_ren_floor = 2;
    c.pred_ren_ceil = 4;
    c.inject_no_ceil_term = control;
    const int saved = g_fail;
    const bool quiet = g_quiet;
    g_quiet = control;
    Env e(c, 3);
    std::vector<Op> p;
    for (unsigned i = 0; i != 60; ++i) { Op a; a.k = kLane; a.dst = i % 16; a.src[0] = (i + 15) % 16; a.nsrc = 1; p.push_back(a); }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.launch(1, 1, p);
    e.finish();
    g_quiet = quiet;
    if (control) {
      g_fail = saved;
      const bool caught = e.core.counters["errors"] > 0;
      std::printf("  %-24s %s\n", "control no-ceil-term", caught ? "caught" : "MISSED");
      EXPECT(caught, "a take past the ceiling went unnoticed without the go's term");
      continue;
    }
    EXPECT(e.core.counters["stall.ceiling.gpr"] > 0, "the go's ceiling term never held a warp");
    EXPECT(e.core.counters["stall.gpr_ceiling"] == 0, "the check after the go refused %llu takes",
           (unsigned long long)e.core.counters["stall.gpr_ceiling"]);
    EXPECT(e.core.counters["errors"] == 0, "errors");
  }
}

/// The ceiling at the RTL's size (four slots, the parameters' pools), so
/// the go's benches see it bind (OI-73 (3)): one warp alone runs long
/// enough to reach a small ceiling, which holds it there.
void testCeilingGo() {
  g_test = "ceiling-go";
  Config c = baseConfig();
  c.l1_spec = false;
  c.ren_floor = 4;
  c.ren_ceil = 8;
  Env e(c);
  std::vector<Op> p;
  for (unsigned i = 0; i != 60; ++i) { Op a; a.k = kLane; a.dst = i % 16; a.src[0] = (i + 15) % 16; a.nsrc = 1; p.push_back(a); }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  e.finish();
  EXPECT(e.core.counters["stall.ceiling.gpr"] > 0, "the go's ceiling term never held the warp");
  EXPECT(e.core.counters["stall.gpr_ceiling"] == 0, "the check after the go refused a take");
  EXPECT(e.core.counters["errors"] == 0, "errors");
}

/// ooe_decrx's double advance (DI-81, OA 428 (2)): a mispredict's redirect
/// and a demotion's epoch notice on one slot in one cycle. The random tests
/// meet it only by chance, which OA 519's MLC threshold of 75 removed, so
/// the demote is swept across the branch's resolution until they coincide.
/// The model's epoch takes one advance (decrx_tb's no-double controls).
void testRxDouble() {
  g_test = "redirect and epoch notice together";
  unsigned doubles = 0;
  for (unsigned d = 8; d != 90 && !doubles; ++d) {   // after the launch settles
    Config c = baseConfig();
    c.l1_spec = false;
    Env e(c, 7);
    e.keep_log = true;
    e.miss_extra = 60;
    std::vector<Op> p;
    Op s; s.k = kSetp; s.pdst = 1; s.nsrc = 2; p.push_back(s);
    Op b; b.k = kBranch; b.pguard = 1; b.taken = true; b.pred_taken = false; p.push_back(b);
    for (unsigned i = 0; i != 4; ++i) { Op a; a.k = kLane; a.dst = 3 + i; a.nsrc = 1; p.push_back(a); }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    for (unsigned k = 0; k != d; ++k) e.step();
    e.core.demote(0);
    // As the environment's own demote: FET parks the warp at the notice.
    e.warpOf(0)->demoting = true;
    e.warpOf(0)->rewind_pc = 0;
    for (unsigned k = 0; k != 120; ++k) {
      e.step();
      const Core::RxLog &l = e.core.rxLog();
      for (unsigned a : l.adv)
        for (unsigned n : l.adn) doubles += a == n;
    }
    for (const std::string &x : e.errors) EXPECT(false, "%s (demote at %u)", x.c_str(), d);
  }
  EXPECT(doubles, "no demote time put a notice beside a redirect");
}

void testDemote() {
  g_test = "demote";
  Config c = baseConfig();
  c.l1_spec = false;
  Env e(c);
  e.keep_log = true;
  e.miss_extra = 40;
  std::vector<Op> p;
  for (unsigned i = 0; i != 6; ++i) { Op a; a.k = kLane; a.dst = i; a.nsrc = 1; p.push_back(a); }
  Op ld; ld.k = kLoad; ld.dst = 7; ld.nsrc = 1; p.push_back(ld);
  for (unsigned i = 0; i != 10; ++i) { Op a; a.k = kLane; a.dst = 8; a.src[0] = 7; a.nsrc = 1; p.push_back(a); }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  for (unsigned k = 0; k != 25; ++k) e.step();
  e.core.demote(0);
  uint64_t notice = 0, map_at = 0, drained_at = 0;
  RatMap map{};
  for (unsigned k = 0; k != 200; ++k) {
    e.step();
    const Outputs &o = e.log.back();
    for (const Redirect &r : o.redirects) if (r.epoch_only) notice = e.t - 1;
    for (const RatMap &m : o.maps) { map_at = e.t - 1; map = m; }
    for (const Drained &d : o.drained) {
      drained_at = e.t - 1;
      EXPECT(d.resume_pc >= 0x1000, "resume pc %llx", (unsigned long long)d.resume_pc);
    }
  }
  EXPECT(notice, "no epoch notice (A-74)");
  EXPECT(map_at && map.direction == 0, "no demotion map");
  EXPECT(drained_at > map_at && drained_at >= notice + c.redirect_lat, "drained at %llu, notice %llu, map %llu (V-26, V-57)",
         (unsigned long long)drained_at, (unsigned long long)notice, (unsigned long long)map_at);
  // Registers stay held until RAU frees the slot after migration (V-27).
  const size_t held = e.core.heldGprs(0);
  EXPECT(held > 0, "registers freed before migration");
  Alloc f; f.warp = 0; f.slot = 0; f.op = kAllocFree;
  e.core.alloc(f);
  e.step();
  EXPECT(e.core.freeGprs() == c.phys_regs, "free list %zu after the free", e.core.freeGprs());
  // Restore into the same slot: allocate, map direction 1, activate.
  Alloc ra; ra.warp = 0; ra.slot = 0; ra.op = kAllocRestoreAlloc; ra.cta_slot = Env::ctaSlotOf(0);
  e.core.alloc(ra);
  bool map1 = false;
  for (unsigned k = 0; k != 10 && !map1; ++k) {
    e.step();
    for (const RatMap &m : e.log.back().maps) map1 = m.direction == 1 && m.gpr[0] != c.phys_zero;
  }
  EXPECT(map1, "no restore map");
  EXPECT(e.core.heldGprs(0) == 16, "restore allocated %u", e.core.heldGprs(0));
  for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
}

/// TI-25 (AR's rev 112) (2): a demote that lands after the warp's exit
/// retired is refused. Exactly one drained, refused = 1, and nothing
/// moves: no squash, no map, no epoch notice or rewind beat; exited
/// follows. The control demotes it anyway. Returns whether the checks held.
bool demoteRefused(bool control) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.inject_no_refuse = control;
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  for (unsigned i = 0; i != 4; ++i) { Op a; a.k = kLane; a.dst = 4 + i; a.nsrc = 1; p.push_back(a); }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  for (unsigned k = 0; k != 200 && !e.warpOf(0)->exited; ++k) e.step();
  const size_t from = e.log.size();
  e.core.demote(0);
  for (unsigned k = 0; k != 40; ++k) e.step();
  unsigned drained = 0, refused = 0, maps = 0, notices = 0, exited = 0;
  for (size_t i = 0; i != e.log.size(); ++i) {
    const Outputs &o = e.log[i];
    for (const Status &st : o.status) exited += st.exited;
    if (i < from) continue;
    for (const Drained &d : o.drained) { ++drained; refused += d.refused; }
    maps += unsigned(o.maps.size());
    for (const Redirect &r : o.redirects) notices += r.epoch_only;
  }
  const bool ok = e.warpOf(0)->exited && drained == 1 && refused == 1 && maps == 0 && notices == 0 && exited == 1 &&
                  e.errors.empty();
  if (!control) {
    g_test = "demote refused";
    EXPECT(e.warpOf(0)->exited, "the exit did not retire");
    EXPECT(drained == 1 && refused == 1, "%u drained, %u refused", drained, refused);
    EXPECT(maps == 0 && notices == 0, "a refused demote sent %u maps and %u notices", maps, notices);
    EXPECT(exited == 1, "exited sent %u times", exited);
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  return ok;
}

void testDemoteRefused() {
  demoteRefused(false);
  const bool held = demoteRefused(true);
  std::printf("  %-24s %s\n", "control no-refuse", held ? "MISSED" : "caught");
  g_test = "demote refused (control)";
  EXPECT(!held, "demoting an exited warp should break the refused checks");
}

/// TI-25 (1): the parked layout. A sectioned warp holds narrow registers
/// at positions other than 0 and a committed width from chwidth; after a
/// demotion and a restore into another slot, each register has its own
/// row (16 distinct rows) at its parked position and width, and the
/// committed width table came back. The control restores at 32 bits,
/// position 0, and loses the table.
bool parkedLayout(bool control, unsigned settle = 0) {
  Config c = baseConfig();
  c.sectioned = true;
  c.place = 0;
  c.l1_spec = false;
  c.inject_park_layout_lost = control;
  Env e(c);
  e.keep_log = true;
  e.miss_extra = 300;
  std::vector<Op> p;
  Op a; a.k = kLane; a.dst = 4; a.w = 1; p.push_back(a);                              // 16-bit, sections 2-3
  Op b; b.k = kLane; b.dst = 5; b.w = 2; b.src[0] = 4; b.nsrc = 1; p.push_back(b);    // 8-bit, follows R4 to 2
  Op d; d.k = kLane; d.dst = 6; d.w = 2; p.push_back(d);                              // 8-bit, slot 1's home
  Op w; w.k = kChw; w.dst = 7; w.chw = 3; p.push_back(w);
  Op ld; ld.k = kLoad; ld.dst = 8; ld.nsrc = 1; p.push_back(ld);
  Op u; u.k = kLane; u.dst = 9; u.src[0] = 8; u.nsrc = 1; p.push_back(u);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(5, 1, p);
  for (unsigned k = 0; k != 200 && e.warpOf(5)->retired.size() < 4; ++k) e.step();
  // settle (the rename bench's): steps more before the demote, the warp's
  // heads renamed and its load still missing, so the walk drops none.
  for (unsigned k = 0; k != settle; ++k) e.step();
  e.core.demote(5);
  bool drained = false;
  for (unsigned k = 0; k != 600 && !drained; ++k) {
    e.step();
    for (const Drained &x : e.log.back().drained) drained = drained || (x.warp == 5 && !x.refused);
  }
  const auto before = e.core.committedGprs(1);
  unsigned moved = 0;
  for (unsigned r = 0; r != kArchGprs; ++r) moved += e.core.namePos(before[r]) != 0;
  Alloc f; f.warp = 5; f.slot = 1; f.op = kAllocFree;
  e.core.alloc(f);
  e.step();
  Alloc ra; ra.warp = 5; ra.slot = 3; ra.op = kAllocRestoreAlloc; ra.cta_slot = Env::ctaSlotOf(5);
  e.core.alloc(ra);
  bool map1 = false;
  for (unsigned k = 0; k != 20 && !map1; ++k) {
    e.step();
    for (const RatMap &m : e.log.back().maps) map1 = map1 || m.direction == 1;
  }
  const auto after = e.core.committedGprs(3);
  std::set<unsigned> rows;
  unsigned same = 0;
  for (unsigned r = 0; r != kArchGprs; ++r) {
    rows.insert(e.core.nameRow(after[r]));
    const bool z = e.core.isZeroName(before[r]);
    same += z ? e.core.nameWidth(after[r]) == e.core.slotWidth(3, r) && e.core.namePos(after[r]) == 0
              : e.core.nameWidth(after[r]) == e.core.nameWidth(before[r]) &&
                    e.core.namePos(after[r]) == e.core.namePos(before[r]);
  }
  const bool ok = drained && map1 && moved >= 2 && rows.size() == kArchGprs && same == kArchGprs &&
                  e.core.slotWidth(3, 7) == 3 && e.errors.empty();
  if (!control) {
    g_test = "parked layout";
    EXPECT(drained && map1, "drained %d, restore map %d", drained, map1);
    EXPECT(moved >= 2, "only %u registers off position 0: the test shows nothing", moved);
    EXPECT(rows.size() == kArchGprs, "the restore shares rows: %zu for 16 registers", rows.size());
    EXPECT(same == kArchGprs, "%u of 16 registers came back at their position and width", same);
    EXPECT(e.core.slotWidth(3, 7) == 3, "R7's committed width came back %u", e.core.slotWidth(3, 7));
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  return ok;
}

/// OA 705 (2): a slot released between its restore-allocate and its first
/// lane leaves nothing behind: no restore registers, no map to RCU, and the
/// slot restores again cleanly. The warp parks, its slot is freed, it is
/// restored into slot 3 and killed (slot 3 freed) `gap` cycles later, then
/// restored into slot 3 again. Run by the rename bench (restore_lag 3, so a
/// gap of 1 lands in the lag).
bool restoreCancel(unsigned gap = 1) {
  g_test = "restore cancelled in its lag";
  Config c = baseConfig();
  c.l1_spec = false;
  Env e(c);
  e.keep_log = true;
  e.miss_extra = 300;   // the load still missing at the demote
  std::vector<Op> p;
  Op a; a.k = kLane; a.dst = 4; p.push_back(a);
  Op ld; ld.k = kLoad; ld.dst = 8; ld.nsrc = 1; p.push_back(ld);
  Op u; u.k = kLane; u.dst = 9; u.src[0] = 8; u.nsrc = 1; p.push_back(u);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(5, 1, p);
  for (unsigned k = 0; k != 200 && e.warpOf(5)->retired.size() < 1; ++k) e.step();
  for (unsigned k = 0; k != 40; ++k) e.step();
  e.core.demote(5);
  bool drained = false;
  for (unsigned k = 0; k != 600 && !drained; ++k) {
    e.step();
    for (const Drained &x : e.log.back().drained) drained = drained || (x.warp == 5 && !x.refused);
  }
  Alloc f; f.warp = 5; f.slot = 1; f.op = kAllocFree;
  e.core.alloc(f);
  e.step();
  Alloc ra; ra.warp = 5; ra.slot = 3; ra.op = kAllocRestoreAlloc; ra.cta_slot = Env::ctaSlotOf(5);
  e.core.alloc(ra);
  for (unsigned k = 0; k != gap; ++k) e.step();
  Alloc k3; k3.warp = 5; k3.slot = 3; k3.op = kAllocFree;
  e.core.alloc(k3);
  bool map_after = false;
  for (unsigned k = 0; k != 30; ++k) {
    e.step();
    for (const RatMap &m : e.log.back().maps) map_after = map_after || m.direction == 1;
  }
  e.core.alloc(ra);
  bool map2 = false;
  for (unsigned k = 0; k != 30 && !map2; ++k) {
    e.step();
    for (const RatMap &m : e.log.back().maps) map2 = map2 || m.direction == 1;
  }
  EXPECT(drained, "the warp never drained");
  EXPECT(!map_after, "a restore released in its lag still sent its map");
  EXPECT(map2, "the slot's next restore sent no map");
  for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  return drained && !map_after && map2 && e.errors.empty();
}

/// OA 709 (A)(2): a restore's first bind against the frees its decision
/// counted. The warp parks from slot 1 and slot 1 is freed. Warp 6 runs in
/// slot 3, writes all 16 registers and exits; slot 3's free and the parked
/// warp's restore-allocate into slot 3 then go in the same cycle (RAU's,
/// OI-428), so the decision counts warp 6's 16 registers still in flight.
/// No floor and no ceiling over the 16, in a pool of 4 x 16: the restore's
/// need is exactly every register, warp 6's included. Returns the checks
/// that fired: the decision's (bit 0), the first bind's (bit 1), any other
/// error (bit 2), no map sent (bit 3); waits, the first bind's.
unsigned restoreTight(unsigned lag, bool control, unsigned &waits) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.ren_floor = 0;
  c.ren_ceil = 0;
  c.phys_regs = c.slots * kArchGprs;
  c.restore_lag = lag;
  c.inject_restore_count_extra = control;
  Env e(c);
  e.keep_log = true;
  e.miss_extra = 300;
  std::vector<Op> p;
  Op a; a.k = kLane; a.dst = 4; p.push_back(a);
  Op ld; ld.k = kLoad; ld.dst = 8; ld.nsrc = 1; p.push_back(ld);
  Op u; u.k = kLane; u.dst = 9; u.src[0] = 8; u.nsrc = 1; p.push_back(u);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(5, 1, p);
  for (unsigned k = 0; k != 200 && e.warpOf(5)->retired.size() < 1; ++k) e.step();
  for (unsigned k = 0; k != 40; ++k) e.step();
  e.core.demote(5);
  bool drained = false;
  for (unsigned k = 0; k != 600 && !drained; ++k) {
    e.step();
    for (const Drained &x : e.log.back().drained) drained = drained || (x.warp == 5 && !x.refused);
  }
  if (!drained) return 16;
  Alloc f; f.warp = 5; f.slot = 1; f.op = kAllocFree;
  e.core.alloc(f);
  e.step();
  std::vector<Op> q;
  for (unsigned r = 0; r != kArchGprs; ++r) { Op w; w.k = kLane; w.dst = r; q.push_back(w); }
  q.push_back(ex);
  e.launch(6, 3, q);
  for (unsigned k = 0; k != 400 && e.warpOf(6)->retired.size() < q.size(); ++k) e.step();
  for (unsigned k = 0; k != 20; ++k) e.step();
  if (e.core.heldGprs(3) != kArchGprs) return 32;
  Alloc f3; f3.warp = 6; f3.slot = 3; f3.op = kAllocFree;
  e.core.alloc(f3);
  Alloc ra; ra.warp = 5; ra.slot = 3; ra.op = kAllocRestoreAlloc; ra.cta_slot = Env::ctaSlotOf(5);
  e.core.alloc(ra);
  bool map = false;
  for (unsigned k = 0; k != 30; ++k) {
    e.step();
    for (const RatMap &m : e.log.back().maps) map = map || m.direction == 1;
  }
  waits = unsigned(e.core.counters["restore.first_bind_wait"]);
  unsigned r = map ? 0u : 8u;
  for (const std::string &x : e.errors)
    r |= x.find("finds its reservation short") != std::string::npos ? 1u
       : x.find("fewer allocatable names than its need") != std::string::npos ? 2u : 4u;
  return r;
}

/// At lag 0 the first bind meets warp 6's registers in flight: it waits a
/// cycle and binds clean. At lag 3 they landed: no wait. The control
/// (restore-count-extra) counts them at the bind, so it binds at once, one
/// free (and more) too many, and the first bind's check must fire.
bool restoreFirstBind() {
  g_test = "restore first bind (OA 709 (A)(2))";
  unsigned w0 = 0, w3 = 0, wc = 0;
  const unsigned r0 = restoreTight(0, false, w0), r3 = restoreTight(3, false, w3), rc = restoreTight(0, true, wc);
  EXPECT(r0 == 0u && w0 == 1u, "lag 0: checks %u, waits %u (want 0, 1)", r0, w0);
  EXPECT(r3 == 0u && w3 == 0u, "lag 3: checks %u, waits %u (want 0, 0)", r3, w3);
  std::printf("  %-24s %s\n", "control restore-count-extra", (rc & 2u) ? "caught" : "MISSED");
  EXPECT(rc & 2u, "counting the frees in flight at the first bind should fire its check (checks %u, waits %u)", rc, wc);
  return r0 == 0u && w0 == 1u && r3 == 0u && w3 == 0u && (rc & 2u);
}

/// OA's rev 166: a destination's width is its committed width, read from
/// the table at rename, not DEC's (no channel carries one). A warp whose
/// table says 32 bits writes R4 and R5 with a test's narrow hint, then
/// demotes: its names are 32 bits wide, and the park's assertion (each
/// committed name at its committed width) holds. The control takes the
/// hint's width, and the assertion must fire.
bool widthFromTable(bool control) {
  Config c = baseConfig();
  c.sectioned = true;
  c.l1_spec = false;
  c.inject_width_from_dec = control;
  Env e(c);
  e.keep_log = true;
  e.miss_extra = 300;
  std::vector<Op> p;
  Op a; a.k = kLane; a.dst = 4; a.w = 1; p.push_back(a);
  Op b; b.k = kLane; b.dst = 5; b.w = 2; p.push_back(b);
  Op ld; ld.k = kLoad; ld.dst = 8; ld.nsrc = 1; p.push_back(ld);
  Op u; u.k = kLane; u.dst = 9; u.src[0] = 8; u.nsrc = 1; p.push_back(u);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(5, 1, p);
  e.preset_cw.clear();                       // the table stays at 32 bits
  for (unsigned k = 0; k != 200 && e.warpOf(5)->retired.size() < 2; ++k) e.step();
  e.core.demote(5);
  for (unsigned k = 0; k != 600; ++k) e.step();
  const auto names = e.core.committedGprs(1);
  const bool wide = e.core.nameWidth(names[4]) == 0 && e.core.nameWidth(names[5]) == 0;
  const bool ok = wide && e.errors.empty();
  if (!control) {
    g_test = "width from the committed table";
    EXPECT(wide, "R4 and R5 renamed at widths %u and %u, the table's 0", e.core.nameWidth(names[4]),
           e.core.nameWidth(names[5]));
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  return ok;
}

void testWidthFromTable() {
  widthFromTable(false);
  const bool held = widthFromTable(true);
  std::printf("  %-24s %s\n", "control width-from-dec", held ? "MISSED" : "caught");
  g_test = "width from the committed table (control)";
  EXPECT(!held, "renaming at DEC's width should break the committed-width assertion");
}

/// OA 585 (1), (2), (4): the MLC trigger alone reports a head stall. With
/// the threshold at 100 and a head load out some 600 cycles, the first
/// stalled report comes past 100 with mlc_miss_seen and memops_out 1, none
/// before it, and it is re-reported every 100 cycles while the same head
/// stays stalled. Controls: `legacy`, the old fallback report at 50 (it
/// reports before the MLC trigger, without the miss); `norearm`, one
/// report per head.
bool mlcTrigger(bool legacy, bool norearm) {
  Config c = baseConfig();
  c.demote_mlc_miss = 100;
  if (legacy) c.demote_fallback = 50;
  c.inject_mlc_no_rearm = norearm;
  Env e(c);
  e.keep_log = true;
  e.miss_pct = 100;
  e.miss_add = 450;
  e.miss_extra = 20;
  std::vector<Op> p;
  Op ld; ld.k = kLoad; ld.dst = 8; ld.nsrc = 1; p.push_back(ld);
  Op u; u.k = kLane; u.dst = 9; u.src[0] = 8; u.nsrc = 1; p.push_back(u);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  std::vector<uint64_t> at;
  bool early = false, no_mlc = false, bad_mo = false, mo_off_trigger = false;
  for (unsigned k = 0; k != 700; ++k) {
    e.step();
    for (const Status &st : e.log.back().status) {
      if (!st.stalled) { mo_off_trigger = mo_off_trigger || st.memops_out; continue; }
      if (!st.mlc_miss_seen) { no_mlc = true; mo_off_trigger = mo_off_trigger || st.memops_out; continue; }
      at.push_back(e.t);
      bad_mo = bad_mo || st.memops_out != 1;
    }
  }
  bool spaced = at.size() >= 3;
  for (size_t i = 1; i < at.size(); ++i) spaced = spaced && at[i] - at[i - 1] == c.demote_mlc_miss;
  early = !at.empty() && at[0] < 100;
  const bool ok = !at.empty() && !early && !no_mlc && !bad_mo && !mo_off_trigger && spaced;
  if (!legacy && !norearm) {
    g_test = "MLC trigger alone, re-armed per period";
    EXPECT(!at.empty() && !early, "first MLC report at %llu: want past 100",
           at.empty() ? 0ull : (unsigned long long)at[0]);
    EXPECT(!no_mlc, "a stalled report without mlc_miss_seen: the fallback report is gone (OA 585 (1))");
    EXPECT(!bad_mo && !mo_off_trigger, "memops_out: 1 on each MLC report, 0 on every other (OA 585 (4))");
    EXPECT(spaced, "%zu MLC reports, want 3 or more, %u apart", at.size(), c.demote_mlc_miss);
  }
  for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  return ok;
}

void testMlcTrigger() {
  mlcTrigger(false, false);
  const bool fb = mlcTrigger(true, false), nr = mlcTrigger(false, true);
  std::printf("  %-24s %s\n", "control fallback-report", fb ? "MISSED" : "caught");
  std::printf("  %-24s %s\n", "control mlc-no-rearm", nr ? "MISSED" : "caught");
  g_test = "MLC trigger (controls)";
  EXPECT(!fb, "the legacy fallback report should break the MLC-only check");
  EXPECT(!nr, "one report per head should break the re-arm check");
}

/// OA 585 (16): retired_since_restore counts instructions, each at its
/// last uop's retire; a launched warp's starts saturated, a restored
/// warp's at 0. A restored warp retires four lane instructions, one of
/// them cracked in two uops, then a load that misses past the MLC
/// threshold: the trigger's report says 4. A launched warp's says the
/// max. Controls: `uops`, uops counted (5); `launch0`, a launch from 0.
bool retCount(bool uops, bool launch0) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.demote_mlc_miss = 60;
  c.inject_count_uops = uops;
  c.inject_launch_count_zero = launch0;
  Env e(c);
  e.keep_log = true;
  e.miss_pct = 100;
  e.miss_add = 200;
  e.miss_extra = 10;
  std::vector<Op> p;
  for (unsigned i = 0; i != 5; ++i) {
    Op a; a.k = kLane; a.dst = 4 + i; a.nsrc = 1;
    a.more = i == 1;              // ops 1 and 2: one instruction's two uops
    p.push_back(a);
  }
  Op ld; ld.k = kLoad; ld.dst = 12; ld.nsrc = 1; p.push_back(ld);
  Op u; u.k = kLane; u.dst = 13; u.src[0] = 12; u.nsrc = 1; p.push_back(u);
  Op ex; ex.k = kExit; p.push_back(ex);
  // Warp 0 is restored into slot 0, then runs it.
  {
    Env::Warp x;
    x.id = 0; x.slot = 0; x.prog = p;
    e.markExits(x.prog);
    x.cta_slot = Env::ctaSlotOf(0);
    x.restoring = true;
    e.w.push_back(x);
    e.slot_owner[0] = 0;
  }
  for (unsigned k = 0; k != 6; ++k) e.step();   // as testRestore: the restore lands on a running core
  Alloc ra; ra.warp = 0; ra.slot = 0; ra.op = kAllocRestoreAlloc; ra.cta_slot = Env::ctaSlotOf(0);
  e.core.alloc(ra);
  bool mapped = false;
  for (unsigned k = 0; k != 30 && !mapped; ++k) {
    e.step();
    for (const RatMap &m : e.log.back().maps) mapped = mapped || m.direction == 1;
  }
  Alloc act; act.warp = 0; act.slot = 0; act.op = kAllocRestoreActivate;
  e.core.alloc(act);
  e.warpOf(0)->restoring = false;
  // Warp 1 launches in slot 1 with the same program, once the restore is done.
  e.launch(1, 1, p);
  int got0 = -1, got1 = -1;
  for (unsigned k = 0; k != 400; ++k) {
    e.step();
    for (const Status &st : e.log.back().status)
      if (st.stalled && st.mlc_miss_seen) (st.warp == 0 ? got0 : got1) = int(st.retired_since_restore);
  }
  const int max = (1 << ccv::kWRetiredCnt) - 1;
  const bool ok = mapped && got0 == 4 && got1 == max;
  if (!uops && !launch0) {
    g_test = "instructions retired since restore";
    EXPECT(mapped, "no restore map");
    EXPECT(got0 == 4, "the restored warp's trigger says %d retired: want 4 instructions (5 uops)", got0);
    EXPECT(got1 == max, "the launched warp's trigger says %d: want %d, saturated at launch", got1, max);
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  return ok;
}

void testRetCount() {
  retCount(false, false);
  const bool cu = retCount(true, false), lz = retCount(false, true);
  std::printf("  %-24s %s\n", "control count-uops", cu ? "MISSED" : "caught");
  std::printf("  %-24s %s\n", "control launch-count-zero", lz ? "MISSED" : "caught");
  g_test = "instructions retired since restore (controls)";
  EXPECT(!cu, "counting uops should break the instruction count");
  EXPECT(!lz, "a launch counted from 0 should break the saturated count");
}

/// OA 475: the MLC trigger's split. A head load out past the threshold
/// fires the trigger; its completion's mlc_miss sorts it into a true miss or
/// a false demotion (a hit held past the threshold). With l1_spec, the
/// harness's L1 miss completes as an MLC hit; without, as an MLC miss. The
/// control counts every completion a true miss.
bool mlcSplit(bool mlc_hit, bool control) {
  Config c = baseConfig();
  c.l1_spec = mlc_hit;
  c.demote_mlc_miss = 50;
  c.inject_mlc_split_all_miss = control;
  Env e(c);
  e.miss_pct = 100;
  e.miss_add = 80;               // every load out past the threshold
  e.miss_extra = 20;
  std::vector<Op> p;
  Op ld; ld.k = kLoad; ld.dst = 8; ld.nsrc = 1; p.push_back(ld);
  Op u; u.k = kLane; u.dst = 9; u.src[0] = 8; u.nsrc = 1; p.push_back(u);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  for (unsigned k = 0; k != 600; ++k) e.step();
  auto &n = e.core.counters;
  const uint64_t trig = n["demote_trigger.mlc_miss"], tm = n["demote_trigger.mlc_miss.true_miss"],
                 fh = n["demote_trigger.mlc_miss.false_hit"];
  const bool ok = trig == 1 && tm + fh == trig && (mlc_hit ? fh == 1 : tm == 1);
  if (!control) {
    g_test = mlc_hit ? "MLC trigger split: false demotion" : "MLC trigger split: true miss";
    EXPECT(ok, "trigger %llu, true_miss %llu, false_hit %llu", (unsigned long long)trig,
           (unsigned long long)tm, (unsigned long long)fh);
  }
  return ok;
}

void testMlcSplit() {
  mlcSplit(false, false);
  mlcSplit(true, false);
  const bool held = mlcSplit(true, true);
  std::printf("  %-24s %s\n", "control mlc-split-all-miss", held ? "MISSED" : "caught");
  g_test = "MLC trigger split (control)";
  EXPECT(!held, "a hit held past the threshold must count as a false demotion");
}

/// pc_kept (AR 408, OA 469/470): a warp demoted before anything of it
/// retires drains with pc_kept, and the PC it would send is RAU's (its first
/// uop's); one demoted after a retirement does not. The control
/// (pc-kept-lost) loses the retirement's set of rsa, so the second drains
/// with pc_kept and its PC moved on, which the drain's check catches.
/// restored: the warp is restored into its slot (TI-786 (2)), its drain
/// counted as drained.pc_kept_restore, the PC RAU's record's.
bool pcKept(bool retire_first, bool control, bool restored = false) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.inject_pc_kept_lost = control;
  Env e(c);
  e.keep_log = true;
  e.miss_add = 300;              // the load holds the head
  std::vector<Op> p;
  if (retire_first)
    for (unsigned i = 0; i != 2; ++i) { Op a; a.k = kLane; a.dst = 4 + i; a.nsrc = 1; p.push_back(a); }
  Op ld; ld.k = kLoad; ld.dst = 8; ld.nsrc = 1; p.push_back(ld);
  Op u; u.k = kLane; u.dst = 9; u.src[0] = 8; u.nsrc = 1; p.push_back(u);
  Op ex; ex.k = kExit; p.push_back(ex);
  if (restored) {
    // As retCount: warp 0 restored into slot 0, mapped, then activated.
    Env::Warp x;
    x.id = 0; x.slot = 0; x.prog = p;
    e.markExits(x.prog);
    x.cta_slot = Env::ctaSlotOf(0);
    x.restoring = true;
    e.w.push_back(x);
    e.slot_owner[0] = 0;
    for (unsigned k = 0; k != 6; ++k) e.step();
    Alloc ra; ra.warp = 0; ra.slot = 0; ra.op = kAllocRestoreAlloc; ra.cta_slot = Env::ctaSlotOf(0);
    e.core.alloc(ra);
    bool mapped = false;
    for (unsigned k = 0; k != 30 && !mapped; ++k) {
      e.step();
      for (const RatMap &m : e.log.back().maps) mapped = mapped || m.direction == 1;
    }
    Alloc act; act.warp = 0; act.slot = 0; act.op = kAllocRestoreActivate;
    e.core.alloc(act);
    e.warpOf(0)->restoring = false;
  } else {
    e.launch(0, 0, p);
  }
  for (unsigned k = 0; k != 60; ++k) e.step();
  const size_t from = e.log.size();
  e.core.demote(0);
  for (unsigned k = 0; k != 60; ++k) e.step();
  unsigned drained = 0, kept = 0;
  for (size_t i = from; i != e.log.size(); ++i)
    for (const Drained &d : e.log[i].drained) { ++drained; kept += d.pc_kept; }
  const uint64_t bin = e.core.counters[restored ? "drained.pc_kept_restore" : "drained.pc_kept_launch"];
  const bool ok = drained == 1 && kept == (retire_first ? 0u : 1u) && bin == kept && e.errors.empty();
  if (!control) {
    g_test = retire_first ? (restored ? "pc_kept: restored, retired before the demote" : "pc_kept: retired before the demote")
                          : (restored ? "pc_kept: restored, nothing retired" : "pc_kept: nothing retired");
    EXPECT(ok, "%u drained, %u with pc_kept, bin %llu, %zu errors%s%s", drained, kept, (unsigned long long)bin,
           e.errors.size(), e.errors.empty() ? "" : ", first: ", e.errors.empty() ? "" : e.errors[0].c_str());
  }
  return ok;
}

/// keep_row_settled (OA 513 (3); ooe_decrx's assertion of u_keep's
/// table): no uop arrives the cycle after its warp's slot was allocated or
/// released, so u_keep never reads a row in the cycle its write lands. A
/// launch's uops come fetch_delay cycles after FET sees it, so none does;
/// the control (row-early) delivers FET's uops with no delay, the first in
/// the cycle after the allocation, which the model's check must name.
bool keepRowSettled(bool control) {
  Config c = baseConfig();
  Env e(c);
  if (control) e.fetch_delay = 0;
  std::vector<Op> p;
  for (unsigned i = 0; i != 3; ++i) { Op a; a.k = kLane; a.dst = 4 + i; a.nsrc = 1; p.push_back(a); }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  for (unsigned k = 0; k != 60; ++k) e.step();
  unsigned named = 0;
  for (const std::string &m : e.errors) named += m.find("keep_row_settled") != std::string::npos;
  if (!control) {
    g_test = "keep_row_settled: a launch's uops";
    EXPECT(e.errors.empty(), "%zu errors%s%s", e.errors.size(), e.errors.empty() ? "" : ", first: ",
           e.errors.empty() ? "" : e.errors[0].c_str());
  }
  return named == 0;
}

void testKeepRowSettled() {
  keepRowSettled(false);
  const bool held = keepRowSettled(true);
  std::printf("  %-24s %s\n", "control row-early", held ? "MISSED" : "caught");
  g_test = "keep_row_settled (control)";
  EXPECT(!held, "a uop arriving the cycle after its launch must fail keep_row_settled");
}

void testPcKept() {
  pcKept(false, false);
  pcKept(true, false);
  const bool held = pcKept(true, true);
  std::printf("  %-24s %s\n", "control pc-kept-lost", held ? "MISSED" : "caught");
  g_test = "pc_kept (control)";
  EXPECT(!held, "a drain claiming pc_kept after a retirement should fail the PC check");
  // The restored side (TI-786 (2): no kernel drains a restored warp before
  // it retires; this is that bin's home).
  pcKept(false, false, true);
  pcKept(true, false, true);
  const bool rheld = pcKept(true, true, true);
  std::printf("  %-24s %s\n", "control pc-kept-lost-rst", rheld ? "MISSED" : "caught");
  g_test = "pc_kept restored (control)";
  EXPECT(!rheld, "a restored warp's drain claiming pc_kept after a retirement should fail the PC check");
}

/// TI-34 (OA's revs 176-177): every memop, barrier and fault carries the
/// warp's CTA slot from its tier-1 slot's register, loaded at launch (the
/// environment's check, every cycle of every test). Here a warp loads,
/// stores and waits at a barrier; the control stamps slot 0, which the
/// check must catch.
bool ctaSlot(bool control) {
  Config c = baseConfig();
  c.inject_cta_slot_zero = control;
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  Op ld; ld.k = kLoad; ld.dst = 8; ld.nsrc = 1; p.push_back(ld);
  Op st; st.k = kStore; st.nsrc = 2; st.src[0] = 8; st.src[1] = 4; p.push_back(st);
  Op b; b.k = kBarrier; p.push_back(b);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(5, 1, p);
  unsigned memops = 0, bars = 0;
  for (unsigned k = 0; k != 300; ++k) {
    e.step();
    memops += unsigned(e.log.back().memops.size());
    bars += unsigned(e.log.back().bars.size());
  }
  const bool ok = memops >= 2 && bars >= 1 && e.errors.empty();
  if (!control) {
    g_test = "CTA slot on memops and barriers";
    EXPECT(memops >= 2 && bars >= 1, "%u memops, %u barriers: the test shows nothing", memops, bars);
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  return ok;
}

/// RA-18 (OI-112): a call's link, imm_kind 6. OOE puts pc + bytes(ilen),
/// the next instruction's address, in the issue's imm, and keeps the
/// branch offset in its own record for the target. Each ilen code.
bool callLink(bool control) {
  bool ok = true;
  for (unsigned ilen : {0u, 1u, 2u}) {
    Config c = baseConfig();
    c.inject_no_call_link = control;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op b; b.k = kBranch; b.call = true; b.ilen = ilen; b.taken = false; b.pred_taken = false; p.push_back(b);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(5, 0, p);
    bool seen = false;
    for (unsigned k = 0; k != 200 && !seen; ++k) {
      e.step();
      for (const Issue &is : e.log.back().issues)
        if (is.warp == 5 && is.send_imm && !is.copy && is.res == Issue::kRcuOp) {
          seen = true;
          const uint32_t want = uint32_t(0x1000 + 4 * (is.tid & 0xffff) + 2 * (ilen + 1));   // makeUop's pc
          if (is.imm != want) {
            ok = false;
            if (!control) EXPECT(false, "ilen %u: the link %08x, want %08x", ilen, is.imm, want);
          }
        }
    }
    if (!control) EXPECT(seen, "ilen %u: the call never issued", ilen);
    if (!control) for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  return ok;
}

void testCallLink() {
  g_test = "call link (imm_kind 6)";
  callLink(false);
  const bool held = callLink(true);
  std::printf("  %-24s %s\n", "control no-call-link", held ? "MISSED" : "caught");
  g_test = "call link (control)";
  EXPECT(!held, "a call issued with its branch offset for its link should fail the check");
}

/// O-64 (OA's rev 177): srd #2, %lanectx: OOE substitutes the hardware warp
/// context, the core's index above warp_id, shifted 5 (the lane ORs its
/// index in), as it does warp_in_cta for selector 0.
void testLaneCtx() {
  g_test = "srd #2 (%lanectx)";
  for (unsigned core : {0u, 3u}) {
    Config c = baseConfig();
    c.core_id = core;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 4; a.srd = 2; p.push_back(a);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(13, 1, p);
    bool seen = false;
    for (unsigned k = 0; k != 100 && !seen; ++k) {
      e.step();
      for (const Issue &is : e.log.back().issues)
        if (is.warp == 13 && is.send_imm && !is.copy) {
          seen = true;
          EXPECT(is.imm == (((core << 5) | 13u) << 5), "core %u: %%lanectx substituted as %08x", core, is.imm);
        }
    }
    EXPECT(seen, "core %u: the srd never issued", core);
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
}

/// TI-36 (b) (OA's rev 180): a load whose only destination is a predicate
/// (ld.pred) at a partial mask makes the masked-load copy, as a GPR load
/// does: the copy-only op carries the old predicate to the new, so the
/// inactive lanes keep their bits; the load itself then reads no old
/// predicate. At a full, unguarded mask it is elided. The control makes
/// none. Model-only (main()): no stub carries ld.pred, and ooe_rendep's copy
/// reads the old GPR destination until it does.
bool ldPredCopy(bool control) {
  bool ok = true;
  for (uint32_t mask : {0x0000ffffu, kFullMask}) {
    Config c = baseConfig();
    c.inject_pred_copy_lost = control;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op sp; sp.k = kSetp; sp.nsrc = 2; sp.pdst = 1; p.push_back(sp);
    Op ld; ld.k = kLoad; ld.nsrc = 1; ld.pred_only = true; ld.pdst = 1; ld.mask = mask; p.push_back(ld);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(6, 0, p);
    unsigned copies = 0, setp_dst = ~0u, copy_old = ~0u, copy_dst = 0;
    for (unsigned k = 0; k != 400 && !e.warpOf(6)->exited; ++k) {
      e.step();
      for (const Issue &is : e.log.back().issues) {
        if (is.warp != 6) continue;
        if (!is.copy && setp_dst == ~0u) setp_dst = is.ppdst;   // the setp issues first
        if (is.copy) { ++copies; copy_old = is.ppold; copy_dst = is.pdst; }
      }
    }
    const bool want = mask != kFullMask;
    const bool good = e.warpOf(6)->exited && copies == (want ? 1u : 0u) && (!want || copy_old == setp_dst) &&
                      e.errors.empty();
    ok = ok && good;
    if (!control) {
      g_test = "ld.pred's copy (TI-36)";
      EXPECT(e.warpOf(6)->exited, "mask %08x: the warp never finished", mask);
      EXPECT(copies == (want ? 1u : 0u), "mask %08x: %u copies", mask, copies);
      EXPECT(!want || copy_old == setp_dst, "mask %08x: the copy carries old predicate pp%u, the setp's pp%u", mask,
             copy_old, setp_dst);
      // TI-37: no GPR destination names the zero register, never row 0.
      EXPECT(!want || e.core.isZeroName(copy_dst), "mask %08x: the copy names GPR p%u", mask, copy_dst);
      for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
    }
  }
  return ok;
}

void testLdPredCopy() {
  ldPredCopy(false);
  const bool held = ldPredCopy(true);
  std::printf("  %-24s %s\n", "control pred-copy-lost", held ? "MISSED" : "caught");
  g_test = "ld.pred's copy (control)";
  EXPECT(!held, "a partial-mask ld.pred without its copy should fail the check");
}

/// MA 653 (OA 736): MIU pairs every memop's address on its lowest pipe, so a
/// predicate transfer (ld.pred, st.pred: no GPR data) holds all four pipes,
/// whatever its base's sections: here an 8-bit base, one section. The core's own
/// check names a narrower reservation; the control (inject_pxfer_narrow)
/// reserves the base's section alone. Returns true when nothing named it.
bool pxferWide(bool control) {
  Config c = baseConfig();
  c.sectioned = true;
  c.place = 0;
  c.inject_pxfer_narrow = control;
  Env e(c);
  std::vector<Op> p;
  Op a; a.k = kLane; a.dst = 4; a.w = 2; p.push_back(a);                        // 8-bit: one section
  Op ld; ld.k = kLoad; ld.nsrc = 1; ld.src[0] = 4; ld.pred_only = true; ld.pdst = 1; p.push_back(ld);
  Op st; st.k = kStore; st.nsrc = 1; st.src[0] = 4; st.pred_data = true; st.pguard = 1; p.push_back(st);   // st.pred
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(5, 1, p);
  for (unsigned k = 0; k != 400 && !e.warpOf(5)->exited; ++k) e.step();
  bool named = false;
  for (const std::string &x : e.errors) named = named || x.rfind("MA 653:", 0) == 0;
  if (!control) {
    g_test = "predicate transfer holds all pipes (MA 653)";
    EXPECT(e.warpOf(5)->exited, "the warp never finished");
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  // The control is caught only by V-63's own "MA 653:" check (OA 737).
  return control ? !named : e.warpOf(5)->exited && !named;
}

void testPxferWide() {
  pxferWide(false);
  // Control pxfer-narrow (OA 737, IN-131): a predicate transfer reserves its
  // base's pipes alone; the model's V-63 memop check must name it.
  const bool held = pxferWide(true);
  std::printf("  %-24s %s\n", "control pxfer-narrow", held ? "MISSED" : "caught");
  g_test = "predicate transfer holds all pipes (control)";
  EXPECT(!held, "a predicate transfer on its base's pipes alone must fail V-63's MA 653 check");
}

/// TI-37 (OA's rev 182): no GPR destination is the zero register's name on
/// the issue and the memop: a setp, ld.pred at a partial mask (and its copy)
/// and a store. The control sends 0, a real row.
bool noneIsZero(bool control) {
  Config c = baseConfig();
  c.inject_none_row_zero = control;
  Env e(c);
  std::vector<Op> p;
  Op sp; sp.k = kSetp; sp.nsrc = 2; sp.pdst = 1; p.push_back(sp);
  Op ld; ld.k = kLoad; ld.nsrc = 1; ld.pred_only = true; ld.pdst = 1; ld.mask = 0x0000ffffu; p.push_back(ld);
  Op st; st.k = kStore; st.nsrc = 2; p.push_back(st);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(6, 0, p);
  for (unsigned k = 0; k != 400 && !e.warpOf(6)->exited; ++k) e.step();
  if (!control) {
    g_test = "no GPR destination (TI-37)";
    EXPECT(e.warpOf(6)->exited, "the warp never finished");
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  // Held unless the TI-37 check itself names it.
  bool named = false;
  for (const std::string &x : e.errors) named = named || x.rfind("TI-37:", 0) == 0;
  return e.warpOf(6)->exited && !named;
}

void testNoneIsZero() {
  noneIsZero(false);
  const bool held = noneIsZero(true);
  std::printf("  %-24s %s\n", "control none-row-zero", held ? "MISSED" : "caught");
  g_test = "no GPR destination (control)";
  EXPECT(!held, "no GPR destination sent as row 0 should fail the check");
}

/// IS-19 / O-69 (OA's rev 183): a local form is an ordinary memop with no
/// base source. ld.local behind a slow producer of the register its base
/// would name issues on nothing, carries local_form to MIU, and at a
/// partial mask makes the masked-load copy. The control gives it a base
/// read, so it waits for the producer.
bool ldLocal(bool control) {
  Config c = groupConfig();
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  Op sf; sf.k = kSfu; sf.dst = 1; p.push_back(sf);
  Op ld; ld.k = kLoad; ld.local = true; ld.src[0] = 1; ld.nsrc = control ? 1 : 0; ld.dst = 2;
  ld.mask = 0x0000ffffu; p.push_back(ld);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(6, 0, p);
  uint64_t sf_at = ~uint64_t(0), ld_at = ~uint64_t(0);
  unsigned copies = 0, local = 0;
  for (unsigned k = 0; k != 400 && !e.warpOf(6)->exited; ++k) {
    e.step();
    for (const Issue &is : e.log.back().issues) {
      if (is.warp != 6) continue;
      if (!is.copy && is.res != Issue::kMemop && sf_at == ~uint64_t(0)) sf_at = k;
      copies += is.copy;
    }
    for (const Memop &m : e.log.back().memops)
      if (m.warp == 6 && m.mem_op != 0xF) {
        if (ld_at == ~uint64_t(0)) ld_at = k;
        local += m.local_form;
      }
  }
  const bool early = sf_at != ~uint64_t(0) && ld_at < sf_at + c.unit_lat[4];
  const bool ok = e.warpOf(6)->exited && early && local == 1 && copies == 1 && e.errors.empty();
  if (!control) {
    g_test = "ld.local (IS-19)";
    EXPECT(e.warpOf(6)->exited, "the warp never finished");
    EXPECT(early, "the local load's memop at %llu waits on the producer issued at %llu",
           (unsigned long long)ld_at, (unsigned long long)sf_at);
    EXPECT(local == 1, "%u memops carry local_form", local);
    EXPECT(copies == 1, "%u copies at a partial mask", copies);
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  return ok;
}

void testLdLocal() {
  ldLocal(false);
  const bool held = ldLocal(true);
  std::printf("  %-24s %s\n", "control local-base", held ? "MISSED" : "caught");
  g_test = "ld.local (control)";
  EXPECT(!held, "a local form reading a base should wait for its producer");
}

/// RI-12 (RI's provswap, 2026-11-05): uops that reach the decode queue
/// after a demotion's squash, in the new epoch, while the warp sits
/// drained, are dropped when RAU frees the slot; none outlives it, and
/// the release checks that none is queued. The control keeps them.
/// Under OA 460 such an arrival is itself an error (FET stops at the
/// notice), which the test expects twice; the drop stays the defence.
bool releaseDrop(bool control) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.inject_keep_released_uops = control;
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  for (unsigned i = 0; i != 6; ++i) { Op a; a.k = kLane; a.dst = i; a.nsrc = 1; p.push_back(a); }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  for (unsigned k = 0; k != 3; ++k) e.step();
  e.core.demote(0);
  bool drained = false;
  for (unsigned k = 0; k != 200; ++k) {
    e.step();
    drained |= !e.log.back().drained.empty();
  }
  Op a; a.k = kLane; a.dst = 9; a.nsrc = 1;
  for (unsigned i = 0; i != 2; ++i) e.core.uop(makeUop(a, 0, e.next_tid++, e.core.epoch(0), 0));
  e.step();
  const uint64_t drops0 = e.core.counters["decq.release_drop"];
  Alloc f; f.warp = 0; f.slot = 0; f.op = kAllocFree;
  e.core.alloc(f);
  for (unsigned k = 0; k != 10; ++k) e.step();
  const uint64_t drops = e.core.counters["decq.release_drop"] - drops0;
  // OA 460: since a demotion's notice carries an epoch new to FET, these
  // two arrivals are themselves illegal and the core names each; the
  // release still drops them (RI-12's defence). Any other error fails.
  unsigned oa460 = 0;
  std::vector<std::string> other;
  for (const std::string &x : e.errors)
    if (x.rfind("OA 460:", 0) == 0) ++oa460;
    else other.push_back(x);
  const bool ok = drained && drops == 2 && oa460 == 2 && other.empty() &&
                  e.core.counters["errors"] == e.errors.size();
  if (!control) {
    g_test = "release drops the warp's queued uops (RI-12)";
    EXPECT(drained, "the demotion never drained");
    EXPECT(drops == 2, "%llu uops dropped at the release, want 2", (unsigned long long)drops);
    EXPECT(oa460 == 2, "%u OA 460 arrival errors, want 2", oa460);
    for (const std::string &x : other) EXPECT(false, "%s", x.c_str());
  }
  return ok;
}

void testReleaseDrop() {
  releaseDrop(false);
  const bool held = releaseDrop(true);
  std::printf("  %-24s %s\n", "control keep-released-uops", held ? "MISSED" : "caught");
  g_test = "release drops the warp's queued uops (RI-12) (control)";
  EXPECT(!held, "uops kept past the release should fail the release's check");
}

/// OA 520 (OI-241 (A)): the cru_fault sender is one first-fault register.
/// Warps 0 and 1 fault at dispatch (F-WIDTH) while CRU's end gives no
/// credit, so the register stays full: CRU hears of the first fault only,
/// RAU of both (fault_taken). Warp 2 exits meanwhile, and its exited waits
/// until the register empties. The control (cru-fault-stale) raises exited
/// while it is full, which the model's own check must catch.
bool faultOneReg(bool control) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.inject_fault_stale_exit = control;
  Env e(c);
  e.keep_log = true;
  e.hold_fault = true;
  std::vector<Op> pf;
  Op w; w.k = kChw; w.dst = 4; w.chw = 3; pf.push_back(w);
  Op ld; ld.k = kLoad; ld.dst = 4; ld.nsrc = 1; ld.src[0] = 6; pf.push_back(ld);
  Op ex; ex.k = kExit; pf.push_back(ex);
  std::vector<Op> pe;
  // A chain of four, so warp 2 exits after the others' chwidths lift their
  // holds (cw_hold_lag, OI-469) and their loads fault.
  for (unsigned k = 0; k != 4; ++k) { Op a; a.k = kLane; a.dst = 7; a.src[0] = k ? 7 : 1; a.nsrc = 1; pe.push_back(a); }
  pe.push_back(ex);
  e.launch(0, 0, pf);
  e.launch(1, 1, pf);
  e.launch(2, 2, pe);
  unsigned reported = 0, first_warp = 99, taken = 0, exited_held = 0, exited_after = 0;
  g_quiet = control;
  for (unsigned k = 0; k != 200; ++k) {
    e.step();
    for (const Fault &f : e.log.back().faults) { if (!reported) first_warp = f.warp; ++reported; }
    for (const Status &st : e.log.back().status) {
      taken += st.fault_taken;
      exited_held += st.exited && st.warp == 2;
    }
  }
  e.hold_fault = false;
  e.core.faultSent();
  for (unsigned k = 0; k != 60; ++k) {
    e.step();
    for (const Fault &f : e.log.back().faults) { (void)f; ++reported; }
    for (const Status &st : e.log.back().status) exited_after += st.exited && st.warp == 2;
  }
  g_quiet = false;
  const bool ok = reported == 1 && taken == 2 && exited_held == 0 && exited_after == 1 && e.errors.empty();
  if (!control) {
    g_test = "first-fault register";
    EXPECT(reported == 1, "%u faults reported to CRU, want the first only", reported);
    EXPECT(first_warp == 0, "CRU's record is warp %u's, want warp 0's (the first to fault)", first_warp);
    EXPECT(taken == 2, "%u fault_taken reports, want both warps'", taken);
    EXPECT(exited_held == 0, "warp 2's exited raised %u times while the register was full", exited_held);
    EXPECT(exited_after == 1, "warp 2's exited raised %u times once the register emptied", exited_after);
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  return ok;
}

void testFaultOneReg() {
  faultOneReg(false);
  const bool held = faultOneReg(true);
  std::printf("  %-24s %s\n", "control cru-fault-stale", held ? "MISSED" : "caught");
  g_test = "first-fault register (control)";
  EXPECT(!held, "an exited raised while the first-fault register is full should be caught");
}

/// MA-40: one warp's atomic with a single memop credit, while three warps
/// of loads spin on its lock line (MIU frees none of their entries while a
/// pass holds the line). A1 keeps its entry and its credit; A3 issues
/// credit-free into it, and A1's credit comes back when A3 completes. The
/// control (a3-credit-hang) makes A3 wait for a credit, which never comes:
/// the warp must not finish.
bool a3CreditFree(bool control) {
  Config c = baseConfig();
  c.a3_credit_free = true;
  c.inject_a3_credit = control;
  Env e(c);
  e.keep_log = true;
  e.mcred_depth = 1;
  e.lock_spin = true;
  std::vector<Op> p;
  for (unsigned i = 0; i != 3; ++i) { Op o; o.k = kRcuOp; o.dst = i; p.push_back(o); }
  Op at; at.k = kAtomic; at.dst = 3; at.src[0] = 1; at.src[1] = 2; at.src[2] = 0; at.nsrc = 3; at.passes = 3;
  p.push_back(at);
  Op cons; cons.k = kLane; cons.dst = 10; cons.src[0] = 3; cons.nsrc = 1; p.push_back(cons);
  Op ex; ex.k = kExit; p.push_back(ex);
  std::vector<Op> sp;
  { Op o; o.k = kRcuOp; o.dst = 0; sp.push_back(o); }
  for (unsigned i = 0; i != 12; ++i) { Op ld; ld.k = kLoad; ld.dst = 4 + i % 4; ld.src[0] = 0; ld.nsrc = 1; sp.push_back(ld); }
  sp.push_back(ex);
  e.launch(0, 0, p);
  for (unsigned w = 1; w != 4; ++w) e.launch(w, w, sp);
  g_quiet = control;
  while (!e.done() && e.t < 4000) e.step();
  g_quiet = false;
  const bool ok = e.done() && e.errors.empty() && e.mcred_over == 0;
  if (!control) {
    g_test = "A3 credit-free";
    e.finish();
    EXPECT(e.a3_free_sent == 3, "%u A3s took A1's entry, want 3 (one a pass)", e.a3_free_sent);
    EXPECT(e.mcred_over == 0, "%u memops sent with no credit", e.mcred_over);
    unsigned reads = 0, writes = 0, loads_held = 0, loads_other = 0;
    int hold = -1;   // the slot whose credit A1 holds
    for (const Outputs &o : e.log)
      for (const Memop &m : o.memops) {
        reads += m.mem_op == kMemOpAtomicRead;
        writes += m.mem_op == kMemOpAtomicWrite;
        if (m.mem_op == kMemOpAtomicRead) hold = int(m.port);
        else if (m.mem_op == kMemOpAtomicWrite) hold = -1;
        else if (hold >= 0) (int(m.port) == hold ? loads_held : loads_other) += 1;
      }
    EXPECT(loads_other > 0, "no load issued on another slot during a hold: the spinners never ran");
    EXPECT(reads == 3 && writes == 3, "%u reads and %u writes, want three passes", reads, writes);
    EXPECT(loads_held == 0, "%u loads issued on the slot whose only credit A1 held", loads_held);
  }
  return ok;
}

void testA3CreditFree() {
  a3CreditFree(false);
  const bool done = a3CreditFree(true);
  std::printf("  %-24s %s\n", "control a3-credit-hang", done ? "MISSED" : "caught");
  g_test = "A3 credit-free (control)";
  EXPECT(!done, "an A3 that waits for a credit behind its own A1's held entry should hang");
}

/// OA 752 (cm128's hang at 2fbae874e, OI-471): MIU keeps memops in order
/// behind a store it holds uncommitted, so no credit comes back while one is
/// open (Env st_hold). Warp 0's stores reach MIU behind a missing load and
/// it is demoted; warps 1-3's loads take every credit they may. The
/// demotion's discard must still leave (the reserved credit) and every other
/// warp finish; under the control no-reserve (discard_reserve 0) the loads
/// take the last credit, the discard waits for good and discard_wait fires.
/// Returns the cycles the discard took after the demotion (~0u: never).
// OA 753: two == true demotes warps 0 and 1 in the same cycle, each with
// stores held behind a missing load, so two bulk discards queue at once and
// discard_wait must hold across the chain (each new head restarts its wait).
// OA 760 (b): cond 1 runs it under discard_reserve_cond (the reserve kept
// only while a pipe holds a memop behind its own warp's uncommitted store);
// cond 2 is its control, inject_reserve_cond_off, the condition never held
// (with control true), which must hang as no-reserve does; cond 3 is OA 761
// (1)'s, inject_reserve_cond_narrow (own-warp-blocked only), which must too.
unsigned discardReserve(bool sectioned, bool control, unsigned *errs, bool two = false, unsigned cond = 0) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.sectioned = sectioned;
  c.discard_reserve = control && cond == 0 ? 0 : 1;
  c.discard_reserve_cond = cond != 0;
  c.inject_reserve_cond_off = cond == 2;
  c.inject_reserve_cond_narrow = cond == 3;
  Env e(c, 7);
  e.keep_log = true;
  e.miss_extra = 400;
  e.mcred_depth = 2;
  e.st_hold = true;
  std::vector<Op> p;
  for (unsigned i = 0; i != 3; ++i) { Op a; a.k = kLane; a.dst = 1 + i; a.nsrc = 1; p.push_back(a); }
  Op ld; ld.k = kLoad; ld.dst = 7; ld.nsrc = 1; p.push_back(ld);
  for (unsigned i = 0; i != 3; ++i) { Op st; st.k = kStore; st.src[0] = 1 + i; st.src[1] = 2; st.nsrc = 2; p.push_back(st); }
  for (unsigned i = 0; i != 4; ++i) { Op a; a.k = kLane; a.dst = 8 + i; a.src[0] = 7; a.nsrc = 1; p.push_back(a); }
  Op ex; ex.k = kExit; p.push_back(ex);
  std::vector<Op> lp;
  for (unsigned k = 0; k != 12; ++k) { Op l; l.k = kLoad; l.dst = 1 + k % 8; l.nsrc = 1; lp.push_back(l); }
  lp.push_back(ex);
  const unsigned nd = two ? 2 : 1;
  for (unsigned w = 0; w != nd; ++w) e.launch(w, w, p);
  for (unsigned k = 0; k != 30; ++k) e.step();
  for (unsigned w = nd; w != 4; ++w) e.launch(w, w, lp);
  for (unsigned k = 0; k != 40; ++k) e.step();
  const size_t from = e.log.size();
  for (unsigned w = 0; w != nd; ++w) e.core.demote(w);
  g_quiet = control;
  unsigned took = ~0u;
  for (unsigned k = 0; k != 3000 && !(took != ~0u && e.done()); ++k) {
    e.step();
    if (took == ~0u) {
      unsigned left = 0;
      for (unsigned w = 0; w != nd; ++w)
        for (size_t i = from; i != e.log.size(); ++i) {
          bool f = false;
          for (const Memop &m : e.log[i].memops) f = f || (m.mem_op == 0xF && m.warp == w);
          if (f) { ++left; break; }
        }
      if (left == nd) took = unsigned(e.log.size() - 1 - from);
    }
  }
  g_quiet = false;
  unsigned waited = 0;
  for (const std::string &x : e.errors) waited += x.find("discard_wait") != std::string::npos;
  *errs = waited;
  if (!control) {
    g_test = std::string("discard reserve (") + (sectioned ? "sectioned" : "unsectioned") + (two ? ", two" : "") + (cond ? ", cond" : "") + ")";
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
    EXPECT(took != ~0u, "the demotion's discard%s never left", two ? "s" : "");
    EXPECT(e.mcred_over == 0, "%u memops sent with no credit", e.mcred_over);
    for (unsigned w = nd; w != 4; ++w)
      EXPECT(e.w[w].retired.size() == lp.size(), "warp %u retired %zu of %zu", w, e.w[w].retired.size(), lp.size());
  }
  return took;
}

/// OA 765 (2)-(3), OA 766: a store-less discard (a demotion's of a warp
/// with only loads) is held to discard_wait_free_max, not discard_wait_max.
/// Every warp runs loads; warp 0 is demoted. With leak true, every P0 credit
/// is leaked (MIU never returns it), so the discard can never leave, and
/// discard_wait_free must fire past the bound (a small one set here, as OA
/// 766 accepted). Without the leak it leaves and nothing fires. Returns the
/// discard_wait_free errors; *took the cycles it took (~0u never), *wmax the
/// run's discard.wait_free_max.
unsigned discardFree(bool sectioned, bool leak, unsigned *took, uint64_t *wmax) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.sectioned = sectioned;
  c.discard_wait_free_max = 300;
  Env e(c, 9);
  e.keep_log = true;
  e.miss_extra = 100;
  e.mcred_depth = 2;
  e.leak_p0 = leak ? 2 : 0;
  std::vector<Op> lp;
  for (unsigned k = 0; k != 12; ++k) { Op l; l.k = kLoad; l.dst = 1 + k % 8; l.nsrc = 1; lp.push_back(l); }
  Op ex; ex.k = kExit; lp.push_back(ex);
  for (unsigned w = 0; w != 4; ++w) e.launch(w, w, lp);
  for (unsigned k = 0; k != 40; ++k) e.step();
  const size_t from = e.log.size();
  e.core.demote(0);
  g_quiet = leak;
  *took = ~0u;
  for (unsigned k = 0; k != 1500 && *took == ~0u; ++k) {
    e.step();
    for (const Memop &m : e.log.back().memops)
      if (m.mem_op == 0xF && m.warp == 0) *took = unsigned(e.log.size() - 1 - from);
  }
  g_quiet = false;
  unsigned fired = 0, other = 0;
  for (const std::string &x : e.errors)
    (x.find("discard_wait_free") != std::string::npos ? fired : other) += 1;
  *wmax = e.core.counters["discard.wait_free_max"];
  if (!leak) {
    g_test = std::string("discard store-less bound (") + (sectioned ? "sectioned" : "unsectioned") + ")";
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
    EXPECT(*took != ~0u, "the demotion's store-less discard never left");
    EXPECT(e.mcred_over == 0, "%u memops sent with no credit", e.mcred_over);
  }
  return fired;
}

void testDiscardReserve() {
  // OA 765 (2)-(3): the store-less bound and its leaked-credit control.
  for (const bool sectioned : {true, false}) {
    const std::string mode = sectioned ? "sectioned" : "unsectioned";
    unsigned took = 0, ctook = 0;
    uint64_t wm = 0, cwm = 0;
    const unsigned f = discardFree(sectioned, false, &took, &wm);
    std::printf("  discard store-less %s: left %u cycles after the demotion (wait_free_max %llu)\n", mode.c_str(), took,
                (unsigned long long)wm);
    g_test = "discard store-less bound (" + mode + ")";
    EXPECT(f == 0, "%u discard_wait_free without a leak", f);
    const unsigned cf = discardFree(sectioned, true, &ctook, &cwm);
    const bool caught = ctook == ~0u && cf != 0;
    std::printf("  %-24s %s\n", ("control leak-p0-free-" + mode).c_str(), caught ? "caught" : "MISSED");
    g_test = "discard store-less bound (control: leak-p0-free-" + mode + ")";
    EXPECT(caught, "with P0's credits leaked the store-less discard should fire discard_wait_free (left after %d, %u fired)",
           int(ctook), cf);
  }
  for (const bool sectioned : {true, false}) {
    unsigned errs = 0;
    const unsigned took = discardReserve(sectioned, false, &errs);
    unsigned cerrs = 0;
    const unsigned ctook = discardReserve(sectioned, true, &cerrs);
    const std::string mode = sectioned ? "sectioned" : "unsectioned";
    std::printf("  discard reserve %s: discard left %u cycles after the demotion\n", mode.c_str(), took);
    const bool caught = ctook == ~0u && cerrs != 0;
    std::printf("  %-24s %s\n", ("control no-reserve-" + mode).c_str(), caught ? "caught" : "MISSED");
    g_test = "discard reserve (control: no-reserve-" + mode + ")";
    EXPECT(caught, "without the reserve the discard should wait for good (left after %d, %u discard_wait)",
           int(ctook), cerrs);
    // OA 753: two discards queued at once, the second behind the first.
    unsigned terrs = 0;
    const unsigned ttook = discardReserve(sectioned, false, &terrs, true);
    std::printf("  discard reserve %s, two at once: both left %u cycles after the demotions\n", mode.c_str(), ttook);
    // OA 760 (b): the conditional reserve, one and two at once, and its
    // control (the condition dropped) must hang as no-reserve does.
    unsigned qerrs = 0;
    const unsigned qtook = discardReserve(sectioned, false, &qerrs, false, 1);
    const unsigned qttook = discardReserve(sectioned, false, &qerrs, true, 1);
    std::printf("  discard reserve %s, conditional: left %u cycles after, two at once %u\n", mode.c_str(), qtook, qttook);
    unsigned oerrs = 0;
    const unsigned otook = discardReserve(sectioned, true, &oerrs, false, 2);
    const bool ocaught = otook == ~0u && oerrs != 0;
    std::printf("  %-24s %s\n", ("control reserve-cond-off-" + mode).c_str(), ocaught ? "caught" : "MISSED");
    g_test = "discard reserve (control: reserve-cond-off-" + mode + ")";
    EXPECT(ocaught, "with the condition dropped the discard should wait for good (left after %d, %u discard_wait)",
           int(otook), oerrs);
    unsigned nerrs = 0;
    const unsigned ntook = discardReserve(sectioned, true, &nerrs, false, 3);
    const bool ncaught = ntook == ~0u && nerrs != 0;
    std::printf("  %-24s %s\n", ("control reserve-cond-narrow-" + mode).c_str(), ncaught ? "caught" : "MISSED");
    g_test = "discard reserve (control: reserve-cond-narrow-" + mode + ")";
    EXPECT(ncaught, "with OA 760's narrower condition the discard should wait for good (left after %d, %u discard_wait)",
           int(ntook), nerrs);
  }
}

/// OA 588 (re:MI-95 (A)): a demotion's bulk discard names the youngest
/// entry as the branch, so rob_tag's index == disp (branch == tail, the
/// whole ROB); a mispredict's never does. Stores sit at MIU uncommitted
/// behind a missing load when the warp is demoted (warp 0) or killed
/// (warp 1). A kill sends no discard at all since OA-618 (MIU's kill frees
/// the warp's memops), so the kill's run checks that none goes out. The
/// control names head - 1. Returns whether the checks held.
// control: kill-discard (inject_kill_discard), whose kill sends its discard.
bool discardTail(bool control, bool kill_discard = false) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.inject_discard_head = control;
  c.inject_kill_discard = kill_discard;
  unsigned seen = 0, bad = 0, killed = 0;
  for (unsigned kill = 0; kill != 2; ++kill) {
    Env e(c, 11 + kill);
    e.keep_log = true;
    e.miss_extra = 80;
    std::vector<Op> p;
    for (unsigned i = 0; i != 3; ++i) { Op a; a.k = kLane; a.dst = 1 + i; a.nsrc = 1; p.push_back(a); }
    Op ld; ld.k = kLoad; ld.dst = 7; ld.nsrc = 1; p.push_back(ld);
    for (unsigned i = 0; i != 3; ++i) { Op st; st.k = kStore; st.src[0] = 1 + i; st.src[1] = 2; st.nsrc = 2; p.push_back(st); }
    for (unsigned i = 0; i != 4; ++i) { Op a; a.k = kLane; a.dst = 8 + i; a.src[0] = 7; a.nsrc = 1; p.push_back(a); }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(kill, kill, p);
    for (unsigned k = 0; k != 30; ++k) e.step();
    const size_t from = e.log.size();
    if (kill) e.core.kill(1u << kill, 2); else e.core.demote(0);
    for (unsigned k = 0; k != 200; ++k) e.step();
    for (size_t i = from; i != e.log.size(); ++i)
      for (const Memop &m : e.log[i].memops)
        if (m.mem_op == 0xF && kill) {
          ++killed;
        } else if (m.mem_op == 0xF) {
          ++seen;
          bad += (m.rob_tag & ((1u << ccv::prov::kWRobIdx) - 1)) != m.disp;
        }
    if (!control && !kill_discard) for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  if (kill_discard) return !killed;
  if (!control) {
    g_test = "discard tail (OA 588)";
    EXPECT(seen >= 1, "%u to-retirement discards, want one for the demotion", seen);
    EXPECT(!killed, "%u discards after the kill, want none (OA-618)", killed);
    EXPECT(!bad, "%u of %u to-retirement discards name a branch other than the youngest", bad, seen);
  }
  return seen >= 1 && !bad;
}

/// OA 692: after a warp's epoch notice, OOE sends no redirect of the old
/// epoch: after a demotion's only its rewind beats (the new epoch), after a
/// kill's nothing until relaunch. The model checks it at the redirect send;
/// each warp is demoted or killed with a mispredicting branch resolving
/// around it. Control old-redirect queues an old-epoch redirect behind each
/// notice.
void testRedirectAfterNotice() {
  bool caught = true;
  for (const bool control : {false, true}) {
    for (unsigned kill = 0; kill != 2; ++kill) {
      for (unsigned at = 20; at != 32; at += 3) {
        g_test = control ? "redirect after notice (control: old-redirect)" : "redirect after notice (OA 692)";
        Config c = baseConfig();
        c.l1_spec = false;
        c.inject_old_redirect = control;
        Env e(c, 31 + kill + at);
        e.miss_extra = 40;
        std::vector<Op> p;
        for (unsigned i = 0; i != 3; ++i) { Op a; a.k = kLane; a.dst = 1 + i; a.nsrc = 1; p.push_back(a); }
        Op br; br.k = kBranch; br.taken = true; br.src[0] = 1; br.nsrc = 1; p.push_back(br);
        Op ld; ld.k = kLoad; ld.dst = 7; ld.nsrc = 1; p.push_back(ld);
        for (unsigned i = 0; i != 4; ++i) { Op a; a.k = kLane; a.dst = 8 + i; a.src[0] = 7; a.nsrc = 1; p.push_back(a); }
        Op ex; ex.k = kExit; p.push_back(ex);
        e.launch(kill, kill, p);
        for (unsigned k = 0; k != at; ++k) e.step();
        if (kill) e.core.kill(1u << kill, 2); else e.core.demote(0);
        for (unsigned k = 0; k != 200; ++k) e.step();
        bool hit = false;
        for (const std::string &x : e.errors) {
          const bool mine = x.find("OA 692") != std::string::npos;
          hit = hit || mine;
          if (!control && mine) EXPECT(false, "%s", x.c_str());
        }
        if (control) caught = caught && hit;
      }
    }
  }
  std::printf("  %-24s %s\n", "control old-redirect", caught ? "caught" : "MISSED");
  g_test = "redirect after notice (control: old-redirect)";
  EXPECT(caught, "an old-epoch redirect after the notice should fail (OA 692)");
}

/// OA 696: a kill drops its warps' queued redirects and rewind beats, and
/// its notices go first, in slot order, so each leaves within S - 1 cycles
/// of the kill; at most one notice of a slot is queued at a time. Case A:
/// warp 0 demoted, its rewind beats waiting on the walk, then killed a few
/// cycles later. Case B: four warps with mispredicting branches resolving,
/// all killed at once. Control kill-keep-queue: the queue as before OA 696.
void testKillNoticeFirst() {
  bool caught = false;
  uint64_t wmax = 0;
  unsigned dropped = 0;
  for (const bool control : {false, true}) {
    for (unsigned cs = 0; cs != 2; ++cs) {
      for (unsigned at = 18; at < 34; at += 3) {
        for (unsigned d = 1; d != (cs ? 2u : 6u); ++d) {
          g_test = control ? "kill notice first (control: kill-keep-queue)" : "kill notice first (OA 696)";
          Config c = baseConfig();
          c.l1_spec = false;
          c.inject_kill_keep_queue = control;
          Env e(c, 77 + cs * 13 + at + d);
          e.miss_extra = 40;
          std::vector<Op> p;
          for (unsigned i = 0; i != 3; ++i) { Op a; a.k = kLane; a.dst = 1 + i; a.nsrc = 1; p.push_back(a); }
          Op br; br.k = kBranch; br.taken = true; br.src[0] = 1; br.nsrc = 1; p.push_back(br);
          Op ld; ld.k = kLoad; ld.dst = 7; ld.nsrc = 1; p.push_back(ld);
          for (unsigned i = 0; i != 4; ++i) { Op a; a.k = kLane; a.dst = 8 + i; a.src[0] = 7; a.nsrc = 1; p.push_back(a); }
          Op ex; ex.k = kExit; p.push_back(ex);
          const unsigned nw = cs ? 4 : 1;
          for (unsigned w = 0; w != nw; ++w) e.launch(w, w, p);
          for (unsigned k = 0; k != at; ++k) e.step();
          if (!cs) {
            e.core.demote(0);
            for (unsigned k = 0; k != d; ++k) e.step();
            e.core.kill(1u, 2);
          } else {
            e.core.kill(0xFu, 2);
          }
          for (unsigned k = 0; k != 300; ++k) e.step();
          bool hit = false;
          for (const std::string &x : e.errors) {
            const bool mine = x.find("OA 696") != std::string::npos;
            hit = hit || mine;
            if (!control) EXPECT(false, "%s", x.c_str());
          }
          if (control) caught = caught || hit;
          else {
            wmax = std::max(wmax, e.core.counters["kill.notice_wait_max"]);
            dropped += unsigned(e.core.counters["kill.redirect_dropped"]);
            EXPECT(e.core.counters["kill"] == nw, "%llu kills, want %u", (unsigned long long)e.core.counters["kill"], nw);
          }
        }
      }
    }
  }
  std::printf("  kill notice first: worst wait %llu cycles, %u queued entries dropped\n", (unsigned long long)wmax,
              dropped);
  g_test = "kill notice first (OA 696)";
  EXPECT(wmax <= 3, "a kill notice waited %llu cycles, over S - 1 = 3", (unsigned long long)wmax);
  EXPECT(dropped > 0, "no kill dropped a queued entry: the cases test nothing");
  std::printf("  %-24s %s\n", "control kill-keep-queue", caught ? "caught" : "MISSED");
  g_test = "kill notice first (control: kill-keep-queue)";
  EXPECT(caught, "a kill keeping its queue should fail OA 696's checks");
}

/// RA-239 (a price): SFU sharing as an SFU-class issue interval of k. Four
/// warps of independent SFU ops, sectioned, at k = 1, 2, 4: every op
/// retires, no two SFU issues closer than k (the bench's check), and the
/// run slows with k. Control sfu-interval-off: the select ignores k.
void testSfuInterval() {
  uint64_t cyc[5] = {};
  bool caught = false;
  for (const unsigned k : {1u, 2u, 4u, 0u}) {
    const bool control = k == 0;
    g_test = control ? "SFU interval (control: sfu-interval-off)" : "SFU interval (RA-239)";
    Config c = baseConfig();
    c.sectioned = true;
    c.sfu_interval = control ? 4 : k;
    c.inject_sfu_interval_off = control;
    Env e(c, 7);
    for (unsigned w = 0; w != 4; ++w) {
      std::vector<Op> p;
      for (unsigned j = 0; j != 40; ++j) { Op o; o.k = kSfu; o.dst = j % 16; o.src[0] = 0; o.nsrc = 1; p.push_back(o); }
      Op x; x.k = kExit; p.push_back(x);
      e.launch(w, w, p);
    }
    if (control) {
      while (!e.done() && e.t < 20000) e.step();
      for (const std::string &x : e.errors) caught = caught || x.find("sfu_interval") != std::string::npos;
      continue;
    }
    e.finish(100000);
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
    cyc[k] = e.t;
    if (k > 1) EXPECT(e.core.counters["issue.sfu_interval"] > 0, "k=%u: no SFU op ever waited", k);
  }
  std::printf("      SFU interval: 160 SFU ops in %llu / %llu / %llu cycles at k = 1 / 2 / 4\n",
              (unsigned long long)cyc[1], (unsigned long long)cyc[2], (unsigned long long)cyc[4]);
  g_test = "SFU interval (RA-239)";
  EXPECT(cyc[4] > cyc[2] && cyc[2] > cyc[1], "cycles do not grow with k");
  EXPECT(cyc[4] >= 4 * 160, "k=4: %llu cycles for 160 SFU ops", (unsigned long long)cyc[4]);
  std::printf("  %-24s %s\n", "control sfu-interval-off", caught ? "caught" : "MISSED");
  g_test = "SFU interval (control: sfu-interval-off)";
  EXPECT(caught, "SFU issues closer than k should fail the bench's check (RA-239)");
}

/// OA 700/701/703: ccv_ooe_syu_bar's credits. SYU holds them for 200
/// cycles while the warp's exit retires: retire stops at the exit's report
/// (stall.bar_credit, and per slot), OOE queues none, and exited waits for
/// the report to leave. The control queues the report with no credit and
/// skips the hold, so exited passes it: the assertion at exited must fire.
void testBarCredit() {
  bool caught = false;
  for (const bool control : {false, true}) {
    g_test = control ? "bar credit (control: bar-credit-skip)" : "bar credit hold (OA 700)";
    Config c = baseConfig();
    c.inject_bar_credit_skip = control;
    Env e(c, 1);
    std::vector<Op> p;
    for (unsigned i = 0; i != 3; ++i) { Op a; a.k = kLane; a.dst = i; a.nsrc = 1; p.push_back(a); }
    Op x; x.k = kExit; p.push_back(x);
    e.launch(0, 0, p);
    e.core.barCredits(0);
    while (!e.done() && e.t < 200) e.step();
    e.core.barCredits(1);
    if (control) {
      while (e.t < 300) e.step();   // past the exit, to its exited
      for (const std::string &m : e.errors) caught = caught || m.find("OA 700") != std::string::npos;
      continue;
    }
    e.finish(20000);
    for (const std::string &m : e.errors) EXPECT(false, "%s", m.c_str());
    EXPECT(e.core.counters["stall.bar_credit"] > 0, "no credit stall with SYU's credits held");
    EXPECT(e.core.counters["stall.bar_credit.s0"] == e.core.counters["stall.bar_credit"],
           "per-slot stall %llu, total %llu", (unsigned long long)e.core.counters["stall.bar_credit.s0"],
           (unsigned long long)e.core.counters["stall.bar_credit"]);
    EXPECT(e.core.counters["bar.report.exit"] == 1, "%llu exit reports, 1 expected",
           (unsigned long long)e.core.counters["bar.report.exit"]);
  }
  std::printf("  %-24s %s\n", "control bar-credit-skip", caught ? "caught" : "MISSED");
  g_test = "bar credit (control: bar-credit-skip)";
  EXPECT(caught, "an exited sent past an unsent barrier report should fail the OA 700 check");
}

void testDiscardTail() {
  discardTail(false);
  const bool held = discardTail(true);
  std::printf("  %-24s %s\n", "control discard-head", held ? "MISSED" : "caught");
  const bool none = discardTail(false, true);
  std::printf("  %-24s %s\n", "control kill-discard", none ? "MISSED" : "caught");
  g_test = "discard tail (control: kill-discard)";
  EXPECT(!none, "a kill that sends its discard should break the OA-618 check");
}

void testCtaSlot() {
  ctaSlot(false);
  const bool held = ctaSlot(true);
  std::printf("  %-24s %s\n", "control cta-slot-zero", held ? "MISSED" : "caught");
  g_test = "CTA slot (control)";
  EXPECT(!held, "memops with CTA slot 0 should break the TI-34 check");
}

void testParkedLayout() {
  parkedLayout(false);
  const bool held = parkedLayout(true);
  std::printf("  %-24s %s\n", "control park-layout-lost", held ? "MISSED" : "caught");
  g_test = "parked layout (control)";
  EXPECT(!held, "a restore without the layout should break the parked-layout checks");
  restoreCancel();   // OA 705 (2), at the model's own restore lag
  restoreFirstBind();   // OA 709 (A)(2)
}

/// TI-27 (OA's rev 170): the final-exit bit. Lanes 0-15 exit (a partial
/// exit, unmarked), the warp goes on in lanes 16-31 and is demoted on a
/// miss there: drained, not refused. A second run, undisturbed, ends the
/// warp at the marked exit of lanes 16-31: exited once, after it, and the
/// model's assertion (every lane has a retired exit) holds. The control
/// marks the first exit final, one exit early: the assertion must fire.
bool finalExit(bool control) {
  auto prog = [] {
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 4; p.push_back(a);
    Op x0; x0.k = kExit; x0.mask = 0x0000ffffu; p.push_back(x0);
    Op ld; ld.k = kLoad; ld.dst = 8; ld.nsrc = 1; ld.mask = 0xffff0000u; p.push_back(ld);
    Op u; u.k = kLane; u.dst = 9; u.src[0] = 8; u.nsrc = 1; u.mask = 0xffff0000u; p.push_back(u);
    Op x1; x1.k = kExit; x1.mask = 0xffff0000u; p.push_back(x1);
    return p;
  };
  Config c = baseConfig();
  c.l1_spec = false;
  c.inject_final_exit_early = control;
  // Demoted after the partial exit: drained, not refused.
  bool drained = false, refused = false, early = false;
  {
    Env e(c);
    e.keep_log = true;
    e.miss_extra = 300;
    e.launch(5, 1, prog());
    for (unsigned k = 0; k != 200 && e.warpOf(5)->retired.size() < 2; ++k) e.step();
    e.core.demote(5);
    for (unsigned k = 0; k != 600 && !drained && !refused; ++k) {
      e.step();
      for (const Drained &d : e.log.back().drained)
        if (d.warp == 5) (d.refused ? refused : drained) = true;
    }
    for (const Outputs &o : e.log)
      for (const Status &st : o.status) early = early || st.exited;
  }
  // Undisturbed: exited once, after the marked exit's retire.
  Env e(c);
  e.keep_log = true;
  e.launch(5, 1, prog());
  for (unsigned k = 0; k != 1000 && !e.warpOf(5)->exited; ++k) e.step();
  for (unsigned k = 0; k != 20; ++k) e.step();
  unsigned exited = 0;
  for (const Outputs &o : e.log)
    for (const Status &st : o.status) exited += st.exited;
  const bool ok = drained && !refused && !early && e.warpOf(5)->exited && exited == 1 && e.errors.empty();
  if (!control) {
    g_test = "final-exit bit";
    EXPECT(drained && !refused, "demoted after a partial exit: drained %d, refused %d", drained, refused);
    EXPECT(!early, "exited sent while lanes 16-31 were live");
    EXPECT(e.warpOf(5)->exited && exited == 1, "the marked exit retired %d, exited sent %u times",
           e.warpOf(5)->exited, exited);
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
  return ok;
}

void testFinalExit() {
  finalExit(false);
  const bool held = finalExit(true);
  std::printf("  %-24s %s\n", "control final-exit-early", held ? "MISSED" : "caught");
  g_test = "final-exit bit (control)";
  EXPECT(!held, "a final exit marked one exit early should break the final-exit assertion");
}

/// Restore-allocate through the candidate buffers (OA's response OI-41):
/// rename stalls for every warp while it takes its registers, its map
/// comes within V-64's bound, and a restore-activate before the map is
/// refused (V-49).
void testRestore(unsigned lag = 0) {
  g_test = lag ? "restore lag" : "restore";
  Config c = baseConfig();
  c.l1_spec = false;
  c.restore_lag = lag;   // OI-427: the RTL's path to the first step
  Env e(c);
  e.keep_log = true;
  std::mt19937 rng(3);
  e.launch(5, 1, randomProgram(rng, 80, false));
  for (unsigned k = 0; k != 6; ++k) e.step();
  const uint64_t stalls = e.core.counters["stall.restore"];
  Alloc ra; ra.warp = 0; ra.slot = 0; ra.op = kAllocRestoreAlloc; ra.cta_slot = Env::ctaSlotOf(0);
  ra.barrier_count = 5;
  e.core.alloc(ra);
  unsigned took = 0;
  RatMap map{};
  bool got = false;
  while (!got && took != 20 + lag) {
    e.step();
    ++took;
    for (const RatMap &m : e.log.back().maps)
      if (m.direction == 1) { map = m; got = true; }
  }
  const unsigned w = c.rename_width, least = (kArchGprs + w - 1) / w, bound = least + 1;
  EXPECT(got, "no restore map");
  EXPECT(took >= least + lag && took <= bound + lag, "the map came %u cycles after acceptance; ports allow %u, V-64 %u, lag %u",
         took, least, bound, lag);
  EXPECT(e.core.counters["stall.restore"] - stalls == took - lag, "rename stalled %llu cycles for a %u-cycle restore, lag %u",
         (unsigned long long)(e.core.counters["stall.restore"] - stalls), took, lag);
  EXPECT(e.core.heldGprs(0) == kArchGprs, "restore allocated %u", e.core.heldGprs(0));
  // The CTA's barrier count rides restore-allocate too: the warp may land
  // in another slot than it launched in (OA's response IS-16).
  EXPECT(e.core.slotBarCount(0) == 5, "restore-allocate left barrier count %u", e.core.slotBarCount(0));
  const std::set<unsigned> rows(map.gpr.begin(), map.gpr.end());
  EXPECT(rows.size() == kArchGprs && !rows.count(c.phys_zero), "the map names %zu distinct rows", rows.size());
  Alloc act; act.warp = 0; act.slot = 0; act.op = kAllocRestoreActivate;
  e.core.alloc(act);
  e.finish();   // the other warp, stalled meanwhile, still retires its program
  for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  // Activating before the map is a protocol error.
  e.errors.clear();
  Alloc rb; rb.warp = 10; rb.slot = 2; rb.op = kAllocRestoreAlloc; rb.cta_slot = Env::ctaSlotOf(10);
  Alloc ab = rb; ab.op = kAllocRestoreActivate;
  e.core.alloc(rb);
  e.core.alloc(ab);
  e.step();
  bool refused = false;
  for (const std::string &x : e.errors) refused = refused || x.find("before its map") != std::string::npos;
  EXPECT(refused, "a restore-activate before the map was accepted");
  if (!lag) return;
  // OI-427: restores arriving together start lowest slot first (the RTL's
  // queue), whatever their order on the channel.
  Config c2 = baseConfig();
  c2.l1_spec = false;
  c2.restore_lag = lag;
  Env e2(c2);
  e2.keep_log = true;
  e2.step();
  for (unsigned sl : {3u, 1u}) {
    Alloc r; r.warp = 20 + sl; r.slot = sl; r.op = kAllocRestoreAlloc; r.cta_slot = Env::ctaSlotOf(20 + sl);
    e2.core.alloc(r);
  }
  std::vector<unsigned> order;
  for (unsigned k = 0; k != 40 && order.size() != 2; ++k) {
    e2.step();
    for (const RatMap &m : e2.log.back().maps)
      if (m.direction == 1) order.push_back(m.warp);
  }
  EXPECT(order.size() == 2 && order[0] == 21 && order[1] == 23, "restores arriving together mapped %s",
         order.size() == 2 ? (std::to_string(order[0]) + "," + std::to_string(order[1])).c_str() : "short");
  for (const std::string &x : e2.errors) EXPECT(false, "pair: %s", x.c_str());
}

/// OA 605 (4), OA 719: V-64 counts a restore-allocate from the cycle it
/// starts, taken from restore_q_, and its wait there is held to
/// (CCV_RAU_MIG_MAX - 1) x V-64's bound. CCV_RAU_MIG_MAX restores accepted
/// in one cycle, one per slot, at lag 0 and 3: each maps within V-64 of its
/// start, the last waits for all the others, and nothing fires. The control
/// (v64-from-accept) counts V-64 from joining the queue: the second restore
/// must break it.
unsigned restoreQueueRun(unsigned lag, bool control, unsigned &maps) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.restore_lag = lag;
  c.inject_v64_from_accept = control;
  Env e(c);
  e.keep_log = true;
  e.step();
  const unsigned n = std::min<unsigned>(ccv::kRauMigMax, c.slots);
  for (unsigned sl = 0; sl != n; ++sl) {
    Alloc r; r.warp = 20 + sl; r.slot = sl; r.op = kAllocRestoreAlloc; r.cta_slot = Env::ctaSlotOf(20 + sl);
    e.core.alloc(r);
  }
  maps = 0;
  for (unsigned k = 0; k != 80 && maps != n; ++k) {
    e.step();
    for (const RatMap &m : e.log.back().maps) maps += m.direction == 1;
  }
  unsigned r = maps == n ? 0u : 4u;
  for (const std::string &x : e.errors) {
    r |= x.find("V-64") != std::string::npos ? 1u : 2u;
    if (!control) EXPECT(false, "lag %u: %s", lag, x.c_str());
  }
  return r;
}

/// OA 709 (B)(i): a restore beside a slot that takes every cycle. Warp 5
/// in slot 1 runs lane ops alone (no memop, so no MIU credit moves its
/// timing), and warp 0's restore-allocate into slot 0 arrives at each of
/// offsets 0..15, so some restore starts in a cycle slot 1 would take: the
/// rename bench's rbusy-late control (the go reads rbusy a cycle late) must
/// fire rbusy_no_take there, whatever the random tests' timing. Returns the
/// offsets whose restore stalled a ready take (stall.restore).
unsigned restoreBesideTake() {
  unsigned stalled = 0;
  for (unsigned d = 0; d != 16; ++d) {
    Config c = baseConfig();
    c.l1_spec = false;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    for (unsigned k = 0; k != 120; ++k) { Op a; a.k = kLane; a.dst = 1 + k % 12; a.src[0] = 1 + (k + 5) % 12; a.nsrc = 1; p.push_back(a); }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(5, 1, p);
    for (unsigned k = 0; k != 6 + d; ++k) e.step();
    const uint64_t st = e.core.counters["stall.restore"];
    Alloc ra; ra.warp = 0; ra.slot = 0; ra.op = kAllocRestoreAlloc; ra.cta_slot = Env::ctaSlotOf(0);
    e.core.alloc(ra);
    bool got = false;
    for (unsigned k = 0; k != 40 && !got; ++k) {
      e.step();
      for (const RatMap &m : e.log.back().maps) got = got || m.direction == 1;
    }
    stalled += e.core.counters["stall.restore"] != st;
    EXPECT(got, "offset %u: no restore map", d);
    Alloc act; act.warp = 0; act.slot = 0; act.op = kAllocRestoreActivate;
    e.core.alloc(act);
    e.finish();
    for (const std::string &x : e.errors) EXPECT(false, "offset %u: %s", d, x.c_str());
  }
  return stalled;
}

void testRestoreQueue() {
  g_test = "restore beside take (OA 709 (B)(i))";
  const unsigned bt = restoreBesideTake();
  EXPECT(bt != 0, "no offset's restore stalled a ready take");
  g_test = "restore queue (OA 605 (4))";
  unsigned m0 = 0, m3 = 0, mc = 0;
  const unsigned r0 = restoreQueueRun(0, false, m0), r3 = restoreQueueRun(3, false, m3);
  EXPECT(r0 == 0u && r3 == 0u, "queued restores: checks %u at lag 0 (%u maps), %u at lag 3 (%u maps)", r0, m0, r3, m3);
  g_test = "restore queue (control)";
  const unsigned rc = restoreQueueRun(0, true, mc);
  std::printf("  %-24s %s\n", "control v64-from-accept", (rc & 1u) ? "caught" : "MISSED");
  EXPECT(rc & 1u, "counting V-64 from acceptance should break it for a queued restore (checks %u)", rc);
}

/// A demotion's map and a restore's in the same cycle, on two slots: warp 5
/// demotes from slot 1 while warp 0 restores into slot 0, the restore's
/// acceptance swept against the demotion until both maps leave together.
/// ooe_ratmap's bench takes it for its restore-first control (a restore's
/// request older than a demotion's arriving beside it), which the random
/// tests no longer reach since a demoting warp keeps its slot (OA 460).
[[maybe_unused]] void testRestoreBesideDemote() {
  g_test = "restore beside demote";
  bool together = false;
  for (unsigned d = 0; d != 60 && !together; ++d) {
    Config c = baseConfig();
    c.l1_spec = false;
    Env e(c);
    e.keep_log = true;
    std::mt19937 rng(7);
    e.launch(5, 1, randomProgram(rng, 80, false));
    for (unsigned k = 0; k != 6; ++k) e.step();
    e.core.demote(5);
    for (auto &x : e.w) if (x.id == 5) x.exited = true;
    for (auto it = e.fetched.begin(); it != e.fetched.end();)
      it = it->second.warp == 5 ? e.fetched.erase(it) : std::next(it);
    for (unsigned k = 0; k != 200 && !together; ++k) {
      if (k == d) {
        Alloc ra; ra.warp = 0; ra.slot = 0; ra.op = kAllocRestoreAlloc; ra.cta_slot = Env::ctaSlotOf(0);
        e.core.alloc(ra);
      }
      e.step();
      bool dm = false, rm = false;
      for (const RatMap &m : e.log.back().maps) (m.direction ? rm : dm) = true;
      together = dm && rm;
      e.log.clear();
    }
    // Run on, so a bench sees both maps leave its queue.
    if (together)
      for (unsigned k = 0; k != 20; ++k) { e.step(); e.log.clear(); }
    for (const std::string &x : e.errors) EXPECT(false, "offset %u: %s", d, x.c_str());
  }
  EXPECT(together, "no restore offset put a restore's map beside a demotion's");
}

/// A consumer final long before its producer: an SFU op of 30 cycles,
/// bypassed to a lane op that issues at 9 and is final at 16, then waits on
/// its row until the SFU op confirms. ooe_rs leads that confirmation from
/// the lane op's final bit alone (OA's response OI-61): its bench's no-fin
/// control is caught here.
void testFinalBeforeProducer() {
  g_test = "final-before-producer";
  Config c = groupConfig();
  c.unit_lat[4] = 30;
  Env e(c, 13);
  std::vector<Op> p;
  Op f; f.k = kSfu; f.dst = 2; f.src[0] = 1; f.nsrc = 1; p.push_back(f);
  Op l; l.k = kLane; l.dst = 3; l.src[0] = 2; l.nsrc = 1; p.push_back(l);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  e.finish();
  EXPECT(e.core.counters["errors"] == 0, "errors");
  EXPECT(e.core.freeGprs() + e.core.heldGprs(0) == c.phys_regs, "register leak");
}

/// A squash that reaches loads whose wake timers have saturated: the
/// mispredicted branch waits on a chain of SFU ops, nearly fifty cycles,
/// while the wrong path's loads issue at once and wait longer still for
/// their completions. ooe_wake clocks such a timer only on the squash's
/// lead (OA's responses OI-58, OI-62): its bench's no-sq-lead control is
/// caught here.
void testSquashSaturated() {
  g_test = "squash-saturated";
  Config c = baseConfig();
  c.l1_spec = false;
  Env e(c, 11);
  e.miss_extra = 150;              // wrong-path loads outstanding past saturation
  std::vector<Op> p;
  for (unsigned i = 0; i != 4; ++i) {
    Op f; f.k = kSfu; f.dst = 2 + i; f.src[0] = 1 + i; f.nsrc = 1; p.push_back(f);
  }
  Op s; s.k = kSetp; s.pdst = 1; s.src[0] = 5; s.nsrc = 1; p.push_back(s);
  Op b; b.k = kBranch; b.pguard = 1; b.taken = true; b.pred_taken = false; p.push_back(b);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  e.finish();
  EXPECT(e.core.counters["errors"] == 0, "errors");
  EXPECT(e.core.counters["squash.entries"] > 0, "nothing was squashed");
  EXPECT(e.core.counters["branch.mispredict"] == 1, "mispredicts");
  EXPECT(e.core.freeGprs() + e.core.heldGprs(0) == c.phys_regs, "register leak");
}

void testKill() {
  g_test = "kill";
  Config c = baseConfig();
  c.l1_spec = false;
  Env e(c);
  e.keep_log = true;
  e.miss_extra = 50;
  std::vector<Op> p;
  for (unsigned i = 0; i != 3; ++i) { Op ld; ld.k = kLoad; ld.dst = i; ld.nsrc = 1; p.push_back(ld); }
  for (unsigned i = 0; i != 8; ++i) { Op a; a.k = kLane; a.dst = 4; a.src[0] = i % 3; a.nsrc = 1; p.push_back(a); }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  for (unsigned k = 0; k != 20; ++k) e.step();
  e.core.kill(1u, 2);
  uint64_t ack = 0, notice = 0, last_cmpl = 0;
  for (unsigned k = 0; k != 200; ++k) {
    if (!e.cmpls.empty()) last_cmpl = e.cmpls.rbegin()->first;
    e.step();
    for (const Redirect &r : e.log.back().redirects) if (r.epoch_only) notice = e.t - 1;
    for (unsigned a : e.log.back().kill_acks) { EXPECT(a == 2, "ack epoch %u", a); if (!ack) ack = e.t - 1; }
  }
  EXPECT(ack && notice && ack >= notice + c.redirect_lat, "ack %llu notice %llu (V-57)",
         (unsigned long long)ack, (unsigned long long)notice);
  EXPECT(ack >= last_cmpl, "acked at %llu before the memops completed at %llu (V-28)",
         (unsigned long long)ack, (unsigned long long)last_cmpl);
  EXPECT(e.core.freeGprs() == c.phys_regs, "kill left %zu free", e.core.freeGprs());
  for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
}

void testFault() {
  g_test = "fault";
  Config c = baseConfig();
  c.l1_spec = false;
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  // The second op came from DEC with a fault (TI's 75b6a19: the uop's cause).
  for (unsigned i = 0; i != 3; ++i) { Op a; a.k = kLane; a.dst = i; a.nsrc = 1; a.cause = i == 1 ? 2 : 0; p.push_back(a); }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  unsigned faults = 0, cause = 0;
  for (unsigned k = 0; k != 100; ++k) {
    e.step();
    for (const Status &s : e.log.back().status) faults += s.fault_taken;
    for (const Fault &f : e.log.back().faults) cause = f.cause;
  }
  EXPECT(cause == 2, "cause %u, want DEC's F-ILLEGAL (2)", cause);
  EXPECT(faults == 1, "fault_taken %u times", faults);
  EXPECT(e.w[0].retired.size() == 1, "%zu retired; V-24 stops at the fault", e.w[0].retired.size());
  e.core.kill(1u, 1);
  for (unsigned k = 0; k != 20; ++k) e.step();
  EXPECT(e.core.freeGprs() == c.phys_regs, "kill after a fault left %zu free", e.core.freeGprs());
  for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  // OA 690's control, cause-stray: each stray field on the fault uop fails
  // the input assertion.
  bool caught = true;
  for (unsigned stray = 1; stray != 5; ++stray) {
    Env f(c);
    std::vector<Op> q = p;
    q[1].stray = stray;
    f.launch(0, 0, q);
    for (unsigned k = 0; k != 100; ++k) f.step();
    bool hit = false;
    for (const std::string &x : f.errors) hit = hit || x.find("OA 690") != std::string::npos;
    caught = caught && hit;
  }
  std::printf("  %-24s %s\n", "control cause-stray", caught ? "caught" : "MISSED");
  EXPECT(caught, "a fault uop with a stray field should fail (OA 690)");
}

/// ROB slice 4 (OI-125): rename-time faults in four sectioned warps, one a
/// slot, each in its own code window (pc[47:32]), at a different place in
/// its program, behind a load in one, with a second fault behind the first
/// in another, and with partial group masks: each warp takes its first
/// fault once, with its cause, pc and lanes, and retires what is older.
/// test/ooe/rob_tb.cpp compares the ROB's fault record with these.
void testSectionFaults() {
  g_test = "sections: rename-time faults in four warps";
  Config c = baseConfig();
  c.sectioned = true;
  c.l1_spec = false;
  Env e(c);
  e.keep_log = true;
  const unsigned at[4] = {0, 2, 1, 3}, cause[4] = {2, 1, 2, 1};
  const uint32_t mask[4] = {kFullMask, 0x0000ffffu, 0x00ff00ffu, 0x80000001u};
  for (unsigned w = 0; w != 4; ++w) {
    std::vector<Op> p;
    for (unsigned i = 0; i != 5; ++i) {
      Op a;
      a.k = (w == 1 && i == 0) ? kLoad : kLane;
      a.dst = i;
      a.nsrc = 1;
      a.src[0] = i ? i - 1 : 0;
      a.pc_hi = 0x1234u * (w + 1);
      a.mask = mask[w];
      if (i == at[w]) a.cause = cause[w];
      if (w == 2 && i == 3) a.cause = 1;   // a second fault, never taken
      p.push_back(a);
    }
    Op ex; ex.k = kExit; ex.pc_hi = 0x1234u * (w + 1); p.push_back(ex);
    e.launch(w, w, p);
  }
  std::vector<unsigned> taken(4, 0), got(4, 0);
  std::vector<uint64_t> pc(4, 0);
  std::vector<uint32_t> lanes(4, 0);
  for (unsigned k = 0; k != 300; ++k) {
    e.step();
    for (const Fault &f : e.log.back().faults)
      if (f.warp < 4) { ++taken[f.warp]; got[f.warp] = f.cause; pc[f.warp] = f.pc; lanes[f.warp] = f.lane_mask; }
  }
  for (unsigned w = 0; w != 4; ++w) {
    EXPECT(taken[w] == 1, "warp %u took %u faults", w, taken[w]);
    EXPECT(got[w] == cause[w], "warp %u: cause %u, want %u", w, got[w], cause[w]);
    EXPECT((pc[w] >> 32) == 0x1234u * (w + 1), "warp %u: pc %llx", w, (unsigned long long)pc[w]);
    EXPECT(lanes[w] == mask[w], "warp %u: lanes %08x, want %08x", w, lanes[w], mask[w]);
    EXPECT(e.warpOf(w)->retired.size() == at[w], "warp %u: %zu retired, want %u", w, e.warpOf(w)->retired.size(), at[w]);
  }
  e.core.kill(0xfu, 1);
  for (unsigned k = 0; k != 40; ++k) e.step();
  EXPECT(e.core.freeGprs() == c.phys_regs, "kill after the faults left %zu free", e.core.freeGprs());
  for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
}

/// OI-84 (OA's rev 264): four warps, each with an atomic pair at its head
/// again and again, CASes and RMWs, so every round-0 head is a first slot.
/// Under OI-79 (b)'s rounds each pair's second falls past the width and
/// the cut takes nothing, cycle after cycle; under (a) a pair's second
/// takes the lane after its first, and every warp finishes.
// control: pair-rounds (inject_pair_rounds), which must not finish.
void testPairHeads(bool control = false) {
  g_test = "atomic pairs at four heads";
  Config c = baseConfig();
  c.l1_spec = false;
  c.inject_pair_rounds = control;
  Env e(c, 9);
  for (unsigned w = 0; w != 4; ++w) {
    std::vector<Op> p;
    for (unsigned i = 0; i != 6; ++i) {
      Op x; x.k = kAtomic; x.dst = 4 + (i & 1); x.src[0] = 5; x.src[1] = 6;
      if ((i + w) % 2) {
        x.cas = true; x.nsrc = 2; x.csrc[0] = 7; x.csrc[1] = 8; x.ncsrc = 2;
      } else {
        x.src[2] = 7; x.nsrc = 3;
      }
      p.push_back(x);
    }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(w * 5, w, p);
  }
  e.finish();
  if (control) return;
  EXPECT(e.core.counters["rename.cas_pair"] == 24, "%llu atomic pairs renamed, want 24",
         (unsigned long long)e.core.counters["rename.cas_pair"]);
}

/// OI-79 (b)'s cut: two warps, one of predicate writes, one of a lane op
/// and a CAS again and again, so a CAS's first slot often takes the cycle's
/// last lane and its second would be the next's; the take stops before the
/// first. Neither warp writes enough GPRs or MIU rows for the cycle's ports
/// to bind (OI-80), so go_tb holds the RTL's cut to the model's.
// control: OI-80's liveness rule dropped (inject_no_first_need), which must
// fail: both warps a CAS stream from two MIU rows in all, so the equal split
// gives each one and a pair needs two (A1's and A3's, OI-80 (d)); only the
// rotation's reserve lets a pair through, and without it neither warp moves.
void testPairCut(bool control = false) {
  g_test = "CAS pair cut";
  Config c = baseConfig();
  c.l1_spec = false;
  c.inject_no_first_need = control;
  if (control) c.rs_miu = 2;
  Env e(c, 5);
  std::vector<Op> a, b;
  if (control)
    for (unsigned i = 0; i != 12; ++i) {
      Op x; x.k = kAtomic; x.cas = true; x.dst = 4; x.src[0] = 5; x.src[1] = 6; x.nsrc = 2;
      x.csrc[0] = 7; x.csrc[1] = 8; x.ncsrc = 2; a.push_back(x);
    }
  else
    for (unsigned i = 0; i != 60; ++i) { Op s; s.k = kSetp; s.pdst = 1 + i % 3; s.nsrc = 2; a.push_back(s); }
  for (unsigned i = 0; i != 12; ++i) {
    Op l; l.k = kLane; l.dst = 3; l.nsrc = 1; b.push_back(l);
    Op x; x.k = kAtomic; x.cas = true; x.dst = 4; x.src[0] = 5; x.src[1] = 6; x.nsrc = 2;
    x.csrc[0] = 7; x.csrc[1] = 8; x.ncsrc = 2; b.push_back(x);
  }
  Op ex; ex.k = kExit;
  a.push_back(ex);
  b.push_back(ex);
  e.launch(0, 0, a);
  e.launch(1, 1, b);
  e.finish();
  if (control) return;
  EXPECT(e.core.counters["rename.pair_cut"] > 0, "no take was cut before a pair (%llu pairs)",
         (unsigned long long)e.core.counters["rename.cas_pair"]);
  EXPECT(e.core.counters["stall.rename_ports"] == 0, "the cycle's ports bound %llu times",
         (unsigned long long)e.core.counters["stall.rename_ports"]);
}

/// Every barrier report a run sent, in order.
std::vector<Bar> barsOf(const Env &e) {
  std::vector<Bar> v;
  for (const Outputs &o : e.log) v.insert(v.end(), o.bars.begin(), o.bars.end());
  return v;
}

/// Barriers (TI-40, TI-41; AR's revs 161-164, OA's revs 200-204): every
/// arrive, wait and exit is reported at its retire. A converged wait (FET's
/// all_waiting) is reported held and holds rename behind it until SYU's
/// ccv_syu_ooe_rel; a diverged one holds nothing (FET parks its lanes), nor
/// does an arrive, whose guard lanes come back on its done. The control
/// bar-no-hold drops the hold, so a younger uop issues before the release.
/// Both report forms run (OA 450): direct, and bar_pend's held report and
/// one-a-cycle send; the control counts as caught only if both catch it.
void testBarrier() {
  bool caught_all = true;
  for (const unsigned pend : {0u, 1u})
  for (const bool control : {false, true}) {
    g_test = control ? (pend ? "barrier held, bar_pend (control)" : "barrier held (control)")
                     : (pend ? "barrier held, bar_pend" : "barrier held");
    Config c = baseConfig();
    c.l1_spec = false;
    c.bar_pend = pend;
    c.bar_buf_depth = pend ? 2 : 0;   // ooe_rob_w's side buffer with bar_pend (OA 448 (3))
    c.inject_bar_no_hold = control;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
    Op b; b.k = kBarrier; p.push_back(b);
    Op d; d.k = kLane; d.dst = 2; d.nsrc = 1; p.push_back(d);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    for (unsigned k = 0; k != 40; ++k) e.step();
    std::vector<Bar> v = barsOf(e);
    const bool held = v.size() == 1 && v[0].kind == kBarWait && v[0].held;
    const bool younger = issueCount(e, 3) != 0;
    if (control) {
      const bool caught = younger || !held;
      caught_all = caught_all && caught;
      if (pend) std::printf("  %-24s %s\n", "control bar-no-hold", caught_all ? "caught" : "MISSED");
      EXPECT(caught, "dropping the hold should let a younger uop issue");
      continue;
    }
    EXPECT(held, "%zu reports, want one held wait", v.size());
    if (!v.empty()) {
      EXPECT(v[0].barrier_id == 3, "barrier id %u", v[0].barrier_id);
      EXPECT(v[0].issue_mask == kFullMask && v[0].guard_mask == ~0u, "masks %08x %08x", v[0].issue_mask, v[0].guard_mask);
    }
    EXPECT(!younger, "a uop younger than the held wait issued before release (V-09)");
    EXPECT(issueCount(e, 2) == 0, "an unguarded wait issued: it completes without issue, as exit");
    EXPECT(e.w[0].retired.size() == 2, "retired %zu before release: the wait retires", e.w[0].retired.size());
    e.core.barRelease(1u);
    e.finish();
    v = barsOf(e);
    EXPECT(v.size() == 2 && v[1].kind == kBarExit && v[1].issue_mask == kFullMask, "%zu reports, want the exit's", v.size());
    EXPECT(e.core.counters["bar.release"] == 1, "releases %llu", (unsigned long long)e.core.counters["bar.release"]);
  }
  {
    // A diverged wait: reported, not held; a release before it is stale.
    g_test = "barrier diverged";
    Config c = baseConfig();
    c.l1_spec = false;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op b; b.k = kBarrier; b.aw = false; p.push_back(b);
    Op d; d.k = kLane; d.dst = 2; d.nsrc = 1; p.push_back(d);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.core.barRelease(1u);
    e.finish();
    const std::vector<Bar> v = barsOf(e);
    EXPECT(v.size() == 2 && v[0].kind == kBarWait && !v[0].held,
           "%zu reports, want an unheld wait", v.size());
    EXPECT(e.core.counters["hold.barrier"] == 0, "a diverged wait held rename");
    EXPECT(e.core.counters["bar.release_dropped"] == 1, "the stale release was not dropped");
  }
  for (const bool guarded : {false, true}) {
    // bar.arrive: no hold; a guarded one's guard lanes from its done.
    g_test = "barrier arrive";
    Config c = baseConfig();
    c.l1_spec = false;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op b; b.k = kBarrier; b.arrive = true; b.guard = guarded; b.lanes = 0x00ff00ff; p.push_back(b);
    Op d; d.k = kLane; d.dst = 2; d.nsrc = 1; p.push_back(d);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    const std::vector<Bar> v = barsOf(e);
    EXPECT(v.size() == 2 && v[0].kind == kBarArrive && !v[0].held, "%zu reports, want an arrive", v.size());
    if (!v.empty())
      EXPECT(v[0].guard_mask == (guarded ? 0x00ff00ffu : ~0u), "guard lanes %08x", v[0].guard_mask);
    EXPECT(e.core.counters["hold.barrier"] == 0, "an arrive held rename");
    EXPECT(issueCount(e, 1) == (guarded ? 1u : 0u), "the arrive issued %u times: only a guarded one goes to RCU",
           issueCount(e, 1));
  }
  {
    // wait.phase: its expected phases from its done; held as a wait.
    g_test = "barrier wait.phase";
    Config c = baseConfig();
    c.l1_spec = false;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op b; b.k = kBarrier; b.phase = true; b.lanes = 0x5555aaaa; p.push_back(b);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    for (unsigned k = 0; k != 40; ++k) e.step();
    const std::vector<Bar> v = barsOf(e);
    EXPECT(v.size() == 1 && v[0].kind == kBarWaitPhase && v[0].held && v[0].phase_mask == 0x5555aaaa,
           "%zu reports, want a held wait.phase", v.size());
    e.core.barRelease(1u);
    e.finish();
  }
}

/// A demotion of a warp held behind a retired converged wait (TI-40, AR's
/// rev 164): its rewind beat sets rewind_held, and held_long for a 32-bit
/// wait, at the PC past the wait, whether a younger uop waits in the
/// decode queue or nothing does. The control beat-unheld drops the flag.
/// ROB slice 5's barrier side buffer (bar_buf_depth): a slot's next barrier
/// op (arrive, wait, exit) waits at rename while that many are unretired;
/// the reports are the same, in the same order. Three arrives and the exit
/// behind a long SFU op fill a depth of 2.
void testBarBufDepth() {
  g_test = "bar_buf_depth";
  std::vector<std::vector<unsigned>> kinds;
  for (const unsigned depth : {0u, 2u}) {
    Config c = baseConfig();
    c.l1_spec = false;
    c.bar_buf_depth = depth;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op a; a.k = kSfu; a.dst = 1; a.nsrc = 1; p.push_back(a);
    for (int k = 0; k != 3; ++k) { Op b; b.k = kBarrier; b.arrive = true; p.push_back(b); }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    std::vector<unsigned> kk;
    for (const Bar &b : barsOf(e)) kk.push_back(b.kind);
    kinds.push_back(kk);
    const unsigned long long st = e.core.counters["stall.bar_buf"];
    std::printf("  bar_buf_depth %u: %zu reports, stall.bar_buf %llu\n", depth, kk.size(), st);
    EXPECT(kk.size() == 4, "%zu reports, want 3 arrives and the exit", kk.size());
    EXPECT(depth ? st != 0 : st == 0, "depth %u: stall.bar_buf %llu", depth, st);
  }
  EXPECT(kinds[0] == kinds[1], "the side buffer changed the reports");
}

// OA 448 (2) B: a pending report register per slot, one picked a cycle,
// rotating. The reports per warp must match the direct pick's, in order.
void testBarPend() {
  for (const bool control : {false, true}) {
    g_test = control ? "bar_pend (control)" : "bar_pend";
    std::vector<std::vector<unsigned>> per[2];
    unsigned long long st = 0;
    for (const unsigned pend : {0u, 1u}) {
      Config c = baseConfig();
      c.l1_spec = false;
      c.bar_pend = pend;
      c.inject_bar_pend_overwrite = control && pend;
      Env e(c);
      e.keep_log = true;
      if (control && pend) g_quiet = true;
      for (unsigned w = 0; w != 3; ++w) {
        std::vector<Op> p;
        Op a; a.k = kSfu; a.dst = 1; a.nsrc = 1; p.push_back(a);
        for (int k = 0; k != 3; ++k) { Op b; b.k = kBarrier; b.arrive = true; p.push_back(b); }
        Op ex; ex.k = kExit; p.push_back(ex);
        e.launch(w, w, p);
      }
      const int saved = g_fail;
      e.finish();
      if (control && pend) { g_quiet = false; g_fail = saved; }
      per[pend].assign(3, {});
      for (const Bar &b : barsOf(e)) if (b.warp < 3) per[pend][b.warp].push_back(b.kind);
      if (pend) st = e.core.counters["stall.bar_pend"];
    }
    unsigned n0 = 0, n1 = 0;
    for (unsigned w = 0; w != 3; ++w) { n0 += per[0][w].size(); n1 += per[1][w].size(); }
    if (control) {
      const bool caught = per[0] != per[1];
      std::printf("  %-24s %s\n", "control bar-pend-overwrite", caught ? "caught" : "MISSED");
      EXPECT(caught, "an overwritten pending report should lose a report");
      continue;
    }
    std::printf("  bar_pend: %u reports (direct %u), stall.bar_pend %llu\n", n1, n0, st);
    EXPECT(n0 == 12, "direct pick: %u reports, want 12", n0);
    EXPECT(st != 0, "bar_pend never stopped retire");
    EXPECT(per[0] == per[1], "bar_pend changed a warp's reports");
  }
}

/// AR 395 / OA 457: a straggler, a uop of the demotion's epoch arriving
/// after the walk began, is walked on arrival: a beat for its lanes the walk
/// had not covered, then dropped, its decode-queue slot (FET's credit) freed
/// no earlier than decq_credit_delay after the beat leaves. With and
/// without the streaming walk. Controls: no-straggler-walk (no beat, the
/// lanes lost) and straggler-early-credit (freed before the beat leaves).
/// Returns whether the case held.
static bool stragglerCase(bool walk, unsigned delay, bool no_walk, bool early) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.demote_walk = walk;
  c.decq_credit_delay = delay;
  c.straggler_walk = !no_walk;
  c.inject_straggler_early_credit = early;
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  Op a; a.k = kSfu; a.dst = 1; a.nsrc = 1; a.mask = 0x0000ffffu; p.push_back(a);
  for (int k = 0; k != 4; ++k) { Op d; d.k = kLane; d.dst = 2 + k; d.nsrc = 1; d.src[0] = 1; d.mask = 0x0000ffffu; p.push_back(d); }
  e.launch(0, 0, p);
  for (unsigned k = 0; k != 12; ++k) e.step();
  const unsigned old_epoch = e.warpOf(0)->epoch;
  e.core.demote(0);
  e.step();
  e.step();
  Op o; o.k = kLane; o.dst = 9; o.nsrc = 1; o.mask = 0xffff0000u;
  const uint64_t tid = 0xfff0;
  const unsigned q0 = e.core.decqOf(0);
  e.core.uop(makeUop(o, 0, tid, old_epoch, 0));
  const bool queued = e.core.decqOf(0) == q0 + 1;
  int64_t beat = -1, freed = -1;
  for (unsigned k = 0; k != 60; ++k) {
    e.step();
    for (const Redirect &r : e.log.back().redirects)
      if (r.rewind && r.taken_mask == 0xffff0000u && beat < 0) beat = int64_t(e.t);
    if (queued && freed < 0 && e.core.decqOf(0) == q0) freed = int64_t(e.t);
  }
  // e.t after a step is the cycle after the one that sent; the slot frees
  // in the cycle whose step drops it.
  const int64_t leave = beat + int64_t(c.redirect_send_lag);
  const bool ok = queued && beat >= 0 && freed >= 0 && freed >= leave + int64_t(delay);
  if (!no_walk && !early)
    EXPECT(ok, "walk %d delay %u: queued %d, beat leaves %lld, freed %lld", walk, delay, queued,
           (long long)leave, (long long)freed);
  return ok;
}

void testStraggler() {
  g_test = "straggler";
  unsigned n = 0;
  for (const bool walk : {false, true})
    for (const unsigned delay : {0u, 3u}) n += stragglerCase(walk, delay, false, false);
  std::printf("  straggler walk: %u of 4 cases beat, then free\n", n);
  const int before = g_fail;
  g_quiet = true;
  const bool c1 = !stragglerCase(true, 3, true, false) && !stragglerCase(false, 3, true, false);
  const bool c2 = !stragglerCase(true, 3, false, true) && !stragglerCase(false, 3, false, true);
  g_quiet = false;
  g_fail = before;
  std::printf("  %-24s %s\n", "control no-straggler-walk", c1 ? "caught" : "MISSED");
  EXPECT(c1, "an epoch-dropped straggler should lose its lanes' beat");
  std::printf("  %-24s %s\n", "control straggler-early-credit", c2 ? "caught" : "MISSED");
  EXPECT(c2, "a straggler freed before its beat leaves should fail");
}

void testBarrierDemote() {
  for (const bool control : {false, true}) {
    for (const bool tail : {true, false}) {
      g_test = control ? "barrier demote (control)" : "barrier demote";
      Config c = baseConfig();
      c.l1_spec = false;
      c.inject_beat_unheld = control;
      Env e(c);
      e.keep_log = true;
      std::vector<Op> p;
      Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
      Op b; b.k = kBarrier; p.push_back(b);
      if (tail) { Op d; d.k = kLane; d.dst = 2; d.nsrc = 1; p.push_back(d); }
      e.launch(0, 0, p);
      for (unsigned k = 0; k != 40; ++k) e.step();
      uint64_t wait_pc = 0;
      for (const Outputs &o : e.log)
        for (const Bar &x : o.bars) wait_pc = 0x1000 + 4 * (x.tid & 0xffff);
      e.core.demote(0);
      std::vector<Redirect> beats;
      for (unsigned k = 0; k != 40; ++k) {
        e.step();
        for (const Redirect &r : e.log.back().redirects) if (r.rewind) beats.push_back(r);
      }
      const bool flagged = beats.size() == 1 && beats[0].rewind_held && beats[0].held_long &&
                           beats[0].own_pc == !tail;
      if (control) {
        if (tail) {
          std::printf("  %-24s %s\n", "control beat-unheld", !flagged ? "caught" : "MISSED");
          EXPECT(!flagged, "dropping the flag should leave the beat unheld");
        }
        continue;
      }
      EXPECT(wait_pc, "no wait report");
      EXPECT(flagged, "%zu beats, want one with rewind_held, held_long, and own_pc iff nothing follows",
             beats.size());
      if (!beats.empty()) {
        EXPECT(beats[0].target_pc == wait_pc + 4, "beat at %llx, the wait at %llx",
               (unsigned long long)beats[0].target_pc, (unsigned long long)wait_pc);
        EXPECT(beats[0].taken_mask == kFullMask, "beat lanes %08x", beats[0].taken_mask);
      }
      EXPECT(e.core.counters["demote.held_wait"] == 1, "the demotion did not see the held wait");
      EXPECT(e.core.counters["errors"] == 0, "errors");
    }
  }
}

/// The barrier demotion timer (TI-40): from a held wait's retire, or a
/// marked uop's that leaves the ROB empty, the trigger fires once the ROB
/// has stayed empty past demote_barrier; a younger uop's arrival stops it.
/// Parked idle (FA-30, OA 711): a wait marked all_waiting with final_exit
/// holds nothing (FET parks the warp idle), so it is reported unheld and a
/// younger uop issues with no release. final_exit without all_waiting on a
/// wait, and all_waiting with no final_exit on serial 6 or 7, are protocol
/// errors. The control parked-idle-hold holds rename on it as a converged
/// wait: the younger uop never issues.
void testParkedIdle() {
  for (const bool control : {false, true}) {
    g_test = control ? "parked idle (control)" : "parked idle";
    Config c = baseConfig();
    c.l1_spec = false;
    c.inject_parked_idle_hold = control;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
    Op b; b.k = kBarrier; b.final = true; p.push_back(b);
    Op d; d.k = kLane; d.dst = 2; d.nsrc = 1; p.push_back(d);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    for (unsigned k = 0; k != 60; ++k) e.step();
    std::vector<Bar> v = barsOf(e);
    const bool younger = issueCount(e, 3) != 0;
    if (control) {
      std::printf("  %-24s %s\n", "control parked-idle-hold", younger ? "MISSED" : "caught");
      EXPECT(!younger, "holding rename on a parked-idle wait should stop the younger uop");
      continue;
    }
    // Nothing holds, so the exit retires too: an unheld wait, then the exit's.
    EXPECT(v.size() == 2 && v[0].kind == kBarWait && !v[0].held && v[1].kind == kBarExit,
           "%zu reports (first kind %d held %d), want an unheld wait and the exit's", v.size(),
           v.empty() ? -1 : int(v[0].kind), v.empty() ? -1 : int(v[0].held));
    EXPECT(younger, "a uop younger than a parked-idle wait waited for a release");
    EXPECT(e.core.counters["hold.barrier"] == 0, "a parked-idle wait held rename");
    EXPECT(e.core.counters["errors"] == 0, "errors");
  }
  // Protocol errors: a barrier with final_exit and no all_waiting; a marked
  // timed and a marked monitored wait without final_exit.
  for (const unsigned mode : {0u, 1u, 2u}) {
    g_test = "parked idle, protocol error";
    Config c = baseConfig();
    c.l1_spec = false;
    Env e(c);
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
    if (mode == 0) { Op b; b.k = kBarrier; b.aw = false; b.final = true; p.push_back(b); }
    else { Op w; w.k = kWait; w.mwait = mode == 2; w.nsrc = 1; w.mark = true; p.push_back(w); }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    for (unsigned k = 0; k != 60; ++k) e.step();
    EXPECT(e.core.counters["errors"] != 0, "mode %u: no protocol error", mode);
  }
}

/// A barrier init (OI-424, SI-12): serial 9 completes in OOE without
/// issue and is reported at retire as kind 7, barrier_id imm[5:0] and
/// init_count imm[15:6] on phase_mask, with nothing held and no error.
void testBarInit() {
  g_test = "barrier init";
  Config c = baseConfig();
  c.l1_spec = false;
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
  Op b; b.k = kBarInitOp; b.chw = 5u | 37u << 6; p.push_back(b);   // bar.init #5, 37
  Op z; z.k = kBarInitOp; z.chw = 1023u << 6; p.push_back(z);      // bar.init #0, 1023
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  for (unsigned k = 0; k != 60; ++k) e.step();
  std::vector<Bar> v = barsOf(e);
  EXPECT(v.size() == 3, "%zu reports, want two inits and the exit's", v.size());
  if (v.size() == 3) {
    EXPECT(v[0].kind == kBarInit && v[0].barrier_id == 5 && v[0].phase_mask == 37 && !v[0].held,
           "first: kind %u id %u count %u held %d, want kind 7 id 5 count 37", v[0].kind, v[0].barrier_id, v[0].phase_mask,
           int(v[0].held));
    EXPECT(v[1].kind == kBarInit && v[1].barrier_id == 0 && v[1].phase_mask == 1023, "second: kind %u id %u count %u, want 7 0 1023",
           v[1].kind, v[1].barrier_id, v[1].phase_mask);
    EXPECT(v[2].kind == kBarExit, "third: kind %u, want the exit's", v[2].kind);
  }
  EXPECT(issueCount(e, 2) == 0 && issueCount(e, 3) == 0, "a barrier init issued (%u, %u)", issueCount(e, 2), issueCount(e, 3));
  EXPECT(e.core.counters["bar.report.init"] == 2, "bar.report.init %llu", (unsigned long long)e.core.counters["bar.report.init"]);
  EXPECT(e.core.counters["errors"] == 0, "errors");
}

/// A monitor arm (OI-425, OA 704): serial 8 completes in OOE without issue
/// (TI-946 (a)), as a barrier init does, and is reported at retire as kind
/// 6, barrier_id and phase_mask 0, before the younger mwait's kind 5 and the
/// exit's, in program order. The control holds the monitor's report past
/// the mwait's; the per-warp program-order check on ccv_ooe_syu_bar
/// ("OI-425:") must fire.
bool monitorReport(bool control) {
  g_test = control ? "monitor report (control: monitor-reorder)" : "monitor report";
  Config c = baseConfig();
  c.l1_spec = false;
  c.inject_bar_monitor_reorder = control;
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
  Op m; m.k = kMonitorOp; p.push_back(m);
  Op w; w.k = kWait; w.mwait = true; w.src[0] = 1; w.nsrc = 1; w.lanes = 0x40; p.push_back(w);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  for (unsigned k = 0; k != 80; ++k) e.step();
  bool named = false;
  for (const std::string &s : e.errors) named = named || s.find("OI-425:") != std::string::npos;
  if (control) return named;
  std::vector<Bar> v = barsOf(e);
  EXPECT(v.size() == 3, "%zu reports, want the monitor's, the mwait's and the exit's", v.size());
  if (v.size() == 3) {
    EXPECT(v[0].kind == kBarMonitor && v[0].barrier_id == 0 && v[0].phase_mask == 0 && !v[0].held,
           "first: kind %u id %u phase %08x held %d, want kind 6, 0, 0", v[0].kind, v[0].barrier_id, v[0].phase_mask,
           int(v[0].held));
    EXPECT(v[1].kind == kBarMWait && v[1].phase_mask == 0x40, "second: kind %u bound %08x, want 5 00000040", v[1].kind,
           v[1].phase_mask);
    EXPECT(v[2].kind == kBarExit, "third: kind %u, want the exit's", v[2].kind);
    EXPECT(v[0].tid < v[1].tid && v[1].tid < v[2].tid, "reports out of program order");
  }
  EXPECT(issueCount(e, 2) == 0, "a monitor arm issued (%u); it completes in OOE (TI-946 (a))", issueCount(e, 2));
  EXPECT(e.core.counters["bar.report.monitor"] == 1, "bar.report.monitor %llu",
         (unsigned long long)e.core.counters["bar.report.monitor"]);
  EXPECT(!named && e.core.counters["errors"] == 0, "errors");
  return named;
}

void testMonitorReport() {
  monitorReport(false);
  const bool caught = monitorReport(true);
  std::printf("  %-24s %s\n", "control monitor-reorder", caught ? "caught" : "MISSED");
  g_test = "monitor report (control: monitor-reorder)";
  EXPECT(caught, "a monitor report sent after the younger mwait's must fail the OI-425 order check");
}

/// F-BARRIER on a bar.init (OA 733, O-59): an ID at or above the CTA's
/// barrier_count faults at dispatch as a no-op and sends no kind-7 report;
/// one below it reports. The count (imm[15:6]) is not checked here.
void testBarInitFault() {
  for (const bool control : {false, true}) {
    for (const unsigned count : {3u, 4u}) {
      g_test = control ? "bar.init fault (control)" : "bar.init fault";
      Config c = baseConfig();
      c.l1_spec = false;
      c.inject_no_bar_fault = control;
      Env e(c);
      e.keep_log = true;
      std::vector<Op> p;
      Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
      Op b; b.k = kBarInitOp; b.chw = 3u | 1023u << 6; p.push_back(b);   // bar.init #3, 1023
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p, count);
      unsigned inits = 0, faults = 0, cause = 0;
      for (unsigned k = 0; k != 40; ++k) {
        e.step();
        for (const Bar &x : e.log.back().bars) inits += x.kind == kBarInit;
        for (const Fault &f : e.log.back().faults) { ++faults; cause = f.cause; }
      }
      if (control) {
        // The existing no-bar-fault control (OA 733): it must also fail a
        // bar.init case, so this is not a control of its own (IN-131).
        if (count == 3) EXPECT(faults == 0 && inits == 1, "no-bar-fault: dropping the check should send the init");
        continue;
      }
      const bool want_fault = count <= 3;
      EXPECT((faults == 1) == want_fault, "count %u: %u faults", count, faults);
      if (want_fault) {
        EXPECT(cause == kCauseBarrier, "cause %u, want F-BARRIER (%u)", cause, kCauseBarrier);
        EXPECT(inits == 0, "a faulting bar.init reached SYU");
      } else {
        EXPECT(inits == 1, "count %u: %u init reports", count, inits);
      }
      EXPECT(issueCount(e, 2) == 0, "a bar.init issued");
    }
  }
}

void testBarrierTimer() {
  // Held wait; a marked lane op (no start: AR's rev 186); a marked partial
  // exit; a marked partial exit with more behind it. FA-30 (OA 711): a
  // parked-idle wait, serial 2 (4), a timed (5) and a monitored (6) one,
  // marked all_waiting with final_exit, start it; an unmarked timed wait
  // (7) does not.
  for (const unsigned mode : {0u, 1u, 2u, 3u, 4u, 5u, 6u, 7u}) {
    g_test = "barrier timer";
    Config c = baseConfig();
    c.l1_spec = false;
    c.demote_barrier = 30;
    Env e(c);
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
    if (mode == 0) { Op b; b.k = kBarrier; p.push_back(b); }
    else if (mode == 1) { Op m; m.k = kLane; m.dst = 2; m.nsrc = 1; m.mark = true; p.push_back(m); }
    else if (mode == 4) { Op b; b.k = kBarrier; b.final = true; p.push_back(b); }
    else if (mode >= 5) {
      Op w; w.k = kWait; w.mwait = mode == 6; w.nsrc = 1; w.mark = w.final = mode != 7; p.push_back(w);
    }
    else { Op m; m.k = kExit; m.mark = true; p.push_back(m); }
    if (mode == 3) {
      Op d; d.k = kLane; d.dst = 3; d.nsrc = 1; p.push_back(d);
      Op ex; ex.k = kExit; ex.last = ex.final = true; p.push_back(ex);
    }
    e.launch(0, 0, p);
    for (unsigned k = 0; k != 120; ++k) e.step();
    const unsigned long long fired = e.core.counters["demote_trigger.barrier"];
    const bool want = mode == 0 || mode == 2 || mode == 4 || mode == 5 || mode == 6;
    EXPECT(fired == (want ? 1u : 0u), "mode %u: %llu barrier triggers", mode, fired);
    EXPECT(e.core.counters["errors"] == 0, "mode %u: errors", mode);
  }
}

/// sched_attr's 4-bit serial (TI-862 (9)): [2:0] at bits 5:3, [3] at bit 21,
/// above commit_width. Every code round-trips through attr() and
/// SchedAttr::decode with every other field clear and with every other bit
/// set, so no neighbour leaks in. Control: the 3-bit decode it replaced
/// reads monitor arm (8) and barrier init (9) as none (0) and chwidth (1).
void testSerialDecode() {
  g_test = "serial decode";
  for (unsigned ser = 0; ser != 16; ++ser) {
    const uint32_t a = attr(0, 0, 0, 0, 0, 0, 0, ser, 0);
    EXPECT(SchedAttr::decode(a).serial == ser, "serial %u decodes as %u", ser, SchedAttr::decode(a).serial);
    const uint32_t others = ((1u << 22) - 1) & ~(7u << 3) & ~(1u << 21);
    const SchedAttr d = SchedAttr::decode(a | others);
    EXPECT(d.serial == ser && d.commit_width && d.ret && d.lat_class == 7,
           "serial %u with every other bit set decodes as %u", ser, d.serial);
  }
  EXPECT(attr(0, 0, 0, 0, 0, 0, 0, kSerMonitor, 0) == 1u << 21, "monitor arm is bit 21 alone");
  EXPECT(attr(0, 0, 0, 0, 0, 0, 0, kSerBarInit, 0) == (1u << 21 | 1u << 3), "barrier init is bits 21 and 3");
  g_test = "serial decode (control)";
  auto old3 = [](uint32_t a) { return (a >> 3) & 7u; };
  EXPECT(old3(attr(0, 0, 0, 0, 0, 0, 0, kSerMonitor, 0)) == kSerNone &&
             old3(attr(0, 0, 0, 0, 0, 0, 0, kSerBarInit, 0)) == kSerChwidth,
         "control: the 3-bit decode is not caught");
}

/// Timed and monitored waits (TI-802; OA 665-666, OI-386): each reports at
/// retire as bar_kind 4 or 5, its operand (RCU's aux) in phase_mask's
/// wait_count / mwait_bound overlay, never held; the warp's waiting bit then
/// rises, and with the ROB empty past demote_wait the WAIT trigger reports
/// stalled and waiting once. A younger uop's arrival clears the bit first.
/// Controls: wait-count-zero sends the report without its operand, and
/// wait-bit-stuck keeps the bit past the arrival, so the trigger fires.
void testWaitReport() {
  bool caught[4] = {false, true, true, true};   // a control is caught when any of its runs misses a check
  for (const unsigned control : {1u, 2u, 3u}) caught[control] = false;
  for (const unsigned control : {0u, 1u, 2u, 3u}) {
    for (const bool mw : {false, true}) {
      for (const unsigned mode : {0u, 1u, 2u}) {
        const bool moves = mode == 1, guarded = mode == 2;
        g_test = control == 1 ? "wait report (wait-count-zero)" : control == 2 ? "wait report (wait-bit-stuck)"
                 : control == 3 ? "wait report (wait-guard-drop)" : "wait report";
        Config c = baseConfig();
        c.l1_spec = false;
        c.demote_wait = 30;
        c.inject_wait_count_zero = control == 1;
        c.inject_wait_bit_stuck = control == 2;
        c.inject_wait_guard_drop = control == 3;
        Env e(c);
        e.keep_log = true;
        std::vector<Op> p;
        Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
        Op w; w.k = kWait; w.mwait = mw; w.src[0] = 1; w.nsrc = 1; w.lanes = 0x1234;
        w.guard = guarded; w.wguard = 0x00ff00ff; p.push_back(w);
        e.launch(0, 0, p);
        unsigned waits = 0, held = 0, trig = 0, stalled_only = 0;
        uint32_t opnd = ~0u, gmask = 0;
        bool sent_late = false;
        for (unsigned k = 0; k != 200; ++k) {
          // The warp moves on: a younger uop reaches OOE well inside demote_wait.
          if (moves && !sent_late && waits) { Op b; b.k = kLane; b.dst = 2; b.nsrc = 1; e.append(0, b); sent_late = true; }
          e.step();
          for (const Bar &x : e.log.back().bars)
            if (x.kind == (mw ? kBarMWait : kBarTWait)) { ++waits; held += x.held; opnd = x.phase_mask; gmask = x.guard_mask; }
          for (const Status &st : e.log.back().status) {
            if (st.stalled && st.waiting) ++trig;
            else if (st.stalled) ++stalled_only;
          }
        }
        const unsigned want = moves ? 0u : 1u;
        const uint32_t want_g = guarded ? 0x00ff00ffu : ~0u;
        const bool ok = waits == 1 && !held && opnd == 0x1234 && gmask == want_g && trig == want && stalled_only == 0;
        if (control) { caught[control] = caught[control] || !ok; continue; }
        EXPECT(waits == 1 && !held, "%s: %u reports (%u held), want one unheld", mw ? "mwait" : "nanowait", waits, held);
        EXPECT(opnd == 0x1234, "%s: operand %08x, want 00001234", mw ? "mwait" : "nanowait", opnd);
        EXPECT(gmask == want_g, "%s: guard_mask %08x, want %08x", mw ? "mwait" : "nanowait", gmask, want_g);
        EXPECT(trig == want, "%s, %s: %u WAIT triggers, want %u", mw ? "mwait" : "nanowait",
               moves ? "moved on" : "idle", trig, want);
        EXPECT(stalled_only == 0, "%u stalled reports without waiting", stalled_only);
      }
    }
  }
  g_test = "wait report (controls)";
  std::printf("  %-24s %s\n", "control wait-count-zero", caught[1] ? "caught" : "MISSED");
  EXPECT(caught[1], "a wait report without its operand should fail");
  std::printf("  %-24s %s\n", "control wait-bit-stuck", caught[2] ? "caught" : "MISSED");
  EXPECT(caught[2], "a wait bit kept past the next uop should fire the trigger");
  std::printf("  %-24s %s\n", "control wait-guard-drop", caught[3] ? "caught" : "MISSED");
  EXPECT(caught[3], "a guarded wait reporting all lanes should fail (OA 686)");
}

/// F-BARRIER (IS-16, ISA v1.9 O-59): a barrier whose ID is at or above its
/// CTA's allocated count faults at dispatch, cause 9, and never reaches
/// SYU; one below it waits as before. The control drops the check, so the
/// wait goes out and no fault is taken.
void testBarrierFault() {
  for (const bool control : {false, true}) {
    for (const unsigned count : {3u, 4u}) {
      g_test = control ? "barrier fault (control)" : "barrier fault";
      Config c = baseConfig();
      c.l1_spec = false;
      c.inject_no_bar_fault = control;
      Env e(c);
      e.keep_log = true;
      std::vector<Op> p;
      Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
      Op b; b.k = kBarrier; p.push_back(b);     // ID 3
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p, count);
      unsigned bars = 0, faults = 0, cause = 0;
      for (unsigned k = 0; k != 40; ++k) {
        e.step();
        for (const Bar &x : e.log.back().bars) bars += x.kind != kBarExit;
        for (const Fault &f : e.log.back().faults) { ++faults; cause = f.cause; }
      }
      const bool want_fault = count <= 3 && !control;
      if (control) {
        if (count == 3) {
          const bool caught = faults == 0 && bars == 1;
          std::printf("  %-24s %s\n", "control no-bar-fault", caught ? "caught" : "MISSED");
          EXPECT(caught, "dropping the check should send the wait");
        }
        continue;
      }
      EXPECT((faults == 1) == want_fault, "count %u: %u faults", count, faults);
      if (want_fault) {
        EXPECT(cause == kCauseBarrier, "cause %u, want F-BARRIER (%u)", cause, kCauseBarrier);
        EXPECT(bars == 0, "a faulting barrier reached SYU");
      } else {
        EXPECT(bars == 1, "count %u: %u barrier waits", count, bars);
      }
    }
  }
}

/// V-74 (OA's response IS-16): one fault-address register per warp holds
/// the oldest faulting memop's address, whatever order the completions come
/// in, and the fault record reads it at the head. Two loads both fault: in
/// one run the older completes first, in the other the younger. Each must
/// report the older's address and MIU's cause. The control lets every
/// faulting completion write the register, so the younger's, landing
/// second, overwrites the older's, and V-74 must fire. sec runs it
/// sectioned, the configuration test/ooe/rob_tb.cpp compares the ROB's RTL in.
void testMemFault(bool sec = false) {
  for (const bool control : {false, true}) {
    unsigned caught = 0;
    for (const bool younger_first : {false, true}) {
      g_test = sec ? (control ? "sections: mem fault (control)" : "sections: mem fault")
                   : (control ? "mem fault (control)" : "mem fault");
      Config c = baseConfig();
      c.sectioned = sec;
      c.l1_spec = false;
      c.inject_fa_youngest = control;
      Env e(c);
      e.keep_log = true;
      e.safe_lag = 0;   // OA 533: MIU faults these loads, so never holds them sent safe
      // A slow SFU op ahead holds the head, so both completions land before
      // the fault is taken.
      std::vector<Op> p;
      Op sl; sl.k = kSfu; sl.dst = 5; sl.nsrc = 1; p.push_back(sl);
      for (unsigned i = 0; i != 2; ++i) { Op a; a.k = kLoad; a.dst = 1 + i; a.nsrc = 1; a.src[0] = 6; p.push_back(a); }
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p);
      bool marked[3] = {false, false, false};
      std::vector<Fault> faults;
      const int before = g_fail;
      for (unsigned k = 0; k != 120; ++k) {
        // Fault both loads' completions, and delay one so the other lands first.
        std::vector<std::pair<uint64_t, Cmpl>> moved;
        for (auto it = e.cmpls.begin(); it != e.cmpls.end();) {
          const unsigned idx = it->second.rob_tag & 31;
          if (idx >= 1 && idx <= 2 && !marked[idx]) {
            marked[idx] = true;
            Cmpl x = it->second;
            x.status = kCmplFault;
            x.cause = 6;                      // F-ADDR
            x.address = 0x1000 + idx - 1;
            // Older first: both land in one cycle, the older's processed
            // first, before the head can take it. Younger first: two cycles.
            const uint64_t due = younger_first ? (idx == 1 ? 42 : 40) : 40;
            moved.push_back({due, x});
            it = e.cmpls.erase(it);
          } else {
            ++it;
          }
        }
        std::sort(moved.begin(), moved.end(),
                  [](const auto &a, const auto &b) { return (a.second.rob_tag & 31) < (b.second.rob_tag & 31); });
        for (auto &m : moved) e.cmpls.insert(m);
        g_quiet = control;
        e.step();
        g_quiet = false;
        for (const Fault &f : e.log.back().faults) faults.push_back(f);
      }
      if (control) {
        caught += g_fail != before || !e.errors.empty();
        g_fail = before;
        continue;
      }
      for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
      EXPECT(faults.size() == 1, "%zu fault records", faults.size());
      if (!faults.empty()) {
        EXPECT(faults[0].address == 0x1000, "address %#llx, want the older load's 0x1000",
               (unsigned long long)faults[0].address);
        EXPECT(faults[0].cause == 6, "cause %u, want MIU's 6 (F-ADDR)", faults[0].cause);
      }
    }
    if (control) {
      g_test = sec ? "sections: mem fault (control)" : "mem fault (control)";
      // One line for both layouts (check-ooe-unit counts the lines); each
      // layout's catch is still required.
      if (sec) std::printf("  %-24s %s\n", "control fa-youngest", caught ? "caught" : "MISSED");
      EXPECT(caught, "a register taking every completion should break V-74");
    }
  }
}

/// The free list as the RTL builds it (OI-22): allocation from a rotating
/// pointer, so a freed register comes back only once the pointer wraps, and a
/// register freed in a cycle is not allocated until the next.
/// V-59 is an elaboration check: a configuration whose shortest wake is
/// under 3 cycles is refused, since cancel moves one hop a cycle (OA-1).
void testV59() {
  g_test = "v-59";
  Config c = baseConfig();
  EXPECT(c.check().empty(), "the base configuration passes: %s", c.check().c_str());
  c.lat_rcu = 2;
  EXPECT(c.check().rfind("V-59", 0) == 0, "an RCU latency of 2 refused: '%s'", c.check().c_str());
  c = baseConfig();
  c.bypass = true;
  c.lat_lane_byp = 2;
  EXPECT(c.check().rfind("V-59", 0) == 0, "a bypass at 2 refused: '%s'", c.check().c_str());
}

/// OI-51: select reads a registered ready, so a drop reaches it a cycle
/// late. Under misses a warp's dependants are granted on stale bits, and
/// the next hop returns each; select on the lines as they stand never is.
void testReadyReg() {
  g_test = "ready register: stale grants, each replayed";
  for (bool on : {true, false}) {
    uint64_t stale = 0, rstale = 0;
    for (unsigned seed = 1; seed <= 6; ++seed) {
      std::mt19937 rng(seed);
      Config c = baseConfig();
      c.ready_reg = on;
      Env e(c, seed);
      e.miss_pct = 20;
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
      e.finish();
      EXPECT(e.errors.empty(), "%s", e.errors.empty() ? "" : e.errors[0].c_str());
      stale += e.core.counters["select.stale_grant"];
      rstale += e.core.counters["cancel.replay_stale"];
    }
    if (on) EXPECT(stale && rstale && rstale <= stale, "stale grants %llu, their replays %llu",
                   (unsigned long long)stale, (unsigned long long)rstale);
    else EXPECT(!stale && !rstale, "stale grants %llu with no ready register", (unsigned long long)stale);
  }
  // OI-54's control: a stop or miss captured one edge late lets a replayed
  // producer be re-granted inside its dependant's stale window; the
  // dependant, granted on its stale bit, is never replayed and confirms on
  // a result it read too early. The model's OA-17 check must see it.
  // Directed, one warp: a load L that misses by a cycle, a producer P
  // reading it (replayed, then re-granted as L's data lands) and P's
  // dependant D, whose ready register holds P's old line an edge too long.
  // A random hunt found it in one run in 100 to 700, and every change to
  // rename's traffic moved it; this family hits in about one case in 9 of
  // its wider search, and without the injection none of it errs.
  g_test = "ready register: a late capture confirms a stale grant (OI-54's control)";
  const int saved = g_fail;
  bool seen = false;
  auto run = [&](Kind pk, Kind dk, unsigned gap, unsigned extra, bool late, bool &hit, bool &other) {
    Config c = baseConfig();
    c.inject_late_event = late;
    Env e(c, 1);
    e.miss_pct = 100;
    e.miss_extra = extra;
    std::vector<Op> p;
    Op ld; ld.k = kLoad; ld.dst = 1; ld.src[0] = 9; ld.nsrc = 1; p.push_back(ld);
    Op pp; pp.k = pk; pp.dst = 2; pp.src[0] = 1; pp.nsrc = 1; p.push_back(pp);
    for (unsigned i = 0; i != gap; ++i) { Op f; f.k = kLane; f.dst = 12 + i; p.push_back(f); }
    Op dd; dd.k = dk; dd.dst = 3; dd.src[0] = 2; dd.nsrc = 1; p.push_back(dd);
    Op st; st.k = kStore; st.src[0] = 3; st.src[1] = 3; st.nsrc = 2; p.push_back(st);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.core.on_error = [&](const std::string &m) {
      if (m.find("OA-17") != std::string::npos) hit = true;
      else other = true;
    };
    e.launch(0, 0, p);
    g_quiet = true;
    e.finish(5000);
    g_quiet = false;
  };
  bool clean = true;
  for (Kind pk : {kRcuOp, kLane, kSfu})
    for (Kind dk : {kLane, kRcuOp})
      for (unsigned gap = 0; gap != 3 && !seen; ++gap)
        for (unsigned extra = 1; extra != 4 && !seen; ++extra) {
          bool hit = false, other = false;
          run(pk, dk, gap, extra, true, hit, other);
          if (!hit) continue;
          seen = true;
          bool h2 = false, o2 = false;   // the same case, no injection: nothing errs
          run(pk, dk, gap, extra, false, h2, o2);
          clean = !h2 && !o2;
        }
  g_fail = saved;
  EXPECT(seen, "late capture never confirmed a stale grant");
  EXPECT(clean, "the late-event case errs without the injection");
  std::printf("  %-24s %s\n", "control late-event", seen ? "caught" : "MISSED");
}

void testFreeVec() {
  g_test = "free-vec";
  FreeVec f;
  f.reset(8);
  for (unsigned i = 0; i != 3; ++i) EXPECT(f.alloc() == i, "first pass in order");
  EXPECT(f.free(1), "free p1");
  EXPECT(!f.free(1), "a double free is refused");
  EXPECT(f.size() == 6 && f.ready() == 5, "p1 pending until the clock");
  for (unsigned i = 3; i != 8; ++i) EXPECT(f.alloc() == i, "past the freed p1 to the end");
  EXPECT(f.empty(), "p1 not allocatable in the cycle it was freed");
  f.clock();
  EXPECT(f.alloc() == 1, "p1 after the pointer wraps");
  EXPECT(f.empty() && f.size() == 0, "all allocated");
  for (unsigned p : {6u, 2u, 4u}) f.free(p);
  f.clock();
  EXPECT(f.alloc() == 2 && f.alloc() == 4 && f.alloc() == 6, "rotating from p2");
}

/// OA 564 (DA rev 138, PHYS 255): a pool the banks do not divide is built
/// at the next multiple, its top rows held: at 255 names and 4 banks, row
/// 255 (the zero register's index) is never handed out, and 255 rows
/// circulate. The control builds the pool at 256 unheld, so row 255 leaves.
bool freePad(bool control) {
  FreeVec f;
  const unsigned live = control ? 256 : 255;
  f.reset(live, 8, 4, 0, false, true);
  std::deque<unsigned> held;
  bool top = false;
  for (unsigned cyc = 0; cyc != 4000; ++cyc) {
    for (unsigned k = 0; k != 4 && !f.empty(); ++k) {
      const unsigned p = f.alloc();
      top = top || p >= 255;
      held.push_back(p);
    }
    for (unsigned k = 0; k != 4 && held.size() > 200; ++k) {
      f.free(held.front());
      held.pop_front();
    }
    f.clock();
  }
  if (!control) {
    g_test = "free-list pad (OA 564)";
    EXPECT(f.capacity() == 256, "a 255-row pool at 4 banks is built at %u rows, not 256", f.capacity());
    EXPECT(f.rawSize() + held.size() == 255, "%zu free + %zu held, not 255", f.rawSize(), held.size());
  }
  return !top;
}

void testFreePad() {
  freePad(false);
  g_test = "free-list pad (OA 564)";
  EXPECT(freePad(false), "row 255 was allocated from a 255-row pool");
  const bool held = freePad(true);
  std::printf("  %-24s %s\n", "control free-pad", held ? "MISSED" : "caught");
  g_test = "free-list pad (control)";
  EXPECT(!held, "a 256-row pool should hand out row 255");
}

void testChwidth() {
  g_test = "chwidth";
  Config c = baseConfig();
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  Op a; a.k = kChw; p.push_back(a);
  Op d; d.k = kLane; d.dst = 2; d.nsrc = 1; p.push_back(d);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  e.finish();
  for (const Outputs &o : e.log) for (const Issue &i : o.issues)
    if (i.tid == 2)   // AR-24 (d): each operand its own register's width
      EXPECT(i.src_w[0] == 2 && i.dst_w == 0, "the younger op read widths %u (R0) and %u (R2), not the committed 2 and 0",
             i.src_w[0], i.dst_w);
  // The registered hold's split (TI's rev 188): each refusal counted once
  // under its cause, the chwidth's here, summing to the total.
  auto &k = e.core.counters;
  const unsigned long long tot = k["hold.registered"],
      sum = k["hold.registered.inactive"] + k["hold.registered.chwidth"] + k["hold.registered.barrier"] +
            k["hold.registered.other"];
  EXPECT(tot == sum, "hold.registered %llu, its split sums to %llu", tot, sum);
  EXPECT(k["hold.registered.chwidth"] > 0, "no registered hold behind the chwidth (%llu in all)", tot);
  // The head-wait split (TI's rev 193) sums to its total.
  unsigned long long hw = 0;
  for (const char *c : {"rob_full", "load_at_miu", "load_unissued", "store", "mem_other", "branch", "rcu",
                        "lane_unissued", "lane_unconfirmed", "lane_confirmed"})
    hw += k[std::string("retire.head_wait.") + c];
  EXPECT(hw == k["retire.head_wait"] && hw > 0, "retire.head_wait %llu, its split %llu",
         (unsigned long long)k["retire.head_wait"], hw);
  EXPECT(k["retire.slot_cycles"] >= hw, "retire.slot_cycles %llu below retire.head_wait %llu",
         (unsigned long long)k["retire.slot_cycles"], hw);
}

/// V-41 (FET spec rev 28, TI's rev 199): a branch or ret FET predicts taken
/// is right only if every active lane took it. Taken by half its group, it
/// is a mispredict: one redirect, for the lanes that took it (a ret with
/// stay). The control partial-taken counts it right, so nothing redirects.
void testPartialTaken(bool control = false) {
  for (const bool ret : {false, true}) {
      g_test = ret ? "partial taken ret" : "partial taken branch";
      Config c = baseConfig();
      c.l1_spec = false;
      c.inject_partial_taken_ok = control;
      Env e(c, 7);
      e.keep_log = true;
      std::vector<Op> p;
      Op a; a.k = kLane; a.dst = 3; a.nsrc = 1; p.push_back(a);
      Op b; b.k = kBranch; b.taken = b.pred_taken = true; b.tmask = 0x0000ffffu; b.ret = ret; b.ret_to = 0x2468;
      p.push_back(b);
      Op d; d.k = kLane; d.dst = 4; d.nsrc = 1; p.push_back(d);
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p);
      e.finish();
      unsigned n = 0;
      for (const Outputs &o : e.log)
        for (const Redirect &r : o.redirects)
          if (!r.epoch_only) {
            ++n;
            EXPECT(r.taken_mask == 0x0000ffffu, "redirect lanes %08x", r.taken_mask);
            EXPECT(r.stay == ret, "stay %u", unsigned(r.stay));
          }
      EXPECT(n == 1, "%u redirects", n);
      EXPECT(e.core.counters["branch.mispredict"] == 1, "mispredicts %llu",
             (unsigned long long)e.core.counters["branch.mispredict"]);
    }
}

/// AR-24 (b) (OA's rev 223): a ret resolves at RCU, whose done names the
/// lowest active lane's target offset on aux and the lanes sharing it on
/// branch_mask. Mispredicted (FET predicts no ret target), it redirects
/// those lanes to {PC[47:32], aux} with stay, so the rest re-issue the ret.
/// A conditional branch's redirect never sets stay.
void testRet() {
  for (const bool ret : {true, false}) {
    g_test = ret ? "ret redirect" : "branch redirect, no stay";
    Config c = baseConfig();
    c.l1_spec = false;
    Env e(c, 7);
    e.keep_log = true;
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 3; a.nsrc = 1; p.push_back(a);
    Op b; b.k = kBranch; b.taken = true; b.pred_taken = false; b.ret = ret; b.ret_to = 0x2468; p.push_back(b);
    Op d; d.k = kLane; d.dst = 4; d.nsrc = 1; p.push_back(d);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    unsigned n = 0;
    for (const Outputs &o : e.log)
      for (const Redirect &r : o.redirects)
        if (!r.epoch_only) {
          ++n;
          EXPECT(r.stay == ret, "stay %u", unsigned(r.stay));
          if (ret) EXPECT(r.target_pc == 0x2468, "ret target %llx, want {PC[47:32], aux} = 0x2468",
                          (unsigned long long)r.target_pc);
        }
    EXPECT(n == 1, "%u redirects", n);
    EXPECT(e.core.counters["branch.ret_redirect"] == (ret ? 1u : 0u), "ret redirects %llu",
           (unsigned long long)e.core.counters["branch.ret_redirect"]);
  }
}

/// AR-24 (c) (OA's rev 222): chwidth.multi cracks into a uop per register,
/// each but the last a commit_width sibling (serial 0) that commits its
/// register's width at retire with no hold; the last holds as a chwidth.
/// After the three, a lane op reads R4, R5 and R6 at 8 bits. The control
/// sibling-uncommitted drops the siblings' commits, so R4 and R5 stay 32.
void testChwidthMulti() {
  for (const bool control : {false, true}) {
    g_test = control ? "chwidth.multi (control)" : "chwidth.multi";
    Config c = baseConfig();
    c.inject_sibling_uncommitted = control;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    for (unsigned r : {4u, 5u, 6u}) {
      Op w; w.k = kChw; w.dst = r; w.chw = 2; w.sibling = r != 6; p.push_back(w);
    }
    Op a; a.k = kLane; a.dst = 7; a.src[0] = 4; a.src[1] = 5; a.src[2] = 6; a.nsrc = 3; p.push_back(a);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    bool seen = false, ok = false;
    for (const Outputs &o : e.log)
      for (const Issue &i : o.issues)
        if (i.tid == 4) {
          seen = true;
          ok = i.src_w[0] == 2 && i.src_w[1] == 2 && i.src_w[2] == 2;
        }
    if (control) {
      std::printf("  %-24s %s\n", "control sibling-uncommitted", seen && !ok ? "caught" : "MISSED");
      EXPECT(seen && !ok, "dropping the siblings' commits should leave R4 and R5 at 32 bits");
      continue;
    }
    EXPECT(seen && ok, "the lane op read R4-R6 at other than 8 bits");
    // A chwidth that writes its register names it at the new width (TI's
    // rev 185): its destination's code is the width it sets.
    {
      Env f(c);
      f.keep_log = true;
      std::vector<Op> q;
      Op w; w.k = kChw; w.dst = 4; w.chw = 2; w.chw_writes = true; w.src[0] = 4; w.nsrc = 1; q.push_back(w);
      Op ex2; ex2.k = kExit; q.push_back(ex2);
      f.launch(0, 0, q);
      f.finish();
      bool got = false;
      for (const Outputs &o : f.log)
        for (const Issue &i : o.issues)
          if (i.tid == 1) {
            got = true;
            EXPECT(i.dst_w == 2 && i.src_w[0] == 0, "chwidth's widths dst %u src %u, want 2 and 0", i.dst_w, i.src_w[0]);
          }
      EXPECT(got, "the chwidth never issued");
    }
    EXPECT(e.core.counters["chwidth.sibling"] == 2, "%llu siblings committed",
           (unsigned long long)e.core.counters["chwidth.sibling"]);
  }
}

/// AR-24 (d)'s traffic for the rename bench (non-sectioned, so
/// test/ooe/rename_tb.cpp runs it): two warps narrow registers by chwidth
/// and by chwidth.multi's siblings, then many ops read and write them at
/// their widths, and one widens a register back.
void testWidthTraffic() {
  g_test = "width traffic";
  Config c = baseConfig();
  c.l1_spec = false;
  Env e(c, 11);
  auto prog = [](unsigned seed) {
    std::vector<Op> p;
    std::mt19937 r(seed);
    for (unsigned reg : {4u, 5u, 6u}) {   // a chwidth.multi: two siblings and the last
      Op w; w.k = kChw; w.dst = reg; w.chw = reg == 4 ? 1 : 2; w.sibling = reg != 6; p.push_back(w);
    }
    Op w7; w7.k = kChw; w7.dst = 7; w7.chw = 3; p.push_back(w7);
    for (unsigned i = 0; i != 40; ++i) {
      Op a; a.k = kLane; a.dst = 4 + r() % 6; a.nsrc = 1 + r() % 3;
      for (unsigned j = 0; j != a.nsrc; ++j) a.src[j] = 3 + r() % 6;
      p.push_back(a);
      if (i == 20) { Op b; b.k = kChw; b.dst = 5; b.chw = 0; b.chw_writes = true; b.src[0] = 5; b.nsrc = 1; p.push_back(b); }
    }
    Op ex; ex.k = kExit; p.push_back(ex);
    return p;
  };
  e.launch(0, 0, prog(1));
  e.launch(1, 1, prog(2));
  e.finish();
  EXPECT(e.core.slotWidth(0, 4) == 1 && e.core.slotWidth(0, 6) == 2 && e.core.slotWidth(0, 5) == 0,
         "widths R4 %u R5 %u R6 %u", e.core.slotWidth(0, 4), e.core.slotWidth(0, 5), e.core.slotWidth(0, 6));
}

/// AR-24 (d): each operand carries its own register's width, from the
/// committed table at rename, and a memop its data register's. Under the
/// interim full_rows (DA tab rev 87; OA's rev 225, AR's rev 174) the 8-bit
/// R2 takes a full row at position 0, yet its width code on the issue and
/// the store stays 8-bit; off, it takes an 8-bit slice.
void testWidthCodes() {
  for (const bool full : {false, true}) {
    g_test = full ? "width codes (full rows)" : "width codes";
    Config c = baseConfig();
    c.sectioned = true;
    c.full_rows = full;
    c.l1_spec = false;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op w; w.k = kChw; w.dst = 2; w.chw = 2; p.push_back(w);
    Op a; a.k = kLane; a.dst = 2; a.w = 2; a.src[0] = 1; a.nsrc = 1; p.push_back(a);
    Op st; st.k = kStore; st.nsrc = 2; st.src[0] = 2; st.src[1] = 4; p.push_back(st);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    bool lane = false, store = false;
    for (const Outputs &o : e.log) {
      for (const Issue &i : o.issues)
        if (i.tid == 2) {
          lane = true;
          EXPECT(i.dst_w == 2 && i.src_w[0] == 0 && i.chwidth == 2, "lane op widths dst %u src %u op %u, want 2, 0, 2",
                 i.dst_w, i.src_w[0], i.chwidth);
          EXPECT(e.core.nameWidth(i.pdst) == (full ? 0u : 2u), "R2 allocated at width %u", e.core.nameWidth(i.pdst));
          if (full) EXPECT(e.core.namePos(i.pdst) == 0, "R2 at position %u under full rows", e.core.namePos(i.pdst));
        }
      for (const Memop &m : o.memops)
        if (m.tid == 3) {
          store = true;
          EXPECT(m.chwidth == 2, "the store's chwidth %u, want its data register's 2", m.chwidth);
        }
    }
    EXPECT(lane && store, "the lane op or the store never issued");
  }
}

/// F-WIDTH (ISA v1.9 section 12.3; OA's response OI-57): the committed
/// per-register width table is written when a chwidth retires, and a
/// memory access whose data register is then at 4 bits faults at dispatch,
/// cause 3, as a no-op. A load into R4 after chwidth R4, 4-bit faults; one
/// into R5 does not. The control drops the check.
void testWidthFault() {
  for (const bool control : {false, true}) {
    g_test = control ? "width fault (control)" : "width fault";
    Config c = baseConfig();
    c.l1_spec = false;
    c.inject_no_width_fault = control;
    for (const unsigned dst : {4u, 5u}) {
      Env e(c);
      e.keep_log = true;
      std::vector<Op> p;
      Op w; w.k = kChw; w.dst = 4; w.chw = 3; p.push_back(w);
      Op ld; ld.k = kLoad; ld.dst = dst; ld.nsrc = 1; ld.src[0] = 6; p.push_back(ld);
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p);
      unsigned faults = 0, cause = 0;
      for (unsigned k = 0; k != 80; ++k) {
        e.step();
        for (const Fault &f : e.log.back().faults) { ++faults; cause = f.cause; }
      }
      const bool want = dst == 4 && !control;
      if (control && dst == 4) {
        std::printf("  %-24s %s\n", "control no-width-fault", faults == 0 ? "caught" : "MISSED");
        EXPECT(faults == 0, "dropping the check should let the load through");
        continue;
      }
      if (control) continue;
      EXPECT(e.core.slotWidth(0, 4) == 3, "the table holds %u for R4 after its chwidth", e.core.slotWidth(0, 4));
      EXPECT((faults == 1) == want, "R%u: %u faults", dst, faults);
      if (want) EXPECT(cause == kCauseWidth, "cause %u, want F-WIDTH (%u)", cause, kCauseWidth);
    }
  }
}

/// O-80 (DA tab rev 90): a sized load passes xfer_size to MIU, and one
/// wider than its data register's width faults at dispatch with F-WIDTH:
/// with R4 at 8 bits, a halfword load into R4 faults and a byte load does
/// not. O-81 (DA tab rev 91): a chwidth without FET's converged mark faults
/// with F-WIDTH, a no-op that sets no width. Controls no-sized-fault and
/// no-converged-fault drop the two checks.
void testSizedAndConverged() {
  for (const bool control : {false, true}) {
    for (const unsigned xfer : {2u, 1u}) {
      g_test = control ? "sized fault (control)" : "sized fault";
      Config c = baseConfig();
      c.l1_spec = false;
      c.inject_no_sized_fault = control;
      Env e(c);
      e.keep_log = true;
      std::vector<Op> p;
      Op w; w.k = kChw; w.dst = 4; w.chw = 2; p.push_back(w);
      Op ld; ld.k = kLoad; ld.dst = 4; ld.nsrc = 1; ld.src[0] = 6; ld.xfer = xfer; p.push_back(ld);
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p);
      unsigned faults = 0, cause = 0, sized = 0;
      for (unsigned k = 0; k != 80; ++k) {
        e.step();
        for (const Fault &f : e.log.back().faults) { ++faults; cause = f.cause; }
        for (const Memop &m : e.log.back().memops) if (m.tid == 2) sized = m.xfer_size;
      }
      const bool want = xfer == 2 && !control;
      if (control) {
        if (xfer == 2) {
          std::printf("  %-24s %s\n", "control no-sized-fault", faults == 0 ? "caught" : "MISSED");
          EXPECT(faults == 0, "dropping the check should let the halfword load through");
        }
        continue;
      }
      EXPECT((faults == 1) == want, "xfer %u into an 8-bit R4: %u faults", xfer, faults);
      if (want) EXPECT(cause == kCauseWidth, "cause %u, want F-WIDTH (%u)", cause, kCauseWidth);
      else EXPECT(sized == xfer, "the memop carried xfer_size %u, want %u", sized, xfer);
    }
  }
  for (const bool control : {false, true}) {
    for (const bool diverged : {true, false}) {
      g_test = control ? "diverged chwidth (control)" : "diverged chwidth";
      Config c = baseConfig();
      c.l1_spec = false;
      c.inject_no_converged_fault = control;
      Env e(c);
      e.keep_log = true;
      std::vector<Op> p;
      Op w; w.k = kChw; w.dst = 4; w.chw = 2; w.diverged = diverged; p.push_back(w);
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p);
      unsigned faults = 0, cause = 0;
      for (unsigned k = 0; k != 60; ++k) {
        e.step();
        for (const Fault &f : e.log.back().faults) { ++faults; cause = f.cause; }
      }
      const bool want = diverged && !control;
      if (control) {
        if (diverged) {
          std::printf("  %-24s %s\n", "control no-converged-fault", faults == 0 ? "caught" : "MISSED");
          EXPECT(faults == 0, "dropping the check should let the diverged chwidth through");
        }
        continue;
      }
      EXPECT((faults == 1) == want, "%s chwidth: %u faults", diverged ? "a diverged" : "a converged", faults);
      if (want) {
        EXPECT(cause == kCauseWidth, "cause %u, want F-WIDTH (%u)", cause, kCauseWidth);
        EXPECT(e.core.slotWidth(0, 4) == 0, "a faulting chwidth set R4's width to %u", e.core.slotWidth(0, 4));
      }
    }
  }
}

/// F-FORMAT (ISA v1.9 section 12.3; OA's response OI-57): an FP op whose
/// format code DEC marks reserved at its operand's committed width faults
/// at dispatch, cause 4. With R4 at 4 bits and src0 = R4, a format reserved
/// at 4 bits only (fmt_rsv bit 3) faults; one reserved at 32 bits only
/// (bit 0) does not. The control drops the check.
void testFormatFault() {
  for (const bool control : {false, true}) {
    g_test = control ? "format fault (control)" : "format fault";
    Config c = baseConfig();
    c.l1_spec = false;
    c.inject_no_format_fault = control;
    for (const unsigned rsv : {8u, 1u}) {
      Env e(c);
      e.keep_log = true;
      std::vector<Op> p;
      Op w; w.k = kChw; w.dst = 4; w.chw = 3; p.push_back(w);
      Op f; f.k = kFp; f.dst = 5; f.nsrc = 1; f.src[0] = 4; f.fmt_rsv = rsv; f.fmt_opnd = 0; p.push_back(f);
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p);
      unsigned faults = 0, cause = 0;
      for (unsigned k = 0; k != 80; ++k) {
        e.step();
        for (const Fault &x : e.log.back().faults) { ++faults; cause = x.cause; }
      }
      if (control) {
        if (rsv == 8) {
          std::printf("  %-24s %s\n", "control no-format-fault", faults == 0 ? "caught" : "MISSED");
          EXPECT(faults == 0, "dropping the check should let the op through");
        }
        continue;
      }
      const bool want = rsv == 8;
      EXPECT((faults == 1) == want, "fmt_rsv %#x: %u faults", rsv, faults);
      if (want) EXPECT(cause == kCauseFormat, "cause %u, want F-FORMAT (%u)", cause, kCauseFormat);
    }
  }
}

/// Placement across and within a rename group (AR-15; OI-81 (ii), OA's rev
/// 252). Across groups a narrow op follows its source's position and a
/// merge keeps its old destination's; within a group a source or old
/// destination written earlier in it is not seen, so the op takes its
/// warp's home (8-bit: the slot index). Slot 1, so home is section 1 for
/// 8 bits and sections 2-3 for 16. The control, in-group-follows, runs the
/// old rule (cand_indep off), which follows inside the group too.
bool narrowPlacement(bool control = false) {
  Config c = baseConfig();
  c.sectioned = true;
  c.place = 0;
  c.l1_spec = false;
  c.cand_indep = !control;
  if (!control) g_test = "sections: placement within a rename group and across groups";
  bool ok = true;
  auto check = [&](bool cond, const std::string &what) {
    if (cond) return;
    ok = false;
    if (!control) EXPECT(false, "%s", what.c_str());
  };
  auto at = [](const char *where, unsigned long long tid, unsigned v, const char *what) {
    return std::string(where) + ": tid " + std::to_string(tid) + " " + what + " " + std::to_string(v);
  };
  // (1) In one group: tid 1 writes R4 at 16 bits (home, 2); tid 2 reads it
  // at 8 bits and tid 3 merges R5, both written in the group: home, 1.
  {
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 4; a.w = 1; p.push_back(a);
    Op b; b.k = kLane; b.dst = 5; b.w = 2; b.src[0] = 4; b.nsrc = 1; p.push_back(b);
    Op m; m.k = kLane; m.dst = 5; m.w = 2; m.mask = 0xffff; p.push_back(m);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(5, 1, p);
    e.finish();
    unsigned seen = 0;
    for (const Outputs &o : e.log)
      for (const Issue &i : o.issues)
        if (i.port < 4 && !i.copy) {
          ++seen;
          const unsigned want = i.tid == 1 ? 2 : 1;
          check(e.core.namePos(i.pdst) == want, at("in one group", i.tid, e.core.namePos(i.pdst), "placed at"));
        }
    check(seen == 3, "in one group: " + std::to_string(seen) + " lane issues");
    check(e.errors.empty(), "in one group: " + (e.errors.empty() ? std::string() : e.errors[0]));
  }
  // (2) Across groups (three 32-bit ops between, so never in a group of
  // the width): tid 5 follows R4 to 2, and tid 9's merge of R5 keeps 2.
  {
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    auto fill = [&]() {
      for (unsigned r = 8; r != 11; ++r) { Op f; f.k = kLane; f.dst = r; f.w = 0; p.push_back(f); }
    };
    Op a; a.k = kLane; a.dst = 4; a.w = 1; p.push_back(a);
    fill();
    Op b; b.k = kLane; b.dst = 5; b.w = 2; b.src[0] = 4; b.nsrc = 1; p.push_back(b);
    fill();
    Op m; m.k = kLane; m.dst = 5; m.w = 2; m.mask = 0xffff; p.push_back(m);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(5, 1, p);
    e.finish();
    unsigned seen = 0;
    for (const Outputs &o : e.log)
      for (const Issue &i : o.issues)
        if (i.port < 4 && !i.copy && (i.tid == 1 || i.tid == 5 || i.tid == 9)) {
          ++seen;
          check(e.core.namePos(i.pdst) == 2, at("across groups", i.tid, e.core.namePos(i.pdst), "placed at"));
          check(i.port == 2, at("across groups", i.tid, i.port, "issued on port"));
        }
    check(seen == 3, "across groups: " + std::to_string(seen) + " narrow lane issues");
    check(e.errors.empty(), "across groups: " + (e.errors.empty() ? std::string() : e.errors[0]));
  }
  return ok;
}

/// Sectioned lanes (OI-29 to OI-33): narrow registers placed in sections,
/// footprints widened per unit, and lane ops co-issued on disjoint sections.
void testSections() {
  auto cfgS = [](unsigned place) {
    Config c = baseConfig();
    c.sectioned = true;
    c.place = place;
    c.l1_spec = false;
    return c;
  };
  // Independent ops per warp, each writing its own register at width w.
  auto indep = [](Kind k, unsigned w, unsigned n) {
    std::vector<Op> p;
    for (unsigned i = 0; i != n; ++i) { Op o; o.k = k; o.dst = 4 + i; o.w = w; p.push_back(o); }
    Op ex; ex.k = kExit; p.push_back(ex);
    return p;
  };
  // The most lane ops issued in any one cycle.
  auto maxLane = [](const Env &e) {
    size_t m = 0;
    for (const Outputs &o : e.log) {
      size_t n = 0;
      for (const Issue &i : o.issues) n += i.port < 4;
      m = std::max(m, n);
    }
    return m;
  };
  auto run = [&](const Config &c, Kind k, unsigned w, std::vector<unsigned> slots) {
    Env e(c);
    e.keep_log = true;
    for (unsigned s : slots) e.launch(s * 5, s, indep(k, w, 8));
    e.finish();
    EXPECT(e.errors.empty(), "%s", e.errors.empty() ? "" : e.errors[0].c_str());
    return e;
  };

  g_test = "sections: 8-bit ops of four warps co-issue";
  {
    Env e = run(cfgS(0), kLane, 2, {0, 1, 2, 3});
    EXPECT(maxLane(e) == 4, "at most %zu lane ops in a cycle", maxLane(e));
    EXPECT(e.lane_ops_one_section == e.lane_ops, "%llu of %llu took one section",
           (unsigned long long)e.lane_ops_one_section, (unsigned long long)e.lane_ops);
    // Home = slot index: warp s's registers sit in section s.
    for (const Outputs &o : e.log)
      for (const Issue &i : o.issues)
        if (i.port < 4) EXPECT(e.core.namePos(i.pdst) == (i.warp / 5) % 4 && i.port == (i.warp / 5) % 4,
                               "warp %u wrote section %u from port %u", i.warp, e.core.namePos(i.pdst), i.port);
  }
  g_test = "sections: 32-bit ops take the whole lane";
  EXPECT(maxLane(run(cfgS(0), kLane, 0, {0, 1, 2, 3})) == 1, "two 32-bit ops in a cycle");
  g_test = "sections: home 0 puts every warp in section 0";
  EXPECT(maxLane(run(cfgS(1), kLane, 2, {0, 1, 2, 3})) == 1, "two ops shared section 0");
  g_test = "sections: 16-bit ops pair up";
  EXPECT(maxLane(run(cfgS(0), kLane, 1, {0, 1, 2, 3})) == 2, "16-bit ops not two a cycle");
  g_test = "sections: FP widens to its minimum";
  {
    // At an FP minimum of 2, ops in sections 0 and 1 widen to one pair and
    // cannot co-issue; in 0 and 2 they can. Set here, so the widening stays
    // tested whatever CCV_P_FOOT_MIN_FP holds.
    Config c = cfgS(0);
    c.foot_min[Config::kGrpFp] = 2;
    EXPECT(maxLane(run(c, kFp, 2, {0, 1})) == 1, "FP ops in sections 0 and 1 co-issued at a minimum of 2");
    EXPECT(maxLane(run(c, kFp, 2, {0, 2})) == 2, "FP ops in sections 0 and 2 did not co-issue at a minimum of 2");
    // The default is the parameter: 1 under DA's response IS-7, so 8-bit FP
    // of four warps co-issues four a cycle, as integer does.
    const size_t want = 4 / ccv::prov::kFootMinFp;
    const size_t got = maxLane(run(cfgS(0), kFp, 2, {0, 1, 2, 3}));
    EXPECT(got == want, "8-bit FP of four warps: %zu a cycle, want %zu at CCV_P_FOOT_MIN_FP %u", got, want,
           ccv::prov::kFootMinFp);
  }
  g_test = "sections: SFU takes the whole lane";
  EXPECT(maxLane(run(cfgS(0), kSfu, 2, {0, 2})) == 1, "two SFU ops in a cycle");

  narrowPlacement();

  g_test = "sections: narrow loads of two warps take their own MIU pipes";
  {
    Config c = cfgS(0);
    Env e(c);
    e.keep_log = true;
    for (unsigned s : {0u, 2u}) {
      std::vector<Op> p;
      for (unsigned i = 0; i != 6; ++i) { Op l; l.k = kLoad; l.dst = 4 + i; l.w = 2; l.nsrc = 1; p.push_back(l); }
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(s * 5, s, p);
    }
    e.finish();
    size_t most = 0;
    for (const Outputs &o : e.log) {
      unsigned used = 0;
      for (const Memop &m : o.memops) {
        EXPECT(m.port == (m.warp / 5) % 4, "warp %u's load on pipe %u", m.warp, m.port);
        EXPECT(!(used >> m.port & 1u), "pipe %u granted twice", m.port);
        used |= 1u << m.port;
      }
      most = std::max(most, o.memops.size());
    }
    EXPECT(most == 2, "at most %zu loads in a cycle", most);
    EXPECT(e.errors.empty(), "%s", e.errors.empty() ? "" : e.errors[0].c_str());
  }

  g_test = "sections: a masked load's copy issues before its load (V-61)";
  {
    Config c = cfgS(0);
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op w; w.k = kLane; w.dst = 5; w.w = 2; p.push_back(w);                                  // tid 1
    Op ld; ld.k = kLoad; ld.dst = 5; ld.w = 2; ld.nsrc = 1; ld.mask = 0xffff; p.push_back(ld);  // tid 2
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    uint64_t copy_at = ~0ull;
    for (size_t cyc = 0; cyc != e.log.size(); ++cyc)
      for (const Issue &i : e.log[cyc].issues) if (i.copy) copy_at = cyc;
    uint64_t load_at = ~0ull;
    for (size_t cyc = 0; cyc != e.log.size(); ++cyc)
      for (const Memop &m : e.log[cyc].memops) if (m.tid == 2) load_at = cyc;
    EXPECT(copy_at != ~0ull && load_at != ~0ull && copy_at < load_at, "copy at %llu, load at %llu",
           (unsigned long long)copy_at, (unsigned long long)load_at);
    EXPECT(e.errors.empty(), "%s", e.errors.empty() ? "" : e.errors[0].c_str());
  }

  g_test = "sections: a load passes an older waiting load only under OA-13";
  for (int pass = 0; pass != 2; ++pass) {
    Config c = cfgS(0);
    c.loads_pass_loads = pass;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op f; f.k = kSfu; f.dst = 1; p.push_back(f);                                    // tid 1: a slow address
    Op a; a.k = kLoad; a.dst = 4; a.src[0] = 1; a.nsrc = 1; p.push_back(a);         // tid 2: waits on it
    Op b; b.k = kLoad; b.dst = 5; b.src[0] = 0; b.nsrc = 1; p.push_back(b);         // tid 3: ready
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    uint64_t at[4] = {};
    for (size_t cyc = 0; cyc != e.log.size(); ++cyc)
      for (const Memop &m : e.log[cyc].memops) if (m.tid < 4) at[m.tid] = cyc;
    EXPECT(pass ? at[3] < at[2] : at[3] > at[2], "loads at %llu and %llu with loads_pass_loads=%d",
           (unsigned long long)at[2], (unsigned long long)at[3], pass);
    EXPECT(e.errors.empty(), "%s", e.errors.empty() ? "" : e.errors[0].c_str());
  }
}

/// A random test's core configuration, by seed and mode.
Config randomConfig(unsigned seed, int mode) {
  // Odd seeds run the bypass-group configuration, SFU ops included.
  const bool groups = seed % 2 == 1;
  Config c = groups ? groupConfig() : baseConfig();
  c.bypass = mode & 1;
  c.l1_spec = (mode & 2) != 0;
  // Modes 4-7: sectioned lanes and narrow registers, each placement
  // rule in turn, with loads passing loads on odd seeds (OA-13).
  const bool sec = (mode & 4) != 0;
  c.sectioned = sec;
  c.place = seed % 5;
  c.loads_pass_loads = sec && seed % 2 == 1;
  // Every fifth seed: a floorplan where load data lands after the
  // completion (the links split does this), and the core told so.
  if (seed % 5 == 0) c.cmpl_wake_delay = 2;
  // Every seventh seed from the third: a long L1 shadow, the completion
  // a lane latency past the wake, so grandchildren issue on a load that
  // then misses and transitive cancel takes more than one hop.
  if (seed % 7 == 3) c.lat_l1_cmpl = c.lat_l1_wake + c.lat_lane;
  if (g_random_config_hook) g_random_config_hook(c);
  return c;
}

void testRandom(unsigned seeds) {
  for (unsigned seed = 1; seed <= seeds; ++seed) {
    for (int mode = 0; mode != 8; ++mode) {
      g_test = "random seed " + std::to_string(seed) + " mode " + std::to_string(mode);
      if (const char *only = std::getenv("OOE_TEST_ONLY")) if (g_test != only) continue;
      if (!g_random_only.empty() && g_test != g_random_only) continue;
      const bool groups = seed % 2 == 1, sec = (mode & 4) != 0;
      const Config c = randomConfig(seed, mode);
      std::mt19937 rng(seed * 4 + unsigned(mode));
      Env e(c, seed * 7 + unsigned(mode));
      e.miss_pct = 30;
      e.data_after_cmpl = c.cmpl_wake_delay;
      e.rcu_fast = seed % 3 == 0;
      const unsigned warps = 1 + seed % 4;
      for (unsigned i = 0; i != warps; ++i) e.launch(i * 5, i, randomProgram(rng, 150, true, groups, sec));
      e.finish();
      const int before = g_fail;
      for (unsigned i = 0; i != warps; ++i) {
        Alloc f; f.warp = i * 5; f.slot = i; f.op = kAllocFree;
        e.core.alloc(f);
      }
      e.step();
      EXPECT(e.core.freeGprs() == c.phys_regs, "%zu of %u GPRs free at the end", e.core.freeGprs(), c.phys_regs);
      EXPECT(e.core.freePreds() == c.pred_regs, "%zu of %u predicates free", e.core.freePreds(), c.pred_regs);
      if (g_fail != before) return;
    }
  }
}

/// OA 604: what the slot random tests reached, for testMapWait.
uint64_t g_map_waits = 0, g_map_kill_waiting = 0;

/// ooe_slot's bench only (test/ooe/slot_tb.cpp, scenario "slot"): four
/// warps under random demotes, frees, relaunches and kills, so every slot
/// state meets a kill (resident, demoting, draining, parked, killing again),
/// kills name nothing OOE holds, and kills land beside frees and launches.
/// The model's own errors fail it.
[[maybe_unused]] void testSlotRandom(unsigned seeds, bool sectioned = false, unsigned first = 1) {
  for (unsigned seed = first; seed < first + seeds; ++seed) {
    g_test = std::string(sectioned ? "sectioned " : "") + "slot random seed " + std::to_string(seed);
    Config c = baseConfig();
    c.l1_spec = false;
    c.sectioned = sectioned;
    std::mt19937 rng(seed * 13 + 1);
    Env e(c, seed);
    e.keep_log = true;
    e.miss_extra = 20 + seed % 30;
    // Per slot: 0 empty, 1 resident, 2 demoting (until drained), 3 parked,
    // 4 killed (until the ack); and its warp.
    unsigned st[4] = {}, warp[4] = {}, next_warp = 0, epoch = 0;
    bool kill_open = false;
    // FET stops fetching a warp once it is demoted or killed (the test
    // drives no restore, so a demoted warp never runs again).
    auto stop = [&](unsigned wp) {
      for (auto &x : e.w) if (x.id == wp) x.exited = true;
      for (auto it = e.fetched.begin(); it != e.fetched.end();)
        it = it->second.warp == wp ? e.fetched.erase(it) : std::next(it);
    };
    auto launch = [&](unsigned s) {
      // Never a warp_id another slot still holds (parked or killing): RAU
      // reuses an id only once it is free (seed 173 launched a held one).
      for (bool held = true; held;) {
        held = false;
        for (unsigned t = 0; t != 4; ++t)
          if (t != s && st[t] && warp[t] == next_warp) held = true;
        if (held) next_warp = (next_warp + 1) % 24;
      }
      // A warp_id comes round again: FET forgets its last run.
      e.w.erase(std::remove_if(e.w.begin(), e.w.end(), [&](const Env::Warp &x) { return x.id == next_warp; }),
                e.w.end());
      warp[s] = next_warp;
      next_warp = (next_warp + 1) % 24;
      e.launch(warp[s], s, randomProgram(rng, 40 + rng() % 60, true));
      st[s] = 1;
    };
    for (unsigned s = 0; s != 4; ++s) launch(s);
    for (unsigned k = 0; k != 1500; ++k) {
      e.step();
      const Outputs &o = e.log.back();
      for (const Drained &d : o.drained)
        for (unsigned s = 0; s != 4; ++s)
          if (st[s] == 2 && warp[s] == d.warp) st[s] = d.refused ? 1 : 3;
      if (!o.kill_acks.empty()) {
        kill_open = false;
        for (unsigned s = 0; s != 4; ++s) if (st[s] == 4) st[s] = 0;
      }
      if (o.kill_acks.size() > 1) EXPECT(false, "%zu kill acks in a cycle", o.kill_acks.size());
      e.log.clear();
      const unsigned r = rng() % 64, s = rng() % 4;
      if (r < 3 && st[s] == 1) {
        e.core.demote(warp[s]);
        stop(warp[s]);
        st[s] = 2;
      } else if (r < 6 && st[s] == 3) {
        Alloc f; f.warp = warp[s]; f.slot = s; f.op = kAllocFree;
        e.core.alloc(f);
        st[s] = 0;
      } else if (r < 9 && st[s] == 0 && !kill_open) {
        launch(s);
      } else if (r == 9 && !kill_open) {
        // A kill of some slots' warps, now and then of none OOE holds.
        uint32_t mask = rng() % 5 == 0 ? 1u << (24 + rng() % 8) : 0;
        for (unsigned t = 0; t != 4; ++t)
          if (st[t] && rng() % 2) mask |= 1u << warp[t];
        epoch = (epoch + 1) % 4;
        e.core.kill(mask, epoch);
        for (unsigned t = 0; t != 4; ++t)
          if (st[t] && (mask >> warp[t] & 1u)) { st[t] = 4; stop(warp[t]); }
        kill_open = true;
      }
    }
    g_map_waits += e.core.counters["drained.map_wait"];
    g_map_kill_waiting += e.core.counters["map.kill_dropped_waiting"];
    if (std::getenv("OOE_MAP_SCAN") && (e.core.counters["drained.map_wait"] || e.core.counters["map.kill_dropped_waiting"]))
      std::printf("map scan: %s drained.map_wait %llu map.kill_dropped_waiting %llu\n", g_test.c_str(),
                  (unsigned long long)e.core.counters["drained.map_wait"],
                  (unsigned long long)e.core.counters["map.kill_dropped_waiting"]);
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
  }
}

/// OA 604 (A): the slot random seeds that reach what the few seeds a control
/// runs do not: a demoting slot's drained held while its map arrives in
/// ooe_ratmap's queue behind a lower slot's (drained.map_wait, seed 4 since OA 650's
/// rs_free_lag 1 moved it off seed 26), and a kill dropping a
/// waiting map (map.kill_dropped_waiting, seed 91 since OA 633 (A)'s late
/// squash free moved it off sectioned seed 395; arriving maps
/// a kill drops never reach a bench). So ooe_ratmap's release-early and
/// kill-map-send controls are caught at a control's few seeds (seed 91 at
/// rs_late_lag 0, below). A model
/// change that moves them off these seeds fails here: rescan with
/// OOE_MAP_SCAN=1 ooe-test --map-scan and pick new ones.
[[maybe_unused]] void testMapWait() {
  const uint64_t w0 = g_map_waits, k0 = g_map_kill_waiting;
  testSlotRandom(1, false, 4);
  // Seed 91 at OA-645 L1's late count an edge sooner: the hold moves every
  // scanned seed off a kill dropping a waiting map (none in 800 at
  // rs_late_lag 1), and ooe_ratmap's kill-map-send is caught at it anyway.
  static void (*hook)(Config &) = nullptr;
  hook = g_config_hook;
  g_config_hook = [](Config &c) {
    if (hook) hook(c);
    c.rs_late_lag = 0;
    c.rs_free_lag = 0;   // and OA 650's free lag, which moves it off too (none in 800)
  };
  testSlotRandom(1, false, 91);
  g_config_hook = hook;
  g_test = "map wait";
  EXPECT(g_map_waits > w0, "slot random seed 4 no longer holds a drained behind its map");
  EXPECT(g_map_kill_waiting > k0, "slot random seed 91 no longer drops a waiting map at a kill");
}

void testFixedWindowPreds() {
  // The S1 mode: predicates at fixed windows, ordered by OOE itself.
  if (baseConfig().load_retire_at_accept) {   // memop_rcu_done, which lra refuses (OA 527)
    std::printf("  fixed-window: skipped under load_retire_at_accept\n");
    return;
  }
  for (unsigned seed = 1; seed <= 20; ++seed) {
    g_test = "fixed-window seed " + std::to_string(seed);
    Config c = baseConfig();
    c.rename_preds = false;
    c.l1_spec = false;
    c.bypass = false;
    c.memop_rcu_done = true;
    std::mt19937 rng(seed);
    Env e(c, seed);
    e.launch(0, 0, randomProgram(rng, 120, false));
    // Readability of a window predicate: track it per window register; the
    // generic dataflow check covers RAW, and the WAR/WAW hold is what keeps
    // a younger write from landing first (checked by the late-write rule on
    // GPRs; for predicates by the core's own ordering).
    e.finish();
  }
}

/// The harness's own negative controls: each injected bug must fail it.
// ---- atomics: read, lane op, write (AR-21) -------------------------------------------

/// Issue cycles of tid's steps, in order: 'r' A1, 'o' A2, 'w' A3, from the
/// memops (A1, A3) and the lane issues (A2).
std::string atomSteps(const Env &e, uint64_t tid) {
  std::string out;
  for (const Outputs &o : e.log) {
    for (const Issue &i : o.issues)
      if (i.tid == tid && !i.copy && i.res == Issue::kLaneOp) out += 'o';
    for (const Memop &m : o.memops)
      if (m.tid == tid) out += m.mem_op == kMemOpAtomicRead ? 'r' : m.mem_op == kMemOpAtomicWrite ? 'w' : '?';
  }
  return out;
}

/// An atomic's three steps, pass by pass, at its warp's head (V-69); its
/// consumers once, after the last pass (V-71); younger memops behind it,
/// younger lane ops around it; red, a masked atom with its copy, and a
/// guarded one, in each select form.
void testAtomic() {
  struct M { const char *name; void (*set)(Config &); };
  const M ms[] = {
      {"base", [](Config &) {}},
      {"no-bypass", [](Config &c) { c.bypass = false; }},
      {"l1-spec", [](Config &c) { c.l1_spec = true; }},
      {"sectioned", [](Config &c) { c.sectioned = true; }},
      {"cmpl-delay", [](Config &c) { c.cmpl_wake_delay = 2; }},
  };
  for (const M &m : ms)
    for (unsigned variant = 0; variant != 6; ++variant) {
      g_test = std::string("atomic ") + m.name + " " + std::to_string(variant);
      Config c = baseConfig();
      m.set(c);
      Env e(c, 3 + variant);
      e.keep_log = true;
      e.data_after_cmpl = c.cmpl_wake_delay;
      std::vector<Op> p;
      for (unsigned i = 0; i != 4; ++i) { Op o; o.k = kRcuOp; o.dst = i; p.push_back(o); }
      { Op o; o.k = kSetp; o.pdst = 1; o.src[0] = 0; o.src[1] = 1; o.nsrc = 2; p.push_back(o); }
      // An older load that misses holds the head: the read waits for it.
      Op ld; ld.k = kLoad; ld.dst = 6; ld.src[0] = 0; ld.nsrc = 1; p.push_back(ld);
      Op at;
      at.k = kAtomic;
      at.dst = 3;
      at.src[0] = 1;                                           // rbase
      at.src[1] = 2;                                           // rindex
      at.src[2] = 0;                                           // rs
      at.nsrc = 3;
      at.passes = 3;
      at.red = variant == 1;
      if (variant == 2) at.mask = 0x0000ffffu;              // masked: the copy keeps T's other lanes
      if (variant == 3) { at.guard = true; at.pguard = 1; }   // guarded: the copy too
      if (variant >= 4) {
        // A CAS (TI-39): rbase and rindex in the first slot; rs_cmp and
        // rs_swap in the second, which reaches DEC a cycle late in 5.
        at.cas = true;
        at.nsrc = 2;
        at.csrc[0] = 0;
        at.csrc[1] = 2;
        at.ncsrc = 2;
        at.late2 = variant == 5;
      }
      const size_t at_idx = p.size();
      p.push_back(at);
      Op yl; yl.k = kLane; yl.dst = 8; yl.src[0] = 2; yl.nsrc = 1; p.push_back(yl);     // around it
      Op ym; ym.k = kLoad; ym.dst = 9; ym.src[0] = 0; ym.nsrc = 1; p.push_back(ym);     // behind it
      Op cons; cons.k = kLane; cons.dst = 10; cons.src[0] = at.red ? 2 : 3; cons.nsrc = 1; p.push_back(cons);
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p);
      e.finish();
      uint64_t at_tid = 0, yl_tid = 0, ym_tid = 0, ld_tid = 0;
      for (const auto &kv : e.idx_of) {
        if (kv.second == at_idx) at_tid = kv.first;
        if (kv.second == at_idx + 1) yl_tid = kv.first;
        if (kv.second == at_idx + 2) ym_tid = kv.first;
        if (kv.second == at_idx - 1) ld_tid = kv.first;
      }
      const std::string st = atomSteps(e, at_tid);
      EXPECT(st == "rowrowrow", "steps %s, want three passes of read, op, write", st.c_str());
      // The read waits for the older load to retire; younger lane work does not wait.
      uint64_t first_read = ~0ull, last_write = 0, ym_at = ~0ull;
      for (size_t cy = 0; cy != e.log.size(); ++cy)
        for (const Memop &mo : e.log[cy].memops) {
          if (mo.tid == at_tid && mo.mem_op == kMemOpAtomicRead) first_read = std::min<uint64_t>(first_read, cy);
          if (mo.tid == at_tid && mo.mem_op == kMemOpAtomicWrite) last_write = cy;
          if (mo.tid == ym_tid) ym_at = std::min<uint64_t>(ym_at, cy);
        }
      EXPECT(issueCycle(e, ld_tid) < first_read, "the read went before the older load");
      EXPECT(issueCycle(e, yl_tid) < last_write, "a younger lane op waited for the atomic (%llu, %llu)",
             (unsigned long long)issueCycle(e, yl_tid), (unsigned long long)last_write);
      EXPECT(ym_at > last_write, "a younger memop at %llu, before the atomic's last write at %llu",
             (unsigned long long)ym_at, (unsigned long long)last_write);
      unsigned copies = 0;
      for (const Outputs &o : e.log) for (const Issue &i : o.issues) copies += i.tid == at_tid && i.copy;
      EXPECT(copies == (variant == 2 || variant == 3 ? 1u : 0u), "%u copies", copies);
      EXPECT(e.core.histograms["atomic.passes"][3] == 1, "the passes histogram");
      EXPECT(e.core.counters["rename.cas_pair"] == 1u, "%llu atomic pairs renamed",
             (unsigned long long)e.core.counters["rename.cas_pair"]);
      EXPECT(e.core.freeGprs() + e.core.heldGprs(0) == c.phys_regs, "registers lost");
    }
}

/// A fault at the first read: no hold, no lane op, no write; the entry
/// faults at the head with MIU's cause, and a kill cleans up (V-72).
void testAtomicFault() {
  g_test = "atomic fault";
  Config c = baseConfig();
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  for (unsigned i = 0; i != 3; ++i) { Op o; o.k = kRcuOp; o.dst = i; p.push_back(o); }
  Op at; at.k = kAtomic; at.dst = 3; at.src[0] = 1; at.src[1] = 2; at.src[2] = 0; at.nsrc = 3; at.passes = 4; at.afault = true;
  p.push_back(at);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  std::vector<Fault> faults;
  for (unsigned k = 0; k != 150; ++k) {
    e.step();
    for (const Fault &f : e.log.back().faults) faults.push_back(f);
  }
  uint64_t tid = 0;
  for (const auto &kv : e.idx_of) if (kv.second == 3) tid = kv.first;
  EXPECT(atomSteps(e, tid) == "r", "steps %s, want the read alone", atomSteps(e, tid).c_str());
  EXPECT(faults.size() == 1 && faults[0].cause == 6 && faults[0].address == 0xA70, "%zu fault records", faults.size());
  e.core.kill(1u, 1);
  for (unsigned k = 0; k != 40; ++k) e.step();
  Alloc f; f.warp = 0; f.slot = 0; f.op = kAllocFree;
  e.core.alloc(f);
  e.step();
  EXPECT(e.core.freeGprs() == c.phys_regs, "%zu of %u GPRs free", e.core.freeGprs(), c.phys_regs);
  for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
}

/// A kill mid-atomic: the pass in flight writes and releases, no later pass
/// starts, and the kill is acknowledged only after that write's completion
/// (V-70).
void testAtomicKill() {
  g_test = "atomic kill";
  Config c = baseConfig();
  Env e(c);
  e.keep_log = true;
  std::vector<Op> p;
  for (unsigned i = 0; i != 3; ++i) { Op o; o.k = kRcuOp; o.dst = i; p.push_back(o); }
  Op at; at.k = kAtomic; at.dst = 3; at.src[0] = 1; at.src[1] = 2; at.src[2] = 0; at.nsrc = 3; at.passes = 6;
  p.push_back(at);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  uint64_t tid = 0;
  unsigned reads = 0;
  for (unsigned k = 0; k != 600 && reads < 2; ++k) {
    e.step();
    for (const Memop &m : e.log.back().memops) reads += m.mem_op == kMemOpAtomicRead;
  }
  for (const auto &kv : e.idx_of) if (kv.second == 3) tid = kv.first;
  EXPECT(reads == 2, "the second pass never read");
  e.core.kill(1u, 5);
  uint64_t ack = 0, last_cmpl = 0;
  for (unsigned k = 0; k != 300; ++k) {
    for (const auto &cm : e.cmpls) last_cmpl = std::max(last_cmpl, cm.first);
    e.step();
    for (unsigned a : e.log.back().kill_acks) if (a == 5 && !ack) ack = e.t - 1;
  }
  EXPECT(atomSteps(e, tid) == "rowrow", "steps %s, want the second pass finished and no third",
         atomSteps(e, tid).c_str());
  EXPECT(ack && ack >= last_cmpl, "kill acked at %llu, the write completed at %llu", (unsigned long long)ack,
         (unsigned long long)last_cmpl);
  EXPECT(!e.atom[tid].hold, "the kill left the lines held");
  EXPECT(e.core.freeGprs() == c.phys_regs, "%zu of %u GPRs free", e.core.freeGprs(), c.phys_regs);
  for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
}

/// OI-354: ooe_slot sees rob_w's atomic-at-head ath_obs_lag cycles late.
/// A demote arriving d cycles after the atomic's first A1 leaves is decided
/// on that stale view; the model names it (demote_atomic_race) and still
/// holds the demote. Sweeps d over 0..11: at lag 0 no race is named, at
/// lag 8 each d < 8 is. Returns the races named per d as a bit mask.
static uint32_t obsLagSweep(unsigned lag) {
  uint32_t mask = 0;
  for (unsigned d = 0; d != 12; ++d) {
    Config c = baseConfig();
    c.ath_obs_lag = lag;
    c.demote_mlc_miss = 0;
    Env e(c);
    e.keep_log = true;
    e.miss_extra = 40;
    std::vector<Op> p;
    for (unsigned i = 0; i != 3; ++i) { Op o; o.k = kRcuOp; o.dst = i; p.push_back(o); }
    Op at; at.k = kAtomic; at.dst = 3; at.src[0] = 1; at.src[1] = 2; at.src[2] = 0; at.nsrc = 3; at.passes = 3;
    p.push_back(at);
    Op ex; ex.k = kExit; p.push_back(ex);
    unsigned races = 0;
    e.core.on_error = [&](const std::string &x) { races += x.find("demote_atomic_race") != std::string::npos; };
    e.launch(0, 0, p);
    int sent_at = -1;
    bool drained = false;
    for (unsigned k = 0; k != 1500 && !drained; ++k) {
      e.step();
      const Outputs &o = e.log.back();
      for (const Memop &m : o.memops)
        if (m.mem_op == kMemOpAtomicRead && sent_at < 0) sent_at = int(k);
      if (sent_at >= 0 && int(k) == sent_at + int(d)) e.core.demote(0);
      drained = drained || !o.drained.empty();
    }
    if (races) mask |= 1u << d;
  }
  return mask;
}

void testObsLag() {
  g_test = "obs lag (OI-354)";
  const uint32_t none = obsLagSweep(0), late = obsLagSweep(8);
  std::printf("  obs lag: races named per demote offset, lag 0 0x%03x, lag 8 0x%03x\n", none, late);
  EXPECT(none == 0, "lag 0 named a race (0x%x)", none);
  std::printf("  %-24s %s\n", "control ath-late", late ? "caught" : "MISSED");
  std::printf("    (lag 8)\n");
  EXPECT(late != 0, "a demote at the A1's send with lag 8 should name demote_atomic_race");
  EXPECT((late & ~0xffu) == 0, "a race named at an offset of 8 or more (0x%x)", late);
}

/// OA-645 L1 (rs_late_lag): ooe_rs's late frees reach rename's counters
/// two edges after the free, the entry held through the cycle between.
/// Random programs at the default RS and at half of it, each with the
/// knob off and on, run to the end under the core's invariants; the
/// cycles print as the model's figure (RH prices the kernels).
void testRsLateLag(unsigned seeds = 6) {
  for (const bool half : {false, true}) {
    double cy[2] = {};
    for (const unsigned lag : {0u, 1u}) {
      g_test = half ? "rs late lag (half RS)" : "rs late lag";
      for (unsigned seed = 1; seed <= seeds; ++seed) {
        Config c = baseConfig();
        if (half) { c.rs_rcu /= 2; c.rs_miu /= 2; }
        c.rs_free_lag = 0;   // L1's knob alone (OA 650 made rs_free_lag 1 the default)
        c.rs_late_lag = lag;
        std::mt19937 rng(seed);
        Env e(c, seed);
        e.miss_pct = 20;
        for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
        e.finish();
        cy[lag] += double(e.t) / seeds;
      }
    }
    std::printf("  rs late lag (%s RS, %u seeds): %.0f -> %.0f cycles (%+.3f%%)\n", half ? "half" : "default", seeds,
                cy[0], cy[1], 100.0 * (cy[1] / cy[0] - 1.0));
    if (seeds > 6) {   // --late-lag: the references beside it, all late (ren_credit 1) and every free a cycle on
      for (const int k : {0, 1}) {
        double r = 0;
        for (unsigned seed = 1; seed <= seeds; ++seed) {
          Config c = baseConfig();
          if (half) { c.rs_rcu /= 2; c.rs_miu /= 2; }
          c.rs_free_lag = 0;
          if (k == 0) c.ren_credit = 1; else c.rs_free_lag = 1;
          std::mt19937 rng(seed);
          Env e(c, seed);
          e.miss_pct = 20;
          for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
          e.finish();
          r += double(e.t) / seeds;
        }
        std::printf("    reference %s: %.0f (%+.3f%%)\n", k == 0 ? "ren_credit 1" : "rs_free_lag 1", r, 100.0 * (r / cy[0] - 1.0));
      }
    }
    // The model's own figure, either sign: the knob only has to act.
    EXPECT(cy[1] != cy[0], "rs_late_lag changed nothing (%.0f cycles both)", cy[0]);
  }
}

/// OA 650 (rs_free_lag 1, the default): ooe_rs allocates from a pick a
/// cycle ahead, so no RS entry is allocated before free+2. Random programs
/// run clean; control free1 lets allocation take last cycle's frees, and
/// the model's own check (rsAlloc, "OA 650:") must name them.
unsigned rsFreeLagRun(bool free1, unsigned seed) {
  Config c = baseConfig();
  c.inject_rs_free1 = free1;
  std::mt19937 rng(seed);
  Env e(c, seed);
  e.miss_pct = 20;
  for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
  for (unsigned k = 0; k != 40000 && !e.done(); ++k) e.step();
  unsigned n = 0;
  for (const std::string &x : e.errors) n += x.find("OA 650:") != std::string::npos;
  return n;
}
void testRsFreeLag() {
  g_test = "rs free lag (OA 650)";
  unsigned clean = 0, ctl = 0;
  for (unsigned seed = 1; seed <= 3; ++seed) { clean += rsFreeLagRun(false, seed); ctl += rsFreeLagRun(true, seed); }
  EXPECT(clean == 0, "an RS entry allocated a cycle after its free, %u times", clean);
  std::printf("  %-24s %s\n", "control free1", ctl ? "caught" : "MISSED");
  EXPECT(ctl > 0, "control free1: no allocation a cycle after a free was named");
}

/// No demotion mid-atomic (V-70): no trigger while it is at the head in
/// progress, and a demote that arrives then waits for its last pass, so
/// none of its passes is applied twice when the warp resumes. With the
/// control the demote is taken at once.
void testAtomicDemote() {
  for (const bool control : {false, true}) {
    g_test = control ? "atomic demote (control)" : "atomic demote";
    Config c = baseConfig();
    c.inject_atom_demote_mid = control;
    c.demote_mlc_miss = 5;
    c.demote_fallback = 30;
    Env e(c);
    e.keep_log = true;
    e.miss_extra = 40;
    e.atom_mlc_pct = 100;           // every read misses the MLC: triggers due
    std::vector<Op> p;
    for (unsigned i = 0; i != 3; ++i) { Op o; o.k = kRcuOp; o.dst = i; p.push_back(o); }
    Op at; at.k = kAtomic; at.dst = 3; at.src[0] = 1; at.src[1] = 2; at.src[2] = 0; at.nsrc = 3; at.passes = 5;
    p.push_back(at);
    for (unsigned i = 0; i != 4; ++i) { Op o; o.k = kLane; o.dst = 4; o.src[0] = 3; o.nsrc = 1; p.push_back(o); }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    uint64_t tid = 0;
    unsigned triggers = 0, reads = 0;
    bool demoted = false, drained = false;
    const int before = g_fail;
    g_quiet = control;
    for (unsigned k = 0; k != 1500 && !drained; ++k) {
      e.step();
      const Outputs &o = e.log.back();
      for (const Status &st : o.status) triggers += st.stalled;
      for (const Memop &m : o.memops) reads += m.mem_op == kMemOpAtomicRead;
      if (reads == 2 && !demoted) {
        e.core.demote(0);
        demoted = true;
      }
      drained = drained || !o.drained.empty();
    }
    for (const auto &kv : e.idx_of) if (kv.second == 3) tid = kv.first;
    const Env::Atom &a = e.atom[tid];
    EXPECT(drained, "the warp never drained");
    // Every pass applied, once: the atomic finished before the warp left.
    EXPECT(a.final && a.passes == 5 && !a.hold, "the warp left mid-atomic: %u of 5 passes, %s", a.passes,
           a.hold ? "lines held" : "nothing held");
    EXPECT(!control || e.core.counters["demote.held_atomic"] == 0, "control: the demote was held");
    if (!control) {
      EXPECT(e.core.counters["demote.held_atomic"] > 0, "the demote was not held");
      EXPECT(e.core.counters["demote_trigger.held_atomic"] > 0, "no trigger was held");
      for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
    }
    g_quiet = false;
    if (control) {
      const bool caught = g_fail != before || !e.errors.empty();
      g_fail = before;
      g_test = "atomic demote (control)";
      std::printf("  %-24s %s\n", "control atom-demote-mid", caught ? "caught" : "MISSED");
      EXPECT(caught, "a demote mid-atomic should leave it partly applied (V-70)");
    }
  }
}

/// OA 640: the demote held in rob_w's frame (demote_hold_lag 4: dp set at
/// the slot, the squash 4 cycles on, then held while the head's atomic runs
/// to its last pass; dp gates any atomic not yet started). A demote at every
/// cycle across the atomic's life: the warp drains, every pass applied once,
/// no error. Control dp-no-exempt (dp gates a started atomic's next pass
/// too): the hold never ends, the warp never drains.
void testDemoteHold() {
  auto run = [](unsigned when, bool control, unsigned &held, unsigned &gated) {
    Config c = baseConfig();
    c.demote_hold_lag = 4;
    c.inject_dp_no_exempt = control;
    c.demote_mlc_miss = 5;
    c.demote_fallback = 30;
    Env e(c);
    e.keep_log = true;
    e.miss_extra = 40;
    e.atom_mlc_pct = 100;
    std::vector<Op> p;
    for (unsigned i = 0; i != 3; ++i) { Op o; o.k = kRcuOp; o.dst = i; p.push_back(o); }
    Op at; at.k = kAtomic; at.dst = 3; at.src[0] = 1; at.src[1] = 2; at.src[2] = 0; at.nsrc = 3; at.passes = 5;
    p.push_back(at);
    for (unsigned i = 0; i != 4; ++i) { Op o; o.k = kLane; o.dst = 4; o.src[0] = 3; o.nsrc = 1; p.push_back(o); }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    bool drained = false;
    for (unsigned k = 0; k != 3000 && !drained; ++k) {
      if (k == when) e.core.demote(0);
      e.step();
      drained = drained || !e.log.back().drained.empty();
    }
    uint64_t tid = 0;
    for (const auto &kv : e.idx_of) if (kv.second == 3) tid = kv.first;
    const Env::Atom &a = e.atom[tid];
    held += e.core.counters["demote.held_atomic"] > 0;
    gated += e.core.counters["demote.dp"] > 0;
    std::string why;
    if (!drained) why = "the warp never drained";
    else if (a.passes && !(a.final && a.passes == 5 && !a.hold)) why = "the atomic left partly applied";
    else if (!e.errors.empty()) why = e.errors.front();
    return why;
  };
  g_test = "demote hold (OA 640)";
  unsigned held = 0, gated = 0, n = 0;
  for (unsigned at = 0; at != 160; ++at, ++n) {
    const std::string why = run(at, false, held, gated);
    EXPECT(why.empty(), "demote at cycle %u: %s", at, why.c_str());
  }
  std::printf("  demote hold: %u demote points, %u past the slot, %u held on a started atomic\n", n, gated, held);
  EXPECT(held > 0, "no demote met a started atomic");
  unsigned cheld = 0, cgated = 0, caught = 0;
  const int before = g_fail;
  g_quiet = true;
  for (unsigned at = 0; at != 160; ++at) caught += !run(at, true, cheld, cgated).empty();
  g_quiet = false;
  g_fail = before;
  std::printf("  %-24s %s\n", "control dp-no-exempt", caught ? "caught" : "MISSED");
  std::printf("    (%u of 160)\n", caught);
  EXPECT(caught > 0, "gating a started atomic's next pass on dp should deadlock the demote's hold");
}

/// Random programs with atomics, several warps, every select form: the
/// environment's dataflow, retirement, hold and head checks on every run.
/// Not in the benches' random set: no OOE RTL re-issues on more yet.
void testAtomicRandom(unsigned seeds, Config (*base)(unsigned, int), int control = 0, bool one_warp = false) {
  std::map<std::string, uint64_t> tot;
  std::map<std::string, std::map<uint64_t, uint64_t>> hist;
  struct Report {
    std::map<std::string, uint64_t> &tot;
    std::map<std::string, std::map<uint64_t, uint64_t>> &hist;
    bool on;
    ~Report() {
      if (!on || !tot["atomic"]) return;
      auto mean = [&](const char *k) {
        uint64_t n = 0, sum = 0;
        for (const auto &b : hist[k]) { n += b.second; sum += b.first * b.second; }
        return n ? double(sum) / double(n) : 0.0;
      };
      std::printf("  atomic random: %llu atomics, %.2f passes each, hold %.1f cycles a pass, head wait %.1f,"
                  " %llu cycles of held demote triggers, %llu rename port stalls; %llu CAS pairs, %llu"
                  " takes cut before a pair the width would split, %llu waits past the warp's heads; %llu cycles\n",
                  (unsigned long long)tot["atomic"], mean("atomic.passes"), mean("atomic.hold_cycles"),
                  mean("atomic.head_wait"), (unsigned long long)tot["demote_trigger.held_atomic"],
                  (unsigned long long)tot["stall.rename_ports"], (unsigned long long)tot["rename.cas_pair"],
                  (unsigned long long)tot["rename.pair_cut"], (unsigned long long)tot["rename.pair_window"],
                  (unsigned long long)tot["cycles"]);
    }
  } report{tot, hist, control == 0};
  for (unsigned seed = 1; seed <= seeds; ++seed)
    for (int mode = 0; mode != 8; ++mode) {
      g_test = "atomic random seed " + std::to_string(seed) + " mode " + std::to_string(mode);
      Config c = base(seed, mode);
      c.inject_atom_off_head = control == 1;
      c.inject_atom_early_wake = control == 2;
      c.inject_a1_base_only = control == 3;
      c.inject_cas_split = control == 4;
      c.inject_pair_split = control == 5;
      c.inject_cas_no_pd = control == 6;
      c.inject_row_no_hold = g_row_no_hold;
      std::mt19937 rng(seed * 13 + unsigned(mode));
      Env e(c, seed * 11 + unsigned(mode));
      e.miss_pct = 30;
      e.data_after_cmpl = c.cmpl_wake_delay;
      e.atom_mlc_pct = 20;
      const unsigned warps = one_warp ? 1 : 1 + seed % 4;
      for (unsigned i = 0; i != warps; ++i) {
        std::vector<Op> prog = randomProgram(rng, 120, true, seed % 2 == 1, (mode & 4) != 0);
        // About one op in twelve an atomic, each 1 to 4 passes, now and then 32.
        for (size_t k = 5; k + 1 < prog.size(); ++k)
          if (rng() % 12 == 0) {
            Op a;
            a.k = kAtomic;
            a.dst = rng() % 16;
            a.src[0] = rng() % 16;
            a.src[1] = rng() % 16;
            a.src[2] = rng() % 16;
            a.nsrc = 1 + rng() % 3;
            a.red = rng() % 4 == 0;
            // One in four a CAS (TI-39): two slots, the second now and then late.
            // CCV_TEST_CAS_ALL (a measurement's): every atomic a CAS.
            static const bool cas_all = std::getenv("CCV_TEST_CAS_ALL") != nullptr;
            if (rng() % 4 == 0 || cas_all) {
              a.cas = true;
              a.red = false;
              a.nsrc = 1 + rng() % 2;
              a.csrc[0] = rng() % 16;
              a.csrc[1] = rng() % 16;
              a.ncsrc = 2;
              a.late2 = rng() % 3 == 0;
              // Half of them write pd (OI-127), which a later op reads.
              if (rng() % 2 == 0) {
                a.cas_pd = true;
                a.pdst = 1 + rng() % 3;
                if (k + 2 < prog.size() && (prog[k + 2].k == kLane || prog[k + 2].k == kSetp) && !prog[k + 2].guard) {
                  prog[k + 2].guard = true;
                  prog[k + 2].pguard = a.pdst;
                }
              }
            }
            a.passes = rng() % 16 == 0 ? 32 : 1 + rng() % 4;
            if (rng() % 6 == 0) a.mask = 0x0000ffffu;
            else if (rng() % 6 == 0) { a.guard = true; a.pguard = rng() % 4; }
            prog[k] = a;
          }
        e.launch(i * 5, i, prog);
      }
      const int before = g_fail;
      if (control) g_quiet = true;
      e.finish(control ? 30000 : 200000);
      g_quiet = false;
      tot["cycles"] += e.t;
      for (const char *k : {"atomic", "demote_trigger.held_atomic", "stall.rename_ports", "rename.cas_pair",
                            "rename.pair_cut", "rename.pair_window"})
        tot[k] += e.core.counters[k];
      for (const char *k : {"atomic.passes", "atomic.hold_cycles", "atomic.head_wait"})
        for (const auto &b : e.core.histograms[k]) hist[k][b.first] += b.second;
      if (control) {
        if (g_fail != before) return;   // caught: the caller reports
        continue;
      }
      for (unsigned i = 0; i != warps; ++i) {
        Alloc f; f.warp = i * 5; f.slot = i; f.op = kAllocFree;
        e.core.alloc(f);
      }
      e.step();
      EXPECT(e.core.freeGprs() == c.phys_regs, "%zu of %u GPRs free at the end", e.core.freeGprs(), c.phys_regs);
      if (g_fail != before) return;
    }
}

void testControls() {
  struct C { const char *name; void (*set)(Config &); };
  const C cs[] = {
      {"free-new", [](Config &c) { c.inject_free_new = true; }},
      {"shallow-cancel", [](Config &c) { c.inject_shallow_cancel = true; }},
      {"early-wake", [](Config &c) { c.inject_early_wake = true; }},
      {"cmpl-wake-delay-ignored", [](Config &c) { c.cmpl_wake_delay = 0; c.inject_free_new = false; }},
      {"bypass-faster-than-contract", [](Config &c) { c = groupConfig(); c.l1_spec = true; c.lat_l1_cmpl = c.lat_l1_wake + c.lat_lane; c.fast[4] = 3; }},
      {"complete-before-rs-free", [](Config &c) { c.inject_complete_early = true; }},
      {"narrow-footprint", [](Config &c) { c.sectioned = true; c.inject_narrow_footprint = true; }},
      {"memop-data-foot", [](Config &c) { c.sectioned = true; c.inject_memop_data_foot = true; }},   // V-63 on memops (RA 266, OA 722)
      {"no-alloc-lead", [](Config &c) { c.inject_no_alloc_lead = true; }},   // V-73
  };
  for (const C &x : cs) {
    const int saved = g_fail;
    const std::string name = std::string("control ") + x.name;
    unsigned caught = 0;
    for (unsigned seed = 1; seed <= 10 && !caught; ++seed) {
      g_test = name;
      Config c = baseConfig();
      c.l1_spec = true;
      c.lat_l1_cmpl = c.lat_l1_wake + c.lat_lane;   // a shadow long enough for grandchildren
      x.set(c);
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 50;
      // The last control: data lands two cycles after its completion, and
      // the core is not told.
      if (std::string(x.name) == "cmpl-wake-delay-ignored") e.data_after_cmpl = 2;
      // The core bypasses SFU at 3 (SFU -> ALU at 6); the contract says 6 (9).
      const bool groups = std::string(x.name) == "bypass-faster-than-contract";
      if (groups) e.cfg.fast[4] = 6;
      // An RCU faster than its contract is what exposes completing early.
      if (std::string(x.name) == "complete-before-rs-free") e.rcu_fast = true;
      // A footprint narrower than the operands: four warps of narrow
      // registers, so two lane ops land in one cycle on a shared section.
      if (c.inject_narrow_footprint || c.inject_memop_data_foot)
        for (unsigned i = 0; i != 4; ++i) e.launch(i * 5, i, randomProgram(rng, 150, true, false, true));
      else
        e.launch(0, 0, randomProgram(rng, 150, true, groups));
      const int before = g_fail;
      g_quiet = true;
      e.finish(20000);
      g_quiet = false;
      caught += g_fail != before;
    }
    g_fail = saved;
    g_test = name;
    EXPECT(caught, "the harness missed it");
    std::printf("  %-24s %s\n", name.c_str(), caught ? "caught" : "MISSED");
  }
}

/// C_RECONV (serial 5; OA rev 393, RA-16) joins exit's no-op path: a ROB
/// entry complete at allocation, no RS entry, no rename, never issued,
/// retired in order. The control treats it as a real op: it issues.
void testReconv() {
  for (const bool control : {false, true}) {
    g_test = control ? "reconv no-op (control)" : "reconv no-op";
    Config c = baseConfig();
    c.inject_reconv_real = control;
    Env e(c);
    e.keep_log = true;
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
    Op r; r.k = kReconv; p.push_back(r);
    Op d; d.k = kLane; d.dst = 2; d.nsrc = 1; p.push_back(d);
    Op r2; r2.k = kReconv; p.push_back(r2);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    const unsigned issued = issueCount(e, 2) + issueCount(e, 4);
    if (control) {
      std::printf("  %-24s %s\n", "control reconv-issues", issued ? "caught" : "MISSED");
      EXPECT(issued != 0, "a C_RECONV treated as a real op should issue");
      continue;
    }
    EXPECT(issued == 0, "a C_RECONV issued %u times: it completes at allocation", issued);
    EXPECT(issueCount(e, 1) == 1 && issueCount(e, 3) == 1, "the lane ops issued %u and %u times",
           issueCount(e, 1), issueCount(e, 3));
    const std::vector<uint64_t> &rt = e.w[0].retired;
    bool order = rt.size() == 5;
    for (size_t k = 0; order && k != rt.size(); ++k) order = rt[k] == k + 1;
    EXPECT(order, "retired %zu uops, want all five in order", rt.size());
  }
}

/// rob_alloc_lag (OA 420 (4), OA 422): ooe_rob_w flops the allocation on
/// arrival, so a no-op (complete at its allocation) reaches the head window
/// a cycle later. No-ops at an empty ROB's head wait that cycle under 1 and
/// never under 0, at retire_lag 0 and 1; all retire everything in order.
void testRobAllocLag() {
  for (const unsigned rl : {0u, 1u})
  for (const unsigned lag : {0u, 1u}) {
    char name[48];
    std::snprintf(name, sizeof name, "rob alloc lag %u, retire_lag %u", lag, rl);
    g_test = name;
    Config c = baseConfig();
    c.retire_lag = rl;
    c.rob_alloc_lag = lag;
    Env e(c);
    std::vector<Op> p;
    for (unsigned k = 0; k != 3; ++k) { Op r; r.k = kReconv; p.push_back(r); }
    Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
    Op r; r.k = kReconv; p.push_back(r);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish();
    const unsigned waits = unsigned(e.core.counters["retire.alloc_lag_wait"]);
    EXPECT(lag ? waits > 0 : waits == 0, "lag %u: %u no-op waits", lag, waits);
    EXPECT(e.core.counters["errors"] == 0, "errors");
    const std::vector<uint64_t> &rt = e.w[0].retired;
    bool order = rt.size() == p.size();
    for (size_t k = 0; order && k != rt.size(); ++k) order = rt[k] == k + 1;
    EXPECT(order, "retired %zu uops, want all %zu in order", rt.size(), p.size());
  }
}

/// load_retire_at_accept (OA 527): plain loads that miss for long retire at
/// MIU's acceptance, so a small ROB stops binding: the same program retires
/// everything, in order, error-free, in fewer cycles than with the knob off,
/// and an overwrite of a pending load's name waits for its fill. The control
/// frees that name at once, and the model must catch it.
void testLoadRetireAtAccept() {
  uint64_t cyc[2] = {0, 0};
  for (const unsigned lra : {0u, 1u, 2u}) {
    g_test = lra == 2 ? "load_retire_at_accept (control free-early)" : lra ? "load_retire_at_accept on" : "load_retire_at_accept off";
    Config c = baseConfig();
    c.rob_depth = 8;
    c.load_retire_at_accept = lra ? 1 : 0;
    c.inject_lra_free_early = lra == 2;
    Env e(c);
    e.miss_pct = 100;
    e.miss_add = 300;
    std::vector<Op> p;
    for (unsigned k = 0; k != 24; ++k) {
      Op l; l.k = kLoad; l.dst = 1 + (k % 6); l.nsrc = 1; l.src[0] = 8; p.push_back(l);
    }
    for (unsigned k = 0; k != 6; ++k) {
      Op a; a.k = kLane; a.dst = 9 + k; a.nsrc = 2; a.src[0] = 1 + k; a.src[1] = 9 + k; p.push_back(a);
    }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    const int saved = g_fail;
    if (lra == 2) g_quiet = true;
    e.finish();
    g_quiet = false;
    if (lra == 2) {
      const bool caught = g_fail != saved || !e.errors.empty();
      g_fail = saved;
      std::printf("  %-40s %s\n", g_test.c_str(), caught ? "caught" : "MISSED");
      EXPECT(caught, "a name freed before its load's fill should be caught");
      continue;
    }
    cyc[lra] = e.t;
    EXPECT(e.errors.empty(), "errors %zu, first %s", e.errors.size(), e.errors.empty() ? "" : e.errors[0].c_str());
    if (lra) {
      EXPECT(e.core.counters["lra.retire"] > 0, "no load retired at acceptance");
      EXPECT(e.core.counters["lra.free_deferred"] > 0, "no free waited for a fill");
      EXPECT(e.core.counters["lra.fill"] == e.core.counters["lra.retire"], "fills %llu, early retires %llu",
             (unsigned long long)e.core.counters["lra.fill"], (unsigned long long)e.core.counters["lra.retire"]);
    }
  }
  g_test = "load_retire_at_accept speed";
  std::printf("  load_retire_at_accept: %llu cycles off, %llu on\n", (unsigned long long)cyc[0], (unsigned long long)cyc[1]);
  EXPECT(cyc[1] && cyc[1] < cyc[0], "cycles with %llu, without %llu", (unsigned long long)cyc[1], (unsigned long long)cyc[0]);
}

/// OA 533 (MI-62, MA revs 265-266): early retire reads MIU's sent-safe
/// event (model-only, the load's A3 with no fault), not a lag. (1) On the
/// event, loads retire early, each no sooner than its event: the cycles
/// from send to event are one value D. (2) The old lag stand-in at D is
/// clean beside the events; at D - 1 (control retire-before-safe) a load
/// retires a cycle before its event, which must be an error. (3) A demotion
/// after a load retired early: MIU spares it (sent safe) and it completes
/// ok; control safe-then-replay, MIU replays it anyway, must be an error.
struct LraSafeRun { uint64_t retire = 0, early_err = 0, replay_err = 0, orphan_err = 0, take_err = 0, other = 0, spare = 0, withheld = 0; std::map<uint64_t, uint64_t> d; std::string first; };
LraSafeRun lraSafeRun(unsigned lag, bool demote, bool replay, bool spare_off = false, bool rs_take = false) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.rob_depth = 8;
  c.load_retire_at_accept = 1;
  c.lra_accept_lag = lag;
  c.inject_discard_spare_off = spare_off;
  c.inject_lra_rs_take = rs_take;
  Env e(c);
  e.miss_pct = 100;
  e.miss_add = 300;
  e.safe_then_replay = replay;
  std::vector<Op> p;
  for (unsigned k = 0; k != 12; ++k) {
    Op l; l.k = kLoad; l.dst = 1 + (k % 6); l.nsrc = 1; l.src[0] = 8; p.push_back(l);
  }
  for (unsigned k = 0; k != 6; ++k) {
    Op a; a.k = kLane; a.dst = 9 + k; a.nsrc = 2; a.src[0] = 1 + k; a.src[1] = 9 + k; p.push_back(a);
  }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  LraSafeRun r;
  bool demoted = false;
  for (unsigned k = 0; k != 1500 && !e.done(); ++k) {
    e.step();
    if (demote && !demoted && e.core.counters["lra.retire"] >= 2 && e.core.robCount(0) == c.rob_depth) { e.core.demote(0); demoted = true; }
  }
  r.retire = e.core.counters["lra.retire"];
  r.spare = e.spare_discards;
  r.withheld = e.core.counters["discard.spare_withheld"];
  for (const auto &x : e.core.histograms["lra.safe_after_send"]) r.d[x.first] = x.second;
  for (const std::string &x : e.errors) {
    if (x.find("before its safe event") != std::string::npos) ++r.early_err;
    else if (x.find("orphaned by a discard") != std::string::npos) ++r.orphan_err;
    else if (x.find("OA 613:") != std::string::npos) ++r.take_err;
    else if (x.find("sent safe, completed") != std::string::npos) ++r.replay_err;
    else { ++r.other; if (r.first.empty()) r.first = x; }
  }
  return r;
}

void testLraSafe() {
  g_test = "OA 533: early retire on the safe event";
  const LraSafeRun ev = lraSafeRun(0, false, false);
  EXPECT(ev.retire > 0 && ev.d.size() == 1 && !ev.early_err && !ev.replay_err && !ev.other,
         "retired %llu, %zu send-to-safe values, errors %llu/%llu/%llu %s", (unsigned long long)ev.retire, ev.d.size(),
         (unsigned long long)ev.early_err, (unsigned long long)ev.replay_err, (unsigned long long)ev.other, ev.first.c_str());
  const unsigned d = ev.d.empty() ? 0 : unsigned(ev.d.begin()->first);
  g_test = "OA 533: the lag stand-in at the event's own cycle";
  const LraSafeRun at = lraSafeRun(d, false, false);
  EXPECT(d > 1 && at.retire > 0 && !at.early_err && !at.other, "lag %u: retired %llu, early %llu, other %llu %s", d,
         (unsigned long long)at.retire, (unsigned long long)at.early_err, (unsigned long long)at.other, at.first.c_str());
  const LraSafeRun ea = lraSafeRun(d - 1, false, false);
  std::printf("  %-24s %s\n", "control retire-before-safe", ea.early_err ? "caught" : "MISSED");
  g_test = "OA 533 (control: retire-before-safe)";
  EXPECT(ea.early_err > 0, "lag %u retired %llu loads, none before its event", d - 1, (unsigned long long)ea.retire);
  g_test = "OA 533: a demotion spares a load sent safe";
  const LraSafeRun dm = lraSafeRun(0, true, false);
  EXPECT(dm.retire >= 2 && !dm.replay_err && !dm.orphan_err && !dm.early_err && !dm.other, "retired %llu, errors %llu/%llu/%llu/%llu %s",
         (unsigned long long)dm.retire, (unsigned long long)dm.early_err, (unsigned long long)dm.replay_err,
         (unsigned long long)dm.orphan_err, (unsigned long long)dm.other, dm.first.c_str());
  g_test = "OA 610: the demotion's discard asks MIU to spare";
  EXPECT(dm.spare == 1, "%llu discards with spare", (unsigned long long)dm.spare);
  // OA 610's control: spare withheld under lra_out; MIU orphans the
  // retired load, which must be caught.
  const LraSafeRun so = lraSafeRun(0, true, false, true);
  std::printf("  %-24s %s\n", "control discard-spare-off", so.orphan_err ? "caught" : "MISSED");
  // OA 613's control: an allocation takes a retired load's RS entry.
  const LraSafeRun tk = lraSafeRun(0, false, false, false, true);
  std::printf("  %-24s %s\n", "control lra-rs-take", tk.take_err ? "caught" : "MISSED");
  g_test = "OA 613 (control: lra-rs-take)";
  EXPECT(tk.take_err > 0, "retired %llu, none of their RS entries taken", (unsigned long long)tk.retire);
  g_test = "OA 610 (control: discard-spare-off)";
  EXPECT(so.withheld > 0 && so.orphan_err > 0, "withheld %llu, orphaned %llu (retired %llu)",
         (unsigned long long)so.withheld, (unsigned long long)so.orphan_err, (unsigned long long)so.retire);
  const LraSafeRun rp = lraSafeRun(0, true, true);
  std::printf("  %-24s %s\n", "control safe-then-replay", rp.replay_err ? "caught" : "MISSED");
  g_test = "OA 533 (control: safe-then-replay)";
  EXPECT(rp.replay_err > 0, "a sent-safe load replayed by the discard should be caught (retired %llu)",
         (unsigned long long)rp.retire);
}

/// OA 528 (b): under load_retire_at_accept a missing load leaves the head,
/// so the MLC trigger moves to the oldest unretired uop waiting on its
/// register: a consumer at the head whose RS entry waits on a load still out
/// reports the stall with mlc_miss_seen past the threshold. The control
/// (lra-no-trigger) drops the new source, and no MLC trigger may fire.
bool lraConsumerTrigger(bool control) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.demote_mlc_miss = 100;
  c.load_retire_at_accept = 1;
  c.inject_lra_no_trigger = control;
  Env e(c);
  e.keep_log = true;
  e.miss_pct = 100;
  e.miss_add = 400;
  std::vector<Op> p;
  Op ld; ld.k = kLoad; ld.dst = 8; ld.nsrc = 1; p.push_back(ld);
  Op u; u.k = kLane; u.dst = 9; u.src[0] = 8; u.nsrc = 1; p.push_back(u);
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  uint64_t mlc_at = 0;
  unsigned reports = 0;
  for (unsigned k = 0; k != 600; ++k) {
    e.step();
    for (const Status &st : e.log.back().status)
      if (st.stalled && st.mlc_miss_seen) { ++reports; if (!mlc_at) mlc_at = e.t; }
  }
  auto &n = e.core.counters;
  const uint64_t lr = n["lra.retire"], lc = n["demote_trigger.mlc_miss.lra_consumer"];
  // Re-reported each period while the head stays stalled (OA 585 (2)); the
  // consumer source counts once, at the first.
  const bool ok = lr == 1 && lc == 1 && reports >= 1 && mlc_at > 100 && e.errors.empty();
  if (!control) {
    g_test = "OA 528 (b): MLC trigger on a pending load's consumer";
    EXPECT(ok, "lra.retire %llu, consumer triggers %llu, reports %u at %llu, %zu errors%s%s",
           (unsigned long long)lr, (unsigned long long)lc, reports, (unsigned long long)mlc_at, e.errors.size(),
           e.errors.empty() ? "" : ", first: ", e.errors.empty() ? "" : e.errors[0].c_str());
  }
  return ok;
}

void testLraConsumerTrigger() {
  lraConsumerTrigger(false);
  const bool held = lraConsumerTrigger(true);
  std::printf("  %-24s %s\n", "control lra-no-trigger", held ? "MISSED" : "caught");
  g_test = "OA 528 (b) (control)";
  EXPECT(!held, "with the consumer source dropped, no MLC trigger should fire");
}

/// OA 582 (DA rev 139): the MLC trigger's report carries memops_out, the
/// warp's memops sent to MIU and not yet completed, saturating at
/// CCV_P_RAU_MO_THRESH. Four independent missing loads ahead of the head's
/// consumer: the report says 3. A lone missing load says 1. The control
/// (mo-zero) reports 0, which the four-load case must catch.
bool moOutReport(bool control, unsigned loads, unsigned want) {
  Config c = baseConfig();
  c.l1_spec = false;
  c.demote_mlc_miss = 100;
  c.inject_mo_zero = control;
  Env e(c);
  e.keep_log = true;
  e.miss_pct = 100;
  e.miss_add = 400;
  std::vector<Op> p;
  for (unsigned k = 0; k != loads; ++k) { Op ld; ld.k = kLoad; ld.dst = 8 + k; ld.nsrc = 1; p.push_back(ld); }
  Op ex; ex.k = kExit; p.push_back(ex);
  e.launch(0, 0, p);
  int got = -1;
  unsigned reports = 0;
  for (unsigned k = 0; k != 800; ++k) {
    e.step();
    for (const Status &st : e.log.back().status)
      if (st.stalled && st.mlc_miss_seen) { ++reports; if (got < 0) got = int(st.memops_out); }
  }
  const bool ok = reports >= 1 && got == int(want) && e.errors.empty();   // re-armed per period (OA 585 (2))
  if (!control) {
    g_test = "OA 582: memops_out on the MLC trigger";
    EXPECT(ok, "%u loads: %u reports, memops_out %d, want %u; %zu errors%s%s", loads, reports, got, want,
           e.errors.size(), e.errors.empty() ? "" : ", first: ", e.errors.empty() ? "" : e.errors[0].c_str());
  }
  return ok;
}

void testMoOut() {
  moOutReport(false, 1, 1);
  moOutReport(false, 4, ccv::prov::kRauMoThresh);
  const bool held = moOutReport(true, 4, ccv::prov::kRauMoThresh);
  std::printf("  %-24s %s\n", "control mo-zero", held ? "MISSED" : "caught");
  g_test = "OA 582 (control)";
  EXPECT(!held, "with memops_out forced to 0, the four-load report must not read 3");
}

/// OA 531/532 N-b, late name allocation: a slow load at the head, its
/// writers behind it renaming until the name budget runs out. The head's
/// fill takes its slot's reserved unit and the warp runs out. With two
/// loads, the younger one's fill comes while the budget is out: it waits
/// (a fill stall) until it reaches the head. Every slot runs it, over an
/// index space of 384, with a ceiling of 24 and floors of 4 so a budget the
/// ROBs can exhaust still passes V-31: the run's peak names without N-b,
/// less its late loads, less 5 per slot, so rename exhausts it with or
/// without the reserves. The loads' old names are the zero name unless
/// `pre` writes r8 and r10 first: then the head's retire frees a unit,
/// which repays the reserve it used.
struct LateRun { bool exited = false, watchdog = false; uint64_t reserve = 0, stalled = 0, stall = 0, capped = 0, late = 0, inelig = 0, inelig_mask = 0, nameless = 0, issue_named = 0, nameless_hit = 0, lat_sum = 0, mlc_return = 0, pass_named = 0, pass_late = 0, pass_sum = 0; size_t errs = 0; std::string first; unsigned budget = 0; };
struct LateArgs { bool two = false; unsigned reserve = 1; bool nonhead = false, pre = false, uncapped = false, zold = false, zold_forced = false, narrow = false, narrow_forced = false, masked = false, masked_forced = false; unsigned mode = 1; bool tail = false, overdraw = false, pass_rule = false; };
LateRun lateRun(LateArgs g) {
  auto prog = [&] {
    std::vector<Op> p;
    if (g.pre)
      for (unsigned d : {8u, 10u}) { Op u; u.k = kLane; u.dst = d; u.src[0] = 1; u.nsrc = 1; p.push_back(u); }
    // OA 537: r2, r3, r8, r10 and r4 written 8 bits wide, each at slot +
    // register (place 4, no candidate rows): r8 shares a row with r2 and
    // r3, and r10 one with r4. chwidth then widens r8 and r10, so each
    // load's old name is a narrow slice of a row that stays held.
    if (g.narrow) {
      for (unsigned d : {2u, 3u, 8u, 10u, 4u}) { Op u; u.k = kLane; u.dst = d; u.w = 2; u.src[0] = 1; u.nsrc = 1; p.push_back(u); }
      for (unsigned d : {8u, 10u}) { Op w; w.k = kChw; w.dst = d; w.chw = 0; p.push_back(w); }
    }
    Op ld; ld.k = kLoad; ld.dst = 8; ld.src[0] = 1; ld.nsrc = 1;
    if (g.masked) ld.mask = 0x0000ffffu;   // RA-170: half the lanes inactive, a copy half
    p.push_back(ld);
    if (g.two) { ld.dst = 10; p.push_back(ld); }
    // OA 546: a load on the head load's data issues after the lanes behind
    // it have renamed into the budget, so no unit is free at its issue.
    if (g.tail) { Op t; t.k = kLoad; t.dst = 7; t.src[0] = 8; t.nsrc = 1; p.push_back(t); }
    const unsigned dsts[6] = {9, 11, 12, 13, 14, 15};
    for (unsigned k = 0; k != 48; ++k) {
      Op u; u.k = kLane; u.dst = dsts[k % 6]; u.src[0] = 1; u.nsrc = 1; p.push_back(u);
    }
    Op ex; ex.k = kExit; p.push_back(ex);
    return p;
  };
  auto setup = [&](Env &e) {
    e.miss_extra = 0;
    e.load_add[8] = 400;
    e.load_add[10] = 150;
    for (unsigned w = 0; w != 4; ++w) e.launch(w, w, prog());
  };
  Config c = baseConfig();
  c.l1_spec = false;
  c.phys_regs = 384;
  c.ren_ceil = 24;
  c.ren_floor = 4;
  c.phys_zero = 384;
  c.sectioned = g.narrow;
  if (g.narrow) c.cand = false, c.place = 4;
  unsigned peak = 0;
  {
    Env e(c);
    setup(e);
    for (unsigned k = 0; k != 600; ++k) {
      e.step();
      peak = std::max(peak, c.phys_regs - unsigned(e.core.freeGprs()));
    }
  }
  LateRun r;
  c.late_names = g.mode;
  c.name_budget = r.budget = peak - 4 * ((g.two ? 2 : 1) + 5);
  c.late_reserve = g.reserve;
  c.inject_late_nonhead_reserve = g.nonhead;
  c.inject_late_uncapped = g.uncapped;
  c.late_zero_old = g.zold;
  c.inject_late_zero_old = g.zold_forced;
  c.inject_late_narrow_old = g.narrow_forced;
  c.inject_late_masked = g.masked_forced;
  c.inject_late_issue_overdraw = g.overdraw;
  c.late_pass_rule = g.pass_rule;
  c.late_watchdog = 1500;
  Env e(c);
  setup(e);
  for (unsigned k = 0; k != 3000 && !e.done(); ++k) e.step();
  r.exited = e.done();
  auto &n = e.core.counters;
  r.reserve = n["late.fill_reserve"];
  r.stalled = n["late.fill_stalled_loads"];
  r.stall = n["late.fill_stall"];
  r.capped = n["late.capped"];
  r.late = n["late.rename"];
  r.inelig = n["late.ineligible_old"];
  r.inelig_mask = n["late.ineligible_mask"];
  r.nameless = n["late.nameless"];
  r.issue_named = n["late.issue_named"];
  r.nameless_hit = n["late.nameless_hit"];
  r.lat_sum = n["late.nameless_lat_sum"];
  r.mlc_return = n["late.mlc_return"];
  r.pass_named = n["late.pass_named"];
  r.pass_late = n["late.pass_name_late"];
  r.pass_sum = n["late.pass_lat_sum"];
  for (const std::string &x : e.errors) {
    if (x.find("late-deadlock") != std::string::npos) r.watchdog = true;
    else { ++r.errs; if (r.first.empty()) r.first = x; }
  }
  return r;
}

void testLateNames() {
  {
    const Config probe = baseConfig();   // N-b needs lra and sectioned off (its config check)
    if (probe.load_retire_at_accept || probe.sectioned) {
      std::printf("  OA 532 N-b: skipped under load_retire_at_accept or sectioned\n");
      return;
    }
  }
  auto show = [](const LateRun &x) {
    static char buf[256];
    std::snprintf(buf, sizeof buf, "budget %u: exited %d, watchdog %d, reserve fills %llu, stalled loads %llu (%llu cycles), capped %llu, %zu errors %s",
                  x.budget, x.exited, x.watchdog, (unsigned long long)x.reserve, (unsigned long long)x.stalled,
                  (unsigned long long)x.stall, (unsigned long long)x.capped, x.errs, x.first.c_str());
    return buf;
  };
  auto ok = [](const LateRun &x) { return x.exited && !x.watchdog && !x.errs; };
  auto hung = [](const LateRun &x) { return x.watchdog && !x.exited; };
  g_test = "OA 532 N-b: late names, head fill on the reserve";
  const LateRun a = lateRun({false, 1});
  EXPECT(ok(a) && a.reserve >= 1 && a.stalled == 0 && a.capped == 0, "%s", show(a));
  g_test = "OA 532 N-b: a younger fill stalls until it heads (reserve 2)";
  const LateRun b = lateRun({true, 2});
  EXPECT(ok(b) && b.reserve >= 2 && b.stalled >= 1 && b.stall > 0 && b.capped == 0, "%s", show(b));
  // OA 546 (MA rev 286), mode 3: late at rename, named at the issue to MIU
  // if a unit is free then, else nameless, its data held for the late pass.
  {
    LateArgs g3; g3.two = true; g3.reserve = 2; g3.mode = 3;
    const LateRun m3 = lateRun(g3);
    g_test = "OA 546 N-b: a load issuing with units free is named at issue";
    EXPECT(ok(m3) && m3.late >= 8 && m3.issue_named == m3.late && m3.nameless == 0, "%s; late %llu issue_named %llu nameless %llu",
           show(m3), (unsigned long long)m3.late, (unsigned long long)m3.issue_named, (unsigned long long)m3.nameless);
    LateArgs g4; g4.reserve = 2; g4.mode = 3; g4.tail = true;
    const LateRun m4 = lateRun(g4);
    const unsigned pass = baseConfig().lat_l1_cmpl;
    g_test = "OA 546 N-b: a load issuing with the budget out goes nameless and pays the late pass";
    EXPECT(ok(m4) && m4.nameless >= 1 && m4.issue_named >= 1 && m4.issue_named + m4.nameless == m4.late &&
               m4.lat_sum >= m4.nameless * pass,
           "%s; late %llu issue_named %llu nameless %llu added %llu (pass %u)", show(m4), (unsigned long long)m4.late,
           (unsigned long long)m4.issue_named, (unsigned long long)m4.nameless, (unsigned long long)m4.lat_sum, pass);
    LateArgs g6 = g4; g6.mode = 4;
    const LateRun m6 = lateRun(g6);
    g_test = "OA 547 N-b mode 4: nameless past the budget, and a load named at issue returns its unit past the MLC-miss threshold";
    EXPECT(ok(m6) && m6.nameless >= 1 && m6.issue_named >= 1 && m6.mlc_return >= 1 && m6.lat_sum >= m6.nameless * pass,
           "%s; late %llu issue_named %llu nameless %llu mlc_return %llu", show(m6), (unsigned long long)m6.late,
           (unsigned long long)m6.issue_named, (unsigned long long)m6.nameless, (unsigned long long)m6.mlc_return);
    for (unsigned md : {2u, 4u}) {
      LateArgs g7 = g4; g7.mode = md; g7.pass_rule = true;
      const LateRun m7 = lateRun(g7);
      g_test = "OA 549 N-b late pass: fill + 2 when named by the fill, the name + 15 when named after it";
      EXPECT(ok(m7) && m7.pass_named + m7.pass_late >= 1 && m7.pass_sum >= 2 * m7.pass_named + 15 * m7.pass_late &&
                 m7.pass_named >= 1,
             "mode %u: %s; named %llu late %llu sum %llu", md, show(m7), (unsigned long long)m7.pass_named,
             (unsigned long long)m7.pass_late, (unsigned long long)m7.pass_sum);
    }
    g_test = "OA 546 N-b: mode 3 returns no unit mid-miss";
    EXPECT(m4.mlc_return == 0, "mode 3 mlc_return %llu", (unsigned long long)m4.mlc_return);
    LateArgs g5 = g4; g5.overdraw = true;
    const LateRun m5 = lateRun(g5);
    const bool caught = m5.errs > 0 || m5.watchdog;
    std::printf("  %-24s %s\n", "control late-issue-overdraw", caught ? "caught" : "MISSED");
    g_test = "OA 546 N-b (control: naming at issue past the budget)";
    EXPECT(caught, "control late-issue-overdraw must break the budget: %s", show(m5));
  }
  g_test = "OA 532 N-b: the cap keeps a slot's second load off late at reserve 1";
  const LateRun bc = lateRun({true, 1});
  EXPECT(ok(bc) && bc.capped >= 1, "%s", show(bc));
  g_test = "OA 532 N-b: uncapped, a head whose retire frees a unit repays the reserve";
  const LateRun bp = lateRun({true, 1, false, true, true});
  EXPECT(ok(bp) && bp.reserve >= 2 && bp.stalled >= 1, "%s", show(bp));
  const LateRun c0 = lateRun({false, 0, false, false, true});
  std::printf("  %-24s %s\n", "control late-no-reserve", hung(c0) ? "caught" : "MISSED");
  g_test = "OA 532 N-b (control: no reserve)";
  EXPECT(hung(c0), "with no reserve the head's fill must deadlock: %s", show(c0));
  const LateRun c1 = lateRun({true, 1, true, true, true});
  std::printf("  %-24s %s\n", "control late-nonhead", hung(c1) ? "caught" : "MISSED");
  g_test = "OA 532 N-b (control: a non-head fill takes the reserve)";
  EXPECT(hung(c1), "a non-head taker must deadlock the head: %s", show(c1));
  const LateRun c2 = lateRun({true, 1, false, false, true});
  std::printf("  %-24s %s\n", "control late-uncapped", hung(c2) ? "caught" : "MISSED");
  g_test = "OA 532 N-b (control: no cap, heads that free no unit)";
  EXPECT(hung(c2), "past the cap the second head's fill must deadlock: %s", show(c2));
  // OA 536: the zero-old-name arm, no cap. Loads whose old name is the zero
  // name stay off late; with real old names both go late and every head's
  // retire repays the reserve it used.
  g_test = "OA 536 N-b zero-old-name: zero old names never go late";
  const LateRun z0 = lateRun({true, 1, false, false, false, true});
  EXPECT(ok(z0) && z0.late == 0 && z0.inelig >= 8 && z0.capped == 0, "%s; late %llu inelig %llu", show(z0),
         (unsigned long long)z0.late, (unsigned long long)z0.inelig);
  g_test = "OA 536 N-b zero-old-name: real old names go late uncapped and repay";
  const LateRun z1 = lateRun({true, 1, false, true, false, true});
  EXPECT(ok(z1) && z1.late == 8 && z1.capped == 0 && z1.reserve >= 2 && z1.stalled >= 1, "%s; late %llu", show(z1),
         (unsigned long long)z1.late);
  const LateRun z2 = lateRun({true, 1, false, false, false, true, true});
  std::printf("  %-24s %s\n", "control late-zero-old", hung(z2) ? "caught" : "MISSED");
  g_test = "OA 536 N-b (control: a zero-old-name load forced late)";
  EXPECT(hung(z2), "a forced-late zero-old-name head must deadlock: %s", show(z2));
  const LateRun z3 = lateRun({true, 1, true, true, false, true});
  std::printf("  %-24s %s\n", "control late-nonhead-zold", hung(z3) ? "caught" : "MISSED");
  g_test = "OA 536 N-b (control: a non-head fill takes the reserve, zero-old-name arm)";
  EXPECT(hung(z3), "a non-head taker must deadlock the head: %s", show(z3));
  // OA 537: one rule, a load goes late only if retiring its overwrite frees
  // a whole unit. Under sectioned, old names that are narrow slices of a
  // shared row never go late; the control lets them, and the heads' retires
  // repay nothing.
  {
    LateArgs n; n.two = true; n.reserve = 1; n.zold = true; n.narrow = true;
    g_test = "OA 537 N-b: a narrow-slice old name never goes late (sectioned)";
    const LateRun z4 = lateRun(n);
    EXPECT(ok(z4) && z4.late == 0 && z4.inelig >= 8 && z4.capped == 0, "%s; late %llu inelig %llu", show(z4),
           (unsigned long long)z4.late, (unsigned long long)z4.inelig);
    n.narrow_forced = true;
    const LateRun z5 = lateRun(n);
    std::printf("  %-24s %s\n", "control late-narrow-old", hung(z5) ? "caught" : "MISSED");
    g_test = "OA 537 N-b (control: a narrow-slice old name forced late)";
    EXPECT(hung(z5), "a forced-late narrow-old head must deadlock: %s; late %llu", show(z5), (unsigned long long)z5.late);
  }
  // RA-170: a masked load's copy half writes its inactive lanes to the
  // rename-time name, so N-b holds it off late; the control lets it go late
  // and must hit the check.
  {
    LateArgs m; m.two = true; m.reserve = 1; m.pre = true; m.uncapped = true; m.masked = true;
    g_test = "RA-170 N-b: a masked load never goes late";
    const LateRun z6 = lateRun(m);
    EXPECT(ok(z6) && z6.late == 0 && z6.inelig_mask >= 8, "%s; late %llu inelig_mask %llu", show(z6),
           (unsigned long long)z6.late, (unsigned long long)z6.inelig_mask);
    m.masked_forced = true;
    const LateRun z7 = lateRun(m);
    const bool hit = z7.first.find("RA-170") != std::string::npos;
    std::printf("  %-24s %s\n", "control late-masked", hit ? "caught" : "MISSED");
    g_test = "RA-170 N-b (control: a masked load forced late)";
    EXPECT(hit, "a forced-late masked load must hit the RA-170 check: %s; late %llu", show(z7), (unsigned long long)z7.late);
  }
  // RH's rh-oa532: whatever moves a unit outside rename (a fill, a reserve
  // refill, an unfilled free) must leave the counted credit covering last
  // cycle's allowances under fits_stale 6. Random programs with misses, late
  // names (b) at a tight budget. Each control undoes one fix and must hit
  // the fits_stale 6 CHECK: the reserve counted whole, used or not; a fill
  // that may take a unit an unspent floor is owed; an unfilled free raising
  // the hold before its index reaches the credit.
  auto soak = [](int ctl, bool sec, bool zold = false, unsigned mode = 2) {
    const int before = g_fail;
    uint64_t ret = 0, inel = 0, cap = 0, nl = 0;
    for (unsigned seed = 1; seed <= 6; ++seed) {
      g_test = ctl ? "OA 532 N-b (control: random programs)"
            : zold ? (sec ? "OA 536 N-b zero-old-name: random programs, sectioned" : "OA 536 N-b zero-old-name: random programs")
            : mode == 4 ? "OA 547 N-b mode 4: random programs"
            : sec ? "OA 532 N-b: random programs, late names (b), sectioned" : "OA 532 N-b: random programs, late names (b)";
      Config c = baseConfig();
      c.l1_spec = false;
      c.phys_regs = 384;
      c.phys_zero = 384;
      c.late_names = mode;
      c.late_reserve = 2;
      c.name_budget = 96;   // pool 24 over 4 x (16 + 2): reserve fills and refills every seed
      c.ren_floor = 4;
      c.ren_ceil = 12;
      c.demote_mlc_miss = 15;
      c.late_watchdog = 20000;
      // The squash's prompt RS free these were tuned under. OA 633 (A)'s
      // free a cycle later only moves the schedule, but onto fits_stale 6
      // dips N-b has without it (40 seeds at the prompt free show them;
      // raised to OA in OI-350): kept off until N-b is settled.
      c.sq_free_late = false;
      // The same for OA-645 L1's late RS count (rs_late_lag 1 moves the
      // schedule onto another of those dips, and off late-unfilled-now's).
      c.rs_late_lag = 0;
      // And OA 650's rs_free_lag 1, which moves it off late-unfilled-now's dip too.
      c.rs_free_lag = 0;
      // And OA 752's discard reserve, the same (its hang needs rs_free_lag 1).
      c.discard_reserve = 0;
      c.inject_late_reserve_seen = ctl == 1;
      c.inject_late_room_no_floor = ctl == 2;
      c.inject_late_unfilled_now = ctl == 3;
      if (ctl == 3) {   // the geometry it was tuned at (DA rev 139 moved the defaults)
        c.rs_miu = 15;
        c.rob_depth = 32;
      }
      c.sectioned = sec;
      c.late_zero_old = zold;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 40;
      e.miss_extra = 120;
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
      e.finish(400000);
      ret += e.core.counters["late.mlc_return"];
      inel += e.core.counters["late.ineligible_old"];
      cap += e.core.counters["late.capped"];
      nl += e.core.counters["late.nameless"];
    }
    if (mode == 4 && !ctl)
      EXPECT(ret > 0 && nl > 0, "mode 4 must both go nameless and return units mid-miss: mlc_return %llu, nameless %llu",
             (unsigned long long)ret, (unsigned long long)nl);
    if (zold && !ctl)
      EXPECT(ret > 0 && inel > 0 && cap == 0, "the arm must send loads late, hold zero-old ones off, cap none: late %llu, ineligible %llu, capped %llu",
             (unsigned long long)ret, (unsigned long long)inel, (unsigned long long)cap);
    const bool clean = g_fail == before;
    if (ctl) g_fail = before;
    return clean;
  };
  soak(0, false);
  soak(0, true);   // a late row's unit returns with the row (ret_late)
  soak(0, false, true);   // OA 536: uncapped, zero old names never late
  soak(0, true, true);
  // Modes 1, 3 and 4 (late at rename) under this soak still trip the
  // fits_stale 6 allowance check after a squash frees an unfilled late
  // name (OI handoff); soaked once mode 4 is priced against mode 2.
  // OA 540, the tag form's caps: one late fill and one threshold rewrite a
  // cycle, the fill popping its name through rename's last GPR port. Random
  // programs, variant (b), every environment check; the caps must bind
  // (holds and steals counted). Each control lifts one and must hit its
  // OA 540 check.
  auto capped = [](int ctl, uint64_t *hold_f, uint64_t *hold_r, uint64_t *steal) {
    const int before = g_fail;
    bool hit = false;
    *hold_f = *hold_r = *steal = 0;
    for (unsigned seed = 1; seed <= 6; ++seed) {
      g_test = ctl ? "OA 540 N-b (control: the tag form's caps)" : "OA 540 N-b: one fill, one return a cycle, the fill on port 3";
      Config c = baseConfig();
      c.l1_spec = false;
      c.phys_regs = 384;
      c.phys_zero = 384;
      c.late_names = 2;
      c.late_reserve = 2;
      c.name_budget = 128;   // loose enough that rename wants its 4 names in a fill cycle
      c.ren_floor = 4;
      c.ren_ceil = 12;
      c.demote_mlc_miss = 15;
      c.late_watchdog = 20000;
      c.late_fill_cap = 1;
      c.late_ret_cap = 1;
      c.late_fill_steal = true;
      c.inject_late_fill_cap = ctl == 1;
      c.inject_late_ret_cap = ctl == 2;
      c.inject_late_steal = ctl == 3;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 40;
      e.miss_extra = 120;
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
      // finish() reports and clears the errors, so look as they arrive.
      auto prev = e.core.on_error;
      e.core.on_error = [&hit, prev](const std::string &m) {
        if (m.find("OA 540") != std::string::npos) hit = true;
        prev(m);
      };
      g_quiet = ctl != 0;
      e.finish(400000);
      g_quiet = false;
      *hold_f += e.core.counters["late.fill_cap_hold"];
      *hold_r += e.core.counters["late.ret_cap_hold"];
      *steal += e.core.counters["late.fill_steal_stall"];
    }
    const bool clean = g_fail == before;
    if (ctl) g_fail = before;
    return ctl ? hit : clean;
  };
  {
    uint64_t hf, hr, st;
    capped(0, &hf, &hr, &st);
    g_test = "OA 540 N-b: one fill, one return a cycle, the fill on port 3";
    EXPECT(hf > 0 && hr > 0 && st > 0, "the caps must bind: fill holds %llu, return holds %llu, stalls on a stolen port %llu",
           (unsigned long long)hf, (unsigned long long)hr, (unsigned long long)st);
    const char *cn[] = {nullptr, "late-fill-cap", "late-ret-cap", "late-steal"};
    for (int k = 1; k <= 3; ++k) {
      const bool h = capped(k, &hf, &hr, &st);
      std::printf("  %-24s %s\n", (std::string("control ") + cn[k]).c_str(), h ? "caught" : "MISSED");
      g_test = "OA 540 N-b (control: the tag form's caps)";
      EXPECT(h, "control %s must hit its OA 540 check", cn[k]);
    }
  }
  const char *names[] = {nullptr, "late-reserve-seen", "late-room-no-floor", "late-unfilled-now"};
  for (int k = 1; k <= 3; ++k) {
    const bool cs = soak(k, false);
    std::printf("  %-24s %s\n", (std::string("control ") + names[k]).c_str(), !cs ? "caught" : "MISSED");
    g_test = "OA 532 N-b (control: random programs)";
    EXPECT(!cs, "control %s must leave the credit under the allowances", names[k]);
  }
}

/// OA 535 option B's stand-in (Config::opt_b). Four warps, each a load that
/// misses long (r8), a chain on it, then independent loads that need RS_MIU
/// rows: with B the long load frees its row at demote_mlc_miss and its chain
/// waits in the buffer, so the later loads issue under it. Then random
/// programs with misses, B on, under every environment check. The control
/// hides the buffer from rename: a consumer renamed after the park enters RS
/// with no producer and reads r8 before its fill (dataflow).
struct OptbRun { uint64_t cycles = 0, park = 0, moved = 0, renamed_in = 0, reinsert = 0; bool clean = true; };
OptbRun optbRun(unsigned depth, bool unmarked) {
  auto prog = [&] {
    std::vector<Op> p;
    Op ld; ld.k = kLoad; ld.dst = 8; ld.src[0] = 1; ld.nsrc = 1; p.push_back(ld);
    Op a; a.k = kLane; a.dst = 9; a.src[0] = 8; a.nsrc = 1; p.push_back(a);
    // independent loads, then late consumers of r8 and r9 (renamed after the park)
    for (unsigned d : {10u, 11u, 12u, 13u}) { Op l; l.k = kLoad; l.dst = d; l.src[0] = 1; l.nsrc = 1; p.push_back(l); }
    for (unsigned k = 0; k != 24; ++k) { Op u; u.k = kLane; u.dst = 14 + (k & 1); u.src[0] = 2; u.nsrc = 1; p.push_back(u); }
    Op b; b.k = kLane; b.dst = 14; b.src[0] = 9; b.src[1] = 8; b.nsrc = 2; p.push_back(b);
    Op c2; c2.k = kLane; c2.dst = 15; c2.src[0] = 14; c2.nsrc = 1; p.push_back(c2);
    Op ex; ex.k = kExit; p.push_back(ex);
    return p;
  };
  Config c = baseConfig();
  c.l1_spec = false;
  c.rs_miu = 4;
  c.demote_mlc_miss = 20;
  c.opt_b = depth;
  c.inject_optb_unmarked = unmarked;
  OptbRun r;
  const int before = g_fail;
  {
    Env e(c);
    e.miss_extra = 0;
    e.load_add[8] = 300;
    for (unsigned w = 0; w != 4; ++w) e.launch(w, w, prog());
    g_quiet = unmarked;
    e.finish(20000);
    g_quiet = false;
    r.cycles = e.t;
    auto &n = e.core.counters;
    r.park = n["optb.park"];
    r.moved = n["optb.moved"];
    r.renamed_in = n["optb.renamed_in"];
    r.reinsert = n["optb.reinsert"];
  }
  r.clean = g_fail == before;
  if (unmarked) g_fail = before;
  return r;
}

void testOptB() {
  {
    const Config probe = baseConfig();
    if (probe.load_retire_at_accept || probe.late_names) {
      std::printf("  OA 535 B: skipped under load_retire_at_accept or late_names\n");
      return;
    }
  }
  g_test = "OA 535 B: off, the baseline";
  const OptbRun off = optbRun(0, false);
  g_test = "OA 535 B: a parked load's chain waits in the buffer";
  const OptbRun on = optbRun(32, false);
  EXPECT(on.park >= 4 && on.moved >= 4 && on.renamed_in >= 4 && on.reinsert == on.moved + on.renamed_in,
         "park %llu moved %llu renamed_in %llu reinsert %llu", (unsigned long long)on.park,
         (unsigned long long)on.moved, (unsigned long long)on.renamed_in, (unsigned long long)on.reinsert);
  EXPECT(on.cycles < off.cycles, "B took %llu cycles, off %llu: the freed rows should let the later loads issue",
         (unsigned long long)on.cycles, (unsigned long long)off.cycles);
  std::printf("  OA 535 B: %llu cycles off, %llu on (park %llu, moved %llu, renamed in %llu)\n",
              (unsigned long long)off.cycles, (unsigned long long)on.cycles, (unsigned long long)on.park,
              (unsigned long long)on.moved, (unsigned long long)on.renamed_in);
  g_test = "OA 535 B: a full buffer parks nothing more and stalls its readers";
  const OptbRun small = optbRun(1, false);
  (void)small;
  for (unsigned seed = 1; seed <= 6; ++seed) {
    g_test = "OA 535 B: random programs with misses";
    Config c = baseConfig();
    c.rs_miu = 5;
    c.demote_mlc_miss = 15;
    c.opt_b = 16;
    std::mt19937 rng(seed);
    Env e(c, seed);
    e.miss_pct = 40;
    e.miss_extra = 120;
    for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
    e.finish(400000);
  }
  // RH oa536: a store waiting in the buffer has no RS row, and a younger
  // load passed it and read memory the store had not yet written. A
  // buffered memop holds younger memops as an unissued RS entry does.
  auto order = [&](bool inject) {
    Config c = baseConfig();
    c.l1_spec = false;
    c.rs_miu = 4;
    c.demote_mlc_miss = 20;
    c.opt_b = 32;
    c.inject_optb_mem = inject;
    Env e(c);
    e.keep_log = true;
    e.miss_extra = 0;
    e.load_add[8] = 300;
    std::vector<Op> p;
    Op ld; ld.k = kLoad; ld.dst = 8; ld.src[0] = 1; ld.nsrc = 1; p.push_back(ld);           // tid 1: misses long
    Op st; st.k = kStore; st.src[0] = 8; st.src[1] = 8; st.nsrc = 2; p.push_back(st);      // tid 2: waits on it
    Op l2; l2.k = kLoad; l2.dst = 10; l2.src[0] = 0; l2.nsrc = 1; p.push_back(l2);         // tid 3: ready, younger
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    e.finish(20000);
    uint64_t at[4] = {~0ull, ~0ull, ~0ull, ~0ull};
    for (size_t cyc = 0; cyc != e.log.size(); ++cyc)
      for (const Memop &m : e.log[cyc].memops) if (m.tid < 4 && at[m.tid] == ~0ull) at[m.tid] = cyc;
    const uint64_t moved = e.core.counters[inject ? "optb.moved" : "optb.blocked_mem"];
    return std::make_pair(moved, at[3] >= at[2] && at[2] != ~0ull);
  };
  g_test = "OA 535 B: a store waiting on a parked load keeps the park off";
  const auto ok = order(false);
  EXPECT(ok.first >= 1 && ok.second, "blocked_mem %llu, younger load not before the store %d",
         (unsigned long long)ok.first, int(ok.second));
  const auto bad = order(true);
  std::printf("  %-24s %s\n", "control optb-mem", bad.first >= 1 && !bad.second ? "caught" : "MISSED");
  g_test = "OA 535 B (control: memops enter the buffer)";
  EXPECT(bad.first >= 1 && !bad.second, "the younger load must pass the buffered store");

  const OptbRun ctl = optbRun(32, true);
  std::printf("  %-24s %s\n", "control optb-unmarked", !ctl.clean ? "caught" : "MISSED");
  g_test = "OA 535 B (control: rename never sees a buffered name)";
  EXPECT(!ctl.clean, "a consumer of a parked load must read before its fill");
}

/// slot_verdict_lag (OA 443, re:OI-176): ooe_slot sends map, drained and
/// kill_ack, and releases a killed slot, from flops a cycle after it decides
/// them. Directed: a kill naming nothing, a kill of a warp with loads out,
/// and a demotion, each verdict's cycle at lag 1 exactly one past lag 0's.
/// The control sends them at once under lag 1, and must match lag 0.
struct VerdictTimes { uint64_t ack_none = 0, ack_kill = 0, map = 0, drained = 0; bool ok = true; };
VerdictTimes slotVerdictRun(unsigned lag, bool early) {
  VerdictTimes v;
  {
    Config c = baseConfig();
    c.l1_spec = false;
    c.slot_verdict_lag = lag;
    c.inject_verdict_early = early;
    Env e(c);
    e.keep_log = true;
    e.miss_extra = 50;
    std::vector<Op> p;
    for (unsigned i = 0; i != 3; ++i) { Op ld; ld.k = kLoad; ld.dst = i; ld.nsrc = 1; p.push_back(ld); }
    for (unsigned i = 0; i != 8; ++i) { Op a; a.k = kLane; a.dst = 4; a.src[0] = i % 3; a.nsrc = 1; p.push_back(a); }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    for (unsigned k = 0; k != 20; ++k) e.step();
    const uint64_t t0 = e.t;
    e.core.kill(1u << 7, 1);   // warp 7: OOE holds none
    for (unsigned k = 0; k != 10 && !v.ack_none; ++k) {
      e.step();
      for (unsigned a : e.log.back().kill_acks) if (a == 1) v.ack_none = e.t - t0;
    }
    e.core.kill(1u, 2);
    for (unsigned k = 0; k != 300 && !v.ack_kill; ++k) {
      e.step();
      for (unsigned a : e.log.back().kill_acks) if (a == 2) v.ack_kill = e.t - t0;   // held by the loads, absolute
    }
    v.ok = v.ok && e.errors.empty() && e.core.freeGprs() == c.phys_regs;
  }
  {
    Config c = baseConfig();
    c.l1_spec = false;
    c.slot_verdict_lag = lag;
    c.inject_verdict_early = early;
    Env e(c);
    e.keep_log = true;
    e.miss_extra = 30;
    std::vector<Op> p;
    for (unsigned i = 0; i != 2; ++i) { Op ld; ld.k = kLoad; ld.dst = i; ld.nsrc = 1; p.push_back(ld); }
    for (unsigned i = 0; i != 12; ++i) { Op a; a.k = kLane; a.dst = 4; a.src[0] = i % 2; a.nsrc = 1; p.push_back(a); }
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    for (unsigned k = 0; k != 10; ++k) e.step();
    const uint64_t t0 = e.t;
    e.core.demote(0);
    for (unsigned k = 0; k != 300 && !v.drained; ++k) {
      e.step();
      if (!e.log.back().maps.empty() && !v.map) v.map = e.t - t0;
      for (const Drained &d : e.log.back().drained) if (!d.refused) v.drained = e.t - t0;
    }
    v.ok = v.ok && e.errors.empty();
  }
  return v;
}

void testSlotVerdictLag() {
  g_test = "slot verdict lag";
  const VerdictTimes a = slotVerdictRun(0, false), b = slotVerdictRun(1, false), x = slotVerdictRun(1, true);
  EXPECT(a.ok && b.ok, "checker errors at lag 0 (%d) or 1 (%d)", a.ok, b.ok);
  EXPECT(a.ack_none && a.ack_kill && a.map && a.drained, "lag 0: ack_none %llu ack_kill %llu map %llu drained %llu",
         (unsigned long long)a.ack_none, (unsigned long long)a.ack_kill, (unsigned long long)a.map,
         (unsigned long long)a.drained);
  auto plus1 = [](const VerdictTimes &p, const VerdictTimes &q) {
    return q.ack_none == p.ack_none + 1 && q.ack_kill == p.ack_kill + 1 && q.map == p.map + 1 &&
           q.drained == p.drained + 1;
  };
  EXPECT(plus1(a, b), "lag 1 vs 0: ack_none %llu/%llu ack_kill %llu/%llu map %llu/%llu drained %llu/%llu",
         (unsigned long long)b.ack_none, (unsigned long long)a.ack_none, (unsigned long long)b.ack_kill,
         (unsigned long long)a.ack_kill, (unsigned long long)b.map, (unsigned long long)a.map,
         (unsigned long long)b.drained, (unsigned long long)a.drained);
  EXPECT(!plus1(a, x), "control inject_verdict_early: verdicts still a cycle late");
  std::printf("  slot verdict lag: ack_none %llu->%llu ack_kill %llu->%llu map %llu->%llu drained %llu->%llu; control %s\n",
              (unsigned long long)a.ack_none, (unsigned long long)b.ack_none, (unsigned long long)a.ack_kill,
              (unsigned long long)b.ack_kill, (unsigned long long)a.map, (unsigned long long)b.map,
              (unsigned long long)a.drained, (unsigned long long)b.drained, plus1(a, x) ? "MISSED" : "caught");
}

/// ckpt_free_lag (OA 427, re:OI-164): ooe_rob_w registers the frees and
/// sends each checkpoint's a cycle later. Random mispredicting programs run
/// clean at 0 and 1 (FET's V-46 checker sees no free of a dead checkpoint),
/// with held frees under 1. The control keeps a younger branch's held free
/// across an older branch's redirect, and FET must see it land late.
void testCkptFreeLag() {
  for (const unsigned lag : {0u, 1u}) {
    uint64_t held = 0, wd = 0;
    for (unsigned seed = 1; seed <= 6; ++seed)
      for (int mode = 0; mode < 8; mode += 3) {
        g_test = "ckpt free lag " + std::to_string(lag) + " seed " + std::to_string(seed) + " mode " +
                 std::to_string(mode);
        Config c = randomConfig(seed, mode);
        c.ckpt_free_lag = lag;
        std::mt19937 rng(seed * 4 + unsigned(mode));
        Env e(c, seed * 7 + unsigned(mode));
        e.miss_pct = 30;
        e.data_after_cmpl = c.cmpl_wake_delay;
        const unsigned warps = 1 + seed % 4;
        for (unsigned i = 0; i != warps; ++i)
          e.launch(i * 5, i, randomProgram(rng, 150, true, seed % 2 == 1, (mode & 4) != 0));
        e.finish();
        EXPECT(e.errors.empty(), "%zu checker errors, first: %s", e.errors.size(),
               e.errors.empty() ? "" : e.errors[0].c_str());
        held += e.core.counters["branch.free_held"];
        wd += e.core.counters["branch.free_withdrawn"];
      }
    EXPECT(lag ? held > 0 : held == 0, "lag %u: %llu cycles with a held free", lag, (unsigned long long)held);
    std::printf("  ckpt free lag %u: %llu held, %llu withdrawn\n", lag, (unsigned long long)held, (unsigned long long)wd);
  }
  // Directed: an older branch waits on a missed load and mispredicts; its
  // wrong path holds a younger branch, behind a chain of k dependent ops,
  // that resolves right. The miss latency slides the older a cycle at a
  // time, so some pair puts the younger's resolution a cycle before the
  // older's: its free is held at the redirect and must be withdrawn. The
  // control keeps it, and FET sees a free of a checkpoint the redirect
  // freed (V-46).
  unsigned caught = 0;
  for (const bool control : {false, true}) {
    uint64_t wd = 0;
    for (unsigned n = 0; n != 10 * 16; ++n) {
      const unsigned k = n / 16, add = n % 16;
      g_test = std::string("ckpt free lag directed") + (control ? " (control)" : "") + " k " + std::to_string(k) +
               " add " + std::to_string(add);
      Config c = baseConfig();
      c.ckpt_free_lag = 1;
      c.inject_free_held_kept = control;
      Env e(c);
      e.miss_pct = 100;
      e.miss_extra = 1;              // rnd(1) is 0: the miss latency is fixed
      e.miss_add = add;
      for (unsigned j = 0; j != k; ++j) {
        Op a; a.k = kLane; a.dst = 2; a.src[0] = 2; a.nsrc = 1; e.junk_prog.push_back(a);
      }
      Op s2; s2.k = kSetp; s2.pdst = 2; s2.src[0] = 2; s2.src[1] = 2; s2.nsrc = 2; e.junk_prog.push_back(s2);
      Op b2; b2.k = kBranch; b2.pguard = 2; b2.taken = false; b2.pred_taken = false; e.junk_prog.push_back(b2);
      std::vector<Op> p;
      Op ld; ld.k = kLoad; ld.dst = 1; ld.src[0] = 0; ld.nsrc = 1; p.push_back(ld);
      Op s1; s1.k = kSetp; s1.pdst = 1; s1.src[0] = 1; s1.src[1] = 1; s1.nsrc = 2; p.push_back(s1);
      Op b1; b1.k = kBranch; b1.pguard = 1; b1.taken = true; b1.pred_taken = false; p.push_back(b1);
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p);
      if (control) g_quiet = true;
      const int before = g_fail;
      e.finish();
      g_quiet = false;
      wd += e.core.counters["branch.free_withdrawn"];
      if (control) {
        caught += g_fail != before || !e.errors.empty();
        g_fail = before;
        continue;
      }
      EXPECT(e.errors.empty(), "%zu checker errors, first: %s", e.errors.size(), e.errors.empty() ? "" : e.errors[0].c_str());
    }
    if (!control) EXPECT(wd > 0, "no pair held a younger free at an older redirect (none withdrawn)");
    std::printf("  ckpt free lag directed%s: %llu withdrawn\n", control ? " (control)" : "", (unsigned long long)wd);
  }
  g_test = "ckpt free lag (control)";
  std::printf("  %-24s %s\n", "control free-held-kept", caught ? "caught" : "MISSED");
  EXPECT(caught, "a held free kept across an older redirect should land on a dead checkpoint");
}

/// redirect_send_lag (OA 447, re:OI-179 (3)): ooe_redir's two flops put
/// the redirect and ckpt_free two cycles after the model's send, together
/// (A-58). Random mispredicting programs run clean at 0 and 2, every
/// redirect lagged at 2; the control sends the frees a cycle after the
/// redirects, and FET's V-46 checker must see a free land on a checkpoint
/// a redirect already freed.
void testRedirectSendLag() {
  for (const unsigned lag : {0u, 2u}) {
    uint64_t lagged = 0, sent = 0;
    for (unsigned seed = 1; seed <= 6; ++seed)
      for (int mode = 0; mode < 8; mode += 3) {
        g_test = "redirect send lag " + std::to_string(lag) + " seed " + std::to_string(seed) + " mode " +
                 std::to_string(mode);
        Config c = randomConfig(seed, mode);
        c.redirect_send_lag = lag;
        c.ckpt_free_lag = 1;
        std::mt19937 rng(seed * 4 + unsigned(mode));
        Env e(c, seed * 7 + unsigned(mode));
        e.keep_log = true;
        e.miss_pct = 30;
        e.data_after_cmpl = c.cmpl_wake_delay;
        const unsigned warps = 1 + seed % 4;
        for (unsigned i = 0; i != warps; ++i)
          e.launch(i * 5, i, randomProgram(rng, 150, true, seed % 2 == 1, (mode & 4) != 0));
        e.finish();
        EXPECT(e.errors.empty(), "%zu checker errors, first: %s", e.errors.size(),
               e.errors.empty() ? "" : e.errors[0].c_str());
        lagged += e.core.counters["redirect.send_lagged"];
        for (const Outputs &o : e.log) sent += !o.redirects.empty();
      }
    EXPECT(lag ? lagged > 0 && lagged == sent : lagged == 0, "lag %u: %llu of %llu redirect cycles lagged", lag,
           (unsigned long long)lagged, (unsigned long long)sent);
    std::printf("  redirect send lag %u: %llu redirect cycles, %llu lagged\n", lag, (unsigned long long)sent,
                (unsigned long long)lagged);
  }
  // The control, on testCkptFreeLag's directed pairs: a younger branch
  // resolves right as the miss latency slides an older mispredict past it,
  // so some pair sends its free the cycle before the older's redirect, and
  // a cycle late it lands on the checkpoint that redirect freed (V-46).
  unsigned caught = 0;
  for (const bool control : {false, true}) {
    for (unsigned n = 0; n != 10 * 16; ++n) {
      const unsigned k = n / 16, add = n % 16;
      g_test = std::string("redirect send lag directed") + (control ? " (control)" : "") + " k " + std::to_string(k) +
               " add " + std::to_string(add);
      Config c = baseConfig();
      c.ckpt_free_lag = 1;
      c.redirect_send_lag = 2;
      c.inject_send_free_late = control;
      Env e(c);
      e.miss_pct = 100;
      e.miss_extra = 1;
      e.miss_add = add;
      for (unsigned j = 0; j != k; ++j) {
        Op a; a.k = kLane; a.dst = 2; a.src[0] = 2; a.nsrc = 1; e.junk_prog.push_back(a);
      }
      Op s2; s2.k = kSetp; s2.pdst = 2; s2.src[0] = 2; s2.src[1] = 2; s2.nsrc = 2; e.junk_prog.push_back(s2);
      Op b2; b2.k = kBranch; b2.pguard = 2; b2.taken = false; b2.pred_taken = false; e.junk_prog.push_back(b2);
      std::vector<Op> p;
      Op ld; ld.k = kLoad; ld.dst = 1; ld.src[0] = 0; ld.nsrc = 1; p.push_back(ld);
      Op s1; s1.k = kSetp; s1.pdst = 1; s1.src[0] = 1; s1.src[1] = 1; s1.nsrc = 2; p.push_back(s1);
      Op b1; b1.k = kBranch; b1.pguard = 1; b1.taken = true; b1.pred_taken = false; p.push_back(b1);
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p);
      if (control) g_quiet = true;
      const int before = g_fail;
      e.finish();
      g_quiet = false;
      if (control) {
        caught += g_fail != before || !e.errors.empty();
        g_fail = before;
        continue;
      }
      EXPECT(e.errors.empty(), "%zu checker errors, first: %s", e.errors.size(), e.errors.empty() ? "" : e.errors[0].c_str());
    }
  }
  g_test = "redirect send lag (control)";
  std::printf("  send-free-late: %u pairs caught\n", caught);
  std::printf("  %-24s %s\n", "control send-free-late", caught ? "caught" : "MISSED");
  EXPECT(caught, "frees a cycle behind their redirects should land on a dead checkpoint");
}

/// TI-485 (OA 436, OA 438): a kill withdraws the killed slot's checkpoint
/// frees not yet sent, as a demote does: one resolved in the kill's cycle,
/// or held under ckpt_free_lag, would land after the kill's epoch notice
/// freed the warp's checkpoints in FET (V-46). A run of right-predicted
/// branches is killed at every cycle of a window, at lag 0 and 1, so some
/// kill lands on a free (the bin kill.free_withdrawn). The control keeps
/// those frees, and FET must see a free of a dead checkpoint.
void testKillFreeWithdrawn() {
  unsigned caught = 0;
  for (const bool control : {false, true})
    for (const unsigned lag : {0u, 1u}) {
      uint64_t wd = 0;
      for (unsigned at = 4; at != 64; ++at) {
        g_test = std::string("kill free withdrawn") + (control ? " (control)" : "") + " lag " + std::to_string(lag) +
                 " at " + std::to_string(at);
        Config c = baseConfig();
        c.ckpt_free_lag = lag;
        c.inject_kill_free_kept = control;
        Env e(c);
        std::vector<Op> p;
        for (unsigned i = 0; i != 16; ++i) {
          Op a; a.k = kLane; a.dst = 1 + i % 3; a.src[0] = 1 + (i + 2) % 3; a.nsrc = 1; p.push_back(a);
          Op sp; sp.k = kSetp; sp.pdst = 1 + i % 2; sp.src[0] = a.dst; sp.src[1] = a.dst; sp.nsrc = 2; p.push_back(sp);
          Op b; b.k = kBranch; b.pguard = sp.pdst; b.taken = false; b.pred_taken = false; p.push_back(b);
        }
        Op ex; ex.k = kExit; p.push_back(ex);
        e.launch(0, 0, p);
        if (control) g_quiet = true;
        const int before = g_fail;
        for (unsigned k = 0; k != at; ++k) e.step();
        e.kill(1u, 1);
        for (unsigned k = 0; k != 200; ++k) e.step();
        g_quiet = false;
        wd += e.core.counters["kill.free_withdrawn"];
        if (control) {
          for (const std::string &x : e.errors) caught += x.find("V-46") != std::string::npos;
          g_fail = before;
          continue;
        }
        EXPECT(e.errors.empty(), "%zu checker errors, first: %s", e.errors.size(), e.errors.empty() ? "" : e.errors[0].c_str());
      }
      if (!control) EXPECT(wd > 0, "lag %u: no kill landed on an unsent checkpoint free", lag);
      std::printf("  kill free withdrawn lag %u%s: %llu kills withdrew a free\n", lag, control ? " (control)" : "",
                  (unsigned long long)wd);
    }
  g_test = "kill free withdrawn (control)";
  std::printf("  %-24s %s\n", "control kill-free-kept", caught ? "caught" : "MISSED");
  EXPECT(caught, "a free kept across a kill should land on a dead checkpoint");
}

/// MA-5 (AR 345/347, OA-412): MIU holds a few credits per memop slot and
/// returns each long after its memop. Select must grant a memop only on a
/// credited pipe of its footprint, the lowest, so full-width loads spread
/// past P0 once its credits are out, and nothing goes on an empty slot.
/// The control grants as before MA-5, on the footprint's lowest pipe.
void testMemopCredits() {
  for (const bool sectioned : {true, false})
    for (const bool control : {false, true}) {
      g_test = control ? "memop credits (control)" : "memop credits";
      Config c = baseConfig();
      c.sectioned = sectioned;
      c.inject_no_memop_credit = control;
      Env e(c);
      e.mcred_depth = 2;
      e.mcred_ret = 40;
      std::vector<Op> p;
      for (unsigned k = 0; k != 12; ++k) {
        Op ld; ld.k = kLoad; ld.dst = 1 + k % 8; ld.nsrc = 1; p.push_back(ld);
      }
      Op ex; ex.k = kExit; p.push_back(ex);
      e.launch(0, 0, p);
      if (control) g_quiet = true;
      const int saved = g_fail;
      e.finish();
      g_quiet = false;
      const std::string mode = sectioned ? "sectioned" : "unsectioned";
      if (control) {
        g_fail = saved;
        std::printf("  %-24s %s\n", ("control mcred-" + mode).c_str(), e.mcred_over ? "caught" : "MISSED");
        EXPECT(e.mcred_over != 0, "%s: a select blind to MIU's credits should overrun a slot", mode.c_str());
        continue;
      }
      EXPECT(e.mcred_over == 0, "%s: %u memops sent on a slot with no credit", mode.c_str(), e.mcred_over);
      EXPECT(e.w[0].retired.size() == p.size(), "%s: retired %zu of %zu", mode.c_str(), e.w[0].retired.size(),
             p.size());
      if (sectioned)
        EXPECT(e.mcred_sent[1] + e.mcred_sent[2] + e.mcred_sent[3] != 0,
               "sectioned: every memop went on P0 (%u), none on the next credited pipe", e.mcred_sent[0]);
    }
}

/// OI-133 (OA-17 at L1_WAKE 16): a producer cancelled and granted again at
/// the same edge as a dependant granted on the ready bit its first issue
/// woke. The hop must return the dependant (its stale grant) and the
/// OA-17 check must not fire; without the co-grant term (the control) it
/// confirms on a stale ready bit. The two random cases that found it, at
/// the latencies that found them: L1_WAKE 16 and L1_CMPL 19, pinned here so
/// a later L1_CMPL (RA-43's 18 moves both off the co-grant edge) cannot
/// retire the control silently.
void testCogrant() {
  const char *cases[] = {"random seed 6 mode 6", "random seed 19 mode 7"};
  static bool no_cogrant;
  void (*const saved_hook)(Config &) = g_config_hook;
  g_config_hook = [](Config &c) {
    c.lat_l1_wake = 16;
    c.lat_l1_cmpl = 19;
    // The geometry that found them too (DA rev 139 moved the defaults to
    // RS 30/32, ROB 36, which moves both cases off the co-grant edge).
    c.rs_rcu = 30;
    c.rs_miu = 15;
    c.rob_depth = 32;
    // And the squash's prompt RS free they were found under (OA 633 (A)'s
    // free a cycle later moves both off the edge, as the geometry did).
    c.sq_free_late = false;
    // And the RS's late count an edge sooner (OA-645 L1 moves both off it too).
    c.rs_late_lag = 0;
    // And the RS's allocation a cycle after the free (OA 650's rs_free_lag 1 moves both off it).
    c.rs_free_lag = 0;
    c.inject_no_cogrant = no_cogrant;
  };
  for (const bool control : {false, true}) {
    no_cogrant = control;
    const int saved = g_fail;
    unsigned failed = 0;
    for (const char *t : cases) {
      g_random_only = t;
      const int before = g_fail;
      g_quiet = control;
      testRandom(19);
      g_quiet = false;
      failed += g_fail != before;
    }
    g_random_only.clear();
    if (control) {
      g_fail = saved;
      g_test = "control no-cogrant";
      EXPECT(failed, "the harness missed it");
      std::printf("  %-24s %s\n", "control no-cogrant", failed ? "caught" : "MISSED");
    }
  }
  g_config_hook = saved_hook;
}

// ---- TI-21: a stalled warp, the swap, and the hole it leaves ------------------------

/// stall_hole's warp 0 (OA's rev 129): a load that misses to DRAM, then 64
/// uops each depending on it directly or through the chain, at the usual
/// mix; fetching (f) keeps going with dependent work, so its heads never
/// run out; held (h) ends there.
std::vector<Op> stallProgram(std::mt19937 &rng, bool fetching, unsigned fill) {
  auto r = [&](unsigned k) { return unsigned(rng() % k); };
  std::vector<Op> p;
  for (unsigned i = 0; i != 4; ++i) { Op o; o.k = kRcuOp; o.dst = i; p.push_back(o); }
  Op ld;
  ld.k = kLoad;
  ld.dst = 4;
  ld.src[0] = 0;
  ld.nsrc = 1;
  ld.dram = true;
  ld.fill = fill;
  p.push_back(ld);
  unsigned prev = 4;
  const unsigned n = fetching ? 64 + 600 : 64;
  for (unsigned i = 0; i != n; ++i) {
    Op o;
    const unsigned c = r(100);
    o.k = c < 55 ? kLane : c < 70 ? kRcuOp : c < 88 ? kLoad : kStore;
    const unsigned dep = r(3) == 0 ? 4 : prev;
    o.src[0] = dep;
    o.src[1] = r(4);
    o.nsrc = o.k == kLoad ? 1 : 2;
    if (o.k == kStore) { o.src[0] = dep; o.src[1] = r(4); }
    o.dst = 5 + i % 10;
    if (o.k != kStore) prev = o.dst;
    p.push_back(o);
  }
  Op e;
  e.k = kExit;
  p.push_back(e);
  return p;
}

/// One stall_hole run. arm 0: swap off (no demotion), warp 0's fill 400
/// (OA's rev 129); 1: swap, no parked warp ready (the stress); 2: swap, one
/// parked warp ready from cycle 0; 3: evict, none ready. Arms 1-3 miss to
/// DRAM (700 to 1,300); 4: the reference for arm 2, the parked warp's
/// program live in slot 0 from cycle 0 and no stall, which prices a fourth
/// live warp. solo: warps 1-3 alone.
struct HoleRun {
  uint64_t cycles = 0;          ///< until warps 1-3 have all exited
  bool starved = false;         ///< 800 cycles in which warps 1-3 retired nothing
  unsigned peak[2] = {0, 0};    ///< warp 0's RS entries over its stall, RCU and MIU
  double mean[2] = {0, 0};
  bool gap = false;             ///< arm 2: the slot's gap was measured
  uint64_t empty = 0, T = 0, D = 0, R = 0;
  unsigned swaps = 0;
  uint64_t reads_charged = 0;
};
HoleRun runHole(const Config &c, unsigned seed, bool fetching, int arm, bool solo) {
  Env e(c, seed);
  e.miss_pct = 20;
  std::mt19937 rng(seed), rng0(seed * 977 + 1);
  if (arm && arm != 4) {
    e.swap.rau = true;
    e.swap.mode = arm == 3 ? 2 : 1;
  }
  std::vector<Op> progs[3];
  for (auto &q : progs) q = randomProgram(rng, 300, true);
  if (!solo && arm == 4) {
    // The reference: the program a ready parked warp would run, live in
    // slot 0 from cycle 0, and no stall.
    (void)stallProgram(rng0, fetching, 0);
    e.launch(20, 0, randomProgram(rng0, 300, true));
  } else if (!solo) {
    e.launch(0, 0, stallProgram(rng0, fetching, arm == 0 ? 400 : 0));
  }
  for (unsigned i = 0; i != 3; ++i) e.launch(5 * (i + 1), i + 1, progs[i]);
  if (!solo && arm == 2) e.park(20, randomProgram(rng0, 300, true));   // warp ids are 0-31 (CCV_WARP_CONTEXTS)
  HoleRun h;
  uint64_t last = 0, samples = 0;
  size_t before = 0;
  auto retired13 = [&] {
    size_t n = 0;
    for (const auto &x : e.w) if (x.id && x.id <= 15) n += x.retired.size();
    return n;
  };
  auto done13 = [&] {
    for (const auto &x : e.w) if (x.id && x.id <= 15 && !x.exited) return false;
    return true;
  };
  while (!e.done() && e.t < 60000) {
    e.step();
    const size_t n = retired13();
    if (n != before) { before = n; last = e.t; }
    if (!done13() && e.t - last > 800) h.starved = true;
    // Warp 0's RS room while its fill is out and it holds slot 0.
    const Env::Warp *w0 = solo ? nullptr : e.warpOf(0);
    if (w0 && !w0->parked && !w0->exited && w0->slot == 0 && w0->fill_at && e.t < w0->fill_at) {
      for (unsigned k = 0; k != 2; ++k) {
        const unsigned v = e.core.rsHeldIn(0, k == 1);
        h.peak[k] = std::max(h.peak[k], v);
        h.mean[k] += v;
      }
      ++samples;
    }
    if (done13() && !h.cycles) {
      for (const auto &x : e.w) if (x.id && x.id <= 15) h.cycles = std::max(h.cycles, x.exit_at);
    }
  }
  for (unsigned k = 0; k != 2; ++k) h.mean[k] = samples ? h.mean[k] / double(samples) : 0;
  e.finish(60000);
  for (const Env::Gap &g : e.gaps)
    if (g.warp == 0 && g.rename) {
      h.gap = true;
      h.empty = g.rename - g.head;
      h.T = c.demote_mlc_miss;
      h.D = g.drained - g.demote;
      h.R = g.rename - g.activate;
      break;
    }
  h.swaps = e.swaps;
  return h;
}

/// stall_hole (OA's revs 129-133), every arm, under each go form: warps 1-3
/// against solo, warp 0's RS room over its stall, starvation, and (arm 2)
/// the slot's gap against T + D + 56 + R. Returns the failures of the
/// bounds: 10% held, 15% fetching, no starvation, and the gap.
int stallHole(unsigned seeds, bool print, int only_fix = -1) {
  struct Form { const char *name; unsigned one; };
  const Form forms[] = {{"interleave, shares", 0}, {"one warp", 1}, {"two warps", 2}};
  const char *arms[] = {"swap off (fill 400)", "swap, none ready", "swap, one ready", "evict, none ready",
                        "reference: four live warps"};
  int fails = 0;
  if (print)
    std::printf("| fix | go | arm | variant | warps 1-3 vs solo | worst seed | starved | warp 0 RS peak RCU/MIU | mean RCU/MIU |"
                " gap: empty, bound (T + D + 56 + R) | swaps |\n|---|---|---|---|---|---|---|---|---|---|---|\n");
  const char *fixes[] = {"none", "stall-aware shares", "per-class caps 20 / 10", "decq per warp 6", "decq per warp 4",
                         "decq per warp 6, stall-aware shares"};
  constexpr int kFixes = 6;
  auto applyFix = [](Config &c, int fix) {
    c.share_stall_aware = fix == 1 || fix == 5;
    if (fix == 2) { c.rs_warp_cap_rcu = 20; c.rs_warp_cap_miu = 10; }
    if (fix == 3 || fix == 5) c.decq_warp_max = 6;
    if (fix == 4) c.decq_warp_max = 4;
  };
  // Each fix's cost on the even-stall sweep (OA's rev 130): four warps of
  // the sweep's programs, against no fix, under the decided go.
  if (print) {
    auto sweepRun = [&](const Config &c) {
      uint64_t total = 0;
      for (unsigned seed = 1; seed <= seeds; ++seed) {
        std::mt19937 rng(seed);
        Env e(c, seed);
        e.miss_pct = 20;
        for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
        e.finish();
        total += e.t;
      }
      return double(total) / seeds;
    };
    Config b = baseConfig();
    b.decq = 13;
    const double ref = sweepRun(b);
    std::printf("| fix | even-stall sweep, cycles | vs no fix |\n|---|---|---|\n");
    for (int fix = 0; fix != kFixes; ++fix) {
      Config c = b;
      applyFix(c, fix);
      const double cy = sweepRun(c);
      std::printf("| %s | %.0f | %.3f |\n", fixes[fix], cy, cy / ref);
    }
    std::printf("\n");
  }
  for (int fix = 0; fix != kFixes; ++fix)
  for (const Form &f : forms)
    for (int arm = 0; arm != 5; ++arm)
      for (bool fetching : {false, true}) {
        if (only_fix >= 0 && fix != only_fix) continue;
        Config c = baseConfig();
        c.decq = 13;
        c.rename_one_warp = f.one;
        applyFix(c, fix);
        double sum = 0, worst = 0;
        unsigned starved = 0, pk[2] = {0, 0}, swaps = 0;
        double mn[2] = {0, 0};
        uint64_t worst_gap = 0, gap_bound = 0, gaps = 0, gap_over = 0, Rmax = 0;
        for (unsigned seed = 1; seed <= seeds; ++seed) {
          const HoleRun solo = runHole(c, seed, fetching, arm, true);
          const HoleRun h = runHole(c, seed, fetching, arm, false);
          const double r = double(h.cycles) / double(solo.cycles);
          sum += r;
          worst = std::max(worst, r);
          starved += h.starved;
          for (unsigned k = 0; k != 2; ++k) { pk[k] = std::max(pk[k], h.peak[k]); mn[k] += h.mean[k]; }
          swaps += h.swaps;
          if (h.gap) {
            ++gaps;
            const uint64_t bound = h.T + h.D + 56 + h.R;
            if (h.empty > bound + 2) ++gap_over;
            if (h.empty > worst_gap) { worst_gap = h.empty; gap_bound = bound; }
            Rmax = std::max(Rmax, h.R);
          }
        }
        const double mean = sum / seeds;
        const double lim = fetching ? 1.15 : 1.10;
        // The bounds (OA's revs 129, 131): arms 0, 1 and 2 hold them; evict
        // is reported beside them.
        const bool bound_arm = arm < 3;
        const bool miss = bound_arm && (mean > lim || starved || (arm == 2 && (gap_over || gaps != seeds)));
        if (miss && f.one == 0 && fix == 0) ++fails;   // the decided go: a bench failure
        if (print)
          std::printf("| %s | %s | %s | %s | %.3f%s | %.3f | %u | %u / %u | %.1f / %.1f | %s | %u |\n", fixes[fix], f.name,
                      arms[arm], fetching ? "fetching" : "held", mean, miss ? " (over)" : "", worst, starved, pk[0], pk[1],
                      mn[0] / seeds, mn[1] / seeds,
                      arm == 2 ? (std::to_string(worst_gap) + ", " + std::to_string(gap_bound) + " (R " +
                                  std::to_string(Rmax) + ", " + std::to_string(gaps) + " of " + std::to_string(seeds) +
                                  " seeds" + (gap_over ? ", " + std::to_string(gap_over) + " over" : "") + ")")
                                     .c_str()
                               : "-",
                      swaps);
      }
  return fails;
}

/// RA-17's price (OA's rev 299): migration-heavy runs, TI-21's swap workload
/// (8 warps, 4 resident and 4 parked, evict, 2% of loads to DRAM) on the
/// sectioned select, with the lane ops of each program turned RCU-only at a
/// given share (0: the sweep's own mix; the higher, the denser R). Each line
/// is the mean over seeds of: today's model (rows on ports of their own),
/// rows on R's ports with idle_r_k K, and the same with no force (K 0,
/// unbounded: a migration waits as long as R stays busy). The price is
/// against no force, all else the same; today's model, whose rows charge a
/// PRF read port instead (TI-21), is beside it.
void idleRPrice(unsigned seeds) {
  const unsigned len = std::getenv("OOE_IDLE_R_LEN") ? unsigned(std::atoi(std::getenv("OOE_IDLE_R_LEN"))) : 1500;
  struct R { double cycles = 0, mig = 0; uint64_t forced = 0, waits = 0, worst = 0, rgr = 0; unsigned swaps = 0, unfinished = 0; };
  auto run = [&](unsigned dense, bool rports, unsigned K) {
    R r;
    for (unsigned seed = 1; seed <= seeds; ++seed) {
      Config c = baseConfig();
      c.sectioned = true;
      c.decq = 13;
      c.idle_r_k = K;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 20;
      e.swap.rau = true;
      e.swap.mode = Env::kEvict;
      e.swap.dram_pm = 20;
      e.swap.r_ports = rports;
      auto prog = [&] {
        std::vector<Op> p = randomProgram(rng, len, true);
        for (Op &o : p)
          if (o.k == kLane && unsigned(rng() % 100) < dense) { o.k = kRcuOp; o.nsrc = 0; o.cross = false; }
        return p;
      };
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, prog());
      for (unsigned i = 4; i != 8; ++i) e.park(i, prog());
      while (!e.done() && e.t < 2000000) e.step();
      r.unfinished += !e.done();
      r.cycles += double(e.t);
      r.swaps += e.swaps;
      r.forced += e.core.counters["issue.idle_r"];
      r.rgr += e.core.counters["issue.r"];
      r.waits += e.xfer_waits;
      r.worst = std::max(r.worst, e.xfer_max);
    }
    r.cycles /= seeds;
    return r;
  };
  std::printf("| R-only share of lane ops | rows | K | cycles | vs no force | restores | R grants a cycle | forced idles | "
              "of R's grants | row waits | longest migration | unfinished |\n|---|---|---|---|---|---|---|---|---|---|---|---|\n");
  for (unsigned dense : {0u, 50u, 100u}) {
    const R own = run(dense, false, 0), nf = run(dense, true, 0);
    auto line = [&](const char *rows, unsigned K, const R &r) {
      std::printf("| %u%% | %s | %u | %.0f | %+.2f%% | %u | %.3f | %llu | %.2f%% | %llu | %llu | %u |\n", dense, rows, K,
                  r.cycles, 100.0 * (r.cycles / nf.cycles - 1.0), r.swaps, double(r.rgr) / (r.cycles * seeds),
                  (unsigned long long)r.forced, 100.0 * double(r.forced) / double(std::max<uint64_t>(1, r.rgr)),
                  (unsigned long long)r.waits, (unsigned long long)r.worst, r.unfinished);
    };
    line("own ports", 0, own);
    for (unsigned K : {2u, 4u, 8u}) line("R's ports", K, run(dense, true, K));
    line("R's ports, no force", 0, nf);
  }
}

/// TI-21's workload (1): 8 warps, 4 resident and 4 parked, each a sweep
/// program, 2% of loads missing to DRAM. Swap against swap-off (the parked
/// warps enter as residents exit), per go form, with the swap count, the
/// slots' gaps, and the PRF ports' charge; and the threshold and P swept.
void swapSweep(unsigned seeds) {
  struct R { double cycles = 0, gap = 0, gap_dr = 0; unsigned swaps = 0, gaps = 0, declined = 0, prov = 0, merged = 0, pre = 0; uint64_t wc = 0, prf = 0; };
  auto run = [&](Config c, unsigned mode, unsigned P, bool charge, bool prov = false, bool preempt = false) {
    R r;
    for (unsigned seed = 1; seed <= seeds; ++seed) {
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 20;
      e.swap.rau = true;
      e.swap.mode = mode;
      e.swap.P = P;
      e.swap.dram_pm = 20;
      e.swap.charge_ports = charge;
      e.swap.provisional = prov;
      e.swap.preempt = preempt;
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
      for (unsigned i = 4; i != 8; ++i) e.park(i, randomProgram(rng, 300, true));
      e.finish(200000);
      r.cycles += double(e.t);
      r.swaps += e.swaps;
      r.declined += e.declined;
      r.prov += e.provisional;
      r.merged += e.merged_fills;
      r.pre += e.preempted;
      r.wc += e.write_conflicts;
      r.prf += e.core.counters["select.prf_read_ports"];
      for (const Env::Gap &g : e.gaps)
        if (g.rename) { r.gap += double(g.rename - g.head); r.gap_dr += double(g.rename - g.drained); ++r.gaps; }
    }
    r.cycles /= seeds;
    if (r.gaps) { r.gap /= r.gaps; r.gap_dr /= r.gaps; }
    return r;
  };
  Config base = baseConfig();
  base.decq = 13;
  std::printf("| go | policy | threshold | P | ports charged | cycles | vs swap off | restores | demotes declined | "
              "gap from the miss at the head | from drained | reads held back | write-port short cycles |\n"
              "|---|---|---|---|---|---|---|---|---|---|---|---|---|\n");
  for (unsigned one : {0u, 1u, 2u}) {
    Config c = base;
    c.rename_one_warp = one;
    const char *go = one == 0 ? "interleave, shares" : one == 1 ? "one warp" : "two warps";
    const R off = run(c, 0, 8, true);
    auto line = [&](const char *pol, unsigned thr, unsigned P, bool charge, const R &r) {
      std::printf("| %s | %s | %u | %u | %s | %.0f | %.3f | %u | %u | %.0f | %.0f | %llu | %llu |\n", go, pol, thr, P,
                  charge ? "yes" : "no", r.cycles, r.cycles / off.cycles, r.swaps, r.declined, r.gap, r.gap_dr,
                  (unsigned long long)r.prf, (unsigned long long)r.wc);
    };
    line("swap off", c.demote_mlc_miss, 8, true, off);
    // Evict, the policy (DA), across the threshold; then AR's revs 115-117
    // under it: a free slot with no ready warp restores a not-ready one,
    // provisionally, and (PF-41) a ready warp pre-empts it.
    for (unsigned thr : {25u, 50u, 100u, 150u, 200u, 300u}) {
      Config t = c;
      t.demote_mlc_miss = thr;
      line("evict", thr, 8, true, run(t, Env::kEvict, 8, true));
    }
    for (const bool pre : {false, true}) {
      const R r = run(c, Env::kEvict, 8, true, true, pre);
      line((std::string(pre ? "evict, provisional, pre-empting" : "evict, provisional") + " (" +
            std::to_string(r.prov) + " provisional, " + std::to_string(r.merged) + " replays merged" +
            (pre ? ", " + std::to_string(r.pre) + " pre-empted" : std::string()) + ")")
               .c_str(),
           c.demote_mlc_miss, 8, true, r);
    }
    if (one == 0) {
      for (unsigned P : {1u, 32u}) line("evict", c.demote_mlc_miss, P, true, run(c, Env::kEvict, P, true));
      line("evict", c.demote_mlc_miss, 8, false, run(c, Env::kEvict, 8, false));
    }
    // Swap, the knob.
    line("swap", c.demote_mlc_miss, 8, true, run(c, Env::kSwap, 8, true));
    if (one == 0) {
      const R r = run(c, Env::kSwap, 8, true, true);
      line(("swap, provisional (" + std::to_string(r.prov) + " provisional, " + std::to_string(r.merged) +
            " replays merged)").c_str(), c.demote_mlc_miss, 8, true, r);
    }
  }
}

/// The swap knob's own bench (OA's rev 131), on the 8-warp workload: the
/// environment checks that a demote's squash frees exactly the warp's RS
/// entries and leaves its committed registers, that the first rewind beat is
/// the oldest unretired uop and drained names it, and that no slot runs two
/// warps; every warp retires its whole program, through swaps.
void testSwap() {
  // The policy, evict (DA), under every go form; swap, the knob, beside it.
  // Go forms 1 and 2 (rename_one_warp) are model-only (OA 710, OI-435): the
  // RTL builds form 0 alone.
  uint64_t abandoned = 0;
  for (unsigned mode : {Env::kEvict, Env::kSwap})
    for (unsigned one : {0u, 1u, 2u})
      for (unsigned seed = 1; seed <= 6; ++seed) {
        if (mode == Env::kSwap && one != 0) continue;
        g_test = std::string(mode == Env::kEvict ? "evict" : "swap") + " go " + std::to_string(one) + (one ? " (model-only)" : "") + " seed " +
                 std::to_string(seed);
        Config c = baseConfig();
        c.decq = 13;
        c.rename_one_warp = one;
        std::mt19937 rng(seed);
        Env e(c, seed);
        e.miss_pct = 20;
        e.swap.rau = true;
        e.swap.mode = mode;
        e.swap.dram_pm = 40;
        e.replay_spread = 60;
        // Warp 0's first load misses to DRAM with the longest fill, while
        // every parked warp is ready, so each seed demotes whatever the
        // core's timing (the random misses alone left seed 2 none under
        // squash_act_lag 1).
        for (unsigned i = 0; i != 4; ++i) {
          std::vector<Op> p = randomProgram(rng, 200, true);
          if (i == 0)
            for (Op &o : p)
              if (o.k == kLoad) { o.dram = true; o.fill = e.swap.dram_hi; break; }
          e.launch(i, i, p);
        }
        for (unsigned i = 4; i != 8; ++i) e.park(i, randomProgram(rng, 200, true));
        e.finish(200000);
        EXPECT(e.swaps > 0, "no swap");
        unsigned demotes = 0;
        for (const Env::Gap &g : e.gaps) demotes += g.drained != 0;
        EXPECT(demotes > 0, "no demotion");
        abandoned += e.abandoned;
      }
  // PF-23: the demotions abandoned loads, each answered with replay.
  EXPECT(abandoned > 0, "no demotion abandoned a load (PF-23)");
  // AR's revs 115-117, under evict: provisional restores, their replays
  // merged into the fills still in flight, and (PF-41) a provisional warp
  // pre-empted when a ready one appears; every warp still retires its
  // whole program. A pre-emption is rare here, a few in a run at most, and
  // which seeds reach one moves with the timing (the decode queue's
  // per-warp limit, TI's rev 106), so the check sums twelve seeds: 3
  // pre-emptions at a limit of 6, 5 at 13.
  for (const bool preempt : {false, true}) {
    unsigned prov = 0, merged = 0, pre = 0;
    for (unsigned seed = 1; seed <= 12; ++seed) {
      g_test = std::string(preempt ? "evict, pre-empt" : "evict, provisional") + ", seed " + std::to_string(seed);
      Config c = baseConfig();
      c.decq = 13;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 20;
      e.swap.rau = true;
      e.swap.dram_pm = 40;
      e.swap.provisional = true;
      e.swap.preempt = preempt;
      e.replay_spread = 60;
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 200, true));
      for (unsigned i = 4; i != 8; ++i) e.park(i, randomProgram(rng, 200, true));
      e.finish(200000);
      prov += e.provisional;
      merged += e.merged_fills;
      pre += e.preempted;
    }
    g_test = preempt ? "evict, pre-empt, seeds 1 to 12" : "evict, provisional, seeds 1 to 12";
    EXPECT(prov > 0 && merged > 0, "%u provisional restores, %u replays merged", prov, merged);
    if (preempt) EXPECT(pre > 0, "no provisional warp pre-empted (PF-41)");
  }
  // The control: beats youngest first, so FET resumes past the oldest
  // unretired uop of the lanes that have two beats.
  unsigned caught = 0;
  const int before = g_fail;
  for (unsigned seed = 1; seed <= 6 && !caught; ++seed) {
    g_test = "swap (control)";
    Config c = baseConfig();
    c.decq = 13;
    c.inject_rewind_order = true;
    std::mt19937 rng(seed);
    Env e(c, seed);
    e.miss_pct = 20;
    e.swap.rau = true;
    e.swap.dram_pm = 40;
    for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 200, true));
    for (unsigned i = 4; i != 8; ++i) e.park(i, randomProgram(rng, 200, true));
    g_quiet = true;
    e.finish(200000);
    g_quiet = false;
    caught += g_fail != before;
    g_fail = before;
  }
  std::printf("  %-24s %s\n", "control rewind-order", caught ? "caught" : "MISSED");
  EXPECT(caught, "beats youngest first should break the rewind check");
  // OA 451 (re:OI-186; AR 393): the streaming walk, beats unmerged, under
  // the same swaps; FET's rewind check holds a lane to one beat. Its
  // control: rename drops a uop the walk still holds.
  {
    unsigned demotes = 0, flushed = 0, arrivals = 0;
    for (unsigned seed = 1; seed <= 6; ++seed) {
      g_test = "swap, demote_walk beat_merge 0, seed " + std::to_string(seed);
      Config c = baseConfig();
      c.decq = 13;
      c.demote_walk = true;
      c.beat_merge = false;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 20;
      e.swap.rau = true;
      e.swap.dram_pm = 40;
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 200, true));
      for (unsigned i = 4; i != 8; ++i) e.park(i, randomProgram(rng, 200, true));
      e.finish(200000);
      demotes += unsigned(e.core.counters["demote"]);
      flushed += unsigned(e.core.counters["demote.walk_flushed"]);
      arrivals += unsigned(e.core.counters["demote.walk_arrival"]);
    }
    g_test = "swap, demote_walk, seeds 1 to 6";
    EXPECT(demotes > 0 && flushed > 0, "%u demotes, %u held uops flushed by the walk", demotes, flushed);
    std::printf("  %-24s %u demotes, %u held uops flushed, %u arrivals while held\n", "demote walk", demotes,
                flushed, arrivals);
    caught = 0;
    for (unsigned seed = 1; seed <= 6 && !caught; ++seed) {
      g_test = "swap (control walk-take-held)";
      Config c = baseConfig();
      c.decq = 13;
      c.demote_walk = true;
      c.beat_merge = false;
      c.inject_walk_take_held = true;
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 20;
      e.swap.rau = true;
      e.swap.dram_pm = 40;
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 200, true));
      for (unsigned i = 4; i != 8; ++i) e.park(i, randomProgram(rng, 200, true));
      g_quiet = true;
      e.finish(200000);
      g_quiet = false;
      caught += g_fail != before;
      g_fail = before;
    }
    std::printf("  %-24s %s\n", "control walk-take-held", caught ? "caught" : "MISSED");
    EXPECT(caught, "a held uop taken before the walk passed it should fail");
  }
  // PF-23's control: drained waits for no abandoned load's replay, so it
  // leaves a completion owed to a slot that is freed.
  caught = 0;
  for (unsigned seed = 1; seed <= 6 && !caught; ++seed) {
    g_test = "swap (control drain-early)";
    Config c = baseConfig();
    c.decq = 13;
    c.inject_drain_early = true;
    std::mt19937 rng(seed);
    Env e(c, seed);
    e.miss_pct = 20;
    e.swap.rau = true;
    e.swap.dram_pm = 40;
    e.replay_spread = 60;
    for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 200, true));
    for (unsigned i = 4; i != 8; ++i) e.park(i, randomProgram(rng, 200, true));
    g_quiet = true;
    e.finish(200000);
    g_quiet = false;
    caught += g_fail != before;
    g_fail = before;
  }
  std::printf("  %-24s %s\n", "control drain-early", caught ? "caught" : "MISSED");
  EXPECT(caught, "a drain that waits for no replay should break the PF-23 check");
}

/// Sizing sweep on synthetic four-warp traces, in the design's own modes
/// (bypass and L1 speculation on): cycles per knob value, the mean over
/// several seeds, normalised to the default. The S1 kernels are one warp and
/// short, so they cannot show a knee; this can, until the corpus runs.
void sweep() {
  struct K { const char *name; std::vector<unsigned> vals; unsigned Config::*f; };
  const std::vector<K> ks = {
      {"rs_rcu", {6, 10, 15, 20, 30, 45}, &Config::rs_rcu},
      {"rs_miu", {3, 5, 8, 15, 24}, &Config::rs_miu},
      {"rs_warp_cap", {6, 10, 15, 0}, &Config::rs_warp_cap},
      {"rob_depth", {8, 12, 16, 24, 32}, &Config::rob_depth},
      {"decq", {4, 6, 8, 12, 18}, &Config::decq},
      {"fl_buf", {0, 4, 8, 16}, &Config::fl_buf},
      {"rename_width", {1, 2, 3, 4}, &Config::rename_width},
      {"retire_per_rob", {1, 2, 4}, &Config::retire_per_rob},
      {"rename_one_warp", {0, 1, 2}, &Config::rename_one_warp},
  };
  auto run = [](const Config &c, unsigned seeds = 6) {
    uint64_t total = 0;
    for (unsigned seed = 1; seed <= seeds; ++seed) {
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 20;
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
      e.finish();
      total += e.t;
    }
    return double(total) / seeds;
  };
  Config base = baseConfig();
  // No per-warp limits unless swept: the parameters' "no limit" values
  // equal today's sizes, and would limit a larger one.
  base.rs_warp_cap = base.decq_warp_max = 0;
  const double ref = run(base);
  std::printf("| knob | value | cycles | vs default |\n|---|---|---|---|\n");
  std::printf("| (default) | | %.0f | 1.000 |\n", ref);
  for (const K &k : ks)
    for (unsigned v : k.vals) {
      Config c = base;
      c.*(k.f) = v;
      if (!c.check().empty()) continue;
      const double cy = run(c);
      std::printf("| %s | %u | %.0f | %.3f |\n", k.name, v, cy, cy / ref);
    }
  // The decode queue with same-edge reuse, as before DA's response OI-39.
  for (unsigned v : {6u, 8u, 12u}) {
    Config c = base;
    c.decq = v;
    c.decq_late_credit = false;
    const double cy = run(c);
    std::printf("| decq, decq_late_credit=0 | %u | %.0f | %.3f |\n", v, cy, cy / ref);
  }
  // OA-21 (a): rename's take registered in decq and popped an edge late,
  // its entries holding their credits a cycle more, under each go: the
  // interleave (0), one warp and two warps a cycle. 48 seeds against the
  // default (interleave, the take popped at its own edge).
  // The reference: the interleave with an on-time take and exact credits.
  Config ontime = base;
  ontime.decq_take_late = false;
  ontime.fits_conservative = 0;
  {
    const double r48 = run(ontime, 48);
    for (unsigned w : {0u, 1u, 2u})
      for (unsigned late : {0u, 1u, 2u}) {
        // 2: the take late, the queue an entry larger, against its credit.
        Config c = ontime;
        c.rename_one_warp = w;
        c.decq_take_late = late != 0;
        c.decq += late == 2;
        const double cy = run(c, 48);
        std::printf("| rename_one_warp, decq_take_late (48 seeds, on time %.0f) | %u, %u%s | %.0f | %.3f |\n", r48, w,
                    unsigned(late != 0), late == 2 ? ", decq +1" : "", cy, cy / r48);
      }
  }
  // OA-21 (2): the go's fits against shared credits, exact (the model's
  // running credits) or conservative (less the rename width, for a go that
  // lets several warps take), under each go, the take late, decq 12 and 13.
  {
    const double r48 = run(ontime, 48);
    for (unsigned w : {1u, 2u, 0u})
      for (unsigned dq : {base.decq, base.decq + 1})
        for (unsigned cons : {0u, 1u, 2u, 3u}) {
          if (cons && w == 1) continue;   // one warp's fits are its own
          Config c = ontime;
          c.rename_one_warp = w;
          c.decq_take_late = true;
          c.decq = dq;
          c.fits_conservative = cons;
          const double cy = run(c, 48);
          std::printf("| go, decq, fits (48 seeds, take late, on time %.0f) | %s, %u, %s | %.0f | %.3f |\n", r48,
                      w == 0 ? "interleave" : w == 1 ? "one warp" : "two warps", dq,
                      (const char *[]){"exact", "less the width", "one warp when short", "registered go"}[cons],
                      cy, cy / r48);
        }
  }
  // OI-65 (a): the per-warp fits registered a cycle ahead (fits_stale):
  // a uop taken no sooner than the second cycle after it arrives, frees two
  // cycles late. 48 seeds against the default, under each go.
  {
    const double r48 = run(base, 48);
    for (unsigned w : {0u, 1u, 2u})
      for (unsigned st : {0u, 1u, 2u, 3u, 4u, 5u, 6u, 7u}) {
        Config c = base;
        c.rename_one_warp = w;
        c.fits_stale = st;
        const double cy = run(c, 48);
        std::printf("| rename_one_warp, fits_stale (48 seeds, default %.0f) | %u, %u | %.0f | %.3f |\n", r48, w,
                    unsigned(st), cy, cy / r48);
      }
  }
  // When rename sees this cycle's RS and ROB frees (ren_credit), against
  // the design's TI-19 at cap 4: the same-edge ideal, every free a cycle
  // late (OA's item 4, not accepted) and the 2-step trim. Their differences
  // are a few percent, under six seeds' noise, so these run 48 against
  // their own reference.
  const double ref48 = run(base, 48);
  struct RC { unsigned credit, cap; const char *name; };
  for (const RC &k : {RC{0, 4, "same edge"}, RC{1, 4, "all late"}, RC{2, 2, "TI-19, cap 2"}}) {
    Config c = base;
    c.ren_credit = k.credit;
    c.ren_free_cap = k.cap;
    const double cy = run(c, 48);
    std::printf("| ren_credit (48 seeds, TI-19 cap 4 %.0f) | %s | %.0f | %.3f |\n", ref48, k.name, cy, cy / ref48);
  }
  // Select on the lines as they stand, against the registered ready
  // (OA's response OI-51), 48 seeds: the stale grants it adds, and the
  // replays they cost, apart from the miss replays.
  {
    struct R { double cy = 0, stale = 0, rstale = 0, rmiss = 0; };
    auto runc = [](const Config &c, unsigned seeds) {
      R r;
      for (unsigned seed = 1; seed <= seeds; ++seed) {
        std::mt19937 rng(seed);
        Env e(c, seed);
        e.miss_pct = 20;
        for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
        e.finish();
        r.cy += double(e.t) / seeds;
        r.stale += double(e.core.counters["select.stale_grant"]) / seeds;
        r.rstale += double(e.core.counters["cancel.replay_stale"]) / seeds;
        r.rmiss += double(e.core.counters["cancel.replay"]) / seeds;
      }
      return r;
    };
    for (bool on : {true, false}) {
      Config c = base;
      c.ready_reg = on;
      const R r = runc(c, 48);
      std::printf("| ready_reg (48 seeds; stale grants / their replays / miss replays per run) | %d | %.0f | %.3f | %.1f / %.1f / %.1f |\n",
                  int(on), r.cy, r.cy / ref48, r.stale, r.rstale, r.rmiss);
    }
  }
}


/// The settings audit (OA's rev 122; docs/ooe-model.md, "What the RTL
/// reads"): the sweep's workload, 48 seeds, under the go DA decided
/// (OA-21: the interleave with per-cycle shares, fits_stale 6), counting
/// every admission the RTL's registered fits could not make the same way:
/// a uop taken in the cycle after it arrives (the refill, which the fits
/// do not hold), a take past the slot's registered ROB room and this
/// cycle's retirements, and every refusal on live state behind the
/// allowances (RS room, the free lists, the floors and ceilings, the warp
/// cap). Then the go with each such admission removed, in cycles.
void audit() {
  struct R { double cy = 0; std::map<std::string, double> n; };
  const char *keys[] = {"rename.refill", "rename.refill_fail", "rename.too_young", "audit.rob_past_registered", "audit.rob_refused_within_registered", "audit.rob_refused.full", "audit.rob_refused.tail_valid",
                        "audit.rob_refused.late_credit", "audit.rob_refused.squash_cycle",
                        "stall.share.rs", "stall.share.names", "stall.share_frag",
                        "stall.rs_full.rcu", "stall.rs_full.miu", "stall.rs_warp_cap",
                        "stall.gpr_buffer", "stall.gpr_empty", "stall.gpr_ceiling", "stall.gpr_floor",
                        "stall.pred_buffer", "stall.pred_empty", "stall.pred_floor_ceiling",
                        "stall.rob_full", "stall.rob_slot_held", "stall.rob_late_credit",
                        "hold.chwidth", "hold.barrier", "hold.fault", "hold.inactive", "rename.full_width",
                        "issue.ret_hold", "issue.ret_hold_cancel", "issue.ret_hold_lost_slot"};
  auto run = [&](const Config &c) {
    R r;
    const char *as = std::getenv("AUDIT_SEEDS");   // the audit's runs (48 by default)
    const unsigned seeds = as ? unsigned(std::atoi(as)) : 48;
    for (unsigned seed = 1; seed <= seeds; ++seed) {
      std::mt19937 rng(seed);
      Env e(c, seed);
      e.miss_pct = 20;
      for (unsigned i = 0; i != 4; ++i) e.launch(i, i, randomProgram(rng, 300, true));
      e.finish();
      r.cy += double(e.t) / seeds;
      for (const char *k : keys) r.n[k] += double(e.core.counters[k]) / seeds;
    }
    return r;
  };
  Config base = baseConfig();
  base.fits_stale = 6;
  // AUDIT_RET_EVERY n: every n-th random branch a ret (testRetHold's mix);
  // AUDIT_SECTIONED: the sectioned select, the RTL's (OA's rev 319 pricing).
  if (const char *re = std::getenv("AUDIT_RET_EVERY")) g_random_ret_every = unsigned(std::atoi(re));
  if (std::getenv("AUDIT_SECTIONED")) base.sectioned = true;
  if (const char *ac = std::getenv("AUDIT_CFG")) {   // a setting the audit runs under, as CCV_OOE_CONFIG (e.g. scarce names)
    const std::string e = base.apply(ac);
    if (!e.empty()) { std::fprintf(stderr, "%s\n", e.c_str()); return; }
  }
  const R d = run(base);
  std::printf("audit: the decided go (fits_stale 6), 48 seeds: %.0f cycles\n", d.cy);
  if (std::getenv("AUDIT_BASE_ONLY")) {   // one setting's price: its cycles and counters alone
    std::printf("audit: cycles %.2f\n", d.cy);
    for (const char *k : keys) std::printf("audit:   %-28s %10.1f per run\n", k, d.n.at(k));
    return;
  }
  {
    // OI-74 (iii), OI-75 (b) and OI-76, OA's revs 216 and 219: rename's held
    // and name counts see frees three edges late, the pool's floors are owed
    // from held before last cycle's takes, and the names' pool is formed
    // from last cycle's held. Against all of it exact.
    Config c = base;
    c.held_late = 0;
    c.owed_lag = false;
    c.names_pool_lag = false;
    const R x = run(c);
    std::printf("audit: frees seen at once, the pool exact (held_late 0, owed_lag 0, names_pool_lag 0): %.1f cycles (%+.2f%%)\n",
                x.cy, 100.0 * (x.cy / d.cy - 1));
  }
  {
    // OI-76: the names' pool from last cycle's held (names_pool_lag), against
    // OA's rev 216's form.
    Config c = base;
    c.names_pool_lag = false;
    const R x = run(c);
    std::printf("audit: the names' pool from this cycle's held (names_pool_lag 0): %.1f cycles (%+.2f%%)\n", x.cy,
                100.0 * (x.cy / d.cy - 1));
  }
  {
    // OA's rev 216's lateness, before the free list's second stage.
    Config c = base;
    c.held_late = 2;
    const R x = run(c);
    std::printf("audit: frees two edges late (held_late 2): %.1f cycles (%+.2f%%)\n", x.cy, 100.0 * (x.cy / d.cy - 1));
  }
  for (const char *k : keys) std::printf("audit:   %-28s %10.1f per run\n", k, d.n.at(k));
  Config ny = base;
  ny.take_young = false;
  const R y = run(ny);
  std::printf("audit: no refill (take_young 0): %.0f cycles, %+.1f%%\n", y.cy, 100.0 * (y.cy / d.cy - 1));
  Config rn = base;
  rn.ret_now = true;
  const R t = run(rn);
  std::printf("audit: retirements in their cycle (ret_now 1): %.0f cycles, %+.1f%%; refused within registered %.1f\n",
              t.cy, 100.0 * (t.cy / d.cy - 1), t.n.at("audit.rob_refused_within_registered"));
  rn.take_young = false;
  const R b = run(rn);
  std::printf("audit: both (ret_now 1, take_young 0): %.0f cycles, %+.1f%%\n", b.cy, 100.0 * (b.cy / d.cy - 1));
  // OA's response OI-45: the RTL's wake-to-select loop as composed. A
  // completion's wake a cycle later (cmpl_wake_delay + 1), and the matrix
  // and valid reaching select two cycles later (rename_stages + 2), each
  // and both, under the go slice 4 builds (ret_now 1, take_young 0).
  {
    Config g = base;
    g.ret_now = true;
    g.take_young = false;
    const R r0 = run(g);
    Config a1 = g;
    a1.cmpl_wake_delay += 1;
    const R x1 = run(a1);
    Config a2 = g;
    a2.rename_stages += 2;
    const R x2 = run(a2);
    Config a3 = a1;
    a3.rename_stages += 2;
    const R x3 = run(a3);
    std::printf("audit: loop, against the slice-4 go (%.0f): completion wake +1 %.0f (%+.1f%%), rename_stages +2 %.0f "
                "(%+.1f%%), both %.0f (%+.1f%%)\n", r0.cy, x1.cy, 100.0 * (x1.cy / r0.cy - 1), x2.cy,
                100.0 * (x2.cy / r0.cy - 1), x3.cy, 100.0 * (x3.cy / r0.cy - 1));
    Config b1 = g;
    b1.rename_stages += 1;
    const R y1 = run(b1);
    b1.cmpl_wake_delay += 1;
    const R y2 = run(b1);
    std::printf("audit: loop: rename_stages +1 %.0f (%+.1f%%), with the completion wake +1 %.0f (%+.1f%%)\n", y1.cy,
                100.0 * (y1.cy / r0.cy - 1), y2.cy, 100.0 * (y2.cy / r0.cy - 1));
    Config c1 = g;
    c1.copy_conf_late = true;
    const R z1 = run(c1);
    std::printf("audit: loop: a copy's request a cycle after its sources confirm %.0f (%+.2f%%)\n", z1.cy,
                100.0 * (z1.cy / r0.cy - 1));
  }
  // OI-45's assembled check: the composed RTL's timing, which trio_tb
  // holds the RTL to, on the sectioned select the RTL builds, against the
  // same go with the model's own timing. Each knob alone, then all.
  {
    Config g = base;
    g.ret_now = true;
    g.take_young = false;
    g.sectioned = true;
    const R s0 = run(g);
    std::printf("audit: composed timing, against the sectioned slice-4 go (%.0f):", s0.cy);
    struct K { const char *name; bool Config::*knob; };
    const K ks[] = {{"rs_same_edge 0", nullptr}, {"copy_conf_late", &Config::copy_conf_late},
                    {"req_alloc_lead", &Config::req_alloc_lead}, {"req_rows_late", &Config::req_rows_late},
                    {"miss_lead", &Config::miss_lead}, {"ready_rep_late", &Config::ready_rep_late}};
    Config all = g;
    for (const K &k : ks) {
      Config c = g;
      if (k.knob) c.*k.knob = true; else c.rs_same_edge = false;
      if (k.knob) all.*k.knob = true; else all.rs_same_edge = false;
      const R x = run(c);
      std::printf(" %s %.0f (%+.2f%%),", k.name, x.cy, 100.0 * (x.cy / s0.cy - 1));
    }
    const R xa = run(all);
    std::printf(" all %.0f (%+.2f%%)\n", xa.cy, 100.0 * (xa.cy / s0.cy - 1));
  }
}

/// OI-34: placement and OA-13 arms on synthetic narrow loops, one warp and
/// four. Each kernel is a loop body repeated with a backward taken branch:
///   vaddN: ld a, ld b (N-bit), add, st;
///   redN: ld x, acc += x (loop-carried, N-bit), and the final store;
///   cvt8: ld x (8-bit), x + x (8-bit), a convert to FP32, an FP op, st;
///   aluN: eight N-bit accumulators, initialised, one op each per
///   iteration, each reading a shared narrow operand R12 (lane-bound; alu32
///   is the full-width reference); aluN-self the same with no shared
///   operand (acc = acc op acc), the ceiling for a lone warp;
///   fpN-self: the same in N-bit FP (E4M3 at 8 bits, IS-7), where the
///   unit minimum, not placement, sets the footprint.
/// The loop control (an RCU index add, a 32-bit setp, the branch) is in
/// every body, as compiled code carries it.
void sweepSections() {
  enum KK { kVadd, kRed, kCvt, kAlu, kAluSelf };
  auto body = [](KK kk, unsigned w, unsigned iters, Kind op = kLane) {
    std::vector<Op> p;
    for (unsigned i = 0; i != 4; ++i) { Op o; o.k = kRcuOp; o.dst = i; p.push_back(o); }
    // aluN: the narrow operand R12 and eight accumulators, each initialised.
    for (unsigned r = 4; r != 13 && (kk == kAlu || kk == kAluSelf); ++r) { Op o; o.k = kLane; o.dst = r; o.w = w; p.push_back(o); }
    for (unsigned it = 0; it != iters; ++it) {
      if (kk == kAlu || kk == kAluSelf) {
        // Eight independent accumulators, one op each per iteration.
        for (unsigned j = 0; j != 8; ++j) {
          Op a; a.k = op; a.dst = 4 + j; a.w = w; a.src[0] = 4 + j; a.src[1] = kk == kAlu ? 12 : 4 + j; a.nsrc = 2; p.push_back(a);
        }
      } else {
        Op x; x.k = kLoad; x.dst = 4; x.w = w; x.src[0] = 0; x.nsrc = 1; p.push_back(x);
      }
      if (kk == kAlu || kk == kAluSelf) {
      } else if (kk == kVadd) {
        Op y; y.k = kLoad; y.dst = 5; y.w = w; y.src[0] = 0; y.nsrc = 1; p.push_back(y);
        Op a; a.k = kLane; a.dst = 6; a.w = w; a.src[0] = 4; a.src[1] = 5; a.nsrc = 2; p.push_back(a);
        Op s; s.k = kStore; s.src[0] = 6; s.src[1] = 0; s.nsrc = 2; p.push_back(s);
      } else if (kk == kRed) {
        Op a; a.k = kLane; a.dst = 7; a.w = w; a.src[0] = 7; a.src[1] = 4; a.nsrc = 2; p.push_back(a);
      } else {
        Op a; a.k = kLane; a.dst = 5; a.w = w; a.src[0] = 4; a.src[1] = 4; a.nsrc = 2; p.push_back(a);
        Op c; c.k = kFp; c.dst = 8; c.src[0] = 5; c.nsrc = 1; p.push_back(c);            // cvt to FP32
        Op f; f.k = kFp; f.dst = 9; f.src[0] = 8; f.src[1] = 8; f.nsrc = 2; p.push_back(f);
        Op s; s.k = kStore; s.src[0] = 9; s.src[1] = 0; s.nsrc = 2; p.push_back(s);
      }
      Op r; r.k = kRcuOp; r.dst = 0; r.src[0] = 0; r.nsrc = 1; p.push_back(r);           // index += stride
      Op t; t.k = kSetp; t.pdst = 1; t.src[0] = 0; t.src[1] = 1; t.nsrc = 2; p.push_back(t);
      const bool more = it + 1 != iters;
      Op b; b.k = kBranch; b.pguard = 1; b.taken = b.pred_taken = more; b.backward = true; p.push_back(b);
    }
    if (kk == kRed) { Op s; s.k = kStore; s.src[0] = 7; s.src[1] = 0; s.nsrc = 2; p.push_back(s); }
    Op e; e.k = kExit; p.push_back(e);
    return p;
  };
  struct Kern { const char *name; KK kk; unsigned w; Kind op = kLane; };
  const Kern ks[] = {{"alu8", kAlu, 2}, {"alu16", kAlu, 1}, {"alu32", kAlu, 0}, {"alu8-self", kAluSelf, 2},
                     {"alu32-self", kAluSelf, 0}, {"vadd8", kVadd, 2},
                     {"vadd16", kVadd, 1}, {"red8", kRed, 2}, {"cvt8", kCvt, 2},
                     {"fp8-self", kAluSelf, 2, kFp}, {"fp32-self", kAluSelf, 0, kFp}};
  const char *pn[] = {"slot", "0", "rotate-0", "rotate-slot", "slot+reg"};
  // Footprint and operand spread per bypass group (AR's response OI-34):
  // integer at the kernel's width, FP over every width (cvt writes 32 bits).
  // AR-16: under the decided default (place 0, home = slot index) one
  // warp's narrow ops share a section, so its rows are 1.0x by design.
  std::printf("One-warp rows at place=slot are 1.0x by design (AR-16): narrow rates are aggregate across warps.\n\n");
  std::printf("| kernel | warps | place | OA-13 | cycles | vs slot | element ops/cycle | outside setp cycles | int foot / spread | FP foot / spread | idle sections/cycle | lost resource | rows in use |\n"
              "|---|---|---|---|---|---|---|---|---|---|---|---|---|\n");
  for (const Kern &k : ks)
    for (unsigned warps : {1u, 4u}) {
      double ref = 0;
      for (unsigned place = 0; place != 5; ++place)
        for (int oa13 = 0; oa13 != 2; ++oa13) {
          if (k.kk != kVadd && oa13) continue;   // at most one load per body: OA-13 moves nothing
          if (k.w == 0 && place) continue;        // 32-bit: no placement
          Config c = baseConfig();
          c.sectioned = true;
          c.place = place;
          c.loads_pass_loads = oa13;
          uint64_t cyc = 0, cycles_seen = 0, idle = 0, lost = 0, narrow = 0, full = 0, rows_n = 0, rows_sum = 0;
          // [int, FP] x [footprint, spread]: op count and section sum.
          uint64_t n[2][2] = {}, sum[2][2] = {};
          const unsigned seeds = 4;
          for (unsigned seed = 1; seed <= seeds; ++seed) {
            Env e(c, seed);
            e.miss_pct = 10;
            for (unsigned i = 0; i != warps; ++i) e.launch(i * 5, i, body(k.kk, k.w, 32, k.op));
            e.finish();
            EXPECT(e.errors.empty(), "%s", e.errors.empty() ? "" : e.errors[0].c_str());
            cyc += e.t;
            for (auto &kv : e.core.histograms) {
              const std::string &name = kv.first;
              const bool foot = name.rfind("foot.", 0) == 0, spread = name.rfind("spread.", 0) == 0;
              if (!foot && !spread) continue;
              const std::string gw = name.substr(foot ? 5 : 7);
              int g = -1;
              if (gw == "g0.w" + std::to_string(k.w)) g = 0;
              else if (gw.rfind("g1.", 0) == 0) g = 1;
              if (g < 0) continue;
              for (auto &h : kv.second) { n[g][spread] += h.second; sum[g][spread] += h.first * h.second; }
            }
            for (auto &h : e.core.histograms["sections_idle"]) { cycles_seen += h.second; idle += h.first * h.second; }
            for (auto &h : e.core.histograms["rows_in_use"]) { rows_n += h.second; rows_sum += h.first * h.second; }
            lost += e.core.counters["select.lost_resource"];
            narrow += e.core.counters["select.lane_elem"];
            full += e.core.counters["select.lane_ctl_cycles"];
          }
          const double cy = double(cyc) / seeds;
          if (place == 0 && !oa13) ref = cy;
          auto mean = [&](int g, int sp) { return n[g][sp] ? double(sum[g][sp]) / double(n[g][sp]) : 0.0; };
          char fp[32] = "-";
          if (n[1][0]) std::snprintf(fp, sizeof fp, "%.2f / %.2f", mean(1, 0), mean(1, 1));
          std::printf("| %s | %u | %s | %s | %.0f | %.3f | %.2f | %.2f | %.2f / %.2f | %s | %.2f | %.0f | %.1f |\n", k.name, warps,
                      pn[place], oa13 ? "on" : "off", cy, cy / ref, double(narrow) / double(cyc),
                      cyc > full ? double(narrow) / double(cyc - full) : 0.0, mean(0, 0), mean(0, 1), fp,
                      cycles_seen ? double(idle) / cycles_seen : 0.0, double(lost) / seeds,
                      rows_n ? double(rows_sum) / double(rows_n) : 0.0);
        }
    }
}

} // namespace

#ifdef OOE_TEST_AS_LIBRARY
/// The random tests with a hook on every core cycle: what an RTL testbench
/// runs. Returns the failure count.
int ooeTestRandomHooked(unsigned seeds, void (*hook)(const Core &)) {
  g_cycle_hook = hook;
  testRandom(seeds);
  g_cycle_hook = nullptr;
  return g_fail;
}
/// The same, every core configured first by cfg (a setting the RTL under
/// test assumes, set over each test's own).
int ooeTestRandomHookedWith(unsigned seeds, void (*hook)(const Core &), void (*cfg)(Config &)) {
  g_config_hook = cfg;
  const int f = ooeTestRandomHooked(seeds, hook);
  g_config_hook = nullptr;
  return f;
}
/// The directed tests (every one that drives a core and injects no bug:
/// demotion, kill, restore, faults, squashes and the rest) with a hook on
/// every core cycle, for the paths random traffic does not take. Returns
/// the failure count.
/// The unit test running, for a bench's diagnostics.
const char *ooeTestName() { return g_test.c_str(); }
/// The random tests with every third branch a ret (testRetHold's mix),
/// hooked and configured by cfg: the benches of ret_hold's RTL (OA's rev
/// 293), whose plain random traffic has no rets.
int ooeTestRandomRetsHookedWith(unsigned seeds, void (*hook)(const Core &), void (*cfg)(Config &)) {
  g_random_ret_every = 3;
  const int f = ooeTestRandomHookedWith(seeds, hook, cfg);
  g_random_ret_every = 0;
  return f;
}
/// RA-17's idle-R test (testIdleR, no control) over seeds, hooked and
/// configured by cfg: ooe_sched's idle-R force in test/ooe/trio_tb.cpp.
int ooeTestIdleRHookedWith(unsigned seeds, void (*hook)(const Core &), void (*cfg)(Config &)) {
  g_cycle_hook = hook;
  g_config_hook = cfg;
  testIdleR(false, seeds);
  g_config_hook = nullptr;
  g_cycle_hook = nullptr;
  return g_fail;
}
/// The random programs predict every branch (g_random_predict_all).
void ooeTestPredictAll(bool on) { g_random_predict_all = on; }
/// The width-rename gap's warps (chwidths, readers, then exit), hooked:
/// rat_tb's released slots holding widths (OA 746 (c), cw-release-kept).
int ooeTestCwHooked(void (*hook)(const Core &)) {
  g_cycle_hook = hook;
  testCwRenameGap(true);
  g_cycle_hook = nullptr;
  return g_fail;
}
/// OA 762's P0 reserve at the boundary, hooked (the trio's rsv run): four
/// warps of loads only, so no warp holds an uncommitted store and
/// discard_reserve_cond 1 keeps no reserve but while a discard is queued;
/// all but one of P0's credits leak (Env leak_p0), so P0 runs on its last
/// credit, which an ordinary memop may take only without the reserve (no demotion: a demoted
/// warp is never restored here, and the reserve's discard side is
/// testDiscardReserve's). rsv-ungated (trio_tb's control) holds the RTL's reserve up there, and its
/// grants must diverge from the model's. Returns the failure count.
int ooeTestLeakP0Hooked(unsigned seeds, void (*hook)(const Core &), void (*cfg)(Config &)) {
  g_cycle_hook = hook;
  g_config_hook = cfg;
  for (unsigned seed = 1; seed <= seeds; ++seed) {
    Config c = baseConfig();
    c.sectioned = true;   // the trio's (sameConfig)
    Env e(c, 100 + seed);
    e.miss_extra = 20 + (seed * 37) % 160;
    e.leak_p0 = unsigned(ccv::prov::kMemopCredits) - 1;   // P0 left one credit: the reserve never grants it
    // P1-P3 leak all theirs, so the loads end on P0's last credit (with
    // other pipes credited, select takes them and P0's rule never decides).
    e.leak_port = {0, unsigned(ccv::prov::kMemopCredits), unsigned(ccv::prov::kMemopCredits),
                   unsigned(ccv::prov::kMemopCredits)};
    std::vector<Op> lp;
    for (unsigned k = 0; k != 48; ++k) {
      Op l; l.k = kLoad; l.dst = 1 + k % 6; l.nsrc = 1; lp.push_back(l);
      if (k % 3 == 2) { Op a; a.k = kLane; a.dst = 8; a.src[0] = 1 + k % 6; a.nsrc = 1; lp.push_back(a); }
    }
    Op ex; ex.k = kExit; lp.push_back(ex);
    for (unsigned w = 0; w != 4; ++w) e.launch(w, w, lp);
    g_test = "leak-p0 boundary (seed " + std::to_string(seed) + ")";
    unsigned k = 0;
    for (; k != 20000 && !e.done(); ++k) e.step();
    for (const std::string &x : e.errors) EXPECT(false, "%s", x.c_str());
    EXPECT(e.done(), "not done after %u cycles", k);
    EXPECT(e.mcred_over == 0, "%u memops sent with no credit", e.mcred_over);
  }
  g_config_hook = nullptr;
  g_cycle_hook = nullptr;
  return g_fail;
}
int ooeTestDirectedHooked(void (*hook)(const Core &)) {
  g_cycle_hook = hook;
  testWakeTimes();
  testBypassGroups();
  testL1Spec();
  testL1WakeAfterCmpl();
  testMaskedLoad();
  testSquash();
  testSquashSaturated();
  testFinalBeforeProducer();
  testFloorCeiling();
  testCeilingGo();
  testDemote();
  testRestore();
  testKill();
  testFault();
  testMemFault(true); // ROB slice 4's MIU faults (OI-125), on every hooked bench
  testSectionFaults();
  testBarrier();
  testChwidth();
  testWidthCodes();
  testWidthTraffic();
  testSections();
  testV59();
  testFixedWindowPreds();
  g_cycle_hook = nullptr;
  return g_fail;
}
/// The directed tests likewise, every core configured first by cfg.
/// The random atomics (CAS pairs among them), one warp a core, with a hook
/// on every core cycle, configured by cfg: test/ooe/go_tb.cpp's pairs
/// (OI-79). One warp: the go's per-warp fits are then the cycle's, so the
/// cycle's rename ports, which an atomic's two rows can overrun across
/// warps, never bind beyond them (OI-80). First the directed pair-cut, two
/// warps whose ports never bind; not among the directed tests above, whose
/// other benches build no atomics yet.
int ooeTestAtomicHookedWith(unsigned seeds, void (*hook)(const Core &), void (*cfg)(Config &)) {
  g_cycle_hook = hook;
  g_config_hook = cfg;
  testPairCut();
  testPairHeads();
  testAtomicRandom(seeds, randomConfig);
  g_config_hook = nullptr;
  g_cycle_hook = nullptr;
  return g_fail;
}
/// OA 652's restore-rotation case (testRestoreRotation), hooked and
/// configured by cfg: ooe_go's step-back in test/ooe/go_tb.cpp. Not in
/// ooeTestDirectedHooked, since it runs a 4-entry RCU RS that the other
/// benches' RTL is not built for.
int ooeTestRestoreRotHookedWith(void (*hook)(const Core &), void (*cfg)(Config &)) {
  g_cycle_hook = hook;
  g_config_hook = cfg;
  testRestoreRotation();
  g_config_hook = nullptr;
  g_cycle_hook = nullptr;
  return g_fail;
}
int ooeTestDirectedHookedWith(void (*hook)(const Core &), void (*cfg)(Config &)) {
  g_config_hook = cfg;
  const int f = ooeTestDirectedHooked(hook);
  g_config_hook = nullptr;
  return f;
}
/// The same, with the hook just before each core cycle instead.
int ooeTestRandomPreHooked(unsigned seeds, void (*hook)(const Core &)) {
  g_pre_cycle_hook = hook;
  testRandom(seeds);
  g_pre_cycle_hook = nullptr;
  return g_fail;
}
/// The directed tests with both hooks, before and after each core cycle,
/// every core configured first by cfg (test/ooe/rename_tb.cpp: the free
/// lists' whole interval between two edges, and the cycle's logs).
int ooeTestDirectedPrePostWith(void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &)) {
  g_pre_cycle_hook = pre;
  const int f = ooeTestDirectedHookedWith(post, cfg);
  g_pre_cycle_hook = nullptr;
  return f;
}
/// The parked-idle waits (FA-30, OA 711) with a hook on every core cycle,
/// every core configured first by cfg: test/ooe/rob_tb.cpp's fx-raw control
/// needs a wait whose final_exit the fold clears (OI-436), which the random
/// programs never draw. A barrier, a timed and a monitored wait, each
/// all_waiting with final_exit; nothing holds, so the exit retires after.
int ooeTestParkedIdleHookedWith(void (*hook)(const Core &), void (*cfg)(Config &)) {
  g_cycle_hook = hook;
  g_config_hook = cfg;
  for (const unsigned mode : {0u, 1u, 2u}) {
    g_test = "parked idle, hooked";
    Config c = baseConfig();
    c.l1_spec = false;
    Env e(c);
    std::vector<Op> p;
    Op a; a.k = kLane; a.dst = 1; a.nsrc = 1; p.push_back(a);
    if (mode == 0) { Op b; b.k = kBarrier; b.final = true; p.push_back(b); }
    else { Op w; w.k = kWait; w.mwait = mode == 2; w.nsrc = 1; w.mark = w.final = true; p.push_back(w); }
    Op d; d.k = kLane; d.dst = 2; d.nsrc = 1; p.push_back(d);
    Op ex; ex.k = kExit; p.push_back(ex);
    e.launch(0, 0, p);
    for (unsigned k = 0; k != 60; ++k) e.step();
    EXPECT(e.core.counters["errors"] == 0, "mode %u: errors", mode);
  }
  g_config_hook = nullptr;
  g_cycle_hook = nullptr;
  return g_fail;
}
/// MA 653 (OA 736): the predicate transfer's test with both hooks, every
/// core configured first by cfg: the sectioned rename bench holds ren2's
/// footprint for it to the model's.
int ooeTestPxferPrePostWith(void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &)) {
  g_pre_cycle_hook = pre;
  g_cycle_hook = post;
  g_config_hook = cfg;
  pxferWide(false);
  g_config_hook = nullptr;
  g_cycle_hook = nullptr;
  g_pre_cycle_hook = nullptr;
  return g_fail;
}
/// The parked layout (TI-25: narrow registers parked off position 0, then
/// restore-allocated) with both hooks, every core configured first by cfg:
/// the sectioned rename bench's park-lost control needs it (piece (f)).
int ooeTestParkedPrePostWith(void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &)) {
  g_pre_cycle_hook = pre;
  g_cycle_hook = post;
  g_config_hook = cfg;
  parkedLayout(false, 40);
  restoreCancel();
  g_config_hook = nullptr;
  g_cycle_hook = nullptr;
  g_pre_cycle_hook = nullptr;
  return g_fail;
}
/// The swap test (restore-allocates through rename's ports, piece (f)) with
/// both hooks, every core configured first by cfg (test/ooe/rename_tb.cpp).
/// The queued restores (OA 605 (4), OA 720: CCV_RAU_MIG_MAX accepted in one
/// cycle, at lag 0 and 3) with both hooks, every core configured first by
/// cfg: the rename bench's queue depth, wait and work-conserving checks
/// need restores waiting behind others, which its other tests never queue.
int ooeTestRestoreQueuePrePostWith(void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &)) {
  g_pre_cycle_hook = pre;
  g_cycle_hook = post;
  g_config_hook = cfg;
  // The rename bench's rbusy-late control (OA 709 (B)(i)) needs a take
  // wanted in a restore's first cycle, which this test makes every run.
  g_test = "restore beside take, hooked";
  restoreBesideTake();
  g_test = "restore queue, hooked";
  unsigned m = 0;
  for (const unsigned lag : {0u, 3u}) {
    const unsigned r = restoreQueueRun(lag, false, m);
    EXPECT(r == 0u, "lag %u: checks %u (%u maps)", lag, r, m);
  }
  g_config_hook = nullptr;
  g_cycle_hook = nullptr;
  g_pre_cycle_hook = nullptr;
  return g_fail;
}
int ooeTestSwapPrePostWith(void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &)) {
  g_pre_cycle_hook = pre;
  g_cycle_hook = post;
  g_config_hook = cfg;
  testSwap();
  g_config_hook = nullptr;
  g_cycle_hook = nullptr;
  g_pre_cycle_hook = nullptr;
  return g_fail;
}
/// A bench's run in one of the clock-gating scenarios (docs/rtl-coding-
/// style.md; test/ooe/cg_trace.h), each the model's own traffic, so a bench
/// checks every scenario as it checks any run:
///   idle    a core with nothing launched, for idle_cycles, in each of
///           the random tests' configurations (seed 2's modes), so a bench
///           idles in those it follows;
///   medium  the random tests, DEC delivering one uop on one cycle in
///           three, so the core works on a fraction of cycles;
///   high    the random tests as they are.
/// pre and post are the hooks before and after each core cycle, cfg the
/// settings the RTL under test assumes (any may be null). Returns the
/// failure count.
/// Settings a bench holds each random test to, after the test's own.
void ooeTestRandomOver(void (*cfg)(Config &)) { g_random_config_hook = cfg; }

int ooeTestScenario(const std::string &scenario, unsigned seeds, unsigned idle_cycles,
                    void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &)) {
  g_pre_cycle_hook = pre;
  g_cycle_hook = post;
  g_config_hook = cfg;
  if (scenario == "rx") {
    // ooe_decrx's bench (test/ooe/decrx_tb.cpp): the random tests, and the
    // directed ones that release slots, demote, restore and kill, so a
    // warp's epoch is saved at a release and loaded at its next allocation.
    testRandom(seeds);
    testSwap();
    testDemote();
    testKill();
    testFinalExit();
    testAtomicKill();
    testRxDouble();
  } else if (scenario == "pl") {
    // ooe_rcupl's and ooe_mempl's bench (test/ooe/pl_tb.cpp): the random
    // tests, the atomics' (A1 and A3 memops, A2 on the lanes), MIU credits
    // run dry (a memop above its home) and the squashes that send bulk
    // discards (mispredicts, demotes, kills).
    testRandom(seeds);
    testAtomic();
    testAtomicRandom(2, randomConfig);
    testMemopCredits();
    testDemote();
    testKill();
    testAtomicKill();
  } else if (scenario == "slot") {
    // ooe_slot's bench (test/ooe/slot_tb.cpp): the random tests, and the
    // directed ones that move a slot through every state: demotes (held at
    // an atomic, refused after the exit), restores, kills, barriers.
    testRandom(seeds);
    testSwap();
    testDemote();
    testDemoteRefused();
    testDiscardTail();
    testRestore();
    testKill();
    testFinalExit();
    testAtomicKill();
    testAtomicDemote();
    testBarrierDemote();
    // The reports (OA 435 (9), (10)): faults, the demotion triggers.
    testFault();
    testMemFault();
    testAtomicFault();
    testBarrierFault();
    testMlcTrigger();
    testRetCount();
    testBarrierTimer();
    testParkedIdle();
    testBarInit();
    testBarInitFault();
    testMonitorReport();
    testWaitReport();
    testSlotRandom(seeds * 4);
  } else if (scenario == "ratmap") {
    // ooe_ratmap's bench (test/ooe/ratmap_tb.cpp): slot's, with the parked
    // layout's test and the slot random tests sectioned too, so maps carry
    // positions and narrow widths.
    testRandom(seeds);
    testSwap();
    testDemote();
    testRestore();
    testKill();
    testAtomicDemote();
    testBarrierDemote();
    testParkedLayout();
    testRestoreBesideDemote();
    testMapWait();
    testSlotRandom(seeds * 2);
    testSlotRandom(seeds * 2, true);
  } else if (scenario == "idle") {
    for (int mode = 0; mode != 8; ++mode) {
      Env e(randomConfig(2, mode));
      for (unsigned k = 0; k != idle_cycles; ++k) e.step();
    }
  } else {
    const bool medium = scenario == "medium";
    g_dec_every = medium ? 3 : 1;
    g_dec_width = medium ? 1 : 6;
    testRandom(seeds);
    g_dec_every = 1;
    g_dec_width = 6;
  }
  g_pre_cycle_hook = nullptr;
  g_cycle_hook = nullptr;
  g_config_hook = nullptr;
  return g_fail;
}
#else
int main(int argc, char **argv) {
  // Whole lines on stdout, so a control's verdict line is never split by
  // the FAIL text it provokes on stderr when both go to one log.
  std::setvbuf(stdout, nullptr, _IOLBF, 0);
  unsigned seeds = 25;
  // OOE_TEST_CONFIG="name=value,...": settings over every test's, for the
  // measurement modes' arms (replay_drain=0, decq_warp_max=6).
  static std::string spec;
  if (const char *e = std::getenv("OOE_TEST_CONFIG")) {
    spec = e;
    Config probe;
    const std::string bad = probe.apply(spec);
    if (!bad.empty()) { std::fprintf(stderr, "OOE_TEST_CONFIG: %s\n", bad.c_str()); return 2; }
    g_config_hook = [](Config &c) { c.apply(spec); };
  }
  for (int i = 1; i < argc; ++i)
    if (std::string(argv[i]) == "--seeds" && i + 1 < argc) seeds = unsigned(std::atoi(argv[++i]));
  if (argc > 1 && std::string(argv[1]) == "--sweep-sections") {
    sweepSections();
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--late-lag") {   // OA-645 L1's knob alone, 24 seeds
    testRsLateLag(24);
    std::printf("ooe-test --late-lag: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--obs-lag") {   // OI-354's knob alone
    testObsLag();
    std::printf("ooe-test --obs-lag: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--demote-hold") {   // OA 640's hold alone
    testDemoteHold();
    std::printf("ooe-test --demote-hold: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--first-bind") {   // OA 709 (A)(2)'s check alone
    restoreFirstBind();
    std::printf("ooe-test --first-bind: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--discard-reserve") {   // OA 752's test alone
    testDiscardReserve();
    std::printf("ooe-test --discard-reserve: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--sq-gap") {   // OA 636's assertion alone
    testSqRenameGap();
    std::printf("ooe-test --sq-gap: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--restore-rotation") {   // OA 652's test alone
    testRestoreRotation();
    testRestoreRotation(true);
    std::printf("ooe-test: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--cogrant") {   // OI-133's test alone
    testCogrant();
    std::printf("ooe-test: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--map-wait") {   // OA 604's directed test alone
    testMapWait();
    std::printf("ooe-test --map-wait: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--map-scan") {   // OA 604: seeds for testMapWait
    testSlotRandom(400);
    testSlotRandom(400, true);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--late") {   // OA 532 N-b's tests alone
    testLateNames();
    std::printf("ooe-test: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--optb") {   // OA 535 B's tests alone
    testOptB();
    std::printf("ooe-test: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--atomic") {   // the atomics' tests alone
    testAtomic();
    testAtomicRandom(2, randomConfig);
    std::printf("ooe-test --atomic: %s (%d failure%s)\n", g_fail ? "FAIL" : "PASS", g_fail, g_fail == 1 ? "" : "s");
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--slot-verdict-lag") {   // OA 443's test alone
    testSlotVerdictLag();
    std::printf("ooe-test --slot-verdict-lag: %s (%d failure%s)\n", g_fail ? "FAIL" : "PASS", g_fail, g_fail == 1 ? "" : "s");
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--kill-free") {   // TI-485's kill bin alone
    testKillFreeWithdrawn();
    std::printf("ooe-test --kill-free: %s (%d failure%s)\n", g_fail ? "FAIL" : "PASS", g_fail, g_fail == 1 ? "" : "s");
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--redirect-send-lag") {   // OA 447's test alone
    testRedirectSendLag();
    std::printf("ooe-test --redirect-send-lag: %s (%d failure%s)\n", g_fail ? "FAIL" : "PASS", g_fail, g_fail == 1 ? "" : "s");
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--ckpt-free-lag") {   // OA 427's test alone
    testCkptFreeLag();
    std::printf("ooe-test --ckpt-free-lag: %s (%d failure%s)\n", g_fail ? "FAIL" : "PASS", g_fail, g_fail == 1 ? "" : "s");
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--idle-r") {   // RA-17's test alone
    testIdleR();
    std::printf("ooe-test --idle-r: %s (%d failure%s)\n", g_fail ? "FAIL" : "PASS", g_fail, g_fail == 1 ? "" : "s");
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--r-class") {   // RA-29 (a)'s and (e)'s tests alone
    testRClass();
    testPredSources();
    std::printf("ooe-test --r-class: %s (%d failure%s)\n", g_fail ? "FAIL" : "PASS", g_fail, g_fail == 1 ? "" : "s");
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--audit") {
    audit();
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--stall-hole") {
    const char *only = std::getenv("OOE_TEST_HOLE_FIX");   // one fix's rows, by its index
    const int f = stallHole(seeds == 25 ? 48 : seeds, true, only ? std::atoi(only) : -1);
    std::printf("stall_hole: %d bound(s) missed by the decided go\n", f);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--idle-r-price") {   // RA-17's price
    idleRPrice(seeds == 25 ? 24 : seeds);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--swap-sweep") {
    swapSweep(seeds == 25 ? 48 : seeds);
    return g_fail ? 1 : 0;
  }
  if (argc > 1 && std::string(argv[1]) == "--sweep") {
    sweep();
    return g_fail ? 1 : 0;
  }
  if (std::getenv("OOE_TEST_SWAP")) {     // the swap bench alone, for debugging
    testDemoteRefused();
    testParkedLayout();
    testFinalExit();
    testWidthFromTable();
    testMlcTrigger();
    testRetCount();
    testSwap();
    std::printf("ooe-test: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (std::getenv("OOE_TEST_ATOMIC")) {   // the atomic tests alone, for debugging
    testAtomic();
    testAtomicFault();
    testAtomicKill();
    testAtomicDemote();
    testAtomicRandom(seeds, randomConfig);
    std::printf("ooe-test: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
    return g_fail ? 1 : 0;
  }
  if (std::getenv("OOE_TEST_ONLY")) {   // one random case, for debugging
    testRandom(seeds);
    return g_fail ? 1 : 0;
  }
  testWakeTimes();
  testBypassGroups();
  testL1Spec();
  testL1WakeAfterCmpl();
  testMaskedLoad();
  testSquash();
  testSquashSaturated();
  testFinalBeforeProducer();
  testFloorCeiling();
  testResolveLagRetire();
  testSqRenameGap();
  testCwRenameGap();
  testObsLag();
  testDemoteHold();
  testRobAllocLag();
  testLoadRetireAtAccept();
  testLraConsumerTrigger();
  testMoOut();
  testLraSafe();
  testLateNames();
  testOptB();
  testCkptFreeLag();
  testRedirectSendLag();
  testSlotVerdictLag();
  testKillFreeWithdrawn();
  testRetHold();
  testIdleR();
  testRClass();
  testPredSources();
  testCeilingGo();
  testDemote();
  testRestore();
  testRestore(3);   // OI-427
  testRestoreQueue();
  testKill();
  testFault();
  testSectionFaults();
  testBarrier();
  testBarrierDemote();
  testStraggler();
  testBarBufDepth();
  testBarPend();
  testBarrierTimer();
  testParkedIdle();
  testBarInit();
  testBarInitFault();
  testMonitorReport();
  testWaitReport();
  testSerialDecode();
  testBarrierFault();
  testMemFault();
  testMemFault(true);
  testChwidth();
  testChwidthMulti();
  testRet();
  testPartialTaken();
  testWidthTraffic();
  testWidthCodes();
  testWidthFault();
  testSizedAndConverged();
  testFormatFault();
  testSections();
  testFreeVec();
  testFreePad();
  testReadyReg();
  testV59();
  testFixedWindowPreds();
  testRandom(seeds);
  testAtomic();
  testLdPredCopy();
  testNoneIsZero();
  testPxferWide();
  testLdLocal();
  testAtomicFault();
  testAtomicKill();
  testRxDouble();
  testAtomicDemote();
  testAtomicRandom(seeds, randomConfig);
  testPairCut();
  testPairHeads();
  testSwap();
  testDemoteRefused();
  testDiscardTail();
  testRedirectAfterNotice();
  testKillNoticeFirst();
  testSfuInterval();
  testBarCredit();
  testParkedLayout();
  testFinalExit();
  testCtaSlot();
  testFaultOneReg();
  testA3CreditFree();
  testDiscardReserve();
  testReleaseDrop();
  testLaneCtx();
  testCallLink();
  testWidthFromTable();
  testMlcTrigger();
  testRetCount();
  testMlcSplit();
  testPcKept();
  testDueEpoch();
  testRestoreRotation();
  testRestoreRotation(true);
  testKeepRowSettled();
  testRsFreeLag();
  {
    // OI-90 (OA's rev 286): the hold, on the atom-early-wake storm.
    unsigned over[2];
    for (int off = 0; off != 2; ++off) {
      const int saved = g_fail;
      g_row_no_hold = off == 1;
      g_row_over = 0;
      testAtomicRandom(10, randomConfig, 2);
      over[off] = g_row_over;
      g_fail = saved;
    }
    g_row_no_hold = false;
    g_test = "control row-no-hold";
    EXPECT(over[0] == 0, "a row passed 3 dones in flight under the hold (%u times)", over[0]);
    EXPECT(over[1] > 0, "the harness missed it");
    std::printf("  row hold (OI-90): %u rows past 3 without the hold, %u with\n", over[1], over[0]);
    std::printf("  %-24s %s\n", "control row-no-hold", over[1] && !over[0] ? "caught" : "MISSED");
  }
  for (int k : {1, 2, 3, 4, 5, 6}) {
    const char *name = k == 1 ? "control atom-off-head" : k == 2 ? "control atom-early-wake"
                     : k == 3 ? "control a1-base-only" : k == 4 ? "control cas-split"
                     : k == 5 ? "control pair-split" : "control cas-no-pd";
    const int saved = g_fail;
    testAtomicRandom(10, randomConfig, k);
    const bool caught = g_fail != saved;
    g_fail = saved;
    g_test = name;
    EXPECT(caught, "the harness missed it");
    std::printf("  %-24s %s\n", name, caught ? "caught" : "MISSED");
  }
  {
    const char *name = "control in-group-follows";
    const bool caught = !narrowPlacement(true);
    g_test = name;
    EXPECT(caught, "the harness missed it");
    std::printf("  %-24s %s\n", name, caught ? "caught" : "MISSED");
  }
  {
    const char *name = "control partial-taken";
    const int saved = g_fail;
    testPartialTaken(true);
    const bool caught = g_fail != saved;
    g_fail = saved;
    g_test = name;
    EXPECT(caught, "the harness missed it");
    std::printf("  %-24s %s\n", name, caught ? "caught" : "MISSED");
  }
  {
    const char *name = "control no-first-need";
    const int saved = g_fail;
    testPairCut(true);
    const bool caught = g_fail != saved;
    g_fail = saved;
    g_test = name;
    EXPECT(caught, "the harness missed it");
    std::printf("  %-24s %s\n", name, caught ? "caught" : "MISSED");
  }
  {
    const char *name = "control pair-rounds";
    const int saved = g_fail;
    testPairHeads(true);
    const bool caught = g_fail != saved;
    g_fail = saved;
    g_test = name;
    EXPECT(caught, "the harness missed it");
    std::printf("  %-24s %s\n", name, caught ? "caught" : "MISSED");
  }
  testControls();
  testCogrant();
  testReconv();
  testMemopCredits();
  testL1NoHit();
  testL1SafeBeat();
  std::printf("ooe-test: %s (%d failure%s)\n", g_fail ? "FAIL" : "PASS", g_fail, g_fail == 1 ? "" : "s");
  return g_fail ? 1 : 0;
}
#endif
