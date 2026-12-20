// FET's divergence-state migration in beats (FA-8; AR 529 (2), WA rev 199,
// TI-917): ccv_fet_pca_mig and ccv_pca_fet_mig carry a warp's state as
// CCV_FET_MIG_BEATS beats of CCV_W_MIG_BEAT bits, in order, one credit each,
// each with the warp's warp_id and its index, which the receiver checks and
// never steers by. The state packs from bit 0: lane_pcs (each lane's PC
// within the warp's window, CCV_W_LANE_PC bits, lane 0 at the LSBs),
// pc_upper, fair_ptr, fair_cnt, live_mask, zero-padded to the beats.
//
// One helper for every implementation at these ports, stub and model alike:
// a sender splits a state with beat(), a receiver gathers with Gather. Both
// read only the channel's own fields, so the swap boundary holds.
#pragma once

#include "bits.h"
#include "ccv_params.h"

#include <cstdint>
#include <cstdio>
#include <map>
#include <string>

namespace ccv::mig {
using skel::Bits;

constexpr uint32_t kLanes = kWarpLanes;
// Provisional with CCV_W_FAIR_CNT (CCV_FAIR_N): ccv::prov's.
constexpr uint32_t kWFairCnt = prov::kWFairCnt;
constexpr uint32_t kBeats = prov::kFetMigBeats;
constexpr uint32_t kLanePcLsb = 0;
constexpr uint32_t kPcUpperLsb = kLanePcLsb + kLanes * kWLanePc;
constexpr uint32_t kFairPtrLsb = kPcUpperLsb + kWPcUpper;
constexpr uint32_t kFairCntLsb = kFairPtrLsb + kWFairPtr;
constexpr uint32_t kLiveLsb = kFairCntLsb + kWFairCnt;
constexpr uint32_t kStateW = kLiveLsb + kWLaneMask;
static_assert(kStateW == prov::kWFetMigState, "migbeats.h's layout is CCV_W_FET_MIG_STATE's derive");
static_assert(kBeats * kWMigBeat >= kStateW, "the beats hold the state");
static_assert(kBeats <= (1u << kWFetMigBeatIdx), "the index holds the count");

// The state as plain values.
struct State {
  uint64_t lane_pc[kLanes] = {};   // within the window: the field's bits, not the byte PC
  uint64_t pc_upper = 0;
  uint32_t fair_ptr = 0, fair_cnt = 0, live = 0;
};

inline Bits pack(const State &s) {
  Bits b(kBeats * kWMigBeat);
  for (uint32_t l = 0; l != kLanes; ++l) b.set(kLanePcLsb + l * kWLanePc, kWLanePc, s.lane_pc[l]);
  b.set(kPcUpperLsb, kWPcUpper, s.pc_upper);
  b.set(kFairPtrLsb, kWFairPtr, s.fair_ptr);
  b.set(kFairCntLsb, kWFairCnt, s.fair_cnt);
  b.set(kLiveLsb, kWLaneMask, s.live);
  return b;
}

inline State unpack(const Bits &b) {
  State s;
  for (uint32_t l = 0; l != kLanes; ++l) s.lane_pc[l] = b.get(kLanePcLsb + l * kWLanePc, kWLanePc);
  s.pc_upper = b.get(kPcUpperLsb, kWPcUpper);
  s.fair_ptr = uint32_t(b.get(kFairPtrLsb, kWFairPtr));
  s.fair_cnt = uint32_t(b.get(kFairCntLsb, kWFairCnt));
  s.live = uint32_t(b.get(kLiveLsb, kWLaneMask));
  return s;
}

// Beat i of a packed state: bits 212i+211:212i.
inline Bits beat(const Bits &packed, uint32_t i) {
  Bits o(kWMigBeat);
  for (uint32_t k = 0; k != kWMigBeat; ++k) {
    const uint32_t at = i * kWMigBeat + k;
    o.setBit(k, at < packed.size() && packed.bit(at));
  }
  return o;
}

// A receiver's gathering of beats, per warp. take() returns true with the
// whole packed state once the last beat lands; an index out of order, or a
// beat for a warp other than the one whose beats are open, is an error the
// caller reports (err set, the partial state dropped).
class Gather {
 public:
  bool take(uint32_t warp, uint32_t idx, const Bits &data, Bits &out, std::string &err) {
    err.clear();
    if (open_ && warp != warp_) {
      err = fmt("a beat for warp %u while warp %u's beats are open at %u", warp, warp_, next_);
      open_ = false;
      return false;
    }
    const uint32_t want = open_ ? next_ : 0;
    if (idx != want) {
      err = fmt("warp %u's beat %u where beat %u was due", warp, idx, want);
      open_ = false;
      return false;
    }
    if (!open_) { acc_ = Bits(kBeats * kWMigBeat); warp_ = warp; open_ = true; }
    for (uint32_t k = 0; k != kWMigBeat; ++k) acc_.setBit(idx * kWMigBeat + k, data.bit(k));
    next_ = idx + 1;
    if (next_ != kBeats) return false;
    open_ = false;
    next_ = 0;
    out = acc_;
    return true;
  }
  bool open() const { return open_; }
  // A kill drops an open warp's beats with its rows (PI-31).
  void drop(uint32_t warp) { if (open_ && warp_ == warp) { open_ = false; next_ = 0; } }

 private:
  static std::string fmt(const char *f, uint32_t a, uint32_t b, uint32_t c = 0) {
    char s[160];
    std::snprintf(s, sizeof s, f, a, b, c);
    return s;
  }
  Bits acc_;
  uint32_t warp_ = 0, next_ = 0;
  bool open_ = false;
};

}  // namespace ccv::mig
