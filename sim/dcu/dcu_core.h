//===-- dcu_core.h - the DCU's cycle-accurate model -----------*- C++ -*-===//
//
// The DCU block (L1 data cache) as MA's Phase 1 architecture times it (the
// DCU tab of the per-block specs, docs/design-snapshots/dcu-spec.md; the live
// doc wins; DI's handoff docs/dcu-impl.md). Every output on the spec's cycle,
// every hold, stall and idle period, every never-happens condition flagged.
// It is NOT an RTL clone: the arrays are values, and only the state the port
// timing needs is kept (Daniel, 2026-11-02 and 2026-11-10).
//
// The core knows nothing of the skeleton: dcu_block.cpp decodes the channels
// into the structs below and packs the core's outputs back, so the unit tests
// (dcu_test.cpp) drive it directly.
//
// THE CYCLE. cycle(t) is called once per cycle. Its inputs are the requests
// whose PAYLOAD lands in DCU in t (P), each one's valid, and with it its set
// index lead, having landed in t-1 (L). Its outputs are what DCU launches in
// t: each one's valid is on the wire in t+1 and its payload in t+2.
//
// THE PIPES (the MIU tab's L1-hit budget: H is MIU's A1, L = H+2, P = H+3).
// A lookup's data-bank access starts in D, and its response launches in
// D + kLaunch:
//   - A, CCV_LAT_L1_HIT 7 (strawman A, the params' value until MA-26 lands):
//     tags and data read on the lead, D = P, launch D+2 (= H+5);
//   - C, CCV_LAT_L1_HIT 8 (way prediction, CCV_DCU_WAYPRED_BITS k > 0): the
//     predicted way's line read in the payload cycle, D = P, launch D+3
//     (= H+6); a mispredict re-reads the true way in a second, ordinary bank
//     access under the half-rate rule and the queue, so it answers at due + 2
//     at the earliest, as a bank-conflict loser does, not as a late hit
//     (DI-2; MA rev 121, AR 390, OA 442; DCU tab rev 56);
//   - B, CCV_LAT_L1_HIT 9 (tag then data): D = P+1, launch D+3 (= H+7).
// A bank is single ported at half rate: an access holds it for D and D+1.
// The bank of each cycle is arbitrated in that cycle, from what DCU holds
// then (the lead of a D = P lookup landed in P-1, so its payload is in hand).
//===----------------------------------------------------------------------===//
#ifndef CCV_DCU_CORE_H
#define CCV_DCU_CORE_H

#include "ccv_params.h"
#include "dcu_pf.h"

#include <algorithm>
#include <array>
#include <bitset>
#include <cstdint>
#include <deque>
#include <map>
#include <memory>
#include <optional>
#include <set>
#include <string>
#include <vector>

namespace ccv {
namespace dcu {

constexpr unsigned kLineBytes = 128;
using Line = std::array<uint8_t, kLineBytes>;
using Mask = std::bitset<kLineBytes>;
constexpr unsigned kSlots = ccv::prov::kDcacheLookups;

/// What MIU asks (ccv_miu_dcu_req's coh_op, as the block decodes it).
enum class Op { Read, AtomRead, Store };
/// The interim top's test-port classes (rtl/dcu/ccv_dcu.tp.txt, MA 630):
/// a shadow event of one means the run left the L1-hit path (MA 637).
enum TpClass : unsigned {
  kTpMiss = 1u << 0,   ///< a miss buffer, an MLC request: tp_btag*_tw*, tp_bctl*_fw*, tp_wake_ms
  kTpFill = 1u << 1,   ///< a fill, its victim, a notice: tp_btag*_me/mpf, tp_bord*, tp_wake_fb/lq
  kTpStore = 1u << 2,  ///< a store or atomic: tp_bstd*, tp_bstm*, tp_rslot*_ssel, tp_wake_sd
  kTpWb = 1u << 3,     ///< an eviction, a writeback: tp_wb_snt, tp_wake_wb
  kTpPrb = 1u << 4,    ///< a probe: tp_prb_*
  kTpMon = 1u << 5,    ///< a monitor arm, write or wake: tp_mon_*
  kTpPf = 1u << 6,     ///< the prefetcher: tp_pf_*, tp_pfcfg_*
  kTpErr = 1u << 7,    ///< a CE or UE, its fix or park: tp_wake_fx, tp_wake_pk
};
/// What DCU asks MLC (ccv_dcu_mlc_req's coh_op).
enum class MlcOp { Read, Write, AcquireData, AcquirePerm };

/// A request as it lands (its payload cycle).
struct Req {
  unsigned slot = 0, req_id = 0;
  /// A miss waiter's relook (retryWaits): the cycle it became a bank waiter,
  /// where CCV_DCU_LOAD_QUEUE_BOUND starts for it (0: its D).
  uint64_t qd = 0;
  uint64_t pa = 0;   ///< the line's address (line aligned)
  Op op = Op::Read;
  Mask mask;         ///< a store's byte mask
  Line wdata{};      ///< a store's data
  uint64_t tid = 0;  ///< trace identity, carried to the response
  bool reread = false;   ///< pipe C: the true way's read after a mispredict
  bool ent_gone = false; ///< its entry credit went back already (a re-read, a relook)
  bool ce_fix = false;   ///< a CE's second answer: the line re-read through bstm's corrector (MA rev 441 (2))
  int ce_way = -1;       ///< ce_fix: the way its first read hit (MA rev 443 (3b))
  bool ce_ue_done = false;   ///< ce_fix under CCV_DCU_CE_SECOND_UE: its UE answer sent, this re-read corrects
  /// DI-158, MA rev 465 (b): a relook of a read whose answer hit a fill's
  /// victim (reserved, or its line already written) and could not park:
  /// it looks its line up again, a miss once the fill has written.
  bool np_relook = false;
  bool st_lead = false;  ///< a store hit's D0 lead under CCV_DCU_ST_READY: takes the bank, answers nothing (MA rev 515 (ii))
  uint64_t born_p = 0;   ///< a store hit's P, its identity in stp_ (model only)
  uint64_t seq = 0;      ///< landing order, slot order within a cycle: its age in the same-line order (MA rev 444)
  /// A monitor's arm (PF-64, TI-808): a read of its line that arms dcu_mon's
  /// entry for arm_warp at the set and way it hits.
  bool arm = false;
  unsigned arm_warp = 0;
};

/// A response launched on ccv_dcu_miu_rsp.
struct Rsp {
  unsigned slot = 0, req_id = 0;
  bool data = false;   ///< read_data carries a line
  Line line{};
  bool hit = false, mlc_miss = false;
  /// ownership_granted (MA rev 458): an exclusive request (an AtomRead)
  /// answered on a line DCU holds exclusive (owned) once its read is done,
  /// a hit's or the fill's that granted it.
  bool own = false;
  /// The stored bit in error under `line` (MA-28 (c), AR 401), or -1: the
  /// block sends the check bits of `line` as written and this bit flipped.
  int flip = -1;
  /// A second stored bit in error, or -1: with `flip`, a double-bit syndrome
  /// in one word, a recovered UE's first answer (part 4; TI-528, MI-20).
  int flip2 = -1;
  bool ue_first = false;   ///< a recovered UE's first answer; the fill's is its second
  uint64_t tid = 0;
  /// A late answer read from a bank (a queue waiter or a re-read): it takes
  /// any free slot, lowest bank first, and holds its bank until it leaves
  /// (slice 1, response slots); -1 for a contracted answer, on its own slot.
  int bank = -1;
  /// A fill's answer (slice 2, part 1): its miss buffer entry, which stays
  /// valid until every answer has left; -1 for any other.
  int fid = -1;
  uint64_t born = 0;   ///< the cycle it was owed (a late answer's age)
  uint64_t rd = 0;     ///< the cycle it entered the response stage, its bank read's launch (the level's age; MA rev 416)
  bool parked = false; ///< a bank answer that found no slot, moved to the response park (MA-66): its bank is free
  uint64_t pa = 0;     ///< a hit's line (the park's descriptor and pin; MA rev 408)
  int way = -1;        ///< a hit's way, an index into l1_, or -1
  int ent = -1;        ///< a late answer's bank whose entry credit it holds until it launches (MA rev 411 (a)), or -1
  /// A fill's answer: the cycle its fill buffer took the last store it
  /// merged (F + k + 1 for k merged), 0 if none; it may launch only after
  /// (MA-68, AR 505: a store is answered once its bytes are in the line, and
  /// every answer from that fill reads the merged line).
  uint64_t merged = 0;
  /// The park's entry state (DI-153, MA rev 460-461), on a parked answer:
  /// lst, a late answer's entry whose first answer is still owed; ce, the
  /// entry owes the CE's corrected second answer; fly, its re-read is in
  /// flight until this cycle (the re-read's D7, then retired or kept);
  /// stay, it is kept then (late and CE'd, or its re-read CE'd).
  bool lst = false, ce = false, stay = false;
  bool ce_ue_done = false;   ///< a CE entry under CCV_DCU_CE_SECOND_UE: its UE answer sent, its next re-read corrects
  uint64_t fly = 0;
  /// A CE entry's lookup, whose entry credit it holds until its re-read
  /// reads (DCU tab, "Where the park, pin and level sit" (1)).
  bool has_cfx = false;
  Req cfx;
  /// A bank hit's own lookup, for a relook (DI-158, MA rev 465 (b)): an
  /// answer on a fill's victim never parks; lost, it looks up again.
  bool has_rq = false;
  Req rq;
};

/// A request launched on ccv_dcu_mlc_req.
struct MlcReq {
  unsigned id = 0;
  uint64_t pa = 0;
  MlcOp op = MlcOp::Read;
  bool data = false;
  Line line{};
  uint64_t tid = 0;
};

/// A fill or grant landing from ccv_mlc_dcu_rsp.
struct Fill {
  unsigned id = 0;
  Line line{};
  bool miss = false, own = false;
};

struct Config {
  unsigned sets = ccv::prov::kDcuSets, ways = ccv::prov::kDcuWays;
  unsigned banks = ccv::kDcuBanks;
  unsigned age = ccv::prov::kDcuBankAge;   ///< CCV_DCU_BANK_AGE
  unsigned qdepth = 16;                    ///< CCV_DCU_BANK_QDEPTH (MA-25)
  unsigned stdata = 12;                    ///< CCV_DCU_BANK_STDATA (MA-25)
  bool credits_strict = true;    ///< an overflow fails (MIU holds credits since 92e3d2a2), else a bin
  unsigned lat_hit = ccv::prov::kLatL1Hit; ///< CCV_LAT_L1_HIT: picks pipe A, B or C
  unsigned wp_bits = ccv::prov::kDcuWaypredBits;     ///< CCV_DCU_WAYPRED_BITS (MA-26)
  bool wp_recent = ccv::prov::kDcuWaypredSel == 1;   ///< CCV_DCU_WAYPRED_SEL: 1 recent, 0 index
  bool wp_mru = false;   ///< CCV_DCU_WAYPRED_SEL=mru: the set's MRU way, no tag fold (MA-29, pricing)
  unsigned gap = ccv::prov::kDcuGap;   ///< CCV_DCU_GAP: a store hit's read to its write (MA-17, TI-483)
  /// Test knob (DI-38, TI-530): MLC's writeback acknowledgement takes
  /// effect this many cycles after it lands, so its line stays in the
  /// writeback buffer longer and a refetch meets it (CCV_DCU_WB_ACK_DELAY).
  unsigned wb_ack_delay = 0;
  /// A fill's victim pick, cycles after F (DI-39, MA rev 177): 1 is the
  /// model's form; 2 is the RTL's (a lead at F+1 from dcu_mshr's F read,
  /// the payload at F+2), its write waiter a cycle later too
  /// (CCV_DCU_VICTIM_AT; priced once TI's tblat lands).
  unsigned victim_at = 1;
  /// Cycles after the way that a valid victim's dirty bit reaches dcu_bctl
  /// (dcu_bord's row read; DI's pricing for the EvictR build, task 49): a
  /// fill with a valid victim, and its EvictR, wait that much longer (0: the
  /// spec's form; 2 since MA rev 592, the RTL's timing: the bit lands at
  /// V + 1 and the grant reads it from a flop at V + 2, DI-256).
  unsigned vdirty_lag = 2;
  unsigned lat_notice = ccv::prov::kLatFillNotice;   ///< CCV_LAT_FILL_NOTICE
  bool notice = false;           ///< refill notices: off by default, CCV_DCU_NOTICE=1 on (DI-4, MA rev 130)
  unsigned park = ccv::prov::kDcuPark;   ///< CCV_DCU_PARK, descriptor park entries (MA-66; MA rev 423: banks x (k + i) = 32, never full), shared; 0: none (a late answer holds its bank)
  unsigned park_inflight = ccv::prov::kDcuParkInflight;   ///< CCV_DCU_PARK_INFLIGHT, i: a bank's reads in flight that may park past its cap, ceil((D+3) / read interval) (MA rev 423)
  unsigned park_bank = ccv::prov::kDcuParkBank;   ///< CCV_DCU_PARK_BANK, k; MA rev 413: a bank issues no read while this many of its answers are parked (MA rev 417: 2; 0: no cap)
  /// The response stage's bounds (rsBound() = CCV_DCU_RSP_STAGE_BOUND 31;
  /// rsFillBound() 19 from launch-ready, CCV_DCU_FILL_ANSWER_BOUND 27 from F;
  /// MA rev 421-423, AR 501, TI-718).
  /// Their CHECKs hold only where MIU yields to the level (slot_guar,
  /// TI-721/722; both MIUs, MI-148): rs_check, which the block turns on.
  bool rs_check = false;
  /// DI-158's pricing: a read whose hit way is a fill's reserved victim
  /// never answers from that read, lost or not; it relooks (the RTL's
  /// tag-stale form of MA rev 465 (b)). Off: only a lost answer relooks.
  bool np_stale = false;
  /// CCV_DCU_LOAD_QUEUE_BOUND (MA rev 417), a lookup's or store read's D to
  /// its bank read; 0: derived (lqBound()).
  unsigned lq_bound = 0;
  bool late_credit = false;      ///< MA rev 411 (a): a late answer holds its entry credit until it launches
  /// MA rev 462 (4): a park re-read goes only on a bank dcu_bctl frees for
  /// it three cycles ahead (the free bit at L-6): the bank's access two
  /// cycles before, or a hold of the cycle between when nothing else
  /// queues; never on a booked write nor where a fill may turn held. Off:
  /// the old opportunistic re-read. Off by default until MA rules on its
  /// cost (DI-156: coremark128 past the response stage's bound, retired
  /// -4.3%); CCV_DCU_PARK_FREE=1 on.
  bool park_free = false;
  /// CCV_DCU_PARK_WANT (DI-249 (b), MA rev 576, priced first): the go wins
  /// whatever dcu_bctl schedules. While the bank's park wants a go (a parked
  /// entry, no CE waiting) and no go went last cycle, bctl grants nothing
  /// for L-4 (the hold; a booked write still goes), and dcu_rarb gives the go
  /// for L-3 unless a write is booked at G+1 to G+3 (bkw, from bctl's
  /// booking flops). 1 (the default, with the RTL's go hookup): store reads
  /// held on want; 2 (pricing only): held on an old entry; 0: the old
  /// opportunistic go.
  unsigned park_want = 1;
  /// CCV_DCU_STORE_HOLD (MA rev 575): a store read waits at its grant while
  /// an older lookup of its line is between its read (D0) and its park
  /// decision, so a younger store never writes a line an older load's
  /// parked answer re-reads. dcu-store-nohold, the control, grants it.
  /// 2: the earlier RTL form, address-free: any older late answer of the
  /// bank (a waiter or a re-read) in that window holds it (pricing only).
  /// 3: MA rev 578 (3) (b), the exact early form: the bank's head store
  /// read's set compared a cycle early, from the cycle's end state, against
  /// the older late answers of the bank (a hold flop), and a store that was
  /// not the head then holds a cycle (a head change holds, never a miss).
  /// 3 is the default, with the RTL's hold (dcu_bctl's hz = sh_q || wnd);
  /// 0 is off.
  unsigned store_hold = 3;
  /// CCV_DCU_STORE_GL (MA rev 581 (a)): the pin check's cycle (dcu_bctl's
  /// gl_q, MA rev 578 (4)): a store read is granted no earlier than the
  /// second cycle after it became its bank's head store read, since ga's
  /// spin is the old set's the cycle after ga loads. 0 (pricing only) drops it.
  bool store_gl = true;
  bool park_age = false;         ///< MA rev 416: banks' re-reads in the age order of their oldest parked answers, not bank order (measured)
  unsigned park_w = ccv::prov::kDcuParkW;   ///< CCV_DCU_PARK_W, the slot-guarantee level's wait (MA rev 410: 8, final)
  bool park_resv = false;        ///< the cap counts a bank's reads in flight as well as its parked answers (a park entry reserved at read issue)
  /// h, CCV_DCU_FILL_HOLD (MA on DI-169 (a)): every go is held this many
  /// cycles from a fill's F, while dcu_rarb has no count for it (its F
  /// alone: the lead at F+1 carries the count). 1 until TI's param lands;
  /// 2 has no bound, 0 needs the count a cycle ahead of the payload.
  unsigned fill_hold = ccv::prov::kDcuFillHold;
  // CCV_DCU_FORCE_SLOT_GUAR, as the stub reads it (TI-718): the level also
  // stands sg_force_h cycles of every sg_force_p (0: never), to exercise
  // MIU's hold under the model too (OI-330). It only adds holds.
  unsigned sg_force_p = 0, sg_force_h = 0;
  unsigned park_w_fill = ccv::prov::kDcuParkWFill;   ///< a fill answer's, W_f (CCV_DCU_PARK_W_FILL; MA rev 422, AR 501)
  unsigned lat_guar = ccv::kLatSlotGuar;   ///< CCV_LAT_SLOT_GUAR, lambda: the level's path to MIU (TI-718: 2, no link stage)
  /// max(CCV_MIU_SLOT_HORIZON, CCV_DCU_FILL_SLOT_HORIZON): the slots' horizon
  unsigned slot_horizon = std::max(ccv::prov::kMiuSlotHorizon, ccv::prov::kDcuFillSlotHorizon);
  unsigned merge = ccv::prov::kDcuFillMergeMax;          ///< requests a miss buffer holds (MA-12), so stores a fill merges (MA rev 401: CCV_DCU_FILL_MERGE_MAX)
  unsigned ids = ccv::kDcuMshrPerBank;   ///< miss buffers a bank (MA-34): MLC req_id = {bank, entry}
  unsigned wb = 2;               ///< the writeback buffer's entries
  unsigned fills = ccv::kCreditDepth;          ///< fill buffers: ccv_mlc_dcu_rsp's credits (DCU tab, part 1)
  bool hash = false;             ///< CCV_DCU_BANK_HASH (MA-20), off
  bool no_cycle_conflict = false;///< refuse two lookups due in one bank in one cycle (MIU model: DI-25 (4))
  unsigned ue_every = 0;         ///< CCV_DCU_UE_INJECT: every Nth read hit a UE
  /// CCV_DCU_UE_LINE=<line>[@<cycle>] (hex line address, as a UE message
  /// prints it; MI-149): the first read hit on that line at or after the
  /// cycle is a UE, once, beside or instead of ue_every.
  bool ue_line_set = false;
  uint64_t ue_line = 0, ue_line_at = 0;
  /// CCV_DCU_UE_MERGE_INJECT: every Nth store hit's merge read a UE, core-fatal
  /// (dcu-spec slice 2; WA-24 (23), DI-95)
  unsigned ue_merge_every = 0;
  /// CCV_DCU_UE_EVICT_INJECT: every Nth dirty victim's read a UE, core-fatal:
  /// its writeback and its fill's write are both withheld (DI-185, MA rev 509)
  unsigned ue_evict_every = 0;
  /// CCV_DCU_UE_FATAL_AT: the first read hit at or after this cycle is a
  /// core-fatal UE, withheld (MI-100: a read withheld after a kill began;
  /// DCU sees no kill, so the run picks a cycle past it). 0 is off.
  uint64_t ue_fatal_at = 0;
  /// CCV_DCU_ST_CONFLICT: cycles every store hit waits in its bank queue, as
  /// if it lost the bank (AR 484 (4), the CCV_CRU_DONE_HOLD control). 0 is off.
  unsigned st_conflict = 0;
  unsigned ue_track = ccv::prov::kDcuUeTrack;   ///< CCV_DCU_UE_TRACK
  unsigned ecc_every = 0;        ///< CCV_DCU_ECC_INJECT: a stored bit of every Nth read hit flipped
  /// CCV_DCU_CE_SECOND (MA rev 441 (2)): every CE answer is followed by a
  /// second answer on its req_id, the line re-read through bstm's corrector
  /// (syndrome zero), as a late answer; on since TI-729 (both MIUs take it).
  bool ce_second = true;
  /// CCV_DCU_CE_SECOND_UE (MI-219, the stub's knob): a CE's re-read finds a
  /// double-bit error instead, so its second answer takes MIU's UE path
  /// (ue_on_ce_second). The error is transient, as the stub's: the line
  /// stays, and one more corrected re-read sends the answer MIU waits for
  /// after any UE answer (MA rev 447 (a)). A coverage knob, not a control.
  bool ce_second_ue = false;
  /// CCV_DCU_ORDER_SET (MA rev 446, DI-136): the RTL's same-line order
  /// compares a lead's set, not its line; on, the model blocks as the RTL
  /// would (a same-set lead of another line waits too), to price it.
  /// MA's prefetcher (PF-62, MA-70; sim/dcu/dcu_pf.h): off, the core holds
  /// none and calls none (DI-191: bit-exact).
  PfConfig pf;
  /// CCV_DCU_PF_TRAIN_RATE / _FIFO (DI, the RTL's form to price): 0 trains
  /// at once, as MA's model does; N trains at most N a cycle, each from a
  /// flopped copy pf_train_lat cycles late (MA-70 (5): 1), through a FIFO
  /// of pf_train_fifo events whose newest is dropped when full; FIFO 0 is
  /// the RTL's intake, pf_train_slots slots per bank (MA rev 539: price
  /// 2), drained round robin, a bank's oldest first.
  unsigned pf_train_rate = 0;
  unsigned pf_train_lat = 1;
  unsigned pf_train_fifo = 8;
  unsigned pf_train_slots = 1;
  /// CCV_DCU_PF_OFFER_GAP (MA rev 543 on DI-211 (2c)): a bank checks a
  /// prefetch candidate at most once in this many cycles (dcu_pf_bq's head
  /// hidden while its pop is applied: 3); 1 is every idle cycle.
  unsigned pf_offer_gap = 1;
  bool order_set = false;
  /// CCV_DCU_PF_CLR_DROP (DI-232 (3), MA rev 559): dcu_btag's prefetch-bit
  /// clear, as the RTL makes it. One clear pends a bank; while it waits on
  /// a fill's write to another set (kb) a demand hit's clear is lost and
  /// the line keeps its bit (bin dcu_pf_clr_lost). Off: every clear lands,
  /// the never-drop comparison.
  bool pf_clr_drop = true;
  /// CCV_DCU_ORDER_STALE (MA, DI-186, rev 510): dcu_bord gives dcu_bctl's pick
  /// a same-line order mask from flops, a cycle old. It only over-blocks: an
  /// entry that left last cycle still blocks, an entry queued last cycle is
  /// blocked by default, and a new lookup compares with last cycle's queue
  /// and what entered it since. On, the model blocks so, to price it.
  bool order_stale = false;
  bool order_late = false;   ///< DI-190 option A: a lead the order compare holds takes its D0 cycle anyway (cancelled at D1 from a flop)
  bool order_fifo = false;   ///< the RTL hit FIFO's form: only the oldest lookup or store read may go (pricing)
  unsigned st_ready = 0;     ///< a store hit's read is ready this many cycles after landing (DI-189 (5): the RTL's 2)
  bool ack_resv = false;     ///< a store lookup's slot is held from late and fill answers at its launch, hit or not (dcu_rarb's kres, DI-201)
  std::string brk = "none";      ///< the run's negative control (--break)
};

/// What the block knows of its senders as the cycle starts.
struct Ports {
  std::array<bool, kSlots> rsp_can{};       ///< ccv_dcu_miu_rsp may launch on a slot
  std::array<unsigned, kSlots> rsp_credits{};///< its credits held, per slot
  std::array<bool, kSlots> ntc_can{};       ///< ccv_dcu_miu_fill_ntc may launch
  bool mlc_can = false;                     ///< ccv_dcu_mlc_req may launch
  bool prb_can = true;                      ///< ccv_dcu_mlc_probe_ack may launch
  uint32_t mon_clr = 0;                     ///< rau_dcu_clr as it reads now: dcu_mon's entries to clear (PF-64)
};

/// A probe landed from ccv_mlc_dcu_probe (slice 2, part 4).
struct Probe {
  unsigned id = 0;     ///< req_id: its probe buffer (4)
  uint64_t pa = 0;     ///< the line
  bool inval = true;   ///< invalidate (else downgrade)
};

/// An ack launched on ccv_dcu_mlc_probe_ack: ack = 1 iff dirty_data carries
/// the line (DCU's reading of the field until MLC's session states it).
struct ProbeAck {
  unsigned id = 0;
  bool data = false;
  Line line{};
};

struct Out {
  std::vector<Rsp> rsps;
  struct Notice { unsigned slot, req_id; uint64_t tid; };
  std::vector<Notice> notices;   ///< ccv_dcu_miu_fill_ntc launches
  std::optional<MlcReq> mlc;
  bool ue_raise = false;           ///< ccv_dcu_cru_err's sticky ue, launched now
  uint8_t ent_ret = 0, std_ret = 0;///< MA-25's credit-return vectors, a bit a bank
  /// Fill buffers freed now (slice 2, part 1): each returns its
  /// ccv_mlc_dcu_rsp credit (written and every answer gone; an
  /// acknowledgement's at once).
  unsigned fill_release = 0;
  std::optional<ProbeAck> prb_ack;   ///< its payload launch returns the probe's credit
  /// The slot-guarantee level (MA-66, MA rev 406): a late answer has waited
  /// park_w cycles; MIU leaves a slot free while it is high.
  bool slot_guarantee = false;
  /// dcu_mwake (PF-64, TI-808): the warp context woken now, or -1.
  int mwake = -1;
};

struct Hooks {
  virtual ~Hooks() = default;
  virtual void fail(const std::string &msg) = 0;
  virtual void hit(const char *bin, uint64_t n = 1) { (void)bin; (void)n; }
  virtual void peak(const char *bin, uint64_t v) { (void)bin; (void)v; }
  /// The harness's view of memory above the testbench: a dirty line's
  /// value, and a line memory holds again (its writeback sent).
  virtual void dirty(uint64_t line, const Line &l) { (void)line; (void)l; }
  virtual void clean(uint64_t line) { (void)line; }
  virtual void fatal() {}   ///< a core-fatal machine error (AR 370)
  /// A read DCU withholds because a core-fatal UE hit it (AR 389, TI-487 (3)).
  virtual void withheld(unsigned req_id) { (void)req_id; }
  /// Control ue-answer-merge only: is this trace identity a predicate
  /// store's merge read? The harness answers from its records, as the stub
  /// does; nothing but that control asks.
  virtual bool mergeRead(uint64_t tid) { (void)tid; return false; }
};

class Core {
public:
  Core(const Config &c, Hooks &h);
  unsigned rsBound() const;       ///< a parked or bank answer's response-stage bound (Config::rs_check)
  unsigned srBound() const;       ///< CCV_DCU_STORE_READ_BOUND: a store's read, the old-park hold included (MA rev 468 (b))
  unsigned rsFillBound() const;   ///< a fill answer's, from launch-ready
  unsigned lqBound() const;   ///< CCV_DCU_LOAD_QUEUE_BOUND
  const Config &config() const { return c_; }

  /// May the block take new requests this cycle? False while a missing
  /// request waits for a miss buffer, or for room in its line's merge list:
  /// the hold TI-22 and MA-12 allow, and the only one.
  /// DCU never refuses the channel (MA-12): a miss with no entry waits in
  /// its bank's queue on its entry credit (slice 2, part 1).
  bool accepting() const { return true; }
  /// One cycle: `in` the requests whose payload lands now, in slot order;
  /// `fill` MLC's response landing now.
  Out cycle(uint64_t t, const std::vector<Req> &in, const std::optional<Fill> &fill,
            const Ports &p, const std::optional<Probe> &prb = std::nullopt);
  bool busy() const;
  /// The SV-hosted lockstep's tp-idle check (MA 637): a bit per test-port
  /// class (TpClass) whose queues hold work now. The L1-hit path holds none.
  unsigned tpQueues() const;
  /// This cycle's test-port classes (MA 637, MA 638): tpQueues() and the
  /// events cycle() saw (a request other than a read, a miss, a fill, a
  /// notice, an eviction, a probe, a monitor arm, write or wake, a prefetch
  /// counter's change, a CE or a UE). The block ORs in a UE it still owes.
  unsigned tpMask() const { return tp_mask_; }
  /// For the unit tests (MA 638): the classes cleared from tpMask(), each
  /// class's control that a dead class is caught.
  void testTpKill(unsigned m) { tp_kill_ = m; }
  /// CRU's config access (ccv_cru_dcu_cfg; MA-72, PF-62's register map in
  /// MA's tab, AR 510): returns cfg_rdata (0 for a write). 0x00-0x03 are the
  /// prefetcher's PF_CTRL, PF_SHAPE, PF_LIMITS and PF_THROTTLE, read back as
  /// held; a write to them also clears the table and its queues (prefetches
  /// already given a miss buffer stay in flight); 0x10-0x15 the counters
  /// ISSUED, USEFUL, LATE, DROPPED, EVICTED_UNUSED, REPLACED, saturating at 32
  /// bits; any other address reads 0 and ignores writes. A field written out
  /// of its range is clamped into it. The registers' reset values are this
  /// model's configuration (Config::pf, from CCV_DCU_PF*), so with no access
  /// the model runs as before.
  uint32_t cfgAccess(bool write, unsigned addr, uint32_t wdata);

  enum class Pipe { A, B, C };
  Pipe pipe() const { return pipe_; }
  unsigned dOff() const { return pipe_ == Pipe::B ? 1 : 0; }    ///< D - P
  unsigned launchOff() const { return pipe_ == Pipe::A ? 2 : 3; }///< launch - D
  unsigned bankOf(uint64_t pa) const;
  /// The line's way, or -1 (tests).
  int wayOf(uint64_t pa) const;
  /// pa's set's PLRU victim way (tests).
  unsigned victimWay(uint64_t pa) const { return plruVictim(size_t((pa / kLineBytes) % c_.sets)); }
  bool dirtyLine(uint64_t pa) const;
  /// For the unit tests: the line is pinned (pinned()), and the CE re-reads
  /// still open (ce_open_), MI-185 (5).
  bool linePinned(uint64_t pa) const { return pinned(pa); }
  size_t ceOpenCount() const { return ce_open_.size(); }
  size_t ceOpenOf(uint64_t pa) const { return ce_open_.count(pa); }
  /// The line of the last dcu_park_ce_unmerged_drop (MA on DI-182).
  uint64_t lastCeDropLine() const { return ce_drop_pa_; }
  /// For the unit tests (DI-232 (3)): dcu_btag's write port writing every
  /// cycle (twe; no writer in the model or dcu_bctl yet), so a pending
  /// prefetch-bit clear never writes and holds its bank (kb).
  void testPfWritePort(bool on) { pf_twe_ = on; }
  bool pf_twe_ = false;
  /// dcu_mon's last write compare and last arm lookup, cycles (tests).
  uint64_t lastMonTouch() const { return mon_t_touch_; }
  uint64_t lastMonArm() const { return mon_t_arm_; }
  uint64_t ce_drop_pa_ = 0;
  bool ownedLine(uint64_t pa) const;

  struct Stats {
    uint64_t lookups = 0, hits = 0, misses = 0, merged = 0, losers = 0, waited = 0,
             age_blocks = 0, wp_wrong = 0, wp_right = 0, store_def = 0, store_lead_access = 0, rd_wr_cycles = 0, store_rd_wait_max = 0,
             fill_wait = 0, fills = 0, evicts = 0, notices = 0, held_cycles = 0,
             rsp_credit_wait = 0, at_qdepth = 0, at_stdata = 0, idle = 0, ce = 0, ce_full = 0;
  };
  const Stats &stats() const { return st_; }
  /// CCV_DCU_WARM (MA 635), a bench knob: line pa starts resident, clean and
  /// shared, in its set's first free way, with its fold valid. Only the tag
  /// and the data are written: PLRU, park, mon and pf stay at reset. Called
  /// before the first cycle; the RTL bench preloads the same lines.
  void preload(uint64_t pa, const Line &l);

private:
  Config c_;
  Hooks &h_;
  Pipe pipe_ = Pipe::A;
  uint64_t now_ = 0;
  uint64_t fill_at_ = ~0ull;
  unsigned sg_force_n_ = 0;   ///< the last fill's F (fill_hold)
  Stats st_;
  // The tp-idle classes (MA 637, MA 638): Core::tpEvents.
  unsigned tp_mask_ = 0, tp_kill_ = 0;
  Stats tp_s_{};
  Pf::Counters tp_pf_{};
  uint64_t tp_marm_ = 0, tp_mtouch_ = 0;
  unsigned tpEvents(const std::vector<Req> &in, const std::optional<Fill> &fill,
                    const std::optional<Probe> &prb, const Out &o);

  // ---- the arrays: tags, state, LRU, data -----------------------------------
  struct Way {
    bool valid = false, owned = false, dirty = false;
    int flip = -1;     ///< a stored data bit in error (CCV_DCU_ECC_INJECT), or -1
    bool ecc_wr = false;   ///< its corrected line's rewrite is queued
    uint64_t line = 0, used = 0;
    Line data{};
    int rsv = -1;   ///< the fill entry that chose it as victim, until its write (W)
    bool fvalid = false;   ///< dcu_bctl's fold valid bit (tracks valid; part 4's CHECK)
    uint64_t fill_t = 0;   ///< the cycle a fill (or an install) last wrote it (MA rev 447)
    bool pf = false;       ///< a prefetch filled it, no demand used it yet (MA-70)
  };
  std::vector<Way> l1_;
  uint64_t tick_ = 0;

  // ---- dcu_mon: the monitor (PF-64, TI-808; MA rev 555) ----------------------
  /// One entry per warp context: armed at a read's hit with its set and way
  /// (loc, an index into l1_), or with no way (loc -1) when the arm missed.
  /// trig is set the cycle after any write of the way's line (data, a fill or
  /// install over it, an invalidate) and by a missing arm at once; a
  /// find-first over the trig bits wakes one context a cycle.
  static constexpr unsigned kMon = 32;
  struct Mon {
    bool valid = false, trig = false;
    int64_t loc = -1;
    /// The model's own CHECK: the way's contents at the arm or its last wake.
    bool sv = false;
    uint64_t sline = 0;
    Line sdata{};
  };
  std::array<Mon, kMon> mon_{};
  uint32_t mon_pend_ = 0;   ///< trig bits set by this cycle's writes, landing next cycle
  /// rau_dcu_clr's entry flop, dcu_mon.sv's cq: the port's mask a cycle late,
  /// written under any-armed, an arm at A or A+1, or itself (else it holds 0).
  uint32_t mon_clr_q_ = 0;
  /// An arm in flight, as dcu_mon.sv's flops carry it (MA rev 560: the
  /// model wakes in the RTL's cycle): looked up at A, held through A+1 (the
  /// writes at A and A+1 raced against its way, r0 and r1) and written to
  /// its entry at A+1's end; a clear at A drops it (ak).
  struct MonArm {
    unsigned warp = 0;
    bool r0 = false, ak = false;
    Mon m;
  };
  std::vector<MonArm> marm_now_, marm_q_;   ///< arms looked up now (A); arms at A+1
  std::vector<int64_t> mon_wl_;              ///< the ways written this cycle
  int mwake_q_ = -1;                         ///< the wake's flop: picked last cycle, sent now
  uint64_t mon_t_touch_ = 0, mon_t_arm_ = 0;
  void monTouch(const Way &w, bool store = false);
  void monArm(const Req &r, const Way *hit);
  void monSnap(Mon &m);
  int monCycle();
  Way *find(uint64_t pa);
  const Way *find(uint64_t pa) const;
  Way *setOf(uint64_t pa) { return &l1_[size_t((pa / kLineBytes) % c_.sets) * c_.ways]; }
  /// Each set's tree-PLRU bits (MA-30: ways - 1 of them, 7 at 8 ways, in
  /// dcu_bctl's flops). Node n's children are 2n+1 and 2n+2; a bit points at
  /// the half the next victim comes from, and a touch points it away.
  std::vector<uint8_t> plru_;
  void touch(Way &w) {
    w.used = ++tick_;
    const size_t i = size_t(&w - l1_.data());
    plruTouch(i / c_.ways, unsigned(i % c_.ways));
  }
  void plruTouch(size_t set, unsigned way);
  /// A lookup's hit touches its way a cycle after its D2 (D + 3), winner or
  /// bank-conflict loser alike, and only then (dcu_bctl: pu_q, MA's DI-26
  /// answer): a queued serve and a mispredict's re-read touch nothing more.
  /// Kept by way, as the RTL's update is: (cycle, way index). Only the PLRU
  /// bits wait: a way's recency (`used`, the wp-mru predictor's) moves at
  /// serve, as before.
  std::multimap<uint64_t, size_t> touch_at_;
  void touchLater(const Way &w) { touch_at_.emplace(now_ + 3, size_t(&w - l1_.data())); }
  void plruTouchWay(size_t i) { plruTouch(i / c_.ways, unsigned(i % c_.ways)); }
  unsigned plruVictim(size_t set) const;
  unsigned fold(uint64_t pa) const;
  /// The way the predictor names for pa (nullptr with no fold match);
  /// read before the hit touches LRU.
  const Way *predictedWay(uint64_t pa);
  /// The control that completes a mispredict at due with the predicted way's
  /// line: wp-late-at-due, or dcu-wp-nocompare (AR 405, TI-518).
  bool noCompare() const { return c_.brk == "wp-late-at-due" || c_.brk == "dcu-wp-nocompare"; }
  /// Pipe C: the predicted way of pa's set is its own (true) or another.
  bool predicted(uint64_t pa);
  /// A core-fatal UE's read answered anyway: controls ue-answer and ue-answer-merge.
  bool answerUe(const Req &r) { return c_.brk == "ue-answer" || (c_.brk == "ue-answer-merge" && h_.mergeRead(r.tid)); }
  /// Whether any valid way of pa's set has pa's fold (slice 1: no match is
  /// a miss with no data read).
  bool foldMatch(uint64_t pa);

  // ---- the banks and their queues (MA-7, MA-24, MA-25, AR 364) -------------
  struct Acc {
    enum K { Look, StoreR, StoreW, FillW, EvictR, EccR, EccW, MissW, Prb } k;
    uint64_t born, ready, line;
    Req req;           ///< Look, StoreR
    unsigned fb = 0;   ///< FillW: its fill buffer
    bool vval = false; ///< FillW/EvictR: its victim was a valid line (vdirty_lag)
    Line data{};       ///< EvictR: the victim
    int tway = -1;     ///< Look: the way its tag result named, a hit (tag-stale marking)
    bool stale = false;   ///< Look: a fill wrote that way since: it reads its tags again
    uint64_t stamp = 0;   ///< MissW: when it became its bank's head, or last waited again (the retry pick's age; DI-35)
    bool headed = false;  ///< MissW: it has been its bank's head (stamped then)
    bool vheld = false;   ///< FillW: its victim's read went held (DI-106): held from its new ready, no second K
    uint64_t r0 = 0;      ///< FillW with a dirty victim: its first ready, the DI-106 bound's start
    bool unb = false;     ///< FillW: held, it waited on a term DI-37 leaves to the channel (a writeback buffer, an older store)
    bool late = false;    ///< FillW: a late answer held its bank while it waited (no DCU-local bound; MA rev 403)
    unsigned ylds = 0;    ///< FillW/EvictR, held: cycles it yielded to the park's hold or go (MA rev 577: one hold and its go)
  unsigned fhqs = 0;    ///< FillW, aged: cycles it dropped the park's want (MA rev 577: the parked re-read yields once per aged fill)
  };
  std::vector<uint64_t> bfree_;            ///< the first cycle each bank is free
  std::vector<uint64_t> shh_seq_;          ///< store_hold 3: each bank's head store read's seq at the last cycle's end (0: none)
  std::vector<uint64_t> gl_seq_;           ///< store_gl: each bank's head store read's seq a cycle before shh_seq_'s (0: none)
  std::vector<bool> shh_q_;                ///< store_hold 3: the hold flop, its set's compare then
  /// MA rev 462-463: the cycles a bank's park re-read may go (its free bit
  /// was set two cycles before), and the cycles its arbitration is held idle
  /// for one. A free bit is decided every cycle, pending gos or not, as
  /// dcu_rarb takes it every cycle; the go a bank was given last (gave_)
  /// bars one the next cycle (DI-146).
  std::vector<std::set<uint64_t>> go_, hold_;
  std::vector<uint64_t> gave_;
  void parkFree(unsigned b, bool claimed);
  bool capRead(const Acc &a) const;
  bool parkOld(unsigned b) const;
  bool parkWant(unsigned b) const;   ///< the bank's park wants a go (DI-249 (b))
  bool storeHold(unsigned b, uint64_t line, uint64_t seq) const;   ///< MA rev 575   ///< the bank's park holds an old entry (MA rev 467 (3))
  void shhRecord(unsigned b);                                        ///< MA rev 578 (3) (b): store_hold 3's hold flop
  bool ceWaits(const Rsp &x) const;   ///< a CE entry behind its load's first answer   ///< MA rev 461 (2): a waiter the park cap stops   ///< the free bit, decided after the bank's arbitration
  std::vector<std::deque<Acc>> bq_;        ///< deferred work, oldest first
  std::map<uint64_t, std::vector<Req>> ontime_;   ///< D -> lookups due then
  std::map<uint64_t, unsigned> held_;      ///< line -> its writes not yet done
  std::vector<unsigned> ent_owed_, std_owed_, ent_used_, std_used_;
  std::vector<unsigned> seen_ent_, seen_std_;  ///< last cycle's counts, so an overflow is refused once
  void arrive(const Req &r, uint64_t t);
  void schedule();
  void claim(unsigned b);
  bool eligible(unsigned b, size_t i) const;
  /// An older lookup of `line` ahead of position `upto` that this one may
  /// not pass (slice 2, part 3): a store ahead of anything, or anything
  /// ahead of a store (`store`); loads pass loads.
  /// An older same-line access holds this one back. With `seq` (the
  /// requester's landing order, MA rev 444) every entry of the bank older
  /// by landing counts, wherever it sits, and none younger; without, the
  /// entries ahead of `upto` (a probe's positional order).
  /// The bank queue as the previous cycle began (dcu_bord's flops a cycle
  /// later: CCV_DCU_ORDER_STALE), and as this one began.
  std::vector<std::deque<Acc>> oprev_, osnap_;
  mutable bool stale_hit_ = false;   ///< the last olderLook() blocked by the stale mask alone
  bool inPrev(unsigned b, const Acc &a) const;
  bool staleLook(unsigned b, uint64_t line, bool store, uint64_t seq) const;
  bool olderLook(unsigned b, size_t upto, uint64_t line, bool store = true, uint64_t seq = ~0ull) const;
  /// held(), less the holds of younger store reads still queued: an older
  /// lookup does not wait for a younger store (MA rev 444).
  bool heldFor(unsigned b, uint64_t line, uint64_t seq, bool self = false) const;
  /// An older lookup of the line that has landed and not reached its D (or
  /// is due now): a store read waits for it (MA rev 444).
  bool olderPending(uint64_t line, uint64_t seq) const;
  /// MA rev 446 (2): an older lookup by landing, queued or pending, of the
  /// lead's set but another line, store-involved: a block the RTL's set
  /// compare makes and a full-line compare would not.
  bool setFalse(unsigned b, uint64_t line, bool store, uint64_t seq) const;
  uint64_t setIdx(uint64_t pa) const { return (pa / kLineBytes) % c_.sets; }
  uint64_t seq_ = 0;
  static bool storeLike(const Acc &x) { return x.k == Acc::StoreR || (x.k == Acc::Look && x.req.op == Op::Store); }
  /// Store hits' writes, booked at their read (part 3): cycle -> the write.
  std::vector<std::multimap<uint64_t, Acc>> book_;
  bool bookable(unsigned b) const;
  /// Stores between arrival and write, by line: their P (part 3's CHECK).
  std::multimap<uint64_t, uint64_t> stp_;
  /// Merged stores' store-data credits, due back at their merge (part 3).
  std::multimap<uint64_t, unsigned> std_at_;
  void serve(const Acc &a, uint64_t born);
  void serveLook(const Req &r, uint64_t born);
  void entLeave(unsigned b) { ++ent_owed_[b]; --ent_used_[b]; }
  std::multimap<uint64_t, unsigned> wb_ack_due_;   ///< wb_ack_delay: cycle -> the acked id
  void wbAcked(unsigned id);
  /// The RTL's credit timing (DI-36): an entry leaves at its D2 hit or its
  /// placement (D3), not its access; the return goes out from cycle t.
  void entLeaveAt(unsigned b, uint64_t t) { ent_due_.emplace(t, b); }
  void entLeave(unsigned b, const Req &r, uint64_t t) { if (!r.ent_gone) entLeaveAt(b, t); }
  std::multimap<uint64_t, unsigned> ent_due_;
  void stdLeave(unsigned b);
  /// A parked answer's line (MA rev 408, pin by check): a store, a probe
  /// and a fill's write of it wait for its re-read; a victim pick skips it.
  /// dcu-no-pin, the control, pins nothing.
  bool pinned(uint64_t line) const;
  bool parkPinned(uint64_t line) const;   ///< pinned() by a parked answer alone
  /// Lines with a CE's re-read pending (MA rev 443 (3)): a store waits for
  /// it (same-line order) and the line stays put (pinned()).
  std::multiset<uint64_t> ce_open_;
  bool ceOpen(uint64_t line) const { return ce_open_.count(line) != 0; }
  /// MA rev 447 (DI-139): a recovered UE's load counts as unread in its
  /// line's order from its landing until its second answer: line -> the
  /// load's landing seq, per open UE.
  std::multimap<uint64_t, uint64_t> ue_lopen_;
  /// An open UE'd load of `line` landed before `seq` (a younger store waits).
  bool ueOlder(uint64_t line, uint64_t seq) const {
    auto r = ue_lopen_.equal_range(line);
    for (auto it = r.first; it != r.second; ++it)
      if (it->second < seq) return true;
    return false;
  }
  bool parkReread(unsigned b);
  void parkTick();
  /// DI-158, MA rev 465 (b): an answer whose way a fill holds (reserved
  /// from its victim pick to its write, or written since) never parks.
  bool victimHit(const Rsp &x) const;
  void npRelook(const Rsp &x, bool holds);
  /// A CE's entry, written at the read's D7 (seen from D8): merged into the
  /// read's own lost entry if it parked, else a new entry (DI-153).
  struct CePend {
    uint64_t due;
    Rsp e;
  };
  std::vector<CePend> ce_pend_;
  bool parkCapped(unsigned b) const;
  /// A late answer's response stage so far, read to now (MA rev 417).
  void rsCheck(uint64_t age, bool fill);
  std::vector<Req> due_now_;   ///< schedule()'s lookups due now (parkReread's slot check)
  bool held(uint64_t line) const { auto it = held_.find(line); return it != held_.end() && it->second; }
  void hold(uint64_t line) { ++held_[line]; }
  void unhold(uint64_t line);

  // ---- the miss path (MA-12): buffers by MLC req_id, merged requests -------
  enum class MK { Fill, AcqData, AcqPerm, Evict, RmwRead, WriteAck };
  struct Miss {
    MK k;
    uint64_t line;
    std::vector<Req> reqs;   ///< the primary first, then merged, in order
    Line wb{};               ///< Evict, RmwRead's write: the line out
    // Slice 2, parts 1-2: a fill held in its fill buffer from F until its
    // write (W) and its last answer; then, for a dirty victim, the entry
    // turns into the victim's writeback until MLC acknowledges it.
    bool filled = false, written = false, fb = false;
    uint64_t f_at = 0;       ///< F: the fill's payload landed
    unsigned owed = 0;       ///< answers not yet launched
    int way = -1;            ///< the way chosen at F+1 (index into l1_)
    Line fl{};               ///< the fill buffer's line
    bool fown = false, fdirty = false;
    uint64_t vline = 0;      ///< the dirty victim's line, written back at W
    bool vdirty = false, vread = false, acked = false;
    bool vue = false;   ///< its dirty victim's read was a UE (DI-185): nothing written, nothing sent
    std::vector<Req> relook; ///< merged requests that look up again after W
    unsigned kst = 0;        ///< stores merged into the fill buffer (part 3)
    bool pcancel = false;    ///< a probe took its unlaunched writeback (part 4, AR-409)
    bool vnofree = false;    ///< its pick found no free way once (DI-43's bound then is not its)
    uint64_t vno_at = 0;     ///< the cycle its pick first found no free way (DI-158: the pin-out wait)
    bool pf = false;         ///< a prefetch's, no demand merged yet (MA-70)
  };
  static Miss newMiss(MK k, uint64_t line, std::vector<Req> reqs, const Line &wb) {
    Miss m;
    m.k = k;
    m.line = line;
    m.reqs = std::move(reqs);
    m.wb = wb;
    return m;
  }
  std::map<unsigned, Miss> miss_;
  // ---- MA's prefetcher (MA-70): held only when Config::pf.en ------------
  std::unique_ptr<Pf> pf_;
  std::deque<std::pair<uint64_t, MlcReq>> pf_mlc_;   ///< prefetches' requests, last in the pick
  /// dcu_btag's pending prefetch-bit clear (DI-232 (3)): a bank's one
  /// pending clear (pcv, pcs) and its hold (kb_q), and the demand hits'
  /// clears on their way to D2 (the hit way, its line, the D2 cycle).
  struct PfClr { bool v = false, kb = false; size_t set = 0; };
  struct PfCap { size_t way; uint64_t line, d2; };
  std::vector<PfClr> pfc_;
  std::vector<PfCap> pfcap_;
  void pfClrEdge();                                  ///< the cycle's end: hold, drop, pend
  std::vector<unsigned> pf_out_;                     ///< a bank's prefetches in flight
  std::vector<uint64_t> pf_chk_;                     ///< pf_offer_gap: a bank's last candidate check, plus 1
  void pfTick();   ///< idle bank cycles: tag checks and miss buffers
  template <class F> void pfCall(F f) { if (pf_) f(*pf_); }
  Pf::Counters pf_base_{};   ///< counts of the prefetchers a config write replaced
  Pf::Counters pf_frz_{};    ///< the counts FREEZE holds
  bool pf_freeze_ = false;   ///< PF_CTRL[9]
  Pf::Counters pfCounts() const;
  void pfRestart();          ///< a config write: a new table and queues, counts kept
  struct PfTrain { uint64_t t, pa; bool use, late; };
  std::deque<PfTrain> pf_tq_;   ///< trains waiting (pf_train_rate)
  unsigned pf_trr_ = 0;         ///< FIFO 0: the bank last trained (round robin)
  void pfTrain(uint64_t pa, bool use, bool late);
  void pfTrainDrain();
  std::set<unsigned> free_ids_;
  /// Miss buffer ids are offered a cycle ahead (spec DCU tab rev 110; MA-34,
  /// DCU tab rev 147: one dcu_mshr a bank, 16 entries, req_id {bank, entry}).
  /// Each bank holds one offer, the id its next miss allocates (a retry or a
  /// slot's: a bank takes at most one new miss a cycle). A requesting bank's
  /// offer is taken whatever it did; it, and a bank with none, takes last
  /// cycle's pick for it, the lowest of its bank's free ids, one freed now
  /// too, less its offer, its pick and the offer taken last cycle; so an id
  /// freed or left unused is offered two cycles on.
  std::vector<std::optional<unsigned>> nf_;   ///< a bank's offer
  std::vector<std::optional<unsigned>> pk_;   ///< a bank's next pick
  std::set<unsigned> ua_;      ///< offers taken last cycle
  std::set<unsigned> freed_;   ///< ids freed this cycle
  unsigned nf_pq_ = 0;         ///< this cycle's requesting banks (a mask)
  std::set<std::pair<unsigned, uint64_t>> nm_;   ///< (bank, D2) of misses started (CHECK: one a bank a cycle)
  unsigned idBank(unsigned id) const { return id / c_.ids; }
  std::optional<unsigned> pickFree(unsigned b, const std::set<unsigned> &out) const;
  void nfNext();
  void freeId(unsigned id);
  std::deque<std::pair<uint64_t, MlcReq>> to_mlc_;   ///< (its D2, the request), oldest first
  uint64_t mlc_last_t_ = ~uint64_t(0) - 1;   ///< the last miss request's launch
  unsigned mlc_last_bank_ = 0;               ///< and its bank (DI-65)
  std::set<uint64_t> wb_lines_;        ///< lines written back, not yet acked
  unsigned wb_used_ = 0;               ///< writeback buffers: victim read, request not yet launched
  std::deque<unsigned> wbsend_;        ///< writeback entries unsent, oldest first
  std::deque<unsigned> vpend_;         ///< fills whose victim is not chosen yet
  std::vector<size_t> wnow_;           ///< ways a fill writes this cycle (W; DI-43's reservation)
  void pickVictims();                  ///< the RTL's form: one snapshot a bank a cycle (DI-43)
  unsigned fill_release_ = 0;          ///< this cycle's freed fill buffers
  bool pickVictim(unsigned id);        ///< F+1: choose, reserve and touch; false if none
  void fillWrite(unsigned id);         ///< W
  void answered(unsigned id);          ///< one of its answers launched
  void maybeFree(unsigned id);
  /// Merge or allocate; false (and why) if the miss must wait.
  bool startMiss(const Req &r, uint64_t d2, unsigned port, const char **why = nullptr);
  /// A miss whose entry credit has gone home: merge or allocate now, or wait
  /// in its bank's queue (MissW), taking the credit back until it leaves.
  void missOrWait(const Req &r, uint64_t d2, bool late = false);
  void retryWaits();                   ///< each bank's oldest waiting miss, one a cycle
  bool needsMlc(const Req &r) const;
  /// A dirty victim a fill has reserved (slice 2, part 2): its stores wait.
  bool rsvDirty(const Way *w) const;
  /// A line whose writeback awaits MLC's ack: its lookups wait (part 2);
  /// dcu-wb-refetch, the control, lets them miss and fetch it again.
  bool inWb(uint64_t line) const { return wb_lines_.count(line) && c_.brk != "dcu-wb-refetch"; }
  Way *stale_way_ = nullptr;   ///< dcu-fill-nostale: the way a stale lookup reads
  /// DI-42: each set's last two cycles a fill's write changed its fold-table
  /// entry (dcu_bctl's second writer); a lookup whose D0 read the row in one
  /// of them, or a cycle after, takes the mispredict's re-read.
  std::map<size_t, std::pair<uint64_t, uint64_t>> ftw_;
  bool inMargin(uint64_t pa, uint64_t d0) const {
    const auto it = ftw_.find(size_t((pa / kLineBytes) % c_.sets));
    if (it == ftw_.end()) return false;
    for (uint64_t e : {it->second.first, it->second.second})
      if (e != ~0ull && (e == d0 || e + 1 == d0)) return true;
    return false;
  }
  void mlcReq(MlcOp op, uint64_t pa, const Line *d, unsigned id, uint64_t tid, uint64_t d2);
  void onFill(const Fill &f);
  void exclAnswer(const Req &r, const Way &w, Rsp &s);
  Way *install(uint64_t pa, const Line &l, bool owned, bool dirty);
  static bool fullLine(const Req &r, const std::string &brk);
  void merge(Line &l, const Req &r) const;

  // ---- responses: on time, promised (OA-23), and waiting for a credit ------
  struct Timed { uint64_t at; Rsp r; };
  std::multimap<uint64_t, Rsp> timed_;     ///< launch cycle -> response
  std::deque<Rsp> late_;                   ///< owed, waiting for a slot's credit
  std::multimap<uint64_t, Rsp> promised_;  ///< noticed refills, at their cycle
  std::map<uint64_t, std::array<bool, kSlots>> kres_;  ///< store lookups' slots held at their launch (ack_resv)
  std::array<unsigned, kSlots> resv_{};    ///< promises not yet sent, per slot
  std::set<std::pair<uint64_t, unsigned>> promise_at_;   ///< (cycle, slot) taken
  std::vector<Out::Notice> notices_;   ///< this cycle's
  void respond(uint64_t at, const Rsp &r) { timed_.emplace(at, r); }
  Rsp rspFor(const Req &r) const;
  /// A refill's answer: noticed if its slot can take a notice and a credit
  /// beyond its promises, at a cycle not already promised; else sent as it can.
  void refill(const Rsp &r, const Ports &p);
  /// An un-noticed answer to a fill whose payload landed now: its valid at
  /// F + CCV_LAT_FILL_NOTICE (DI-4), so it launches a cycle earlier.
  uint64_t floorAt() const { return now_ + c_.lat_notice - 1; }
  const Ports *ports_ = nullptr;

  // ---- machine errors (AR 370, MA-19) -------------------------------------
  unsigned ue_hits_ = 0;
  bool ue_line_done_ = false;
  std::vector<uint64_t> ue_loc_;
  /// Recovered UEs' req_ids awaiting their second answer, from a fill
  /// (part 4): (slot, req_id) -> the cycle of the first.
  std::map<std::pair<unsigned, unsigned>, uint64_t> ue_open_;
  std::map<std::pair<unsigned, unsigned>, std::pair<uint64_t, uint64_t>> ue_lkey_;   ///< its line and seq (ue_lopen_)
  static constexpr uint64_t kUeAnswerBound = 2000;
  // ---- probes (slice 2, part 4) ----
  static constexpr unsigned kPrbBufs = 4;   ///< ccv_mlc_dcu_probe's credits
  struct PrbBuf {
    Probe p;
    enum S { Start, WaitW, Queued, Done } s = Start;
    int wfid = -1;          ///< WaitW: the entry whose fill write it waits for
    bool dirty = false;     ///< the line was dirty: the ack must carry it
    bool wb = false;        ///< its data holds a writeback buffer until the ack
    int wbid = -1;          ///< the writeback it cancelled, freed with the ack
    ProbeAck ack;
  };
  std::map<unsigned, PrbBuf> prb_;
  std::deque<unsigned> prb_done_;   ///< acks, in the order their probes finished
  void probeStart(unsigned id);
  void probeServe(unsigned id);
  void probeDone(unsigned id, const char *bin);
  bool ue_raised_ = false, ue_sent_ = false;
  bool ue_at_fired_ = false;   ///< CCV_DCU_UE_FATAL_AT has fired
  uint64_t ue_merge_n_ = 0;   ///< store merge reads counted for ue_merge_every
  uint64_t ue_evict_n_ = 0;   ///< victim reads counted for ue_evict_every
  int64_t ue_merge_ack_ = -1; ///< the fatal merge read's store ack launch, or -1
  unsigned ecc_hits_ = 0;
  /// dcu_fix (slice 1, DI-18): one rewrite in flight (its read, then its
  /// write 5 cycles on) and one pending, block-wide; the front is in flight.
  std::deque<uint64_t> fix_;
  uint64_t fix_leave_ = 0;   ///< the front rewrite leaves this cycle: a cycle after its write's grant, as dcu_fix (MA rev 498 (1)(e))
  static constexpr uint64_t kFixRdWr = 5;   ///< read to write (fix, flop, encode, flop)
  static constexpr uint64_t kFixStart = 5;  ///< the CE's read access to its rewrite's read request (D1 to past D5)
  void fixStart(uint64_t ready);
  void fixDone();
  /// A read hit's SECDED check (MA-28 (c), AR 401): the injection, and on a
  /// non-zero syndrome the correction's rewrite, queued like an RMW's write.
  int eccOnHit(Way &w, const Req &r);
  int ueOnHit(Way &w);
  bool fatalAt(uint64_t line, const char *where);
};

} // namespace dcu
} // namespace ccv
#endif // CCV_DCU_CORE_H
