//===-- dec_core.h - DEC's cycle-accurate model, decode aside --*- C++ -*-===//
//
// The DEC block as the DEC tab of the per-block specs times it: D10's
// pipeline and kill, with D11 (DEC tab rev 46) where it rules (D11 wins over
// D10, D10 over D9; docs/dec-impl.md). It is NOT an RTL clone: an
// instruction is a value with its uop count, and only the state the port
// timing needs is kept.
//
// The core never decodes. The block hands it a Decoder, which turns an
// instruction into its Shape (how many uops, whether they are an atomic
// pair, whether it is a fault), and keeps the uops' payloads itself under
// the instruction's tag. The core decides which uop goes on which output
// slot in which cycle; the block packs them (dec_block.cpp). The unit tests
// (dec_test.cpp) drive the core with a decoder of their own.
//
// THE CYCLE. cycle(t) is called once per cycle, before the block sends. Its
// inputs are the instructions the block took from ccv_fet_dec_instr in t
// (each the cycle it lands), the kill broadcast, and the credits each
// ccv_dec_ooe_uop slot holds at t's start. Its outputs are the uops DEC
// sends in t (Stub::send: valid and lead fields on the wire in t+1, the
// payload in t+2) and the fet_dec credits it returns in t (creditAtRelease).
//
//   t    the receiver flop takes the instruction (Arrival);
//   t+1  X1 decodes it into its decoder's register, and reserves its entry;
//   t+2  X2 writes it into its tier-1 slot's buffer and selects E's uops
//        for t+3 from the buffers, the new entry included (the bypass);
//   t+3  E: the selected uops go out (D13 (12), DEC rev 67: take to send
//        = 3, from D11 (8)'s 2, for the decoder's register).
//
// SELECTION (D10, D11 (4)-(5)). The pointer moves one tier-1 slot a cycle.
// Under CCV_DEC_SEL=rr the pointer's slot fills first, then the next slots
// in order; under oldest the slot whose head landed earliest, ties in
// pointer order (D11 (13)). PAIR WAIT (D12 (5), AR 563): when the uop X
// would offer first is a pair's first and no two consecutive output slots
// hold a credit, X flags that slot and sends nothing else until the flagged
// pairs go, older flag first. A slot sends its instructions in order: a crack
// may go in part (its cursor stays), an atomic pair only whole, on two
// consecutive credited output slots, and a slot stops at the first
// instruction it cannot finish. Uops are placed in selection order on the
// credited output slots, ascending, skipping a slot without a credit. X2
// selects against the credits E will hold the next cycle: those held at its
// own cycle's start less E's sends then (a credit returned later counts once
// registered), so
// E never holds; a uop without a credit waits in its buffer, and its warp's
// younger uops behind it.
//
// BUFFER AND CREDIT (D11 (7)). A tier-1 slot's buffer holds 2d entries, d
// the credit depth of each of its two fet_dec slots. An instruction's credit
// returns when its entry frees, the cycle its last uop goes out of E (or the
// cycle a kill drops it), so each fet_dec slot's occupancy, from landing to
// free, is at most d: the core asserts it. X1 holds its instruction's entry
// from landing (D13 (12)), so the stage never holds a credit.
//
// THE KILL (D10 (5)). kill_valid at t, the mask at t+1, and at t+2 the
// killed warps' instructions leave the receiver, X1, X2, the buffers and E, each
// credit returned at once. From t+2 an arrival for a warp in the held mask is
// dropped, its credit returned the cycle it lands, until the ack. The ack is
// set the cycle after the last arrival FET can still send (t+2+lat(fet_dec))
// and is a level, held with kill_ack_epoch until the next kill. X1's
// stage does not move it (D13 (12)): the clear takes every stage at once,
// and the ack waits only for FET's sends in flight.
//===----------------------------------------------------------------------===//
#ifndef CCV_DEC_CORE_H
#define CCV_DEC_CORE_H

#include "ccv_params.h"

#include <array>
#include <cstdint>
#include <deque>
#include <functional>
#include <optional>
#include <string>
#include <vector>

namespace ccv {
namespace dec {

constexpr unsigned kTier1 = ccv::kTier1Warps;   ///< tier-1 warp streams
constexpr unsigned kBind = 2;                   ///< fet_dec slots a stream (binding_group)
constexpr unsigned kIn = kTier1 * kBind;        ///< ccv_fet_dec_instr slots
constexpr unsigned kOut = ccv::prov::kDecodeWidth;   ///< ccv_dec_ooe_uop slots (provisional)
constexpr unsigned kNoWarp = ~0u;
constexpr unsigned kTakeToSend = 3;             ///< D13 (12): landing to the first uop out

/// An instruction as it lands on ccv_fet_dec_instr. tag is the block's
/// handle for it (its uops' payloads live there); the core only carries it.
struct Arrival {
  unsigned slot = 0;      ///< the fet_dec slot it landed on
  unsigned tier1 = 0;     ///< tier1_id (= slot / 2, checked)
  unsigned warp = 0;
  unsigned epoch = 0;     ///< fetch_epoch
  uint64_t tag = 0;
};

/// What decode makes of an instruction. A fault is n identical fault uops,
/// n FET's slot count for it (D11 (9)); a pair is two uops that go together.
struct Shape {
  unsigned n = 1;
  bool pair = false;
  bool fault = false;
};
using Decoder = std::function<Shape(const Arrival &)>;

struct Kill { uint32_t mask = 0; unsigned epoch = 0; };

struct In {
  bool kill_valid = false;            ///< kill_valid on DEC's input this cycle
  std::optional<Kill> kill;           ///< the mask's cycle (kill_valid's + 1)
  std::vector<Arrival> arrivals;      ///< taken this cycle, in slot order
  std::array<unsigned, kOut> cred{};  ///< each dec_ooe slot's credits at the cycle's start
  /// (c1), from a host that keeps its own conservative view (the RTL
  /// bench: dec_emit's cc): each output slot credited for the next cycle's
  /// selection. Without it the core makes it from cred (D14 (3)).
  std::optional<std::array<bool, kOut>> cv1;
};

/// A uop going out: uop `uop` of `n` of the instruction `tag`.
struct Send {
  unsigned slot = 0, warp = 0, tier1 = 0;
  uint64_t tag = 0;
  unsigned uop = 0, n = 1;
  bool pair = false, fault = false;
};

struct Out {
  std::vector<Send> sends;            ///< on ccv_dec_ooe_uop this cycle
  std::array<unsigned, kIn> release{};///< fet_dec credits returned this cycle, per slot
  std::vector<uint64_t> dropped;      ///< instructions dropped (kill, held mask)
  std::vector<uint64_t> freed;        ///< instructions whose last uop went out
  bool ack = false;                   ///< kill_ack (a level)
  unsigned ack_epoch = 0;
};

enum class Sel { RR, Oldest };

struct Config {
  Sel sel = Sel::RR;
  unsigned depth = ccv::kCreditDepth;          ///< d: each fet_dec slot's credit depth
  /// lat(fet_dec): the cycles from FET's last send after a kill to its
  /// landing here; the ack goes at kill_valid + 3 + lat.
  unsigned arrive_lat = ccv::kLatHop;
  unsigned ack_bound = ccv::prov::kDecKillAckBound;  ///< provisional: CCV_DEC_KILL_ACK_BOUND, from kill_valid
  unsigned warp_max = ccv::prov::kDecqWarpMax;  ///< provisional: D11 (6), when FET has not borrowed
  /// The instructions each tier-1 slot offers a cycle: its first `heads`
  /// unselected at the cycle's start, the bypass's counted (a flagged pair
  /// that goes is one). Two by D14 (1) (the RTL's DEC_NHS, dec_sel.svh);
  /// CCV_DEC_HEADS is an experiment knob (six offers every one the output
  /// slots could take).
  unsigned heads = 2;
  /// The selection's form (D14 (3)): 0, X2's walk on this cycle's view
  /// (D13); 1, (c1): each slot's maps made a cycle early, so a bypass
  /// instruction is offered the cycle after its write (take to send 4), a
  /// crack's remainder waits a cycle after a part placement, and a lane
  /// counts as credited only if its counter covers a send this cycle too;
  /// 2, (c1) with the remainder's relief (offered when its slot holds the
  /// pointer). CCV_DEC_C1 = 0, 1 or relief. The default is the RTL's form,
  /// (c1) with fix (2) (c1 = 1, c1_parts = 15; DEC rev 101, FA rev 260 on
  /// EI-53): c1 = 0 is an experiment setting only, never a reported figure.
  unsigned c1 = 1;
  /// (c1)'s rules apart, for measurement: 1 the conservative credit, 2 the
  /// remainder's wait, 4 the bypass's; all three by default. 8: the
  /// remainder waits two cycles (the head state a cycle late), with 2.
  unsigned c1_parts = 15;
  /// The walk's reach (D15 rev 76, EI-30): 0, the full walk (p to p+3);
  /// 2 (b2), the slot three after the pointer is offered only when the
  /// other three offer nothing, from the walk's start; 1 (b1), it is never
  /// offered (measured only, to price b2); 3 (beta, DEC rev 80 (4)), the
  /// walk is capped at two slots a cycle: the slots two and three after the
  /// pointer are never walked (a flagged pair still goes before the walk).
  /// Round-robin only. CCV_DEC_WALK = b1, b2 or beta.
  unsigned walk = 0;
};

/// Coverage bins and the counts the tests read.
struct Stats {
  uint64_t cycles = 0, uops = 0, instrs = 0;
  uint64_t no_credit_head = 0;    ///< a ready head with no credited output slot left (D11 (5))
  uint64_t wait_beside = 0;       ///< a slot with a head waits while another slot sends
  uint64_t pair_wait = 0;         ///< D12 (6): cycles a flagged pair waits for two adjacent credits
  uint64_t singles_held = 0;      ///< D12 (6): cycles other uops are held behind a flagged pair
  uint64_t crack_split = 0;       ///< a crack that went across cycles
  uint64_t epoch_change = 0;      ///< D11 (10): a landing in another epoch than w's held uops
  uint64_t held_drops = 0;        ///< arrivals dropped under the held mask
  uint64_t kill_drops = 0;        ///< instructions a kill's clear dropped
  uint64_t kill_pair_half = 0;    ///< D9 (4): a kill took a flagged pair, picked and unsent
  uint64_t kill_mid_crack = 0;    ///< D9 (4): a kill took a crack with its cursor inside it
  uint64_t bypass = 0;            ///< an instruction sent the cycle after its decode, buffer empty
  unsigned max_occ = 0;           ///< the largest fet_dec slot occupancy seen
  unsigned max_warp_uops = 0;     ///< the largest per-warp held uop count seen
  uint64_t warp_borrow = 0;       ///< cycles a warp held past the share on a borrow
  unsigned max_ack = 0;           ///< the longest kill_valid to ack
  uint64_t c1_bypass_defer = 0;   ///< (c1): an instruction a head would have offered at its write
  uint64_t c1_rem_defer = 0;      ///< (c1): a crack's remainder deferred a cycle
  uint64_t p3_lane0 = 0;          ///< b2: p+3 sends, the other three empty, from lane 0
  uint64_t p3_withheld = 0;       ///< b2: p+3 withheld while another slot offers and lanes stay credited
  uint64_t beta_withheld = 0;     ///< beta: p+2 or p+3 had a head, unwalked, with lanes credited
  uint64_t c1_rem2 = 0;           ///< (c1) bit 8: a remainder offered at its first cycle, three after its part placement (EI-27 (2))
  uint64_t c1_cred_held = 0;      ///< (c1): a lane the view credits that the conservative form withholds
};

class Core {
public:
  Core(Config cfg, Decoder dec) : cfg_(cfg), dec_(std::move(dec)) { warp_.fill(kNoWarp); }

  Out cycle(uint64_t t, const In &in);

  /// Failures of the model's own assertions, as text; empty while it holds.
  const std::vector<std::string> &failures() const { return fails_; }
  const Stats &stats() const { return st_; }
  const Config &config() const { return cfg_; }
  unsigned pointer() const { return ptr_; }
  /// Nothing held: receiver, buffers and E empty.
  bool idle() const;
  /// The uops DEC holds for a tier-1 slot's warp (D11 (6)).
  unsigned heldUops(unsigned tier1) const;

  /// Negative controls (dec_test.cpp): each breaks one rule the tests check.
  std::string brk;

private:
  struct Entry {
    Arrival a;
    Shape sh;
    unsigned sel = 0;     ///< uops selected so far (the cursor)
    unsigned sent = 0;    ///< uops gone out of E
    uint64_t landed = 0;
    uint64_t decoded = 0;
    uint64_t part = ~uint64_t(0);  ///< (c1): the cycle of its last part placement
  };

  void fail(const char *fmt, ...);
  void clearKilled(uint32_t mask, Out &out);
  void emit(uint64_t t, Out &out, std::array<unsigned, kOut> &sent_now);
  void decode(uint64_t t);
  void select(uint64_t t, const In &in, const std::array<unsigned, kOut> &sent_now);
  void receive(uint64_t t, const In &in, Out &out);
  void release(const Arrival &a, Out &out);

  Config cfg_;
  Decoder dec_;
  std::vector<Entry> rx_;                       ///< the receiver flop (X1 next cycle)
  std::vector<Entry> x1_;                       ///< X1's registers (X2 next cycle; D13 (12))
  std::array<std::deque<Entry>, kTier1> buf_;   ///< each tier-1 slot's buffer
  std::vector<Send> e_;                         ///< E: the uops going out next cycle
  std::array<unsigned, kIn> occ_{};             ///< each fet_dec slot's credits out
  std::array<unsigned, kTier1> warp_{};           ///< each tier-1 slot's warp
  unsigned ptr_ = 0;
  /// (c1)'s bypass rule is on: an instruction is offered the cycle after its write.
  bool c1Bypass() const { return cfg_.c1 && (cfg_.c1_parts & 4) && brk != "c1-bypass"; }
  std::array<unsigned, kOut> cv1_{};   ///< (c1): last cycle's view, its counters less its sends
  /// The pair-wait flag on each tier-1 slot (D12 (5)): its pair, and since when.
  struct Flag { bool on = false; uint64_t tag = 0, since = 0; };
  std::array<Flag, kTier1> flag_{};

  // The kill.
  std::optional<uint64_t> kv_;          ///< the last kill_valid's cycle
  std::optional<uint64_t> clear_at_;
  uint32_t clear_mask_ = 0;
  uint32_t held_ = 0;
  std::optional<uint64_t> ack_at_;
  unsigned kill_epoch_ = 0;
  bool ack_ = false;
  unsigned ack_epoch_ = 0;

  std::vector<Arrival> late_;           ///< the late-release control's credits
  Stats st_;
  std::vector<std::string> fails_;
};

}  // namespace dec
}  // namespace ccv

#endif
